class_name HomeLook
extends RefCounted
## АНИМЕ-ВИД СВОЕГО ДОМА: фахверк, скруглённые камни, черепица по штуке, арочные окна и дверь (config/home.tres → «Вид» → look).
## Код дома (scripts/dungeon/12x_home.gd) зовёт те же куски, что и для кубиков: пол, столбы, стена, крыша, крыльцо, мебель —
## поэтому вид годится и готовому дому, и дому из частей. Всё копится в буфер, flush() отдаёт одну сетку.
## Мазки — sprites/home/paint.png (tools/home/paint.py), свет — shaders/home_toon.gdshader.

enum {PLASTER, WOOD, STONE, TILE, CLOTH, WEAVE, LEAF, GLOW}
const SG: Array[float] = [-1.0, -1.0, 1.0, 1.0]        # куда у стены этой стороны растёт её «вдоль» против местной оси X
const DIRS: Array[Vector3] = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
const T := 0.15              # полтолщины стены, как HM_T
const EAVE := 0.55           # вынос крыши вниз по скату
const GABLE := 0.42          # и за щипец
const SKY_WIN := [0.98, 1.80, 2.10]    # окно: низ, где начинается арка, верх
const DOOR := [1.94, 2.28]             # дверь: где начинается арка, верх

static var _mat: ShaderMaterial = null
static var _glass: ShaderMaterial = null
static var _bx: Array = []          # углы, оси и кромки скруглённого ящика по вершинам треугольников
static var _was := []
static var _tpl := {}               # готовые мелочи: черепица, лист, цветок

var d: HomeDef
var hulls: Array[PackedVector3Array] = []     # выпуклые куски крыши для столкновений
var gables: Array[Dictionary] = []            # щипцы: {at, dir}: над дверью под щипцом есть козырёк
var _r := RandomNumberGenerator.new()
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()
var _w := PackedVector2Array()
var _gv := PackedVector3Array()
var _gn := PackedVector3Array()
var _gu := PackedVector2Array()

func _init(def: HomeDef) -> void:
	d = def

# ───── МАТЕРИАЛЫ ─────

static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/home_toon.gdshader")
		_mat.set_shader_parameter("paint", load("res://sprites/home/paint.png"))
		_glass = ShaderMaterial.new()
		_glass.shader = load("res://shaders/home_glass.gdshader")
	return _mat

## ночь 0..1: светятся окна и фонари. look — свет, как у героя
static func night(k: float, look: int, warm: Color) -> void:
	var now := [snappedf(k, 0.01), look, warm]
	if now == _was:
		return
	_was = now
	mat().set_shader_parameter("glow", k)
	_mat.set_shader_parameter("look", look)
	_glass.set_shader_parameter("glow", k)
	_glass.set_shader_parameter("warm", warm)

## lod — с упрощениями для дали (дольше собирается: для своего дома, который строят на ходу, не нужно)
func flush(root: Node3D, lod := false) -> MeshInstance3D:
	if _v.is_empty() and _gv.is_empty():
		return null
	mat()
	var mesh := ArrayMesh.new()
	if not _v.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v
		a[Mesh.ARRAY_NORMAL] = _n
		a[Mesh.ARRAY_COLOR] = _c
		a[Mesh.ARRAY_TEX_UV] = _u
		a[Mesh.ARRAY_TEX_UV2] = _w
		if lod:
			MeshLod.add(mesh, a, _mat)
		else:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mesh.surface_set_material(0, _mat)
	if not _gv.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _gv
		a[Mesh.ARRAY_NORMAL] = _gn
		a[Mesh.ARRAY_TEX_UV] = _gu
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _glass)
	_v = PackedVector3Array(); _n = PackedVector3Array(); _c = PackedColorArray(); _u = PackedVector2Array(); _w = PackedVector2Array()
	_gv = PackedVector3Array(); _gn = PackedVector3Array(); _gu = PackedVector2Array()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	return mi

# ───── ИЗ ЧЕГО СКЛАДЫВАЮТ ─────

func _col(c: Color, kind: int) -> Color:
	return Color(c.r, c.g, c.b, float(kind) / 8.0)

func _vary(c: Color, k := 0.08) -> Color:      # каждая доска и камень чуть своего цвета
	var o := c.lightened(_r.randf() * k) if _r.randf() < 0.5 else c.darkened(_r.randf() * k)
	o.h = fposmod(o.h + _r.randf_range(-0.012, 0.012), 1.0)
	return o

func _tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, col: Color, w := Vector2.ZERO) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		_v.append(a); _v.append(c); _v.append(b)
		_n.append(na); _n.append(nc); _n.append(nb)
		_u.append(ua); _u.append(uc); _u.append(ub)
	else:
		_v.append(a); _v.append(b); _v.append(c)
		_n.append(na); _n.append(nb); _n.append(nc)
		_u.append(ua); _u.append(ub); _u.append(uc)
	for i in 3:
		_c.append(col)
		_w.append(w)

func _quad(p: Array, n: Vector3, uv: Array, col: Color, w := Vector2.ZERO) -> void:
	_tri(p[0], p[1], p[2], n, n, n, uv[0], uv[1], uv[2], col, w)
	_tri(p[0], p[2], p[3], n, n, n, uv[0], uv[2], uv[3], col, w)

static func _box_table() -> Array:
	if not _bx.is_empty():
		return _bx
	var ax := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var tris: Array = []         # [знак угла, ось грани] ×3, кромка
	for i in 3:
		var u: Vector3 = ax[(i + 1) % 3]
		var w: Vector3 = ax[(i + 2) % 3]
		for s: float in [-1.0, 1.0]:
			var n: Vector3 = ax[i] * s
			var q := [n - u - w, n + u - w, n + u + w, n - u + w]
			tris.append([[q[0], n], [q[1], n], [q[2], n], 0.0])
			tris.append([[q[0], n], [q[2], n], [q[3], n], 0.0])
		for s: float in [-1.0, 1.0]:     # кромка вдоль оси i
			for t: float in [-1.0, 1.0]:
				var n1 := u * s
				var n2 := w * t
				var a: Vector3 = n1 + n2 - ax[i]
				var b: Vector3 = n1 + n2 + ax[i]
				tris.append([[a, n1], [b, n1], [b, n2], 1.0])
				tris.append([[a, n1], [b, n2], [a, n2], 1.0])
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var c := Vector3(x, y, z)
				tris.append([[c, Vector3(x, 0, 0)], [c, Vector3(0, y, 0)], [c, Vector3(0, 0, z)], 1.0])
	for t: Array in tris:
		var p := range(3).map(func(k: int) -> Vector3: return (t[k][0] as Vector3) * 0.8 + (t[k][1] as Vector3) * 0.2)
		var nn: Vector3 = t[0][1] + t[1][1] + t[2][1]
		var o := [0, 2, 1] if ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0]).dot(nn) > 0.0 else [0, 1, 2]
		for k: int in o:
			_bx.append([t[k][0], t[k][1], t[3]])
	return _bx

## скруглённый ящик: середина, размер. rough — насколько гуляют углы, sink — тень к низу
func box(xf: Transform3D, size: Vector3, kind: int, c: Color, be := 0.03, rough := 0.0, deep := 0.0) -> void:
	var h := size * 0.5
	be = minf(be, minf(h.x, minf(h.y, h.z)) * 0.7)
	var hi := h - Vector3.ONE * be
	var g := 0 if h.x >= h.y and h.x >= h.z else (1 if h.y >= h.z else 2)       # вдоль чего волокна
	var off := Vector2(_r.randf() * 5.0, _r.randf() * 5.0)
	var col := _col(c, kind)
	var jit := PackedVector3Array()
	if rough > 0.0:
		for i in 8:
			jit.append(Vector3(_r.randf_range(-rough, rough), _r.randf_range(-rough, rough), _r.randf_range(-rough, rough)))
	for q: Array in _box_table():
		var s: Vector3 = q[0]
		var a: Vector3 = q[1]
		var p := s * hi + a * be
		if rough > 0.0:
			p += jit[int(s.x > 0.0) + int(s.y > 0.0) * 2 + int(s.z > 0.0) * 4]
		_v.append(xf * p)
		_n.append(xf.basis * a)
		_c.append(col)
		var ia := 0 if a.x != 0.0 else (1 if a.y != 0.0 else 2)
		var iy := g if g != ia else (g + 1) % 3
		_u.append(Vector2(p[3 - ia - iy], p[iy]) + off)
		_w.append(Vector2(q[2], deep))

func bar(a: Vector3, b: Vector3, kind: int, c: Color, be := 0.03, rough := 0.0, xf := Transform3D.IDENTITY, deep := 0.0) -> void:
	box(xf * Transform3D(Basis.IDENTITY, (a + b) * 0.5), (b - a).abs(), kind, c, be, rough, deep)

## выпуклая пластина: контур в плоскости XY местных осей, толщина по Z, со скосом
func plate(xf: Transform3D, poly: PackedVector2Array, z0: float, z1: float, kind: int, c: Color, be := 0.02) -> void:
	var mid := Vector2.ZERO
	for p in poly:
		mid += p
	mid /= float(poly.size())
	var inn := PackedVector2Array()
	for p in poly:
		inn.append(p + (mid - p).normalized() * be * 1.3)
	var col := _col(c, kind)
	var off := Vector2(_r.randf() * 5.0, _r.randf() * 5.0)
	var m := poly.size()
	for f: Array in [[z1, 1.0], [z0, -1.0]]:
		var z: float = f[0]
		var nz: Vector3 = xf.basis.z * float(f[1])
		var zb := z - be * float(f[1])
		for i in m:
			var j := (i + 1) % m
			if i > 0 and j > 0:
				_tri(xf * Vector3(inn[0].x, inn[0].y, z), xf * Vector3(inn[i].x, inn[i].y, z), xf * Vector3(inn[j].x, inn[j].y, z), nz, nz, nz, inn[0] + off, inn[i] + off, inn[j] + off, col)
			var e := (poly[j] - poly[i]).orthogonal()
			if e.dot((poly[i] + poly[j]) * 0.5 - mid) < 0.0:
				e = -e
			var ne: Vector3 = xf.basis * Vector3(e.x, e.y, 0.0).normalized()
			var a := xf * Vector3(inn[i].x, inn[i].y, z)
			var b := xf * Vector3(inn[j].x, inn[j].y, z)
			var a2 := xf * Vector3(poly[i].x, poly[i].y, zb)
			var b2 := xf * Vector3(poly[j].x, poly[j].y, zb)
			_tri(a, b, b2, nz, nz, ne, inn[i] + off, inn[j] + off, poly[j] + off, col, Vector2(1, 0))
			_tri(a, b2, a2, nz, ne, ne, inn[i] + off, poly[j] + off, poly[i] + off, col, Vector2(1, 0))
			if f[1] > 0.0:
				var a3 := xf * Vector3(poly[i].x, poly[i].y, z0 + be)
				var b3 := xf * Vector3(poly[j].x, poly[j].y, z0 + be)
				_quad([a2, b2, b3, a3], ne, [Vector2(0, 0), Vector2(e.length(), 0), Vector2(e.length(), z1 - z0), Vector2(0, z1 - z0)], col)

## брус по кривой: сечение — прямоугольник со скосом. side — куда смотрит ширина w, t — толщина поперёк
func sweep(path: PackedVector3Array, side: Vector3, w: float, t: float, kind: int, c: Color, xf := Transform3D.IDENTITY, taper := 1.0) -> void:
	var col := _col(c, kind)
	var be := minf(w, t) * 0.22
	var ring: Array = []         # [ширина, толщина, нормаль ширины, нормаль толщины]
	for q: Array in [[1, 1], [1, -1], [-1, -1], [-1, 1]]:
		var sx: float = q[0]
		var sy: float = q[1]
		var one := [[sx * w * 0.5, sy * (t * 0.5 - be), sx, 0.0], [sx * (w * 0.5 - be), sy * t * 0.5, 0.0, sy]]
		if sx * sy > 0.0:
			one.reverse()
		ring.append_array(one)
	var off := Vector2(_r.randf() * 5.0, _r.randf() * 5.0)
	var rows: Array = []
	var run := 0.0
	for i in path.size():
		var dir := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var sd := (side - dir * side.dot(dir)).normalized()
		var th := dir.cross(sd)
		if i > 0:
			run += path[i].distance_to(path[i - 1])
		var k := lerpf(1.0, taper, float(i) / float(maxi(path.size() - 1, 1)))
		var row: Array = []
		for q: Array in ring:
			row.append([xf * (path[i] + (sd * float(q[0]) + th * float(q[1])) * k), xf.basis * (sd * float(q[2]) + th * float(q[3]))])
		rows.append([row, run])
	for i in rows.size() - 1:
		var gone := 0.0
		for j in 8:
			var k := (j + 1) % 8
			var a: Array = rows[i][0][j]
			var b: Array = rows[i][0][k]
			var a2: Array = rows[i + 1][0][j]
			var b2: Array = rows[i + 1][0][k]
			var l := (a[0] as Vector3).distance_to(b[0])
			var u0 := off + Vector2(gone, rows[i][1])
			var u1 := off + Vector2(gone, rows[i + 1][1])
			var edge := Vector2(1.0 if j % 2 == 0 else 0.0, 0.0)
			_tri(a[0], b[0], b2[0], a[1], b[1], b2[1], u0, u0 + Vector2(l, 0), u1 + Vector2(l, 0), col, edge)
			_tri(a[0], b2[0], a2[0], a[1], b2[1], a2[1], u0, u1 + Vector2(l, 0), u1, col, edge)
			gone += l
	for e: Array in [[0, 1], [rows.size() - 1, -1]]:      # торцы
		var row: Array = rows[e[0]][0]
		var n: Vector3 = (xf.basis * (path[e[0]] - path[e[0] + e[1]])).normalized()
		for j in range(1, 7):
			_tri(row[0][0], row[j][0], row[j + 1][0], n, n, n, off, off + Vector2(0.05, 0), off + Vector2(0, 0.05), col)

# готовая мелочь: собрать один раз и ставить копиями
func _stamp(nm: String, make: Callable) -> Array:
	if not _tpl.has(nm):
		var k := HomeLook.new(d)
		make.call(k)
		_tpl[nm] = [k._v, k._n, k._u, k._w]
	return _tpl[nm]

func _put(s: Array, xf: Transform3D, kind: int, c: Color) -> void:
	_v.append_array(xf * (s[0] as PackedVector3Array))
	_n.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (s[1] as PackedVector3Array))
	_u.append_array(Transform2D(0.0, Vector2(_r.randf() * 5.0, _r.randf() * 5.0)) * (s[2] as PackedVector2Array))
	_w.append_array(s[3])
	var col := PackedColorArray()
	col.resize((s[0] as PackedVector3Array).size())
	col.fill(_col(c, kind))
	_c.append_array(col)

# ───── СТЕНЫ ─────

## местные оси стены: X вдоль, Y вверх, Z наружу; начало — середина стены на полу
static func wall_xf(r: Vector2i, s: int, R: float) -> Transform3D:
	var dv := DIRS[s]
	return Transform3D(Basis(Vector3.UP.cross(dv), Vector3.UP, dv), Vector3((float(r.x) + 0.5) * R, 0.0, (float(r.y) + 0.5) * R) + dv * R * 0.5)

func _seed(r: Vector2i, s: int, k := 0) -> void:
	_r.seed = hash([r.x, r.y, s, k])

func _plaster(xf: Transform3D, x0: float, x1: float, y0: float, y1: float) -> void:
	if x1 - x0 < 0.01 or y1 - y0 < 0.01:
		return
	var col := _col(d.wall_color, PLASTER)
	var at := Vector2(xf.origin.x + xf.origin.z, 0.0)
	for f: float in [1.0, -1.0]:
		var n := xf.basis.z * f
		var ys := [y0, clampf(0.55, y0, y1), clampf(d.wall_height - 0.45, y0, y1), y1]      # к полу и под крышей темнее
		for i in 3:
			if ys[i + 1] - ys[i] < 0.01:
				continue
			var p := [Vector3(x0, ys[i], T * f), Vector3(x1, ys[i], T * f), Vector3(x1, ys[i + 1], T * f), Vector3(x0, ys[i + 1], T * f)]
			var from := _v.size()
			_quad(p.map(func(q: Vector3) -> Vector3: return xf * q), n, p.map(func(q: Vector3) -> Vector2: return Vector2(q.x, q.y) + at), col)
			for j in range(from, _v.size()):
				var y := _v[j].y
				_w[j].y = 0.55 * (1.0 - smoothstep(0.0, 0.55, y)) + 0.6 * smoothstep(d.wall_height - 0.45, d.wall_height, y)

# заливка между прямым верхом и аркой, с нижней гранью
func _arch_fill(xf: Transform3D, m: float, hw: float, y0: float, y1: float, top: float) -> void:
	var col := _col(d.wall_color, PLASTER)
	var a := _arch(m, hw, y0, y1, 0.0)
	for i in a.size() - 1:
		for f: float in [1.0, -1.0]:
			var p := [Vector3(a[i].x, a[i].y, T * f), Vector3(a[i + 1].x, a[i + 1].y, T * f), Vector3(a[i + 1].x, top, T * f), Vector3(a[i].x, top, T * f)]
			_quad(p.map(func(q: Vector3) -> Vector3: return xf * q), xf.basis.z * f, p.map(func(q: Vector3) -> Vector2: return Vector2(q.x, q.y)), col, Vector2(0, 0.15))

func _arch(m: float, hw: float, y0: float, y1: float, z: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 9:
		var a := PI * (1.0 - float(i) / 8.0)
		out.append(Vector3(m + cos(a) * hw, y0 + sin(a) * (y1 - y0), z))
	return out

func post(at: Vector2) -> void:
	_r.seed = hash(at)
	var wh := d.wall_height
	bar(Vector3(at.x - 0.19, 0.0, at.y - 0.19), Vector3(at.x + 0.19, wh, at.y + 0.19), WOOD, _vary(d.beam_color), 0.045, 0.012)
	bar(Vector3(at.x - 0.215, -0.06, at.y - 0.215), Vector3(at.x + 0.215, 0.3, at.y + 0.215), STONE, _vary(d.stone_color), 0.07, 0.02)
	bar(Vector3(at.x - 0.235, wh - 0.36, at.y - 0.235), Vector3(at.x + 0.235, wh - 0.24, at.y + 0.235), WOOD, _vary(d.beam_color), 0.03)

## порог под стеной: остаётся, когда саму стену не видно
func sill(r: Vector2i, s: int, a: float, e: float, R: float) -> void:
	_seed(r, s, 1)
	var xf := wall_xf(r, s, R)
	var x := Vector2((a - R * 0.5) * SG[s], (e - R * 0.5) * SG[s])
	bar(Vector3(minf(x.x, x.y), 0.0, -T - 0.05), Vector3(maxf(x.x, x.y), 0.24, T + 0.05), WOOD, _vary(d.beam_color), 0.04, 0.0, xf)

## кусок стены a…e: wins — окна, kind — 0 глухая, 1 с дверью, 2 проход. out — наружная ли, hood — козырёк над дверью
func wall(r: Vector2i, s: int, kind: int, a: float, e: float, wins: Array, R: float, out: bool, hood: bool) -> void:
	_seed(r, s, 2 + int(a > 0.0))
	var xf := wall_xf(r, s, R)
	var wh := d.wall_height
	var x0 := minf((a - R * 0.5) * SG[s], (e - R * 0.5) * SG[s])
	var x1 := maxf((a - R * 0.5) * SG[s], (e - R * 0.5) * SG[s])
	var hw := 0.75 if kind == 1 else 1.5
	var at := x0
	var ws := wins.map(func(q: Vector2) -> Vector2: return Vector2((q.x - R * 0.5) * SG[s], q.y))
	ws.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	var blank: Array = []          # глухие промежутки между ставнями: туда раскосы
	var free := x0
	for q: Vector2 in ws:
		_plaster(xf, at, q.x - q.y, 0.0, wh)
		blank.append(Vector2(free, q.x - q.y - 0.54))
		_plaster(xf, q.x - q.y, q.x + q.y, 0.0, SKY_WIN[0])
		_plaster(xf, q.x - q.y, q.x + q.y, SKY_WIN[2], wh)
		_arch_fill(xf, q.x, q.y, SKY_WIN[1], SKY_WIN[2], SKY_WIN[2])
		_window(xf, q, out)
		at = q.x + q.y
		free = at + 0.54
	_plaster(xf, at, x1, 0.0, wh)
	blank.append(Vector2(free, x1))
	# фахверк снаружи: раскосы на глухих местах, изогнутые
	for q: Vector2 in blank:
		var l := q.y - q.x
		if out and l >= 0.45:
			var z := T + 0.015
			var lo := 0.24
			var hi := wh - 0.2
			if l > 1.7:         # большая стена: стойка посередине и два раскоса домиком
				var mid := (q.x + q.y) * 0.5
				bar(Vector3(mid - 0.09, lo, T - 0.03), Vector3(mid + 0.09, hi, T + 0.05), WOOD, _vary(d.beam_color), 0.025, 0.006, xf)
				_brace(xf, Vector3(q.x + 0.12, lo, z), Vector3(mid - 0.08, hi - 0.35, z))
				_brace(xf, Vector3(q.y - 0.12, lo, z), Vector3(mid + 0.08, hi - 0.35, z))
			elif l < 1.05:      # между окнами — одна стойка
				if q.x > x0 + 0.01 and q.y < x1 - 0.01:
					bar(Vector3((q.x + q.y) * 0.5 - 0.09, lo, T - 0.03), Vector3((q.x + q.y) * 0.5 + 0.09, hi, T + 0.05), WOOD, _vary(d.beam_color), 0.025, 0.006, xf)
			else:
				var turn := _r.randf() < 0.5
				_brace(xf, Vector3(q.x + 0.1 if turn else q.y - 0.1, lo, z), Vector3(q.y - 0.05 if turn else q.x + 0.05, hi, z))
	if out:
		_wall_stones(xf, x0, x1)
	if a > 0.0:
		return
	bar(Vector3(-R * 0.5, wh - 0.23, -T - 0.055), Vector3(R * 0.5, wh - 0.02, T + 0.055), WOOD, _vary(d.beam_color), 0.035, 0.0, xf)
	if out:            # торцы потолочных балок под крышей
		var n := maxi(2, roundi(R / 1.0))
		for i in n:
			var x := (float(i) + 0.5) / float(n) * R - R * 0.5
			bar(Vector3(x - 0.075, wh - 0.33, T), Vector3(x + 0.075, wh - 0.17, T + 0.2), WOOD, _vary(d.beam_color.lightened(0.06)), 0.025, 0.0, xf)
	if kind == 0:
		return
	var y0: float = DOOR[0] if kind == 1 else 1.95
	var y1: float = DOOR[1] if kind == 1 else 2.48
	_plaster(xf, -hw, hw, y1, wh)
	_arch_fill(xf, 0.0, hw, y0, y1, y1)
	var path := PackedVector3Array([Vector3(-hw, 0.0, 0.0)])
	path.append_array(_arch(0.0, hw, y0, y1, 0.0))
	path.append(Vector3(hw, 0.0, 0.0))
	sweep(path, Vector3(0, 0, 1), (T + 0.075) * 2.0, 0.17, WOOD, _vary(d.beam_color), xf)
	if kind == 1 and out:
		# камни вокруг арки
		for i in 7:
			if hood and (i == 0 or i == 6):
				continue        # там кронштейны козырька
			var q := PI * (float(i) + 0.5) / 7.0
			var c := Vector3(cos(q) * (hw + 0.17), y0 + sin(q) * (y1 - y0 + 0.17), T + 0.03)
			var tilt := atan2(sin(q) * hw, cos(q) * (y1 - y0) * 1.0)
			box(xf * Transform3D(Basis(Vector3(0, 0, 1), tilt - PI * 0.5), c), Vector3(0.33, 0.2, 0.13), STONE, _vary(d.stone_color.lightened(0.12), 0.1), 0.05, 0.012)
		if hood:
			_hood(xf)
		_wall_lamp(xf * Transform3D(Basis.IDENTITY, Vector3(-hw - 0.2, 1.98, T)))

func _brace(xf: Transform3D, a: Vector3, b: Vector3) -> void:
	var p := PackedVector3Array()
	var side := Vector3(b.y - a.y, a.x - b.x, 0.0).normalized() * 0.13 * signf(b.x - a.x)
	for i in 7:
		var k := float(i) / 6.0
		p.append(a.lerp(b, k) + side * sin(k * PI))
	sweep(p, Vector3(0, 0, 1), 0.09, 0.17, WOOD, _vary(d.beam_color), xf)

# камни по низу стены: у углов выше
func _wall_stones(xf: Transform3D, x0: float, x1: float) -> void:
	var x := x0 + 0.05
	while x < x1 - 0.12:
		var w := minf(_r.randf_range(0.22, 0.42), x1 - x)
		var side := minf(x - x0, x1 - x)
		var n := 1 + int(side < 0.5 and _r.randf() < 0.75)
		var y := 0.0
		for i in n:
			var h := _r.randf_range(0.17, 0.27)
			if _r.randf() < 0.82:
				bar(Vector3(x, y - 0.02, T - 0.04), Vector3(x + w * 0.96, y + h, T + _r.randf_range(0.07, 0.12)), STONE, _vary(d.stone_color, 0.14), 0.055, 0.02, xf, 0.1 if i == 0 else 0.0)
			y += h
		x += w

func _window(xf: Transform3D, q: Vector2, out: bool) -> void:
	var hw := q.y
	var y0: float = SKY_WIN[0]
	var y1: float = SKY_WIN[1]
	var y2: float = SKY_WIN[2]
	var path := PackedVector3Array([Vector3(q.x - hw, y0, 0.0)])
	path.append_array(_arch(q.x, hw, y1, y2, 0.0))
	path.append(Vector3(q.x + hw, y0, 0.0))
	sweep(path, Vector3(0, 0, 1), (T + 0.06) * 2.0, 0.12, WOOD, _vary(d.beam_color), xf)
	bar(Vector3(q.x - hw - 0.12, y0 - 0.09, -T - 0.08), Vector3(q.x + hw + 0.12, y0 + 0.02, T + 0.1), WOOD, _vary(d.beam_color.lightened(0.08)), 0.03, 0.0, xf)
	bar(Vector3(q.x - 0.025, y0, -0.03), Vector3(q.x + 0.025, y2, 0.03), WOOD, d.beam_color, 0.012, 0.0, xf)
	# стекло
	var a := _arch(q.x, hw, y1, y2, 0.0)
	var c := Vector3(q.x, y1, 0.0)
	var g: Array = [[Vector3(q.x - hw, y0, 0), Vector3(q.x + hw, y0, 0), Vector3(q.x + hw, y1, 0)], [Vector3(q.x - hw, y0, 0), Vector3(q.x + hw, y1, 0), Vector3(q.x - hw, y1, 0)]]
	for i in a.size() - 1:
		g.append([c, a[i], a[i + 1]])
	for t: Array in g:
		for p: Vector3 in t:
			_gv.append(xf * p)
			_gn.append(xf.basis.z)
			_gu.append(Vector2(p.x - q.x, p.y - y0))
	if not out:
		return
	# ставни: доски с закруглённым внешним верхом и поперечинами
	var w := hw * 0.78
	for f: float in [-1.0, 1.0]:
		var hinge := xf * Transform3D(Basis(Vector3.UP, -0.16 * f), Vector3(q.x + f * (hw + 0.09), 0.0, T + 0.05))
		for i in 3:
			var u0 := w * float(i) / 3.0
			var u1 := w * float(i + 1) / 3.0 - 0.008
			var t0 := y1 + (y2 - y1) * sqrt(maxf(0.0, 1.0 - pow(u0 / w * 0.98, 2.0)))
			var t1 := y1 + (y2 - y1) * sqrt(maxf(0.0, 1.0 - pow(u1 / w * 0.98, 2.0)))
			plate(hinge, PackedVector2Array([Vector2(u0 * f, y0 + 0.01), Vector2(u1 * f, y0 + 0.01), Vector2(u1 * f, t1), Vector2(u0 * f, t0)]), 0.0, 0.045, WOOD, _vary(d.shutter_color, 0.1), 0.012)
		for y: float in [y0 + 0.16, y1 - 0.08]:
			bar(Vector3(0.01 * f, y, 0.03), Vector3((w - 0.02) * f, y + 0.085, 0.075), WOOD, _vary(d.shutter_color.darkened(0.22)), 0.015, 0.0, hinge)
	if d.flowers:
		_flower_box(xf, q.x, hw, y0 - 0.3)

func _flower_box(xf: Transform3D, m: float, hw: float, y: float) -> void:
	var z := T + 0.21
	var c := d.beam_color.lightened(0.16)
	bar(Vector3(m - hw - 0.04, y, z - 0.13), Vector3(m + hw + 0.04, y + 0.2, z + 0.13), WOOD, _vary(c), 0.03, 0.0, xf)
	bar(Vector3(m - hw - 0.07, y + 0.15, z - 0.16), Vector3(m + hw + 0.07, y + 0.21, z + 0.16), WOOD, _vary(c.lightened(0.08)), 0.02, 0.0, xf)
	for f: float in [-1.0, 1.0]:
		bar(Vector3(m + f * hw * 0.7 - 0.04, y - 0.12, T - 0.02), Vector3(m + f * hw * 0.7 + 0.04, y + 0.02, z + 0.02), WOOD, d.beam_color, 0.02, 0.0, xf)
	var n := roundi(hw * 2.0 / 0.035)
	for i in n:
		var at := Vector3(m + _r.randf_range(-hw, hw), y + 0.2 + _r.randf_range(0.0, 0.14), z + _r.randf_range(-0.1, 0.16))
		_leaf(xf, at, Vector3(_r.randf_range(-0.6, 0.6), _r.randf_range(0.1, 0.9), _r.randf_range(-0.1, 1.0)), _r.randf_range(0.11, 0.17))
	var cols := [Color(0.98, 0.5, 0.6), Color(1.0, 0.84, 0.4), Color(1.0, 0.97, 0.94), Color(0.74, 0.6, 0.98)]
	var k := _r.randi() % 4
	for i in roundi(hw * 2.0 / 0.085):
		var at := Vector3(m - hw + (float(i) + 0.5) * 0.085 + _r.randf_range(-0.03, 0.03), y + _r.randf_range(0.27, 0.42), z + _r.randf_range(-0.05, 0.15))
		_flower(xf, at, Vector3(_r.randf_range(-0.5, 0.5), _r.randf_range(0.2, 0.9), 0.9), _r.randf_range(0.055, 0.08), cols[(k + int(_r.randf() < 0.35) + int(i > hw * 11.0)) % 4])

func _face(n: Vector3) -> Basis:           # Z местных осей — вдоль n
	n = n.normalized()
	var x := (Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT).cross(n).normalized()
	return Basis(x, n.cross(x), n)

func _leaf(xf: Transform3D, at: Vector3, n: Vector3, size: float, c := Color(0.36, 0.6, 0.26)) -> void:
	var s := _stamp("leaf", func(k: HomeLook) -> void:
		var p := [Vector3(0, -0.5, 0), Vector3(-0.36, -0.12, -0.1), Vector3(-0.24, 0.26, -0.08), Vector3(0, 0.55, -0.12), Vector3(0.24, 0.26, -0.08), Vector3(0.36, -0.12, -0.1)]
		for i in range(1, 5):
			if i == 3:
				continue
			k._tri(p[0], p[i], p[i + 1], Vector3(0, 0, 1), Vector3(p[i].x, 0, 0.8).normalized(), Vector3(p[i + 1].x, 0, 0.8).normalized(), Vector2.ZERO, Vector2(p[i].x, p[i].y) * 0.2, Vector2(p[i + 1].x, p[i + 1].y) * 0.2, Color.WHITE)
		k._tri(p[0], p[3], p[4], Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(p[4].x, 0, 0.8).normalized(), Vector2.ZERO, Vector2(0, 0.1), Vector2(0.1, 0), Color.WHITE))
	var b := _face(n) * Basis(Vector3(0, 0, 1), _r.randf_range(-1.2, 1.2) + PI)
	_put(s, xf * Transform3D(b.scaled_local(Vector3.ONE * size), at), LEAF, _vary(c, 0.22))

func _flower(xf: Transform3D, at: Vector3, n: Vector3, size: float, c: Color) -> void:
	var s := _stamp("flower", func(k: HomeLook) -> void:
		for i in 5:
			var a := TAU * float(i) / 5.0
			var u := Vector3(cos(a), sin(a), 0.0)
			var w := Vector3(-sin(a), cos(a), 0.0)
			var q := [Vector3.ZERO, u * 0.62 + w * 0.46 + Vector3(0, 0, 0.22), u * 1.05 + Vector3(0, 0, 0.16), u * 0.62 - w * 0.46 + Vector3(0, 0, 0.22)]
			var nn := (Vector3(0, 0, 1) - u * 0.25).normalized()
			k._quad(q, nn, [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.1), Vector2(0, 0.1)], Color.WHITE))
	var e := _stamp("eye", func(k: HomeLook) -> void:
		for i in 5:
			var a := TAU * float(i) / 5.0
			var b := TAU * float(i + 1) / 5.0
			k._tri(Vector3(0, 0, 0.3), Vector3(cos(a), sin(a), 0.0) * 0.26 + Vector3(0, 0, 0.1), Vector3(cos(b), sin(b), 0.0) * 0.26 + Vector3(0, 0, 0.1), Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Color.WHITE))
	var t := xf * Transform3D((_face(n) * Basis(Vector3(0, 0, 1), _r.randf() * TAU)).scaled_local(Vector3.ONE * size), at)
	_put(s, t, LEAF, _vary(c, 0.06))
	_put(e, t, LEAF, Color(1.0, 0.8, 0.3) if c.b > 0.5 else Color(0.85, 0.5, 0.2))

# козырёк над дверью: черепица на двух кронштейнах
func _hood(xf: Transform3D) -> void:
	var y := 2.5
	for f: float in [-1.0, 1.0]:
		var p := PackedVector3Array()
		for i in 6:
			var k := float(i) / 5.0
			p.append(Vector3(f * 0.86, y - 0.42 + 0.42 * k * k, T + 0.02 + 0.55 * sin(k * PI * 0.5)))
		sweep(p, Vector3(1, 0, 0), 0.1, 0.1, WOOD, _vary(d.beam_color), xf)
	bar(Vector3(-0.98, y, T), Vector3(0.98, y + 0.07, T + 0.72), WOOD, _vary(d.beam_color), 0.02, 0.0, xf)
	var tile := _tile()
	for row in 3:
		var x := -0.98 + (0.16 if row % 2 == 1 else 0.0)
		while x < 0.99:
			var b := Basis(Vector3(1, 0, 0), 0.42)
			_put(tile, xf * Transform3D(b.scaled_local(Vector3(0.8, 1.0, 0.8)), Vector3(x, y + 0.14 + 0.115 * float(row), T + 0.40 - 0.24 * float(row))), TILE, _vary(d.roof_color, 0.16))
			x += 0.32

func _wall_lamp(xf: Transform3D) -> void:
	var iron := Color(0.2, 0.19, 0.24)
	var p := PackedVector3Array()
	for i in 8:
		var k := float(i) / 7.0
		p.append(Vector3(0.0, 0.05 + 0.24 * sin(k * PI * 0.62), 0.30 * k))
	sweep(p, Vector3(1, 0, 0), 0.035, 0.035, STONE, iron, xf)
	lantern(xf * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.62), Vector3(0, 0.02, 0.29)))

## фонарь: начало — середина стекла
func lantern(xf: Transform3D) -> void:
	var iron := Color(0.2, 0.19, 0.24)
	box(xf, Vector3(0.17, 0.24, 0.17), GLOW, d.lamp_color, 0.05)
	for x: float in [-0.105, 0.105]:
		for z: float in [-0.105, 0.105]:
			box(xf * Transform3D(Basis.IDENTITY, Vector3(x, 0, z)), Vector3(0.028, 0.3, 0.028), STONE, iron, 0.008)
	box(xf * Transform3D(Basis.IDENTITY, Vector3(0, -0.165, 0)), Vector3(0.27, 0.045, 0.27), STONE, iron, 0.015)
	for i in 3:
		box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.165 + 0.05 * float(i), 0)), Vector3(0.32 - 0.09 * float(i), 0.05, 0.32 - 0.09 * float(i)), STONE, iron.lightened(0.06 * float(i)), 0.018)
	box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.36, 0)), Vector3(0.03, 0.14, 0.03), STONE, iron, 0.01)

## створка двери в осях петли: X — от петли (sx — куда), Z — наружу
func door_leaf(sx: float, w: float) -> void:
	_r.seed = 5
	var n := 5
	for i in n:
		var u0 := w * float(i) / float(n) + 0.012
		var u1 := w * float(i + 1) / float(n) - 0.004
		var ys := [u0, u1].map(func(u: float) -> float: return DOOR[0] + (DOOR[1] - DOOR[0]) * sqrt(maxf(0.0, 1.0 - pow((u - w * 0.5) / (w * 0.5), 2.0))) - 0.03)
		plate(Transform3D.IDENTITY, PackedVector2Array([Vector2(u0 * sx, 0.02), Vector2(u1 * sx, 0.02), Vector2(u1 * sx, ys[1]), Vector2(u0 * sx, ys[0])]), -0.045, 0.045, WOOD, _vary(d.shutter_color, 0.12), 0.016)
	var iron := Color(0.2, 0.19, 0.24)
	for f: float in [1.0, -1.0]:
		for y: float in [0.42, 1.72]:       # кованые петли с завитком
			var p := PackedVector3Array()
			for i in 6:
				var k := float(i) / 5.0
				p.append(Vector3(sx * (0.02 + w * 0.66 * k), y + 0.03 * sin(k * PI), 0.055 * f))
			sweep(p, Vector3(0, 1, 0), 0.1, 0.025, STONE, iron, Transform3D.IDENTITY, 0.35)
		var ring := PackedVector3Array()
		for i in 9:
			var a := TAU * float(i) / 8.0
			ring.append(Vector3(sx * (w - 0.19) + cos(a) * 0.065, 1.03 + sin(a) * 0.065, 0.075 * f))
		sweep(ring, Vector3(0, 0, f), 0.022, 0.022, STONE, Color(0.93, 0.72, 0.34))
		box(Transform3D(Basis.IDENTITY, Vector3(sx * (w - 0.19), 1.1, 0.055 * f)), Vector3(0.07, 0.09, 0.04), STONE, Color(0.93, 0.72, 0.34), 0.015)
		var eye := PackedVector3Array()    # круглое окошко
		for i in 13:
			var a := TAU * float(i) / 12.0
			eye.append(Vector3(sx * w * 0.5 + cos(a) * 0.16, 1.62 + sin(a) * 0.16, 0.05 * f))
		sweep(eye, Vector3(0, 0, f), 0.03, 0.05, WOOD, d.beam_color)
		for i in 12:
			var c := Vector3(sx * w * 0.5, 1.62, 0.052 * f)
			for q: Vector3 in [c, eye[i] + Vector3(0, 0, 0.002 * f), eye[i + 1] + Vector3(0, 0, 0.002 * f)]:
				_gv.append(q)
				_gn.append(Vector3(0, 0, f))
				_gu.append(Vector2(q.x - c.x, q.y - c.y))

## плющ на стене у угла
func ivy(r: Vector2i, s: int, R: float, end: float) -> void:
	_seed(r, s, 9)
	var xf := wall_xf(r, s, R)
	var hi := d.wall_height - 0.35
	for v in 3:
		var p := PackedVector3Array()
		var x := end * (R * 0.5 - 0.12 - 0.2 * float(v))
		var y := -0.05
		while y < hi * (1.0 - 0.22 * float(v)):
			p.append(Vector3(x, y, T + 0.07))
			y += 0.17
			x += _r.randf_range(-0.12, 0.09) * end
			var k := y / hi
			for i in roundi(7.0 - 2.5 * k):
				var at := Vector3(x + _r.randfn(0.0, 0.13 + 0.05 * (1.0 - k)), y + _r.randf_range(-0.12, 0.12), T + _r.randf_range(0.07, 0.17))
				at.x = clampf(at.x, -R * 0.5 - 0.1, R * 0.5 + 0.1)
				_leaf(xf, at, Vector3(_r.randf_range(-0.5, 0.5), _r.randf_range(-0.1, 0.8), 1.0), _r.randf_range(0.2, 0.3), Color(0.30, 0.52, 0.25) if _r.randf() < 0.7 else Color(0.46, 0.66, 0.3))
		if p.size() > 1:
			sweep(p, Vector3(1, 0, 0), 0.035, 0.03, WOOD, Color(0.38, 0.29, 0.2), xf, 0.4)

# ───── ПОЛ И КРЫЛЬЦО ─────

func floor_(rooms: Array[Vector2i], R: float, deep: float) -> void:
	for r: Vector2i in rooms:
		_seed(r, 0, 20)
		var o := Vector3(float(r.x) * R, 0.0, float(r.y) * R)
		var z := 0.0
		while z < R - 0.01:           # доски разной ширины, стыки вразбежку
			var w := minf(_r.randf_range(0.2, 0.3), R - z)
			if R - z - w < 0.14:
				w = R - z
			var x := 0.0
			while x < R - 0.01:
				var l := _r.randf_range(1.0, 2.4)
				if R - x - l < 0.7:
					l = R - x
				bar(o + Vector3(x, -0.08, z), o + Vector3(x + l - 0.006, 0.0, z + w - 0.006), WOOD, _vary(d.floor_color, 0.13), 0.012)
				x += l
			z += w
		bar(o + Vector3(-0.02, -deep, -0.02), o + Vector3(R + 0.02, -0.03, R + 0.02), STONE, d.stone_color.darkened(0.45), 0.0)
		for s in 4:
			if rooms.has(r + Vector2i(roundi(DIRS[s].x), roundi(DIRS[s].z))):
				continue
			_seed(r, s, 21)
			var xf := wall_xf(r, s, R)
			var y := -0.05
			var row := 0
			while y > -deep and row < 9:
				var h := _r.randf_range(0.2, 0.3)
				var x := -R * 0.5 - 0.14
				while x < R * 0.5 + 0.12:
					var w := _r.randf_range(0.3, 0.62)
					if R * 0.5 + 0.14 - x - w < 0.2:
						w = R * 0.5 + 0.14 - x
					bar(Vector3(x, y - h, -0.2), Vector3(x + w - 0.015, y - 0.01, 0.2 + _r.randf_range(0.0, 0.05)), STONE, _vary(d.stone_color, 0.15), 0.06, 0.018, xf, 0.08 * float(mini(row, 3)))
					x += w
				y -= h
				row += 1

## ступеньки: n штук, st — верх у стены, dv — от дома, sd — вбок
func steps(st: Vector3, dv: Vector3, sd: Vector3, n: int, deep: float) -> void:
	_r.seed = hash([st, n])
	var b := Basis(sd, Vector3.UP, sd.cross(Vector3.UP))
	for i in n:
		var y := -0.18 * float(i + 1)
		var x := -1.1
		while x < 1.09:
			var w := _r.randf_range(0.55, 0.95)
			if 1.1 - x - w < 0.4:
				w = 1.1 - x
			var c := st + dv * (0.36 * float(i) + 0.18) + sd * (x + w * 0.5)
			c.y = (y - deep) * 0.5
			if y + deep > 0.05:
				box(Transform3D(b, c), Vector3(w - 0.015, y + deep, 0.42), STONE, _vary(d.stone_color.lightened(0.1), 0.12), 0.05, 0.012)
			x += w

# ───── КРЫША ─────

func _tile() -> Array:
	# черепица: X — вдоль конька, Z — вниз по скату, верх у z = −0.24, низ закруглён
	return _stamp("tile", func(k: HomeLook) -> void:
		var top := PackedVector3Array()
		for q: Vector2 in [Vector2(-0.195, -0.24), Vector2(-0.195, 0.09), Vector2(-0.15, 0.19), Vector2(-0.06, 0.24), Vector2(0.06, 0.24), Vector2(0.15, 0.19), Vector2(0.195, 0.09), Vector2(0.195, -0.24)]:
			top.append(Vector3(q.x, 0.02 - 0.45 * q.x * q.x, q.y))
		var mid := Vector3(0, 0.032, 0.0)
		for i in 8:
			var a := top[i]
			var b := top[(i + 1) % 8]
			var na := Vector3(a.x * 1.1, 1.0, 0.0).normalized()
			var nb := Vector3(b.x * 1.1, 1.0, 0.0).normalized()
			k._tri(mid, a, b, Vector3.UP, na, nb, Vector2(0, 0), Vector2(a.x, a.z), Vector2(b.x, b.z), Color.WHITE)
			if i == 7:
				continue
			var n := Vector3(b.z - a.z, 0.0, a.x - b.x).normalized()
			if n.dot((a + b) * 0.5) < 0.0:
				n = -n
			var dn := Vector3(0, -0.055, 0)
			k._tri(a, b, b + dn, (n + Vector3.UP).normalized(), (n + Vector3.UP).normalized(), n, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(b.x, b.z + 0.05), Color.WHITE, Vector2(1, 0))
			k._tri(a, b + dn, a + dn, (n + Vector3.UP).normalized(), n, n, Vector2(a.x, a.z), Vector2(b.x, b.z + 0.05), Vector2(a.x, a.z + 0.05), Color.WHITE, Vector2(1, 0.35)))

## на какие прямоугольники делится крыша: сначала самые большие. Прямоугольник — своя двускатная крыша, меньшие врезаются в большие.
## face — сторона, куда смотрит щипец квадратного дома (0 — по z, 1 — по x)
static func split(cells: Array[Vector2i], face: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var left := {}
	var all := {}
	for c in cells:
		left[c] = true
		all[c] = true
	while not left.is_empty():
		var best := Rect2i()
		var got := -1.0
		for c in cells:                 # самый большой прямоугольник с углом в c
			var w := 0
			var most := 99
			var h := 0
			while all.has(c + Vector2i(0, h)):
				w = 0
				while w < most and all.has(c + Vector2i(w, h)):
					w += 1
				most = mini(most, w)
				h += 1
				var fresh := 0
				for y in h:
					for x in most:
						fresh += int(left.has(c + Vector2i(x, y)))
				var score := float(fresh) + 0.01 * float(most * h)
				if score > got and fresh > 0:
					got = score
					best = Rect2i(c, Vector2i(most, h))
		for y in best.size.y:
			for x in best.size.x:
				left.erase(best.position + Vector2i(x, y))
		var along := 0 if best.size.x > best.size.y else (1 if best.size.y > best.size.x else 1 - face)       # 0 — конёк по x
		var q := {"r": Rect2(best), "ax": along, "cut0": false, "cut1": false}
		for p: Dictionary in out:       # конец внутри большей крыши не нужен: довести до её конька
			var pr: Rect2 = p["r"]
			var qr: Rect2 = q["r"]
			var i := along
			var j := 1 - along
			if int(p["ax"]) == along or pr.position[j] > qr.position[j] or pr.end[j] < qr.end[j] or pr.size[i] < qr.size[j]:
				continue
			var ridge := pr.get_center()[i]
			if qr.position[i] >= pr.position[i] and qr.position[i] < pr.end[i] and qr.end[i] > pr.end[i]:
				var far := qr.end[i]
				qr.position[i] = ridge
				qr.size[i] = far - ridge
				q["cut0"] = true
			elif qr.end[i] <= pr.end[i] and qr.end[i] > pr.position[i] and qr.position[i] < pr.position[i]:
				qr.size[i] = ridge - qr.position[i]
				q["cut1"] = true
			q["r"] = qr
		out.append(q)
	return out

# высота ската: w — поперёк от конька, s — вдоль от середины
func _ry(q: Dictionary, w: float, s: float) -> float:
	var t: float = float(q["hw"]) + EAVE - absf(w)
	var y := d.wall_height + 0.03 + float(q["sl"]) * (t - EAVE)
	if t < 0.95:
		y += 0.17 * pow(1.0 - t / 0.95, 2.0)
	return y + 0.13 * pow(s / float(q["hl"]), 2.0) * t / (float(q["hw"]) + EAVE)

func _hidden(k: int, qs: Array[Dictionary], p: Vector3) -> bool:
	for j in qs.size():
		if j == k:
			continue
		var l: Vector3 = (qs[j]["inv"] as Transform3D) * p
		if absf(l.z) < float(qs[j]["hw"]) + EAVE - 0.05 and l.x > -float(qs[j]["l0"]) + 0.05 and l.x < float(qs[j]["l1"]) - 0.05:
			var y := _ry(qs[j], l.z, l.x)
			if y > p.y + 0.10 or (j < k and absf(y - p.y) < 0.02):
				return true
	return false

func roof(cells: Array[Vector2i], R: float, face: int) -> void:
	hulls = []
	gables = []
	var wh := d.wall_height
	var qs := split(cells, face)
	for q: Dictionary in qs:
		var r: Rect2 = q["r"]
		var c := r.get_center() * R
		var ax: int = q["ax"]
		q["hl"] = r.size[ax] * R * 0.5
		q["hw"] = r.size[1 - ax] * R * 0.5
		q["sl"] = minf(d.roof_step * 3.0, 5.2 / float(q["hw"]))
		q["l0"] = float(q["hl"]) + (0.0 if q["cut0"] else GABLE)
		q["l1"] = float(q["hl"]) + (0.0 if q["cut1"] else GABLE)
		var L := Vector3(1, 0, 0) if ax == 0 else Vector3(0, 0, 1)
		q["xf"] = Transform3D(Basis(L, Vector3.UP, L.cross(Vector3.UP)), Vector3(c.x, 0.0, c.y))
		q["inv"] = (q["xf"] as Transform3D).affine_inverse()
	var many := float(cells.size()) * R * R * 1.5 / 0.105
	var big := clampf(sqrt(many / 1000.0), 1.0, 1.7)         # у большой крыши черепица крупнее: иначе её тысячи
	for k in qs.size():
		_roof_one(k, qs, big)
	if d.chimney and float(cells.size()) * R * R >= 16.0:
		var best := qs[0]
		for q: Dictionary in qs:        # на самой высокой крыше: в низкой её накрыл бы чужой скат
			if float(q["hw"]) > float(best["hw"]):
				best = q
		_chimney(best)

func _roof_one(k: int, qs: Array[Dictionary], big: float) -> void:
	var q := qs[k]
	var xf: Transform3D = q["xf"]
	var hw: float = q["hw"]
	var hl: float = q["hl"]
	var l0: float = q["l0"]
	var l1: float = q["l1"]
	var full := hw + EAVE
	_r.seed = hash([roundi(xf.origin.x * 10.0), roundi(xf.origin.z * 10.0), k])
	var tile := _tile()
	var wd := 0.37 * big
	var wood := d.beam_color
	for f: float in [1.0, -1.0]:
		# черепица рядами от свеса к коньку
		var t := 0.10
		var row := 0
		while t < full - 0.02:
			var w := (full - t) * f
			var y := _ry(q, w, 0.0)
			var dy := _ry(q, (full - t - 0.05) * f, 0.0) - _ry(q, (full - t + 0.05) * f, 0.0)
			var down := Vector3(0.0, -dy, 0.1 * f).normalized()
			var x := -l0 + (wd * 0.5 if row % 2 == 0 else 0.0) + 0.05
			while x < l1 + wd * 0.2:
				var p := Vector3(minf(x, l1 - 0.02), y + 0.13 * pow(x / hl, 2.0) * t / full + 0.05, w)
				if not _hidden(k, qs, xf * p):
					var z := (down + Vector3(0, 0.12, 0)).rotated(Vector3(1, 0, 0), _r.randf_range(-0.03, 0.03)).normalized()
					var bx := Vector3(f, 0, _r.randf_range(-0.02, 0.02))
					var by := z.cross(bx).normalized()
					var c := _vary(d.roof_color, 0.17)
					if _r.randf() < 0.07:
						c = c.lerp(Color(0.9, 0.6, 0.42), 0.35)
					_put(tile, xf * Transform3D(Basis(bx, by, z).orthonormalized().scaled_local(Vector3.ONE * big), p), TILE, c)
				x += wd
			t += 0.275 * big * absf(down.z)
			row += 1
		# подшивка снизу и доска по свесу
		var ns := maxi(2, ceili((l0 + l1) / 1.0))
		for i in ns:
			var s0 := lerpf(-l0, l1, float(i) / float(ns))
			var s1 := lerpf(-l0, l1, float(i + 1) / float(ns))
			for j in 5:
				var w0 := full * float(j) / 5.0
				var w1 := full * float(j + 1) / 5.0
				if _hidden(k, qs, xf * Vector3((s0 + s1) * 0.5, _ry(q, (w0 + w1) * 0.5, (s0 + s1) * 0.5), (w0 + w1) * 0.5 * f)):
					continue
				var p := [Vector3(s0, _ry(q, w0, s0) - 0.03, w0 * f), Vector3(s1, _ry(q, w0, s1) - 0.03, w0 * f), Vector3(s1, _ry(q, w1, s1) - 0.03, w1 * f), Vector3(s0, _ry(q, w1, s0) - 0.03, w1 * f)]
				_quad(p.map(func(v: Vector3) -> Vector3: return xf * v), xf.basis * Vector3(0, -1, -0.8 * f).normalized(), p.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.z)), _col(wood.lightened(0.1), WOOD), Vector2(0, 0.35))
			var e := Vector3((s0 + s1) * 0.5, _ry(q, full - 0.06, (s0 + s1) * 0.5) - 0.05, (full - 0.06) * f)
			if not _hidden(k, qs, xf * e):
				bar(Vector3(s0, e.y - 0.05, e.z - 0.03), Vector3(s1, e.y + 0.05, e.z + 0.03), WOOD, _vary(wood), 0.02, 0.0, xf)
	# конёк
	var x := -l0 - 0.02
	while x < l1 - 0.05:
		var l := minf(0.42 * big, l1 + 0.02 - x)
		var p := Vector3(x + l * 0.5, _ry(q, 0.0, x + l * 0.5) + 0.06, 0.0)
		if not _hidden(k, qs, xf * p):
			var path := PackedVector3Array([p + Vector3(-l * 0.5, -0.02, 0), p + Vector3(l * 0.5, 0.025, 0)])
			sweep(path, Vector3(0, 0, 1), 0.30, 0.17, TILE, _vary(d.roof_color.darkened(0.12), 0.12), xf)
		x += l
	# щипцы: доски по краю, стена с балками и круглым окном
	for g: Array in [[-1.0, q["cut0"], l0], [1.0, q["cut1"], l1]]:
		if g[1]:
			continue
		var f: float = g[0]
		var end := Vector3(f * hl, 0.0, 0.0)
		if _hidden(k, qs, xf * Vector3(f * hl, d.wall_height + float(q["sl"]) * hw * 0.5, 0.0)):
			continue
		gables.append({"at": xf * end, "dir": xf.basis * Vector3(f, 0, 0), "hw": hw})
		for sd: float in [1.0, -1.0]:
			var path := PackedVector3Array()
			for i in 11:
				var w := full * (1.0 - float(i) / 10.0)
				path.append(Vector3(f * (float(g[2]) - 0.02), _ry(q, w, f * float(g[2])) - 0.05, w * sd))
			path[0].y += 0.03
			sweep(path, Vector3(1, 0, 0), 0.09, 0.2, WOOD, _vary(wood.lightened(0.05)), xf)
		# навершие
		var tip := Vector3(f * (float(g[2]) - 0.02), _ry(q, 0.0, f * float(g[2])), 0.0)
		bar(tip + Vector3(-0.06, -0.42, -0.06), tip + Vector3(0.06, 0.34, 0.06), WOOD, _vary(wood), 0.025, 0.0, xf)
		box(xf * Transform3D(Basis(Vector3.UP, PI * 0.25), tip + Vector3(0, 0.40, 0)), Vector3(0.17, 0.17, 0.17), WOOD, _vary(d.roof_color.lerp(Color(1.0, 0.8, 0.4), 0.5)), 0.05)
		_gable(q, xf, f, hw, hl)
	# столкновения: призма
	var pts := PackedVector3Array()
	for s: float in [-l0, l1]:
		pts.append(xf * Vector3(s, _ry(q, 0.0, 0.0) + 0.05, 0.0))
		for f: float in [1.0, -1.0]:
			pts.append(xf * Vector3(s, _ry(q, full, 0.0) + 0.06, full * f))
			pts.append(xf * Vector3(s, d.wall_height, hw * f))
	hulls.append(pts)

func _gable(q: Dictionary, xf: Transform3D, f: float, hw: float, hl: float) -> void:
	var wh := d.wall_height
	var wood := d.beam_color
	var x := f * (hl + T)
	var top := func(w: float) -> float: return _ry(q, w, f * hl) - 0.04
	var peak: float = top.call(0.0)
	var n := 8
	for i in n:
		var w0 := lerpf(-hw - T, hw + T, float(i) / float(n))
		var w1 := lerpf(-hw - T, hw + T, float(i + 1) / float(n))
		var p := [Vector3(x, wh - 0.05, w0), Vector3(x, wh - 0.05, w1), Vector3(x, top.call(w1), w1), Vector3(x, top.call(w0), w0)]
		_quad(p.map(func(v: Vector3) -> Vector3: return xf * v), xf.basis * Vector3(f, 0, 0), p.map(func(v: Vector3) -> Vector2: return Vector2(v.z, v.y)), _col(d.wall_color, PLASTER), Vector2(0, 0.12))
	# оси щипца: X вдоль стены, Z наружу
	var g := xf * Transform3D(Basis(Vector3(0, 0, -f), Vector3.UP, Vector3(f, 0, 0)), Vector3(f * hl, 0, 0))
	bar(Vector3(-hw - 0.2, wh - 0.06, T - 0.04), Vector3(hw + 0.2, wh + 0.16, T + 0.09), WOOD, _vary(wood), 0.035, 0.0, g)
	var rise := peak - wh
	if rise < 1.5:
		bar(Vector3(-0.08, wh + 0.1, T - 0.04), Vector3(0.08, peak - 0.05, T + 0.05), WOOD, _vary(wood), 0.025, 0.0, g)
		return
	var cy := wh + rise * 0.42
	var ra := clampf(rise * 0.15, 0.2, 0.42)
	bar(Vector3(-0.09, cy + ra, T - 0.04), Vector3(0.09, peak - 0.05, T + 0.05), WOOD, _vary(wood), 0.025, 0.0, g)
	bar(Vector3(-0.09, wh + 0.1, T - 0.04), Vector3(0.09, cy - ra, T + 0.05), WOOD, _vary(wood), 0.025, 0.0, g)
	for sd: float in [-1.0, 1.0]:
		_brace(g, Vector3(sd * hw * 0.72, wh + 0.14, T + 0.01), Vector3(sd * (ra + 0.02), cy + ra * 0.2, T + 0.01))
	var ring := PackedVector3Array()
	for i in 17:
		var a := TAU * float(i) / 16.0
		ring.append(Vector3(cos(a) * ra, cy + sin(a) * ra, T + 0.02))
	for i in 16:
		for p: Vector3 in [Vector3(0, cy, T + 0.012), ring[i] - Vector3(0, 0, 0.008), ring[i + 1] - Vector3(0, 0, 0.008)]:
			_gv.append(g * p)
			_gn.append(g.basis.z)
			_gu.append(Vector2(p.x, p.y - cy))
	sweep(ring, Vector3(0, 0, 1), 0.13, 0.1, WOOD, _vary(wood.lightened(0.05)), g)

func _chimney(q: Dictionary) -> void:
	var xf: Transform3D = q["xf"]
	_r.seed = 77
	var at := Vector3(float(q["hl"]) * -0.42, 0.0, -minf(float(q["hw"]) * 0.42, 1.3))
	var y := _ry(q, at.z, at.x) - 0.5
	var top := _ry(q, 0.0, 0.0) + 0.12
	var row := 0
	while y < top:
		var h := _r.randf_range(0.2, 0.26)
		var k := maxf(0.82 - 0.035 * float(row), 0.62)
		for i in 4:                # кладка: по два камня на сторону, углы через ряд
			var a := PI * 0.5 * float(i) + (0.0 if row % 2 == 0 else PI * 0.5)
			var b := Basis(Vector3.UP, a)
			box(xf * Transform3D(b, at + Vector3(0, y + h * 0.5, 0) + b * Vector3(k * 0.24, 0, k * 0.24)), Vector3(k * 0.56, h - 0.012, k * 0.5), STONE, _vary(d.stone_color.lerp(d.roof_color, 0.18), 0.15), 0.045, 0.014)
		y += h
		row += 1
	box(xf * Transform3D(Basis.IDENTITY, at + Vector3(0, y + 0.05, 0)), Vector3(0.9, 0.13, 0.9), STONE, _vary(d.stone_color.lightened(0.1)), 0.04, 0.01)
	for i in 6:                    # глиняный горшок сверху
		var a := TAU * float(i) / 6.0
		box(xf * Transform3D(Basis(Vector3.UP, -a), at + Vector3(cos(a) * 0.18, y + 0.24, sin(a) * 0.18)), Vector3(0.08, 0.3, 0.22), TILE, _vary(d.roof_color.lightened(0.1)), 0.025)

## потолок: доски и балки
func ceiling(cells: Array[Vector2i], R: float) -> void:
	var wh := d.wall_height
	for r: Vector2i in cells:
		_seed(r, 0, 40)
		var o := Vector3(float(r.x) * R, 0.0, float(r.y) * R)
		var p := [o + Vector3(0, wh, 0), o + Vector3(R, wh, 0), o + Vector3(R, wh, R), o + Vector3(0, wh, R)]
		_quad(p, Vector3.DOWN, p.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.z)), _col(d.floor_color.lightened(0.12), WOOD))
		var x := 1.5 if R > 3.0 else 1.0
		while x < R:
			bar(o + Vector3(x - 0.1, wh - 0.19, 0), o + Vector3(x + 0.1, wh, R), WOOD, _vary(d.beam_color), 0.03)
			x += 1.5

# ───── МЕБЕЛЬ ─────
# Размеры и места прежние: столкновения и трофеи на подставке не сдвигаются.

func furn(kind: int) -> void:
	_r.seed = 100 + kind
	var wood := d.floor_color.darkened(0.05)
	var dark := d.beam_color
	var gold := Color(0.95, 0.74, 0.35)
	var I := Transform3D.IDENTITY
	match kind:
		2:
			for x: float in [-0.52, 0.52]:       # стойки с шарами
				for z: Array in [[-1.0, 0.98], [1.0, 0.56]]:
					bar(Vector3(x - 0.05, 0.0, float(z[0]) - 0.05), Vector3(x + 0.05, z[1], float(z[0]) + 0.05), WOOD, _vary(dark), 0.02)
					box(Transform3D(Basis(Vector3.UP, 0.78), Vector3(x, float(z[1]) + 0.05, z[0])), Vector3(0.12, 0.12, 0.12), WOOD, _vary(dark.lightened(0.12)), 0.04)
				bar(Vector3(x - 0.035, 0.14, -0.97), Vector3(x + 0.035, 0.34, 0.97), WOOD, _vary(wood), 0.025)
			for z: Array in [[-1.0, 0.2, 0.80, 1.06], [1.0, 0.16, 0.44, 0.60]]:       # спинки с арочным верхом
				var poly := PackedVector2Array([Vector2(-0.48, z[1]), Vector2(0.48, z[1])])
				for i in 9:
					var a := PI * float(i) / 8.0
					poly.append(Vector2(cos(a) * 0.48, float(z[2]) + sin(a) * (float(z[3]) - float(z[2]))))
				plate(Transform3D(Basis.IDENTITY, Vector3(0, 0, z[0])), poly, -0.03, 0.03, WOOD, _vary(wood), 0.02)
			box(Transform3D(Basis.IDENTITY, Vector3(0, 0.40, 0)), Vector3(0.96, 0.2, 1.88), CLOTH, Color(0.96, 0.92, 0.85), 0.08)
			_puff(Vector3(0, 0.58, -0.66), Vector3(0.68, 0.2, 0.42), Color(1.0, 0.98, 0.95))
			_puff(Vector3(0, 0.47, 0.28), Vector3(1.09, 0.30, 1.36), d.shutter_color.lightened(0.15))
			_puff(Vector3(0, 0.50, -0.34), Vector3(1.11, 0.31, 0.26), Color(0.98, 0.93, 0.82))
			for i in 4:                   # вышитые ромбы
				box(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(-0.33 + 0.22 * float(i), 0.612, 0.62)), Vector3(0.09, 0.02, 0.09), CLOTH, gold.lightened(0.2), 0.008)
		3:
			bar(Vector3(-0.44, 0.05, -0.27), Vector3(0.44, 0.40, 0.27), WOOD, _vary(wood), 0.03)
			for i in 3:
				bar(Vector3(-0.45, 0.07 + 0.11 * float(i), 0.25), Vector3(0.45, 0.17 + 0.11 * float(i), 0.285), WOOD, _vary(wood.lightened(0.06), 0.1), 0.015)
			var iron := Color(0.34, 0.31, 0.36)
			for x: Array in [[-0.40, 0.40, wood.lightened(0.08), 0.0], [-0.36, -0.25, iron, 0.018], [0.25, 0.36, iron, 0.018], [-0.46, -0.40, iron, 0.012], [0.40, 0.46, iron, 0.012]]:
				var poly := PackedVector2Array()       # полукруглая крышка
				var g: float = x[3]
				for i in 9:
					var a := PI * float(i) / 8.0
					poly.append(Vector2(cos(a) * (0.28 + g), 0.41 + sin(a) * (0.23 + g)))
				plate(Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3.RIGHT), Vector3.ZERO), poly, x[0], x[1], WOOD if g == 0.0 else STONE, _vary(x[2]), 0.012)
				if g > 0.0:
					bar(Vector3(x[0], 0.0, -0.29), Vector3(x[1], 0.42, 0.30), STONE, _vary(iron), 0.015)
			bar(Vector3(-0.08, 0.30, 0.27), Vector3(0.08, 0.48, 0.325), STONE, gold, 0.025)
			box(Transform3D(Basis.IDENTITY, Vector3(0, 0.37, 0.325)), Vector3(0.03, 0.06, 0.02), STONE, dark.darkened(0.4), 0.008)
		4:
			for q: Array in [[0.0, 0.09, 0.34], [0.09, 0.15, 0.28], [0.68, 0.74, 0.27], [0.74, 0.82, 0.33]]:
				_disc(q[0], q[1], q[2], _vary(dark.lightened(0.05)))
			for i in 6:                   # витая ножка
				_disc(0.15 + 0.09 * float(i), 0.245 + 0.09 * float(i), 0.15 + 0.05 * absf(sin(float(i) * 0.9 + 0.6)), _vary(wood))
			_disc(0.81, 0.86, 0.25, Color(0.72, 0.28, 0.34), CLOTH)
		5:
			for row in 3:                 # плетёная корзинка
				var ring := PackedVector3Array()
				for i in 17:
					var a := TAU * float(i) / 16.0
					ring.append(Vector3(cos(a), 0.0, sin(a)) * (0.47 + 0.035 * float(row)) + Vector3(0, 0.06 + 0.085 * float(row), 0))
				sweep(ring, Vector3.UP, 0.105, 0.09, WEAVE, _vary(wood.lightened(0.22)))
			_puff(Vector3(0, 0.10, 0), Vector3(0.74, 0.16, 0.74), Color(0.8, 0.76, 0.44))
			_puff(Vector3(0, 0.17, 0), Vector3(0.66, 0.10, 0.66), Color(0.96, 0.7, 0.64))

# мягкая подушка: ящик, раздутый посередине
func _puff(c: Vector3, s: Vector3, col: Color) -> void:
	var cc := _col(col, CLOTH)
	var pt := func(u: float, v: float, f: float) -> Vector3:
		var k := (1.0 - pow(absf(u), 3.5)) * (1.0 - pow(absf(v), 3.5))
		return c + Vector3(u * s.x * 0.5 * (1.0 - 0.04 * v * v), f * s.y * 0.5 * pow(maxf(k, 0.0), 0.32), v * s.z * 0.5 * (1.0 - 0.04 * u * u))
	var nrm := func(u: float, v: float) -> Vector3:
		return Vector3(pow(absf(u), 3.0) * signf(u) * 1.4, 1.0 - 0.8 * maxf(absf(u), absf(v)) ** 6.0, pow(absf(v), 3.0) * signf(v) * 1.4).normalized()
	var g := [-1.0, -0.93, -0.75, -0.4, 0.0, 0.4, 0.75, 0.93, 1.0]
	for i in 8:
		for j in 8:
			var q := [Vector2(g[i], g[j]), Vector2(g[i + 1], g[j]), Vector2(g[i + 1], g[j + 1]), Vector2(g[i], g[j + 1])]
			var p := q.map(func(e: Vector2) -> Vector3: return pt.call(e.x, e.y, 1.0))
			var n := q.map(func(e: Vector2) -> Vector3: return nrm.call(e.x, e.y))
			var u := q.map(func(e: Vector2) -> Vector2: return e * Vector2(s.x, s.z) * 0.5)
			_tri(p[0], p[1], p[2], n[0], n[1], n[2], u[0], u[1], u[2], cc)
			_tri(p[0], p[2], p[3], n[0], n[2], n[3], u[0], u[2], u[3], cc)

func _disc(y0: float, y1: float, r: float, c: Color, kind := WOOD) -> void:
	var poly := PackedVector2Array()
	for i in 14:
		poly.append(Vector2.from_angle(TAU * float(i) / 14.0) * r)
	plate(Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0, -1), Vector3.UP), Vector3.ZERO), poly, y0, y1, kind, c, minf(0.02, (y1 - y0) * 0.3))

## крошечная сетка с теми же данными вершин: видеокарта готовит оба шейдера на экране загрузки (ShaderWarm)
static func warm_mesh(glass: bool) -> ArrayMesh:
	var k := HomeLook.new(HomeDef.new())
	if glass:
		k._window(Transform3D.IDENTITY, Vector2(0, 0.4), false)
		k._v.clear()
	else:
		k.box(Transform3D.IDENTITY, Vector3.ONE, WOOD, Color.WHITE)
	var hub := Node3D.new()
	var mesh := k.flush(hub).mesh as ArrayMesh
	hub.free()
	return mesh
