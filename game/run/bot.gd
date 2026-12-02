class_name Bot
extends RefCounted
## Autopilot that follows the generator's golden path (docs/MASTER_GAME_PLAN.md §5.5).
## Used by tests/validate.gd (perfect and human-like) and, in debug builds, by the on-device soak test.

var sim: RunSim
var ri := 0
var acted := {}
var _last_lane := -10.0
var reaction := 0.0        # seconds of extra delay (human-like bot)
var miss_rate := 0.0       # chance to forget an action (human-like bot)
var rng := RandomNumberGenerator.new()
var _late: Array = []      # [key, time] delayed inputs

func _init(s: RunSim, seed_value := 1, human := false) -> void:
	sim = s
	rng.seed = seed_value
	if human:
		reaction = 0.22
		miss_rate = 0.05

func inputs() -> Array:
	var out: Array = []
	var now := sim.time
	var i := 0
	while i < _late.size():
		if now >= (_late[i][1] as float):
			out.append(_late[i][0])
			_late.remove_at(i)
		else:
			i += 1
	var rows := sim.gen.rows
	while ri < rows.size() and (rows[ri].d as float) + 0.3 < sim.dp:
		ri += 1
	if ri >= rows.size() or not sim.running:
		return out
	var r: Dictionary = rows[ri]
	var target := (r.g as int) >> 1
	var prev_d: float = (rows[ri - 1].d as float) if ri > 0 else -999.0
	if sim.gliding():
		return out
	if sim.dp > prev_d + 2.0 and sim.lane != target and sim.lane_t >= 1.0 and now - _last_lane > 0.03:
		_send(out, "L" if target < sim.lane else "R", r)
		_last_lane = now + reaction
	if not acted.has(ri):
		var a: int = r.a
		var at := Tuning.airtime(r.b)
		var lead := reaction * sim.v
		if a == Solver.JUMP and sim.dp >= (r.d as float) - sim.v * at * 0.5 - 0.2 - lead:
			acted[ri] = true
			_send(out, "U", r)
		elif a == Solver.ROLL and sim.dp >= (r.d as float) - sim.v * sim.roll_total * 0.45 - lead:
			acted[ri] = true
			_send(out, "D", r)
	return out

func _send(out: Array, key: String, _r: Dictionary) -> void:
	if miss_rate > 0.0 and rng.randf() < miss_rate:
		return
	if reaction > 0.0:
		_late.append([key, sim.time + reaction])
	else:
		out.append(key)
