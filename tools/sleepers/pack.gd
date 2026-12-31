extends SceneTree
# *.bin из sleeper.py → models/sleepers/*.res
func _initialize() -> void:
	var from := OS.get_cmdline_user_args()[0]
	for nm: String in ["s00", "s01", "s10", "s11"]:
		var f := FileAccess.open("%s/%s.bin" % [from, nm], FileAccess.READ)
		var nv := f.get_32(); var nt := f.get_32()
		var a := []; a.resize(Mesh.ARRAY_MAX)
		var take := func() -> PackedVector3Array:
			var r := f.get_buffer(nv * 12).to_float32_array(); var o := PackedVector3Array(); o.resize(nv)
			for i in nv: o[i] = Vector3(r[i * 3], r[i * 3 + 1], r[i * 3 + 2])
			return o
		a[Mesh.ARRAY_VERTEX] = take.call(); a[Mesh.ARRAY_NORMAL] = take.call()
		var c := PackedColorArray(); for v: Vector3 in take.call(): c.append(Color(v.x, v.y, v.z))
		a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = f.get_buffer(nt * 12).to_int32_array()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		DirAccess.make_dir_recursive_absolute("res://models/sleepers")
		print(nm, " ", ResourceSaver.save(m, "res://models/sleepers/%s.res" % nm, ResourceSaver.FLAG_COMPRESS))
	quit()
