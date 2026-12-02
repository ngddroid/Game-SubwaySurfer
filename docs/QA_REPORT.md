# QA report (v2)

Device: Realme RMX5313 (Unisoc T615, Mali-G57 MC2, 4 GB RAM, 720×1600, Android 16), plugged in, screen kept awake.
Builds: debug (autopilot soak, debug tools) and release (smoke test), 2026-12-02.
Frame data: `dumpsys SurfaceFlinger --latency` on the game's SurfaceView, sampled every ~1.8 s (presented frames).

## Automated checks (Mac)
| Check | Result |
|---|---|
| GDScript parse (`tools/godot/check.sh`) | all scripts parse |
| Fairness validator (`tools/godot/test.sh 60 7000`) | PASS: 90 patterns; perfect bot 360 runs / 2,520 km / **0 crashes**; assist bot 120 runs / 840 km / **0 crashes**; human-like bot median 1,169 m (p25 546, p75 1,487) |
| Replay determinism (`tests/resume_test.gd`) | PASS: endless, sprint, zen, assist and two contract runs replay bit-exactly at 4 cut points each |
| JVM unit tests (`./gradlew testDebugUnitTest`) | 31/31 pass (progress, Fair-Ads, transfer codes, Family PIN, earn labels, contracts, zen, rebuild, route codes) |
| Release APK / AAB | 49.8 MB / 50.5 MB; `zipalign -c -P 16` verification successful |

## Performance on the phone
| Run | Avg fps | p99 frame | Frames > 20 ms | Frames > 33 ms | Temp | Memory |
|---|---|---|---|---|---|---|
| Soak 1: 20 min autopilot, Medium at 3D scale 0.95 (before) | 54.2 | 33.6 ms | 6,526 / 60,595 (10.8%) | 2,040 (3.4%) | 44–45 °C, flat | ~480 MB, flat |
| A/B 60 s, same run: scale 0.80 | 59.9 | 17.2 ms | 6 | 3 | 45 °C | — |
| A/B 60 s: scale 0.95, MSAA off | 54.6 | 33.6 ms | 318 | 94 | 45 °C | — |
| A/B 60 s: scale 0.88, MSAA 2× | 59.4 | 33.0 ms | 35 | 7 | — | — |
| A/B 60 s: scale 0.85, MSAA 2× | 59.7 | 17.2 ms | 19 | 3 | — | — |
| **Soak 2: 20 min autopilot, Medium at 0.85 + dynamic resolution (after)** | **59.9** | **17.2 ms** | **127 / 66,871 (0.19%)** | **46 (0.07%)**, max 166.6 ms (first minute) | 44 °C, flat | ~610 MB, flat (higher render buffers; no growth over 20 min) |

Finding: the Mali-G57 is **fill-rate bound** at 720×1600 (MSAA was not the cost). Fix: Medium now starts at 3D scale 0.85 and a dynamic resolution loop (`main.gd adapt_resolution`) steps the scale between 0.75 and 0.90 from the measured fps and GPU time.

## Functional checks on the phone
| Area | Result |
|---|---|
| Cold start (release, `am start -W`, 5 runs) | first frame 415 / 375 / 378 / 367 / 364 ms; interactive home ≈ 4.3 s (splash waits for the engine) |
| Home: no pop-up on launch, Modes button, contract chip | pass |
| Contract HUD badge during a run | pass (HOT CHAI · Jumps 0/6) |
| Kill the app mid-run → relaunch → "Unfinished run" → Resume | pass: replayed 369 steps to 70 m in 57 ms, Pause screen with identical score |
| Crashed run is not offered for resume | pass |
| Home mid-run → back to the game lands on Pause | pass (v1 session, unchanged) |
| Settings: own music, fair-play promise, save health, transfer code, Family Mode with PIN, festival toggle, debug tools | pass (screens checked) |
| Lane switch: slower and smooth (0.18 → 0.13 s) | pass; validator green |
| Release tour: Run modes, Shop, Crew, Market (locked districts show coin unlock, no ad UI), Bazaar Rebuild, Quests | pass |

## Visual checks (desktop renders of the game build)
Puddles on the safe path in rain districts; kite glide with the courier holding the string; all six festival décor sets; courier expressions (grin, surprised "O", happy squint) on four couriers; new chase camera (courier ≈ 24% of screen height, more track ahead).

## Targets vs results
| Target (plan v2 §1) | Result |
|---|---|
| 60 fps at Medium in runs | **Met**: 59.9 fps over 20 min, p99 17.2 ms |
| No frame > 33 ms in a 20-minute run | **Not met**: 46 frames (0.07%), one 167 ms spike at run start |
| Cold start ≤ 4 s to home | **Not met**: ≈ 4.3 s (first frame < 0.42 s) |
| AAB ≤ 150 MB | Met: 50.5 MB |
| Draw calls ≤ 60 | Not met (~74–108); the GPU fill rate, not draws, was the bottleneck |
| Thermals and memory stable | Met: 44–45 °C and flat memory over 20 min |

## Known gaps
See docs/IMPLEMENTATION_NOTES.md (gusts and lightning preview not built, restored stalls not drawn in 3D, Gobble not rebuilt in Blender, draw calls above the 60 target though the GPU, not draws, is the bottleneck).

## v3 — "make the run ours" (2026-12-02, docs/MASTER_PLAN_V3.md)
Same device. Debug build, autopilot runs (Spice Lane), SurfaceFlinger latency on the game layer.

| Check | Result |
|---|---|
| Fairness validator | PASS: perfect bot 360 runs / 2,520 km / 0 crashes; assist bot 120 runs / 840 km / 0 crashes; human-like median 1,683 m (v2 1,169 m: the Stack Cushion saves some crashes) |
| Replay (`resume_test.gd`) | PASS |
| JVM tests | 32/32 |
| Release APK / AAB | 51.6 MB / 52.0 MB, 16 KB aligned |
| Long autopilot run | 22.8 km to Rush 10 with no crash; full 8-parcel head-load drawn as two columns of four (a single column 8 high hid the lane ahead, fixed) |
| Soak A, 10 min (with `dumpsys meminfo` sampling each minute) | 59.0 fps; one 200–350 ms frame every minute, caused by the meminfo sampling itself (see B) |
| Soak B, 3 min, no meminfo sampling | 59.3 fps, worst frame 33.8 ms, ~45 frames > 20 ms per minute |
| Soak C, 3 min, after the HUD fix (widgets update only on change) | 59.3 fps, p99 17.2 ms; minutes 2–3: 16 and 28 frames > 20 ms, worst 49.7 ms; first minute includes the known run-start hitch (199.7 ms). SoC 46 °C, battery 37 °C |
| Functional | onboarding texts, Restock Crate tip, Lucky Twine icon, ticket HUD, stack gauge, drop arrow, customers and order bubbles, drop tips, report rows (tips, best stack, cushioned), pause top-right, crash camera on the street side: pass |

| Soak D, 3 min, dynamic resolution with hysteresis (step up only after 6 s of headroom, never within 10 s of a step down) | 59.3 fps, p99 17.3 ms; minutes 2–3: 23 and 25 frames > 20 ms. Only two scale changes, both in the first minute (0.85 → 0.80 → 0.75, GPU 15–16 ms at 0.85): resolution switching was not the cause |

Open: frames over 20 ms (~25 per minute, 0.7% of frames) are still higher than v2 (~5 per minute). The GPU now settles at Medium's lowest 3D scale (0.75), so the v3 street is GPU-heavier; the next step is lighter stall-front geometry (fewer goods blobs, merged awnings) and an earlier LOD switch for deck segments.
