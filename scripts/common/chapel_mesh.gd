class_name ChapelMesh
extends RefCounted
## ГОТИЧЕСКИЙ ХРАМ: зал с узкими витражами, роза над входом, колокольня со шпилем, внутри скамьи, алтарь и звёздный свод.
## Оси: дверь смотрит на +Z, пол на y = 0, земля ниже. Камни и доски собирает HomeLook, свет — shaders/chapel_stone.gdshader.
## Размеры зала и окон повторены в shaders/chapel_glass.gdshaderinc: по ним цветные пятна ложатся на пол.

enum {WALL, WOOD, STONE, TILE, VAULT, FLOOR, LEAF, GLOW, CLOTH}
const W := 4.2               # полширины зала
const T := 0.7               # толщина стены
const O := W + T
const ZF := 10.0             # лицо храма
const ZB := -8.0             # здесь начинается алтарная часть
const BAY := 3.46
const H := 8.6               # верх стен
const RIDGE := 17.6
const SPRING := 7.4          # отсюда начинается свод
const WIN := [0.7, 1.9, 5.4] # окно: полширины, низ, где сужается
const ROSE := [9.2, 1.9]     # круглое окно: высота середины, радиус
const DOOR := [1.35, 0.0, 2.7]
const TWR := Vector3(-7.1, 0.0, 7.9)   # колокольня: середина
const TH := 2.5              # и полширины
const BELF := [13.6, 19.2]   # ярус колокола
const TOP := 33.0            # конец шпиля
const ART_R := [0, 1, 2, 3, 4]         # какой рисунок в каком окне
const ART_A := [1, 3, 5, 0, 2]

var h: HomeLook
var c_wall: Color
var c_trim: Color
var c_roof: Color
var c_wood := Color(0.42, 0.28, 0.19)
var c_gold := Color(0.93, 0.72, 0.33)
var far := false
var _gv := PackedVector3Array()
var _gn := PackedVector3Array()
var _gu := PackedVector2Array()
var _bv := PackedVector3Array()
var _bn := PackedVector3Array()
var _bw := PackedVector2Array()
var _bu := PackedVector2Array()

static var mat: ShaderMaterial
static var glass: ShaderMaterial
static var beam: ShaderMaterial

static func mats() -> void:
	if mat != null:
		return
	var tex: Texture2D = load("res://sprites/chapel/glass.png")
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/chapel_stone.gdshader")
	mat.set_shader_parameter("paint", load("res://sprites/home/paint.png"))
	glass = ShaderMaterial.new()
	glass.shader = load("res://shaders/chapel_window.gdshader")
	beam = ShaderMaterial.new()
	beam.shader = load("res://shaders/chapel_beam.gdshader")
	for m: ShaderMaterial in [mat, glass, beam]:
		m.set_shader_parameter("glass", tex)

func _init(wall: Color, trim: Color, roof: Color) -> void:
	h = HomeLook.new(HomeDef.new())
	h._r.seed = 77
	c_wall = wall
	c_trim = trim
	c_roof = roof

## весь храм. deep — на сколько основание уходит вниз, steps — сколько ступеней у двери. Возвращает {body, glass, beam}
func build(deep: float, steps: int, is_far := false) -> Dictionary:
	far = is_far
	_nave(deep)
	_front(deep)
	_apse(deep)
	_tower(deep)
	_roof()
	if not far:
		_steps(deep, steps)
		_inside()
		_ivy(deep)
	return {"body": _mesh(h._v, h._n, h._c, h._u, h._w, mat), "glass": _mesh(_gv, _gn, null, _gu, null, glass), "beam": _mesh(_bv, _bn, null, _bu, _bw, beam)}

static func _mesh(v: PackedVector3Array, n: PackedVector3Array, c: Variant, u: Variant, w: Variant, m: Material) -> ArrayMesh:
	var out := ArrayMesh.new()
	if v.is_empty():
		return out
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_TEX_UV2] = w
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	out.surface_set_material(0, m)
	return out

# ───── ФОРМЫ ─────

## стрельчатый контур слева снизу по кругу: полширины, низ, где сужается
static func lance(hw: float, y0: float, ys: float, n := 6, x := 0.0) -> PackedVector2Array:
	var p := PackedVector2Array([Vector2(x - hw, y0)])
	for i in n + 1:
		var a := PI / 3.0 * float(i) / float(n)
		p.append(Vector2(x + hw - 2.0 * hw * cos(a), ys + 2.0 * hw * sin(a)))
	for i in range(n - 1, -1, -1):
		var a := PI / 3.0 * float(i) / float(n)
		p.append(Vector2(x - hw + 2.0 * hw * cos(a), ys + 2.0 * hw * sin(a)))
	p.append(Vector2(x + hw, y0))
	return p

static func ring(r: float, y: float, n := 28) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		p.append(Vector2(-cos(TAU * float(i) / n) * r, y + sin(TAU * float(i) / n) * r))
	return p

static func _v3(p: PackedVector2Array, z: float) -> PackedVector3Array:
	var o := PackedVector3Array()
	for q in p:
		o.append(Vector3(q.x, q.y, z))
	return o

# где вертикаль x входит в контур и выходит из него
static func _cut(p: PackedVector2Array, x: float) -> Vector2:
	var lo := INF
	var hi := -INF
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		if (x < minf(a.x, b.x) - 0.0001) or (x > maxf(a.x, b.x) + 0.0001):
			continue
		if absf(a.x - b.x) < 0.0001:
			lo = minf(lo, minf(a.y, b.y))
			hi = maxf(hi, maxf(a.y, b.y))
		else:
			var y := lerpf(a.y, b.y, clampf((x - a.x) / (b.x - a.x), 0.0, 1.0))
			lo = minf(lo, y)
			hi = maxf(hi, y)
	return Vector2(lo, hi)

## стена с окнами: x вдоль, y вверх, лицо в z = z1, изнанка в z = z0. top — ломаная верха
func sheet(xf: Transform3D, top: PackedVector2Array, yb: float, holes: Array, z0: float, z1: float, c: Color, back := true) -> void:
	var xs: Array[float] = []
	for p: PackedVector2Array in [top] + holes:
		for q in p:
			if q.x >= top[0].x and q.x <= top[-1].x and not xs.any(func(x: float) -> bool: return absf(x - q.x) < 0.001):
				xs.append(q.x)
	xs.sort()
	var col := h._col(c, WALL)
	for i in xs.size() - 1:
		var a := xs[i]
		var b := xs[i + 1]
		var ta := _at(top, a)
		var tb := _at(top, b)
		var gaps: Array = []          # [низ a, верх a, низ b, верх b]
		for p: PackedVector2Array in holes:
			var m := _cut(p, (a + b) * 0.5)
			if m.x < INF and m.y - m.x > 0.0001:
				var ca := _cut(p, a + 0.0002)
				var cb := _cut(p, b - 0.0002)
				gaps.append([ca.x, ca.y, cb.x, cb.y])
		gaps.sort_custom(func(p: Array, q: Array) -> bool: return p[0] + p[2] < q[0] + q[2])
		var ya := yb
		var yc := yb
		for g: Array in gaps + [[ta, ta, tb, tb]]:
			if float(g[0]) - ya > 0.0005 or float(g[2]) - yc > 0.0005:
				var q := [Vector2(a, ya), Vector2(b, yc), Vector2(b, g[2]), Vector2(a, g[0])]
				for f: Array in ([[z1, 1.0], [z0, -1.0]] if back else [[z1, 1.0]]):
					h._quad(q.map(func(v: Vector2) -> Vector3: return xf * Vector3(v.x, v.y, f[0])), xf.basis.z * float(f[1]), q.map(func(v: Vector2) -> Vector2: return v + Vector2(xf.origin.x + xf.origin.z, 0.0)), col)
			ya = g[1]
			yc = g[3]
	for p: PackedVector2Array in holes:
		reveal(xf, p, z0, z1)

static func _at(top: PackedVector2Array, x: float) -> float:
	for i in top.size() - 1:
		if x <= top[i + 1].x + 0.0001:
			return lerpf(top[i].y, top[i + 1].y, clampf(inverse_lerp(top[i].x, top[i + 1].x, x), 0.0, 1.0))
	return top[-1].y

# толща стены в проёме
func reveal(xf: Transform3D, p: PackedVector2Array, z0: float, z1: float) -> void:
	var mid := Vector2.ZERO
	for q in p:
		mid += q / float(p.size())
	var col := h._col(c_trim, STONE)
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		if a.distance_to(b) < 0.001:
			continue
		var n := (b - a).orthogonal().normalized()
		if n.dot(mid - (a + b) * 0.5) < 0.0:
			n = -n
		var l := a.distance_to(b)
		h._quad([xf * Vector3(a.x, a.y, z0), xf * Vector3(b.x, b.y, z0), xf * Vector3(b.x, b.y, z1), xf * Vector3(a.x, a.y, z1)], xf.basis * Vector3(n.x, n.y, 0), [Vector2(0, 0), Vector2(l, 0), Vector2(l, z1 - z0), Vector2(0, z1 - z0)], col, Vector2(0, 0.12))

func sw(p: PackedVector3Array, side: Vector3, w: float, t: float, c: Color, xf := Transform3D.IDENTITY, kind := STONE, taper := 1.0) -> void:
	h.sweep(p, side, w, t, kind, h._vary(c, 0.05), xf, taper)

func bar(a: Vector3, b: Vector3, c: Color, kind := STONE, be := 0.04, xf := Transform3D.IDENTITY, rough := 0.0) -> void:
	h.bar(a, b, kind, h._vary(c, 0.06), be, rough, xf)

## гранёный шпиль или столб: рёбра sides, r0 внизу, r1 наверху
func spire(o: Vector3, r0: float, r1: float, y0: float, y1: float, sides: int, kind: int, c: Color, turn := 0.0, xf := Transform3D.IDENTITY) -> void:
	var col := h._col(c, kind)
	for i in sides:
		var a := turn + TAU * float(i) / sides
		var b := turn + TAU * float(i + 1) / sides
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		var q := [o + da * r0 + Vector3.UP * y0, o + db * r0 + Vector3.UP * y0, o + db * r1 + Vector3.UP * y1, o + da * r1 + Vector3.UP * y1]
		var n := ((da + db) * 0.5).normalized() * (y1 - y0) + Vector3.UP * (r0 - r1)
		var l := r0 * 2.0 * sin(PI / sides)
		var x := float(i) * l
		h._quad(q.map(func(v: Vector3) -> Vector3: return xf * v), (xf.basis * n).normalized(), [Vector2(x, y0), Vector2(x + l, y0), Vector2(x + l * 0.5 + r1 * 0.3, y1), Vector2(x + l * 0.5 - r1 * 0.3, y1)], col, Vector2(0.0, 0.0))

## пинакль: столбик, карниз, острый верх с крючками и шариком
func pinnacle(o: Vector3, r: float, y0: float, y1: float, y2: float, xf := Transform3D.IDENTITY) -> void:
	bar(o + Vector3(-r, y0, -r), o + Vector3(r, y1, r), c_trim, STONE, 0.04, xf)
	bar(o + Vector3(-r - 0.08, y1 - 0.06, -r - 0.08), o + Vector3(r + 0.08, y1 + 0.1, r + 0.08), c_trim, STONE, 0.04, xf)
	spire(o, r * 1.32, 0.03, y1 + 0.1, y2, 4, STONE, c_trim, PI * 0.25, xf)
	if far:
		return
	for k in 3:       # крючки по рёбрам
		var t := 0.2 + 0.25 * k
		for s in 4:
			var a := PI * 0.25 + PI * 0.5 * s
			var p := o + Vector3(cos(a), 0, sin(a)) * r * 1.32 * (1.0 - t) * 1.05 + Vector3.UP * lerpf(y1, y2, t)
			h.box(xf * Transform3D(Basis(Vector3.UP, -a), p), Vector3(0.15, 0.1, 0.1), STONE, c_trim, 0.03)
	h.box(xf * Transform3D(Basis(Vector3.UP, 0.78), o + Vector3.UP * y2), Vector3(0.17, 0.2, 0.17), STONE, c_trim, 0.05)

# контрфорс: x наружу, y вверх
func buttress(xf: Transform3D, deep: float) -> void:
	h.plate(xf, PackedVector2Array([Vector2(-0.1, -deep), Vector2(1.45, -deep), Vector2(1.45, 0.75), Vector2(1.3, 0.95), Vector2(-0.1, 0.95)]), -0.52, 0.52, STONE, h._vary(c_trim, 0.05), 0.04)
	h.plate(xf, PackedVector2Array([Vector2(-0.1, 0.9), Vector2(1.25, 0.9), Vector2(1.25, 4.5), Vector2(0.8, 5.3), Vector2(-0.1, 5.3)]), -0.4, 0.4, WALL, c_wall, 0.03)
	h.plate(xf, PackedVector2Array([Vector2(-0.1, 5.2), Vector2(0.8, 5.2), Vector2(0.8, 8.0), Vector2(-0.1, 8.4)]), -0.34, 0.34, WALL, c_wall, 0.03)
	if not far:       # сливы на уступах
		sw(PackedVector3Array([Vector3(1.36, 4.42, 0), Vector3(0.74, 5.42, 0)]), Vector3(0, 0, 1), 0.92, 0.12, c_trim, xf)
	pinnacle(Vector3(0.42, 0, 0), 0.27, 7.6, 9.5, 11.6, xf)

## окно с витражом: рама, стекло, луч
func window(xf: Transform3D, p: PackedVector2Array, art: int, z0: float, lit := true) -> void:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for q in p:
		lo = lo.min(q)
		hi = hi.max(q)
	var mid := (lo + hi) * 0.5
	var zg := z0 + T * 0.5
	for i in p.size():
		for q: Vector2 in [mid, p[i], p[(i + 1) % p.size()]]:
			var u := (q - lo) / (hi - lo)
			_gv.append(xf * Vector3(q.x, q.y, zg))
			_gn.append(xf.basis.z)
			_gu.append(Vector2(0.6 + 0.4 * u.x, 1.0 - u.y) if art < 0 else Vector2((float(art) + 0.03 + 0.94 * u.x) * 0.1, 1.0 - u.y))
		if lit and not far:
			var a := p[i].lerp(mid, 0.05)
			var b := p[(i + 1) % p.size()].lerp(mid, 0.05)
			for q: Array in [[a, 0.0], [b, 0.0], [b, 1.0], [a, 0.0], [b, 1.0], [a, 1.0]]:
				_bv.append(xf * Vector3(q[0].x, q[0].y, zg))
				_bn.append(xf.basis.z)
				_bw.append(Vector2(0, q[1]))
				_bu.append(Vector2(0.8 if art < 0 else (float(art) + 0.5) * 0.1, 1.0 - ((q[0] as Vector2).y - lo.y) / (hi.y - lo.y)))

# наличник вокруг окна снаружи и изнутри
func surround(xf: Transform3D, hw: float, y0: float, ys: float, z0: float) -> void:
	for f: Array in ([[z0 + T + 0.02, 0.16, 0.11], [z0 + T + 0.07, 0.11, 0.26]] if not far else [[z0 + T + 0.02, 0.16, 0.14]]):
		sw(_v3(lance(hw + float(f[2]), y0 - 0.05, ys, 5), f[0]), Vector3(0, 0, 1), 0.16, f[1], c_trim, xf)
	bar(Vector3(-hw - 0.36, y0 - 0.26, z0 + T - 0.05), Vector3(hw + 0.36, y0 - 0.02, z0 + T + 0.24), c_trim, STONE, 0.05, xf)
	if not far:
		sw(_v3(lance(hw + 0.1, y0 - 0.05, ys, 5), z0 - 0.02), Vector3(0, 0, 1), 0.12, 0.14, c_trim, xf)
		bar(Vector3(-hw - 0.2, y0 - 0.16, z0 - 0.14), Vector3(hw + 0.2, y0 - 0.02, z0 + 0.05), c_trim, STONE, 0.04, xf)

# ───── ЧАСТИ ─────

static func side_xf(s: float, k: int) -> Transform3D:      # середина пролёта, лицо стены в z = 0
	return Transform3D(Basis(Vector3(0, 0, -s), Vector3.UP, Vector3(s, 0, 0)), Vector3(s * O, 0, ZF - T - BAY * (float(k) + 0.5)))

func _nave(deep: float) -> void:
	for s: float in [1.0, -1.0]:
		for k in 5:
			var xf := side_xf(s, k)
			var w := BAY * 0.5 + (T if k == 0 else 0.0) * 0.0
			var hole := lance(WIN[0], WIN[1], WIN[2])
			var has := s > 0.0 or k > 0
			sheet(xf, PackedVector2Array([Vector2(-w, H), Vector2(w, H)]), 0.0, [hole] if has else [], -T, 0.0, c_wall)
			if has:
				window(xf, hole, ART_R[k] if s > 0.0 else ART_R[(k + 2) % 5], -T)
				surround(xf, WIN[0], WIN[1], WIN[2], -T)
			if k > 0 and not (s < 0.0 and k == 1):
				buttress(Transform3D(Basis(Vector3(s, 0, 0), Vector3.UP, Vector3(0, 0, s)), Vector3(s * O, 0, ZF - T - BAY * float(k))), deep)
		# цоколь и карниз
		bar(Vector3(minf(s * W, s * (O + 0.16)), -deep, ZB), Vector3(maxf(s * W, s * (O + 0.16)), 0.55, ZF - 0.05), c_trim, STONE, 0.06)
		bar(Vector3(minf(s * (O - 0.1), s * (O + 0.28)), H - 0.35, ZB - 0.1), Vector3(maxf(s * (O - 0.1), s * (O + 0.28)), H, ZF - 0.2), c_trim, STONE, 0.05)
		if not far:
			var z := ZB + 0.2
			while z < ZF - 0.5:      # зубчики под карнизом
				bar(Vector3(minf(s * O, s * (O + 0.17)), H - 0.55, z), Vector3(maxf(s * O, s * (O + 0.17)), H - 0.33, z + 0.2), c_trim, STONE, 0.03)
				z += 0.45
	if not far:        # пол
		h._quad([Vector3(-W, 0, ZF), Vector3(W, 0, ZF), Vector3(W, 0, ZB), Vector3(-W, 0, ZB)], Vector3.UP, [Vector2.ZERO, Vector2(8, 0), Vector2(8, 18), Vector2(0, 18)], h._col(Color(0.78, 0.75, 0.74), FLOOR))

func _front(deep: float) -> void:
	var xf := Transform3D(Basis.IDENTITY, Vector3(0, 0, ZF))
	var top := PackedVector2Array([Vector2(-O, H + 0.4), Vector2(0, RIDGE + 0.7), Vector2(O, H + 0.4)])
	var door := lance(DOOR[0], DOOR[1], DOOR[2])
	var rose := ring(ROSE[1], ROSE[0])
	sheet(xf, top, 0.0, [door, rose], -T, 0.0, c_wall)
	window(xf, rose, -1, -T)
	for s: float in [-1.0, 1.0]:
		bar(Vector3(minf(s * DOOR[0], s * (O + 0.2)), -deep, ZF - T), Vector3(maxf(s * DOOR[0], s * (O + 0.2)), 0.55, ZF + 0.18), c_trim, STONE, 0.06)
		# скат щипца: толстый камень и крючки
		var a := Vector3(s * (O + 0.3), H + 0.05, -T * 0.5)
		var b := Vector3(0, RIDGE + 0.95, -T * 0.5)
		sw(PackedVector3Array([a, b]), Vector3(0, 0, 1), T + 0.35, 0.3, c_trim, xf)
		if not far:
			for i in 9:
				var p := a.lerp(b, (float(i) + 0.8) / 9.6) + Vector3(s * 0.2, 0.12, 0)
				h.box(xf * Transform3D(Basis(Vector3(0, 0, 1), s * 0.5), p), Vector3(0.24, 0.34, 0.3), STONE, h._vary(c_trim), 0.08)
	bar(Vector3(-DOOR[0], -deep, ZF - T), Vector3(DOOR[0], 0.0, ZF + 0.1), c_trim, STONE, 0.03)
	pinnacle(Vector3(0, 0, -T * 0.5), 0.2, RIDGE + 0.6, RIDGE + 1.3, RIDGE + 3.0, xf)
	# роза: два кольца и спицы
	for q: Array in [[ROSE[1] + 0.16, 0.3, 0.26, 0.06], [ROSE[1] + 0.42, 0.2, 0.16, 0.05]]:
		var p := _v3(ring(q[0], ROSE[0], 32), q[3])
		p.append(p[0])
		p.append(p[1])
		sw(p, Vector3(0, 0, 1), q[1], q[2], c_trim, xf)
	if not far:
		for i in 12:
			var a := TAU * (float(i) + 0.5) / 12.0 + PI / 12.0 * 0.0
			var u := Vector3(cos(a), sin(a), 0)
			sw(PackedVector3Array([u * (ROSE[1] + 0.05) + Vector3(0, ROSE[0], -T * 0.5 + 0.06), u * (ROSE[1] * 0.66) + Vector3(0, ROSE[0], -T * 0.5 + 0.06)]), Vector3(0, 0, 1), 0.12, 0.08, c_trim, xf, STONE, 0.5)
		var p := _v3(ring(ROSE[1] + 0.12, ROSE[0], 32), -T - 0.02)
		p.append(p[0])
		p.append(p[1])
		sw(p, Vector3(0, 0, 1), 0.14, 0.2, c_trim, xf)
	# портал: остроконечный навес и арки уступами
	var big := lance(2.05, 0.0, 2.7)
	sheet(xf, PackedVector2Array([Vector2(-2.75, 4.3), Vector2(0, 7.0), Vector2(2.75, 4.3)]), 0.0, [big], 0.0, 0.62, c_wall, false)
	for s: float in [-1.0, 1.0]:
		bar(Vector3(s * 2.75 - 0.06, 0.0, 0.0), Vector3(s * 2.75 + 0.06, 4.3, 0.62), c_wall, WALL, 0.02, xf)
		sw(PackedVector3Array([Vector3(s * 2.95, 4.1, 0.34), Vector3(0, 7.05, 0.34)]), Vector3(0, 0, 1), 0.85, 0.2, c_trim, xf)
		pinnacle(Vector3(s * 2.8, 0, 0.36), 0.26, 0.0, 4.6, 6.4, xf)
		bar(Vector3(s * 2.8 - 0.4, -deep, 0.0), Vector3(s * 2.8 + 0.4, 0.5, 0.78), c_trim, STONE, 0.05, xf)
	for i in (3 if not far else 1):
		var g := 0.12 + 0.22 * float(i)
		sw(_v3(lance(DOOR[0] + g, 0.0, DOOR[2], 7), 0.08 + 0.18 * float(i)), Vector3(0, 0, 1), 0.2, 0.17, c_trim.lightened(0.05) if i % 2 == 0 else c_wall.darkened(0.08), xf)
	h.box(xf * Transform3D(Basis(Vector3(0, 0, 1), PI * 0.25), Vector3(0, 7.25, 0.34)), Vector3(0.34, 0.34, 0.34), STONE, c_trim, 0.08)
	# угловая башенка справа
	var t := Vector3(O + 0.05, 0, ZF - 0.35)
	spire(t, 0.98, 0.98, -deep, 0.7, 8, STONE, c_trim, PI / 8.0)
	spire(t, 0.85, 0.85, 0.7, 12.6, 8, WALL, c_wall, PI / 8.0)
	for y: float in [0.7, 5.3, 9.2, 12.5]:
		spire(t, 1.0, 1.0, y, y + 0.22, 8, STONE, c_trim, PI / 8.0)
		spire(t, 1.0, 0.8, y + 0.22, y + 0.34, 8, STONE, c_trim, PI / 8.0)
	spire(t, 0.98, 0.04, 12.8, 17.2, 8, TILE, c_roof, PI / 8.0)
	h.box(Transform3D(Basis.IDENTITY, t + Vector3.UP * 17.25), Vector3(0.14, 0.5, 0.14), STONE, c_gold, 0.05)
	if not far:
		for s: float in [-1.0, 1.0]:       # створки распахнуты внутрь
			var half := PackedVector2Array([Vector2(0, 0.03), Vector2(DOOR[0] - 0.02, 0.03)])
			for i in 7:
				var a := PI / 3.0 * float(i) / 6.0
				half.append(Vector2(-DOOR[0] + 2.0 * DOOR[0] * cos(a) - 0.02, DOOR[2] + 2.0 * DOOR[0] * sin(a) - 0.04))
			var flip := PackedVector2Array()
			for q in half:          # петля в нуле
				flip.append(Vector2((DOOR[0] - q.x) * -s, q.y))
			var hinge := Transform3D(Basis(Vector3.UP, s * 1.75), Vector3(s * (DOOR[0] - 0.02), 0, ZF - T - 0.03))
			h.plate(hinge, flip, -0.06, 0.06, WOOD, c_wood, 0.03)
			for y: float in [0.5, 1.5, 2.5]:
				bar(Vector3(minf(0.0, -s * 1.2), y, -0.09), Vector3(maxf(0.0, -s * 1.2), y + 0.12, 0.09), Color(0.2, 0.19, 0.24), STONE, 0.02, hinge)

static func apse_xf(k: int, r: float) -> Transform3D:      # грань k = 0…4 слева направо, если смотреть от двери: x = −…+
	var a := deg_to_rad(float(k - 2) * 36.0)
	var n := Vector3(sin(a), 0, -cos(a))
	return Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), Vector3(0, 0, ZB) + n * r * cos(PI / 10.0))

static func apse_p(k: int, r: float) -> Vector3:           # углы 0…5
	var a := deg_to_rad(-90.0 + 36.0 * float(k))
	return Vector3(sin(a) * r, 0, ZB - cos(a) * r)

func _apse(deep: float) -> void:
	for k in 5:
		var xf := apse_xf(k, O)
		var t := T * cos(PI / 10.0)
		var hole := lance(WIN[0], WIN[1], WIN[2])
		var w := O * sin(PI / 10.0)
		sheet(xf, PackedVector2Array([Vector2(-w, H), Vector2(w, H)]), 0.0, [hole], -t, 0.0, c_wall)
		window(xf, hole, ART_A[k], -T)
		surround(xf, WIN[0], WIN[1], WIN[2], -T)
		bar(Vector3(-w - 0.05, -deep, -T), Vector3(w + 0.05, 0.55, 0.16), c_trim, STONE, 0.06, xf)
		bar(Vector3(-w - 0.08, H - 0.35, -0.1), Vector3(w + 0.08, H, 0.28), c_trim, STONE, 0.05, xf)
		if not far:
			h._tri(Vector3(0, 0, ZB), apse_p(k, W + 0.1), apse_p(k + 1, W + 0.1), Vector3.UP, Vector3.UP, Vector3.UP, Vector2.ZERO, Vector2(2, 3), Vector2(3, 2), h._col(Color(0.78, 0.75, 0.74), FLOOR))
	for k in 6:
		var p := apse_p(k, O)
		var n := (p - Vector3(0, 0, ZB)).normalized()
		if k == 0 or k == 5:
			p.z += 0.1
		buttress(Transform3D(Basis(n, Vector3.UP, n.cross(Vector3.UP)), p), deep)

func _roof() -> void:
	var e := Vector3(O + 0.5, H - 0.05, 0)
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * e.x, e.y, ZB)
		var b := Vector3(s * e.x, e.y, ZF - T * 0.6)
		slope(a, b, Vector3(0, RIDGE, ZF - T * 0.6), Vector3(0, RIDGE, ZB))
	for k in 5:
		var a := apse_p(k, e.x)
		var b := apse_p(k + 1, e.x)
		a.y = e.y
		b.y = e.y
		slope(a, b, Vector3(0, RIDGE, ZB), Vector3(0, RIDGE, ZB))
		sw(PackedVector3Array([a + Vector3.UP * 0.1, Vector3(0, RIDGE + 0.1, ZB)]), Vector3(1, 0, 0) if k != 0 else Vector3(0, 0, 1), 0.2, 0.16, c_roof.darkened(0.2), Transform3D.IDENTITY, STONE)
	bar(Vector3(-0.12, RIDGE - 0.1, ZB - 0.1), Vector3(0.12, RIDGE + 0.2, ZF - T), c_roof.darkened(0.2), STONE, 0.05)
	if not far:
		var z := ZB + 0.4
		while z < ZF - T - 0.3:       # гребень
			h.box(Transform3D(Basis(Vector3(1, 0, 0), PI * 0.25), Vector3(0, RIDGE + 0.3, z)), Vector3(0.07, 0.3, 0.3), STONE, c_gold.darkened(0.25), 0.03)
			z += 0.62
	# тонкий шпиль над алтарём
	var f := Vector3(0, 0, ZB + 0.6)
	spire(f, 0.5, 0.42, RIDGE - 0.8, RIDGE + 1.3, 8, STONE, c_trim)
	spire(f, 0.62, 0.03, RIDGE + 1.3, RIDGE + 6.2, 8, TILE, c_roof)
	h.box(Transform3D(Basis(Vector3.UP, 0.78), f + Vector3.UP * (RIDGE + 6.2)), Vector3(0.16, 0.6, 0.16), STONE, c_gold, 0.05)

## скат крыши с черепицей: a, b — низ, c, d — верх (c над b)
func slope(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var u := (b - a).normalized()
	var mid := (c + d) * 0.5 - (a + b) * 0.5
	var n := u.cross(mid).normalized()
	if n.y < 0.0:
		n = -n
	var dn := -(mid - u * mid.dot(u)).normalized()
	var col := h._col(c_roof.darkened(0.12), TILE)
	var l := a.distance_to(b)
	h._quad([a, b, c, d], n, [Vector2(0, 0), Vector2(l, 0), Vector2(l, 9), Vector2(0, 9)], col)
	if far:
		return
	var tile := h._tile()
	var s := 1.65
	var step := 0.56
	var rows := int(((c + d) * 0.5).distance_to((a + b) * 0.5) / step)
	for r in rows:
		var t := (float(r) + 0.35) / float(rows)
		var p := a.lerp(d, t)
		var q := b.lerp(c, t)
		var w := p.distance_to(q)
		var m := maxi(1, roundi(w / 0.66))
		var half := 0.5 if r % 2 == 0 else 0.0
		for i in m + int(half == 0.0):
			var k := clampf((float(i) + half) / float(m), 0.02, 0.98)
			var g := minf(1.0, w / 0.7)
			var b3 := (Basis(n.cross(dn), n, dn) * Basis(Vector3.RIGHT, 0.10)).scaled_local(Vector3(s * (w / float(m)) / 0.64 * g, s, s))
			h._put(tile, Transform3D(b3, p.lerp(q, k) + n * 0.07), TILE, h._vary(c_roof, 0.17))

func _tower(deep: float) -> void:
	for s in 4:
		var n := Vector3(sin(PI * 0.5 * s), 0, cos(PI * 0.5 * s))
		var xf := Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), TWR + n * TH)
		var flat := PackedVector2Array([Vector2(-TH, BELF[0]), Vector2(TH, BELF[0])])
		var slit := lance(0.42, 7.6, 10.6, 5)
		var low := lance(0.42, 2.2, 4.6, 5)
		var open := s != 1           # справа зал
		sheet(xf, flat, 0.0, [low, slit] if open else [slit], -T, 0.0, c_wall, false)
		window(xf, slit, [0, 1, 3, 4][s], -T, false)
		surround(xf, 0.42, 7.6, 10.6, -T)
		if open:
			window(xf, low, [1, 2, 4, 2][s], -T, false)
			surround(xf, 0.42, 2.2, 4.6, -T)
		bar(Vector3(-TH - 0.16, -deep, -T), Vector3(TH + 0.16, 0.7, 0.16), c_trim, STONE, 0.06, xf)
		for y: float in [6.1, BELF[0] - 0.3, BELF[1] - 0.15]:
			bar(Vector3(-TH - 0.2, y, -0.2), Vector3(TH + 0.2, y + 0.34, 0.2), c_trim, STONE, 0.07, xf)
		# ярус колокола: сквозные арки
		var arch := lance(1.15, BELF[0] + 0.5, BELF[0] + 2.9)
		sheet(xf, PackedVector2Array([Vector2(-TH, BELF[1]), Vector2(TH, BELF[1])]), BELF[0], [arch], -0.55, 0.0, c_wall)
		for q: Array in ([[0.13, 0.02, 0.2], [0.33, 0.07, 0.14]] if not far else [[0.2, 0.02, 0.2]]):
			sw(_v3(lance(1.15 + float(q[0]), BELF[0] + 0.5, BELF[0] + 2.9, 6), q[1]), Vector3(0, 0, 1), 0.18, q[2], c_trim, xf)
		# щипец над аркой, заходит на шпиль
		h.plate(xf, PackedVector2Array([Vector2(-1.5, BELF[1]), Vector2(1.5, BELF[1]), Vector2(0, BELF[1] + 2.8)]), -0.5, 0.05, WALL, c_wall, 0.03)
		for f: float in [-1.0, 1.0]:
			sw(PackedVector3Array([Vector3(f * 1.7, BELF[1] + 0.1, -0.2), Vector3(0, BELF[1] + 3.0, -0.2)]), Vector3(0, 0, 1), 0.7, 0.17, c_trim, xf)
			if not far:      # перильца
				bar(Vector3(f * 0.55 - 0.05, BELF[0] + 0.3, -0.32), Vector3(f * 0.55 + 0.05, BELF[0] + 1.2, -0.22), c_trim, STONE, 0.02, xf)
		if not far:
			bar(Vector3(-1.15, BELF[0] + 1.15, -0.36), Vector3(1.15, BELF[0] + 1.3, -0.18), c_trim, STONE, 0.03, xf)
		# угол: пилястра и пинакль
		var c := TWR + (n + Vector3.UP.cross(n)) * TH
		bar(c - Vector3(0.42, deep, 0.42), c + Vector3(0.42, 6.2, 0.42), c_trim, STONE, 0.06)
		bar(c - Vector3(0.33, -6.0, 0.33), c + Vector3(0.33, BELF[1], 0.33), c_trim, STONE, 0.05)
		pinnacle(c, 0.34, BELF[1], BELF[1] + 1.5, BELF[1] + 4.6)
	var c := TWR
	bar(c + Vector3(-TH, BELF[0] - 0.1, -TH), c + Vector3(TH, BELF[0] + 0.1, TH), c_trim, STONE, 0.02)
	bar(c + Vector3(-TH, BELF[1] - 0.2, -TH), c + Vector3(TH, BELF[1] + 0.05, TH), c_trim.darkened(0.3), STONE, 0.02)
	var rows := 16 if not far else 1
	for i in rows:       # шпиль поясами: каждый чуть нависает, как чешуя
		var t0 := float(i) / rows
		var t1 := float(i + 1) / rows
		var r0 := lerpf(TH * 1.02, 0.05, t0)
		var col := h._vary(c_roof, 0.07)
		spire(c, r0 + 0.06 * (1.0 - t0), lerpf(TH * 1.02, 0.05, t1), lerpf(BELF[1], TOP, t0), lerpf(BELF[1], TOP, t1) + 0.02, 8, TILE, col, PI / 8.0)
	if not far:
		for s in 8:
			var a := PI / 8.0 + TAU * s / 8.0
			var d := Vector3(cos(a), 0, sin(a))
			sw(PackedVector3Array([c + d * (TH * 1.05) + Vector3.UP * BELF[1], c + d * 0.07 + Vector3.UP * TOP]), d.cross(Vector3.UP), 0.16, 0.16, c_trim, Transform3D.IDENTITY, STONE, 0.5)
			for i in 9:
				var t := (float(i) + 1.0) / 10.5
				h.box(Transform3D(Basis(Vector3.UP, -a), c + d * (TH * 1.05 * (1.0 - t) + 0.14) + Vector3.UP * lerpf(BELF[1], TOP, t)), Vector3(0.26, 0.17, 0.15), STONE, c_trim, 0.05)
		# колокол
		var prof := [[0.0, 1.75], [0.16, 1.74], [0.3, 1.62], [0.38, 1.3], [0.46, 0.8], [0.6, 0.42], [0.78, 0.2], [0.8, 0.1], [0.66, 0.1]]
		for i in prof.size() - 1:
			spire(c + Vector3.UP * (BELF[0] + 1.9), prof[i + 1][0], prof[i][0], prof[i + 1][1], prof[i][1], 16, STONE, c_gold.darkened(0.3))
		h.box(Transform3D(Basis.IDENTITY, c + Vector3.UP * (BELF[0] + 2.0)), Vector3(0.2, 0.3, 0.2), STONE, Color(0.25, 0.22, 0.24), 0.08)
		bar(c + Vector3(-TH, BELF[0] + 3.6, -0.14), c + Vector3(TH, BELF[0] + 3.9, 0.14), c_wood, WOOD, 0.04)
	# золотая звезда на конце
	h.box(Transform3D(Basis.IDENTITY, c + Vector3.UP * (TOP + 0.3)), Vector3(0.1, 1.0, 0.1), STONE, c_gold, 0.03)
	for i in 2:
		h.plate(Transform3D(Basis(Vector3.UP, PI * 0.5 * i), c + Vector3.UP * (TOP + 1.35)), PackedVector2Array([Vector2(0, 0.95), Vector2(0.17, 0.17), Vector2(0, -0.6), Vector2(-0.17, 0.17)]), -0.06, 0.06, GLOW, c_gold, 0.02)
		h.plate(Transform3D(Basis(Vector3.UP, PI * 0.5 * i), c + Vector3.UP * (TOP + 1.52)), PackedVector2Array([Vector2(0.6, 0), Vector2(0, 0.17), Vector2(-0.6, 0), Vector2(0, -0.17)]), -0.06, 0.06, GLOW, c_gold, 0.02)

func _steps(deep: float, n: int) -> void:
	for i in n:
		var z := ZF + 0.6 + 0.42 * float(i)
		var y := -0.18 * float(i)
		var w := 2.3 + 0.28 * float(i)
		bar(Vector3(-w, -deep - 0.3, ZF + 0.02), Vector3(w, y - 0.005, z + 0.42), c_trim, STONE, 0.05, Transform3D.IDENTITY, 0.006)

# ───── ВНУТРИ ─────

static func vault(n := 8) -> PackedVector2Array:           # правая половина свода: от стены к вершине
	var c := 0.876
	var r := W + c
	var a1 := acos(c / r)
	var p := PackedVector2Array()
	for i in n + 1:
		var a := a1 * float(i) / n
		p.append(Vector2(r * cos(a) - c, SPRING + r * sin(a)))
	return p

func _inside() -> void:
	var v := vault()
	var blue := h._col(Color(0.16, 0.24, 0.52), VAULT)
	var z0 := ZF - T
	for s: float in [-1.0, 1.0]:
		var run := 0.0
		for i in v.size() - 1:
			var l := v[i].distance_to(v[i + 1])
			var n := Vector3(-(v[i + 1].y - v[i].y) * s, v[i + 1].x - v[i].x, 0).normalized()
			h._quad([Vector3(v[i].x * s, v[i].y, z0), Vector3(v[i].x * s, v[i].y, ZB), Vector3(v[i + 1].x * s, v[i + 1].y, ZB), Vector3(v[i + 1].x * s, v[i + 1].y, z0)], n, [Vector2(0, run), Vector2(z0 - ZB, run), Vector2(z0 - ZB, run + l), Vector2(0, run + l)], blue)
			run += l
	for k in 5:
		var a := apse_p(k, 1.0) - Vector3(0, 0, ZB)
		var b := apse_p(k + 1, 1.0) - Vector3(0, 0, ZB)
		var run := 0.0
		for i in v.size() - 1:
			var l := v[i].distance_to(v[i + 1])
			var q := [a * v[i].x + Vector3.UP * v[i].y, b * v[i].x + Vector3.UP * v[i].y, b * v[i + 1].x + Vector3.UP * v[i + 1].y, a * v[i + 1].x + Vector3.UP * v[i + 1].y]
			var m := (a + b) * 0.5
			var n := (-m.normalized() * (v[i + 1].y - v[i].y) + Vector3.DOWN * (v[i].x - v[i + 1].x)).normalized()
			var w := Vector2(v[i].x, v[i + 1].x) * 0.31
			h._quad(q.map(func(p: Vector3) -> Vector3: return p + Vector3(0, 0, ZB)), n, [Vector2(-w.x, run), Vector2(w.x, run), Vector2(w.y, run + l), Vector2(-w.y, run + l)], blue)
			run += l
	# нервюры и тонкие колонны
	var trim := c_trim.lightened(0.08)
	for k in 6:
		var z := z0 - BAY * float(k)
		if k == 0:
			z -= 0.15
		for s: float in [-1.0, 1.0]:
			var p := PackedVector3Array()
			for q in v:
				p.append(Vector3(q.x * s, q.y, z) + Vector3(0, -0.04, 0))
			sw(p, Vector3(0, 0, 1), 0.34, 0.26, trim)
			_shaft(Vector3(s * (W - 0.1), 0, z), trim)
			if k < 5:       # косые рёбра крестом
				for f: float in [0.0, 1.0]:
					var d := PackedVector3Array()
					for i in v.size():
						d.append(Vector3(v[i].x * s, v[i].y - 0.02, z0 - BAY * (float(k) + lerpf(f, 0.5, pow(1.0 - v[i].x / W, 0.8)))))
					sw(d, Vector3(0, 0, 1), 0.17, 0.17, trim)
	for k in range(1, 5):
		var a := apse_p(k, 1.0) - Vector3(0, 0, ZB)
		var p := PackedVector3Array()
		for q in v:
			p.append(a * q.x + Vector3(0, q.y - 0.04, ZB))
		sw(p, a.cross(Vector3.UP), 0.24, 0.22, trim)
		_shaft(a * (W - 0.1) + Vector3(0, 0, ZB), trim)
	bar(Vector3(-0.12, SPRING + 4.78, ZB), Vector3(0.12, SPRING + 5.05, z0), trim, STONE, 0.04)
	for k in 5:
		h.box(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, SPRING + 4.8, z0 - BAY * (float(k) + 0.5))), Vector3(0.5, 0.22, 0.5), STONE, c_gold, 0.07)
	# ковёр, скамьи
	var red := Color(0.62, 0.13, 0.2)
	bar(Vector3(-0.85, 0.0, ZB + 1.7), Vector3(0.85, 0.03, z0 - 0.3), red, CLOTH, 0.01)
	for s: float in [-1.0, 1.0]:
		bar(Vector3(s * 0.74 - 0.05, 0.02, ZB + 1.7), Vector3(s * 0.74 + 0.05, 0.036, z0 - 0.3), c_gold, CLOTH, 0.005)
	for q: Vector3 in pews():
		pew(q)
	# алтарь на двух ступенях
	bar(Vector3(-3.0, 0.0, ZB - 2.2), Vector3(3.0, 0.18, ZB + 1.7), trim, STONE, 0.04)
	bar(Vector3(-2.2, 0.15, ZB - 2.1), Vector3(2.2, 0.36, ZB + 1.1), trim, STONE, 0.04)
	bar(Vector3(-0.85, 0.36, ZB + 0.3), Vector3(0.85, 0.385, ZB + 1.1), red, CLOTH, 0.01)
	bar(Vector3(-1.15, 0.36, ZB - 1.4), Vector3(1.15, 1.3, ZB - 0.5), trim, STONE, 0.06)
	for x in 3:       # ниши на лице
		sw(_v3(lance(0.24, 0.5, 0.82, 4, 0.72 * float(x - 1)), ZB - 0.49), Vector3(0, 0, 1), 0.06, 0.07, c_gold)
	bar(Vector3(-1.3, 1.28, ZB - 1.5), Vector3(1.3, 1.42, ZB - 0.4), trim, STONE, 0.05)
	bar(Vector3(-0.5, 1.4, ZB - 1.52), Vector3(0.5, 1.44, ZB - 0.36), Color(0.93, 0.9, 0.86), CLOTH, 0.01)
	bar(Vector3(-0.5, 0.8, ZB - 0.4), Vector3(0.5, 1.43, ZB - 0.36), Color(0.93, 0.9, 0.86), CLOTH, 0.01)
	for i in 7:
		var x := -1.1 + 0.3667 * i
		candle(Vector3(x, 1.42, ZB - 1.15), 0.28 + 0.16 * (1.0 - absf(float(i) - 3.0) / 3.0) + 0.05 * float(i % 2))
	for s: float in [-1.0, 1.0]:
		stand(Vector3(s * 1.8, 0.36, ZB - 0.6))
		stand(Vector3(s * 2.55, 0.18, ZB + 1.2))
		for k in [2, 4]:
			stand(Vector3(s * (W - 0.55), 0.0, z0 - BAY * float(k)))

static func pews() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in 5:
		for s: float in [-1.0, 1.0]:
			out.append(Vector3(s * 2.3, 0, 5.6 - 1.75 * i))
	return out

func _shaft(p: Vector3, c: Color) -> void:
	spire(p, 0.17, 0.17, 0.5, SPRING - 0.35, 8, STONE, c)
	h.box(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.25), Vector3(0.5, 0.5, 0.5), STONE, c, 0.07)
	spire(p, 0.17, 0.36, SPRING - 0.4, SPRING - 0.1, 8, STONE, c_gold.lerp(c, 0.35))
	h.box(Transform3D(Basis.IDENTITY, p + Vector3.UP * (SPRING - 0.02)), Vector3(0.6, 0.18, 0.6), STONE, c, 0.05)

func pew(o: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, o)
	bar(Vector3(-1.15, 0.42, -0.22), Vector3(1.15, 0.49, 0.22), c_wood, WOOD, 0.02, xf)
	sw(PackedVector3Array([Vector3(0, 0.48, 0.2), Vector3(0, 1.08, 0.3)]), Vector3(1, 0, 0), 2.3, 0.06, c_wood, xf, WOOD)
	for s: float in [-1.0, 1.0]:
		h.plate(xf * Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(s * 1.17, 0, 0)), PackedVector2Array([Vector2(-0.28, 0.0), Vector2(0.34, 0.0), Vector2(0.38, 1.1), Vector2(0.28, 1.25), Vector2(0.18, 1.1), Vector2(-0.28, 0.62)]), -0.05, 0.05, WOOD, h._vary(c_wood.darkened(0.12)), 0.02)

func candle(p: Vector3, l: float) -> void:
	spire(p, 0.045, 0.04, 0.0, l, 8, CLOTH, Color(0.96, 0.92, 0.82))
	spire(p, 0.01, 0.034, l + 0.01, l + 0.06, 6, GLOW, Color(1.0, 0.72, 0.3))
	spire(p, 0.034, 0.002, l + 0.06, l + 0.19, 6, GLOW, Color(1.0, 0.8, 0.42))

func stand(p: Vector3) -> void:
	var g := c_gold.darkened(0.2)
	spire(p, 0.2, 0.06, 0.0, 0.14, 8, STONE, g)
	spire(p, 0.035, 0.03, 0.1, 1.35, 6, STONE, g)
	spire(p, 0.05, 0.17, 1.3, 1.42, 8, STONE, g)
	h.box(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.75), Vector3(0.11, 0.11, 0.11), STONE, g, 0.04)
	candle(p + Vector3.UP * 1.4, 0.34)

# плющ на правой стене и на колокольне
func _ivy(deep: float) -> void:
	var at := [[side_xf(1.0, 3), 1.25, 5.6], [side_xf(1.0, 1), -1.2, 4.2], [Transform3D(Basis.IDENTITY, TWR + Vector3(0, 0, TH)), -1.5, 7.5],
		[Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), TWR + Vector3(-TH, 0, 0)), 1.3, 9.0], [apse_xf(3, O), 0.95, 5.0]]
	for q: Array in at:
		for v in 3:
			var p := PackedVector3Array()
			var x: float = q[1] + 0.3 * float(v - 1)
			var y := -deep
			var hi: float = q[2] * (1.0 - 0.25 * v)
			while y < hi:
				p.append(Vector3(x, y, 0.08))
				y += 0.24
				x = clampf(x + h._r.randf_range(-0.13, 0.13), float(q[1]) - 0.7, float(q[1]) + 0.7)
				var k := clampf(y / hi, 0.0, 1.0)
				for i in roundi(7.0 - 4.0 * k):
					var w := Vector3(x + h._r.randfn(0.0, 0.3 - 0.12 * k), y + h._r.randf_range(-0.15, 0.15), h._r.randf_range(0.1, 0.24))
					h._leaf(q[0], w, Vector3(h._r.randf_range(-0.5, 0.5), h._r.randf_range(-0.1, 0.8), 1.0), h._r.randf_range(0.24, 0.38), Color(0.28, 0.5, 0.25) if h._r.randf() < 0.7 else Color(0.46, 0.64, 0.3))
			if p.size() > 1:
				h.sweep(p, Vector3(1, 0, 0), 0.05, 0.04, WOOD, Color(0.38, 0.29, 0.2), q[0], 0.4)

# ───── ТВЁРДОЕ ─────

## коробки и клинья, в которые упирается герой
static func solid(body: StaticBody3D, deep: float, steps: int) -> void:
	_bx(body, Vector3(0, -deep * 0.5, 1.0), Vector3(O * 2.0, deep, 18.0))                                 # пол
	for s: float in [-1.0, 1.0]:
		_bx(body, Vector3(s * (W + T * 0.5), H * 0.5, (ZF + ZB) * 0.5), Vector3(T, H, ZF - ZB))
		_bx(body, Vector3(s * (O + DOOR[0]) * 0.5, 4.5, ZF - T * 0.5), Vector3(O - DOOR[0], 9.0, T))
		_bx(body, Vector3(s * 2.5, 2.2, ZF + 0.33), Vector3(0.9, 4.4, 0.7))
		_hull(body, [Vector3(s * (O + 0.5), H, ZB), Vector3(s * (O + 0.5), H, ZF), Vector3(0, RIDGE, ZB), Vector3(0, RIDGE, ZF), Vector3(s * (O + 0.5), H - 0.3, ZB), Vector3(s * (O + 0.5), H - 0.3, ZF), Vector3(0, RIDGE - 0.6, ZB), Vector3(0, RIDGE - 0.6, ZF)])
		for k in range(1, 5):
			if s > 0.0 or k > 1:
				_bx(body, Vector3(s * (O + 0.6), 2.4, ZF - T - BAY * float(k)), Vector3(1.3, 4.8 + 2.0 * deep, 0.8))
	_hull(body, [Vector3(-DOOR[0], DOOR[2] + 0.9, ZF), Vector3(DOOR[0], DOOR[2] + 0.9, ZF), Vector3(0, 5.0, ZF), Vector3(-O, H + 0.4, ZF), Vector3(O, H + 0.4, ZF), Vector3(0, RIDGE + 0.8, ZF),
		Vector3(-DOOR[0], DOOR[2] + 0.9, ZF - T), Vector3(DOOR[0], DOOR[2] + 0.9, ZF - T), Vector3(-O, H + 0.4, ZF - T), Vector3(O, H + 0.4, ZF - T), Vector3(0, RIDGE + 0.8, ZF - T)])
	var ap := [Vector3(0, RIDGE, ZB), Vector3(0, H + 2.0, ZB)]
	for k in 6:
		ap.append(apse_p(k, O + 0.5) + Vector3.UP * H)
		if k < 5:
			var cs := _bx(body, Vector3.ZERO, Vector3(O * 0.64, H + deep, T))
			cs.transform = apse_xf(k, O) * Transform3D(Basis.IDENTITY, Vector3(0, (H - deep) * 0.5, -T * 0.5))
		var p := apse_p(k, O + 0.6)
		var b := _bx(body, Vector3.ZERO, Vector3(1.3, 4.8 + 2.0 * deep, 0.8))
		var n := apse_p(k, 1.0) - Vector3(0, 0, ZB)
		b.transform = Transform3D(Basis(n, Vector3.UP, n.cross(Vector3.UP)), p + Vector3.UP * 2.4)
	_hull(body, ap)
	_hull(body, range(6).map(func(k: int) -> Vector3: return apse_p(k, O)) + range(6).map(func(k: int) -> Vector3: return apse_p(k, O) + Vector3.DOWN * deep))
	_bx(body, TWR + Vector3(0, (BELF[0] + 0.1 - deep) * 0.5, 0), Vector3(TH * 2.0 + 0.3, BELF[0] + 0.1 + deep, TH * 2.0 + 0.3))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_bx(body, TWR + Vector3(x * (TH - 0.55), (BELF[0] + BELF[1]) * 0.5, z * (TH - 0.55)), Vector3(1.4, BELF[1] - BELF[0], 1.4))
	var sp := [TWR + Vector3.UP * TOP]
	for i in 8:
		sp.append(TWR + Vector3(cos(PI / 8.0 + TAU * i / 8.0) * TH, BELF[1] - 0.2, sin(PI / 8.0 + TAU * i / 8.0) * TH))
	_hull(body, sp)
	_bx(body, Vector3(O + 0.05, 6.4, ZF - 0.35), Vector3(1.6, 12.8 + deep, 1.6))
	if steps > 0:          # ступени — пологий спуск, чтобы нога не цеплялась
		var z := ZF + 0.55
		var e := z + 0.42 * float(steps) + 0.1
		var y := -0.18 * float(steps)
		_bx(body, Vector3(0, -deep * 0.5, (ZF + z) * 0.5), Vector3(4.6, deep, z - ZF + 0.02))
		_hull(body, [Vector3(-2.3, 0, z), Vector3(2.3, 0, z), Vector3(-2.3 - 0.28 * steps, y, e), Vector3(2.3 + 0.28 * steps, y, e), Vector3(-2.3, -deep, z), Vector3(2.3, -deep, z), Vector3(-2.3 - 0.28 * steps, -deep - 0.2, e), Vector3(2.3 + 0.28 * steps, -deep - 0.2, e)])

static func furniture(body: StaticBody3D) -> void:
	for q in pews():
		_bx(body, q + Vector3(0, 0.25, 0), Vector3(2.4, 0.5, 0.45))
		_bx(body, q + Vector3(0, 0.6, 0.28), Vector3(2.4, 1.1, 0.12))
	_bx(body, Vector3(0, 0.09, ZB - 0.25), Vector3(6.0, 0.18, 3.9))
	_bx(body, Vector3(0, 0.27, ZB - 0.5), Vector3(4.4, 0.18, 3.2))
	_bx(body, Vector3(0, 0.9, ZB - 0.95), Vector3(2.6, 1.05, 1.1))

static func _bx(body: StaticBody3D, c: Vector3, s: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	cs.shape = b
	cs.position = c
	body.add_child(cs)
	return cs

static func _hull(body: StaticBody3D, pts: Array) -> void:
	var cs := CollisionShape3D.new()
	var b := ConvexPolygonShape3D.new()
	b.points = PackedVector3Array(pts)
	cs.shape = b
	body.add_child(cs)
