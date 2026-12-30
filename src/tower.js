import * as THREE from 'three';

// Apply world-space planar/box UVs so masonry blocks always stay crisp and unstretched
function applyBoxUVs(geometry, tileSize = 10) {
  geometry.computeVertexNormals();
  const pos = geometry.attributes.position;
  const norm = geometry.attributes.normal;
  const uvs = new Float32Array(pos.count * 2);
  for (let i = 0; i < pos.count; i++) {
    const x = pos.getX(i);
    const y = pos.getY(i);
    const z = pos.getZ(i);
    const nx = Math.abs(norm.getX(i));
    const ny = Math.abs(norm.getY(i));
    const nz = Math.abs(norm.getZ(i));
    if (ny >= nx && ny >= nz) {
      uvs[i * 2] = x / tileSize;
      uvs[i * 2 + 1] = z / tileSize;
    } else if (nx >= nz) {
      uvs[i * 2] = z / tileSize;
      uvs[i * 2 + 1] = y / tileSize;
    } else {
      uvs[i * 2] = x / tileSize;
      uvs[i * 2 + 1] = y / tileSize;
    }
  }
  geometry.setAttribute('uv', new THREE.BufferAttribute(uvs, 2));
  return geometry;
}

// Shared spiral ramp math so ramp geometry, workers, parapet, and waypoints align perfectly
export const RAMP_START_THETA = 1.42; // front-right ground entry
export const RAMP_TOTAL_TURNS = 5.15;
export const RAMP_MAX_HEIGHT = 89.0;
export const RAMP_WIDTH = 5.4;

export function getRampPoint(t) {
  // t in [0, 1]
  const totalAngle = RAMP_TOTAL_TURNS * Math.PI * 2;
  const theta = RAMP_START_THETA - t * totalAngle; // sweeps right-to-left across front face (z > 0)

  // Faster climb on very first segment so the front-center ground portal (theta = 0) has clean clearance
  let y;
  if (t < 0.044) {
    // theta from 1.42 to 0 -> y from 0 to 7.6m
    y = (t / 0.044) * 7.6;
  } else {
    const u = (t - 0.044) / (1 - 0.044);
    y = 7.6 + u * (RAMP_MAX_HEIGHT - 7.6);
  }

  // Match outer wall radius of the 7 battered tiers seamlessly
  const r = THREE.MathUtils.lerp(45.2, 16.0, Math.pow(t, 0.92));
  return {
    theta,
    y,
    r,
    x: Math.sin(theta) * r,
    z: Math.cos(theta) * r,
  };
}

export const TIERS = [
  { y0: 0, h: 16, rBot: 42.6, rTop: 40.4, rInner: 34.4, segs: 36, portals: [0, Math.PI * 0.5, Math.PI, -Math.PI * 0.5], isBase: true },
  { y0: 16, h: 14, rBot: 38.0, rTop: 35.8, rInner: 30.2, segs: 32, windowsEvery: 2, doorways: [0, Math.PI, Math.PI * 0.5, -Math.PI * 0.5] },
  { y0: 30, h: 14, rBot: 33.4, rTop: 31.3, rInner: 26.0, segs: 28, windowsEvery: 2, doorways: [0, Math.PI, Math.PI * 0.5, -Math.PI * 0.5] },
  { y0: 44, h: 13, rBot: 28.9, rTop: 27.0, rInner: 22.0, segs: 24, windowsEvery: 2, doorways: [0, Math.PI] },
  { y0: 57, h: 12, rBot: 24.6, rTop: 22.8, rInner: 18.2, segs: 22, windowsEvery: 2, doorways: [] },
  { y0: 69, h: 12, rBot: 20.6, rTop: 18.9, rInner: 14.6, segs: 20, windowsEvery: 2, doorways: [] },
  { y0: 81, h: 11, rBot: 16.9, rTop: 15.2, rInner: 11.4, segs: 16, windowsEvery: 2, doorways: [] },
];

function createBatteredWallSegment(rOutBot, rOutTop, rIn, y0, h, theta0, theta1, mat) {
  const geo = new THREE.BoxGeometry(1, 1, 1);
  // Build custom trapezoid prism for exact radial battered wall segment
  const c0 = Math.cos(theta0), s0 = Math.sin(theta0);
  const c1 = Math.cos(theta1), s1 = Math.sin(theta1);
  const y1 = y0 + h;

  const verts = [
    // bottom 0..3: in0, out0, out1, in1
    s0 * rIn, y0, c0 * rIn,
    s0 * rOutBot, y0, c0 * rOutBot,
    s1 * rOutBot, y0, c1 * rOutBot,
    s1 * rIn, y0, c1 * rIn,
    // top 4..7: in0, out0, out1, in1
    s0 * rIn, y1, c0 * rIn,
    s0 * rOutTop, y1, c0 * rOutTop,
    s1 * rOutTop, y1, c1 * rOutTop,
    s1 * rIn, y1, c1 * rIn,
  ];
  const idx = [
    // outer face
    1, 2, 6, 1, 6, 5,
    // inner face
    3, 0, 4, 3, 4, 7,
    // top face
    4, 5, 6, 4, 6, 7,
    // bottom face
    0, 3, 2, 0, 2, 1,
    // side 0
    0, 1, 5, 0, 5, 4,
    // side 1
    2, 3, 7, 2, 7, 6,
  ];
  geo.setAttribute('position', new THREE.Float32BufferAttribute(verts, 3));
  geo.setIndex(idx);
  // Crisp architectural box UV tiling scale (larger tileSize = colossal monumental stone scale)
  applyBoxUVs(geo, 15);
  const wallMatDS = mat.clone();
  wallMatDS.side = THREE.DoubleSide;
  const mesh = new THREE.Mesh(geo, wallMatDS);
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  return mesh;
}

function normalizeAngleDiff(a, b) {
  let d = a - b;
  while (d > Math.PI) d -= Math.PI * 2;
  while (d < -Math.PI) d += Math.PI * 2;
  return Math.abs(d);
}

// Continuous monolithic masonry parapet wall & solid retaining skirt along the spiral ramp
// Eliminates all floating/tilted domino boxes from the previous instanced approach!
function buildContinuousRampWall(rampPts, radialOffset, topOffsetFn, bottomOffsetFn, thickness, mat, skipPredicate) {
  const positions = [];
  const uvs = [];
  const indices = [];
  let accLen = 0;

  for (let i = 0; i < rampPts.length - 1; i++) {
    const p0 = rampPts[i];
    const p1 = rampPts[i + 1];
    const mid = p0.clone().add(p1).multiplyScalar(0.5);
    if (skipPredicate && skipPredicate(mid, i / rampPts.length)) continue;

    const segLen = p0.distanceTo(p1);
    const u0 = accLen / 11;
    const u1 = (accLen + segLen) / 11;
    accLen += segLen;

    const rad0 = new THREE.Vector3(p0.x, 0, p0.z).normalize();
    const rad1 = new THREE.Vector3(p1.x, 0, p1.z).normalize();

    const rIn0 = radialOffset - thickness * 0.5;
    const rOut0 = radialOffset + thickness * 0.5;

    const yTop0 = p0.y + topOffsetFn(p0, i / rampPts.length);
    const yBot0 = bottomOffsetFn(p0, i / rampPts.length);
    const yTop1 = p1.y + topOffsetFn(p1, (i + 1) / rampPts.length);
    const yBot1 = bottomOffsetFn(p1, (i + 1) / rampPts.length);

    const vBase = positions.length / 3;
    const pushV = (p, rOff, y) => {
      const rVec = new THREE.Vector3(p.x, 0, p.z).normalize();
      positions.push(p.x + rVec.x * rOff, y, p.z + rVec.z * rOff);
    };

    // 8 corners of a watertight trapezoidal wall segment:
    // outer face (0..3)
    pushV(p0, rOut0, yBot0);
    pushV(p1, rOut0, yBot1);
    pushV(p1, rOut0, yTop1);
    pushV(p0, rOut0, yTop0);
    // inner face (4..7)
    pushV(p0, rIn0, yBot0);
    pushV(p1, rIn0, yBot1);
    pushV(p1, rIn0, yTop1);
    pushV(p0, rIn0, yTop0);

    const h0 = Math.max(0.2, yTop0 - yBot0) / 11;
    const h1 = Math.max(0.2, yTop1 - yBot1) / 11;
    uvs.push(
      u0, 0, u1, 0, u1, h1, u0, h0,
      u0, 0, u1, 0, u1, h1, u0, h0
    );

    // Outer face
    indices.push(vBase + 0, vBase + 1, vBase + 2, vBase + 0, vBase + 2, vBase + 3);
    // Inner face
    indices.push(vBase + 5, vBase + 4, vBase + 7, vBase + 5, vBase + 7, vBase + 6);
    // Top cap
    indices.push(vBase + 3, vBase + 2, vBase + 6, vBase + 3, vBase + 6, vBase + 7);
    // Bottom cap
    indices.push(vBase + 4, vBase + 5, vBase + 1, vBase + 4, vBase + 1, vBase + 0);
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  const wallMatDS = mat.clone();
  wallMatDS.side = THREE.DoubleSide;
  const mesh = new THREE.Mesh(geo, wallMatDS);
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  return mesh;
}

function buildWalkableRibbon(points, halfWidth, mat, doubleSide = true) {
  const positions = [];
  const uvs = [];
  const indices = [];
  let accLen = 0;

  for (let i = 0; i < points.length; i++) {
    const p = points[i];
    if (i > 0) accLen += p.distanceTo(points[i - 1]);
    const prev = points[Math.max(0, i - 1)];
    const next = points[Math.min(points.length - 1, i + 1)];
    const tan = next.clone().sub(prev);
    tan.y = 0;
    if (tan.lengthSq() < 0.0001) tan.set(1, 0, 0);
    tan.normalize();
    const perp = new THREE.Vector3(-tan.z, 0, tan.x);

    const inner = p.clone().addScaledVector(perp, -halfWidth);
    const outer = p.clone().addScaledVector(perp, halfWidth);
    positions.push(inner.x, inner.y, inner.z, outer.x, outer.y, outer.z);
    uvs.push(0, accLen / 6.5, 1, accLen / 6.5);

    if (i < points.length - 1) {
      const a = i * 2;
      indices.push(a, a + 1, a + 2, a + 1, a + 3, a + 2);
    }
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  const matUse = doubleSide ? mat.clone() : mat;
  if (doubleSide) matUse.side = THREE.DoubleSide;
  const mesh = new THREE.Mesh(geo, matUse);
  mesh.receiveShadow = true;
  mesh.castShadow = true;
  return mesh;
}

function createCurvedStaircase(yStart, yEnd, radius, thetaStart, thetaEnd, width, mat) {
  const steps = 36;
  const pts = [];
  for (let i = 0; i <= steps; i++) {
    const t = i / steps;
    const th = THREE.MathUtils.lerp(thetaStart, thetaEnd, t);
    const y = THREE.MathUtils.lerp(yStart, yEnd, t);
    pts.push(new THREE.Vector3(Math.sin(th) * radius, y, Math.cos(th) * radius));
  }
  const deck = buildWalkableRibbon(pts, width * 0.5, mat, true);

  // Under-slab support thickness
  const group = new THREE.Group();
  group.add(deck);
  const riserGeo = new THREE.BoxGeometry(width, 0.55, 1.3);
  applyBoxUVs(riserGeo, 6);
  const risers = new THREE.InstancedMesh(riserGeo, mat, steps);
  risers.castShadow = true;
  risers.receiveShadow = true;
  const dummy = new THREE.Object3D();
  for (let i = 0; i < steps; i++) {
    const p = pts[i];
    const pNext = pts[i + 1];
    dummy.position.set((p.x + pNext.x) * 0.5, (p.y + pNext.y) * 0.5 - 0.35, (p.z + pNext.z) * 0.5);
    dummy.lookAt(pNext.x, dummy.position.y, pNext.z);
    dummy.updateMatrix();
    risers.setMatrixAt(i, dummy.matrix);
  }
  risers.instanceMatrix.needsUpdate = true;
  group.add(risers);

  return { group, deck };
}

function buildScaffoldingInstanced(woodMat) {
  const poleMatrices = [];
  const beamMatrices = [];
  const braceMatrices = [];
  const plankMatrices = [];

  const dummy = new THREE.Object3D();
  const addScaffoldBay = (cx, cz, yBot, levels, width, depth, yaw, levelH = 3.6) => {
    const cosY = Math.cos(yaw);
    const sinY = Math.sin(yaw);
    const toWorld = (lx, ly, lz) =>
      new THREE.Vector3(cx + lx * cosY + lz * sinY, yBot + ly, cz - lx * sinY + lz * cosY);

    const totalH = levels * levelH;
    const cols = 3;
    // Vertical poles
    for (let i = 0; i <= cols; i++) {
      const lx = -width * 0.5 + (i / cols) * width;
      for (const lz of [-depth * 0.5, depth * 0.5]) {
        const p = toWorld(lx, totalH * 0.5, lz);
        dummy.position.copy(p);
        dummy.rotation.set(0, yaw, 0);
        dummy.scale.set(0.22, totalH + 1.2, 0.22);
        dummy.updateMatrix();
        poleMatrices.push(dummy.matrix.clone());
      }
    }

    // Horizontal ledgers, cross-braces, and plank decks per level
    for (let l = 1; l <= levels; l++) {
      const ly = l * levelH;
      for (const lz of [-depth * 0.5, depth * 0.5]) {
        const p = toWorld(0, ly, lz);
        dummy.position.copy(p);
        dummy.rotation.set(0, yaw, 0);
        dummy.scale.set(width + 0.5, 0.18, 0.18);
        dummy.updateMatrix();
        beamMatrices.push(dummy.matrix.clone());
      }

      // Cross braces on front plane
      for (let i = 0; i < cols; i++) {
        const lx = -width * 0.5 + ((i + 0.5) / cols) * width;
        const p = toWorld(lx, ly - levelH * 0.5, depth * 0.5);
        dummy.position.copy(p);
        dummy.rotation.set(0, yaw, (i + l) % 2 === 0 ? 0.72 : -0.72);
        dummy.scale.set(width / cols * 1.4, 0.13, 0.13);
        dummy.updateMatrix();
        braceMatrices.push(dummy.matrix.clone());
      }

      // Walkable plank deck every other or top level
      if (l % 2 === 0 || l === levels) {
        const p = toWorld(0, ly + 0.08, 0);
        dummy.position.copy(p);
        dummy.rotation.set(0, yaw, 0);
        dummy.scale.set(width + 0.2, 0.14, depth + 0.15);
        dummy.updateMatrix();
        plankMatrices.push(dummy.matrix.clone());
      }
    }
  };

  // Match scaffolding placement directly to the reference photo!
  const specs = [
    // Lower-left monumental scaffold tower
    { theta: -0.58, r: 43.2, y: 0, levels: 9, w: 12.5, d: 3.4 },
    // Lower-right scaffold tower
    { theta: 0.92, r: 43.2, y: 0, levels: 7, w: 11.5, d: 3.4 },
    // Mid-right scaffold clinging up Tiers 2-3
    { theta: 0.68, r: 34.4, y: 26, levels: 7, w: 11.0, d: 3.2 },
    // Mid-left scaffold near Tier 3
    { theta: -0.92, r: 34.0, y: 30, levels: 7, w: 10.0, d: 3.2 },
    // Dense upper scaffolding enveloping Tiers 4-6 (front, left, right, back)
    { theta: 0.18, r: 24.4, y: 55, levels: 8, w: 16.0, d: 3.2 },
    { theta: -0.35, r: 24.4, y: 57, levels: 7, w: 13.0, d: 3.0 },
    { theta: 0.85, r: 24.2, y: 56, levels: 7, w: 12.0, d: 3.0 },
    { theta: -1.15, r: 22.8, y: 62, levels: 7, w: 11.0, d: 2.9 },
    { theta: 2.2, r: 23.0, y: 58, levels: 7, w: 12.0, d: 3.0 },
    { theta: -2.5, r: 22.6, y: 60, levels: 6, w: 12.0, d: 3.0 },
    // Summit twin-peak heavy scaffolding crown
    { theta: -0.15, r: 16.2, y: 80, levels: 8, w: 13.5, d: 3.0 },
    { theta: 0.72, r: 16.0, y: 80, levels: 8, w: 12.0, d: 2.9 },
    { theta: -1.02, r: 16.0, y: 81, levels: 7, w: 11.0, d: 2.8 },
    { theta: 1.85, r: 15.8, y: 82, levels: 7, w: 11.0, d: 2.8 },
    { theta: -2.4, r: 15.8, y: 81, levels: 7, w: 12.0, d: 2.8 },
  ];

  for (const s of specs) {
    const cx = Math.sin(s.theta) * s.r;
    const cz = Math.cos(s.theta) * s.r;
    addScaffoldBay(cx, cz, s.y, s.levels, s.w, s.d, s.theta, 3.6);
  }

  const group = new THREE.Group();
  const unitBox = new THREE.BoxGeometry(1, 1, 1);

  const makeInstanced = (matrices, colorTint) => {
    const mat = woodMat.clone();
    mat.color.setHex(colorTint);
    const im = new THREE.InstancedMesh(unitBox, mat, matrices.length);
    im.castShadow = true;
    im.receiveShadow = true;
    matrices.forEach((m, i) => im.setMatrixAt(i, m));
    im.instanceMatrix.needsUpdate = true;
    return im;
  };

  group.add(makeInstanced(poleMatrices, 0x8a6845));
  group.add(makeInstanced(beamMatrices, 0x7c5c3c));
  group.add(makeInstanced(braceMatrices, 0x6f5033));
  group.add(makeInstanced(plankMatrices, 0x9b7852));

  return group;
}

function createWoodenCrane(woodMat, stoneMat, scale = 1.0) {
  const g = new THREE.Group();
  // Vertical mast
  const mast = new THREE.Mesh(new THREE.BoxGeometry(0.65, 11.5, 0.65), woodMat);
  mast.position.y = 5.75;
  mast.castShadow = true;
  g.add(mast);

  // Diagonal support legs
  const legGeo = new THREE.BoxGeometry(0.38, 6.5, 0.38);
  for (const a of [0, Math.PI * 0.66, -Math.PI * 0.66]) {
    const leg = new THREE.Mesh(legGeo, woodMat);
    leg.position.set(Math.sin(a) * 1.4, 2.5, Math.cos(a) * 1.4);
    leg.rotation.z = -Math.sin(a) * 0.42;
    leg.rotation.x = Math.cos(a) * 0.42;
    g.add(leg);
  }

  // Angled jib boom extending outward along +Z
  const boom = new THREE.Mesh(new THREE.BoxGeometry(0.45, 0.55, 14.5), woodMat);
  boom.position.set(0, 12.2, 4.4);
  boom.rotation.x = -0.58;
  boom.castShadow = true;
  g.add(boom);

  // Rope & swaying stone block hanging from boom tip
  const pendulum = new THREE.Group();
  pendulum.position.set(0, 16.0, 10.3);
  const rope = new THREE.Mesh(
    new THREE.CylinderGeometry(0.06, 0.06, 12.5, 6),
    new THREE.MeshStandardMaterial({ color: '#3b2d1f', roughness: 0.95 })
  );
  rope.position.y = -6.25;
  pendulum.add(rope);

  const block = new THREE.Mesh(new THREE.BoxGeometry(1.7, 1.15, 1.4), stoneMat);
  block.position.y = -12.8;
  block.castShadow = true;
  pendulum.add(block);
  g.add(pendulum);

  g.scale.setScalar(scale);
  return { group: g, pendulum };
}

function createInteriorTorch(x, y, z) {
  const g = new THREE.Group();
  g.position.set(x, y, z);

  // Bronze brazier bowl
  const stand = new THREE.Mesh(
    new THREE.CylinderGeometry(0.28, 0.42, 1.25, 8),
    new THREE.MeshStandardMaterial({ color: '#4c3926', roughness: 0.72, metalness: 0.35 })
  );
  stand.position.y = 0.62;
  g.add(stand);

  const bowl = new THREE.Mesh(
    new THREE.CylinderGeometry(0.62, 0.32, 0.38, 10),
    new THREE.MeshStandardMaterial({ color: '#3e2d1d', roughness: 0.6, metalness: 0.45 })
  );
  bowl.position.y = 1.35;
  g.add(bowl);

  const flameMat = new THREE.MeshBasicMaterial({ color: 0xffb35c });
  const flame = new THREE.Mesh(new THREE.ConeGeometry(0.32, 0.95, 7), flameMat);
  flame.position.y = 1.85;
  g.add(flame);

  return { group: g, flame, pos: new THREE.Vector3(x, y + 2.1, z) };
}

export function createTower(textures) {
  const group = new THREE.Group();
  const walkables = [];
  const colliders = [];
  const animatedCranes = [];
  const torches = [];

  const extMat = new THREE.MeshStandardMaterial({
    map: textures.exteriorMasonry.map,
    bumpMap: textures.exteriorMasonry.bumpMap,
    bumpScale: 0.55,
    roughnessMap: textures.exteriorMasonry.roughnessMap,
    roughness: 0.92,
    metalness: 0.02,
  });

  const intMat = new THREE.MeshStandardMaterial({
    map: textures.interiorMasonry.map,
    bumpMap: textures.interiorMasonry.bumpMap,
    bumpScale: 0.5,
    roughnessMap: textures.interiorMasonry.roughnessMap,
    roughness: 0.93,
    metalness: 0.02,
  });

  const paverMat = new THREE.MeshStandardMaterial({
    map: textures.pavers.map,
    bumpMap: textures.pavers.bumpMap,
    bumpScale: 0.32,
    roughness: 0.9,
  });

  const woodMat = new THREE.MeshStandardMaterial({
    map: textures.wood.map,
    bumpMap: textures.wood.bumpMap,
    bumpScale: 0.35,
    roughness: 0.88,
  });

  // 1. Build all 7 stepped thick-walled tiers with open portals, buttresses, and windows
  TIERS.forEach((tier, tIdx) => {
    const dTheta = (Math.PI * 2) / tier.segs;

    for (let i = 0; i < tier.segs; i++) {
      const th0 = i * dTheta;
      const th1 = (i + 1) * dTheta;
      const thMid = (th0 + th1) * 0.5;

      // Check if this segment is a ground-level portal or upper doorway
      const isPortal =
        tier.isBase &&
        tier.portals.some((pa) => normalizeAngleDiff(thMid, pa) < dTheta * 0.62);

      const isDoorway =
        !tier.isBase &&
        tier.doorways &&
        tier.doorways.some((da) => normalizeAngleDiff(thMid, da) < dTheta * 0.58);

      const isWindow =
        !tier.isBase &&
        !isDoorway &&
        tier.windowsEvery &&
        i % tier.windowsEvery === 0;

      if (isPortal) {
        // Leave bottom 6.2m wide open for walking right into the Grand Atrium!
        const lintel = createBatteredWallSegment(
          tier.rBot - 1.2,
          tier.rTop,
          tier.rInner,
          tier.y0 + 6.4,
          tier.h - 6.4,
          th0,
          th1,
          extMat
        );
        group.add(lintel);
        colliders.push(lintel);

        // Dark recessed frame columns flanking the portal arch
        const jambMat = intMat;
        for (const edge of [th0 + 0.015, th1 - 0.015]) {
          const jx = Math.sin(edge) * (tier.rBot - 0.9);
          const jz = Math.cos(edge) * (tier.rBot - 0.9);
          const jamb = new THREE.Mesh(new THREE.BoxGeometry(1.1, 6.8, 1.5), jambMat);
          jamb.position.set(jx, tier.y0 + 3.4, jz);
          jamb.rotation.y = edge;
          group.add(jamb);
        }

        // Curved arch keystone header
        const ax = Math.sin(thMid) * (tier.rBot - 0.8);
        const az = Math.cos(thMid) * (tier.rBot - 0.8);
        const header = new THREE.Mesh(
          new THREE.BoxGeometry(6.8, 1.35, tier.rBot - tier.rInner + 0.4),
          extMat
        );
        header.position.set(ax, tier.y0 + 6.45, az);
        header.rotation.y = thMid;
        applyBoxUVs(header.geometry, 8);
        group.add(header);
      } else if (isDoorway) {
        // Open arched passage between exterior spiral ramp and interior gallery
        const lintel = createBatteredWallSegment(
          tier.rBot - 0.8,
          tier.rTop,
          tier.rInner,
          tier.y0 + 4.8,
          tier.h - 4.8,
          th0,
          th1,
          extMat
        );
        group.add(lintel);
        colliders.push(lintel);
      } else if (isWindow) {
        // Real open window piercing through the wall to pour daylight inside
        const sill = createBatteredWallSegment(
          tier.rBot,
          THREE.MathUtils.lerp(tier.rBot, tier.rTop, 0.25),
          tier.rInner,
          tier.y0,
          3.4,
          th0,
          th1,
          extMat
        );
        const header = createBatteredWallSegment(
          THREE.MathUtils.lerp(tier.rBot, tier.rTop, 0.65),
          tier.rTop,
          tier.rInner,
          tier.y0 + 8.4,
          tier.h - 8.4,
          th0,
          th1,
          extMat
        );
        group.add(sill, header);
        colliders.push(sill, header);
      } else {
        const wall = createBatteredWallSegment(
          tier.rBot,
          tier.rTop,
          tier.rInner,
          tier.y0,
          tier.h,
          th0,
          th1,
          tIdx === 0 ? extMat : extMat
        );
        group.add(wall);
        colliders.push(wall);
      }

      // Rhythmic vertical battered pilasters/buttresses matching the photo's bold shadow ribs
      const ribStep = tIdx === 0 ? 1 : 2;
      if (i % ribStep === 0 && !isPortal) {
        const rMid = (tier.rBot + tier.rTop) * 0.5 + 0.55;
        const bx = Math.sin(th0) * rMid;
        const bz = Math.cos(th0) * rMid;
        const buttressW = tIdx === 0 ? 2.1 : 1.55;
        const buttressGeo = new THREE.BoxGeometry(buttressW, tier.h * 0.96, 1.9);
        applyBoxUVs(buttressGeo, 9);
        const buttress = new THREE.Mesh(buttressGeo, extMat);
        buttress.position.set(bx, tier.y0 + tier.h * 0.48, bz);
        buttress.rotation.y = th0;
        buttress.rotation.x = 0.14; // battered lean matching wall taper
        buttress.castShadow = true;
        buttress.receiveShadow = true;
        group.add(buttress);
      }
    }

    // Stepped stone cornice ledge ringing the top of each tier
    const corniceGeo = new THREE.RingGeometry(tier.rInner - 0.1, tier.rTop + 0.65, 48);
    corniceGeo.rotateX(-Math.PI / 2);
    const cornice = new THREE.Mesh(corniceGeo, paverMat);
    cornice.position.y = tier.y0 + tier.h + 0.04;
    cornice.receiveShadow = true;
    group.add(cornice);
    walkables.push(cornice);
  });

  // 2. Jagged twin-peaked unfinished summit crown (matching the reference photo's iconic top!)
  const summitGroup = new THREE.Group();
  const buildPeakCluster = (cx, cz, baseY, peakHeight, seedOffset) => {
    const cols = 14;
    for (let i = 0; i < cols; i++) {
      const a = (i / cols) * Math.PI * 2 + seedOffset;
      const dist = 2.0 + (i % 3) * 2.2;
      const w = 3.2 + (i % 4) * 1.1;
      const d = 2.8 + (i % 3) * 1.0;
      const h = peakHeight * (0.45 + 0.55 * Math.abs(Math.sin(i * 1.7 + seedOffset)));
      const blockGeo = new THREE.BoxGeometry(w, h, d);
      applyBoxUVs(blockGeo, 8);
      const block = new THREE.Mesh(blockGeo, extMat);
      block.position.set(cx + Math.cos(a) * dist, baseY + h * 0.5, cz + Math.sin(a) * dist);
      block.rotation.y = a;
      block.castShadow = true;
      block.receiveShadow = true;
      summitGroup.add(block);
      colliders.push(block);
    }
  };
  buildPeakCluster(-7.2, 1.5, 91.5, 20.5, 0.3);
  buildPeakCluster(7.8, -1.8, 91.5, 17.5, 1.8);

  // Summit platform deck (walkable inside the twin peaks looking out over the clouds!)
  const summitDeckGeo = new THREE.RingGeometry(4.2, 15.2, 32);
  summitDeckGeo.rotateX(-Math.PI / 2);
  const summitDeck = new THREE.Mesh(summitDeckGeo, paverMat);
  summitDeck.position.y = 92.1;
  summitDeck.receiveShadow = true;
  summitGroup.add(summitDeck);
  walkables.push(summitDeck);
  group.add(summitGroup);

  // 3. Continuous Walkable Exterior Spiral Ramp — monolithic swept stone architecture!
  const rampSamples = 360;
  const rampPts = [];
  for (let i = 0; i <= rampSamples; i++) {
    const t = i / rampSamples;
    const rp = getRampPoint(t);
    rampPts.push(new THREE.Vector3(rp.x, rp.y + 0.14, rp.z));
  }

  const rampDeck = buildWalkableRibbon(rampPts, RAMP_WIDTH * 0.5, paverMat, true);
  group.add(rampDeck);
  walkables.push(rampDeck);

  // Smooth continuous outer stone parapet wall (1.15m tall above deck)
  const parapetWall = buildContinuousRampWall(
    rampPts,
    RAMP_WIDTH * 0.5 - 0.35,
    () => 1.15,
    (p) => p.y - 0.45,
    0.78,
    extMat
  );
  group.add(parapetWall);

  // Solid sloped masonry retaining wall underneath the ramp — extends right down into tier ledge or ground,
  // leaving a dramatic open tunnel span above the front-center ground portal!
  const retainingWall = buildContinuousRampWall(
    rampPts,
    0.0,
    () => 0.08,
    (p, t) => {
      if (t < 0.055) {
        // First sweep right across the front face sits solidly on the earth, except right over the portal!
        return Math.max(0, 0);
      }
      // Upper turns rest solidly into the tier below
      return Math.max(0, p.y - 10.5);
    },
    RAMP_WIDTH + 0.15,
    extMat,
    (mid, t) => {
      // Leave clean open archway under the ramp over the front-center portal (theta ≈ 0)
      const th = Math.atan2(mid.x, mid.z);
      return t < 0.055 && Math.abs(th) < 0.135;
    }
  );
  group.add(retainingWall);

  // Thin deck soffit slab bridging cleanly over the front-center ground portal
  const portalBridge = buildContinuousRampWall(
    rampPts,
    0.0,
    () => 0.08,
    (p) => p.y - 0.85,
    RAMP_WIDTH + 0.15,
    extMat,
    (mid, t) => {
      const th = Math.atan2(mid.x, mid.z);
      return !(t < 0.055 && Math.abs(th) < 0.135);
    }
  );
  group.add(portalBridge);

  // Subtle approach wedge from ground road (y = 0) up into ramp start so walking on is effortless
  const wedgePts = [
    new THREE.Vector3(Math.sin(RAMP_START_THETA + 0.18) * 45.2, 0.05, Math.cos(RAMP_START_THETA + 0.18) * 45.2),
    new THREE.Vector3(Math.sin(RAMP_START_THETA) * 45.2, 0.16, Math.cos(RAMP_START_THETA) * 45.2),
  ];
  const wedge = buildWalkableRibbon(wedgePts, RAMP_WIDTH * 0.52, paverMat, true);
  group.add(wedge);
  walkables.push(wedge);

  // 4. Colossal Multi-Level Interior!
  // Ground-level Grand Atrium circular paved stone floor
  const floorGeo = new THREE.CircleGeometry(35.6, 56);
  floorGeo.rotateX(-Math.PI / 2);
  applyBoxUVs(floorGeo, 9);
  const atriumFloor = new THREE.Mesh(floorGeo, paverMat);
  atriumFloor.position.y = 0.08;
  atriumFloor.receiveShadow = true;
  group.add(atriumFloor);
  walkables.push(atriumFloor);

  // Central inlaid compass circle & surveyor's dais with miniature Tower of Babel relief model!
  const dais1 = new THREE.Mesh(new THREE.CylinderGeometry(7.2, 7.8, 0.75, 24), intMat);
  dais1.position.y = 0.4;
  dais1.receiveShadow = true;
  dais1.castShadow = true;
  group.add(dais1);
  walkables.push(dais1);

  const dais2 = new THREE.Mesh(new THREE.CylinderGeometry(4.4, 4.9, 0.85, 20), paverMat);
  dais2.position.y = 1.1;
  dais2.receiveShadow = true;
  dais2.castShadow = true;
  group.add(dais2);
  walkables.push(dais2);

  // Miniature carved stone model of the Tower on the central altar
  for (let m = 0; m < 6; m++) {
    const r = 1.65 - m * 0.24;
    const tierMini = new THREE.Mesh(new THREE.CylinderGeometry(r - 0.1, r, 0.42, 16), extMat);
    tierMini.position.y = 1.7 + m * 0.4;
    tierMini.castShadow = true;
    group.add(tierMini);
  }

  // Monumental 16-pillar inner colonnade rising 15.8m with carved capitals & vaulted ring beam
  const pillarCount = 16;
  const colRadius = 21.5;
  const colMat = intMat;
  for (let i = 0; i < pillarCount; i++) {
    const a = (i / pillarCount) * Math.PI * 2;
    const px = Math.sin(a) * colRadius;
    const pz = Math.cos(a) * colRadius;

    const plinth = new THREE.Mesh(new THREE.BoxGeometry(3.2, 1.5, 3.2), colMat);
    plinth.position.set(px, 0.75, pz);
    plinth.rotation.y = a;
    plinth.castShadow = true;
    plinth.receiveShadow = true;
    group.add(plinth);
    colliders.push(plinth);

    const shaft = new THREE.Mesh(new THREE.CylinderGeometry(1.18, 1.38, 13.4, 14), colMat);
    shaft.position.set(px, 8.1, pz);
    shaft.castShadow = true;
    shaft.receiveShadow = true;
    group.add(shaft);
    colliders.push(shaft);

    const cap = new THREE.Mesh(new THREE.BoxGeometry(3.3, 1.3, 3.3), extMat);
    cap.position.set(px, 15.35, pz);
    cap.rotation.y = a;
    group.add(cap);

    // Every other pillar holds a flickering bronze brazier torch
    if (i % 2 === 0) {
      const torch = createInteriorTorch(
        Math.sin(a) * (colRadius - 2.3),
        0.08,
        Math.cos(a) * (colRadius - 2.3)
      );
      group.add(torch.group);
      torches.push(torch);
    }
  }

  // Portal torches flanking front-center entrance inside & out
  for (const side of [-4.2, 4.2]) {
    const tOut = createInteriorTorch(side, 0.05, 44.2);
    const tIn = createInteriorTorch(side, 0.08, 32.5);
    group.add(tOut.group, tIn.group);
    torches.push(tOut, tIn);
  }

  // Upper walkable interior ring galleries overlooking the dizzying open central oculus shaft!
  const galleryLevels = [
    { y: 16.05, inner: 18.8, outer: 31.0 },
    { y: 30.05, inner: 16.8, outer: 26.8 },
    { y: 44.05, inner: 14.2, outer: 22.8 },
    { y: 57.05, inner: 11.8, outer: 19.0 },
    { y: 69.05, inner: 9.6, outer: 15.4 },
  ];
  galleryLevels.forEach((gl, gi) => {
    const ringGeo = new THREE.RingGeometry(gl.inner, gl.outer, 48);
    ringGeo.rotateX(-Math.PI / 2);
    applyBoxUVs(ringGeo, 9);
    const gallery = new THREE.Mesh(ringGeo, paverMat);
    gallery.position.y = gl.y;
    gallery.receiveShadow = true;
    gallery.castShadow = true;
    group.add(gallery);
    walkables.push(gallery);

    // Low inner stone balustrade overlooking central oculus
    const railGeo = new THREE.TorusGeometry(gl.inner + 0.35, 0.42, 6, 48);
    railGeo.rotateX(Math.PI / 2);
    const rail = new THREE.Mesh(railGeo, intMat);
    rail.position.y = gl.y + 0.9;
    group.add(rail);

    // Columns along upper galleries supporting tiers above
    if (gi < 3) {
      const cCount = 12;
      for (let i = 0; i < cCount; i++) {
        const a = (i / cCount) * Math.PI * 2;
        const pillar = new THREE.Mesh(
          new THREE.CylinderGeometry(0.75, 0.88, 13.6, 10),
          intMat
        );
        pillar.position.set(
          Math.sin(a) * (gl.inner + 2.0),
          gl.y + 6.8,
          Math.cos(a) * (gl.inner + 2.0)
        );
        pillar.castShadow = true;
        group.add(pillar);
        colliders.push(pillar);
      }
    }
  });

  // Interior curved stone staircases connecting Atrium -> Gallery 1 -> Gallery 2 -> Gallery 3
  const st1 = createCurvedStaircase(0.1, 16.1, 29.8, 0.45, 2.05, 4.0, paverMat);
  const st2 = createCurvedStaircase(16.1, 30.1, 25.4, 2.35, 3.85, 3.6, paverMat);
  const st3 = createCurvedStaircase(30.1, 44.1, 21.6, 4.15, 5.55, 3.4, paverMat);
  group.add(st1.group, st2.group, st3.group);
  walkables.push(st1.deck, st2.deck, st3.deck);

  // Massive crisscrossed wooden hoist beams & hanging ropes inside the central shaft
  for (let i = 0; i < 6; i++) {
    const by = 22 + i * 11.5;
    const beamLen = 36 - i * 3.8;
    const beam = new THREE.Mesh(new THREE.BoxGeometry(beamLen, 0.85, 0.85), woodMat);
    beam.position.y = by;
    beam.rotation.y = i * 0.95;
    beam.castShadow = true;
    group.add(beam);

    // Hanging hoist rope
    const rope = new THREE.Mesh(
      new THREE.CylinderGeometry(0.08, 0.08, by * 0.65, 6),
      new THREE.MeshStandardMaterial({ color: '#3e2d1e', roughness: 0.95 })
    );
    rope.position.set(Math.cos(i * 1.4) * 5.5, by - by * 0.325, Math.sin(i * 1.4) * 5.5);
    group.add(rope);
  }

  // Golden volumetric sunbeams slanting down into the Grand Atrium from the open sky oculus!
  const beamMat = new THREE.MeshBasicMaterial({
    color: 0xffd796,
    transparent: true,
    opacity: 0.055,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
    side: THREE.DoubleSide,
  });
  for (let b = 0; b < 3; b++) {
    const shaft = new THREE.Mesh(new THREE.CylinderGeometry(5.5 + b * 2, 13.5 + b * 3, 98, 24, 1, true), beamMat);
    shaft.position.set(-4 + b * 5, 44, -2 + b * 3);
    shaft.rotation.z = 0.22;
    shaft.rotation.x = -0.14;
    group.add(shaft);
  }

  // 5. Dense timber scaffolding wrapping the tower (Instanced for performance)
  group.add(buildScaffoldingInstanced(woodMat));

  // 6. Wooden jib cranes seated solidly onto each tier's stone masonry ledge (zero floating masts!)
  const cranePlacements = [
    { x: -32.2, y: 30.0, z: 10.2, yaw: -1.15, scale: 1.05 }, // mid-left crane on Tier 2 ledge
    { x: -23.0, y: 57.0, z: 6.5, yaw: -1.45, scale: 0.95 }, // upper-left Tier 4
    { x: 26.2, y: 44.0, z: 11.4, yaw: 1.18, scale: 1.0 },   // mid-right Tier 3
    { x: 20.6, y: 57.0, z: 10.2, yaw: 1.05, scale: 0.92 },  // upper-right Tier 4
    { x: 16.2, y: 69.0, z: 8.6, yaw: 0.92, scale: 0.85 },   // Tier 5 right
    { x: -14.8, y: 69.0, z: 10.8, yaw: -0.92, scale: 0.88 }, // Tier 5 left
    { x: 10.5, y: 92.0, z: 4.0, yaw: 0.65, scale: 0.85 },   // Summit right peak
    { x: -9.5, y: 92.0, z: -4.2, yaw: -2.1, scale: 0.82 },  // Summit left peak
    { x: 2.0, y: 81.0, z: -14.8, yaw: 3.1, scale: 0.9 },    // Back Tier 6
  ];
  cranePlacements.forEach((cp, idx) => {
    const crane = createWoodenCrane(woodMat, extMat, cp.scale);
    crane.group.position.set(cp.x, cp.y, cp.z);
    crane.group.rotation.y = cp.yaw;
    group.add(crane.group);
    animatedCranes.push({ pendulum: crane.pendulum, phase: idx * 1.17 });
  });

  function update(time) {
    // Sway crane loads softly in the wind
    for (const c of animatedCranes) {
      c.pendulum.rotation.z = Math.sin(time * 0.85 + c.phase) * 0.055;
      c.pendulum.rotation.x = Math.cos(time * 0.62 + c.phase) * 0.038;
    }

    // Gentle torch flame flicker
    for (let i = 0; i < torches.length; i++) {
      const f = torches[i].flame;
      const flicker = 0.88 + Math.sin(time * 9.5 + i * 2.1) * 0.14 + Math.cos(time * 17.3 + i) * 0.07;
      f.scale.set(flicker, 0.85 + Math.sin(time * 12.1 + i) * 0.22, flicker);
    }
  }

  return { group, walkables, colliders, torches, update };
}
