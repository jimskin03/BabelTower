"""
Synthesize authentic Mesopotamian background music (D Hijaz mode), ambient desert wind/kilns,
and crisp interactive 3D physics/movement SFX for both Godot 4.8 (.ogg/.wav) and Three.js (.mp3/.wav).
"""

import os
import subprocess
import wave
import numpy as np

OUT_GODOT = "godot/assets/audio"
OUT_PUBLIC = "public/audio"
SR_MUSIC = 44100
SR_SFX = 22050


def save_wav(path: str, data: np.ndarray, sr: int) -> None:
    """Save mono or stereo float [-1, 1] array as 16-bit PCM WAV."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = float(np.max(np.abs(data)))
    if peak > 0.96:
        data = data * (0.94 / peak)
    pcm = np.clip(data * 32767.0, -32767, 32767).astype(np.int16)
    ch = 1 if pcm.ndim == 1 else pcm.shape[1]
    with wave.open(path, "wb") as wf:
        wf.setnchannels(ch)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


def encode_file(wav_path: str, out_path: str, codec_args: list) -> None:
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path, *codec_args, out_path],
        check=True,
    )


def lowpass(x: np.ndarray, cutoff: float, sr: int, order: int = 3) -> np.ndarray:
    """Zero-phase FFT lowpass filter (pure NumPy)."""
    n = len(x)
    freqs = np.fft.rfftfreq(n, d=1.0 / sr)
    mask = 1.0 / (1.0 + (freqs / max(cutoff, 1.0)) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x) * mask, n=n).astype(np.float32)


def bandpass(x: np.ndarray, f_lo: float, f_hi: float, sr: int, order: int = 2) -> np.ndarray:
    """Zero-phase FFT bandpass filter (pure NumPy)."""
    n = len(x)
    freqs = np.fft.rfftfreq(n, d=1.0 / sr)
    lp = 1.0 / (1.0 + (freqs / max(f_hi, 1.0)) ** (2 * order))
    hp = 1.0 / (1.0 + (max(f_lo, 1.0) / np.maximum(freqs, 1e-3)) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x) * lp * hp, n=n).astype(np.float32)


def karplus_strong(freq: float, dur: float, sr: int, damp: float = 0.996, brightness: float = 0.5, rng=None) -> np.ndarray:
    """Warm plucked Babylonian lyre/oud string synthesis."""
    if rng is None:
        rng = np.random.default_rng()
    n = int(dur * sr)
    p = max(2, int(round(sr / freq)))
    # Filtered noise burst excitation (softer, woody pluck)
    exc = rng.uniform(-1.0, 1.0, p).astype(np.float32)
    exc = lowpass(exc, min(3200.0 * brightness + 900.0, sr * 0.45), sr, order=2)
    buf = np.zeros(n + p, dtype=np.float32)
    buf[:p] = exc
    for i in range(p, n + p):
        buf[i] = damp * (0.52 * buf[i - p] + 0.48 * buf[i - p + 1])
    out = buf[p : n + p]
    fade = min(int(0.08 * sr), n // 4)
    if fade > 0:
        out[-fade:] *= np.linspace(1.0, 0.0, fade)
    return out


def ney_note(freq: float, dur: float, sr: int, rng=None) -> np.ndarray:
    """Breathy Mesopotamian reed ney flute with gentle vibrato."""
    if rng is None:
        rng = np.random.default_rng()
    n = int(dur * sr)
    t = np.arange(n, dtype=np.float32) / sr
    vib = 1.0 + 0.007 * np.sin(2.0 * np.pi * 4.8 * t) * np.clip((t - 0.15) / 0.4, 0.0, 1.0)
    phase = 2.0 * np.pi * np.cumsum(freq * vib) / sr
    tone = 0.62 * np.sin(phase) + 0.24 * np.sin(2.0 * phase) + 0.08 * np.sin(3.0 * phase)
    breath = bandpass(rng.normal(0.0, 1.0, n).astype(np.float32), freq * 0.9, min(freq * 3.8, 4500.0), sr) * 0.12
    env = np.clip(t / 0.22, 0.0, 1.0) ** 1.4
    rel = np.clip((dur - t) / 0.35, 0.0, 1.0) ** 1.5
    return (tone + breath) * env * rel


def daf_hit(dur: float, sr: int, deep: bool = True, rng=None) -> np.ndarray:
    """Warm ancient frame drum (daf / tar) bass 'dum' or rim 'tak'."""
    if rng is None:
        rng = np.random.default_rng()
    n = int(dur * sr)
    t = np.arange(n, dtype=np.float32) / sr
    if deep:
        f = 96.0 * np.exp(-t * 14.0) + 52.0
        body = np.sin(2.0 * np.pi * np.cumsum(f) / sr) * np.exp(-t * 7.5)
        skin = lowpass(rng.normal(0, 1, n).astype(np.float32), 420.0, sr) * np.exp(-t * 28.0) * 0.25
        return (body * 0.85 + skin)
    else:
        f = 290.0 * np.exp(-t * 26.0) + 165.0
        body = np.sin(2.0 * np.pi * np.cumsum(f) / sr) * np.exp(-t * 22.0) * 0.55
        slap = bandpass(rng.normal(0, 1, n).astype(np.float32), 750.0, 3200.0, sr) * np.exp(-t * 42.0) * 0.45
        return body + slap


def apply_reverb_stereo(mono: np.ndarray, sr: int, wet: float = 0.28) -> np.ndarray:
    """Lush stereo multi-tap echo/reverb tail (pure NumPy)."""
    taps_l = [(0.037, 0.42), (0.067, 0.32), (0.113, 0.25), (0.179, 0.19), (0.263, 0.14), (0.371, 0.10), (0.517, 0.07)]
    taps_r = [(0.043, 0.42), (0.079, 0.32), (0.127, 0.25), (0.197, 0.19), (0.283, 0.14), (0.401, 0.10), (0.563, 0.07)]
    rev_l = np.zeros_like(mono)
    rev_r = np.zeros_like(mono)
    n = len(mono)
    for dt, g in taps_l:
        d = int(dt * sr)
        if d < n:
            rev_l[d:] += mono[: n - d] * g
    for dt, g in taps_r:
        d = int(dt * sr)
        if d < n:
            rev_r[d:] += mono[: n - d] * g
    rev_l = lowpass(rev_l, 2900.0, sr, order=2)
    rev_r = lowpass(rev_r, 2900.0, sr, order=2)
    l = mono * (1.0 - wet * 0.4) + rev_l * wet
    r = mono * (1.0 - wet * 0.4) + rev_r * wet
    return np.stack([l, r], axis=1)


def generate_music() -> np.ndarray:
    """38-second seamless Mesopotamian score in D Hijaz (D, Eb, F#, G, A, Bb, C)."""
    rng = np.random.default_rng(2100)
    sr = SR_MUSIC
    dur = 38.0
    tail = 2.0
    n_tot = int((dur + tail) * sr)
    n_loop = int(dur * sr)
    t = np.arange(n_tot, dtype=np.float32) / sr

    # D Hijaz frequencies (octave 3, 4, 5)
    notes = {
        "D2": 73.42, "A2": 110.00,
        "D3": 146.83, "Eb3": 155.56, "Fs3": 185.00, "G3": 196.00, "A3": 220.00, "Bb3": 233.08, "C4": 261.63,
        "D4": 293.66, "Eb4": 311.13, "Fs4": 369.99, "G4": 392.00, "A4": 440.00, "Bb4": 466.16, "C5": 523.25, "D5": 587.33,
    }

    # 1. Warm D + A + D3 drone pad (subtle swelling harmonic bed)
    swell = 0.72 + 0.28 * np.sin(2.0 * np.pi * t / dur)
    drone = (
        0.30 * np.sin(2.0 * np.pi * notes["D2"] * t)
        + 0.18 * np.sin(2.0 * np.pi * notes["A2"] * t + 0.7)
        + 0.14 * np.sin(2.0 * np.pi * notes["D3"] * t + 1.4)
        + 0.08 * np.sin(2.0 * np.pi * (notes["A2"] * 1.003) * t)
    ) * swell * 0.42
    drone = lowpass(drone, 520.0, sr, order=2)

    mix = drone.copy()

    # 2. Plucked lyre/oud arpeggios & motif (72 BPM -> beat = 0.8333s)
    beat = 60.0 / 72.0
    arp_pattern = ["D3", "A3", "D4", "Fs4", "A3", "G3", "Eb3", "D3",
                   "D3", "A3", "Bb3", "A3", "G3", "Fs3", "Eb3", "D3"]
    step = 0
    cur_t = 0.25
    while cur_t < dur - 0.6:
        nname = arp_pattern[step % len(arp_pattern)]
        freq = notes[nname]
        pluck = karplus_strong(freq, 2.2, sr, damp=0.9965, brightness=0.45, rng=rng) * (0.20 if step % 4 == 0 else 0.13)
        idx = int(cur_t * sr)
        end = min(n_tot, idx + len(pluck))
        mix[idx:end] += pluck[: end - idx]
        cur_t += beat * (1.0 if step % 2 == 0 else 1.0)
        step += 1

    # Higher lyrical lyre melody
    melody = [
        (3.2, "A4", 2.8), (6.0, "Bb4", 1.8), (7.6, "A4", 2.0), (9.8, "Fs4", 2.4),
        (12.6, "G4", 1.6), (14.2, "Fs4", 1.8), (16.0, "Eb4", 2.0), (18.2, "D4", 3.2),
        (22.0, "D5", 2.6), (24.8, "C5", 1.6), (26.4, "Bb4", 1.8), (28.2, "A4", 2.2),
        (30.6, "G4", 1.8), (32.4, "Fs4", 2.0), (34.4, "Eb4", 1.8), (36.0, "D4", 2.5),
    ]
    for st, nn, ld in melody:
        p = karplus_strong(notes[nn], ld, sr, damp=0.997, brightness=0.65, rng=rng) * 0.18
        idx = int(st * sr)
        end = min(n_tot, idx + len(p))
        mix[idx:end] += p[: end - idx]

    # 3. Breathy reed ney flute phrases
    ney_phrases = [
        (1.0, "D4", 3.8), (5.0, "Fs4", 2.8), (8.2, "A4", 3.6), (12.0, "G4", 2.5), (15.0, "Eb4", 3.2),
        (20.0, "A4", 3.4), (23.8, "Bb4", 2.6), (26.8, "A4", 3.0), (30.2, "Fs4", 2.8), (33.4, "D4", 3.8),
    ]
    for st, nn, ld in ney_phrases:
        nf = ney_note(notes[nn], ld, sr, rng=rng) * 0.14
        idx = int(st * sr)
        end = min(n_tot, idx + len(nf))
        mix[idx:end] += nf[: end - idx]

    # 4. Warm daf frame drum pulse (sparse ceremonial rhythm)
    bar = beat * 4.0
    drum_t = 0.0
    while drum_t < dur - 0.5:
        for off, deep, amp in ((0.0, True, 0.24), (beat * 1.5, False, 0.12), (beat * 2.5, True, 0.18), (beat * 3.25, False, 0.11)):
            tt = drum_t + off
            if tt < dur - 0.2:
                hit = daf_hit(0.45, sr, deep=deep, rng=rng) * amp
                idx = int(tt * sr)
                end = min(n_tot, idx + len(hit))
                mix[idx:end] += hit[: end - idx]
        drum_t += bar

    stereo = apply_reverb_stereo(mix, sr, wet=0.34)

    # Seamless crossfade tail back onto head
    xf = int(tail * sr)
    loop = stereo[:n_loop].copy()
    fade_in = np.linspace(0.0, 1.0, xf)[:, None]
    fade_out = 1.0 - fade_in
    loop[:xf] = loop[:xf] * fade_in + stereo[n_loop : n_loop + xf] * fade_out

    # Normalize gently to ~ -14 LUFS feeling (peak ~ 0.72)
    peak = float(np.max(np.abs(loop)))
    if peak > 0:
        loop = loop * (0.72 / peak)
    return loop


def generate_ambient_wind() -> np.ndarray:
    """12-second seamless stereo desert canyon wind & faint distant kiln crackle."""
    rng = np.random.default_rng(77)
    sr = SR_MUSIC
    dur = 12.0
    tail = 1.5
    n_tot = int((dur + tail) * sr)
    n_loop = int(dur * sr)

    noise_l = rng.normal(0.0, 1.0, n_tot).astype(np.float32)
    noise_r = rng.normal(0.0, 1.0, n_tot).astype(np.float32)
    t = np.arange(n_tot, dtype=np.float32) / sr

    # Two sweeping warm wind bands
    gust_l = 0.58 + 0.42 * np.sin(2.0 * np.pi * t / dur + 0.2) * np.cos(2.0 * np.pi * t / (dur * 0.5))
    gust_r = 0.58 + 0.42 * np.sin(2.0 * np.pi * t / dur + 0.9) * np.cos(2.0 * np.pi * t / (dur * 0.5) + 0.4)
    wl = bandpass(noise_l, 90.0, 540.0, sr, order=2) * gust_l * 0.35 + lowpass(noise_l, 150.0, sr) * 0.25
    wr = bandpass(noise_r, 105.0, 580.0, sr, order=2) * gust_r * 0.35 + lowpass(noise_r, 150.0, sr) * 0.25

    # Faint distant kiln ember pops
    for _ in range(28):
        idx = int(rng.integers(0, n_tot - 400))
        pop_len = int(rng.integers(120, 320))
        pop = rng.normal(0, 1, pop_len).astype(np.float32) * np.exp(-np.arange(pop_len) / 45.0) * 0.09
        pop = bandpass(pop, 900.0, 4200.0, sr, order=2)
        pan = rng.random()
        wl[idx : idx + pop_len] += pop * (1.0 - pan)
        wr[idx : idx + pop_len] += pop * pan

    stereo = np.stack([wl, wr], axis=1)
    xf = int(tail * sr)
    loop = stereo[:n_loop].copy()
    fi = np.linspace(0.0, 1.0, xf)[:, None]
    loop[:xf] = loop[:xf] * fi + stereo[n_loop : n_loop + xf] * (1.0 - fi)
    peak = float(np.max(np.abs(loop)))
    if peak > 0:
        loop = loop * (0.55 / peak)
    return loop


def generate_sfx() -> dict:
    rng = np.random.default_rng(1234)
    sr = SR_SFX
    sfx = {}

    # 1. Stone footstep
    n = int(0.14 * sr); t = np.arange(n) / sr
    click = bandpass(rng.normal(0, 1, n).astype(np.float32), 600.0, 3600.0, sr) * np.exp(-t * 62.0) * 0.72
    thump = np.sin(2.0 * np.pi * (115.0 * np.exp(-t * 28.0) + 55.0) * t) * np.exp(-t * 36.0) * 0.65
    sfx["sfx_footstep_stone"] = (click + thump) * 0.72

    # 2. Sand footstep
    n = int(0.20 * sr); t = np.arange(n) / sr
    scuff = bandpass(rng.normal(0, 1, n).astype(np.float32), 380.0, 2200.0, sr) * np.sin(np.clip(t / 0.16, 0, 1) * np.pi) * 0.55
    low = lowpass(rng.normal(0, 1, n).astype(np.float32), 240.0, sr) * np.exp(-t * 22.0) * 0.50
    sfx["sfx_footstep_sand"] = (scuff + low) * 0.70

    # 3. Jump whoosh
    n = int(0.22 * sr); t = np.arange(n) / sr
    whoosh = bandpass(rng.normal(0, 1, n).astype(np.float32), 220.0, 1400.0, sr) * np.sin(t / 0.22 * np.pi) * 0.45
    lift = np.sin(2.0 * np.pi * np.cumsum(140.0 + 260.0 * (t / 0.22)) / sr) * np.exp(-t * 14.0) * 0.35
    sfx["sfx_jump"] = (whoosh + lift) * 0.68

    # 4. Land thud
    n = int(0.26 * sr); t = np.arange(n) / sr
    body = np.sin(2.0 * np.pi * np.cumsum(98.0 * np.exp(-t * 18.0) + 38.0) / sr) * np.exp(-t * 16.0) * 0.85
    gravel = bandpass(rng.normal(0, 1, n).astype(np.float32), 320.0, 1900.0, sr) * np.exp(-t * 26.0) * 0.45
    sfx["sfx_land"] = (body + gravel) * 0.80

    # 5. Stone throw whoosh
    n = int(0.24 * sr); t = np.arange(n) / sr
    env = np.sin(t / 0.24 * np.pi) ** 1.3
    air = bandpass(rng.normal(0, 1, n).astype(np.float32), 280.0, 1800.0, sr) * env * 0.72
    sfx["sfx_stone_throw"] = air * 0.75

    # 6. Stone impact clack/thud
    n = int(0.32 * sr); t = np.arange(n) / sr
    clack = bandpass(rng.normal(0, 1, n).astype(np.float32), 550.0, 3400.0, sr) * np.exp(-t * 34.0) * 0.65
    res = (
        np.sin(2.0 * np.pi * 195.0 * t) * np.exp(-t * 26.0) * 0.42
        + np.sin(2.0 * np.pi * 108.0 * np.exp(-t * 12.0) * t) * np.exp(-t * 18.0) * 0.72
    )
    sfx["sfx_stone_impact"] = (clack + res) * 0.80

    # 7. Waypoint bronze harp chime (D4 - Fs4 - A4 - D5)
    n = int(1.35 * sr)
    chime = np.zeros(n, dtype=np.float32)
    for off, f in ((0.0, 293.66), (0.075, 369.99), (0.15, 440.00), (0.23, 587.33)):
        st = int(off * sr)
        tt = np.arange(n - st) / sr
        tone = (np.sin(2.0 * np.pi * f * tt) + 0.35 * np.sin(2.0 * np.pi * f * 2.0 * tt)) * np.exp(-tt * 3.1)
        chime[st:] += tone * 0.28
    sfx["sfx_waypoint"] = chime * 0.78

    # 8. UI click
    n = int(0.06 * sr); t = np.arange(n) / sr
    sfx["sfx_ui_click"] = (
        np.sin(2.0 * np.pi * 640.0 * t) * np.exp(-t * 95.0) * 0.45
        + bandpass(rng.normal(0, 1, n).astype(np.float32), 1100.0, 3600.0, sr) * np.exp(-t * 120.0) * 0.25
    ) * 0.65

    return sfx


def main():
    os.makedirs(OUT_GODOT, exist_ok=True)
    os.makedirs(OUT_PUBLIC, exist_ok=True)

    print("Synthesizing Mesopotamian score (D Hijaz)...")
    music = generate_music()
    tmp_m = "/tmp/babel_music.wav"
    save_wav(tmp_m, music, SR_MUSIC)
    encode_file(tmp_m, os.path.join(OUT_GODOT, "babel_music.ogg"), ["-c:a", "libvorbis", "-q:a", "4"])
    encode_file(tmp_m, os.path.join(OUT_PUBLIC, "babel_music.mp3"), ["-c:a", "libmp3lame", "-b:a", "128k"])
    os.remove(tmp_m)

    print("Synthesizing desert wind & kiln ambience...")
    wind = generate_ambient_wind()
    tmp_w = "/tmp/ambient_wind.wav"
    save_wav(tmp_w, wind, SR_MUSIC)
    encode_file(tmp_w, os.path.join(OUT_GODOT, "ambient_wind.ogg"), ["-c:a", "libvorbis", "-q:a", "3"])
    encode_file(tmp_w, os.path.join(OUT_PUBLIC, "ambient_wind.mp3"), ["-c:a", "libmp3lame", "-b:a", "96k"])
    os.remove(tmp_w)

    print("Synthesizing interactive SFX...")
    for name, arr in generate_sfx().items():
        peak = float(np.max(np.abs(arr)))
        if peak > 0.96:
            arr = arr * (0.94 / peak)
        save_wav(os.path.join(OUT_GODOT, f"{name}.wav"), arr, SR_SFX)
        save_wav(os.path.join(OUT_PUBLIC, f"{name}.wav"), arr, SR_SFX)

    print("Done! Generated files:")
    for d in (OUT_GODOT, OUT_PUBLIC):
        for fn in sorted(os.listdir(d)):
            sz = os.path.getsize(os.path.join(d, fn)) / 1024.0
            print(f"  {d}/{fn:26s} {sz:6.1f} KB")


if __name__ == "__main__":
    main()
