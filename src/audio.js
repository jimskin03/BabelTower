// Web Audio API manager for Tower of Babel (Three.js build)
// Loads pre-synthesized Mesopotamian music, wind ambience, and interactive SFX.

const SFX_NAMES = [
  'footstep_stone',
  'footstep_sand',
  'jump',
  'land',
  'stone_throw',
  'stone_impact',
  'waypoint',
  'ui_click',
];

export class BabelAudio {
  constructor() {
    this.ctx = null;
    this.musicEnabled = true;
    this.started = false;
    this.buffers = new Map();
    this.musicGain = null;
    this.windGain = null;
    this.musicSource = null;
    this.windSource = null;
    this._onMusicChange = null;
    this._loadingPromise = null;
  }

  onMusicChange(fn) {
    this._onMusicChange = fn;
  }

  async _ensureLoaded() {
    if (this._loadingPromise) return this._loadingPromise;
    this._loadingPromise = (async () => {
      if (!this.ctx) {
        const AC = window.AudioContext || window.webkitAudioContext;
        if (!AC) return;
        this.ctx = new AC();
        this.musicGain = this.ctx.createGain();
        this.musicGain.gain.value = this.musicEnabled ? 0.34 : 0.0;
        this.musicGain.connect(this.ctx.destination);

        this.windGain = this.ctx.createGain();
        this.windGain.gain.value = 0.16;
        this.windGain.connect(this.ctx.destination);
      }

      const base = `${import.meta.env.BASE_URL}audio/`;
      const entries = [
        ['music', `${base}babel_music.mp3`],
        ['wind', `${base}ambient_wind.mp3`],
        ...SFX_NAMES.map((n) => [n, `${base}sfx_${n}.wav`]),
      ];

      await Promise.allSettled(
        entries.map(async ([key, url]) => {
          const res = await fetch(url);
          if (!res.ok) return;
          const buf = await this.ctx.decodeAudioData(await res.arrayBuffer());
          this.buffers.set(key, buf);
        })
      );
    })();
    return this._loadingPromise;
  }

  async start() {
    await this._ensureLoaded();
    if (!this.ctx) return;
    if (this.ctx.state === 'suspended') {
      try {
        await this.ctx.resume();
      } catch {
        // Autoplay restriction — will resume on next user gesture
      }
    }
    if (this.started) return;
    this.started = true;

    const mBuf = this.buffers.get('music');
    if (mBuf) {
      this.musicSource = this.ctx.createBufferSource();
      this.musicSource.buffer = mBuf;
      this.musicSource.loop = true;
      this.musicSource.connect(this.musicGain);
      this.musicSource.start(0);
    }

    const wBuf = this.buffers.get('wind');
    if (wBuf) {
      this.windSource = this.ctx.createBufferSource();
      this.windSource.buffer = wBuf;
      this.windSource.loop = true;
      this.windSource.connect(this.windGain);
      this.windSource.start(0);
    }
  }

  setMusicEnabled(enabled) {
    this.musicEnabled = Boolean(enabled);
    if (this.musicGain && this.ctx) {
      this.musicGain.gain.setTargetAtTime(this.musicEnabled ? 0.34 : 0.0, this.ctx.currentTime, 0.12);
    }
    this._onMusicChange?.(this.musicEnabled);
  }

  toggleMusic() {
    if (!this.started) this.start();
    this.setMusicEnabled(!this.musicEnabled);
    this.playClick();
  }

  updateAmbience(altitude, insideTower) {
    if (!this.windGain || !this.ctx) return;
    const altT = Math.min(1, Math.max(0, altitude / 90));
    let target = 0.14 + altT * 0.24;
    if (insideTower) target *= 0.38;
    this.windGain.gain.setTargetAtTime(target, this.ctx.currentTime, 0.25);
  }

  _playSfx(name, volume = 0.45, pitchVar = 0.06) {
    if (!this.ctx || this.ctx.state !== 'running') return;
    const buf = this.buffers.get(name);
    if (!buf) return;
    const src = this.ctx.createBufferSource();
    src.buffer = buf;
    src.playbackRate.value = 1 + (Math.random() * 2 - 1) * pitchVar;
    const g = this.ctx.createGain();
    g.gain.value = volume;
    src.connect(g);
    g.connect(this.ctx.destination);
    src.start(0);
  }

  playFootstep(onStone, sprint) {
    this._playSfx(onStone ? 'footstep_stone' : 'footstep_sand', sprint ? 0.30 : 0.20, 0.09);
  }

  playJump() {
    this._playSfx('jump', 0.26, 0.06);
  }

  playLand(speed = 8) {
    const vol = Math.min(0.45, Math.max(0.14, (Math.abs(speed) - 4) / 16));
    this._playSfx('land', vol, 0.07);
  }

  playWaypoint() {
    this._playSfx('waypoint', 0.28, 0.02);
  }

  playClick() {
    this._playSfx('ui_click', 0.24, 0.05);
  }
}
