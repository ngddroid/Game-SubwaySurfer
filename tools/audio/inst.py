"""inst.py - synthesised instruments for Comet Couriers: Monsoon Market (sample-rate agnostic).

Every function returns a mono float array that starts at the note onset, includes its natural
release, and ends at exactly zero. Results are memoised on their arguments (every random
choice is seeded from those arguments, so the cache never changes the output).
"""
import functools
import math

import numpy as np

import dsp as D

_CACHE = {}


def memo(fn):
    @functools.wraps(fn)
    def wrap(*a, **k):
        key = (fn.__name__, a, tuple(sorted(k.items())))
        y = _CACHE.get(key)
        if y is None:
            y = D.fade(fn(*a, **k), _sr_of(a, k), 0.0, 0.004)  # every note tail ends at 0
            _CACHE[key] = y
        return y
    return wrap


def _sr_of(a, k):
    if "sr" in k:
        return k["sr"]
    for v in a:
        if isinstance(v, int) and v in (16000, 22050, 32000, 44100, 48000):
            return v
    return 22050


hz = D.midi_hz


def _smooth(u):
    u = np.clip(u, 0.0, 1.0)
    return u * u * (3 - 2 * u)


def _hpf(y, sr, fc=40.0):
    return D.filt(y, sr, [("hp", fc, 0.7071)], circular=False)


# =========================================================================== plucked strings
@memo
def sitar(m, dur, sr, vel=0.8, slide=0.0, grace=0, gamak=False, variant=0):
    """Sitar-like pluck: bright Karplus-Strong with jawari buzz (displacement-dependent delay),
    optional meend (slide from `slide` semitones away), kan grace note and gamak shake."""
    f = hz(m)
    rng = D.rng_for("sitar", m, variant)
    ring = min(dur + 0.45, 2.4)
    y = D.ks(f, ring + 0.05, sr, rng, t60=2.0 * (300.0 / f) ** 0.25, fd=3200.0, bright=0.9, pick=0.09)
    y = D.jawari(y, sr, f, amount=0.5, th0=0.1, th1=0.6)
    y = _hpf(y, sr, 90.0)
    n = len(y)
    t = D.tvec(n, sr)
    semis = np.zeros(n)
    if slide:
        semis += slide * (1.0 - _smooth(t / 0.11))
    if grace:
        semis += grace * (1.0 - _smooth((t - 0.035) / 0.02))
    if gamak and dur > 0.3:
        semis += 0.45 * np.sin(D.TWO_PI * 6.2 * t) * np.clip((t - 0.15) / 0.2, 0, 1)
    if np.any(semis):
        y = D.warp_pitch(y, sr, semis)
    env = np.where(t < dur + 0.25, 1.0, np.exp(-(t - dur - 0.25) / 0.05))
    y = y * env * np.clip(t / 0.0007, 0, 1)
    return 0.9 * vel * y


@memo
def tanpura(m, sr, vel=0.6, variant=0):
    """Tanpura-like drone pluck: soft finger excitation, long buzzing jawari sustain."""
    f = hz(m)
    rng = D.rng_for("tanpura", m, variant)
    y = D.ks(f, 4.2, sr, rng, t60=4.5, fd=1800.0, bright=0.45, pick=0.3)
    y = D.jawari(y, sr, f, amount=0.9, th0=0.05, th1=0.7, hp_mult=2.5)
    y = _hpf(y, sr, 60.0)
    t = D.tvec(len(y), sr)
    y *= np.sin(0.5 * math.pi * np.clip(t / 0.012, 0, 1)) ** 2
    y *= np.clip((4.2 - t) / 0.5, 0, 1)
    return vel * y


@memo
def tumbi(m, dur, sr, vel=0.8, variant=0):
    """Tumbi-like single steel string: very bright, nasal gourd body, quick upward pitch flick."""
    f = hz(m)
    rng = D.rng_for("tumbi", m, variant)
    ring = min(dur + 0.3, 1.2)
    y = D.ks(f, ring + 0.05, sr, rng, t60=0.9, fd=5000.0, bright=0.97, pick=0.06)
    y = D.jawari(y, sr, f, amount=0.35, th0=0.3, th1=0.5)
    y = _hpf(y, sr, 200.0)
    n = len(y)
    t = D.tvec(n, sr)
    y = D.warp_pitch(y, sr, 0.7 * np.exp(-t / 0.018))
    y = D.filt(y, sr, [("peak", 950.0, 1.6, 5.0), ("peak", 2900.0, 2.0, 4.0), ("hp", 300.0, 0.7)], circular=False)
    env = np.where(t < dur + 0.12, 1.0, np.exp(-(t - dur - 0.12) / 0.04))
    return 0.55 * vel * y * env


@memo
def santoor(m, sr, vel=0.8, variant=0, t60=1.8):
    """Santoor-like hammered dulcimer: three slightly detuned strings per course, hammer tock."""
    f = hz(m)
    dur = min(t60 * 1.1, 2.4)
    acc = None
    for i, dc in enumerate((-3.5, 0.0, 4.0)):
        rng = D.rng_for("santoor", m, variant, i)
        y = D.ks(f * 2 ** (dc / 1200.0), dur, sr, rng, t60=t60 * (400.0 / f) ** 0.25, fd=2600.0,
                 bright=0.6 + 0.3 * vel, pick=0.13)
        acc = y if acc is None else acc + y
    n = len(acc)
    t = D.tvec(n, sr)
    rng = D.rng_for("santoor-tock", m, variant)
    tock = D.band(rng.standard_normal(n), sr, 1500.0, 4500.0) * np.exp(-t / 0.004) * 0.4
    y = _hpf(acc / 3.0 + tock, sr, 150.0)
    return 0.8 * vel * y * np.clip(t / 0.0006, 0, 1)


@memo
def harp(m, sr, vel=0.7, variant=0):
    """Soft nylon/harp-like pluck for gentle arpeggios."""
    f = hz(m)
    rng = D.rng_for("harp", m, variant)
    y = D.ks(f, 1.8, sr, rng, t60=1.6, fd=1300.0, bright=0.45, pick=0.25)
    y = _hpf(y, sr, 80.0)
    t = D.tvec(len(y), sr)
    return 0.8 * vel * y * np.clip(t / 0.001, 0, 1)


@memo
def pluck_buzz(m, sr, vel=0.7, variant=0):
    """Small buzzing pluck (sitar-ish chord/arp voice for the menu)."""
    f = hz(m)
    rng = D.rng_for("pbuzz", m, variant)
    y = D.ks(f, 1.3, sr, rng, t60=0.9, fd=2200.0, bright=0.7, pick=0.16)
    y = D.jawari(y, sr, f, amount=0.45, th0=0.2, th1=0.5)
    y = _hpf(y, sr, 120.0)
    t = D.tvec(len(y), sr)
    return 0.8 * vel * y * np.clip(t / 0.0008, 0, 1)


# =========================================================================== blown / bowed / reeds
@memo
def bansuri(m, dur, sr, vel=0.8, slide=0.0, grace=0, vib=True, prev=None):
    """Bansuri-like flute: near-sine tone + narrow breath noise riding on the pitch + airy hiss,
    breath 'chiff' attack, slides (meend), kan grace notes and delayed vibrato."""
    f = hz(m)
    rel = 0.12
    n = D.ns(dur + rel, sr)
    t = D.tvec(n, sr)
    semis = np.zeros(n)
    if slide:
        semis += slide * (1.0 - _smooth(t / 0.12))
    if grace:
        semis += grace * (1.0 - _smooth((t - 0.045) / 0.025))
    ff = f * 2.0 ** (semis / 12.0)
    if vib and dur > 0.35:
        ff = ff * D.vibrato(n, sr, 5.2, 16.0, delay=0.22, ramp=0.25)
    ph = D.phase(ff, n, sr)
    tone = np.sin(D.TWO_PI * ph) + 0.10 * np.sin(2 * D.TWO_PI * ph) + 0.035 * np.sin(3 * D.TWO_PI * ph)
    rng = D.rng_for("bansuri", m, round(dur, 3))
    nb = D.band(rng.standard_normal(n), sr, None, 140.0, 2)
    nb /= D.rms(nb) + 1e-12
    breath = nb * np.sin(D.TWO_PI * ph)  # narrow noise band that follows the pitch
    hiss = D.band(rng.standard_normal(n), sr, 1800.0, 7000.0, 2)
    hiss /= D.rms(hiss) + 1e-12
    env = D.adsr(n, sr, a=0.06, d=0.25, s=0.85, r=rel, gate=dur)
    tone_env = env * (1.0 + 0.04 * np.sin(D.TWO_PI * 4.6 * t)) * np.clip(t / 0.05, 0, 1)
    chiff = np.exp(-np.clip(t - 0.005, 0, None) / 0.03) * np.clip(t / 0.005, 0, 1)
    y = tone * tone_env + 0.13 * breath * env + hiss * (0.025 * env + 0.09 * chiff)
    return 0.7 * vel * y


@memo
def harmonium(m, dur, sr, vel=0.7, fc=2600.0):
    """Free-reed (harmonium-like) voice: two slightly detuned pulse reeds, bellows sway."""
    f = hz(m)
    rel = 0.14
    n = D.ns(dur + rel, sr)
    t = D.tvec(n, sr)
    y = np.zeros(n)
    for i, dc in enumerate((-4.0, 5.0)):
        y += D.va(f * 2 ** (dc / 1200.0), n, sr, "pulse", pw=0.2 + 0.07 * i, fc=fc, q=0.8, ph0=0.31 * i)
    env = D.adsr(n, sr, a=0.03, d=0.3, s=0.9, r=rel, gate=dur)
    env *= 1.0 + 0.05 * np.sin(D.TWO_PI * 2.3 * t + m)
    return 0.35 * vel * y * env


@memo
def epiano(m, dur, sr, vel=0.7):
    """FM electric piano: 1:1 body with decaying index + short high-ratio tine."""
    f = hz(m)
    rel = 0.25
    t60 = float(np.clip(3.2 * (262.0 / f) ** 0.4, 1.2, 4.5))
    n = D.ns(min(dur + rel, t60), sr)
    t = D.tvec(n, sr)
    body = D.fm(f, 1.0, (0.3 + 1.1 * vel) * np.exp(-t / 0.35) + 0.15, n, sr)
    r = 13.0 if 14 * f < 0.45 * sr else 4.0
    tine = D.fm(f, r, 0.8 * vel * np.exp(-t / 0.018), n, sr) - np.sin(D.TWO_PI * f * t)
    env = 10.0 ** (-3 * t / t60) * np.clip(t / 0.002, 0, 1)
    env *= np.where(t < dur, 1.0, np.exp(-(t - dur) / (rel / 4.6)))
    return 0.6 * vel * (body + 0.5 * tine) * env


@memo
def pad(ms, dur, sr, vel=0.7, fc=1800.0, attack=0.35, release=0.8, detune=9.0, voices=3, seed=0):
    """Warm detuned-saw pad (chord as a tuple of MIDI notes), static low-pass baked in."""
    n = D.ns(dur + release, sr)
    rng = D.rng_for("pad", ms, seed)
    y = np.zeros(n)
    offs = np.linspace(-detune, detune, voices)
    for m in ms:
        f = hz(m)
        for dc in offs:
            y += D.va(f * 2 ** ((dc + rng.uniform(-1.5, 1.5)) / 1200.0), n, sr, "saw", fc=fc, q=0.6,
                      ph0=rng.random())
        y += 0.5 * D.va(f / 2 if f > 160 else f, n, sr, "tri", ph0=rng.random())
    env = D.adsr(n, sr, a=attack, d=0.5, s=0.9, r=release, gate=dur)
    return 0.22 * vel * y * env / max(1, len(ms)) ** 0.7


@memo
def strings_stac(m, dur, sr, vel=0.8):
    """Short synth-string ensemble note (staccato ostinato)."""
    f = hz(m)
    rel = 0.06
    n = D.ns(dur + rel, sr)
    t = D.tvec(n, sr)
    env = D.adsr(n, sr, a=0.006, d=0.12, s=0.55, r=rel, gate=dur)
    fc = 900.0 + 2600.0 * vel * np.exp(-t / 0.07)
    y = np.zeros(n)
    for i, dc in enumerate((-7.0, 0.0, 6.0)):
        y += D.va(f * 2 ** (dc / 1200.0), n, sr, "saw", fc=fc, q=0.9, ph0=0.27 * i)
    return 0.4 * vel * y * env


@memo
def synth_pluck(m, sr, vel=0.7, fc0=3200.0, q=1.5, t60=0.45, shape="saw"):
    """Short resonant analog-style pluck (filter envelope baked into morphing wavetables)."""
    f = hz(m)
    n = D.ns(t60 * 1.05, sr)
    t = D.tvec(n, sr)
    fc = 300.0 + fc0 * (0.4 + 0.6 * vel) * np.exp(-t / 0.07)
    y = D.va(f, n, sr, shape, pw=0.35, fc=fc, q=q) + 0.5 * D.va(f * 1.004, n, sr, shape, pw=0.35, fc=fc, q=q, ph0=0.3)
    env = D.env_exp(n, sr, 0.002, t60)
    return 0.5 * vel * y * env


@memo
def synth_lead(m, dur, sr, vel=0.8, slide=0.0):
    """Gritty saw/pulse lead with glide and delayed vibrato (doubles the storm sitar)."""
    f = hz(m)
    rel = 0.08
    n = D.ns(dur + rel, sr)
    t = D.tvec(n, sr)
    semis = slide * (1.0 - _smooth(t / 0.06)) if slide else 0.0
    ff = f * 2.0 ** (semis / 12.0) * D.vibrato(n, sr, 5.8, 14.0, delay=0.18, ramp=0.15)
    fc = 1200.0 + 3200.0 * np.exp(-t / 0.12)
    y = 0.6 * D.va(ff, n, sr, "saw", fc=fc, q=1.2, fnom=f) + 0.4 * D.va(ff * 1.003, n, sr, "pulse", pw=0.3, fc=fc,
                                                                         q=1.2, fnom=f, ph0=0.4)
    env = D.adsr(n, sr, a=0.008, d=0.2, s=0.8, r=rel, gate=dur)
    return 0.6 * vel * y * env


# =========================================================================== bells
@memo
def glock(m, sr, vel=0.7, t60=1.1):
    """Glockenspiel-like bar: free-bar modal ratios plus a short FM shimmer."""
    f = hz(m)
    n = D.ns(t60 * 1.05, sr)
    t = D.tvec(n, sr)
    y = D.modal(n, sr, [f, 2.756 * f, 5.404 * f], [1.0, 0.3, 0.1], [t60, t60 * 0.35, t60 * 0.12])
    y += 0.15 * D.fm(f, 3.5, 1.2 * np.exp(-t / 0.03), n, sr) * np.exp(-t / 0.08)
    return 0.6 * vel * y


@memo
def bell_small(m, sr, vel=0.7, t60=0.8):
    """Small bright hand bell: inharmonic partials with slight beating."""
    f = hz(m)
    n = D.ns(t60 * 1.05, sr)
    rat = [1.0, 1.005, 2.41, 3.98, 5.6]
    amps = [0.7, 0.5, 0.35, 0.2, 0.1]
    t60s = [t60, t60, t60 * 0.5, t60 * 0.3, t60 * 0.2]
    y = D.modal(n, sr, [f * r for r in rat], amps, t60s, rng=D.rng_for("bell", m))
    return 0.7 * vel * y


# =========================================================================== bass
@memo
def bass_round(m, dur, sr, vel=0.8, bright=0.5, rel=0.08):
    """Round, warm bass: sine + band-limited triangle/saw with a short filter blip."""
    f = hz(m)
    n = D.ns(dur + rel, sr)
    t = D.tvec(n, sr)
    fc = 300.0 + 1400.0 * bright * vel * np.exp(-t / 0.05)
    y = D.sine(f, n, sr) + 0.45 * D.va(f, n, sr, "saw", fc=fc, q=0.8)
    env = D.adsr(n, sr, a=0.004, d=0.3, s=0.75, r=rel, gate=dur)
    y = np.tanh(1.4 * y * env) / 1.4
    return 0.9 * vel * y


@memo
def bass_upright(m, dur, sr, vel=0.8):
    """Upright-ish lounge bass: mellow KS string plus a sine body thump."""
    f = hz(m)
    rng = D.rng_for("upright", m)
    rel = 0.1
    ks = D.ks(f, dur + rel, sr, rng, t60=1.5, fd=500.0, bright=0.3, pick=0.25)
    n = len(ks)
    t = D.tvec(n, sr)
    body = D.sine(f, n, sr) * 10.0 ** (-3 * t / 1.6)
    y = 0.6 * _hpf(ks, sr, 30.0) + 0.9 * body
    env = np.where(t < dur, 1.0, np.exp(-(t - dur) / (rel / 4.6))) * np.clip(t / 0.004, 0, 1)
    y = D.filt(y * env, sr, [("lp", 800.0, 0.7)], circular=False)
    return 0.9 * vel * np.tanh(1.2 * y) / 1.2


@memo
def bass_sub(m, dur, sr, vel=0.8, slide=0.0):
    """Electro sub bass with glide: sine + soft upper harmonics so it reads on small speakers."""
    f = hz(m)
    rel = 0.06
    n = D.ns(dur + rel, sr)
    t = D.tvec(n, sr)
    semis = slide * (1.0 - _smooth(t / 0.08)) if slide else 0.0
    ff = f * 2.0 ** (semis / 12.0)
    y = D.sine(ff, n, sr) + 0.22 * D.va(ff, n, sr, "saw", fc=700.0 + 900.0 * np.exp(-t / 0.06), q=0.9, fnom=f)
    env = D.adsr(n, sr, a=0.005, d=0.25, s=0.85, r=rel, gate=dur)
    return 0.95 * vel * np.tanh(1.6 * y * env) / 1.6


@memo
def bass_punch(m, dur, sr, vel=0.8):
    """Punchy pop bass for the festival track: saw+square through a quick filter pluck + sub."""
    f = hz(m)
    rel = 0.05
    n = D.ns(dur + rel, sr)
    t = D.tvec(n, sr)
    fc = 260.0 + 2000.0 * vel * np.exp(-t / 0.045)
    y = 0.5 * D.va(f, n, sr, "saw", fc=fc, q=1.1) + 0.3 * D.va(f, n, sr, "square", fc=fc, q=1.1, ph0=0.25)
    y += 0.9 * D.sine(f, n, sr)
    env = D.adsr(n, sr, a=0.003, d=0.2, s=0.7, r=rel, gate=dur)
    return 0.85 * vel * np.tanh(1.5 * y * env) / 1.5


@memo
def bass_drone(m, dur, sr, vel=0.8):
    """Low drone bass (storm): detuned saws through a low LP + solid sine sub."""
    f = hz(m)
    rel = 0.12
    n = D.ns(dur + rel, sr)
    y = np.zeros(n)
    for i, dc in enumerate((-9.0, 8.0)):
        y += 0.35 * D.va(f * 2 ** (dc / 1200.0), n, sr, "saw", fc=420.0, q=1.0, ph0=0.37 * i)
    y += D.sine(f, n, sr)
    env = D.adsr(n, sr, a=0.01, d=0.3, s=0.9, r=rel, gate=dur)
    return 0.85 * vel * np.tanh(1.5 * y * env) / 1.5


# =========================================================================== drums: tabla
@memo
def dayan(stroke, f0, sr, vel=0.8, variant=0):
    """Treble tabla (dayan) strokes; the loaded head gives near-harmonic partials."""
    rng = D.rng_for("dayan", stroke, f0, variant)
    rat = [1.0, 2.0, 3.01, 4.03, 5.06]
    P = {
        "na": ([0.55, 1.0, 0.75, 0.45, 0.28], [0.5, 0.45, 0.35, 0.26, 0.2], 0.22, 0.6),
        "tin": ([1.0, 0.6, 0.3, 0.14, 0.07], [0.6, 0.42, 0.3, 0.2, 0.14], 0.15, 0.7),
        "tun": ([1.0, 0.3, 0.1, 0.04, 0.02], [0.95, 0.45, 0.25, 0.15, 0.1], 0.1, 1.0),
        "te": ([0.45, 0.4, 0.3, 0.2, 0.14], [0.055, 0.045, 0.035, 0.03, 0.025], 0.7, 0.12),
        "ti": ([0.35, 0.3, 0.25, 0.2, 0.12], [0.04, 0.035, 0.03, 0.025, 0.02], 0.55, 0.1),
    }
    amps, t60s, nz, dur = P[stroke]
    n = D.ns(dur, sr)
    t = D.tvec(n, sr)
    f = f0 * (1.0 + 0.025 * np.exp(-t / 0.012)) * (1.0 + 0.004 * (variant - 1))
    ph = D.phase(f, n, sr)
    y = np.zeros(n)
    for r, a, d in zip(rat, amps, t60s):
        if r * f0 < 0.45 * sr:
            y += a * np.sin(D.TWO_PI * r * ph + rng.random()) * 10.0 ** (-3 * t / d)
    click = D.band(rng.standard_normal(n), sr, 1200.0, 6000.0) * np.exp(-t / 0.004)
    y = y / 1.6 + nz * 0.5 * click / (D.rms(click[:64]) + 1e-9) * 0.25
    y *= np.clip(t / 0.0005, 0, 1)
    return vel * y / (D.peak(y) + 1e-9)


@memo
def bayan(stroke, f0, sr, vel=0.8, bend=0.0, variant=0):
    """Bass tabla (bayan): open 'ge' with optional upward palm-pressure bend, closed 'ke'."""
    rng = D.rng_for("bayan", stroke, f0, bend, variant)
    if stroke == "ke":
        n = D.ns(0.12, sr)
        t = D.tvec(n, sr)
        y = np.sin(D.TWO_PI * D.phase(f0 * 1.3 * (1 + 0.3 * np.exp(-t / 0.01)), n, sr)) * np.exp(-t / 0.025)
        y += 0.5 * D.band(rng.standard_normal(n), sr, 200.0, 1500.0) * np.exp(-t / 0.008) * 0.3
    else:
        n = D.ns(0.75 if bend else 0.6, sr)
        t = D.tvec(n, sr)
        semis = bend * _smooth((t - 0.02) / 0.28)
        f = f0 * 2.0 ** (semis / 12.0) * (1.0 + 0.05 * np.exp(-t / 0.015))
        ph = D.phase(f, n, sr)
        y = (np.sin(D.TWO_PI * ph) * 10.0 ** (-3 * t / 0.65) + 0.28 * np.sin(D.TWO_PI * 1.52 * ph + 1.0) * 10.0 ** (-3 * t / 0.3)
             + 0.16 * np.sin(D.TWO_PI * 2.0 * ph + 2.0) * 10.0 ** (-3 * t / 0.2))
        y += 0.25 * D.band(rng.standard_normal(n), sr, 60.0, 900.0) * np.exp(-t / 0.012)
    y *= np.clip(t / 0.001, 0, 1)
    return vel * y / (D.peak(y) + 1e-9)


def tabla(stroke, f0, sr, vel=0.8, variant=0, bayan_f=None, bend=0.0):
    """Compound bols: dha = na+ge, dhin = tin+ge, plus single strokes."""
    bf = bayan_f or 92.0
    parts = {"dha": ("na", "ge"), "dhin": ("tin", "ge"), "dhe": ("te", "ge"), "ge": (None, "ge"), "ke": (None, "ke"),
             "na": ("na", None), "tin": ("tin", None), "tun": ("tun", None), "te": ("te", None), "ti": ("ti", None)}[stroke]
    out = None
    if parts[0]:
        out = dayan(parts[0], f0, sr, vel, variant % 3)
    if parts[1]:
        b = bayan(parts[1], bf, sr, vel * (0.9 if parts[0] else 1.0), bend, variant % 2)
        out = b if out is None else _sum(out, b)
    return out


def _sum(a, b):
    n = max(len(a), len(b))
    return D.fit(a, n) + D.fit(b, n)


# =========================================================================== drums: dhol
@memo
def dhol(stroke, sr, vel=0.8, variant=0, tune=1.0):
    """Dhol-like double-headed drum: 'dagga' bass-head boom, 'tilli' thin-stick treble crack."""
    rng = D.rng_for("dhol", stroke, variant, tune)
    if stroke == "dagga":
        n = D.ns(0.55, sr)
        t = D.tvec(n, sr)
        f = tune * (64.0 + 55.0 * np.exp(-t / 0.028))
        ph = D.phase(f, n, sr)
        y = (np.sin(D.TWO_PI * ph) * 10.0 ** (-3 * t / 0.5) + 0.35 * np.sin(D.TWO_PI * 1.62 * ph) * 10.0 ** (-3 * t / 0.2)
             + 0.15 * np.sin(D.TWO_PI * 2.31 * ph) * 10.0 ** (-3 * t / 0.12))
        y += 0.35 * D.band(rng.standard_normal(n), sr, 100.0, 1600.0) * np.exp(-t / 0.01)
        y = np.tanh(1.8 * y) / 1.8
    else:
        n = D.ns(0.3, sr)
        t = D.tvec(n, sr)
        f = tune * 310.0 * (1.0 + 0.06 * np.exp(-t / 0.01))
        ph = D.phase(f, n, sr)
        y = (np.sin(D.TWO_PI * ph) * 10.0 ** (-3 * t / 0.16) + 0.5 * np.sin(D.TWO_PI * 1.59 * ph) * 10.0 ** (-3 * t / 0.09)
             + 0.3 * np.sin(D.TWO_PI * 2.14 * ph) * 10.0 ** (-3 * t / 0.06))
        crack = D.band(rng.standard_normal(n), sr, 1400.0, 7000.0)
        y = 0.6 * y + 0.55 * crack / (D.rms(crack) + 1e-9) * np.exp(-t / 0.012) * 0.45
    y *= np.clip(t / 0.0006, 0, 1)
    return vel * y / (D.peak(y) + 1e-9)


# =========================================================================== drums: kit
@memo
def kick(sr, vel=0.9, f1=48.0, f0=150.0, tau=0.035, t60=0.42, click=0.25, drive=1.5, variant=0):
    rng = D.rng_for("kick", f1, f0, variant)
    n = D.ns(t60 * 1.15, sr)
    t = D.tvec(n, sr)
    f = f1 + (f0 - f1) * np.exp(-t / tau)
    body = np.sin(D.TWO_PI * D.phase(f, n, sr)) * 10.0 ** (-3 * t / t60)
    cl = D.band(rng.standard_normal(n), sr, 800.0, 5000.0) * np.exp(-t / 0.003)
    y = body + click * cl / (D.peak(cl) + 1e-9)
    y = np.tanh(drive * y * np.clip(t / 0.0012, 0, 1)) / math.tanh(drive)
    return vel * y


@memo
def snare(sr, vel=0.9, tone=185.0, snappy=0.8, t60=0.2, variant=0):
    rng = D.rng_for("snare", tone, variant)
    n = D.ns(t60 * 1.3, sr)
    t = D.tvec(n, sr)
    f = tone * (1 + 0.3 * np.exp(-t / 0.01))
    body = 0.6 * np.sin(D.TWO_PI * D.phase(f, n, sr)) * 10.0 ** (-3 * t / 0.12)
    body += 0.25 * np.sin(D.TWO_PI * D.phase(f * 1.8, n, sr)) * 10.0 ** (-3 * t / 0.07)
    nz = D.band(rng.standard_normal(n), sr, 1500.0, 9000.0)
    nz /= D.rms(nz) + 1e-9
    y = body + snappy * 0.35 * nz * 10.0 ** (-3 * t / t60)
    y *= np.clip(t / 0.0006, 0, 1)
    return vel * y / (D.peak(y) + 1e-9)


@memo
def clap(sr, vel=0.9, variant=0, tail=0.07):
    rng = D.rng_for("clap", variant)
    n = D.ns(0.32, sr)
    t = D.tvec(n, sr)
    env = np.zeros(n)
    offs = (0.0, 0.009 + 0.002 * rng.random(), 0.018 + 0.002 * rng.random(), 0.026)
    for i, d in enumerate(offs):
        env += (0.8 if i < 3 else 1.0) * (t >= d) * np.exp(-np.clip(t - d, 0, None) / (0.0045 if i < 3 else tail))
    nz = D.band(rng.standard_normal(n), sr, 900.0, 3200.0, 2) + 0.25 * D.band(rng.standard_normal(n), sr, 3000.0, None)
    y = nz * env
    return vel * y / (D.peak(y) + 1e-9)


@memo
def hat(sr, vel=0.7, open_=False, variant=0):
    rng = D.rng_for("hat", open_, variant)
    n = D.ns(0.42 if open_ else 0.08, sr)
    t = D.tvec(n, sr)
    hi = min(10000.0, 0.45 * sr)
    nz = D.band(rng.standard_normal(n), sr, 6500.0 if sr < 30000 else 7500.0, None, 3)
    metal = np.zeros(n)
    for fr in (5180.0, 6120.0, 7330.0, 8470.0, 9150.0):
        if fr < hi:
            metal += np.sin(D.TWO_PI * fr * t + rng.random() * 6.28)
    y = nz / (D.rms(nz) + 1e-9) + 0.25 * metal
    env = 10.0 ** (-3 * t / (0.35 if open_ else 0.045)) * np.clip(t / 0.0006, 0, 1)
    y = y * env
    return vel * y / (D.peak(y) + 1e-9)


@memo
def shaker(sr, vel=0.6, length=0.07, variant=0, lo=4500.0):
    rng = D.rng_for("shaker", length, variant, lo)
    n = D.ns(length + 0.04, sr)
    t = D.tvec(n, sr)
    nz = D.band(rng.standard_normal(n), sr, lo, min(10500.0, 0.47 * sr), 2)
    env = np.sin(0.5 * math.pi * np.clip(t / 0.014, 0, 1)) ** 2 * 10.0 ** (-3 * np.clip(t - 0.014, 0, None) / length)
    y = nz * env
    return vel * y / (D.peak(y) + 1e-9)


@memo
def rain_shaker(sr, vel=0.6, variant=0):
    """Seed/rain shaker: a soft swell made of many tiny grains (a rainstick-like hiss)."""
    rng = D.rng_for("rainshaker", variant)
    n = D.ns(0.16, sr)
    t = D.tvec(n, sr)
    y = np.zeros(n)
    for _ in range(55):
        a = rng.integers(0, n - 200)
        g = rng.uniform(0.2, 1.0) * np.exp(-np.arange(200) / sr / rng.uniform(0.0008, 0.003))
        y[a:a + 200] += g * rng.standard_normal(200)
    y = D.band(y, sr, 2800.0, 9500.0)
    env = np.sin(math.pi * np.clip(t / 0.15, 0, 1)) ** 1.5
    y = y * env + 0.3 * D.band(rng.standard_normal(n), sr, 5000.0, None) * env * D.rms(y)
    return vel * y / (D.peak(y) + 1e-9)


@memo
def jingles(sr, vel=0.6, variant=0, count=6, fbase=3600.0, spread=0.012, t60=0.11, clank=0.0):
    """Jingle cluster (chimta jingles / small ankle bells): inharmonic tinkles, staggered."""
    rng = D.rng_for("jingle", variant, count, fbase)
    n = D.ns(t60 * 1.4 + spread + 0.02, sr)
    t = D.tvec(n, sr)
    y = np.zeros(n)
    for _ in range(count):
        d = rng.uniform(0, spread)
        f = fbase * rng.uniform(0.8, 1.25)
        tt = np.clip(t - d, 0, None)
        on = t >= d
        for r, a in ((1.0, 1.0), (1.53, 0.5), (2.47, 0.25)):
            if f * r < 0.45 * sr:
                y += on * a * rng.uniform(0.5, 1.0) * np.sin(D.TWO_PI * f * r * tt + rng.random() * 6) * 10.0 ** (-3 * tt / (t60 * rng.uniform(0.6, 1.2)))
    if clank:
        y += clank * D.modal(n, sr, [1130.0, 2870.0], [1.0, 0.6], [0.06, 0.04], rng)
    y += 0.15 * D.band(rng.standard_normal(n), sr, 5000.0, None) * np.exp(-t / 0.02)
    y *= np.clip(t / 0.0006, 0, 1)
    return vel * y / (D.peak(y) + 1e-9)


@memo
def snap(sr, vel=0.6, variant=0):
    rng = D.rng_for("snap", variant)
    n = D.ns(0.09, sr)
    t = D.tvec(n, sr)
    y = D.band(rng.standard_normal(n), sr, 1500.0, 3500.0) * np.exp(-t / 0.007)
    y += 0.3 * np.sin(D.TWO_PI * 2100.0 * t) * np.exp(-t / 0.01)
    y *= np.clip(t / 0.0005, 0, 1)
    return vel * y / (D.peak(y) + 1e-9)


@memo
def rim(sr, vel=0.6, variant=0):
    rng = D.rng_for("rim", variant)
    n = D.ns(0.07, sr)
    t = D.tvec(n, sr)
    y = D.modal(n, sr, [1700.0, 560.0, 3300.0], [1.0, 0.5, 0.3], [0.035, 0.05, 0.02], rng)
    y += 0.4 * D.band(rng.standard_normal(n), sr, 2000.0, 6000.0) * np.exp(-t / 0.002)
    return vel * y / (D.peak(y) + 1e-9)


@memo
def tom(sr, vel=0.8, f=110.0, variant=0):
    rng = D.rng_for("tom", f, variant)
    n = D.ns(0.5, sr)
    t = D.tvec(n, sr)
    ff = f * (1.0 + 0.4 * np.exp(-t / 0.05))
    y = np.sin(D.TWO_PI * D.phase(ff, n, sr)) * 10.0 ** (-3 * t / 0.42)
    y += 0.25 * D.band(rng.standard_normal(n), sr, None, 1000.0) * np.exp(-t / 0.02)
    y = np.tanh(1.3 * y * np.clip(t / 0.001, 0, 1))
    return vel * y / (D.peak(y) + 1e-9)


@memo
def crash(sr, vel=0.7, length=1.6, variant=0):
    rng = D.rng_for("crash", length, variant)
    n = D.ns(length, sr)
    t = D.tvec(n, sr)
    nz = D.band(rng.standard_normal(n), sr, 3500.0, None, 2)
    metal = np.zeros(n)
    for _ in range(16):
        fr = rng.uniform(3000.0, 0.44 * sr)
        metal += np.sin(D.TWO_PI * (fr * t + rng.random()))
    y = nz / (D.rms(nz) + 1e-9) + 0.06 * metal
    env = 10.0 ** (-3 * t / length) * np.clip(t / 0.002, 0, 1) * (0.7 + 0.3 * np.exp(-t / 0.08))
    y = y * env
    return vel * y / (D.peak(y) + 1e-9)


@memo
def thunder_hit(sr, vel=0.9, variant=0, length=2.2):
    """Thunder-like low hit: deep falling boom + rolling brown rumble + a soft crack."""
    rng = D.rng_for("thunder-hit", variant)
    n = D.ns(length, sr)
    t = D.tvec(n, sr)
    f = 34.0 + 30.0 * np.exp(-t / 0.08)
    boom = np.sin(D.TWO_PI * D.phase(f, n, sr)) * 10.0 ** (-3 * t / 1.2) * np.clip(t / 0.004, 0, 1)
    rum = D.noise(n, rng, -6.0, 25.0, 220.0, 2, sr)
    roll = D.smooth_rand(n, sr, 7.0, rng, 0.4, 1.0)
    rum *= roll * (1 - np.exp(-t / 0.03)) * 10.0 ** (-3 * t / 1.7)
    crack = D.band(rng.standard_normal(n), sr, 250.0, 2500.0) * np.exp(-t / 0.03) * 0.5
    y = boom + 0.5 * rum / (D.peak(rum) + 1e-9) + 0.25 * crack / (D.rms(crack) + 1e-9) * 0.2
    y = np.tanh(1.5 * y) / 1.5
    y *= np.clip((length - t) / 0.3, 0, 1)
    return vel * y / (D.peak(y) + 1e-9)
