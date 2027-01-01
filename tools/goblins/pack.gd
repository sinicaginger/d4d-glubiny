extends SceneTree
## Стремные гоблины: <имя>.bin + .json от sculpt.py → <имя>.res (сетка, суставы, упрощения). godot --headless --script res://tools/goblins/pack.gd -- откуда куда имя…

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for nm: String in a.slice(2):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0].path_join(nm + ".json")))
		var f := FileAccess.open(a[0].path_join(nm + ".bin"), FileAccess.READ)
		var n: int = d["n"]
		var V := f.get_buffer(n * 12).to_vector3_array()
		var N := f.get_buffer(n * 12).to_vector3_array()
		var U := f.get_buffer(n * 8).to_vector2_array()
		var B := f.get_buffer(n * 16).to_int32_array()
		var W := f.get_buffer(n * 16).to_float32_array()
		var S := f.get_buffer(n * 4).to_float32_array()
		var I := f.get_buffer(int(d["t"]) * 12).to_int32_array()
		var T := PackedFloat32Array()
		var C := PackedColorArray()
		for i in n:
			T.append_array([0.0, 0.0, 1.0, 1.0])      # куда смотрит голова
			C.append(Color(S[i], 0, 0, 1))
		var s := []
		s.resize(Mesh.ARRAY_MAX)
		s[Mesh.ARRAY_VERTEX] = V
		s[Mesh.ARRAY_NORMAL] = N
		s[Mesh.ARRAY_TANGENT] = T
		s[Mesh.ARRAY_COLOR] = C
		s[Mesh.ARRAY_TEX_UV] = U
		s[Mesh.ARRAY_BONES] = B
		s[Mesh.ARRAY_WEIGHTS] = W
		s[Mesh.ARRAY_INDEX] = I
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, s)
		im.generate_lods(60.0, 25.0, [])
		var m := im.get_mesh()
		m.resource_name = nm
		var j := PackedVector3Array()
		for q: Array in d["joints"]:
			j.append(Vector3(q[0], q[1], q[2]))
		m.set_meta("joints", j)
		print(nm, " ", I.size() / 3, " ", error_string(ResourceSaver.save(m, a[1].path_join(nm + ".res"), ResourceSaver.FLAG_COMPRESS)))
	quit()
