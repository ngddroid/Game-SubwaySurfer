extends Node
## Photo booth (desktop only): renders UI art from the real 3D game so menus match the game exactly.
##   Godot --path game --resolution 720x1600 --always-on-top -- booth=<out_dir>
## Writes: portraits/p_<char>_<outfit>.png (512, transparent), icon/icon_fg.png (1024, transparent),
##         icon/icon_full.png (1024), districts/d_<id>.png (gameplay frame, cropped by tools/art/pack.py).

var out := ""
var main: Node

func run(m: Node, dir: String) -> void:
	main = m
	out = dir
	for sub in ["portraits", "icon", "districts", "feature"]:
		DirAccess.make_dir_recursive_absolute(out.path_join(sub))
	var args := OS.get_cmdline_user_args()
	var district := -1
	for a in args:
		if a.begins_with("district="):
			district = int(a.substr(9))
	if district >= 0:
		await _district(district)
	else:
		await _portraits()
		await _icon()
	print("booth: done -> ", out)
	main.get_tree().quit()

func _stage(size: Vector2i, transparent: bool) -> Array:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = transparent
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	main.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR if transparent else Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b8b0ff")
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.05
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.2
	env.environment = e
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color("fff0dc")
	key.light_energy = 1.5
	key.rotation_degrees = Vector3(-30, 160, 0)
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("8fd8ff")
	rim.light_energy = 1.1
	rim.rotation_degrees = Vector3(-15, -20, 0)
	vp.add_child(rim)
	var cam := Camera3D.new()
	vp.add_child(cam)
	return [vp, cam]

func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw

func _portraits() -> void:
	var st := _stage(Vector2i(512, 512), true)
	var vp: SubViewport = st[0]
	var cam: Camera3D = st[1]
	var kit := Kit.get_kit(0)
	var ch := Character.new()
	vp.add_child(ch)
	cam.fov = 30.0
	for c in Cast.count():
		for o in 3:
			ch.build(Cast.def(c, o), kit.mat_char, kit.mat_glow)
			ch.rotation.y = -0.4
			ch.animate(0.016, {mode = "idle"})
			var s: float = Cast.def(c).get("scale", 1.0)
			cam.fov = 28.0
			cam.position = Vector3(0.1, 1.75 * s, -2.6 * s)
			cam.look_at(Vector3(0, 1.5 * s, 0), Vector3.UP)
			await _frames(4)
			vp.get_texture().get_image().save_png(out.path_join("portraits/p_%d_%d.png" % [c, o]))
	print("booth: portraits")
	vp.queue_free()

func _icon() -> void:
	var st := _stage(Vector2i(1024, 1024), true)
	var vp: SubViewport = st[0]
	var cam: Camera3D = st[1]
	var kit := Kit.get_kit(0)
	var ch := Character.new()
	vp.add_child(ch)
	ch.build(Cast.def(0, 0), kit.mat_char, kit.mat_glow)
	ch.rotation.y = -0.3
	ch.animate(0.016, {mode = "idle"})
	ch.cheer()
	for i in 6:
		ch.animate(0.016, {mode = "idle"})
	cam.fov = 26.0
	cam.position = Vector3(0.15, 2.05, -2.35)
	cam.look_at(Vector3(0, 1.72, 0), Vector3.UP)
	await _frames(5)
	vp.get_texture().get_image().save_png(out.path_join("icon/icon_fg.png"))
	cam.position = Vector3(0.2, 1.75, -4.2)
	cam.look_at(Vector3(0, 1.25, 0), Vector3.UP)
	await _frames(4)
	vp.get_texture().get_image().save_png(out.path_join("icon/icon_body.png"))
	print("booth: icon")
	vp.queue_free()

## One district per process (tools/art/booth.sh loops): a gameplay frame and a home-stage frame.
func _district(w: int) -> void:
	var run: Run = main.run
	run.show_home(w, 0, 0, 3)
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 1500:
		await main.get_tree().process_frame
	await RenderingServer.frame_post_draw
	main.get_viewport().get_texture().get_image().save_png(out.path_join("feature/home_%d.png" % w))
	run.start_run({autopilot = true, mult = 2, seed = 900 + w})
	run.hud.visible = false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5200:
		await main.get_tree().process_frame
	await RenderingServer.frame_post_draw
	main.get_viewport().get_texture().get_image().save_png(out.path_join("districts/d_%d.png" % w))
	print("booth: district ", w)
