extends Control
## ГЛАВНОЕ МЕНЮ (scenes/main_menu.tscn). Все кнопки и картинки — узлы сцены: меняй фон (%Background),
## шрифты и стиль кнопок (тема res://scenes/ui/game_theme.tres), расположение — как угодно.

@export_file("*.tscn") var play_scene := "res://scenes/mascot.tscn"
@export var show_editor_button := true

@export var show_dungeon_button := false   ## старый режим «забеги по подземельям» (через хаб)

var _new_world: Control
var _worlds: Control
var _heroes: Control
var _continue: Button

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.leave_world()   # вернулись из мира — он сохранён
	Audio.set_context("menu", "")
	_backdrop()
	%Play.pressed.connect(func() -> void: Game.go(play_scene))
	%Play.visible = show_dungeon_button
	_world_buttons()
	%Editor.visible = show_editor_button
	%Editor.pressed.connect(func() -> void: Game.go(Game.SCENE_EDITOR))
	%Help.pressed.connect(func() -> void: _panel(%HelpPanel))
	%Settings.pressed.connect(func() -> void: _panel(%SettingsPanel))
	%Quit.pressed.connect(func() -> void: get_tree().quit())
	%HelpPanel.closed.connect(_back)
	%SettingsPanel.closed.connect(_back)
	_back()

# живая поляна за меню (game_config → menu_backdrop; вид — scenes/ui/menu_backdrop.tscn).
# Ставится сразу над тёмной заливкой: картинка %Background (если задашь), логотипы и кнопки — поверх.
func _backdrop() -> void:
	if not Game.cfg.menu_backdrop or not ResourceLoader.exists("res://scenes/ui/menu_backdrop.tscn"):
		return
	var bd := (load("res://scenes/ui/menu_backdrop.tscn") as PackedScene).instantiate()
	add_child(bd)
	var bc := get_node_or_null("BackgroundColor")
	move_child(bd, bc.get_index() + 1 if bc != null else 0)

# «Продолжить», «Новый мир», «Миры», «Герои» — как в Minecraft / Cube World. Окна — сцены new_world_panel / worlds_panel / heroes_panel.
# Герои отдельно от миров: создал мир → выбрал (или создал) героя; любой герой входит в любой мир.
func _world_buttons() -> void:
	_new_world = (load("res://scenes/ui/new_world_panel.tscn") as PackedScene).instantiate()
	_worlds = (load("res://scenes/ui/worlds_panel.tscn") as PackedScene).instantiate()
	_heroes = (load("res://scenes/ui/heroes_panel.tscn") as PackedScene).instantiate()
	for p: Control in [_new_world, _worlds, _heroes]:
		add_child(p)
		p.hide()
		if p.has_signal("closed"):
			p.connect("closed", _back)
		else:
			push_error("%s: скрипт окна не загрузился — смотри ошибки в Output" % p.name)
	var box: Control = %Buttons
	_continue = Button.new()
	_continue.name = "Continue"
	var nw := Button.new()
	nw.name = "NewWorld"
	nw.text = "Новый мир"
	var ld := Button.new()
	ld.name = "Worlds"
	ld.text = "Миры"
	var hb := Button.new()
	hb.name = "Heroes"
	hb.text = "Герои"
	for b: Button in [hb, ld, nw, _continue]:
		b.custom_minimum_size = Vector2(0, 46)
		box.add_child(b)
		box.move_child(b, 0)
	var last := Game.last_world()
	_continue.visible = last != ""
	if last != "":
		var w := Game.list_worlds().filter(func(x: Dictionary) -> bool: return x["slot"] == last)
		var wn := String(w[0]["name"]) if not w.is_empty() else last
		var hid := String(w[0].get("hero", "")) if not w.is_empty() else ""
		var hn := String(Game.hero_get(hid).get("name", ""))
		_continue.text = "Продолжить — %s" % (wn + ("  ·  " + hn if hn != "" else ""))
		_continue.pressed.connect(func() -> void:
			if hn != "":
				Game.enter_world(last)
			else:
				_pick_hero(last, wn))
	nw.pressed.connect(func() -> void: _panel(_new_world))
	ld.pressed.connect(func() -> void: _panel(_worlds))
	hb.pressed.connect(func() -> void:
		%Buttons.hide()
		_heroes.call("open_for", ""))
	_new_world.connect("made", func(slot: String) -> void:
		_new_world.hide()
		_pick_hero(slot, String(Game.list_worlds().filter(func(x: Dictionary) -> bool: return x["slot"] == slot)[0]["name"])))
	_worlds.connect("pick", func(slot: String) -> void:
		_worlds.hide()
		_pick_hero(slot, String(Game.list_worlds().filter(func(x: Dictionary) -> bool: return x["slot"] == slot)[0]["name"])))
	ld.visible = not Game.list_worlds().is_empty()

# выбрать героя для мира (нет героев — сразу создание нового в этом мире)
func _pick_hero(slot: String, wname: String) -> void:
	if Game.list_heroes().is_empty():
		Game.enter_world(slot, "")
		return
	%Buttons.hide()
	_heroes.call("open_for", slot, wname)

func _panel(p: Control) -> void:
	%Buttons.hide()
	p.show()

func _back() -> void:
	%HelpPanel.hide()
	%SettingsPanel.hide()
	if _new_world != null:
		_new_world.hide()
		_worlds.hide()
		_heroes.hide()
	%Buttons.show()
	var sv := Game.sv
	%Stats.visible = show_dungeon_button
	%Stats.text = "Золото: %d  ·  Пройдено локаций: %d  ·  Забегов: %d  ·  Убито врагов: %d" % [int(sv.get("gold", 0)),
		(sv.get("cleared", {}) as Dictionary).size(), int(sv.get("runs", 0)), int(sv.get("kills", 0))]
	_focus.call_deferred(_continue if _continue != null and _continue.visible else %Buttons.get_child(0))

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") and not %Buttons.visible:
		_back()

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
