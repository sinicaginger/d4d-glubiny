extends "res://scripts/dungeon/12d_skills.gd"
# ГЛУБИНЫ · подземелье · «Пульт экспериментов» (клавиша P, только при запуске из редактора)
# Окно — scripts/ui/lab_panel.gd. Здесь: значения и их применение на ходу, запись в .tres, вызов врагов, замеры боя, проба биомов.
# Настройки: game_config → «Пульт экспериментов». Цепочка файлов: … → 12c_progress → 12d_lab → 13_hud → …

const LAB_GC := "res://config/game_config.tres"
const LAB_SETS := "res://config/lab_sets/"
const LAB_STATE := "user://lab.json"
# какие группы game_config входят в набор «Бой» (их запоминают и возвращают сохранённые наборы)
const LAB_SET_GROUPS: Array[String] = ["Герой", "Движение и падения", "Сложность", "Темп и враги",
	"Бой: попадания и приёмы врагов", "Бой: уворот, серия, ошеломление", "Захват цели (Z)", "Бой: удар героя, щит, пинок"]

var lab_ui: Control = null
var lab_file := {}       # путь → {поле: значение в файле}
var lab_mt := {}         # путь → время файла
var _lab_md := {}        # путь → md5: время файла известно лишь до секунды, два сохранения подряд по нему не различить
var lab_props := {}      # путь → [{name, group, desc, type, hint, hint_string}]
var lab_cfg := {"rows": [["skeleton", 1], ["", 1], ["", 1]], "lvl": 0, "dist": 5.0, "still": false, "clear": true, "heal": true,
	"meter": true, "weapon": "Меч", "rar": 0}
var lab_m := {}          # замеры текущего боя
var _lab_lbl: Label = null
var _lab_t := 0.0
var _lab_wait := {}      # изменённый файл → через сколько применить
var _lab_ready := false
const LAB_WORLD := "res://config/world.tres"
const LAB_WATER := "res://config/water.tres"
const LAB_FIRE := "res://config/fire.tres"
const LAB_CAR := "res://config/car_big.tres"
const INK_LAB := "res://config/ink.tres"   # обводку перекрасит _ink_tick (13b3_ink.gd)
# эти файлы игра перечитывает сама, вместе с постройкой мира, или берёт только при запуске
const LAB_LATER := ["res://config/world.tres", "res://config/zones/", "res://config/surface_biomes/", "res://config/roads/", "res://config/finds/", "res://config/shelters/", "res://config/captured/",
	"res://config/oil_lakes/", "res://config/castles.tres", "res://config/castles/", "res://config/sand_city.tres", "res://config/board.tres", "res://config/snow_crown.tres", "res://config/warm_lantern.tres", "res://config/snow_giant.tres", "res://config/great_tree.tres", "res://config/chapel.tres", "res://config/cliff.tres", "res://config/ravine.tres", "res://config/coal_mine.tres", "res://config/mob_camps.tres", "res://config/high_birds.tres", "res://config/hearts.tres", "res://config/survive.tres", "res://config/dangers/", "res://config/mining.tres", "res://config/veins/", "res://config/wonders.tres", "res://config/wonders/", "res://config/loot.tres", "res://config/loot/", "res://config/villagers/", "res://config/materials/", "res://config/skyway.tres", "res://config/locations/", "res://config/biomes/", "res://config/ground.tres", "res://config/real_look.tres"]

# картинку поверхности кладут иначе (вкладка «Мир» → «Текстуры»): показать сразу, файл пока прежний
func _lab_tex(path: String, nm: String, v: Variant) -> void:
	var r: Resource
	match path:
		SG_CONFIG: r = sg_def
		RL_CONFIG: r = rl_def
		SKY_FILE: r = _sw_def()
		_: r = load(path)
	for part in nm.split("/").slice(0, -1):
		r = r.get(part) if r != null else null
	if r == null or not surface:
		return
	r.set(nm.get_file(), v)
	if path == RL_CONFIG:
		rl_kit.refresh()
	elif path == SKY_FILE:
		_sw_look()
	elif sg_on and sg_mat != null:
		_sg_textures()

# то же для неба, тумана и света биома
func _lab_sky(path: String, nm: String, v: Variant) -> void:
	var r: Resource = load(path)
	if nm.contains("/"):
		r = r.get(nm.get_slice("/", 0))
	if r == null:
		return
	r.set(nm.get_file(), v)
	if surface:
		_sky_now()

# свечение (LabGlow): окружение наверху — копия surface_env.tres, поэтому меняется она
func _lab_glow(nm: String, v: Variant) -> void:
	if _surf_env == null:
		return
	if nm == "glow_enabled":
		_surf_env.set_meta("gfx0", v)   # как настроено; сверху — галочка игрока в «Настройках»
		Gfx.environment(_surf_env, null)
	else:
		_surf_env.set(nm, v)

# вода, костры, погода, сутки и облака: ползунок двигают — видно сразу, файл пока прежний
func _lab_look(path: String, nm: String, v: Variant) -> void:
	var clouds := path == LAB_WORLD
	var r: Resource = _wdef() if clouds else load(path)
	if path == LOOK_FILE and CFG.hero_look != null:
		r = CFG.hero_look
	for part in nm.split("/").slice(0, -1):
		r = r.get(part) if r != null else null
	if r == null:
		return
	r.set(nm.get_file(), v)
	if path == LOOK_FILE or path.begins_with(HeroAnime.DIR):
		_figure_show()
		return
	if path.begins_with("res://config/worn"):
		_hero_relook()
		return
	if path == AnimeBody.CONF:
		_anime_show(nm)
		return
	if not surface or path == INK_LAB or path in ["res://config/strike_fx.tres", "res://config/damage_numbers.tres", "res://config/juicy.tres", "res://config/tracks.tres"]:
		return
	if path == LAB_CAR:   # слово на дверях и сзади: печатают — видно
		call("_veh_each", func() -> void:
			if is_instance_valid(get("car_look")) and get("car_look") is BigLook:
				(get("car_look") as BigLook)._signs())
		return
	match path:
		LAB_WATER: _water_look()
		LAB_FIRE: _fire_look()
		LAB_WORLD:
			_cloud_material()
			_cirrus_material()
			_sky_layer_set()
	if path != LAB_WATER and path != LAB_FIRE and path != SMOG_FILE:
		_sky_now()
	if nm.begins_with("rainbow"):
		_rainbow_try()   # правят радугу — показать её, даже если сейчас её нет
	_lab_rainbow()

# гладкий аниме-вид (config/anime.tres) переключили: всем, кто уже стоит в мире, — сразу
func _anime_show(nm: String) -> void:
	AnimeBody.forget()
	_mob3d_stop()       # фон дособирает по старому набору
	AnimeBeast.forget()
	SleepRig.forget()
	VrmHero.relight()
	if nm in ["look", "rim", "soft"]:
		IconVox.relight()
	AnimeRock.relight()
	if nm == "rocks":
		_rl_swap(true)
		call("_mng_restyle")
		call("_mine_restyle")
	if nm in ["things", "look"]:
		call("_things_show", nm == "things")
	if nm in ["mouth", "line", "rim", "soft", "look", "hero", "men"]:
		_figure_show()
	if nm in ["mobs", "mobs_grown", "lunatics", "look", "rim", "soft"]:
		_mob_mats.clear()
		_mob3d_forget()
		for e: Dictionary in enemies:
			_mob3d_redo(e)
	if nm in ["friends", "things", "look", "rim", "soft"]:
		call("_bird_restyle")
	if nm in ["friends", "look", "rim", "soft"]:
		BirdLook._toon = null
		CreatureLook.forget()
		for n: Node in get_tree().root.find_children("*", "Node3D", true, false):
			if n is CreatureLook:
				(n as CreatureLook).remesh()

# радугу держат в небе (rainbow_show) — без долгого проступания
func _lab_rainbow() -> void:
	if _cycle().rainbow and _cycle().rainbow_show:
		_rb_k = 1.0

# повернуть камеру к радуге. "" — вышло, иначе почему её нет
func _lab_to_rainbow() -> String:
	if lab_at != "":
		return "Это видно только в самой игре."
	if not surface:
		return "Радуга бывает только под открытым небом."
	if _is_night():
		return "Ночью радуги нет: поставь день на вкладке «Небо», «Который час»."
	var sn := _day_sun()
	if not _cycle().rainbow or sn == null:
		return "Радуга выключена галочкой."
	var away := -sn.global_transform.basis.z
	var yaw := atan2(-away.x, -away.z)
	player.rotation.y = yaw
	orb_yaw = yaw
	orb_pitch = deg_to_rad(8.0)
	return "" if _cycle().rainbow_show or _rb_k > 0.0 else "Радуга встаёт здесь. Чтобы увидеть её сейчас, отметь «держать в небе» и крути."

func _world_tick(delta: float) -> void:
	super(delta)
	if scr == "lab" and world_on and surface and not _live():
		_lab_look_tick(delta)

# пульт открыт, игра на паузе: время и враги стоят, а мир за окном перекрашивается, достраивается и меняет небо
func _lab_look_tick(delta: float) -> void:
	_surf_stream(delta)
	_dn_t -= delta
	_day_tick(0.0)
	if _wx_active() and _wx_cur != null:
		_wx_k = minf(1.0, _wx_k + delta / maxf(1.0, _wdef().weather_fade))
	_weather_tick(0.0)
	_climate_air_tick(delta)
	_stars_follow()
	_sky_follow()
	_rays_tick(delta)
	_rainbow_tick(delta if _is_night() else 0.0)   # показанная радуга не тает, пока открыт пульт
	call("_sand_tick", delta)
	_smog_tick(delta, true)   # серое небо в пульте — сразу, без долгого проступания
	if not Game.nature_only():
		call("_cr_births_tick")   # существа после правки приходят по одному

# «Записать» нажали: у систем свои сторожа файлов, они смотрят раз в секунду, а на паузе и вовсе спят. Позвать всех сразу
func _lab_wrote(paths: Array) -> void:
	_fairy_wrote(paths)
	if surface:
		# эти сравнивают время файла в секундах: две записи подряд они бы не различили
		for path: String in paths:
			if _skill_mt.has(path):
				_skill_mt[path] = -1
			if (get("_wev_md") as Dictionary).has(path):
				get("_wev_md")[path] = 0
		for f: String in ["_rope_hot", "_phys_hot", "_glow_hot", "_ur_hot_tick", "_oil_hot", "_lit_hot", "_skills_hot", "_news_hot", "_wheel_hot", "_clb_hot"]:
			call(f, 2.0)
		call("_board_hot")
		call("_veh_each", func() -> void:
			if is_instance_valid(get("car")) and get("car_look") != null:
				call("_car_hot", 2.0))
		for f: String in ["_dlv_hot", "_wev_hot", "_glade_hot", "_bird_hot", "_rhy_hot", "_castle_hot", "_fp_hot", "_sand_hot", "_wd_hot", "_mill_hot"]:
			call(f)
		for nm: String in ["_fuel_hot_t", "_side_t", "_tr_t", "_bird_t"]:   # эти работают и на паузе: в следующем кадре
			set(nm, 9.0)
		_lab_rainbow()
	Audio.set("_watch_t", 0.0)
	# остальное читают из памяти, когда понадобится: пусть там лежит новое
	for path: String in paths:
		if ResourceLoader.exists(path) and ResourceLoader.has_cached(path) and not lab_file.has(path) and not LAB_LATER.any(func(d: String) -> bool: return path.begins_with(d)):
			Game.reread(path)
	if paths.has("res://config/cave_look.tres"):
		call("_cv_hot")
	if surface and scr == "lab":
		_lab_people()

# кого стало больше или меньше, видно тоже сразу: стаи, ночные чудища, жители, существа. Время при этом не идёт
func _lab_people() -> void:
	if try_biome != null:
		return
	_packs_tick(0.0, true)
	_dawn_t = 0.0
	_night_tick(0.0)
	set("_people_t", 0.0)
	_npc_tick(0.0)
	if not Game.nature_only() and call("_crd").enabled:
		set("_cr_t", 0.0)
		if is_instance_valid(get("_cr_root")):
			call("_cr_tick", 0.0)
	set("_goal_last", "")
	_quest_hud()   # заметки «что вокруг» и список дел

func _lab_can() -> bool:
	return CFG.lab_on and OS.has_feature("editor")

# ───── значения ─────

# простые поля ресурса с подписями: подпись — комментарий ## из скрипта
const ENEMIES := "res://config/enemies/"

func _lab_list(path: String) -> Array:
	if lab_props.has(path):
		return lab_props[path]
	var r := load(path)
	var scr_path: String = (r.get_script() as Script).resource_path
	if lab_props.has(scr_path):
		lab_props[path] = lab_props[scr_path]
		return lab_props[path]
	var desc := _lab_descs(scr_path)
	var out: Array = []
	var grp := "Основное"
	for p: Dictionary in r.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_GROUP:
			grp = String(p["name"])
			continue
		if int(p["usage"]) & PROPERTY_USAGE_CATEGORY:
			grp = "Основное"
			continue
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		if not int(p["type"]) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_COLOR, TYPE_VECTOR2, TYPE_VECTOR3] and not (path.begins_with(ENEMIES) and int(p["type"]) in [TYPE_VECTOR2I, TYPE_ARRAY] and String(p["name"]) != "model_parts"):
			continue
		out.append({"name": String(p["name"]), "group": grp, "desc": String(desc.get(String(p["name"]), "")), "type": int(p["type"]),
			"hint": int(p["hint"]), "hint_string": String(p["hint_string"])})
	lab_props[scr_path] = out
	lab_props[path] = out
	return out

func _lab_descs(scr_path: String) -> Dictionary:
	var out := {}
	var base := (load(scr_path) as Script).get_base_script() if ResourceLoader.exists(scr_path) else null
	if base != null and base.resource_path != "":
		out = _lab_descs(base.resource_path)   # поля, общие с родителем: мотоцикл и большая машина — это CarDef
	var above := ""
	var re := RegEx.create_from_string("^@export.*?\\bvar (\\w+)")
	for line: String in FileAccess.get_file_as_string(scr_path).split("\n"):
		var t := line.strip_edges()
		if t.begins_with("##"):
			above += " " + t.trim_prefix("##").strip_edges()
			continue
		var m := re.search(t)
		if m == null:
			above = ""
			continue
		var i := t.find("##", m.get_end())
		var own := t.substr(i + 2).strip_edges() if i >= 0 else ""
		out[m.get_string(1)] = own if own != "" else above.strip_edges()
		above = ""
	return out

func _lab_paths() -> Array[String]:
	var out: Array[String] = [LAB_GC]
	out.append_array(Game._list_res("res://config/enemies"))
	out.append_array(Game._list_res("res://config/weapons"))
	return out

# запомнить, что в файлах (от этого считаются «изменено» и «вернуть»)
func _lab_snap(path: String) -> void:
	var r := CFG as Resource if path == LAB_GC else load(path)
	var d := {}
	for p: Dictionary in _lab_list(path):
		d[p["name"]] = r.get(p["name"])
	lab_file[path] = d
	lab_mt[path] = FileAccess.get_modified_time(path)
	_lab_md[path] = FileAccess.get_md5(path)

func _lab_res(path: String) -> Resource:
	return CFG if path == LAB_GC else load(path)

func _lab_same(a: Variant, b: Variant) -> bool:
	return is_equal_approx(float(a), float(b)) if a is float or b is float else a == b

func _lab_is_changed(path: String, prop: String) -> bool:
	return lab_file.has(path) and not _lab_same(_lab_res(path).get(prop), lab_file[path].get(prop))

# тестовые поля (бессмертие, уровень) меняются только на этот запуск — в файл не пишутся
func _lab_temp(prop: String) -> bool:
	return prop.begins_with("test_") or prop.begins_with("god_") or prop.begins_with("lab_")

func _lab_changes() -> Array:
	var out: Array = []
	for path: String in lab_file:
		for p: Dictionary in _lab_list(path):
			if not _lab_temp(p["name"]) and _lab_is_changed(path, p["name"]):
				out.append([path, p["name"]])
	return out

# поставить много значений разом: [[путь, поле, значение], …]
func _lab_put(vals: Array) -> void:
	var paths := {}
	var kinds := {}
	for v: Array in vals:
		paths[v[0]] = true
	for path: String in paths:
		var r := _lab_res(path)
		if r is EnemyDef:
			kinds[(r as EnemyDef).id] = (r as EnemyDef).to_stats()
	var base := {}
	for e: Dictionary in enemies:
		base[_lab_ekey(e)] = _lab_ebase(e)
	for v: Array in vals:
		_lab_res(v[0]).set(v[1], v[2])
	# живые враги: здоровье, урон и скорость меняются в той же пропорции
	for e: Dictionary in enemies:
		var b0: Vector3 = base.get(_lab_ekey(e), Vector3.ONE)
		var b1 := _lab_ebase(e)
		var k: String = e["kind"]
		if b0 != b1:
			var hk := b1.x / maxf(0.001, b0.x)
			e["hp"] = float(e["hp"]) * hk
			e["max_hp"] = float(e["max_hp"]) * hk
			e["dmg"] = float(e["dmg"]) * b1.y / maxf(0.001, b0.y)
			e["speed"] = float(e["speed"]) * b1.z / maxf(0.001, b0.z)
		if kinds.has(k):
			var was: Dictionary = kinds[k]
			var now: Dictionary = (Game.enemy_defs[k] as EnemyDef).to_stats()
			for f: String in now:
				if f in ["hp", "dmg", "speed", "xp", "gold", "name", "light"] or was.get(f) == now[f]:
					continue
				e[f] = now[f]
				if f == "ai" and String(e["ai"]) == "auto":
					e["ai"] = _auto_ai(k)
			if float(now.get("arm", 0.0)) != float(was.get("arm", 0.0)):
				e["arm"] = float(now.get("arm", 0.0))
	if not kinds.is_empty():
		_mob3d_forget()   # форма и цвета модели — у новых врагов сразу
		for v: Array in vals:
			var md := _lab_res(v[0])
			if md is EnemyDef and String(v[1]).begins_with("model_"):
				_lab_redo[(md as EnemyDef).id] = true
		if not _lab_redo.is_empty():      # у живых — как только ползунок или палитра остановятся
			_lab_redo_n += 1
			get_tree().create_timer(0.15, true, false, true).timeout.connect(_lab_redo_mobs.bind(_lab_redo_n))
	# то, что игра держит в своих переменных
	MOVE_SPEED = CFG.move_speed
	SPRINT_MULT = CFG.sprint_mult
	MOUSE_SENS = CFG.mouse_sensitivity
	mouse_sens = MOUSE_SENS * float(sv.get("sens", 1.0))
	BASE_HP = CFG.base_hp
	MAX_STAMINA = CFG.max_stamina
	BASE_MANA = CFG.base_mana
	STAMINA_REGEN = CFG.stamina_regen
	MANA_REGEN = CFG.mana_regen
	SPRINT_COST = CFG.sprint_cost
	stamina = minf(stamina, MAX_STAMINA)
	_weapon_sync_all()
	_recalc()

var _lab_redo := {}      # виды врагов, которым пора пересобрать модель
var _lab_redo_n := 0

func _lab_redo_mobs(n: int) -> void:
	if n != _lab_redo_n:
		return
	for e: Dictionary in enemies:
		if _lab_redo.has(e["kind"]):
			_mob3d_redo(e)
	_lab_redo.clear()

func _lab_ekey(e: Dictionary) -> int:
	return (e["node"] as Node).get_instance_id() if is_instance_valid(e["node"]) else 0

func _lab_ebase(e: Dictionary) -> Vector3:
	var d: EnemyDef = Game.enemy_defs.get(e["kind"])
	var lv := int(e.get("lvl", 1))
	return Vector3((d.hp if d != null else 1.0) * _ehp_k(lv) * CFG.enemy_hp_mult,
		(d.damage if d != null else 1.0) * _edmg_k(lv) * CFG.enemy_damage_mult,
		maxf((d.speed if d != null else 2.0) * CFG.enemy_speed_mult, CFG.move_speed * CFG.enemy_min_speed))

func _lab_reset_all() -> void:
	var v: Array = []
	for c: Array in _lab_changes():
		v.append([c[0], c[1], lab_file[c[0]][c[1]]])
	_lab_put(v)

# ───── запись в .tres: меняются только строки изменённых полей, остальной файл не трогаем ─────

func _lab_write() -> int:
	var by := {}
	for c: Array in _lab_changes():
		if not by.has(c[0]):
			by[c[0]] = []
		(by[c[0]] as Array).append(c[1])
	var n := 0
	for path: String in by:
		if _lab_patch(path, by[path]):
			n += (by[path] as Array).size()
			_lab_snap(path)
	return n

func _lab_patch(path: String, props: Array) -> bool:
	var r := _lab_res(path)
	var sc := r.get_script() as Script
	var text := FileAccess.get_file_as_string(path)
	var at := text.find("\n[resource]")
	if at < 0:
		return false
	var lines := Array(text.substr(at).split("\n"))
	var order: Array[String] = []
	for p: Dictionary in r.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_STORAGE:
			order.append(String(p["name"]))
	for prop: String in props:
		var v: Variant = r.get(prop)
		var here := -1
		for i in lines.size():
			if String(lines[i]).begins_with(prop + " = "):
				here = i
				break
		if _lab_same(v, sc.get_property_default_value(prop)):
			if here >= 0:
				lines.remove_at(here)   # значение по умолчанию Godot в файл не пишет
			continue
		var line := "%s = %s" % [prop, var_to_str(v)]
		if here >= 0:
			lines[here] = line
			continue
		# новой строке место — перед следующим по порядку полем
		var pos := -1
		for k in range(order.find(prop) + 1, order.size()):
			for i in lines.size():
				if String(lines[i]).begins_with(order[k] + " = "):
					pos = i
					break
			if pos >= 0:
				break
		if pos < 0:
			pos = lines.size()
			while pos > 0 and String(lines[pos - 1]).strip_edges() == "":
				pos -= 1
		lines.insert(pos, line)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text.substr(0, at) + "\n".join(lines))
	f.close()
	FileWatch.forget()
	return true

# ───── правка в инспекторе (config/game_config, enemies, weapons) — сразу в игру ─────

func _lab_watch() -> void:
	for path: String in lab_mt:
		var mt := FileWatch.time(path)
		var fresh := Time.get_unix_time_from_system() - mt < 3.0
		if mt != int(lab_mt[path]) or (fresh and FileWatch.md5(path) != _lab_md.get(path, "")):
			lab_mt[path] = mt
			_lab_md[path] = FileWatch.md5(path)
			_lab_wait[path] = 2   # чуть позже: сначала свои поля заберёт «внешность героя» (12b_world.gd)
	for path: String in _lab_wait.keys():
		_lab_wait[path] = int(_lab_wait[path]) - 1
		if int(_lab_wait[path]) > 0:
			continue
		_lab_wait.erase(path)
		var nr := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if nr == null:
			continue
		var vals: Array = []
		for p: Dictionary in _lab_list(path):
			var nm: String = p["name"]
			if not _lab_same(nr.get(nm), lab_file[path].get(nm)):
				lab_file[path][nm] = nr.get(nm)
				vals.append([path, nm, nr.get(nm)])
		if vals.is_empty():
			continue
		_lab_put(vals)
		_log("Обновлено из %s: %s" % [path.get_file(), ", ".join(vals.slice(0, 4).map(func(v: Array) -> String: return v[1]))], Color(0.7, 0.9, 1.0))
		if lab_ui != null and (scr == "lab" or lab_at != ""):
			lab_ui.call("refresh")

# ───── наборы: вся группа «Бой» целиком ─────

func _lab_sets() -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(LAB_SETS) if DirAccess.dir_exists_absolute(LAB_SETS) else PackedStringArray():
		if f.ends_with(".json"):
			out.append(f.trim_suffix(".json"))
	return out

func _lab_set_save(nm: String) -> bool:
	nm = nm.strip_edges().validate_filename()
	if nm == "":
		return false
	DirAccess.make_dir_recursive_absolute(LAB_SETS)
	var d := {LAB_GC: {}}
	for p: Dictionary in _lab_list(LAB_GC):
		if String(p["group"]) in LAB_SET_GROUPS:
			d[LAB_GC][p["name"]] = var_to_str(CFG.get(p["name"]))
	# враги и оружие — только то, что отличается от файлов
	for c: Array in _lab_changes():
		if c[0] == LAB_GC:
			continue
		if not d.has(c[0]):
			d[c[0]] = {}
		d[c[0]][c[1]] = var_to_str(_lab_res(c[0]).get(c[1]))
	var f := FileAccess.open(LAB_SETS + nm + ".json", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	return true

func _lab_set_load(nm: String) -> bool:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAB_SETS + nm + ".json"))
	if not d is Dictionary:
		return false
	# враги и оружие — сначала как в файлах, потом отличия из набора
	var v: Array = []
	for c: Array in _lab_changes():
		if c[0] != LAB_GC:
			v.append([c[0], c[1], lab_file[c[0]][c[1]]])
	for path: String in d:
		if not lab_file.has(path):
			continue
		var known := _lab_list(path).map(func(p: Dictionary) -> String: return p["name"])
		for prop: String in d[path]:
			if prop in known:
				v.append([path, prop, str_to_var(d[path][prop])])
	_lab_put(v)
	return true

func _lab_set_delete(nm: String) -> void:
	DirAccess.remove_absolute(LAB_SETS + nm + ".json")

# ───── окно и клавиши ─────

func _lab_key(k: Key) -> bool:
	if not _lab_can():
		return false
	if scr == "lab":
		var fo := get_viewport().gui_get_focus_owner()
		var typing := fo is LineEdit or fo is TextEdit
		if k == KEY_ESCAPE or (not typing and k == OS.find_keycode_from_string(CFG.lab_key)):
			_lab_state_save()
			_set_scr("play")
			return true
		return false
	if scr == "create":
		var nf := get_viewport().gui_get_focus_owner()
		if lab_at != "" and k == KEY_ESCAPE:
			_lab_close()
		elif k == OS.find_keycode_from_string(CFG.lab_key) and not (nf is LineEdit or nf is TextEdit):   # печатают имя — буквы ему
			if lab_at != "":
				_lab_close()
			else:
				_lab_open("create")
		else:
			return false
		return true
	if scr != "play":
		return false
	if k == OS.find_keycode_from_string(CFG.lab_key):
		_lab_open()
		return true
	if k == OS.find_keycode_from_string(CFG.lab_repeat_key):
		_lab_fight()
		return true
	return false

# at: "" — в игре, "create" — поверх окна создания героя, "menu" — поверх главного меню: host — его слой (main_menu.gd).
# Поверх окон игра своего состояния не меняет: кнопки, облёт камеры и герой живут как жили
var lab_at := ""
func _lab_open(at := "", host: Node = null) -> void:
	_lab_init()
	if host == null:
		host = create_ui.get_parent() if at == "create" else hud_layer      # окно создания — на своём слое, выше
	if lab_ui != null and lab_ui.get_parent() != host:
		_lab_drop()
	if lab_ui == null:
		lab_ui = (load("res://scripts/ui/lab_panel.gd") as GDScript).new()
		lab_ui.set("g", self)
		lab_ui.set_meta("look", "off")   # пульт всегда прежний: читается при любых цветах из ui_look.tres
		host.add_child(lab_ui)
	host.move_child(lab_ui, -1)
	lab_at = at
	if at == "":
		_set_scr("lab")
	else:
		lab_ui.show()
	if at == "create":
		_lab_create_room(true)
		if not create_ui.has_meta("lab"):
			create_ui.set_meta("lab", true)
			create_ui.changed.connect(func(_l: Dictionary) -> void:
				if lab_at == "create":
					lab_ui.call("race_changed"))
	lab_ui.call("stand", at)

func _lab_close() -> void:
	if lab_at == "create":
		_lab_create_room(false)
	lab_at = ""
	if lab_ui != null:
		lab_ui.hide()
	_lab_state_save()

# окно пульта насовсем: меню закрывается или мир переезжает. Несохранённое ждёт в Game.lab_keep
func _lab_drop() -> void:
	if lab_at != "":
		_lab_close()
	if lab_ui != null:
		lab_ui.get_parent().remove_child(lab_ui)
		lab_ui.queue_free()
		lab_ui = null

var _lab_over_t := 0.0
func _lab_over_tick(delta: float) -> void:
	if lab_at == "":
		return
	_lab_over_t -= delta
	if _lab_over_t <= 0.0:
		_lab_over_t = 0.3
		_lab_watch()

# «Сохранить» поверх меню или создания: что можно — сразу, постройку мира возьмёт следующий мир. false — всё уже действует
func _lab_wrote_over(paths: Array) -> bool:
	var late := false
	for path: String in paths:
		if lab_file.has(path) or not ResourceLoader.exists(path):
			continue   # за этими следит _lab_watch
		if LAB_LATER.any(func(d: String) -> bool: return path.begins_with(d)):
			Game.lab_late[path] = true
			late = true
		elif ResourceLoader.has_cached(path):
			Game.reread(path)
	return late

# пульт закрывает правую треть: название и нижние кнопки окна — посередине того, что осталось
var _lab_cam := 0.0
func _lab_side() -> float:
	return ((create_ui.get_node("%Box") as Control).get_rect().end.x + lab_ui.offset_left) * 0.5

func _lab_create_room(on: bool) -> void:
	if create_ui == null:
		return   # героя создали: окна уже нет
	for nm: String in ["Title", "Bottom"]:
		var c := create_ui.get_node_or_null(nm) as Control
		if c == null:
			continue
		var was: float = c.get_meta("lab_x", 0.0)
		var x := _lab_side() if on else 0.0
		c.offset_left += x - was
		c.offset_right += x - was
		c.set_meta("lab_x", x)

# и герой там же: сдвигается картинка, а не камера
func _lab_create_cam(dist: float, dt: float) -> void:
	var to := -_lab_side() / maxf(1.0, create_ui.size.y) if lab_at == "create" else 0.0
	_lab_cam = lerpf(_lab_cam, to, 1.0 - exp(-10.0 * dt))
	cam.h_offset = _lab_cam * 2.0 * dist * tan(deg_to_rad(cam.fov) * 0.5)

var _lab_times := 0   # сколько раз открывали пульт: после него готовые окна собираются заново

func _lab_shown(on: bool) -> void:
	_lab_times += int(on)
	if not on and lab_at != "":
		_lab_close()
	if _try_lbl != null:
		_try_lbl.visible = try_biome != null and not on
	if lab_ui != null:
		lab_ui.visible = on

func _lab_init() -> void:
	if _lab_ready:
		return
	_lab_ready = true
	for path in _lab_paths():
		_lab_snap(path)
	# крутили в меню и не сохранили: значение уже действует, но в файле его нет
	for c: Array in Game.lab_unsaved:
		var fr := ResourceLoader.load(c[0], "", ResourceLoader.CACHE_MODE_IGNORE)
		if fr != null and lab_file.has(c[0]):
			lab_file[c[0]][c[1]] = fr.get(c[1])
	Game.lab_unsaved = []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAB_STATE)) if FileAccess.file_exists(LAB_STATE) else null
	if d is Dictionary:
		for k: String in d:
			if lab_cfg.has(k) and typeof(d[k]) == typeof(lab_cfg[k]) or (lab_cfg.get(k) is int and d[k] is float):
				lab_cfg[k] = d[k]

func _lab_state_save() -> void:
	var f := FileAccess.open(LAB_STATE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(lab_cfg))

func _lab_tick(delta: float) -> void:
	if not _lab_can():
		return
	if lab_speed != 1.0 and hitstop_until == 0 and scr != "dead" and scr != "end":
		Engine.time_scale = float(call("_time_base"))
	_lab_t -= delta / maxf(0.05, Engine.time_scale)
	if _lab_t > 0.0:
		return
	_lab_t = 0.3
	_lab_init()
	_lab_watch()
	_lab_meter()

# ───── враги по заказу ─────

func _lab_clear(all: bool) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var n: Variant = e["node"]
		if not is_instance_valid(n):
			continue
		var near := (n as Node3D).global_position.distance_to(player.global_position) < 45.0
		if e.has("lab") or (all and near and not e.has("fboss") and not e.has("gboss") and not bool(e.get("key", false)) and String(e["kind"]) != "boss"):
			if is_same(e, lock_e):
				_lock_clear()
			if is_same(e, focus_enemy):
				focus_enemy = {}
			enemies.remove_at(i)
			(n as Node3D).queue_free()

# тот же бой ещё раз: прежних убрать, поставить новых перед героем, здоровье и силы — полные
func _lab_fight() -> void:
	_lab_init()
	_lab_clear(bool(lab_cfg["clear"]))
	if bool(lab_cfg["heal"]):
		player_hp = max_hp
		stamina = MAX_STAMINA
		mana = max_mana
		timed.clear()
		_recalc()
	lab_m = {}
	var lv := int(lab_cfg["lvl"])
	if lv <= 0:
		lv = _might()
	var n := 0
	var mid := Vector3.ZERO
	for row: Array in lab_cfg["rows"]:
		var kind := String(row[0])
		if kind == "" or not Game.enemy_defs.has(kind):
			continue
		for k in int(row[1]):
			var at := _lab_spot(n)
			var e := _spawn_enemy(at, kind, lv)
			mid += at - player.global_position
			e["lab"] = true
			e["xp"] = 0
			e["gold"] = 0
			if bool(lab_cfg["still"]):
				e["lab_dummy"] = true
			else:
				e["aggro"] = true
			n += 1
	if n == 0:
		_log("Пульт (%s): выбери врага на вкладке «Арена»" % CFG.lab_key, Color(1.0, 0.8, 0.6))
		return
	# прямо перед героем могло не хватить места (дом, склон) — повернуться к тем, кто появился
	mid.y = 0.0
	if mid.length() > 0.5 and _look_flat().angle_to(mid) > 0.3:
		player.rotation.y = atan2(-mid.x, -mid.z)
		orb_yaw = player.rotation.y
	lab_m = {"t0": _t, "n": n, "left": n, "hits": 0, "dmg": 0.0, "taken": 0.0, "taken_n": 0, "parry": 0, "dodge": 0, "first": -1.0, "end": -1.0}

func _lab_spot(n: int) -> Vector3:
	var pp := player.global_position
	var fwd := _look_flat()
	if bool(call("_orbit_on")):
		fwd = Vector3(-sin(orb_yaw), 0.0, -cos(orb_yaw))
	var side := (1.0 if n % 2 == 1 else -1.0) * float((n + 1) / 2)
	for k in 40:
		# ряд перед героем; занято или стена — ближайшее свободное место вокруг
		var a := side * 0.35 + (randf_range(-0.2, 0.2) * float(k) if k > 0 else 0.0)
		var d := float(lab_cfg["dist"]) + randf_range(-0.1, 0.1) * float(k)
		var p := pp + fwd.rotated(Vector3.UP, -a) * maxf(1.5, d)
		var c := _cell_of(p)
		if _inb(c.x, c.y) and _walk(c) and not surf_props.has(c) and absf(_fh(c) - (pp.y - 0.9)) < (0.8 if k < 25 else 2.5):
			return p
	return pp + fwd * 2.0

# ───── оружие на пробу: ложится в выбранную ячейку, своё вернётся (и в сохранение идёт своё) ─────

func _lab_weapon() -> void:
	var keep: Dictionary = inv[hot_sel]
	if keep.has("lab_prev"):
		keep = keep["lab_prev"]
	var fl := floor_level
	floor_level = maxi(1, _might())
	var it := _make_weapon(clampi(int(lab_cfg["rar"]), 0, 3), String(lab_cfg["weapon"]), true)
	floor_level = fl
	it["keep"] = true
	it["noammo"] = true
	it["lab_prev"] = keep
	inv[hot_sel] = it
	_recalc()
	_say("В руке на пробу: " + _iname(it), 1.5)

func _lab_weapon_back() -> void:
	for i in inv.size():
		if inv[i].has("lab_prev"):
			inv[i] = inv[i]["lab_prev"]
	_recalc()

func _lab_own_inv() -> Array:
	var out: Array = []
	for it: Dictionary in inv:
		out.append(it["lab_prev"] if it.has("lab_prev") else it)
	return out

# герой уровня N прямо здесь (тестовый режим: настоящий герой с этого момента не сохраняется)
func _lab_level(n: int) -> void:
	_lab_weapon_back()
	CFG.test_on = true
	CFG.test_level = n
	_test_done = true
	var mv := CFG.test_move
	var st := CFG.test_story
	CFG.test_move = false
	CFG.test_story = false
	_test_jump()
	CFG.test_move = mv
	CFG.test_story = st

# ───── замеры ─────

func _lab_note(what: String, e: Dictionary, v := 0.0) -> void:
	if lab_m.is_empty() or float(lab_m["end"]) >= 0.0:
		return
	match what:
		"hit":
			if not e.has("lab"):
				return
			if float(lab_m["first"]) < 0.0:
				lab_m["first"] = _t
			lab_m["hits"] = int(lab_m["hits"]) + 1
			lab_m["dmg"] = float(lab_m["dmg"]) + v
			lab_m["last"] = _t
		"hurt":
			lab_m["taken"] = float(lab_m["taken"]) + v
			lab_m["taken_n"] = int(lab_m["taken_n"]) + 1
		"parry", "dodge":
			lab_m[what] = int(lab_m[what]) + 1
		"kill":
			if e.has("lab") and not e.has("small") and not e.has("minion"):
				lab_m["left"] = int(lab_m["left"]) - 1
				if int(lab_m["left"]) <= 0:
					lab_m["end"] = _t
					_log(_lab_text(), Color(0.8, 0.95, 1.0))

func _lab_text() -> String:
	var t1 := float(lab_m["end"]) if float(lab_m["end"]) >= 0.0 else _t
	var tf := t1 - float(lab_m["first"]) if float(lab_m["first"]) >= 0.0 else 0.0
	var s := "Бой: %.1f с · врагов %d из %d\n" % [t1 - float(lab_m["t0"]), int(lab_m["left"]), int(lab_m["n"])]
	if float(lab_m["end"]) >= 0.0:
		s = "Бой окончен за %.1f с (%s — ещё раз)\n" % [t1 - float(lab_m["t0"]), CFG.lab_repeat_key]
	s += "Твои удары: %d · урон %d" % [int(lab_m["hits"]), int(round(float(lab_m["dmg"])))]
	if tf > 0.5:
		s += " · %.1f в секунду" % (float(lab_m["dmg"]) / tf)
	s += "\nПо тебе: %d · урон %d (%d%% HP)" % [int(lab_m["taken_n"]), int(round(float(lab_m["taken"]))), int(round(float(lab_m["taken"]) / max_hp * 100.0))]
	s += "\nПарирований %d · идеальных уворотов %d" % [int(lab_m["parry"]), int(lab_m["dodge"])]
	return s

func _lab_meter() -> void:
	var on := bool(lab_cfg["meter"]) and not lab_m.is_empty() and scr == "play"
	if _lab_lbl == null:
		if not on:
			return
		_lab_lbl = Label.new()
		_lab_lbl.position = Vector2(20, 135)   # под полосками героя
		_lab_lbl.add_theme_font_size_override("font_size", Game.ui_px(15))
		_lab_lbl.add_theme_constant_override("outline_size", 6)
		_lab_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		_lab_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_layer.add_child(_lab_lbl)
	_lab_lbl.visible = on
	if on:
		_lab_lbl.text = _lab_text()

# ───── БИОМЫ: перейти и попробовать (окно — P → «Мир» → «Биомы») ─────
# «Попробовать» — вместо мира строится маленькая полянка, где есть только этот биом: рельеф, деревья, климат, враги.
# Правки биома видны на ней за пару секунд. Герой не сохраняется, при возврате он такой же и там же, где был.

const TRY_KEEP: Array[String] = ["level", "xp", "grown", "stat_pts", "skill_pts", "stats", "skills", "inv", "equip", "relics", "player_hp", "need_warm", "need_cool", "need_rest",
	"kills", "torches", "placed_lights", "placed_ropes", "poi_done", "surf_found", "surf_seen", "quests", "story_i", "story_n", "cargo", "cargo_more", "guard_won", "cargo_ground", "route_pts", "cave_from", "mount_cell", "hot_secs", "cr_book", "cr_team", "beast_met", "beast_kills", "wonders", "wd_sleep", "wd_back"]
var _try_was := {}
var _try_lbl: Label = null

# полянка вместо мира: без гор, что не относятся к биому, и без уровней по расстоянию
func _try_world(w: WorldDef) -> WorldDef:
	if try_biome == null:
		return w
	w = w.duplicate() as WorldDef
	w.size_cells = CFG.lab_try_size
	w.hill_village = false
	w.wild_start = false
	w.fog_of_war = false
	w.sky_islands = 0
	return w

# на полянке нет ничего своего мира: ни дорог и хайвея, ни мест, ни машин
func _try_clear() -> void:
	for k: String in STAGE_VARS["roads"]:
		var v: Variant = get(k)
		if not STAGE_VARS["land"].has(k) and (v is Dictionary or typeof(v) >= TYPE_ARRAY):
			v = v.duplicate()
			v.clear()
			set(k, v)
	surf_road.resize(MAP_W * MAP_H)
	for k: String in ["captured_places", "castles", "sand_city", "snow_crown", "_ice_all", "oil_lakes", "nomob_cells", "finds", "_find_mats", "stations", "shelters", "_posts", "_legs", "cargo_ground", "route_pts"]:
		get(k).clear()
	for k: String in ["_giant", "_giant_kid"]:
		if is_instance_valid(get(k)):
			(get(k) as Node).queue_free()
		set(k, null)
	set("_dlv_beam", null)
	set("_dlv_node", null)
	set("_dlv_node_id", "")
	call("_cap_blight")
	set("_oil_gpu", "-")
	call("_oil_to_gpu", {})
	call("_veh_each", Callable(self, "_car_spawn"))

# почему сейчас нельзя ("" — можно)
func _try_no() -> String:
	if lab_at != "":
		return "Биомы смотрят из самой игры: зайди в мир и открой пульт там."
	if not surface:
		return "Сначала выйди из пещеры."
	return "Сначала слезь: пешком." if driving or riding else ""

func _try_start(b: SurfaceBiomeDef) -> void:
	if try_biome == null:
		_hero_save()
		_try_was = {"pos": player.global_position, "ry": player.rotation.y, "oy": orb_yaw, "gold": sv.get("gold", 0),
			"stages": _stages, "stage_key": _stage_key, "files": [_hot_mt.get("w", ""), _hot_mt.get("zt", {})]}
		for k in TRY_KEEP:
			var v: Variant = get(k)
			_try_was[k] = v.duplicate(true) if v is Array or v is Dictionary else _stage_copy(v)
	try_biome = b
	cave_from = Vector2i(-1, -1)
	_zone_cache = []
	_cur_land = -1
	_surf_hot(0.0, true)
	_go_cell(_biome_spot(b))
	_title("Проба: %s" % b.title, 3.0)
	_try_label()

func _try_end() -> void:
	if try_biome == null:
		return
	try_biome = null
	_zone_cache = []
	_cur_land = -1
	for k in TRY_KEEP:
		set(k, _try_was[k])
	sv["gold"] = _try_was["gold"]
	_recalc()
	if _try_was["files"] == [_hot_mtime("res://config/world.tres", true), _hot_dir_mtimes(true)]:
		# настройки те же — рельеф и дороги своего мира уже посчитаны
		Game.world = Game.apply_world_opts(load("res://config/world.tres") as WorldDef)
		_sb_cache = []
		_stages = _try_was["stages"]
		_stage_key = _try_was["stage_key"]
		_surf_look_reset()
		_build_floor()
	else:
		_surf_hot(0.0, true)
		hot_secs = maxf(hot_secs, _try_was["hot_secs"])
	var p: Vector3 = _try_was["pos"]
	_put_hero(p.x, p.z)
	player.rotation.y = _try_was["ry"]
	orb_yaw = _try_was["oy"]
	_try_was = {}
	_try_label()
	_quest_hud()

# погибла на пробе: просто встать снова
func _try_death() -> bool:
	if try_biome == null:
		return false
	timed.clear()
	_recalc()
	player_hp = max_hp
	need_warm = 100.0
	need_cool = 100.0
	_go_cell(_biome_spot(try_biome))
	_set_scr("play")
	return true

func _try_label() -> void:
	if _try_lbl == null:
		_try_lbl = Label.new()
		_try_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_try_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_try_lbl.position.y = 14
		_try_lbl.add_theme_font_size_override("font_size", Game.ui_px(16))
		_try_lbl.add_theme_constant_override("outline_size", 6)
		_try_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		_try_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_layer.add_child(_try_lbl)
	_try_lbl.visible = try_biome != null
	if try_biome != null:
		_try_lbl.text = "Проба биома «%s». %s — настройки и возврат в свой мир" % [try_biome.title, CFG.lab_key]

# где в мире посмотреть на биом: сухое место, вокруг которого его больше всего; из равных — ближе к герою
func _biome_spot(b: SurfaceBiomeDef) -> Vector2i:
	var bi := _surf_biomes().find(b)
	if bi < 0:
		return Vector2i(-1, -1)
	var pc := _cell_of(player.global_position)
	var best := Vector2i(-1, -1)
	var best_s := -INF
	var st := maxi(2, MAP_W / 100)
	for y in range(6, MAP_H - 6, st):
		for x in range(6, MAP_W - 6, st):
			var c := Vector2i(x, y)
			var i := _idx(x, y)
			if surf_bmap[i] != bi or pool_map[i] == 1 or not _walk(c) or surf_props.has(c) or not _reach(c):
				continue
			var s := -Vector2(c - pc).length() / float(MAP_W) * 4.0
			for r: int in [4, 10, 20]:
				for o: Vector2i in [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r)]:
					var q := c + o
					if q.x >= 0 and q.y >= 0 and q.x < MAP_W and q.y < MAP_H and surf_bmap[_idx(q.x, q.y)] == bi:
						s += 1.0
			if s > best_s:
				best_s = s
				best = c
	return best

func _go_cell(c: Vector2i) -> void:
	if c.x >= 0:
		var p := _cc(c)
		_put_hero(p.x, p.z)

func _put_hero(x: float, z: float) -> void:
	player.global_position = Vector3(x, _surf_raw(x, z) + 1.0, z)
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = player.global_position.y
	_surf_recheck()
	_packs_tick(0.0, true)
