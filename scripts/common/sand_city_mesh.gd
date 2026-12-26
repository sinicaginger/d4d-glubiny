class_name SandCityMesh
extends RefCounted
## Город из песчаника: башни с куполами-луковицами, дома и мосты вокруг большого купола. Одна и та же форма висит в небе миражом
## вверх ногами и стоит под песком на самом деле (scripts/dungeon/12n9_sand_city.gd). Настройки — config/sand_city.tres.
## Начало координат — середина города на его земле, y — метры вверх.

# купол-луковица: [радиус, высота] в долях
const ONION := [[1.0, 0.0], [1.1, 0.1], [1.14, 0.22], [1.08, 0.36], [0.9, 0.51], [0.64, 0.65], [0.36, 0.78], [0.16, 0.89], [0.07, 1.0], [0.1, 1.05], [0.04, 1.1], [0.0, 1.3]]
const HALL_R := 15.0        # большой купол: радиус, высота стен и самого купола
const HALL_H := 36.0
const HALL_D := 25.0

var bufs := {}              # wall, dome, glass → CastleMesh.Buf
var hard := PackedVector3Array()   # треугольники столкновений
var rng := RandomNumberGenerator.new()
var tops: Array[Vector4] = []      # макушки: x, верх, z, радиус

static func build(shape_seed: int) -> SandCityMesh:
	var m := SandCityMesh.new()
	m.rng.seed = hash(["sand_city", shape_seed])
	m._city()
	return m

# ───── ГРАНИ ─────

func _buf(k: String) -> CastleMesh.Buf:
	if not bufs.has(k):
		bufs[k] = CastleMesh.Buf.new()
	return bufs[k]

# четырёхугольник по кругу; наружу смотрят нормали nn, u — куда идут ряды кладки
func _quad(k: String, p: Array, nn: Array, uv: Array, u: Vector3, col: Color, solid := true) -> void:
	var b := _buf(k)
	var i := b.v.size()
	var bn := (nn[0] as Vector3).cross(u)
	var side := signf(bn.y if absf(nn[0].y) < 0.9 else -bn.z)
	for j in 4:
		b.v.append(p[j])
		b.n.append(nn[j])
		b.c.append(col)
		b.uv.append(uv[j])
		b.tg.append_array([u.x, u.y, u.z, 1.0 if side == 0.0 else side])
	var out: Vector3 = nn[0] + nn[1] + nn[2] + nn[3]
	var flip := ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(out) + ((p[2] - p[0]) as Vector3).cross(p[3] - p[0]).dot(out) > 0.0
	var ix := [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]
	for j: int in ix:
		b.ix.append(i + j)
		if solid:
			hard.append(p[j])

func _flat(k: String, p: Array, n: Vector3, u: Vector3, col: Color, solid := true) -> void:
	var w := n.cross(u)
	if absf(n.y) < 0.7:
		w = Vector3.DOWN
	var uv := p.map(func(q: Vector3) -> Vector2: return Vector2(q.dot(u), q.dot(w)))
	_quad(k, p, [n, n, n, n], uv, u, col, solid)

# тело вращения: prof — [радиус, высота] снизу вверх
func _lathe(k: String, o: Vector3, prof: Array, seg: int, col: Color, ribs := 0.0, solid := true) -> void:
	var big := 0.0
	for q: Array in prof:
		big = maxf(big, q[0])
	for i in prof.size() - 1:
		var r0: float = prof[i][0]
		var r1: float = prof[i + 1][0]
		var y0: float = prof[i][1]
		var y1: float = prof[i + 1][1]
		# наклон берём средним с соседними поясами, если они почти ровно продолжают друг друга: купол гладкий, а карниз с ребром
		var s := Vector2(y1 - y0, r0 - r1).normalized()
		var lo := s
		var hi := s
		if i > 0:
			var q := Vector2(y0 - float(prof[i - 1][1]), float(prof[i - 1][0]) - r0).normalized()
			if q.dot(s) > 0.75:
				lo = (q + s).normalized()
		if i < prof.size() - 2:
			var q := Vector2(float(prof[i + 2][1]) - y1, r1 - float(prof[i + 2][0])).normalized()
			if q.dot(s) > 0.75:
				hi = (q + s).normalized()
		for j in seg:
			var a0 := TAU * j / seg
			var a1 := TAU * (j + 1) / seg
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var c := col if ribs == 0.0 or j % 2 == 0 else Color(col.r * (1.0 - ribs), col.g * (1.0 - ribs), col.b * (1.0 - ribs), col.a)
			_quad(k, [o + d0 * r0 + Vector3.UP * y0, o + d1 * r0 + Vector3.UP * y0, o + d1 * r1 + Vector3.UP * y1, o + d0 * r1 + Vector3.UP * y1],
				[d0 * lo.x + Vector3.UP * lo.y, d1 * lo.x + Vector3.UP * lo.y, d1 * hi.x + Vector3.UP * hi.y, d0 * hi.x + Vector3.UP * hi.y],
				[Vector2(a0 * big, -y0), Vector2(a1 * big, -y0), Vector2(a1 * big, -y1), Vector2(a0 * big, -y1)],
				((d1 - d0) as Vector3).normalized(), c, solid)

func _onion(o: Vector3, r: float, h: float, seg: int, col: Color) -> void:
	_lathe("dome", o, ONION.map(func(q: Array) -> Array: return [float(q[0]) * r, float(q[1]) * h]), seg, col, 0.16)
	tops.append(Vector4(o.x, o.y + h * 1.3, o.z, r))

func _box(o: Vector3, turn: float, half: Vector2, y0: float, y1: float, col: Color, top := true) -> void:
	var x := Vector3(cos(turn), 0, sin(turn))
	var z := Vector3(-sin(turn), 0, cos(turn))
	for q: Array in [[x, z, half.x, half.y], [-x, -z, half.x, half.y], [z, -x, half.y, half.x], [-z, x, half.y, half.x]]:
		var n: Vector3 = q[0]
		var u: Vector3 = q[1]
		var c: Vector3 = o + n * float(q[2])
		var w: Vector3 = u * float(q[3])
		_flat("wall", [c - w + Vector3.UP * y0, c + w + Vector3.UP * y0, c + w + Vector3.UP * y1, c - w + Vector3.UP * y1], n, u, col)
	if top:
		_flat("wall", [o - x * half.x - z * half.y + Vector3.UP * y1, o + x * half.x - z * half.y + Vector3.UP * y1, o + x * half.x + z * half.y + Vector3.UP * y1, o - x * half.x + z * half.y + Vector3.UP * y1], Vector3.UP, x, col)

# окно с острым верхом: лежит на стене; COLOR.a = 0 — в мираже оно светится
func _window(p: Vector3, n: Vector3, w: float, h: float) -> void:
	var u := Vector3.UP.cross(n).normalized()
	p += n * 0.06
	var c := Color(1, 1, 1, 0)
	_flat("glass", [p - u * w, p + u * w, p + u * w + Vector3.UP * h * 0.68, p - u * w + Vector3.UP * h * 0.68], n, u, c, false)
	_flat("glass", [p - u * w + Vector3.UP * h * 0.68, p + u * w + Vector3.UP * h * 0.68, p + u * w * 0.12 + Vector3.UP * h, p - u * w * 0.12 + Vector3.UP * h], n, u, c, false)

# ───── ПОСТРОЙКИ ─────

func _tone() -> Color:
	var k := rng.randf_range(0.86, 1.06)
	return Color(minf(k, 1.0), minf(k * rng.randf_range(0.95, 1.0), 1.0), minf(k * rng.randf_range(0.9, 0.98), 1.0), 1.0)

func _ring_windows(o: Vector3, r: float, y: float, n: int, w: float, h: float, seg: int) -> void:
	for i in n:
		var j := roundi(float(i) * seg / n)
		var a := TAU * (j + 0.5) / seg
		var d := Vector3(cos(a), 0, sin(a))
		_window(o + d * r * cos(PI / seg) + Vector3.UP * y, d, w, h)

# круглая башня: чуть сужается, пояса, балкон, беседка с окнами и купол
func _round_tower(o: Vector3, r: float, h: float, seg: int) -> void:
	var c := _tone()
	var neck := h - r * 2.4
	_lathe("wall", o, [[r * 1.12, 0.0], [r, h * 0.3], [r * 0.94, neck - 1.2], [r * 1.3, neck], [r * 1.36, neck + 0.5], [r * 1.36, neck + 1.3], [r * 1.24, neck + 1.35], [r * 1.24, neck + 0.6], [r * 0.8, neck + 0.6], [r * 0.8, h - 0.6], [r * 1.02, h], [r * 0.9, h + 0.3]], seg, c)
	for y in [0.42, 0.68]:
		_ring_windows(o, r * 0.97, h * float(y), maxi(3, seg / 4), r * 0.14, r * 0.8, seg)
	_ring_windows(o, r * 0.8, neck + 0.9, seg / 2, r * 0.17, r * 1.25, seg)
	_onion(o + Vector3.UP * (h + 0.3), r * 0.92, r * 2.2, seg, _tone())

# квадратная башня уступами, наверху малый купол
func _step_tower(o: Vector3, r: float, h: float, turn: float) -> void:
	var c := _tone()
	var y := 0.0
	for q: Array in [[1.0, 0.62], [0.8, 0.86], [0.58, 1.0]]:
		var w := r * float(q[0])
		var y1 := h * float(q[1])
		_box(o, turn, Vector2(w, w), y, y1 - 0.9, c, false)
		_box(o, turn, Vector2(w + 0.35, w + 0.35), y1 - 0.9, y1, c)
		for i in 4:
			var a := turn + PI * 0.5 * i
			var n := Vector3(cos(a), 0, sin(a))
			var u := Vector3(-n.z, 0, n.x)
			for s in [-0.45, 0.45]:
				_window(o + n * w + u * w * float(s) + Vector3.UP * (y1 - r * 1.15), n, r * 0.12, r * 0.7)
		y = y1
	_onion(o + Vector3.UP * h, r * 0.52, r * 1.25, 10, _tone())

func _house(o: Vector3, turn: float, w: float, h: float) -> void:
	var c := _tone()
	var half := Vector2(w, w * rng.randf_range(0.7, 1.0))
	_box(o, turn, half, 0.0, h, c)
	_box(o, turn, half + Vector2(0.25, 0.25), h - 0.5, h + 0.5, c)
	for i in 4:
		var a := turn + PI * 0.5 * i
		var n := Vector3(cos(a), 0, sin(a))
		_window(o + n * (half.x if i % 2 == 0 else half.y) + Vector3.UP * h * 0.45, n, 0.6, 2.6)
	if rng.randf() < 0.45:
		_lathe("wall", o + Vector3.UP * (h + 0.5), [[w * 0.5, 0.0], [w * 0.5, 1.2]], 10, c)
		_onion(o + Vector3.UP * (h + 1.7), w * 0.48, w * 0.8, 10, _tone())

# мост на высоте y с аркой под ним
func _bridge(a: Vector3, b: Vector3, y: float) -> void:
	var c := _tone()
	var u := (b - a).normalized()
	var z := Vector3(-u.z, 0, u.x) * 1.3
	var len := a.distance_to(b)
	var n := 8
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var p0 := a + u * len * t0
		var p1 := a + u * len * t1
		var h0 := Vector3.UP * (y - 0.8 - 5.0 * pow(absf(t0 * 2.0 - 1.0), 2.2))
		var h1 := Vector3.UP * (y - 0.8 - 5.0 * pow(absf(t1 * 2.0 - 1.0), 2.2))
		var top := Vector3.UP * (y + 0.9)
		for s in [-1.0, 1.0]:
			var w: Vector3 = z * s
			_flat("wall", [p0 + w + h0, p1 + w + h1, p1 + w + top, p0 + w + top], w.normalized(), u, c)
		_flat("wall", [p0 - z + top, p1 - z + top, p1 + z + top, p0 + z + top], Vector3.UP, u, c)
		_flat("wall", [p0 - z + h0, p1 - z + h1, p1 + z + h1, p0 + z + h0], Vector3.DOWN, u, c)

func _city() -> void:
	# большой зал
	var c := _tone()
	var r := HALL_R
	_lathe("wall", Vector3.ZERO, [[r * 1.3, 0.0], [r * 1.3, 12.0], [r * 1.38, 13.0], [r * 1.38, 14.0], [r * 1.12, 14.2], [r * 1.12, HALL_H - 9.0], [r * 1.2, HALL_H - 8.0], [r * 1.2, HALL_H - 7.2], [r, HALL_H - 7.0], [r, HALL_H - 0.8], [r * 1.07, HALL_H], [r * 0.98, HALL_H + 0.4]], 28, c)
	_ring_windows(Vector3.ZERO, r * 1.3, 4.0, 14, 1.0, 6.0, 28)
	_ring_windows(Vector3.ZERO, r * 1.12, 17.0, 14, 0.8, 7.0, 28)
	_ring_windows(Vector3.ZERO, r, HALL_H - 6.2, 28, 0.6, 4.6, 28)
	_onion(Vector3.UP * (HALL_H + 0.4), r * 0.97, HALL_D, 28, Color(1, 1, 1))
	# четыре тонкие башни у зала
	var at: Array[Vector3] = []
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * i
		var p := Vector3(cos(a), 0, sin(a)) * 27.0
		_round_tower(p, 3.0, rng.randf_range(50.0, 56.0), 12)
		_bridge(Vector3(cos(a), 0, sin(a)) * r * 1.08, p - Vector3(cos(a), 0, sin(a)) * 2.6, 24.0)
		at.append(p)
	# кольцо башен
	var n := 9
	for i in n:
		var a := TAU * (i + rng.randf_range(-0.22, 0.22)) / n
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(38.0, 50.0)
		var h := rng.randf_range(30.0, 53.0) if i % 3 != 0 else rng.randf_range(47.0, 55.0)
		if i % 3 == 1:
			_step_tower(p, rng.randf_range(4.2, 5.6), h, a)
		else:
			_round_tower(p, rng.randf_range(3.2, 4.8), h, 14)
		at.append(p)
	# дома между ними
	for i in 90:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(24.0, 60.0)
		var w := rng.randf_range(3.5, 5.5)
		if at.all(func(q: Vector3) -> bool: return q.distance_to(p) > 10.0):
			_house(p, a + rng.randf_range(-0.3, 0.3), w, rng.randf_range(7.0, 19.0) * (1.0 - 0.35 * (p.length() - 24.0) / 36.0))
			at.append(p)
			if at.size() >= 40:
				break
	# городская стена
	var w := 12
	for i in w:
		var a0 := TAU * i / w
		var a1 := TAU * (i + 1) / w
		var p0 := Vector3(cos(a0), 0, sin(a0)) * 66.0
		var p1 := Vector3(cos(a1), 0, sin(a1)) * 66.0
		_box((p0 + p1) * 0.5, atan2(p1.z - p0.z, p1.x - p0.x), Vector2(p0.distance_to(p1) * 0.5, 1.4), 0.0, 11.0, _tone())
		if i % 2 == 0:
			_round_tower(p0, 3.4, 21.0, 12)

# радиус большого зала на высоте y над землёй города
static func hall_r(y: float) -> float:
	if y < HALL_H:
		return HALL_R * 1.07
	var t := (y - HALL_H - 0.4) / HALL_D
	for i in ONION.size() - 1:
		if t < float(ONION[i + 1][1]):
			var k := clampf(inverse_lerp(float(ONION[i][1]), float(ONION[i + 1][1]), t), 0.0, 1.0)
			return HALL_R * 0.97 * lerpf(float(ONION[i][0]), float(ONION[i + 1][0]), k)
	return 0.0

# ───── ВХОД ─────

const GATE_W := 4.6         # полуширина портала, высота, глубина прохода и сколько ещё уходит в купол
const GATE_H := 9.0
const GATE_IN := 7.0
const GATE_BACK := 5.0
const GATE_ARCH := 1.9      # полуширина арки
const RAMP := 6.0           # пологий спуск перед входом: длина и на сколько ниже его конец
const RAMP_LOW := 1.7

# портал перед большим куполом: z = 0 — вход, +z наружу, y = 0 — пол
static func gate() -> SandCityMesh:
	var m := SandCityMesh.new()
	var c := Color(1, 0.97, 0.93)
	var up := Vector3.UP
	var w := GATE_W
	var back := -GATE_IN - GATE_BACK
	# бока, крыша, лицо по сторонам от арки
	for s: float in [-1.0, 1.0]:
		m._flat("wall", [Vector3(w * s, -7, 0), Vector3(w * s, -7, back), Vector3(w * s, GATE_H, back), Vector3(w * s, GATE_H, 0)], Vector3(s, 0, 0), Vector3.FORWARD * s, c)
		m._flat("wall", [Vector3(GATE_ARCH * s, -7, 0), Vector3(w * s, -7, 0), Vector3(w * s, GATE_H, 0), Vector3(GATE_ARCH * s, GATE_H, 0)], Vector3.BACK, Vector3.RIGHT, c)
	m._flat("wall", [Vector3(-w, GATE_H, 0), Vector3(w, GATE_H, 0), Vector3(w, GATE_H, back), Vector3(-w, GATE_H, back)], up, Vector3.RIGHT, c)
	m._flat("wall", [Vector3(-GATE_ARCH, -7, 0), Vector3(GATE_ARCH, -7, 0), Vector3(GATE_ARCH, 0, 0), Vector3(-GATE_ARCH, 0, 0)], Vector3.BACK, Vector3.RIGHT, c)
	# карниз
	m._box(Vector3(0, 0, back * 0.5), 0.0, Vector2(w + 0.4, -back * 0.5 + 0.4), GATE_H - 0.2, GATE_H + 0.9, c)
	m._flat("wall", [Vector3(-w - 0.4, GATE_H - 0.2, 0.4), Vector3(w + 0.4, GATE_H - 0.2, 0.4), Vector3(w + 0.4, GATE_H - 0.2, -0.1), Vector3(-w - 0.4, GATE_H - 0.2, -0.1)], Vector3.DOWN, Vector3.RIGHT, c, false)
	# стрельчатая арка: точки от левой пяты до правой
	var arch: Array[Vector2] = [Vector2(-GATE_ARCH, 0.0)]
	for i in 11:
		var t := i / 10.0
		var x := lerpf(-GATE_ARCH, GATE_ARCH, t)
		var k := 1.0 - absf(x) / GATE_ARCH
		arch.append(Vector2(x, 3.3 + 2.4 * pow(k, 0.62)))
	arch.append(Vector2(GATE_ARCH, 0.0))
	for i in arch.size() - 1:
		var a := arch[i]
		var b := arch[i + 1]
		if i > 0 and i < arch.size() - 2:
			m._flat("wall", [Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(b.x, GATE_H, 0), Vector3(a.x, GATE_H, 0)], Vector3.BACK, Vector3.RIGHT, c)
		# бирюзовая кайма
		var na := (a - Vector2(0, 2.4)).normalized() if i > 1 else Vector2(-1, 0)
		var nb := (b - Vector2(0, 2.4)).normalized() if i < arch.size() - 3 else Vector2(1, 0)
		if i == 0:
			nb = Vector2(-1, 0)
		if i == arch.size() - 2:
			na = Vector2(1, 0)
		var a1 := a + na * 0.55
		var b1 := b + nb * 0.55
		m._flat("dome", [Vector3(a.x, a.y, 0.14), Vector3(b.x, b.y, 0.14), Vector3(b1.x, b1.y, 0.14), Vector3(a1.x, a1.y, 0.14)], Vector3.BACK, Vector3.RIGHT, Color.WHITE, false)
		# проход: чем глубже, тем темнее
		var inn := (Vector2(0, 2.4) - (a + b) * 0.5).normalized()
		for z in 5:
			var z0 := -GATE_IN * z / 5.0
			var z1 := -GATE_IN * (z + 1) / 5.0
			var dk := Color(0.9, 0.86, 0.8, maxf(0.02, 0.7 - z * 0.2))
			m._flat("wall", [Vector3(a.x, a.y, z0), Vector3(a.x, a.y, z1), Vector3(b.x, b.y, z1), Vector3(b.x, b.y, z0)], Vector3(inn.x, inn.y, 0), Vector3.FORWARD, dk)
			if i == 0:
				m._flat("wall", [Vector3(-GATE_ARCH, 0, z0), Vector3(GATE_ARCH, 0, z0), Vector3(GATE_ARCH, 0, z1), Vector3(-GATE_ARCH, 0, z1)], up, Vector3.RIGHT, dk)
	m._flat("wall", [Vector3(-GATE_ARCH, 0, -GATE_IN), Vector3(GATE_ARCH, 0, -GATE_IN), Vector3(GATE_ARCH, 6, -GATE_IN), Vector3(-GATE_ARCH, 6, -GATE_IN)], Vector3.BACK, Vector3.RIGHT, Color(0.1, 0.1, 0.1, 0.0))
	# спуск к песку
	var rw := GATE_ARCH + 0.9
	m._flat("wall", [Vector3(-rw, 0, 0), Vector3(rw, 0, 0), Vector3(rw, -RAMP_LOW, RAMP), Vector3(-rw, -RAMP_LOW, RAMP)], Vector3(0, RAMP, RAMP_LOW).normalized(), Vector3.RIGHT, c)
	for s: float in [-1.0, 1.0]:
		m._flat("wall", [Vector3(rw * s, -7, 0), Vector3(rw * s, -7, RAMP), Vector3(rw * s, -RAMP_LOW, RAMP), Vector3(rw * s, 0, 0)], Vector3(s, 0, 0), Vector3.FORWARD * s, c)
		# узкие окна и башенки с куполами по углам
		m._window(Vector3(3.55 * s, 2.6, 0), Vector3.BACK, 0.32, 3.4)
		m._lathe("wall", Vector3(w * s, 0, 0), [[1.25, -7.0], [1.15, GATE_H + 0.6], [1.4, GATE_H + 1.2], [1.4, GATE_H + 1.7], [0.95, GATE_H + 1.8], [0.95, GATE_H + 3.4], [1.15, GATE_H + 3.7]], 12, c)
		m._ring_windows(Vector3(w * s, 0, 0), 0.95, GATE_H + 1.9, 6, 0.2, 1.3, 12)
		m._onion(Vector3(w * s, GATE_H + 3.7, 0), 1.1, 2.4, 12, Color.WHITE)
	return m

# ───── ГОТОВЫЕ СЕТКИ ─────

# всё одной сеткой: для миража. Цвет — в вершинах, a = 0 — окно
func one_mesh(stone: Color, roof: Color) -> ArrayMesh:
	var b := CastleMesh.Buf.new()
	for k: String in bufs:
		var q: CastleMesh.Buf = bufs[k]
		var at := b.v.size()
		b.v.append_array(q.v)
		b.n.append_array(q.n)
		var t := {"wall": stone, "dome": roof}.get(k, Color.WHITE) as Color
		for c in q.c:
			b.c.append(Color(c.r * t.r, c.g * t.g, c.b * t.b, c.a))
		for i in q.ix:
			b.ix.append(at + i)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = b.v
	a[Mesh.ARRAY_NORMAL] = b.n
	a[Mesh.ARRAY_COLOR] = b.c
	a[Mesh.ARRAY_INDEX] = b.ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

# только то, что торчит из песка: ниже y — не нужно ни глазу, ни ногам
func cut_below(y: float) -> void:
	for k: String in bufs:
		var b: CastleMesh.Buf = bufs[k]
		var ix := PackedInt32Array()
		for i in range(0, b.ix.size(), 3):
			if maxf(b.v[b.ix[i]].y, maxf(b.v[b.ix[i + 1]].y, b.v[b.ix[i + 2]].y)) > y:
				ix.append_array([b.ix[i], b.ix[i + 1], b.ix[i + 2]])
		b.ix = ix
	var h := PackedVector3Array()
	for i in range(0, hard.size(), 3):
		if maxf(hard[i].y, maxf(hard[i + 1].y, hard[i + 2].y)) > y:
			h.append_array([hard[i], hard[i + 1], hard[i + 2]])
	hard = h
