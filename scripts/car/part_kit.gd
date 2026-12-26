class_name PartKit
extends Node3D
## НАБОР ДЕТАЛЕЙ: брусок, балка, цилиндр. Один и тот же список деталей собирается в сетку двумя способами —
## гладкой с фасками (real) или из кубиков. Им пользуются машина, мотоцикл, заправка, конусы и автоматы.

var real := true
var cube_m := 0.075                  # размер кубика, м
var _parts: Array[Dictionary] = []   # {m, p: 8 углов} или {m, c, ax, r, l, r2}
var _mats := {}

func _mat(k: String, c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_mats[k] = m
	return m

func _glow(k: String, c: Color, e: float) -> void:
	var m := _mat(k, c, 0.4)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e

# ───── ДЕТАЛИ ─────

# брусок по 8 углам: 0–3 низ, 4–7 верх, в каждом (−x−z, +x−z, +x+z, −x+z)
func _hexa(m: String, c: Array, bevel := 0.02) -> void:
	_parts.append({"m": m, "p": PackedVector3Array(c), "b": bevel})

func _box(m: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, bevel := 0.02) -> void:
	_taper(m, x0, x1, z0, z1, y0, x0, x1, z0, z1, y1, bevel)

func _taper(m: String, x0: float, x1: float, z0: float, z1: float, y0: float, X0: float, X1: float, Z0: float, Z1: float, y1: float, bevel := 0.02) -> void:
	_hexa(m, [Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1),
		Vector3(X0, y1, Z0), Vector3(X1, y1, Z0), Vector3(X1, y1, Z1), Vector3(X0, y1, Z1)], bevel)

# обе стороны сразу: x от середины
func _pair(m: String, x0: float, x1: float, z0: float, z1: float, y0: float, X0: float, X1: float, Z0: float, Z1: float, y1: float, bevel := 0.02) -> void:
	_taper(m, x0, x1, z0, z1, y0, X0, X1, Z0, Z1, y1, bevel)
	_taper(m, -x1, -x0, z0, z1, y0, -X1, -X0, Z0, Z1, y1, bevel)

# планка в плоскости борта: от (z, y) до (z, y), толщина t, по x от x0 до x1 (и зеркально)
func _strip(m: String, a: Vector2, b: Vector2, t: float, x0: float, x1: float, bevel := 0.015) -> void:
	if a.x > b.x:
		var s := a
		a = b
		b = s
	var n := (b - a).normalized().orthogonal() * t * 0.5
	if n.y < 0.0:
		n = -n
	for q: Vector2 in [Vector2(x0, x1), Vector2(-x1, -x0)]:
		_hexa(m, [Vector3(q.x, a.y - n.y, a.x - n.x), Vector3(q.y, a.y - n.y, a.x - n.x), Vector3(q.y, b.y - n.y, b.x - n.x), Vector3(q.x, b.y - n.y, b.x - n.x),
			Vector3(q.x, a.y + n.y, a.x + n.x), Vector3(q.y, a.y + n.y, a.x + n.x), Vector3(q.y, b.y + n.y, b.x + n.x), Vector3(q.x, b.y + n.y, b.x + n.x)], bevel)

func _beam(m: String, a: Vector3, b: Vector3, t: float) -> void:
	_cyl(m, (a + b) * 0.5, (b - a).normalized(), t * 0.5, a.distance_to(b))

func _cyl(m: String, c: Vector3, ax: Vector3, r: float, l: float, r2 := -1.0) -> void:
	_parts.append({"m": m, "c": c, "ax": ax, "r": r, "l": l, "r2": r if r2 < 0.0 else r2})

# надпись высотой h, но не шире w
func _text(t: String, f: Font, at: Vector3, yaw: float, h: float, w: float, c: Color) -> void:
	if t == "":
		return
	var l := Label3D.new()
	l.text = t
	l.font = f
	l.font_size = 128
	l.outline_size = 0
	l.pixel_size = minf(h / 95.0, w / maxf(1.0, f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x))
	l.modulate = c
	l.shaded = false
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 320.0
	WorldText.on_top(l)
	add_child(l)

# ───── СБОРКА ─────

func _add_mesh(to: Node3D, parts: Array[Dictionary]) -> void:
	var mesh := _smooth(parts) if real else _cubes(parts)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	to.add_child(mi)

const FACES := [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [3, 2, 1, 0]]

func _smooth(parts: Array[Dictionary]) -> ArrayMesh:
	var st := {}
	for p: Dictionary in parts:
		var k: String = p["m"]
		if not st.has(k):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			st[k] = s
		if p.has("p"):
			_hexa_mesh(st[k], p["p"], float(p["b"]))
		else:
			_cyl_mesh(st[k], p)
	var mesh := ArrayMesh.new()
	for k: String in st:
		(st[k] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mats[k])
	return mesh

func _tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	# лицом наружу: по часовой стрелке, если смотреть с конца нормали
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	for q: Array in [[a, na], [b, nb], [c, nc]]:
		s.set_normal(q[1])
		s.add_vertex(q[0])

# брусок с фасками: грани чуть сжаты, между ними полоски с нормалями соседних граней — выглядит скруглённым
func _hexa_mesh(s: SurfaceTool, p: PackedVector3Array, bevel: float) -> void:
	var mid := Vector3.ZERO
	for v: Vector3 in p:
		mid += v / 8.0
	var nrm: Array[Vector3] = []
	var at: Array[Dictionary] = []   # по грани: угол → точка
	for f: Array in FACES:
		var n := (p[f[2]] - p[f[0]]).cross(p[f[3]] - p[f[1]]).normalized()
		if n.dot((p[f[0]] + p[f[2]]) * 0.5 - mid) < 0.0:
			n = -n
		nrm.append(n)
		var d := {}
		for k in 4:
			var c := p[f[k]]
			var e1 := p[f[(k + 1) % 4]] - c
			var e2 := p[f[(k + 3) % 4]] - c
			d[f[k]] = c + e1.normalized() * minf(bevel, e1.length() * 0.3) + e2.normalized() * minf(bevel, e2.length() * 0.3)
		at.append(d)
		_tri(s, d[f[0]], d[f[1]], d[f[2]], n, n, n)
		_tri(s, d[f[0]], d[f[2]], d[f[3]], n, n, n)
	if bevel <= 0.0:
		return
	for a in 6:
		for b in range(a + 1, 6):
			var sh: Array = []
			for v: int in FACES[a]:
				if (FACES[b] as Array).has(v):
					sh.append(v)
			if sh.size() == 2:
				_tri(s, at[a][sh[0]], at[a][sh[1]], at[b][sh[1]], nrm[a], nrm[a], nrm[b])
				_tri(s, at[a][sh[0]], at[b][sh[1]], at[b][sh[0]], nrm[a], nrm[b], nrm[b])
	for v in 8:
		var fs: Array = []
		for a in 6:
			if (FACES[a] as Array).has(v):
				fs.append(a)
		_tri(s, at[fs[0]][v], at[fs[1]][v], at[fs[2]][v], nrm[fs[0]], nrm[fs[1]], nrm[fs[2]])

func _cyl_mesh(s: SurfaceTool, p: Dictionary) -> void:
	var ax: Vector3 = p["ax"]
	var c: Vector3 = p["c"]
	var h := ax * float(p["l"]) * 0.5
	var r: float = p["r"]
	var r2: float = p["r2"]
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := ax.cross(u)
	var n := clampi(int(r * 220.0), 8, 40)
	var sl := (r - r2) / maxf(0.001, float(p["l"]))
	for k in n:
		var d0 := u * cos(TAU * k / n) + w * sin(TAU * k / n)
		var d1 := u * cos(TAU * (k + 1) / n) + w * sin(TAU * (k + 1) / n)
		var n0 := (d0 + ax * sl).normalized()
		var n1 := (d1 + ax * sl).normalized()
		_tri(s, c - h + d0 * r, c - h + d1 * r, c + h + d1 * r2, n0, n1, n1)
		_tri(s, c - h + d0 * r, c + h + d1 * r2, c + h + d0 * r2, n0, n1, n0)
		_tri(s, c + h, c + h + d0 * r2, c + h + d1 * r2, ax, ax, ax)
		_tri(s, c - h, c - h + d0 * r, c - h + d1 * r, -ax, -ax, -ax)

# те же детали, набранные кубиками
func _cubes(parts: Array[Dictionary]) -> ArrayMesh:
	var cs := cube_m
	var g := {}      # клетка → материал
	for p: Dictionary in parts:
		var lo := Vector3.INF
		var hi := -Vector3.INF
		var planes: Array[Plane] = []
		if p.has("p"):
			var pts: PackedVector3Array = p["p"]
			var mid := Vector3.ZERO
			for v: Vector3 in pts:
				lo = lo.min(v)
				hi = hi.max(v)
				mid += v / 8.0
			for f: Array in FACES:
				var n := (pts[f[2]] - pts[f[0]]).cross(pts[f[3]] - pts[f[1]]).normalized()
				var o := (pts[f[0]] + pts[f[1]] + pts[f[2]] + pts[f[3]]) * 0.25
				if n.dot(o - mid) < 0.0:
					n = -n
				planes.append(Plane(n, o))
		else:
			var e := Vector3.ONE * float(p["r"]) + (p["ax"] as Vector3).abs() * float(p["l"]) * 0.5
			lo = (p["c"] as Vector3) - e
			hi = (p["c"] as Vector3) + e
		var a := Vector3i((lo / cs).floor())
		var b := Vector3i((hi / cs).floor())
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				for z in range(a.z, b.z + 1):
					var v := (Vector3(x, y, z) + Vector3(0.5, 0.5, 0.5)) * cs
					var inside := true
					if p.has("p"):
						for pl: Plane in planes:
							if pl.distance_to(v) > cs * 0.42 * (1.0 if p["m"] != "glass" else 1.1):
								inside = false
								break
					else:
						var q := v - (p["c"] as Vector3)
						var t := q.dot(p["ax"])
						inside = absf(t) <= float(p["l"]) * 0.5 + cs * 0.4 and (q - (p["ax"] as Vector3) * t).length() <= float(p["r"]) + cs * 0.2
					if inside and not (p["m"] == "glass" and g.has(Vector3i(x, y, z))):
						g[Vector3i(x, y, z)] = p["m"]
	var st := {}
	for c: Vector3i in g:
		var m: String = g[c]
		for d: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]:
			if g.has(c + d) and (g[c + d] != "glass" or m == "glass"):
				continue
			if not st.has(m):
				var s := SurfaceTool.new()
				s.begin(Mesh.PRIMITIVE_TRIANGLES)
				st[m] = s
			var n := Vector3(d)
			var u := Vector3(d.y, d.z, d.x)
			var w := Vector3(d.z, d.x, d.y)
			var o := (Vector3(c) + Vector3(0.5, 0.5, 0.5) + n * 0.5) * cs
			var k := 0.5 * cs
			_tri(st[m], o - u * k - w * k, o + u * k - w * k, o + u * k + w * k, n, n, n)
			_tri(st[m], o - u * k - w * k, o + u * k + w * k, o - u * k + w * k, n, n, n)
	var mesh := ArrayMesh.new()
	for m: String in st:
		(st[m] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mats[m])
	return mesh
