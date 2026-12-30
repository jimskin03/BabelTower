import * as THREE from 'three';

function mulberry32(seed) {
  let a = seed >>> 0;
  return function () {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function hash2D(ix, iy, seed) {
  let h = (ix * 374761393 + iy * 668265263 + seed * 1442695041) | 0;
  h = (h ^ (h >> 13)) * 1274126177;
  return ((h ^ (h >> 16)) >>> 0) / 4294967296;
}

function valueNoise2D(x, y, period, seed) {
  const ix = Math.floor(x);
  const iy = Math.floor(y);
  const fx = x - ix;
  const fy = y - iy;
  const u = fx * fx * (3 - 2 * fx);
  const v = fy * fy * (3 - 2 * fy);
  const x0 = ((ix % period) + period) % period;
  const x1 = (x0 + 1) % period;
  const y0 = ((iy % period) + period) % period;
  const y1 = (y0 + 1) % period;
  const n00 = hash2D(x0, y0, seed);
  const n10 = hash2D(x1, y0, seed);
  const n01 = hash2D(x0, y1, seed);
  const n11 = hash2D(x1, y1, seed);
  return (n00 * (1 - u) + n10 * u) * (1 - v) + (n01 * (1 - u) + n11 * u) * v;
}

function fbmTileable(x, y, baseFreq, octaves, seed) {
  let sum = 0;
  let amp = 0.5;
  let norm = 0;
  let freq = baseFreq;
  for (let i = 0; i < octaves; i++) {
    sum += valueNoise2D(x * freq, y * freq, freq, seed + i * 131) * amp;
    norm += amp;
    amp *= 0.5;
    freq *= 2;
  }
  return sum / norm;
}

function configureTexture(canvas, { isColor = true, repeatX = 1, repeatY = 1, maxAnisotropy = 8 } = {}) {
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(repeatX, repeatY);
  tex.anisotropy = maxAnisotropy;
  if (isColor) {
    tex.colorSpace = THREE.SRGBColorSpace;
  }
  tex.needsUpdate = true;
  return tex;
}

// Fine-grained weathered Babylonian sandstone / sun-baked mud-brick masonry
function createMasonrySet({
  size = 512,
  rows = 24,
  cols = 10,
  baseColors,
  mortarColor,
  weatherStrength = 0.28,
  darkness = 1.0,
  seed = 101,
  maxAnisotropy = 8,
}) {
  const albedoCanvas = document.createElement('canvas');
  const bumpCanvas = document.createElement('canvas');
  const roughCanvas = document.createElement('canvas');
  albedoCanvas.width = bumpCanvas.width = roughCanvas.width = size;
  albedoCanvas.height = bumpCanvas.height = roughCanvas.height = size;

  const actx = albedoCanvas.getContext('2d');
  const bctx = bumpCanvas.getContext('2d');
  const rctx = roughCanvas.getContext('2d');

  // Subtle dusty mortar instead of harsh black grid lines
  actx.fillStyle = mortarColor;
  actx.fillRect(0, 0, size, size);
  bctx.fillStyle = '#5a5a5a';
  bctx.fillRect(0, 0, size, size);
  rctx.fillStyle = '#ececec';
  rctx.fillRect(0, 0, size, size);

  const rand = mulberry32(seed);
  const rowH = size / rows;

  for (let r = 0; r < rows; r++) {
    const offset = (r % 2) * (size / cols) * 0.5 + (rand() - 0.5) * 10;
    const localCols = cols + (rand() > 0.68 ? 2 : rand() < 0.25 ? -1 : 0);
    const colW = size / localCols;
    const mortarGapY = Math.max(1.2, rowH * 0.065);

    for (let c = -1; c <= localCols; c++) {
      const x = c * colW + offset;
      const y = r * rowH;
      const mortarGapX = Math.max(1.2, colW * 0.04);
      const bx = x + mortarGapX * 0.5;
      const by = y + mortarGapY * 0.5;
      const bw = colW - mortarGapX;
      const bh = rowH - mortarGapY;

      const palette = baseColors[Math.floor(rand() * baseColors.length)];
      const shade = (0.87 + rand() * 0.24) * darkness;
      const rr = Math.min(255, Math.max(0, Math.round(palette[0] * shade)));
      const gg = Math.min(255, Math.max(0, Math.round(palette[1] * shade)));
      const bb = Math.min(255, Math.max(0, Math.round(palette[2] * shade)));

      actx.fillStyle = `rgb(${rr},${gg},${bb})`;
      actx.fillRect(bx, by, bw, bh);

      // Gentle weathered top lip & underside shadow
      actx.fillStyle = `rgba(248,226,192,${0.06 + rand() * 0.06})`;
      actx.fillRect(bx, by, bw, 1.5);
      actx.fillStyle = `rgba(54,36,20,${0.08 + rand() * 0.08})`;
      actx.fillRect(bx, by + bh - 1.5, bw, 1.5);

      const bVal = Math.round(135 + rand() * 90);
      bctx.fillStyle = `rgb(${bVal},${bVal},${bVal})`;
      bctx.fillRect(bx + 0.5, by + 0.5, bw - 1, bh - 1);

      const roVal = Math.round(196 + rand() * 48);
      rctx.fillStyle = `rgb(${roVal},${roVal},${roVal})`;
      rctx.fillRect(bx, by, bw, bh);

      // Fine mineral pitting & desert dust mottling
      const specks = 8 + Math.floor(rand() * 8);
      for (let s = 0; s < specks; s++) {
        const sx = bx + rand() * bw;
        const sy = by + rand() * bh;
        const sw = 1 + rand() * 4.5;
        const sh = 1 + rand() * 2.2;
        const dark = rand() > 0.42;
        actx.fillStyle = dark
          ? `rgba(52,36,22,${0.05 + rand() * 0.09})`
          : `rgba(232,204,162,${0.05 + rand() * 0.08})`;
        actx.fillRect(sx, sy, sw, sh);
        bctx.fillStyle = dark ? 'rgba(90,90,90,0.3)' : 'rgba(225,225,225,0.22)';
        bctx.fillRect(sx, sy, sw, sh);
      }
    }
  }

  // Broad natural rain & dust weathering streaks
  for (let i = 0; i < 75; i++) {
    const sx = rand() * size;
    const sw = 6 + rand() * 28;
    const grad = actx.createLinearGradient(sx, 0, sx, size);
    const isLight = rand() > 0.58;
    const alpha = 0.05 + rand() * weatherStrength * 0.32;
    if (isLight) {
      grad.addColorStop(0, 'rgba(218,188,144,0)');
      grad.addColorStop(0.5, `rgba(218,188,144,${alpha})`);
      grad.addColorStop(1, 'rgba(218,188,144,0)');
    } else {
      grad.addColorStop(0, `rgba(54,38,24,${alpha * 1.1})`);
      grad.addColorStop(0.45, `rgba(54,38,24,${alpha * 0.55})`);
      grad.addColorStop(1, 'rgba(54,38,24,0)');
    }
    actx.fillStyle = grad;
    actx.fillRect(sx, 0, sw, size);
  }

  // Organic large-scale tonal variation overlay across the wall
  const overlay = actx.getImageData(0, 0, size, size);
  const data = overlay.data;
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const n = fbmTileable(x / size, y / size, 6, 3, seed + 77);
      const mult = 0.88 + n * 0.24;
      const idx = (y * size + x) * 4;
      data[idx] = Math.min(255, data[idx] * mult);
      data[idx + 1] = Math.min(255, data[idx + 1] * mult);
      data[idx + 2] = Math.min(255, data[idx + 2] * mult);
    }
  }
  actx.putImageData(overlay, 0, 0);

  return {
    map: configureTexture(albedoCanvas, { isColor: true, maxAnisotropy }),
    bumpMap: configureTexture(bumpCanvas, { isColor: false, maxAnisotropy }),
    roughnessMap: configureTexture(roughCanvas, { isColor: false, maxAnisotropy }),
  };
}

function createWoodSet(size = 512, seed = 303, maxAnisotropy = 8) {
  const albedo = document.createElement('canvas');
  const bump = document.createElement('canvas');
  albedo.width = bump.width = size;
  albedo.height = bump.height = size;
  const actx = albedo.getContext('2d');
  const bctx = bump.getContext('2d');
  const rand = mulberry32(seed);

  actx.fillStyle = '#6c4d31';
  actx.fillRect(0, 0, size, size);
  bctx.fillStyle = '#808080';
  bctx.fillRect(0, 0, size, size);

  for (let i = 0; i < 240; i++) {
    const x = rand() * size;
    const w = 1 + rand() * 5;
    const tone = rand();
    const r = Math.round(92 + tone * 52);
    const g = Math.round(66 + tone * 38);
    const b = Math.round(42 + tone * 24);
    actx.fillStyle = `rgba(${r},${g},${b},${0.35 + rand() * 0.35})`;
    actx.fillRect(x, 0, w, size);

    const bv = Math.round(90 + tone * 110);
    bctx.fillStyle = `rgba(${bv},${bv},${bv},0.45)`;
    bctx.fillRect(x, 0, w, size);
  }

  for (let p = 0; p < 6; p++) {
    const px = (p / 6) * size;
    actx.fillStyle = 'rgba(28,18,10,0.42)';
    actx.fillRect(px, 0, 2, size);
    bctx.fillStyle = 'rgba(38,38,38,0.75)';
    bctx.fillRect(px, 0, 2, size);
  }

  return {
    map: configureTexture(albedo, { isColor: true, maxAnisotropy }),
    bumpMap: configureTexture(bump, { isColor: false, maxAnisotropy }),
  };
}

function createTerrainSet(size = 512, seed = 505, maxAnisotropy = 8) {
  const albedo = document.createElement('canvas');
  const bump = document.createElement('canvas');
  albedo.width = bump.width = size;
  albedo.height = bump.height = size;
  const actx = albedo.getContext('2d');
  const bctx = bump.getContext('2d');
  const aImg = actx.createImageData(size, size);
  const bImg = bctx.createImageData(size, size);

  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const u = x / size;
      const v = y / size;
      const n1 = fbmTileable(u, v, 8, 5, seed);
      const n2 = fbmTileable(u, v, 24, 3, seed + 44);
      const crack = Math.abs(fbmTileable(u, v, 16, 3, seed + 99) - 0.5);
      const ridge = crack < 0.028 ? (0.028 - crack) / 0.028 : 0;

      const mix = n1 * 0.7 + n2 * 0.3;
      const r = Math.min(255, Math.max(0, Math.round(176 + (mix - 0.5) * 62 - ridge * 40)));
      const g = Math.min(255, Math.max(0, Math.round(145 + (mix - 0.5) * 52 - ridge * 36)));
      const b = Math.min(255, Math.max(0, Math.round(104 + (mix - 0.5) * 40 - ridge * 26)));

      const idx = (y * size + x) * 4;
      aImg.data[idx] = r;
      aImg.data[idx + 1] = g;
      aImg.data[idx + 2] = b;
      aImg.data[idx + 3] = 255;

      const bv = Math.min(255, Math.max(0, Math.round(128 + (n2 - 0.5) * 140 - ridge * 90)));
      bImg.data[idx] = bv;
      bImg.data[idx + 1] = bv;
      bImg.data[idx + 2] = bv;
      bImg.data[idx + 3] = 255;
    }
  }
  actx.putImageData(aImg, 0, 0);
  bctx.putImageData(bImg, 0, 0);

  return {
    map: configureTexture(albedo, { isColor: true, repeatX: 30, repeatY: 30, maxAnisotropy }),
    bumpMap: configureTexture(bump, { isColor: false, repeatX: 30, repeatY: 30, maxAnisotropy }),
  };
}

function createAdobeSet(size = 512, seed = 707, maxAnisotropy = 8) {
  const albedo = document.createElement('canvas');
  const bump = document.createElement('canvas');
  albedo.width = bump.width = size;
  albedo.height = bump.height = size;
  const actx = albedo.getContext('2d');
  const bctx = bump.getContext('2d');
  const aImg = actx.createImageData(size, size);
  const bImg = bctx.createImageData(size, size);

  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const u = x / size;
      const v = y / size;
      const n = fbmTileable(u, v, 8, 4, seed);
      const streak = fbmTileable(u, v * 0.25, 18, 2, seed + 19);
      const course = Math.sin((y / size) * Math.PI * 36) * 0.06;
      const mud = n * 0.68 + streak * 0.32 + course;

      const r = Math.min(255, Math.max(0, Math.round(182 + (mud - 0.5) * 66)));
      const g = Math.min(255, Math.max(0, Math.round(145 + (mud - 0.5) * 56)));
      const b = Math.min(255, Math.max(0, Math.round(104 + (mud - 0.5) * 44)));

      const idx = (y * size + x) * 4;
      aImg.data[idx] = r;
      aImg.data[idx + 1] = g;
      aImg.data[idx + 2] = b;
      aImg.data[idx + 3] = 255;

      const bv = Math.min(255, Math.max(0, Math.round(125 + (mud - 0.5) * 180)));
      bImg.data[idx] = bv;
      bImg.data[idx + 1] = bv;
      bImg.data[idx + 2] = bv;
      bImg.data[idx + 3] = 255;
    }
  }
  actx.putImageData(aImg, 0, 0);
  bctx.putImageData(bImg, 0, 0);

  return {
    map: configureTexture(albedo, { isColor: true, maxAnisotropy }),
    bumpMap: configureTexture(bump, { isColor: false, maxAnisotropy }),
  };
}

function createCloudPuffTexture(size = 256) {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = size;
  const ctx = canvas.getContext('2d');
  ctx.clearRect(0, 0, size, size);
  const rand = mulberry32(999);

  for (let i = 0; i < 28; i++) {
    const angle = rand() * Math.PI * 2;
    const dist = Math.pow(rand(), 0.72) * size * 0.22;
    const cx = size * 0.5 + Math.cos(angle) * dist;
    const cy = size * 0.5 + Math.sin(angle) * dist;
    const r = size * (0.15 + rand() * 0.21);
    const grad = ctx.createRadialGradient(cx, cy, r * 0.05, cx, cy, r);
    const alpha = 0.08 + rand() * 0.13;
    grad.addColorStop(0, `rgba(255,255,255,${alpha})`);
    grad.addColorStop(0.5, `rgba(242,238,232,${alpha * 0.58})`);
    grad.addColorStop(1, 'rgba(220,216,208,0)');
    ctx.fillStyle = grad;
    ctx.beginPath();
    ctx.arc(cx, cy, r, 0, Math.PI * 2);
    ctx.fill();
  }

  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.needsUpdate = true;
  return tex;
}

export function createTextures(maxAnisotropy = 8) {
  const exteriorMasonry = createMasonrySet({
    size: 512,
    rows: 22,
    cols: 10,
    baseColors: [
      [194, 152, 108],
      [178, 136, 94],
      [168, 125, 86],
      [204, 166, 124],
      [154, 114, 78],
    ],
    mortarColor: '#8c6d4d',
    weatherStrength: 0.34,
    darkness: 1.0,
    seed: 101,
    maxAnisotropy,
  });

  const interiorMasonry = createMasonrySet({
    size: 512,
    rows: 16,
    cols: 8,
    baseColors: [
      [158, 120, 84],
      [142, 106, 72],
      [128, 94, 64],
      [168, 130, 92],
    ],
    mortarColor: '#664a31',
    weatherStrength: 0.42,
    darkness: 0.94,
    seed: 202,
    maxAnisotropy,
  });

  const pavers = createMasonrySet({
    size: 512,
    rows: 12,
    cols: 12,
    baseColors: [
      [182, 150, 112],
      [168, 136, 98],
      [158, 126, 90],
      [194, 164, 126],
    ],
    mortarColor: '#8c6e4d',
    weatherStrength: 0.16,
    darkness: 0.97,
    seed: 404,
    maxAnisotropy,
  });

  const wood = createWoodSet(512, 303, maxAnisotropy);
  const terrain = createTerrainSet(512, 505, maxAnisotropy);
  const adobe = createAdobeSet(512, 707, maxAnisotropy);
  const cloudPuff = createCloudPuffTexture(256);

  return {
    exteriorMasonry,
    interiorMasonry,
    pavers,
    wood,
    terrain,
    adobe,
    cloudPuff,
  };
}
