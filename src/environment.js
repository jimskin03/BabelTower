import * as THREE from 'three';

function hash2(x, z) {
  const s = Math.sin(x * 127.1 + z * 311.7) * 43758.5453123;
  return s - Math.floor(s);
}

function noise2(x, z) {
  const ix = Math.floor(x);
  const iz = Math.floor(z);
  const fx = x - ix;
  const fz = z - iz;
  const ux = fx * fx * (3 - 2 * fx);
  const uz = fz * fz * (3 - 2 * fz);
  const a = hash2(ix, iz);
  const b = hash2(ix + 1, iz);
  const c = hash2(ix, iz + 1);
  const d = hash2(ix + 1, iz + 1);
  return a + (b - a) * ux + (c - a) * uz + (a - b - c + d) * ux * uz;
}

function fbm(x, z, octaves = 4) {
  let v = 0;
  let amp = 0.5;
  let freq = 1;
  for (let i = 0; i < octaves; i++) {
    v += noise2(x * freq, z * freq) * amp;
    freq *= 2.02;
    amp *= 0.5;
  }
  return v;
}

function smoothstep(edge0, edge1, x) {
  const t = Math.max(0, Math.min(1, (x - edge0) / (edge1 - edge0)));
  return t * t * (3 - 2 * t);
}

// Compute terrain height matching the reference photo:
// - Broad flat basin around the tower (r < 92)
// - Raised rocky Overlook Ridge in the front-right foreground (matching photo bottom-right)
// - Gentle distant Mesopotamian hills & mesas along the outer horizon
// - Shallow depressed river channels running across left & right distant plains
export function getTerrainHeight(x, z) {
  const r = Math.hypot(x, z);

  // Subtle ground undulation outside immediate tower footprint
  const basinMask = smoothstep(46, 85, r);
  let h = (fbm(x * 0.018, z * 0.018, 4) - 0.5) * 1.4 * basinMask;

  // Overlook ridge shifted slightly right so the camera sits cleanly on its crest with an unobstructed vista!
  const dx1 = x - 86;
  const dz1 = z - 124;
  const ridgeDist = Math.hypot(dx1 * 0.85, dz1 * 0.92);
  const ridge = Math.max(0, 1 - ridgeDist / 56);
  h += Math.pow(ridge, 1.8) * 16.5;

  // Natural high Overlook platform at (26, 152) matching the reference photo's elevated vantage point
  const dx2 = x - 26;
  const dz2 = z - 156;
  const shoulderDist = Math.hypot(dx2 * 0.68, dz2 * 0.95);
  const shoulder = Math.max(0, 1 - shoulderDist / 46);
  h += Math.pow(shoulder, 1.6) * 15.0;

  // Rocky micro-detail on the overlook ridge
  const ridgeRough = smoothstep(1.0, 6.0, ridge * 16.5);
  h += (fbm(x * 0.085, z * 0.085, 3) - 0.45) * 2.4 * ridgeRough;

  // Subtle river carving slightly closer so it gleams beautifully from the Overlook Ridge
  const riverLeftZ = -28 + Math.sin(x * 0.015) * 32 + (x + 150) * 0.12;
  const dRiverL = Math.abs(z - riverLeftZ);
  if (x < -105) {
    const carve = (1 - smoothstep(10, 26, dRiverL)) * smoothstep(-105, -140, x);
    h = h * (1 - carve * 0.85) - carve * 2.1;
  }

  const riverRightZ = -24 + Math.sin((x - 115) * 0.016) * 34 - (x - 150) * 0.1;
  const dRiverR = Math.abs(z - riverRightZ);
  if (x > 108) {
    const carve = (1 - smoothstep(11, 28, dRiverR)) * smoothstep(108, 145, x);
    h = h * (1 - carve * 0.85) - carve * 2.1;
  }

  // Distant rolling hills and flat-topped mesas
  if (r > 195) {
    const hillMask = smoothstep(195, 390, r);
    const n = fbm(x * 0.0055 + 11.3, z * 0.0055 - 4.7, 4);
    const mesa = Math.min(0.68, n) / 0.68;
    h += (Math.pow(mesa, 1.6) * 34 + n * 16) * hillMask;
  }

  // Keep immediate tower interior and foundation completely flat at y = 0
  if (r < 48) {
    h = 0;
  }

  return h;
}

export function isRoadArea(x, z) {
  const r = Math.hypot(x, z);
  // Ring road circling the tower around r = 64..76
  const ring = Math.abs(r - 68);
  const ringFactor = 1 - smoothstep(3.5, 9.5, ring);

  // Approach road sweeping from front-right (ramp start) into the foreground yard
  const dx = x - 18;
  const dz = z - 88;
  const curveX = 18 - Math.pow((z - 52) * 0.024, 2) * 18;
  const approachFactor =
    z > 36 && z < 138 ? 1 - smoothstep(4, 11, Math.abs(x - curveX)) : 0;

  // Front yard track leading right to the central portal
  const portalTrack =
    z > 38 && z < 96 ? 1 - smoothstep(3.5, 8.5, Math.abs(x)) : 0;

  // Secondary track swinging left toward the kilns
  const kilnTrack =
    x < -12 && x > -115 && z > 20 && z < 115
      ? 1 - smoothstep(4, 10, Math.abs(z - (66 + Math.sin(x * 0.04) * 14)))
      : 0;

  return Math.max(ringFactor * 0.85, approachFactor * 0.9, portalTrack * 0.9, kilnTrack * 0.78);
}

function createSkyDome() {
  const geo = new THREE.SphereGeometry(900, 48, 32);
  const mat = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    uniforms: {
      uTime: { value: 0 },
      uSunDir: { value: new THREE.Vector3(0.68, 0.24, -0.69).normalize() },
    },
    vertexShader: /* glsl */ `
      varying vec3 vWorldDir;
      void main() {
        vec4 worldPos = modelMatrix * vec4(position, 1.0);
        vWorldDir = normalize(worldPos.xyz);
        gl_Position = projectionMatrix * viewMatrix * worldPos;
      }
    `,
    fragmentShader: /* glsl */ `
      uniform float uTime;
      uniform vec3 uSunDir;
      varying vec3 vWorldDir;

      float hash(vec2 p) {
        return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
      }

      float noise(vec2 p) {
        vec2 i = floor(p);
        vec2 f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        float a = hash(i);
        float b = hash(i + vec2(1.0, 0.0));
        float c = hash(i + vec2(0.0, 1.0));
        float d = hash(i + vec2(1.0, 1.0));
        return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
      }

      float fbm(vec2 p) {
        float v = 0.0;
        float a = 0.5;
        mat2 rot = mat2(0.80, -0.60, 0.60, 0.80);
        for (int i = 0; i < 5; i++) {
          v += a * noise(p);
          p = rot * p * 2.03 + vec2(1.7, 9.2);
          a *= 0.5;
        }
        return v;
      }

      void main() {
        vec3 dir = normalize(vWorldDir);
        float elev = clamp(dir.y, -0.1, 1.0);

        // Bold storm-vs-sunlight split matching the reference photo!
        // Left side (-x) brooding charcoal-slate storm clouds; right side (+x) luminous sunlit break
        float sideBias = smoothstep(-0.68, 0.72, dir.x * 0.90 - dir.z * 0.22);

        vec3 horizonWarm = vec3(0.90, 0.79, 0.60);
        vec3 horizonCool = vec3(0.54, 0.53, 0.50);
        vec3 horizonColor = mix(horizonCool, horizonWarm, sideBias);

        vec3 zenithStorm = vec3(0.18, 0.20, 0.23);
        vec3 zenithBright = vec3(0.68, 0.66, 0.60);
        vec3 zenithColor = mix(zenithStorm, zenithBright, sideBias * 0.88);

        vec3 sky = mix(horizonColor, zenithColor, pow(clamp(elev, 0.0, 1.0), 0.48));

        // Layered dramatic storm & sunlit cumulonimbus clouds
        if (dir.y > -0.02) {
          vec2 uv = dir.xz / (max(dir.y, 0.04) + 0.14);
          vec2 drift = vec2(uTime * 0.008, -uTime * 0.003);
          float c1 = fbm(uv * 0.95 + drift);
          float c2 = fbm(uv * 2.1 - drift * 0.6 + vec2(4.2, -1.9));
          float c3 = fbm(uv * 4.2 + drift * 0.35 + vec2(-2.1, 5.4));
          float raw = c1 * 0.58 + c2 * 0.28 + c3 * 0.14;
          float cloudDensity = smoothstep(0.28, 0.72, raw);

          vec3 darkCloud = vec3(0.19, 0.20, 0.22);
          vec3 midCloud = vec3(0.52, 0.51, 0.48);
          vec3 brightCloud = vec3(0.97, 0.92, 0.82);

          float sunAlign = clamp(dot(dir, uSunDir), 0.0, 1.0);
          float lightMix = clamp(c2 * 0.5 + sideBias * 0.75 + (1.0 - c1) * 0.25, 0.0, 1.0);
          vec3 cloudCol = mix(darkCloud, midCloud, smoothstep(0.18, 0.78, lightMix));
          cloudCol = mix(cloudCol, brightCloud, pow(sunAlign, 1.4) * 0.7 + sideBias * smoothstep(0.45, 0.85, 1.0 - c1 * 0.55) * 0.55);

          float horizonFade = smoothstep(-0.01, 0.09, dir.y);
          sky = mix(sky, cloudCol, cloudDensity * horizonFade * 0.94);
        }

        // Warm golden sun halo breaking through right-side clouds
        float sunDot = max(dot(dir, uSunDir), 0.0);
        sky += vec3(1.0, 0.84, 0.56) * pow(sunDot, 10.0) * 0.42;
        sky += vec3(1.0, 0.95, 0.84) * pow(sunDot, 160.0) * 0.75;

        // Subtle warm horizon haze
        float haze = exp(-max(dir.y, 0.0) * 11.0);
        vec3 hazeCol = mix(vec3(0.60, 0.55, 0.48), vec3(0.90, 0.79, 0.62), sideBias);
        sky = mix(sky, hazeCol, haze * 0.52);

        gl_FragColor = vec4(sky, 1.0);
      }
    `,
  });

  const mesh = new THREE.Mesh(geo, mat);
  mesh.frustumCulled = false;
  return { mesh, material: mat };
}

function createRiverMesh() {
  const group = new THREE.Group();
  // Reflective sky-tinted Mesopotamian river
  const riverMat = new THREE.MeshPhysicalMaterial({
    color: new THREE.Color('#9ab2b8'),
    roughness: 0.12,
    metalness: 0.35,
    reflectivity: 1.0,
    clearcoat: 1.0,
    clearcoatRoughness: 0.12,
    emissive: new THREE.Color('#3b4c52'),
    emissiveIntensity: 0.28,
    transparent: true,
    opacity: 0.94,
  });

  const buildRibbon = (pts, width) => {
    const curve = new THREE.CatmullRomCurve3(pts);
    const segments = 64;
    const positions = [];
    const uvs = [];
    const indices = [];

    for (let i = 0; i <= segments; i++) {
      const t = i / segments;
      const p = curve.getPoint(t);
      const tan = curve.getTangent(t).normalize();
      const perp = new THREE.Vector3(-tan.z, 0, tan.x);
      const w = width * (0.85 + Math.sin(t * Math.PI * 3) * 0.22);

      const left = p.clone().addScaledVector(perp, -w * 0.5);
      const right = p.clone().addScaledVector(perp, w * 0.5);
      positions.push(left.x, left.y, left.z, right.x, right.y, right.z);
      uvs.push(0, t * 8, 1, t * 8);

      if (i < segments) {
        const a = i * 2;
        indices.push(a, a + 1, a + 2, a + 1, a + 3, a + 2);
      }
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
    geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
    geo.setIndex(indices);
    geo.computeVertexNormals();
    const m = new THREE.Mesh(geo, riverMat);
    m.receiveShadow = true;
    return m;
  };

  // Left distant winding river gleaming clearly past the kilns
  const leftPts = [
    new THREE.Vector3(-340, -0.55, -110),
    new THREE.Vector3(-245, -0.55, -18),
    new THREE.Vector3(-185, -0.55, -52),
    new THREE.Vector3(-142, -0.55, -8),
    new THREE.Vector3(-116, -0.55, -62),
    new THREE.Vector3(-165, -0.55, -140),
    new THREE.Vector3(-240, -0.55, -210),
  ];
  group.add(buildRibbon(leftPts, 28));

  // Right distant winding river curving brightly behind the right village
  const rightPts = [
    new THREE.Vector3(114, -0.55, -72),
    new THREE.Vector3(152, -0.55, -4),
    new THREE.Vector3(212, -0.55, -36),
    new THREE.Vector3(276, -0.55, 8),
    new THREE.Vector3(345, -0.55, -52),
    new THREE.Vector3(410, -0.55, -140),
  ];
  group.add(buildRibbon(rightPts, 30));

  return { group, material: riverMat };
}

function createSummitClouds(cloudTexture) {
  const group = new THREE.Group();
  const clouds = [];

  // Billowing white-gray storm clouds wrapping the upper-left and twin summit peaks
  // Keep front summit terrace gap slightly clearer so Waypoint 5 gets a breathtaking vista above the clouds!
  const puffConfigs = [
    { x: -24, y: 80, z: 18, s: 44, op: 0.62, tint: 0xdcd8d0 },
    { x: -18, y: 88, z: 12, s: 46, op: 0.66, tint: 0xeae5dc },
    { x: -28, y: 74, z: 8, s: 40, op: 0.56, tint: 0xc8c4be },
    { x: -12, y: 94, z: 6, s: 38, op: 0.44, tint: 0xefe9df },
    { x: 18, y: 88, z: 10, s: 34, op: 0.46, tint: 0xf6eedf },
    { x: -18, y: 96, z: -8, s: 44, op: 0.56, tint: 0xdcd9d3 },
    { x: 12, y: 100, z: -12, s: 40, op: 0.48, tint: 0xf2eadb },
    { x: -30, y: 84, z: -10, s: 44, op: 0.56, tint: 0xc2beb7 },
    { x: 22, y: 94, z: -2, s: 34, op: 0.40, tint: 0xf6edda },
    { x: -22, y: 70, z: 22, s: 32, op: 0.40, tint: 0xcfcac2 },
    { x: 14, y: 77, z: -18, s: 38, op: 0.44, tint: 0xeae2d4 },
    { x: -14, y: 106, z: 0, s: 36, op: 0.48, tint: 0xede8df },
    { x: 26, y: 82, z: 4, s: 32, op: 0.36, tint: 0xf5ebd6 },
    { x: -32, y: 92, z: 4, s: 48, op: 0.54, tint: 0xbebbb6 },
    { x: -18, y: 86, z: -18, s: 42, op: 0.50, tint: 0xd0ccc4 },
    { x: 18, y: 106, z: -6, s: 36, op: 0.40, tint: 0xf4ecd9 },
  ];

  puffConfigs.forEach((cfg, i) => {
    const mat = new THREE.SpriteMaterial({
      map: cloudTexture,
      color: cfg.tint,
      transparent: true,
      opacity: cfg.op,
      depthWrite: false,
      fog: false,
    });
    const sprite = new THREE.Sprite(mat);
    sprite.position.set(cfg.x, cfg.y, cfg.z);
    sprite.scale.set(cfg.s * 1.45, cfg.s * 0.78, 1);
    group.add(sprite);
    clouds.push({
      sprite,
      baseX: cfg.x,
      baseY: cfg.y,
      baseZ: cfg.z,
      speed: 0.14 + (i % 5) * 0.035,
      phase: i * 1.37,
    });
  });

  return { group, clouds };
}

function createAtmosphericDust() {
  const count = 420;
  const positions = new Float32Array(count * 3);
  for (let i = 0; i < count; i++) {
    positions[i * 3] = (Math.random() - 0.5) * 180;
    positions[i * 3 + 1] = 2 + Math.random() * 88;
    positions[i * 3 + 2] = (Math.random() - 0.5) * 180;
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  const mat = new THREE.PointsMaterial({
    color: 0xf3d7a4,
    size: 0.55,
    transparent: true,
    opacity: 0.38,
    depthWrite: false,
  });
  const points = new THREE.Points(geo, mat);
  return points;
}

export function createEnvironment(textures) {
  const group = new THREE.Group();

  // Sky dome
  const sky = createSkyDome();
  group.add(sky.mesh);

  // Terrain mesh with vertex color blending (sandy earth, worn dirt roads, rocky ridges)
  const terrainSize = 900;
  const segments = 190;
  const terrainGeo = new THREE.PlaneGeometry(terrainSize, terrainSize, segments, segments);
  terrainGeo.rotateX(-Math.PI / 2);

  const posAttr = terrainGeo.attributes.position;
  const colors = new Float32Array(posAttr.count * 3);
  const cSand = new THREE.Color('#c9a87a');
  const cRoad = new THREE.Color('#a8875e');
  const cRock = new THREE.Color('#7a6249');
  const cMud = new THREE.Color('#6f5b46');
  const tmpColor = new THREE.Color();

  for (let i = 0; i < posAttr.count; i++) {
    const x = posAttr.getX(i);
    const z = posAttr.getZ(i);
    const y = getTerrainHeight(x, z);
    posAttr.setY(i, y);

    const road = isRoadArea(x, z);
    tmpColor.copy(cSand);

    // Slight darkening on elevated rocky ridges
    const rockFactor = smoothstep(3.5, 13.0, y);
    tmpColor.lerp(cRock, rockFactor * 0.65);

    // Warm dust variations
    const patch = fbm(x * 0.035, z * 0.035, 3);
    tmpColor.lerp(cMud, Math.max(0, (0.42 - patch) * 1.1));

    // Worn tracks and yard paths
    tmpColor.lerp(cRoad, road * 0.72);

    // Darken wet river beds
    if (y < -0.4) {
      tmpColor.lerp(new THREE.Color('#514c42'), smoothstep(-0.4, -1.8, y));
    }

    colors[i * 3] = tmpColor.r;
    colors[i * 3 + 1] = tmpColor.g;
    colors[i * 3 + 2] = tmpColor.b;
  }

  terrainGeo.setAttribute('color', new THREE.BufferAttribute(colors, 3));
  terrainGeo.computeVertexNormals();

  const terrainMat = new THREE.MeshStandardMaterial({
    map: textures.terrain.map,
    bumpMap: textures.terrain.bumpMap,
    bumpScale: 0.45,
    vertexColors: true,
    roughness: 0.94,
    metalness: 0.0,
  });

  const terrainMesh = new THREE.Mesh(terrainGeo, terrainMat);
  terrainMesh.receiveShadow = true;
  group.add(terrainMesh);

  // Foreground rocky boulders on the Overlook Ridge (matching photo bottom-right)
  const rockMat = new THREE.MeshStandardMaterial({
    color: '#8f7252',
    bumpMap: textures.terrain.bumpMap,
    bumpScale: 0.6,
    roughness: 0.92,
  });
  const rockGeo = new THREE.DodecahedronGeometry(1, 1);
  const rockCount = 48;
  const rocks = new THREE.InstancedMesh(rockGeo, rockMat, rockCount);
  rocks.castShadow = true;
  rocks.receiveShadow = true;
  const dummy = new THREE.Object3D();
  for (let i = 0; i < rockCount; i++) {
    const a = (i * 2.3999) % (Math.PI * 2);
    const d = 8 + (i / rockCount) * 46;
    const rx = 56 + Math.cos(a) * d * 0.9;
    const rz = 114 + Math.sin(a) * d * 0.7;
    const ry = getTerrainHeight(rx, rz);
    dummy.position.set(rx, ry + 0.15, rz);
    dummy.rotation.set(i * 0.7, i * 1.3, i * 0.4);
    const sx = 0.8 + (i % 5) * 0.55;
    const sy = 0.45 + (i % 3) * 0.35;
    const sz = 0.7 + (i % 4) * 0.48;
    dummy.scale.set(sx, sy, sz);
    dummy.updateMatrix();
    rocks.setMatrixAt(i, dummy.matrix);
  }
  rocks.instanceMatrix.needsUpdate = true;
  group.add(rocks);

  // Sparse scrub bushes on the rocky overlook ridge
  const bushMat = new THREE.MeshStandardMaterial({ color: '#5b5839', roughness: 0.95 });
  const bushGeo = new THREE.DodecahedronGeometry(0.9, 0);
  const bushes = new THREE.InstancedMesh(bushGeo, bushMat, 24);
  for (let i = 0; i < 24; i++) {
    const bx = 42 + ((i * 19.3) % 52);
    const bz = 92 + ((i * 27.1) % 44);
    const by = getTerrainHeight(bx, bz);
    dummy.position.set(bx, by + 0.5, bz);
    dummy.rotation.set(0, i * 1.1, 0);
    const s = 0.65 + (i % 4) * 0.35;
    dummy.scale.set(s * 1.1, s * 0.9, s);
    dummy.updateMatrix();
    bushes.setMatrixAt(i, dummy.matrix);
  }
  bushes.instanceMatrix.needsUpdate = true;
  group.add(bushes);

  // Winding reflective river
  const river = createRiverMesh();
  group.add(river.group);

  // Cloud clusters wrapping Tiers 5-7 and the summit
  const summitClouds = createSummitClouds(textures.cloudPuff);
  group.add(summitClouds.group);

  // Floating sunlit dust motes
  const dust = createAtmosphericDust();
  group.add(dust);

  function update(time) {
    sky.material.uniforms.uTime.value = time;

    // Gentle drift on summit cloud banks
    for (const c of summitClouds.clouds) {
      c.sprite.position.x = c.baseX + Math.sin(time * c.speed + c.phase) * 3.8;
      c.sprite.position.y = c.baseY + Math.cos(time * c.speed * 0.7 + c.phase) * 0.9;
    }

    // Subtle shimmer on river water
    river.material.roughness = 0.14 + Math.sin(time * 0.8) * 0.025;

    // Slow drift on dust motes
    dust.rotation.y = time * 0.008;
  }

  return { group, terrainMesh, update };
}
