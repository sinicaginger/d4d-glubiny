class_name NightShade
extends RefCounted
## ЗЛЫЕ ДРУЗЬЯ: во что ночью превращаются не пойманные существа. Пухлая тень с их же ушами, рогами, крыльями и хвостом,
## ухмылка от щеки до щеки, хитрые косые глаза, руки парят отдельно, вместо ног — лоскуты тени.
## Лепка — FleshMesh, лицо рисует shaders/night_face.gdshader. Всё в метрах, лицом к +Z.
## Кусок: [сетка, где крепится, как движется, числа…] — двигает NightLook.step().

static func build(list: Array, seed_: int, shade: Color, own: Color, mat: Material, face: Material) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var box := NightLook.measure(list)["box"] as AABB
	var H := maxf(box.size.y, 0.3)
	# у каждого вида своя тень: по шёрстке
	var body := shade.lerp(Color.from_hsv(own.h, clampf(own.s * 1.3, 0.0, 0.8), shade.v * 1.1), 0.6 * clampf(own.s * 2.0, 0.2, 1.0))
	var low := body.darkened(0.45)
	var tip := body.lightened(0.20)
	var foot := box.position.y
	var rx := clampf(box.size.x * 0.46, H * 0.42, H * 0.54)
	var ry := H * 0.37
	var rz := H * 0.36
	var c := Vector3(0, foot + H * 0.44, 0)
	var e := Vector3(H * 0.12, H * 0.08, H * 0.12)
	var lo := Vector3(minf(box.position.x, -rx * 1.6), foot, minf(box.position.z, -rz * 1.5)) - e
	var hi := Vector3(maxf(box.end.x, rx * 1.6), maxf(box.end.y, c.y + ry * 1.7), maxf(box.end.z, rz * 1.1)) + e
	var f := FleshMesh.new(lo, hi, H / 26.0)
	f.lump = 0.0
	f.ball(c, Vector3(rx, ry, rz), body)
	f.ball(c - Vector3(0, ry * 0.38, 0), Vector3(rx * 1.05, ry * 0.66, rz * 1.05), body, H * 0.05)
	# прежний силуэт: всё, что торчит из туловища
	var cs := H / 22.0
	var cells := {}
	for pts: PackedVector3Array in list:
		for i in range(0, pts.size() - 2, 3):
			var a := pts[i].min(pts[i + 1]).min(pts[i + 2])
			var b := pts[i].max(pts[i + 1]).max(pts[i + 2])
			if b.y < foot + H * 0.24:
				continue   # ног у тени нет
			var n := Vector3i(((b - a) / cs).ceil()) + Vector3i.ONE
			for x in n.x:
				for y in n.y:
					for z in n.z:
						var p := (a + Vector3(x, y, z) * cs).min(b)
						if ((p - c) / Vector3(rx, ry, rz)).length() > 1.03 and (p.z < rz * 0.35 or p.y > c.y + ry * 1.05 and p.z < rz * 0.95) and p.y > foot + H * 0.22:
							cells[Vector3i((p / cs).round())] = true
	for q: Vector3i in cells:
		var p := Vector3(q) * cs
		f.ball(p, Vector3.ONE * cs * 0.66, tip if p.y > c.y + ry * 1.15 or absf(p.x) > rx * 1.2 else body, cs * 0.95)
	# острые вихры на спине
	for i in 6:
		var t := float(i % 3) - 1.0
		var row := float(i / 3)
		var a := Vector3(t * rx * 0.5, c.y + ry * (0.75 - row * 0.45 - absf(t) * 0.12), -rz * (0.35 + row * 0.35))
		var l := H * rng.randf_range(0.18, 0.26)
		f.limb(a, a + Vector3(t * l * 0.6, l * (0.75 - row * 0.35), -l * (0.6 + row * 0.35)), H * 0.085, H * 0.008, body, H * 0.05)
	for sx: float in [-1.0, 1.0]:   # и по бокам: острый силуэт виден и спереди
		for i in 2:
			var a := Vector3(sx * rx * (0.55 + 0.25 * i), c.y + ry * (0.62 - 0.42 * i), -rz * 0.25)
			var l := H * rng.randf_range(0.24, 0.32) * (1.0 - 0.25 * i)
			f.limb(a, a + Vector3(sx * l * (0.75 + 0.35 * i), l * (0.85 - 0.45 * i), -l * 0.35), H * 0.10, H * 0.014, body, H * 0.05)
	# к земле темнее
	for q in f.c.size():
		var y := f.o.y + float(q / (f.n.x * f.n.z)) * f.s
		f.c[q] = f.c[q].lerp(low, smoothstep(c.y - ry * 0.25, c.y - ry * 0.95, y) * 0.9)
	var parts: Array = [[f.mesh(mat), Vector3.ZERO, "breath", 0.025]]
	parts.append([_mask(f, c, rx, ry, face), Vector3.ZERO, "face", 0.025, [0.0, 0.07, 0.13, -0.10][seed_ & 3]])
	# руки
	for sx: float in [-1.0, 1.0]:
		var r := H * 0.10
		var h := FleshMesh.new(Vector3.ONE * -r * 1.6, Vector3(r * 1.6, r * 1.6, r * 1.8), r * 0.28)
		h.lump = 0.0
		h.ball(Vector3.ZERO, Vector3(r, r * 0.85, r), body)
		for i in 3:
			var u := float(i) - 1.0
			h.limb(Vector3(u * r * 0.55, 0, r * 0.5), Vector3(u * r * 0.95, -r * 0.1, r * 1.15), r * 0.40, r * 0.30, body, r * 0.15)
			h.spike(Vector3(u * r * 0.93, -r * 0.08, r * 1.2), Vector3(u * r * 1.25, -r * 0.45, r * 2.1), r * 0.26, Color(0.93, 0.90, 0.84))
		parts.append([h.mesh(mat), Vector3(sx * (rx + r * 1.0), foot + H * 0.42, rz * 0.8), "hand", sx])
	# лоскуты тени вместо ног
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var l := H * rng.randf_range(0.18, 0.26)
		var t := FleshMesh.new(Vector3(-l * 0.7, -l * 1.1, -l * 0.8), Vector3(l * 0.7, H * 0.11, l * 0.7), H * 0.03)
		t.lump = 0.0
		t.limb(Vector3.ZERO, Vector3(cos(a) * l * 0.3, -l, sin(a) * l * 0.3 - l * 0.15), H * 0.10, H * 0.008, low)
		parts.append([t.mesh(mat), Vector3(cos(a) * rx * 0.5, foot + H * 0.20, sin(a) * rz * 0.5), "sway", 0.35, i * 1.4])
	return {"parts": parts, "top": maxf(box.end.y, c.y + ry * 1.1), "wide": maxf(box.size.x, rx * 2.8), "hover": H * 0.10}

# маска по переду туловища: на ней шейдер рисует глаза и пасть. UV: x — доля полуширины, y — доля полувысоты
static func _mask(f: FleshMesh, c: Vector3, rx: float, ry: float, mat: Material) -> ArrayMesh:
	const NX := 30
	const NY := 22
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var gone: Array[bool] = []
	for j in NY + 1:
		for i in NX + 1:
			var u := Vector2(lerpf(-0.97, 0.97, float(i) / NX), lerpf(-0.88, 0.80, float(j) / NY))
			var z := f.front(c.x + u.x * rx, c.y + u.y * ry)
			gone.append(z < -90.0)
			v.append(Vector3(c.x + u.x * rx, c.y + u.y * ry, maxf(z, c.z)))   # пустые точки держать рядом: по размеру сетки считается дальность
			uv.append(u)
	for j in NY + 1:
		for i in NX + 1:
			var a := v[j * (NX + 1) + mini(i + 1, NX)] - v[j * (NX + 1) + maxi(i - 1, 0)]
			var b := v[mini(j + 1, NY) * (NX + 1) + i] - v[maxi(j - 1, 0) * (NX + 1) + i]
			nr.append(a.cross(b).normalized())
	for q in v.size():
		v[q] += nr[q] * ry * 0.02
	for j in NY:
		for i in NX:
			var p := j * (NX + 1) + i
			if gone[p] or gone[p + 1] or gone[p + NX + 1] or gone[p + NX + 2]:
				continue
			ix.append_array([p, p + NX + 1, p + 1, p + 1, p + NX + 1, p + NX + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, mat)
	return am
