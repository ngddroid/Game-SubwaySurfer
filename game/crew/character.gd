class_name Character
extends Node3D
## A courier as a "vinyl toy" figure: smooth rigid parts on a small joint hierarchy, animated in code
## (docs/MASTER_GAME_PLAN.md §10). Faces -Z (the running direction); the chase camera sees the back and the bag.

var def := {}
var mat: Material
var glow_mat: Material

var body: Node3D           # hips; bob and roll pivot
var chest: Node3D
var head: Node3D
var tail: Node3D           # ponytail / braid / scarf end (spring)
var arm_l: Node3D
var arm_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D
var hip_l: Node3D
var hip_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var eyes: Node3D
var prop_spin: Node3D      # propeller cap
var glider: Node3D

const HIP_Y := 0.74
var phase := 0.0
var blink_t := 2.0
var lean := 0.0
var tail_angle := Vector2.ZERO
var tail_vel := Vector2.ZERO
var roll_spin := 0.0
var idle_t := 0.0
var wave_t := -1.0
var cheer_t := -1.0
var demo_kind := ""
var demo_t := -1.0

# Expressive couriers (docs/MASTER_PLAN_V2.md N30): faces react, bodies squash and stretch, short reaction moves
var expr := ""                  # "", "surprise", "happy"
var expr_t := 0.0
var _mouth_bone := -1
var _mouth_o_bone := -1
var _mouth_o := 0.0             # 0 = the courier's own grin, 1 = surprised "O"
var _eye_open := 1.0            # wide 1.18 (surprise) .. 0.55 (happy squint)
var squash := 1.0
var _squash_v := 0.0
var _was_air := false
var base_scale := 1.0
var react_kind := ""
var react_t := -1.0
var _head_bone := -1

func build(d: Dictionary, toy: Material, glow: Material) -> void:
	def = d
	mat = toy
	glow_mat = glow
	for c in get_children():
		c.queue_free()
	skel = null
	prop_spin = null
	tail = null
	var s: float = d.get("scale", 1.0)
	scale = Vector3.ONE * s
	base_scale = s
	squash = 1.0
	_mouth_bone = -1
	_mouth_o_bone = -1
	var model := "res://crew/models/%s.glb" % d.get("id", "")
	if ResourceLoader.exists(model):
		_build_skinned(model, toy)
		return
	body = _node(self, Vector3(0, HIP_Y, 0))
	chest = _node(body, Vector3(0, 0.06, 0))
	head = _node(chest, Vector3(0, 0.7, 0))
	head.scale = Vector3.ONE * 1.2
	arm_l = _node(chest, Vector3(-0.3, 0.5, 0))
	arm_r = _node(chest, Vector3(0.3, 0.5, 0))
	elbow_l = _node(arm_l, Vector3(0, -0.27, 0))
	elbow_r = _node(arm_r, Vector3(0, -0.27, 0))
	hip_l = _node(body, Vector3(-0.13, 0.0, 0))
	hip_r = _node(body, Vector3(0.13, 0.0, 0))
	knee_l = _node(hip_l, Vector3(0, -0.34, 0))
	knee_r = _node(hip_r, Vector3(0, -0.34, 0))
	_build_hips()
	_build_torso()
	_build_head()
	for side: float in [-1.0, 1.0]:
		_build_arm(side)
		_build_leg(side)

# ------------------------------------------------------------------ skinned couriers (Blender: tools/blender/crew.py)
# The joint Node3Ds above stay as invisible pose holders (the pose code writes to them exactly as before); every frame
# their rotations are copied onto the skeleton. A holder's local rotation E is in axis-aligned "parent joint" space
# with the limb hanging straight down, so for bone i:  local pose = Gr_p^-1 * C_p^-1 * E_i * C_i * Gr_i
# (Gr = global rest basis of the bone, C = rest correction that swings the modelled A-pose arms down).

## Palette cells, in the order of the UV cells written by crew.py (PAL there).
const PALETTE_KEYS := ["skin", "hair", "top", "top2", "bottom", "shoe", "shoe2", "bag", "acc", "eyes", "white", "dark", "blush", "hat", "metal", "mouth"]
const BONE_MAP := {hips = "body", chest = "chest", head = "head", eyes = "eyes", tail = "tail", prop = "prop_spin",
	upperarm_L = "arm_l", upperarm_R = "arm_r", forearm_L = "elbow_l", forearm_R = "elbow_r",
	thigh_L = "hip_l", thigh_R = "hip_r", shin_L = "knee_l", shin_R = "knee_r"}

var skel: Skeleton3D
var _bones: Array = []          # [bone index, holder node, parent bone index]
var _gr: Array[Basis] = []      # global rest basis per bone
var _corr: Array[Basis] = []    # accumulated rest correction per bone
var _root_bone := -1
var _root_rest := Vector3.ZERO
var _eye_bone := -1
var _eye_axes := Vector3.ZERO   # how much each local axis of the eyes bone lies along "up"

func _build_skinned(path: String, toy: Material) -> void:
	body = _node(self, Vector3(0, HIP_Y, 0))
	chest = _node(body, Vector3(0, 0.06, 0))
	head = _node(chest, Vector3(0, 0.7, 0))
	arm_l = _node(chest, Vector3(-0.3, 0.5, 0))
	arm_r = _node(chest, Vector3(0.3, 0.5, 0))
	elbow_l = _node(arm_l, Vector3(0, -0.27, 0))
	elbow_r = _node(arm_r, Vector3(0, -0.27, 0))
	hip_l = _node(body, Vector3(-0.13, 0.0, 0))
	hip_r = _node(body, Vector3(0.13, 0.0, 0))
	knee_l = _node(hip_l, Vector3(0, -0.34, 0))
	knee_r = _node(hip_r, Vector3(0, -0.34, 0))
	eyes = _node(head, Vector3.ZERO)
	var scn: Node3D = (load(path) as PackedScene).instantiate()
	add_child(scn)
	var found := scn.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		push_error("crew: no skeleton in " + path)
		return
	skel = found[0]
	if def.get("hair_style", "") in ["ponytail", "braid"] and skel.find_bone("tail") >= 0:
		tail = _node(head, Vector3(0, 0.1, 0.3))
	if def.get("hat", "") == "propeller" and skel.find_bone("prop") >= 0:
		prop_spin = _node(head, Vector3(0, 0.4, 0))
	# material: palette from the outfit + the character lighting of this district's kit
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/crew.gdshader")
	if toy is ShaderMaterial:
		for p in ["roughness_value", "specular_value", "rim_amount", "rim_tint"]:
			var v: Variant = (toy as ShaderMaterial).get_shader_parameter(p)
			if v != null:
				m.set_shader_parameter(p, v)
	m.set_shader_parameter("palette", _palette_texture())
	mat = m
	for mi: MeshInstance3D in scn.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# bones
	var n := skel.get_bone_count()
	_gr.resize(n)
	_corr.resize(n)
	for i in n:
		_gr[i] = skel.get_bone_global_rest(i).basis.orthonormalized()
		_corr[i] = Basis.IDENTITY
	for i in n:
		var bname := skel.get_bone_name(i)
		if bname.begins_with("upperarm_"):
			# swing the modelled A-pose arm to hang straight down; children inherit the correction
			var child := skel.find_bone(bname.replace("upperarm_", "forearm_"))
			var dir := (skel.get_bone_global_rest(child).origin - skel.get_bone_global_rest(i).origin).normalized()
			var c := Basis(Quaternion(dir, Vector3.DOWN))
			_corr[i] = c
			if child >= 0:
				_corr[child] = c
	_bones.clear()
	for bname: String in BONE_MAP:
		var i := skel.find_bone(bname)
		var holder: Node3D = get(BONE_MAP[bname])
		if i < 0 or holder == null:
			continue
		_bones.append([i, holder, skel.get_bone_parent(i)])
		if bname == "hips":
			_root_bone = i
			_root_rest = skel.get_bone_rest(i).origin
		if bname == "eyes":
			_eye_bone = i
			for k in 3:
				_eye_axes[k] = pow(_gr[i][k].dot(Vector3.UP), 2.0)
	_mouth_bone = skel.find_bone("mouth")
	_mouth_o_bone = skel.find_bone("mouth_o")
	_head_bone = skel.find_bone("head")
	_drive_bones()

func _pal_color(key: String) -> Color:
	var robot: bool = def.get("robot", false)
	match key:
		"white":
			return Color("fbfdff")
		"dark":
			return Color("1d1f29")
		"blush":
			return Color("ff8a8a")
		"mouth":
			return Color("6e1f2b")
		"hat":
			if def.has("hat_color"):
				return def.hat_color
			return {"bucket": Color("f5f5f4"), "propeller": Color("3b82f6")}.get(def.get("hat", ""), _c("acc"))
		"metal":
			return _c("bottom").lightened(0.25) if robot else Color("b8c2cf")
	return def.get(key, Color.WHITE)

func _palette_texture() -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	for i in PALETTE_KEYS.size():
		var key: String = PALETTE_KEYS[i]
		var col := _pal_color(key)
		col.a = 1.0
		if key == "eyes" and def.get("robot", false):
			col.a = 0.2                       # robot eyes and lamps glow
		if key == "acc" and def.get("glow_hands", false):
			col.a = 0.45                      # forge-hot gloves and lenses glow
		img.set_pixel(i % 4, i / 4, col)
	return ImageTexture.create_from_image(img)

func _drive_bones() -> void:
	if skel == null:
		return
	for b: Array in _bones:
		var i: int = b[0]
		var holder: Node3D = b[1]
		var p: int = b[2]
		var e := Basis(holder.quaternion)
		var local: Basis
		if p < 0:
			local = e * _corr[i] * _gr[i]
		else:
			local = _gr[p].inverse() * _corr[p].inverse() * e * _corr[i] * _gr[i]
		skel.set_bone_pose_rotation(i, local.get_rotation_quaternion())
	if _root_bone >= 0:
		skel.set_bone_pose_position(_root_bone, _root_rest + Vector3(0, body.position.y - HIP_Y, 0))
	if _eye_bone >= 0:
		var bl := eyes.scale.y
		var wide := clampf(_eye_open, 1.0, 1.3)
		skel.set_bone_pose_scale(_eye_bone, Vector3(lerpf(wide, bl, _eye_axes.x), lerpf(wide, bl, _eye_axes.y), lerpf(wide, bl, _eye_axes.z)))
	# grin <-> "O" swap: a shape scaled to ~0 collapses to its bone origin, hidden inside the head
	if _mouth_bone >= 0:
		skel.set_bone_pose_scale(_mouth_bone, Vector3.ONE * maxf(0.02, 1.0 - _mouth_o))
	if _mouth_o_bone >= 0:
		skel.set_bone_pose_scale(_mouth_o_bone, Vector3.ONE * maxf(0.02, _mouth_o))

func _node(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	parent.add_child(n)
	return n

func _mesh(parent: Node3D, build_fn: Callable, glow := false) -> MeshInstance3D:
	var mk := MeshKit.new()
	mk.ao_bottom = 0.78
	build_fn.call(mk)
	var mi := MeshInstance3D.new()
	var m := mk.commit()
	m.surface_set_material(0, glow_mat if glow else mat)
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _c(key: String) -> Color:
	return def.get(key, Color.WHITE)

# ------------------------------------------------------------------ parts

func _build_hips() -> void:
	_mesh(body, func(mk: MeshKit) -> void:
		mk.blob(Vector3(0, 0.03, 0), Vector3(0.27, 0.16, 0.19), _c("bottom"), 16, 9)
		)

func _build_torso() -> void:
	var robot: bool = def.get("robot", false)
	var furry: bool = def.get("furry", false)
	_mesh(chest, func(mk: MeshKit) -> void:
		if robot:
			mk.box(Vector3(0, 0.3, 0), Vector3(0.48, 0.5, 0.32), _c("top"), 0.12)
			mk.box(Vector3(0, 0.3, -0.17), Vector3(0.3, 0.22, 0.04), _c("bottom"), 0.04)
			mk.blob(Vector3(0, 0.56, 0), Vector3(0.1, 0.06, 0.1), _c("bottom"), 10, 6)
		else:
			mk.blob(Vector3(0, 0.3, 0), Vector3(0.28, 0.33, 0.2), _c("top"), 18, 10)
			if furry:
				for k in 7:
					var an := TAU * k / 7.0
					mk.blob(Vector3(cos(an) * 0.2, 0.42 + sin(an * 2.0) * 0.05, sin(an) * 0.14), Vector3(0.1, 0.1, 0.1), _c("top").lightened(0.05), 8, 5)
			# collar / scarf ring
			mk.blob(Vector3(0, 0.55, 0), Vector3(0.17, 0.06, 0.14), _c("top2"), 14, 6)
			# jacket zip and trim
			mk.box(Vector3(0, 0.3, -0.172), Vector3(0.025, 0.36, 0.012), _c("top").darkened(0.25), 0.0)
			mk.blob(Vector3(-0.12, 0.36, -0.15), Vector3(0.05, 0.05, 0.02), _c("top2"), 8, 5)
			mk.blob(Vector3(0, 0.03, 0), Vector3(0.24, 0.05, 0.17), _c("top2"), 14, 5)
		_back_item(mk)
		)

func _back_item(mk: MeshKit) -> void:
	match def.get("extra", ""):
		"satchel":
			mk.box(Vector3(0.05, 0.22, 0.2), Vector3(0.36, 0.3, 0.13), _c("bag"), 0.06)
			mk.box(Vector3(0.05, 0.3, 0.27), Vector3(0.37, 0.12, 0.03), _c("bag").darkened(0.2), 0.02)
			mk.blob(Vector3(0.05, 0.22, 0.275), Vector3(0.06, 0.06, 0.02), _c("acc"), 10, 6)
			# strap over the shoulder (back side)
			mk.box(Vector3.ZERO, Vector3(0.05, 0.5, 0.025), _c("bag").darkened(0.15), 0.0, Transform3D(Basis(Vector3.BACK, 0.6), Vector3(-0.08, 0.38, 0.19)))
		"backpack", "tank":
			mk.box(Vector3(0, 0.3, 0.2), Vector3(0.36, 0.42, 0.16), _c("bag"), 0.08)
			mk.box(Vector3(0, 0.18, 0.29), Vector3(0.26, 0.14, 0.04), _c("acc"), 0.03)
		"umbrella":
			mk.box(Vector3(0, 0.3, 0.19), Vector3(0.32, 0.38, 0.12), _c("bag"), 0.06)
			mk.cylinder(Vector3(0.1, 0.62, 0.22), 0.03, 0.8, Color("3f2a1d"), 6)
			mk.blob(Vector3(0.1, 1.02, 0.22), Vector3(0.24, 0.1, 0.24), _c("acc"), 12, 6)
		"screen":
			mk.box(Vector3(0, 0.3, 0.19), Vector3(0.3, 0.36, 0.1), _c("bottom"), 0.06)
		"scarf":
			mk.blob(Vector3(0, 0.55, 0), Vector3(0.21, 0.08, 0.17), _c("acc"), 14, 6)
		"apron":
			mk.box(Vector3(0, 0.15, -0.18), Vector3(0.36, 0.5, 0.03), _c("top2"), 0.02)
			mk.box(Vector3(0, 0.3, 0.19), Vector3(0.3, 0.3, 0.1), _c("bag"), 0.05)
		"headphones":
			mk.box(Vector3(0, 0.3, 0.19), Vector3(0.34, 0.36, 0.12), _c("bag"), 0.06)

func _build_head() -> void:
	var robot: bool = def.get("robot", false)
	var hair: Color = _c("hair")
	_mesh(head, func(mk: MeshKit) -> void:
		if robot:
			mk.box(Vector3(0, 0.0, 0), Vector3(0.5, 0.44, 0.44), _c("top"), 0.14)
			mk.box(Vector3(0, 0.0, -0.215), Vector3(0.4, 0.3, 0.03), Color("0f172a"), 0.04)
		else:
			mk.blob(Vector3(0, 0.0, 0), Vector3(0.26, 0.27, 0.25), _c("skin"), 20, 12)
			for sx: float in [-1.0, 1.0]:
				mk.blob(Vector3(sx * 0.255, -0.01, 0.02), Vector3(0.05, 0.07, 0.04), _c("skin"), 8, 5)
			_hair(mk, hair)
		_hat(mk)
		)
	eyes = _node(head, Vector3(0, 0.02, 0))
	_mesh(eyes, func(mk: MeshKit) -> void:
		if robot:
			for sx: float in [-1.0, 1.0]:
				mk.box(Vector3(sx * 0.09, 0.01, -0.235), Vector3(0.09, 0.11, 0.02), _c("eyes"), 0.0)
			mk.box(Vector3(0, -0.09, -0.235), Vector3(0.14, 0.025, 0.02), _c("eyes"), 0.0)
		else:
			for sx: float in [-1.0, 1.0]:
				mk.blob(Vector3(sx * 0.098, 0.0, -0.212), Vector3(0.058, 0.072, 0.03), Color("fbfdff"), 12, 8)
				mk.blob(Vector3(sx * 0.094, -0.006, -0.236), Vector3(0.036, 0.048, 0.012), _c("eyes"), 10, 6)
				mk.blob(Vector3(sx * 0.094, -0.008, -0.245), Vector3(0.018, 0.024, 0.006), Color("0b0b12"), 8, 5)
				mk.blob(Vector3(sx * 0.094 + 0.014, 0.018, -0.25), Vector3(0.012, 0.013, 0.004), Color.WHITE, 6, 4)
		, robot)
	if not robot:
		_mesh(head, func(mk: MeshKit) -> void:
			for sx: float in [-1.0, 1.0]:
				mk.box(Vector3.ZERO, Vector3(0.085, 0.022, 0.02), _c("hair").darkened(0.15), 0.0, Transform3D(Basis(Vector3.BACK, sx * -0.18), Vector3(sx * 0.1, 0.115, -0.228)))
				mk.blob(Vector3(sx * 0.155, -0.075, -0.19), Vector3(0.045, 0.028, 0.02), Color("ff8a8a"), 8, 5)
			# a happy open smile: dark mouth arc with a little tongue
			for k in 7:
				var a := lerpf(-1.05, 1.05, k / 6.0)
				var px := sin(a) * 0.055
				var py := -0.098 - cos(a) * 0.03
				mk.box(Vector3.ZERO, Vector3(0.026, 0.022, 0.016), Color("6e1f2b"), 0.0, Transform3D(Basis(Vector3.BACK, a), Vector3(px, py, -0.238)))
			mk.blob(Vector3(0, -0.122, -0.234), Vector3(0.026, 0.012, 0.01), Color("ff8a8a"), 8, 4)
			mk.blob(Vector3(0, -0.04, -0.252), Vector3(0.025, 0.02, 0.016), _c("skin").darkened(0.08), 8, 5)
			)
	if def.get("hair_style", "") in ["ponytail", "braid"] or def.get("extra", "") == "scarf":
		tail = _node(head, Vector3(0, 0.12 if def.get("hair_style", "") == "ponytail" else -0.05, 0.24))
		_mesh(tail, func(mk: MeshKit) -> void:
			var col := _c("acc") if def.get("extra", "") == "scarf" and def.get("hair_style", "") == "fluff" else hair
			mk.blob(Vector3(0, -0.12, 0.06), Vector3(0.08, 0.16, 0.08), col, 10, 7)
			mk.blob(Vector3(0, -0.3, 0.1), Vector3(0.06, 0.1, 0.06), col, 8, 6)
			mk.blob(Vector3(0, 0.0, 0.0), Vector3(0.05, 0.04, 0.05), _c("acc"), 8, 5)
			)
	if def.get("hat", "") == "propeller":
		prop_spin = _node(head, Vector3(0, 0.36, 0))
		_mesh(prop_spin, func(mk: MeshKit) -> void:
			mk.box(Vector3(0, 0.03, 0), Vector3(0.5, 0.02, 0.07), Color("fde047"), 0.0)
			mk.box(Vector3(0, 0.03, 0), Vector3(0.07, 0.02, 0.5), Color("ef4444"), 0.0)
			)

func _hair(mk: MeshKit, hair: Color) -> void:
	match def.get("hair_style", ""):
		"ponytail", "braid", "bob", "short", "curly", "spiky":
			mk.blob(Vector3(0, 0.07, 0.03), Vector3(0.275, 0.24, 0.26), hair, 18, 10)
			mk.blob(Vector3(0, 0.16, -0.12), Vector3(0.22, 0.09, 0.15), hair, 14, 8)
			for k in 3:
				mk.blob(Vector3(-0.1 + k * 0.1, 0.17 - absf(k - 1) * 0.02, -0.2), Vector3(0.075, 0.06, 0.05), hair, 8, 5)
			if def.hair_style == "bob":
				for sx: float in [-1.0, 1.0]:
					mk.blob(Vector3(sx * 0.21, -0.08, 0.02), Vector3(0.09, 0.17, 0.2), hair, 10, 7)
			if def.hair_style == "curly":
				for k in 9:
					var an := TAU * k / 9.0
					mk.blob(Vector3(cos(an) * 0.2, 0.18 + sin(an * 3.0) * 0.03, sin(an) * 0.18 + 0.03), Vector3(0.09, 0.09, 0.09), hair, 8, 5)
			if def.hair_style == "spiky":
				for k in 6:
					mk.cylinder(Vector3(-0.15 + k * 0.06, 0.3, 0.02 + (k % 2) * 0.06), 0.06, 0.16, hair, 5, true, Transform3D.IDENTITY, 0.005)
		"fluff":
			for k in 10:
				var an := TAU * k / 10.0
				mk.blob(Vector3(cos(an) * 0.19, 0.12 + sin(an * 2.0) * 0.04, sin(an) * 0.17 + 0.03), Vector3(0.11, 0.11, 0.11), hair, 8, 5)

func _hat(mk: MeshKit) -> void:
	var acc := _c("acc")
	match def.get("hat", ""):
		"goggles":
			mk.blob(Vector3(0, 0.19, 0), Vector3(0.285, 0.05, 0.27), Color("22252e"), 16, 5)
			for sx: float in [-1.0, 1.0]:
				mk.cylinder(Vector3.ZERO, 0.085, 0.08, acc, 14, true, Transform3D(Basis(Vector3.RIGHT, PI / 2 - 0.35), Vector3(sx * 0.1, 0.21, -0.22)))
		"bucket":
			var hc: Color = def.get("hat_color", Color("f5f5f4"))
			mk.cylinder(Vector3(0, 0.22, 0.02), 0.25, 0.16, hc, 16, true, Transform3D.IDENTITY, 0.22)
			mk.cylinder(Vector3(0, 0.15, 0.02), 0.37, 0.03, hc.darkened(0.08), 16, true)
		"propeller":
			mk.blob(Vector3(0, 0.15, 0.0), Vector3(0.27, 0.17, 0.27), Color("3b82f6"), 16, 8)
			mk.cylinder(Vector3(0, 0.33, 0), 0.025, 0.08, Color("e5e7eb"), 6)
			mk.box(Vector3(0, 0.08, -0.25), Vector3(0.3, 0.03, 0.14), Color("ef4444"), 0.01)
		"hood":
			mk.blob(Vector3(0, 0.06, 0.06), Vector3(0.3, 0.3, 0.29), _c("top"), 16, 10)
		"antenna":
			mk.cylinder(Vector3(0, 0.32, 0), 0.015, 0.2, Color("94a3b8"), 6)
			mk.blob(Vector3(0, 0.44, 0), Vector3(0.045, 0.045, 0.045), acc, 8, 5)
		"beanie":
			mk.blob(Vector3(0, 0.17, 0.02), Vector3(0.26, 0.18, 0.25), acc, 16, 8)
			mk.blob(Vector3(0, 0.37, 0.02), Vector3(0.07, 0.07, 0.07), Color.WHITE, 8, 5)
		"fishbowl":
			pass
		"welder":
			mk.blob(Vector3(0, 0.19, 0), Vector3(0.285, 0.05, 0.27), Color("292524"), 16, 5)
			for sx: float in [-1.0, 1.0]:
				mk.cylinder(Vector3.ZERO, 0.08, 0.07, Color("1c1917"), 12, true, Transform3D(Basis(Vector3.RIGHT, PI / 2 - 0.35), Vector3(sx * 0.1, 0.21, -0.22)))
	match def.get("extra", ""):
		"headphones":
			mk.blob(Vector3(0, 0.27, 0.02), Vector3(0.3, 0.04, 0.06), Color("111827"), 12, 5)
			for sx: float in [-1.0, 1.0]:
				mk.blob(Vector3(sx * 0.27, 0.0, 0.02), Vector3(0.07, 0.11, 0.1), Color("ef4444"), 10, 6)

func _build_arm(side: float) -> void:
	var sh := arm_l if side < 0.0 else arm_r
	var el := elbow_l if side < 0.0 else elbow_r
	var sleeve := _c("top")
	var skin := _c("skin")
	_mesh(sh, func(mk: MeshKit) -> void:
		mk.limb(Vector3(0, -0.02, 0), Vector3(0, -0.24, 0), 0.1, sleeve, 12, 7)
		)
	var glow_hands: bool = def.get("glow_hands", false)
	_mesh(el, func(mk: MeshKit) -> void:
		mk.limb(Vector3(0, 0, 0), Vector3(0, -0.2, 0), 0.07, skin if not def.get("robot", false) else _c("bottom"), 10, 6)
		mk.blob(Vector3(0, -0.29, -0.01), Vector3(0.095, 0.095, 0.09), _c("acc") if glow_hands else (skin if not def.get("robot", false) else _c("top")), 10, 7)
		)

func _build_leg(side: float) -> void:
	var hip := hip_l if side < 0.0 else hip_r
	var knee := knee_l if side < 0.0 else knee_r
	_mesh(hip, func(mk: MeshKit) -> void:
		mk.limb(Vector3(0, 0, 0), Vector3(0, -0.3, 0), 0.118, _c("bottom"), 12, 7)
		)
	var flippers: bool = def.get("hat", "") == "fishbowl"
	_mesh(knee, func(mk: MeshKit) -> void:
		mk.limb(Vector3(0, 0, 0), Vector3(0, -0.24, 0), 0.1, _c("bottom"), 10, 6)
		if flippers:
			mk.box(Vector3(0, -0.36, -0.12), Vector3(0.22, 0.06, 0.44), _c("shoe"), 0.03)
		else:
			mk.blob(Vector3(0, -0.32, -0.06), Vector3(0.13, 0.095, 0.2), _c("shoe"), 12, 7)
			mk.blob(Vector3(0, -0.385, -0.06), Vector3(0.135, 0.032, 0.205), _c("shoe2"), 12, 4)
		)

# ------------------------------------------------------------------ animation

## st: {mode, speed, lane_dir, vy, roll (0..1), t, grounded}
## Head-Load Stack (docs/MASTER_PLAN_V3.md G1): world transform of the top of the head, axes following the head.
func head_top() -> Transform3D:
	var lift := 0.36 + (0.1 if str(def.get("hat", "")) != "" else 0.0)
	if skel != null and _head_bone >= 0:
		# the head bone points straight up from the neck (crew.py: 1.32 -> 1.75 m); the skull top is at ~1.9 m
		return skel.global_transform * skel.get_bone_global_pose(_head_bone) * Transform3D(Basis(), Vector3(0, lift, 0))
	if head != null:
		return head.global_transform * Transform3D(Basis(), Vector3(0, 0.45, 0))
	return global_transform * Transform3D(Basis(), Vector3(0, 2.0, 0))

func animate(dt: float, st: Dictionary) -> void:
	if body == null:
		return
	var mode: String = st.get("mode", "idle")
	var speed: float = st.get("speed", 0.0)
	idle_t += dt
	# blink
	blink_t -= dt
	var blink := 1.0
	if blink_t < 0.12:
		blink = 0.15
	if blink_t < 0.0:
		blink_t = randf_range(1.8, 4.5)
	_expression(dt, mode)
	if eyes:
		# blink on top of the expression (happy squint keeps the eyes half shut)
		eyes.scale.y = lerpf(eyes.scale.y, blink * minf(_eye_open, 1.0), 0.6)
	if prop_spin:
		prop_spin.rotation.y += dt * (18.0 if mode == "run" or mode == "jump" else 5.0)
	var target_lean: float = -float(st.get("lane_dir", 0)) * 0.28
	lean = lerpf(lean, target_lean, clampf(dt * 12.0, 0.0, 1.0))
	var pose := {}
	match mode:
		"run":
			phase += dt * clampf(speed / 3.6, 2.4, 3.6) * TAU
			pose = _run_pose(phase, speed)
		"jump":
			pose = _jump_pose(st.get("vy", 0.0))
		"roll":
			pose = _roll_pose(st.get("roll", 0.0))
		"glide":
			pose = _glide_pose()
		"stumble":
			phase += dt * 2.6 * TAU
			pose = _run_pose(phase, speed)
			pose.chest_x = 0.25 + sin(idle_t * 18.0) * 0.15
			pose.arm_l_z = 1.6
			pose.arm_r_z = -1.6
		"crash":
			pose = _crash_pose()
		"scooter":
			pose = _scooter_pose()
		"dive":
			pose = _dive_pose()
		_:
			pose = _idle_pose()
	_power_overlay(pose, st.get("powers", []), mode)
	_react_overlay(pose, dt)
	_apply(pose, dt, mode)
	_squash(dt, mode, float(st.get("vy", 0.0)))
	_drive_bones()

# ------------------------------------------------------------------ expressions, squash & stretch, reactions

## A short reaction move layered over the current pose: revive, deliver, splash, power, coin streak.
func react(kind: String) -> void:
	react_kind = kind
	react_t = 0.0
	match kind:
		"revive", "deliver", "power", "streak", "contract":
			expr = "happy"
			expr_t = 0.9
		"stumble", "bump":
			expr = "surprise"
			expr_t = 0.7

func _expression(dt: float, mode: String) -> void:
	if mode == "crash" or mode == "stumble":
		expr = "surprise"
		expr_t = maxf(expr_t, 0.3)
	elif cheer_t >= 0.0 or wave_t >= 0.0:
		expr = "happy"
		expr_t = maxf(expr_t, 0.2)
	expr_t -= dt
	if expr_t <= 0.0:
		expr = ""
	var o_target := 1.0 if expr == "surprise" else 0.0
	var eye_target := 1.18 if expr == "surprise" else (0.55 if expr == "happy" else 1.0)
	_mouth_o = move_toward(_mouth_o, o_target, dt * 9.0)
	_eye_open = lerpf(_eye_open, eye_target, clampf(dt * 14.0, 0.0, 1.0))

## Stretch on take-off, squash on landing, settle with a spring. Scales around the feet.
func _squash(dt: float, mode: String, vy: float) -> void:
	var air := mode == "jump" or mode == "dive"
	if air and not _was_air and vy > 1.0:
		squash = 1.13
		_squash_v = 0.0
	elif _was_air and not air and mode != "glide":
		squash = 0.8
		_squash_v = 0.0
	_was_air = air
	_squash_v += (1.0 - squash) * 260.0 * dt
	_squash_v *= exp(-15.0 * dt)
	squash = clampf(squash + _squash_v * dt, 0.7, 1.3)
	var side := 1.0 / sqrt(squash)
	scale = Vector3(base_scale * side, base_scale * squash, base_scale * side)

func _dive_pose() -> Dictionary:
	# fast-fall: arms swept up, knees tucked, head down to see the landing
	return {
		bob = 0.1, chest_x = -0.45, head_x = 0.35,
		hip_l = 1.5, hip_r = 1.3, knee_l = -2.0, knee_r = -1.8,
		arm_l = 2.8, arm_r = 2.8, arm_l_z = 0.35, arm_r_z = -0.35, elbow_l = 0.2, elbow_r = 0.2,
	}

## Power-up poses layered on the run: magnet (palm out ahead), dash (superhero fist), slow-mo (wide swing).
func _power_overlay(p: Dictionary, powers: Array, mode: String) -> void:
	if mode != "run":
		return
	if powers.has("dash"):
		p.chest_x = -0.5
		p.head_x = 0.25
		p.arm_r = 1.65
		p.arm_r_z = -0.1
		p.elbow_r = 0.05
	elif powers.has("magnet"):
		p.arm_r = 1.45
		p.arm_r_z = -0.25
		p.elbow_r = 0.15
	if powers.has("time"):
		p.arm_l_z = float(p.get("arm_l_z", 0.12)) + 0.45
		p.arm_r_z = float(p.get("arm_r_z", -0.12)) - 0.45

func _react_overlay(p: Dictionary, dt: float) -> void:
	if react_t < 0.0:
		return
	react_t += dt
	var dur := {revive = 0.9, deliver = 0.5, splash = 0.3, power = 0.45, streak = 0.5, contract = 0.8, bump = 0.4}.get(react_kind, 0.5) as float
	var u := clampf(react_t / dur, 0.0, 1.0)
	var e := sin(u * PI)
	match react_kind:
		"revive", "contract":
			# "phew!": both fists up, little shake
			p.arm_l_z = lerpf(float(p.get("arm_l_z", 0.12)), 2.5, e)
			p.arm_r_z = lerpf(float(p.get("arm_r_z", -0.12)), -2.5, e)
			p.elbow_l = 0.9 * e
			p.elbow_r = 0.9 * e
			p.head_x = float(p.get("head_x", 0.0)) - 0.25 * e + sin(react_t * 30.0) * 0.05 * e
		"deliver":
			# toss the parcel forward with the right arm
			p.arm_r = lerpf(float(p.get("arm_r", 0.0)), 2.2, e)
			p.elbow_r = 0.2
			p.chest_y = 0.3 * e
		"splash":
			p.knee_l = float(p.get("knee_l", 0.0)) - 0.8 * e
			p.knee_r = float(p.get("knee_r", 0.0)) - 0.8 * e
			p.arm_l_z = float(p.get("arm_l_z", 0.12)) + 0.6 * e
			p.arm_r_z = float(p.get("arm_r_z", -0.12)) - 0.6 * e
		"power", "streak":
			# fist pump
			p.arm_l = lerpf(float(p.get("arm_l", 0.0)), 2.7, e)
			p.elbow_l = 1.6 * e
		"bump":
			p.chest_x = 0.35 * e
			p.head_x = 0.3 * e
	if u >= 1.0:
		react_t = -1.0
		react_kind = ""

func _apply(p: Dictionary, dt: float, mode: String) -> void:
	var k := clampf(dt * 18.0, 0.0, 1.0)
	body.position.y = lerpf(body.position.y, HIP_Y + float(p.get("bob", 0.0)), k)
	body.rotation.x = lerp_angle(body.rotation.x, float(p.get("body_x", 0.0)), 1.0 if mode == "roll" else k)
	body.rotation.z = lerpf(body.rotation.z, lean * 0.6, k)
	chest.rotation.x = lerpf(chest.rotation.x, float(p.get("chest_x", 0.0)), k)
	chest.rotation.y = lerpf(chest.rotation.y, float(p.get("chest_y", 0.0)), k)
	chest.rotation.z = lerpf(chest.rotation.z, lean * 0.5, k)
	head.rotation.x = lerpf(head.rotation.x, float(p.get("head_x", 0.0)), k)
	head.rotation.y = lerpf(head.rotation.y, float(p.get("head_y", 0.0)), k)
	arm_l.rotation.x = lerpf(arm_l.rotation.x, float(p.get("arm_l", 0.0)), k)
	arm_r.rotation.x = lerpf(arm_r.rotation.x, float(p.get("arm_r", 0.0)), k)
	# arm_*_z raise the arm outward (glide = T-pose, cheer = V): the left arm swings toward -X, the right toward +X
	arm_l.rotation.z = lerpf(arm_l.rotation.z, -float(p.get("arm_l_z", 0.12)), k)
	arm_r.rotation.z = lerpf(arm_r.rotation.z, -float(p.get("arm_r_z", -0.12)), k)
	elbow_l.rotation.x = lerpf(elbow_l.rotation.x, float(p.get("elbow_l", 0.3)), k)
	elbow_r.rotation.x = lerpf(elbow_r.rotation.x, float(p.get("elbow_r", 0.3)), k)
	hip_l.rotation.x = lerpf(hip_l.rotation.x, float(p.get("hip_l", 0.0)), k)
	hip_r.rotation.x = lerpf(hip_r.rotation.x, float(p.get("hip_r", 0.0)), k)
	knee_l.rotation.x = lerpf(knee_l.rotation.x, float(p.get("knee_l", 0.0)), k)
	knee_r.rotation.x = lerpf(knee_r.rotation.x, float(p.get("knee_r", 0.0)), k)
	# springy tail (ponytail / braid / scarf): follows body motion with lag
	if tail:
		var drive := Vector2(-body.rotation.x * 0.5 - float(p.get("bob_v", 0.0)) * 0.6 + 0.35, -lean * 1.2)
		tail_vel += (drive - tail_angle) * 90.0 * dt
		tail_vel *= exp(-7.0 * dt)
		tail_angle += tail_vel * dt
		tail.rotation.x = tail_angle.x
		tail.rotation.z = tail_angle.y

func _run_pose(ph: float, speed: float) -> Dictionary:
	var s := sin(ph)
	var c := cos(ph)
	var amp := clampf(0.75 + speed * 0.012, 0.75, 1.05)
	return {
		bob = absf(s) * 0.07 - 0.02, bob_v = c * 0.5,
		chest_x = -0.22 - speed * 0.004, chest_y = s * 0.12, head_x = 0.12,
		hip_l = s * amp, hip_r = -s * amp,
		knee_l = -maxf(0.0, -c) * 1.5 - 0.25, knee_r = -maxf(0.0, c) * 1.5 - 0.25,
		arm_l = -s * amp * 0.9, arm_r = s * amp * 0.9,
		elbow_l = 1.25, elbow_r = 1.25, arm_l_z = 0.18, arm_r_z = -0.18,
	}

func _jump_pose(vy: float) -> Dictionary:
	var up := clampf(vy / 8.0, -1.0, 1.0)
	return {
		bob = 0.0, chest_x = -0.15 + up * 0.1, head_x = 0.1,
		hip_l = 1.1, hip_r = 0.35, knee_l = -1.6, knee_r = -0.9,
		arm_l = 2.3 + up * 0.3, arm_r = 1.9 + up * 0.3, arm_l_z = 0.5, arm_r_z = -0.5,
		elbow_l = 0.4, elbow_r = 0.5,
	}

func _roll_pose(t: float) -> Dictionary:
	return {
		bob = -0.42, body_x = -TAU * clampf(t, 0.0, 1.0), chest_x = -0.9, head_x = -0.5,
		hip_l = 1.9, hip_r = 1.9, knee_l = -2.3, knee_r = -2.3,
		arm_l = 1.4, arm_r = 1.4, elbow_l = 1.9, elbow_r = 1.9, arm_l_z = 0.3, arm_r_z = -0.3,
	}

func _glide_pose() -> Dictionary:
	var s := sin(idle_t * 3.0)
	return {
		# Kite Glide (docs/MASTER_PLAN_V2.md N18): both hands up on the kite string, legs trailing in the wind
		bob = 0.0, chest_x = -0.15, head_x = -0.35,
		hip_l = -0.25 + s * 0.2, hip_r = -0.35 - s * 0.2, knee_l = -0.7, knee_r = -0.5,
		arm_l = 2.55 + s * 0.05, arm_r = 2.5 - s * 0.05, arm_l_z = 0.18, arm_r_z = -0.18, elbow_l = 0.25, elbow_r = 0.25,
	}

func _scooter_pose() -> Dictionary:
	var s := sin(idle_t * 4.0) * 0.05
	return {
		bob = -0.12 + s, chest_x = -0.3, head_x = 0.2, chest_y = 0.25,
		hip_l = 0.5, hip_r = -0.2, knee_l = -0.9, knee_r = -0.4,
		arm_l = 0.6, arm_r = 0.3, arm_l_z = 0.7, arm_r_z = -0.6, elbow_l = 0.4, elbow_r = 0.6,
	}

func _crash_pose() -> Dictionary:
	return {
		bob = -0.3, body_x = 0.5, chest_x = 0.4, head_x = 0.3,
		hip_l = 1.2, hip_r = 0.6, knee_l = -0.4, knee_r = -1.2,
		arm_l = 2.6, arm_r = 2.2, arm_l_z = 0.9, arm_r_z = -0.9, elbow_l = 0.3, elbow_r = 0.2,
	}

func _idle_pose() -> Dictionary:
	var br := sin(idle_t * 2.2)
	var p := {
		bob = br * 0.012, chest_x = br * 0.02, head_y = sin(idle_t * 0.6) * 0.35, head_x = -0.05,
		hip_l = 0.05, hip_r = -0.05, knee_l = -0.05, knee_r = -0.05,
		arm_l = 0.05, arm_r = 0.05, arm_l_z = 0.15 + br * 0.02, arm_r_z = -0.15 - br * 0.02, elbow_l = 0.25, elbow_r = 0.25,
	}
	if wave_t >= 0.0:
		wave_t += get_process_delta_time()
		p.arm_r = 0.2
		p.arm_r_z = -2.6
		p.elbow_r = 0.4 + sin(wave_t * 14.0) * 0.5
		p.head_y = 0.0
		if wave_t > 1.6:
			wave_t = -1.0
	if demo_t >= 0.0:
		demo_t += get_process_delta_time()
		var u := clampf(demo_t / 0.7, 0.0, 1.0)
		match demo_kind:
			"jump":
				var hop := sin(u * PI)
				p.bob = hop * 0.9
				p.hip_l = 1.0 * hop
				p.hip_r = 0.4 * hop
				p.knee_l = -1.4 * hop
				p.knee_r = -0.8 * hop
				p.arm_l_z = 0.15 + 2.2 * hop
				p.arm_r_z = -0.15 - 2.2 * hop
			"roll":
				p.bob = -0.42 * sin(u * PI)
				p.body_x = -TAU * u
				p.hip_l = 1.9
				p.hip_r = 1.9
				p.knee_l = -2.3
				p.knee_r = -2.3
				p.arm_l = 1.4
				p.arm_r = 1.4
			"left", "right":
				var dir := -1.0 if demo_kind == "left" else 1.0
				lean = dir * 0.35 * sin(u * PI)
				position.x = dir * 0.9 * sin(u * PI)
		if demo_t > 0.75:
			demo_t = -1.0
			position.x = 0.0
	if cheer_t >= 0.0:
		cheer_t += get_process_delta_time()
		var u := sin(cheer_t * 12.0)
		p.bob = absf(u) * 0.18
		p.arm_l_z = 2.6
		p.arm_r_z = -2.6
		p.elbow_l = 0.2
		p.elbow_r = 0.2
		p.knee_l = -0.4 * absf(u)
		p.knee_r = -0.4 * absf(u)
		if cheer_t > 1.2:
			cheer_t = -1.0
	return p

func wave() -> void:
	wave_t = 0.0

func cheer() -> void:
	cheer_t = 0.0

## Onboarding: the courier on the home stage shows the move the player just swiped.
func demo(kind: String) -> void:
	demo_kind = kind
	demo_t = 0.0
