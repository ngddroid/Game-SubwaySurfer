extends SceneTree
## Difficulty validator (docs/MASTER_GAME_PLAN.md §5.5). Run:
##   tools/godot/test.sh            (or: Godot --headless --path game --script res://tests/validate.gd -- [seeds] [metres])
## 1. every pattern is solvable at every Rush tier it allows, from every lane, mirrored or not;
## 2. dead ends are visible early enough (decision horizon);
## 3. a perfect bot runs `seeds` × `metres` per world with zero crashes;
## 4. a human-like bot's distances (for tuning);
## 5. the same seed always builds the same track.

var failures := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds := int(args[0]) if args.size() > 0 else 60
	var metres := float(args[1]) if args.size() > 1 else 7000.0
	var t0 := Time.get_ticks_msec()
	_patterns()
	_determinism()
	_perfect_bot(seeds, metres)
	_assist_bot(maxi(4, seeds / 3), metres)
	_human_bot(maxi(20, seeds / 2))
	print("validate: %s in %.1f s" % ["PASS" if failures == 0 else "FAIL (%d)" % failures, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if failures > 0 else 0)

func _fail(msg: String) -> void:
	failures += 1
	print("  FAIL ", msg)

func _patterns() -> void:
	var lib := TrackGen.load_patterns()
	print("patterns: %d (with mirrors)" % lib.size())
	var empty := PackedStringArray([".", ".", "."])
	var entry := {0: [], 2: [], 4: []}
	for p: TrackGen.Pattern in lib:
		for r_i in p.rows.size():
			var r: PackedStringArray = p.rows[r_i]
			for l in 3:
				if r[l] == "/" and (r_i + 1 >= p.rows.size() or (p.rows[r_i + 1] as PackedStringArray)[l] != "P"):
					_fail("%s: ramp in lane %d is not followed by a pod" % [p.name, l])
		for t in range(p.tmin, p.tmax + 1):
			for rookie in [false, true]:
				var b := Tuning.beat(t, rookie)
				var shifts := PackedInt32Array()
				for i in p.rows.size():
					shifts.append(Tuning.max_shift(b))
				# Solvable from at least one lane immediately, and from every lane after one free row.
				var rows_plus: Array = [empty]
				rows_plus.append_array(p.rows)
				var shifts_plus := PackedInt32Array([Tuning.max_shift(b)])
				shifts_plus.append_array(shifts)
				if not Solver.all_survive(entry, empty, rows_plus, shifts_plus):
					_fail("%s: not solvable from every lane at Rush %d%s" % [p.name, t, " (rookie)" if rookie else ""])
				_horizon(p, t, b, shifts, rookie)

## A wrong choice must be visible before you commit to it: the obstacle that kills a branch is at most
## min(3 s, draw distance) ahead of the row where the player chose that branch.
func _horizon(p: TrackGen.Pattern, t: int, b: float, shifts: PackedInt32Array, rookie: bool) -> void:
	var empty := PackedStringArray([".", ".", "."])
	var ls := Solver.layers({0: [], 2: [], 4: []}, empty, p.rows, shifts)
	if ls.size() < p.rows.size():
		return
	var n := p.rows.size()
	# alive[i] = states after row i that can reach the end
	var alive: Array = []
	alive.resize(n)
	alive[n - 1] = (ls[n - 1] as Dictionary).duplicate()
	for i in range(n - 2, -1, -1):
		var keep := {}
		var nxt: Dictionary = alive[i + 1]
		for s: int in nxt:
			for par: int in (ls[i + 1] as Dictionary)[s]:
				keep[par] = true
		alive[i] = keep
	var v := Tuning.speed(Tuning.TIER_AT[t - 1])
	var horizon := minf(3.0, Tuning.DRAW_AHEAD * 0.8 / v) * (Tuning.ROOKIE_BEAT if rookie else 1.0)
	for i in n:
		for s: int in (ls[i] as Dictionary):
			if (alive[i] as Dictionary).has(s):
				continue
			# dead branch: how many rows until every continuation has crashed?
			var cur := {s: []}
			var k := i
			while k + 1 < n:
				cur = Solver.advance(cur, p.rows[k], p.rows[k + 1], shifts[k + 1])
				if cur.is_empty():
					break
				k += 1
			var rows_ahead := (k + 1 - i) + 1
			if rows_ahead * b > horizon + 0.01:
				_fail("%s at Rush %d: dead end %d rows (%.1f s) after the choice at row %d" % [p.name, t, rows_ahead, rows_ahead * b, i])
				return

func _determinism() -> void:
	var a := RunSim.new(4242)
	var b := RunSim.new(4242)
	a.gen.ensure(3000.0)
	b.gen.ensure(3000.0)
	var ha := ""
	var hb := ""
	for r: Dictionary in a.gen.rows:
		ha += str(r.c) + str(r.g)
	for r: Dictionary in b.gen.rows:
		hb += str(r.c) + str(r.g)
	if ha.md5_text() != hb.md5_text():
		_fail("same seed built different tracks")
	else:
		print("determinism: ok (%d rows)" % a.gen.rows.size())

func _run(seed_value: int, metres: float, human: bool, world := 0, rookie := false, assist := false) -> RunSim:
	var sim := RunSim.new(seed_value, world, rookie or assist)
	if sim.gen == null:
		_fail("RunSim failed to build")
		return sim
	sim.assist = assist
	sim.running = true
	sim.upgrades = {magnet = 2, glider = 2, dash = 2, double = 2, time = 2}
	var bot := Bot.new(sim, seed_value, human)
	var dt := 1.0 / 60.0
	var guard := 0
	while sim.alive and sim.dp < metres and guard < 200000:
		sim.step(dt * sim.time_scale(), bot.inputs())
		guard += 1
	return sim

func _context(sim: RunSim) -> String:
	var rows := sim.gen.rows
	var i := sim.gen.row_index_after(sim.dp - 30.0)
	var s := ""
	for k in range(i, mini(i + 4, rows.size())):
		var r: Dictionary = rows[k]
		s += "\n      row %.1f %s gold=%d a=%d t=%d" % [r.d, " ".join(r.c), r.g, r.a, r.t]
	return "dp=%.1f lane=%d x=%.2f y=%.2f tier=%d crash=%s%s" % [sim.dp, sim.lane, sim.x, sim.y, sim.tier, sim.crash_kind, s]

func _perfect_bot(seeds: int, metres: float) -> void:
	var crashes := 0
	var total := 0.0
	for w in 6:
		for s in seeds:
			var seed_value := 1000 * (w + 1) + s
			var sim := _run(seed_value, metres, false, w, s % 7 == 0)
			total += sim.dp
			if not sim.alive:
				crashes += 1
				if crashes <= 6:
					_fail("perfect bot crashed: world %d seed %d %s" % [w, seed_value, _context(sim)])
	print("perfect bot: %d runs, %.0f km, %d crashes" % [6 * seeds, total / 1000.0, crashes])
	if crashes > 6:
		_fail("perfect bot crashed %d times in all" % crashes)

## Gentle Monsoon assist (docs/MASTER_PLAN_V2.md N22): rookie spacing at 85% speed must stay solvable everywhere.
func _assist_bot(seeds: int, metres: float) -> void:
	var crashes := 0
	var total := 0.0
	for w in 6:
		for s in seeds:
			var seed_value := 7000 + 100 * w + s
			var sim := _run(seed_value, metres, false, w, false, true)
			total += sim.dp
			if not sim.alive:
				crashes += 1
				if crashes <= 4:
					_fail("assist bot crashed: world %d seed %d %s" % [w, seed_value, _context(sim)])
	print("assist bot: %d runs, %.0f km, %d crashes" % [6 * seeds, total / 1000.0, crashes])

func _human_bot(seeds: int) -> void:
	var dists: Array = []
	var crash_kinds := {}
	for s in seeds:
		var sim := _run(9000 + s, 12000.0, true)
		dists.append(sim.dp)
		crash_kinds[sim.crash_kind] = int(crash_kinds.get(sim.crash_kind, 0)) + 1
	dists.sort()
	print("human-like bot: median %.0f m, p25 %.0f m, p75 %.0f m, crashes %s" % [
		dists[dists.size() / 2], dists[dists.size() / 4], dists[dists.size() * 3 / 4], crash_kinds])
