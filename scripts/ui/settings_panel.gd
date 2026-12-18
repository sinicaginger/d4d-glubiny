extends Control
## Окно настроек (scenes/ui/settings_panel.tscn). Используется в главном меню и в паузе.
## Внешний вид меняй в сцене; узлы ищутся по уникальным именам (%Имя), их можно двигать как угодно.

signal closed

@export var allow_reset := true   ## показывать кнопку «Сбросить прогресс»

func _ready() -> void:
	%Sens.value_changed.connect(_on_sens)
	%Fov.value_changed.connect(_on_fov)
	%Fullscreen.toggled.connect(_on_full)
	%Back.pressed.connect(_on_back)
	%Reset.visible = allow_reset
	%Reset.pressed.connect(func() -> void: %ResetConfirm.popup_centered())
	%ResetConfirm.confirmed.connect(_on_reset)
	visibility_changed.connect(_sync)
	_sync()

func _sync() -> void:
	if not visible:
		return
	%Sens.set_value_no_signal(float(Game.sv.get("sens", 1.0)))
	%Fov.set_value_no_signal(float(Game.sv.get("fov", 78.0)))
	%Fullscreen.set_pressed_no_signal(bool(Game.sv.get("full", false)))
	_labels()
	_focus.call_deferred(%Back)

func _labels() -> void:
	%SensValue.text = "%.2f" % float(Game.sv.get("sens", 1.0))
	%FovValue.text = "%d°" % int(Game.sv.get("fov", 78.0))

func _on_sens(v: float) -> void:
	Game.sv["sens"] = v
	_labels()

func _on_fov(v: float) -> void:
	Game.sv["fov"] = v
	_labels()

func _on_full(on: bool) -> void:
	Game.sv["full"] = on
	Game.apply_settings()

func _on_reset() -> void:
	Game.reset_progress()
	_sync()

func _on_back() -> void:
	Game.save_game()
	hide()
	closed.emit()

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
