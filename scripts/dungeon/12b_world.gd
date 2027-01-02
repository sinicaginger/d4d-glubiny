extends "res://scripts/dungeon/12_run.gd"
# ГЛУБИНЫ · НАДМИР: ход игры наверху — постоянный герой, таверна, задания, спуск в пещеры и возврат
# Поверхность строит 07f_surface.gd, настройки — res://config/world.tres.
# Цепочка файлов: 01_data → … → 12_run → 12b_world → 13_hud → … → dungeon.gd.

var tavern_ui: Control
var quest_ui: Control
var quest_log: Array = []       # выполненные задания: [{title, reward, giver}], новые сверху
var _quest_tab := 0
var _quest_at_board := false    # окно открыто у доски / в таверне — можно брать и сдавать
var _quest_npc := ""             # окно открыто у жителя (id): его задания на первой вкладке, сдать — ему
var _board_view: Array = []      # задания первой вкладки по порядку строк
var _tavern_actions: Array = []   # что делает кнопка каждой строки окна таверны
var _autosave_t := 0.0

func _world_loc() -> Dictionary:
	var first := String(Game.biomes.keys()[0]) if not Game.biomes.is_empty() else "crypt"
	return {"id": "surface", "name": "", "surface": true, "biome": first, "floors": 1, "tier": 0, "levels": []}

func _is_surface_loc() -> bool:
	return bool(loc.get("surface", false))

# ───── ГЕРОЙ (у каждого класса свой, хранится в сохранении) ─────

func _hero_id() -> String:
	return Game.hero_id

func _cls_id() -> String:
	return String((CLASSES[cls]["def"] as HeroClassDef).id)

# только простые значения: сохранение не умеет ресурсы и узлы
func _plain(v: Variant) -> Variant:
	if v is Dictionary:
		var d := {}
		for k in (v as Dictionary).keys():
			var x: Variant = (v as Dictionary)[k]
			if x is Object:
				continue
			d[k] = _plain(x)
		return d
	if v is Array:
		var a := []
		for x: Variant in (v as Array):
			a.append(null if x is Object else _plain(x))
		return a
	return v

var _umb_given := false
var _bow_given := false
var _pet_given := false
var hero_look_d := {}        # внешность героя: изменения поверх config/hero_look.tres (окно создания героя)
var hero_name := ""
var _need_create := false    # новый герой: после постройки мира открыть создание героя
var create_ui: Control = null
var _create_orbit := 0.0   # сколько камера уже облетела героя в окне создания
var _create_idle := 0.0    # пауза облёта после поворота мышью
var _create_yaw := 0.0
var _create_near := 0.0    # 1 — камера у лица (разделы «Лицо» и «Волосы»)
var _create_want := 0.0    # куда камера едет сейчас: 0 — весь герой, 1 — лицо
var _create_turn := 0.0    # на сколько герою повернуться, пока камера подъезжает к лицу
var _create_face := 0.0    # высота лица, сглаженная: от дыхания героя камера не качается
var _create_full := 0.0    # 1 — герой крупно и целиком (раздел «Одежда»)
var _create_tp := false
var _create_lamp: OmniLight3D = null

func _hero_save() -> void:
	if not world_on or Game.menu_bg or Game.create_backdrop or Game.hero_only or Game.hero_id == "" or try_biome != null:   # мир-фон, проба биома и ещё не созданный герой не сохраняются
		return
	if CFG.test_on and not CFG.test_save:   # тестовый режим: настоящий герой не портится
		return
	if not (sv.get("heroes") is Dictionary):
		sv["heroes"] = {}
	var h := {
		"level": level, "xp": xp, "hp": player_hp, "inv": _plain(call("_lab_own_inv")), "equip": _plain(equip),
		"relics": relics.duplicate(), "quests": _plain(quests), "board": _plain(quest_board), "quest_log": _plain(quest_log),
		"seed": int(surf_loc.get("seed", 1)), "potions": _plain(potion_map), "known": _plain(identified),
		"pois": poi_done.duplicate(), "found": surf_found.duplicate(), "bless": surf_bless.duplicate(),
		"seen": Marshalls.raw_to_base64(surf_seen.compress(FileAccess.COMPRESSION_DEFLATE)) if surf_seen.size() > 0 else "",
		"seen_n": surf_seen.size(), "time": day_time, "torches": torches, "placed": placed_lights.duplicate(true), "placed_ropes": (get("placed_ropes") as Array).duplicate(true), "ropes_given": get("_rope_given"), "umb": _umb_given, "bow_given": _bow_given, "pet_given": _pet_given,
		"look": hero_look_d.duplicate(), "name": hero_name, "story": story_i, "story_n": story_n, "story_id": _story_id(), "story_v": _story_added(), "story_m": _story_moves(), "stories": _story_save(),
		"warm": need_warm, "cool": need_cool, "rest": need_rest, "cls": _cls_id()}
	_prog_save(h)
	_night_save(h)
	# герой (уровень, вещи, умения, внешность) — в общий список героев; задания, карта, места — в этот мир
	var g := {}
	var w := {}
	for k: String in h.keys():
		if k in Game.HERO_KEYS:
			g[k] = h[k]
		else:
			w[k] = h[k]
	Game.hero_put(_hero_id(), g)
	(sv["heroes"] as Dictionary)[_hero_id()] = w
	_save()

# после _new_run (класс, стартовые вещи): если герой этого класса уже есть — возвращаем его уровень, вещи, реликвии
func _hero_load() -> void:
	var hs: Dictionary = sv.get("heroes", {}) if sv.get("heroes") is Dictionary else {}
	var g := Game.hero_get(_hero_id())                  # сам герой (общий для всех миров)
	var hw: Dictionary = hs.get(_hero_id(), {}) if _hero_id() != "" else {}   # он в этом мире
	var wd := _wdef()
	var seed := wd.world_seed
	hero_look_d = (g.get("look", {}) as Dictionary).duplicate() if g.get("look") is Dictionary else {}
	hero_name = String(g.get("name", ""))
	_need_create = g.is_empty() and CFG.char_create
	if g.is_empty() and not CFG.char_create and not Game.hero_only:
		# окно создания выключено: героя заводим сразу, имя — по классу
		Game.hero_id = Game.new_hero_id()
		hero_name = _hero_title()
		var w0: Dictionary = sv.get("world", {})
		w0["hero"] = Game.hero_id
	var h := hw.duplicate()
	h.merge(g, true)
	var full := g.has("inv")   # только что созданный герой (имя, класс, внешность) — вещи стартовые, от класса
	wild_now = hw.is_empty()   # старт в поле — только в первый раз (world «Начало игры»)
	if hw.is_empty():
		# в этом мире герой впервые: карта, задания и места — с нуля; уровень и вещи — свои
		if full:
			_hero_load_self(g)
		else:
			_prog_load({"spts": 0, "kpts": 0})
		if seed == 0:
			seed = randi() % 1000000 + 1
		surf_loc["seed"] = seed
		poi_done.clear()
		surf_found.clear()
		surf_bless.clear()
		surf_seen = PackedByteArray()
		day_time = wd.start_time
		torches = wd.torches_start
		placed_lights.clear()
		_night_load({})
		set("placed_ropes", [])
		quests.clear()
		quest_board.clear()
		quest_log.clear()
		if full:
			_hero_load_end(g)
		return
	surf_loc["seed"] = seed if seed != 0 else int(h.get("seed", 1))
	if full:
		_hero_load_self(g)
	poi_done = (h.get("pois", []) as Array).duplicate()
	surf_found = (h.get("found", []) as Array).duplicate()
	surf_bless = (h.get("bless", {}) as Dictionary).duplicate()
	for k: String in surf_bless.keys():
		S[k] = float(S.get(k, 0.0)) + float(surf_bless[k])
	day_time = float(h.get("time", wd.start_time))
	torches = int(h.get("torches", wd.torches_start))
	placed_lights = (h.get("placed", []) as Array).duplicate(true)
	_night_load(h)
	set("placed_ropes", (h.get("placed_ropes", []) as Array).duplicate(true))
	surf_seen = PackedByteArray()
	var sn := int(h.get("seen_n", 0))
	if sn > 0 and String(h.get("seen", "")) != "":
		surf_seen = Marshalls.base64_to_raw(String(h["seen"])).decompress(sn, FileAccess.COMPRESSION_DEFLATE)
	quests = (h.get("quests", []) as Array).duplicate(true)
	quest_board = (h.get("board", []) as Array).duplicate(true)
	quest_log = (h.get("quest_log", []) as Array).duplicate(true)
	_story_load(h)
	if full:
		_hero_load_end(g)

# сам герой: уровень, вещи, умения — то, что он носит из мира в мир
func _hero_load_self(h: Dictionary) -> void:
	level = int(h.get("level", 1))
	_prog_load(h)
	xp = int(h.get("xp", 0))
	var si: Array = (h.get("inv", []) as Array).duplicate()
	if si.size() == 24:   # старые сохранения: хотбар был на 6 ячеек — рюкзак сдвигается на 4
		for k in 4:
			si.insert(6, {})
	for i in INV_SIZE:
		inv[i] = (si[i] as Dictionary).duplicate(true) if i < si.size() and si[i] is Dictionary else {}
	_weapon_sync_all()   # числа оружия поменялись в config/weapons — у найденного тоже
	equip = (h.get("equip", {}) as Dictionary).duplicate(true)
	if equip.has("shield"):
		_shield_look(equip["shield"])
	if h.get("potions") is Dictionary and not (h["potions"] as Dictionary).is_empty():
		potion_map = (h["potions"] as Dictionary).duplicate()
	if h.get("known") is Dictionary:
		identified = (h["known"] as Dictionary).duplicate()
	relics.clear()
	for rid: String in h.get("relics", []):
		if RELICS.has(rid):
			_apply_relic(rid)
	_umb_given = bool(h.get("umb", false))
	_bow_given = bool(h.get("bow_given", false))
	set("_rope_given", bool(h.get("ropes_given", false)))
	_pet_given = bool(h.get("pet_given", false))
	need_warm = float(h.get("warm", 100.0))
	need_cool = float(h.get("cool", 100.0))
	need_rest = float(h.get("rest", 100.0))

func _hero_load_end(g: Dictionary) -> void:
	_recalc()
	player_hp = clampf(float(g.get("hp", max_hp)), 1.0, max_hp)
	mana = max_mana

# классы выключены: лук есть у всех. Герою, созданному раньше (мечом, посохом), — один раз, со стрелами
func _bow_give() -> void:
	if Game.classes_on() or _bow_given:
		return
	for it: Dictionary in inv:
		if String(it.get("type", "")) == "bow" and not it.has("noammo"):
			_bow_given = true
			return
	for wn: String in Game.hero_def(cls).start_weapons:
		var w := _make_weapon(0, wn, true)
		if String(w.get("type", "")) != "bow":
			continue
		if not _add_to_inv(w):
			return   # рюкзак полон — в другой раз
		_bow_given = true
		var n := CFG.start_arrows - _arrow_count()
		if n > 0:
			_add_to_inv(_make_arrows(n))
		_log("Теперь с тобой лук и стрелы. Левая кнопка натягивает, отпущенная стреляет", Color(1.0, 0.85, 0.6))
		return

# ───── НАЧАЛО: из _new_run, когда локация — надмир ─────

func _world_begin() -> void:
	world_on = true
	surf_loc = loc.duplicate(true)
	cave_from = Vector2i(-1, -1)
	floor_level = 1
	last_floor = 1
	_hero_load()
	# зонтик: новому герою и один раз — уже созданному (game_config start_umbrella)
	if CFG.umbrella and CFG.start_umbrella and not _umb_given:
		var has_u := false
		for it: Dictionary in inv:
			if not it.is_empty() and String(it["slot"]) == "umbrella":
				has_u = true
		if not has_u and _add_to_inv(_make_umbrella()):
			_log("В рюкзаке зонтик. В руке его раскрывает правая кнопка", Color(1.0, 0.8, 0.9))
		_umb_given = true
	call("_umb_gift")    # или зонтик подарят за доставки (12g_delivery.gd)
	call("_rope_give")   # верёвки (config/rope.tres start_count)
	_bow_give()
	call("_glow_give")   # светящиеся палочки (config/glow.tres start_count)
	# спутник-шарик: новому герою и один раз — уже созданному (game_config pet_start)
	if CFG.pet_on and CFG.pet_start and not _pet_given:
		var has_p := not (equip.get("pet", {}) as Dictionary).is_empty()
		for it: Dictionary in inv:
			if not it.is_empty() and String(it["slot"]) == "pet":
				has_p = true
		if not has_p:
			equip["pet"] = _make_pet()
			_log("С тобой летает %s — светит в темноте (слот «Спутник» в окне героя)" % CFG.pet_name.to_lower(), Color(1.0, 0.95, 0.7))
		_pet_given = true
	loc = surf_loc
	if tavern_ui == null:
		var ps := load("res://scenes/ui/tavern_panel.tscn") as PackedScene
		if ps != null:
			tavern_ui = ps.instantiate()
			pause_ui.get_parent().add_child(tavern_ui)
			tavern_ui.hide()
			tavern_ui.rest_requested.connect(_tavern_rest)
			tavern_ui.quest_pressed.connect(_tavern_action)
			tavern_ui.closed.connect(_close_tavern)
	if quest_ui == null:
		var qs := load("res://scenes/ui/quest_panel.tscn") as PackedScene
		if qs != null:
			quest_ui = qs.instantiate()
			pause_ui.get_parent().add_child(quest_ui)
			quest_ui.hide()
			quest_ui.action.connect(_quest_action)
			quest_ui.tab_changed.connect(func(t: int) -> void:
				_quest_tab = t
				_refresh_quests())
			quest_ui.closed.connect(_close_quests)
	if talk_ui == null and ResourceLoader.exists("res://scenes/ui/npc_dialog.tscn"):
		talk_ui = (load("res://scenes/ui/npc_dialog.tscn") as PackedScene).instantiate()
		pause_ui.get_parent().add_child(talk_ui)
		talk_ui.hide()
		talk_ui.next.connect(_talk_next)
		talk_ui.choice.connect(_talk_choice)
		talk_ui.accept.connect(_talk_accept)
		talk_ui.back.connect(func() -> void: _talk_step("ask"))
	_fill_board()
	await _build_floor()
	var back := not (get("_resume") as Dictionary).is_empty()   # продолжаем с того же места (12p_place.gd)
	await call("_keep_check")
	if not is_inside_tree():
		return
	var wd0 := _wdef()
	call("_title_where", 3.5)
	if bool(call("_intro_on")):
		pass   # сейчас всё расскажут (12o_intro.gd)
	elif back:
		pass   # герой уже знает, где он
	elif wild_now and wild_cell.x >= 0:
		pass   # в поле без наставлений: дальше мысли героя (13e_guide.gd)
	else:
		_say(("Деревня. Задания дают жители, вокруг — входы в пещеры." if _circle_on() else "Деревня. Задания дают жители, в таверне отдыхают, вокруг — входы в пещеры.") if not village_npcs.is_empty() else "Деревня. В таверне берут задания и отдыхают, вокруг — входы в пещеры.")
	wild_now = false
	_quest_hud()
	_hero_save()

# ───── ПЕЩЕРЫ ─────

# ───── ИССЛЕДОВАНИЕ: карта открывается вокруг героя, первый заход в биом — опыт, вышка — большая округа ─────
var surf_found: Array = []        # id биомов, где герой уже был
var surf_bless: Dictionary = {}   # благословения святилищ надмира: прибавки к S, навсегда
var _explore_t := 0.0
var _cur_land := -1

func _surf_reveal(c: Vector2i, r: int) -> void:
	if explored.size() != MAP_W * MAP_H:
		return
	if surf_seen.size() != explored.size():
		surf_seen = explored.duplicate()
	for y in range(maxi(0, c.y - r), mini(MAP_H, c.y + r + 1)):
		for x in range(maxi(0, c.x - r), mini(MAP_W, c.x + r + 1)):
			if (x - c.x) * (x - c.x) + (y - c.y) * (y - c.y) <= r * r:
				var i := _idx(x, y)
				explored[i] = 1
				surf_seen[i] = 1

func _explore_tick(delta: float) -> void:
	if not _surf_on:
		return
	_explore_t -= delta
	if _explore_t > 0.0:
		return
	_explore_t = 0.25
	var wd := _wdef()
	var pc := _cell_of(player.global_position)
	if wd.fog_of_war:
		_surf_reveal(pc, wd.reveal_radius)
	# земли: уровень добычи и врагов — по месту; вход в новую землю — надпись
	if not _lands().is_empty() and pc.x >= 0 and pc.y >= 0 and pc.x < MAP_W and pc.y < MAP_H:
		floor_level = _land_level(pc)
		var zi := _land_index(pc)
		if zi != _cur_land and not _rm_on():   # в мире с зонами о новой земле говорит 12w_realms.gd
			if _cur_land >= 0:
				call("_land_say", _surf_biome_at(pc).title, _land_levels(zi).x, "land%d" % zi, false)
				if not surf_found.has("land%d" % zi) and wd.discover_xp > 0:
					surf_found.append("land%d" % zi)
					_gain_xp(wd.discover_xp * (1 + zi) * 2, "land", _surf_biome_at(pc).title, call("_rmd").big_title)
			_cur_land = zi
	if not surf_found.has("skyway") and _sw_on(player.global_position):
		surf_found.append("skyway")
		var sk := _sw_def()
		_title(sk.title, 4.0)
		if sk.text != "":
			_log(sk.text, Color(0.8, 0.85, 0.95))
	if not surf_found.has("highway") and not _sw_on(player.global_position) and not surf_highway.is_empty() and call("_road_high_at", player.global_position.x, player.global_position.z):
		surf_found.append("highway")
		_title(wd.highway_title, 4.0)
		if wd.highway_text != "":
			_log(wd.highway_text, Color(0.8, 0.85, 0.95))
	# пятно поверх земель (пустыня, снега…) — своя надпись; сами земли объявлены выше
	if pc.x >= 0 and pc.y >= 0 and pc.x < MAP_W and pc.y < MAP_H and surf_bmap.size() == MAP_W * MAP_H:
		var bs := _surf_biomes()
		var b: SurfaceBiomeDef = bs[mini(surf_bmap[_idx(pc.x, pc.y)], bs.size() - 1)]
		if try_biome == null and (_sb_patch.has(b) or b == _coast_biome()) and not surf_found.has(b.id):
			surf_found.append(b.id)
			if not _rm_on():
				_title("Новые земли: %s" % b.title, 3.0)
			if wd.discover_xp > 0:
				_gain_xp(wd.discover_xp, "biome", b.title)
	_coast_tick()
	# вышка: стоишь наверху — открывается округа
	for mk: Dictionary in surf_marks:
		if String(mk["kind"]) != "tower" or mk.get("done", false):
			continue
		var tc: Vector2i = mk["cell"]
		if absi(pc.x - tc.x) <= 1 and absi(pc.y - tc.y) <= 1 and player.global_position.y - 0.9 > float(mk["top"]) - 0.6:
			mk["done"] = true
			_surf_reveal(tc, wd.tower_reveal)
			var key := "tw" + _poi_key(tc)
			if not poi_done.has(key):
				_poi_opened(key)
				_title("%s: округа на карте (M)" % _wdef().name_tower, 3.0)
				_news_mark("map")
				_gain_xp(20, "tower")

# святилище надмира: одно благословение навсегда (у героя), потом камень гаснет
func _world_shrine(it: Dictionary) -> void:
	var opts := [["dmg", 0.1, "Благословение силы: +10% урона"], ["hp", 8.0, "Благословение жизни: +8 HP"],
		["crit", 0.06, "Благословение удачи: +6% крита"], ["spd", 0.07, "Благословение ветра: +7% скорости"],
		["armor", 1.5, "Благословение камня: +1.5 брони"]]
	var o: Array = opts[randi() % opts.size()]
	var k: String = o[0]
	surf_bless[k] = float(surf_bless.get(k, 0.0)) + float(o[1])
	S[k] = float(S.get(k, 0.0)) + float(o[1])
	_recalc()
	if k == "hp":
		player_hp += 8.0
	_say(String(o[2]), 3.0)
	relic_flash = 0.5
	it["used"] = true
	var gem: MeshInstance3D = it["gem"]
	var mat := gem.material_override as StandardMaterial3D
	mat.albedo_color = Color(0.35, 0.38, 0.4)
	mat.emission_enabled = false
	(it["light"] as OmniLight3D).light_energy = 0.0
	_poi_opened(String(it["poi"]))
	interacts.erase(it)
	_hero_save()

# Тоннель в скале: чем глубже, тем темнее экран; в полной темноте — спуск в пещеру, после — плавно светлеет.
var cave_fade: ColorRect

func _cave_fade_make() -> void:
	if cave_fade != null:
		return
	cave_fade = ColorRect.new()
	cave_fade.color = Color(0, 0, 0, 0)
	cave_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	cave_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(cave_fade)
	fx_layer.move_child(cave_fade, 0)

func _cave_tunnel_tick(delta: float) -> void:
	var dark := 0.0
	var go: Dictionary = {}
	if world_on and _surf_on:
		var pp := player.global_position
		for cv: Dictionary in surf_caves:
			if not cv.has("mouth"):
				continue
			var rel: Vector3 = pp - (cv["mouth"] as Vector3)
			var f := rel.dot(cv["fw"] as Vector3)
			if absf(rel.dot(cv["sd"] as Vector3)) < float(cv.get("hw", 1.0)) + 0.3 and f < -1.0 and f > -TUN_LEN - 1.0 and absf(rel.y) < 3.0:
				dark = clampf((-f - 1.0) / (TUN_DARK - 1.0), 0.0, 1.0)
				if dark >= 1.0:
					go = cv["it"]
	var white := _exit_tunnel_white()
	if white > 0.0:
		dark = white
	if cave_fade == null and dark <= 0.0:
		return
	_cave_fade_make()
	var a := cave_fade.color.a
	if dark > 0.0:
		var c0 := Color.WHITE if white > 0.0 else Color.BLACK   # в пещеру — в черноту, наружу — в белый свет
		cave_fade.color = Color(c0.r, c0.g, c0.b, a)
	a = dark if dark > 0.0 else maxf(0.0, a - minf(delta, 0.05) * 1.2)   # после загрузки кадр долгий — не съедать затемнение разом
	cave_fade.color.a = a
	if not go.is_empty():
		_enter_cave(go)
	elif white >= 1.0:
		_back_to_surface()

# ───── ВЫХОД ИЗ ПЕЩЕРЫ: углубление к белому свету у старта первого этажа ─────
# Как устье на надмире, только наоборот: тупичок в 3 клетки, в конце — светящийся проём;
# чем глубже, тем белее экран, в конце — наружу (к входу, из которого спустилась).
const EXIT_LEN := 3
var exit_tun: Dictionary = {}   # base (клетка у старта), dir

func _exit_tunnel_wanted() -> bool:
	return world_on and not surface and run_floor == 1 and CFG.cave_exit_tunnel

func _exit_tunnel_carve() -> void:
	exit_tun = {}
	if not _exit_tunnel_wanted():
		return
	# ищем стену, за которой 3 клетки камня (и камень по бокам), — ближайшую к старту пешком: туда и роем
	var near := _bfs(start_cell, 99999)
	var back := _bfs(start_cell, 99999, true)
	var best := {}
	var bd := 99999
	for yy in range(1, MAP_H - 1):
		for xx in range(1, MAP_W - 1):
			var b := Vector2i(xx, yy)
			var bi := _idx(xx, yy)
			var dd := near[bi]
			if dd < 0 or dd >= bd or back[bi] < 0 or not _walk(b) or pool_map[bi] == 1 or hole_map[bi] == 1:
				continue
			for d: Vector2i in N4:
				var side := Vector2i(d.y, d.x)
				var ok := true
				for k in range(1, EXIT_LEN + 2):
					var pc := b + d * k
					if not _inb(pc.x, pc.y) or pc.x < 1 or pc.y < 1 or pc.x > MAP_W - 2 or pc.y > MAP_H - 2 or _tile(pc) != ROCK:
						ok = false
						break
					if prefab_mask.size() > 0 and prefab_mask[_idx(pc.x, pc.y)] == 1:
						ok = false
						break
					if k <= EXIT_LEN and (_tile(pc + side) != ROCK or _tile(pc - side) != ROCK):
						ok = false
						break
				if ok:
					best = {"base": b, "dir": d}
					bd = dd
					break
	if best.is_empty():
		return
	var base: Vector2i = best["base"]
	var dir: Vector2i = best["dir"]
	var fh0 := _fh(base)
	for k in range(1, EXIT_LEN + 1):
		var pc := base + dir * k
		_carve(pc.x, pc.y, 3.0)
		floor_h[_idx(pc.x, pc.y)] = fh0
		closet_cells[pc] = true   # не ставить сюда сундуки и врагов
	exit_tun = best

func _exit_tunnel_build() -> void:
	if exit_tun.is_empty():
		return
	var base: Vector2i = exit_tun["base"]
	var dir: Vector2i = exit_tun["dir"]
	var endc := base + dir * EXIT_LEN
	var fw := Vector3(dir.x, 0, dir.y)
	var p := _cc(endc) + fw * (CELL * 0.5 - 0.06)
	# проём: белый светящийся кубик во всю торцевую стену (без тени и тумана — «дневной свет»)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(absf(fw.z) * CELL + absf(fw.x) * 0.1, 2.6, absf(fw.x) * CELL + absf(fw.z) * 0.1)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 1.0, 0.97)
	mat.disable_fog = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = p + Vector3(0, 1.3, 0)
	world_root.add_child(mi)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.98, 0.92)
	lt.light_energy = CFG.cave_exit_light
	lt.omni_range = CELL * 4.0
	lt.position = p - fw * 0.6 + Vector3(0, 1.4, 0)
	world_root.add_child(lt)

# 0 — не в углублении; 1 — дошла до света
func _exit_tunnel_white() -> float:
	if exit_tun.is_empty() or not world_on or _surf_on or not is_instance_valid(player):
		return 0.0
	var base: Vector2i = exit_tun["base"]
	var dir: Vector2i = exit_tun["dir"]
	var fw := Vector3(dir.x, 0, dir.y)
	var rel := player.global_position - _cc(base)
	var f := rel.dot(fw)
	if absf(rel.dot(Vector3(absf(fw.z), 0, absf(fw.x)))) > CELL * 0.75 or f < CELL * 1.0:
		return 0.0
	return clampf((f - CELL * 1.0) / (CELL * (float(EXIT_LEN) - 1.4)), 0.0, 1.0)

# выход кнопкой из меню — тоже вспышкой белого
func _exit_flash() -> void:
	_back_to_surface()
	if cave_fade != null:
		cave_fade.color = Color(1, 1, 1, 1)

func _enter_cave(it: Dictionary) -> void:
	_hero_save()
	if driving:
		var cf: Vector2i = it.get("front", (it["cell"] as Vector2i) + Vector2i(1, 1))
		call("_car_leave", cf, cf - (it["cell"] as Vector2i))
	if is_instance_valid(mount_node):
		var cc: Vector2i = it["cell"]
		var fr: Vector2i = it.get("front", cc + Vector2i(1, 1))
		var dd := fr - cc
		mount_cell = fr + dd * 2 + Vector2i(absi(dd.y), absi(dd.x)) if riding and not driving else _cell_of(mount_node.global_position)   # птица ждёт у входа
	riding = false
	head.position.y = 0.7
	cave_from = it["cell"]
	loc = (it["loc"] as Dictionary).duplicate(true)
	var lv: Array = loc.get("levels", [])
	last_floor = lv.size() if not lv.is_empty() else maxi(1, int(loc.get("floors", 3)))
	run_floor = 1
	floor_level = 1 + int(loc.get("tier", 0)) * 2
	if _wdef().level_by_distance:
		floor_level = maxi(floor_level, _land_level(cave_from))   # пещера — уровня своей земли
	_build_floor()
	_title("%s · этаж 1/%d" % [loc["name"], last_floor], 3.5)
	_story_event(5, String(loc.get("id", "")))
	_say("Ищи люк вниз. Пройдёшь последний этаж — выйдешь обратно наверх.")
	_quest_on_floor()

func _back_to_surface() -> void:
	wild_now = false
	loc = surf_loc
	run_floor = 1
	last_floor = 1
	floor_level = 1
	_build_floor()
	_set_scr("play")
	call("_title_where", 3.0)
	_quest_hud()
	_hero_save()

# после смерти. Погибшему в надмире мир заново не строят — 12p_wake.gd
func _wake_up() -> void:
	_back_to_surface()

# вместо экрана конца забега: победа — наверх с отметкой, смерть — мягкая (таверна, потеря части золота)
func _world_end_run(won: bool) -> bool:
	if not world_on:
		return false
	if won and not _is_surface_loc():
		var id := String(loc.get("id", ""))
		Game.mark_cleared(id)
		_say("%s пройдено!" % String(loc.get("name", "")), 3.0, Color(0.7, 1.0, 0.7))
		_quest_on_clear(id)
		_back_to_surface()
		return true
	# смерть: сначала экран смерти (game_config «Смерть»), «Возродиться» — дальше как раньше
	if CFG.death_screen and scr != "dead":
		_death_open()
		return true
	_death_close()
	if call("_try_death"):   # проба биома: ничего не теряется
		return true
	var lost := _death_loss()   # что пропадает: config/death.tres, 12z3_death.gd
	timed.clear()
	_recalc()
	player_hp = max_hp
	mana = max_mana
	stamina = MAX_STAMINA
	cave_from = Vector2i(-1, -1)
	var who := last_hit_by if last_hit_by != "" else "что-то"
	_wake_up()
	var at_tent := _tent_wake()
	_say(("Тебя убил: %s. Рядом снова своя палатка." if at_tent else _wake_said()) % who, 3.0, Color(1.0, 0.6, 0.55))
	if lost != "":
		_log(lost, Color(1.0, 0.6, 0.55))
	return true

func _wake_said() -> String:
	return "Тебя убил: %s. Тебя выходили в деревне." if _circle_on() else "Тебя убил: %s. Вокруг снова таверна."

# ───── ЭКРАН СМЕРТИ ─────
var death_t := 0.0
var _death_fall_ready := false     # куда падать, уже выбрано (12z3_death.gd)
var _death_ui: Control = null
var _death_rect: ColorRect = null
func _death_open() -> void:
	death_t = 0.0
	_set_scr("dead")
	if _death_ui == null:
		_death_ui = Control.new()
		_death_ui.name = "Death"
		_death_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
		_death_rect = ColorRect.new()
		_death_rect.set_meta("no_glass", true)
		_death_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		var sm := ShaderMaterial.new()
		sm.shader = load("res://scenes/ui/glass_panel.gdshader")
		_death_rect.material = sm
		_death_ui.add_child(_death_rect)
		var cc := CenterContainer.new()
		cc.name = "Center"
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		_death_ui.add_child(cc)
		var vb := VBoxContainer.new()
		vb.name = "Box"
		vb.add_theme_constant_override("separation", 14)
		cc.add_child(vb)
		var t := Label.new()
		t.name = "Title"
		t.theme_type_variation = &"HeaderLabel"
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(t)
		var w := Label.new()
		w.name = "Who"
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w.modulate = Color(1, 1, 1, 0.75)
		vb.add_child(w)
		var hb := HBoxContainer.new()
		hb.name = "Buttons"
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 16)
		vb.add_child(hb)
		for nm: String in ["Respawn", "Exit"]:
			var b := Button.new()
			b.name = nm
			b.custom_minimum_size = Vector2(220, 46)
			hb.add_child(b)
		(hb.get_node("Respawn") as Button).pressed.connect(func() -> void: _world_end_run(false))
		(hb.get_node("Exit") as Button).pressed.connect(func() -> void:
			_death_close()
			if try_biome == null:   # проба биома ничего не отнимает
				_death_loss()
				timed.clear()
				_recalc()
			player_hp = max_hp * 0.5   # сохраняется живым — очнётся там, где был сохранён
			_hero_save()
			Game.go(Game.SCENE_MENU))
		pause_ui.get_parent().add_child(_death_ui)
	var box := _death_ui.get_node("Center/Box")
	(box.get_node("Title") as Label).text = CFG.death_title
	(box.get_node("Who") as Label).text = CFG.death_killer % (last_hit_by if last_hit_by != "" else "что-то")
	(box.get_node("Buttons/Respawn") as Button).text = CFG.death_respawn_text
	(box.get_node("Buttons/Exit") as Button).text = CFG.death_exit_text
	_death_fall_ready = false
	_death_ui.show()
	_death_tick(0.0)

func _death_close() -> void:
	if _death_ui != null:
		_death_ui.hide()

# сначала видно падение (death_wait), потом затемнение с размытием за death_fade секунд; кнопки появляются в конце
func _death_tick(delta: float) -> void:
	if scr != "dead" or _death_ui == null:
		return
	death_t += delta
	var k := clampf((death_t - (CFG.death_wait if CFG.death_fall else 0.0)) / maxf(0.05, CFG.death_fade), 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	# стекло: непрозрачно уже при альфе 1/8, а темнота = альфа; размытие растёт с нуля — переход плавный
	_death_rect.color = Color(0, 0, 0, maxf(CFG.death_dim, 0.13) * e)
	(_death_rect.material as ShaderMaterial).set_shader_parameter("blur_amount", CFG.death_blur * e)
	var box := _death_ui.get_node("Center/Box") as Control
	box.modulate.a = clampf((k - 0.6) / 0.4, 0.0, 1.0)
	box.visible = k > 0.55

# ───── ЗАДАНИЯ ─────
# hunt — убить N врагов вида; clear — пройти пещеру до конца; delve — дойти до этажа K пещеры

func _enemy_title(id: String) -> String:
	var d: EnemyDef = Game.enemy_defs.get(id)
	return d.title if d != null else id

func _loc_def(id: String) -> LocationDef:
	for l: LocationDef in Game.locations():
		if l.id == id:
			return l
	return null

func _quest_text(q: Dictionary) -> String:
	var t := ""
	match String(q["kind"]):
		"hunt": t = "Охота: %s — %d/%d" % [_enemy_title(q["mob"]), int(q["have"]), int(q["need"])]
		"gather": t = "Принести: %s — %d/%d" % [_mat_title(String(q["mat"])), mini(_mat_count(String(q["mat"])), int(q["need"])), int(q["need"])]
		"clear": t = "Зачистка: пройти «%s» до конца" % String(q["title"])
		"delve": t = "Спуск: дойти до этажа %d в «%s»" % [int(q["need"]), String(q["title"])]
	if bool(q.get("done", false)):
		t += (" — готово, отнеси: %s" % String(q["giver"]).get_slice(",", 0)) if q.has("npc") else " — готово, сдай у доски" if _wdef().village_board else " — готово, сдай любому жителю"
	return t

# короткое имя для списка
func _quest_name(q: Dictionary) -> String:
	if q.has("lvl"):
		return "%s  · ур. %d" % [_quest_name0(q), int(q["lvl"])]
	return _quest_name0(q)

func _quest_name0(q: Dictionary) -> String:
	if String(q.get("own_title", "")) != "":
		return String(q["own_title"])
	match String(q["kind"]):
		"hunt": return "Охота: %s ×%d" % [_enemy_title(q["mob"]), int(q["need"])]
		"gather": return "Принести: %s ×%d" % [_mat_title(String(q["mat"])), int(q["need"])]
		"clear": return "Зачистка: %s" % String(q["title"])
		"delve": return "Спуск: %s, этаж %d" % [String(q["title"]), int(q["need"])]
	return "?"

func _quest_desc(q: Dictionary) -> String:
	if String(q.get("own_ask", "")) != "":
		return String(q["own_ask"])
	var said := _story_say(q)
	if said != "" and String(q["kind"]) != "gather":
		return said
	match String(q["kind"]):
		"hunt": return "Расплодились %s: нападают на путников и скот. Убей %d — и дороги станут спокойнее." % [_enemy_title(q["mob"]).to_lower(), int(q["need"])]
		"gather":
			var md: MaterialDef = _materials().get(String(q["mat"]))
			var where := ""
			if md != null:
				if md.gather_count > 0:
					where = "Лежит на земле" + (" подальше от дома." if md.gather_from > 0.05 else ".")
				if not md.drop_from.is_empty():
					var names: Array[String] = []
					for e: String in md.drop_from:
						if Game.enemy_defs.has(e):
							names.append(_enemy_title(e).to_lower())
					where += (" " if where != "" else "") + "Бывает у врагов: " + ", ".join(names) + "."
			if said != "":
				return "%s\n%s" % [said, where]
			return "Нужно %d шт.: %s. %s\nПринеси в таверну любой деревни — заберут из сумки." % [int(q["need"]), _mat_title(String(q["mat"])).to_lower(), where]
		"clear": return "В пещере «%s» неспокойно. Пройди её до самого конца." % String(q["title"])
		"delve": return "Говорят, в «%s» есть глубокие ходы. Спустись хотя бы до этажа %d." % [String(q["title"]), int(q["need"])]
	return ""

func _quest_progress_of(q: Dictionary) -> Array:   # [доля, текст]
	var need := maxi(1, int(q.get("need", 1)))
	match String(q["kind"]):
		"hunt", "delve":
			var h := mini(int(q.get("have", 0)), need)
			return [float(h) / float(need), "%d / %d" % [h, need]]
		"gather":
			var h := mini(_mat_count(String(q["mat"])), need)
			return [float(h) / float(need), "в сумке %d / %d" % [h, need]]
	return [1.0 if bool(q.get("done", false)) else 0.0, "готово" if bool(q.get("done", false)) else "не пройдено"]

func _quest_reward_text(q: Dictionary) -> String:
	return "%d зол.%s" % [int(q["gold"]), _xp_txt(int(q["xp"]))]

func _new_quest(only: Array = []) -> Dictionary:
	var wd := _wdef()
	var kinds: Array[String] = []
	for pair: Array in [["hunt", wd.quest_weight_hunt], ["gather", wd.quest_weight_gather], ["clear", wd.quest_weight_clear], ["delve", wd.quest_weight_delve]]:
		if not only.is_empty() and not only.has(pair[0]):
			continue
		for i in maxi(int(pair[1]), 1 if not only.is_empty() else 0):
			kinds.append(pair[0])
	if kinds.is_empty():
		kinds = ["hunt"]
	var kind: String = kinds[randi() % kinds.size()]
	# по уровню героя: «ступень» сложности — четверть пути по землям; пещеры и материалы не дальше, чем по силам
	var by_lv := wd.quests_by_level and not _lands().is_empty()
	var lv_max := _might() + wd.quest_level_ahead
	var open_locs: Array[LocationDef] = []
	for l: LocationDef in Game.locations():
		if l != null and Game.is_open(l) and (not by_lv or (_cave_level(l) <= lv_max and _cave_level(l) >= _might() - 5)):
			open_locs.append(l)
	if by_lv and open_locs.is_empty():   # хотя бы самая лёгкая открытая пещера
		for l: LocationDef in Game.locations():
			if l != null and Game.is_open(l) and (open_locs.is_empty() or l.tier < (open_locs[0] as LocationDef).tier):
				open_locs = [l]
	var mats: Array = []
	for md: MaterialDef in _materials().values():
		if md.quests and (not by_lv or _mat_level(md) <= lv_max):
			mats.append(md)
	if by_lv:   # то, что для тебя уже слишком просто, — только если больше нечего
		var fresh := mats.filter(func(md: MaterialDef) -> bool: return _mat_level(md) >= _might() - 5)
		if not fresh.is_empty():
			mats = fresh
	if (kind == "clear" or kind == "delve") and open_locs.is_empty():
		kind = "hunt"
	if kind == "gather" and mats.is_empty():
		kind = "hunt"
	var q := {"kind": kind, "have": 0, "done": false}
	if not surf_villages.is_empty():
		q["giver"] = String((surf_villages[randi() % surf_villages.size()] as Dictionary).get("name", ""))
	var tier := 0
	var mul := 1.0
	match kind:
		"hunt":
			# враги поверхности или открытых пещер
			var pool: Array = []
			if by_lv:
				# враги земель, где уровень не выше твоего + quest_level_ahead (первая земля — всегда)
				var zs := _lands()
				for zi in zs.size():
					var lv := _land_levels(zi)
					if zi > 0 and lv.x > lv_max:
						continue
					if lv.y < _might() - 3 and zi < _quest_tier_of(_might()):
						continue   # земли, где враги для тебя уже «зелёные»/серые — не предлагаем
					for m: String in _land_mobs(zi):
						pool.append([m, zi * 2, lv.x])
			else:
				for zi in _lands().size():
					for m: String in _land_mobs(zi):
						pool.append([m, zi * 2])
			for l: LocationDef in open_locs:
				if by_lv and _cave_level(l) < _might() - 5:
					continue
				for m: String in Game.biome(l.biome).get("mobs", []):
					pool.append([m, l.tier * 2, _cave_level(l)] if by_lv else [m, l.tier * 2])
			if pool.is_empty():
				return {}
			var pick: Array = pool[randi() % pool.size()]
			if not Game.enemy_defs.has(String(pick[0])):
				return {}
			q["mob"] = pick[0]
			q["need"] = randi_range(wd.hunt_min, maxi(wd.hunt_min, wd.hunt_max))
			tier = int(pick[1]) / 2
			if pick.size() > 2:
				q["lvl"] = int(pick[2])
		"gather":
			var md: MaterialDef = mats[randi() % mats.size()]
			q["mat"] = md.id
			q["need"] = randi_range(mini(md.quest_amount.x, md.quest_amount.y), maxi(md.quest_amount.x, md.quest_amount.y))
			var ss := _story_step()
			if ss != null and ss.kind == 2 and ss.target == md.id:
				q["need"] = maxi(1, ss.count)   # шаг истории «Собери …» и это задание — одно и то же, одно число
			mul = md.quest_reward
			tier = int(md.gather_from * 4.0)
			if by_lv:
				q["lvl"] = _mat_level(md)
				tier = maxi(tier, _quest_tier_of(int(q["lvl"])))
		"clear", "delve":
			var l: LocationDef = open_locs[randi() % open_locs.size()]
			q["loc"] = l.id
			q["title"] = l.title
			tier = l.tier
			if by_lv:
				q["lvl"] = _cave_level(l)
			var fl := l.levels.size() if not l.levels.is_empty() else l.floors
			if kind == "delve":
				if fl < 2:
					q["kind"] = "clear"
				else:
					q["need"] = randi_range(2, fl)
			tier += 1
	q["gold"] = int(float(wd.gold_per_quest) * (1.0 + float(tier)) * mul)
	q["xp"] = int(float(wd.xp_per_quest) * (1.0 + float(tier)) * mul)
	if by_lv and not q.has("lvl"):
		q["lvl"] = _land_levels(clampi(tier, 0, _lands().size() - 1)).x
	return q

# с какого уровня материал можно добыть: на земле — по доле пути, с врагов — самая лёгкая земля, где они водятся
func _mat_level(md: MaterialDef) -> int:
	var lv := 999
	if md.gather_count > 0:
		lv = _land_level_at_t(md.gather_from)
	if not md.drop_from.is_empty():
		for zi in _lands().size():
			var there := _land_mobs(zi)
			for m: String in md.drop_from:
				if there.has(m):
					lv = mini(lv, _land_levels(zi).x)
	return lv if lv < 999 else 1

# уровень врагов на доле пути t от дома
func _land_level_at_t(t: float) -> int:
	var lv := 1
	for z: ZoneDef in _lands():
		if t >= z.from:
			lv = maxi(z.level, _dist_level_t(t))
	return lv

# какая по счёту земля по силам герою такого уровня (0 — родная)
func _quest_tier_of(lv: int) -> int:
	var tr := 0
	for zi in _lands().size():
		if _land_levels(zi).x <= lv:
			tr = zi
	return tr

# ───── МАТЕРИАЛЫ (config/materials/*.tres) ─────
var _mat_cache := {}

func _materials() -> Dictionary:
	if _mat_cache.is_empty():
		var dir := "res://config/materials/"
		if DirAccess.dir_exists_absolute(dir):
			for f in DirAccess.get_files_at(dir):
				var fn := f.trim_suffix(".remap")
				if fn.ends_with(".tres"):
					var md := load(dir + fn) as MaterialDef
					if md != null and md.id != "":
						_mat_cache[md.id] = md
	return _mat_cache

func _mat_title(id: String) -> String:
	var md: MaterialDef = _materials().get(id)
	return md.title if md != null else id

func _mat_item(id: String, n := 1) -> Dictionary:
	var md: MaterialDef = _materials().get(id)
	if md == null:
		return {}
	var it := {"slot": "mat", "id": id, "name": md.title, "icon": md.icon_name, "count": n, "value": md.value, "rarity": 0}
	if md.icon != null:
		it["tex"] = md.icon.resource_path
	elif md.tint != Color(1, 1, 1):
		it["ov"] = _tint_ov(md.icon_name, md.tint)
	return it

func _tint_ov(icon: String, c: Color) -> Dictionary:
	match icon:
		"orb": return {"O": c, "L": c.lightened(0.6), "D": c.darkened(0.4)}
		"gem": return {"L": c, "W": c.lightened(0.7)}
		"horn": return {"B": c, "W": c.lightened(0.5)}
		"skull": return {"W": c}
		"heart": return {"R": c}
		"coin": return {"Y": c}
		"eye": return {"I": c}
		"book": return {"R": c}
		"mushroom": return {"R": c, "W": c.lightened(0.6)}
		"clover": return {"G": c, "L": c.lightened(0.4)}
	return {}

func _mat_count(id: String) -> int:
	var n := 0
	for it: Dictionary in inv:
		if not it.is_empty() and String(it.get("slot", "")) == "mat" and String(it.get("id", "")) == id:
			n += int(it.get("count", 1))
	return n

func _mat_take(id: String, n: int) -> void:
	for i in inv.size():
		if n <= 0:
			return
		var it: Dictionary = inv[i]
		if not it.is_empty() and String(it.get("slot", "")) == "mat" and String(it.get("id", "")) == id:
			var k := mini(n, int(it.get("count", 1)))
			it["count"] = int(it["count"]) - k
			n -= k
			if int(it["count"]) <= 0:
				inv[i] = {}

func _mat_drop(kind: String, pos: Vector3) -> void:
	for md: MaterialDef in _materials().values():
		if md.drop_from.has(kind) and randf() < md.drop_chance:
			_drop_item(pos, _mat_item(md.id, _mat_drop_n(md)))

# сколько штук падает за раз
func _mat_drop_n(md: MaterialDef) -> int:
	return maxi(1, randi_range(mini(md.drop_count.x, md.drop_count.y), maxi(md.drop_count.x, md.drop_count.y)))

# материалы на земле надмира: лежат как предметы, подбираются как обычно
func _surf_gather() -> void:
	_plant_meshes.clear()
	_gather_put(false)

# only — расставить только эти материалы, своим броском кубика (дикие ягоды, 12z9_garden.gd)
func _gather_put(newer: bool, only: Array = []) -> void:
	if not _wdef().on_gather:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("gather_only" if not only.is_empty() else ("gather_newer" if newer else "gather")) + int(surf_loc.get("seed", 1))
	var home := Vector2(village_cell)
	var edge := Vector2(MAP_W, MAP_H).length() * 0.5
	# сперва прежние, потом то, что растёт для рецептов: цветы остаются на своих местах
	var all: Array = _materials().values()
	var off_road: Array = []   # кому выпало место на дороге или у обрыва: [материал, точка, вариант, поворот]
	# newer — добавленное позже: его зовут отдельно, когда всё уже стоит, и прежнее не сдвигается
	all = all.filter(func(m: MaterialDef) -> bool: return m.newer == newer) if only.is_empty() else only
	for md: MaterialDef in all.filter(func(m: MaterialDef) -> bool: return not m.for_craft) + all.filter(func(m: MaterialDef) -> bool: return m.for_craft):
		if only.is_empty() and md.for_craft and not bool(call("_wild_food")):
			continue
		Loading.tick()
		var placed := 0
		# большая карта: сколько написано — вокруг дома, как в мире поменьше, и ещё столько же раз — по остальной земле
		var count := int(round(float(md.gather_count) * _big_k()))
		var tries := count * 60
		while placed < count and tries > 0:
			tries -= 1
			var c := Vector2i(rng.randi_range(4, MAP_W - 5), rng.randi_range(4, MAP_H - 5))
			if MAP_W > BIG_FROM and placed < md.gather_count and tries > count * 30 and Vector2(c).distance_to(home) > BIG_REF * 0.55:
				continue
			if not _gather_free(c) or not _reach(c) or _fh(c) < _wdef().water_level + 0.3:
				continue
			if Vector2(c).distance_to(home) < maxf(10.0, md.gather_from * edge) or (md.gather_to < 1.0 and Vector2(c).distance_to(home) > md.gather_to * edge):
				continue
			if not md.gather_biomes.is_empty() and not md.gather_biomes.has(_surf_biome_at(c)):
				continue
			if md.gather_biomes.is_empty() and not _surf_biome_at(c).wild_plants:
				continue   # тут растёт только то, что прямо просит этот биом (gather_biomes)
			# кучка: сама клетка + ещё несколько свободных рядом
			var cells: Array[Vector2i] = [c]
			var want := rng.randi_range(mini(md.gather_cluster.x, md.gather_cluster.y), maxi(md.gather_cluster.x, md.gather_cluster.y))
			var r := md.gather_cluster_r
			for k in want * 6:
				if cells.size() >= want:
					break
				var n := c + Vector2i(rng.randi_range(-r, r), rng.randi_range(-r, r))
				if n in cells or n.x < 4 or n.y < 4 or n.x >= MAP_W - 4 or n.y >= MAP_H - 4:
					continue
				if surf_props.has(n) or not _walk(n) or _fh(n) < _wdef().water_level + 0.3 or absf(_fh(n) - _fh(c)) > 1.0:
					continue
				cells.append(n)
			for cc: Vector2i in cells:
				var p := _cc(cc)
				if md.plant > 0:
					p += Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
					p.y = _surf_h(p)
					var turn := float(rng.randi() % 4) * PI * 0.5
					if _on_road(p, md.plant_size * 0.6) or _edge_near(p, 0.3):
						off_road.append([md, p, placed % 4, turn])
					else:
						_plant_spawn(md, p, turn, placed % 4)
				elif _on_road(p, 0.3) or _edge_near(p, 0.3):
					off_road.append([md, p, 0, 0.0])
				else:
					p.y = _surf_h(p) + 0.3
					_drop_item(p, _mat_item(md.id))
				surf_props[cc] = "mat"
				placed += 1
	# с дороги — на ближайшую обочину, от обрыва — подальше. В самом конце и без rng: всё остальное лежит там же, где и раньше
	for o: Array in off_road:
		var md: MaterialDef = o[0]
		var p := _road_aside(o[1], md.plant_size * 0.6 if md.plant > 0 else 0.3)
		if p == Vector3.INF:
			continue
		surf_props[_cell_of(p)] = "mat"
		if md.plant > 0:
			_plant_spawn(md, p, o[3], o[2])
		else:
			_drop_item(p + Vector3(0, 0.3, 0), _mat_item(md.id))

# дорога любого вида ближе r м, а также мостки и полотно хайвея у самой земли
func _on_road(p: Vector3, r: float) -> bool:
	if surf_rside.size() == surf_hn * surf_hn:
		var i := clampi(int(p.x / HM_RES + 0.5), 0, surf_hn - 1)
		var j := clampi(int(p.z / HM_RES + 0.5), 0, surf_hn - 1)
		var most := 0
		for q: int in [0, -1, 1, -surf_hn, surf_hn]:
			most = maxi(most, surf_rside[clampi(j * surf_hn + i + q, 0, surf_rside.size() - 1)])
		if most > 0 and float(most - 128) / 32.0 > -r:
			return true
	for b: PackedVector2Array in _foot_decks:
		if Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), b[0], b[1]).distance_to(Vector2(p.x, p.z)) < 0.8 + r:
			return true
	var y := float(call("_sw_y", p.x, p.z))
	return y != -INF and y - _surf_h(p) < 2.5

# ближайшее свободное место рядом с дорогой (INF — не нашлось)
func _road_aside(p: Vector3, r: float) -> Vector3:
	var c0 := _cell_of(p)
	var a0 := float(absi(hash(c0)) % 360)
	for ring in range(1, 17):
		for k in 12:
			var a := deg_to_rad(a0 + 30.0 * float(k))
			var q := p + Vector3(cos(a), 0, sin(a)) * 0.6 * float(ring)
			var c := _cell_of(q)
			if c.x < 4 or c.y < 4 or c.x >= MAP_W - 4 or c.y >= MAP_H - 4 or (c != c0 and surf_props.has(c)):
				continue
			if not _walk(c) or _fh(c) < _wdef().water_level + 0.3 or absf(_fh(c) - _fh(c0)) > 1.5 or _on_road(q, r) or _edge_near(q, 0.3):
				continue
			q.y = _surf_h(q)
			return q
	return Vector3.INF

# место под цветок: ни постройки, ни дерева, ни камня рядом (иначе цветок прячется внутри модели), и не у входов/мест на карте
func _gather_free(c: Vector2i) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var k: Variant = surf_props.get(c + Vector2i(dx, dy))
			if k == null:
				continue
			if (dx == 0 and dy == 0) or not (String(k) in ["under_tree", "near_rock", "mat"]):
				return false
	for m: Dictionary in surf_marks:
		if Vector2(c - (m["cell"] as Vector2i)).length() < 5.0:
			return false
	return true

# растение из кубиков (материал → «Растение»): собирается на E, после пещеры вырастает снова
const PLANT_SEE := 170.0      # видно за столько своих размеров
var _plant_meshes := {}
func _plant_spawn(md: MaterialDef, p: Vector3, turn: float, variant: int) -> void:
	var key := "%s#%d" % [md.id, variant]
	if not _plant_meshes.has(key):
		_plant_meshes[key] = _plant_mesh(md, key)
	if not _rl_items.has("plant|" + key):
		_rl_item("plant|" + key, func() -> Array: return [_plant_mesh(md, key)], md.title)
	var mi := MeshInstance3D.new()
	mi.mesh = _plant_meshes[key]
	(_rl_items["plant|" + key]["sets"][0] as Array).append(mi)
	mi.position = p
	mi.rotation.y = turn
	if md.for_craft:
		mi.visibility_range_end = 90.0   # их много, а дальше такую мелочь не разглядеть
	else:
		mi.visibility_range_end = maxf(90.0, mi.mesh.get_aabb().size.length() * PLANT_SEE)   # дальше растение размером в две-три точки экрана
	world_root.add_child(mi)
	interacts.append({"kind": "plant", "pos": p + Vector3(0, 0.5, 0), "node": mi, "mat": md.id, "used": false})

func _plant_mesh(md: MaterialDef, key: String) -> ArrayMesh:
	var r2 := RandomNumberGenerator.new()
	r2.seed = hash("plant" + key)
	if AnimeBuild.on():
		return AnimePlant.make(md, r2, _sg_grass())
	if _rl_plants_on():
		return RealPlant.build(md, r2, rl_kit, _sg_grass())
	return PlantGen.build(md, r2, _lk_vs if _lk_vs > 0.0 else 0.25).mesh(PlantGen.colors(md), _own_mat(), 0.1)

func _plant_forget() -> void:
	_plant_meshes.clear()

func _plant_take(it: Dictionary) -> void:
	var md: MaterialDef = _materials().get(String(it["mat"]))
	if md == null:
		return
	var n := randi_range(md.plant_yield.x, maxi(md.plant_yield.x, md.plant_yield.y))
	var item := _mat_item(md.id, n)
	Audio.play("gather", player.global_position)
	if not _add_to_inv(item):
		_say("Инвентарь полон!", 1.5)
		return
	it["used"] = true
	var nd: Node3D = it["node"]
	_burst((it["pos"] as Vector3), md.plant_color, 10, 2.0)
	_popup((it["pos"] as Vector3) + Vector3(0, 0.6, 0), "+ %s ×%d" % [md.title, n], Color(0.8, 1.0, 0.8))
	if CFG.log_pickups:
		_log("Собрано: %s ×%d" % [md.title, n], Color(0.8, 1.0, 0.8))
	if is_instance_valid(nd):
		nd.queue_free()
	interacts.erase(it)
	cur_interact = {}
	_quest_hud()
	_recalc()

# ───── СВОИ ЗАДАНИЯ (config/quests/*.tres) ─────
# Сделанные хранятся в герое (poi_done): "q:имя_файла"

func _own_quest_defs() -> Array:
	return call("_dir_res", "res://config/quests/").filter(func(r: Resource) -> bool: return r is QuestDef and (r as QuestDef).enabled)

func _own_quest_id(d: QuestDef) -> String:
	return d.resource_path.get_file().get_basename()

# можно ли сейчас предложить: уровень, очередь (after), не взято и не сделано
func _own_quest_ok(d: QuestDef) -> bool:
	var id := _own_quest_id(d)
	if _might() < d.level_from or (d.level_to > 0 and _might() > d.level_to):
		return false
	if d.after != "" and not poi_done.has("q:" + d.after.trim_suffix(".tres")):
		return false
	if not d.repeat and poi_done.has("q:" + id):
		return false
	if quests.any(func(q: Dictionary) -> bool: return String(q.get("own", "")) == id):
		return false
	match d.kind:
		"hunt": return Game.enemy_defs.has(d.target)
		"gather": return _materials().has(d.target)
	return _loc_def(d.target) != null

func _own_quest_make(d: QuestDef) -> Dictionary:
	var q := {"kind": d.kind, "have": 0, "done": false, "need": d.count, "gold": d.gold, "xp": d.xp, "own": _own_quest_id(d),
		"own_title": d.title, "own_ask": d.ask, "own_thanks": d.thanks}
	match d.kind:
		"hunt": q["mob"] = d.target
		"gather": q["mat"] = d.target
		_:
			var l := _loc_def(d.target)
			q["loc"] = l.id
			q["title"] = l.title
			var fl := l.levels.size() if not l.levels.is_empty() else l.floors
			q["need"] = mini(d.count, fl) if d.kind == "delve" else 1
	return q

# доска по файлам: лишние свои задания убрать, новые — первыми. n — житель; пусто — доска в таверне
func _own_quest_sync(n: Dictionary) -> void:
	var defs := _own_quest_defs().filter(_own_quest_ok)
	var ids := defs.map(_own_quest_id)
	var nid := String(n.get("id", ""))
	# заново: в файле могли поменять слова или цель
	quest_board = quest_board.filter(func(q: Dictionary) -> bool: return not q.has("own") or (ids.has(String(q["own"])) and String(q.get("npc", "")) != nid))
	defs.reverse()
	for d: QuestDef in defs:
		var q := _own_quest_make(d)
		if n.is_empty():
			if not _npc_of_role(d.giver).is_empty():
				continue   # есть кому поручить — на доске не висит
		elif d.giver != String(n["role"]):
			continue
		else:
			q["npc"] = nid
			q["giver"] = _npc_name(n)
		quest_board.push_front(q)

func _own_quest_done(q: Dictionary) -> void:
	if not q.has("own"):
		return
	_poi_opened("q:" + String(q["own"]))
	if String(q.get("own_thanks", "")) != "":
		_say("%s: «%s»" % [_quest_giver_name(q), String(q["own_thanks"])], 5.0)

func _fill_board() -> void:
	var wd := _wdef()
	if not village_npcs.is_empty():
		_fill_npc_board()
		if not wd.village_board:
			return
	_own_quest_sync({})
	var tries := 0
	while quest_board.filter(func(o: Dictionary) -> bool: return not o.has("npc")).size() < wd.quests_offered and tries < 30:
		tries += 1
		var q := _new_quest()
		if q.is_empty():
			continue
		var same := false
		for o: Dictionary in quest_board + quests:
			if _quest_text(o) == _quest_text(q) or (String(o["kind"]) == String(q["kind"]) and o.get("mob", o.get("mat", o.get("loc"))) == q.get("mob", q.get("mat", q.get("loc")))):
				same = true
		if not same:
			quest_board.append(q)

func _quest_took(q: Dictionary) -> void:
	if String(q["kind"]) == "deliver" and _news_on():
		return   # сразу станет посылкой, о ней и скажут
	if not _news("quest_new", "quests", _quest_name0(q)):
		_log("Взято задание: %s" % _quest_name(q), Color(0.95, 0.9, 0.7))

func _quest_progress(q: Dictionary) -> void:
	if not bool(q.get("done", false)) and int(q.get("have", 0)) >= int(q.get("need", 1)):
		q["done"] = true
		if not _news("quest_done", "quests", _quest_name0(q)):
			_log("Задание выполнено: %s" % _quest_text(q), Color(0.7, 1.0, 0.7))
		Audio.play("quest_done")
	_quest_hud()

func _quest_on_kill(kind: String) -> void:
	_story_event(1, kind)
	for q: Dictionary in quests if _quests_on() else []:
		if String(q["kind"]) == "hunt" and String(q.get("mob", "")) == kind and not bool(q.get("done", false)):
			q["have"] = int(q["have"]) + 1
			_quest_progress(q)

func _quest_on_floor() -> void:
	for q: Dictionary in quests if _quests_on() else []:
		if String(q["kind"]) == "delve" and String(q.get("loc", "")) == String(loc.get("id", "")):
			q["have"] = maxi(int(q["have"]), run_floor)
			_quest_progress(q)

func _quest_on_clear(id: String) -> void:
	_story_event(6, id)
	for q: Dictionary in quests if _quests_on() else []:
		if String(q.get("loc", "")) == id and String(q["kind"]) != "hunt":
			q["have"] = int(q.get("need", 1))
			_quest_progress(q)

# есть ли в игре задания вообще: от этого вкладка «Квесты», клавиша J и список справа
func _quests_on() -> bool:
	return world_on and (_wdef().quests_on or _wdef().village_npcs or _story() != null and _story().enabled)

func _quest_hud() -> void:
	for q: Dictionary in quests:   # «принести» готово, когда в сумке хватает
		if String(q["kind"]) == "gather":
			q["done"] = _mat_count(String(q["mat"])) >= int(q["need"])
	if not hud_ui.has_method("set_quest_list"):
		return
	var secs: Array = []
	var ds: Dictionary = call("_delivery_section")   # груз на спине (12g)
	if not ds.is_empty():
		secs.append(ds)
	var ss := _story_section()
	if not ss.is_empty():
		secs.append(ss)
	# взятые задания — по разделам: Охота, Принести, Зачистка, Спуск
	var by := {}
	var order: Array[String] = []
	var twin := _story_twin()
	for q: Dictionary in quests if _quests_on() else []:
		if q == twin:
			continue   # уже стоит в истории одной строкой
		var nm := _quest_name0(q)
		var cut := nm.find(": ")
		var head := nm.substr(0, cut) if cut > 0 else nm
		var rest := _quest_text(q)
		var c2 := rest.find(": ")
		rest = rest.substr(c2 + 2) if c2 > 0 else rest
		if not by.has(head):
			by[head] = []
			order.append(head)
		var dn := bool(q.get("done", false))
		(by[head] as Array).append({"text": ("Сдать задание: %s" % _quest_giver_name(q)) if dn else rest, "state": 4 if dn else 3})
	for h: String in order:
		secs.append({"title": h, "lines": by[h]})
	var rs: Dictionary = call("_rope_section")   # побочное: испытать верёвку (12o)
	if not rs.is_empty():
		secs.append(rs)
	var gs: Dictionary = call("_goals_section")   # «Заметки» (12f)
	if not gs.is_empty():
		secs.append(gs)
	hud_ui.set_quest_list(secs)

# ───── ЖИТЕЛИ: свои задания у каждого, кузнец и хозяйка — отдельно ─────

func _npc_by_id(id: String) -> Dictionary:
	if id == "":
		return {}
	for n: Dictionary in village_npcs:
		if String(n["id"]) == id:
			return n
	return {}

func _npc_of_role(role: String) -> Dictionary:
	for n: Dictionary in village_npcs:
		if String(n["role"]) == role:
			return n
	return {}

func _fill_npc_board() -> void:
	var wd := _wdef()
	# историю сменили: дела, каких этот житель больше не поручает, с доски уходят (взятые остаются)
	quest_board = quest_board.filter(func(q: Dictionary) -> bool:
		var by := _npc_by_id(String(q.get("npc", "")))
		return by.is_empty() or q.has("own") or (by["kinds"] as Array).has(String(q["kind"])))
	# старые задания с доски — тому, кто такие даёт (или убрать)
	for q: Dictionary in quest_board.duplicate():
		if not q.has("npc"):
			var who := {}
			for n: Dictionary in village_npcs:
				if String(n["at"]) == "" and (n["kinds"] as Array).has(String(q["kind"])):
					who = n
			if who.is_empty():
				if not wd.village_board:
					quest_board.erase(q)
			else:
				q["npc"] = who["id"]
				q["giver"] = _npc_name(who)
	for n: Dictionary in village_npcs:
		var kinds: Array = n["kinds"]
		# у жителей других деревень дела придумываются, только когда с ними заговорили: их бывает больше сотни
		if kinds.is_empty() or (String(n["at"]) != "" and not String(n["id"]) in [_talk_npc_id, _quest_npc]):
			continue
		var tries := 0
		while quest_board.filter(func(o: Dictionary) -> bool: return String(o.get("npc", "")) == String(n["id"])).size() < wd.npc_offers and tries < 20:
			tries += 1
			var q := _new_quest(kinds)
			if q.is_empty() or not kinds.has(String(q["kind"])):
				continue
			var same := false
			for o: Dictionary in quest_board + quests:
				if _quest_text(o) == _quest_text(q) or (String(o["kind"]) == String(q["kind"]) and o.get("mob", o.get("mat", o.get("loc"))) == q.get("mob", q.get("mat", q.get("loc")))):
					same = true
			if same:
				continue
			q["npc"] = n["id"]
			q["giver"] = _npc_name(n)
			quest_board.append(q)

# кому сдавать: имя жителя («Мила»), без ремесла; задание с доски — «на доске»
func _quest_giver_name(q: Dictionary) -> String:
	var n := _npc_by_id(String(q.get("npc", "")))
	if not n.is_empty():
		return String(n["name"])
	var g := String(q.get("giver", ""))
	return g.get_slice(",", 0) if g != "" else "у доски"

func _quest_giver_text(q: Dictionary) -> String:
	if q.has("npc"):
		return "Просит %s" % String(q.get("giver", ""))
	var g := String(q.get("giver", ""))
	return ("Просит деревня %s" % g) if g != "" else ""

func _quest_can_turn(q: Dictionary) -> bool:
	if q.has("elder"):
		return false   # просьба старосты — сдаётся ему самому (_elder_deed)
	if _quest_at_board and not q.has("npc"):
		return true
	# задание с доски, а досок в мире нет (village_board выкл.) — сдаётся любому жителю с заданиями
	if not q.has("npc") and _quest_npc != "" and not _wdef().village_board:
		return true
	if _quest_npc != "" and String(q.get("npc", "")) == _quest_npc:
		return true
	# житель пропал (мир другой) — сдать можно любому, кто даёт задания, или у доски
	if q.has("npc") and _npc_by_id(String(q["npc"])).is_empty() and (_quest_npc != "" or _quest_at_board):
		return true
	return false

func _quest_where_turn(q: Dictionary) -> String:
	if q.has("elder"):
		return "Вернись к старосте деревни."
	if q.has("npc"):
		return "Отнеси: %s." % String(q.get("giver", "")) if not _npc_by_id(String(q["npc"])).is_empty() else "Сдай любому жителю с заданиями."
	return "Сдай у доски заданий в любой деревне." if _wdef().village_board else "Сдай любому жителю с заданиями."

func _talk_npc(it: Dictionary) -> void:
	var n := _npc_by_id(String(it.get("npc", "")))
	if n.is_empty():
		return
	_story_event(0, String(n["role"]))
	match String(n["role"]):
		"smith":
			_open_smith(n)
		"keeper":   # сидит в кругу, а не за стойкой: у неё так же отдыхают и берут путь
			_open_tavern()
		_:
			var ready := quests.any(func(q: Dictionary) -> bool: return bool(q.get("done", false)) and String(q.get("npc", "")) == String(n["id"]))
			if talk_ui == null:
				_open_quests(1 if ready else 0, false, String(n["id"]))
				return
			_talk_npc_id = String(n["id"])
			_set_scr("talk")
			talk_ui.speed = _wdef().npc_type_speed
			_talk_face(n)
			# сдать — обычное окно заданий (там видно всё взятое); новые — разговором
			_talk_step("done" if ready else "hello")

func _talk_face(n: Dictionary) -> void:
	if talk_ui.has_method("portrait"):
		var pic := _talk_picture(n)
		talk_ui.portrait((pic if pic != null else _talk_portrait(n)) if _wdef().npc_portrait else null, _wdef().npc_portrait_size,
			pic != null and _wdef().npc_portrait_pixel)

# ───── РАЗГОВОР С ЖИТЕЛЕМ (scenes/ui/npc_dialog.tscn) ─────
# hello: приветствие жителя → ask: вопрос и выбор заданий → карточка задания → thanks. Тексты — world.tres «Жители деревни».
var talk_ui: Control = null
var _talk_npc_id := ""
var _talk_state := ""
var _talk_offers: Array = []
var _talk_q := {}

# портрет: копия модели жителя в своём маленьком мире (SubViewport, прозрачный фон), камера — от груди до макушки
var _pt_vp: SubViewport = null
func _talk_portrait(n: Dictionary) -> Texture2D:
	var src: Node3D = n.get("model")
	if src == null or not is_instance_valid(src):
		return null
	var wd := _wdef()
	_pt_vp = _model_portrait(_pt_vp, src, int(wd.npc_portrait_size), wd.npc_portrait_zoom, wd.npc_portrait_turn)
	return _pt_vp.get_texture()

# портрет из 3D-модели: копия модели в своём маленьком мире (SubViewport, прозрачный фон), камера — от груди до макушки.
# vp — уже созданное окно (или null — создать). Им пользуются разговор с жителем и портрет героя в углу.
func _model_portrait(vp: SubViewport, src: Node3D, px: int, zoom: float, turn: float) -> SubViewport:
	var _pt_vp := vp
	if _pt_vp == null:
		_pt_vp = SubViewport.new()
		_pt_vp.own_world_3d = true
		_pt_vp.transparent_bg = true
		_pt_vp.msaa_3d = Viewport.MSAA_4X
		add_child(_pt_vp)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_CLEAR_COLOR
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
		env.environment.ambient_light_energy = 0.7
		_pt_vp.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-35, 25, 0)
		sun.light_energy = 1.1
		_pt_vp.add_child(sun)
		var floor_b := StaticBody3D.new()
		var fs := CollisionShape3D.new()
		var fb := BoxShape3D.new()
		fb.size = Vector3(20, 1, 20)
		fs.shape = fb
		fs.position.y = -0.5
		floor_b.add_child(fs)
		_pt_vp.add_child(floor_b)
		var c := Camera3D.new()
		c.name = "Cam"
		c.fov = 30.0
		_pt_vp.add_child(c)
	_pt_vp.size = Vector2i(px, px) * 2
	_pt_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var old := _pt_vp.get_node_or_null("Model")
	if old != null:
		_pt_vp.remove_child(old)
		old.queue_free()
	var m := src.duplicate() as Node3D
	m.name = "Model"
	_pt_vp.add_child(m)
	m.transform = Transform3D(Basis.from_scale(src.scale), Vector3.ZERO)
	var front := 1.0 if bool(m.get("front_z")) else -1.0
	m.rotation.y = deg_to_rad(turn) + (0.0 if front > 0.0 else PI)
	m.set_process(true)           # скелет живёт как у жителя (стоит, дышит); пол — в маленьком мире портрета
	# поза — как у жителя сейчас (стоит, руки опущены), а не исходная поза скелета
	var sk0 := src.find_children("*", "Skeleton3D", true, false)
	var sk1 := m.find_children("*", "Skeleton3D", true, false)
	if not sk0.is_empty() and not sk1.is_empty():
		var a := sk0[0] as Skeleton3D
		var b2 := sk1[0] as Skeleton3D
		for bi in mini(a.get_bone_count(), b2.get_bone_count()):
			b2.set_bone_pose(bi, a.get_bone_pose(bi))
	# рост модели — по её кубикам
	var top := 1.8 * src.scale.y
	var ab := AABB()
	var first := true
	for vi: Node in m.find_children("*", "VisualInstance3D", true, false):
		var v := vi as VisualInstance3D
		if v is Light3D or not v.visible:
			continue
		var b := v.global_transform * v.get_aabb()   # модель стоит в начале координат — это и есть высота над ступнями
		if first:
			ab = b
			first = false
		else:
			ab = ab.merge(b)
	if not first:
		top = ab.end.y
	var span := top * 0.42 / maxf(0.2, zoom)   # от груди до макушки
	var mid := top - span * 0.5 + top * 0.03
	var cam := _pt_vp.get_node("Cam") as Camera3D
	var dist := span * 0.5 / tan(deg_to_rad(cam.fov * 0.5))
	cam.global_transform = Transform3D(Basis(), Vector3(0, mid, dist)).looking_at(Vector3(0, mid, 0), Vector3.UP)
	return _pt_vp

# своя картинка портрета из файла жителя: его пола, нет — другого, потом npc_pic_any из world.tres
func _talk_picture(n: Dictionary) -> Texture2D:
	var wd := _wdef()
	if not wd.npc_portrait_pictures:
		return null
	var d: VillagerDef = n.get("def")
	if d != null:
		var pics := [d.picture_f, d.picture_m] if bool(n.get("female", false)) else [d.picture_m, d.picture_f]
		for t: Texture2D in pics:
			if t != null:
				return t
	return wd.npc_pic_any

# портрет героя в рамке слева вверху из его модели (когда у класса нет картинки portrait)
var _hp_want := false
var _hp_vp: SubViewport = null
var _hp_dirty := true
func _hero_portrait_tick() -> void:
	if not CFG.hero_portrait or not _hp_want or not _hp_dirty or tp_root == null or not is_instance_valid(tp_root):
		return
	var m := tp_root.get_node_or_null("Model") as Node3D
	if m == null or not m.has_method("drive"):
		return
	_hp_dirty = false
	_hp_vp = _model_portrait(_hp_vp, m, int(CFG.hero_portrait_px), CFG.hero_portrait_zoom, CFG.hero_portrait_turn)
	var c := _hp_vp.get_node_or_null("Model") as Node3D
	if c != null:
		c.visible = true
	if hud_ui.has_method("set_portrait"):
		hud_ui.set_portrait(_hp_vp.get_texture())

func _talk_who() -> String:
	var n := _npc_by_id(_talk_npc_id)
	return _npc_name(n) if not n.is_empty() else ""

func _talk_step(st: String) -> void:
	_talk_state = st
	var wd := _wdef()
	var n := _npc_by_id(_talk_npc_id)
	match st:
		"hello":
			var hi := _npc_hello(n)
			var vd: VillagerDef = n.get("def")
			if vd != null and hi == vd.hello and not vd.more_words.is_empty():
				hi = ([vd.hello] + vd.more_words).pick_random()
			talk_ui.say(_talk_who(), hi if hi != "" else wd.npc_ask)
		"done":
			talk_ui.say(_talk_who(), _story().say_done if _story() != null and _story().enabled and _story().say_done != "" else wd.npc_done)
		"ask":
			# пока не сдано прежнее задание этого жителя (или руки заняты — лимит взятых) — новых не даёт
			if quests.any(func(q: Dictionary) -> bool: return String(q.get("npc", "")) == _talk_npc_id) or quests.size() >= wd.quests_active:
				_talk_state = "bye"
				talk_ui.say(_talk_who(), wd.npc_busy)
				return
			_own_quest_sync(n)
			# новые задания у жителя — только если у него не осталось ни одного (после взятия лишние не всплывают)
			if not quest_board.any(func(o: Dictionary) -> bool: return String(o.get("npc", "")) == _talk_npc_id):
				_fill_board()
			_talk_offers = quest_board.filter(func(o: Dictionary) -> bool: return String(o.get("npc", "")) == _talk_npc_id)
			if _talk_offers.is_empty():
				_talk_state = "bye"
				talk_ui.say(_talk_who(), wd.npc_none)
				return
			var ch: Array = []
			for q: Dictionary in _talk_offers:
				ch.append(_quest_name(q))
			ch.append(wd.npc_bye)
			talk_ui.say(_talk_who(), wd.npc_ask_one if _talk_offers.size() == 1 else wd.npc_ask, ch)
		"thanks":
			talk_ui.say(_talk_who(), wd.npc_thanks)

func _talk_next() -> void:
	match _talk_state:
		"hello":
			# просто житель, дел у него нет — поздоровались и всё
			var n := _npc_by_id(_talk_npc_id)
			if not n.is_empty() and (n["kinds"] as Array).is_empty():
				_own_quest_sync(n)
				if not (quest_board + quests).any(func(q: Dictionary) -> bool: return String(q.get("npc", "")) == _talk_npc_id):
					_talk_close()
					return
			_talk_step("ask")
		"done":
			_talk_close()
			_open_quests(1, false, _talk_npc_id)
		_:
			_talk_close()

func _talk_choice(i: int) -> void:
	if _talk_state != "ask":
		return
	if i < 0 or i >= _talk_offers.size():
		_talk_close()
		return
	_talk_q = _talk_offers[i]
	var wd := _wdef()
	talk_ui.card(_quest_card(_talk_q), quests.size() < wd.quests_active, "")

func _talk_accept() -> void:
	var q := _talk_q
	if q.is_empty() or not quest_board.has(q) or quests.size() >= _wdef().quests_active:
		return
	quest_board.erase(q)
	quests.append(q)
	_quest_took(q)
	_story_event(3)
	Audio.play("quest_take")
	_quest_hud()
	_hero_save()
	_talk_step("thanks")

func _talk_close() -> void:
	if talk_ui != null:
		talk_ui.hide()
	if _pt_vp != null:
		_pt_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_talk_state = ""
	_set_scr("play")

# карточка задания: название, кто просит, просьба, что сделать, что принести, награда
func _quest_card(q: Dictionary) -> Dictionary:
	var task := ""
	var bring := ""
	match String(q["kind"]):
		"hunt": task = "Убить: %s — %d" % [_enemy_title(q["mob"]), int(q["need"])]
		"gather":
			task = "Собрать и принести"
			bring = "%s ×%d  (в сумке сейчас %d)" % [_mat_title(String(q["mat"])), int(q["need"]), _mat_count(String(q["mat"]))]
		"clear": task = "Пройти пещеру «%s» до самого конца" % String(q["title"])
		"delve": task = "Спуститься в «%s» до этажа %d" % [String(q["title"]), int(q["need"])]
	if q.has("lvl"):
		task += "\nСложность: ур. %d" % int(q["lvl"])
	task += "\n" + _quest_where_turn(q)
	return {"title": _quest_name0(q), "giver": _quest_giver_text(q), "ask": "«%s»" % _quest_desc(q).replace("\n", " "),
		"task": task, "bring": bring, "reward": "%d золота%s" % [int(q["gold"]), _xp_txt(_xp_worth("quest", int(q["xp"])), " · ")]}

var _smith_npc := {}
func _open_smith(n: Dictionary) -> void:
	if tavern_ui == null:
		return
	_smith_npc = n
	_set_scr("tavern")
	_refresh_smith()

func _refresh_smith() -> void:
	_tavern_actions.clear()
	var sr := _smith_row()
	sr["text"] = String(sr["text"]).trim_prefix("Кузнец: ")
	_tavern_actions.append(["smith", {}])
	var rows: Array = [sr]
	call("_forge_rows", rows)
	tavern_ui.show_tavern(_npc_name(_smith_npc),
		"«%s»  ·  золото %d" % [_npc_hello(_smith_npc), int(sv.get("gold", 0))], "", rows)

# жители смотрят на героя, когда он рядом
var _npc_t := 0.0
func _npc_tick(delta: float) -> void:
	_people_near(delta)
	var la := _wdef().npc_look_at
	if la <= 0.0:
		return
	_people_tick(_people_live, la, delta)
	if surface:
		_people_tick(village_npcs, la, delta)

func _people_tick(who: Array, la: float, delta: float) -> void:
	# поворот к герою — каждый кадр (раньше 10 раз в секунду: выглядело как «слоу фпс»)
	var pp := player.global_position
	for n: Dictionary in who:
		var mv: Variant = n.get("model")
		if mv == null or not is_instance_valid(mv):
			continue
		var m: Node3D = mv
		var d := pp - (n["node"] as Node3D).global_position
		var dist := Vector2(d.x, d.z).length()
		m.set_process(dist < 60.0)   # дальних ног не считать
		var face: Vector3 = n["face"]
		var want := atan2(face.x, face.z)
		if dist < (minf(la, 2.4) if n.get("sit", false) else la) and not n.get("walk", false):   # кто сидит в кругу, отвлекается, только если подойти вплотную
			want = atan2(d.x, d.z)
		if not bool(m.get("front_z")):
			want += PI
		m.rotation.y = lerp_angle(m.rotation.y, want, 1.0 - exp(-delta * 4.0))

# ───── ТАВЕРНА ─────

func _open_tavern(tab := "") -> void:
	if tavern_ui == null:
		return
	_set_scr("tavern")
	_refresh_tavern(tab)

# кто принимает вместо хозяина таверны (12o_girl.gd); пусто — он сам
func _inn_host() -> Dictionary:
	return {}

func _refresh_tavern(tab := "") -> void:
	var wd := _wdef()
	_tavern_actions.clear()
	var rows: Array = []
	_quest_hud()
	var ready := quests.filter(func(q: Dictionary) -> bool: return bool(q.get("done", false))).size()
	var host := _inn_host()
	var npcs := not host.is_empty() or not village_npcs.is_empty() and surface and Vector2(_cell_of(player.global_position) - village_cell).length() < 20.0
	if not npcs:
		rows.append({"text": "Задания: на доске %d, взято %d из %d%s" % [quest_board.size(), quests.size(), wd.quests_active, (", готово к сдаче: %d" % ready) if ready > 0 else ""], "button": "Открыть", "enabled": true})
		_tavern_actions.append(["quests", {}])
	if tab != "board" and not npcs:
		var sr := _smith_row()
		if not sr.is_empty():
			rows.append(sr)
			_tavern_actions.append(["smith", {}])
			call("_forge_rows", rows)
	var info := ("Уровень %d · " % level if _lv_on() else "") + "золото %d · HP %d/%d · взято заданий %d из %d" % [
		int(sv.get("gold", 0)), int(player_hp), int(max_hp), quests.size(), wd.quests_active]
	if tab != "board":
		# путь между спасёнными деревнями (и домой)
		for vz: Dictionary in _travel_spots():
			if Vector2(_cell_of(player.global_position) - (vz["cell"] as Vector2i)).length() > 12.0:
				rows.append({"text": "Путь: %s" % vz["name"], "button": "Идти", "enabled": true})
				_tavern_actions.append(["travel", vz])
	var rest := "" if tab == "board" else ("Отдохнуть: HP и MP полностью (%d зол.)" % wd.rest_cost if not _circle_on() else wd.circle_rest)
	var kp := host if not host.is_empty() else _npc_of_role("keeper") if npcs else {}
	if not kp.is_empty() and tab != "board":
		info = "«%s»  ·  %s" % [_npc_hello(kp), info]
		tavern_ui.show_tavern(_npc_name(kp), info, rest, rows)
	else:
		tavern_ui.show_tavern("Доска заданий" if tab == "board" else tavern_title, info, rest, rows)
	tavern_title = _wdef().inn_name

func _tavern_action(i: int) -> void:
	if i < 0 or i >= _tavern_actions.size():
		return
	var a: Array = _tavern_actions[i]
	var q: Dictionary = a[1]
	match String(a[0]):
		"take":
			if quests.size() < _wdef().quests_active:
				quest_board.erase(q)
				quests.append(q)
				_quest_took(q)
		"quests":
			tavern_ui.hide()
			_open_quests(1 if quests.any(func(x: Dictionary) -> bool: return bool(x.get("done", false))) else 0, true)
			return
		"smith":
			_smith_upgrade()
		"forge":
			tavern_ui.hide()
			call("_craft_open", true)
			return
		"travel":
			var gate: Vector2i = q["gate"]
			var gp := _cc(gate)
			player.global_position = Vector3(gp.x, _surf_raw(gp.x, gp.z) + 1.0, gp.z)
			player.velocity = Vector3.ZERO
			fall_peak = player.global_position.y
			_set_scr("play")
			_title(String(q["name"]), 2.5)
			_hero_save()
			return
		"turn_in":
			if bool(q.get("done", false)):
				quests.erase(q)
				sv["gold"] = int(sv.get("gold", 0)) + int(q["gold"])
				_log_reward("quest", _quest_name0(q), _quest_reward_text(q))
				_gain_xp(int(q["xp"]), "quest", _quest_name0(q), true)
				_own_quest_done(q)
				_fill_board()
	_quest_hud()
	_hero_save()
	if not _smith_npc.is_empty() and String(a[0]) == "smith":
		_refresh_smith()
		return
	_refresh_tavern("board" if not tavern_ui.get_node("%Rest").visible else "")

# ───── КУЗНЕЦ: оружие в руке +1 за золото ─────

func _smith_cost(w: Dictionary) -> int:
	var wd := _wdef()
	return int(round(float(wd.smith_cost) * pow(wd.smith_growth, float(int(w.get("plus", 0))))))

func _smith_row() -> Dictionary:
	var wd := _wdef()
	var w := _weapon()
	if not w.has("slot") or not inv.has(w):
		return {"text": "Кузнец: возьми оружие в руку, и он его заточит", "button": "", "enabled": false}
	var pl := int(w.get("plus", 0))
	if pl >= wd.smith_max:
		return {"text": "Кузнец: «%s» заточено до предела" % String(w["name"]), "button": "", "enabled": false}
	var cost := _smith_cost(w)
	var nd := float(w["dmg"]) * (1.0 + wd.smith_dmg)
	return {"text": "Кузнец: «%s» → +%d, урон %.1f → %.1f\n   цена: %d зол." % [String(w["name"]), pl + 1, float(w["dmg"]), nd, cost],
		"button": "Заточить", "enabled": int(sv.get("gold", 0)) >= cost}

func _smith_upgrade() -> void:
	var wd := _wdef()
	var w := _weapon()
	if not w.has("slot") or not inv.has(w):
		return
	var pl := int(w.get("plus", 0))
	var cost := _smith_cost(w)
	if pl >= wd.smith_max or int(sv.get("gold", 0)) < cost:
		return
	sv["gold"] = int(sv.get("gold", 0)) - cost
	w["plus"] = pl + 1
	w["dmg"] = snappedf(float(w["dmg"]) * (1.0 + wd.smith_dmg), 0.1)
	var base := String(w.get("base_name", w["name"]))
	w["base_name"] = base
	w["name"] = "%s +%d" % [base, pl + 1]
	_log("Заточено: %s (урон %.1f)" % [String(w["name"]), float(w["dmg"])], Color(1.0, 0.8, 0.45))
	_recalc()

func _tavern_rest() -> void:
	var cost := _wdef().rest_cost if not _circle_on() else 0   # посидеть в кругу ничего не стоит
	if int(sv.get("gold", 0)) < cost:
		_log("Не хватает золота на отдых (нужно %d)" % cost, Color(1.0, 0.6, 0.5))
		return
	sv["gold"] = int(sv.get("gold", 0)) - cost
	player_hp = max_hp
	mana = max_mana
	stamina = MAX_STAMINA
	timed.clear()
	_needs_full()
	_recalc()
	_log("Отдых: HP, MP, тепло и бодрость полные", Color(0.7, 1.0, 0.7))
	_hero_save()
	if tavern_ui != null and tavern_ui.visible:
		_refresh_tavern()

# ───── ОКНО ЗАДАНИЙ: доска / взятые / журнал ─────

func _open_quests(tab: int, at_board: bool, npc := "") -> void:
	if quest_ui == null:
		return
	# J (не у жителя и не у доски): только взятые и сданные — вкладки «Доска» нет
	if not at_board and npc == "" and tab == 0:
		tab = 1
	_quest_tab = tab
	_quest_at_board = at_board
	_quest_npc = npc
	if npc != "":
		_fill_board()
		_own_quest_sync(_npc_by_id(npc))
	if at_board:
		_fill_board()
	for q: Dictionary in quest_board + quests:   # доска заполнилась до деревень — дать заказчика
		if String(q.get("giver", "")) == "" and not surf_villages.is_empty() and not q.has("npc"):
			q["giver"] = String((surf_villages[randi() % surf_villages.size()] as Dictionary).get("name", ""))
	_set_scr("quests")
	quest_ui.show()
	_refresh_quests()

func _close_quests() -> void:
	if quest_ui != null:
		quest_ui.hide()
	_set_scr("play")
	_hero_save()

func _refresh_quests(keep := false) -> void:
	if quest_ui == null:
		return
	var wd := _wdef()
	_quest_hud()
	var rows: Array = []
	var here := _quest_at_board or _quest_npc != ""
	var nn := _npc_by_id(_quest_npc)
	quest_ui.call("set_tab0", (String(nn["name"]) if not nn.is_empty() else "Доска"))
	if quest_ui.has_method("set_tab0_shown"):
		quest_ui.call("set_tab0_shown", here)
	if not here and _quest_tab == 0:
		_quest_tab = 1
	match _quest_tab:
		0:
			_board_view.clear()
			for q: Dictionary in quest_board:
				if _quest_npc != "" and String(q.get("npc", "")) != _quest_npc:
					continue
				if _quest_npc == "" and _quest_at_board and q.has("npc"):
					continue
				_board_view.append(q)
				rows.append({"title": _quest_name(q), "giver": String(q.get("giver", "")), "giver_text": _quest_giver_text(q), "desc": _quest_desc(q),
					"progress": -1.0, "progress_text": "", "reward": "Награда: " + _quest_reward_text(q),
					"can_take": here and quests.size() < wd.quests_active})
		1:
			var st := _story_row()
			if not st.is_empty():
				rows.append({"head": "Сюжет"})
				rows.append(st)
				var rp: Dictionary = call("_rope_row")
				if not rp.is_empty():
					rows.append(rp)
				if not quests.is_empty():
					rows.append({"head": "Просьбы жителей"})
			for qi in quests.size():
				var q: Dictionary = quests[qi]
				var p := _quest_progress_of(q)
				var done := bool(q.get("done", false))
				var can := done and _quest_can_turn(q)
				rows.append({"title": _quest_name(q), "giver": String(q.get("giver", "")), "giver_text": _quest_giver_text(q), "desc": _quest_desc(q) + ("" if can or not done else "\n\n[color=#9f9]Готово! %s[/color]" % _quest_where_turn(q)),
					"progress": float(p[0]), "progress_text": String(p[1]), "reward": "Награда: " + _quest_reward_text(q),
					"done": done, "can_turn": can, "can_abandon": true, "at": qi})
		2:
			var was := _story_passed()
			if not was.is_empty():
				rows.append({"head": "Сюжет"})
				rows.append_array(was)
				if not quest_log.is_empty():
					rows.append({"head": "Просьбы жителей"})
			for e: Dictionary in quest_log:
				rows.append({"title": String(e.get("title", "")), "giver": String(e.get("giver", "")), "desc": String(e.get("desc", "")),
					"progress": -1.0, "reward": "Получено: " + String(e.get("reward", "")), "done": true})
	var info := "Золото %d · взято %d из %d" % [int(sv.get("gold", 0)), quests.size(), wd.quests_active]
	if quests.size() >= wd.quests_active and _quest_tab == 0:
		info += " · больше взять нельзя: сдай или брось одно из взятых"
	if not here:
		info += " · брать и сдавать — у жителей деревни" if not village_npcs.is_empty() else " · брать и сдавать — у доски заданий в деревне"
	elif not nn.is_empty() and _npc_hello(nn) != "" and _quest_tab == 0:
		info = "«%s»  ·  %s" % [_npc_hello(nn), info]
	quest_ui.show_quests(_quest_tab, rows, info, keep)

func _quest_action(what: String, i: int) -> void:
	match what:
		"take":
			if _quest_tab == 0 and i >= 0 and i < _board_view.size() and (_quest_at_board or _quest_npc != "") and quests.size() < _wdef().quests_active:
				var q: Dictionary = _board_view[i]
				quest_board.erase(q)
				quests.append(q)
				_quest_took(q)
				_story_event(3)
				Audio.play("quest_take")
		"turn_in":
			if _quest_tab == 1 and i >= 0 and i < quests.size() and _quest_can_turn(quests[i]):
				var q: Dictionary = quests[i]
				_quest_hud()
				if bool(q.get("done", false)):
					if String(q["kind"]) == "gather":
						_mat_take(String(q["mat"]), int(q["need"]))
					quests.erase(q)
					sv["gold"] = int(sv.get("gold", 0)) + int(q["gold"])
					_log_reward("quest", _quest_name0(q), _quest_reward_text(q))
					Audio.play("quest_turn_in")
					_story_event(4)
					_gain_xp(int(q["xp"]), "quest", _quest_name0(q), true)
					_own_quest_done(q)
					quest_log.push_front({"title": _quest_name(q), "giver": String(q.get("giver", "")), "desc": _quest_desc(q), "reward": _quest_reward_text(q)})
					if quest_log.size() > 50:
						quest_log.resize(50)
					_fill_board()
		"abandon":
			if _quest_tab == 1 and i >= 0 and i < quests.size():
				var q: Dictionary = quests[i]
				quests.erase(q)
				_log("Задание брошено: %s" % _quest_name(q), Color(0.8, 0.75, 0.7))
	_quest_hud()
	_hero_save()
	_refresh_quests(true)

func _close_tavern() -> void:
	_smith_npc = {}
	if tavern_ui != null:
		tavern_ui.hide()
	_set_scr("play")

# окно создания героя: земля достраивается, трава стоит вокруг камеры, облака плывут. Времени, врагов и заданий нет
func _create_world_tick(delta: float) -> void:
	_surf_stream(delta)
	_stars_follow()
	_sky_follow()
	var wd := _wdef()
	if is_instance_valid(clouds_root) and wd.anime_clouds and wd.cloud_layout == 0:
		var cp := cam.global_position
		clouds_root.global_position = Vector3(cp.x, 0.0, cp.z)
		clouds_root.rotation.y += delta * wd.cloud_speed / maxf(wd.cloud_ring * 1.3, 1.0)

func _world_tick(delta: float) -> void:
	if world_on and scr == "create":
		_create_world_tick(delta)   # игра стоит, а мир за окном создания героя живёт
		return
	if not world_on or not _live():
		return
	_surf_stream(delta)
	_packs_tick(delta)
	_story_tick(delta)
	_npc_tick(delta)
	_needs_tick(delta)
	_night_tick(delta)
	_cave_tunnel_tick(delta)
	_explore_tick(delta)
	call("_finds_tick", delta)
	call("_captured_tick", delta)
	call("_goals_tick", delta)
	_day_tick(delta)
	_weather_tick(delta)
	_climate_air_tick(delta)
	_stars_follow()
	_sky_follow()
	_rays_tick(delta)
	_rainbow_tick(delta)
	_smog_tick(delta)
	call("_sand_tick", delta)
	_surf_hot(delta)
	if is_instance_valid(clouds_root):
		var wdc := _wdef()
		if wdc.anime_clouds and wdc.cloud_layout == 0:
			# кольцо облаков идёт за камерой и медленно поворачивается
			var cp := cam.global_position
			clouds_root.global_position = Vector3(cp.x, 0.0, cp.z)
			clouds_root.rotation.y += delta * wdc.cloud_speed / maxf(wdc.cloud_ring * 1.3, 1.0)   # кольцо плывёт по кругу
		else:
			# россыпью: каждое облако плывёт по x и за краем карты возвращается с другой стороны
			var span := float(MAP_W) * CELL + 120.0
			for ch in clouds_root.get_children():
				var n3 := ch as Node3D
				n3.position.x += delta * wdc.cloud_speed
				if n3.position.x > span - 60.0:
					n3.position.x -= span
		if _cirrus_mat != null and _dn_t >= 0.19:   # перистые сами не освещаются: яркость — по солнцу, 5 раз в секунду
			var sn := _day_sun()
			if sn != null:
				_cirrus_mat.set_shader_parameter("light", clampf(sn.light_energy / 2.0, 0.12, 1.0))
	_crystal_tick(delta)
	if is_instance_valid(mill_blades):
		mill_blades.rotate_object_local(Vector3.FORWARD, delta * 0.6)
	_autosave_t += delta
	if _autosave_t > 60.0:
		_autosave_t = 0.0
		_hero_save()


# ───── ДЕНЬ И НОЧЬ, ФАКЕЛЫ, КОСТРЫ ─────
var day_time := 0.3            # 0 — полночь, 0.25 — рассвет, 0.5 — полдень, 0.75 — закат
var torches := 8
var placed_lights: Array = []  # поставленные на надмире факелы и костры: [вид, x, y, z]
var _own_lights: Array = []    # они же и огни в пещере, как стоят на сцене: {kind, pos, node}; убирает 12m3_take_light.gd
@onready var tavern_title := _wdef().inn_name
var _dn_env: Environment
var _dn_base := {}
var _was_night := false
var _dn_t := 0.0

func _cycle() -> DayCycleDef:
	var wd := _wdef()
	if _dc_default == null:
		_dc_default = load("res://config/day_cycle.tres") as DayCycleDef
		if _dc_default == null:
			_dc_default = DayCycleDef.new()
	return _dc_default

var _dc_default: DayCycleDef
var _atmo := {}          # текущие погода и свет биома (плавно догоняют нужные)
var _sky_mix: Array = [] # чьё сейчас небо: [биом, биом земли под ним, доля]. Перешла границу — доли плавно перетекают
var sky_show: SurfaceBiomeDef = null   # пульт показывает небо этого биома (P → «Мир» → «★ Небо и туман биомов»)…
var sky_show_t := 0.5                  # …в этот час; настоящие часы и место героя не меняются

# какая фаза из day_cycle сейчас действует (для подсказки при F7)
func _phase_name() -> String:
	var dc := _cycle()
	var t := day_time
	if t < dc.dawn_start or t >= dc.night_start: return "ночь"
	if t < dc.dawn: return "ночь → рассвет"
	if t < dc.day_start: return "рассвет → день"
	if t < dc.dusk_start: return "день"
	if t < dc.dusk: return "день → закат"
	return "закат → ночь"

func _is_night() -> bool:
	var dc := _cycle()
	return day_time < dc.dawn or day_time > dc.dusk

# насколько ночь уже страшная: 0 — день, с заката (dusk) растёт, полная с night_start до dawn_start, к рассвету (dawn) снова 0
func _night_dread() -> float:
	var dc := _cycle()
	var t := day_time
	if t > dc.dusk:
		return clampf((t - dc.dusk) / maxf(0.001, dc.night_start - dc.dusk), 0.0, 1.0)
	if t < dc.dawn:
		return clampf((dc.dawn - t) / maxf(0.001, dc.dawn - dc.dawn_start), 0.0, 1.0)
	return 0.0

# фаза в виде словаря значений; use_scene — из surface_env и солнца сцены
func _phase_vals(ph: DayPhaseDef) -> Dictionary:
	var out := _phase_vals0(ph)
	# облака: свои цвета фазы (clouds_own) или общие из world.tres
	var wd := _wdef()
	var own := ph != null and not ph.use_scene and ph.clouds_own
	out["cl"] = ph.cloud_lit if own else wd.cloud_lit
	out["cs"] = ph.cloud_shade if own else wd.cloud_shade
	out["cw"] = ph.cloud_warm if own else wd.cloud_warm
	out["cb"] = ph.cloud_bright if own else wd.cloud_bright
	var real := ph != null and not ph.use_scene
	out["cf"] = ph.cloud_flat if real else 0.0
	out["cft"] = ph.cloud_flat_top if real else Color(0.36, 0.4, 0.6)
	out["cfb"] = ph.cloud_flat_bottom if real else Color(0.16, 0.18, 0.32)
	out["st"] = ph.stars if real else 0.0
	out["ca"] = ph.cloud_alpha if real else 1.0
	out["mw"] = ph.milky_way if real else 0.0
	out["rays"] = ph.sun_rays if real else 0.5
	return out

func _phase_vals0(ph: DayPhaseDef) -> Dictionary:
	if ph == null or ph.use_scene:
		return {"top": _dn_base.get("top", Color(0.3, 0.5, 0.9)), "hor": _dn_base.get("hor", Color(0.6, 0.75, 1)),
			"ghor": _dn_base.get("ghor", Color(0.6, 0.75, 1)), "gbot": _dn_base.get("gbot", Color(0.3, 0.4, 0.6)),
			"bg": _dn_base["bg"], "fog": _dn_base["fog"], "fogd": 1.0, "fsky": _dn_base["fsky"],
			"fnear": _dn_base["fdb"], "ffar": 0.0, "fcur": _dn_base["fdc"], "fen": _dn_base["fen"], "flow": 0.0, "ftop": 4.0,
			"ambc": _dn_base["ambc"], "amb": _dn_base["amb"], "sunc": _dn_base["sun_c"], "sun": _dn_base["sun_e"],
			"elev": _dn_base["elev"], "exp": _dn_base["exp"]}
	return {"top": ph.sky_top, "hor": ph.sky_horizon, "ghor": ph.ground_horizon, "gbot": ph.ground_bottom,
		"bg": ph.sky_energy, "fog": ph.fog_color, "fogd": ph.fog_amount, "fsky": ph.fog_sky_affect,
		"fnear": ph.fog_near, "ffar": ph.fog_far, "fcur": ph.fog_curve, "fen": ph.fog_energy, "flow": ph.fog_low, "ftop": ph.fog_low_top,
		"ambc": ph.ambient_color, "amb": ph.ambient_energy, "sunc": ph.sun_color, "sun": ph.sun_energy,
		"elev": ph.sun_height, "exp": ph.exposure}

func _mix_vals(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	var out := {}
	for key: String in a:
		var va: Variant = a[key]
		out[key] = (va as Color).lerp(b[key], f) if va is Color else lerpf(float(va), float(b[key]), f)
	return out

# час, который сейчас на небе
func _sky_t() -> float:
	return sky_show_t if sky_show != null else day_time

# что сейчас на небе: небо биомов, смешанное по долям
func _day_vals() -> Dictionary:
	var out := {}
	var sum := 0.0
	for m: Array in _sky_mix:
		sum += float(m[2])
		var v := _biome_vals(m[0], m[1])
		out = v if out.is_empty() else _mix_vals(out, v, float(m[2]) / sum)
	return out

# небо биома в этот час: два соседних времени суток и доля между ними
func _biome_vals(here: SurfaceBiomeDef, under: SurfaceBiomeDef) -> Dictionary:
	var dc := _cycle()
	var keys := [[dc.dawn_start, "night"], [dc.dawn, "dawn"], [dc.day_start, "day"],
		[dc.dusk_start, "day"], [dc.dusk, "dusk"], [dc.night_start, "night"]]
	var t := _sky_t()
	if t < float(keys[0][0]) or t >= float(keys[5][0]):
		return _sky_look("night", here, under)
	for i in 5:
		var t0 := float(keys[i][0])
		var t1 := float(keys[i + 1][0])
		if t >= t0 and t < t1:
			var f := clampf((t - t0) / maxf(0.0001, t1 - t0), 0.0, 1.0)
			f = f * f * (3.0 - 2.0 * f)
			return _mix_vals(_sky_look(keys[i][1], here, under), _sky_look(keys[i + 1][1], here, under), f)
	return _sky_look("day", here, under)

# одно время суток (dawn, day, dusk, night) в биоме: общее из day_cycle с оттенками биома или своё, если отмечено.
# В пятне (пустыня, снега) сначала идёт земля под ним, потом оно само; своё у пятна закрывает всё, что под ним
func _sky_look(ph: String, here: SurfaceBiomeDef, under: SurfaceBiomeDef) -> Dictionary:
	var dc := _cycle()
	var base := _phase_vals({"dawn": dc.dawn_phase, "day": dc.day, "dusk": dc.dusk_phase, "night": dc.night}[ph])
	var far := maxf(float(_dn_base["fde"]), _wdef().view_far)   # world.tres → view_far: дымка начинается дальше обычного
	base["ffar"] = far if float(base["ffar"]) <= 0.0 else minf(far, float(base["ffar"]))
	base["ct"] = Color.WHITE
	var out := base.duplicate()
	for b: SurfaceBiomeDef in ([here] if under == here or under == null else [under, here]):
		if b.get(ph + "_own"):
			out = base.duplicate()
			for nm: String in SurfaceBiomeDef.SKY_KEYS:
				out[SurfaceBiomeDef.SKY_KEYS[nm]] = b.get(ph + "_" + nm)
			out["ffar"] = far if float(out["ffar"]) <= 0.0 else minf(far, float(out["ffar"]))
			continue
		out["fog"] = (out["fog"] as Color) * b.fog_tint
		out["fogd"] = float(out["fogd"]) * b.fog_density_mul
		for k in ["top", "hor", "ghor", "gbot"]:
			out[k] = (out[k] as Color) * b.sky_tint
	for k in ["cl", "cs", "cw", "cft", "cfb"]:
		out[k] = (out[k] as Color) * (out["ct"] as Color)
	return out

# чьё небо над героем
func _sky_who() -> Array:
	if sky_show != null:
		return [sky_show, sky_show]
	var pc := _cell_of(player.global_position)
	return [_surf_biome_at(pc), _land_biome(pc)]

# перетекание к небу биома, где герой; f — доля пути за этот раз
func _sky_flow(f: float) -> void:
	var who := _sky_who()
	var mine: Array = []
	for m: Array in _sky_mix:
		m[2] = float(m[2]) * (1.0 - f)
		if m[0] == who[0] and m[1] == who[1]:
			mine = m
	if mine.is_empty():
		mine = [who[0], who[1], 0.0]
		_sky_mix.append(mine)
	mine[2] = float(mine[2]) + f
	_sky_mix = _sky_mix.filter(func(m: Array) -> bool: return is_same(m, mine) or float(m[2]) > 0.002)

# показать небо биома b в час h (0–24), где бы ни стоял герой; null — вернуть настоящее
func _sky_preview(b: SurfaceBiomeDef, h := 12.0) -> void:
	sky_show = b
	sky_show_t = fposmod(h / 24.0, 1.0)
	_sky_now()

# поверх неба биомов: свет биома (а в пятне ещё и земли под ним), погода, серость у захваченных вышек
func _atmo_target() -> Dictionary:
	var out := {"fog": Color(1, 1, 1), "fogd": 1.0, "sky": Color(1, 1, 1), "light": Color(1, 1, 1), "lm": 1.0, "cloud": Color(1, 1, 1), "grey": 0.0}
	var who := _sky_who()
	for r: SurfaceBiomeDef in (who if who[0] != who[1] else [who[0]]):
		out["light"] = (out["light"] as Color) * r.light_tint
		out["lm"] = float(out["lm"]) * r.light_mul
	if sky_show != null:
		return out   # в пульте — чистые цвета биома, без дождя
	# погода (world «Погода»): серое небо, меньше света, гуще туман
	if _wx_active() and _wx_cur != null:
		out["grey"] = _wx_f("sky_grey", 0.0)
		out["fog"] = (out["fog"] as Color) * _wx_c("fog_tint")
		out["fogd"] = float(out["fogd"]) * _wx_f("fog_mul", 1.0)
		out["sky"] = (out["sky"] as Color) * _wx_c("sky_tint")
		out["lm"] = float(out["lm"]) * _wx_f("light_mul", 1.0)
		out["cloud"] = _wx_c("cloud_tint")
	_cap_gloom(out)   # рядом с работающей вышкой серо (12e2_captured.gd)
	return out

# пишет значение суток в окружение/солнце. Если с прошлого кадра его поменяли руками (инспектор Remote
# во время игры) — это новое дневное значение: запоминаем его, а не затираем
var _dn_written := {}
func _dn_put(obj: Object, prop: String, key: String, val: Variant) -> void:
	var wk := "%d:%s" % [obj.get_instance_id(), prop]
	if _dn_written.has(wk):
		var cur: Variant = obj.get(prop)
		var was: Variant = _dn_written[wk]
		var changed: bool = not (cur as Color).is_equal_approx(was) if cur is Color else absf(float(cur) - float(was)) > 0.0005
		if changed and _dn_base.has(key):
			if cur is Color:
				_dn_base[key] = cur
			elif absf(float(was)) > 0.0001:
				_dn_base[key] = float(_dn_base[key]) * float(cur) / float(was)
			else:
				_dn_base[key] = cur
			_dn_written.erase(wk)
			return   # этот кадр — как поставили руками; дальше сутки считают от нового значения
	var now: Variant = obj.get(prop)
	var same: bool = (now as Color).is_equal_approx(val) if now is Color else absf(float(now) - float(val)) < 0.0005
	if not same:
		obj.set(prop, val)   # смена неба заставляет перерисовать отражения неба — пишем только при изменении
	_dn_written[wk] = obj.get(prop)

func _day_sun() -> DirectionalLight3D:
	if is_instance_valid(_surf_look) and _surf_look.get_node_or_null("Sun") is DirectionalLight3D:
		return _surf_look.get_node("Sun")
	return sun if is_instance_valid(sun) else null

# перевести часы (ползунок в пульте): h — час от 0 до 24, небо меняется сразу, даже когда игра на паузе.
# Время остановлено — оно стоит на новом часе, пока day_cycle.tres не перечитают
func _clock_set(h: float) -> void:
	var dc := _cycle()
	if dc.hold_time:
		dc.hold_hour = h
	day_time = fposmod(h / 24.0, 1.0)
	_sky_now()

func _sky_now() -> void:
	_dn_t = 0.0
	_atmo = {}
	_day_tick(0.0)
	_sun_place(10.0)   # солнце — сразу на место, а не плавно
	_rays_dir = Vector3.ZERO   # и лучи тоже
	_rays_k = 1.0
	_rays_tick(0.0)

func _day_tick(delta: float) -> void:
	var wd := _wdef()
	if not _surf_on or _surf_env == null:
		return
	var dc := _cycle()
	if dc.hold_time or time_frozen:
		# время стоит (day_cycle «Настройка света» или F8): свет можно подбирать спокойно
		var want := fmod(dc.hold_hour / 24.0, 1.0) if dc.hold_time else day_time
		if absf(want - day_time) > 0.0001:
			day_time = want
			_dn_t = 0.0
	elif wd.day_night:
		# светлая и тёмная части идут каждая со своей скоростью
		var light_len := clampf(dc.dusk - dc.dawn, 0.05, 0.95)
		var secs := dc.night_minutes * 60.0 / (1.0 - light_len) if _is_night() else dc.day_minutes * 60.0 / light_len
		day_time = fmod(day_time + delta / maxf(1.0, secs), 1.0)
	else:
		day_time = 0.5
	# солнце двигаем каждый кадр (тени ползут плавно); свет и небо — 5 раз в секунду: смена неба дорогая для видеокарты
	_sun_place(delta)
	_dn_t -= delta
	if _dn_t > 0.0 and _dn_env == _surf_env:
		return
	_dn_t = 0.2
	delta = 0.2
	var sn := _day_sun()
	if _dn_env != _surf_env:
		# запоминаем значения окружения и солнца из сцены вида — для фаз с use_scene
		_dn_env = _surf_env
		_dn_base = {"amb": _surf_env.ambient_light_energy, "ambc": _surf_env.ambient_light_color,
			"bg": _surf_env.background_energy_multiplier, "fog": _surf_env.fog_light_color,
			"fde": _surf_env.fog_depth_end, "fdb": _surf_env.fog_depth_begin, "fdc": _surf_env.fog_depth_curve, "fen": _surf_env.fog_light_energy, "fogd": _surf_env.fog_density, "fsky": _surf_env.fog_sky_affect, "exp": _surf_env.tonemap_exposure,
			"sun_e": sn.light_energy if sn != null else 1.0, "sun_c": sn.light_color if sn != null else Color(1, 1, 1),
			"sun_r": sn.rotation if sn != null else Vector3(-0.7, 0, 0)}
		_dn_base["elev"] = rad_to_deg(absf((_dn_base["sun_r"] as Vector3).x))
		var sm := _surf_env.sky.sky_material if _surf_env.sky != null else null
		if sm is ProceduralSkyMaterial:
			var ps := sm as ProceduralSkyMaterial
			_dn_base["top"] = ps.sky_top_color
			_dn_base["hor"] = ps.sky_horizon_color
			_dn_base["ghor"] = ps.ground_horizon_color
			_dn_base["gbot"] = ps.ground_bottom_color
		_atmo = {}
		_dn_written.clear()
	var flow := 1.0 if _atmo.is_empty() else minf(1.0, delta * 0.6)
	_sky_flow(flow)
	var v := _dread_sky(_day_vals())   # страшная ночь (12z_dread.gd): красит небо, туман и свет поверх обычных
	var tgt := _atmo_target()
	_atmo = tgt if _atmo.is_empty() else _mix_vals(_atmo, tgt, flow)
	var a := _atmo
	var lm := float(a["lm"])
	var e := _surf_env
	_dn_put(e, "ambient_light_energy", "amb", float(v["amb"]) * lm)
	_dn_put(e, "ambient_light_color", "ambc", (v["ambc"] as Color) * (a["light"] as Color))
	_dn_put(e, "background_energy_multiplier", "bg", float(v["bg"]))
	var gr := float(a.get("grey", 0.0))
	_dn_put(e, "fog_light_color", "fog", _grey((v["fog"] as Color) * (a["fog"] as Color), gr))
	var thick := float(_dn_base["fogd"]) * float(v["fogd"]) * float(a["fogd"])
	_dn_put(e, "fog_density", "fogd", minf(thick, 1.0))   # больше 1 движку нельзя: даль светится ярче самого тумана
	e.fog_light_energy = float(v["fen"])
	e.fog_height = _wdef().water_level + float(v["ftop"])
	e.fog_height_density = float(v["flow"])
	_dn_put(e, "fog_sky_affect", "fsky", float(v["fsky"]))
	_hill_fog(e, float(v["fnear"]), float(v["ffar"]), float(v["fcur"]), thick)   # деревня на горе: сверху видно дальше
	_dn_put(e, "tonemap_exposure", "exp", float(v["exp"]))
	var sm2 := e.sky.sky_material if e.sky != null else null
	if sm2 is ProceduralSkyMaterial:
		var st := a["sky"] as Color
		_dn_put(sm2, "sky_top_color", "top", _grey((v["top"] as Color) * st, gr))
		_dn_put(sm2, "sky_horizon_color", "hor", _grey((v["hor"] as Color) * st, gr))
		_dn_put(sm2, "ground_horizon_color", "ghor", _grey((v["ghor"] as Color) * st, gr))
		_dn_put(sm2, "ground_bottom_color", "gbot", _grey((v["gbot"] as Color) * st, gr))
	var cm: ShaderMaterial = get("_cloud_mat")
	if cm != null:
		var ct: Color = a.get("cloud", Color(1, 1, 1))
		cm.set_shader_parameter("lit_col", (v["cl"] as Color) * ct)
		cm.set_shader_parameter("shade_col", (v["cs"] as Color) * ct)
		cm.set_shader_parameter("warm_col", v["cw"])
		cm.set_shader_parameter("bright", float(v["cb"]))
		cm.set_shader_parameter("flat_amt", float(v["cf"]))
		cm.set_shader_parameter("fade", float(v["ca"]))
	if is_instance_valid(clouds_root):
		clouds_root.visible = float(v["ca"]) > 0.02
		cm.set_shader_parameter("flat_top", v["cft"])
		cm.set_shader_parameter("flat_bottom", v["cfb"])
	_stars_set(float(v["st"]), float(v["mw"]))
	var sdir := Vector3(0.3, 0.7, 0.3)
	if sn != null:
		sdir = sn.global_transform.basis.z
	_sky_layer_light(v["cl"], v["cs"], float(v["ca"]), sdir, (v["sunc"] as Color) if v.has("sunc") else Color.WHITE,
		float(v["cf"]), (v["cft"] as Color).lerp(v["cfb"], 0.4))
	_rays_set(float(v["rays"]) * minf(1.0, lm) * (1.0 - gr), (v["sunc"] as Color) * (a["light"] as Color), float(v["exp"]))
	var cim: ShaderMaterial = get("_cirrus_mat")
	if cim != null:
		cim.set_shader_parameter("col", v["cl"])
		cim.set_shader_parameter("alpha", _wdef().cirrus_alpha * float(v["ca"]))
	if sn != null:
		# солнце идёт по небу с востока на запад; высоту задают фазы (ночью это луна)
		_sun_elev_t = float(v["elev"])
		if _sun_elev < -900.0:
			_sun_elev = _sun_elev_t
			_sun_place(10.0)
		_dn_put(sn, "light_energy", "sun_e", float(v["sun"]) * lm)
		_dn_put(sn, "light_color", "sun_c", (v["sunc"] as Color) * (a["light"] as Color))
	var night := _is_night()
	if night != _was_night:
		_was_night = night
		_log(_dusk_text() if night else "Рассвет", Color(0.8, 0.85, 1.0))

# где солнце между востоком (0) и западом (1); ночью луна стоит посередине
func _sun_u() -> float:
	var dc := _cycle()
	var t := _sky_t()
	return 0.5 if t < dc.dawn or t > dc.dusk else (t - dc.dawn) / maxf(0.01, dc.dusk - dc.dawn)

var _sun_elev := -999.0
var _sun_elev_t := 0.0
func _sun_place(delta: float) -> void:
	var sn := _day_sun()
	if sn == null or _dn_base.is_empty() or _sun_elev < -900.0:
		return
	var br: Vector3 = _dn_base["sun_r"]
	_sun_elev = lerpf(_sun_elev, _sun_elev_t, minf(1.0, delta * 2.0))
	var want := Basis.from_euler(Vector3(-deg_to_rad(maxf(2.0, _sun_elev)), br.y + (_sun_u() - 0.5) * 1.6, br.z))
	var step := _shadow_grid(sn)
	sn.basis = _sun_still(sn.basis.orthonormalized(), want, step) if step > 0.0 else want
	_cast_set(sn)

# чужая тень на рисованных фигурах, камнях и растениях (shaders/sun_cast.gdshaderinc): им надо знать, где солнце.
# Без солнца (пещера, меню) — ноль: шейдеры красят как раньше
func _cast_set(sn: DirectionalLight3D) -> void:
	var z := sn.global_basis.z if sn != null else Vector3.ZERO
	var k := AnimeBody.conf().cast_dark if sn != null and sn.shadow_enabled and sn.is_visible_in_tree() else 0.0
	RenderingServer.global_shader_parameter_set("sun_cast", Vector4(z.x, z.y, z.z, k))
	var dc := _cycle()
	var t := _sky_t()
	RenderingServer.global_shader_parameter_set("sun_cast_day", clampf(minf(t - dc.dawn, dc.dusk - t) / 0.02, 0.0, 1.0))   # на заре и в сумерках — плавно

# Тени солнца — картинка из клеток (вдали до 12 см), и движок считает клетки от начала координат. Солнце чуть повернулось —
# за километр от начала сетка сдвигается на полклетки каждый кадр, и края теней дрожат. Поэтому солнце идёт так, чтобы сетка
# у камеры сдвигалась только на целые клетки: тени ползут плавно, а солнце отстаёт от своего места меньше чем на 0.3°
const SUN_OFF := 0.005   # рад
func _sun_still(was: Basis, want: Basis, step: float) -> Basis:
	if was.z.angle_to(want.z) > 0.02:
		return want   # часы перевели или мир только открылся
	var c := cam.global_position
	var ex := (want.x - was.x).dot(c)
	var ey := (want.y - was.y).dot(c)
	ex -= roundf(ex / step) * step
	ey -= roundf(ey / step) * step
	# самый маленький поворот, который убирает остаток ex, ey: p — камера глазами солнца
	var p := c * want
	var a := p.z * p.z + p.y * p.y
	var b := -p.x * p.y
	var d := p.z * p.z + p.x * p.x
	var det := a * d - b * b
	if det < 1.0:
		return want   # у самого начала координат сетка и так почти стоит
	var u := (d * ex - b * ey) / det
	var v := (a * ey - b * ex) / det
	var w := Vector3(-p.z * v, p.z * u, p.x * v - p.y * u)
	if w.length() > SUN_OFF:
		return want   # солнце ровно сбоку от камеры: подправить нечем, это ненадолго
	return (want * Basis(w.normalized(), w.length())).orthonormalized() if w.length() > 1e-9 else want

# Размер клетки теней зависит от угла обзора, а на бегу он меняется — сетка перестраивалась бы каждый кадр. Здесь части тени
# (ближняя, дальняя) подгоняются так, чтобы клетка не менялась и чтобы в дальней помещалось целое число ближних.
# Возвращает шаг сетки в метрах, 0 — теней нет
func _shadow_grid(sn: DirectionalLight3D) -> float:
	if not sn.shadow_enabled or not is_instance_valid(cam):
		return 0.0
	var n := 1 if sn.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL else (2 if sn.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS else 4)
	var far: float = Gfx.sun_far(sn)
	var size := get_viewport().get_visible_rect().size
	var wide := sqrt(1.0 + pow(size.x / maxf(1.0, size.y), 2.0))
	var k0 := tan(deg_to_rad(CFG.tp_fov if tp_on and CFG.tp_fov > 0.0 else float(sv.get("fov", 78.0))) * 0.5) * wide   # обычный обзор
	var k := tan(deg_to_rad(cam.fov) * 0.5) * wide
	var full := _slice_r(cam.near + (far - cam.near) * float([0.0, 0.0, 0.1, 0.1, 0.5][n]), far, k0)
	var from := cam.near
	for i in n - 1:
		var to: float = cam.near + (far - cam.near) * float([0.1, 0.2, 0.5][i])
		var near_r := full / maxf(1.0, roundf(full / _slice_r(from, to, k0)))
		from = _slice_end(from, near_r, k)
		_shade_cut[i] = from
	var end := minf(far, _slice_end(from, full, k))
	if absf(sn.directional_shadow_max_distance - end) > 0.0001:
		sn.directional_shadow_max_distance = end
	for i in n - 1:
		var part: float = (_shade_cut[i] - cam.near) / (end - cam.near)
		var key: StringName = [&"directional_shadow_split_1", &"directional_shadow_split_2", &"directional_shadow_split_3"][i]
		if absf(float(sn.get(key)) - part) > 0.000001:
			sn.set(key, part)
	var px := float(Gfx.sun_size) / (2.0 if n == 4 else 1.0)
	return _slice_r(from, end, k) * px / (px - 2.0) * 4.0 / px

var _shade_cut: Array[float] = [0.0, 0.0, 0.0]

# шар вокруг куска обзора от a до b метров: по нему движок выбирает размер части тени (k — тангенс до угла экрана)
func _slice_r(a: float, b: float, k: float) -> float:
	return sqrt((b - a) * (b - a) * 0.25 + k * k * b * b)

# и обратно: где кончается кусок с таким шаром
func _slice_end(a: float, r: float, k: float) -> float:
	var q := 0.25 + k * k
	return (0.5 * a + sqrt(maxf(0.0, 0.25 * a * a - 4.0 * q * (0.25 * a * a - r * r)))) / (2.0 * q)

# own — поставил герой: можно забрать
func _light_node(kind: String, p: Vector3, smokes := true, own := false) -> void:
	var wd := _wdef()
	var root := Node3D.new()
	world_root.add_child(root)
	if own:
		_own_lights.append({"kind": kind, "pos": p, "node": root})
	_vox_begin()
	if kind == "torch":
		_vox_box(p + Vector3(-0.06, -0.2, -0.06), p + Vector3(0.06, 1.3, 0.06), Color(0.35, 0.24, 0.14))
		_rl_part(["torch", p + Vector3(0, 1.25, 0), 0.5])
		_rl_as("-")
		_vox_box(p + Vector3(-0.1, 1.3, -0.1), p + Vector3(0.1, 1.55, 0.1), Color(1.0, 0.72, 0.25))
	else:
		var log_c := Color(0.35, 0.22, 0.12)
		_rl_part(["fire", p])
		_rl_as("-")
		_vox_box(p + Vector3(-0.6, 0, -0.12), p + Vector3(0.6, 0.2, 0.12), log_c)
		_vox_box(p + Vector3(-0.12, 0.05, -0.6), p + Vector3(0.12, 0.25, 0.6), log_c.darkened(0.1))
	_vox_flush(root)
	var l := OmniLight3D.new()
	l.light_color = wd.torch_color
	l.light_energy = wd.torch_energy * (1.0 if kind == "torch" else _camp().fire_light)
	l.omni_range = wd.torch_range * (1.0 if kind == "torch" else 1.3)
	l.position = p + Vector3(0, 1.5, 0)
	if kind == "fire":
		l.omni_attenuation = 0.7   # ровный круг света: видно, докуда ночные твари не подходят
	root.add_child(l)
	if kind == "fire":
		_fire_add(p, l, true, smokes, root)
		interacts.append({"kind": "campfire", "pos": p + Vector3(0, 0.6, 0)})

# что подсказать в сумерках → 13d_wheel.gd: с колесом клавиши не перечисляем
func _dusk_text() -> String:
	return "Темнеет. [%s] палатка · [%s] костёр · [%s] факел (%d)" % [CFG.key_tent, CFG.key_fire, CFG.key_torch, torches]

const FIRE_KIT := "campfire"   # сложенный костёр в рюкзаке: config/materials/campfire.tres, делают в «Крафте»

# факел и костёр (клавиши key_torch, key_fire): ставятся перед героем на землю; на надмире остаются навсегда (у героя)
func _place_light(kind: String) -> void:
	var wd := _wdef()
	var kit := kind == "fire" and _mat_count(FIRE_KIT) > 0   # готовый костёр из «Крафта» — вперёд факелов
	var cost := 0 if kit else (1 if kind == "torch" else wd.campfire_cost)
	if torches < cost:
		_say(call("_light_none", kind, cost), 2.5)
		return
	var fw := -player.global_transform.basis.z
	fw.y = 0.0
	fw = fw.normalized()
	var from := player.global_position + fw * 1.3 + Vector3(0, 1.0, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -6.0, 0))
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var p: Vector3 = hit["position"]
	torches -= cost
	_light_node(kind, p, true, true)
	if kit:
		_mat_take(FIRE_KIT, 1)
		_own_lights[-1]["kit"] = true
	if _surf_on:
		placed_lights.append([kind, p.x, p.y, p.z] + (["kit"] if kit else []))
	_log("Костров осталось: %d" % _mat_count(FIRE_KIT) if kit else "Факелов осталось: %d" % torches, Color(1.0, 0.8, 0.5))

func _respawn_lights() -> void:
	for pl: Array in placed_lights:
		_light_node(String(pl[0]), Vector3(float(pl[1]), float(pl[2]), float(pl[3])), true, true)
		if pl.size() > 4:
			_own_lights[-1]["kit"] = true

# ───── УСТАЛОСТЬ И ХОЛОД: мягко, слева внизу тихая надпись ─────
var _needs_t := 0.0
var _needs_shown := ""
# ───── НОЧНЫЕ ТЕНИ ─────
var _night_t := 3.0
var _night_eyes: Texture2D

var _dawn_t := 0.0

func _night_tick(delta: float) -> void:
	var wd := _wdef()
	var night := surface and _is_night()
	var off := not wd.night_shadows or wd.night_max <= 0
	if not night or off:
		_dawn_t -= delta
		if _dawn_t > 0.0:
			return   # днём искать тени каждый кадр незачем
		_dawn_t = 0.3
		# рассвет (или ушла в пещеру): тени тают. Тени выключены — тают и ночью, а чудища остаются
		for i in range(enemies.size() - 1, -1, -1):
			var e: Dictionary = enemies[i]
			if bool(e.get("night", false)) and not (night and e.has("beast")):
				var en: Node3D = e["node"]
				if is_instance_valid(en):
					_burst(en.global_position + Vector3(0, 0.8, 0), wd.night_color, 10, 2.0)
					en.queue_free()
				enemies.remove_at(i)
		return
	_night_t -= delta
	if _night_t > 0.0:
		return
	_night_t = wd.night_every * randf_range(0.7, 1.3)
	var n := 0
	for e: Dictionary in enemies:
		if bool(e.get("night", false)) and not e.has("beast"):
			n += 1
	if n >= wd.night_max:
		return
	var pp := player.global_position
	var pc := _cell_of(pp)
	if Vector2(pc - village_cell).length() < maxf(float(wd.village_radius) * 2.0 + 6.0, hill_r) or _indoors(pp):
		return   # в деревне и в домах — безопасно
	for tr in 12:
		var a := randf() * TAU
		var sp := pp + Vector3(cos(a), 0, sin(a)) * wd.night_dist * randf_range(0.8, 1.2)
		var c := _cell_of(sp)
		if not _inb(c.x, c.y) or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1 or not _reach(c) or surf_props.has(c) or _in_firelight(sp, 1.0):
			continue
		var bad := false
		for vz: Dictionary in surf_villages:
			if Vector2(c - (vz["cell"] as Vector2i)).length() < float(wd.village_radius) * 2.0 + 5.0:
				bad = true
		if bad:
			continue
		var pool: Array = wd.night_kinds
		if pool.is_empty():
			pool = _mobs_at(c)
		pool = pool.filter(func(k: String) -> bool: return Game.enemy_defs.has(k))
		if pool.is_empty():
			return
		sp.y = _surf_h(sp)
		var fl0 := floor_level
		floor_level = _land_level(c) + wd.night_lvl
		var e := _spawn_enemy(sp, String(pool[randi() % pool.size()]))
		floor_level = fl0
		if e.is_empty():
			return
		e["night"] = true
		e["name"] = "Тень: " + String(e["name"])
		e["hp"] = float(e["hp"]) * wd.night_hp
		e["max_hp"] = e["hp"]
		e["dmg"] = float(e["dmg"]) * wd.night_dmg
		e["speed"] = float(e["speed"]) * wd.night_speed
		e["xp"] = int(round(float(e["xp"]) * wd.night_xp))
		e["gold"] = int(round(float(e["gold"]) * wd.night_xp))
		var spr: Sprite3D = e["spr"]
		spr.modulate = wd.night_color
		e["base_mod"] = wd.night_color
		# горящие глаза: в темноте тень видно только по ним
		if wd.night_eyes.a > 0.0:
			if _night_eyes == null:
				var im := Image.create(9, 3, false, Image.FORMAT_RGBA8)
				for px: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(6, 1), Vector2i(7, 1)]:
					im.set_pixelv(px, Color.WHITE)
				_night_eyes = ImageTexture.create_from_image(im)
			var ey := Sprite3D.new()
			ey.texture = _night_eyes
			ey.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			ey.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			ey.shaded = false
			ey.no_depth_test = false
			ey.modulate = wd.night_eyes
			ey.pixel_size = 0.045
			ey.position.y = float(e["h"]) * 0.82
			(e["node"] as Node3D).add_child(ey)
		_burst(sp + Vector3(0, 0.8, 0), wd.night_color, 12, 2.5)
		_alert(e)
		return

var _warm_now := false   # рядом огонь или крыша: греешься
var _cold_now := 0.0     # сколько тепла уходит в секунду на воздухе (меньше 0 — прибывает)

func _needs_tick(delta: float) -> void:
	var wd := _wdef()
	if not wd.needs_enabled:
		if _needs_shown != "":
			_needs_shown = ""
			if hud_ui.has_method("set_needs"):
				hud_ui.set_needs([])
				hud_ui.set_states([], -1)
		return
	_needs_t += delta
	if _needs_t < 0.25:
		return
	var dt := _needs_t
	_needs_t = 0.0
	var pp := player.global_position
	var warm_src := _indoors(pp)
	if not warm_src:
		for it: Dictionary in interacts:
			if String(it["kind"]) == "campfire" and (it["pos"] as Vector3).distance_to(pp) < wd.warm_radius:
				warm_src = true
				break
	if not warm_src:
		for pl: Array in placed_lights:
			if Vector3(float(pl[1]), float(pl[2]), float(pl[3])).distance_to(pp) < wd.warm_radius * (1.0 if String(pl[0]) == "fire" else 0.6):
				warm_src = true
				break
	_wet = _rain_wet()
	_climate_heat_tick(dt)   # жара биома и зонтик (12b2_climate.gd)
	# тепло
	if not surface:
		need_warm = move_toward(need_warm, 70.0, dt * 0.3)   # в пещерах не мёрзнешь и не греешься
	elif warm_src:
		need_warm = minf(100.0, need_warm + wd.warm_fire * dt)
	else:
		var dc := _cycle()
		var night := _is_night()
		var edge := not night and (day_time < dc.dawn + 0.04 or day_time > dc.dusk - 0.04)
		var rate := wd.cold_rate if night else (wd.cold_rate_dusk if edge else -wd.warm_day)
		var cloth := 0
		for sl: String in ["head", "body", "feet"]:
			if not (equip.get(sl, {}) as Dictionary).is_empty():
				cloth += 1
		if _wet > 0.0:   # дождь: солнце не греет, холод сверху ночного
			rate = maxf(rate, 0.0) + wd.rain_cold * _wet
		rate = _climate_cold(rate, cloth, dt)   # одежда и мороз биома
		if rate > 0.0 and riding and not driving:
			rate *= 1.3   # ветер в полёте
		need_warm = clampf(need_warm - rate * dt, 0.0, 100.0)
		_cold_now = rate
	_warm_now = warm_src   # градусам наверху (13_hud.gd)
	if warm_src or not surface:
		_cold_now = 0.0
	_climate_damage(dt)
	# бодрость
	var tire := 100.0 / maxf(1.0, wd.tired_minutes * 60.0)
	if sitting:
		if need_rest < wd.rest_sit_to:   # дальше — только сон
			need_rest = minf(wd.rest_sit_to, need_rest + wd.rest_sit * (3.0 if warm_src else 1.0) * dt)
	else:
		var run := Vector2(player.velocity.x, player.velocity.z).length() > MOVE_SPEED * 0.8
		need_rest = maxf(0.0, need_rest - tire * (1.5 if run else 1.0) * dt)
	# надпись слева внизу — только когда есть что сказать, и одним словом. Что с этим делать, говорят подсказки справа внизу и «Заметки» (config/guide_tips, state)
	var items: Array = []
	if need_warm < 50.0:
		items.append({"text": "Холодно" if need_warm < 25.0 else "Прохладно",
			"frac": need_warm / 100.0, "col": Color(0.62, 0.8, 1.0)})
	if need_rest < 50.0:
		items.append({"text": "Нет сил" if need_rest < 25.0 else "Усталость",
			"frac": need_rest / 100.0, "col": Color(1.0, 0.85, 0.55), "rest": true})
	if warm_src and need_warm < 99.0 and (need_warm < 60.0 or sitting):
		items.append({"text": "Греешься", "frac": need_warm / 100.0, "col": Color(1.0, 0.6, 0.35)})
	# слово гаснет, когда стало сухо, но от шага до шага между кронами не мигает
	_wet_word = move_toward(_wet_word, float(_wet > 0.0), dt / 0.8)
	_wet_said = _wet_word >= 1.0 or _wet_said and _wet_word > 0.0
	if _wet_said and need_warm < 90.0 and not warm_src:
		for q: Dictionary in items:
			if String(q["text"]) in ["Холодно", "Прохладно"]:
				items.erase(q)
				break
		items.append({"text": "Мокнешь", "frac": need_warm / 100.0, "col": Color(0.62, 0.8, 1.0)})
	_climate_items(items)
	for it: Dictionary in items:
		_needs_now[String(it["text"])] = _t
	if CFG.state_bars != 2 and hud_ui.has_method("set_states"):
		if _needs_shown != "bars":
			_needs_shown = "bars"
			hud_ui.set_needs([])
		_needs_bars(items)
		return
	elif hud_ui.has_method("set_states"):
		hud_ui.set_states([], -1)
	# холод и жара — одна полоска от середины, под последней из таких строк
	var line := true
	for j in range(items.size() - 1, -1, -1):
		if not items[j].has("rest"):
			items[j]["mid"] = true
			items[j]["frac"] = _temp_now()
			items[j]["line"] = line
			line = false
	var key := ""
	for i2: Dictionary in items:
		key += "%s|%d;" % [i2["text"], int(float(i2["frac"]) * 20.0)]
	if key != _needs_shown:
		_needs_shown = key
		if hud_ui.has_method("set_needs"):
			hud_ui.set_needs(items)

var _wet := 0.0   # как сильно герой мокнет прямо сейчас, 0…1
var _wet_word := 0.0
var _wet_said := false   # слово «Мокнешь» на экране

# дождь достаёт героя: 0 — сухо. Крыша, скала или мост над головой, густая крона, машина, раскрытый зонтик и дождевик спасают
func _rain_wet() -> float:
	var wd := _wdef()
	if wd.rain_cold <= 0.0 or not surface or not _wx_active():
		return 0.0
	var k := clampf(_wx_f("rain", 0.0), 0.0, 1.0)
	var p := player.global_position
	if k < 0.05 or _rain_roof(p) or get("swimming") == true or _parasol_on() or _umbrella_open() or driving and get("_veh_drv") != 1:   # 1 — мотоцикл, он без крыши
		return 0.0
	k *= 1.0 - minf(1.0, _lt_fx("rain"))
	match _rain_cover(p):
		2, 3:
			return 0.0
		1:
			return k * _wx_f("tree_drip", 0.0)
	return k

# что укрывает от дождя: 0 — ничего, 1 — густая крона (в грозу капает: tree_drip погоды), 2 — скала или мост над головой, 3 — крыша
func _rain_cover(p: Vector3) -> int:
	if _rain_roof(p):
		return 3
	var from := p + Vector3(0, 1.9, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 25, 0))
	q.exclude = _rain_soft()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit["collider"] is StaticBody3D:
		return 2
	for t: Array in _rain_crowns(Vector2(p.x, p.z), 0.0):
		if Vector2(p.x, p.z).distance_to(t[0]) < float(t[1]) * RAIN_CROWN and _crown_mid(t) > p.y + 1.0:
			return 1
	return 0

const RAIN_CROWN := 0.9    # сухо под такой долей ширины кроны: самый край редкий
const RAIN_TREE := 1.5     # кроны уже этого (м от середины) дождь не держат: куст, молодое деревце

# не потолок: герой, стволы и кроны. Кроны считаются отдельно — _rain_crowns
func _rain_soft() -> Array[RID]:
	var out: Array[RID] = [player.get_rid()]
	for b: Variant in [tree_crowns, tree_trunks]:
		if is_instance_valid(b):
			out.append((b as StaticBody3D).get_rid())
	return out

# густые кроны не дальше r от точки — записи tree_tops
func _rain_crowns(p: Vector2, r: float) -> Array:
	var out: Array = []
	var from := ((p - Vector2.ONE * (r + tree_top_r)) / 8.0).floor()
	var to := ((p + Vector2.ONE * (r + tree_top_r)) / 8.0).floor()
	for y in range(int(from.y), int(to.y) + 1):
		for x in range(int(from.x), int(to.x) + 1):
			for t: Array in tree_tops.get(Vector2i(x, y), []):
				if float(t[1]) >= RAIN_TREE and (t[6] as TreeDef).rain_dry:
					out.append(t)
	return out

func _crown_mid(t: Array) -> float:
	return (float(t[4]) + float(t[5])) * 0.5

# без слов: полоски слева внизу
var _needs_now := {}    # надпись → когда была верна (заметки: 13e1_notes.gd)
func _needs_bars(items: Array) -> void:
	var list: Array = [{"key": "temp", "v": _temp_now()}, {"key": "rest", "v": need_rest / 100.0}]
	for it: Dictionary in items:
		var t := String(it["text"])
		if not t in ["Прохладно", "Холодно", "Мокнешь", "Мороз", "Замерзаешь", "Усталость", "Нет сил", "Греешься", "Остываешь", "Жарко", "Тепловой удар"]:
			list.append({"key": t, "v": float(it["frac"]), "text": t, "col": it["col"]})
	hud_ui.set_states(list, [0, 1, -1, -1][CFG.state_bars])

# в доме или таверне (под крышей): пол домов — _surf_cut
func _indoors(p: Vector3) -> bool:
	for r: Rect2 in _surf_cut:
		if r.has_point(Vector2(p.x, p.z)):
			return true
	return false

# тут уже стоит постройка, хоть и без крыши: ни палатку, ни грядку не поставить
func _on_build(p: Vector3) -> bool:
	return _indoors(p)

func _needs_full() -> void:
	need_warm = 100.0
	need_cool = 100.0
	need_rest = 100.0
	_needs_shown = "-"

# ───── ДЕРЕВНИ И БОССЫ ЗЕМЕЛЬ ─────
func _village_saved(vi: int) -> bool:
	return poi_done.has("vsaved%d" % vi)

func _travel_spots() -> Array:
	var out: Array = [{"name": "Родная деревня", "cell": village_cell, "gate": village_cell + Vector2i(0, 3)}]
	for vi in surf_villages.size():
		if _village_saved(vi):
			out.append(surf_villages[vi])
	return out

func _talk_elder(it: Dictionary) -> void:
	var vi := int(it["village"])
	var vz: Dictionary = surf_villages[vi]
	var z: ZoneDef = _lands()[int(vz["zone"])]
	if not _village_saved(vi):
		var zi := int(vz["zone"])
		if z.boss != "" and not poi_done.has("boss%d" % zi) and not _boss_here(zi):
			if not _elder_deed(vi, it):
				return
		elif z.boss != "" and not poi_done.has("boss%d" % zi):
			_say("Староста: «%s»\n%s бродит дальше по этим землям (★ на карте)." % [z.trouble, z.boss_title], 6.0)
			return
		_poi_opened("vsaved%d" % vi)
	tavern_title = String(vz["name"])
	_open_tavern()

# стоит ли на карте босс этой земли (world on_field_bosses; места для него могло и не найтись)
func _boss_here(zi: int) -> bool:
	return surf_marks.any(func(m: Dictionary) -> bool: return String(m["kind"]) == "boss" and String(m.get("poi", "")) == "boss%d" % zi)

func _boss_any() -> bool:
	return surf_marks.any(func(m: Dictionary) -> bool: return String(m["kind"]) == "boss")

# босса в земле нет: староста просит перебить здешних врагов (world «Задания» → elder_hunt). true — просьба выполнена
func _elder_deed(vi: int, it: Dictionary) -> bool:
	var wd := _wdef()
	if wd.elder_hunt <= 0:
		return true
	for q: Dictionary in quests:
		if int(q.get("elder", -1)) != vi:
			continue
		if not bool(q.get("done", false)):
			_say("Староста: «%s»" % wd.elder_wait.replace("{left}", str(maxi(0, int(q["need"]) - int(q["have"])))).replace("{mob}", _enemy_title(String(q["mob"]))), 5.0)
			return false
		quests.erase(q)
		sv["gold"] = int(sv.get("gold", 0)) + int(q["gold"])
		_log_reward("quest", _quest_name0(q), _quest_reward_text(q))
		_gain_xp(int(q["xp"]), "quest", _quest_name0(q), true)
		Audio.play("quest_turn_in")
		_title(wd.elder_done.replace("{name}", String(surf_villages[vi]["name"])), 5.0)
		_quest_hud()
		return true
	# кого вокруг деревни больше всего
	var n := {}
	for e: Dictionary in enemies:
		if _cell_of((e["node"] as Node3D).global_position).distance_to(_cell_of(it["pos"])) < 45.0 and not e.has("night"):
			n[e["kind"]] = int(n.get(e["kind"], 0)) + 1
	var mob := ""
	for k: String in n:
		if mob == "" or int(n[k]) > int(n[mob]):
			mob = k
	if mob == "":
		return true   # вокруг никого — просить не о чем
	var lv := _land_level(surf_villages[vi]["cell"])
	quests.append({"kind": "hunt", "mob": mob, "have": 0, "need": mini(wd.elder_hunt, int(n[mob])), "done": false, "elder": vi, "lvl": lv,
		"giver": "Староста, %s" % String(surf_villages[vi]["name"]), "gold": wd.gold_per_quest * 2, "xp": int(float(wd.xp_per_quest) * (1.0 + 0.25 * float(lv)))})
	_say("Староста: «%s»" % wd.elder_ask.replace("{mob}", _enemy_title(mob)).replace("{name}", String(surf_villages[vi]["name"])), 8.0)
	_news_mark("quests")
	_quest_hud()
	_hero_save()
	return false

# сколько осколков нужно для башни: не больше, чем их можно добыть на этой карте (боссы выключены — дверь открыта)
func _shards_need() -> int:
	var can := _shards()
	for zi in _lands().size():
		if (_lands()[zi] as ZoneDef).boss_shard and _boss_here(zi) and not poi_done.has("boss%d" % zi):
			can += 1
	return mini(_wdef().shards_needed, can)

func _shards() -> int:
	var n := 0
	for k: Variant in poi_done:
		if String(k).begins_with("shard"):
			n += 1
	return n

func _field_boss_down(e: Dictionary) -> void:
	var zi := int(e["fboss"])
	var z: ZoneDef = _lands()[zi]
	_poi_opened("boss%d" % zi)
	var pos := (e["node"] as Node3D).global_position
	_drop_gold(pos, 60 + floor_level * 25)
	for k in 2:
		_drop_item(pos + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0)), _make_item(["weapon", "body", "head", "shield", "ring", "amulet"][randi() % 6], 3))
	var msg := "Хозяин повержен: %s!" % z.boss_title
	if z.boss_shard:
		_poi_opened("shard%d" % zi)
	if z.boss_shard and _wdef().wizard_tower:   # башня выключена — печати открывать нечего
		msg += "  Осколок печати: %d из %d" % [_shards(), _wdef().shards_needed]
	for vi in surf_villages.size():
		if int(surf_villages[vi]["zone"]) == zi:
			_poi_opened("vsaved%d" % vi)
			msg += "\n%s спасена: там можно отдохнуть, взять задания и уйти в другие деревни." % surf_villages[vi]["name"]
	_title(msg, 6.0)
	_hero_save()

func _wizard_door(it: Dictionary) -> void:
	var need := _shards_need()
	if _shards() < need:
		_say("Дверь держит печать колдуна. Осколков: %d из %d — их хранят боссы земель." % [_shards(), need], 4.0)
		return
	_enter_cave(it)

# ───── СОЗДАНИЕ ГЕРОЯ: окно scenes/ui/hero_create_panel.tscn на фоне домашней зоны ─────
# Открывается само у нового героя (game_config «Создание героя» → char_create). Внешность хранится у героя
# изменениями поверх config/hero_look.tres: поменяла файл — у всех героев меняется то, что они не трогали.

const LOOK_FILE := "res://config/hero_look.tres"
var _look_base: HeroLookDef   # держим: пока он в памяти, пульт и жители видят тот же самый объект
func _hero_look() -> HeroLookDef:
	var base: HeroLookDef = CFG.hero_look
	if base == null and ResourceLoader.exists(LOOK_FILE):
		if _look_base == null:
			_look_base = load(LOOK_FILE) as HeroLookDef
		base = _look_base
	if base == null or hero_look_d.is_empty():
		return base
	var d := base.duplicate() as HeroLookDef
	for k: String in hero_look_d.keys():
		if k in d:
			d.set(k, hero_look_d[k])
	return d

func _open_create() -> void:
	_need_create = false
	if create_ui == null:
		var ps := load("res://scenes/ui/hero_create_panel.tscn") as PackedScene
		if ps == null:
			return
		create_ui = ps.instantiate()
		if not CFG.char_create_blur:
			# без размытия под окнами: стекло каждый кадр копирует и размывает весь экран (камера кружит — копия всегда новая)
			for nm: String in ["Box", "Box2"]:
				var bx := create_ui.get_node_or_null(nm)
				if bx != null:
					bx.set_meta("no_glass", true)
		pause_ui.get_parent().add_child(create_ui)
		create_ui.changed.connect(func(d: Dictionary) -> void:
			var said: int = hero_look_d.get("voice", 0)
			hero_look_d = d
			_hero_relook()
			if int(d.get("voice", 0)) != said and Audio.voice_who > 0:   # выбрали голос — сразу слышно какой
				Audio.voice_try(Audio.voice_set()))
		create_ui.done.connect(_close_create)
		(create_ui.get_node("%Turn") as Control).gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed:
				get_viewport().gui_release_focus())   # щёлкнули по герою — имя дописано, клавиши снова не ему
		create_ui.turn.connect(func(a: float) -> void:
			player.rotation.y += a
			_create_idle = CFG.char_create_spin_pause)
	_create_tp = tp_on
	tp_on = true
	_create_yaw = player.rotation.y
	_create_orbit = 0.0
	_create_idle = 0.0
	_create_near = 0.0
	_create_want = 0.0
	_create_face = 0.0
	_create_full = 0.0
	if create_ui.get("spin") != 1:   # камера стоит — герой сразу лицом к ней
		player.rotation.y = _create_yaw + deg_to_rad(CFG.char_create_yaw)
	var base: Resource = CFG.hero_look if CFG.hero_look != null else load("res://config/hero_look.tres")
	create_ui.call("open", base, hero_look_d, hero_name, String(CLASSES[cls]["name"]) if Game.classes_on() else "")
	# класс выбирают здесь, при создании героя (не в мире)
	if Game.classes_on() and Game.hero_id == "" and create_ui.has_method("set_classes"):
		var cl: Array = []
		for c: Dictionary in CLASSES:
			cl.append({"name": String(c["name"]), "desc": String(c.get("desc", ""))})
		create_ui.call("set_classes", cl, cls)
	_set_scr("create")
	_worn_check()

# пульт: окно создания для героя, который уже играет. "" — открылось, иначе почему нельзя
func _lab_to_create() -> String:
	if get("lab_at") != "":
		return "Внешность выбирают в окне создания героя."
	if Game.hero_id == "" or not surface:
		return "Внешность меняется в мире, под открытым небом."
	if get("driving") == true or get("riding") == true or not player.is_on_floor():
		return "Сначала встань на землю."
	_set_scr("play")
	_open_create()
	return ""

func _close_create(d: Dictionary, nm: String) -> void:
	hero_look_d = d
	hero_name = nm
	if Game.hero_id == "":
		# новый герой: заводим его в общем списке героев (с выбранным классом и внешностью)
		var ci := int(create_ui.get("cls_sel")) if create_ui.get("cls_sel") != null else -1
		if ci < 0 or ci >= CLASSES.size():
			ci = cls
		var cid := String((CLASSES[ci]["def"] as HeroClassDef).id)
		var hid := Game.new_hero_id()
		if hero_name == "":
			hero_name = String(CLASSES[ci]["name"]) if Game.classes_on() else Game.hero_def(ci).title
		Game.hero_put(hid, {"name": hero_name, "cls": cid, "look": d.duplicate(), "level": 1})
		Game.pending_cls = ci
		if Game.hero_only:
			# создавали из меню — герой готов, дальше окно «Миры»: новый мир или готовый
			Game.fresh_hero = hid
			Game.create_to_menu(self)
			return
		if Game.create_backdrop or ci != cls:
			# мир-фон или другой класс (другие стартовые вещи): входим в мир заново уже этим героем
			Game.create_backdrop = false
			Game.enter_world(Game.world_slot, hid)
			return
		Game.hero_id = hid
		var w0: Dictionary = sv.get("world", {})
		w0["hero"] = hid
		sv["world"] = w0
	create_ui.hide()
	cam.h_offset = 0.0
	if _create_lamp != null and is_instance_valid(_create_lamp):
		_create_lamp.queue_free()
	tp_on = _create_tp
	_create_gear(tp_root.get_node_or_null("Model"), true)
	player.rotation.y = _create_yaw
	_set_scr("play")
	_worn_check()
	_orbit_reset()
	_hero_save()

# в пульте (P → «Мир» → «Герой») выбрали другую фигуру или правят её пропорции: герой и все люди рядом переодеваются сразу.
# Своё значение, выбранное при создании героя, при этом уступает пульту
func _figure_show() -> void:
	if scr != "create":   # а в окне создания собирают своего: выбор в нём главнее
		hero_look_d.erase("figure")
	if AnimeBody.conf().hero != "" and scr != "create":
		hero_look_d.erase("doll")
	_hero_relook()
	var base := CFG.hero_look if CFG.hero_look != null else _look_base
	if base == null:
		return
	for h: Dictionary in people:
		if h["look"] != null and not (h["look"] as Resource).resource_path.begins_with("res://"):
			(h["look"] as HeroLookDef).figure = base.figure
	for m: Node in get_tree().get_nodes_in_group(CharInk.PEOPLE):
		var lk := m.get_meta("look", null) as HeroLookDef if m.has_meta("look") else null
		if lk == null or tp_root != null and is_instance_valid(tp_root) and tp_root.is_ancestor_of(m) or not is_ancestor_of(m):
			continue
		if not lk.resource_path.begins_with("res://"):   # своя внешность из файла — как задана
			lk.figure = base.figure
		HeroVox.apply(m, lk, _vs_material(true))

# пересобрать кубики героя с новой внешностью
func _hero_relook() -> void:
	_hp_dirty = true
	set("_ink_t", 0.0)   # обводка (13b3_ink.gd) — сразу, не ждать обхода
	if not _hh_mt.is_empty():
		_hh_mt["o"] = HeroParts.stamp(_hero_look())   # часть выбрали в окне — это не правка файла
	if tp_root == null or not is_instance_valid(tp_root):
		return
	var model := tp_root.get_node_or_null("Model")
	var look := _hero_look()
	if model != null and model.has_method("drive") and look != null and CFG.hero_model == null:
		_worn_put(model)   # что надето (05c_worn.gd)
		HeroVox.apply(model, look, _vs_material(true), CFG.hero_spr(), CFG.hero_sprites_pixel_folder if CFG.hero_sprites_pixel_art else CFG.hero_sprites_folder, CFG.hero_sprites_vertical, CFG.hero_sprites_pixel if CFG.hero_sprites_pixel_art else 0.0, call("_hero_ase"))

# камера спереди: герой в левой части экрана, справа — окно
func _create_gear(model: Node, on: bool) -> void:
	var sk := HeroVox._find_skel(model) if model != null else null
	if sk == null:
		return
	for n: String in ["WeaponBack", "WeaponHand", "ShieldBack", "ShieldHand"]:
		var b := sk.get_node_or_null(n) as Node3D
		if b != null:
			b.visible = on

func _create_camera() -> void:
	# куда смотрит лицо модели (у модели со скелетом front_z: лицо к +Z, иначе к −Z), без учёта поворота мышью;
	# char_create_yaw — обойти героя камерой (0 — спереди)
	# с галочкой «Крутить камеру» медленно кружит (char_create_spin); повернули героя мышью — пауза char_create_spin_pause
	var dt := get_process_delta_time()
	# лицо и волосы (разделы окна) — ближе. Камера при этом не облетает героя: она только подъезжает, а лицом к ней
	# поворачивается он сам
	var want: float = float(create_ui.get("near")) if create_ui != null else 0.0
	var n0 := smoothstep(0.0, 1.0, _create_near)
	if want > 0.5 and _create_want <= 0.5:
		_create_turn = angle_difference(player.rotation.y, _create_yaw + deg_to_rad(CFG.char_create_yaw) + _create_orbit) / maxf(1.0 - n0, 0.01)
	_create_want = want
	_create_near = move_toward(_create_near, want, minf(dt, 0.05) * 1.25)
	var n := smoothstep(0.0, 1.0, _create_near)
	if n > n0:
		player.rotation.y += _create_turn * (n - n0)
	if _create_idle > 0.0:
		_create_idle -= dt
	elif create_ui != null and create_ui.get("spin") == 1:
		_create_orbit += deg_to_rad(CFG.char_create_spin) * dt
	var yaw := _create_yaw + PI + deg_to_rad(CFG.char_create_yaw) + _create_orbit
	var fw := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
	var model := tp_root.get_node_or_null("Model") as Node3D
	if model != null:
		var fz: Variant = model.get("front_z")
		fw = Basis(Vector3.UP, yaw) * (model.basis * Vector3(0, 0, -1.0 if fz == false else 1.0))
	fw.y = 0.0
	fw = fw.normalized()
	var cam_right := Vector3.UP.cross(fw).normalized()
	var feet := player.global_position - Vector3(0, 0.9, 0)
	var c: Vector3 = CFG.char_create_cam
	var sh := cam_right * c.x
	var face := 1.8
	var msk := HeroVox._find_skel(model) if n + _create_full > 0.0 and model != null else null
	if msk != null:
		face = (msk.global_transform * msk.get_bone_global_pose(msk.find_bone("head"))).origin.y - feet.y + 0.12
		_create_face = face if _create_face <= 0.0 else lerpf(_create_face, face, 1.0 - exp(-1.5 * dt))
		face = _create_face
	else:
		_create_face = 0.0
	var cp := feet + fw * lerpf(c.z, 1.75, n) + Vector3.UP * lerpf(c.y, face + 0.04, n) + sh * (1.0 - n)
	var look := feet + Vector3.UP * lerpf(CFG.char_create_look_y, face, n) + sh * (1.0 - n)
	cam.global_transform = Transform3D(Basis(), cp).looking_at(look, Vector3.UP)
	tp_root.visible = true
	if CFG.char_create_fov > 0.0:
		cam.fov = CFG.char_create_fov
	# свой герой: в «Одежде» камера приближает его целиком; щит и меч не заслоняют
	var mine: bool = create_ui != null and create_ui.call("_doll") == HeroMaker.NAME
	_create_gear(model, not mine)
	_create_full = move_toward(_create_full, float(create_ui.get("full")) if mine else 0.0, minf(dt, 0.05) * 1.25)
	if _create_full > 0.0:
		var u := smoothstep(0.0, 1.0, _create_full)
		var top := face + 0.3      # от подошв до макушки с ушками: ростом герои разные; ступни — выше нижних кнопок
		cam.fov = lerpf(cam.fov, rad_to_deg(2.0 * atan(top * 0.77 / maxf(c.z, 0.5))), u)
		cam.global_transform = Transform3D(Basis(), cp).looking_at(look.lerp(feet + Vector3.UP * top * 0.42, u), Vector3.UP)
	if n > 0.0:
		cam.fov = lerpf(cam.fov, 26.0, n)
	call("_lab_create_cam", cp.distance_to(feet + Vector3.UP * look.y), dt)   # открыт пульт — герой левее (12d_lab.gd)
	if CFG.char_create_hour >= 0.0:
		day_time = fposmod(CFG.char_create_hour / 24.0, 1.0)
		_day_tick(0.0)
	# подсветка спереди (солнце может быть за спиной героя) — только пока открыто окно
	if CFG.char_create_light > 0.0:
		if _create_lamp == null or not is_instance_valid(_create_lamp):
			_create_lamp = OmniLight3D.new()
			_create_lamp.omni_range = 6.0
			_create_lamp.light_color = Color(1.0, 0.94, 0.86)
			world_root.add_child(_create_lamp)
		_create_lamp.light_energy = CFG.char_create_light
		_create_lamp.global_position = feet + fw * 1.6 + Vector3.UP * 1.8 + sh * 0.5

# ───── ВВОДНАЯ ЦЕПОЧКА (config/story.tres): шаг за шагом ведёт по игре, текущий шаг — справа под картой ─────

var story_i := 0          # номер текущего шага (у героя)
var story_n := 0          # сколько уже сделано в шаге (убито, взято, сдано…)
var _story_res: StoryDef = null
var _story_shown := -1    # про какой шаг уже сказали
var _story_told := -1     # про какой шаг уже было оповещение (при входе в мир не повторяется)
var _story_t := 0.0
var _story_cell := Vector2i(-1, -1)   # куда идти — кольцо на карте
var _story_last := -1

func _story() -> StoryDef:
	if _story_res == null:
		_story_res = _wdef().story
		if _story_res == null and ResourceLoader.exists("res://config/story.tres"):
			_story_res = load("res://config/story.tres") as StoryDef
	return _story_res

# имя истории для сохранения: у каждой свой прогресс
func _story_id() -> String:
	return _story().resource_path.get_file().get_basename() if _story() != null else "story"

func _story_added() -> int:
	return _story().added_first if _story() != null else 0

func _story_moves() -> int:
	return _story().moved.size() if _story() != null else 0

var _story_all := {}      # прогресс всех историй героя: имя → [шаг, сколько сделано, added_first, сколько перемен moved учтено]

func _story_load(h: Dictionary) -> void:
	_story_all = (h.get("stories", {}) as Dictionary).duplicate(true)
	if h.has("story"):   # до появления второй истории шаг относился к прежней
		_story_all[String(h.get("story_id", "story"))] = [int(h["story"]), int(h.get("story_n", 0)), int(h.get("story_v", 0)), int(h.get("story_m", 0))]
	var me: Array = _story_all.get(_story_id(), [0, 0])
	story_i = int(me[0])
	story_n = int(me[1])
	if story_i > 0:   # с тех пор в начале истории прибавилось или убавилось шагов — остаёмся на своём
		var was := int(me[2]) if me.size() > 2 else 0
		if was != _story_added():
			var to := maxi(1, story_i + _story_added() - was)   # свой шаг убрали — ближайший после первого
			if to != story_i + _story_added() - was:
				story_n = 0
			story_i = to
	for k in range(int(me[3]) if me.size() > 3 else 0, _story_moves()):   # и в середине
		var mv: PackedInt32Array = _story().moved[k]
		if story_i < 0 or mv.is_empty():
			continue
		var i := mini(story_i, mv.size() - 1)
		if i + 1 < mv.size() and mv[i + 1] == mv[i]:   # этого шага больше нет — сразу следующий
			story_n = 0
		story_i = mv[i]
	_story_shown = -1
	_story_told = story_i if story_i > 0 else -1

func _story_save() -> Dictionary:
	_story_all[_story_id()] = [story_i, story_n, _story_added(), _story_moves()]
	return _story_all.duplicate(true)

# житель в этой истории (нет записи — null, всё как в файле жителя config/villagers)
func _story_npc(role: String) -> StoryNpcDef:
	var d := _story()
	if d != null and d.enabled:
		for n: StoryNpcDef in d.npcs:
			if n != null and n.role == role:
				return n
	return null

func _npc_hello(n: Dictionary) -> String:
	var s := _story_npc(String(n.get("role", "")))
	if s != null:
		if s.hello_free != "" and int(call("_cap_freed")) > 0:
			return s.hello_free
		if s.hello != "":
			return s.hello
	return String(n.get("hello", ""))

func _npc_kinds(role: String, was: Array) -> Array:
	var s := _story_npc(role)
	return Array(s.gives) if s != null and not s.gives.is_empty() else was

# слова просьбы из истории; пусто — прежние
func _story_say(q: Dictionary) -> String:
	var d := _story()
	if d == null or not d.enabled:
		return ""
	var t := String({"hunt": d.say_hunt, "gather": d.say_gather, "clear": d.say_clear, "delve": d.say_delve}.get(String(q["kind"]), ""))
	return t.format({"count": int(q.get("need", 1)), "mob": _enemy_title(String(q["mob"])).to_lower() if q.has("mob") else "",
		"item": _mat_title(String(q["mat"])).to_lower() if q.has("mat") else "", "cave": String(q.get("title", ""))})

func _story_step() -> StoryStepDef:
	var d := _story()
	if d == null or not d.enabled or not world_on or story_i < 0 or story_i >= d.steps.size():
		return null
	return d.steps[story_i]

# событие игры: kind — как в StoryStepDef.kind, what — id врага/пещеры/собеседника
# текущий шаг сюжета — поговорить именно с этим жителем
func _story_waits(npc: String) -> bool:
	var s := _story_step()
	return s != null and s.kind == 0 and s.target != "" and npc != "" and String(_npc_by_id(npc).get("role", "")) == s.target

func _story_event(kind: int, what := "", n := 1) -> void:
	var s := _story_step()
	if s == null or s.kind != kind or (s.target != "" and s.target != what):
		return
	story_n += n
	_story_check()
	_quest_hud()

func _story_have(s: StoryStepDef) -> int:
	match s.kind:
		12: return int(call("_cap_freed_of", s.target)) if s.target != "" else int(call("_cap_freed"))
		2: return _mat_count(s.target)
		8: return level if _lv_on() else 9999   # без уровней такой шаг уже пройден
		11:
			if s.count_all:
				return maxi(story_n, int(get("dlv_n")))
		9:
			var b := 0
			for k: Variant in poi_done:
				if String(k).begins_with("boss"):
					b += 1
			return b
		10:
			var v := 0
			for vi in surf_villages.size():
				if _village_saved(vi):
					v += 1
			return v
	return story_n

# взятое задание «Принести» того же, что просит текущий шаг «Собери …» — показываются одной строкой, с одним числом
func _story_twin() -> Dictionary:
	var s := _story_step()
	if s == null or s.kind != 2:
		return {}
	for q: Dictionary in quests:
		if String(q.get("kind", "")) == "gather" and String(q.get("mat", "")) == s.target:
			return q
	return {}

func _story_need(s: StoryStepDef) -> int:
	var n := maxi(1, s.count)
	if s.kind == 2:
		var tw := _story_twin()
		if not tw.is_empty():
			n = maxi(n, int(tw["need"]))
	return n

# жители, которых упоминает история, и как их назвать, если такого жителя в мире нет
const STORY_ROLES := {"hunter": "охотник", "herbalist": "травник", "miner": "рудокоп", "smith": "кузнец", "merchant": "торговец", "keeper": "хозяин таверны", "girl": "пастушка"}

# {hunter} и т. п. → «Мила, охотница»; жителей нет — просто занятие
func _story_fmt(t: String) -> String:
	if not "{" in t:
		return t
	for r: String in STORY_ROLES:
		var n := _npc_of_role(r)
		var rep: String = _npc_name(n) if not n.is_empty() else (_villager(r).title_m if _villager(r) != null else String(STORY_ROLES[r]))
		t = t.replace("{%s}" % r, rep)
	return t.replace("{hero}", hero_name)

func _story_check() -> void:
	var s := _story_step()
	while s != null and s.skip:
		story_i += 1
		story_n = 0
		s = _story_step()
	if s == null:
		return
	# поговорить с жителем, которого в этом мире нет (жители выключены) — шаг пропускается
	var skip := s.kind == 0 and s.target in STORY_ROLES and _npc_of_role(s.target).is_empty() and world_on and surface
	# «победи хозяина земель», а боссов на карте нет (on_field_bosses выкл.) — шаг молча пропускается
	if s.kind == 9 and world_on and surface and not _boss_any() and _story_have(s) < _story_need(s):
		story_i += 1
		story_n = 0
		_quest_hud()
		return
	if world_on and surface and _story_have(s) < _story_need(s) and bool(call("_story_cant", s)):   # в этом мире такого нет — шаг пропускается
		story_i += 1
		story_n = 0
		_quest_hud()
		return
	if not skip and _story_have(s) < _story_need(s):
		return
	_log("✔ %s" % _story_fmt(s.title), Color(0.7, 1.0, 0.7))
	Audio.play("quest_done")
	if s.reward_gold > 0:
		sv["gold"] = int(sv.get("gold", 0)) + s.reward_gold
	if s.reward_gold > 0 or s.reward_xp > 0 and _lv_on():
		_log("Награда: %s" % ", ".join(PackedStringArray(([("%d зол." % s.reward_gold)] if s.reward_gold > 0 else []) + ([("%d опыта" % _xp_worth("story", s.reward_xp))] if s.reward_xp > 0 and _lv_on() else []))), Color(1.0, 0.85, 0.3))
	if s.reward_xp > 0:
		_gain_xp(s.reward_xp, "story", _story_fmt(s.title), true)
	story_i += 1
	story_n = 0
	if story_i >= _story().steps.size() and _story().done_text != "":
		_log(_story().done_text, Color(0.95, 0.9, 0.7))
	_quest_hud()
	while _story_step() != null and _story_step().skip:
		story_i += 1
	_hero_save()

func _story_tick(delta: float) -> void:
	_story_t -= delta
	if _story_t > 0.0:
		return
	_story_t = 0.5
	var s := _story_step()
	if s != null and s.skip:
		_story_check()
		s = _story_step()
	_story_cell = Vector2i(-1, -1)
	if s == null:
		return
	if _story_shown != story_i:
		_story_shown = story_i
		_title(_story_fmt(s.title), 3.5)
		if s.text != "":
			_log(_story_fmt(s.text), Color(0.95, 0.9, 0.7))
		if _story_told != story_i:
			_story_told = story_i
			if s.chapter != "":
				_news("chapter_new", "quests", s.chapter, "story")
			else:
				_news("story_new", "quests", _story_fmt(s.title), "story")
		_quest_hud()
	if not surface:
		return
	var pc := _cell_of(player.global_position)
	var best := 1e9
	var cells: Array[Vector2i] = []
	match s.kind:
		0:
			for it: Dictionary in interacts:
				if String(it["kind"]) == s.target:
					cells.append(_cell_of(it["pos"]))
			var sn := _npc_of_role(s.target)
			if not sn.is_empty():
				cells.append(_cell_of(sn["pos"]))
		5, 6, 7, 9, 12:
			var mk := "captured" if s.kind == 12 else ("captured" if s.target == "heart" else s.target) if s.kind == 7 else ("boss" if s.kind == 9 else ("wtower" if s.target == "wizard" else "cave"))
			for m: Dictionary in surf_marks:
				if String(m["kind"]) == mk and not (mk == "boss" and poi_done.has(String(m.get("poi", "")))) \
						and not (mk == "captured" and poi_done.has(String(m.get("poi", "")))) \
						and not (mk == "village" and _village_saved(int(m.get("village", -1)))):
					cells.append(m["cell"])
			if s.kind == 7 and s.target == "home":
				cells.append(village_cell)
			if mk == "captured":
				cells = call("_cap_story_cells", s, cells)
		10:
			for it: Dictionary in interacts:
				if String(it["kind"]) == "elder" and not _village_saved(int(it.get("village", -1))):
					cells.append(_cell_of(it["pos"]))
	for c: Vector2i in cells:
		var d := Vector2(c - pc).length()
		if d < best:
			best = d
			if s.show_on_map:
				_story_cell = c
	if s.kind == 7 and best <= (float(call("_cap_story_near")) if s.target == "captured" or s.target == "heart" else (8.0 if s.target == "home" else 3.5)):
		story_n = s.count
	var hv := _story_have(s)
	if hv != _story_last:
		_story_last = hv
		_quest_hud()
	_story_check()

# раздел для списка справа под картой: глава цепочки и все её шаги (сделанные — бледно, текущий — с ходом)
func _story_section() -> Dictionary:
	var d := _story()
	var s := _story_step()
	if s == null:
		return {}
	var a := _story_from(story_i)
	var b := _story_to(story_i)
	var lines: Array = []
	for k in range(a, b):
		var st: StoryStepDef = d.steps[k]
		if st.skip:
			continue
		var t := _story_fmt(st.title)
		if k == story_i:
			var need := _story_need(st)
			var twin := _story_twin()
			if not twin.is_empty() and bool(twin.get("done", false)):
				lines.append({"text": "Сдать задание: %s" % _quest_giver_name(twin), "state": 4})
				continue
			if need > 1 or st.kind == 2:
				t += " — %d/%d" % [mini(_story_have(st), need), need]
			if st.kind == 4:
				# «сдать задание»: пока не готово — сам шаг, готово — кому отнести
				for q: Dictionary in quests:
					if bool(q.get("done", false)):
						t = "Сдать задание: %s" % _quest_giver_name(q)
						break
			lines.append({"text": t, "state": 1})
			if st.hint != "":
				lines.append({"text": _story_fmt(st.hint), "state": 3})
		elif k < story_i or _wdef().get("story_show_future") == true:
			lines.append({"text": t, "state": 0 if k < story_i else 2})
	return {"title": _story_chapter(a), "lines": lines}

# первый шаг главы, в которой стоит шаг i, и первый шаг следующей главы
func _story_from(i: int) -> int:
	while i > 0 and _story().steps[i].chapter == "":
		i -= 1
	return i

func _story_to(i: int) -> int:
	i += 1
	while i < _story().steps.size() and _story().steps[i].chapter == "":
		i += 1
	return i

# «Глава 1. Последнее солнце»; a — первый шаг главы
func _story_chapter(a: int) -> String:
	var d := _story()
	if d.steps[a].chapter == "":
		return "Путь героя"
	if d.chapter_title == "":
		return d.steps[a].chapter
	var n := 0
	for i in a + 1:
		if d.steps[i].chapter != "":
			n += 1
	return d.chapter_title.format({"n": n, "name": d.steps[a].chapter})

# сюжет строкой в окне заданий: глава, текущий шаг с подсказкой и ходом, что в этой главе уже пройдено
func _story_row() -> Dictionary:
	var sec := _story_section()
	if sec.is_empty():
		return {}
	var s := _story_step()
	var now := ""
	var hint := ""
	var was := ""
	var next := ""
	for l: Dictionary in sec["lines"]:
		match int(l["state"]):
			0: was += "\n✔ %s" % l["text"]
			1, 4: now = String(l["text"])
			2: next += "\n%s" % l["text"]
			3: hint += ("\n" if hint != "" else "") + String(l["text"])
	var t := "[color=#ffe08a]%s[/color]" % now
	if s.text != "":
		t += "\n\n" + _story_fmt(s.text)
	if hint != "":
		t += "\n\n[i]%s[/i]" % (hint.left(1).to_upper() + hint.substr(1))
	if was != "":
		t += "\n\n[color=#a8a69e]Пройдено:%s[/color]" % was
	if next != "":
		t += "\n\n[color=#a8a69e]Впереди:%s[/color]" % next
	var need := _story_need(s)
	var have := mini(_story_have(s), need)
	var gift: Array[String] = []
	if s.reward_gold > 0:
		gift.append("%d зол." % s.reward_gold)
	if s.reward_xp > 0 and _lv_on():
		gift.append("%d опыта" % _xp_worth("story", s.reward_xp))
	return {"title": sec["title"], "desc": t, "progress": float(have) / need if need > 1 else -1.0, "progress_text": "%d из %d" % [have, need] if need > 1 else "",
		"reward": "Награда: " + ", ".join(gift) if not gift.is_empty() else "", "story": true}

# пройденные главы — в журнал, последняя сверху
func _story_passed() -> Array:
	var d := _story()
	var out: Array = []
	if d == null or not d.enabled or not world_on:
		return out
	var a := 0
	while a < d.steps.size() and _story_to(a) <= story_i:
		var b := _story_to(a)
		var t := ""
		for i in range(a, b):
			if d.steps[i].skip:
				continue
			t += "[color=#ffe08a]✔ %s[/color]\n%s\n\n" % [_story_fmt(d.steps[i].title), _story_fmt(d.steps[i].text)]
		out.push_front({"title": _story_chapter(a), "desc": t.strip_edges(), "progress": -1.0, "done": true, "story": true})
		a = b
	return out

func _story_lines() -> Array[String]:
	var sec := _story_section()
	var out: Array[String] = []
	for l: Dictionary in sec.get("lines", []):
		if int(l["state"]) == 1:
			out.append(String(l["text"]))
	return out

# ───── ПОГОДА (world.tres «Погода», файлы config/weather/*.tres) ─────
# Погода сама меняется: каждая длится minutes, потом выбирается следующая по весам и плавно перетекает
# (weather_fade). Небо/свет/туман — через _atmo_target (как «Атмосфера» земель), дождь — кубики-капли вокруг камеры,
# молнии в грозу (металл в руках притягивает удар — успей убрать оружие, пока искрит).
var _wx_list: Array = []
var _wx_cur: WeatherDef = null
var _wx_prev: WeatherDef = null
var _wx_k := 1.0          # 0 — ещё прежняя погода, 1 — уже новая
var _wx_t := 0.0          # сколько осталось текущей, с
var _wx_rain: GPUParticles3D = null
var _wx_bolt_t := 0.0
var _wx_warn_t := -1.0    # металл искрит: столько секунд до удара в героя
var _wx_flash: ColorRect = null
var _wx_flash_a := 0.0
var _wx_slip_t := 0.0
var _wx_slipping := 0.0

# цвет теряет насыщенность (погода sky_grey): 0 — как есть, 1 — серый той же яркости
func _grey(c: Color, k: float) -> Color:
	if k <= 0.0:
		return c
	var l := c.r * 0.3 + c.g * 0.55 + c.b * 0.15
	return Color(lerpf(c.r, l, k), lerpf(c.g, l, k), lerpf(c.b, l, k), c.a)

func _wx_defs() -> Array:
	var wd := _wdef()
	if not _wx_list.is_empty():
		return _wx_list
	var dir := DirAccess.open("res://config/weather")
	if dir != null:
		var fs := dir.get_files()
		fs.sort()
		for f in fs:
			var fp := f.trim_suffix(".remap")
			if fp.ends_with(".tres"):
				var w2 := load("res://config/weather/" + fp) as WeatherDef
				if w2 != null:
					_wx_list.append(w2)
	return _wx_list

# значение погоды сейчас: смесь прежней и новой
func _wx_f(prop: String, def: float) -> float:
	var a := float(_wx_prev.get(prop)) if _wx_prev != null else def
	var b := float(_wx_cur.get(prop)) if _wx_cur != null else def
	return lerpf(a, b, _wx_k)

func _wx_c(prop: String) -> Color:
	var a: Color = _wx_prev.get(prop) if _wx_prev != null else Color(1, 1, 1)
	var b: Color = _wx_cur.get(prop) if _wx_cur != null else Color(1, 1, 1)
	return a.lerp(b, _wx_k)

func _wx_active() -> bool:
	return surface and world_on and _wdef().weather_on

# как зовётся погода, которую сейчас видно ("" — под землёй неба нет). Погода не меняется — всегда первая из списка
func _wx_title() -> String:
	if not surface or not world_on:
		return ""
	if not _wdef().weather_on or _wx_cur == null:
		var defs := _wx_defs()
		return (defs[0] as WeatherDef).title if not defs.is_empty() else ""
	return (_wx_prev if _wx_prev != null and _wx_k < 0.5 else _wx_cur).title

func _wx_pick() -> void:
	var defs := _wx_defs()
	if defs.is_empty():
		return
	var tot := 0.0
	for w: WeatherDef in defs:
		if w != _wx_cur:
			tot += w.weight
	var r := randf() * tot
	var next: WeatherDef = defs[0]
	for w: WeatherDef in defs:
		if w == _wx_cur:
			continue
		r -= w.weight
		if r <= 0.0:
			next = w
			break
	_wx_set(next)

func _wx_set(w: WeatherDef, instant := false) -> void:
	_wx_prev = _wx_cur
	_wx_cur = w
	_wx_k = 1.0 if instant or _wx_prev == null else 0.0
	_wx_t = randf_range(w.minutes.x, maxf(w.minutes.x, w.minutes.y)) * 60.0
	_wx_bolt_t = randf_range(w.lightning.x, maxf(w.lightning.x, w.lightning.y)) if w.lightning.y > 0.0 else 0.0
	if w.announce != "" and not instant:
		_log(w.announce, Color(0.75, 0.85, 1.0))

func _weather_tick(delta: float) -> void:
	if not _wx_active():
		if _wx_rain != null:
			_wx_rain.emitting = false
		return
	if _wx_cur == null:
		var defs := _wx_defs()
		if defs.is_empty():
			return
		_wx_set(defs[0], true)   # мир начинается с первой погоды в списке (обычно «Ясно»)
	var wd := _wdef()
	_wx_k = minf(1.0, _wx_k + delta / maxf(1.0, wd.weather_fade))
	_wx_t -= delta
	if _wx_t <= 0.0:
		_wx_pick()
	_wx_rain_tick(wd)
	_wx_lightning_tick(delta, wd)
	if _wx_flash != null:
		_wx_flash_a = maxf(0.0, _wx_flash_a - delta * 4.0)
		_wx_flash.color.a = _wx_flash_a
		_wx_flash.visible = _wx_flash_a > 0.01

# здесь дождя не видно совсем. Свой дом не в счёт: над ним дождь идёт, а под крышу не попадает → 12x_home.gd
func _rain_off(p: Vector3) -> bool:
	return _indoors(p)

# над головой крыша: дождь слышно глуше
func _rain_roof(p: Vector3) -> bool:
	return _indoors(p)

# ── карта укрытий для капель (rain_drop.gdshader): высота, ниже которой сухо, вокруг камеры. Считается по кусочку за кадр
const RC_N := 40           # клеток в стороне
const RC_RAYS := 160       # лучей за кадр
var _rc_tex: ImageTexture = null
var _rc_at := Vector2.INF  # середина готовой карты
var _rc_t := 0.0           # когда она сделана
var _rc_job := {}

func _rain_map_tick(wd: WorldDef, mat: ShaderMaterial) -> void:
	if not wd.rain_shelter:
		mat.set_shader_parameter("cover_size", 0.0)
		_rc_at = Vector2.INF
		_rc_job = {}
		return
	mat.set_shader_parameter("drip", _wx_f("tree_drip", 0.0))
	var cp := cam.global_position
	var me := Vector2(cp.x, cp.z)
	if _rc_job.is_empty():
		if me.distance_to(_rc_at) < 2.0 and _t - _rc_t < 4.0 and _t >= _rc_t:   # раз в 4 с — заново: дерево срубили, крышу положили
			return
		var side := wd.rain_area + 8.0
		var d := PackedFloat32Array()
		d.resize(RC_N * RC_N * 2)
		d.fill(cp.y - 20.0)
		_rc_job = {"me": me, "side": side, "y": cp.y, "d": d, "i": 0}
	var job := _rc_job
	var data: PackedFloat32Array = job["d"]
	var at: Vector2 = (job["me"] as Vector2) - Vector2.ONE * float(job["side"]) * 0.5
	var step := float(job["side"]) / RC_N
	var y0 := float(job["y"])
	var i := int(job["i"])
	var end := mini(RC_N * RC_N, i + RC_RAYS)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.exclude = _rain_soft()
	while i < end:
		var x := at.x + (i % RC_N + 0.5) * step
		@warning_ignore("integer_division")
		var z := at.y + (i / RC_N + 0.5) * step
		q.from = Vector3(x, y0 + 30.0, z)
		q.to = Vector3(x, y0 - 20.0, z)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and hit["collider"] is StaticBody3D:
			data[i * 2] = (hit["position"] as Vector3).y
		i += 1
	job["d"] = data
	job["i"] = i
	if i < RC_N * RC_N:
		return
	for t: Array in _rain_crowns(job["me"], float(job["side"]) * 0.71):
		var c: Vector2 = ((t[0] as Vector2) - at) / step - Vector2.ONE * 0.5
		var r := float(t[1]) * RAIN_CROWN / step
		var h := _crown_mid(t)
		for gz in range(maxi(0, ceili(c.y - r)), mini(RC_N - 1, floori(c.y + r)) + 1):
			for gx in range(maxi(0, ceili(c.x - r)), mini(RC_N - 1, floori(c.x + r)) + 1):
				var k := (gz * RC_N + gx) * 2 + 1
				if c.distance_to(Vector2(gx, gz)) <= r and h > data[k]:
					data[k] = h
	var img := Image.create_from_data(RC_N, RC_N, false, Image.FORMAT_RGF, data.to_byte_array())
	if _rc_tex == null:
		_rc_tex = ImageTexture.create_from_image(img)
	else:
		_rc_tex.update(img)
	mat.set_shader_parameter("cover", _rc_tex)
	mat.set_shader_parameter("cover_at", at)
	mat.set_shader_parameter("cover_size", float(job["side"]))
	_rc_at = job["me"]
	_rc_t = _t
	_rc_job = {}

func _wx_rain_tick(wd: WorldDef) -> void:
	var rain := _wx_f("rain", 0.0)
	var inside := _rain_off(player.global_position)
	if rain < 0.02:
		if _wx_rain != null:
			_wx_rain.emitting = false
		return
	if _wx_rain == null:
		_wx_rain = GPUParticles3D.new()
		_wx_rain.local_coords = false
		_wx_rain.top_level = true
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.gravity = Vector3.ZERO
		pm.spread = 0.0
		pm.particle_flag_align_y = true
		pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT   # крыши: _dom_rain (12x_home.gd)
		_wx_rain.process_material = pm
		var bx := BoxMesh.new()
		bx.size = wd.rain_drop
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/rain_drop.gdshader")
		bx.material = m
		_rc_at = Vector2.INF
		_wx_rain.draw_pass_1 = bx
		_wx_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wx_rain.amount = wd.rain_drops
		world_root.add_child(_wx_rain)
	var bx2 := _wx_rain.draw_pass_1 as BoxMesh
	if bx2 != null and bx2.size != wd.rain_drop:
		bx2.size = wd.rain_drop
	_rain_map_tick(wd, bx2.material as ShaderMaterial)
	if _wx_rain.amount != wd.rain_drops:
		_wx_rain.amount = wd.rain_drops
	var pm2 := _wx_rain.process_material as ParticleProcessMaterial
	var h := 16.0
	var wind := _wx_f("wind", 0.0)
	var dirv := Vector3(wind, -1.0, wind * 0.4).normalized()
	pm2.direction = dirv
	pm2.initial_velocity_min = wd.rain_speed
	pm2.initial_velocity_max = wd.rain_speed * 1.15
	pm2.emission_box_extents = Vector3(wd.rain_area * 0.5, 0.5, wd.rain_area * 0.5)
	pm2.color = _wx_c("rain_color")
	_wx_rain.lifetime = h * 1.4 / wd.rain_speed
	_wx_rain.visibility_aabb = AABB(Vector3(-wd.rain_area, -h * 2.0, -wd.rain_area), Vector3(wd.rain_area * 2.0, h * 3.0, wd.rain_area * 2.0))
	_wx_rain.amount_ratio = clampf(rain, 0.0, 1.0)
	_wx_rain.emitting = not inside
	var cp := cam.global_position
	_wx_rain.global_position = Vector3(cp.x - dirv.x * h, cp.y + h, cp.z - dirv.z * h)

func _wx_metal() -> bool:
	var w := _weapon()
	if not _wdef().metal_weapons.has(String(w.get("icon", ""))) or _indoors(player.global_position):
		return false
	for d: WeaponDef in _weapon_defs():   # картинка у деревянной биты та же, что у булавы
		if d.title == String(w.get("n", "")):
			return not d.no_metal
	return true

func _wx_lightning_tick(delta: float, wd: WorldDef) -> void:
	if _wx_cur == null or _wx_cur.lightning.y <= 0.0 or _wx_k < 0.6:
		_wx_warn_t = -1.0
		return
	# металл искрит: ещё есть время убрать оружие
	if _wx_warn_t >= 0.0:
		_wx_warn_t -= delta
		if randf() < delta * 12.0:
			_burst(player.global_position + Vector3(randf_range(-0.4, 0.4), 0.6 + randf() * 0.8, randf_range(-0.4, 0.4)), Color(0.75, 0.85, 1.0), 2, 2.0)
		if _wx_warn_t <= 0.0:
			_wx_warn_t = -1.0
			if _wx_metal():
				_wx_strike(player.global_position + Vector3(0, -0.9, 0), true)
			else:
				# убрал вовремя: бьёт рядом, но мимо (ближе 3 м молния ранит)
				var miss := player.global_position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(7.0, 12.0)
				miss.y = _surf_h(miss)
				_wx_strike(miss, false)
		return
	_wx_bolt_t -= delta
	if _wx_bolt_t > 0.0:
		return
	_wx_bolt_t = randf_range(_wx_cur.lightning.x, maxf(_wx_cur.lightning.x, _wx_cur.lightning.y))
	if _wx_metal() and randf() < _wx_cur.metal_strike:
		_wx_warn_t = wd.lightning_warn
		_log("Металл в руках искрит, молния совсем рядом", Color(1.0, 0.85, 0.4))
		Audio.play("spark", player.global_position)
		return
	var a := randf() * TAU
	var d := randf_range(wd.lightning_dist.x, maxf(wd.lightning_dist.x, wd.lightning_dist.y))
	var p := player.global_position + Vector3(cos(a) * d, 0.0, sin(a) * d)
	p.y = _surf_h(p)
	_wx_strike(p, false)

# удар молнии: столб из кубиков зигзагом с неба, вспышка экрана, гром (с задержкой по расстоянию)
func _wx_strike(p: Vector3, hit_hero: bool) -> void:
	var wd := _wdef()
	var root := Node3D.new()
	world_root.add_child(root)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.9, 0.95, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.8, 0.9, 1.0)
	m.emission_energy_multiplier = 4.0
	var top := p + Vector3(randf_range(-6, 6), 70.0, randf_range(-6, 6))
	var cur := top
	var steps := 14
	for i in steps:
		var t := float(i + 1) / float(steps)
		var nxt := top.lerp(p, t) + (Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5)) if i < steps - 1 else Vector3.ZERO)
		var seg := MeshInstance3D.new()
		var bx := BoxMesh.new()
		var len := cur.distance_to(nxt)
		bx.size = Vector3(0.35, len, 0.35)
		seg.mesh = bx
		seg.material_override = m
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(seg)
		var mid := (cur + nxt) * 0.5
		var up := (cur - nxt).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
		seg.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), mid)
		cur = nxt
	var l := OmniLight3D.new()
	l.light_color = Color(0.8, 0.88, 1.0)
	l.light_energy = 8.0
	l.omni_range = 40.0
	l.position = p + Vector3(0, 4, 0)
	root.add_child(l)
	get_tree().create_timer(0.22).timeout.connect(root.queue_free)
	_burst(p + Vector3(0, 0.3, 0), Color(0.85, 0.9, 1.0), 16, 6.0)
	if _wx_flash == null:
		_wx_flash = ColorRect.new()
		_wx_flash.color = Color(1, 1, 1, 0)
		_wx_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wx_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		fx_layer.add_child(_wx_flash)
	var dist := p.distance_to(player.global_position)
	_wx_flash_a = wd.lightning_flash * clampf(1.2 - dist / 120.0, 0.25, 1.0)
	shake = maxf(shake, clampf(0.5 - dist / 200.0, 0.05, 0.5))
	get_tree().create_timer(dist / 340.0).timeout.connect(func() -> void: Audio.play("thunder", p, 4.0))
	if hit_hero:
		last_hit_by = "молния"
		iframes = 0.0
		_hurt_player(max_hp * wd.lightning_damage, p + Vector3(1, 0, 0), {}, false)
		knock += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 6.0
	elif dist < 3.0:
		_hurt_player(max_hp * wd.lightning_damage * 0.5, p, {}, false)
	# враги рядом с ударом тоже получают
	for e: Dictionary in enemies:
		var en: Node3D = e.get("node")
		if en != null and is_instance_valid(en) and en.global_position.distance_to(p) < 3.5:
			e["stun"] = maxf(float(e["stun"]), 1.0)

# лазание по скалам в дождь: дороже и иногда соскальзываешь (вызывается из _wall_climb)
func _wx_climb_cost() -> float:
	return _wx_f("climb_cost", 1.0) if _wx_active() and not _indoors(player.global_position) else 1.0

func _wx_slip(delta: float) -> float:
	if not _wx_active():
		return 0.0
	if _wx_slipping > 0.0:
		_wx_slipping -= delta
		return CFG.wall_climb_speed * 1.6
	var s := _wx_f("climb_slip", 0.0)
	if s <= 0.01:
		return 0.0
	_wx_slip_t -= delta
	if _wx_slip_t <= 0.0:
		_wx_slip_t = randf_range(1.5, 4.0) / s
		if randf() < s:
			_wx_slipping = 0.45
			if CFG.text_popups:
				_popup(player.global_position + Vector3(0, 1.2, 0), "скользко!", Color(0.7, 0.85, 1.0))
	return 0.0

# ───── СПУТНИК (слот «Спутник», game_config «Спутник»): шарик из кубиков летает рядом и светит ─────

var _pet: Node3D = null
var _pet_light: OmniLight3D = null
var _pet_t := 0.0
func _pet_tick(delta: float) -> void:
	var it: Dictionary = equip.get("pet", {})
	var want := CFG.pet_on and String(it.get("pet", "")) == "orb" and scr != "create" and not Game.menu_bg and player != null
	if not want:
		if _pet != null:
			_pet.queue_free()
			_pet = null
		return
	if _pet == null or not is_instance_valid(_pet):
		_pet = _pet_build()
		world_root.add_child(_pet)
		_pet.global_position = player.global_position + Vector3(0, CFG.pet_height, 0)
	_pet_t += delta
	# кружит вокруг головы героя (от камеры не зависит), покачивается; догоняет плавно
	var a := _pet_t * CFG.pet_orbit_speed
	var tgt := player.global_position + Vector3(cos(a), 0, sin(a)) * CFG.pet_orbit + Vector3(0, CFG.pet_height + sin(_pet_t * CFG.pet_bob_speed) * CFG.pet_bob, 0)
	var d := tgt - _pet.global_position
	if d.length() > 25.0:
		_pet.global_position = tgt
	else:
		_pet.global_position += d * clampf(CFG.pet_follow * delta, 0.0, 1.0)
	_pet.rotation.y += delta * CFG.pet_spin
	# свет: днём слабее (pet_day_light), ночью и в пещерах — полный
	var night := 1.0
	if surface and has_method("_phase_name"):
		var h := fmod(day_time * 24.0, 24.0)
		night = 0.0 if (h > 7.0 and h < 19.0) else 1.0
	_pet_light.light_energy = lerpf(CFG.pet_light * CFG.pet_day_light, CFG.pet_light, night if surface else 1.0)
	_pet_light.omni_range = CFG.pet_light_range
	_pet_light.light_color = CFG.pet_color.lerp(Color.WHITE, 0.5)

func _pet_build() -> Node3D:
	var root := Node3D.new()
	root.name = "Pet"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = CFG.pet_color
	mat.emission_enabled = true
	mat.emission = CFG.pet_color
	mat.emission_energy_multiplier = CFG.pet_glow
	var core := StandardMaterial3D.new()
	core.albedo_color = CFG.pet_color.lightened(0.6)
	core.emission_enabled = true
	core.emission = CFG.pet_color.lightened(0.6)
	core.emission_energy_multiplier = CFG.pet_glow * 1.5
	if AnimeBuild.on():   # один мягкий светящийся шарик
		for r: Array in [[1.25, mat], [0.7, core]]:
			var ball := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = CFG.pet_size * 0.5 * float(r[0])
			sp.height = sp.radius * 2.0
			sp.radial_segments = 20
			sp.rings = 10
			ball.mesh = sp
			ball.material_override = r[1]
			ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(ball)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = 0.45
		_pet_light = OmniLight3D.new()
		_pet_light.shadow_enabled = CFG.pet_shadows
		root.add_child(_pet_light)
		return root
	# шарик из кубиков: 3×3×3 без углов
	var v := CFG.pet_size / 3.0
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * v
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				if absi(x) + absi(y) + absi(z) >= 3:
					continue
				var mi := MeshInstance3D.new()
				mi.mesh = bm
				mi.material_override = core if (x == 0 and y == 0 and z == 0) else mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.position = Vector3(x, y, z) * v
				root.add_child(mi)
	_pet_light = OmniLight3D.new()
	_pet_light.shadow_enabled = CFG.pet_shadows
	root.add_child(_pet_light)
	return root

# ───── ГЕРОЙ ИЗ .aseprite (game_config hero_sprites_aseprite): кадры берутся прямо из файла, после сохранения — сразу в игре ─────

var _ase_cache := {}
var _ase_mtime := 0
var _ase_check := 0.0
func _hero_ase() -> Dictionary:
	if not CFG.hero_sprites or not CFG.hero_sprites_pixel_art or CFG.hero_sprites_aseprite == "" or not FileAccess.file_exists(CFG.hero_sprites_aseprite):
		return {}
	var mt := FileAccess.get_modified_time(CFG.hero_sprites_aseprite)
	if mt != _ase_mtime or _ase_cache.is_empty():
		_ase_mtime = mt
		_ase_cache = PartSprite.ase_parts(CFG.hero_sprites_aseprite)
	return _ase_cache

func _hero_anim_tick(delta: float) -> void:
	_hh_t -= delta
	if _hh_t <= 0.0 and OS.has_feature("editor"):
		_hh_t = 0.5
		_hero_hot_cfg()
	if not CFG.hero_spr() or tp_root == null or not is_instance_valid(tp_root):
		return
	var model := tp_root.get_node_or_null("Model")
	if model == null:
		return
	# что делает герой — по этому выбирается тег walk/…, run/…, air/… в .aseprite
	var hv := Vector2(player.velocity.x, player.velocity.z).length()
	var an := "idle"
	if not player.is_on_floor() and not bool(get("swimming")):
		an = "air"
	elif hv > 3.9:
		an = "run"
	elif hv > 0.3:
		an = "walk"
	model.set_meta("anim", an)
	# сохранила файл в Aseprite — перечитать
	_ase_check -= delta
	if _ase_check <= 0.0 and CFG.hero_sprites_pixel_art and CFG.hero_sprites_aseprite != "":
		_ase_check = 1.0
		if FileAccess.file_exists(CFG.hero_sprites_aseprite) and FileWatch.time(CFG.hero_sprites_aseprite) != _ase_mtime:
			_hero_relook()
			_log("Картинки героя обновлены из Aseprite", Color(0.8, 0.9, 1.0))

# правка hero_look.tres или спрайтовых полей game_config в редакторе (с сохранением, Ctrl+S) — сразу в игре, без F9
var _hh_mt := {}
var _hh_t := 0.0
func _hero_hot_cfg() -> void:
	var lp := "res://config/hero_look.tres"
	var gp := "res://config/game_config.tres"
	var ml := FileWatch.time(lp) if FileAccess.file_exists(lp) else 0
	var mg := FileWatch.time(gp) if FileAccess.file_exists(gp) else 0
	var mo := HeroParts.stamp(_hero_look())   # свои части: файл .vox пересохранили — сразу в игре
	if _hh_mt.is_empty():
		_hh_mt = {"l": ml, "g": mg, "o": mo}
		return
	var redo := mo != int(_hh_mt["o"])
	if ml != int(_hh_mt["l"]):
		# новые значения — прямо в тот же объект внешности, который держит игра
		var nl := ResourceLoader.load(lp, "", ResourceLoader.CACHE_MODE_IGNORE) as HeroLookDef
		var base: HeroLookDef = CFG.hero_look if CFG.hero_look != null else load(lp) as HeroLookDef
		if nl != null and base != null:
			for p in nl.get_property_list():
				if p.usage & PROPERTY_USAGE_STORAGE and p.name != "script" and p.name != "resource_path":
					base.set(p.name, nl.get(p.name))
		redo = true
		_figure_show()
	if mg != int(_hh_mt["g"]):
		var nc := ResourceLoader.load(gp, "", ResourceLoader.CACHE_MODE_IGNORE) as GameConfig
		if nc != null:
			for k: String in ["hero_sprites", "hero_sprites_folder", "hero_sprites_vertical", "hero_sprites_pixel_art",
					"hero_sprites_pixel_folder", "hero_sprites_aseprite", "hero_sprites_pixel", "hero_portrait_model",
					"hero_sprites_depth", "hero_sprites_side_hold", "hero_sprites_side_by_body", "hero_sprites_tilt", "hero_sprites_high", "hero_sprites_low",
					"pixel_view", "pixel_view_px", "pixel_view_mobs", "pixel_view_gear", "pixel_view_things", "pixel_view_npcs",
					"pet_orbit", "pet_orbit_speed", "pet_height", "pet_color", "pet_size", "pet_glow", "pet_light", "pet_light_range"]:
				if CFG.get(k) != nc.get(k):
					CFG.set(k, nc.get(k))
					redo = true
			if _pet != null:
				_pet.queue_free()
				_pet = null
	_hh_mt = {"l": ml, "g": mg, "o": HeroParts.stamp(_hero_look())}
	if redo:
		_ase_cache = {}
		_hero_relook()
		_log("Герой обновлён из настроек", Color(0.8, 0.9, 1.0))
