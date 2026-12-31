extends SceneTree
# *.bin из people.py → models/sleepers/*.res
func _initialize() -> void:
	var from := OS.get_cmdline_user_args()[0]
	for nm: String in ["s00", "s01", "s10", "s11", "s20", "s21", "s30", "s31", "s40", "s41"]:
		var f := FileAccess.open("%s/%s.bin" % [from, nm], FileAccess.READ)
		var nv := f.get_32(); var nt := f.get_32()
		var a := []; a.resize(Mesh.ARRAY_MAX)
		var take := func() -> PackedVector3Array:
			var r := f.get_buffer(nv * 12).to_float32_array(); var o := PackedVector3Array(); o.resize(nv)
			for i in nv: o[i] = Vector3(r[i * 3], r[i * 3 + 1], r[i * 3 + 2])
			return o
		a[Mesh.ARRAY_VERTEX] = take.call(); a[Mesh.ARRAY_NORMAL] = take.call()
		var c := PackedColorArray(); var q := f.get_buffer(nv * 16).to_float32_array()
		for i in nv: c.append(Color(q[i * 4], q[i * 4 + 1], q[i * 4 + 2], q[i * 4 + 3]))
		a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = f.get_buffer(nt * 12).to_int32_array()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		DirAccess.make_dir_recursive_absolute("res://models/sleepers")
		print(nm, " ", ResourceSaver.save(m, "res://models/sleepers/%s.res" % nm, ResourceSaver.FLAG_COMPRESS))
	quit()
