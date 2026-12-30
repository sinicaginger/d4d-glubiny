class_name FriendName
extends PanelContainer
## КАК НАЗВАТЬ ДРУГА: окошко после знакомства. Enter или «Готово» — имя принято, Esc или «Потом» — остаётся имя вида.
## Поменять имя потом — в бестиарии, прямо на карточке друга.

signal done(text: String)      # "" — потом

var edit: LineEdit

func ask(title: String, face: Texture2D) -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	var m := MarginContainer.new()
	for s: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 20)
	add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	m.add_child(vb)
	var pic := TextureRect.new()
	pic.texture = face
	pic.custom_minimum_size = Vector2(110, 110)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vb.add_child(pic)
	var l := Label.new()
	l.text = "Новый друг! Как его назвать?"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", Game.ui_px(22))
	vb.add_child(l)
	edit = LineEdit.new()
	edit.text = title
	edit.max_length = 16
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.custom_minimum_size.x = 300
	edit.add_theme_font_size_override("font_size", Game.ui_px(22))
	edit.text_submitted.connect(func(t: String) -> void: done.emit(t.strip_edges()))
	vb.add_child(edit)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	for b: Array in [["Готово", true], ["Потом", false]]:
		var bt := Button.new()
		bt.text = b[0]
		bt.focus_mode = Control.FOCUS_NONE
		bt.add_theme_font_size_override("font_size", Game.ui_px(17))
		bt.pressed.connect(func() -> void: done.emit(edit.text.strip_edges() if b[1] else ""))
		row.add_child(bt)
	show()
	reset_size()
	position = (get_viewport().get_visible_rect().size - size) * 0.5
	edit.grab_focus()
	edit.select_all()
