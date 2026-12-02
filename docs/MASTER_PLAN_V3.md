# Comet Couriers — Master Plan v3: "Make the run ours"

Owner feedback (2026-12-02): *"our game looks same as reference app — we had to give 50% unique feature or game play."*
v2 added 30 new features, but most of them live in menus. The **run screen**, the thing players look at 95% of the time,
still copied the reference's signature rules and layout. v3 replaces them. No approval stops (owner instruction).

Evidence: `research/compare/run_side_by_side_2026-12-01.jpg` and `research/compare/v3_before_run_2026-12-02.jpg`.

## 1. Audit of the v2 run screen
| # | Element | v2 | Verdict |
|---|---|---|---|
| 1 | Swipe lanes, jump, roll | 3 lanes, swipes | Genre (keep) |
| 2 | Track surface | two raised strips per lane + glowing lines + cross planks = rails and sleepers, on a viaduct | **Reference-like** |
| 3 | Low barrier (jump) | yellow board with black diagonal stripes | **Reference-like** |
| 4 | High barrier (roll) | red board with white stripes on two posts | **Reference-like** |
| 5 | Long obstacle you run on top of | 10 m "pods" with headlights, windows and a ramp up to the roof | **Reference signature** |
| 6 | Oncoming movers | the same pods driving at you | **Reference signature** |
| 7 | Stumble consequence | a chaser (Gobble) appears behind you; a second stumble = caught | **Reference signature** |
| 8 | Extra life | double-tap a Hover Scooter: ride 20 s, survive one crash | **Reference signature** |
| 9 | Score multiplier | "x2" pill + score top-right, coins under it, pause top-left | **Reference-like** |
| 10 | Score power-up | Double Stars (x2) | Genre |
| 11 | Intro | chaser beeps and chases you off the start | **Reference-like** |
| 12 | Parcel ring delivery | 1 parcel per ~700 m, deliver through a ring | Ours, but too rare to notice |

## 2. The bar (measurable)
- **U1 — no reference signatures:** items 2–9 and 11 above are gone from the run (checked against this table).
- **U2 — at least 50% unique gameplay:** of the run-screen inventory in §6, at least half the items are
  neither the reference's nor genre-standard. Elements that only change the look of a genre item count as genre.
- **U3 — different at a glance:** a side-by-side screenshot shows a different silhouette (courier with a head-load of
  parcels), a different street (ground-level bazaar with stall fronts and tarps, no rails) and a different HUD.
- **Unchanged bars:** validator PASS (perfect bot 0 crashes, assist bot 0 crashes), replay test PASS, JVM tests green,
  60 fps at Medium on the Realme.

## 3. Core gameplay changes
**G1 — Head-Load Stack (multiplier you can see).** The courier carries parcels on their head like a market porter.
Parcels are picked up in the lanes (about every 90–150 m on the safe path). Each parcel on your head adds +1 to the
score multiplier (max 8). The stack sways with lane changes and squashes on landings.

**G2 — Doorstep Drops (lane goal).** Customers lean out of stall windows and balconies at the street edge with a glowing
order bubble. Pass them in the outer lane on their side with a parcel on your head and the courier tosses the top
parcel: tip coins (5, rising with the drop streak to 15) and +100 × multiplier score. Every drop sits on a lane the
generator already proved safe (the golden path), so chasing drops never makes a track unfair. Trade-off: every drop
lowers your multiplier and your cushion (G3). Replaces the rare parcel ring.

**G3 — Stack Cushion and Dizzy (no chaser).** No chaser exists any more.
- A side bump or graze makes the courier dizzy for 8 s and spills half the stack.
- A second stumble while dizzy is a tumble (crash).
- A crash while carrying 3+ parcels does not end the run: the whole stack bursts and the courier gets back up.
  The stack is your extra life.

**G4 — Tarp Bounce onto bamboo scaffolds.** The flood-hit bazaar is being rebuilt. The long lane blockers are bamboo
scaffolds wrapped in blue tarp. Instead of walking up a ramp, a springy tarp sling at the front bounces you up in a
high arc onto the scaffold's plank walkway. Coins follow the arc.

**G5 — Wandering cows.** Some lane blockers are cows that amble into their lane from the next one while you approach.
They always settle at least two rows before you reach them, so the track stays fair, but you have to watch for them.

**G6 — Restock Crates (replaces the Hover Scooter).** Double-tap during a run to grab a crate of three parcels for your
stack: an instant +3 multiplier and a ready cushion. The shop, rewards and onboarding text change with it.

**G7 — Lucky Twine (replaces Double Stars).** For its duration the stack is tied down: stumbles spill nothing and drops
tip double.

**Intro:** a stall keeper loads two parcels onto the courier's head and they run off. No chaser.

## 4. Look changes
- **V1 Street:** ground-level wet flagstone street, stone gutters between lanes with running rainwater, chalk lane
  marks. Continuous stall fronts on both edges (counters, sloped awnings, goods, signboards) with windows where
  customers appear. Blue and saffron tarps and marigold strings across the street overhead. No railings, no viaduct.
- **V2 Obstacles:** fruit-crate rows (jump), laundry lines with saris (roll), bamboo pole on trestles (jump or roll),
  spice sacks (blocker, kept), cows (blocker), bamboo scaffold + tarp sling (long), cycle-rickshaw convoys (oncoming).
- **V3 Courier:** parcel stack on the head (wobble, spill, burst), toss arc to the customer.
- **V4 Customers:** simple waving figures in stall windows with an order bubble; a thank-you burst on a drop.
- **V5 HUD:**
  - top-left: a paper delivery ticket with score, Rush tier and distance;
  - top-right: pause;
  - top-centre: tips (coins) and the next drop arrow ("◀ 40 m");
  - left edge: the parcel stack gauge with the multiplier;
  - bottom-right: restock crates.
- **V6:** Gobble leaves the run (kept only where the app shows the mascot in menus, if anywhere).

## 5. Economy and save compatibility
- **Drop rewards:** drops are about 10× more frequent than v2 deliveries, so each reward per delivery is lowered:
  - XP 100 → 15;
  - sticker chance 1/4 → 1/20;
  - materials: 1 per 3 drops;
  - "Deliver N parcels" orders: 6 + rank × 2;
  - trophies at 50 / 1,000.
- **Restock crates:** stored in the existing `scooters` save field, so no migration is needed.
- **Route codes and ghosts:** become `CCR2` because tracks change; v1/v2 codes are refused with a clear message, and
  stored ghosts from v2 are dropped.

## 6. Run-screen inventory (target after v3)
| # | Element | Class |
|---|---|---|
| 1 | Swipe lanes, jump, roll | Genre |
| 2 | Ground-level bazaar street with gutters, stall fronts and tarps | **Ours** |
| 3 | Fruit crates / laundry line / bamboo pole (jump, roll, either) | Genre (look only) |
| 4 | Spice sacks blocker | Genre |
| 5 | Bamboo scaffold reached by a **tarp bounce** | **Ours** |
| 6 | Oncoming rickshaw convoy | Genre |
| 7 | Wandering cows that settle into a lane | **Ours** |
| 8 | Coin lines | Genre |
| 9 | Head-Load Stack multiplier | **Ours** |
| 10 | Doorstep Drops with tips and streaks | **Ours** |
| 11 | Stack Cushion (extra life from your stack) | **Ours** |
| 12 | Dizzy + spill instead of a chaser | **Ours** |
| 13 | Restock Crates (double-tap) | **Ours** |
| 14 | Lucky Twine | **Ours** |
| 15 | Magnet / Kite Glide / Comet Dash | Genre |
| 16 | Time Bubble slow-mo | **Ours** (v1) |
| 17 | Near-miss shave combos | **Ours** (v1) |
| 18 | Monsoon puddle splash streaks | **Ours** (v2) |
| 19 | Delivery contracts | **Ours** (v2) |
| 20 | Rush tiers shown in the run | **Ours** (v1) |
| 21 | Weather, festival décor, district looks | **Ours** |
| 22 | HUD: ticket, stack gauge, drop arrow | **Ours** |
| 23 | Chase camera | Genre |
| 24 | Revive (Second Wind) | Genre |

Target: 16 of 24 unique (67%); reference signatures 0.

## 7. Delivery order (no approval stops)
1. **Sim + generator:** G1, G2, G3, G4, G5, G6, G7, intro; validator and replay test green.
2. **Look:** street, obstacle meshes, stack, toss, customers, no chaser; baked kits rebuilt.
3. **HUD:** new layout and banners.
4. **App:** texts (shop, onboarding, splash tips, power-up names), economy rebalance, CCR2 codes, JVM tests.
5. **QA:** desktop before/after strip, device run and 10-min soak, release build, docs (QA report, implementation notes,
   README, CLAUDE.md, this table filled in).

## 8. Results (2026-12-02)
Evidence: `research/compare/v3_before_after_2026-12-02.jpg` (desktop), `research/compare/v3_after_2026-12-02.jpg` (v2 vs v3 on the Realme).

| Bar | Result |
|---|---|
| U1 no reference signatures | **Met.** Rails and sleepers, striped barriers, train-like pods with ramps and oncoming pods, the chaser (and its intro), the double-tap ride, and the reference HUD layout are all gone from the run |
| U2 ≥ 50% unique | **Met: 16 of 24** run-screen items (67%), table in §6 unchanged by implementation |
| U3 different at a glance | **Met** on the phone: courier with a head-load, stall-lined flagstone street, paper ticket HUD, stack gauge, customers with order bubbles |
| Fairness | validator PASS: perfect bot 360 runs / 2,520 km / 0 crashes; assist bot 120 runs / 840 km / 0 crashes; human-like median 1,683 m (v2: 1,169 m, longer because of the Stack Cushion) |
| Replay | resume_test PASS (endless, sprint, zen, assist, two contracts) |
| JVM tests | 32/32 |

Deviations are listed in `docs/IMPLEMENTATION_NOTES.md` (v3 section). Device performance is in `docs/QA_REPORT.md`.
