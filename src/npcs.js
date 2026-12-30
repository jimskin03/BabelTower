import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { getTerrainHeight } from './environment.js';
import { getRampPoint } from './tower.js';

export const NPC_ARCHETYPES = [
  { id: 'brick_mason', label: 'Mud-Brick Mason', roughness: 0.88, metalness: 0.02 },
  { id: 'royal_scribe', label: 'Royal Scribe', roughness: 0.84, metalness: 0.03 },
  { id: 'temple_priest', label: 'Temple Priest', roughness: 0.82, metalness: 0.05 },
  { id: 'water_carrier', label: 'Water Carrier', roughness: 0.85, metalness: 0.02 },
  { id: 'foreman', label: 'Foreman / Merchant', roughness: 0.83, metalness: 0.04 },
  { id: 'bronze_guard', label: 'Bronze Sentry', roughness: 0.72, metalness: 0.16 },
];

function seededRand(seed) {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 4294967296;
  };
}

function pickWeighted(rng, table) {
  const r = rng();
  let acc = 0;
  for (const [id, w] of table) {
    acc += w;
    if (r <= acc) return id;
  }
  return table[table.length - 1][0];
}

// Convert vertex colors from sRGB bytes (written directly by trimesh) to linear RGB
// so Three.js ACESFilmic lighting displays rich, accurate garment & skin tones.
function convertColorsToLinear(geometry) {
  const attr = geometry.attributes.color;
  if (!attr) return;
  const tmp = new THREE.Color();
  for (let i = 0; i < attr.count; i++) {
    tmp.setRGB(attr.getX(i), attr.getY(i), attr.getZ(i));
    tmp.convertSRGBToLinear();
    attr.setXYZ(i, tmp.r, tmp.g, tmp.b);
  }
  attr.needsUpdate = true;
}

function createFallbackGeometry() {
  const robe = new THREE.CylinderGeometry(0.18, 0.28, 1.38, 10);
  robe.translate(0, 0.69, 0);
  return robe;
}

async function loadArchetypeGeometry(loader, arch) {
  const url = `${import.meta.env.BASE_URL}models/npcs/${arch.id}.glb`;
  const gltf = await loader.loadAsync(url);

  let foundMesh = null;
  gltf.scene.traverse((obj) => {
    if (!foundMesh && obj.isMesh && obj.geometry) {
      foundMesh = obj;
    }
  });
  if (!foundMesh) {
    throw new Error(`No mesh found in ${url}`);
  }

  const geom = foundMesh.geometry.clone();
  foundMesh.updateWorldMatrix(true, false);
  geom.applyMatrix4(foundMesh.matrixWorld);

  if (!geom.attributes.normal) {
    geom.computeVertexNormals();
  }
  convertColorsToLinear(geom);

  // Guarantee feet rest cleanly at y = 0 and centered horizontally
  geom.computeBoundingBox();
  const bb = geom.boundingBox;
  const cx = (bb.min.x + bb.max.x) * 0.5;
  const cz = (bb.min.z + bb.max.z) * 0.5;
  geom.translate(-cx, -bb.min.y, -cz);
  geom.computeBoundingSphere();

  return geom;
}

function buildPlacements() {
  const rng = seededRand(2100);
  const placements = [];

  // 1. Exterior Spiral Ramp workers (170 NPCs walking up & down carrying bricks/water)
  const rampWeights = [
    ['brick_mason', 0.42],
    ['water_carrier', 0.24],
    ['foreman', 0.16],
    ['royal_scribe', 0.10],
    ['temple_priest', 0.05],
    ['bronze_guard', 0.03],
  ];
  const rampCount = 170;
  for (let i = 0; i < rampCount; i++) {
    const dir = i % 2 === 0 ? 1 : -1;
    placements.push({
      archetype: pickWeighted(rng, rampWeights),
      mode: 'ramp',
      t: i / rampCount + rng() * 0.004,
      speed: (0.0014 + rng() * 0.0012) * dir,
      latOffset: ((i % 5) - 2) * 0.72 + (rng() - 0.5) * 0.18,
      scale: 0.94 + rng() * 0.13,
      phase: rng() * Math.PI * 2,
      strideFreq: 4.8 + rng() * 1.4,
    });
  }

  // 2. Grand Atrium interior walkers (40 NPCs around the colonnade & dais)
  const atriumWeights = [
    ['temple_priest', 0.25],
    ['royal_scribe', 0.25],
    ['water_carrier', 0.18],
    ['foreman', 0.14],
    ['brick_mason', 0.10],
    ['bronze_guard', 0.08],
  ];
  const atriumCount = 40;
  for (let i = 0; i < atriumCount; i++) {
    const dir = i % 2 === 0 ? 1 : -1;
    placements.push({
      archetype: pickWeighted(rng, atriumWeights),
      mode: 'atrium',
      angle: (i / atriumCount) * Math.PI * 2 + rng() * 0.15,
      r: 9.2 + rng() * 19.5,
      speed: (0.045 + rng() * 0.04) * dir,
      scale: 0.95 + rng() * 0.11,
      phase: rng() * Math.PI * 2,
      strideFreq: 4.2 + rng() * 1.2,
    });
  }

  // 3. Kilns & Construction Yard workers (68 NPCs bustling around workshops & kilns)
  const yardWeights = [
    ['brick_mason', 0.38],
    ['water_carrier', 0.26],
    ['foreman', 0.18],
    ['royal_scribe', 0.08],
    ['bronze_guard', 0.06],
    ['temple_priest', 0.04],
  ];
  const yardCount = 68;
  for (let i = 0; i < yardCount; i++) {
    const a = (i / yardCount) * Math.PI * 2;
    const r = 49 + (i % 7) * 5.2;
    placements.push({
      archetype: pickWeighted(rng, yardWeights),
      mode: 'yard',
      cx: Math.sin(a) * r,
      cz: Math.cos(a) * r,
      radius: 2.5 + (i % 4) * 1.4,
      speed: (0.24 + (i % 5) * 0.08) * (i % 2 === 0 ? 1 : -1),
      phase: i * 1.13,
      scale: 0.93 + rng() * 0.14,
      strideFreq: 4.6 + rng() * 1.4,
    });
  }

  // 4. Hero stationary sentries, priests & royal scribes at iconic landmarks
  const heroSpots = [
    // Front Grand Portal flanking guards (outside & inside)
    { archetype: 'bronze_guard', x: -3.2, y: 0.08, z: 43.2, yaw: 0.12, scale: 1.04 },
    { archetype: 'bronze_guard', x: 3.2, y: 0.08, z: 43.2, yaw: -0.12, scale: 1.04 },
    { archetype: 'bronze_guard', x: -3.2, y: 0.08, z: 33.4, yaw: Math.PI - 0.12, scale: 1.03 },
    { archetype: 'bronze_guard', x: 3.2, y: 0.08, z: 33.4, yaw: Math.PI + 0.12, scale: 1.03 },
    // Back portal sentries
    { archetype: 'bronze_guard', x: -3.1, y: 0.08, z: -43.0, yaw: Math.PI, scale: 1.02 },
    { archetype: 'bronze_guard', x: 3.1, y: 0.08, z: -43.0, yaw: Math.PI, scale: 1.02 },
    // Priests & Royal Scribes attending the central Tower altar dais in the Grand Atrium
    { archetype: 'temple_priest', x: -5.4, y: 0.08, z: 6.8, yaw: 2.48, scale: 1.03 },
    { archetype: 'temple_priest', x: 5.5, y: 0.08, z: 6.6, yaw: -2.45, scale: 1.02 },
    { archetype: 'temple_priest', x: 0.0, y: 0.08, z: -8.6, yaw: 0.0, scale: 1.04 },
    { archetype: 'royal_scribe', x: -2.4, y: 0.08, z: 8.6, yaw: 2.86, scale: 1.01 },
    { archetype: 'royal_scribe', x: 2.8, y: 0.08, z: 8.4, yaw: -2.82, scale: 1.02 },
    { archetype: 'foreman', x: 8.2, y: 0.08, z: 18.0, yaw: -0.65, scale: 1.03 },
    // Hero welcome pair near Kilns & Construction Yard waypoint (WP2)
    { archetype: 'foreman', x: -26.5, y: null, z: 96.0, yaw: 0.35, scale: 1.04 },
    { archetype: 'brick_mason', x: -28.4, y: null, z: 94.8, yaw: 0.65, scale: 1.01 },
    { archetype: 'water_carrier', x: -17.8, y: null, z: 97.5, yaw: -0.55, scale: 1.0 },
    // Hero guards & scribe along mid-tower ramp overlooking valley (visible from WP4)
    { archetype: 'royal_scribe', x: 0, y: 0, z: 0, rampT: 0.365, latOffset: -1.1, yawOffset: Math.PI, scale: 1.02 },
    { archetype: 'foreman', x: 0, y: 0, z: 0, rampT: 0.372, latOffset: 0.8, yawOffset: 0.0, scale: 1.03 },
  ];

  for (let i = 0; i < heroSpots.length; i++) {
    const hs = heroSpots[i];
    if (hs.rampT !== undefined) {
      const rp = getRampPoint(hs.rampT);
      const rpNext = getRampPoint(Math.min(1, hs.rampT + 0.004));
      const tx = Math.sin(rpNext.theta) * (rpNext.r + hs.latOffset) - Math.sin(rp.theta) * (rp.r + hs.latOffset);
      const tz = Math.cos(rpNext.theta) * (rpNext.r + hs.latOffset) - Math.cos(rp.theta) * (rp.r + hs.latOffset);
      placements.push({
        archetype: hs.archetype,
        mode: 'static',
        x: Math.sin(rp.theta) * (rp.r + hs.latOffset),
        y: rp.y + 0.14,
        z: Math.cos(rp.theta) * (rp.r + hs.latOffset),
        yaw: Math.atan2(tx, tz) + (hs.yawOffset || 0),
        scale: hs.scale,
        phase: i * 1.4,
      });
    } else {
      placements.push({
        archetype: hs.archetype,
        mode: 'static',
        x: hs.x,
        y: hs.y === null ? getTerrainHeight(hs.x, hs.z) : hs.y,
        z: hs.z,
        yaw: hs.yaw,
        scale: hs.scale,
        phase: i * 1.4,
      });
    }
  }

  return placements;
}

export async function createNPCCrowd() {
  const group = new THREE.Group();
  group.name = 'MesopotamianNPCCrowd';

  const loader = new GLTFLoader();
  const placements = buildPlacements();

  // Group placement indices by archetype
  const byArch = new Map();
  for (const arch of NPC_ARCHETYPES) {
    byArch.set(arch.id, []);
  }
  for (const p of placements) {
    byArch.get(p.archetype).push(p);
  }

  // Load all 6 GLB character archetypes concurrently
  const loadedEntries = [];
  const results = await Promise.allSettled(
    NPC_ARCHETYPES.map((arch) => loadArchetypeGeometry(loader, arch))
  );

  NPC_ARCHETYPES.forEach((arch, idx) => {
    const list = byArch.get(arch.id);
    if (!list.length) return;

    const res = results[idx];
    const hasGLB = res.status === 'fulfilled';
    if (!hasGLB) {
      console.warn(`[NPC] Failed to load ${arch.id}.glb, using fallback geometry:`, res.reason);
    }

    const geometry = hasGLB ? res.value : createFallbackGeometry();
    const material = new THREE.MeshStandardMaterial({
      color: hasGLB ? 0xffffff : 0xc8ad86,
      vertexColors: hasGLB && Boolean(geometry.attributes.color),
      roughness: arch.roughness,
      metalness: arch.metalness,
    });

    const mesh = new THREE.InstancedMesh(geometry, material, list.length);
    mesh.name = `NPC_${arch.id}`;
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    group.add(mesh);

    loadedEntries.push({
      id: arch.id,
      label: arch.label,
      mesh,
      list,
      loadedFromGLB: hasGLB,
      triangles: geometry.index ? geometry.index.count / 3 : geometry.attributes.position.count / 3,
    });
  });

  const dummy = new THREE.Object3D();

  function update(time) {
    for (let a = 0; a < loadedEntries.length; a++) {
      const { mesh, list } = loadedEntries[a];
      for (let i = 0; i < list.length; i++) {
        const d = list[i];

        if (d.mode === 'ramp') {
          let t = (d.t + time * d.speed) % 1;
          if (t < 0) t += 1;
          const dtStep = d.speed >= 0 ? 0.0025 : -0.0025;
          const tAhead = Math.min(1, Math.max(0, t + dtStep));

          const rp = getRampPoint(t);
          const rpNext = getRampPoint(tAhead);
          const rx = Math.sin(rp.theta) * (rp.r + d.latOffset);
          const rz = Math.cos(rp.theta) * (rp.r + d.latOffset);
          const nx = Math.sin(rpNext.theta) * (rpNext.r + d.latOffset);
          const nz = Math.cos(rpNext.theta) * (rpNext.r + d.latOffset);

          const heading = Math.atan2(nx - rx, nz - rz);
          const stride = time * d.strideFreq + d.phase;
          const bob = Math.abs(Math.sin(stride)) * 0.045;
          const sway = Math.sin(stride) * 0.04;
          const lean = d.speed >= 0 ? 0.05 : -0.025;

          dummy.position.set(rx, rp.y + 0.14 + bob, rz);
          dummy.rotation.set(lean, heading, sway);
          dummy.scale.setScalar(d.scale);
        } else if (d.mode === 'atrium') {
          const ang = d.angle + time * d.speed;
          const x = Math.sin(ang) * d.r;
          const z = Math.cos(ang) * d.r;
          const sign = d.speed >= 0 ? 1 : -1;
          // Tangent heading along circular path
          const heading = Math.atan2(Math.cos(ang) * sign, -Math.sin(ang) * sign);
          const stride = time * d.strideFreq + d.phase;
          const bob = Math.abs(Math.sin(stride)) * 0.038;
          const sway = Math.sin(stride) * 0.032;

          dummy.position.set(x, 0.08 + bob, z);
          dummy.rotation.set(0.02, heading, sway);
          dummy.scale.setScalar(d.scale);
        } else if (d.mode === 'yard') {
          const ang = time * d.speed + d.phase;
          const x = d.cx + Math.cos(ang) * d.radius;
          const z = d.cz + Math.sin(ang) * d.radius;
          const y = getTerrainHeight(x, z);
          const sign = d.speed >= 0 ? 1 : -1;
          const heading = Math.atan2(-Math.sin(ang) * sign, Math.cos(ang) * sign);
          const stride = time * d.strideFreq + d.phase;
          const bob = Math.abs(Math.sin(stride)) * 0.04;
          const sway = Math.sin(stride) * 0.038;

          dummy.position.set(x, y + bob, z);
          dummy.rotation.set(0.02, heading, sway);
          dummy.scale.setScalar(d.scale);
        } else {
          // Stationary hero sentries, priests, royal scribes: gentle breathing idle
          const breath = Math.sin(time * 1.45 + d.phase) * 0.012;
          const turn = Math.sin(time * 0.5 + d.phase * 1.3) * 0.06;
          dummy.position.set(d.x, d.y, d.z);
          dummy.rotation.set(0, d.yaw + turn, 0);
          dummy.scale.set(d.scale, d.scale * (1 + breath), d.scale);
        }

        dummy.updateMatrix();
        mesh.setMatrixAt(i, dummy.matrix);
      }
      mesh.instanceMatrix.needsUpdate = true;
    }
  }

  // Initialize starting transforms immediately
  update(0);

  return {
    group,
    update,
    summary: loadedEntries.map((e) => ({
      id: e.id,
      label: e.label,
      count: e.list.length,
      loadedFromGLB: e.loadedFromGLB,
      triangles: Math.round(e.triangles),
    })),
    totalCount: placements.length,
  };
}
