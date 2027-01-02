class_name RavineMesh
extends RefCounted
## ФОРМА РАСЩЕЛИНЫ (scripts/dungeon/12z9o_ravine.gd): стены из каменных глыб в три яруса, уступы с одного конца, плиты на дне.
## Оси: x — вдоль, z — поперёк, середина в нуле; y — как в мире. Стены чуть наклонены наружу и нигде не нависают:
## верёвка и руки держатся за настоящий камень.

const LEDGE := 2.7          # длина уступа, м
const BACK := 1.3           # на столько за лицом стены кончается вырытая земля, м

var half := 15.0
var wide := 2.3
var deep := 11.0
var top := 0.0              # край у верхнего уступа
var steps := 4              # сколько раз подтянуться снизу доверху
var rise := 2.75
var ph := 0.0
var ground: Callable        # (x, z) в осях расщелины → высота земли
var o := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "e": PackedVector2Array()}
var s := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "e": PackedVector2Array()}
var wall: StaticBody3D
var base: StaticBody3D
var stone := Color.GRAY
var rng := RandomNumberGenerator.new()

func setup(d: RavineDef, sd: int) -> void:
	half = d.length * 0.5
	wide = d.width * 0.5
	deep = d.depth
	steps = maxi(2, ceili(deep / d.step))
	rise = deep / float(steps)
	stone = d.stone
	rng.seed = sd
	ph = rng.randf() * TAU

func mid(x: float) -> float:
	return 1.1 * sin(x * 0.21 + ph) * smoothstep(-half, -half + 9.0, x)

# полуширина: уступы ровные, дальше трещина дышит, в конце зал
func hw(x: float) -> float:
	var w := wide * (1.0 + 0.10 * sin(x * 0.55 + ph * 2.0)) + 1.3 * smoothstep(half - 11.0, half - 6.0, x)
	var e := (x - (half - 3.4)) / 3.4
	return w * sqrt(maxf(0.0, 1.0 - e * e)) if e > 0.0 else w

# последний уступ кончается здесь
func ledges_end() -> float:
	return -half + LEDGE * float(steps - 1)

# высота дна трещины на расстоянии x; back — отступ от края уступа
func floor_y(x: float, back := 0.0) -> float:
	return top - rise * float(clampi(floori((x + half + back) / LEDGE) + 1, 1, steps))

# точка внутри трещины, с запасом grow наружу
func inside(x: float, z: float, grow := 0.0) -> bool:
	if x < -half - grow or x > half + grow:
		return false
	if x > half - 3.4:      # круглый конец: запас во все стороны одинаковый
		var c := Vector2(half - 3.4, mid(half - 3.4))
		var r := Vector2(3.4 + grow, hw(half - 3.4) + grow)
		return ((Vector2(x, z) - c) / r).length() < 1.0
	return absf(z - mid(x)) < hw(x) + grow

func build() -> void:
	_walls()
	_ledges()
	_floor()
	_back()

# ───── ГЛЫБЫ ─────

func _add(to: Dictionary, pl: Array[Plane], body: StaticBody3D, moss := 1.0, tone := Vector2(0.9, 1.08)) -> void:
	var faces := AnimeRock._faces(pl)
	if faces.size() < 4:
		return
	var k := rng.randf_range(tone.x, tone.y)
	AnimeRock._bevel(to, pl, faces, 0.15, rng, Color(stone.r * k, stone.g * k, stone.b * k), moss)
	if body == null:
		return
	var pts := {}
	for i: int in faces:
		for e: Array in faces[i]:
			pts[(e[0] as Vector3).snapped(Vector3.ONE * 0.01)] = true
	var sh := ConvexPolygonShape3D.new()
	sh.points = PackedVector3Array(pts.keys())
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)

# край трещины: [точка, наружу] через step метров, обходом вокруг
func _rim(step: float) -> Array:
	var line := PackedVector2Array()
	var x := -half
	while x <= half - 0.01:
		line.append(Vector2(x, mid(x) + hw(x)))
		x += 0.2 if x < half - 3.6 else 0.05
	line.append(Vector2(half, mid(half)))
	for i in range(line.size() - 2, -1, -1):
		line.append(Vector2(line[i].x, 2.0 * mid(line[i].x) - line[i].y))
	var all := 0.0
	for i in line.size() - 1:
		all += line[i].distance_to(line[i + 1])
	var n := roundi(all / step)
	var out: Array = []
	var run := 0.0
	var k := 0
	for i in line.size() - 1:
		var l := line[i].distance_to(line[i + 1])
		while k < n and run + l >= (float(k) + 0.5) * all / float(n):
			var t := (line[i + 1] - line[i]).normalized()
			out.append([line[i].lerp(line[i + 1], ((float(k) + 0.5) * all / float(n) - run) / maxf(l, 0.001)), Vector2(-t.y, t.x)])
			k += 1
		run += l
	return out

func _walls() -> void:
	for e: Array in _rim(2.3):
		_stack(e[0], e[1], [rng.randf_range(0.34, 0.42), rng.randf_range(0.66, 0.76)])
	# стена над верхним уступом: одна высота, без полок — по ней выбираются наверх
	var n := maxi(3, roundi(hw(-half) * 2.0 / 2.0))
	for i in n + 1:
		_stack(Vector2(-half, mid(-half) + hw(-half) * lerpf(-1.0, 1.0, float(i) / float(n))), Vector2(-1, 0), [])
	for z: float in [-1.0, 1.0]:      # углы
		_stack(Vector2(-half + 0.3, z * (hw(-half) + 0.2)), Vector2(-1, z).normalized(), [])

# столб глыб в точке края: нижние чуть выступают внутрь. cuts — где делится по высоте, доли глубины
func _stack(p: Vector2, out: Vector2, cuts: Array) -> void:
	var at := p + out * (BACK + 0.4)
	var h: float = ground.call(at.x, at.y)
	var gx: float = (ground.call(at.x + 1.0, at.y) as float) - (ground.call(at.x - 1.0, at.y) as float)
	var gz: float = (ground.call(at.x, at.y + 1.0) as float) - (ground.call(at.x, at.y - 1.0) as float)
	var up := Vector3(-gx * 0.5, 1.0, -gz * 0.5).normalized()
	var low := top - deep - 0.9
	var ys: Array = [h + rng.randf_range(-0.06, 0.10)]
	for c: float in cuts:
		ys.append(top - deep * c + rng.randf_range(-0.25, 0.25))
	for i in ys.size():
		var y1: float = ys[i]
		var y0: float = low if i == ys.size() - 1 else float(ys[i + 1]) - 0.5
		var r := rng.randf_range(1.75, 2.1)
		var face := p - out * (0.16 * float(i) + rng.randf_range(-0.06, 0.10))      # где лицо глыбы
		var c := face + out * r
		var pl: Array[Plane] = []
		var spin := rng.randf_range(-0.16, 0.16)
		for a: float in [0.0, 0.95, -0.95, 1.9, -1.9, PI]:
			var v2 := (-out).rotated(a + (spin if a == 0.0 else rng.randf_range(-0.12, 0.12)))
			var v := Vector3(v2.x, rng.randf_range(0.01, 0.05), v2.y).normalized()
			var far := r if a == 0.0 else r * rng.randf_range(0.92, 1.0)
			pl.append(Plane(v, v.dot(Vector3(c.x, y1, c.y)) + far))
		for j in 2:      # сколы по лицу, не у края: за край берутся руками
			var v2 := (-out).rotated(rng.randf_range(-0.7, 0.7))
			var v := Vector3(v2.x, rng.randf_range(-0.30, 0.22), v2.y).normalized()
			pl.append(Plane(v, v.dot(Vector3(c.x, lerpf(y0, y1, rng.randf_range(0.25, 0.65)), c.y)) + r * rng.randf_range(0.90, 0.97)))
		var n := up if i == 0 else Vector3(rng.randf_range(-0.08, 0.08), 1.0, rng.randf_range(-0.08, 0.08)).normalized()
		pl.append(Plane(n, n.dot(Vector3(at.x if i == 0 else c.x, y1, at.y if i == 0 else c.y))))
		pl.append(Plane(Vector3.DOWN, -y0))
		_add(o, pl, wall, 0.55)

func _ledges() -> void:
	for k in steps - 1:
		var x1 := -half + LEDGE * float(k + 1)
		var y := top - rise * float(k + 1)
		var w := hw(x1) + 0.9
		var n := 3
		for i in n:
			var z0 := mid(x1) + lerpf(-w, w, float(i) / float(n)) - 0.25
			var z1 := mid(x1) + lerpf(-w, w, float(i + 1) / float(n)) + 0.25
			var x := x1 + rng.randf_range(-0.22, 0.22)
			var c := Vector3((x1 + x) * 0.5 - LEDGE * 0.5, y, (z0 + z1) * 0.5)
			var pl: Array[Plane] = []
			for v: Vector3 in [Vector3(1, rng.randf_range(0.01, 0.05), rng.randf_range(-0.10, 0.10)), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				var q := v.normalized()
				var to := Vector3(x, y, c.z) if v.x > 0.5 else Vector3(x1 - LEDGE - 0.6, y, c.z) if v.x < -0.5 else Vector3(c.x, y, z1 if v.z > 0.5 else z0)
				pl.append(Plane(q, q.dot(to)))
			for z: float in [z0, z1]:      # углы лица сбиты
				var q := Vector3(1, rng.randf_range(0.0, 0.06), 0.9 * signf(z - c.z)).normalized()
				pl.append(Plane(q, q.dot(Vector3(x, y, z)) - rng.randf_range(0.15, 0.35)))
			pl.append(Plane(Vector3.UP, y + rng.randf_range(-0.03, 0.05)))
			pl.append(Plane(Vector3.DOWN, -(top - deep - 0.8)))
			_add(o, pl, base, 0.8)

# за щелями между глыбами — тот же камень, а не трава и не небо
func _back() -> void:
	var c := Color(stone.r * 0.7, stone.g * 0.7, stone.b * 0.7, 0.0)
	var lo := top - deep - 0.7
	var rim := _rim(0.8)
	rim.append([Vector2(-half, mid(-half) - hw(-half)), Vector2(-1, -1).normalized()])
	rim.append([Vector2(-half, mid(-half) + hw(-half)), Vector2(-1, 1).normalized()])
	for i in rim.size():
		var e: Array = rim[i]
		var f: Array = rim[(i + 1) % rim.size()]
		var p: Vector2 = (e[0] as Vector2) + (e[1] as Vector2) * 0.6
		var q: Vector2 = (f[0] as Vector2) + (f[1] as Vector2) * 0.6
		var n := -Vector3((e[1] as Vector2).x, 0, (e[1] as Vector2).y)
		var a := Vector3(p.x, lo, p.y)
		var b := Vector3(q.x, lo, q.y)
		var a1 := Vector3(p.x, minf(top, ground.call(p.x, p.y)) - 0.3, p.y)
		var b1 := Vector3(q.x, minf(top, ground.call(q.x, q.y)) - 0.3, q.y)
		AnimeRock._tri(o, a, b, b1, n, n, n, c, c, c, 0, 0, 0)
		AnimeRock._tri(o, a, b1, a1, n, n, n, c, c, c, 0, 0, 0)
	for x in range(floori(ledges_end()) - 1, ceili(half) + 1):
		var w := hw(minf(float(x), half - 3.4)) + 1.2
		var z := mid(float(x))
		var p := [Vector3(x, top - deep - 0.10, z - w), Vector3(x + 1, top - deep - 0.10, z - w), Vector3(x + 1, top - deep - 0.10, z + w), Vector3(x, top - deep - 0.10, z + w)]
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			AnimeRock._tri(o, p[t[0]], p[t[1]], p[t[2]], Vector3.UP, Vector3.UP, Vector3.UP, c, c, c, 0, 0, 0)

func _floor() -> void:
	var y := top - deep
	var bx := BoxShape3D.new()      # ходят по ровному, земля под плитами ниже
	bx.size = Vector3(half * 2.0 + 2.0, 1.0, 16.0)
	var cs := CollisionShape3D.new()
	cs.shape = bx
	cs.position = Vector3(0, y - 0.5, 0)
	base.add_child(cs)
	var x := ledges_end() - 0.6
	while x < half + 1.0:
		var z := mid(x) - hw(minf(x, half - 3.4)) - 0.4
		while z < mid(x) + hw(minf(x, half - 3.4)) + 1.2:
			if inside(x, z, 1.0):
				_chunk(o, Vector3(x + rng.randf_range(-0.4, 0.4), y + rng.randf_range(-0.03, 0.06), z + rng.randf_range(-0.4, 0.4)), rng.randf_range(1.5, 1.9), 0.9, null, 0.35)
			z += 2.1
		x += 2.1
	for e: Array in _rim(3.1):      # осыпь под стенами
		var p: Vector2 = (e[0] as Vector2) - (e[1] as Vector2) * rng.randf_range(0.2, 0.6)
		if p.x < ledges_end() + 0.8 or rng.randf() < 0.35:
			continue
		var r := rng.randf_range(0.28, 0.62)
		_chunk(o, Vector3(p.x, y + r * rng.randf_range(0.8, 1.3), p.y), r, r * 2.5, wall if r > 0.45 else null, 0.7, 0.35)

# невысокий камень с ровным верхом
func _chunk(to: Dictionary, at: Vector3, r: float, h: float, body: StaticBody3D, moss: float, lean := 0.05) -> void:
	var pl: Array[Plane] = []
	var spin := rng.randf() * TAU
	for i in 6:
		var a := spin + TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / 6.0
		var v := Vector3(cos(a), rng.randf_range(0.0, lean * 2.0), sin(a)).normalized()
		pl.append(Plane(v, v.dot(at) + r * rng.randf_range(0.88, 1.0)))
	var n := Vector3(rng.randf_range(-lean, lean), 1, rng.randf_range(-lean, lean)).normalized()
	pl.append(Plane(n, n.dot(at)))
	pl.append(Plane(Vector3.DOWN, -(at.y - h)))
	_add(to, pl, body, moss)

# стоячие плиты у дальнего конца: тупые, широкие, чуть склонились друг к другу
func slabs() -> void:
	for a: Array in [[Vector2(half + 3.0, -1.9), 5.6, 1.5, 0.15], [Vector2(half + 2.4, 2.2), 4.1, 1.25, -0.35], [Vector2(half - 0.4, 6.0), 2.9, 1.1, -1.0]]:
		var p: Vector2 = a[0] + Vector2(0, mid(half - 3.4))
		var h: float = a[1]
		var w: float = a[2]
		var y: float = ground.call(p.x, p.y)
		var bs := Basis(Vector3.UP, float(a[3])) * Basis(Vector3.BACK, 0.13)      # кренится к трещине
		var pl: Array[Plane] = []
		for f: Array in [[Vector3(1, 0.05, 0.12), 0.55], [Vector3(-1, 0.03, 0.10), 0.55], [Vector3(-0.8, 0.02, -0.75), w * 0.80], [Vector3(0.8, 0.06, -0.6), w * 0.85],
				[Vector3(0, rng.randf_range(0.06, 0.12), 1), w], [Vector3(0, rng.randf_range(0.03, 0.09), -1), w], [Vector3(0.1, 1, rng.randf_range(-0.28, 0.28)), 0.0], [Vector3(0, 0.75, 0.8), 0.45], [Vector3(0, -1, 0), h + 1.2]]:
			var q := bs * (f[0] as Vector3).normalized()
			pl.append(Plane(q, q.dot(Vector3(p.x, y, p.y) + bs * Vector3(0, h, 0)) + float(f[1]) * (1.0 if f[1] != 0.55 else rng.randf_range(0.9, 1.2))))
		_add(s, pl, wall, 0.9, Vector2(0.98, 1.08))

static func mesh(d: Dictionary, cap: Color, mat: Material) -> ArrayMesh:
	return AnimeRock._done(d, [Color.BLACK, Color.GRAY, Color.GRAY, cap], mat)
