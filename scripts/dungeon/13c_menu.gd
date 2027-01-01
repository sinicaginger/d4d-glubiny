extends "res://scripts/dungeon/13b3_ink.gd"
# ГЛУБИНЫ · подземелье · МЕНЮ С ВКЛАДКАМИ (Tab) и окно «Посылки»
# Цепочка файлов: 01_data → … → 13_hud → 13b_voxel_sprites → 13b2_news → 13b3_ink → 13c_menu → dungeon.gd (каждый расширяет предыдущий).
#
# Окна остались теми же, что были (рюкзак, задания, развитие, бестиарий, карта): над ними полоса вкладок
# scenes/ui/menu_tabs.tscn, она закрывает одно окно и открывает другое. Какие вкладки, в каком порядке и как называются —
# game_config «Интерфейс» → «Меню с вкладками». Своя клавиша окна (J, K, M…) открывает меню сразу на нём.
# Торговец, доска заданий, разговор с жителем, котелок у костра и кузнец — не меню: у них полосы нет.

const CARGO_UI := "res://scenes/ui/cargo_panel.tscn"
const MENU_UI := "res://scenes/ui/menu_tabs.tscn"
var menu_ui: Control
var cargo_ui: Control
var _menu_last := "inv"

# ───── ЧТО ОТКРЫТО ─────

# вкладка, которая сейчас открыта; "" — меню закрыто или открыто окно не из него
func _menu_now() -> String:
	if not CFG.menu_on or Game.menu_bg:
		return ""
	match scr:
		"inv", "prog", "album", "cargo":
			return scr
		"quests":
			return "" if _quest_at_board or _quest_npc != "" else "quests"
		"craft":
			return "craft" if _craft_view else ""
		"play":
			return "map" if big_map else ""
	return ""

# есть ли такая вкладка: стоит в списке, и окну есть что показать
func _menu_has(id: String) -> bool:
	if not CFG.menu_on or not CFG.menu_tabs.has(id):
		return false
	match id:
		"inv", "map":
			return true
		"cargo":
			return world_on and _dlv_on()
		"quests":
			return quest_ui != null and _quests_on()
		"prog":
			return _pd().enabled and (_lv_on() or _skills_on())   # без уровней очков нет, показывать нечего
		"album":
			return (world_on and _crd().enabled) or _pd().bestiary
		"craft":
			return world_on and [0, 1, 2].any(func(t: int) -> bool: return _craft_tab_on(t))
	return false

func _menu_ids() -> Array:
	return CFG.menu_tabs.keys().filter(func(id: String) -> bool: return _menu_has(id))

# докуда сверху занято вкладками: окна встают ниже
func _menu_top() -> float:
	return menu_ui.call("bottom") if menu_ui != null and (_menu_now() != "" or _menu_warming) else 0.0

var _menu_warming := false
var _menu_warm_done := false

# окна меню собираются заранее, пока на экране загрузка: первое открытие такое же быстрое, как остальные
func _menu_warm() -> void:
	if _menu_warm_done or not surface or not CFG.menu_on or Game.nature_only() or try_biome != null or player == null:
		return
	_menu_warm_done = true
	_menu_make("inv")
	menu_ui.hide()
	_menu_warming = true
	if _li_on() and tp_on:
		if tp_root == null or not is_instance_valid(tp_root) or tp_root.get_parent() != world_root:
			call("_tp_build")   # сам герой: кадр всё равно собрал бы его следующим
		_li_layout(true)
		_li_hero()
		if _li_vp != null:
			_li_vp.render_target_update_mode = SubViewport.UPDATE_ONCE   # видеокарта готовит краски героя тоже сейчас
	if _menu_has("craft"):
		_craft_ui_make()
	if _menu_has("album"):
		_album_make()
		album_ui.hide()
		album_ui.call("fill")
	_menu_warming = false

# полоса видна ровно тогда, когда открыто меню; зовётся после смены окна и каждый кадр (карта открывается без смены окна)
func _menu_sync() -> void:
	_news_look()
	var at := _menu_now()
	if at == "":
		if menu_ui != null:
			menu_ui.hide()
		hud_ui.offset_top = 0.0
		return
	_menu_make(at)
	_menu_last = at
	menu_ui.show()
	var bars := hud_ui.get_node("%Bars") as Control
	hud_ui.offset_top = 0.0 if menu_ui.call("clear_of", bars.position.x + bars.size.x) else _menu_top() - 10.0   # полоски там же, где в игре; тесно — под вкладками
	if at != "map":
		hud_ui.modulate.a = 1.0 if at == "inv" else 0.0   # с рюкзаком игра может идти — здоровье видно; остальным окнам полоски мешают

func _menu_make(at: String) -> void:
	if menu_ui == null:
		var top := CanvasLayer.new()
		top.layer = 11   # выше окон (Menus — 10)
		add_child(top)
		menu_ui = (load(MENU_UI) as PackedScene).instantiate()
		top.add_child(menu_ui)
		menu_ui.connect("picked", _menu_go)
	var names := CFG.menu_tabs
	if _craft().menu_on and names.has("craft"):
		names = names.duplicate()
		names["craft"] = _craft().menu_title
	menu_ui.call("put", _menu_ids(), names, at, CFG.key_menu_prev, CFG.key_menu_next,
		menu_new.keys() if _newsd().enabled and _newsd().dots else [], _newsd().dot_color)

# ───── ПЕРЕКЛЮЧЕНИЕ ─────

func _menu_go(id: String) -> void:
	var was := _menu_now()
	if id == was or not _menu_has(id):
		return
	match was:
		"inv":
			_held_back()
		"prog", "album", "quests", "cargo":
			_hero_save()   # окна сохраняют героя, когда закрываются
	big_map = false
	match id:
		"inv":
			_open_inv(false)
		"cargo":
			_open_cargo()
		"quests":
			_open_quests(1, false)
		"prog":
			_open_prog()
		"album":
			_open_album()
		"craft":
			_craft_open(false, true)
		"map":
			_set_scr("play")
			big_map = true
			Input.mouse_mode = _mouse_play_mode()
	if was != "" and id != "map":
		Audio.play("ui_open")
	_menu_sync()

func _menu_close() -> void:
	match _menu_now():
		"inv":
			_close_inv()
		"cargo":
			_close_cargo()
		"quests":
			_close_quests()
		"prog":
			_close_prog()
		"album":
			_close_album()
		"craft":
			_craft_close()
		"map":
			big_map = false
			Input.mouse_mode = _mouse_play_mode()
	_menu_sync()

# true — клавиша была для меню
func _menu_key(k: int) -> bool:
	var at := _menu_now()
	if at == "":
		if scr != "play" or k != KEY_TAB or not CFG.menu_on:
			return false
		var id := _news_goto()
		if id == "" or not _menu_has(id):
			id = _menu_last if CFG.menu_remember and _menu_has(_menu_last) else "inv"
		if not _menu_has(id):
			var ids := _menu_ids()
			if ids.is_empty():
				return false
			id = ids[0]
		_menu_go(id)
		return true
	if k == KEY_ESCAPE and (at == "album" and album_ui.call("back") or at == "craft" and craft_ui.back()):
		return true   # со страницы зверя или вещи — назад к карточкам
	if k == KEY_TAB or k == KEY_ESCAPE:
		_menu_close()
		return true
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return false   # пишут имя друга
	var own := {KEY_I: "inv", KEY_J: "quests", KEY_K: "prog", KEY_M: "map", _key_code(_crd().key_album): "album"}
	if own.has(k):
		if own[k] == at:
			_menu_close()
		else:
			_menu_go(own[k])
		return true
	var step := int(k == _key_code(CFG.key_menu_next)) - int(k == _key_code(CFG.key_menu_prev))
	if step != 0:
		var ids := _menu_ids()
		if not ids.is_empty():
			_menu_go(ids[posmod(ids.find(at) + step, ids.size())])
		return true
	return false

# на карте в меню нужен курсор — нажимать вкладки
func _mouse_play_mode() -> Input.MouseMode:
	return Input.MOUSE_MODE_VISIBLE if _menu_now() == "map" else super()

# ───── ОКНО «ПОСЫЛКИ» ─────

var _cargo_rows: Array = []   # сами посылки, в том же порядке, что в списке окна

func _open_cargo() -> void:
	if cargo_ui == null:
		cargo_ui = (load(CARGO_UI) as PackedScene).instantiate()
		pause_ui.get_parent().add_child(cargo_ui)
		cargo_ui.hide()
		cargo_ui.connect("lead", func(i: int) -> void:
			_cargo_lead(_cargo_rows[i])
			_hero_save()
			_cargo_list())
		cargo_ui.connect("picked", func(i: int) -> void: cargo_ui.call("detail", _cargo_page(_cargo_rows[i])))
		cargo_ui.connect("closed", _close_cargo)
	_set_scr("cargo")
	_cargo_list()
	cargo_ui.show()

func _close_cargo() -> void:
	_set_scr("play")
	_hero_save()

# своя посылка, которую поставили на землю или выронили
func _cargo_mine(c: Dictionary) -> bool:
	return c.has("from") and not c.has("drop")

func _cargo_list() -> void:
	var d := _dlv()
	_cargo_rows = _cargos() + cargo_ground.filter(_cargo_mine)
	var names := _cargo_rows.map(func(c: Dictionary) -> String:
		return "%s · %d%%" % [_cargo_def(c).title, int(ceilf(float(c["hp"])))])
	var n := _cargos().size()
	var info := "Несёшь %d из %d" % [n, d.carry_n]
	if n > 0:
		var kg := 0.0
		for c: Dictionary in _cargos():
			kg += _cargo_def(c).kg
		info += " · всего %s кг" % _num(kg)
		if d.weight > 0.0 and _carry_felt() < kg - 0.5:
			info += ", по ощущению как %d" % int(round(_carry_felt()))
	if _cargo_rows.size() > n:
		info += " · на земле %d" % (_cargo_rows.size() - n)
	cargo_ui.call("show_rows", names, info, "Ты ничего не несёшь. Посылки дают на почте и в приютах." if d.idle_hint == "" else d.idle_hint,
		_cargo_rows.map(func(c: Dictionary) -> Texture2D: return _cargo_icon(_cargo_def(c))))

# страница посылки: всё, что о ней известно сейчас
func _cargo_page(c: Dictionary) -> Dictionary:
	var d := _dlv()
	var cd := _cargo_def(c)
	var hp := float(c["hp"])
	var here := _cell_of(player.global_position)
	var lies := c.has("pos")
	var at := _dlv_cell(c)
	var vi := int(c["vi"])
	var who := d.goal_who if vi == -2 else _goal_who(vi)
	var rows: Array = [["Кому", who], ["Куда", _dlv_place(c)]]
	var map := {}
	if surface:
		if lies:
			var p := _ground_at(c)
			at = _cell_of(Vector3(p.x, 0, p.y))
			rows.append(["Лежит", "на земле, %s" % _cargo_far(here, at)])
			map = _card_map(here, at, cd.title)
		else:
			rows.append(["Идти", _cargo_far(here, at)])
			map = _card_map(here, at, String(c["name"]))
			var way := _dry_len(_dry_way(here, at)) if d.way_dry else 0.0
			if way > 0.0:
				rows.append(["Пешком", "%d м по дороге в обход преград" % (int(round(way / 10.0)) * 10)])
	else:
		rows.append(["Идти", "сначала выйди на поверхность"])
	rows.append(["Вес", "%s кг" % _num(cd.kg)])
	var fear := _cargo_fear(cd)
	rows.append(["Боится", ", ".join(fear) if not fear.is_empty() else "выдержит многое"])
	rows.append(["Состояние", "%s, %d%%" % [d.state_good if hp > 85.0 else (d.state_mid if hp > 40.0 else d.state_bad), int(ceilf(hp))]])
	var pay := _cargo_pay(c, hp)
	var full := _cargo_pay(c, 100.0)
	rows.append(["Награда", "%d золота%s" % [pay.x, _xp_txt(pay.y, " и ")] + (", за целую было бы %d%s" % [full.x, " и %d" % full.y if _lv_on() else ""] if pay != full else "")])
	var lead := is_same(c, cargo)
	return {"icon": _cargo_icon(cd), "title": cd.title + (" · " + d.rich_word if bool(c.get("rich", false)) else ""), "rows": rows, "map": map,
		"can_lead": not lead and not lies, "note": "Карта и столб света ведут сюда" if lead and _dlv_calls(c) else ("Подойди и подними её" if lies else "")}

func _cargo_far(a: Vector2i, b: Vector2i) -> String:
	var m := int(round(Vector2(b - a).length() * CELL / 10.0)) * 10
	if m == 0:
		return "совсем рядом"
	var side: String = GOAL_SIDES[posmod(int(round(Vector2(b - a).angle() / (PI * 0.25))), 8)]
	return "%d м по прямой, %s" % [m, side]
