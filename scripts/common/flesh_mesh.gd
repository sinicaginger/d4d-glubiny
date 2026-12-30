class_name FleshMesh
extends RefCounted
## ЛЕПКА ИЗ МЯСА: шары и жилы сливаются друг с другом в одну гладкую тушу, как глина. Отдельно — острые зубы, кости и глаза.
## Собирается в стороннем потоке (NightLook). Цвет — в вершинах, прозрачность цвета = насколько это мясо (1) или кость и глаз (0): shaders/night_flesh.gdshader.

const FAR := 9.0

var s := 0.04
var o := Vector3.ZERO
var n := Vector3i.ONE
var f := PackedFloat32Array()
var c := PackedColorArray()
var lump := 0.02          # насколько бугристая
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

func _init(from: Vector3, to: Vector3, cell := 0.04) -> void:
	s = cell
	o = from - Vector3.ONE * cell * 2.0
	n = Vector3i(((to - from) / cell).ceil()) + Vector3i.ONE * 5
	f.resize(n.x * n.y * n.z)
	f.fill(FAR)
	c.resize(f.size())

func _span(lo: Vector3, hi: Vector3) -> Array:
	return [Vector3i(((lo - o) / s).floor()).clamp(Vector3i.ZERO, n - Vector3i.ONE), Vector3i(((hi - o) / s).ceil()).clamp(Vector3i.ZERO, n - Vector3i.ONE)]

func _mix(q: int, d: float, col: Color, k: float) -> void:
	var a := f[q]
	if d >= a + k:
		return
	var h := clampf(0.5 + 0.5 * (a - d) / k, 0.0, 1.0)
	f[q] = lerpf(a, d, h) - k * h * (1.0 - h) if a < FAR else d
	c[q] = c[q].lerp(col, h) if a < FAR else col

## комок с полуосями r; k — как мягко прилипает к соседям
func ball(at: Vector3, r: Vector3, col: Color, k := 0.08) -> void:
	var e := Vector3.ONE * (k + s * 2.0)
	var b := _span(at - r - e, at + r + e)
	for y in range(b[0].y, b[1].y + 1):
		for z in range(b[0].z, b[1].z + 1):
			var q: int = (y * n.z + z) * n.x + b[0].x
			for x in range(b[0].x, b[1].x + 1):
				var p := o + Vector3(x, y, z) * s - at
				var k0 := (p / r).length()
				_mix(q, k0 * (k0 - 1.0) / maxf((p / (r * r)).length(), 0.001), col, k)
				q += 1

## жила, кость или лапа от a к b
func limb(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, k := 0.05) -> void:
	var e := Vector3.ONE * (maxf(ra, rb) + k + s * 2.0)
	var g := _span(a.min(b) - e, a.max(b) + e)
	var ab := b - a
	var l := maxf(ab.length_squared(), 0.00001)
	for y in range(g[0].y, g[1].y + 1):
		for z in range(g[0].z, g[1].z + 1):
			var q: int = (y * n.z + z) * n.x + g[0].x
			for x in range(g[0].x, g[1].x + 1):
				var p := o + Vector3(x, y, z) * s - a
				var t := clampf(p.dot(ab) / l, 0.0, 1.0)
				_mix(q, (p - ab * t).length() - lerpf(ra, rb, t), col, k)
				q += 1

## несколько колен подряд
func chain(pts: Array, ra: float, rb: float, col: Color, k := 0.05) -> void:
	for i in pts.size() - 1:
		limb(pts[i], pts[i + 1], lerpf(ra, rb, float(i) / (pts.size() - 1)), lerpf(ra, rb, float(i + 1) / (pts.size() - 1)), col, k)

## выкусить дыру; col — цвет внутри
func hole(at: Vector3, r: Vector3, col: Color) -> void:
	var e := Vector3.ONE * s * 2.0
	var b := _span(at - r - e, at + r + e)
	for y in range(b[0].y, b[1].y + 1):
		for z in range(b[0].z, b[1].z + 1):
			for x in range(b[0].x, b[1].x + 1):
				var q: int = (y * n.z + z) * n.x + x
				var p := o + Vector3(x, y, z) * s - at
				var k0 := (p / r).length()
				var d := -k0 * (k0 - 1.0) / maxf((p / (r * r)).length(), 0.001)
				c[q] = c[q].lerp(col, smoothstep(-s * 0.5, s * 1.0, d - f[q]))
				f[q] = maxf(f[q], d)

## острый зуб или коготь, чуть загнутый к bend
func spike(a: Vector3, b: Vector3, r: float, col: Color, bend := Vector3.ZERO) -> void:
	var up := (b - a).normalized()
	var x := up.cross(Vector3(0.31, 0.12, 0.94)).normalized()
	var z := x.cross(up)
	var base := _v.size()
	for i in 4:
		var t := float(i) / 3.0
		var at := a.lerp(b, t) + bend * sin(t * PI)
		var w := r * (1.0 - t * t * 0.96)
		for j in 6:
			var u := TAU * float(j) / 6.0
			var d := x * cos(u) + z * sin(u)
			_v.append(at + d * w)
			_n.append(d)
			_c.append(Color(col.darkened(0.45 * (1.0 - t)), 0.0))
	for i in 3:
		for j in 6:
			var p := base + i * 6 + j
			var q := base + i * 6 + (j + 1) % 6
			_i.append_array([p, q, p + 6, q, q + 6, p + 6])

## глаз: белок с жилками, радужка и зрачок смотрят вдоль to. glow — светится (цвет задаёт материал)
func eye(at: Vector3, r: float, to: Vector3, white: Color, iris: Color) -> void:
	_orb(at, r, to.normalized(), white, iris)

func _orb(at: Vector3, r: float, up: Vector3, white: Color, iris: Color) -> void:
	var x := up.cross(Vector3(0.05, 1.0, 0.1)).normalized()
	var z := x.cross(up)
	var base := _v.size()
	var rings := [0.0, 0.2, 0.21, 0.5, 0.51, 0.8, 1.2, 1.7, 2.3, PI]
	for i in rings.size():
		var a: float = rings[i]
		for j in 10:
			var u := TAU * float(j) / 10.0
			var d := up * cos(a) + (x * cos(u) + z * sin(u)) * sin(a)
			_v.append(at + d * r)
			_n.append(d)
			# зелёный 0 и альфа 0.5 — светящаяся радужка
			_c.append(Color(0.01, 0.0, 0.0, 0.0) if i < 2 else (Color(iris, 0.5) if i < 4 else (Color(white, 0.0) if i < 6 else Color(white.lerp(Color(0.85, 0.35, 0.35), 0.35), 0.0))))
	for i in rings.size() - 1:
		for j in 10:
			var p := base + i * 10 + j
			var q := base + i * 10 + (j + 1) % 10
			_i.append_array([p, p + 10, q, q, p + 10, q + 10])

## самая передняя точка туши над (x, y); −99 — там пусто. Звать до или после mesh()
func front(x: float, y: float) -> float:
	var ix := clampi(roundi((x - o.x) / s - 0.5), 0, n.x - 2)
	var iy := clampi(roundi((y - o.y) / s - 0.5), 0, n.y - 2)
	var tx := clampf((x - o.x) / s - ix, 0.0, 1.0)
	var ty := clampf((y - o.y) / s - iy, 0.0, 1.0)
	var was := FAR
	for z in range(n.z - 1, -1, -1):
		var q := (iy * n.z + z) * n.x + ix
		var v := lerpf(lerpf(f[q], f[q + 1], tx), lerpf(f[q + n.x * n.z], f[q + n.x * n.z + 1], tx), ty)
		if v < 0.0:
			return o.z + (z + (v / (v - was) if was > v else 0.0)) * s
		was = v
	return -99.0

func mesh(mat: Material, seed_ := 0) -> ArrayMesh:
	_skin(seed_)
	if _v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	_wind()
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_INDEX] = _i
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	CharInk.keep(am, arr)
	am.surface_set_material(0, mat)
	return am

# все грани наружу (лицевая — по часовой стрелке)
func _wind() -> void:
	for i in range(0, _i.size(), 3):
		var a := _i[i]
		var b := _i[i + 1]
		var d := _i[i + 2]
		if (_v[b] - _v[a]).cross(_v[d] - _v[a]).dot(_n[a] + _n[b] + _n[d]) > 0.0:
			_i[i + 1] = d
			_i[i + 2] = b

# гладкая кожа по полю: в каждой клетке, через которую проходит край, — одна вершина
func _skin(seed_: int) -> void:
	var ns := FastNoiseLite.new()
	ns.seed = seed_
	ns.frequency = 5.0
	ns.fractal_octaves = 2
	var sx := 1
	var sz := n.x
	var sy := n.x * n.z
	if lump > 0.0:
		for y in n.y:
			for z in n.z:
				var q := y * sy + z * sz
				for x in n.x:
					if absf(f[q]) < s * 3.0:
						f[q] += ns.get_noise_3d(o.x + x * s, o.y + y * s, o.z + z * s) * lump
					q += 1
	var id := {}
	var corners := [0, sx, sz, sx + sz, sy, sy + sx, sy + sz, sy + sx + sz]
	var at := [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1)]
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	for y in n.y - 1:
		for z in n.z - 1:
			var q := y * sy + z * sz - 1
			for x in n.x - 1:
				q += 1
				if absf(f[q]) > s * 3.0:
					continue
				var inn := 0
				for k: int in corners:
					inn += int(f[q + k] < 0.0)
				if inn == 0 or inn == 8:
					continue
				var p := Vector3.ZERO
				var m := 0
				for e: Array in edges:
					var a := f[q + corners[e[0]]]
					var b := f[q + corners[e[1]]]
					if (a < 0.0) != (b < 0.0):
						p += (at[e[0]] as Vector3).lerp(at[e[1]], a / (a - b))
						m += 1
				p /= float(m)
				var g := Vector3(f[q + sx] - f[q] + f[q + sx + sy + sz] - f[q + sy + sz], f[q + sy] - f[q] + f[q + sx + sy + sz] - f[q + sx + sz], f[q + sz] - f[q] + f[q + sx + sy + sz] - f[q + sx + sy])
				id[q] = _v.size()
				_v.append(o + (Vector3(x, y, z) + p) * s)
				_n.append(g.normalized() if g.length_squared() > 0.0 else Vector3.UP)
				var near := q
				for k: int in corners:
					if f[q + k] < f[near]:
						near = q + k
				_c.append(c[near])
	for q: int in id:
		for ax: Array in [[sx, sy, sz], [sy, sz, sx], [sz, sx, sy]]:
			if (f[q] < 0.0) == (f[q + ax[0]] < 0.0):
				continue
			var a: int = q - ax[1]
			var b: int = q - ax[2]
			var d: int = a - ax[2]
			if id.has(a) and id.has(b) and id.has(d):
				_i.append_array([id[q], id[a], id[d], id[q], id[d], id[b]])
