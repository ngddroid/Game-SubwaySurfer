"""amb.py - Monsoon Market ambience beds (22.05 kHz mono, 8 s seamless loops, RMS -26 dBFS).

Every layer is generated *periodically* over exactly 8 s: noise beds are FFT/STFT-synthesised
on a circular frame grid, modulation curves contain whole cycles only, and discrete events
(drops, chirps, bells, thunder) are placed with wrap-around so their tails continue from the
loop start. The loop point is therefore continuous by construction - equivalent to a perfect
crossfade of an infinitely long render - and no seam smoothing is needed.
"""
import math

import numpy as np

import dsp as D

SR = 22050
DUR = 8.0
L = int(DUR * SR)  # 176400 = 784 * 225
HOP = 225
NFFT = 900
TARGET_RMS_DB = -26.0


def t_(n):
    return D.tvec(n, SR)


def bed(magfn, seed):
    """Circular STFT noise with magnitude magfn(t, f)."""
    y = D.stft_noise(L, SR, magfn, D.rng_for("amb", seed), NFFT, HOP, circular=True)
    return y / (D.rms(y) + 1e-12)


def curve(rate, seed, lo=0.0, hi=1.0):
    """Smooth periodic random control curve (whole cycles over the loop)."""
    return D.smooth_rand(L, SR, rate, D.rng_for("ambcurve", seed), lo, hi, circular=True)


def curve_t(c, t):
    """Sample a per-sample curve at STFT frame times t (T,1) -> (T,1)."""
    idx = (np.asarray(t)[:, 0] * SR).astype(int) % L
    return c[idx][:, None]


def put(buf, sig, t0, gain=1.0):
    D.place(buf, sig, int(round(t0 * SR)) % L, gain, wrap=True)


def lowshelf_tilt(f, slope_db_oct, f0=500.0):
    return (np.maximum(f, 20.0) / f0) ** (slope_db_oct / 6.02)


# =========================================================================== layers
def rain(seed, density=1.0, drops_per_s=150, heavy=False):
    """Rain: broadband hiss with slow intensity drift + individual droplet ticks."""
    inten = curve(0.4, seed + "i", 0.8, 1.15)

    def mag(t, f):
        sh = D.bp_mag(f, 3500.0 if not heavy else 2500.0, 0.35) + (0.6 if heavy else 0.25) * D.bp_mag(f, 700.0, 0.5)
        return sh * curve_t(inten, t) * (f > 60)
    y = bed(mag, seed + "bed")
    rng = D.rng_for("drops", seed)
    drops = np.zeros(L)
    k = int(drops_per_s * DUR)
    for _ in range(k):
        f = rng.uniform(1800, 6500)
        dn = int(rng.uniform(0.003, 0.012) * SR)
        tt = np.arange(dn) / SR
        d = np.sin(D.TWO_PI * f * (1 + 0.3 * tt / tt[-1]) * tt) * np.exp(-tt / (tt[-1] / 4))
        put(drops, d, rng.uniform(0, DUR), rng.lognormal(-1.2, 0.6))
    drops = drops / (D.rms(drops) + 1e-12)
    return density * (y + (0.35 if not heavy else 0.25) * drops)


def murmur(seed, grains_per_s=40, lo=250.0, hi=1800.0, swell=None, lp=2600.0):
    """Non-verbal crowd texture: overlapping band-passed noise bursts at random centres."""
    rng = D.rng_for("murmur", seed)
    centres = np.geomspace(lo, hi, 8)
    banks = [D.noise(L, rng, 0.0, c / 1.5, c * 1.5, 2, SR) for c in centres]
    envs = [np.zeros(L) for _ in centres]
    k = int(grains_per_s * DUR)
    for _ in range(k):
        b = int(rng.integers(0, len(centres)))
        gl = rng.uniform(0.12, 0.45)
        gn = int(gl * SR)
        w = np.sin(np.pi * np.arange(gn) / gn) ** 2 * rng.lognormal(-0.3, 0.5)
        t0 = rng.uniform(0, DUR)
        if swell is not None:
            w = w * (1.0 + swell(t0))
        put(envs[b], w, t0)
    y = sum(bk * e for bk, e in zip(banks, envs))
    y = D.filt(y, SR, [("lp", lp, 0.7071), ("hp", 120.0, 0.7071)])
    return y / (D.rms(y) + 1e-12)


def wind(seed, centre=450.0, q=0.6, gust_rate=0.25, whistle=0.0, depth=0.6):
    gust = curve(gust_rate, seed + "g", 1.0 - depth, 1.0)
    wcen = curve(0.15, seed + "w", 0.8, 1.25)

    def mag(t, f):
        g = curve_t(gust, t)
        m = D.bp_mag(f, centre * (0.8 + 0.4 * g), q) * g
        if whistle:
            m = m + whistle * g ** 2 * D.bp_mag(f, 1100.0 * curve_t(wcen, t), 8.0)
        return m * (f > 40)
    return bed(mag, seed + "bed")


def river(seed):
    """River flow: mid-band rush whose spectrum shimmers (gurgle) + small bubble chirps."""
    rng = D.rng_for("river", seed)
    Tg = L // HOP
    field = rng.standard_normal((Tg // 4 + 2, 40))

    def mag(t, f):
        ti = (np.asarray(t)[:, 0] * SR / HOP / 4.0) % (Tg // 4)
        i0 = ti.astype(int)
        fr = (ti - i0)[:, None]
        nf = f.shape[1]
        fi = np.linspace(0, 39, nf)
        g0 = np.array([np.interp(fi, np.arange(40), field[i]) for i in i0])
        g1 = np.array([np.interp(fi, np.arange(40), field[(i + 1) % (Tg // 4)]) for i in i0])
        g = g0 * (1 - fr) + g1 * fr
        base = D.bp_mag(f, 650.0, 0.45) * lowshelf_tilt(f, -1.0)
        return base * np.exp(0.35 * g) * (f > 50)
    y = bed(mag, seed + "bed")
    bub = np.zeros(L)
    for _ in range(int(14 * DUR)):
        f0 = rng.uniform(300, 1100)
        dn = int(rng.uniform(0.02, 0.06) * SR)
        tt = np.arange(dn) / SR
        b = np.sin(D.TWO_PI * np.cumsum(f0 * (1 + 2.5 * tt / tt[-1])) / SR) * np.exp(-tt / (tt[-1] / 3)) * np.sin(np.pi * tt / tt[-1])
        put(bub, b, rng.uniform(0, DUR), rng.uniform(0.3, 1.0))
    return y + 0.12 * bub / (D.rms(bub) + 1e-12)


def crickets(seed):
    rng = D.rng_for("crickets", seed)
    y = np.zeros(L)
    for c, (fc, rate, period, gain) in enumerate(((4300.0, 28.0, 0.62, 1.0), (4850.0, 33.0, 0.85, 0.7),
                                                   (5400.0, 25.0, 0.5, 0.45))):
        pulses = int(rng.integers(3, 5))
        cn = int((pulses / rate + 0.03) * SR)
        tt = np.arange(cn) / SR
        gate = np.zeros(cn)
        for p in range(pulses):
            a = p / rate
            g = np.clip((tt - a) / 0.012, 0, 1) * np.clip((a + 0.6 / rate - tt) / 0.008, 0, 1)
            gate = np.maximum(gate, np.sin(0.5 * np.pi * g) ** 2)
        chirp = np.sin(D.TWO_PI * fc * tt) * gate + 0.25 * np.sin(D.TWO_PI * 2 * fc * tt) * gate
        k = int(round(DUR / period))
        per = DUR / k
        off = rng.uniform(0, per)
        for i in range(k):
            put(y, chirp * rng.uniform(0.7, 1.0), off + i * per + rng.uniform(-0.02, 0.02), gain)
    return D.filt(y, SR, [("lp", 7000.0, 0.7)]) / (D.rms(y) + 1e-12)


def birds(seed):
    rng = D.rng_for("birds", seed)
    y = np.zeros(L)
    songs = [(0.4, 0), (1.9, 1), (3.1, 0), (4.6, 1), (5.7, 0), (6.9, 1)]
    for t0, sp in songs:
        tcur = t0 + rng.uniform(-0.15, 0.15)
        for k in range(int(rng.integers(3, 7))):
            d = rng.uniform(0.04, 0.11) if sp == 0 else rng.uniform(0.06, 0.16)
            dn = int(d * SR)
            tt = np.arange(dn) / SR
            u = tt / d
            if sp == 0:  # quick up-sweeping tweets
                f = rng.uniform(2800, 3600) * (1 + 0.5 * u)
            else:  # down-slurred whistles with trill
                f = rng.uniform(3600, 4600) * (1 - 0.3 * u) * (1 + 0.04 * np.sin(D.TWO_PI * 45 * tt))
            ch = np.sin(D.TWO_PI * np.cumsum(f) / SR) * np.sin(np.pi * u) ** 1.5
            put(y, ch, tcur, rng.uniform(0.5, 1.0) * (1.0 if sp == 0 else 0.7))
            tcur += d + rng.uniform(0.03, 0.09)
    ir = D.make_ir(SR, 0.9, 0.02, D.rng_for("birdir"), bright=0.6)
    wet = D.circ_conv(y, np.fft.rfft(ir, L))
    y = y + 0.4 * wet * D.rms(y) / (D.rms(wet) + 1e-12)
    return y / (D.rms(y) + 1e-12)


def far_bell(times, seed, f=523.25):
    n = int(3.6 * SR)
    tt = np.arange(n) / SR
    rat = [0.5, 1.0, 1.19, 1.5, 2.0, 2.52, 3.0]
    amp = [0.5, 1.0, 0.4, 0.35, 0.4, 0.2, 0.12]
    dec = [3.4, 3.0, 2.0, 1.6, 1.2, 0.8, 0.6]
    b = D.modal(n, SR, [f * r for r in rat], amp, dec, D.rng_for("bellamb", seed), attack=0.004)
    b *= np.clip((3.6 - tt) / 0.4, 0, 1)
    y = np.zeros(L)
    for t0 in times:
        put(y, b, t0)
    y = D.filt(y, SR, [("lp", 2200.0, 0.7)])
    ir = D.make_ir(SR, 2.2, 0.05, D.rng_for("bellir"), bright=0.5)
    wet = D.circ_conv(y, np.fft.rfft(ir, L))
    return 0.5 * y + wet * D.rms(y) / (D.rms(wet) + 1e-12)


def thunder(t0, seed, length=4.5):
    rng = D.rng_for("thunder", seed)
    n = int(length * SR)
    tt = np.arange(n) / SR
    rum = D.noise(n, rng, -6.0, 20.0, 160.0, 2, SR)
    roll = D.smooth_rand(n, SR, 3.0, rng, 0.3, 1.0)
    env = np.clip(tt / 0.5, 0, 1) ** 1.5 * np.exp(-np.clip(tt - 0.5, 0, None) / 1.3) * np.clip((length - tt) / 0.5, 0, 1)
    crack = D.noise(n, rng, -3.0, 150.0, 900.0, 2, SR) * np.exp(-np.clip(tt - 0.35, 0, None) / 0.25) * (tt > 0.3) * np.clip((tt - 0.3) / 0.05, 0, 1)
    y = rum * roll * env + 0.15 * crack
    out = np.zeros(L)
    put(out, y, t0)
    return out


def hum(f0=55.0, seed="h"):
    t = t_(L)
    ff = D.snap_rate(f0, L, SR)
    return sum(a * np.sin(D.TWO_PI * k * ff * t) for k, a in ((1, 1.0), (2, 0.5), (3, 0.2)))


# =========================================================================== worlds
def amb_spice():
    return 0.75 * rain("spice", 1.0, 120) + 0.5 * murmur("spice", 45, 260.0, 1700.0, lp=2400.0) \
        + 0.15 * wind("spicew", 380.0, 0.6, 0.2, 0.0, 0.4)


def amb_lantern():
    m = murmur("lantern", 30, 220.0, 1200.0, lp=1300.0)
    return 0.55 * crickets("lantern") + 0.3 * m + 0.12 * wind("lanternw", 300.0, 0.7, 0.15, 0.0, 0.3)


def amb_ghats():
    return 0.8 * rain("ghats", 1.0, 320, heavy=True) + 0.65 * river("ghats")


def amb_kites():
    sw = lambda t0: 1.6 * math.exp(-((t0 - 4.6) / 1.1) ** 2)
    c = murmur("kites", 55, 300.0, 2400.0, swell=sw, lp=2800.0)
    return 0.7 * wind("kitesw", 520.0, 0.55, 0.3, 0.0, 0.55) + 0.45 * c


def amb_temple():
    b = birds("temple")
    air = wind("templew", 600.0, 0.5, 0.15, 0.0, 0.3)
    bell = far_bell((1.1, 5.1), "temple")
    return 0.45 * b + 0.25 * air + 0.25 * bell / (D.rms(bell) + 1e-12)


def amb_storm():
    th = thunder(2.4, "storm")
    th2 = thunder(6.6, "storm2", 3.5) * 0.5
    return 0.8 * rain("storm", 1.0, 380, heavy=True) + 0.35 * wind("stormw", 420.0, 0.5, 0.35, 0.3, 0.7) \
        + 1.6 * (th + th2) / (D.rms(th + th2) + 1e-12) * 0.35


AMB = {"spice": amb_spice, "lantern": amb_lantern, "ghats": amb_ghats, "kites": amb_kites, "temple": amb_temple,
       "storm": amb_storm}


def render(name):
    y = AMB[name]()
    y = D.filt(y, SR, [("hp", 30.0, 0.7071)])  # circular: keeps the loop seamless
    y = y - y.mean()
    y *= D.db2lin(TARGET_RMS_DB) / (D.rms(y) + 1e-12)
    pk = D.peak(y)
    if pk > D.db2lin(-1.5):  # rare (thunder); soft-limit peaks circularly rather than lowering the bed
        y *= D.limiter_gain(y, SR, D.db2lin(-1.5), circular=True)
    return y
