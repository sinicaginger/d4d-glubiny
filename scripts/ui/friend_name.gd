class_name FriendName
extends PanelContainer
## КАК НАЗВАТЬ ДРУГА: окошко после знакомства. Enter или «Готово» — имя принято, Esc или «Потом» — остаётся имя вида.
## Поменять имя потом — в бестиарии, прямо на карточке друга.

signal done(text: String)      # "" — потом

var edit: LineEdit

# traits — его черты: [[слово, пояснение]]
func ask(title: String, face: Texture2D, traits: Array = []) -> void:
	var vb := _clean()
	vb.add_child(_pic(face))
	for t: Array in traits:
		vb.add_child(_trait(t))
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
	_place()
	edit.grab_focus()
	edit.select_all()

## Поймали ещё одного такого же: новый и прежний рядом. who — [{name, face, tr: [[слово, пояснение]]}], chosen(true) — пойдёт новый
func meet(who: Array, chosen: Callable) -> void:
	var vb := _clean()
	var l := CardDeck.label("Кто пойдёт рядом?", 24)
	vb.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	vb.add_child(row)
	for i in who.size():
		var c := CardDeck.card(i == 0)
		var b: Button = c[0]
		var col: VBoxContainer = c[1]
		b.custom_minimum_size = Vector2(290, 0)
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		col.add_child(CardDeck.label("новый" if i == 0 else "прежний", 15, 0.65))
		col.add_child(_pic(who[i]["face"]))
		col.add_child(CardDeck.label(who[i]["name"], 22))
		for t: Array in who[i]["tr"]:
			col.add_child(_trait(t))
		var fit := func() -> void: b.custom_minimum_size.y = col.get_combined_minimum_size().y + 28.0
		col.minimum_size_changed.connect(fit)
		fit.call()
		b.pressed.connect(func() -> void: chosen.call(i == 0))
	vb.add_child(CardDeck.label("Второй останется гулять, он есть в бестиарии", 15, 0.6))
	_place()
	await get_tree().process_frame
	if visible:
		_place()

func _clean() -> VBoxContainer:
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
	return vb

func _place() -> void:
	show()
	reset_size()
	position = (get_viewport().get_visible_rect().size - size) * 0.5

func _pic(face: Texture2D) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = face
	pic.custom_minimum_size = Vector2(110, 110)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic

func _trait(t: Array) -> Control:
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 0)
	var a := CardDeck.label(t[0], 20)
	a.add_theme_color_override("font_color", CardDeck.GOLD)
	vb.add_child(a)
	var b := CardDeck.label(t[1], 15, 0.8)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.x = 262
	vb.add_child(b)
	return vb
