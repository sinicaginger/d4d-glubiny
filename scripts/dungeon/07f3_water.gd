extends "res://scripts/dungeon/07f2_coast.gd"
# ГЛУБИНЫ · НАДМИР · ВОДА: как выглядят озёра и океан. Настройки — config/water.tres (WaterDef), шейдер — shaders/water.gdshader.
# Глубину шейдер берёт из карты высот (surf_hm), а не из буфера глубины: лишнего прохода видеокарте не нужно.
# Мазутное озеро (12j_oil.gd) рисует свой шейдер, но отмытая вода в нём — эта же: _water_params.

const WATER := "res://config/water.tres"
const WATER_MAP_MAX := 2048   # на огромных мирах карта высот для воды вдвое грубее

var _wat_mat: ShaderMaterial
var _wat_pics := PicTex.new()
var _wat_more: Array[WeakRef] = []   # другие материалы с этой водой (мазутные озёра)
var _wat_rings := false
var _wat_t := 0.0

var _water_d: WaterDef   # держим в памяти, иначе файл читался бы с диска на каждый вызов

func _water_def() -> WaterDef:
	if _water_d == null:
		_water_d = load(WATER) as WaterDef if ResourceLoader.exists(WATER) else null
		if _water_d == null:
			_water_d = WaterDef.new()
	return _water_d

# одна вода на весь мир; зовётся, когда рельеф уже готов
func _water_mat() -> Material:
	if _wat_mat == null:
		_wat_mat = ShaderMaterial.new()
		_wat_mat.shader = load("res://shaders/water.gdshader")
	var img := Image.create_from_data(surf_hn, surf_hn, false, Image.FORMAT_RF, surf_hm.to_byte_array())
	if surf_hn > WATER_MAP_MAX:
		img.resize(surf_hn / 2, surf_hn / 2, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_RH)
	_wat_mat.set_shader_parameter("ground", ImageTexture.create_from_image(img))
	var sea := _coast_on() and not coast_s.is_empty()
	_wat_mat.set_shader_parameter("has_sea", sea)
	if sea:
		var bw := _wdef().beach_width * _coast_k
		var by := PackedByteArray()
		by.resize(coast_s.size())
		for i in coast_s.size():
			by[i] = int(255.0 * (1.0 - smoothstep(bw * 0.5, bw, coast_s[i])))
		_wat_mat.set_shader_parameter("sea_map", ImageTexture.create_from_image(Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_R8, by)))
	_wat_mat.set_shader_parameter("map_m", float(MAP_W) * CELL)
	_water_look()
	return _wat_mat

# вид воды; зовётся и при правке config/water.tres на ходу
func _water_look() -> void:
	if _wat_mat == null:
		return
	var wd := _wdef()
	var d := _water_def()
	for key: String in ["lake_shallow", "lake_deep", "sea_shallow", "sea_deep", "haze"]:
		_wat_mat.set_shader_parameter(key, d.get(key))
	_wat_mat.set_shader_parameter("level", wd.water_level - 0.05)
	_wat_mat.set_shader_parameter("bottom", wd.water_level - maxf(wd.ocean_depth, 6.0))
	_water_params(_wat_mat)
	for m in _water_more():
		_water_params(m)

# ещё один материал с этой водой: дальше он меняется вместе с озёрами
func _water_add(m: ShaderMaterial) -> void:
	_wat_more.append(weakref(m))
	_water_params(m)

func _water_more() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	_wat_more = _wat_more.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)   # озёра прежних миров
	for w in _wat_more:
		out.append(w.get_ref())
	return out

# общее для всех материалов с водой
func _water_params(m: ShaderMaterial) -> void:
	var wd := _wdef()
	var d := _water_def()
	for key: String in ["wave_size", "wave_speed", "wave_far", "glitter", "caustics", "caustics_size", "foam_color", "foam_width", "foam_size", "foam_lace", "pixels"]:
		m.set_shader_parameter(key, d.get(key))
	m.set_shader_parameter("reflect_k", d.reflect)
	m.set_shader_parameter("clear_m", Vector2(d.lake_clear, d.sea_clear))
	m.set_shader_parameter("waves", Vector2(d.lake_waves, d.sea_waves))
	m.set_shader_parameter("foam_k", Vector2(d.lake_foam, d.sea_foam))
	m.set_shader_parameter("surf_m", Vector2(d.lake_surf, d.sea_surf * (_coast_k if _coast_on() else 1.0)))   # на маленьких картах пляж уже, и прибой тоже
	m.set_shader_parameter("shore_slope", Vector2(0.25, wd.beach_rise / maxf(wd.beach_width * _coast_k, 1.0)))   # метры по песку → метры глубины
	m.set_shader_parameter("wave_dir", Vector2.from_angle(deg_to_rad(d.wave_turn)))
	m.set_shader_parameter("ripple_t", _wat_pics.mips(d.ripple_tex, Color(0.5, 0.5, 1.0)))
	m.set_shader_parameter("foam_t", _wat_pics.mips(d.foam_tex, Color.BLACK))
	m.set_shader_parameter("caustics_t", _wat_pics.mips(d.caustics_tex, Color.BLACK))

# дымка на воде — из окружения. Зовётся из _hill_fog 5 раз в секунду
func _water_fog(e: Environment) -> void:
	if _wat_mat == null:
		return
	_wat_mat.set_shader_parameter("fog_col", e.fog_light_color)
	_wat_mat.set_shader_parameter("fog_par", Vector4(e.fog_depth_begin, e.fog_depth_end, e.fog_depth_curve, e.fog_density if e.fog_enabled else 0.0))
	_wat_mat.set_shader_parameter("fog_energy", e.fog_light_energy)
	_wat_mat.set_shader_parameter("fog_low", Vector2(e.fog_height, e.fog_height_density if e.fog_enabled else 0.0))

# каждый кадр: круги вокруг героя; раз в секунду — не перерисован ли PNG
func _water_tick(delta: float) -> void:
	if _wat_mat == null or not surface or player == null:
		return
	var p := player.global_position
	var k := 0.0
	var lvl := float(liquid_lvl.get(_cell_of(p), -INF))
	if p.y - 0.9 < lvl and p.y + 0.9 > lvl:   # пересекает поверхность, а не летит над ней и не под водой
		k = _water_def().hero_rings * clampf(0.3 + Vector2(player.velocity.x, player.velocity.z).length() * 0.25, 0.3, 1.0)
	var h := Vector4(p.x, p.y, p.z, k)
	if k > 0.0 or _wat_rings:
		_wat_mat.set_shader_parameter("hero", h)
		for m in _water_more():
			m.set_shader_parameter("hero", h)
	_wat_rings = k > 0.0
	_wat_t += delta
	if _wat_t > 1.0 and OS.has_feature("editor"):
		_wat_t = 0.0
		if _wat_pics.painted():
			_water_look()
