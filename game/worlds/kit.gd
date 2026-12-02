class_name Kit
extends RefCounted
## Every mesh and material one world needs (docs/MASTER_GAME_PLAN.md §9.2), built in code from the world's style,
## baked once to res://baked/kit_<world>.res by tools/godot/bake.sh (loading a baked kit takes milliseconds).
##
## Monsoon Market playground per 40 m segment: a maglev viaduct (lane channels, glowing guide rails, railings, lantern
## strings and marigold garlands, toran arches, pillars to the river far below) and, on each side, floating islands
## carrying bazaar buildings (arches, jharokha balconies, domes, chhatris, water tanks, awnings, shop signs, laundry
## lines), chai stalls, parasols and trees. Far away: a skyline of domes and spires above the clouds.

const SEG_LEN := 40.0
const SIDE_VARIANTS := 6
const DECK_VARIANTS := 2

var world := 0
var w: Dictionary
var rng := RandomNumberGenerator.new()

var mat_toy: ShaderMaterial
var mat_glass: ShaderMaterial
var mat_glow: ShaderMaterial
var mat_glow_pulse: ShaderMaterial
var mat_coin: ShaderMaterial
var mat_char: ShaderMaterial
var mat_shadow: StandardMaterial3D
var mat_far: ShaderMaterial
var mat_deck: ShaderMaterial

var meshes := {}                 # name -> Mesh
var side_left: Array = []
var side_right: Array = []
var decks: Array = []
var side_left_lod: Array = []    # light versions for segments far ahead (same layout, no small details)
var side_right_lod: Array = []
var decks_lod: Array = []
var _lod: MeshKit = null         # set while building a side: major shapes are also added here
var _lod_glow: MeshKit = null

static var _cache := {}

static func get_kit(world_id: int) -> Kit:
	if _cache.has(world_id):
		return _cache[world_id]
	var k := Kit.new(world_id, true)
	_cache[world_id] = k
	return k

func _init(world_id: int, allow_baked := true) -> void:
	world = world_id
	w = Worlds.def(world_id)
	rng.seed = 777 + world_id * 31
	if allow_baked and _load_baked():
		return
	_materials()
	_build()

# ------------------------------------------------------------------ baking

func baked_path() -> String:
	return "res://baked/kit_%s.res" % Worlds.id_of(world)

func _load_baked() -> bool:
	var p := baked_path()
	if not ResourceLoader.exists(p):
		return false
	var data: KitData = load(p)
	if data == null:
		return false
	meshes = data.meshes
	side_left = data.side_left
	side_right = data.side_right
	decks = data.decks
	side_left_lod = data.side_left_lod
	side_right_lod = data.side_right_lod
	decks_lod = data.decks_lod
	mat_toy = data.mats.toy
	mat_glass = data.mats.glass
	mat_glow = data.mats.glow
	mat_glow_pulse = data.mats.glow_pulse
	mat_coin = data.mats.coin
	mat_char = data.mats.char
	mat_shadow = data.mats.shadow
	mat_far = data.mats.far
	mat_deck = data.mats.deck
	return true

func to_data() -> KitData:
	var d := KitData.new()
	d.meshes = meshes
	d.side_left = side_left
	d.side_right = side_right
	d.decks = decks
	d.side_left_lod = side_left_lod
	d.side_right_lod = side_right_lod
	d.decks_lod = decks_lod
	d.mats = {toy = mat_toy, glass = mat_glass, glow = mat_glow, glow_pulse = mat_glow_pulse, coin = mat_coin, char = mat_char, shadow = mat_shadow, far = mat_far, deck = mat_deck}
	return d

# ------------------------------------------------------------------ materials

func _materials() -> void:
	var toy: Shader = load("res://shaders/toy.gdshader")
	var glow: Shader = load("res://shaders/glow.gdshader")
	mat_toy = ShaderMaterial.new()
	mat_toy.shader = toy
	mat_toy.set_shader_parameter("gradient", 0.28)
	mat_toy.set_shader_parameter("rim_amount", 0.22)
	var wet: float = w.get("wet", 0.0)
	mat_deck = ShaderMaterial.new()
	mat_deck.shader = toy
	mat_deck.set_shader_parameter("gradient", 0.0)
	mat_deck.set_shader_parameter("rim_amount", 0.1)
	mat_deck.set_shader_parameter("roughness_value", lerpf(0.8, 0.22, wet))
	mat_deck.set_shader_parameter("specular_value", lerpf(0.3, 0.85, wet))
	mat_glass = ShaderMaterial.new()
	mat_glass.shader = toy
	mat_glass.set_shader_parameter("roughness_value", 0.12)
	mat_glass.set_shader_parameter("specular_value", 0.9)
	mat_glass.set_shader_parameter("rim_amount", 0.5)
	mat_glass.set_shader_parameter("gradient", 0.1)
	mat_char = ShaderMaterial.new()
	mat_char.shader = toy
	mat_char.set_shader_parameter("roughness_value", 0.36)
	mat_char.set_shader_parameter("specular_value", 0.55)
	mat_char.set_shader_parameter("rim_amount", 0.6)
	mat_char.set_shader_parameter("rim_tint", 0.25)
	mat_char.set_shader_parameter("gradient", 0.0)
	mat_char.set_shader_parameter("ao_strength", 0.6)
	mat_glow = ShaderMaterial.new()
	mat_glow.shader = glow
	mat_glow.set_shader_parameter("energy", 1.9)
	mat_glow_pulse = ShaderMaterial.new()
	mat_glow_pulse.shader = glow
	mat_glow_pulse.set_shader_parameter("energy", 2.0)
	mat_glow_pulse.set_shader_parameter("pulse", 0.45)
	mat_glow_pulse.set_shader_parameter("pulse_speed", 5.0)
	mat_coin = ShaderMaterial.new()
	mat_coin.shader = load("res://shaders/coin.gdshader")
	mat_shadow = StandardMaterial3D.new()
	mat_shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_shadow.albedo_color = Color(0.02, 0.02, 0.08, 0.42)
	mat_shadow.albedo_texture = _blob_texture()
	mat_shadow.disable_receive_shadows = true
	mat_shadow.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat_far = ShaderMaterial.new()
	mat_far.shader = toy
	mat_far.set_shader_parameter("rim_amount", 0.0)
	mat_far.set_shader_parameter("curve_scale", 0.0)
	mat_far.set_shader_parameter("gradient", 0.4)
	mat_far.set_shader_parameter("gradient_height", 60.0)
	mat_far.set_shader_parameter("specular_value", 0.0)

func _blob_texture() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	return ImageTexture.create_from_image(img)

func _finish(mk_body: MeshKit, mk_glass: MeshKit = null, mk_glow: MeshKit = null, glow_mat: Material = null) -> ArrayMesh:
	var m := ArrayMesh.new()
	_commit(mk_body, m, mat_toy)
	if mk_glass != null:
		_commit(mk_glass, m, mat_glass)
	if mk_glow != null:
		_commit(mk_glow, m, glow_mat if glow_mat != null else mat_glow)
	return m

func _commit(mk: MeshKit, m: ArrayMesh, mat: Material) -> void:
	if mk.count == 0:
		return
	var before := m.get_surface_count()
	mk.commit(m)
	if m.get_surface_count() > before:
		m.surface_set_material(m.get_surface_count() - 1, mat)

## Builds a mesh from up to three passes: body (toy material), glass and glow.
func _make(body: Callable, glass := Callable(), glow := Callable(), glow_mat: Material = null) -> ArrayMesh:
	var mb := MeshKit.new()
	body.call(mb)
	var mg: MeshKit = null
	var ml: MeshKit = null
	if glass.is_valid():
		mg = MeshKit.new()
		glass.call(mg)
	if glow.is_valid():
		ml = MeshKit.new()
		ml.ao_bottom = 1.0
		glow.call(ml)
	return _finish(mb, mg, ml, glow_mat)

# ------------------------------------------------------------------ the build

func _build() -> void:
	for v in DECK_VARIANTS:
		decks.append(_build_deck(v))
		decks_lod.append(_build_deck_lod(v))
	_build_pods()
	_build_obstacles()
	_build_hazards()
	_build_pickups()
	for v in SIDE_VARIANTS:
		for side: float in [-1.0, 1.0]:
			_lod = MeshKit.new()
			_lod_glow = MeshKit.new()
			_lod_glow.ao_bottom = 1.0
			var full := _build_side(side, v)
			var light := ArrayMesh.new()
			_commit(_lod, light, mat_toy)
			_commit(_lod_glow, light, mat_glow)
			_lod = null
			_lod_glow = null
			if side < 0.0:
				side_left.append(full)
				side_left_lod.append(light)
			else:
				side_right.append(full)
				side_right_lod.append(light)
	_build_far()
	var sq := QuadMesh.new()
	sq.size = Vector2(1.6, 1.6)
	sq.orientation = PlaneMesh.FACE_Y
	sq.material = mat_shadow
	meshes.shadow = sq

func _c(key: String) -> Color:
	return w.get(key, Color.WHITE)

func _pick(arr: Array) -> Color:
	return arr[rng.randi() % arr.size()]

## Deck/rail geometry goes through the wet deck material; everything else on the segment uses the toy material.
func _finish_deck(deck_mk: MeshKit, body: MeshKit, glow: MeshKit) -> ArrayMesh:
	var m := ArrayMesh.new()
	_commit(deck_mk, m, mat_deck)
	_commit(body, m, mat_toy)
	_commit(glow, m, mat_glow)
	return m

# ------------------------------------------------------------------ Monsoon details

## A hanging string between two points with a sag, drawn as thin segments; returns the sample points.
func _rope(mk: MeshKit, a: Vector3, b: Vector3, sag: float, col: Color, n := 10) -> Array:
	var pts: Array = []
	for i in n + 1:
		var u := float(i) / n
		var p := a.lerp(b, u)
		p.y -= sag * 4.0 * u * (1.0 - u)
		pts.append(p)
	for i in n:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var mid := (p0 + p1) * 0.5
		var d := p1 - p0
		var basis := Basis.looking_at(d.normalized(), Vector3.UP) if absf(d.normalized().dot(Vector3.UP)) < 0.98 else Basis()
		mk.box(Vector3.ZERO, Vector3(0.035, 0.035, d.length() + 0.02), col, 0.0, Transform3D(basis, mid))
	return pts

## Paper lanterns hanging under a rope (glowing at night, coloured paper by day).
func _lanterns(body: MeshKit, glow: MeshKit, pts: Array, step: int, lit: float) -> void:
	var cols: Array = w.lantern_cols
	for i in range(step, pts.size() - 1, step):
		var p: Vector3 = pts[i]
		var col := _pick(cols)
		body.box(Vector3(p.x, p.y - 0.18, p.z), Vector3(0.03, 0.3, 0.03), Color("3b2a1a"), 0.0)
		var target: MeshKit = glow if rng.randf() < lit else body
		target.blob(Vector3(p.x, p.y - 0.55, p.z), Vector3(0.26, 0.34, 0.26), col, 8, 5)
		body.cylinder(Vector3(p.x, p.y - 0.2, p.z), 0.13, 0.08, Color("3b2a1a"), 6, false)
		body.cylinder(Vector3(p.x, p.y - 0.9, p.z), 0.12, 0.07, Color("3b2a1a"), 6, false)
		body.box(Vector3(p.x, p.y - 1.05, p.z), Vector3(0.03, 0.18, 0.03), Color("ffd23f"), 0.0)

## Marigold garland: a sagging chain of orange/yellow flower balls.
func _garland(mk: MeshKit, a: Vector3, b: Vector3, sag: float, n := 16) -> void:
	for i in n + 1:
		var u := float(i) / n
		var p := a.lerp(b, u)
		p.y -= sag * 4.0 * u * (1.0 - u)
		mk.blob(p, Vector3(0.12, 0.12, 0.12), Color("ff9a1a") if i % 2 == 0 else Color("ffd21a"), 5, 3)

## Ornate gateway (toran) over the whole track: two pillars, a scalloped arch, a little dome, garlands.
func _toran(body: MeshKit, glow: MeshKit, z: float) -> void:
	var col := _c("accent")
	var pil := _c("prop").darkened(0.2)
	for sx: float in [-1.0, 1.0]:
		body.box(Vector3(sx * 4.75, 4.4, z), Vector3(0.7, 8.8, 0.7), pil, 0.12)
		body.box(Vector3(sx * 4.75, 0.25, z), Vector3(1.1, 0.5, 1.1), pil.darkened(0.25), 0.1)
		body.box(Vector3(sx * 4.75, 8.95, z), Vector3(1.0, 0.3, 1.0), col, 0.08)
		body.blob(Vector3(sx * 4.75, 9.45, z), Vector3(0.45, 0.6, 0.45), _c("roof"), 10, 7)
		body.cylinder(Vector3(sx * 4.75, 10.15, z), 0.05, 0.5, col, 6)
	# arch: a band of boxes along a half-ellipse
	for k in 15:
		var a0 := PI * k / 15.0
		var a1 := PI * (k + 1) / 15.0
		var p0 := Vector3(cos(a0) * 4.75, 8.8 + sin(a0) * 2.2, z)
		var p1 := Vector3(cos(a1) * 4.75, 8.8 + sin(a1) * 2.2, z)
		var mid := (p0 + p1) * 0.5
		var d := p1 - p0
		var ang := atan2(d.y, d.x)
		body.box(Vector3.ZERO, Vector3(d.length() + 0.08, 0.5, 0.55), _c("prop") if k % 2 == 0 else col, 0.05, Transform3D(Basis(Vector3.BACK, ang), mid))
	body.blob(Vector3(0, 11.4, z), Vector3(1.0, 1.1, 1.0), _c("roof"), 12, 8)
	body.cylinder(Vector3(0, 12.6, z), 0.06, 0.7, col, 6)
	glow.blob(Vector3(0, 13.0, z), Vector3(0.12, 0.12, 0.12), Color("ffd27a"), 8, 5)
	_garland(body, Vector3(-4.4, 8.5, z + 0.35), Vector3(4.4, 8.5, z + 0.35), 0.8, 16)
	var pts := _rope(body, Vector3(-4.4, 8.4, z + 0.4), Vector3(4.4, 8.4, z + 0.4), 0.5, Color("3b2a1a"), 10)
	_lanterns(body, glow, pts, 3, maxf(0.4, float(w.lit)))

# ------------------------------------------------------------------ track deck

func _build_deck(variant: int) -> ArrayMesh:
	# v3 (docs/MASTER_PLAN_V3.md V1): a flagstone bazaar street with rainwater gutters, lined by stall fronts.
	# No rails, sleepers or railings.
	var deck := _c("deck")
	var edge := _c("deck_edge")
	var dark := deck.darkened(0.45)
	var dm := MeshKit.new()       # wet surfaces
	var body := MeshKit.new()
	var lights := MeshKit.new()
	lights.ao_bottom = 1.0
	var L := SEG_LEN
	var zc := -L * 0.5
	body.box(Vector3(0, -0.45, zc), Vector3(8.9, 0.9, L), deck.darkened(0.2), 0.18)
	body.box(Vector3(0, -1.25, zc), Vector3(7.6, 0.8, L), dark, 0.2)
	for sx: float in [-1.0, 1.0]:
		body.box(Vector3(sx * 4.38, -0.55, zc), Vector3(0.24, 0.7, L), edge, 0.08)
	# flagstones: two staggered columns per lane, each stone a slightly different tint
	for lane in 3:
		var x := Tuning.lane_x(lane)
		for col in 2:
			var cx := x + (col - 0.5) * 1.04
			var z := -0.05 - (0.85 if (col + lane) % 2 == 1 else 0.0)
			while z > -L + 0.3:
				var ln := minf(rng.randf_range(1.45, 1.95), z + L - 0.05)
				var tint := deck.lightened(rng.randf_range(0.0, 0.1)) if rng.randf() < 0.5 else deck.darkened(rng.randf_range(0.0, 0.1))
				dm.box(Vector3(cx, 0.0, z - ln * 0.5), Vector3(0.98, 0.05, ln - 0.09), tint, 0.0)
				z -= ln
	# gutters with running rainwater between the lanes and along the kerbs
	var water: Color = _c("water").lightened(0.3)
	for gx: float in [-3.62, -1.2, 1.2, 3.62]:
		body.box(Vector3(gx, -0.04, zc), Vector3(0.34, 0.04, L), dark.darkened(0.2), 0.0)
		dm.box(Vector3(gx, -0.012, zc), Vector3(0.2, 0.02, L), water, 0.0)
		for sx: float in [-1.0, 1.0]:
			body.box(Vector3(gx + sx * 0.19, 0.0, zc), Vector3(0.05, 0.05, L), deck.darkened(0.32), 0.0)
	for sx: float in [-1.0, 1.0]:
		body.box(Vector3(sx * 3.92, 0.03, zc), Vector3(0.24, 0.1, L), edge.darkened(0.15), 0.0)
	# chalk rangoli dots at the lane centres (painted by the stall keepers)
	for lane in 3:
		var z2 := -6.0 - rng.randf_range(0.0, 8.0)
		var rc: Color = [Color("fff1d6"), Color("ffd23f"), Color("ff7bb0")][lane]
		for k in 5:
			var an := TAU * k / 5.0
			dm.box(Vector3(Tuning.lane_x(lane) + cos(an) * 0.32, 0.03, z2 + sin(an) * 0.32), Vector3(0.12, 0.01, 0.12), rc, 0.0)
		dm.box(Vector3(Tuning.lane_x(lane), 0.03, z2), Vector3(0.16, 0.01, 0.16), _c("accent"), 0.0)
	# stall fronts along both edges: counters with goods, sloped awnings, signboards, back walls
	for sx: float in [-1.0, 1.0]:
		for m in 4:
			_stall_front(body, lights, sx, -m * 10.0, variant * 4 + m + (0 if sx < 0.0 else 2))
	# bamboo poles every 20 m with lantern strings and marigold garlands across the street
	for k in 2:
		var z := -10.0 - k * 20.0
		for sx: float in [-1.0, 1.0]:
			body.cylinder(Vector3(sx * 4.85, 3.7, z), 0.09, 7.4, Color("c9a86a"), 8)
			for j in 4:
				body.cylinder(Vector3(sx * 4.85, 1.2 + j * 1.8, z), 0.1, 0.06, Color("8a6a3a"), 8)
		if variant == 0 or k == 1:
			var pts := _rope(body, Vector3(-4.85, 7.1, z), Vector3(4.85, 7.1, z), 0.6, Color("3b2a1a"), 8)
			_lanterns(body, lights, pts, 2, float(w.lit))
			_garland(body, Vector3(-4.85, 6.85, z + 0.5), Vector3(4.85, 6.85, z + 0.5), 0.9, 14)
	# a sagging monsoon tarp across the street
	_tarp(body, -20.0 if variant == 0 else -32.0, Color("2f6fd1") if variant == 0 else _c("prop"))
	for z: float in [-10.0, -30.0]:
		body.cylinder(Vector3(0, -14.0, z), 1.0, 25.0, dark.darkened(0.1), 8, false, Transform3D.IDENTITY, 1.5)
		body.box(Vector3(0, -1.9, z), Vector3(5.2, 0.8, 2.6), dark, 0.2)
	# puddles on wet districts (glossy, slightly darker)
	if float(w.wet) > 0.4:
		for k in 4:
			var px := Tuning.lane_x(rng.randi() % 3) + rng.randf_range(-0.4, 0.4)
			dm.box(Vector3(px, 0.03, -rng.randf_range(2.0, L - 2.0)), Vector3(rng.randf_range(0.6, 1.2), 0.01, rng.randf_range(0.8, 1.8)), deck.darkened(0.55), 0.0)
	if variant == 1:
		_toran(body, lights, -10.0)
	return _finish_deck(dm, body, lights)

const GOODS := [Color("ff6f3c"), Color("ffd23f"), Color("9be564"), Color("e5487a"), Color("ffa41b"), Color("b23a2e")]

## One 10 m stall at the street edge (side sx, front at z0): the courier's customers lean out of these.
func _stall_front(body: MeshKit, glow: MeshKit, sx: float, z0: float, seed_i: int) -> void:
	var awn: Color = (w.build as Array)[seed_i % (w.build as Array).size()]
	var zc := z0 - 5.0
	body.box(Vector3(sx * 5.1, 1.8, zc), Vector3(0.2, 3.6, 9.9), awn.darkened(0.6), 0.0)
	body.box(Vector3(sx * 4.5, 0.48, zc), Vector3(0.7, 0.96, 9.3), Color("7a4d2b"), 0.05)
	body.box(Vector3(sx * 4.13, 0.5, zc), Vector3(0.04, 0.66, 8.9), awn.darkened(0.12), 0.0)
	for k in 7:
		var gz := z0 - 0.9 - k * 1.3
		var gc: Color = GOODS[(seed_i + k) % GOODS.size()]
		match (seed_i + k) % 3:
			0:
				for j in 3:
					body.blob(Vector3(sx * (4.42 + (j - 1) * 0.12), 1.08 + (0.14 if j == 1 else 0.0), gz + (j - 1) * 0.22), Vector3(0.16, 0.14, 0.16), gc, 7, 4)
			1:
				body.cylinder(Vector3(sx * 4.45, 1.18, gz), 0.26, 0.42, gc, 8, true, Transform3D.IDENTITY, 0.02)
			_:
				body.box(Vector3(sx * 4.45, 1.06, gz), Vector3(0.5, 0.2, 0.7), Color("c98b4d"), 0.04)
				body.box(Vector3(sx * 4.45, 1.2, gz), Vector3(0.42, 0.08, 0.6), gc, 0.02)
	for e: float in [-0.15, -9.85]:
		body.box(Vector3(sx * 4.85, 1.6, z0 + e), Vector3(0.12, 3.2, 0.12), Color("5a3b26"), 0.02)
	body.box(Vector3.ZERO, Vector3(1.55, 0.08, 9.7), awn, 0.03, Transform3D(Basis(Vector3.BACK, sx * 0.3), Vector3(sx * 4.45, 2.95, zc)))
	for k in 12:
		body.blob(Vector3(sx * 3.74, 2.68, z0 - 0.45 - k * 0.8), Vector3(0.05, 0.13, 0.38), awn.lightened(0.3), 6, 3)
	# signboard with a pictogram (no text)
	body.box(Vector3(sx * 4.75, 3.7, zc), Vector3(0.08, 0.62, 3.2), _c("trim"), 0.03)
	body.box(Vector3(sx * 4.7, 3.7, zc), Vector3(0.04, 0.48, 3.0), awn.darkened(0.35), 0.0)
	body.blob(Vector3(sx * 4.67, 3.7, zc), Vector3(0.03, 0.17, 0.17), _c("accent"), 8, 4)
	body.box(Vector3(sx * 4.67, 3.7, zc - 0.7), Vector3(0.02, 0.22, 0.08), _c("trim"), 0.0)
	body.box(Vector3(sx * 4.67, 3.7, zc + 0.7), Vector3(0.02, 0.22, 0.08), _c("trim"), 0.0)
	# strings of goods hanging under the awning
	for k in 2:
		var hz := z0 - 3.0 - k * 4.0
		var lamp: MeshKit = glow if float(w.lit) > 0.3 else body
		lamp.blob(Vector3(sx * 4.3, 2.25, hz), Vector3(0.15, 0.2, 0.15), _pick(w.lantern_cols), 8, 5)
		body.box(Vector3(sx * 4.3, 2.55, hz), Vector3(0.02, 0.4, 0.02), Color("3b2a1a"), 0.0)

## A sagging monsoon tarp stretched across the street at z.
func _tarp(body: MeshKit, z: float, col: Color) -> void:
	var n := 10
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var y0 := 7.4 - 1.1 * 4.0 * u0 * (1.0 - u0)
		var y1 := 7.4 - 1.1 * 4.0 * u1 * (1.0 - u1)
		var x0 := -4.85 + 9.7 * u0
		var x1 := -4.85 + 9.7 * u1
		var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z)
		var ang := atan2(y1 - y0, x1 - x0)
		body.box(Vector3.ZERO, Vector3(sqrt(pow(x1 - x0, 2) + pow(y1 - y0, 2)) + 0.03, 0.04, 3.6), col if i % 2 == 0 else col.darkened(0.08), 0.0, Transform3D(Basis(Vector3.BACK, ang), mid))
	for sx: float in [-1.0, 1.0]:
		for dz: float in [-1.8, 1.8]:
			body.box(Vector3(sx * 4.85, 7.35, z + dz), Vector3(0.16, 0.16, 0.16), Color("3b2a1a"), 0.0)

func _build_deck_lod(variant: int) -> ArrayMesh:
	var deck := _c("deck")
	var edge := _c("deck_edge")
	var dm := MeshKit.new()
	var body := MeshKit.new()
	var lights := MeshKit.new()
	lights.ao_bottom = 1.0
	var L := SEG_LEN
	var zc := -L * 0.5
	body.box(Vector3(0, -0.45, zc), Vector3(8.9, 0.9, L), deck.darkened(0.2), 0.0)
	for lane in 3:
		dm.box(Vector3(Tuning.lane_x(lane), 0.0, zc), Vector3(2.04, 0.05, L), deck, 0.0)
	for gx: float in [-3.62, -1.2, 1.2, 3.62]:
		dm.box(Vector3(gx, -0.012, zc), Vector3(0.2, 0.02, L), _c("water").lightened(0.3), 0.0)
	for sx: float in [-1.0, 1.0]:
		body.box(Vector3(sx * 4.38, -0.55, zc), Vector3(0.24, 0.7, L), edge, 0.0)
		body.box(Vector3(sx * 5.1, 1.8, zc), Vector3(0.2, 3.6, L), Color(w.build[0]).darkened(0.6), 0.0)
		body.box(Vector3(sx * 4.5, 0.48, zc), Vector3(0.7, 0.96, L), Color("7a4d2b"), 0.0)
		for m in 4:
			var awn: Color = (w.build as Array)[(variant * 4 + m + (0 if sx < 0.0 else 2)) % (w.build as Array).size()]
			body.box(Vector3.ZERO, Vector3(1.55, 0.08, 9.7), awn, 0.0, Transform3D(Basis(Vector3.BACK, sx * 0.3), Vector3(sx * 4.45, 2.95, -m * 10.0 - 5.0)))
			body.box(Vector3(sx * 4.7, 3.7, -m * 10.0 - 5.0), Vector3(0.08, 0.62, 3.2), _c("trim"), 0.0)
	for k in 2:
		var z := -10.0 - k * 20.0
		for sx: float in [-1.0, 1.0]:
			body.box(Vector3(sx * 4.85, 3.7, z), Vector3(0.18, 7.4, 0.18), Color("c9a86a"), 0.0)
		if variant == 0 or k == 1:
			for i in 7:
				var u := (i + 0.5) / 7.0
				var y := 6.85 - 0.9 * 4.0 * u * (1.0 - u)
				body.box(Vector3(-4.85 + 9.7 * u, y, z + 0.5), Vector3(1.4, 0.18, 0.18), Color("ff9a1a") if i % 2 == 0 else Color("ffd21a"), 0.0)
				lights.box(Vector3(-4.85 + 9.7 * u, y - 0.6, z), Vector3(0.4, 0.5, 0.4), _pick(w.lantern_cols), 0.0)
	var tz := -20.0 if variant == 0 else -32.0
	var tcol := Color("2f6fd1") if variant == 0 else _c("prop")
	for i in 5:
		var u := (i + 0.5) / 5.0
		body.box(Vector3(-4.85 + 9.7 * u, 7.4 - 1.1 * 4.0 * u * (1.0 - u), tz), Vector3(1.98, 0.05, 3.6), tcol, 0.0)
	body.box(Vector3(0, -14.0, -20.0), Vector3(2.2, 25.0, 2.2), deck.darkened(0.5), 0.0)
	if variant == 1:
		for sx: float in [-1.0, 1.0]:
			body.box(Vector3(sx * 4.75, 4.4, -10.0), Vector3(0.7, 8.8, 0.7), _c("prop").darkened(0.2), 0.0)
		body.box(Vector3(0, 10.0, -10.0), Vector3(10.0, 1.4, 0.6), _c("accent"), 0.0)
		body.blob(Vector3(0, 11.4, -10.0), Vector3(1.0, 1.1, 1.0), _c("roof"), 6, 4)
	return _finish_deck(dm, body, lights)

# ------------------------------------------------------------------ long lane blockers (v3)
# P: a bamboo scaffold wrapped in tarp (the flood-hit bazaar is being rebuilt); its plank walkway is the surface you
#    reach with the tarp sling. M: an oncoming convoy of cycle-rickshaws. Both are 10 m modules (z 0 .. -10),
#    repeated and stretched by the view.

const BAMBOO := Color("c9a86a")

func _bamboo(mk: MeshKit, a: Vector3, b: Vector3, r := 0.07) -> void:
	var d := b - a
	var basis := Basis()
	var up := d.normalized()
	if absf(up.dot(Vector3.UP)) < 0.999:
		var side := up.cross(Vector3.UP).normalized()
		basis = Basis(side, up, side.cross(up)).orthonormalized()
	mk.cylinder(Vector3.ZERO, r, d.length(), BAMBOO, 7, true, Transform3D(basis, (a + b) * 0.5))

func _build_pods() -> void:
	for v in 2:
		var tarp := Color("2f6fd1") if v == 0 else Color("e8642c")
		var body := MeshKit.new()
		var glow := MeshKit.new()
		glow.ao_bottom = 1.0
		# plank walkway (top = POD_H)
		body.box(Vector3(0, Tuning.POD_H - 0.08, -5.0), Vector3(2.12, 0.16, 9.9), Color("a0743f"), 0.02)
		for k in 9:
			body.box(Vector3(0, Tuning.POD_H + 0.005, -1.0 - k * 1.0), Vector3(2.0, 0.01, 0.04), Color("6b4a2a"), 0.0)
		# poles, ties and braces
		for sx: float in [-1.0, 1.0]:
			for zz: float in [-0.12, -5.0, -9.88]:
				_bamboo(body, Vector3(sx * 1.0, 0.0, zz), Vector3(sx * 1.0, Tuning.POD_H + 0.55, zz), 0.075)
			for hy: float in [0.95, 1.85]:
				_bamboo(body, Vector3(sx * 1.0, hy, -0.1), Vector3(sx * 1.0, hy, -9.9), 0.05)
			_bamboo(body, Vector3(sx * 1.0, 0.2, -0.3), Vector3(sx * 1.0, 2.4, -4.8), 0.045)
			_bamboo(body, Vector3(sx * 1.0, 0.2, -9.7), Vector3(sx * 1.0, 2.4, -5.2), 0.045)
			_bamboo(body, Vector3(sx * 1.0, Tuning.POD_H + 0.45, -0.1), Vector3(sx * 1.0, Tuning.POD_H + 0.45, -9.9), 0.04)
			# side tarps over the lower half, tied at the poles
			body.box(Vector3(sx * 1.05, 0.9, -5.0), Vector3(0.04, 1.55, 9.5), tarp.darkened(0.12), 0.0)
		# the front tarp you would crash into, with a painted hammer-and-brick pictogram
		body.box(Vector3(0, 1.3, -0.08), Vector3(2.02, 2.4, 0.06), tarp, 0.02)
		for k in 4:
			body.box(Vector3(-0.9 + k * 0.6, 2.47, -0.04), Vector3(0.1, 0.1, 0.06), Color("3b2a1a"), 0.0)
		body.box(Vector3(0, 1.55, -0.02), Vector3(1.1, 0.7, 0.03), Color("fff1d6"), 0.02)
		body.box(Vector3(-0.22, 1.45, 0.0), Vector3(0.34, 0.2, 0.03), Color("c0392b"), 0.0)
		body.box(Vector3.ZERO, Vector3(0.06, 0.46, 0.03), Color("6b4a2a"), 0.0, Transform3D(Basis(Vector3.BACK, -0.6), Vector3(0.22, 1.55, 0.0)))
		body.box(Vector3.ZERO, Vector3(0.22, 0.1, 0.03), Color("5a5a66"), 0.0, Transform3D(Basis(Vector3.BACK, -0.6), Vector3(0.36, 1.74, 0.0)))
		# paint pots and a bucket along the walkway edges
		for k in 3:
			body.cylinder(Vector3(0.82 * (1.0 if k % 2 == 0 else -1.0), Tuning.POD_H + 0.14, -2.5 - k * 3.0), 0.13, 0.26, GOODS[(k + v * 2) % GOODS.size()], 8)
		glow.box(Vector3(0, 0.15, -5.0), Vector3(1.4, 0.04, 8.6), _c("lane_glow"), 0.0)
		meshes["scaf_%d" % v] = _finish(body, null, glow)
	for v in 2:
		var body := MeshKit.new()
		for i in 3:
			var z0 := -0.15 - i * 3.3
			var hood: Color = [Color("2fb5b5"), Color("e5487a"), Color("ffa41b"), Color("6c63d9")][(i + v * 2) % 4]
			# rear wheels, frame, seat and the folding hood
			for sx: float in [-0.66, 0.66]:
				body.cylinder(Vector3.ZERO, 0.42, 0.08, Color("222222"), 12, true, Transform3D(Basis(Vector3(0, 0, 1), PI / 2), Vector3(sx, 0.42, z0 - 2.35)))
			body.cylinder(Vector3.ZERO, 0.36, 0.07, Color("222222"), 12, true, Transform3D(Basis(Vector3(0, 0, 1), PI / 2), Vector3(0, 0.36, z0 - 0.35)))
			body.box(Vector3(0, 0.62, z0 - 1.2), Vector3(0.12, 0.12, 1.9), Color("3a3a44"), 0.0)
			body.box(Vector3(0, 1.0, z0 - 2.3), Vector3(1.45, 0.5, 0.95), hood.darkened(0.25), 0.1)
			body.box(Vector3(0, 1.32, z0 - 2.72), Vector3(1.45, 0.75, 0.12), hood.darkened(0.35), 0.04)
			body.blob(Vector3(0, 1.72, z0 - 2.5), Vector3(0.8, 0.72, 0.55), hood, 12, 6)
			body.box(Vector3(0, 1.32, z0 - 1.95), Vector3(1.5, 0.08, 0.1), _c("accent"), 0.0)
			# the rider pedalling towards you
			var shirt: Color = GOODS[(i + v) % GOODS.size()]
			body.blob(Vector3(0, 1.25, z0 - 0.95), Vector3(0.26, 0.34, 0.2), shirt, 10, 6)
			body.blob(Vector3(0, 1.78, z0 - 0.95), Vector3(0.17, 0.19, 0.17), Color("c68a5e"), 10, 6)
			body.blob(Vector3(0, 1.92, z0 - 0.98), Vector3(0.19, 0.09, 0.19), Color("f2f2f2") if i % 2 == 0 else Color("e8642c"), 10, 4)
			body.box(Vector3(0, 1.05, z0 - 0.55), Vector3(0.6, 0.05, 0.05), Color("3a3a44"), 0.0)
			for sx: float in [-1.0, 1.0]:
				body.limb(Vector3(sx * 0.2, 1.35, z0 - 0.9), Vector3(sx * 0.3, 1.06, z0 - 0.55), 0.06, shirt, 6, 3)
				body.limb(Vector3(sx * 0.12, 0.95, z0 - 1.0), Vector3(sx * 0.12, 0.45, z0 - 0.7), 0.07, Color("4b3b6b"), 6, 3)
		meshes["rick_%d" % v] = _finish(body)
	meshes.pod_lights = _make(func(mk: MeshKit) -> void:
		pass
		, Callable(), func(mk: MeshKit) -> void:
		mk.blob(Vector3(0, 0.95, -0.05), Vector3(0.12, 0.12, 0.08), Color(1.0, 0.95, 0.75), 8, 5)
		mk.blob(Vector3(0.25, 1.1, -0.5), Vector3(0.07, 0.07, 0.07), Color(1.0, 0.85, 0.3), 6, 4)
		, mat_glow_pulse)
	# tarp sling (G4): a low trampoline bed at the front of the sling row; the arrows show where it throws you
	meshes.ramp = _make(func(mk: MeshKit) -> void:
		for sx: float in [-1.0, 1.0]:
			for zz: float in [-0.2, -2.6]:
				_bamboo(mk, Vector3(sx * 1.0, 0.0, zz), Vector3(sx * 1.0, 0.45, zz), 0.07)
			_bamboo(mk, Vector3(sx * 1.0, 0.35, -0.1), Vector3(sx * 1.0, 0.35, -2.7), 0.06)
		for zz: float in [-0.1, -2.7]:
			_bamboo(mk, Vector3(-1.0, 0.35, zz), Vector3(1.0, 0.35, zz), 0.06)
		mk.box(Vector3(0, 0.28, -1.4), Vector3(1.85, 0.05, 2.4), Color("2f6fd1"), 0.02)
		for k in 8:
			mk.box(Vector3(-0.85 + k * 0.243, 0.31, -1.4), Vector3(0.03, 0.02, 2.3), Color("244f99"), 0.0)
		, Callable(), func(mk: MeshKit) -> void:
		for k in 3:
			for sx: float in [-1.0, 1.0]:
				mk.box(Vector3.ZERO, Vector3(0.6, 0.02, 0.12), Color("ffd23f"), 0.0, Transform3D(Basis(Vector3.UP, sx * 0.7), Vector3(sx * 0.2, 0.06, -4.0 - k * 1.6)))
		, mat_glow_pulse)

func _post_pair(mk: MeshKit, h: float, col: Color) -> void:
	for sx: float in [-1.0, 1.0]:
		mk.box(Vector3(sx * 1.02, h * 0.5, 0), Vector3(0.18, h, 0.18), col, 0.05)
		mk.box(Vector3(sx * 1.02, 0.07, 0), Vector3(0.4, 0.14, 0.4), col.darkened(0.35), 0.05)
		mk.blob(Vector3(sx * 1.02, h + 0.04, 0), Vector3(0.12, 0.08, 0.12), col.lightened(0.2), 8, 5)

# ------------------------------------------------------------------ obstacles (v3: bazaar objects, no striped barriers)

func _build_obstacles() -> void:
	# J: a row of fruit crates (jump)
	meshes.fence = _make(func(mk: MeshKit) -> void:
		for k in 3:
			var cx := -0.7 + k * 0.7
			mk.box(Vector3(cx, 0.3, 0), Vector3(0.66, 0.6, 0.56), Color("b07a45"), 0.04)
			for j in 3:
				mk.box(Vector3(cx, 0.12 + j * 0.2, 0.285), Vector3(0.62, 0.05, 0.02), Color("7a4d24"), 0.0)
			var fc: Color = GOODS[k * 2 % GOODS.size()]
			for j in 4:
				mk.blob(Vector3(cx - 0.15 + (j % 2) * 0.3, 0.68, -0.12 + (j / 2) * 0.24), Vector3(0.14, 0.12, 0.14), fc, 8, 5)
		)
	# R: a laundry line between two bamboo poles; clothes hang down to 1.05 m (roll under)
	meshes.bar = _make(func(mk: MeshKit) -> void:
		# kept below ~2.2 m so the chase camera sees over it once the courier has rolled under
		for sx: float in [-1.0, 1.0]:
			_bamboo(mk, Vector3(sx * 1.1, 0.0, 0), Vector3(sx * 1.1, 2.4, 0), 0.07)
			mk.box(Vector3(sx * 1.1, 0.08, 0), Vector3(0.34, 0.16, 0.34), Color("6b4a2a"), 0.04)
		_rope(mk, Vector3(-1.1, 2.2, 0), Vector3(1.1, 2.2, 0), 0.06, Color("3b2a1a"), 6)
		# a sari, a shirt and a towel
		mk.box(Vector3(-0.52, 1.6, 0), Vector3(0.9, 1.08, 0.04), Color("e5487a"), 0.02)
		mk.box(Vector3(-0.52, 1.14, 0.0), Vector3(0.9, 0.16, 0.05), Color("ffd23f"), 0.0)
		mk.box(Vector3(0.36, 1.72, 0), Vector3(0.62, 0.8, 0.05), Color("2fb5b5"), 0.02)
		mk.box(Vector3(0.36, 2.0, 0), Vector3(1.0, 0.22, 0.05), Color("2fb5b5"), 0.02)
		mk.box(Vector3(0.82, 1.6, 0), Vector3(0.3, 1.08, 0.04), Color("fff1d6"), 0.0)
		for k in 4:
			mk.box(Vector3(-0.85 + k * 0.55, 2.14, 0.0), Vector3(0.04, 0.12, 0.07), Color("ff9a1a"), 0.0)
		)
	# E: a bamboo pole across two trestles at chest height (jump or roll)
	meshes.gate = _make(func(mk: MeshKit) -> void:
		for sx: float in [-1.0, 1.0]:
			_bamboo(mk, Vector3(sx * 1.0, 0.0, 0.35), Vector3(sx * 1.0, 1.2, -0.05), 0.055)
			_bamboo(mk, Vector3(sx * 1.0, 0.0, -0.35), Vector3(sx * 1.0, 1.2, 0.05), 0.055)
		_bamboo(mk, Vector3(-1.2, 1.12, 0), Vector3(1.2, 1.12, 0), 0.1)
		for k in 5:
			mk.box(Vector3(-0.8 + k * 0.4, 0.98, 0), Vector3(0.18, 0.2, 0.02), GOODS[k % GOODS.size()], 0.0)
		, Callable(), func(mk: MeshKit) -> void:
		for k in 4:
			mk.blob(Vector3(-0.6 + k * 0.4, 0.86, 0.02), Vector3(0.05, 0.06, 0.05), Color("ffd27a"), 6, 4)
		)
	for v in 3:
		meshes["stack_%d" % v] = _make(func(mk: MeshKit) -> void:
			var c1: Color = GOODS[(v * 2 + 1) % GOODS.size()]
			# sacks and crates of spices
			mk.box(Vector3(0, 0.62, 0), Vector3(2.05, 1.24, 2.7), Color("c98b4d"), 0.1)
			mk.box(Vector3(0, 0.62, 1.36), Vector3(1.7, 0.14, 0.03), Color("7a4d24"), 0.0)
			mk.box(Vector3(0, 0.62, 1.36), Vector3(0.14, 1.1, 0.03), Color("7a4d24"), 0.0)
			mk.blob(Vector3(-0.45 + v * 0.1, 1.72, 0.3), Vector3(0.6, 0.5, 0.75), Color("e8d5a8"), 10, 6)
			mk.blob(Vector3(0.5, 1.68, -0.4), Vector3(0.5, 0.45, 0.7), Color("d9c08a"), 10, 6)
			for k in 3:
				mk.blob(Vector3(-0.6 + k * 0.6, 2.15, 0.75), Vector3(0.3, 0.24, 0.3), [c1, Color("f2c230"), Color("b23a2e")][k], 10, 6)
			)

func _build_hazards() -> void:
	meshes.hz_low = _make(func(mk: MeshKit) -> void:  # fruit cart (jump it)
		mk.box(Vector3(0, 0.5, 0), Vector3(1.95, 0.5, 1.4), Color("8b5a2b"), 0.08)
		mk.box(Vector3(0, 0.78, 0), Vector3(2.0, 0.08, 1.45), Color("ffa41b"), 0.0)
		for k in 9:
			var fc: Color = [Color("ff6f3c"), Color("ffd23f"), Color("9be564")][k % 3]
			mk.blob(Vector3(-0.66 + (k % 3) * 0.66, 0.95, -0.42 + (k / 3) * 0.42), Vector3(0.24, 0.2, 0.24), fc, 10, 6)
		for sx: float in [-0.8, 0.8]:
			mk.cylinder(Vector3.ZERO, 0.25, 0.12, Color("3b2a1a"), 12, true, Transform3D(Basis(Vector3(0, 0, 1), PI / 2), Vector3(sx, 0.25, 0)))
		mk.box(Vector3(0, 0.5, -0.9), Vector3(0.08, 0.08, 0.6), Color("3b2a1a"), 0.0)
		)
	meshes.hz_high = _make(func(mk: MeshKit) -> void:  # marigold curtain on a bamboo pole (roll under)
		for sx: float in [-1.0, 1.0]:
			_bamboo(mk, Vector3(sx * 1.08, 0.0, 0), Vector3(sx * 1.08, 2.4, 0), 0.07)
		_bamboo(mk, Vector3(-1.2, 2.2, 0), Vector3(1.2, 2.2, 0), 0.07)
		for k in 7:
			var x := -0.84 + k * 0.28
			for j in 7:
				mk.blob(Vector3(x, 2.07 - j * 0.155, 0.0), Vector3(0.09, 0.09, 0.09), Color("ff9a1a") if (j + k) % 2 == 0 else Color("ffd21a"), 5, 3)
		)
	meshes.hz_block = _make(func(mk: MeshKit) -> void:  # a cow (G5), facing the courier
		var hide := Color("f3ead8")
		mk.blob(Vector3(0, 1.08, -0.1), Vector3(0.5, 0.46, 0.98), hide, 14, 8)
		mk.blob(Vector3(0, 1.48, 0.45), Vector3(0.24, 0.2, 0.3), hide.darkened(0.05), 10, 6)
		mk.blob(Vector3(0.22, 1.12, -0.45), Vector3(0.22, 0.24, 0.3), Color("8f8578"), 8, 5)
		for sx: float in [-0.28, 0.28]:
			for sz: float in [0.55, -0.75]:
				mk.limb(Vector3(sx, 0.8, sz), Vector3(sx, 0.08, sz), 0.1, hide.darkened(0.08), 8, 4)
				mk.blob(Vector3(sx, 0.06, sz), Vector3(0.1, 0.06, 0.12), Color("3b2f2a"), 6, 3)
		mk.blob(Vector3(0, 1.32, 1.08), Vector3(0.22, 0.25, 0.3), hide, 12, 7)
		mk.blob(Vector3(0, 1.18, 1.32), Vector3(0.16, 0.12, 0.1), Color("e8b4a0"), 8, 5)
		for sx: float in [-1.0, 1.0]:
			mk.limb(Vector3(sx * 0.12, 1.52, 1.0), Vector3(sx * 0.32, 1.78, 0.9), 0.04, Color("e8642c") if sx < 0.0 else Color("2f6fd1"), 6, 3)
			mk.blob(Vector3(sx * 0.27, 1.42, 1.0), Vector3(0.12, 0.05, 0.08), hide.darkened(0.12), 6, 3)
			mk.blob(Vector3(sx * 0.11, 1.38, 1.28), Vector3(0.04, 0.05, 0.03), Color("1a1a1a"), 6, 3)
		# marigold garland around the neck and a little bell
		for k in 9:
			var an := PI * k / 8.0
			mk.blob(Vector3(cos(an) * 0.26, 1.05 - sin(an) * 0.16, 0.78), Vector3(0.07, 0.07, 0.07), Color("ff9a1a") if k % 2 == 0 else Color("ffd21a"), 5, 3)
		mk.blob(Vector3(0, 0.86, 0.82), Vector3(0.07, 0.08, 0.07), Color("e0b040"), 6, 4)
		mk.limb(Vector3(0, 1.2, -1.05), Vector3(0, 0.5, -1.15), 0.03, hide.darkened(0.1), 5, 3)
		)

# ------------------------------------------------------------------ pickups

func _build_pickups() -> void:
	var mk := MeshKit.new()
	var coin := ArrayMesh.new()
	mk.ao_bottom = 1.0
	var rot := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)
	mk.cylinder(Vector3.ZERO, 0.36, 0.11, Color(0, 0, 0), 12, false, rot)
	mk.cylinder(Vector3.ZERO, 0.30, 0.13, Color(1, 1, 1), 12, true, rot)
	mk.box(Vector3.ZERO, Vector3(0.08, 0.24, 0.15), Color(0.6, 0, 0), 0.0)
	mk.commit(coin)
	coin.surface_set_material(0, mat_coin)
	meshes.coin = coin
	meshes.magnet = _make(func(m: MeshKit) -> void:
		m.box(Vector3(-0.32, 0.05, 0), Vector3(0.24, 0.6, 0.24), Color("e94e4e"), 0.07)
		m.box(Vector3(0.32, 0.05, 0), Vector3(0.24, 0.6, 0.24), Color("3b82f6"), 0.07)
		m.box(Vector3(0, -0.3, 0), Vector3(0.88, 0.22, 0.24), Color("e94e4e"), 0.07)
		m.box(Vector3(-0.32, 0.4, 0), Vector3(0.26, 0.14, 0.26), Color("e8e8e8"), 0.04)
		m.box(Vector3(0.32, 0.4, 0), Vector3(0.26, 0.14, 0.26), Color("e8e8e8"), 0.04)
		)
	meshes.twine = _make(func(m: MeshKit) -> void:  # Lucky Twine (G7): a ball of red twine with a paper tag
		m.blob(Vector3.ZERO, Vector3(0.3, 0.3, 0.3), Color("d62f2f"), 12, 8)
		for k in 4:
			m.box(Vector3.ZERO, Vector3(0.64, 0.04, 0.04), Color("ff6b5e"), 0.0, Transform3D(Basis(Vector3.BACK, k * PI / 4).rotated(Vector3.UP, k * 0.7), Vector3.ZERO))
		m.limb(Vector3(0.2, 0.15, 0.1), Vector3(0.45, -0.2, 0.15), 0.025, Color("d62f2f"), 5, 3)
		m.box(Vector3(0.48, -0.3, 0.15), Vector3(0.2, 0.26, 0.03), Color("fff1d6"), 0.02)
		)
	meshes.glider = _make(func(m: MeshKit) -> void:
		for sx: float in [-1.0, 1.0]:
			m.box(Vector3.ZERO, Vector3(0.72, 0.08, 0.34), Color("7dd3fc"), 0.03, Transform3D(Basis(Vector3.BACK, sx * 0.25), Vector3(sx * 0.42, 0.05, 0)))
		m.box(Vector3(0, 0, 0), Vector3(0.2, 0.2, 0.5), Color("f97316"), 0.06)
		)
	meshes.dash = _make(func(m: MeshKit) -> void:
		m.blob(Vector3(0, 0, 0), Vector3(0.3, 0.3, 0.3), Color("fb923c"), 12, 8)
		m.cylinder(Vector3.ZERO, 0.22, 0.6, Color("fde047"), 10, true, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, 0.4)), 0.02)
		)
	meshes.time = _make(func(m: MeshKit) -> void:
		m.cylinder(Vector3.ZERO, 0.36, 0.16, Color("a78bfa"), 18, true, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
		m.box(Vector3(0, 0.1, 0.09), Vector3(0.06, 0.24, 0.03), Color("ffffff"), 0.0)
		m.box(Vector3(0.08, 0, 0.09), Vector3(0.18, 0.06, 0.03), Color("ffffff"), 0.0)
		m.box(Vector3(0, 0.44, 0), Vector3(0.16, 0.12, 0.12), Color("a78bfa"), 0.03)
		)
	meshes.parcel = _make(func(m: MeshKit) -> void:
		m.box(Vector3.ZERO, Vector3(0.62, 0.5, 0.5), Color("d9a066"), 0.07)
		m.box(Vector3.ZERO, Vector3(0.64, 0.52, 0.12), Color("ef4444"), 0.02)
		m.box(Vector3.ZERO, Vector3(0.12, 0.52, 0.52), Color("ef4444"), 0.02)
		m.blob(Vector3(0, 0.3, 0), Vector3(0.12, 0.08, 0.12), Color("ef4444"), 8, 4)
		)
	meshes.gem = _make(func(m: MeshKit) -> void:
		m.cylinder(Vector3(0, 0.12, 0), 0.3, 0.24, Color("22d3ee"), 6, true, Transform3D.IDENTITY, 0.18)
		m.cylinder(Vector3(0, -0.2, 0), 0.01, 0.4, Color("0891b2"), 6, false, Transform3D.IDENTITY, 0.3)
		)
	meshes.boost = _make(func(m: MeshKit) -> void:
		pass
		, Callable(), func(m: MeshKit) -> void:
		for k in 22:
			var an := TAU * k / 22.0
			m.box(Vector3.ZERO, Vector3(0.48, 0.16, 0.16), Color("33f0ff"), 0.0, Transform3D(Basis(Vector3.BACK, an + PI / 2), Vector3(cos(an) * 1.7, 1.75 + sin(an) * 1.7, 0)))
		, mat_glow_pulse)
	_build_headload()
	_build_customers()
	meshes.pad = _make(func(m: MeshKit) -> void:
		m.box(Vector3(0, 0.03, 0), Vector3(1.9, 0.06, 3.0), Color("23252e"), 0.02)
		, Callable(), func(m: MeshKit) -> void:
		for k in 3:
			m.box(Vector3.ZERO, Vector3(0.7, 0.03, 0.14), Color("33f0ff"), 0.0, Transform3D(Basis(Vector3.UP, 0.7), Vector3(-0.3, 0.08, 0.6 - k * 0.6)))
			m.box(Vector3.ZERO, Vector3(0.7, 0.03, 0.14), Color("33f0ff"), 0.0, Transform3D(Basis(Vector3.UP, -0.7), Vector3(0.3, 0.08, 0.6 - k * 0.6)))
		, mat_glow_pulse)

## Head-Load Stack (G1): load_n = n parcels (1..4) stacked from y = 0, about the width of a courier's head.
## The view uses two of these (base + top) so a tall stack can bend.
const LOAD_H := 0.21

func _parcel(m: MeshKit, c: Vector3, k: int, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), c)
	match k % 3:
		0:  # kraft box with red twine
			m.box(Vector3.ZERO, Vector3(0.5, LOAD_H - 0.01, 0.42), Color("d9a066"), 0.03, xf)
			m.box(Vector3.ZERO, Vector3(0.52, LOAD_H, 0.06), Color("d62f2f"), 0.0, xf)
			m.box(Vector3.ZERO, Vector3(0.06, LOAD_H, 0.44), Color("d62f2f"), 0.0, xf)
		1:  # cloth bundle (potli)
			m.blob(Vector3.ZERO, Vector3(0.27, LOAD_H * 0.55, 0.23), GOODS[(k * 7) % GOODS.size()], 10, 5, xf)
			m.blob(Vector3(0, LOAD_H * 0.42, 0), Vector3(0.07, 0.05, 0.07), Color("fff1d6"), 6, 3, xf)
		_:  # steel tiffin
			m.cylinder(Vector3.ZERO, 0.2, LOAD_H - 0.02, Color("c9ced6"), 12, true, xf)
			m.cylinder(Vector3(0, LOAD_H * 0.5, 0), 0.06, 0.05, Color("8c929c"), 8, true, xf)

func _build_headload() -> void:
	for n in range(1, 5):
		meshes["load_%d" % n] = _make(func(m: MeshKit) -> void:
			for i in n:
				var kind: int = [0, 1, 0, 2, 1, 0, 2, 0][i + (n - 1)]
				var dx := 0.03 if i % 2 == 0 else -0.03
				_parcel(m, Vector3(dx, LOAD_H * (i + 0.5), 0), kind, 0.12 if i % 2 == 0 else -0.1)
			)
	meshes.parcel_fly = _make(func(m: MeshKit) -> void:
		_parcel(m, Vector3.ZERO, 0, 0.0)
		)

## Doorstep Drop customers (G2): a person leaning over a stall counter, waving; the order bubble is separate so it
## can switch off after the drop. Built facing +Z (towards the courier); the view turns them towards the street.
func _build_customers() -> void:
	var skins := [Color("c68a5e"), Color("8d5a3b"), Color("e0ac7e")]
	var clothes := [Color("e5487a"), Color("2fb5b5"), Color("ffa41b")]
	for v in 3:
		meshes["drop_%d" % v] = _make(func(m: MeshKit) -> void:
			var skin: Color = skins[v]
			var cl: Color = clothes[v]
			m.blob(Vector3(0, 1.3, 0), Vector3(0.3, 0.42, 0.22), cl, 12, 7)
			m.blob(Vector3(0, 1.95, 0.02), Vector3(0.2, 0.23, 0.2), skin, 12, 8)
			match v:
				0:  # dupatta over the head
					m.blob(Vector3(0, 2.02, -0.03), Vector3(0.23, 0.22, 0.22), Color("ffd23f"), 12, 7)
					m.blob(Vector3(0, 1.95, 0.05), Vector3(0.19, 0.2, 0.19), skin, 12, 8)
				1:  # turban
					m.blob(Vector3(0, 2.14, 0.0), Vector3(0.23, 0.13, 0.22), Color("e8642c"), 12, 6)
				_:  # bun
					m.blob(Vector3(0, 2.08, -0.06), Vector3(0.21, 0.16, 0.2), Color("2b1d16"), 12, 6)
					m.blob(Vector3(0, 2.2, -0.16), Vector3(0.09, 0.08, 0.09), Color("2b1d16"), 8, 5)
			for sx: float in [-1.0, 1.0]:
				m.blob(Vector3(sx * 0.075, 1.97, 0.18), Vector3(0.03, 0.035, 0.02), Color("1a1a1a"), 6, 3)
			m.box(Vector3(0, 1.86, 0.19), Vector3(0.1, 0.03, 0.02), Color("8b2a2a"), 0.0)
			# one hand waving, one on the counter
			m.limb(Vector3(-0.26, 1.55, 0.0), Vector3(-0.42, 2.0, 0.12), 0.06, cl, 6, 3)
			m.blob(Vector3(-0.44, 2.08, 0.14), Vector3(0.07, 0.08, 0.06), skin, 8, 5)
			m.limb(Vector3(0.26, 1.5, 0.05), Vector3(0.3, 1.1, 0.32), 0.06, cl, 6, 3)
			m.blob(Vector3(0.3, 1.04, 0.36), Vector3(0.07, 0.06, 0.07), skin, 8, 5)
			)
	# order bubble: a readable parcel icon on white, with a pulsing marigold rim
	meshes.drop_bubble = _make(func(m: MeshKit) -> void:
		m.blob(Vector3(0, 0, 0), Vector3(0.42, 0.34, 0.08), Color("fff4d6"), 14, 7)
		m.box(Vector3(0, -0.36, 0), Vector3(0.12, 0.16, 0.05), Color("fff4d6"), 0.0, Transform3D(Basis(Vector3.BACK, 0.6), Vector3(0.08, -0.36, 0)))
		m.box(Vector3(0, 0, 0.08), Vector3(0.36, 0.26, 0.05), Color("c98040"), 0.02)
		m.box(Vector3(0, 0, 0.11), Vector3(0.38, 0.06, 0.02), Color("d62f2f"), 0.0)
		m.box(Vector3(0, 0, 0.11), Vector3(0.06, 0.28, 0.02), Color("d62f2f"), 0.0)
		, Callable(), func(m: MeshKit) -> void:
		for k in 16:
			var an := TAU * k / 16.0
			m.box(Vector3.ZERO, Vector3(0.16, 0.06, 0.04), Color("ffb020"), 0.0, Transform3D(Basis(Vector3.BACK, an + PI / 2), Vector3(cos(an) * 0.47, sin(an) * 0.39, -0.02)))
		, mat_glow_pulse)
	# where to run for the drop: a glowing rangoli mat in the customer's lane
	meshes.drop_mat = _make(func(m: MeshKit) -> void:
		pass
		, Callable(), func(m: MeshKit) -> void:
		for k in 12:
			var an := TAU * k / 12.0
			m.box(Vector3.ZERO, Vector3(0.36, 0.02, 0.14), Color("ffb020") if k % 2 == 0 else Color("ff6f3c"), 0.0, Transform3D(Basis(Vector3.UP, -an), Vector3(cos(an) * 0.75, 0.04, sin(an) * 0.75)))
		m.box(Vector3(0, 0.04, 0), Vector3(0.3, 0.02, 0.3), Color("fff1d6"), 0.0, Transform3D(Basis(Vector3.UP, PI / 4), Vector3(0, 0.04, 0)))
		, mat_glow_pulse)

# ------------------------------------------------------------------ side scenery

## A floating rock island: flat turf top at height `top_y`, centred at (cx, cz), half-sizes rx (x) and rz (z).
func _island(mk: MeshKit, cx: float, cz: float, rx: float, rz: float, top_y: float) -> void:
	var rock := _c("rock")
	if _lod:
		_lod.blob(Vector3(cx, top_y - 0.45, cz), Vector3(rx, 0.7, rz), _c("turf"), 8, 3, Transform3D.IDENTITY, 0.85)
		_lod.cylinder(Vector3.ZERO, 0.3, 7.0, rock, 6, false, Transform3D(Basis().scaled(Vector3(rx, 1, rz)), Vector3(cx, top_y - 4.0, cz)), 0.98)
	mk.blob(Vector3(cx, top_y - 0.45, cz), Vector3(rx, 0.7, rz), _c("turf"), 10, 4, Transform3D.IDENTITY, 0.85)
	mk.box(Vector3(cx, top_y - 0.1, cz), Vector3(rx * 1.7, 0.25, rz * 1.7), _c("deck").lightened(0.05), 0.08)
	mk.cylinder(Vector3.ZERO, 0.62, 4.6, rock, 9, false, Transform3D(Basis().scaled(Vector3(rx, 1, rz)), Vector3(cx, top_y - 2.9, cz)), 0.98)
	mk.cylinder(Vector3.ZERO, 0.22, 6.0, rock.darkened(0.15), 7, false, Transform3D(Basis().scaled(Vector3(rx, 1, rz)), Vector3(cx, top_y - 8.1, cz)), 0.62)
	mk.blob(Vector3(cx + rx * 0.1, top_y - 12.0, cz), Vector3(rx * 0.24, 3.0, rz * 0.24), rock.darkened(0.25), 6, 4)
	for k in 3:
		var an := rng.randf() * TAU
		mk.blob(Vector3(cx + cos(an) * rx * 0.72, top_y - 3.5 - rng.randf() * 2.0, cz + sin(an) * rz * 0.72), Vector3(1.4, 1.8, 1.4), rock.lightened(0.08), 7, 4)
	# vines hanging off the edge
	for k in 4:
		var an2 := rng.randf() * TAU
		var vx := cx + cos(an2) * rx * 0.9
		var vz := cz + sin(an2) * rz * 0.9
		mk.box(Vector3(vx, top_y - 1.4, vz), Vector3(0.12, 2.2, 0.12), _c("leaf"), 0.0)

func _tree(mk: MeshKit, x: float, y: float, z: float, s: float) -> void:
	var leaf := _c("leaf")
	if _lod:
		_lod.blob(Vector3(x, y + 2.2 * s, z), Vector3(1.2, 1.1, 1.2) * s, leaf, 5, 3)
	if rng.randf() < 0.4:
		# palm
		for k in 5:
			mk.cylinder(Vector3(x + k * 0.05 * s, y + (0.4 + k * 0.6) * s, z), 0.13 * s, 0.62 * s, Color("8a6a4a"), 6)
		for k in 6:
			var an := TAU * k / 6.0
			mk.box(Vector3.ZERO, Vector3(1.5 * s, 0.06, 0.4 * s), leaf.lightened(0.1), 0.0, Transform3D(Basis(Vector3.UP, an) * Basis(Vector3.BACK, -0.35), Vector3(x + 0.25 * s + cos(an) * 0.6 * s, y + 3.2 * s, z - sin(an) * 0.6 * s)))
		return
	mk.cylinder(Vector3(x, y + 0.8 * s, z), 0.16 * s, 1.6 * s, Color("7a5235"), 6)
	mk.blob(Vector3(x, y + 2.2 * s, z), Vector3(1.2, 0.95, 1.2) * s, leaf, 8, 5)
	mk.blob(Vector3(x + 0.5 * s, y + 2.6 * s, z + 0.2 * s), Vector3(0.7, 0.55, 0.7) * s, leaf.lightened(0.12), 6, 4)

func _parasol(mk: MeshKit, x: float, y: float, z: float, col: Color) -> void:
	mk.cylinder(Vector3(x, y + 1.1, z), 0.04, 2.2, Color("4a3a2a"), 5)
	mk.cylinder(Vector3(x, y + 2.25, z), 1.3, 0.45, col, 10, true, Transform3D.IDENTITY, 0.08)
	mk.cylinder(Vector3(x, y + 2.03, z), 1.32, 0.06, Color("fff4e0"), 10, false)

func _chai_stall(mk: MeshKit, glow: MeshKit, x: float, y: float, z: float) -> void:
	mk.box(Vector3(x, y + 0.5, z), Vector3(1.4, 1.0, 1.0), Color("8b5a2b"), 0.08)
	mk.box(Vector3(x, y + 1.02, z), Vector3(1.5, 0.06, 1.1), _c("accent"), 0.0)
	mk.cylinder(Vector3(x - 0.3, y + 1.2, z), 0.16, 0.3, Color("c0c4cc"), 8)
	mk.blob(Vector3(x + 0.3, y + 1.12, z), Vector3(0.08, 0.1, 0.08), Color("f2e6d0"), 6, 4)
	_parasol(mk, x, y, z, _pick(w.build))
	if float(w.lit) > 0.3:
		glow.blob(Vector3(x, y + 1.95, z), Vector3(0.1, 0.12, 0.1), Color("ffd27a"), 6, 4)

## Bazaar building: bottom-centre (x, y, z), size bw (x) by bd (z), `floors`; `face` (-1/+1) = side toward the track.
func _building(mk: MeshKit, glass: MeshKit, glow: MeshKit, x: float, y: float, z: float, bw: float, bd: float, floors: int, face: float) -> void:
	var col := _pick(w.build)
	var trim := _c("trim")
	var fh := 2.7
	var h := floors * fh + 0.6
	var lit: float = w.lit
	mk.box(Vector3(x, y + h * 0.5, z), Vector3(bw, h, bd), col, 0.28)
	if _lod:
		_lod.box(Vector3(x, y + h * 0.5, z), Vector3(bw, h, bd), col, 0.0)
		_lod.box(Vector3(x, y + h + 0.25, z), Vector3(bw + 0.3, 0.5, bd + 0.3), _c("trim"), 0.0)
		var lx := x + face * (bw * 0.5 + 0.04)
		var lcols := maxi(1, int(bd / 2.4))
		for f in range(1, floors):
			for c in lcols:
				var band: MeshKit = _lod_glow if lit > 0.5 else _lod
				band.box(Vector3(lx, y + f * 2.7 + 1.55, z - bd * 0.5 + (c + 0.5) * bd / lcols), Vector3(0.05, 1.25, 0.85), Color("ffcf7a") if lit > 0.5 else Color("2c3e5a"), 0.0)
		_lod.box(Vector3(x + face * (bw * 0.5 + 0.6), y + 2.6, z), Vector3(1.2, 0.12, bd * 0.9), _c("accent"), 0.0)
	var fx := x + face * bw * 0.5
	# ground floor: shop with an arched opening, striped awning, goods and a sign board
	mk.box(Vector3(x, y + 0.5, z), Vector3(bw + 0.14, 1.0, bd + 0.14), col.darkened(0.22), 0.08)
	var shop_z := z + rng.randf_range(-bd * 0.15, bd * 0.15)
	mk.box(Vector3(fx, y + 1.0, shop_z), Vector3(0.14, 2.0, bd * 0.6), col.darkened(0.5), 0.0)
	mk.blob(Vector3(fx, y + 2.0, shop_z), Vector3(0.08, 0.5, bd * 0.3), col.darkened(0.5), 6, 3)
	var target: MeshKit = glow if rng.randf() < lit else mk
	target.box(Vector3(fx + face * 0.02, y + 0.95, shop_z), Vector3(0.06, 1.5, bd * 0.5), Color("ffcf7a") if target == glow else col.darkened(0.6), 0.0)
	var aw := _pick([_c("accent"), _c("prop"), Color("2fb5b5"), Color("e5487a")])
	for k in 6:
		var stripe := aw if k % 2 == 0 else Color("fff8ee")
		mk.box(Vector3.ZERO, Vector3(1.3, 0.12, bd * 0.16), stripe, 0.0, Transform3D(Basis(Vector3.BACK, -face * 0.32), Vector3(fx + face * 0.6, y + 2.6, z - bd * 0.4 + k * bd * 0.16)))
	# goods hanging under the awning (cloth strips / garlands)
	for k in 4:
		mk.box(Vector3(fx + face * 0.85, y + 2.05, z - bd * 0.3 + k * bd * 0.2), Vector3(0.04, 0.8, 0.3), _pick(w.build).lightened(0.2), 0.0)
	# sign board with "lettering" stripes
	var sign_c := _pick([_c("accent"), Color("e5487a"), Color("2fb5b5")])
	mk.box(Vector3(fx + face * 0.08, y + 3.15, z), Vector3(0.1, 0.62, bd * 0.7), sign_c, 0.0)
	for k in 4:
		mk.box(Vector3(fx + face * 0.14, y + 3.15, z - bd * 0.22 + k * bd * 0.15), Vector3(0.03, 0.22, bd * 0.09), Color("fff8ee"), 0.0)
	for f in range(1, floors):
		mk.box(Vector3(x, y + f * fh + 0.3, z), Vector3(bw + 0.12, 0.16, bd + 0.12), trim, 0.0)
	# upper floors: arched windows, shutters and jharokha balconies
	var cols := maxi(1, int(bd / 2.4))
	for f in range(1, floors):
		var jharokha_c := rng.randi() % cols if rng.randf() < 0.45 else -1
		for c in cols:
			var wz := z - bd * 0.5 + (c + 0.5) * bd / cols
			var wy := y + f * fh + 1.5
			if c == jharokha_c:
				# projecting covered balcony with a small dome roof and brackets
				mk.box(Vector3(fx + face * 0.5, wy - 0.75, wz), Vector3(1.0, 0.18, 1.6), trim, 0.05)
				for s: float in [-1.0, 1.0]:
					mk.box(Vector3(fx + face * 0.85, wy, wz + s * 0.72), Vector3(0.1, 1.4, 0.1), trim, 0.0)
					mk.box(Vector3.ZERO, Vector3(0.12, 0.5, 0.12), col.darkened(0.2), 0.0, Transform3D(Basis(Vector3.BACK, face * 0.7), Vector3(fx + face * 0.3, wy - 1.05, wz + s * 0.5)))
				mk.box(Vector3(fx + face * 0.5, wy + 0.75, wz), Vector3(1.1, 0.14, 1.7), trim, 0.03)
				mk.blob(Vector3(fx + face * 0.5, wy + 0.95, wz), Vector3(0.55, 0.42, 0.8), _c("roof"), 6, 4)
				var jt: MeshKit = glow if rng.randf() < lit else glass
				jt.box(Vector3(fx + face * 0.12, wy, wz), Vector3(0.04, 1.1, 1.1), Color("ffcf7a") if jt == glow else Color("2c3e5a"), 0.0)
				continue
			mk.box(Vector3(fx + face * 0.03, wy, wz), Vector3(0.1, 1.2, 1.0), trim, 0.0)
			mk.blob(Vector3(fx + face * 0.03, wy + 0.6, wz), Vector3(0.06, 0.3, 0.5), trim, 5, 2)
			var wt: MeshKit = glow if rng.randf() < lit * 0.8 else glass
			wt.box(Vector3(fx + face * 0.07, wy - 0.05, wz), Vector3(0.04, 1.0, 0.78), Color("ffcf7a") if wt == glow else Color("2c3e5a"), 0.0)
			wt.box(Vector3(fx + face * 0.07, wy + 0.5, wz), Vector3(0.04, 0.18, 0.56), Color("ffcf7a") if wt == glow else Color("2c3e5a"), 0.0)
			if rng.randf() < 0.3:
				for s: float in [-1.0, 1.0]:
					mk.box(Vector3(fx + face * 0.09, wy, wz + s * 0.62), Vector3(0.05, 1.1, 0.26), _pick([Color("2fb5b5"), _c("roof"), Color("ffa41b")]), 0.0)
			if rng.randf() < 0.3:
				mk.box(Vector3(fx + face * 0.3, wy - 0.68, wz), Vector3(0.5, 0.22, 0.95), Color("8b5a2b"), 0.0)
				mk.blob(Vector3(fx + face * 0.3, wy - 0.5, wz), Vector3(0.2, 0.18, 0.4), _c("leaf"), 7, 4)
	# rooftop: terrace parapet, water tank, chhatri pavilion or an onion dome
	var top := y + h
	mk.box(Vector3(x, top + 0.25, z), Vector3(bw + 0.3, 0.5, bd + 0.3), trim, 0.08)
	mk.box(Vector3(x, top + 0.05, z), Vector3(bw - 0.2, 0.2, bd - 0.2), col.darkened(0.1), 0.0)
	var r := rng.randf()
	if _lod and r < 0.6:
		_lod.blob(Vector3(x, top + 1.4, z), Vector3(bw * 0.28, bw * 0.32, bw * 0.28), _c("roof"), 6, 4)
	if r < 0.35:
		var cx := x - face * bw * 0.2
		for sx: float in [-0.7, 0.7]:
			for sz: float in [-0.7, 0.7]:
				mk.box(Vector3(cx + sx, top + 1.1, z + sz), Vector3(0.14, 1.6, 0.14), trim, 0.0)
		mk.box(Vector3(cx, top + 1.95, z), Vector3(1.9, 0.18, 1.9), trim, 0.04)
		mk.blob(Vector3(cx, top + 2.4, z), Vector3(0.95, 0.8, 0.95), _c("roof"), 8, 5)
		mk.cylinder(Vector3(cx, top + 3.3, z), 0.04, 0.4, _c("accent"), 5)
	elif r < 0.6:
		mk.cylinder(Vector3(x, top + 0.9, z), 0.5 * bw * 0.25 + 0.5, 0.8, trim, 8, false)
		mk.blob(Vector3(x, top + 2.0, z), Vector3(bw * 0.3, bw * 0.36, bw * 0.3), _pick(w.build).lightened(0.15), 8, 5)
		mk.cylinder(Vector3(x, top + 2.0 + bw * 0.38, z), 0.06, 0.6, _c("accent"), 5)
	else:
		mk.cylinder(Vector3(x + face * bw * 0.15, top + 1.0, z + bd * 0.2), 0.55, 1.1, Color("2a2a2e"), 7)
		mk.cylinder(Vector3(x + face * bw * 0.15, top + 0.3, z + bd * 0.2), 0.08, 0.6, Color("2a2a2e"), 5)
	# laundry line on some roofs
	if rng.randf() < 0.4:
		var a := Vector3(x - bw * 0.4, top + 1.3, z - bd * 0.35)
		var b := Vector3(x + bw * 0.4, top + 1.3, z + bd * 0.35)
		_rope(mk, a, b, 0.2, Color("ddd"), 4)
		for k in 4:
			var p := a.lerp(b, 0.2 + k * 0.2)
			mk.box(Vector3(p.x, p.y - 0.35, p.z), Vector3(0.45, 0.6, 0.04), _pick(w.build).lightened(0.25), 0.0)

func _build_side(side: float, variant: int) -> ArrayMesh:
	var body := MeshKit.new()
	var glass := MeshKit.new()
	var glow := MeshKit.new()
	glow.ao_bottom = 1.0
	var L := SEG_LEN
	var face := -side
	var open_view := variant == SIDE_VARIANTS - 1
	var z := -2.0
	while z > -L + 4.0:
		var len_ := rng.randf_range(9.0, 15.0)
		len_ = minf(len_, L + z - 1.0)
		if len_ < 6.0:
			break
		var gap := rng.randf_range(2.2, 3.4)
		var cz := z - len_ * 0.5
		var inner := 4.6 + gap
		var depth := rng.randf_range(7.0, 10.5)
		var cx := side * (inner + depth * 0.5)
		var top_y := rng.randf_range(-1.0, 0.3)
		_island(body, cx, cz, depth * 0.62, len_ * 0.55, top_y)
		if open_view:
			# a market square: chai stall, parasols, trees, crates
			_chai_stall(body, glow, side * (inner + 1.8), top_y, cz + len_ * 0.2)
			_parasol(body, side * (inner + 4.0), top_y, cz - len_ * 0.25, _pick(w.build))
			for k in 2:
				_tree(body, cx + rng.randf_range(-1.5, 2.5) * side, top_y, cz + rng.randf_range(-len_ * 0.35, len_ * 0.35), rng.randf_range(0.9, 1.3))
			body.box(Vector3(side * (inner + 1.0), top_y + 0.35, cz - len_ * 0.1), Vector3(0.8, 0.7, 0.8), Color("c98b4d"), 0.06)
		else:
			var n := 1 if len_ < 11.0 else 2
			var bz := cz + len_ * 0.5 - 0.8
			for b in n:
				var bd := (len_ - 1.6) / n - 0.4
				var bw := rng.randf_range(4.5, maxf(4.6, depth - 1.0))
				var floors := rng.randi_range(2, 5)
				var bx := side * (inner + 0.8 + bw * 0.5)
				_building(body, glass, glow, bx, top_y, bz - bd * 0.5, bw, bd, floors, face)
				bz -= bd + 0.4
			if rng.randf() < 0.5:
				_tree(body, side * (inner + 0.5), top_y, cz + len_ * 0.42, 0.8)
		if rng.randf() < 0.35 and not open_view:
			body.box(Vector3(side * (4.6 + gap * 0.5), -0.2, cz), Vector3(gap + 0.6, 0.25, 1.6), _c("deck").darkened(0.1), 0.06)
			_garland(body, Vector3(side * 4.5, 1.0, cz + 0.8), Vector3(side * (4.6 + gap), 1.0, cz + 0.8), 0.4, 8)
		# lantern strings from the railing out to the buildings
		if rng.randf() < 0.55:
			var a := Vector3(side * 4.3, 5.2, cz)
			var b := Vector3(side * (inner + 0.6), 6.4, cz - 2.0)
			var pts := _rope(body, a, b, 0.6, Color("3b2a1a"), 6)
			_lanterns(body, glow, pts, 2, float(w.lit))
		z -= len_ + rng.randf_range(1.0, 4.0)
	if variant % 2 == 0:
		var mx := side * rng.randf_range(34.0, 48.0)
		var mz := -L * 0.5
		var my := rng.randf_range(-5.0, 3.0)
		_island(body, mx, mz, 9.0, 11.0, my)
		_landmark(body, glass, glow, mx, my, mz)
	return _finish(body, glass, glow)

func _landmark(mk: MeshKit, glass: MeshKit, glow: MeshKit, x: float, y: float, z: float) -> void:
	var r := rng.randi() % 3
	var stone := _c("trim").darkened(0.08)
	if _lod:
		_lod.box(Vector3(x, y + 3.0, z), Vector3(10, 6, 8), stone, 0.0)
		_lod.blob(Vector3(x, y + 8.5, z), Vector3(3.0, 3.3, 3.0), _c("roof"), 8, 5)
	if r == 0:
		# palace pavilion with a big onion dome and four little domes
		mk.box(Vector3(x, y + 3.0, z), Vector3(11, 6, 9), stone, 0.4)
		for k in 5:
			mk.box(Vector3(x - 4.0 + k * 2.0, y + 2.6, z - 4.55), Vector3(0.12, 2.4, 1.2), stone.darkened(0.3), 0.0)
		mk.cylinder(Vector3(x, y + 6.8, z), 2.6, 1.6, stone, 14)
		mk.blob(Vector3(x, y + 9.4, z), Vector3(3.2, 3.4, 3.2), _c("roof"), 10, 6)
		mk.cylinder(Vector3(x, y + 13.0, z), 0.12, 1.4, _c("accent"), 6)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				mk.cylinder(Vector3(x + sx * 4.8, y + 7.0, z + sz * 3.8), 0.5, 2.0, stone, 8)
				mk.blob(Vector3(x + sx * 4.8, y + 8.5, z + sz * 3.8), Vector3(0.8, 0.9, 0.8), _c("accent"), 6, 4)
		glow.box(Vector3(x, y + 2.0, z - 4.52), Vector3(2.0, 2.8, 0.05), Color("ffcf7a"), 0.0)
	elif r == 1:
		# tall clock-and-bell tower
		mk.box(Vector3(x, y + 8.0, z), Vector3(3.6, 16, 3.6), _pick(w.build), 0.3)
		for k in 4:
			mk.box(Vector3(x, y + 3.0 + k * 3.6, z), Vector3(3.9, 0.3, 3.9), stone, 0.05)
		mk.cylinder(Vector3.ZERO, 1.0, 0.12, stone, 16, true, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, y + 13.5, z - 1.85)))
		mk.box(Vector3(x, y + 16.6, z), Vector3(4.2, 0.4, 4.2), stone, 0.08)
		mk.blob(Vector3(x, y + 18.0, z), Vector3(1.9, 1.8, 1.9), _c("roof"), 12, 8)
		glow.blob(Vector3(x, y + 13.5, z - 1.9), Vector3(0.8, 0.8, 0.05), Color("fff1c2"), 12, 6)
	else:
		# step-well garden: terraced steps around a pool with a banyan tree
		for k in 4:
			mk.box(Vector3(x, y + 0.3 + k * 0.5, z), Vector3(12 - k * 2.2, 0.5, 10 - k * 2.0), stone.darkened(0.05 * k), 0.1)
		glass.box(Vector3(x, y + 2.05, z), Vector3(3.0, 0.1, 2.4), _c("water").lightened(0.2), 0.0)
		_tree(mk, x + 4.5, y + 0.5, z + 3.0, 2.0)
		_tree(mk, x - 4.0, y + 0.5, z - 3.0, 1.6)

func _build_far() -> void:
	var body := MeshKit.new()
	var col := _c("sky_horizon").darkened(0.25)
	for k in 26:
		var an := lerpf(-1.4, 1.4, k / 25.0) + rng.randf_range(-0.04, 0.04)
		var r := rng.randf_range(240.0, 330.0)
		var x := sin(an) * r
		var z := -cos(an) * r
		var wdt := rng.randf_range(18.0, 40.0)
		var c := col.lerp(_c("sky_top"), rng.randf() * 0.35)
		var y0 := rng.randf_range(-36.0, -12.0)
		body.blob(Vector3(x, y0, z), Vector3(wdt * 0.6, 12.0, wdt * 0.45), c.darkened(0.1), 10, 6)
		var hh := rng.randf_range(8.0, 26.0)
		body.box(Vector3(x, y0 + hh * 0.5 + 6.0, z), Vector3(wdt * 0.45, hh, wdt * 0.3), c, 1.5)
		var kind := rng.randi() % 3
		if kind == 0:
			body.blob(Vector3(x, y0 + hh + 6.0 + wdt * 0.12, z), Vector3(wdt * 0.16, wdt * 0.2, wdt * 0.16), c.lightened(0.08), 10, 6)
			body.cylinder(Vector3(x, y0 + hh + 6.0 + wdt * 0.34, z), 0.4, 3.0, c.lightened(0.1), 5)
		elif kind == 1:
			for sx: float in [-1.0, 1.0]:
				body.cylinder(Vector3(x + sx * wdt * 0.2, y0 + hh * 0.7 + 6.0, z), 1.2, hh * 1.4, c.lightened(0.05), 6, true, Transform3D.IDENTITY, 0.8)
				body.blob(Vector3(x + sx * wdt * 0.2, y0 + hh * 1.4 + 6.5, z), Vector3(1.8, 2.2, 1.8), c.lightened(0.1), 8, 5)
		else:
			body.cylinder(Vector3(x, y0 + hh + 9.0, z), wdt * 0.18, wdt * 0.5, c.lightened(0.06), 8, true, Transform3D.IDENTITY, 0.3)
	var m := ArrayMesh.new()
	body.commit(m)
	m.surface_set_material(0, mat_far)
	meshes.far = m
	var sea := PlaneMesh.new()
	sea.size = Vector2(1200, 1200)
	var sea_mat := ShaderMaterial.new()
	sea_mat.shader = load("res://shaders/sea.gdshader")
	sea_mat.set_shader_parameter("deep", _c("water").darkened(0.25))
	sea_mat.set_shader_parameter("shallow", _c("water").lightened(0.2))
	sea_mat.set_shader_parameter("horizon", _c("fog"))
	sea.material = sea_mat
	meshes.sea = sea
	# kites for the festival district: little diamond sails with tails, drawn in a separate mesh
	if int(w.kites) > 0:
		var kk := MeshKit.new()
		kk.ao_bottom = 1.0
		for k in int(w.kites):
			var an := lerpf(-1.2, 1.2, rng.randf())
			var r2 := rng.randf_range(60.0, 180.0)
			var p := Vector3(sin(an) * r2, rng.randf_range(18.0, 60.0), -cos(an) * r2)
			var colk := _pick([Color("ff3e8a"), Color("ffd23f"), Color("2fb5b5"), Color("ff6f3c"), Color("6c63d9"), Color("9be564")])
			kk.box(Vector3.ZERO, Vector3(2.0, 2.0, 0.08), colk, 0.0, Transform3D(Basis(Vector3.BACK, PI / 4).scaled(Vector3(1, 1.3, 1)), p))
			for t in 4:
				kk.box(Vector3(p.x + sin(t * 1.3) * 0.4, p.y - 1.9 - t * 0.7, p.z), Vector3(0.3, 0.5, 0.05), colk.lightened(0.3), 0.0)
		var km := ArrayMesh.new()
		kk.commit(km)
		var kmat := ShaderMaterial.new()
		kmat.shader = load("res://shaders/toy.gdshader")
		kmat.set_shader_parameter("curve_scale", 0.0)
		kmat.set_shader_parameter("rim_amount", 0.0)
		kmat.set_shader_parameter("gradient", 0.0)
		km.surface_set_material(0, kmat)
		meshes.kites = km
