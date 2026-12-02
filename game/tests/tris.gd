extends SceneTree
func _count(m: Mesh) -> int:
	var t := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		t += (idx.size() if idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t
func _initialize() -> void:
	var k := Kit.new(0, false)
	var tot := 0
	for n in k.meshes:
		var m: Mesh = k.meshes[n]
		if m is ArrayMesh:
			print("%-12s %6d" % [n, _count(m)])
	for i in k.decks.size(): print("deck_%d       %6d" % [i, _count(k.decks[i])])
	for i in k.side_left.size(): print("side_l_%d     %6d  lod %6d" % [i, _count(k.side_left[i]), _count(k.side_left_lod[i])])
	for i in k.decks_lod.size(): print("deck_lod_%d   %6d" % [i, _count(k.decks_lod[i])])
	var c := Character.new()
	var dd := Cast.def(0)
	if OS.get_cmdline_user_args().has("legacy"):
		dd.erase("id")
	c.build(dd, k.mat_char, k.mat_glow)
	var ct := 0
	for mi in c.find_children("*", "MeshInstance3D", true, false): ct += _count((mi as MeshInstance3D).mesh)
	print("character    %6d" % ct)
	c.free()
	quit()
