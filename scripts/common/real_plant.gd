@tool
class_name RealPlant
extends RefCounted
## Реалистичный вид растений, которые собирают на E (MaterialDef → «Растение»). Цвета, размер и вид — из материала.
## Лепестки, листья и шляпки — настоящая форма с цветом в вершинах (shaders/real_plant.gdshader), куст — листва деревьев.

var m: MaterialDef
var kit: RealMesh
var rng: RandomNumberGenerator
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var u := PackedVector2Array()
var ix := PackedInt32Array()

## grass — высота травы вокруг, м (0 — травы нет)
static func build(md: MaterialDef, r: RandomNumberGenerator, k: RealMesh, grass := 0.0) -> ArrayMesh:
	if md.real_model != null:
		var own := RealMesh.model(md.real_model, md.plant_size)
		if own != null:
			return own
	var p := RealPlant.new()
	p.m = md
	p.kit = k
	p.rng = r
	var S := md.plant_size
	if md.plant in [1, 3, 5]:
		S = maxf(S, grass * k.d.plant_over_grass)
	S *= r.randf_range(0.85, 1.15)
	var out := ArrayMesh.new()
	match md.plant:
		1:
			p._flowers(S)
		2:
			match md.bush_form:
				0:
					var form := PlantGen.bush_twigs(S, r)
					out = k.shrub(S, form[1], md.plant_color2, r.randi())
					p._shrub(S, form)
				1:
					p._cactus(S)
				_:
					out = k.bush(S, md.plant_color2, r.randi())
					p._berries(S)
		3:
			p._mushrooms(S)
		4:
			p._crystals(S)
		5:
			p._tuft(S)
		_:
			return p._ore()
	if not p.ix.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = p.v
		arr[Mesh.ARRAY_NORMAL] = p.n
		arr[Mesh.ARRAY_COLOR] = p.c
		arr[Mesh.ARRAY_TEX_UV] = p.u
		arr[Mesh.ARRAY_INDEX] = p.ix
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, k.plant_mat())
	return out

## что за цветок: 1 — ромашка, 2 — колокольчик, 3 — пять круглых лепестков
static func flower_kind(md: MaterialDef) -> int:
	if md.real_flower > 0:
		return md.real_flower
	if md.plant_color.s < 0.2:
		return 1
	return 2 if md.plant_color.h > 0.5 and md.plant_color.h < 0.68 else 3

func _put(p: Vector3, nn: Vector3, col: Color, sway: float, uv: Vector2) -> void:
	v.append(p)
	n.append(nn)
	c.append(Color(col, sway))
	u.append(uv)

# полоса вдоль pts: в каждой точке своя полуширина и цвет
func _strip(pts: PackedVector3Array, side: Vector3, wid: PackedFloat32Array, a: Color, b: Color, s0: float, s1: float) -> void:
	var q := v.size()
	for i in pts.size():
		var t := float(i) / float(pts.size() - 1)
		var along := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var nn := side.cross(along).normalized()
		if nn.y < 0.0:
			nn = -nn
		for e: float in [-1.0, 1.0]:
			_put(pts[i] + side * wid[i] * e, (nn + side * e * 0.3).normalized(), a.lerp(b, t), lerpf(s0, s1, t), Vector2(0, 0.4))
		if i > 0:
			var x := q + i * 2
			ix.append_array([x - 2, x - 1, x, x - 1, x + 1, x])

# тело вращения: ряды [радиус, высота] вокруг оси; shape — неровность по кругу
func _lathe(o: Vector3, axis: Vector3, rows: Array, cols: Array, sides: int, sway: float, uv := Vector2.ZERO) -> void:
	var x := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := axis.cross(x)
	var q := v.size()
	for i in rows.size():
		var r0: Vector2 = rows[maxi(i - 1, 0)]
		var r1: Vector2 = rows[mini(i + 1, rows.size() - 1)]
		var sl := (r1 - r0).normalized()
		for j in sides + 1:
			var a := TAU * float(j) / float(sides)
			var d := x * cos(a) + z * sin(a)
			_put(o + d * (rows[i] as Vector2).x + axis * (rows[i] as Vector2).y, (d * sl.y - axis * sl.x).normalized(), cols[mini(i, cols.size() - 1)], sway, uv)
		if i > 0:
			for j in sides:
				var k := q + i * (sides + 1) + j
				var p := k - sides - 1
				ix.append_array([p, k, p + 1, p + 1, k, k + 1])

func _ball(o: Vector3, r: float, col: Color, sway: float, uv := Vector2.ZERO) -> void:
	var rows := []
	for i in 6:
		var a := PI * float(i) / 5.0
		rows.append(Vector2(sin(a) * r, -cos(a) * r))
	_lathe(o, Vector3.UP, rows, [col.darkened(0.25), col.darkened(0.15), col, col, col.lightened(0.15), col.lightened(0.2)], 7, sway, uv)

func _curve(a: Vector3, b: Vector3, bend: Vector3, seg: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in seg + 1:
		var t := float(i) / float(seg)
		out.append(a.lerp(b, t) + bend * sin(t * PI))
	return out

func _stem(pts: PackedVector3Array, w: float, col: Color, sway: float) -> void:
	var wid := PackedFloat32Array()
	for i in pts.size():
		wid.append(w * lerpf(1.0, 0.6, float(i) / float(pts.size() - 1)))
	_strip(pts, Vector3.RIGHT, wid, col.darkened(0.3), col, 0.0, sway)
	_strip(pts, Vector3.BACK, wid, col.darkened(0.3), col, 0.0, sway)

# лист или лепесток: от o в сторону dir, концом вверх на lift, со сгибом
func _blade(o: Vector3, dir: Vector3, ln: float, w: float, lift: float, droop: float, round_tip: float, a: Color, b: Color, s0: float, s1: float) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	var pts := PackedVector3Array()
	var wid := PackedFloat32Array()
	for i in 6:
		var t := float(i) / 5.0
		pts.append(o + dir * ln * t + Vector3.UP * ln * (lift * t - droop * t * t))
		var narrow := sin(PI * pow(t * 0.94 + 0.06, 0.75))
		var wide := sqrt(maxf(0.0, 1.0 - pow(absf(t * 1.35 - 0.7) / 0.7, 2.6))) if t > 0.0 else 0.35
		wid.append(w * lerpf(narrow, wide, round_tip))
	_strip(pts, side, wid, a, b, s0, s1)

func _dir(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))

func _flowers(S: float) -> void:
	var kind := flower_kind(m)
	var green := m.plant_color2
	for i in rng.randi_range(5, 9):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, S * 0.42)
		var b := _dir(a) * r - Vector3.UP * 0.05
		var hh := S * rng.randf_range(0.6, 1.0)
		var t := b + Vector3(rng.randf_range(-0.12, 0.12) * S, hh, rng.randf_range(-0.12, 0.12) * S)
		var sway := hh * 1.4
		var pts := _curve(b, t, _dir(rng.randf() * TAU) * hh * 0.08, 5)
		_stem(pts, S * 0.012, green, sway)
		for k in rng.randi_range(2, 4):
			_blade(b + Vector3.UP * 0.04, _dir(rng.randf() * TAU), S * rng.randf_range(0.25, 0.42), S * 0.035, rng.randf_range(0.6, 1.3), 0.5, 0.0, green.darkened(0.2), green.lightened(0.1), 0.0, 0.3)
		match kind:
			1:
				_open_flower(t, S * 0.15, 13, 0.24, 0.0, sway)
			2:
				for k in rng.randi_range(4, 6):
					var f := 1.0 - 0.1 * float(k)
					var at := b.lerp(t, f) + Vector3(0, 0, 0)
					var d := _dir(a + float(k) * 2.4)
					var tip := at + d * S * 0.09 + Vector3.UP * S * 0.02
					_stem(_curve(at, tip, Vector3.UP * S * 0.03, 3), S * 0.006, green, sway)
					_bell(tip, (Vector3.DOWN + d * 0.45).normalized(), S * 0.13 * lerpf(1.0, 1.25, float(k) / 5.0), sway)
			_:
				_open_flower(t, S * 0.15, 5, 0.62, 1.0, sway)

# раскрытый цветок, наклонён немного к свету
func _open_flower(t: Vector3, r: float, petals: int, wid: float, round_tip: float, sway: float) -> void:
	var from := v.size()
	var col := m.plant_color
	for ring in (2 if petals > 6 else 1):
		for k in petals:
			var a := TAU * (float(k) + 0.5 * ring) / float(petals) + rng.randf_range(-0.06, 0.06)
			_blade(t + Vector3.UP * r * 0.03 * ring, _dir(a), r * rng.randf_range(0.9, 1.05) * (1.0 - 0.15 * ring), r * wid, 0.28 + 0.2 * ring, 0.32, round_tip,
				col.darkened(0.22), col.lightened(0.08), sway, sway)
	var mid := m.real_center
	_lathe(t + Vector3.UP * r * 0.02, Vector3.UP, [Vector2(r * 0.3, 0), Vector2(r * 0.27, r * 0.12), Vector2(r * 0.14, r * 0.2), Vector2(0.0, r * 0.22)],
		[mid.darkened(0.3), mid, mid.lightened(0.1), mid.lightened(0.1)], 8, sway)
	var tilt := Basis(_dir(rng.randf() * TAU), rng.randf_range(0.2, 0.7))
	for i in range(from, v.size()):
		v[i] = t + tilt * (v[i] - t)
		n[i] = tilt * n[i]

func _bell(o: Vector3, down: Vector3, r: float, sway: float) -> void:
	var col := m.plant_color
	_lathe(o, down, [Vector2(0.0, -r * 0.05), Vector2(r * 0.26, r * 0.08), Vector2(r * 0.38, r * 0.45), Vector2(r * 0.4, r * 0.9), Vector2(r * 0.62, r * 1.2)],
		[m.plant_color2, col.darkened(0.25), col, col.lightened(0.1), col.lightened(0.28)], 10, sway, Vector2(0, 0.5))
	_lathe(o, down, [Vector2(r * 0.05, r * 0.4), Vector2(r * 0.05, r * 1.15), Vector2(0.0, r * 1.2)], [m.real_center], 4, sway)

func _berries(S: float) -> void:
	for i in int(m.plant_dots * 60.0):
		var a := rng.randf() * TAU
		var y := rng.randf_range(-0.1, 0.95)
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		_ball(Vector3(0, S * 0.45, 0) + d * Vector3(S * 0.56, S * 0.46, S * 0.56), S * rng.randf_range(0.025, 0.04), m.plant_color, 0.2, Vector2(0.35, 0))

# веточки и ягоды куста; листва — картинками (RealMesh.shrub)
func _shrub(S: float, form: Array) -> void:
	var wood := Color(0.36, 0.26, 0.17)
	for t: Array in form[0]:
		var pts := PackedVector3Array()
		for i in 6:
			var k := float(i) / 5.0
			pts.append((t[0] as Vector3).lerp(t[1], k).lerp((t[1] as Vector3).lerp(t[2], k), k))
		_stem(pts, S * 0.014, wood, 0.15)
	for t: Array in form[1]:
		var mid: Vector3 = t[0]
		var r: Vector3 = t[1]
		for g in 3:   # ягоды висят кистями по 2–4 у края пучка
			if rng.randf() > m.plant_dots * 1.6:
				continue
			var at := mid + _dir(rng.randf() * TAU) * r.x * 0.95 - Vector3.UP * r.y * rng.randf_range(-0.3, 0.6)
			for i in rng.randi_range(2, 4):
				var sz := S * rng.randf_range(0.02, 0.03)
				_ball(at + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 0.6), rng.randf_range(-1, 1)) * S * 0.035, sz, m.plant_color, 0.2, Vector2(0.35, 0))

# опунция: плоские лепёшки одна на другой, по верхнему краю — плоды
func _cactus(S: float) -> void:
	var green := m.plant_color2
	for p: Array in PlantGen.cactus_pads(S, rng):
		var mid: Vector3 = p[0]
		var up: Vector3 = p[1]
		var nn: Vector3 = p[2]
		var h: float = p[3]
		var side := up.cross(nn)
		var from := v.size()
		var rows := []
		for i in 9:
			var a := PI * float(i) / 8.0
			rows.append(Vector2(sin(a) * h, -cos(a) * h * 0.17))
		_lathe(mid, nn, rows, [green.darkened(0.08), green, green.lightened(0.06)], 18, 0.0)
		for i in range(from, v.size()):   # книзу лепёшка уже
			var o := v[i] - mid
			var k := o.dot(up) / h
			v[i] -= side * o.dot(side) * (0.25 - 0.12 * k)
			_dim(i, 0.75 + 0.25 * clampf(k * 0.5 + 0.7, 0.0, 1.0))
		for i in 14:   # колючки пучками
			var a := rng.randf() * TAU
			var q := sqrt(rng.randf()) * 0.85
			var f := 1.0 if i % 2 == 0 else -1.0
			var o := mid + (up * sin(a) + side * cos(a) * 0.72) * h * q + nn * f * h * 0.17 * sqrt(1.0 - q * q)
			_lathe(o, (nn * f + up * 0.3).normalized(), [Vector2(h * 0.012, 0), Vector2(0.0, h * 0.12)], [Color(0.95, 0.9, 0.75)], 3, 0.0)
		for k: float in [-0.7, -0.25, 0.25, 0.7]:
			if rng.randf() < m.plant_dots * 1.2:
				var d := (up * cos(k) + side * sin(k) * 0.75).normalized()
				var o := mid + (up * cos(k) + side * sin(k) * 0.78) * h * 0.96
				var w := S * 0.03
				_lathe(o, d, [Vector2(w * 0.5, 0), Vector2(w, w * 0.9), Vector2(w * 0.95, w * 1.9), Vector2(w * 0.6, w * 2.5), Vector2(0.0, w * 2.3)],
					[m.plant_color.darkened(0.25), m.plant_color, m.plant_color, m.plant_color.lightened(0.15)], 9, 0.0, Vector2(0.2, 0.1))

func _dim(i: int, k: float) -> void:
	c[i] = Color(c[i].r * k, c[i].g * k, c[i].b * k, c[i].a)

func _mushrooms(S: float) -> void:
	var leg := Color(0.93, 0.9, 0.82)
	for i in rng.randi_range(2, 4):
		var k := 1.0 if i == 0 else rng.randf_range(0.35, 0.7)
		var b := _dir(rng.randf() * TAU) * (0.0 if i == 0 else S * 0.42)
		var hh := S * 0.62 * k
		var ax := (Vector3.UP + _dir(rng.randf() * TAU) * 0.12).normalized()
		_lathe(b, ax, [Vector2(S * 0.13 * k, -0.06), Vector2(S * 0.115 * k, hh * 0.15), Vector2(S * 0.075 * k, hh * 0.5), Vector2(S * 0.07 * k, hh * 0.95)],
			[leg.darkened(0.35), leg.darkened(0.1), leg, leg.darkened(0.12)], 12, 0.0)
		# юбочка
		_lathe(b + ax * hh * 0.66, ax, [Vector2(S * 0.07 * k, 0.0), Vector2(S * 0.14 * k, -hh * 0.09)], [leg, leg.darkened(0.12)], 14, 0.0)
		var R := S * 0.38 * k
		var H := S * 0.27 * k
		var o := b + ax * hh * 0.82
		var col := m.plant_color
		var rows := [Vector2(S * 0.06 * k, H * 0.18), Vector2(R * 0.6, H * 0.1), Vector2(R * 0.97, -H * 0.06)]
		var cols := [leg.darkened(0.45), leg.darkened(0.25), leg.darkened(0.08)]
		for j in 8:
			var a := PI * 0.5 * float(j) / 7.0
			rows.append(Vector2(cos(a) * R, sin(a) * H))
			cols.append(col.darkened(0.3 * (1.0 - float(j) / 7.0)).lightened(0.1 * float(j) / 7.0))
		_lathe(o, ax, rows, cols, 20, 0.0, Vector2(0.25, 0.1))
		# пятна — плоские бугорки на шляпке
		for j in int(m.plant_dots * 26.0):
			var a := rng.randf() * TAU
			var e := asin(rng.randf_range(0.18, 0.99))
			var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
			var q := Basis(Quaternion(Vector3.UP, ax))
			var p := o + q * (d * Vector3(R, H, R))
			var nn := (q * (d / Vector3(R, H, R))).normalized()
			var w := R * rng.randf_range(0.05, 0.13)
			_lathe(p, nn, [Vector2(w, -w * 0.1), Vector2(w * 0.75, w * 0.28), Vector2(0.0, w * 0.4)], [leg.darkened(0.08), leg, leg], 7, 0.0)

# шестигранные кристаллы с остриём: грани плоские
func _crystals(S: float) -> void:
	var col := m.plant_color
	for i in rng.randi_range(5, 9):
		var a := rng.randf() * TAU
		var b := _dir(a) * rng.randf_range(0.02, S * 0.3) - Vector3.UP * 0.05
		var ax := (Vector3.UP + _dir(a) * rng.randf_range(0.15, 0.6)).normalized() if i > 0 else Vector3.UP
		var hh := S * (1.0 if i == 0 else rng.randf_range(0.3, 0.75))
		var w := S * 0.13 * sqrt(hh / S)
		var x := ax.cross(Vector3.FORWARD).normalized().rotated(ax, rng.randf() * TAU)
		var z := ax.cross(x)
		for j in 6:
			var a0 := TAU * float(j) / 6.0
			var a1 := TAU * float(j + 1) / 6.0
			var d0 := x * cos(a0) + z * sin(a0)
			var d1 := x * cos(a1) + z * sin(a1)
			var sh := col.lightened(rng.randf_range(0.0, 0.3)) if j % 2 == 0 else col.darkened(rng.randf_range(0.0, 0.25))
			var top := hh * 0.72
			var pts := [b + d0 * w * 0.8, b + d1 * w * 0.8, b + d1 * w + ax * top, b + d0 * w + ax * top, b + ax * hh]
			var q := v.size()
			var nn := ((d0 + d1) * 0.5).normalized()
			for k in 4:
				_put(pts[k], nn, sh.darkened(0.35) if k < 2 else sh, 0.0, Vector2(1, 0.3))
			ix.append_array([q, q + 2, q + 1, q, q + 3, q + 2])
			nn = (nn * hh * 0.28 + ax * w).normalized()
			q = v.size()
			for p: Vector3 in [pts[3], pts[2], pts[4]]:
				_put(p, nn, sh.lightened(0.15), 0.0, Vector2(1, 0.3))
			ix.append_array([q, q + 2, q + 1])

func _tuft(S: float) -> void:
	var green := m.plant_color2
	for i in 26:
		var a := rng.randf() * TAU
		var b := _dir(a) * rng.randf_range(0.0, S * 0.16) - Vector3.UP * 0.04
		var hh := S * rng.randf_range(0.5, 1.0)
		_blade(b, _dir(a + rng.randf_range(-0.6, 0.6)), hh * 0.45, S * 0.018, hh / (hh * 0.45) * 1.25, hh / (hh * 0.45) * 0.45, 0.0, green.darkened(0.3), green.lightened(0.15), 0.0, hh)
	for i in int(ceil(m.plant_dots * 14.0)):
		var t := _dir(rng.randf() * TAU) * S * rng.randf_range(0.05, 0.28) + Vector3.UP * S * rng.randf_range(0.85, 1.15)
		_stem(_curve(Vector3(t.x * 0.2, -0.04, t.z * 0.2), t, Vector3.ZERO, 4), S * 0.008, green, S)
		for k in 7:   # метёлка
			_ball(t - Vector3.UP * S * 0.028 * float(k) + _dir(float(k) * 2.4) * S * 0.014, S * 0.017, m.plant_color, S)

func _ore() -> ArrayMesh:
	var r2 := RandomNumberGenerator.new()
	r2.seed = rng.randi()
	var vg := PlantGen.build(m, r2, m.plant_size / 16.0 / maxf(m.plant_voxel, 0.05))
	return kit.stone(vg, PlantGen.colors(m))
