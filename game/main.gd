extends Node3D
## Scene router (docs/MASTER_GAME_PLAN.md §12.3): one Run (home diorama + gameplay) kept for the whole process.
## Commands come from the app through Bridge; on a desktop it demos a run with the autopilot.

var run: Run
var quality := 2

func _ready() -> void:
	quality = int(Bridge.boot.get("quality", 2))
	apply_quality(quality)
	run = Run.new()
	run.name = "Run"
	add_child(run)
	Bridge.command.connect(_on_command)
	var w := int(Bridge.boot.get("world", 0))
	var t0 := Time.get_ticks_msec()
	run.show_home(w, int(Bridge.boot.get("char", 0)), int(Bridge.boot.get("outfit", 0)), quality)
	print("boot: home built in %d ms (engine up %d ms)" % [Time.get_ticks_msec() - t0, t0])
	Bridge.send("ready", {version = 1})
	var snap := Run.read_snapshot()
	if not snap.is_empty():
		# an interrupted run (crash, killed app): offer to resume it (docs/MASTER_PLAN_V2.md N14)
		Bridge.send("resume_available", {distance = snap.get("d", 0), score = snap.get("score", 0), world = snap.get("world", 0), route = snap.get("route", false)})
	if not Bridge.is_native():
		var args := OS.get_cmdline_user_args()
		for a in args:
			if a.begins_with("q="):
				apply_quality(int(a.substr(2)))
				run.show_home(run.world, run.character, run.outfit, quality)
			if a.begins_with("world="):
				run.show_home(int(a.substr(6)), int(Bridge.boot.get("char", 0)), 0, quality)
			if a.begins_with("char="):
				run.show_home(run.world, int(a.substr(5)), 0, quality)
		for a in args:
			if a.begins_with("booth="):
				apply_quality(3)
				var booth: Node = load("res://tests/booth.gd").new()
				add_child(booth)
				booth.call("run", self, a.substr(6))
				return
		for a in args:
			if a.begins_with("shot="):
				_shots(a.substr(5))
		if args.has("home"):
			return
		if args.has("stats"):
			_stats()
		if args.has("nofx"):
			run.view.fx.visible = false
		await get_tree().create_timer(1.2).timeout
		var dcfg := {autopilot = not args.has("play"), rookie = args.has("rookie"), mult = 3, scooters = 2}
		var power := ""
		for a in args:
			if a.begins_with("launch="):
				dcfg.launch = int(a.substr(7))
			if a.begins_with("mode="):
				dcfg.mode = a.substr(5)
			if a.begins_with("seed="):
				dcfg.seed = int(a.substr(5))
			if a.begins_with("contract="):
				dcfg.contract = {kind = a.substr(9), n = 50, d = 900}
			if a.begins_with("power="):
				power = a.substr(6)
			if a.begins_with("festival="):
				run.view.set_festival(a.substr(9))
		if args.has("assist"):
			dcfg.assist = true
		run.start_run(dcfg)
		if power != "":
			await get_tree().create_timer(3.5).timeout
			run.sim._start_power(power)
		for a in args:
			if a.begins_with("endhome="):
				_end_home_check(a.substr(8))

# Dynamic resolution (docs/QA_REPORT.md): the Mali-G57 is fill-rate bound. The 3D scale starts at the tier's value
# and steps down when runs drop frames, back up when the GPU has headroom, inside the tier's range.
var scale_min := 0.75
var scale_max := 0.85
var _gpu_on := false
var _res_good := 0
var _res_down_at := -100000

func apply_quality(q: int) -> void:
	quality = clampi(q, 1, 3)
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	# Measured on the Realme RMX5313 (Mali-G57), 20-min soak: Medium at 0.95 averaged 54 fps; 0.85 holds 60 fps.
	vp.scaling_3d_scale = [0.8, 0.85, 1.0][quality - 1]
	scale_min = [0.7, 0.75, 0.85][quality - 1]
	scale_max = [0.8, 0.9, 1.0][quality - 1]
	if not _gpu_on:
		_gpu_on = true
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	vp.msaa_3d = Viewport.MSAA_DISABLED if quality == 1 else Viewport.MSAA_2X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	Engine.max_fps = int(Bridge.boot.get("fps", 60))

## Called by Run every 2 s during a run with the measured fps.
func adapt_resolution(fps: float) -> void:
	var vp := get_viewport()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
	var sc := vp.scaling_3d_scale
	var now := Time.get_ticks_msec()
	# every change reallocates the render buffers (a dropped frame), so step up only after sustained headroom
	# (3 checks in a row, 6 s) and never within 10 s of stepping down: no oscillation
	if fps < 57.0 and sc > scale_min + 0.001:
		vp.scaling_3d_scale = maxf(scale_min, sc - 0.05)
		_res_down_at = now
		_res_good = 0
		print("res: scale %.3f -> %.3f (fps %.1f gpu %.1f ms)" % [sc, vp.scaling_3d_scale, fps, gpu])
	elif fps >= 59.5 and gpu > 0.0 and gpu < 11.5 and sc < scale_max - 0.001:
		_res_good += 1
		if _res_good >= 3 and now - _res_down_at > 10000:
			_res_good = 0
			vp.scaling_3d_scale = minf(scale_max, sc + 0.025)
			print("res: scale %.3f -> %.3f (fps %.1f gpu %.1f ms)" % [sc, vp.scaling_3d_scale, fps, gpu])
	else:
		_res_good = 0

func _on_command(name: String, d: Dictionary) -> void:
	match name:
		"frame":
			run.view.home_frame = str(d.get("f", "home"))
		"home":
			run.view.home_frame = str(d.get("frame", run.view.home_frame))
			run.view.set_festival(str(d.get("festival", "")))
			run.show_home(int(d.get("world", run.world)), int(d.get("char", run.character)), int(d.get("outfit", run.outfit)), quality)
		"start":
			var sw := int(d.get("world", run.world))
			var sc := int(d.get("char", run.character))
			var so := int(d.get("outfit", run.outfit))
			if sw != run.world or sc != run.character or so != run.outfit:
				run.show_home(sw, sc, so, quality)
			run.view.set_festival(str(d.get("festival", run.view.festival)))
			run.start_run(d)
		"demo":
			run.view.player.demo(str(d.get("a", "jump")))
		"rotate":
			if d.has("reset"):
				run.view.stage_yaw = 0.0
			run.view.stage_yaw += float(d.get("deg", 0.0)) * PI / 180.0
		"resume":
			run.resume()
		"resume_snapshot":
			if not run.resume_snapshot():
				Bridge.send("resume_failed", {})
		"discard_snapshot":
			run.discard_snapshot()
		"postcard":
			run.postcard(bool(d.get("on", true)))
		"postcard_orbit":
			run.postcard_orbit(float(d.get("dx", 0.0)), float(d.get("dy", 0.0)))
		"postcard_snap":
			run.postcard_snap()
		"revive":
			run.revive()
		"end":
			run.end_run()
		"quit":
			run.quit_run()
		"quality":
			apply_quality(int(d.get("q", quality)))
			run.show_home(run.world, run.character, run.outfit, quality)
		"fps":
			Engine.max_fps = int(d.get("fps", 60))
		"audio":
			Audio.set_volumes(float(d.get("music", 0.8)), float(d.get("sfx", 1.0)))
		"sfx":
			Audio.play_ui(str(d.get("name", "tap")))
		"gfx":
			_gfx(d)
		"wave":
			run.view.player.wave()
		"cheer":
			run.view.player.cheer()

## Desktop only: saves screenshots at a few moments, then quits.  -- shot=/path/prefix [home]
func _shots(prefix: String) -> void:
	var times := [2.0, 5.0, 9.0, 14.0, 20.0]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("times="):
			times = Array(a.substr(6).split(",")).map(func(x: String) -> float: return float(x))
	var t0 := Time.get_ticks_msec()
	for i in times.size():
		while (Time.get_ticks_msec() - t0) / 1000.0 < times[i]:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [prefix, i])
	get_tree().quit()

## Desktop QA: run -> end -> crew stage; prints where the courier and camera ended up and saves a screenshot.
func _end_home_check(png: String) -> void:
	await get_tree().create_timer(8.0).timeout
	print("endhome: before end mode %s x %.2f player %.2f" % [run.mode, run.sim.x, run.view.player.position.x])
	run.end_run()
	await get_tree().create_timer(1.5).timeout
	run.view.home_frame = "crew"
	run.show_home(run.world, 3, 0, quality)
	await get_tree().create_timer(3.0).timeout
	print("endhome: after mode %s cam %s x %.2f player %s demo_t %.2f" % [run.mode, run.view.cam_mode, run.sim.x, run.view.player.position, run.view.player.demo_t])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(png)
	get_tree().quit()

## Debug: toggle graphics features live to profile them on the device.
func _gfx(d: Dictionary) -> void:
	var vp := get_viewport()
	if d.has("scale"):
		vp.scaling_3d_scale = float(d.scale)
	if d.has("msaa"):
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][int(d.msaa)]
	if d.has("fxaa"):
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if int(d.fxaa) == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	var v := run.view
	if d.has("crew"):
		# 1 = Blender skinned courier, 0 = the old rigid toy figure (A/B profiling of the character cost)
		var dd := Cast.def(run.character, run.outfit)
		if int(d.crew) == 0:
			dd.erase("id")
		v.player.build(dd, v.kit.mat_char, v.kit.mat_glow)
	if d.has("player"):
		v.player.visible = int(d.player) == 1
	if d.has("shadows"):
		v.sun.shadow_enabled = int(d.shadows) == 1
	if d.has("glow"):
		v.env.environment.glow_enabled = int(d.glow) == 1
	if d.has("fog"):
		v.env.environment.fog_enabled = int(d.fog) == 1
	if d.has("sky"):
		v.sky.visible = int(d.sky) == 1
	if d.has("far"):
		v.far.visible = int(d.far) == 1
		v.sea.visible = int(d.far) == 1
	if d.has("sides"):
		for n: Node in v.track.get_children():
			if n.get_child_count() >= 4 and n.get_child(2) is MeshInstance3D:
				(n.get_child(2) as Node3D).visible = int(d.sides) == 1
				(n.get_child(3) as Node3D).visible = int(d.sides) == 1
	if d.has("fx"):
		v.fx.visible = int(d.fx) == 1
	if d.has("tonemap"):
		v.env.environment.tonemap_mode = int(d.tonemap)
	print("gfx ", d)

## Desktop: prints primitives per category after a few seconds of autopilot.
func _stats() -> void:
	await get_tree().create_timer(9.0).timeout
	var v := run.view
	var measure := func(label: String) -> void:
		for i in 3:
			await RenderingServer.frame_post_draw
		print("stats %-10s prims %7d draws %4d" % [label, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().paused = false
	run.mode = "paused"
	await measure.call("all")
	print("dp=%.1f cam=%s" % [run.sim.dp, v.cam.global_position])
	for n: Node in v.track.get_children():
		if n.has_meta("seg") and (n as Node3D).visible:
			print("  seg %d lod %d z=%.1f" % [n.get_meta("seg"), n.get_meta("lod"), (n as Node3D).global_position.z])
	v.coins_mm.visible = false
	await measure.call("-coins")
	for n: Node in v.track.get_children():
		if n.has_meta("key"):
			(n as Node3D).visible = false
	await measure.call("-obst")
	for n: Node in v.track.get_children():
		if n.get_child_count() == 3 and not n.has_meta("key") and n != v.coins_mm and n != v.air_mm:
			(n.get_child(1) as Node3D).visible = false
			(n.get_child(2) as Node3D).visible = false
	await measure.call("-sides")
	for n: Node in v.track.get_children():
		if n.get_child_count() == 3 and not n.has_meta("key"):
			(n.get_child(0) as Node3D).visible = false
	await measure.call("-decks")
	v.far.visible = false
	v.sea.visible = false
	v.sky.visible = false
	await measure.call("-sky/far")
	v.player.visible = false
	v.load_base.visible = false
	await measure.call("-chars")
	get_tree().quit()
