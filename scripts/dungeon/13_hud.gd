extends "res://scripts/dungeon/12z9p_upgrade.gd"
# ГЛУБИНЫ · подземелье · интерфейс: полоски, карта, компас, меню паузы и конца
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).


# ───────────────────────── ИНТЕРФЕЙС ─────────────────────────

func _ensure_hand_sprites() -> void:
	# руки живут в сцене игрока (scenes/player.tscn → Head/Camera/HandWeapon, HandShield)
	if cam == null:
		return
	if _hand_weapon == null or not is_instance_valid(_hand_weapon):
		_hand_weapon = Sprite3D.new()
		_hand_weapon.flip_h = true
		_hand_weapon.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_hand_weapon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_hand_weapon.pixel_size = 0.025
		_hand_weapon.render_priority = 10
		cam.add_child(_hand_weapon)
	if _hand_shield == null or not is_instance_valid(_hand_shield):
		_hand_shield = Sprite3D.new()
		_hand_shield.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_hand_shield.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_hand_shield.pixel_size = 0.025
		_hand_shield.render_priority = 11
		cam.add_child(_hand_shield)

func _rig(key: String, def: Variant) -> Variant:
	var v: Variant = player.get(key) if player != null else null
	return def if v == null else v

func _draw_overlay() -> void:
	var s := overlay.size
	rects.clear()
	var in_run := scr == "play" or scr == "pause" or scr == "inv" or scr == "shop"
	var hot_r := Rect2()
	for hs: Dictionary in hot_slots:
		(hs["p"] as Control).visible = CFG.show_hotbar and scr == "play" and not (big_map and CFG.map_hide_hud)
		if (hs["p"] as Control).visible:
			var r := (hs["p"] as Control).get_global_rect()
			hot_r = r if hot_r.size.x <= 0.0 else hot_r.merge(r)
	if hud_ui != null and hud_ui.has_method("log_avoid"):
		var wall := INF
		if inv_root.visible:   # с открытым инвентарём — свой хотбар, и окна, что заходят на лог
			hot_r = (inv_root.get_node("hotbar") as Control).get_global_rect()
			for wn: String in ["eqwin", "win"]:
				var wr := (inv_root.get_node(wn) as Control).get_global_rect()
				if wr.end.y > s.y - 280.0:
					wall = minf(wall, wr.position.x)
		hud_ui.log_avoid(hot_r, wall)
		hud_ui.log_notes = 20.0 * stat_notes.size()
		hud_ui.hp_flash = CFG.hp_flash
		hud_ui.log_lines = CFG.log_lines
		hud_ui.log_time = CFG.log_time
		hud_ui.log_wrap = CFG.log_wrap
		hud_ui.log_bg = Color(0, 0, 0, CFG.log_bg)
		if hud_ui.has_method("set_hints"):
			hud_ui.set_hints(CFG.hint_on, CFG.hint_time, CFG.hint_most, CFG.hint_dark)
	hud_ui.light.hot_at = hot_r if not inv_root.visible else Rect2()
	hud_ui.light.quiet = inv_root.visible and UiLook.mode("win") != UiLook.OLD
	hud_ui.light.map_at = Rect2()
	if in_run:
		_draw_hud(s)

# обновляет узлы сцены scenes/ui/hud.tscn (полоски, надписи, босс)
func _update_hud_ui() -> void:
	# инвентарь не останавливает игру (inv_live) — полоски под ним живые, как и без него;
	# пульт открыт сбоку: что в нём меняют на экране, видно сразу
	var play := scr == "play" or scr == "lab" or (scr == "inv" and CFG.inv_live)
	hud_ui.set_play_visible(play)
	hud_ui.modulate.a = 0.0 if play and big_map and CFG.map_hide_hud else 1.0   # на большой карте — только карта
	if play:
		_place_tick()
	if _ro_on() or scr == "inv":
		(hud_ui.get_node("%Crosshair") as Control).hide()   # целимся курсором
	if not play:
		return
	hud_ui.bar_text = CFG.bar_text
	hud_ui.xp_on = _lv_on()
	hud_ui.grow = _bar_grow()
	hud_ui.set_bars(player_hp, max_hp, stamina, MAX_STAMINA, _mana_shown(), max_mana, float(xp) / float(_xp_need()), guard_break > 0.0, "%d / %d" % [xp, _xp_need()])
	hud_ui.friend_key = String(call("_wheel").key)
	if hud_ui.has_method("set_tired"):
		hud_ui.set_tired(1.0 - _st_cap() / maxf(1.0, MAX_STAMINA))
	hud_ui.set_friends(call("_fr_bars"))
	if surface:
		hud_ui.set_info("%sЗолото %d" % [_lvl_word(), int(sv["gold"])] if not hud_ui.light.on() else _lvl_word().strip_edges())   # открытый мир — этажей нет
	else:
		hud_ui.set_info("%sЗолото %d   Этаж %d/%d" % [_lvl_word(), int(sv["gold"]), run_floor, last_floor])
	var eff: Array = []
	for key: String in timed.keys():
		var tn: Array = TIMED_NAMES.get(key, [key, Color.WHITE])
		eff.append("%s  %d с" % [tn[0], int(ceil(float(timed[key])))])
	hud_ui.set_effects(eff)
	if hud_ui.has_method("show_portrait"):
		hud_ui.show_portrait(CFG.hero_portrait)
	var w := _weapon()
	# название оружия — только с хотбаром; без него внизу лишь счётчик стрел у лука
	var wt := _iname(w) if CFG.show_hotbar else ""
	# в руке не оружие (зелье, верёвка, факел…) — пишем то, что держим, а не «Кулаки»
	var held: Dictionary = inv[hot_sel] if inv.size() > hot_sel and inv[hot_sel] is Dictionary else {}
	if CFG.show_hotbar and not held.is_empty() and String(held.get("slot", "")) != "weapon":
		w = held
		wt = _iname(held) + (" ×%d" % int(held["n"]) if int(held.get("n", 1)) > 1 else "")
	if String(w.get("type", "")) == "bow" and not w.has("noammo"):
		wt = ("%s · " % wt if wt != "" else "") + "стрел: %d  ·  бомб: %d" % [_arrow_count(), _bomb_count()]
	hud_ui.set_weapon(wt, RARITY_COLORS[int(w.get("rarity", 0))] if CFG.show_hotbar else Color(0.85, 0.8, 0.7), blocking)
	hud_ui.set_interact(_interact_text(cur_interact) if not cur_interact.is_empty() and scr == "play" else "")
	hud_ui.set_banner(banner_text, banner_t if scr == "play" else 0.0)   # под меню и инвентарём надпись не просвечивает
	var fb := focus_t > 0.0 and not focus_enemy.is_empty() and float(focus_enemy["hp"]) > 0.0
	if fb:
		var boss := String(focus_enemy["kind"]) == "boss"
		hud_ui.set_boss(String(focus_enemy["name"]), float(focus_enemy["hp"]) / float(focus_enemy["max_hp"]), biome["glow"] if boss else Color(0.8, 0.2, 0.2), true)
	else:
		hud_ui.set_boss("", 0.0, Color.WHITE, false)

# ───── ВРЕМЯ, ПОГОДА, БИОМ И МЕСТО НАВЕРХУ (game_config → «Время, погода, биом и место наверху») ─────
const PLACE_R := {"village": 9.0, "wtower": 9.0, "cave": 5.0, "fuel": 7.0, "shelter": 7.0, "ruin": 6.0}   # докуда «здесь», клеток; у остальных — radius метки или 5
var _place_t := 0.0
var _place_biome := ""
var _place_name := ""
var _place_cell := Vector2i(-1, -1)   # место, где герой сейчас: выйти из него чуть дальше, чем войти, — надпись не мигает на краю

func _place_tick() -> void:
	if not hud_ui.has_method("set_place"):
		return
	var parts: Array[String] = []
	if CFG.place_on and not big_map:
		_place_t -= get_process_delta_time()
		if _place_t <= 0.0:
			_place_t = 0.25
			_place_look()
		if CFG.place_time and world_on:
			var m := int(day_time * 1440.0 + 0.01) % 1440
			m -= m % maxi(1, CFG.place_minutes)
			parts.append("%02d:%02d" % [m / 60, m % 60])
		parts.append(_dread_line())
		if CFG.place_weather:
			parts.append(_wx_title())
		_deg_tick(get_process_delta_time())
		if CFG.place_temp and world_on:
			parts.append(_deg_word())
		if CFG.place_biome:
			parts.append(_place_biome)
		if CFG.place_where and _place_name != _place_biome:
			parts.append(_place_name)
	hud_ui.set_air(_deg_word() if CFG.place_temp and world_on else "", _deg_way, _deg_bad)
	hud_ui.set_place(parts, CFG.place_side, CFG.minimap_size, CFG.place_size, CFG.place_color if _dread_line() == "" else Color(1.0, 0.55, 0.45))   # днём перед страшной ночью строка краснеет

# ───── ГРАДУСЫ ─────
# Цифра — воздух вокруг героя: час, дождь, биом, огонь, крыша (world.tres → «Градусы наверху экрана»).
# Стрелка — что с самим героем, и меряется по его теплу и прохладе: одежда, зонтик, друзья и еда учтены сами.
const AIR_DAY := [[0.0, 0.0], [0.22, 0.0], [0.25, 0.2], [0.29, 0.44], [0.4, 0.85], [0.5, 1.0], [0.64, 1.0], [0.71, 0.44], [0.75, 0.25], [0.88, 0.0], [1.0, 0.0]]   # час → доля дневного тепла при рассвете 0.25 и закате 0.75
var _deg := 999.0        # градусы на экране, подтягиваются к настоящим плавно
var _deg_way := 0        # −1 — холодает, 1 — теплеет, 0 — ровно
var _deg_bad := false    # во вред: замерзает или перегревается
var _deg_t := 0.0
var _deg_top := Vector2(-1, -1)   # больше всего тепла и прохлады за этот отрезок
var _deg_was := Vector2(-1, -1)   # и за прошлый

func _deg_word() -> String:
	var n := roundi(_deg)
	return "%s%d°" % ["+" if n > 0 else ("−" if n < 0 else ""), absi(n)]

# доля дневного тепла: 0 — глубокая ночь, 1 — полдень
func _deg_sun() -> float:
	var dc := _cycle()
	var t := day_time
	if t < dc.dawn:   # свой час рассвета и заката в day_cycle.tres — кривая сдвигается за ним
		t = t / maxf(0.01, dc.dawn) * 0.25
	elif t > dc.dusk:
		t = 1.0 - (1.0 - t) / maxf(0.01, 1.0 - dc.dusk) * 0.25
	else:
		t = clampf(t, dc.dawn, 0.5) - dc.dawn + 0.25 if t < 0.5 else 0.75 - (dc.dusk - t)
	for i in range(1, AIR_DAY.size()):
		if t <= AIR_DAY[i][0]:
			return lerpf(AIR_DAY[i - 1][1], AIR_DAY[i][1], smoothstep(AIR_DAY[i - 1][0], AIR_DAY[i][0], t))
	return 0.0

func _deg_want() -> float:
	var wd := _wdef()
	if not surface:
		return wd.air_cave
	var sun := _deg_sun() if wd.day_night else 1.0
	var t := lerpf(wd.air_night, wd.air_day, sun)
	if _wx_active():
		t -= wd.air_rain * clampf(_wx_f("rain", 0.0), 0.0, 1.0) * lerpf(0.3, 1.0, sun)
	if _clim < 0.0:
		t = lerpf(t, lerpf(wd.air_frost_night, wd.air_frost_day, sun), sqrt(minf(1.0, -_clim)))
	elif _clim > 0.0:
		t = lerpf(t, wd.air_heat, sqrt(minf(1.0, _clim)))
	if _warm_now and (t < wd.air_fire or _indoors(player.global_position)):
		t = lerpf(t, wd.air_fire, 0.75)
	return t

func _deg_tick(delta: float) -> void:
	var want := _deg_want()
	_deg = want if absf(_deg) > 200.0 else lerpf(_deg, want, 1.0 - exp(-delta * 1.2))
	if not _wdef().needs_enabled:
		_deg_way = 0
		_deg_bad = false
		return
	var now := Vector2(need_warm, need_cool)
	_deg_top = _deg_top.max(now)
	_deg_t += delta
	if _deg_t < 0.8:
		return
	var by := (_deg_top - _deg_was) / _deg_t if _deg_was.x >= 0.0 else Vector2.ZERO
	_deg_t = 0.0
	_deg_was = _deg_top
	_deg_top = now
	# на нуле тепло уже не убывает, но мороз и жара никуда не делись
	var cold := by.x < -0.02 or need_warm <= 0.0 and _cold_now > 0.0 and by.x <= 0.0
	var hot := by.y < -0.02 or need_cool <= 0.0 and _clim > 0.01 and not _clim_cover and by.y <= 0.0
	_deg_bad = hot or cold
	_deg_way = 1 if hot else (-1 if cold else (1 if by.x > 0.02 else (-1 if by.y > 0.02 else 0)))

func _place_look() -> void:
	if not surface:
		_place_biome = ""
		_place_name = String(loc.get("name", ""))
		return
	var pc := _cell_of(player.global_position)
	_place_biome = _surf_biome_at(pc).title   # всегда биом под ногами, тем же именем, что в пульте
	_place_name = _place_near(pc)
	if _place_name != "" or try_biome != null:
		return
	if _sw_on(player.global_position):
		_place_name = _sw_def().title
	elif not surf_highway.is_empty() and _road_high_at(player.global_position.x, player.global_position.z):
		_place_name = _wdef().highway_title
	else:
		_place_name = _rm_name_at(pc) if _rm_on() and not _biome_named(_rm_name_at(pc)) else ""   # имя зоны (config/realms.tres)

# где герой сейчас: место, а если рядом его нет — биом, теми же словами, что в строке сверху ("" — ещё неизвестно)
func _where_now() -> String:
	if player == null:
		return ""
	if surface:
		_marks_about(_cell_of(player.global_position))
	_place_look()
	return _place_name if _place_name != "" else _place_biome

# отметки рядом с клеткой pc — для мини-карты и строки с местом
func _marks_about(pc: Vector2i) -> void:
	_marks_ms = Time.get_ticks_msec()
	_marks_n = surf_marks.size()
	_marks_pc = pc
	_marks_near.clear()
	for mk: Dictionary in surf_marks:
		if (mk["cell"] as Vector2i).distance_squared_to(pc) < pow(float(CFG.minimap_cells + 9), 2.0):
			_marks_near.append(mk)

# ближайшее место с именем, внутри которого стоит герой ("" — вокруг просто поле)
func _place_near(pc: Vector2i) -> String:
	var was := _place_cell
	var best := 1.0
	var out := ""
	_place_cell = Vector2i(-1, -1)
	if try_biome == null:
		var hr := maxf(float(_wdef().village_radius) + 6.0, hill_r) + (2.0 if was == village_cell else 0.0)
		var hd := Vector2(pc - village_cell).length() / hr
		if hd <= best:
			best = hd
			out = _dlv().home_name
			_place_cell = village_cell
	for mk: Dictionary in _marks_near:
		if bool(mk.get("hide", false)):
			continue
		var c: Vector2i = mk["cell"]
		var r := float(mk.get("radius", PLACE_R.get(String(mk["kind"]), 5.0))) + (2.0 if c == was else 0.0)
		var d := Vector2(pc - c).length() / r
		if d > best:
			continue
		var nm := _place_title(mk)
		if nm != "":
			best = d
			out = nm
			_place_cell = c
	return out

func _place_title(mk: Dictionary) -> String:
	match String(mk["kind"]):
		"cave", "glade", "lair":
			return _map_mark_name(mk).get_slice(" · ", 0)
		"captured":
			var cp: Dictionary = mk["captured"]
			return (cp["def"] as CapturedDef).free_title if bool(cp["done"]) else (cp["def"] as CapturedDef).title
		"tower":
			return _wdef().name_tower
		"shrine":
			return _wdef().name_shrine
		"ruin":
			return _wdef().name_ruin
		"fuel":
			return String(MAP_ICONS[String(mk["kind"])][0])
		"boss", "moto_part":
			return ""   # это не место
	return _map_mark_name(mk)

func _draw_held(s: Vector2) -> void:
	_ensure_hand_sprites()
	if _hand_weapon == null or _hand_shield == null:
		return
	var show_held := scr == "play" and not tp_on and not driving   # за рулём руки заняты
	if not show_held:
		_hand_weapon.visible = false
		_hand_shield.visible = false
		return

	var w := _weapon()
	# в руке зелье, бомба, верёвка, стрелы — рисуем сам предмет
	var held: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	if not held.is_empty() and String(held["slot"]) != "weapon" and held.has("icon"):
		w = held
	var typ: String = w.get("type", "melee")
	var tex: Texture2D = _item_tex(w) if w.has("icon") else null
	# при другом FOV сдвигаем и масштабируем руки, чтобы на экране они стояли там же (иначе «висят в воздухе»)
	var tuned: float = _rig("tuned_fov", 78.0)
	var k := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(tuned) * 0.5)
	var fk := Vector3(k, k, 1.0)
	var sc := float(_rig("hand_scale", 1.0)) * k
	var sw := float(_rig("sway", 1.0))
	var bob_x := cos(_bobs * 0.5) * 0.015 * sw
	var bob_y := -absf(sin(_bobs * 0.5)) * 0.02 * sw

	# щит слева (ближе к камере)
	var sh := _shield()
	if not sh.is_empty():
		var stex := _item_tex(sh)
		var up := 1.0 if blocking else 0.0
		var sp := ((_rig("shield_pos", Vector3(-0.34, -0.28, -0.38)) as Vector3).lerp(_rig("shield_block_pos", Vector3(-0.18, -0.14, -0.32)), up) + Vector3(bob_x * 0.6, bob_y * 0.6, 0.0)) * fk
		_hand_shield.visible = stex != null
		_item_look(_hand_shield, stex, _item_icon(sh))
		_hand_shield.position = sp
		_hand_shield.rotation = Vector3(0.0, 0.0, lerpf(0.25, 0.0, up))
		_hand_shield.scale = Vector3.ONE * sc * (1.0 + up * 0.35)
		_hand_shield.modulate = Color.WHITE.lerp(Color(1.2, 1.2, 1.2, 1.0), clampf(block_vis, 0.0, 1.0))
	else:
		_hand_shield.visible = false

	# оружие справа (флип через flip_h, без отрицательного scale.x)
	var t := _sws
	if tex == null:
		_hand_weapon.visible = false
		var base2 := Vector2(s.x * 0.8, s.y - 10.0) + Vector2(cos(_bobs * 0.5) * 8.0, absf(sin(_bobs * 0.5)) * 10.0)
		var fp := base2 + Vector2(-60.0 * sin(t * PI), -120.0 - 100.0 * sin(t * PI))
		overlay.draw_rect(Rect2(fp - Vector2(40, 40), Vector2(80, 90)), Color(0.85, 0.65, 0.55))
		overlay.draw_rect(Rect2(fp - Vector2(40, 40), Vector2(80, 90)), Color(0.3, 0.18, 0.15), false, 4.0)
		return

	var base_pos: Vector3 = _rig("weapon_pos", Vector3(0.36, -0.26, -0.52)) + Vector3(bob_x, bob_y, 0.0)
	var ang := 0.1
	var off := Vector3.ZERO
	if typ == "melee" and t > 0.0:
		var p := 1.0 - t
		if p < 0.22:
			ang = 0.1 - 0.6 * (p / 0.22)
			off = Vector3(0.05, 0.06, -0.04) * (p / 0.22)
		elif p < 0.55:
			var q := (p - 0.22) / 0.33
			ang = -0.5 + 1.9 * q
			off = Vector3(0.05 - 0.32 * q, 0.06 - 0.08 * q, -0.04 - 0.08 * q)
		else:
			var r := (p - 0.55) / 0.45
			ang = 1.4 - 1.3 * r
			off = Vector3(-0.27, -0.02, -0.12).lerp(Vector3.ZERO, r)
	elif typ != "melee":
		ang = -0.25 if typ == "bow" else 0.05
		off = Vector3(0.0, -0.08 * t, 0.0)

	_hand_weapon.visible = true
	_hand_weapon.flip_h = true
	_item_look(_hand_weapon, tex, _item_icon(w))
	_hand_weapon.position = (base_pos + off) * fk
	_hand_weapon.rotation = Vector3(0.0, 0.0, ang)
	_hand_weapon.scale = Vector3.ONE * sc
	# эффекты видно по рукам: сила — красное оружие, огонь/лёд реликвий — отсвет, камень — серые руки, невидимость — прозрачные
	var pulse := 0.5 + 0.5 * sin(_ts * 6.0)
	var wm := Color.WHITE
	if timed.has("strength") or timed.has("berserk"):
		wm = Color(1.0 + 0.6 * pulse, 0.55, 0.5)
	elif bool(S.get("burn", false)):
		wm = Color(1.0 + 0.3 * pulse, 0.85, 0.6)
	elif bool(S.get("chill", false)):
		wm = Color(0.7, 0.9, 1.0 + 0.3 * pulse)
	if timed.has("stone"):
		wm = wm * Color(0.65, 0.65, 0.7)
		_hand_shield.modulate = _hand_shield.modulate * Color(0.65, 0.65, 0.7)
	if timed.has("invis"):
		wm.a = 0.35
		_hand_shield.modulate.a = 0.35
	_hand_weapon.modulate = wm

func _draw_hud(s: Vector2) -> void:
	_relic_pics.clear()
	var c := s * 0.5
	_draw_held(s)
	if timed.has("blind"):
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.35))
	if timed.has("invis"):
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.6, 0.7, 1.0, 0.08))
	if timed.has("poison"):
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.3, 0.8, 0.1, 0.07))
	if hurt_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0, 0, hurt_flash * 0.3))
	if gold_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.85, 0.3, gold_flash * 0.12))
	if relic_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 1.0, 1.0, relic_flash * 0.25))
	if scr != "play":
		return
	if big_map and CFG.map_hide_hud:
		_draw_map(s)
		return
	# реликвии (последняя подобранная сначала показывается крупно и улетает в свой слот)
	var msz := CFG.minimap_size
	var rx := s.x - msz - 18.0
	var ry := msz + 26.0
	var slot_pos := Vector2(rx, ry)
	for id: String in relics:
		var flying_in := not relic_card.is_empty() and String(relic_card["id"]) == id
		slot_pos = Vector2(rx, ry)
		if not flying_in:
			_relic_pics.append([_relic_icon(id), Rect2(rx, ry, 24, 24)])
		rx += 26.0
		if rx > s.x - 40.0:
			rx = s.x - msz - 18.0
			ry += 26.0
	if not relic_card.is_empty():
		var rid: String = relic_card["id"]
		var ct: float = relic_card["t"]
		var fly := clampf((0.6 - ct) / 0.6, 0.0, 1.0)     # последние 0.6 с — полёт в слот
		var big := Vector2(c.x - 40.0, 150.0)
		var pos := big.lerp(slot_pos, fly)
		var sz := lerpf(80.0, 24.0, fly)
		_relic_pics.append([_relic_icon(rid), Rect2(pos, Vector2(sz, sz))])
		if fly <= 0.0 and RELICS.has(rid):
			_txt(Vector2(c.x - 260.0, 236.0), RELICS[rid][0], 22, Color(1.0, 0.85, 0.4), 520.0, HORIZONTAL_ALIGNMENT_CENTER)
			_txt(Vector2(c.x - 260.0, 264.0), RELICS[rid][1], 16, Color(0.9, 0.88, 0.8), 520.0, HORIZONTAL_ALIGNMENT_CENTER)
	# что изменилось в характеристиках
	var ny := maxf(170.0, float(hud_ui.bars_end()) + 6.0)   # под полосками героя и друзей
	if _lab_lbl != null and _lab_lbl.visible:
		ny = _lab_lbl.position.y + _lab_lbl.size.y + 24.0   # под замерами пульта
	for n: Dictionary in stat_notes:
		var col: Color = n["col"]
		col.a = clampf(float(n["t"]), 0.0, 1.0)
		_txt(Vector2(18.0, ny), String(n["text"]), 16, col)
		ny += 20.0
	# пинок
	if kick_t > 0.0:
		var kp := sin(kick_t / 0.25 * PI)
		var bsz := minf(s.y * 0.42, 300.0)
		overlay.draw_texture_rect(_tex("boots"), Rect2(Vector2(c.x - bsz * 0.3, s.y - bsz * 0.35 * kp - 10.0), Vector2(bsz, bsz)), false)
	# компас к выходу (появляется, если долго бродишь)
	if compass_on and not surface:   # в открытом мире выхода с этажа нет
		var tgt := Vector3.INF
		_near_things()
		if not _near_exit.is_empty():
			tgt = _near_exit["pos"]
		var to_key := false
		if not floor_key and not key_holder.is_empty() and is_instance_valid(key_holder.get("node")):
			tgt = (key_holder["node"] as Node3D).global_position   # люк заперт — сначала к хранителю ключа
			to_key = true
		if tgt == Vector3.INF and boss_alive:
			for e: Dictionary in enemies:
				if String(e["kind"]) == "boss" and is_instance_valid(e["node"]):
					tgt = (e["node"] as Node3D).global_position
		if tgt != Vector3.INF:
			var dist := tgt - player.global_position
			dist.y = 0.0
			var d3 := dist
			d3.y = 0.0
			var fw := _look_flat()
			var rt := player.global_transform.basis.x
			var v2 := Vector2(d3.dot(rt), -d3.dot(fw)).normalized()
			var cc := Vector2(c.x, 92.0 + (hud_ui.place_height() if hud_ui.has_method("place_height") else 0.0))
			overlay.draw_circle(cc, 22.0, Color(0, 0, 0, 0.6))
			overlay.draw_arc(cc, 22.0, 0.0, TAU, 48, Color(1, 1, 1), 1.0)
			var sd2 := Vector2(-v2.y, v2.x)
			overlay.draw_colored_polygon(PackedVector2Array([cc + v2 * 17.0, cc - v2 * 8.0 + sd2 * 8.0, cc - v2 * 4.0, cc - v2 * 8.0 - sd2 * 8.0]), Color(0.3, 1.0, 0.5))
			_txt(Vector2(cc.x - 100.0, cc.y + 24.0), "%s · %d м" % ["ключ" if to_key else "босс" if boss_alive and _near_exit.is_empty() else "выход", int(dist.length())], 13, Color(0.6, 1.0, 0.7), 200.0, HORIZONTAL_ALIGNMENT_CENTER)
	if falling > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, clampf(falling * 1.6, 0.0, 0.95)))
	_draw_map(s)

func _layout_hud() -> void:
	var s := overlay.size
	var sz := 50.0
	var x0 := s.x * 0.5 - (sz + 4.0) * HOTBAR * 0.5
	for i in hot_slots.size():
		var hs: Dictionary = hot_slots[i]
		(hs["p"] as Control).position = Vector2(x0 + float(i) * (sz + 4.0), s.y - sz - 18.0) + HudLight.moved(UiLook.def().hotbar_move)
		_fill_slot(hs, inv[i] if i < inv.size() else {}, i == hot_sel)
		(hs["hint"] as Label).text = _hot_label(i)
	_th_mark_put()

var _map_cv: Control = null      # рисует картинку карты под метками
var _map_dim: Control = null     # затемнение под большой картой
var _map_cv_on := false
var _map_cv_rect := Rect2()
var _map_cv_src := Rect2()
var _map_bg: Array = [Rect2(), true]
var _map_img: Image = null       # пиксель = клетка; прозрачный — не открыто
var _map_tex: ImageTexture = null
var _map_mask: Image = null      # силуэт: r — суша, g — дорога, b — открыто
var _map_mask_tex: ImageTexture = null
var _map_sil := false             # сейчас карта-силуэт (надмир, game_config map_style)
var _map_mat: ShaderMaterial = null
var _map_seen := PackedByteArray()  # explored на момент последнего обновления картинки
var _map_key := 0                 # отпечаток клеток/воды/дорог: поменялся — картинку заново
var _map_t := 0.0

func _map_col(i: int, x: int, y: int, pitc: Color) -> Color:
	var col := Color(0.55, 0.5, 0.45) if cave_map[i] == 0 else Color(0.45, 0.4, 0.33)
	if grid[i] == CRACK:
		col = Color(0.75, 0.55, 0.3)
	elif grid[i] == CHASM:
		col = Color(0.06, 0.05, 0.05)
	elif grid[i] == DOOR:
		col = Color(0.6, 0.38, 0.18)
	elif hole_map.size() > i and hole_map[i] == 1 and grid[i] == FLOOR and not weak_floors.has(Vector2i(x, y)):
		col = Color(0.5, 0.36, 0.2)
	elif pool_map.size() > i and pool_map[i] == 1:
		col = pitc.darkened(0.2)
	if surface and surf_bmap.size() == grid.size() and not surf_themes.is_empty():
		# надмир: цвет биома, выше — светлее, вода — синяя
		if pool_map[i] == 1:
			col = Color(0.2, 0.45, 0.8)
		else:
			var tc: Color = surf_themes[mini(surf_bmap[i], surf_themes.size() - 1)]["floor"]
			col = tc.darkened(0.25).lightened(clampf(floor_h[i] * 0.03, 0.0, 0.45))
			if surf_road.size() == grid.size() and surf_road[i] == 1:
				col = _road_cell_color(i).lightened(0.1)
			if sw_cells.has(Vector2i(x, y)):
				col = _sw_map_col(Vector2i(x, y))
	return col

# контур суши поверх тумана войны (game_config map_coast)
const COAST_CELLS := 16.0   # столько клеток от берега в каждую сторону хранит альфа картинки карты

func _map_coast_on() -> bool:
	return surface and CFG.map_coast and _wdef().fog_of_war

# стиль «Клетки»: неоткрытая клетка — пустая или кусочек контура
func _map_hidden(i: int, coast: bool) -> Color:
	if coast and coast_s.size() > i and coast_s[i] >= 0.0 and coast_s[i] < CELL * maxf(1.0, MAP_W / 384.0):
		return CFG.map_coast_color
	return Color(0, 0, 0, 0)

# картинка карты: целиком — когда поменялся мир/этаж; иначе только клетки, открытые с прошлого раза
func _map_tex_update(pc: Vector2i) -> void:
	var n := MAP_W * MAP_H
	_map_t -= get_process_delta_time()
	var fresh := _map_img == null or _map_img.get_width() != MAP_W or _map_img.get_height() != MAP_H
	if not fresh and _map_t > 0.0:
		return
	_map_t = 0.25
	var pitc: Color = theme.get("pit", Color(0.3, 0.5, 1.0))
	var sil := surface and CFG.map_style >= 1
	# надмир меняется только целиком, при постройке: считать отпечаток миллиона клеток четыре раза в секунду незачем
	var coast := _map_coast_on()
	var key := hash(floor_h.size()) ^ (7 if sil else 0) ^ (hash(CFG.map_coast_color) if coast and not sil else 0) ^ (hash(_surf_rev) if surface else hash(grid) ^ hash(pool_map))
	if fresh or key != _map_key or _map_seen.size() != n:
		_map_key = key
		_map_sil = sil
		_map_img = Image.create_empty(MAP_W, MAP_H, false, Image.FORMAT_RGBA8)
		if sil:
			# силуэт: цвет и высота всех клеток (открытость — в маске), рисует шейдер
			var hmax := 1.0
			for m: float in _par(MAP_H, func(y0: int, y1: int) -> float:
				var o := 1.0
				for i in range(y0 * MAP_W, y1 * MAP_W):
					o = maxf(o, floor_h[i])
				return o):
				hmax = maxf(hmax, m)
			var rd := surf_road.size() == n
			var bio := surf_bmap.size() == n and not surf_themes.is_empty()
			var sea := coast_s.size() == n
			var rows := _par(MAP_H, func(y0: int, y1: int) -> Array:
				var im := Image.create_empty(MAP_W, y1 - y0, false, Image.FORMAT_RGBA8)
				var ms := Image.create_empty(MAP_W, y1 - y0, false, Image.FORMAT_RGBA8)
				for y in range(y0, y1):
					for x in MAP_W:
						var i := _idx(x, y)
						var road := rd and surf_road[i] == 1
						var c: Color = surf_themes[mini(surf_bmap[i], surf_themes.size() - 1)]["floor"] if bio and (not road or pool_map[i] == 1) and not sw_cells.has(Vector2i(x, y)) else _map_col(i, x, y, pitc)
						c.a = clampf(coast_s[i] / (CELL * COAST_CELLS) * 0.5 + 0.5, 0.0, 1.0) if sea else 1.0
						im.set_pixel(x, y - y0, c)
						ms.set_pixel(x, y - y0, Color(0.0 if pool_map[i] == 1 else 1.0, 1.0 if road else 0.0, 1.0 if explored[i] != 0 else 0.0, clampf(floor_h[i] / hmax, 0.0, 1.0)))
				return [im.get_data(), ms.get_data()])
			var bi := PackedByteArray()
			var bm := PackedByteArray()
			for rw: Array in rows:
				bi.append_array(rw[0])
				bm.append_array(rw[1])
			_map_img = Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RGBA8, bi)
			_map_mask = Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RGBA8, bm)
			_map_mask_tex = ImageTexture.create_from_image(_map_mask)
		else:
			var rows := _par(MAP_H, func(y0: int, y1: int) -> PackedByteArray:
				var im := Image.create_empty(MAP_W, y1 - y0, false, Image.FORMAT_RGBA8)
				for y in range(y0, y1):
					for x in MAP_W:
						var i := _idx(x, y)
						im.set_pixel(x, y - y0, _map_col(i, x, y, pitc) if explored[i] != 0 else _map_hidden(i, coast))
				return im.get_data())
			_map_img = Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RGBA8, _join_b(rows))
		_map_seen = explored.duplicate()
		_map_tex = ImageTexture.create_from_image(_map_img)
		_map_rev += 1
		return
	if explored == _map_seen:
		return
	# открылось новое: сначала рядом с героем (обычно всё там), остальное — если ещё отличается
	var r := 40
	for y in range(maxi(0, pc.y - r), mini(MAP_H, pc.y + r + 1)):
		for x in range(maxi(0, pc.x - r), mini(MAP_W, pc.x + r + 1)):
			var i := _idx(x, y)
			if explored[i] != _map_seen[i]:
				_map_px(i, x, y, pitc)
				_map_seen[i] = explored[i]
	if explored != _map_seen:
		for y in MAP_H:
			for x in MAP_W:
				var i := _idx(x, y)
				if explored[i] != _map_seen[i]:
					_map_px(i, x, y, pitc)
		_map_seen = explored.duplicate()
	_map_rev += 1
	if _map_sil:
		_map_mask_tex.update(_map_mask)
	else:
		_map_tex.update(_map_img)

func _map_px(i: int, x: int, y: int, pitc: Color) -> void:
	if _map_sil:
		var m := _map_mask.get_pixel(x, y)
		m.b = 1.0 if explored[i] != 0 else 0.0
		_map_mask.set_pixel(x, y, m)
	else:
		_map_img.set_pixel(x, y, _map_col(i, x, y, pitc) if explored[i] != 0 else _map_hidden(i, _map_coast_on()))

# отметки надмира рядом с героем — для мини-карты (всего их сотни), обновляются четыре раза в секунду
var _marks_near: Array[Dictionary] = []
var _marks_ms := -1000
var _marks_n := -1
var _marks_pc := Vector2i(-9999, -9999)

# ───── БОЛЬШАЯ КАРТА: СНИМОК ─────
# Шейдер карты дорогой, а картинка от кадра к кадру та же: рисуем её один раз в снимок размером ровно в пиксели экрана
# и показываем его. Открылось новое, поменялись настройки карты или размер окна — снимок заново. Метки и стрелка — поверх, каждый кадр.
var _map_shot: SubViewport = null
var _map_shot_cv: Control = null
var _map_shot_mat: CanvasItemMaterial = null
var _map_shot_on := false
var _map_shot_key: Array = []
var _map_shot_rect := Rect2()      # где снимок на экране
var _map_rev := 0                  # растёт, когда меняются картинки карты
var _map_set := {}                 # что сейчас стоит в шейдере карты

func _map_shoot() -> void:
	if _map_shot == null:
		_map_shot = SubViewport.new()
		_map_shot.disable_3d = true
		_map_shot.transparent_bg = true
		_map_shot.gui_snap_controls_to_pixels = false   # иначе картинка съедет на долю пикселя
		_map_shot.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_map_shot_cv = Control.new()
		_map_shot_cv.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_map_shot_cv.draw.connect(func() -> void:
			_map_shot_cv.draw_texture_rect_region(_map_tex, Rect2(Vector2.ZERO, _map_cv_rect.size), _map_cv_src))
		_map_shot.add_child(_map_shot_cv)
		overlay.add_child(_map_shot)
		_map_shot_mat = CanvasItemMaterial.new()
		_map_shot_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA   # в прозрачном снимке цвет уже умножен на альфу
	_map_cv.material = _map_shot_mat
	_map_cv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var to_px := overlay.get_viewport().get_final_transform() * overlay.get_global_transform_with_canvas()
	var key := [_map_rev, _map_cv_rect, _map_cv_src, to_px, _map_set]
	if key == _map_shot_key:
		return
	_map_shot_key = key
	var a := to_px * _map_cv_rect.position
	var from := (a * 0.5).floor() * 2.0   # с чётного пикселя: видеокарта считает толщину линий парами пикселей, пары должны совпасть с экранными
	var size := ((to_px * _map_cv_rect.end).ceil() - from).max(Vector2(2, 2))
	_map_shot.size = Vector2i(size)
	_map_shot_cv.material = _map_mat
	_map_shot_cv.position = a - from
	_map_shot_cv.scale = to_px.get_scale()
	_map_shot_cv.size = _map_cv_rect.size
	_map_shot_cv.queue_redraw()
	_map_shot.render_target_update_mode = SubViewport.UPDATE_ONCE
	_map_shot_rect = to_px.affine_inverse() * Rect2(from, size)

# что вообще может попасть на большую карту: вещей и отметок в мире тысячи, поэтому отбираем четыре раза в секунду
var _big_it: Array[Dictionary] = []
var _big_mk: Array[Dictionary] = []
var _big_key: Array = []
var _big_ms := -1000

func _map_lists(afar: bool, plain: bool) -> void:
	var key := [interacts.size(), surf_marks.size(), afar, plain, CFG.map_places]
	if key == _big_key and Time.get_ticks_msec() - _big_ms < 250:
		return
	_big_key = key
	_big_ms = Time.get_ticks_msec()
	_big_it.clear()
	for it: Dictionary in interacts:
		if (not afar or String(it["kind"]) in MAP_AFAR) and not it.has("twig"):   # веток много, на карте им не место
			_big_it.append(it)
	_big_mk.clear()
	for mk: Dictionary in surf_marks:
		if afar and mk.has("find") or plain and CFG.map_places != 1 and not String(mk["kind"]) in CFG.map_main and String(mk["kind"]) != "my_things":
			continue
		_big_mk.append(mk)

# ───── СТОП-КАДР ПОД БОЛЬШОЙ КАРТОЙ ─────
# Игра под картой идёт, но пока герой и камера стоят, мир за ней не перерисовываем (game_config map_still).
# Пошли, поехали, рядом разозлился враг, задели — картинка снова живая.
const MAP_REST := 0.5       # сколько секунд постоять, прежде чем картинка замрёт
const MAP_ALARM := 45.0     # злой враг ближе этого, м — картинка живая
var _map_held := false
var _map_rest := 0.0
var _map_rest_at := Transform3D()
var _map_alarm := false
var _map_alarm_ms := -1000

func _map_still_tick(delta: float) -> void:
	var ok := big_map and scr == "play" and CFG.map_still and cam != null
	if ok:
		var at := cam.global_transform
		if at.origin.distance_squared_to(_map_rest_at.origin) > 0.0025 or at.basis.z.distance_squared_to(_map_rest_at.basis.z) > 0.0001:
			_map_rest_at = at
			_map_rest = 0.0
		if hurt_flash > 0.0:
			_map_rest = 0.0
		if Time.get_ticks_msec() - _map_alarm_ms > 250:
			_map_alarm_ms = Time.get_ticks_msec()
			_map_alarm = false
			for e: Dictionary in enemies:
				var en := e["node"] as Node3D if bool(e["aggro"]) and is_instance_valid(e["node"]) else null
				if en != null and en.global_position.distance_squared_to(player.global_position) < MAP_ALARM * MAP_ALARM:
					_map_alarm = true
					break
		_map_rest += delta
		ok = _map_rest >= MAP_REST and not _map_alarm
	else:
		_map_rest = 0.0
	if ok == _map_held:
		return
	_map_held = ok
	if ok:
		Gfx.hold(get_tree().root, func(_dt: float) -> bool: return _surf_busy())
	else:
		Gfx.release()

func _draw_map(s: Vector2) -> void:
	if _map_cv != null:
		_map_cv_on = false
		_map_cv.queue_redraw()
		_map_dim.queue_redraw()
	if explored.size() != MAP_W * MAP_H or grid.size() != MAP_W * MAP_H:
		return   # карта ещё строится (размер мира поменялся)
	var pc := _cell_of(player.global_position)
	var cell_px := 4.0
	var origin: Vector2
	var x0 := 0
	var y0 := 0
	var x1 := MAP_W
	var y1 := MAP_H
	var msz := CFG.minimap_size
	var by := HudLight.moved(UiLook.def().map_move)   # сдвиг мини-карты (config/ui_look.tres)
	var clip := Rect2(Vector2(s.x - msz - 18.0, 18.0) + by, Vector2(msz, msz))
	if big_map:
		# большая карта — кусок мира вокруг героя (колесо мыши — ближе/дальше), а не весь мир в 1 пиксель на клетку
		var whole := float(maxi(MAP_W, MAP_H))
		if not CFG.map_zoom:
			_map_view = whole
		elif _map_view <= 0.0:
			_map_view = float(CFG.map_view_cells) if CFG.map_view_cells > 0 else whole
		var across := clampf(_map_view, float(CFG.map_zoom_min), whole)
		cell_px = minf(s.x, s.y) * 0.85 / across
		if across >= whole:
			# весь мир, как раньше: целое число пикселей на клетку, по центру экрана
			# (мир больше экрана — меньше пикселя на клетку, иначе карта не влезет)
			cell_px = floorf(cell_px) if CFG.map_pixel_snap and cell_px >= 1.0 and not (surface and CFG.map_style >= 1) else cell_px
		_map_cell_px = cell_px
	if big_map and _map_view >= float(maxi(MAP_W, MAP_H)):
		origin = s * 0.5 - Vector2(MAP_W, MAP_H) * cell_px * 0.5
		var mr0 := Rect2(origin - Vector2(8, 8), Vector2(MAP_W, MAP_H) * cell_px + Vector2(16, 16))
		_map_bg = [mr0, true]
		clip = Rect2(origin, Vector2(MAP_W, MAP_H) * cell_px)
	elif big_map:
		var across := minf(s.x, s.y) * 0.85 / cell_px
		var lw := 270.0 if CFG.map_legend else 0.0   # справа место под легенду
		var cw := minf(float(MAP_W), (s.x * 0.94 - lw) / cell_px)
		var ch := minf(float(MAP_H), across)
		var cx := clampf(float(pc.x) + 0.5, cw * 0.5, float(MAP_W) - cw * 0.5)
		var cy := clampf(float(pc.y) + 0.5, ch * 0.5, float(MAP_H) - ch * 0.5)
		x0 = maxi(0, int(floorf(cx - cw * 0.5)))
		y0 = maxi(0, int(floorf(cy - ch * 0.5)))
		x1 = mini(MAP_W, int(ceilf(cx + cw * 0.5)))
		y1 = mini(MAP_H, int(ceilf(cy + ch * 0.5)))
		origin = Vector2((s.x - lw) * 0.5, s.y * 0.5) - Vector2(cx, cy) * cell_px
		var mr := Rect2(origin + Vector2(x0, y0) * cell_px - Vector2(8, 8), Vector2(x1 - x0, y1 - y0) * cell_px + Vector2(16, 16))
		_map_bg = [mr, true]
		clip = Rect2(origin + Vector2(x0, y0) * cell_px, Vector2(x1 - x0, y1 - y0) * cell_px)
	else:
		var rad := CFG.minimap_cells
		cell_px = msz / float(rad * 2 + 1)
		x0 = maxi(0, pc.x - rad)
		y0 = maxi(0, pc.y - rad)
		x1 = mini(MAP_W, pc.x + rad + 1)
		y1 = mini(MAP_H, pc.y + rad + 1)
		var center := Vector2(s.x - msz * 0.5 - 18.0, msz * 0.5 + 18.0) + by
		origin = center - (Vector2(pc) + Vector2(0.5, 0.5)) * cell_px
		_map_bg = [Rect2(center - Vector2(msz, msz) * 0.5, Vector2(msz, msz)), true]
	# клетки — одна картинка (пиксель = клетка), обновляется только там, где карта открылась; раньше каждая клетка
	# рисовалась отдельным прямоугольником каждый кадр (большая карта — ~34 тыс. штук, отсюда просадка)
	_map_tex_update(pc)
	_map_cv_rect = Rect2(origin + Vector2(x0, y0) * cell_px, Vector2(x1 - x0, y1 - y0) * cell_px)
	_map_cv_src = Rect2(x0, y0, x1 - x0, y1 - y0)
	if _map_cv == null:
		_map_dim = Control.new()   # игра под большой картой темнее
		_map_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map_dim.show_behind_parent = true
		_map_dim.draw.connect(func() -> void:
			if _map_cv_on and big_map and CFG.map_dim > 0.0:
				_map_dim.draw_rect(Rect2(Vector2.ZERO, overlay.size), Color(0, 0, 0, CFG.map_dim)))
		overlay.add_child(_map_dim)
		_map_cv = Control.new()
		_map_cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map_cv.show_behind_parent = true    # под метками, которые рисует overlay
		_map_cv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_map_cv.draw.connect(func() -> void:
			if _map_tex != null and _map_cv_on:
				if _map_shot_on:
					_map_cv.draw_texture_rect(_map_shot.get_texture(), _map_shot_rect, false)
					return
				if not _map_sil:
					var bg: Rect2 = _map_bg[0]
					_map_cv.draw_rect(bg, Color(0, 0, 0, 0.6))
					_map_cv.draw_rect(bg.grow(-0.5), Color(1, 1, 1), false, 1.0)
				_map_cv.draw_texture_rect_region(_map_tex, _map_cv_rect, _map_cv_src))
		overlay.add_child(_map_cv)
	_map_cv_on = true
	if _map_sil:
		if _map_mat == null:
			_map_mat = ShaderMaterial.new()
			_map_mat.shader = load("res://scenes/ui/map_silhouette.gdshader")
		_map_cv.material = _map_mat
		_map_cv.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var cells := Vector2(MAP_W, MAP_H)
		var far := CFG.map_new_look and big_map and _map_view >= float(maxi(MAP_W, MAP_H))
		var look := {
			"mask_tex": _map_mask_tex,
			"cells": cells,
			"reg": Rect2(_map_cv_src.position / cells, _map_cv_src.size / cells),
			"round": 0.0 if big_map else 1.0,
			"round_soft": CFG.minimap_edge_soft,
			"px": _map_cv_rect.size.x / maxf(1.0, _map_cv_src.size.x),
			"bright": CFG.map_bright,
			"outline": CFG.map_outline,
			"outline_col": CFG.map_outline_color,
			"coast_px": CFG.map_coast_width if _map_coast_on() else 0.0,
			"coast_col": CFG.map_coast_color,
			"coast_range": COAST_CELLS,
			"calm": CFG.map_calm if far else 0.0,
			"water_col": CFG.map_water if far else Color(0, 0, 0, 0),
			"ragged": CFG.map_ragged,
			"alpha": CFG.map_alpha,
			"detail": CFG.map_detail,
			"style": CFG.map_style,
			"saturation": CFG.map_saturation,
			"relief": CFG.map_relief,
			"light_dir": Vector2(sin(deg_to_rad(CFG.map_light_angle)), -cos(deg_to_rad(CFG.map_light_angle))),
			"forest": CFG.map_forest,
			"snow": CFG.map_snow,
			"contours": CFG.map_contours,
			"contour_step": float(CFG.map_contour_step),
			"paper": CFG.map_paper,
			"tint": CFG.map_tint,
			"ink": CFG.map_ink_color,
			"road_col": CFG.map_road_color,
			"road_edge": CFG.map_road_edge,
		}
		for k: String in look:
			if not _map_set.has(k) or _map_set[k] != look[k]:
				_map_mat.set_shader_parameter(k, look[k])
		_map_set = look
		_map_shot_on = big_map
		if big_map:
			_map_shoot()
	else:
		_map_shot_on = false
		_map_cv.material = null
		_map_cv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map_cv.visible = true
	_map_cv.queue_redraw()
	_map_dim.queue_redraw()
	# мини-карта: что дальше её круга, даже не смотрим (на большой карте тысячи вещей)
	var see := INF if big_map else pow(float(CFG.minimap_cells + 2) * CELL, 2.0)
	var ppos := player.global_position
	# отдалили карту так, что мелочь слилась бы в кашу, — только деревни, пещеры, вышки и свой транспорт
	# (map_places ≥ 1 — и на маленьком мире, когда карта целиком)
	var plain := big_map and surface and CFG.map_places > 0
	var across_now := minf(s.x, s.y) * 0.85 / cell_px
	var afar := big_map and CFG.map_small_cells > 0 and across_now > float(CFG.map_small_cells) or plain and _map_view >= float(maxi(MAP_W, MAP_H))
	plain = plain and afar
	_map_spots.clear()
	var tops: Array[Array] = []   # главные места: рисуются поверх точек
	_near_things()
	if big_map:
		_map_lists(afar, plain)
	for it: Dictionary in (_big_it if big_map else _near_map):
		if Vector2((it["pos"] as Vector3).x - ppos.x, (it["pos"] as Vector3).z - ppos.z).length_squared() > see:
			continue
		if afar and not String(it["kind"]) in MAP_AFAR:
			continue
		var ic := _cell_of(it["pos"])
		if explored[_idx(ic.x, ic.y)] == 0:
			continue
		var p2 := origin + (Vector2(ic) + Vector2(0.5, 0.5)) * cell_px
		if not clip.has_point(p2) or (not big_map and p2.distance_to(clip.get_center()) > clip.size.x * 0.5):
			continue
		var ik := String(it["kind"])
		if CFG.map_own and ik == "tent" and surface:   # её рисует _map_own
			continue
		if ik == "door" or ik == "my_things" or ik == "find" or ik == "fuel" or ik == "shelter" or ik == "captured" or ik == "oil" or ik == "vending" or ik == "bird" or ik == "way" or ik == "transport" or (ik == "cargo" and (it["cargo"] as Dictionary).has("drop")):   # находки рисуются ниже, своим значком
			continue
		if ik == "car" and not bool(it.get("on_map", true)):   # config/car.tres, moto.tres → on_map
			continue
		if ik == "car" and int(it.get("veh", 0)) == 1:
			ik = "moto"
		if it.has("outside"):   # таверны нет, хозяин на улице — значок жителя
			ik = "npc"
		var idone := bool(it.get("open", false)) or bool(it.get("taken", false))
		if big_map:
			_map_spots.append([p2, ik, ""])
		_map_icon(p2, ik, _map_ic_big() * 0.8 if big_map else CFG.map_icon_mini * 0.8, idone)
		_icons_seen[ik] = true
	if not surface and CFG.climb_glow:
		# лианы и лестницы на уступах: чёрточка вдоль стены уступа
		for cz: Dictionary in climbs:
			var ca: Vector2i = cz["a"]
			if not _inb(ca.x, ca.y) or explored[_idx(ca.x, ca.y)] == 0:
				continue
			var dd: Vector2i = cz["dir"]
			var pc2 := origin + (Vector2(ca) + Vector2(0.5, 0.5) + Vector2(dd) * 0.45) * cell_px
			if not big_map and not clip.has_point(pc2):
				continue
			var sd := Vector2(dd.y, -dd.x) * maxf(2.5, cell_px * 0.7)
			overlay.draw_line(pc2 - sd, pc2 + sd, CFG.climb_glow_color, maxf(2.0, cell_px * 0.35))
	if _rope_def().on_map:
		# повешенные верёвки: чёрточка от закрепа вниз по склону
		for rp: RopeLine in ropes:
			if not is_instance_valid(rp):
				continue
			var ra := origin + Vector2(rp.anchor.x, rp.anchor.z) / CELL * cell_px
			if clip.has_point(ra) and (big_map or ra.distance_to(clip.get_center()) < clip.size.x * 0.48):
				var rb := ra + Vector2(rp.out.x, rp.out.z) * maxf(6.0, cell_px * 2.0)
				overlay.draw_line(ra, rb, _rope_def().color, 2.0)
				overlay.draw_circle(ra, 2.5, _rope_def().color)
	if surface:
		# надмир: входы в пещеры, вышки, святилища, руины (открытые на карте)
		if not big_map and (Time.get_ticks_msec() - _marks_ms > 250 or _marks_n != surf_marks.size() or pc.distance_squared_to(_marks_pc) > 9):
			_marks_about(pc)
		for mk: Dictionary in (_big_mk if big_map else _marks_near):
			var mc: Vector2i = mk["cell"]
			if bool(mk.get("hide", false)):   # ещё не замечено
				continue
			if CFG.map_own and String(mk["kind"]) == "home":   # его рисует _map_own
				continue
			if Vector2(mc - pc).length_squared() * CELL * CELL > see or afar and mk.has("find"):
				continue
			if explored[_idx(mc.x, mc.y)] == 0 and not (mk.has("find") and _find_near_map(mk["find"])) and not bool(mk.get("always", false)):
				continue
			var p3 := origin + (Vector2(mc) + Vector2(0.5, 0.5)) * cell_px
			if not clip.has_point(p3) or (not big_map and p3.distance_to(clip.get_center()) > clip.size.x * 0.5):
				continue
			var done := poi_done.has(String(mk.get("poi", "-"))) or bool(mk.get("done", false))
			var r3 := _map_ic_big() * 1.15 if big_map else CFG.map_icon_mini
			var mkk := String(mk["kind"])
			if mkk == "find":
				mkk = _find_icon(mk["find"])
				if mkk == "":
					continue
			if mkk == "captured" and done:
				mkk = "freed"
				done = false
			if mkk == "oil" and done:
				mkk = "lake"
				done = false
			if mkk == "shelter":
				done = not _shelter_lit(int(mk["vi"]))
				r3 *= 1.3   # сюда идут — виднее остальных
			if mkk == "village" and not _village_saved(int(mk["village"])):
				done = true
			var nm := _map_mark_name(mk) if big_map else ""
			if plain:
				if String(mk["kind"]) in CFG.map_main or mkk == "my_things":
					tops.append([p3, mkk, r3, done, nm if mkk in ["village", "wtower", "my_things"] else ""])
				elif CFG.map_places == 1:
					_map_dot(p3, mkk, done)
				else:
					continue
				_map_spots.append([p3, mkk, nm])
				_icons_seen[mkk] = true
				continue
			if big_map:
				_map_spots.append([p3, mkk, nm])
			_map_icon(p3, mkk, r3, done)
			_icons_seen[mkk] = true
			if big_map and (not afar or mkk in ["village", "wtower"]):
				if nm != "":
					_txt(p3 + Vector2(r3 * 1.3, -r3 - CFG.map_label_size * 0.6), nm, CFG.map_label_size, Color(1, 1, 1, 0.95))
		if big_map:
			_rm_map(origin, cell_px, clip)   # имена зон
		_map_tops(tops, clip)
	if big_map and CFG.map_legend:
		_map_legend(s)
	if surface and _story_cell.x >= 0:
		# цель вводной цепочки (config/story.tres): пульсирующее кольцо; на мини-карте за краем — у края
		var ps := origin + (Vector2(_story_cell) + Vector2(0.5, 0.5)) * cell_px
		if true:
			var cc := clip.get_center()
			var dv := ps - cc
			var lim := clip.size.x * 0.5 - 8.0
			if absf(dv.x) > lim or absf(dv.y) > lim:
				ps = cc + dv * (lim / maxf(absf(dv.x), absf(dv.y)))
		var pr := maxf(6.0, cell_px * 2.0) * (1.0 + 0.2 * sin(_t * 4.0))
		overlay.draw_arc(ps, pr, 0.0, TAU, 32, Color(0, 0, 0, 0.7), 4.0)
		overlay.draw_arc(ps, pr, 0.0, TAU, 32, Color(1.0, 0.85, 0.3), 2.0)
		var st := _story_step()
		if big_map and st != null:
			_map_spot_goal(ps, _story_fmt(st.title))
	_delivery_map(origin, cell_px, clip)   # путь и место, куда нести груз (12g)
	if surface and CFG.map_own:
		_map_own(origin, cell_px, clip)   # после цели: её кружок крупнее и закрыл бы их
	if big_map and surface and _dlv_on():
		for c: Dictionary in cargo_more + ([cargo] if _dlv_calls(cargo) else []):
			_map_spot_goal(origin + (Vector2(_dlv_cell(c)) + Vector2(0.5, 0.5)) * cell_px, "Отнести сюда: %s" % _cargo_def(c).title)
	var pp := origin + Vector2(player.global_position.x, player.global_position.z) / CELL * cell_px
	if not big_map:
		hud_ui.light.map_at = Rect2(overlay.global_position + clip.position, clip.size)
	if not big_map and _map_sil and CFG.minimap_ring.a > 0.01 and CFG.minimap_ring_width > 0.0:
		overlay.draw_arc(clip.get_center(), clip.size.x * 0.5 - CFG.minimap_ring_width * 0.5, 0.0, TAU, 96, CFG.minimap_ring, CFG.minimap_ring_width, true)
	# стрелка — куда повёрнут герой; за рулём — нос машины (от первого лица голова крутится отдельно);
	# game_config map_arrow_camera — куда смотрит камера
	var f := Vector3(-sin(_car_yaw), 0.0, -cos(_car_yaw)) if driving else _look_flat()
	if CFG.map_arrow_camera and cam != null:
		var cf := -cam.global_basis.z
		cf.y = 0.0
		if cf.length() > 0.01:
			f = cf.normalized()
	var fd := Vector2(f.x, f.z)
	var sd := Vector2(-fd.y, fd.x)
	var sz := maxf(_map_ic_big() if big_map else 5.0, cell_px * 1.2)
	overlay.draw_colored_polygon(PackedVector2Array([pp + fd * sz, pp - fd * sz * 0.6 + sd * sz * 0.6, pp - fd * sz * 0.6 - sd * sz * 0.6]), Color(1.0, 0.3, 0.2))
	if big_map:
		_map_hover()
	if big_map and not _map_sil:
		overlay.draw_string(ThemeDB.fallback_font, origin + Vector2(0, -14), tr("Карта (M — закрыть). Жёлтое — сундуки, розовое — алтари, зелёное — спуск, синее — торговец, чёрное — пропасть, коричневое — двери и мосты"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.8))

# чем нарисована карта: её картинка и краски, чтобы показать кусок в другом окне. Пусто — карты ещё нет
func _map_look() -> Dictionary:
	if _map_tex == null or not surface:
		return {}
	if not _map_sil or _map_mat == null:
		return {"tex": _map_tex, "mat": null}
	var m := _map_mat.duplicate() as ShaderMaterial
	m.set_shader_parameter("round", 0.0)
	m.set_shader_parameter("calm", CFG.map_calm if CFG.map_new_look else 0.0)
	m.set_shader_parameter("water_col", CFG.map_water if CFG.map_new_look else Color(0, 0, 0, 0))
	return {"tex": _map_tex, "mat": m}

# ───── ЗНАЧКИ КАРТЫ ─────
# У каждого вида места своя форма (видно и на мини-карте), на большой карте — подписи и легенда.
const MAP_ICONS := {
	"chest": ["Сундук", Color(1.0, 0.8, 0.25)], "plant": ["Растение для сбора", Color(0.75, 0.5, 1.0)],
	"npc": ["Житель", Color(0.55, 0.85, 1.0)], "merchant": ["Торговец", Color(0.45, 0.7, 1.0)],
	"campfire": ["Костёр", Color(1.0, 0.55, 0.2)], "my_things": ["Твои вещи", Color(1.0, 0.45, 0.4)], "tent": ["Твоя палатка", Color(0.4, 0.92, 0.9)], "home": ["Твой дом", Color(0.4, 0.92, 0.9)], "tavern": ["Таверна, кровать", Color(0.95, 0.75, 0.5)],
	"elder": ["Старейшина", Color(1.0, 0.95, 0.5)], "mount": ["Птица", Color(0.6, 1.0, 0.7)], "car": ["Машина", Color(0.75, 1.0, 0.45)],
	"birds": ["Поляна топотунов", Color(0.95, 0.62, 0.4)], "glade": ["Поляна монстров", Color(1.0, 0.5, 0.35)],
	"moto": ["Мотоцикл", Color(1.0, 0.62, 0.35)], "fuel": ["Заправка", Color(1.0, 0.55, 0.3)],
	"moto_shed": ["Сарай у старой заправки", Color(0.8, 0.55, 0.38)], "moto_part": ["Деталь мотоцикла", Color(1.0, 0.72, 0.35)], "car_park": ["Чужая машина", Color(0.75, 1.0, 0.45)],
	"post": ["Почта: грузы", Color(0.5, 0.85, 1.0)], "cargo": ["Груз", Color(1.0, 0.8, 0.35)],
	"shelter": ["Приют", Color(1.0, 0.62, 0.3)], "crop": ["Урожай", Color(0.6, 0.95, 0.45)], "gbed": ["Грядка", Color(0.6, 0.95, 0.45)],
	"altar": ["Алтарь", Color(1.0, 0.45, 1.0)], "stairs": ["Спуск, выход", Color(0.3, 1.0, 0.5)],
	"cave": ["Пещера", Color(0.85, 0.6, 1.0)], "tower": ["Вышка (открывает карту)", Color(1, 1, 1)],
	"castle": ["Замок", Color(0.78, 0.82, 0.92)], "keep": ["Башня", Color(0.78, 0.82, 0.92)], "great_tree": ["Великое дерево", Color(0.5, 0.9, 0.4)], "chapel": ["Храм", Color(0.82, 0.8, 1.0)], "cliff": ["Утёс", Color(0.86, 0.84, 0.78)], "ravine": ["Расщелина", Color(0.72, 0.74, 0.84)], "night_root": ["Корень кошмара", Color(0.8, 0.66, 1.0)], "dead_tower": ["Заброшенная вышка", Color(1.0, 0.55, 0.38)], "bloom_land": ["Расцветшая земля", Color(1.0, 0.62, 0.76)], "coal_mine": ["Угольная шахта", Color(1.0, 0.6, 0.3)], "vein": ["Жила руды", Color(0.95, 0.6, 0.35)], "grot": ["Заваленная пещерка", Color(0.8, 0.75, 0.7)],
	"shrine": ["Святилище", Color(0.4, 0.95, 1.0)], "village": ["Деревня", Color(1.0, 0.85, 0.4)], "angel": ["Статуя ангела", Color(0.93, 0.94, 1.0)], "mill": ["Мельница", Color(1.0, 0.86, 0.5)], "ridge": ["Сигнальный костёр", Color(1.0, 0.55, 0.3)],
	"boss": ["Полевой босс", Color(1.0, 0.25, 0.2)], "wonder": ["Чудо, о котором говорят", Color(1.0, 0.9, 0.55)], "wtower": ["Башня колдуна", Color(0.7, 0.4, 1.0)],
	"ruin": ["Руины", Color(0.9, 0.6, 0.35)], "item": ["Вещь", Color(0.9, 0.9, 0.9)],
	"find": ["Что-то интересное", Color(1.0, 0.95, 0.75)], "f_wisp": ["Огонёк", Color(0.55, 0.95, 1.0)],
	"f_stones": ["Поющие камни", Color(1.0, 0.8, 0.35)], "f_sleeper": ["Спящий валун", Color(0.72, 0.7, 0.66)],
	"captured": ["Захваченное место", Color(0.95, 0.35, 0.75)], "freed": ["Вольное место", Color(1.0, 0.85, 0.4)],
	"oil": ["Мазутное озеро", Color(0.62, 0.5, 0.72)], "lake": ["Чистое озеро", Color(0.4, 0.85, 1.0)],
	"f_camp": ["Привал странника", Color(1.0, 0.65, 0.35)], "f_star": ["Упавшая звезда", Color(1.0, 0.95, 0.5)],
	"f_view": ["Обзорное место", Color(0.95, 0.9, 0.75)], "f_spring": ["Источник", Color(0.45, 0.95, 0.9)],
	"f_song": ["Песня камней", Color(0.65, 0.8, 1.0)], "f_twins": ["Каменные близнецы", Color(0.75, 0.95, 0.6)],
	"f_beasts": ["Каменные звери", Color(1.0, 0.75, 0.5)], "f_head": ["Каменная голова", Color(0.85, 0.7, 1.0)],
}
const MAP_ALIAS := {"bed": "tavern", "board": "tavern", "exit": "stairs", "relic": "altar", "wshrine": "shrine", "eggs": "mount", "gold": "chest", "ammo": "item", "lair": "boss"}
const MAP_AFAR := ["car", "mount", "tent", "stairs", "exit"]   # вещи, которые видно и на отдалённой карте (мотоцикл — тоже car)
var _icons_seen := {}
var _map_view := 0.0   # большая карта: сколько клеток видно поперёк (колесо мыши)
var _map_cell_px := 4.0

# значки на большой карте: свой размер (game_config map_icon_big) или 0 — как раньше, по размеру клетки
func _map_ic_big() -> float:
	return CFG.map_icon_big if CFG.map_icon_big > 0.0 else maxf(3.0, _map_cell_px * 1.1)

func _map_icon(p: Vector2, kind: String, r: float, done := false) -> void:
	var k := String(MAP_ALIAS.get(kind, kind))
	var col: Color = (MAP_ICONS[k][1] as Color) if MAP_ICONS.has(k) else Color(1.0, 0.85, 0.2)
	if done:
		col = Color(col.r, col.g, col.b).lerp(Color(0.45, 0.42, 0.4), 0.7)
	var ol := Color(0, 0, 0, 0.75)
	var poly := PackedVector2Array()
	match k:
		"chest":   # сундучок: короб и крышка
			overlay.draw_rect(Rect2(p - Vector2(r * 1.05, r * 0.85), Vector2(r * 2.1, r * 1.7)), ol)
			overlay.draw_rect(Rect2(p - Vector2(r * 0.8, r * 0.6), Vector2(r * 1.6, r * 1.2)), col)
			overlay.draw_line(p + Vector2(-r * 0.8, -r * 0.1), p + Vector2(r * 0.8, -r * 0.1), ol, maxf(1.0, r * 0.25))
			return
		"bloom_land":   # цветок: пять лепестков
			for w: float in [1.0, 0.0]:
				for i in 5:
					overlay.draw_circle(p + Vector2.from_angle(TAU * i / 5.0 - PI / 2.0) * r * 0.72, r * 0.52 + maxf(1.5, r * 0.25) * w, ol if w > 0.0 else col, true, -1.0, true)
			overlay.draw_circle(p, r * 0.42, Color(1.0, 0.86, 0.4), true, -1.0, true)
			return
		"my_things":   # завязанный мешок
			for w: float in [1.0, 0.0]:
				var g := maxf(1.5, r * 0.28) * w
				overlay.draw_circle(p + Vector2(0, r * 0.3), r * 0.85 + g, ol if w > 0.0 else col, true, -1.0, true)
				overlay.draw_line(p + Vector2(0, -r * 0.3), p + Vector2(0, -r * 0.95), ol if w > 0.0 else col, r * 0.7 + g * 2.0)
			overlay.draw_line(p + Vector2(-r * 0.5, -r * 0.5), p + Vector2(r * 0.5, -r * 0.5), ol, maxf(1.0, r * 0.25))
			return
		"dead_tower":   # опора с двумя траверсами
			for w: float in [1.0, 0.0]:
				var g := (maxf(1.5, r * 0.28) * w) * 2.0 + r * 0.26
				var cc := ol if w > 0.0 else col
				for s: float in [-1.0, 1.0]:
					overlay.draw_line(p + Vector2(s * r * 0.8, r * 1.2), p + Vector2(0, -r * 1.35), cc, g, true)
				overlay.draw_line(p + Vector2(-r * 0.95, -r * 0.6), p + Vector2(r * 0.95, -r * 0.6), cc, g, true)
				overlay.draw_line(p + Vector2(-r * 0.7, 0), p + Vector2(r * 0.7, 0), cc, g, true)
			return
		"night_root":   # сердце в когтях-корнях
			for w: float in [1.0, 0.0]:
				var g := maxf(1.5, r * 0.28) * w
				for s: float in [-1.0, 1.0]:
					overlay.draw_polyline(PackedVector2Array([p + Vector2(s * r * 0.35, r * 1.1), p + Vector2(s * r * 1.05, r * 0.45), p + Vector2(s * r * 0.95, -r * 0.45), p + Vector2(s * r * 0.3, -r * 1.2)]), ol if w > 0.0 else col, r * 0.36 + g * 2.0, true)
				overlay.draw_circle(p, r * 0.42 + g, ol if w > 0.0 else col.lightened(0.5), true, -1.0, true)
			return
		"castle", "keep":   # зубчатая стена между двух башен; одинокая башня — без стены
			for w: float in [1.0, 0.0]:
				var g := maxf(1.5, r * 0.28) * w
				var cc := ol if w > 0.0 else col
				for tx: float in ([-0.95, 0.95] if k == "castle" else [0.0]):
					var tw := r * (0.42 if k == "castle" else 0.6)
					overlay.draw_rect(Rect2(p + Vector2(r * tx - tw - g, -r * 0.7 - g), Vector2(tw * 2.0 + g * 2.0, r * 1.9 + g * 2.0)), cc)
					overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(r * tx - tw * 1.3 - g * 1.5, -r * 0.7 + g), p + Vector2(r * tx, -r * 1.9 - g * 1.6), p + Vector2(r * tx + tw * 1.3 + g * 1.5, -r * 0.7 + g)]), cc)
				if k == "castle":
					overlay.draw_rect(Rect2(p + Vector2(-r * 0.6 - g, -g), Vector2(r * 1.2 + g * 2.0, r * 1.2 + g * 2.0)), cc)
			overlay.draw_rect(Rect2(p + Vector2(-r * 0.22, r * 0.5), Vector2(r * 0.44, r * 0.7)), ol)
			return
		"wonder":   # звезда с четырьмя лучами
			for w: float in [1.45, 1.05]:
				var star := PackedVector2Array()
				for i in 8:
					star.append(p + Vector2.from_angle(float(i) * PI * 0.25) * r * w * (1.35 if i % 2 == 0 else 0.5))
				overlay.draw_colored_polygon(star, ol if w > 1.2 else col)
			return
		"ravine":   # трещина в земле
			for w: float in [1.0, 0.0]:
				var g := maxf(1.5, r * 0.28) * w
				overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.5, -r * 1.35 - g * 1.4), p + Vector2(r * 0.5 + g, -r * 0.35), p + Vector2(r * 0.2 + g, r * 0.1), p + Vector2(r * 0.7 + g, r * 1.3 + g * 1.4),
					p + Vector2(-r * 0.45 - g, r * 0.35), p + Vector2(-r * 0.15 - g, -r * 0.15)]), ol if w > 0.0 else col)
			return
		"cliff":   # острая скала с уступом
			for w: float in [1.0, 0.0]:
				var g := maxf(1.5, r * 0.28) * w
				overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 1.25 - g * 1.3, r * 1.1 + g), p + Vector2(-r * 1.0 - g, r * 0.1 - g), p + Vector2(-r * 0.4 - g * 0.6, 0.0 - g), p + Vector2(-r * 0.1 - g, -r * 1.3 - g),
					p + Vector2(r * 0.5 + g, -r * 1.3 - g), p + Vector2(r * 1.15 + g * 1.3, r * 1.1 + g)]), ol if w > 0.0 else col)
			return
		"chapel":   # зал с острой крышей и башня со шпилем
			for w: float in [1.0, 0.0]:
				var g := maxf(1.5, r * 0.28) * w
				var hc := ol if w > 0.0 else col
				overlay.draw_rect(Rect2(p + Vector2(-r * 0.35 - g, -g), Vector2(r * 1.35 + g * 2.0, r * 1.2 + g * 2.0)), hc)
				overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.5 - g * 1.4, g * 0.6), p + Vector2(r * 0.33, -r * 0.95 - g * 1.5), p + Vector2(r * 1.15 + g * 1.4, g * 0.6)]), hc)
				overlay.draw_rect(Rect2(p + Vector2(-r * 1.05 - g, -r * 0.7 - g), Vector2(r * 0.7 + g * 2.0, r * 1.9 + g * 2.0)), hc)
				overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 1.2 - g * 1.3, -r * 0.65 + g * 0.4), p + Vector2(-r * 0.7, -r * 2.1 - g * 1.8), p + Vector2(-r * 0.2 + g * 1.3, -r * 0.65 + g * 0.4)]), hc)
			overlay.draw_rect(Rect2(p + Vector2(r * 0.15, r * 0.45), Vector2(r * 0.38, r * 0.75)), ol)
			return
		"great_tree":   # ствол и круглая крона
			for w: float in [1.0, 0.0]:
				var g := maxf(1.5, r * 0.28) * w
				var tc := ol if w > 0.0 else col
				overlay.draw_rect(Rect2(p + Vector2(-r * 0.22 - g, -g), Vector2(r * 0.44 + g * 2.0, r * 1.3 + g * 2.0)), tc)
				for q: Vector2 in [Vector2(-0.6, -0.4), Vector2(0.6, -0.4), Vector2(0.0, -1.0)]:
					overlay.draw_circle(p + q * r, r * 0.72 + g, tc)
			return
		"glade":   # морда с рогами
			for w: float in [1.25, 1.0]:
				var gc := ol if w > 1.0 else col
				for sx: float in [-1.0, 1.0]:
					overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(sx * r * 0.15, -r * 0.35) * w, p + Vector2(sx * r * 0.95, -r * 1.3) * w, p + Vector2(sx * r * 0.85, r * 0.1) * w]), gc)
				overlay.draw_circle(p + Vector2(0, r * 0.2), r * 0.85 * w, gc)
			for sx: float in [-1.0, 1.0]:
				overlay.draw_circle(p + Vector2(sx * r * 0.35, r * 0.1), maxf(1.0, r * 0.2), ol)
			return
		"post":   # конверт
			overlay.draw_rect(Rect2(p - Vector2(r * 1.2, r * 0.9), Vector2(r * 2.4, r * 1.8)), ol)
			overlay.draw_rect(Rect2(p - Vector2(r, r * 0.7), Vector2(r * 2.0, r * 1.4)), col)
			overlay.draw_polyline(PackedVector2Array([p + Vector2(-r, -r * 0.7), p + Vector2(0, r * 0.15), p + Vector2(r, -r * 0.7)]), ol, maxf(1.0, r * 0.22))
			return
		"shelter":   # домик с мачтой и флагом; огонь ещё не горит — домик пустой внутри
			var fc: Color = MAP_ICONS[k][1]
			for w: float in [maxf(3.0, r * 0.6), maxf(1.2, r * 0.25)]:
				overlay.draw_line(p + Vector2(-r * 0.7, r), p + Vector2(-r * 0.7, -r * 1.5), ol if w > r * 0.3 else fc, w)
			overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.7, -r * 1.8), p + Vector2(r * 1.0, -r * 1.05), p + Vector2(-r * 0.7, -r * 0.3)]), ol)
			overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.6, -r * 1.45), p + Vector2(r * 0.5, -r * 1.05), p + Vector2(-r * 0.6, -r * 0.65)]), fc)
			overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.85, r * 1.25), p + Vector2(r * 0.35, -r * 0.55), p + Vector2(r * 1.55, r * 1.25)]), ol)
			overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.4, r * 1.0), p + Vector2(r * 0.35, -r * 0.15), p + Vector2(r * 1.1, r * 1.0)]), fc)
			if done:
				overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.05, r * 0.82), p + Vector2(r * 0.35, r * 0.2), p + Vector2(r * 0.75, r * 0.82)]), Color(0.12, 0.1, 0.1))
			return
		"cargo", "moto_part":   # ящик с ремнями крест-накрест
			overlay.draw_rect(Rect2(p - Vector2(r * 1.1, r * 1.1), Vector2(r * 2.2, r * 2.2)), ol)
			overlay.draw_rect(Rect2(p - Vector2(r * 0.85, r * 0.85), Vector2(r * 1.7, r * 1.7)), col)
			overlay.draw_line(p + Vector2(0, -r * 0.85), p + Vector2(0, r * 0.85), ol, maxf(1.0, r * 0.22))
			overlay.draw_line(p + Vector2(-r * 0.85, 0), p + Vector2(r * 0.85, 0), ol, maxf(1.0, r * 0.22))
			return
		"plant":   # цветок-ромбик
			r *= 0.7
			poly = PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
		"npc", "merchant", "elder":   # человечек: голова и плечи
			overlay.draw_circle(p + Vector2(0, -r * 0.55), r * 0.6, ol)
			overlay.draw_circle(p + Vector2(0, r * 0.55), r * 0.85, ol)
			overlay.draw_circle(p + Vector2(0, r * 0.6), r * 0.62, col)
			overlay.draw_circle(p + Vector2(0, -r * 0.55), r * 0.42, col)
			if k == "merchant":
				overlay.draw_circle(p + Vector2(r * 0.85, -r * 0.7), r * 0.4, Color(1.0, 0.85, 0.2))
			elif k == "elder":
				overlay.draw_circle(p + Vector2(0, -r * 1.25), r * 0.25, Color(1, 1, 1))
			return
		"campfire":   # язычок пламени
			poly = PackedVector2Array([p + Vector2(0, -r * 1.2), p + Vector2(r * 0.8, r * 0.3), p + Vector2(0, r * 0.9), p + Vector2(-r * 0.8, r * 0.3)])
		"tavern", "village", "moto_shed":   # домик
			poly = PackedVector2Array([p + Vector2(0, -r * 1.1), p + Vector2(r, -r * 0.2), p + Vector2(r, r * 0.9), p + Vector2(-r, r * 0.9), p + Vector2(-r, -r * 0.2)])
		"car", "car_park":   # машинка сбоку: кузов, кабина, два колеса
			overlay.draw_rect(Rect2(p + Vector2(-r * 1.35, -r * 0.45), Vector2(r * 2.7, r * 0.95)), ol)
			overlay.draw_rect(Rect2(p + Vector2(-r * 0.95, -r * 1.05), Vector2(r * 1.6, r * 0.8)), ol)
			overlay.draw_rect(Rect2(p + Vector2(-r * 1.15, -r * 0.25), Vector2(r * 2.3, r * 0.6)), col)
			overlay.draw_rect(Rect2(p + Vector2(-r * 0.75, -r * 0.85), Vector2(r * 1.2, r * 0.65)), col)
			for wx: float in [-0.7, 0.7]:
				overlay.draw_circle(p + Vector2(wx * r, r * 0.5), r * 0.42, ol)
			return
		"moto":   # два колеса и рама
			for w2: Array in [[ol, 0.62, 0.55], [col, 0.62, 0.22]]:
				for wx: float in [-0.75, 0.75]:
					overlay.draw_arc(p + Vector2(wx * r, r * 0.35), r * float(w2[1]) * 0.8, 0.0, TAU, 16, w2[0], r * float(w2[2]))
				overlay.draw_polyline(PackedVector2Array([p + Vector2(-r * 0.75, r * 0.35), p + Vector2(0, -r * 0.3), p + Vector2(r * 0.5, -r * 0.3), p + Vector2(r * 0.75, r * 0.35)]), w2[0], r * float(w2[2]) * 1.2)
			return
		"fuel":   # колонка со шлангом
			overlay.draw_rect(Rect2(p + Vector2(-r * 0.95, -r * 1.2), Vector2(r * 1.5, r * 2.4)), ol)
			overlay.draw_polyline(PackedVector2Array([p + Vector2(r * 0.4, r * 0.6), p + Vector2(r, r * 0.6), p + Vector2(r, -r * 0.6), p + Vector2(r * 0.5, -r)]), ol, maxf(2.0, r * 0.55))
			overlay.draw_rect(Rect2(p + Vector2(-r * 0.75, -r), Vector2(r * 1.1, r * 2.0)), col)
			overlay.draw_polyline(PackedVector2Array([p + Vector2(r * 0.4, r * 0.6), p + Vector2(r, r * 0.6), p + Vector2(r, -r * 0.6), p + Vector2(r * 0.5, -r)]), col, maxf(1.0, r * 0.25))
			overlay.draw_rect(Rect2(p + Vector2(-r * 0.5, -r * 0.75), Vector2(r * 0.6, r * 0.55)), Color(0.12, 0.08, 0.05))
			return
		"mount":   # птица-галочка
			overlay.draw_polyline(PackedVector2Array([p + Vector2(-r, -r * 0.3), p + Vector2(0, r * 0.4), p + Vector2(r, -r * 0.3)]), ol, r * 0.7)
			overlay.draw_polyline(PackedVector2Array([p + Vector2(-r, -r * 0.3), p + Vector2(0, r * 0.4), p + Vector2(r, -r * 0.3)]), col, r * 0.4)
			return
		"angel":   # два крыла и голова
			for w6: Array in [[ol, 1.25], [col, 1.0]]:
				var r6 := r * float(w6[1])
				for s6: float in [-1.0, 1.0]:
					overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(0, r6 * 0.5), p + Vector2(s6 * r6 * 0.7, -r6), p + Vector2(s6 * r6 * 1.25, -r6 * 0.7), p + Vector2(s6 * r6 * 1.1, r6 * 0.7)]), w6[0])
				overlay.draw_circle(p + Vector2(0, -r * 0.35), r6 * 0.42, w6[0])
			return
		"mill":   # крылья мельницы
			for w7: Array in [[ol, 0.62], [col, 0.34]]:
				for a7 in 4:
					var u7 := Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(a7))
					overlay.draw_line(p + u7 * r * 0.1, p + u7 * r * 1.3, w7[0], maxf(1.5, r * float(w7[1])))
			return
		"birds":   # след птичьей лапы
			for w4: Array in [[ol, 0.75], [col, 0.36]]:
				for q4: Vector2 in [Vector2(-0.95, -0.55), Vector2(0, -1.15), Vector2(0.95, -0.55), Vector2(0, 1.0)]:
					overlay.draw_line(p + Vector2(0, r * 0.35), p + q4 * r, w4[0], maxf(1.5, r * float(w4[1])))
			return
		"ridge":   # язык огня
			poly = PackedVector2Array([p + Vector2(0.1, -1.4) * r, p + Vector2(0.85, 0.1) * r, p + Vector2(0.45, 1.0) * r, p + Vector2(-0.45, 1.0) * r, p + Vector2(-0.85, 0.2) * r, p + Vector2(-0.35, -0.35) * r])
		"altar":
			poly = PackedVector2Array([p + Vector2(0, -r * 1.1), p + Vector2(r * 0.7, 0), p + Vector2(0, r * 1.1), p + Vector2(-r * 0.7, 0)])
		"stairs":   # стрелка вниз
			poly = PackedVector2Array([p + Vector2(-r, -r * 0.6), p + Vector2(r, -r * 0.6), p + Vector2(0, r)])
		"vein":   # самородок
			poly = PackedVector2Array([p + Vector2(-r * 0.5, -r), p + Vector2(r * 0.6, -r * 0.9), p + Vector2(r * 1.1, 0), p + Vector2(r * 0.4, r), p + Vector2(-r * 0.7, r * 0.8), p + Vector2(-r * 1.1, -r * 0.1)])
		"cave", "coal_mine", "grot":   # тёмный вход-арка
			overlay.draw_circle(p, r * 1.15, ol)
			overlay.draw_circle(p, r * 0.95, col)
			overlay.draw_rect(Rect2(p + Vector2(-r * 0.45, -r * 0.2), Vector2(r * 0.9, r * 0.8)), Color(0.08, 0.04, 0.1))
			overlay.draw_circle(p + Vector2(0, -r * 0.2), r * 0.45, Color(0.08, 0.04, 0.1))
			return
		"tower":
			poly = PackedVector2Array([p + Vector2(0, -r * 1.3), p + Vector2(r, r), p + Vector2(-r, r)])
		"captured", "freed":   # вышка с глазом
			for q3: Vector2 in [Vector2(-0.7, 1.1), Vector2(0.7, 1.1)]:
				overlay.draw_line(p + Vector2(0, -r * 0.4), p + q3 * r, ol, maxf(3.0, r * 0.6))
				overlay.draw_line(p + Vector2(0, -r * 0.4), p + q3 * r, col, maxf(1.5, r * 0.28))
			overlay.draw_circle(p + Vector2(0, -r * 0.6), r * 0.75, ol)
			overlay.draw_circle(p + Vector2(0, -r * 0.6), r * 0.55, col)
			if kind == "captured":
				overlay.draw_circle(p + Vector2(0, -r * 0.6), r * 0.22, ol)
			return
		"oil", "lake":   # капля; у грязной внутри черно
			for w3: Array in [[ol, 1.3], [col, 1.0]]:
				var r4 := r * float(w3[1])
				overlay.draw_circle(p + Vector2(0, r * 0.3), r4 * 0.78, w3[0])
				overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(0, r * 0.3 - r4 * 1.6), p + Vector2(r4 * 0.68, r * 0.3 - r4 * 0.36), p + Vector2(-r4 * 0.68, r * 0.3 - r4 * 0.36)]), w3[0])
			if k == "oil":
				overlay.draw_circle(p + Vector2(0, r * 0.35), r * 0.5, Color(0.05, 0.04, 0.05))
			return
		"find":   # вопрос
			overlay.draw_circle(p, r * 1.1, ol)
			var fnt := ThemeDB.fallback_font
			var fs := int(maxf(9.0, r * 2.2))
			overlay.draw_string(fnt, p + Vector2(-fnt.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5, float(fs) * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			return
		"f_stones":   # три камня
			for q3: Vector3 in [Vector3(-0.8, 0.3, 1.0), Vector3(0.0, -0.4, 1.5), Vector3(0.8, 0.3, 1.0)]:
				var bx := Rect2(p + Vector2(q3.x - 0.28, q3.y - q3.z * 0.6) * r, Vector2(0.56, q3.z * 1.2) * r)
				overlay.draw_rect(bx.grow(maxf(1.0, r * 0.2)), ol)
				overlay.draw_rect(bx, col)
			return
		"f_song", "f_twins", "f_beasts", "f_head":   # загадки — камень с огоньком внутри
			for w5: Array in [[ol, 1.25], [col, 1.0]]:
				var r5 := r * float(w5[1])
				overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-r5 * 0.8, r5), p + Vector2(-r5 * 0.7, -r5 * 0.5), p + Vector2(0, -r5 * 1.2), p + Vector2(r5 * 0.7, -r5 * 0.5), p + Vector2(r5 * 0.8, r5)]), w5[0])
			overlay.draw_circle(p + Vector2(0, -r * 0.1), r * 0.32, ol)
			return
		"f_sleeper":   # валун
			poly = PackedVector2Array([p + Vector2(-r * 1.1, r * 0.7), p + Vector2(-r * 0.8, -r * 0.3), p + Vector2(-r * 0.1, -r * 0.8), p + Vector2(r * 0.7, -r * 0.4), p + Vector2(r * 1.1, r * 0.7)])
		"f_camp", "tent":   # палатка
			poly = PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 1.1, r * 0.8), p + Vector2(-r * 1.1, r * 0.8)])
		"shrine", "f_star":   # звёздочка
			for a in 10:
				var ang := float(a) / 10.0 * TAU - PI * 0.5
				poly.append(p + Vector2(cos(ang), sin(ang)) * r * (1.15 if a % 2 == 0 else 0.5))
		"boss":   # череп-круг с глазами
			overlay.draw_circle(p, r * 1.25, ol)
			overlay.draw_circle(p, r * 1.05, col)
			overlay.draw_circle(p + Vector2(-r * 0.38, -r * 0.1), r * 0.25, Color(0, 0, 0))
			overlay.draw_circle(p + Vector2(r * 0.38, -r * 0.1), r * 0.25, Color(0, 0, 0))
			return
		"wtower":
			overlay.draw_circle(p, r * 1.6, ol)
			overlay.draw_circle(p, r * 1.4, col)
			overlay.draw_circle(p, r * 0.6, Color(0.1, 0.0, 0.15))
			return
		"home":   # домик
			poly = PackedVector2Array([p + Vector2(0, -r * 1.3), p + Vector2(r * 1.2, -r * 0.2), p + Vector2(r * 0.8, -r * 0.2), p + Vector2(r * 0.8, r), p + Vector2(-r * 0.8, r), p + Vector2(-r * 0.8, -r * 0.2), p + Vector2(-r * 1.2, -r * 0.2)])
		"ruin":   # обломок: квадрат с выщербиной
			poly = PackedVector2Array([p + Vector2(-r, -r * 0.4), p + Vector2(-r * 0.2, -r), p + Vector2(r, -r * 0.6), p + Vector2(r, r), p + Vector2(-r, r)])
		_:
			overlay.draw_circle(p, r * 0.8, ol)
			overlay.draw_circle(p, r * 0.6, col)
			return
	# обводка контура: тот же многоугольник чуть больше
	var c0 := Vector2.ZERO
	for q in poly:
		c0 += q
	c0 /= float(poly.size())
	var big := PackedVector2Array()
	for q in poly:
		big.append(c0 + (q - c0) * 1.0 + (q - c0).normalized() * maxf(1.2, r * 0.3))
	overlay.draw_colored_polygon(big, ol)
	overlay.draw_colored_polygon(poly, col)
	if k == "home":   # дверь
		overlay.draw_rect(Rect2(p + Vector2(-r * 0.25, r * 0.2), Vector2(r * 0.5, r * 0.8)), ol)
	elif k == "tent":   # вход
		overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 0.1), p + Vector2(r * 0.4, r * 0.8), p + Vector2(-r * 0.4, r * 0.8)]), ol)

func _map_mark_name(mk: Dictionary) -> String:
	match String(mk["kind"]):
		"my_things":
			return "Твои вещи"
		"village":
			var vi := int(mk["village"])
			return String((surf_villages[vi] as Dictionary).get("name", "")) if vi < surf_villages.size() else ""
		"cave":
			for cv: Dictionary in surf_caves:
				if cv["cell"] == mk["cell"] and cv.has("it"):
					var lc: Dictionary = (cv["it"] as Dictionary).get("loc", {})
					return "%s · ур. %d" % [String(lc.get("name", "Пещера")), _land_level(mk["cell"])]
		"shelter":
			return _dlv_village(int(mk["vi"]))
		"castle", "keep":
			return String(call("_castle_name", mk["castle"]))
		"home":
			return "Твой дом"
		"angel":
			return Angel.def().title
		"cliff":
			return (call("_clfd") as CliffDef).title
		"ravine":
			return (call("_ravd") as RavineDef).title
		"chapel":
			return (call("_chpd") as ChapelDef).title
		"great_tree":
			return (call("_gt_def") as GreatTreeDef).title
		"night_root", "dead_tower":
			return (call("_nrd") as NightRootDef).map_title
		"bloom_land":
			return (call("_nrd") as NightRootDef).map_bloom_title
		"coal_mine":
			return (call("_mined") as CoalMineDef).title
		"vein":
			return (mk["vein"] as VeinDef).title
		"grot":
			return (call("_mng") as MiningDef).grot_title
		"mill":
			return _mill_def().title
		"moto_shed":
			return "Старый сарай"
		"moto_part":
			return _tr_part_name(int(mk["part"]))
		"wonder":
			return _wd_def(String(mk["wonder"])).title
		"boss":
			return "Босс · ур. %d" % _land_level(mk["cell"])
		"find":
			return ((mk["find"] as Dictionary)["def"] as FindDef).title if _find_known(mk["find"]) else ""
		"wtower":
			return _final_loc().title if _final_loc() != null else ""
		"birds":
			return _wdef().name_birds
		"glade", "lair":
			var gd: Dictionary = mk["glade"]
			var note := String(call("_glade_note", gd))
			return _lair_name(gd) + (note if note != "" else " · ур. %d" % int(gd["lvl"]))
		"oil":
			var ol: Dictionary = mk["oil"]
			return (ol["def"] as OilLakeDef).clean_title if bool(ol["done"]) else (ol["def"] as OilLakeDef).title
		"captured":
			var cp: Dictionary = mk["captured"]
			return (cp["def"] as CapturedDef).free_title if bool(cp["done"]) else (cp["def"] as CapturedDef).title + call("_cap_map_note", cp)
	return ""

# мелкое место на открытой целиком карте — точка своего цвета
func _map_dot(p: Vector2, kind: String, done: bool) -> void:
	var k := String(MAP_ALIAS.get(kind, kind))
	var col: Color = (MAP_ICONS[k][1] as Color) if MAP_ICONS.has(k) else Color.WHITE
	var r := maxf(1.8, _map_ic_big() * 0.32)
	overlay.draw_circle(p, r + 1.2, Color(0, 0, 0, 0.5), true, -1.0, true)
	overlay.draw_circle(p, r, Color(col, 0.45 if done else 0.9), true, -1.0, true)

# главные места и их подписи: подпись, которая легла бы на другую, не рисуется (имя — под мышью)
func _map_tops(tops: Array[Array], clip: Rect2) -> void:
	for t: Array in tops:
		_map_icon(t[0], t[1], t[2], t[3])
	var busy: Array[Rect2] = []
	for t: Array in tops:
		if String(t[4]) == "":
			continue
		var r := _map_word(t[0], float(t[2]), String(t[4]), clip)
		if not busy.any(func(b: Rect2) -> bool: return b.intersects(r)):
			busy.append(r)
			_txt(r.position, String(t[4]), CFG.map_label_size, Color(1, 1, 1, 0.95))

# свой дом и палатка, если стоят: поверх остальных мест, крупнее их и не прячутся под туманом.
# На мини-карте далёкая палатка и ближайший из далёких домов стоят у края, в той стороне, куда до них идти
func _map_own(origin: Vector2, cell_px: float, clip: Rect2) -> void:
	var mid := clip.get_center()
	var lim := INF if big_map else clip.size.x * 0.5 - CFG.map_icon_mini * CFG.map_own_size
	var own: Array[Array] = []   # [вид, где на карте]
	var far := Vector2.INF       # ближайший дом за краем мини-карты
	for b: Dictionary in _dom_all:
		var box: Rect2 = b["rects"][0]
		for q: Rect2 in b["rects"]:
			box = box.merge(q)
		var p := origin + box.get_center() / CELL * cell_px
		if p.distance_to(mid) <= lim:
			own.append(["home", p])
		elif p.distance_squared_to(mid) < far.distance_squared_to(mid):
			far = p
	if far.is_finite():
		own.append(["home", far])
	if not tent_at.is_empty() and is_instance_valid(tent_node):
		own.append(["tent", origin + Vector2(float(tent_at[0]), float(tent_at[2])) / CELL * cell_px])
	var r := (_map_ic_big() if big_map else CFG.map_icon_mini) * CFG.map_own_size
	for o: Array in own:
		var p: Vector2 = o[1]
		if big_map and not clip.has_point(p):
			continue
		var edge := p.distance_to(mid) > lim
		if edge:
			p = mid + (p - mid).limit_length(lim)
		_map_icon(p, o[0], r * (0.75 if edge else 1.0))
		if big_map:
			_map_spots.append([p, o[0], ""])
		_icons_seen[o[0]] = true

# где встанет подпись места: справа от значка, а у правого края — слева
func _map_word(p: Vector2, r: float, t: String, clip: Rect2) -> Rect2:
	t = tr(t)
	var sz := ThemeDB.fallback_font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, CFG.map_label_size)
	var x := p.x + r * 1.6
	if x + sz.x > clip.end.x:
		x = p.x - r * 1.6 - sz.x
	return Rect2(Vector2(x, p.y - sz.y * 0.55), sz)

# цель на карте (кольцо истории, груз): под мышью — что там делать, а стоит на месте с именем — и его имя
func _map_spot_goal(p: Vector2, what: String) -> void:
	for i in range(_map_spots.size() - 1, -1, -1):
		var sp := _map_spots[i]
		if p.distance_to(sp[0]) < 8.0 and String(sp[2]) != "":
			what += "  ·  " + String(sp[2])
			_map_spots.remove_at(i)   # иначе спорили бы, чья подпись
			break
	_map_spots.append([p, "goal", what])

# имя места под мышью
var _map_spots: Array[Array] = []   # [где на экране, вид, имя] — всё, что нарисовано на большой карте
func _map_hover() -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		return
	var at := overlay.get_local_mouse_position()
	var best := 14.0
	var it: Array = []
	for sp: Array in _map_spots:
		var d := at.distance_to(sp[0])
		if d < best:
			best = d
			it = sp
	if it.is_empty():
		return
	var k := String(MAP_ALIAS.get(it[1], it[1]))
	var kn := String(MAP_ICONS[k][0]) if MAP_ICONS.has(k) else ""
	var t := String(it[2])
	if t == "":
		t = kn
	elif kn != "" and not t.begins_with(kn):
		t += "  ·  " + kn
	if t == "":
		return
	t = tr(t)
	var px := CFG.map_label_size + 2
	var sz := ThemeDB.fallback_font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var o := Vector2(clampf((it[0] as Vector2).x - sz.x * 0.5, 12.0, overlay.size.x - sz.x - 12.0), (it[0] as Vector2).y - sz.y - 16.0)
	overlay.draw_rect(Rect2(o - Vector2(8, 3), sz + Vector2(16, 6)), Color(0, 0, 0, 0.8))
	overlay.draw_string(ThemeDB.fallback_font, o + Vector2(0, ThemeDB.fallback_font.get_ascent(px)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)

# легенда большой карты: только то, что на ней уже встречалось
func _map_legend(s: Vector2) -> void:
	var rows: Array = []
	for k: String in MAP_ICONS:
		if _icons_seen.has(k):
			rows.append(k)
	for k: String in MAP_ALIAS:
		if _icons_seen.has(k) and not rows.has(MAP_ALIAS[k]):
			rows.append(MAP_ALIAS[k])
	if rows.is_empty():
		return
	var mr: Rect2 = _map_bg[0] if _map_bg.size() > 0 and _map_bg[0] is Rect2 else Rect2(Vector2.ZERO, s)
	var x := mr.end.x + 28.0
	if x + 240.0 > s.x:
		x = s.x - 250.0
	var y := mr.position.y + 10.0
	overlay.draw_rect(Rect2(Vector2(x - 12.0, y - 12.0), Vector2(240, float(rows.size()) * maxf(22.0, CFG.map_label_size + 8.0) + 16.0)), Color(0, 0, 0, 0.45))
	for k: String in rows:
		_map_icon(Vector2(x, y + 10.0), k, CFG.map_icon_big * 0.8)
		_txt(Vector2(x + 18.0, y), String(MAP_ICONS[k][0]), CFG.map_label_size - 1, Color(1, 1, 1, 0.9))
		y += maxf(22.0, CFG.map_label_size + 8.0)

func _set_menu(labels: Array, ids: Array) -> void:
	menu.clear()
	menu_ids.clear()
	for l in labels:
		menu.append(str(l))
	for i in ids:
		menu_ids.append(str(i))

func _txt(p: Vector2, s: String, sz: int = 18, col: Color = Color.WHITE, w: float = -1.0, al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := ThemeDB.fallback_font
	s = tr(s)
	if UiLook.mode("hud") != UiLook.OLD:
		overlay.draw_multiline_string_outline(f, p + Vector2(0, float(sz)), s, al, w, sz, -1, 5, UiLook.def().air_shadow)
	else:
		overlay.draw_multiline_string(f, p + Vector2(1.5, float(sz) + 1.5), s, al, w, sz, -1, Color(0, 0, 0, 0.85))
	overlay.draw_multiline_string(f, p + Vector2(0, float(sz)), s, al, w, sz, -1, col)
