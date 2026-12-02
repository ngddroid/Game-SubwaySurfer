# Architecture

```
┌──────────────────────── Android process (MainActivity) ─────────────────────────┐
│  FrameLayout                                                                     │
│   ├─ Godot SurfaceView (one engine per process, never quit)   game/ → courier.pck │
│   └─ ComposeView (transparent over the 3D)                    app/src/main/java   │
│                                                                                  │
│  Kotlin  ──command(name, json)──▶  CourierBridge (GodotPlugin "Courier")  ──▶ Godot│
│  Kotlin  ◀──event(type, json)───   polled once per frame by game/core/bridge.gd   │
└──────────────────────────────────────────────────────────────────────────────────┘
```

## Kotlin (app/)
| Package | What lives there |
|---|---|
| `godot/` | `GodotRuntime` (one engine, host pause/resume), `CourierBridge` (queue of commands and inputs; events back), `GameLink` (flows for screens) |
| `data/` | `SaveData` (versioned JSON, atomic save + `.bak`), `GameRepo` (single source of truth, save health), `Progress` (rank, orders, pass, album, contracts, earn labels, applyRun), `Catalog`, `Rebuild`, `Festivals`, `SaveCode` (transfer codes, route codes, PIN hash) |
| `ads/` | `Ads`: the Fair-Ads Contract (rewarded-only, daily cap, reward on failure, off in Family Mode) |
| `ui/` | `AppState` (navigation, overlays, run lifecycle, ghosts, resume, postcard), `AppRoot`, `screens/*`, `kit/*` (game-style components and the ~50-icon set), `theme/` |

Pure rules (`Progress`, `Rebuild`, `SaveCode`, `Ads`) have no Android imports and are unit-tested on the JVM.

## Godot (game/)
| Path | Role |
|---|---|
| `main.gd` | Command router; desktop test arguments (`shot=`, `world=`, `launch=`, `mode=`, `power=`, `festival=`, `booth=`) |
| `run/sim.gd` | `RunSim`: deterministic fixed-step (60 Hz) run: movement, collisions, coins, powers, modes (endless/sprint/zen), assist, contracts, puddles |
| `run/trackgen.gd`, `run/solver.gd`, `run/patterns.txt` | Seeded track rows from a pattern library; every row is checked for reachability; the golden coin path |
| `run/run.gd` | Run lifecycle (home, intro, run, pause, dead, finish, over), input log + crash-safe snapshots, resume replay, ghost sim, postcard |
| `run/view.gd` | Everything drawn: segments with LOD, pooled obstacles, MultiMesh coins, puddles, kite, festival décor, ghost courier, cameras |
| `run/hud.gd`, `run/fx.gd` | In-run HUD (score, Rush, contract badge, ghost status, banners) and particles/weather |
| `crew/character.gd` | Courier: Blender glb + palette shader, bones driven procedurally from pose holders; expressions, squash & stretch, reactions |
| `worlds/` | District definitions and the procedural Monsoon Market kit (baked per district to `.res`) |
| `core/` | Bridge, adaptive audio, MeshKit, tuning constants |
| `tests/` | Validator, resume determinism, booth, pose/face checks, triangle counts |

## Key mechanisms
- **Determinism.** A run is `cfg + seed + per-step input log`. The same log replays the same run bit-for-bit (`tests/resume_test.gd`). This powers crash-safe resume (`user://runsnap.json`, written every 2 s and on pause), ghosts (a second sim replaying a stored log) and shareable route codes (`CCR1.…`).
- **Fairness.** Every pattern is solvable from all frontier states; a perfect bot, an assist bot and a human-like bot run thousands of kilometres per check (`tools/godot/test.sh`).
- **Lane switch.** Speed-dependent duration (0.18 s → 0.13 s) on a smooth curve (S-curve at low speed, ease-out at high speed); validated by the bots.
- **Couriers.** `tools/blender/crew.py` builds skinned glTF couriers with palette UVs (outfits are 4×4 palettes) and baked AO in UV2. Godot rotates pose-holder nodes; `_drive_bones()` converts them to bone poses (`L = Gr_p⁻¹·C_p⁻¹·E·C_i·Gr_i`). Mouth and eye bones are scaled for expressions.
- **Rendering budget.** Mobile renderer, curved-world global shader uniforms, quality tiers Low/Medium/High (`main.gd apply_quality`), glow and real-time shadows on High only.
