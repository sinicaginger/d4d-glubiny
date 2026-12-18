extends Control
## ЭКРАН КОНЦА ЗАБЕГА (scenes/ui/end_screen.tscn): победа или смерть.

signal tavern_requested
signal restart_requested
signal menu_requested
signal editor_requested

@export var win_title := "ПОБЕДА! ТЫ ВЫБРАЛСЯ ИЗ ГЛУБИН"
@export var lose_title := "ТЫ ПОГИБ"
@export var win_color := Color(1.0, 0.85, 0.35)
@export var lose_color := Color(0.9, 0.25, 0.25)

func _ready() -> void:
	%Restart.pressed.connect(func() -> void: restart_requested.emit())
	%Tavern.pressed.connect(func() -> void: tavern_requested.emit())
	%MainMenu.pressed.connect(func() -> void: menu_requested.emit())
	%Editor.pressed.connect(func() -> void: editor_requested.emit())

func open(won: bool, stats: String, from_editor := false, cause := "") -> void:
	%Title.text = win_title if won else lose_title
	%Title.add_theme_color_override("font_color", win_color if won else lose_color)
	%Stats.text = stats
	%Cause.text = ("Тебя убило: " + cause) if not won and cause != "" else ""
	%Cause.visible = %Cause.text != ""
	%Restart.visible = not won and not from_editor
	%Editor.visible = from_editor
	show()
	_focus.call_deferred(%Restart if %Restart.visible else %Tavern)

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
