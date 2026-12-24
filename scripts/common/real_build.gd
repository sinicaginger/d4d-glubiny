@tool
class_name RealBuild
extends RefCounted
## Реалистичный вид домов и построек. 07f_surface.gd, пока складывает постройку из кубиков, записывает её части:
## коробки (["box", угол, угол, цвет, из чего]) и целые вещи («house», «mill», «fire»…). build() собирает по ним меш с картинками
## дерева, камня, штукатурки и черепицы. Настройки — config/real_look.tres, группа «Дома и постройки».

var kit: RealMesh
var _b := {}      # из чего → [точки, нормали, цвета, UV, касательные, номера]
var _extra: Array[MeshInstance3D] = []

static func build(parts: Array, k: RealMesh) -> Node3D:
	var rb := RealBuild.new()
	rb.kit = k
	for p: Array in parts:
		rb._part(p)
	var root := Node3D.new()
	var mesh := ArrayMesh.new()
	for kind: String in rb._b:
		var b: Array = rb._b[kind]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b[0]
		arr[Mesh.ARRAY_NORMAL] = b[1]
		arr[Mesh.ARRAY_COLOR] = b[2]
		arr[Mesh.ARRAY_TEX_UV] = b[3]
		arr[Mesh.ARRAY_TANGENT] = b[4]
		arr[Mesh.ARRAY_INDEX] = b[5]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, k.build_mat(kind))
	if mesh.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
	for mi: MeshInstance3D in rb._extra:
		root.add_child(mi)
	return root

func _part(p: Array) -> void:
	match String(p[0]):
		"box": _box(p[1], p[2], p[3], p[4])
		"blob": _blob(p[1], p[2], p[3])
		"house": _house(p[1])
		"mill": _mill(p[1], p[2], p[3], p[4], p[5], p[6])
		"wizard": _wizard(p[1], p[2], p[3], p[4], p[5])
		"strut": _strut(p[1], p[2], p[3], p[4], p[5])
		"pyramid": _pyramid(p[1], p[2], p[3], p[4])
		"column": _column(p[1], p[2], p[3], p[4], p[5])
		"barrel": _barrel(p[1])
		"well": _well(p[1])
		"fire": _fire(p[1])
		"torch": _flame(p[1], p[2])
		"tent": _tent(p[1], p[2])
		"camptent": _camptent(p[1], p[2], p[3])
		"stone": _menhir(p[1], p[2], p[3], p[4], p[5])
		"island": _island(p[1], p[2], p[3], p[4], p[5])
		"tree": _tree(p[1], p[2], p[3])

## из чего коробка, если не сказано: по цвету
static func guess(c: Color) -> String:
	if c.r > 0.95 and c.b < 0.45:
		return "glow"
	if c.v < 0.12:
		return "plain"
	if c.s < 0.2:
		return "plain" if c.v > 0.85 else "stone"
	if c.h > 0.02 and c.h < 0.14 and c.s > 0.3 and c.v < 0.75:
		return "wood"
	return "plain"

# ───── ГРАНИ ─────

func _buf(kind: String) -> Array:
	if not _b.has(kind):
		_b[kind] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedFloat32Array(), PackedInt32Array()]
	return _b[kind]

# многоугольник (выпуклый): точки, нормали, направление рисунка u (v — вниз по поверхности)
func _poly(kind: String, pts: Array, nn: Array, u: Vector3, vd: Vector3, col: Color, org := Vector3.ZERO) -> void:
	var b := _buf(kind)
	var v: PackedVector3Array = b[0]
	var n: PackedVector3Array = b[1]
	var c: PackedColorArray = b[2]
	var uv: PackedVector2Array = b[3]
	var tg: PackedFloat32Array = b[4]
	var ix: PackedInt32Array = b[5]
	var q := v.size()
	var face: Vector3 = ((pts[1] as Vector3) - pts[0]).cross((pts[2] as Vector3) - pts[0])
	var n0: Vector3 = nn[0]
	var w := signf(n0.cross(u).dot(-vd))
	for i in pts.size():
		var p: Vector3 = pts[i]
		v.append(p)
		n.append(nn[i] if i < nn.size() else n0)
		c.append(Color(col, 1.0 if kind == "glow" else col.a if col.a < 1.0 else 0.0))
		uv.append(Vector2((p - org).dot(u), (p - org).dot(vd)))
		tg.append_array([u.x, u.y, u.z, w])
	for i in range(2, pts.size()):
		if face.dot(n0) > 0.0:
			ix.append_array([q, q + i, q + i - 1])
		else:
			ix.append_array([q, q + i - 1, q + i])
	b[0] = v
	b[1] = n
	b[2] = c
	b[3] = uv
	b[4] = tg
	b[5] = ix

# рисунок на грани: у дерева волокна вдоль длинной стороны, у остального ряды лежат ровно
func _axes(kind: String, nrm: Vector3, grain: Vector3) -> Array:
	if kind == "wood":
		var u := (grain - nrm * grain.dot(nrm))
		if u.length() > 0.1:
			u = u.normalized()
			return [u, nrm.cross(u)]
	if absf(nrm.y) > 0.9:
		return [Vector3.RIGHT, Vector3.BACK]
	var side := Vector3.UP.cross(nrm).normalized()
	return [side, -nrm.cross(side).normalized() * signf(nrm.cross(side).y)]

func _box(mn: Vector3, mx: Vector3, col: Color, kind := "", xf := Transform3D.IDENTITY, bevel := -1.0) -> void:
	if kind == "":
		kind = guess(col)
	var a := mn.min(mx)
	var s := mx.max(mn) - a
	var mid := a + s * 0.5
	var h := s * 0.5
	var be := minf(kit.d.build_bevel, minf(h.x, minf(h.y, h.z)) * 0.6) if bevel < 0.0 else bevel
	var grain := Vector3.RIGHT if s.x >= s.y and s.x >= s.z else (Vector3.UP if s.y >= s.z else Vector3.BACK)
	var B := xf.basis
	# сдвиг рисунка: соседние доски не одинаковы
	var org := Vector3(0, 0, 0)
	if kind == "wood" and minf(s.x, minf(s.y, s.z)) < 0.4:
		org = Vector3(fposmod(mid.x * 7.3, 5.0), fposmod(mid.y * 5.1, 5.0), fposmod(mid.z * 6.7, 5.0))
	var ax := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for i in 3:
		var u: Vector3 = ax[(i + 1) % 3]
		var w: Vector3 = ax[(i + 2) % 3]
		var hu := h.dot(u)
		var hw := h.dot(w)
		for sg: float in [-1.0, 1.0]:
			var n: Vector3 = (ax[i] as Vector3) * sg
			var c := mid + n * h.dot(ax[i])
			var pts := []
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				pts.append(xf * (c + u * k.x * (hu - be) + w * k.y * (hw - be)))
			var t := _axes(kind, n, grain)
			_poly(kind, pts, [B * n], B * (t[0] as Vector3), B * (t[1] as Vector3), col, org)
	if be <= 0.0:
		return
	# скошенные рёбра: ловят свет, коробка перестаёт быть кубиком
	var edge := col.lightened(0.06)
	for i in 3:
		var g: Vector3 = ax[i]
		var u: Vector3 = ax[(i + 1) % 3]
		var w: Vector3 = ax[(i + 2) % 3]
		var hg := h.dot(g) - be
		for su: float in [-1.0, 1.0]:
			for sw: float in [-1.0, 1.0]:
				var nu := u * su
				var nw := w * sw
				var pu := mid + nu * h.dot(u) + nw * (h.dot(w) - be)
				var pw := mid + nw * h.dot(w) + nu * (h.dot(u) - be)
				var t := _axes(kind, nu, grain)
				_poly(kind, [xf * (pu - g * hg), xf * (pu + g * hg), xf * (pw + g * hg), xf * (pw - g * hg)], [B * nu, B * nu, B * nw, B * nw],
					B * (t[0] as Vector3), B * (t[1] as Vector3), edge, org)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var k := Vector3(sx, sy, sz)
				var c := mid + h * k
				_poly(kind, [xf * (c - Vector3(0, sy, sz) * be), xf * (c - Vector3(sx, 0, sz) * be), xf * (c - Vector3(sx, sy, 0) * be)],
					[B * Vector3(sx, 0, 0), B * Vector3(0, sy, 0), B * Vector3(0, 0, sz)], B * Vector3.RIGHT if absf(k.x) > 2.0 else B * Vector3.BACK, B * Vector3.DOWN, edge, org)

# тело вращения; rows — [радиус, высота]; flat — гранёное
func _lathe(kind: String, o: Vector3, rows: Array, sides: int, cols: Array, axis := Vector3.UP, turn := 0.0, flat := false) -> void:
	var x := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized().rotated(axis, turn)
	var z := axis.cross(x)
	var far := 0.0
	for r: Vector2 in rows:
		far = maxf(far, r.x)
	var tile := kit.d.build_size(kind)
	var around := maxf(1.0, roundf(TAU * far / tile)) * tile      # целое число картинок по кругу
	var b := _buf(kind)
	var along := 0.0
	for i in range(1, rows.size()):
		var r0: Vector2 = rows[i - 1]
		var r1: Vector2 = rows[i]
		var ln := r0.distance_to(r1)
		if ln < 1e-4:
			continue
		var sl := (r1 - r0) / ln
		for j in sides:
			var q := (b[0] as PackedVector3Array).size()
			var a0 := TAU * float(j) / float(sides)
			var a1 := TAU * float(j + 1) / float(sides)
			var am := (a0 + a1) * 0.5
			for e: Array in [[a0, r0, 0.0], [a1, r0, 0.0], [a1, r1, 1.0], [a0, r1, 1.0]]:
				var ang: float = e[0]
				var d := x * cos(ang) + z * sin(ang)
				var dn := x * cos(am) + z * sin(am) if flat else d
				var rr: Vector2 = e[1]
				b[0].append(o + d * rr.x + axis * rr.y)
				b[1].append((dn * sl.y - axis * sl.x).normalized())
				var col: Color = cols[mini(i - 1 + int(e[2]), cols.size() - 1)]
				b[2].append(Color(col, 1.0 if kind == "glow" else 0.0))
				var uu := Vector2(ang / TAU * around, -(along + ln * float(e[2])))
				b[3].append(Vector2(-uu.y, uu.x) if kind == "wood" else uu)
				var t := (z * cos(ang) - x * sin(ang)) if kind != "wood" else (axis * sl.y + d * sl.x)
				b[4].append_array([t.x, t.y, t.z, 1.0 if kind != "wood" else -1.0])
			var f: Vector3 = (b[0][q + 1] - b[0][q]).cross(b[0][q + 2] - b[0][q])
			if f.length() < 1e-7:
				f = (b[0][q + 2] - b[0][q]).cross(b[0][q + 3] - b[0][q])
			if f.dot(b[1][q]) > 0.0:
				b[5].append_array([q, q + 2, q + 1, q, q + 3, q + 2])
			else:
				b[5].append_array([q, q + 1, q + 2, q, q + 2, q + 3])
		along += ln

func _blob(c: Vector3, r: Vector3, col: Color) -> void:
	var rows := []
	var cols := []
	for i in 7:
		var a := PI * float(i) / 6.0
		rows.append(Vector2(sin(a) * (r.x + r.z) * 0.5, -cos(a) * r.y))
		cols.append(col.darkened(0.3 * (1.0 - float(i) / 6.0)))
	_lathe("stone", c, rows, 10, cols)

# ───── ДОМ ─────

# скат крыши: четырёхугольник снаружи, доски снизу, торцы. a, b — свес (слева и справа), c, e — конёк
func _slope(a: Vector3, b: Vector3, c: Vector3, e: Vector3, th: float, col: Color, under: Color) -> void:
	var n := (b - a).cross(e - a).normalized()
	if n.y < 0.0:
		n = -n
	var u := (b - a).normalized()
	var dn := (a - e)
	dn = (dn - u * dn.dot(u)).normalized()
	_poly("tiles", [a, b, c, e], [n], u, dn, col, e)
	var d := -n * th
	_poly("wood", [a + d, b + d, c + d, e + d], [-n], u, dn, under)
	for s: Array in [[a, b, dn], [b, c, u], [e, a, -u]]:
		_poly("wood", [s[0], s[1], (s[1] as Vector3) + d, (s[0] as Vector3) + d], [s[2]], ((s[1] as Vector3) - s[0]).normalized(), n * -1.0, under.lightened(0.1))

func _house(h: Dictionary) -> void:
	var x0: float = h["x0"]
	var z0: float = h["z0"]
	var x1: float = h["x1"]
	var z1: float = h["z1"]
	var y0: float = h["y0"]
	var wh: float = h["wh"]
	var t: float = h["t"]
	var floors: int = h["floors"]
	var door: Vector3 = h["door"]
	var d: Vector2i = h["d"]
	var wall: Color = h["wall"]
	var roof: Color = h["roof"]
	var kind := "wood" if guess(wall) == "wood" and wall.s > 0.44 else "plaster"
	var tim := Color(0.36, 0.25, 0.16) if kind == "plaster" else wall.darkened(0.4)
	var stone := Color(0.52, 0.5, 0.47)
	var top := y0 + wh
	for w: Array in h["walls"]:
		var a: Vector3 = w[0]
		var b: Vector3 = w[1]
		_box(a, b, wall, kind, Transform3D.IDENTITY, 0.0)
		if a.y < y0 + 0.1:   # каменный цоколь
			var g := Vector3(0.07, 0, 0.07)
			_box(a - g * (Vector3(0, 0, 1) if b.x - a.x > b.z - a.z else Vector3(1, 0, 0)), Vector3(b.x, y0 + 0.78, b.z) + g * (Vector3(0, 0, 1) if b.x - a.x > b.z - a.z else Vector3(1, 0, 0)), stone, "stone")
	# обвязка: по верху стен и между этажами
	for k in range(1, floors + 1):
		var y := y0 + 3.3 * float(k) - (0.24 if k == floors else 0.12)
		for e: Array in [[Vector3(x0, y, z0 - 0.05), Vector3(x1, y + 0.24, z0 + t + 0.05)], [Vector3(x0, y, z1 - t - 0.05), Vector3(x1, y + 0.24, z1 + 0.05)],
				[Vector3(x0 - 0.05, y, z0), Vector3(x0 + t + 0.05, y + 0.24, z1)], [Vector3(x1 - t - 0.05, y, z0), Vector3(x1 + 0.05, y + 0.24, z1)]]:
			_box(e[0], e[1], tim, "wood")
	for side: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		_wall_trim(h, side, side == d, door, tim, kind)
	# крыша: два ската под 45°, свес чуть ниже стен
	var along_x := (x1 - x0) >= (z1 - z0)
	var mid := Vector3((x0 + x1) * 0.5, top, (z0 + z1) * 0.5)
	var half := ((z1 - z0) if along_x else (x1 - x0)) * 0.5
	var ln := ((x1 - x0) if along_x else (z1 - z0)) * 0.5
	var ax := Vector3.RIGHT if along_x else Vector3.BACK
	var sd := Vector3.BACK if along_x else Vector3.RIGHT
	var under := Color(0.4, 0.28, 0.18)
	var over := 0.45
	var ridge := mid + Vector3.UP * (half + 0.1)
	for s: float in [-1.0, 1.0]:
		var eave := mid + sd * s * (half + over) + Vector3.UP * (0.1 - over)
		_slope(eave - ax * (ln + over), eave + ax * (ln + over), ridge + ax * (ln + over), ridge - ax * (ln + over), 0.12, roof, under)
		# фронтон и доски по его краю
		var g := mid + ax * s * ln
		var n := ax * s
		for off: float in [0.0, -t]:
			_poly(kind, [g + n * off - sd * half, g + n * off + sd * half, g + n * off + Vector3.UP * half], [n if off == 0.0 else -n], sd, Vector3.DOWN, wall)
		_box(g + Vector3(-0.09, 0, -0.09) - n * 0.02, g + Vector3(0.09, half - 0.1, 0.09), tim, "wood")
		for s2: float in [-1.0, 1.0]:
			var a := mid + ax * s * (ln + over + 0.02) + sd * s2 * (half + over) + Vector3.UP * (-over - 0.02)
			var b := mid + ax * s * (ln + over + 0.02) + Vector3.UP * (half - 0.0)
			_beam(a, b, 0.2, 0.06, n, tim)
	_beam(ridge - ax * (ln + over + 0.03) + Vector3.UP * 0.02, ridge + ax * (ln + over + 0.03) + Vector3.UP * 0.02, 0.16, 0.2, Vector3.UP.cross(ax), roof.darkened(0.25))
	# потолок
	_box(Vector3(x0 + 0.05, top - 0.03, z0 + 0.05), Vector3(x1 - 0.05, top + 0.05, z1 - 0.05), under, "wood", Transform3D.IDENTITY, 0.0)

# брус от a до b: высота hh, толщина th вдоль n
# прямой прут или балка от точки до точки
func _strut(a: Vector3, b: Vector3, t: float, col: Color, kind: String) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var ln := a.distance_to(b)
	_box(Vector3(-t * 0.5, 0, -t * 0.5), Vector3(t * 0.5, ln, t * 0.5), col, kind, Transform3D(Basis(x, y, x.cross(y)), a))

func _beam(a: Vector3, b: Vector3, hh: float, th: float, n: Vector3, col: Color) -> void:
	var x := (b - a).normalized()
	var y := n.cross(x).normalized()
	var ln := a.distance_to(b)
	_box(Vector3(-ln * 0.5, -hh * 0.5, -th * 0.5), Vector3(ln * 0.5, hh * 0.5, th * 0.5), col, "wood", Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))

# окна и подкосы на одной стене. n — наружу, u — вдоль стены
func _wall_trim(h: Dictionary, side: Vector2i, is_door: bool, door: Vector3, tim: Color, kind: String) -> void:
	var n := Vector3(side.x, 0, side.y)
	var u := Vector3(absf(n.z), 0, absf(n.x))
	var c := Vector3((float(h["x0"]) + float(h["x1"])) * 0.5, h["y0"], (float(h["z0"]) + float(h["z1"])) * 0.5)
	var hl := ((float(h["x1"]) - float(h["x0"])) if side.x == 0 else (float(h["z1"]) - float(h["z0"]))) * 0.5
	var out := ((float(h["x1"]) - float(h["x0"])) if side.x != 0 else (float(h["z1"]) - float(h["z0"]))) * 0.5
	var t: float = h["t"]
	var m := c + n * (out - t * 0.5)          # середина стены по толщине
	var spots := [-hl * 0.52, hl * 0.52]
	for fl in int(h["floors"]):
		var y := 3.3 * float(fl)
		if kit.d.windows:
			for q: float in spots:
				if is_door and fl == 0 and absf((m + u * q - door).dot(u)) < 1.35:
					continue
				_window(m + u * q + Vector3.UP * (y + 1.75), u, n, 0.46, 0.55, t * 0.5, tim)
		if kind == "plaster" and not is_door:
			# подкосы по углам — фахверк
			for s: float in [-1.0, 1.0]:
				_beam(m + n * (t * 0.5 + 0.005) + u * s * (hl - 0.45) + Vector3.UP * (y + 0.8), m + n * (t * 0.5 + 0.005) + u * s * (hl - 0.02 - 0.45 * 0.2) + Vector3.UP * (y + 3.0), 0.14, 0.07, n, tim)

func _window(c: Vector3, u: Vector3, n: Vector3, hw: float, hh: float, ht: float, tim: Color) -> void:
	var xf := Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), c)
	_box(Vector3(-hw, -hh, -ht - 0.02), Vector3(hw, hh, ht + 0.02), Color(0.2, 0.27, 0.33), "glass", xf, 0.0)
	var o := ht + 0.07
	for e: Array in [[Vector3(-hw - 0.1, hh, -o), Vector3(hw + 0.1, hh + 0.11, o)], [Vector3(-hw - 0.14, -hh - 0.12, -o - 0.05), Vector3(hw + 0.14, -hh, o + 0.05)],
			[Vector3(-hw - 0.1, -hh, -o), Vector3(-hw, hh, o)], [Vector3(hw, -hh, -o), Vector3(hw + 0.1, hh, o)],
			[Vector3(-0.025, -hh, -ht - 0.045), Vector3(0.025, hh, ht + 0.045)], [Vector3(-hw, 0.05, -ht - 0.045), Vector3(hw, 0.1, ht + 0.045)]]:
		_box(e[0], e[1], tim, "wood", xf)
	# ставни снаружи
	var s := signf(xf.basis.z.dot(n))
	for k: float in [-1.0, 1.0]:
		var a := Vector3(k * (hw + 0.12), -hh - 0.02, s * (ht + 0.02))
		_box(a, Vector3(k * (hw + 0.12 + hw * 0.8), hh + 0.04, s * (ht + 0.07)), tim.lightened(0.12), "wood", xf)

# ───── МЕЛЬНИЦА, БАШНИ ─────

# четырёхскатная крыша: p — середина низа
func _pyramid(p: Vector3, half: float, high: float, col: Color) -> void:
	var tip := p + Vector3.UP * high
	for i in 4:
		var a := TAU * (float(i) + 0.5) / 4.0
		var c0 := p + Vector3(cos(a), 0, sin(a)) * half * sqrt(2.0)
		var c1 := p + Vector3(cos(a + TAU / 4.0), 0, sin(a + TAU / 4.0)) * half * sqrt(2.0)
		var n := (c1 - c0).cross(tip - c0).normalized()
		if n.y < 0.0:
			n = -n
		var u := (c1 - c0).normalized()
		_poly("tiles", [c0, c1, tip], [n], u, ((c0 + c1) * 0.5 - tip).normalized(), col, tip)
		_beam(c0, tip, 0.09, 0.09, n, col.darkened(0.3))
		_beam(c0 + Vector3.DOWN * 0.05, c1 + Vector3.DOWN * 0.05, 0.12, 0.08, n, Color(0.36, 0.25, 0.16))
	_poly("wood", [p + Vector3(-half, 0, -half), p + Vector3(half, 0, -half), p + Vector3(half, 0, half), p + Vector3(-half, 0, half)], [Vector3.DOWN], Vector3.RIGHT, Vector3.BACK, Color(0.4, 0.28, 0.18))

func _mill(p: Vector3, fw: Vector3, h: float, r: float, wall: Color, roof: Color) -> void:
	_lathe("stone", p, [Vector2(1.85, 0), Vector2(1.72, 1.7), Vector2(1.6, 1.78)], 20, [Color(0.6, 0.58, 0.54)])
	_lathe("plaster", p, [Vector2(1.6, 1.75), Vector2(r + 0.12, h)], 20, [wall.darkened(0.12), wall])
	var tim := Color(0.36, 0.25, 0.16)
	for y: float in [1.8, (h + 1.8) * 0.5, h - 0.1]:
		var rr := lerpf(1.6, r + 0.12, (y - 1.75) / (h - 1.75)) + 0.05
		_lathe("wood", p, [Vector2(rr - 0.05, y - 0.09), Vector2(rr, y - 0.08), Vector2(rr, y + 0.08), Vector2(rr - 0.05, y + 0.09)], 20, [tim])
	_lathe("tiles", p, [Vector2(r + 0.6, h - 0.25), Vector2(r * 0.55, h + 1.1), Vector2(0.0, h + 2.0)], 20, [roof.darkened(0.1), roof, roof])
	_lathe("wood", p, [Vector2(0.0, h - 0.1), Vector2(r + 0.6, h - 0.27)], 20, [Color(0.4, 0.28, 0.18)])
	var u := Vector3.UP.cross(fw)
	var xf := Transform3D(Basis(u, Vector3.UP, fw), p + fw * 1.78)
	_box(Vector3(-0.5, 0.3, -0.25), Vector3(0.5, 2.3, 0.12), Color(0.42, 0.29, 0.18), "wood", xf)
	for k: float in [-1.0, 1.0]:
		_box(Vector3(k * 0.5, 0.2, -0.3), Vector3(k * 0.66, 2.3, 0.2), tim, "wood", xf)
	_box(Vector3(-0.72, 2.3, -0.3), Vector3(0.72, 2.48, 0.22), tim, "wood", xf)
	if kit.d.windows:
		var wy := lerpf(1.75, h, 0.45)
		_window(p + fw.rotated(Vector3.UP, 1.9) * (lerpf(1.6, r + 0.12, 0.45) - 0.12) + Vector3.UP * wy, u.rotated(Vector3.UP, 1.9), fw.rotated(Vector3.UP, 1.9), 0.3, 0.4, 0.12, tim)

func _wizard(p: Vector3, r: float, top: float, stone: Color, glow: Color) -> void:
	var rows := [Vector2(r * 1.22, -0.5), Vector2(r * 1.12, 1.2), Vector2(r * 1.0, 1.6)]
	var y := 1.6
	while y < top - 0.1:
		var y2 := minf(y + 7.0, top)
		rows.append(Vector2(lerpf(r, r * 0.7, y2 / top), y2))
		y = y2
	_lathe("stone", p, rows, 16, [stone.lightened(0.08)])
	y = 8.6
	while y < top + 0.5:
		var rr := lerpf(r, r * 0.7, y / top)
		_lathe("stone", p, [Vector2(rr, y - 0.35), Vector2(rr + 0.28, y - 0.15), Vector2(rr + 0.28, y + 0.15), Vector2(rr, y + 0.3)], 16, [stone.lightened(0.16)])
		for k in 4:
			var a := TAU * (float(k) + 0.25) / 4.0 + y
			var d := Vector3(cos(a), 0, sin(a))
			if y < top - 3.0:
				var xf := Transform3D(Basis(Vector3.UP.cross(d), Vector3.UP, d), p + d * (rr - 0.25) + Vector3.UP * (y + 2.4))
				_box(Vector3(-0.22, -0.8, -0.2), Vector3(0.22, 0.8, 0.2), glow, "glow", xf)
				_box(Vector3(-0.4, -1.0, -0.3), Vector3(0.4, -0.8, 0.32), stone.lightened(0.2), "stone", xf)
				_box(Vector3(-0.4, 0.8, -0.3), Vector3(0.4, 1.0, 0.32), stone.lightened(0.2), "stone", xf)
		y += 7.0
	var rt := r * 0.7
	_lathe("tiles", p, [Vector2(rt + 0.7, top - 0.2), Vector2(rt * 0.6, top + 3.6), Vector2(0.3, top + 8.6)], 16, [stone.lightened(0.05)])
	_lathe("wood", p, [Vector2(0.0, top - 0.1), Vector2(rt + 0.7, top - 0.21)], 16, [stone])
	_lathe("glow", p, [Vector2(0.0, top + 8.0), Vector2(0.45, top + 9.2), Vector2(0.0, top + 11.0)], 6, [glow], Vector3.UP, 0.0, true)

# ───── МЕЛОЧИ ─────

func _column(p: Vector3, r: float, h: float, col: Color, kind: String) -> void:
	_lathe(kind, p, [Vector2(0, -0.05), Vector2(r * 1.35, -0.05), Vector2(r * 1.35, h * 0.08), Vector2(r, h * 0.12), Vector2(r * 0.86, h * 0.9), Vector2(r * 1.2, h * 0.94), Vector2(r * 1.2, h), Vector2(0, h)], 12, [col])

func _barrel(p: Vector3) -> void:
	_lathe("wood", p, [Vector2(0.24, 0), Vector2(0.3, 0.2), Vector2(0.32, 0.4), Vector2(0.3, 0.6), Vector2(0.24, 0.8), Vector2(0.21, 0.8), Vector2(0.2, 0.75), Vector2(0, 0.75)], 14, [Color(0.5, 0.33, 0.18)])
	for y: float in [0.14, 0.62]:
		_lathe("metal", p, [Vector2(0.285, y - 0.035), Vector2(0.31, y - 0.03), Vector2(0.312, y + 0.03), Vector2(0.285, y + 0.035)], 14, [Color(0.3, 0.3, 0.32)])

func _well(p: Vector3) -> void:
	_lathe("stone", p, [Vector2(0.84, -0.4), Vector2(0.8, 0.7), Vector2(0.84, 0.72), Vector2(0.84, 0.84), Vector2(0.55, 0.84), Vector2(0.55, 0.3)], 18, [Color(0.55, 0.55, 0.56)])
	_lathe("glass", p, [Vector2(0.56, 0.5), Vector2(0.0, 0.5)], 18, [Color(0.15, 0.3, 0.42)])

func _fire(p: Vector3) -> void:
	for k in 9:
		var a := TAU * float(k) / 9.0
		var r := 0.13 + 0.03 * float(k % 3)
		_lathe("rock", p + Vector3(cos(a), 0, sin(a)) * 0.68, [Vector2(0, -0.1), Vector2(r, 0.0), Vector2(r * 0.8, r * 0.9), Vector2(0, r * 1.2)], 7, [Color(0.42, 0.41, 0.4)], Vector3.UP, a)
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.3
		var d := Vector3(cos(a), 0.0, sin(a))
		_log(p + d * 0.5 + Vector3.UP * 0.05, p - d * 0.08 + Vector3.UP * 0.4, 0.07, Color(0.32, 0.2, 0.12))
	_flame(p + Vector3.UP * 0.15, 1.0)

func _log(a: Vector3, b: Vector3, r: float, col: Color) -> void:
	_lathe("wood", a, [Vector2(0, 0), Vector2(r, 0), Vector2(r * 0.9, a.distance_to(b)), Vector2(0, a.distance_to(b))], 8, [col], (b - a).normalized())

# язычки пламени
func _flame(p: Vector3, s: float) -> void:
	for k in 5:
		var a := TAU * float(k) / 5.0
		var h := s * (0.85 if k == 0 else 0.4 + 0.09 * float(k % 3))
		var o := p + Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else 0.13 * s)
		var ax := (Vector3.UP + Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else 0.25)).normalized()
		_lathe("glow", o, [Vector2(0, 0), Vector2(0.13 * s, h * 0.22), Vector2(0.09 * s, h * 0.55), Vector2(0, h)], 7, [Color(1.0, 0.8, 0.3), Color(1.0, 0.62, 0.16), Color(1.0, 0.42, 0.08), Color(0.95, 0.25, 0.05)], ax)

func _tent(p: Vector3, col: Color) -> void:
	var h := 1.55
	var w := 1.25
	var l := 1.25
	for s: float in [-1.0, 1.0]:
		var a := p + Vector3(s * w, 0, -l)
		var b := p + Vector3(s * w, 0, l)
		var m0 := p + Vector3(s * w * 0.42, h * 0.48, -l * 0.98)
		var m1 := p + Vector3(s * w * 0.42, h * 0.48, l * 0.98)
		var n := Vector3(s * h, w, 0).normalized()
		# полотно провисает
		_poly("cloth", [a, b, m1, m0], [(n + Vector3(s * 0.0, 0.25, 0)).normalized(), (n + Vector3(0, 0.25, 0)).normalized(), n, n], Vector3.BACK, Vector3.DOWN, col)
		_poly("cloth", [m0, m1, p + Vector3(0, h, l), p + Vector3(0, h, -l)], [n, n, (n + Vector3(s * 0.25, 0, 0)).normalized(), (n + Vector3(s * 0.25, 0, 0)).normalized()], Vector3.BACK, Vector3.DOWN, col)
		var e := p + Vector3(0, 0, s * l * 0.97)
		var dk := col.darkened(0.3)
		for q: float in [-1.0, 1.0]:   # полог
			_poly("cloth", [e + Vector3(q * w * 0.95, 0, 0), e + Vector3(q * 0.12, 0, 0.0), e + Vector3(0, h * 0.97, 0), e + Vector3(q * w * 0.42, h * 0.46, 0)], [Vector3(0, 0, s)], Vector3.RIGHT, Vector3.DOWN, dk)
		_poly("plain", [e + Vector3(-0.12, 0, 0), e + Vector3(0.12, 0, 0), e + Vector3(0, h * 0.97, 0)], [Vector3(0, 0, s)], Vector3.RIGHT, Vector3.DOWN, Color(0.05, 0.04, 0.03))
		_log(p + Vector3(0, -0.1, s * (l + 0.03)), p + Vector3(0, h + 0.16, s * (l + 0.03)), 0.04, Color(0.4, 0.28, 0.17))
	_log(p + Vector3(0, h, -l - 0.1), p + Vector3(0, h, l + 0.1), 0.035, Color(0.4, 0.28, 0.17))

# палатка героя: вход вдоль +Z открыт, внутри спальник, снаружи растяжки с колышками
func _camptent(p: Vector3, col: Color, bed: Color) -> void:
	var h := 1.6
	var w := 1.25
	var l := 1.3
	var wood := Color(0.42, 0.3, 0.19)
	var nz := 6
	var nt := 5
	for s: float in [-1.0, 1.0]:
		# скат сеткой: провисает между стойками и к середине
		var at := func(i: int, k: int) -> Vector3:
			var u := float(i) / float(nz) * 2.0 - 1.0
			var t := float(k) / float(nt)
			var sag := sin(t * PI) * 0.09 + (1.0 - u * u) * t * 0.05
			return p + Vector3(s * (w * (1.0 - t) - sag * 0.8), h * t - sag * 0.5 - (0.08 if k == 0 else 0.0), u * l)
		for i in nz:
			for k in nt:
				var a: Vector3 = at.call(i, k)
				var b: Vector3 = at.call(i + 1, k)
				var c: Vector3 = at.call(i + 1, k + 1)
				var d: Vector3 = at.call(i, k + 1)
				var n := (b - a).cross(d - a).normalized()
				if n.x * s < 0.0:
					n = -n
				var cc := col.darkened(0.12) if (i == 0 or i == nz - 1) else col
				_poly("cloth", [a, b, c, d], [n], Vector3.BACK, Vector3.DOWN, cc)
				var inn := n * 0.015
				_poly("cloth", [a - inn, b - inn, c - inn, d - inn], [-n], Vector3.BACK, Vector3.DOWN, cc.darkened(0.25))
		# откинутый полог у входа
		var e := p + Vector3(0, 0, l)
		var f0 := e + Vector3(s * w * 0.98, 0, 0)
		var f1 := e + Vector3(s * w * 0.62, 0, 0.16)
		var f2 := e + Vector3(s * w * 0.3, h * 0.62, 0.08)
		var f3 := e + Vector3(s * 0.02, h * 0.98, 0)
		for sd: float in [1.0, -1.0]:
			_poly("cloth", [f0 + Vector3(0, 0, 0.004 * sd), f1 + Vector3(0, 0, 0.004 * sd), f2 + Vector3(0, 0, 0.004 * sd), f3 + Vector3(0, 0, 0.004 * sd)], [Vector3(0, 0, sd)], Vector3.RIGHT, Vector3.DOWN, col.darkened(0.2))
		# растяжки
		for z: float in [-1.0, 1.0]:
			var peg := p + Vector3(s * (w + 0.75), 0.02, z * (l + 0.25))
			_log(p + Vector3(s * w * 0.42, h * 0.58, z * l), peg + Vector3(0, 0.08, 0), 0.009, Color(0.8, 0.74, 0.6))
			_log(peg + Vector3(0, -0.15, 0), peg + Vector3(s * 0.05, 0.16, 0), 0.022, wood)
	# задняя стенка (снаружи и внутри)
	for sd: float in [-1.0, 1.0]:
		var z0 := -l + 0.02 * sd
		_poly("cloth", [p + Vector3(-w, -0.08, z0), p + Vector3(w, -0.08, z0), p + Vector3(0, h * 0.98, z0)], [Vector3(0, 0, sd)], Vector3.RIGHT, Vector3.DOWN, col.darkened(0.22))
	for z: float in [-l - 0.03, l + 0.03]:
		_log(p + Vector3(0, -0.15, z), p + Vector3(0, h + 0.18, z), 0.035, wood)
	_log(p + Vector3(0, h + 0.01, -l - 0.12), p + Vector3(0, h + 0.01, l + 0.12), 0.028, wood)
	# пол, спальник, подушка, фонарик
	_box(p + Vector3(-w * 0.94, -0.1, -l), p + Vector3(w * 0.94, 0.04, l * 0.98), col.darkened(0.45), "cloth")
	_box(p + Vector3(-0.42, 0.04, -l + 0.2), p + Vector3(0.36, 0.2, l - 0.35), bed, "cloth", Transform3D.IDENTITY, 0.07)
	_box(p + Vector3(-0.44, 0.19, -0.35), p + Vector3(0.38, 0.24, 0.1), bed.lightened(0.25), "cloth", Transform3D.IDENTITY, 0.02)
	_box(p + Vector3(-0.32, 0.18, -l + 0.24), p + Vector3(0.26, 0.32, -l + 0.6), Color(0.85, 0.8, 0.7), "cloth", Transform3D.IDENTITY, 0.06)
	_box(p + Vector3(0.62, 0.04, 0.5), p + Vector3(0.78, 0.09, 0.66), Color(0.2, 0.18, 0.16), "plain")
	_box(p + Vector3(0.645, 0.09, 0.525), p + Vector3(0.755, 0.25, 0.635), Color(1.0, 0.72, 0.3), "glow")
	_box(p + Vector3(0.62, 0.25, 0.5), p + Vector3(0.78, 0.29, 0.66), Color(0.2, 0.18, 0.16), "plain")

# ───── КАМЕНЬ ─────

func _add(m: ArrayMesh, at: Vector3, turn := 0.0) -> void:
	if m == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = at
	mi.rotation.y = turn
	_extra.append(mi)

# стоячий камень: сужается кверху, на макушке мох
func _menhir(p: Vector3, w: float, h: float, col: Color, moss: Color) -> void:
	var vg := VoxGrid.new()
	vg.setup(w * 1.7, h + 0.4, 0.8, h / 26.0)
	var ln := h + 0.6
	for iy in vg.h:
		for iz in vg.w:
			for ix in vg.w:
				var q := vg.pos(ix, iy, iz)
				var t := clampf((q.y + 0.6) / ln, 0.0, 1.0)
				var a := Vector2(w * lerpf(1.2, 0.72, t), w * lerpf(0.95, 0.6, t))
				var top := h - absf(q.x) * 0.35
				if q.y < top and pow(absf(q.x) / a.x, 3.0) + pow(absf(q.z) / a.y, 3.0) < 1.0:
					vg.vset(ix, iy, iz, 3 if q.y > top - h * 0.05 else 1)
	_add(kit.stone(vg, [Color.BLACK, col, col.darkened(0.2), moss], null, true), p)

# летающий остров: плоский верх с травой, снизу скала
func _island(p: Vector3, r: float, deep: float, grass: Color, rock: Color) -> void:
	var st := maxf(r / 11.0, 0.4)
	var w := int(ceil(r * 1.25 / st)) * 2 + 5
	var h := int(ceil((deep * 1.15 + 1.5) / st)) + 5
	var hx := float(w - 1) * 0.5
	var nz := FastNoiseLite.new()
	nz.seed = int(p.x * 3.0 + p.z)
	nz.frequency = 0.16 * 8.0 / r
	nz.fractal_octaves = 4
	var den := PackedFloat32Array()
	den.resize(w * w * h)
	for y in h:
		var py := (float(y) - float(h - 4)) * st           # 0 — верх острова
		for z in w:
			for x in w:
				var q := Vector3((float(x) - hx) * st, py, (float(z) - hx) * st)
				var rr := Vector2(q.x, q.z).length()
				var low := clampf(-py / (deep * 1.05), 0.0, 1.0)
				var edge := r * 0.98 * pow(1.0 - low, 0.62)
				var side := edge - rr + nz.get_noise_3d(q.x + p.x, q.y * 0.6, q.z + p.z) * r * 0.34 * (0.35 + low)
				den[(y * w + z) * w + x] = minf(side * 0.7, -py) / st + 0.5
	var net := RealMesh.nets(den, w, h)
	var v: PackedVector3Array = net[0]
	var ix: PackedInt32Array = net[1]
	if ix.is_empty():
		return
	for i in v.size():
		v[i] = Vector3((v[i].x - hx) * st, (v[i].y - float(h - 4)) * st, (v[i].z - hx) * st)
	var nn := RealMesh.normals(v, ix)
	var cc := PackedColorArray()
	var u1 := PackedVector2Array()
	var u2 := PackedVector2Array()
	for i in v.size():
		var c := rock.darkened(clampf(-v[i].y / (deep * 2.0), 0.0, 0.35))
		cc.append(Color(c, smoothstep(0.35, 0.75, nn[i].y) * smoothstep(-2.2, -0.5, v[i].y)))
		u1.append(Vector2(grass.r, grass.g))
		u2.append(Vector2(grass.b, 0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = cc
	arr[Mesh.ARRAY_TEX_UV] = u1
	arr[Mesh.ARRAY_TEX_UV2] = u2
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, kit.stone_mat())
	_add(m, p)

# деревце на острове
func _tree(p: Vector3, h: float, leaf: Color) -> void:
	_log(p + Vector3.DOWN * 0.3, p + Vector3.UP * (h + 0.3), 0.16, Color(0.4, 0.28, 0.17))
	_add(kit.bush(2.6, leaf, int(p.x * 10.0)), p + Vector3.UP * (h - 0.5))
