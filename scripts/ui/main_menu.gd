extends Control
## ГЛАВНОЕ МЕНЮ (scenes/main_menu.tscn). Все кнопки и картинки — узлы сцены: меняй фон (%Background),
## шрифты и стиль кнопок (тема res://scenes/ui/game_theme.tres), расположение — как угодно.

@export_file("*.tscn") var play_scene := "res://scenes/tavern.tscn"
@export var show_editor_button := true

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	%Play.pressed.connect(func() -> void: Game.go(play_scene))
	%Editor.visible = show_editor_button
	%Editor.pressed.connect(func() -> void: Game.go(Game.SCENE_EDITOR))
	%Help.pressed.connect(func() -> void: _panel(%HelpPanel))
	%Settings.pressed.connect(func() -> void: _panel(%SettingsPanel))
	%Quit.pressed.connect(func() -> void: get_tree().quit())
	%HelpPanel.closed.connect(_back)
	%SettingsPanel.closed.connect(_back)
	_back()

func _panel(p: Control) -> void:
	%Buttons.hide()
	p.show()

func _back() -> void:
	%HelpPanel.hide()
	%SettingsPanel.hide()
	%Buttons.show()
	var sv := Game.sv
	%Stats.text = "Золото: %d  ·  Пройдено локаций: %d  ·  Забегов: %d  ·  Убито врагов: %d" % [int(sv.get("gold", 0)),
		(sv.get("cleared", {}) as Dictionary).size(), int(sv.get("runs", 0)), int(sv.get("kills", 0))]
	_focus.call_deferred(%Play)

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") and not %Buttons.visible:
		_back()

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
