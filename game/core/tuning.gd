class_name Tuning
extends RefCounted
## Every gameplay number in one place (docs/MASTER_GAME_PLAN.md §4.2 and §5).

const LANE_W := 2.4
const START_ROW_D := 72.0          # first obstacle row: the opening stretch is for the intro
const DRAW_AHEAD := 230.0          # track built ahead of the player (m)
const KEEP_BEHIND := 14.0          # objects kept behind the player (m)

# Rush tiers: distance where each starts, and the minimum reaction window (= time between rows).
const TIER_AT: Array[float] = [0.0, 250.0, 600.0, 1000.0, 1500.0, 2100.0, 2800.0, 3600.0, 4500.0, 5500.0]
const REACT: Array[float] = [1.00, 0.95, 0.90, 0.85, 0.80, 0.74, 0.68, 0.62, 0.56, 0.50]
const ONCOMING: Array[float] = [0.0, 0.0, 0.10, 0.15, 0.20, 0.25, 0.30, 0.35, 0.40, 0.45]
const HAZARD: Array[float] = [0.0, 0.03, 0.10, 0.15, 0.20, 0.25, 0.30, 0.35, 0.40, 0.45]
const MAX_TIER := 10

# Body and obstacle geometry (metres).
const PLAYER_HALF_W := 0.36
const PLAYER_HALF_D := 0.30
const OBST_HALF_W := 1.0
const STAND_H := 1.7
const ROLL_H := 0.8
const JUMP_H := 1.75
const POD_H := 2.6               # bamboo scaffold walkway height
const BOUNCE_LAND := 2.5         # the tarp-sling bounce lands this far onto the scaffold walkway (docs/MASTER_PLAN_V3.md G4)
const STACK_H := 2.3
const STEP_UP := 0.35              # how far up a surface may be and still count as "ground"
const LANE_TIME := 0.18           # lane switch duration (s) at run start: smooth S-curve, see RunSim._move_lane
const LANE_TIME_FAST := 0.13      # ... at top speed (fairness at the shortest reaction windows, validated)
const INPUT_BUFFER := 0.15
const COYOTE := 0.09

# Rookie assist (first runs): tiers come 1.5x later and rows are 25% further apart in time.
const ROOKIE_STRETCH := 1.5
const ROOKIE_BEAT := 1.25

## Lane switch duration at speed v: slower and smoother early, quicker at top speed.
static func lane_time(v: float) -> float:
	return lerpf(LANE_TIME, LANE_TIME_FAST, clampf((v - 11.0) / 15.0, 0.0, 1.0))

static func lane_x(lane: int) -> float:
	return (lane - 1) * LANE_W

static func speed(d: float, stretch := 1.0) -> float:
	var x := maxf(d, 0.0) / stretch
	var v := 11.0 + 15.0 * (1.0 - exp(-x / 1400.0)) + 4.0 * clampf((x - 3000.0) / 3000.0, 0.0, 1.0)
	return minf(v, 30.0)

static func tier(d: float, stretch := 1.0) -> int:
	var t := 1
	for i in TIER_AT.size():
		if d >= TIER_AT[i] * stretch:
			t = i + 1
	return t

static func beat(t: int, rookie := false) -> float:
	return REACT[clampi(t, 1, MAX_TIER) - 1] * (ROOKIE_BEAT if rookie else 1.0)

## Jump airtime: always lands before the next row.
static func airtime(b: float) -> float:
	return minf(0.62, 0.88 * b)

static func roll_time(b: float) -> float:
	return minf(0.62, 0.88 * b)

## How many lanes a player can cross between two rows.
static func max_shift(b: float) -> int:
	return 2 if b >= 0.75 else 1

static func oncoming_speed(t: int) -> float:
	return 5.5 + 0.65 * t

## Courier Rank multiplier (§7.3).
static func rank_multiplier(rank: int) -> int:
	return mini(1 + rank / 2, 20)
