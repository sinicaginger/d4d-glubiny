extends "res://scripts/dungeon/11b_builder.gd"
# ГЛУБИНЫ · подземелье · забег: старт, этажи, конец забега, расстановка объектов
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── ЗАБЕГ ─────────────────────────

# то, что герой умеет сам, без вещей: класс и купленные улучшения. Реликвии и благословения прибавляются сверху
func _s_base() -> void:
	S = {"dmg": 0.0, "rate": 1.0, "spd": 0.0, "pierce": 0, "bounce": 0, "homing": 0.0, "burn": false, "chill": false,
		"bomb": false, "pel": 0, "crit": 0.0, "steal": 0.0, "orbs": 0, "mana": 0.0, "mregen": 0.0, "rage": false, "luck": 0.0,
		"feather": false, "grimoire": false, "revive": 0, "whisper": false, "goldm": 1.0, "hp": 0.0, "big": 1.0, "sregen": 0.0,
		"map": false, "armor": 0.0, "hpmul": 1.0, "melee": 0.0, "trophy": 0, "shop": 1.0}
	var cdef := Game.hero_def(cls)
	S["hp"] = cdef.hp_bonus
	S["armor"] = cdef.armor_bonus
	S["mana"] = cdef.mana_bonus
	S["mregen"] = cdef.mana_regen_bonus
	S["spd"] = cdef.speed_bonus
	S["sregen"] = cdef.stamina_regen_bonus
	S["crit"] = cdef.crit_bonus
	S["goldm"] = (1.0 + cdef.gold_bonus) * CFG.gold_mult
	for p: PerkDef in Game.owned_perks():
		S["hp"] = float(S["hp"]) + p.hp_bonus
		S["mana"] = float(S["mana"]) + p.mana_bonus
		S["armor"] = float(S["armor"]) + p.armor_bonus
		S["dmg"] = float(S["dmg"]) + p.damage_bonus
		S["spd"] = float(S["spd"]) + p.speed_bonus
		S["goldm"] = float(S["goldm"]) + p.gold_bonus
		S["sregen"] = float(S["sregen"]) + STAMINA_REGEN * p.stamina_regen_bonus
		S["luck"] = float(S["luck"]) + p.luck_bonus
		S["shop"] = float(S["shop"]) * (1.0 - p.shop_discount)
		if p.reveal_map:
			S["map"] = true

# простой щит без случайных свойств: 0 — деревянный, 1 — железный, 2 — стальной
func _plain_shield(k: int) -> Dictionary:
	var shs: Array = [{"slot": "shield", "rarity": 0, "name": "Деревянный щит", "block": 0.75, "angle": 80.0, "smult": 1.25, "slow": 0.65, "armor": 1.0, "value": 10},
		{"slot": "shield", "rarity": 1, "name": "Железный щит", "block": 0.88, "angle": 85.0, "smult": 1.0, "slow": 0.6, "armor": 2.0, "value": 30},
		{"slot": "shield", "rarity": 2, "name": "Стальной щит", "block": 0.94, "angle": 95.0, "smult": 0.85, "slow": 0.62, "armor": 3.0, "value": 60}]
	var sh: Dictionary = shs[clampi(k, 0, 2)]
	_shield_look(sh)
	return sh

# рюкзак и надетое нового героя. Сколько чего — P → «Мир» → «Герой» → «★ Вещи в начале игры» (scripts/ui/lab_start.gd)
func _start_items() -> void:
	inv.clear()
	for i in INV_SIZE:
		inv.append({})
	equip.clear()
	# класс героя и купленные улучшения — из game_config (HeroClassDef, PerkDef)
	var cdef := Game.hero_def(cls)   # классы выключены — общий герой, config/hero_start.tres
	var perks := Game.owned_perks()
	var slot := 0
	var more: Array[Dictionary] = []   # третье оружие и дальше — в рюкзак
	for wn: String in cdef.start_weapons:
		var w := _make_weapon(0, wn, not Game.classes_on())   # без классов — простое, без случайных свойств: старт у всех один
		if slot < 2:
			inv[slot] = w
			slot += 1
		else:
			more.append(w)
	var sh_lvl := cdef.shield_level
	var heals := cdef.heals
	for p: PerkDef in perks:
		heals += p.extra_heal_potions
		if sh_lvl >= 0:
			sh_lvl += p.shield_upgrade
	if sh_lvl >= 0:
		equip["shield"] = _plain_shield(sh_lvl)
	if cdef.coat:
		equip["body"] = {"slot": "body", "rarity": 0, "name": "Потёртая стёганка", "armor": 2.0, "value": 8, "icon": "chest", "ov": (ARMOR_TINT[0] as Dictionary).duplicate()}
	if heals > 0:
		inv[2] = _make_heal(heals)
	# стрелы: сколько в настройке. С классами — полный колчан лучнику, остальным немного (вдруг найдёт лук)
	var has_bow := false
	for i in 2:
		if not inv[i].is_empty() and String(inv[i].get("type", "")) == "bow" and not inv[i].has("noammo"):
			has_bow = true
	var arrows := CFG.start_arrows if has_bow or not Game.classes_on() else 8
	if arrows > 0:
		inv[3] = _make_arrows(arrows)
	if cdef.bombs > 0:
		inv[4] = _make_bombs(cdef.bombs)
	# случайное запасное оружие — каждый забег начинается немного по-разному
	var spare := _make_weapon(0) if cdef.spare_weapon else {}
	if not spare.is_empty() and not spare.has("mod") and randf() < 0.6:
		_weapon_mod(spare, String(spare.get("g", "m")))
	if spare.is_empty():
		pass
	elif slot < 2:
		inv[slot] = spare
	elif not CFG.builder:
		inv[5] = spare
	else:
		inv[HOTBAR] = spare   # в рюкзак: слот 6 хотбара — строительный жезл
	if CFG.builder:
		inv[5] = _make_builder()
	if call("_rope_def").enabled and int(call("_rope_def").start_count) > 0:
		inv[HOTBAR + 1] = _make_rope(int(call("_rope_def").start_count))
	if CFG.umbrella and CFG.start_umbrella and inv[HOTBAR + 2].is_empty():
		inv[HOTBAR + 2] = _make_umbrella()
	for w: Dictionary in more:
		var at := inv.find({}, HOTBAR)
		if at >= 0:
			inv[at] = w

# пульт: тот же набор герою, который уже играет. Своё у него остаётся
func _start_give() -> String:
	var was_inv := inv.duplicate()
	var was_eq := equip.duplicate()
	_start_items()
	var kit: Array = inv.filter(func(it: Dictionary) -> bool: return not it.is_empty())
	for k: String in equip:
		if (was_eq.get(k, {}) as Dictionary).is_empty():
			was_eq[k] = equip[k]
		else:
			kit.append(equip[k])
	inv.assign(was_inv)
	equip.assign(was_eq)
	var gl: Resource = call("_glow_def")
	if gl.enabled and gl.start_count > 0:
		kit.append(call("_make_glow", gl.start_count))
	set("torches", int(get("torches")) + _wdef().torches_start)
	var lost := kit.filter(func(it: Dictionary) -> bool: return not _add_to_inv(it)).size()
	_recalc()
	call("_hero_save")
	return "Набор у тебя" if lost == 0 else "Рюкзак полон, не влезло вещей: %d" % lost

func _new_run(c: int) -> void:
	cls = clampi(c, 0, CLASSES.size() - 1)
	loc = Game.run_loc.duplicate(true)
	if loc.is_empty():
		loc = {"id": "crypt", "name": "Забытая крипта", "biome": "crypt", "floors": 3, "tier": 0, "levels": []}
	var lv: Array = loc.get("levels", [])
	last_floor = lv.size() if not lv.is_empty() else maxi(1, int(loc.get("floors", 3)))
	run_floor = 1
	floor_level = 1 + int(loc.get("tier", 0)) * 2
	stat_prev = {}
	stat_notes.clear()
	relic_card = {}
	kills = 0
	last_hit_by = ""
	rarity_pity = 0
	run_gold = 0
	level = 1
	xp = 0
	hot_sel = 0
	relics.clear()
	timed.clear()
	iframes = 0.0
	attack_cd = 0.0
	swing_t = 0.0
	swing_what = ""
	swing_pending = false
	blocking = false
	guard_break = 0.0
	knock = Vector3.ZERO
	big_map = false
	spirit_t = 0.0
	identified.clear()
	held = {}
	_s_base()
	# каждый забег 15 цветов зелий получают 15 случайных эффектов из 20
	var effs: Array = POTION_FX.keys()
	effs.shuffle()
	potion_map.clear()
	for i in POTION_COLORS.size():
		potion_map[i] = effs[i]
	_start_items()
	var cdef := Game.hero_def(cls)
	if hud_ui.has_method("set_portrait"):
		hud_ui.set_portrait(ClassPortraits.texture(cdef.id, cdef.portrait))   # портрет в рамке слева вверху
		# у класса нет своей картинки — портрет из модели героя, как у жителей (game_config hero_portrait_model)
		set("_hp_want", cdef.portrait == null and CFG.hero_portrait_model)
	_recalc()
	player_hp = max_hp
	mana = max_mana
	stamina = MAX_STAMINA
	sv["runs"] = int(sv.get("runs", 0)) + 1
	_save()
	_set_scr("play")
	tp_on = CFG.third_person
	orb_yaw = player.rotation.y
	orb_pitch = -0.25
	orb_pos = Vector3.ZERO
	_ro_start()
	if hud_ui.has_method("clear_log"):
		log_acc.clear()
		hud_ui.clear_log()
	world_on = false
	if bool(loc.get("surface", false)):
		await _world_begin()   # надмир: 12b_world.gd
		return
	_build_floor()
	if Game.owned_perks().any(func(p: PerkDef) -> bool: return p.start_relic):
		_apply_relic(_roll_relic())
	_title("%s · этаж 1/%d" % [loc["name"], last_floor], 3.5)
	_say("Ищи люк вниз. Бей бочки — в них золото. Алтари хранят реликвии.")

func _is_custom_floor() -> bool:
	var lv: Array = loc.get("levels", [])
	return run_floor - 1 < lv.size()

func _is_boss_floor() -> bool:
	if bool(loc.get("surface", false)):
		return false
	if _is_custom_floor():
		return level_boss
	return run_floor >= last_floor

func _next_floor() -> void:
	floor_level += 1
	run_floor += 1
	if floor_level > int(sv.get("best", 0)):
		sv["best"] = floor_level
	_build_floor()
	var bn: String = loc["name"]
	if _is_boss_floor():
		_title("%s · этаж %d/%d" % [bn, run_floor, last_floor], 3.5)
		_say("Здесь логово: %s. Выход откроется после победы." % _boss_name(String(biome["boss"])), 5.0, Color(1.0, 0.6, 0.5))
	else:
		_title("%s · этаж %d/%d" % [bn, run_floor, last_floor], 3.0)
	_quest_on_floor()

func _end_run(won: bool) -> void:
	if scr != "play" and scr != "pause" and scr != "inv" and scr != "shop":
		return
	if _world_end_run(won):   # надмир: наверх или в таверну, без экрана конца (12b_world.gd)
		return
	inv_root.visible = false
	end_won = won
	sv["kills"] = int(sv.get("kills", 0)) + kills
	if floor_level > int(sv.get("best", 0)):
		sv["best"] = floor_level
	if won:
		sv["wins"] = int(sv.get("wins", 0)) + 1
	end_stats = "%s · %s, этаж %d/%d\n%sубито врагов %d · золото +%d · реликвий %d" % [
		("Класс: " if Game.classes_on() else "") + _hero_title(), loc["name"], run_floor, last_floor, "Уровень %d · " % level if _lv_on() else "", kills, maxi(0, run_gold), relics.size()]
	_save()
	_clear_world()
	_set_scr("end")
	Game.last_result = "win" if won else "lose"
	if won:
		Game.mark_cleared(String(loc.get("id", "")))
	_save()
	end_ui.open(won, end_stats, String(loc.get("return", "")) != "", last_hit_by)

func _make_theme() -> Dictionary:
	var b: Dictionary = Game.biome(String(loc.get("biome", "crypt")))
	biome = b
	return _theme_of(b)

# Ярусы этажа — разные биомы (game_config → «Биомы на этаже»): верхний — биом локации,
# нижние — следующие по biome_order, со сдвигом на номер этажа, чтобы этажи не повторялись.
func _setup_zone_biomes() -> void:
	zone_themes.clear()
	zone_biomes.clear()
	if not CFG.layered_biomes or _is_boss_floor() or _is_custom_floor():
		return
	var order: Array[String] = []
	for id: String in CFG.biome_order:
		if Game.biomes.has(id) and id != String(biome.get("id", "")):
			order.append(id)
	if order.is_empty():
		return
	zone_themes.append(theme)
	zone_biomes.append(biome)
	var start := maxi(0, CFG.biome_order.find(String(biome.get("id", ""))))
	for z in range(1, _zones()):
		var id: String = order[(start + z - 1 + run_floor - 1) % order.size()]
		var b: Dictionary = Game.biome(id)
		zone_biomes.append(b)
		zone_themes.append(_theme_of(b, 0.06 * float(z)))   # ниже — темнее

# туман под землёй: общий (сцена dungeon.tscn) или свой у биома (файл биома → own_air)
var _air_was := {}

func _biome_air() -> void:
	if _air_was.is_empty():
		_air_was = {"c": env.fog_light_color, "e": env.fog_light_energy, "as": env.ambient_light_source, "ac": env.ambient_light_color, "ae": env.ambient_light_energy}
	var own := bool(biome.get("own_air", false))
	env.fog_light_color = biome["fog"] if own else _air_was["c"]
	env.fog_light_energy = 1.0 if own else float(_air_was["e"])
	var lit := float(biome.get("own_light", 0.0))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if lit > 0.0 else _air_was["as"]
	env.ambient_light_color = (biome["light"] as Color).lerp(Color.WHITE, 0.45) if lit > 0.0 else _air_was["ac"]
	env.ambient_light_energy = lit if lit > 0.0 else float(_air_was["ae"])
	call("_cv_air")   # рисованные пещеры: темнота вместо яркого тумана (07d2_cave_look.gd)

func _theme_of(b: Dictionary, extra_dark := 0.0) -> Dictionary:
	var wall: Color = b["wall"]
	var fl: Color = b["floor"]
	var depth := float(run_floor - 1) * 0.05 + extra_dark
	return {"wall": wall.darkened(depth), "floor": fl.darkened(depth), "cave": wall.darkened(depth + 0.08),
		"light": b["light"], "fog": b["fog"], "glow": b["glow"], "pit": b["pit"], "pn": b["pn"]}

# ───────────────────────── ПОСТРОЕНИЕ ЭТАЖА ─────────────────────────

func _clear_world() -> void:
	key_holder = {}
	set("exit_tun", {})
	_bld_reset()
	for c in world_root.get_children():
		c.queue_free()
	for o in orb_nodes:
		o.queue_free()
	orb_nodes.clear()
	enemies.clear()
	_skills_clear()   # град, повторы и стойкость не переходят на новый этаж
	_lock_clear()   # прицел держал удалённого врага → «previously freed instance» после смерти
	projectiles.clear()
	pickups.clear()
	barrels.clear()
	interacts.clear()
	people.clear()
	_people_live.clear()
	fx.clear()
	torch_lights.clear()
	crack_nodes.clear()
	vox_cells.clear()
	vox_layers.clear()
	lk_digs.clear()
	lk_dig_floor.clear()
	debris_nodes.clear()
	climbs.clear()
	call("_rope_clear")
	climb_links.clear()
	flights.clear()
	flight_at.clear()
	closet_cells.clear()
	liq_kind.clear()
	liquid_lvl.clear()
	waterfalls.clear()
	decks.clear()
	ambush_spots.clear()
	waves.clear()
	webs.clear()
	focus_enemy = {}

# вид загрузки: у экрана загрузки (scripts/autoload/loading.gd) для каждого свои замеры времени
func _load_kind() -> String:
	if not bool(loc.get("surface", false)):
		return "cave"
	if Game.nature_only():
		return "menu"
	var here := _stages_ready()
	_stage_fetch()   # готовый мир с диска — и полоска меряет его по своим прошлым входам, а не по долгой постройке
	return "%s %d" % ["back" if here else "ready" if _stages_ready() else "world", _wdef().size_cells]

func _build_floor() -> void:
	if Game.menu_slow:
		await _build_floor_now()   # мир за кнопками меню: по частям, без экрана загрузки (_breath)
		return
	Loading.begin(_load_kind(), get_viewport())
	await _build_floor_now()
	call("_menu_warm")   # окна меню — под экраном загрузки (13c_menu.gd)
	Loading.finish()
	if Loading.is_open():
		iframes = maxf(iframes, 3.0)   # пока экран загрузки тает, героя не ранят

func _build_floor_now() -> void:
	if bool(loc.get("surface", false)):
		await _build_surface()   # надмир: 07f_surface.gd
		return
	if surface:
		surface = false
		call("_cast_set", null)   # под землёй солнца нет
		_surface_env(false)
		_surf_wait_all()   # фоновые куски надмира больше не нужны
	MAP_W = 64
	MAP_H = 64
	_clear_world()
	gen_rng.seed = randi()
	floor_key = true   # запрёт люк _populate, если на этаже есть страж с ключом
	level_boss = false
	level_hunters = true
	theme = _make_theme()
	_setup_zone_biomes()
	_biome_air()
	if _is_custom_floor():
		_build_custom_floor(String((loc["levels"] as Array)[run_floor - 1]))
		return
	Loading.step("map")
	_gen_map()
	var closets := _add_closets()
	traps.clear()
	boss_alive = false
	Engine.time_scale = 1.0
	var th := theme
	pool_map = PackedByteArray()
	pool_map.resize(MAP_W * MAP_H)
	pool_map.fill(0)
	var far_f: Dictionary = feats[0]
	for f: Dictionary in feats:
		if int(f["dist"]) > int(far_f["dist"]) and String(f["kind"]) != "cavern":
			far_f = f
	for f: Dictionary in feats:
		if bool(f.get("is_last", false)) and int(f["dist"]) >= 0:
			far_f = f   # комната-заготовка «выход»/«босс»
	stairs_cell = far_f["center"]
	# комнаты из каталога: форма, высоты, жидкости (08b_rooms.gd)
	Loading.step("rooms")
	_assign_rooms(far_f)
	_shape_rooms()
	_storeys()
	if _classic() and CFG.cave_puddles:
		_gen_pools()   # лужи в пещерах, когда высоты уже на месте
	_ensure_reach()
	bridge_cells.clear()
	_gen_world_features(far_f)   # пропасти поперёк залов — только если ничего не отрезают (проверка внутри)
	_apply_prefab_holes()         # пропасти, мосты и хрупкие стены из комнат-заготовок
	call("_exit_tunnel_carve")    # первый этаж пещеры надмира: углубление к белому свету — выход наружу (12b)
	var fixes_before := reach_fixes
	_ensure_reach()              # вторая проверка: пропасть могла сделать обрыв односторонним
	reach_fixes += fixes_before
	_finalize_ceilings()
	_compute_detour()
	explored = PackedByteArray()
	explored.resize(MAP_W * MAP_H)
	explored.fill(0)
	if bool(S.get("map", false)) or timed.has("mapfloor"):
		for i in explored.size():
			if grid[i] != ROCK:
				explored[i] = 1
	flow_from = Vector2i(-999, -999)
	if not own_env:
		env.background_color = th["fog"]
		env.fog_light_color = th["fog"]
	Loading.step("walls")
	_build_geometry(th)
	Loading.step("collision")
	_build_collision()
	_spawn_flights()
	if not _is_boss_floor():
		_spawn_hatch(stairs_cell)
	merchant_cell = Vector2i(-1, -1)
	var cands: Array[Dictionary] = []
	for f2: Dictionary in feats:
		if f2 != feats[0] and f2 != far_f and int(f2["dist"]) > 6 and not PLANNED.has(String(f2.get("room", ""))) and String(f2["kind"]) != "cavern":
			cands.append(f2)
	for i in range(cands.size() - 1, 0, -1):
		var j := gen_rng.randi_range(0, i)
		var tmp: Dictionary = cands[i]
		cands[i] = cands[j]
		cands[j] = tmp
	if CFG.merchant and not cands.is_empty() and (not _is_boss_floor() or gen_rng.randf() < CFG.merchant_boss_chance):
		var mf: Dictionary = cands.pop_back()
		mf["merchant"] = true
		merchant_cell = _spot_near(_free_cell_near(mf["center"]))
		if merchant_cell.x >= 0:
			_spawn_merchant(merchant_cell)
	# алтарь с реликвией на каждом этаже
	if CFG.relic_altar and CFG.relics_enabled and not cands.is_empty():
		var af: Dictionary = cands.pop_back()
		var ac := _spot_near(_free_cell_near(af["center"]))
		if ac.x >= 0:
			_spawn_altar(ac, _roll_relic())
	# комнаты-события: кровавый алтарь, фонтан, колесо фортуны, святилище
	var evs: Array[String] = ["devil", "fountain", "wheel", "shrine"]
	var ev0 := gen_rng.randi() % evs.size()
	evs = evs.slice(ev0) + evs.slice(0, ev0)
	var n_ev := CFG.events_per_floor
	for k in range(n_ev):
		if cands.is_empty():
			break
		var ef: Dictionary = cands.pop_back()
		var ec := _spot_near(_free_cell_near(ef["center"]))
		if ec.x >= 0:
			_spawn_event(ec, evs[k % evs.size()])
	for cl: Dictionary in closets:
		var secret := bool(cl["secret"])
		if secret and gen_rng.randf() < CFG.secret_altar_chance and not _has_prop(cl["cell"]):
			_spawn_altar(cl["cell"], _roll_relic())
		else:
			_spawn_chest(cl["cell"], 2 if secret else 1, -(cl["dir"] as Vector2i))
		if secret:
			_spawn_crack(cl["crack"], th)
	# два сундука на этаже: оружейный в первой трети пути и обычный во второй
	var path: Array[Dictionary] = []
	for f3: Dictionary in feats:
		if f3 != feats[0] and f3 != far_f:
			path.append(f3)
	path.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["dist"]) < int(y["dist"]))
	for k in range(CFG.path_chests):
		if path.is_empty():
			break
		var pf: Dictionary = path[clampi(path.size() * (1 + k) / (CFG.path_chests + 1), 0, path.size() - 1)]
		var cc := _edge_cell_in(pf)
		if cc.x >= 0 and not _has_prop(cc):
			_spawn_chest(cc, 0, Vector2i.ZERO)
			if k == 0 and CFG.weapon_chest:
				(interacts[interacts.size() - 1] as Dictionary)["weapon"] = true
	Loading.step("inside")
	_spawn_bridges()
	_spawn_weak_floors()
	_spawn_doors()
	_spawn_prefab_marks(th)       # объекты, нарисованные в комнатах-заготовках
	_furnish_rooms()
	_spawn_climbs()
	_spawn_liquids()
	_spawn_plates()
	_spawn_stalactites()
	_decorate(th)
	_spawn_traps()
	_tunnel_surprises()
	Loading.step("mobs")
	_populate(far_f)
	_loot_by_path()
	Loading.step("cave_end")
	_finish_floor()
	call("_exit_tunnel_build")

# крюк через клетку: (от старта до неё) + (от неё до люка) − (от старта до люка), в шагах по клеткам
func _compute_detour() -> void:
	var ds := _bfs(start_cell, 99999)
	var de := _bfs(stairs_cell, 99999, true)
	path_detour = PackedInt32Array()
	path_detour.resize(MAP_W * MAP_H)
	path_detour.fill(-1)
	var direct := ds[_idx(stairs_cell.x, stairs_cell.y)]
	if direct < 0:
		return
	for i in path_detour.size():
		if ds[i] >= 0 and de[i] >= 0:
			path_detour[i] = ds[i] + de[i] - direct

func _detour_at(c: Vector2i) -> int:
	if path_detour.is_empty() or not _inb(c.x, c.y):
		return -1
	return path_detour[_idx(c.x, c.y)]

# game_config → loot_off_path: на прямом пути сундуки беднее, в дальних ответвлениях богаче
func _loot_by_path() -> void:
	if not CFG.loot_off_path:
		return
	for it: Dictionary in interacts:
		if String(it["kind"]) != "chest" or it.has("weapon"):
			continue
		var d := _detour_at(_cell_of(it["pos"]))
		if d < 0:
			continue
		var q := int(it["quality"])
		if d <= 3:
			q = maxi(0, q - 1)
		elif d >= 14:
			q = mini(2, q + 1)
		it["quality"] = q
		var spr := it.get("sprite") as Sprite3D
		if spr != null:
			spr.modulate = Color(1.0, 0.85, 1.0) if q >= 2 else Color.WHITE

# общее завершение постройки этажа (и для случайного, и для своего уровня)
func _finish_floor() -> void:
	floor_time = 0.0
	cavein_t = randf_range(10.0, 20.0)
	hunt_t = CFG.hunt_after_sec
	hunt_n = CFG.hunt_size
	falling = 0.0
	compass_on = false
	var sp := _cc(start_cell)
	player.position = Vector3(sp.x, sp.y + 1.0, sp.z)
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = player.position.y
	was_floor = true
	player.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	knock = Vector3.ZERO
	if bool(S.get("tmap", false)):
		for it: Dictionary in interacts:
			var ic: Vector2i = _cell_of(it["pos"])
			explored[_idx(ic.x, ic.y)] = 1
	_reveal()

# лужи в пещерах: только внутри просторных мест (вокруг 8 клеток пола) — их всегда можно обойти
func _gen_pools() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = gen_rng.randi()
	noise.frequency = 0.16
	var made: Array[Vector2i] = []
	for y in range(1, MAP_H - 1):
		for x in range(1, MAP_W - 1):
			var c := Vector2i(x, y)
			var i := _idx(x, y)
			if grid[i] != FLOOR or cave_map[i] == 0 or pool_map[i] == 1:
				continue
			if c.distance_to(start_cell) < 5.0 or c.distance_to(stairs_cell) < 3.0:
				continue
			var room := ""
			for f: Dictionary in feats:
				if (f["rect"] as Rect2i).has_point(c):
					room = String(f.get("room", ""))
			if room != "" and room != "hall" and room != "terraces" and room != "collapsed":
				continue
			if CFG.puddle_amount <= 0.0 or noise.get_noise_2d(float(x), float(y)) <= 0.6 - 0.6 * CFG.puddle_amount:
				continue
			var inner := true
			for d: Vector2i in N8:
				if not _walk(c + d) or absf(_fh(c + d) - _fh(c)) > 0.01:
					inner = false
			if inner:
				made.append(c)
	for c: Vector2i in made:
		_make_pool(c, 0.6, String(_theme_at(c).get("pn", "вода")))
	# обходимость: если без луж куда-то не попасть — убираем лужи
	if not made.is_empty():
		var ok := true
		var dry := _bfs_dry(start_cell)
		var full := _bfs(start_cell, 99999)
		for i in grid.size():
			if grid[i] == FLOOR and pool_map[i] == 0 and dry[i] < 0 and full[i] >= 0:
				ok = false
				break
		if not ok:
			for c: Vector2i in made:
				_unpool(c)

func _bfs_dry(from: Vector2i) -> PackedInt32Array:
	var saved := grid.duplicate()
	for i in grid.size():
		if pool_map[i] == 1 and liq_kind.get(Vector2i(i % MAP_W, i / MAP_W), "") != "":
			grid[i] = ROCK
	var d := _bfs(from, 99999)
	grid = saved
	return d

func _spawn_hatch(c: Vector2i) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, p.y, p.z)
	world_root.add_child(root)
	_mesh_box(root, Vector3(0, 0.04, 0), Vector3(1.8, 0.08, 1.8), Color(0.25, 0.25, 0.27))
	_mesh_box(root, Vector3(0, 0.09, 0), Vector3(1.4, 0.04, 1.4), Color(0.02, 0.02, 0.02))
	for k in range(4):
		_mesh_box(root, Vector3(-0.5 + k * 0.33, 0.12, 0), Vector3(0.08, 0.03, 1.3), Color(0.35, 0.24, 0.14))
	var ring := _mesh_box(root, Vector3(0, 0.13, 0), Vector3(1.9, 0.02, 1.9), Color(0.3, 1.0, 0.6), 0.8)
	ring.transparency = 0.6
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0.6, 0)
	l.light_color = Color(0.4, 1.0, 0.6)
	l.light_energy = 0.9
	l.omni_range = 5.0
	root.add_child(l)
	root.add_child(_label3d("Спуск ▼", Color(0.6, 1.0, 0.7), 1.3))
	interacts.append({"kind": "stairs", "pos": Vector3(p.x, p.y + 0.5, p.z), "node": root})

func _label3d(text: String, col: Color, y: float, size := 40) -> Label3D:
	# надписи над объектами выключены по умолчанию (game_config → Интерфейс → world_labels)
	var lab := Label3D.new()
	lab.visible = CFG.world_labels
	lab.layers = LAYER_MARKS
	size = mini(size, 26)
	lab.text = text
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.font_size = size
	lab.pixel_size = 0.006
	lab.outline_size = 6
	lab.modulate = col
	lab.position = Vector3(0, y, 0)
	WorldText.on_top(lab)
	return lab

func _sprite3d(tex: Texture2D, px: float, y: float) -> Sprite3D:
	var spr := Sprite3D.new()
	spr.texture = tex
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.pixel_size = px
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.position.y = y
	return spr

func _spawn_merchant(c: Vector2i) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, p.y, p.z)
	world_root.add_child(root)
	var body := _static_box(Vector3(p.x, p.y + 1.0, p.z), Vector3(0.9, 2.0, 0.9))
	if not surface:   # в пещере торговец — такой же человек, как жители; в деревне его ставит _npc_merchant_look
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([c, floor_level, "merchant"])
		var look := _npc_look(rng, rng.randf() < 0.5, Color(0.36, 0.26, 0.5))
		if look != null:
			look.backpack = true
			look.bedroll = true
		_person_add(root, body, look, Vector3(0, 0, 1), false)
	else:
		root.add_child(_sprite3d(_tex("merchant"), 0.08, 24.0 * 0.08 * 0.5))
	var lamp := _mesh_box(root, Vector3(-0.7, 0.9, 0.3), Vector3(0.18, 0.25, 0.18), Color(1.0, 0.8, 0.3), 3.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.45)
	l.light_energy = 1.4
	l.omni_range = 8.0
	lamp.add_child(l)
	_mesh_box(root, Vector3(0.75, 0.35, 0.2), Vector3(0.7, 0.7, 0.5), Color(0.45, 0.3, 0.18))
	root.add_child(_label3d("Торговец", Color(1.0, 0.85, 0.5), 2.3))
	interacts.append({"kind": "merchant", "pos": Vector3(p.x, p.y + 0.5, p.z), "node": root})
	shop_offers.clear()
	var hp := _make_heal(1)
	hp["value"] = 20 + floor_level * 5
	shop_offers.append(hp)
	var mp := _make_potion()
	mp["value"] = 15 + floor_level * 4
	shop_offers.append(mp)
	var ar := _make_arrows(15)
	ar["value"] = 12 + floor_level * 2
	shop_offers.append(ar)
	var bm := _make_bombs(2)
	bm["value"] = 25 + floor_level * 4
	shop_offers.append(bm)
	var rp := _make_rope(2)
	rp["value"] = 10 + floor_level * 2
	shop_offers.append(rp)
	for k in range(2):   # всего 8 мест на прилавке
		var it := _make_item(_random_slot(), 1)
		it["value"] = int(float(it["value"]) * 1.8)
		shop_offers.append(it)
	var rid := _roll_relic()
	if not CFG.relics_enabled:
		shop_offers.append(_make_item(_random_slot(), 1))
	else:
		shop_offers.append({"slot": "relic", "id": rid, "name": RELICS[rid][0], "rarity": 3, "icon": RELICS[rid][2],
			"ov": {}, "value": 90 + floor_level * 30})
		shop_offers[shop_offers.size() - 1]["tex_relic"] = true
	_climate_shop()   # тёплая одежда и зонтик — у торговца в деревне
	for o: Dictionary in shop_offers:
		o["value"] = maxi(1, int(float(o["value"]) * float(S.get("shop", 1.0))))

func _spawn_altar(c: Vector2i, rid: String) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, p.y, p.z)
	world_root.add_child(root)
	var stone: Color = (theme["wall"] as Color).lightened(0.15)
	_mesh_box(root, Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), stone)
	_mesh_box(root, Vector3(0, 0.74, 0), Vector3(1.05, 0.08, 1.05), stone.lightened(0.1))
	var glow: Color = theme["glow"]
	_mesh_box(root, Vector3(0, 0.79, 0), Vector3(0.7, 0.02, 0.7), glow, 2.0)
	var spr := _sprite3d(_relic_tex(rid), 0.035, 1.35)
	_item_look(spr, _relic_tex(rid), _relic_icon(rid))
	spr.shaded = false
	root.add_child(spr)
	var l := OmniLight3D.new()
	l.light_color = glow
	l.light_energy = 1.2
	l.omni_range = 5.0
	l.position.y = 1.3
	root.add_child(l)
	_static_box(Vector3(p.x, p.y + 0.4, p.z), Vector3(0.9, 0.8, 0.9))
	interacts.append({"kind": "altar", "pos": Vector3(p.x, p.y + 0.5, p.z), "node": root, "relic": rid, "spr": spr, "taken": false})

func _decorate(th: Dictionary, props := true) -> void:
	var rng := gen_rng
	var lc: Color = th["light"]
	var glow: Color = th["glow"]
	var torches := 0
	for f: Dictionary in (feats if props else []):
		if bool(f.get("no_decor", false)):
			continue
		var kind: String = f["kind"]
		var r: Rect2i = f["rect"]
		var n_t := rng.randi_range(CFG.torches_min, maxi(CFG.torches_min, CFG.torches_max))
		if kind == "cave":
			n_t = rng.randi() % 2
		for t in range(30):
			if n_t <= 0 or torches >= CFG.torches_floor_max:
				break
			var c := Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1))
			if not _walk(c):
				continue
			var dirs: Array[Vector2i] = []
			for d: Vector2i in N4:
				if _tile(c + d) == ROCK:
					dirs.append(d)
			if dirs.is_empty():
				continue
			_spawn_torch(c, dirs[rng.randi() % dirs.size()], _theme_at(c)["light"] if zone_themes.size() > 1 else lc)
			n_t -= 1
			torches += 1
	for y in range(MAP_H if props else 0):
		for x in range(MAP_W):
			var c2 := Vector2i(x, y)
			if not _walk(c2) or weak_floors.has(c2) or pool_map[_idx(x, y)] == 1 or c2.distance_to(start_cell) < 2.0 or c2 == stairs_cell or c2.distance_to(merchant_cell) < 1.5:
				continue
			var wn := _wall_neighbors(c2)
			var h := ceil_h[_idx(x, y)]
			var cavey := _is_cave(x, y)
			if _has_prop(c2):
				continue
			var roll := rng.randf()
			var bch := CFG.barrel_chance_cave if cavey else CFG.barrel_chance
			if wn >= 1 and roll < bch:
				# по сетке: одна бочка на клетку, рядом с другой не ставим
				_spawn_barrel(c2, Vector3.ZERO, rng.randf() < CFG.crate_share)
			elif cavey and roll < bch + CFG.mushroom_chance:
				_spawn_mushrooms(c2, _theme_at(c2)["glow"] if zone_themes.size() > 1 else glow, rng.randf() < 0.25)
			elif cavey and wn == 1 and roll < 0.17 and CFG.cone_decor:
				_spawn_stalagmite(c2, th)
			if cavey and rng.randf() < 0.06 and CFG.cone_decor:
				var sc := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.25
				cm.bottom_radius = 0.0
				cm.height = rng.randf_range(0.5, 1.2)
				cm.radial_segments = 6
				sc.mesh = cm
				sc.material_override = _mat((th["cave"] as Color).darkened(0.2))
				sc.position = _cc(c2) + Vector3(rng.randf_range(-0.6, 0.6), h - _fh(c2) - cm.height * 0.5, rng.randf_range(-0.6, 0.6))
				world_root.add_child(sc)

func _spawn_event(c: Vector2i, kind: String) -> void:
	if kind == "devil" and not CFG.relics_enabled:
		kind = "fountain"   # кровавый алтарь даёт реликвии — без них фонтан
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, p.y, p.z)
	world_root.add_child(root)
	var stone: Color = (theme["wall"] as Color).lightened(0.12)
	var it := {"kind": kind, "pos": Vector3(p.x, p.y + 0.5, p.z), "node": root, "used": false}
	var lc := Color(1, 1, 1)
	match kind:
		"devil":
			lc = Color(1.0, 0.15, 0.2)
			_mesh_box(root, Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), Color(0.25, 0.05, 0.07))
			_mesh_box(root, Vector3(0, 0.74, 0), Vector3(1.05, 0.08, 1.05), Color(0.4, 0.08, 0.1))
			_mesh_box(root, Vector3(0, 0.79, 0), Vector3(0.7, 0.02, 0.7), lc, 2.5)
			for k in range(2):
				var hrn := _mesh_box(root, Vector3(-0.4 + 0.8 * k, 1.0, -0.4), Vector3(0.08, 0.5, 0.08), Color(0.15, 0.02, 0.03))
				hrn.rotation.z = 0.4 - 0.8 * k
			var rid := _roll_relic()
			var spr := _sprite3d(_relic_tex(rid), 0.035, 1.35)
			_item_look(spr, _relic_tex(rid), _relic_icon(rid))
			spr.shaded = false
			root.add_child(spr)
			it["relic"] = rid
			it["spr"] = spr
			root.add_child(_label3d("Кровавый алтарь", lc, 2.0, 34))
			_static_box(Vector3(p.x, p.y + 0.4, p.z), Vector3(0.9, 0.8, 0.9))
		"fountain":
			lc = Color(0.4, 0.8, 1.0)
			_mesh_box(root, Vector3(0, 0.25, 0), Vector3(1.4, 0.5, 1.4), stone)
			var water := _mesh_box(root, Vector3(0, 0.46, 0), Vector3(1.15, 0.06, 1.15), lc, 1.5)
			it["water"] = water
			_mesh_box(root, Vector3(0, 0.8, 0), Vector3(0.25, 0.7, 0.25), stone.lightened(0.1))
			root.add_child(_label3d("Фонтан", lc, 1.7, 34))
			_static_box(Vector3(p.x, p.y + 0.3, p.z), Vector3(1.4, 0.6, 1.4))
		"wheel":
			lc = Color(1.0, 0.85, 0.3)
			_mesh_box(root, Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 0.5), Color(0.35, 0.2, 0.12))
			var wheel := Node3D.new()
			wheel.position = Vector3(0, 1.45, 0)
			root.add_child(wheel)
			for k in range(8):
				var sp := _mesh_box(wheel, Vector3.ZERO, Vector3(0.08, 0.9, 0.04), Color(1.0, 0.8, 0.2) if k % 2 == 0 else Color(0.8, 0.2, 0.2), 0.8)
				sp.rotation.z = PI * float(k) / 8.0
			it["wheel"] = wheel
			it["uses"] = 0
			root.add_child(_label3d("Колесо фортуны", lc, 2.2, 34))
			_static_box(Vector3(p.x, p.y + 0.5, p.z), Vector3(0.9, 1.0, 0.6))
		"shrine":
			lc = Color(0.9, 0.9, 1.0)
			_mesh_box(root, Vector3(0, 0.15, 0), Vector3(1.3, 0.3, 1.3), stone)
			_mesh_box(root, Vector3(0, 0.9, 0), Vector3(0.5, 1.2, 0.3), stone.lightened(0.15))
			var gem := _mesh_box(root, Vector3(0, 1.7, 0), Vector3(0.25, 0.25, 0.25), lc, 3.0)
			gem.rotation = Vector3(0.6, 0.6, 0)
			it["gem"] = gem
			root.add_child(_label3d("Святилище", lc, 2.3, 34))
			_static_box(Vector3(p.x, p.y + 0.6, p.z), Vector3(1.0, 1.2, 0.6))
	var l := OmniLight3D.new()
	l.light_color = lc
	l.light_energy = 1.2
	l.omni_range = 5.0
	l.position.y = 1.4
	root.add_child(l)
	it["light"] = l
	interacts.append(it)

func _spawn_traps() -> void:
	var n := 3 + floor_level / 2
	var tries := 0
	while n > 0 and tries < 400:
		tries += 1
		var c := Vector2i(randi_range(1, MAP_W - 2), randi_range(1, MAP_H - 2))
		if not _walk(c) or c.distance_to(start_cell) < 6.0 or c == stairs_cell or _has_prop(c) or weak_floors.has(c):
			continue
		if pool_map[_idx(c.x, c.y)] == 1 or _wall_neighbors(c) < 2:
			continue
		_make_spikes(c)
		n -= 1

# шипы в полу (выдвигаются по таймеру)
func _make_spikes(c: Vector2i, fixed := false) -> void:
	if true:
		var p := _cc(c)
		var root := Node3D.new()
		root.position = Vector3(p.x, p.y, p.z)
		world_root.add_child(root)
		_mesh_box(root, Vector3(0, 0.02, 0), Vector3(1.6, 0.04, 1.6), Color(0.34, 0.23, 0.15) if call("_cv_on") else (theme["floor"] as Color).darkened(0.35))
		var spikes := Node3D.new()
		spikes.position.y = -0.45
		root.add_child(spikes)
		if call("_cv_on"):
			var sm := MeshInstance3D.new()
			sm.mesh = CaveProps.spikes()
			spikes.add_child(sm)
		for k in range(0 if call("_cv_on") else 16):
			var sp := _mesh_box(spikes, Vector3(-0.6 + float(k % 4) * 0.4, 0.25, -0.6 + float(k / 4) * 0.4), Vector3(0.07, 0.5, 0.07), Color(0.7, 0.7, 0.72))
			sp.rotation.y = 0.78
		if fixed:
			spikes.position.y = 0.0
		traps.append({"cell": c, "node": spikes, "t": randf() * 3.0, "hit": false, "fixed": fixed})

func _update_traps(delta: float) -> void:
	var pc := _cell_of(player.global_position)
	for tr: Dictionary in traps:
		tr["t"] = float(tr["t"]) + delta
		var ph := fmod(float(tr["t"]), 3.0)
		var fixed := bool(tr.get("fixed", false))
		var up := fixed or (ph > 2.2 and ph < 2.9)
		var sp: Node3D = tr["node"]
		if not fixed:
			sp.position.y = lerpf(sp.position.y, 0.0 if up else (-0.32 if ph > 1.8 else -0.45), clampf(delta * 18.0, 0.0, 1.0))
		elif ph < 0.05:
			tr["hit"] = false
		if not up:
			tr["hit"] = false
		elif not bool(tr["hit"]):
			if pc == (tr["cell"] as Vector2i) and player.global_position.y - 0.9 < _fh(pc) + 0.5:
				last_hit_by = "шипы"
				tr["hit"] = true
				_hurt_player((4.0 + float(floor_level)) * (2.5 if fixed else 1.0), player.global_position + Vector3(0, -1, 0), {}, false)
				if not _live():
					return
			for e: Dictionary in enemies:
				var en: Node3D = e["node"]
				if is_instance_valid(en) and _cell_of(en.global_position) == (tr["cell"] as Vector2i) and String(e["kind"]) != "bat" and String(e["kind"]) != "ghost":
					e["hp"] = float(e["hp"]) - 5.0
