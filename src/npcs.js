import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import * as SkeletonUtils from 'three/examples/jsm/utils/SkeletonUtils.js';
import { getTerrainHeight } from './environment.js';
import { getRampPoint } from './tower.js';

export const NPC_ARCHETYPES = [
  { id: 'brick_mason', label: 'Mud-Brick Mason', roughness: 0.92, metalness: 0.0, pool: 6 },
  { id: 'water_carrier', label: 'Water Carrier', roughness: 0.92, metalness: 0.0, pool: 4 },
  { id: 'foreman', label: 'Foreman / Merchant', roughness: 0.92, metalness: 0.0, pool: 4 },
  { id: 'royal_scribe', label: 'Royal Scribe', roughness: 0.92, metalness: 0.0, pool: 4 },
  { id: 'temple_priest', label: 'Temple Priest', roughness: 0.92, metalness: 0.0, pool: 3 },
  { id: 'bronze_guard', label: 'Bronze Sentry', roughness: 0.62, metalness: 0.35, pool: 3 },
];

const RIG_BIND_DIST_SQ = 50 * 50;
const RIG_RELEASE_DIST_SQ = 60 * 60;
const EVICT_MARGIN = 5.0;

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

function createFallbackGeometry() {
  const robe = new THREE.CylinderGeometry(0.18, 0.28, 1.38, 10);
  robe.translate(0, 0.69, 0);
  return robe;
}

function makeCrowdMaterial(srcMat, arch) {
  if (srcMat && srcMat.map) {
    return new THREE.MeshStandardMaterial({
      color: 0xf2ede6,
      map: srcMat.map,
      roughness: arch.id === 'bronze_guard' ? 0.58 : 0.92,
      metalness: arch.id === 'bronze_guard' ? 0.32 : 0.0,
      side: THREE.DoubleSide,
    });
  }
  return new THREE.MeshStandardMaterial({
    color: 0xffffff,
    vertexColors: true,
    roughness: arch.roughness,
    metalness: arch.metalness,
    side: THREE.DoubleSide,
  });
}

async function loadArchetypeGLB(loader, arch) {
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
  geom.deleteAttribute('skinIndex');
  geom.deleteAttribute('skinWeight');
  if (!geom.attributes.normal) {
    geom.computeVertexNormals();
  }
  if (geom.attributes.uv && !geom.attributes.uv1) {
    geom.setAttribute('uv1', geom.attributes.uv);
  }
  geom.computeBoundingBox();
  const bb = geom.boundingBox;
  const cx = (bb.min.x + bb.max.x) * 0.5;
  const cz = (bb.min.z + bb.max.z) * 0.5;
  geom.translate(-cx, -bb.min.y, -cz);
  geom.computeBoundingSphere();

  const srcMat = Array.isArray(foundMesh.material) ? foundMesh.material[0] : foundMesh.material;
  const crowdMat = makeCrowdMaterial(srcMat, arch);
  const idleClip = gltf.animations?.find((c) => c.name === 'Idle') || null;
  const walkClip = gltf.animations?.find((c) => c.name === 'Walk') || null;

  gltf.scene.traverse((obj) => {
    if (obj.isMesh) {
      obj.castShadow = true;
      obj.receiveShadow = true;
      if (obj.material) {
        obj.material = makeCrowdMaterial(Array.isArray(obj.material) ? obj.material[0] : obj.material, arch);
      }
    }
  });

  return {
    gltf,
    geometry: geom,
    crowdMat,
    idleClip,
    walkClip,
    hasPBR: Boolean(srcMat && srcMat.map),
    hasRig: Boolean(gltf.animations && gltf.animations.length > 0),
  };
}

function buildPlacements() {
  const rng = seededRand(2100);
  const placements = [];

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
    });
  }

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
    });
  }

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
    });
  }

  const heroSpots = [
    { archetype: 'bronze_guard', x: -3.2, y: 0.08, z: 43.2, yaw: 0.12, scale: 1.04 },
    { archetype: 'bronze_guard', x: 3.2, y: 0.08, z: 43.2, yaw: -0.12, scale: 1.04 },
    { archetype: 'bronze_guard', x: -3.2, y: 0.08, z: 33.4, yaw: Math.PI - 0.12, scale: 1.03 },
    { archetype: 'bronze_guard', x: 3.2, y: 0.08, z: 33.4, yaw: Math.PI + 0.12, scale: 1.03 },
    { archetype: 'bronze_guard', x: -3.1, y: 0.08, z: -43.0, yaw: Math.PI, scale: 1.02 },
    { archetype: 'bronze_guard', x: 3.1, y: 0.08, z: -43.0, yaw: Math.PI, scale: 1.02 },
    { archetype: 'temple_priest', x: -5.4, y: 0.08, z: 6.8, yaw: 2.48, scale: 1.03 },
    { archetype: 'temple_priest', x: 5.5, y: 0.08, z: 6.6, yaw: -2.45, scale: 1.02 },
    { archetype: 'temple_priest', x: 0.0, y: 0.08, z: -8.6, yaw: 0.0, scale: 1.04 },
    { archetype: 'royal_scribe', x: -2.4, y: 0.08, z: 8.6, yaw: 2.86, scale: 1.01 },
    { archetype: 'royal_scribe', x: 2.8, y: 0.08, z: 8.4, yaw: -2.82, scale: 1.02 },
    { archetype: 'foreman', x: 8.2, y: 0.08, z: 18.0, yaw: -0.65, scale: 1.03 },
    { archetype: 'foreman', x: -26.5, y: null, z: 96.0, yaw: 0.35, scale: 1.04 },
    { archetype: 'brick_mason', x: -28.4, y: null, z: 94.8, yaw: 0.65, scale: 1.01 },
    { archetype: 'water_carrier', x: -17.8, y: null, z: 97.5, yaw: -0.55, scale: 1.0 },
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

function sampleNPC(d, time) {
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
    return {
      x: rx,
      y: rp.y + 0.14,
      z: rz,
      heading: Math.atan2(nx - rx, nz - rz),
      walk: true,
      speedScale: Math.min(1.35, Math.max(0.85, Math.abs(d.speed) / 0.002)),
    };
  }
  if (d.mode === 'atrium') {
    const ang = d.angle + time * d.speed;
    const x = Math.sin(ang) * d.r;
    const z = Math.cos(ang) * d.r;
    const sign = d.speed >= 0 ? 1 : -1;
    return {
      x,
      y: 0.08,
      z,
      heading: Math.atan2(Math.cos(ang) * sign, -Math.sin(ang) * sign),
      walk: true,
      speedScale: Math.min(1.25, Math.max(0.75, (Math.abs(d.speed) * d.r) / 1.4)),
    };
  }
  if (d.mode === 'yard') {
    const ang = time * d.speed + d.phase;
    const x = d.cx + Math.cos(ang) * d.radius;
    const z = d.cz + Math.sin(ang) * d.radius;
    const sign = d.speed >= 0 ? 1 : -1;
    return {
      x,
      y: getTerrainHeight(x, z),
      z,
      heading: Math.atan2(-Math.sin(ang) * sign, Math.cos(ang) * sign),
      walk: true,
      speedScale: Math.min(1.25, Math.max(0.75, (Math.abs(d.speed) * d.radius) / 1.4)),
    };
  }
  return { x: d.x, y: d.y, z: d.z, heading: d.yaw, walk: false, speedScale: 1.0 };
}

export async function createNPCCrowd() {
  const group = new THREE.Group();
  group.name = 'MesopotamianNPCCrowd';

  const loader = new GLTFLoader();
  const placements = buildPlacements();
  const byArch = new Map();
  for (const arch of NPC_ARCHETYPES) byArch.set(arch.id, []);
  for (const p of placements) byArch.get(p.archetype).push(p);

  const loadedEntries = [];
  let totalPoolRigs = 0;

  const results = await Promise.allSettled(
    NPC_ARCHETYPES.map((arch) => loadArchetypeGLB(loader, arch))
  );

  NPC_ARCHETYPES.forEach((arch, idx) => {
    const list = byArch.get(arch.id);
    if (!list.length) return;
    const res = results[idx];
    const ok = res.status === 'fulfilled';
    if (!ok) {
      console.warn(`[NPC] Failed to load ${arch.id}.glb, using fallback geometry:`, res.reason);
    }
    const data = ok ? res.value : null;

    const geometry = data ? data.geometry : createFallbackGeometry();
    const material = data
      ? data.crowdMat
      : new THREE.MeshStandardMaterial({ color: 0xc8ad86, roughness: arch.roughness, metalness: arch.metalness });

    const mesh = new THREE.InstancedMesh(geometry, material, list.length);
    mesh.name = `NPC_${arch.id}`;
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    group.add(mesh);

    // Dynamic proximity rig pool (24 live SkeletonUtils clones across all zones!)
    const pool = [];
    if (data && data.hasRig) {
      for (let s = 0; s < arch.pool; s++) {
        const obj = SkeletonUtils.clone(data.gltf.scene);
        obj.visible = false;
        group.add(obj);
        const mixer = new THREE.AnimationMixer(obj);
        const idleAction = data.idleClip ? mixer.clipAction(data.idleClip) : null;
        const walkAction = data.walkClip ? mixer.clipAction(data.walkClip) : null;
        pool.push({
          obj,
          mixer,
          idleAction,
          walkAction,
          activeAction: null,
          npcIdx: -1,
          lastNpcIdx: -2,
          mode: '',
        });
        totalPoolRigs++;
      }
    }

    loadedEntries.push({
      id: arch.id,
      label: arch.label,
      mesh,
      list,
      pool,
      loadedFromGLB: ok,
      hasPBR: Boolean(data?.hasPBR),
      triangles: geometry.index ? geometry.index.count / 3 : geometry.attributes.position.count / 3,
    });
  });

  const dummy = new THREE.Object3D();
  const hiddenMat = new THREE.Matrix4().makeScale(0, 0, 0);

  function update(time, dt = 0.016, viewerPos = null) {
    const stepDt = Math.min(dt, 0.05);
    const vx = viewerPos ? viewerPos.x : 26;
    const vy = viewerPos ? viewerPos.y : 14;
    const vz = viewerPos ? viewerPos.z : 152;

    for (let a = 0; a < loadedEntries.length; a++) {
      const { mesh, list, pool } = loadedEntries[a];
      const samples = new Array(list.length);
      const dist2 = new Array(list.length);
      const candidates = [];

      for (let i = 0; i < list.length; i++) {
        const s = sampleNPC(list[i], time);
        samples[i] = s;
        if (pool.length) {
          const dx = s.x - vx;
          const dy = s.y - vy;
          const dz = s.z - vz;
          const d2 = dx * dx + dy * dy + dz * dz;
          dist2[i] = d2;
          if (d2 <= RIG_BIND_DIST_SQ) candidates.push([d2, i]);
        }
      }

      // Sticky slot ownership with hysteresis (prevents per-frame rank-swap thrashing!)
      const bound = new Set();
      const freeSlots = [];
      for (let slot = 0; slot < pool.length; slot++) {
        const r = pool[slot];
        if (r.npcIdx >= 0 && r.npcIdx < list.length && dist2[r.npcIdx] <= RIG_RELEASE_DIST_SQ) {
          bound.add(r.npcIdx);
        } else {
          r.npcIdx = -1;
          freeSlots.push(slot);
        }
      }

      const unbound = candidates.filter((c) => !bound.has(c[1])).sort((p, q) => p[0] - q[0]);
      let uPtr = 0;
      while (freeSlots.length && uPtr < unbound.length) {
        const slot = freeSlots.pop();
        const npcIdx = unbound[uPtr++][1];
        pool[slot].npcIdx = npcIdx;
        bound.add(npcIdx);
      }

      while (uPtr < unbound.length) {
        const candD = Math.sqrt(unbound[uPtr][0]);
        const candIdx = unbound[uPtr][1];
        let farSlot = -1;
        let farD = -1;
        for (let slot = 0; slot < pool.length; slot++) {
          const bIdx = pool[slot].npcIdx;
          if (bIdx >= 0) {
            const bd = Math.sqrt(dist2[bIdx]);
            if (bd > farD) {
              farD = bd;
              farSlot = slot;
            }
          }
        }
        if (farSlot >= 0 && farD > candD + EVICT_MARGIN) {
          bound.delete(pool[farSlot].npcIdx);
          pool[farSlot].npcIdx = candIdx;
          bound.add(candIdx);
          uPtr++;
        } else {
          break;
        }
      }

      for (let slot = 0; slot < pool.length; slot++) {
        const r = pool[slot];
        const npcIdx = r.npcIdx;
        if (npcIdx >= 0) {
          const d = list[npcIdx];
          const s = samples[npcIdx];
          r.obj.visible = true;
          r.obj.position.set(s.x, s.y, s.z);
          r.obj.rotation.set(0, s.heading, 0);
          r.obj.scale.setScalar(d.scale);

          const wantMode = s.walk ? 'Walk' : 'Idle';
          const wantAct = s.walk ? r.walkAction : r.idleAction;
          if (wantAct && (r.mode !== wantMode || r.lastNpcIdx !== npcIdx)) {
            if (r.activeAction && r.activeAction !== wantAct) r.activeAction.stop();
            wantAct.reset().play();
            const dur = wantAct.getClip().duration || 1.0;
            wantAct.time = ((d.phase + time * s.speedScale) % dur + dur) % dur;
            r.activeAction = wantAct;
            r.mode = wantMode;
            r.lastNpcIdx = npcIdx;
          }
          if (wantAct) wantAct.timeScale = s.speedScale;
          r.mixer.update(stepDt);
        } else {
          r.obj.visible = false;
          r.lastNpcIdx = -2;
        }
      }

      for (let i = 0; i < list.length; i++) {
        if (bound.has(i)) {
          mesh.setMatrixAt(i, hiddenMat);
        } else {
          const d = list[i];
          const s = samples[i];
          dummy.position.set(s.x, s.y, s.z);
          dummy.rotation.set(0, s.heading, 0);
          dummy.scale.setScalar(d.scale);
          dummy.updateMatrix();
          mesh.setMatrixAt(i, dummy.matrix);
        }
      }
      mesh.instanceMatrix.needsUpdate = true;
    }
  }

  update(0, 0, { x: 26, y: 14, z: 152 });

  return {
    group,
    update,
    summary: loadedEntries.map((e) => ({
      id: e.id,
      label: e.label,
      count: e.list.length,
      loadedFromGLB: e.loadedFromGLB,
      hasPBR: e.hasPBR,
      triangles: Math.round(e.triangles),
    })),
    animatedCount: totalPoolRigs,
    totalCount: placements.length,
  };
}
