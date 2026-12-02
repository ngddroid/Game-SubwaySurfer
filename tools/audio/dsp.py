"""dsp.py - numpy-only DSP core for the Comet Couriers audio generator.

Signals are float64 mono numpy arrays, nominal range [-1, 1].

Design notes (everything is vectorised; the full build has to stay fast):
  * Static recursive filters (RBJ biquads, one-poles) are applied in the frequency domain by
    evaluating H(e^jw) on the FFT grid.  For loops this is *exact circular* filtering (the
    steady state of the looping file, so seams stay continuous); one-shots are zero-padded.
  * Time-varying filters on noise use STFT magnitude shaping; time-varying filters on tones use
    band-limited wavetables with the filter response baked in and morphed (alias-free VA synth).
  * Karplus-Strong strings run block-wise (every loop tap is >= one block back), including a
    displacement-dependent delay ("jawari" bridge buzz) for sitar/tanpura/tumbi tones.
  * Reverb = convolution with a synthetic band-decaying IR; delays and chorus are computed in
    closed form / by interpolation, circularly for loops.
  * The only per-sample Python loop left is svf() for a few short SFX sweeps.
"""
import math
import wave
import zlib

import numpy as np

TWO_PI = 2.0 * math.pi


# =========================================================================== helpers
def rng_for(*keys):
    """Deterministic RNG from any key tuple (render order independent)."""
    s = "|".join(str(k) for k in keys)
    return np.random.default_rng(zlib.crc32(s.encode("utf-8")) & 0xFFFFFFFF)


def db2lin(db):
    return 10.0 ** (db / 20.0)


def lin2db(x):
    return 20.0 * math.log10(max(float(x), 1e-12))


def midi_hz(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def ns(dur, sr):
    return max(0, int(round(dur * sr)))


def tvec(n, sr):
    return np.arange(n) / sr


def fit(x, n):
    if len(x) >= n:
        return x[:n].copy()
    out = np.zeros(n)
    out[:len(x)] = x
    return out


def place(dst, src, at, gain=1.0, wrap=False):
    """Mix src into dst at sample `at`. wrap=True wraps the overhang to the start (loops)."""
    L = len(dst)
    at = int(at)
    if len(src) == 0:
        return dst
    if wrap:
        at %= L
        s0 = 0
        while s0 < len(src):
            m = min(len(src) - s0, L - at)
            dst[at:at + m] += gain * src[s0:s0 + m]
            s0 += m
            at = 0
        return dst
    s0 = 0
    if at < 0:
        s0, at = -at, 0
    m = min(len(src) - s0, L - at)
    if m > 0:
        dst[at:at + m] += gain * src[s0:s0 + m]
    return dst


def rms(x):
    return float(np.sqrt(np.mean(np.square(x)))) if len(x) else 0.0


def peak(x):
    return float(np.max(np.abs(x))) if len(x) else 0.0


def snap_rate(rate, L, sr):
    """LFO rate rounded so it completes an integer number of cycles in a loop of L samples."""
    cyc = max(1, int(round(rate * L / sr)))
    return cyc * sr / L


# =========================================================================== envelopes
def env_exp(n, sr, attack=0.002, t60=0.3, hold=0.0):
    """sin^2 attack, optional hold, exponential decay with the given T60."""
    t = tvec(n, sr)
    a = np.ones(n) if attack <= 0 else np.sin(0.5 * math.pi * np.clip(t / attack, 0.0, 1.0)) ** 2
    return a * 10.0 ** (-3.0 * np.clip(t - attack - hold, 0.0, None) / max(t60, 1e-6))


def adsr(n, sr, a=0.01, d=0.1, s=0.7, r=0.2, gate=None):
    """ADSR with exponential decay/release and a click-free attack; gate = note-on seconds."""
    t = tvec(n, sr)
    gate = n / sr if gate is None else gate
    a = max(a, 1e-4)
    dk = max(d / 3.0, 1e-5)
    env = np.where(t < a, np.sin(0.5 * math.pi * np.clip(t / a, 0, 1)) ** 2,
                   s + (1.0 - s) * np.exp(-np.clip(t - a, 0, None) / dk))
    if gate < a:
        gv = math.sin(0.5 * math.pi * gate / a) ** 2
    else:
        gv = s + (1.0 - s) * math.exp(-(gate - a) / dk)
    rel = gv * np.exp(-np.clip(t - gate, 0, None) / max(r / 4.6, 1e-5))
    return np.where(t < gate, env, rel)


def env_pts(points, n, sr, shape="lin"):
    """Piecewise envelope from [(t, v), ...]; shape 'lin' or 'smooth' (cosine segments)."""
    t = tvec(n, sr)
    ts = np.array([p[0] for p in points], float)
    vs = np.array([p[1] for p in points], float)
    if shape == "lin":
        return np.interp(t, ts, vs)
    i = np.clip(np.searchsorted(ts, t, side="right") - 1, 0, len(ts) - 2)
    u = np.clip((t - ts[i]) / np.maximum(ts[i + 1] - ts[i], 1e-9), 0, 1)
    u = 0.5 - 0.5 * np.cos(math.pi * u)
    return vs[i] + (vs[i + 1] - vs[i]) * u


def fade(x, sr, fin=0.002, fout=0.005):
    """Raised-cosine fade in/out (click-free one-shot edges)."""
    x = np.array(x, float, copy=True)
    n = len(x)
    a = min(ns(fin, sr), n)
    b = min(ns(fout, sr), n)
    if a > 0:
        x[:a] *= 0.5 - 0.5 * np.cos(math.pi * np.arange(a) / a)
    if b > 0:
        x[n - b:] *= 0.5 + 0.5 * np.cos(math.pi * (np.arange(b) + 1) / b)
    return x


def vibrato(n, sr, rate=5.5, cents=15.0, delay=0.0, ramp=0.15, ph=0.0):
    """Multiplicative pitch factor with a delayed, ramped-in vibrato."""
    t = tvec(n, sr)
    amt = np.clip((t - delay) / max(ramp, 1e-6), 0.0, 1.0)
    return 2.0 ** (amt * cents * np.sin(TWO_PI * rate * t + ph) / 1200.0)


def smooth_rand(n, sr, rate, rng, lo=-1.0, hi=1.0, circular=False):
    """Smooth random control curve. circular=True makes it exactly periodic over n samples."""
    if circular:
        k = max(1, int(round(rate * n / sr)))
        X = np.zeros(n // 2 + 1, complex)
        kk = min(k + 1, len(X))
        X[1:kk] = (rng.standard_normal(kk - 1) + 1j * rng.standard_normal(kk - 1))
        y = np.fft.irfft(X, n)
        y /= (np.max(np.abs(y)) + 1e-12)
        return lo + (hi - lo) * (0.5 + 0.5 * y)
    k = max(2, int(math.ceil(n / sr * rate)) + 3)
    pts = rng.uniform(lo, hi, k)
    x = np.arange(n) / sr * rate
    i = np.floor(x).astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    return pts[i] * (1 - f) + pts[i + 1] * f


# =========================================================================== oscillators
def phase(freq, n, sr, ph0=0.0):
    """Running phase in cycles for a scalar or per-sample frequency."""
    if np.ndim(freq) == 0:
        return np.arange(n) * (float(freq) / sr) + ph0
    f = np.asarray(freq, float)
    ph = np.empty(n)
    if n:
        ph[0] = 0.0
        np.cumsum(f[:-1] / sr, out=ph[1:])
    return ph + ph0


def sine(freq, n, sr, ph0=0.0):
    return np.sin(TWO_PI * phase(freq, n, sr, ph0))


def fm(fc, ratio, index, n, sr, ph0=0.0, mod_freq=None):
    """2-op phase modulation; the index is trimmed (Carson's rule) so sidebands stay < 0.45 sr."""
    fcv = np.broadcast_to(np.asarray(fc, float), (n,))
    fmv = fcv * ratio if mod_freq is None else np.broadcast_to(np.asarray(mod_freq, float), (n,))
    idx = np.broadcast_to(np.asarray(index, float), (n,))
    lim = (0.45 * sr - np.abs(fcv)) / np.maximum(np.abs(fmv), 1e-6) - 1.0
    idx = np.minimum(idx, np.clip(lim, 0.0, None))
    pc = phase(np.ascontiguousarray(fcv), n, sr, ph0)
    pm = phase(np.ascontiguousarray(fmv), n, sr)
    return np.sin(TWO_PI * pc + idx * np.sin(TWO_PI * pm))


def _polyblep(t, dt):
    y = np.zeros_like(t)
    m = t < dt
    x = t[m] / dt[m]
    y[m] = x + x - x * x - 1.0
    m = t > 1.0 - dt
    x = (t[m] - 1.0) / dt[m]
    y[m] = x * x + x + x + 1.0
    return y


def saw_blep(freq, n, sr, ph0=0.0):
    """PolyBLEP saw (for wide pitch sweeps where a fixed wavetable would be too dull)."""
    f = np.broadcast_to(np.asarray(freq, float), (n,))
    ph = phase(f, n, sr, ph0) % 1.0
    dt = np.clip(np.abs(f) / sr, 1e-9, 0.5)
    return 2.0 * ph - 1.0 - _polyblep(ph, dt)


def square_blep(freq, n, sr, pw=0.5, ph0=0.0):
    f = np.broadcast_to(np.asarray(freq, float), (n,))
    ph = phase(f, n, sr, ph0) % 1.0
    dt = np.clip(np.abs(f) / sr, 1e-9, 0.5)
    y = np.where(ph < pw, 1.0, -1.0) + _polyblep(ph, dt) - _polyblep((ph + 1.0 - pw) % 1.0, dt)
    return y - (2.0 * pw - 1.0)


# --------------------------------------------------------------------------- wavetables
def harm_coeffs(shape, K, pw=0.5):
    """Complex harmonic coefficients C_k (k=1..K) of x(ph)=sum Re(C_k e^{j2pi k ph}), unit-ish peak."""
    k = np.arange(1, K + 1, dtype=float)
    if shape == "saw":
        c = -1j * (2.0 / math.pi) / k * np.where(k % 2 == 1, 1.0, -1.0)
    elif shape == "square":
        c = -1j * (4.0 / math.pi) / k * (k % 2 == 1)
    elif shape == "pulse":  # saw(ph) - saw(ph - pw)
        c = -1j * (2.0 / math.pi) / k * (1.0 - np.exp(-2j * math.pi * k * pw))
    elif shape == "tri":
        c = -1j * (8.0 / math.pi ** 2) / (k * k) * (k % 2 == 1) * np.where(((k - 1) // 2) % 2 == 0, 1.0, -1.0)
    elif shape == "sine":
        c = np.zeros(K, complex)
        c[0] = -1j
    else:
        raise ValueError(shape)
    return c.astype(complex)


def _table(C, N):
    X = np.zeros(N // 2 + 1, complex)
    K = min(len(C), N // 2 - 1)
    X[1:K + 1] = C[:K] * (N / 2.0)
    return np.fft.irfft(X, N)


def lp_mag(f, fc, q=0.7071, poles=2):
    x = np.asarray(f, float) / fc
    h = 1.0 / np.sqrt((1.0 - x * x) ** 2 + (x / q) ** 2)
    if poles == 4:
        h = h / np.sqrt((1.0 - x * x) ** 2 + (x / 0.54) ** 2)
    return h


def bp_mag(f, fc, q=1.0):
    x = np.asarray(f, float) / fc
    return (x / q) / np.sqrt((1.0 - x * x) ** 2 + (x / q) ** 2)


def va(freq, n, sr, shape="saw", pw=0.5, fc=None, q=0.7071, poles=2, ph0=0.0, coeffs=None, fnom=None):
    """Alias-free 'virtual analog' oscillator: band-limited wavetable with an (optionally
    time-varying) resonant low-pass baked into the harmonic amplitudes.

    freq: scalar or per-sample Hz.  fc: None, scalar or per-sample cutoff (tables morph on a
    quarter-octave grid).  coeffs: custom complex harmonic coefficients instead of `shape`."""
    fmax = float(np.max(freq)) if np.ndim(freq) else float(freq)
    fnom = fnom or (float(np.median(freq)) if np.ndim(freq) else float(freq))
    K = max(1, int(0.46 * sr / fmax))
    C = harm_coeffs(shape, K, pw) if coeffs is None else np.asarray(coeffs, complex)[:K]
    K = len(C)
    fk = np.arange(1, K + 1) * fmax
    C = C * np.clip((0.46 * sr - fk) / (0.08 * sr), 0.0, 1.0) ** 0.5  # soft top-band taper
    N = 2048 if K <= 200 else 8192
    ph = phase(freq, n, sr, ph0) % 1.0
    idx = ph * N
    i0 = idx.astype(np.int64)
    fr = idx - i0
    i0 &= N - 1
    i1 = (i0 + 1) & (N - 1)
    fkn = np.arange(1, K + 1) * fnom
    if fc is None:
        T = _table(C, N)
        return T[i0] * (1.0 - fr) + T[i1] * fr
    if np.ndim(fc) == 0:
        T = _table(C * lp_mag(fkn, float(fc), q, poles), N)
        return T[i0] * (1.0 - fr) + T[i1] * fr
    fcv = np.clip(np.asarray(fc, float), 20.0, 0.49 * sr)
    lo, hi = float(fcv.min()), float(fcv.max())
    M = int(np.clip(math.ceil(math.log2(max(hi / lo, 1.0001)) * 4.0) + 1, 2, 28))
    grid = np.geomspace(lo, hi * 1.0001, M)
    T = np.stack([_table(C * lp_mag(fkn, g, q, poles), N) for g in grid])
    p = np.interp(np.log(fcv), np.log(grid), np.arange(M, dtype=float))
    j = np.clip(p.astype(np.int64), 0, M - 2)
    w = p - j
    a = T[j, i0] * (1.0 - fr) + T[j, i1] * fr
    b = T[j + 1, i0] * (1.0 - fr) + T[j + 1, i1] * fr
    return a * (1.0 - w) + b * w


def additive(freq, n, sr, amps, ph0=0.0, ratios=None):
    """Sum of partials (harmonic, or arbitrary `ratios`) of a scalar/array frequency, alias-safe."""
    ph = phase(freq, n, sr, ph0)
    fmax = float(np.max(freq)) if np.ndim(freq) else float(freq)
    y = np.zeros(n)
    for i, a in enumerate(amps):
        r = (i + 1) if ratios is None else ratios[i]
        if a == 0 or r * fmax >= 0.46 * sr:
            continue
        y += a * np.sin(TWO_PI * r * ph)
    return y


def modal(n, sr, freqs, amps, t60s, rng=None, attack=0.0004):
    """Bank of exponentially decaying sinusoids (struck bars, membranes, bells)."""
    t = tvec(n, sr)
    y = np.zeros(n)
    for f, a, d in zip(freqs, amps, t60s):
        if f >= 0.46 * sr or a == 0:
            continue
        ph0 = rng.random() if rng is not None else 0.0
        y += a * np.sin(TWO_PI * (f * t + ph0)) * 10.0 ** (-3.0 * t / d)
    if attack > 0:
        y *= np.sin(0.5 * math.pi * np.clip(t / attack, 0, 1)) ** 2
    return y


# =========================================================================== noise
def white(n, rng):
    return rng.uniform(-1.0, 1.0, n)


def noise(n, rng, slope=0.0, lo=None, hi=None, order=2, sr=None):
    """FFT-shaped Gaussian noise (periodic over n): slope in dB/oct (-3 pink, -6 brown),
    optional Butterworth-magnitude band limits. Normalised to unit RMS."""
    X = np.fft.rfft(rng.standard_normal(n))
    k = np.arange(len(X), dtype=float)
    k[0] = 1.0
    H = k ** (slope / 6.0206)
    if lo is not None or hi is not None:
        f = np.fft.rfftfreq(n, 1.0 / sr)
        if hi is not None:
            H = H / np.sqrt(1.0 + (f / hi) ** (2 * order))
        if lo is not None:
            H = H / np.sqrt(1.0 + (lo / np.maximum(f, 1e-9)) ** (2 * order))
    X *= H
    X[0] = 0.0
    y = np.fft.irfft(X, n)
    return y / (rms(y) + 1e-12)


def band(x, sr, lo=None, hi=None, order=2):
    """Zero-phase circular band shaping (use on noise *before* applying an envelope)."""
    n = len(x)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / sr)
    H = np.ones_like(f)
    if hi is not None:
        H /= np.sqrt(1.0 + (f / hi) ** (2 * order))
    if lo is not None:
        H /= np.sqrt(1.0 + (lo / np.maximum(f, 1e-9)) ** (2 * order))
    return np.fft.irfft(X * H, n)


# =========================================================================== IIR filters (frequency domain)
def biquad_coeffs(kind, fc, sr, q=0.7071, gain_db=0.0):
    """RBJ cookbook coefficients (b0, b1, b2, a1, a2) normalised by a0."""
    w0 = TWO_PI * min(max(fc, 1.0), 0.49 * sr) / sr
    cw, sw = math.cos(w0), math.sin(w0)
    al = sw / (2.0 * q)
    A = 10.0 ** (gain_db / 40.0)
    if kind == "lp":
        b = [(1 - cw) / 2, 1 - cw, (1 - cw) / 2]
        a = [1 + al, -2 * cw, 1 - al]
    elif kind == "hp":
        b = [(1 + cw) / 2, -(1 + cw), (1 + cw) / 2]
        a = [1 + al, -2 * cw, 1 - al]
    elif kind == "bp":
        b = [al, 0.0, -al]
        a = [1 + al, -2 * cw, 1 - al]
    elif kind == "notch":
        b = [1.0, -2 * cw, 1.0]
        a = [1 + al, -2 * cw, 1 - al]
    elif kind == "peak":
        b = [1 + al * A, -2 * cw, 1 - al * A]
        a = [1 + al / A, -2 * cw, 1 - al / A]
    elif kind in ("lowshelf", "highshelf"):
        sa = 2 * math.sqrt(A) * al
        if kind == "lowshelf":
            b = [A * ((A + 1) - (A - 1) * cw + sa), 2 * A * ((A - 1) - (A + 1) * cw), A * ((A + 1) - (A - 1) * cw - sa)]
            a = [(A + 1) + (A - 1) * cw + sa, -2 * ((A - 1) + (A + 1) * cw), (A + 1) + (A - 1) * cw - sa]
        else:
            b = [A * ((A + 1) + (A - 1) * cw + sa), -2 * A * ((A - 1) + (A + 1) * cw), A * ((A + 1) + (A - 1) * cw - sa)]
            a = [(A + 1) - (A - 1) * cw + sa, 2 * ((A - 1) + (A + 1) * cw), (A + 1) - (A - 1) * cw - sa]
    else:
        raise ValueError(kind)
    return b[0] / a[0], b[1] / a[0], b[2] / a[0], a[1] / a[0], a[2] / a[0]


def _resp(stages, sr, w):
    z1 = np.exp(-1j * w)
    H = np.ones(len(w), complex)
    for st in stages:
        kind = st[0]
        if kind in ("lp1", "hp1"):
            a = math.exp(-TWO_PI * min(st[1], 0.49 * sr) / sr)
            if kind == "lp1":
                H *= (1 - a) / (1 - a * z1)
            else:
                H *= (1 + a) / 2 * (1 - z1) / (1 - a * z1)
            continue
        fc = st[1]
        q = st[2] if len(st) > 2 else 0.7071
        g = st[3] if len(st) > 3 else 0.0
        b0, b1, b2, a1, a2 = biquad_coeffs(kind, fc, sr, q, g)
        H *= (b0 + b1 * z1 + b2 * z1 * z1) / (1 + a1 * z1 + a2 * z1 * z1)
    return H


def filt(x, sr, stages, circular=True, pad=0.3):
    """Apply a cascade of IIR stages [('lp', fc, q), ('peak', fc, q, dB), ('hp1', fc), ...]
    exactly via the frequency response. circular=True: periodic loop; else zero-padded one-shot
    (output keeps len(x))."""
    if not stages:
        return np.array(x, float, copy=True)
    n = len(x)
    m = n if circular else n + ns(pad, sr)
    X = np.fft.rfft(x, m)
    w = TWO_PI * np.arange(len(X)) / m
    y = np.fft.irfft(X * _resp(stages, sr, w), m)
    return y[:n]


def svf(x, fc, sr, q=0.7071, mode="lp"):
    """Per-sample TPT state-variable filter (fc may be an array). Slow: short SFX only."""
    xs = np.asarray(x, float).tolist()
    n = len(xs)
    k = 1.0 / q
    fcv = np.clip(np.broadcast_to(np.asarray(fc, float), (n,)), 5.0, 0.49 * sr)
    g = np.tan(np.pi * fcv / sr)
    a1v = 1.0 / (1.0 + g * (g + k))
    A1 = a1v.tolist()
    A2 = (g * a1v).tolist()
    A3 = (g * g * a1v).tolist()
    m = {"lp": 0, "bp": 1, "hp": 2}[mode]
    out = [0.0] * n
    ic1 = ic2 = 0.0
    for i in range(n):
        v0 = xs[i]
        v3 = v0 - ic2
        v1 = A1[i] * ic1 + A2[i] * v3
        v2 = ic2 + A2[i] * ic1 + A3[i] * v3
        ic1 = 2.0 * v1 - ic1
        ic2 = 2.0 * v2 - ic2
        out[i] = v2 if m == 0 else (k * v1 if m == 1 else v0 - k * v1 - v2)
    return np.array(out)


def morph_lp(x, sr, fc_lo, fc_hi, ctrl, q=0.7071, circular=True, steps=6):
    """Cheap time-varying low-pass for whole buffers: crossfade between static FFT low-passes
    on a log grid. ctrl in [0,1] per sample (0 -> fc_lo, 1 -> fc_hi)."""
    grid = np.geomspace(fc_lo, fc_hi, steps)
    ys = [filt(x, sr, [("lp", g, q)], circular) for g in grid]
    p = np.clip(ctrl, 0, 1) * (steps - 1)
    j = np.clip(p.astype(int), 0, steps - 2)
    w = p - j
    Y = np.stack(ys)
    ar = np.arange(len(x))
    return Y[j, ar] * (1 - w) + Y[j + 1, ar] * w


# =========================================================================== STFT tools
def _hann(N):
    return 0.5 - 0.5 * np.cos(TWO_PI * np.arange(N) / N)


def stft_noise(n, sr, magfn, rng, nfft=1024, hop=256, circular=False):
    """Synthesize noise with a time-varying magnitude spectrum magfn(t (T,1), f (1,F)) -> (T,F).
    circular=True: frames wrap around n (n must be a multiple of hop) -> exactly periodic."""
    if circular:
        assert n % hop == 0
        T = n // hop
    else:
        T = (n + nfft) // hop + 1
    F = nfft // 2 + 1
    t = ((np.arange(T) * hop + nfft / 2 - (0 if circular else nfft)) / sr)[:, None]
    if circular:
        t = t % (n / sr)
    f = np.fft.rfftfreq(nfft, 1.0 / sr)[None, :]
    M = np.broadcast_to(magfn(t, f), (T, F))
    Z = (rng.standard_normal((T, F)) + 1j * rng.standard_normal((T, F))) * M
    Z[:, 0] = 0.0
    fr = np.fft.irfft(Z, nfft, axis=1) * _hann(nfft)[None, :]
    R = nfft // hop
    if circular:
        out = np.zeros(n)
        for j in range(R):
            out += np.roll(fr[:, j * hop:(j + 1) * hop].reshape(-1), j * hop)
        return out
    out = np.zeros(T * hop + nfft)
    for j in range(R):
        out[j * hop:j * hop + T * hop] += fr[:, j * hop:(j + 1) * hop].reshape(-1)
    return out[nfft:nfft + n]


def stft_filter(x, sr, magfn, nfft=512, hop=128):
    """Filter a one-shot with a time-varying magnitude response magfn(t, f) (WOLA, Hann^2)."""
    n = len(x)
    xp = np.concatenate([np.zeros(nfft), x, np.zeros(2 * nfft)])
    T = (len(xp) - nfft) // hop + 1
    idx = np.arange(nfft)[None, :] + hop * np.arange(T)[:, None]
    w = _hann(nfft)
    X = np.fft.rfft(xp[idx] * w[None, :], axis=1)
    t = ((np.arange(T) * hop + nfft / 2 - nfft) / sr)[:, None]
    f = np.fft.rfftfreq(nfft, 1.0 / sr)[None, :]
    fr = np.fft.irfft(X * magfn(t, f), nfft, axis=1) * w[None, :]
    out = np.zeros(len(xp))
    R = nfft // hop
    for j in range(R):
        seg = fr[:, j * hop:(j + 1) * hop].reshape(-1)
        out[j * hop:j * hop + len(seg)] += seg[:len(out) - j * hop]
    return out[nfft:nfft + n] / (0.375 * R)


# =========================================================================== Karplus-Strong
def ks(freq, dur, sr, rng, t60=1.5, fd=2500.0, bright=0.7, pick=0.18, excite=None):
    """Karplus-Strong plucked string computed exactly in the frequency domain.

    The loop  Y = X / (1 - G(w) e^{-jwP})  uses an *ideal* fractional delay P = sr/freq (perfect
    tuning at any pitch) and a per-frequency loop gain G set from a decay law
    T60(f) = t60 / (1 + (f/fd)^2)  (highs die faster; fd = damping corner in Hz).
    The excitation is one period of noise, low-passed (`bright`) and comb-filtered at the pick
    position. Time aliasing of the infinite response is suppressed with an exponential window
    (evaluate on |z| = rho > 1, undo afterwards)."""
    n = ns(dur, sr)
    P = sr / freq
    N0 = max(2, int(round(P)))
    if excite is None:
        ex = rng.uniform(-1, 1, N0)
        a = min(max(1.0 - bright, 0.0), 0.97)
        if a > 0:
            E = np.fft.rfft(ex)
            w = TWO_PI * np.arange(len(E)) / N0
            ex = np.fft.irfft(E * (1 - a) / (1 - a * np.exp(-1j * w)), N0)
        d = max(1, int(pick * N0))
        ex = ex - np.roll(ex, d)
    else:
        ex = fit(np.asarray(excite, float), N0)
    ex = ex - ex.mean()
    ex /= (np.max(np.abs(ex)) + 1e-12)
    NF = 1 << int(math.ceil(math.log2(2 * n + N0 + 256)))
    rho = 10.0 ** (2.5 / NF)
    xr = np.zeros(NF)
    xr[:N0] = ex * rho ** (-np.arange(N0))
    X = np.fft.rfft(xr)
    k = np.arange(len(X))
    w = TWO_PI * k / NF
    f = k * sr / NF
    G = 10.0 ** (-3.0 * P * (1.0 + (f / fd) ** 2) / (sr * t60))
    # causal windowed-sinc fractional delay (16 taps, flat to ~0.4 sr) so no pre-echo can wrap
    Pi = int(math.floor(P))
    fr = P - Pi
    half = max(1, min(8, Pi))
    kk = np.arange(2 * half)
    x = kk - (half - 1 + fr)
    h = np.sinc(x) * (0.5 + 0.5 * np.cos(math.pi * np.clip(x / (half + 0.5), -1, 1)))
    h /= h.sum()
    Dl = np.zeros(len(w), complex)
    for j in range(2 * half):
        dj = Pi - (half - 1) + j
        Dl += h[j] * (rho ** (-dj)) * np.exp(-1j * w * dj)
    H = 1.0 / (1.0 - G * Dl)
    y = np.fft.irfft(X * H, NF)[:n] * rho ** np.arange(n)
    return y


def jawari(y, sr, f0, amount=0.6, th0=0.15, th1=0.55, k=10.0, hp_mult=1.5, os=4):
    """Jawari-style bridge buzz on a rendered string: the waveform is normalised by its own
    period-RMS envelope, passed through a smooth one-sided 'string wraps onto the bridge'
    compression whose knee drifts over the note (the evolving swirl), and the generated
    harmonics (high-passed, oversampled x4 against aliasing) are re-enveloped and added."""
    n = len(y)
    N = max(2, int(round(sr / f0)))
    c = np.concatenate([[0.0], np.cumsum(y * y)])
    i = np.arange(n)
    lo = np.clip(i - N // 2, 0, n)
    hi = np.clip(i + N - N // 2, 0, n)
    e = np.sqrt((c[hi] - c[lo]) / N) * math.sqrt(2.0)
    e = np.maximum(e, 1e-4 * (e.max() + 1e-12))
    u = y / e
    m = n + ns(0.02, sr)
    U = np.fft.rfft(u, m)
    Uu = np.zeros(m * os // 2 + 1, complex)
    Uu[:len(U)] = U
    uu = np.fft.irfft(Uu, m * os) * os
    tt = np.arange(m * os) / (m * os)
    th = th0 + (th1 - th0) * tt
    z = k * (uu - th)
    sp = np.where(z > 30, z, np.log1p(np.exp(np.minimum(z, 30)))) / k
    wv = -0.85 * sp
    W = np.fft.rfft(wv)[:len(U)] / os
    W[-1] = 0.0
    buzz = np.fft.irfft(W, m)[:n]
    buzz = filt(buzz, sr, [("hp", hp_mult * f0, 0.7071)], circular=False)
    buzz *= e
    return y + amount * buzz * (rms(y) / (rms(buzz) + 1e-12))


def warp_pitch(y, sr, semis):
    """Time-varying pitch shift by resampling (meend/glide on a rendered note).
    semis: per-output-sample pitch offset in semitones (array of len(y))."""
    r = 2.0 ** (np.asarray(semis, float) / 12.0)
    tau = np.concatenate([[0.0], np.cumsum(r[:-1])])
    return np.interp(tau, np.arange(len(y)), y, right=0.0)


# =========================================================================== reverb / delay / modulation
def make_ir(sr, rt60=1.5, predelay=0.015, rng=None, lf_ratio=1.15, hf_ratio=0.45, bright=1.0,
            early=8, length=None, build=0.012):
    """Synthetic room IR: Gaussian noise split in 3 bands that decay at different rates
    (highs die first), a diffuse build-up and a handful of early reflections; unit energy."""
    rng = rng if rng is not None else np.random.default_rng(1)
    length = rt60 * 1.1 if length is None else length
    n = ns(length, sr)
    t = tvec(n, sr)
    nz = rng.standard_normal(n)
    lo = band(nz, sr, hi=500.0)
    hi = band(nz, sr, lo=4000.0)
    mid = nz - lo - hi
    ir = (lo * 10.0 ** (-3 * t / (rt60 * lf_ratio)) + mid * 10.0 ** (-3 * t / rt60)
          + bright * hi * 10.0 ** (-3 * t / (rt60 * hf_ratio)))
    ir *= 1.0 - np.exp(-t / build)
    for _ in range(early):
        d = rng.uniform(0.004, 0.05)
        i = ns(d, sr)
        if i < n:
            ir[i] += rng.choice([-1.0, 1.0]) * rng.uniform(0.5, 1.4) * (1 - d / 0.07) * 4.0
    pd = ns(predelay, sr)
    ir = np.concatenate([np.zeros(pd), ir])[:n]
    ir *= np.clip((n - np.arange(n)) / (0.08 * n), 0, 1)
    return ir / math.sqrt(np.sum(ir ** 2) + 1e-12)


def conv(x, ir):
    """Linear FFT convolution, output length len(x)+len(ir)-1."""
    m = len(x) + len(ir) - 1
    nf = 1 << int(math.ceil(math.log2(m)))
    return np.fft.irfft(np.fft.rfft(x, nf) * np.fft.rfft(ir, nf), nf)[:m]


def circ_conv(x, ir_spec):
    """Circular convolution with a precomputed rfft(ir, len(x))."""
    return np.fft.irfft(np.fft.rfft(x) * ir_spec, len(x))


def echo(x, sr, delay, fb=0.35, wet=0.3, damp=4500.0, hp=180.0, circular=True, tail=0.0):
    """Feedback delay (wet only) in closed form: H = wet*E*F / (1 - fb*E*F), E = e^{-jwD},
    F = damping low-pass * high-pass. Exact steady state for loops; one-shots are padded."""
    n = len(x)
    m = n if circular else n + ns(tail, sr)
    X = np.fft.rfft(x, m)
    w = TWO_PI * np.arange(len(X)) / m
    D = int(round(delay * sr))
    E = np.exp(-1j * w * D)
    F = _resp([("lp1", damp), ("hp1", hp)], sr, w)
    y = np.fft.irfft(X * (wet * E * F / (1.0 - fb * E * F)), m)
    return y if not circular else y[:n]


def chorus(x, sr, rate=0.6, depth_ms=2.0, base_ms=11.0, voices=2, mix=0.45, circular=True):
    """Modulated-delay chorus (linear interpolation). LFO rates snap to the loop when circular."""
    n = len(x)
    t = np.arange(n)
    acc = np.zeros(n)
    for v in range(voices):
        r = rate * (1.0 + 0.23 * v)
        if circular:
            r = snap_rate(r, n, sr)
        d = (base_ms + depth_ms * np.sin(TWO_PI * r * t / sr + v * 2.1)) * sr / 1000.0
        pos = t - d
        if circular:
            pos %= n
            i0 = pos.astype(np.int64)
            f = pos - i0
            acc += x[i0] * (1 - f) + x[(i0 + 1) % n] * f
        else:
            acc += np.interp(pos, t, x, left=0.0)
    return (1.0 - mix) * x + mix * acc / voices


def sat(x, drive=2.0, os=4, asym=0.0, circular=True, pad=0.05, sr=22050):
    """Oversampled tanh saturation (alias-suppressed); small-signal gain ~1."""
    n = len(x)
    m = n if circular else n + ns(pad, sr)
    X = np.fft.rfft(x, m)
    Xu = np.zeros(m * os // 2 + 1, complex)
    Xu[:len(X)] = X
    xu = np.fft.irfft(Xu, m * os) * os
    yu = (np.tanh(drive * (xu + asym)) - math.tanh(drive * asym)) / drive
    Y = np.fft.rfft(yu)[:len(X)] / os
    Y[-1] = 0.0
    return np.fft.irfft(Y, m)[:n]


# =========================================================================== dynamics
def sliding_min(x, w):
    """min(x[i:i+w]) for i in 0..n-w (van Herk / Gil-Werman, O(n))."""
    n = len(x)
    if w <= 1:
        return x.copy()
    m = -(-n // w) * w
    xp = np.full(m, np.inf)
    xp[:n] = x
    b = xp.reshape(-1, w)
    g = np.minimum.accumulate(b, axis=1).ravel()
    h = np.minimum.accumulate(b[:, ::-1], axis=1)[:, ::-1].ravel()
    return np.minimum(h[:n - w + 1], g[w - 1:n])


def limiter_gain(x, sr, ceiling, look=0.004, hold=0.04, circular=True):
    """Look-ahead brick-wall gain curve g with |x*g| <= ceiling guaranteed sample-wise.
    h = sliding min of the required gain over [t-hold, t+look]; g = box average of h over
    [t-look, t+look] (smooth attack/release ramps, still <= the requirement)."""
    n = len(x)
    r = np.minimum(1.0, ceiling / np.maximum(np.abs(x), 1e-12))
    wa = max(1, ns(look, sr))
    wr = max(wa, ns(hold, sr))
    if circular:
        rp = np.concatenate([r[n - wr:], r, r[:wa]])
    else:
        rp = np.concatenate([np.ones(wr), r, np.ones(wa)])
    h = sliding_min(rp, wr + wa + 1)
    if circular:
        hp = np.concatenate([h[n - wa:], h, h[:wa]])
    else:
        hp = np.concatenate([np.full(wa, h[0]), h, np.full(wa, h[-1])])
    c = np.concatenate([[0.0], np.cumsum(hp)])
    return (c[2 * wa + 1:] - c[:-2 * wa - 1]) / (2 * wa + 1)


def soft_knee(x, thresh, ceiling):
    """Memoryless soft clipper: identity below thresh, tanh knee approaching ceiling above."""
    a = np.abs(x)
    span = ceiling - thresh
    over = np.maximum(a - thresh, 0.0)
    y = np.where(a > thresh, thresh + span * np.tanh(over / span), a)
    return np.sign(x) * y


# =========================================================================== loudness (BS.1770-style)
def lufs(x, sr, circular=True):
    """Integrated loudness: K-weighting (RBJ high-shelf +4 dB @1.5 kHz, HP 38 Hz Q .5) applied via
    its frequency response, 400 ms blocks / 75 % overlap, -70 LUFS absolute + -10 LU relative gate."""
    y = filt(x, sr, [("highshelf", 1500.0, 0.7071, 4.0), ("hp", 38.0, 0.5)], circular=circular)
    B = ns(0.4, sr)
    H = ns(0.1, sr)
    if circular:
        y = np.concatenate([y, y[:B]])
        nb = len(x) // H
    else:
        nb = max(1, (len(y) - B) // H + 1)
    c = np.concatenate([[0.0], np.cumsum(y * y)])
    st = np.arange(nb) * H
    z = (c[np.minimum(st + B, len(y))] - c[st]) / B
    lk = -0.691 + 10 * np.log10(np.maximum(z, 1e-20))
    z1 = z[lk > -70.0]
    if len(z1) == 0:
        return -99.0
    rel = -0.691 + 10 * math.log10(np.mean(z1)) - 10.0
    z2 = z[(lk > -70.0) & (lk > rel)]
    return -0.691 + 10 * math.log10(np.mean(z2) + 1e-20)


# =========================================================================== WAV I/O
def quantize(x, seed=None):
    """Float -> int16 with optional deterministic TPDF dither (+-1 LSB)."""
    x = np.asarray(x, float)
    if not np.all(np.isfinite(x)):
        raise ValueError("non-finite samples")
    y = x * 32767.0
    if seed is not None:
        r = np.random.default_rng(seed)
        y = y + (r.random(len(y)) - r.random(len(y)))
    return np.clip(np.round(y), -32768, 32767).astype("<i2")


def write_wav(path, x, sr, seed=None, q=None):
    q = quantize(x, seed) if q is None else q
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(q.tobytes())
    return q


def read_wav(path):
    """Returns (float array in [-1,1), sr, int16 array). Mono only."""
    with wave.open(path, "rb") as w:
        ch, sr, sw = w.getnchannels(), w.getframerate(), w.getsampwidth()
        raw = w.readframes(w.getnframes())
    if sw != 2:
        raise ValueError("expected 16-bit PCM")
    a = np.frombuffer(raw, dtype="<i2")
    if ch != 1:
        a = a.reshape(-1, ch)[:, 0]
    return a.astype(float) / 32768.0, sr, a
