"""sfx.py - Comet Couriers sound effects (32 kHz mono, every sound synthesised from scratch).

Each recipe returns a float array; finish() then removes DC/rumble (zero-padded IIR high-pass),
applies click-free raised-cosine edges and normalises to a per-sound peak target (<= -1 dBFS;
frequent and UI sounds sit lower so the mix stays comfortable).
"""
import math

import numpy as np

import dsp as D

SR = 32000
PENTA = [84, 86, 88, 91, 93, 96, 98, 100]  # C major pentatonic ladder C6 .. E7 (coin_0 .. coin_7)


# =========================================================================== building blocks
def n_(d):
    return D.ns(d, SR)


def t_(n):
    return D.tvec(n, SR)


def shape(n, att=0.3, rel_pow=1.5):
    """Normalised swell: sin^2 rise over `att` of the length, then a power-law fall to 0."""
    u = np.arange(n) / max(n - 1, 1)
    up = np.sin(0.5 * math.pi * np.clip(u / max(att, 1e-6), 0, 1)) ** 2
    down = np.clip(1.0 - (u - att) / max(1.0 - att, 1e-6), 0, 1) ** rel_pow
    return np.where(u < att, up, down)


def whoosh(dur, fc0, fc1, q=1.4, seed="w", att=0.35, rel_pow=1.6, tilt=0.0, curve=1.0):
    """Band-pass noise sweep (STFT-synthesised, time-varying centre frequency)."""
    n = n_(dur)
    rng = D.rng_for("whoosh", seed)

    def mag(t, f):
        u = np.clip(t / dur, 0, 1) ** curve
        fc = fc0 * (fc1 / fc0) ** u
        return D.bp_mag(f, fc, q) * (np.maximum(f, 50.0) / 1000.0) ** (tilt / 6.02)

    y = D.stft_noise(n, SR, mag, rng, nfft=512, hop=128)
    return y / (D.rms(y) + 1e-12) * shape(n, att, rel_pow)


def tone(freq, n, kind="sine", fc=None, q=0.8, pw=0.5, ph0=0.0):
    if kind == "sine":
        return D.sine(freq, n, SR, ph0)
    if kind == "saw":
        y = D.saw_blep(freq, n, SR, ph0)
    elif kind == "square":
        y = D.square_blep(freq, n, SR, pw, ph0)
    else:
        raise ValueError(kind)
    return D.filt(y, SR, [("lp", fc, q)], circular=False) if fc else y


def bell(f, dur, vel=1.0, t60=0.6, bright=1.0, seed=0):
    """Bright struck bell/chime: inharmonic modes + short FM 'tink'."""
    n = n_(dur)
    t = t_(n)
    rat = [1.0, 2.0, 2.76, 4.07, 5.4]
    amp = [1.0, 0.45 * bright, 0.3 * bright, 0.15 * bright, 0.07 * bright]
    dec = [t60, t60 * 0.6, t60 * 0.35, t60 * 0.2, t60 * 0.12]
    y = D.modal(n, SR, [f * r for r in rat], amp, dec, D.rng_for("bell", f, seed))
    y += 0.2 * bright * D.fm(f, 3.5, 1.5 * np.exp(-t / 0.012), n, SR) * np.exp(-t / 0.03)
    return vel * y


def coin_tone(f, dur=0.18, seed=0):
    n = n_(dur)
    t = t_(n)
    ff = f * 2.0 ** (-0.5 * np.exp(-t / 0.006) / 12.0)  # tiny upward 'glint'
    ph = D.phase(ff, n, SR)
    y = (np.sin(D.TWO_PI * ph) * 10 ** (-3 * t / 0.2) + 0.45 * np.sin(D.TWO_PI * 2.0 * ph + 0.3) * 10 ** (-3 * t / 0.11)
         + 0.18 * np.sin(D.TWO_PI * 3.0 * ph + 1.1) * 10 ** (-3 * t / 0.07)
         + 0.08 * np.sin(D.TWO_PI * 4.2 * ph + 2.0) * 10 ** (-3 * t / 0.04))
    y += 0.25 * D.fm(f, 4.0, 1.2 * np.exp(-t / 0.008), n, SR) * np.exp(-t / 0.02)
    rng = D.rng_for("coinclick", f, seed)
    y += 0.15 * D.band(rng.standard_normal(n), SR, 6000.0, None) * np.exp(-t / 0.0015)
    return y * np.clip(t / 0.0006, 0, 1)


def brass(f, dur, vel=0.9, seed=0, rel=0.12):
    """FM brass: 1:1 FM whose index follows the amplitude envelope (brassy 'blat'), 2 voices."""
    n = n_(dur + rel)
    t = t_(n)
    env = D.adsr(n, SR, a=0.03, d=0.2, s=0.8, r=rel, gate=dur)
    scoop = 2.0 ** (-30.0 * np.exp(-t / 0.025) / 1200.0) * D.vibrato(n, SR, 5.5, 9.0, 0.15, 0.2)
    rng = D.rng_for("brass", f, seed)
    y = np.zeros(n)
    for dc in (-6.0, 6.0):
        y += D.fm(f * 2 ** (dc / 1200.0) * scoop, 1.0, env * (1.0 + 2.4 * vel), n, SR, rng.random())
    y = D.filt(y * env, SR, [("lp", 3800.0, 0.7)], circular=False)
    return 0.5 * vel * y


def wood(f, dur=0.08, seed=0):
    n = n_(dur)
    t = t_(n)
    rng = D.rng_for("wood", f, seed)
    y = D.modal(n, SR, [f, f * 1.62, f * 2.83], [1.0, 0.4, 0.15], [0.05, 0.03, 0.015], rng)
    y += 0.3 * D.band(rng.standard_normal(n), SR, 1500.0, 7000.0) * np.exp(-t / 0.0015)
    return y


def verb(y, rt60=0.8, mix=0.25, seed="v", predelay=0.01, bright=0.8):
    ir = D.make_ir(SR, rt60, predelay, D.rng_for("sfxir", seed, rt60), bright=bright)
    w = D.conv(y, ir)[:len(y)]
    return (1 - mix) * y + mix * w * (D.rms(y) / (D.rms(w) + 1e-12))


def at(buf, sig, t0, gain=1.0):
    D.place(buf, sig, n_(t0), gain)
    return buf


def thump(dur, f0, f1, tau, t60, noise_lp=900.0, nz=0.4, seed=0, drive=1.3):
    n = n_(dur)
    t = t_(n)
    f = f1 + (f0 - f1) * np.exp(-t / tau)
    y = np.sin(D.TWO_PI * D.phase(f, n, SR)) * 10 ** (-3 * t / t60)
    rng = D.rng_for("thump", f0, seed)
    y += nz * D.band(rng.standard_normal(n), SR, None, noise_lp) * np.exp(-t / 0.02)
    return np.tanh(drive * y * np.clip(t / 0.0008, 0, 1)) / drive


# =========================================================================== recipes
def swipe(k):
    p = {1: (900.0, 3300.0, 1.5, 0.0), 2: (1150.0, 4200.0, 2.0, 0.5), 3: (800.0, 2700.0, 1.2, -0.5)}[k]
    y = whoosh(0.15, p[0], p[1], p[2], "swipe%d" % k, att=0.4, rel_pow=1.4, tilt=p[3])
    n = len(y)
    body = whoosh(0.15, 280.0, 560.0, 1.0, "swipebody%d" % k, att=0.3) * 0.25
    return y + body + (0.08 * tone(np.linspace(1200, 2400, n) * (1 + 0.1 * k), n) * shape(n, 0.3) if k == 3 else 0.0)


def jump():
    n = n_(0.25)
    t = t_(n)
    f = 260.0 * (3.0 ** np.clip(t / 0.16, 0, 1)) * (1 + 0.06 * np.sin(D.TWO_PI * 13 * t) * np.exp(-t / 0.08))
    sp = (tone(f, n) + 0.3 * tone(2 * f, n)) * D.env_exp(n, SR, 0.006, 0.22)
    return 0.7 * sp + 0.6 * whoosh(0.25, 700.0, 3600.0, 1.3, "jump", att=0.45, rel_pow=1.3)


def land_soft():
    y = thump(0.12, 150.0, 60.0, 0.015, 0.09, 700.0, 0.35)
    n = len(y)
    return y + 0.2 * whoosh(0.12, 900.0, 500.0, 0.8, "landsoft", att=0.05, rel_pow=2.0)[:n]


def land_hard():
    y = thump(0.25, 120.0, 42.0, 0.02, 0.17, 1200.0, 0.55, drive=1.8)
    rng = D.rng_for("rattle")
    for i in range(7):
        t0 = 0.03 + 0.11 * rng.random()
        f = rng.uniform(2000, 5200)
        at(y, D.modal(n_(0.05), SR, [f, f * 1.47], [1.0, 0.5], [0.03, 0.02], rng), t0, 0.06 * rng.uniform(0.5, 1))
    return y


def roll():
    n = n_(0.35)
    t = t_(n)
    rng = D.rng_for("roll")

    def mag(tt, f):
        fc = 1500.0 * 2.0 ** (0.8 * np.sin(D.TWO_PI * 7.5 * tt))
        return D.bp_mag(f, fc, 1.2)
    y = D.stft_noise(n, SR, mag, rng, 512, 128)
    am = 0.55 + 0.45 * np.sin(D.TWO_PI * 8.5 * t - 1.2) ** 2
    y = y / (D.rms(y) + 1e-12) * am * shape(n, 0.2, 1.3)
    return y + 0.25 * thump(0.35, 110.0, 70.0, 0.03, 0.15, 500.0, 0.2) * 0.5


def dive():
    n = n_(0.2)
    y = whoosh(0.2, 4200.0, 650.0, 1.4, "dive", att=0.2, rel_pow=1.5)
    f = np.geomspace(950.0, 300.0, n)
    return y + 0.25 * tone(f, n) * shape(n, 0.15, 1.5)


def coin(k):
    return coin_tone(D.midi_hz(PENTA[k]), 0.18, k)


def gem():
    n = n_(0.6)
    t = t_(n)
    f = D.midi_hz(93)
    y = D.modal(n, SR, [f * r for r in (1.0, 2.32, 4.25, 6.63)], [1.0, 0.5, 0.3, 0.15], [0.5, 0.3, 0.18, 0.1],
                D.rng_for("gem"))
    for i, m in enumerate((93, 97, 100, 105)):
        at(y, bell(D.midi_hz(m), 0.45, 0.55, 0.35, 1.0, i), 0.04 + 0.055 * i)
    rng = D.rng_for("gemsparkle")
    sp = D.band(rng.standard_normal(n), SR, 7000.0, 13000.0)
    grains = (rng.random(n) < 0.004).astype(float)
    grains = D.filt(grains, SR, [("lp", 300.0, 0.7)], circular=False)
    y += 0.5 * sp / (D.rms(sp) + 1e-9) * np.abs(grains) / (np.max(np.abs(grains)) + 1e-9) * np.exp(-t / 0.25) * 0.3
    return verb(y, 0.9, 0.25, "gem")


def power_magnet():
    n = n_(0.6)
    t = t_(n)
    hum = D.va(110.0 * (1 + 0.02 * np.sin(D.TWO_PI * 6 * t)), n, SR, "saw", fc=1400.0, q=1.2)
    hum *= 0.6 + 0.4 * np.sin(D.TWO_PI * 14.0 * t) ** 2
    fc_ = 380.0 * 4.0 ** np.clip(t / 0.35, 0, 1)
    zap = D.fm(fc_, 1.5, 3.0 * np.exp(-t / 0.2) + 0.5, n, SR)
    y = 0.5 * hum + 0.45 * zap * np.exp(-t / 0.3)
    y *= D.adsr(n, SR, 0.02, 0.2, 0.7, 0.2, 0.4)
    return verb(y, 0.6, 0.2, "magnet")


def power_glider():
    n = n_(0.6)
    t = t_(n)
    w = whoosh(0.6, 600.0, 2600.0, 1.6, "glider", att=0.5, rel_pow=1.2)
    flutter = 0.55 + 0.45 * np.sin(D.TWO_PI * 22.0 * t) ** 2
    f = 700.0 * 2.0 ** (np.clip(t / 0.45, 0, 1)) * D.vibrato(n, SR, 7.0, 25.0)
    wh = tone(f, n) * shape(n, 0.5, 1.2)
    return 0.8 * w * flutter + 0.25 * wh


def power_dash():
    n = n_(0.6)
    t = t_(n)
    rng = D.rng_for("dash")
    ign = thump(0.12, 200.0, 55.0, 0.02, 0.08, 1500.0, 0.6, drive=2.0)

    def mag(tt, f):
        fc = 400.0 * 12.0 ** np.clip(tt / 0.18, 0, 1) * np.clip(1.0 - (tt - 0.25) / 0.6, 0.25, 1)
        return 1.0 / np.sqrt(1.0 + (f / fc) ** 4) * (f > 40)
    roar = D.stft_noise(n, SR, mag, rng, 512, 128)
    roar = roar / (D.rms(roar) + 1e-9) * shape(n, 0.08, 1.6)
    f = 120.0 * 5.0 ** np.clip(t / 0.25, 0, 1)
    rise = tone(f, n, "saw", fc=2500.0) * shape(n, 0.3, 1.8)
    y = np.zeros(n)
    at(y, ign, 0.0, 0.9)
    y += 0.55 * roar + 0.25 * rise
    return np.tanh(1.4 * y) / 1.4


def power_double():
    n = n_(0.6)
    y = np.zeros(n)
    at(y, bell(D.midi_hz(91), 0.55, 1.0, 0.45, 1.0, 1), 0.0)
    at(y, bell(D.midi_hz(98), 0.42, 1.0, 0.4, 1.0, 2), 0.16)
    rng = D.rng_for("double")
    t = t_(n)
    sp = D.band(rng.standard_normal(n), SR, 6000.0, 12000.0) * (np.exp(-t / 0.06) + 0.6 * np.exp(-np.clip(t - 0.16, 0, None) / 0.06) * (t > 0.16))
    y += 0.12 * sp / (D.rms(sp) + 1e-9)
    return verb(y, 0.8, 0.22, "double")


def power_time():
    n = n_(0.6)
    t = t_(n)
    y = np.zeros(n)
    for i, (t0, f) in enumerate(((0.0, 2400.0), (0.09, 2000.0), (0.2, 1650.0), (0.33, 1350.0), (0.48, 1100.0))):
        at(y, wood(f, 0.09, i), t0, 0.9 - 0.1 * i)
    rate = 9.0 * np.exp(-t / 0.35) + 2.0
    lfo = np.sin(D.TWO_PI * np.cumsum(rate) / SR)
    f = 620.0 * 2.0 ** (-np.clip(t / 0.55, 0, 1)) * 2.0 ** (40.0 * lfo / 1200.0)
    warp = (tone(f, n) + 0.3 * tone(2.01 * f, n)) * shape(n, 0.15, 1.2)
    y = y + 0.35 * warp
    return verb(y, 0.7, 0.25, "time")


def power_end():
    n = n_(0.4)
    y = np.zeros(n)
    for i, m in enumerate((88, 84, 79)):
        nn = n_(0.13)
        tt = t_(nn)
        b = tone(D.midi_hz(m), nn, "square", fc=3500.0, pw=0.35) * D.env_exp(nn, SR, 0.003, 0.12)
        at(y, b, 0.1 * i, 0.8 - 0.15 * i)
    t = t_(n)
    sw = tone(np.geomspace(700.0, 180.0, n), n) * np.clip((t - 0.2) / 0.05, 0, 1) * np.exp(-np.clip(t - 0.2, 0, None) / 0.07)
    return y + 0.3 * sw


def shave():
    n = n_(0.3)
    t = t_(n)
    fw = whoosh(0.07, 1500.0, 7500.0, 1.3, "shave", att=0.6, rel_pow=1.2)
    y = np.zeros(n)
    at(y, fw, 0.0)
    rng = D.rng_for("shimmer")
    sh = np.zeros(n)
    for f in (5200.0, 6300.0, 7400.0, 8900.0):
        sh += np.sin(D.TWO_PI * f * t + rng.random() * 6)
    sh *= (0.5 + 0.5 * np.sin(D.TWO_PI * 28.0 * t)) * np.clip((t - 0.04) / 0.02, 0, 1) * np.exp(-np.clip(t - 0.04, 0, None) / 0.08)
    return y + 0.12 * sh


def comet():
    n = n_(1.2)
    t = t_(n)
    rng = D.rng_for("comet")

    def mag(tt, f):
        u = np.clip(tt / 0.9, 0, 1)
        fc = 300.0 * 20.0 ** (u ** 1.3)
        return D.bp_mag(f, fc, 1.1)
    w = D.stft_noise(n, SR, mag, rng, 512, 128)
    amp = np.clip(t / 0.9, 0, 1) ** 1.6 * np.where(t < 0.9, 1.0, np.exp(-(t - 0.9) / 0.08))
    w = w / (D.rms(w) + 1e-9) * amp
    f = 110.0 * 4.0 ** np.clip(t / 0.9, 0, 1)
    tn = (tone(f, n, "saw", fc=3000.0) + tone(f * 1.006, n, "saw", fc=3000.0, ph0=0.4)) * 0.5 * amp
    y = 0.6 * w + 0.25 * tn
    for i in range(7):
        m = [96, 100, 103, 108, 105, 112, 101][i]
        at(y, bell(D.midi_hz(m), 0.32, 0.6, 0.25, 0.8, i), 0.88 + 0.035 * i, 0.4)
    sp = D.band(rng.standard_normal(n), SR, 7000.0, 13000.0) * np.clip((t - 0.88) / 0.01, 0, 1) * np.exp(-np.clip(t - 0.88, 0, None) / 0.1)
    y += 0.1 * sp / (D.rms(sp[n_(0.88):]) + 1e-9)
    return verb(y, 0.9, 0.2, "comet")


def stumble():
    n = n_(0.45)
    t = t_(n)
    bonk = np.zeros(n)
    nb = n_(0.12)
    tb = t_(nb)
    fb = 260.0 + 300.0 * np.exp(-tb / 0.012)
    b = np.sin(D.TWO_PI * D.phase(fb, nb, SR)) * np.exp(-tb / 0.04) + 0.4 * wood(780.0, 0.12)
    at(bonk, b, 0.0)
    f = 330.0 * 2.0 ** (-0.25 * np.clip((t - 0.06) / 0.4, 0, 1)) * 2.0 ** (90.0 * np.sin(D.TWO_PI * 9.0 * t) / 1200.0)
    wob = (tone(f, n) + 0.25 * tone(2 * f, n)) * np.clip((t - 0.05) / 0.03, 0, 1) * shape(n, 0.2, 1.4)
    return 0.9 * bonk + 0.35 * wob


def crash():
    n = n_(0.9)
    t = t_(n)
    f = 180.0 * (1 + 0.35 * np.sin(D.TWO_PI * 11.0 * t) * np.exp(-t / 0.25)) * (1 - 0.2 * t)
    boing = D.va(f, n, SR, "saw", fc=1600.0, q=1.6, fnom=180.0) * D.env_exp(n, SR, 0.004, 0.45)
    y = 0.55 * boing
    rng = D.rng_for("box")
    nl = n_(0.5)
    tl = t_(nl)
    lid = D.modal(nl, SR, [140.0, 232.0, 391.0, 610.0], [1.0, 0.7, 0.4, 0.2], [0.12, 0.09, 0.06, 0.04], rng)
    lid += 0.8 * D.band(rng.standard_normal(nl), SR, 60.0, 500.0) * np.exp(-tl / 0.03)
    lid += 0.25 * D.band(rng.standard_normal(nl), SR, 1800.0, 5000.0) * np.exp(-tl / 0.012)
    flap = D.band(rng.standard_normal(nl), SR, 300.0, 1500.0) * np.exp(-np.clip(tl - 0.07, 0, None) / 0.02) * (tl > 0.07)
    at(y, np.tanh(1.5 * (lid + 0.4 * flap)), 0.32, 0.8)
    return y


def gobble_beep():
    n = n_(0.3)
    y = np.zeros(n)
    for i, (t0, d, m) in enumerate(((0.0, 0.09, 84), (0.13, 0.11, 91))):
        nn = n_(d + 0.03)
        tt = t_(nn)
        f = D.midi_hz(m) * (2.0 ** (-1.5 * np.exp(-tt / 0.015) / 12.0) if i else 1.0)
        b = (0.6 * D.va(f, nn, SR, "square", fc=3500.0, q=0.9, fnom=D.midi_hz(m)) + 0.4 * tone(f, nn))
        b *= D.adsr(nn, SR, 0.004, 0.05, 0.8, 0.03, d)
        at(y, b, t0)
    return y


def shield_pop():
    n = n_(0.3)
    t = t_(n)
    f = 420.0 * 4.0 ** np.clip(t / 0.04, 0, 1)
    b = tone(f, n) * np.exp(-t / 0.05) * np.clip(t / 0.002, 0, 1)
    rng = D.rng_for("pop")
    click = D.band(rng.standard_normal(n), SR, 1500.0, 9000.0) * np.exp(-t / 0.003)
    ring = np.zeros(n)
    at(ring, bell(D.midi_hz(100), 0.25, 0.5, 0.2, 0.7), 0.02)
    return 0.8 * b + 0.25 * click + 0.25 * ring


def scooter_on():
    n = n_(0.6)
    t = t_(n)
    f = 70.0 * (320.0 / 70.0) ** np.clip(t / 0.5, 0, 1) ** 0.8
    mot = D.va(f, n, SR, "saw", fc=2400.0, q=0.9, fnom=200.0)
    whine = tone(8.0 * f, n) * 0.25
    rng = D.rng_for("servo")
    nz = D.band(rng.standard_normal(n), SR, 2000.0, 6000.0) * 0.08
    env = np.clip(t / 0.08, 0, 1) * np.clip((0.6 - t) / 0.08, 0, 1)
    return (0.6 * mot + whine + nz) * env


def scooter_pop():
    n = n_(0.35)
    t = t_(n)
    y = thump(0.35, 180.0, 50.0, 0.015, 0.12, 2000.0, 0.8, drive=2.0)
    f = 300.0 * (60.0 / 300.0) ** np.clip(t / 0.3, 0, 1)
    fizz = D.va(f, n, SR, "saw", fc=1500.0, q=1.0, fnom=150.0) * np.exp(-t / 0.12)
    rng = D.rng_for("sparks")
    for i in range(10):
        t0 = 0.01 + 0.25 * rng.random()
        nn = n_(0.01)
        at(y, D.band(rng.standard_normal(nn), SR, 3000.0, None) * np.exp(-t_(nn) / 0.0015), t0, 0.3 * rng.random())
    return y + 0.35 * fizz


def fanfare(notes, chord, chord_t, total, bells=(), seed="f"):
    """notes: [(t, dur, midi)], chord: [midi] starting at chord_t (held to the end)."""
    n = n_(total)
    y = np.zeros(n)
    for i, (t0, d, m) in enumerate(notes):
        at(y, brass(D.midi_hz(m), d, 0.85, i), t0)
    hold = total - chord_t - 0.25
    for i, m in enumerate(chord):
        at(y, brass(D.midi_hz(m), hold, 0.95, 10 + i, rel=0.22), chord_t, 0.7)
    for i, (t0, m) in enumerate(bells):
        at(y, bell(D.midi_hz(m), 0.8, 0.5, 0.6, 1.0, i), t0, 0.35)
    return verb(y, 1.1, 0.22, seed)


def tier_up():
    return fanfare([(0.0, 0.07, 72), (0.09, 0.07, 76), (0.18, 0.07, 79)], [72, 76, 79, 84], 0.3, 1.2,
                   [(0.3, 96)], "tier")


def parcel():
    n = n_(0.5)
    y = np.zeros(n)
    at(y, bell(D.midi_hz(79), 0.2, 0.7, 0.15), 0.0)
    for i, m in enumerate((84, 88, 91)):
        at(y, bell(D.midi_hz(m), 0.4, 0.6, 0.45, 0.9, i), 0.1 + 0.008 * i)
        at(y, brass(D.midi_hz(m - 12), 0.22, 0.8, i), 0.1, 0.5)
    return verb(y, 0.7, 0.2, "parcel")


def deliver():
    n = n_(1.0)
    y = np.zeros(n)
    seq = [(0.0, 84), (0.09, 88), (0.18, 91), (0.27, 93), (0.36, 91), (0.45, 96)]
    for i, (t0, m) in enumerate(seq):
        at(y, bell(D.midi_hz(m), 0.5, 0.8, 0.35, 0.8, i), t0)
        nn = n_(0.35)
        tt = t_(nn)
        mar = D.modal(nn, SR, [D.midi_hz(m - 12) * r for r in (1.0, 3.93)], [1.0, 0.25], [0.3, 0.06])
        at(y, mar, t0, 0.6)
    for i, m in enumerate((72, 76, 79, 84)):
        at(y, brass(D.midi_hz(m), 0.35, 0.7, i, rel=0.15), 0.45, 0.35)
    return verb(y, 0.9, 0.22, "deliver")


def boost():
    n = n_(0.8)
    t = t_(n)
    w = whoosh(0.8, 400.0, 5200.0, 1.2, "boost", att=0.75, rel_pow=1.0, curve=1.2)
    f = 200.0 * 4.0 ** np.clip(t / 0.65, 0, 1)
    tn = tone(f, n, "saw", fc=2600.0) * shape(n, 0.75, 1.0)
    return 0.7 * w + 0.22 * tn


def pad():
    n = n_(0.3)
    t = t_(n)
    f = 300.0 * (2000.0 / 300.0) ** np.clip(t / 0.12, 0, 1)
    z = D.fm(f, 2.0, 2.5 * np.exp(-t / 0.08), n, SR) * np.exp(-t / 0.09)
    spring = tone(500.0 * (1 + 0.25 * np.sin(D.TWO_PI * 18 * t) * np.exp(-t / 0.08)), n) * np.exp(-t / 0.1)
    return 0.6 * z + 0.35 * spring + 0.3 * whoosh(0.3, 1500.0, 6000.0, 1.0, "pad", att=0.15, rel_pow=2.0)


def smash():
    n = n_(0.4)
    rng = D.rng_for("smash")
    y = thump(0.4, 130.0, 60.0, 0.02, 0.1, 800.0, 0.5) * 0.6
    for i, t0 in enumerate((0.0, 0.012, 0.03, 0.055, 0.08)):
        f = rng.uniform(320, 1400)
        nn = n_(0.12)
        cr = D.modal(nn, SR, [f, f * rng.uniform(1.4, 1.8), f * rng.uniform(2.4, 3.1)], [1.0, 0.6, 0.3],
                     [rng.uniform(0.03, 0.08), 0.04, 0.02], rng)
        cr += 0.6 * D.band(rng.standard_normal(nn), SR, 600.0, 4000.0) * np.exp(-t_(nn) / 0.006)
        at(y, cr, t0, 0.9 - 0.1 * i)
    t = t_(n)
    spl = D.band(rng.standard_normal(n), SR, 2000.0, 7000.0) * np.exp(-t / 0.06)
    y += 0.25 * spl / (D.rms(spl[:n_(0.05)]) + 1e-9) * 0.3
    for i in range(14):
        f = rng.uniform(1500, 4500)
        at(y, D.modal(n_(0.04), SR, [f], [1.0], [0.025], rng), 0.06 + 0.28 * rng.random(), 0.12 * rng.random())
    return np.tanh(1.3 * y) / 1.3


def ui_tap():
    n = n_(0.06)
    t = t_(n)
    return tone(1800.0, n) * 10 ** (-3 * t / 0.045) + 0.2 * wood(3200.0, 0.06) * 0.5


def ui_back():
    n = n_(0.1)
    t = t_(n)
    f = 1400.0 * (1000.0 / 1400.0) ** np.clip(t / 0.05, 0, 1)
    return (tone(f, n) + 0.2 * tone(2 * f, n)) * D.env_exp(n, SR, 0.002, 0.08)


def ui_toggle():
    n = n_(0.08)
    y = np.zeros(n)
    at(y, wood(2200.0, 0.04), 0.0)
    at(y, wood(1650.0, 0.04, 1), 0.035, 0.8)
    return y


def ui_open():
    n = n_(0.15)
    t = t_(n)
    f = 900.0 * (1600.0 / 900.0) ** np.clip(t / 0.08, 0, 1)
    b = (tone(f, n) + 0.15 * tone(2 * f, n)) * D.env_exp(n, SR, 0.004, 0.12)
    return b + 0.25 * whoosh(0.15, 1500.0, 4000.0, 1.0, "uiopen", att=0.4, rel_pow=1.5)


def purchase():
    n = n_(0.7)
    y = np.zeros(n)
    rng = D.rng_for("purchase")
    tt = 0.0
    for i in range(9):
        m = PENTA[int(rng.integers(2, 8))] + (12 if i == 8 else 0)
        at(y, coin_tone(D.midi_hz(m), 0.2, i), tt, 0.5 + 0.4 * rng.random())
        tt += 0.035 + 0.012 * i
    at(y, bell(D.midi_hz(96), 0.3, 0.8, 0.25), 0.02, 0.4)
    return verb(y, 0.6, 0.18, "purchase")


def reward():
    n = n_(1.2)
    y = np.zeros(n)
    for i, m in enumerate((84, 88, 91, 96, 100)):
        at(y, bell(D.midi_hz(m), 0.9, 0.8, 0.6, 0.9, i), 0.07 * i)
    for i, m in enumerate((60, 64, 67, 72)):
        at(y, brass(D.midi_hz(m), 0.55, 0.6, i, rel=0.25), 0.28, 0.35)
    t = t_(n)
    rng = D.rng_for("reward")
    sp = D.band(rng.standard_normal(n), SR, 7000.0, 13000.0) * np.clip(t / 0.3, 0, 1) * np.exp(-t / 0.35)
    y += 0.06 * sp / (D.rms(sp) + 1e-9)
    return verb(y, 1.2, 0.25, "reward")


def unlock():
    n = n_(1.5)
    t = t_(n)
    y = np.zeros(n)
    r = whoosh(0.45, 300.0, 5000.0, 1.2, "unlockrise", att=0.95, rel_pow=1.0, curve=1.3)
    at(y, 0.5 * r, 0.0)
    boom = thump(1.0, 90.0, 38.0, 0.04, 0.7, 400.0, 0.3, drive=1.5)
    at(y, boom, 0.45, 0.8)
    for i, m in enumerate((60, 67, 72, 76, 79)):
        at(y, brass(D.midi_hz(m), 0.55, 0.9, i, rel=0.35), 0.45, 0.4)
    for i, m in enumerate((84, 91, 96, 100, 103)):
        at(y, bell(D.midi_hz(m), 1.0, 0.6, 0.9, 1.0, i), 0.45 + 0.03 * i, 0.5)
    rng = D.rng_for("unlock")
    sh = D.band(rng.standard_normal(n), SR, 6000.0, 13000.0) * (t > 0.45) * np.exp(-np.clip(t - 0.45, 0, None) / 0.4)
    y += 0.05 * sh / (D.rms(sh[n_(0.45):]) + 1e-9)
    return verb(y, 1.4, 0.25, "unlock")


def spin_tick():
    return wood(2600.0, 0.04)


def countdown():
    n = n_(0.2)
    b = (0.55 * D.va(880.0, n, SR, "square", fc=2600.0, q=0.7) + 0.45 * tone(880.0, n))
    return b * D.adsr(n, SR, 0.004, 0.06, 0.8, 0.05, 0.14)


def go():
    n = n_(0.35)
    f = 1760.0
    b = 0.5 * D.va(f, n, SR, "square", fc=5000.0, q=0.7) + 0.4 * tone(f, n) + 0.25 * tone(f / 2, n)
    return b * D.adsr(n, SR, 0.004, 0.08, 0.8, 0.1, 0.25)


def new_best():
    return fanfare([(0.0, 0.1, 67), (0.12, 0.06, 72), (0.2, 0.1, 76), (0.32, 0.12, 79)], [67, 72, 76, 79, 84], 0.46,
                   1.5, [(0.46, 96), (0.52, 100), (0.58, 103)], "newbest")


# =========================================================================== registry
# name -> (function, duration s, peak target dBFS)
SFX = {}


def _reg(name, fn, dur, pk):
    SFX[name] = (fn, dur, pk)


for _k in (1, 2, 3):
    _reg("swipe_%d" % _k, (lambda k=_k: swipe(k)), 0.15, -4.0)
_reg("jump", jump, 0.25, -3.0)
_reg("land_soft", land_soft, 0.12, -5.0)
_reg("land_hard", land_hard, 0.25, -1.5)
_reg("roll", roll, 0.35, -4.0)
_reg("dive", dive, 0.2, -3.0)
for _k in range(8):
    _reg("coin_%d" % _k, (lambda k=_k: coin(k)), 0.18, -4.0)
_reg("gem", gem, 0.6, -2.0)
_reg("power_magnet", power_magnet, 0.6, -2.0)
_reg("power_glider", power_glider, 0.6, -2.0)
_reg("power_dash", power_dash, 0.6, -1.5)
_reg("power_double", power_double, 0.6, -2.0)
_reg("power_time", power_time, 0.6, -2.0)
_reg("power_end", power_end, 0.4, -3.0)
_reg("shave", shave, 0.3, -3.0)
_reg("comet", comet, 1.2, -1.5)
_reg("stumble", stumble, 0.45, -1.5)
_reg("crash", crash, 0.9, -1.0)
_reg("gobble_beep", gobble_beep, 0.3, -3.0)
_reg("shield_pop", shield_pop, 0.3, -3.0)
_reg("scooter_on", scooter_on, 0.6, -3.0)
_reg("scooter_pop", scooter_pop, 0.35, -2.0)
_reg("tier_up", tier_up, 1.2, -1.5)
_reg("parcel", parcel, 0.5, -2.0)
_reg("deliver", deliver, 1.0, -1.5)
_reg("boost", boost, 0.8, -2.0)
_reg("pad", pad, 0.3, -3.0)
_reg("smash", smash, 0.4, -1.5)
_reg("ui_tap", ui_tap, 0.06, -8.0)
_reg("ui_back", ui_back, 0.1, -8.0)
_reg("ui_toggle", ui_toggle, 0.08, -8.0)
_reg("ui_open", ui_open, 0.15, -8.0)
_reg("purchase", purchase, 0.7, -2.0)
_reg("reward", reward, 1.2, -1.5)
_reg("unlock", unlock, 1.5, -1.0)
_reg("spin_tick", spin_tick, 0.04, -10.0)
_reg("countdown", countdown, 0.2, -3.0)
_reg("go", go, 0.35, -2.0)
_reg("new_best", new_best, 1.5, -1.0)


def finish(y, dur, pk_db):
    """Exact length, DC/rumble removal, click-free edges, peak normalisation."""
    n = D.ns(dur, SR)
    y = D.fit(np.asarray(y, float), n)
    y = D.filt(y, SR, [("hp", 25.0, 0.7071)], circular=False)
    fin = 0.0015 if dur > 0.08 else 0.0008
    fout = min(0.03, 0.2 * dur)
    y = D.fade(y, SR, fin, fout)
    w = np.sin(math.pi * (np.arange(n) + 0.5) / n) ** 2  # remove residual mean with a smooth bump
    y = y - w * (y.mean() / w.mean())
    g = D.db2lin(pk_db) / (D.peak(y) + 1e-12)
    cap = LOUD_CAP.get(name_hint[0], -12.0) if name_hint else -12.0
    g = min(g, D.db2lin(cap) / (max_short_rms(y) + 1e-12))
    return y * g


# loudest 50 ms RMS allowed (keeps dense tonal sounds from towering over transient ones)
LOUD_CAP = {"countdown": -14.0, "go": -13.0, "gobble_beep": -15.0, "scooter_on": -14.0, "power_dash": -12.0,
            "ui_tap": -18.0, "ui_back": -18.0, "ui_toggle": -18.0, "ui_open": -18.0, "spin_tick": -20.0}
name_hint = []


def max_short_rms(y, win=0.05):
    w = max(1, D.ns(win, SR))
    if len(y) <= w:
        return D.rms(y)
    c = np.concatenate([[0.0], np.cumsum(y * y)])
    return float(np.sqrt(np.max(c[w:] - c[:-w]) / w))


def render(name):
    fn, dur, pk = SFX[name]
    name_hint[:] = [name]
    return finish(fn(), dur, pk)
