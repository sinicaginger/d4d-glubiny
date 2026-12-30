class_name TentStraight
extends RefCounted
## Прямые палатки: стенки и скаты — ровные полотнища, каркас — бруски. Собирает сетки и столкновения для TentLook.
## Пол квадратный, сторона 2 × HALF; у пятистенной — пятиугольник. Стенки: 0 — вход (+Z), дальше по кругу через +X.

enum {HOUSE, WEDGE, BOX, PYRAMID, PENTA = 5}   # 4 — купол
const HALF := 2.1
const HALF5 := 2.9         # пятистенная: от середины до стенки
const DOOR := TentLook.DOOR
const WALL := 1.5          # стенка домика
const LOW := 0.95          # стенка пирамиды
const LOW5 := 1.6          # стенка пятистенной
const THICK := 0.05
const POLE := 0.07

var cols: Array[Color] = []
var solids: Array[PackedVector3Array] = []
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()

static func high(kind: int) -> float:
	return [2.85, 3.0, 2.5, 3.1, 0.0, 3.9][kind]

static func roof(kind: int, p: Vector3) -> float:
	match kind:
		HOUSE: return lerpf(high(kind), WALL, absf(p.x) / HALF)
		WEDGE: return lerpf(high(kind), 0.0, absf(p.x) / HALF)
		BOX: return _box_y(p.z)
		PENTA: return lerpf(high(kind), LOW5, minf(1.0, TentLook.apothem(p) / HALF5))
	return lerpf(high(kind), LOW, maxf(absf(p.x), absf(p.z)) / HALF)

func make(kind: int, colors: Array[Color], bed: Mesh) -> Dictionary:
	cols = colors
	var ms: Array[Mesh] = []
	for i in (5 if kind == PENTA else 4):
		match kind:
			HOUSE, WEDGE: _gabled(i, kind == WEDGE)
			BOX: _box(i)
			PENTA: _pyramid(i, 5, HALF5, LOW5, high(kind), 2.25)
			_: _pyramid(i, 4, HALF, LOW, high(kind), 2.05)
		ms.append(_take())
	_lamp(high(kind))
	if kind == BOX:
		_box_roof()
	var hub := _take()
	_floor(5 if kind == PENTA else 4, HALF5 if kind == PENTA else HALF)
	return {"petals": ms, "hub": hub, "floor": _take(), "bed": bed, "bed_at": Vector3(0, 0, -0.3) if kind == PENTA else Vector3.ZERO, "solids": solids}

# ───── ФОРМЫ ─────

# домик: прямые стенки и двускатная крыша; треугольная: скаты до земли
func _gabled(i: int, wedge: bool) -> void:
	var top := high(WEDGE if wedge else HOUSE)
	var wall := 0.0 if wedge else WALL
	if i % 2 == 0:
		var z := HALF if i == 0 else -HALF
		_front(z, wall, top, wedge)
		for x: float in [-1.0, 1.0]:
			if not wedge:
				_bar(Vector3(x * HALF, -0.6, z), Vector3(x * HALF, wall, z), POLE, TentLook.FRAME)
			else:   # шесты скрещены над коньком
				var d := Vector3(-x * HALF, top, 0).normalized()
				_bar(Vector3(x * HALF, 0, z) - d * 0.35, Vector3(0, top, z) + d * 0.38, POLE, TentLook.FRAME)
		return
	var x := 1.0 if i == 1 else -1.0
	var up := Vector3(x * (top - wall), HALF, 0).normalized()
	var out := Vector3(x, 0, 0)
	if not wedge:
		_plate([Vector3(x * HALF, 0, -HALF), Vector3(x * HALF, 0, HALF), Vector3(x * HALF, wall, HALF), Vector3(x * HALF, wall, -HALF)], out, TentLook.FABRIC2)
		_skirt(i)
		_window(Vector3(x * HALF, 0.98, 0), out, Vector3.UP, 0.62, 0.26)
	# скат со свесом
	var eave := 0.0 if wedge else 0.16
	var k := (top - wall) / HALF
	var zz := HALF + (0.06 if wedge else 0.14)
	var lo := Vector3(x * (HALF + eave), wall - eave * k, 0)
	var hi := Vector3(0, top, 0)
	var dz := Vector3(0, 0, zz)
	_plate([lo - dz, lo + dz, hi + dz, hi - dz], up, TentLook.FABRIC)
	_bar(lo - dz, lo + dz, POLE, TentLook.FRAME)
	if not wedge:
		for s: float in [-1.0, 1.0]:
			_bar(lo + dz * s, hi + dz * s, POLE, TentLook.FRAME)
	if i == 1:
		_bar(hi - dz * 1.02, hi + dz * 1.02, POLE * 1.3, TentLook.FRAME)
	var along := (hi - lo).normalized()
	if wedge:
		_window(lo.lerp(hi, 0.42), up, along, 0.62, 0.3)
	_seam(lo.lerp(hi, 0.68), up, zz)
	_strip(lo.lerp(hi, 0.1 if wedge else 0.12), up, zz - 0.35)

# стенка с двумя скатами; спереди — вход
func _front(z: float, wall: float, top: float, wedge: bool) -> void:
	var out := Vector3(0, 0, signf(z))
	var at := func(x: float, y: float) -> Vector3: return Vector3(x, y, z)
	var side := lerpf(top, wall, DOOR / HALF)   # высота ската над краем входа
	if z < 0.0:
		_plate([at.call(-HALF, 0), at.call(HALF, 0), at.call(HALF, wall), at.call(0, top), at.call(-HALF, wall)] if wall > 0.0 else [at.call(-HALF, 0), at.call(HALF, 0), at.call(0, top)], out, TentLook.FABRIC2)
		_skirt(2)
		_strip(Vector3(0, 0.34, z), out, HALF * (0.6 if wedge else 0.8))
		return
	var d1 := 1.55 if wedge else 2.0   # верх входа у края и посередине
	var d0 := 2.3 if wedge else 2.0
	for x: float in [-1.0, 1.0]:
		_plate([at.call(x * HALF, 0), at.call(x * DOOR, 0), at.call(x * DOOR, side), at.call(x * HALF, wall)] if wall > 0.0 else [at.call(x * HALF, 0), at.call(x * DOOR, 0), at.call(x * DOOR, side)], out, TentLook.FABRIC2)
		_plate([at.call(x * DOOR, d1), at.call(0, d0), at.call(0, top), at.call(x * DOOR, side)], out, TentLook.FABRIC2)
		_door_side(x, d1, z)
		_bar(at.call(x * DOOR, d1), at.call(0, d0), 0.07, TentLook.LAMP)
		_bar(at.call(x * DOOR, -0.4), at.call(x * HALF, -0.4), 0.8, TentLook.FRAME, 0.07)
	if not wedge:
		_awning(d0 + 0.08, z)

# куб: ровные стены, крыша с лёгким наклоном назад и козырьком вперёд
static func _box_y(z: float) -> float:
	return lerpf(2.1, 2.5, (z / HALF + 1.0) * 0.5)

func _box(i: int) -> void:
	var out := TentLook.side(i, 4)
	var sd := Vector3(out.z, 0, -out.x)
	var a := out * HALF - sd * HALF
	var b := out * HALF + sd * HALF
	_bar(a + Vector3(0, -0.6, 0), Vector3(a.x, _box_y(a.z), a.z), POLE * 1.2, TentLook.FRAME)
	_bar(Vector3(a.x, _box_y(a.z), a.z), Vector3(b.x, _box_y(b.z), b.z), POLE, TentLook.FRAME)
	if i > 0:
		_plate([a, b, Vector3(b.x, _box_y(b.z), b.z), Vector3(a.x, _box_y(a.z), a.z)], out, TentLook.FABRIC if i != 2 else TentLook.FABRIC2)
		_skirt(i)
		_strip(out * HALF + Vector3(0, 0.34, 0), out, HALF - 0.35)
		if i != 2:
			_window(out * HALF + Vector3(0, 1.3, 0), out, Vector3.UP, 0.85, 0.36)
		return
	for x: float in [-1.0, 1.0]:
		_plate([Vector3(x * HALF, 0, HALF), Vector3(x * DOOR, 0, HALF), Vector3(x * DOOR, 2.5, HALF), Vector3(x * HALF, 2.5, HALF)], out, TentLook.FABRIC2)
		_door_side(x, 2.05, HALF)
		_bar(Vector3(x * DOOR, -0.4, HALF), Vector3(x * HALF, -0.4, HALF), 0.8, TentLook.FRAME, 0.07)
	_plate([Vector3(-DOOR, 2.05, HALF), Vector3(DOOR, 2.05, HALF), Vector3(DOOR, 2.5, HALF), Vector3(-DOOR, 2.5, HALF)], out, TentLook.FABRIC2)
	_bar(Vector3(-DOOR, 2.05, HALF), Vector3(DOOR, 2.05, HALF), 0.07, TentLook.LAMP)

func _box_roof() -> void:
	var z0 := -HALF - 0.12
	var z1 := HALF + 1.0
	var w := HALF + 0.12
	var n := Vector3(0, 2.0 * HALF, -0.4).normalized()
	var pts: Array[Vector3] = [Vector3(-w, _box_y(z0) + 0.06, z0), Vector3(w, _box_y(z0) + 0.06, z0), Vector3(w, _box_y(z1) + 0.06, z1), Vector3(-w, _box_y(z1) + 0.06, z1)]
	_plate(pts, n, TentLook.FABRIC)
	for k in 4:
		_bar(pts[k], pts[(k + 1) % 4], POLE * 1.2, TentLook.FRAME)
	_bar(Vector3(-w + 0.3, pts[2].y - 0.07, z1 - 0.14), Vector3(w - 0.3, pts[2].y - 0.07, z1 - 0.14), 0.05, TentLook.LAMP)
	for x: float in [-1.0, 1.0]:
		_post(Vector3(x * (w - 0.06), pts[2].y, z1 - 0.06))

# пирамида и пятистенная: n стенок, столько же скатов в одну вершину, вход под прямым козырьком.
# half — от середины до стенки, wall — её высота, top — вершина, dt — верх входа
func _pyramid(i: int, n5: int, half: float, wall: float, top: float, dt: float) -> void:
	var out := TentLook.side(i, n5)
	var wide := half * tan(PI / float(n5))   # полширины стенки
	var many := n5 > 4
	var sd := Vector3(out.z, 0, -out.x)
	var a := out * half - sd * wide
	var b := out * half + sd * wide
	var h := Vector3(0, wall, 0)
	var tip := Vector3(0, top, 0)
	var n := (out * (top - wall) + Vector3.UP * half).normalized()
	_bar(a + Vector3(0, -0.6, 0), a + h, POLE, TentLook.FRAME)
	_bar(a + h, tip, POLE, TentLook.FRAME)
	if i > 0:
		_plate([a, b, b + h, a + h], out, TentLook.FABRIC2 if many or i == 2 else TentLook.FABRIC)
		_plate([a + h, b + h, tip], n, TentLook.FABRIC2 if not many and i == 2 else TentLook.FABRIC)
		_bar(a + h, b + h, POLE, TentLook.FRAME)
		_skirt(i, n5, half)
		_strip(out * half + Vector3(0, 0.34, 0), out, wide - 0.35)
		if many:
			_window(out * half + Vector3(0, 1.02, 0), out, Vector3.UP, 0.75, 0.32)
			_seam((out * half + h).lerp(tip, 0.5), n, wide * 0.5)
		elif i != 2:
			_window((out * half + h).lerp(tip, 0.32), n, (tip - out * half - h).normalized(), 0.55, 0.26)
		return
	var slope := func(x: float, z: float) -> Vector3: return Vector3(x, lerpf(top, wall, z / half), z)
	var zr := DOOR / tan(PI / float(n5))   # где край входа встречается с ребром
	var zt := half * (top - dt) / (top - wall)   # где скат выше входа
	for x: float in [-1.0, 1.0]:
		var e := x * DOOR
		_plate([Vector3(x * wide, 0, half), Vector3(e, 0, half), Vector3(e, wall, half), Vector3(x * wide, wall, half)], out, TentLook.FABRIC2)
		_plate([Vector3(x * wide, wall, half), Vector3(e, wall, half), slope.call(e, zr)], n, TentLook.FABRIC if many else TentLook.FABRIC2)
		_plate([Vector3(e, wall, half), Vector3(e, dt, half), Vector3(e, dt, zt)], Vector3(x, 0, 0), TentLook.FABRIC)   # щёки входа
		_bar(Vector3(x * wide, wall, half), Vector3(e, wall, half), POLE, TentLook.FRAME)
		_bar(Vector3(e, -0.4, half), Vector3(x * wide, -0.4, half), 0.8, TentLook.FRAME, 0.07)
		_door_side(x, dt, half)
	_plate([Vector3(-DOOR, dt, zt), Vector3(DOOR, dt, zt), slope.call(DOOR, zr), tip, slope.call(-DOOR, zr)], n, TentLook.FABRIC if many else TentLook.FABRIC2)
	_bar(Vector3(-DOOR, dt, half), Vector3(DOOR, dt, half), 0.07, TentLook.LAMP)
	_awning(dt + 0.08, half, half - zt)

# ───── ДЕТАЛИ ─────

# светящаяся стойка входа и скатанная шторка
func _door_side(x: float, top: float, z: float) -> void:
	_bar(Vector3(x * DOOR, -0.3, z), Vector3(x * DOOR, top, z), 0.07, TentLook.LAMP)
	_bar(Vector3(x * (DOOR + 0.13), 0.22, z + 0.07), Vector3(x * (DOOR + 0.13), minf(top - 0.1, 1.75), z + 0.07), 0.13, TentLook.FABRIC)
	for y: float in [0.45, 0.95, 1.4]:
		_bar(Vector3(x * (DOOR + 0.13), y - 0.025, z + 0.07), Vector3(x * (DOOR + 0.13), y + 0.025, z + 0.07), 0.16, TentLook.STEEL)

# прямой козырёк на двух стойках. back — на сколько он уходит назад, в скат
func _awning(y: float, z: float, back := 0.0) -> void:
	var w := DOOR + 0.22
	var z1 := z + TentLook.FLAP
	var y1 := y - 0.1
	var n := Vector3(0, TentLook.FLAP, 0.1).normalized()
	if back > 0.0:
		_plate([Vector3(-DOOR, y - 0.03, z - back), Vector3(DOOR, y - 0.03, z - back), Vector3(DOOR, y - 0.03, z), Vector3(-DOOR, y - 0.03, z)], Vector3.UP, TentLook.FABRIC)
	_plate([Vector3(-w, y, z), Vector3(w, y, z), Vector3(w, y1, z1), Vector3(-w, y1, z1)], n, TentLook.FABRIC, false)
	for s: float in [-1.0, 1.0]:
		_bar(Vector3(s * w, y, z), Vector3(s * w, y1, z1), 0.06, TentLook.FRAME)
		_post(Vector3(s * w, y1, z1))
	_bar(Vector3(-w, y1, z1), Vector3(w, y1, z1), 0.06, TentLook.FRAME)
	_bar(Vector3(-w + 0.2, y1 - 0.05, z1 - 0.12), Vector3(w - 0.2, y1 - 0.05, z1 - 0.12), 0.05, TentLook.LAMP)

func _post(top: Vector3) -> void:
	_bar(Vector3(top.x, -TentLook.DEEP, top.z), top, 0.05, TentLook.STEEL)
	_bar(Vector3(top.x, -0.05, top.z), Vector3(top.x, 0.08, top.z), 0.17, TentLook.FRAME)

# тёмный низ стенки: уходит в землю
func _skirt(i: int, n := 4, half := HALF) -> void:
	var out := TentLook.side(i, n)
	var sd := Vector3(out.z, 0, -out.x) * half * tan(PI / float(n))
	_bar(out * half - sd + Vector3(0, -0.3, 0), out * half + sd + Vector3(0, -0.3, 0), 0.8, TentLook.FRAME, 0.07)

func _strip(at: Vector3, n: Vector3, half: float) -> void:
	var sd := Vector3.UP.cross(n).normalized() * half
	_bar(at - sd + n * 0.01, at + sd + n * 0.01, 0.045, TentLook.LAMP)

func _seam(at: Vector3, n: Vector3, half: float) -> void:
	var sd := Vector3.UP.cross(n).normalized() * half
	_bar(at - sd, at + sd, 0.025, TentLook.SEAM)

# окно в раме с перекладиной, видно с обеих сторон
func _window(at: Vector3, n: Vector3, up: Vector3, w: float, h: float) -> void:
	var sd := up.cross(n).normalized() * w
	var u := up.normalized() * h
	_quad4(at - sd - u + n * 0.015, at + sd - u + n * 0.015, at + sd + u + n * 0.015, at - sd + u + n * 0.015, n, cols[TentLook.WINDOW])
	var b := -n * (THICK + 0.015)
	_quad4(at - sd - u + b, at + sd - u + b, at + sd + u + b, at - sd + u + b, -n, cols[TentLook.WINDOW])
	var c := at - n * THICK * 0.5
	for s: float in [-1.0, 1.0]:
		_bar(c - sd + u * s, c + sd + u * s, 0.05, TentLook.FRAME, THICK + 0.06)
		_bar(c + sd * s - u, c + sd * s + u, 0.05, TentLook.FRAME, THICK + 0.06)
	_bar(c - u, c + u, 0.03, TentLook.FRAME, THICK + 0.06)

func _lamp(top: float) -> void:
	_bar(Vector3(0, top - 0.68, 0), Vector3(0, top, 0), 0.025, TentLook.STEEL)
	_bar(Vector3(0, top - 0.72, 0), Vector3(0, top - 0.66, 0), 0.24, TentLook.FRAME)
	_bar(Vector3(0, top - 0.98, 0), Vector3(0, top - 0.72, 0), 0.18, TentLook.WINDOW)
	_bar(Vector3(0, top - 1.03, 0), Vector3(0, top - 0.98, 0), 0.24, TentLook.FRAME)

func _floor(n: int, half: float) -> void:
	var y := TentLook.FLOOR
	var ring := func(r: float) -> PackedVector2Array:   # углы пола
		var out := PackedVector2Array()
		for i in n:
			var a := (float(i) + 0.5) * TAU / float(n)
			out.append(Vector2(sin(a), cos(a)) * r / cos(PI / float(n)))
		return out
	var all: PackedVector2Array = ring.call(half)
	var w := half * 1.3
	for k in 24:   # половицы
		var x0 := lerpf(-w, w, float(k) / 24.0)
		var x1 := lerpf(-w, w, float(k + 1) / 24.0)
		for q: PackedVector2Array in Geometry2D.intersect_polygons(all, PackedVector2Array([Vector2(x0, -9), Vector2(x1, -9), Vector2(x1, 9), Vector2(x0, 9)])):
			for i in range(1, q.size() - 1):
				_tri(Vector3(q[0].x, y, q[0].y), Vector3(q[i].x, y, q[i].y), Vector3(q[i + 1].x, y, q[i + 1].y), Vector3.UP, cols[TentLook.MAT if k % 2 == 0 else TentLook.MAT2])
	_bar(Vector3(-DOOR, y - 0.31, half + 0.03), Vector3(DOOR, y - 0.31, half + 0.03), 0.6, TentLook.FRAME, 0.14)   # порог
	_bar(Vector3(-DOOR, y - 0.37, half + 0.22), Vector3(DOOR, y - 0.37, half + 0.22), 0.6, TentLook.FRAME, 0.26)
	var pts := PackedVector3Array()
	for q: Vector2 in ring.call(half + 0.1):
		pts.append(Vector3(q.x, y, q.y))
	for q: Vector2 in ring.call(half + 0.75):
		pts.append(Vector3(q.x, y - 0.3, q.y))
		pts.append(Vector3(q.x, -TentLook.DEEP, q.y))
	solids.append(pts)

# ───── ГЕОМЕТРИЯ ─────

func _tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	for p: Vector3 in [a, b, c]:
		_v.append(p)
		_n.append(n)
		_c.append(col)

func _quad4(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_tri(a, b, c, n, col)
	_tri(a, c, d, n, col)

# выпуклое полотнище: снаружи ткань, изнутри подкладка. solid — в него упираются
func _plate(pts: Array, n: Vector3, col: int, solid := true) -> void:
	var mid := Vector3.ZERO
	for p: Vector3 in pts:
		mid += p / float(pts.size())
	var inn := -n * THICK
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		if i > 0 and i + 1 < pts.size():
			_tri(pts[0], a, b, n, cols[col])
			_tri(pts[0] + inn, a + inn, b + inn, -n, cols[TentLook.LINING])
		var e := (b - a).cross(n).normalized()
		_quad4(a, b, b + inn, a + inn, e if e.dot((a + b) * 0.5 - mid) > 0.0 else -e, cols[col])
	if solid:
		var hull := PackedVector3Array()
		for p: Vector3 in pts:
			hull.append(p)
			hull.append(p - n * 0.12)
		solids.append(hull)

# брусок от a до b: w — ширина, d — вторая ширина (0 — квадратный)
func _bar(a: Vector3, b: Vector3, w: float, col: int, d := 0.0) -> void:
	var f := (b - a).normalized()
	var side := (Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).cross(f).normalized()
	var up := f.cross(side)
	if d > 0.0 and absf(f.y) >= 0.9:   # стоячий плоский брусок (рама окна) — толщина от стены
		side = Vector3.BACK.cross(f).normalized()
		up = f.cross(side)
	var s := side * (d if d > 0.0 else w) * 0.5
	var u := up * w * 0.5
	var e := f * (w * 0.5 if d == 0.0 and w < 0.12 else 0.0)
	a -= e
	b += e
	var c := cols[col]
	_quad4(a - s - u, b - s - u, b - s + u, a - s + u, -side, c)
	_quad4(a + s - u, b + s - u, b + s + u, a + s + u, side, c)
	_quad4(a - s - u, b - s - u, b + s - u, a + s - u, -up, c)
	_quad4(a - s + u, b - s + u, b + s + u, a + s + u, up, c)
	_quad4(a - s - u, a + s - u, a + s + u, a - s + u, -f, c)
	_quad4(b - s - u, b + s - u, b + s + u, b - s + u, f, c)

func _take() -> Mesh:
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	return am
