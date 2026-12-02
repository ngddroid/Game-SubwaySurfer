class_name RunFx
extends Node3D
## Particles (docs/MASTER_GAME_PLAN.md §9.5): pooled one-shot bursts, coin sparkles, landing dust, speed lines
## near the camera and world weather. CPU particles: cheapest and most predictable on budget phones.

var view: RunView
var quality := 2
var wdef: Dictionary
var _bursts: Array = []
var _next := 0
var speed_lines: CPUParticles3D
var weather: CPUParticles3D
var trail: CPUParticles3D
var _mat_add: StandardMaterial3D
var _mat_soft: StandardMaterial3D

func setup(v: RunView, w: Dictionary, q: int) -> void:
	view = v
	wdef = w
	quality = q
	_mat_add = StandardMaterial3D.new()
	_mat_add.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_add.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_add.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_add.vertex_color_use_as_albedo = true
	_mat_add.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mat_add.albedo_texture = _dot_texture()
	_mat_add.disable_fog = true
	_mat_soft = _mat_add.duplicate()
	_mat_soft.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	var n := 10 if q >= 2 else 6
	for i in n:
		var p := _make(_mat_soft, 16, 0.45)
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 0.92
		p.direction = Vector3.UP
		p.spread = 70.0
		p.initial_velocity_min = 2.5
		p.initial_velocity_max = 5.5
		p.gravity = Vector3(0, -12, 0)
		(p.mesh as QuadMesh).size = Vector2(0.16, 0.16)
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.2
		_bursts.append(p)
	speed_lines = _make(_mat_add, 40 if q >= 2 else 18, 0.35)
	speed_lines.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	speed_lines.emission_box_extents = Vector3(7.0, 4.0, 1.0)
	speed_lines.direction = Vector3(0, 0, 1)
	speed_lines.spread = 0.0
	speed_lines.gravity = Vector3.ZERO
	speed_lines.initial_velocity_min = 60.0
	speed_lines.initial_velocity_max = 80.0
	speed_lines.scale_amount_min = 0.05
	speed_lines.scale_amount_max = 0.09
	speed_lines.color = Color(1, 1, 1, 0.5)
	speed_lines.mesh = _streak_mesh(_mat_add)
	speed_lines.emitting = false
	_weather()

func _make(mat: Material, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.material = mat
	p.mesh = q
	p.local_coords = false
	p.color_ramp = _fade_ramp()
	add_child(p)
	return p

func _streak_mesh(mat: Material) -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 3.0)
	var m: StandardMaterial3D = mat.duplicate()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	return q

func _fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	return g

func _dot_texture() -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)

var splashes: CPUParticles3D

func _weather() -> void:
	var kind: String = wdef.get("weather", "none")
	if kind == "none":
		return
	var qmul := 1.0 if quality >= 3 else (0.75 if quality == 2 else 0.4)
	weather = _make(_mat_soft, 10, 2.2)
	weather.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	weather.emission_box_extents = Vector3(14, 1, 30)
	weather.color_ramp = null
	match kind:
		"rain", "heavy_rain", "storm":
			var heavy := kind != "rain"
			weather.amount = int((340 if heavy else 170) * qmul)
			weather.mesh = _streak_mesh(_mat_soft)
			weather.direction = Vector3(0.12 if kind != "storm" else 0.35, -1, 0.35)
			weather.spread = 2.0
			weather.initial_velocity_min = 30.0
			weather.initial_velocity_max = 36.0
			weather.gravity = Vector3.ZERO
			weather.lifetime = 0.85
			weather.color = Color(0.78, 0.84, 1.0, 0.5 if heavy else 0.38)
			weather.scale_amount_min = 0.45
			weather.scale_amount_max = 0.7
			# little splash rings on the wet deck around the player
			splashes = _make(_mat_soft, int((60 if heavy else 30) * qmul), 0.35)
			splashes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			splashes.emission_box_extents = Vector3(4.2, 0.01, 14.0)
			splashes.direction = Vector3.UP
			splashes.spread = 40.0
			splashes.initial_velocity_min = 0.8
			splashes.initial_velocity_max = 1.6
			splashes.gravity = Vector3(0, -6, 0)
			(splashes.mesh as QuadMesh).size = Vector2(0.1, 0.1)
			splashes.scale_amount_min = 0.6
			splashes.scale_amount_max = 1.0
			splashes.color = Color(0.85, 0.9, 1.0, 0.35)
			splashes.emitting = true
		"fireflies":
			weather.amount = int(70 * qmul)
			weather.material_override = _mat_add
			weather.direction = Vector3(0, 1, 0)
			weather.spread = 180.0
			weather.initial_velocity_min = 0.2
			weather.initial_velocity_max = 0.8
			weather.gravity = Vector3.ZERO
			weather.lifetime = 5.0
			weather.color = Color(1.0, 0.85, 0.35, 0.95)
			(weather.mesh as QuadMesh).size = Vector2(0.12, 0.12)
			weather.scale_amount_min = 0.6
			weather.scale_amount_max = 1.1
		"petals":
			weather.amount = int(60 * qmul)
			weather.direction = Vector3(0.3, -1, 0.5)
			weather.spread = 35.0
			weather.initial_velocity_min = 1.0
			weather.initial_velocity_max = 2.5
			weather.gravity = Vector3(0, -0.6, 0)
			weather.lifetime = 5.0
			weather.color = Color(1.0, 0.6, 0.25, 0.95)
			(weather.mesh as QuadMesh).size = Vector2(0.14, 0.1)
			weather.scale_amount_min = 0.7
			weather.scale_amount_max = 1.2
	weather.emitting = true

var _sparks: Array = []
var _spark_i := 0

func sparkle(pos: Vector3) -> void:
	if _sparks.is_empty():
		for i in 6:
			var p := _make(_mat_add, 5, 0.25)
			p.one_shot = true
			p.emitting = false
			p.explosiveness = 1.0
			p.direction = Vector3.UP
			p.spread = 180.0
			p.initial_velocity_min = 1.5
			p.initial_velocity_max = 3.2
			p.gravity = Vector3.ZERO
			(p.mesh as QuadMesh).size = Vector2(0.09, 0.09)
			p.scale_amount_min = 0.7
			p.scale_amount_max = 1.2
			p.color = Color(1.0, 0.84, 0.3, 0.75)
			_sparks.append(p)
	var p: CPUParticles3D = _sparks[_spark_i]
	_spark_i = (_spark_i + 1) % _sparks.size()
	p.global_position = pos
	p.restart()
	p.emitting = true

## Run trails bought in the shop: 1 Stardust, 2 Marigold, 3 Bubbles, 4 Sparks, 5 Confetti.
func set_trail(kind: int) -> void:
	if trail:
		trail.queue_free()
		trail = null
	if kind <= 0:
		return
	trail = _make(_mat_add if kind != 3 else _mat_soft, 40 if quality >= 2 else 20, 0.7)
	(trail.mesh as QuadMesh).size = Vector2(0.14, 0.14)
	trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = 0.25
	trail.direction = Vector3(0, 0.15, 1)
	trail.spread = 12.0
	trail.gravity = Vector3(0, -1.0 if kind == 2 else 0.4, 0)
	trail.scale_amount_min = 0.6
	trail.scale_amount_max = 1.3
	var g := Gradient.new()
	match kind:
		1:
			g.set_color(0, Color(1.0, 0.9, 0.4, 1.0))
			g.set_color(1, Color(1.0, 0.6, 0.2, 0.0))
		2:
			g.set_color(0, Color(1.0, 0.62, 0.1, 1.0))
			g.set_color(1, Color(1.0, 0.82, 0.1, 0.0))
		3:
			g.set_color(0, Color(0.75, 1.0, 1.0, 0.8))
			g.set_color(1, Color(0.6, 0.9, 1.0, 0.0))
		4:
			g.set_color(0, Color(0.7, 0.9, 1.0, 1.0))
			g.set_color(1, Color(0.3, 0.5, 1.0, 0.0))
		_:
			g.set_color(0, Color(1.0, 0.3, 0.6, 1.0))
			g.add_point(0.5, Color(0.3, 0.9, 1.0, 0.8))
			g.set_color(g.get_point_count() - 1, Color(1.0, 0.9, 0.2, 0.0))
	trail.color_ramp = g
	trail.emitting = false

func burst(pos: Vector3, col: Color, amount := 16) -> void:
	var p: CPUParticles3D = _bursts[_next]
	_next = (_next + 1) % _bursts.size()
	p.global_position = pos
	p.color = col
	p.amount = clampi(amount / 2, 4, 16)
	p.restart()
	p.emitting = true

func update(sim: RunSim, dt: float) -> void:
	var cam := view.cam
	if speed_lines:
		var fast := sim.running and sim.alive and (sim.v > 23.0 or sim.powers.has("dash") or sim.comet > 0.0 or sim.boost_t > 0.0)
		speed_lines.emitting = fast and quality >= 2
		speed_lines.global_position = cam.global_position + Vector3(0, -0.5, -26.0)
	if weather:
		var off := Vector3(0, 12, -14)
		if wdef.weather == "fireflies" or wdef.weather == "petals":
			off = Vector3(0, 3, -16)
		weather.global_position = cam.global_position + off
	if splashes:
		splashes.global_position = Vector3(0, 0.05, -10.0)
	if trail:
		trail.emitting = sim.running and sim.alive and not view.player.visible == false
		trail.global_position = view.player.global_position + Vector3(0, 0.9, 0.3)
		trail.initial_velocity_min = sim.v * 0.9
		trail.initial_velocity_max = sim.v * 1.05
	for e: Dictionary in sim.events:
		match e.t:
			"coin":
				for c: Vector3 in sim.collected:
					sparkle(Vector3(c.x, c.y, 0.0))
					break
			"land":
				if e.get("hard", false):
					burst(view.player.global_position + Vector3(0, 0.1, 0), Color(1, 1, 1, 0.8), 10)
			"power", "gem", "boost", "restock":
				burst(view.player.global_position + Vector3(0, 1.0, 0), wdef.accent, 26)
			"shave":
				burst(view.player.global_position + Vector3(0, 1.0, 0), Color(0.6, 1.0, 1.0), 12)
			"crash", "shield_pop", "cushion", "stumble":
				burst(view.player.global_position + Vector3(0, 1.0, -0.5), Color(1, 1, 1), 20)
