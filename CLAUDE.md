# CLAUDE.md — working on Comet Couriers

## Non-negotiables
- **Original IP only.** Subway Surfers is a *quality* reference, never a content source: no names, characters, faces, outfits, chaser/guard figures, boards, trains-as-identity, UI layouts, icons, music, sounds or store text from it or any other game. Reference captures stay in `research/` and are never shipped.
- **Fair play promise** (`ads/Ads.kt`, Settings › Fair play): no interstitials, rewarded ads optional and capped, rewards paid even if an ad fails, no paid randomness, everything earnable.
- Fresh installs unlock only district 0 in debug and release. Debug: locked district → watch-ad dialog → mock ad → unlock. Release: unlock with coins.
- Theme is **Monsoon Market** only (owner decision).
- **v3 run rules are the identity** (`docs/MASTER_PLAN_V3.md`): Head-Load Stack, Doorstep Drops, Stack Cushion + dizzy spill (no chaser in runs), tarp-sling bounce onto bamboo scaffolds, wandering cows, Restock Crates (save key `scooters`), Lucky Twine (upgrade key `double`). Never bring back trains/ramps, striped barriers, a chaser or a hoverboard-style ride. Route codes are `CCR2.`; ghosts carry `v = 3`.

## Before you commit a change
```bash
bash tools/godot/check.sh                    # all GDScript parses
bash tools/godot/test.sh 60 7000             # must print "validate: PASS" (perfect bot 0 crashes, assist bot 0 crashes)
tools/godot/bin/Godot.app/Contents/MacOS/Godot --headless --path game --script res://tests/resume_test.gd   # PASS
./gradlew testDebugUnitTest                  # all JVM tests green
bash tools/godot/export.sh && ./gradlew assembleDebug
```
Any change to `run/sim.gd`, `run/trackgen.gd`, `core/tuning.gd` or lane timing must keep the validator green. Changing the order of RNG calls changes every track (fine, but re-run everything).

## Device (Realme RMX5313, Mali-G57)
- adb: `~/Library/Android/sdk/platform-tools/adb`. Before any tap, check the foreground app (`dumpsys activity activities | grep topResumedActivity`) and that the notification shade is closed.
- Targets: 60 fps at Medium in runs, ≤ 80k prims / ≤ 60 draws, no frame > 33 ms in a 20-minute soak.
- Godot `user://` holds `runsnap.json` (resume) and `postcard.png`.

## Conventions
- Kotlin rules with no Android imports go in `data/` and get JVM tests. UI in `ui/screens`, components in `ui/kit`.
- Godot: one fixed-step sim, no nodes in `RunSim`; the view only reads the sim. Pooled nodes, no frees during a run.
- Docs: plans in `docs/`, research in `research/`. Record any deviation from the plan in `docs/IMPLEMENTATION_NOTES.md`.
- Owner-only decisions are marked `TODO(owner)` (legal contacts, Play target audience, monetisation, lunar festival dates).
