extends SceneTree
## Bakes every world's kit to res://baked/kit_<world>.res (run tools/godot/bake.sh after changing kit.gd/worlds.gd).
func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for i in Worlds.count():
		if not only.is_empty() and not only.has(Worlds.id_of(i)):
			continue
		var t0 := Time.get_ticks_msec()
		var k := Kit.new(i, false)
		var err := ResourceSaver.save(k.to_data(), k.baked_path(), ResourceSaver.FLAG_COMPRESS)
		print("baked %s in %d ms (err %d)" % [k.baked_path(), Time.get_ticks_msec() - t0, err])
	quit()
