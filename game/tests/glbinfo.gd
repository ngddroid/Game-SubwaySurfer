extends SceneTree
## Prints the node tree and skeleton of an imported courier model:  Godot --headless -s tests/glbinfo.gd -- zia
func _initialize() -> void:
	var id: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "zia"
	var scn: Node = (load("res://crew/models/%s.glb" % id) as PackedScene).instantiate()
	_dump(scn, 0)
	var sk: Skeleton3D = scn.find_children("*", "Skeleton3D", true, false)[0]
	for i in sk.get_bone_count():
		var g := sk.get_bone_global_rest(i)
		print("%-12s parent %-3d origin %s  y-axis %s" % [sk.get_bone_name(i), sk.get_bone_parent(i), g.origin, g.basis.y])
	var mi: MeshInstance3D = scn.find_children("*", "MeshInstance3D", true, false)[0]
	var a := mi.mesh.surface_get_arrays(0)
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	print("verts ", (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), " uv2 ", uv2.size(), " aabb ", mi.mesh.get_aabb())
	scn.free()
	quit()
func _dump(n: Node, d: int) -> void:
	var t := ""
	if n is Node3D:
		t = str((n as Node3D).transform)
	print("  ".repeat(d), n.name, " (", n.get_class(), ") ", t)
	for c in n.get_children():
		_dump(c, d + 1)
