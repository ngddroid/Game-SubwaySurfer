extends SceneTree
## Determinism check for Crash-safe Run Resume and ghosts (docs/MASTER_PLAN_V2.md §3.2):
## a bot plays a run while its inputs are logged per fixed step; the log is replayed into a fresh sim and the two
## must match exactly at several cut points. Also covers sprint/zen/assist/contract modes.
##   Godot --headless --path game --script res://tests/resume_test.gd
const STEP := 1.0 / 60.0
const KEY_CODE := {L = 1, R = 2, U = 3, D = 4, T = 5}
const KEY_NAME := {1: "L", 2: "R", 3: "U", 4: "D", 5: "T"}

func _snapshot(sim: RunSim) -> Array:
	return [sim.dp, sim.x, sim.y, sim.vy, sim.score, sim.coins, sim.gems, sim.lane, sim.alive, sim.tier, sim.shaves, sim.contract_state, sim.splashes]

func _make(seed_value: int, world: int, c: Dictionary) -> RunSim:
	var assist := bool(c.get("assist", false))
	var sim := RunSim.new(seed_value, world, assist, 0.0)
	sim.upgrades = {magnet = 2, glider = 2, dash = 2, double = 2, time = 2}
	sim.mode = str(c.get("mode", "endless"))
	sim.assist = assist
	sim.contract = c.get("contract", {})
	sim.running = true
	return sim

func _initialize() -> void:
	var fails := 0
	var cases := [
		[101, 0, {}], [202, 2, {mode = "sprint"}], [303, 5, {assist = true}], [404, 3, {mode = "zen"}],
		[505, 2, {contract = {kind = "marigold", n = 120, d = 900}}], [606, 0, {contract = {kind = "chai", n = 4, d = 1200}}],
	]
	for cs in cases:
		var seed_value: int = cs[0]
		var world: int = cs[1]
		var c: Dictionary = cs[2]
		var a := _make(seed_value, world, c)
		var bot := Bot.new(a, seed_value, false)
		var log := PackedInt32Array()
		var states := {}
		var tick := 0
		var cuts := [600, 2400, 5400, 9000]
		while a.alive and not a.finished and tick < 12000:
			var ins := bot.inputs()
			for k: String in ins:
				log.append((tick << 4) | int(KEY_CODE[k]))
			a.step(STEP * a.time_scale(), ins)
			tick += 1
			if tick in cuts:
				states[tick] = _snapshot(a)
		var end_state := _snapshot(a)
		var end_tick := tick
		# replay
		for cut: int in states.keys() + [end_tick]:
			var b := _make(seed_value, world, c)
			var li := 0
			for t in cut:
				var ins := []
				while li < log.size() and (log[li] >> 4) == t:
					ins.append(KEY_NAME[log[li] & 15])
					li += 1
				b.step(STEP * b.time_scale(), ins)
			var want: Array = states.get(cut, end_state)
			var got := _snapshot(b)
			if str(want) != str(got):
				fails += 1
				print("  FAIL seed %d mode %s cut %d\n    want %s\n    got  %s" % [seed_value, c, cut, want, got])
		print("case seed=%d world=%d %s: %d ticks, %.0f m, finished=%s contract=%s splashes=%d" % [seed_value, world, c, end_tick, a.dp, a.finished, a.contract_state, a.splashes])
	print("resume_test: %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit(1 if fails else 0)
