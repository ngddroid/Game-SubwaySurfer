class_name RunView
extends Node3D
## Draws a RunSim (docs/MASTER_GAME_PLAN.md §9): everything on the track lives under `track`, whose z follows the
## player's distance, so nodes only move when they are spawned (pooled; nothing is freed during a run).

const SEG := Kit.SEG_LEN
const VISIBLE_AHEAD := 165.0
const LOD_DISTANCE := 30.0
const COINS_AHEAD := 125.0

var kit: Kit
var world := 0
var wdef: Dictionary
var quality := 2                 # 1 low, 2 medium, 3 high

var track: Node3D
var player: Character
var cam: Camera3D
var sun: DirectionalLight3D
var env: WorldEnvironment
var sky: MeshInstance3D
var far: MeshInstance3D
var sea: MeshInstance3D
var coins_mm: MultiMeshInstance3D
var air_mm: MultiMeshInstance3D
var fx: RunFx
var player_shadow: MeshInstance3D
# Head-Load Stack, flying parcels, customers, tarp slings (docs/MASTER_PLAN_V3.md V3/V4)
var load_base: MeshInstance3D
var load_top: MeshInstance3D
var _load_count := -1
var _load_lean := 0.0
var _load_lean_v := 0.0
var _load_prev_x := 0.0
var _hug := 0.0
var _flyers: Array = []          # {mi, vel, life, spin, target (Node3D or null), from, t}
var _sling_id := -1
var _sling_t := 9.0

var _decks := {}                 # segment index -> Node3D (deck + pillar + sides)
var _deck_pool: Array = []
var _obst := {}                  # obstacle id -> Node3D
var _pools := {}                 # mesh key -> Array[Node3D]
var _puddles: Array[MeshInstance3D] = []   # monsoon puddles on the safe path (docs/MASTER_PLAN_V2.md N16)
var kite: Node3D                 # Kite Glide (N18): the festival kite that carries the courier
var festival := ""               # Regional Festival Calendar (N19): decorations only
var ghost: Character             # Ghost runs (N20): a glowing courier replaying a saved run
var postcard_yaw := 0.0          # Postcard Mode (N27): orbit around the frozen courier
var postcard_pitch := 0.25
var _fest_mm: MultiMeshInstance3D
var _fest_glow_mm: MultiMeshInstance3D
var _fest_sig := Vector2i(-99, -99)
const FEST_CELL := 6.0
var kite_string: MeshInstance3D
var _pick := {}                  # Pickup -> Node3D
var _coin_sig := Vector3i(-1, -1, -1)
var _air_sig := Vector2i(-1, -1)

# camera state
var cam_mode := "home"           # home, intro, chase, dead
var _cam_pos := Vector3(1.2, 1.7, 4.2)
var _cam_look := Vector3(0, 1.2, 0)
var _cam_fov := 50.0
var _shake := 0.0
var _home_angle := 0.0
var home_frame := "home"         # home / crew / onboard: where the courier sits on screen
var stage_yaw := 0.0             # crew screen: the player turns the courier by dragging

func setup(world_id: int, q: int) -> void:
	world = world_id
	wdef = Worlds.def(world_id)
	quality = q
	kit = Kit.get_kit(world_id)
	for c in get_children():
		c.queue_free()
	_decks.clear()
	_deck_pool.clear()
	_obst.clear()
	_pools.clear()
	_pick.clear()
	_coin_sig = Vector3i(-1, -1, -1)
	_air_sig = Vector2i(-1, -1)
	track = Node3D.new()
	track.name = "Track"
	add_child(track)
	_environment()
	_sky()
	coins_mm = _make_mm(512)
	track.add_child(coins_mm)
	air_mm = _make_mm(160)
	track.add_child(air_mm)
	player = Character.new()
	player.name = "Player"
	add_child(player)
	player_shadow = MeshInstance3D.new()
	player_shadow.mesh = kit.meshes.shadow
	player_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(player_shadow)
	load_base = MeshInstance3D.new()
	load_base.name = "HeadLoad"
	add_child(load_base)
	load_top = MeshInstance3D.new()
	load_base.add_child(load_top)
	_load_count = -1
	_flyers.clear()
	for i in 10:
		var f := MeshInstance3D.new()
		f.mesh = kit.meshes.parcel_fly
		f.visible = false
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(f)
		_flyers.append({mi = f, vel = Vector3.ZERO, life = 0.0, spin = Vector3.ZERO, target = null, from = Vector3.ZERO, t = 0.0})
	cam = Camera3D.new()
	cam.current = true
	cam.near = 0.2
	cam.far = 900.0
	add_child(cam)
	fx = RunFx.new()
	add_child(fx)
	fx.setup(self, wdef, quality)
	_build_puddles()
	_build_kite()
	ghost = Character.new()
	ghost.name = "Ghost"
	ghost.visible = false
	add_child(ghost)
	var f := festival
	festival = ""
	set_festival(f)

# ------------------------------------------------------------------ monsoon puddles and the festival kite

func _build_puddles() -> void:
	_puddles.clear()
	var mk := MeshKit.new()
	# a light ripple rim, the sky reflected in the middle, a second little puddle beside it
	mk.blob(Vector3.ZERO, Vector3(1.05, 0.02, 1.85), Color("e6f4ff"), 22, 3)
	mk.blob(Vector3(0, 0.012, 0), Vector3(0.92, 0.02, 1.68), Color("7fa8d6"), 22, 3)
	mk.blob(Vector3(0.1, 0.02, 0.15), Vector3(0.55, 0.02, 1.0), Color("a9cdf2"), 16, 3)
	mk.blob(Vector3(0.62, 0.012, -1.45), Vector3(0.42, 0.02, 0.55), Color("e6f4ff"), 12, 3)
	mk.blob(Vector3(0.62, 0.02, -1.45), Vector3(0.34, 0.02, 0.46), Color("86afdc"), 12, 3)
	var m := mk.commit()
	m.surface_set_material(0, kit.mat_glass)
	for i in 8:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		track.add_child(mi)
		_puddles.append(mi)

func _update_puddles(sim: RunSim) -> void:
	var n := 0
	for pd: Vector2 in sim.puddles:
		if n >= _puddles.size():
			break
		if pd.y < sim.dp - 6.0 or pd.y > sim.dp + VISIBLE_AHEAD:
			continue
		var mi := _puddles[n]
		mi.visible = true
		mi.position = Vector3(Tuning.lane_x(int(pd.x)), 0.015, -pd.y)
		n += 1
	for i in range(n, _puddles.size()):
		_puddles[i].visible = false

## Festival decorations (docs/FESTIVALS.md): lamps, colours, lights and kites along the lanes. Never on the lanes.
func set_festival(key: String) -> void:
	if key == festival and (_fest_mm != null or key == ""):
		return
	festival = key
	_fest_sig = Vector2i(-99, -99)
	for n in [_fest_mm, _fest_glow_mm]:
		if n != null:
			n.queue_free()
	_fest_mm = null
	_fest_glow_mm = null
	if key == "" or track == null:
		return
	var base := MeshKit.new()
	var glow := MeshKit.new()
	match key:
		"diwali":
			# clay diyas along both railings, warm flames
			for z in [-1.5, 1.5]:
				base.cylinder(Vector3(0, 0.05, z), 0.17, 0.1, Color("b5562b"), 10, true, Transform3D.IDENTITY, 0.12)
				glow.blob(Vector3(0, 0.22, z), Vector3(0.07, 0.13, 0.07), Color("ffb02e"), 8, 6)
		"holi":
			# bright powder splashes and little gulal mounds beside the lanes
			var cols := [Color("ff3e8a"), Color("ffd23f"), Color("34d399"), Color("3b82f6"), Color("a855f7")]
			for i in 5:
				var a := i * 1.3
				base.blob(Vector3(cos(a) * 0.9, 0.02, sin(a) * 1.6), Vector3(0.55, 0.03, 0.45), cols[i], 12, 3)
			base.blob(Vector3(0.3, 0.12, 0.4), Vector3(0.25, 0.16, 0.25), Color("ff3e8a"), 10, 6)
			base.blob(Vector3(-0.4, 0.1, -0.6), Vector3(0.22, 0.13, 0.22), Color("ffd23f"), 10, 6)
			# drifting clouds of colour powder beside the lanes
			glow.blob(Vector3(0.2, 1.3, 0.0), Vector3(0.55, 0.42, 0.55), Color("ff5fa2"), 10, 6)
			glow.blob(Vector3(-0.35, 1.75, 0.7), Vector3(0.4, 0.32, 0.4), Color("ffe066"), 10, 6)
			glow.blob(Vector3(0.45, 2.0, -0.8), Vector3(0.36, 0.3, 0.36), Color("5eead4"), 10, 6)
		"eid":
			# hanging crescent-and-star lights over the side of the lanes
			base.box(Vector3(0, 5.6, 0), Vector3(0.02, 0.8, 0.02), Color("e5e7eb"), 0.0)
			for k in 9:
				var a := lerpf(0.5, 2 * PI - 0.5, k / 8.0)
				glow.blob(Vector3(cos(a) * 0.38, 4.8 + sin(a) * 0.38, 0), Vector3(0.09, 0.09, 0.09), Color("fde68a"), 6, 4)
			for k in 5:
				var a := k * TAU / 5.0
				glow.box(Vector3.ZERO, Vector3(0.06, 0.26, 0.05), Color("fff3c4"), 0.0, Transform3D(Basis(Vector3.BACK, a), Vector3(0.28 + sin(a) * 0.1, 4.82 + cos(a) * 0.1, 0)))
		"onam":
			# pookalam: round flower carpets in rings of colour
			var cols := [Color("f97316"), Color("fde047"), Color("ef4444"), Color("fafafa"), Color("16a34a")]
			for i in 5:
				base.cylinder(Vector3(0, 0.04 + i * 0.01, 0), 1.0 - i * 0.18, 0.02, cols[i], 20)
			# a tall brass lamp beside each flower carpet
			base.cylinder(Vector3(1.3, 0.05, 0), 0.32, 0.1, Color("d4a017"), 12)
			base.cylinder(Vector3(1.3, 0.75, 0), 0.06, 1.4, Color("e0b02a"), 8)
			base.cylinder(Vector3(1.3, 1.5, 0), 0.26, 0.08, Color("d4a017"), 12, true, Transform3D.IDENTITY, 0.12)
			glow.blob(Vector3(1.3, 1.68, 0), Vector3(0.1, 0.18, 0.1), Color("ffb02e"), 8, 6)
		"uttarayan":
			# extra kites high in the sky
			var diamond := Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(0, 13.0, 0))
			base.box(Vector3.ZERO, Vector3(0.9, 0.9, 0.04), Color("ff3e8a"), 0.0, diamond)
			base.box(Vector3.ZERO, Vector3(0.45, 0.45, 0.05), Color("ffd23f"), 0.0, Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(0, 13.3, 0.01)))
			for k in 4:
				base.blob(Vector3(sin(k) * 0.08, 12.2 - k * 0.25, 0), Vector3(0.08, 0.05, 0.03), Color("2fb5b5"), 6, 3)
		"christmas":
			# paper star lanterns and warm lights
			base.box(Vector3(0, 5.6, 0), Vector3(0.02, 0.7, 0.02), Color("e5e7eb"), 0.0)
			for k in 5:
				var a := k * TAU / 5.0
				glow.box(Vector3.ZERO, Vector3(0.12, 0.42, 0.1), Color("fca5a5") if k % 2 == 0 else Color("fde68a"), 0.0, Transform3D(Basis(Vector3.BACK, a), Vector3(sin(a) * 0.2, 5.0 + cos(a) * 0.2, 0)))
			glow.blob(Vector3(0, 5.0, 0), Vector3(0.16, 0.16, 0.12), Color("fff7ed"), 8, 6)
	if base.count > 0:
		_fest_mm = _fest_layer(base.commit(), kit.mat_toy)
	if glow.count > 0:
		_fest_glow_mm = _fest_layer(glow.commit(), kit.mat_glow)

func _fest_layer(m: ArrayMesh, mat: Material) -> MultiMeshInstance3D:
	m.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = 96
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track.add_child(mmi)
	return mmi

func _update_festival(dp: float) -> void:
	if _fest_mm == null and _fest_glow_mm == null:
		return
	var first := int(floor((dp - 24.0) / FEST_CELL))
	var last := int(floor((dp + VISIBLE_AHEAD) / FEST_CELL))
	var sig := Vector2i(first, last)
	if sig == _fest_sig:
		return
	_fest_sig = sig
	var xs: Array[Transform3D] = []
	for k in range(first, last + 1):
		var d := k * FEST_CELL
		var h := absi(hash(k)) % 1000 / 1000.0
		match festival:
			"diwali":
				# a row of lamps on both deck edges, just outside the lanes
				for sx: float in [-1.0, 1.0]:
					xs.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.7), Vector3(sx * 4.0, 0.0, -d)))
			"holi":
				xs.append(Transform3D(Basis(Vector3.UP, h * TAU), Vector3((-1.0 if k % 2 == 0 else 1.0) * 4.05, 0.0, -d)))
			"eid", "christmas":
				if k % 2 == 0:
					xs.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.5), Vector3((-1.0 if k % 4 == 0 else 1.0) * 3.7, -2.4, -d)))
			"onam":
				if k % 2 == 0:
					xs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.52, 1.0, 0.52)), Vector3((-1.0 if k % 4 == 0 else 1.0) * 4.1, 0.0, -d)))
			"uttarayan":
				if k % 2 == 0:
					var side := -1.0 if h < 0.5 else 1.0
					xs.append(Transform3D(Basis(Vector3.BACK, (h - 0.5) * 0.7).scaled(Vector3.ONE * 2.4), Vector3(side * (7.0 + h * 10.0), -14.0 + h * 6.0, -d)))
		if xs.size() >= 96:
			break
	for mmi: MultiMeshInstance3D in [_fest_mm, _fest_glow_mm]:
		if mmi == null:
			continue
		for i in xs.size():
			mmi.multimesh.set_instance_transform(i, xs[i])
		mmi.multimesh.visible_instance_count = xs.size()

func set_ghost(on: bool, char_id: int, outfit_id: int) -> void:
	if ghost == null:
		return
	ghost.visible = false
	if not on:
		return
	ghost.build(Cast.def(char_id, outfit_id), kit.mat_char, kit.mat_glow)
	for mi: MeshInstance3D in ghost.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_instance_shader_parameter("tint", Color(0.55, 0.8, 1.0))
		mi.set_instance_shader_parameter("glow", 0.9)

func update_ghost(g: RunSim, me: RunSim, dt: float) -> void:
	var dz := g.dp - me.dp
	ghost.visible = g.alive and absf(dz) < 60.0 and dz > -8.0
	if not ghost.visible:
		return
	ghost.position = Vector3(g.x, g.y, -dz)
	var mode := "run"
	if g.gliding():
		mode = "glide"
	elif g.is_rolling():
		mode = "roll"
	elif not g.grounded:
		mode = "jump"
	var lane_dir := signi(g.lane - g.lane_from) if g.lane_t < 1.0 else 0
	ghost.animate(dt, {mode = mode, speed = g.v, lane_dir = lane_dir, vy = g.vy, roll = 1.0 - g.roll_left / maxf(g.roll_total, 0.01)})

func _build_kite() -> void:
	kite = Node3D.new()
	kite.visible = false
	add_child(kite)
	var mk := MeshKit.new()
	var diamond := Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3.ZERO)
	mk.box(Vector3.ZERO, Vector3(1.25, 1.25, 0.05), Color("ff3e8a"), 0.02, diamond)
	mk.box(Vector3.ZERO, Vector3(0.62, 0.62, 0.06), Color("ffd23f"), 0.02, Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(0, 0.44, 0.01)))
	mk.box(Vector3.ZERO, Vector3(0.62, 0.62, 0.06), Color("2fb5b5"), 0.02, Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(0, -0.44, 0.01)))
	mk.box(Vector3(0, 0, 0.05), Vector3(0.05, 1.8, 0.05), Color("5b3a1e"), 0.0)
	mk.box(Vector3(0, 0.2, 0.05), Vector3(1.75, 0.05, 0.05), Color("5b3a1e"), 0.0)
	for k in 6:
		var y := -0.95 - k * 0.32
		var x := sin(k * 1.3) * 0.14
		mk.blob(Vector3(x - 0.1, y, 0.04), Vector3(0.1, 0.06, 0.04), Color("ff7a2f") if k % 2 == 0 else Color("9be564"), 8, 4)
		mk.blob(Vector3(x + 0.1, y, 0.04), Vector3(0.1, 0.06, 0.04), Color("ff7a2f") if k % 2 == 0 else Color("9be564"), 8, 4)
	var m := mk.commit()
	m.surface_set_material(0, kit.mat_toy)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kite.add_child(mi)
	var sm := MeshKit.new()
	sm.box(Vector3(0, 0.5, 0), Vector3(0.025, 1.0, 0.025), Color("f5f0e6"), 0.0)
	var smesh := sm.commit()
	smesh.surface_set_material(0, kit.mat_toy)
	kite_string = MeshInstance3D.new()
	kite_string.mesh = smesh
	kite_string.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kite_string.visible = false
	add_child(kite_string)

func _update_kite(sim: RunSim, dt: float) -> void:
	var on := sim.gliding() and sim.alive
	kite.visible = on
	kite_string.visible = on
	if not on:
		return
	var t := sim.time
	var hand := player.position + Vector3(0, 2.3, -0.25)
	kite.position = player.position + Vector3(sin(t * 1.7) * 0.5, 2.45 + sin(t * 2.3) * 0.2, -3.4)
	kite.rotation = Vector3(-0.35, sin(t * 1.1) * 0.15, sin(t * 1.7) * 0.22)
	var to := kite.position + kite.basis * Vector3(0, -0.2, 0) - hand
	kite_string.position = hand
	kite_string.basis = Basis(Quaternion(Vector3.UP, to.normalized())).scaled(Vector3(1, to.length(), 1))

## A new run (new obstacle ids): hand every obstacle and pickup node back to its pool.
func reset_track() -> void:
	for id: int in _obst.keys():
		_give(_obst[id])
	_obst.clear()
	for pk in _pick.keys():
		_give(_pick[pk])
	_pick.clear()
	_coin_sig = Vector3i(-1, -1, -1)
	_air_sig = Vector2i(-1, -1)
	if coins_mm:
		coins_mm.multimesh.visible_instance_count = 0
		air_mm.multimesh.visible_instance_count = 0

func set_character(idx: int, outfit: int) -> void:
	player.build(Cast.def(idx, outfit), kit.mat_char, kit.mat_glow)

func _make_mm(n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = kit.meshes.coin
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.extra_cull_margin = 60.0
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi

func _environment() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = wdef.sky_horizon
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = wdef.ambient
	e.ambient_light_energy = wdef.ambient_energy
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.03
	e.tonemap_white = 1.6
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = wdef.fog
	e.fog_density = 1.0
	e.fog_depth_begin = wdef.fog_begin
	e.fog_depth_end = wdef.fog_end
	e.fog_depth_curve = 1.6
	e.fog_sky_affect = 0.0
	e.glow_enabled = quality >= 3   # glow costs ~10 fps on a Mali-G57: High only
	e.glow_intensity = 0.55
	e.glow_strength = 0.85
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.15
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.3
	e.adjustment_contrast = 1.17      # deeper values: lanes, walls and pickups separate more (research/REFERENCE_TEARDOWN.md)
	e.adjustment_brightness = 1.0
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.light_color = wdef.sun
	sun.light_energy = wdef.sun_energy
	var sd: Vector3 = (wdef.sun_dir as Vector3).normalized()
	sun.look_at_from_position(Vector3.ZERO, sd, Vector3.UP if absf(sd.y) < 0.99 else Vector3.BACK)
	sun.shadow_enabled = quality >= 3
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if quality == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 32.0 if quality == 2 else 50.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 0.0
	add_child(sun)

func _sky() -> void:
	sky = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 800.0
	sm.height = 1600.0
	sm.radial_segments = 24
	sm.rings = 12
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky.gdshader")
	mat.set_shader_parameter("top_color", wdef.sky_top)
	mat.set_shader_parameter("horizon_color", wdef.sky_horizon)
	mat.set_shader_parameter("bottom_color", wdef.sky_bottom)
	mat.set_shader_parameter("sun_color", wdef.sun)
	mat.set_shader_parameter("sun_dir", -(wdef.sun_dir as Vector3).normalized())
	mat.set_shader_parameter("cloud_amount", wdef.clouds)
	mat.set_shader_parameter("stars", wdef.stars)
	mat.set_shader_parameter("aurora", wdef.aurora)
	var noise := NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.012
	fn.fractal_octaves = 4
	noise.noise = fn
	mat.set_shader_parameter("cloud_noise", noise)
	sm.material = mat
	sky.mesh = sm
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.extra_cull_margin = 2000.0
	add_child(sky)
	far = MeshInstance3D.new()
	far.mesh = kit.meshes.far
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.extra_cull_margin = 500.0
	add_child(far)
	if kit.meshes.has("kites"):
		var kites := MeshInstance3D.new()
		kites.name = "Kites"
		kites.mesh = kit.meshes.kites
		kites.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kites.extra_cull_margin = 300.0
		far.add_child(kites)
	sea = MeshInstance3D.new()
	sea.mesh = kit.meshes.sea
	sea.position.y = -34.0
	sea.extra_cull_margin = 400.0
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

# ------------------------------------------------------------------ per frame

func update(sim: RunSim, dt: float, state: Dictionary) -> void:
	track.position.z = sim.dp
	_update_segments(sim.dp, state.get("home", false))
	_update_obstacles(sim, dt)
	_update_coins(sim)
	_update_pickups(sim, dt)
	_update_puddles(sim)
	_update_festival(sim.dp)
	_update_player(sim, dt, state)
	_update_kite(sim, dt)
	_update_load(sim, dt, state)
	_update_flyers(sim, dt)
	_update_camera(sim, dt, state)
	fx.update(sim, dt)
	_lightning(dt)

func _update_segments(dp: float, home: bool) -> void:
	var first := int(floor((dp - (60.0 if home else 30.0)) / SEG))
	# the curved world hides the track beyond ~110 m: nothing past VISIBLE_AHEAD is drawn
	var last := int(floor((dp + VISIBLE_AHEAD) / SEG))
	for k: int in _decks.keys():
		if k < first or k > last:
			var n: Node3D = _decks[k]
			n.visible = false
			_deck_pool.append(n)
			_decks.erase(k)
	for k in range(first, last + 1):
		if _decks.has(k):
			_set_lod(_decks[k], k, dp)
			continue
		var n: Node3D = _deck_pool.pop_back() if not _deck_pool.is_empty() else _new_segment()
		n.visible = true
		n.position.z = -k * SEG
		n.set_meta("lod", -1)
		_decks[k] = n
		_set_lod(n, k, dp)

## Full detail for the segments near the player, light versions further ahead (same layout).
func _set_lod(n: Node3D, k: int, dp: float) -> void:
	var lod := 1 if k * SEG - dp > LOD_DISTANCE else 0
	if int(n.get_meta("lod", -1)) == lod and int(n.get_meta("seg", -99999)) == k:
		return
	n.set_meta("lod", lod)
	n.set_meta("seg", k)
	var h := hash(k * 7919 + world)
	var decks: Array = kit.decks if lod == 0 or kit.decks_lod.is_empty() else kit.decks_lod
	var lefts: Array = kit.side_left if lod == 0 or kit.side_left_lod.is_empty() else kit.side_left_lod
	var rights: Array = kit.side_right if lod == 0 or kit.side_right_lod.is_empty() else kit.side_right_lod
	(n.get_child(0) as MeshInstance3D).mesh = decks[(h / 3) % decks.size()]
	(n.get_child(1) as MeshInstance3D).mesh = lefts[h % lefts.size()]
	(n.get_child(2) as MeshInstance3D).mesh = rights[(h / 7) % rights.size()]

func _new_segment() -> Node3D:
	var n := Node3D.new()
	track.add_child(n)
	var deck := MeshInstance3D.new()
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck.extra_cull_margin = 6.0
	n.add_child(deck)
	for i in 2:
		var s := MeshInstance3D.new()
		s.extra_cull_margin = 8.0
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(s)
	return n

func _take(key: String) -> Node3D:
	var pool: Array = _pools.get(key, [])
	if not pool.is_empty():
		var n: Node3D = pool.pop_back()
		n.visible = true
		return n
	var node := Node3D.new()
	node.set_meta("key", key)
	track.add_child(node)
	if key.begins_with("pod"):
		for i in 5:
			var mi := MeshInstance3D.new()
			mi.mesh = kit.meshes[key.split(":")[1]]
			node.add_child(mi)
		var lights := MeshInstance3D.new()
		lights.mesh = kit.meshes.pod_lights
		lights.name = "Lights"
		node.add_child(lights)
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = kit.meshes[key]
		node.add_child(mi)
		if key.begins_with("drop"):
			var bub := MeshInstance3D.new()
			bub.name = "Bubble"
			bub.mesh = kit.meshes.drop_bubble
			bub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(bub)
			var mat := MeshInstance3D.new()
			mat.name = "Mat"
			mat.mesh = kit.meshes.drop_mat
			mat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mat)
	var sh := MeshInstance3D.new()
	sh.name = "Shadow"
	sh.mesh = kit.meshes.shadow
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh.position.y = 0.06
	node.add_child(sh)
	return node

func _give(n: Node3D) -> void:
	n.visible = false
	var key: String = n.get_meta("key")
	if not _pools.has(key):
		_pools[key] = []
	(_pools[key] as Array).append(n)

func _mesh_key(o: TrackGen.Obst) -> String:
	match o.kind:
		"J":
			return "fence"
		"R":
			return "bar"
		"E":
			return "gate"
		"X":
			return "stack_%d" % (o.variant % 3)
		"K":
			return "hz_low"
		"H":
			return "hz_high"
		"Z":
			return "hz_block"
		"ramp":
			return "ramp"
		"P":
			return "pod:scaf_%d" % (o.variant % 2)
		"M":
			return "pod:rick_%d" % (o.variant % 2)
	return "fence"

func _update_obstacles(sim: RunSim, dt: float) -> void:
	var live := {}
	for o: TrackGen.Obst in sim.active:
		if o.smashed:
			if _obst.has(o.id):
				fx.burst(Vector3(Tuning.lane_x(o.lane), 1.0, 0.0) + Vector3(0, 0, sim.dp - o.near(sim.dp)), wdef.accent, 18)
				_give(_obst[o.id])
				_obst.erase(o.id)
			continue
		live[o.id] = true
		var n: Node3D = _obst.get(o.id)
		if n == null:
			n = _take(_mesh_key(o))
			_obst[o.id] = n
			_layout(n, o, sim.dp)
		if o.moving:
			n.position.z = -o.near(sim.dp)
		n.visible = o.near(sim.dp) - sim.dp < VISIBLE_AHEAD
		_animate_hazard(n, o, sim)
		if o.kind == "Z":
			_animate_cow(n, o, sim)
		elif o.ramp and o.id == _sling_id:
			_sling_t += dt
			var child: Node3D = n.get_child(0)
			child.scale.y = 1.0 - 0.6 * sin(clampf(_sling_t / 0.25, 0.0, 1.0) * PI)
	for id: int in _obst.keys():
		if not live.has(id):
			_give(_obst[id])
			_obst.erase(id)

func _layout(n: Node3D, o: TrackGen.Obst, dp: float) -> void:
	n.position = Vector3(Tuning.lane_x(o.lane), 0.0, 0.0)
	n.rotation = Vector3.ZERO
	n.scale = Vector3.ONE
	match o.kind:
		"P", "M":
			n.position.z = -o.near(dp)
			var length := o.length if o.moving else (o.d1 - o.d0)
			var cars := clampi(int(round(length / 10.5)), 1, 5)
			var car_len := length / cars
			for i in 5:
				var mi: Node3D = n.get_child(i)
				mi.visible = i < cars
				mi.position = Vector3(0, 0, -i * car_len)
				mi.scale = Vector3(1, 1, car_len / 10.0)
			var lights: Node3D = n.get_node("Lights")
			lights.visible = o.moving
			var sh: Node3D = n.get_node("Shadow")
			sh.position = Vector3(0, 0.06, -length * 0.5)
			sh.scale = Vector3(1.55, 1, length / 1.4)
		"ramp":
			n.position.z = -o.d0
			n.scale = Vector3(1, 1, (o.d1 - o.d0) / 10.0)
			(n.get_node("Shadow") as Node3D).visible = false
		_:
			n.position.z = -(o.d0 + o.d1) * 0.5
			var sh2: Node3D = n.get_node("Shadow")
			sh2.visible = true
			sh2.position = Vector3(0, 0.06, 0)
			var deep := o.d1 - o.d0
			sh2.scale = Vector3(1.5, 1, maxf(0.55, deep / 1.3))

func _animate_hazard(n: Node3D, o: TrackGen.Obst, sim: RunSim) -> void:
	if o.kind != "K" and o.kind != "H" and o.kind != "Z":
		return
	var child: Node3D = n.get_child(0)
	var dist := o.d0 - sim.dp
	match world:
		0:
			if o.kind == "H":
				# crane crate swings along the track; at its lowest point when the player arrives
				var ph := dist / maxf(sim.v, 1.0) * 2.2
				child.rotation.x = sin(ph) * 0.45 * clampf(dist / 25.0, 0.0, 1.0)
		1:
			if o.kind == "K":
				# fruit cart rolls in from the neighbouring lane, settling 1.5 s before you arrive
				var lead := clampf((dist / maxf(sim.v, 1.0) - 1.5) / 1.2, 0.0, 1.0)
				var from_side := -1.0 if o.lane == 2 else 1.0
				child.position.x = from_side * Tuning.LANE_W * lead
		3:
			if o.kind == "K":
				child.rotation.x -= get_process_delta_time() * 6.0

## Wandering cow (G5): ambles in from the neighbouring lane, settled two rows before the courier meets it.
func _animate_cow(n: Node3D, o: TrackGen.Obst, sim: RunSim) -> void:
	var child: Node3D = n.get_child(0)
	var t := Time.get_ticks_msec() * 0.001
	if o.drift < 0:
		child.position.x = 0.0
		child.rotation.y = sin(t * 0.7 + o.phase * 6.0) * 0.25
		return
	var u := clampf((sim.dp - (o.drift_end - 26.0)) / 26.0, 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u)
	var dir := signf(float(o.lane - o.drift))
	child.position.x = (Tuning.lane_x(o.drift) - Tuning.lane_x(o.lane)) * (1.0 - e)
	# walking sideways while it moves, then turns to look at the courier
	child.rotation.y = dir * (PI * 0.5) * sin(e * PI) * 0.9 if u < 1.0 else sin(t * 0.7 + o.phase * 6.0) * 0.25

func _update_coins(sim: RunSim) -> void:
	var lo := sim.coin_lo
	var hi := sim.coin_hi
	var sig := Vector3i(lo, hi, sim.coins)
	if sig != _coin_sig:
		_coin_sig = sig
		var mm := coins_mm.multimesh
		var n := 0
		var cs := sim.gen.coins
		for i in range(lo, hi):
			if i < sim.taken.size() and sim.taken[i] != 0:
				continue
			if cs[i].z > sim.dp + COINS_AHEAD:
				break
			if n >= mm.instance_count:
				break
			var c := cs[i]
			mm.set_instance_transform(n, Transform3D(Basis(), Vector3(c.x, c.y, -c.z)))
			n += 1
		mm.visible_instance_count = n
	if sim.air_coins.size() > 0:
		var asig := Vector2i(sim.air_coins.size(), sim.coins)
		if asig != _air_sig:
			_air_sig = asig
			var amm := air_mm.multimesh
			var m := 0
			for j in sim.air_coins.size():
				if j < sim.air_taken.size() and sim.air_taken[j] != 0:
					continue
				var av := sim.air_coins[j]
				if av.z < sim.dp - 5.0 or av.z > sim.dp + Tuning.DRAW_AHEAD:
					continue
				if m >= amm.instance_count:
					break
				amm.set_instance_transform(m, Transform3D(Basis(), Vector3(av.x, av.y, -av.z)))
				m += 1
			amm.visible_instance_count = m

func _update_pickups(sim: RunSim, dt: float) -> void:
	var live := {}
	var t := Time.get_ticks_msec() * 0.001
	for pk: TrackGen.Pickup in sim.live_pickups:
		if pk.taken and not (pk.kind == "drop" and pk.d > sim.dp - 10.0 and _pick.has(pk)):
			if _pick.has(pk):
				_give(_pick[pk])
				_pick.erase(pk)
			continue
		live[pk] = true
		var n: Node3D = _pick.get(pk)
		if n == null:
			n = _take(pk.kind if pk.kind != "drop" else "drop_%d" % (int(pk.d) % 3))
			_pick[pk] = n
			n.position = Vector3(Tuning.lane_x(pk.lane), pk.y, -pk.d)
			n.rotation = Vector3.ZERO
			if pk.kind == "drop":
				# on the kerb in front of their stall (under the awning the chase camera could not see them),
				# turned towards the street; the order bubble floats over the gutter
				var sx := -1.0 if pk.lane == 0 else 1.0
				n.position = Vector3(sx * 3.95, 0.0, -pk.d)
				n.set_meta("state", "wait")
				n.set_meta("st", 0.0)
				n.set_meta("side", sx)
				(n.get_node("Bubble") as Node3D).visible = true
				var body: Node3D = n.get_child(0)
				body.scale = Vector3.ONE * 1.25
				body.position = Vector3.ZERO
				body.rotation = Vector3(0, -sx * 0.9, 0)
				var mat: Node3D = n.get_node("Mat")
				mat.position = Vector3(-sx * (3.95 - Tuning.LANE_W), 0.0, 0.0)
				mat.visible = true
		if pk.kind == "drop":
			_animate_customer(n, dt, t, pk)
			continue
		if pk.kind != "boost" and pk.kind != "pad":
			n.rotation.y = t * 2.4
			n.position.y = pk.y + sin(t * 3.0 + pk.d) * 0.12
	for pk: TrackGen.Pickup in _pick.keys():
		if not live.has(pk):
			_give(_pick[pk])
			_pick.erase(pk)

func _animate_customer(n: Node3D, dt: float, t: float, pk: TrackGen.Pickup) -> void:
	var body: Node3D = n.get_child(0)
	var bubble: Node3D = n.get_node("Bubble")
	var st: String = n.get_meta("state", "wait")
	var k: float = float(n.get_meta("st", 0.0)) + dt
	n.set_meta("st", k)
	var sx: float = n.get_meta("side", 1.0)
	match st:
		"wait":
			bubble.visible = true
			bubble.position = Vector3(-sx * 0.8, 3.1 + sin(t * 4.0 + pk.d) * 0.08, 0.0)
			bubble.scale = Vector3.ONE * (1.5 + 0.1 * sin(t * 6.0))
			body.rotation.z = sin(t * 5.0 + pk.d) * 0.06
		"happy":
			bubble.visible = false
			(n.get_node("Mat") as Node3D).visible = false
			body.position.y = absf(sin(k * 9.0)) * 0.35 * maxf(0.0, 1.0 - k)
			body.rotation.z = sin(k * 14.0) * 0.12 * maxf(0.0, 1.0 - k)
		_:
			bubble.visible = false
			(n.get_node("Mat") as Node3D).visible = false
			body.rotation.x = lerpf(body.rotation.x, 0.25, clampf(dt * 4.0, 0.0, 1.0))

func _customer_node(e: Dictionary) -> Node3D:
	for pk: TrackGen.Pickup in _pick.keys():
		if pk.kind == "drop" and absf(pk.d - float(e.get("d", -1.0))) < 0.01:
			return _pick[pk]
	return null

## Doorstep Drop result for the customer (missed or arrived empty-handed: they shrug and the bubble goes).
func customer_react(e: Dictionary, ok: bool) -> void:
	var n := _customer_node(e)
	if n == null:
		return
	n.set_meta("state", "happy" if ok else "sad")
	n.set_meta("st", 0.0)

## The courier tosses the top parcel of the stack to the customer.
func toss(e: Dictionary) -> void:
	var n := _customer_node(e)
	var from := _stack_top()
	for f: Dictionary in _flyers:
		if f.life <= 0.0:
			f.life = 0.4
			f.t = 0.0
			f.from = from
			f.target = n
			f.spin = Vector3(randf_range(-6, 6), randf_range(-8, 8), randf_range(-6, 6))
			(f.mi as Node3D).visible = true
			(f.mi as Node3D).global_position = from
			break
	if n == null:
		return
	n.set_meta("state", "toss")
	n.set_meta("st", 0.0)

## Parcels falling off the stack (stumble) or bursting (cushioned crash / game over).
func spill(count: int, burst: bool) -> void:
	var from := _stack_top()
	var shown := mini(count, 8)
	for f: Dictionary in _flyers:
		if shown <= 0:
			break
		if f.life > 0.0:
			continue
		shown -= 1
		f.life = 1.3
		f.t = 0.0
		f.target = null
		var sp := 4.5 if burst else 2.5
		f.vel = Vector3(randf_range(-sp, sp), randf_range(3.0, 6.5), randf_range(1.0, 4.0))
		f.spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		(f.mi as Node3D).visible = true
		(f.mi as Node3D).global_position = from + Vector3(0, -0.2 * shown, 0)
	if burst:
		fx.burst(from, Color("e8a040"), 22)

## Tarp sling under the courier dips as it throws them up.
func bounce_sling() -> void:
	_sling_id = -1
	var best := 99.0
	for id: int in _obst.keys():
		var nd: Node3D = _obst[id]
		if nd.get_meta("key", "") == "ramp" and absf(nd.global_position.x - player.global_position.x) < 1.3:
			var dz := absf(nd.global_position.z)
			if dz < best:
				best = dz
				_sling_id = id
	_sling_t = 0.0

func _stack_top() -> Vector3:
	if load_base == null or not load_base.visible:
		return player.global_position + Vector3(0, 2.2, 0)
	return load_base.global_transform * Vector3(0, Kit.LOAD_H * clampi(_load_count, 1, 4), 0)

func _update_load(sim: RunSim, dt: float, state: Dictionary) -> void:
	var n := clampi(sim.stack, 0, 8)
	if not sim.alive or (state.get("home", false) and home_frame == "crew"):
		n = 0
	# at most four parcels high (a taller head-load hid the lane ahead on the phone); parcels 5-8 make a second
	# column beside the first, like a porter's double load
	if n != _load_count:
		_load_count = n
		load_base.mesh = kit.meshes["load_%d" % mini(n, 4)] if n > 0 else null
		load_top.mesh = kit.meshes["load_%d" % (n - 4)] if n > 4 else null
		load_top.visible = n > 4
	load_base.visible = n > 0 and player.visible
	if n == 0:
		return
	# the stack sways against lane changes like a real head-load, and settles with a little wobble
	var vx := (sim.x - _load_prev_x) / maxf(dt, 0.001)
	_load_prev_x = sim.x
	var target := clampf(-vx * 0.045, -0.38, 0.38) + sin(sim.time * 3.1) * 0.03 * clampf(sim.v / 20.0, 0.0, 1.0)
	_load_lean_v += ((target - _load_lean) * 120.0 - _load_lean_v * 10.0) * dt
	_load_lean = clampf(_load_lean + _load_lean_v * dt, -0.5, 0.5)
	_hug = move_toward(_hug, 1.0 if sim.is_rolling() else 0.0, dt * 9.0)
	var top := player.head_top()
	var sc := top.basis.get_scale()
	var hb := Basis(top.basis.get_rotation_quaternion())
	var b := Basis().slerp(hb, 0.35) * Basis(Vector3.BACK, _load_lean * 0.6)
	var origin := top.origin
	if _hug > 0.0:
		# rolling: the courier hugs the parcels to the chest
		origin = origin.lerp(player.global_position + Vector3(0, 0.35, -0.5) * player.base_scale, _hug)
		b = b.slerp(Basis(), _hug)
	var basis := b * Basis.from_scale(sc * 1.1)
	if n > 4:
		origin -= basis.x * 0.25
	load_base.global_transform = Transform3D(basis, origin)
	load_top.position = Vector3(0.5, 0.0, 0.02)
	load_top.rotation = Vector3(0, 0.15, _load_lean * 0.4)

func _update_flyers(sim: RunSim, dt: float) -> void:
	for f: Dictionary in _flyers:
		if f.life <= 0.0:
			continue
		var mi: Node3D = f.mi
		f.life -= dt
		f.t += dt
		mi.rotation += (f.spin as Vector3) * dt
		var tgt: Node3D = f.target
		if tgt != null and is_instance_valid(tgt):
			var u := clampf(float(f.t) / 0.34, 0.0, 1.0)
			var to := tgt.global_position + Vector3(0, 1.5, 0)
			mi.global_position = (f.from as Vector3).lerp(to, u) + Vector3(0, 1.1 * 4.0 * u * (1.0 - u), 0)
			if u >= 1.0:
				f.life = 0.0
				fx.burst(to, Color("ffd23f"), 14)
				tgt.set_meta("state", "happy")
				tgt.set_meta("st", 0.0)
		elif f.target != null:
			f.life = 0.0
		else:
			f.vel = (f.vel as Vector3) + Vector3(0, -18.0, 0) * dt
			# left behind: the world keeps flowing past the courier
			mi.global_position += ((f.vel as Vector3) + Vector3(0, 0, sim.v * 0.8)) * dt
		if f.life <= 0.0:
			mi.visible = false

func _update_player(sim: RunSim, dt: float, state: Dictionary) -> void:
	player.position = Vector3(sim.x if player.demo_t < 0.0 else player.position.x, sim.y, 0.0)
	var gy := sim.ground_at(sim.x, sim.dp, sim.y + 0.1)
	var hgt := maxf(0.0, sim.y - gy)
	player_shadow.position = Vector3(sim.x, gy + 0.05, 0.05)
	var ss := clampf(1.0 - hgt * 0.18, 0.45, 1.0)
	player_shadow.scale = Vector3(ss, 1, ss) * 0.85
	player_shadow.visible = not sim.gliding() or hgt < 3.0
	var mode := "idle"
	if state.get("home", false):
		mode = "idle"
	elif not sim.alive:
		mode = "crash"
	elif sim.gliding():
		mode = "glide"
	elif sim.is_rolling():
		mode = "roll"
	elif not sim.grounded:
		mode = "dive" if sim.fast_fall else "jump"
	elif sim.stumble_t > 6.8:
		mode = "stumble"
	elif sim.running:
		mode = "run"
	var lane_dir := 0
	if sim.lane_t < 1.0:
		lane_dir = signi(sim.lane - sim.lane_from)
	var face := (-0.5 + stage_yaw) if state.get("home", false) else 0.0
	if not state.get("home", false) and sim.lane_t < 1.0:
		face -= float(lane_dir) * 0.22 * sin(sim.lane_t * PI)     # turn into the lane change, then straighten
	player.rotation.y = lerp_angle(player.rotation.y, face, clampf(dt * 10.0, 0.0, 1.0))
	var roll_u := 1.0 - sim.roll_left / maxf(sim.roll_total, 0.01)
	if not state.get("postcard", false):
		player.animate(dt, {mode = mode, speed = sim.v, lane_dir = lane_dir, vy = sim.vy, roll = roll_u, powers = sim.powers.keys()})
	# blinking while invulnerable
	player.visible = not sim.alive or sim.invuln <= 0.0 or sim.gliding() or fmod(sim.time, 0.16) < 0.11

var _flash := 0.0
var _next_flash := 6.0

func _lightning(dt: float) -> void:
	if not wdef.get("lightning", false):
		return
	_next_flash -= dt
	if _next_flash <= 0.0:
		_flash = 1.0
		_next_flash = randf_range(5.0, 11.0)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - dt * 3.5)
		var f := _flash * (0.6 + 0.4 * sin(_flash * 40.0))
		env.environment.ambient_light_energy = float(wdef.ambient_energy) + f * 1.6
		(sky.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("horizon_color", (wdef.sky_horizon as Color).lerp(Color(0.85, 0.9, 1.0), f * 0.7))
		if _flash == 0.0:
			env.environment.ambient_light_energy = wdef.ambient_energy

var shake_enabled := true

func set_fog_scale(f: float) -> void:
	if env == null:
		return
	env.environment.fog_depth_begin = float(wdef.fog_begin) * f
	env.environment.fog_depth_end = float(wdef.fog_end) * f

func shake(amount: float) -> void:
	if shake_enabled:
		_shake = maxf(_shake, amount)

## Jump the camera straight to its home position (no swoop from wherever it was).
func snap_home_camera() -> void:
	_cam_pos = Vector3(0.0, 2.0, -6.0)
	_cam_look = Vector3(0.0, 1.4, 0.0)

func _update_camera(sim: RunSim, dt: float, state: Dictionary) -> void:
	var tpos: Vector3
	var tlook: Vector3
	var tfov: float
	var k := clampf(dt * 5.0, 0.0, 1.0)
	if cam_mode == "home":
		_home_angle += dt * 0.12
		var a := sin(_home_angle) * 0.16 + 0.38
		match home_frame:
			"crew":
				# courier big and centred, above the card strip
				tpos = Vector3(sim.x + sin(a) * 4.6, 1.05, -cos(a) * 4.6)
				tlook = Vector3(sim.x, 0.55, 0.0)
				tfov = 48.0
			"onboard":
				# courier in the upper half, above the onboarding card
				tpos = Vector3(sim.x + sin(a) * 6.0, 1.2, -cos(a) * 6.0)
				tlook = Vector3(sim.x, 0.05, 0.0)
				tfov = 52.0
			_:
				tpos = Vector3(sim.x + sin(a) * 6.4, 1.6, -cos(a) * 6.4)
				tlook = Vector3(sim.x + 0.3, 1.45, 0.0)
				tfov = 52.0
		k = clampf(dt * 3.0, 0.0, 1.0)
	elif cam_mode == "postcard":
		# start in front of the courier, three-quarter view; the player drags to orbit
		var a := PI - 0.55 + postcard_yaw
		var r := 4.4
		var c := player.position + Vector3(0, 1.15, 0)
		tpos = c + Vector3(sin(a) * r * cos(postcard_pitch), 0.35 + sin(postcard_pitch) * r, cos(a) * r * cos(postcard_pitch))
		tlook = c
		tfov = 48.0
		k = clampf(dt * 6.0, 0.0, 1.0)
	elif cam_mode == "dead":
		# in front of the courier, looking back: their surprised face as the parcels go flying
		# always from the street side: the stall fronts at the edges would block the view from the outer lanes
		var side := 2.3 if sim.x <= 0.5 else -2.3
		tpos = Vector3(sim.x + side, 1.9, -4.4)
		tlook = Vector3(sim.x, 1.15, 0.9)
		tfov = 50.0
		k = clampf(dt * 2.5, 0.0, 1.0)
	else:
		var speed_u := clampf((sim.v - 11.0) / 19.0, 0.0, 1.0)
		# while kite-gliding the camera rises with the courier so the kite above stays in frame
		var gy := maxf(0.0, sim.y) * (0.95 if sim.gliding() else 0.55)
		# higher and tilted further down than v1: the vanishing point sits ~38% from the top and the courier
		# takes ~24% of the screen height, so more of the track ahead is readable (research/REFERENCE_TEARDOWN.md)
		tpos = Vector3(sim.x * 0.7, 4.05 + gy, 6.7 - speed_u * 0.5)
		tlook = Vector3(sim.x * 0.5, 0.35 + gy * 0.8, -10.0)
		tfov = lerpf(60.0, 70.0, speed_u) + (6.0 if sim.powers.has("dash") or sim.comet > 0.0 else 0.0)
		k = clampf(dt * (2.2 if cam_mode == "intro" else 9.0), 0.0, 1.0)
	_cam_pos = _cam_pos.lerp(tpos, k)
	_cam_look = _cam_look.lerp(tlook, k)
	_cam_fov = lerpf(_cam_fov, tfov, clampf(dt * 3.0, 0.0, 1.0))
	var sh := Vector3.ZERO
	if _shake > 0.0:
		sh = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.25
		_shake = maxf(0.0, _shake - dt * 2.5)
	cam.position = _cam_pos + sh
	cam.look_at(_cam_look + sh * 0.5, Vector3.UP)
	if cam_mode == "chase" and sim.lane_t < 1.0:
		cam.rotation.z += float(signi(sim.lane - sim.lane_from)) * -0.025 * sin(sim.lane_t * PI)
	cam.fov = _cam_fov
	sky.position = cam.global_position
	far.position = Vector3(cam.global_position.x * 0.9, 0.0, cam.global_position.z)
	sea.position = Vector3(cam.global_position.x, -34.0, cam.global_position.z - 200.0)
	RenderingServer.global_shader_parameter_set("curve_origin", cam.global_position)
