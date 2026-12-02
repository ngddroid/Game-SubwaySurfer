extends SceneTree
## Desktop only: renders a courier in every pose to PNGs (pose QA for the Blender rigs).
##   Godot --path game --resolution 400x520 -s tests/poses.gd -- out=<dir> char=0 outfit=0 [view=back]
var out := "/tmp"
var ci := 0
var outfit := 0
var back := false
var legacy := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("char="): ci = int(a.substr(5))
		if a.begins_with("outfit="): outfit = int(a.substr(7))
		if a == "view=back": back = true
		if a == "legacy": legacy = true
	_go.call_deferred()

func _go() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(400, 520)
	vp.transparent_bg = false
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("40487a")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b8b0ff")
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.5
	key.rotation_degrees = Vector3(-35, 150, 0)
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("8fd8ff")
	rim.light_energy = 0.9
	rim.rotation_degrees = Vector3(-15, -30, 0)
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 34.0
	vp.add_child(cam)
	var p := 1.0 if not back else -1.0
	cam.position = Vector3(1.7 * p, 1.5, -3.4 * p)
	cam.look_at(Vector3(0, 0.95, 0), Vector3.UP)
	var kit := Kit.get_kit(0)
	var ch := Character.new()
	vp.add_child(ch)
	var d := Cast.def(ci, outfit)
	if legacy:
		d.erase("id")
	ch.build(d, kit.mat_char, kit.mat_glow)
	var poses := [
		["idle", {mode = "idle"}, -1.0],
		["run_a", {mode = "run", speed = 14.0}, 0.25],
		["run_b", {mode = "run", speed = 14.0}, 0.75],
		["jump", {mode = "jump", vy = 6.0}, -1.0],
		["roll", {mode = "roll", roll = 0.12}, -1.0],
		["glide", {mode = "glide"}, -1.0],
		["crash", {mode = "crash"}, -1.0],
		["cheer", {mode = "idle"}, -1.0],
		["scooter", {mode = "scooter"}, -1.0],
		["lean", {mode = "run", speed = 14.0, lane_dir = 1}, 0.25],
	]
	for pz in poses:
		if pz[0] == "cheer":
			ch.cheer()
		for i in 40:
			if float(pz[2]) >= 0.0:
				ch.phase = float(pz[2]) * TAU - 0.016 * clampf(14.0 / 3.6, 2.4, 3.6) * TAU
			ch.animate(0.016, pz[1])
			if pz[0] == "cheer" and i > 30:
				break
		ch.blink_t = 3.0
		for i in 3:
			await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(out.path_join("%d_%d_%s%s%s.png" % [ci, outfit, pz[0], "_back" if back else "", "_legacy" if legacy else ""]))
	print("poses: done")
	quit()
