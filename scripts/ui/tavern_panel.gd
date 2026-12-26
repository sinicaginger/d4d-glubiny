extends Control
## ОКНО ТАВЕРНЫ В НАДМИРЕ (scenes/ui/tavern_panel.tscn). Открывается у двери таверны и у доски заданий.
## Само ничего не решает: строки заданий и кнопки дают сигналы, подземелье (12b_world.gd) их выполняет.

signal rest_requested
signal quest_pressed(index: int)   # индекс в списке, который передали в show_quests
signal closed

func _ready() -> void:
	%Rest.pressed.connect(func() -> void: rest_requested.emit())
	%Close.pressed.connect(func() -> void: closed.emit())

## header — заголовок, info — строка под ним, rest_text — подпись кнопки отдыха ("" — кнопку спрятать)
## rows — [{text, button, enabled}]: строка задания и кнопка справа ("Взять", "Сдать"; "" — без кнопки)
func show_tavern(header: String, info: String, rest_text: String, rows: Array) -> void:
	%Header.text = header
	%Info.text = info
	%Rest.visible = rest_text != ""
	%Rest.text = rest_text
	for c in %Quests.get_children():
		c.queue_free()
	if rows.is_empty():
		var l := Label.new()
		l.text = "Заданий нет."
		l.theme_type_variation = &"SmallLabel"
		%Quests.add_child(l)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var h := HBoxContainer.new()
		var l := Label.new()
		l.text = String(r.get("text", ""))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size = Vector2(420, 0)
		h.add_child(l)
		var bt := String(r.get("button", ""))
		if bt != "":
			var b := Button.new()
			b.text = bt
			b.custom_minimum_size = Vector2(110, 36)
			b.disabled = not bool(r.get("enabled", true))
			b.pressed.connect(func() -> void: quest_pressed.emit(i))
			h.add_child(b)
		%Quests.add_child(h)
	show()
	%Close.grab_focus.call_deferred()
