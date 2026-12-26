extends "res://scripts/dungeon/07f8_sun_rays.gd"
# ГЛУБИНЫ · НАДМИР · РАДУГА: встаёт напротив солнца после дождя, а при ясном небе — иногда, у воды.
# Настройки — config/day_cycle.tres → «Радуга». Шейдер — shaders/rainbow.gdshader. Пока радуги нет, она спрятана и не стоит ничего.

const RB_SEGS := 96
const RB_FADE := 8.0        # за сколько секунд проступает и тает
var _rb_mi: MeshInstance3D = null
var _rb_mat: ShaderMaterial = null
var _rb_shape := Vector3.ZERO   # для каких размеров построена дуга
var _rb_k := 0.0            # насколько проступила
var _rb_left := 0.0         # сколько секунд ещё стоит
var _rb_next := -1.0        # секунд до следующей при ясном небе
var _rb_wet := false        # шёл дождь
var _rb_dir := Vector3.ZERO # от солнца: середина дуги
var _rb_every := -1.0       # с какой частотой отсчитан _rb_next

func _rainbow_tick(delta: float) -> void:
	var dc: DayCycleDef = call("_cycle")
	var sn: DirectionalLight3D = call("_day_sun")
	if not dc.rainbow or not surface or cam == null or sn == null:
		_rb_k = 0.0
		_rb_left = 0.0
		if is_instance_valid(_rb_mi):
			_rb_mi.visible = false
		return
	var night: bool = call("_is_night")
	# после дождя
	var rain := float(call("_wx_f", "rain", 0.0)) if call("_wx_active") else 0.0
	if rain > 0.2:
		_rb_wet = true
		_rb_left = 0.0
	elif _rb_wet and rain < 0.08:
		_rb_wet = false
		if dc.rainbow_rain and not night:
			_rb_left = dc.rainbow_minutes * 60.0
	# при ясном небе
	if dc.rainbow_every > 0.0:
		if _rb_every != dc.rainbow_every:   # начало игры или частоту поменяли: первая — пораньше
			_rb_every = dc.rainbow_every
			_rb_next = dc.rainbow_every * 60.0 * 0.4
		if _rb_left <= 0.0 and _rb_k <= 0.0 and rain < 0.02:
			_rb_next -= delta
			if _rb_next <= 0.0:
				if not night and (not dc.rainbow_water or _rainbow_near_water()):
					_rb_left = dc.rainbow_minutes * 60.0
					_rb_next = dc.rainbow_every * 60.0 * randf_range(0.6, 1.4)
				else:
					_rb_next = 5.0   # не время или не место: проверим чуть позже
	else:
		_rb_every = -1.0
	_rb_left = maxf(0.0, _rb_left - delta)
	var on := (_rb_left > 0.0 or dc.rainbow_show) and not night
	_rb_k = move_toward(_rb_k, 1.0 if on else 0.0, delta / RB_FADE)
	if _rb_k <= 0.0:
		if is_instance_valid(_rb_mi):
			_rb_mi.visible = false
		return
	# дуга идёт за солнцем, а тает там, где стояла: вечером солнце сменяет луна
	if on or _rb_dir == Vector3.ZERO:
		var away := -sn.global_transform.basis.z
		var flat := Vector3(away.x, 0.0, away.z).normalized()
		# высокое солнце прячет радугу за горизонт: приподнять, чтобы верх был не ниже rainbow_rise
		var low := deg_to_rad(minf(rad_to_deg(asin(clampf(-away.y, -1.0, 1.0))), dc.rainbow_size - dc.rainbow_rise))
		_rb_dir = flat * cos(low) + Vector3.DOWN * sin(low)
	_rainbow_mesh(dc)
	_rb_mi.visible = true
	_rb_mi.global_transform = Transform3D(Basis.looking_at(_rb_dir, Vector3.UP).scaled(Vector3.ONE * minf(dc.rainbow_far, cam.far * 0.8)), cam.global_position)
	var grey := float((get("_atmo") as Dictionary).get("grey", 0.0))
	var ex := _surf_env.tonemap_exposure if _surf_env != null else 1.0
	_rb_mat.set_shader_parameter("power", dc.rainbow_power * 0.6 * smoothstep(0.0, 1.0, _rb_k) * (1.0 - grey) / maxf(0.05, ex))
	_rb_mat.set_shader_parameter("cover", dc.rainbow_power * 0.7 * smoothstep(0.0, 1.0, _rb_k) * (1.0 - grey))
	_rb_mat.set_shader_parameter("light", 0.9 / maxf(0.05, ex))
	_rb_mat.set_shader_parameter("second", dc.rainbow_second)
	_rb_mat.set_shader_parameter("edge", dc.rainbow_edge)
	_rb_mat.set_shader_parameter("saturation", dc.rainbow_saturation)
	_rb_mat.set_shader_parameter("own", dc.rainbow_own)
	if dc.rainbow_own:
		_rb_mat.set_shader_parameter("stripes", dc.rainbow_stripes)
		_rb_mat.set_shader_parameter("sharp", dc.rainbow_sharp)
		var cols := PackedVector3Array()
		for c: Color in [dc.rainbow_color_1, dc.rainbow_color_2, dc.rainbow_color_3, dc.rainbow_color_4, dc.rainbow_color_5, dc.rainbow_color_6, dc.rainbow_color_7]:
			var l := c.srgb_to_linear()
			cols.append(Vector3(l.r, l.g, l.b))
		_rb_mat.set_shader_parameter("cols", cols)

# правка в пульте: показать дугу сразу, даже если сейчас радуги нет; потом она растает сама
func _rainbow_try() -> void:
	if surface:
		_rb_k = 1.0
		_rainbow_tick(0.0)

# есть ли вода ближе 60 м
func _rainbow_near_water() -> bool:
	var pc := _cell_of(player.global_position)
	for r in [5, 12, 20, 30]:
		for i in 12:
			var c := pc + Vector2i((Vector2.from_angle(i * TAU / 12.0) * float(r)).round())
			if _inb(c.x, c.y) and pool_map[_idx(c.x, c.y)] == 1:
				return true
	return false

func _rainbow_mesh(dc: DayCycleDef) -> void:
	var shape := Vector3(dc.rainbow_size, dc.rainbow_width, dc.rainbow_second)
	if is_instance_valid(_rb_mi) and shape == _rb_shape:
		return
	_rb_shape = shape
	var vv := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	for ring in (2 if dc.rainbow_second > 0.0 else 1):
		var a0 := deg_to_rad(dc.rainbow_size - dc.rainbow_width * 0.5 + (dc.rainbow_width * 1.2 + 7.0) * ring)
		var a1 := a0 + deg_to_rad(dc.rainbow_width * (1.0 + 0.5 * ring))
		for i in RB_SEGS + 1:
			var p := i * TAU / RB_SEGS
			for e in 2:
				var a := a1 if e == 1 else a0
				vv.append(Vector3(cos(p) * sin(a), sin(p) * sin(a), -cos(a)))
				uv.append(Vector2(float(i) / RB_SEGS, float(e)))
				uv2.append(Vector2(float(ring), 0.0))
			if i < RB_SEGS:
				var q := vv.size() - 2
				ix.append_array(PackedInt32Array([q, q + 1, q + 2, q + 1, q + 3, q + 2]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if not is_instance_valid(_rb_mi):
		_rb_mat = ShaderMaterial.new()
		_rb_mat.shader = load("res://shaders/rainbow.gdshader")
		_rb_mat.render_priority = -90   # поверх облачного слоя неба, под водой, дымом и лучами
		_rb_mi = MeshInstance3D.new()
		_rb_mi.name = "Rainbow"
		_rb_mi.material_override = _rb_mat
		_rb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(_rb_mi)
	_rb_mi.mesh = m
