class_name DeadTowerMesh
extends RefCounted
## Формы заброшенной вышки: опора, контейнер, забор, столб, провод и мох на них. Ставит scripts/dungeon/12z2c_dead_tower.gd, красит shaders/old_yard.gdshader.

const TOP := 30.0
const EYE := Vector3(0, 11.6, -3.7)     # где висит прожектор
const STEPS := [0.0, 4.4, 8.4, 11.8, 14.8, 17.5, 20.0, 22.4, 24.8, 27.2, 29.4]
const ARMS := [[20.0, 5.6], [24.8, 7.2], [27.2, 4.6]]   # высота, вылет
const BOX := Vector3(2.44, 2.6, 6.06)
const PANEL := 3.0
const FENCE_H := 2.6
const V := 0.17
enum { NO, MOSS, MOSS2, MOSS3, PETAL, PETAL2 }

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()

## брусок: середина и поворот xf, размер size. rust — сколько ржавчины (0 — ни ржавчины, ни мха), glow — свет ночью
func box(xf: Transform3D, size: Vector3, col: Color, rust := 0.45, glow := 0.0, u0 := 0.0, u1 := 0.0) -> void:
	var s := size * 0.5
	var c := Color(col.r, col.g, col.b, rust)
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			a[(ax + 1) % 3] = 1.0
			b[(ax + 2) % 3] = sg
			var p := [n - a - b, n + a - b, n + a + b, n - a + b]
			for i: int in [0, 2, 1, 0, 3, 2]:
				_v.append(xf * ((p[i] as Vector3) * s))
				_n.append((xf.basis * n).normalized())
				_c.append(c)
				_u.append(Vector2(glow, u0 if (p[i] as Vector3).z > 0.0 else u1))

## прут от a к b
func bar(a: Vector3, b: Vector3, t: float, col: Color, rust := 0.45, glow := 0.0, u0 := 0.0, u1 := 0.0) -> void:
	var d := b - a
	if d.length() < 0.001:
		return
	box(Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT), (a + b) * 0.5), Vector3(t, t, d.length()), col, rust, glow, u0, u1)

func done() -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_TEX_UV] = _u
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func half(y: float) -> float:
	var ys := [-3.0, 0.0, 8.4, 14.8, 20.0, 30.0]
	var ws := [4.9, 4.2, 2.75, 1.75, 1.15, 0.55]
	for i in 5:
		if y <= ys[i + 1]:
			return lerpf(ws[i], ws[i + 1], (y - ys[i]) / (ys[i + 1] - ys[i]))
	return ws[5]

static func corner(i: int, y: float) -> Vector3:
	var w := half(y)
	return Vector3([-w, w, w, -w][i], y, [-w, -w, w, w][i])

## конец траверсы. Нижняя левая сломана и висит
static func tip(arm: int, side: float) -> Vector3:
	var a: Array = ARMS[arm]
	if arm == 0 and side < 0.0:
		return Vector3(-2.7, float(a[0]) - 4.3, 0.3)
	return Vector3(side * float(a[1]), float(a[0]) + 0.25, 0)

## k — во сколько раз толще прутья: вторая вышка, для дали
static func pylon(col: Color, rusty: float, k := 1.0) -> ArrayMesh:
	var m := DeadTowerMesh.new()
	var dark := col.darkened(0.25)
	for i in 4:
		m.bar(corner(i, -3.0), corner(i, 0.0), 0.34 * k, dark, rusty)
		if k == 1.0:
			m.box(Transform3D(Basis(), corner(i, 0.0) + Vector3(0, -0.55, 0)), Vector3(1.3, 1.9, 1.3), Color(0.5, 0.5, 0.47), 0.12)
		var j := (i + 1) % 4
		for s in STEPS.size() - 1:
			var y0: float = STEPS[s]
			var y1: float = STEPS[s + 1]
			m.bar(corner(i, y0), corner(i, y1), lerpf(0.3, 0.17, y0 / TOP) * k, col, rusty)
			# кое-где раскосов уже нет
			if posmod(hash([i, s, 3]), 9) > 0:
				m.bar(corner(i, y0), corner(j, y1), 0.12 * k, col, rusty + 0.12)
			if posmod(hash([i, s, 8]), 9) > 0 and k == 1.0 or k > 1.0 and s % 2 == 0:
				m.bar(corner(j, y0), corner(i, y1), 0.12 * k, col, rusty + 0.12)
			m.bar(corner(i, y1), corner(j, y1), 0.14 * k, dark, rusty)
	m.bar(Vector3(0, 29.0, 0), Vector3(0, TOP + 1.6, 0), 0.12 * k, dark, rusty)
	for a in ARMS.size():
		for side: float in [-1.0, 1.0]:
			var y: float = ARMS[a][0]
			var t := tip(a, side)
			var broken: bool = a == 0 and side < 0.0
			for z: float in [-1.0, 1.0]:
				var w := half(y)
				var root := Vector3(side * w, y, z * w)
				m.bar(root, t, 0.15 * k, col, rusty)
				if not broken:
					var up := Vector3(side * half(y + 1.7), y + 1.7, z * half(y + 1.7))
					m.bar(up, t, 0.12 * k, col, rusty)
					if k == 1.0:
						for q: float in [0.3, 0.6]:
							m.bar(root.lerp(t, q), up.lerp(t, q), 0.08, dark, rusty)
							m.bar(root.lerp(t, q), up.lerp(t, q - 0.3), 0.08, dark, rusty)
			if k == 1.0 and not broken:   # изоляторы
				for q in 6:
					m.box(Transform3D(Basis(), t + Vector3(0, -0.25 - 0.2 * q, 0)), Vector3(0.34, 0.1, 0.34), Color(0.36, 0.5, 0.46), 0.05, 0.25)
				m.bar(t, t + Vector3(0, -1.4, 0), 0.07, dark, rusty)
			# сигнальные огни
			m.box(Transform3D(Basis(), t + Vector3(0, 0.25, 0)), Vector3.ONE * 0.3 * (1.0 if k == 1.0 else 2.6), Color(0.3, 0.1, 0.09), 0.0, 3.0)
	m.box(Transform3D(Basis(), Vector3(0, TOP + 1.7, 0)), Vector3.ONE * 0.5 * (1.0 if k == 1.0 else 3.0), Color(0.3, 0.1, 0.09), 0.0, 4.0)
	if k > 1.0:
		m.box(Transform3D(Basis(), EYE), Vector3.ONE * 2.2, dark, rusty, 2.5)
		return m.done()
	# кронштейн прожектора и щиток у ноги
	for x: float in [-1.0, 1.0]:
		m.bar(Vector3(x * 1.2, 11.8, -half(11.8)), EYE + Vector3(x * 0.5, 1.35, 0.3), 0.14, dark, rusty)
		m.bar(Vector3(x * 1.2, 14.8, -half(14.8)), EYE + Vector3(x * 0.5, 1.35, 0.3), 0.1, dark, rusty)
	m.box(Transform3D(Basis(), EYE + Vector3(0, 1.35, 0.3)), Vector3(1.4, 0.14, 1.0), dark, rusty)
	var leg := corner(1, 1.3)
	m.box(Transform3D(Basis(), leg + Vector3(-0.1, 0.1, -0.35)), Vector3(0.9, 1.3, 0.4), Color(0.45, 0.47, 0.4), rusty)
	m.box(Transform3D(Basis(), leg + Vector3(-0.1, 0.35, -0.58)), Vector3(0.36, 0.24, 0.06), Color(0.2, 0.08, 0.07), 0.0, 1.6)
	for i in 14:   # скобы лестницы
		m.bar(corner(2, 1.0 + i * 0.75) + Vector3(-0.45, 0, 0.1), corner(2, 1.0 + i * 0.75) + Vector3(0.05, 0, 0.1), 0.06, dark, rusty + 0.1)
	return m.done()

## корпус прожектора: смотрит в -Z
static func lamp(col: Color, rusty: float) -> ArrayMesh:
	var m := DeadTowerMesh.new()
	for i in 8:   # гранёная труба
		var a := TAU * i / 8.0 + PI / 8.0
		var b := Basis(Vector3.BACK, a)
		m.box(Transform3D(b, b * Vector3(0, 1.08, 0.05)), Vector3(0.96, 0.14, 1.9), col, rusty)
	m.box(Transform3D(Basis(), Vector3(0, 0, 0.95)), Vector3(1.9, 1.9, 0.2), col.darkened(0.3), rusty)
	m.box(Transform3D(Basis(), Vector3(0, 0, 0.1)), Vector3(1.9, 1.9, 0.12), Color(0.12, 0.14, 0.14), 0.0)
	m.box(Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 1.2, -1.05)), Vector3(1.7, 0.1, 0.7), col.darkened(0.15), rusty)
	return m.done()

static func grid(hw: float, high: float) -> VoxGrid:   # клетки ровно по сетке шейдера: чётная ширина
	var g := VoxGrid.new()
	g.setup(hw, high, V * 5.0, V)
	if g.w % 2 == 1:
		g.setup(hw + V * 0.5, high, V * 5.0, V)
	return g

## глазное яблоко из кубиков: белок, радужка светится, зрачок чёрный
static func eyeball() -> VoxGrid:
	var g := grid(1.1, 1.1)
	g.setup(1.1, 1.1, 1.19, V)
	if g.w % 2 == 1:
		g.setup(1.2, 1.1, 1.19, V)
	g.blob(Vector3.ZERO, Vector3.ONE * 0.98, 1)
	for q in g.fill:
		var p := g.pos(q % g.w, q / (g.w * g.w), (q / g.w) % g.w)
		var r := Vector2(p.x, p.y).length()
		if p.z < 0.0:
			g.g[q] = 4 if r < 0.27 else (3 if r < 0.53 else (2 if r < 0.68 else 1))
	return g

## контейнер: дверь отдельно (door). open — передняя сторона пустая, внутри видно темноту
static func container(col: Color, rusty: float, open: bool) -> ArrayMesh:
	var m := DeadTowerMesh.new()
	var w := BOX.x * 0.5
	var h := BOX.y
	var l := BOX.z * 0.5
	var dark := col.darkened(0.3)
	m.box(Transform3D(Basis(), Vector3(0, 0.08, 0)), Vector3(BOX.x - 0.1, 0.16, BOX.z - 0.1), dark, rusty)
	m.box(Transform3D(Basis(), Vector3(0, h - 0.07, 0)), Vector3(BOX.x - 0.06, 0.1, BOX.z - 0.06), col, rusty)
	m.box(Transform3D(Basis(), Vector3(0, h * 0.5, l - 0.07)), Vector3(BOX.x - 0.1, h - 0.1, 0.08), col, rusty)
	for s: float in [-1.0, 1.0]:
		m.box(Transform3D(Basis(), Vector3(s * (w - 0.1), h * 0.5, 0)), Vector3(0.06, h - 0.2, BOX.z - 0.1), col.darkened(0.12), rusty)
		for i in 15:   # гофра
			m.box(Transform3D(Basis(), Vector3(s * (w - 0.055), h * 0.5, -l + 0.42 + i * 0.373)), Vector3(0.07, h - 0.34, 0.19), col, rusty)
		for z: float in [-1.0, 1.0]:
			m.box(Transform3D(Basis(), Vector3(s * (w - 0.08), h * 0.5, z * (l - 0.08))), Vector3(0.18, h, 0.18), dark, rusty)
		for y: float in [0.09, h - 0.09]:
			m.box(Transform3D(Basis(), Vector3(s * (w - 0.06), y, 0)), Vector3(0.15, 0.18, BOX.z), dark, rusty)
	for z: float in [-1.0, 1.0]:
		for y: float in [0.09, h - 0.09]:
			m.box(Transform3D(Basis(), Vector3(0, y, z * (l - 0.06))), Vector3(BOX.x, 0.18, 0.15), dark, rusty)
	if open:   # внутри чернота
		m.box(Transform3D(Basis(), Vector3(0, h * 0.5, -l + 1.5)), Vector3(BOX.x - 0.3, h - 0.3, 0.05), Color(0.015, 0.012, 0.015), 0.0)
	return m.done()

## створка: петля в начале координат, полотно уходит в сторону side
static func door(col: Color, rusty: float, side: float) -> ArrayMesh:
	var m := DeadTowerMesh.new()
	var w := BOX.x * 0.5 - 0.12
	m.box(Transform3D(Basis(), Vector3(side * w * 0.5, BOX.y * 0.5, 0)), Vector3(w - 0.03, BOX.y - 0.36, 0.08), col.lightened(0.04), rusty)
	for x: float in [0.35, 0.75]:
		m.bar(Vector3(side * w * x, 0.2, -0.07), Vector3(side * w * x, BOX.y - 0.2, -0.07), 0.06, col.darkened(0.35), rusty + 0.1)
	m.box(Transform3D(Basis(), Vector3(side * w * 0.55, 1.15, -0.1)), Vector3(0.5, 0.07, 0.06), col.darkened(0.4), rusty)
	return m.done()

## чьи-то глаза в темноте контейнера
static func stares() -> ArrayMesh:
	var m := DeadTowerMesh.new()
	for e: Array in [[-0.45, 1.75, 0.13], [0.4, 1.25, 0.1], [-0.15, 0.7, 0.08], [0.62, 2.0, 0.07]]:
		for s: float in [-1.0, 1.0]:
			m.box(Transform3D(Basis(), Vector3(float(e[0]) + s * float(e[2]) * 1.35, e[1], -BOX.z * 0.5 + 1.42)), Vector3(e[2], float(e[2]) * 1.5, 0.04), Color.BLACK, 0.0, 2.2)
	return m.done()

static func post(col: Color, rusty: float) -> ArrayMesh:   # столбы и верхняя труба одного пролёта забора
	var m := DeadTowerMesh.new()
	for x: float in [0.0, PANEL]:
		m.bar(Vector3(x, -0.8, 0), Vector3(x, FENCE_H + 0.1, 0), 0.1, col, rusty)
	m.bar(Vector3(0, FENCE_H, 0), Vector3(PANEL, FENCE_H, 0), 0.06, col, rusty)
	return m.done()

static func net() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in [0, 1, 2, 0, 2, 3]:
		var p := [Vector3(0, 0.02, 0), Vector3(PANEL, 0.02, 0), Vector3(PANEL, FENCE_H, 0), Vector3(0, FENCE_H, 0)][i] as Vector3
		st.set_uv(Vector2(p.x, p.y))
		st.set_normal(Vector3.BACK)
		st.add_vertex(p)
	return st.commit()

static func pole(_col: Color) -> ArrayMesh:   # деревянный столб с перекладиной
	var m := DeadTowerMesh.new()
	var wood := Color(0.36, 0.3, 0.24)
	m.bar(Vector3(0, -1.2, 0), Vector3(0, 8.6, 0), 0.32, wood, 0.06)
	m.bar(Vector3(-1.5, 7.9, 0), Vector3(1.5, 7.9, 0), 0.2, wood.darkened(0.12), 0.06)
	m.bar(Vector3(-0.9, 7.9, 0), Vector3(0, 6.9, 0), 0.1, wood.darkened(0.2), 0.06)
	for x: float in [-1.35, 1.35]:
		m.box(Transform3D(Basis(), Vector3(x, 8.15, 0)), Vector3(0.18, 0.3, 0.18), Color(0.36, 0.5, 0.46), 0.05, 0.3)
	return m.done()

## провод провисает на sag м; from — сколько метров до вышки
func wire(a: Vector3, b: Vector3, sag: float, from := 0.0) -> float:
	var n := 14
	var was := a
	var ln := from
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var d := was.distance_to(p)
		bar(was, p, 0.075, Color(0.13, 0.13, 0.13), 0.02, 1.0, ln, ln + d)
		ln += d
		was = p
	return ln

# ───── МОХ ─────

static func _tuft(g: VoxGrid, c: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var a := g.cell(c - Vector3.ONE * r)
	var b := g.cell(c + Vector3.ONE * r)
	for iy in range(a.y, b.y + 1):
		for iz in range(a.z, b.z + 1):
			for ix in range(a.x, b.x + 1):
				var p := (g.pos(ix, iy, iz) - c) / Vector3(r, r * 0.6, r)
				if p.length() < 0.65 + 0.4 * rng.randf():
					g.vset(ix, iy, iz, _leaf(rng), false)

static func _leaf(rng: RandomNumberGenerator) -> int:
	var q := rng.randf()
	return PETAL if q > 0.93 else (PETAL2 if q > 0.88 else (MOSS3 if q > 0.7 else (MOSS2 if q > 0.35 else MOSS)))

static func _vine(g: VoxGrid, p: Vector3, ln: float, rng: RandomNumberGenerator) -> void:   # свисает, книзу реже
	var y := 0.0
	var at := p
	while y < ln:
		g.put(at, _leaf(rng), false)
		if rng.randf() < 0.75 - 0.45 * y / ln:
			g.put(at + Vector3([V, -V, 0, 0][rng.randi() % 4], 0, [0, 0, V, -V][rng.randi() % 4]), _leaf(rng), false)
		if rng.randf() < 0.12:
			at.x += V * (1.0 if rng.randf() < 0.5 else -1.0)
		y += V
		at.y -= V

static func pylon_moss() -> VoxGrid:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var g := grid(7.6, 26.0)
	for i in 4:
		for k in 6:   # подушки у ног и вверх по ним
			var y := 0.2 + 5.5 * pow(rng.randf(), 1.8)
			_tuft(g, corner(i, y) + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)), lerpf(0.75, 0.32, y / 6.0), rng)
		var j := (i + 1) % 4
		for s in range(1, 6):   # на перекладинах, с них свисают плети
			var y: float = STEPS[s]
			for k in [5, 5, 3, 2, 1][s - 1]:
				var p := corner(i, y).lerp(corner(j, y), rng.randf_range(0.05, 0.95)) + Vector3(0, 0.1, 0)
				_tuft(g, p, rng.randf_range(0.18, 0.36), rng)
				if rng.randf() < 0.55:
					_vine(g, p, rng.randf_range(0.5, 3.0), rng)
	for a in 2:
		for side: float in [-1.0, 1.0]:
			for k in 3:
				var t := tip(a, side)
				var p := Vector3(side * half(ARMS[a][0]), ARMS[a][0], 0).lerp(t, rng.randf_range(0.1, 0.95))
				_tuft(g, p, 0.26, rng)
				_vine(g, p, rng.randf_range(0.8, 3.6), rng)
	_tuft(g, EYE + Vector3(0, 1.5, 0.2), 0.55, rng)
	for k in 4:
		_vine(g, EYE + Vector3(rng.randf_range(-0.8, 0.8), 1.4, rng.randf_range(-0.9, 0.7)), rng.randf_range(0.5, 1.7), rng)
	return g

static func box_moss(seed_: int) -> VoxGrid:
	var rng := RandomNumberGenerator.new()
	rng.seed = 30 + seed_
	var g := grid(3.5, 3.4)
	var w := BOX.x * 0.5
	var l := BOX.z * 0.5
	for k in 6:   # крыша: гуще к одному углу
		_tuft(g, Vector3(w * (0.95 - 1.7 * pow(rng.randf(), 1.6)), BOX.y, l * (0.95 - 1.8 * pow(rng.randf(), 1.5))), rng.randf_range(0.25, 0.7), rng)
	for k in 9:   # плети свисают там же
		_vine(g, Vector3(w + 0.1, BOX.y + 0.05, l * (0.95 - 1.7 * pow(rng.randf(), 1.4))), 0.3 + 1.8 * pow(rng.randf(), 1.7), rng)
	for k in 3:
		_vine(g, Vector3(-w - 0.1, BOX.y + 0.05, rng.randf_range(-l, l)), rng.randf_range(0.3, 0.9), rng)
	for k in 3:
		_vine(g, Vector3(w * rng.randf_range(-0.2, 0.95), BOX.y + 0.05, l + 0.1), rng.randf_range(0.4, 1.5), rng)
	for k in 7:   # у земли
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		_tuft(g, Vector3(side * (w + 0.05), 0.05, rng.randf_range(-l, l)), rng.randf_range(0.18, 0.4), rng)
	return g

static func fence_moss(seed_: int) -> VoxGrid:   # чуть-чуть: у столба, по низу и один-два вьюнка
	var rng := RandomNumberGenerator.new()
	rng.seed = 60 + seed_
	var g := grid(PANEL + 0.4, FENCE_H + 0.5)
	for k in 3:
		_tuft(g, Vector3(rng.randf_range(0.0, PANEL), 0.03, 0), rng.randf_range(0.16, 0.3), rng)
	var post_x := 0.0 if seed_ % 2 == 0 else PANEL
	_tuft(g, Vector3(post_x, 0.15, 0), 0.32, rng)
	for k in 1 + seed_ % 2:
		var x := absf(post_x - rng.randf_range(0.05, 0.9))
		_tuft(g, Vector3(x, FENCE_H, 0), 0.18, rng)
		_vine(g, Vector3(x, FENCE_H, 0.03), rng.randf_range(0.5, 1.7), rng)
	return g

static func moss_cols(moss: Color, p1: Color, p2: Color) -> Array:
	return [Color.BLACK, moss, moss.darkened(0.22), moss.lightened(0.1), p1, p2]

## ночью корни лезут по ногам вышки
static func climbers() -> VoxGrid:
	var g := grid(6.0, 19.0)
	for i in 4:
		var pts := []
		var high: float = [12.5, 17.0, 10.0, 14.5][i]
		for k in 14:
			var y := lerpf(-0.5, high, float(k) / 13.0)
			var c := corner(i, y)
			var a := float(k) * 1.15 + float(i)
			pts.append(c + Vector3(cos(a), 0, sin(a)) * lerpf(0.55, 0.26, float(k) / 13.0))
		NightRootMesh._whip(g, [Vector3(0, 0.4, 0), corner(i, 0.0) * 0.5 + Vector3(0, 0.7, 0)] + pts, 0.3, 0.09, i)
	return g
