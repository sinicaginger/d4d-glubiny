extends SceneTree
## /tmp/t/<имя>.json + .raw (human.py, mobs.py) → models/anime/<имя>.res:  godot --headless --script tools/anime/pack.gd -- human
func _init() -> void:
	for nm in OS.get_cmdline_user_args():
		var head: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("/tmp/t/%s.json" % nm))
		var raw := FileAccess.get_file_as_bytes("/tmp/t/%s.raw" % nm)
		var out := {}
		for k: String in head:
			var h: Array = head[k]
			var n := int(h[0])
			var t := int(h[1])
			var at := int(h[2])
			var a := []
			if h.size() > 3:      # моб: точки, направления, краска, тон, треугольники
				for q in 2:
					a.append(_vec(raw.slice(at, at + n * 12).to_float32_array()))
					at += n * 12
				a.append_array([raw.slice(at, at + n), raw.slice(at + n, at + n * 2), raw.slice(at + n * 2, at + n * 2 + t * 12).to_int32_array()])
				out[int(k)] = a
				continue
			for q: Array in [[3, "f"], [3, "f"], [2, "f"], [2, "f"], [4, "i"], [4, "f"]]:
				var sz := n * int(q[0]) * 4
				var b := raw.slice(at, at + sz)
				at += sz
				if q[1] == "i":
					a.append(b.to_int32_array())
				elif q[0] == 4:
					a.append(b.to_float32_array())
				else:
					var f := b.to_float32_array()
					if q[0] == 3:
						var v := PackedVector3Array()
						v.resize(n)
						for i in n:
							v[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
						a.append(v)
					else:
						var v := PackedVector2Array()
						v.resize(n)
						for i in n:
							v[i] = Vector2(f[i * 2], f[i * 2 + 1])
						a.append(v)
			a.append(raw.slice(at, at + t * 12).to_int32_array())
			out[k] = a
		var r := AnimeKit.new()
		r.pieces = out
		print(nm, ": ", error_string(ResourceSaver.save(r, "res://models/anime/%s.res" % nm, ResourceSaver.FLAG_COMPRESS)))
	quit()

func _vec(f: PackedFloat32Array) -> PackedVector3Array:
	var v := PackedVector3Array()
	v.resize(f.size() / 3)
	for i in v.size():
		v[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return v
