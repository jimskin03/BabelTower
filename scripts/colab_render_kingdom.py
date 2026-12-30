"""
Build and studio-render a grand, ornate, floating Kingdom of Heaven celestial citadel (.glb)
on Google Colab. Designed with multi-tiered alabaster/pearl colonnades, ornate underside filigree,
ribbed golden domes, soaring gothic-celestial spires, flying buttresses, triumphal gatehouses,
and luminous sapphire-gold cathedral windows.

Outputs:
  /content/kingdom_of_heaven.glb
  /content/kingdom_of_heaven_render.png
"""

import math
import os
import numpy as np
import trimesh
from PIL import Image, ImageDraw

OUT_GLB = "/content/kingdom_of_heaven.glb"
OUT_RENDER = "/content/kingdom_of_heaven_render.png"

# Rich celestial palette (RGBA uint8) for dramatic sunlit sculptural beauty
PEARL = np.array([252, 247, 234, 255], dtype=np.uint8)
ALABASTER = np.array([242, 234, 214, 255], dtype=np.uint8)
MARBLE_SHADOW = np.array([212, 200, 178, 255], dtype=np.uint8)
GOLD = np.array([242, 192, 82, 255], dtype=np.uint8)
GOLD_BRIGHT = np.array([255, 224, 128, 255], dtype=np.uint8)
GOLD_ANTIQUE = np.array([186, 134, 48, 255], dtype=np.uint8)
ROSE_GOLD = np.array([238, 178, 108, 255], dtype=np.uint8)
SKY_GLASS = np.array([188, 222, 248, 255], dtype=np.uint8)
GATE_GLOW = np.array([255, 250, 220, 255], dtype=np.uint8)


def paint(mesh: trimesh.Trimesh, color: np.ndarray) -> trimesh.Trimesh:
    m = mesh.copy()
    vc = np.tile(color, (len(m.vertices), 1))
    m.visual = trimesh.visual.ColorVisuals(mesh=m, vertex_colors=vc)
    return m


def _frustum(r_bot, r_top, h, segs=24):
    verts = []
    faces = []
    hh = h * 0.5
    for i in range(segs):
        a = (i / segs) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        verts.append([sa * r_bot, -hh, ca * r_bot])
        verts.append([sa * r_top, hh, ca * r_top])
    c_bot = len(verts)
    verts.append([0.0, -hh, 0.0])
    c_top = len(verts)
    verts.append([0.0, hh, 0.0])
    for i in range(segs):
        j = (i + 1) % segs
        b0, t0 = i * 2, i * 2 + 1
        b1, t1 = j * 2, j * 2 + 1
        faces.append([b0, b1, t1])
        faces.append([b0, t1, t0])
        faces.append([c_bot, b1, b0])
        faces.append([c_top, t0, t1])
    m = trimesh.Trimesh(vertices=np.array(verts), faces=np.array(faces), process=False)
    m.fix_normals()
    return m


def make_cyl(r_top, r_bot, h, pos, segs=24, color=ALABASTER):
    m = _frustum(r_bot, r_top, h, segs)
    m.apply_translation(pos)
    return paint(m, color)


def make_ring_band(r_inner, r_outer, h, pos, segs=48, color=GOLD):
    verts = []
    faces = []
    hh = h * 0.5
    for i in range(segs):
        a = (i / segs) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        verts.append([sa * r_inner, -hh, ca * r_inner])
        verts.append([sa * r_outer, -hh, ca * r_outer])
        verts.append([sa * r_outer, hh, ca * r_outer])
        verts.append([sa * r_inner, hh, ca * r_inner])
    for i in range(segs):
        j = (i + 1) % segs
        o0, o1 = i * 4, j * 4
        # Outer
        faces += [[o0 + 1, o1 + 1, o1 + 2], [o0 + 1, o1 + 2, o0 + 2]]
        # Inner
        faces += [[o1 + 0, o0 + 0, o0 + 3], [o1 + 0, o0 + 3, o1 + 3]]
        # Top
        faces += [[o0 + 3, o0 + 2, o1 + 2], [o0 + 3, o1 + 2, o1 + 3]]
        # Bottom
        faces += [[o0 + 0, o1 + 0, o1 + 1], [o0 + 0, o1 + 1, o0 + 1]]
    m = trimesh.Trimesh(vertices=np.array(verts), faces=np.array(faces), process=False)
    m.apply_translation(pos)
    m.fix_normals()
    return paint(m, color)


def make_dome(radius, pos, segs=24, rings=12, stretch_y=1.22, color=GOLD, ribbed=True, onion=False):
    verts = []
    faces = []
    for ri in range(rings + 1):
        v = ri / rings
        phi = v * (math.pi * 0.5)
        if onion:
            # Graceful onion-bulb curve echoing classic celestial palaces
            bulb = 1.0 + 0.16 * math.sin(v * math.pi) * (1.0 - v * 0.55)
            ring_r = math.cos(phi) * radius * bulb
            y = (math.sin(phi) ** 0.92) * radius * stretch_y
        else:
            ring_r = math.cos(phi) * radius
            y = math.sin(phi) * radius * stretch_y
        for si in range(segs):
            a = (si / segs) * math.tau
            rib = (1.0 + 0.045 * abs(math.sin(a * segs * 0.25)) * math.cos(phi)) if ribbed else 1.0
            verts.append([math.sin(a) * ring_r * rib, y, math.cos(a) * ring_r * rib])
    c_idx = len(verts)
    verts.append([0.0, 0.0, 0.0])
    for ri in range(rings):
        for si in range(segs):
            sj = (si + 1) % segs
            p00 = ri * segs + si
            p10 = ri * segs + sj
            p01 = (ri + 1) * segs + si
            p11 = (ri + 1) * segs + sj
            faces.append([p00, p10, p11])
            faces.append([p00, p11, p01])
    for si in range(segs):
        sj = (si + 1) % segs
        faces.append([c_idx, sj, si])
    m = trimesh.Trimesh(vertices=np.array(verts), faces=np.array(faces), process=False)
    m.apply_translation(pos)
    m.fix_normals()
    return paint(m, color)


def make_box(size, pos, yaw=0.0, pitch=0.0, color=ALABASTER):
    m = trimesh.creation.box(extents=size)
    if abs(pitch) > 1e-5:
        m.apply_transform(trimesh.transformations.rotation_matrix(pitch, [1, 0, 0]))
    if abs(yaw) > 1e-5:
        m.apply_transform(trimesh.transformations.rotation_matrix(yaw, [0, 1, 0]))
    m.apply_translation(pos)
    return paint(m, color)


def make_spire_tower(
    r_base, h_shaft, pos, dome_color=GOLD, body_color=PEARL, segs=20,
    finial_h=9.0, onion=True, has_windows=True, has_collar=True
):
    parts = []
    px, py, pz = pos
    # Stepped antique-gold plinth
    parts.append(make_cyl(r_base * 1.18, r_base * 1.26, 1.0, [px, py + 0.5, pz], segs, GOLD_ANTIQUE))
    parts.append(make_cyl(r_base * 1.08, r_base * 1.16, 0.85, [px, py + 1.42, pz], segs, GOLD))

    # Main sculpted cylindrical drum
    y_body = py + 1.85
    parts.append(make_cyl(r_base * 0.94, r_base, h_shaft, [px, y_body + h_shaft * 0.5, pz], segs, body_color))

    # Ornamental mid-shaft cornice ring
    if has_collar and h_shaft > 9.0:
        parts.append(make_cyl(r_base * 1.06, r_base * 1.04, 0.75, [px, y_body + h_shaft * 0.52, pz], segs, GOLD))

    # Vertical pilasters & arched sapphire-white glowing celestial windows
    n_pil = max(6, min(14, segs // 2 + 2))
    for i in range(n_pil):
        a = (i / n_pil) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        rx = px + sa * (r_base * 0.97)
        rz = pz + ca * (r_base * 0.97)
        parts.append(make_box([r_base * 0.14, h_shaft * 0.92, r_base * 0.18], [rx, y_body + h_shaft * 0.5, rz], a, 0.0, MARBLE_SHADOW))
        if has_windows:
            wa = a + math.pi / n_pil
            wx = px + math.sin(wa) * (r_base * 0.96)
            wz = pz + math.cos(wa) * (r_base * 0.96)
            parts.append(make_box([r_base * 0.22, min(h_shaft * 0.34, 4.4), r_base * 0.10], [wx, y_body + h_shaft * 0.72, wz], wa, 0.0, SKY_GLASS))

    # Ornate golden crown cornice & balcony balustrade
    y_top = y_body + h_shaft
    parts.append(make_cyl(r_base * 1.12, r_base * 0.98, 0.95, [px, y_top + 0.48, pz], segs, GOLD))
    parts.append(make_ring_band(r_base * 0.98, r_base * 1.14, 0.75, [px, y_top + 1.25, pz], segs, GOLD_BRIGHT))

    # Ribbed golden dome (onion or classical hemispherical)
    y_dome_base = y_top + 0.92
    dome_stretch = 1.38 if onion else 1.18
    parts.append(make_dome(r_base * 1.0, [px, y_dome_base, pz], segs=segs, rings=10, stretch_y=dome_stretch, color=dome_color, onion=onion))

    # Lantern cupola + gleaming triple-tiered spire finial
    y_dome_top = y_dome_base + r_base * dome_stretch
    parts.append(make_cyl(r_base * 0.28, r_base * 0.36, finial_h * 0.28, [px, y_dome_top + finial_h * 0.12, pz], 12, PEARL))
    parts.append(make_dome(r_base * 0.30, [px, y_dome_top + finial_h * 0.24, pz], segs=12, rings=6, stretch_y=1.1, color=GOLD_BRIGHT, ribbed=False))
    parts.append(make_cyl(0.08, r_base * 0.20, finial_h * 0.65, [px, y_dome_top + finial_h * 0.68, pz], 8, GOLD_BRIGHT))
    # Star orb near top
    orb = trimesh.creation.icosphere(subdivisions=1, radius=max(0.28, r_base * 0.11))
    orb.apply_translation([px, y_dome_top + finial_h * 0.48, pz])
    parts.append(paint(orb, GATE_GLOW))
    return parts


def make_flying_buttress(p_outer, p_inner, thickness=0.65, color=GOLD):
    v0 = np.array(p_outer, dtype=np.float64)
    v1 = np.array(p_inner, dtype=np.float64)
    mid = (v0 + v1) * 0.5
    diff = v1 - v0
    length = float(np.linalg.norm(diff))
    yaw = math.atan2(diff[0], diff[2])
    horiz = math.hypot(diff[0], diff[2])
    pitch = -math.atan2(diff[1], max(horiz, 1e-4))
    return make_box([thickness, thickness * 1.3, length], mid.tolist(), yaw=yaw, pitch=pitch, color=color)


def build_kingdom():
    parts = []

    # 0. Sculpted underside foundation crown (looks majestic when viewed from below!)
    parts.append(make_cyl(36.0, 26.5, 4.0, [0, -2.0, 0], 56, ALABASTER))
    parts.append(make_cyl(26.5, 16.0, 3.8, [0, -5.9, 0], 48, GOLD_ANTIQUE))
    parts.append(make_cyl(16.0, 7.2, 3.2, [0, -9.4, 0], 36, MARBLE_SHADOW))
    parts.append(make_dome(7.2, [0, -10.8, 0], segs=24, rings=6, stretch_y=-0.62, color=GOLD_BRIGHT, ribbed=True))
    # Radial golden underside ribs
    for i in range(16):
        a = (i / 16.0) * math.tau
        parts.append(make_flying_buttress(
            [math.sin(a) * 35.0, -0.5, math.cos(a) * 35.0],
            [math.sin(a) * 9.0, -9.2, math.cos(a) * 9.0],
            thickness=0.95, color=GOLD
        ))

    # 1. Grand multi-tiered stepped marble & gold acropolis terraces
    parts.append(make_cyl(38.0, 36.2, 2.2, [0, 1.1, 0], 56, PEARL))
    parts.append(make_cyl(39.4, 38.2, 1.15, [0, 2.75, 0], 56, GOLD_BRIGHT))
    parts.append(make_ring_band(36.2, 38.6, 1.6, [0, 4.1, 0], 56, GOLD))
    # Main outer rampart deck
    parts.append(make_cyl(35.0, 36.4, 4.4, [0, 5.5, 0], 56, ALABASTER))
    parts.append(make_cyl(35.8, 35.0, 0.9, [0, 8.1, 0], 56, GOLD))
    # Second raised sanctuary terrace
    parts.append(make_cyl(27.2, 29.0, 5.6, [0, 11.3, 0], 48, PEARL))
    parts.append(make_cyl(28.0, 27.2, 1.0, [0, 14.5, 0], 48, GOLD_BRIGHT))
    # Third royal acropolis terrace
    parts.append(make_cyl(18.8, 20.6, 6.2, [0, 18.0, 0], 40, ALABASTER))
    parts.append(make_cyl(19.6, 18.8, 1.0, [0, 21.5, 0], 40, GOLD))
    # Inner cathedral pedestal
    parts.append(make_cyl(11.6, 13.0, 4.8, [0, 24.4, 0], 32, PEARL))
    parts.append(make_cyl(12.4, 11.6, 0.9, [0, 27.2, 0], 32, GOLD_BRIGHT))

    # 2. Perimeter colonnade (48 slender fluted columns around the outer & second terraces)
    for i in range(48):
        a = (i / 48.0) * math.tau
        px, pz = math.sin(a) * 35.0, math.cos(a) * 35.0
        parts.append(make_cyl(0.42, 0.52, 5.2, [px, 5.6, pz], 10, GOLD_BRIGHT if i % 4 == 0 else PEARL))
    for i in range(32):
        a = (i / 32.0) * math.tau
        px, pz = math.sin(a) * 27.4, math.cos(a) * 27.4
        parts.append(make_cyl(0.40, 0.48, 5.8, [px, 11.4, pz], 10, GOLD if i % 2 == 0 else PEARL))

    # 3. Four monumental cardinal Triumphal Gatehouses (N/S/E/W)
    for gi in range(4):
        ga = gi * math.pi * 0.5
        gx, gz = math.sin(ga) * 34.4, math.cos(ga) * 34.4
        parts.append(make_box([11.8, 11.8, 4.8], [gx, 8.8, gz], ga, 0.0, PEARL))
        parts.append(make_box([12.8, 1.25, 5.6], [gx, 15.0, gz], ga, 0.0, GOLD_BRIGHT))
        parts.append(make_box([9.2, 4.2, 4.2], [gx, 17.6, gz], ga, 0.0, ALABASTER))
        parts.append(make_box([10.0, 1.0, 4.8], [gx, 20.0, gz], ga, 0.0, GOLD))
        # Glowing pearl gateway opening
        ax, az = math.sin(ga) * 36.2, math.cos(ga) * 36.2
        parts.append(make_box([5.8, 9.2, 1.6], [ax, 7.6, az], ga, 0.0, GATE_GLOW))
        # Flanking grand twin gatehouse spires
        for side in (-6.2, 6.2):
            tx = gx + math.cos(ga) * side
            tz = gz - math.sin(ga) * side
            parts.extend(make_spire_tower(
                2.05, 13.8, [tx, 3.3, tz],
                dome_color=GOLD_BRIGHT, body_color=PEARL, segs=16, finial_h=7.8, onion=True
            ))

    # 4. Outer ring of 16 domed celestial pavilions (between gatehouses)
    for i in range(16):
        a = (i / 16.0) * math.tau + math.pi / 16.0
        if min(abs((a - k * math.pi * 0.5 + math.pi) % math.tau - math.pi) for k in range(4)) < 0.25:
            continue
        px, pz = math.sin(a) * 31.2, math.cos(a) * 31.2
        h = 10.6 + (i % 2) * 3.4
        dc = ROSE_GOLD if i % 3 == 0 else GOLD
        parts.extend(make_spire_tower(
            2.15, h, [px, 8.2, pz],
            dome_color=dc, body_color=PEARL, segs=16, finial_h=6.8, onion=True
        ))

    # 5. Second ring of 12 soaring cathedral towers + flying buttresses to inner sanctuary
    for i in range(12):
        a = (i / 12.0) * math.tau + math.pi / 12.0
        px, pz = math.sin(a) * 21.6, math.cos(a) * 21.6
        h = 16.5 + (i % 2) * 4.5
        dc = GOLD_BRIGHT if i % 2 == 0 else ROSE_GOLD
        parts.extend(make_spire_tower(
            2.85, h, [px, 14.6, pz],
            dome_color=dc, body_color=ALABASTER, segs=18, finial_h=9.5, onion=True
        ))
        # Flying buttress arch toward third terrace
        parts.append(make_flying_buttress(
            [px * 0.90, 26.5, pz * 0.90],
            [math.sin(a) * 14.2, 31.5, math.cos(a) * 14.2],
            thickness=0.85, color=GOLD
        ))

    # 6. Inner crown of 8 graceful minaret spires flanking the Great Cathedral
    for i in range(8):
        a = (i / 8.0) * math.tau
        px, pz = math.sin(a) * 12.2, math.cos(a) * 12.2
        h = 24.5 + (i % 2) * 4.8
        parts.extend(make_spire_tower(
            2.15, h, [px, 21.6, pz],
            dome_color=GOLD_BRIGHT, body_color=PEARL, segs=16, finial_h=12.5, onion=True
        ))
        parts.append(make_flying_buttress(
            [px * 0.88, 37.5, pz * 0.88],
            [math.sin(a) * 6.8, 43.0, math.cos(a) * 6.8],
            thickness=0.75, color=GOLD_BRIGHT
        ))

    # 7. Monumental Central Grand Cathedral & Soaring Celestial Crown Spire
    parts.extend(make_spire_tower(
        7.8, 22.0, [0, 27.2, 0],
        dome_color=GOLD_BRIGHT, body_color=PEARL, segs=28, finial_h=24.0, onion=True
    ))

    # Concatenate preserving vertex colors
    mesh = trimesh.util.concatenate(parts)
    # Shift bottom terrace datum (y=0) cleanly so underside hangs down to ~-15m
    # Keep XZ centered precisely on (0, 0)
    bounds = mesh.bounds
    cx = (bounds[0][0] + bounds[1][0]) * 0.5
    cz = (bounds[0][2] + bounds[1][2]) * 0.5
    mesh.apply_translation([-cx, 0.0, -cz])
    print(f"Built GRAND Kingdom of Heaven: {len(mesh.vertices)} verts, {len(mesh.faces)} tris, "
          f"width={bounds[1][0]-bounds[0][0]:.1f}m, y=[{mesh.bounds[0][1]:.1f}m, {mesh.bounds[1][1]:.1f}m]")
    return mesh


def render_view(mesh: trimesh.Trimesh, cam_pos, target, w=640, h=480, fov_deg=44.0):
    verts = mesh.vertices.astype(np.float32)
    faces = mesh.faces
    vcols = mesh.visual.vertex_colors[:, :3].astype(np.float32) / 255.0

    cam_pos = np.array(cam_pos, dtype=np.float32)
    target = np.array(target, dtype=np.float32)
    fwd = target - cam_pos
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, np.array([0, 1, 0], dtype=np.float32))
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)

    dv = verts - cam_pos
    cx = dv @ right
    cy = dv @ up
    cz = dv @ fwd

    f = (h * 0.5) / math.tan(math.radians(fov_deg * 0.5))
    sx = (cx / np.maximum(cz, 0.1)) * f + w * 0.5
    sy = (-cy / np.maximum(cz, 0.1)) * f + h * 0.5

    v0 = verts[faces[:, 0]]
    v1 = verts[faces[:, 1]]
    v2 = verts[faces[:, 2]]
    fn = np.cross(v1 - v0, v2 - v0)
    fl = np.linalg.norm(fn, axis=1, keepdims=True)
    fn = fn / np.maximum(fl, 1e-6)

    l_key = np.array([0.55, 0.72, 0.42], dtype=np.float32)
    l_key /= np.linalg.norm(l_key)
    l_fill = np.array([-0.6, 0.25, -0.45], dtype=np.float32)
    l_fill /= np.linalg.norm(l_fill)

    ndotl = np.clip(fn @ l_key, 0.0, 1.0)
    ndotf = np.clip(fn @ l_fill, 0.0, 1.0)
    fcol = (vcols[faces[:, 0]] + vcols[faces[:, 1]] + vcols[faces[:, 2]]) / 3.0
    shaded = np.clip(fcol * (0.44 + 0.62 * ndotl[:, None] + 0.20 * ndotf[:, None]), 0.0, 1.0)

    depth = (cz[faces[:, 0]] + cz[faces[:, 1]] + cz[faces[:, 2]]) / 3.0
    valid = (cz[faces[:, 0]] > 0.5) & (cz[faces[:, 1]] > 0.5) & (cz[faces[:, 2]] > 0.5)
    order = np.where(valid)[0]
    order = order[np.argsort(-depth[order])]

    # Luminous celestial sky gradient backdrop
    bg = np.zeros((h, w, 3), dtype=np.uint8)
    for y in range(h):
        t = y / max(1, h - 1)
        r = int(66 + (222 - 66) * t)
        g = int(102 + (200 - 102) * t)
        b = int(156 + (158 - 156) * t)
        bg[y, :, :] = (r, g, b)

    img = Image.fromarray(bg, "RGB")
    draw = ImageDraw.Draw(img)
    for fi in order:
        i0, i1, i2 = faces[fi]
        pts = [(float(sx[i0]), float(sy[i0])), (float(sx[i1]), float(sy[i1])), (float(sx[i2]), float(sy[i2]))]
        c = (int(shaded[fi, 0] * 255), int(shaded[fi, 1] * 255), int(shaded[fi, 2] * 255))
        draw.polygon(pts, fill=c)
    return img


def main():
    mesh = build_kingdom()
    mesh.export(OUT_GLB)
    size_kb = os.path.getsize(OUT_GLB) / 1024.0
    print(f"Exported {OUT_GLB} ({size_kb:.1f} KB)")

    im_front = render_view(mesh, [0, 26, 134], [0, 32, 0], 640, 480)
    im_low = render_view(mesh, [42, -18, 120], [0, 26, 0], 640, 480)
    im_top = render_view(mesh, [68, 118, 86], [0, 22, 0], 640, 480)

    sheet = Image.new("RGB", (640 * 3, 520), (20, 18, 24))
    sheet.paste(im_front, (0, 40))
    sheet.paste(im_low, (640, 40))
    sheet.paste(im_top, (1280, 40))
    d = ImageDraw.Draw(sheet)
    d.text((16, 12), "Front Hero View (Grand Gatehouses & Spire)", fill=(252, 220, 132))
    d.text((656, 12), "Low-Angle Summit View (Underside Crown & Ribs)", fill=(252, 220, 132))
    d.text((1296, 12), "Aerial View (Concentric Domes & Flying Buttresses)", fill=(252, 220, 132))
    sheet.save(OUT_RENDER)
    print(f"Saved preview render {OUT_RENDER}")


if __name__ == "__main__":
    main()
