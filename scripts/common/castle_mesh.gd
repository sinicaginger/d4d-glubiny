@tool
class_name CastleMesh
extends RefCounted
## ЗАМКИ И БАШНИ из серого кирпича: собирает меш, столкновения и места огней по CastleDef.
## Свои координаты: x — вправо, z — вперёд, к воротам, y = 0 — земля двора. В мире ставит scripts/dungeon/12n8_castles.gd.
##
## Две подробности: near — вся резьба, выступающие камни, плющ; far — стены, крыши и зубцы. Кладка — картинка на 12 рядов (ROW),
## все высоты кратны ряду, поэтому швы сходятся на углах, у зубцов и у выступающих камней.

const ROW := 0.3
const DEEP := 7.0          # фундамент уходит под землю на столько: на склоне башня не висит
const DIM := 0.45          # открытость небу внутри башен

class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var tg := PackedFloat32Array()
	var ix := PackedInt32Array()

	func mesh_arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		if uv2.size() == v.size():
			a[Mesh.ARRAY_TEX_UV2] = uv2
		if tg.size() == v.size() * 4:
			a[Mesh.ARRAY_TANGENT] = tg
		a[Mesh.ARRAY_INDEX] = ix
		return a

enum { BOTH, NEAR, FAR }

var d: CastleDef
var rng := RandomNumberGenerator.new()
var near := {}                          # из чего → Buf
var far := {}
var hard := PackedVector3Array()        # треугольники столкновений
var solid := true                       # то, что строится сейчас, твёрдое?
var lod := BOTH
var lights: Array[Vector3] = []         # светлые комнаты: днём — свет из окон, вечером — тёплый
var panes: Array[Vector3] = []          # перед горящими окнами: пятно света на стене
var rooms: Array[Rect2] = []            # пол внутри: там нет травы и кочек (x, z)
var paths: Array = []                   # дорожки из плит: [откуда, куда, ширина] — трава там не растёт
var tops: Array[Vector3] = []           # верхние площадки, куда можно подняться
var gate := Vector3(0, 0, 20)           # середина ворот
var half := 20.0                        # половина стороны участка, м

static func build(def: CastleDef, extra := 0) -> CastleMesh:
	var m := CastleMesh.new()
	m.d = def
	m.rng.seed = hash([def.shape_seed, def.plan, extra])
	match def.plan:
		0: m._big()
		1: m._small()
		_: m._lone()
	return m

static func reach(plan: int) -> float:
	return [33.0, 21.0, 8.0][clampi(plan, 0, 2)]

# ───── ГРАНИ ─────

func _put(k: String, pts: PackedVector3Array, nn: PackedVector3Array, uv: PackedVector2Array, u: Vector3, col: Color) -> void:
	for i in 2:
		if lod == (FAR if i == 0 else NEAR):
			continue
		var set: Dictionary = near if i == 0 else far
		if not set.has(k):
			set[k] = Buf.new()
		var b: Buf = set[k]
		var q := b.v.size()
		b.v.append_array(pts)
		b.n.append_array(nn)
		b.uv.append_array(uv)
		var w := signf(nn[0].cross(u).y)
		if absf(nn[0].y) > 0.9:   # пол: v картинки — вдоль z
			w = signf(-nn[0].cross(u).z)
		if w == 0.0:
			w = 1.0
		var flip := (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(nn[0]) > 0.0
		for j in pts.size():
			b.c.append(col)
			b.tg.append(u.x)
			b.tg.append(u.y)
			b.tg.append(u.z)
			b.tg.append(w)
		for j in range(2, pts.size()):
			b.ix.append(q)
			b.ix.append(q + (j if flip else j - 1))
			b.ix.append(q + (j - 1 if flip else j))
	if solid and lod != NEAR:
		for j in range(2, pts.size()):
			hard.append_array([pts[0], pts[j - 1], pts[j]])

# плоский выпуклый многоугольник: рисунок ложится по метрам — на стене рядами, на полу по x и z
func _flat(k: String, pts: Array, n: Vector3, col := Color.WHITE, shift := Vector2.ZERO) -> void:
	var p := PackedVector3Array(pts)
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var u := Vector3.RIGHT
	var vd := Vector3.BACK
	if absf(n.y) < 0.9:
		u = Vector3.UP.cross(n).normalized()
		vd = -n.cross(u)
		if vd.y > 0.0:
			vd = -vd
	for q in p:
		nn.append(n)
		uv.append(Vector2(q.dot(u), -q.y if absf(n.y) < 0.35 else q.dot(vd)) + shift)
	_put(k, p, nn, uv, u, col)

func _tone(k := 0.06) -> Color:
	var a := 1.0 + rng.randf_range(-k, k)
	return Color(a * 0.93, a * 0.93, a * 0.93)

# камень-брусок: середина, оси (полуразмеры внутри), фаска. Без нижней/задней грани, если они спрятаны
func _brick(o: Vector3, x: Vector3, y: Vector3, z: Vector3, col: Color, bevel := 0.03, k := "stone", hide_y := false) -> void:
	var hx := x.length()
	var hy := y.length()
	var hz := z.length()
	var be := minf(bevel, minf(hx, minf(hy, hz)) * 0.5) if lod != FAR else 0.0
	var ex := x / hx
	var ey := y / hy
	var ez := z / hz
	var sh := Vector2(rng.randf(), rng.randf()) * 2.4
	# hide_y — камень зажат соседями сверху и снизу: этих граней не видно
	for ax: Array in [[ex, hx, ey, hy, ez, hz], [ey, hy, ez, hz, ex, hx], [ez, hz, ex, hx, ey, hy]]:
		if hide_y and ax[0] == ey:
			continue
		for s: float in [-1.0, 1.0]:
			var n: Vector3 = ax[0] * s
			var c: Vector3 = o + n * float(ax[1])
			var a: Vector3 = ax[2] * (float(ax[3]) - be)
			var b: Vector3 = ax[4] * (float(ax[5]) - be)
			_flat(k, [c - a - b, c + a - b, c + a + b, c - a + b], n, col, sh)
	if be <= 0.0:
		return
	var keep := solid
	solid = false
	var light := col.lightened(0.07)
	for ax: Array in [[ex, hx, ey, hy, ez, hz], [ey, hy, ez, hz, ex, hx], [ez, hz, ex, hx, ey, hy]]:
		if hide_y and ax[0] != ey:
			continue
		var g: Vector3 = ax[0] * (float(ax[1]) - be)
		for s: float in [-1.0, 1.0]:
			for t: float in [-1.0, 1.0]:
				var a: Vector3 = o + ax[2] * s * float(ax[3]) + ax[4] * t * (float(ax[5]) - be)
				var b: Vector3 = o + ax[2] * s * (float(ax[3]) - be) + ax[4] * t * float(ax[5])
				_flat(k, [a - g, a + g, b + g, b - g], (ax[2] * s + ax[4] * t).normalized(), light, sh)
	solid = keep

func _box(mn: Vector3, mx: Vector3, col := Color.WHITE, k := "stone", bevel := 0.03) -> void:
	var h := (mx - mn) * 0.5
	_brick(mn + h, Vector3(h.x, 0, 0), Vector3(0, h.y, 0), Vector3(0, 0, h.z), col, bevel, k)

# камень, выступающий из стены: p — середина на стене, u — вдоль, n — наружу
func _knob(p: Vector3, u: Vector3, n: Vector3, w: float, h: float, out: float, col: Color, k := "stone") -> void:
	var y := n.cross(u).normalized()
	if y.y < 0.0:
		y = -y
	var be := minf(0.035, out * 0.9)
	var a := u * w * 0.5
	var b := y * h * 0.5
	var a2 := a - u * be
	var b2 := b - y * be
	var f := p + n * out
	var sh := Vector2(rng.randf(), rng.randf()) * 2.4
	_flat(k, [f - a2 - b2, f + a2 - b2, f + a2 + b2, f - a2 + b2], n, col, sh)
	for s: float in [-1.0, 1.0]:
		_flat(k, [p + a * s - b, p + a * s + b, f + a2 * s + b2, f + a2 * s - b2], (u * s + n * 0.6).normalized(), col, sh)
		_flat(k, [p - a + b * s, p + a + b * s, f + a2 + b2 * s, f - a2 + b2 * s], (y * s + n * 0.6).normalized(), col.lightened(0.05) if s > 0.0 else col.darkened(0.12), sh)

# ───── ПРЯМЫЕ СТЕНЫ ─────

# одна сторона стены: от a до b (x, z), высоты y0–y1, n — куда смотрит. holes — [[от, до, низ, верх]] в метрах вдоль a→b
func _panel(a: Vector2, b: Vector2, y0: float, y1: float, n: Vector3, holes := [], open := 1.0, k := "brick") -> void:
	var ln := a.distance_to(b)
	var u2 := (b - a) / ln
	var xs: Array = [0.0, ln]
	var ys: Array = [y0, y1]
	for h: Array in holes:
		xs.append_array([h[0], h[1]])
		ys.append_array([clampf(h[2], y0, y1), clampf(h[3], y0, y1)])
	xs.sort()
	ys.sort()
	var at := func(x: float, y: float) -> Vector3: return Vector3(a.x + u2.x * x, y, a.y + u2.y * x)
	for i in range(1, xs.size()):
		if xs[i] - xs[i - 1] < 0.001:
			continue
		var from := -1.0
		for j in range(1, ys.size()):
			var mx := (float(xs[i]) + float(xs[i - 1])) * 0.5
			var my := (float(ys[j]) + float(ys[j - 1])) * 0.5
			var gap: bool = holes.any(func(h: Array) -> bool: return mx > h[0] and mx < h[1] and my > h[2] and my < h[3])
			if ys[j] - ys[j - 1] < 0.001 or gap:
				continue
			_flat(k, [at.call(xs[i - 1], ys[j - 1]), at.call(xs[i], ys[j - 1]), at.call(xs[i], ys[j]), at.call(xs[i - 1], ys[j])], n, Color(1, 1, 1, open))

# выступающие камни по стене: вразброс, по рядам кладки
func _knobs(a: Vector2, b: Vector2, y0: float, y1: float, n: Vector3, per := 0.55, skip := []) -> void:
	var keep := [lod, solid]
	lod = NEAR
	solid = false
	var ln := a.distance_to(b)
	var u2 := (b - a) / ln
	var u := Vector3(u2.x, 0, u2.y)
	for i in int(ln * (y1 - y0) * per):
		var w := rng.randf_range(0.34, 0.66)
		var x := rng.randf_range(w * 0.6, ln - w * 0.6)
		var y := (floorf(rng.randf_range(y0, y1 - ROW) / ROW) + 0.5) * ROW
		if skip.any(func(h: Array) -> bool: return x > h[0] - w and x < h[1] + w and y > h[2] - ROW and y < h[3] + ROW * 2.0):
			continue
		_knob(Vector3(a.x, y, a.y) + u * x, u, n, w, ROW - 0.02, rng.randf_range(0.025, 0.085), _tone(0.13))
	lod = keep[0]
	solid = keep[1]

# угловые камни: длинный и короткий через ряд. p — угол, u1 и u2 — вдоль обеих стен от угла
func _quoins(p: Vector2, u1: Vector2, u2: Vector2, y0: float, y1: float) -> void:
	var keep := [lod, solid]
	lod = NEAR
	solid = false
	var out := -(u1 + u2) * 0.05
	var i := 0
	var y := y0
	while y < y1 - 0.01:
		var l1 := 0.72 if i % 2 == 0 else 0.42
		var l2 := 0.42 if i % 2 == 0 else 0.72
		var c := p + out + u1 * l1 * 0.5 + u2 * l2 * 0.5
		var h := minf(ROW * 1.0, y1 - y)
		_brick(Vector3(c.x, y + h * 0.5, c.y), Vector3(u1.x, 0, u1.y) * l1 * 0.5, Vector3(0, h * 0.5 - 0.008, 0), Vector3(u2.x, 0, u2.y) * l2 * 0.5, _tone(0.09), 0.03, "stone", true)
		y += h
		i += 1
	lod = keep[0]
	solid = keep[1]

# пояс из тёсаного камня вдоль стены
func _band(a: Vector2, b: Vector2, y: float, n: Vector3, h := 0.24, out := 0.12) -> void:
	var u := Vector3(b.x - a.x, 0, b.y - a.y)
	var ln := u.length()
	u /= ln
	var m := (a + b) * 0.5
	var keep := solid
	solid = false
	# верх скошен: вода стекает
	var p0 := Vector3(m.x, y, m.y)
	var e := u * (ln * 0.5 + out)
	_flat("stone", [p0 - e + n * out, p0 + e + n * out, p0 + e + n * out + Vector3(0, h * 0.6, 0), p0 - e + n * out + Vector3(0, h * 0.6, 0)], n)
	_flat("stone", [p0 - e + n * out + Vector3(0, h * 0.6, 0), p0 + e + n * out + Vector3(0, h * 0.6, 0), p0 + e + Vector3(0, h, 0), p0 - e + Vector3(0, h, 0)], (n + Vector3.UP).normalized())
	_flat("stone", [p0 - e, p0 + e, p0 + e + n * out, p0 - e + n * out], Vector3.DOWN, Color(0.7, 0.7, 0.7, 0.7))
	solid = keep

# ───── АРКИ, ОКНА, ДВЕРИ ─────

# стрельчатая арка: точки от левой пяты через вершину к правой (x, y от середины и уровня пят)
static func _ogive(hw: float, rise: float, n := 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	var r := (hw * hw + rise * rise) / (2.0 * hw)          # радиус дуги с центром на линии пят
	var a1 := atan2(rise, r - hw)
	for i in n + 1:
		var a := a1 * float(i) / float(n)
		out.append(Vector2(-hw + r - r * cos(a), r * sin(a)))
	for i in range(n - 1, -1, -1):
		out.append(Vector2(-out[i].x, out[i].y))
	return out

# заполнить прямоугольный проём сверху до арки: обе стороны стены и свод. c — середина проёма внизу, y пят и верха — от земли
func _arch(c: Vector3, u: Vector3, n: Vector3, hw: float, spring: float, top: float, thick: float, open := DIM) -> void:
	var pts := _ogive(hw, top - spring - 0.15, 7)
	for i in range(1, pts.size()):
		var a := c + u * pts[i - 1].x
		var b := c + u * pts[i].x
		a.y = spring + pts[i - 1].y
		b.y = spring + pts[i].y
		var at := Vector3(a.x, top, a.z)
		var bt := Vector3(b.x, top, b.z)
		_flat("brick", [a, b, bt, at], n)
		_flat("brick", [a - n * thick, b - n * thick, bt - n * thick, at - n * thick], -n, Color(1, 1, 1, open))
		var nn := (b - a).cross(n).normalized()
		if nn.y > 0.0:
			nn = -nn
		_flat("stone", [a, b, b - n * thick, a - n * thick], nn, Color(0.85, 0.85, 0.85, open))

# резная рама из отдельных камней вокруг арки. sill — низ, false-дно у дверей
func _frame(c: Vector3, u: Vector3, n: Vector3, hw: float, y0: float, spring: float, rise: float, wide := 0.3, out := 0.14, lip := true) -> void:
	var keep := [lod, solid]
	solid = false
	# столбики
	for s: float in [-1.0, 1.0]:
		var y := y0
		var i := 0
		while y < spring - 0.01:
			var h := minf(ROW * (2.0 if i % 2 == 0 else 1.0), spring - y)
			var w := wide * (1.0 if i % 2 == 0 else 1.45)
			_knob(Vector3(c.x, y + h * 0.5, c.z) + u * s * (hw + w * 0.5), u, n, w, h - 0.015, out, _tone(0.07))
			y += h
			i += 1
	# клинья арки
	var a := _ogive(hw, rise, 5)
	var b := _ogive(hw + wide, rise + wide * 1.25, 5)
	var rad := Vector3(0, 0, 0)
	for i in range(1, a.size()):
		var q: Array[Vector3] = []
		for e: Vector2 in [a[i - 1], a[i], b[i], b[i - 1]]:
			q.append(Vector3(c.x, spring + e.y, c.z) + u * e.x + n * out)
		var mid := (q[0] + q[1] + q[2] + q[3]) * 0.25
		for j in 4:
			q[j] = mid + (q[j] - mid) * 0.965
		var col := _tone(0.08)
		_flat("stone", [q[0], q[1], q[2], q[3]], n, col, Vector2(rng.randf(), rng.randf()))
		for e: Array in [[0, 1, -1.0], [2, 3, 1.0]]:
			rad = (q[2] + q[3] - q[0] - q[1]).normalized() * float(e[2])
			_flat("stone", [q[e[0]], q[e[1]], q[e[1]] - n * out, q[e[0]] - n * out], rad, col.darkened(0.15) if e[2] < 0.0 else col)
	# наружная кромка-слезник над аркой
	if lip and lod != FAR:
		lod = NEAR
		var e2 := _ogive(hw + wide + 0.1, rise + wide * 1.25 + 0.12, 6)
		for i in range(1, e2.size()):
			var p := Vector3(c.x, spring + e2[i - 1].y, c.z) + u * e2[i - 1].x
			var r := Vector3(c.x, spring + e2[i].y, c.z) + u * e2[i].x
			var dir := (r - p).normalized()
			var up := n.cross(dir)
			if up.y < 0.0:
				up = -up
			_brick((p + r) * 0.5 + n * (out * 0.5 + 0.05), dir * (p.distance_to(r) * 0.5 + 0.01), up * 0.055, n * (out * 0.5 + 0.05), _tone(0.05), 0.02)
	lod = keep[0]
	solid = keep[1]

# стрельчатое окно: рама, подоконник, тёмное стекло с переплётом. c — середина подоконника на стене
func _lancet(c: Vector3, n: Vector3, w: float, h: float, twin := false, sure := false) -> void:
	var u := Vector3.UP.cross(n).normalized()
	var hw := w * 0.5
	var rise := w * 0.95
	var spring := c.y + h - rise
	var on := 1.0 if rng.randf() < d.lit or sure and d.lit > 0.0 else 0.0   # sure — над воротами горит всегда
	var keep := solid
	solid = false
	var pts := [c - u * hw + n * 0.02, c + u * hw + n * 0.02]
	var og := _ogive(hw, rise, 5)
	for i in range(og.size() - 1, -1, -1):
		pts.append(Vector3(c.x, spring + og[i].y, c.z) + u * og[i].x + n * 0.02)
	_flat("glass", pts, n, Color(on, 0, 0, 1))
	_frame(c, u, n, hw, c.y, spring, rise, 0.24, 0.17)
	_knob(Vector3(c.x, c.y - 0.12, c.z), u, n, w + 0.85, 0.24, 0.26, _tone(0.05))
	if twin or w > 1.1:
		# средник и розетка сверху
		_knob(Vector3(c.x, (c.y + spring + rise * 0.25) * 0.5, c.z), u, n, 0.13, spring - c.y + rise * 0.25, 0.12, _tone(0.05))
		for s: float in [-1.0, 1.0]:
			var a := _ogive(hw * 0.5, rise * 0.5, 4)
			for i in range(1, a.size()):
				var p := Vector3(c.x, spring - 0.1 + a[i - 1].y, c.z) + u * (a[i - 1].x + s * hw * 0.5) + n * 0.06
				var q := Vector3(c.x, spring - 0.1 + a[i].y, c.z) + u * (a[i].x + s * hw * 0.5) + n * 0.06
				var dir := (q - p).normalized()
				_brick((p + q) * 0.5, dir * (p.distance_to(q) * 0.5 + 0.01), n.cross(dir) * 0.045, n * 0.06, _tone(0.05), 0.0)
	if on > 0.0:
		panes.append(c + n * 0.9 + Vector3(0, h * 0.45, 0))
	solid = keep

# бойница: узкая тёмная щель в раме
func _slit(c: Vector3, n: Vector3, h := 1.5) -> void:
	var u := Vector3.UP.cross(n).normalized()
	var keep := solid
	solid = false
	_flat("dark", [c - u * 0.09 + n * 0.015, c + u * 0.09 + n * 0.015, c + u * 0.09 + n * 0.015 + Vector3(0, h, 0), c - u * 0.09 + n * 0.015 + Vector3(0, h, 0)], n)
	_flat("dark", [c - u * 0.26 + n * 0.016 + Vector3(0, h * 0.42, 0), c + u * 0.26 + n * 0.016 + Vector3(0, h * 0.42, 0), c + u * 0.26 + n * 0.016 + Vector3(0, h * 0.54, 0), c - u * 0.26 + n * 0.016 + Vector3(0, h * 0.54, 0)], n)
	var kl := lod
	lod = NEAR
	for s: float in [-1.0, 1.0]:
		_knob(c + u * s * 0.24 + Vector3(0, h * 0.21, 0), u, n, 0.28, h * 0.42 - 0.02, 0.07, _tone())
		_knob(c + u * s * 0.24 + Vector3(0, h * 0.77, 0), u, n, 0.28, h * 0.46 - 0.02, 0.07, _tone())
		_knob(c + u * s * 0.35 + Vector3(0, h * 0.48, 0), u, n, 0.18, h * 0.12, 0.07, _tone())
	_knob(c + Vector3(0, h + 0.13, 0), u, n, 0.86, 0.26, 0.10, _tone())
	_knob(c - Vector3(0, 0.11, 0), u, n, 0.86, 0.22, 0.12, _tone())
	lod = kl
	solid = keep

# ───── КРУГЛЫЕ БАШНИ ─────

static func _dir(a: float) -> Vector3:
	return Vector3(sin(a), 0, cos(a))      # угол 0 — вперёд (+z), растёт вправо (+x)

# стена вращения. prof — [Vector2(радиус, высота)] снизу вверх; inside — смотрит внутрь; holes — [[угол, полуширина (рад), низ, верх]]
# rim — высоты по граням (обломанный верх) или пусто
func _drum(c: Vector2, prof: Array, angs: PackedFloat32Array, inside := false, holes := [], rim := PackedFloat32Array(), k := "brick", open := 1.0, uref := 0.0) -> void:
	var o := Vector3(c.x, 0, c.y)
	var rr := uref
	if rr <= 0.0:
		for p: Vector2 in prof:
			rr = maxf(rr, p.x)
	var tile: float = {"brick": 3.6, "slate": 3.0}.get(k, 2.4)
	var per := maxf(1.0, roundf(TAU * rr / tile)) * tile / TAU       # метров рисунка на радиан: целое число картинок по кругу
	var rows: Array = [prof[0]]
	for i in range(1, prof.size()):
		var p0: Vector2 = prof[i - 1]
		var p1: Vector2 = prof[i]
		var cut: Array = []
		for h: Array in holes:
			for y: float in [h[2], h[3]]:
				if y > p0.y + 0.001 and y < p1.y - 0.001:
					cut.append(y)
		cut.sort()
		for y: float in cut:
			rows.append(Vector2(lerpf(p0.x, p1.x, (y - p0.y) / (p1.y - p0.y)), y))
		rows.append(p1)
	var sg := -1.0 if inside else 1.0
	var along := 0.0
	for i in range(1, rows.size()):
		var r0: Vector2 = rows[i - 1]
		var r1: Vector2 = rows[i]
		var ln := r0.distance_to(r1)
		if ln < 0.0005:
			continue
		var steep := absf(r1.y - r0.y) / ln
		var up := Vector2(r1.y - r0.y, r0.x - r1.x) / ln      # нормаль в плоскости (радиус, высота)
		for j in angs.size() - 1:
			var a0 := angs[j]
			var a1 := angs[j + 1]
			var am := (a0 + a1) * 0.5
			var ym := (r0.y + r1.y) * 0.5
			var gap := false
			for h: Array in holes:
				if absf(wrapf(am - float(h[0]), -PI, PI)) < float(h[1]) and ym > float(h[2]) and ym < float(h[3]):
					gap = true
			if gap:
				continue
			var t1 := r1
			if not rim.is_empty():
				if rim[j] <= r0.y + 0.001:
					continue
				if rim[j] < r1.y:
					t1 = Vector2(lerpf(r0.x, r1.x, (rim[j] - r0.y) / (r1.y - r0.y)), rim[j])
			var d0 := _dir(a0)
			var d1 := _dir(a1)
			var v0 := -r0.y if steep > 0.6 and k == "brick" else -along
			var v1 := -t1.y if steep > 0.6 and k == "brick" else -(along + r0.distance_to(t1))
			var n0 := ((d0 * up.x) + Vector3(0, up.y, 0)) * sg
			var n1 := ((d1 * up.x) + Vector3(0, up.y, 0)) * sg
			var dirm := _dir(am)
			var u := Vector3.UP.cross(dirm) * sg
			var pts := PackedVector3Array([o + d0 * r0.x + Vector3(0, r0.y, 0), o + d1 * r0.x + Vector3(0, r0.y, 0), o + d1 * t1.x + Vector3(0, t1.y, 0), o + d0 * t1.x + Vector3(0, t1.y, 0)])
			if t1.x < 0.001:
				pts = PackedVector3Array([pts[0], pts[1], pts[2]])
			var uv := PackedVector2Array([Vector2(a0 * per * sg, v0), Vector2(a1 * per * sg, v0), Vector2(a1 * per * sg, v1), Vector2(a0 * per * sg, v1)])
			var nn := PackedVector3Array([n0, n1, n1, n0])
			if pts.size() == 3:
				uv.resize(3)
				nn.resize(3)
			# порядок вершин: _put сверяет его с нормалью
			_put(k, pts, nn, uv, u, Color(1, 1, 1, open))
		along += ln

# углы граней: ровные плюс края проёмов
static func _angles(sides: int, holes := [], turn := 0.0) -> PackedFloat32Array:
	var out: Array = []
	for i in sides:
		var a := turn + TAU * float(i) / float(sides)
		var ok := true
		for h: Array in holes:
			if absf(wrapf(a - float(h[0]), -PI, PI)) < float(h[1]) + 0.04:
				ok = false
		if ok:
			out.append(fposmod(a, TAU))
	for h: Array in holes:
		out.append(fposmod(float(h[0]) - float(h[1]), TAU))
		out.append(fposmod(float(h[0]) + float(h[1]), TAU))
	out.sort()
	out.append(float(out[0]) + TAU)
	return PackedFloat32Array(out)

# плоское кольцо или круг (r0 = 0); up — вверх смотрит или вниз
func _ring(c: Vector2, r0: float, r1: float, y: float, angs: PackedFloat32Array, up := true, k := "flags", col := Color.WHITE) -> void:
	for j in angs.size() - 1:
		var a := _dir(angs[j])
		var b := _dir(angs[j + 1])
		var o := Vector3(c.x, y, c.y)
		if r0 < 0.001:
			_flat(k, [o, o + a * r1, o + b * r1], Vector3.UP if up else Vector3.DOWN, col)
		else:
			_flat(k, [o + a * r0, o + a * r1, o + b * r1, o + b * r0], Vector3.UP if up else Vector3.DOWN, col)

# проём в круглой стене: откосы, порог, верх, арка и рама
func _portal(c: Vector2, a: float, hw: float, ro: float, ri: float, y0: float, y1: float, out_frame := true, in_dim := DIM) -> void:
	var o := Vector3(c.x, 0, c.y)
	for s: float in [-1.0, 1.0]:
		var w := _dir(a + s * hw)
		var n := _dir(a + s * hw - s * PI * 0.5)
		_flat("brick", [o + w * ri + Vector3(0, y0, 0), o + w * ro + Vector3(0, y0, 0), o + w * ro + Vector3(0, y1, 0), o + w * ri + Vector3(0, y1, 0)], n, Color(1, 1, 1, 0.65))
	var l := _dir(a - hw)
	var r := _dir(a + hw)
	_flat("flags", [o + l * ri + Vector3(0, y0, 0), o + l * ro + Vector3(0, y0, 0), o + r * ro + Vector3(0, y0, 0), o + r * ri + Vector3(0, y0, 0)], Vector3.UP, Color(1, 1, 1, 0.75))
	_flat("stone", [o + l * ri + Vector3(0, y1, 0), o + l * ro + Vector3(0, y1, 0), o + r * ro + Vector3(0, y1, 0), o + r * ri + Vector3(0, y1, 0)], Vector3.DOWN, Color(0.8, 0.8, 0.8, 0.5))
	# арка: плоская вставка между краями проёма
	var n := _dir(a)
	var u := Vector3.UP.cross(n)
	var w2 := sin(hw) * ro
	var m := o + n * cos(hw) * ro
	var rise := minf(w2 * 1.1, (y1 - y0) * 0.45)
	_arch(m, u, n, w2, y1 - rise - 0.15, y1, (ro - ri) * cos(hw), 0.5)
	if out_frame:
		_frame(o + n * (ro - 0.06), u, n, w2 * 0.98, y0, y1 - rise - 0.15, rise, 0.32, 0.2)

func _ring_knobs(c: Vector2, r: float, y0: float, y1: float, per := 0.5, skip := []) -> void:
	var keep := [lod, solid]
	lod = NEAR
	solid = false
	var o := Vector3(c.x, 0, c.y)
	for i in int(TAU * r * (y1 - y0) * per):
		var a := rng.randf() * TAU
		var y := (floorf(rng.randf_range(y0, y1 - ROW) / ROW) + 0.5) * ROW
		var w := rng.randf_range(0.34, 0.62)
		if skip.any(func(h: Array) -> bool: return absf(wrapf(a - float(h[0]), -PI, PI)) < float(h[1]) + 0.5 / r + 0.06 and y > float(h[2]) - 0.5 and y < float(h[3]) + 0.8):
			continue
		var n := _dir(a)
		_knob(o + n * (r - 0.012) + Vector3(0, y, 0), Vector3.UP.cross(n), n, w, ROW - 0.02, rng.randf_range(0.03, 0.09), _tone(0.13))
	lod = keep[0]
	solid = keep[1]

func _ring_band(c: Vector2, r: float, y: float, angs: PackedFloat32Array, h := 0.24, out := 0.13) -> void:
	var keep := solid
	solid = false
	_drum(c, [Vector2(r - 0.02, y), Vector2(r + out, y), Vector2(r + out, y + h * 0.6), Vector2(r - 0.02, y + h)], angs, false, [], PackedFloat32Array(), "stone")
	solid = keep

# изогнутый брус по дуге
func _arc(c: Vector2, r0: float, r1: float, a0: float, a1: float, y0: float, y1: float, k := "brick", n := 2, col := Color.WHITE) -> void:
	var o := Vector3(c.x, 0, c.y)
	for i in n:
		var a := _dir(lerpf(a0, a1, float(i) / n))
		var b := _dir(lerpf(a0, a1, float(i + 1) / n))
		var m := (a + b).normalized()
		var lo := Vector3(0, y0, 0)
		var hi := Vector3(0, y1, 0)
		_flat(k, [o + a * r1 + lo, o + b * r1 + lo, o + b * r1 + hi, o + a * r1 + hi], m, col)
		_flat(k, [o + a * r0 + lo, o + b * r0 + lo, o + b * r0 + hi, o + a * r0 + hi], -m, col)
		_flat("stone", [o + a * r0 + hi, o + b * r0 + hi, o + b * r1 + hi, o + a * r1 + hi], Vector3.UP, col)
		_flat(k, [o + a * r0 + lo, o + b * r0 + lo, o + b * r1 + lo, o + a * r1 + lo], Vector3.DOWN, col.darkened(0.3))
	for e: Array in [[a0, -1.0], [a1, 1.0]]:
		var w := _dir(e[0])
		_flat(k, [o + w * r0 + Vector3(0, y0, 0), o + w * r1 + Vector3(0, y0, 0), o + w * r1 + Vector3(0, y1, 0), o + w * r0 + Vector3(0, y1, 0)], _dir(float(e[0]) + PI * 0.5) * float(e[1]), col)

# венец башни: кронштейны, нависающий парапет, зубцы. Возвращает наружный радиус
func _crown(c: Vector2, r: float, ri: float, y: float, sides: int, broken := 0.0, tall_merlon := 0.9) -> float:
	var ro := r + 0.42
	var n := maxi(6, int(round(TAU * ro / 1.85)))
	var o := Vector3(c.x, 0, c.y)
	var keep := [lod, solid]
	solid = false
	lod = NEAR if keep[0] == BOTH else keep[0]
	# кронштейны в две ступени, между ними арочки-тени
	for i in n * 2:
		var w := _dir(TAU * float(i) / float(n * 2))
		var u := Vector3.UP.cross(w)
		_brick(o + w * (r + 0.09) + Vector3(0, y - 0.62, 0), u * 0.15, Vector3(0, 0.13, 0), w * 0.11, _tone(), 0.0)
		_brick(o + w * (r + 0.19) + Vector3(0, y - 0.35, 0), u * 0.16, Vector3(0, 0.14, 0), w * 0.21, _tone(), 0.0)
	lod = keep[0]
	solid = keep[1]
	var angs := _angles(sides)
	_ring(c, r - 0.05, ro, y - 0.21, angs, false, "stone", Color(0.6, 0.6, 0.6, 0.55))
	_drum(c, [Vector2(ro, y - 0.21), Vector2(ro, y + 0.9)], angs)
	_drum(c, [Vector2(ro - 0.42, y), Vector2(ro - 0.42, y + 0.9)], angs, true)
	_ring(c, ro - 0.42, ro, y + 0.9, angs, true, "stone")
	_ring_band(c, ro, y + 0.66, angs, 0.2, 0.07)
	for i in n:
		if rng.randf() < broken * 0.75:
			continue
		var a := TAU * (float(i) + 0.5) / float(n)
		var hw := 0.52 / ro
		var h := tall_merlon * (1.0 if rng.randf() > broken * 0.6 else rng.randf_range(0.35, 0.8))
		h = snappedf(h, ROW)
		_arc(c, ro - 0.42, ro, a - hw, a + hw, y + 0.9, y + 0.9 + h)
		if h >= tall_merlon - 0.01:
			_arc(c, ro - 0.48, ro + 0.06, a - hw - 0.05 / ro, a + hw + 0.05 / ro, y + 0.9 + h, y + 1.03 + h, "stone", 2, _tone(0.05))
	return ro

# острая крыша со слегка отогнутым краем, шпилем и вымпелом
func _spire(c: Vector2, r: float, y: float, h: float, sides: int, flag := true) -> void:
	var keep := solid
	var angs := _angles(sides)
	var prof: Array = [Vector2(r + 0.42, y - 0.30), Vector2(r + 0.05, y + 0.22), Vector2(r * 0.80, y + h * 0.16), Vector2(r * 0.52, y + h * 0.42), Vector2(r * 0.25, y + h * 0.71), Vector2(0.09, y + h * 0.965)]
	_drum(c, prof, angs, false, [], PackedFloat32Array(), "slate", 1.0, r)
	solid = false
	_ring(c, maxf(r - 0.5, 0.1), r + 0.42, y - 0.31, angs, false, "wood", Color(0.5, 0.46, 0.42, 0.55))
	var top := Vector3(c.x, y + h * 0.95, c.y)
	_lathe(top, [Vector2(0.17, 0.0), Vector2(0.2, 0.12), Vector2(0.09, 0.3), Vector2(0.06, 0.5), Vector2(0.16, 0.66), Vector2(0.16, 0.8), Vector2(0.05, 0.95), Vector2(0.03, 1.9), Vector2(0.0, 2.5)], 8, "metal", Color(0.55, 0.57, 0.62))
	if flag and d.banners:
		_pennant(top + Vector3(0, 1.05, 0), rng.randf_range(1.6, 2.4), 0.62)
	# слуховое окошко
	if r > 2.6 and lod != FAR:
		for i in 2:
			var a := rng.randf() * TAU
			var n := _dir(a)
			var u := Vector3.UP.cross(n)
			var p := Vector3(c.x, y + h * 0.15, c.y) + n * r * 0.80
			_flat("dark", [p - u * 0.2 + n * 0.32, p + u * 0.2 + n * 0.32, p + u * 0.2 + n * 0.32 + Vector3(0, 0.62, 0), p + n * 0.32 + Vector3(0, 0.86, 0), p - u * 0.2 + n * 0.32 + Vector3(0, 0.62, 0)], n)
			for s: float in [-1.0, 1.0]:
				_flat("slate", [p + n * 0.45 + Vector3(0, 1.12, 0), p - n * 0.9 + Vector3(0, 1.12, 0), p - n * 0.9 + u * s * 0.42 + Vector3(0, 0.5, 0), p + n * 0.45 + u * s * 0.42 + Vector3(0, 0.5, 0)], (u * s + Vector3.UP * 0.7).normalized())
				_flat("stone", [p + u * s * 0.31 + n * 0.33, p + u * s * 0.31 - n * 0.8, p + u * s * 0.31 - n * 0.8 + Vector3(0, 0.66, 0), p + u * s * 0.31 + n * 0.33 + Vector3(0, 0.66, 0)], u * s)
				_flat("stone", [p + u * s * 0.2 + n * 0.325, p + u * s * 0.32 + n * 0.325, p + u * s * 0.32 + n * 0.325 + Vector3(0, 0.66, 0), p + u * s * 0.2 + n * 0.325 + Vector3(0, 0.66, 0)], n)
	solid = keep

# тело вращения без картинки кладки: шпили, статуи, чаши
func _lathe(o: Vector3, rows: Array, sides: int, k: String, col: Color, sq := Vector2.ONE, turn := 0.0) -> void:
	for i in range(1, rows.size()):
		var a: Vector2 = rows[i - 1]
		var b: Vector2 = rows[i]
		var ln := maxf(a.distance_to(b), 0.001)
		var up := Vector2(b.y - a.y, a.x - b.x) / ln
		for j in sides:
			var d0 := _dir(turn + TAU * float(j) / sides) * Vector3(sq.x, 1, sq.y)
			var d1 := _dir(turn + TAU * float(j + 1) / sides) * Vector3(sq.x, 1, sq.y)
			var n0 := (_dir(turn + TAU * float(j) / sides) * Vector3(sq.y, 1, sq.x) * up.x + Vector3(0, up.y, 0)).normalized()
			var n1 := (_dir(turn + TAU * float(j + 1) / sides) * Vector3(sq.y, 1, sq.x) * up.x + Vector3(0, up.y, 0)).normalized()
			var pts: Array = [o + d0 * a.x + Vector3(0, a.y, 0), o + d1 * a.x + Vector3(0, a.y, 0), o + d1 * b.x + Vector3(0, b.y, 0), o + d0 * b.x + Vector3(0, b.y, 0)]
			var nn := [n0, n1, n1, n0]
			var uv := [Vector2(j, 0), Vector2(j + 1, 0), Vector2(j + 1, 0), Vector2(j, 0)]
			var w := TAU * maxf(a.x, b.x) / sides
			for q in 4:
				uv[q] = Vector2((float(j) + (1.0 if q in [1, 2] else 0.0)) * w, -(a.y if q < 2 else b.y))
			if a.x < 0.001:
				pts.remove_at(0); nn.remove_at(0); uv.remove_at(0)
			elif b.x < 0.001:
				pts.remove_at(3); nn.remove_at(3); uv.remove_at(3)
			if pts.size() < 3 or (pts[1] - pts[0]).cross(pts[2] - pts[0]).length() < 1e-7:
				continue
			_put(k, PackedVector3Array(pts), PackedVector3Array(nn), PackedVector2Array(uv), Vector3.UP.cross(_dir(turn + TAU * (float(j) + 0.5) / sides)), col)

# башня целиком. o: doors — [[угол, полуширина м, низ, верх]], hollow — пустая внутри с y, roof — высота крыши (0 — зубцы),
# broken — насколько обломана, slits — бойницы, wins — окна
func _tower(c: Vector2, r: float, h: float, o := {}) -> void:
	var sides := maxi(16, int(round(r * 5.2)))
	h = snappedf(h, ROW)
	var broken: float = o.get("broken", 0.0)
	var doors: Array = []
	for q: Array in o.get("doors", []):
		doors.append([q[0], float(q[1]) / r, q[2], q[3]])
	var angs := _angles(sides, doors)
	var ri: float = r - float(o.get("wall", 0.95))
	var foot := [Vector2(r + 0.95, -DEEP), Vector2(r + 0.62, 0.0), Vector2(r + 0.5, 0.6), Vector2(r, 2.1)] if not o.get("plain", false) else [Vector2(r, -DEEP)]
	if doors.any(func(q: Array) -> bool: return float(q[2]) < 2.0):
		foot = [Vector2(r + 0.12, -DEEP), Vector2(r, 0.0)]
	var rim := PackedFloat32Array()
	if broken > 0.0:
		# верх обломан: с одной стороны стена выше, край ступенями по рядам
		var a0 := rng.randf() * TAU
		var w := 0.0
		for j in angs.size() - 1:
			var am := (angs[j] + angs[j + 1]) * 0.5
			var t := 0.5 + 0.5 * cos(am - a0)
			w = lerpf(w, rng.randf_range(-1.0, 1.0), 0.65)
			rim.append(snappedf(h * lerpf(1.0, lerpf(1.0, 0.45, broken), pow(1.0 - t, 1.3)) + w * 1.1, ROW))
	_drum(c, foot + [Vector2(r, h)], angs, false, doors, rim)
	var hollow: float = o.get("hollow", h if broken <= 0.0 else h * 0.3)
	if hollow < h:
		_drum(c, [Vector2(ri, hollow), Vector2(ri, h)], angs, true, doors, rim, "brick", 0.8 if broken > 0.0 else DIM, r)
		_ring(c, 0.0, ri, hollow, angs, true, "flags", Color(1, 1, 1, 0.8 if broken > 0.0 else DIM))
	for q: Array in doors:
		_portal(c, q[0], q[1], r, ri, q[2], q[3])
	if broken > 0.0:
		_rim(c, ri, r, angs, rim)
	else:
		var floor_open: Array = o.get("hatch", [])
		if floor_open.is_empty():
			_ring(c, 0.0, r + 0.1, h, angs)
			if hollow < h - 1.0:
				_ring(c, 0.0, ri, h - 0.3, angs, false, "wood", Color(0.6, 0.55, 0.5, DIM))
		var ro := _crown(c, r, ri, h, sides, float(o.get("chip", 0.0)))
		var rf: float = o.get("roof", 0.0)
		if rf > 0.0:
			# крыша стоит внутри парапета на низком барабане
			var rr := r - 0.25 if o.get("inner", true) else ro
			_drum(c, [Vector2(rr - 0.15, h), Vector2(rr - 0.15, h + 1.5)], angs)
			_spire(c, rr, h + 1.55, rf, sides, o.get("flag", true))
	for y: float in o.get("bands", []):
		_ring_band(c, r, y, angs)
	_ring_knobs(c, r, 2.1, h * (0.5 if broken > 0.0 else 1.0) - 0.8, 0.5, doors)
	var cc := Vector3(c.x, 0, c.y)
	for s: Array in o.get("slits", []):
		_slit(cc + _dir(s[0]) * (r - 0.01) + Vector3(0, s[1], 0), _dir(s[0]))
	for s: Array in o.get("wins", []):
		_lancet(cc + _dir(s[0]) * (r * cos(float(s[2]) * 0.5 / r) - 0.03) + Vector3(0, s[1], 0), _dir(s[0]), s[2], s[3], false, s.size() > 4)

# обломанный край: верх стены и ступени между гранями
func _rim(c: Vector2, ri: float, ro: float, angs: PackedFloat32Array, rim: PackedFloat32Array) -> void:
	var o := Vector3(c.x, 0, c.y)
	var m := rim.size()
	for j in m:
		var a := _dir(angs[j])
		var b := _dir(angs[j + 1])
		var y := Vector3(0, rim[j], 0)
		_flat("stone", [o + a * ri + y, o + a * ro + y, o + b * ro + y, o + b * ri + y], Vector3.UP)
		var k := (j + 1) % m
		if absf(rim[k] - rim[j]) > 0.01:
			var lo := Vector3(0, minf(rim[j], rim[k]), 0)
			var hi := Vector3(0, maxf(rim[j], rim[k]), 0)
			var n := _dir(angs[j + 1] + PI * 0.5) * (1.0 if rim[j] > rim[k] else -1.0)
			_flat("brick", [o + b * ri + lo, o + b * ro + lo, o + b * ro + hi, o + b * ri + hi], n)
		# отдельные камни на изломе
		if rng.randf() < 0.55:
			var t := rng.randf_range(0.25, 0.75)
			var w := _dir(lerpf(angs[j], angs[j + 1], t))
			var kl := lod
			lod = NEAR
			_brick(o + w * rng.randf_range(ri + 0.25, ro - 0.22) + y + Vector3(0, 0.13, 0), Vector3.UP.cross(w) * rng.randf_range(0.2, 0.33), Vector3(0, 0.145, 0), w * rng.randf_range(0.17, 0.26), _tone(0.1))
			lod = kl

# винтовая лестница: столб, ступени, под ногами — ровный спуск
func _spiral(c: Vector2, rn: float, ro: float, y0: float, y1: float, pitch: float, a_end: float) -> void:
	var keep := [lod, solid]
	var turns := (y1 - y0) / pitch
	var n := int(round((y1 - y0) / 0.2))
	var da := turns * TAU / float(n)
	var dy := (y1 - y0) / float(n)
	var o := Vector3(c.x, 0, c.y)
	var a_start := a_end - turns * TAU
	solid = true
	lod = BOTH
	_drum(c, [Vector2(rn, y0 - 0.5), Vector2(rn, y1 + 1.0)], _angles(12), false, [], PackedFloat32Array(), "stone", DIM + 0.1)
	_ring(c, 0.0, rn + 0.06, y1 + 1.0, _angles(12), true, "stone")
	lod = NEAR
	for i in n:
		var a := a_start + da * i
		var p := _dir(a)
		var q := _dir(a + da)
		var y := y0 + dy * (i + 1)
		var shade := Color(1, 1, 1, lerpf(DIM, 1.0, smoothstep(y1 - 4.0, y1, y)))
		solid = false
		_flat("stone", [o + p * rn + Vector3(0, y, 0), o + p * ro + Vector3(0, y, 0), o + q * ro + Vector3(0, y, 0), o + q * rn + Vector3(0, y, 0)], Vector3.UP, shade, Vector2(i * 0.37, i * 0.21))
		_flat("stone", [o + p * rn + Vector3(0, y - dy, 0), o + p * ro + Vector3(0, y - dy, 0), o + p * ro + Vector3(0, y, 0), o + p * rn + Vector3(0, y, 0)], _dir(a - PI * 0.5), shade.darkened(0.12))
		# снизу гладкий скат
		var nn := (p * ro - q * ro + Vector3(0, -dy, 0)).cross(p)
		nn = nn.normalized() * (-1.0 if nn.y > 0.0 else 1.0)
		_flat("stone", [o + p * rn + Vector3(0, y - dy - 0.3, 0), o + p * ro + Vector3(0, y - dy - 0.3, 0), o + q * ro + Vector3(0, y - 0.3, 0), o + q * rn + Vector3(0, y - 0.3, 0)], nn, Color(0.8, 0.8, 0.8, shade.a * 0.8))
		# по чему идёт герой: ровный подъём, без ступенек
		for t: Array in [[p, rn, p, ro, q, ro], [p, rn, q, ro, q, rn]]:
			hard.append_array([o + t[0] * t[1] + Vector3(0, y - dy + (dy if t[0] == q else 0.0), 0), o + t[2] * t[3] + Vector3(0, y - dy + (dy if t[2] == q else 0.0), 0), o + t[4] * t[5] + Vector3(0, y, 0)])
	lod = keep[0]
	solid = keep[1]

# ───── ПРЯМОУГОЛЬНОЕ: ЗУБЦЫ, КРЫШИ, КОНТРФОРСЫ ─────

# зубцы вдоль a→b: парапет наружу от стены на кронштейнах. n — наружу
func _battle(a: Vector2, b: Vector2, y: float, n: Vector3, broken := 0.0, jut := 0.3) -> void:
	var ln := a.distance_to(b)
	var u2 := (b - a) / ln
	var u := Vector3(u2.x, 0, u2.y)
	var o := Vector3(a.x, 0, a.y)
	var keep := [lod, solid]
	if jut > 0.0:
		lod = NEAR
		solid = false
		var m := maxi(2, int(ln / 0.92))
		for i in m:
			var p := o + u * ln * (float(i) + 0.5) / m
			_brick(p + n * jut * 0.28 + Vector3(0, y - 0.60, 0), u * 0.15, Vector3(0, 0.13, 0), n * jut * 0.32, _tone(), 0.0)
			_brick(p + n * jut * 0.52 + Vector3(0, y - 0.34, 0), u * 0.16, Vector3(0, 0.14, 0), n * jut * 0.54, _tone(), 0.0)
		lod = keep[0]
	solid = keep[1]
	var th := 0.42
	var f := n * jut
	var g := n * (jut - th)
	var e := u * ln
	_flat("stone", [o + Vector3(0, y - 0.21, 0), o + e + Vector3(0, y - 0.21, 0), o + e + f + Vector3(0, y - 0.21, 0), o + f + Vector3(0, y - 0.21, 0)], Vector3.DOWN, Color(0.6, 0.6, 0.6, 0.6))
	_flat("brick", [o + f + Vector3(0, y - 0.21, 0), o + e + f + Vector3(0, y - 0.21, 0), o + e + f + Vector3(0, y + 0.9, 0), o + f + Vector3(0, y + 0.9, 0)], n)
	_flat("brick", [o + g + Vector3(0, y, 0), o + e + g + Vector3(0, y, 0), o + e + g + Vector3(0, y + 0.9, 0), o + g + Vector3(0, y + 0.9, 0)], -n)
	_flat("stone", [o + g + Vector3(0, y + 0.9, 0), o + e + g + Vector3(0, y + 0.9, 0), o + e + f + Vector3(0, y + 0.9, 0), o + f + Vector3(0, y + 0.9, 0)], Vector3.UP)
	for s: Array in [[o, -1.0], [o + e, 1.0]]:
		_flat("brick", [s[0] + g + Vector3(0, y - 0.21, 0), s[0] + f + Vector3(0, y - 0.21, 0), s[0] + f + Vector3(0, y + 0.9, 0), s[0] + g + Vector3(0, y + 0.9, 0)], u * float(s[1]))
	_band(Vector2(a.x + f.x, a.y + f.z), Vector2(b.x + f.x, b.y + f.z), y + 0.66, n, 0.2, 0.07)
	var k := maxi(2, int(round(ln / 1.75)))
	for i in k:
		if rng.randf() < broken * 0.75:
			continue
		var h := 0.9 if rng.randf() > broken * 0.6 else snappedf(rng.randf_range(0.3, 0.7), ROW)
		var p := o + u * ln * (float(i) + 0.5) / k + (f + g) * 0.5
		_brick(p + Vector3(0, y + 0.9 + h * 0.5, 0), u * 0.5, Vector3(0, h * 0.5, 0), n * th * 0.5, Color.WHITE, 0.0, "brick")
		if h > 0.85:
			_brick(p + Vector3(0, y + 0.9 + h + 0.07, 0), u * 0.56, Vector3(0, 0.07, 0), n * (th * 0.5 + 0.06), _tone(0.05), 0.04)

# двускатная крыша: стороны x0..x1, z0..z1, конёк вдоль z или x; щипцы ступенями
func _gable(r: Rect2, y: float, h: float, along_z: bool, steps := true) -> void:
	var c := r.get_center()
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	var w := hx if along_z else hz
	var l := hz if along_z else hx
	var u := Vector3(1, 0, 0) if along_z else Vector3(0, 0, 1)
	var f := Vector3(0, 0, 1) if along_z else Vector3(1, 0, 0)
	var o := Vector3(c.x, y, c.y)
	for s: float in [-1.0, 1.0]:
		var n := (u * s * h + Vector3.UP * w).normalized()
		var eave := u * s * (w + 0.35) - Vector3(0, h * 0.35 / w, 0)
		_flat("slate", [o + eave - f * l, o + eave + f * l, o + f * l + Vector3(0, h, 0), o - f * l + Vector3(0, h, 0)], n)
		_flat("wood", [o + eave - f * l - n * 0.12, o + eave + f * l - n * 0.12, o + f * l + Vector3(0, h - 0.15, 0), o - f * l + Vector3(0, h - 0.15, 0)], -n, Color(0.5, 0.45, 0.4, DIM))
		_flat("wood", [o + eave - f * l, o + eave + f * l, o + eave + f * l - n * 0.12, o + eave - f * l - n * 0.12], (u * s - Vector3.UP * 0.5).normalized(), Color(0.5, 0.45, 0.4))
		# щипец: стена с уступами
		var g := f * s
		var p := o + g * l
		if steps:
			var m := maxi(3, int(h / 0.9))
			for i in m:
				var y0 := h * float(i) / m
				var y1 := h * float(i + 1) / m + 0.45
				var ww := w * (1.0 - float(i) / m) + 0.12
				_brick(p + Vector3(0, (y0 + y1) * 0.5, 0), u * ww, Vector3(0, (y1 - y0) * 0.5, 0), g * 0.35, Color.WHITE, 0.0, "brick")
				for t: float in [-1.0, 1.0]:
					var next := w * (1.0 - float(i + 1) / m) + 0.12 if i < m - 1 else 0.0
					_brick(p + u * t * (ww + next) * 0.5 + Vector3(0, y1 + 0.05, 0), u * ((ww - next) * 0.5 + 0.05), Vector3(0, 0.06, 0), g * 0.42, _tone(0.05), 0.03)
		else:
			_flat("brick", [p - u * w, p + u * w, p + Vector3(0, h, 0)], g)
	var keep := lod
	var t := -l + 0.2
	lod = NEAR if lod == BOTH else lod
	while t < l - 0.1:
		_brick(o + f * (t + 0.24) + Vector3(0, h + 0.04, 0), f * 0.23, Vector3(0, 0.09, 0), u * 0.17, Color(0.7, 0.72, 0.78), 0.04)
		t += 0.48
	lod = keep

# контрфорс: две ступени со скошенным верхом. p — у стены, n — наружу
func _buttress(p: Vector3, n: Vector3, w: float, h: float, out := 1.2) -> void:
	var u := Vector3.UP.cross(n)
	for st: Array in [[-DEEP, h * 0.55, out], [h * 0.55, h, out * 0.6]]:
		var y0: float = snappedf(st[0], ROW)
		var y1: float = snappedf(st[1], ROW)
		var o: float = st[2]
		var a := p + u * w * 0.5
		var b := p - u * w * 0.5
		for q: Array in [[b + n * o, a + n * o, n], [a, a + n * o, u], [b, b + n * o, -u]]:
			_flat("brick", [q[0] + Vector3(0, y0, 0), q[1] + Vector3(0, y0, 0), q[1] + Vector3(0, y1, 0), q[0] + Vector3(0, y1, 0)], q[2])
		var ins := out * 0.6 if y1 < h - 0.4 else 0.0
		var rise := (o - ins) * 1.5
		var e := 0.07
		_flat("stone", [b - u * e + n * (o + e) + Vector3(0, y1 - 0.1, 0), a + u * e + n * (o + e) + Vector3(0, y1 - 0.1, 0), a + u * e + n * ins + Vector3(0, y1 + rise, 0), b - u * e + n * ins + Vector3(0, y1 + rise, 0)], (n + Vector3.UP * 0.7).normalized())
		for s: Array in [[a + u * e, u], [b - u * e, -u]]:
			_flat("stone", [s[0] + n * ins + Vector3(0, y1 - 0.1, 0), s[0] + n * (o + e) + Vector3(0, y1 - 0.1, 0), s[0] + n * ins + Vector3(0, y1 + rise, 0)], s[1])
		var keep := [lod, solid]
		solid = false
		lod = NEAR
		var y := maxf(y0, 0.0)
		var i := 0
		while y < y1 - 0.31:
			for s: float in [-1.0, 1.0]:
				if (i + int(s)) % 4 < 2:
					_knob(p + n * o + u * s * (w * 0.5 - 0.17) + Vector3(0, y + 0.15, 0), u, n, 0.34, ROW - 0.02, 0.045, _tone(0.1))
			y += ROW
			i += 1
		lod = keep[0]
		solid = keep[1]

# столбик со шпилем на углу
func _pinnacle(p: Vector3, w: float, h: float) -> void:
	_box(p - Vector3(w, 0, w) * 0.5, p + Vector3(w * 0.5, h * 0.42, w * 0.5), _tone(), "stone")
	_box(p + Vector3(-w * 0.62, h * 0.42, -w * 0.62), p + Vector3(w * 0.62, h * 0.48, w * 0.62), _tone(), "stone")
	var keep := solid
	solid = false
	_lathe(p + Vector3(0, h * 0.48, 0), [Vector2(w * 0.6, 0), Vector2(w * 0.22, h * 0.3), Vector2(0.05, h * 0.5), Vector2(0.11, h * 0.54), Vector2(0.0, h * 0.6)], 4, "stone", _tone(), Vector2.ONE, PI * 0.25)
	solid = keep

# ───── МЕЛОЧИ, КОТОРЫЕ ДЕЛАЮТ НАСТРОЕНИЕ ─────

# знамя на стене: p — середина верха, n — от стены
func _banner(p: Vector3, n: Vector3, w: float, h: float) -> void:
	if not d.banners:
		return
	var u := Vector3.UP.cross(n)
	var keep := solid
	solid = false
	_brick(p + n * 0.16, u * (w * 0.5 + 0.18), Vector3(0, 0.04, 0), n * 0.04, Color(0.4, 0.34, 0.28), 0.0, "wood")
	for s: float in [-1.0, 1.0]:
		_brick(p + n * 0.08 + u * s * w * 0.42, u * 0.03, Vector3(0, 0.03, 0), n * 0.09, Color(0.5, 0.5, 0.55), 0.0, "metal")
	_cloth(p + n * 0.17 - u * w * 0.5, u, Vector3.DOWN, n, w, h)
	solid = keep

func _pennant(p: Vector3, w: float, h: float) -> void:
	var a := rng.randf_range(-0.5, 0.5) + 0.9     # все по ветру примерно в одну сторону
	var u := _dir(a)
	_cloth(p + Vector3(0, h * 0.5, 0), Vector3.DOWN, u, _dir(a + PI * 0.5), h, w)

# полотнище: угол, ось ширины, ось длины, нормаль
func _cloth(o: Vector3, u: Vector3, v: Vector3, n: Vector3, w: float, h: float) -> void:
	for i in 2:
		var set: Dictionary = near if i == 0 else far
		if not set.has("cloth"):
			set["cloth"] = Buf.new()
		var b: Buf = set["cloth"]
		var nx := 4 if i == 0 else 1
		var ny := 10 if i == 0 else 4
		var q := b.v.size()
		for y in ny + 1:
			for x in nx + 1:
				var t := Vector2(float(x) / nx, float(y) / ny)
				b.v.append(o + u * w * t.x + v * h * t.y)
				b.n.append(n)
				b.c.append(Color.WHITE)
				b.uv.append(t)
				b.uv2.append(Vector2(w, h))
				if x < nx and y < ny:
					var k := q + y * (nx + 1) + x
					b.ix.append_array([k, k + 1, k + nx + 2, k, k + nx + 2, k + nx + 1])

# меч в земле: p — земля, наклон случайный
func _sword(p: Vector3, tall := 1.35) -> void:
	var keep := [lod, solid]
	solid = false
	lod = NEAR
	var up := (Vector3.UP + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))).normalized()
	var x := up.cross(_dir(rng.randf() * TAU)).normalized()
	var z := x.cross(up)
	var steel := Color(0.62, 0.63, 0.66)
	var o := p - up * 0.25
	var l := tall * 0.74 + 0.25
	# клинок: ромб в сечении
	for s: Array in [[x * 0.045, z * 0.012], [-x * 0.045, z * 0.012], [x * 0.045, -z * 0.012], [-x * 0.045, -z * 0.012]]:
		_flat("metal", [o + s[0], o + s[1], o + s[1] + up * l, o + s[0] + up * l], ((s[0] as Vector3).normalized() * 0.35 + (s[1] as Vector3).normalized()).normalized(), steel)
	var g := o + up * l
	_brick(g, x * 0.17, up * 0.022, z * 0.026, Color(0.45, 0.42, 0.38), 0.008, "metal")
	_brick(g + up * 0.13, x * 0.017, up * 0.12, z * 0.017, Color(0.3, 0.2, 0.15), 0.006, "wood")
	_brick(g + up * 0.27, x * 0.038, up * 0.035, z * 0.028, Color(0.45, 0.42, 0.38), 0.014, "metal")
	# холмик камней
	for i in 5:
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.09, 0.19)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), a, rng.randf_range(-0.4, 0.4)))
		_brick(p + _dir(a) * rng.randf_range(0.1, 0.32) + Vector3(0, s * 0.3, 0), b.x * s * 1.3, b.y * s * 0.7, b.z * s, _tone(0.15), 0.03)
	lod = keep[0]
	solid = keep[1]

# обвал: камни у подножия
func _rubble(p: Vector3, r: float, n: int) -> void:
	var keep := [lod, solid]
	solid = false
	lod = NEAR
	for i in n:
		var a := rng.randf() * TAU
		var t := rng.randf()
		var s := rng.randf_range(0.13, 0.34) * (1.25 - 0.5 * t)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)))
		_brick(p + _dir(a) * r * t + Vector3(0, s * 0.35 + (1.0 - t) * (1.0 - t) * r * 0.22, 0), b.x * s * 1.45, b.y * s * 0.8, b.z * s, _tone(0.16), 0.04)
	lod = keep[0]
	solid = keep[1]

# каменный рыцарь на постаменте: плащ до земли, меч остриём вниз. f — куда смотрит
func _knight(p: Vector3, f: float, s := 1.0) -> void:
	if not d.statues:
		return
	var n := _dir(f)
	var u := Vector3.UP.cross(n)
	var col := Color(0.86, 0.87, 0.88)
	_brick(p + Vector3(0, -0.6, 0), u * 0.95 * s, Vector3(0, 1.2, 0), n * 0.95 * s, _tone(0.03), 0.05)
	_brick(p + Vector3(0, 0.72, 0), u * 1.05 * s, Vector3(0, 0.12, 0), n * 1.05 * s, _tone(0.03), 0.05)
	_brick(p + Vector3(0, 0.98, 0), u * 0.8 * s, Vector3(0, 0.14, 0), n * 0.8 * s, _tone(0.03), 0.05)
	var keep := solid
	solid = false
	var o := p + Vector3(0, 1.12, 0)
	var at := func(x: float, y: float, z: float) -> Vector3: return o + (u * x + Vector3(0, y, 0) + n * z) * s
	var sq := Vector2(1.0, 0.72) if absf(n.z) > 0.7 else Vector2(0.72, 1.0)
	var S := func(rows: Array) -> Array: return rows.map(func(q: Vector2) -> Vector2: return q * s)
	# плащ складками, пояс, грудь, плечи
	_lathe(o, S.call([Vector2(0.62, 0.0), Vector2(0.60, 0.25), Vector2(0.50, 1.0), Vector2(0.42, 1.62), Vector2(0.37, 1.9), Vector2(0.44, 2.2), Vector2(0.52, 2.55), Vector2(0.50, 2.75), Vector2(0.30, 2.93), Vector2(0.17, 3.02), Vector2(0.16, 3.1)]), 14, "stone", col, sq)
	for i in 9:
		var a := f + PI + (float(i) - 4.0) * 0.33
		var w := _dir(a)
		var e := Vector3(w.x * sq.x, 0, w.z * sq.y)
		_brick(o + (e * 0.55 + Vector3(0, 0.95, 0)) * s, Vector3.UP.cross(w) * 0.045 * s, (Vector3(0, 0.98, 0) - e * 0.09) * s, w * 0.07 * s, col.darkened(0.05), 0.04)
	# шлем: ведро с гребнем и прорезью
	_lathe(at.call(0, 3.04, 0.03), S.call([Vector2(0.20, 0.0), Vector2(0.235, 0.12), Vector2(0.245, 0.34), Vector2(0.21, 0.5), Vector2(0.10, 0.6), Vector2(0.0, 0.63)]), 12, "stone", col)
	_flat("dark", [at.call(-0.17, 3.31, 0.255), at.call(0.17, 3.31, 0.255), at.call(0.17, 3.355, 0.255), at.call(-0.17, 3.355, 0.255)], n)
	_brick(at.call(0, 3.25, 0.25), u * 0.022 * s, Vector3(0, 0.2, 0) * s, n * 0.03 * s, col, 0.01)
	_brick(at.call(0, 3.68, -0.02), u * 0.025 * s, Vector3(0, 0.09, 0) * s, n * 0.2 * s, col, 0.02)
	for t: float in [-1.0, 1.0]:
		# наплечник, рука к рукояти
		_lathe(at.call(t * 0.50, 2.5, 0.02), S.call([Vector2(0.0, -0.12), Vector2(0.19, -0.06), Vector2(0.23, 0.1), Vector2(0.16, 0.25), Vector2(0.0, 0.31)]), 10, "stone", col)
		_limb(at.call(t * 0.55, 2.52, 0.04), at.call(t * 0.52, 2.0, 0.28), 0.125 * s, col)
		_limb(at.call(t * 0.52, 2.02, 0.27), at.call(t * 0.07, 1.86, 0.62), 0.105 * s, col)
	# меч перед собой
	_brick(at.call(0, 0.86, 0.66), u * 0.075 * s, Vector3(0, 0.86, 0) * s, n * 0.028 * s, col.lightened(0.04), 0.02)
	_brick(at.call(0, 1.74, 0.66), u * 0.36 * s, Vector3(0, 0.045, 0) * s, n * 0.05 * s, col, 0.02)
	_brick(at.call(0, 1.92, 0.66), u * 0.04 * s, Vector3(0, 0.16, 0) * s, n * 0.04 * s, col, 0.01)
	_brick(at.call(0, 2.12, 0.66), u * 0.075 * s, Vector3(0, 0.06, 0) * s, n * 0.05 * s, col, 0.03)
	solid = keep

func _limb(a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	_brick((a + b) * 0.5, x * r, (b - a) * 0.5 + y * r * 0.4, x.cross(y) * r, col, r * 0.55)

# плющ: побеги ползут вверх от земли, листья — веточки-картинки
func _ivy(p: Vector3, n: Vector3, wide: float, high: float, bend := 0.0) -> void:
	if d.ivy <= 0.0:
		return
	if not near.has("ivy"):
		near["ivy"] = Buf.new()
	var b: Buf = near["ivy"]
	var u := Vector3.UP.cross(n)
	for s in maxi(2, int(wide * 3.2 * d.ivy)):
		var x := rng.randf_range(-0.5, 0.5) * wide
		var y := 0.0
		var top := high * rng.randf_range(0.35, 1.0) * (1.0 - absf(x / wide) * 0.9)
		var lean := rng.randf_range(-0.35, 0.35)
		while y < top:
			y += rng.randf_range(0.16, 0.30)
			x += lean * 0.14 + rng.randf_range(-0.13, 0.13)
			var size := rng.randf_range(0.42, 0.70) * lerpf(1.0, 0.6, y / high)
			var a := rng.randf_range(-0.9, 0.9)
			var nn := n
			var at := p + u * x + Vector3(0, y, 0)
			if bend > 0.0:   # по круглой стене
				var w := atan2(n.x, n.z) + x / bend
				nn = _dir(w)
				at = p - n * bend + nn * bend + Vector3(0, y, 0)
			var uu := Vector3.UP.cross(nn)
			var tilt := nn * rng.randf_range(0.10, 0.45)
			var ex := (uu * cos(a) + Vector3.UP * sin(a)).normalized() * size * 0.5
			var ey := (Vector3.UP * cos(a) - uu * sin(a) + tilt).normalized() * size * 0.5
			var o := at + nn * rng.randf_range(0.05, 0.14)
			var q := b.v.size()
			var tone := rng.randf_range(0.75, 1.1)
			var hue := Color(0.20, 0.27, 0.12).lerp(Color(0.33, 0.24, 0.13), rng.randf() * rng.randf())
			for e: Array in [[-ex - ey, Vector2(0, 1)], [ex - ey, Vector2(1, 1)], [ex + ey, Vector2(1, 0)], [-ex + ey, Vector2(0, 0)]]:
				b.v.append(o + e[0])
				b.n.append((nn + Vector3.UP * 0.35 + (e[0] as Vector3) * 0.5).normalized())
				b.uv.append(e[1])
				b.uv2.append(Vector2(0.35, rng.randf()))
				b.c.append(Color(hue, tone))
			b.ix.append_array([q, q + 1, q + 2, q, q + 2, q + 3])

# ───── КРУПНЫЕ ЧАСТИ ─────

# стена толщиной th: обе стороны и все откосы. n — наружу, a→b — по наружной стороне. holes — [[от, до, низ, верх]]
func _slab(a: Vector2, b: Vector2, y0: float, y1: float, n: Vector3, th: float, holes := [], open_in := 1.0, ends := true) -> void:
	var ln := a.distance_to(b)
	var u2 := (b - a) / ln
	var u := Vector3(u2.x, 0, u2.y)
	var xs: Array = [0.0, ln]
	var ys: Array = [y0, y1]
	for h: Array in holes:
		xs.append_array([clampf(h[0], 0.0, ln), clampf(h[1], 0.0, ln)])
		ys.append_array([clampf(h[2], y0, y1), clampf(h[3], y0, y1)])
	xs = _uniq(xs)
	ys = _uniq(ys)
	var nx := xs.size() - 1
	var ny := ys.size() - 1
	var full := PackedByteArray()
	full.resize(nx * ny)
	for j in ny:
		for i in nx:
			var mx := (float(xs[i]) + float(xs[i + 1])) * 0.5
			var my := (float(ys[j]) + float(ys[j + 1])) * 0.5
			full[j * nx + i] = 0 if holes.any(func(h: Array) -> bool: return mx > h[0] and mx < h[1] and my > h[2] and my < h[3]) else 1
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(a.x, y, a.y) + u * x - n * z
	var dim := Color(1, 1, 1, open_in)
	for j in ny:
		for i in nx:
			if full[j * nx + i] == 0:
				continue
			var xa: float = xs[i]
			var xb: float = xs[i + 1]
			var ya: float = ys[j]
			var yb: float = ys[j + 1]
			_flat("brick", [at.call(xa, ya, 0), at.call(xb, ya, 0), at.call(xb, yb, 0), at.call(xa, yb, 0)], n)
			_flat("brick", [at.call(xa, ya, th), at.call(xb, ya, th), at.call(xb, yb, th), at.call(xa, yb, th)], -n, dim)
			if (i == 0 and ends) or (i > 0 and full[j * nx + i - 1] == 0):
				_flat("brick", [at.call(xa, ya, 0), at.call(xa, ya, th), at.call(xa, yb, th), at.call(xa, yb, 0)], -u)
			if (i == nx - 1 and ends) or (i < nx - 1 and full[j * nx + i + 1] == 0):
				_flat("brick", [at.call(xb, ya, 0), at.call(xb, ya, th), at.call(xb, yb, th), at.call(xb, yb, 0)], u)
			if j == ny - 1 or full[(j + 1) * nx + i] == 0:
				_flat("flags" if j == ny - 1 else "stone", [at.call(xa, yb, 0), at.call(xb, yb, 0), at.call(xb, yb, th), at.call(xa, yb, th)], Vector3.UP)
			if j > 0 and full[(j - 1) * nx + i] == 0:
				_flat("stone", [at.call(xa, ya, 0), at.call(xb, ya, 0), at.call(xb, ya, th), at.call(xa, ya, th)], Vector3.DOWN, Color(0.75, 0.75, 0.75, 0.6))

static func _uniq(a: Array) -> Array:
	a.sort()
	var out: Array = [a[0]]
	for x: float in a:
		if x - float(out[-1]) > 0.004:
			out.append(x)
	return out

# обвалившийся верх стены: [[от, до, низ, верх]] столбиками, глубже всего посередине. t0, t1 — метры вдоль стены
func _bite(t0: float, t1: float, top: float, deep: float) -> Array:
	var out: Array = []
	var x := t0
	while x < t1 - 0.1:
		var w := rng.randf_range(0.45, 0.95)
		var t := (x + w * 0.5 - t0) / (t1 - t0) * 2.0 - 1.0
		var y := snappedf(top - deep * (1.0 - t * t) * rng.randf_range(0.8, 1.05), ROW)
		if y < top - 0.1:
			out.append([x, minf(x + w, t1), maxf(y, 0.0), top + 1.0])
		x += w
	return out

# крепостная стена между двумя башнями: ra, rb — их радиусы. Возвращает угол двери на стену для обеих башен
func _curtain(a: Vector2, b: Vector2, h: float, ra: float, rb: float, gap := 0.0) -> void:
	var u2 := (b - a).normalized()
	var n2 := Vector2(-u2.y, u2.x)
	if n2.dot((a + b) * 0.5) < 0.0:
		n2 = -n2
	var n := Vector3(n2.x, 0, n2.y)
	var th := 2.0
	var p := a + u2 * (ra - 0.45)
	var q := b - u2 * (rb - 0.45)
	var ln := p.distance_to(q)
	var bites: Array = []
	var g0 := ln
	var g1 := ln
	if gap > 0.0:
		var w := minf(ln * 0.6, lerpf(4.0, 9.0, gap))
		g0 = (ln - w) * rng.randf_range(0.3, 0.7)
		g1 = g0 + w
		bites = _bite(g0, g1, h, h * lerpf(0.35, 0.8, gap))
	_slab(p, q, 0.0, h, n, th, bites, 1.0, false)
	# подошва с откосом
	var u := Vector3(u2.x, 0, u2.y)
	var A := Vector3(p.x, 0, p.y)
	var B := Vector3(q.x, 0, q.y)
	var y := Vector3(0, 1.5, 0)
	var sl := (n * 1.5 + Vector3.UP * 0.45).normalized()
	_flat("brick", [A + n * 0.45, B + n * 0.45, B + n * 0.01 + y, A + n * 0.01 + y], sl)
	_flat("brick", [A + n * 0.45 - Vector3(0, DEEP, 0), B + n * 0.45 - Vector3(0, DEEP, 0), B + n * 0.45, A + n * 0.45], n)
	_flat("brick", [A - n * th - Vector3(0, DEEP, 0), B - n * th - Vector3(0, DEEP, 0), B - n * th, A - n * th], -n)
	for s: Array in [[0.0, g0], [g1, ln]]:
		if float(s[1]) - float(s[0]) > 2.0:
			_battle(p + u2 * float(s[0]), p + u2 * float(s[1]), h, n, d.ruin * 0.6)
			var c := p + u2 * (float(s[0]) + float(s[1])) * 0.5
			for k in int((float(s[1]) - float(s[0])) / 4.5):
				var x: float = float(s[0]) + (float(s[1]) - float(s[0])) * (float(k) + 0.5) / float(int((float(s[1]) - float(s[0])) / 4.5))
				_slit(Vector3(p.x, 3.0, p.y) + u * x, n)
			_band(p + u2 * float(s[0]), p + u2 * float(s[1]), h - 1.2, n, 0.2, 0.08)
	_knobs(p, q, 1.5, h - 1.2, n, 0.6, bites)
	_knobs(q - n2 * th, p - n2 * th, 0.0, h - 0.3, -n, 0.35, bites.map(func(e: Array) -> Array: return [ln - float(e[1]), ln - float(e[0]), e[2], e[3]]))
	if gap > 0.0:
		var c := p + u2 * (g0 + g1) * 0.5
		_rubble(Vector3(c.x, 0, c.y) + n * 1.6, 3.2, 46)
		_rubble(Vector3(c.x, 0, c.y) - n * 3.4, 2.4, 26)
	if rng.randf() < d.ivy * 1.2:
		var x := rng.randf_range(0.15, 0.85) * ln
		_ivy(A + u * x + n * 0.06, n, rng.randf_range(2.5, 5.0), h * rng.randf_range(0.7, 1.1))
	if rng.randf() < d.ivy:
		_ivy(A + u * rng.randf_range(0.2, 0.8) * ln - n * (th + 0.02), -n, rng.randf_range(2.0, 4.0), h * 0.9)

# угол двери башни c радиуса r, через которую выходят на стену к соседней башне t
func _wall_door(c: Vector2, r: float, t: Vector2) -> float:
	var u := (t - c).normalized()
	var n := Vector2(-u.y, u.x)
	if n.dot((c + t) * 0.5) < 0.0:
		n = -n
	var v := u * sqrt(maxf(r * r - 1.1, 0.1)) - n * 1.05
	return atan2(v.x, v.y)

# лестница вдоль стены: начало внизу, направление, наружу от стены смотрит n
func _flight(p: Vector3, u: Vector3, n: Vector3, h: float, w := 1.5) -> void:
	var keep := [lod, solid]
	var m := int(round(h / 0.2))
	var run := 0.29
	solid = false
	for i in m:
		var y := h * float(i + 1) / m
		var dy := h / m
		var a := p + u * run * i
		_flat("stone", [a + Vector3(0, y, 0), a + u * run + Vector3(0, y, 0), a + u * run + n * w + Vector3(0, y, 0), a + n * w + Vector3(0, y, 0)], Vector3.UP, _tone(0.05), Vector2(i * 0.31, i * 0.17))
		_flat("stone", [a + Vector3(0, y - dy, 0), a + n * w + Vector3(0, y - dy, 0), a + n * w + Vector3(0, y, 0), a + Vector3(0, y, 0)], -u, Color(0.85, 0.85, 0.85), Vector2(i * 0.31, i * 0.17))
		_flat("brick", [a + n * w - Vector3(0, 1.0, 0), a + u * run + n * w - Vector3(0, 1.0, 0), a + u * run + n * w + Vector3(0, y, 0), a + n * w + Vector3(0, y, 0)], n)
	var e := p + u * run * m
	var top := Vector3(0, h, 0)
	_flat("brick", [e - Vector3(0, 1.0, 0), e + n * w - Vector3(0, 1.0, 0), e + n * w + top, e + top], u)
	# подъём без ступенек и бок
	hard.append_array([p, p + n * w, e + n * w + top, p, e + n * w + top, e + top])
	hard.append_array([p + n * w, e + n * w, e + n * w + top, e, e + n * w, e + n * w + top, e, e + n * w + top, e + top])
	lod = keep[0]
	solid = keep[1]

# башенка на кронштейне у угла донжона
func _turret(c: Vector2, r: float, y0: float, y1: float, roof: float) -> void:
	var angs := _angles(14)
	var keep := solid
	solid = false
	_drum(c, [Vector2(0.1, y0 - 2.4), Vector2(r * 0.42, y0 - 1.7), Vector2(r * 0.46, y0 - 1.5), Vector2(r * 0.74, y0 - 0.85), Vector2(r * 0.78, y0 - 0.65), Vector2(r + 0.05, y0), Vector2(r, y0 + 0.05), Vector2(r, y1)], angs, false, [], PackedFloat32Array(), "brick", 1.0, r)
	_ring_band(c, r, y0, angs, 0.22, 0.1)
	_ring_band(c, r, y1 - 0.25, angs, 0.24, 0.12)
	_ring_knobs(c, r, y0 + 0.3, y1 - 0.3, 0.6)
	var o := Vector3(c.x, 0, c.y)
	for a: float in [0.4, 2.0, 3.9, 5.4]:
		_slit(o + _dir(a) * (r - 0.01) + Vector3(0, (y0 + y1) * 0.5 - 0.5, 0), _dir(a), 1.1)
	if d.roofs and roof > 0.0:
		_spire(c, r + 0.05, y1, roof, 14, rng.randf() < 0.5)
	else:
		_ring(c, 0.0, r, y1, angs)
		_crown(c, r, r - 0.4, y1, 14, d.ruin, 0.6)
	solid = keep

# донжон: прямоугольный, вход в зал спереди, контрфорсы, ряды окон, башенки по углам, крыша за зубцами
func _keep(r: Rect2, h: float, hall := true, near_tower := Vector2.INF) -> void:
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var cx := (x0 + x1) * 0.5
	var th := 1.2
	var dw := 1.25                                   # полуширина двери
	var dh := 3.9
	var hh := 6.6                                    # высота зала
	var lx := x1 - x0
	var door := [[lx * 0.5 - dw, lx * 0.5 + dw, 0.0, dh]] if hall else []
	var sides := [
		[Vector2(x0, z1), Vector2(x1, z1), Vector3(0, 0, 1), door],
		[Vector2(x1, z1), Vector2(x1, z0), Vector3(1, 0, 0), []],
		[Vector2(x1, z0), Vector2(x0, z0), Vector3(0, 0, -1), []],
		[Vector2(x0, z0), Vector2(x0, z1), Vector3(-1, 0, 0), []]]
	for s: Array in sides:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var n: Vector3 = s[2]
		_panel(a, b, 0.0, h, n, s[3])
		_panel(a, b, -DEEP, 0.0, n)
		_band(a, b, 6.9, n, 0.28, 0.14)
		_band(a, b, h - 1.4, n, 0.24, 0.10)
		_knobs(a, b, 0.0, 6.6, n, 0.65, s[3])
		_knobs(a, b, 7.2, h - 1.5, n, 0.5)
		_battle(a, b, h, n, d.ruin * 0.5, 0.32)
		var ln := a.distance_to(b)
		var u := Vector3(b.x - a.x, 0, b.y - a.y) / ln
		var o := Vector3(a.x, 0, a.y)
		_quoins(a, Vector2(u.x, u.z), Vector2(-n.x, -n.z), 0.0, h - 1.5)
		var m := maxi(2, int(ln / 4.2))
		for i in m:
			var x := ln * (float(i) + 0.5) / m
			_lancet(o + u * x + Vector3(0, 9.3, 0), n, 1.25, minf(5.2, h - 12.6))
			if s[3].is_empty() or absf(x - ln * 0.5) > 2.6:
				_slit(o + u * x + Vector3(0, 3.0, 0), n, 1.6)
		for i in m - 1:
			_buttress(o + u * ln * float(i + 1) / m, n, 0.95, h * 0.62, 1.1) if s[3].is_empty() or absf(ln * float(i + 1) / m - ln * 0.5) > 2.2 else _banner(o + u * ln * float(i + 1) / m + Vector3(0, h - 2.6, 0), n, 1.5, 5.2)
	if d.ivy > 0.0:
		_ivy(Vector3(x1 + 0.05, 0, lerpf(z0, z1, 0.75)), Vector3(1, 0, 0), 3.5, h * 0.55)
		_ivy(Vector3(lerpf(x0, x1, 0.14), 0, z1 + 0.05), Vector3(0, 0, 1), 2.6, h * 0.45)
	# площадка наверху и крыша
	_flat("flags", [Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3(x0, h, z1)], Vector3.UP)
	if d.roofs:
		var g := Rect2(x0 + 1.5, z0 + 1.5, lx - 3.0, z1 - z0 - 3.0)
		_box(Vector3(g.position.x, h - 0.1, g.position.y), Vector3(g.end.x, h + 1.2, g.end.y), Color.WHITE, "brick", 0.0)
		_gable(g, h + 1.2, minf(g.size.x, g.size.y) * 0.95, g.size.y > g.size.x)
	for q: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
		if q.distance_to(near_tower) < 5.6:   # здесь башня с лестницей: башенка влезла бы внутрь
			continue
		_turret(q, 1.45, h - 4.2, h + 3.3, 5.2 * d.tall)
	if not hall:
		return
	# вход и зал внутри
	var u := Vector3.RIGHT
	var n := Vector3(0, 0, 1)
	var c := Vector3(cx, 0, z1)
	_arch(c, u, n, dw, 2.4, dh, th, DIM)
	_frame(c, u, n, dw, 0.0, 2.4, 1.35, 0.42, 0.26)
	for s: float in [-1.0, 1.0]:
		_flat("brick", [c + u * s * dw, c + u * s * dw - n * th, c + u * s * dw - n * th + Vector3(0, dh, 0), c + u * s * dw + Vector3(0, dh, 0)], -u * s, Color(1, 1, 1, 0.65))
	var ix0 := x0 + th
	var ix1 := x1 - th
	var iz0 := z0 + th
	var iz1 := z1 - th
	var dim := Color(1, 1, 1, DIM)
	_panel(Vector2(ix0, iz1), Vector2(ix1, iz1), 0.0, hh, -n, [[cx - ix0 - dw, cx - ix0 + dw, 0.0, dh]], DIM)
	_panel(Vector2(ix0, iz0), Vector2(ix1, iz0), 0.0, hh, n, [], DIM)
	_panel(Vector2(ix0, iz0), Vector2(ix0, iz1), 0.0, hh, u, [], DIM)
	_panel(Vector2(ix1, iz0), Vector2(ix1, iz1), 0.0, hh, -u, [], DIM)
	_flat("flags", [Vector3(ix0, 0.04, iz0), Vector3(ix1, 0.04, iz0), Vector3(ix1, 0.04, iz1), Vector3(ix0, 0.04, iz1)], Vector3.UP, dim)
	_flat("flags", [Vector3(cx - dw, 0.04, iz1), Vector3(cx + dw, 0.04, iz1), Vector3(cx + dw, 0.04, z1), Vector3(cx - dw, 0.04, z1)], Vector3.UP, Color(1, 1, 1, 0.7))
	hard.append_array([Vector3(cx - dw, 0.04, z1), Vector3(cx + dw, 0.04, z1), Vector3(cx + dw, -0.3, z1 + 1.2), Vector3(cx - dw, 0.04, z1), Vector3(cx + dw, -0.3, z1 + 1.2), Vector3(cx - dw, -0.3, z1 + 1.2)])
	_flat("wood", [Vector3(ix0, hh, iz0), Vector3(ix1, hh, iz0), Vector3(ix1, hh, iz1), Vector3(ix0, hh, iz1)], Vector3.DOWN, Color(0.5, 0.45, 0.4, DIM))
	rooms.append(Rect2(ix0, iz0, ix1 - ix0, z1 - iz0 + 0.6))
	var keep := lod
	lod = NEAR
	var k := maxi(2, int((iz1 - iz0) / 1.8))
	for i in k:
		var z := lerpf(iz0, iz1, (float(i) + 0.5) / k)
		_box(Vector3(ix0, hh - 0.36, z - 0.15), Vector3(ix1, hh, z + 0.15), Color(0.42, 0.36, 0.31, DIM), "wood", 0.03)
	# столбы вдоль зала и каменный трон
	for s: float in [-1.0, 1.0]:
		for t: float in [0.22, 0.5, 0.78]:
			_column(Vector3(cx + s * (ix1 - ix0) * 0.27, 0, lerpf(iz0, iz1, t)), 0.36, hh - 0.36)
	var th0 := Vector3(cx, 0, iz0 + 0.95)
	var sc := Color(0.92, 0.92, 0.92, 0.6)
	_box(th0 + Vector3(-1.5, -0.2, -0.9), th0 + Vector3(1.5, 0.18, 1.1), sc, "stone", 0.04)
	_box(th0 + Vector3(-1.1, 0.18, -0.9), th0 + Vector3(1.1, 0.36, 0.7), sc, "stone", 0.04)
	_box(th0 + Vector3(-0.55, 0.36, -0.5), th0 + Vector3(0.55, 0.86, 0.3), sc, "stone", 0.04)
	_box(th0 + Vector3(-0.62, 0.36, -0.85), th0 + Vector3(0.62, 2.7, -0.5), sc, "stone", 0.05)
	for s: float in [-1.0, 1.0]:
		_box(th0 + Vector3(s * 0.62 - 0.13, 0.36, -0.55), th0 + Vector3(s * 0.62 + 0.13, 1.2, 0.35), sc, "stone", 0.04)
		_pinnacle(th0 + Vector3(s * 0.62, 2.5, -0.68), 0.24, 1.3)
		_banner(Vector3(cx + s * (ix1 - ix0) * 0.36, hh - 0.9, iz0), n, 1.1, 3.6)
	lod = keep
	lights.append(Vector3(cx, 3.4, lerpf(iz0, iz1, 0.4)))

func _column(p: Vector3, r: float, h: float) -> void:
	var c := Color(0.95, 0.95, 0.95, DIM + 0.1)
	_lathe(p, [Vector2(r * 1.5, -0.1), Vector2(r * 1.5, 0.22), Vector2(r * 1.2, 0.34), Vector2(r, 0.42), Vector2(r * 0.94, h - 0.7), Vector2(r * 1.1, h - 0.6), Vector2(r * 1.6, h - 0.12), Vector2(r * 1.6, h)], 10, "stone", c)

# часовня под открытым небом: высокие пустые окна, обвалившийся верх
func _chapel(r: Rect2, h: float) -> void:
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var th := 0.9
	var list := [
		[Vector2(x0, z1), Vector2(x1, z1), Vector3(0, 0, 1), true],
		[Vector2(x1, z1), Vector2(x1, z0), Vector3(1, 0, 0), false],
		[Vector2(x1, z0), Vector2(x0, z0), Vector3(0, 0, -1), false],
		[Vector2(x0, z0), Vector2(x0, z1), Vector3(-1, 0, 0), false]]
	for i in 4:
		var a: Vector2 = list[i][0]
		var b: Vector2 = list[i][1]
		var n: Vector3 = list[i][2]
		var ln := a.distance_to(b)
		var u := Vector3(b.x - a.x, 0, b.y - a.y) / ln
		var o := Vector3(a.x, 0, a.y)
		var holes: Array = []
		var wins: Array = []
		if bool(list[i][3]):
			wins.append([ln * 0.5, 1.1, -0.1, 3.0, 1.2])       # вход
		elif i == 2:
			wins.append([ln * 0.5, 1.25, 2.4, 6.0, 1.9])       # большое окно в торце
		else:
			for k in 3:
				wins.append([ln * (float(k) + 0.5) / 3.0, 0.7, 2.4, 5.4, 1.2])
		for w: Array in wins:
			holes.append([w[0] - w[1], w[0] + w[1], w[2], float(w[3]) + float(w[4]) + 0.15])
		var top := h + (2.7 if i % 2 == 0 else 0.0)
		var bites: Array = []
		if i % 2 == 0:   # щипец: верх уступами к середине
			for k in 6:
				for s: float in [-1.0, 1.0]:
					var e := ln * 0.5 * (1.0 - float(k) / 6.0)
					var e1 := ln * 0.5 * (1.0 - float(k + 1) / 6.0)
					bites.append([ln * 0.5 + s * (e if s < 0.0 else e1), ln * 0.5 + s * (e1 if s < 0.0 else e), h + 2.7 * float(k) / 5.0, top + 1.0])
		var t0 := rng.randf_range(0.05, 0.5) * ln
		bites.append_array(_bite(t0, t0 + ln * rng.randf_range(0.25, 0.45), h if i % 2 == 1 else top, h * lerpf(0.1, 0.55, d.ruin)))
		_slab(a, b, -2.0, top, n, th, holes + bites)
		for w: Array in wins:
			var c := o + u * float(w[0])
			var y: float = float(w[3]) + float(w[4]) + 0.15
			if bites.any(func(e: Array) -> bool: return float(e[0]) < w[0] + w[1] and float(e[1]) > w[0] - w[1] and float(e[2]) < y + 0.5):
				continue
			_arch(c, u, n, w[1], w[3], y, th, 0.8)
			_frame(c, u, n, w[1], maxf(w[2], 0.0), w[3], w[4], 0.28, 0.16)
			if i != 0:
				_knob(c + Vector3(0, float(w[2]) - 0.12, 0), u, n, float(w[1]) * 2.0 + 0.8, 0.24, 0.24, _tone(0.05))
				var ks := solid
				solid = false
				_brick(c + Vector3(0, (float(w[2]) + float(w[3])) * 0.5 + 0.3, 0) - n * th * 0.5, u * 0.07, Vector3(0, (float(w[3]) - float(w[2])) * 0.5 + 0.35, 0), n * 0.09, _tone(0.05), 0.03)
				solid = ks
		_knobs(a, b, 0.0, h, n, 0.6, holes + bites)
		_quoins(a, Vector2(u.x, u.z), Vector2(-n.x, -n.z), 0.0, h * 0.8)
		if i % 2 == 1:
			for k in 4:
				_buttress(o + u * clampf(ln * float(k) / 3.0, 0.5, ln - 0.5), n, 0.8, h * 0.72, 0.95)
	_rubble(Vector3((x0 + x1) * 0.5, 0, lerpf(z0, z1, 0.3)), 2.6, 34)
	_ivy(Vector3(x0 - 0.05, 0, lerpf(z0, z1, 0.6)), Vector3(-1, 0, 0), 3.0, h)

# плиты дорожкой: по одной, вразнобой
func _path(a: Vector2, b: Vector2, w: float) -> void:
	var keep := [lod, solid]
	lod = NEAR
	solid = false
	paths.append([a, b, w])
	var ln := a.distance_to(b)
	var u := (b - a) / ln
	var v := Vector2(-u.y, u.x)
	var x := 0.0
	while x < ln:
		var s := -w * 0.5 + rng.randf_range(-0.3, 0.2)
		while s < w * 0.5:
			var sz := Vector2(rng.randf_range(0.26, 0.44), rng.randf_range(0.26, 0.42))
			if rng.randf() < 0.86 - 0.35 * absf(s) / w:
				var p := a + u * (x + rng.randf_range(-0.1, 0.1)) + v * (s + sz.y)
				var r := atan2(u.x, u.y) + rng.randf_range(-0.16, 0.16)
				_brick(Vector3(p.x, rng.randf_range(0.0, 0.025), p.y), _dir(r) * sz.x, Vector3(0, 0.055, 0), _dir(r + PI * 0.5) * sz.y, _tone(0.13), 0.03)
			s += sz.y * 2.0 + 0.05
		x += 0.80
	lod = keep[0]
	solid = keep[1]

# башня с винтовой лестницей до верхней площадки. dr — куда смотрит дверь
func _stair_tower(c: Vector2, r: float, h: float, dr: float, o := {}) -> void:
	h = snappedf(h, ROW)
	var q := o.duplicate()
	q["doors"] = [[dr, 0.8, 0.0, 2.85]]
	q["hollow"] = 0.0
	q["hatch"] = [1]
	var ri := r - 0.95
	_tower(c, r, h, q)
	var pitch := 4.6
	var turns := h / pitch
	var a_end := dr + 0.75 + turns * TAU
	_spiral(c, 0.8, ri, 0.02, h, pitch, a_end)
	# верхняя площадка: круг без куска, где выходит лестница
	var cut := 2.35 / pitch * TAU
	var n := 16
	var cc := Vector3(c.x, h, c.y)
	for i in n:
		var a := _dir(a_end + (TAU - cut) * float(i) / n)
		var b := _dir(a_end + (TAU - cut) * float(i + 1) / n)
		_flat("flags", [cc + a * 0.75, cc + a * (ri + 0.03), cc + b * (ri + 0.03), cc + b * 0.75], Vector3.UP)
		_flat("stone", [cc + a * 0.75 - Vector3(0, 0.3, 0), cc + a * (ri + 0.03) - Vector3(0, 0.3, 0), cc + b * (ri + 0.03) - Vector3(0, 0.3, 0), cc + b * 0.75 - Vector3(0, 0.3, 0)], Vector3.DOWN, Color(0.8, 0.8, 0.8, DIM))
	for a: float in [a_end, a_end - cut]:
		var w := _dir(a)
		_flat("stone", [cc + w * 0.75 - Vector3(0, 0.3, 0), cc + w * (ri + 0.03) - Vector3(0, 0.3, 0), cc + w * (ri + 0.03), cc + w * 0.75], _dir(a - PI * 0.5) if a == a_end else _dir(a + PI * 0.5))
	_ring(c, ri, r + 0.05, h, _angles(20))
	# порог и пол: спуск наружу, чтобы не запнуться
	var dn := _dir(dr)
	var du := Vector3.UP.cross(dn) * 0.8
	var e := Vector3(c.x, 0.02, c.y) + dn * r * 0.97
	hard.append_array([e - du, e + du, e + du + dn * 1.3 - Vector3(0, 0.3, 0), e - du, e + du + dn * 1.3 - Vector3(0, 0.3, 0), e - du + dn * 1.3 - Vector3(0, 0.3, 0)])
	var s := (r + 0.1) * 0.72
	rooms.append(Rect2(c.x - s, c.y - s, s * 2.0, s * 2.0))
	tops.append(cc)
	lights.append(Vector3(c.x, 2.6, c.y) + _dir(dr) * (ri * 0.6))

# ───── ПЛАНЫ ─────

func _big() -> void:
	half = 33.0
	gate = Vector3(0, 0, 24)
	var k := d.tall
	var H := 7.2                       # высота крепостной стены
	var gl := Vector2(-4.9, 22)
	var gr := Vector2(4.9, 22)
	var gR := 3.1
	# углы: [место, радиус, высота, крыша]
	var fl := [Vector2(-21, 17), 3.7, 13.2 * k, 7.5 * k]
	var lf := [Vector2(-24.5, -4), 3.4, 11.4 * k, 0.0]
	var bl := [Vector2(-16, -23), 4.2, 17.1 * k, 9.5 * k]
	var br := [Vector2(14, -23), 4.4, 19.2 * k, 0.0]           # по ней поднимаются наверх
	var rt := [Vector2(24, -3), 3.5, 12.0 * k, 0.0]
	var fr := [Vector2(20.5, 17), 4.0, 15.0 * k, 8.4 * k]
	var ring := [[gl, gR], fl, lf, bl, br, rt, fr, [gr, gR]]
	# обрушено: по числу ruin — стены и угловые башни
	var gaps := {}
	var fallen := {}
	var order: Array = [7, 5, 4, 3]     # стена с лестницей (2) цела всегда
	for i in int(round(d.ruin * 3.6)):
		gaps[order[i]] = clampf(d.ruin + rng.randf_range(-0.1, 0.25), 0.25, 1.0)
	if d.ruin > 0.2:
		fallen[5] = d.ruin
	if d.ruin > 0.6:
		fallen[2] = d.ruin
	for i in range(1, ring.size()):
		_curtain(ring[i - 1][0], ring[i][0], H, ring[i - 1][1], ring[i][1], gaps.get(i, 0.0))
	for i in range(1, ring.size() - 1):
		var c: Vector2 = ring[i][0]
		var r: float = ring[i][1]
		var out := atan2(c.x, c.y)
		var h := snappedf(ring[i][2], ROW)
		var o := {"chip": d.ruin * 0.7, "bands": [H + 2.4, h - 1.5], "slits": [[out, 3.0], [out - 0.7, 4.8], [out + 0.7, 4.8], [out, 9.6]]}
		if i == 4:
			_stair_tower(c, r, h, atan2(-c.x * 0.6, -c.y), {"chip": 0.0, "bands": [7.2, h - 1.5], "slits": [[out, 4.2], [out + 1.0, 8.4], [out - 1.0, 12.0], [out, 14.4]]})
			continue
		if fallen.has(i):
			o = {"broken": fallen[i], "slits": [[out, 3.0], [out - 0.8, 4.2]], "hollow": 3.0}
			_tower(c, r, h, o)
			_rubble(Vector3(c.x, 0, c.y) + _dir(out + 0.6) * (r + 1.5), 3.0, 50)
			_rubble(Vector3(c.x, 0, c.y) + _dir(out + PI) * (r + 1.0), 2.4, 34)
			_ivy(Vector3(c.x, 0, c.y) + _dir(out - 0.5) * (r + 0.05), _dir(out - 0.5), 3.4, 6.0, r)
			continue
		o["doors"] = [[_wall_door(c, r, ring[i - 1][0]), 0.62, H, H + 2.4], [_wall_door(c, r, ring[i + 1][0]), 0.62, H, H + 2.4]]
		o["hollow"] = H
		if h > 14.0:
			o["wins"] = [[out + 0.35, H + 3.3, 0.8, 2.2], [out - 0.75, H + 3.3, 0.8, 2.2], [out + PI, H + 3.3, 0.8, 2.2]]
		if d.roofs and float(ring[i][3]) > 0.0:
			o["roof"] = ring[i][3]
		_tower(c, r, h, o)
	# ворота
	for s: float in [-1.0, 1.0]:
		var c := gl if s < 0.0 else gr
		var o := {"chip": d.ruin * 0.5, "bands": [H + 2.4, 11.7], "slits": [[s * 0.55, 2.7], [s * 0.1, 5.7], [s * 1.0, 6.0]], "hollow": H,
			"doors": [[_wall_door(c, gR, ring[1][0] if s < 0.0 else ring[-2][0]), 0.62, H, H + 2.4]], "wins": [[s * 0.25, 8.9, 0.75, 2.1, true]]}
		if d.roofs:
			o["roof"] = 7.2 * k
		_tower(c, gR, 13.2 * k, o)
		_banner(Vector3(c.x, 8.3, c.y) + _dir(s * 0.1) * (gR + 0.12), Vector3(0, 0, 1), 1.35, 4.6)
	_gatehouse(gl.x, gr.x, 24.2, 16.8, 10.2)
	# внутри: донжон, высокая башня, часовня
	_keep(Rect2(-12.5, -18.5, 14.0, 11.0), snappedf(21.0 * k, ROW))
	var th := snappedf(35.0 * k, ROW)
	var tc := Vector2(3.9, -16.0)
	var wins: Array = []
	for i in 7:
		wins.append([0.4 + i * 1.25, 8.5 + i * (th - 14.0) / 7.0, 0.85, 2.7])
	_tower(tc, 3.6, th, {"roof": 13.5 * k if d.roofs else 0.0, "bands": [6.9, 14.4, 22.5, th - 6.0, th - 1.5], "wins": wins, "slits": [[0.5, 3.0], [1.8, 4.5]], "chip": d.ruin * 0.3})
	_chapel(Rect2(10.0, -7.0, 8.0, 14.5), 7.8)
	# подъём на стену: вдоль левой стены, к передней башне
	var a: Vector2 = lf[0]
	var b: Vector2 = fl[0]
	var u2 := (b - a).normalized()
	var n2 := Vector2(-u2.y, u2.x) * (-1.0 if Vector2(-u2.y, u2.x).dot(a + b) > 0.0 else 1.0)   # внутрь двора
	var run := 0.29 * roundf(H / 0.2)
	var st := a + u2 * (a.distance_to(b) - 4.2 - run) + n2 * 2.0
	_flight(Vector3(st.x, 0, st.y), Vector3(u2.x, 0, u2.y), Vector3(n2.x, 0, n2.y), H)
	# двор
	_path(Vector2(0, 30.5), Vector2(0, 24.2), 3.0)
	_path(Vector2(0, 16.6), Vector2(-2.0, 4.0), 2.6)
	_path(Vector2(-2.0, 4.0), Vector2(-5.5, -7.2), 2.4)
	_path(Vector2(-2.0, 5.0), Vector2(13.0, 9.2), 1.6)
	_well(Vector3(-11.5, 0, 6.0))
	_knight(Vector3(-7.2, 0, 28.6), -0.12, 1.15)
	_knight(Vector3(7.2, 0, 28.6), 0.12, 1.15)
	_yard_swords([Rect2(10.9, -6.0, 6.2, 12.0), Rect2(-17.0, -3.0, 9.0, 5.0)])

func _gatehouse(x0: float, x1: float, z1: float, z0: float, h: float) -> void:
	var hw := 1.75
	var top := 5.1
	var spring := 2.9
	var n := Vector3(0, 0, 1)
	var u := Vector3.RIGHT
	var c := Vector3(0, 0, z1)
	for s: Array in [[z1, n], [z0, -n]]:
		_panel(Vector2(x0, s[0]), Vector2(x1, s[0]), 0.0, h, s[1], [[-x0 - hw, -x0 + hw, 0.0, top]])
		_panel(Vector2(x0, s[0]), Vector2(x1, s[0]), -DEEP, 0.0, s[1])
		_knobs(Vector2(x0, s[0]), Vector2(x1, s[0]), 0.0, h - 0.6, s[1], 0.6, [[-x0 - hw - 0.5, -x0 + hw + 0.5, 0.0, top + 1.0]])
		_battle(Vector2(x0, s[0]), Vector2(x1, s[0]), h, s[1], d.ruin * 0.4)
	for x: float in [x0, x1]:
		_panel(Vector2(x, z0), Vector2(x, z1), -DEEP, h, u * signf(x))
	_arch(c, u, n, hw, spring, top, z1 - z0, DIM)
	_frame(c, u, n, hw, 0.0, spring, top - spring - 0.15, 0.5, 0.24)
	_frame(Vector3(0, 0, z0), u, -n, hw, 0.0, spring, top - spring - 0.15, 0.42, 0.2)
	for s: float in [-1.0, 1.0]:
		_flat("brick", [Vector3(s * hw, 0, z0), Vector3(s * hw, 0, z1), Vector3(s * hw, spring + 0.02, z1), Vector3(s * hw, spring + 0.02, z0)], -u * s, Color(1, 1, 1, DIM + 0.1))
		# створка распахнута к стене
		var kl := lod
		var ks := solid
		solid = false
		_box(Vector3(s * hw - s * 0.05, 0.05, z0 + 2.6) - Vector3(0.06, 0, 0), Vector3(s * hw - s * 0.05, spring + 0.5, z0 + 4.3) + Vector3(0.06, 0, 0), Color(0.45, 0.38, 0.32, 0.6), "wood", 0.0)
		lod = NEAR
		for y: float in [0.5, 1.6, 2.7]:
			_box(Vector3(s * (hw - 0.12) - 0.02, y, z0 + 2.65), Vector3(s * (hw - 0.12) + 0.02, y + 0.12, z0 + 4.25), Color(0.35, 0.36, 0.4, 0.6), "metal", 0.0)
		lod = kl
		solid = ks
	_flat("flags", [Vector3(-hw, 0.04, z0), Vector3(hw, 0.04, z0), Vector3(hw, 0.04, z1), Vector3(-hw, 0.04, z1)], Vector3.UP, Color(1, 1, 1, 0.75))
	for s: Array in [[z1, 1.0], [z0, -1.0]]:
		var a := Vector3(-hw, 0.04, s[0])
		var b := Vector3(hw, 0.04, s[0])
		var e := Vector3(0, -0.34, float(s[1]) * 1.3)
		hard.append_array([a, b, b + e, a, b + e, a + e])
	rooms.append(Rect2(-hw, z0 - 0.3, hw * 2.0, z1 - z0 + 0.6))
	_flat("flags", [Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3(x0, h, z1)], Vector3.UP)
	# решётка поднята, зубья торчат из свода
	var keep := [lod, solid]
	solid = false
	lod = NEAR
	var iron := Color(0.30, 0.31, 0.34, 0.7)
	var og := _ogive(hw, top - spring - 0.15, 8)
	for i in 9:
		var x := lerpf(-hw + 0.15, hw - 0.15, float(i) / 8.0)
		var y1 := spring + (1.0 - pow(absf(x) / hw, 1.7)) * (top - spring)
		_box(Vector3(x - 0.035, 3.05, z1 - 1.5), Vector3(x + 0.035, y1 + 0.3, z1 - 1.43), iron, "metal", 0.0)
		_lathe(Vector3(x, 2.86, z1 - 1.465), [Vector2(0.0, 0.0), Vector2(0.055, 0.2)], 4, "metal", iron)
	for y: float in [3.2, 3.62, 4.04]:
		_box(Vector3(-hw + 0.02, y, z1 - 1.52), Vector3(hw - 0.02, y + 0.07, z1 - 1.41), iron, "metal", 0.0)
	lod = keep[0]
	solid = keep[1]
	# над воротами: щит с мечом — знамя и окно
	_lancet(Vector3(0, 6.7, z1), n, 0.9, 2.3, false, true)
	lights.append(Vector3(0, 3.3, (z0 + z1) * 0.5))

func _well(p: Vector3) -> void:
	var c := Vector2(p.x, p.z)
	_arc(c, 0.85, 1.2, 0.0, TAU, -0.6, 0.75, "brick", 14)
	_flat("dark", [p + Vector3(-0.7, 0.1, -0.7), p + Vector3(0.7, 0.1, -0.7), p + Vector3(0.7, 0.1, 0.7), p + Vector3(-0.7, 0.1, 0.7)], Vector3.UP)
	var keep := solid
	solid = false
	for s: float in [-1.0, 1.0]:
		_box(p + Vector3(s * 1.0 - 0.08, 0.7, -0.08), p + Vector3(s * 1.0 + 0.08, 2.3, 0.08), Color(0.42, 0.36, 0.3), "wood", 0.02)
	_box(p + Vector3(-1.2, 1.75, -0.06), p + Vector3(1.2, 1.87, 0.06), Color(0.42, 0.36, 0.3), "wood", 0.02)
	_gable(Rect2(p.x - 1.35, p.z - 0.9, 2.7, 1.8), 2.25, 0.95, false, false)
	solid = keep

func _yard_swords(where: Array) -> void:
	for i in d.swords:
		var r: Rect2 = where[i % where.size()]
		_sword(Vector3(rng.randf_range(r.position.x, r.end.x), 0, rng.randf_range(r.position.y, r.end.y)), rng.randf_range(1.2, 1.5))

func _small() -> void:
	half = 21.0
	gate = Vector3(1.0, 0, 15.5)
	var k := d.tall
	var H := 5.4
	_keep(Rect2(-7.5, -12.0, 11.0, 10.0), snappedf(17.4 * k, ROW), true, Vector2(6.9, -10.0))
	var th := snappedf(25.5 * k, ROW)
	_stair_tower(Vector2(6.9, -10.0), 3.9, th, 0.35, {"bands": [6.9, 14.4, th - 1.5], "slits": [[1.6, 3.6], [2.4, 9.0], [0.9, 12.0], [2.0, 17.4]],
		"wins": [[0.8, 9.6, 0.75, 2.2], [0.1, 15.9, 0.75, 2.2], [1.4, 19.8, 0.75, 2.2]]})
	# низкая ограда с обвалами
	var pts := [Vector2(-1.8, 14.8), Vector2(-12.5, 11.0), Vector2(-15.5, -3.0), Vector2(-11.5, -14.5), Vector2(10.5, -15.0), Vector2(15.0, -2.0), Vector2(12.0, 11.0), Vector2(3.8, 14.8)]
	for i in range(1, pts.size()):
		_curtain(pts[i - 1], pts[i], H, 0.45, 0.45, clampf(d.ruin + rng.randf_range(-0.2, 0.3), 0.0, 1.0) if i in [2, 5] or rng.randf() < d.ruin * 0.6 else 0.0)
	for i in range(1, pts.size() - 1):
		var c: Vector2 = pts[i]
		var out := atan2(c.x, c.y)
		if i in [1, 6]:
			var h := snappedf(9.6 * k, ROW)
			var o := {"slits": [[out, 2.4], [out + 0.8, 4.5]], "bands": [6.3], "chip": d.ruin * 0.6}
			if i == 1 and d.ruin > 0.15:
				o = {"broken": d.ruin, "slits": [[out, 2.4]], "hollow": 2.4}
				_rubble(Vector3(c.x, 0, c.y) + _dir(out) * 4.0, 2.6, 36)
			elif d.roofs:
				o["roof"] = 5.4 * k
			_tower(c, 2.7, h, o)
		else:
			_tower(c, 1.5, H + 0.3, {"plain": true, "wall": 0.8, "chip": d.ruin * 0.8})
	# ворота в ограде: два столба и арка
	for s: float in [-1.8, 3.8]:
		_tower(Vector2(s, 14.8), 1.45, 6.9, {"plain": true, "wall": 0.8, "chip": d.ruin * 0.5})
	var c := Vector3(1.0, 0, 15.4)
	_slab(Vector2(-0.9, 15.4), Vector2(2.9, 15.4), 0.0, 5.4, Vector3(0, 0, 1), 1.2, [[0.4, 3.4, -0.1, 4.2]], 1.0, false)
	_arch(c, Vector3.RIGHT, Vector3(0, 0, 1), 1.5, 2.6, 4.2, 1.2, 0.7)
	_frame(c, Vector3.RIGHT, Vector3(0, 0, 1), 1.5, 0.0, 2.6, 1.45, 0.36, 0.2)
	_frame(c - Vector3(0, 0, 1.2), Vector3.RIGHT, Vector3(0, 0, -1), 1.5, 0.0, 2.6, 1.45, 0.36, 0.2)
	_battle(Vector2(-0.7, 15.4), Vector2(2.7, 15.4), 5.4, Vector3(0, 0, 1), d.ruin * 0.5)
	_path(Vector2(1.0, 20.5), Vector2(1.0, 8.0), 2.2)
	_path(Vector2(1.0, 8.0), Vector2(-2.0, -1.8), 2.0)
	_path(Vector2(1.5, 7.0), Vector2(7.8, -5.6), 1.5)
	_well(Vector3(-8.5, 0, 5.0))
	_knight(Vector3(-2.6, 0, 18.4), -0.1)
	_knight(Vector3(4.6, 0, 18.4), 0.1)
	_yard_swords([Rect2(5.0, 1.0, 6.0, 7.0), Rect2(-11.0, -1.0, 5.0, 4.0)])

func _lone() -> void:
	half = 8.0
	gate = Vector3(0, 0, 5)
	var h := snappedf(20.4 * d.tall, ROW)
	if d.ruin > 0.55:
		_tower(Vector2.ZERO, 4.2, h, {"broken": d.ruin, "doors": [[0.0, 0.85, 0.0, 2.85]], "hollow": 0.03, "bands": [6.9], "slits": [[1.2, 3.6], [2.6, 5.4], [-1.2, 4.5]]})
		rooms.append(Rect2(-3.0, -3.0, 6.0, 6.0))
		_rubble(Vector3(3.5, 0, 5.0), 3.4, 70)
		_rubble(Vector3(-1.2, 0.0, -1.2), 1.8, 26)
		_rubble(Vector3(-4.6, 0, -3.6), 2.4, 34)
		_ivy(Vector3(-4.25, 0, 0), Vector3(-1, 0, 0), 4.5, 10.0, 4.2)
	else:
		_stair_tower(Vector2.ZERO, 4.2, h, 0.0, {"bands": [6.9, 13.8, h - 1.5], "chip": d.ruin * 0.6, "slits": [[1.3, 3.9], [2.7, 7.8], [-1.6, 5.7], [-2.6, 12.0]],
			"wins": [[0.0, 8.4, 0.85, 2.5, true], [0.9, 15.0, 0.8, 2.3], [-0.9, 15.0, 0.8, 2.3], [PI, 15.0, 0.8, 2.3]]})
		_banner(Vector3(0, 7.9, 4.32), Vector3(0, 0, 1), 1.3, 4.4)
		_ivy(Vector3(4.25, 0, 0).rotated(Vector3.UP, 0.4), _dir(PI * 0.5 + 0.4), 4.0, 9.0, 4.2)
	_path(Vector2(0, 9.5), Vector2(0, 4.6), 1.7)
	_knight(Vector3(3.4, 0, 6.6), 0.15, 0.9)
	_yard_swords([Rect2(-6.5, 2.5, 3.6, 4.0)])
