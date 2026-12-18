extends "res://scripts/dungeon/13_hud.gd"
# ГЛУБИНЫ · подземелье · главный скрипт сцены: ввод и игровой цикл
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── ЭКРАНЫ И МЕНЮ ─────────────────────────

func _set_scr(s: String) -> void:
	scr = s
	inv_root.visible = s == "inv" or s == "shop"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if s == "play" else Input.MOUSE_MODE_VISIBLE

# переход в другую сцену (таверна, главное меню)
func _leave_to(scene_path: String) -> void:
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_save()
	get_tree().change_scene_to_file(scene_path)

func _go_settings() -> void:
	_set_scr("settings")
	_set_menu(["Чувствительность мыши: %.1f  (клик — больше)" % float(sv.get("sens", 1.0)),
		"Поле зрения: %d°  (клик — шире)" % int(sv.get("fov", 78.0)),
		"Полный экран: %s" % ("да" if bool(sv.get("full", false)) else "нет"), "Назад"], ["sens", "fov", "full", "back"])

func _go_pause() -> void:
	_set_scr("pause")
	dlg = ""
	_set_menu(["Продолжить", "Инвентарь", "Как играть", "Настройки", "Сдаться (вернуться в таверну)"], ["resume", "inv", "help", "settings", "quit"])

func _pick(i: int) -> void:
	if i < 0 or i >= menu.size():
		return
	var id := menu_ids[i]
	match scr:
		"settings":
			match id:
				"sens":
					var v := float(sv.get("sens", 1.0)) + 0.25
					sv["sens"] = 0.25 if v > 3.01 else v
				"fov":
					var fv := float(sv.get("fov", 78.0)) + 6.0
					sv["fov"] = 66.0 if fv > 102.0 else fv
				"full":
					sv["full"] = not bool(sv.get("full", false))
				"back":
					_save()
					_go_pause()
					return
			_apply_settings()
			_save()
			_go_settings()
		"help":
			_go_pause()
		"end":
			match id:
				"return": _leave_to(String(loc["return"]))
				"tavern": _leave_to(Game.SCENE_TAVERN)
				"title": _leave_to(Game.SCENE_MENU)
		"pause":
			match id:
				"resume": _set_scr("play")
				"inv": _open_inv(false)
				"help":
					_set_scr("help")
					_set_menu(["Назад"], ["back"])
				"settings":
					_go_settings()
				"quit":
					scr = "play"
					_end_run(false)

func _back() -> void:
	match scr:
		"end": _leave_to(String(loc.get("return", Game.SCENE_TAVERN)))
		"help": _go_pause()
		"settings":
			_save()
			_go_pause()
		"pause": _set_scr("play")

func _menu_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k := int((ev as InputEventKey).physical_keycode)
		if k >= KEY_1 and k <= KEY_9:
			_pick(k - KEY_1)
		elif k == KEY_ESCAPE:
			_back()
	if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mp := overlay.get_local_mouse_position()
		for i in rects.size():
			if rects[i].has_point(mp):
				_pick(i)
				return

# ───────────────────────── ВВОД ─────────────────────────

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: Key = (event as InputEventKey).physical_keycode
	if scr == "inv" or scr == "shop":
		if k == KEY_TAB or k == KEY_I or k == KEY_ESCAPE or (k == KEY_E and scr == "shop"):
			_close_inv()
			get_viewport().set_input_as_handled()
		elif k >= KEY_1 and k <= KEY_6:
			hot_sel = int(k - KEY_1)
			_recalc()
			_refresh_inv()
			get_viewport().set_input_as_handled()
		return
	if scr != "play":
		return
	if k == KEY_TAB or k == KEY_I:
		_open_inv(false)
		get_viewport().set_input_as_handled()
	elif k == KEY_ESCAPE:
		_go_pause()
		get_viewport().set_input_as_handled()
	elif k == KEY_Q:
		_quick_heal()
	elif k == KEY_V:
		_kick()
	elif k >= KEY_1 and k <= KEY_6:
		var n := int(k - KEY_1)
		var it: Dictionary = inv[n]
		if not it.is_empty() and (String(it["slot"]) == "heal" or String(it["slot"]) == "potion"):
			_drink(it)
		else:
			hot_sel = n
			_recalc()

func _quick_heal() -> void:
	for it: Dictionary in inv:
		if not it.is_empty() and String(it["slot"]) == "heal":
			_drink(it)
			return
	_say("Нет зелий лечения", 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if scr != "play" and scr != "inv" and scr != "shop":
		_menu_input(event)
		return
	if scr != "play":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: Key = (event as InputEventKey).physical_keycode
		if k == KEY_E:
			_interact()
		elif k == KEY_M:
			big_map = not big_map
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		player.rotate_y(-mm.relative.x * mouse_sens)
		head.rotate_x(-mm.relative.y * mouse_sens)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-80), deg_to_rad(80))
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			hot_sel = posmod(hot_sel + (1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), HOTBAR)
			_recalc()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_attack()

# ───────────────────────── ГЛАВНЫЙ ЦИКЛ ─────────────────────────

func _physics_process(delta: float) -> void:
	_t += delta
	dchars += delta * 55.0
	banner_t = maxf(0.0, banner_t - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 1.5)
	gold_flash = maxf(0.0, gold_flash - delta * 2.0)
	relic_flash = maxf(0.0, relic_flash - delta * 1.5)
	shake = maxf(0.0, shake - delta * 2.0)
	focus_t = maxf(0.0, focus_t - delta)
	for i in range(torch_lights.size()):
		if is_instance_valid(torch_lights[i]):
			torch_lights[i].light_energy = 1.7 + sin(_t * 9.0 + float(i) * 1.7) * 0.2 + sin(_t * 23.0 + float(i)) * 0.1
	if world_root.get_child_count() > 0:
		_update_fx(delta)
	if scr != "play":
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
	if not compass_on and floor_time > 50.0:
		compass_on = true
		_say("Чутьё подсказывает дорогу: стрелка вверху показывает путь к выходу.", 3.5)
	# падение в пропасть
	if falling > 0.0:
		falling += delta
		player.position.y = 1.0 - falling * falling * 18.0
		cam.rotation.z = falling * 0.6
		if falling > 0.6:
			cam.rotation.z = 0.0
			_fall_through()
		return
	env.fog_density = 0.035 + (0.25 if timed.has("blind") else 0.0)
	lantern.light_energy = 0.4 if timed.has("blind") else 1.5

	var sh := _shield()
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	guard_break = maxf(0.0, guard_break - delta)
	var want_block := (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and captured) or Input.is_physical_key_pressed(KEY_F)
	want_block = want_block and not sh.is_empty() and guard_break <= 0.0 and swing_t < 0.3
	if want_block and not blocking:
		block_t = 0.0
	blocking = want_block
	if blocking:
		block_t += delta
	attack_cd = maxf(0.0, attack_cd - delta)
	iframes = maxf(0.0, iframes - delta)
	block_vis = maxf(0.0, block_vis - delta * 4.0)

	var move_in := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if timed.has("confuse"):
		move_in = -move_in
	var fwd := _look_flat()
	var right := player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var wish := fwd * (-move_in.y) + right * move_in.x
	if wish.length() > 1.0:
		wish = wish.normalized()
	var spd := MOVE_SPEED * (1.0 + speed_bonus)
	var pc := _cell_of(player.global_position)
	var in_pool := _inb(pc.x, pc.y) and pool_map.size() > 0 and pool_map[_idx(pc.x, pc.y)] == 1
	var pn: String = theme.get("pn", "")
	if in_pool and (pn == "вода" or pn == "чернила"):
		spd *= 0.6
	if timed.has("slowed"):
		spd *= 0.6
	var sprinting := Input.is_physical_key_pressed(KEY_SHIFT) and wish.length() > 0.1 and stamina > 1.0 and not blocking and move_in.y != 0.0
	if sprinting:
		spd *= SPRINT_MULT
		if not bool(S.get("feather", false)):
			stamina = maxf(0.0, stamina - SPRINT_COST * delta)
	elif blocking:
		spd *= float(sh["slow"])
	var regen := STAMINA_REGEN + stam_regen_bonus
	if blocking:
		regen *= 0.35
	if not sprinting and attack_cd <= 0.0:
		stamina = minf(MAX_STAMINA, stamina + regen * delta)
	var mr := MANA_REGEN + float(S.get("mregen", 0.0)) * 3.0 + (8.0 if timed.has("mana") else 0.0)
	mana = minf(max_mana, mana + mr * delta)
	var bfov := float(sv.get("fov", 78.0))
	cam.fov = lerpf(cam.fov, bfov + 6.0 if sprinting else bfov, delta * 6.0)
	# лужи: лава/кислота/пустота жгут
	if in_pool and (pn == "лава" or pn == "кислота" or pn == "пустота"):
		pool_tick -= delta
		if pool_tick <= 0.0:
			pool_tick = 0.6
			_hurt_player(2.0 + float(floor_level), player.global_position - fwd, {}, false)
			if scr != "play":
				return
			if pool_hint_t <= 0.0:
				_say("Осторожно: %s жжётся!" % pn, 1.5)
				pool_hint_t = 12.0
	pool_hint_t = maxf(0.0, pool_hint_t - delta)

	knock = knock.move_toward(Vector3.ZERO, 14.0 * delta)
	player.velocity = wish * spd + knock
	player.move_and_slide()
	player.position.y = 1.0
	if _tile(_cell_of(player.global_position)) == CHASM:
		falling = 0.001
		knock = Vector3.ZERO
		_say("А-а-а!..", 1.0)
		return
	var moving := wish.length() * (spd / MOVE_SPEED)
	bob += delta * 7.5 * moving
	cam.position = Vector3(cos(bob * 0.5) * 0.025 * minf(moving, 1.5), absf(sin(bob * 0.5)) * 0.06 * minf(moving, 1.5),
		0.0) + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.12

	if captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_attack()
	if swing_pending and swing_t < 0.78:
		swing_pending = false
		_do_melee_hit()
	swing_t = maxf(0.0, swing_t - delta * 2.2)

	_update_flow(delta)
	_update_enemies(delta)
	if scr != "play":
		return
	_update_projectiles(delta)
	_update_pickups(delta)
	_update_barrels(delta)
	_update_traps(delta)
	if scr != "play":
		return
	_update_traps2(delta)
	_update_hazards(delta)
	_update_hunts(delta)
	if scr != "play" or falling > 0.0:
		return
	_update_orbs(delta)
	cur_interact = _find_interact()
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

func _process(_d: float) -> void:
	if scr == "play" or scr == "pause":
		_layout_hud()
	if inv_root.visible and held_icon.visible:
		held_icon.position = inv_root.get_local_mouse_position() - Vector2(22, 22)
	if inv_root.visible and (not held.is_empty()) != held_icon.visible:
		held_icon.texture = _item_tex(held)
		held_icon.visible = not held.is_empty()
	overlay.queue_redraw()
