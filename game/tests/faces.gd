extends SceneTree
## Desktop only: close-ups of the courier faces in each expression (Wave D QA).
##   Godot --path game --resolution 300x300 -s tests/faces.gd -- out=<dir>
var out := "/tmp"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	_go.call_deferred()

func _go() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(300, 300)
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
	key.rotation_degrees = Vector3(-30, 160, 0)
	key.light_energy = 1.4
	vp.add_child(key)
	var cam := Camera3D.new()
	cam.fov = 24.0
	vp.add_child(cam)
	var kit := Kit.get_kit(0)
	var ch := Character.new()
	vp.add_child(ch)
	for c in [0, 1, 4, 5]:
		ch.build(Cast.def(c, 0), kit.mat_char, kit.mat_glow)
		var s: float = Cast.def(c).get("scale", 1.0)
		cam.position = Vector3(0.0, 1.6 * s, -2.0 * s)
		cam.look_at(Vector3(0, 1.55 * s, 0), Vector3.UP)
		for ex in ["", "surprise", "happy"]:
			for i in 30:
				ch.expr = ex
				ch.expr_t = 1.0
				ch.blink_t = 3.0
				ch.animate(1.0 / 30.0, {mode = "idle"})
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png(out.path_join("face_%d_%s.png" % [c, ex if ex != "" else "grin"]))
	quit()
