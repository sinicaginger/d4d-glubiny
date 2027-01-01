extends "res://scripts/dungeon/12b_world.gd"
# ГЛУБИНЫ · ЖАРА И МОРОЗ: биомы с климатом, зонтик от солнца, тёплая одежда
# Настройки: биомы — config/surface_biomes/*.tres (SurfaceBiomeDef, группы «Климат» и «Пятнами поверх земель»), одежда —
# config/clothes/*.tres (ClothDef), скорости и урон — config/world.tres → «Усталость, холод и жара». Здесь чисел баланса нет.

# ───── ФАЙЛЫ ─────

# Файлы держатся в памяти: эти списки спрашивают сотни раз подряд (крафт, «чего не хватает»), и без этого каждый раз читался диск.
# Поправленный и новый файл всё равно подхватываются на ходу — за папкой следит FileWatch
func _dir_res(dir: String) -> Array:
	var out := []
	var main := OS.get_thread_caller_id() == OS.get_main_thread_id()   # FileWatch — только для главного потока
	var fs := Array(FileWatch.files(dir) if main else DirAccess.get_files_at(dir))
	fs.sort()
	for f: String in fs:
		var fn := f.trim_suffix(".remap")
		if fn.ends_with(".tres"):
			var r := _res_at(dir + fn) if main else load(dir + fn)
			if r != null:
				out.append(r)
	return out

static var _res_kept := {}   # путь → [ресурс, время правки]

# ресурс по пути или null, если такого файла нет
func _res_at(path: String) -> Resource:
	var tm := FileWatch.time(path) if OS.has_feature("editor") else 0
	var k: Array = _res_kept.get(path, [])
	if not k.is_empty():
		if k[1] == tm:
			return k[0]
		_res_kept.erase(path)
		if tm == 0:
			return null      # файл удалили
		Game.reread(path)
		_res_kept[path] = [k[0], tm]
		return k[0]
	var fs := FileWatch.files(path.get_base_dir() + "/")
	var fn := path.get_file()
	if not fs.has(fn) and not fs.has(fn + ".remap"):
		return null
	var r := load(path)
	if r != null:
		_res_kept[path] = [r, tm]
	return r

func _climate_defs() -> Array[SurfaceBiomeDef]:
	_surf_biomes()   # кто лежит пятнами, решает _sb_plan (07f_surface.gd)
	return _sb_patch.duplicate()

# есть ли в этом мире жара или мороз: без них тёплая одежда и зонтик на прилавке ни к чему
func _climate_any() -> bool:
	return _surf_biomes().any(func(b: SurfaceBiomeDef) -> bool: return b.climate != 0.0 or b.climate_night != 0.0)

func _cloth_defs() -> Array[ClothDef]:
	var out: Array[ClothDef] = []
	for r: Resource in _dir_res("res://config/clothes/"):
		if r is ClothDef:
			out.append(r)
	return out

# ───── ГДЕ ЛЕЖАТ ─────
# Шум «температуры»: самые тёплые места — жаркие биомы, самые холодные — морозные, между ними всегда остаётся
# обычная земля. Биомы без климата (climate = 0) ложатся по своему шуму туда, где свободно.
# Свой сид: остальной мир (gen_rng) с пятнами и без них бросает те же кости.
func _climate_paint() -> void:
	surf_bedge = PackedByteArray()
	if _bsn_on():
		_bsn_paint()
		var all := PackedByteArray()
		all.resize(MAP_W * MAP_H)
		all.fill(1)
		_climate_edges(all)
		return
	var defs := _climate_defs()
	if defs.is_empty():
		return
	var wd := _wdef()
	var bs := _surf_biomes()
	var n := MAP_W * MAP_H
	var far := _jmap   # доля пути от дома
	var own := PackedByteArray()      # 1 — клетка уже занята биомом с климатом
	own.resize(n)
	var temp := FastNoiseLite.new()
	temp.seed = hash("climate") + int(surf_loc.get("seed", 1))
	temp.frequency = wd.climate_freq
	temp.fractal_octaves = 3
	temp.fractal_gain = 0.35
	var tv := _noise_map(temp)
	# сначала самые жаркие и самые холодные: они у краёв шкалы
	defs.sort_custom(func(a: SurfaceBiomeDef, b: SurfaceBiomeDef) -> bool: return absf(a.climate) > absf(b.climate))
	for d: SurfaceBiomeDef in defs:
		Loading.tick()
		var v := tv
		var sgn := signf(d.climate)
		if sgn == 0.0:
			sgn = 1.0
			temp.seed = hash("climate" + d.id) + int(surf_loc.get("seed", 1))
			v = _noise_map(temp)
		var ok := _climate_far(d)   # пусто — держаться подальше от начала игры не нужно
		if not ok.is_empty():
			v = v.duplicate()
			for i in n:
				v[i] = v[i] - sgn * ok[i]
		var vals := PackedFloat32Array()
		var land := 0
		for i in n:
			if far[i] >= d.from_home and (ok.is_empty() or ok[i] < CLIM_NO):
				land += 1
				if own[i] == 0:
					vals.append(v[i] * sgn)
		if vals.is_empty():
			continue
		vals.sort()
		var thr := vals[clampi(vals.size() - int(float(land) * d.share), 0, vals.size() - 1)]
		var mark := PackedByteArray()
		mark.resize(n)
		for i in n:
			if own[i] == 0 and far[i] >= d.from_home and v[i] * sgn > thr and (ok.is_empty() or ok[i] < CLIM_NO):
				mark[i] = 1
		var bi := bs.find(d)
		for patch: PackedInt32Array in _climate_patches(mark):
			if patch.size() < wd.climate_min_cells:
				continue
			for i in patch:
				surf_bmap[i] = bi
				own[i] = 1
	_climate_edges(own)

# клетки у границ: там земля двух биомов перемешана. own: 1 — клетка пятна
func _climate_edges(own: PackedByteArray) -> void:
	var r := int(ceil(_wdef().climate_blend / CELL))
	if r <= 0:
		return
	surf_bedge.resize(MAP_W * MAP_H)
	for y in range(1, MAP_H):
		Loading.tick()
		for x in range(1, MAP_W):
			var i := y * MAP_W + x
			var here := surf_bmap[i]
			if here == surf_bmap[i - 1] and here == surf_bmap[i - MAP_W]:
				continue
			for j: int in [i - 1, i - MAP_W]:
				if here != surf_bmap[j] and (own[i] == 1 or own[j] == 1):
					for dy in range(-r, r + 1):
						for dx in range(-r, r + 1):
							var c := Vector2i(x + dx, y + dy)
							if c.x >= 0 and c.y >= 0 and c.x < MAP_W and c.y < MAP_H:
								surf_bedge[_idx(c.x, c.y)] = 1

# Биом не ближе стольких метров к деревне (wd.biome_start): сколько вычесть из его шума в каждой клетке. CLIM_NO — нельзя совсем,
# дальше на CLIM_EASE метров запрет слабеет понемногу, поэтому край пятна остаётся рваным, а не обрезан по кругу
const CLIM_NO := 9.0
const CLIM_EASE := 200.0
func _climate_far(d: SurfaceBiomeDef) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var m := float(_wdef().biome_start.get(d.id, 0.0))
	if m <= 0.0 or try_biome != null:
		return out
	var from := minf(m / CELL, _land_radius() * 0.6)
	var ease := minf(CLIM_EASE / CELL, from * 0.35)
	out.resize(MAP_W * MAP_H)
	var i := 0
	for y in MAP_H:
		for x in MAP_W:
			var r := Vector2(x - village_cell.x, y - village_cell.y).length() - from
			out[i] = CLIM_NO if r < 0.0 else 0.35 * maxf(0.0, 1.0 - r / ease)
			i += 1
	return out

# множитель скал по клеткам, сглаженный: горы у границы биома сходят на нет, а не обрываются стеной
func _climate_cliffs() -> PackedFloat32Array:
	var bs := _surf_biomes()
	if not bs.any(func(b: SurfaceBiomeDef) -> bool: return b.cliffs_mul < 1.0):
		return PackedFloat32Array()
	var a := PackedFloat32Array()
	a.resize(MAP_W * MAP_H)
	for i in a.size():
		a[i] = bs[surf_bmap[i]].cliffs_mul
	var img := Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RF, a.to_byte_array())
	img.resize(maxi(2, MAP_W / 10), maxi(2, MAP_H / 10), Image.INTERPOLATE_BILINEAR)
	img.resize(MAP_W, MAP_H, Image.INTERPOLATE_CUBIC)
	a = img.get_data().to_float32_array()
	for i in a.size():
		a[i] = clampf(a[i], 0.0, 1.0)
	return a

# связные пятна отмеченных клеток
func _climate_patches(mark: PackedByteArray) -> Array:
	var out := []
	var n := mark.size()
	for s in n:
		if mark[s] != 1:
			continue
		var patch := PackedInt32Array([s])
		mark[s] = 2
		var head := 0
		while head < patch.size():
			var i := patch[head]
			head += 1
			var x := i % MAP_W
			for nb: int in [i - 1 if x > 0 else -1, i + 1 if x < MAP_W - 1 else -1, i - MAP_W, i + MAP_W]:
				if nb >= 0 and nb < n and mark[nb] == 1:
					mark[nb] = 2
					patch.append(nb)
		out.append(patch)
	return out

# биом столбика у границы: взят из случайного места рядом (по хэшу места — одинаково при любой перестройке).
# Зовётся из потоков: только чтение
func _climate_edge_bi(x: float, z: float) -> int:
	var h := hash(Vector2i(int(floor(x * 8.0)), int(floor(z * 8.0))))
	var a := float(h & 1023) / 1024.0 * TAU
	var d := float((h >> 10) & 1023) / 1024.0 * _wdef().climate_blend
	var cx := clampi(int((x + cos(a) * d) / CELL), 0, MAP_W - 1)
	var cz := clampi(int((z + sin(a) * d) / CELL), 0, MAP_H - 1)
	return surf_bmap[cz * MAP_W + cx]

# ───── ТЁПЛАЯ ОДЕЖДА ─────

func _make_cloth(d: ClothDef) -> Dictionary:
	var it := {"slot": d.slot, "rarity": 1, "name": d.title, "armor": snappedf(d.armor * _power(), 0.1), "warm": d.warm,
		"icon": d.icon if d.icon != "" else {"head": "helmet", "body": "chest", "feet": "boots"}[d.slot],
		"ov": {"W": d.trim, "B": d.tint, "G": d.tint.darkened(0.35) if d.slot == "feet" else d.trim}, "value": d.price}
	if d.description != "":
		it["desc"] = d.description
	if absf(d.speed) > 0.001:
		it["speed_b"] = d.speed
	return it

# сундуки и враги надмира: иногда вместо обычной вещи — тёплая
func _climate_loot(slot: String) -> Dictionary:
	if not surface or not world_on or not _climate_any():
		return {}
	for d: ClothDef in _cloth_defs():
		if d.slot == slot and randf() < d.loot:
			return _make_cloth(d)
	return {}

func _has_umbrella() -> bool:
	return inv.any(func(it: Dictionary) -> bool: return String(it.get("slot", "")) == "umbrella")

# прилавок в деревне: тёплые вещи и зонтик, если своего нет (рюкзак теряется при смерти)
func _climate_shop() -> void:
	if not surface or not world_on or not _climate_any():
		return
	for d: ClothDef in _cloth_defs():
		if d.in_shop:
			shop_offers.append(_make_cloth(d))
	if CFG.umbrella and not _has_umbrella():
		shop_offers.append(_make_umbrella())

# сколько мороза снимает надетое: 1 — весь
func _warm_worn() -> float:
	var k := 0.0
	for sl: String in ["head", "body", "feet"]:
		var it: Dictionary = equip.get(sl, {})
		if not it.is_empty():
			k += float(it.get("warm", _wdef().plain_warm))
	return minf(1.0, k)

# ───── ЖАРА И МОРОЗ ─────

var _clim := 0.0          # климат там, где герой, прямо сейчас: −1 мороз … 1 пекло
var _clim_cover := false  # в тени, под зонтиком или в воде
var _clim_shade := false
var _clim_b := ""         # биом, в котором герой (для строки при входе)

func _climate_on() -> bool:
	return surface and world_on and _wdef().needs_enabled and _live()

func _climate_look() -> void:
	_clim = 0.0
	if not _climate_on():
		return
	var b := _surf_biome_at(_cell_of(player.global_position))
	var dc := _cycle()
	var day := 0.0 if _is_night() else (0.5 if day_time < dc.dawn + 0.04 or day_time > dc.dusk - 0.04 else 1.0)
	_clim = lerpf(b.climate_night, b.climate, day)
	if b.id != _clim_b:
		var say := _climate_enter(b)
		if _clim_b != "" and say != "":
			_say(say, 4.5)
		_clim_b = b.id

# что сказать на входе в биом → 12n2_friends.gd: с другом, который греет, — другое
func _climate_enter(b: SurfaceBiomeDef) -> String:
	return b.enter_text

# герой в тени: под крышей, под кроной или солнце закрыто скалой, домом, стволом
func _in_shade() -> bool:
	var p := player.global_position
	if _indoors(p):
		return true
	if not _wdef().shade_works:
		return false
	if _tree_crowded(tree_foot, Vector2(p.x, p.z), 0.0):
		return true
	var sn := _day_sun()
	if sn == null:
		return false
	var from := p + Vector3(0, 0.6, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + sn.global_basis.z.normalized() * 80.0)
	q.exclude = [player.get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# зонтик над головой сам, пока жарко или идёт дождь: выбран в хотбаре и рук ничем не занимает
func _parasol_on() -> bool:
	var rain := _wdef().rain_cold > 0.0 and _wx_active() and _wx_f("rain", 0.0) > 0.05 and not _rain_roof(player.global_position)
	if _clim <= 0.01 and not rain or not _wdef().umbrella_auto or not CFG.umbrella or not _climate_on() or climbing or get("swimming") == true or get("wall_on") == true or get("rope_on") == true:   # объявлены ниже, в dungeon.gd
		return false
	return hot_sel < inv.size() and String((inv[hot_sel] as Dictionary).get("slot", "")) == "umbrella"

func _climate_heat_tick(dt: float) -> void:
	_climate_look()
	var wd := _wdef()
	if _clim <= 0.01:
		_clim_cover = false
		need_cool = minf(100.0, need_cool + wd.cool_rate * dt)
		return
	_clim_shade = _in_shade()
	var k := _clim
	if _clim_shade or get("swimming") == true:
		k = 0.0
	elif _parasol_on() or _umbrella_open():
		k *= 1.0 - wd.umbrella_shade
	k *= 1.0 - minf(1.0, _lt_fx("cool"))
	_clim_cover = k <= 0.01
	if _clim_cover:
		need_cool = minf(100.0, need_cool + wd.cool_rate * dt)
	else:
		var warm := 0.0
		for sl: String in ["head", "body", "feet"]:
			warm += float((equip.get(sl, {}) as Dictionary).get("warm", 0.0))
		need_cool = maxf(0.0, need_cool - wd.heat_rate * k * (1.0 + wd.warm_in_heat * minf(1.0, warm)) * dt)

# сколько тепла уходит в секунду: ночь (как раньше) + мороз биома, минус одежда. night_rate < 0 — днём греет солнце
func _climate_cold(night_rate: float, cloth: int, _delta: float) -> float:
	var wd := _wdef()
	var worn := _warm_worn()
	var rate := night_rate
	if rate > 0.0:
		rate *= minf(maxf(0.1, 1.0 - wd.cloth_warm * float(cloth)), 1.0 - worn)
	if _clim < -0.01:
		var frost := wd.frost_rate * -_clim * (1.0 - worn)
		# в мороз солнце не греет, пока одета не полностью
		rate = maxf(rate, 0.0) + frost if frost > 0.001 else rate
	return rate

# строки слева внизу
func _climate_items(items: Array) -> void:
	var hot := Color(1.0, 0.62, 0.3)
	var cold := Color(0.62, 0.8, 1.0)
	if _clim > 0.01 and not _clim_cover and need_cool < 90.0:
		var t := "Тепловой удар" if need_cool <= 0.0 else "Жарко"
		items.append({"text": t, "frac": need_cool / 100.0, "col": hot if need_cool > 25.0 else Color(1.0, 0.4, 0.25)})
	elif need_cool < 70.0:
		items.append({"text": "Остываешь", "frac": need_cool / 100.0, "col": Color(0.7, 0.92, 0.95)})
	if _clim < -0.01 and need_warm < 90.0 and _warm_worn() < 0.99:
		for i in range(items.size() - 1, -1, -1):
			if String(items[i]["text"]) in ["Холодно", "Прохладно", "Мокнешь"]:
				items.remove_at(i)
		if not items.any(func(q: Dictionary) -> bool: return String(q["text"]) == "Греешься"):
			items.append({"text": "Замерзаешь" if need_warm <= 0.0 else "Мороз", "frac": need_warm / 100.0, "col": cold})

# полоска на нуле в опасном климате — здоровье уходит понемногу, мимо брони и щита
func _climate_damage(dt: float) -> void:
	var wd := _wdef()
	if wd.climate_damage <= 0.0 or not _climate_on() or CFG.test_on and CFG.god_immortal:
		return
	var heat := _clim > 0.01 and not _clim_cover and need_cool <= 0.0
	var frost := _clim < -0.01 and need_warm <= 0.0
	if not heat and not frost:
		return
	var low := max_hp * wd.climate_min_hp
	if player_hp <= low:
		return
	player_hp = maxf(low, player_hp - max_hp * wd.climate_damage * dt)
	hurt_flash = maxf(hurt_flash, 0.18)
	if player_hp > 0.0:
		return
	last_hit_by = "жара" if heat else "мороз"
	if int(S.get("revive", 0)) > 0:
		S["revive"] = int(S["revive"]) - 1
		player_hp = max_hp * 0.5
		need_cool = 100.0
		need_warm = 100.0
		_say("Второе сердце забилось!", 2.5)
		return
	Audio.play("death")
	_end_run(false)

# ───── СНЕГ И ПЫЛЬ В ВОЗДУХЕ ─────
# Точки вокруг камеры или листья (air_leaves, scripts/common/leaf_fall.gd); сколько и какие — поля air_* биома, где герой.
var _air: GPUParticles3D = null
var _air_k := 0.0
var _air_b: SurfaceBiomeDef = null
var _leaves: LeafFall = null   # листопад: у биома включено air_leaves

func _climate_air_tick(delta: float) -> void:
	var wd := _wdef()
	var b: SurfaceBiomeDef = _surf_biome_at(_cell_of(player.global_position)) if surface else null
	var want := b.air if b != null and wd.air_count > 0 and not _indoors(player.global_position) else 0.0
	if want > 0.0 and (_air_b == b or _air_k <= 0.0):
		_air_b = b
	elif _air_b != null and b != _air_b:
		want = 0.0   # сначала осядет прежнее, потом начнётся новое
	_air_k = move_toward(_air_k, want, delta * 0.4)
	if _air_k <= 0.0 or _air_b == null:
		if is_instance_valid(_air):
			_air.emitting = false
		if is_instance_valid(_leaves):
			_leaves.emitting = false
		return
	if _air_b.air_leaves:
		if is_instance_valid(_air):
			_air.emitting = false
		if not is_instance_valid(_leaves):
			_leaves = LeafFall.new()
			world_root.add_child(_leaves)
		_leaves.follow(cam.global_position, _air_b, wd.air_count, _air_k, surf_hm, surf_hn, HM_RES, wd.water_level)
		return
	if is_instance_valid(_leaves):
		_leaves.emitting = false
	var box := 26.0
	if not is_instance_valid(_air):
		_air = GPUParticles3D.new()
		_air.name = "ClimateAir"
		_air.local_coords = false
		_air.top_level = true
		_air.lifetime = 5.0
		_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_air.visibility_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.gravity = Vector3.ZERO
		pm.spread = 12.0
		var cv := Curve.new()   # появляются и исчезают плавно
		cv.add_point(Vector2(0, 0))
		cv.add_point(Vector2(0.15, 1))
		cv.add_point(Vector2(0.85, 1))
		cv.add_point(Vector2(1, 0))
		var ct := CurveTexture.new()
		ct.curve = cv
		pm.scale_curve = ct
		pm.scale_min = 0.6
		pm.scale_max = 1.3
		_air.process_material = pm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		var bx := AnimeBuild.dot(1.0)
		bx.material = m
		_air.draw_pass_1 = bx
		world_root.add_child(_air)
	if _air.amount != wd.air_count:
		_air.amount = maxi(1, wd.air_count)
	var v := Vector3(_air_b.air_wind, -_air_b.air_fall, _air_b.air_wind * 0.35)
	var pm2 := _air.process_material as ParticleProcessMaterial
	pm2.direction = v.normalized() if v.length() > 0.01 else Vector3.DOWN
	pm2.initial_velocity_min = v.length() * 0.8
	pm2.initial_velocity_max = v.length() * 1.2
	pm2.emission_box_extents = Vector3(box * 0.5, box * 0.35, box * 0.5)
	# ночью тусклее: кубики не освещаются сценой
	pm2.color = _air_b.air_color.darkened(0.6 if _is_night() else 0.0)
	AnimeBuild.dot_size(_air.draw_pass_1, _air_b.air_size)
	_air.amount_ratio = _air_k
	_air.emitting = true
	# середина облака кубиков чуть против ветра — за свою жизнь они пролетают мимо камеры
	_air.global_position = cam.global_position - v * _air.lifetime * 0.5
