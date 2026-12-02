class_name Run
extends Node3D
## One world on screen: the home diorama, the intro swoop, the run, pause, crash/revive and the report.
## The app (Kotlin) drives it with Bridge commands; on a desktop it runs by itself for testing.

signal finished(report: Dictionary)

var sim: RunSim
var view: RunView
var hud: RunHud
var bot: Bot = null
var mode := "home"               # home, intro, run, paused, countdown, dead, over
var world := 0
var character := 0
var outfit := 0
var quality := 2
var cfg := {}
var _t := 0.0
var _dead_sent := false
var _countdown := 0.0
var _hints := {}
var _perf_t := 0.0
var _frames := 0
var _worst := 0.0
var _coin_streak := 0
var _touch_start := Vector2.ZERO
var _touch_fired := false
var _last_tap := -1.0
var _acc := 0.0
var twist := ""                  # Daily Route twist
const STEP := 1.0 / 60.0

# Crash-safe Run Resume (docs/MASTER_PLAN_V2.md N14): the run is its config + a log of the inputs each fixed step
# received. Written to user:// every ~2 s and on pause; replaying it rebuilds the exact same run.
const SNAP_PATH := "user://runsnap.json"
const KEY_CODE := {L = 1, R = 2, U = 3, D = 4, T = 5}
const KEY_NAME := {1: "L", 2: "R", 3: "U", 4: "D", 5: "T"}
const REVIVE_CODE := 9
var _log := PackedInt32Array()
var _tick := 0
var _snap_t := 0.0

# Ghost runs (docs/MASTER_PLAN_V2.md N20): a second, render-only sim replaying a saved run on the same seed.
var ghost_sim: RunSim = null
var _ghost_log: Array = []
var _ghost_li := 0
var _ghost_tick := 0
var ghost_name := ""

## Steps the simulation in fixed 1/60 s slices (max 4 per frame), feeding this frame's inputs to the first one.
func _step_sim(dt: float, inputs: Array) -> void:
	if twist == "Mirror Lanes":
		inputs = inputs.map(func(k: String) -> String: return "R" if k == "L" else ("L" if k == "R" else k))
	_acc += dt
	var first := true
	var n := 0
	while _acc >= STEP and n < 4:
		_acc -= STEP
		var ins: Array = inputs if first else []
		if bot != null:
			ins = bot.inputs()
		else:
			for k: String in ins:
				if KEY_CODE.has(k):
					_log.append((_tick << 4) | int(KEY_CODE[k]))
		sim.step(STEP * sim.time_scale(), ins)
		_tick += 1
		if ghost_sim != null:
			_step_ghost()
		_handle_events()
		first = false
		n += 1
		if not sim.alive:
			_acc = 0.0
			break
	if first and not inputs.is_empty():
		# no step this frame: keep the inputs for the next one
		for k: String in inputs:
			Bridge.push_input(k)

func _ready() -> void:
	view = RunView.new()
	view.name = "View"
	add_child(view)
	hud = RunHud.new()
	add_child(hud)
	hud.pause_pressed.connect(_on_pause_button)

func show_home(world_id: int, char_id: int, outfit_id: int, q: int) -> void:
	var rebuild := view.kit == null or world_id != world or q != quality
	world = world_id
	quality = q
	if rebuild:
		view.setup(world, quality)
		view.snap_home_camera()
		view.set_character(char_id, outfit_id)
		hud.set_accent(Worlds.def(world).accent)
	elif char_id != character or outfit_id != outfit:
		view.set_character(char_id, outfit_id)
	character = char_id
	outfit = outfit_id
	_new_sim(1, false, 0.0)
	mode = "home"
	view.cam_mode = "home"
	hud.show_run_ui(false)
	Audio.play_menu()
	Audio.play_district_ambience(world)
	RenderingServer.global_shader_parameter_set("curve_side", 0.0)

func _new_sim(seed_value: int, rookie: bool, start_d: float) -> void:
	sim = RunSim.new(seed_value, world, rookie, start_d)
	view.reset_track()

func start_run(c: Dictionary) -> void:
	cfg = c
	var seed_value: int = int(c.get("seed", 0))
	if seed_value == 0:
		seed_value = randi() % 1000000 + 1
	cfg.seed = seed_value
	var start_d := float(c.get("launch", 0))
	var assist := bool(c.get("assist", false))
	# Gentle Monsoon builds the track with the rookie spacing (validated) and runs at 85% speed
	_new_sim(seed_value, bool(c.get("rookie", false)) or assist, start_d)
	sim.mode = str(c.get("mode", "endless"))
	sim.assist = assist
	var ct: Dictionary = c.get("contract", {})
	if not ct.is_empty():
		ct = ct.duplicate()
		ct.d = float(ct.get("d", 1000)) + start_d
		sim.contract = ct
	_log = PackedInt32Array()
	_tick = 0
	_snap_t = 0.0
	_setup_ghost(c.get("ghost", {}), start_d)
	sim.upgrades = c.get("upgrades", {})
	sim.mult = int(c.get("mult", 1))
	sim.spark = int(c.get("spark", 0))
	sim.shield = int(c.get("shield", 0)) + (1 if assist else 0)
	sim.crates = int(c.get("scooters", 0))      # Restock Crates keep the old save key
	_hints = {}
	bot = Bot.new(sim, seed_value, false) if c.get("autopilot", false) else null
	view.fx.set_trail(int(c.get("trail", 0)))
	view.shake_enabled = bool(c.get("shake", true))
	twist = str(c.get("twist", ""))
	sim.gravity_scale = 0.8 if twist == "Moon Gravity" else 1.0
	sim.gen.coin_storm = twist == "Coin Storm"
	view.set_fog_scale(0.45 if twist == "Night Fog" else 1.0)
	if not bool(c.get("hints", true)):
		for h in ["jump", "roll", "lane", "either", "ramp", "drop"]:
			_hints[h] = true
	print("start_run seed=%d autopilot=%s cfg=%s" % [seed_value, bot != null, c])
	for h: String in c.get("hints_seen", []):
		_hints[h] = true
	mode = "intro"
	_t = 0.0
	_dead_sent = false
	Audio.play_district(world)
	Audio.set_intensity(Tuning.tier(start_d))
	Audio.sfx("parcel")
	view.cam_mode = "intro"
	hud.show_run_ui(true)
	hud.update(sim, 0.0)
	Bridge.send("run_started", {seed = seed_value, world = world})

func _process(dt: float) -> void:
	dt = minf(dt, 1.0 / 20.0)
	var inputs := Bridge.take_inputs()
	if inputs.has("P"):
		inputs.erase("P")
		if mode == "run":
			_on_pause_button()
	if sim == null:
		return
	match mode:
		"home":
			sim.step(dt, [])
			view.update(sim, dt, {home = true})
		"intro":
			_t += dt
			if _t > 0.55 and not sim.running:
				sim.running = true
				view.cam_mode = "chase"
				if cfg.get("launch", 0) > 0:
					sim.boost_t = 1.5
			if sim.running:
				_step_sim(dt, inputs)
			view.update(sim, dt, {intro = _t})
			if _t > 3.0:
				mode = "run"
		"run":
			_step_sim(dt, inputs)
			_tutorial()
			view.update(sim, dt * sim.time_scale(), {})
			if ghost_sim != null:
				view.update_ghost(ghost_sim, sim, dt)
				hud.ghost_status(ghost_name, ghost_sim.dp - sim.dp, ghost_sim.alive)
			RenderingServer.global_shader_parameter_set("curve_side", float(Worlds.def(world).curve_side) * sin(sim.dp / 260.0))
			_snap_t += dt
			if _snap_t > 2.0:
				_snap_t = 0.0
				_write_snapshot()
			if sim.finished:
				mode = "finish"
				_t = 0.0
				sim.running = false
				view.player.cheer()
				Bridge.haptic("success")
				Audio.sfx("reward")
			elif not sim.alive:
				mode = "dead"
				_t = 0.0
				view.cam_mode = "dead"
				view.shake(1.0)
				_clear_snapshot()
		"finish":
			_t += dt
			view.update(sim, dt, {})
			if _t > 1.8:
				end_run()
		"countdown":
			_countdown -= dt
			view.update(sim, 0.0, {})
			if _countdown <= 0.0:
				mode = "run"
				hud.show_banner("GO!", "", Color("34d399"), 0.6)
				Audio.sfx("go")
			elif int(ceil(_countdown)) != int(ceil(_countdown + dt)):
				hud.show_banner(str(int(ceil(_countdown))), "", Color.WHITE, 0.6)
				Audio.sfx("countdown")
		"paused", "over":
			view.update(sim, 0.0, {})
		"dead":
			_t += dt
			view.update(sim, dt, {})
			if _t > 1.1 and not _dead_sent:
				_dead_sent = true
				Bridge.send("crashed", {revives = sim.revives, score = int(sim.score), distance = int(sim.dp)})
				if not Bridge.is_native():
					get_tree().create_timer(1.5).timeout.connect(end_run)
	hud.update(sim, dt)
	_perf(dt)

func _handle_events() -> void:
	for e: Dictionary in sim.events:
		hud.on_event(e)
		match e.t:
			"lane":
				Bridge.haptic("tick")
			"jump":
				Bridge.haptic("light")
			"land":
				if e.get("hard", false):
					Bridge.haptic("medium")
					view.shake(0.25)
			"coin":
				_coin_streak += int(e.n)
				if _coin_streak >= 30:
					_coin_streak = 0
					Bridge.haptic("tick")
			"crash":
				Bridge.haptic("heavy")
			"stumble", "shield_pop", "cushion":
				Bridge.haptic("medium")
				view.shake(0.5)
				view.spill(int(e.get("lost", 0)), e.t == "cushion")
				if e.t == "cushion":
					view.player.react("bump")
			"restock":
				Bridge.haptic("medium")
				view.player.react("power")
			"bounce":
				Bridge.haptic("light")
				view.bounce_sling()
			"drop_miss":
				view.customer_react(e, false)
			"power", "gem", "parcel":
				Bridge.haptic("medium")
				if e.t == "power":
					view.player.react("power")
			"deliver", "comet":
				Bridge.haptic("success")
				view.player.react("deliver" if e.t == "deliver" else "streak")
				if e.t == "deliver":
					view.toss(e)
			"tier":
				Bridge.haptic("rise")
				Bridge.send("tier", {tier = e.tier})
			"shave":
				Bridge.haptic("tick")
			"smash":
				view.shake(0.3)
			"splash":
				view.fx.burst(view.player.global_position + Vector3(0, 0.25, -0.3), Color("cfe8ff"), 18)
				Bridge.haptic("tick")
				view.player.react("splash")
			"revive":
				view.player.react("revive")
			"bump":
				view.fx.burst(view.player.global_position + Vector3(0, 0.9, -0.6), Color("ffb3d1"), 16)
				view.player.react("bump")
			"contract":
				Bridge.haptic("success" if e.ok else "medium")
				if e.ok:
					view.player.react("contract")
		Audio.on_run_event(e, sim)

## One-time hints on the first runs: shown ~2 s before the first obstacle of each kind.
func _tutorial() -> void:
	if not cfg.get("rookie", false):
		return
	if not _hints.has("drop"):
		for pk: TrackGen.Pickup in sim.live_pickups:
			var dd := pk.d - sim.dp
			if pk.kind == "drop" and not pk.taken and dd > 0.0 and dd < sim.v * 2.2:
				_hints["drop"] = true
				hud.show_hint("Customer %s! Pass in their lane to toss a parcel" % ("on the left" if pk.lane == 0 else "on the right"), 2.0)
				Bridge.send("hint", {key = "drop"})
				return
	for o: TrackGen.Obst in sim.active:
		var dist := o.near(sim.dp) - sim.dp
		if dist < 0.0 or dist > sim.v * 1.6:
			continue
		var key := ""
		match o.kind:
			"J", "K":
				key = "jump"
			"R", "H":
				key = "roll"
			"X", "Z", "P", "M":
				if o.lane == sim.lane:
					key = "lane"
			"E":
				key = "either"
			"ramp":
				key = "ramp"
		if key.is_empty() or _hints.has(key):
			continue
		if o.lane != sim.lane and key != "lane":
			continue
		_hints[key] = true
		var txt := {jump = "Swipe UP to jump!", roll = "Swipe DOWN to roll!", lane = "Swipe LEFT or RIGHT!", either = "Jump or roll!", ramp = "Tarp slings bounce you onto the scaffolds!"}
		hud.show_hint(txt[key], 1.8)
		Bridge.send("hint", {key = key})
		break

func _on_pause_button() -> void:
	if mode != "run":
		return
	mode = "paused"
	Audio.set_paused(true)
	_write_snapshot()
	Bridge.send("paused", {})
	if not Bridge.is_native():
		get_tree().create_timer(1.0).timeout.connect(resume)

func resume() -> void:
	if mode != "paused":
		return
	Audio.set_paused(false)
	mode = "countdown"
	_countdown = 3.0
	hud.show_banner("3", "", Color.WHITE, 0.6)
	Audio.sfx("countdown")

func revive() -> void:
	if mode != "dead":
		return
	sim.revive()
	_log.append((_tick << 4) | REVIVE_CODE)
	_write_snapshot()
	mode = "countdown"
	_countdown = 2.0
	view.cam_mode = "chase"
	hud.show_banner("2", "", Color.WHITE, 0.6)

func end_run() -> void:
	if mode == "over":
		return
	mode = "over"
	_clear_snapshot()
	hud.show_run_ui(false)
	Audio.play_menu()
	var r := sim.report()
	r.world = world
	r.character = character
	# the run as seed + inputs, so the app can keep it as a ghost or share it as a route code
	if bot == null:
		var gcfg := cfg.duplicate()
		gcfg.erase("ghost")
		gcfg.erase("hints_seen")
		r.ghost = {v = 3, cfg = gcfg, log = Array(_log), score = int(sim.score), d = int(sim.dp)}   # v = track version
	Bridge.send("run_over", r)
	finished.emit(r)
	if not Bridge.is_native():
		get_tree().create_timer(1.0).timeout.connect(func() -> void: show_home(world, character, outfit, quality))

func quit_run() -> void:
	if mode == "paused" or mode == "countdown":
		Audio.set_paused(false)
		end_run()

# ------------------------------------------------------------------ Crash-safe Run Resume (N14)

func _write_snapshot() -> void:
	if bot != null or sim == null or not sim.alive or sim.finished:
		return
	var f := FileAccess.open(SNAP_PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({v = 2, cfg = cfg, tick = _tick, log = Array(_log), world = world,
		d = int(sim.dp), score = int(sim.score), route = bool(cfg.get("route", false))}))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(SNAP_PATH + ".tmp"), ProjectSettings.globalize_path(SNAP_PATH))

func _clear_snapshot() -> void:
	if FileAccess.file_exists(SNAP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SNAP_PATH))

static func read_snapshot() -> Dictionary:
	if not FileAccess.file_exists(SNAP_PATH):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SNAP_PATH))
	if not (data is Dictionary) or int((data as Dictionary).get("v", 0)) != 2 or int((data as Dictionary).get("tick", 0)) < 120:
		return {}
	return data

# ------------------------------------------------------------------ Ghost runs (N20)

func _setup_ghost(g: Dictionary, _start_d: float) -> void:
	ghost_sim = null
	view.set_ghost(false, 0, 0)
	if g.is_empty() or not g.has("cfg"):
		return
	var gc: Dictionary = g.cfg
	var assist := bool(gc.get("assist", false))
	ghost_sim = RunSim.new(int(gc.get("seed", 1)), world, bool(gc.get("rookie", false)) or assist, float(gc.get("launch", 0)))
	ghost_sim.upgrades = gc.get("upgrades", {})
	ghost_sim.mult = int(gc.get("mult", 1))
	ghost_sim.spark = int(gc.get("spark", 0))
	ghost_sim.shield = int(gc.get("shield", 0)) + (1 if assist else 0)
	ghost_sim.crates = int(gc.get("scooters", 0))
	ghost_sim.mode = str(gc.get("mode", "endless"))
	ghost_sim.assist = assist
	var tw := str(gc.get("twist", ""))
	ghost_sim.gravity_scale = 0.8 if tw == "Moon Gravity" else 1.0
	ghost_sim.gen.coin_storm = tw == "Coin Storm"
	ghost_sim.running = true
	if gc.get("launch", 0) > 0:
		ghost_sim.boost_t = 1.5
	_ghost_log = g.get("log", [])
	_ghost_li = 0
	_ghost_tick = 0
	ghost_name = str(g.get("name", "Your best"))
	view.set_ghost(true, int(gc.get("char", character)), int(gc.get("outfit", 0)))

func _step_ghost() -> void:
	if not ghost_sim.alive and not _ghost_pending_revive():
		return
	var ins := []
	while _ghost_li < _ghost_log.size() and (int(_ghost_log[_ghost_li]) >> 4) == _ghost_tick:
		var code := int(_ghost_log[_ghost_li]) & 15
		if code == REVIVE_CODE:
			ghost_sim.revive()
		elif KEY_NAME.has(code):
			ins.append(KEY_NAME[code])
		_ghost_li += 1
	ghost_sim.step(STEP * ghost_sim.time_scale(), ins)
	_ghost_tick += 1

func _ghost_pending_revive() -> bool:
	return _ghost_li < _ghost_log.size() and (int(_ghost_log[_ghost_li]) & 15) == REVIVE_CODE

# ------------------------------------------------------------------ Postcard Mode (docs/MASTER_PLAN_V2.md N27)

## Paused only: hides the HUD and lets the camera orbit the frozen courier.
func postcard(on: bool) -> void:
	if mode != "paused":
		return
	hud.show_run_ui(not on)
	view.cam_mode = "postcard" if on else "chase"
	view.postcard_yaw = 0.0

func postcard_orbit(dx: float, dy: float) -> void:
	view.postcard_yaw += dx
	view.postcard_pitch = clampf(view.postcard_pitch + dy, -0.6, 1.2)

## Saves the current frame (no HUD, no app UI) and reports the file to the app.
func postcard_snap() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "user://postcard.png"
	img.save_png(path)
	Bridge.send("postcard_saved", {path = ProjectSettings.globalize_path(path), world = world})

func discard_snapshot() -> void:
	_clear_snapshot()

## Rebuilds an interrupted run by replaying its inputs headless, then waits on the Pause screen.
func resume_snapshot() -> bool:
	var snap := read_snapshot()
	if snap.is_empty():
		return false
	var c: Dictionary = snap.cfg
	if int(c.get("world", world)) != world:
		show_home(int(c.get("world", 0)), character, outfit, quality)
	start_run(c)
	sim.running = true
	if c.get("launch", 0) > 0:
		sim.boost_t = 1.5
	var log: Array = snap.log
	var li := 0
	var ticks: int = int(snap.tick)
	var t0 := Time.get_ticks_msec()
	for t in ticks:
		var ins := []
		while li < log.size() and (int(log[li]) >> 4) == t:
			var code := int(log[li]) & 15
			if code == REVIVE_CODE:
				sim.revive()
			elif KEY_NAME.has(code):
				ins.append(KEY_NAME[code])
			li += 1
		sim.step(STEP * sim.time_scale(), ins)
		if not sim.alive:
			break
	while li < log.size():
		if (int(log[li]) & 15) == REVIVE_CODE and (int(log[li]) >> 4) == ticks:
			sim.revive()
		li += 1
	_log = PackedInt32Array(log)
	_tick = ticks
	print("resume: replayed %d steps to %.0f m in %d ms" % [ticks, sim.dp, Time.get_ticks_msec() - t0])
	if not sim.alive:
		_clear_snapshot()
		return false
	view.reset_track()
	view.cam_mode = "chase"
	for i in 3:
		view.update(sim, 0.4, {})
	hud.update(sim, 1.0)
	Audio.set_intensity(sim.tier)
	mode = "paused"
	Audio.set_paused(true)
	Bridge.send("paused", {resumed = true})
	return true

func _perf(dt: float) -> void:
	_perf_t += dt
	_frames += 1
	_worst = maxf(_worst, dt)
	if _perf_t >= 2.0:
		var fps := _frames / _perf_t
		if mode == "run" and get_parent().has_method("adapt_resolution"):
			get_parent().adapt_resolution(fps)
		if Bridge.debug_tools:
			hud.debug_lbl.text = "%d fps  worst %.0f ms  draws %d" % [roundi(fps), _worst * 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
			Bridge.send("perf", {fps = snappedf(fps, 0.1), worst = int(_worst * 1000.0), mode = mode, d = int(sim.dp), tier = sim.tier,
				draws = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				prims = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)})
		_perf_t = 0.0
		_frames = 0
		_worst = 0.0
