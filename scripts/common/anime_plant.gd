@tool
class_name AnimePlant
extends RealPlant
## РАСТЕНИЯ В АНИМЕ-ВИДЕ (галочка things в config/anime.tres): крупные лепестки и листья с жилками, круглые ягоды, свет с чёткой тенью
## (shaders/plant_toon.gdshader). Какое растение, его цвета и размер — из материала (MaterialDef → «Растение»), как и у кубиков.

enum {BODY, LEAF, PETAL, GEM}

static var _mat: ShaderMaterial = null

var w := PackedVector2Array()
var kind := BODY           # что сейчас лепим
var shine := 0.0           # насколько светится само
var rocks: ArrayMesh = null

static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/plant_toon.gdshader")
	_mat.set_shader_parameter("look", AnimeBody.conf().look)
	return _mat

## grass — высота травы вокруг, м. glow — светятся ли лепестки (ночной цветок)
static func make(md: MaterialDef, r: RandomNumberGenerator, grass := 0.0, glow := 0.0) -> ArrayMesh:
	if md.real_model != null:
		var own := RealMesh.model(md.real_model, md.plant_size)
		if own != null:
			return own
	var p := AnimePlant.new()
	p.m = md
	p.rng = r
	p.shine = glow
	var S := md.plant_size
	if md.plant in [1, 3, 5]:
		S = maxf(S, grass * 1.2)
	S *= r.randf_range(0.88, 1.12)
	match md.plant:
		1: p._flowers(S)
		2:
			if md.bush_form == 1:
				p._cactus(S)
			else:
				p._bush(S)
		3: p._mushrooms(S)
		4: p._crystals(S)
		5: p._tuft(S)
		7: p._pumpkin(S)
		_: p._rock(S)
	return p.done()

func done() -> ArrayMesh:
	var out := rocks if rocks != null else ArrayMesh.new()
	if ix.is_empty():
		return out
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = u
	arr[Mesh.ARRAY_TEX_UV2] = w
	arr[Mesh.ARRAY_INDEX] = ix
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(out.get_surface_count() - 1, mat())
	return out

func _put(p: Vector3, nn: Vector3, col: Color, sway: float, uv: Vector2) -> void:
	super(p, nn, col, sway, uv)
	w.append(Vector2(kind, shine if kind in [PETAL, GEM] else 0.0))

# лист или лепесток: выгнутая полоса из двух половинок. fold — насколько сложен вдоль жилки
func _sheet(pts: PackedVector3Array, side: Vector3, wid: PackedFloat32Array, a: Color, b: Color, s0: float, s1: float, fold := 0.25) -> void:
	var q := v.size()
	var m1 := pts.size() - 1
	for i in pts.size():
		var t := float(i) / float(m1)
		var along := (pts[mini(i + 1, m1)] - pts[maxi(i - 1, 0)]).normalized()
		var nn := side.cross(along).normalized()
		if nn.y < -0.15:
			nn = -nn
		var col := a.lerp(b, t)
		for e: float in [-1.0, 0.0, 1.0]:
			_put(pts[i] + side * wid[i] * e + nn * absf(e) * wid[i] * fold, (nn - side * e * fold * 1.6).normalized(), col, lerpf(s0, s1, t), Vector2(e, t))
		if i > 0:
			var x := q + i * 3
			for k in 2:
				ix.append_array([x - 3 + k, x - 2 + k, x + k, x - 2 + k, x + 1 + k, x + k])

const LEAFY := [0.12, 0.72, 1.0, 0.9, 0.6, 0.0]         # полуширина листа от черешка к кончику
const BUSHY := [0.15, 0.95, 0.8, 0.0]                  # лист куста: их много, точек меньше
const ROUND := [0.22, 0.66, 0.95, 1.0, 0.74, 0.16]      # круглый лепесток
const LONGY := [0.35, 0.75, 0.95, 1.0, 0.8, 0.2]        # длинный с тупым концом
const SHARP := [0.4, 0.9, 1.0, 0.78, 0.42, 0.0]         # острый

func _petal(o: Vector3, dir: Vector3, ln: float, wd: float, lift: float, droop: float, form: Array, a: Color, b: Color, s0: float, s1: float, fold := 0.25) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	var pts := PackedVector3Array()
	var wid := PackedFloat32Array()
	for i in form.size():
		var t := float(i) / float(form.size() - 1)
		pts.append(o + dir * ln * t + Vector3.UP * ln * (lift * t - droop * t * t))
		wid.append(wd * float(form[i]))
	_sheet(pts, side, wid, a, b, s0, s1, fold)

# круглый стебель
func _stem(pts: PackedVector3Array, wd: float, col: Color, sway: float) -> void:
	var was := kind
	kind = BODY
	var q := v.size()
	var k := 5
	for i in pts.size():
		var t := float(i) / float(pts.size() - 1)
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var x := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
		var z := d.cross(x)
		for j in k:
			var a := TAU * float(j) / float(k)
			var o := x * cos(a) + z * sin(a)
			_put(pts[i] + o * wd * lerpf(1.0, 0.65, t), o, col.darkened(0.25 * (1.0 - t)), sway * t, Vector2(0, t))
			if i > 0:
				var p := q + (i - 1) * k
				var j2 := (j + 1) % k
				ix.append_array([p + j, p + k + j, p + j2, p + j2, p + k + j, p + k + j2])
	kind = was

func _ball(o: Vector3, r: float, col: Color, sway: float, uv := Vector2.ZERO) -> void:
	var was := kind
	kind = BODY
	var rows := []
	for i in 6:
		var a := PI * float(i) / 5.0
		rows.append(Vector2(sin(a) * r, -cos(a) * r))
	_lathe(o, Vector3.UP, rows, [col.darkened(0.2), col.darkened(0.1), col, col.lightened(0.05), col.lightened(0.1), col.lightened(0.1)], 7, sway, uv)
	kind = was

func _tilt(from: int, o: Vector3, b: Basis) -> void:
	for i in range(from, v.size()):
		v[i] = o + b * (v[i] - o)
		n[i] = b * n[i]

# ───── ЦВЕТЫ ─────

func _flowers(S: float) -> void:
	var green := m.plant_color2.lightened(0.06)
	var night := m.id == "moonflower"
	var sort := 4 if night else flower_kind(m)
	var amount := rng.randi_range(4, 6)
	# розетка крупных листьев у земли: цветок не торчит из пустоты
	kind = LEAF
	for i in 8:
		var a := TAU * float(i) / 8.0 + rng.randf_range(-0.25, 0.25)
		_petal(_dir(a) * S * 0.04 - Vector3.UP * 0.03, _dir(a), S * rng.randf_range(0.34, 0.5), S * rng.randf_range(0.055, 0.075), rng.randf_range(0.7, 1.2), 0.75, LEAFY, green.darkened(0.28), green.lightened(0.04), 0.0, 0.25)
	for i in amount:
		var a := TAU * (float(i) + rng.randf_range(-0.25, 0.25)) / float(maxi(amount - 1, 1))
		var out := S * (0.03 if i == 0 else rng.randf_range(0.2, 0.36))
		var hh := S * (1.0 if i == 0 else rng.randf_range(0.6, 0.9))
		var b := _dir(a) * out * 0.35 - Vector3.UP * 0.04
		var t := _dir(a) * out + Vector3.UP * hh
		var sway := hh * 1.3
		_stem(_curve(b, t, _dir(a) * -S * 0.05, 6), S * 0.017, green, sway)
		kind = LEAF
		for k in 2:
			_petal(b.lerp(t, 0.3 + 0.22 * float(k)), _dir(a + 1.6 + 2.6 * float(k)), S * rng.randf_range(0.2, 0.28), S * 0.042, 0.75, 0.55, LEAFY, green.darkened(0.12), green.lightened(0.08), sway * 0.35, sway * 0.5)
		var face := Basis(_dir(a + PI * 0.5), -rng.randf_range(0.35, 0.75)) if i > 0 else Basis(_dir(rng.randf() * TAU), 0.3)
		match sort:
			1: _daisy(t, S * 0.19, face, sway)
			2: _bells(b, t, a, S, sway, green)
			4: _lotus(t, S * 0.25, face, sway)
			_: _five(t, S * 0.17, face, sway)

func _heart(t: Vector3, r: float, sway: float, col: Color) -> void:
	kind = BODY
	_lathe(t + Vector3.UP * r * 0.02, Vector3.UP, [Vector2(r * 0.34, 0), Vector2(r * 0.33, r * 0.1), Vector2(r * 0.24, r * 0.22), Vector2(r * 0.1, r * 0.27), Vector2(0.0, r * 0.28)],
		[col.darkened(0.25), col.darkened(0.08), col, col.lightened(0.15), col.lightened(0.15)], 12, sway)

func _daisy(t: Vector3, r: float, face: Basis, sway: float) -> void:
	var from := v.size()
	var col := m.plant_color
	kind = PETAL
	for ring in 2:
		for k in 9:
			var a := TAU * (float(k) + 0.5 * ring) / 9.0
			_petal(t + _dir(a) * r * 0.12 + Vector3.UP * r * 0.03 * ring, _dir(a), r * (0.95 - 0.12 * ring), r * 0.17, 0.22 + 0.14 * ring, 0.3, LONGY, col.darkened(0.06), col.lightened(0.3), sway, sway, 0.18)
	_heart(t, r, sway, Color(1.0, 0.76, 0.2))
	_tilt(from, t, face)

func _five(t: Vector3, r: float, face: Basis, sway: float) -> void:
	var from := v.size()
	var col := m.plant_color
	kind = PETAL
	for k in 5:
		var a := TAU * float(k) / 5.0
		_petal(t + _dir(a) * r * 0.06, _dir(a), r * (1.12 if k == 0 else 1.0), r * 0.52, 0.34, 0.36, ROUND, col.darkened(0.12), col.lightened(0.2), sway, sway, 0.16)
	_heart(t, r * 0.62, sway, m.real_center)
	_tilt(from, t, face)

# ночной цветок: острые лепестки в три ряда, как у лотоса
func _lotus(t: Vector3, r: float, face: Basis, sway: float) -> void:
	var from := v.size()
	var col := m.plant_color
	kind = PETAL
	for ring in 3:
		var many := 7 if ring < 2 else 5
		for k in many:
			var a := TAU * (float(k) + 0.5 * ring) / float(many)
			_petal(t + _dir(a) * r * 0.05, _dir(a), r * (1.0 - 0.17 * ring), r * 0.25, 0.35 + 0.55 * ring, 0.3, SHARP, col.darkened(0.05), col.lightened(0.3 + 0.12 * ring), sway, sway, 0.35)
	kind = PETAL
	_lathe(t + Vector3.UP * r * 0.05, Vector3.UP, [Vector2(r * 0.16, 0), Vector2(r * 0.15, r * 0.16), Vector2(0.0, r * 0.26)], [Color(1.0, 0.97, 0.8)], 9, sway)
	_tilt(from, t, face)

# колокольчики висят на дуге
func _bells(b: Vector3, t: Vector3, a: float, S: float, sway: float, green: Color) -> void:
	var tip := t + _dir(a) * S * 0.16 - Vector3.UP * S * 0.02
	_stem(_curve(t, tip, Vector3.UP * S * 0.05, 4), S * 0.011, green, sway)
	for k in 4:
		var at := tip if k == 0 else b.lerp(t, 1.0 - 0.12 * float(k))
		var d := _dir(a + (0.0 if k == 0 else 2.2 * float(k)))
		var o := at + d * S * (0.015 if k == 0 else 0.1) - Vector3.UP * S * 0.03
		if k > 0:
			_stem(_curve(at, o, Vector3.UP * S * 0.04, 3), S * 0.008, green, sway)
		_bell(o, (Vector3.DOWN + d * 0.35).normalized(), S * 0.155 * (1.0 - 0.06 * float(k)), sway)

func _bell(o: Vector3, down: Vector3, r: float, sway: float) -> void:
	var col := m.plant_color
	kind = BODY
	_lathe(o, down, [Vector2(0.0, -r * 0.06), Vector2(r * 0.2, 0.0), Vector2(r * 0.22, r * 0.12)], [m.plant_color2], 8, sway)
	kind = PETAL
	var from := v.size()
	_lathe(o, down, [Vector2(r * 0.16, r * 0.02), Vector2(r * 0.36, r * 0.16), Vector2(r * 0.42, r * 0.5), Vector2(r * 0.44, r * 0.85), Vector2(r * 0.6, r * 1.12), Vector2(r * 0.78, r * 1.26)],
		[col.darkened(0.2), col.darkened(0.1), col, col.lightened(0.06), col.lightened(0.18), col.lightened(0.34)], 15, sway, Vector2(0, 0.75))
	# край венчика — пять лепестков
	var x := down.cross(Vector3.FORWARD if absf(down.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := down.cross(x)
	for i in range(from, v.size()):
		var p := v[i] - o
		var h := p.dot(down)
		if h > r * 1.0:
			var f := absf(sin(atan2(p.dot(z), p.dot(x)) * 2.5))
			v[i] += down * r * 0.16 * f * (h - r) / (r * 0.26) - (p - down * h) * 0.14 * (1.0 - f)
	kind = BODY
	_lathe(o, down, [Vector2(r * 0.05, r * 0.4), Vector2(r * 0.05, r * 1.2), Vector2(r * 0.1, r * 1.27), Vector2(0.0, r * 1.36)], [m.real_center], 6, sway)

# ───── КУСТЫ ─────

func _bush(S: float) -> void:
	var green := m.plant_color2
	var form := PlantGen.bush_twigs(S, rng)
	for t: Array in form[0]:
		_stem(PackedVector3Array([t[0], (t[0] as Vector3).lerp(t[1], 0.6), t[1], t[2]]), S * 0.02, Color(0.42, 0.29, 0.2), 0.1)
	var small := S < 0.8          # мята: листья мельче, вместо ягод цветочки
	var k := 0
	for t: Array in form[1]:
		var o: Vector3 = t[0]
		o = Vector3(o.x * 0.86, o.y * 0.94, o.z * 0.86)
		var r: Vector3 = (t[1] as Vector3) * 1.45
		# тёмная середина: сквозь листья не видно насквозь
		var from := v.size()
		_ball(Vector3.ZERO, 1.0, green.darkened(0.3), 0.15)
		for i in range(from, v.size()):
			v[i] = o + (v[i] - Vector3(0, 0.2, 0)) * r * 0.6
		kind = LEAF
		var many := 21
		for i in many:
			var y := 1.0 - 1.7 * (float(i) + 0.1) / float(many)
			var a := 2.39996 * float(i) + float(k)
			var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
			var ln := S * rng.randf_range(0.13, 0.175)
			var out := Vector3(d.x, 0, d.z).normalized()
			var tone := green.lightened(clampf(y, 0.0, 1.0) * 0.16 + rng.randf_range(0.0, 0.05)).darkened(clampf(-y, 0.0, 1.0) * 0.2)
			var at := o + d * r * 0.5
			if at.y < 0.02:
				continue
			_petal(at + Vector3.UP * r.y * 0.16, out, ln * lerpf(1.0, 0.75, maxf(d.y, 0.0)), ln * 0.36, d.y * 0.75 + 0.25, 0.6, BUSHY, tone.darkened(0.2), tone, 0.12, 0.2, 0.22)
		k += 1
		if rng.randf() < m.plant_dots * 1.7:
			var d := (_dir(rng.randf() * TAU) + Vector3.UP * rng.randf_range(-0.2, 0.7)).normalized()
			var at := o + d * r * 1.02
			if small:
				_spike(at, S)
			else:
				for i in 4:          # кисть из трёх-четырёх ягод
					var p := at + Vector3(cos(2.1 * i), -0.35 * i + 0.4, sin(2.1 * i)) * S * 0.034
					_ball(p, S * rng.randf_range(0.032, 0.04), m.plant_color, 0.2)
				kind = LEAF
				_petal(at + Vector3.UP * S * 0.04, _dir(rng.randf() * TAU), S * 0.09, S * 0.03, 0.5, 0.5, LEAFY, green, green.lightened(0.2), 0.2, 0.2)

# колосок мелких цветов
func _spike(at: Vector3, S: float) -> void:
	_stem(PackedVector3Array([at - Vector3.UP * S * 0.08, at + Vector3.UP * S * 0.22]), S * 0.012, m.plant_color2, 0.2)
	kind = PETAL
	for i in 12:
		var t := float(i) / 12.0
		var a := 2.4 * float(i)
		_petal(at + Vector3.UP * S * (0.02 + 0.2 * t), _dir(a), S * 0.07 * (1.0 - 0.5 * t), S * 0.026 * (1.0 - 0.4 * t), 0.5, 0.3, ROUND, m.plant_color.darkened(0.12), m.plant_color.lightened(0.15), 0.2, 0.2)

func _cactus(S: float) -> void:
	kind = BODY
	super(S)

# ───── ГРИБЫ, КРИСТАЛЛЫ, ТРАВА ─────

func _mushrooms(S: float) -> void:
	kind = BODY
	var leg := Color(0.96, 0.92, 0.84)
	var col := m.plant_color
	for i in rng.randi_range(3, 4):
		var k := 1.0 if i == 0 else rng.randf_range(0.4, 0.68)
		var ang := TAU * float(i) / 3.0 + rng.randf_range(-0.3, 0.3)
		var b := _dir(ang) * (0.0 if i == 0 else S * 0.36)
		var hh := S * 0.6 * k
		var ax := (Vector3.UP + _dir(ang) * (0.08 if i == 0 else 0.22)).normalized()
		_lathe(b, ax, [Vector2(S * 0.15 * k, -0.06), Vector2(S * 0.14 * k, hh * 0.12), Vector2(S * 0.09 * k, hh * 0.45), Vector2(S * 0.08 * k, hh * 0.95)],
			[leg.darkened(0.3), leg.darkened(0.1), leg, leg.darkened(0.1)], 14, 0.0)
		_lathe(b + ax * hh * 0.7, ax, [Vector2(S * 0.08 * k, 0.0), Vector2(S * 0.15 * k, -hh * 0.07), Vector2(S * 0.17 * k, -hh * 0.13)], [leg, leg, leg.darkened(0.14)], 16, 0.0)
		var R := S * 0.42 * k
		var H := S * 0.34 * k
		var o := b + ax * hh * 0.84
		var rows := [Vector2(S * 0.07 * k, H * 0.12), Vector2(R * 0.6, H * 0.04), Vector2(R * 0.92, -H * 0.1)]
		var cols := [leg.darkened(0.4), leg.darkened(0.18), leg.darkened(0.05)]
		for j in 10:
			var e := -0.14 + (PI * 0.5 + 0.14) * float(j) / 9.0
			rows.append(Vector2(cos(e) * R, sin(e) * H))
			cols.append(col.darkened(0.26 * (1.0 - float(j) / 9.0)).lightened(0.14 * float(j) / 9.0))
		_lathe(o, ax, rows, cols, 24, 0.0)
		var q := Basis(Quaternion(Vector3.UP, ax))
		for j in maxi(4, int(m.plant_dots * 18.0)):
			var a := 2.39996 * float(j) + float(i)
			var e := asin(clampf(0.96 - 0.8 * float(j) / maxf(4.0, m.plant_dots * 18.0), 0.1, 1.0))
			var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
			var w1 := R * rng.randf_range(0.07, 0.14)
			_lathe(o + q * (d * Vector3(R, H, R)), (q * (d / Vector3(R, H, R))).normalized(), [Vector2(w1, -w1 * 0.1), Vector2(w1 * 0.85, w1 * 0.16), Vector2(w1 * 0.4, w1 * 0.27), Vector2(0.0, w1 * 0.3)], [col.lightened(0.55), leg, leg, leg], 10, 0.0)
	kind = LEAF
	var green := Color(0.36, 0.62, 0.3)
	for i in 6:
		_petal(_dir(TAU * i / 6.0 + 0.4) * S * 0.1, _dir(TAU * i / 6.0 + 0.4), S * rng.randf_range(0.26, 0.4), S * 0.05, 0.8, 0.8, LEAFY, green.darkened(0.25), green, 0.0, 0.15)

func _crystals(S: float) -> void:
	kind = GEM
	shine = 0.22
	super(S)
	# у корня — песок и камешки
	kind = BODY
	shine = 0.0
	_lathe(Vector3(0, -0.05, 0), Vector3.UP, [Vector2(S * 0.5, 0.0), Vector2(S * 0.42, S * 0.09), Vector2(S * 0.24, S * 0.15), Vector2(0, S * 0.17)], [m.plant_color2.darkened(0.2), m.plant_color2, m.plant_color2, m.plant_color2], 14, 0.0)

func _tuft(S: float) -> void:
	var green := m.plant_color2
	var fiery := green.r > green.g          # корень: тёмные листья и красная луковица из земли
	kind = LEAF
	for i in 18:
		var a := TAU * float(i) / 18.0 * 2.0 + rng.randf_range(-0.2, 0.2)
		var hh := S * rng.randf_range(0.6, 0.95) * (0.75 if i < 9 else 1.0)
		_petal(_dir(a) * S * 0.05 - Vector3.UP * 0.04, _dir(a), hh * (0.62 if i < 9 else 0.34), S * 0.042, hh / (hh * (0.62 if i < 9 else 0.34)) * (1.0 if i < 9 else 1.15), 0.55 if i < 9 else 0.4, [0.55, 0.9, 1.0, 0.85, 0.55, 0.0], green.darkened(0.3), green.lightened(0.14), 0.0, hh * 1.2, 0.3)
	if fiery:
		kind = BODY
		var col := m.plant_color
		_lathe(Vector3(0, -0.05, 0), Vector3.UP, [Vector2(S * 0.17, 0.0), Vector2(S * 0.2, S * 0.07), Vector2(S * 0.17, S * 0.16), Vector2(S * 0.09, S * 0.22), Vector2(0.0, S * 0.24)], [col.darkened(0.25), col, col, col.lightened(0.1), col.lightened(0.1)], 14, 0.0)
	for i in maxi(3, int(ceil(m.plant_dots * 12.0))):
		var a := TAU * float(i) / 5.0 + 0.5
		var t := _dir(a) * S * rng.randf_range(0.1, 0.26) + Vector3.UP * S * rng.randf_range(0.85, 1.1)
		_stem(_curve(Vector3(t.x * 0.2, -0.04, t.z * 0.2), t, Vector3.ZERO, 4), S * 0.013, green, S)
		# метёлка мелких лепестков
		kind = PETAL
		for k in 11:
			var f := float(k) / 11.0
			_petal(t + Vector3.UP * S * (0.05 - 0.2 * f), _dir(2.4 * k), S * lerpf(0.045, 0.085, f), S * lerpf(0.018, 0.03, f), 0.7, 0.3, ROUND, m.plant_color.darkened(0.12), m.plant_color.lightened(0.12), S, S)

# ───── ТЫКВА, РУДА ─────

func _pumpkin(S: float) -> void:
	for i in 2:
		var r := S * (0.36 if i == 0 else 0.24)
		var o := Vector3(-S * 0.18, r * 0.68, 0) if i == 0 else Vector3(S * 0.36, r * 0.68, S * 0.2)
		kind = BODY
		var from := v.size()
		var rows := []
		var cols := []
		for j in 13:
			var a := PI * float(j) / 12.0
			rows.append(Vector2(pow(sin(a), 0.8) * r, -cos(a) * r * 0.78 + (r * 0.14 * -exp(-pow(sin(a) * 3.2, 2.0)) * signf(-cos(a)))))
			cols.append(m.plant_color.darkened(0.22 * (1.0 - float(j) / 12.0)))
		_lathe(o, Vector3.UP, rows, cols, 40, 0.0)
		for j in range(from, v.size()):
			var p := v[j] - o
			var a := atan2(p.z, p.x)
			var rib := absf(sin(a * 5.0))                     # десять долек
			var f := 0.84 + 0.16 * pow(rib, 0.55)
			v[j] = o + Vector3(p.x * f, p.y, p.z * f)
			var turn := cos(a * 5.0) * signf(sin(a * 5.0)) * (1.0 - rib) * 1.1
			var side := Vector3(-sin(a), 0, cos(a))
			n[j] = (n[j] - side * turn).normalized()
			_dim(j, 0.8 + 0.2 * smoothstep(0.0, 0.5, rib))
		var stalk := m.plant_color2.lerp(Color(0.62, 0.52, 0.28), 0.4)
		_stem(PackedVector3Array([o + Vector3(0, r * 0.52, 0), o + Vector3(0.02, r * 0.85, 0), o + Vector3(r * 0.16, r * 1.08, r * 0.08)]), r * 0.13, stalk, 0.0)
	var green := m.plant_color2
	for i in 8:
		var a := TAU * float(i) / 8.0 + rng.randf_range(-0.2, 0.2)
		var tip := _dir(a) * S * rng.randf_range(0.42, 0.62) + Vector3(0, S * rng.randf_range(0.2, 0.42), 0)
		_stem(_curve(_dir(a) * S * 0.1, tip, Vector3.UP * S * 0.08, 4), S * 0.018, green, 0.12)
		kind = LEAF
		for k in 3:          # лист из трёх долей
			var da := (float(k) - 1.0) * 0.85
			_petal(tip, _dir(a + da), S * (0.27 if k == 1 else 0.2), S * (0.11 if k == 1 else 0.085), 0.12, 0.42, LEAFY, green.darkened(0.12), green.lightened(0.1), 0.12, 0.2, 0.18)
	for i in 2:              # усики
		var pts := PackedVector3Array()
		var o := _dir(2.0 + 2.6 * i) * S * 0.42 + Vector3.UP * 0.05
		for k in 14:
			var t := float(k) / 13.0
			pts.append(o + _dir(2.0 + 2.6 * i) * S * 0.25 * t + (Vector3.UP * sin(t * 14.0) + _dir(3.5 + 2.6 * i) * cos(t * 14.0)) * S * 0.05 * t)
		_stem(pts, S * 0.009, green.lightened(0.15), 0.1)

func _rock(S: float) -> void:
	var r2 := RandomNumberGenerator.new()
	r2.seed = rng.randi()
	var vg := PlantGen.build(m, r2, S / 16.0 / maxf(m.plant_voxel, 0.05))
	var one := AnimeRock.pick(vg, [1, 2])
	rocks = AnimeRock.build(one, [Color.BLACK, m.plant_color2.lightened(0.1), m.plant_color2, m.plant_color2], 4, AnimeRock.mat(), 0.0)
	# самородки в трещинах
	kind = GEM
	var col := m.plant_color
	for i in maxi(5, int(m.plant_dots * 22.0)):
		var y := rng.randf_range(0.0, 0.92)
		var a := 2.39996 * float(i) + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var o := Vector3(0, S * 0.25, 0) + d * Vector3(S * 0.45, S * 0.32, S * 0.37)
		var r := S * rng.randf_range(0.05, 0.1)
		var from := v.size()
		var q := v.size()
		var ax := (d + Vector3(rng.randf_range(-0.4, 0.4), 0.2, rng.randf_range(-0.4, 0.4))).normalized()
		_nugget(o, ax, r, col.lightened(rng.randf_range(0.0, 0.2)))

# гранёный самородок
func _nugget(o: Vector3, ax: Vector3, r: float, col: Color) -> void:
	var x := ax.cross(Vector3.FORWARD if absf(ax.z) < 0.9 else Vector3.RIGHT).normalized().rotated(ax, rng.randf() * TAU)
	var z := ax.cross(x)
	var rows := [Vector2(r * 0.8, -r * 0.6), Vector2(r, r * 0.1), Vector2(r * 0.62, r * 0.62), Vector2(0.0, r * 0.72)]
	for i in range(1, rows.size()):
		for j in 6:
			var a0 := TAU * float(j) / 6.0
			var a1 := TAU * float(j + 1) / 6.0
			var d0 := x * cos(a0) + z * sin(a0)
			var d1 := x * cos(a1) + z * sin(a1)
			var p := [o + d0 * rows[i - 1].x + ax * rows[i - 1].y, o + d1 * rows[i - 1].x + ax * rows[i - 1].y, o + d1 * rows[i].x + ax * rows[i].y, o + d0 * rows[i].x + ax * rows[i].y]
			var nn: Vector3 = ((p[1] as Vector3) - p[0]).cross((p[3] as Vector3) - p[0]).normalized()
			if nn.dot(d0 + d1 + ax * 0.5) < 0.0:
				nn = -nn
			var q := v.size()
			for k in 4:
				_put(p[k], nn, col, 0.0, Vector2(0, 0.5))
			ix.append_array([q, q + 1, q + 2, q, q + 2, q + 3])

## грядка: ящик из досок и рыхлая земля рядками
static func bed(size: Vector2, high: float, deep: float, wood: Color, soil: Color) -> ArrayMesh:
	var h := HomeLook.new(HomeDef.new())
	h._r.seed = 7
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var low := -deep - 0.15
	var rows := maxi(2, roundi((high - low) / 0.2))
	for i in rows:
		var y0 := lerpf(low, high, float(i) / float(rows))
		var y1 := lerpf(low, high, float(i + 1) / float(rows)) - 0.008
		for s: float in [-1.0, 1.0]:
			var o := h._r.randf_range(-0.008, 0.008)
			h.bar(Vector3(-hx + 0.04, y0, s * (hz - 0.035) - 0.035 + o), Vector3(hx - 0.04, y1, s * (hz - 0.035) + 0.035 + o), HomeLook.WOOD, h._vary(wood, 0.12), 0.018, 0.004)
			h.bar(Vector3(s * (hx - 0.035) - 0.035 + o, y0, -hz + 0.04), Vector3(s * (hx - 0.035) + 0.035 + o, y1, hz - 0.04), HomeLook.WOOD, h._vary(wood, 0.12), 0.018, 0.004)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			h.bar(Vector3(x * (hx - 0.05) - 0.075, low, z * (hz - 0.05) - 0.075), Vector3(x * (hx - 0.05) + 0.075, high + 0.07, z * (hz - 0.05) + 0.075), HomeLook.WOOD, h._vary(wood.darkened(0.22)), 0.025, 0.006)
	# земля: рядки вдоль короткой стороны, с комочками
	var ix0 := -hx + 0.06
	var iz0 := -hz + 0.06
	var nx := 44
	var nz := 8
	var gr := FastNoiseLite.new()
	gr.frequency = 3.5
	var hp := func(i: int, j: int) -> Vector3:
		var x := lerpf(ix0, -ix0, float(i) / nx)
		var z := lerpf(iz0, -iz0, float(j) / nz)
		return Vector3(x, high - 0.07 + 0.035 * sin(x / (hx * 2.0) * TAU * 5.0) + 0.03 * gr.get_noise_2d(x, z), z)
	for i in nx:
		for j in nz:
			var p := [hp.call(i, j), hp.call(i + 1, j), hp.call(i + 1, j + 1), hp.call(i, j + 1)]
			var nn: Vector3 = ((p[2] as Vector3) - p[0]).cross((p[1] as Vector3) - p[3]).normalized()
			if nn.y < 0.0:
				nn = -nn
			var t := clampf(((p[0] as Vector3).y - high + 0.12) / 0.1, 0.0, 1.0)
			h._quad(p, nn, p.map(func(q: Vector3) -> Vector2: return Vector2(q.x, q.z)), h._col(soil.darkened(0.22 * (1.0 - t)), HomeLook.STONE))
	for i in 40:
		var r := h._r.randf_range(0.03, 0.06)
		h.box(Transform3D(Basis(Vector3(h._r.randf(), 1, h._r.randf()).normalized(), h._r.randf() * TAU), Vector3(h._r.randf_range(ix0 + 0.05, -ix0 - 0.05), high - 0.06, h._r.randf_range(iz0 + 0.05, -iz0 - 0.05))), Vector3(r, r * 0.8, r), HomeLook.STONE, h._vary(soil.lightened(0.08), 0.12), r * 0.3, r * 0.1)
	var hub := Node3D.new()
	var out := h.flush(hub).mesh as ArrayMesh
	hub.free()
	return out

# ───── ПАЛЬМА ─────
## Ствол кольцами и перистые листья дугой. Форма — та же, что у пальмы из кубиков (TreeGen). far — издалека: листочков вчетверо меньше
static func palm(tg: TreeGen, bark: Color, leaf: Color, leaf2: Color, far := false) -> ArrayMesh:
	var p := AnimePlant.new()
	p.rng = RandomNumberGenerator.new()
	p.rng.seed = tg.seed_k
	var y0 := Vector3.UP * tg.y0
	p.kind = 4
	for l: Array in tg.real_limbs:
		p._trunk((l[0] as Vector3) - y0, (l[1] as Vector3) - y0, l[2], l[3], bark, far)
	for f: PackedVector3Array in tg.real_fronds:
		var pts := PackedVector3Array()
		for q in f:
			pts.append(q - y0)
		p._frond(pts, tg.d.frond_width, leaf2 if p.rng.randf() < 0.35 else leaf, far)
	if not far:
		p.kind = BODY
		for nt: Array in tg.real_nuts:
			p._ball((nt[0] as Vector3) - y0, nt[1], tg.d.coconut_color, 0.0)
	return p.done()

func _trunk(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, far: bool) -> void:
	var ax := b - a
	var rows := 2 if far else maxi(2, roundi(ax.length() / 0.34)) * 2
	var sides := 6 if far else 11
	var s := ax.cross(Vector3.RIGHT if absf(ax.normalized().x) < 0.8 else Vector3.UP).normalized()
	var t := ax.normalized().cross(s)
	var from := v.size()
	for i in rows + 1:
		var k := float(i) / rows
		var ring := 1.0 + (0.10 if i % 2 == 0 else -0.06) * (0.0 if far else 1.0)   # чешуи прошлых листьев
		for j in sides + 1:
			var w1 := TAU * j / sides
			var d := s * cos(w1) + t * sin(w1)
			_put(a + ax * k + d * lerpf(ra, rb, k) * ring, (d + ax.normalized() * (0.5 if i % 2 == 1 else -0.25)).normalized(),
				col.lightened(0.10) if i % 2 == 0 else col.darkened(0.14), 0.0, Vector2(0, k))
	for i in rows:
		for j in sides:
			var q := from + i * (sides + 1) + j
			for o: int in [0, 1, sides + 1, 1, sides + 2, sides + 1]:
				ix.append(q + o)

func _frond(pts: PackedVector3Array, wide: float, col: Color, far: bool) -> void:
	var m1 := pts.size() - 1
	var flat := pts[m1] - pts[0]
	var side := Vector3(-flat.z, 0, flat.x).normalized()
	var at := func(t: float) -> Vector3:
		var f := clampf(t, 0.0, 1.0) * m1
		var k := mini(int(f), m1 - 1)
		return pts[k].lerp(pts[k + 1], f - k)
	kind = LEAF
	var rib := PackedFloat32Array()
	for i in pts.size():
		rib.append(lerpf(0.075, 0.015, float(i) / m1))
	_sheet(pts, side, rib, col.lerp(Color(0.86, 0.82, 0.42), 0.45), col, 0.0, 0.8, 0.5)
	var n := 7 if far else 17
	for i in n:
		var t := lerpf(0.10, 0.985, float(i) / (n - 1))
		var p: Vector3 = at.call(t)
		var along := ((at.call(t + 0.06) as Vector3) - (at.call(t - 0.06) as Vector3)).normalized()
		var ln := wide * 1.25 * minf(1.0, 0.5 + t * 1.8) * (1.0 - t * t * 0.62)
		for sg: float in [-1.0, 1.0]:
			var out := (side * sg * 0.85 + along * (0.45 + t * 0.9)).normalized()
			var tip := p + out * ln - Vector3.UP * ln * rng.randf_range(0.32, 0.5)
			var mid := p + out * ln * 0.5 - Vector3.UP * ln * 0.05
			var wd := ln * (0.34 if far else 0.135)
			_sheet(PackedVector3Array([p, mid, tip]), out.cross(Vector3.UP).normalized(), PackedFloat32Array([wd * 0.45, wd, 0.004]), col.darkened(0.12), col.lightened(rng.randf_range(0.02, 0.14)), t * 0.6, t * 0.5 + 0.5, 0.3)
