"""songs.py - the seven Monsoon Market music loops (original compositions, Indian-fusion pop).

Each track is 16 bars of 4/4 rendered as four stems (drums, bass, harmony, lead). Melodies use the
notation in music.mel(): NOTE.len (16ths) with s = meend slide, g = kan grace note, v = gamak.
All melodies, grooves and progressions here were written for Comet Couriers.
"""
import numpy as np

import dsp as D
import inst as I
from music import Loop, chord_at, mel, note, pc_note, prog, steps, voicing

SR = 22050


# =========================================================================== shared helpers
def drum_line(part, pat_for_bar, fn, bars=16, vel_scale=1.0):
    for bar in range(bars):
        pat = pat_for_bar(bar) if callable(pat_for_bar) else pat_for_bar
        if not pat:
            continue
        for st, v in steps(pat):
            part.add(fn(int(part.rng.integers(0, 4))), bar * 4 + st / 4.0, gain=part.v(v * vel_scale))


def tabla_line(part, pat_for_bar, f0, bf=92.0, bars=16, bend=4.0):
    for bar in range(bars):
        toks = pat_for_bar(bar).split()
        assert len(toks) == 16, toks
        for i, tok in enumerate(toks):
            if tok == ".":
                continue
            v = 0.72
            if tok.endswith("!"):
                v, tok = 1.0, tok[:-1]
            elif tok.endswith("_"):
                v, tok = 0.4, tok[:-1]
            b = 0.0
            if tok.endswith("b"):
                b, tok = bend, tok[:-1]
                tok = "ge" if tok == "ge" else tok
            sig = I.tabla(tok, f0, SR, 1.0, variant=int(part.rng.integers(0, 6)), bayan_f=bf, bend=b)
            part.add(sig, bar * 4 + i / 4.0, gain=part.v(v))


def bass_line(lp, part, P, pattern, fn, lo=33, bars=16, legato=0.92):
    """pattern: [(step16, len16, degree, vel)], degree in R O 5 b7 3 A (approach next root)."""
    for bar in range(bars):
        for st, ln, deg, v in pattern(bar) if callable(pattern) else pattern:
            beat = bar * 4 + st / 4.0
            seg = chord_at(P, beat)
            r = pc_note(seg["root"], lo)
            if deg == "R":
                m = r
            elif deg == "O":
                m = r + 12
            elif deg == "5":
                m = r + (6 if 6 in seg["ivs"] else 7)
            elif deg == "b7":
                m = r + 10
            elif deg == "3":
                m = r + (3 if 3 in seg["ivs"] else 4)
            elif deg == "A":
                nr = pc_note(chord_at(P, (bar + 1) * 4)["root"], lo)
                m = nr - 1 if bar % 2 == 0 else nr + 2
                if m == r:
                    m = r + 7
            else:
                raise ValueError(deg)
            part.add(fn(m, round(lp.sec(ln / 4.0) * legato, 3)), beat, gain=part.v(v))


def chords(P, lo=55, hi=76, size=4):
    out = []
    prev = None
    for seg in P:
        vc = voicing(seg, prev, lo, hi, size)
        out.append((seg, vc))
        prev = vc
    return out


def slide_amt(e, limit=5):
    if not e["slide"] or e["prev"] is None:
        return 0.0
    return float(np.clip(e["prev"] - e["m"], -limit, limit))


def taraf(lp, x, pcs, base=50, mix=0.22, t60=1.4):
    """Sympathetic-string shimmer: circular convolution with a bank of decaying resonances
    tuned to the scale (sitar 'taraf' strings)."""
    n = D.ns(t60 * 1.1, lp.sr)
    t = D.tvec(n, lp.sr)
    ir = np.zeros(n)
    rng = D.rng_for(lp.name, "taraf")
    for o in (12, 24):
        for pc in pcs:
            f = D.midi_hz(pc_note(pc, base + o))
            ir += np.sin(D.TWO_PI * f * t + rng.random() * 6.28) * 10.0 ** (-3 * t / t60)
    ir *= np.clip(t / 0.01, 0, 1)
    ir /= np.sqrt(np.sum(ir ** 2))
    wet = D.circ_conv(x, np.fft.rfft(ir, lp.L))
    return x + mix * wet * D.rms(x) / (D.rms(wet) + 1e-12)


def tame(x, shelf_db=-4.0, fc=4500.0, lp_hz=8500.0):
    """Soften bright plucked leads: high shelf cut plus a gentle top-octave low-pass (circular)."""
    return D.filt(x, SR, [("highshelf", fc, 0.7071, shelf_db), ("lp", lp_hz, 0.7071)])


def play_sitar(lp, part, events, vel=0.85, oct_=0, bars=None):
    for e in events:
        if bars and not (bars[0] <= e["beat"] / 4 < bars[1]):
            continue
        dur = round(lp.sec(e["dur"]), 3)
        y = I.sitar(e["m"] + oct_, dur, SR, 1.0, slide_amt(e), 2 if e["grace"] else 0,
                    bool(e["vib"] or e["dur"] >= 2.0), variant=int(part.rng.integers(0, 3)))
        acc = 1.08 if abs(e["beat"] % 4) < 1e-6 else 1.0
        part.add(y, e["beat"], gain=part.v(vel * acc))


def play_synth_lead(lp, part, events, vel=0.8, oct_=-12, bars=None):
    for e in events:
        if bars and not (bars[0] <= e["beat"] / 4 < bars[1]):
            continue
        dur = round(lp.sec(e["dur"]) * 0.92, 3)
        part.add(I.synth_lead(e["m"] + oct_, dur, SR, 1.0, slide_amt(e)), e["beat"], gain=part.v(vel))


# =========================================================================== menu - market morning
def menu():
    lp = Loop("menu", 112, swing=0.06)
    P = prog(["G", "C", "G", "D", "G", "C", "Em", "D", "C", "D", "Bm", "Em", "C", "D", "G Em", "C D"])
    M = mel("D5.2 D5.2 G5.2 r.2 B5.2 A5.2 G5.4 | E5.2 E5.2 G5.2 r.2 C6.2 B5.2 G5.4 |"
            " D5.2 D5.2 G5.2 A5.2 B5.2 D6.2 B5.2 A5.2 | A5.6 G5.2 F#5.4 D5.4 |"
            " D5.2 D5.2 G5.2 r.2 B5.2 A5.2 G5.4 | E5.2 E5.2 G5.2 r.2 C6.2 D6.2 E6.4 |"
            " D6.2 B5.2 G5.2 B5.2 E5.4 G5.4 | F#5.2 G5.2 A5.2 B5.2 A5.8s |"
            " G5.4 E5.2 G5.2 C6.4 B5.4 | A5.4 F#5.2 A5.2 D6.4 C6.4 | B5.4 F#5.2 B5.2 D6.2 C6.2 B5.4 | G5.6 F#5.2 E5.8v |"
            " E6.2 D6.2 C6.2 D6.2 E6.4 G5.4 | F#6.2 E6.2 D6.2 E6.2 F#6.4 A5.4 | G6.4 D6.2 B5.2 E6.4 B5.4 |"
            " C6.2 B5.2 A5.2 G5.2 F#5.4 A5.4")
    # ---- drums: tabla + soft kick + claps + shaker
    tb = lp.part("drums", "tabla", -19.0, send=0.10, human_ms=4)
    A = "dha! . te_ te_ na . ge na dha! . te_ te_ na ge_ na ."
    F = "dha! . te_ te_ na . ge na dha te_ te_ dha na! dha na! dha!"
    tabla_line(tb, lambda b: F if b % 4 == 3 else A, f0=392.0, bf=98.0)
    kp = lp.part("drums", "kick", -21.0, send=0.02, human_ms=1.5)
    drum_line(kp, "X.....o.X.......", lambda v: I.kick(SR, 1.0, 50.0, 140.0, 0.03, 0.35, 0.15, 1.3, v % 2))
    cp = lp.part("drums", "clap", -23.0, send=0.18, human_ms=2.5)
    drum_line(cp, lambda b: "....X.......X.xX" if b % 8 == 7 else "....X.......X...", lambda v: I.clap(SR, 1.0, v))
    sh = lp.part("drums", "shaker", -30.0, send=0.05, human_ms=3)
    drum_line(sh, "xoxoxoxoxoxoxoxo", lambda v: I.shaker(SR, 1.0, 0.06, v))
    # ---- bass: bouncy round bass
    bs = lp.part("bass", "bass", -18.0, send=0.02, human_ms=2)
    pat = [(0, 3, "R", 1.0), (3, 3, "R", 0.7), (6, 2, "O", 0.8), (8, 3, "R", 0.95), (11, 3, "5", 0.75), (14, 2, "A", 0.8)]
    bass_line(lp, bs, P, pat, lambda m, d: I.bass_round(m, d, SR, 1.0, 0.7), lo=33)
    # ---- harmony: buzzy plucked arpeggios + soft harmonium bed
    ar = lp.part("harmony", "pluck", -22.0, send=0.2, human_ms=3)
    order = [0, 2, 1, 3, 0, 2, 1, 3]
    for seg, vc in chords(P, 55, 74):
        nb = int(round(seg["dur"] * 2))
        for k in range(nb):
            b = seg["beat"] + k * 0.5
            i = order[int(round(b * 2)) % 8]
            ar.add(I.pluck_buzz(vc[i], SR, 1.0, int(ar.rng.integers(0, 3))), b, gain=ar.v(0.85 if k % 2 == 0 else 0.62))
    hm = lp.part("harmony", "harmonium", -27.0, send=0.25, human_ms=0)
    for seg, vc in chords(P, 52, 70):
        hm.add(_chord_sum(I.harmonium, vc, lp.sec(seg["dur"]) * 0.98, 0.9), seg["beat"], human=False)
    ar.buf = D.filt(ar.buf, SR, [("peak", 2600.0, 1.0, 2.0), ("hp", 160.0, 0.7)])
    hm.buf = D.chorus(hm.buf, SR, 0.5, 1.8, 10.0, 2, 0.4)
    # ---- lead: sitar-like hook + light bells
    si = lp.part("lead", "sitar", -18.5, send=0.18, human_ms=2)
    play_sitar(lp, si, M, 0.9)
    si.buf = taraf(lp, si.buf, [7, 9, 11, 0, 2, 4, 6], base=43, mix=0.2)
    si.buf = si.buf + D.echo(si.buf, SR, lp.sec(0.75), fb=0.25, wet=0.16, damp=3500.0)
    si.buf = tame(si.buf)
    gl = lp.part("lead", "bells", -27.0, send=0.3, human_ms=1.5)
    for e in M:
        if 4 <= e["beat"] / 4 < 8 or 12 <= e["beat"] / 4 < 16:
            gl.add(I.glock(e["m"] + 12, SR, 1.0, 0.9), e["beat"], gain=gl.v(0.8))
    stems = lp.mix(rt60=1.3, predelay=0.02)
    return lp, stems, dict(drums=-16.5, bass=-17.0, harmony=-21.5, lead=-19.0)


def _chord_sum(fn, vc, dur, vel, **kw):
    ys = [fn(m, round(dur, 3), SR, vel, **kw) for m in vc]
    n = max(len(y) for y in ys)
    return sum(D.fit(y, n) for y in ys) / len(ys) ** 0.6


# =========================================================================== spice - sunset bazaar (main gameplay)
def spice():
    lp = Loop("spice", 118, swing=0.0)
    P = prog(["D", "D", "C", "D", "D", "D", "C", "A", "G", "A", "D", "Bm", "G", "A", "C", "A"])
    M = mel("D5.2 D5.1 r.1 F#5.2 r.1 E5.1 D5.2 E5.2 F#5.4 | A5.3 G5.1 F#5.2 E5.2 D5.4 r.4 |"
            " C5.2 C5.1 r.1 E5.2 r.1 D5.1 C5.2 D5.2 E5.4 | G5.3 F#5.1 E5.2 C5.2 D5.8v |"
            " D5.2 D5.1 r.1 F#5.2 r.1 E5.1 D5.2 E5.2 F#5.4 | A5.3 B5.1 C6.2 B5.2 A5.4 F#5.4 |"
            " G5.2 G5.1 r.1 E5.2 r.1 G5.1 C6.2 B5.2 G5.4 | A5.4 C#6.2 B5.2 A5.4 E5.4 |"
            " D6.1 C6.1 B5.1 A5.1 B5.2 D6.2 G5.4 B5.4 | E6.1 D6.1 C#6.1 B5.1 C#6.2 E6.2 A5.4 C#6.4 |"
            " D6.6s C6.2 A5.4 F#5.4 | B5.4 A5.2 F#5.2 D5.4 F#5.4 |"
            " G5.2 G5.1 r.1 B5.2 r.1 A5.1 G5.2 A5.2 B5.4 | C#6.3 B5.1 A5.2 G5.2 A5.4 E5.4 |"
            " C6.2 C6.1 r.1 E6.2 r.1 D6.1 C6.2 D6.2 E6.4 | D6.3 C#6.1 B5.2 A5.2 G5.2 F#5.2 E5.4")
    kick_pat = lambda b: "X.....x...X..x.." if b % 2 else "X.....x...X....."
    kp = lp.part("drums", "kick", -18.0, send=0.02, human_ms=0.5)
    drum_line(kp, kick_pat, lambda v: I.kick(SR, 1.0, 46.0, 160.0, 0.032, 0.42, 0.3, 1.6, v % 2))
    sn = lp.part("drums", "snare", -22.0, send=0.16, human_ms=1)
    drum_line(sn, lambda b: "....X.......X..o" if b % 4 == 3 else "....X.......X...", lambda v: I.snare(SR, 1.0, 190.0, 0.8, 0.18, v))
    cp = lp.part("drums", "clap", -24.0, send=0.2, human_ms=1.5)
    drum_line(cp, "....X.......X...", lambda v: I.clap(SR, 1.0, v))
    tb = lp.part("drums", "tabla", -19.5, send=0.1, human_ms=3)
    A = "dha! . te te na . geb! . dha . te te na! ge na ."
    B = "dha! . te te na . geb! . dha te te dha na! dha geb! ."
    tabla_line(tb, lambda b: B if b % 4 == 3 else A, f0=294.0, bf=90.0, bend=4.0)
    hh = lp.part("drums", "hats", -29.0, send=0.04, human_ms=1.5)
    drum_line(hh, "..x...x...x...x.", lambda v: I.hat(SR, 1.0, False, v))
    sh = lp.part("drums", "shaker", -30.0, send=0.04, human_ms=2.5)
    drum_line(sh, "xoxoxoxoxoxoxoxo", lambda v: I.shaker(SR, 1.0, 0.055, v))
    kicks = [b * 4 + s / 4.0 for b in range(16) for s, _ in steps(kick_pat(b))]
    # ---- bass: electro sub with glides (tresillo 3-3-2)
    bs = lp.part("bass", "sub", -18.0, send=0.0, human_ms=0.5)
    pat = [(0, 3, "R", 1.0), (3, 3, "R", 0.75), (6, 2, "O", 0.85), (8, 3, "R", 0.95), (11, 3, "b7", 0.75), (14, 2, "O", 0.8)]
    for bar in range(16):
        prevm = None
        for st, ln, deg, v in pat:
            beat = bar * 4 + st / 4.0
            seg = chord_at(P, beat)
            r = pc_note(seg["root"], 33)
            m = {"R": r, "O": r + 12, "b7": r + (10 if seg["ivs"][1] != 3 else 7)}[deg]
            sl = float(np.clip(prevm - m, -12, 12)) if (prevm is not None and deg == "O" and st == 14) else 0.0
            bs.add(I.bass_sub(m, round(lp.sec(ln / 4.0) * 0.9, 3), SR, 1.0, sl), beat, gain=bs.v(v))
            prevm = m
    bs.buf *= lp.duck(kicks, depth=0.3, release_beats=0.35)
    # ---- harmony: tanpura drone + harmonium + (bars 9-16) synth pluck arps
    tp = lp.part("harmony", "tanpura", -24.0, send=0.25, human_ms=6)
    for bar in range(16):
        for k, m in enumerate((57, 62, 62, 50)):
            tp.add(I.tanpura(m, SR, 1.0, (bar + k) % 3), bar * 4 + k, gain=tp.v(0.8))
    hm = lp.part("harmony", "harmonium", -24.0, send=0.22, human_ms=0)
    for seg, vc in chords(P, 57, 74):
        hm.add(_chord_sum(I.harmonium, vc, lp.sec(seg["dur"]) * 0.97, 0.9), seg["beat"], human=False)
    hm.buf = D.chorus(hm.buf, SR, 0.4, 1.5, 9.0, 2, 0.35) * lp.duck(kicks, depth=0.2, release_beats=0.4)
    pl = lp.part("harmony", "pluck", -25.0, send=0.18, human_ms=1)
    order = [0, 1, 2, 3, 2, 1, 2, 3]
    for seg, vc in chords(P, 62, 81):
        if seg["beat"] < 32:
            continue
        for k in range(int(seg["dur"] * 4)):
            b = seg["beat"] + k * 0.25
            pl.add(I.synth_pluck(vc[order[k % 8]], SR, 1.0, 2800.0, 1.8, 0.3), b, gain=pl.v(0.9 if k % 4 == 0 else 0.6))
    pl.buf = pl.buf + D.echo(pl.buf, SR, lp.sec(0.75), 0.3, 0.25, 3000.0)
    # ---- lead: sitar hook (+ warm synth an octave below in the second half)
    si = lp.part("lead", "sitar", -18.0, send=0.16, human_ms=1.5)
    play_sitar(lp, si, M, 0.9)
    si.buf = taraf(lp, si.buf, [2, 4, 6, 7, 9, 11, 0], base=38, mix=0.25)
    si.buf = si.buf + D.echo(si.buf, SR, lp.sec(0.75), fb=0.28, wet=0.17, damp=3800.0)
    si.buf = tame(si.buf)
    sl = lp.part("lead", "synth", -25.0, send=0.18, human_ms=1)
    play_synth_lead(lp, sl, M, 0.8, -12, bars=(8, 16))
    stems = lp.mix(rt60=1.5, predelay=0.025)
    return lp, stems, dict(drums=-16.0, bass=-16.5, harmony=-21.5, lead=-18.5)


# =========================================================================== lantern - night-market lounge
def lantern():
    lp = Loop("lantern", 110, swing=0.12)
    P = prog(["Am9", "Dm9", "G7", "Cmaj7", "Fmaj7", "Dm7 E7", "Am9", "E7",
              "Fmaj7", "Em7", "Dm9", "Cmaj7", "Fmaj7", "Em7", "Dm9", "E7sus4 E7"])
    M = mel("r.2 E5.2 A5.4s G5.2 E5.2 G5.4 | F5.6 E5.2 D5.4 C5.4 | D5.2 B4.2 D5.4 G5.6 F5.2 | E5.12v r.4 |"
            " r.2 C5.2 F5.4s E5.2 C5.2 A5.4 | G5.4 F5.2 E5.2 D5.4 G#5.4 | A5.6 B5.2 C6.4 B5.4 | A5.4 G#5.4 E5.8v |"
            " C6.4 A5.2 G5.2 A5.8v | B5.4 G5.2 E5.2 G5.8 | A5.4 F5.2 D5.2 E5.2 F5.2 A5.4 | G5.6 E5.2 C5.8v |"
            " F5.2 A5.2 C6.4 B5.2 A5.2 F5.4 | E5.2 G5.2 B5.4 A5.2 G5.2 E5.4 | D5.2 F5.2 A5.4 G5.2 F5.2 E5.4 |"
            " B4.4 D5.4 E5.8s")
    kp = lp.part("drums", "kick", -22.0, send=0.02, human_ms=2)
    drum_line(kp, lambda b: "X.....o..o......" if b % 4 == 3 else "X.....o.........",
              lambda v: I.kick(SR, 1.0, 50.0, 120.0, 0.03, 0.32, 0.08, 1.2, v % 2))
    sn = lp.part("drums", "snap", -25.0, send=0.25, human_ms=3)
    drum_line(sn, "....x.......x...", lambda v: I.snap(SR, 1.0, v))
    tb = lp.part("drums", "tabla", -20.0, send=0.14, human_ms=5)
    A = "tun . . te_ na . ge_ . tin . te_ te_ na . ge_ ."
    B = "dhin . . te_ na . geb . tin . te_ te_ na ge_ na ."
    tabla_line(tb, lambda b: B if b % 2 else A, f0=330.0, bf=88.0, bend=3.0)
    sh = lp.part("drums", "shaker", -29.0, send=0.06, human_ms=4)
    drum_line(sh, "x.o.x.o.x.o.x.oo", lambda v: I.shaker(SR, 1.0, 0.08, v, 3800.0))
    bs = lp.part("bass", "upright", -18.0, send=0.04, human_ms=4)
    pat = [(0, 6, "R", 1.0), (6, 2, "5", 0.7), (8, 6, "O", 0.85), (14, 2, "A", 0.75)]
    bass_line(lp, bs, P, pat, lambda m, d: I.bass_upright(m, d, SR, 1.0), lo=33)
    ep = lp.part("harmony", "epiano", -22.0, send=0.22, human_ms=6)
    for seg, vc in chords(P, 52, 72):
        for off, d, v in ((0.0, 1.4, 0.8), (1.5, 0.9, 0.6), (3.5, 0.45, 0.5)):
            if off >= seg["dur"]:
                continue
            ep.add(_chord_sum(I.epiano, vc, lp.sec(min(d, seg["dur"] - off)), 1.0), seg["beat"] + off,
                   gain=ep.v(v))
    ep.buf = D.chorus(ep.buf, SR, 0.7, 2.2, 8.0, 2, 0.5)
    hm = lp.part("harmony", "harmonium", -27.0, send=0.3, human_ms=0)
    for seg, vc in chords(P, 57, 76):
        hm.add(_chord_sum(I.harmonium, vc, lp.sec(seg["dur"]) * 0.97, 0.8, fc=1700.0), seg["beat"], human=False)
    si = lp.part("lead", "sitar", -18.5, send=0.28, human_ms=3)
    play_sitar(lp, si, M, 0.85)
    si.buf = taraf(lp, si.buf, [9, 11, 0, 2, 4, 5, 7], base=45, mix=0.3)
    si.buf = si.buf + D.echo(si.buf, SR, lp.sec(0.75), fb=0.35, wet=0.2, damp=3000.0)
    si.buf = tame(si.buf)
    stems = lp.mix(rt60=1.9, predelay=0.03, bright=0.7)
    return lp, stems, dict(drums=-17.5, bass=-16.5, harmony=-20.5, lead=-18.5)


# =========================================================================== ghats - rainy riverside
def ghats():
    lp = Loop("ghats", 116, swing=0.05)
    P = prog(["E", "E", "C#m", "A", "E", "E", "A", "B", "C#m", "A", "E", "B", "C#m", "A", "F#m", "B"])
    M = mel("B4.4 E5.4g G#5.6s F#5.2 | E5.8v r.2 G#5.2 B5.2 C#6.2 | B5.6 G#5.2 E5.4 C#5.4 | E5.4 F#5.4 C#5.8v |"
            " B4.4 E5.4g G#5.6s B5.2 | C#6.6 B5.2 G#5.4 E5.4 | F#5.4 A5.4 C#6.4 B5.4 | F#5.12v D#5.4 |"
            " E6.6s D#6.2 C#6.4 B5.4 | C#6.6 B5.2 A5.4 E5.4 | G#5.4 B5.4 E6.8v | D#6.4 C#6.4 B5.8 |"
            " C#6.2 B5.2 G#5.4 E5.4 G#5.4 | A5.2 G#5.2 F#5.4 C#5.4 E5.4 | F#5.6 A5.2 C#6.4 B5.4 | A5.4 G#5.4 F#5.8s")
    kp = lp.part("drums", "kick", -21.0, send=0.02, human_ms=2)
    drum_line(kp, lambda b: "X.......X.....o." if b % 2 else "X.......X.......",
              lambda v: I.kick(SR, 1.0, 48.0, 120.0, 0.03, 0.36, 0.08, 1.2, v % 2))
    tb = lp.part("drums", "tabla", -20.0, send=0.15, human_ms=5)
    A = "dhin . . . na . te_ . dhin . . ge_ na . te_ ."
    B = "dhin . . te_ na . geb . dhin . te_ te_ na . na_ ."
    tabla_line(tb, lambda b: B if b % 4 == 3 else A, f0=330.0, bf=92.0, bend=3.0)
    rs = lp.part("drums", "rainshaker", -25.0, send=0.12, human_ms=4)
    drum_line(rs, "x.o.x.o.x.o.x.o.", lambda v: I.rain_shaker(SR, 1.0, v))
    rm = lp.part("drums", "rim", -30.0, send=0.2, human_ms=3)
    drum_line(rm, lambda b: "........x......." if b >= 8 else "", lambda v: I.rim(SR, 1.0, v))
    bs = lp.part("bass", "bass", -18.5, send=0.03, human_ms=3)
    pat = [(0, 8, "R", 1.0), (10, 2, "5", 0.7), (12, 4, "O", 0.8)]
    bass_line(lp, bs, P, pat, lambda m, d: I.bass_round(m, d, SR, 1.0, 0.35, 0.12), lo=33)
    tp = lp.part("harmony", "tanpura", -23.0, send=0.3, human_ms=8)
    for bar in range(16):
        for k, m in enumerate((59, 64, 64, 52)):
            tp.add(I.tanpura(m, SR, 1.0, (bar * 3 + k) % 3), bar * 4 + k, gain=tp.v(0.8))
    pd = lp.part("harmony", "pad", -25.0, send=0.35, human_ms=0)
    for seg, vc in chords(P, 56, 75):
        pd.add(I.pad(tuple(vc), round(lp.sec(seg["dur"]), 3), SR, 0.9, 1400.0, 0.5, 0.9), seg["beat"], human=False)
    pd.buf = D.chorus(pd.buf, SR, 0.3, 2.0, 12.0, 2, 0.4)
    hp_ = lp.part("harmony", "harp", -26.0, send=0.25, human_ms=4)
    for seg, vc in chords(P, 59, 80):
        for k in range(int(seg["dur"] * 2)):
            b = seg["beat"] + k * 0.5
            if b < 32 and k % 2:
                continue
            hp_.add(I.harp(vc[[0, 2, 1, 3, 2, 1, 3, 2][k % 8]], SR, 1.0, k % 3), b, gain=hp_.v(0.75))
    bn = lp.part("lead", "bansuri", -18.5, send=0.3, human_ms=2)
    for e in M:
        dur = round(lp.sec(e["dur"]) * 0.96, 3)
        bn.add(I.bansuri(e["m"], dur, SR, 1.0, slide_amt(e), 2 if e["grace"] else 0, True), e["beat"],
               gain=bn.v(0.9))
    bn.buf = bn.buf + D.echo(bn.buf, SR, lp.sec(0.75), fb=0.3, wet=0.14, damp=3000.0)
    stems = lp.mix(rt60=2.0, predelay=0.03, bright=0.75)
    return lp, stems, dict(drums=-17.5, bass=-17.0, harmony=-20.5, lead=-18.0)


# =========================================================================== kites - festival
def kites():
    lp = Loop("kites", 126, swing=0.14)
    P = prog(["C", "C", "Bb", "C", "C", "F", "Bb", "G", "F", "G", "C", "Am", "F", "G", "Bb", "G"])
    M = mel("G5.1 G5.1 G5.1 r.1 C6.2 G5.2 E6.2 D6.2 C6.4 | G5.1 G5.1 G5.1 r.1 C6.2 G5.2 E6.2 F6.2 E6.2 D6.2 |"
            " F5.1 F5.1 F5.1 r.1 Bb5.2 F5.2 D6.2 C6.2 Bb5.4 | C6.2 D6.2 E6.2 G6.2 E6.4 C6.4 |"
            " G5.1 G5.1 G5.1 r.1 C6.2 G5.2 E6.2 D6.2 C6.4 | A5.1 A5.1 A5.1 r.1 C6.2 A5.2 F6.2 E6.2 C6.4 |"
            " Bb5.1 Bb5.1 Bb5.1 r.1 D6.2 Bb5.2 F6.2 D6.2 Bb5.4 | B5.2 D6.2 G6.4 F6.2 D6.2 B5.4 |"
            " C6.2 A5.2 C6.2 F6.2 E6.2 C6.2 A5.4 | D6.2 B5.2 D6.2 G6.2 F6.2 D6.2 B5.4 |"
            " E6.2 C6.2 E6.2 G6.2 E6.2 D6.2 C6.4 | A5.4 C6.2 E6.2 D6.4 C6.4 |"
            " F6.1 F6.1 F6.1 r.1 E6.2 C6.2 A5.4 C6.4 | G6.1 G6.1 G6.1 r.1 F6.2 D6.2 B5.4 D6.4 |"
            " F6.2 D6.2 Bb5.2 D6.2 F6.4 G6.4 | G6.2 F6.2 D6.2 B5.2 G5.2 A5.2 B5.4")
    fill = lambda b: b % 4 == 3
    dg = lp.part("drums", "dagga", -17.5, send=0.08, human_ms=2)
    drum_line(dg, lambda b: "X.....x.X.x.X.X." if fill(b) else "X.....x.X..x..x.", lambda v: I.dhol("dagga", SR, 1.0, v % 3))
    tl = lp.part("drums", "tilli", -21.0, send=0.1, human_ms=2)
    drum_line(tl, lambda b: "..x.x..x..xoxoxX" if fill(b) else "..x.x..x..x.x..x", lambda v: I.dhol("tilli", SR, 1.0, v % 3))
    kp = lp.part("drums", "kick", -22.0, send=0.0, human_ms=0.5)
    drum_line(kp, "X.......X.......", lambda v: I.kick(SR, 1.0, 50.0, 150.0, 0.03, 0.35, 0.25, 1.5, v % 2))
    cp = lp.part("drums", "clap", -22.0, send=0.18, human_ms=1.5)
    drum_line(cp, "....X.......X...", lambda v: I.clap(SR, 1.0, v))
    ch = lp.part("drums", "chimta", -26.0, send=0.08, human_ms=2.5)
    drum_line(ch, "o.x.o.x.o.x.o.x.", lambda v: I.jingles(SR, 1.0, v, 5, 3500.0, 0.008, 0.09, 0.5))
    bs = lp.part("bass", "bass", -18.0, send=0.0, human_ms=1)
    pat = [(0, 2, "R", 1.0), (2, 2, "O", 0.75), (4, 2, "R", 0.9), (6, 2, "O", 0.75),
           (8, 2, "R", 0.95), (10, 2, "O", 0.75), (12, 2, "5", 0.85), (14, 2, "O", 0.8)]
    bass_line(lp, bs, P, pat, lambda m, d: I.bass_punch(m, d, SR, 1.0), lo=33, legato=0.85)
    kicks = [b * 4 + s for b in range(16) for s in (0, 2)]
    bs.buf *= lp.duck(kicks, depth=0.25, release_beats=0.3)
    hm = lp.part("harmony", "harmonium", -22.0, send=0.18, human_ms=2)
    for seg, vc in chords(P, 60, 79):
        for k in range(4):
            b = seg["beat"] + k + 0.5
            hm.add(_chord_sum(I.harmonium, vc, lp.sec(0.4), 1.0, fc=3000.0), b, gain=hm.v(0.85))
    pdp = lp.part("harmony", "pad", -27.0, send=0.3, human_ms=0)
    for seg, vc in chords(P, 55, 72):
        if seg["beat"] >= 32:
            pdp.add(I.pad(tuple(vc), round(lp.sec(seg["dur"]), 3), SR, 0.9, 2200.0, 0.15, 0.5), seg["beat"], human=False)
    tu = lp.part("lead", "tumbi", -18.0, send=0.12, human_ms=1.5)
    for e in M:
        dur = round(lp.sec(e["dur"]) * 0.9, 3)
        tu.add(I.tumbi(e["m"], dur, SR, 1.0, int(tu.rng.integers(0, 3))), e["beat"], gain=tu.v(0.9 if e["dur"] < 0.3 else 1.0))
    tu.buf = tu.buf + D.echo(tu.buf, SR, lp.sec(0.5), fb=0.2, wet=0.12, damp=4000.0)
    tu.buf = tame(tu.buf, -5.0, 4000.0, 8000.0)
    stems = lp.mix(rt60=1.2, predelay=0.015)
    return lp, stems, dict(drums=-15.5, bass=-17.0, harmony=-21.0, lead=-18.0)


# =========================================================================== temple - golden morning
def temple():
    lp = Loop("temple", 114, swing=0.0)
    P = prog(["F", "C", "Dm", "Bb", "F", "C", "Bb", "C", "Dm", "Bb", "F", "C", "Dm", "Bb", "Gm7", "Csus4 C"])
    M = mel("C5.2 F5.2 A5.2 C6.6 A5.4 | G5.2 C6.2 E6.6 D6.2 C6.4 | A5.2 D6.2 F6.6 E6.2 D6.4 | D6.4 C6.2 Bb5.2 A5.4 G5.4 |"
            " C5.2 F5.2 A5.2 C6.6 A5.4 | G5.2 C6.2 E6.6 F6.2 G6.4 | F6.4 D6.2 Bb5.2 D6.4 F6.4 | E6.6 D6.2 C6.4 G5.4 |"
            " F6.4 E6.2 D6.2 A5.4 D6.4 | D6.4 C6.2 Bb5.2 F5.4 Bb5.4 | C6.4 A5.2 C6.2 F6.8 | E6.4 G6.4 E6.4 C6.4 |"
            " D6.2 E6.2 F6.4 A6.4 F6.4 | G6.2 F6.2 D6.4 Bb5.4 D6.4 | C6.2 D6.2 Bb5.4 G5.4 Bb5.4 | C6.6 Bb5.2 G5.4 E5.4")
    kp = lp.part("drums", "kick", -21.0, send=0.03, human_ms=1.5)
    drum_line(kp, "X.......X.....o.", lambda v: I.kick(SR, 1.0, 50.0, 125.0, 0.03, 0.36, 0.1, 1.25, v % 2))
    tb = lp.part("drums", "tabla", -20.5, send=0.15, human_ms=4)
    A = "tun . . . na . . te_ tun . . . na . ge_ ."
    B = "tun . . . na . . te_ tun . te_ te_ na . geb ."
    tabla_line(tb, lambda b: B if b % 2 else A, f0=349.0, bf=95.0, bend=3.0)
    sh = lp.part("drums", "shaker", -30.0, send=0.05, human_ms=3)
    drum_line(sh, "xgogxgogxgogxgog", lambda v: I.shaker(SR, 1.0, 0.05, v))
    gh = lp.part("drums", "bells", -27.0, send=0.2, human_ms=3)
    drum_line(gh, "..x...x...x...x.", lambda v: I.jingles(SR, 1.0, v, 8, 5200.0, 0.02, 0.12))
    cl = lp.part("drums", "clap", -26.0, send=0.25, human_ms=2)
    drum_line(cl, lambda b: "....x.......x..." if b >= 8 else "", lambda v: I.clap(SR, 1.0, v, 0.05))
    bs = lp.part("bass", "bass", -18.5, send=0.03, human_ms=2)
    pat = [(0, 6, "R", 1.0), (6, 2, "R", 0.7), (8, 6, "O", 0.85), (14, 2, "5", 0.7)]
    bass_line(lp, bs, P, pat, lambda m, d: I.bass_round(m, d, SR, 1.0, 0.4, 0.1), lo=33)
    pd = lp.part("harmony", "pad", -23.0, send=0.35, human_ms=0)
    for seg, vc in chords(P, 53, 72):
        pd.add(I.pad(tuple(vc), round(lp.sec(seg["dur"]), 3), SR, 0.9, 1900.0, 0.3, 0.8, 11.0), seg["beat"], human=False)
    pd.buf = D.chorus(pd.buf, SR, 0.35, 2.2, 11.0, 2, 0.45)
    sa = lp.part("harmony", "santoor_arp", -23.5, send=0.25, human_ms=2.5)
    order = [0, 1, 2, 3, 4, 3, 2, 1]
    for seg, vc in chords(P, 60, 79):
        tones = vc + [vc[0] + 12]
        for k in range(int(seg["dur"] * 4)):
            b = seg["beat"] + k * 0.25
            sa.add(I.santoor(tones[order[k % 8]], SR, 1.0, k % 3, 1.2), b, gain=sa.v(0.85 if k % 4 == 0 else 0.55))
    sa.buf = sa.buf + D.echo(sa.buf, SR, lp.sec(0.75), 0.25, 0.15, 3500.0)
    st = lp.part("lead", "santoor", -18.0, send=0.25, human_ms=1.5)
    for e in M:
        n16 = int(round(e["dur"] * 4))
        if n16 >= 4:  # tremolo roll on long notes (32nd strokes, alternating hammers)
            for k in range(n16 * 2 - 1):
                vv = (0.95 if k == 0 else 0.55 + 0.1 * (k % 2)) * (1.0 - 0.25 * k / (n16 * 2))
                st.add(I.santoor(e["m"], SR, 1.0, k % 3, 1.6), e["beat"] + k / 8.0, gain=st.v(vv))
        else:
            st.add(I.santoor(e["m"], SR, 1.0, int(st.rng.integers(0, 3)), 1.6), e["beat"], gain=st.v(0.95))
    st.buf = st.buf + D.echo(st.buf, SR, lp.sec(0.75), fb=0.25, wet=0.13, damp=3500.0)
    st.buf = tame(st.buf, -3.0, 5000.0, 9000.0)
    bl = lp.part("lead", "bells", -26.0, send=0.35, human_ms=1)
    for bar in range(16):
        e = [x for x in M if bar * 4 <= x["beat"] < bar * 4 + 4]
        if e:
            bl.add(I.bell_small(e[0]["m"] + 12, SR, 1.0, 0.9), e[0]["beat"], gain=bl.v(0.8))
    stems = lp.mix(rt60=1.8, predelay=0.025, bright=0.85)
    return lp, stems, dict(drums=-18.0, bass=-17.0, harmony=-20.0, lead=-18.5)


# =========================================================================== storm - the chase
def storm():
    lp = Loop("storm", 128, swing=0.0)
    P = prog(["Em", "Em", "C", "B", "Em", "Em", "C", "D", "Am", "C", "D", "B", "Am", "C", "D", "B7"])
    M = mel("E5.1 E5.1 B4.1 E5.1 G5.2 F#5.2 E5.2 D5.2 E5.4 | E5.1 E5.1 B4.1 E5.1 G5.2 A5.2 B5.4 A5.2 G5.2 |"
            " C6.2 B5.2 A5.2 G5.2 E5.2 G5.2 A5.4 | B5.4 D#5.2 F#5.2 B5.8s |"
            " E5.1 E5.1 B4.1 E5.1 G5.2 F#5.2 E5.2 D5.2 E5.4 | E5.1 E5.1 B4.1 E5.1 G5.2 A5.2 B5.2 D6.2 E6.4 |"
            " E6.2 D6.2 C6.2 B5.2 A5.2 B5.2 C6.4 | D6.2 C6.2 A5.2 F#5.2 D5.4 F#5.4 |"
            " A5.1 A5.1 E5.1 A5.1 C6.2 B5.2 A5.2 G5.2 A5.4 | C6.1 C6.1 G5.1 C6.1 E6.2 D6.2 C6.2 B5.2 C6.4 |"
            " D6.1 D6.1 A5.1 D6.1 F#6.2 E6.2 D6.2 C6.2 D6.4 | D#6.4 B5.4 F#5.4 D#5.4 |"
            " E6.4 C6.2 A5.2 E6.4 D6.4 | E6.4 C6.2 G5.2 C6.4 E6.4 | F#6.4 D6.2 A5.2 F#6.4 E6.2 D6.2 |"
            " D#6.2 C6.2 B5.2 A5.2 G5.2 F#5.2 D#5.4")
    fill = lambda b: b % 8 == 7
    kick_pat = lambda b: "X...X...X...X.x." if b % 4 == 3 else "X...X...X...X..."
    kp = lp.part("drums", "kick", -17.0, send=0.0, human_ms=0.3)
    drum_line(kp, kick_pat, lambda v: I.kick(SR, 1.0, 45.0, 170.0, 0.03, 0.38, 0.35, 1.8, v % 2))
    kicks = [b * 4 + s / 4.0 for b in range(16) for s, _ in steps(kick_pat(b))]
    dg = lp.part("drums", "dagga", -20.0, send=0.06, human_ms=1.5)
    drum_line(dg, "X..x..X...x..X..", lambda v: I.dhol("dagga", SR, 1.0, v % 3, 1.05))
    tl = lp.part("drums", "tilli", -22.0, send=0.08, human_ms=1.5)
    drum_line(tl, lambda b: "..x.xx.x..xxxxxx" if fill(b) else "..x.xx.x..x.xx.x", lambda v: I.dhol("tilli", SR, 1.0, v % 3, 1.05))
    sn = lp.part("drums", "snare", -21.0, send=0.14, human_ms=0.8)
    drum_line(sn, "....X.......X...", lambda v: I.snare(SR, 1.0, 200.0, 0.9, 0.2, v))
    cp = lp.part("drums", "clap", -25.0, send=0.18, human_ms=1)
    drum_line(cp, "....X.......X...", lambda v: I.clap(SR, 1.0, v))
    hh = lp.part("drums", "hats", -28.0, send=0.03, human_ms=1)
    drum_line(hh, "xoxoxoxoxoxoxoxo", lambda v: I.hat(SR, 1.0, False, v))
    tm = lp.part("drums", "toms", -22.0, send=0.15, human_ms=1)
    for bar in (7, 15):
        for i, (b, f) in enumerate(((3.0, 190.0), (3.25, 160.0), (3.5, 130.0), (3.75, 105.0))):
            tm.add(I.tom(SR, 1.0, f, i % 2), bar * 4 + b, gain=tm.v(0.85))
    th = lp.part("drums", "thunder", -21.0, send=0.25, human_ms=0)
    for bar in (0, 8):
        th.add(I.thunder_hit(SR, 1.0, bar // 8), bar * 4, human=False)
    th.add(I.thunder_hit(SR, 0.8, 2), 12 * 4, gain=0.75, human=False)
    cr = lp.part("drums", "crash", -26.0, send=0.2, human_ms=0)
    for bar in (0, 8):
        cr.add(I.crash(SR, 1.0, 1.6, bar // 8), bar * 4, human=False)
    bs = lp.part("bass", "drone", -17.5, send=0.0, human_ms=0)
    for seg in P:
        r = pc_note(seg["root"], 28)
        bs.add(I.bass_drone(r, round(lp.sec(seg["dur"]) * 0.99, 3), SR, 1.0), seg["beat"], human=False)
    pulse = lp.duck([b / 4.0 for b in range(64 * 4) if b % 2 == 1], depth=0.25, attack=0.003, release_beats=0.2)
    bs.buf *= pulse * lp.duck(kicks, depth=0.45, release_beats=0.4)
    stg = lp.part("harmony", "strings", -22.0, send=0.15, human_ms=1)
    for seg in P:
        r = pc_note(seg["root"], 52)
        ivs = seg["ivs"]
        third = r + (3 if 3 in ivs else 4)
        seq = [r, r + 12, r + 7, r + 12, third + 12, r + 12, r + 7, r + 12]
        for k in range(int(seg["dur"] * 4)):
            b = seg["beat"] + k * 0.25
            stg.add(I.strings_stac(seq[k % 8], round(lp.sec(0.2), 3), SR, 1.0), b, gain=stg.v(0.9 if k % 4 == 0 else 0.62))
    stg.buf *= lp.duck(kicks, depth=0.25, release_beats=0.3)
    pd = lp.part("harmony", "pad", -26.0, send=0.3, human_ms=0)
    for seg, vc in chords(P, 52, 71):
        pd.add(I.pad(tuple(vc), round(lp.sec(seg["dur"]), 3), SR, 0.9, 1300.0, 0.2, 0.6), seg["beat"], human=False)
    si = lp.part("lead", "sitar", -18.0, send=0.14, human_ms=1)
    play_sitar(lp, si, M, 0.92)
    si.buf = taraf(lp, si.buf, [4, 6, 7, 9, 11, 0, 3], base=40, mix=0.2)
    si.buf = si.buf + D.echo(si.buf, SR, lp.sec(0.75), fb=0.25, wet=0.14, damp=3500.0)
    si.buf = tame(si.buf)
    sl = lp.part("lead", "synth", -22.0, send=0.14, human_ms=0.5)
    play_synth_lead(lp, sl, M, 0.85, -12)
    stems = lp.mix(rt60=1.4, predelay=0.02)
    return lp, stems, dict(drums=-15.5, bass=-16.5, harmony=-21.0, lead=-18.5)


TRACKS = {"menu": menu, "spice": spice, "lantern": lantern, "ghats": ghats, "kites": kites, "temple": temple,
          "storm": storm}

TRACK_BPM = {"menu": 112, "spice": 118, "lantern": 110, "ghats": 116, "kites": 126, "temple": 114, "storm": 128}
TRACK_STYLE = {
    "menu": "playful market-morning pop: buzzy sitar-like KS hook + bells, tabla, claps, plucked arps, harmonium",
    "spice": "tabla-electro (main gameplay): e-kick/snare + tabla with bayan bends, sub glide bass, tanpura, sitar hook",
    "lantern": "night-market lounge: swung tabla + shaker + snaps, upright bass, FM e-piano + harmonium, sitar lead",
    "ghats": "rainy riverside: soft tabla + rain shaker, round bass, tanpura + pad + harp arps, bansuri-like flute lead",
    "kites": "festival bhangra-pop: dhol dagga/tilli groove, claps, chimta jingles, punchy bass, harmonium stabs, tumbi lead",
    "temple": "golden morning: soft tabla + small bells, warm bass, warm pad + santoor arps, santoor tremolo lead + bells",
    "storm": "chase: e-kick + driving dhol + thunder hits, pulsing low drone bass, string ostinato, sitar + synth lead",
}
