# tools/audio: procedural audio for Comet Couriers (Monsoon Market)

Every sound, ambience and music stem in `game/audio/` is synthesised by this code. It uses no
samples and no downloads, and all melodies are original. The only dependencies are the standard
library and numpy. Runs are deterministic: every random choice is seeded from a name, so two runs
give bit-identical files.

## Regenerate

```sh
~/Applications/Blender.app/Contents/Resources/5.2/python/bin/python3.13 -I tools/audio/runsynth.py [all|sfx|music|amb|qc] [names...]
```

- `all` (the default) renders everything, then runs QC. A full run takes about 10 s on 8 worker processes.
- `sfx`, `music` and `amb` render one group. You can name individual items, e.g. `music spice storm` or `sfx coin_3 jump`.
- `qc` only re-measures the files on disk and rewrites `qc_report.md`.
- Stale WAVs in `game/audio/{sfx,amb,music}` that are no longer in the contract are deleted, together with their Godot `.import` sidecars.
- The exit code is 1 if any QC check fails. The size budget is reported as a warning (see below).

## Outputs (16-bit PCM mono WAV)

| path | rate | content |
|---|---|---|
| `game/audio/sfx/<name>.wav` | 32 kHz | 48 one-shots; peak <= -1 dBFS, click-free edges, no DC |
| `game/audio/amb/amb_<world>.wav` | 22.05 kHz | spice, lantern, ghats, kites, temple, storm; 8 s seamless loops at -26 dBFS RMS |
| `game/audio/music/<track>_<stem>.wav` | 22.05 kHz | tracks menu, spice, lantern, ghats, kites, temple, storm; stems drums, bass, harmony, lead; 16 bars |

The four stems of a track have identical, sample-aligned lengths of 64 beats. Each beat is a whole
number of samples, so the effective BPM is within 0.005 of the nominal one; `qc_report.md` lists
the exact values. Mix gains are baked in: playing all four stems at 0 dB peaks at about -1.2 dBFS
and measures about -13 LUFS (lantern -13.6). Drums+bass, and drums+bass+harmony, are balanced
sub-mixes of the same mix.

## Modules

- `dsp.py` is the DSP core. It has band-limited wavetable "VA" oscillators with morphing baked-in
  filters, FM, modal banks, and STFT noise synthesis/filtering. IIR filters are applied exactly
  in the frequency domain: circular for loops, zero-padded for one-shots. Karplus-Strong is solved
  in the frequency domain with a causal windowed-sinc fractional delay and a per-frequency T60.
  The module also has the jawari bridge-buzz model, convolution reverb with synthetic IRs, a
  closed-form feedback delay, chorus, oversampled saturation, a look-ahead limiter, BS.1770-style
  loudness and WAV I/O.
- `inst.py` holds the instruments. Voices: sitar, tanpura and tumbi (KS + jawari), santoor, harp,
  bansuri (tone + pitch-following breath noise), harmonium, FM e-piano, pads, strings, leads and
  basses. Percussion: tabla (dayan/bayan bols with bayan bends), dhol (dagga/tilli), kit drums,
  shakers, jingles and thunder hits.
- `music.py` is the loop sequencer, notation parsers (chords, melodies, drum steps) and stem
  mastering. Each part is balanced by active RMS, and each stem carries its own reverb return.
  One master gain sets the loudness, and one shared limiter gain curve is applied to all four
  stems, so the in-game sum stays under the ceiling.
- `songs.py` contains the seven compositions.
- `sfx.py` contains the SFX recipes and per-sound peak/loudness targets.
- `amb.py` contains the ambience beds.
- `qc.py` does the measurements and writes `qc_report.md`.
- `runsynth.py` is the entry point and runs the jobs in parallel.
- `master_info.json` records the per-track master gain and limiter gain reduction from the last
  render.

## Seamless loops

Music and ambience are rendered **circularly**. The buffer is exactly one loop long, and every note
or event is placed with wrap-around. Bar 16's tails, reverb and delay therefore land on bar 1
exactly as they will when the file repeats. This is the "render 17 bars and fold the overhang"
approach taken to its limit. All post-processing is either memoryless or circular: FFT filters,
circular convolution, closed-form delays, and LFOs snapped to whole cycles per loop. The wrap
point is therefore continuous by construction, which is equivalent to a perfect crossfade. QC
measures the seams.

## Size budget

The format contract cannot fit the 14 MB budget. The 28 stems are 16 bars each, mono 16-bit PCM
at 22.05 kHz, which comes to about 40 MB on their own. The total is about 44 MB. Meeting the budget
would need a contract change: fewer bars, a lower rate, fewer stems or a compressed format. Godot's
QOA import compression (about 5x) would ship this set at roughly 9 MB.
