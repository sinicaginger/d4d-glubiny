extends Control
## Окно «Миры» (scenes/ui/worlds_panel.tscn): список сохранённых миров — войти или удалить — и кнопка «Новый мир».
## Строки создаются кодом (кнопка мира + кнопка удаления), стиль — из темы.

signal closed
signal pick(slot: String)   ## выбран мир — дальше выбор героя
signal fresh                ## «Новый мир»

var hero_name := ""   # герой уже выбран: его имя в заголовке

var _del := ""

func _ready() -> void:
	%New.pressed.connect(func() -> void: fresh.emit())
	%Back.pressed.connect(func() -> void: closed.emit())
	%Confirm.confirmed.connect(func() -> void:
		Game.delete_world(_del)
		_sync())
	visibility_changed.connect(_sync)
	_sync()

func _sync() -> void:
	if not visible:
		return
	(get_node("Center/Panel/VBox/Header") as Label).text = "МИРЫ" if hero_name == "" else "ВЫБЕРИ МИР — %s" % hero_name.to_upper()
	for c in %List.get_children():
		c.queue_free()
	var ws := Game.list_worlds()
	%Empty.visible = ws.is_empty()
	for w: Dictionary in ws:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var when := Time.get_datetime_string_from_unix_time(int(w["time"]) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60, true)
		b.text = "%s   ·   сид %d   ·   героев: %d   ·   %s" % [w["name"], w["seed"], w["heroes"], when.substr(0, 16)]
		var slot := String(w["slot"])
		b.pressed.connect(func() -> void: pick.emit(slot))
		row.add_child(b)
		var d := Button.new()
		d.text = "Удалить"
		d.pressed.connect(func() -> void:
			_del = slot
			%Confirm.popup_centered())
		row.add_child(d)
		%List.add_child(row)
	if not ws.is_empty():
		(%List.get_child(0).get_child(0) as Control).grab_focus.call_deferred()
	else:
		%New.grab_focus.call_deferred()
