extends "res://scripts/dungeon/12z_dread.gd"
# ПЕРЕХОД В СТРАШНУЮ НОЧЬ. Пара секунд тишины: ветер и звуки замирают. Потом от горизонта к герою катится волна: дневной цвет земли и крон
# отслаивается крошками и пылью, их уносит ветер, а под ними остаётся ночь. Под утро наоборот: волна идёт от героя к горизонту,
# сверху опускаются пылинки света, и там, где они легли, снова день.
# Настройки — config/dread.tres → «Переход в страшную ночь». Край волны рисует shaders/blight.gdshaderinc (dread_wave), крошки и пыль — shaders/dread_bits.gdshaderinc.
# Без галочки wave_on, при загрузке и когда часы перескочили, волны нет.

const WV_GROUND := 20736 + 7744 + 2304   # крошки с земли: рядом, дальше и у горизонта (сетки 144, 88 и 48 — в шейдере)
const WV_CROWN := 2400                  # с крон
const WV_TREES := 66.0                  # деревья не дальше, м

var _wv_full := false        # ночь уже наступила
var _wv_dir := 0             # 1 — волна вечером, −1 — утром, 0 — нет
var _wv_t := 0.0             # секунд от её начала, меньше 0 — ещё тишина
var _wv_c := Vector2.ZERO    # куда она катится (утром — откуда)
var _wv_day := -1.0          # который час был в прошлый раз
var _wv_hush := 0.0
var _wv_g: MultiMeshInstance3D = null
var _wv_p: MultiMeshInstance3D = null   # пылинки и дымка с той же земли
var _wv_k: MultiMeshInstance3D = null
var _wv_todo: Array = []     # деревья, с которых крошки ещё не посчитаны
var _wv_buf := PackedFloat32Array()
var _wv_n := 0

func _wv_night() -> bool:
	var h := day_time * 24.0
	return h >= _dreadd().wave_hour or h < _dreadd().wave_dawn

# ───── ЧАСЫ ─────

func _dread_tick(delta: float) -> void:
	_wv_clock(delta)
	super(delta)
	_wv_draw()

func _wv_clock(delta: float) -> void:
	var d := _dreadd()
	if not d.wave_on or player == null or not (_dread_gate() or _wv_dir < 0 and surface and world_on):
		_wv_stop()
		_wv_full = false
		_wv_day = -1.0
		return
	var night := _wv_night()
	var gone := absf(day_time - _wv_day)
	var jump := _wv_day < 0.0 or minf(gone, 1.0 - gone) > 0.01
	_wv_day = day_time
	if jump:
		_wv_stop()
		_wv_full = night
	elif _wv_dir == 0 and night != _wv_full:
		_wv_start(1 if night else -1)
	if _wv_dir == 0:
		return
	_wv_t += delta
	if _wv_t >= d.wave_secs:
		_wv_full = _wv_dir > 0
	var k := smoothstep(-d.wave_hush, -d.wave_hush * 0.4, _wv_t) * (1.0 - smoothstep(d.wave_secs * 0.7, d.wave_secs + 1.5, _wv_t)) if d.wave_hush > 0.0 else 0.0
	if k != _wv_hush:
		_wv_hush = k
		Audio.hush(k * 0.95)
	if _wv_t > d.wave_secs + d.wave_life * 1.3 + 1.0:
		_wv_stop()

func _wv_start(dir: int) -> void:
	_wv_dir = dir
	_wv_full = dir < 0
	_wv_t = -_dreadd().wave_hush
	_wv_c = Vector2(player.global_position.x, player.global_position.z)
	_wv_todo.clear()
	_wv_n = 0
	if _dreadd().wave_cubes > 0.0 and sg_on and _sg_blade_mat != null:
		_wv_ready()
		_wv_find()

func _wv_stop() -> void:
	if _wv_dir == 0:
		return
	_wv_dir = 0
	_wv_hush = 0.0
	Audio.hush(0.0)
	for n: MultiMeshInstance3D in [_wv_g, _wv_p, _wv_k]:
		if is_instance_valid(n):
			n.visible = false
	_dread_put("dread_wave", Vector4(0.0, 0.0, -1.0, 0.0))

# где край волны, м от середины; меньше 0 — её нет. Вечером вдали бежит, у героя замедляется, утром наоборот
func _wv_edge() -> float:
	var d := _dreadd()
	if _wv_dir == 0 or _wv_t >= d.wave_secs:
		return -1.0
	if _wv_dir > 0:
		return 1e5 if _wv_t < 0.0 else d.wave_far * pow(1.0 - _wv_t / d.wave_secs, 2.0)
	return 0.0 if _wv_t < 0.0 else d.wave_far * pow(_wv_t / d.wave_secs, 2.0)

func _dread_k() -> float:
	if not _dreadd().wave_on:
		return super()
	if _wv_dir == 0:
		return float(_wv_full)
	var s := _dreadd().wave_secs
	return smoothstep(s * 0.25, s * 0.95, _wv_t) if _wv_dir > 0 else 1.0 - smoothstep(s * 0.05, s * 0.85, _wv_t)

func _dread_k_land() -> float:
	if not _dreadd().wave_on:
		return super()
	if _wv_dir == 0:
		return float(_wv_full)
	return float(_wv_t >= 0.0) if _wv_dir > 0 else float(_wv_t < _dreadd().wave_secs)

func _dread_here(p: Vector3) -> float:
	if not _dreadd().wave_on:
		return super(p)
	if _wv_dir == 0 or _wv_t >= _dreadd().wave_secs:
		return float(_wv_full)
	var e := _wv_edge()
	return clampf((Vector2(p.x, p.z).distance_to(_wv_c) - e) / (2.0 + e * 0.08), 0.0, 1.0)

# пока волна идёт — чуть меньше единицы: твари вырастают на глазах
func _dread_any() -> float:
	if not _dreadd().wave_on:
		return super()
	return 0.99 if _wv_dir != 0 and _dread_k_land() > 0.0 else float(_wv_full)

# ───── КУБИКИ ─────

func _wv_draw() -> void:
	if _wv_dir == 0:
		return
	var d := _dreadd()
	var e := _wv_edge()
	_dread_put("dread_wave", Vector4(_wv_c.x, _wv_c.y, e, _wv_hush))
	_dread_put("dread_glow", _dread_col(d.wave_edge if _wv_dir > 0 else d.wave_edge_dawn, d.wave_glow * 0.5 / maxf(0.05, _surf_env.tonemap_exposure)))
	if not is_instance_valid(_wv_g) or not sg_on:
		return
	_wv_fill()
	for n: MultiMeshInstance3D in [_wv_g, _wv_p, _wv_k]:
		n.visible = d.wave_cubes > 0.0 and not get_tree().root.disable_3d and (n == _wv_p or n == _wv_g and _wv_dir > 0 or n == _wv_k and _wv_todo.is_empty() and _wv_n > 0)
		if not n.visible:
			continue
		var m := n.material_override as ShaderMaterial
		m.set_shader_parameter("now", _wv_t)
		m.set_shader_parameter("eye", cam.global_position)
		m.set_shader_parameter("light", 0.4 / maxf(0.05, _surf_env.tonemap_exposure))
	_wv_g.global_position = player.global_position
	_wv_p.global_position = player.global_position

func _wv_ready() -> void:
	if not is_instance_valid(_wv_g):
		_wv_g = _wv_make("DreadCubes", WV_GROUND, false)
		_wv_p = _wv_make("DreadMotes", WV_GROUND, false)
		(_wv_p.material_override as ShaderMaterial).shader = load("res://shaders/dread_motes.gdshader")
		_wv_k = _wv_make("DreadCrowns", WV_CROWN, true)
	var d := _dreadd()
	(_wv_k.material_override as ShaderMaterial).shader = load("res://shaders/dread_%s.gdshader" % ("cubes" if _wv_dir > 0 and d.wave_look == 0 else "motes"))
	for n: MultiMeshInstance3D in [_wv_g, _wv_p, _wv_k]:
		var m := n.material_override as ShaderMaterial
		for nm: String in ["heights", "no_grass", "blade_map", "biome_b", "roads", "road_px", "sand_y", "map_m", "noise_t", "rock_cos", "grass_tint", "dry_color", "dry_amount", "dry_size",
				"spots", "spots_size", "fields", "field_map", "flower_1", "flower_2"]:
			m.set_shader_parameter(nm, _sg_blade_mat.get_shader_parameter(nm))
		m.set_shader_parameter("mist", d.wave_mist)
		m.set_shader_parameter("dust", d.wave_look == 1)
		m.set_shader_parameter("dir", float(_wv_dir))
		m.set_shader_parameter("secs", d.wave_secs)
		m.set_shader_parameter("reach", d.wave_far)
		m.set_shader_parameter("centre", _wv_c)
		m.set_shader_parameter("amount", d.wave_cubes)
		m.set_shader_parameter("size", d.wave_size)
		m.set_shader_parameter("life", d.wave_life)
		m.set_shader_parameter("lift", d.wave_lift)
		m.set_shader_parameter("glow", d.wave_glow)
		m.set_shader_parameter("dawn_color", d.wave_edge_dawn)

# шейдеры крошек и пыли готовятся на экране загрузки, с той же сеткой
func _fx_list() -> Array:
	return super() + [["res://shaders/dread_cubes.gdshader", _wv_box()], ["res://shaders/dread_motes.gdshader", _wv_box()]]

func _wv_box() -> ArrayMesh:
	# восемь углов: грани шейдер различает сам
	var vv := PackedVector3Array()
	for i in 8:
		vv.append(Vector3(i & 1, (i >> 1) & 1, i >> 2) - Vector3.ONE * 0.5)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 3, 0, 3, 2, 5, 4, 6, 5, 6, 7, 4, 0, 2, 4, 2, 6, 1, 5, 7, 1, 7, 3, 2, 3, 7, 2, 7, 6, 4, 5, 1, 4, 1, 0])
	var box := ArrayMesh.new()
	box.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return box

func _wv_make(nm: String, count: int, crown: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = crown
	mm.use_custom_data = crown
	mm.mesh = _wv_box()
	mm.instance_count = count
	var n := MultiMeshInstance3D.new()
	n.name = nm
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/dread_cubes.gdshader")
	m.set_shader_parameter("crown", crown)
	n.material_override = m
	n.visible = false
	world_root.add_child(n)
	return n

# деревья вокруг: крошки с их крон готовим по нескольку деревьев за кадр, пока стоит тишина
func _wv_find() -> void:
	var r := int(WV_TREES / CELL)
	var at := _cell_of(player.global_position)
	for y in range(at.y - r, at.y + r + 1):
		for x in range(at.x - r, at.x + r + 1):
			var c := Vector2i(x, y)
			if tree_at.has(c) and not _axe_off.has(c):
				_wv_todo.append(c)
	_wv_todo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - at).length_squared() > (b - at).length_squared())   # берём с конца: ближние первыми
	_wv_buf.resize(WV_CROWN * 20)
	_wv_buf.fill(0.0)

func _wv_fill() -> void:
	if _wv_todo.is_empty():
		return
	for i in 4:
		if _wv_todo.is_empty() or _wv_n >= WV_CROWN:
			break
		var t: Array = tree_at.get(_wv_todo.pop_back(), [])
		if t.size() < 9:
			continue
		var cols: Array = t[0].get("cols", [])
		var xs: Array = t[0]["xs"]
		if cols.size() < 3 or int(t[1]) >= xs.size():
			continue
		var tf: Transform3D = xs[t[1]]
		var cr := maxf(0.3, float(t[7]))
		var top := tf.origin.y + float(t[6])
		var mid := tf * Vector3(t[8].x, 0.0, t[8].z)
		var tall := minf(cr * 0.9, float(t[6]) * 0.45)
		for j in mini(clampi(int(cr * cr * 14.0), 12, 110), WV_CROWN - _wv_n):
			var v := Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized() * randf_range(0.8, 1.0)
			var p := Vector3(mid.x + v.x * cr, top - tall + v.y * tall, mid.z + v.z * cr)
			var c: Color = (cols[1] if randf() < 0.65 else cols[2]).srgb_to_linear()
			var o := _wv_n * 20
			_wv_buf[o] = 1.0
			_wv_buf[o + 5] = 1.0
			_wv_buf[o + 10] = 1.0
			_wv_buf[o + 3] = p.x
			_wv_buf[o + 7] = p.y
			_wv_buf[o + 11] = p.z
			_wv_buf[o + 12] = c.r
			_wv_buf[o + 13] = c.g
			_wv_buf[o + 14] = c.b
			_wv_buf[o + 15] = 1.0
			_wv_buf[o + 16] = p.x - _wv_c.x   # от середины волны: так числа малы и точны
			_wv_buf[o + 17] = p.y - _wv_g.global_position.y
			_wv_buf[o + 18] = p.z - _wv_c.y
			_wv_buf[o + 19] = randf()
			_wv_n += 1
	if _wv_n >= WV_CROWN:
		_wv_todo.clear()
	if _wv_todo.is_empty() and _wv_n > 0:
		_wv_k.multimesh.buffer = _wv_buf
		_wv_k.multimesh.visible_instance_count = _wv_n

func _exit_tree() -> void:
	super()
	RenderingServer.global_shader_parameter_set("dread_wave", Vector4(0.0, 0.0, -1.0, 0.0))
	if _wv_hush > 0.0:
		Audio.hush(0.0)

# ───── КНОПКИ В P ─────

func _dread_wave_show() -> String:
	return _wv_try(1)

func _dread_wave_back() -> String:
	return _wv_try(-1)

func _wv_try(dir: int) -> String:
	var d := _dreadd()
	if not surface:
		return "Страшная ночь бывает только под открытым небом."
	if not d.enabled:
		return "Страшная ночь выключена галочкой."
	if not d.wave_on:
		return "Переход волной выключен галочкой."
	_wv_stop()
	_dread_force(d.wave_hour + 0.02 if dir > 0 else d.wave_dawn + 0.02)
	_wv_day = day_time
	_wv_start(dir)
	return "Смотри: сначала всё замирает, потом идёт волна." if dir > 0 else "Рассвет: ночь уходит от тебя к горизонту."
