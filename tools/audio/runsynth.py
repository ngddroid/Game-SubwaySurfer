"""runsynth.py - Comet Couriers: Monsoon Market procedural audio generator (entry point).

Run with Blender's bundled Python (standard library + numpy only):

  ~/Applications/Blender.app/Contents/Resources/5.2/python/bin/python3.13 -I tools/audio/runsynth.py [all|sfx|music|amb|qc] [names...]

  all    (default) render SFX, ambience and music, then QC
  sfx / music / amb   render only that group (optionally only the given names), then QC
  qc     only measure the files already on disk and rewrite qc_report.md

Outputs (16-bit PCM mono WAV):
  game/audio/sfx/<name>.wav               32 kHz
  game/audio/amb/amb_<world>.wav          22.05 kHz, 8 s seamless loops
  game/audio/music/<track>_<stem>.wav     22.05 kHz, 16-bar seamless loops, stems drums/bass/harmony/lead

Everything is deterministic (all randomness is seeded from names). Jobs run in parallel processes.
"""
import concurrent.futures as cf
import json
import multiprocessing as mp
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import dsp as D  # noqa: E402
import music as M  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = {k: os.path.join(ROOT, "game", "audio", k) for k in ("sfx", "amb", "music")}
REPORT = os.path.join(HERE, "qc_report.md")
INFO = os.path.join(HERE, "master_info.json")
CREST = {"drums": 10.5, "bass": 11.0, "harmony": 13.0, "lead": 13.0}
CREST_TRACK = {"lantern": {"drums": 9.5, "bass": 9.0, "harmony": 10.5}, "temple": {"drums": 10.0, "bass": 10.0}}
LUFS_TRACK = {"lantern": -13.5}  # the soft night-market lounge sits a touch lower
TARGET_LUFS = -13.0


# =========================================================================== jobs (run in worker processes)
def job_sfx(names):
    import sfx as S
    out = []
    for name in names:
        y = S.render(name)
        D.write_wav(os.path.join(OUT["sfx"], name + ".wav"), y, S.SR, seed=M.hash_seed("sfx", name))
        out.append(name)
    return ("sfx", out, None)


def job_amb(name):
    import amb as A
    y = A.render(name)
    D.write_wav(os.path.join(OUT["amb"], "amb_%s.wav" % name), y, A.SR, seed=M.hash_seed("amb", name))
    return ("amb", [name], None)


def job_music(name):
    import songs
    t0 = time.time()
    lp, stems, levels = songs.TRACKS[name]()
    q, info = M.master(lp, stems, levels, target_lufs=LUFS_TRACK.get(name, TARGET_LUFS), ceiling_db=-1.2,
                       crest=dict(CREST, **CREST_TRACK.get(name, {})))
    for s in M.STEMS:
        D.write_wav(os.path.join(OUT["music"], "%s_%s.wav" % (name, s)), None, lp.sr, q=q[s])
    info.update(bpm=lp.bpm, samples=lp.L, seconds=time.time() - t0)
    return ("music", [name], info)


# =========================================================================== driver
def expected():
    import amb as A
    import sfx as S
    import songs
    return {
        "sfx": {n + ".wav" for n in S.SFX},
        "amb": {"amb_%s.wav" % n for n in A.AMB},
        "music": {"%s_%s.wav" % (t, s) for t in songs.TRACKS for s in M.STEMS},
    }


def cleanup(exp):
    """Remove stale WAVs (e.g. tracks/worlds that were dropped) and their Godot .import sidecars."""
    removed = []
    for k, d in OUT.items():
        if not os.path.isdir(d):
            continue
        for fn in sorted(os.listdir(d)):
            if fn.endswith(".wav") and fn not in exp[k]:
                os.remove(os.path.join(d, fn))
                removed.append(os.path.join("game", "audio", k, fn))
                imp = os.path.join(d, fn + ".import")
                if os.path.exists(imp):
                    os.remove(imp)
    return removed


def main(argv):
    import amb as A
    import qc
    import sfx as S
    import songs

    args = argv[1:]
    mode = "all"
    if args and args[0] in ("all", "sfx", "music", "amb", "qc"):
        mode = args.pop(0)
    only = set(args)
    groups = {"sfx": list(S.SFX), "amb": list(A.AMB), "music": list(songs.TRACKS)}
    known = set().union(*groups.values())
    bad = only - known
    if bad:
        raise SystemExit("unknown names: %s" % ", ".join(sorted(bad)))
    for d in OUT.values():
        os.makedirs(d, exist_ok=True)

    t0 = time.time()
    todo = {k: [n for n in v if not only or n in only] for k, v in groups.items()
            if mode == "all" or mode == k}
    info = qc.load_info(INFO)
    if mode != "qc":
        jobs = []
        ctx = mp.get_context("spawn")
        with cf.ProcessPoolExecutor(max_workers=max(1, min(8, os.cpu_count() or 2)), mp_context=ctx) as ex:
            for name in todo.get("music", []):  # longest jobs first
                jobs.append(ex.submit(job_music, name))
            for name in todo.get("amb", []):
                jobs.append(ex.submit(job_amb, name))
            sl = todo.get("sfx", [])
            for i in range(0, len(sl), 8):
                jobs.append(ex.submit(job_sfx, sl[i:i + 8]))
            for fut in cf.as_completed(jobs):
                kind, names, inf = fut.result()
                if kind == "music":
                    info[names[0]] = inf
                    print("  music %-8s %6.1f s  (master gain %+.1f dB, max limiter GR %.1f dB)" % (
                        names[0], inf["seconds"], inf["gain_db"], inf["max_gr_db"]), flush=True)
                else:
                    print("  %-5s %s" % (kind, " ".join(names)), flush=True)
        with open(INFO, "w") as fh:
            json.dump(info, fh, indent=1, sort_keys=True)
    removed = cleanup(expected())
    for r in removed:
        print("  removed stale", r)
    t_render = time.time() - t0
    fails, warns, summ = qc.run(ROOT, S, A, songs, REPORT, info, t_render if mode == "all" else None)
    print("\n%d files, %.2f MB, render+QC %.1f s -> %s" % (summ["files"], summ["bytes"] / 1e6, time.time() - t0,
                                                         os.path.relpath(REPORT, ROOT)))
    for w in warns:
        print("WARNING:", w)
    if fails:
        print("QC FAILURES (%d):" % len(fails))
        for f in fails:
            print("  -", f)
        return 1
    print("ALL QC CHECKS PASSED" + (" (with %d warning(s))" % len(warns) if warns else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
