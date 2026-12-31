class_name TearEye
extends Node3D
## ЛЕТАЮЩИЙ ГЛАЗ страшной ночи: такой же, как большой в небе, только маленький. Узел — в середине глаза, смотрит по −Z.
## Гладкий шар: веки из чёрной коры раскрываются, сзади тянутся тонкие корни. Весь рисунок и движение — shaders/tear_eye.gdshader, сетка одна на всех.
## Кто, где и когда — scripts/dungeon/12z_night_tears.gd, кора и размер — config/night_turn.tres (NightTurnDef, tear_…), белок и радужка — как у большого глаза.

static var _mat: ShaderMaterial
static var _mesh: ArrayMesh

var _mi: MeshInstance3D
var _t := randf() * 60.0
var _blink := randf_range(2.0, 6.0)
var _dart := Vector2.ZERO        # куда скосился зрачок, рад
var _dart_to := Vector2.ZERO
var _dart_t := 0.0
var _wide := 0.35
var _flash := 0.0

## цвета — на всех сразу. white, iris, rim — белок, радужка у зрачка и её край
static func paint(d: NightTurnDef, white: Color, iris: Color, rim: Color) -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/tear_eye.gdshader")
	_mat.set_shader_parameter("glow", d.tear_glow)
	_mat.set_shader_parameter("lid_color", d.tear_lid)
	_mat.set_shader_parameter("white_color", white)
	_mat.set_shader_parameter("color", iris)
	_mat.set_shader_parameter("rim_color", rim)

func _init() -> void:
	if _mesh == null:
		_mesh = _build()
	_mi = MeshInstance3D.new()
	_mi.name = "Tear"
	_mi.mesh = _mesh
	_mi.material_override = _mat
	_mi.visibility_range_end = 120.0
	_mi.extra_cull_margin = 0.5
	add_child(_mi)

# шар радиусом 1, корни и ресницы
static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(0, 0, 0))
	st.set_uv2(Vector2.ZERO)
	var rows := 40
	var cols := 60
	for y in rows + 1:
		for x in cols + 1:
			var b := PI * y / rows      # полюс — впереди: у разреза сетка гуще
			var a := TAU * x / cols
			var v := Vector3(sin(b) * cos(a), sin(b) * sin(a), -cos(b))
			st.set_normal(v)
			st.set_uv(Vector2(float(x) / cols, float(y) / rows))
			st.add_vertex(v)
	for y in rows:
		for x in cols:
			var i := y * (cols + 1) + x
			for j: int in [0, cols + 1, 1, 1, cols + 1, cols + 2]:
				st.add_index(i + j)
	var at := (rows + 1) * (cols + 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 14:      # корни: обнимают шар и уходят назад
		var a := TAU * i / 14.0 + rng.randf_range(-0.2, 0.2)
		var from := rng.randf_range(1.25, 1.6)
		var far := rng.randf_range(1.1, 2.6)
		var turn := rng.randf_range(-0.7, 0.7)
		var pts: Array[Vector3] = []
		for j in 7:
			var t := j / 6.0
			var b := lerpf(from, 2.5, t)
			var aa := a + turn * t * 0.5
			pts.append(Vector3(sin(b) * cos(aa), sin(b) * sin(aa), -cos(b)) * lerpf(1.06, 1.1, t))
		var p := pts[-1]
		var go := Vector3(cos(a) * 0.3, sin(a) * 0.3 - 0.1, 1.0).normalized()
		for j in 9:
			go = (go + Vector3(cos(a + turn * j * 0.5) * 0.1, sin(a + turn * j * 0.5) * 0.1 - 0.03, 0.06)).normalized()
			p += go * far / 9.0
			pts.append(p)
		at = _tube(st, at, pts, rng.randf_range(0.075, 0.125), 0.5, Vector2(i * 1.7, 0.0))
	for i in 13:      # ресницы-шипы: 8 сверху, 5 снизу
		var up := i < 8
		var az := lerpf(-0.82, 0.82, i / 7.0) if up else lerpf(-0.6, 0.6, (i - 8) / 4.0)
		var long := (0.34 if up else 0.2) * (0.75 + 0.5 * absf(sin(i * 2.3)))
		var pts: Array[Vector3] = []
		for j in 5:
			pts.append(Vector3(0, 0, long * j / 4.0))
		at = _tube(st, at, pts, 0.06, 1.0, Vector2(az, 1.0 if up else -1.0))
	return st.commit()

static func _tube(st: SurfaceTool, at: int, pts: Array[Vector3], r: float, part: float, uv2: Vector2) -> int:
	const SIDES := 6
	var n := pts.size()
	for j in n:
		var t := float(j) / (n - 1)
		var ax := (pts[mini(j + 1, n - 1)] - pts[maxi(j - 1, 0)]).normalized()
		var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := ax.cross(u)
		for k in SIDES + 1:
			var a := TAU * k / SIDES
			var o := u * cos(a) + w * sin(a)
			st.set_color(Color(t if part > 0.75 else maxf(0.0, (t - 0.4) / 0.6), 0, part))
			st.set_uv2(uv2)
			st.set_uv(Vector2(float(k) / SIDES, t))
			st.set_normal(o)
			st.add_vertex(pts[j] + o * r * (sin(minf(1.0, t * 5.0 + 0.2) * PI * 0.5) * pow(1.0 - t, 0.8) + 0.03))
	for j in n - 1:
		for k in SIDES:
			var i := at + j * (SIDES + 1) + k
			for q: int in [0, SIDES + 1, 1, 1, SIDES + 1, SIDES + 2]:
				st.add_index(i + q)
	return at + n * (SIDES + 1)

## вспышка от удара и перед броском, 0…1
func flash(k: float) -> void:
	if absf(k - _flash) < 0.02:
		return
	_flash = k
	_mi.set_instance_shader_parameter("flash", k)

## open — насколько открыт 0…1, v — скорость, м/с, wild — готовится к броску: зрачок сужается и не бегает
func step(delta: float, open: float, v: float, wild := false) -> void:
	_t += delta * (1.0 + v * 0.25)
	_blink -= delta
	if _blink < -0.22:
		_blink = randf_range(2.5, 7.0)
	var k := smoothstep(0.0, 1.0, open)
	if _blink < 0.0 and open >= 1.0 and not wild:      # моргает
		k = absf(_blink + 0.11) / 0.11
	_dart_t -= delta
	if _dart_t <= 0.0:
		_dart_t = randf_range(0.3, 1.4)
		_dart_to = Vector2(randf_range(-0.34, 0.34), randf_range(-0.14, 0.14)) if open < 1.0 or randf() < 0.35 else Vector2.ZERO
	_dart = _dart.lerp(Vector2.ZERO if wild else _dart_to, minf(1.0, delta * 14.0))
	_wide = lerpf(_wide, 0.06 if wild else 0.42 - 0.12 * open, minf(1.0, delta * 9.0))
	_mi.set_instance_shader_parameter("open", k)
	_mi.set_instance_shader_parameter("gaze", _dart)
	_mi.set_instance_shader_parameter("wide", _wide)
	_mi.set_instance_shader_parameter("phase", _t)
	_mi.set_instance_shader_parameter("sway", 0.7 + minf(v * 0.1, 0.6))
