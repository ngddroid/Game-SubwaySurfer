"""music.py - loop sequencer, notation parsers and stem mastering for the music tracks.

Loops are rendered *circularly*: the buffer is exactly 16 bars long, every note is placed with
wrap-around (anything ringing past bar 16 lands on bar 1, exactly as when the file repeats), and
all stem processing is either memoryless (gains, saturation curves) or circular (FFT filters,
convolution reverb, closed-form feedback delays, chorus with loop-synchronised LFOs). So the four
stems are sample-aligned, equally long and continuous across the loop point by construction.
"""
import math

import numpy as np

import dsp as D

SR = 22050
STEMS = ("drums", "bass", "harmony", "lead")

# =========================================================================== notation
_PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
QUAL = {
    "": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11),
    "m9": (0, 3, 7, 10, 14), "9": (0, 4, 7, 10, 14), "maj9": (0, 4, 7, 11, 14), "sus4": (0, 5, 7),
    "sus2": (0, 2, 7), "7sus4": (0, 5, 7, 10), "add9": (0, 4, 7, 14), "5": (0, 7), "6": (0, 4, 7, 9),
    "m6": (0, 3, 7, 9), "madd9": (0, 3, 7, 14),
}


def note(s):
    """'C#5' / 'Bb3' -> MIDI number."""
    s = s.strip()
    pc = _PC[s[0].upper()]
    i = 1
    while i < len(s) and s[i] in "#b":
        pc += 1 if s[i] == "#" else -1
        i += 1
    return pc + 12 * (int(s[i:]) + 1)


def chord(sym):
    """'Bbmaj7' -> (root pitch class, intervals)."""
    pc = _PC[sym[0]]
    i = 1
    while i < len(sym) and sym[i] in "#b":
        pc += 1 if sym[i] == "#" else -1
        i += 1
    return pc % 12, QUAL[sym[i:]]


def prog(bars, bpb=4):
    """['G', 'C', 'G Em', ...] (one string per bar, split evenly) -> chord segments."""
    segs = []
    for b, s in enumerate(bars):
        names = s.split()
        d = bpb / len(names)
        for k, nm in enumerate(names):
            r, iv = chord(nm)
            segs.append(dict(beat=b * bpb + k * d, dur=d, root=r, ivs=iv, name=nm))
    return segs


def chord_at(segs, beat):
    total = segs[-1]["beat"] + segs[-1]["dur"]
    b = beat % total
    for s in segs:
        if s["beat"] - 1e-9 <= b < s["beat"] + s["dur"] - 1e-9:
            return s
    return segs[-1]


def pc_note(pc, lo):
    """Lowest MIDI note >= lo with pitch class pc."""
    return lo + ((pc - lo) % 12)


def voicing(seg, prev=None, lo=55, hi=76, size=4, drop5=False):
    """Close voicing of a chord with smooth voice-leading from `prev`."""
    pcs = [(seg["root"] + iv) % 12 for iv in seg["ivs"]]
    if drop5 and len(pcs) > 4:
        pcs = [p for j, p in enumerate(pcs) if seg["ivs"][j] != 7]
    best, bc = None, 1e9
    center = (lo + hi) / 2.0
    for inv in range(len(pcs)):
        order = pcs[inv:] + pcs[:inv]
        for start in range(lo, lo + 12):
            if start % 12 != order[0]:
                continue
            notes = [start]
            j = 1
            while len(notes) < size:
                p = order[j % len(order)]
                nx = notes[-1] + 1
                while nx % 12 != p:
                    nx += 1
                notes.append(nx)
                j += 1
            if notes[-1] > hi:
                continue
            if prev:
                a, b = sorted(notes), sorted(prev)
                cost = sum(abs(x - y) for x, y in zip(a, b)) + 0.1 * abs(np.mean(notes) - center)
            else:
                cost = abs(np.mean(notes) - center)
            if cost < bc:
                best, bc = notes, cost
    return best


def mel(s, bpb=4):
    """Melody notation: bars split by '|', tokens NOTE.len[flags] with len in 16ths.
    'r.4' rest, '-.4' tie. Flags: s = slide (meend) from previous note, g = grace note from above,
    v = vibrato/gamak. Returns [dict(beat, dur, m, slide, grace, vib, prev)]."""
    ev = []
    beat = 0.0
    prev = None
    for bi, bar in enumerate(s.split("|")):
        tot = 0
        for tok in bar.split():
            name, rest = tok.split(".")
            k = 0
            while k < len(rest) and rest[k].isdigit():
                k += 1
            L = int(rest[:k])
            fl = rest[k:]
            if name == "r":
                pass
            elif name == "-":
                ev[-1]["dur"] += L / 4.0
            else:
                m = note(name)
                ev.append(dict(beat=beat, dur=L / 4.0, m=m, slide="s" in fl, grace="g" in fl, vib="v" in fl,
                               prev=prev))
                prev = m
            beat += L / 4.0
            tot += L
        if tot != bpb * 4:
            raise ValueError("bar %d has %d sixteenths: %s" % (bi + 1, tot, bar))
    return ev


VEL = {"X": 1.0, "x": 0.8, "o": 0.6, "g": 0.4, ".": 0.0}


def steps(pat):
    """16th-step pattern string ('X'=1, 'x'=.8, 'o'=.6, 'g'=.4, '.'=rest; spaces ignored)."""
    p = pat.replace(" ", "")
    return [(i, VEL[c]) for i, c in enumerate(p) if VEL[c] > 0]


# =========================================================================== sequencer
class Part:
    def __init__(self, loop, stem, name, level, send, human_ms, vel_var):
        self.loop = loop
        self.stem = stem
        self.name = name
        self.level = level
        self.send = send
        self.human = human_ms / 1000.0 * loop.sr
        self.vel_var = vel_var
        self.rng = D.rng_for(loop.name, stem, name)
        self.buf = np.zeros(loop.L)

    def v(self, vel):
        return float(np.clip(vel * (1.0 + self.vel_var * self.rng.uniform(-1, 1)), 0.05, 1.0))

    def add(self, sig, beat, gain=1.0, offset=0.0, human=True):
        lp = self.loop
        pos = lp.at(beat) + offset * lp.sr
        if human and self.human > 0:
            pos += float(np.clip(self.rng.normal(0, self.human), -2.5 * self.human, 2.5 * self.human))
        D.place(self.buf, sig, int(round(pos)), gain, wrap=True)


class Loop:
    def __init__(self, name, bpm, bars=16, swing=0.0, sr=SR):
        self.name = name
        self.sr = sr
        self.spb = int(round(sr * 60.0 / bpm))  # integer samples per beat -> exact grid
        self.bpm_nominal = bpm
        self.bpm = sr * 60.0 / self.spb
        self.beats = bars * 4
        self.bars = bars
        self.L = self.spb * self.beats
        self.swing = swing  # delay of off-beat 16ths, as a fraction of a 16th
        self.parts = []
        self._ir = {}

    def at(self, beat):
        q = beat * 4.0
        i = math.floor(q + 1e-6)
        if abs(q - i) < 1e-6 and i % 2 == 1:
            q += self.swing
        return q * self.spb / 4.0

    def sec(self, beats):
        return beats * self.spb / self.sr

    def part(self, stem, name, level, send=0.12, human_ms=3.0, vel_var=0.06):
        p = Part(self, stem, name, level, send, human_ms, vel_var)
        self.parts.append(p)
        return p

    def ir_spec(self, rt60=1.4, predelay=0.02, bright=0.9, hf_ratio=0.45):
        key = (rt60, predelay, bright, hf_ratio)
        if key not in self._ir:
            ir = D.make_ir(self.sr, rt60=rt60, predelay=predelay, rng=D.rng_for(self.name, "ir", key),
                           bright=bright, hf_ratio=hf_ratio)
            self._ir[key] = np.fft.rfft(ir, self.L)
        return self._ir[key]

    def lfo(self, rate_hz, ph=0.0):
        r = D.snap_rate(rate_hz, self.L, self.sr)
        return np.sin(D.TWO_PI * r * np.arange(self.L) / self.sr + ph)

    def duck(self, beats, depth=0.5, attack=0.004, release_beats=0.45, curve=1.6):
        """Sidechain-style gain curve (periodic) from trigger beats (e.g. kick positions)."""
        L = self.L
        red = np.zeros(L)
        rel = int(release_beats * self.spb)
        att = max(1, int(attack * self.sr))
        k = np.arange(-att, rel)
        shape = np.where(k < 0, 1.0 + k / att, (1.0 - np.clip(k / rel, 0, 1)) ** curve)
        for b in beats:
            p = int(round(self.at(b)))
            idx = (p + k) % L
            red[idx] = np.maximum(red[idx], shape)
        return 1.0 - depth * red

    def mix(self, rt60=1.4, predelay=0.02, bright=0.9):
        """Balance parts by active RMS, add per-stem reverb returns (circular). -> {stem: array}."""
        spec = self.ir_spec(rt60, predelay, bright)
        out = {}
        for st in STEMS:
            dry = np.zeros(self.L)
            send = np.zeros(self.L)
            for p in self.parts:
                if p.stem != st:
                    continue
                y = p.buf - p.buf.mean()
                g = D.db2lin(p.level) / max(active_rms(y, self.sr), 1e-9)
                dry += g * y
                send += g * p.send * y
            wet = D.circ_conv(send, spec) if np.any(send) else 0.0
            out[st] = dry + wet
        return out


def active_rms(x, sr, win=0.2, floor_db=-40.0):
    w = max(1, int(win * sr))
    k = max(1, len(x) // w)
    r = np.sqrt(np.mean(x[:k * w].reshape(k, w) ** 2, axis=1))
    if r.max() <= 0:
        return 0.0
    act = r[r > r.max() * D.db2lin(floor_db)]
    return float(np.sqrt(np.mean(act ** 2)))


# =========================================================================== mastering
def master(loop, stems, levels, target_lufs=-13.5, ceiling_db=-1.2, crest=None):
    """Turn raw stems into the shipped stems.

    1. circular high-pass (DC/rumble) per stem, set each stem to its target active RMS;
    2. per-stem crest-factor control (soft knee, 4x oversampled) so transients don't dominate;
    3. one common gain so the full 4-stem sum hits target_lufs;
    4. one shared look-ahead limiter gain curve computed on the sum and applied to every stem,
       so the in-game sum peaks <= ceiling while partial mixes keep their exact balance;
    5. iterate 3-4 and finally quantise (deterministic TPDF dither) and verify on int16 data."""
    sr = loop.sr
    crest = crest or {}
    y = {}
    for s in STEMS:
        x = D.filt(stems[s], sr, [("hp", 28.0, 0.7071)], circular=True)
        x = x * (D.db2lin(levels[s]) / max(active_rms(x, sr), 1e-9))
        c = crest.get(s)
        if c is not None:
            r = active_rms(x, sr)
            ceil = r * D.db2lin(c)
            if D.peak(x) > ceil:
                th = ceil * 0.6
                xu = _os_soft(x, th, ceil)
                x = xu
        y[s] = x
    tot = sum(y[s] for s in STEMS)
    g = D.db2lin(target_lufs - D.lufs(tot, sr))
    ceiling = D.db2lin(ceiling_db)
    gl = np.ones(loop.L)
    for _ in range(4):
        mixd = tot * g
        gl = D.limiter_gain(mixd, sr, ceiling, look=0.004, hold=0.05, circular=True)
        l_now = D.lufs(mixd * gl, sr)
        if abs(l_now - target_lufs) < 0.1:
            break
        g *= D.db2lin(target_lufs - l_now)
        g = min(g, 8.0)
    gl = D.limiter_gain(tot * g, sr, ceiling, look=0.004, hold=0.05, circular=True)
    final = {s: y[s] * g * gl for s in STEMS}
    # per-stem safety (a stem alone can't exceed the ceiling either)
    for s in STEMS:
        if D.peak(final[s]) > ceiling:
            final[s] = final[s] * D.limiter_gain(final[s], sr, ceiling, circular=True)
    q = {s: D.quantize(final[s], seed=hash_seed(loop.name, s)) for s in STEMS}
    qs = sum(q[s].astype(np.int64) for s in STEMS)
    pk = np.max(np.abs(qs)) / 32768.0
    lim = D.db2lin(-1.0)
    if pk > lim:  # numerical safety net (dither + rounding); scale everything down slightly
        k = lim / pk * 0.995
        final = {s: final[s] * k for s in STEMS}
        q = {s: D.quantize(final[s], seed=hash_seed(loop.name, s)) for s in STEMS}
    info = dict(gain_db=D.lin2db(g), max_gr_db=-D.lin2db(float(gl.min())),
                gr_mean_db=-float(np.mean(20 * np.log10(gl))))
    return q, info


def _os_soft(x, th, ceil, os=4):
    n = len(x)
    X = np.fft.rfft(x)
    Xu = np.zeros(n * os // 2 + 1, complex)
    Xu[:len(X)] = X
    xu = np.fft.irfft(Xu, n * os) * os
    yu = D.soft_knee(xu, th, ceil)
    Y = np.fft.rfft(yu)[:len(X)] / os
    return np.fft.irfft(Y, n)


def hash_seed(*keys):
    import zlib
    return zlib.crc32("|".join(map(str, keys)).encode()) & 0x7FFFFFFF
