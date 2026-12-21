extends Control
## ГЛАВНОЕ МЕНЮ (scenes/main_menu.tscn). Все кнопки и картинки — узлы сцены: меняй фон (%Background),
## шрифты и стиль кнопок (тема res://scenes/ui/game_theme.tres), расположение — как угодно.

@export_file("*.tscn") var play_scene := "res://scenes/mascot.tscn"
@export var show_editor_button := true

@export var show_dungeon_button := false   ## старый режим «забеги по подземельям» (через хаб)

var _new_world: Control
var _worlds: Control
var _continue: Button

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.leave_world()   # вернулись из мира — он сохранён
	Audio.set_context("menu", "")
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

# «Продолжить», «Новый мир», «Миры» — как в Minecraft / Cube World. Окна — сцены new_world_panel / worlds_panel.
func _world_buttons() -> void:
	_new_world = (load("res://scenes/ui/new_world_panel.tscn") as PackedScene).instantiate()
	_worlds = (load("res://scenes/ui/worlds_panel.tscn") as PackedScene).instantiate()
	for p: Control in [_new_world, _worlds]:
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
	for b: Button in [ld, nw, _continue]:
		b.custom_minimum_size = Vector2(0, 46)
		box.add_child(b)
		box.move_child(b, 0)
	var last := Game.last_world()
	_continue.visible = last != ""
	if last != "":
		var w := Game.list_worlds().filter(func(x: Dictionary) -> bool: return x["slot"] == last)
		_continue.text = "Продолжить — %s" % (String(w[0]["name"]) if not w.is_empty() else last)
		_continue.pressed.connect(func() -> void: Game.enter_world(last))
	nw.pressed.connect(func() -> void: _panel(_new_world))
	ld.pressed.connect(func() -> void: _panel(_worlds))
	ld.visible = not Game.list_worlds().is_empty()

func _panel(p: Control) -> void:
	%Buttons.hide()
	p.show()

func _back() -> void:
	%HelpPanel.hide()
	%SettingsPanel.hide()
	if _new_world != null:
		_new_world.hide()
		_worlds.hide()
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
