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
var root := 0.0     # глубина корня, м (grow_root)
var lip := 0.2      # край, который висит над землёй не выше, — тоже подошва (foot), м
var plan := {}      # из чего сложен камень породы (RockGen): по нему AnimeRock лепит гладкий, грань в грань
var boxy := false   # blob и line рисуют коробки вместо шаров (простые плоские грани)

func setup(half_width: float, height: float, below_m: float, voxel: float, finest := 0.02) -> void:
	s = maxf(voxel, finest)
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
				if boxy:
					vset(ix, iy, iz, v, over)
				elif (p.x * p.x) / maxf(r.x * r.x, 1e-4) + (p.y * p.y) / maxf(r.y * r.y, 1e-4) + (p.z * p.z) / maxf(r.z * r.z, 1e-4) <= 1.0:
					vset(ix, iy, iz, v, over)

## отрезок толщиной от ra до rb (стебли, ножки)
func line(a: Vector3, b: Vector3, ra: float, rb: float, v: int, over := false) -> void:
	var n := maxi(1, int(ceil(a.distance_to(b) / (s * 0.5))))
	for i in n + 1:
		var t := float(i) / float(n)
		var r := maxf(lerpf(ra, rb, t), s * 0.45)
		blob(a.lerp(b, t), Vector3(r, r, r), v, over)

## столбцы, которыми камень стоит на земле: Vector3i(x, нижний кубик, z)
func foot() -> Array[Vector3i]:
	var low := {}
	for q in fill:
		var k := Vector2i(q % w, (q / w) % w)
		low[k] = mini(int(low.get(k, h)), q / (w * w))
	var out: Array[Vector3i] = []
	for k: Vector2i in low:
		if float(low[k]) * s - below <= maxf(lip, s * 0.6):
			out.append(Vector3i(k.x, low[k], k.y))
	return out

## продолжить подошву вниз на depth м: на склоне из земли выходит камень, а не пустота. Сетка должна быть не мельче (setup, below_m)
func grow_root(depth: float) -> void:
	root = depth
	if depth <= 0.0:
		return
	var to := maxi(0, int(floor((below - depth) / s)))
	var ground := int(floor(below / s))
	for f: Vector3i in foot():
		for iy in range(to, maxi(f.y, ground)):
			vset(f.x, iy, f.z, 1, false)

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
## Грани одного цвета в одной плоскости сливаются в один прямоугольник (без двойных рёбер и швов),
## каждая грань — одного цвета (без градиента по кубику).
## twin — приложить двойника для теней (см. shade_twin); body — это кусок персонажа, ему может понадобиться обводка (см. CharInk)
func mesh(cols: Array, mat: Material, shade := 0.12, ground := true, twin := false, body := false) -> ArrayMesh:
	var half := float(w) * 0.5
	var cc := {}
	for q in fill:
		var ix := q % w
		var iz := (q / w) % w
		var iy := q / (w * w)
		if root > 0.0 and float(iy + 2) * s < below:   # корень почти всегда под землёй: оттенок на 2×2×2 кубика, граней вчетверо меньше
			ix >>= 1
			iy >>= 1
			iz >>= 1
		cc[q] = _shade(cols[mini(g[q], cols.size() - 1)], ix * 7 + iy, iz * 5 - iy, g[q], shade)
	var o := Vector3(-half * s, -below, -half * s)
	var m := greedy(g, fill, w, h, s, o, cc, ground, mat, 0.08, 0.05, 0.35, root, body)
	if twin:
		shade_twin(m, g, fill, w, h, s, o, ground, mat, root)
	return m

## Двойник для теней: та же форма до кубика, но грани не разбиты по оттенкам — их в несколько раз меньше, а тень та же
static func shade_twin(m: ArrayMesh, gr: PackedByteArray, fl: PackedInt32Array, w: int, h: int, s: float, origin: Vector3, ground: bool, mat: Material, under := 0.0) -> void:
	if m != null:
		m.set_meta("shade", greedy(gr, fl, w, h, s, origin, {}, ground, mat, 0.08, 0.05, 0.35, under))

## общий «жадный» сборщик граней (камни, растения, мобы, герой, деревья).
## under — на сколько ниже земли ещё рисовать грани (корень камня).
## cc: номер клетки → цвет кубика. Верх светлее на top_l, низ темнее на bot_d, бока темнее на side_d
static func greedy(gr: PackedByteArray, fl: PackedInt32Array, w: int, h: int, s: float, origin: Vector3, cc: Dictionary,
		ground := false, mat: Material = null, top_l := 0.08, side_d := 0.05, bot_d := 0.35, under := 0.0, body := false) -> ArrayMesh:
	var sy := w * w
	var sl: Array = [{}, {}, {}, {}, {}, {}]   # направление → слой → {Vector2i(u, v): цвет (rgba32)}
	var colmap := {}
	for q in fl:
		var ix := q % w
		var iz := (q / w) % w
		var iy := q / sy
		var up := iy + 1 >= h or gr[q + sy] == 0
		var dn := iy == 0 or gr[q - sy] == 0
		var fz := iz == 0 or gr[q - w] == 0
		var bz := iz + 1 >= w or gr[q + w] == 0
		var lx := ix == 0 or gr[q - 1] == 0
		var rx := ix + 1 >= w or gr[q + 1] == 0
		if not (up or dn or fz or bz or lx or rx):
			continue
		var base: Color = cc.get(q, Color.MAGENTA)
		var by := origin.y + float(iy) * s
		var deep := ground and by + s < -0.05 - under
		if up:
			_gadd(sl, colmap, 0, iy, Vector2i(ix, iz), base.lightened(top_l))
		if deep:
			continue   # глубоко под землёй — видно только верх
		if dn and (not ground or by > -0.05 - under):
			_gadd(sl, colmap, 1, iy, Vector2i(ix, iz), base.darkened(bot_d))
		var sd := base.darkened(side_d)
		if fz:
			_gadd(sl, colmap, 2, iz, Vector2i(ix, iy), sd)
		if bz:
			_gadd(sl, colmap, 3, iz, Vector2i(ix, iy), sd)
		if lx:
			_gadd(sl, colmap, 4, ix, Vector2i(iz, iy), sd)
		if rx:
			_gadd(sl, colmap, 5, ix, Vector2i(iz, iy), sd)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var nrm := [Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]
	for d in 6:
		var layers: Dictionary = sl[d]
		for layer: int in layers:
			var m: Dictionary = layers[layer]
			var keys: Array = m.keys()
			keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
			for uv: Vector2i in keys:
				if not m.has(uv):
					continue
				var key: int = m[uv]
				var u1 := uv.x
				while m.get(Vector2i(u1 + 1, uv.y), -1) == key:
					u1 += 1
				var v1 := uv.y
				var grow := true
				while grow:
					for uu in range(uv.x, u1 + 1):
						if m.get(Vector2i(uu, v1 + 1), -1) != key:
							grow = false
							break
					if grow:
						v1 += 1
				for vv in range(uv.y, v1 + 1):
					for uu in range(uv.x, u1 + 1):
						m.erase(Vector2i(uu, vv))
				var a0 := float(uv.x) * s
				var a1 := float(u1 + 1) * s
				var b0 := float(uv.y) * s
				var b1 := float(v1 + 1) * s
				var pl := float(layer + (1 if d == 0 or d == 3 or d == 5 else 0)) * s
				var p: Array
				match d:
					0, 1:
						p = [Vector3(a0, pl, b0), Vector3(a1, pl, b0), Vector3(a1, pl, b1), Vector3(a0, pl, b1)]
					2, 3:
						p = [Vector3(a0, b0, pl), Vector3(a1, b0, pl), Vector3(a1, b1, pl), Vector3(a0, b1, pl)]
					_:
						p = [Vector3(pl, b0, a0), Vector3(pl, b0, a1), Vector3(pl, b1, a1), Vector3(pl, b1, a0)]
				var nn: Vector3 = nrm[d]
				if ((p[1] as Vector3) - (p[0] as Vector3)).cross((p[2] as Vector3) - (p[0] as Vector3)).dot(nn) > 0.0:
					var t: Vector3 = p[1]
					p[1] = p[3]
					p[3] = t
				var base_i := v.size()
				var col: Color = colmap[key]
				for pp: Vector3 in p:
					v.append(origin + pp)
					n.append(nn)
					c.append(col)
				idx.append_array([base_i, base_i + 1, base_i + 2, base_i, base_i + 2, base_i + 3])
	if v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if body:
		CharInk.keep(am, arr)
	if mat != null:
		am.surface_set_material(0, mat)
	return am

static func _gadd(sl: Array, colmap: Dictionary, d: int, layer: int, uv: Vector2i, col: Color) -> void:
	var key := col.to_rgba32()
	colmap[key] = col
	var layers: Dictionary = sl[d]
	if not layers.has(layer):
		layers[layer] = {}
	(layers[layer] as Dictionary)[uv] = key
