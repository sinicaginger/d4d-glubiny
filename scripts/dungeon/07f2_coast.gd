extends "res://scripts/dungeon/07f_surface.gd"
# ГЛУБИНЫ · НАДМИР · КРАЙ МИРА: пляж с пальмами и океан до горизонта.
# Настройки — config/world.tres → «Край мира: пляж и океан»; песок и пальмы — биом config/surface_biomes/beach.tres.
# От стены мира внутрь: океан (ocean_width) → пляж (beach_width) → полоса, где земля переходит в обычную (beach_blend).
# coast_s — сколько метров от линии берега вглубь земли (минус — океан); считается один раз на мир, дальше все берут оттуда.
# Своё зерно (не gen_rng): с выключенной галочкой мир ровно прежний.

const COAST_FAR := 1.0e6    # клетка далеко от берега
var _coast_k := 1.0         # на маленьких картах полосы у́же
var _coast_mat: ShaderMaterial
var _coast_nrm: ImageTexture

func _coast_on() -> bool:
	return _wdef().ocean and not Game.menu_bg and try_biome == null

# биом берега; null — океана нет или биом выключен, тогда к воде выходит обычная земля
func _coast_biome() -> SurfaceBiomeDef:
	var b := _wdef().beach_biome
	return b if b != null and b.enabled and _coast_on() else null

# океан и пляж вместе, м
func _coast_band() -> float:
	return (_wdef().ocean_width + _wdef().beach_width) * _coast_k

func _coast_prep() -> void:
	coast_s = PackedFloat32Array()
	if not _coast_on():
		return
	var wd := _wdef()
	var side := float(MAP_W) * CELL
	_coast_k = minf(1.0, side * 0.115 / (wd.ocean_width + wd.beach_width + wd.beach_blend))
	var ow := wd.ocean_width * _coast_k
	var bays := wd.ocean_bays * 0.6
	var reach := ow * (1.0 + bays) + (wd.beach_width + wd.beach_blend) * _coast_k
	var turn := reach * 1.2   # углы карты скруглены: берег идёт дугой, а не углом
	var nz := FastNoiseLite.new()
	nz.seed = hash("coast") + int(surf_loc.get("seed", 1))
	nz.frequency = 0.006
	nz.fractal_octaves = 3
	coast_s = _join_f(_par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		o.resize((y1 - y0) * MAP_W)
		o.fill(COAST_FAR)
		var half := side * 0.5
		for y in range(y0, y1):
			var pz := (float(y) + 0.5) * CELL
			var qy := absf(pz - half) - half + turn
			for x in MAP_W:
				var px := (float(x) + 0.5) * CELL
				var qx := absf(px - half) - half + turn
				if qx <= 0.0 and qy <= 0.0:
					continue
				var d := turn - Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length()   # до скруглённого края карты
				if d < reach:
					o[(y - y0) * MAP_W + x] = d - ow * (1.0 + bays * clampf(nz.get_noise_2d(px, pz) * 2.2, -1.0, 1.0))
		return o))

# 0 — пляж и океан, 1 — обычная земля
func _coast_land(s: float) -> float:
	var wd := _wdef()
	return smoothstep(0.0, 1.0, (s - wd.beach_width * _coast_k) / (wd.beach_blend * _coast_k))

# биом пляжа на клетках берега и дна
func _coast_paint() -> void:
	var wd := _wdef()
	if coast_s.is_empty() or _coast_biome() == null:
		return
	var bs := _surf_biomes()
	var bi := bs.find(_coast_biome())
	var bw := wd.beach_width * _coast_k
	var n := MAP_W * MAP_H
	var was := surf_bmap.duplicate()
	var lo := int(_coast_band() / CELL) + 8   # отсюда смотрим, что за пляжем
	for i in n:
		if coast_s[i] >= bw:
			continue
		surf_bmap[i] = bi
		if wd.beach_snow:   # за пляжем снега — и берег снежный, до самой воды
			var back := was[clampi(i / MAP_W, lo, MAP_H - 1 - lo) * MAP_W + clampi(i % MAP_W, lo, MAP_W - 1 - lo)]
			if bs[back].climate < -0.3:
				surf_bmap[i] = back
	# граница песка и травы рассыпается, как у пустыни (climate_blend)
	var r := int(ceil(wd.climate_blend / CELL))
	if r <= 0:
		return
	if surf_bedge.is_empty():
		surf_bedge.resize(n)
	for i in n:
		if coast_s[i] > bw + CELL * 2.0 or coast_s[i] < 0.0:
			continue
		var x := i % MAP_W
		var y := i / MAP_W
		if x < 1 or y < 1 or (surf_bmap[i] == surf_bmap[i - 1] and surf_bmap[i] == surf_bmap[i - MAP_W]):
			continue
		for dy in range(maxi(0, y - r), mini(MAP_H, y + r + 1)):
			for dx in range(maxi(0, x - r), mini(MAP_W, x + r + 1)):
				surf_bedge[dy * MAP_W + dx] = 1

# высота берега и дна в s метрах от воды
func _coast_height(s: float) -> float:
	var wd := _wdef()
	var bw := wd.beach_width * _coast_k
	var h := wd.water_level + wd.beach_rise * minf(s, bw) / bw
	if s < 0.0:
		h = maxf(h, wd.water_level - wd.ocean_depth * 0.4) - wd.ocean_depth * 0.6 * smoothstep(0.0, 1.0, -s / (wd.ocean_width * _coast_k * 0.5))
	return h

func _coast_lower() -> void:
	if coast_s.is_empty():
		return
	var fh := floor_h
	var wet := _wdef().water_level + 1.2
	for i in fh.size():
		var s := coast_s[i]
		if s < COAST_FAR:
			var t := _coast_land(s)
			# озеро вплотную к пляжу засыпается: иначе от океана его отделяет узкая дамба
			var land := lerpf(maxf(fh[i], wet), fh[i], smoothstep(0.4, 1.0, t))
			fh[i] = lerpf(_coast_height(s), land, t)
	floor_h = fh

# рябь земли на пляже убирается: иначе у воды лужи и островки. o — полоса карты высот, src — вся карта без ряби
func _coast_smooth(o: PackedFloat32Array, src: PackedFloat32Array, y0: int, y1: int, k: int) -> void:
	var o0 := y0 * k * surf_hn
	for ci in range(y0 * MAP_W, y1 * MAP_W):
		var s := coast_s[ci]
		if s >= COAST_FAR:
			continue
		var t := _coast_land(s)
		if t >= 1.0:
			continue
		var at := (ci / MAP_W) * k * surf_hn + (ci % MAP_W) * k
		for j in k:
			for i in k:
				var q := at + j * surf_hn + i
				o[q - o0] = lerpf(src[q], o[q - o0], t)

# спокойный пляж: места и стаи сюда не ставятся (они ставятся только туда, куда «можно дойти»)
func _coast_reach() -> void:
	if coast_s.is_empty() or not _wdef().beach_calm:
		return
	var bw := _wdef().beach_width * _coast_k
	for i in coast_s.size():
		if coast_s[i] < bw:
			surf_reach[i] = 0

# ───── ВОДА ─────

# одна вода на весь мир: озёра выглядят как раньше, а у берегов океана — мелководье, прибой и глубина
func _coast_water() -> Material:
	if _coast_mat == null:
		_coast_mat = ShaderMaterial.new()
		_coast_mat.shader = load("res://shaders/ocean.gdshader")
		var fn := FastNoiseLite.new()
		fn.seed = 9
		fn.frequency = 0.02
		fn.fractal_octaves = 3
		var im := fn.get_seamless_image(256, 256)
		im.convert(Image.FORMAT_RGBA8)
		var bump := im.duplicate() as Image
		bump.bump_map_to_normal_map(6.0)
		for y in 256:   # рельеф ряби — в rgb, сама высота — в a (рвёт пену)
			for x in 256:
				var c := bump.get_pixel(x, y)
				c.a = im.get_pixel(x, y).r
				bump.set_pixel(x, y, c)
		bump.generate_mipmaps()
		_coast_nrm = ImageTexture.create_from_image(bump)
		_coast_mat.set_shader_parameter("waves_t", _coast_nrm)
	var data := PackedFloat32Array()
	data.resize(MAP_W * MAP_H * 2)
	var bw := _wdef().beach_width * _coast_k
	for i in MAP_W * MAP_H:
		data[i * 2] = floor_h[i]
		data[i * 2 + 1] = 1.0 - smoothstep(bw * 0.5, bw, coast_s[i])   # 1 — океан, 0 — озеро
	var img := Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RGF, data.to_byte_array())
	img.convert(Image.FORMAT_RGH)
	_coast_mat.set_shader_parameter("ground", ImageTexture.create_from_image(img))
	_coast_mat.set_shader_parameter("map_m", float(MAP_W) * CELL)
	_coast_look()
	return _coast_mat

# цвета и волны: зовётся и при правке world.tres на ходу
func _coast_look() -> void:
	if _coast_mat == null:
		return
	var wd := _wdef()
	for key: String in ["water_level", "water_color", "ocean_shallow", "ocean_color", "ocean_waves", "ocean_wave_size", "ocean_speed", "ocean_foam", "ocean_foam_color", "ocean_haze"]:
		_coast_mat.set_shader_parameter(key, wd.get(key))
	_coast_mat.set_shader_parameter("bottom", wd.water_level - wd.ocean_depth)
	_coast_mat.set_shader_parameter("swash", wd.ocean_surf * wd.beach_rise / maxf(wd.beach_width * _coast_k, 1.0))   # метры по песку → метры высоты

# дымка на воде — своя (настройки из окружения): общая при density > 1 вычитает солнечный блик, и на горизонте выходило тёмное пятно.
# Зовётся из _hill_fog 5 раз в секунду
func _coast_fog(e: Environment) -> void:
	if _coast_mat == null or not _coast_on():
		return
	_coast_mat.set_shader_parameter("fog_col", e.fog_light_color)
	_coast_mat.set_shader_parameter("fog_par", Vector4(e.fog_depth_begin, e.fog_depth_end, e.fog_depth_curve, e.fog_density if e.fog_enabled else 0.0))
	_coast_mat.set_shader_parameter("fog_energy", e.fog_light_energy)

# ───── У КРАЯ ─────

var _coast_said := -1.0e9

# герой доплыл или долетел до стены мира: пусть будет понятно, почему дальше нельзя
func _coast_tick() -> void:
	if not _coast_on() or _wdef().ocean_text == "" or _t - _coast_said < 25.0:
		return
	var p := player.global_position
	var side := float(MAP_W) * CELL
	if minf(minf(p.x, p.z), minf(side - p.x, side - p.z)) < CELL + 2.0:
		_coast_said = _t
		_say(_wdef().ocean_text, 4.0)
