# Implementation notes — deviations and defaults (v2)

Owner instruction (2026-12-01): run every phase without approval stops. Defaults chosen are listed here; owner-only decisions are `TODO(owner)`.

## Defaults chosen
| Topic | Default | Why |
|---|---|---|
| Play target audience | General audience 13+, kid-appealing art → Family Mode ships now; Families ad rules apply when ads arrive. `TODO(owner)`: final declaration | Research §6b.3 |
| Monetisation | Nothing sold, no ads in release. Rewarded-only design ready in `ads/Ads.kt`. `TODO(owner)` | Fair-Ads Contract, research complaint #1 |
| Backend | None: offline-first; ghosts and transfer codes travel as text | Research gap 2 and offline praise |
| Festival dates | Lunar dates approximate, one table in `data/Festivals.kt`. `TODO(owner)`: verify yearly | docs/FESTIVALS.md |
| Lane switch | 0.18 s at run start → 0.13 s at top speed, smooth curve, no overshoot (owner asked for slower and smoother) | Validated: perfect bot 0 crashes / 2,520 km, human-like median unchanged |
| Gentle Monsoon assist | Rookie track spacing + 85% speed + a free shield per run | Validated: assist bot 0 crashes / 840 km |
| Contracts | One optional contract per run, rotating every run; reward coins + 2 materials | Simple, no daily gate |
| Zen ride | No-fail, 3-minute cap, ¼ coins, no best scores | Keeps leaderboards meaningful |
| Sprint | 90 s of running time; full rewards | Research: short-session trend |
| Ghost storage | Best endless run per district (no route/assist runs); any finished run can be shared as a route code | Small saves, no server |
| Postcards | Framed in the app, shared through the share sheet (own FileProvider; Godot's library already registers the stock one) | No storage permission |

## Deviations from docs/MASTER_PLAN_V2.md
1. **N16 weather:** puddles (splash streaks) shipped. *Not shipped:* gusts drifting airborne coin arcs and lightning previews of the next rows (needed more validator work). Rain, fog and lightning remain visual.
2. **N18 kite glide:** the glider power-up is now a festival kite with its own pose, camera and pickup name; the optional "kite duel" was not built.
3. **N20 ghosts:** no verified leaderboard (needs a server). Ghost divergence on other phones is cosmetic only: the ghost just stops if it diverges.
4. **N25 Bazaar Rebuild:** restorations show in the Rebuild screen and pay coin bonuses; restored stalls are **not yet drawn** in the 3D district.
5. **N30 characters:** expressions swap grin/"O" mouth and eye scale (no full blend-shape face rig). Gobble (the chaser) is still the v1 procedural robot; a Blender rebuild was not done.
6. **N14 resume:** a crashed run (waiting on Second Wind) is not resumable; only live or paused runs are.
7. **Draw calls:** Spice Lane runs at ~74–108 draws on the desktop counter (plan target ≤ 60). See docs/QA_REPORT.md for device frame times; reducing draws (merging deck props) is the next performance task.
8. **Performance targets:** 60 fps is met (59.9 over a 20-min soak) after moving Medium to 3D scale 0.85 with dynamic resolution. Not met: zero frames over 33 ms (46 in 20 min, worst at run start) and cold start ≤ 4 s (≈ 4.3 s). Next: pre-warm run-start pipelines and start the engine earlier behind the splash.
9. **"No paid random prizes":** the Shop's Surprise Parcel is bought with earned coins only (no real money), so it is outside that pledge; if real-money purchases are ever added it must never be sold for money.
10. Previous v1 deviations still stand: no grind rails, scooter designs are charges only.

## Process notes
- Phase 0 used web research (`research/MARKET_RESEARCH.md`) and an on-device teardown with random swipes; late-game (1–5 min) captures of the reference were not possible with the automated player.
- Backup taken before v2 work: `/Volumes/Work/Raj/backup/Comet Couriers backup 1.zip` (85.7 MB, build caches and the bundled Godot binary excluded).

## v3 — "make the run ours" (2026-12-02, docs/MASTER_PLAN_V3.md)
Owner feedback: the run still looked like the reference. v3 replaced the run's signature rules and look; no approval stops.

| Topic | Default / deviation | Why |
|---|---|---|
| Street | The track stays the v1 raised stone causeway between floating market islands, now a flagstone street with rainwater gutters, **lined by stall fronts** on both edges and crossed by tarps. Not a ground-level street as the plan said | Rebuilding all six districts' side scenery was not needed to remove the reference look (rails, sleepers, railings are gone) |
| Chaser | Gobble removed from runs and from the code (`game/crew/gobble.gd` deleted); the intro has no chase | Reference signature |
| Intro | "Stall keeper loads two parcels" is shown as the courier starting every run with 2 parcels on the head (`RunSim.START_STACK`); no separate stall-keeper animation | Scope |
| Tarp Bounce | The arc is solved from the distance to the scaffold front and always lands 2.5 m onto the walkway (`Tuning.BOUNCE_LAND`); speed is held during the bounce; a sling also catches a courier dropping onto it (end of a Kite Glide, a jump just before it), as the old ramp surface did | First design (fixed 3.8 m bounce) failed the validator at higher speeds (304 perfect-bot crashes); this version: 0 |
| Difficulty | Stack Cushion (3+ parcels absorb a crash) makes human-like runs longer: median 1,169 m → 1,683 m. Perfect and assist bots unchanged (0 crashes) | Accepted: the cushion is the reward for carrying a big stack |
| Economy | Drops are ~10× more frequent than v2 ring deliveries: XP per drop 100 → 15, sticker chance 1/4 → 1/20, materials 1 per 3 drops (carried across runs), "Deliver N parcels" orders 6 + 2×rank (max 40), trophies at 50 / 1,000. Score orders 1,500 → 2,500 × (1 + rank) because the stack adds to the multiplier | Keeps progression pace close to v2 |
| Save compatibility | Restock Crates use the old `scooters` save field; Lucky Twine uses the `double` upgrade key; run snapshots are now `v = 2` (v2 snapshots are not offered for resume); route codes are `CCR2.` (older codes are refused with the normal "didn't work" message); saved ghosts carry `v = 3` and older ones are ignored | No migration needed; old tracks would replay differently |
| Customers | Stand on the kerb in front of their stall with a pulsing order bubble and a glowing mat in their lane; under the awnings the chase camera could not see them | Found in desktop renders |
| Crash camera | Always from the street side (from the outer lanes it ended up inside a stall) | Found on the phone |
| Not changed | Menus (Compose) keep their v2 look; the home screen layout is the genre-standard side buttons + RUN | Owner feedback was about the run; a menu restyle is a follow-up |
