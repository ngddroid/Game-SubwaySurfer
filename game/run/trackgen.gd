class_name TrackGen
extends RefCounted
## The seeded, infinite track generator (docs/MASTER_GAME_PLAN.md §5.4).
## Builds rows from patterns.txt, proves each new stretch survivable from every state the player could be in,
## places coins along a survivable "golden path", and spawns power-ups, gems, parcels, boost rings and doorstep drops.

const PATTERN_FILE := "res://run/patterns.txt"

class Pattern:
	var name := ""
	var tmin := 1
	var tmax := 10
	var weight := 1.0
	var tags := PackedStringArray()
	var rows: Array = []   # Array[PackedStringArray]

class Obst:
	var id := 0
	var kind := ""         # J R E K H X Z B P M ramp
	var lane := 1
	var d0 := 0.0          # near face (static obstacles)
	var d1 := 0.0          # far face
	var y0 := 0.0
	var y1 := 0.0
	var top := -1.0        # surface height; -1 = not a surface
	var ramp := false
	var moving := false
	var meet := 0.0        # oncoming pods: near face where it meets the player
	var k := 0.0           # oncoming pods: pod speed / player speed
	var length := 0.0
	var spawn_d := 0.0     # player distance at which it enters the draw window
	var smashed := false
	var shaved := false
	var variant := 0
	var phase := 0.0       # world hazards: animation phase seed
	var drift := -1        # wandering cow (Z): the lane it ambles in from; -1 = none (docs/MASTER_PLAN_V3.md G5)
	var drift_end := 0.0   # player distance by which the cow has settled (always 2 rows before it is met)

	func near(dp: float) -> float:
		return meet + k * (meet - dp) if moving else d0

	func far(dp: float) -> float:
		return near(dp) + length if moving else d1

	## Surface height at track distance d (ramps rise from 0 to the pod roof).
	func top_at(d: float, dp: float) -> float:
		if ramp:
			return Tuning.POD_H * clampf((d - d0) / maxf(d1 - d0, 0.01), 0.0, 1.0)
		return top

class Pickup:
	var kind := ""         # magnet glider dash twine time parcel gem boost pad drop (customer at the street edge)
	var d := 0.0
	var lane := 1
	var y := 1.0
	var taken := false

static var _library: Array = []

var rng := RandomNumberGenerator.new()
var stretch := 1.0
var rookie := false
var world := 0

var rows: Array = []        # {d, s, c, t, b, v, g (golden state after row), a (golden action)}
var obstacles: Array = []   # Obst, appended in spawn order
var coins := PackedVector3Array()   # (x, y, d)
var pickups: Array = []     # Pickup
var tier_marks: Array = []  # {d, t}

var _frontier := {}
var _gold := 2              # lane 1, ground
var _prev := PackedStringArray([".", ".", "."])
var _d_next := Tuning.START_ROW_D
var _tier := 1
var _recent: Array = []
var _open_pod: Array = [null, null, null]     # per lane: {first, ramp}
var _open_move: Array = [null, null, null]    # per lane: {first}
var _next_id := 1
var _next_power := 260.0
var _next_parcel := 520.0
var _next_drop := 600.0
var _next_gem := 1600.0
var _coin_run := true
var coin_storm := false          # Daily Route "Coin Storm": coin ribbons everywhere

func _init(seed_value: int, world_id := 0, is_rookie := false, start_d := 0.0) -> void:
	rng.seed = seed_value
	world = world_id
	rookie = is_rookie
	stretch = Tuning.ROOKIE_STRETCH if rookie else 1.0
	if _library.is_empty():
		_library = load_patterns()
	for l in 3:
		_frontier[l * 2] = []
	_d_next = maxf(Tuning.START_ROW_D, start_d + 60.0)
	_tier = Tuning.tier(_d_next, stretch)
	_next_power = _d_next + 190.0
	_next_parcel = _d_next + 40.0
	_next_drop = _d_next + 150.0
	_next_gem = _d_next + 1500.0

## Generates rows until the track reaches distance `d`.
func ensure(d: float) -> void:
	var guard := 0
	while _d_next < d and guard < 64:
		_append_next()
		guard += 1

func row_index_after(dp: float, from := 0) -> int:
	var i := from
	while i < rows.size() and (rows[i] as Dictionary).d <= dp:
		i += 1
	return i

# ------------------------------------------------------------------ patterns

static func load_patterns() -> Array:
	var out: Array = []
	var f := FileAccess.open(PATTERN_FILE, FileAccess.READ)
	if f == null:
		push_error("patterns.txt missing")
		return out
	var cur: Pattern = null
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		var hash := line.find("#")
		if hash >= 0:
			line = line.substr(0, hash).strip_edges()
		if line.is_empty():
			continue
		if line.begins_with("="):
			var w := line.substr(1).strip_edges().split(" ", false)
			cur = Pattern.new()
			cur.name = w[0]
			cur.tmin = int(w[1])
			cur.tmax = int(w[2])
			cur.weight = float(w[3])
			cur.tags = w.slice(4)
			out.append(cur)
		elif cur != null:
			var cells := line.split(" ", false)
			if cells.size() == 3:
				cur.rows.append(cells)
	# mirrored versions (unless symmetric)
	var mirrored: Array = []
	for p: Pattern in out:
		var m := Pattern.new()
		m.name = p.name + "~m"
		m.tmin = p.tmin
		m.tmax = p.tmax
		m.weight = p.weight
		m.tags = p.tags
		var same := true
		for r: PackedStringArray in p.rows:
			var mr := PackedStringArray([r[2], r[1], r[0]])
			if mr != r:
				same = false
			m.rows.append(mr)
		if not same:
			mirrored.append(m)
	out.append_array(mirrored)
	return out

func _shifts_for(n: int, d_start: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var d := d_start
	for i in n:
		var t := Tuning.tier(d, stretch)
		var b := Tuning.beat(t, rookie)
		out.append(Tuning.max_shift(b))
		d += Tuning.speed(d, stretch) * b
	return out

func _pick_pattern(t: int) -> Pattern:
	var total := 0.0
	var cands: Array = []
	var ws: Array = []
	for p: Pattern in _library:
		if t < p.tmin or t > p.tmax:
			continue
		if _recent.has(p.name.trim_suffix("~m")):
			continue
		var w := p.weight
		if p.tags.has("moving"):
			w *= Tuning.ONCOMING[t - 1] / 0.25
		elif p.tags.has("hazard"):
			w *= Tuning.HAZARD[t - 1] / 0.2
		elif p.tags.has("basic") and t >= 6:
			w *= 0.35
		if w <= 0.0:
			continue
		cands.append(p)
		ws.append(w)
		total += w
	if cands.is_empty():
		return null
	var r := rng.randf() * total
	for i in cands.size():
		r -= ws[i]
		if r <= 0.0:
			return cands[i]
	return cands[cands.size() - 1]

func _append_next() -> void:
	var t := Tuning.tier(_d_next, stretch)
	if t > _tier:
		_tier = t
		_cruise(t)
		return
	for attempt in 14:
		var p := _pick_pattern(t)
		if p == null:
			break
		var shifts := _shifts_for(p.rows.size(), _d_next)
		if Solver.all_survive(_frontier, _prev, p.rows, shifts):
			_recent.append(p.name.trim_suffix("~m"))
			if _recent.size() > 6:
				_recent.pop_front()
			_emit(p.rows, shifts)
			_gap_rows(t)
			return
	# Nothing fits from every state the player could be in: one free row lets everyone reposition.
	_emit([PackedStringArray([".", ".", "."])], _shifts_for(1, _d_next))

func _gap_rows(t: int) -> void:
	var n := 0
	if t <= 2:
		n = 1 + (1 if rng.randf() < 0.5 else 0)
	elif t <= 6:
		n = 1 if rng.randf() < 0.55 else 0
	else:
		n = 1 if rng.randf() < 0.2 else 0
	for i in n:
		_emit([PackedStringArray([".", ".", "."])], _shifts_for(1, _d_next))

## After every tier-up: a calm stretch with coin ribbons and a boost ring (§5.2 "Breathers").
func _cruise(t: int) -> void:
	tier_marks.append({d = _d_next, t = t})
	var spacing := Tuning.speed(_d_next, stretch) * Tuning.beat(t, rookie)
	var n := maxi(3, ceili(80.0 / spacing))
	var empty: Array = []
	for i in n:
		empty.append(PackedStringArray([".", ".", "."]))
	var first := rows.size()
	_emit(empty, _shifts_for(n, _d_next), true)
	var mid: Dictionary = rows[first + n / 2]
	var pk := Pickup.new()
	pk.kind = "boost"
	pk.d = mid.d
	pk.lane = (mid.g as int) >> 1
	pk.y = 1.2
	pickups.append(pk)

# ------------------------------------------------------------------ emitting rows

func _emit(new_rows: Array, shifts: PackedInt32Array, bonanza := false) -> void:
	var gold_path := Solver.path(_gold, _prev, new_rows, shifts, rng)
	if gold_path.is_empty():
		# The golden state itself is boxed in (cannot happen when all_survive passed); fall back to any frontier state.
		for s: int in _frontier:
			gold_path = Solver.path(s, _prev, new_rows, shifts, rng)
			if not gold_path.is_empty():
				break
	var ls := Solver.layers(_frontier, _prev, new_rows, shifts)
	var base := rows.size()
	var prev_gold := _gold
	for i in new_rows.size():
		var c: PackedStringArray = new_rows[i]
		var t := Tuning.tier(_d_next, stretch)
		var b := Tuning.beat(t, rookie)
		var v := Tuning.speed(_d_next, stretch)
		var g := gold_path[i] if not gold_path.is_empty() else 2
		var a := Solver.action(0, c[g >> 1])
		rows.append({d = _d_next, s = v * b, c = c, t = t, b = b, v = v, g = g, a = a})
		_d_next += v * b
	_frontier = ls[ls.size() - 1] if ls.size() == new_rows.size() else {_gold: []}
	if not gold_path.is_empty():
		_gold = gold_path[gold_path.size() - 1]
	_prev = new_rows[new_rows.size() - 1]
	for i in new_rows.size():
		_place_row(base + i)
	for i in new_rows.size():
		_place_coins(base + i, prev_gold if i == 0 else (rows[base + i - 1].g as int), bonanza)
		_place_pickups(base + i)

func _new_obst(kind: String, lane: int) -> Obst:
	var o := Obst.new()
	o.id = _next_id
	_next_id += 1
	o.kind = kind
	o.lane = lane
	o.variant = rng.randi() % 4
	o.phase = rng.randf()
	return o

func _push(o: Obst) -> void:
	if o.moving:
		o.spawn_d = (o.meet * (1.0 + o.k) - Tuning.DRAW_AHEAD) / (1.0 + o.k)
	else:
		o.spawn_d = o.d0 - Tuning.DRAW_AHEAD
	# keep obstacles ordered by spawn distance (pods close late, so insert in place)
	var i := obstacles.size()
	while i > 0 and (obstacles[i - 1] as Obst).spawn_d > o.spawn_d:
		i -= 1
	obstacles.insert(i, o)

func _place_row(ri: int) -> void:
	var r: Dictionary = rows[ri]
	var c: PackedStringArray = r.c
	var d: float = r.d
	var s: float = r.s
	for lane in 3:
		var cell := c[lane]
		# close pod / oncoming runs that end before this row
		if cell != "P" and _open_pod[lane] != null:
			_close_pod(lane, ri - 1)
		if cell != "M" and _open_move[lane] != null:
			_close_move(lane, ri - 1)
		match cell:
			"J", "K":
				var o := _new_obst(cell, lane)
				o.d0 = d - 0.28
				o.d1 = d + 0.28
				o.y1 = 0.8
				_push(o)
			"R", "H":
				var o := _new_obst(cell, lane)
				o.d0 = d - 0.28
				o.d1 = d + 0.28
				o.y0 = 1.0
				o.y1 = 2.6
				_push(o)
			"E":
				var o := _new_obst(cell, lane)
				o.d0 = d - 0.28
				o.d1 = d + 0.28
				o.y0 = 0.9
				o.y1 = 1.35
				_push(o)
			"X", "Z":
				var o := _new_obst(cell, lane)
				o.d0 = d - 1.4
				o.d1 = d + 1.4
				o.y1 = Tuning.STACK_H
				o.top = Tuning.STACK_H
				if cell == "Z":
					# a cow ambles in from a free neighbouring lane and settles two rows before it is met
					var from: Array = []
					for nl: int in [lane - 1, lane + 1]:
						if nl >= 0 and nl <= 2 and c[nl] == ".":
							from.append(nl)
					if not from.is_empty() and rng.randf() < 0.7:
						o.drift = from[rng.randi() % from.size()]
						o.drift_end = d - 2.0 * s
				_push(o)
			"B":
				var pk := Pickup.new()
				pk.kind = "pad"
				pk.d = d
				pk.lane = lane
				pk.y = 0.05
				pickups.append(pk)
			"/":
				_open_pod[lane] = {first = ri + 1, ramp = ri}
			"P":
				if _open_pod[lane] == null:
					_open_pod[lane] = {first = ri, ramp = -1}
			"M":
				if _open_move[lane] == null:
					_open_move[lane] = {first = ri}

func _close_pod(lane: int, last: int) -> void:
	var op: Dictionary = _open_pod[lane]
	_open_pod[lane] = null
	var first: int = op.first
	if last < first:
		return
	var rf: Dictionary = rows[first]
	var rl: Dictionary = rows[last]
	var start: float = rf.d - rf.s * 0.5 + 1.2
	if op.ramp >= 0:
		var rr: Dictionary = rows[op.ramp]
		var ramp := _new_obst("ramp", lane)
		ramp.ramp = true
		ramp.d0 = rr.d - rr.s * 0.5 + 1.0
		ramp.d1 = rr.d + rr.s * 0.5
		ramp.top = Tuning.POD_H
		ramp.y1 = 0.0
		_push(ramp)
		start = ramp.d1
	var o := _new_obst("P", lane)
	o.d0 = start
	o.d1 = rl.d + rl.s * 0.5 - 1.2
	o.y1 = Tuning.POD_H
	o.top = Tuning.POD_H
	o.length = o.d1 - o.d0
	_push(o)

func _close_move(lane: int, last: int) -> void:
	var op: Dictionary = _open_move[lane]
	_open_move[lane] = null
	var rf: Dictionary = rows[op.first]
	var rl: Dictionary = rows[last]
	var o := _new_obst("M", lane)
	o.moving = true
	o.meet = rf.d - rf.s * 0.5 + 1.2
	o.length = (rl.d + rl.s * 0.5 - 1.2) - o.meet
	o.k = Tuning.oncoming_speed(rf.t) / maxf(rf.v, 1.0)
	o.y1 = Tuning.POD_H
	o.top = Tuning.POD_H
	o.d0 = o.meet
	o.d1 = o.meet + o.length
	_push(o)

# ------------------------------------------------------------------ coins and pickups

## Height of the tarp-sling bounce (G4) at distance d for a sling in row r (0 before the sling, POD_H after landing).
static func bounce_y(r: Dictionary, d: float) -> float:
	var rd: float = r.d
	var rs: float = r.s
	var pad0 := rd - rs * 0.5 + 1.0
	if d <= pad0:
		return 0.0
	var at := Tuning.airtime(r.b)
	var g := 8.0 * Tuning.JUMP_H / (at * at)
	var v := maxf(float(r.v), 1.0)
	var t_land := (rd + rs * 0.5 - pad0 + Tuning.BOUNCE_LAND) / v     # same arc as RunSim._vertical
	var vy := (Tuning.POD_H + 0.5 * g * t_land * t_land) / t_land
	var t := (d - pad0) / v
	if t >= t_land:
		return Tuning.POD_H
	return maxf(vy * t - 0.5 * g * t * t, 0.0)

func _gold_y(ri: int, d: float) -> float:
	# height of the golden path at distance d inside row interval ending at row ri
	var r: Dictionary = rows[ri]
	var g: int = r.g
	var lane := g >> 1
	var level := g & 1
	var y := 1.0
	if level == 1:
		if (r.c as PackedStringArray)[lane] == "/":
			y = bounce_y(r, d) + 0.95
		else:
			y = Tuning.POD_H + 0.95
	match r.a:
		Solver.JUMP:
			var jl: float = r.v * Tuning.airtime(r.b)
			var u2: float = (d - (r.d as float - jl * 0.5)) / jl
			if u2 > 0.0 and u2 < 1.0:
				y = 1.0 + Tuning.JUMP_H * 4.0 * u2 * (1.0 - u2)
		Solver.ROLL:
			if absf(d - r.d) < 2.2:
				y = 0.45
	return y

func _place_coins(ri: int, prev_g: int, bonanza: bool) -> void:
	var r: Dictionary = rows[ri]
	if coin_storm:
		bonanza = rng.randf() < 0.5
		_coin_run = true
	if not bonanza:
		if rng.randf() < (0.35 if _coin_run else 0.55):
			_coin_run = not _coin_run
		if not _coin_run:
			return
	var d_start: float = r.d - r.s + 1.6 if ri > 0 else r.d - 8.0
	var d_end: float = r.d + 1.4
	var la := prev_g >> 1
	var lb := (r.g as int) >> 1
	var level_a := prev_g & 1
	var d := d_start
	var prev_r: Dictionary = rows[ri - 1] if ri > 0 else r
	while d < d_end:
		var x := Tuning.lane_x(lb)
		var u := (d - d_start) / 4.0
		if u < 1.0 and la != lb:
			x = lerpf(Tuning.lane_x(la), Tuning.lane_x(lb), smoothstep(0.0, 1.0, u))
		var y := _gold_y(ri, d)
		# still on the roof of the previous row's pod
		if level_a == 1 and ri > 0 and d < prev_r.d + prev_r.s * 0.5 - 1.2 and la == lb:
			y = maxf(y, Tuning.POD_H + 0.95)
		# still in the air from the previous row's tarp sling
		if level_a == 1 and ri > 0 and la == lb and (prev_r.c as PackedStringArray)[la] == "/":
			y = maxf(y, bounce_y(prev_r, d) + 0.95)
		coins.append(Vector3(x, y, d))
		if bonanza:
			for l in 3:
				if l != lb and absf(d - r.d) > 1.0:
					coins.append(Vector3(Tuning.lane_x(l), 1.0, d))
		d += 2.6

func _place_pickups(ri: int) -> void:
	var r: Dictionary = rows[ri]
	var g: int = r.g
	var lane := g >> 1
	var c: PackedStringArray = r.c
	var d: float = r.d
	# Doorstep Drop (G2): a customer at the street edge, on a lane the golden path is in (always reachable)
	if d >= _next_drop and lane != 1:
		_add_pickup("drop", d, lane, 0.0)
		_next_drop = d + (95.0 if rookie else 110.0) + rng.randf() * 60.0
	if c[lane] != "." or (g & 1) == 1:
		return
	if d >= _next_power:
		var kinds := ["magnet", "twine", "glider", "dash"]
		var ws := [30.0, 25.0, 15.0, 15.0]
		if r.t >= 4:
			kinds.append("time")
			ws.append(15.0)
		var tot := 0.0
		for w: float in ws:
			tot += w
		var pick := rng.randf() * tot
		var kind: String = kinds[0]
		for i in kinds.size():
			pick -= ws[i]
			if pick <= 0.0:
				kind = kinds[i]
				break
		_add_pickup(kind, d, lane, 1.1)
		_next_power = d + 300.0 + rng.randf() * 200.0 + 40.0 * r.t
	elif d >= _next_parcel:
		_add_pickup("parcel", d, lane, 1.1)
		_next_parcel = d + 75.0 + rng.randf() * 55.0
	elif d >= _next_gem:
		_add_pickup("gem", d, lane, 1.2)
		_next_gem = d + 1800.0 + rng.randf() * 600.0

func _add_pickup(kind: String, d: float, lane: int, y: float) -> void:
	var pk := Pickup.new()
	pk.kind = kind
	pk.d = d
	pk.lane = lane
	pk.y = y
	pickups.append(pk)
	if kind == "drop":
		return
	# no coin should overlap a pickup
	for i in range(coins.size() - 1, maxi(-1, coins.size() - 12), -1):
		var cv := coins[i]
		if absf(cv.z - d) < 1.4 and absf(cv.x - Tuning.lane_x(lane)) < 0.5:
			coins.remove_at(i)
