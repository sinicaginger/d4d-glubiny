@tool
class_name KeepMesh
extends CastleMesh
## ПОДЗЕМЕЛЬЕ ПОД ЗАМКОМ: три яруса из того же кирпича, что и замок. Одна большая карта 64×64 клетки, ярусы лежат
## бок о бок на разной глубине и соединены настоящими лестницами, поэтому между ними нет загрузок.
## План — таблицы ниже. Ставит и оживляет — scripts/dungeon/12r_keep.gd. Координаты — метры карты, y = 0 — верхний ярус.

const M := 2.0              # сторона клетки, м
const W := 64
const LIT := 0.85           # как светел камень: темнота здесь от огней, а не от краски

# комната: клетки, пол, потолок над полом, свод вдоль ("x", "z" или "" — ровный потолок с балками)
const ROOMS := [
	# ── первый ярус: погреба ──
	{"id": "in", "r": Rect2i(28, 3, 5, 5), "y": 0.0, "c": 5.4, "v": "z", "f": 0.55},
	{"id": "gallery", "r": Rect2i(29, 8, 3, 10), "y": 0.0, "c": 4.6, "v": "z", "f": 0.55},
	{"id": "hall1", "r": Rect2i(25, 18, 11, 8), "y": 0.0, "c": 8.0, "v": "nave_z"},
	{"id": "to_store", "r": Rect2i(22, 21, 3, 2), "y": 0.0, "c": 3.5, "v": "x"},
	{"id": "store", "r": Rect2i(13, 18, 9, 7), "y": 0.0, "c": 5.2, "v": "x", "f": 0.45},
	{"id": "crawl", "r": Rect2i(9, 21, 3, 1), "y": 0.0, "c": 2.9, "v": ""},
	{"id": "secret", "r": Rect2i(6, 19, 3, 5), "y": 0.0, "c": 4.4, "v": "z", "f": 0.22},
	{"id": "to_arms", "r": Rect2i(36, 21, 2, 2), "y": 0.0, "c": 3.5, "v": "x"},
	{"id": "arms", "r": Rect2i(38, 18, 8, 7), "y": 0.0, "c": 5.2, "v": "x", "f": 0.45},
	{"id": "gate1", "r": Rect2i(29, 26, 3, 1), "y": 0.0, "c": 4.4, "v": "z"},
	# ── второй ярус: темница и затопленный зал ──
	{"id": "land", "r": Rect2i(27, 35, 7, 4), "y": -6.0, "c": 5.2, "v": "x", "f": 0.5},
	{"id": "prison", "r": Rect2i(10, 36, 17, 2), "y": -6.0, "c": 4.4, "v": "x"},
	{"id": "creep", "r": Rect2i(7, 36, 3, 1), "y": -6.0, "c": 2.9, "v": ""},
	{"id": "to_water", "r": Rect2i(34, 35, 4, 2), "y": -6.0, "c": 4.0, "v": "x"},
	{"id": "water", "r": Rect2i(38, 30, 16, 12), "y": -9.5, "c": 14.5, "v": "x", "f": 0.5},
	{"id": "gate2", "r": Rect2i(54, 35, 2, 2), "y": -6.0, "c": 4.0, "v": "x"},
	{"id": "turn", "r": Rect2i(56, 35, 3, 4), "y": -6.0, "c": 5.0, "v": "z"},
	{"id": "to_balcony", "r": Rect2i(29, 39, 3, 3), "y": -6.0, "c": 4.4, "v": "z"},
	{"id": "balcony", "r": Rect2i(26, 42, 9, 2), "y": -6.0, "c": 5.6, "v": ""},
	# ── третий ярус: нижний зал ──
	{"id": "low", "r": Rect2i(56, 47, 3, 4), "y": -14.0, "c": 5.0, "v": "z"},
	{"id": "to_deep", "r": Rect2i(46, 48, 10, 2), "y": -14.0, "c": 4.4, "v": "x"},
	{"id": "deep", "r": Rect2i(20, 44, 26, 14), "y": -14.0, "c": 19.6, "v": "nave_x"},
	{"id": "apse", "r": Rect2i(12, 46, 6, 6), "y": -12.8, "c": 9.0, "v": "x", "f": 0.5},
	{"id": "to_shaft", "r": Rect2i(10, 48, 2, 2), "y": -12.8, "c": 3.9, "v": "x"},
	{"id": "shaft", "r": Rect2i(4, 46, 6, 6), "y": -12.8, "c": 20.0, "v": ""},
]
# марши: клетки, куда спускаются, верх, низ, высота над ступенями
const FLIGHTS := [
	{"id": "s1", "r": Rect2i(29, 27, 3, 8), "d": Vector2i(0, 1), "a": 0.0, "b": -6.0, "c": 4.4},
	{"id": "s_secret", "r": Rect2i(7, 24, 1, 12), "d": Vector2i(0, 1), "a": 0.0, "b": -6.0, "c": 2.9},
	{"id": "w_in", "r": Rect2i(40, 40, 5, 2), "d": Vector2i(1, 0), "a": -6.0, "b": -9.5, "c": 0.0},
	{"id": "w_out", "r": Rect2i(47, 30, 5, 2), "d": Vector2i(-1, 0), "a": -6.0, "b": -9.5, "c": 0.0},
	{"id": "isle", "r": Rect2i(44, 34, 2, 2), "d": Vector2i(0, 1), "a": -8.0, "b": -9.5, "c": 0.0},      # ступени к рычагу из воды
	{"id": "s2", "r": Rect2i(56, 39, 3, 8), "d": Vector2i(0, 1), "a": -6.0, "b": -14.0, "c": 5.0},
	{"id": "s_apse", "r": Rect2i(18, 46, 2, 6), "d": Vector2i(1, 0), "a": -12.8, "b": -14.0, "c": 9.0},
]
# возвышения внутри комнат: клетки, высота пола
const LIFTS := [
	[Rect2i(38, 30, 2, 12), -6.0], [Rect2i(52, 30, 2, 12), -6.0],      # берега затопленного зала
	[Rect2i(40, 35, 4, 2), -6.0], [Rect2i(48, 35, 4, 2), -6.0],        # мост: середина обвалилась
	[Rect2i(44, 32, 2, 2), -8.0],                                      # островок с рычагом
	[Rect2i(45, 41, 3, 1), -1.4],                                      # уступ с сундуком над водой: только крюком
	[Rect2i(4, 46, 2, 3), -6.2], [Rect2i(8, 46, 2, 2), 0.0], [Rect2i(4, 50, 6, 2), 3.4],   # уступы колодца
]
const CELLS_N := [11, 15, 19, 23]      # камеры темницы: левый край каждой
const CELLS_S := [11, 15, 19]
const NICHES := [Vector2i(28, 9), Vector2i(32, 9), Vector2i(28, 12), Vector2i(32, 12), Vector2i(28, 15), Vector2i(32, 15)]
const ALIVE := [2, 5]
const CRACKS := [Vector2i(12, 21)]
const WATER_Y := -8.5

var open := PackedByteArray()          # 1 — здесь ходят
var fl := PackedFloat32Array()         # пол
var cl := PackedFloat32Array()         # потолок (высота от нуля)
var flight := {}                       # клетка → {dir, top, bot}
var torches: Array = []                # [место, от стены]
var beams: Array = []                  # столбы света из отдушин: [место наверху, длина, радиус у пола, сила]
var cur := {}

static func make(def: CastleDef) -> KeepMesh:
	var m := KeepMesh.new()
	m.d = def
	m.rng.seed = 91
	m.half = 64.0
	m._plan()
	m._shell()
	m._halls()
	m._things()
	return m

# отдельная вещь для игры: дверь, решётка, рычаг, рыцарь. Начало координат — середина низа, лицом к +Z
static func piece(def: CastleDef, what: String) -> KeepMesh:
	var m := KeepMesh.new()
	m.d = def
	m.rng.seed = 7
	m.solid = false
	var iron := Color(0.36, 0.34, 0.33)
	var wd := Color(0.42, 0.31, 0.22, LIT)
	match what:
		"statue":
			m._knight(Vector3(0, -1.0, 0), 0.0, 0.72)
		"door":
			var og := _ogive(0.84, 0.94, 8)
			for i in 7:
				var x := (float(i) - 3.0) * 0.24
				var h := 1.75
				for j in range(1, og.size()):
					if (x - og[j - 1].x) * (x - og[j].x) <= 0.0:
						h += lerpf(og[j - 1].y, og[j].y, inverse_lerp(og[j - 1].x, og[j].x, x))
						break
				m._brick(Vector3(x, h * 0.5, 0.05), Vector3(0.115, 0, 0), Vector3(0, h * 0.5 - 0.02, 0), Vector3(0, 0, 0.05), wd.lightened(m.rng.randf_range(-0.03, 0.06)), 0.012, "wood")
			for y: float in [0.45, 1.65]:
				m._brick(Vector3(0, y, 0.115), Vector3(0.8, 0, 0), Vector3(0, 0.05, 0), Vector3(0, 0, 0.015), iron, 0.0, "metal")
				for i in 5:
					m._brick(Vector3((float(i) - 2.0) * 0.34, y, 0.14), Vector3(0.025, 0, 0), Vector3(0, 0.025, 0), Vector3(0, 0, 0.015), iron.lightened(0.2), 0.0, "metal")
			m._brick(Vector3(0.55, 1.05, 0.12), Vector3(0.09, 0, 0), Vector3(0, 0.13, 0), Vector3(0, 0, 0.025), iron, 0.01, "metal")
			m._brick(Vector3(0.55, 1.03, 0.146), Vector3(0.018, 0, 0), Vector3(0, 0.04, 0), Vector3(0, 0, 0.004), Color(0.03, 0.03, 0.03), 0.0, "metal")
		"gate1":
			m._grille(Vector3.ZERO, Vector3.RIGHT, 6.0, 4.4)
		"gate2":
			m._grille(Vector3.ZERO, Vector3.RIGHT, 4.0, 4.0)
		"bars":
			m._grille(Vector3.ZERO, Vector3.RIGHT, 2.0, 2.7)
		"lever":
			m._box(Vector3(-0.3, -0.05, -0.3), Vector3(0.3, 0.55, 0.3), Color(0.92, 0.92, 0.92, 0.6), "stone", 0.05)
		"rod":
			m._brick(Vector3(0, 0.5, 0), Vector3(0.03, 0, 0), Vector3(0, 0.5, 0), Vector3(0, 0, 0.03), iron, 0.0, "metal")
			m._brick(Vector3(0, 1.0, 0), Vector3(0.16, 0, 0), Vector3(0, 0.045, 0), Vector3(0, 0, 0.045), Color(0.45, 0.3, 0.2), 0.01, "wood")
		"grate":
			for i in 7:
				var x := (float(i) - 3.0) * 0.27
				var w := sqrt(maxf(0.02, 1.0 - x * x))
				m._brick(Vector3(x, 0, 0), Vector3(0.025, 0, 0), Vector3(0, 0.025, 0), Vector3(0, 0, w), iron, 0.0, "metal")
			for z: float in [-0.45, 0.45]:
				m._brick(Vector3(0, 0.035, z), Vector3(0.88, 0, 0), Vector3(0, 0.02, 0), Vector3(0, 0, 0.04), iron, 0.0, "metal")
		"crack":      # заложенный проход: та же кладка, но наспех
			for y in 10:
				for i in 5:
					var x := (float(i) - 2.0 + (0.5 if y % 2 == 1 else 0.0)) * 0.42
					if absf(x) < 1.0:
						m._brick(Vector3(x, 0.14 + y * 0.29, m.rng.randf_range(-0.05, 0.07)), Vector3(0.2, 0, 0).rotated(Vector3.BACK, m.rng.randf_range(-0.05, 0.05)), Vector3(0, 0.135, 0), Vector3(0, 0, 0.3), Color(0.8, 0.79, 0.78, 0.7).lightened(m.rng.randf_range(-0.1, 0.06)), 0.03)
	return m

static func list() -> Array:
	var out: Array = ROOMS.duplicate()
	for x: int in CELLS_N:
		out.append({"id": "cell", "r": Rect2i(x, 32, 3, 3), "y": -6.0, "c": 3.6, "v": "x", "f": 0.15})
		out.append({"id": "bars", "r": Rect2i(x + 1, 35, 1, 1), "y": -6.0, "c": 2.7, "v": ""})
	for x: int in CELLS_S:
		out.append({"id": "cell", "r": Rect2i(x, 39, 3, 3), "y": -6.0, "c": 3.6, "v": "x", "f": 0.15})
		out.append({"id": "bars", "r": Rect2i(x + 1, 38, 1, 1), "y": -6.0, "c": 2.7, "v": ""})
	for q: Vector2i in NICHES:
		out.append({"id": "niche", "r": Rect2i(q, Vector2i.ONE), "y": 0.0, "c": 3.8, "v": "x"})
	for q: Vector2i in CRACKS:
		out.append({"id": "crack", "r": Rect2i(q, Vector2i.ONE), "y": 0.0, "c": 2.9, "v": ""})
	return out

func _plan() -> void:
	open.resize(W * W)
	fl.resize(W * W)
	cl.resize(W * W)
	for q: Dictionary in list():
		var r: Rect2i = q["r"]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				open[y * W + x] = 1
				fl[y * W + x] = q["y"]
				cl[y * W + x] = float(q["y"]) + float(q["c"])
	for q: Array in LIFTS:
		var r: Rect2i = q[0]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				fl[y * W + x] = q[1]
	for q: Dictionary in FLIGHTS:
		var r: Rect2i = q["r"]
		var v: Vector2i = q["d"]
		var n := r.size.x if v.x != 0 else r.size.y
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var k := x - r.position.x if v.x > 0 else r.end.x - 1 - x if v.x < 0 else y - r.position.y if v.y > 0 else r.end.y - 1 - y
				var a := lerpf(q["a"], q["b"], float(k) / n)
				var b := lerpf(q["a"], q["b"], float(k + 1) / n)
				var i := y * W + x
				open[i] = 1
				fl[i] = (a + b) * 0.5
				if float(q["c"]) > 0.0:
					cl[i] = a + float(q["c"])
				flight[Vector2i(x, y)] = {"dir": v, "top": a, "bot": b}

func _is(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < W and y < W and open[y * W + x] == 1

# высота пола клетки у самой грани в сторону v
func _edge_y(c: Vector2i, v: Vector2i) -> float:
	if flight.has(c):
		var f: Dictionary = flight[c]
		if v == f["dir"]:
			return f["bot"]
		if v == -(f["dir"] as Vector2i):
			return f["top"]
		return f["bot"]
	return fl[c.y * W + c.x]

# ───── ПОЛЫ, СТЕНЫ, ПОТОЛКИ ─────

func _shell() -> void:
	var dim := Color(1, 1, 1, LIT)
	for y in W:
		var x := 0
		while x < W:
			var c := Vector2i(x, y)
			if not _is(x, y) or flight.has(c):
				x += 1
				continue
			var x2 := x
			while _is(x2 + 1, y) and not flight.has(Vector2i(x2 + 1, y)) and absf(fl[y * W + x2 + 1] - fl[y * W + x]) < 0.01:
				x2 += 1
			var h := fl[y * W + x]
			_flat("flags", [Vector3(x * M, h, y * M), Vector3((x2 + 1) * M, h, y * M), Vector3((x2 + 1) * M, h, (y + 1) * M), Vector3(x * M, h, (y + 1) * M)], Vector3.UP, dim)
			x = x2 + 1
	# стены: вдоль каждой стороны клеток, подряд идущие одинаковые — одним куском
	for v: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		for a in W:
			var run := []
			for b in W + 1:
				var c := Vector2i(a, b) if v.x != 0 else Vector2i(b, a)
				var s := _side(c, v) if b < W else []
				if not run.is_empty() and (s.is_empty() or s != run[2]):
					_wall_run(a, run[0], b, v, run[2])
					run = []
				if not s.is_empty() and run.is_empty():
					run = [b, 0, s]

# что видно на стороне v клетки c: куски стены [низ, верх] — уступ пола и перемычка потолка
func _side(c: Vector2i, v: Vector2i) -> Array:
	if not _is(c.x, c.y):
		return []
	var i := c.y * W + c.x
	var q := c + v
	var lo := _edge_y(c, v)
	if flight.has(c):
		lo = minf(lo, float((flight[c] as Dictionary)["bot"]))
	if not _is(q.x, q.y):
		return [[lo - 0.05, cl[i]]]
	if flight.has(c) and flight.has(q) and flight[c] == flight[q]:
		return []      # соседние клетки одной ступени
	var out := []
	var j := q.y * W + q.x
	var o := _edge_y(q, -v)
	if flight.has(q) and (flight[q] as Dictionary)["dir"].abs() != v.abs():
		o = float((flight[q] as Dictionary)["top"])
	if o > lo + 0.02:
		out.append([lo - 0.05, o])
	if cl[j] < cl[i] - 0.02 and not (flight.has(c) and flight.has(q)):
		out.append([cl[j], cl[i]])
	return out

func _wall_run(a: int, b0: int, b1: int, v: Vector2i, s: Array) -> void:
	var e := float(a + (1 if v.x + v.y > 0 else 0)) * M
	var p := Vector2(e, b0 * M) if v.x != 0 else Vector2(b0 * M, e)
	var q := Vector2(e, b1 * M) if v.x != 0 else Vector2(b1 * M, e)
	var n := Vector3(-v.x, 0, -v.y)
	for h: Array in s:
		_panel(p, q, h[0], h[1], n, [], LIT)
		if float(h[1]) - float(h[0]) > 1.0:
			_knobs(p, q, ceilf(float(h[0]) / ROW) * ROW, minf(float(h[1]), float(h[0]) + 9.0), n, 0.3)

# свод: r — в метрах, вдоль оси ("x" или "z"), от пят до верха; slope — насколько спускается к концу
func _vault(r: Rect2, axis: String, spring: float, top: float, slope := 0.0, rib := 4.0) -> void:
	var u := Vector3(0, 0, 1) if axis == "x" else Vector3(1, 0, 0)       # поперёк
	var f := Vector3(1, 0, 0) if axis == "x" else Vector3(0, 0, 1)       # вдоль
	var hw := (r.size.y if axis == "x" else r.size.x) * 0.5
	var ln := r.size.x if axis == "x" else r.size.y
	var c := r.get_center()
	var o := Vector3(c.x, spring, c.y) - f * ln * 0.5
	var down := f * ln - Vector3(0, slope, 0)
	var pts := _shape(hw, top - spring, 6)
	var keep := [lod, solid]
	for i in range(1, pts.size()):
		var a := o + u * pts[i - 1].x + Vector3(0, pts[i - 1].y, 0)
		var b := o + u * pts[i].x + Vector3(0, pts[i].y, 0)
		var n := (b - a).cross(down).normalized()
		if n.y > 0.0:
			n = -n
		_curve(a, b, down, n, i, pts)
	if rib <= 0.0:
		return
	# нервюры: дуги тёсаного камня поперёк
	solid = false
	var k := maxi(1, int(round(ln / rib)))
	for j in k + 1:
		var t := clampf(float(j) / k, 0.35 / ln, 1.0 - 0.35 / ln)
		for i in range(1, pts.size()):
			var a := o + down * t + u * pts[i - 1].x + Vector3(0, pts[i - 1].y, 0)
			var b := o + down * t + u * pts[i].x + Vector3(0, pts[i].y, 0)
			var dir := (b - a).normalized()
			var nn := dir.cross(f).normalized()
			_brick((a + b) * 0.5 + nn * 0.0, dir * (a.distance_to(b) * 0.5 + 0.03), nn * 0.17, f * 0.24, Color(0.9, 0.9, 0.9, LIT), 0.05)
	lod = keep[0]
	solid = keep[1]

# полоса свода: кирпич вдоль, v — по дуге
func _curve(a: Vector3, b: Vector3, down: Vector3, n: Vector3, i: int, pts: PackedVector2Array) -> void:
	var s := 0.0
	for q in range(1, i):
		s += pts[q - 1].distance_to(pts[q])
	var e := s + a.distance_to(b)
	var ln := down.length()
	var p := PackedVector3Array([a, b, b + down, a + down])
	_put("brick", p, PackedVector3Array([n, n, n, n]), PackedVector2Array([Vector2(0, s), Vector2(0, e), Vector2(ln, e), Vector2(ln, s)]), down.normalized(), Color(0.92, 0.92, 0.92, LIT))

# стрельчатая дуга любой высоты: у низких — сплюснутая
static func _shape(hw: float, rise: float, n := 6) -> PackedVector2Array:
	var pts := _ogive(hw, hw * 1.15, n)
	for i in pts.size():
		pts[i].y *= rise / (hw * 1.15)
	return pts

# ряд арок на столбах вдоль a→b: просветы, над ними стена до top
func _arcade(a: Vector3, b: Vector3, bays: int, spring: float, crown: float, top: float, r: float, foot: float) -> void:
	var ln := a.distance_to(b)
	var u := (b - a) / ln
	var n := u.cross(Vector3.UP)
	var w := ln / bays
	for i in bays + 1:
		var p := a + u * w * i
		p.y = foot
		_pier(p, r, spring - foot)
	var th := r * 1.5
	for i in bays:
		var c := a + u * w * (float(i) + 0.5) + n * th * 0.5
		c.y = foot
		_arch(c, u, n, w * 0.5 - r * 0.75, spring, crown + 0.15, th, LIT)
		for s: float in [-1.0, 1.0]:          # кусочек над столбом
			var m := c + u * s * (w * 0.5 - r * 0.375)
			for q: Array in [[Vector3.ZERO, n], [-n * th, -n]]:
				var g: Vector3 = m + q[0]
				_flat("brick", [Vector3(g.x, spring, g.z) - u * r * 0.375, Vector3(g.x, spring, g.z) + u * r * 0.375, Vector3(g.x, crown + 0.15, g.z) + u * r * 0.375, Vector3(g.x, crown + 0.15, g.z) - u * r * 0.375], q[1], Color(1, 1, 1, LIT))
		for q: Array in [[Vector3.ZERO, n], [-n * th, -n]]:
			var g: Vector3 = c + q[0]
			_flat("brick", [Vector3(g.x, crown + 0.15, g.z) - u * w * 0.5, Vector3(g.x, crown + 0.15, g.z) + u * w * 0.5, Vector3(g.x, top, g.z) + u * w * 0.5, Vector3(g.x, top, g.z) - u * w * 0.5], q[1], Color(1, 1, 1, LIT))
			_frame(g, u, q[1], w * 0.5 - r * 0.75, spring, spring, crown - spring, 0.34, 0.08, false)

# столб: пучок из четырёх колонок на гранёном цоколе
func _pier(p: Vector3, r: float, h: float) -> void:
	var c := Color(0.95, 0.95, 0.95, LIT)
	_lathe(p, [Vector2(r * 1.55, -0.1), Vector2(r * 1.55, 0.5), Vector2(r * 1.3, 0.72), Vector2(r * 0.8, 0.8), Vector2(r * 0.8, h - 0.9), Vector2(r * 0.95, h - 0.7), Vector2(r * 1.5, h - 0.25), Vector2(r * 1.5, h + 0.02)], 8, "stone", c, Vector2.ONE, PI / 8.0)
	var keep := [lod, solid]
	lod = NEAR
	solid = false
	for i in 4:
		var w := _dir(PI * 0.25 + PI * 0.5 * i) * r * 0.78
		_lathe(p + w, [Vector2(r * 0.42, 0.5), Vector2(r * 0.36, 0.8), Vector2(r * 0.33, h - 0.95), Vector2(r * 0.5, h - 0.6)], 8, "stone", c)
	lod = keep[0]
	solid = keep[1]

func _rect(r: Rect2i) -> Rect2:
	return Rect2(Vector2(r.position) * M, Vector2(r.size) * M)

func _halls() -> void:
	for q: Dictionary in list():
		var r := _rect(q["r"])
		var y: float = q["y"]
		var top := y + float(q["c"])
		match String(q["v"]):
			"x", "z":
				var w := r.size.y if q["v"] == "x" else r.size.x
				var rise := minf(w * float(q.get("f", 0.5)), float(q["c"]) * 0.55)
				_vault(r, q["v"], top - rise, top, 0.0, 4.0 if r.get_area() > 5.0 else 0.0)
				_mouths(q, top - rise, top)
			"nave_z":
				_hall1(r, y, top)
			"nave_x":
				_deep(r, y, top)
			_:
				_flat("wood" if q["id"] == "balcony" else "brick", [Vector3(r.position.x, top, r.position.y), Vector3(r.end.x, top, r.position.y), Vector3(r.end.x, top, r.end.y), Vector3(r.position.x, top, r.end.y)], Vector3.DOWN, Color(0.6, 0.55, 0.5, LIT))
	for q: Dictionary in FLIGHTS:
		_steps(q)

# устья сводчатого прохода: там, где он выходит в место повыше, — арка с рамой
func _mouths(q: Dictionary, spring: float, top: float) -> void:
	var r: Rect2i = q["r"]
	var v := Vector2i(1, 0) if q["v"] == "x" else Vector2i(0, 1)
	var hw := float(r.size.y if v.x != 0 else r.size.x) * M * 0.5
	for s: int in [-1, 1]:
		var c := Vector2i(r.end.x if s > 0 else r.position.x - 1, r.position.y + r.size.y / 2) if v.x != 0 else Vector2i(r.position.x + r.size.x / 2, r.end.y if s > 0 else r.position.y - 1)
		if not _is(c.x, c.y) or cl[c.y * W + c.x] < top + 0.25:
			continue
		var n := Vector3(v.x, 0, v.y) * s
		var m := _rect(r).get_center()
		var p := Vector3(m.x, q["y"], m.y) + n * float(r.size.x if v.x != 0 else r.size.y) * M * 0.5
		var u := Vector3.UP.cross(n)
		# у прохода свод и так стрельчатый: закрыть уголки между ним и стеной
		var pts := _shape(hw, top - spring, 6)
		for i in range(1, pts.size()):
			var a := p + u * pts[i - 1].x
			var b := p + u * pts[i].x
			a.y = spring + pts[i - 1].y
			b.y = spring + pts[i].y
			_flat("brick", [a, b, Vector3(b.x, top, b.z), Vector3(a.x, top, a.z)], n, Color(1, 1, 1, LIT))
		_frame(p, u, n, hw, q["y"], spring, top - spring, 0.36, 0.16)

func _hall1(r: Rect2, y: float, top: float) -> void:
	var xa := 28.0 * M
	var xb := 33.0 * M
	var z0 := r.position.y
	var z1 := r.end.y
	_arcade(Vector3(xa, y, z0), Vector3(xa, y, z1), 3, y + 2.9, y + 4.6, y + 5.4, 0.5, y)
	_arcade(Vector3(xb, y, z0), Vector3(xb, y, z1), 3, y + 2.9, y + 4.6, y + 5.4, 0.5, y)
	_vault(Rect2(xa, z0, xb - xa, z1 - z0), "z", y + 4.6, top, 0.0, 5.34)
	_vault(Rect2(r.position.x, z0, xa - r.position.x, z1 - z0), "z", y + 3.0, y + 5.3, 0.0, 5.34)
	_vault(Rect2(xb, z0, r.end.x - xb, z1 - z0), "z", y + 3.0, y + 5.3, 0.0, 5.34)

func _deep(r: Rect2, y: float, top: float) -> void:
	var za := 54.0 * M
	var x0 := r.position.x
	var x1 := r.end.x
	_arcade(Vector3(x0, y, za), Vector3(x1, y, za), 8, y + 5.2, y + 8.0, y + 13.8, 0.72, y)
	_vault(Rect2(x0, r.position.y, x1 - x0, za - r.position.y), "x", y + 13.6, top, 0.0, 6.5)
	_vault(Rect2(x0, za, x1 - x0, r.end.y - za), "x", y + 5.4, y + 9.4, 0.0, 6.5)
	# вдоль северной стены — полуколонны под нервюрами, у выхода с балкона их нет
	for i in range(1, 8):
		var x := x0 + (x1 - x0) * float(i) / 8.0
		if x > 51.0 and x < 71.0:
			continue
		_pier(Vector3(x, y, r.position.y + 0.1), 0.5, 13.5)

# марш: ступени, под ногами ровный скат, над головой наклонный свод
func _steps(q: Dictionary) -> void:
	var r := _rect(q["r"])
	var v: Vector2i = q["d"]
	var f := Vector3(v.x, 0, v.y)
	var u := Vector3.UP.cross(f)
	var ln := r.size.x if v.x != 0 else r.size.y
	var w := r.size.y if v.x != 0 else r.size.x
	var a: float = q["a"]
	var b: float = q["b"]
	var c := r.get_center()
	var o := Vector3(c.x, a, c.y) - f * ln * 0.5
	var n := int(ceil((a - b) / 0.2))
	var run := ln / n
	var dy := (a - b) / n
	var keep := [lod, solid]
	solid = false
	for i in n:
		var p := o + f * run * i - Vector3(0, dy * (i + 0.5), 0)
		var e := u * w * 0.5
		var t := _tone(0.05)
		t.a = LIT
		_flat("stone", [p - e, p + e, p + e + f * run, p - e + f * run], Vector3.UP, t, Vector2(i * 0.31, i * 0.17))
		_flat("stone", [p - e + f * run - Vector3(0, dy, 0), p + e + f * run - Vector3(0, dy, 0), p + e + f * run, p - e + f * run], f, t.darkened(0.12), Vector2(i * 0.31, i * 0.17))
	solid = keep[1]
	var e := u * w * 0.5
	var g := o + f * ln - Vector3(0, a - b, 0)
	hard.append_array([o - e, o + e, g + e, o - e, g + e, g - e])
	if float(q["c"]) > 0.0 and String(q["id"]) != "s_apse":
		var rise := minf(w * 0.5, float(q["c"]) * 0.55)
		var top := a + float(q["c"])
		if v.y > 0:
			_vault(r, "z", top - rise, top, a - b, 4.0)
	elif q["id"] == "s_apse":
		var top := a + float(q["c"])
		_vault(r, "x", top - 6.0, top, 0.0, 4.0)
		_mouths({"r": q["r"], "y": b, "v": "x"}, top - 6.0, top)
	else:      # открытый марш у воды: бок со стороны зала
		for s: float in [-1.0, 1.0]:
			_flat("brick", [o + e * s, g + e * s, Vector3(o.x, b, o.z) + e * s], u * s, Color(1, 1, 1, LIT))

# ───── ЧТО СТОИТ ВНУТРИ ─────

func _torch(p: Vector3, n: Vector3) -> void:
	torches.append([p + n * 0.42 + Vector3(0, 0.3, 0), n])
	var keep := [lod, solid]
	solid = false
	var u := Vector3.UP.cross(n)
	var iron := Color(0.32, 0.31, 0.32)
	_brick(p + n * 0.04, u * 0.07, Vector3(0, 0.2, 0), n * 0.04, iron, 0.01, "metal")
	_brick(p + n * 0.22 + Vector3(0, -0.06, 0), u * 0.025, Vector3(0, 0.025, 0), n * 0.2, iron, 0.0, "metal")
	_lathe(p + n * 0.42 - Vector3(0, 0.12, 0), [Vector2(0.02, 0), Vector2(0.07, 0.06), Vector2(0.11, 0.26), Vector2(0.13, 0.28)], 8, "metal", iron)
	lod = keep[0]
	solid = keep[1]

# решётка: c — середина низа, u — вдоль, w × h
func _grille(c: Vector3, u: Vector3, w: float, h: float) -> void:
	var keep := [lod, solid]
	solid = false
	var iron := Color(0.36, 0.33, 0.31)
	var n := u.cross(Vector3.UP)
	var k := maxi(3, int(w / 0.24))
	for i in k:
		_brick(c + u * w * ((i + 0.5) / k - 0.5) + Vector3(0, h * 0.5, 0), u * 0.022, Vector3(0, h * 0.5, 0), n * 0.022, iron, 0.0, "metal")
	for y: float in [0.3, h * 0.5, h - 0.25]:
		_brick(c + Vector3(0, y, 0), u * w * 0.5, Vector3(0, 0.035, 0), n * 0.03, iron, 0.0, "metal")
	lod = keep[0]
	solid = keep[1]

func _cask(p: Vector3, r: float, lying := -1.0) -> void:
	var c := Color(0.50, 0.38, 0.27).lightened(rng.randf_range(-0.05, 0.08))
	c.a = LIT
	if lying < 0.0:
		var h := r * 2.5
		_lathe(p, [Vector2(r * 0.8, 0), Vector2(r, h * 0.35), Vector2(r, h * 0.65), Vector2(r * 0.8, h), Vector2(r * 0.76, h), Vector2(r * 0.76, h - 0.06), Vector2(0, h - 0.06)], 12, "wood", c)
		var keep := solid
		solid = false
		for t: float in [0.12, 0.34, 0.66, 0.88]:
			var q := r * (0.8 + 0.2 * smoothstep(0.0, 0.35, minf(t, 1.0 - t))) + 0.015
			_lathe(p + Vector3(0, h * t - 0.03, 0), [Vector2(q, 0), Vector2(q, 0.06)], 12, "metal", Color(0.3, 0.29, 0.29))
		solid = keep
		return
	# большая бочка на боку, на подставках. lying — куда смотрит дно
	var f := _dir(lying)
	var u := Vector3.UP.cross(f)
	var ln := r * 2.4
	var rows := [[0.0, 0.84], [0.18, 0.95], [0.5, 1.0], [0.82, 0.95], [1.0, 0.84]]
	var m := p + Vector3(0, r + 0.25, 0) - f * ln * 0.5
	for i in range(1, rows.size()):
		for j in 14:
			var a := TAU * j / 14.0
			var b := TAU * (j + 1) / 14.0
			var da := u * cos(a) + Vector3.UP * sin(a)
			var db := u * cos(b) + Vector3.UP * sin(b)
			var z0: Vector3 = m + f * ln * float(rows[i - 1][0])
			var z1: Vector3 = m + f * ln * float(rows[i][0])
			var r0: float = r * float(rows[i - 1][1])
			var r1: float = r * float(rows[i][1])
			_flat("wood", [z0 + da * r0, z0 + db * r0, z1 + db * r1, z1 + da * r1], ((da + db) * 0.5).normalized(), c)
	for s: Array in [[m + f * 0.06, -f], [m + f * (ln - 0.06), f]]:
		var pts := []
		for j in 14:
			pts.append(s[0] + (u * cos(TAU * j / 14.0) + Vector3.UP * sin(TAU * j / 14.0)) * r * 0.83)
		_flat("wood", pts, s[1], c.darkened(0.1))
	var ks := solid
	solid = false
	for t: float in [0.05, 0.25, 0.75, 0.95]:
		var q := r * lerpf(0.86, 1.0, smoothstep(0.0, 0.4, minf(t, 1.0 - t))) + 0.02
		for j in 14:
			var a := TAU * (j + 0.5) / 14.0
			var da := u * cos(a) + Vector3.UP * sin(a)
			_brick(m + f * ln * t + da * q, da.cross(f) * q * 0.226, da * 0.012, f * 0.045, Color(0.3, 0.29, 0.29), 0.0, "metal")
	solid = ks
	for t: float in [0.22, 0.78]:
		var g := m + f * ln * t
		_brick(Vector3(g.x, p.y + 0.17, g.z), u * r * 0.85, Vector3(0, 0.17, 0), f * 0.12, Color(0.4, 0.32, 0.25), 0.02, "wood")

func _crate(p: Vector3, s: float, a := 0.0) -> void:
	var c := Color(0.55, 0.44, 0.32, LIT).lightened(rng.randf_range(-0.06, 0.06))
	var f := _dir(a)
	var u := Vector3.UP.cross(f)
	_brick(p + Vector3(0, s * 0.5, 0), u * s * 0.47, Vector3(0, s * 0.47, 0), f * s * 0.47, c, 0.0, "wood")
	var keep := solid
	solid = false
	for i: float in [-1.0, 1.0]:
		for j: float in [-1.0, 1.0]:
			_brick(p + Vector3(0, s * 0.5, 0) + u * i * s * 0.45 + f * j * s * 0.45, u * s * 0.06, Vector3(0, s * 0.5, 0), f * s * 0.06, c.darkened(0.15), 0.01, "wood")
			_brick(p + Vector3(0, s * (0.5 + 0.45 * i), 0) + f * j * s * 0.45, u * s * 0.5, Vector3(0, s * 0.06, 0), f * s * 0.055, c.darkened(0.1), 0.01, "wood")
			_brick(p + Vector3(0, s * (0.5 + 0.45 * i), 0) + u * j * s * 0.45, f * s * 0.5, Vector3(0, s * 0.06, 0), u * s * 0.055, c.darkened(0.1), 0.01, "wood")
	solid = keep

func _chain(p: Vector3, ln: float) -> void:
	var keep := [lod, solid]
	lod = NEAR
	solid = false
	for i in int(ln / 0.11):
		var x := Vector3(0.028, 0, 0) if i % 2 == 0 else Vector3(0, 0, 0.028)
		var z := Vector3(0, 0, 0.009) if i % 2 == 0 else Vector3(0.009, 0, 0)
		_brick(p - Vector3(0, 0.055 + i * 0.11, 0), x, Vector3(0, 0.065, 0), z, Color(0.34, 0.32, 0.31), 0.0, "metal")
	lod = keep[0]
	solid = keep[1]

func _at(x: float, z: float) -> Vector3:
	return Vector3(x * M, fl[int(z) * W + int(x)], z * M)

func _things() -> void:
	var E := Vector3.RIGHT
	var S := Vector3.BACK
	# вход
	for s: float in [-1.0, 1.0]:
		_torch(_at(30.5, 4.0) + E * s * 5.0 + Vector3(0, 2.0, 0), -E * s)
		_banner(_at(30.5, 3.0) + E * s * 3.3 + Vector3(0, 3.6, 0), S, 1.1, 2.7)
	for z: float in [10.75, 14.2]:
		_torch(_at(29.0, z) + Vector3(0, 2.1, 0), E)
		_torch(_at(31.99, z) * Vector3(0, 1, 1) + Vector3(64.0, 2.1, 0), -E)
	# рыцари в нишах. Двоих здесь нет: они живые, их ставит игра (ALIVE)
	for i in NICHES.size():
		if not ALIVE.has(i):
			_knight(_at(NICHES[i].x + 0.5, NICHES[i].y + 0.5) - Vector3(0, 0.6, 0), PI * 0.5 if NICHES[i].x < 30 else -PI * 0.5, 0.72)
	# отдушины: столбы дневного света
	_vent(Vector3(61.0, 7.7, 44.0), 7.7, 1.9, 1.0)
	_vent(Vector3(12.0 + 3.0, 3.6, 43.0), 3.6, 0.8, 0.8)
	_vent(Vector3(92.0, 4.6, 72.0), 12.6, 2.6, 1.0)
	_vent(Vector3(80.0, 4.2, 72.0), 10.2, 1.8, 0.6)
	_vent(Vector3(66.0, 5.3, 98.0), 19.3, 3.6, 1.3)
	_vent(Vector3(46.0, 5.3, 98.0), 19.3, 2.6, 0.7)
	_vent(Vector3(29.2, -4.0, 98.0), 7.5, 1.3, 1.6)
	_vent(Vector3(14.0, 7.0, 97.0), 19.8, 2.6, 1.3)
	# зал первого яруса
	for x: float in [25.0, 36.0]:
		for z: float in [19.2, 24.8]:
			_torch(Vector3(x * M, 2.2, z * M), E if x < 30.0 else -E)
	# погреб
	for i in 4:
		_cask(_at(14.6 + i * 1.75, 18.95), 0.95, 0.0)
	for q: Array in [[19.0, 23.9, 0.55], [19.9, 24.3, 0.5], [20.6, 23.4, 0.48], [14.0, 24.2, 0.5]]:
		_cask(_at(q[0], q[1]), q[2])
	for q: Array in [[13.7, 22.9, 1.1, 0.2], [14.4, 23.6, 0.9, 1.0], [17.0, 24.3, 1.2, 0.1], [17.7, 24.2, 0.8, 0.5], [21.4, 19.0, 1.0, 0.3]]:
		_crate(_at(q[0], q[1]), q[2], q[3])
	_crate(_at(17.0, 24.3) + Vector3(0, 1.2, 0), 0.8, 0.5)
	_torch(_at(17.5, 24.99) * Vector3(1, 1, 0) + Vector3(0, 2.2, 50.0), -S)
	# оружейная: стойки вдоль стен
	_torch(Vector3(92.0, 2.2, 41.0), -E)
	_torch(Vector3(80.0, 2.2, 50.0), -S)
	for i in 3:
		_rack(_at(39.6 + i * 2.2, 18.35), S)
	for i in 3:
		_rack(_at(39.6 + i * 2.2, 24.65), -S)
	_plinth(_at(44.0, 21.5), 0.9)
	# темница
	for x: int in CELLS_N:
		_grille_row(Vector3((x + 1.5) * M, -6.0, 35.0 * M), x)
	for x: int in CELLS_S:
		_grille_row(Vector3((x + 1.5) * M, -6.0, 39.0 * M), x)
	for q: Array in [[11.8, 32.4], [16.3, 32.3], [20.4, 32.5], [24.4, 32.4], [12.4, 41.6], [16.4, 41.5]]:
		_chain(_at(q[0], q[1]) + Vector3(0, 3.0, 0), rng.randf_range(1.0, 1.9))
	for x: float in [18.5, 26.0]:
		_torch(Vector3(x * M, -3.7, 36.0 * M), S)
	_torch(Vector3(27.0 * M + 0.0, -3.6, 38.4 * M), E)
	_torch(Vector3(34.0 * M, -3.6, 38.2 * M), -E)
	# затопленный зал: полуколонны, торчащие из воды, обломки моста
	for x: float in [42.0, 46.0, 50.0]:
		for z: float in [30.05, 41.95]:
			_pier(Vector3(x * M, -9.5, z * M), 0.6, 9.0)
	for q: Vector2 in [Vector2(44.0, 38.6), Vector2(48.5, 38.6)]:
		_pier(Vector3(q.x * M, -9.5, q.y * M), 0.7, rng.randf_range(2.6, 4.4))
	_rubble(Vector3(44.7 * M, -9.5, 36.0 * M), 2.2, 40)
	_rubble(Vector3(47.4 * M, -9.5, 36.0 * M), 2.0, 34)
	_torch(Vector3(38.0 * M, -3.8, 34.0 * M), E)
	_torch(Vector3(38.0 * M, -3.8, 38.0 * M), E)
	_torch(Vector3(54.0 * M, -3.8, 34.0 * M), -E)
	_torch(Vector3(54.0 * M, -3.8, 38.0 * M), -E)
	_torch(Vector3(57.5 * M, -3.6, 35.0 * M), S)
	# балкон: парапет с видом на нижний зал
	_battle(Vector2(26 * M, 44 * M), Vector2(35 * M, 44 * M), -6.0, S, 0.0, 0.3)
	_torch(Vector3(26.0 * M, -3.7, 43.0 * M), E)
	_torch(Vector3(35.0 * M, -3.7, 43.0 * M), -E)
	# нижний зал
	for i in 8:
		var x := 20.0 + 26.0 * (float(i) + 0.5) / 8.0
		if i % 2 == 0:
			_torch(Vector3(x * M, -11.4, 58.0 * M), -S)
		elif x < 25.0 or x > 36.0:
			_torch(Vector3(x * M, -11.2, 44.0 * M), S)
	_torch(Vector3(58.99 * M, -11.4, 48.9 * M), -E)
	for s: float in [-1.0, 1.0]:
		_torch(Vector3(12.0 * M, -10.2, (49.0 + s * 2.2) * M), E)
		_banner(Vector3(20.0 * M, -4.6, (49.0 + s * 3.9) * M), E, 1.5, 6.0)
		_sword(_at(16.0, 49.0 + s * 2.2))
	_plinth(_at(14.6, 49.0), 1.25)
	_box(_at(14.6, 49.0) + Vector3(-1.7, -0.1, -1.7), _at(14.6, 49.0) + Vector3(1.7, 0.16, 1.7), Color(0.92, 0.92, 0.92, 0.6), "stone", 0.05)
	_torch(Vector3(4.0 * M, -10.4, 49.6 * M), E)
	_torch(Vector3(7.0 * M, 5.6, 52.0 * M), -S)

# отдушина в своде: каменный раструб с решёткой, из него падает свет
func _vent(p: Vector3, ln: float, r: float, k: float) -> void:
	beams.append([p, ln, r, k])
	var keep := solid
	solid = false
	_lathe(p - Vector3(0, 0.25, 0), [Vector2(0.62, 0.3), Vector2(0.62, 0.0), Vector2(0.42, 0.0), Vector2(0.42, 0.3)], 12, "stone", Color(1, 1, 1, 1))
	for i in 3:
		_brick(p + Vector3((i - 1) * 0.26, -0.1, 0), Vector3(0.02, 0, 0), Vector3(0, 0.02, 0), Vector3(0, 0, 0.45), Color(0.3, 0.3, 0.3), 0.0, "metal")
	solid = keep

func _grille_row(c: Vector3, _x: int) -> void:
	# свет проходит сквозь решётку, герой — нет, пока она закрыта: столкновения и створку ставит игра (12r_keep.gd)
	paths.append(c)

# стойка с мечами и щитами у стены
func _rack(p: Vector3, n: Vector3) -> void:
	var keep := [lod, solid]
	var u := Vector3.UP.cross(n)
	var wd := Color(0.42, 0.33, 0.25, LIT)
	solid = false
	for h: float in [0.35, 1.35]:
		_brick(p + Vector3(0, h, 0) + n * 0.12, u * 1.4, Vector3(0, 0.05, 0), n * 0.06, wd, 0.01, "wood")
	for s: float in [-1.0, 1.0]:
		_brick(p + Vector3(0, 0.8, 0) + u * s * 1.35 + n * 0.05, u * 0.06, Vector3(0, 0.8, 0), n * 0.07, wd, 0.01, "wood")
	lod = NEAR
	for i in 5:
		if rng.randf() < 0.25:
			continue
		var g := p + u * (float(i) - 2.0) * 0.5 + n * 0.24
		var steel := Color(0.5, 0.5, 0.53).lightened(rng.randf_range(0.0, 0.15))
		_brick(g + Vector3(0, 0.75, 0), u * 0.04, Vector3(0, 0.62, 0), n * 0.012, steel, 0.0, "metal")
		_brick(g + Vector3(0, 1.38, 0), u * 0.15, Vector3(0, 0.025, 0), n * 0.03, Color(0.4, 0.36, 0.3), 0.0, "metal")
		_brick(g + Vector3(0, 1.5, 0), u * 0.02, Vector3(0, 0.1, 0), n * 0.02, Color(0.3, 0.2, 0.15), 0.0, "wood")
	lod = keep[0]
	solid = keep[1]

func _plinth(p: Vector3, h: float) -> void:
	var c := Color(0.92, 0.92, 0.92, 0.6)
	_box(p + Vector3(-0.6, -0.1, -0.6), p + Vector3(0.6, 0.16, 0.6), c, "stone", 0.04)
	_box(p + Vector3(-0.42, 0.16, -0.42), p + Vector3(0.42, h - 0.14, 0.42), c, "stone", 0.05)
	_box(p + Vector3(-0.55, h - 0.14, -0.55), p + Vector3(0.55, h, 0.55), c, "stone", 0.04)
