extends "res://scripts/dungeon/13c_menu.gd"
# ГЛУБИНЫ · подземелье · КОЛЕСО ДЕЙСТВИЙ (config/wheel.tres, WheelDef)
# Цепочка файлов: 01_data → … → 13b2_news → 13c_menu → 13d_wheel → dungeon.gd (каждый расширяет предыдущий).
#
# Клавишу держат — время почти стоит, мышь выбирает, а не крутит камеру; отпустили — выбранное сделано.
# Колесо само ничего не умеет: оно зовёт те же функции, что и клавиши. Новый пункт — строка в _wheel_camp, _wheel_friends,
# _wheel_cargo или _wheel_things. Рисует scripts/ui/action_wheel.gd.
# Пункт: {part — часть колеса, at — место в части (−1 — по порядку от середины), title, text, icon, n — сколько (0 — не писать), now — в руке или достано, act}

const WHEEL_FILE := "res://config/wheel.tres"
const WHEEL_REACH := 100.0     # дальше от середины мышь не уходит, px: назад к середине возвращаться недолго

var wheel_on := false
var wheel_ui: ActionWheel
var _wheel_d: WheelDef
var _wheel_items: Array[Dictionary] = []
var _wheel_aim := Vector2.ZERO
var _wheel_sel := -1
var _wheel_mute := false       # колесо закрыли кнопкой мыши: пока её не отпустят, это не удар и не щит
var _wheel_md := ""
var _wheel_hot_t := 0.0
const WHEEL_LATE := 130        # колесо появляется чуть позже, чтобы короткое нажатие им не мигало, мс
var _wheel_ms := 0
var _wheel_shown := false
var _wheel_was := false        # что-то уже выбирали: отпустить у середины — передумать, а не позвать друга

func _wheel() -> WheelDef:
	if _wheel_d == null:
		_wheel_d = load(WHEEL_FILE) as WheelDef if ResourceLoader.exists(WHEEL_FILE) else WheelDef.new()
	return _wheel_d

# ───── ВВОД ─────

# true — событие забрало колесо. Зовёт _input в dungeon.gd раньше всех остальных
func _wheel_input(ev: InputEvent) -> bool:
	var ke := ev as InputEventKey
	var own := ke != null and _wheel().key != "" and ke.physical_keycode == _key_code(_wheel().key)
	if not wheel_on:
		if not own or not ke.pressed or ke.echo or not _wheel().enabled or scr != "play" or big_map or player_hp <= 0.0 or falling > 0.0:
			return false
		_wheel_open()
		return true
	if ev is InputEventMouseMotion:
		# колеса ещё не видно: палец на тачпаде дрогнул или крутит камеру — это не выбор
		if not _wheel_shown:
			return false
		_wheel_aim = (_wheel_aim + (ev as InputEventMouseMotion).relative * _wheel().mouse).limit_length(WHEEL_REACH)
		_wheel_look()
		return true
	if ev is InputEventMouseButton:
		# тачпад: двумя пальцами прокрутили — это не нажатие
		if ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_wheel_mute = true
			_wheel_close(ev.button_index == MOUSE_BUTTON_LEFT)
		return true
	if ke == null:
		return false
	if own:
		if not ke.echo and ke.pressed != _wheel().hold:
			_wheel_close(true)
		return true
	if ke.pressed and ke.physical_keycode == KEY_ESCAPE:
		_wheel_close(false)
	return ke.pressed   # остальные клавиши ждут, пока колесо закроют; ходьбу читают по зажатым

func _wheel_open() -> void:
	_wheel_items = _wheel_list()
	_wheel_aim = Vector2.ZERO
	_wheel_sel = -1
	wheel_on = true
	_wheel_ms = Time.get_ticks_msec()
	_wheel_shown = false
	_wheel_was = false
	if not _wheel_taps():
		_wheel_show()

func _wheel_show() -> void:
	_wheel_shown = true
	if wheel_ui == null:
		wheel_ui = ActionWheel.new()
		hud_ui.get_parent().add_child(wheel_ui)
	wheel_ui.arcs = _wheel_arcs()
	wheel_ui.open(_wheel(), _wheel_items, CFG.ui_glass)
	Audio.play("ui_open", null, -8.0)
	_wheel_time()

func _wheel_close(take: bool) -> void:
	wheel_on = false
	var tap := take and _wheel_sel < 0 and not _wheel_was and _wheel_taps() and Time.get_ticks_msec() - _wheel_ms < _wheel().tap * 1000.0
	if _wheel_shown:
		wheel_ui.hide()
	_wheel_time()
	if take and _wheel_sel >= 0 and scr == "play" and player_hp > 0.0:
		(_wheel_items[_wheel_sel]["act"] as Callable).call()
	_wheel_items = []
	_wheel_sel = -1
	if tap and scr == "play" and player_hp > 0.0:
		_ask_again()

# короткое нажатие зовёт выбранного друга (12n4h_friend_ask.gd)
func _wheel_taps() -> bool:
	return _wheel().hold and _crd().ask_tap and _wheel().parts.has("friends") and not driving and not _ask_list().is_empty()

func _wheel_look() -> void:
	var was := _wheel_sel
	_wheel_sel = -1
	if _wheel_aim.length() >= _wheel().dead:
		var best := INF
		for i in _wheel_items.size():
			var off := absf(angle_difference(_wheel_aim.angle(), float(_wheel_items[i]["a"])))
			if off < best and off < float(_wheel_items[i]["half"]) + deg_to_rad(8.0):
				best = off
				_wheel_sel = i
	_wheel_was = _wheel_was or _wheel_sel >= 0
	if _wheel_sel != was:
		wheel_ui.choose(_wheel_sel)
		if _wheel_sel >= 0:
			Audio.play("ui_click", null, -12.0)

func _wheel_tick(delta: float) -> void:
	_wheel_hot(delta)
	if _wheel_mute and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_wheel_mute = false
	if not wheel_on:
		return
	if not _wheel_shown and Time.get_ticks_msec() - _wheel_ms >= WHEEL_LATE:
		_wheel_show()
	# окно игры потеряло клавиатуру, открылся разговор, героя убили — колесо закрывается само
	if scr != "play" or player_hp <= 0.0 or (_wheel().hold and not Input.is_physical_key_pressed(_key_code(_wheel().key) as Key)):
		_wheel_close(false)

# ───── ВРЕМЯ, МЫШЬ, ПРИЦЕЛ ─────

func _wheel_time() -> void:
	if hitstop_until == 0 and not get_tree().paused:
		Engine.time_scale = _time_base()

func _time_base() -> float:
	return _wheel().slow if wheel_on and _wheel_shown else super()

func _hero_k() -> float:
	return 1.0 if wheel_on else super()

# удары, щит и камера мышь не слышат
func _mouse_game() -> bool:
	return super() and not wheel_on and not _wheel_mute

# натянутый лук и замах броска колесо отпускает без выстрела
func _aim_free() -> bool:
	return super() and not wheel_on

# ───── ЧТО В КОЛЕСЕ ─────

func _wheel_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var parts := _wheel().parts
	if parts.has("things") and not driving:
		out.append_array(_wheel_things())
	if parts.has("camp"):
		out.append_array(_wheel_camp())
	if parts.has("friends"):
		out.append_array(_wheel_friends())
	if parts.has("cargo"):
		out.append_array(_wheel_cargo())
	if parts.has("friends"):
		out.append_array(_wheel_asks())
	var arcs := _wheel_arcs()
	for part: String in arcs:
		var p: Array = arcs[part]
		var mine := out.filter(func(e: Dictionary) -> bool: return e["part"] == part)
		var free := int(p[2]) == 0
		var n: int = maxi(1, mine.size()) if free else int(p[2])
		var step := minf(float(p[1]) / float(n), 24.0)
		for i in mine.size():
			var at: int = i if free else int(mine[i]["at"])
			mine[i]["a"] = deg_to_rad(float(p[0]) + (float(at) - float(n - 1) * 0.5) * step)
			mine[i]["half"] = deg_to_rad(step * 0.5)
	return out

func _wheel_do(part: String, at: int, title: String, text: String, icon: Texture2D, act: Callable, n := 0, now := false) -> Dictionary:
	return {"part": part, "at": at, "title": title, "text": text, "icon": icon, "act": act, "n": n, "now": now}

func _wheel_pic(nm: String) -> Texture2D:
	return IconVox.icon([nm], {}, null)

# стоит на земле и руки свободны
func _wheel_stand() -> bool:
	return not driving and not riding and not climbing and not wall_on and not rope_on and not swimming and player.is_on_floor()

func _wheel_camp() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _wheel_stand():
		return out
	# места идут по кругу от низа к левому краю
	if CFG.sit_enabled:
		out.append(_wheel_do("camp", 0, "Встать" if sitting else "Сесть", "" if sitting else "Отдохнуть и осмотреться", _wheel_pic("do_sit"), _sit_toggle, 0, sitting))
	if world_on and torches > 0:
		out.append(_wheel_do("camp", 1, "Факел", "Воткнуть перед собой", _wheel_pic("torch"), _place_light.bind("torch"), torches))
	var cost := _wdef().campfire_cost
	if world_on and not _fire_near().is_empty():
		out.append(_wheel_do("camp", 2, "Сложить костёр", "Погасить и забрать с собой", _wheel_pic("do_fire"), _fire_key))
	elif world_on and _mat_count(FIRE_KIT) > 0:
		out.append(_wheel_do("camp", 2, "Костёр", "Поставить перед собой", _wheel_pic("do_fire"), _fire_key, _mat_count(FIRE_KIT)))
	elif world_on and torches >= cost:
		out.append(_wheel_do("camp", 2, "Костёр", "Уйдёт факелов: %d из %d" % [cost, torches], _wheel_pic("do_fire"), _fire_key))
	if world_on and surface and _camp().tent_on:
		var near := _tent_near()
		if near or tent_at.is_empty() or _camp().tent_anywhere:
			var need := tent_at.is_empty() and _nt_tent_craft()   # палатку мастерят (config/night_turn.tres)
			var have := _mat_count(NT_TENT) if need else 0
			out.append(_wheel_do("camp", 3, "Свернуть палатку" if near else "Палатка", "" if near else ("Сначала сделай её на вкладке «Крафт»" if need and have == 0 else "Поставить перед собой, на ровном месте"), _wheel_pic("do_tent"), _tent_key, have))
	if _dom_tab_on() and surface:
		out.append(_wheel_do("camp", 4, _domd().title, "Построить, пристроить, обставить", _wheel_pic("do_home"), _dom_open))
	return out

func _wheel_friends() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _fj_at_home() and not driving and not riding:
		out.append(_wheel_do("friends", 1, "Дела друзей", "Огород, стройка, сбор или просто рядом", _wheel_pic("treat"), _fj_open))
	elif world_on and surface and _crd().enabled and not driving and not riding and not swimming \
			and (_cr_food(null) != "" or cr_wild.any(func(c: Dictionary) -> bool: return _cr_food(c["def"]) != "")):
		out.append(_wheel_do("friends", 1, "Бросить угощение", "Дикое существо придёт на запах", _wheel_pic("treat"), _cr_lure))
	if (world_on and _crd().enabled) or _pd().bestiary:
		out.append(_wheel_do("friends", 0, "Бестиарий", "Кого встретила и кто идёт с тобой", _wheel_pic("do_album"), _open_album))
	if _wd_pow("bell") != null and surface:
		out.append(_wheel_do("friends", 2, _wd_pow("bell").title, "Гости расходятся" if bell_t > 0.0 else "Позвать всех, с кем дружишь", _wheel_pic(_wd_pow("bell").icon), _bell_ring, 0, bell_t > 0.0))
	return out

func _wheel_arcs() -> Dictionary:
	return ActionWheel.arcs_for(0 if driving or not _wheel().parts.has("friends") else _ask_list().size(), not cargo.is_empty() and _dlv_on())

# большие умения друзей
func _wheel_asks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if driving:
		return out
	var pick := _ask_picks()
	var who := _ask_who(_ask_list())
	for f: Dictionary in _ask_list():
		var id: String = f["id"]
		var t := _ask_def(id)
		var no := _ask_no(f)
		var e := _wheel_do("asks", -1, t.title, _cr_name(id) + (": " + no if no != "" else ""), _fh_face(f), (_ask_pick if pick else _ask_do).bind(id), 0, pick and id == who)
		e["rest"] = _ask_ready(id)
		e["dim"] = no != "" and not pick
		out.append(e)
	return out

func _wheel_cargo() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if cargo.is_empty() or not _dlv_on():
		return out
	if surface and _wheel_stand():
		out.append(_wheel_do("cargo", 1, "Поставить посылку", "На землю перед собой", _cargo_icon(_cargo_def(cargo)), _cargo_put, _cargos().size() if cargo_more.size() > 0 else 0))
	if not cargo_more.is_empty():
		var c: Dictionary = cargo_more[0]
		out.append(_wheel_do("cargo", 0, "Сначала другая", "%s, %s" % [_cargo_def(c).title, _dlv_place(c)], _wheel_pic("do_next"), _cargo_next))
	return out

func _wheel_things() -> Array[Dictionary]:
	var by := {"weapon": [], "umbrella": [], "rope": [], "hook": [], "glow": [], "bomb": [], "board": [], "lantern": [], "food": []}
	for i in inv.size():
		var it: Dictionary = inv[i]
		if it.is_empty():
			continue
		var slot := String(it["slot"])
		var row: Array = by.get("food" if slot == "heal" or slot == "potion" or _mat_eats(it) else slot, [])
		if not by.values().any(func(r: Array) -> bool: return is_same(r, row)):
			continue
		# две стопки одного и того же — один пункт
		if slot != "weapon":
			var same := row.filter(func(e: Dictionary) -> bool: return e["title"] == _iname(it))
			if not same.is_empty():
				same[0]["n"] += int(it.get("count", 1))
				same[0]["now"] = same[0]["now"] or i == hot_sel
				continue
		var eat: bool = is_same(row, by["food"]) and _wheel().eat_now
		row.append(_wheel_do("things", -1, _iname(it), _wheel_about(it), _item_icon(it), _wheel_eat.bind(it) if eat else _board_toggle if slot == "board" else _lamp_toggle if slot == "lantern" else _wheel_hand.bind(it),
			int(it.get("count", 1)) if it.has("count") else 0, (i == hot_sel and not cleaner_out) or (slot == "board" and board_on) or (slot == "lantern" and _lamp_lit())))
	var out: Array[Dictionary] = []
	var arms: Array = by["weapon"]
	# в руке — всегда в колесе, даже если оружия больше, чем помещается
	var held := arms.filter(func(e: Dictionary) -> bool: return e["now"])
	arms = arms.slice(0, _wheel().weapons)
	if not held.is_empty() and not arms.has(held[0]):
		arms[-1] = held[0]
	out.append_array(arms)
	for k: String in ["board", "lantern", "umbrella", "rope", "hook", "glow", "bomb"]:
		if (k == "umbrella" and not CFG.umbrella) or (k == "glow" and not _glow_def().enabled) or (k == "board" and not _board_def().enabled) or (k == "lantern" and not _lamp_def().enabled):
			continue
		out.append_array(by[k])
	if _cleaner_has() and surface and not riding:
		out.append(_wheel_do("things", -1, "Убрать очиститель" if cleaner_out else "Очиститель", "" if cleaner_out else "Левая кнопка смывает мазут", _wheel_pic("cleaner"), _cleaner_toggle, 0, cleaner_out))
	if _wd_pow("mushroom") != null and not riding:
		out.append(_wheel_do("things", -1, _wd_pow("mushroom").title, "Бросить, куда смотришь: прирастёт и подбросит", _wheel_pic(_wd_pow("mushroom").icon), _shroom_throw))
	if _wd_pow("mirror") != null and (_wheel_stand() or mirror_t > 0.0):
		out.append(_wheel_do("things", -1, _wd_pow("mirror").title, _mirror_text(), _wheel_pic(_wd_pow("mirror").icon), _mirror_use))
	out.append_array((by["food"] as Array).slice(0, _wheel().foods))
	return out

func _wheel_about(it: Dictionary) -> String:
	match String(it["slot"]):
		"weapon":
			match String(it.get("type", "melee")):
				"bow":
					return "Зажми левую кнопку, прицелься, отпусти" + ("" if it.has("noammo") else ". Стрел: %d" % _arrow_count())
				"builder":
					return "Строить и убирать кубики"
			return "Урон %s" % _num(float(it.get("dmg", 0.0)))
		"umbrella": return "Держи F — раскроется"
		"lantern": return "Погасить" if bool(it.get("lit", false)) else "Зажечь: греет и топит лёд"
		"hook": return "Зажми левую кнопку, прицелься в камень, отпусти"
		"rope": return "У обрыва или скалы, левая кнопка"
		"glow", "bomb": return "Левая кнопка бросает"
		"heal": return "Выпить: HP +%d%%" % roundi(CFG.heal_potion * 100.0)
		"potion": return "Выпить"
		"food":
			var r := _recipe(String(it.get("id", "")))
			return _food_text(r) if r != null else ""
		"mat":
			return _food_text(_recipe("raw:" + String(it.get("id", "")))) if _mat_eats(it) else ""
	return ""

func _wheel_eat(it: Dictionary) -> void:
	if inv.any(func(x: Dictionary) -> bool: return is_same(x, it)):
		_drink(it)

func _dusk_text() -> String:
	return "Темнеет. Держи %s: там палатка, костёр и факел (%d)" % [_wheel().key, torches] if _wheel().enabled and not _nt_on() else super()

# взять в руку. Из рюкзака вещь переходит в нижний ряд: на свободное место или вместо той, что в руке (та ложится в рюкзак)
func _wheel_hand(it: Dictionary) -> void:
	for i in inv.size():
		if not is_same(inv[i], it):
			continue
		if cleaner_out:
			_cleaner_toggle()
		if i < HOTBAR:
			hot_sel = i
		else:
			var to := inv.slice(0, HOTBAR).find({})
			if to < 0:
				to = hot_sel
			inv[i] = inv[to]
			inv[to] = it
			hot_sel = to
		_recalc()
		Audio.play("pickup", player.global_position, -10.0)
		return

# wheel.tres поменяли при запущенной игре
func _wheel_hot(delta: float) -> void:
	_wheel_hot_t += delta
	if _wheel_hot_t < 1.0:
		return
	_wheel_hot_t = 0.0
	if not OS.has_feature("editor") or not FileAccess.file_exists(WHEEL_FILE):
		return
	var md := FileWatch.md5(WHEEL_FILE)
	if _wheel_md != "" and md != _wheel_md:
		var nd := Game.reread(WHEEL_FILE) as WheelDef
		if nd != null:
			_wheel_d = nd
	_wheel_md = md
