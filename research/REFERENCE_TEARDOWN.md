# Reference teardown — measurements (INTERNAL, never shipped)

Date: 2026-12-01. Phone: Realme RMX5313 (Unisoc T615, Mali-G57 MC2, 4 GB, 720×1600, Android 16), plugged in, stay-awake on.
Reference: Subway Surfers 3.72.0 (`com.kiloo.subwaysurf`), used **only** as a quality bar. Nothing from it (art, characters, layouts, text, audio) is copied into Comet Couriers. Captures live in `research/reference_screens/` and `research/compare/` and are excluded from the app.

## Method
- Cold start: `am force-stop` then `am start -W` (time to first frame), plus screenshots every ~1–2 s to find time-to-home.
- Frame pacing in a run: `dumpsys SurfaceFlinger --latency '<game SurfaceView layer>'` sampled every ~1.8 s during 40 s of play with random swipes every 0.4–0.9 s (same script for both games: `fps.py` in the session scratchpad; logic described here).
- Size: `pm path` + `stat` of the installed APK set.
- Camera framing and palette: read from same-moment screenshots (internal side-by-side `research/compare/run_side_by_side_2026-12-01.jpg`).

## Results

| Metric | Reference 3.72.0 | Comet Couriers (release, Blender couriers) | Target (plan v2) |
|---|---|---|---|
| Installed APK set | 280.1 MB (base 246.7 + splits 33.4) | 49.5 MB APK / 48.5 MB AAB | ≤ 150 MB (keep ≤ 70) |
| Launch → first frame (`am start -W`, 3 runs) | 1,747 / 535 / 556 ms | 670 / 435 / 398 ms | — |
| Launch → interactive home | ≈ 13.4 s (loading bar), then a notification pre-prompt pop-up blocks home | ≈ 4.4 s, no pop-up | ≤ 4 s warm |
| Run frame rate (presented) | 59.8 fps | 59.8 fps | 60 locked |
| Frame time median / p95 / p99 | 16.7 / 16.9 / 17.1 ms | 16.7 / 16.9 / 17.1 ms | p99 ≤ 20 ms |
| Frames > 20 ms in 40 s | 2 | **7** | ≤ 2 |
| Frames > 33 ms in 40 s | 1 (max 116.6 ms) | **2** (max 50.0 ms) | 0 in a 20-min soak |
| Pop-ups seen around one run | notification pre-prompt at launch; social/friends prompt after the run | none | none (Quiet Lobby) |

Godot's own counter (other session, same build) reads ~57 fps average with ~90 draw calls and 70–86k primitives in Spice Lane: the compositor still presents 60, but our hitches (> 20 ms) are 3.5× the reference's. **Action:** find and remove spawn/compile hitches (pre-warm shaders and pools, spread segment builds over frames), cut draws toward ≤ 60.

## Visual quality breakdown (what makes the bar, in measurable terms)

| Item | Reference (observed) | Ours now | Action for Comet Couriers (original content) |
|---|---|---|---|
| Camera framing | Horizon / vanishing point ≈ 35% from top; runner ≈ 20–25% of screen height; long view of the track ahead | Horizon ≈ 50% from top; courier ≈ 31% of height | Raise + pitch the chase camera so the vanishing point sits at ~38% and the courier at ~24%: more reaction space, more world visible |
| Contrast and saturation | Deep darks next to saturated mids, strong value separation of lanes, walls and pickups | Pastel sunset, low value contrast; track bed reads as flat pink | District colour grading: contrast ×1.1, saturation ×1.12, darker wet track bed with stronger AO; keep our own monsoon palettes |
| Mid-ground density | Large solid objects line the lanes; the corridor feels busy | Open sides, railings; corridor feels empty near the lanes | Add lane-side stall rows, parked carts, awnings and puddle reflections close to the lanes (kit work) |
| Characters | Skinned, expressive, readable silhouette at chase distance | Blender skinned couriers 8.5k tris, expressive faces | Event reactions + squash & stretch (wave D) |
| FX | Bright pickup bursts, power-up trails | Bursts, sparkle, speed lines | Splash FX for puddles, hit-stop on crash |
| UI chrome in run | Corner HUD, power-up stack on the left | Corner HUD, Rush badge | Keep; add contract badge |

## Not captured (honest gaps)
- Gameplay at 1, 3 and 5+ minutes: the automated random-swipe player dies within ~15 s, so long-run speed ramp, density per 100 m and late-game visuals were not recorded. A human-played capture is needed if exact late-game numbers matter.
- Swipe latency and camera FOV in degrees: not measurable from outside the app without a high-speed camera; framing ratios above are used instead.
