class_name RunSim
extends RefCounted
## One run, simulated without any nodes (docs/MASTER_GAME_PLAN.md §4). Deterministic for a seed and input log.
## run.gd feeds it inputs and real time; view.gd draws it; tests/validate.gd drives it headless with a bot.

const POWER_BASE := {magnet = 10.0, glider = 8.0, dash = 4.0, twine = 10.0, time = 5.0}
const POWER_MAX := {magnet = 22.0, glider = 18.0, dash = 9.0, twine = 22.0, time = 10.0}
# Head-Load Stack (docs/MASTER_PLAN_V3.md G1-G3, G6): parcels on the courier's head add to the score multiplier,
# are tossed to customers at doorstep drops, spill on stumbles and cushion one crash when there are enough of them.
const MAX_STACK := 8
const START_STACK := 2           # the stall keeper loads two parcels at the start
const CUSHION_MIN := 3
const RESTOCK := 3               # parcels in one Restock Crate
const GLIDE_Y := 8.5

var gen: TrackGen
var rookie := false
var time := 0.0
var dp := 0.0
var v := 11.0
var tier := 1
var best_tier := 1
var alive := true
var running := false            # false: standing still (home screen, countdown)
var events: Array = []          # drained by run.gd every frame

# player
var lane := 1
var lane_from := 1
var x := 0.0
var x_from := 0.0
var lane_t := 1.0
var y := 0.0
var vy := 0.0
var grounded := true
var left_ground_at := -10.0
var jumped := false
var roll_left := 0.0
var roll_total := 0.6
var roll_on_land := false
var fast_fall := false
var gravity := 36.0
var stumble_t := 0.0
var invuln := 0.0
var buffer: Array = []          # [key, time]

# powers and boosts
var powers := {}                # name -> seconds left
var power_len := {}             # name -> full duration (HUD rings)
var upgrades := {}              # name -> level 0..6
var shield := 0                 # bubble shields
var crates := 0                  # Restock Crates (double-tap): +3 parcels each
var boost_t := 0.0
var speed_factor := 1.0
var gravity_scale := 1.0         # Daily Route "Moon Gravity"

# score and stats (RunReport)
var score := 0.0
var coins := 0
var gems := 0
var mult := 1
var spark := 0
var shaves := 0
var combo := 0
var combo_t := 0.0
var comet := 0.0
var deliveries := 0
var stack := START_STACK         # parcels on the courier's head
var best_stack := START_STACK
var drop_streak := 0
var tips := 0
var cushions := 0
var spilled := 0
var bouncing := false            # rising off a tarp sling (no landing until the arc tops out)
var _last_sling := -1
var jumps := 0
var rolls := 0
var lane_changes := 0
var powerups_used := 0
var revives := 0
var crash_kind := ""

# v2 (docs/MASTER_PLAN_V2.md §3): modes, assist, delivery contracts, monsoon puddles
const SPRINT_TIME := 90.0        # Chai-Break Sprint: a full run in 90 s (N26)
const ZEN_TIME := 180.0          # Zen Monsoon Ride (N28): no-fail, ends by itself after 3 minutes
const ZEN_MAX_V := 15.0
var mode := "endless"            # endless, sprint, zen
var assist := false              # Gentle Monsoon (N22): 85% speed; run.gd also builds the track with rookie spacing
var run_time := 0.0              # seconds spent actually running
var finished := false            # sprint finish line / zen ride over (the run ends without a crash)
var contract := {}               # Delivery Contract (N17): {kind, n, d}
var contract_state := ""         # "", "done", "fail"
var _contract_broke := false
var puddles: Array = []          # Vector2(lane, d): rain districts, during downpours (N16)
var _pud_ci := 0
var _pud_last := -99.0
var splashes := 0
var splash_streak := 0
var world := 0

# live objects
var active: Array = []          # TrackGen.Obst within the draw window
var live_pickups: Array = []    # TrackGen.Pickup within the draw window
var coin_lo := 0
var coin_hi := 0
var taken := PackedByteArray()
var air_coins := PackedVector3Array()
var air_taken := PackedByteArray()
var collected: Array = []       # coin positions collected this frame (for fly-to-HUD effects)

func _init(seed_value: int, world_id := 0, is_rookie := false, start_d := 0.0) -> void:
	rookie = is_rookie
	world = world_id
	gen = TrackGen.new(seed_value, world_id, is_rookie, start_d)
	dp = start_d
	gen.ensure(dp + Tuning.DRAW_AHEAD + 90.0)
	_spawn()

func power_seconds(name: String) -> float:
	# Lucky Twine keeps the save key of the upgrade it replaced ("double")
	var lv: int = upgrades.get("double" if name == "twine" else name, 0)
	return lerpf(POWER_BASE[name], POWER_MAX[name], lv / 6.0)

func score_multiplier() -> int:
	var m := mult + spark + stack
	if comet > 0.0:
		m *= 2
	return m

## World time scale (Time Bubble slows everything, including the player's animations).
func time_scale() -> float:
	return 0.65 if powers.has("time") else 1.0

func beat() -> float:
	return Tuning.beat(tier, rookie)

func is_rolling() -> bool:
	return roll_left > 0.0

func gliding() -> bool:
	return powers.has("glider")

## 0..1 while the courier is dizzy after a stumble (the view draws the wobble).
func dizzy() -> float:
	return clampf(stumble_t / 8.0, 0.0, 1.0)

# ------------------------------------------------------------------ main step

func step(dt: float, inputs: Array) -> void:
	events.clear()
	collected.clear()
	if not alive or finished:
		return
	time += dt
	for k: String in inputs:
		buffer.append([k, time])
	if not running:
		buffer.clear()
		_spawn()
		return
	gen.ensure(dp + Tuning.DRAW_AHEAD + 90.0)
	var t := Tuning.tier(dp, gen.stretch)
	if t > tier:
		tier = t
		best_tier = maxi(best_tier, t)
	var b := Tuning.beat(tier, rookie)
	var at := Tuning.airtime(b)
	gravity = 8.0 * Tuning.JUMP_H / (at * at) * gravity_scale
	roll_total = Tuning.roll_time(b)
	var target := 1.0
	if powers.has("dash"):
		target = 1.6
	elif boost_t > 0.0:
		target = 1.25
	# ease in and out of speed bursts so a burst ending never ruins a jump already in the air;
	# held steady during a tarp-sling bounce, whose arc was solved for the launch speed
	if not bouncing:
		speed_factor = move_toward(speed_factor, target, (3.0 if target > speed_factor else 1.2) * dt)
	v = Tuning.speed(dp, gen.stretch) * speed_factor
	if assist:
		v *= 0.85
	if mode == "zen":
		v = minf(v, ZEN_MAX_V)
	_handle_inputs(at)
	var dp_prev := dp
	dp += v * dt
	_spawn()
	_move_lane(dt)
	_vertical(dt)
	_collide(dp_prev)
	if not alive:
		return
	_collect(dp_prev)
	_pickups(dp_prev)
	_marks(dp_prev)
	_timers(dt)
	_puddles(dp_prev)
	_contract_check()
	run_time += dt
	score += v * dt * score_multiplier()
	_despawn()
	if (mode == "sprint" and run_time >= SPRINT_TIME) or (mode == "zen" and run_time >= ZEN_TIME):
		finished = true
		events.append({t = "finish", mode = mode})

# ------------------------------------------------------------------ input

func _handle_inputs(airtime: float) -> void:
	var i := 0
	while i < buffer.size():
		var key: String = buffer[i][0]
		var at: float = buffer[i][1]
		if time - at > Tuning.INPUT_BUFFER:
			buffer.remove_at(i)
			continue
		if _try(key, airtime):
			buffer.remove_at(i)
		else:
			i += 1

func _try(key: String, airtime: float) -> bool:
	match key:
		"L", "R":
			var dir := -1 if key == "L" else 1
			var to := lane + dir
			if to < 0 or to > 2:
				events.append({t = "edge"})
				return true
			lane_from = lane
			lane = to
			x_from = x
			lane_t = 0.0
			lane_changes += 1
			events.append({t = "lane", dir = dir})
			return true
		"U":
			if gliding():
				return true
			var can := grounded or (time - left_ground_at <= Tuning.COYOTE and not jumped)
			if not can:
				return false
			vy = 4.0 * Tuning.JUMP_H / airtime * sqrt(gravity_scale)
			grounded = false
			jumped = true
			roll_left = 0.0
			fast_fall = false
			jumps += 1
			events.append({t = "jump"})
			return true
		"D":
			if gliding():
				return true
			if grounded:
				roll_left = roll_total
				rolls += 1
				events.append({t = "roll"})
			else:
				fast_fall = true
				vy = minf(vy, -14.0)
				roll_on_land = true
				events.append({t = "dive"})
			return true
		"T":
			if crates > 0 and stack < MAX_STACK:
				crates -= 1
				_add_parcels(RESTOCK)
				events.append({t = "restock", n = stack})
			return true
	return true

# ------------------------------------------------------------------ movement

func _move_lane(dt: float) -> void:
	if lane_t < 1.0:
		lane_t = minf(1.0, lane_t + dt / Tuning.lane_time(v))
		var u := lane_t
		# No snap, no overshoot. At low speed a smooth S-curve e = 1 - (1-u)^3 (1+3u) (zero speed at both ends);
		# blending by speed into an ease-out cubic 1 - (1-u)^3 (quick start, soft landing) so fast dodges and
		# roof drops stay as responsive as the validated design.
		var s_curve := 1.0 - pow(1.0 - u, 3) * (1.0 + 3.0 * u)
		var ease_out := 1.0 - pow(1.0 - u, 3)
		var e := lerpf(s_curve, ease_out, clampf((v - 14.0) / 8.0, 0.0, 1.0))
		x = lerpf(x_from, Tuning.lane_x(lane), e)
	else:
		x = Tuning.lane_x(lane)

func ground_at(px: float, d: float, cur_y: float) -> float:
	var g := 0.0
	for o: TrackGen.Obst in active:
		if o.top < 0.0 or o.smashed or o.ramp:
			continue
		if absf(px - Tuning.lane_x(o.lane)) > 1.25:
			continue
		var n := o.near(dp)
		var f := o.far(dp)
		if d < n or d > f:
			continue
		var top := o.top_at(d, dp)
		if top <= cur_y + Tuning.STEP_UP and top > g:
			g = top
	return g

func _vertical(dt: float) -> void:
	if gliding():
		grounded = false
		y = move_toward(y, GLIDE_Y, 12.0 * dt)
		vy = 0.0
		return
	var g := ground_at(x, dp, y)
	# Tarp Bounce (G4): the sling throws the courier in an arc that lands BOUNCE_LAND m onto the scaffold walkway, at
	# any speed (the arc is solved from the distance to the scaffold front). It also catches a courier dropping onto it
	# (a jump just before it, the end of a Kite Glide), as the old ramp surface did.
	var sling: TrackGen.Obst = null
	if grounded and y < 0.4:
		sling = _sling_under()
	elif not grounded and vy < 0.0 and y < Tuning.POD_H + 0.6:
		sling = _sling_under()
		if sling != null and sling.id == _last_sling:
			sling = null
	if sling != null:
		_last_sling = sling.id
		var t_land := (maxf(sling.d1 - dp, 0.5) + Tuning.BOUNCE_LAND) / maxf(v, 1.0)
		vy = (Tuning.POD_H - y + 0.5 * gravity * t_land * t_land) / t_land
		grounded = false
		bouncing = true
		jumped = true
		left_ground_at = time
		roll_left = 0.0
		events.append({t = "bounce"})
	if grounded:
		if g < y - 0.06:
			grounded = false
			left_ground_at = time
			vy = 0.0
		else:
			y = g
	if not grounded:
		var grav := gravity * (2.6 if fast_fall else 1.0)
		vy -= grav * dt
		y += vy * dt
		if bouncing and vy <= 0.0:
			bouncing = false
		g = ground_at(x, dp, maxf(y, g))
		if y <= g and not bouncing:
			y = g
			var hard := vy < -9.0
			vy = 0.0
			grounded = true
			jumped = false
			fast_fall = false
			events.append({t = "land", hard = hard})
			if roll_on_land:
				roll_on_land = false
				roll_left = roll_total
				rolls += 1
				events.append({t = "roll"})

func _sling_under() -> TrackGen.Obst:
	for o: TrackGen.Obst in active:
		if o.ramp and dp >= o.d0 and dp <= o.d1 and absf(x - Tuning.lane_x(o.lane)) < 1.0:
			return o
	return null

# ------------------------------------------------------------------ collisions

func _collide(dp_prev: float) -> void:
	var h := Tuning.ROLL_H if (roll_left > 0.0 or fast_fall) else Tuning.STAND_H
	var hd := Tuning.PLAYER_HALF_D
	var reach := Tuning.PLAYER_HALF_W + Tuning.OBST_HALF_W * 0.85
	var safe := invuln > 0.0 or gliding()
	for o: TrackGen.Obst in active:
		if o.smashed or o.ramp:
			continue
		var dx := absf(x - Tuning.lane_x(o.lane))
		var n_prev := o.near(dp_prev)
		var n_now := o.near(dp)
		var f_now := o.far(dp)
		var mid_prev := (n_prev + o.far(dp_prev)) * 0.5
		var crossing := dp_prev < mid_prev and dp >= (n_now + f_now) * 0.5
		if o.top < 0.0:
			# thin obstacle: any overlap is a hit
			if dp + hd < n_now or dp_prev - hd > f_now:
				continue
			var y_hit := y < o.y1 and y + h > o.y0
			if dx < reach and y_hit and not safe:
				if dx > reach * 0.78:
					_graze(o)
				else:
					_hit(o, "front")
				if not alive:
					return
			elif crossing and not o.shaved:
				_shave_check(o, dx, reach, h, y_hit)
		else:
			if y >= o.top - Tuning.STEP_UP:
				continue
			if dx >= reach:
				if crossing and not o.shaved:
					_shave_check(o, dx, reach, h, true)
				continue
			if safe:
				continue
			if dp_prev + hd <= n_prev and dp + hd > n_now:
				_hit(o, "front")
			elif dp + hd > n_now and dp - hd < f_now:
				_hit(o, "side")
			if not alive:
				return

func _shave_check(o: TrackGen.Obst, dx: float, reach: float, h: float, y_overlap: bool) -> void:
	var close := false
	if dx < reach:
		# cleared over or under it
		if y >= o.y1:
			close = y - o.y1 < 0.32
		elif y + h <= o.y0:
			close = o.y0 - (y + h) < 0.22
	elif y_overlap:
		close = dx - reach < 0.32 and lane_t < 1.0
	if close:
		o.shaved = true
		shaves += 1
		combo += 1
		combo_t = 8.0
		score += 50.0 * score_multiplier()
		events.append({t = "shave", n = combo})
		if combo >= 5:
			combo = 0
			comet = 4.0
			events.append({t = "comet"})

func _smash(o: TrackGen.Obst) -> void:
	o.smashed = true
	events.append({t = "smash", id = o.id, lane = o.lane})

func _hit(o: TrackGen.Obst, kind: String) -> void:
	if mode == "zen":
		# no-fail ride: obstacles burst into petals and rain, a short bump, no chaser
		_smash(o)
		invuln = maxf(invuln, 1.0)
		events.append({t = "bump"})
		return
	if powers.has("dash") or comet > 0.0:
		_smash(o)
		return
	if kind == "side":
		lane = lane_from
		x_from = x
		lane_t = 0.0
		_stumble("side")
		return
	if shield > 0:
		shield -= 1
		_smash(o)
		invuln = 1.5
		events.append({t = "shield_pop"})
		return
	if _cushion():
		_smash(o)
		return
	_crash(o.kind)

func _graze(o: TrackGen.Obst) -> void:
	if mode == "zen":
		_hit(o, "front")
		return
	if shield > 0 or powers.has("dash") or comet > 0.0:
		_hit(o, "front")
		return
	o.smashed = true
	_stumble("graze")

func _stumble(why: String) -> void:
	if stumble_t > 0.0:
		# still dizzy: the courier tumbles over (no chaser in v3)
		if not _cushion():
			_crash("tumble")
		return
	stumble_t = 8.0
	invuln = maxf(invuln, 0.5)
	var lost := 0
	if not powers.has("twine") and stack > 0:
		lost = ceili(stack / 2.0)
		stack -= lost
		spilled += lost
	events.append({t = "stumble", why = why, lost = lost})

## Stack Cushion (G3): a crash with CUSHION_MIN+ parcels on the head bursts the stack instead of ending the run.
func _cushion() -> bool:
	if stack < CUSHION_MIN:
		return false
	events.append({t = "cushion", lost = stack})
	spilled += stack
	stack = 0
	cushions += 1
	stumble_t = 0.0
	invuln = maxf(invuln, 1.5)
	return true

func _add_parcels(n: int) -> void:
	stack = mini(MAX_STACK, stack + n)
	best_stack = maxi(best_stack, stack)

func _crash(kind: String) -> void:
	alive = false
	crash_kind = kind
	events.append({t = "crash", kind = kind})

func revive() -> void:
	alive = true
	crash_kind = ""
	revives += 1
	invuln = 2.5
	stumble_t = 0.0
	roll_left = 0.0
	for o: TrackGen.Obst in active:
		if o.near(dp) < dp + 40.0 and o.far(dp) > dp - 2.0 and not o.ramp:
			o.smashed = true
	y = ground_at(x, dp, 99.0)
	vy = 0.0
	grounded = true
	events.append({t = "revive"})

# ------------------------------------------------------------------ coins and pickups

func _collect(dp_prev: float) -> void:
	var c := gen.coins
	if taken.size() < c.size():
		taken.resize(c.size())
	while coin_lo < c.size() and c[coin_lo].z < dp - 4.0:
		coin_lo += 1
	coin_hi = coin_lo
	while coin_hi < c.size() and c[coin_hi].z <= dp + Tuning.DRAW_AHEAD:
		coin_hi += 1
	var magnet := powers.has("magnet")
	var ahead := 14.0 if magnet else 1.4
	var i := coin_lo
	while i < c.size() and c[i].z <= dp + ahead:
		if taken[i] == 0:
			var cv := c[i]
			var hit := false
			if magnet:
				hit = cv.z >= dp - 2.0
			else:
				hit = absf(cv.x - x) < 1.1 and absf(cv.y - (y + 0.85)) < 1.3 and cv.z >= dp_prev - 1.4
			if hit:
				taken[i] = 1
				coins += 1
				collected.append(cv)
		i += 1
	if air_coins.size() > 0:
		if air_taken.size() < air_coins.size():
			air_taken.resize(air_coins.size())
		for j in air_coins.size():
			if air_taken[j] == 0:
				var av := air_coins[j]
				if av.z <= dp + ahead and av.z >= dp - 2.0 and (magnet or (absf(av.x - x) < 1.2 and absf(av.y - (y + 0.85)) < 1.6)):
					air_taken[j] = 1
					coins += 1
					collected.append(av)
	if not collected.is_empty():
		events.append({t = "coin", n = collected.size()})

func _pickups(dp_prev: float) -> void:
	for pk: TrackGen.Pickup in live_pickups:
		if pk.taken:
			continue
		if pk.d > dp + 1.4 or (pk.d < dp_prev - 1.4 and pk.kind != "drop"):
			continue
		var dx := absf(Tuning.lane_x(pk.lane) - x)
		match pk.kind:
			"drop":
				if pk.d <= dp:
					_drop(pk, dx)
				continue
			"boost":
				if dx < 1.4:
					pk.taken = true
					boost_t = 2.0
					coins += 20
					events.append({t = "boost"})
				continue
			"pad":
				if dx < 1.1 and y < 0.5:
					pk.taken = true
					boost_t = 1.2
					events.append({t = "pad"})
				continue
		if dx > 1.15 or absf(pk.y - (y + 0.9)) > 1.6:
			continue
		pk.taken = true
		match pk.kind:
			"gem":
				gems += 1
				events.append({t = "gem"})
			"parcel":
				var full := stack >= MAX_STACK
				_add_parcels(1)
				if full:
					score += 50.0 * score_multiplier()
				events.append({t = "parcel", n = stack, full = full})
			_:
				_start_power(pk.kind)

## Doorstep Drop (G2): passing a customer in their lane with a parcel on the head tosses them the top parcel.
func _drop(pk: TrackGen.Pickup, dx: float) -> void:
	pk.taken = true
	var in_lane := dx < 1.3
	if in_lane and stack > 0:
		drop_streak += 1
		var tip := mini(15, 4 + drop_streak) * (2 if powers.has("twine") else 1)
		score += 100.0 * score_multiplier()
		stack -= 1
		deliveries += 1
		coins += tip
		tips += tip
		events.append({t = "deliver", tip = tip, streak = drop_streak, lane = pk.lane, d = pk.d})
	else:
		drop_streak = 0
		events.append({t = "drop_miss", lane = pk.lane, d = pk.d, empty = in_lane})

func _start_power(kind: String) -> void:
	var secs := power_seconds(kind)
	powers[kind] = secs
	power_len[kind] = secs
	powerups_used += 1
	events.append({t = "power", kind = kind})
	if kind == "glider":
		_glider_ribbon(secs)

func _glider_ribbon(secs: float) -> void:
	var d := dp + 18.0
	var end := dp + v * secs - 10.0
	var l := lane
	var k := 0
	while d < end:
		if k % 14 == 0 and k > 0:
			l = clampi(l + (1 if (k / 14) % 2 == 0 else -1), 0, 2)
		air_coins.append(Vector3(Tuning.lane_x(l), GLIDE_Y + 0.9, d))
		d += 2.6
		k += 1

func _marks(dp_prev: float) -> void:
	for m: Dictionary in gen.tier_marks:
		var md: float = m.d
		if md > dp_prev and md <= dp:
			events.append({t = "tier", tier = m.t})

func _timers(dt: float) -> void:
	for k: String in powers.keys():
		powers[k] -= dt
		if powers[k] <= 0.0:
			powers.erase(k)
			events.append({t = "power_end", kind = k})
			if k == "glider":
				invuln = maxf(invuln, 1.6)
			elif k == "dash":
				invuln = maxf(invuln, 1.0)
	invuln = maxf(0.0, invuln - dt)
	roll_left = maxf(0.0, roll_left - dt)
	if boost_t > 0.0:
		boost_t = maxf(0.0, boost_t - dt)
		if boost_t == 0.0:
			invuln = maxf(invuln, 0.8)
	comet = maxf(0.0, comet - dt)
	if stumble_t > 0.0:
		stumble_t = maxf(0.0, stumble_t - dt)
	if combo_t > 0.0:
		combo_t -= dt
		if combo_t <= 0.0:
			combo = 0

# ------------------------------------------------------------------ window management

func _spawn() -> void:
	var q := gen.obstacles
	while not q.is_empty() and (q[0] as TrackGen.Obst).spawn_d <= dp:
		active.append(q.pop_front())
	var p := gen.pickups
	while not p.is_empty() and (p[0] as TrackGen.Pickup).d <= dp + Tuning.DRAW_AHEAD:
		live_pickups.append(p.pop_front())

func _despawn() -> void:
	var i := 0
	while i < active.size():
		var o: TrackGen.Obst = active[i]
		if o.far(dp) < dp - Tuning.KEEP_BEHIND:
			active.remove_at(i)
		else:
			i += 1
	i = 0
	while i < live_pickups.size():
		var pk: TrackGen.Pickup = live_pickups[i]
		if pk.d < dp - Tuning.KEEP_BEHIND:
			live_pickups.remove_at(i)
		else:
			i += 1
	gen.tier_marks = gen.tier_marks.filter(func(m: Dictionary) -> bool: return (m.d as float) > dp - 50.0)

# ------------------------------------------------------------------ Delivery Contracts (N17)
# chai: at most n jumps before d m · mithai: at most n rolls · bangles: no stumble or hard landing ·
# marigold: n coins before d m · kite: n near-misses before d m.

func _contract_check() -> void:
	if contract.is_empty() or contract_state != "":
		return
	for e: Dictionary in events:
		if e.t == "stumble" or (e.t == "land" and e.get("hard", false)):
			_contract_broke = true
	var n: int = int(contract.get("n", 0))
	var reached := dp >= float(contract.get("d", 1000.0))
	var state := ""
	match str(contract.get("kind", "")):
		"chai":
			state = "fail" if jumps > n else ("done" if reached else "")
		"mithai":
			state = "fail" if rolls > n else ("done" if reached else "")
		"bangles":
			state = "fail" if _contract_broke else ("done" if reached else "")
		"marigold":
			state = "done" if coins >= n else ("fail" if reached else "")
		"kite":
			state = "done" if shaves >= n else ("fail" if reached else "")
	if state != "":
		contract_state = state
		events.append({t = "contract", ok = state == "done"})

## How far along the contract is, for the HUD: [text, 0..1].
func contract_progress() -> Array:
	if contract.is_empty():
		return ["", 0.0]
	var n: int = int(contract.get("n", 0))
	var d := float(contract.get("d", 1000.0))
	var u := clampf(dp / d, 0.0, 1.0)
	match str(contract.get("kind", "")):
		"chai":
			return ["Jumps %d/%d" % [jumps, n], u]
		"mithai":
			return ["Rolls %d/%d" % [rolls, n], u]
		"bangles":
			return ["Careful! %dm" % int(maxf(0.0, d - dp)), u]
		"marigold":
			return ["Coins %d/%d" % [mini(coins, n), n], clampf(float(coins) / maxf(n, 1), 0.0, 1.0)]
		"kite":
			return ["Near-misses %d/%d" % [mini(shaves, n), n], clampf(float(shaves) / maxf(n, 1), 0.0, 1.0)]
	return ["", u]

# ------------------------------------------------------------------ monsoon puddles (N16)
# During downpours in the rain districts, puddles lie on the safe coin path. Running through one while on the
# ground splashes (+score); three in a row pays a bonus. Purely a reward: puddles never hide or replace obstacles.

static func downpour(world_id: int, d: float) -> bool:
	if world_id != 0 and world_id != 2 and world_id != 5:
		return false
	var m := fmod(d, 820.0)
	return m > 430.0 and m < 700.0

func _puddles(dp_prev: float) -> void:
	var c := gen.coins
	while _pud_ci < c.size() and c[_pud_ci].z <= dp + Tuning.DRAW_AHEAD:
		var cv := c[_pud_ci]
		_pud_ci += 1
		if cv.y < 1.4 and cv.z - _pud_last > 24.0 and downpour(world, cv.z) and ground_at(cv.x, cv.z, 0.2) < 0.05:
			puddles.append(Vector2(roundi(cv.x / Tuning.LANE_W) + 1, cv.z))
			_pud_last = cv.z
	var i := 0
	while i < puddles.size():
		var pd: Vector2 = puddles[i]
		if pd.y > dp:
			break
		if pd.y > dp_prev - 0.01:
			if grounded and y < 0.3 and absf(x - Tuning.lane_x(int(pd.x))) < 1.0 and roll_left <= 0.0:
				splashes += 1
				splash_streak += 1
				score += 100.0 * score_multiplier()
				events.append({t = "splash", n = splash_streak})
				if splash_streak % 3 == 0:
					coins += 15
					events.append({t = "splash_bonus"})
			else:
				splash_streak = 0
		if pd.y < dp - 30.0:
			puddles.remove_at(i)
			continue
		i += 1

## The data the app turns into missions, Pass XP and trophies.
func report() -> Dictionary:
	return {
		distance = int(dp), score = int(score), coins = coins, gems = gems, shaves = shaves,
		deliveries = deliveries, jumps = jumps, rolls = rolls, lanes = lane_changes,
		powerups = powerups_used, tier = best_tier, revives = revives, crash = crash_kind, scooters_left = crates,
		tips = tips, best_stack = best_stack, cushions = cushions,
		time = snappedf(time, 0.1), mode = mode, finished = finished, assist = assist,
		contract = str(contract.get("kind", "")), contract_ok = contract_state == "done", splashes = splashes,
	}
