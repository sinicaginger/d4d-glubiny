extends "res://scripts/dungeon/12z1_dread_wave.gd"
# ГЛАЗ В НЕБЕ: страшной ночью тучи расходятся, и на героя смотрит огромный глаз. Зрачок ведёт за героем с опозданием, иногда моргает.
# Долго не смотришь в его сторону — закрывается и открывается уже перед тобой. На рассвете закрывается, и тучи тают.
# Настройки — config/dread.tres → «Глаз в небе», рисунок — shaders/dread_eye.gdshader, какой он — eye_look.

var _eye_mi: MeshInstance3D = null
var _eye_open := 0.0
var _eye_az := 0.0            # в какой он стороне, рад
var _eye_up := 0.4            # и на какой высоте
var _eye_hill := 0.0          # какой высоты под ним горы, рад
var _eye_here := false        # сторона этой ночи уже выбрана
var _eye_away := 0.0          # сколько секунд на него не смотрят
var _eye_gaze := Vector2.ZERO
var _eye_dart := Vector2.ZERO # взгляд чуть дёргается, как живой
var _eye_dart_t := 0.0
var _eye_blink_t := 6.0       # до следующего моргания, с
var _eye_blink := 0.0         # сколько ему осталось
var _eye_wide := 0.4
# для других частей ночи (вышки, корень): закрыть, повести взгляд, развернуть
var _eye_hold := 1.0          # насколько ему можно открыться: 0 — закрыт, 0.4 — прищурен, 1 — как обычно
var _eye_at := Vector3.INF    # на какую точку мира смотрит; INF — на героя
var _eye_side := INF          # в какой стороне неба стоит, рад (atan2(x, z)); INF — выбирает сам

func _fx_list() -> Array:
	var qm := QuadMesh.new()
	return super() + [["res://shaders/dread_eye.gdshader", qm]]

func _dread_tick(delta: float) -> void:
	super(delta)
	_eye_tick(delta)

func _eye_tick(delta: float) -> void:
	var d := _dreadd()
	if not d.eye or _dread_air <= 0.3 or cam == null or player == null:
		if is_instance_valid(_eye_mi) and _eye_mi.visible:
			_eye_mi.visible = false
		_eye_open = 0.0
		_eye_here = false
		return
	if not is_instance_valid(_eye_mi):
		_eye_make()
	var look := -cam.global_transform.basis.z
	var la := atan2(look.x, look.z)
	if is_finite(_eye_side) and _eye_here and absf(angle_difference(_eye_az, _eye_side)) > 0.03:   # закроется, откроется уже там
		_eye_open = move_toward(_eye_open, 0.0, delta / 0.6)
		if _eye_open <= 0.0:
			_eye_place(la)
		_eye_away = 0.0
	if not _eye_here:
		_eye_here = true
		_eye_place(la)
		_eye_away = 0.0
	# отвернулись надолго: пока никто не видит, он уже с другой стороны
	_eye_away = _eye_away + delta if absf(angle_difference(la, _eye_az)) > 1.25 else 0.0
	if d.eye_follow > 0.0 and not is_finite(_eye_side) and _eye_away > d.eye_follow:
		_eye_place(la)
		_eye_away = 0.0
		_eye_open = 0.0
	var want := smoothstep(0.6, 0.95, _dread_air / maxf(0.01, d.strength)) * clampf(_eye_hold, 0.0, 1.0)
	if has_method("_towers_off") and call("_towers_off"):   # он видел через вышки: все отключены — закрылся (12z2c)
		want = 0.0
	_eye_open = move_toward(_eye_open, want, delta / 2.8)
	# моргает
	var shut := 0.0
	if _eye_blink > 0.0:
		_eye_blink -= delta
		shut = sin(PI * clampf(_eye_blink / 0.45, 0.0, 1.0))
	else:
		_eye_blink_t -= delta
		if _eye_blink_t <= 0.0 and _eye_open >= want - 0.01:
			_eye_blink = 0.45
			_eye_blink_t = randf_range(1.5, 2.5) if randf() < 0.15 else randf_range(7.0, 19.0)
	# где герой, если смотреть на него от глаза
	_eye_up = clampf(maxf(d.eye_high, _eye_hill + d.eye_size * 0.25), 0.1, 1.2)   # ползунки высоты и размера видно сразу
	var to := _eye_dir()
	var b := Basis.looking_at(to, Vector3.UP)
	var h := ((_eye_at if _eye_at.is_finite() else player.global_position + Vector3.UP) - cam.global_position).normalized() * b
	var g := Vector2(h.x, h.y)
	if h.z > 0.0:
		g = g.normalized()
	g = (g * 1.6).limit_length(1.0)
	_eye_dart_t -= delta
	if _eye_dart_t <= 0.0:
		_eye_dart_t = randf_range(0.7, 3.0)
		_eye_dart = Vector2(randf_range(-0.09, 0.09), randf_range(-0.09, 0.09))
	_eye_gaze = _eye_gaze.lerp(g, 1.0 - exp(-delta * 2.2))
	# от молнии зрачок сжимается
	var wide := 0.22 if _dread_flash > 0.0 else 0.42 + 0.06 * sin(Time.get_ticks_msec() * 0.0007)
	_eye_wide = lerpf(_eye_wide, wide, 1.0 - exp(-delta * (9.0 if wide < _eye_wide else 1.2)))
	var r := maxf(50.0, cam.far * 0.84)
	var w := r * tan(d.eye_size * 0.5) * 2.0
	_eye_mi.visible = not get_tree().root.disable_3d
	_eye_mi.global_transform = Transform3D(b.scaled_local(Vector3(w * 1.75, w * 1.15, 1.0)), cam.global_position + to * r)
	var m := _eye_mi.material_override as ShaderMaterial
	m.set_shader_parameter("open", _eye_open * _eye_open * (3.0 - 2.0 * _eye_open) * (1.0 - shut))
	m.set_shader_parameter("show", smoothstep(0.3, 0.7, _dread_air))
	m.set_shader_parameter("gaze", _eye_gaze + _eye_dart)
	m.set_shader_parameter("wide", _eye_wide)
	m.set_shader_parameter("light", d.eye_glow * 0.3 / maxf(0.05, _surf_env.tonemap_exposure))
	m.set_shader_parameter("color", d.eye_color)
	m.set_shader_parameter("rim_color", d.eye_rim)
	m.set_shader_parameter("white_color", d.eye_white)
	m.set_shader_parameter("moon_color", d.eye_moon)
	m.set_shader_parameter("star_color", d.eye_star)
	m.set_shader_parameter("look", d.eye_look)
	# луна и затмение остаются на небе и с закрытым глазом; разлом зарастает. Переезжают на новое место — тают
	var moves := is_finite(_eye_side) and absf(angle_difference(_eye_az, _eye_side)) > 0.03
	m.set_shader_parameter("body", smoothstep(0.0, 0.3, _eye_open) if moves or d.eye_look == 3 else 1.0)
	m.set_shader_parameter("cloud_color", _dread_look().cloud_low)

func _eye_dir() -> Vector3:
	return Vector3(sin(_eye_az) * cos(_eye_up), sin(_eye_up), cos(_eye_az) * cos(_eye_up))

# для тварей: [направление на глаз от героя, насколько открыт 0..1]. Глаза нет — открыт на 0
func _dread_eye() -> Array:
	return [_eye_dir(), _eye_open if is_instance_valid(_eye_mi) and _eye_mi.visible else 0.0]

# встаёт там, где видно больше неба: из нескольких сторон впереди — где горы ниже, и над ними
func _eye_place(la: float) -> void:
	var d := _dreadd()
	var best := INF
	var from := cam.global_position
	for i in 7:
		var az := la + (i - 3) * 0.16 if not is_finite(_eye_side) else _eye_side
		var hill := 0.0
		for side: float in [-0.5, 0.0, 0.5]:
			var a := az + side * d.eye_size * 0.6
			for j in 14:
				var far := 12.0 + 6.0 * j + 1.4 * j * j
				var p := from + Vector3(sin(a), 0.0, cos(a)) * far
				hill = maxf(hill, atan2(_surf_raw(p.x, p.z) - from.y, far))
		var bad := hill + absf(i - 3) * 0.03
		if bad < best:
			best = bad
			_eye_az = az
			_eye_hill = hill

func _eye_make() -> void:
	_eye_mi = MeshInstance3D.new()
	_eye_mi.name = "DreadEye"
	_eye_mi.mesh = QuadMesh.new()
	_eye_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/dread_eye.gdshader")
	m.render_priority = -95   # поверх неба и облаков, под зарницей, за горами и деревьями
	_eye_mi.material_override = m
	world_root.add_child(_eye_mi)
