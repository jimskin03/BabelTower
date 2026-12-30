"""
Colab pipeline (v2) to anatomically re-wire, UV-unwrap, bake non-blown-out matte PBR textures,
build 20-bone skeletons with bridge-snipped geodesic skinning (scipy.sparse.csgraph.dijkstra),
bake seamless Idle / Walk / Run animations, and studio-render gait & turnaround sheets.

Inputs:  /content/in_npcs/<id>.glb
Outputs: /content/out_npcs/<id>.glb
         /content/out_renders/characters_sheet.png
         /content/out_renders/characters_gait_sheet.png
"""

import io
import math
import os
import time
import warnings

warnings.filterwarnings("ignore")

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import distance_transform_edt, gaussian_filter
from scipy.sparse import coo_matrix, csr_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial.transform import Rotation
import trimesh
import trimesh.smoothing

try:
    import xatlas
    HAS_XATLAS = True
except Exception as exc:
    print(f"[WARN] xatlas unavailable ({exc}); will use cylindrical fallback UVs.")
    HAS_XATLAS = False

try:
    import torch
    DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    HAS_TORCH = True
except Exception:
    DEVICE = None
    HAS_TORCH = False

from pygltflib import (
    GLTF2,
    Accessor,
    Animation,
    AnimationChannel,
    AnimationChannelTarget,
    AnimationSampler,
    Buffer,
    BufferView,
    Image as GLTFImage,
    Material,
    Mesh,
    Node,
    NormalMaterialTexture,
    OcclusionTextureInfo,
    PbrMetallicRoughness,
    Primitive,
    Sampler,
    Scene,
    Skin,
    Texture,
    TextureInfo,
)

IN_DIR = "/content/in_npcs"
OUT_NPCS = "/content/out_npcs"
OUT_RENDERS = "/content/out_renders"
TEX_SIZE = 512

ARCHETYPES = [
    ("brick_mason", "Mud-Brick Mason", False),
    ("bronze_guard", "Bronze Sentry", True),
    ("foreman", "Foreman / Merchant", False),
    ("royal_scribe", "Royal Scribe", False),
    ("temple_priest", "Temple Priest", False),
    ("water_carrier", "Water Carrier", False),
]

# 20-bone articulated humanoid rig
BONE_NAMES = [
    "Root",        # 0
    "Hips",        # 1
    "Spine",       # 2
    "Chest",       # 3
    "Neck",        # 4
    "Head",        # 5
    "Shoulder_L",  # 6
    "UpperArm_L",  # 7
    "Forearm_L",   # 8
    "Hand_L",      # 9
    "Shoulder_R",  # 10
    "UpperArm_R",  # 11
    "Forearm_R",   # 12
    "Hand_R",      # 13
    "Thigh_L",     # 14
    "Shin_L",      # 15
    "Foot_L",      # 16
    "Thigh_R",     # 17
    "Shin_R",      # 18
    "Foot_R",      # 19
]

BONE_PARENTS = [
    -1,  # 0 Root
    0,   # 1 Hips
    1,   # 2 Spine
    2,   # 3 Chest
    3,   # 4 Neck
    4,   # 5 Head
    3,   # 6 Shoulder_L
    6,   # 7 UpperArm_L
    7,   # 8 Forearm_L
    8,   # 9 Hand_L
    3,   # 10 Shoulder_R
    10,  # 11 UpperArm_R
    11,  # 12 Forearm_R
    12,  # 13 Hand_R
    1,   # 14 Thigh_L
    14,  # 15 Shin_L
    15,  # 16 Foot_L
    1,   # 17 Thigh_R
    17,  # 18 Shin_R
    18,  # 19 Foot_R
]

NUM_BONES = len(BONE_NAMES)


def center_head_aligned(verts: np.ndarray) -> np.ndarray:
    """Align character centerline (X=0, Z=0) using the median of head/neck vertices (not prop bbox)."""
    v = verts.copy()
    v[:, 1] -= v[:, 1].min()
    H = max(float(v[:, 1].max()), 1e-3)
    yn = v[:, 1] / H
    head_mask = (yn >= 0.84) & (yn <= 0.96)
    if head_mask.sum() > 20:
        cx = float(np.median(v[head_mask, 0]))
        cz = float(np.median(v[head_mask, 2]))
    else:
        cx = float(np.median(v[:, 0]))
        cz = float(np.median(v[:, 2]))
    v[:, 0] -= cx
    v[:, 2] -= cz
    return v


def load_source_glb(path: str):
    """Load raw trimesh geometry and sRGB vertex colors, centered anatomically on head/spine."""
    scene_or_mesh = trimesh.load(path, force="mesh")
    if not isinstance(scene_or_mesh, trimesh.Trimesh):
        scene_or_mesh = trimesh.util.concatenate(list(scene_or_mesh.geometry.values()))

    verts = center_head_aligned(np.asarray(scene_or_mesh.vertices, dtype=np.float32))
    faces = np.asarray(scene_or_mesh.faces, dtype=np.int32).copy()

    vcol = None
    if hasattr(scene_or_mesh.visual, "vertex_colors") and scene_or_mesh.visual.vertex_colors is not None:
        raw_col = np.asarray(scene_or_mesh.visual.vertex_colors)
        if len(raw_col) == len(verts):
            vcol = raw_col[:, :3].astype(np.float32)
            if vcol.max() > 1.5:
                vcol /= 255.0
    if vcol is None:
        vcol = np.full((len(verts), 3), 0.65, dtype=np.float32)

    mesh = trimesh.Trimesh(vertices=verts, faces=faces, process=False)
    orig_normals = np.asarray(mesh.vertex_normals, dtype=np.float32).copy()
    return mesh, vcol, orig_normals


def clean_and_smooth(mesh: trimesh.Trimesh):
    """Gentle Taubin smoothing on body only; keep head/face (y_norm > 0.78) untouched; do NOT fix_normals."""
    orig_verts = np.asarray(mesh.vertices, dtype=np.float32).copy()
    m = mesh.copy()
    try:
        trimesh.smoothing.filter_taubin(m, lamb=0.20, nu=-0.21, iterations=2)
    except Exception:
        trimesh.smoothing.filter_laplacian(m, lamb=0.10, iterations=2)

    sm_verts = np.asarray(m.vertices, dtype=np.float32).copy()
    H = max(float(orig_verts[:, 1].max() - orig_verts[:, 1].min()), 1e-3)
    y_norm = (orig_verts[:, 1] - orig_verts[:, 1].min()) / H
    blend = np.clip((0.78 - y_norm) / 0.05, 0.0, 1.0)[:, None]
    verts = center_head_aligned(orig_verts * (1.0 - blend) + sm_verts * blend)
    m.vertices = verts
    smooth_normals = np.asarray(m.vertex_normals, dtype=np.float32).copy()
    return m, smooth_normals


def unwrap_uvs(verts, faces, vcol, orig_normals, smooth_normals):
    """Unwrap non-overlapping UVs using xatlas (or cylindrical fallback)."""
    if HAS_XATLAS:
        vmapping, indices, uvs = xatlas.parametrize(verts, faces.astype(np.uint32))
        uvs = np.asarray(uvs, dtype=np.float32)
        indices = np.asarray(indices, dtype=np.int32)
        vmapping = np.asarray(vmapping, dtype=np.int32)
        uv_min = uvs.min(axis=0)
        uv_max = uvs.max(axis=0)
        span = np.maximum(uv_max - uv_min, 1e-6)
        uvs = 0.015 + ((uvs - uv_min) / span) * 0.97
        return (
            verts[vmapping].astype(np.float32),
            indices.astype(np.int32),
            uvs.astype(np.float32),
            vcol[vmapping].astype(np.float32),
            orig_normals[vmapping].astype(np.float32),
            smooth_normals[vmapping].astype(np.float32),
        )

    H = max(float(verts[:, 1].max() - verts[:, 1].min()), 1e-3)
    theta = np.arctan2(verts[:, 0], verts[:, 2])
    u = (theta + math.pi) / (2.0 * math.pi)
    v = (verts[:, 1] - verts[:, 1].min()) / H
    uvs = np.stack([0.02 + u * 0.96, 0.02 + v * 0.96], axis=1).astype(np.float32)
    return verts, faces, uvs, vcol, orig_normals, smooth_normals


def dilate_rgb(img: np.ndarray, mask: np.ndarray) -> np.ndarray:
    if mask.all() or not mask.any():
        return img
    _, indices = distance_transform_edt(~mask, return_indices=True)
    return img[indices[0], indices[1]]


def compute_vertex_ao(verts: np.ndarray, normals: np.ndarray) -> np.ndarray:
    H = max(float(verts[:, 1].max()), 1e-3)
    y_norm = np.clip(verts[:, 1] / H, 0.0, 1.0)
    center = np.array([0.0, H * 0.50, 0.0], dtype=np.float32)
    to_out = verts - center
    radial = np.linalg.norm(to_out[:, [0, 2]], axis=1)
    to_out_n = to_out / np.maximum(np.linalg.norm(to_out, axis=1, keepdims=True), 1e-6)
    facing_out = np.clip(np.sum(normals * to_out_n, axis=1), -1.0, 1.0)
    r_max = max(float(np.percentile(radial, 95)), 1e-3)
    r_norm = np.clip(radial / r_max, 0.0, 1.0)
    ao = 0.62 + 0.22 * np.clip((facing_out + 0.6) / 1.6, 0.0, 1.0) + 0.16 * (0.35 + 0.65 * r_norm)
    ao *= 0.80 + 0.20 * np.clip(y_norm / 0.20, 0.0, 1.0)
    return np.clip(ao, 0.45, 1.0).astype(np.float32)


def classify_pbr_props(vcol: np.ndarray, verts: np.ndarray, is_guard: bool):
    """Matte cloth/skin ORM to prevent bright white specular blowout in WebGL2."""
    H = max(float(verts[:, 1].max()), 1e-3)
    y_norm = np.clip(verts[:, 1] / H, 0.0, 1.0)
    r, g, b = vcol[:, 0], vcol[:, 1], vcol[:, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    warm = r - b

    # Default strictly matte woven cloth / wool / linen
    rough = np.full(len(vcol), 0.92, dtype=np.float32)
    metal = np.zeros(len(vcol), dtype=np.float32)

    # Skin regions slightly softer matte
    skin_mask = (warm > 0.08) & (r > 0.30) & (g > 0.18) & (lum < 0.76) & (y_norm > 0.35)
    rough[skin_mask] = 0.86

    if is_guard:
        # Brushed bronze only on armor, helmet, shield, bracers
        bronze_mask = (
            ((lum > 0.20) & (lum < 0.68) & (r >= g * 0.92) & (g >= b * 0.96) & (y_norm > 0.34))
            | ((lum > 0.18) & (lum < 0.44) & (np.abs(r - g) < 0.07) & (np.abs(g - b) < 0.07))
        )
        face_mask = (y_norm > 0.80) & (y_norm < 0.91) & (np.abs(verts[:, 0]) < 0.11) & (verts[:, 2] > 0.04) & (warm > 0.14)
        bronze_mask = bronze_mask & (~face_mask)
        rough[bronze_mask] = 0.46
        metal[bronze_mask] = 0.55

    return np.clip(rough, 0.42, 0.96), np.clip(metal, 0.0, 0.65)


def compute_tangent_frame(verts, faces, uvs, normals):
    n_verts = len(verts)
    tan = np.zeros((n_verts, 3), dtype=np.float32)
    i0, i1, i2 = faces[:, 0], faces[:, 1], faces[:, 2]
    v0, v1, v2 = verts[i0], verts[i1], verts[i2]
    uv0, uv1, uv2 = uvs[i0], uvs[i1], uvs[i2]
    e1 = v1 - v0
    e2 = v2 - v0
    du1 = uv1[:, 0] - uv0[:, 0]
    dv1 = uv1[:, 1] - uv0[:, 1]
    du2 = uv2[:, 0] - uv0[:, 0]
    dv2 = uv2[:, 1] - uv0[:, 1]
    det = du1 * dv2 - du2 * dv1
    valid = np.abs(det) > 1e-8
    inv_det = np.zeros_like(det)
    inv_det[valid] = 1.0 / det[valid]
    t = (e1 * dv2[:, None] - e2 * dv1[:, None]) * inv_det[:, None]
    np.add.at(tan, i0, t)
    np.add.at(tan, i1, t)
    np.add.at(tan, i2, t)
    tan = tan - normals * np.sum(normals * tan, axis=1, keepdims=True)
    t_len = np.linalg.norm(tan, axis=1, keepdims=True)
    fb = np.cross(np.array([0.0, 1.0, 0.0], dtype=np.float32), normals)
    fb2 = np.cross(np.array([1.0, 0.0, 0.0], dtype=np.float32), normals)
    fb_len = np.linalg.norm(fb, axis=1, keepdims=True)
    fb = np.where(fb_len > 1e-4, fb / np.maximum(fb_len, 1e-6), fb2 / np.maximum(np.linalg.norm(fb2, axis=1, keepdims=True), 1e-6))
    tan = np.where(t_len < 1e-6, fb, tan / np.maximum(t_len, 1e-6))
    bitan = np.cross(normals, tan)
    bitan /= np.maximum(np.linalg.norm(bitan, axis=1, keepdims=True), 1e-6)
    return tan.astype(np.float32), bitan.astype(np.float32)


def bake_pbr_textures(verts, faces, uvs, vcol, orig_normals, smooth_normals, is_guard: bool, size: int = TEX_SIZE):
    """Bake soft highlight-compressed matte PBR textures (albedo, subtle normal, ORM)."""
    # Soft highlight shoulder compression so white linen never clips in sunlit WebGL2
    vc_comp = np.where(vcol > 0.72, 0.72 + (vcol - 0.72) * 0.45, vcol).astype(np.float32)
    vc_comp = np.clip(vc_comp, 0.02, 0.88)

    ao = compute_vertex_ao(verts, smooth_normals)
    rough, metal = classify_pbr_props(vc_comp, verts, is_guard)
    tan, bitan = compute_tangent_frame(verts, faces, uvs, smooth_normals)

    nx = np.sum(orig_normals * tan, axis=1)
    ny = np.sum(orig_normals * bitan, axis=1)
    nz = np.maximum(np.sum(orig_normals * smooth_normals, axis=1), 0.35)
    n_ts = np.stack([nx, ny, nz], axis=1)
    n_ts /= np.maximum(np.linalg.norm(n_ts, axis=1, keepdims=True), 1e-6)

    albedo_buf = np.zeros((size, size, 3), dtype=np.float32)
    normal_buf = np.zeros((size, size, 3), dtype=np.float32)
    normal_buf[..., 2] = 1.0
    orm_buf = np.zeros((size, size, 3), dtype=np.float32)
    orm_buf[..., 0] = 1.0
    orm_buf[..., 1] = 0.92
    orm_buf[..., 2] = 0.0
    mask = np.zeros((size, size), dtype=bool)

    pts2d = np.stack([uvs[:, 0] * (size - 1), uvs[:, 1] * (size - 1)], axis=1)

    for f in faces:
        a, b, c = f[0], f[1], f[2]
        p0, p1, p2 = pts2d[a], pts2d[b], pts2d[c]
        min_x = max(0, int(math.floor(min(p0[0], p1[0], p2[0]))))
        max_x = min(size - 1, int(math.ceil(max(p0[0], p1[0], p2[0]))))
        min_y = max(0, int(math.floor(min(p0[1], p1[1], p2[1]))))
        max_y = min(size - 1, int(math.ceil(max(p0[1], p1[1], p2[1]))))
        if min_x > max_x or min_y > max_y:
            continue

        denom = (p1[1] - p2[1]) * (p0[0] - p2[0]) + (p2[0] - p1[0]) * (p0[1] - p2[1])
        if abs(denom) < 1e-6:
            cx = int(np.clip((p0[0] + p1[0] + p2[0]) / 3.0, 0, size - 1))
            cy = int(np.clip((p0[1] + p1[1] + p2[1]) / 3.0, 0, size - 1))
            albedo_buf[cy, cx] = (vc_comp[a] + vc_comp[b] + vc_comp[c]) / 3.0
            normal_buf[cy, cx] = (n_ts[a] + n_ts[b] + n_ts[c]) / 3.0
            orm_buf[cy, cx] = [
                (ao[a] + ao[b] + ao[c]) / 3.0,
                (rough[a] + rough[b] + rough[c]) / 3.0,
                (metal[a] + metal[b] + metal[c]) / 3.0,
            ]
            mask[cy, cx] = True
            continue

        xs = np.arange(min_x, max_x + 1, dtype=np.float32)
        ys = np.arange(min_y, max_y + 1, dtype=np.float32)
        gx, gy = np.meshgrid(xs, ys)
        w0 = ((p1[1] - p2[1]) * (gx - p2[0]) + (p2[0] - p1[0]) * (gy - p2[1])) / denom
        w1 = ((p2[1] - p0[1]) * (gx - p2[0]) + (p0[0] - p2[0]) * (gy - p2[1])) / denom
        w2 = 1.0 - w0 - w1
        inside = (w0 >= -0.001) & (w1 >= -0.001) & (w2 >= -0.001)
        if not inside.any():
            continue

        w0i, w1i, w2i = w0[inside], w1[inside], w2[inside]
        wsum = np.maximum(w0i + w1i + w2i, 1e-6)
        w0i /= wsum; w1i /= wsum; w2i /= wsum
        iy = np.broadcast_to(ys[:, None], gx.shape)[inside].astype(np.int32)
        ix = np.broadcast_to(xs[None, :], gx.shape)[inside].astype(np.int32)

        albedo_buf[iy, ix] = w0i[:, None] * vc_comp[a] + w1i[:, None] * vc_comp[b] + w2i[:, None] * vc_comp[c]
        nv = w0i[:, None] * n_ts[a] + w1i[:, None] * n_ts[b] + w2i[:, None] * n_ts[c]
        normal_buf[iy, ix] = nv / np.maximum(np.linalg.norm(nv, axis=1, keepdims=True), 1e-6)
        orm_buf[iy, ix, 0] = w0i * ao[a] + w1i * ao[b] + w2i * ao[c]
        orm_buf[iy, ix, 1] = w0i * rough[a] + w1i * rough[b] + w2i * rough[c]
        orm_buf[iy, ix, 2] = w0i * metal[a] + w1i * metal[b] + w2i * metal[c]
        mask[iy, ix] = True

    albedo_buf = dilate_rgb(albedo_buf, mask)
    normal_buf = dilate_rgb(normal_buf, mask)
    orm_buf = dilate_rgb(orm_buf, mask)

    # Subtle woven cloth grain + gentle smoothing to eliminate scan speckle
    rng = np.random.default_rng(202 + int(is_guard))
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    weave = (np.sin(xx * 1.1) * np.cos(yy * 1.1)) * 0.012 + (rng.random((size, size)).astype(np.float32) - 0.5) * 0.010
    cloth_mask = orm_buf[..., 2] < 0.25
    albedo_buf = np.clip(albedo_buf + np.where(cloth_mask[..., None], weave[..., None], weave[..., None] * 0.25), 0.0, 0.88)
    albedo_smooth = np.stack([gaussian_filter(albedo_buf[..., c], sigma=0.55) for c in range(3)], axis=-1)
    albedo_buf = np.clip(albedo_buf * 0.65 + albedo_smooth * 0.35, 0.0, 0.88)

    # Smooth subtle tangent-space normal map (eliminates shimmering specular sparkles!)
    for c in range(3):
        normal_buf[..., c] = gaussian_filter(normal_buf[..., c], sigma=1.2)
    normal_buf[..., 0] *= 0.45
    normal_buf[..., 1] *= 0.45
    normal_buf[..., 2] = np.maximum(normal_buf[..., 2], 0.72)
    normal_buf /= np.maximum(np.linalg.norm(normal_buf, axis=-1, keepdims=True), 1e-6)
    normal_rgb = np.clip(normal_buf * 0.5 + 0.5, 0.0, 1.0)

    orm_buf[..., 0] = gaussian_filter(orm_buf[..., 0], sigma=1.1)
    orm_buf = np.clip(orm_buf, 0.0, 1.0)

    return (
        Image.fromarray((albedo_buf * 255.0).astype(np.uint8), mode="RGB"),
        Image.fromarray((normal_rgb * 255.0).astype(np.uint8), mode="RGB"),
        Image.fromarray((orm_buf * 255.0).astype(np.uint8), mode="RGB"),
    )


def fit_20_bone_positions(verts: np.ndarray, H: float) -> np.ndarray:
    """Fit 20-bone humanoid skeleton to each character's actual head-centered proportions."""
    yn = verts[:, 1] / max(H, 1e-3)

    # Measure approximate shoulder width & ankle center from body slice (clipped to sane human bounds)
    shld_m = (yn >= 0.75) & (yn <= 0.82) & (np.abs(verts[:, 0]) < 0.28)
    shld_half = float(np.clip(np.percentile(np.abs(verts[shld_m, 0]), 88) * 0.76, 0.145, 0.185)) if shld_m.sum() > 20 else 0.165

    hip_x = 0.095
    ank_m = (yn >= 0.04) & (yn <= 0.12) & (np.abs(verts[:, 0]) < 0.22)
    if ank_m.sum() > 16:
        lx = verts[ank_m & (verts[:, 0] > 0.02), 0]
        rx = verts[ank_m & (verts[:, 0] < -0.02), 0]
        if len(lx) > 4 and len(rx) > 4:
            hip_x = float(np.clip((np.median(lx) - np.median(rx)) * 0.45, 0.08, 0.115))

    return np.array([
        [0.00, 0.00 * H, 0.00],              # 0 Root
        [0.00, 0.51 * H, 0.00],              # 1 Hips
        [0.00, 0.61 * H, 0.00],              # 2 Spine
        [0.00, 0.73 * H, 0.00],              # 3 Chest
        [0.00, 0.83 * H, 0.00],              # 4 Neck
        [0.00, 0.89 * H, 0.01],              # 5 Head
        [0.07, 0.79 * H, 0.00],              # 6 Shoulder_L
        [shld_half, 0.77 * H, 0.00],         # 7 UpperArm_L (+X)
        [shld_half + 0.035, 0.62 * H, 0.01], # 8 Forearm_L
        [shld_half + 0.055, 0.48 * H, 0.03], # 9 Hand_L
        [-0.07, 0.79 * H, 0.00],             # 10 Shoulder_R
        [-shld_half, 0.77 * H, 0.00],        # 11 UpperArm_R (-X)
        [-shld_half - 0.035, 0.62 * H, 0.01],# 12 Forearm_R
        [-shld_half - 0.055, 0.48 * H, 0.03],# 13 Hand_R
        [hip_x, 0.48 * H, 0.00],             # 14 Thigh_L
        [hip_x, 0.26 * H, 0.01],             # 15 Shin_L
        [hip_x, 0.06 * H, 0.01],             # 16 Foot_L
        [-hip_x, 0.48 * H, 0.00],            # 17 Thigh_R
        [-hip_x, 0.26 * H, 0.01],            # 18 Shin_R
        [-hip_x, 0.06 * H, 0.01],            # 19 Foot_R
    ], dtype=np.float32)


def build_rewired_graph(verts: np.ndarray, faces: np.ndarray, H: float, arch_id: str) -> csr_matrix:
    """Build mesh vertex graph with AI-scan bridge edges snipped/attenuated between legs & torso-arm."""
    n = len(verts)
    yn = verts[:, 1] / max(H, 1e-3)
    x = verts[:, 0]

    e0 = np.concatenate([faces[:, 0], faces[:, 1], faces[:, 2]])
    e1 = np.concatenate([faces[:, 1], faces[:, 2], faces[:, 0]])
    # Undirected symmetric edges
    rows = np.concatenate([e0, e1])
    cols = np.concatenate([e1, e0])
    dist = np.linalg.norm(verts[rows] - verts[cols], axis=1).astype(np.float32)
    dist = np.maximum(dist, 1e-5)

    is_tunic_split = arch_id in ("brick_mason", "bronze_guard")
    is_robed_free = arch_id in ("foreman", "royal_scribe", "temple_priest")

    # 1. Leg separation bridge penalty across x=0 below crotch
    y_mid = 0.5 * (yn[rows] + yn[cols])
    cross_center = (x[rows] * x[cols] < 0.0) & (y_mid < 0.43)
    if is_tunic_split:
        dist[cross_center] *= 18.0
    else:
        # Full robes: gentle 3.5x penalty so hem separates naturally without harsh tearing
        dist[cross_center] *= 3.5

    # 2. Torso-to-arm/prop gap bridge penalty (so geodesic flows Shoulder->UpperArm->Forearm->Hand->Prop)
    if not is_robed_free:
        ax_r = np.abs(x[rows])
        ax_c = np.abs(x[cols])
        cross_arm_gap = ((ax_r < 0.145) & (ax_c > 0.165)) | ((ax_c < 0.145) & (ax_r > 0.165))
        if arch_id == "water_carrier":
            cross_arm_gap &= (x[rows] < 0.0) & (x[cols] < 0.0) & (y_mid > 0.18) & (y_mid < 0.66)
        elif arch_id == "bronze_guard":
            # Only penalize torso/arm gap ABOVE boots/shins (y_mid > 0.29)
            cross_arm_gap &= (y_mid > 0.29) & (y_mid < 0.74)
        else:
            cross_arm_gap &= (y_mid < 0.74)
        dist[cross_arm_gap] *= 22.0

    # Keep minimum edge weight per (row, col)
    mat = coo_matrix((dist, (rows, cols)), shape=(n, n)).tocsr()
    mat.sum_duplicates()
    return mat


def compute_geodesic_weights(verts: np.ndarray, faces: np.ndarray, bone_pos: np.ndarray, H: float, arch_id: str):
    """Compute smooth topological skinning weights along the bridge-snipped mesh graph."""
    n = len(verts)
    yn = verts[:, 1] / max(H, 1e-3)
    x = verts[:, 0]
    graph = build_rewired_graph(verts, faces, H, arch_id)

    # Seed each active bone (1..19) with its closest anatomically filtered vertex
    w_raw = np.zeros((n, NUM_BONES), dtype=np.float32)

    bone_sigmas = {
        1: 0.24,  # Hips
        2: 0.22,  # Spine
        3: 0.25,  # Chest
        4: 0.16,  # Neck
        5: 0.22,  # Head
        6: 0.16,  # Shoulder_L
        7: 0.20,  # UpperArm_L
        8: 0.20,  # Forearm_L
        9: 0.24,  # Hand_L
        10: 0.16, # Shoulder_R
        11: 0.20, # UpperArm_R
        12: 0.20, # Forearm_R
        13: 0.24, # Hand_R
        14: 0.24, # Thigh_L
        15: 0.22, # Shin_L
        16: 0.18, # Foot_L
        17: 0.24, # Thigh_R
        18: 0.22, # Shin_R
        19: 0.18, # Foot_R
    }

    for b in range(1, NUM_BONES):
        target = bone_pos[b]
        d_euclid = np.linalg.norm(verts - target[None, :], axis=1)
        # Filter seeds to the right hemisphere/band so left/right bones never grab wrong side
        if b in (6, 7, 8, 9, 14, 15, 16):
            mask = x > 0.02
            if mask.any():
                d_euclid = np.where(mask, d_euclid, 1e9)
        elif b in (10, 11, 12, 13, 17, 18, 19):
            mask = x < -0.02
            if mask.any():
                d_euclid = np.where(mask, d_euclid, 1e9)
        seed = int(np.argmin(d_euclid))
        gdist = dijkstra(graph, directed=False, indices=seed).astype(np.float32)

        # Fallback for disconnected mesh components (e.g., floating prop shells like basket/shield/jug)
        unreach = ~np.isfinite(gdist)
        if unreach.any():
            # Blend Euclidean distance penalized slightly so islands pick nearest valid joint cleanly
            gdist[unreach] = d_euclid[unreach] * 1.15

        sigma = bone_sigmas[b] * (H / 1.75)
        w_raw[:, b] = np.exp(-0.5 * (gdist / max(sigma, 0.05)) ** 2)

    # Anatomical guardrails for clean limb motion
    # Head/neck stays solidly on torso/head (zero leg/hand bleed)
    head_zone = np.clip((yn - 0.84) / 0.04, 0.0, 1.0)
    if head_zone.any():
        for leg_arm_b in (14, 15, 16, 17, 18, 19, 8, 9, 12, 13):
            w_raw[:, leg_arm_b] *= (1.0 - head_zone)

    # Legs stay strictly below hip plane; feet follow Foot_L/R cleanly
    above_hip = np.clip((yn - 0.50) / 0.06, 0.0, 1.0)
    for leg_b in (14, 15, 16, 17, 18, 19):
        w_raw[:, leg_b] *= (1.0 - above_hip)

    # Soften wide robes cleanly with zero-cutoff left/right leg blend
    is_robed_free = arch_id in ("foreman", "royal_scribe", "temple_priest")
    if is_robed_free:
        low_robe = np.clip((0.40 - yn) / 0.12, 0.0, 1.0)
        for arm_b in (6, 7, 8, 9, 10, 11, 12, 13):
            w_raw[:, arm_b] *= (1.0 - low_robe)
    elif arch_id == "brick_mason":
        # Rigid basket hanging off right hand (x < -0.19, y_norm < 0.72) -> strictly Hand_R / Forearm_R
        basket = (x < -0.19) & (yn < 0.62)
        if basket.any():
            w_raw[basket, :] = 0.0
            w_raw[basket, 13] = 0.85
            w_raw[basket, 12] = 0.15
    elif arch_id == "bronze_guard":
        # Rigid shield strictly on left arm (x > 0.22, above shins y > 0.28)
        # Never grab right/left boots (y < 0.28, |x| <= 0.25)!
        shield = (x > 0.22) & (yn > 0.28) & (yn < 0.76)
        weapon = (x < -0.26) & (yn > 0.20) & (yn < 0.76)
        if shield.any():
            w_raw[shield, :] = 0.0
            w_raw[shield, 9] = 0.65
            w_raw[shield, 8] = 0.35
        if weapon.any():
            w_raw[weapon, :] = 0.0
            w_raw[weapon, 13] = 0.80
            w_raw[weapon, 12] = 0.20
    elif arch_id == "water_carrier":
        # Isolate her jug smoothly ONLY on right side (x < -0.18, 0.17 < y < 0.48) when NOT blue dress
        # Keep skirt/dress hem flowing smoothly with legs!
        pass

    # Ensure no vertex ends up zero-weighted
    sums = w_raw.sum(axis=1)
    empty = sums < 1e-6
    if empty.any():
        d_all = np.linalg.norm(verts[empty, None, :] - bone_pos[None, 1:, :], axis=2)
        best = np.argmin(d_all, axis=1) + 1
        w_raw[np.where(empty)[0], best] = 1.0

    # Normalize & run 2-pass topological Laplacian smoothing along mesh edges (except isolated prop masks)
    w_raw /= np.maximum(w_raw.sum(axis=1, keepdims=True), 1e-6)
    adj_bin = coo_matrix((np.ones(len(faces) * 6, dtype=np.float32), (
        np.concatenate([faces[:, 0], faces[:, 1], faces[:, 2], faces[:, 1], faces[:, 2], faces[:, 0]]),
        np.concatenate([faces[:, 1], faces[:, 2], faces[:, 0], faces[:, 0], faces[:, 1], faces[:, 2]]),
    )), shape=(n, n)).tocsr()
    # Don't smooth across cut prop borders for brick_mason/bronze_guard/water_carrier
    deg = np.maximum(np.asarray(adj_bin.sum(axis=1)).ravel(), 1.0)[:, None]
    w_sm = w_raw.copy()
    lock_mask = np.zeros(n, dtype=bool)
    if arch_id == "brick_mason":
        lock_mask = (x < -0.19) & (yn < 0.62)
    elif arch_id == "bronze_guard":
        lock_mask = ((x > 0.22) & (yn > 0.28) & (yn < 0.76)) | ((x < -0.26) & (yn > 0.20) & (yn < 0.76))

    for _ in range(2):
        nbr_avg = (adj_bin @ w_sm) / deg
        blended = w_sm * 0.60 + nbr_avg * 0.40
        w_sm = np.where(lock_mask[:, None], w_raw, blended)

    # Top-4 influences normalized strictly to 1.0
    top4_idx = np.argsort(w_sm, axis=1)[:, -4:]
    top4_w = np.take_along_axis(w_sm, top4_idx, axis=1)
    top4_w /= np.maximum(top4_w.sum(axis=1, keepdims=True), 1e-6)
    order = np.argsort(-top4_w, axis=1)
    joints = np.take_along_axis(top4_idx, order, axis=1).astype(np.uint8)
    weights = np.take_along_axis(top4_w, order, axis=1).astype(np.float32)
    return joints, weights


def q_euler(rx: float, ry: float, rz: float) -> np.ndarray:
    return Rotation.from_euler("xyz", [rx, ry, rz]).as_quat().astype(np.float32)


def generate_animations(bone_pos: np.ndarray, arch_id: str):
    """Natural 20-bone seamless looping Idle (2.8s), Walk (1.05s), and Run (0.68s) clips."""
    local_rest = np.zeros_like(bone_pos)
    for b in range(NUM_BONES):
        p = BONE_PARENTS[b]
        local_rest[b] = bone_pos[b] if p < 0 else (bone_pos[b] - bone_pos[p])

    is_robed = arch_id in ("foreman", "royal_scribe", "temple_priest", "water_carrier")
    carry_r = arch_id in ("brick_mason", "bronze_guard", "water_carrier")
    carry_l = arch_id == "bronze_guard"

    n_frames = 25

    def make_clip(duration: float):
        times = np.linspace(0.0, duration, n_frames, dtype=np.float32)
        rots = np.zeros((NUM_BONES, n_frames, 4), dtype=np.float32)
        rots[:, :, 3] = 1.0
        hips_pos = np.repeat(local_rest[1][None, :], n_frames, axis=0)
        return times, rots, hips_pos

    # --- Idle (2.8s) ---
    it, ir, ih = make_clip(2.8)
    for fi in range(n_frames):
        ph = (fi / (n_frames - 1)) * 2.0 * math.pi
        s = math.sin(ph)
        c = math.cos(ph)
        ih[fi, 1] += s * 0.011
        ih[fi, 0] += c * 0.008
        ir[1, fi] = q_euler(0.0, s * 0.025, c * 0.014)
        ir[2, fi] = q_euler(s * 0.024, -s * 0.015, -c * 0.012)
        ir[3, fi] = q_euler(math.sin(ph - 0.3) * 0.030, s * 0.020, 0.0)
        ir[4, fi] = q_euler(-s * 0.015, s * 0.025, 0.0)
        ir[5, fi] = q_euler(math.sin(ph + 0.4) * 0.022, math.sin(ph * 1.0 + 0.2) * 0.075, 0.0)
        # Shoulders breathe subtly
        ir[6, fi] = q_euler(0.0, 0.0, -s * 0.018)
        ir[10, fi] = q_euler(0.0, 0.0, s * 0.018)
        # Relaxed arms + articulated forearms & hands
        ir[7, fi] = q_euler(s * 0.032, 0.0, math.radians(-3.0))
        ir[8, fi] = q_euler(math.radians(-10.0) - s * 0.025, 0.0, 0.0)
        ir[9, fi] = q_euler(s * 0.04, 0.0, math.radians(-4.0) * c)
        ir[11, fi] = q_euler(-s * 0.032, 0.0, math.radians(3.0))
        ir[12, fi] = q_euler(math.radians(-10.0) + s * 0.025, 0.0, 0.0)
        ir[13, fi] = q_euler(-s * 0.04, 0.0, math.radians(4.0) * c)

    # --- Walk (1.05s) ---
    wt, wr, wh = make_clip(1.05)
    leg_amp = math.radians(17.0 if is_robed else 24.0)
    knee_amp = math.radians(24.0 if is_robed else 36.0)
    foot_amp = math.radians(14.0 if is_robed else 20.0)
    arm_amp_l = math.radians(10.0 if carry_l else (19.0 if is_robed else 24.0))
    arm_amp_r = math.radians(10.0 if carry_r else (19.0 if is_robed else 24.0))

    for fi in range(n_frames):
        ph = (fi / (n_frames - 1)) * 2.0 * math.pi
        s = math.sin(ph)
        c = math.cos(ph)
        s2 = math.sin(ph * 2.0)

        # Double-frequency hip bounce + lateral weight shift + pelvic yaw/tilt
        wh[fi, 1] += abs(s) * 0.034 - 0.012
        wh[fi, 0] += c * 0.016
        wr[1, fi] = q_euler(0.03 + s2 * 0.018, s * 0.10, c * 0.032)
        wr[2, fi] = q_euler(0.035, -s * 0.075, -c * 0.024)
        wr[3, fi] = q_euler(0.025, -s * 0.095, -c * 0.014)
        wr[4, fi] = q_euler(-0.015, s * 0.035, 0.0)
        wr[5, fi] = q_euler(-0.02, s * 0.048, 0.0)

        # Shoulders counter-rotate subtly with arm swing
        wr[6, fi] = q_euler(s * 0.06, -s * 0.05, 0.0)
        wr[10, fi] = q_euler(-s * 0.06, s * 0.05, 0.0)

        # Left leg (Thigh, Shin knee lift, Foot heel-strike/toe-off)
        lift_l = max(0.0, math.sin(ph + 0.55))
        wr[14, fi] = q_euler(-s * leg_amp, 0.0, 0.0)
        wr[15, fi] = q_euler(lift_l * knee_amp, 0.0, 0.0)
        wr[16, fi] = q_euler(-s * foot_amp * 0.55 + lift_l * math.radians(10.0), 0.0, 0.0)

        # Right leg (opposite phase)
        lift_r = max(0.0, math.sin(ph + math.pi + 0.55))
        wr[17, fi] = q_euler(s * leg_amp, 0.0, 0.0)
        wr[18, fi] = q_euler(lift_r * knee_amp, 0.0, 0.0)
        wr[19, fi] = q_euler(s * foot_amp * 0.55 + lift_r * math.radians(10.0), 0.0, 0.0)

        # Left arm + forearm bend + wrist/hand articulation
        wr[7, fi] = q_euler(s * arm_amp_l, 0.0, math.radians(-4.0))
        elb_l = math.radians(-16.0) if carry_l else (math.radians(-14.0) - max(0.0, -s) * math.radians(24.0))
        wr[8, fi] = q_euler(elb_l, 0.0, 0.0)
        wr[9, fi] = q_euler(math.radians(4.0) * s if carry_l else math.radians(12.0) * c, 0.0, 0.0)

        # Right arm + forearm bend + wrist/hand articulation (kept upright for basket/jug/weapon)
        wr[11, fi] = q_euler(-s * arm_amp_r, 0.0, math.radians(4.0))
        elb_r = math.radians(-14.0) if carry_r else (math.radians(-14.0) - max(0.0, s) * math.radians(24.0))
        wr[12, fi] = q_euler(elb_r, 0.0, 0.0)
        wr[13, fi] = q_euler(math.radians(4.0) * -s if carry_r else math.radians(-12.0) * c, 0.0, 0.0)

    # --- Run (0.68s) ---
    rt, rr, rh = make_clip(0.68)
    r_leg = math.radians(24.0 if is_robed else 36.0)
    r_knee = math.radians(38.0 if is_robed else 58.0)
    r_arm_l = math.radians(18.0 if carry_l else 38.0)
    r_arm_r = math.radians(18.0 if carry_r else 38.0)

    for fi in range(n_frames):
        ph = (fi / (n_frames - 1)) * 2.0 * math.pi
        s = math.sin(ph)
        c = math.cos(ph)
        rh[fi, 1] += abs(s) * 0.068 - 0.02
        rr[1, fi] = q_euler(0.11, s * 0.14, c * 0.04)
        rr[2, fi] = q_euler(0.08, -s * 0.10, -c * 0.03)
        rr[3, fi] = q_euler(0.06, -s * 0.12, 0.0)
        rr[5, fi] = q_euler(-0.14, s * 0.06, 0.0)

        lift_l = max(0.0, math.sin(ph + 0.6))
        lift_r = max(0.0, math.sin(ph + math.pi + 0.6))
        rr[14, fi] = q_euler(-s * r_leg, 0.0, 0.0)
        rr[15, fi] = q_euler(lift_l * r_knee, 0.0, 0.0)
        rr[16, fi] = q_euler(-s * math.radians(18.0), 0.0, 0.0)
        rr[17, fi] = q_euler(s * r_leg, 0.0, 0.0)
        rr[18, fi] = q_euler(lift_r * r_knee, 0.0, 0.0)
        rr[19, fi] = q_euler(s * math.radians(18.0), 0.0, 0.0)

        rr[7, fi] = q_euler(s * r_arm_l, 0.0, math.radians(-6.0))
        rr[8, fi] = q_euler(math.radians(-42.0 if not carry_l else -22.0), 0.0, 0.0)
        rr[9, fi] = q_euler(math.radians(12.0) * s, 0.0, 0.0)
        rr[11, fi] = q_euler(-s * r_arm_r, 0.0, math.radians(6.0))
        rr[12, fi] = q_euler(math.radians(-42.0 if not carry_r else -22.0), 0.0, 0.0)
        rr[13, fi] = q_euler(math.radians(-12.0) * s, 0.0, 0.0)

    # Exact seamless loop endpoints
    for rots, hpos in ((ir, ih), (wr, wh), (rr, rh)):
        rots[:, -1] = rots[:, 0]
        hpos[-1] = hpos[0]

    return {
        "local_rest": local_rest,
        "Idle": {"times": it, "rot": ir, "hips_pos": ih},
        "Walk": {"times": wt, "rot": wr, "hips_pos": wh},
        "Run": {"times": rt, "rot": rr, "hips_pos": rh},
    }


def img_to_png_bytes(img: Image.Image) -> bytes:
    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def export_rigged_glb(
    out_path, name, verts, faces, normals, uvs, joints, weights,
    bone_pos, anims, albedo_img, normal_img, orm_img
):
    blob = bytearray()
    buffer_views = []
    accessors = []

    def add_bytes(data: bytes, target=None) -> int:
        while len(blob) % 4 != 0:
            blob.append(0)
        offset = len(blob)
        blob.extend(data)
        buffer_views.append(BufferView(buffer=0, byteOffset=offset, byteLength=len(data), target=target))
        return len(buffer_views) - 1

    def add_accessor(arr: np.ndarray, comp_type: int, acc_type: str, target=None, include_minmax: bool = False) -> int:
        bv_idx = add_bytes(arr.tobytes(), target=target)
        acc = Accessor(bufferView=bv_idx, componentType=comp_type, count=int(arr.shape[0]), type=acc_type)
        if include_minmax:
            if acc_type == "SCALAR":
                acc.min = [float(arr.min())]
                acc.max = [float(arr.max())]
            else:
                acc.min = [float(x) for x in arr.min(axis=0)]
                acc.max = [float(x) for x in arr.max(axis=0)]
        accessors.append(acc)
        return len(accessors) - 1

    idx_arr = faces.reshape(-1).astype(np.uint32)
    acc_idx = add_accessor(idx_arr, 5125, "SCALAR", target=34963, include_minmax=True)
    acc_pos = add_accessor(verts.astype(np.float32), 5126, "VEC3", target=34962, include_minmax=True)
    acc_nrm = add_accessor(normals.astype(np.float32), 5126, "VEC3", target=34962)
    acc_uv = add_accessor(uvs.astype(np.float32), 5126, "VEC2", target=34962)
    acc_jnt = add_accessor(joints.astype(np.uint8), 5121, "VEC4", target=34962)
    acc_wgt = add_accessor(weights.astype(np.float32), 5126, "VEC4", target=34962)

    # Column-major glTF 2.0 inverseBindMatrices
    ibms = np.zeros((NUM_BONES, 16), dtype=np.float32)
    for b in range(NUM_BONES):
        m = np.eye(4, dtype=np.float32)
        m[:3, 3] = -bone_pos[b]
        ibms[b] = m.T.reshape(16)
    acc_ibm = add_accessor(ibms, 5126, "MAT4")

    bv_albedo = add_bytes(img_to_png_bytes(albedo_img))
    bv_normal = add_bytes(img_to_png_bytes(normal_img))
    bv_orm = add_bytes(img_to_png_bytes(orm_img))

    images = [
        GLTFImage(bufferView=bv_albedo, mimeType="image/png", name=f"{name}_albedo"),
        GLTFImage(bufferView=bv_normal, mimeType="image/png", name=f"{name}_normal"),
        GLTFImage(bufferView=bv_orm, mimeType="image/png", name=f"{name}_orm"),
    ]
    samplers = [Sampler(magFilter=9729, minFilter=9987, wrapS=10497, wrapT=10497)]
    textures = [
        Texture(sampler=0, source=0),
        Texture(sampler=0, source=1),
        Texture(sampler=0, source=2),
    ]
    materials = [
        Material(
            name=f"{name}_PBR",
            pbrMetallicRoughness=PbrMetallicRoughness(
                baseColorTexture=TextureInfo(index=0),
                metallicFactor=1.0,
                roughnessFactor=1.0,
                metallicRoughnessTexture=TextureInfo(index=2),
            ),
            normalTexture=NormalMaterialTexture(index=1, scale=0.28),
            occlusionTexture=OcclusionTextureInfo(index=2, strength=0.55),
            doubleSided=True,
        )
    ]

    local_rest = anims["local_rest"]
    nodes = []
    children_map = {i: [] for i in range(NUM_BONES)}
    for b in range(1, NUM_BONES):
        children_map[BONE_PARENTS[b]].append(b)
    for b in range(NUM_BONES):
        nodes.append(
            Node(
                name=BONE_NAMES[b],
                translation=[float(x) for x in local_rest[b]],
                rotation=[0.0, 0.0, 0.0, 1.0],
                children=children_map[b] if children_map[b] else None,
            )
        )
    nodes.append(Node(name=f"{name}_Mesh", mesh=0, skin=0))
    mesh_node_idx = NUM_BONES

    skins = [Skin(name=f"{name}_Rig", inverseBindMatrices=acc_ibm, skeleton=0, joints=list(range(NUM_BONES)))]
    meshes = [
        Mesh(
            name=name,
            primitives=[
                Primitive(
                    attributes={
                        "POSITION": acc_pos,
                        "NORMAL": acc_nrm,
                        "TEXCOORD_0": acc_uv,
                        "JOINTS_0": acc_jnt,
                        "WEIGHTS_0": acc_wgt,
                    },
                    indices=acc_idx,
                    material=0,
                )
            ],
        )
    ]

    gltf_anims = []
    for anim_name in ("Idle", "Walk", "Run"):
        adata = anims[anim_name]
        acc_t = add_accessor(adata["times"], 5126, "SCALAR", include_minmax=True)
        a_samplers = []
        a_channels = []

        acc_hip = add_accessor(adata["hips_pos"].astype(np.float32), 5126, "VEC3")
        s_idx = len(a_samplers)
        a_samplers.append(AnimationSampler(input=acc_t, output=acc_hip, interpolation="LINEAR"))
        a_channels.append(AnimationChannel(sampler=s_idx, target=AnimationChannelTarget(node=1, path="translation")))

        for b in range(1, NUM_BONES):
            acc_r = add_accessor(adata["rot"][b].astype(np.float32), 5126, "VEC4")
            s_idx = len(a_samplers)
            a_samplers.append(AnimationSampler(input=acc_t, output=acc_r, interpolation="LINEAR"))
            a_channels.append(AnimationChannel(sampler=s_idx, target=AnimationChannelTarget(node=b, path="rotation")))

        gltf_anims.append(Animation(name=anim_name, samplers=a_samplers, channels=a_channels))

    gltf = GLTF2(
        asset={"version": "2.0", "generator": "BabelTower Colab 20-Bone Geodesic Pipeline v2"},
        scene=0,
        scenes=[Scene(nodes=[0, mesh_node_idx])],
        nodes=nodes,
        meshes=meshes,
        skins=skins,
        animations=gltf_anims,
        materials=materials,
        textures=textures,
        images=images,
        samplers=samplers,
        accessors=accessors,
        bufferViews=buffer_views,
        buffers=[Buffer(byteLength=len(blob))],
    )
    gltf.set_binary_blob(bytes(blob))
    gltf.save_binary(out_path)


def skin_pose_vertices(verts, normals, joints, weights, bone_pos, local_rest, rot_quats_frame, hips_pos_frame):
    world_mats = np.zeros((NUM_BONES, 4, 4), dtype=np.float32)
    for b in range(NUM_BONES):
        m = np.eye(4, dtype=np.float32)
        m[:3, :3] = Rotation.from_quat(rot_quats_frame[b]).as_matrix().astype(np.float32)
        m[:3, 3] = hips_pos_frame if b == 1 else local_rest[b]
        p = BONE_PARENTS[b]
        world_mats[b] = m if p < 0 else (world_mats[p] @ m)

    skin_mats = np.zeros((NUM_BONES, 4, 4), dtype=np.float32)
    for b in range(NUM_BONES):
        ibm = np.eye(4, dtype=np.float32)
        ibm[:3, 3] = -bone_pos[b]
        skin_mats[b] = world_mats[b] @ ibm

    v_h = np.concatenate([verts, np.ones((len(verts), 1), dtype=np.float32)], axis=1)
    out_v = np.zeros((len(verts), 3), dtype=np.float32)
    out_n = np.zeros((len(verts), 3), dtype=np.float32)
    for slot in range(4):
        j = joints[:, slot]
        wt = weights[:, slot:slot + 1]
        mats = skin_mats[j]
        out_v += wt * np.einsum("nij,nj->ni", mats[:, :3, :], v_h)
        out_n += wt * np.einsum("nij,nj->ni", mats[:, :3, :3], normals)
    out_n /= np.maximum(np.linalg.norm(out_n, axis=1, keepdims=True), 1e-6)
    return out_v, out_n


def render_character_pbr(verts, faces, normals, uvs, albedo_arr, orm_arr, yaw_deg=0.0, width=280, height=400) -> Image.Image:
    ang = math.radians(yaw_deg)
    ca, sa = math.cos(ang), math.sin(ang)
    rot_y = np.array([[ca, 0.0, sa], [0.0, 1.0, 0.0], [-sa, 0.0, ca]], dtype=np.float32)
    H = max(float(verts[:, 1].max()), 1.0)
    vp = verts @ rot_y.T
    np_rot = normals @ rot_y.T

    bg_y = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None]
    bg_top = np.array([0.16, 0.14, 0.13], dtype=np.float32)
    bg_bot = np.array([0.26, 0.21, 0.16], dtype=np.float32)
    img = np.repeat(bg_top * (1.0 - bg_y[..., None]) + bg_bot * bg_y[..., None], width, axis=1)

    scale = (height * 0.78) / H
    sx = vp[:, 0] * scale + width * 0.5
    sy = height * 0.88 - vp[:, 1] * scale
    sz = vp[:, 2]

    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    sd = ((xx - width * 0.5) / (width * 0.22)) ** 2 + ((yy - height * 0.88) / (height * 0.025)) ** 2
    img *= (1.0 - np.exp(-sd * 1.8)[..., None] * 0.45)

    zbuf = np.full((height, width), -1e9, dtype=np.float32)
    l_key = np.array([0.55, 0.62, 0.56], dtype=np.float32); l_key /= np.linalg.norm(l_key)
    l_fill = np.array([-0.68, 0.25, 0.45], dtype=np.float32); l_fill /= np.linalg.norm(l_fill)
    l_rim = np.array([-0.35, 0.55, -0.75], dtype=np.float32); l_rim /= np.linalg.norm(l_rim)
    view_dir = np.array([0.0, 0.0, 1.0], dtype=np.float32)
    key_col = np.array([1.55, 1.36, 1.10], dtype=np.float32)
    fill_col = np.array([0.46, 0.52, 0.62], dtype=np.float32)
    rim_col = np.array([0.85, 0.78, 0.68], dtype=np.float32)

    tex_h, tex_w = albedo_arr.shape[0], albedo_arr.shape[1]
    for f in faces:
        a, b, c = f[0], f[1], f[2]
        p0x, p0y, p0z = sx[a], sy[a], sz[a]
        p1x, p1y, p1z = sx[b], sy[b], sz[b]
        p2x, p2y, p2z = sx[c], sy[c], sz[c]
        min_x = max(0, int(math.floor(min(p0x, p1x, p2x))))
        max_x = min(width - 1, int(math.ceil(max(p0x, p1x, p2x))))
        min_y = max(0, int(math.floor(min(p0y, p1y, p2y))))
        max_y = min(height - 1, int(math.ceil(max(p0y, p1y, p2y))))
        if min_x > max_x or min_y > max_y:
            continue
        denom = (p1y - p2y) * (p0x - p2x) + (p2x - p1x) * (p0y - p2y)
        if abs(denom) < 1e-4:
            continue
        xs = np.arange(min_x, max_x + 1, dtype=np.float32)
        ys = np.arange(min_y, max_y + 1, dtype=np.float32)
        gx, gy = np.meshgrid(xs, ys)
        w0 = ((p1y - p2y) * (gx - p2x) + (p2x - p1x) * (gy - p2y)) / denom
        w1 = ((p2y - p0y) * (gx - p2x) + (p0x - p2x) * (gy - p2y)) / denom
        w2 = 1.0 - w0 - w1
        inside = (w0 >= 0.0) & (w1 >= 0.0) & (w2 >= 0.0)
        if not inside.any():
            continue
        w0i, w1i, w2i = w0[inside], w1[inside], w2[inside]
        zz = w0i * p0z + w1i * p1z + w2i * p2z
        iy = np.broadcast_to(ys[:, None], gx.shape)[inside].astype(np.int32)
        ix = np.broadcast_to(xs[None, :], gx.shape)[inside].astype(np.int32)
        vis = zz > zbuf[iy, ix]
        if not vis.any():
            continue
        w0v, w1v, w2v = w0i[vis], w1i[vis], w2i[vis]
        iyv, ixv, zzv = iy[vis], ix[vis], zz[vis]
        zbuf[iyv, ixv] = zzv

        nn = w0v[:, None] * np_rot[a] + w1v[:, None] * np_rot[b] + w2v[:, None] * np_rot[c]
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-6)
        nn = np.where((nn[:, 2:3] < 0.0), -nn, nn)

        uvp = w0v[:, None] * uvs[a] + w1v[:, None] * uvs[b] + w2v[:, None] * uvs[c]
        tx = np.clip((uvp[:, 0] * (tex_w - 1)).astype(np.int32), 0, tex_w - 1)
        ty = np.clip((uvp[:, 1] * (tex_h - 1)).astype(np.int32), 0, tex_h - 1)
        base_srgb = albedo_arr[ty, tx]
        orm = orm_arr[ty, tx]
        ao = orm[:, 0:1]
        rough = np.clip(orm[:, 1:2], 0.25, 0.98)
        metal = orm[:, 2:3]
        albedo_lin = np.power(np.clip(base_srgb, 0.0, 1.0), 2.2)

        ndl_k = np.clip(nn @ l_key, 0.0, 1.0)[:, None]
        ndl_f = np.clip(nn @ l_fill, 0.0, 1.0)[:, None]
        ndl_r = np.clip(nn @ l_rim, 0.0, 1.0)[:, None]
        ndv = np.clip(nn[:, 2:3], 0.001, 1.0)
        h_vec = l_key + view_dir; h_vec /= np.linalg.norm(h_vec)
        ndh = np.clip(nn @ h_vec, 0.0, 1.0)[:, None]
        a2 = (rough * rough) ** 2
        D = a2 / np.maximum(math.pi * (ndh * ndh * (a2 - 1.0) + 1.0) ** 2, 1e-5)
        f0 = 0.04 * (1.0 - metal) + albedo_lin * metal
        F = f0 + (1.0 - f0) * np.power(1.0 - ndv, 5.0)
        spec = np.minimum(D * F * 0.22, 2.5) * ndl_k * key_col
        diffuse = albedo_lin * (1.0 - metal) / math.pi
        rim_t = np.power(1.0 - ndv, 2.8) * (0.35 + 0.65 * ndl_r) * rim_col * 0.35
        col_lin = albedo_lin * 0.22 * ao + diffuse * (ndl_k * key_col + ndl_f * fill_col) * ao + spec + rim_t
        col_aces = (col_lin * (2.51 * col_lin + 0.03)) / (col_lin * (2.43 * col_lin + 0.59) + 0.14)
        img[iyv, ixv] = np.power(np.clip(col_aces, 0.0, 1.0), 1.0 / 2.2)

    return Image.fromarray((np.clip(img, 0.0, 1.0) * 255.0).astype(np.uint8), mode="RGB")


def main():
    t0 = time.time()
    os.makedirs(OUT_NPCS, exist_ok=True)
    os.makedirs(OUT_RENDERS, exist_ok=True)
    print(f"=== BabelTower Colab 20-Bone Geodesic Pipeline v2 (xatlas={HAS_XATLAS}, torch={HAS_TORCH}, device={DEVICE}) ===")

    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 17)
        font_sm = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 13)
    except Exception:
        font = ImageFont.load_default()
        font_sm = font

    tile_w, tile_h = 280, 420
    sheet = Image.new("RGB", (tile_w * 3 * 2, tile_h * 3), (24, 20, 17))
    s_draw = ImageDraw.Draw(sheet)

    gw, gh = 260, 380
    gait_sheet = Image.new("RGB", (gw * 4, gh * 6 + 34), (24, 20, 17))
    g_draw = ImageDraw.Draw(gait_sheet)
    g_draw.text((14, 8), "20-BONE GEODESIC WALK CYCLE  ·  0% Heel Strike  |  25% Passing  |  50% Mid-Stride  |  75% Push-Off", fill=(236, 200, 138), font=font)

    for idx, (arch_id, label, is_guard) in enumerate(ARCHETYPES):
        in_path = os.path.join(IN_DIR, f"{arch_id}.glb")
        out_path = os.path.join(OUT_NPCS, f"{arch_id}.glb")
        ta = time.time()

        src_mesh, src_vcol, src_normals = load_source_glb(in_path)
        sm_mesh, sm_normals = clean_and_smooth(src_mesh)
        verts, faces, uvs, vcol, orig_n, smooth_n = unwrap_uvs(
            np.asarray(sm_mesh.vertices, dtype=np.float32),
            np.asarray(sm_mesh.faces, dtype=np.int32),
            src_vcol,
            src_normals,
            sm_normals,
        )

        albedo_img, normal_img, orm_img = bake_pbr_textures(verts, faces, uvs, vcol, orig_n, smooth_n, is_guard, TEX_SIZE)
        albedo_arr = np.asarray(albedo_img, dtype=np.float32) / 255.0
        orm_arr = np.asarray(orm_img, dtype=np.float32) / 255.0

        H = float(verts[:, 1].max() - verts[:, 1].min())
        bone_pos = fit_20_bone_positions(verts, H)
        joints, weights = compute_geodesic_weights(verts, faces, bone_pos, H, arch_id)
        anims = generate_animations(bone_pos, arch_id)

        export_rigged_glb(
            out_path, arch_id, verts, faces, smooth_n, uvs, joints, weights,
            bone_pos, anims, albedo_img, normal_img, orm_img,
        )
        size_kb = os.path.getsize(out_path) / 1024.0

        # Render 4-frame Walk gait cycle (frames 0, 6, 12, 18) angled 42° 3/4 view
        walk_frames = [(0, "0% HEEL"), (6, "25% PASS"), (12, "50% STRIDE"), (18, "75% PUSH")]
        for fi_idx, (fr, tag) in enumerate(walk_frames):
            pv, pn = skin_pose_vertices(
                verts, smooth_n, joints, weights, bone_pos, anims["local_rest"],
                anims["Walk"]["rot"][:, fr], anims["Walk"]["hips_pos"][fr],
            )
            g_img = render_character_pbr(pv, faces, pn, uvs, albedo_arr, orm_arr, yaw_deg=42.0, width=gw, height=gh)
            gx0, gy0 = fi_idx * gw, 34 + idx * gh
            gait_sheet.paste(g_img, (gx0, gy0))
            if fi_idx == 0:
                g_draw.text((gx0 + 10, gy0 + 8), label, fill=(236, 200, 138), font=font)
            g_draw.text((gx0 + 10, gy0 + gh - 22), tag, fill=(210, 195, 170), font=font_sm)

        # Render turnaround sheet (Front, 3/4 Walk frame 6, Back)
        pv6, pn6 = skin_pose_vertices(
            verts, smooth_n, joints, weights, bone_pos, anims["local_rest"],
            anims["Walk"]["rot"][:, 6], anims["Walk"]["hips_pos"][6],
        )
        img_f = render_character_pbr(verts, faces, smooth_n, uvs, albedo_arr, orm_arr, yaw_deg=0.0, width=tile_w, height=tile_h)
        img_34 = render_character_pbr(pv6, faces, pn6, uvs, albedo_arr, orm_arr, yaw_deg=35.0, width=tile_w, height=tile_h)
        img_b = render_character_pbr(verts, faces, smooth_n, uvs, albedo_arr, orm_arr, yaw_deg=180.0, width=tile_w, height=tile_h)

        row = idx // 2
        col_block = (idx % 2) * 3
        sheet.paste(img_f, (col_block * tile_w, row * tile_h))
        sheet.paste(img_34, ((col_block + 1) * tile_w, row * tile_h))
        sheet.paste(img_b, ((col_block + 2) * tile_w, row * tile_h))
        x0, y0 = col_block * tile_w, row * tile_h
        s_draw.rectangle([x0, y0, x0 + tile_w * 3, y0 + 30], fill=(18, 14, 11))
        s_draw.text((x0 + 10, y0 + 6), f"{label}  ·  20 bones · Idle/Walk/Run · Matte PBR", fill=(236, 200, 138), font=font)
        for sub_i, tag in enumerate(("FRONT", "3/4 WALK", "BACK")):
            s_draw.text((x0 + sub_i * tile_w + 10, y0 + tile_h - 22), tag, fill=(210, 195, 170), font=font_sm)

        print(f"[OK] {arch_id:14s} | verts={len(verts):5d} H={H:.2f}m | 20 bones | Idle+Walk+Run | {size_kb:.0f} KB | {time.time()-ta:.1f}s")

    sheet_path = os.path.join(OUT_RENDERS, "characters_sheet.png")
    gait_path = os.path.join(OUT_RENDERS, "characters_gait_sheet.png")
    sheet.save(sheet_path)
    gait_sheet.save(gait_path)
    print(f"=== Saved {sheet_path} and {gait_path} in {time.time()-t0:.1f}s ===")


if __name__ == "__main__":
    main()
