extends "res://scripts/dungeon/13j_steps.gd"
# ГЛУБИНЫ · подземелье · главный скрипт сцены: ввод и игровой цикл
# Цепочка файлов: 01_data → 02_api → … → 13_hud → 13b_voxel_sprites → 13b2_news → 13c_menu → 13d_wheel → 13e_guide → 13f_strike_fx → 13g_damage_numbers → 13g_juicy → 13h_tracks → 13i_traits → 13j_steps → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── ЭКРАНЫ И МЕНЮ ─────────────────────────

# окна интерфейса — сцены из scenes/ui (лежат в dungeon.tscn → Menus)

func _connect_ui() -> void:
	pause_ui.resumed.connect(func() -> void:
		_apply_settings()
		_set_scr("play"))
	pause_ui.inventory_requested.connect(func() -> void: _open_inv(false))
	pause_ui.leave_requested.connect(func() -> void:
		_pause_end()
		scr = "play"
		_end_run(false))
	pause_ui.save_requested.connect(func() -> void: pause_ui.saved(_save_now()))
	pause_ui.menu_requested.connect(func() -> void:
		_hero_save()
		_leave_to(Game.SCENE_MENU))
	end_ui.hub_requested.connect(func() -> void: _leave_to(Game.SCENE_HUB))
	end_ui.restart_requested.connect(func() -> void: Game.start_run(loc, cls))
	end_ui.menu_requested.connect(func() -> void: _leave_to(Game.SCENE_MENU))
	end_ui.editor_requested.connect(func() -> void: _leave_to(String(loc.get("return", Game.SCENE_HUB))))

func _set_scr(s: String) -> void:
	const WIN := ["inv", "shop", "quests", "pause", "prog", "talk", "lab", "craft", "album", "cargo", "notes", "hchest", "frname"]
	if s != scr:
		if WIN.has(s) and not WIN.has(scr):
			Audio.play("ui_open")
		elif s == "play" and WIN.has(scr):
			Audio.play("ui_close")
	if s != "pause":
		_pause_end()
	scr = s
	inv_root.visible = s == "inv" or s == "shop"
	if not inv_root.visible and held_icon != null:
		held_icon.visible = false
	var dim := inv_root.get_node_or_null("Dim") as Control
	if dim != null:
		dim.visible = not (s == "inv" and CFG.inv_live)   # без паузы мир не затемняем
	pause_ui.visible = s == "pause"
	if s != "prog" and get("prog_ui") != null and (get("prog_ui") as Control).visible:
		(get("prog_ui") as Control).hide()
	if s != "quests" and get("quest_ui") != null and (get("quest_ui") as Control).visible:
		(get("quest_ui") as Control).hide()
	if s != "album" and album_ui != null:
		album_ui.hide()
	if s != "cargo" and cargo_ui != null:
		cargo_ui.hide()
	if s != "notes" and notes_ui != null:
		notes_ui.hide()
	if s != "craft" and craft_ui != null and craft_ui.visible:
		craft_ui.hide()
	if s != "frname" and _fh_name_ui != null:
		_fh_name_ui.hide()
	if s != "hchest" and hchest_ui != null:
		hchest_ui.hide()
	end_ui.visible = s == "end"
	hud_ui.visible = s == "play" or s == "pause" or s == "inv" or s == "shop" or s == "quests" or s == "prog" or s == "lab" or s == "craft" or s == "album" or s == "cargo" or s == "notes" or s == "hchest" or s == "frname"
	call("_lab_shown", s == "lab")
	if s != "play":
		hud_ui.set_banner("", 0.0)   # надпись этажа не просвечивает сквозь окна
	Input.mouse_mode = _mouse_play_mode() if s == "play" and not Game.menu_bg else Input.MOUSE_MODE_VISIBLE
	_menu_sync()
	if _skill_bar != null:
		_skill_bar.queue_redraw()   # под окнами значков умений нет

# переход в другую сцену (таверна, главное меню)
func _leave_to(scene_path: String) -> void:
	if try_biome != null:
		sv["gold"] = _try_was["gold"]   # на пробе биома ничего не нажито
	_save()
	Game.go(scene_path)

# Пауза останавливает всё: врагов, героя, частицы, физику, таймеры и ветер в шейдерах (им нужен time_scale 0).
# Включается после первого кадра с открытым меню, когда интерфейс уже перестроился под паузу (_process).
# Окно паузы работает само (process_mode «Always» в pause_menu.tscn), Esc ловит pause_menu.gd.
func _pause_begin() -> void:
	get_tree().paused = true
	Engine.time_scale = 0.0
	Gfx.hold(get_tree().root, _pause_busy)

func _pause_end() -> void:
	if not get_tree().paused:
		return
	Gfx.release()
	get_tree().paused = false
	Engine.time_scale = float(call("_time_base"))

# окно «Настройки» на паузе: земля перестраивается сразу
func _pause_busy(delta: float) -> bool:
	_surf_stream(delta)
	return _surf_busy()

func _go_pause() -> void:
	_set_scr("pause")
	var lv := pause_ui.get_node_or_null("%Leave") as Button
	if lv != null:
		lv.visible = not world_on   # в мире уйти можно кнопкой «Главное меню»: она тоже сохраняет героя
	# в пещере надмира — «Выйти наружу»: к входу, из которого спустилась (пройденной пещера не считается)
	var vb := lv.get_parent() if lv != null else null
	if vb != null:
		var ob := vb.get_node_or_null("OutBtn") as Button
		if ob == null:
			ob = Button.new()
			ob.name = "OutBtn"
			ob.text = "Выйти наружу"
			if lv.custom_minimum_size != Vector2.ZERO:
				ob.custom_minimum_size = lv.custom_minimum_size
			vb.add_child(ob)
			vb.move_child(ob, 1)
			ob.pressed.connect(func() -> void:
				pause_ui.hide()
				_pause_end()
				call("_exit_flash"))
		ob.visible = world_on and not surface
	pause_ui.can_save(world_on and CFG.save_button)
	# этаж — только там, где их несколько: в открытом мире этажей нет
	var fl := " · этаж %d/%d" % [run_floor, last_floor] if not surface and last_floor > 1 else ""
	var at := String((Game.sv.get("world", {}) as Dictionary).get("name", "")) if world_on else ""   # герой и его мир
	pause_ui.open(_hero_title() + (" · " + at if at != "" else "") + fl)

func _menu_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev as InputEventKey).physical_keycode == KEY_ESCAPE:
		if scr == "end":
			_leave_to(String(loc.get("return", Game.SCENE_HUB)))

# ───────────────────────── ВВОД ─────────────────────────

func _input(event: InputEvent) -> void:
	var pk := event as InputEventKey
	if _perf_on and _perf_last != "" and pk != null and pk.pressed and pk.keycode == KEY_C and pk.is_command_or_control_pressed():
		DisplayServer.clipboard_set(_perf_last)
		_say("Замер скопирован", 1.5)
		get_viewport().set_input_as_handled()
		return
	if Game.menu_bg:
		return
	if _wheel_input(event):
		get_viewport().set_input_as_handled()   # колесо действий (13d_wheel.gd)
		return
	if _dom_input(event):
		get_viewport().set_input_as_handled()   # ставят дом или мебель (12x_home.gd)
		return
	# окна без паузы (inv_live): камера стоит. С галочкой inv_mouse_look мышь крутит её и над окнами, кроме перетаскивания окна
	if event is InputEventMouseMotion and scr == "inv" and CFG.inv_live and CFG.inv_mouse_look and _win_drag_off.x < 0.0:
		_mouse_look((event as InputEventMouseMotion).relative)
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: Key = (event as InputEventKey).physical_keycode
	if scr == "frname":   # имя новому другу (12n2e_friends_hp.gd): буквы — полю ввода
		if k == KEY_ESCAPE:
			_fh_named("")
			get_viewport().set_input_as_handled()
		return
	if _menu_key(k):
		get_viewport().set_input_as_handled()
		return
	if scr == "cargo" or scr == "notes":
		return
	if scr == "hchest":   # сундук в своём доме (12x_home.gd)
		if k == KEY_ESCAPE or k == KEY_E:
			_dom_chest_close()
			get_viewport().set_input_as_handled()
		return
	if scr == "quests":
		if k == KEY_ESCAPE or k == KEY_J or k == KEY_E:
			_close_quests()
			get_viewport().set_input_as_handled()
		return
	if scr == "craft":
		if k == KEY_ESCAPE or k == KEY_E:
			if k != KEY_ESCAPE or not craft_ui.back():
				_craft_close()
			get_viewport().set_input_as_handled()
		return
	if scr == "talk":
		var tu: Control = get("talk_ui")
		if k == KEY_ESCAPE:
			if tu != null and (tu.get_node("%CardCenter") as Control).visible:
				call("_talk_step", "ask")
			else:
				call("_talk_close")
			get_viewport().set_input_as_handled()
		elif (k == KEY_E or k == KEY_SPACE or k == KEY_ENTER) and tu != null and not (tu.get_node("%CardCenter") as Control).visible:
			# варианты ответа: Enter/пробел нажимают выбранную кнопку сами (фокус); E — дальше по тексту
			if k == KEY_E or tu.call("typing") or (tu.get_node("%Choices") as Control).get_child_count() == 0:
				tu.call("advance")
				get_viewport().set_input_as_handled()
		return
	if call("_lab_key", k):
		get_viewport().set_input_as_handled()
		return
	if scr == "prog":
		if k == KEY_ESCAPE or k == KEY_K:
			_close_prog()
			get_viewport().set_input_as_handled()
		return
	if scr == "album":
		# пока пишут имя, буквы — ему
		if k == KEY_ESCAPE or (k == _key_code(_crd().key_album) and not get_viewport().gui_get_focus_owner() is LineEdit):
			if k != KEY_ESCAPE or not album_ui.call("back"):
				_close_album()
			get_viewport().set_input_as_handled()
		return
	if scr == "tavern":
		if k == KEY_ESCAPE or k == KEY_E:
			_close_tavern()
			get_viewport().set_input_as_handled()
		return
	if scr == "inv" or scr == "shop":
		if k == KEY_TAB or k == KEY_I or k == KEY_ESCAPE or (k == KEY_E and scr == "shop"):
			_close_inv()
			get_viewport().set_input_as_handled()
		elif _hot_key(k) >= 0:
			hot_sel = _hot_key(k)
			_recalc()
			_refresh_inv()
			get_viewport().set_input_as_handled()
		return
	if scr != "play":
		return
	if k == KEY_TAB or k == KEY_I:
		_open_inv(false)
		get_viewport().set_input_as_handled()
	elif k == KEY_J and _quests_on():
		_open_quests(1, false)   # журнал: взятые задания
		get_viewport().set_input_as_handled()
	elif k == KEY_Y and hud_ui.has_method("toggle_log_full"):
		# весь лог: мышь отпускается, чтобы листать колесом над сообщениями; Y ещё раз — закрыть
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if hud_ui.toggle_log_full() else _mouse_play_mode()
		get_viewport().set_input_as_handled()
	elif k == KEY_K and call("_pd").enabled and (_lv_on() or _skills_on()):
		_open_prog()
		get_viewport().set_input_as_handled()
	elif _skill_key(k) != "" and _skill_use(_skill_key(k)):
		get_viewport().set_input_as_handled()   # умение выучено — клавиша его (иначе — как раньше: Q бросить, R перезапуск)
	elif _cr_key(k):
		get_viewport().set_input_as_handled()   # угощение и альбом существ
	elif k == KEY_ESCAPE:
		_go_pause()
		get_viewport().set_input_as_handled()
	elif k == KEY_Q:
		_drop_held(Input.is_physical_key_pressed(KEY_CTRL))
	elif k == KEY_H:
		_quick_heal()
	elif _phys().enabled and _phys().throw_on and k == _key_code(_phys().key_throw):
		get_viewport().set_input_as_handled()   # бросок оружия: клавишу держат, её читает _aim_tick (11a_aim.gd)
	elif k == KEY_R and CFG.r_restart:
		_build_floor()   # тот же этаж заново, новая раскладка (герой и вещи те же)
		_say("Этаж перезапущен", 1.2)
	elif k == KEY_F10 and tp_on:
		# замереть в замахе, чтобы поправить хват оружия (config/weapon_grips): замах → середина → конец → выкл
		var steps := [0.9, 0.5, 0.15, -1.0]
		var i := steps.find(pose_hold)
		pose_hold = steps[(i + 1) % steps.size()]
		_say("Поза удара: %s" % ("выкл" if pose_hold < 0.0 else ["замах", "середина", "конец"][(i + 1) % 3]), 1.2)
	elif k == KEY_F7 and surface:
		# перемотка суток на 3 часа — проверять рассвет/день/закат/ночь из config/day_cycle.tres
		day_time = fmod(day_time + 0.125, 1.0)
		var hh := int(day_time * 24.0)
		_log("Время: %02d:00 — %s" % [hh, _phase_name()], Color(0.8, 0.85, 1.0))
	elif k == KEY_F6 and CFG.test_on and world_on:
		call("_test_jump")
	elif k == KEY_F8 and surface:
		time_frozen = not time_frozen
		_log("Время %s — %02d:%02d" % ["остановлено" if time_frozen else "идёт", int(day_time * 24.0), int(fmod(day_time * 1440.0, 60.0))], Color(0.8, 0.85, 1.0))
	elif k == _key_code(CFG.key_hide_ui):
		ui_hidden = not ui_hidden
		get_viewport().set_input_as_handled()
	elif k == KEY_F3 and Input.is_key_pressed(KEY_SHIFT):
		GPU_PROBE.start(self)
	elif k == KEY_F3:
		_perf_toggle()
	elif k == KEY_F9 and surface:
		_surf_hot(0.0, true)   # надмир заново по world.tres (только из редактора)
	elif k == KEY_F4:
		_ro_toggle()
	elif k == KEY_F5:
		if ro_on:
			_ro_toggle()
		tp_on = not tp_on
		tp_dist = 0.0
		_orbit_reset()
	elif (k == KEY_L or k == KEY_F) and driving:
		_car_key(k)   # фары; перевернулась — на колёса
	elif k == KEY_F and _rope_key_take():
		pass   # верёвка рядом — снова в рюкзаке
	elif CFG.kick_on and k == _key_code(CFG.key_kick):
		if _ro_on():
			player.rotation.y = _face_yaw()   # пинок — к курсору
		_kick()
	elif k == KEY_ALT:
		_dodge(_wish_dir())
	elif k == KEY_Z:
		_lock_key()
	elif (k == KEY_W or k == KEY_A or k == KEY_S or k == KEY_D) and CFG.dodge_doubletap and not event.is_echo():
		var now := Time.get_ticks_msec()
		if now - int(_tap_t.get(k, -9999)) < 260:
			_tap_t[k] = -9999
			_dodge(_wish_dir())
		else:
			_tap_t[k] = now
	elif k == _key_code(CFG.key_sit) and CFG.sit_enabled:
		_sit_toggle()
	elif k == _key_code(_dlv().key_next):
		_cargo_next()
	elif k == _key_code(_dlv().key_drop):
		_cargo_put()
	elif k == _key_code(CFG.key_sneak) and CFG.sneak_on and CFG.sneak_toggle and not event.is_echo():
		_sneak_tog = not _sneak_tog
	elif k == KEY_SPACE:
		jump_buf = 0.18
	elif k == KEY_G:
		_throw_bomb()
	elif k == _key_code(_glow_def().key) and _glow_def().enabled:
		_glow_throw()
	elif k == _key_code(CFG.key_torch) and world_on:
		_place_light("torch")
	elif k == _key_code(CFG.key_fire) and world_on:
		_fire_key()
	elif k == _key_code(CFG.key_tent) and world_on:
		_tent_key()
	elif k == _key_code(_cleaner().key) and _cleaner().enabled and world_on:
		_cleaner_toggle()
	elif _hot_key(k) >= 0:
		# цифра только берёт предмет в руку; пьёт, бросает и бьёт левая кнопка
		hot_sel = _hot_key(k)
		_recalc()

# Q — выбросить предмет из руки (один из стопки; Ctrl+Q — всю стопку). Жезл не выбрасывается
func _drop_held(all: bool) -> void:
	var it: Dictionary = inv[hot_sel]
	if it.is_empty():
		return
	if it.has("keep"):
		_say("Это не выбросить", 1.0)
		return
	var out := it.duplicate(true)
	if it.has("count") and int(it["count"]) > 1 and not all:
		out["count"] = 1
		it["count"] = int(it["count"]) - 1
	else:
		inv[hot_sel] = {}
	_drop_item(player.global_position + _look_flat() * 0.8 + Vector3(0, 0.6, 0), out, true)
	_recalc()

func _quick_heal() -> void:
	for it: Dictionary in inv:
		if not it.is_empty() and String(it["slot"]) == "heal":
			_drink(it)
			return
	if not _berry_heal():
		_say("Нет ни зелий, ни ягод" if _gar().berries else "Нет зелий лечения", 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if Game.menu_bg:
		return
	if scr != "play" and scr != "inv" and scr != "shop":
		_menu_input(event)
		return
	if scr != "play":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: Key = (event as InputEventKey).physical_keycode
		if k == KEY_E:
			if driving and cur_interact.is_empty():
				_car_toggle()
			elif riding and cur_interact.is_empty():
				_mount_toggle()   # слезть с птицы
			else:
				_interact()
		elif k == KEY_M:
			big_map = not big_map
			Input.mouse_mode = _mouse_play_mode()   # на большой карте — курсор: точки пути (12g)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_look((event as InputEventMouseMotion).relative)
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if _map_click(mb):
			return
		if not _mouse_game() and not _map_cursor():
			# открыт весь лог: колесо и клики над ним — ему; клик мимо — закрыть лог и вернуть мышь игре
			if scr == "play" and hud_ui.has_method("log_full_open") and hud_ui.log_full_open():
				var lf := hud_ui.get_node_or_null("LogFull") as Control
				if lf != null and lf.get_global_rect().has_point(mb.position):
					return
				hud_ui.toggle_log_full()
			Input.mouse_mode = _mouse_play_mode()
			return
		if _ro_on() and _ro_mouse(mb):
			return
		_tap_note(mb)
		if mb.button_index == MOUSE_BUTTON_MIDDLE and scr == "play":
			_lock_key()
			return
		if (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN) and big_map:
			# большая карта: колесо — приблизить / отдалить (game_config map_zoom)
			if not CFG.map_zoom:
				return
			var whole := float(maxi(MAP_W, MAP_H))
			var k := CFG.map_zoom_step if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / CFG.map_zoom_step
			var v := clampf(float(get("_map_view")) * k, float(CFG.map_zoom_min), whole)
			if v > whole * 0.92:
				v = whole   # почти весь — сразу весь мир (как раньше, по центру)
			set("_map_view", v)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			hot_sel = posmod(hot_sel + (1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), HOTBAR)
			_recalc()
		elif mb.button_index == MOUSE_BUTTON_LEFT or (mb.button_index == MOUSE_BUTTON_RIGHT and _mac_ctrl()):
			_attack()

# ───────────────────────── ГЛАВНЫЙ ЦИКЛ ─────────────────────────

func _physics_process(delta: float) -> void:
	if Game.menu_bg:
		return
	_t += delta
	_car_step(delta)
	if _live():
		_rope_tick(delta)
	dchars += delta * 55.0
	banner_t = maxf(0.0, banner_t - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 1.5)
	gold_flash = maxf(0.0, gold_flash - delta * 2.0)
	relic_flash = maxf(0.0, relic_flash - delta * 1.5)
	if not relic_card.is_empty():
		relic_card["t"] = float(relic_card["t"]) - delta
		if float(relic_card["t"]) <= 0.0:
			relic_card = {}
	for n: Dictionary in stat_notes:
		n["t"] = float(n["t"]) - delta
	while not stat_notes.is_empty() and float(stat_notes[0]["t"]) <= 0.0:
		stat_notes.pop_front()
	shake = maxf(0.0, shake - delta * 2.0)
	focus_t = maxf(0.0, focus_t - delta)
	var torch_e: float = _cv().torch if _cv_on() else 1.7
	for i in range(torch_lights.size()):
		if is_instance_valid(torch_lights[i]):
			torch_lights[i].light_energy = torch_e + sin(_ts * 9.0 + float(i) * 1.7) * 0.2 + sin(_ts * 23.0 + float(i)) * 0.1
	if world_root.get_child_count() > 0:
		_update_fx(delta)
	if not _live():
		return
	# временные эффекты зелий
	var changed := false
	for key: String in timed.keys():
		timed[key] = float(timed[key]) - delta
		if float(timed[key]) <= 0.0:
			timed.erase(key)
			changed = true
	if changed:
		_recalc()
	spirit_t = maxf(0.0, spirit_t - delta)
	if timed.has("regen"):
		player_hp = minf(max_hp, player_hp + 2.0 * delta)
	if timed.has("burn"):
		if fmod(float(timed["burn"]), 0.5) < delta:
			player_hp = maxf(1.0, player_hp - 1.0)
			hurt_flash = maxf(hurt_flash, 0.2)
	if timed.has("poison"):
		poison_tick -= delta
		if poison_tick <= 0.0:
			poison_tick = 1.0
			player_hp = maxf(1.0, player_hp - 1.5)
			hurt_flash = maxf(hurt_flash, 0.25)
	kick_cd = maxf(0.0, kick_cd - delta)
	kick_t = maxf(0.0, kick_t - delta)
	floor_time += delta
	if not surface and not compass_on and floor_time > CFG.compass_after_sec:
		compass_on = true
		_say("Чутьё подсказывает дорогу: стрелка вверху показывает путь к выходу.", 3.5)
	env.fog_density = base_fog * (4.0 if timed.has("blind") else 1.0) + (0.2 if timed.has("blind") else 0.0)
	lantern.light_energy = lantern_energy * (0.27 if timed.has("blind") else 1.0)

	var sh := _shield()
	var captured := _mouse_game()
	# камера как в Ragnarok: правая кнопка крутит камеру, поэтому щит и лук в прыжке — на F
	var rmb := (_tap_r or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) and captured and not _mac_ctrl() and not (_ro_on() and _ro_button() == MOUSE_BUTTON_RIGHT)
	var key_f := Input.is_physical_key_pressed(KEY_F)
	guard_break = maxf(0.0, guard_break - delta)
	var lmb := captured and (_tap_l or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or (_mac_ctrl() and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)))
	_tap_l = false
	_tap_r = false
	var aiming := _aim_tick(delta, lmb, rmb, key_f)   # прицел и броски (11a_aim.gd): с луком правая кнопка целится, щит — на F
	var want_block := (rmb and not aiming) or key_f
	# каждое новое нажатие — попытка парировать: и короткий тык, и F поверх уже поднятого щита
	var guard_keys := int(rmb and not aiming) + int(key_f) * 2
	if guard_keys & ~_guard_was != 0:
		_parry_press()
	_guard_was = guard_keys
	want_block = want_block and not driving and not sh.is_empty() and guard_break <= 0.0 and swing_t < 0.3 and not _bld_active()
	# лук в прыжке (как в BotW): в воздухе держишь ПКМ с луком — время замедляется, тратится выносливость
	var aim := false
	if player.is_on_floor():
		_air_spent = false
	elif air_aim and stamina <= 0.5:
		_air_spent = true   # силы кончились: до земли больше не замедляем, иначе мир дёргался бы туда-сюда
	if CFG.bow_air_slowmo and not _air_spent and (rmb or _drawing or (key_f and _ro_on())) and String(_weapon().get("type", "")) == "bow" \
			and not player.is_on_floor() and not climbing and not wall_on and not rope_on and not swimming and not riding and stamina > 0.5:
		var gnd := _surf_raw(player.global_position.x, player.global_position.z) if surface else _fh(_cell_of(player.global_position))
		aim = player.global_position.y - 0.9 - gnd > CFG.bow_air_height or air_aim
	if aim:
		want_block = false
		stamina = maxf(0.0, stamina - CFG.bow_air_cost * delta / maxf(0.05, Engine.time_scale))
	if aim != air_aim:
		air_aim = aim
		if hitstop_until == 0:
			Engine.time_scale = float(call("_time_base"))
		if _air_fx == null:
			_air_fx = ColorRect.new()
			_air_fx.color = CFG.bow_air_tint
			_air_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
			_air_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fx_layer.add_child(_air_fx)
		_air_fx.visible = aim
	if want_block and not blocking:
		block_t = 0.0
	blocking = want_block
	if blocking:
		block_t += delta
	attack_cd = maxf(0.0, attack_cd - delta * _hero_k())
	iframes = maxf(0.0, iframes - delta)
	dodge_cd_t = maxf(0.0, dodge_cd_t - delta)
	dodge_age += delta * _hero_k()
	_lock_tick(delta)
	_prog_tick(delta)
	block_vis = maxf(0.0, block_vis - delta * 4.0)

	var move_in := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if timed.has("confuse"):
		move_in = -move_in
	if driving:
		move_in = Vector2.ZERO   # W A S D — газ и руль, их читает _car_drive
	if sitting:
		# встать: шаг, прыжок, удар; иначе сидит и отдыхает
		if move_in.length() > 0.1 or jump_buf > 0.0 or swing_t > 0.0 or not player.is_on_floor() or riding:
			sitting = false
		else:
			move_in = Vector2.ZERO
			player_hp = minf(max_hp, player_hp + CFG.sit_regen * delta)
	var fwd := _look_flat()
	var right := player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var orbit := _orbit_on()
	if orbit:
		# свободная камера: «вперёд» — куда смотрит камера
		fwd = Vector3(-sin(orb_yaw), 0.0, -cos(orb_yaw))
		right = Vector3(cos(orb_yaw), 0.0, -sin(orb_yaw))
	if _ro_on():
		# ходьба по клику: шаг «вперёд» в сторону цели; WASD её отменяет
		if move_in.length() > 0.1 or sitting:
			_ro_stop_walk()
		else:
			var rw := _ro_walk(delta)
			if not _live():
				return
			if rw != Vector3.ZERO:
				fwd = rw
				right = rw.cross(Vector3.UP)
				move_in = Vector2(0, -1)
	var wish := fwd * (-move_in.y) + right * move_in.x
	if wish.length() > 1.0:
		wish = wish.normalized()
	if orbit:
		head.rotation.x = 0.0
		face_t = maxf(0.0, face_t - delta)
		if swing_t <= 0.0 and not swing_pending or aim_on or not _own_way():
			face_own = NAN
		if not is_nan(face_own):
			player.rotation.y = face_own   # бьёт туда, куда стоит (game_config hit_own_way)
		elif face_t > 0.0 or swing_t > 0.0 or (_ro_on() and (blocking or air_aim)):
			player.rotation.y = _face_yaw()   # бьёт/стреляет — смотрит туда же, куда камера (идёт боком/спиной)
		elif wish.length() > 0.1:
			player.rotation.y = lerp_angle(player.rotation.y, atan2(-wish.x, -wish.z), minf(1.0, delta * CFG.tp_turn_speed))
	var spd := MOVE_SPEED * (1.0 + speed_bonus) * (CFG.god_speed if CFG.test_on else 1.0)
	if world_on and need_rest < 25.0 and _wdef().needs_enabled:
		spd *= 1.0 - _wdef().needs_slow
	if riding:
		spd *= _wdef().mount_speed * _mount_k(0)
	var pc := _cell_of(player.global_position)
	var in_pool := _inb(pc.x, pc.y) and pool_map.size() > 0 and pool_map[_idx(pc.x, pc.y)] == 1 and player.global_position.y - 0.9 < float(liquid_lvl.get(pc, -99.0))
	var pn: String = _liq(pc)
	# глубокая вода на надмире — плывём (game_config «Плавание»): медленнее, выносливость тратится, кончилась — выносит на берег
	var lvl := float(liquid_lvl.get(pc, -99.0))
	swimming = CFG.swim_enabled and surface and in_pool and not riding and not rope_on and lvl - _fh(pc) > CFG.swim_depth \
			and player.global_position.y - 0.9 < lvl - CFG.swim_depth * 0.5
	water_run = _water_run(pc, in_pool, pn, lvl, wish)   # сапоги водомерки (12s2_wonder_powers.gd)
	if water_run:
		swimming = false
	if swimming:
		spd *= CFG.swim_speed * (1.0 + _lt_fx("swim")) * _ferry_k()   # друг перевозит (12n4d_friend_paths.gd)
	elif in_pool and not water_run and (pn == "вода" or pn == "чернила"):
		spd *= minf(1.0, 0.6 * (1.0 + _lt_fx("swim")))
	if webs.has(pc):
		spd *= 0.4
	if timed.has("slowed"):
		spd *= 0.6
	_sneak_tick(delta)
	if sneaking:
		spd *= CFG.sneak_speed
	# выдохся на бегу: пока не отдышится (game_config sprint_back), бег не включается — иначе он мигал бы каждый кадр и дёргал камеру
	if winded and stamina >= _st_cap() * CFG.sprint_back:
		winded = false
	# бег — в любую сторону; только на стене и верёвке вбок Shift не ускоряет, поэтому и силы там не тратит
	var sprinting := Input.is_physical_key_pressed(KEY_SHIFT) and not sneaking and not (wall_on and _clb_on()) and wish.length() > 0.1 and stamina > 1.0 and not blocking and not aim_on \
			and (move_in.y != 0.0 or not (wall_on or rope_on))
	if stamina <= 1.0 and Input.is_physical_key_pressed(KEY_SHIFT) and wish.length() > 0.1 and not riding:
		winded = true
	elif winded and not riding:   # птица бежит сама, ей чужая усталость не мешает
		sprinting = false
	# в воздухе бег не включить: скорость — какая была при отрыве от земли (game_config air_sprint)
	var grounded := player.is_on_floor() or swimming or water_run or climbing or wall_on or rope_on or riding
	if not grounded and not CFG.air_sprint:
		sprinting = _air_sprint and wish.length() > 0.1
	else:
		_air_sprint = sprinting
	run_now = sprinting
	if sprinting:
		spd *= SPRINT_MULT
		if swimming:
			spd *= CFG.swim_sprint / SPRINT_MULT
		if water_run:
			spd *= _water_run_k()
			stamina = maxf(0.0, stamina - _water_run_cost() * delta)
		elif not bool(S.get("feather", false)) and not riding and grounded:
			stamina = maxf(0.0, stamina - (CFG.swim_sprint_cost * _ferry_cost() if swimming else SPRINT_COST) * delta)
	elif blocking:
		spd *= float(sh["slow"])
	if aim_on:
		spd *= _phys().aim_walk
	spd *= _ask_run()   # друг подгоняет (12n4h_friend_ask.gd)
	spd *= _chg_walk()   # заряжает удар (11a3_charge.gd)
	var regen := (STAMINA_REGEN + stam_regen_bonus) * (2.0 if sitting else 1.0)
	if world_on and (need_rest < 25.0 or need_warm < 25.0 or need_cool < 25.0) and _wdef().needs_enabled:
		regen *= 1.0 - _wdef().needs_stamina
	if blocking:
		regen *= 0.35
	_flap_t = maxf(0.0, _flap_t - delta)
	if swimming:
		# плывёшь — силы тратятся (стоишь на месте — меньше), не восстанавливаются
		stamina = maxf(0.0, stamina - CFG.swim_cost * _ferry_cost() * delta * (1.0 if wish.length() > 0.1 else CFG.swim_idle))
		if stamina <= 0.0:
			_swim_drown()
	elif not sprinting and (attack_cd <= 0.0 or _tire_free()) and _flap_t <= 0.0 and not wall_on and not (rope_on and (_rope_up or not _rope_def().rest_on_rope)):   # пока птица машет крыльями или герой висит на скале — не восстанавливается
		stamina = minf(_st_cap(), stamina + regen * delta)
	var mr := (MANA_REGEN + float(S.get("mregen", 0.0)) * 3.0) * _mana_own() + (8.0 if timed.has("mana") else 0.0)
	mana = minf(max_mana, mana + mr * delta)
	var bfov := float(sv.get("fov", 78.0))
	if tp_on and CFG.tp_fov > 0.0:
		bfov = CFG.tp_fov
	if sitting and _orbit_on() and CFG.sit_cam and CFG.sit_cam_fov > 0.0:
		bfov = CFG.sit_cam_fov
	var fov_add := (6.0 if sprinting else 0.0) + (8.0 if timed.has("speed") else 0.0)   # зелье скорости — шире обзор
	if _ro_on():
		bfov = CFG.ro_fov
		fov_add = 0.0
	elif aim_k > 0.0 and not _lock_valid():
		bfov = lerpf(bfov, _phys().aim_fov, aim_k)
	cam.fov = lerpf(cam.fov, bfov + fov_add, minf(1.0, delta * (14.0 if aim_on else 6.0)))
	# лужи: лава/кислота/пустота жгут
	if in_pool and (pn == "лава" or pn == "кислота" or pn == "пустота"):
		pool_tick -= delta
		if pool_tick <= 0.0:
			pool_tick = 0.6
			last_hit_by = pn
			_hurt_player((2.0 + float(floor_level)) * (2.5 if pn == "лава" else 1.0), player.global_position - fwd, {}, false)
			if pn == "лава":
				timed["burn"] = 2.0
			if not _live():
				return
			if pool_hint_t <= 0.0:
				_say("Осторожно: %s жжётся!" % pn, 1.5)
				pool_hint_t = 12.0
	pool_hint_t = maxf(0.0, pool_hint_t - delta)

	knock = knock.move_toward(Vector3.ZERO, 14.0 * delta)
	spd *= _hero_k()   # шквал: мир медленный, герой — нет
	if swing_t > 0.0 and CFG.hero_attack_move < 1.0:
		spd *= CFG.hero_attack_move
	var hvel := wish * spd + knock
	if dodge_t > 0.0:
		# рывок уворота: быстро в начале, к концу гаснет
		var k := clampf(dodge_t / maxf(0.01, CFG.dodge_time), 0.0, 1.0)
		hvel = dodge_dir * CFG.dodge_speed * (0.35 + 0.65 * k) * _hero_k()
		dodge_t = maxf(0.0, dodge_t - delta * _hero_k())
	var _q := Time.get_ticks_usec()
	hvel = _cargo_pre(hvel, sprinting and not swimming, delta)   # груз на спине (12g)
	_move_player(hvel, move_in, delta)
	_cargo_post()
	_rope_look(delta)
	_q = _pf("движение героя", _q)
	if not _live():
		return
	var moving := wish.length() * (spd / MOVE_SPEED)
	bob += delta * 7.5 * moving
	var hb := float(_rig("head_bob", 1.0)) * (0.0 if climbing or not player.is_on_floor() else 1.0)
	if not _orbit_on():
		cam.position = Vector3(cos(bob * 0.5) * 0.025 * minf(moving, 1.5), absf(sin(bob * 0.5)) * 0.06 * minf(moving, 1.5) - CFG.sneak_cam * sneak_k,
			0.0) * hb + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.12

	if _ro_on():
		_ro_hold(delta)
	elif lmb:
		_attack()
	_bld_update(delta)
	if swing_pending and swing_t <= 1.0 - CFG.hero_hit_moment:
		swing_pending = false
		_do_melee_hit()
	swing_t = maxf(0.0, swing_t - delta * CFG.hero_swing_speed * _swing_k() * _hero_k())
	if swing_t <= 0.0:
		swing_what = ""

	_q = Time.get_ticks_usec()
	_update_flow(delta)
	_q = _pf("поток (путь врагов)", _q)
	_update_enemies(delta)
	_q = _pf("враги (ИИ)", _q)
	if not _live():
		return
	_update_projectiles(delta)
	_update_pickups(delta)
	_update_barrels(delta)
	_update_traps(delta)
	if not _live():
		return
	_update_traps2(delta)
	_update_hazards(delta)
	_update_rooms(delta)
	_update_hunts(delta)
	if not _live() or falling > 0.0:
		return
	_q = Time.get_ticks_usec()
	_update_orbs(delta)
	cur_interact = _find_interact()
	_pf("подбор / взаимодействие", _q)
	reveal_t -= delta
	if reveal_t <= 0.0:
		reveal_t = 0.15
		_reveal()
	crack_hint_t = maxf(0.0, crack_hint_t - delta)
	if crack_hint_t <= 0.0:
		for c: Vector2i in crack_nodes.keys():
			var cp := _cc(c)
			if Vector2(cp.x - player.global_position.x, cp.z - player.global_position.z).length() < 2.6:
				_say("Эта стена выглядит хрупкой... может, её получится разбить?", 2.5)
				crack_hint_t = 15.0
				break

# красться: только ногами по земле, не верхом и не на стене
func _sneak_tick(delta: float) -> void:
	var want := false
	if CFG.sneak_on:
		want = _sneak_tog if CFG.sneak_toggle else Input.is_physical_key_pressed(_key_code(CFG.key_sneak) as Key)
	sneaking = want and not driving and not riding and not swimming and not climbing and not wall_on and not rope_on and not sitting and player.is_on_floor()
	var step := delta / maxf(0.02, CFG.sneak_time)
	sneak_k = move_toward(sneak_k, 1.0 if sneaking else 0.0, step)
	# щит поднят: та же поза, что на Ctrl, но это не «красться» — скорость, шум и заметность не меняются
	var guard := blocking and not surfing and not _umbrella_open()
	var low := guard and CFG.shield_crouch and not riding and not swimming and not climbing and not wall_on and not rope_on and not sitting and player.is_on_floor()
	guard_k = move_toward(guard_k, 1.0 if guard and CFG.shield_arm else 0.0, step)
	guard_low_k = move_toward(guard_low_k, 1.0 if low else 0.0, step)

# на Маке левая кнопка вместе с Ctrl приходит как правая: крадёшься с Ctrl — она всё равно бьёт (щит — на F)
func _mac_ctrl() -> bool:
	return sneaking and OS.get_name() == "macOS" and Input.is_key_pressed(KEY_CTRL)

# куда сейчас жмут W/A/S/D (в мире), для уворота
# сесть на землю / встать (клавиша key_sit). Сидя здоровье понемногу возвращается (game_config sit_regen), выносливость — быстрее
func _sit_toggle() -> void:
	if sitting:
		sitting = false
		return
	if not player.is_on_floor() or riding or wall_on or rope_on or scr != "play":
		return
	sitting = true
	sit_idle = 0.0
	if sit_cam_k <= 0.0 or sit_mouse:
		sit_pitch0 = orb_pitch
	sit_mouse = false
	player.velocity = Vector3(0, player.velocity.y, 0)
	if not tp_on:
		_say("Сидишь, отдыхаешь (%s — встать)" % CFG.key_sit, 1.5)

func _wish_dir() -> Vector3:
	var mi := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var fwd := _look_flat()
	var right := player.global_transform.basis.x
	if _orbit_on():
		fwd = Vector3(-sin(orb_yaw), 0.0, -cos(orb_yaw))
		right = Vector3(cos(orb_yaw), 0.0, -sin(orb_yaw))
	right.y = 0.0
	var w := fwd * (-mi.y) + right.normalized() * mi.x
	return w.normalized() if w.length() > 0.1 else Vector3.ZERO

func _process(_d: float) -> void:
	if Game.menu_bg:
		if menu_ready:
			_menu_bg_tick(_d)
			call("_lab_over_tick", _d)
		return
	anim_tick = true
	if CFG.anim_fps > 0:
		_anim_acc += _d
		anim_tick = _anim_acc >= 1.0 / float(CFG.anim_fps)
		if anim_tick:
			_anim_acc = fmod(_anim_acc, 1.0 / float(CFG.anim_fps))
	if anim_tick:
		_ts = _t
		_sws = swing_t
		_bobs = bob
		_tpas = tp_anim
	_liquid_tick()
	_flurry_tick()
	_parry_tick(_d)
	_cue_frame(_d)
	_grips_tick(_d)
	if pose_hold >= 0.0:
		swing_t = pose_hold
		_sws = pose_hold
	if _need_create and surface and scr == "play":
		_open_create()
	var _q := Time.get_ticks_usec()
	if world_on and _live():
		_mount_tick(_d)
	_car_frame(_d)
	_ro_tick()
	_rope_frame()
	_lie_tick(_d)
	_tp_update(_d)
	_aim_frame(_d)
	_crown_tick(_d)
	call("_hero_portrait_tick")
	call("_test_tick")
	call("_lab_tick", _d)
	call("_pet_tick", _d)
	call("_hero_anim_tick", _d)
	call("_pv_tick", _d)
	_q = _pf("герой 3-е лицо (скелет)", _q)
	if not _orbit_on() and cam != null:
		cam.basis = Basis()   # после свободной камеры у камеры оставался поворот — от первого лица всё косило
	_world_tick(_d)
	_q = _pf("мир (чанки, день/ночь, птица)", _q)
	if air_aim and scr != "play":
		air_aim = false
		if _air_fx != null:
			_air_fx.visible = false
		if hitstop_until == 0:
			Engine.time_scale = float(call("_time_base"))
	_wheel_tick(_d)
	_end_hitstop()
	_vs_hook()
	_vs_update()
	_q = _pf("объёмные спрайты", _q)
	_mob3d_update(_d)
	_lock_outline_tick()
	_ink_tick(_d)
	_q = _pf("модели мобов (анимация)", _q)
	_audio_ctx(_d)
	if scr == "play" or scr == "pause" or scr == "lab" or (scr == "inv" and CFG.inv_live):
		_layout_hud()
		_update_hud_ui()
	if scr == "inv" and CFG.inv_live:
		_inv_live_tick(_d)
	_menu_sync()
	_news_tick(_d)
	_guide_tick(_d)
	_ui_hide_tick()
	_q = _pf("интерфейс", _q)
	_perf_tick(_d)
	if inv_root.visible and held_icon.visible:
		held_icon.position = inv_root.get_local_mouse_position() - Vector2(22, 22)
	if inv_root.visible and (not held.is_empty()) != held_icon.visible:
		IconVox.put(held_icon, _item_icon(held))
		held_icon.visible = not held.is_empty()
	_card_tick()
	if _map_cv != null:
		_map_cv.visible = false   # _draw_map включит, если карта в этом кадре рисуется
	overlay.queue_redraw()
	_relic_cv.queue_redraw()
	_map_still_tick(_d)
	if scr == "pause":
		_pause_begin()

# интерфейс спрятан для скриншота. Окна, пауза, большая карта и полный лог всё равно открываются
func _ui_hide_tick() -> void:
	var show_ui: bool = not ui_hidden or scr != "play" or big_map or (hud_ui.has_method("log_full_open") and hud_ui.log_full_open())
	hud_layer.visible = show_ui
	(hud_ui.get_parent() as CanvasLayer).visible = show_ui
	var off := 0
	if ui_hidden and CFG.hide_ui_marks:
		off |= LAYER_MARKS
	if ui_hidden and CFG.hide_ui_beams:
		off |= LAYER_BEAMS
	cam.cull_mask = (cam.cull_mask | LAYER_MARKS | LAYER_BEAMS) & ~off

# ───────────────────────── ДВИЖЕНИЕ: ГРАВИТАЦИЯ, ПРЫЖОК, СТУПЕНИ, ЛЕСТНИЦЫ, ПАДЕНИЯ ─────────────────────────

var _step_d := 0.0   # пройдено с прошлого звука шага
var _flap_snd := 0.0
var _was_water := false
var _air_sprint := false
var _step_n := 0
var _step_cd := 0.0

# ───── ФОН ГЛАВНОГО МЕНЮ: настоящий мир (сид game_config menu_seed) у стартовой точки, без героя и интерфейса ─────
var _mb_ang := 0.0
var _mb_home := Vector3.ZERO        # стартовая точка
var _mb_from := INF                 # откуда начинали облёт
var menu_ready := false             # мир за меню построен целиком
var _mb_hidden: Array[CanvasLayer] = []
var _mb_cam := {}                   # какой была камера до меню
func _menu_bg_start() -> void:
	call("_lab_drop")
	cam.h_offset = 0.0
	scr = "menu"
	_mb_hidden.clear()
	for cl: Node in find_children("*", "CanvasLayer", true, false):
		if (cl as CanvasLayer).visible:
			(cl as CanvasLayer).visible = false
			_mb_hidden.append(cl)
	_mb_cam = {"transform": cam.transform, "fov": cam.fov, "far": cam.far, "top_level": cam.top_level}
	if tp_root != null and is_instance_valid(tp_root):
		tp_root.visible = false
	player.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.set_context("menu", "")
	cam.top_level = true
	cam.far = maxf(cam.far, 1500.0)
	_mb_home = player.global_position
	_mb_from = INF
	if surface:
		day_time = fmod(CFG.menu_hour / 24.0, 1.0)
		_dn_t = 0.0
	menu_ready = true
	_menu_bg_tick(0.0)

## тот же мир становится фоном создания героя: ничего не строится заново (Game._start_create)
func menu_to_create() -> void:
	call("_lab_drop")
	menu_ready = false
	sv = Game.sv
	for cl in _mb_hidden:
		if is_instance_valid(cl):
			cl.visible = true
	_mb_hidden.clear()
	cam.top_level = bool(_mb_cam["top_level"])
	cam.transform = _mb_cam["transform"]
	cam.fov = float(_mb_cam["fov"])
	cam.far = float(_mb_cam["far"])
	_create_place()
	player.visible = true
	hero_look_d = {}
	hero_name = ""
	_hero_relook()
	day_time = _wdef().start_time
	_dn_t = 0.0
	_surf_recheck()   # фоновые куски земли при переезде выброшены: поставить их снова
	_set_scr("play")
	_open_create()

## герой готов, мир снова за кнопками меню
func create_to_menu() -> void:
	if create_ui != null:
		create_ui.queue_free()   # для следующего героя окно откроется с чистого листа
		create_ui = null
	if is_instance_valid(_create_lamp):
		_create_lamp.queue_free()
	_create_lamp = null
	tp_on = _create_tp
	_create_place()
	player.rotation.y = _create_yaw
	_orbit_reset()
	_surf_recheck()
	_menu_bg_start()

# герой — на стартовой точке (за меню его место занимает камера)
func _create_place() -> void:
	var sp := _cc(start_cell)
	player.global_position = Vector3(sp.x, _surf_raw(sp.x, sp.z) + 1.0, sp.z)
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = player.global_position.y

func _menu_bg_tick(d: float) -> void:
	# всё читается каждый кадр: эти настройки крутят в пульте прямо в меню
	if _mb_from != CFG.menu_cam_start:
		_mb_from = CFG.menu_cam_start
		_mb_ang = deg_to_rad(_mb_from)
	cam.fov = CFG.menu_cam_fov
	var mid := _mb_home + CFG.menu_cam_center
	_mb_ang += deg_to_rad(CFG.menu_cam_speed) * d
	var off := Vector3(cos(_mb_ang), 0.0, sin(_mb_ang)) * CFG.menu_cam_radius
	var p := mid + off
	var gy := _surf_raw(p.x, p.z) if surface else p.y
	p.y = maxf(gy, mid.y) + CFG.menu_cam_height
	var look := mid + Vector3(0, CFG.menu_cam_height * 0.6, 0)
	if CFG.menu_cam_outward:
		look = p + off.normalized() * 30.0 + Vector3(0, CFG.menu_cam_tilt * 0.5, 0)
	else:
		look.y += CFG.menu_cam_tilt * 0.5
	cam.global_transform = Transform3D(Basis(), p).looking_at(look, Vector3.UP)
	player.global_position = p   # подробные куски земли — вокруг камеры
	if not surface:
		return
	if not CFG.menu_time_flow:
		day_time = fmod(CFG.menu_hour / 24.0, 1.0)
	_surf_stream(d)
	_day_tick(d)
	if CFG.menu_weather:
		_weather_tick(d)
	_stars_follow()
	_sky_follow()
	_rays_tick(d)
	if is_instance_valid(clouds_root):
		var wdc := _wdef()
		if wdc.anime_clouds and wdc.cloud_layout == 0:
			clouds_root.global_position = Vector3(p.x, 0.0, p.z)
			clouds_root.rotation.y += d * wdc.cloud_speed / maxf(wdc.cloud_ring * 1.3, 1.0)
var _guard_was := 0             # какие кнопки щита были нажаты кадром раньше: 1 — правая, 2 — F
var air_aim := false            # лук в прыжке: время замедлено
var surf_v := Vector3.ZERO
var _surf_slow := 0.0

# катание на щите (как в BotW): блок щитом + прыжок — встаёшь на щит и катишься с горки.
# Отпустила блок, попала в воду, полезла на стену или остановилась — слезаешь.
func _surf_move(hv: Vector3, move_in: Vector2, on_floor: bool, water: bool, delta: float) -> Vector3:
	if board_on:   # песчаная доска (12n9b_board.gd)
		return _board_move(Vector2(move_in.x, float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))), on_floor, water, delta)
	if not CFG.shield_surf or riding or climbing or wall_on or rope_on or swimming:
		surfing = false
		return hv
	if not surfing:
		if blocking and on_floor and jump_buf > 0.0 and not water and stamina >= CFG.shield_surf_cost and not bool(_shield().get("umbrella", false)):
			surfing = true
			_surf_slow = 0.0
			var f := Vector3(hv.x, 0.0, hv.z)
			if f.length() < 0.5:
				f = _look_flat() * 0.5
			surf_v = f + f.normalized() * CFG.shield_surf_push
			stamina -= CFG.shield_surf_cost
			Audio.play("shield_surf", player.global_position)
		else:
			return hv
	if not blocking or water:
		surfing = false
		return hv
	if on_floor:
		var n := player.get_floor_normal()
		var g := Vector3.DOWN * CFG.gravity
		var acc := g - n * g.dot(n)   # скатывание вдоль склона
		surf_v += Vector3(acc.x, 0.0, acc.z) * CFG.shield_surf_slope * delta
		surf_v = surf_v.move_toward(Vector3.ZERO, CFG.shield_surf_friction * delta)
		if randf() < delta * surf_v.length() * 1.5:
			_burst(player.global_position + Vector3(0, -0.85, 0), Color(0.75, 0.7, 0.6), 2, 1.5)
	# поворот: A/D
	if absf(move_in.x) > 0.1:
		surf_v = surf_v.rotated(Vector3.UP, -move_in.x * CFG.shield_surf_steer * delta)
	if surf_v.length() > CFG.shield_surf_max:
		surf_v = surf_v.normalized() * CFG.shield_surf_max
	if surf_v.length() > 0.3:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-surf_v.x, -surf_v.z), minf(1.0, delta * 8.0))
	# остановилась на ровном — слезаем
	if on_floor and surf_v.length() < 0.8:
		_surf_slow += delta
		if _surf_slow > 0.5:
			surfing = false
	else:
		_surf_slow = 0.0
	return surf_v

var _air_fx: ColorRect = null
var _land_pos := Vector3.INF   # последнее место на суше — сюда выносит, если не хватило сил плыть

func _swim_drown() -> void:
	swimming = false
	last_hit_by = "утонула"
	iframes = 0.0
	_hurt_player(max_hp * CFG.swim_drown_damage, player.global_position, {}, false)
	if player_hp > 0.0 and _land_pos != Vector3.INF:
		player.global_position = _land_pos + Vector3(0, 0.3, 0)
		player.velocity = Vector3.ZERO
		vel_y = 0.0
		fall_peak = player.global_position.y
		stamina = MAX_STAMINA * 0.3
		_log("Не хватило сил плыть — тебя вынесло на берег", Color(0.7, 0.85, 1.0))

# из воды на берег: плывёшь в него — герой подтягивается. Без этого невысокий обрывчик держал в воде, пока не кончатся силы
var _out_t := 0.0
var _out_push := 0.0   # сколько секунд упирается в берег
var _out_from := Vector3.ZERO
var _out_to := Vector3.ZERO
const OUT_TIME := 0.6

func _swim_out(hv: Vector3, delta: float) -> bool:
	if _out_t <= 0.0:
		var dir := Vector3(hv.x, 0, hv.z)
		if not swimming or CFG.swim_out <= 0.0 or dir.length() < 0.2:
			return false
		dir = dir.normalized()
		var p := player.global_position
		var lvl := float(liquid_lvl.get(_cell_of(p), p.y + CFG.swim_float))
		# пологий берег: выйдешь ногами. Подтягивается, только когда упёрся и плыть дальше некуда
		var v := player.get_real_velocity()
		_out_push = _out_push + delta if Vector3(v.x, 0, v.z).dot(dir) < hv.length() * 0.4 else 0.0
		if _out_push < 0.15:
			return false
		var top := lvl + CFG.swim_out
		var to := Vector3.INF
		for r: float in [0.7, 1.0, 1.3, 1.6, 1.9, 2.2, 2.5, 2.8]:   # под водой берег часто крутой: ровное место бывает и дальше
			var dn := _wall_ray(Vector3(p.x, top + 0.05, p.z) + dir * r, Vector3.DOWN, CFG.swim_out + 0.2)
			if not dn.is_empty() and (dn["normal"] as Vector3).y > 0.7:
				to = dn["position"]
				break
		if to == Vector3.INF or not _wall_ray(Vector3(p.x, to.y + 0.9, p.z), dir, Vector2(to.x - p.x, to.z - p.z).length() + 0.4).is_empty():
			return false
		_out_push = 0.0
		_out_from = p
		_out_to = to + Vector3(0, 0.95, 0)
		_out_t = OUT_TIME
	_out_t -= delta
	var k := 1.0 - clampf(_out_t / OUT_TIME, 0.0, 1.0)
	# сначала вверх, потом вперёд: иначе прошёл бы сквозь край
	var at := _out_from.lerp(_out_to, smoothstep(0.35, 1.0, k))
	at.y = lerpf(_out_from.y, _out_to.y, smoothstep(0.0, 0.65, k))
	player.global_position = at
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = at.y
	return true

# на сколько метров поднимает прыжок: пешком или верхом (у каждой птицы свой)
func _jump_rise(mounted: bool) -> float:
	var v := CFG.jump_velocity * (_wdef().mount_jump * _mount_k(1) if mounted else 1.0)
	return v * v / (2.0 * maxf(1.0, CFG.gravity)) * (1.0 if mounted else 1.0 + _lt_fx("jump"))

func _move_player(hv: Vector3, move_in: Vector2, delta: float) -> void:
	if driving:
		_car_drive(delta)
		return
	if _fr_lift_move(delta):   # друг поднимает на скалу (12n4d_friend_paths.gd)
		return
	if _rope_move(move_in, delta):   # держится за верёвку (12h_rope.gd)
		return
	if _swim_out(hv, delta):
		return
	var on_floor := player.is_on_floor()
	jump_buf = maxf(0.0, jump_buf - delta)
	coyote = maxf(0.0, coyote - delta)
	var pc := _cell_of(player.global_position)
	var feet := player.global_position.y - 0.9
	var water := _in_water(pc) and feet < _fh(pc) + 0.6
	# лестницы и лианы
	var cl := _climb_zone()
	var up_key := Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SPACE)
	var down_key := Input.is_physical_key_pressed(KEY_S)
	climbing = not cl.is_empty() and (up_key or down_key or not on_floor)
	_clb_hot(delta)
	if _clb_on():   # карабкается сам (12t_climb.gd)
		if _clb_move(hv, move_in, on_floor, delta):
			return
		hv = _clb_walk(hv, on_floor, delta)
	elif not climbing and not swimming and _wall_climb(hv, move_in, on_floor, delta):
		return
	if on_floor and not _in_water(pc):
		_land_pos = player.global_position
	var was_surf := surfing
	hv = _surf_move(hv, move_in, on_floor, water, delta)
	if surfing and not was_surf and not board_on:
		jump_buf = 0.0
		vel_y = CFG.jump_velocity * 0.45
		on_floor = false
	if water_run and _water_run_move(hv, pc):
		return
	if swimming:
		# держимся на воде: грудь у поверхности (game_config swim_float), прыжка нет
		var lvl := float(liquid_lvl.get(pc, player.global_position.y))
		var ty := lvl - CFG.swim_float
		vel_y = clampf((ty - player.global_position.y) * 5.0, -4.0, 3.0)
		jump_buf = 0.0
		fall_peak = player.global_position.y
		player.velocity = Vector3(hv.x, vel_y, hv.z)
		player.move_and_slide()
		if not _was_water:
			Audio.play("splash", player.global_position)
		_was_water = true
		return
	if not on_floor and _umbrella_open():
		hv *= CFG.umbrella_air   # под зонтиком в воздухе — чуть дальше вперёд
	if climbing:
		if up_key and feet < float(cl["top"]) + 0.15:
			vel_y = CFG.climb_speed
		elif down_key:
			vel_y = -CFG.climb_speed
		else:
			vel_y = 0.0
		hv *= 0.55
		fall_peak = player.global_position.y
		jump_buf = 0.0
	else:
		if on_floor:
			coyote = 0.12
			_cloak_n = 0
		if jump_buf > 0.0 and coyote > 0.0 and (stamina >= CFG.jump_cost or not CFG.jump_needs_stamina):
			jump_buf = 0.0
			coyote = 0.0
			vel_y = CFG.jump_velocity * (_board_def().jump if board_on else 0.75 if water else 1.0) * (_wdef().mount_jump * _mount_k(1) if riding else sqrt(1.0 + _lt_fx("jump")))
			stamina = maxf(0.0, stamina - (0.0 if riding else CFG.jump_cost))
			on_floor = false
			Audio.play("jump", player.global_position)
			if not riding:   # верхом прыгает птица
				Audio.voice("jump", player.global_position)
		elif jump_buf > 0.0 and not on_floor and not riding and not water and _cloak_jump():
			on_floor = false
		elif riding and not on_floor and not water and _wdef().mount_fly:
			# полёт на птице: пробел в воздухе — взмахи вверх, без пробела — планирование
			var wd := _wdef()
			var gnd := _surf_raw(player.global_position.x, player.global_position.z) if surface else _fh(pc)
			var can := wd.mount_fly_cost <= 0.0 or stamina > 1.0
			if Input.is_physical_key_pressed(KEY_SPACE) and can and feet - gnd < wd.mount_fly_max:
				vel_y = move_toward(vel_y, wd.mount_fly_lift, maxf(wd.mount_fly_lift, CFG.gravity) * 2.0 * delta)
				stamina = maxf(0.0, stamina - wd.mount_fly_cost * delta)
				_flap_t = 0.2
				_flap_snd -= delta
				if _flap_snd <= 0.0:
					_flap_snd = 0.45
					Audio.play("flap", player.global_position)
			else:
				vel_y = maxf(vel_y - CFG.gravity * delta, -wd.mount_glide)
			fall_peak = player.global_position.y   # планирование — падения нет
		elif on_floor and vel_y <= 0.0:
			vel_y = -1.0
		else:
			vel_y -= CFG.gravity * delta * (0.55 if water else 1.0)
			if water:
				vel_y = maxf(vel_y, -3.0)
			elif vel_y <= 0.0 and _umbrella_open():
				# раскрытый зонтик: плавный спуск, падение не считается
				if vel_y < -CFG.umbrella_fall:
					vel_y = move_toward(vel_y, -CFG.umbrella_fall, CFG.gravity * 3.0 * delta)
				fall_peak = player.global_position.y
		if on_floor or water:
			fall_peak = player.global_position.y
		else:
			fall_peak = maxf(fall_peak, player.global_position.y)
	var pre := player.global_position
	player.velocity = Vector3(hv.x, vel_y, hv.z)
	player.move_and_slide()
	# ступеньки: упёрся в уступ не выше step_height — заходим на него
	var flat := Vector3(hv.x, 0, hv.z)
	if on_floor and flat.length() > 0.2 and not climbing:
		var moved := Vector2(player.global_position.x - pre.x, player.global_position.z - pre.z).length()
		if moved < flat.length() * delta * 0.6:
			var ahead := pre + flat.normalized() * 0.62
			var ac := _cell_of(ahead)
			var dh := _fh(ac) - (pre.y - 0.9)
			if _open(ac) and _tile(ac) != CRACK and hole_map[_idx(ac.x, ac.y)] == 0 and dh > 0.05 and dh <= CFG.step_height:
				player.global_position = pre + Vector3(0, dh + 0.04, 0)
				player.velocity = flat
				player.move_and_slide()
	if board_on:
		_board_after()
	elif surfing:
		surf_v = Vector3(player.velocity.x, 0.0, player.velocity.z)   # упёрлась в стену — скорость гасится
	if player.is_on_ceiling() and vel_y > 0.0:
		vel_y = 0.0
	# приземление
	if player.is_on_floor() and not was_floor and not climbing:
		var drop := fall_peak - player.global_position.y
		var pc2 := _cell_of(player.global_position)
		var safe := maxf(CFG.fall_safe_height, _jump_rise(false) + 0.4) + (_jump_rise(true) if riding else 0.0)   # свой прыжок не ранит никогда
		if drop > safe and not (CFG.water_breaks_fall and _in_water(pc2)) and not (CFG.test_on and CFG.god_no_fall):
			var dmg := (drop - safe) * CFG.fall_damage_per_m * (1.0 - minf(1.0, _lt_fx("fall")))
			shake = maxf(shake, 0.5)
			last_hit_by = "падение с высоты %d м" % int(round(drop))
			_burst(player.global_position + Vector3(0, -0.8, 0), Color(0.5, 0.45, 0.4), 10, 3.0)
			_hurt_player(dmg, player.global_position + Vector3(0, -1, 0), {}, false)
			Audio.play("land_hard", player.global_position)
		elif drop > 1.2:
			shake = maxf(shake, 0.12)
			Audio.play("land", player.global_position)
		elif drop > 0.4:
			Audio.play("land", player.global_position, -6.0)
		fall_peak = player.global_position.y
	was_floor = player.is_on_floor()
	_step_cd -= delta
	if player.is_on_floor():
		vel_y = minf(vel_y, 0.0)
		# шаги: звук каждые step_every метров (верхом — копыта/лапы птицы тем же звуком)
		var hd := Vector2(player.global_position.x - pre.x, player.global_position.z - pre.z).length()
		_step_d += hd
		var se: float = Audio.def.step_every if Audio.def != null else 1.8
		var rig: Node = tp_root.get_node_or_null("Model") if tp_on and tp_root != null and not riding else null
		if CFG.step_sound_feet and rig != null and rig.get("steps") != null:
			# звук — когда ступня модели реально встаёт на землю (ProcRig.steps)
			var n := int(rig.get("steps"))
			if n != _step_n:
				if n > _step_n and _step_cd <= 0.0:
					_step_sound(rig.get("step_at"))
					_step_cd = CFG.step_sound_gap
				_step_n = n
			_step_d = 0.0
		elif _step_d > se * (1.6 if riding else 1.0):
			_step_d = 0.0
			_step_sound(player.global_position + Vector3(0, -0.8, 0))
	elif swimming:
		_step_d += Vector2(player.global_position.x - pre.x, player.global_position.z - pre.z).length()
		if _step_d > Audio.def.step_every:
			_step_d = 0.0
			Audio.play("swim", player.global_position, -6.0)
	# всплеск при входе в воду
	if water and not _was_water and vel_y < -2.0:
		Audio.play("splash", player.global_position)
	_was_water = water
	# пропасти: провалился — следующий этаж
	var pc3 := _cell_of(player.global_position)
	var gh := _surf_raw(player.global_position.x, player.global_position.z) if surface else _fh(pc3)   # надмир: земля под ногами, а не середина клетки
	var depth := gh - (player.global_position.y - 0.9)
	falling = clampf(depth / 6.0, 0.0, 1.0) if depth > 1.0 else 0.0
	if depth > 5.0 or player.global_position.y < -45.0:
		falling = 0.0
		last_hit_by = "пропасть"
		_fall_through()

# лестница или лиана, у которой стоит герой
func _climb_zone() -> Dictionary:
	var p := player.global_position
	var feet := p.y - 0.9
	for cz: Dictionary in climbs:
		var a: Vector2i = cz["a"]
		var d: Vector2i = cz["dir"]
		var edge := _cc(a) + Vector3(d.x, 0, d.y) * CELL * 0.5
		var off := Vector2(p.x - edge.x, p.z - edge.z)
		var along := absf(off.x * float(d.y) + off.y * float(d.x))
		var across := off.x * float(d.x) + off.y * float(d.y)   # <0 — со стороны низа
		if along > 0.9 or across > 0.55 or across < -0.75:
			continue
		if feet < float(cz["bottom"]) - 0.3 or feet > float(cz["top"]) + 0.35:
			continue
		return cz
	return {}

# ───────────────────────── ВИД ОТ ТРЕТЬЕГО ЛИЦА (F5) ─────────────────────────
# Камера отъезжает назад вдоль взгляда (не сквозь стены: луч до препятствия), героя видно спрайтом:
# стоит — hero, идёт — hero_w1/hero_w2 по очереди, в руке — текущее оружие. С воксельными спрайтами
# (sprite_look) герой тоже из кубиков и смотрит туда же, куда смотришь ты.

const TP_CLASS_COLORS := {
	"warrior": {"A": Color(0.62, 0.64, 0.7), "L": Color(0.35, 0.33, 0.38), "W": Color(0.85, 0.7, 0.25)},
	"mage": {"A": Color(0.25, 0.32, 0.72), "L": Color(0.2, 0.24, 0.55), "W": Color(0.9, 0.85, 0.4)},
	"ranger": {"A": Color(0.3, 0.52, 0.28), "L": Color(0.42, 0.3, 0.18), "W": Color(0.75, 0.6, 0.3)},
	"rogue": {"A": Color(0.26, 0.23, 0.3), "L": Color(0.18, 0.16, 0.2), "W": Color(0.7, 0.2, 0.25)},
}

func _tp_class_id() -> String:
	var cd: HeroClassDef = CLASSES[cls].get("def") if CLASSES.size() > cls else null
	return cd.id if cd != null else "warrior"

func _tp_tex(frame: String) -> Texture2D:
	var cid := _tp_class_id()
	var own := SPR + "hero_%s%s.png" % [cid, frame]   # например sprites/hero_mage_back_w1.png
	if ResourceLoader.exists(own):
		return load(own)
	return _tex("hero" + frame, TP_CLASS_COLORS.get(cid, {}))

func _tp_build() -> void:
	tp_root = Node3D.new()
	tp_root.name = "HeroThirdPerson"
	var body := Sprite3D.new()
	body.name = "Body"
	body.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	body.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	body.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	body.shaded = false   # фонарь светит вперёд, со спины герой был бы чёрным
	body.texture = _tp_tex("")
	body.pixel_size = 1.75 / float(body.texture.get_height())
	body.position.y = 0.875
	tp_root.add_child(body)
	var wpn := Sprite3D.new()
	wpn.name = "Weapon"
	wpn.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	wpn.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	wpn.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	wpn.shaded = true
	wpn.pixel_size = 0.03
	tp_root.add_child(wpn)
	var model := _tp_model()
	if model != null:
		model.name = "Model"
		model.scale = Vector3.ONE * CFG.hero_model_scale
		model.rotation.y = deg_to_rad(CFG.hero_model_yaw)
		_tp_strip_physics(model)
		tp_root.add_child(model)
		var lift := CFG.hero_model_offset_y
		var look := _hero_look()   # config/hero_look.tres + то, что выбрано при создании героя
		if model.has_method("drive") and look != null and CFG.hero_model == null:
			_worn_put(model)
			HeroVox.apply(model, look, _vs_material(true), CFG.hero_spr(), CFG.hero_sprites_pixel_folder if CFG.hero_sprites_pixel_art else CFG.hero_sprites_folder, CFG.hero_sprites_vertical, CFG.hero_sprites_pixel if CFG.hero_sprites_pixel_art else 0.0, call("_hero_ase"))   # внешность из кубиков (config/hero_look.tres) или картинками частей
		if model.has_method("drive"):   # модель со скелетом (ProcRig): ноги сами на земле, корень — на уровне ступней
			model.set("ignore", [player.get_rid()] as Array[RID])
			if CFG.gait_from_config:
				for f: String in ["walk_hop", "step_height", "bob", "step_time", "run_speed", "run_flight", "run_hop", "run_bob", "run_lift", "step_time_run", "run_sway"]:
					model.set(f, CFG.get("gait_" + f))
		elif CFG.hero_model_feet:
			var bb := _tp_aabb(model, Transform3D(Basis.from_scale(model.scale), Vector3.ZERO))
			if bb.size != Vector3.ZERO:
				lift -= bb.position.y
		model.position.y = lift
		model.set_meta("base_y", lift)
		body.visible = false
		wpn.set_meta("hide", not CFG.hero_model_weapon)
	world_root.add_child(tp_root)
	if _surf_on:
		_player_lights(false)

# объёмное оружие из кубиков: за спиной (кость chest), при ударе — в правой руке (кость hand.R). true — показано
func _tp_weapon3d(model: Node, w: Dictionary) -> bool:
	if not CFG.weapon_back or model == null or not model.has_method("drive"):
		return false
	var sk: Skeleton3D = model.get("skel")
	if sk == null:
		return false
	var back := sk.get_node_or_null("WeaponBack") as BoneAttachment3D
	var hand := sk.get_node_or_null("WeaponHand") as BoneAttachment3D
	if back == null:
		var chest := String(model.get("bone_chest")) if model.get("bone_chest") != null else "chest"
		var hr := String(model.get("bone_hand_r")) if model.get("bone_hand_r") != null else "hand.R"
		if sk.find_bone(chest) < 0:
			return false
		back = BoneAttachment3D.new()
		back.name = "WeaponBack"
		back.bone_name = chest
		sk.add_child(back)
		hand = BoneAttachment3D.new()
		hand.name = "WeaponHand"
		hand.bone_name = hr if sk.find_bone(hr) >= 0 else chest
		sk.add_child(hand)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.material_override = _vs_material(true)
		back.add_child(mi)
	var mi := back.get_node_or_null("Mesh") as MeshInstance3D
	if mi == null:
		mi = hand.get_node_or_null("Mesh") as MeshInstance3D
	if mi == null:
		return false
	# на спине — только оружие; склянки, верёвка и прочее — в руке; кулаки и зонтик (рисуется сам) — ничего
	var held: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	var is_wpn := not held.is_empty() and String(held.get("slot", "")) == "weapon"
	if held.is_empty() or String(held.get("slot", "")) == "umbrella" or (not is_wpn and not held.has("icon") and not held.has("tex")):
		mi.visible = false
		if VrmHero.on(sk):
			(sk.get_node("VrmHero") as VrmHero).grip(float(model.get("hold_k")) > 0.0, VrmHero.UMB)      # держит зонт
			if held.is_empty():
				(sk.get_node("VrmHero") as VrmHero).fists(swing_what == "fist", get_process_delta_time())
		return true
	w = held
	mi.visible = true
	var tex := _item_tex(w)
	if tex == null:
		mi.visible = false
		return true
	var gr := _grip(String(w.get("icon", ""))) if is_wpn else null
	var mir := gr != null and gr.mirror
	var body := IconVox.body(_item_icon(w))   # та же модель, что на иконке; null — иконка плоская, тогда сетка из картинки
	var fit := _hand_fit(body, tex, is_wpn, mir, String(w.get("icon", "")) == "bow") if body != null else Transform3D.IDENTITY
	# герой из файла: у меча своя нарисованная модель (AnimeGear), того же размера и на том же месте
	var fine := AnimeGear.weapon(_anime_name(w)) if is_wpn and body != null and body.size != Vector3.ZERO and VrmHero.on(sk) else {}
	# прочие вещи — те же, что на иконке (icon_fine.gd)
	var thing := not is_wpn and body != null and body.size != Vector3.ZERO and IconFine.on(body.path)
	if thing:
		if not IconFine.loaded(body.path):
			mi.visible = false      # читается в фоне: кадр-другой рука пустая
			return true
		fine = AnimeGear.weapon(body.path, body.ov)
	var key := "%d|%d|%s" % [tex.get_rid().get_id(), CFG.weapon_back_depth, mir] if body == null else "b%d%s" % [body.mesh.get_rid().get_id(), "" if fine.is_empty() else "a"]
	if String(mi.get_meta("key", "")) != key:
		mi.set_meta("key", key)
		mi.mesh = fine["mesh"] if not fine.is_empty() else body.mesh if body != null else _tp_weapon_mesh(tex, mir)
		mi.material_override = fine["mat"] if not fine.is_empty() else _vs_material(true)
		mi.set_meta("pv_name", _vs_name(tex))   # «Всё в пикселях»: свой рисунок sprites/pixel_view/<иконка>.aseprite
	if not fine.is_empty():
		fit = fit * (IconFine.seat(fine["mesh"], body.size) if thing else AnimeGear.fit(_anime_name(w), fine["mesh"], body.size))
	var tw := float(maxi(tex.get_width(), tex.get_height()))
	var in_hand := (CFG.weapon_hand_attack and (swing_t > 0.0 or _weapon_out() or _motion_armed(model))) or aim_k > 0.0 or not is_wpn
	var holder: Node3D = hand if in_hand else back
	var vh := sk.get_node("VrmHero") as VrmHero if VrmHero.on(sk) else null
	if mi.get_parent() != holder:
		mi.reparent(holder, false)
	if not is_wpn:
		# вещь: стоит в кулаке. Сетка — с серединой в начале координат
		var px := CFG.item_hand_size / maxf(1.0, tw)
		var ri := CFG.item_hand_rot
		var bi := Basis.from_euler(Vector3(deg_to_rad(ri.x), deg_to_rad(ri.y), deg_to_rad(ri.z))).scaled(Vector3.ONE * px)
		mi.transform = Transform3D(bi, CFG.item_hand_offset) * fit
		if vh != null and mi.mesh != null and mi.mesh.get_surface_count() > 0:      # у героя из файла есть пальцы: берёт вещь за тонкое место
			var nk := AnimeGear.neck(mi.mesh, false)
			var r := float(nk["r"]) * mi.global_transform.basis.get_scale().x
			var sz := mi.mesh.get_aabb().size * mi.global_transform.basis.get_scale().x
			var box := mi.mesh.get_aabb()
			var mid := (((nk["at"] as Vector3) - box.get_center()) / box.size.max(Vector3.ONE * 0.001)).abs()
			# палку, кость, склянку — за тонкое место; сучок на полене с краю, за него не берут
			var thin := sz[sz.min_axis_index()] < 0.1 or mid[mid.max_axis_index()] < 0.25 or String(w.get("slot", "")) in ["potion", "heal"]
			if r <= VrmHero.REACH and thin:
				vh.grip(true, r)
				vh.hold(mi, true, r, nk["at"])
			else:      # камень, полено, ягоды — в ладони
				vh.grip(true, 0.05)
				vh.lay(mi)
		return true
	var px2 := CFG.weapon_back_size * (gr.size if gr != null else 1.0) / maxf(1.0, tw * 1.41)
	var rot: Vector3
	var off: Vector3
	var roll := 0.0
	if gr != null:
		rot = gr.hand_rot if in_hand else gr.back_rot
		off = gr.hand_offset if in_hand else gr.back_offset
		roll = gr.hand_roll + (90.0 if gr.auto_roll and CFG.attack_swing > 0 else 0.0)
	else:   # нет файлов config/weapon_grips — поля game_config
		rot = CFG.weapon_hand_rot if in_hand else CFG.weapon_back_rot
		off = CFG.weapon_hand_offset if in_hand else CFG.weapon_back_offset
		roll = CFG.weapon_hand_roll + (90.0 if CFG.attack_swing > 0 else 0.0)   # удар поперёк — клинок ребром
	var b := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	if in_hand and is_wpn and model is ProcRig and (model as ProcRig).strike.side < 0.0:
		roll += 180.0   # обратный удар — лезвием вперёд
	if in_hand and roll != 0.0:
		# доворот вокруг клинка (на картинке клинок идёт по диагонали вверх-вправо)
		b = b * Basis(Vector3(-1.0 if mir else 1.0, 1, 0).normalized(), deg_to_rad(roll))
	if in_hand and _motion_armed(model):      # записанный удар: меч лежит в кулаке, как у человека, а не продолжает руку
		b = HeroMotion.GRIP * Basis(Vector3.BACK, PI * (-0.25 if mir else 0.25))
	mi.transform = Transform3D(b.scaled(Vector3.ONE * px2), off) * fit
	var wk := mi.global_transform.basis.get_scale().x
	if not fine.is_empty():      # древко толще кулака — с перехватом под руку
		var sm := AnimeGear.slim(fine["mesh"], wk)
		if mi.mesh != sm:
			mi.mesh = sm
	if in_hand:
		_grip_own = false
		_aim_grip(mi, hand, fit, px2, mir, String(w.get("icon", "")) == "bow")
		var r2 := -1.0
		if not fine.is_empty() and not _grip_own:      # рукоять — в ладони, а не середина клинка
			mi.position = AnimeGear.PALM
			r2 = minf(float(AnimeGear.neck(fine["mesh"], true)["r"]) * wk, AnimeGear.THICK)
		if vh != null:
			vh.grip(true, maxf(r2, 0.0))
		if vh != null and (aim_k <= 0.0 or not fine.is_empty()):
			var was := mi.global_position
			if _grip_own:      # удочка: та её точка, что пришлась на запястье, — в кулаке
				vh.hold(mi, true, 0.0, mi.global_transform.affine_inverse() * _rod_at)
			else:
				vh.hold(mi, true, r2)
			if _grip_own:
				_fish_tip += mi.global_position - was      # леска — от кончика удочки
	elif vh != null:
		vh.grip(float(model.get("hold_k")) > 0.0, VrmHero.UMB)
	return true

# бьёт записанным движением (hero_motion.gd) или только что ударил — оружие ещё в руке
func _motion_armed(model: Node) -> bool:
	var rig := model as ProcRig
	return rig != null and rig.motion != null and rig.motion.on and (rig.motion.own_swing or rig.motion.armed > 0.0 and swing_t <= 0.0 and not _weapon_out())

# удар всем телом (hero_strike.gd): что в руке и насколько глубокий выпад
func _tp_strike(model: Node) -> void:
	var rig := model as ProcRig
	if rig == null or rig.strike == null:
		return
	if rig.motion != null:      # уворот: перекатывается, пока длится рывок (hero_motion.gd)
		rig.motion.dash = 1.0 - clampf(dodge_t / maxf(0.01, CFG.dodge_time), 0.0, 1.0) if dodge_t > 0.0 else -1.0
		rig.motion.dash_back = _wish_dir().length() < 0.1
	var st := rig.strike
	st.take(CFG)
	st.hold = pose_hold >= 0.0
	st.power = CFG.strike_finisher if combo_step == 2 and CFG.combo_enabled and CFG.combo_window > 0.0 else 1.0
	var held: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	if not held.is_empty() and String(held["slot"]) != "weapon":
		st.kind = HeroStrike.SLASH if swing_what != "" else 0   # бьёт тем, что в руке, или бросает; выпить — старый взмах рукой
	else:
		st.kind = HeroStrike.SLASH if String(_weapon().get("type", "melee")) == "melee" else HeroStrike.SHOT
	_fight_pose(st)   # вид взмаха и заряд (11a3_charge.gd)
	_bare_pose(st)    # кулаки, вещь в руке и бросок (11a_aim.gd)

const SHIELD_HAND := 0.02      # от запястья до ремня на изнанке щита, м: кисть — под ремнём

# щит из кубиков (по картинке щита): за спиной (кость chest), в блоке — в левой руке (hand.L). game_config «Герой: модель и вещи на нём» → «Щит»
func _tp_shield3d(model: Node) -> void:
	if model == null or not model.has_method("drive"):
		return
	var sk: Skeleton3D = model.get("skel")
	if sk == null:
		return
	var back := sk.get_node_or_null("ShieldBack") as BoneAttachment3D
	var hand := sk.get_node_or_null("ShieldHand") as BoneAttachment3D
	if back == null:
		if sk.find_bone("chest") < 0:
			return
		back = BoneAttachment3D.new()
		back.name = "ShieldBack"
		back.bone_name = "chest"
		sk.add_child(back)
		hand = BoneAttachment3D.new()
		hand.name = "ShieldHand"
		hand.bone_name = "hand.L" if sk.find_bone("hand.L") >= 0 else "chest"
		sk.add_child(hand)
		var m0 := MeshInstance3D.new()
		m0.name = "Mesh"
		m0.material_override = _vs_material(true)
		back.add_child(m0)
	var mi := back.get_node_or_null("Mesh") as MeshInstance3D
	if mi == null:
		mi = hand.get_node_or_null("Mesh") as MeshInstance3D
	var sh: Dictionary = equip.get("shield", {})
	var tex := _item_tex(sh) if not sh.is_empty() and CFG.shield_show else null
	if mi == null or tex == null:
		if mi != null:
			mi.visible = false
		return
	mi.visible = true
	var body := IconVox.body(_item_icon(sh))
	var fit := _hand_fit(body, tex, false) if body != null else Transform3D.IDENTITY
	var fine := AnimeGear.weapon(_anime_name(sh)) if body != null and body.size != Vector3.ZERO and VrmHero.on(sk) else {}
	var key := "%d|%d" % [tex.get_rid().get_id(), CFG.shield_depth] if body == null else "b%d%s" % [body.mesh.get_rid().get_id(), "" if fine.is_empty() else "a"]
	if String(mi.get_meta("key", "")) != key:
		mi.set_meta("key", key)
		mi.mesh = fine["mesh"] if not fine.is_empty() else body.mesh if body != null else _tp_weapon_mesh(tex, false, CFG.shield_depth)
		mi.material_override = fine["mat"] if not fine.is_empty() else _vs_material(true)
		mi.set_meta("pv_name", _vs_name(tex))
	if not fine.is_empty():
		fit = fit * AnimeGear.fit(_anime_name(sh), fine["mesh"], body.size)
	var in_hand := blocking or CFG.shield_in_hand
	var holder: Node3D = hand if in_hand else back
	if surfing and not board_on:
		holder = model as Node3D   # катимся: щит под ногами
	if mi.get_parent() != holder:
		mi.reparent(holder, false)
	var rot := CFG.shield_hand_rot if in_hand else CFG.shield_back_rot
	var off := CFG.shield_hand_offset if in_hand else CFG.shield_back_offset
	if surfing and not board_on:
		rot = CFG.shield_surf_rot
		off = CFG.shield_surf_offset
	var px := CFG.shield_size / maxf(1.0, float(maxi(tex.get_width(), tex.get_height())))
	var b := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z))).scaled(Vector3.ONE * px)
	mi.transform = Transform3D(b, off) * fit   # сетка уже с серединой в начале координат
	if in_hand and holder == hand and VrmHero.on(sk):
		if not fine.is_empty():      # изнанкой — к самой кисти: у плоских щитов была щель. shield_hand_offset по-прежнему сдвигает
			var gap := (fit * Vector3(0, 0, AnimeGear.back(fine["mesh"]))).z * px
			mi.position += b.orthonormalized().z * (SHIELD_HAND - 0.1 - gap)
		(sk.get_node("VrmHero") as VrmHero).hold(mi, false)

# хват оружия: config/weapon_grips/*.tres (WeaponGripDef); файл со списком icons важнее общего
var _grips: Array = []
var _grips_md5 := ""
var _grips_t := 0.0
var pose_hold := -1.0   # F10: замереть в замахе, чтобы поправить хват (−1 — выкл)

func _grip(icon: String) -> WeaponGripDef:
	if _grips_md5 == "":
		_grips_load()
	var gen: WeaponGripDef = null
	for g: WeaponGripDef in _grips:
		if g.icons.is_empty():
			gen = g
		elif g.icons.has(icon):
			return g
	return gen

func _grips_load() -> void:
	_grips.clear()
	_grips_md5 = "-"
	const DIR := "res://config/weapon_grips/"
	if not DirAccess.dir_exists_absolute(DIR):
		return
	var fs := Array(DirAccess.get_files_at(DIR))
	fs.sort()
	for f: String in fs:
		f = f.trim_suffix(".remap")
		if f.ends_with(".tres"):
			var r := ResourceLoader.load(DIR + f, "", ResourceLoader.CACHE_MODE_REPLACE)
			if r is WeaponGripDef:
				_grips.append(r)
				_grips_md5 += FileAccess.get_md5(DIR + f)

# правка на ходу (запуск из редактора): сохранила файл хвата — через секунду оружие встаёт по-новому
func _grips_tick(delta: float) -> void:
	if not OS.has_feature("editor"):
		return
	_grips_t += delta
	if _grips_t < 1.0:
		return
	_grips_t = 0.0
	var m := "-"
	const DIR := "res://config/weapon_grips/"
	if DirAccess.dir_exists_absolute(DIR):
		var fs := Array(FileWatch.files(DIR))
		fs.sort()
		for f: String in fs:
			if f.ends_with(".tres"):
				m += FileWatch.md5(DIR + f)
	if m != _grips_md5:
		_grips_load()
		if tp_root != null and is_instance_valid(tp_root):
			for n in tp_root.find_children("Mesh", "MeshInstance3D", true, false):
				n.set_meta("key", "")
		_log("Хват оружия обновлён", Color(0.7, 0.9, 1.0))

# сетка из кубиков по картинке оружия: толщина weapon_back_depth, рукоять картинки (низ-лево) — в начале координат
func _tp_weapon_mesh(tex: Texture2D, mirror := false, depth := -1) -> ArrayMesh:
	var img := tex.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	var d: int = CFG.weapon_back_depth if depth < 0 else depth
	var cols := PackedColorArray()
	cols.resize(w * h * d)
	cols.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				for z in d:
					cols[(z * h + y) * w + x] = c
	return _vs_grid_mesh(w, h, d, cols, 1.0, mirror)

# у модели не должно быть своих тел и коллизий: герой на них встаёт и его выталкивает вверх
func _tp_strip_physics(n: Node) -> void:
	for ch in n.get_children():
		_tp_strip_physics(ch)
	if n is CollisionObject3D:
		(n as CollisionObject3D).collision_layer = 0
		(n as CollisionObject3D).collision_mask = 0
		if n is RigidBody3D:
			(n as RigidBody3D).freeze = true
		if n is PhysicsBody3D or n is Area3D:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	elif n is CollisionShape3D or n is CollisionPolygon3D:
		n.set("disabled", true)
	elif n is AnimationMixer:
		(n as AnimationMixer).root_motion_track = NodePath()

# рамка всех мешей модели в осях tp_root (по ней ноги ставятся на пол)
func _tp_aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var any := false
	if n is VisualInstance3D and n is GeometryInstance3D:
		var b := xf * (n as VisualInstance3D).get_aabb()
		out = b
		any = true
	for ch in n.get_children():
		var cx := xf
		if ch is Node3D:
			cx = xf * (ch as Node3D).transform
		var b2 := _tp_aabb(ch, cx)
		if b2.size != Vector3.ZERO:
			out = out.merge(b2) if any else b2
			any = true
	return out

# своя модель героя: поле hero_model в «Камера», иначе models/hero_<класс>.vox / models/hero.vox
func _tp_model() -> Node3D:
	if CFG.hero_model is Mesh:   # .obj импортируется как меш
		var om := MeshInstance3D.new()
		om.mesh = CFG.hero_model
		return om
	if CFG.hero_model is PackedScene:
		var inst := (CFG.hero_model as PackedScene).instantiate()
		if inst is Node3D:
			return inst
		inst.queue_free()
	for pth: String in ["res://models/hero_%s.vox" % _tp_class_id(), "res://models/hero.vox"]:
		if FileAccess.file_exists(pth):
			var vm := _vs_vox_mesh(pth, 1.75, false)
			if vm != null:
				var mi := MeshInstance3D.new()
				mi.mesh = vm
				mi.material_override = _vs_material(false)
				return mi
	if CFG.hero_rig and ResourceLoader.exists("res://models/hero_rig.tscn"):
		var rig := (load("res://models/hero_rig.tscn") as PackedScene).instantiate()
		if rig is Node3D:
			return rig
		rig.queue_free()
	return null

func _tp_find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for ch in n.get_children():
		var a := _tp_find_anim(ch)
		if a != null:
			return a
	return null

func _tp_play(ap: AnimationPlayer, names: Array) -> void:
	for nm: String in names:
		if nm != "" and ap.has_animation(nm):
			if ap.current_animation != nm:
				ap.play(nm, 0.15)
			return

# поворот камеры мышью (в игре — захваченная мышь; при окнах без паузы — перетаскиванием мимо окон)
func _mouse_look(rel: Vector2) -> void:
	if _ro_on():
		_ro_look(rel)
		return
	if _orbit_on():
		# свободная камера: крутим её, а не героя. При захвате цели камера держит цель (game_config lock_mouse)
		if not _cam_goal().is_empty():
			rel *= CFG.lock_mouse
		sit_idle = 0.0
		sit_mouse = true
		var ms := mouse_sens * CFG.tp_mouse * lerpf(1.0, _phys().aim_mouse, aim_k)
		orb_yaw -= rel.x * ms
		orb_pitch = clampf(orb_pitch - rel.y * ms, deg_to_rad(CFG.tp_pitch_min), deg_to_rad(CFG.tp_pitch_max))
	else:
		player.rotate_y(-rel.x * mouse_sens)
		head.rotate_x(-rel.y * mouse_sens)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-80), deg_to_rad(80))

# при включении третьего лица камера встаёт за спину героя
func _orbit_reset() -> void:
	orb_yaw = player.rotation.y
	orb_pitch = clampf(head.rotation.x - 0.25, deg_to_rad(CFG.tp_pitch_min), deg_to_rad(CFG.tp_pitch_max))
	orb_pos = head.global_position

# сидя (X): камера плавно переходит в свой вид (game_config sit_cam_*), а через sit_spin_delay секунд без мыши
# медленно облетает героя (sit_spin). Встал — всё плавно возвращается, поворот остаётся где был
func _sit_camera(delta: float) -> void:
	sit_cam_k = move_toward(sit_cam_k, 1.0 if sitting and CFG.sit_cam else 0.0, delta / maxf(0.05, CFG.sit_cam_time))
	if scr != "play" or big_map or not lock_e.is_empty():
		return   # под окнами и картой камера не облетает героя
	if sit_cam_k > 0.0 and not sit_mouse:
		var want := deg_to_rad(CFG.sit_cam_pitch) if sitting else sit_pitch0
		orb_pitch = lerpf(orb_pitch, want, 1.0 - exp(-delta * 4.0 / maxf(0.05, CFG.sit_cam_time)))
	if sitting:
		sit_idle += delta
		# разгон за секунду, чтобы не дёргалась с места
		orb_yaw = wrapf(orb_yaw + deg_to_rad(CFG.sit_spin) * smoothstep(0.0, 1.0, sit_idle - CFG.sit_spin_delay) * delta, -PI, PI)

var _lock_look_s := Vector3.ZERO
# свободная камера: вокруг точки над головой героя, на tp_distance, не дальше стены
func _orbit_camera(delta: float) -> void:
	_sit_camera(delta)
	var sk := smoothstep(0.0, 1.0, sit_cam_k)
	var want := lerpf(CFG.tp_distance, CFG.sit_cam_distance, sk)
	var hp := head.global_position + _rope_shift() + _ride_shift() + Vector3(0, CFG.tp_height, 0)
	hp.y = lerpf(hp.y, player.global_position.y - 0.9 + CFG.sit_cam_height, sk) + _car_def().cam_up * _car_cam_k + _fr_up * _crd().ride_cam
	hp.y -= CFG.sneak_cam * sneak_k + 1.5 * _lie_cam   # лежит в траве: он выше окна разговора и крупнее
	hp -= _look_flat() * 1.3 * _lie_cam
	if CFG.tp_follow > 0.0 and orb_pos != Vector3.ZERO and orb_pos.distance_to(hp) < 6.0:
		orb_pos = orb_pos.lerp(hp, minf(1.0, delta * CFG.tp_follow))
	else:
		orb_pos = hp
	var goal := _cam_goal()
	var locked := not goal.is_empty() and is_instance_valid(goal.get("node"))
	lock_cam_k = move_toward(lock_cam_k, 1.0 if locked else 0.0, delta * CFG.lock_cam_speed * 0.5)
	var lk := smoothstep(0.0, 1.0, lock_cam_k)
	want *= 1.0 - 0.3 * _lie_cam
	var ak := smoothstep(0.0, 1.0, aim_k) * (1.0 - lk)   # прицел из-за плеча; при захвате цели камера прежняя
	want = lerpf(want, _phys().aim_dist, ak)
	want += CFG.lock_cam_back * lk + _car_def().cam_back * _car_cam_k + _ride_cam() + _fr_up * _crd().ride_cam * 0.8
	var b := Basis(Vector3.UP, orb_yaw) * Basis(Vector3.RIGHT, orb_pitch)
	var off := b.z * want + b.x * (lerpf(lerpf(CFG.tp_side, CFG.sit_cam_side, sk), _phys().aim_side, ak) + CFG.lock_cam_side * lk + _fr_aside * _crd().ride_cam) + Vector3.UP * (CFG.lock_cam_height * lk + _phys().aim_height * ak)
	var q := PhysicsRayQueryParameters3D.create(orb_pos, orb_pos + off)
	q.exclude = [player.get_rid()] + cam_exclude + _crown_through() + _house_through()
	q.collision_mask = SEE_MASK
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	var dist := want
	if not hit.is_empty():
		dist = maxf(0.3, orb_pos.distance_to(hit["position"]) - 0.25)
	dist = _cam_inside(orb_pos, off, dist)   # в пещере — не за стену и не за потолок (07d2_cave_look.gd)
	tp_dist = dist if tp_dist <= 0.0 or dist < tp_dist else lerpf(tp_dist, dist, minf(1.0, delta * 4.0))
	var cp := orb_pos + off * (tp_dist / maxf(0.01, want))
	cam.global_transform = Transform3D(b, cp)
	if lk > 0.001 and locked:
		# смотреть между героем и врагом: оба в кадре, враг не за затылком
		var en: Node3D = goal["node"]
		var tgt := en.global_position + Vector3(0, float(goal.get("h", 1.0)) * 0.55, 0)
		# точка цели — сглаженная: враг от удара дёргается (отскок, вздрагивание) — камера за ним не скачет;
		# время — настоящее, без замедления стоп-кадра удара (иначе камера замирает и рывком догоняет)
		var rdt := delta / maxf(0.05, Engine.time_scale)
		if _lock_look_s == Vector3.ZERO or _lock_look_s.distance_to(tgt) > 6.0:
			_lock_look_s = tgt
		_lock_look_s = _lock_look_s.lerp(tgt, 1.0 - exp(-rdt * CFG.lock_cam_smooth))
		var look := orb_pos.lerp(_lock_look_s, CFG.lock_cam_focus)
		if cp.distance_to(look) > 0.5:
			var lb := Transform3D(Basis(), cp).looking_at(look, Vector3.UP).basis
			cam.global_transform = Transform3D(b.slerp(lb.orthonormalized(), lk), cp)
	tp_root.visible = tp_dist > 0.9

func _tp_update(delta: float) -> void:
	var on := tp_on and (scr == "play" or scr == "pause" or scr == "inv" or scr == "shop" or scr == "create" or scr == "dead" or _menu_now() != "" or _lie_pose() > 0) and falling <= 0.0
	if not on:
		if tp_root != null and is_instance_valid(tp_root):
			tp_root.visible = false
		return
	if tp_root == null or not is_instance_valid(tp_root) or tp_root.get_parent() != world_root:
		_tp_build()
	tp_root.visible = true
	var feet := player.global_position + _rope_shift() + _ride_shift() - Vector3(0, 0.9, 0)
	tp_root.global_position = feet + Vector3(0, _ferry_up(), 0)
	tp_root.rotation = Vector3(0, _ride_yaw() + PI + _spin_yaw(), 0)
	if driving:
		tp_root.global_transform = _car_seat_xf()
	elif tp_root.scale != Vector3.ONE:
		tp_root.scale = Vector3.ONE
	tp_root.set_meta("fixed_yaw", _ride_yaw() + PI)   # воксельный герой смотрит туда же, куда ты
	if scr == "dead":
		# смерть: подгибаются колени, герой заваливается на бок и лежит (12z3_death.gd)
		call("_death_tick", delta)
		if CFG.death_fall:
			_death_fall(delta)
		return
	if _lie_pose() == 2:   # лежит на спине в траве (12o_intro.gd)
		tp_root.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
		tp_root.global_position += Vector3.UP * 0.15
		return
	_tp_umbrella(delta)
	# шаги
	var hv := Vector2(player.velocity.x, player.velocity.z).length()
	var body := tp_root.get_node("Body") as Sprite3D
	var model := tp_root.get_node_or_null("Model")
	if model != null and model.has_method("drive"):
		if float(model.get("fallen")) >= 0.0:
			model.call("fall_end")   # ожил
		model.set("anim_fps", float(CFG.anim_fps))
		model.set("swing_style", CFG.attack_swing)
		_tp_strike(model)
		model.set("on_rope", rope_on)
		var rider := _mount_rider()
		model.set("sitting", sitting or driving or not rider.is_empty() or _ferry_up() > 0.0 and not _ask_stand())
		model.set("ride", car_look.call("rider") if driving and car_look.has_method("rider") else rider)
		model.set("sneak", maxf(sneak_k, _board_def().crouch if board_on else guard_low_k))
		model.set("guard", guard_k)
		model.set("guard_pos", CFG.shield_arm_pos)
		_aim_pose(model)
		_clb_pose(tp_root, model)
		model.set("sneak_crouch", CFG.sneak_crouch)
		model.set("sneak_lean", CFG.sneak_lean)
		if scr == "create":
			# в окне создания герой стоит: физика не идёт, is_on_floor() ещё false — было «подвисание» в позе прыжка
			model.set("sitting", false)
			model.call("drive", delta, Vector3.ZERO, true, 0.0, false)
		else:
			model.call("drive", delta, Vector3.ZERO if board_on else player.velocity, player.is_on_floor() or driving or board_on or water_run, swing_t, wall_on or (rope_on and not player.is_on_floor()))
			_board_pose(tp_root, model as Node3D, delta)
	elif model != null:
		var ap := _tp_find_anim(model)
		if ap != null:
			if swing_t > 0.0:
				_tp_play(ap, [CFG.anim_attack, CFG.anim_idle])
			elif not player.is_on_floor():
				_tp_play(ap, [CFG.anim_jump, CFG.anim_idle])
			elif hv > CFG.move_speed * 1.2:
				_tp_play(ap, [CFG.anim_run, CFG.anim_walk])
			elif hv > 0.5:
				_tp_play(ap, [CFG.anim_walk])
			else:
				_tp_play(ap, [CFG.anim_idle])
		else:
			# без анимаций (.obj, .vox): покачивание шагом, наклон при ударе
			var by := float(model.get_meta("base_y", 0.0))
			var walk := hv > 0.5 and player.is_on_floor()
			var ph := _tpas * PI
			model.position.y = by + (absf(sin(ph)) * CFG.hero_model_bob if walk else 0.0)
			model.rotation.z = (sin(ph) * CFG.hero_model_bob * 1.2) if walk else 0.0
			model.rotation.x = -0.35 if _sws > 0.0 else 0.0
	# камера всегда позади — герой виден со спины (hero_back*); спереди (hero*) — на экране выбора и т. п.
	var pre := "_back"
	if hv > 0.5 and player.is_on_floor():
		tp_anim += delta * hv * 1.1
		body.texture = _tp_tex(pre + ("_w1" if int(_tpas) % 2 == 0 else "_w2"))
	else:
		body.texture = _tp_tex(pre)
	body.modulate = Color(1.0, 0.45, 0.45) if iframes > 0.0 and iframes < 5.0 and fmod(_t, 0.2) < 0.1 else Color(0.85, 0.85, 0.85)
	# оружие в правой руке; замах — вперёд и вверх
	var wpn := tp_root.get_node("Weapon") as Sprite3D
	var w := _weapon()
	wpn.visible = not w.is_empty() and not bool(wpn.get_meta("hide", false))
	_tp_shield3d(model)
	if _tp_weapon3d(model, w) or driving:
		wpn.visible = false
	_car_gear(model)
	if wpn.visible:
		_item_look(wpn, _item_tex(w), _item_icon(w))
		var sw := clampf(_sws, 0.0, 1.0)
		wpn.position = Vector3(-0.42, 0.85 + sw * 0.35, -0.15 - sw * 0.45)
	if scr == "create":
		_create_camera()
		return
	if _ro_on():
		_ro_camera(delta)
		return
	if _orbit_on():
		_orbit_camera(delta)
		return
	# камера: назад вдоль взгляда, но не дальше стены
	var want := CFG.tp_distance
	var hp := head.global_position
	var back := head.global_transform.basis.z
	var side := head.global_transform.basis.x
	var target := hp + back * want + Vector3(0, CFG.tp_height, 0) + side * CFG.tp_side
	var q := PhysicsRayQueryParameters3D.create(hp, target)
	q.exclude = [player.get_rid()] + cam_exclude + _crown_through() + _house_through()
	q.collision_mask = SEE_MASK
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	var dist := want
	if not hit.is_empty():
		dist = maxf(0.3, hp.distance_to(hit["position"]) - 0.25)
	dist = _cam_inside(hp, target - hp, dist)
	tp_dist = dist if tp_dist <= 0.0 or dist < tp_dist else lerpf(tp_dist, dist, minf(1.0, delta * 4.0))
	var k := tp_dist / maxf(0.01, want)
	cam.position = head.global_transform.basis.inverse() * ((back * want + Vector3(0, CFG.tp_height, 0) + side * CFG.tp_side) * k + _ride_shift())
	# камера совсем близко — героя не рисуем, иначе он закроет экран
	tp_root.visible = tp_dist > 0.9

# ───── МУЗЫКА И ФОН ПО МЕСТУ ─────
# Что слышно вокруг героя, решает scripts/common/soundscape.gd; звуки и громкость — config/audio.tres.
var _snd: Soundscape

func _audio_ctx(delta: float) -> void:
	if _snd == null:
		_snd = Soundscape.new(self)
	_snd.tick(delta)

func _step_sound(at: Vector3) -> void:
	_ft_hero(at)      # след на песке и снегу (13j_steps.gd)
	if _snd != null:
		_snd.step(at)

# ───── F3: ЗАМЕР СКОРОСТИ ─────
const GPU_PROBE := preload("res://scripts/common/gpu_probe.gd")   # Shift+F3: что сколько стоит видеокарте
# Кадры в секунду, время кадра, вызовы отрисовки и что в коде дольше всего (среднее за полсекунды).
# Если на Mac где-то тормозит — нажми F3 и пришли скриншот: будет видно, что именно виновато.
# «видеокарта» и «подготовка» — средние за кадр. Встроенный счётчик времени кода сюда не годится: он показывает худший кадр
# за секунду и вместе с отрисовкой, поэтому «код» здесь — сумма наших замеров (_pf).
var _perf_on := false
var _perf := {}
var _perf_t := 0.0
var _perf_n := 0
var _perf_lbl: Label
var _perf_box: PanelContainer
var _perf_last := ""       # последний готовый замер: его копирует Cmd+C
var _perf_gpu := 0.0
var _perf_cpu := 0.0
var _perf_worst := 0.0

func _pf(name: String, t0: int) -> int:
	var t := Time.get_ticks_usec()
	if _perf_on:
		_perf[name] = int(_perf.get(name, 0)) + t - t0
	return t

func _perf_toggle() -> void:
	_perf_on = not _perf_on
	_perf.clear()
	_perf_n = 0
	_perf_t = 0.0
	_perf_us = Time.get_ticks_usec()
	_perf_phys = Engine.get_physics_frames()
	if _perf_lbl == null:
		var layer := CanvasLayer.new()
		layer.layer = 110   # над всем интерфейсом
		add_child(layer)
		_perf_box = GPU_PROBE.plate()
		_perf_box.position = Vector2(12, 12)
		_perf_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_perf_box)
		_perf_lbl = GPU_PROBE.text_in(_perf_box, 14)
		_perf_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_box.visible = _perf_on
	Gfx.measure(_perf_on)
	_perf_gpu = 0.0
	_perf_cpu = 0.0
	_perf_worst = 0.0
	_perf_last = ""
	_perf_lbl.text = "замер…"

# строки F3 для Shift+F3: вместе с замером видеокарты. Сам F3 после этого закрыт
func _perf_take() -> String:
	if not _perf_on:
		_perf_toggle()
		_perf_box.visible = false
	for i in 600:
		if _perf_last != "":
			break
		await get_tree().process_frame
	var out := _perf_last
	if _perf_on:
		_perf_toggle()
	return out

var _perf_us := 0          # когда был прошлый кадр
var _perf_phys := 0        # шагов физики к началу замера
var _perf_best := 0.0      # самый быстрый прогон пробы за всю игру, мкс

# Одна и та же маленькая работа: во сколько раз дольше она идёт, чем в лучший момент, во столько раз процессор сейчас медленнее.
# Большое число — виноват не код игры: процессор занят другой программой, перегрет или бережёт батарею
func _perf_probe() -> float:
	var us := INF
	for k in 3:
		var t := Time.get_ticks_usec()
		var x := 0
		for i in 4000:
			x = (x * 31 + i) & 65535
		us = minf(us, float(Time.get_ticks_usec() - t))
	us = maxf(us, 1.0)
	_perf_best = us if _perf_best <= 0.0 else minf(_perf_best, us)
	return us / _perf_best

func _perf_tick(_delta: float) -> void:
	if not _perf_on:
		return
	# по часам: delta движок урезает, когда кадров совсем мало
	var now := Time.get_ticks_usec()
	var delta := (now - _perf_us) / 1000000.0
	_perf_us = now
	_perf_n += 1
	_perf_t += delta
	_perf_worst = maxf(_perf_worst, delta)
	_perf_gpu += Gfx.gpu_ms()
	_perf_cpu += RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
	if _perf_t < 0.5:
		return
	var vp := get_viewport().get_viewport_rid()
	var vis := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var shd := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var awake := 0
	var shown := 0
	for e: Dictionary in enemies:
		if int(e.get("zz", 0)) == 0:
			awake += 1
		var en: Node3D = e["node"]
		if is_instance_valid(en) and en.visible:
			shown += 1
	var lines: Array[String] = []
	var code := 0.0
	for k: String in _perf:
		code += float(_perf[k]) / 1000.0 / _perf_n
	var ms := _perf_t * 1000.0 / _perf_n
	# Mac времени видеокарты не отдаёт: показываем, сколько кадр ждал её и экран
	var gpu := "видеокарта %.1f мс" % (_perf_gpu / _perf_n) if _perf_gpu > 0.01 else "ожидание видеокарты и экрана %.1f мс" % maxf(0.0, ms - code - _perf_cpu / _perf_n)
	lines.append("FPS %d   кадр %.1f мс (худший %.1f)" % [roundi(1000.0 / maxf(ms, 0.01)), ms, _perf_worst * 1000.0])
	lines.append("%s   подготовка %.1f мс   код %.1f мс" % [gpu, _perf_cpu / _perf_n, code])
	lines.append("мир %d   3D %d×%d   %s" % [MAP_W, roundi(get_viewport().get_visible_rect().size.x * get_viewport().get_screen_transform().get_scale().x * get_viewport().scaling_3d_scale),
		roundi(get_viewport().get_visible_rect().size.y * get_viewport().get_screen_transform().get_scale().y * get_viewport().scaling_3d_scale), RenderingServer.get_video_adapter_name()])
	lines.append("%s %d×%d%s\nпроцессор медленнее обычного в %.1f раза   физика %.1f шага на кадр" % [
		"полный экран" if get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN] else "окно", get_window().size.x, get_window().size.y,
		"" if get_window().has_focus() else " (не активно)", _perf_probe(), float(Engine.get_physics_frames() - _perf_phys) / _perf_n])
	_perf_phys = Engine.get_physics_frames()
	if bool(Gfx.value("steady")):
		lines.append("держать плавность: " + Gfx.steady_text())
	lines.append("отрисовка: %d вызовов (+%d тени), %d объектов, %d тыс. треугольников" % [
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, shd, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000])
	lines.append("видеопамять %d МБ   врагов: %d всего, %d видно, %d не спят" % [
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), enemies.size(), shown, awake])
	var ks := _perf.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return int(_perf[a]) > int(_perf[b]))
	for k: String in ks.slice(0, 6):
		lines.append("  %-30s %.2f мс" % [k, float(_perf[k]) / 1000.0 / _perf_n])
	_perf_last = "\n".join(lines)
	_perf_lbl.text = _perf_last + "\n" + ("Cmd+C — скопировать" if OS.get_name() == "macOS" else "Ctrl+C — скопировать")
	_perf.clear()
	_perf_n = 0
	_perf_t = 0.0
	_perf_gpu = 0.0
	_perf_cpu = 0.0
	_perf_worst = 0.0

# ───── ЛАЗАНИЕ ПО СКАЛАМ ─────
var _wall_push := 0.0         # сколько упирается в стену (зацеп через wall_climb_grab с)
var _wall_jump_cd := 0.0
var _wall_y0 := 0.0           # с какой высоты полез (выше wall_climb_max без верёвки не пускает)
var _mantle_t := 0.0
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO

func _wall_ray(from: Vector3, dir: Vector3, dist: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * dist)
	q.exclude = [player.get_rid()]
	q.collide_with_areas = false
	q.collision_mask = SEE_MASK   # по сетке не лезут: колючка
	return player.get_world_3d().direct_space_state.intersect_ray(q)

# стена перед героем: отвесная (нормаль почти горизонтальна) и выше ступеньки
func _wall_ahead(dir: Vector3) -> Dictionary:
	var p := player.global_position
	var h := _wall_ray(p + Vector3(0, 0.3, 0), dir, 0.75)
	if h.is_empty() or absf((h["normal"] as Vector3).y) > 0.55:
		return {}
	return h

func _wall_climb(hv: Vector3, move_in: Vector2, on_floor: bool, delta: float) -> bool:
	_wall_jump_cd = maxf(0.0, _wall_jump_cd - delta)
	if not CFG.wall_climb or riding or (not surface and not CFG.wall_climb_caves):
		wall_on = false
		return false
	var flat := Vector3(hv.x, 0, hv.z)
	if not wall_on:
		# зацеп: упираешься в стену (идёшь в неё) wall_climb_grab секунд, выносливости хватает
		var hit := _wall_ahead(flat.normalized()) if flat.length() > 0.5 else {}
		var n: Vector3 = hit.get("normal", Vector3.ZERO)
		n.y = 0.0
		if hit.is_empty() or stamina < 5.0 or _wall_jump_cd > 0.0 or flat.normalized().dot(-n.normalized()) < 0.6 \
				or _wall_ray(player.global_position + Vector3(0, 1.2, 0), -n.normalized(), 0.9).is_empty():   # низкий уступ — запрыгнешь и так
			_wall_push = 0.0
			return false
		if _wall_push <= 0.0 and not _wall_height_ok(-n.normalized()):   # высокая скала — нужна верёвка
			return false
		_wall_push += delta
		if _wall_push < CFG.wall_climb_grab and on_floor:
			return false
		wall_on = true
		_wall_y0 = player.global_position.y
		wall_n = n.normalized()
		vel_y = 0.0
		if CFG.text_popups:
			_popup(player.global_position + Vector3(0, 1.2, 0), "лезу", Color(0.9, 0.9, 1.0))
	# вылезание на край: короткий плавный подъём к найденной площадке
	if _mantle_t > 0.0:
		_mantle_t -= delta
		var k := 1.0 - clampf(_mantle_t / 0.35, 0.0, 1.0)
		player.global_position = _mantle_from.lerp(_mantle_to, k * k * (3.0 - 2.0 * k))
		player.velocity = Vector3.ZERO
		vel_y = 0.0
		fall_peak = player.global_position.y
		if _mantle_t <= 0.0:
			wall_on = false
			_wall_jump_cd = 0.3
		return true
	# висим: проверяем стену по нормали
	var hit2 := _wall_ahead(-wall_n)
	if hit2.is_empty() or (move_in.y < 0.0 and _wall_ray(player.global_position + Vector3(0, 0.9, 0), -wall_n, 0.8).is_empty()):
		# у головы стены нет — сверху площадка? Луч вниз чуть за краем
		var probe := player.global_position - wall_n * 0.7 + Vector3(0, 1.6, 0)
		var dn := _wall_ray(probe, Vector3.DOWN, 2.8)
		if not dn.is_empty() and (dn["normal"] as Vector3).y > 0.6 and move_in.y < 0.0:
			_mantle_from = player.global_position
			_mantle_to = (dn["position"] as Vector3) + Vector3(0, 0.95, 0)
			_mantle_t = 0.35
			return true
		if hit2.is_empty():
			wall_on = false
			_wall_push = 0.0
			return false
	var n2: Vector3 = hit2["normal"]
	n2.y = 0.0
	if n2.length() > 0.1:
		wall_n = wall_n.slerp(n2.normalized(), minf(1.0, delta * 8.0)).normalized()
	# отпустить: выносливость кончилась, S у самой земли, прыжок
	if stamina <= 0.0 or (on_floor and move_in.y > 0.0):
		wall_on = false
		_wall_jump_cd = 0.4
		return false
	var side := wall_n.cross(Vector3.UP).normalized()
	var up_in := -move_in.y
	if up_in > 0.0 and player.global_position.y - _wall_y0 > CFG.wall_climb_max and not _wall_height_ok(-wall_n):
		up_in = 0.0
	var v := Vector3.UP * up_in * CFG.wall_climb_speed + side * (-move_in.x) * CFG.wall_climb_side
	var moving := absf(up_in) > 0.1 or absf(move_in.x) > 0.1
	stamina = maxf(0.0, stamina - CFG.wall_climb_cost * float(call("_wx_climb_cost")) * delta * (1.0 if moving else 0.33))
	var slip := float(call("_wx_slip", delta))   # дождь: иногда соскальзываешь вниз (world «Погода» → climb_slip)
	if slip > 0.0:
		v = Vector3.DOWN * slip
	if jump_buf > 0.0:
		jump_buf = 0.0
		if up_in > 0.1 and stamina >= CFG.wall_climb_jump_cost * 0.5:
			stamina = maxf(0.0, stamina - CFG.wall_climb_jump_cost)
			v = Vector3.UP * CFG.wall_climb_speed * 3.0   # рывок вверх
		else:
			wall_on = false
			_wall_jump_cd = 0.5
			vel_y = CFG.jump_velocity * 0.8
			player.velocity = wall_n * 4.0 + Vector3(0, vel_y, 0)
			player.move_and_slide()
			return true
	vel_y = v.y
	player.velocity = v - wall_n * 0.6   # прижаться к стене
	player.move_and_slide()
	player.rotation.y = atan2(wall_n.x, wall_n.z)   # лицом к стене
	fall_peak = player.global_position.y   # с висящего — падение считается от места, где отпустил
	_flap_t = 0.0
	if moving:
		_step_d += delta * CFG.wall_climb_speed
		if _step_d > 1.0:
			_step_d = 0.0
			Audio.play("climb", player.global_position, -3.0)
	return true

# раскрытый зонтик в правой руке героя (вид от третьего лица): из кубиков, раскрывается за 0.2 с (umbrella_look.gd)
const UMB_HAND := Vector3(-0.30, 1.20, 0.30)   # где кулак, в осях tp_root (−x — правая рука, z — вперёд)
const UMB_TILT := Vector3(-0.09, 0.0, -0.10)   # купол чуть назад и к голове
var _umb_k := 0.0

# от запястья до кулака у героя с пальцами; у остальных — ноль
func _palm_off(model: Node) -> Vector3:
	var sk: Skeleton3D = model.get("skel")
	if sk == null or not VrmHero.on(sk):
		return Vector3.ZERO
	return (sk.get_node("VrmHero") as VrmHero).palm()

func _tp_umbrella(delta: float) -> void:
	var u := tp_root.get_node_or_null("Umbrella") as UmbrellaLook
	if _umb_riding():
		# за рулём зонтик над машиной или за кормой: его рисует 12f2_umbrella_ride.gd, рука только держит
		_umb_k = 0.0
		if u != null:
			u.visible = false
		var rider := tp_root.get_node_or_null("Model")
		if rider != null:
			var at := _umb_hand_at()
			rider.set("hold_k", 1.0 if at != Vector3.INF else 0.0)
			if at != Vector3.INF:
				rider.set("hold_at", at - _palm_off(rider))
		return
	var open := _umbrella_open() or _parasol_on()   # в жару раскрыт и просто в руке
	_umb_k = move_toward(_umb_k, 1.0 if open else 0.0, delta / 0.2)
	var model := tp_root.get_node_or_null("Model")
	if _umb_k <= 0.0:
		if u != null:
			u.visible = false
		if model != null:
			model.set("hold_k", 0.0)
		return
	if u == null:
		u = UmbrellaLook.new()
		u.name = "Umbrella"
		u.position = UMB_HAND
		u.rotation = UMB_TILT
		tp_root.add_child(u)
	# поменяли настройку на ходу — собрать заново
	var key := str([CFG.umbrella_radius, CFG.umbrella_cube, CFG.umbrella_up, CFG.umbrella_color, CFG.umbrella_glow_color, CFG.umbrella_glow])
	if String(u.get_meta("key", "")) != key:
		u.set_meta("key", key)
		u.build(CFG.umbrella_radius, CFG.umbrella_cube, 1.95 + CFG.umbrella_up - UMB_HAND.y, CFG.umbrella_color, CFG.umbrella_glow_color, CFG.umbrella_glow)
	u.visible = true
	# верхом: купол не проходит сквозь друзей за спиной
	var bow := 0.0
	u.position = UMB_HAND
	if riding and is_instance_valid(mount_node):
		var mx := Transform3D(Basis(Vector3.UP, mount_node.rotation.y), mount_node.global_position)
		var seat := _mount_rider()
		if not seat.is_empty():      # сидя рука ближе к плечу, чем у стоящего
			u.global_position = (seat["hips"] as Vector3) + mx.basis * Vector3(0.26, 0.66, -0.26)
		bow = _ur_tilt(mx.affine_inverse() * u.global_position, CFG.umbrella_radius, 1.95 + CFG.umbrella_up - UMB_HAND.y, UMB_BOW, delta)
	u.basis = Basis(Vector3.RIGHT, bow) * Basis.from_euler(UMB_TILT)
	u.pose(_umb_k)
	if model != null:
		model.set("hold_at", u.global_position - _palm_off(model))
		model.set("hold_k", _umb_k)
