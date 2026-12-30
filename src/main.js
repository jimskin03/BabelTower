import * as THREE from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { createTextures } from './textures.js';
import { createEnvironment } from './environment.js';
import { createTower } from './tower.js';
import { createSettlement } from './settlement.js';
import { createNPCCrowd } from './npcs.js';
import { PlayerController } from './player.js';
import { BabelAudio } from './audio.js';

const canvas = document.getElementById('scene-canvas');
const loadingScreen = document.getElementById('loading-screen');
const loadingBar = document.getElementById('loading-bar-fill');
const loadingStatus = document.getElementById('loading-status');
const startOverlay = document.getElementById('start-overlay');
const enterBtn = document.getElementById('enter-btn');
const hud = document.getElementById('hud');
const demoChip = document.getElementById('demo-chip');

const params = new URLSearchParams(location.search);
const demoMode = params.has('demo');
const captureMode = params.has('capture');
const shotIndex = params.has('shot') ? Number(params.get('shot')) : null;
const zoneNameEl = document.getElementById('zone-name');
const modeTagEl = document.getElementById('mode-tag');
const coordsReadoutEl = document.getElementById('coords-readout');
const musicBtn = document.getElementById('music-btn');
const wpButtons = Array.from(document.querySelectorAll('.wp-btn'));

const setProgress = (pct, text) => {
  loadingBar.style.width = `${pct}%`;
  loadingStatus.textContent = text;
};

async function init() {
  setProgress(15, 'Initializing WebGL renderer…');
  await new Promise((r) => setTimeout(r, 20));

  const renderer = new THREE.WebGLRenderer({
    canvas,
    antialias: true,
    powerPreference: 'high-performance',
    preserveDrawingBuffer: captureMode,
  });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
  renderer.setSize(window.innerWidth, window.innerHeight);
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.06;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;

  const scene = new THREE.Scene();
  // Warm hazy Mesopotamian horizon fog — light enough to keep storm sky, clouds & river vivid
  scene.fog = new THREE.FogExp2('#b5a389', 0.00142);

  const camera = new THREE.PerspectiveCamera(60, window.innerWidth / window.innerHeight, 0.25, 1800);

  // Lighting matching the reference photo:
  // Warm golden directional sunlight breaking from right-front-high
  const sunLight = new THREE.DirectionalLight('#ffdfb2', 3.1);
  sunLight.position.set(165, 118, 92);
  sunLight.castShadow = true;
  sunLight.shadow.mapSize.set(2048, 2048);
  sunLight.shadow.camera.near = 20;
  sunLight.shadow.camera.far = 420;
  const sd = 135;
  sunLight.shadow.camera.left = -sd;
  sunLight.shadow.camera.right = sd;
  sunLight.shadow.camera.top = sd;
  sunLight.shadow.camera.bottom = -sd;
  sunLight.shadow.bias = -0.0005;
  sunLight.shadow.normalBias = 0.04;
  scene.add(sunLight);

  // Cool stormy overcast sky vs warm ochre ground bounce
  const hemiLight = new THREE.HemisphereLight('#92a5b8', '#7a5c3c', 0.92);
  scene.add(hemiLight);

  // Subtle rim light from upper-left storm break to define scaffolding silhouette
  const rimLight = new THREE.DirectionalLight('#b6c6d6', 0.55);
  rimLight.position.set(-140, 80, -60);
  scene.add(rimLight);

  setProgress(35, 'Generating weathered sandstone & wood textures…');
  await new Promise((r) => setTimeout(r, 20));
  const maxAniso = Math.min(8, renderer.capabilities.getMaxAnisotropy());
  const textures = createTextures(maxAniso);

  setProgress(58, 'Shaping Mesopotamian valley, river & storm sky…');
  await new Promise((r) => setTimeout(r, 20));
  const env = createEnvironment(textures);
  scene.add(env.group);

  setProgress(76, 'Erecting the Tower of Babel & spiral ramp…');
  await new Promise((r) => setTimeout(r, 20));
  const tower = createTower(textures);
  scene.add(tower.group);

  // Warm interior flickering point lights inside the Grand Atrium
  const atriumLights = [];
  const lightPositions = [
    [0, 14, 0, 2.2, 65],
    [18, 4.5, 14, 1.4, 34],
    [-18, 4.5, 14, 1.4, 34],
    [18, 4.5, -14, 1.4, 34],
    [-18, 4.5, -14, 1.4, 34],
    [0, 4.5, 34, 1.2, 26], // Front portal beacon glow
  ];
  for (const [x, y, z, intensity, dist] of lightPositions) {
    const pl = new THREE.PointLight('#ffaa55', intensity * 12, dist, 1.5);
    pl.position.set(x, y, z);
    scene.add(pl);
    atriumLights.push({ light: pl, baseIntensity: intensity * 12 });
  }

  setProgress(86, 'Lighting brick kilns & populating workshops…');
  await new Promise((r) => setTimeout(r, 20));
  const settlement = createSettlement(textures);
  scene.add(settlement.group);

  setProgress(93, 'Loading realistic Mesopotamian NPCs…');
  const npcs = await createNPCCrowd();
  scene.add(npcs.group);

  const allColliders = [...tower.colliders, ...settlement.colliders];
  const audio = new BabelAudio();
  audio.onMusicChange((on) => {
    if (!musicBtn) return;
    musicBtn.textContent = on ? '♪ Music: ON' : '♪ Music: OFF';
    musicBtn.classList.toggle('muted', !on);
  });
  musicBtn?.addEventListener('click', (e) => {
    e.stopPropagation();
    audio.toggleMusic();
  });

  const player = new PlayerController(camera, canvas, {
    walkables: tower.walkables,
    colliders: allColliders,
    onZoneChange: (zone, flyMode, alt) => {
      zoneNameEl.textContent = zone;
      modeTagEl.textContent = flyMode ? 'FLY' : 'WALK';
      modeTagEl.classList.toggle('fly', flyMode);
      coordsReadoutEl.textContent = `${alt}m alt`;
    },
    onWaypointChange: (idx) => {
      wpButtons.forEach((btn, i) => btn.classList.toggle('active', i === idx));
      if (audio.started) audio.playWaypoint();
    },
    onStep: (onStone, sprint) => audio.playFootstep(onStone, sprint),
    onJump: () => audio.playJump(),
    onLand: (vy) => audio.playLand(vy),
  });

  if (shotIndex !== null && Number.isFinite(shotIndex)) {
    player.teleportToWaypoint(shotIndex);
  } else if (demoMode) {
    player.startCinematic();
  }

  const takeControl = () => {
    if (!player.cinematic) return;
    player.stopCinematic();
    demoChip?.classList.add('hidden');
    hud.classList.remove('hidden');
    player.lockPointer();
  };
  demoChip?.addEventListener('click', (e) => {
    e.stopPropagation();
    takeControl();
  });

  // Expose debug handle for automated inspection
  window.__BABEL__ = {
    player,
    camera,
    scene,
    npcs,
    ready: false,
    teleport: (idx) => player.teleportToWaypoint(idx),
    takeControl,
  };

  // Post-processing composer (subtle cinematic bloom on sun clouds, kilns & torches)
  const composer = new EffectComposer(renderer);
  composer.addPass(new RenderPass(scene, camera));
  const bloomPass = new UnrealBloomPass(
    new THREE.Vector2(window.innerWidth, window.innerHeight),
    0.22,
    0.45,
    0.88
  );
  composer.addPass(bloomPass);
  composer.addPass(new OutputPass());

  // UI interactions
  let hudVisible = true;
  enterBtn.addEventListener('click', () => {
    if (player.cinematic) player.stopCinematic();
    demoChip?.classList.add('hidden');
    startOverlay.classList.add('hidden');
    hud.classList.remove('hidden');
    audio.start();
    audio.playClick();
    player.lockPointer();
  });

  wpButtons.forEach((btn) => {
    btn.addEventListener('click', (e) => {
      e.stopPropagation();
      const idx = Number(btn.dataset.wp);
      player.teleportToWaypoint(idx);
      canvas.focus?.();
    });
  });

  window.addEventListener('keydown', (e) => {
    if (
      player.cinematic &&
      ['KeyW', 'KeyA', 'KeyS', 'KeyD', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Space', 'KeyF'].includes(e.code)
    ) {
      takeControl();
    }
    if (e.code === 'KeyH') {
      hudVisible = !hudVisible;
      hud.classList.toggle('hidden', !hudVisible);
    } else if (e.code === 'KeyM') {
      audio.toggleMusic();
    }
  });

  document.addEventListener('pointerlockchange', () => {
    if (document.pointerLockElement === canvas) {
      startOverlay.classList.add('hidden');
      hud.classList.remove('hidden');
    }
  });

  window.addEventListener('resize', () => {
    const w = window.innerWidth;
    const h = window.innerHeight;
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderer.setSize(w, h);
    composer.setSize(w, h);
  });

  setProgress(100, 'Ready');
  await new Promise((r) => setTimeout(r, 180));
  loadingScreen.classList.add('hidden');
  const staged = demoMode || (shotIndex !== null && Number.isFinite(shotIndex));
  if (staged) {
    startOverlay.classList.add('hidden');
    hud.classList.add('hidden');
    const embedded = window.self !== window.top;
    if (demoMode && shotIndex === null && !captureMode && !embedded) {
      demoChip?.classList.remove('hidden');
    }
  } else {
    startOverlay.classList.remove('hidden');
    hud.classList.remove('hidden');
  }

  // Animation loop
  const clock = new THREE.Clock();
  let altTimer = 0;

  let announced = false;

  function animate() {
    requestAnimationFrame(animate);
    const dt = clock.getDelta();
    const elapsed = clock.elapsedTime;

    player.update(dt);
    env.update(elapsed);
    tower.update(elapsed);
    settlement.update(elapsed);
    npcs.update(elapsed, dt, player.position);

    // Subtle interior brazier flicker
    for (let i = 0; i < atriumLights.length; i++) {
      const al = atriumLights[i];
      al.light.intensity = al.baseIntensity * (0.92 + Math.sin(elapsed * 7.2 + i * 1.9) * 0.1);
    }

    altTimer += dt;
    if (altTimer > 0.15) {
      altTimer = 0;
      const alt = Math.round(Math.max(0, player.position.y - 1.75));
      coordsReadoutEl.textContent = `${alt}m alt`;
      const rXZ = Math.hypot(player.position.x, player.position.z);
      audio.updateAmbience(alt, rXZ < 34.8 && player.position.y < 56.5);
    }

    composer.render();
    if (!announced) {
      announced = true;
      window.__BABEL__.ready = true;
    }
  }

  animate();
}

init().catch((err) => {
  console.error('Failed to initialize Tower of Babel:', err);
  loadingStatus.textContent = `Error: ${err.message}`;
});
