import * as THREE from 'three';
import { getTerrainHeight } from './environment.js';

function createBeehiveKiln(adobeMat, scale = 1.0) {
  const g = new THREE.Group();

  // Conical beehive mud-brick dome using LatheGeometry
  const pts = [
    new THREE.Vector2(3.4, 0),
    new THREE.Vector2(3.3, 1.4),
    new THREE.Vector2(2.8, 3.2),
    new THREE.Vector2(2.0, 5.2),
    new THREE.Vector2(1.25, 7.2),
    new THREE.Vector2(0.85, 8.8),
    new THREE.Vector2(0.65, 9.2),
  ];
  const kilnGeo = new THREE.LatheGeometry(pts, 16);
  const kiln = new THREE.Mesh(kilnGeo, adobeMat);
  kiln.castShadow = true;
  kiln.receiveShadow = true;
  g.add(kiln);

  // Dark firebox doorway facing slightly outward with warm glowing embers
  const box = new THREE.Mesh(
    new THREE.BoxGeometry(1.6, 1.9, 1.4),
    adobeMat
  );
  box.position.set(0, 0.95, 2.95);
  box.castShadow = true;
  g.add(box);

  const glow = new THREE.Mesh(
    new THREE.BoxGeometry(0.95, 1.25, 0.3),
    new THREE.MeshBasicMaterial({ color: 0xff8a30 })
  );
  glow.position.set(0, 0.72, 3.6);
  g.add(glow);

  // Small adjacent brick base wall
  const skirt = new THREE.Mesh(new THREE.BoxGeometry(4.6, 1.5, 2.8), adobeMat);
  skirt.position.set(-1.6, 0.75, 1.2);
  skirt.castShadow = true;
  skirt.receiveShadow = true;
  g.add(skirt);

  g.scale.setScalar(scale);
  return { group: g, topY: 9.2 * scale };
}

function createWorkerCart(woodMat) {
  const g = new THREE.Group();
  const bed = new THREE.Mesh(new THREE.BoxGeometry(2.1, 0.3, 3.8), woodMat);
  bed.position.y = 0.95;
  bed.castShadow = true;
  g.add(bed);

  // Side rails
  for (const sx of [-0.95, 0.95]) {
    const rail = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.7, 3.7), woodMat);
    rail.position.set(sx, 1.38, 0);
    g.add(rail);
  }

  // Front shafts
  for (const sx of [-0.48, 0.48]) {
    const shaft = new THREE.Mesh(new THREE.BoxGeometry(0.12, 0.12, 2.4), woodMat);
    shaft.position.set(sx, 0.85, 2.9);
    g.add(shaft);
  }

  // Four wooden spoked wheels
  const wheelGeo = new THREE.CylinderGeometry(0.68, 0.68, 0.2, 12);
  wheelGeo.rotateZ(Math.PI / 2);
  const wheelMat = new THREE.MeshStandardMaterial({ color: '#46321e', roughness: 0.92 });
  for (const [wx, wz] of [
    [-1.12, -1.1],
    [1.12, -1.1],
    [-1.12, 1.15],
    [1.12, 1.15],
  ]) {
    const wheel = new THREE.Mesh(wheelGeo, wheelMat);
    wheel.position.set(wx, 0.68, wz);
    wheel.castShadow = true;
    g.add(wheel);
  }

  return g;
}

function createCanvasTent(woodMat, tentMat) {
  const g = new THREE.Group();
  const w = 6.2;
  const d = 5.2;

  const canopyGeo = new THREE.ConeGeometry(4.4, 2.2, 4);
  canopyGeo.rotateY(Math.PI * 0.25);
  const canopy = new THREE.Mesh(canopyGeo, tentMat);
  canopy.position.y = 3.2;
  canopy.scale.set(w / 6.0, 1, d / 6.0);
  canopy.castShadow = true;
  canopy.receiveShadow = true;
  g.add(canopy);

  const poleGeo = new THREE.CylinderGeometry(0.08, 0.1, 3.0, 6);
  for (const [px, pz] of [
    [-2.5, -2.1],
    [2.5, -2.1],
    [-2.5, 2.1],
    [2.5, 2.1],
  ]) {
    const pole = new THREE.Mesh(poleGeo, woodMat);
    pole.position.set(px, 1.4, pz);
    g.add(pole);
  }
  return g;
}

export function createSettlement(textures) {
  const group = new THREE.Group();
  const colliders = [];
  const smokePlumes = [];

  const adobeMat = new THREE.MeshStandardMaterial({
    map: textures.adobe.map,
    bumpMap: textures.adobe.bumpMap,
    bumpScale: 0.4,
    roughness: 0.94,
  });

  const brickMat = new THREE.MeshStandardMaterial({
    color: '#9c6642',
    map: textures.exteriorMasonry.map,
    bumpMap: textures.exteriorMasonry.bumpMap,
    bumpScale: 0.35,
    roughness: 0.92,
  });

  const woodMat = new THREE.MeshStandardMaterial({
    map: textures.wood.map,
    bumpMap: textures.wood.bumpMap,
    bumpScale: 0.3,
    roughness: 0.9,
  });

  const tentMat = new THREE.MeshStandardMaterial({
    color: '#b8a07c',
    roughness: 0.96,
    side: THREE.DoubleSide,
  });

  // 1. Conical Beehive Brick Kilns + bold rising smoke plumes (matching photo left & right clusters!)
  const kilnConfigs = [
    // Left foreground heavy black smoke kiln & companion white-smoke kiln (iconic photo landmarks!)
    { x: -58, z: 72, s: 1.28, dark: true, count: 16 },
    { x: -49, z: 80, s: 1.08, dark: false, count: 14 },
    { x: -72, z: 62, s: 1.15, dark: false, count: 13 },
    // Left midground iconic tall smoking kilns
    { x: -78, z: 32, s: 1.25, dark: true, count: 16 },
    { x: -94, z: 18, s: 1.12, dark: true, count: 14 },
    { x: -88, z: -8, s: 1.06, dark: false, count: 13 },
    { x: -108, z: 46, s: 1.12, dark: false, count: 12 },
    // Right midground kilns framing the right village
    { x: 76, z: 24, s: 1.18, dark: true, count: 14 },
    { x: 92, z: 40, s: 1.08, dark: false, count: 13 },
    { x: 108, z: 16, s: 1.15, dark: false, count: 13 },
    { x: 86, z: -18, s: 1.02, dark: true, count: 12 },
    // Distant background kiln
    { x: -52, z: -92, s: 1.08, dark: true, count: 11 },
  ];

  kilnConfigs.forEach((kc, ki) => {
    const y = getTerrainHeight(kc.x, kc.z);
    const kiln = createBeehiveKiln(adobeMat, kc.s);
    kiln.group.position.set(kc.x, y - 0.15, kc.z);
    kiln.group.rotation.y = Math.atan2(-kc.x, -kc.z) + Math.PI * 0.7;
    group.add(kiln.group);

    // Simple collision proxy cylinder around kiln
    const colProxy = new THREE.Mesh(
      new THREE.CylinderGeometry(3.2 * kc.s, 3.6 * kc.s, 8.5 * kc.s, 8),
      adobeMat
    );
    colProxy.position.set(kc.x, y + 4 * kc.s, kc.z);
    colProxy.visible = false;
    group.add(colProxy);
    colliders.push(colProxy);

    // Rising smoke puffs drifting slowly upward and left-to-right with the wind
    for (let p = 0; p < kc.count; p++) {
      const mat = new THREE.SpriteMaterial({
        map: textures.cloudPuff,
        color: kc.dark ? (p < 4 ? 0x262422 : 0x45413d) : 0xeae5dc,
        transparent: true,
        opacity: 0.65,
        depthWrite: false,
      });
      const sprite = new THREE.Sprite(mat);
      group.add(sprite);
      smokePlumes.push({
        sprite,
        originX: kc.x,
        originY: y + kiln.topY - 0.5,
        originZ: kc.z,
        phase: p / kc.count + ki * 0.13,
        maxH: 28 + (kc.dark ? 12 : 4),
        driftX: kc.dark ? -14 : 13,
        driftZ: -3.5,
        baseScale: 4.4 * kc.s,
        dark: kc.dark,
      });
    }
  });

  // 2. Mud-brick Mesopotamian Village Houses (Instanced blocks + doors + roof parapets)
  const housePositions = [];
  const addCluster = (cx, cz, count, spreadX, spreadZ, avoidTower = true) => {
    for (let i = 0; i < count; i++) {
      const hx = cx + (Math.sin(i * 12.9898 + cx) * 0.5) * spreadX * 2;
      const hz = cz + (Math.cos(i * 78.233 + cz) * 0.5) * spreadZ * 2;
      const r = Math.hypot(hx, hz);
      if (avoidTower && r < 56) continue;
      // Avoid blocking the central overlook camera sightline or main approach road
      if (Math.abs(hx - 14) < 12 && hz > 40 && hz < 110) continue;
      if (hx > 30 && hx < 86 && hz > 92 && hz < 145) continue;
      housePositions.push({
        x: hx,
        z: hz,
        w: 4.8 + (i % 4) * 1.4,
        h: 3.2 + (i % 3) * 1.15,
        d: 4.6 + ((i + 1) % 3) * 1.35,
        yaw: (i * 0.57) % Math.PI,
      });
    }
  };

  // Left plain sprawling village
  addCluster(-112, 24, 34, 42, 48);
  addCluster(-132, -26, 26, 36, 40);
  // Right plain village
  addCluster(108, 12, 34, 38, 44);
  addCluster(128, -38, 28, 36, 38);
  // Keep foreground-right directly below the overlook ridge clear & scaled modestly
  addCluster(52, 74, 6, 16, 12);
  // Backside village settlements
  addCluster(0, -108, 28, 60, 28);

  const unitBox = new THREE.BoxGeometry(1, 1, 1);
  const houseInst = new THREE.InstancedMesh(unitBox, adobeMat, housePositions.length);
  houseInst.castShadow = true;
  houseInst.receiveShadow = true;

  const parapetMat = new THREE.MeshStandardMaterial({ color: '#9c7d5a', roughness: 0.96 });
  const roofInst = new THREE.InstancedMesh(unitBox, parapetMat, housePositions.length);
  roofInst.receiveShadow = true;

  const beamInst = new THREE.InstancedMesh(unitBox, woodMat, housePositions.length);
  const doorMat = new THREE.MeshStandardMaterial({ color: '#241910', roughness: 0.98 });
  const doorInst = new THREE.InstancedMesh(unitBox, doorMat, housePositions.length);

  const dummy = new THREE.Object3D();
  housePositions.forEach((hp, i) => {
    const hy = getTerrainHeight(hp.x, hp.z);
    dummy.position.set(hp.x, hy + hp.h * 0.5 - 0.15, hp.z);
    dummy.rotation.set(0, hp.yaw, 0);
    dummy.scale.set(hp.w, hp.h, hp.d);
    dummy.updateMatrix();
    houseInst.setMatrixAt(i, dummy.matrix);

    // Subtle roof cornice rim & recessed adobe terrace cap
    dummy.position.set(hp.x, hy + hp.h + 0.08, hp.z);
    dummy.scale.set(hp.w + 0.25, 0.36, hp.d + 0.25);
    dummy.updateMatrix();
    roofInst.setMatrixAt(i, dummy.matrix);

    // Exposed wooden roof rafters jutting slightly along top wall
    dummy.position.set(hp.x, hy + hp.h - 0.22, hp.z);
    dummy.scale.set(hp.w + 0.55, 0.16, hp.d * 0.65);
    dummy.updateMatrix();
    beamInst.setMatrixAt(i, dummy.matrix);

    // Dark recessed doorway on front face
    dummy.position.set(
      hp.x + Math.sin(hp.yaw) * (hp.d * 0.5 + 0.04),
      hy + 0.95,
      hp.z + Math.cos(hp.yaw) * (hp.d * 0.5 + 0.04)
    );
    dummy.scale.set(1.05, 1.9, 0.2);
    dummy.updateMatrix();
    doorInst.setMatrixAt(i, dummy.matrix);

    // Only add collider proxies for closer village houses to keep raycasting snappy
    if (Math.hypot(hp.x, hp.z) < 115) {
      const proxy = new THREE.Mesh(unitBox, adobeMat);
      proxy.position.set(hp.x, hy + hp.h * 0.5, hp.z);
      proxy.rotation.y = hp.yaw;
      proxy.scale.set(hp.w, hp.h, hp.d);
      proxy.visible = false;
      group.add(proxy);
      colliders.push(proxy);
    }
  });
  houseInst.instanceMatrix.needsUpdate = true;
  roofInst.instanceMatrix.needsUpdate = true;
  beamInst.instanceMatrix.needsUpdate = true;
  doorInst.instanceMatrix.needsUpdate = true;
  group.add(houseInst, roofInst, beamInst, doorInst);

  // 3. Foreground Construction Yard: Canvas Tents, Stacked Timber Logs, Brick Stacks, Supply Carts
  const tentSpots = [
    { x: -34, z: 78, yaw: 0.4 },
    { x: -25, z: 86, yaw: -0.2 },
    { x: -46, z: 62, yaw: 0.9 },
    { x: 24, z: 70, yaw: -0.5 },
    { x: -12, z: 98, yaw: 0.25 },
  ];
  tentSpots.forEach((ts) => {
    const ty = getTerrainHeight(ts.x, ts.z);
    const tent = createCanvasTent(woodMat, tentMat);
    tent.position.set(ts.x, ty, ts.z);
    tent.rotation.y = ts.yaw;
    group.add(tent);
  });

  // Stacked cedar timber log piles
  const logGeo = new THREE.CylinderGeometry(0.28, 0.3, 6.2, 8);
  logGeo.rotateZ(Math.PI / 2);
  const logPiles = [
    { x: -44, z: 82, yaw: 0.35 },
    { x: -38, z: 88, yaw: 0.42 },
    { x: -18, z: 64, yaw: -0.15 },
    { x: 28, z: 58, yaw: 0.85 },
  ];
  logPiles.forEach((lp) => {
    const ly = getTerrainHeight(lp.x, lp.z);
    const pile = new THREE.Group();
    pile.position.set(lp.x, ly, lp.z);
    pile.rotation.y = lp.yaw;
    for (let row = 0; row < 3; row++) {
      for (let col = 0; col < 5 - row; col++) {
        const log = new THREE.Mesh(logGeo, woodMat);
        log.position.set(0, 0.28 + row * 0.48, (col - (4 - row) * 0.5) * 0.58);
        log.castShadow = true;
        log.receiveShadow = true;
        pile.add(log);
      }
    }
    group.add(pile);
  });

  // Neat stacks of freshly fired mud-bricks & cut sandstone blocks
  const stackPositions = [
    { x: -50, z: 72 },
    { x: -53, z: 66 },
    { x: -24, z: 56 },
    { x: 14, z: 54 },
    { x: 32, z: 48 },
    { x: -64, z: 58 },
  ];
  stackPositions.forEach((sp, i) => {
    const sy = getTerrainHeight(sp.x, sp.z);
    const h = 1.6 + (i % 3) * 0.55;
    const stack = new THREE.Mesh(new THREE.BoxGeometry(3.8, h, 2.4), i % 2 === 0 ? brickMat : adobeMat);
    stack.position.set(sp.x, sy + h * 0.5, sp.z);
    stack.rotation.y = i * 0.45;
    stack.castShadow = true;
    stack.receiveShadow = true;
    group.add(stack);
    colliders.push(stack);
  });

  // Wooden supply carts along the curved yard roads
  const cartSpots = [
    { x: -4, z: 92, yaw: 0.2 },
    { x: -12, z: 76, yaw: 1.1 },
    { x: 16, z: 64, yaw: -0.6 },
    { x: 34, z: 56, yaw: 1.45 },
    { x: -32, z: 64, yaw: 0.7 },
    { x: -56, z: 48, yaw: 0.1 },
  ];
  cartSpots.forEach((cs) => {
    const cy = getTerrainHeight(cs.x, cs.z);
    const cart = createWorkerCart(woodMat);
    cart.position.set(cs.x, cy, cs.z);
    cart.rotation.y = cs.yaw;
    group.add(cart);
  });

  // 4. Reflective clay-pit muddy water puddles in the left foreground yard (matching the photo!)
  const puddleMat = new THREE.MeshPhysicalMaterial({
    color: '#4e5b61',
    roughness: 0.08,
    metalness: 0.35,
    reflectivity: 0.95,
    clearcoat: 1.0,
    transparent: true,
    opacity: 0.88,
  });
  const puddleSpots = [
    { x: -41, z: 66, rx: 5.5, rz: 3.4 },
    { x: -29, z: 72, rx: 3.8, rz: 2.5 },
    { x: -52, z: 56, rx: 4.4, rz: 2.8 },
  ];
  puddleSpots.forEach((pd) => {
    const py = getTerrainHeight(pd.x, pd.z);
    const pg = new THREE.CircleGeometry(1, 20);
    pg.rotateX(-Math.PI / 2);
    const pm = new THREE.Mesh(pg, puddleMat);
    pm.position.set(pd.x, py + 0.06, pd.z);
    pm.scale.set(pd.rx, 1, pd.rz);
    pm.receiveShadow = true;
    group.add(pm);
  });

  function update(time) {
    // Animate kiln smoke plumes rising & drifting gracefully
    for (const sp of smokePlumes) {
      const life = (sp.phase + time * 0.055) % 1;
      const sy = sp.originY + life * sp.maxH;
      const curve = Math.pow(life, 1.35);
      sp.sprite.position.set(
        sp.originX + curve * sp.driftX + Math.sin(time * 0.9 + sp.phase * 12) * life * 2.2,
        sy,
        sp.originZ + curve * sp.driftZ
      );
      const s = sp.baseScale * (0.55 + life * 2.65);
      sp.sprite.scale.set(s, s * 0.9, 1);
      // Fade in at chimney mouth, fade out smoothly high in the sky
      const fadeIn = Math.min(1, life * 6.0);
      const fadeOut = Math.max(0, 1 - Math.pow(life, 1.4));
      sp.sprite.material.opacity = fadeIn * fadeOut * (sp.dark ? 0.72 : 0.62);
    }
  }

  return { group, colliders, update };
}
