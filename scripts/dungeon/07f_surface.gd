extends "res://scripts/dungeon/07e_noise_caves.gd"
# ГЛУБИНЫ · НАДМИР: поверхность над подземельями — рельеф из шумов, биомы, озёра, деревня, входы в пещеры
# Настройки — res://config/world.tres (WorldDef, биомы — SurfaceBiomeDef). Ход игры (герой, таверна, квесты) — 12b_world.gd.
# Цепочка файлов: 01_data → 02_api → … → 07e → 07f_surface → 08_hazards → … → dungeon.gd.
#
# Как устроено. Игровая карта — те же клетки 2×2 м, что в подземелье (для врагов, предметов, карты).
# Рельеф для глаз и для ходьбы — отдельная карта высот surf_hm с шагом 0.5 м: из высот клеток
# (биомы, холмы, сглаживание) плавным увеличением, плюс мелкая рябь. Видимая земля — столбики
# размером в кубик пещер (look_voxel), высота каждого округлена до кубика: так и выходят террасы.
# Вблизи столбики мелкие, дальше — крупнее (куски 16×16 м перестраиваются на ходу, _surf_stream).
# Под ногами — HeightMapShape3D с шагом 1 м (плавная, без ступенек).

const SKY_CEIL := 120.0  # «потолок» поверхности: выше любых холмов, грани потолка не рисуются
const HM_RES := 0.5      # шаг карты высот, м

var surf_hm := PackedFloat32Array()   # высоты с шагом HM_RES
var surf_hn := 0                      # сторона surf_hm в отсчётах
var surf_lod := {}                    # кусок → его шаг (1, 2, 4, 8, а при сниженной графике и 16 столбиков-кубиков)
var _surf_queue: Array[Vector2i] = []
var _surf_t := 0.0
var _surf_pc := Vector2i(-99, -99)
var clouds_root: Node3D
var surf_seen := PackedByteArray()   # открытая часть карты надмира (хранится в герое)
var poi_done: Array = []   # открытые сундуки надмира («x,y»), хранятся в герое
var mill_blades: Node3D   # крылья мельницы, крутятся в _world_tick

# больше карта — больше всего на ней (стаи, лагеря, сундуки, вышки…), чтобы большой мир не был пустым
func _ak(n: int) -> int:
	var wd := _wdef()
	if not wd.scale_by_size or n <= 0:
		return n
	return maxi(1, int(round(float(n) * float(MAP_W * MAP_H) / float(wd.size_ref * wd.size_ref))))

# крупные места (вышки, деревни, заправки, захваченные дворы, пещеры): до 640 м — как раньше, дальше растут со стороной карты,
# а не с площадью, иначе вышка стояла бы на каждом шагу. BIG_REF — сторона карты, до которой счёт прежний
const BIG_REF := 320
const BIG_FROM := 384   # до этой стороны включительно миры создавались раньше: в них всё должно остаться на своих местах

func _big_k() -> float:
	return float(MAP_W) / float(BIG_REF) if _wdef().scale_by_size and MAP_W > BIG_FROM else 1.0

# Считать по полосам во всех потоках разом. fn(от, до) возвращает кусок ответа; куски идут по порядку.
# Внутри fn мир только читается: писать можно лишь в свои переменные
# ВНУТРИ fn, В ЦИКЛЕ ПО КЛЕТКАМ: ни вызовов своих функций, ни полей ресурсов (wd.x, биом.x), ни целых «%» и «/».
# На каждом из них потоки ждут друг друга, и вчетвером выходит медленнее, чем в одиночку. Всё нужное — заранее в локальные
# переменные и плоские массивы (_of); массивы читать, static func без массивов, Vector2, maxf, smoothstep — можно
# И ВО ВСЁМ, ЧТО ИДЁТ В НЕСКОЛЬКО ПОТОКОВ: никаких + - * / < == над значением без типа (list[i] * 2.0, fn.call(x) + y).
# Godot запоминает такое действие при первом проходе; если первый проход у двух потоков совпал, игра вылетает (signal 11).
# Сначала тип: float(list[i]) * 2.0, (fn.call(x) as Vector3) + y. Где типов не расставить — первый раз посчитать в одном потоке
func _par(n: int, fn: Callable, grain := 16) -> Array:   # grain — меньше скольких строк на задачу не давать
	var bands := clampi(n / grain, 1, 32)
	var out := []
	out.resize(bands)
	var id := WorkerThreadPool.add_group_task(func(b: int) -> void: out[b] = fn.call(n * b / bands, n * (b + 1) / bands), bands, -1, true)
	Loading.wait_group(id)
	return out

# поле f всех ресурсов списка по порядку: в потоках читать его, а не сам ресурс
func _of(list: Array, f: String) -> PackedFloat64Array:
	var o := PackedFloat64Array()
	for x: Resource in list:
		o.append(float(x.get(f)))
	return o

func _join_f(parts: Array) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for p: PackedFloat32Array in parts:
		o.append_array(p)
	return o

func _join_b(parts: Array) -> PackedByteArray:
	var o := PackedByteArray()
	for p: PackedByteArray in parts:
		o.append_array(p)
	return o

# строится только природа: фон меню
func _nature() -> bool:
	return Game.nature_only()

func _wdef() -> WorldDef:
	return Game.world if Game.world != null else WorldDef.new()

var _sb_cache: Array[SurfaceBiomeDef] = []

func _surf_biomes() -> Array[SurfaceBiomeDef]:
	if not _sb_cache.is_empty():
		return _sb_cache
	var out: Array[SurfaceBiomeDef] = [_sb_plan()]   # нулевой — биом родной деревни
	for lb: SurfaceBiomeDef in _sb_lands:   # биомы земель
		if not out.has(lb):
			out.append(lb)
	if _coast_biome() != null and not out.has(_coast_biome()):
		out.append(_coast_biome())   # пляж по краям мира; где лежит, решает _coast_paint
	for pb: SurfaceBiomeDef in _sb_patch:   # пятна поверх земель; где лежат, решает _climate_paint
		if not out.has(pb):
			out.append(pb)
	_sb_cache = out
	return out

# Где какой биом. В мире ровно те, у кого стоит enabled: биом земли — на своей земле, с patches — пятнами.
# Земли выключенных биомов достаются включённым: сначала тем, кому места ещё нет, дальше поровну.
# Заполняет _sb_lands (по порядку _lands) и _sb_patch, возвращает биом родной деревни
var _sb_lands: Array[SurfaceBiomeDef] = []
var _sb_patch: Array[SurfaceBiomeDef] = []

# есть ли биом в этом мире: по списку, с которым мир создан, а без него — по галочке в файле
func _bio_on(b: SurfaceBiomeDef) -> bool:
	var wd := _wdef()
	if wd.start_biome != "" and b.id == wd.start_biome:
		return true              # с него мир начинается
	if not wd.biomes_on.is_empty() and b.id != "" and not b.resource_path.contains("::"):
		return wd.biomes_on.has(b.id)
	return wd.basin_biomes.has(b.id) if _bsn_on() and not wd.basin_biomes.is_empty() else b.enabled

func _sb_plan() -> SurfaceBiomeDef:
	var zs := _lands()
	_sb_lands = []
	_sb_patch = []
	if try_biome != null:
		for z: ZoneDef in zs:
			_sb_lands.append(try_biome)
		return try_biome
	var home := _wdef().village_biome
	if _wdef().start_biome != "":
		for pth: String in Game._list_res("res://config/surface_biomes"):
			var sb := load(pth) as SurfaceBiomeDef
			if sb != null and sb.id == _wdef().start_biome:
				home = sb
	if _bsn_on():   # большие места за возвышенностями: дома — биом деревни, в остальных местах — биомы из списка мира (07f6c_basins.gd)
		home = home if home != null else (zs[0].biome if not zs.is_empty() else SurfaceBiomeDef.new())
		for z: ZoneDef in zs:
			_sb_lands.append(home)
		for pth: String in Game._list_res("res://config/surface_biomes"):
			var b := load(pth) as SurfaceBiomeDef
			if b != null and (b != home or _wdef().start_biome != "" and _wdef().biomes_on.has(b.id)) and b != _wdef().beach_biome and _bio_on(b):   # биом начала бывает и дальше, если отмечен
				_sb_patch.append(b)
		return home
	var known: Array[SurfaceBiomeDef] = []
	for pth: String in Game._list_res("res://config/surface_biomes"):
		var r := load(pth)
		if r is SurfaceBiomeDef:
			known.append(r)
	var placed: Array[SurfaceBiomeDef] = []   # у кого есть своя земля
	for z: ZoneDef in zs:
		if z.biome != null and not placed.has(z.biome):
			placed.append(z.biome)
	for b: SurfaceBiomeDef in placed + [home]:
		if b != null and not known.has(b):
			known.append(b)   # биом, сделанный прямо внутри земли
	var shore := _wdef().beach_biome   # пляж лежит только у океана, земли и пятна ему не достаются
	var on := known.filter(func(b: SurfaceBiomeDef) -> bool: return _bio_on(b) and (b != shore or b == home or placed.has(b)))
	if on.is_empty():   # совсем без биомов мира не бывает
		on = [home if home != null else (placed[0] if not placed.is_empty() else SurfaceBiomeDef.new())]
	var base := on.filter(func(b: SurfaceBiomeDef) -> bool: return not b.patches or b == home)
	for b: SurfaceBiomeDef in on:
		if b.patches and b.share > 0.0 and not base.has(b):
			_sb_patch.append(b)   # даже если у него есть своя земля: patches важнее
	if base.is_empty():   # включены одни «пятна» — делят земли между собой
		base = on
		_sb_patch = []
	var spare := base.filter(func(b: SurfaceBiomeDef) -> bool: return not placed.has(b) and b != home)
	var n := {}
	for z: ZoneDef in zs:
		if base.has(z.biome):
			n[z.biome] = int(n.get(z.biome, 0)) + 1
	for z: ZoneDef in zs:
		var b := z.biome
		if not base.has(b):
			if not spare.is_empty():
				b = spare.pop_front()
			else:
				var prev: SurfaceBiomeDef = _sb_lands[-1] if not _sb_lands.is_empty() else null
				b = base[0]
				for o: SurfaceBiomeDef in base:
					var d := int(n.get(o, 0)) - int(n.get(b, 0))
					if d < 0 or (d == 0 and b == prev):
						b = o
			n[b] = int(n.get(b, 0)) + 1
		_sb_lands.append(b)
	_sb_patch.append_array(spare)   # всем землям хватило своих — новый биом ложится пятнами
	if home != null and base.has(home):
		return home
	# свой биом деревне не задан: площадь — как первая земля, но без деревьев и камней, жары и мороза
	home = (_sb_lands[0] if not _sb_lands.is_empty() else base[0]).duplicate() as SurfaceBiomeDef
	home.trees = [] as Array[TreeDef]
	home.rocks = [] as Array[RockDef]
	home.climate = 0.0
	home.climate_night = 0.0
	home.air = 0.0
	return home

func _bsn_on() -> bool:
	return false       # → 07f6c_basins.gd

# биом земли в клетке c (в пятне — той земли, что под ним)
func _land_biome(c: Vector2i) -> SurfaceBiomeDef:
	var bs := _surf_biomes()
	return _sb_lands[_land_index(c)] if not _sb_lands.is_empty() else bs[0]

func _surf_biome_at(c: Vector2i) -> SurfaceBiomeDef:
	var bs := _surf_biomes()
	if surf_bmap.size() != MAP_W * MAP_H:
		return bs[0]
	var cc := Vector2i(clampi(c.x, 0, MAP_W - 1), clampi(c.y, 0, MAP_H - 1))
	return bs[mini(surf_bmap[_idx(cc.x, cc.y)], bs.size() - 1)]

# высота земли в точке (x, z): плавно по карте высот
func _surf_raw(x: float, z: float) -> float:
	if surf_hn == 0:
		return 0.0
	var fx := clampf(x / HM_RES, 0.0, float(surf_hn - 1) - 0.001)
	var fz := clampf(z / HM_RES, 0.0, float(surf_hn - 1) - 0.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var i := iz * surf_hn + ix
	var a := lerpf(surf_hm[i], surf_hm[i + 1], tx)
	var b := lerpf(surf_hm[i + surf_hn], surf_hm[i + surf_hn + 1], tx)
	return lerpf(a, b, tz)

# видимая высота: округлена до кубика (так её рисует меш)
func _surf_h(p: Vector3) -> float:
	var vs := _lk_vs if _lk_vs > 0.0 else 0.25
	return _surf_col(p.x, p.z, vs)

# ───── ПОСТРОЕНИЕ ─────

# ───── ВЕРНУТЬСЯ НАВЕРХ БЫСТРЕЕ ─────
# Надмир собирается заново при каждом выходе из пещеры и после смерти. Самое долгое — рельеф, поиск мест под пещеры и дороги —
# у того же мира выходит одинаковым, поэтому первый раз результат запоминается. Поменялся config — память стирается (_hot_tick).
# То же лежит и на диске (scripts/common/world_cache.gd), поэтому вход в уже созданный мир ничего из этого не считает.
# Новая переменная, которую заполняет _gen_surface_map или _surf_roads, должна попасть в этот список
const STAGE_VARS := {
	"land": ["surf_hm", "surf_hn", "_zone_cache", "_land_noise", "_jmap", "grid", "ceil_h", "cave_map", "corr_map", "pool_map", "feats", "floor_h",
		"liquid_lvl", "surf_bmap", "surf_bedge", "surf_props", "village_cell", "tower_cell", "mount_roads",
		"hill_r", "hill_y", "hill_dir", "hill_look", "hill_path", "start_cell", "coast_s", "_coast_k", "glades", "peaks", "glade_k", "_glade_y", "link_way", "valley", "valley_home", "bsn_sites", "plat_b"],
	"reach": ["surf_reach"],
	"roads": ["_road_seed", "_road_kind", "_road_exits", "_hw_dots", "_hw_calm", "_hw_map", "surf_hm", "surf_road", "surf_road_pts", "surf_road_hw", "surf_rmask",
		"surf_rkind", "surf_rmid", "surf_rdash", "surf_rside", "surf_highway", "surf_highway_hw", "_road_rn", "floor_h", "pool_map", "liquid_lvl",
		"sw_strips", "sw_cells", "_sw_near", "_sw_grid", "_sw_ends", "_sw_gaps", "_sw_marks", "_sw_line", "_sw_h", "_sw_from", "link_way"],
}
const STAGE_NAMES := {"land": "рельеф", "reach": "куда дойти пешком", "caves": "пещеры", "roads": "дороги"}
var _stages := {}
var _stage_key: Array = []
var _stage_new := false    # посчитано что-то, чего на диске нет
var _stage_disk := {}      # этап → что было на входе, когда его считали: прочитано с диска и ещё не сверено

func _stage_copy(v: Variant) -> Variant:
	return v if v is Object or not (v is Dictionary or typeof(v) >= TYPE_ARRAY) else v.duplicate()

func _stage(id: String, make: Callable) -> void:
	_stage_check(id)
	var st: Dictionary = _stages.get(id, {})
	if st.is_empty():
		_stages[id + "_in"] = _stage_input(id)
		make.call()
		for k: String in STAGE_VARS[id]:
			st[k] = _stage_copy(get(k))
		_stages[id] = st
		_stages[id + "_rng"] = [gen_rng.state, _stage_rng().state]
		_stage_new = true
		return
	for k: String in STAGE_VARS[id]:
		set(k, _stage_copy(st[k]))
	gen_rng.state = _stages[id + "_rng"][0]
	_stage_rng().state = _stages[id + "_rng"][1]

# ── на диске ──

# свой ли это мир игрока: фон меню, создание героя и проба биома на диск не пишутся
func _stage_slot() -> String:
	return "" if Game.nature_only() or Game.create_backdrop or Game.hero_only or try_biome != null else Game.world_slot

# отпечаток всего, из чего считается этап: сам мир, функции постройки (scripts/common/build_print.gd) и настройки, которые они читают.
# Правка, которая до формы мира не доходит, готовый мир не сбрасывает; поменялись одни дороги — рельеф и пещеры остаются с диска
func _stage_print(id: String) -> String:
	var out: String = str(_stage_skey()) + Engine.get_version_info()["string"] + BuildPrint.code(id) + _stage_sig(_wdef(), id) + str(_wdef().biomes_on) + _wdef().start_biome
	for dir: String in ["res://config/surface_biomes", "res://config/zones"] + (["res://config/roads"] if id == "roads" else []):
		for pth: String in Game._list_res(dir):
			out += pth + _stage_sig(load(pth), id)
	if id == "roads" and ResourceLoader.exists("res://config/skyway.tres"):
		out += _stage_sig(load("res://config/skyway.tres"), id)
	return out.md5_text()

# как _hot_sig, но вложенный файл (картинка, порода дерева, враг) — только именем: на рельеф и дороги он не влияет,
# а биомы и земли, которые влияют, перебираются в _stage_print сами. Поля, которые этап не читает, пропускаются
func _stage_sig(v: Variant, id: String) -> String:
	if v is Array:
		return "[" + ";".join(v.map(_stage_sig.bind(id))) + "]"
	if not (v is Resource):
		return str(v)
	var r := v as Resource
	var out := r.resource_path + "{"
	for p: Dictionary in r.get_property_list():
		var nm := String(p["name"])
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or HOT_LOOK.has(nm) or HOT_LIVE.has(nm) or nm == "look_scene" or nm == "story" \
				or nm.begins_with("resource_") or (r is SurfaceBiomeDef and SurfaceBiomeDef.sky_field(nm)) or not BuildPrint.reads(id, nm):
			continue
		var x: Variant = r.get(nm)
		if x is Resource and (x as Resource).resource_path.begins_with("res://") and not (x as Resource).resource_path.contains("::"):
			out += nm + "=" + (x as Resource).resource_path + ";"
		elif x is Array:
			out += nm + "=" + str(x.map(func(e: Variant) -> String: return (e as Resource).resource_path if e is Resource and not (e as Resource).resource_path.contains("::") and (e as Resource).resource_path != "" else _stage_sig(e, id))) + ";"
		else:
			out += nm + "=" + _stage_sig(x, id) + ";"
	return out + "}"

# С чем этап начинает: всё, что до него сделали деревни, башня, Сердце и пещеры. На диске посчитано с другим — считаем заново
func _stage_input(id: String) -> int:
	if _stage_slot() == "" or id == "land" or id == "reach":
		return 0
	var o: Array = [gen_rng.state, floor_h, pool_map, surf_props, tower_cell, tower_gate, get("final_cell")]
	for v: Dictionary in surf_villages:
		o.append(v["cell"])
	if id == "caves":
		for l: LocationDef in Game.locations():
			o.append([l.resource_path, l.tier])
	else:
		o.append(_surf_cut)
	o.append(surf_hm)
	var parts := o.map(func(v: Variant) -> int: return hash(v))
	return hash(parts)

# первое обращение к этапу с диска: на том ли входе он посчитан
func _stage_check(id: String) -> void:
	if _stage_disk.has(id):
		if int(_stage_disk[id]) != _stage_input(id):
			print("Мир «%s»: %s — считаю заново, вокруг что-то поменялось" % [_stage_slot(), STAGE_NAMES[id]])
			_stages.erase(id)
		_stage_disk.erase(id)

func _stage_pack(v: Variant) -> Variant:
	if v is FastNoiseLite:
		var o := {}
		for p: Dictionary in (v as Object).get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_STORAGE and not String(p["name"]).begins_with("resource_") and p["name"] != "script":
				o[p["name"]] = v.get(p["name"])
		return {"@noise": o}
	if v is Resource:
		return {"@file": (v as Resource).resource_path}
	if v is Array and v.any(func(x: Variant) -> bool: return x is Object):
		return {"@list": v.map(_stage_pack)}
	# вложенное мир потом меняет: в запись идёт то, что есть сейчас
	return v.duplicate(true) if v is Array or v is Dictionary else v

func _stage_unpack(v: Variant, was: Variant) -> Variant:
	if not (v is Dictionary):
		if v is Array and was is Array and (was as Array).is_typed():
			return Array(v, (was as Array).get_typed_builtin(), (was as Array).get_typed_class_name(), (was as Array).get_typed_script())
		return v
	if v.has("@noise"):
		var n := FastNoiseLite.new()
		for k: String in v["@noise"]:
			n.set(k, v["@noise"][k])
		return n
	if v.has("@file"):
		return load(v["@file"])
	if v.has("@list"):
		return _stage_unpack(v["@list"].map(func(x: Variant) -> Variant: return _stage_unpack(x, null)), was)
	return v

# прочитать этапы своего мира, если в памяти их нет
func _stage_fetch() -> void:
	var slot := _stage_slot()
	if slot == "" or not _stages.is_empty() and _stage_key == _stage_skey():
		return
	var d := WorldCache.read(slot)
	if d.is_empty():
		return
	_stage_key = _stage_skey()
	_stages = {}
	_stage_disk = {}
	for id: String in ["land", "reach", "caves", "roads"]:
		if d["print"][id] != _stage_print(id):
			print("Мир «%s»: %s — считаю заново, дальше снова с диска" % [slot, STAGE_NAMES[id]])
			return   # следующие этапы стоят на этом
		if id == "caves":
			var spots: Array = []
			for k: Array in d["caves"][0]:
				spots.append([k[0], k[1], _stage_unpack(k[2], null), k[3]])
			_stages["caves"] = [spots, d["caves"][1], d["caves"][2]]
		else:
			_stages[id + "_rng"] = d[id + "_rng"]
			var st := {}
			for k: String in STAGE_VARS[id]:
				st[k] = _stage_unpack(WorldCache.patch(d["land"]["surf_hm"], d[id][k]) if id == "roads" and k == "surf_hm" else d[id][k], get(k))
			_stages[id] = st
		if d.has(id + "_in"):
			_stage_disk[id] = d[id + "_in"]
			_stages[id + "_in"] = d[id + "_in"]

# всё посчитано — записать, чтобы в следующий раз не считать
func _stage_store() -> void:
	var slot := _stage_slot()
	if not _stage_new or slot == "" or not _stages.has("caves"):
		return
	_stage_new = false
	var d := {"print": {}}
	for id: String in STAGE_NAMES:
		d["print"][id] = _stage_print(id)
	for k: String in ["caves_in", "roads_in"]:
		d[k] = _stages[k]
	for id: String in STAGE_VARS:
		d[id + "_rng"] = _stages[id + "_rng"]
		d[id] = {}
		for k: String in STAGE_VARS[id]:
			d[id][k] = _stage_pack(_stages[id][k])
	var spots: Array = []
	for k: Array in _stages["caves"][0]:
		spots.append([k[0], k[1], _stage_pack(k[2]), k[3]])
	d["caves"] = [spots, _stages["caves"][1], _stages["caves"][2]]
	WorldCache.write(slot, d)

func _stage_skey() -> Array:
	var side := _wdef().size_cells
	return [int(surf_loc.get("seed", 1)), mini(side, BIG_REF) if Game.nature_only() else side, Game.nature_only(), try_biome]

# рельеф и дороги этого мира уже посчитаны — сборка пойдёт быстрее
func _stages_ready() -> bool:
	return _stages.has("roads") and _stage_key == _stage_skey()

func _stage_rng() -> RandomNumberGenerator:
	return get("_road_rng")

var _surf_rev := 0   # сколько раз строили надмир: по нему карта знает, что её пора перерисовать

# передышка между этапами. Мир за кнопками меню (Game.menu_slow) строится, пока меню уже на экране: здесь оно успевает
# нарисовать кадр и ответить на мышь. В остальных случаях ничего не делает, сборка идёт за один заход
func _breath() -> void:
	if Game.menu_slow:
		await Game.get_tree().process_frame
		while not is_inside_tree():   # меню закрыли посреди постройки: дальше не строить, мир сейчас удалят
			await Game.get_tree().process_frame

func _build_surface() -> void:
	_surf_rev += 1
	_vil_cache = []
	# сначала дождаться фоновых кусков старого мира: они ещё читают карты (surf_bmap, высоты, биомы),
	# а ниже карты обнуляются — отсюда было «Out of bounds … PackedByteArray» при правке деревьев на ходу
	_surf_wait_all()
	var wd := _wdef()
	_sb_cache = []
	MAP_W = mini(wd.size_cells, BIG_REF) if Game.nature_only() else wd.size_cells   # фон меню: большой мир там не нужен, только дольше ждать
	MAP_H = MAP_W
	_clear_world()
	surface = true
	gen_rng.seed = int(surf_loc.get("seed", 1))
	floor_key = true
	level_boss = false
	level_hunters = false
	boss_alive = false
	traps.clear()
	Engine.time_scale = 1.0
	# биом-основа: словарь первого биома подземелий, цвета — из биомов надмира
	var base: Dictionary = Game.biome(String(Game.biomes.keys()[0]) if not Game.biomes.is_empty() else "crypt").duplicate(true)
	surf_themes.clear()
	for sb: SurfaceBiomeDef in _surf_biomes():
		surf_themes.append({"wall": sb.cliff_color, "floor": sb.grass_color, "cave": sb.cliff_color.darkened(0.08),
			"light": Color(1.0, 0.85, 0.6), "fog": Color(0.6, 0.75, 1.0), "glow": Color(1.0, 0.9, 0.5),
			"pit": base.get("pit", Color(0.1, 0.1, 0.2)), "pn": "вода"})
	biome = base
	biome["mobs"] = _camp_mobs(_surf_biomes()[0]).duplicate()
	theme = surf_themes[0]
	zone_themes.clear()
	zone_biomes.clear()
	var n := MAP_W * MAP_H
	hole_map = PackedByteArray()
	hole_map.resize(n)
	ore_map = PackedByteArray()
	ore_map.resize(n)
	pool_map = PackedByteArray()
	pool_map.resize(n)
	prefab_mask = PackedByteArray()
	rock_hp.clear()
	doors.clear()
	plates.clear()
	boulders.clear()
	stalactites.clear()
	weak_floors.clear()
	bridge_cells.clear()
	falling_rocks.clear()
	_packs_clear()
	_far_mmi = []
	_far_now = -1.0
	var skey := _stage_skey()
	if skey != _stage_key:
		_stage_key = skey
		_stages = {}
		_stage_disk = {}
	_stage_fetch()
	surf_road = PackedByteArray()   # и дороги тоже: иначе после пещеры Сердце и вышки искали бы место в обход старых дорог и переезжали
	surf_caves.clear()   # входы прошлой постройки: _gen_surface_map чистит их сам, но в этот раз его может и не быть
	Loading.step("land")
	await _breath()
	_stage("land", _gen_surface_map)
	Loading.step("reach")
	await _breath()
	_stage("reach", _surf_reach_fill)
	_rm_prep()   # зоны: у каждой своя сила (12w_realms.gd)
	explored = PackedByteArray()
	explored.resize(n)
	# карта: открыта там, где герой уже был (surf_seen хранится в герое); туман выкл — вся сразу
	if not _wdef().fog_of_war:
		explored.fill(1)
	elif surf_seen.size() == n:
		explored = surf_seen.duplicate()
	else:
		surf_seen = PackedByteArray()
		surf_seen.resize(n)
	flow_from = Vector2i(-999, -999)
	_surface_env(true)
	_lk_prepare()
	Loading.step("relief")
	await _breath()
	_surf_relief_prep()
	_rl_begin()   # реалистичные деревья вместо кубиков? (config/real_look.tres)
	_sg_begin()   # гладкая земля вместо кубиков? (окно «Настройки»)
	_surf_cut = []
	surf_marks.clear()
	castle_zone.clear()
	castle_was.clear()
	_trial_keep.clear()
	# старт: у входа, из которого вышли, иначе на площади у таверны
	start_cell = village_cell + Vector2i(0, 3)
	if hill_r > 0.0 and wd.hill_start_view:
		start_cell = hill_look
	var mb := Game.nature_only() or try_biome != null   # фон меню и проба биома: только природа — без домов, жителей и мест на карте
	village_npcs.clear()
	if try_biome != null:
		call("_try_clear")
	if not mb:
		_surf_village()
	Loading.step("villages")
	await _breath()
	surf_villages.clear()
	tower_gate = Vector2i(-1, -1)
	if not mb:
		_surf_far_villages()
		_surf_wizard_tower()
		call("_surf_final")   # Сердце гула: место — до дорог, хайвей ведёт к нему (12e3_tower_path.gd)
		Loading.step("caves")
		await _breath()
		_surf_cave_entrances()
		Loading.step("roads")
		await _breath()
		_stage("roads", func() -> void:
			_surf_roads()
			if wd.wild_land:
				_fable_relink()
			_highway_dist(village_cell))   # и карту «сколько до шоссе»: она считается по первому вопросу
		_stage_store()
		_sw_under(true)
		Loading.step("stations")
		await _breath()
		call("_surf_stations")   # заправки (12f_fuel.gd, config/fuel.tres): до деревьев, чтобы те не выросли под навесом
		_road_verge()
		_bsn_round_old()
	wild_cell = _surf_wild_cell() if wd.wild_start and not mb else Vector2i(-1, -1)
	if not mb:
		Loading.step("captured")
		await _breath()
		call("_surf_captured")   # захваченные места (12e2_captured.gd, config/captured): ровняют землю и занимают двор до деревьев
	Loading.step("trees")
	await _breath()
	_surf_trees()   # деревья из файлов пород — до камней: под кроной камней не будет
	Loading.step("rocks")
	await _breath()
	_stones_root = null      # раскладка прошлого мира, если шла, бросается
	_stone_keep = {}
	_stone_at = []
	_stone_feet = {}
	var kids0 := world_root.get_child_count()
	await _surf_rocks()   # камни из файлов пород config/rocks (биом → «Камни»)
	_stones_note(kids0)
	Loading.step("props")
	await _breath()
	var kids1 := world_root.get_child_count()
	await _surf_props()   # деревья — после дорог и деревень: не встают на дорогу и у входов
	_boulder_kids.assign(world_root.get_children().slice(kids1))
	if not mb:
		call("_castles_land")   # замки и башни: места выбраны ещё до деревьев, а земля ровняется теперь (12n8_castles.gd)
	if cave_from.x >= 0:
		for cv: Dictionary in surf_caves:
			if (cv["cell"] as Vector2i) == cave_from:
				start_cell = cv["front"]
	var wild := wild_cell.x >= 0 and wild_now and cave_from.x < 0   # герой в этом мире впервые
	if wild:
		start_cell = wild_cell
	elif cave_from.x < 0:
		start_cell = call("_wake_cell", start_cell)   # после смерти — в приюте, где герой ночевал (12i_shelters.gd)
		start_cell = call("_keep_cell", start_cell)   # «Продолжить» — там, где герой стоял (12p_place.gd)
	Loading.step("water")
	await _breath()
	_surf_water()
	_horizon_build()   # горы и холмы вдали (07f7_horizon.gd)
	_surf_clouds()
	Loading.step("ground")
	await _breath()
	_sg_prepare()   # гладкая земля: карты для видеокарты (если включена)
	Loading.step("collision")
	await _breath()
	_surf_collision()
	Loading.step("chunks")
	await _breath()
	_surf_build_all(start_cell)
	Loading.step("people")
	await _breath()
	if not mb:
		_surf_mobs()
		call("_captured_people")
		Loading.step("places")
		await _breath()
		_surf_pois()
		_surf_landmarks()
		Loading.step("signs")
		await _breath()
		_road_signs()
		Loading.step("bosses")
		await _breath()
		_surf_field_bosses()
		Loading.step("finds")
		await _breath()
		call("_surf_finds")   # находки на полянах (12e_finds.gd, config/finds)
	if not mb:
		_surf_crystal()
	if try_biome != null:   # проба биома: из живого — только враги
		_surf_mobs()
		_surf_mount_spawn()
	Loading.step("skyway")
	await _breath()
	_sw_build()   # хайвей на столбах (07j_skyway.gd, config/skyway.tres)
	_surf_sky_islands()
	Loading.step("gather")
	await _breath()
	_surf_gather()  # материалы на земле (config/materials) — последними: не внутри домов, пещер, лагерей и мест на карте
	_plat_blocks()   # каменные глыбы на стенах плато — после всех вещей: у сундуков и трав прижимаются к стене (07f6d_plat_wall.gd)
	_slope_rocks()   # и глыбы на обычных крутых склонах (07g2_slope_rocks.gd)
	if not mb:
		_respawn_lights()
		call("_respawn_ropes")   # повешенные верёвки (12h_rope.gd)
		Loading.step("stations2")
		await _breath()
		_surf_mount_spawn()
		call("_surf_stations_build")
		Loading.step("cars")
		await _breath()
		call("_surf_car_spawn")   # внедорожник (12f_car.gd, config/car.tres)
	Loading.step("end")
	await _breath()
	_bsn_round_done()
	_edge_free()
	_finish_floor()
	var sp := _cc(start_cell)
	player.position = Vector3(sp.x, _surf_raw(sp.x, sp.z) + 1.0, sp.z)
	fall_peak = player.position.y
	if hill_r > 0.0 and wd.hill_start_view:
		player.rotation.y = atan2(-hill_dir.x, -hill_dir.y)   # с края вершины — лицом к миру
		orb_yaw = player.rotation.y   # и камера третьего лица — туда же
	if wild:
		player.rotation.y = atan2(-wild_dir.x, -wild_dir.y)   # лицом туда, где простор
		if wd.fog_of_war:
			call("_surf_reveal", village_cell, 9)   # где деревня — известно с самого начала
		orb_yaw = player.rotation.y
	call("_keep_start")
	hunt_t = 1.0e9      # охотников на поверхности нет
	cavein_t = 1.0e9    # обвалов тоже
	_packs_tick(0.0, true)   # враги вокруг героя — сразу, остальные — когда подойдёт
	if cave_from.x >= 0:
		var d := start_cell - cave_from
		player.rotation.y = atan2(-float(d.x), -float(d.y))

# Высоты. Клетки: биом земли (или пятно поверх неё), высота = большие формы + холмы биома (+ террасы), деревня ровная,
# перепад соседей не больше max_step. Потом — карта высот 0.5 м: плавное увеличение + рябь.
func _gen_surface_map() -> void:
	_gen_surface_hm(_gen_surface_cells())

# первая половина: биомы и высоты по клеткам. Только её считает превью мира (scripts/ui/world_preview_gen.gd). Возвращает карту скал
func _gen_surface_cells() -> PackedFloat32Array:
	var wd := _wdef()
	var bs := _surf_biomes()
	var n := MAP_W * MAP_H
	grid = PackedByteArray()
	grid.resize(n)
	grid.fill(FLOOR)
	ceil_h = PackedFloat32Array()
	ceil_h.resize(n)
	ceil_h.fill(SKY_CEIL)
	cave_map = PackedByteArray()
	cave_map.resize(n)
	corr_map = PackedByteArray()
	corr_map.resize(n)
	floor_h = PackedFloat32Array()
	floor_h.resize(n)
	surf_bmap = PackedByteArray()
	surf_bmap.resize(n)
	climb_links.clear()
	feats.clear()
	surf_props.clear()
	surf_caves.clear()
	liquid_lvl.clear()
	var hn := FastNoiseLite.new()
	hn.seed = gen_rng.randi()
	hn.frequency = wd.height_freq
	hn.fractal_octaves = 3
	var ln := FastNoiseLite.new()
	ln.seed = gen_rng.randi()
	ln.frequency = wd.land_freq
	ln.fractal_octaves = 2
	gen_rng.randi()   # лишний бросок: без него у того же сида будет другой мир
	var hp: Vector2 = call("_land_home")   # home_pos, а в мире больших земель — в стороне от середины (07f6c_basins.gd)
	village_cell = Vector2i(clampi(int(hp.x * float(MAP_W)), 14, MAP_W - 15), clampi(int(hp.y * float(MAP_H)), 14, MAP_H - 15))
	tower_cell = Vector2i(-1, -1)
	_hill_prep()
	_coast_prep()   # пляж и океан по краям мира (07f2_coast.gd)
	_zone_cache = []
	_jmap = PackedFloat64Array()
	_land_noise = FastNoiseLite.new()
	_land_noise.seed = gen_rng.randi()
	_land_noise.frequency = wd.land_warp_freq
	var vr := float(wd.village_radius)
	# дом — рядом с home_pos, но там, где вокруг больше суши (не на берегу посреди озёр)
	var b0: SurfaceBiomeDef = bs[0]
	var best_s := -INF
	var home0 := village_cell
	var hm0 := maxi(24, _hill_margin())   # гора целиком помещается на карте
	if _coast_on():
		hm0 = maxi(hm0, int(_coast_band() / CELL) + (int(hill_r) + 4 if hill_r > 0.0 else 16))   # и дом — не на пляже
	if hill_r > 0.0 or _coast_on():
		home0 = Vector2i(clampi(home0.x, hm0, MAP_W - 1 - hm0), clampi(home0.y, hm0, MAP_H - 1 - hm0))
		village_cell = home0
	for cy in range(-36, 37, 4):
		for cx in range(-36, 37, 4):
			var cand := home0 + Vector2i(cx, cy)
			if cand.x < hm0 or cand.y < hm0 or cand.x >= MAP_W - hm0 or cand.y >= MAP_H - hm0:
				continue
			var dry := 0
			for sy in range(-18, 19, 3):
				for sx in range(-18, 19, 3):
					var q := cand + Vector2i(sx, sy)
					var hq := b0.base_height + hn.get_noise_2d(float(q.x), float(q.y)) * b0.hill_height + ln.get_noise_2d(float(q.x), float(q.y)) * wd.land_height
					if hq > wd.water_level + 0.5:
						dry += 1
			var sc := float(dry) - Vector2(cx, cy).length() * 0.08
			if sc > best_s:
				best_s = sc
				village_cell = cand
	# у земли свой биом (_sb_plan) — он и стоит на всей земле; под деревней — биом деревни
	var zbi: Array[int] = []
	_lands()   # прочитать земли здесь: ниже их список берут из потоков
	for lb: SurfaceBiomeDef in _sb_lands:
		zbi.append(maxi(0, bs.find(lb)))
	_jmap = PackedFloat64Array()
	# то же, что _journey_t, но без вызовов внутри цикла (см. _par)
	var j_len := maxf(1.0, _land_radius() - hill_r)
	var j_warp := wd.land_warp
	var j_noise := _land_noise
	var jparts := _par(MAP_H, func(y0: int, y1: int) -> PackedFloat64Array:
		var o := PackedFloat64Array()
		o.resize((y1 - y0) * MAP_W)
		var i := 0
		for y in range(y0, y1):
			for x in MAP_W:
				var t := maxf(0.0, Vector2(Vector2i(x, y) - village_cell).length() - hill_r) / j_len
				if t > 0.12:
					t += j_noise.get_noise_2d(float(x), float(y)) * j_warp
				o[i] = clampf(t, 0.0, 1.0)
				i += 1
		return o)
	for jp: PackedFloat64Array in jparts:
		_jmap.append_array(jp)
	if not zbi.is_empty():
		var vc0 := Vector2(village_cell)
		var z_from := _of(_lands(), "from")
		var z_bi := PackedInt32Array(zbi)
		surf_bmap = _join_b(_par(MAP_H, func(y0: int, y1: int) -> PackedByteArray:
			var o := PackedByteArray()
			o.resize((y1 - y0) * MAP_W)
			var i := 0
			for y in range(y0, y1):
				for x in MAP_W:
					if Vector2(x, y).distance_to(vc0) > vr + 3.0:
						var t := _jmap[y * MAP_W + x]   # как _land_index
						var zi := 0
						for z in z_from.size():
							if t >= z_from[z]:
								zi = z
						o[i] = z_bi[zi]
					i += 1
			return o))
	Loading.step("climate")
	_climate_paint()   # пустыня, снега… пятнами поверх земель (12b2_climate.gd)
	_coast_paint()
	# высоты клеток
	Loading.step("heights")
	var b_base := _of(bs, "base_height")
	var b_hill := _of(bs, "hill_height")
	for bi in b_hill.size():
		b_hill[bi] *= wd.biome_hills
	var b_terr := _of(bs, "terrace")
	var b_dune := _of(bs, "dune_height")
	var land_h := wd.land_height
	var vil_h := wd.village_height
	var e_rise := wd.edge_rise
	var e_wide := wd.edge_width
	floor_h = _join_f(_par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		o.resize((y1 - y0) * MAP_W)
		var i := 0
		var vcf := Vector2(village_cell)
		for y in range(y0, y1):
			for x in MAP_W:
				var b := surf_bmap[y * MAP_W + x]
				var h := b_base[b] + hn.get_noise_2d(float(x), float(y)) * b_hill[b] + ln.get_noise_2d(float(x), float(y)) * land_h
				var terr := b_terr[b]
				if terr > 0.5:
					h = floorf(h / terr) * terr
				var dv := Vector2(x, y).distance_to(vcf)
				if dv < vr:
					h = vil_h
				elif dv < vr + 5.0:
					h = lerpf(vil_h, h, (dv - vr) / 5.0)
				var edge := mini(mini(x, y), mini(MAP_W - 1 - x, MAP_H - 1 - y))
				if e_rise > 0.0 and edge < e_wide:
					h += e_rise * pow(1.0 - float(edge) / float(e_wide), 2.0)
				o[i] = h
				i += 1
		return o))
	# перепад между соседями не больше max_step: вершины срезаются
	var msb := PackedFloat32Array()
	msb.resize(bs.size())
	for bi2 in bs.size():
		msb[bi2] = maxf(wd.max_step, (bs[bi2] as SurfaceBiomeDef).max_step)
	# перепад соседей не больше max_step: опускаем вершины; после опускания проверяем только соседей (очередь)
	var fhl := floor_h
	var bml := surf_bmap
	var qn := PackedInt32Array()
	qn.resize(n)
	for i in n:
		qn[i] = i
	var inq := PackedByteArray()
	inq.resize(n)
	inq.fill(1)
	var head := 0
	while head < qn.size() and head < n * 24:
		var i := qn[head]
		head += 1
		if head & 16383 == 0:
			Loading.tick()
		inq[i] = 0
		var x := i % MAP_W
		var lo := INF
		if x > 0: lo = minf(lo, fhl[i - 1])
		if x < MAP_W - 1: lo = minf(lo, fhl[i + 1])
		if i >= MAP_W: lo = minf(lo, fhl[i - MAP_W])
		if i < n - MAP_W: lo = minf(lo, fhl[i + MAP_W])
		var ms := msb[bml[i]]
		if fhl[i] > lo + ms + 0.01:
			fhl[i] = lo + ms
			for nb: int in [i - 1, i + 1, i - MAP_W, i + MAP_W]:
				if nb >= 0 and nb < n and inq[nb] == 0 and (nb / MAP_W == i / MAP_W or nb % MAP_W == x):
					inq[nb] = 1
					qn.append(nb)
	floor_h = fhl
	# горы и скальные места (по клеткам): горы поднимают землю, в обоих местах склоны потом станут уступами
	var rock := PackedFloat32Array()
	rock.resize(n)
	var open := _surf_open_map()   # просторные луга и проходы: 1 — скалы как есть, 0 — их нет
	if wd.mountains or wd.cliffs:
		var mn := FastNoiseLite.new()
		mn.seed = gen_rng.randi()
		mn.frequency = wd.mountain_freq
		mn.fractal_octaves = 3
		mn.fractal_type = FastNoiseLite.FRACTAL_RIDGED   # хребты, а не купола
		var gn := FastNoiseLite.new()   # разрывы хребтов: проходы между горами, чтобы ни один край не был отрезан
		gn.seed = gen_rng.randi()
		gn.frequency = wd.mountain_freq * 2.5
		var cn := FastNoiseLite.new()
		cn.seed = gen_rng.randi()
		cn.frequency = wd.cliff_freq
		cn.fractal_octaves = 2
		# пороги по долям карты: шум -1..1 примерно равномерен в середине
		var m_thr := 0.75 - wd.mountain_amount * 2.0
		var c_thr := 0.35 - wd.cliff_amount * 1.0
		var ledge := wd.cliff_height * wd.mountain_ledge
		var cmul := _climate_cliffs()   # у биома может быть меньше скал (cliffs_mul); пусто — везде как в мире
		var free_r := wd.cliff_free_radius
		var sea0: float = wd.beach_width * get("_coast_k")   # 07f2_coast.gd
		var sea1: float = wd.beach_blend * get("_coast_k")
		var mounts := wd.mountains
		var cliffs := wd.cliffs
		var solid := wd.mountain_solid
		var m_high := wd.mountain_height
		var mparts := _par(MAP_H, func(y0: int, y1: int) -> Array:
			var fo := fhl.slice(y0 * MAP_W, y1 * MAP_W)
			var ro := PackedFloat32Array()
			ro.resize(fo.size())
			var vcf := Vector2(village_cell)
			for y in range(y0, y1):
				for x in MAP_W:
					var i := y * MAP_W + x
					var fade := clampf((Vector2(x, y).distance_to(vcf) - free_r) / 10.0, 0.0, 1.0)
					if not cmul.is_empty():
						fade *= cmul[i]
					if not coast_s.is_empty():
						fade *= smoothstep(0.0, 1.0, (coast_s[i] - sea0) / sea1)   # к пляжу горы и скалы сходят на нет
					if fade <= 0.0:
						continue
					var r := 0.0
					if not open.is_empty():
						fade *= open[i]
						if fade <= 0.0:
							continue
					if mounts:
						var mv := (mn.get_noise_2d(float(x), float(y)) - m_thr) / 0.2 * clampf((gn.get_noise_2d(float(x), float(y)) + solid) / 0.2, 0.0, 1.0)
						if mv > 0.0:
							var m := clampf(mv, 0.0, 1.0)
							var rise := m_high * m * m * (3.0 - 2.0 * m) * fade
							fo[i - y0 * MAP_W] += rise
							# горы: уступы вдвое выше. Среди дюн камень начинается, только когда гора уже выше уступа:
							# иначе у подножия вместо стены выходит яма в песке
							if rise > ledge or b_dune[bml[i]] <= 0.0:
								r = 2.0
					if cliffs and r < 1.0 and b_dune[bml[i]] <= 0.0:   # мелких обрывов среди дюн нет
						r = maxf(r, clampf((cn.get_noise_2d(float(x), float(y)) - c_thr) / 0.08, 0.0, 1.0))
					ro[i - y0 * MAP_W] = r * fade if r < 1.5 else 1.0 + fade
			return [fo, ro])
		fhl = PackedFloat32Array()
		rock = PackedFloat32Array()
		for mp: Array in mparts:
			fhl.append_array(mp[0])
			rock.append_array(mp[1])
		floor_h = fhl
	rock = _fable_shape(rock)   # поляны, высокие горы, крупные холмы (07f6_fable.gd)
	_coast_lower()   # берег и дно океана
	return rock

# вторая половина: карта высот 0.5 м — плавное увеличение (кубическое) + рябь
func _gen_surface_hm(rock: PackedFloat32Array) -> void:
	var wd := _wdef()
	var n := MAP_W * MAP_H
	var vr := float(wd.village_radius)
	Loading.step("dunes")
	var k := int(round(CELL / HM_RES))
	surf_hn = MAP_W * k
	var img := Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RF, floor_h.to_byte_array())
	img.resize(surf_hn, surf_hn, Image.INTERPOLATE_CUBIC)
	surf_hm = img.get_data().to_float32_array()
	var dn := FastNoiseLite.new()
	dn.seed = gen_rng.randi()
	dn.frequency = wd.detail_freq
	dn.fractal_octaves = 2
	var dimg := dn.get_image(surf_hn, surf_hn)
	var dd := dimg.get_data()
	var amp := wd.detail_height
	var hml := surf_hm
	surf_hm = PackedFloat32Array()
	var k2 := 2.0 * amp / 255.0
	# и уступы: в скальных местах высота ступенями по cliff_height — между ступенями отвесная стена
	var wl2 := wd.water_level + 0.5
	var on := FastNoiseLite.new()   # сдвиг уступов: края стен неровные, а не по линиям высоты
	on.seed = gen_rng.randi()
	on.frequency = 0.06
	var ny := surf_hn / k
	var dunes := _dunes_prep(rock)
	var sandy := PackedByteArray()   # не 255 — клетка среди дюн
	if not dunes.is_empty():
		sandy = dunes["own"]
	_plat_trim()
	var led_p := wd.peak_ledge
	var led_c := wd.cliff_height
	var led_m := wd.mountain_ledge
	surf_hm = _join_f(_par(ny, func(y0: int, y1: int) -> PackedFloat32Array:
		var o0 := y0 * k * surf_hn
		var o := hml.slice(o0, y1 * k * surf_hn)
		for q in o.size():
			o[q] += float(dd[o0 + q]) * k2 - amp
		if not coast_s.is_empty():
			_coast_smooth(o, hml, y0, y1, k)   # на пляже ряби нет
		if not dunes.is_empty():
			_dunes_add(dunes, o, hml, y0, y1, k)   # до уступов: скала из песка встаёт как обычно
		_plat_lift(o, y0, y1, k)   # стены высоких плато (07f6c_basins.gd)
		var cx := -1
		var cy := y0
		for ci in range(y0 * MAP_W, y1 * MAP_W):
			cx += 1
			if cx == MAP_W:
				cx = 0
				cy += 1
			var r := rock[ci]
			# среди дюн край скалы плавный: на голом песке ступенька шириной в клетку выглядит вырезанной
			var soft := not sandy.is_empty() and sandy[ci] != 255
			var r1 := r
			var r2 := r
			var r3 := r
			if soft:
				var right := 1 if cx < MAP_W - 1 else 0
				var down := MAP_W if cy < MAP_H - 1 else 0
				r1 = minf(rock[ci + right], 1.0)
				r2 = minf(rock[ci + down], 1.0)
				r3 = minf(rock[ci + right + down], 1.0)
			if r <= 0.0 and r1 + r2 + r3 <= 0.0 or r > 7.0:   # больше 7 — стена плато, она уже готова
				continue
			var tier := led_p if r > 3.0 else led_c * (led_m if r > 1.0 else 1.0)
			r = minf(r, 1.0)
			for jj in k:
				var row := (cy * k + jj) * surf_hn + cx * k - o0
				for ii in k:
					var q := row + ii
					var h := o[q]
					if h < wl2 + tier:
						continue
					var off := (on.get_noise_2d(float(cx * k + ii), float(cy * k + jj)) + 1.0) * 0.5 * tier
					var base := floorf((h + off) / tier) * tier - off
					var t := base + (h - base) * 0.04   # уступы почти ровные: меньше граней, стены чётче
					o[q] = lerpf(h, t, r if not soft else lerpf(lerpf(r, r1, float(ii) / k), lerpf(r2, r3, float(ii) / k), float(jj) / k))
		return o))
	hml = PackedFloat32Array()
	# площадь деревни — ровная
	var vc := Vector2(village_cell) * CELL + Vector2(CELL, CELL) * 0.5
	var vrm := vr * CELL
	if valley.z > 0.0:
		vrm = 0.1   # в кратере площадь уже врезана в склон (07f6b_valley.gd)
	var j0 := maxi(0, int((vc.y - vrm) / HM_RES))
	var j1 := mini(surf_hn - 1, int((vc.y + vrm) / HM_RES))
	for j in range(j0, j1 + 1):
		for i in range(maxi(0, int((vc.x - vrm) / HM_RES)), mini(surf_hn - 1, int((vc.x + vrm) / HM_RES)) + 1):
			var p := Vector2(float(i) * HM_RES, float(j) * HM_RES)
			var t := clampf((p.distance_to(vc) - vrm * 0.75) / (vrm * 0.25), 0.0, 1.0)
			surf_hm[j * surf_hn + i] = lerpf(wd.village_height if valley.z <= 0.0 else valley_home, surf_hm[j * surf_hn + i], t)
	_bsn_round_hm(k)
	_mount_roads_make(floor_h, rock)   # подъёмы на горы (07h_mountain_roads.gd)
	_fable_link()   # перешейки между отрезанными кусками суши (07f6_fable.gd)
	_hill_raise()   # гора под деревней и берег у края карты (world «Деревня на горе»)
	# высота клетки — как у земли в её центре; ниже воды — озеро
	var k2h := k / 2
	floor_h = _join_f(_par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		o.resize((y1 - y0) * MAP_W)
		var i := 0
		for y in range(y0, y1):
			for x in MAP_W:
				o[i] = surf_hm[(y * k + k2h) * surf_hn + x * k + k2h]   # = _surf_raw середины клетки: там как раз точка карты
				i += 1
		return o))
	_plat_shelves()
	var wet := wd.water_level - 0.1
	for i in n:
		if floor_h[i] < wet:
			pool_map[i] = 1
			liquid_lvl[Vector2i(i % MAP_W, i / MAP_W)] = wd.water_level
	start_cell = village_cell
	feats.append({"kind": "hall", "center": village_cell, "rect": Rect2i(village_cell - Vector2i(3, 3), Vector2i(7, 7)), "dist": 0})

# ───── ПРОСТОР (world.tres): луга без скал, проходы сквозь горы, старт в поле ─────
var wild_cell := Vector2i(-1, -1)   # пригорок, где появляется новый герой (−1 — старт в деревне)
var wild_dir := Vector2(0, -1)      # куда он смотрит
var wild_now := false               # герой в этом мире впервые: ставит _hero_load, снимает _world_begin

# Множитель скал по клеткам: 0 — луг или проход, 1 — скалы как есть. Пусто — обе настройки выключены.
# Свои зёрна (не gen_rng): с выключенными настройками мир остаётся ровно прежним.
func _surf_open_map() -> PackedFloat32Array:
	var wd := _wdef()
	var out := PackedFloat32Array()
	if wd.open_land <= 0.0 and wd.rock_passes <= 0.0:
		return out
	var n := MAP_W * MAP_H
	out.resize(n)
	out.fill(1.0)
	var sd := hash("open") + int(surf_loc.get("seed", 1))
	if wd.open_land > 0.0:
		var on := FastNoiseLite.new()
		on.seed = sd
		on.frequency = wd.open_land_freq
		on.fractal_octaves = 2
		var v := _noise_map(on)
		var sorted := v.duplicate()
		sorted.sort()
		var thr := sorted[clampi(int(wd.open_land * float(n)), 0, n - 1)]   # по рангу: доля честная
		for i in n:
			out[i] = smoothstep(thr - 0.03, thr + 0.07, v[i])
	if wd.rock_passes > 0.0:
		# проход идёт там, где плавный шум меняет знак: это длинные непрерывные линии, они пересекают хребты насквозь.
		# Расстояние до линии ≈ |шум| / крутизна шума, поэтому ширина прохода везде одна
		var pn := FastNoiseLite.new()
		pn.seed = sd + 77
		pn.frequency = 0.5 / wd.rock_passes_every
		pn.fractal_type = FastNoiseLite.FRACTAL_NONE
		var half := wd.rock_passes * 0.5
		out = _join_f(_par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
			var o := out.slice(y0 * MAP_W, y1 * MAP_W)
			var fx := -1.0
			var fy := float(y0)
			for i in o.size():
				fx += 1.0
				if fx == float(MAP_W):
					fx = 0.0
					fy += 1.0
				if o[i] <= 0.0:
					continue
				var v0 := pn.get_noise_2d(fx, fy)
				var g := Vector2(pn.get_noise_2d(fx + 1.0, fy) - v0, pn.get_noise_2d(fx, fy + 1.0) - v0).length()
				o[i] *= smoothstep(half, half + 2.5, absf(v0) / maxf(g, 0.0005))
			return o))
	return out

# шум по всем клеткам карты
func _noise_map(fn: FastNoiseLite) -> PackedFloat32Array:
	return _join_f(_par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		o.resize((y1 - y0) * MAP_W)
		for i in o.size():
			o[i] = fn.get_noise_2d(float(i % MAP_W), float(y0 + i / MAP_W))
		return o))

# Где начать: сухой ровный пригорок без дорог и построек на расстоянии wild_start_dist от деревни.
# Из подходящих — самый высокий над округой: с него видно, куда пойти.
func _surf_wild_cell() -> Vector2i:
	if valley.z > 0.0:
		return _valley_start()
	var wd := _wdef()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("wild") + int(surf_loc.get("seed", 1))
	var field := Vector3.ZERO   # большое поле у старта (07f6_fable.gd): начинать на нём и лицом к его середине
	if wd.start_field_r > 0.0 and not glades.is_empty():
		field = glades[0]
	var mid := Vector2(field.x, field.y)
	var best := Vector2i(-1, -1)
	var bs := -INF
	for t in 600:
		var a := rng.randf() * TAU
		var c := village_cell + Vector2i((Vector2(cos(a), sin(a)) * (hill_r + float(wd.wild_start_dist) * rng.randf_range(0.8, 1.25))).round())
		if c.x < 6 or c.y < 6 or c.x >= MAP_W - 6 or c.y >= MAP_H - 6 or not _reach(c) or not _surf_free3(c, 0.8):
			continue
		if not _surf_far(c, _busy_cells(), 13.0):
			continue
		var cave_near := false
		for cv: Dictionary in surf_caves:
			if Vector2(c - (cv["cell"] as Vector2i)).length() < 12.0:
				cave_near = true
		if cave_near:
			continue
		var s := 0.0
		for k in 16:
			s += _wild_sight(c, TAU * float(k) / 16.0)
		if Vector2(c).distance_to(mid) < field.z and _meadow_at(c) > 0.9:
			s += 1000.0
		if s > bs:
			bs = s
			best = c
	if best.x < 0:
		return best
	# лицом в самую открытую сторону
	var bd := -INF
	for k in 24:
		var ang := TAU * float(k) / 24.0
		var v := _wild_sight(best, ang) + 0.5 * (_wild_sight(best, ang + 0.26) + _wild_sight(best, ang - 0.26))
		if Vector2(best).distance_to(mid) < field.z:
			v += 60.0 * Vector2(cos(ang), sin(ang)).dot((mid - Vector2(best)).normalized())
		if v > bd:
			bd = v
			wild_dir = Vector2(cos(ang), sin(ang))
	_wild_clear(best)
	return best

# здесь не вырастет дерево и не ляжет камень
func _wild_clear(c: Vector2i) -> void:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var q := c + Vector2i(dx, dy)
			if not surf_props.has(q):
				surf_props[q] = "start"

# герой просыпается на дне долины (07f6b_valley.gd)
func _valley_start() -> Vector2i:
	return Vector2i(-1, -1)

# здесь простор: камню не лежать → 07f6b_valley.gd
func _valley_tidy(_c: Vector2i) -> bool:
	return false

# сколько клеток видно от c в сторону ang, пока землю не закроет подъём (до 60)
func _wild_sight(c: Vector2i, ang: float) -> float:
	var d := Vector2(cos(ang), sin(ang))
	var eye := _fh(c) + 2.0
	for k in range(3, 60, 3):
		var q := c + Vector2i((d * float(k)).round())
		if q.x < 1 or q.y < 1 or q.x >= MAP_W - 1 or q.y >= MAP_H - 1:
			return float(k) * 0.5   # край карты — не то, на что хочется смотреть
		if _fh(q) > eye:
			return float(k)
	return 60.0

# ───── ДЕРЕВНЯ НА ГОРЕ (world «Деревня на горе», галочка hill_village) ─────
# Гора ставится поверх готового рельефа: плоская вершина, склон уступами, вокруг него — дорога вниз.
# hill_r — радиус подножия в клетках; 0 — горы нет, и всё ниже (и уровни земель, и дороги) считается как раньше.
const HILL_SEA_DEEP := 3.0   # глубина моря у края карты, м
var hill_r := 0.0
var hill_y := 0.0                        # высота вершины, м
var hill_dir := Vector2(0, -1)           # куда открывается вид — к середине карты
var hill_look := Vector2i.ZERO           # клетка на краю вершины, где появляется герой
var hill_path := PackedVector2Array()    # дорога от площади до подножия, точки через ~5 м
var _hill_k := -1.0                      # насколько камера «наверху», 0..1 (для дымки)

func _hill_top() -> float:
	var wd := _wdef()
	return float(maxi(wd.hill_top, maxi(11, wd.village_radius + 5)))   # мельница и дома — целиком на вершине

func _hill_prep() -> void:
	var wd := _wdef()
	hill_r = 0.0
	hill_path = PackedVector2Array()
	_hill_k = -1.0
	if not wd.hill_village or _nature():
		return
	var r := _hill_top() + float(wd.hill_slope)
	if (r + 4.0) * 2.0 >= float(mini(MAP_W, MAP_H)) * 0.8:
		push_warning("Деревня на горе: гора не помещается на карте — уменьши hill_top или hill_slope")
		return
	hill_r = r

func _hill_margin() -> int:
	return int(hill_r) + 4 + (_wdef().hill_coast if _wdef().hill_sea else 0) if hill_r > 0.0 else 0

func _on_hill(c: Vector2i) -> bool:
	return hill_r > 0.0 and Vector2(c).distance_to(Vector2(village_cell)) < hill_r + 1.5

# клетка в секторе вида (±50° от взгляда с края вершины), пока ещё на горе
func _hill_view_cell(c: Vector2i) -> bool:
	if not _on_hill(c):
		return false
	var d := Vector2(c - hill_look)
	return d.length() < 4.0 or absf(d.angle_to(hill_dir)) < deg_to_rad(50.0)

func _hill_raise() -> void:
	if hill_r <= 0.0:
		return
	var wd := _wdef()
	var sd := hash("hill") + int(surf_loc.get("seed", 1))   # не трогает gen_rng
	if wd.hill_sea and not _coast_on():
		_hill_coast_make(sd)
	var vc := (Vector2(village_cell) + Vector2(0.5, 0.5)) * CELL
	hill_y = wd.village_height + wd.hill_height
	var topm := _hill_top() * CELL
	var rm := hill_r * CELL
	var vd := Vector2(MAP_W, MAP_H) * 0.5 - Vector2(village_cell)
	hill_dir = vd.normalized() if vd.length() > 16.0 else Vector2(0, -1)
	hill_look = village_cell + Vector2i((hill_dir * (_hill_top() - 0.9)).round())
	# дорога уходит с площади на юг, юго-восток или юго-запад (там нет домов) — что дальше от вида
	var a0 := PI * 0.5
	var best := -INF
	for deg: float in [90.0, 45.0, 135.0]:
		var sc := absf(angle_difference(deg_to_rad(deg), hill_dir.angle())) + (0.3 if deg == 90.0 else 0.0)
		if sc > best:
			best = sc
			a0 = deg_to_rad(deg)
	# в какую сторону огибать гору: чтобы подножие вышло на сухое место и ближе к той стороне, куда вид
	var w := wd.hill_path_width
	var side := 1.0
	var foot := Vector2.ZERO
	var fh := 0.0
	best = -INF
	for s: float in [1.0, -1.0]:
		var a1 := a0 + s * wd.hill_path_turns * TAU
		var f := vc + Vector2.from_angle(a1) * (rm + 6.0) + Vector2.from_angle(a1 + s * PI * 0.5) * 6.0
		var h := _surf_raw(f.x, f.y)
		var sc := (0.0 if h > wd.water_level + 0.8 else -10.0) - absf(angle_difference(a1, hill_dir.angle()))
		if sc > best:
			best = sc
			side = s
			foot = f
			fh = maxf(h, wd.water_level + 1.0)
	# линия дороги (x, высота, z): площадь → край вершины → вокруг склона → подножие
	var ln := PackedVector3Array()
	var st := vc + Vector2(0, 3.0 * CELL)
	ln.append(Vector3(st.x, hill_y, st.y))
	var rim := vc + Vector2.from_angle(a0) * (topm - w * 1.6)
	ln.append(Vector3(rim.x, hill_y, rim.y))
	var n := maxi(8, int(wd.hill_path_turns * TAU * (topm + rm) * 0.5 / 5.0))
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		var p := vc + Vector2.from_angle(a0 + side * wd.hill_path_turns * TAU * t) * lerpf(topm - w * 0.5, rm, t)
		ln.append(Vector3(p.x, lerpf(hill_y, fh, t), p.y))
	ln.append(Vector3(foot.x, fh, foot.y))
	for it in 2:   # скруглить углы
		var nl := PackedVector3Array([ln[0]])
		for i in ln.size() - 1:
			nl.append(ln[i].lerp(ln[i + 1], 0.25))
			nl.append(ln[i].lerp(ln[i + 1], 0.75))
		nl.append(ln[ln.size() - 1])
		ln = nl
	hill_path = PackedVector2Array()
	for i in range(0, ln.size(), 3):
		hill_path.append(Vector2(ln[i].x, ln[i].z))
	if hill_path[hill_path.size() - 1].distance_to(foot) > 0.5:
		hill_path.append(foot)
	# на вершине дорога занята: дома, мельница и жители на неё не встают
	for k in ln.size() - 1:
		var pc := Vector2i(int(ln[k].x / CELL), int(ln[k].z / CELL))
		if ln[k].y > hill_y - 1.0 and Vector2(pc).distance_to(Vector2(village_cell)) > 4.0:
			surf_props[pc] = "path"
	# сама гора
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.frequency = 0.05
	nz.fractal_octaves = 2
	var on := FastNoiseLite.new()
	on.seed = sd + 1
	on.frequency = 0.06
	var tier := wd.hill_ledge
	var i0 := maxi(0, int((vc.x - rm) / HM_RES))
	var i1 := mini(surf_hn - 1, int((vc.x + rm) / HM_RES) + 1)
	var j0 := maxi(0, int((vc.y - rm) / HM_RES))
	var j1 := mini(surf_hn - 1, int((vc.y + rm) / HM_RES) + 1)
	var hml := surf_hm
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var p := Vector2(float(i), float(j)) * HM_RES
			var d := p.distance_to(vc)
			if d >= rm:
				continue
			var q := j * surf_hn + i
			if d <= topm:
				hml[q] = hill_y
				continue
			# со стороны вида край вершины ровный и сразу обрывается — под ногами видна даль, а не склон
			var front := smoothstep(deg_to_rad(75.0), deg_to_rad(40.0), absf((p - vc).angle_to(hill_dir)))
			var wob := clampf(nz.get_noise_2dv(p) + 0.5, 0.0, 1.0) * (rm - topm) * 0.15 * (1.0 - front)
			var u := pow(clampf((d - topm - wob) / (rm - topm - wob), 0.0, 1.0), lerpf(1.0, 0.5, front))
			var h := lerpf(hill_y, hml[q], u)
			if tier > 0.0 and u > 0.0:
				var off := (on.get_noise_2dv(p) + 1.0) * 0.5 * tier
				var base := floorf((h + off) / tier) * tier - off
				h = lerpf(base + (h - base) * 0.04, hml[q], smoothstep(0.85, 1.0, u))
			hml[q] = h
	# дорога врезается в склон: поперёк ровная, к краям сходится с уступами
	var edge := 1.5
	var rs := int(ceil((w * 0.5 + edge) / HM_RES))
	var src := hml.duplicate()
	var ws := {}
	for k in ln.size() - 1:
		var cnt := maxi(1, int(ln[k].distance_to(ln[k + 1]) / HM_RES))
		for m in cnt:
			var pt := ln[k].lerp(ln[k + 1], float(m) / float(cnt))
			var ci := int(pt.x / HM_RES + 0.5)
			var cj := int(pt.z / HM_RES + 0.5)
			for dj in range(-rs, rs + 1):
				for di in range(-rs, rs + 1):
					var ii := ci + di
					var jj := cj + dj
					if ii < 0 or jj < 0 or ii >= surf_hn or jj >= surf_hn:
						continue
					var d := Vector2(float(ii) * HM_RES - pt.x, float(jj) * HM_RES - pt.z).length()
					if d > w * 0.5 + edge:
						continue
					var q := jj * surf_hn + ii
					# ближайшая точка дороги решает высоту (на внутренней стороне поворота их несколько)
					if d < float(ws.get(q, INF)):
						ws[q] = d
						hml[q] = lerpf(pt.y, src[q], smoothstep(0.0, 1.0, (d - w * 0.5) / edge))
	surf_hm = hml

func _hill_npc_spot() -> Vector2i:
	for r in range(3, int(_hill_top()) - 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := village_cell + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) != r or Vector2(c - start_cell).length() < 3.5 or Vector2(c - village_cell - Vector2i(0, 3)).length() < 3.5:
					continue
				var ok := true
				for oy in range(-1, 2):
					for ox in range(-1, 2):
						if surf_props.has(c + Vector2i(ox, oy)):
							ok = false
				if ok:
					return c
	return Vector2i(-1, -1)

# у края карты земля плавно уходит под воду — сверху виден берег и море, а не обрезанный край
func _hill_coast_make(sd: int) -> void:
	var wd := _wdef()
	var nz := FastNoiseLite.new()
	nz.seed = sd + 2
	nz.frequency = 0.02
	var wm := float(wd.hill_coast) * CELL
	var deep := wd.water_level - HILL_SEA_DEEP
	var hml := surf_hm
	var lim := int(wm / HM_RES) + 1
	for j in surf_hn:
		var ej := mini(j, surf_hn - 1 - j)
		var i := -1
		while i < surf_hn - 1:
			i += 1
			if ej > lim and i == lim + 1:
				i = surf_hn - 1 - lim   # середина строки далеко от края
			var e := mini(ej, mini(i, surf_hn - 1 - i))
			if e > lim:
				continue
			var ww := wm * (0.65 + 0.35 * clampf(nz.get_noise_2d(float(i) * HM_RES, float(j) * HM_RES) * 2.5, -1.0, 1.0))
			var t := clampf(float(e) * HM_RES / ww, 0.0, 1.0)
			var q := j * surf_hn + i
			hml[q] = lerpf(deep, hml[q], t * t * (3.0 - 2.0 * t))
	surf_hm = hml

# дороги выключены (roads): путь с горы всё равно держим свободным от деревьев и камней
func _hill_path_mark() -> void:
	for k in hill_path.size() - 1:
		for m in 6:
			var p := hill_path[k].lerp(hill_path[k + 1], float(m) / 6.0)
			surf_road[_idx(clampi(int(p.x / CELL), 0, MAP_W - 1), clampi(int(p.y / CELL), 0, MAP_H - 1))] = 1

func _mount_roads_mark() -> void:
	for ml: PackedVector2Array in mount_roads:
		for p: Vector2 in ml:
			surf_road[_idx(clampi(int(p.x / CELL), 0, MAP_W - 1), clampi(int(p.y / CELL), 0, MAP_H - 1))] = 1

# сверху видно далеко: чем выше камера, тем дальше отодвигается дымка; внизу она как обычно.
# Зовётся из _day_tick 5 раз в секунду
# near, far0 — где туман начинается и где закрывает всё, cur0 — как нарастает: у биома своё или общее (12b_world.gd → _sky_look).
# thick — густота: больше 1 — конец тумана подходит ближе
func _hill_fog(e: Environment, near: float, far0: float, cur0: float, thick: float) -> void:
	_fog_own = -1.0
	var far := far0
	var cur := cur0
	if hill_r > 0.0:
		var wd := _wdef()
		var y0 := lerpf(wd.village_height, hill_y, 0.2)
		var y1 := lerpf(wd.village_height, hill_y, 0.8)
		var want := smoothstep(y0, y1, cam.global_position.y)
		_hill_k = want if _hill_k < 0.0 else move_toward(_hill_k, want, 0.08)
		far = lerpf(far0, maxf(far0, wd.hill_view), _hill_k)
		cur = lerpf(cur0, lerpf(3.0, 0.5, wd.hill_haze), _hill_k)
	near = minf(near, far - 1.0)
	if thick > 1.0:
		far = near + maxf(1.0, (far - near) * _fog_full(thick, cur))
	e.fog_depth_begin = near
	e.fog_depth_end = far
	e.fog_depth_curve = cur
	if hill_r <= 0.0:
		call("_valley_air", e)   # 07f6b_valley.gd
	_water_fog(e)
	_horizon_fog(e)

# туман гуще единицы закрывает всё раньше своего конца: на какой доле пути. Обратное к smoothstep(x)^cur × thick = 1
func _fog_full(thick: float, cur: float) -> float:
	var t := pow(thick, -1.0 / maxf(cur, 0.01))
	return 0.5 - sin(asin(1.0 - 2.0 * t) / 3.0)

# низ облаков: над кратером у старта — выше его гребней
func _cloud_low() -> float:
	return maxf(maxf(_wdef().cloud_height, float(call("_valley_over")) + 22.0), 0.0 if (get("plat_b") as PackedByteArray).is_empty() else _wdef().plateau_height + 45.0)

var _fog_own := -1.0      # дымку отодвинул кратер (07f6b_valley.gd): столько метров было без него; землю и деревья рисуем по-прежнему до сюда
var _surf_env: Environment

# Наверху своё окружение (небо, солнце, лёгкая дымка), окружение подземелья (dungeon.tscn) не меняется:
# узлу WorldEnvironment на время подставляется другое Environment.
func _world_env_node() -> WorldEnvironment:
	for ch in get_children():
		if ch is WorldEnvironment:
			return ch
	return null

var _surf_look: Node3D           # экземпляр look_scene (солнце и настройки камеры)
var _surf_cattr: CameraAttributes
var _surf_on := false
var _dg_cattr: CameraAttributes   # что было в пещерах — вернуть при спуске
var _dg_fov := 75.0
var _dg_far := 4000.0

# Солнце идёт по небу каждый кадр, и Godot из-за этого каждый кадр заново собирал свет неба для отражений, хотя само
# небо — плавный цвет без диска и от поворота солнца не меняется. Нет диска — солнце светит, но небо не трогает.
# Диск включили (sun_angle_max в surface_env.tres или угловой размер у Sun) — всё снова как обычно.
func _sky_quiet() -> void:
	var sn: DirectionalLight3D = call("_day_sun")
	if sn == null or _surf_env == null or _surf_env.sky == null:
		return
	var m := _surf_env.sky.sky_material as ProceduralSkyMaterial
	var disc := m == null or m.sun_angle_max > 0.0 or sn.light_angular_distance > 0.0
	sn.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY if disc else DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	if not disc and _surf_env.sky.radiance_size == Sky.RADIANCE_SIZE_256:
		_surf_env.sky.radiance_size = Sky.RADIANCE_SIZE_128   # плавному цвету хватает, на глаз то же самое

func _surface_env(on: bool) -> void:
	var wd := _wdef()
	var we := _world_env_node()
	if on:
		_cv_leave()
		if not _surf_on and we != null:
			_dg_cattr = we.camera_attributes
		if not _surf_on and cam != null:
			_dg_fov = cam.fov
			_dg_far = cam.far
		_surf_on = true
		var look: SurfaceLook = null
		if wd.look_scene == null:
			wd.look_scene = load("res://scenes/surface_look.tscn")
		if wd.look_scene != null:
			if not is_instance_valid(_surf_look):
				_surf_look = wd.look_scene.instantiate()
				# WorldEnvironment сцены не ставим в дерево (их было бы два): берём его ресурсы для нашего
				var lwe := _surf_look.get_node_or_null("WorldEnvironment") as WorldEnvironment
				if lwe != null:
					_surf_env = lwe.environment.duplicate(true) if lwe.environment != null else null   # день и ночь меняют копию
					_surf_cattr = lwe.camera_attributes
					_surf_look.remove_child(lwe)
					lwe.queue_free()
				add_child(_surf_look)
			_surf_look.visible = true
			look = _surf_look as SurfaceLook
		if _surf_env == null:   # в сцене вида нет WorldEnvironment
			_surf_env = (load("res://config/surface_env.tres") as Environment).duplicate(true)
		if we != null:
			we.environment = _surf_env
			we.camera_attributes = _surf_cattr
		if cam != null and look != null:
			cam.fov = look.fov if look.fov > 0.0 else _dg_fov
			cam.far = look.view_distance if look.view_distance > 0.0 else _dg_far
		# солнце из сцены вида; если узел Sun из неё убрали — простое своё
		if look == null or _surf_look.get_node_or_null("Sun") == null:
			if not is_instance_valid(sun):
				sun = DirectionalLight3D.new()
				sun.shadow_enabled = true
				sun.directional_shadow_max_distance = 60.0
				add_child(sun)
			sun.visible = true
			sun.light_energy = 1.3
			sun.light_color = Color(1.0, 0.95, 0.85)
			sun.rotation = Vector3(-deg_to_rad(50.0), deg_to_rad(35.0), 0.0)
		elif is_instance_valid(sun):
			sun.visible = false
		Gfx.environment(_surf_env, _surf_cattr)
		_sky_quiet()
		_player_lights(false)
	else:
		if not _surf_on:
			return
		_surf_on = false
		if we != null:
			we.environment = env
			we.camera_attributes = _dg_cattr
		if cam != null:
			cam.fov = _dg_fov
			cam.far = _dg_far
		if is_instance_valid(sun):
			sun.visible = false
		if is_instance_valid(_surf_look):
			_surf_look.visible = false
		_player_lights(true)

# весь свет на герое (фонарь и любые лампы, добавленные в player.tscn или в модель) — только в пещерах
func _player_lights(on: bool) -> void:
	for root in [player, tp_root]:
		if root != null and is_instance_valid(root):
			for l in (root as Node).find_children("*", "Light3D", true, false):
				(l as Light3D).visible = on

# ───── ВОКСЕЛЬНЫЕ ПОСТРОЙКИ (деревья, дома, входы) ─────
# Все кубики копятся в _lk_* массивах и сдаются одним мешем (_vox_flush).


# ───── ВОКСЕЛЬНЫЕ ПОСТРОЙКИ (деревья, дома, входы, облака) ─────
# Кубики копятся в _lk_* массивах и сдаются одним мешем (_vox_flush). Размер кубика — look_voxel × prop_voxel.

# Для реалистичного вида те же части записываются ещё и списком (RealBuild): каждая коробка — с тем, из чего она (_rl_as),
# а крыши, башни, костры — целиком (_rl_part). _rl_as("-") — дальше кубики в список не идут, _rl_as("") — из чего, решает цвет.
var _rl_parts: Array = []
var _rl_kind := ""

func _rl_as(kind := "") -> void:
	_rl_kind = kind

func _rl_part(part: Array) -> void:
	_rl_parts.append(part)

func _vox_begin() -> void:
	_rl_parts = []
	_rl_kind = ""
	if _lk_mat == null:
		_lk_prepare()
	_lk_v = PackedVector3Array()
	_lk_nm = PackedVector3Array()
	_lk_c = PackedColorArray()
	_lk_i = PackedInt32Array()

func _vox_flush(parent: Node3D = null) -> MeshInstance3D:
	if _lk_v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _lk_v
	arr[Mesh.ARRAY_NORMAL] = _lk_nm
	arr[Mesh.ARRAY_COLOR] = _lk_c
	arr[Mesh.ARRAY_INDEX] = _lk_i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _lk_mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	(parent if parent != null else world_root).add_child(mi)
	if surface and not _rl_parts.is_empty():
		_rl_built(mi, _rl_parts)
	_rl_parts = []
	_lk_v = PackedVector3Array()
	_lk_nm = PackedVector3Array()
	_lk_c = PackedColorArray()
	_lk_i = PackedInt32Array()
	return mi

func _pv() -> float:
	return _lk_vs * float(_wdef().prop_voxel)

# «капля» из кубиков: эллипсоид с центром c и полуосями r (крона, облако, валун). Рисуются только внешние грани.
# root — срезанный низ продолжается вниз ещё на столько метров (корень валуна на склоне)
func _vox_blob(c: Vector3, r: Vector3, col: Color, rng: RandomNumberGenerator, flat_bottom := false, rough := 1.0, root := 0.0) -> void:
	if _rl_kind != "-":
		_rl_parts.append(["blob", c, r, col])
	var s := _pv() * rough
	var nx := int(ceil(r.x / s))
	var ny := int(ceil(r.y / s))
	var nz := int(ceil(r.z / s))
	# маска «внутри» с полосой в один кубик вокруг
	var wx := nx * 2 + 2
	var cut := -ny / 3
	var lo := mini(-ny, cut - int(ceil(root / s))) if root > 0.0 else -ny
	var wy := ny - lo + 2
	var wz := nz * 2 + 2
	var m := PackedByteArray()
	m.resize(wx * wy * wz)
	for iy in range(lo, ny):
		if flat_bottom and iy < cut and root <= 0.0:
			continue
		var vy := (float(maxi(iy, cut) if root > 0.0 else iy) + 0.5) * s / r.y
		for iz in range(-nz, nz):
			var vz := (float(iz) + 0.5) * s / r.z
			for ix in range(-nx, nx):
				var vx := (float(ix) + 0.5) * s / r.x
				if vx * vx + vy * vy + vz * vz <= 1.0:
					m[((iy - lo + 1) * wz + (iz + nz + 1)) * wx + (ix + nx + 1)] = 1
	var sy := wz * wx
	for iy in range(lo, ny):
		for iz in range(-nz, nz):
			for ix in range(-nx, nx):
				var q := ((iy - lo + 1) * wz + (iz + nz + 1)) * wx + (ix + nx + 1)
				if m[q] == 0:
					continue
				var up := m[q + sy] == 0
				var dn := m[q - sy] == 0
				var fz := m[q - wx] == 0
				var bz := m[q + wx] == 0
				var lx := m[q - 1] == 0
				var rx := m[q + 1] == 0
				if not (up or dn or fz or bz or lx or rx):
					continue
				var mn := c + Vector3(ix, iy, iz) * s
				var mx := mn + Vector3(s, s, s)
				var k := _shade(col, ix * 7 + iy, iz * 5 - iy, 3, 0.16)
				var sd := k.darkened(0.08)
				if up:
					var top := k.lightened(0.08)
					_lk_quad(Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3.UP, top, top, top, top)
				if dn:
					var b := k.darkened(0.3)
					_lk_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z), Vector3.DOWN, b, b, b, b)
				if fz:
					_lk_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mn.x, mx.y, mn.z), Vector3.FORWARD, sd, sd, k, k)
				if bz:
					_lk_quad(Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3.BACK, sd, sd, k, k)
				if lx:
					_lk_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mn.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3(mn.x, mx.y, mn.z), Vector3.LEFT, sd, sd, k, k)
				if rx:
					_lk_quad(Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z), Vector3.RIGHT, sd, sd, k, k)

# Деревья и валуны: на биом по PROP_VARIANTS готовых мешей, ставятся копиями (MultiMesh кусками по 32 м) —
# так 2000 деревьев собираются за доли секунды; столкновения — коробки в одном теле.
const PROP_VARIANTS := 6
const ROCK_PLAIN := "res://config/rocks/08_plain.tres"   # форма простых валунов (boulder_chance)
const PROP_ROOT := 1.4    # корень простого валуна, м: на склоне нижний край не висит
const PROP_GROUP := 16   # клеток в куске копий (32 м): невидимые куски отсекаются целиком
var _prop_meshes := {}   # ключ варианта → [ArrayMesh, размер коробки столкновения, её высота центра]

# всё, у чего два вида (кубики и реалистичный): ключ → {make: как собрать меши, sets: [копии по номеру меша: подробный, огрублённый, для самой дали], shape: столкновение}.
# По этому списку 07h_real_look.gd меняет вид на ходу: места и повороты копий не трогаются
var _rl_items := {}

func _rl_item(key: String, make: Callable, title := "") -> Array:
	var meshes: Array = _stone_keep[key] if _stone_keep.has(key) else make.call()
	_rl_items[key] = {"made": meshes, "make": make, "sets": [[], [], []], "shades": [], "shape": null, "title": title}
	return meshes

func _vox_take() -> ArrayMesh:
	if _lk_v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _lk_v
	arr[Mesh.ARRAY_NORMAL] = _lk_nm
	arr[Mesh.ARRAY_COLOR] = _lk_c
	arr[Mesh.ARRAY_INDEX] = _lk_i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _lk_mat)
	_vox_begin()
	return mesh

func _prop_variant(bi: int, k: int, b: SurfaceBiomeDef) -> Array:
	var key := "b%d_%d" % [bi, k]
	if _prop_meshes.has(key):
		return _prop_meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) + int(surf_loc.get("seed", 1))
	var f := float(k) / float(PROP_VARIANTS - 1)
	_vox_begin()
	var w := lerpf(0.7, 1.1, rng.randf())
	var h := lerpf(0.6, 1.2, f)
	var bc := b.cliff_color.lightened(0.12)
	var rad := Vector3(w, h, w * rng.randf_range(0.8, 1.2))
	var bm: ArrayMesh
	var fm: ArrayMesh = null   # для самой дали
	if _rl_rocks_on() and AnimeRock.on() and ResourceLoader.exists(ROCK_PLAIN):
		# форма — своим файлом породы: её крутят на странице «★ Камни», как у остальных камней
		var rd: RockDef = load(ROCK_PLAIN)
		bm = _rock_mesh(rd, "%s#%s" % [ROCK_PLAIN, key], b)
		if bm != null:
			var ab := bm.get_aabb()
			var made := [bm, Vector3(ab.size.x * 0.8, ab.size.y, ab.size.z * 0.8), ab.get_center().y, null]
			_prop_meshes[key] = made
			return made
	if _rl_rocks_on():
		bm = _rl_boulder(rad, bc, b.grass_color, PROP_ROOT)
	else:
		_vox_blob(Vector3(0, h * 0.4, 0), rad, bc, rng, true, 1.0, PROP_ROOT)
		bm = _vox_take()
		if _wdef().far_rough:
			_vox_blob(Vector3(0, h * 0.4, 0), rad, bc, rng, true, 2.0, PROP_ROOT)
			fm = _vox_take()
	var res := [bm, Vector3(w * 1.6, h * 1.2 + PROP_ROOT, w * 1.6), h * 0.4 - PROP_ROOT * 0.5, fm]
	_prop_meshes[key] = res
	return res

# клетка у дороги, у входа в пещеру или в деревне — дерево туда не ставим
func _prop_blocked(c: Vector2i) -> bool:
	if link_way.has(c):
		return true   # перешеек — единственная сухая дорога, его не загораживать
	if _hill_view_cell(c):
		return true   # перед местом, откуда открывается вид, — ни деревьев, ни камней
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			if n.x >= 0 and n.y >= 0 and n.x < MAP_W and n.y < MAP_H and surf_road.size() == MAP_W * MAP_H and surf_road[_idx(n.x, n.y)] == 1:
				return true
	for cv: Dictionary in surf_caves:
		var fr: Vector2i = cv["front"]
		if Vector2(c).distance_to(Vector2(fr)) < 3.5:
			return true
		if Vector2(c).distance_to(Vector2(fr + (fr - (cv["cell"] as Vector2i)) * 4)) < 3.5:
			return true   # и дальше перед входом: деревья его не заслоняют
	for vz: Dictionary in surf_villages:
		if Vector2(c).distance_to(Vector2(vz["cell"] as Vector2i)) < 11.0:
			return true
	if tower_cell.x >= 0 and Vector2(c).distance_to(Vector2(tower_cell)) < 8.0:
		return true
	return false

# обрыв рядом с подошвой радиуса r: ближе edge_gap м от её края земля уходит вниз стеной (world.tres → «У обрывов»).
# Считаем только обрыв вниз: под скалой стоять можно
const EDGE_STEEP := 1.3   # падение на метре пути, с которого склон — уже стена (около 52°)
var _edge_ghosts: Array[Vector2i] = []   # клетки, где у обрыва ничего не выросло

func _edge_near(p: Vector3, r: float) -> bool:
	var wd := _wdef()
	if wd.edge_gap <= 0.0:
		return false
	var h := _surf_raw(p.x, p.z)
	for k in 16:
		var v := Vector2.from_angle(TAU * float(k) / 16.0)
		var t := 0.0
		while t <= r + wd.edge_gap:
			var h0 := _surf_raw(p.x + v.x * t, p.z + v.y * t)
			var h1 := _surf_raw(p.x + v.x * (t + 1.0), p.z + v.y * (t + 1.0))
			if h0 - h1 > EDGE_STEEP and h - minf(h1, _surf_raw(p.x + v.x * (t + 2.0), p.z + v.y * (t + 2.0))) > wd.edge_drop:
				return true
			t += 0.5
	return false

# у обрыва не ставим, но место держим занятым до конца постройки: иначе всё остальное в мире переехало бы
func _edge_skip(c: Vector2i, sp: int, mid: String, around: String) -> void:
	for dy in range(-sp, sp + 1):
		for dx in range(-sp, sp + 1):
			if not surf_props.has(c + Vector2i(dx, dy)):
				_edge_ghosts.append(c + Vector2i(dx, dy))
	_prop_spread(c, sp, mid, around)

func _edge_free() -> void:
	for c in _edge_ghosts:
		if String(surf_props.get(c, "")) in ["tree", "under_tree", "rock", "near_rock"]:
			surf_props.erase(c)
	_edge_ghosts.clear()

# ближайшая к c клетка не у обрыва (сама c, если всё хорошо; (-1, -1) — рядом такой нет)
func _edge_aside(c: Vector2i, r: float) -> Vector2i:
	if not _edge_near(_cc(c), r):
		return c
	var best := Vector2i(-1, -1)
	var bd := INF
	for dy in range(-10, 11):
		for dx in range(-10, 11):
			var q := c + Vector2i(dx, dy)
			var dist := Vector2(dx, dy).length() + absf(_fh(q) - _fh(c)) if _inb(q.x, q.y) else INF   # метр вниз — как клетка вбок: вершина остаётся вершиной
			if dist < bd and _surf_free3(q, 1.0) and _reach(q) == _reach(c) and not _edge_near(_cc(q), r):
				bd = dist
				best = q
	return best

# камни, что лежат в траве: чтобы пульт мог разложить их заново (_stones_again в 07g2_slope_rocks.gd)
var _stone_at: Array = []             # [порода или "" у простого валуна, номер биома, место]
var _stone_kids: Array[Node] = []     # их узлы
var _stone_cells: Array[Vector2i] = []
var _boulder_kids: Array[Node] = []   # то же у простых валунов: их перекладываем, только если просили их
var _boulder_seed := 0
var _stone_keep := {}                 # готовые сетки: раскладываем заново, а лепить их незачем
var _stone_feet := {}                 # "порода#вариант" → [подошва, глубина корня, ширина]

var _stones_root: Node3D = null       # не пусто — раскладываем на ходу, по кусочку за кадр
var _stones_us := 0

# передышка между рядами клеток, чтобы игра не замирала; true — мир уже другой, бросаем
func _stones_rest() -> bool:
	if Time.get_ticks_usec() - _stones_us > 25000:
		await get_tree().process_frame
		_stones_us = Time.get_ticks_usec()
	return world_root != _stones_root

func _stones_note(kids0: int) -> void:
	_stone_kids.assign(world_root.get_children().slice(kids0))
	_stone_cells.clear()
	var lie := {}
	for s: Array in _stone_at:
		if s[0] == "":
			lie[_cell_of(s[2])] = true
	for c: Vector2i in surf_props:
		if surf_props[c] is String and String(surf_props[c]) in ["rock", "near_rock"] and not lie.has(c):
			_stone_cells.append(c)

func _surf_props(again := false) -> void:
	var rng := RandomNumberGenerator.new()
	if not again:
		_prop_meshes.clear()
		_boulder_seed = gen_rng.randi()
	rng.seed = _boulder_seed
	var vr := maxi(_wdef().village_radius + 3, 11)   # дома стоят до ~9 клеток от колодца
	var wl := _wdef().water_level
	var buckets := {}   # "вариант|кусок" → [вариант, Array[Transform3D]]
	var body := StaticBody3D.new()
	body.collision_layer = 1 | ROCK_LAYER
	body.set_meta("climb", true)
	var shapes := {}
	var sbs := _surf_biomes()
	var any := sbs.any(func(q: SurfaceBiomeDef) -> bool: return q.boulder_chance > 0.0)
	# на картах до 1 км бросок — после проверок места (так эти миры остаются прежними), на больших — до них: быстрее в разы
	var early := MAP_W > 512
	for y in range(2, MAP_H - 2 if any else 2):
		Loading.tick()
		if _stones_root != null and await _stones_rest():
			return
		for x in range(2, MAP_W - 2):
			var c := Vector2i(x, y)
			var bi := mini(surf_bmap[y * MAP_W + x], sbs.size() - 1)
			var b := sbs[bi]
			if early and rng.randf() >= b.boulder_chance:
				continue
			if Vector2(c).distance_to(Vector2(village_cell)) < float(vr) or _fh(c) < wl + 0.5 or surf_props.has(c) or _prop_blocked(c):
				continue
			if not early and rng.randf() >= b.boulder_chance:
				continue
			var k := rng.randi() % PROP_VARIANTS
			if castle_zone.has(c):
				rng.randi()
				surf_props[c] = "rock"
				continue
			var v := _prop_variant(bi, k, b)
			var ik := "prop|%d_%d" % [bi, k]
			if not _rl_items.has(ik):
				_rl_item(ik, func() -> Array: 
					var pv := _prop_variant(bi, k, b)
					return [pv[0], null, pv[3]], "Простой валун")
			var p := _cc(c)
			if _edge_near(p, (v[1] as Vector3).x * 0.5):
				rng.randi()
				_edge_skip(c, 0, "rock", "rock")
				continue
			p.y = _stone_y(p, _disc_foot((v[1] as Vector3).x * 0.85), PROP_ROOT)
			var key := "b%d_%d|%d,%d" % [bi, k, x / PROP_GROUP, y / PROP_GROUP]
			if not buckets.has(key):
				buckets[key] = [v, [], ik]
			(buckets[key][1] as Array).append(Transform3D(Basis(Vector3.UP, float(rng.randi() % 4) * PI * 0.5), p))
			var sk := key.get_slice("|", 0)
			if not shapes.has(sk):
				var bx := BoxShape3D.new()
				bx.size = v[1]
				shapes[sk] = bx
			var cs := CollisionShape3D.new()
			cs.shape = shapes[sk]
			cs.position = p + Vector3(0, float(v[2]), 0)
			body.add_child(cs)
			surf_props[c] = "rock"
			_stone_at.append(["", bi, p])
	world_root.add_child(body)   # со всеми коробками сразу: по одной физика пересобирала бы тело каждый раз
	for key: String in buckets:
		Loading.tick()
		var v: Array = buckets[key][0]
		var xs: Array = buckets[key][1]
		if v[0] == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = v[0]
		(_rl_items[buckets[key][2]]["sets"][0] as Array).append(mm)
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		_far_mmi.append(mmi)
		world_root.add_child(mmi)
		_far_add(key, buckets[key][2], v[3] if v[3] != null else v[0], xs, [mmi])
	_far_build()

func _climb_cell(c: Vector2i) -> bool:
	for cz: Dictionary in climbs:
		if cz.get("a") == c or cz.get("b") == c:
			return true
	return false

# стена дома: ящик (кубики рисует шейдер), с лёгкой разницей цвета по рядам
func _vox_wall(mn: Vector3, mx: Vector3, col: Color) -> void:
	_vox_box(mn, mx, col)

# дом: стены с проёмом двери (смотрит на d), двускатная крыша уступами. size — в клетках
var _house_box: Array = []   # внутренность последнего дома: x0, z0, x1, z1, пол, высота стен, дверь

# выровнять карту высот в прямоугольнике до h, с плавным переходом шириной blend
func _surf_flatten(r: Rect2, h: float, blend: float) -> void:
	var i0 := maxi(0, int((r.position.x - blend) / HM_RES))
	var i1 := mini(surf_hn - 1, int((r.end.x + blend) / HM_RES) + 1)
	var j0 := maxi(0, int((r.position.y - blend) / HM_RES))
	var j1 := mini(surf_hn - 1, int((r.end.y + blend) / HM_RES) + 1)
	var plat := get("plat_b") as PackedByteArray
	var per := surf_hn / MAP_W
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			if not plat.is_empty() and plat[mini(j / per, MAP_H - 1) * MAP_W + mini(i / per, MAP_W - 1)] % 2 == 1:
				continue      # стену плато ровнять нельзя: получился бы пологий вход
			var p := Vector2(float(i) * HM_RES, float(j) * HM_RES)
			var dx := maxf(0.0, maxf(r.position.x - p.x, p.x - r.end.x))
			var dz := maxf(0.0, maxf(r.position.y - p.y, p.y - r.end.y))
			var t := clampf(Vector2(dx, dz).length() / blend, 0.0, 1.0)
			t = t * t * (3.0 - 2.0 * t)
			surf_hm[j * surf_hn + i] = lerpf(h, surf_hm[j * surf_hn + i], t)

func _surf_house(c: Vector2i, size: Vector2i, d: Vector2i, wall: Color, roof: Color, rng: RandomNumberGenerator, floors := 1) -> Vector3:
	var x0 := float(c.x) * CELL + 0.3
	var z0 := float(c.y) * CELL + 0.3
	var x1 := float(c.x + size.x) * CELL - 0.3
	var z1 := float(c.y + size.y) * CELL - 0.3
	# земля под домом — ровная (площадь деревни может быть меньше домов)
	var hg := _surf_raw((x0 + x1) * 0.5, (z0 + z1) * 0.5)
	_surf_flatten(Rect2(x0, z0, x1 - x0, z1 - z0).grow(1.0), hg, 3.0)
	var y0 := hg - 0.3
	var wh := 3.3 * float(floors)
	var t := 0.45
	var mid := Vector3((x0 + x1) * 0.5, y0, (z0 + z1) * 0.5)
	var door := Vector3(mid.x + float(d.x) * ((x1 - x0) * 0.5), y0, mid.z + float(d.y) * ((z1 - z0) * 0.5))
	var dw := 0.8   # полуширина двери
	var walls: Array = []
	for side: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var mn: Vector3
		var mx: Vector3
		match side:
			Vector2i(0, -1): mn = Vector3(x0, y0, z0); mx = Vector3(x1, y0 + wh, z0 + t)
			Vector2i(0, 1): mn = Vector3(x0, y0, z1 - t); mx = Vector3(x1, y0 + wh, z1)
			Vector2i(-1, 0): mn = Vector3(x0, y0, z0); mx = Vector3(x0 + t, y0 + wh, z1)
			_: mn = Vector3(x1 - t, y0, z0); mx = Vector3(x1, y0 + wh, z1)
		if side == d:
			if d.x == 0:
				walls.append([mn, Vector3(door.x - dw, mx.y, mx.z)])
				walls.append([Vector3(door.x + dw, mn.y, mn.z), mx])
				walls.append([Vector3(door.x - dw, y0 + 2.8, mn.z), Vector3(door.x + dw, mx.y, mx.z)])
			else:
				walls.append([mn, Vector3(mx.x, mx.y, door.z - dw)])
				walls.append([Vector3(mn.x, mn.y, door.z + dw), mx])
				walls.append([Vector3(mn.x, y0 + 2.8, door.z - dw), Vector3(mx.x, mx.y, door.z + dw)])
		else:
			walls.append([mn, mx])
	_rl_as("-")
	_rl_part(["house", {"x0": x0, "z0": z0, "x1": x1, "z1": z1, "y0": y0, "wh": wh, "t": t, "floors": floors, "door": door, "d": d,
		"walls": walls, "wall": wall, "roof": roof}])
	for w: Array in walls:
		var a: Vector3 = w[0]
		var b: Vector3 = w[1]
		_vox_wall(a, b, wall)
		_static_box((a + b) * 0.5, b - a)
	_rl_as("wood")
	# балки по углам и низ стен темнее
	for cx: float in [x0, x1 - t]:
		for cz: float in [z0, z1 - t]:
			_vox_box(Vector3(cx - 0.05, y0, cz - 0.05), Vector3(cx + t + 0.05, y0 + wh + 0.05, cz + t + 0.05), wall.darkened(0.35))
	# проём открыт — в дом можно зайти; вокруг — тёмная деревянная рама
	var fr := wall.darkened(0.45)
	if d.x == 0:
		for sx: float in [-1.0, 1.0]:
			_vox_box(Vector3(door.x + sx * dw - 0.12, y0, door.z - t * 0.5 - 0.08), Vector3(door.x + sx * dw + 0.12, y0 + 2.8, door.z + t * 0.5 + 0.08), fr)
		_vox_box(Vector3(door.x - dw - 0.12, y0 + 2.7, door.z - t * 0.5 - 0.08), Vector3(door.x + dw + 0.12, y0 + 2.95, door.z + t * 0.5 + 0.08), fr)
	else:
		for sz: float in [-1.0, 1.0]:
			_vox_box(Vector3(door.x - t * 0.5 - 0.08, y0, door.z + sz * dw - 0.12), Vector3(door.x + t * 0.5 + 0.08, y0 + 2.8, door.z + sz * dw + 0.12), fr)
		_vox_box(Vector3(door.x - t * 0.5 - 0.08, y0 + 2.7, door.z - dw - 0.12), Vector3(door.x + t * 0.5 + 0.08, y0 + 2.95, door.z + dw + 0.12), fr)
	# пол из досок внутри (выше кочек земли)
	var fl := y0 + 0.45
	var plank := Color(0.5, 0.36, 0.22)
	var px0 := x0 + t
	var px1 := x1 - t
	var pz0 := z0 + t
	var pz1 := z1 - t
	var k2 := 0
	if (x1 - x0) >= (z1 - z0):
		var zz := pz0
		while zz < pz1 - 0.01:
			_vox_box(Vector3(px0, y0, zz), Vector3(px1, fl, minf(zz + 0.5, pz1)), plank.darkened(0.06 * float(k2 % 2)))
			zz += 0.5
			k2 += 1
	else:
		var xx := px0
		while xx < px1 - 0.01:
			_vox_box(Vector3(xx, y0, pz0), Vector3(minf(xx + 0.5, px1), fl, pz1), plank.darkened(0.06 * float(k2 % 2)))
			xx += 0.5
			k2 += 1
	_static_box(Vector3((px0 + px1) * 0.5, (y0 + fl) * 0.5, (pz0 + pz1) * 0.5), Vector3(px1 - px0, fl - y0, pz1 - pz0))
	_house_box = [px0, pz0, px1, pz1, fl, wh, d]
	_surf_cut.append(Rect2(x0, z0, x1 - x0, z1 - z0))
	_rl_as("-")
	# потолок изнутри (у кубиков-ящиков нет нижних граней — без него изнутри видно небо сквозь крышу)
	var ceil_c := roof.darkened(0.35)
	_lk_quad(Vector3(x0, y0 + wh, z0), Vector3(x1, y0 + wh, z0), Vector3(x1, y0 + wh, z1), Vector3(x0, y0 + wh, z1), Vector3.DOWN, ceil_c, ceil_c, ceil_c, ceil_c)
	# крыша уступами вдоль длинной стороны, шаг — кубик построек
	var s := _pv()
	var along_x := (x1 - x0) >= (z1 - z0)
	var half := ((z1 - z0) if along_x else (x1 - x0)) * 0.5 + 0.45
	var k := 0
	var ry := y0 + wh
	while half > s:
		var rc := roof.darkened(0.06 * float(k % 2))
		if along_x:
			_vox_box(Vector3(x0 - 0.45, ry, mid.z - half), Vector3(x1 + 0.45, ry + s, mid.z + half), rc)
		else:
			_vox_box(Vector3(mid.x - half, ry, z0 - 0.45), Vector3(mid.x + half, ry + s, z1 + 0.45), rc)
		half -= s
		ry += s
		k += 1
	_rl_as()
	for yy in range(size.y):
		for xx in range(size.x):
			surf_props[c + Vector2i(xx, yy)] = "house"
	return door

# ───── ВОДА, ОБЛАКА, СТОЛКНОВЕНИЯ ─────

func _surf_water() -> void:
	var wd := _wdef()
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var side := float(MAP_W) * CELL + 400.0
	if _coast_on():
		side = float(MAP_W) * CELL + 6000.0   # океан до горизонта (дно не нужно: на глубине вода непрозрачная)
	elif hill_r > 0.0 and wd.hill_sea:
		side = float(MAP_W) * CELL + 6000.0   # море до горизонта; под ним — дно, чтобы край карты не просвечивал
		var bed := MeshInstance3D.new()
		var bp := PlaneMesh.new()
		bp.size = Vector2(side, side)
		bed.mesh = bp
		var bm := StandardMaterial3D.new()
		bm.albedo_color = wd.sand_color.lerp(_water_def().lake_shallow, 0.5)
		bm.roughness = 1.0
		bed.material_override = bm
		bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bed.position = Vector3(float(MAP_W) * CELL * 0.5, wd.water_level - HILL_SEA_DEEP - 0.3, float(MAP_H) * CELL * 0.5)
		world_root.add_child(bed)
	pm.size = Vector2(side, side)
	mi.mesh = pm
	mi.material_override = _water_mat()   # вид — config/water.tres (07f3_water.gd)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(float(MAP_W) * CELL * 0.5, wd.water_level - 0.05, float(MAP_H) * CELL * 0.5)
	world_root.add_child(mi)

func _surf_clouds() -> void:
	var wd := _wdef()
	clouds_root = Node3D.new()
	world_root.add_child(clouds_root)
	var rng := RandomNumberGenerator.new()
	rng.seed = gen_rng.randi()
	var span := float(MAP_W) * CELL
	_sky_layer_set()
	# 4 разных облака, остальные — те же меши, повёрнутые и другого размера (строить каждое — 25 мс)
	var shapes: Array[Mesh] = []
	if wd.anime_clouds:
		_surf_anime_clouds(rng, span)
		_gfx_clouds()
		return
	for k in wd.clouds:
		var c := Vector3(rng.randf_range(-60.0, span + 60.0), _cloud_low() + rng.randf_range(-6.0, 10.0), rng.randf_range(-60.0, span + 60.0))
		var mi: MeshInstance3D = null
		if shapes.size() < 4:
			_vox_begin()
			_rl_as("-")
			var big := rng.randf_range(5.0, 8.0)
			for part in rng.randi_range(2, 4):
				var off := Vector3(rng.randf_range(-big, big), rng.randf_range(-0.5, 1.0), rng.randf_range(-big * 0.5, big * 0.5))
				_vox_blob(off, Vector3(big * rng.randf_range(0.5, 0.9), big * 0.28, big * rng.randf_range(0.4, 0.6)), Color(1, 1, 1), rng)
			mi = _vox_flush(clouds_root)
			if mi != null:
				shapes.append(mi.mesh)
		elif not shapes.is_empty():
			mi = MeshInstance3D.new()
			mi.mesh = shapes[k % shapes.size()]
			mi.rotation.y = rng.randf() * TAU
			mi.scale = Vector3.ONE * rng.randf_range(0.7, 1.3)
			clouds_root.add_child(mi)
		if mi != null:
			mi.position = c
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gfx_clouds()

# ───── ЗВЁЗДЫ: купол вокруг камеры (чуть ближе дальней границы прорисовки), за облаками и горами ─────
# Сколько видно — по фазам суток (day_cycle «Звёзды»): мерцающие звёзды разной яркости и Млечный путь.
var _stars_mi: MeshInstance3D = null
var _stars_mat: ShaderMaterial = null

func _stars_set(amount: float, milky: float) -> void:
	if amount <= 0.001 and milky <= 0.001:
		if _stars_mi != null and is_instance_valid(_stars_mi):
			_stars_mi.visible = false
		return
	if _stars_mi == null or not is_instance_valid(_stars_mi):
		_stars_build()
	_stars_mi.visible = surface
	_stars_mat.set_shader_parameter("amount", amount)
	_stars_mat.set_shader_parameter("milky", milky)
	var dc: DayCycleDef = call("_cycle")
	if dc != null:
		_stars_mat.set_shader_parameter("density", dc.star_density)
		_stars_mat.set_shader_parameter("star_scale", dc.star_scale)
		_stars_mat.set_shader_parameter("star_size", dc.star_size)
		_stars_mat.set_shader_parameter("star_bright", dc.star_bright)
		_stars_mat.set_shader_parameter("star_big", dc.star_big)
		_stars_mat.set_shader_parameter("twinkle", dc.star_twinkle)
		_stars_mat.set_shader_parameter("twinkle_depth", dc.star_twinkle_depth)
		_stars_mat.set_shader_parameter("star_col", dc.star_color)
		_stars_mat.set_shader_parameter("star_col2", dc.star_color2)
		_stars_mat.set_shader_parameter("layer2", 1.0 if dc.star_layer2 else 0.0)
		_stars_mat.set_shader_parameter("milky_col", dc.milky_color)
		_stars_mat.set_shader_parameter("milky_width", dc.milky_width)
		_stars_mat.set_shader_parameter("milky_axis", dc.milky_axis)
		_stars_mat.set_shader_parameter("meteor_every", 0.0 if _dread_hush() else dc.meteor_every)

func _stars_follow() -> void:
	if _stars_mi != null and is_instance_valid(_stars_mi) and _stars_mi.visible and cam != null:
		_stars_mi.global_position = cam.global_position
		var r := maxf(50.0, cam.far * 0.92)
		_stars_mi.scale = Vector3(r, r, r)

const STARS_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
uniform float amount = 1.0;
uniform float milky = 0.5;
uniform float density = 0.22;
uniform float star_size = 0.2;
uniform float star_scale = 90.0;
uniform float star_bright = 1.0;
uniform float star_big = 0.08;
uniform float twinkle = 1.0;
uniform float twinkle_depth = 0.35;
uniform float layer2 = 1.0;
uniform float milky_width = 0.82;
uniform vec3 star_col : source_color = vec3(1.0, 0.97, 0.9);
uniform vec3 star_col2 : source_color = vec3(0.7, 0.82, 1.0);
uniform vec3 milky_col : source_color = vec3(0.55, 0.5, 0.85);
uniform vec3 milky_axis = vec3(0.35, 0.5, 0.79);
uniform float meteor_every = 7.0;   // падающая звезда раз в столько секунд (0 — нет)
varying vec3 dir;
void vertex() { dir = VERTEX; }
float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
vec3 stars(vec3 d, float scale, float dens, float sz) {
	vec3 p = d * scale; vec3 cell = floor(p); vec3 f = fract(p) - 0.5;
	float r = h3(cell);
	if (r > dens) return vec3(0.0);
	vec3 o = (vec3(h3(cell + 1.7), h3(cell + 3.1), h3(cell + 5.3)) - 0.5) * 0.5;
	float br = h3(cell + 9.1);
	float dd = length(f - o);
	float core = smoothstep(sz, 0.0, dd);
	float tw = 1.0 - twinkle_depth + twinkle_depth * sin(TIME * (1.5 + 4.0 * br) * twinkle + r * 60.0);
	// крупные звёзды — с лучиками-крестиком, как в аниме
	vec3 q = abs(f - o);
	float crs = (smoothstep(0.03, 0.0, q.x) + smoothstep(0.03, 0.0, q.y) + smoothstep(0.03, 0.0, q.z)) * smoothstep(0.45, 0.0, dd) * step(1.0 - star_big, br);
	return mix(star_col2, star_col, br) * (core * (0.7 + br * 2.2) + crs * 0.9) * tw;
}
void fragment() {
	vec3 d = normalize(dir);
	float up = smoothstep(-0.03, 0.22, d.y);
	float b = 1.0 - abs(dot(d, normalize(milky_axis)));
	float n = vn(d * 6.0) * 0.6 + vn(d * 14.0) * 0.3 + vn(d * 30.0) * 0.1;
	float band = pow(smoothstep(milky_width, 1.0, b), 1.5) * smoothstep(0.35, 0.75, n);
	vec3 c = (stars(d, star_scale, density, star_size) + stars(d, star_scale * 2.1, density + band * 0.45, star_size * 1.2) * 0.8 * layer2) * star_bright;
	c += milky_col * band * milky * 0.8;
	if (meteor_every > 0.0) {
		// падающая звезда: короткий росчерк по дуге, в случайном месте неба
		float k = floor(TIME / meteor_every);
		float t = (TIME - k * meteor_every) / 0.9;
		if (t < 1.0) {
			vec3 a = normalize(vec3(h3(vec3(k, 1.3, 7.1)) - 0.5, 0.45 + 0.4 * h3(vec3(k, 2.9, 3.3)), h3(vec3(k, 5.1, 1.7)) - 0.5));
			vec3 side = normalize(cross(a, vec3(0.0, 1.0, 0.0)));
			vec3 bb = normalize(mix(side, vec3(0.0, -1.0, 0.0), 0.35));
			bb = normalize(bb - a * dot(bb, a));
			vec3 nrm = cross(a, bb);
			float off = abs(dot(d, nrm));
			float ang = atan(dot(d, bb), dot(d, a));
			float head = t * 0.35;
			float tail = head - 0.12;
			float on = step(tail, ang) * step(ang, head) * smoothstep(0.0025, 0.0, off);
			c += vec3(1.0, 0.95, 0.85) * on * smoothstep(tail, head, ang) * sin(t * 3.14159) * 2.0;
		}
	}
	ALBEDO = c * amount * up;
}
"""

func _stars_build() -> void:
	_stars_mat = ShaderMaterial.new()
	_stars_mat.shader = ShaderWarm.shader("stars", STARS_SHADER)
	_stars_mat.render_priority = -100
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 48
	sp.rings = 24
	_stars_mi = MeshInstance3D.new()
	_stars_mi.mesh = sp
	_stars_mi.material_override = _stars_mat
	_stars_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stars_mi.extra_cull_margin = 16384.0
	world_root.add_child(_stars_mi)

# ───── ОБЛАЧНЫЙ СЛОЙ (world sky_clouds): облака шумом на куполе вокруг камеры, как Млечный путь ─────
# Перспектива — проекция на плоскость неба (у горизонта облака сжимаются и густеют), свет — от солнца сцены.
var _sky_mi: MeshInstance3D = null
var _sky_mat: ShaderMaterial = null

func _sky_layer_set() -> void:
	var wd := _wdef()
	if wd.sky_clouds <= 0.001 or not surface or int(Gfx.value("clouds")) == 0:
		if _sky_mi != null and is_instance_valid(_sky_mi):
			_sky_mi.visible = false
		return
	if _sky_mi == null or not is_instance_valid(_sky_mi):
		_sky_build()
	_sky_mi.visible = true
	_sky_mat.set_shader_parameter("cover", wd.sky_clouds)
	_sky_mat.set_shader_parameter("scale", wd.sky_cloud_scale)
	_sky_mat.set_shader_parameter("speed", wd.sky_cloud_speed)
	var wa := deg_to_rad(wd.sky_cloud_wind)
	_sky_mat.set_shader_parameter("wind", Vector2(sin(wa), -cos(wa)))
	_sky_mat.set_shader_parameter("soft", wd.sky_cloud_soft)
	_sky_mat.set_shader_parameter("alpha", wd.sky_cloud_alpha)
	_sky_mat.set_shader_parameter("shadow", wd.sky_cloud_shadow)
	_sky_mat.set_shader_parameter("stretch", wd.sky_cloud_stretch)

# цвета, видимость и солнце — из смены суток (12b _day_tick)
func _sky_layer_light(lit: Color, shade: Color, fade: float, sun_dir: Vector3, sun_col: Color, flat_amt: float, flat_col: Color) -> void:
	if _sky_mat == null or _sky_mi == null or not is_instance_valid(_sky_mi) or not _sky_mi.visible:
		return
	_sky_mat.set_shader_parameter("lit_col", lit)
	_sky_mat.set_shader_parameter("shade_col", shade)
	_sky_mat.set_shader_parameter("fade", fade)
	_sky_mat.set_shader_parameter("sun_dir", sun_dir)
	_sky_mat.set_shader_parameter("sun_col", sun_col)
	_sky_mat.set_shader_parameter("flat_amt", flat_amt)
	_sky_mat.set_shader_parameter("flat_col", flat_col)

func _sky_follow() -> void:
	if _sky_mi != null and is_instance_valid(_sky_mi) and _sky_mi.visible and cam != null:
		_sky_mi.global_position = cam.global_position
		var r := maxf(50.0, cam.far * 0.88)
		_sky_mi.scale = Vector3(r, r, r)

func _sky_build() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;
uniform float cover = 0.4;
uniform float scale = 1.0;
uniform float speed = 1.0;
uniform vec2 wind = vec2(0.8, 0.5);
uniform float soft = 0.2;
uniform float alpha = 0.85;
uniform float shadow = 0.6;
uniform float stretch = 0.3;
uniform float fade = 1.0;
uniform vec3 lit_col : source_color = vec3(1.0);
uniform vec3 shade_col : source_color = vec3(0.6, 0.66, 0.9);
uniform vec3 sun_dir = vec3(0.3, 0.6, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0);
uniform float flat_amt = 0.0;
uniform vec3 flat_col : source_color = vec3(0.3, 0.33, 0.5);
varying vec3 dir;
void vertex() { dir = VERTEX; }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0; float a = 0.5;
	mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 6; i++) { s += vn(p) * a; p = r * p * 2.02 + 1.7; a *= 0.5; }
	return s;
}
float dens(vec2 p) {
	// крупная форма плывёт медленнее мелких клочьев — облака «живые»
	vec2 w = wind * TIME * speed * 0.01;
	float from = 1.0 - cover * 0.75 - 0.15;
	float base = fbm(p + w);
	if (base * 0.75 + 0.25 <= from) {
		return 0.0;   // чистое небо: клочья уже ничего не добавят
	}
	float det = fbm(p * 3.1 + w * 1.9 + 5.2);
	float n = base * 0.75 + det * 0.25;
	return smoothstep(from, from + soft, n);
}
void fragment() {
	vec3 d = normalize(dir);
	if (d.y < 0.005) { discard; }
	vec2 p = d.xz / (d.y + 0.12) * 1.6 * scale;
	// вытянуть вдоль ветра
	vec2 wn = normalize(wind);
	vec2 q = vec2(dot(p, wn) * (1.0 - stretch * 0.75), dot(p, vec2(-wn.y, wn.x)));
	float c = dens(q);
	if (c < 0.003) {
		discard;
	} else {   // discard сам по себе не везде прекращает счёт
		// объём: насколько гуще облако в шаге к солнцу — столько тени
		vec3 sd = normalize(sun_dir);
		vec2 sp = sd.xz / max(sd.y + 0.12, 0.05);
		vec2 so = vec2(dot(sp, wn), dot(sp, vec2(-wn.y, wn.x)));
		float c2 = dens(q + normalize(so + 1e-4) * 0.09);
		float lit = clamp(1.0 - max(c2 - c, 0.0) * 2.5 * shadow - c * 0.25 * shadow, 0.0, 1.0);
		float lum = dot(sun_col, vec3(0.3, 0.59, 0.11));
		vec3 col = mix(shade_col, lit_col, lit) * mix(vec3(1.0), sun_col / max(lum, 0.05), 0.2) * clamp(lum * 1.3, 0.15, 1.0);
		// серебро на тонких краях у солнца
		float near = pow(max(dot(d, sd), 0.0), 6.0);
		col += lit_col * near * (1.0 - c) * 0.8;
		col = mix(col, flat_col, flat_amt);
		float hor = smoothstep(0.0, 0.18, d.y);
		ALBEDO = col;
		ALPHA = clamp(c * alpha * fade * hor, 0.0, 1.0);
	}
}
"""
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = sh
	_sky_mat.render_priority = -99
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 48
	sp.rings = 24
	_sky_mi = MeshInstance3D.new()
	_sky_mi.mesh = sp
	_sky_mi.material_override = _sky_mat
	_sky_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky_mi.extra_cull_margin = 16384.0
	world_root.add_child(_sky_mi)

# Анимешные облака: кучевые из гладких шаров, низ срезан ровно, свет — в две краски (белая и сиреневая тень)
# с мягкой границей. Солнце и его цвет берутся из сцены, поэтому на закате облака розовеют, ночью темнеют.
var _cloud_mat: ShaderMaterial

func _cloud_material() -> ShaderMaterial:
	var wd := _wdef()
	if _cloud_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_back, specular_disabled, fog_disabled;
uniform vec3 lit_col : source_color = vec3(1.0);
uniform vec3 shade_col : source_color = vec3(0.66, 0.7, 0.9);
uniform float soft = 0.12;
uniform float sun_tint = 0.3;   // сколько цвета солнца берут облака (0 — всегда белые)
uniform vec3 warm_col : source_color = vec3(1.0, 0.78, 0.7);
uniform float warm = 0.5;
uniform float bright = 0.75;
uniform float flat_amt = 0.0;
uniform float fade = 1.0;       // видимость (day_cycle cloud_alpha): тает зернистостью, без просвечивающих шаров       // ночью: ровный цвет без объёма (day_cycle «Облака ночью»)
uniform vec3 flat_top : source_color = vec3(0.36, 0.4, 0.6);
uniform vec3 flat_bottom : source_color = vec3(0.16, 0.18, 0.32);
uniform float realism = 0.0;    // 0 — свет в две краски, 1 — плавный
uniform float puff = 0.0;       // клубы шумом
uniform float puff_scale = 0.15;
uniform float erode = 0.0;      // рваные края
uniform float rim = 0.0;        // серебристая кайма против солнца
uniform float under = 0.0;      // тёмное брюхо
varying float hgt;
varying vec3 lp;
float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() {
	hgt = VERTEX.y;
	lp = VERTEX;
}
void fragment() {
	// низ облака темнее: плоское дно и нижние бока — в тени
	if (fade < 0.999 && fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) > fade) {
		discard;
	}
	float n = 0.5;
	if (puff > 0.0 || erode > 0.0) {
		vec3 q = lp * puff_scale;
		n = vn3(q) * 0.55 + vn3(q * 2.1 + 3.7) * 0.3 + vn3(q * 4.3 + 9.1) * 0.15;
	}
	if (erode > 0.0) {
		// края (где поверхность уходит от взгляда) съедает шум — облако «рассыпается»
		float fres = 1.0 - abs(dot(NORMAL, VIEW));
		if (fres * fres * erode * 1.8 > n + 0.12) {
			discard;
		}
	}
	ALBEDO = mix(shade_col * 0.85, vec3(1.0), smoothstep(0.0, 30.0, hgt)) * (1.0 - flat_amt);
	ALBEDO *= 1.0 - puff * 0.45 * (1.0 - n) - under * 0.45 * (1.0 - smoothstep(0.0, 28.0, hgt));
	EMISSION = mix(flat_bottom, flat_top, smoothstep(0.0, 40.0, hgt)) * flat_amt;
	ROUGHNESS = 1.0;
}
void light() {
	float t = smoothstep(-soft, soft, dot(NORMAL, LIGHT) - 0.2);
	float tw = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	t = mix(t, tw * tw * (3.0 - 2.0 * tw), realism);
	float lum = dot(LIGHT_COLOR, vec3(0.3, 0.59, 0.11));
	vec3 lc = mix(vec3(lum), LIGHT_COLOR, sun_tint);
	float nl = dot(NORMAL, LIGHT);
	float band = exp(-pow((nl - 0.27) / 0.16, 2.0)) * warm;   // тёплая полоса у границы света
	vec3 c = mix(mix(shade_col, lit_col, t), warm_col, band * 0.8);
	float sil = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * pow(max(dot(-VIEW, LIGHT), 0.0), 2.0) * rim;
	c += lit_col * sil * 2.5;
	DIFFUSE_LIGHT += c * lc * ATTENUATION / PI * bright * (1.0 - flat_amt);
}
"""
		_cloud_mat = ShaderMaterial.new()
		_cloud_mat.shader = sh
	_cloud_mat.set_shader_parameter("lit_col", wd.cloud_lit)
	_cloud_mat.set_shader_parameter("shade_col", wd.cloud_shade)
	_cloud_mat.set_shader_parameter("soft", wd.cloud_soft)
	_cloud_mat.set_shader_parameter("sun_tint", wd.cloud_sun_tint)
	_cloud_mat.set_shader_parameter("warm_col", wd.cloud_warm)
	_cloud_mat.set_shader_parameter("warm", wd.cloud_warm_amount)
	_cloud_mat.set_shader_parameter("bright", wd.cloud_bright)
	_cloud_mat.set_shader_parameter("realism", wd.cloud_realism)
	_cloud_mat.set_shader_parameter("puff", wd.cloud_puff)
	_cloud_mat.set_shader_parameter("puff_scale", wd.cloud_puff_scale)
	_cloud_mat.set_shader_parameter("erode", wd.cloud_erode)
	_cloud_mat.set_shader_parameter("rim", wd.cloud_rim)
	_cloud_mat.set_shader_parameter("under", wd.cloud_under)
	_sky_layer_set()
	return _cloud_mat

# кучевое облако: гряда больших шаров внизу, над ней башня из шаров поменьше, по поверхности — мелкие бугры
func _cloud_mesh(rng: RandomNumberGenerator, size: float, tower: float) -> ArrayMesh:
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	var det := _wdef().cloud_detail   # граней по кругу у каждого шара облака (world «Облака» → cloud_detail)
	sp.radial_segments = det
	sp.rings = maxi(3, det / 2)
	var src := sp.get_mesh_arrays()
	var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var sn: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var si: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	# мелкие бугры (их ~2/3 всех шаров) — шары попроще: издали разницы нет, граней вдвое меньше
	var sp2 := SphereMesh.new()
	sp2.radius = 1.0
	sp2.height = 2.0
	var det2 := maxi(6, int(round(float(det) * _wdef().cloud_detail_small)))
	sp2.radial_segments = det2
	sp2.rings = maxi(3, det2 / 2)
	var src2 := sp2.get_mesh_arrays()
	var puffs: Array = []
	var big := rng.randf_range(14.0, 24.0) * size
	var half := big * rng.randf_range(1.6, 2.6)
	var n := rng.randi_range(6, 9)
	for k in n:
		var x := lerpf(-half, half, float(k) / float(n - 1)) + rng.randf_range(-0.2, 0.2) * big
		var r := big * (1.0 - pow(x / half, 2.0) * 0.5) * rng.randf_range(0.6, 0.85)
		puffs.append([Vector3(x, r * 0.35, rng.randf_range(-0.4, 0.4) * big), r])
	# башни: 1–2 столба, каждый ярус выше и уже
	for tw in rng.randi_range(1, 2):
		var x0 := rng.randf_range(-0.5, 0.5) * half
		var y := big * 0.6
		var r := big * rng.randf_range(0.75, 0.95)
		var levels := int(round(lerpf(0.0, 4.0, tower) * rng.randf_range(0.6, 1.2)))
		for lv in levels:
			for j in rng.randi_range(2, 3):
				puffs.append([Vector3(x0 + rng.randf_range(-0.6, 0.6) * r, y + rng.randf_range(-0.15, 0.2) * r, rng.randf_range(-0.4, 0.4) * r), r * rng.randf_range(0.75, 1.0)])
			y += r * 0.85
			r *= rng.randf_range(0.68, 0.82)
			x0 += rng.randf_range(-0.3, 0.3) * r
	# бугры по верху и бокам — неровный «рисованный» край
	var base_n := puffs.size()
	for k in base_n:
		var c: Vector3 = puffs[k][0]
		var r: float = puffs[k][1]
		for j in 2:
			var d := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.1, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
			puffs.append([c + d * r * 0.85, r * rng.randf_range(0.3, 0.45)])
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var ii := PackedInt32Array()
	for pi in puffs.size():
		var p: Array = puffs[pi]
		var c: Vector3 = p[0]
		var r: float = p[1]
		var inside := false   # шар целиком внутри другого — не виден, не рисуем
		for q: Array in puffs:
			if not is_same(q, p) and (q[0] as Vector3).distance_to(c) + r <= float(q[1]) * 0.98:
				inside = true
				break
		if inside:
			continue
		var small := pi >= base_n
		var sv_: PackedVector3Array = src2[Mesh.ARRAY_VERTEX] if small else sv
		var sn_: PackedVector3Array = src2[Mesh.ARRAY_NORMAL] if small else sn
		var si_: PackedInt32Array = src2[Mesh.ARRAY_INDEX] if small else si
		var base := vv.size()
		for j in sv_.size():
			var v := c + sv_[j] * r
			var nr := sn_[j]
			if v.y < 0.0:   # ровное дно
				v.y = 0.0
				nr = Vector3.DOWN
			vv.append(v)
			nn.append(nr)
		for j in range(0, si_.size(), 3):
			# треугольник целиком ниже дна — вместо него плоская крышка снизу
			if c.y + sv_[si_[j]].y * r < 0.0 and c.y + sv_[si_[j + 1]].y * r < 0.0 and c.y + sv_[si_[j + 2]].y * r < 0.0:
				continue
			ii.append(base + si_[j])
			ii.append(base + si_[j + 1])
			ii.append(base + si_[j + 2])
		if c.y < r:
			var cr := sqrt(r * r - c.y * c.y)
			var b0 := vv.size()
			vv.append(Vector3(c.x, 0.0, c.z))
			nn.append(Vector3.DOWN)
			for k in 10:
				var a := float(k) / 10.0 * TAU
				vv.append(Vector3(c.x + cos(a) * cr, 0.0, c.z + sin(a) * cr))
				nn.append(Vector3.DOWN)
			for k in 10:
				ii.append_array([b0, b0 + 1 + k, b0 + 1 + (k + 1) % 10])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_INDEX] = ii
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

# перистые штрихи: тонкая изогнутая лента по дуге вокруг героя, края растворяются
var _cirrus_mat: ShaderMaterial

func _cirrus_material() -> ShaderMaterial:
	var wd := _wdef()
	if _cirrus_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0);
uniform float alpha = 0.55;
uniform float light = 1.0;
void fragment() {
	float a = sin(UV.x * PI) * (1.0 - pow(abs(UV.y * 2.0 - 1.0), 1.5));
	ALBEDO = col * light;
	ALPHA = clamp(a, 0.0, 1.0) * alpha;
}
"""
		_cirrus_mat = ShaderMaterial.new()
		_cirrus_mat.shader = sh
	_cirrus_mat.set_shader_parameter("col", wd.cloud_lit)
	_cirrus_mat.set_shader_parameter("alpha", wd.cirrus_alpha)
	return _cirrus_mat

func _cirrus_mesh(r: float, a0: float, span: float, w: float, y: float, bend: float) -> ArrayMesh:
	var vv := PackedVector3Array()
	var uv := PackedVector2Array()
	var ii := PackedInt32Array()
	var seg := 24
	for k in seg + 1:
		var u := float(k) / float(seg)
		var a := a0 + span * u
		var rr := r + sin(u * PI) * bend
		var c := Vector3(cos(a) * rr, y + sin(u * PI * 2.0) * w * 0.6, sin(a) * rr)
		var out := Vector3(cos(a), 0.0, sin(a))
		var ww := w * (0.4 + 0.6 * sin(u * PI))
		vv.append(c - out * ww)
		vv.append(c + out * ww)
		uv.append(Vector2(u, 0.0))
		uv.append(Vector2(u, 1.0))
		if k < seg:
			var b := k * 2
			ii.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ii
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _surf_anime_clouds(rng: RandomNumberGenerator, span: float) -> void:
	var wd := _wdef()
	var mat := _cloud_material()
	var shapes: Array[ArrayMesh] = []
	for k in 8:
		shapes.append(_cloud_mesh(rng, wd.cloud_size, wd.cloud_tower))
	var ring: bool = wd.cloud_layout == 0
	for k in wd.clouds:
		var mi := MeshInstance3D.new()
		mi.mesh = shapes[k % shapes.size()]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation.y = rng.randf() * TAU
		var sc := rng.randf_range(0.7, 1.3)
		mi.scale = Vector3.ONE * sc
		clouds_root.add_child(mi)
		if ring:
			# кольцом у горизонта; ближние пониже и поменьше, дальние — громады
			var a: float = (float(k) + rng.randf_range(-0.4, 0.4)) / float(maxi(1, wd.clouds)) * TAU
			var t := rng.randf()
			var r: float = wd.cloud_ring * lerpf(1.0, 1.6, t)
			# размер растёт с расстоянием: на экране облака одной величины, громады до трети неба
			mi.scale = Vector3.ONE * sc * r / 140.0
			mi.position = Vector3(cos(a) * r, _cloud_low() + r * rng.randf_range(0.03, 0.08), sin(a) * r)
		else:
			mi.position = Vector3(rng.randf_range(-60.0, span + 60.0), _cloud_low() + rng.randf_range(-4.0, 14.0), rng.randf_range(-60.0, span + 60.0))
	# перистые штрихи высоко — дугами вокруг героя
	if wd.cirrus > 0:
		var cm := _cirrus_material()
		for k in wd.cirrus:
			var r: float = wd.cloud_ring * rng.randf_range(0.5, 1.3)
			var mi := MeshInstance3D.new()
			mi.mesh = _cirrus_mesh(r, rng.randf() * TAU, rng.randf_range(0.25, 0.7), rng.randf_range(2.0, 6.0) * wd.cloud_size,
				_cloud_low() + rng.randf_range(110.0, 220.0), rng.randf_range(-0.15, 0.15) * r)
			mi.material_override = cm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			clouds_root.add_child(mi)

# ───── КРИСТАЛЛ НАД ДЕРЕВНЕЙ ─────
var crystal_node: Node3D
var _crystal_y := 0.0

# граненый кристалл: два шестигранных конуса основаниями друг к другу (верх длиннее), грани плоские
func _crystal_mesh(h_up: float, h_dn: float, r: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 6
	var top := Vector3(0, h_up, 0)
	var bot := Vector3(0, -h_dn, 0)
	for k in n:
		var a0 := float(k) / float(n) * TAU
		var a1 := float(k + 1) / float(n) * TAU
		var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		for tri: Array in [[top, p1, p0], [bot, p0, p1]]:
			var nr := ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).normalized()
			for v: Vector3 in tri:
				st.set_normal(-nr)
				st.add_vertex(v)
	st.set_material(mat)
	return st.commit()

func _surf_crystal() -> void:
	crystal_node = null
	var wd := _wdef()
	if not wd.village_crystal:
		return
	var p := _cc(village_cell)
	var gy := _surf_raw(p.x, p.z)
	var m := StandardMaterial3D.new()
	m.albedo_color = wd.crystal_color
	m.emission_enabled = true
	m.emission = wd.crystal_color
	m.emission_energy_multiplier = wd.crystal_glow * 0.3
	m.metallic = 0.4
	m.roughness = 0.08
	m.rim_enabled = true
	m.rim = 0.6
	var root := Node3D.new()
	world_root.add_child(root)
	var sz: float = wd.crystal_size
	var mi := MeshInstance3D.new()
	mi.mesh = _crystal_mesh(1.5 * sz, 0.9 * sz, 0.5 * sz, m)
	root.add_child(mi)
	# три осколка кружат вокруг
	for k in 3:
		var sh := MeshInstance3D.new()
		sh.mesh = _crystal_mesh(0.35 * sz, 0.25 * sz, 0.13 * sz, m)
		var a := float(k) / 3.0 * TAU
		sh.position = Vector3(cos(a) * 1.3 * sz, sin(a * 2.0) * 0.3 * sz, sin(a) * 1.3 * sz)
		mi.add_child(sh)
	var l := OmniLight3D.new()
	l.light_color = wd.crystal_color
	l.light_energy = wd.crystal_glow * 0.8
	l.omni_range = 9.0 * sz
	l.shadow_enabled = false
	root.add_child(l)
	_crystal_y = gy + wd.crystal_height
	root.position = Vector3(p.x, _crystal_y, p.z)
	crystal_node = root

var _crystal_up := 0.0      # к нему что-то принесли: поднимается выше и светит ярче, потом успокаивается
func _crystal_tick(delta: float) -> void:
	if crystal_node == null or not is_instance_valid(crystal_node):
		return
	var mi := crystal_node.get_child(0) as Node3D
	mi.rotation.y = _ts * 0.8
	crystal_node.position.y = _crystal_y + sin(_ts * 1.3) * 0.25
	if _crystal_up > 0.0:
		_crystal_up = maxf(0.0, _crystal_up - delta / 6.0)
		var k := smoothstep(0.0, 1.0, minf(_crystal_up, 1.0 - _crystal_up) * 3.0)
		crystal_node.position.y += k * 1.2
		mi.rotation.y += k * 2.0
		(crystal_node.get_child(1) as OmniLight3D).light_energy = _wdef().crystal_glow * lerpf(0.8, 3.0, k)

# ───── ЛЕТАЮЩИЕ ОСТРОВА ─────
# Столбики-кубики (крупнее, чем у земли: острова далеко): сверху трава, под ней земля, ниже скала конусом.
# Рисуются только видимые грани. Встать можно на верх (плоский цилиндр-коллизия).
func _surf_sky_islands() -> void:
	var wd := _wdef()
	if wd.sky_islands <= 0 or not wd.on_islands:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = gen_rng.randi()
	var bs := _surf_biomes()
	var grass: Color = bs[0].grass_color if not bs.is_empty() else Color(0.35, 0.6, 0.3)
	var rock: Color = bs[0].cliff_color if not bs.is_empty() else Color(0.5, 0.45, 0.42)
	var dirt := Color(0.45, 0.32, 0.22)
	var s := _pv() * 2.0
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.12
	var placed: Array[Vector2i] = []
	var tries := 0
	while placed.size() < wd.sky_islands and tries < wd.sky_islands * 30:
		tries += 1
		var c := Vector2i(rng.randi_range(8, MAP_W - 9), rng.randi_range(8, MAP_H - 9))
		if Vector2(c).distance_to(Vector2(village_cell)) < 10.0:
			continue
		var ok := true
		for o: Vector2i in placed:
			if Vector2(o).distance_to(Vector2(c)) < float(MAP_W) / sqrt(float(wd.sky_islands)) * 0.6:
				ok = false
				break
		if not ok:
			continue
		if not _sw_free(_cc(c).x, _cc(c).z, 18.0 * wd.island_size):
			continue
		placed.append(c)
		var R: float = rng.randf_range(5.0, 11.0) * wd.island_size
		var D: float = R * rng.randf_range(1.0, 1.6)   # глубина конуса
		var cp := _cc(c)
		# верх — над самой высокой землёй под островом
		var gmax := -INF
		for k in 9:
			var a := float(k) / 8.0 * TAU
			var q := cp + Vector3(cos(a), 0, sin(a)) * R * (0.0 if k == 8 else 1.0)
			gmax = maxf(gmax, _surf_raw(q.x, q.z))
		var top: float = gmax + wd.island_height + rng.randf_range(-4.0, 6.0)
		var n := int(ceil(R * 1.25 / s))
		var w := n * 2 + 1
		var tops := PackedFloat32Array()
		var bots := PackedFloat32Array()
		tops.resize(w * w)
		bots.resize(w * w)
		tops.fill(-INF)
		bots.fill(INF)
		for iz in w:
			for ix in w:
				var lx := float(ix - n) * s
				var lz := float(iz - n) * s
				var ang := atan2(lz, lx)
				var edge := R * (0.85 + 0.25 * nz.get_noise_2d(cos(ang) * 6.0 + float(c.x), sin(ang) * 6.0 + float(c.y)))
				var t := sqrt(lx * lx + lz * lz) / edge
				if t > 1.0:
					continue
				var depth := 1.2 + D * pow(1.0 - t, 1.4) * (0.75 + 0.35 * nz.get_noise_2d(lx * 3.0 + 50.0, lz * 3.0))
				tops[iz * w + ix] = top
				bots[iz * w + ix] = top - depth
		_vox_begin()
		_rl_part(["island", Vector3(cp.x, top, cp.z), R, D + 1.2, grass, rock])
		_rl_as("-")
		var lay := func(y: float) -> Color:
			if y > top - s * 0.5:
				return grass
			if y > top - 1.4:
				return dirt
			return rock.darkened(clampf((top - 1.4 - y) / (D * 2.0), 0.0, 0.35))
		var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		for iz in w:
			for ix in w:
				var i := iz * w + ix
				if tops[i] == -INF:
					continue
				var x0 := cp.x + float(ix - n) * s - s * 0.5
				var z0 := cp.z + float(iz - n) * s - s * 0.5
				var tp := tops[i]
				var bt := bots[i]
				var gc := grass.lightened(0.04) if (ix + iz) % 2 == 0 else grass
				_lk_quad(Vector3(x0, tp, z0), Vector3(x0 + s, tp, z0), Vector3(x0 + s, tp, z0 + s), Vector3(x0, tp, z0 + s), Vector3.UP, gc, gc, gc, gc)
				var bc := lay.call(bt) as Color
				_lk_quad(Vector3(x0, bt, z0), Vector3(x0 + s, bt, z0), Vector3(x0 + s, bt, z0 + s), Vector3(x0, bt, z0 + s), Vector3.DOWN, bc, bc, bc, bc)
				for d: Vector2i in dirs:
					var jx: int = ix + d.x
					var jz: int = iz + d.y
					var nb := INF   # низ соседа (нет соседа — открыто всё)
					if jx >= 0 and jz >= 0 and jx < w and jz < w and tops[jz * w + jx] != -INF:
						nb = bots[jz * w + jx]
					var y1 := tp if nb == INF else minf(nb, tp)
					if nb != INF and nb <= bt:
						continue
					# открытая часть бока: от низа столбика до низа соседа (или до верха, если соседа нет)
					var ya := bt
					var yb := tp if nb == INF else y1
					var nrm := Vector3(d.x, 0, d.y)
					var ax := x0 + (s if d.x > 0 else 0.0)
					var az := z0 + (s if d.y > 0 else 0.0)
					var ca := lay.call(yb) as Color
					var cb := lay.call(ya) as Color
					if d.x != 0:
						_lk_quad(Vector3(ax, ya, z0), Vector3(ax, ya, z0 + s), Vector3(ax, yb, z0 + s), Vector3(ax, yb, z0), nrm, cb, cb, ca, ca)
					else:
						_lk_quad(Vector3(x0, ya, az), Vector3(x0 + s, ya, az), Vector3(x0 + s, yb, az), Vector3(x0, yb, az), nrm, cb, cb, ca, ca)
		# пара деревьев
		for k in rng.randi_range(0, 2):
			var a := rng.randf() * TAU
			var q := cp + Vector3(cos(a), 0, sin(a)) * R * rng.randf_range(0.3, 0.6)
			var th := rng.randf_range(2.0, 3.2)
			_rl_part(["tree", Vector3(q.x, top, q.z), th, grass.darkened(0.15)])
			_vox_box(Vector3(q.x - 0.2, top, q.z - 0.2), Vector3(q.x + 0.2, top + th, q.z + 0.2), Color(0.4, 0.28, 0.17))
			_vox_blob(Vector3(q.x, top + th + 0.6, q.z), Vector3(1.4, 1.1, 1.4), grass.darkened(0.15), rng)
		var mi := _vox_flush()
		if mi != null:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# встать можно на верх
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = R * 0.8
		cyl.height = 1.0
		cs.shape = cyl
		cs.position = Vector3(cp.x, top - 0.5, cp.z)
		body.add_child(cs)
		world_root.add_child(body)
		if wd.island_chests:
			var key := "sky:" + _poi_key(c)
			if not poi_done.has(key):
				var nchest := interacts.size()
				_spawn_chest(c, 2)
				if interacts.size() > nchest:
					var it: Dictionary = interacts[interacts.size() - 1]
					var nd: Node3D = it["node"]
					nd.position = Vector3(cp.x, top, cp.z)
					it["pos"] = Vector3(cp.x, top + 0.5, cp.z)
					it["poi"] = key

# земля под ногами: HeightMapShape3D с шагом 1 м + невидимые стены по краю карты
func _surf_collision() -> void:
	if is_instance_valid(coll_body):
		coll_body.queue_free()
	coll_floor.clear()
	var body := StaticBody3D.new()
	coll_body = body
	body.set_meta("climb", true)   # сюда герой карабкается (12t_climb.gd)
	world_root.add_child(body)
	var wm := int(float(MAP_W) * CELL)
	var hs := HeightMapShape3D.new()
	if sg_on and surf_hn > 1:
		# гладкая земля: сетка ровно та же, что рисуется (0.5 м). С шагом 1 м у обрывов торчал невидимый уступ
		var fd := surf_hm.duplicate()
		for r: Rect2 in _surf_cut:
			Loading.tick()
			for j in range(maxi(0, ceili(r.position.y / HM_RES)), mini(surf_hn, ceili(r.end.y / HM_RES))):
				for i in range(maxi(0, ceili(r.position.x / HM_RES)), mini(surf_hn, ceili(r.end.x / HM_RES))):
					fd[j * surf_hn + i] = _surf_col(float(i) * HM_RES, float(j) * HM_RES, _lk_vs)
		# карта высот кончается за полметра до края мира — крайний ряд и столбец повторяются
		var n := surf_hn + 1
		var full := PackedFloat32Array()
		for j in n:
			Loading.tick()
			var row := fd.slice(mini(j, surf_hn - 1) * surf_hn, (mini(j, surf_hn - 1) + 1) * surf_hn)
			row.append(row[surf_hn - 1])
			full.append_array(row)
		hs.map_width = n
		hs.map_depth = n
		hs.map_data = full
		var fc := CollisionShape3D.new()
		fc.shape = hs
		fc.scale = Vector3(HM_RES, 1.0, HM_RES)
		fc.position = Vector3(float(n - 1) * HM_RES * 0.5, 0.0, float(n - 1) * HM_RES * 0.5)
		body.add_child(fc)
		_surf_edges(body, float(wm))
		return
	hs.map_width = wm + 1
	hs.map_depth = wm + 1
	var data := PackedFloat32Array()
	data.resize((wm + 1) * (wm + 1))
	# по видимой высоте (кубики, кочки дороги и травы), а не по гладкой карте под ними — иначе на дороге ноги в воздухе/в земле
	var vs := _lk_vs if _lk_vs > 0.0 else 0.25
	for z in wm + 1:
		for x in wm + 1:
			data[z * (wm + 1) + x] = _surf_col(float(x), float(z), vs)
	hs.map_data = data
	var cs := CollisionShape3D.new()
	cs.shape = hs
	cs.position = Vector3(float(wm) * 0.5, 0.0, float(wm) * 0.5)
	body.add_child(cs)
	_surf_edges(body, float(wm))

# невидимые стены по краю карты
func _surf_edges(body: StaticBody3D, fw: float) -> void:
	var o := CELL - 0.5 if _coast_on() else -0.5   # крайняя клетка для игры — не вода (_inb): в океане стена ближе на клетку, иначе у неё идёшь на дно
	for wall: Array in [[Vector3(o, 0, fw * 0.5), Vector3(1, 400, fw)], [Vector3(fw - o, 0, fw * 0.5), Vector3(1, 400, fw)],
			[Vector3(fw * 0.5, 0, o), Vector3(fw, 400, 1)], [Vector3(fw * 0.5, 0, fw - o), Vector3(fw, 400, 1)]]:
		var w := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = wall[1]
		w.shape = b
		w.position = wall[0]
		body.add_child(w)

# ───── МЕШ ЗЕМЛИ: куски 16×16 м, столбики в кубик пещер, дальние — крупнее ─────

func _surf_want(key: Vector2i, pc: Vector2i) -> int:
	return _surf_level(maxi(absi(key.x / 8 - pc.x / 8), absi(key.y / 8 - pc.y / 8)))

func _surf_build_all(pc: Vector2i) -> void:
	_surf_wait_all()
	chunk_nodes.clear()
	surf_lod.clear()
	_big_lod.clear()
	_big_nodes.clear()
	_big_queue.clear()
	_surf_queue.clear()
	_surf_pc = Vector2i(pc.x / 8, pc.y / 8)
	# сразу — подробно только рядом, остальное грубо; уточнится на ходу (в фоне). Считается во всех потоках разом
	var keys: Array[Vector2i] = []
	var steps: Array[int] = []
	var later: Array[Vector2i] = []
	var near_r := Gfx.ground(_wdef()).z + 2
	_surf_r = _surf_far_r()
	for cy in range(0, MAP_H, 8):
		for cx in range(0, MAP_W, 8):
			var key := Vector2i(cx, cy)
			if _big_here(Vector2i(cx / 8, cy / 8) / BIG_N, _surf_pc, false):
				continue   # эту даль целиком закроет большой кусок
			var want := _surf_want(key, pc)
			# дальние куски — не при загрузке, а в фоне в первые секунды (загрузка в разы быстрее)
			var kx := cx / 8 - _surf_pc.x
			var ky := cy / 8 - _surf_pc.y
			if maxi(absi(kx), absi(ky)) > near_r:
				if kx * kx + ky * ky <= _surf_r * _surf_r:
					later.append(key)
				continue
			keys.append(key)
			steps.append(want if want == 1 else 8)
	_bulk_keys = keys
	_bulk_steps = steps
	_bulk_bs = _surf_biomes().duplicate()
	_bulk_out = []
	_bulk_out.resize(keys.size())
	var gid := WorkerThreadPool.add_group_task(_surf_bulk_one, keys.size())
	Loading.wait_group(gid)
	for i in keys.size():
		Loading.tick()
		surf_lod[keys[i]] = steps[i]
		_surf_chunk_apply(keys[i], steps[i], _bulk_out[i])
		if steps[i] != _surf_want(keys[i], pc):
			_surf_queue.append(keys[i])
	later.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - pc).length_squared() < (b - pc).length_squared())
	_surf_queue.append_array(later)
	_big_want(_surf_pc, _surf_r)
	_bulk_out = []

var _bulk_keys: Array[Vector2i] = []
var _bulk_steps: Array[int] = []
var _bulk_bs: Array[SurfaceBiomeDef] = []
var _bulk_out: Array = []

func _surf_bulk_one(i: int) -> void:
	_bulk_out[i] = _surf_chunk_data(_bulk_keys[i], _bulk_steps[i], _bulk_bs)

# ───── ПОДГРУЗКА КУСКОВ В ФОНЕ ─────
# Меш куска считается в рабочем потоке (WorkerThreadPool): там только чтение карты высот и запись в свой буфер.
# В основном потоке — лишь сборка ArrayMesh и подмена узла (1–3 мс), поэтому при ходьбе нет рывков.

var SURF_JOBS := clampi(OS.get_processor_count() - 2, 2, 6)   # сколько кусков считается одновременно
const SURF_APPLY := 2         # сколько готовых кусков ставится за кадр
var _surf_jobs := {}          # кусок → id задачи
var _surf_ready: Array = []   # [кусок, шаг, поколение, SBuf]
var _surf_mx := Mutex.new()
var _surf_redo: Array[Vector2i] = []   # куски на перекраску
var _surf_gen := 0            # растёт при перестройке мира: старые результаты выбрасываются

# буфер меша куска: у каждой задачи свой (общие _lk_* из потока трогать нельзя)
class SBuf:
	const SEAM := 0.006
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var ii := PackedInt32Array()
	var uv := PackedVector2Array()    # рельеф скал (07g): x — насколько здесь скала, y = 1 — в uv2 лежит наклон стены
	var uv2 := PackedVector2Array()

	func _grow(v: Vector3, m: Vector3, n: Vector3) -> Vector3:
		var e := Vector3(signf(v.x - m.x), signf(v.y - m.y), signf(v.z - m.z)) * SEAM
		if absf(n.y) < 0.5:
			e = Vector3(0.0, minf(e.y, 0.0), 0.0)   # бока — только вниз, иначе торчат над верхом и за угол
		return v + e - n * e.dot(n)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ca: Color, cb: Color, c3: Color, cd: Color) -> void:
		if (b - a).cross(c - a).dot(n) > 0.0:
			var tmp := b
			b = d
			d = tmp
			var tc := cb
			cb = cd
			cd = tc
		var m := (a + b + c + d) * 0.25
		var base := vv.size()
		vv.append(_grow(a, m, n))
		vv.append(_grow(b, m, n))
		vv.append(_grow(c, m, n))
		vv.append(_grow(d, m, n))
		for k in 4:
			nn.append(n)
		cc.append(ca)
		cc.append(cb)
		cc.append(c3)
		cc.append(cd)
		ii.append(base)
		ii.append(base + 1)
		ii.append(base + 2)
		ii.append(base)
		ii.append(base + 2)
		ii.append(base + 3)

	func box(mn: Vector3, mx: Vector3, col: Color) -> void:
		var t := col.lightened(0.06)
		var sd := col.darkened(0.15)
		quad(Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3.UP, t, t, t, t)
		quad(Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mn.x, mx.y, mn.z), Vector3.FORWARD, sd, sd, col, col)
		quad(Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3.BACK, sd, sd, col, col)
		quad(Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mn.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3(mn.x, mx.y, mn.z), Vector3.LEFT, sd, sd, col, col)
		quad(Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z), Vector3.RIGHT, sd, sd, col, col)

# Земля строится только вокруг героя, чуть дальше дымки: на огромной карте всех кусков было бы больше шестнадцати тысяч
var _surf_r := 9999          # радиус, кусков
var _far_mmi: Array = []     # деревья и камни (кучки копий): дальше дымки не рисуются
var _far_now := -1.0

func _surf_far_r() -> int:
	if Game.nature_only():
		return 9999
	return maxi(12, int(ceil(_surf_far_m() / 16.0)))

func _surf_far_m() -> float:
	var f := maxf(100.0, _wdef().view_far)
	if _surf_env != null and _surf_env.fog_enabled:
		f = maxf(f, _surf_env.fog_depth_end if _fog_own <= 0.0 else _fog_own)
	return f * 1.3 + 16.0

# Вдали деревья и камни рисуются не кучками по 32 м, а сразу по 128 м: места те же, а поручений видеокарте в разы меньше.
# Кубики там вдвое крупнее обычных дальних (world.tres far_rough): каждый и так меньше точки экрана.
# Кучки поменьше прячет сам движок (visibility_parent): они видны, только пока большая ближе FAR_JOIN.
const FAR_CELLS := 4          # кучек в стороне большой
const FAR_JOIN := 240.0       # м до середины большой; ближе — тени солнца (100 м) и подробные деревья (tree_lod_m)
var _far_sets := {}           # "меш|большая кучка" → {item, mesh, xs, kids}

# bkey — "меш|x,y" кучки; item — ключ в _rl_items; mesh — каким он виден издалека; kids — её узлы (у дерева два: подробный и огрублённый)
# отдаёт большую кучку и номер первой из этих копий в ней
func _far_add(bkey: String, item: String, mesh: Mesh, xs: Array, kids: Array[GeometryInstance3D]) -> Array:
	var at := bkey.get_slice("|", bkey.get_slice_count("|") - 1).split(",")
	var k := "%s#%d,%d" % [item, int(at[0]) / FAR_CELLS, int(at[1]) / FAR_CELLS]
	if not _far_sets.has(k):
		_far_sets[k] = {"item": item, "mesh": mesh, "xs": [], "kids": []}
	var first := (_far_sets[k]["xs"] as Array).size()
	(_far_sets[k]["xs"] as Array).append_array(xs)
	(_far_sets[k]["kids"] as Array).append_array(kids)
	return [_far_sets[k], first]

# Тень кучки деревьев или камней — отдельным узлом с упрощённым двойником меша (VoxGrid.shade_twin): тень та же, граней в разы меньше
func _shade_add(src: MultiMeshInstance3D, xs: Array, item: String, kids: Array[GeometryInstance3D]) -> void:
	if src.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return
	var mm := MultiMesh.new()   # не duplicate(): тот читает места копий обратно с видеокарты
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _shade_mesh(src.multimesh.mesh)
	mm.instance_count = xs.size()
	for j in xs.size():
		mm.set_instance_transform(j, xs[j])
	(_rl_items[item]["shades"] as Array).append(mm)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	src.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = src.visibility_range_end
	mmi.visibility_range_end_margin = src.visibility_range_end_margin
	mmi.visibility_range_fade_mode = src.visibility_range_fade_mode
	if src.has_meta("tree_lod"):
		mmi.set_meta("tree_lod", src.get_meta("tree_lod"))
	_far_mmi.append(mmi)
	world_root.add_child(mmi)
	kids.append(mmi)

static func _shade_mesh(m: Mesh) -> Mesh:
	return m.get_meta("shade") as Mesh if m != null and m.has_meta("shade") else m   # у реалистичных двойника нет: тень от них самих

# людей и роботов дальше people_far не видно: на экране это пара точек, а стоят они как шестнадцать предметов каждый
func _far_people(n: Node) -> void:
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = _wdef().people_far

func _far_build(shadow := false) -> void:
	for k: String in _far_sets:
		var f: Dictionary = _far_sets[k]
		var kids: Array = f["kids"]
		if kids.filter(func(g: GeometryInstance3D) -> bool: return g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY).size() < 2:
			continue
		var xs: Array = f["xs"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = f["mesh"]
		(_rl_items[f["item"]]["sets"][2] as Array).append(mm)
		f["mm"] = mm
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_begin = maxf(FAR_JOIN, _wdef().tree_lod_m + _wdef().tree_lod_margin + 80.0)
		if not shadow:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_far_mmi.append(mmi)
		world_root.add_child(mmi)
		for c: GeometryInstance3D in kids:
			c.visibility_parent = c.get_path_to(mmi)
	for f: Dictionary in _far_sets.values():   # деревья помнят свою кучку (tree_at), а списки ей больше не нужны
		f.erase("xs")
		f.erase("kids")
	_far_sets.clear()

# дымку отодвинули (view_far, вид с горы) — деревья и камни видны дальше
func _far_tick() -> void:
	var f := _surf_far_m() + 24.0 if not Game.nature_only() else 0.0
	if absf(f - _far_now) < 8.0:
		return
	_far_now = f
	for mi: Variant in _far_mmi:
		if is_instance_valid(mi) and (int((mi as Node).get_meta("tree_lod", 1)) == 1 or (mi as GeometryInstance3D).visibility_range_end <= 0.0):
			(mi as GeometryInstance3D).visibility_range_end = f

func _surf_level(d: int) -> int:
	return _surf_lvl(Gfx.ground(_wdef()), d)

# g — подробность в кусках: lod_near, lod_mid, lod_far (world.tres, а в окне «Настройки» её можно снизить)
func _surf_lvl(g: Vector4i, d: int) -> int:
	if d <= g.x:
		return 1
	if d <= g.y:
		return 2
	if d <= g.z:
		return 4
	return 8 if g.w <= 0 or d <= g.w else 16   # 16 — только при сниженной подробности

# нужная подробность с запасом: огрубляем кусок, только когда отошли на кусок дальше порога
# (иначе на границе кусок перестраивается туда-сюда)
func _surf_want_h(key: Vector2i, pc: Vector2i, cur: int) -> int:
	var d := maxi(absi(key.x / 8 - pc.x / 8), absi(key.y / 8 - pc.y / 8))
	var w := _surf_level(d)
	if w > cur and _surf_level(d - 1) <= cur:
		return cur
	return w

func _surf_job(key: Vector2i, step: int, gen: int, bs: Array[SurfaceBiomeDef]) -> void:
	var b := _surf_chunk_data(key, step, bs)
	_surf_mx.lock()
	_surf_ready.append([key, step, gen, b])
	_surf_mx.unlock()

# дождаться всех задач и выбросить их результаты (перестройка мира, уход в пещеру, выход)
func _surf_wait_all() -> void:
	_surf_gen += 1
	for t: Vector2i in _big_jobs.keys():
		WorkerThreadPool.wait_for_task_completion(int(_big_jobs[t]))
	_big_jobs.clear()
	for key: Vector2i in _surf_jobs.keys():
		WorkerThreadPool.wait_for_task_completion(int(_surf_jobs[key]))
	_surf_jobs.clear()
	_surf_mx.lock()
	_surf_ready.clear()
	_big_ready.clear()
	_surf_mx.unlock()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_EXIT_TREE:
		_surf_wait_all()
		_mob3d_stop()

# каждые 0.3 с при смене куска: какие куски не той подробности — в очередь (ближние первыми)
# земля ещё достраивается (для стоп-кадра: Gfx.hold)
func _surf_busy() -> bool:
	return surface and (surf_lod.is_empty() or _gfx_again or not (_surf_queue.is_empty() and _surf_jobs.is_empty() and _surf_redo.is_empty()
		and _big_queue.is_empty() and _big_jobs.is_empty()))

# герой перенёсся далеко: подробная земля вокруг него — сразу, остальное дойдёт на ходу
func _surf_near_now(pc: Vector2i) -> void:
	_surf_wait_all()
	var pk := Vector2i(pc.x / 8, pc.y / 8)
	var r := Gfx.ground(_wdef()).z + 2 + BIG_N   # большой кусок уходит целиком: на его месте нужны все мелкие
	var keys: Array[Vector2i] = []
	var steps: Array[int] = []
	for y in range(maxi(0, pk.y - r), mini((MAP_H + 7) / 8, pk.y + r + 1)):
		for x in range(maxi(0, pk.x - r), mini((MAP_W + 7) / 8, pk.x + r + 1)):
			var key := Vector2i(x * 8, y * 8)
			var want := _surf_want(key, pc)
			if not _big_here(Vector2i(x, y) / BIG_N, pk, false) and int(surf_lod.get(key, 0)) != want:
				keys.append(key)
				steps.append(want)
	_bulk_keys = keys
	_bulk_steps = steps
	_bulk_bs = _surf_biomes().duplicate()
	_bulk_out = []
	_bulk_out.resize(keys.size())
	Loading.wait_group(WorkerThreadPool.add_group_task(_surf_bulk_one, keys.size()))
	for t: Vector2i in _big_lod.keys():
		if not _big_here(t, pk, false):
			_big_drop(t)
	for i in keys.size():
		_surf_chunk_apply(keys[i], steps[i], _bulk_out[i])
	_bulk_out = []
	_surf_recheck()

func _surf_stream(delta: float) -> void:
	if not get_tree().paused:
		_fire_tick(delta)   # костёр можно сложить и в пещере
	if not surface:
		return
	_sg_tick(delta)
	_water_tick(delta)
	_rl_tick(delta)
	_surf_t += delta
	if _gfx_again and _surf_queue.is_empty() and _surf_jobs.is_empty() and _surf_redo.is_empty() and _big_queue.is_empty() and _big_jobs.is_empty():
		_gfx_again = false   # куски, которые считались в момент смены подробности, могли остаться со старой
		_surf_recheck()
	var pc := _cell_of(player.global_position)
	var pk := Vector2i(pc.x / 8, pc.y / 8)
	_far_tick()
	var far_r := _surf_far_r()
	if _surf_t > 0.3 and (pk != _surf_pc or far_r != _surf_r):
		_surf_t = 0.0
		_surf_pc = pk
		_surf_r = far_r
		_surf_queue.clear()
		# ушли далеко — кусок больше не нужен (с запасом в два, чтобы на границе не строить туда-сюда)
		for key: Vector2i in surf_lod.keys():
			var ox := key.x / 8 - pk.x
			var oy := key.y / 8 - pk.y
			if ox * ox + oy * oy > (far_r + 2) * (far_r + 2):
				_surf_chunk_drop(key)
		_big_want(pk, far_r)
		# ключ сортировки — одно число (расстояние² × 2^20 + номер куска): встроенная сортировка вместо лямбды
		# (на большой карте ~1300 кусков сортировка лямбдой стоила ~5 мс при каждом переходе на новый кусок)
		var g := Gfx.ground(_wdef())
		var keys := PackedInt64Array()
		for ky in range(maxi(0, pk.y - far_r), mini((MAP_H + 7) / 8, pk.y + far_r + 1)):
			for kx in range(maxi(0, pk.x - far_r), mini((MAP_W + 7) / 8, pk.x + far_r + 1)):
				var ex := kx - pk.x
				var ey := ky - pk.y
				if ex * ex + ey * ey > far_r * far_r or _big_lod.has(Vector2i(kx, ky) / BIG_N) or _big_here(Vector2i(kx, ky) / BIG_N, pk, false):
					continue
				var cur := int(surf_lod.get(Vector2i(kx * 8, ky * 8), 0))   # 0 — ещё не построен
				var cmp := cur if cur > 0 else 8
				var d := maxi(absi(ex), absi(ey))
				var w := _surf_lvl(g, d)
				if w > cmp and _surf_lvl(g, d - 1) <= cmp:
					w = cmp
				if cur != w:
					var dx := kx * 8 - pc.x
					var dy := ky * 8 - pc.y
					keys.append((dx * dx + dy * dy) * 1048576 + ky * 1024 + kx)
		keys.sort()
		for k: int in keys:
			var lo := k & 1048575
			_surf_queue.append(Vector2i((lo & 1023) * 8, (lo >> 10) * 8))
	_big_stream()
	# готовые куски — на место
	# готовые куски ставим, пока укладываемся в ~3 мс кадра (не меньше SURF_APPLY)
	var t0 := Time.get_ticks_usec()
	var n_ap := 0
	var n_vtx := 0
	while true:
		_surf_mx.lock()
		var r: Array = _surf_ready.pop_front() if not _surf_ready.is_empty() else []
		_surf_mx.unlock()
		if r.is_empty():
			break
		n_ap += 1
		var key: Vector2i = r[0]
		if _surf_jobs.has(key):
			WorkerThreadPool.wait_for_task_completion(int(_surf_jobs[key]))   # уже готова: только освобождает задачу
			_surf_jobs.erase(key)
		if int(r[2]) == _surf_gen and not _big_lod.has(key / 8 / BIG_N):   # пока считался, даль успел закрыть большой кусок
			var nv := (r[3] as SBuf).vv.size()
			# за кадр — не больше ~30 тыс. вершин (сборка меша ≈ 1 мс на 10–15 тыс. вершин); тяжёлый кусок идёт один
			if n_vtx > 0 and n_vtx + nv > 30000:
				_surf_mx.lock()
				_surf_ready.push_front(r)
				_surf_mx.unlock()
				break
			_surf_chunk_apply(key, int(r[1]), r[3])
			n_vtx += nv
		if n_vtx > 30000 or Time.get_ticks_usec() - t0 > 3000:
			break
	# перекраска (поменяли цвета в world.tres): все куски заново, ближние первыми
	var guard := _surf_redo.size()
	while _surf_jobs.size() < SURF_JOBS and not _surf_redo.is_empty() and guard > 0:
		guard -= 1
		var key: Vector2i = _surf_redo.pop_front()
		if _surf_jobs.has(key):
			_surf_redo.append(key)   # старая задача ещё считается — позже
			continue
		_surf_jobs[key] = WorkerThreadPool.add_task(_surf_job.bind(key, _surf_want_h(key, pc, int(surf_lod.get(key, 8))), _surf_gen, _surf_biomes().duplicate()))
	# новые задачи
	while _surf_jobs.size() < SURF_JOBS and not _surf_queue.is_empty():
		var key: Vector2i = _surf_queue.pop_front()
		if _surf_jobs.has(key):
			continue
		var want := _surf_want_h(key, pc, int(surf_lod.get(key, 8)))
		if want == int(surf_lod.get(key, 0)) or _big_lod.has(key / 8 / BIG_N):
			continue
		_surf_jobs[key] = WorkerThreadPool.add_task(_surf_job.bind(key, want, _surf_gen, _surf_biomes().duplicate()))

# ───── БОЛЬШИЕ КУСКИ ВДАЛИ ─────
# Кусок земли 16×16 м — отдельное поручение видеокарте, и вдали, где в нём всего пара сотен треугольников, на поручения уходит
# больше времени, чем на саму землю. Поэтому дальше lod_far куски 4×4 живут одним мешем 64×64 м: треугольники те же, вид тот же.
# Замена разом: большой кусок встаёт в том же кадре, в котором уходят его малые, и наоборот — дыр и двойной земли нет.
const BIG_N := 4              # малых кусков в стороне большого
var _big_lod := {}            # большой кусок → шаг; −1 — устарел (сменили цвета или вид), ждёт замены
var _big_nodes := {}          # большой кусок → MeshInstance3D
var _big_queue: Array[Vector2i] = []
var _big_jobs := {}
var _big_ready: Array = []    # [большой кусок, шаг (0 — разобрать на малые), поколение, [SBuf]]

# расстояние в малых кусках от героя до ближайшего малого куска внутри большого
func _big_dist(t: Vector2i, pk: Vector2i) -> Vector2i:
	var a := t * BIG_N
	return Vector2i(maxi(0, maxi(a.x - pk.x, pk.x - a.x - BIG_N + 1)), maxi(0, maxi(a.y - pk.y, pk.y - a.y - BIG_N + 1)))

# быть ли здесь большому куску; now — он уже стоит (запас в кусок, чтобы на границе не менять туда-сюда)
func _big_here(t: Vector2i, pk: Vector2i, now: bool) -> bool:
	var d := _big_dist(t, pk)
	return maxi(d.x, d.y) > Gfx.ground(_wdef()).z + (1 if now else 2)

func _big_want(pk: Vector2i, far_r: int) -> void:
	_big_queue.clear()
	var g := Gfx.ground(_wdef())
	for t: Vector2i in _big_lod.keys():
		var out := _big_dist(t, pk).length_squared()
		if out > (far_r + 2) * (far_r + 2) or (out > far_r * far_r and int(_big_lod[t]) < 0):
			_big_drop(t)
	var keys := PackedInt64Array()
	var last := Vector2i((MAP_W + 7) / 8 - 1, (MAP_H + 7) / 8 - 1) / BIG_N
	for ty in range(maxi(0, pk.y - far_r) / BIG_N, mini(last.y, (pk.y + far_r) / BIG_N) + 1):
		for tx in range(maxi(0, pk.x - far_r) / BIG_N, mini(last.x, (pk.x + far_r) / BIG_N) + 1):
			var t := Vector2i(tx, ty)
			var d := _big_dist(t, pk)
			if d.length_squared() > far_r * far_r:
				continue
			var now := _big_lod.has(t)
			var want := _surf_lvl(g, maxi(d.x, d.y)) if _big_here(t, pk, now) else 0
			if want != int(_big_lod.get(t, 0)):
				keys.append(d.length_squared() * 1048576 + ty * 1024 + tx)
	keys.sort()
	for k: int in keys:
		_big_queue.append(Vector2i(k & 1023, (k & 1048575) >> 10))

func _big_stream() -> void:
	_surf_mx.lock()
	var r: Array = _big_ready.pop_front() if not _big_ready.is_empty() else []
	_surf_mx.unlock()
	if not r.is_empty():
		var t: Vector2i = r[0]
		if _big_jobs.has(t):
			WorkerThreadPool.wait_for_task_completion(int(_big_jobs[t]))
			_big_jobs.erase(t)
		if int(r[2]) == _surf_gen:
			_big_apply(t, int(r[1]), r[3])
	while _big_jobs.size() < SURF_JOBS and not _big_queue.is_empty():
		var t: Vector2i = _big_queue.pop_front()
		if _big_jobs.has(t):
			continue
		var d := _big_dist(t, _surf_pc)
		var now := _big_lod.has(t)
		var step := _surf_lvl(Gfx.ground(_wdef()), maxi(d.x, d.y)) if _big_here(t, _surf_pc, now) else 0
		if step == int(_big_lod.get(t, 0)):
			continue
		_big_jobs[t] = WorkerThreadPool.add_task(_big_job.bind(t, step, _surf_gen, _surf_biomes().duplicate()))

# малые куски большого, что попадают на карту
func _big_keys(t: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in BIG_N:
		for x in BIG_N:
			var k := (t * BIG_N + Vector2i(x, y)) * 8
			if k.x < MAP_W and k.y < MAP_H:
				out.append(k)
	return out

func _big_job(t: Vector2i, step: int, gen: int, bs: Array[SurfaceBiomeDef]) -> void:
	var out: Array[SBuf] = []
	var sum := SBuf.new()
	for k in _big_keys(t):
		var b := _surf_chunk_data(k, step if step > 0 else 8, bs)
		if step == 0:
			out.append(b)
			continue
		var base := sum.vv.size()
		for i in b.ii.size():
			b.ii[i] += base
		sum.vv.append_array(b.vv)
		sum.nn.append_array(b.nn)
		sum.cc.append_array(b.cc)
		sum.ii.append_array(b.ii)
	if step > 0:
		out.append(sum)
	_surf_mx.lock()
	_big_ready.append([t, step, gen, out])
	_surf_mx.unlock()

func _big_apply(t: Vector2i, step: int, bufs: Array[SBuf]) -> void:
	_big_drop(t)
	var ks := _big_keys(t)
	if step == 0:
		for i in ks.size():
			_surf_chunk_apply(ks[i], 8, bufs[i])
		_surf_recheck()   # ближние из них тут же попросят подробность
		return
	for k in ks:
		_surf_chunk_drop(k)
	_big_lod[t] = step
	var mi := _surf_mesh(bufs[0])
	if mi != null:
		_big_nodes[t] = mi

func _big_drop(t: Vector2i) -> void:
	var old: Variant = _big_nodes.get(t)
	if is_instance_valid(old):
		(old as Node).queue_free()
	_big_nodes.erase(t)
	_big_lod.erase(t)

# цвета или вид земли поменялись: старые стоят, пока не готовы новые
func _big_redo() -> void:
	for t: Vector2i in _big_lod.keys():
		_big_lod[t] = -1
	_surf_recheck()

# ───── ОКНО «ГРАФИКА» (scripts/autoload/gfx.gd) ─────
var _gfx_again := false

func _surf_recheck() -> void:
	_surf_pc = Vector2i(-9999, -9999)
	_surf_t = 1.0

func _gfx_changed(key: String) -> void:
	if key == "glow" or key == "":
		Gfx.environment(env, null)
		Gfx.environment(_surf_env, _surf_cattr)
	if key == "rays" or key == "":
		set("_dn_t", 0.0)   # силу лучей пересчитает смена суток
		if not bool(Gfx.value("rays")):
			call("_rays_set", 0.0, Color.WHITE, 1.0)
			call("_rays_tick", 0.0)
	if not surface:
		return   # землю, деревья и облака учтёт сборка надмира
	if key == "clouds" or key == "":
		_gfx_clouds()
	if key == "detail" or key == "":
		_gfx_trees()
		_surf_recheck()
		_gfx_again = true
	if key in ["real", ""]:
		_rl_switch()
	if key in ["ground", "grass", "detail", ""]:
		_sg_switch()
	if (key == "grass" or key == "") and not sg_on:
		# трава — часть меша земли, есть только на подробных кусках: пересобрать их в фоне
		var pc := _cell_of(player.global_position)
		_surf_redo.clear()
		for k: Vector2i in surf_lod.keys():
			if int(surf_lod[k]) <= 2:
				_surf_redo.append(k)
		_surf_redo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return (a - pc).length_squared() < (b - pc).length_squared())

func _gfx_clouds() -> void:
	_sky_layer_set()
	if not is_instance_valid(clouds_root):
		return
	for i in clouds_root.get_child_count():
		(clouds_root.get_child(i) as Node3D).visible = Gfx.cloud_on(i)

# где деревья сменяются огрублёнными (мета tree_lod — у каждой группы деревьев: 0 — подробные, 1 — огрублённые)
func _gfx_trees() -> void:
	var wd := _wdef()
	var m := Gfx.trees_m(float(wd.tree_lod_m))
	for n in world_root.get_children():
		if n.has_meta("tree_lod"):
			if int(n.get_meta("tree_lod")) == 0:
				(n as GeometryInstance3D).visibility_range_end = m
			else:
				(n as GeometryInstance3D).visibility_range_begin = m

# ───── ПРАВКА НА ХОДУ (только при запуске из редактора) ─────
# Сохранила world.tres, биом, землю или surface_look.tscn (Ctrl+S) — игра через секунду подхватывает:
#  • поменялись только цвета земли/песка/цветов, частота цветов и травы, подробность вдали — куски перекрашиваются в фоне;
#  • поменялось что-то ещё (рельеф, вода, деревья, биомы, враги) — надмир строится заново (несколько секунд), герой на месте;
#  • поменялась сцена вида — окружение, размытие, солнце и камера обновляются сразу.
# F9 — то же принудительно (перестроить надмир целиком).

const HOT_LOOK := ["cliff_look", "cliff_scale", "ground_stretch", "ground_turn", "ground_shift", "cliff_stretch", "cliff_turn", "cliff_shift", "road_stretch", "road_turn", "road_shift", "cracks", "lines", "line_color", "side_color", "road_tex", "road_normal", "road_size", "road_own_color", "road_color", "road_tint", "road_edge_soft", "road_edge_rough",
	"ruts", "rut_gap", "rut_width", "grass_middle", "grass_patches", "title",
	"blades", "blade_height", "blade_color", "ground_tex", "ground_normal", "ground_size", "ground_own_color",
	"cliff_tex", "cliff_normal", "cliff_size", "cliff_own_color", "sandy", "snowy", "beach_color", "grass_color", "cliff_color", "sand_color", "beach_height", "flower_color", "flower_color_2", "flowers", "grass_tufts",
	"air", "air_color", "air_color2", "air_size", "air_fall", "air_wind", "air_leaves", "air_leaf",
	"lod_near", "lod_mid", "lod_far", "voxel_relief", "relief_noise", "hill_view", "hill_haze", "view_far", "find_see", "finds_on_map", "finds_map_far", "cloud_lit", "cloud_shade", "cloud_soft", "cloud_sun_tint", "cloud_warm", "cloud_warm_amount", "cloud_bright", "cirrus_alpha",
	"cloud_realism", "cloud_puff", "cloud_puff_scale", "cloud_erode", "cloud_rim", "cloud_under", "sky_clouds", "sky_cloud_scale", "sky_cloud_speed",
	"sky_cloud_wind", "sky_cloud_soft", "sky_cloud_alpha", "sky_cloud_shadow", "sky_cloud_stretch"]
# то, что игра читает на ходу: правка действует сразу, мир не перестраивается
const HOT_LIVE := ["xp_level_step", "xp_gray_gap", "plate_level_colors",
	"night_shadows", "night_max", "night_every", "night_dist", "night_hp", "night_dmg", "night_speed", "night_xp", "night_lvl", "night_color", "night_eyes", "night_kinds",
	"rest_cost", "smith_cost", "smith_growth", "smith_dmg", "smith_max", "tower_reveal", "shards_needed",
	"highway_title", "highway_text", "name_tower", "name_shrine", "name_ruin", "name_birds", "reveal_radius", "discover_xp", "cloud_speed", "day_night", "torch_color", "torch_energy", "torch_range", "campfire_cost",
	"weather_on", "weather_fade", "rain_drops", "rain_area", "rain_speed", "rain_drop", "rain_shelter", "lightning_dist", "lightning_damage", "lightning_warn", "metal_weapons", "lightning_flash",
	"needs_enabled", "cold_rate", "cold_rate_dusk", "rain_cold", "cloth_warm", "warm_day", "warm_fire", "warm_radius", "tired_minutes", "rest_sit", "rest_sit_to", "tired_stamina", "cold_look", "cold_breath", "cold_shiver", "needs_slow", "needs_stamina",
	"heat_rate", "cool_rate", "umbrella_shade", "umbrella_auto", "shade_works", "warm_in_heat", "frost_rate", "plain_warm", "climate_damage", "climate_min_hp",
	"quests_offered", "quests_active", "quest_weight_hunt", "quest_weight_gather", "quest_weight_clear", "quest_weight_delve", "hunt_min", "hunt_max",
	"gold_per_quest", "xp_per_quest", "quests_by_level", "quest_level_ahead", "elder_hunt", "elder_ask", "elder_wait", "elder_done",
	"goals_on", "goals_title", "goals_count", "goals_level_ahead", "goals_level_behind", "goals_finds", "goals_caves", "goals_towers", "goals_villages",
	"note_cave", "note_tower", "note_village", "note_danger", "goals_points", "goals_next_skill", "npc_offers", "npc_look_at",
	"npc_type_speed", "npc_ask", "npc_ask_one", "npc_none", "npc_busy", "npc_thanks", "npc_bye", "npc_done", "story_show_future",
	"npc_portrait", "npc_portrait_size", "npc_portrait_zoom", "npc_portrait_turn", "npc_portrait_pictures", "npc_portrait_pixel", "npc_pic_any",
	"mount_speed", "mount_jump", "mount_cam", "mount_fly", "mount_fly_lift", "mount_fly_cost", "mount_glide", "mount_fly_max", "ocean_text", "horizon_clear", "horizon_fade", "horizon_mist", "horizon_mist_soft", "start_field", "start_field_size", "start_crater", "start_view_fields", "start_view_grass", "start_view_colors"]
# слова и дела жителя берутся из файла при разговоре, постройка мира им не нужна
const HOT_VILLAGER := ["hello", "more_words", "kinds", "picture_m", "picture_f"]
const HOT_REPAINT := ["res://config/surface_biomes/", "res://config/roads/", "res://config/zones/", "res://config/skyway.tres"]   # здесь есть цвета: перекрасить без постройки
# у каждого мира свои (заданы в окне «Новый мир» и лежат в сохранении): правка world.tres меняет их и в текущем мире
const HOT_OPTS := ["mob_density", "sky_islands"]
const HOT_BASE := ["mountains", "cliffs"]   # тоже свои у каждого мира, но это рельеф: он не меняется, когда мир уже создан
# то же для полей, записанных в мир вместе с рельефом (Game.LAND). Остальной рельеф правкой меняется только в пробном мире: свой мир не сдвинется
const HOT_LAND := ["roads", "highway"]
var _hot_t := 0.0
var _hot_mt := {}
var _hot_was_dirs := {}
var _hot_keep: Array = []  # файлы, какими их знает игра: без ссылки Godot забыл бы их, и новое сравнивалось бы с новым
var _hot_seen := []        # правка, что ждёт постройки (F9): второй раз о ней не говорить
var hot_waits := false     # есть записанные правки, которых в мире ещё не видно
var hot_kept := 0          # сколько правок рельефа этот мир не взял: он уже создан, они для новых миров
var hot_secs := 0.0        # сколько секунд заняла последняя постройка мира

# правки рельефа из world.tres — в запись этого мира. Возвращает, сколько правок он не взял
func _hot_land(nw: WorldDef, was: Dictionary) -> int:
	var opts: Dictionary = (Game.sv.get("world", {}) as Dictionary).get("opts", {})
	var land: Dictionary = (opts.get("land", {}) as Dictionary).duplicate()
	var took := false
	var kept := 0
	for nm: String in Game.land_fields():
		if nw.get(nm) == was[nm]:
			continue
		if Game.trial() or HOT_LAND.has(nm):
			land[nm] = nw.get(nm)
			took = true
		else:
			kept += 1
	if took:
		Game.set_world_opt("land", land)
	for nm: String in HOT_BASE:
		if nw.get(nm) == was[nm] or not opts.has(nm):
			continue
		if Game.trial():
			Game.set_world_opt(nm, nw.get(nm))
		else:
			kept += 1
	return kept

# отпечаток файла по содержимому: время изменения считается в секундах, две записи за секунду не различить
# live — прямо с диска; проверка раз в секунду берёт отпечатки, снятые в фоне (scripts/common/file_watch.gd)
func _hot_mtime(path: String, live := false) -> String:
	var p := ProjectSettings.globalize_path(path)
	return FileAccess.get_md5(p) if live else FileWatch.md5(p)

# всё, кроме «косметики», в одну строку — чтобы понять, нужен ли рельеф заново
# full — вместе с «косметикой», без одного неба: так видно, что мир не нужно даже перекрашивать
func _hot_sig(r: Resource, full := false) -> String:
	var out := ""
	for p: Dictionary in r.get_property_list():
		var nm := String(p["name"])
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or (r is SurfaceBiomeDef and SurfaceBiomeDef.sky_field(nm)):
			continue
		if not full and (HOT_LOOK.has(nm) or HOT_LIVE.has(nm) or nm == "look_scene" or (r is VillagerDef and HOT_VILLAGER.has(nm))):
			continue
		var v: Variant = r.get(nm)
		if v is Array:
			for it: Variant in v:
				out += _hot_sig(it, full) if it is Resource else str(it)
				out += ";"
		elif v is Resource:
			out += _hot_sig(v, full)
		else:
			out += nm + "=" + str(v) + ";"
	return out

var _hot_deps := {}   # отпечаток сцены вида → её файлы

# сцена вида + её .tres (surface_env.tres и т. п.): правка любого из них — пересобрать вид
func _hot_look_md5(lp: String) -> String:
	var out := _hot_mtime(lp)
	if not _hot_deps.has(out):   # из чего состоит сцена, спрашиваем, только когда она поменялась: для этого её надо читать целиком
		_hot_deps = {out: ResourceLoader.get_dependencies(lp)}
	for pth in _hot_look_files(lp):
		out += _hot_mtime(pth)
	return out

func _hot_look_files(lp: String) -> Array[String]:
	var out: Array[String] = []
	for d: String in _hot_deps.get(_hot_mtime(lp), []):
		var pth := d.get_slice("::", d.get_slice_count("::") - 1)
		if pth.begins_with("uid://"):
			pth = ResourceUID.uid_to_path(pth)
		if pth.ends_with(".tres") and FileAccess.file_exists(pth):
			out.append(pth)
	return out

func _hot_dir_files() -> Array:
	var out := ["res://config/skyway.tres"] if ResourceLoader.exists("res://config/skyway.tres") else []
	for dir: String in ["res://config/trees/", "res://config/rocks/", "res://config/materials/", "res://config/surface_biomes/", "res://config/clothes/", "res://config/zones/", "res://config/roads/", "res://config/villagers/"]:   # породы раньше биомов и земель
		if not DirAccess.dir_exists_absolute(dir):
			continue
		var fs := Array(FileWatch.files(dir))
		fs.sort()
		for f: String in fs:
			if f.ends_with(".tres"):
				out.append(dir + f)
	for dir: String in ["res://config/finds/", "res://config/shelters/", "res://config/captured/", "res://config/oil_lakes/"]:   # находки, приюты, захваченные места, мазутные озёра
		if DirAccess.dir_exists_absolute(dir):
			for f: String in FileWatch.files(dir):
				if f.ends_with(".tres"):
					out.append(dir + f)
	return out

# ждать ли F9 вместо постройки сразу (game_config → «Пульт экспериментов» → surf_rebuild)
func _hot_must_wait() -> bool:
	return try_biome == null and (CFG.surf_rebuild == 1 or CFG.surf_rebuild == 2 and _wdef().size_cells > 320)

func _hot_eta() -> String:
	return "примерно %d с" % ceili(hot_secs) if hot_secs > 0.0 else "на большом мире до минуты"

# бывает ли, что правка этого файла обходится без постройки
func _hot_light(pth: String) -> bool:
	return pth.contains("/villagers/") or HOT_REPAINT.any(func(d: String) -> bool: return pth.begins_with(d))

# нужна ли этим правкам постройка мира; файлы читаются в сторону, игра их ещё не видит
func _hot_needs_build(mw: String, mz: Dictionary) -> bool:
	var was: Dictionary = _hot_mt.get("zt", {})
	if mz.size() != was.size():
		return true
	for pth: String in mz:
		if mz[pth] == was.get(pth, ""):
			continue
		if not _hot_light(pth):
			return true
		if _hot_sig(ResourceLoader.load(pth, "", ResourceLoader.CACHE_MODE_IGNORE)) != _hot_sig(load(pth)):
			return true
	if mw == String(_hot_mt["w"]):
		return false
	var was_w: WorldDef = load("res://config/world.tres")
	var nw := ResourceLoader.load("res://config/world.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as WorldDef
	return nw != null and _hot_sig(nw) != _hot_sig(was_w)

# путь → отпечаток
func _hot_dir_mtimes(live := false) -> Dictionary:
	if live:
		FileWatch.forget()
	var out := {}
	for pth: String in _hot_dir_files():
		out[pth] = _hot_mtime(pth, live)
	return out

# файлы, что действуют на ходу целиком: палатка и костёр, погода, ночные чудища, истории, вид воды и костров
const HOT_LIVE_FILES := ["res://config/ink.tres", "res://config/hero_figures/", "res://config/hero_faces/", "res://config/icons.tres", "res://config/craft.tres", "res://config/recipes/", "res://config/camp.tres", "res://config/story.tres", "res://config/story_dream_fields.tres", "res://config/tower_path.tres", "res://config/night_mobs/", "res://config/weather/", "res://config/water.tres", "res://config/fire.tres", "res://config/strike_fx.tres", "res://config/juicy.tres", "res://config/tracks.tres", "res://config/damage_numbers.tres", "res://config/cliffs/"]
var _hot_live_mt := {}

func _hot_live() -> void:
	var fs: Array = []
	for pth: String in HOT_LIVE_FILES + ["res://config/worn.tres", "res://config/worn/"]:
		if pth.ends_with("/"):
			fs.append_array(FileWatch.res(pth.trim_suffix("/")))
		elif FileAccess.file_exists(pth):
			fs.append(pth)
	for pth: String in fs:
		var m := _hot_mtime(pth)
		if _hot_live_mt.has(pth) and _hot_live_mt[pth] != m:
			Game.reread(pth)
			if pth.begins_with("res://config/worn"):   # посадка надетых вещей
				call("_worn_hot")
			elif pth == "res://config/water.tres":
				_water_look()
			elif pth == "res://config/fire.tres":
				_fire_look()
			elif pth == "res://config/icons.tres":
				call("_icons_hot", true)
			elif pth.contains("/hero_figures/") or pth.contains("/hero_faces/"):
				call("_figure_show")
			elif pth.contains("/cliffs/") and sg_on and sg_mat != null:
				_sg_textures()
			_log("Обновлено: %s" % pth.get_file(), Color(0.7, 0.9, 1.0))
		elif not _hot_live_mt.has(pth) and not _hot_live_mt.is_empty() and pth.contains("/weather/"):
			set("_wx_list", [])   # новая погода
		_hot_live_mt[pth] = m
	call("_icons_hot", false)

func _surf_hot(delta: float, force := false) -> void:
	if not surface or not OS.has_feature("editor"):
		return
	_hot_t += delta
	if _hot_t < 1.0 and not force:
		return
	_hot_t = 0.0
	if force:
		FileWatch.forget()   # просят сейчас же: читаем с диска
	_hot_live()
	var wp := "res://config/world.tres"
	var wd := _wdef()
	var lp := wd.look_scene.resource_path if wd.look_scene != null else ""
	var mw := _hot_mtime(wp)
	var ml := _hot_look_md5(lp) if lp != "" else ""
	if _hot_mt.is_empty():
		_hot_mt = {"w": mw, "l": ml, "dc": _hot_mtime("res://config/day_cycle.tres"), "zt": _hot_dir_mtimes()}
		_hot_keep = [load(wp)]
		for pth: String in _hot_dir_files():
			_hot_keep.append(load(pth))
		if not force:
			return
	var dcp := "res://config/day_cycle.tres"
	var mdc := _hot_mtime(dcp) if FileAccess.file_exists(dcp) else ""
	if _hot_mt.has("dc") and mdc != String(_hot_mt["dc"]):
		set("_dc_default", Game.reread(dcp))
		_log("Сутки обновлены", Color(0.7, 0.9, 1.0))
	var w_changed := mw != String(_hot_mt["w"]) or force
	# биомы, земли, породы, материалы: правка — перечитать и пересобрать мир. Если в биомах поменялись
	# только цвета и трава (HOT_LOOK), мир не пересобирается, а перекрашивается
	var mz := _hot_dir_mtimes()
	if not force and _hot_must_wait() and (w_changed or mz != _hot_mt.get("zt", mz)):
		if _hot_seen == [mw, mz]:
			return
		if _hot_needs_build(mw, mz):
			_hot_seen = [mw, mz]
			hot_waits = true
			# то, что мира не касается, из того же файла — сразу
			var fw := ResourceLoader.load(wp, "", ResourceLoader.CACHE_MODE_IGNORE) as WorldDef
			for nm: String in HOT_LIVE:
				if fw != null:
					wd.set(nm, fw.get(nm))
			_log("Правка сохранена. Увидеть её в этом мире — F9 (%s)" % _hot_eta(), Color(1.0, 0.9, 0.6))
			return
	_hot_seen = []
	if _hot_mt.has("zt") and mz != (_hot_mt["zt"] as Dictionary):
		var was: Dictionary = _hot_mt["zt"]
		var sigs := {}   # изменённый биом → каким он был
		var look_only := mz.size() == was.size()
		var fulls := {}
		for pth: String in mz:
			if mz[pth] == was.get(pth, ""):
				continue
			if _hot_light(pth):
				sigs[pth] = _hot_sig(load(pth))
				if pth.contains("/surface_biomes/") or pth.contains("/zones/"):
					fulls[pth] = _hot_sig(load(pth), true)
			else:
				look_only = false
		for pth: String in _hot_dir_files():
			Game.reread(pth)
		for pth: String in sigs:
			if _hot_sig(load(pth)) != String(sigs[pth]):
				look_only = false
		if look_only and not w_changed and fulls.size() == sigs.size() and fulls.keys().all(func(k: String) -> bool: return _hot_sig(load(k), true) == fulls[k]):
			call("_sky_now")
			_log("Небо и туман обновлены", Color(0.7, 0.9, 1.0))
		else:
			_zone_cache = []
			_road_reload()
			set("_mat_cache", {})   # материалы (config/materials) — перечитать
			if not look_only:
				force = true
			w_changed = true
	if mz.size() != _hot_keep.size() - 1:   # появились новые файлы
		_hot_keep = [load(wp)]
		for pth: String in mz:
			_hot_keep.append(load(pth))
	_hot_was_dirs = _hot_mt.get("zt", mz)
	_hot_mt["zt"] = mz
	var l_changed := ml != String(_hot_mt["l"])
	_hot_mt = {"w": mw, "l": ml, "dc": mdc, "zt": mz}
	if l_changed and lp != "":
		var ls := ResourceLoader.load(lp, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP) as PackedScene
		# чего в файле нет (поле вернули к исходному), то Godot при перечитывании не трогает: остаётся старое число
		for pth in _hot_look_files(lp):
			Game.reread(pth)
		if ls != null:
			wd.look_scene = ls
		_surf_look_reset()
		_log("Вид мира обновлён", Color(0.7, 0.9, 1.0))
	if not w_changed:
		return
	hot_waits = false
	var old_sig := _hot_sig(wd)
	var was_opts := {}
	for nm: String in HOT_OPTS + HOT_BASE + Game.land_fields():
		was_opts[nm] = load(wp).get(nm)
	var nw := Game.reread(wp) as WorldDef
	if nw == null:
		return
	for nm: String in HOT_OPTS:
		if nw.get(nm) != was_opts[nm]:
			Game.set_world_opt(nm, nw.get(nm))
	hot_kept = _hot_land(nw, was_opts)
	nw = call("_try_world", Game.apply_world_opts(nw))   # настройки мира из меню (сид, размер…) поверх файла; проба биома — своя полянка
	Game.world = nw
	_sb_cache = []   # новый массив: старый ещё читают фоновые задачи
	if _hot_sig(nw) == old_sig and not force:
		var same := true
		for pth: String in mz:
			same = same and (mz[pth] == _hot_was_dirs.get(pth, "") or pth.contains("/villagers/"))
		for nm: String in HOT_LOOK:
			same = same and nw.get(nm) == wd.get(nm)
		if same:
			_log("Настройки применены", Color(0.7, 0.9, 1.0))
			return
		# только цвета и подробность: перекрасить куски в фоне
		if _cloud_mat != null:
			_cloud_material()   # цвета облаков — сразу
		if _cirrus_mat != null:
			_cirrus_material()
		_sky_layer_set()
		for i in surf_themes.size():
			var bs := _surf_biomes()
			if i < bs.size():
				surf_themes[i]["floor"] = bs[i].grass_color
				surf_themes[i]["wall"] = bs[i].cliff_color
		_surf_relief_prep()
		if sg_on:
			_sg_params()
		_sw_look()
		_water_look()
		_surf_gen += 1
		_surf_redo.clear()
		var pc := _cell_of(player.global_position)
		_big_redo()
		for key: Vector2i in surf_lod.keys():
			_surf_redo.append(key)
		_surf_redo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return (a - pc).length_squared() < (b - pc).length_squared())
		_log("Цвета мира обновлены", Color(0.7, 0.9, 1.0))
		return
	# рельеф и прочее: заново, герой остаётся где стоял
	var pp := player.global_position
	var ry := player.rotation.y
	var oy := orb_yaw
	var t0 := Time.get_ticks_msec()
	_stages = {}   # запомненный рельеф и дороги — от старых настроек
	_stage_disk = {}
	_surf_look_reset()
	_build_floor()
	hot_secs = float(Time.get_ticks_msec() - t0) / 1000.0
	player.global_position = Vector3(pp.x, _surf_raw(pp.x, pp.z) + 1.0, pp.z)
	player.rotation.y = ry
	orb_yaw = oy
	vel_y = 0.0
	fall_peak = player.global_position.y
	_log("Мир перестроен по world.tres", Color(0.7, 0.9, 1.0))

func _surf_look_reset() -> void:
	if is_instance_valid(_surf_look):
		_surf_look.queue_free()
	_surf_look = null
	_surf_env = null
	_surf_cattr = null
	if _surf_on:
		_surf_on = false
		var we := _world_env_node()
		if we != null:
			we.camera_attributes = _dg_cattr
		if cam != null:
			cam.fov = _dg_fov
			cam.far = _dg_far
	_surface_env(true)

# высота столбика: земля, округлённая до кубика, + кочки ±voxel_relief кубиков по шуму (как пол в пещерах)
func _surf_col(px: float, pz: float, vs: float) -> float:
	if sg_on:
		return _sg_h(px, pz)   # гладкая земля (07g_smooth_ground.gd)
	var h := roundf(_surf_raw(px, pz) / vs) * vs
	if _road_at(px, pz):
		# дорога: без кочек травы; свои кочки — road_relief
		if _road_rn != null:
			var wr := _wdef().road_relief
			h += float(clampi(int(round(_road_rn.get_noise_2d(px, pz) * 2.2 * float(wr))), -wr, wr)) * vs
		return h
	for r: Rect2 in _surf_cut:
		if r.has_point(Vector2(px, pz)):
			return h - vs   # под деревянным полом дома
	if _surf_rel > 0 and _surf_rn != null:
		var b := clampi(int(round(_surf_rn.get_noise_2d(px, pz) * 2.2 * float(_surf_rel))), -_surf_rel, _surf_rel)
		h += float(b) * vs
	return h

var _surf_cut: Array[Rect2] = []   # пол домов: земля под ним без кочек и травы (из потоков только читается)
var _surf_rn: FastNoiseLite   # шум кочек (копия: из потоков только читается)
var _surf_rel := 0            # кочки, ± кубиков

func _surf_relief_prep() -> void:
	var wd := _wdef()
	var cg := _cave_gen()
	_surf_rel = wd.voxel_relief if wd.voxel_relief >= 0 else (cg.floor_relief if cg != null else 1)
	var src: FastNoiseLite = wd.relief_noise if wd.relief_noise != null else (cg.floor_noise if cg != null else null)
	if src == null:
		src = FastNoiseLite.new()
		src.frequency = 0.35
	_surf_rn = src.duplicate() as FastNoiseLite
	_surf_rn.seed = src.seed + 4

# сразу, в основном потоке (первая сборка мира)
func _make_chunk_surf(key: Vector2i, step := 0) -> void:
	if step <= 0:
		step = int(surf_lod.get(key, 1))
	_surf_chunk_apply(key, step, _surf_chunk_data(key, step))

func _surf_chunk_drop(key: Vector2i) -> void:
	var old: Variant = chunk_nodes.get(key)
	if is_instance_valid(old):
		(old as Node).queue_free()
	chunk_nodes.erase(key)
	surf_lod.erase(key)

func _surf_chunk_apply(key: Vector2i, step: int, sb: SBuf) -> void:
	if chunk_nodes.has(key):
		var old: Node = chunk_nodes[key]
		if is_instance_valid(old):
			old.queue_free()
		chunk_nodes.erase(key)
	surf_lod[key] = step
	var mi := _surf_mesh(sb)
	if mi != null:
		chunk_nodes[key] = mi

func _surf_mesh(sb: SBuf) -> MeshInstance3D:
	if sb.vv.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = sb.vv
	arr[Mesh.ARRAY_NORMAL] = sb.nn
	if not sb.cc.is_empty():
		arr[Mesh.ARRAY_COLOR] = sb.cc
	if not sb.uv.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = sb.uv
		arr[Mesh.ARRAY_TEX_UV2] = sb.uv2
	arr[Mesh.ARRAY_INDEX] = sb.ii
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, sg_mat if sg_on else _lk_mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if not sb.uv.is_empty():
		mi.extra_cull_margin = 2.0   # скалы выступают за меш
	world_root.add_child(mi)
	return mi

# Меш куска 16×16 м. Только чтение общих данных — можно звать из потока.
# Столбики шириной cs = кубик × шаг; последний столбик обрезан по краю куска: края кусков совпадают
# точно при любой подробности (16 м не делится на кубик 0.15 — без обрезки оставались щели до 0.4 м).
# bs — список биомов, снятый в основном потоке (кэш _sb_cache из потока не трогаем)
func _surf_chunk_data(key: Vector2i, step: int, bs: Array[SurfaceBiomeDef] = []) -> SBuf:
	var sb := SBuf.new()
	if sg_on:
		_sg_chunk(key, step, sb)
		return sb
	var wd := _wdef()
	if bs.is_empty():
		bs = _surf_biomes()
	var vs := _lk_vs
	var cs := vs * float(step)
	var size := 8.0 * CELL
	var ox := float(key.x) * CELL
	var oz := float(key.y) * CELL
	# столбики на общей сетке мира (шаг cs): столбик на границе куска делится краем пополам, а высоту
	# в обоих кусках берёт из одной точки — поэтому на стыке кусков нет ступеньки
	var g0 := int(floor(ox / cs + 0.0001))
	var g1 := int(ceil((ox + size) / cs - 0.0001))
	var n := g1 - g0
	var wl := wd.water_level
	var beach := wd.beach_height
	var sand := wd.sand_color
	# края столбиков (n + 1, обрезаны по куску) и середины (по сетке, с полосой в один столбик вокруг)
	var ex := PackedFloat32Array()
	ex.resize(n + 1)
	for i in n + 1:
		ex[i] = clampf(float(g0 + i) * cs - ox, 0.0, size)
	var mid := PackedFloat32Array()
	mid.resize(n + 2)
	for i in n + 2:
		mid[i] = (float(g0 + i - 1) + 0.5) * cs - ox
	var w := n + 2
	var hh := PackedFloat32Array()
	hh.resize(w * w)
	for j in w:
		for i in w:
			hh[j * w + i] = _surf_col(ox + mid[i], oz + mid[j], vs)
	var tops := PackedColorArray()
	tops.resize(n * n)
	var cliffs := PackedColorArray()
	cliffs.resize(n * n)
	for j in n:
		for i in n:
			var h := hh[(j + 1) * w + (i + 1)]
			var cx := clampi(int((ox + mid[i + 1]) / CELL), 0, MAP_W - 1)
			var cz := clampi(int((oz + mid[j + 1]) / CELL), 0, MAP_H - 1)
			var bcell := cz * MAP_W + cx
			var b: SurfaceBiomeDef = bs[mini(surf_bmap[bcell] if surf_bedge.is_empty() or surf_bedge[bcell] == 0 else _climate_edge_bi(ox + mid[i + 1], oz + mid[j + 1]), bs.size() - 1)]
			var col: Color
			if h < wl + beach:
				col = sand if b.beach_color.a <= 0.0 else Color(b.beach_color, 1.0)
				if h < wl - 1.5:
					col = col.darkened(0.25)
			else:
				col = b.grass_color
				if int(round(h / vs)) % 4 >= 2:
					col = col.lightened(0.05)
				if _road_at(ox + mid[i + 1], oz + mid[j + 1]):
					var rc := _road_tone(ox + mid[i + 1], oz + mid[j + 1])
					if rc.a > 0.0:
						col = rc if int(round(h / vs)) % 2 == 0 else rc.darkened(0.06)
			tops[j * n + i] = col
			cliffs[j * n + i] = b.cliff_color
	# верх: прямоугольники столбиков одной высоты и одного цвета — одной гранью (жадное слияние по 2 осям)
	var used := PackedByteArray()
	used.resize(n * n)
	for j in n:
		for i in n:
			if used[j * n + i] == 1:
				continue
			var rh := hh[(j + 1) * w + (i + 1)]
			var rc := tops[j * n + i]
			var i2 := i + 1
			while i2 < n and used[j * n + i2] == 0 and hh[(j + 1) * w + (i2 + 1)] == rh and tops[j * n + i2] == rc:
				i2 += 1
			var j2 := j + 1
			while j2 < n:
				var ok := true
				for ii in range(i, i2):
					if used[j2 * n + ii] == 1 or hh[(j2 + 1) * w + (ii + 1)] != rh or tops[j2 * n + ii] != rc:
						ok = false
						break
				if not ok:
					break
				j2 += 1
			for jj in range(j, j2):
				for ii in range(i, i2):
					used[jj * n + ii] = 1
			var a := Vector3(ox + ex[i], rh, oz + ex[j])
			var b := Vector3(ox + ex[i2], rh, oz + ex[j2])
			sb.quad(a, Vector3(b.x, rh, a.z), b, Vector3(a.x, rh, b.z), Vector3.UP, rc, rc, rc, rc)
	# бока: столбик выше соседа — грань от соседа до верха; на краю куска — «юбка» вниз (стык с другой подробностью).
	# Соседние одинаковые грани вдоль стены сливаются в одну
	for d: Vector2i in N4:
		var nrm := Vector3(d.x, 0, d.y)
		for line in n:
			var run0 := -1
			var r_lo := 0.0
			var r_h := 0.0
			var r_mode := 0
			var r_sc := Color()
			var r_c2 := Color()
			for k2 in n + 1:
				var lo := 0.0
				var h := 0.0
				var mode := 0      # 0 — нет грани, 1 — простая, 2 — обрыв (трава + порода)
				var sc := Color()
				var c2 := Color()
				if k2 < n:
					var i := line if d.x != 0 else k2
					var j := k2 if d.x != 0 else line
					h = hh[(j + 1) * w + (i + 1)]
					var nh := hh[(j + 1 + d.y) * w + (i + 1 + d.x)]
					var edge := (d.x == -1 and i == 0) or (d.x == 1 and i == n - 1) or (d.y == -1 and j == 0) or (d.y == 1 and j == n - 1)
					lo = nh
					if edge:
						lo = minf(nh, h) - cs * 2.0 - 0.3
					if lo < h - 0.001:
						sc = tops[j * n + i].darkened(0.16)
						var drop := h - lo
						if drop <= vs * 2.5 or h < wl + beach or edge and nh >= h - vs * 2.5:
							mode = 1
						else:
							mode = 2
							c2 = cliffs[j * n + i]
				if run0 >= 0 and mode == r_mode and lo == r_lo and h == r_h and sc == r_sc and c2 == r_c2:
					continue
				if run0 >= 0 and r_mode > 0:
					# грань от run0 до k2 (не включая) вдоль линии
					var ax: float
					var az: float
					var bx: float
					var bz: float
					if d.x == 1:
						ax = ox + ex[line + 1]; az = oz + ex[run0]; bx = ax; bz = oz + ex[k2]
					elif d.x == -1:
						ax = ox + ex[line]; az = oz + ex[k2]; bx = ax; bz = oz + ex[run0]
					elif d.y == 1:
						az = oz + ex[line + 1]; ax = ox + ex[k2]; bz = az; bx = ox + ex[run0]
					else:
						az = oz + ex[line]; ax = ox + ex[run0]; bz = az; bx = ox + ex[k2]
					if r_mode == 1:
						sb.quad(Vector3(ax, r_lo, az), Vector3(bx, r_lo, bz), Vector3(bx, r_h, bz), Vector3(ax, r_h, az), nrm, r_sc, r_sc, r_sc, r_sc)
					else:
						# обрыв: верхняя полоса — трава, ниже — порода биома, к низу темнее
						var g := r_h - vs * 2.0
						sb.quad(Vector3(ax, g, az), Vector3(bx, g, bz), Vector3(bx, r_h, bz), Vector3(ax, r_h, az), nrm, r_sc, r_sc, r_sc, r_sc)
						var cb := r_c2.darkened(clampf((r_h - r_lo) / 12.0, 0.0, 0.35))
						sb.quad(Vector3(ax, r_lo, az), Vector3(bx, r_lo, bz), Vector3(bx, g, bz), Vector3(ax, g, az), nrm, cb, cb, r_c2, r_c2)
				run0 = k2 if k2 < n else -1
				r_lo = lo
				r_h = h
				r_mode = mode
				r_sc = sc
				r_c2 = c2
	# вблизи: трава пучками и цветы на лугах (по хэшу места — одни и те же при перестройке)
	if step <= 2:
		var fc := wd.flower_color
		for j in range(0, n, 2):
			for i in range(0, n, 2):
				var h := hh[(j + 1) * w + (i + 1)]
				if h < wl + beach:
					continue
				if mid[i + 1] < 0.0 or mid[i + 1] >= size or mid[j + 1] < 0.0 or mid[j + 1] >= size:
					continue   # столбик на стыке: цветок ставит тот кусок, где его середина
				var in_house := false
				for r: Rect2 in _surf_cut:
					if r.has_point(Vector2(ox + mid[i + 1], oz + mid[j + 1])):
						in_house = true
				if in_house or _road_at(ox + mid[i + 1], oz + mid[j + 1]):
					continue
				var gx := (g0 + i) * step
				var gz := int(floorf(oz / cs + 0.0001) + j) * step
				var hv := absi(hash(Vector2i(gx, gz))) % 1000
				var px := ox + mid[i + 1]
				var pz := oz + mid[j + 1]
				var cx := clampi(int(px / CELL), 0, MAP_W - 1)
				var cz := clampi(int(pz / CELL), 0, MAP_H - 1)
				if pool_map[cz * MAP_W + cx] == 1:
					continue   # в озере цветы не растут
				var b: SurfaceBiomeDef = bs[mini(surf_bmap[cz * MAP_W + cx], bs.size() - 1)]
				var f := float(hv) / 1000.0
				if f < b.flowers:
					if f >= b.flowers * Gfx.grass:
						continue   # окно «Настройки» → трава и цветы
					var p := Vector3(px, h, pz)
					sb.box(p + Vector3(-vs * 0.15, 0, -vs * 0.15), p + Vector3(vs * 0.15, vs * 1.4, vs * 0.15), b.grass_color.darkened(0.25))
					var pc := fc if hv % 5 != 0 else wd.flower_color_2
					sb.box(p + Vector3(-vs * 0.5, vs * 1.4, -vs * 0.5), p + Vector3(vs * 0.5, vs * 2.1, vs * 0.5), pc)
				elif f < b.flowers + b.grass_tufts * Gfx.grass:
					var p2 := Vector3(px, h, pz)
					var gc := b.grass_color.lightened(0.12)
					var th := vs * float(1 + hv % 2)
					sb.box(p2 + Vector3(-vs * 0.5, 0, -vs * 0.2), p2 + Vector3(-vs * 0.2, th, vs * 0.2), gc)
					sb.box(p2 + Vector3(vs * 0.2, 0, -vs * 0.2), p2 + Vector3(vs * 0.5, th * 0.8, vs * 0.2), gc)
					sb.box(p2 + Vector3(-vs * 0.15, 0, vs * 0.2), p2 + Vector3(vs * 0.15, th * 1.2, vs * 0.5), gc.darkened(0.08))
	return sb

# ───── ВНУТРИ ДОМОВ ─────
# Мебель из кубиков (в общий меш деревни), на столы и стойку можно запрыгнуть. Свет — свечи и очаг.

func _light_at(p: Vector3, col: Color, energy: float, rng_m: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_m
	l.position = p
	world_root.add_child(l)
	return l

func _f_table(p: Vector3, w: float, dpt: float) -> void:
	var wood := Color(0.45, 0.3, 0.17)
	_vox_box(p + Vector3(-w * 0.5, 0.7, -dpt * 0.5), p + Vector3(w * 0.5, 0.8, dpt * 0.5), wood)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var lp := p + Vector3(sx * (w * 0.5 - 0.1), 0, sz * (dpt * 0.5 - 0.1))
			_vox_box(lp + Vector3(-0.05, 0, -0.05), lp + Vector3(0.05, 0.7, 0.05), wood.darkened(0.2))
	_static_box(p + Vector3(0, 0.4, 0), Vector3(w, 0.8, dpt))

func _f_bench(p: Vector3, len_x: float) -> void:
	var wood := Color(0.42, 0.28, 0.16)
	_vox_box(p + Vector3(-len_x * 0.5, 0.38, -0.17), p + Vector3(len_x * 0.5, 0.46, 0.17), wood)
	for sx: float in [-1.0, 1.0]:
		var lp := p + Vector3(sx * (len_x * 0.5 - 0.1), 0, 0)
		_vox_box(lp + Vector3(-0.05, 0, -0.12), lp + Vector3(0.05, 0.38, 0.12), wood.darkened(0.2))

func _f_bed(p: Vector3, along_x: bool, blanket: Color) -> Vector3:
	var wood := Color(0.4, 0.26, 0.15)
	var hl := Vector3(1.0, 0, 0.5) if along_x else Vector3(0.5, 0, 1.0)
	_vox_box(p - hl, p + hl + Vector3(0, 0.4, 0), wood)
	_vox_box(p - hl + Vector3(0.05, 0.4, 0.05), p + hl + Vector3(-0.05, 0.55, -0.05), blanket)
	var pil := p - Vector3(hl.x - 0.3, 0, 0) if along_x else p - Vector3(0, 0, hl.z - 0.3)
	_vox_box(pil + Vector3(-0.25, 0.55, -0.25) * (Vector3(0.6, 1, 1) if along_x else Vector3(1, 1, 0.6)), pil + Vector3(0.25, 0.68, 0.25) * (Vector3(0.6, 1, 1) if along_x else Vector3(1, 1, 0.6)), Color(0.92, 0.9, 0.84))
	_static_box(p + Vector3(0, 0.28, 0), Vector3(hl.x * 2.0, 0.55, hl.z * 2.0))
	return p + Vector3(0, 0.9, 0)

func _f_candle(p: Vector3) -> void:
	_vox_box(p + Vector3(-0.04, 0, -0.04), p + Vector3(0.04, 0.16, 0.04), Color(0.95, 0.92, 0.8))
	_vox_box(p + Vector3(-0.025, 0.16, -0.025), p + Vector3(0.025, 0.22, 0.025), Color(1.0, 0.8, 0.3))
	_light_at(p + Vector3(0, 0.35, 0), Color(1.0, 0.72, 0.4), 1.4, 5.5)

# Человек в мире, который не числится жителем (villagers): смотритель почты и приюта, староста, странник, встречающий, механик.
# Собирается тем же генератором, что герой и жители (_npc_look → HeroVox): своё лицо, причёска, одежда, стоит на своих ногах.
# Возвращает узел со всем, что к нему относится, вместе с твёрдым телом: убрать узел — убрать человека.
# gender: 0 — случайно, 1 — мужчина, 2 — женщина. o: look — своя внешность (HeroLookDef), pack — с рюкзаком, hair — цвет волос
var people: Array = []   # {node, body, look, pos, face, female, model}: фигура собирается, когда герой недалеко (_people_near), дальше — её нет

func _f_person(p: Vector3, face: Vector3, cloth: Color, gender := 0, o := {}) -> Node3D:
	var root := Node3D.new()
	root.position = p
	world_root.add_child(root)
	var body := _static_box(p + Vector3(0, 0.9, 0), Vector3(0.6, 1.8, 0.6))
	body.reparent(root)
	var rng := RandomNumberGenerator.new()   # свой, от места: один и тот же человек при каждом входе, и мир вокруг не сдвигается
	rng.seed = hash([Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0)), int(surf_loc.get("seed", 1)), "person"])
	var coin := rng.randf() < 0.5
	var female := gender == 2 or (gender == 0 and coin)
	var look := _npc_look(rng, female, cloth)
	if look != null:
		look.backpack = bool(o.get("pack", false))
		look.bedroll = look.backpack
		if o.has("hair"):
			look.hair = o["hair"]
	if o.get("look") != null:
		look = o["look"]
	_person_add(root, body, look, face, female)
	return root

func _person_add(root: Node3D, body: StaticBody3D, look: HeroLookDef, face: Vector3, female: bool) -> void:
	people.append({"node": root, "body": body, "look": look, "pos": root.position, "face": face, "female": female, "model": null})
	_person_t = 0.0

# На двух километрах таких людей больше сотни, и каждый — скелет и шестнадцать деталей. Держим собранными только тех, кто рядом:
# дальше people_far их всё равно не видно
var _person_t := 0.0
var _people_live: Array = []   # те из people, у кого сейчас есть фигура

func _people_near(delta: float) -> void:
	_person_t -= delta
	if _person_t > 0.0:
		return
	_person_t = 0.25
	var far := _wdef().people_far if _wdef().people_far > 0.0 else 300.0
	var pp := player.global_position
	var next: Dictionary = {}
	var nd := far + 10.0
	for i in range(people.size() - 1, -1, -1):
		var h: Dictionary = people[i]
		if not is_instance_valid(h["node"]):   # убрали вместе с местом (встречающий, механик)
			people.remove_at(i)
			_people_live = people.filter(func(o: Dictionary) -> bool: return o["model"] != null)
			continue
		var dist := pp.distance_to(h["pos"])
		if h["model"] != null:
			if dist > far + 40.0:
				(h["model"] as Node3D).queue_free()
				h["model"] = null
				_people_live = people.filter(func(o: Dictionary) -> bool: return o["model"] != null)
		elif dist < nd:   # по одному за раз, ближние вперёд: сборка не должна дёргать кадр
			nd = dist
			next = h
	if not next.is_empty():
		if next["look"] != null and not HeroAnime.ahead(next["look"], call("_vs_material", true)):   # собирается в фоне
			_person_t = 0.03
			return
		_person_build(next)
		_person_t = 0.05

# фигура со скелетом: рост и «стоп-моушн» как у героя
func _person_build(h: Dictionary) -> void:
	if not ResourceLoader.exists("res://models/hero_rig.tscn"):
		return
	var model := (load("res://models/hero_rig.tscn") as PackedScene).instantiate() as Node3D
	(h["node"] as Node3D).add_child(model)
	model.scale = Vector3.ONE * CFG.hero_model_scale
	model.set("anim_fps", float(CFG.anim_fps))
	var face: Vector3 = h["face"]
	model.rotation.y = atan2(face.x, face.z) + (0.0 if bool(model.get("front_z")) else PI)
	if "ignore" in model:   # ступни ищут пол, а не своё тело
		model.set("ignore", [(h["body"] as StaticBody3D).get_rid()] as Array[RID])
	if h["look"] != null:
		HeroVox.apply(model, h["look"], call("_vs_material", true))
	_far_people(model)
	h["model"] = model
	_people_live.append(h)

# Таверна: внизу стойка с хозяйкой, очаг, столы с лавками; лестница вдоль задней стены на второй этаж,
# там коридор с перилами и две спальни. Кровать — отдых (как у хозяйки). Возвращает, где говорить с хозяйкой.
func _tavern_interior(hb: Array) -> Vector3:
	var x0: float = hb[0]
	var z0: float = hb[1]
	var x1: float = hb[2]
	var z1: float = hb[3]
	var fl: float = hb[4]
	var zm := (z0 + z1) * 0.5
	var wood := Color(0.42, 0.28, 0.16)
	# стойка у восточной стены и хозяйка за ней
	var cx := x1 - 1.7
	_vox_box(Vector3(cx - 0.3, fl, z0 + 1.4), Vector3(cx + 0.3, fl + 1.1, z1 - 1.2), wood)
	_vox_box(Vector3(cx - 0.4, fl + 1.1, z0 + 1.35), Vector3(cx + 0.4, fl + 1.2, z1 - 1.15), wood.lightened(0.1))
	_static_box(Vector3(cx, fl + 0.6, (z0 + 1.4 + z1 - 1.2) * 0.5), Vector3(0.6, 1.2, z1 - 1.2 - z0 - 1.4))
	var kp := Vector3(x1 - 0.75, fl, zm + 0.2)
	if not _wdef().village_npcs:   # с жителями за стойкой — хозяйка-житель (_surf_npcs)
		_f_person(kp, Vector3(-1, 0, 0), Color(0.45, 0.2, 0.25), 2)
	# бочки за стойкой
	for k in 2:
		var bp := Vector3(x1 - 0.45, fl, z0 + 1.7 + float(k) * 0.75)
		_rl_part(["barrel", bp])
		_rl_as("-")
		_vox_box(bp + Vector3(-0.3, 0, -0.3), bp + Vector3(0.3, 0.8, 0.3), Color(0.5, 0.33, 0.18))
		_vox_box(bp + Vector3(-0.32, 0.15, -0.32), bp + Vector3(0.32, 0.22, 0.32), Color(0.3, 0.3, 0.32))
		_vox_box(bp + Vector3(-0.32, 0.58, -0.32), bp + Vector3(0.32, 0.65, 0.32), Color(0.3, 0.3, 0.32))
	_rl_as()
	_f_candle(Vector3(cx, fl + 1.2, zm - 0.6))
	# очаг у западной стены
	var stone := Color(0.5, 0.48, 0.45)
	_vox_box(Vector3(x0, fl, zm - 0.9), Vector3(x0 + 0.7, fl + 1.5, zm + 0.9), stone)
	_vox_box(Vector3(x0 + 0.1, fl, zm - 0.5), Vector3(x0 + 0.72, fl + 0.9, zm + 0.5), Color(0.08, 0.06, 0.05))
	_rl_part(["torch", Vector3(x0 + 0.62, fl + 0.05, zm), 0.75])
	_vox_box(Vector3(x0 + 0.25, fl, zm - 0.3), Vector3(x0 + 0.6, fl + 0.35, zm + 0.3), Color(1.0, 0.5, 0.12))
	_vox_box(Vector3(x0, fl + 1.5, zm - 0.4), Vector3(x0 + 0.5, fl + 3.2, zm + 0.4), stone.darkened(0.1))   # труба
	_static_box(Vector3(x0 + 0.35, fl + 0.75, zm), Vector3(0.7, 1.5, 1.8))
	_light_at(Vector3(x0 + 1.0, fl + 0.6, zm), Color(1.0, 0.55, 0.25), 2.6, 9.0)
	_light_at(Vector3((x0 + x1) * 0.5, fl + 2.7, zm), Color(1.0, 0.8, 0.55), 1.6, 9.0)   # лампа под потолком зала
	# столы с лавками (проход от двери к стойке свободен)
	for tz: float in [z0 + 2.4, z1 - 1.0]:
		var tp := Vector3(x0 + 2.0, fl, tz)
		_f_table(tp, 1.4, 0.8)
		_f_bench(tp + Vector3(0, 0, -0.65), 1.4)
		_f_bench(tp + Vector3(0, 0, 0.65), 1.4)
		_f_candle(tp + Vector3(0, 0.8, 0))
	# лестница вдоль северной стены: 11 ступеней по 0.3 м, наверх на этаж
	var up := fl + 3.3
	var sx0 := x0 + 0.2
	var run := 0.34
	for i in 11:
		var a := sx0 + float(i) * run
		var top := fl + 0.3 * float(i + 1)
		_vox_box(Vector3(a, top - 0.3, z0), Vector3(a + run, top, z0 + 1.0), wood.darkened(0.08 * float(i % 2)))
		_static_box(Vector3(a + run * 0.5, (fl + top) * 0.5, z0 + 0.5), Vector3(run, top - fl, 1.0))
	var sx1 := sx0 + 11.0 * run
	# перекрытие второго этажа: всё, кроме проёма над лестницей
	var slab := Color(0.48, 0.34, 0.2)
	_vox_box(Vector3(x0, up - 0.25, z0 + 1.1), Vector3(x1, up, z1), slab)
	_lk_quad(Vector3(x0, up - 0.25, z0 + 1.1), Vector3(x1, up - 0.25, z0 + 1.1), Vector3(x1, up - 0.25, z1), Vector3(x0, up - 0.25, z1), Vector3.DOWN, slab.darkened(0.3), slab.darkened(0.3), slab.darkened(0.3), slab.darkened(0.3))
	_static_box(Vector3((x0 + x1) * 0.5, up - 0.125, (z0 + 1.1 + z1) * 0.5), Vector3(x1 - x0, 0.25, z1 - z0 - 1.1))
	_vox_box(Vector3(sx1, up - 0.25, z0), Vector3(x1, up, z0 + 1.1), slab)
	_static_box(Vector3((sx1 + x1) * 0.5, up - 0.125, z0 + 0.55), Vector3(x1 - sx1, 0.25, 1.1))
	# перила над проёмом
	_vox_box(Vector3(x0, up, z0 + 1.05), Vector3(sx1, up + 0.95, z0 + 1.15), wood.darkened(0.15))
	_static_box(Vector3((x0 + sx1) * 0.5, up + 0.5, z0 + 1.1), Vector3(sx1 - x0, 1.0, 0.1))
	# спальни: стена вдоль коридора с двумя дверями и перегородка между комнатами
	var wall := Color(0.6, 0.5, 0.38)
	var zw := z0 + 2.2
	var xm := (x0 + x1) * 0.5
	for seg: Array in [[x0, xm - 1.5], [xm - 0.6, x1 - 1.4]]:
		_vox_box(Vector3(seg[0], up, zw - 0.08), Vector3(seg[1], up + 2.8, zw + 0.08), wall)
		_static_box(Vector3((float(seg[0]) + float(seg[1])) * 0.5, up + 1.4, zw), Vector3(float(seg[1]) - float(seg[0]), 2.8, 0.16))
	_vox_box(Vector3(xm - 0.08, up, zw), Vector3(xm + 0.08, up + 2.8, z1), wall)
	_static_box(Vector3(xm, up + 1.4, (zw + z1) * 0.5), Vector3(0.16, 2.8, z1 - zw))
	var beds: Array[Vector3] = []
	beds.append(_f_bed(Vector3(x0 + 1.2, up, z1 - 0.65), true, Color(0.6, 0.15, 0.2)))
	beds.append(_f_bed(Vector3(x1 - 1.2, up, z1 - 0.65), true, Color(0.2, 0.35, 0.6)))
	for bp2: Vector3 in beds:
		interacts.append({"kind": "bed", "pos": bp2})
	_f_candle(Vector3(xm - 0.5, up, z1 - 0.3))
	_f_candle(Vector3(xm + 0.5, up, z1 - 0.3))
	_light_at(Vector3(xm, up + 2.2, z0 + 1.1), Color(1.0, 0.75, 0.45), 1.4, 7.0)
	for lx: float in [(x0 + xm) * 0.5, (xm + x1) * 0.5]:
		_light_at(Vector3(lx, up + 2.2, (zw + z1) * 0.5), Color(1.0, 0.75, 0.45), 1.3, 5.0)
	return kp + Vector3(-1.0, 1.0, 0)

# жилой дом: кровать, стол с табуреткой, полка, свеча
func _home_interior(hb: Array, rng: RandomNumberGenerator) -> void:
	var x0: float = hb[0]
	var z0: float = hb[1]
	var x1: float = hb[2]
	var z1: float = hb[3]
	var fl: float = hb[4]
	var d: Vector2i = hb[6]
	# всё — у стены напротив двери
	var back := x1 - 0.6 if d.x < 0 else x0 + 0.6
	if d.x == 0:
		back = z0 + 0.6
	var zm := (z0 + z1) * 0.5
	var xm := (x0 + x1) * 0.5
	if d.x != 0:
		_f_bed(Vector3(back, fl, z0 + 1.2), false, Color(0.3 + rng.randf() * 0.4, 0.3, 0.35 + rng.randf() * 0.3))
		_f_table(Vector3(back, fl, z1 - 1.0), 0.9, 0.9)
		_f_candle(Vector3(back, fl + 0.8, z1 - 1.0))
		_vox_box(Vector3(back - 0.3, fl + 1.5, zm - 0.6), Vector3(back + 0.3, fl + 1.6, zm + 0.6), Color(0.4, 0.27, 0.15))   # полка
		for k in 3:
			_vox_box(Vector3(back - 0.15, fl + 1.6, zm - 0.5 + float(k) * 0.35), Vector3(back + 0.15, fl + 1.8, zm - 0.3 + float(k) * 0.35), Color(0.4 + 0.2 * float(k), 0.3, 0.6 - 0.15 * float(k)))
	else:
		_f_bed(Vector3(x0 + 1.2, fl, back), true, Color(0.5, 0.3, 0.3))
		_f_table(Vector3(x1 - 1.0, fl, back), 0.9, 0.9)
		_f_candle(Vector3(x1 - 1.0, fl + 0.8, back))
	_light_at(Vector3(xm, fl + 2.2, zm), Color(1.0, 0.78, 0.5), 1.3, 6.5)

# цвет стен или крыши: по кругу из списка world.tres → «Дома»
func _house_col(list: Array[Color], k: int) -> Color:
	return list[k % list.size()] if not list.is_empty() else Color(0.6, 0.55, 0.45)

func _own_rng(c: Vector2i, k: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([c, k])
	return r

# вывеска и фонарь у двери таверны
func _inn_sign(door: Vector3) -> Label3D:
	var sign := _label3d(_wdef().inn_name, Color(1.0, 0.85, 0.5), 0.0, 64)
	sign.position = door + Vector3(0, 3.2, 0.4)
	world_root.add_child(sign)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.75, 0.4)
	lamp.light_energy = 1.2
	lamp.omni_range = 6.0
	lamp.position = door + Vector3(0, 2.6, 0.6)
	world_root.add_child(lamp)
	return sign

func _surf_village() -> void:
	_vox_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = gen_rng.randi()
	var v := village_cell
	# таверна: 4×3 клетки к северу от площади, дверь на юг
	var tc := v + Vector2i(-2, -5)
	var inn_on := _wdef().on_inn
	var door := _cc(tc + Vector2i(2, 2)) + Vector3(-CELL * 0.5, 0, CELL * 0.5)   # без таверны — где была бы дверь: от неё стоит доска
	var keeper := Vector3.INF
	if inn_on:
		door = _surf_house(tc, Vector2i(4, 3), Vector2i(0, 1), _wdef().inn_wall, _wdef().inn_roof, rng, 2)
		keeper = _tavern_interior(_house_box)
	tavern_cell = _cell_of(door + Vector3(0, 0, 1.0))
	# жилые дома по бокам — тоже можно зайти (world «Родная деревня» → on_houses, home_houses)
	if _wdef().on_houses:
		var slots := [[Vector2i(-7, -1), 1], [Vector2i(5, -1), -1], [Vector2i(-7, 3), 1], [Vector2i(5, 3), -1], [Vector2i(-7, -5), 1], [Vector2i(5, -5), -1]]
		for k in mini(_wdef().home_houses, slots.size()):
			# у третьего дома и дальше свои случайные числа: добавила дом — жители остаются теми же
			var hr := rng if k < 2 else _own_rng(v, k)
			_surf_house(v + (slots[k][0] as Vector2i), Vector2i(3, 3), Vector2i(int(slots[k][1]), 0), _house_col(_wdef().house_walls, k / 2), _house_col(_wdef().house_roofs, k * 2), hr)
			_home_interior(_house_box, hr)
	# колодец посреди площади (on_well)
	if _wdef().on_well:
		var wp := _cc(v)
		_rl_part(["well", wp])
		_rl_as("-")
		_vox_box(Vector3(wp.x - 0.75, wp.y - 0.3, wp.z - 0.75), Vector3(wp.x + 0.75, wp.y + 0.8, wp.z + 0.75), Color(0.55, 0.55, 0.58))
		_vox_box(Vector3(wp.x - 0.5, wp.y + 0.6, wp.z - 0.5), Vector3(wp.x + 0.5, wp.y + 0.7, wp.z + 0.5), Color(0.15, 0.3, 0.5))
		_rl_as()
		_static_box(Vector3(wp.x, wp.y + 0.4, wp.z), Vector3(1.5, 0.8, 1.5))
		surf_props[v] = "well"
	_vox_flush()
	# вывеска и вход в таверну
	if inn_on:
		interacts.append({"kind": "tavern", "pos": keeper, "node": _inn_sign(door)})   # задания и отдых — у хозяйки за стойкой
	var npcs_on := _wdef().village_npcs
	village_npcs.clear()
	# доска заданий у таверны (с жителями — только если village_board)
	var bp := door + Vector3(2.6, 0, 1.2)
	bp.y = _surf_h(bp)
	if not npcs_on and _wdef().square_old and _wdef().quests_on or npcs_on and _wdef().village_board:
		_surf_board(bp)
	# торговец на площади
	merchant_cell = Vector2i(-1, -1)
	if not npcs_on and _wdef().square_old or npcs_on and _villager("merchant") != null:
		merchant_cell = v + Vector2i(3, 2)
		_spawn_merchant(merchant_cell)
		surf_props[merchant_cell] = "merchant"
	if npcs_on:
		_npc_merchant_look(rng)
		_surf_npcs(rng, keeper)
	if _wdef().windmill:
		_surf_windmill(rng)

func _surf_board(bp: Vector3) -> void:
	_vox_begin()
	_vox_box(Vector3(bp.x - 0.08, bp.y - 0.2, bp.z - 0.08), Vector3(bp.x + 0.08, bp.y + 1.6, bp.z + 0.08), Color(0.35, 0.24, 0.14))
	_vox_box(Vector3(bp.x - 0.7, bp.y + 1.0, bp.z - 0.06), Vector3(bp.x + 0.7, bp.y + 1.9, bp.z + 0.06), Color(0.5, 0.36, 0.2))
	for k in 4:
		_vox_box(Vector3(bp.x - 0.6 + 0.32 * k, bp.y + 1.15 + 0.1 * (k % 2), bp.z + 0.06), Vector3(bp.x - 0.38 + 0.32 * k, bp.y + 1.5 + 0.1 * (k % 2), bp.z + 0.08), Color(0.92, 0.88, 0.75))
	_vox_flush()
	var bl := _label3d("Доска заданий", Color(0.95, 0.9, 0.75), 0.0, 40)
	bl.position = bp + Vector3(0, 2.3, 0)
	world_root.add_child(bl)
	_static_box(bp + Vector3(0, 0.9, 0), Vector3(1.4, 1.8, 0.2))
	interacts.append({"kind": "board", "pos": bp + Vector3(0, 1.0, 0.4), "node": bl})
	surf_props[_cell_of(bp)] = "board"

# ───── ЖИТЕЛИ ДЕРЕВНИ (world «Жители деревни»): задания у людей, кузнец и торговец — отдельные ─────
# Внешность — config/hero_look.tres с случайными цветами и причёсками, модель со скелетом (ноги сами на земле).
var village_npcs: Array = []   # {id, name, role, title, kinds, node, pos, model}

var _vil_cache: Array = []   # читаются заново при каждой постройке мира

# файлы жителей (config/villagers), только включённые; far — кто живёт в других деревнях, а не в родной
func _villagers(far := false) -> Array[VillagerDef]:
	var out: Array[VillagerDef] = []
	if _vil_cache.is_empty():
		for pth: String in Game._list_res("res://config/villagers"):
			_vil_cache.append(load(pth))
	for r: Resource in _vil_cache:
		var d := r as VillagerDef
		if d != null and d.enabled and not d.start_only and (d.where != 0 if far else d.where != 1):
			out.append(d)
	return out

func _villager(role: String, far := false) -> VillagerDef:
	for d: VillagerDef in _villagers(far):
		if d.role == role:
			return d
	return null

func _npc_look(rng: RandomNumberGenerator, female: bool, shirt: Color) -> HeroLookDef:
	var base: HeroLookDef = CFG.hero_look
	if base == null and ResourceLoader.exists("res://config/hero_look.tres"):
		base = load("res://config/hero_look.tres") as HeroLookDef
	if base == null:
		return null
	var d := base.duplicate() as HeroLookDef
	for s: String in HeroParts.SLOTS:   # свои части — только у героя
		d.set(HeroParts.key(s), "")
	var skins := [Color(0.98, 0.84, 0.7), Color(0.95, 0.78, 0.62), Color(0.85, 0.66, 0.5), Color(0.68, 0.5, 0.36), Color(0.5, 0.36, 0.26)]
	var hairs := [Color(0.12, 0.09, 0.08), Color(0.36, 0.22, 0.14), Color(0.6, 0.38, 0.18), Color(0.85, 0.7, 0.4), Color(0.7, 0.68, 0.66), Color(0.55, 0.2, 0.12)]
	d.skin = skins[rng.randi() % skins.size()]
	d.hair = hairs[rng.randi() % hairs.size()]
	d.hair_style = [2, 3, 4, 5, 6][rng.randi() % 5] if female else [0, 1, 1][rng.randi() % 3]
	d.bangs = rng.randf() < 0.6
	d.skirt = female and rng.randf() < 0.7
	d.shirt = shirt.lerp(Color(rng.randf(), rng.randf(), rng.randf()), 0.15)
	d.trim = Color(0.85, 0.8, 0.65).lerp(shirt, 0.3)
	d.pants = [Color(0.3, 0.26, 0.22), Color(0.25, 0.28, 0.35), Color(0.4, 0.34, 0.26)][rng.randi() % 3]
	d.sleeves = rng.randi() % 3
	d.collar = rng.randf() < 0.3
	d.belt = rng.randf() < 0.7
	d.cape = false
	d.backpack = false
	d.bedroll = false
	d.gloves = false
	d.face = absi(hash([d.skin, d.hair, d.hair_style, d.shirt])) % HeroAnime.FACES.size()   # лица у всех разные; без rng, чтобы мир не сдвинулся
	return d

# at — в какой деревне (пусто — в родной)
func _npc_make(r: VillagerDef, p: Vector3, face: Vector3, rng: RandomNumberGenerator, female: bool, at := "") -> Dictionary:
	var role := r.role
	if r.gender != 0:
		female = r.gender == 2
	var names: Array[String] = _wdef().npc_names_f if female else _wdef().npc_names_m
	if names.is_empty():
		names = ["Путник"]
	var nm: String = names[rng.randi() % names.size()]
	for o: Dictionary in village_npcs:   # без тёзок
		if String(o["name"]) == nm and String(o["at"]) == at:
			nm = names[rng.randi() % names.size()]
	if r.own_name != "":
		nm = r.own_name
	var root := Node3D.new()
	root.position = p
	world_root.add_child(root)
	var model: Node3D = null
	if ResourceLoader.exists("res://models/hero_rig.tscn"):
		model = (load("res://models/hero_rig.tscn") as PackedScene).instantiate() as Node3D
	if model != null:
		root.add_child(model)
		model.scale = Vector3.ONE * CFG.hero_model_scale   # жители — того же роста, что и герой
		model.set("anim_fps", float(CFG.anim_fps))           # «стоп-моушн» — только если он включён и у героя
		model.rotation.y = atan2(face.x, face.z) if bool(model.get("front_z")) else atan2(-face.x, -face.z)
		var look := _npc_look(rng, female, r.shirt)
		if r.look != null:
			look = r.look
		if look != null and model.has_method("drive"):
			HeroVox.apply(model, look, call("_vs_material", true))
	var title: String = "" if _circle_on() else (r.title_f if female else r.title_m)   # домов нет — нет ни таверны, ни кузницы, ни занятий
	var lab := _label3d(nm if title == "" else "%s\n%s" % [nm, title], Color(1.0, 0.9, 0.65), 2.25 * maxf(1.0, CFG.hero_model_scale), 36)
	root.add_child(lab)
	var body := _static_box(p + Vector3(0, 0.9, 0), Vector3(0.6, 1.8, 0.6))
	if model != null and "ignore" in model:
		model.set("ignore", [body.get_rid()] as Array[RID])
	var n := {"id": role + str(village_npcs.size()) if at == "" else role + "@" + at, "name": nm, "role": role, "title": title,
		"kinds": call("_npc_kinds", role, Array(r.kinds)), "node": root, "model": model, "pos": p, "female": female, "hello": r.hello, "face": face, "def": r, "at": at, "body": body, "label": lab}
	village_npcs.append(n)
	_far_people(root)
	return n

# «Мила, охотница», а пока занятий нет — просто «Мила»
func _npc_name(n: Dictionary) -> String:
	return String(n["name"]) if String(n["title"]) == "" else "%s, %s" % [n["name"], n["title"]]

# ───── КРУГ У КРИСТАЛЛА (world.tres → «Круг у кристалла»): жители сидят и держат его в воздухе ─────

func _circle_on() -> bool:
	var wd := _wdef()
	return wd.village_npcs and (wd.village_circle == 1 or wd.village_circle == 0 and not wd.on_houses)

# место k из n; к югу (откуда обычно приходят) круг открыт
func _circle_seat(k: int, n: int) -> Vector3:
	var a := PI * 0.5 + (float(k) + 1.0) / float(n + 1) * TAU
	var p := _cc(village_cell) + Vector3(cos(a), 0, sin(a)) * _wdef().circle_radius
	p.y = _surf_h(p)
	return p

# в кругу трава вытоптана: иначе сидящих за ней не видно
func _circle_bare(no_grass: Image) -> void:
	if not _circle_on():
		return
	var c := _cc(village_cell)
	var r := _wdef().circle_radius + 1.0
	var a := Vector2i(((Vector2(c.x, c.z) - Vector2.ONE * r) / HM_RES).floor())
	var n := int(ceilf(r * 2.0 / HM_RES))
	for y in range(maxi(0, a.y), mini(no_grass.get_height(), a.y + n + 1)):
		for x in range(maxi(0, a.x), mini(no_grass.get_width(), a.x + n + 1)):
			if Vector2(float(x) * HM_RES - c.x, float(y) * HM_RES - c.z).length() < r:
				no_grass.set_pixel(x, y, Color.WHITE)

# каждый сидит на плоском камне
func _circle_sit(n: Dictionary, p: Vector3) -> void:
	_vox_begin()
	_rl_as("plain")
	_vox_box(p + Vector3(-0.5, -0.4, -0.5), p + Vector3(0.5, 0.2, 0.5), Color(0.6, 0.6, 0.58))
	_vox_box(p + Vector3(-0.6, -0.4, -0.35), p + Vector3(0.6, 0.12, 0.35), Color(0.54, 0.54, 0.53))
	_rl_as()
	_vox_flush()
	p.y += 0.2
	n["pos"] = p
	n["face"] = ((_cc(village_cell) - p) * Vector3(1, 0, 1)).normalized()
	(n["node"] as Node3D).position = p
	(n["body"] as Node3D).position = p + Vector3(0, 0.9, 0)
	_npc_sit(n, true)

func _npc_sit(n: Dictionary, on: bool) -> void:
	n["sit"] = on
	(n["label"] as Node3D).position.y = (1.55 if on else 2.25) * maxf(1.0, CFG.hero_model_scale)
	var m: Variant = n.get("model")
	if m != null and is_instance_valid(m) and "sitting" in m:
		m.set("lotus", on)
		m.set("sitting", on)

# торговец — житель вместо спрайта-мага
func _npc_merchant_look(rng: RandomNumberGenerator) -> void:
	for it: Dictionary in interacts:
		if String(it["kind"]) == "merchant" and it.has("node"):
			var root: Node3D = it["node"]
			for ch in root.get_children():
				if ch is Sprite3D or ch is Label3D:
					ch.queue_free()
			var p := root.position
			var face := (_cc(village_cell) - p) * Vector3(1, 0, 1)
			var n := _npc_make(_villager("merchant"), p + face.normalized() * 0.2, face.normalized() if face.length() > 0.1 else Vector3.FORWARD, rng, rng.randf() < 0.5)
			it["npc"] = n["id"]
			return

func _surf_npcs(rng: RandomNumberGenerator, keeper: Vector3) -> void:
	var wd := _wdef()
	var v := village_cell
	var vy := _fh(v)
	var cen := _cc(v)
	# хозяйка за стойкой таверны, а без таверны — на площади
	if _villager("keeper") != null and keeper == Vector3.INF:
		_keeper_outside(rng)
	elif _villager("keeper") != null:
		_npc_make(_villager("keeper"), keeper - Vector3(-1.0, 1.0, 0), Vector3(-1, 0, 0), rng, true)
	var roles := _villagers().filter(func(d: VillagerDef) -> bool: return d.role != "merchant" and d.role != "keeper" and not d.circle_only)
	var ring := _circle_on()
	var sits: Array = []
	if ring:
		sits.append_array(village_npcs.filter(func(o: Dictionary) -> bool: return String(o["role"]) == "keeper" and keeper == Vector3.INF))
	var a0 := rng.randf() * TAU
	for k in roles.size():
		var best := Vector2i(-1, -1)
		for tr in 80:
			var ang := a0 + float(k) / float(roles.size()) * TAU + rng.randf_range(-0.5, 0.5)
			var rr := rng.randf_range(3.0, 6.5)
			var c := v + Vector2i(int(round(cos(ang) * rr)), int(round(sin(ang) * rr)))
			if absf(_fh(c) - vy) > 1.0 or pool_map[_idx(c.x, c.y)] == 1:
				continue
			# не на месте появления героя (там же стоит окно создания персонажа)
			if Vector2(c - (village_cell + Vector2i(0, 3))).length() < 3.5 or Vector2(c - start_cell).length() < 3.5:
				continue
			var ok := true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if surf_props.has(c + Vector2i(dx, dy)):
						ok = false
			if ok:
				best = c
				break
		if best.x < 0 and hill_r > 0.0:   # на горе жители нужны все: не нашлось случайного места — первое свободное
			best = _hill_npc_spot()
		var who := rng   # у того, кому место искали отдельно, свои случайные числа: остальные жители не меняются
		if best.x < 0:   # тесно или склон — первое свободное место подальше: включённый житель должен быть
			best = _npc_free_spot()
			who = _own_rng(best, k)
		if best.x < 0 and ring:
			best = v
		if best.x < 0:
			continue
		var p := _cc(best)
		p.y = _surf_h(p)
		var face := (cen - p) * Vector3(1, 0, 1)
		face = face.normalized() if face.length() > 0.1 else Vector3.FORWARD
		var n := _npc_make(roles[k], p, face, who, who.randf() < 0.5)
		if ring:
			sits.append(n)
			continue
		surf_props[best] = "npc"
		if roles[k].role == "smith":
			_npc_anvil(p, face)
		interacts.append({"kind": "npc", "pos": p + Vector3(0, 1.0, 0), "node": n["node"], "npc": n["id"]})
	if not ring:
		return
	var more := _own_rng(v, 91)
	for d: VillagerDef in _villagers():
		if d.circle_only:
			sits.insert(more.randi() % (sits.size() + 1), _npc_make(d, cen, Vector3.FORWARD, more, more.randf() < 0.5))
	for k in sits.size():
		var n: Dictionary = sits[k]
		_circle_sit(n, _circle_seat(k, sits.size()))
		surf_props[_cell_of(n["pos"])] = "npc"
		interacts.append({"kind": "npc", "pos": (n["pos"] as Vector3) + Vector3(0, 0.8, 0), "node": n["node"], "npc": n["id"]})

# таверны нет (world.tres → on_inn): хозяин стоит там, где была бы её дверь; дела с ним те же, что за стойкой
func _keeper_outside(rng: RandomNumberGenerator) -> void:
	var c := village_cell + Vector2i(0, -3)
	if surf_props.has(c) or not _inb(c.x, c.y) or pool_map[_idx(c.x, c.y)] == 1 or absf(_fh(c) - _fh(village_cell)) > 1.0:
		c = _npc_free_spot()
	if c.x < 0:
		return
	var p := _cc(c)
	p.y = _surf_h(p)
	var n := _npc_make(_villager("keeper"), p, ((_cc(village_cell) - p) * Vector3(1, 0, 1)).normalized(), rng, true)
	if _circle_on():
		return   # место в кругу даст _surf_npcs
	surf_props[c] = "npc"
	interacts.append({"kind": "tavern", "pos": p + Vector3(0, 1.0, 0), "node": n["node"], "npc": n["id"], "outside": true})

# ближайшее к площади свободное место для жителя
func _npc_free_spot() -> Vector2i:
	for r in range(3, 20):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := village_cell + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) != r or not _inb(c.x, c.y) or pool_map[_idx(c.x, c.y)] == 1 or absf(_fh(c) - _fh(village_cell)) > 1.0 + 0.3 * float(r) \
						or Vector2(c - start_cell).length() < 3.5 or Vector2(c - village_cell - Vector2i(0, 3)).length() < 3.5:
					continue
				var ok := true
				for oy in range(-1, 2):
					for ox in range(-1, 2):
						if surf_props.has(c + Vector2i(ox, oy)):
							ok = false
				if ok:
					return c
	return Vector2i(-1, -1)

# наковальня рядом с кузнецом
func _npc_anvil(p: Vector3, face: Vector3) -> void:
	var side := Vector3(-face.z, 0, face.x)
	var ap := p + side * 0.9 + face * 0.3
	_vox_begin()
	_vox_box(Vector3(ap.x - 0.18, ap.y, ap.z - 0.18), Vector3(ap.x + 0.18, ap.y + 0.45, ap.z + 0.18), Color(0.35, 0.24, 0.14))
	_vox_box(Vector3(ap.x - 0.32, ap.y + 0.45, ap.z - 0.16), Vector3(ap.x + 0.32, ap.y + 0.7, ap.z + 0.16), Color(0.3, 0.3, 0.33))
	_vox_flush()

# жители других деревень: у кого в файле where — «Другие деревни» или «Везде»
func _surf_far_npcs(v: Vector2i, vname: String) -> void:
	var rng := _own_rng(v, 77)
	var defs := _villagers(true).filter(func(d: VillagerDef) -> bool: return d.role != "merchant" and d.role != "keeper" and not d.circle_only)
	var a0 := rng.randf() * TAU
	for k in defs.size():
		for tr in 120:
			var ang := a0 + float(k) / float(defs.size()) * TAU + rng.randf_range(-0.8, 0.8)
			var rr := rng.randf_range(3.5, 7.0)
			var o := Vector2i(int(round(cos(ang) * rr)), int(round(sin(ang) * rr)))
			var c := v + o
			if (absi(o.x) <= 1 and o.y > 0) or not _inb(c.x, c.y) or absf(_fh(c) - _fh(v)) > 1.2 or pool_map[_idx(c.x, c.y)] == 1:   # к югу — выход на дорогу
				continue
			var free := true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if String(surf_props.get(c + Vector2i(dx, dy), "square")) != "square":
						free = false
			if not free:
				continue
			var p := _cc(c)
			p.y = _surf_h(p)
			var face := ((_cc(v) - p) * Vector3(1, 0, 1)).normalized()
			var n := _npc_make(defs[k], p, face, rng, rng.randf() < 0.5, vname)
			surf_props[c] = "npc"
			if defs[k].role == "smith":
				_npc_anvil(p, face)
			interacts.append({"kind": "npc", "pos": p + Vector3(0, 1.0, 0), "node": n["node"], "npc": n["id"]})
			break

# Мельница за краем площади: каменный низ, деревянная башня, крыша уступами, крылья смотрят на деревню.
func _surf_windmill(rng: RandomNumberGenerator) -> void:
	var wd := _wdef()
	var v := village_cell
	var vr := wd.village_radius
	var c := Vector2i(-1, -1)
	for off: Vector2i in [Vector2i(vr + 3, 3), Vector2i(-vr - 4, 3), Vector2i(2, vr + 4), Vector2i(vr + 3, -6), Vector2i(-vr - 4, -6)]:
		var t := v + off
		if t.x < 2 or t.y < 2 or t.x >= MAP_W - 2 or t.y >= MAP_H - 2:
			continue
		if _fh(t) < wd.water_level + 1.0 or surf_props.has(t):
			continue
		c = t
		break
	if c.x < 0:
		return
	var p := _cc(c)
	p.y = _surf_h(p) - 0.4
	var to_v := Vector2(v - c).normalized()
	var fw := Vector3(to_v.x, 0, to_v.y)
	_vox_begin()
	var stone := Color(0.62, 0.6, 0.56)
	var wood := Color(0.86, 0.8, 0.66)
	var roof := Color(0.5, 0.22, 0.16)
	_rl_as("-")
	_vox_box(p + Vector3(-1.6, 0, -1.6), p + Vector3(1.6, 1.6, 1.6), stone)
	# башня сужается кверху
	var h := 1.6
	var r := 1.4
	while h < 7.4:
		_vox_box(p + Vector3(-r, h, -r), p + Vector3(r, h + 1.2, r), wood if int(h) % 2 == 0 else wood.darkened(0.06))
		h += 1.2
		r -= 0.12
	var dk := Color(0.08, 0.06, 0.05)
	var dp := p + fw * 1.62
	_vox_box(dp - Vector3(0.45, 0, 0.45) + Vector3(0, 0, 0), dp + Vector3(0.45, 2.0, 0.45), dk)
	_rl_part(["mill", p, fw, h, r, wood, roof])
	# крыша
	var rr := r + 0.35
	var ry := h
	while rr > 0.2:
		_vox_box(p + Vector3(-rr, ry, -rr), p + Vector3(rr, ry + 0.4, rr), roof.darkened(0.05 * float(int(ry * 2.5) % 2)))
		rr -= 0.35
		ry += 0.4
	_vox_flush()
	_static_box(p + Vector3(0, 4.0, 0), Vector3(3.2, 8.0, 3.2))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			surf_props[c + Vector2i(dx, dy)] = "mill"
	# крылья: отдельный узел, ось смотрит на деревню
	mill_blades = Node3D.new()
	world_root.add_child(mill_blades)
	mill_blades.position = p + Vector3(0, h - 0.8, 0) + fw * (r + 0.6)
	mill_blades.look_at(mill_blades.position + fw, Vector3.UP)
	_vox_begin()
	_vox_box(Vector3(-0.25, -0.25, -0.7), Vector3(0.25, 0.25, 0.1), Color(0.35, 0.24, 0.14))
	for k in 4:
		var a := float(k) * PI * 0.5
		var dir := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-dir.y, dir.x, 0)
		_rl_as()
		var e0 := dir * 0.2 - side.abs() * 0.07 - Vector3(0, 0, 0.05)
		var e1 := dir * 5.0 + side.abs() * 0.07 + Vector3(0, 0, 0.05)
		_rl_part(["box", e0.min(e1), e0.max(e1), Color(0.4, 0.28, 0.16), "wood"])
		var s0 := dir * 1.2 + side * 0.12
		var s1 := dir * 4.95 + side * 0.9
		_rl_part(["box", s0.min(s1) + Vector3(0, 0, 0.05), s0.max(s1) + Vector3(0, 0, 0.065), Color(0.93, 0.9, 0.82), "cloth"])
		for st in 5:   # рейки паруса
			var b0 := dir * (1.25 + 0.92 * float(st))
			var b1 := b0 + dir * 0.05 + side * 0.95
			_rl_part(["box", b0.min(b1) + Vector3(0, 0, 0.03), b0.max(b1) + Vector3(0, 0, 0.08), Color(0.42, 0.3, 0.18), "wood"])
		_rl_as("-")
		for st in 10:
			var q := dir * (0.4 + float(st) * 0.5)
			_vox_box(q - Vector3(0.1, 0.1, 0.05), q + Vector3(0.1, 0.1, 0.05), Color(0.4, 0.28, 0.16))
			if st >= 2:
				var sq := q + side * 0.55
				_vox_box(sq - Vector3(0.24, 0.24, 0.02) + Vector3(0, 0, 0.06), sq + Vector3(0.24, 0.24, 0.02) + Vector3(0, 0, 0.06), Color(0.95, 0.93, 0.86))
	var bm := _vox_flush(mill_blades)
	if bm != null:
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

# Входы в пещеры: подземелья из config/locations. Чем сложнее, тем дальше от деревни.
func _surf_cave_entrances() -> void:
	var wd := _wdef()
	var locs: Array[LocationDef] = []
	for l: LocationDef in Game.locations():
		if l != null and l != _final_loc() and wd.on_caves:
			locs.append(l)
	locs.sort_custom(func(a: LocationDef, b: LocationDef) -> bool: return a.tier < b.tier)
	# кандидаты: ровная площадка, за которой земля поднимается (подножие скалы, горы, холма). [клетка, куда смотрит вход, подъём]
	var cands: Array = []
	_stage_check("caves")
	var known: Array = _stages.get("caves", [])   # места уже найдены, когда мир собирался в прошлый раз
	if not known.is_empty():
		for k: Array in known[0]:
			Loading.tick()
			_surf_cave(k[0], k[1], k[2], k[3])
		gen_rng.state = known[1]
		surf_reach = known[2].duplicate()
		return
	_stages["caves_in"] = _stage_input("caves")
	_stage_new = true
	var spots: Array = []
	# start_cave: первая (самая лёгкая) пещера — на первой земле, ближе cave_min_dist
	var span0 := _land_radius()
	var t1: float = (_lands()[1] as ZoneDef).from if _lands().size() > 1 else 0.3
	var first_d := hill_r + t1 * (span0 - hill_r) * 0.7 if wd.start_cave and not _lands().is_empty() else -1.0
	var min_d := minf(float(wd.cave_min_dist), first_d * 0.75) if first_d > 0.0 else float(wd.cave_min_dist)
	var st := 2 if MAP_W <= 512 else 4   # на большой карте мест и так тысячи: смотрим через четыре клетки, это вчетверо быстрее
	# для потоков (см. _par): 1 — перед входом такой клетки быть не должно (занято, вода, не дойти), 2 — за входом
	var no := PackedByteArray()
	no.resize(MAP_W * MAP_H)
	var can := surf_reach.size() == no.size()
	for i in no.size():
		no[i] = 3 if pool_map[i] == 1 else 1 if not can or surf_reach[i] != 1 or grid[i] != FLOOR else 0
	for q: Vector2i in surf_props:
		if q.x >= 0 and q.y >= 0 and q.x < MAP_W and q.y < MAP_H:
			no[q.y * MAP_W + q.x] = 3
	if hill_r > 0.0:
		for y in range(maxi(0, village_cell.y - int(hill_r) - 2), mini(MAP_H, village_cell.y + int(hill_r) + 3)):
			for x in range(maxi(0, village_cell.x - int(hill_r) - 2), mini(MAP_W, village_cell.x + int(hill_r) + 3)):
				if _on_hill(Vector2i(x, y)):
					no[y * MAP_W + x] |= 2
	if valley.z > 0.0:   # у места, где просыпается герой, простор: горы с пещерой там нет. И двор замка на склоне свободен
		var court: Vector2 = call("_valley_keep")
		for o: Vector3 in [Vector3(valley.x, valley.y, 60.0), Vector3(court.x, court.y, 44.0)]:
			if o.x == INF:
				continue
			for y in range(maxi(0, int(o.y - o.z)), mini(MAP_H, int(o.y + o.z) + 1)):
				for x in range(maxi(0, int(o.x - o.z)), mini(MAP_W, int(o.x + o.z) + 1)):
					no[y * MAP_W + x] = 3
	var fh := floor_h
	var wide := MAP_W
	var vcf := Vector2(village_cell)
	for part: Array in _par((MAP_H - 25 + st) / st, func(k0: int, k1: int) -> Array:
		var o := []
		for y in range(12 + k0 * st, 12 + k1 * st, st):
			for x in range(12, MAP_W - 12, st):
				var i := y * MAP_W + x
				if no[i] & 1 or Vector2(x, y).distance_to(vcf) < min_d:
					continue
				var c := Vector2i(x, y)
				var bd := Vector2i.ZERO
				var br := -INF
				for d: Vector2i in N4:
					var r := _cave_rise(i, d, fh, no, wide)
					if r > -INF:
						r += 1.5 * Vector2(d).dot(Vector2(village_cell - c).normalized())   # чуть охотнее — лицом к дому: видно, когда идёшь оттуда
					if r > br:
						br = r
						bd = d
				if br > -INF:
					# сразу и то, что не зависит от уже поставленных входов: далеко ли до дома, до ближайшей деревни, до башни
					var nv := 999.0
					for vz: Dictionary in surf_villages:
						nv = minf(nv, Vector2(c).distance_to(Vector2(vz["cell"] as Vector2i)))
					if tower_cell.x >= 0 and Vector2(c).distance_to(Vector2(tower_cell)) < 20.0:
						continue
					o.append([c, bd, br, Vector2(c).distance_to(Vector2(village_cell)), nv, _land_index(c)])
		return o):
		cands.append_array(part)
	# для перебора ниже — плоскими списками: он идёт по всем местам на каждый вход
	var c_at := PackedVector2Array()
	var c_dh := PackedFloat64Array()
	var c_nv := PackedFloat64Array()
	var c_up := PackedFloat64Array()
	var c_land := PackedInt32Array()
	for cd: Array in cands:
		c_at.append(Vector2(cd[0]))
		c_up.append(cd[2])
		c_dh.append(cd[3])
		c_nv.append(cd[4])
		c_land.append(cd[5])
	# по кругу вокруг деревни: следующий вход — в стороне от прошлых, сложные — дальше
	var put := PackedVector2Array()
	var span := _land_radius()
	var cmin := float(wd.cave_min_dist)
	var big := MAP_W > 512
	# на большой карте у каждой пещеры несколько входов в разных местах (world.tres → «Пещеры» → cave_more)
	var total := int(round(float(locs.size()) * lerpf(1.0, _big_k(), wd.cave_more)))
	for k in total:
		Loading.tick()
		# лёгкие — ближе к дому, сложные — в дальних землях; стороны света — любые
		var want := lerpf(maxf(float(wd.cave_min_dist), hill_r + 8.0), span * 0.85, float(k) / float(maxi(1, total - 1)))
		var first := k == 0 and first_d > 0.0
		if first:
			want = first_d
		var win := -1
		var bs := -INF
		var alone := min_d * 0.8 if first else 20.0
		for ci in c_dh.size():
			var dh := c_dh[ci]
			if not first and dh < cmin or first and c_land[ci] != 0:
				continue
			if big and absf(dh - want) > 60.0:
				continue   # большая карта: далёкие от нужного кольца не перебираем
			if c_nv[ci] < alone:
				continue
			var at := c_at[ci]
			var md := 999.0
			for p: Vector2 in put:
				md = minf(md, at.distance_to(p))
			if md < cmin * 0.8:
				continue
			var s := -absf(dh - want) + minf(md, 30.0 if not big else 150.0) * 0.3 + gen_rng.randf() * 2.0
			s += minf(c_up[ci], 8.0) * wd.cave_seek_cliff   # настоящая скала рядом — вход в ней, а не там, где ровнее расстояние
			if s > bs:
				bs = s
				win = ci
		var best: Array = cands[win] if win >= 0 else []
		if best.is_empty():
			break
		put.append(c_at[win])
		spots.append([best[0], best[1], locs[k * locs.size() / total], float(best[2])])
		_surf_cave(best[0], best[1], locs[k * locs.size() / total], float(best[2]))
	_surf_reach_fill()   # скалы у входов подняли землю: туда больше не дойти пешком
	_stages["caves"] = [spots, gen_rng.state, surf_reach.duplicate()]

# годится ли клетка для входа, который смотрит в сторону d: перед ним ровно, свободно и сухо, за ним нет воды и ямы.
# Возвращает, насколько земля сразу за входом (6 м вглубь) выше площадки, м (−INF — не годится)
# i — номер клетки, no — что где мешает (см. _surf_cave_entrances). static и без вызовов: считают потоки
static func _cave_rise(i: int, d: Vector2i, fh: PackedFloat32Array, no: PackedByteArray, wide: int) -> float:
	var h := fh[i]
	var on := d.y * wide + d.x
	var side := absi(d.x) * wide + absi(d.y)
	for k in 5:
		var lim := 0.8 if k < 3 else 1.3
		var at := i + on * k
		for w in range(-2, 3):
			var n := at + side * w
			if absf(fh[n] - h) > lim or no[n] & 1:
				return -INF
	var sum := 0.0
	for k in range(1, 7):
		var at := i - on * k
		for w in range(-5, 6):
			var n := at + side * w
			if no[n] & 2:
				return -INF
			var up := fh[n] - h
			if absi(w) <= 3 and up < -2.0:
				return -INF
			if absi(w) <= 3 and k <= 3:
				sum += minf(up, 10.0)
	return sum / 21.0

# ящик в осях тоннеля: s — поперёк, y — вверх от пола, f — вдоль (минус — вглубь)
func _tbox(m: Vector3, fw: Vector3, sd: Vector3, a: Vector3, b: Vector3, col: Color, solid := false) -> void:
	var p1 := m + sd * a.x + Vector3(0, a.y, 0) + fw * a.z
	var p2 := m + sd * b.x + Vector3(0, b.y, 0) + fw * b.z
	var mn := Vector3(minf(p1.x, p2.x), minf(p1.y, p2.y), minf(p1.z, p2.z))
	var mx := Vector3(maxf(p1.x, p2.x), maxf(p1.y, p2.y), maxf(p1.z, p2.z))
	if col.a > 0.0:
		_vox_box(mn, mx, col)
	if solid:
		_static_box((mn + mx) * 0.5, mx - mn)

const TUN_LEN := 7.0     # глубина тоннеля, м
const TUN_DARK := 5.0    # с этой глубины — полная темнота и спуск
const TUN_SLOT := 2.25   # на столько в обе стороны от оси земля под тоннелем опущена до пола, м

# Вход в пещеру — проём в скале. Скала не отдельный предмет, а сама земля: поднимается карта высот,
# поэтому стены, трава на уступах, дальний вид, столкновения и лазание — как у остальных скал.
# Карта высот не умеет «дырку под камнем»: под тоннелем земля опущена, а камень над ним — столбики _cave_roof.
func _surf_cave(c: Vector2i, d: Vector2i, l: LocationDef, rise := 0.0) -> void:
	var wd := _wdef()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(l.id)
	var p := _cc(c)
	var stone := _surf_biome_at(c).cliff_color
	var fw := Vector3(d.x, 0, d.y)
	var sd := Vector3(absf(fw.z), 0, absf(fw.x))
	var m := p + fw * 1.45   # устье: середина проёма на уровне пола
	var hw := clampf(wd.cave_mouth_width, 2.2, 3.6) * 0.5
	var ht := clampf(wd.cave_mouth_height, 2.4, 5.0)
	var hg := _surf_raw(m.x + fw.x * 2.0, m.z + fw.z * 2.0)
	m.y = hg
	_surf_flatten(_cave_rect(m, fw, sd, 3.0, -1.0, 4.5), hg, 3.0)
	_cave_crag(m, fw, sd, hw, ht, rng)
	var rock := surf_hm.duplicate()   # высота скалы вместе с местом тоннеля
	var slot := _cave_rect(m, fw, sd, TUN_SLOT, -TUN_LEN - 0.5, 0.5)
	for j in range(int(slot.position.y / HM_RES), int(slot.end.y / HM_RES) + 2):
		for i in range(int(slot.position.x / HM_RES), int(slot.end.x / HM_RES) + 2):
			if slot.has_point(Vector2(i, j) * HM_RES):
				surf_hm[j * surf_hn + i] = hg
	_surf_cut.append(_cave_rect(m, fw, sd, hw + 0.4, -TUN_LEN - 0.6, 0.2))
	_vox_begin()
	_rl_as("-")   # скалу и тоннель делает _rl_cave
	var arch: Array[MeshInstance3D] = []   # всё из кубиков, что в реалистичном виде прячется
	var debris: Array[Array] = []          # обломки: [место, полуоси, цвет]
	var skin := _cave_roof(m, fw, sd, hw, ht, stone, rock, rng, arch)
	var skin_n := _cave_skin_normals(skin, rock)
	# пол: камень, чем глубже, тем темнее; перед входом — неровная россыпь на траве
	var vs := _lk_vs
	var f := 0.3
	while f > -TUN_LEN:
		var k := roundi(f / 0.3)
		for q in range(-6, 6):
			var s := float(q) * 0.3
			_tbox(m, fw, sd, Vector3(s, -0.3, f - 0.3), Vector3(s + 0.3, 0.04, f), _shade(stone.lightened(0.05), q, k, 5, 0.14).darkened(_cave_dark(f)))
		f -= 0.3
	for q in 46:
		var s := rng.randfn(0.0, hw * 0.55)
		var g := 0.3 + absf(rng.randfn(0.0, 1.3))
		var pp := m + sd * s + fw * g
		var r := vs * float(rng.randi_range(1, 2))
		var y := _surf_col(pp.x, pp.z, vs)
		_vox_box(Vector3(pp.x - r, y - 0.05, pp.z - r), Vector3(pp.x + r, y + 0.03, pp.z + r), _shade(stone.lightened(0.05), q, 0, 6, 0.16))
	# обломки, отвалившиеся от стены по сторонам от проёма
	for q in 7:
		var side := -1.0 if q % 2 == 0 else 1.0
		var pp := m + sd * side * rng.randf_range(hw + 0.5, hw + 3.4) + fw * rng.randf_range(1.0, 3.4)
		var r := rng.randf_range(0.4, 0.95)
		pp.y = _surf_col(pp.x, pp.z, vs)
		if pp.y > hg + 1.2:
			continue
		var rad := Vector3(r, r * 0.95, r * rng.randf_range(0.8, 1.2))
		var dc := stone.lightened(rng.randf_range(0.0, 0.08))
		debris.append([pp, rad, dc])
		_vox_blob(pp + Vector3(0, r * 0.3, 0), rad, dc, rng, true)
		if r > 0.45:
			_static_box(pp + Vector3(0, r * 0.4, 0), Vector3(r, r * 0.8, r) * 1.5)
	arch.append(_vox_flush())
	if wd.cave_torch:
		var tp := m + sd * (hw + 0.1) + fw * 0.9
		_rl_as()
		_rl_part(["torch", Vector3(tp.x, hg + 1.45, tp.z), 0.55])
		_vox_box(Vector3(tp.x - 0.08, hg, tp.z - 0.08), Vector3(tp.x + 0.08, hg + 1.5, tp.z + 0.08), Color(0.3, 0.2, 0.12))
		_vox_box(Vector3(tp.x - 0.13, hg + 1.5, tp.z - 0.13), Vector3(tp.x + 0.13, hg + 1.76, tp.z + 0.13), Color(1.0, 0.7, 0.25))
		_light_at(m + Vector3(0, 2.0, 0) + fw * 1.4, Color(1.0, 0.7, 0.4), 1.4, 6.0)
		_light_at(m + Vector3(0, 1.8, 0) - fw * 1.2, Color(1.0, 0.65, 0.35), 1.4, 4.5)
	_vox_flush()
	# высоты клеток — по новой земле (по ним ходят враги, ставятся места и дороги)
	var hs := wd.cave_rock_width * 0.5 + 4.0
	var area := _cave_rect(m, fw, sd, hs, -hs - 12.0, 8.0)
	for y in range(maxi(0, int(area.position.y / CELL)), mini(MAP_H - 1, int(area.end.y / CELL)) + 1):
		for x in range(maxi(0, int(area.position.x / CELL)), mini(MAP_W - 1, int(area.end.x / CELL)) + 1):
			var q := _cc(Vector2i(x, y))
			if pool_map[_idx(x, y)] == 0:
				floor_h[_idx(x, y)] = _surf_raw(q.x, q.z)
	var fl := l.levels.size() if not l.levels.is_empty() else l.floors
	var rec := _cave_sign_level(l, c)
	var cleared := Game.is_cleared(l.id)
	var lab := _label3d("%s%s\nэтажей %d · уровень %d+" % ["✓ " if cleared else "", l.title, fl, rec],
		Color(0.7, 1.0, 0.7) if cleared else Color(1.0, 0.85, 0.6), 0.0, 44)
	lab.position = m + Vector3(0, ht + 1.3, 0) + fw * 1.6
	world_root.add_child(lab)
	var front := c + d
	# без кнопки: войти в тоннель — в темноте начнётся спуск (_cave_tunnel_tick)
	var side := Vector2i(absi(d.y), absi(d.x))
	for k2 in range(0, 6):
		for w2 in range(-2, 3):
			surf_props[c - d * k2 + side * w2] = "cave"
	surf_props.erase(front)
	surf_marks.append({"cell": c, "kind": "cave"})
	# хранить всю карту высот ради каждой пещеры — десятки мегабайт на вход: оставляем только полосу вокруг тоннеля
	var ra := _cave_rect(m, fw, sd, TUN_SLOT + 2.0, -TUN_LEN - 2.5, 2.5)
	var r0 := clampi(int(ra.position.y / HM_RES) - 2, 0, surf_hn - 2)
	var r1 := clampi(int(ra.end.y / HM_RES) + 3, r0 + 2, surf_hn)
	surf_caves.append({"cell": c, "front": front, "loc": l.id, "mouth": m, "fw": fw, "sd": sd, "hw": hw, "rise": rise, "skin": skin, "skin_n": skin_n,
		"ht": ht, "stone": stone, "rock": rock.slice(r0 * surf_hn, r1 * surf_hn), "rock_z": float(r0) * HM_RES, "arch": arch, "debris": debris,
		"it": {"kind": "cave", "loc": l.to_dict(), "cell": c, "front": front}})

# прямоугольник на земле в осях входа: ±s поперёк, от f0 (вглубь — минус) до f1 (наружу)
func _cave_rect(m: Vector3, fw: Vector3, sd: Vector3, s: float, f0: float, f1: float) -> Rect2:
	var a := m - sd * s + fw * f0
	var b := m + sd * s + fw * f1
	return Rect2(a.x, a.z, 0, 0).expand(Vector2(b.x, b.z))

func _cave_dark(f: float) -> float:
	var t := clampf((-f - 1.0) / (TUN_DARK - 0.5), 0.0, 1.0)
	return 0.97 * t * (2.0 - t)

# поднять землю скалой вокруг устья: перед f = 0 ниша, по бокам плечи скалы выходят вперёд, верх и бока — уступами
func _cave_crag(m: Vector3, fw: Vector3, sd: Vector3, hw: float, ht: float, rng: RandomNumberGenerator) -> void:
	var wd := _wdef()
	var top := maxf(wd.cave_rock_height, ht + 2.5)
	var wid := maxf(wd.cave_rock_width, 12.0) * 0.5
	var dep := maxf(13.0, wid * 1.25)
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.11
	nz.fractal_octaves = 3
	var lean := rng.randf_range(-0.25, 0.25) * wid   # вершина не над проёмом, а в стороне
	var sh := Vector2(rng.randf_range(1.0, 1.8), rng.randf_range(1.0, 1.8))   # насколько выступает левое и правое плечо
	var tier := top / 4.0
	var area := _cave_rect(m, fw, sd, wid + 2.0, -dep - 2.0, 3.5)
	for j in range(maxi(0, int(area.position.y / HM_RES)), mini(surf_hn - 1, int(area.end.y / HM_RES)) + 1):
		for i in range(maxi(0, int(area.position.x / HM_RES)), mini(surf_hn - 1, int(area.end.x / HM_RES)) + 1):
			var x := float(i) * HM_RES
			var z := float(j) * HM_RES
			var rel := Vector3(x - m.x, 0, z - m.z)
			var s := rel.dot(sd)
			var f := rel.dot(fw)
			var n1 := nz.get_noise_2d(x, z)
			var n2 := nz.get_noise_2d(x * 2.6 + 400.0, z * 2.6)
			var out := smoothstep(hw + 0.2, hw + 2.2, absf(s)) * ((sh.x if s < 0.0 else sh.y) + n2 * 1.6)
			if f > out:
				continue
			var q := Vector2((s - lean * clampf(-f / dep, 0.0, 1.0)) / wid, (f + dep * 0.42) / (dep * 0.58)).length() + n1 * 0.35
			var v := top * (1.0 - q * q * q * q) + n1 * 1.5
			if v > 0.0:
				var off := (nz.get_noise_2d(x * 0.7, z * 0.7 + 900.0) + 1.0) * 0.5 * tier
				v = floorf((v + off) / tier) * tier - off + n2 * 0.25 + tier * 0.5
			# над самим тоннелем камня всегда хватает
			if absf(s) < TUN_SLOT + 1.2 and f > -TUN_LEN - 2.0:
				v = maxf(v, ht + 1.7 + n2 * 0.9 + clampf(-f, 0.0, 6.0) * 0.25)
			if v > 0.0:
				surf_hm[j * surf_hn + i] = maxf(surf_hm[j * surf_hn + i], m.y + v)

# Камень вокруг и над тоннелем: столбики в кубик земли, у каждого — камень от свода (или от пола, если это стена) до верха скалы.
# Рисуются только грани, не закрытые соседом. rock — карта высот скалы до того, как под тоннель опустили землю.
# Возвращает наружные грани отдельным мешем: при гладкой земле на них ложится её же материал (_sg_caves).
func _cave_roof(m: Vector3, fw: Vector3, sd: Vector3, hw: float, ht: float, stone: Color, rock: PackedFloat32Array, rng: RandomNumberGenerator, arch: Array[MeshInstance3D]) -> MeshInstance3D:
	var vs := _lk_vs
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.35
	nz.fractal_octaves = 2
	var area := _cave_rect(m, fw, sd, TUN_SLOT + 0.6, -TUN_LEN - 1.1, 1.0)
	var g0 := Vector2i((area.position / vs).floor())
	var nx := ceili(area.size.x / vs) + 1
	var ny := ceili(area.size.y / vs) + 1
	var w := nx + 2
	var lo := PackedFloat32Array()   # низ камня
	var hi := PackedFloat32Array()   # верх; ниже низа — столбика нет
	lo.resize(w * (ny + 2))
	hi.resize(w * (ny + 2))
	hi.fill(-1.0e6)
	var skin: Array[Array] = []      # наружные грани: рисуются отдельно от свода
	var hl := surf_hm
	var fl := m.y - vs
	for j in ny:
		for i in nx:
			var x := (float(g0.x + i) + 0.5) * vs
			var z := (float(g0.y + j) + 0.5) * vs
			var s := (x - m.x) * sd.x + (z - m.z) * sd.z
			var f := (x - m.x) * fw.x + (z - m.z) * fw.z
			var t := roundf(_hm_at(rock, x, z) / vs) * vs
			if t <= roundf(_hm_at(hl, x, z) / vs) * vs + vs * 0.5:
				continue   # здесь и так стоит сама земля
			var n1 := nz.get_noise_2d(x, z)
			var open := smoothstep(-2.5, 0.5, f)   # к выходу проём шире и выше
			var a := absf(s + nz.get_noise_2d(f * 0.6, 70.0) * 0.4 * clampf(-f, 0.0, 1.0)) / (hw * (0.92 + 0.12 * open) + n1 * 0.2)
			var b := fl
			if a < 1.0 and f > -TUN_LEN:
				b = (ht + 0.25 * open) * pow(1.0 - pow(a, 2.8), 0.5) + n1 * 0.45
				b = fl if b < 0.6 else roundf((m.y + b) / vs) * vs
			var q := (j + 1) * w + i + 1
			lo[q] = b
			hi[q] = t
	for j in ny:
		for i in nx:
			var q := (j + 1) * w + i + 1
			var b := lo[q]
			var t := hi[q]
			if t <= b + 0.001:
				continue
			var x0 := float(g0.x + i) * vs
			var z0 := float(g0.y + j) * vs
			var x1 := x0 + vs
			var z1 := z0 + vs
			var f := (x0 + vs * 0.5 - m.x) * fw.x + (z0 + vs * 0.5 - m.z) * fw.z
			var gc := _surf_biome_at(_cell_of(Vector3(x0, 0, z0))).grass_color
			if int(round(t / vs)) % 4 >= 2:
				gc = gc.lightened(0.05)
			skin.append([Vector3(x0, t, z0), Vector3(x1, t, z0), Vector3(x1, t, z1), Vector3(x0, t, z1), Vector3.UP, gc, gc, gc, gc])
			var ic := _shade(stone, g0.x + i, g0.y + j, 4, 0.14).darkened(_cave_dark(f))
			if b > fl:
				var bc := ic.darkened(0.2)
				_lk_quad(Vector3(x0, b, z0), Vector3(x1, b, z0), Vector3(x1, b, z1), Vector3(x0, b, z1), Vector3.DOWN, bc, bc, bc, bc)
			for d: Vector2i in N4:
				var qn := q + d.x + d.y * w
				var nb := lo[qn]
				var nt := hi[qn]
				var nrm := Vector3(d.x, 0, d.y)
				var a0 := Vector3(x1 if d.x == 1 else x0, 0, z1 if d.y == 1 else z0)
				var a1 := Vector3(x0 if d.x == -1 else x1, 0, z0 if d.y == -1 else z1)
				if nt <= nb:
					nb = t   # соседа нет: грань целиком
					nt = b
				# внутренняя грань: сосед начинается выше — видно стену тоннеля
				if nb > b + 0.001:
					var y1 := minf(nb, t)
					if nt > b:
						_lk_quad(a0 + Vector3(0, b, 0), a1 + Vector3(0, b, 0), a1 + Vector3(0, y1, 0), a0 + Vector3(0, y1, 0), nrm, ic, ic, ic, ic)
				# наружная грань: сосед ниже — трава сверху, под ней камень, книзу темнее (как у остальных скал)
				if t > nt + 0.001:
					var y0 := maxf(nt, b)
					var g := maxf(y0, t - vs * 2.0)
					var gs := gc.darkened(0.16)
					skin.append([a0 + Vector3(0, g, 0), a1 + Vector3(0, g, 0), a1 + Vector3(0, t, 0), a0 + Vector3(0, t, 0), nrm, gs, gs, gs, gs])
					if g > y0 + 0.001:
						var c1 := stone.darkened(clampf((t - y0) / 12.0, 0.0, 0.35))
						skin.append([a0 + Vector3(0, y0, 0), a1 + Vector3(0, y0, 0), a1 + Vector3(0, g, 0), a0 + Vector3(0, g, 0), nrm, c1, c1, stone, stone])
	arch.append(_vox_flush())
	for e: Array in skin:
		_lk_quad(e[0], e[1], e[2], e[3], e[4], e[5], e[6], e[7], e[8])
	var out := _vox_flush()
	# столкновения: по метру вдоль тоннеля — две стены и свод, до верха скалы (по ней можно ходить)
	var body := StaticBody3D.new()
	world_root.add_child(body)
	var add := func(s0: float, s1: float, y0: float, y1: float, f0: float, f1: float) -> void:
		var p := m + sd * (s0 + s1) * 0.5 + fw * (f0 + f1) * 0.5 + Vector3(0, (y0 + y1) * 0.5, 0)
		var bs := BoxShape3D.new()
		bs.size = sd * (s1 - s0) + fw.abs() * (f1 - f0) + Vector3(0, y1 - y0, 0)
		var cs := CollisionShape3D.new()
		cs.shape = bs
		cs.position = p
		body.add_child(cs)
	for k in range(0, int(TUN_LEN) + 1):
		var f1 := -float(k)
		var f0 := f1 - 1.0
		for part: Vector2 in [Vector2(-3.0, -hw), Vector2(-hw, 0.0), Vector2(0.0, hw), Vector2(hw, 3.0)]:
			var pc := m + sd * (part.x + part.y) * 0.5 + fw * (f0 + 0.5)
			var y1 := _hm_at(rock, pc.x, pc.z) - m.y
			var wall := absf(part.x + part.y) > hw * 1.5 or f1 <= -TUN_LEN
			var y0 := -0.3 if wall else ht - 0.15
			if y1 > y0 + 0.2:
				add.call(part.x, part.y, y0, y1, f0, f1)
	add.call(-hw - 0.4, hw + 0.4, -0.4, 0.04, -TUN_LEN, 0.3)
	return out

# наклон скалы (а не граней кубиков) в каждой точке наружных граней: по нему гладкая земля решает, где трава, где камень
func _cave_skin_normals(skin: MeshInstance3D, rock: PackedFloat32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	if skin == null:
		return out
	var known := {}   # в одном углу сходится много граней, а нормаль у них общая
	for v: Vector3 in skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var at := Vector2(v.x, v.z)
		if not known.has(at):
			known[at] = Vector3(_hm_at(rock, v.x - HM_RES, v.z) - _hm_at(rock, v.x + HM_RES, v.z), 2.0 * HM_RES,
				_hm_at(rock, v.x, v.z - HM_RES) - _hm_at(rock, v.x, v.z + HM_RES)).normalized()
		out.append(known[at])
	return out

# высота на карте hm в точке (то же, что _surf_raw, но для любой копии карты)
func _hm_at(hm: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf(x / HM_RES, 0.0, float(surf_hn - 1) - 0.001)
	var fz := clampf(z / HM_RES, 0.0, float(surf_hn - 1) - 0.001)
	var i := int(fz) * surf_hn + int(fx)
	var tx := fx - floorf(fx)
	return lerpf(lerpf(hm[i], hm[i + 1], tx), lerpf(hm[i + surf_hn], hm[i + surf_hn + 1], tx), fz - floorf(fz))

# Кто живёт в руинах: свой список биома, а если он пуст — те же, что на его полях
func _camp_mobs(b: SurfaceBiomeDef) -> Array[String]:
	return b.camp_kinds if not b.camp_kinds.is_empty() else _mobs_of(b)

# ───── ЕЗДОВАЯ ПТИЦА ─────
# Стоит у деревни (или там, где её оставили). E — сесть, E ещё раз (когда рядом нечего делать) — слезть.
# В седле: быстрее (mount_speed), прыжок выше, бег без выносливости, глаза выше. В пещеру не спускается — ждёт у входа.

var mount_node: Node3D
var riding := false
var mount_cell := Vector2i(-1, -1)   # где птица ждёт (−1 — у деревни)
var _mount_it: Dictionary = {}
var _mount_ph := 0.0
var _mount_bob := 0.0

func _surf_mount_spawn() -> void:
	var wd := _wdef()
	riding = false
	head.position.y = 0.7
	mount_node = null
	_mount_it = {}
	if not wd.mount or try_biome != null:
		return
	var c := mount_cell
	if c.x < 0 or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1:
		c = _spot_near(village_cell + Vector2i(-4, 4), false)
		if c.x < 0:
			c = village_cell + Vector2i(-4, 4)
	var sc := _inst("res://scenes/entities/mount.tscn") if ResourceLoader.exists("res://scenes/entities/mount.tscn") else null
	if sc != null:
		mount_node = sc
		world_root.add_child(mount_node)
	else:
		mount_node = _mount_look()
	var p := _cc(c)
	mount_node.global_position = Vector3(p.x, _surf_h(p), p.z)
	mount_node.rotation.y = randf() * TAU
	_mount_it = {"kind": "mount", "pos": mount_node.global_position + Vector3(0, 1.2, 0), "node": mount_node}
	interacts.append(_mount_it)

# птица у деревни — топотун (scripts/birds/bird_look.gd) в цветах mount_color и mount_belly
func _mount_look() -> Node3D:
	var wd := _wdef()
	var d := RideBirdDef.new()
	d.feather = wd.mount_color
	d.stripe = wd.mount_color.darkened(0.4)
	d.belly = wd.mount_belly
	if BirdLook.drawn(d):   # вылепленная: светлая, крылья цвета mount_color
		d.feather = wd.mount_belly
		d.wing = wd.mount_color
	var lk := BirdLook.new()
	world_root.add_child(lk)
	lk.build(d)
	lk.saddle(true)
	return lk

func _mount_toggle() -> void:
	if not is_instance_valid(mount_node):
		return
	var wd := _wdef()
	if riding:
		riding = false
		head.position.y = 0.7
		# птица остаётся под тобой, ты — рядом
		var side := player.global_transform.basis.x
		var gp := player.global_position + side * 1.1
		player.global_position = Vector3(gp.x, maxf(_surf_raw(gp.x, gp.z) + 1.0, player.global_position.y), gp.z)   # на острове — не вниз
		_mount_it["pos"] = mount_node.global_position + Vector3(0, 1.2, 0)
		interacts.append(_mount_it)
		Audio.play("mount", player.global_position)
		_log("Птица подождёт здесь", Color(0.8, 0.9, 1.0))
	else:
		riding = true
		head.position.y = 0.7 + wd.mount_eye
		interacts.erase(_mount_it)
		cur_interact = {}
		var mp := mount_node.global_position
		player.global_position = Vector3(mp.x, maxf(_surf_raw(mp.x, mp.z) + 1.0, mp.y + 0.95), mp.z)
		Audio.play("mount", player.global_position)
		_log("В седле: быстрее, прыжок выше. E — слезть", Color(0.8, 0.9, 1.0))

# каждый кадр, раньше героя и друзей (dungeon.gd, _process): они держатся за птицу там, где она нарисована сейчас
func _mount_tick(delta: float) -> void:
	if not riding or driving or not is_instance_valid(mount_node):
		return
	var pp := player.global_position
	var v := Vector2(player.velocity.x, player.velocity.z).length()
	if mount_node is BirdLook:
		_mount_bob = 0.0   # качается сама, в такт шагам
	elif anim_tick:
		_mount_ph += delta * v * 0.7
		_mount_bob = (1.0 - cos(_mount_ph * 2.0)) * 0.03 * clampf(v / 4.0, 0.0, 1.0)
	mount_node.global_position = pp + _ride_shift() + Vector3(0, _mount_bob - 0.9, 0)
	mount_node.rotation.y = _ride_yaw()
	mount_cell = _cell_of(pp)

# ───── НАХОДКИ: сундуки на холмах ─────
# Награда за то, чтобы свернуть с дороги. Чем дальше от деревни, тем лучше сундук.

func _poi_key(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]

func _poi_quality(c: Vector2i) -> int:
	var d := Vector2(c).distance_to(Vector2(village_cell)) / (float(MAP_W) * 0.5)
	return clampi(int(d * 3.0), 0, 2)

func _poi_chest(c: Vector2i, q: int) -> void:
	var key := _poi_key(c)   # помним место, выбранное сначала: в старых мирах открытый сундук не появится снова
	var at := _edge_aside(c, 0.6)
	if at != c and at.x >= 0:
		surf_props[at] = "chest"   # и у открытого тоже: находки должны встать туда же
	if poi_done.has(key) or at.x < 0:
		return
	var n := interacts.size()
	_spawn_chest(at, q)
	if interacts.size() > n:
		var it: Dictionary = interacts[interacts.size() - 1]
		var nd: Node3D = it["node"]
		var y := _surf_h(_cc(at))
		nd.position.y = y
		it["pos"] = Vector3((it["pos"] as Vector3).x, y + 0.5, (it["pos"] as Vector3).z)
		it["poi"] = key
		surf_props[c] = "chest"

# сундук открыт: запомнить, чтобы после пещеры он не появился снова
func _poi_opened(key: String) -> void:
	if not poi_done.has(key):
		poi_done.append(key)

func _surf_pois() -> void:
	var wd := _wdef()
	var vr := float(wd.village_radius + 4)
	var free := func(c: Vector2i) -> bool:
		return c.x > 2 and c.y > 2 and c.x < MAP_W - 3 and c.y < MAP_H - 3 and _walk(c) \
			and pool_map[_idx(c.x, c.y)] == 0 and not surf_props.has(c) and _reach(c)
	# вершины: клетка не ниже всех в радиусе 3 и заметно выше их среднего (максимум и сумма окна 7×7 — по строкам, потом по столбцам)
	var tops: Array = []
	var nn := MAP_W * MAP_H
	var rmax := PackedFloat32Array()
	var rsum := PackedFloat32Array()
	for part: Array in _par(MAP_H, func(y0: int, y1: int) -> Array:
		var fh := floor_h
		var om := PackedFloat32Array()
		om.resize((y1 - y0) * MAP_W)
		var os := PackedFloat32Array()
		os.resize((y1 - y0) * MAP_W)
		for y in range(y0, y1):
			for x in range(3, MAP_W - 3):
				var m := -INF
				var sm := 0.0
				for dx in range(-3, 4):
					var hv := fh[y * MAP_W + x + dx]
					m = maxf(m, hv)
					sm += hv
				om[(y - y0) * MAP_W + x] = m
				os[(y - y0) * MAP_W + x] = sm
		return [om, os]):
		rmax.append_array(part[0])
		rsum.append_array(part[1])
	for part: Array in _par(MAP_H, func(y0: int, y1: int) -> Array:
		var o := []
		for y in range(maxi(3, y0), mini(MAP_H - 3, y1)):
			for x in range(3, MAP_W - 3):
				var i := y * MAP_W + x
				var h := floor_h[i]
				var m := -INF
				var sm := 0.0
				for dy in range(-3, 4):
					m = maxf(m, rmax[i + dy * MAP_W])
					sm += rsum[i + dy * MAP_W]
				if m > h + 0.01 or h - sm / 49.0 <= 0.8:
					continue
				var c := Vector2i(x, y)
				if Vector2(c).distance_to(Vector2(village_cell)) < vr or not (free.call(c) as bool):
					continue
				o.append([h - sm / 49.0, c])
		return o):
		tops.append_array(part)
	tops.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var placed: Array[Vector2i] = []
	for t: Array in tops:
		if placed.size() >= _ak(wd.hill_chests if wd.on_hill_chests else 0):
			break
		var c: Vector2i = t[1]
		var near := false
		for p: Vector2i in placed:
			if Vector2(c).distance_to(Vector2(p)) < 14.0:
				near = true
				break
		if near:
			continue
		placed.append(c)
		_poi_chest(c, _poi_quality(c))
	# вершины, куда пешком не дойти: сундук-награда за лазание по скалам
	if (CFG.wall_climb or call("_rope_def").enabled) and wd.on_peak_chests and wd.peak_chests > 0 and surf_reach.size() == MAP_W * MAP_H:
		var peaks: Array = []
		for part: Array in _par((MAP_H - 7) / 2, func(k0: int, k1: int) -> Array:
			var o := []
			for y in range(4 + k0 * 2, 4 + k1 * 2, 2):
				for x in range(4, MAP_W - 4, 2):
					var c := Vector2i(x, y)
					if surf_reach[_idx(x, y)] == 1 or _on_hill(c) or not _walk(c) or pool_map[_idx(x, y)] == 1 or surf_props.has(c):
						continue
					var h := _fh(c)
					var ok := true
					for d4: Vector2i in N4:
						if ok and (not _walk(c + d4) or absf(_fh(c + d4) - h) > 1.0):
							ok = false
					if ok:
						o.append([h, c])
			return o):
			peaks.append_array(part)
		peaks.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
		var pk := 0
		for t: Array in peaks:
			if pk >= _ak(wd.peak_chests):
				break
			var c: Vector2i = t[1]
			var near := false
			for p: Vector2i in placed:
				if Vector2(c).distance_to(Vector2(p)) < 18.0:
					near = true
					break
			if near:
				continue
			placed.append(c)
			pk += 1
			_poi_chest(c, 2)
		if pk > 0:
			print("Сундуки на вершинах: ", pk)
	# лагеря, которые стерегут сундуки, — 12z9f_mob_camps.gd: встают последними
	var keep_fl := floor_level
	_surf_start_pois(placed)
	floor_level = keep_fl

# первая земля: пара простых сундуков, чтобы до похода дальше было что найти
func _surf_start_pois(placed: Array[Vector2i]) -> void:
	var wd := _wdef()
	var zs := _lands()
	if zs.is_empty() or not wd.on_start_pois:
		return
	var t1: float = (zs[1] as ZoneDef).from if zs.size() > 1 else 0.3
	var away: Array = placed.duplicate()
	away.append(village_cell)
	for vz: Dictionary in surf_villages:
		away.append(vz["cell"])
	for k in wd.start_chests:
		var c := _land_spot(t1 * 0.75, 0.8, 0, away, 8.0)
		if c.x < 0 or _land_index(c) != 0:
			continue
		away.append(c)
		_poi_chest(c, 0)

# ───── МЕШ ПОВЕРХНОСТИ ─────
# Свой быстрый построитель вместо столбиков 07d: верх клетки — четыре плитки по 1 м, бока — там, где сосед ниже.
# Пестрота «по кубику» — из шейдера кубиков (_lk_mat), поэтому вид тот же, что в пещерах.
# Край карты (камень) рисуется стеной на 3 м выше соседней земли.


# ───── ДОРОГИ, ВЫШКИ, СВЯТИЛИЩА, РУИНЫ ─────
# Дороги ведут от площади к каждому входу в пещеру в обход обрывов и воды (поиск пути по клеткам;
# уже проложенная дорога дешевле — новые к ней примыкают). Вышки, святилища и руины — по одной награде на героя.

var surf_road := PackedByteArray()   # 1 — дорога (из потоков только читается)
var surf_road_pts: Array = []       # середины дорог, точки через 0.5 м (PackedVector2Array на каждую)
var surf_road_hw: Array = []        # половина ширины дороги в этих точках, м (PackedFloat32Array на каждую)
var surf_marks: Array = []           # значки на карте: {cell, kind, top?}

# Сами дороги: где идут, как извиваются, какого вида — 07i_roads.gd, виды — config/roads/*.tres.
var surf_rmask := PackedByteArray()   # 1 — дорога (шаг HM_RES; из потоков только читается)
var surf_rkind := PackedByteArray()   # какой вид дороги (номер в _road_defs), шаг тот же
var surf_rmid := PackedByteArray()    # сколько до середины дороги: 128 — сама середина, меньше — слева, больше — справа (1 = 1/32 м)
var surf_rdash := PackedByteArray()   # прерывистая линия: больше 128 — штрих, меньше — промежуток
var surf_highway := PackedVector2Array()      # середина шоссе, точки через 0.5 м (пусто — шоссе нет)
var surf_highway_hw := PackedFloat32Array()   # половина его ширины там, м
var surf_rside := PackedByteArray()   # сколько до края дороги: 128 — сам край, больше — внутри (1 = 1/32 м)
var _road_rn: FastNoiseLite

func _road_at(x: float, z: float) -> bool:
	if surf_rmask.size() != surf_hn * surf_hn:
		return false
	var i := clampi(int(x / HM_RES + 0.5), 0, surf_hn - 1)
	var j := clampi(int(z / HM_RES + 0.5), 0, surf_hn - 1)
	return surf_rmask[j * surf_hn + i] == 1

# ── вышки ──
func _surf_free3(c: Vector2i, flat: float) -> bool:
	if c.x < 4 or c.y < 4 or c.x > MAP_W - 5 or c.y > MAP_H - 5:
		return false
	# без вызовов: при постройке мира спрашивают сотни тысяч раз
	var i := c.y * MAP_W + c.x
	var h := floor_h[i]
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var j := i + dy * MAP_W + dx
			if grid[j] != FLOOR or pool_map[j] == 1 or surf_road[j] == 1 or absf(floor_h[j] - h) > flat or surf_props.has(Vector2i(c.x + dx, c.y + dy)):
				return false
	return true

# было ли здесь свободно до замка
func _free_was(c: Vector2i, flat: float) -> bool:
	return float(castle_was[c]) <= flat if castle_was.has(c) else _surf_free3(c, flat)

# клетка занята, а вокруг неё — тоже (дерево, камень)
func _prop_spread(c: Vector2i, sp: int, mid: String, around: String) -> void:
	for dy in range(-sp, sp + 1):
		for dx in range(-sp, sp + 1):
			var nb := c + Vector2i(dx, dy)
			if not surf_props.has(nb):
				surf_props[nb] = mid if dx == 0 and dy == 0 else around

func _surf_far(c: Vector2i, others: Array, d: float) -> bool:
	for o: Vector2i in others:
		if Vector2(c).distance_to(Vector2(o)) < d:
			return false
	return true

func _surf_landmarks() -> void:
	var wd := _wdef()
	var bs := _surf_biomes()
	var rng := RandomNumberGenerator.new()
	rng.seed = gen_rng.randi()
	var vr := float(wd.village_radius + 8)
	var taken: Array = []
	for cv: Dictionary in surf_caves:
		taken.append(cv["cell"])
	var tw_far := _home_far(wd.towers_home)
	var far := _home_far(wd.places_home)
	# вышки: самые высокие места, далеко друг от друга
	var towers: Array = []
	var lost: Array = []
	var tw_n := wd.towers if wd.on_towers else 0
	if MAP_W > BIG_FROM and wd.scale_by_size:   # вышка видна издалека: растут со стороной карты, а не с площадью
		tw_n = int(round(float(tw_n) * pow(float(BIG_REF) / float(wd.size_ref), 2.0) * _big_k()))
	else:
		tw_n = _ak(tw_n)
	for k in tw_n:
		Loading.tick()
		var best := Vector2i(-1, -1)
		var bsc := -INF
		for t in 500:
			var c := Vector2i(rng.randi_range(5, MAP_W - 6), rng.randi_range(5, MAP_H - 6))
			if Vector2(c).distance_to(Vector2(village_cell)) < vr or not _home_ok(c, tw_far) or not _reach(c) or not _surf_far(c, towers, float(MAP_W if MAP_W <= BIG_FROM else BIG_REF) / 3.5) \
					or not _surf_far(c, taken, 8.0) or not _free_was(c, 1.6):
				continue
			var sc := _fh(c) + rng.randf() * 3.0
			if sc > bsc:
				bsc = sc
				best = c
		if best.x < 0:
			break
		towers.append(best)
		taken.append(best)
		if castle_was.has(best):   # здесь теперь замок: остальные вышки стоят как стояли, а этой ищется место в конце
			lost.append(best)
		else:
			_surf_tower(best)
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = hash("towers") + int(surf_loc.get("seed", 1))
	for was: Vector2i in lost:
		Loading.tick()
		towers.erase(was)
		var best := Vector2i(-1, -1)
		for t in 1500:
			var c := Vector2i(rng2.randi_range(5, MAP_W - 6), rng2.randi_range(5, MAP_H - 6))
			if castle_was.has(c) or best.x >= 0 and _fh(c) <= _fh(best) or not _home_ok(c, tw_far) or not _reach(c) or not _surf_far(c, towers, float(mini(MAP_W, BIG_REF)) / 5.0) \
					or not _surf_far(c, taken, 8.0) or not _surf_free3(c, 1.6) or Vector2(c).distance_to(Vector2(village_cell)) < vr:
				continue
			best = c
		if best.x >= 0:
			towers.append(best)
			_surf_tower(best)
	# святилища и руины: случайные ровные места вне деревни
	var placed := 0
	for t in int(3000.0 * _big_k() * _big_k()):
		Loading.tick()
		if placed >= _ak(wd.shrines if wd.on_shrines else 0):
			break
		var c := Vector2i(rng.randi_range(5, MAP_W - 6), rng.randi_range(5, MAP_H - 6))
		if Vector2(c).distance_to(Vector2(village_cell)) < vr or not _home_ok(c, far) or not _reach(c) or not _surf_far(c, taken, 18.0) or not _surf_free3(c, 0.6):
			continue
		taken.append(c)
		placed += 1
		_surf_shrine(c)
	placed = 0
	var keep_fl := floor_level
	for t in int(3000.0 * _big_k() * _big_k()):
		Loading.tick()
		if placed >= _ak(wd.ruins if wd.on_ruins else 0):
			break
		var c := Vector2i(rng.randi_range(6, MAP_W - 7), rng.randi_range(6, MAP_H - 7))
		if Vector2(c).distance_to(Vector2(village_cell)) < vr + 12.0 or not _home_ok(c, far) or not _reach(c) or not _surf_far(c, taken, 22.0):
			continue
		var ok := true
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var n := c + Vector2i(dx, dy)
				if ok and (not _walk(n) or pool_map[_idx(n.x, n.y)] == 1 or surf_props.has(n) or absf(_fh(n) - _fh(c)) > 1.2):
					ok = false
		if not ok:
			continue
		taken.append(c)
		placed += 1
		_surf_ruin(c, bs[mini(surf_bmap[_idx(c.x, c.y)], bs.size() - 1)], rng)
	floor_level = keep_fl

func _surf_tower(c: Vector2i) -> void:
	# лестница — со стороны деревни, если там свободно
	var to_v := Vector2(village_cell - c)
	var d := Vector2i(int(signf(to_v.x)), 0) if absf(to_v.x) > absf(to_v.y) else Vector2i(0, int(signf(to_v.y)))
	var a := c + d
	var p := _cc(c)
	var x0 := p.x - CELL * 0.5
	var z0 := p.z - CELL * 0.5
	var x1 := p.x + CELL * 0.5
	var z1 := p.z + CELL * 0.5
	var gmin := INF
	var gmax := -INF
	for q: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1), Vector2(p.x, p.z)]:
		var gh := _surf_raw(q.x, q.y)
		gmin = minf(gmin, gh)
		gmax = maxf(gmax, gh)
	var top := gmax + 9.0
	var wood := Color(0.45, 0.32, 0.2)
	var beam := wood.darkened(0.35)
	var i0 := 0.15
	_vox_begin()
	# ствол вышки: доски, по углам тёмные столбы, пояса через 2.5 м
	_vox_box(Vector3(x0 + i0, gmin - 0.5, z0 + i0), Vector3(x1 - i0, top, z1 - i0), wood)
	for cx: float in [x0, x1 - 0.3]:
		for cz: float in [z0, z1 - 0.3]:
			_vox_box(Vector3(cx, gmin - 0.5, cz), Vector3(cx + 0.3, top + 2.2, cz + 0.3), beam)
	var yb := gmax + 2.5
	while yb < top - 0.5:
		_vox_box(Vector3(x0 + 0.05, yb, z0 + 0.05), Vector3(x1 - 0.05, yb + 0.2, z1 - 0.05), beam)
		yb += 2.5
	# площадка, перила (кроме стороны лестницы) и крыша
	_vox_box(Vector3(x0 - 0.3, top - 0.2, z0 - 0.3), Vector3(x1 + 0.3, top, z1 + 0.3), wood.lightened(0.08))
	for sd: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if sd == d:
			continue
		var mn := Vector3(x0 - 0.3, top, z0 - 0.3)
		var mx := Vector3(x1 + 0.3, top + 0.9, z1 + 0.3)
		match sd:
			Vector2i(1, 0): mn.x = x1 + 0.15
			Vector2i(-1, 0): mx.x = x0 - 0.15
			Vector2i(0, 1): mn.z = z1 + 0.15
			_: mx.z = z0 - 0.15
		_vox_box(mn, mx, beam)
		_static_box((mn + mx) * 0.5, mx - mn)
	var rf := Color(0.5, 0.22, 0.16)
	_rl_part(["pyramid", Vector3(p.x, top + 2.15, p.z), CELL * 0.5 + 0.6, 1.5, rf])
	_rl_as("-")
	var hw := CELL * 0.5 + 0.5
	var ry := top + 2.2
	while hw > 0.1:
		_vox_box(Vector3(p.x - hw, ry, p.z - hw), Vector3(p.x + hw, ry + 0.3, p.z + hw), rf.darkened(0.08 * float(int(hw * 4.0) % 2)))
		hw -= 0.4
		ry += 0.3
	_vox_flush()
	_static_box(Vector3(p.x, (gmin - 0.5 + top) * 0.5, p.z), Vector3(CELL - i0 * 2.0, top - gmin + 0.5, CELL - i0 * 2.0))
	_static_box(Vector3(p.x, top - 0.1, p.z), Vector3(CELL, 0.2, CELL))   # над лестницей не нависает — голова не упирается
	var cz2 := {"a": a, "b": c, "dir": -d, "bottom": _surf_h(_cc(a)), "top": top, "kind": "ladder"}
	climbs.append(cz2)
	_spawn_climb(cz2)
	surf_props[c] = "tower"
	surf_props[a] = "ladder"
	surf_marks.append({"cell": c, "kind": "tower", "top": top})

# ── святилища ──
func _surf_shrine(c: Vector2i) -> void:
	var p := _cc(c)
	p.y = _surf_h(p)
	var key := "sh" + _poi_key(c)
	var used := poi_done.has(key)
	var stone := Color(0.72, 0.72, 0.75)
	_vox_begin()
	_vox_box(p + Vector3(-1.4, -0.4, -1.4), p + Vector3(1.4, 0.2, 1.4), stone.darkened(0.15))
	_vox_box(p + Vector3(-0.5, 0.2, -0.5), p + Vector3(0.5, 0.9, 0.5), stone)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var q := p + Vector3(sx * 1.05, 0.2, sz * 1.05)
			_rl_part(["column", q, 0.17, 1.8 + 0.3 * sx * sz, stone.lightened(0.05), "plaster"])
			_rl_as("-")
			_vox_box(q + Vector3(-0.18, 0, -0.18), q + Vector3(0.18, 1.8 + 0.3 * sx * sz, 0.18), stone.lightened(0.05))
	_vox_flush()
	_static_box(p + Vector3(0, 0.55, 0), Vector3(1.0, 0.7, 1.0))
	var gem := MeshInstance3D.new()
	if AnimeBuild.on():   # гранёный кристалл
		var cr := SphereMesh.new()
		cr.radius = 0.24
		cr.height = 0.8
		cr.radial_segments = 6
		cr.rings = 1
		gem.mesh = cr
	else:
		var gm := BoxMesh.new()
		gm.size = Vector3(0.35, 0.55, 0.35)
		gem.mesh = gm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.4, 0.95, 1.0) if not used else Color(0.35, 0.38, 0.4)
	mat.emission_enabled = not used
	mat.emission = Color(0.3, 0.9, 1.0)
	mat.emission_energy_multiplier = 1.5
	gem.material_override = mat
	gem.position = p + Vector3(0, 1.4, 0)
	gem.rotation = Vector3(0.0, 0.6, 0.0)
	world_root.add_child(gem)
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 0.9, 1.0)
	l.light_energy = 1.2 if not used else 0.0
	l.omni_range = 6.0
	l.position = p + Vector3(0, 1.6, 0)
	world_root.add_child(l)
	if not used:
		interacts.append({"kind": "wshrine", "pos": p + Vector3(0, 1.0, 0), "node": gem, "gem": gem, "light": l, "poi": key, "used": false})
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			surf_props[c + Vector2i(dx, dy)] = "shrine"
	surf_marks.append({"cell": c, "kind": "shrine", "poi": key})

# ── руины ──
func _surf_ruin(c: Vector2i, b: SurfaceBiomeDef, rng: RandomNumberGenerator) -> void:
	var p := _cc(c)
	var stone := b.cliff_color.lerp(Color(0.6, 0.6, 0.62), 0.6)
	var moss := b.grass_color.darkened(0.1)
	var r := CELL * 2.2
	_vox_begin()
	# четыре стены по 0.5 м кусками разной высоты, местами провалы; в каждой — проход посередине
	for side in 4:
		var t := -r
		while t < r:
			var mid := absf(t + 0.25) < 1.0
			var hgt := 0.0 if mid or rng.randf() < 0.18 else rng.randf_range(0.4, 2.8)
			var q: Vector3
			match side:
				0: q = p + Vector3(t + 0.25, 0, -r)
				1: q = p + Vector3(t + 0.25, 0, r)
				2: q = p + Vector3(-r, 0, t + 0.25)
				_: q = p + Vector3(r, 0, t + 0.25)
			var gy := _surf_h(q) - 0.4
			if hgt > 0.0:
				var e := Vector3(0.25, 0, 0.3) if side < 2 else Vector3(0.3, 0, 0.25)
				_vox_box(Vector3(q.x - e.x, gy, q.z - e.z), Vector3(q.x + e.x, gy + 0.4 + hgt, q.z + e.z), stone.darkened(rng.randf_range(0.0, 0.15)))
				_rl_as("moss")
				_vox_box(Vector3(q.x - e.x, gy + 0.4 + hgt, q.z - e.z), Vector3(q.x + e.x, gy + 0.55 + hgt, q.z + e.z), moss)
				_rl_as("stone")
				_static_box(Vector3(q.x, gy + (0.4 + hgt) * 0.5, q.z), Vector3(e.x * 2.0, 0.4 + hgt, e.z * 2.0))
			t += 0.5
	# обломок колонны и плиты пола
	for k in 3:
		var q2 := p + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
		q2.y = _surf_h(q2)
		_vox_box(q2 + Vector3(-0.3, -0.2, -0.3), q2 + Vector3(0.3, rng.randf_range(0.3, 1.2), 0.3), stone.lightened(0.05))
	_vox_flush()
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			surf_props[c + Vector2i(dx, dy)] = "ruin"
	surf_props.erase(c)
	_poi_chest(c, mini(2, _poi_quality(c) + 1))
	surf_marks.append({"cell": c, "kind": "ruin", "poi": _poi_key(c)})
	# страж — заметно сильнее обычных, и пара врагов вокруг
	var pool := _camp_mobs(b)
	if pool.is_empty() or poi_done.has(_poi_key(c)):
		return
	floor_level = _land_level(c) + 3
	var gk: String = pool[rng.randi() % pool.size()]
	if Game.enemy_defs.has(gk):
		var gp := p + Vector3(0, 0, 1.4)
		gp.y = _surf_h(gp)
		_spawn_enemy(gp, gk)
		if not enemies.is_empty():
			var ge: Dictionary = enemies[enemies.size() - 1]
			ge["guard"] = true
	floor_level = _land_level(c) + 1
	for k in 2:
		var mk: String = pool[rng.randi() % pool.size()]
		if Game.enemy_defs.has(mk):
			var mp := p + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
			mp.y = _surf_h(mp)
			_spawn_enemy(mp, mk)

# ───── ЗЕМЛИ, ДЕРЕВНИ, БОССЫ НА ПОЛЯХ, БАШНЯ КОЛДУНА ─────
# Дом — у одного края карты, башня колдуна — у другого. Между ними земли из config/zones: уровень врагов
# растёт с расстоянием от дома. В землях с деревней беда (босс на полях); убил босса — деревня спасена
# (отдых, задания, путь между спасёнными деревнями) и выпал осколок печати. Осколки открывают башню.

var tower_cell := Vector2i(-1, -1)
var tower_gate := Vector2i(-1, -1)
var surf_villages: Array = []   # {cell, gate, zone, name, elder}
var _zone_cache: Array = []

func _lands() -> Array:
	if _zone_cache.is_empty():
		var paths: Array[String] = []
		var dir := DirAccess.open("res://config/zones")
		if dir != null:
			for f in dir.get_files():
				var fn := f.trim_suffix(".remap")
				if fn.ends_with(".tres") or fn.ends_with(".res"):
					paths.append("res://config/zones/" + fn)
		paths.sort()
		for pth in paths:
			var z := load(pth)
			if z is ZoneDef and (z as ZoneDef).enabled:
				_zone_cache.append(z)
		_zone_cache.sort_custom(func(a: ZoneDef, b: ZoneDef) -> bool: return a.from < b.from)
		if try_biome != null and not _zone_cache.is_empty():   # проба: одна земля — та, где этот биом живёт, с её врагами
			var own := _zone_cache.filter(func(z: ZoneDef) -> bool: return z.biome == try_biome)
			_zone_cache = [own[0] if not own.is_empty() else _zone_cache[0]]
	return _zone_cache

# уровень пещеры: на вывеске у входа и в заданиях один и тот же
func _cave_level(l: LocationDef) -> int:
	return 1 + l.tier * _wdef().levels_per_tier

func _final_loc() -> LocationDef:
	var wd := _wdef()
	if ResourceLoader.exists("res://config/locations/wizard.tres"):
		return load("res://config/locations/wizard.tres") as LocationDef
	return null

# доля пути от дома до края карты (0..1), во все стороны; границы земель неровные (шум)
var _land_noise: FastNoiseLite
func _land_radius() -> float:
	# между «до ближайшего края» и «до дальнего угла»: внешняя земля не съедает углы карты
	var e := float(mini(mini(village_cell.x, MAP_W - 1 - village_cell.x), mini(village_cell.y, MAP_H - 1 - village_cell.y)))
	var cx := float(maxi(village_cell.x, MAP_W - 1 - village_cell.x))
	var cy := float(maxi(village_cell.y, MAP_H - 1 - village_cell.y))
	if _coast_on():   # земля кончается у пляжа, а не у стены
		var b := _coast_band() / CELL
		e -= b
		cx -= b
		cy -= b
	return maxf(20.0, (e + sqrt(cx * cx + cy * cy)) * 0.5 - 4.0)

var _jmap := PackedFloat64Array()   # _journey_t всех клеток: считается один раз при постройке мира
func _journey_t(c: Vector2i) -> float:
	if _jmap.size() == MAP_W * MAP_H and c.x >= 0 and c.y >= 0 and c.x < MAP_W and c.y < MAP_H:
		return _jmap[c.y * MAP_W + c.x]
	var t := maxf(0.0, Vector2(c - village_cell).length() - hill_r) / maxf(1.0, _land_radius() - hill_r)   # деревня на горе: земли считаются от подножия
	if _land_noise != null and t > 0.12:
		t += _land_noise.get_noise_2d(float(c.x), float(c.y)) * _wdef().land_warp
	return clampf(t, 0.0, 1.0)

func _land_index(c: Vector2i) -> int:
	var zs := _lands()
	var t := _journey_t(c)
	var zi := 0
	for i in zs.size():
		if t >= (zs[i] as ZoneDef).from:
			zi = i
	return zi

func _land_at(c: Vector2i) -> ZoneDef:
	var zs := _lands()
	return zs[_land_index(c)] if not zs.is_empty() else null

func _land_level(c: Vector2i) -> int:
	var zs := _lands()
	if zs.is_empty():
		return 1
	if try_biome != null:
		return level   # проба биома: враги герою по силам
	var zi := _land_index(c)
	var z: ZoneDef = zs[zi]
	var t0 := z.from
	var t1 := (zs[zi + 1] as ZoneDef).from if zi + 1 < zs.size() else 1.0
	var f := clampf((_journey_t(c) - t0) / maxf(0.01, t1 - t0), 0.0, 1.0)
	return maxi(z.level + int(round(f * float(z.level_span))), _dist_level(c))

# уровень по расстоянию от дома (world «Враги: уровни»); за краем земель продолжает расти — потолка нет
func _dist_level(c: Vector2i) -> int:
	var wd := _wdef()
	if not wd.level_by_distance:
		return 1
	var calm := hill_r + float(wd.level_calm)   # спокойные места у дома: рост уровня начинается за ними
	var t := maxf(0.0, Vector2(c - village_cell).length() - calm) / maxf(1.0, _land_radius() - calm)
	if _land_noise != null and t > 0.12:
		t += _land_noise.get_noise_2d(float(c.x), float(c.y)) * wd.land_warp
	t = maxf(0.0, t)
	return 1 + int(round(float(wd.level_edge - 1) * pow(t, wd.level_curve)))

# какие уровни у земли по счёту zi на самом деле: у её начала и у дальнего края
func _land_levels(zi: int) -> Vector2i:
	var zs := _lands()
	var z: ZoneDef = zs[zi]
	var t1 := (zs[zi + 1] as ZoneDef).from if zi + 1 < zs.size() else 1.0
	return Vector2i(maxi(z.level, _dist_level_t(z.from)), maxi(z.level + z.level_span, _dist_level_t(t1)))

# уровень по расстоянию на доле пути t (границы — ровные кольца, без шума)
func _dist_level_t(t: float) -> int:
	var wd := _wdef()
	if not wd.level_by_distance:
		return 1
	var calm := hill_r + float(wd.level_calm)
	var d := hill_r + t * (_land_radius() - hill_r)
	return 1 + int(round(float(wd.level_edge - 1) * pow(maxf(0.0, d - calm) / maxf(1.0, _land_radius() - calm), wd.level_curve)))

# клетка на доле пути t от дома (в любую сторону), ровная, сухая и свободная. away — не ближе этого к клеткам из списка
func _land_spot(t: float, flat: float, free_r: int, away: Array = [], away_d := 0.0, ang0 := -1.0) -> Vector2i:
	var wd := _wdef()
	var a := Vector2(village_cell)
	var rad := _land_radius()
	for tries in 500:
		var tt := clampf(t + gen_rng.randf_range(-0.05, 0.05), 0.03, 1.0)
		var ang := gen_rng.randf() * TAU if ang0 < 0.0 or tries > 300 else ang0 + gen_rng.randf_range(-0.5, 0.5)
		var p := a + Vector2(cos(ang), sin(ang)) * (hill_r + tt * (rad - hill_r))
		var c := Vector2i(int(p.x), int(p.y))
		if c.x < free_r + 3 or c.y < free_r + 3 or c.x >= MAP_W - free_r - 3 or c.y >= MAP_H - free_r - 3:
			continue
		if _fh(c) < wd.water_level + 0.8 or not _reach(c):
			continue
		var far_ok := true
		for o: Vector2i in away:
			if Vector2(c).distance_to(Vector2(o)) < away_d:
				far_ok = false
				break
		if not far_ok:
			continue
		var ok := true
		for dy in range(-free_r, free_r + 1):
			for dx in range(-free_r, free_r + 1):
				var n := c + Vector2i(dx, dy)
				if ok and (not _walk(n) or pool_map[_idx(n.x, n.y)] == 1 or surf_props.has(n) or absf(_fh(n) - _fh(c)) > flat):
					ok = false
		if ok:
			return c
	return Vector2i(-1, -1)

# куда можно дойти от дома пешком (вверх не больше 1.3 м за клетку, вода — вплавь). Вершины гор за отвесными
# уступами недоступны — места (вышки, сундуки, деревни, пещеры) туда не ставятся
var surf_reach := PackedByteArray()
var glades: Array[Vector3] = []       # просторные поляны: x, y — середина (клетки), z — радиус (клеток) — 07f6_fable.gd
var valley := Vector3.ZERO            # долина (или возвышение) у старта: x, y — середина (клетки), z — во сколько раз шире обычной; 0 — нет её
var valley_home := 0.0                # высота деревни на её склоне, м
var peaks: Array[Vector3] = []        # отдельные высокие горы, так же
var link_way := {}                    # клетки насыпанных перешейков
var glade_k := PackedByteArray()      # сколько поляны в клетке, 0..255; пусто — полян нет
var _glade_y := PackedFloat32Array()  # высота каждой поляны и каждой горы, м
var _peak_h := PackedFloat32Array()
var coast_s := PackedFloat32Array()   # метров от линии берега вглубь земли по клеткам, минус — океан (07f2_coast.gd); пусто — океана нет
func _surf_reach_fill() -> void:
	var n := MAP_W * MAP_H
	surf_reach = PackedByteArray()
	surf_reach.resize(n)
	var fh := floor_h
	var pool := pool_map
	var st := PackedInt32Array([_idx(village_cell.x, village_cell.y)])
	surf_reach[st[0]] = 1
	var steps := 0
	while not st.is_empty():
		var i := st[st.size() - 1]
		st.resize(st.size() - 1)
		steps += 1
		if steps & 16383 == 0:
			Loading.tick()
		var x := i % MAP_W
		var h := fh[i]
		if x > 0 and surf_reach[i - 1] == 0 and (pool[i - 1] != 0 or fh[i - 1] - h <= 1.3):
			surf_reach[i - 1] = 1
			st.append(i - 1)
		if x < MAP_W - 1 and surf_reach[i + 1] == 0 and (pool[i + 1] != 0 or fh[i + 1] - h <= 1.3):
			surf_reach[i + 1] = 1
			st.append(i + 1)
		if i >= MAP_W and surf_reach[i - MAP_W] == 0 and (pool[i - MAP_W] != 0 or fh[i - MAP_W] - h <= 1.3):
			surf_reach[i - MAP_W] = 1
			st.append(i - MAP_W)
		if i + MAP_W < n and surf_reach[i + MAP_W] == 0 and (pool[i + MAP_W] != 0 or fh[i + MAP_W] - h <= 1.3):
			surf_reach[i + MAP_W] = 1
			st.append(i + MAP_W)
	# на самой горе ничего случайного не ставится (мобы, пещеры, сундуки, лагеря): там только деревня и дорога
	if hill_r > 0.0:
		for y in range(maxi(0, village_cell.y - int(hill_r) - 2), mini(MAP_H, village_cell.y + int(hill_r) + 3)):
			for x in range(maxi(0, village_cell.x - int(hill_r) - 2), mini(MAP_W, village_cell.x + int(hill_r) + 3)):
				if _on_hill(Vector2i(x, y)):
					surf_reach[_idx(x, y)] = 0
	_plat_reach()    # и на высоких плато: туда ведёт верёвка
	_coast_reach()   # и на пляже, если он спокойный

func _plat_reach() -> void:
	pass       # → 07f6c_basins.gd

func _plat_trim() -> void:
	pass

func _bsn_round_hm(_k: int) -> void:
	pass

func _bsn_round_old() -> void:
	pass

func _bsn_round_done() -> void:
	pass

func _plat_lift(_o: PackedFloat32Array, _y0: int, _y1: int, _k: int) -> void:
	pass

func _plat_shelves() -> void:
	pass

func _plat_blocks() -> void:
	pass       # → 07f6d_plat_wall.gd

func _plat_walls() -> PackedByteArray:
	return PackedByteArray()

func _reach(c: Vector2i) -> bool:
	return surf_reach.size() == MAP_W * MAP_H and surf_reach[_idx(c.x, c.y)] == 1

# ── как далеко от родной деревни (world.tres → «Как далеко от деревни») ──
# own — своё расстояние вещи, м; действует большее из него и общего clear_home. Дальше трёх четвертей пути до края не отодвинуть
func _home_far(own := 0.0) -> float:
	var v := village_cell
	var edge := float(mini(mini(v.x, MAP_W - 1 - v.x), mini(v.y, MAP_H - 1 - v.y))) * CELL
	return minf(maxf(own, _wdef().clear_home), edge * 0.75)

# докуда вокруг деревни сказка: ни дорог для машин, ни шоссе, ни хайвея, ни вышек (world.tres → tale_home), м.
# Всё, что принесли захватчики, и всё техническое ставим не ближе: _home_far(maxf(своё, _tale_far()))
func _tale_far() -> float:
	var v := village_cell
	var edge := float(mini(mini(v.x, MAP_W - 1 - v.x), mini(v.y, MAP_H - 1 - v.y))) * CELL
	return minf(_wdef().tale_home, edge * 0.5)

# достаточно ли клетка далеко от деревни; d — метры из _home_far
func _home_ok(c: Vector2i, d: float) -> bool:
	return not _valley_floor(c) and _far_ok(c, d)

# чистый луг вокруг места, где просыпается герой (07f6b_valley.gd)
func _valley_floor(_c: Vector2i) -> bool:
	return false

func _far_ok(c: Vector2i, d: float) -> bool:
	return d <= 0.0 or Vector2(c - village_cell).length() * CELL >= d

# что лежит на прямой между клетками: {n — всего преград, cliffs, water, climbs, woods, captured}. Подряд идущее — одна преграда
func _way_trial(a: Vector2i, b: Vector2i) -> Dictionary:
	var key := [a, b]
	if _trial_keep.has(key):
		return _trial_keep[key]
	var out := {"cliffs": 0, "water": 0, "climbs": 0, "woods": 0, "captured": 0}
	var steps := maxi(1, int(Vector2(b - a).length()))
	var h0 := _fh(a)
	var low := h0             # нижняя точка нынешнего подъёма
	var cliff_at := -99
	var wet := 0
	var trees := 0.0
	for k in range(1, steps + 1):
		var q := Vector2i(Vector2(a).lerp(Vector2(b), float(k) / float(steps)).round())
		if not _inb(q.x, q.y):
			continue
		var h := _fh(q)
		if absf(h - h0) > 1.3:
			if k - cliff_at > 6:
				out["cliffs"] += 1
			cliff_at = k
			low = h
		elif h < low:
			low = h
		elif h - low > 9.0:   # долгий подъём без обрыва
			out["climbs"] += 1
			low = h
		if pool_map[_idx(q.x, q.y)] == 1 and float(liquid_lvl.get(q, -99.0)) - h > CFG.swim_depth:
			wet += 1
			if wet == 3:
				out["water"] += 1
		else:
			wet = 0
		trees *= 0.93
		for y in range(-1, 2):   # полоса в три клетки
			if String(surf_props.get(q + Vector2i(0, y), "")) == "tree":
				trees += 1.0
		if trees > 5.0:
			out["woods"] += 1
			trees = -5.0
		h0 = h
	for m: Dictionary in surf_marks:
		if String(m["kind"]) != "captured" or poi_done.has(String(m.get("poi", "-"))):
			continue
		var c := Vector2(m["cell"] as Vector2i)
		if c.distance_to(Vector2(b)) > 3.0 and c.distance_to(Geometry2D.get_closest_point_to_segment(c, Vector2(a), Vector2(b))) < float(m.get("radius", 6)) + 4.0:
			out["captured"] += 1
	out["n"] = int(out["cliffs"]) + int(out["water"]) + int(out["climbs"]) + int(out["woods"]) + int(out["captured"])
	_trial_keep[key] = out
	return out
var _trial_keep := {}   # посчитанные дороги; новый мир — заново

# занятые места: деревни, башня, дом — чтобы новые места не липли к ним
func _busy_cells() -> Array:
	var out: Array = [village_cell]
	for vz: Dictionary in surf_villages:
		out.append(vz["cell"])
	if tower_cell.x >= 0:
		out.append(tower_cell)
	for m: Dictionary in surf_marks:
		if String(m["kind"]) == "fuel":   # у заправки не заведётся босс
			out.append(m["cell"])
	return out

func _surf_far_villages() -> void:
	var zs := _lands()
	var rng := RandomNumberGenerator.new()
	rng.seed = gen_rng.randi()
	if not _wdef().far_villages:
		return
	var gap := float(_wdef().village_gap)
	var spare := 0
	for zi in zs.size():
		var z: ZoneDef = zs[zi]
		if z.village == "":
			continue
		var t1 := (zs[zi + 1] as ZoneDef).from if zi + 1 < zs.size() else 1.0
		var names: Array[String] = [z.village]
		names.append_array(z.more_villages)
		# большая карта — деревень больше: названия берутся по порядку из world.tres → village_names
		var want := int(round(float(names.size()) * _big_k() * _wdef().village_more))
		if want < names.size():
			names.resize(want)
		for k in want - names.size():
			Loading.tick()
			if spare >= _wdef().village_names.size():
				break
			names.append(_wdef().village_names[spare])
			spare += 1
		var a0 := rng.randf() * TAU
		for k in names.size():
			Loading.tick()
			var nm := names[k]
			var c := _land_spot(lerpf(z.from, t1, rng.randf_range(0.3, 0.7)), 3.0, 7, _busy_cells(), gap, fmod(a0 + TAU * float(k) / float(names.size()), TAU))
			if c.x < 0:
				c = _land_spot(lerpf(z.from, t1, 0.5), 4.0, 6, _busy_cells(), minf(26.0, gap))
			if c.x < 0:
				continue
			_surf_small_village(c, zi, z, rng, nm)

func _surf_small_village(v: Vector2i, zi: int, z: ZoneDef, rng: RandomNumberGenerator, vname := "") -> void:
	var wd := _wdef()
	var vp := _cc(v)
	if vname == "":
		vname = z.village
	# площадь — не ниже воды с запасом (иначе деревня у озера оказывается в воде)
	_surf_flatten(Rect2(Vector2(vp.x, vp.z) - Vector2(13, 13), Vector2(26, 26)), maxf(_surf_raw(vp.x, vp.z), wd.water_level + 1.0), 6.0)
	_vox_begin()
	# таверна — в каждой деревне, в каждой второй… (world «Таверны» → village_inns), на месте северного дома
	var vi := surf_villages.size()
	var inn := floorf(float(vi + 1) * wd.village_inns + 0.001) > floorf(float(vi) * wd.village_inns + 0.001)
	var inn_keeper := Vector3.ZERO
	var inn_door := Vector3.ZERO
	if inn:
		inn_door = _surf_house(v + Vector2i(-2, -6), Vector2i(4, 3), Vector2i(0, 1), wd.inn_wall, wd.inn_roof, rng, 2)
		inn_keeper = _tavern_interior(_house_box)
	if wd.on_houses:   # world «Родная деревня» → on_houses: без домов остаются костёр и староста
		var slots := [[Vector2i(-6, -2), Vector2i(1, 0)], [Vector2i(4, -2), Vector2i(-1, 0)], [Vector2i(-1, -6), Vector2i(0, 1)],
			[Vector2i(-6, 2), Vector2i(1, 0)], [Vector2i(4, 2), Vector2i(-1, 0)], [Vector2i(-6, -6), Vector2i(0, 1)], [Vector2i(4, -6), Vector2i(0, 1)]]
		if inn:
			slots.remove_at(2)
		for k in mini(wd.village_houses, slots.size()):
			var hr := rng if k < 3 and not inn else _own_rng(v, k)
			_surf_house(v + (slots[k][0] as Vector2i), Vector2i(3, 3), slots[k][1], _house_col(wd.house_walls, zi + k), _house_col(wd.house_roofs, zi + k), hr)
			_home_interior(_house_box, hr)
	# костёр на площади и староста у него
	var fp := _cc(v)
	fp.y = _surf_h(fp)
	var log_c := Color(0.35, 0.22, 0.12)
	_rl_part(["fire", fp])
	_rl_as("-")
	_vox_box(fp + Vector3(-0.6, 0, -0.12), fp + Vector3(0.6, 0.2, 0.12), log_c)
	_vox_box(fp + Vector3(-0.12, 0.05, -0.6), fp + Vector3(0.12, 0.25, 0.6), log_c.darkened(0.1))
	var ep := fp + Vector3(1.8, 0, 0.6)
	ep.y = _surf_h(ep)
	_f_person(ep, Vector3(-1, 0, 0), Color(0.35, 0.3, 0.5), 0, {"hair": Color(0.75, 0.75, 0.75)})
	_vox_flush()
	_fire_add(fp, _light_at(fp + Vector3(0, 1.0, 0), Color(1.0, 0.6, 0.25), 1.8, 9.0), false)
	surf_props[v] = "fire"
	interacts.append({"kind": "campfire", "pos": fp + Vector3(0, 0.6, 0)})
	var lab := _label3d(vname, Color(1.0, 0.9, 0.6), 0.0, 56)
	lab.position = ep + Vector3(0, 2.6, 0)
	world_root.add_child(lab)
	interacts.append({"kind": "elder", "pos": ep + Vector3(0, 1.0, 0), "village": vi, "node": lab})
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if Vector2i(dx, dy) != Vector2i.ZERO and not surf_props.has(v + Vector2i(dx, dy)):
				surf_props[v + Vector2i(dx, dy)] = "square"
	surf_villages.append({"cell": v, "gate": v + Vector2i(0, 3), "zone": zi, "name": vname, "elder": ep})
	surf_marks.append({"cell": v, "kind": "village", "village": vi})
	for k in [v + Vector2i(0, 3), v + Vector2i(0, 4)]:
		surf_props.erase(k)
	if inn:
		var it := {"kind": "tavern", "pos": inn_keeper, "node": _inn_sign(inn_door), "inn": vname}
		if wd.village_npcs and _villager("keeper", true) != null:
			it["npc"] = _npc_make(_villager("keeper", true), inn_keeper - Vector3(-1.0, 1.0, 0), Vector3(-1, 0, 0), _own_rng(v, 78), true, vname)["id"]
		interacts.append(it)
	if wd.village_npcs:
		_surf_far_npcs(v, vname)

# башня колдуна: высокая, чёрная, видно из любой точки карты; дверь — проход в темноту, как тоннель пещеры
func _surf_wizard_tower() -> void:
	if not _wdef().wizard_tower or _final_loc() == null:
		return
	# отступ от деревни дальше, чем wizard_ring, — башня уходит за него (0.06 — разброс внутри _land_spot)
	var far := (_home_far(_wdef().towers_home) / CELL - hill_r) / maxf(1.0, _land_radius() - hill_r)
	tower_cell = _land_spot(maxf(_wdef().wizard_ring, far + 0.06 if far > 0.0 else 0.0), 3.0, 5, _busy_cells(), 30.0)
	if tower_cell.x < 0:
		return
	var c := tower_cell
	var p := _cc(c)
	var hg := _surf_raw(p.x, p.z)
	_surf_flatten(Rect2(Vector2(p.x, p.z) - Vector2(12, 12), Vector2(24, 24)), hg, 8.0)
	var stone := Color(0.18, 0.16, 0.22)
	var glow := Color(0.6, 0.3, 1.0)
	var r := 4.0
	var top := hg + 46.0
	_vox_begin()
	_rl_part(["wizard", Vector3(p.x, hg, p.z), r, top - hg, stone, glow])
	_rl_as("-")
	# ствол — восьмигранник из кубиков, сужается кверху; пояса и окна светятся
	var y := hg - 0.5
	var k := 0
	while y < top:
		var rr := lerpf(r, r * 0.7, (y - hg) / (top - hg))
		var col := stone.lightened(0.04 * float(k % 3))
		_vox_box(Vector3(p.x - rr, y, p.z - rr * 0.42), Vector3(p.x + rr, y + 1.0, p.z + rr * 0.42), col)
		_vox_box(Vector3(p.x - rr * 0.42, y, p.z - rr), Vector3(p.x + rr * 0.42, y + 1.0, p.z + rr), col)
		_vox_box(Vector3(p.x - rr * 0.78, y, p.z - rr * 0.78), Vector3(p.x + rr * 0.78, y + 1.0, p.z + rr * 0.78), col)
		if k % 7 == 6:
			_vox_box(Vector3(p.x - rr * 0.2, y + 0.2, p.z + rr - 0.1), Vector3(p.x + rr * 0.2, y + 0.8, p.z + rr + 0.05), glow)
		y += 1.0
		k += 1
	# шпиль и светящаяся корона
	var hw := r * 0.75
	while hw > 0.2:
		_vox_box(Vector3(p.x - hw, y, p.z - hw), Vector3(p.x + hw, y + 0.8, p.z + hw), stone.darkened(0.2))
		hw -= 0.35
		y += 0.8
	_vox_box(Vector3(p.x - 0.4, y, p.z - 0.4), Vector3(p.x + 0.4, y + 2.5, p.z + 0.4), glow)
	_rl_as()
	# дверь к югу (к дому): проём, рама
	var tv := Vector2(village_cell - c)
	var d := Vector2i(int(signf(tv.x)), 0) if absf(tv.x) > absf(tv.y) else Vector2i(0, int(signf(tv.y)))
	var fw := Vector3(d.x, 0, d.y)
	var sd := Vector3(absf(fw.z), 0, absf(fw.x))
	var m := p + fw * (r + 0.05)
	m.y = hg
	_tbox(m, fw, sd, Vector3(-1.0, 0, -0.6), Vector3(1.0, 2.8, 0.0), Color(0.01, 0.0, 0.02))
	for s2: float in [-1.0, 1.0]:
		_tbox(m, fw, sd, Vector3(s2 * 1.0, 0, -0.3), Vector3(s2 * 1.5, 3.4, 0.4), glow.darkened(0.5))
	_tbox(m, fw, sd, Vector3(-1.5, 2.8, -0.3), Vector3(1.5, 3.4, 0.4), glow.darkened(0.5))
	_vox_flush()
	_static_box(Vector3(p.x, (hg + top) * 0.5, p.z), Vector3(r * 2.0, top - hg + 1.0, r * 2.0))
	var l := OmniLight3D.new()
	l.light_color = glow
	l.light_energy = 3.0
	l.omni_range = 14.0
	l.position = Vector3(p.x, y + 1.0, p.z)
	world_root.add_child(l)
	_light_at(m + fw * 1.5 + Vector3(0, 2.5, 0), glow, 1.5, 6.0)
	var lab := _label3d(_final_loc().title, Color(0.85, 0.6, 1.0), 0.0, 64)
	lab.position = m + fw * 0.8 + Vector3(0, 4.2, 0)
	world_root.add_child(lab)
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			surf_props[c + Vector2i(dx, dy)] = "tower"
	tower_gate = c + d * 4
	surf_props.erase(tower_gate)
	interacts.append({"kind": "wtower", "pos": m + fw * 0.8 + Vector3(0, 1.0, 0), "node": lab, "loc": _final_loc().to_dict(), "cell": c, "front": tower_gate})
	surf_marks.append({"cell": c, "kind": "wtower"})

# Стаи врагов на полях: кто — из списка биома (field_mobs), уровень — по расстоянию от дома
# Врагов тысячи, поэтому стаи — сначала только записи (где, кто, какого уровня). Живыми они становятся, когда герой ближе
# PACK_IN, и снова прячутся в запись дальше PACK_OUT. Убитые не возвращаются до следующей постройки мира, раненые помнят здоровье
const PACK_IN := 125.0     # м; видно врагов только до FAR_SKIP (70 м)
const PACK_OUT := 170.0
const PACK_SEE := 72.0     # дальше врага уже не видно: отсюда уходят те, кому не место на тихой дороге (12f_way.gd)
const PACK_CELL := 32.0    # сторона квадрата, по которым разложены стаи, м

var _packs := {}                  # квадрат → стаи: {at, lvl, m: [[место, кто, элитный, доля здоровья]], live: [враги]}
var _packs_live: Array = []       # стаи, которые сейчас живые
var _packs_q: Array = []          # ждут появления: по одной за кадр, без рывка
var _packs_t := 0.0

func _surf_mobs() -> void:
	if not _wdef().on_packs and try_biome == null:
		return
	var zs := _lands()
	var cells: Array[PackedInt32Array] = []
	var from_home := float(_wdef().packs_from_home)
	var from_vil := float(_wdef().packs_from_village)
	for zi in zs.size():
		cells.append(PackedInt32Array())
	for part: Array in _par((MAP_H - 5) / 2, func(k0: int, k1: int) -> Array:
		var o: Array[PackedInt32Array] = []
		for zi in zs.size():
			o.append(PackedInt32Array())
		var vcf := Vector2(village_cell)
		var near: Array = surf_villages.map(func(vz: Dictionary) -> Vector2: return Vector2(vz["cell"] as Vector2i))
		for y in range(3 + k0 * 2, 3 + k1 * 2, 2):
			for x in range(3, MAP_W - 3, 2):
				var c := Vector2i(x, y)
				if _walk(c) and not surf_props.has(c) and pool_map[y * MAP_W + x] == 0 and _reach(c) and Vector2(c).distance_to(vcf) > from_home:
					if wild_cell.x >= 0 and Vector2(c - wild_cell).length() < 10.0 or _valley_floor(c):   # и не вплотную к старту в поле, а на лугу в кратере их нет совсем
						continue
					var near_v := false
					for v: Vector2 in near:
						if Vector2(c).distance_to(v) < from_vil:
							near_v = true
							break
					if not near_v:
						o[_land_index(c)].append(y * MAP_W + x)
		return o):
		for zi in zs.size():
			cells[zi].append_array(part[zi])
	var n := 0
	var own := _packs_own(cells)   # биомы со своим числом стай забирают свои клетки у земель
	for zi in zs.size():
		var z: ZoneDef = zs[zi]
		var cs: PackedInt32Array = cells[zi]
		if cs.is_empty():
			continue
		var many := float(z.packs) * _wdef().mob_density * float((own["left"] as Array)[zi])
		if z.from > 0.0:   # раньше эти стаи считались общим счётом мира: проматываем его, чтобы всё после них осталось на своих местах
			for k in _ak(int(round(many))):
				_pack_skip(gen_rng)
		var here := _cells_with_field_mobs(cs)   # стаи только там, где у биома есть свои враги; густота от этого не растёт
		if here.is_empty():
			continue
		var rng := RandomNumberGenerator.new()   # свой счёт: остальной мир от этих стай не меняется
		rng.seed = hash([_wdef().world_seed, "field_mobs", zi])
		for k in _ak(int(round(many * float(here.size()) / float(cs.size())))):
			Loading.tick()
			n += int(_pack_put(here, rng))
	for bi: int in own["cells"]:
		Loading.tick()
		var b: SurfaceBiomeDef = _surf_biomes()[bi]
		var cs: PackedInt32Array = own["cells"][bi]
		if cs.is_empty() or _mobs_of(b).is_empty():
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_wdef().world_seed, "biome_packs", b.id])
		for k in _ak(int(round(float(b.packs) * _wdef().mob_density))):
			Loading.tick()
			n += int(_pack_put(cs, rng))
	print("Стаи врагов: ", n)

# столько же бросков, сколько у одной стаи в _pack_put
func _pack_skip(rng: RandomNumberGenerator) -> void:
	rng.randi()
	rng.randi()
	rng.randf()
	for m in rng.randi_range(_wdef().pack_min, maxi(_wdef().pack_min, _wdef().pack_max)):
		rng.randi_range(-1, 1)
		rng.randi_range(-1, 1)
		rng.randf_range(-0.4, 0.4)
		rng.randf_range(-0.4, 0.4)

# Кто водится в этом месте: список биома (config/surface_biomes → field_mobs) и ничего кроме него.
# Отсюда берут врагов стаи, засады на посылку, события, ночные тени и лагеря
func _mobs_at(c: Vector2i) -> Array[String]:
	return _mobs_of(_surf_biome_at(c))

# список биома без тех, кто выключен в «Что есть в игре» (EnemyDef → enabled)
func _mobs_of(b: SurfaceBiomeDef) -> Array[String]:
	return b.field_mobs.filter(func(k: String) -> bool: return Game.enemy_defs.has(k) and (Game.enemy_defs[k] as EnemyDef).enabled)

# кого можно встретить на полях земли zi (кольца вокруг старта): списки всех биомов, что лежат в ней
func _land_mobs(zi: int) -> Array[String]:
	var out: Array[String] = []
	if not _wdef().on_packs:
		return out
	if _ring_bios.is_empty():
		for y in range(4, MAP_H, 8):
			for x in range(4, MAP_W, 8):
				var c := Vector2i(x, y)
				var i := _land_index(c)
				if not _ring_bios.has(i):
					_ring_bios[i] = {}
				_ring_bios[i][_surf_biome_at(c)] = true
	for b: SurfaceBiomeDef in _ring_bios.get(zi, {}):
		if b.packs != 0:
			out.append_array(_mobs_of(b))
	return out

var _ring_bios := {}   # земля → какие биомы в ней лежат. Считается заново в каждом мире (_packs_clear)

# одна стая на случайной клетке из cs
func _pack_put(cs: PackedInt32Array, rng: RandomNumberGenerator) -> bool:
	var ci := cs[rng.randi() % cs.size()]
	var c0 := Vector2i(ci % MAP_W, ci / MAP_W)
	# стаи не стоят вплотную (world.tres pack_gap): занято — пробуем другие клетки. Счёт свой, остальной мир от этого не меняется
	var gap := _wdef().pack_gap
	if _packs_near(_cc(c0), gap):
		var r2 := RandomNumberGenerator.new()
		r2.seed = hash([_wdef().world_seed, "pack_gap", ci])
		for t in 12:
			ci = cs[r2.randi() % cs.size()]
			if not _packs_near(_cc(Vector2i(ci % MAP_W, ci / MAP_W)), gap):
				c0 = Vector2i(ci % MAP_W, ci / MAP_W)
				break
	var pool := _mobs_at(c0)
	if pool.is_empty():
		return false
	var kind: String = pool[rng.randi() % pool.size()]
	var elite := rng.randf() < _wdef().elite_chance
	var rec := {"at": _cc(c0), "lvl": _land_level(c0), "m": [], "live": []}
	var most := (Game.enemy_defs[kind] as EnemyDef).field_max   # у слизня стаи меньше: каждый ещё и делится
	for m in rng.randi_range(_wdef().pack_min, maxi(_wdef().pack_min, _wdef().pack_max)):
		var cc := c0 + Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
		if not _walk(cc) or surf_props.has(cc):
			cc = c0
		var at := _cc(cc) + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
		if most <= 0 or m < most:
			(rec["m"] as Array).append([at, kind, elite and m == 0, 1.0])
	if _packs_near(rec["at"], _wdef().pack_gap):   # вокруг тесно (см. выбор места выше)
		return false
	var q := _pack_key(rec["at"])
	if not _packs.has(q):
		_packs[q] = []
	(_packs[q] as Array).append(rec)
	return true

# есть ли стая ближе gap метров
func _packs_near(p: Vector3, gap: float) -> bool:
	if gap <= 0.0:
		return false
	var o := _pack_key(p)
	var r := int(ceil(gap / PACK_CELL))
	for y in range(o.y - r, o.y + r + 1):
		for x in range(o.x - r, o.x + r + 1):
			for rec: Dictionary in _packs.get(Vector2i(x, y), []):
				var a: Vector3 = rec["at"]
				if Vector2(a.x - p.x, a.z - p.z).length_squared() < gap * gap:
					return true
	return false

# клетки биомов, у которых своё число стай (SurfaceBiomeDef.packs): cells — номер биома → клетки, left — какая доля клеток
# осталась каждой земле (стай у неё станет во столько же раз меньше). Своих чисел нет — cells не тронуты, доли 1
func _packs_own(cells: Array[PackedInt32Array]) -> Dictionary:
	var bs := _surf_biomes()
	var left := []
	left.resize(cells.size())
	left.fill(1.0)
	var out := {}
	if not bs.any(func(b: SurfaceBiomeDef) -> bool: return b.packs >= 0):
		return {"cells": out, "left": left}
	for zi in cells.size():
		var keep := PackedInt32Array()
		for ci in cells[zi]:
			var bi := mini(surf_bmap[ci], bs.size() - 1)
			if (bs[bi] as SurfaceBiomeDef).packs < 0:
				keep.append(ci)
				continue
			if not out.has(bi):
				out[bi] = []
			(out[bi] as Array).append(ci)
		left[zi] = float(keep.size()) / maxf(1.0, float(cells[zi].size()))
		cells[zi] = keep
	for bi: int in out:
		out[bi] = PackedInt32Array(out[bi])
	return {"cells": out, "left": left}

func _cells_with_field_mobs(cs: PackedInt32Array) -> PackedInt32Array:
	var bs := _surf_biomes()
	var has := bs.map(func(b: SurfaceBiomeDef) -> bool: return not _mobs_of(b).is_empty())
	var out := PackedInt32Array()
	for ci in cs:
		if has[mini(surf_bmap[ci], bs.size() - 1)]:
			out.append(ci)
	return out

func _packs_clear() -> void:
	_ring_bios = {}
	_packs = {}
	_packs_live = []
	_packs_q = []
	_packs_t = 0.0

func _pack_key(p: Vector3) -> Vector2i:
	return Vector2i(int(p.x / PACK_CELL), int(p.z / PACK_CELL))

# кого разбудить и кого спрятать; now — разбудить всех вокруг сразу (загрузка мира, быстрое перемещение)
func _packs_tick(delta: float, now := false) -> void:
	if not surface or _packs.is_empty():
		return
	var pp := player.global_position
	if not now:
		call("_mob3d_warm")
	_packs_t -= delta
	if _packs_t <= 0.0 or now:
		_packs_t = 0.4
		var o := _pack_key(pp)
		var r := int(ceil(PACK_IN / PACK_CELL))
		for y in range(o.y - r, o.y + r + 1):
			for x in range(o.x - r, o.x + r + 1):
				for rec: Dictionary in _packs.get(Vector2i(x, y), []):
					_pack_back(rec, pp)
					if not rec.has("on") and not rec.has("quiet") and not (rec["m"] as Array).is_empty() and Vector2((rec["at"] as Vector3).x - pp.x, (rec["at"] as Vector3).z - pp.z).length() < PACK_IN:
						if not rec.has("gboss") and not rec.has("glade") and not rec.has("guard") and _wild_off(rec["at"]):
							continue
						rec["on"] = true
						_packs_q.append(rec)
		var gone := false
		for i in range(_packs_live.size() - 1, -1, -1):
			var rec: Dictionary = _packs_live[i]
			if Vector2((rec["at"] as Vector3).x - pp.x, (rec["at"] as Vector3).z - pp.z).length() > (float(rec.get("out", PACK_OUT)) if not rec.has("quiet") else PACK_SEE) and _pack_hide(rec, pp):
				_packs_live.remove_at(i)
				gone = true
		if gone:
			for i in range(enemies.size() - 1, -1, -1):
				if (enemies[i] as Dictionary).has("hid"):
					enemies.remove_at(i)
	# по одному врагу, пока укладываемся в ~2 мс кадра: целая стая разом — заметный рывок на бегу
	var t0 := Time.get_ticks_usec()
	while not _packs_q.is_empty():
		if not now and not _pack_ready(_packs_q[0]):
			if _packs_q.size() < 2:
				break
			_packs_q.append(_packs_q.pop_front())   # модель ещё собирается в фоне: пока другая стая
			break
		if _pack_wake(_packs_q[0]):
			_packs_q.pop_front()
		if not now and Time.get_ticks_usec() - t0 > 2000:
			break

# убитые возвращаются (world «Враги» → respawn_minutes): спустя время и только пока героя рядом нет
func _pack_back(rec: Dictionary, pp: Vector3) -> void:
	if not rec.has("dead_t") or rec.has("guard") or rec.has("on") or _wdef().respawn_minutes <= 0.0 or _t - float(rec["dead_t"]) < _wdef().respawn_minutes * 60.0:
		return
	if Vector2((rec["at"] as Vector3).x - pp.x, (rec["at"] as Vector3).z - pp.z).length() < 80.0:
		return
	rec["m"] = (rec["m0"] as Array).duplicate(true)
	rec.erase("dead_t")

# модель следующего врага стаи уже собрана? (10_enemies.gd)
func _pack_ready(rec: Dictionary) -> bool:
	var ms: Array = rec["m"]
	var i := int(rec.get("next", 0))
	return i >= ms.size() or bool(call("_mob3d_ready", ms[i][1]))

# ставит следующего врага стаи; true — стая вся на месте
func _pack_wake(rec: Dictionary) -> bool:
	if not rec.has("m0"):
		rec["m0"] = (rec["m"] as Array).duplicate(true)
	var ms: Array = rec["m"]
	var i := int(rec.get("next", 0))
	if i < ms.size():
		var m: Array = ms[i]
		var keep_fl := floor_level
		floor_level = int(rec["lvl"]) if rec.has("gboss") else mini(int(rec["lvl"]), _wild_cap(m[0]))
		var e := _spawn_enemy(m[0], m[1])
		if not e.is_empty():
			if m[2]:
				_make_elite(e)
			e["hp"] = float(e["hp"]) * float(m[3])
			if rec.has("quiet"):   # тихая дорога с посылкой (12f_way.gd)
				e["calm"] = true
			if rec.has("glade"):   # поляна монстров (12n5_glades.gd)
				call("_glade_born", rec, e)
			call("_pack_apart", e)   # 10_enemies.gd
			(rec["live"] as Array).append(e)
		floor_level = keep_fl
	if i + 1 < ms.size():
		rec["next"] = i + 1
		return false
	rec.erase("next")
	_packs_live.append(rec)
	return true

# стая — обратно в запись. Кто-то гонится за героем или стоит рядом с ним — подождём
func _pack_hide(rec: Dictionary, pp: Vector3) -> bool:
	var left := []
	for e: Dictionary in rec["live"]:
		var en: Variant = e["node"]
		if float(e["hp"]) <= 0.0 or not is_instance_valid(en) or (en as Node).is_queued_for_deletion():
			continue
		if (en as Node3D).global_position.distance_to(pp) < (PACK_IN if not rec.has("quiet") else PACK_SEE):
			return false
		left.append(e)
	var m := []
	for e: Dictionary in left:
		m.append([e["home"], e["kind"], bool(e.get("elite", false)), clampf(float(e["hp"]) / maxf(1.0, float(e["max_hp"])), 0.05, 1.0)])
		(e["node"] as Node3D).queue_free()
		e["hid"] = true
	rec["m"] = m
	if m.size() < (rec["m0"] as Array).size() and not rec.has("dead_t"):
		rec["dead_t"] = _t
	rec["live"] = []
	rec.erase("on")
	return true

# босс земель: стоит у дальнего края своей земли, крупный, видно издалека. Убитый не возвращается (у героя)
func _surf_field_bosses() -> void:
	if not _wdef().on_field_bosses:
		return
	var zs := _lands()
	var keep_fl := floor_level
	for zi in zs.size():
		var z: ZoneDef = zs[zi]
		if z.boss == "" or poi_done.has("boss%d" % zi):
			continue
		if not Game.enemy_defs.has(z.boss):
			push_warning("Босс земли «%s» не появится: врага с id «%s» нет в config/enemies" % [z.resource_path.get_file(), z.boss])
			continue
		var t1 := (zs[zi + 1] as ZoneDef).from if zi + 1 < zs.size() else 1.0
		var busy := _busy_cells()
		if _wdef().start_field_r > 0.0 and wild_cell.x >= 0:
			busy = busy + [wild_cell]   # не на поле рядом с новичком
		var c := _land_spot(lerpf(z.from, t1, 0.6), 2.0, 2, busy, 24.0)
		if c.x < 0:
			c = _land_spot(lerpf(z.from, t1, 0.5), 6.0, 1)   # не нашлось ровного — попроще
		if c.x < 0:
			push_warning("Босс «%s» не появится: в земле «%s» не нашлось места" % [z.boss_title, z.resource_path.get_file()])
			continue
		floor_level = maxi(z.level + z.level_span, _land_level(c)) + 1   # чуть сильнее всех вокруг
		var e := _spawn_enemy(_cc(c), z.boss)
		if e.is_empty():
			continue
		e["fboss"] = zi
		e["hp"] = float(e["hp"]) * z.boss_hp
		e["max_hp"] = e["hp"]
		e["dmg"] = float(e["dmg"]) * z.boss_dmg
		e["xp"] = int(float(e["xp"]) * z.boss_xp)
		e["gold"] = int(float(e["gold"]) * z.boss_gold)
		e["name"] = "★ " + (z.boss_title if z.boss_title != "" else String(e["name"]))
		(e["node"] as Node3D).scale = Vector3.ONE * z.boss_scale
		surf_marks.append({"cell": c, "kind": "boss", "poi": "boss%d" % zi})
	floor_level = keep_fl

# ───── КАМНИ (файлы config/rocks/*.tres, биом → «Камни») ─────
# материал для кубиков своего размера (деревья, камни): как у рельефа, но без пестроты по сетке рельефа —
# иначе её клетки не совпадают с кубиками и на одной грани кубика выходят две полоски разного тона
func _own_mat() -> ShaderMaterial:
	if _lk_mat_own == null and _lk_mat != null:
		_lk_mat_own = _lk_mat.duplicate() as ShaderMaterial
		_lk_mat_own.set_shader_parameter("mottle", false)
	return _lk_mat_own if _lk_mat_own != null else _lk_mat

# ближние деревья — тем же материалом, но отдельным: окно в кроне (tp_crown) не должно задевать камни и всё дальнее
func _tree_mat() -> ShaderMaterial:
	if _lk_mat_tree == null and _own_mat() != null:
		_lk_mat_tree = _own_mat().duplicate() as ShaderMaterial
	return _lk_mat_tree

# Форму собирает RockGen (scripts/common/rock_gen.gd) — тот же, что в превью scenes/rock_preview.tscn.
# сетка камня: порода + номер варианта. Одна и та же форма при любом размере кубика
func _rock_grid(rd: RockDef, skey: String, voxel: float) -> VoxGrid:
	var r := RandomNumberGenerator.new()
	r.seed = hash("rock" + skey) + int(surf_loc.get("seed", 1))
	return RockGen.build(rd, r, voxel, rd.real_model == null)   # у своей модели корня нет: она только садится глубже

# подошва камня: точки по её краю и на 0.25 м снаружи (у обрыва земля падает на метры и между точками), м от середины
func _rock_foot(vg: VoxGrid) -> PackedVector2Array:
	var cells := {}
	for f: Vector3i in vg.foot():
		cells[Vector2i(f.x, f.z)] = true
	var pts := {}
	for c: Vector2i in cells:
		if cells.has(c + Vector2i.LEFT) and cells.has(c + Vector2i.RIGHT) and cells.has(c + Vector2i.UP) and cells.has(c + Vector2i.DOWN):
			continue
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				pts[c + Vector2i(dx, dy)] = true
	var out := PackedVector2Array()
	for c: Vector2i in pts:
		var q := vg.pos(c.x, 0, c.y)
		out.append(Vector2(q.x, q.z))
	return out

func _disc_foot(r: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2.ZERO])
	for k in 12:
		for j in [0.5, 1.0]:
			out.append(Vector2.from_angle(TAU * float(k) / 12.0) * r * j)
	return out

const STONE_SINK := 0.35   # какую долю перепада высоты под камнем он садится; остальное закрывает корень

# на какой высоте стоит камень, чтобы ни один край не висел: foot — его подошва, root — глубина корня
func _stone_y(p: Vector3, foot: PackedVector2Array, root: float, turn := 0.0) -> float:
	var y := minf(_surf_h(p), _surf_raw(p.x, p.z))
	var low := y
	for f in foot:
		var q := f.rotated(-turn)   # поворот вокруг Y в плоскости xz идёт в обратную сторону
		low = minf(low, _surf_raw(p.x + q.x, p.z + q.y))
	return y - maxf((y - low) * STONE_SINK, y - low - root + 0.15) if low < y - 0.05 else y - 0.05

func _rock_mesh(rd: RockDef, skey: String, b: SurfaceBiomeDef) -> ArrayMesh:
	var cols := RockGen.colors(rd, b.cliff_color, b.grass_color)
	if _rl_rocks_on():
		return _rl_rock(rd, func(vs: float) -> VoxGrid: return _rock_grid(rd, skey, vs), cols)
	return _rock_grid(rd, skey, _pv()).mesh(cols, _own_mat(), rd.shade, true, true)

# тот же камень из кубиков вдвое крупнее: на 200 м кубик и так меньше точки экрана
func _rock_far(rd: RockDef, skey: String, b: SurfaceBiomeDef) -> ArrayMesh:
	if _rl_rocks_on() or not _wdef().far_rough:
		return null
	return _rock_grid(rd, skey, _pv() * 2.0).mesh(RockGen.colors(rd, b.cliff_color, b.grass_color), _own_mat(), rd.shade)

func _surf_rocks() -> void:
	var wd := _wdef()
	if _lk_mat == null:
		_lk_prepare()
	var rng := RandomNumberGenerator.new()
	var seed0 := int(surf_loc.get("seed", 1))
	rng.seed = hash("rocks") + seed0
	var vr := maxi(wd.village_radius + 3, 11)
	var wl := wd.water_level
	var nvar := maxi(1, int(wd.tree_variants))
	var shapes := {}    # "порода#вариант" → ConcavePolygonShape3D
	var feet := _stone_feet
	var meshes := {}    # "биом|порода#вариант" → [ArrayMesh, —, для самой дали]
	var buckets := {}
	var per_type := {}
	var body := StaticBody3D.new()
	body.name = "Rocks"
	body.collision_layer = 1 | ROCK_LAYER
	body.set_meta("climb", true)
	var total := 0
	var sbs := _surf_biomes()
	var bmap := surf_bmap
	var chance := PackedFloat64Array()   # по номеру биома; −1 — камней нет, и кубик не бросаем
	for b: SurfaceBiomeDef in sbs:
		chance.append(maxf(0.0, b.rock_chance) if not b.rocks.is_empty() else -1.0)
	for y in range(2, MAP_H - 2):
		Loading.tick()
		if _stones_root != null and await _stones_rest():
			return
		for x in range(2, MAP_W - 2):
			var b_i := mini(bmap[y * MAP_W + x], sbs.size() - 1)
			if chance[b_i] < 0.0 or rng.randf() >= chance[b_i]:
				continue
			var b := sbs[b_i]
			var rl := b.rocks
			var c := Vector2i(x, y)
			var rd: RockDef = (rl as Array)[rng.randi() % (rl as Array).size()] as RockDef
			if rd == null:
				continue
			if Vector2(c).distance_to(Vector2(village_cell)) < float(vr) or _fh(c) < wl + 0.3 or surf_props.has(c) or _prop_blocked(c) or valley.z > 0.0 and _valley_tidy(c):
				continue
			var sp := rd.space
			var ok := true
			for dy in range(-sp, sp + 1):
				for dx in range(-sp, sp + 1):
					if surf_props.has(c + Vector2i(dx, dy)):
						ok = false
			if not ok:
				continue
			var bi := mini(surf_bmap[_idx(x, y)], _surf_biomes().size() - 1)
			var rkey := rd.resource_path if rd.resource_path != "" else str(rd.get_instance_id())
			var skey := "%s#%d" % [rkey, rng.randi() % nvar]
			var mkey := "rock|%d|%s" % [bi, skey] if rd.biome_colors else "rock|" + skey
			if not meshes.has(mkey):
				meshes[mkey] = _rl_item(mkey, func() -> Array: return [_rock_mesh(rd, skey, b), null, _rock_far(rd, skey, b)], rd.title)
			if meshes[mkey][0] == null:
				continue
			if not shapes.has(skey):
				# столкновение — по самим граням камня (коробка по габаритам торчала углами: стоишь в воздухе)
				shapes[skey] = (meshes[mkey][0] as ArrayMesh).create_trimesh_shape()
				_rl_items[mkey]["shape"] = shapes[skey]
			var p := _cc(c) + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
			if not feet.has(skey):
				var fg := _rock_grid(rd, skey, _pv())
				var fr := 0.0
				var ft := _rock_foot(fg)
				for f in ft:
					fr = maxf(fr, f.length())
				feet[skey] = [ft, fg.root, fr]
			var turn := float(rng.randi() % 4) * PI * 0.5
			if castle_zone.has(c):
				_prop_spread(c, sp, "rock", "near_rock")
				continue
			if _edge_near(p, feet[skey][2]):
				_edge_skip(c, sp, "rock", "near_rock")
				continue
			p.y = _stone_y(p, feet[skey][0], feet[skey][1], turn)
			var rot := Basis(Vector3.UP, turn)
			var bkey := "%s|%d,%d" % [mkey, x / PROP_GROUP, y / PROP_GROUP]
			if not buckets.has(bkey):
				buckets[bkey] = [meshes[mkey], [], mkey]
			(buckets[bkey][1] as Array).append(Transform3D(rot, p))
			if rd.collision and shapes[skey] != null:
				var cs := CollisionShape3D.new()
				cs.shape = shapes[skey]
				cs.transform = Transform3D(rot, p)
				body.add_child(cs)
			total += 1
			_stone_at.append([rkey, bi, p])
			per_type[rd.title] = int(per_type.get(rd.title, 0)) + 1
			for dy in range(-sp, sp + 1):
				for dx in range(-sp, sp + 1):
					var nb := c + Vector2i(dx, dy)
					if not surf_props.has(nb):
						surf_props[nb] = "rock" if (dx == 0 and dy == 0) else "near_rock"
	for bkey: String in buckets:
		Loading.tick()
		var xs: Array = buckets[bkey][1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var ms: Array = buckets[bkey][0]
		mm.mesh = ms[0]
		(_rl_items[buckets[bkey][2]]["sets"][0] as Array).append(mm)
		mm.instance_count = xs.size()
		for j in xs.size():
			mm.set_instance_transform(j, xs[j])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		_far_mmi.append(mmi)
		world_root.add_child(mmi)
		var kids: Array[GeometryInstance3D] = [mmi]
		_shade_add(mmi, xs, buckets[bkey][2], kids)
		_far_add(bkey, buckets[bkey][2], ms[2] if ms[2] != null else ms[0], xs, kids)
	_far_build()
	world_root.add_child(body)   # со всеми столкновениями сразу (см. _surf_props)
	if total > 0:
		print("Камни: ", total, " ", per_type)

# ───── ДЕРЕВЬЯ (файлы пород config/trees/*.tres, биом → «Деревья») ─────
# Форму собирает TreeGen (scripts/common/tree_gen.gd) — тот же генератор, что в превью scenes/tree_preview.tscn.
# Форма одна на все биомы, цвет — порода или биом. Ставятся копиями (MultiMesh кусками по 32 м), вблизи — полные,
# дальше tree_lod_m — огрублённые (кубики вдвое крупнее).
var big_tree_cells: Array = []   # [клетка, ...] — где стоят деревья (для отладки)

func _tree_colors(t: TreeDef, b: SurfaceBiomeDef) -> Array:
	if b.get("tree_recolor") == true:
		return [b.tree_bark, b.tree_leaf, b.tree_leaf2]
	if t.biome_colors:
		return [b.tree_bark, b.tree_leaf, b.tree_leaf2]
	return [t.bark, t.leaf, t.leaf2]

var tree_foot := {}   # клетка сетки 8 м → [[центр xz, радиус кроны]] — чтобы кроны не налезали
var tree_tops := {}   # та же сетка → [[середина кроны xz, радиус кроны, радиус корней, земля, низ кроны, верх, порода]] — для камеры и дождя
var tree_top_r := 0.0  # самая широкая крона в мире
# клетка → дерево, которое в ней стоит (рубка — 12y_axe.gd): [кучка {xs, mm, far, cols}, номер в ней, space, столкновения, радиус ствола, до каких пор не подойти, верх, радиус кроны, её середина]
var tree_at := {}

func _tree_crowded(grid: Dictionary, p: Vector2, r: float) -> bool:
	var k := Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			for e: Array in grid.get(k + Vector2i(dx, dy), []):
				if p.distance_to(e[0]) < r + float(e[1]):
					return true
	return false

func _tree_mark(grid: Dictionary, p: Vector2, r: float) -> void:
	var k := Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))
	if not grid.has(k):
		grid[k] = []
	(grid[k] as Array).append([p, r])

# форма дерева: порода + номер варианта. Одна и та же при каждом вызове — по ней же меняют вид на ходу (07h_real_look.gd)
func _tree_shape(td: TreeDef, skey: String) -> TreeGen:
	var wd := _wdef()
	var r := RandomNumberGenerator.new()
	r.seed = hash("tree" + skey) + int(surf_loc.get("seed", 1))
	var tg := TreeGen.new()
	tg.build(td, r, _pv(), float(wd.tree_crown), float(wd.tree_trunk))
	return tg

# меши дерева: [ближний, дальний, для самой дали или null]
func _tree_pair(tg: TreeGen, b: SurfaceBiomeDef, far: bool) -> Array:
	var cl := _tree_colors(tg.d, b)
	if _rl_trees_on():
		return _rl_tree_pair(tg, cl, far) + [null]
	if AnimeBuild.on() and not tg.real_fronds.is_empty():   # пальмы
		return [AnimePlant.palm(tg, cl[0], cl[1], cl[2]), AnimePlant.palm(tg, cl[0], cl[1], cl[2], true) if far else null, null]
	return [tg.mesh(cl[0], cl[1], cl[2], _tree_mat(), true), tg.far().mesh(cl[0], cl[1], cl[2], _own_mat()) if far else null,
		tg.far().far().mesh(cl[0], cl[1], cl[2], _own_mat()) if far and _wdef().far_rough else null]

# как часто в клетке биома стоит дерево, какое и как повёрнуто (сказочные — 07h2_fairy.gd)
func _tree_chance(b: SurfaceBiomeDef) -> float:
	return maxf(0.0, b.tree_chance) if not b.trees.is_empty() else -1.0

func _tree_pick(b: SurfaceBiomeDef, rng: RandomNumberGenerator) -> TreeDef:
	return b.trees[rng.randi() % b.trees.size()] as TreeDef

func _tree_turn(_td: TreeDef, rng: RandomNumberGenerator) -> Basis:
	return Basis(Vector3.UP, float(rng.randi() % 4) * PI * 0.5)

var tree_crowns: StaticBody3D   # столкновения крон и корней
var tree_trunks: StaticBody3D   # столкновения стволов

func _surf_trees() -> void:
	big_tree_cells.clear()
	tree_foot.clear()
	tree_tops.clear()
	tree_at.clear()
	_edge_ghosts.clear()
	tree_top_r = 0.0
	var wd := _wdef()
	if _lk_mat == null:
		_lk_prepare()
	var rng := RandomNumberGenerator.new()
	var seed0 := int(surf_loc.get("seed", 1))
	rng.seed = hash("trees") + seed0   # не трогает gen_rng: остальной мир с тем же сидом не меняется
	var vr := maxi(wd.village_radius + 3, 11)
	var wl := wd.water_level
	var nbio := _surf_biomes().size()
	var lod_m := float(wd.get("tree_lod_m")) if wd.get("tree_lod_m") != null else 60.0
	var shapes := {}     # "порода#вариант" → TreeGen
	var meshes := {}     # "биом|порода#вариант" → [ближний меш, дальний меш]
	var cyls := {}       # "порода#вариант" → CylinderShape3D
	var buckets := {}    # "меш|кусок" → [пара мешей, Array[Transform3D]]
	var per_type := {}
	var body := StaticBody3D.new()
	body.name = "Trees"
	tree_trunks = body
	# кроны и корни — грубые цилиндры, шире самих веток: по ним ходит герой, а машина сквозь листву проезжает
	var soft := StaticBody3D.new()
	soft.name = "TreeCrowns"
	tree_crowns = soft
	var sbs := _surf_biomes()
	var bmap := surf_bmap
	var chance := PackedFloat64Array()   # по номеру биома; −1 — деревьев нет, и кубик не бросаем
	for b: SurfaceBiomeDef in sbs:
		chance.append(_tree_chance(b))
	for y in range(2, MAP_H - 2):
		Loading.tick()
		for x in range(2, MAP_W - 2):
			var b_i := mini(bmap[y * MAP_W + x], nbio - 1)
			if chance[b_i] < 0.0 or rng.randf() >= chance[b_i]:
				continue
			var b := sbs[b_i]
			var c := Vector2i(x, y)
			var td := _tree_pick(b, rng)
			if td == null:
				continue
			if Vector2(c).distance_to(Vector2(village_cell)) < float(vr) or _fh(c) < wl + 0.5 or surf_props.has(c) or _prop_blocked(c) or _fable_bare(c):
				continue
			var sp := td.space
			var ok := true
			if sp >= 4 and not _reach(c):
				continue   # великаны — только там, куда можно дойти
			var h0f := _fh(c)
			for dy in range(-sp, sp + 1):
				for dx in range(-sp, sp + 1):
					var nb := c + Vector2i(dx, dy)
					if surf_props.has(nb) or (sp >= 2 and absi(dx) <= 1 and absi(dy) <= 1 and absf(_fh(nb) - h0f) > 2.1):
						ok = false
			if not ok:
				continue
			var bi := mini(surf_bmap[_idx(x, y)], nbio - 1)
			var tkey := td.resource_path if td.resource_path != "" else str(td.get_instance_id())
			var k := rng.randi() % maxi(1, int(wd.tree_variants))
			var skey := "%s#%d" % [tkey, k]
			if not shapes.has(skey):
				var tg0 := _tree_shape(td, skey)
				tg0.measure()
				shapes[skey] = tg0
				var cyl := CylinderShape3D.new()
				cyl.radius = tg0.r0 * 1.05
				cyl.height = tg0.h0 + 0.6
				cyls[skey] = cyl
			var tg: TreeGen = shapes[skey]
			# кроны и корни соседей не налезают друг на друга (world «Деревья» → tree_crown_gap)
			var gap := float(wd.get("tree_crown_gap")) if wd.get("tree_crown_gap") != null else 1.0
			var foot := maxf(tg.crown_r, tg.root_r) * gap
			var fc := Vector2(_cc(c).x, _cc(c).z)
			if gap > 0.0 and _tree_crowded(tree_foot, fc, foot):
				continue
			var mkey := "%d|%s" % [bi, skey]
			if not meshes.has(mkey):
				meshes[mkey] = _rl_item(mkey, func() -> Array: return _tree_pair(_tree_shape(td, skey) if tg.fill.is_empty() else tg, b, lod_m > 0.0), td.title)
			var p := _cc(c) + (Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)) if sp < 2 else Vector3.ZERO)
			p.y = minf(_surf_h(p), h0f) if sp >= 2 else _surf_h(p)
			var rot := _tree_turn(td, rng)
			if castle_zone.has(c):
				_tree_mark(tree_foot, fc, foot)
				_prop_spread(c, sp, "tree", "under_tree")
				continue
			if _edge_near(p, maxf(tg.r0, tg.root_r)):
				_tree_mark(tree_foot, fc, foot)
				_edge_skip(c, sp, "tree", "under_tree")
				continue
			var bkey := "%s|%d,%d" % [mkey, x / PROP_GROUP, y / PROP_GROUP]
			if not buckets.has(bkey):
				var bx: Array = []
				buckets[bkey] = [meshes[mkey], bx, mkey, {"xs": bx, "mm": [], "far": [], "cols": _tree_colors(td, b), "td": td}]
			(buckets[bkey][1] as Array).append(Transform3D(rot, p))
			var solid: Array[CollisionShape3D] = []
			if td.collision:
				var lean: Vector3 = rot * tg.lean
				var cs := CollisionShape3D.new()
				cs.shape = cyls[skey]
				cs.position = p + Vector3(lean.x * 0.5, tg.h0 * 0.5, lean.z * 0.5)
				body.add_child(cs)
				solid.append(cs)
			if td.collision_crown and tg.crown_r > 0.6 and tg.crown_y1 > tg.crown_y0:
				if not cyls.has(skey + "#crown"):
					var cy2 := CylinderShape3D.new()
					cy2.radius = tg.crown_r * td.collision_crown_size
					cy2.height = maxf(0.5, (tg.crown_y1 - tg.crown_y0) * 0.85)
					cyls[skey + "#crown"] = cy2
				var cs2 := CollisionShape3D.new()
				cs2.shape = cyls[skey + "#crown"]
				cs2.position = p + rot * Vector3(tg.crown_c.x, 0, tg.crown_c.z) + Vector3(0, (tg.crown_y0 + tg.crown_y1) * 0.5, 0)
				soft.add_child(cs2)
				solid.append(cs2)
			if td.collision_roots and tg.root_r > tg.r0 * 1.3:
				if not cyls.has(skey + "#roots"):
					var cy3 := CylinderShape3D.new()
					cy3.radius = tg.root_r * td.collision_roots_size
					cy3.height = tg.root_h
					cyls[skey + "#roots"] = cy3
				var cs3 := CollisionShape3D.new()
				cs3.shape = cyls[skey + "#roots"]
				cs3.position = p + Vector3(0, tg.root_h * 0.5 - 0.1, 0)
				soft.add_child(cs3)
				solid.append(cs3)
			_tree_mark(tree_foot, fc, foot)
			var top := p + rot * Vector3(tg.crown_c.x, 0, tg.crown_c.z)
			var tk := Vector2i(floori(top.x / 8.0), floori(top.z / 8.0))
			if not tree_tops.has(tk):
				tree_tops[tk] = []
			(tree_tops[tk] as Array).append([Vector2(top.x, top.z), tg.crown_r, tg.root_r, p.y, p.y + tg.crown_y0, p.y + tg.crown_y1, td])
			tree_top_r = maxf(tree_top_r, maxf(tg.crown_r, tg.root_r))
			big_tree_cells.append(c)
			tree_at[c] = [buckets[bkey][3], (buckets[bkey][1] as Array).size() - 1, sp, solid, tg.r0,
				maxf(tg.r0, tg.root_r * td.collision_roots_size if td.collision_roots else 0.0), tg.crown_y1, tg.crown_r, tg.crown_c]
			per_type[td.title] = int(per_type.get(td.title, 0)) + 1
			# вокруг — свободно от других деревьев и камней (под кроной)
			for dy in range(-sp, sp + 1):
				for dx in range(-sp, sp + 1):
					var nb := c + Vector2i(dx, dy)
					if not surf_props.has(nb):
						surf_props[nb] = "tree" if (dx == 0 and dy == 0) else "under_tree"
	for bkey: String in buckets:
		Loading.tick()
		var pair: Array = buckets[bkey][0]
		var xs: Array = buckets[bkey][1]
		if pair[0] == null:
			continue
		var made: Array[GeometryInstance3D] = []
		var last: Mesh = null
		for i in 2:
			var m: ArrayMesh = pair[i]
			if i == 1 and lod_m <= 0.0:
				continue
			if m == null:
				m = pair[0]   # своя модель (real_model): издалека она же
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = m
			(_rl_items[buckets[bkey][2]]["sets"][i] as Array).append(mm)
			mm.instance_count = xs.size()
			for j in xs.size():
				mm.set_instance_transform(j, xs[j])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			_far_mmi.append(mmi)
			if lod_m > 0.0:
				# смена подробности — плавным растворением (world «Деревья» → tree_lod_fade), а не скачком
				var fade: bool = wd.get("tree_lod_fade") != false
				var mg := float(wd.get("tree_lod_margin")) if wd.get("tree_lod_margin") != null else 8.0
				if fade:
					mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				mmi.set_meta("tree_lod", i)
				if i == 0:
					mmi.visibility_range_end = lod_m
					mmi.visibility_range_end_margin = mg
				else:
					mmi.visibility_range_begin = lod_m
					mmi.visibility_range_begin_margin = mg
					if wd.get("tree_far_shadow") != true:
						mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world_root.add_child(mmi)
			made.append(mmi)
			if i == 0:
				_shade_add(mmi, xs, buckets[bkey][2], made)
			last = m
		buckets[bkey][3]["far"] = _far_add(bkey, buckets[bkey][2], pair[2] if pair[2] != null and lod_m > 0.0 else last, xs, made)
		for g: GeometryInstance3D in made:
			(buckets[bkey][3]["mm"] as Array).append((g as MultiMeshInstance3D).multimesh)
	_far_build(wd.get("tree_far_shadow") == true or lod_m <= 0.0)
	world_root.add_child(body)   # со всеми столкновениями сразу (см. _surf_props)
	world_root.add_child(soft)
	for tg: TreeGen in shapes.values():
		tg.free_grid()
	_gfx_trees()
	print("Деревья: ", big_tree_cells.size(), " ", per_type, " карта ", MAP_W, "x", MAP_H)
