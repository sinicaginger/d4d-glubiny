@tool
class_name VoxGrid
extends RefCounted
## Сетка кубиков для мелких вещей надмира: камни (RockGen) и растения (PlantGen).
## Клетка хранит номер цвета (0 — пусто, 1…). mesh() рисует только наружные грани.
## Координаты: x, z — от середины сетки, y — от земли (сетка начинается на below м ниже земли).

var g := PackedByteArray()
var fill := PackedInt32Array()
var w := 1          # кубиков по x и по z
var h := 1          # кубиков по y
var s := 0.25       # размер кубика, м
var below := 0.0    # сколько метров сетки под землёй

func setup(half_width: float, height: float, below_m: float, voxel: float) -> void:
	s = maxf(voxel, 0.02)
	below = below_m
	w = maxi(1, int(ceil(half_width * 2.0 / s)) + 2)
	h = maxi(1, int(ceil((height + below_m) / s)) + 2)
	g = PackedByteArray()
	g.resize(w * w * h)
	fill = PackedInt32Array()

## клетка по точке в метрах
func cell(p: Vector3) -> Vector3i:
	var half := float(w) * 0.5
	return Vector3i(int(floor(p.x / s + half)), int(floor((p.y + below) / s)), int(floor(p.z / s + half)))

## середина клетки в метрах
func pos(ix: int, iy: int, iz: int) -> Vector3:
	var half := float(w) * 0.5
	return Vector3((float(ix) + 0.5 - half) * s, (float(iy) + 0.5) * s - below, (float(iz) + 0.5 - half) * s)

func inside(ix: int, iy: int, iz: int) -> bool:
	return ix >= 0 and iz >= 0 and iy >= 0 and ix < w and iz < w and iy < h

func vget(ix: int, iy: int, iz: int) -> int:
	if not inside(ix, iy, iz):
		return 0
	return g[(iy * w + iz) * w + ix]

## поставить кубик цвета v. over — перекрасить, если уже занят
func vset(ix: int, iy: int, iz: int, v: int, over := true) -> void:
	if not inside(ix, iy, iz):
		return
	var q := (iy * w + iz) * w + ix
	if g[q] == 0:
		if v == 0:
			return
		fill.append(q)
		g[q] = v
	elif over:
		g[q] = v

func put(p: Vector3, v: int, over := true) -> void:
	var c := cell(p)
	vset(c.x, c.y, c.z, v, over)

## шар/эллипсоид с полуосями r (м)
func blob(c: Vector3, r: Vector3, v: int, over := false) -> void:
	var a := cell(c - r)
	var b := cell(c + r)
	for iy in range(a.y, b.y + 1):
		for iz in range(a.z, b.z + 1):
			for ix in range(a.x, b.x + 1):
				var p := pos(ix, iy, iz) - c
				if (p.x * p.x) / maxf(r.x * r.x, 1e-4) + (p.y * p.y) / maxf(r.y * r.y, 1e-4) + (p.z * p.z) / maxf(r.z * r.z, 1e-4) <= 1.0:
					vset(ix, iy, iz, v, over)

## отрезок толщиной от ra до rb (стебли, ножки)
func line(a: Vector3, b: Vector3, ra: float, rb: float, v: int, over := false) -> void:
	var n := maxi(1, int(ceil(a.distance_to(b) / (s * 0.5))))
	for i in n + 1:
		var t := float(i) / float(n)
		var r := maxf(lerpf(ra, rb, t), s * 0.45)
		blob(a.lerp(b, t), Vector3(r, r, r), v, over)

## верхний занятый кубик столбца (-1 — пусто)
func top(ix: int, iz: int) -> int:
	for iy in range(h - 1, -1, -1):
		if vget(ix, iy, iz) != 0:
			return iy
	return -1

## рамка занятых кубиков над землёй (для коллизии): [размер, середина]
func bounds() -> Array:
	var mn := Vector3i(w, h, w)
	var mx := Vector3i(-1, -1, -1)
	var sy := w * w
	for q in fill:
		var ix := q % w
		var iz := (q / w) % w
		var iy := q / sy
		mn = Vector3i(mini(mn.x, ix), mini(mn.y, iy), mini(mn.z, iz))
		mx = Vector3i(maxi(mx.x, ix), maxi(mx.y, iy), maxi(mx.z, iz))
	if mx.x < 0:
		return [Vector3.ZERO, Vector3.ZERO]
	var a := pos(mn.x, mn.y, mn.z) - Vector3.ONE * s * 0.5
	var b := pos(mx.x, mx.y, mx.z) + Vector3.ONE * s * 0.5
	a.y = maxf(a.y, 0.0)
	return [b - a, (a + b) * 0.5]

static func _shade(base: Color, x: int, y: int, k: int, amount: float) -> Color:
	var q := absi(hash(Vector3i(x, y, k))) % 1000
	var v := 1.0 + (float(q) / 1000.0 - 0.5) * amount
	return Color(base.r * v, base.g * v, base.b * v)

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

func _quad(a: Vector3, b: Vector3, c: Vector3, dd: Vector3, n: Vector3, ca: Color, cb: Color) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = dd
		dd = t
	var base := _v.size()
	var e := 0.004   # грани чуть шире клетки — без щелей
	var m := (a + b + c + dd) * 0.25
	for p: Vector3 in [a, b, c, dd]:
		var o := Vector3(signf(p.x - m.x), signf(p.y - m.y), signf(p.z - m.z)) * e
		_v.append(p + o - n * o.dot(n))
	_n.append_array([n, n, n, n])
	for p: Vector3 in [a, b, c, dd]:
		_c.append(cb if p.y > m.y + 0.001 else ca)   # у боковых граней верх светлее
	_i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

## грани с цветами: cols[v] — цвет кубика v (cols[0] не используется). shade — разброс яркости кубиков
## ground — сетка стоит на земле: что ниже земли (y < 0) не рисуется (камни, растения)
func mesh(cols: Array, mat: Material, shade := 0.12, ground := true) -> ArrayMesh:
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_i = PackedInt32Array()
	var half := float(w) * 0.5
	var sy := w * w
	for q in fill:
		var v := g[q]
		var ix := q % w
		var iz := (q / w) % w
		var iy := q / sy
		var up := iy + 1 >= h or g[q + sy] == 0
		var dn := iy == 0 or g[q - sy] == 0
		var fz := iz == 0 or g[q - w] == 0
		var bz := iz + 1 >= w or g[q + w] == 0
		var lx := ix == 0 or g[q - 1] == 0
		var rx := ix + 1 >= w or g[q + 1] == 0
		if not (up or dn or fz or bz or lx or rx):
			continue
		var mn := Vector3((float(ix) - half) * s, float(iy) * s - below, (float(iz) - half) * s)
		if ground and mn.y + s < -0.05 and not up:
			continue   # глубоко под землёй — не видно
		var mx := mn + Vector3(s, s, s)
		var k := _shade(cols[mini(v, cols.size() - 1)], ix * 7 + iy, iz * 5 - iy, v, shade)
		var sd := k.darkened(0.12)
		if up:
			var tp := k.lightened(0.08)
			_quad(Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3.UP, tp, tp)
		if dn and (not ground or mn.y > -0.05):
			var b := k.darkened(0.35)
			_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z), Vector3.DOWN, b, b)
		if fz:
			_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mn.x, mx.y, mn.z), Vector3.FORWARD, sd, k)
		if bz:
			_quad(Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3.BACK, sd, k)
		if lx:
			_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mn.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3(mn.x, mx.y, mn.z), Vector3.LEFT, sd, k)
		if rx:
			_quad(Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z), Vector3.RIGHT, sd, k)
	if _v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_INDEX] = _i
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if mat != null:
		am.surface_set_material(0, mat)
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_i = PackedInt32Array()
	return am
