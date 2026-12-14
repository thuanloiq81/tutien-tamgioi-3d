"""
Realistic Physical-Acoustic & Real-Sample Layered Combat Audio Engine (v2)
==========================================================================
Runs inside Blender 5.2 (`blender --background --python tools/upgrade_combat_sfx_ogg.py`):
  1. Loads genuine real-world acoustic recordings already present in Assets/sfx/
     (sword.ogg, thunder.ogg, fire.ogg, craft.ogg, slam.ogg, sfx_tiger_roar.ogg,
      sfx_wolf_growl.ogg, sfx_dragon_roar.ogg) as organic source textures.
  2. Builds 33 player combat SFX (6 impact hits + 27 6-class skills) + 4 upgraded
     weak monster combat SFX (sfx_beast_claw, sfx_beast_bite, sfx_reptile_roar,
     sfx_wolf_hit) + trims overlong legacy slam/rune/heal (22s/8s/10s -> ~1.2s).
  3. Acoustic targets calibrated against real-world foley references:
       - Swords / slashes:   centroid 1600-2500 Hz (broadband air-cut + real steel edge)
       - Thunder / lightning: centroid 900-1700 Hz (real thunderclap + atmospheric roll)
       - Fire / flames:       centroid 1200-2100 Hz (real roaring flame + dry crackle)
       - Ice / frost:         centroid 2200-3400 Hz (brittle glass/ice fractures + freeze groan)
       - Heavy blunt / earth: centroid 650-1400 Hz (impact crack + seismic thud + gravel)
       - Bronze bell / jade:  warm inharmonic physical resonators (zero digital synth chimes)
       - Beast claws / bites / reptile roar: visceral organic transient + vocal-tract formant growl
  4. Encodes cleanly to compact 44.1 kHz mono OGG Vorbis (96 kbps) via Blender `aud`.
"""
import os
import math
import wave
import shutil
import numpy as np
import aud

# Locate system scipy if Blender's bundled Python doesn't have it, or use pure numpy FFT filters!
SR = 44100
SFX_DIR = r"d:\Games\game-3d\Assets\sfx"
TMP_DIR = r"d:\Games\game-3d\tools\_tmp_sfx_v2"


def _rng(seed_name: str):
    return np.random.default_rng(abs(hash("v2_" + seed_name)) % (2**32 - 1))


def _load_ogg(name: str) -> np.ndarray:
    p = os.path.join(SFX_DIR, f"{name}.ogg")
    if not os.path.exists(p):
        return np.zeros(SR, dtype=np.float64)
    d = aud.Sound(p).data().astype(np.float64)
    if d.ndim > 1:
        d = d.mean(axis=1)
    # Normalize source peak cleanly to 1.0
    pk = np.max(np.abs(d)) + 1e-9
    return d / pk


def _pitch_shift_resample(x: np.ndarray, speed: float, target_len: int = 0) -> np.ndarray:
    """Smooth linear-interpolated pitch/speed shift of real foley sample."""
    n_out = int(len(x) / max(0.25, speed))
    if target_len > 0:
        n_out = min(n_out, target_len)
    if n_out <= 4 or len(x) <= 4:
        return np.zeros(max(4, target_len or 4), dtype=np.float64)
    idx = np.linspace(0.0, min(len(x) - 1.001, (n_out - 1) * speed), n_out)
    i0 = idx.astype(np.int64)
    frac = idx - i0
    out = x[i0] * (1.0 - frac) + x[i0 + 1] * frac
    if target_len > len(out):
        pad = np.zeros(target_len, dtype=np.float64)
        pad[:len(out)] = out
        return pad
    return out


def _slice_sample(x: np.ndarray, start_s: float, dur_s: float, speed: float = 1.0, fade_in_s: float = 0.004, fade_out_s: float = 0.04, exact_n: int = 0) -> np.ndarray:
    i0 = max(0, min(len(x) - 16, int(start_s * SR)))
    seg = x[i0:]
    n_out = exact_n if exact_n > 0 else max(16, int(dur_s * SR))
    out = _pitch_shift_resample(seg, speed, n_out)
    fi = min(n_out // 4, max(1, int(fade_in_s * SR)))
    fo = min(n_out // 2, max(1, int(fade_out_s * SR)))
    out[:fi] *= np.linspace(0.0, 1.0, fi)
    out[-fo:] *= np.linspace(1.0, 0.0, fo)
    return out


def _fft_filter(x: np.ndarray, lo: float = 0.0, hi: float = 22050.0, slope: float = 3.0) -> np.ndarray:
    """Zero-phase smooth Butterworth-like frequency-domain filter (works in any NumPy env)."""
    n = len(x)
    X = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    H = np.ones_like(freqs)
    if lo > 5.0:
        H *= 1.0 / np.sqrt(1.0 + (lo / np.maximum(freqs, 1.0)) ** (2.0 * slope))
        H[0] = 0.0
    if hi < SR * 0.49:
        H *= 1.0 / np.sqrt(1.0 + (freqs / max(20.0, hi)) ** (2.0 * slope))
    return np.fft.irfft(X * H, n=n)


def _bp(x, lo, hi, slope=2.5):
    return _fft_filter(x, lo=lo, hi=hi, slope=slope)


def _lp(x, hi, slope=2.5):
    return _fft_filter(x, lo=0.0, hi=hi, slope=slope)


def _hp(x, lo, slope=2.5):
    return _fft_filter(x, lo=lo, hi=22050.0, slope=slope)


def _pink_noise(n: int, rng) -> np.ndarray:
    w = rng.standard_normal(n)
    W = np.fft.rfft(w)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    W /= np.sqrt(np.maximum(f, 25.0))
    W[0] = 0.0
    out = np.fft.irfft(W, n=n)
    return out / (np.max(np.abs(out)) + 1e-9)


def _brown_noise(n: int, rng) -> np.ndarray:
    w = rng.standard_normal(n)
    W = np.fft.rfft(w)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    W /= np.maximum(f, 22.0)
    W[0] = 0.0
    out = np.fft.irfft(W, n=n)
    return out / (np.max(np.abs(out)) + 1e-9)


def _env_ad(n: int, attack_s: float, decay_pow: float = 1.6) -> np.ndarray:
    t = np.linspace(0.0, 1.0, n, dtype=np.float64)
    a_n = max(1, int(attack_s * SR))
    env = np.power(np.maximum(0.0, 1.0 - t), decay_pow)
    if a_n < n:
        env[:a_n] *= np.linspace(0.0, 1.0, a_n)
    return env


def _swept_air(n: int, f_start: float, f_end: float, rng, width: float = 0.65) -> np.ndarray:
    """Realistic broadband turbulent air-vortex swoosh (pink noise + smooth Doppler sweep)."""
    base = _pink_noise(n, rng)
    t = np.linspace(0.0, 1.0, n)
    f_cur = f_start * ((f_end / max(40.0, f_start)) ** (t ** 0.72))
    out = np.zeros(n, dtype=np.float64)
    centers = np.geomspace(min(f_start, f_end), max(f_start, f_end), 6)
    for fc in centers:
        bw = max(90.0, fc * width)
        bn = _bp(base, max(35.0, fc - bw * 0.5), min(14000.0, fc + bw * 0.5), slope=2.0)
        w = np.exp(-((np.log2(np.maximum(40.0, f_cur) / fc)) ** 2) / 0.42)
        out += bn * w
    return out / (np.max(np.abs(out)) + 1e-9)


def _impact_thud(n: int, f0: float = 115.0, f1: float = 36.0, decay: float = 0.14, start_s: float = 0.0) -> np.ndarray:
    """Physical damped low-frequency body/ground impact (no buzzing distortion)."""
    t = np.arange(n, dtype=np.float64) / SR - start_s
    m = t >= 0.0
    out = np.zeros(n, dtype=np.float64)
    tm = t[m]
    freq = f1 + (f0 - f1) * np.exp(-tm / max(0.018, decay * 0.30))
    ph = 2.0 * math.pi * np.cumsum(freq) / SR
    env = np.exp(-tm / decay) * np.minimum(1.0, tm / 0.003)
    out[m] = np.sin(ph) * env
    return out


def _physical_bell(n: int, base_f: float, decay: float, start_s: float = 0.0, bronze: bool = True) -> np.ndarray:
    """Authentic antique bronze temple bell or carved jade chime (true inharmonic partials + slight FM beat)."""
    t = np.arange(n, dtype=np.float64) / SR - start_s
    m = t >= 0.0
    out = np.zeros(n, dtype=np.float64)
    tm = t[m]
    att = np.minimum(1.0, tm / 0.004)
    if bronze:
        # True Chinese/East Asian temple bronze bell partial ratios + slight beating
        ratios = [1.0, 2.004, 2.756, 3.842, 5.18]
        amps = [0.48, 0.30, 0.18, 0.10, 0.05]
        d_mul = [1.0, 0.72, 0.50, 0.34, 0.22]
    else:
        # Carved ancient jade chime (warm, woody, soft upper decay)
        ratios = [1.0, 2.42, 4.12]
        amps = [0.55, 0.24, 0.09]
        d_mul = [1.0, 0.55, 0.28]
    for r, a, dm in zip(ratios, amps, d_mul):
        f = base_f * r
        beat = 1.0 + 0.14 * np.sin(2.0 * math.pi * (1.8 + r * 0.7) * tm)
        out[m] += a * beat * np.sin(2.0 * math.pi * f * tm) * np.exp(-tm / (decay * dm)) * att
    return out


def _brittle_fractures(n: int, count: int, t_lo: float, t_hi: float, lo_f: float, hi_f: float, rng) -> np.ndarray:
    """Discrete physical crack/snap impulses (real breaking ice / shattering rock / dry ember snaps)."""
    out = np.zeros(n, dtype=np.float64)
    for _ in range(count):
        pos = int(rng.uniform(t_lo, t_hi) * SR)
        seg_n = int(rng.uniform(0.008, 0.032) * SR)
        if pos + seg_n >= n:
            continue
        burst = rng.standard_normal(seg_n) * np.exp(-np.linspace(0.0, 6.5, seg_n))
        f1 = rng.uniform(lo_f, (lo_f + hi_f) * 0.55)
        f2 = rng.uniform(f1 + 400.0, hi_f)
        burst = _bp(burst, f1, f2, slope=2.0)
        amp = rng.uniform(0.35, 1.0)
        out[pos:pos + seg_n] += burst * amp / (np.max(np.abs(burst)) + 1e-9)
    return out


def _add_at(dst: np.ndarray, src: np.ndarray, start_s: float, gain: float = 1.0) -> None:
    i0 = max(0, int(start_s * SR))
    if i0 >= len(dst):
        return
    rem = min(len(src), len(dst) - i0)
    if rem > 0:
        dst[i0:i0 + rem] += src[:rem] * gain


def _natural_room(x: np.ndarray, wet: float = 0.16, scale: float = 1.0) -> np.ndarray:
    """Warm outdoor courtyard early reflections + gentle high-frequency air absorption."""
    taps = [int(ms * scale * SR / 1000.0) for ms in (19, 34, 53, 78, 107)]
    gains = [0.36, 0.28, 0.21, 0.14, 0.09]
    acc = np.zeros_like(x)
    for d, g in zip(taps, gains):
        if d < len(x):
            acc[d:] += x[:-d] * g
    acc = _lp(acc, 3200.0, slope=2.0)
    return x * (1.0 - wet * 0.25) + acc * wet


def _master(x: np.ndarray, target_peak: float = 0.88, fade_out_s: float = 0.045, warm_lp: float = 9500.0) -> np.ndarray:
    x = _hp(x, 34.0, slope=2.0)
    x = _lp(x, warm_lp, slope=2.0)
    pk = np.max(np.abs(x)) + 1e-9
    x = x / pk * 1.12
    x = np.tanh(x * 1.05) / math.tanh(1.05)
    x = x / (np.max(np.abs(x)) + 1e-9) * target_peak
    fn = min(len(x) // 4, max(8, int(fade_out_s * SR)))
    x[-fn:] *= np.linspace(1.0, 0.0, fn)
    return np.clip(x, -1.0, 1.0)


def _save_wav(path: str, x: np.ndarray) -> None:
    pcm = (np.clip(x, -1.0, 1.0) * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def build_all_sounds(beds: dict) -> dict:
    out = {}
    SW = beds["sword"]
    TH = beds["thunder"]
    FI = beds["fire"]
    CR = beds["craft"]
    SL = beds["slam"]
    RU = beds["rune"]
    HE = beds["heal"]
    WF = beds["wolf"]
    TG = beds["tiger"]
    DR = beds["dragon"]

    # =========================================================================
    # 0. TRIM OVERLONG LEGACY SOUNDS (slam 22s -> 1.15s, rune 8.3s -> 1.30s, heal 10s -> 1.30s)
    # =========================================================================
    out["slam"] = _master(_slice_sample(SL, 0.0, 1.15, 1.0, 0.002, 0.22), 0.90, 0.08, 7200.0)
    out["rune"] = _master(_slice_sample(RU, 0.0, 1.30, 1.0, 0.015, 0.30), 0.86, 0.10, 7500.0)
    out["heal"] = _master(_slice_sample(HE, 0.0, 1.30, 1.0, 0.020, 0.30), 0.84, 0.10, 7500.0)

    # =========================================================================
    # A. 6 REALISTIC 2-STAGE COMBAT HIT / CRIT IMPACTS
    # =========================================================================
    # 1. sfx_hit_sword: real blade cut + organic body thump + brief steel edge (NO synth tone!)
    rng = _rng("sfx_hit_sword")
    n = int(0.26 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(SW, 0.06, 0.22, 1.35, 0.002, 0.06), 0.0, 0.95)
    s += _impact_thud(n, 145.0, 52.0, 0.055) * 0.72
    s += _bp(_pink_noise(n, rng), 1800.0, 5400.0) * _env_ad(n, 0.001, 3.2) * 0.45
    _add_at(s, _bp(_slice_sample(CR, 0.0, 0.14, 1.25, 0.001, 0.05), 2400.0, 6800.0), 0.0, 0.32)
    out["sfx_hit_sword"] = _master(_natural_room(s, 0.12, 0.65), 0.88, 0.03, 7800.0)

    # 2. sfx_hit_blunt: heavy dry wood/bone impact + deep punch + subtle grit
    rng = _rng("sfx_hit_blunt")
    n = int(0.30 * SR)
    s = _impact_thud(n, 130.0, 38.0, 0.10) * 1.15
    _add_at(s, _lp(_slice_sample(SL, 0.0, 0.26, 1.15, 0.002, 0.08), 1600.0), 0.0, 0.85)
    s += _brittle_fractures(n, 5, 0.0, 0.045, 500.0, 2400.0, rng) * 0.45
    out["sfx_hit_blunt"] = _master(_natural_room(s, 0.14, 0.75), 0.90, 0.04, 5200.0)

    # 3. sfx_hit_lightning: real thunder crack transient + crisp electric arc snap
    rng = _rng("sfx_hit_lightning")
    n = int(0.32 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(TH, 0.02, 0.30, 1.35, 0.001, 0.09), 0.0, 1.05)
    s += _brittle_fractures(n, 9, 0.0, 0.10, 1800.0, 6500.0, rng) * 0.55
    s += _impact_thud(n, 155.0, 48.0, 0.08) * 0.60
    out["sfx_hit_lightning"] = _master(_natural_room(s, 0.16, 0.75), 0.88, 0.04, 7600.0)

    # 4. sfx_hit_fire: real fire flare burst + soft ignition air-whump
    rng = _rng("sfx_hit_fire")
    n = int(0.34 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(FI, 0.08, 0.32, 1.25, 0.004, 0.10), 0.0, 1.00)
    s += _impact_thud(n, 125.0, 46.0, 0.09) * 0.78
    s += _brittle_fractures(n, 7, 0.01, 0.16, 1400.0, 4800.0, rng) * 0.38
    out["sfx_hit_fire"] = _master(_natural_room(s, 0.15, 0.75), 0.88, 0.04, 6400.0)

    # 5. sfx_hit_rune: warm jade impact + gentle wind snap
    rng = _rng("sfx_hit_rune")
    n = int(0.34 * SR)
    s = _physical_bell(n, 587.3, 0.18, 0.0, bronze=False) * 0.75
    s += _impact_thud(n, 145.0, 56.0, 0.07) * 0.65
    s += _swept_air(n, 1800.0, 520.0, rng, 0.6) * _env_ad(n, 0.004, 2.4) * 0.42
    out["sfx_hit_rune"] = _master(_natural_room(s, 0.22, 0.85), 0.85, 0.04, 6500.0)

    # 6. sfx_hit_crit: visceral heavy steel-strike + deep sub-drop + real thunder snap + crisp anvil ring
    rng = _rng("sfx_hit_crit")
    n = int(0.46 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(SW, 0.03, 0.32, 1.05, 0.001, 0.08), 0.0, 0.80)
    _add_at(s, _slice_sample(TH, 0.01, 0.36, 1.20, 0.001, 0.12), 0.0, 0.70)
    _add_at(s, _bp(_slice_sample(CR, 0.0, 0.36, 0.92, 0.001, 0.12), 1200.0, 5800.0), 0.008, 0.55)
    s += _impact_thud(n, 165.0, 36.0, 0.16) * 1.10
    out["sfx_hit_crit"] = _master(_natural_room(s, 0.22, 1.0), 0.93, 0.05, 8200.0)

    # =========================================================================
    # B. KIẾM TU (5 skills — rooted in real sword.ogg steel & air acoustics!)
    # =========================================================================
    # sfx_sword_slash: crisp authentic blade draw & slash
    rng = _rng("sfx_sword_slash")
    n = int(0.38 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(SW, 0.0, 0.36, 1.04, 0.002, 0.06), 0.0, 1.15)
    _add_at(s, _bp(_slice_sample(CR, 0.0, 0.16, 1.45, 0.002, 0.06), 2200.0, 6200.0), 0.02, 0.22)
    s += _impact_thud(n, 155.0, 62.0, 0.055) * 0.35
    out["sfx_sword_slash"] = _master(_natural_room(s, 0.14, 0.75), 0.89, 0.035, 8000.0)

    # sfx_phi_kiem: soaring flying sword (real sword slice + fast Doppler wind whistle)
    rng = _rng("sfx_phi_kiem")
    n = int(0.50 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(SW, 0.0, 0.38, 1.18, 0.002, 0.08), 0.0, 1.05)
    s += _swept_air(n, 1100.0, 3800.0, rng, 0.55) * _env_ad(n, 0.025, 1.5) * 0.65
    _add_at(s, _bp(_slice_sample(CR, 0.0, 0.34, 1.32, 0.004, 0.12), 1800.0, 5600.0), 0.02, 0.36)
    out["sfx_phi_kiem"] = _master(_natural_room(s, 0.20, 0.90), 0.90, 0.05, 8200.0)

    # sfx_da_trong_kiem: 4 staggered real sword slashes fanning outward
    rng = _rng("sfx_da_trong_kiem")
    n = int(0.64 * SR)
    s = np.zeros(n)
    for k, (st, spd) in enumerate([(0.0, 1.24), (0.085, 1.12), (0.175, 1.00), (0.27, 0.90)]):
        _add_at(s, _slice_sample(SW, 0.01, 0.32, spd, 0.002, 0.07), st, 0.82)
        _add_at(s, _bp(_slice_sample(CR, 0.0, 0.14, 1.35 - k * 0.08, 0.002, 0.06), 2000.0, 5800.0), st + 0.01, 0.18)
    s += _impact_thud(n, 140.0, 52.0, 0.10, 0.0) * 0.45
    out["sfx_da_trong_kiem"] = _master(_natural_room(s, 0.20, 0.90), 0.91, 0.05, 8000.0)

    # sfx_kiem_tran: converging sword formation (resonant bronze hum + 5 descending sword cuts)
    rng = _rng("sfx_kiem_tran")
    n = int(0.98 * SR)
    s = _physical_bell(n, 330.0, 0.55, 0.0, bronze=False) * 0.45
    s += _swept_air(n, 900.0, 3200.0, rng, 0.6) * _env_ad(n, 0.06, 1.4) * 0.48
    for k in range(5):
        st = 0.08 + k * 0.115
        _add_at(s, _slice_sample(SW, 0.02, 0.28, 1.22 - k * 0.06, 0.002, 0.07), st, 0.72)
        _add_at(s, _bp(_slice_sample(CR, 0.0, 0.20, 1.18 + k * 0.07, 0.002, 0.08), 1800.0, 5600.0), st + 0.02, 0.22)
    s += _impact_thud(n, 125.0, 42.0, 0.25, 0.05) * 0.75
    out["sfx_kiem_tran"] = _master(_natural_room(s, 0.26, 1.15), 0.91, 0.06, 8000.0)

    # sfx_khai_thien_mon: giant greatsword cleave (heavy pitched-down sword draw -> titanic ground-splitting thunder crash)
    rng = _rng("sfx_khai_thien_mon")
    n = int(1.38 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(SW, 0.0, 0.42, 0.68, 0.008, 0.08), 0.0, 0.85)
    _add_at(s, _swept_air(int(0.32 * SR), 360.0, 2600.0, rng, 0.65) * np.linspace(0.2, 1.0, int(0.32 * SR)), 0.0, 0.55)
    # Impact at 0.26s: real thunder + real slam + deep heavy blade ring
    _add_at(s, _slice_sample(TH, 0.02, 1.05, 0.85, 0.003, 0.28), 0.26, 0.95)
    _add_at(s, _lp(_slice_sample(SL, 0.0, 0.85, 0.82, 0.002, 0.22), 1800.0), 0.26, 0.85)
    _add_at(s, _bp(_slice_sample(CR, 0.0, 0.75, 0.62, 0.002, 0.25), 700.0, 4200.0), 0.27, 0.50)
    s += _impact_thud(n, 145.0, 32.0, 0.40, 0.26) * 1.15
    out["sfx_khai_thien_mon"] = _master(_natural_room(s, 0.28, 1.30), 0.94, 0.08, 7600.0)

    # =========================================================================
    # C. PHÁP TU (5 skills — real thunder.ogg, real fire.ogg, real brittle ice!)
    # =========================================================================
    # sfx_palm_cast: crisp martial-arts qi palm wind push (no synth beep!)
    rng = _rng("sfx_palm_cast")
    n = int(0.38 * SR)
    s = _swept_air(n, 1650.0, 320.0, rng, 0.68) * _env_ad(n, 0.010, 1.75) * 1.05
    s += _impact_thud(n, 140.0, 54.0, 0.085) * 0.72
    _add_at(s, _lp(_slice_sample(FI, 0.12, 0.26, 1.35, 0.006, 0.08), 1800.0), 0.02, 0.35)
    out["sfx_palm_cast"] = _master(_natural_room(s, 0.18, 0.85), 0.88, 0.04, 5800.0)

    # sfx_bang_suong: REAL brittle ice fracture + freezing glacial crack + frosty wind (ZERO xylophone!)
    rng = _rng("sfx_bang_suong")
    n = int(0.82 * SR)
    s = _swept_air(n, 3200.0, 750.0, rng, 0.52) * _env_ad(n, 0.025, 1.5) * 0.72
    # Cluster of crisp brittle glass/ice cracks (2.0-7.2 kHz short physical impulses)
    s += _brittle_fractures(n, 28, 0.01, 0.42, 1800.0, 7200.0, rng) * 1.05
    # Deep glacial freeze-expansion groan (110-420 Hz filtered brown noise)
    groan = _bp(_brown_noise(n, rng), 90.0, 480.0) * _env_ad(n, 0.04, 1.35) * 0.85
    s += groan + _impact_thud(n, 120.0, 48.0, 0.14, 0.03) * 0.55
    # Subtle crystalline shimmer from real craft metallic overtone low-mixed
    _add_at(s, _bp(_slice_sample(CR, 0.02, 0.42, 1.55, 0.008, 0.18), 2600.0, 6800.0), 0.04, 0.22)
    out["sfx_bang_suong"] = _master(_natural_room(s, 0.24, 1.10), 0.90, 0.06, 7800.0)

    # sfx_dan_loi: REAL thunderclap bolt + tight electric crackle (centroid ~1300-1650 Hz!)
    rng = _rng("sfx_dan_loi")
    n = int(0.92 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(TH, 0.01, 0.90, 1.05, 0.001, 0.22), 0.0, 1.15)
    s += _brittle_fractures(n, 14, 0.0, 0.16, 1600.0, 6200.0, rng) * 0.50
    s += _impact_thud(n, 145.0, 36.0, 0.28, 0.0) * 0.72
    out["sfx_dan_loi"] = _master(_natural_room(s, 0.22, 1.15), 0.93, 0.07, 7400.0)

    # sfx_bat_quai_hoa: REAL roaring fire wave + ignition boom + dry wood/ember snaps (centroid ~1500-2000 Hz!)
    rng = _rng("sfx_bat_quai_hoa")
    n = int(0.96 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(FI, 0.05, 0.92, 0.96, 0.012, 0.22), 0.0, 1.10)
    _add_at(s, _lp(_slice_sample(FI, 0.45, 0.72, 0.78, 0.02, 0.20), 900.0), 0.08, 0.65)
    s += _impact_thud(n, 130.0, 42.0, 0.24, 0.02) * 0.85
    s += _brittle_fractures(n, 18, 0.04, 0.65, 1600.0, 5600.0, rng) * 0.36
    out["sfx_bat_quai_hoa"] = _master(_natural_room(s, 0.22, 1.05), 0.91, 0.07, 6800.0)

    # sfx_thai_co_loi: 3 staggered REAL thunderclaps + deep rolling sky storm!
    rng = _rng("sfx_thai_co_loi")
    n = int(1.50 * SR)
    s = np.zeros(n)
    for st, spd, amp in [(0.0, 1.18, 0.82), (0.24, 0.98, 0.95), (0.48, 0.80, 1.15)]:
        _add_at(s, _slice_sample(TH, 0.01, 0.98, spd, 0.001, 0.24), st, amp)
        s += _impact_thud(n, 155.0, 30.0, 0.36, st) * (0.65 * amp)
    s += _brittle_fractures(n, 24, 0.0, 0.68, 1600.0, 6600.0, rng) * 0.42
    out["sfx_thai_co_loi"] = _master(_natural_room(s, 0.28, 1.35), 0.95, 0.10, 7400.0)

    # =========================================================================
    # D. THỂ TU (5 skills — heavy staff air-cut, earth shatter, bronze temple bell!)
    # =========================================================================
    # sfx_staff_swing: deep heavy wooden/iron polearm whoosh
    rng = _rng("sfx_staff_swing")
    n = int(0.38 * SR)
    s = np.zeros(n)
    _add_at(s, _lp(_slice_sample(SW, 0.0, 0.36, 0.72, 0.004, 0.06), 1450.0), 0.0, 1.10)
    s += _swept_air(n, 760.0, 175.0, rng, 0.72) * _env_ad(n, 0.014, 1.8) * 0.75
    s += _impact_thud(n, 140.0, 52.0, 0.085) * 0.55
    out["sfx_staff_swing"] = _master(_natural_room(s, 0.14, 0.75), 0.89, 0.04, 4200.0)

    # sfx_man_hoang_xung: bull/savage body rush + earth stomp + guttural martial shout breath
    rng = _rng("sfx_man_hoang_xung")
    n = int(0.76 * SR)
    s = _swept_air(n, 280.0, 1450.0, rng, 0.75) * _env_ad(n, 0.02, 1.4) * 0.85
    _add_at(s, _lp(_slice_sample(SL, 0.0, 0.62, 1.05, 0.002, 0.18), 1600.0), 0.06, 0.95)
    _add_at(s, _lp(_slice_sample(TG, 0.10, 0.48, 0.72, 0.02, 0.16), 950.0), 0.02, 0.48)
    s += _impact_thud(n, 145.0, 36.0, 0.24, 0.07) * 1.10
    out["sfx_man_hoang_xung"] = _master(_natural_room(s, 0.20, 1.0), 0.92, 0.06, 5200.0)

    # sfx_phach_son_con: heavy overhead staff cleave -> mountain rock-splitting quake!
    rng = _rng("sfx_phach_son_con")
    n = int(0.98 * SR)
    s = np.zeros(n)
    _add_at(s, _lp(_slice_sample(SW, 0.0, 0.26, 0.68, 0.004, 0.04), 1300.0), 0.0, 0.85)
    _add_at(s, _lp(_slice_sample(SL, 0.0, 0.78, 0.88, 0.002, 0.20), 1900.0), 0.14, 1.10)
    _add_at(s, _lp(_slice_sample(TH, 0.02, 0.72, 0.85, 0.004, 0.22), 950.0), 0.14, 0.65)
    s += _impact_thud(n, 150.0, 32.0, 0.36, 0.14) * 1.25
    # Cascading rock & gravel debris clicks
    s += _brittle_fractures(n, 22, 0.15, 0.72, 420.0, 2800.0, rng) * 0.55
    out["sfx_phach_son_con"] = _master(_natural_room(s, 0.24, 1.15), 0.94, 0.07, 5600.0)

    # sfx_kim_cang_the: authentic deep antique Buddhist bronze bell struck with wooden beam
    rng = _rng("sfx_kim_cang_the")
    n = int(1.05 * SR)
    s = _physical_bell(n, 196.0, 0.68, 0.0, bronze=True) * 1.05
    s += _impact_thud(n, 165.0, 56.0, 0.11) * 0.80  # Wooden striker beam thump
    _add_at(s, _bp(_slice_sample(CR, 0.0, 0.28, 0.68, 0.002, 0.10), 900.0, 3600.0), 0.0, 0.32)
    out["sfx_kim_cang_the"] = _master(_natural_room(s, 0.30, 1.25), 0.90, 0.09, 6400.0)

    # sfx_dinh_hai_cham: giant pillar dropping from sky -> earth quake + resonant ancient bronze gong!
    rng = _rng("sfx_dinh_hai_cham")
    n = int(1.42 * SR)
    s = np.zeros(n)
    _add_at(s, _swept_air(int(0.28 * SR), 220.0, 1600.0, rng, 0.68) * np.linspace(0.2, 1.0, int(0.28 * SR)), 0.0, 0.75)
    _add_at(s, _lp(_slice_sample(SL, 0.0, 1.05, 0.76, 0.002, 0.28), 1800.0), 0.22, 1.15)
    _add_at(s, _lp(_slice_sample(TH, 0.02, 1.05, 0.75, 0.003, 0.30), 850.0), 0.22, 0.80)
    s += _impact_thud(n, 138.0, 28.0, 0.48, 0.22) * 1.35
    s += _physical_bell(n, 138.6, 0.72, 0.22, bronze=True) * 0.65
    s += _brittle_fractures(n, 24, 0.23, 0.85, 380.0, 2400.0, rng) * 0.48
    out["sfx_dinh_hai_cham"] = _master(_natural_room(s, 0.30, 1.35), 0.95, 0.10, 6200.0)

    # =========================================================================
    # E. LUYỆN ĐAN (4 skills — real fire.ogg + bronze cauldron + gentle lotus jade!)
    # =========================================================================
    # sfx_chan_hoa: real alchemy fire burst
    rng = _rng("sfx_chan_hoa")
    n = int(0.54 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(FI, 0.04, 0.52, 1.12, 0.006, 0.14), 0.0, 1.10)
    s += _impact_thud(n, 135.0, 48.0, 0.10) * 0.72
    s += _brittle_fractures(n, 10, 0.02, 0.30, 1500.0, 5000.0, rng) * 0.32
    out["sfx_chan_hoa"] = _master(_natural_room(s, 0.18, 0.85), 0.89, 0.05, 6600.0)

    # sfx_bao_dinh: heavy bronze cauldron drop + roaring fiery detonation!
    rng = _rng("sfx_bao_dinh")
    n = int(0.98 * SR)
    s = _physical_bell(n, 233.0, 0.45, 0.0, bronze=True) * 0.68
    _add_at(s, _slice_sample(FI, 0.02, 0.88, 0.90, 0.006, 0.22), 0.06, 1.10)
    _add_at(s, _lp(_slice_sample(TH, 0.01, 0.72, 0.95, 0.003, 0.20), 1100.0), 0.06, 0.75)
    s += _impact_thud(n, 145.0, 36.0, 0.32, 0.06) * 1.15
    out["sfx_bao_dinh"] = _master(_natural_room(s, 0.24, 1.15), 0.93, 0.07, 6800.0)

    # sfx_cuong_bao_an: surging flame-qi aura + resonant pulse
    rng = _rng("sfx_cuong_bao_an")
    n = int(0.78 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(FI, 0.15, 0.72, 1.05, 0.02, 0.20), 0.0, 0.82)
    s += _swept_air(n, 320.0, 2200.0, rng, 0.65) * _env_ad(n, 0.04, 1.4) * 0.65
    s += _physical_bell(n, 293.7, 0.42, 0.04, bronze=True) * 0.48
    s += _impact_thud(n, 130.0, 48.0, 0.20) * 0.82
    out["sfx_cuong_bao_an"] = _master(_natural_room(s, 0.22, 1.05), 0.89, 0.06, 6500.0)

    # sfx_van_linh_sen: blooming spirit lotus (soft warm real heal bed + gentle jade pentatonic shimmer)
    rng = _rng("sfx_van_linh_sen")
    n = int(1.22 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(HE, 0.0, 1.18, 1.15, 0.03, 0.30), 0.0, 0.62)
    for idx, nf in enumerate([392.0, 440.0, 523.25, 587.33, 659.25]):
        s += _physical_bell(n, nf, 0.45, idx * 0.10, bronze=False) * 0.26
    s += _swept_air(n, 600.0, 2400.0, rng, 0.55) * _env_ad(n, 0.12, 1.3) * 0.38
    out["sfx_van_linh_sen"] = _master(_natural_room(s, 0.30, 1.25), 0.86, 0.09, 6800.0)

    # =========================================================================
    # F. LUYỆN KHÍ (4 skills — rooted in real craft.ogg anvil/metal + heavy impact!)
    # =========================================================================
    # sfx_phi_chuy: spinning heavy iron hammer whoosh + metallic ring
    rng = _rng("sfx_phi_chuy")
    n = int(0.50 * SR)
    s = np.zeros(n)
    _add_at(s, _lp(_slice_sample(SW, 0.0, 0.40, 0.82, 0.004, 0.08), 1850.0), 0.0, 0.95)
    _add_at(s, _bp(_slice_sample(CR, 0.0, 0.36, 0.88, 0.002, 0.10), 900.0, 4800.0), 0.03, 0.55)
    s += _impact_thud(n, 150.0, 52.0, 0.11) * 0.72
    out["sfx_phi_chuy"] = _master(_natural_room(s, 0.18, 0.85), 0.90, 0.05, 6800.0)

    # sfx_loi_bua: real thunder hammer forging strike (real anvil clang + real thunderclap!)
    rng = _rng("sfx_loi_bua")
    n = int(0.90 * SR)
    s = np.zeros(n)
    _add_at(s, _bp(_slice_sample(CR, 0.0, 0.65, 0.78, 0.001, 0.18), 800.0, 5200.0), 0.0, 0.85)
    _add_at(s, _slice_sample(TH, 0.01, 0.86, 1.08, 0.002, 0.22), 0.0, 0.95)
    s += _impact_thud(n, 155.0, 36.0, 0.30) * 1.15
    out["sfx_loi_bua"] = _master(_natural_room(s, 0.24, 1.10), 0.93, 0.07, 7200.0)

    # sfx_giap_ho_than: 3 heavy interlocking forged steel armor plates locking into place
    rng = _rng("sfx_giap_ho_than")
    n = int(0.76 * SR)
    s = np.zeros(n)
    for st, spd in [(0.0, 1.05), (0.10, 0.92), (0.21, 0.78)]:
        _add_at(s, _bp(_slice_sample(CR, 0.0, 0.32, spd, 0.001, 0.10), 750.0, 4800.0), st, 0.72)
        s += _impact_thud(n, 145.0, 54.0, 0.09, st) * 0.62
    s += _physical_bell(n, 261.6, 0.42, 0.21, bronze=True) * 0.40
    out["sfx_giap_ho_than"] = _master(_natural_room(s, 0.22, 1.0), 0.90, 0.06, 6800.0)

    # sfx_van_binh: barrage of real blades & forged weapons + mighty slam finish
    rng = _rng("sfx_van_binh")
    n = int(1.32 * SR)
    s = np.zeros(n)
    for k in range(6):
        st = k * 0.095
        _add_at(s, _slice_sample(SW, 0.01, 0.28, 1.25 - k * 0.05, 0.002, 0.06), st, 0.68)
        _add_at(s, _bp(_slice_sample(CR, 0.0, 0.26, 0.90 + (k % 3) * 0.15, 0.001, 0.08), 900.0, 5200.0), st + 0.015, 0.48)
    _add_at(s, _lp(_slice_sample(SL, 0.0, 0.75, 0.90, 0.002, 0.20), 1800.0), 0.44, 0.95)
    s += _impact_thud(n, 155.0, 34.0, 0.38, 0.44) * 1.15
    out["sfx_van_binh"] = _master(_natural_room(s, 0.26, 1.20), 0.93, 0.08, 7400.0)

    # =========================================================================
    # G. TRẬN PHÁP (4 skills — real rune.ogg + jade/bronze array acoustics!)
    # =========================================================================
    # sfx_tran_an: brisk talisman seal cast (wind snap + carved jade tap)
    rng = _rng("sfx_tran_an")
    n = int(0.48 * SR)
    s = _swept_air(n, 2200.0, 620.0, rng, 0.55) * _env_ad(n, 0.008, 1.9) * 0.82
    s += _physical_bell(n, 493.9, 0.24, 0.0, bronze=False) * 0.62
    _add_at(s, _slice_sample(RU, 0.05, 0.38, 1.25, 0.01, 0.12), 0.02, 0.42)
    s += _impact_thud(n, 145.0, 58.0, 0.08) * 0.52
    out["sfx_tran_an"] = _master(_natural_room(s, 0.24, 1.0), 0.88, 0.05, 6800.0)

    # sfx_dinh_than_tran: stone/jade binding array lock + heavy seal thud
    rng = _rng("sfx_dinh_than_tran")
    n = int(0.86 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(RU, 0.02, 0.78, 1.05, 0.01, 0.20), 0.0, 0.72)
    s += _physical_bell(n, 330.0, 0.48, 0.04, bronze=True) * 0.55
    s += _impact_thud(n, 155.0, 44.0, 0.22, 0.05) * 1.05
    s += _brittle_fractures(n, 10, 0.05, 0.32, 900.0, 3800.0, rng) * 0.35
    out["sfx_dinh_than_tran"] = _master(_natural_room(s, 0.26, 1.10), 0.90, 0.06, 6600.0)

    # sfx_tu_linh_tran: spiritual qi gathering breeze + warm jade resonance
    rng = _rng("sfx_tu_linh_tran")
    n = int(0.96 * SR)
    s = np.zeros(n)
    _add_at(s, _slice_sample(RU, 0.08, 0.90, 1.15, 0.03, 0.24), 0.0, 0.68)
    s += _swept_air(n, 550.0, 2600.0, rng, 0.55) * _env_ad(n, 0.10, 1.25) * 0.55
    for idx, nf in enumerate([293.7, 392.0, 440.0, 587.3]):
        s += _physical_bell(n, nf, 0.48, idx * 0.09, bronze=False) * 0.24
    out["sfx_tu_linh_tran"] = _master(_natural_room(s, 0.30, 1.25), 0.87, 0.08, 6600.0)

    # sfx_cuu_cung_sat: Nine-Palace Killing Array (staggered stone pillars locking -> massive shockwave!)
    rng = _rng("sfx_cuu_cung_sat")
    n = int(1.40 * SR)
    s = np.zeros(n)
    for k in range(5):
        st = k * 0.072
        s += _physical_bell(n, 293.7 * (1.09 ** k), 0.28, st, bronze=False) * 0.38
        s += _impact_thud(n, 150.0, 58.0, 0.07, st) * 0.45
    _add_at(s, _slice_sample(TH, 0.02, 0.98, 0.92, 0.002, 0.25), 0.35, 0.92)
    _add_at(s, _slice_sample(RU, 0.04, 0.95, 0.88, 0.01, 0.26), 0.35, 0.65)
    s += _impact_thud(n, 160.0, 32.0, 0.44, 0.35) * 1.20
    out["sfx_cuu_cung_sat"] = _master(_natural_room(s, 0.28, 1.35), 0.94, 0.09, 7200.0)

    # =========================================================================
    # H. 4 UPGRADED MONSTER COMBAT SFX (fixing hissy/quiet/weak beast cues!)
    # =========================================================================
    # 1. sfx_beast_claw: visceral heavy claw rake (pitched real blade tear + feral snarl breath)
    rng = _rng("sfx_beast_claw")
    n = int(0.42 * SR)
    s = np.zeros(n)
    _add_at(s, _lp(_slice_sample(SW, 0.01, 0.36, 0.86, 0.002, 0.08), 3400.0), 0.0, 1.05)
    _add_at(s, _bp(_slice_sample(WF, 0.08, 0.30, 1.18, 0.01, 0.10), 220.0, 2200.0), 0.0, 0.58)
    s += _impact_thud(n, 130.0, 48.0, 0.075) * 0.65
    out["sfx_beast_claw"] = _master(_natural_room(s, 0.14, 0.75), 0.90, 0.04, 5800.0)

    # 2. sfx_beast_bite: sharp jaw snap + wet meaty crunch + fierce wolf snarl
    rng = _rng("sfx_beast_bite")
    n = int(0.46 * SR)
    s = _impact_thud(n, 185.0, 56.0, 0.065) * 0.95
    s += _brittle_fractures(n, 11, 0.0, 0.07, 450.0, 3200.0, rng) * 0.92
    _add_at(s, _bp(_slice_sample(WF, 0.05, 0.36, 1.05, 0.008, 0.12), 180.0, 2400.0), 0.02, 0.72)
    out["sfx_beast_bite"] = _master(_natural_room(s, 0.14, 0.75), 0.91, 0.045, 5800.0)

    # 3. sfx_reptile_roar: guttural crocodilian/lizard hiss-bellow (replacing 4681 Hz static!)
    rng = _rng("sfx_reptile_roar")
    n = int(0.84 * SR)
    s = np.zeros(n)
    _add_at(s, _bp(_slice_sample(DR, 0.04, 0.78, 1.18, 0.015, 0.18), 95.0, 1650.0), 0.0, 0.95)
    # Textured scaly throat hiss modulated by low-freq raspy vibration (28-42 Hz)
    t = np.arange(n, dtype=np.float64) / SR
    rasp = 0.55 + 0.45 * np.sin(2.0 * math.pi * (34.0 - 10.0 * t) * t)
    hiss = _bp(_pink_noise(n, rng), 900.0, 3400.0) * _env_ad(n, 0.06, 1.2) * rasp * 0.55
    s += hiss + _impact_thud(n, 115.0, 42.0, 0.22, 0.03) * 0.52
    out["sfx_reptile_roar"] = _master(_natural_room(s, 0.20, 1.0), 0.90, 0.06, 5200.0)

    # 4. sfx_wolf_hit: realistic beast stagger thump + brief startled canine grunt (replacing 3905 Hz ping!)
    rng = _rng("sfx_wolf_hit")
    n = int(0.34 * SR)
    s = _impact_thud(n, 135.0, 48.0, 0.075) * 0.85
    _add_at(s, _bp(_slice_sample(WF, 0.12, 0.28, 1.42, 0.005, 0.09), 260.0, 2600.0), 0.015, 0.95)
    out["sfx_wolf_hit"] = _master(_natural_room(s, 0.14, 0.70), 0.88, 0.04, 5400.0)

    return out


def main():
    os.makedirs(TMP_DIR, exist_ok=True)
    print("=== STEP 1: LOADING REAL ACOUSTIC SOURCE BEDS FROM Assets/sfx/ ===")
    beds = {
        "sword": _load_ogg("sword"),
        "thunder": _load_ogg("thunder"),
        "fire": _load_ogg("fire"),
        "craft": _load_ogg("craft"),
        "slam": _load_ogg("slam"),
        "rune": _load_ogg("rune"),
        "heal": _load_ogg("heal"),
        "wolf": _load_ogg("sfx_wolf_growl"),
        "tiger": _load_ogg("sfx_tiger_roar"),
        "dragon": _load_ogg("sfx_dragon_roar"),
    }
    for k, v in beds.items():
        print(f"  bed {k:8s}: {len(v)/SR:.2f}s")

    print("=== STEP 2: SYNTHESIZING 40 REAL-SAMPLE LAYERED COMBAT & MONSTER SFX ===")
    sounds = build_all_sounds(beds)

    print("=== STEP 3: ENCODING TO OGG VORBIS (96 kbps, 44.1 kHz) & MEASURING ACOUSTICS ===")
    ok = 0
    for name, x in sounds.items():
        wav_p = os.path.join(TMP_DIR, f"{name}.wav")
        ogg_p = os.path.join(SFX_DIR, f"{name}.ogg")
        _save_wav(wav_p, x)
        snd = aud.Sound(wav_p)
        snd.write(
            ogg_p,
            rate=SR,
            channels=aud.CHANNELS_MONO,
            format=aud.FORMAT_FLOAT32,
            container=aud.CONTAINER_OGG,
            codec=aud.CODEC_VORBIS,
            bitrate=96000,
            buffersize=4096,
        )
        ok += 1
        # Verify acoustic realism metrics
        spec = np.abs(np.fft.rfft(x * np.hanning(len(x))))
        freqs = np.fft.rfftfreq(len(x), 1.0 / SR)
        cent = float(np.sum(freqs * spec) / (np.sum(spec) + 1e-9))
        rms = float(np.sqrt(np.mean(x**2)))
        print(f"  {name:22s} dur={len(x)/SR:.2f}s  rms={rms:.3f}  centroid={cent:5.0f}Hz  size={os.path.getsize(ogg_p)/1024:5.1f}KB")

    shutil.rmtree(TMP_DIR, ignore_errors=True)
    total_kb = sum(os.path.getsize(os.path.join(SFX_DIR, f)) for f in os.listdir(SFX_DIR) if f.endswith(".ogg")) / 1024.0
    print(f"=== COMPLETE: {ok} realistic SFX encoded | Total Assets/sfx/*.ogg = {total_kb:.1f} KB ===")


if __name__ == "__main__":
    main()
