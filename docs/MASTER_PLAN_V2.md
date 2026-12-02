# Comet Couriers — Master Plan v2 (quality parity + 50%+ new)

Date: 2026-12-01. Builds on `docs/MASTER_GAME_PLAN.md` (v1, shipped in this repo) and `research/MARKET_RESEARCH.md` (Phase 0B).
Owner instruction (2026-12-01): run all phases end to end **without stopping for approval**. Decisions that are truly the owner's are marked `TODO(owner)` and get a safe default.

## 0. Decisions kept and defaults chosen

| Topic | Decision | Why |
|---|---|---|
| Name, package | Comet Couriers, `com.ngstudio.cometcouriers` | Approved in v1 |
| Theme | **Monsoon Market** only (6 districts: Spice Lane, Lantern Night, Rainy Ghats, Kite Festival, Temple Hill, Storm Bazaar) | Owner chose it; research gap 5 (South Asian relevance) |
| Originality | Quality parity with the genre leader, **zero** shared content: own couriers (Blender), own chaser (Gobble the sorting robot), own worlds, UI, music, store text | Play IP/impersonation policy (research §6b.1) |
| Engine | Kotlin + Compose menus, Godot 4.7.2 embedded for 3D, Blender (headless scripts) for couriers | v1 stack, proven 60 fps on the test phone |
| Ads | None shipped yet. Design is **rewarded-only, never interstitial**; reward granted even if the ad fails (Fair-Ads Contract). Debug keeps the mock ad for locked districts | Ads are complaint #1 (~52% of specific 1–2★) |
| Purchases | None shipped. Everything earnable; **no paid randomness ever** | IARC 16+ pattern for random items in India; Brazil loot-box ban |
| Backend | None (offline-first). Social = shareable route codes with ghosts, AI rivals clearly labelled | Offline praise; no personal data; Data safety label stays "no data collected" |
| Target audience | Default: general audience 13+, kid-appealing art, so Family Mode ships now and Families ad rules apply when ads arrive. `TODO(owner)`: final Play target-audience declaration | Families policy (§6b.3), India DPDP (§6b.7) |
| Legal contacts | `TODO(owner)` markers stay in terms/privacy HTML | v1 decision |

## 1. Quality bar (measurable) and where v1 stands

Measured on the test phone: Realme RMX5313 (Unisoc T615, Mali-G57, 4 GB, 720×1600, Android 16).

| # | Target | v1 measured | v2 action |
|---|---|---|---|
| Q1 | Locked 60 fps at Medium during runs | 60 fps, ~59–64k prims, ~30 draws | Keep after Blender couriers land; re-measure every wave |
| Q2 | Draw calls < 100 in run | ~30 | Budget: ≤ 60 |
| Q3 | Scene triangle budget | not written down | **Budget: ≤ 80k prims in view at Medium; courier ≤ 15k tris; chaser ≤ 8k; one district side segment ≤ 6k (LOD ≤ 1.5k)**, enforced by `tests/tris.gd` |
| Q4 | Frame spikes | not measured | No frame > 33 ms in a 20-minute autopilot soak; p99 ≤ 20 ms (`dumpsys gfxinfo` + Godot perf events) |
| Q5 | Cold start | ~3.6 s warm, longer on first install (shader cache) | ≤ 4 s warm; first launch shows splash tips while shaders warm |
| Q6 | Download size | AAB 48.5 MB | ≤ 150 MB (keep ≤ 70 MB) |
| Q7 | Characters | Blender skinned couriers 9–15k tris, faces with lids/brows/grins (this week) | 20+ animation states, event reactions (eyes, mouth swap), squash & stretch |
| Q8 | World | curved world, 6 baked district kits, rain/fog/lightning, landmarks, 3+ depth layers | Weather becomes gameplay; festival décor variants |
| Q9 | FX | bursts, sparkle, speed lines, trails, shake toggle | Hit-stop (60–90 ms) on crash/stumble; splash FX for puddles |
| Q10 | UI | chunky 3D buttons, confetti, count-ups, custom icon set (~50) | Quiet Lobby, new screens in the same kit |
| Q11 | Audio | 4-stem adaptive music, ambience per district, pooled SFX, haptics strength | Mix with other apps' music; Zen ambience track |
| Q12 | Proof | — | Internal side-by-side captures (ours vs reference) in `research/compare/` at the end of each wave + scored checklist (never shipped) |

## 2. Feature matrix (shipped game after v2)

PARITY = genre standard. NEW = not in the reference baseline listed in research §7. "verify" = could not be confirmed absent in the reference.

### Parity (18)
P1 3-lane run, jump, roll, lane switch · P2 coins + gems · P3 power-up set (magnet, double, dash) · P4 revive (Second Wind) · P5 missions (Orders) · P6 characters + outfits (8×3) · P7 store (upgrades, boosts, cosmetics) · P8 daily login · P9 season pass (Monsoon Pass) · P10 chaser (Gobble) · P11 extra-life ride (scooter charges) · P12 power-up upgrades · P13 leaderboard (AI rivals, labelled) · P14 trophies · P15 free daily spin (free only) · P16 rank multiplier · P17 tutorial onboarding (no skip) · P18 local save with backup

### New — already in v1 (12)
N1 Pick-Your-District any time · N2 Daily Route with rule twists (Mirror Lanes, Moon Gravity, Coin Storm, Night Fog) · N3 Sticker Album (6×12) · N4 quality tiers + 30/60 fps + auto-detect (verify) · N5 accessibility: tap zones, left-handed, reduce motion, colour-blind, hints (verify) · N6 adaptive stem music by Rush tier · N7 bot-proven fair patterns, visible Rush tiers · N8 near-miss "shave" combos · N9 parcel pickups · N10 UI colour themes + trails · N11 Time Bubble slow-mo · N12 haptics strength

### New — built in v2 (18)
| ID | Feature | Research link | Wave |
|---|---|---|---|
| N13 | **Fair-Ads Contract**: rewarded-only, visible daily cap, reward paid even if the ad fails; explained on a settings card | F1, complaint #1 | A |
| N14 | **Crash-safe Run Resume**: run = seed + input log; app killed or crashed → "Resume your run" on next launch (once per run) | F2, complaint #2 | B |
| N15 | **Save Health + recovery code**: last-save time, backup status, export/import a signed transfer code (offline, no login) | F3, complaint #2 | A |
| N16 | **Monsoon Weather gameplay**: in-run weather cycle; puddle lanes (splash streak bonus), gusts drift airborne coin arcs, lightning flash previews obstacles ahead (flash reduced by setting) | F5, novelty gap | B |
| N17 | **Delivery Contracts**: optional parcel with a rule — hot chai (≤ N jumps), glass bangles (no stumbles/hard landings), kulfi (deliver within distance), marigolds (collect X flowers) | F6 | B |
| N18 | **Kite Glide**: the glider power-up becomes a kite riding wind lanes, with a kite-cut bonus | F8 | B |
| N19 | **Festival Calendar with opt-out**: date-based décor (Diwali diyas, Holi colours, Eid lights, Uttarayan kites, Onam boats, Christmas stars); never gates progress; toggle in settings | F9 | C |
| N20 | **Ghost runs + route codes**: race your best ghost on any seed; share a route code (seed + district + inputs) by the share sheet; friend's ghost replays in your run | F10/F11 | C |
| N21 | **Earn-every-courier labels + no paid randomness pledge** ("about N runs to earn") | F12/F13 | A |
| N22 | **Gentle Monsoon assist**: speed cap 85%, +25% reaction window, free umbrella shield each run; scores tagged | F15 | B |
| N23 | **Quiet Lobby**: no pop-ups on launch (badges instead), ≤ 5 side buttons | F16 | A |
| N24 | **Own-music friendly audio**: game mixes with other apps; "keep SFX, mute music" | F17 | A |
| N25 | **Bazaar Rebuild**: deliveries earn materials; restore 6 flood-hit stalls per district; each restoration unlocks a perk or cosmetic; no timers or energy | F18 | C |
| N26 | **Chai-Break Sprint**: 90-second runs with a finish line and full rewards | F19 | B |
| N27 | **Postcard Mode**: freeze a moment, orbit the camera, frames and stickers, share via the share sheet | F22 | C |
| N28 | **Zen Monsoon Ride**: no-fail calm ride with ambient music | F23 | B |
| N29 | **Family Mode**: parent PIN, external links locked, session-length reminder, ads off | F21 | A |
| N30 | **Expressive couriers**: eyes and mouth react (wide eyes + "O" mouth on crash, squint on cheer), squash & stretch, 20+ animation states | quality bar | D |

**Count: 18 parity vs 30 new → 62.5% new** (target ≥ 50%). Even if every "verify" item (N4, N5) turns out to exist in the reference, new stays at 28/48 = 58%.

## 3. Systems design (v2 additions)

### 3.1 Run modes (`RunSim.mode`)
`endless` (default), `daily` (v1), `sprint` (finish line at 90 s of distance at current speed curve; rewards ×1, no chaser at the end), `zen` (collisions disabled, no Gobble, coins ×0.25, ambience track), `ghost` (endless/daily seed + ghost courier). Assist is a flag that works with any mode except leaderboards.

### 3.2 Determinism and input log (N14, N20)
The sim already runs at a fixed 60 Hz from a seed. Add `RunSim.input_log: PackedInt32Array` of `(tick << 4) | key` entries. Resume = rebuild sim from cfg and fast-forward the log headless (≈ 18k steps per 5 minutes; target < 1.5 s on device, with a "Catching up…" card). Ghost = a second, render-only `RunSim` driven by the friend's log; if it diverges, the ghost fades out (cosmetic only, never affects score). Route code = base64url of `{v, district, seed, twist, log}` with a CRC.

### 3.3 Weather director (N16)
Per run a deterministic weather timeline from the seed: drizzle → downpour (puddles spawn in 1–2 lanes, rain ×2) → gust bursts (airborne coin arcs drift up to 0.6 lane, never into an obstacle lane; validator checks) → storm district adds lightning reveals 3 rows ahead (1.2 s). Puddles never hide obstacles. Splash streak: 3 puddles without stumbling = +1 combo.

### 3.4 Contracts (N17)
One optional contract offered at run start (accept/decline). Rules evaluated in the sim (events `contract_fail`, `contract_done`), shown on the HUD as an icon + counter. Reward: stars (coins) + materials for Bazaar Rebuild. Kotlin owns the catalogue and rewards; Godot evaluates rules.

### 3.5 Bazaar Rebuild (N25)
Per district 6 stalls × 3 levels, paid with materials (`brick`, `cloth`, `paint`) earned from deliveries and contracts. Restored stalls give small perks (e.g. +5% coins in that district, a trail, a sticker page). Pure Kotlin, unit-tested; the home stage shows restored stall count as lit lanterns.

### 3.6 Save system (N14, N15)
Atomic save + `.bak` (v1). Add `runsnap.json` (cfg + input log + tick), written every 2 s by Godot via the bridge and on pause/background; deleted on run end. Recovery code = gzip+base64 of the save JSON with an HMAC (key in the app; tamper-evident, not secret).

## 4. Screens and flow changes
Home (Quiet Lobby: Daily, Route, Pass, Rebuild, Modes) · Modes sheet (Endless, Sprint, Zen, Ghost, Daily) · Contract card at run start · Rebuild screen per district · Save Health screen (Settings › Data) · Family Mode (Settings › Family) · Postcard mode (from Pause) · Festival toggle and Fair-Ads card (Settings) · Shop: "≈ N runs to earn" labels.

## 5. Performance budgets (enforced)
Run scene ≤ 80k prims, ≤ 60 draws, ≤ 6 MB new textures. Weather particles: Low 300 / Medium 700 / High 1400 drops. Ghost courier uses the same mesh with a translucent tint (no extra skeleton work beyond one Skeleton3D). Resume catch-up ≤ 1.5 s.

## 6. Test plan
- JVM: contracts rewards, Rebuild costs/perks, recovery code round-trip and tamper rejection, Family Mode gate, Fair-Ads reward-on-failure, earn-time labels.
- Godot headless: validator covers sprint/assist/weather (gust coin arcs never cross obstacle lanes); determinism test (same seed + log → identical report, run twice); resume test (cut at random ticks, resume, compare final report with uninterrupted run).
- Device (Realme): every screen, every district, every power-up and mode; 20-minute autopilot soak (fps, frame times, thermals via `dumpsys thermalservice`, memory via `dumpsys meminfo`); cold start ×5 (`am start -W`); background mid-run → Pause; kill mid-run → Resume offer; release-build smoke.

## 7. Risks
| Risk | Mitigation |
|---|---|
| Ghost/resume divergence on other phones | Ghost is cosmetic; resume runs on the same device; determinism test in CI |
| Weather hurts fairness | Validator rules + playtest; puddles are bonus-only |
| Festival content sensitivity | Décor only, opt-out, no religious figures; reviewed list in `docs/FESTIVALS.md` |
| Frame budget with Blender couriers + weather | Budgets in §5, tier scaling, soak test |
| Scope | Waves A→E in order; anything cut is listed in IMPLEMENTATION_NOTES |

## 8. Delivery order (no approval stops)
0. Backup `/Volumes/Work/Raj/backup/Comet Couriers backup 1.zip` after the Blender courier work completes.
1. Phase 0A reference teardown on the phone (internal only) → `research/REFERENCE_TEARDOWN.md`.
2. Waves A (app systems) → B (gameplay modes, weather, contracts, resume) → C (ghosts, rebuild, festivals, postcard) → D (character expressiveness) → E (device QA, soak, release, docs: README, ARCHITECTURE, CLAUDE.md, IMPLEMENTATION_NOTES).
