extends Control
## ОКНО «ЗАМЕТКИ», вкладка меню: слева темы, справа карточки — подробнее, чем подсказка в углу. Без прокрутки: не влезло — страницы.
## Что показать, собирает подземелье (13e1_notes.gd), сами записи — config/guide_tips.

signal closed

const TOPICS: Array[String] = ["Погода", "Силы", "Друзья", "Бой", "Места"]
const RECENT := "Недавнее"
const LINES := 13          # сколько последних сообщений помещается
const PER_PAGE := 4

var _list: Array = []
var _box: PanelContainer
var _row: HBoxContainer
var _card_size := Vector2(426, 196)
var _recent: Array = []
var _topic := ""
var _page := 0
var _tabs: VBoxContainer
var _body: GridContainer
var _foot: HBoxContainer

func _ready() -> void:
	theme = load("res://scenes/ui/game_theme.tres")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.4)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mid)
	var box := PanelContainer.new()
	_box = box
	mid.add_child(box)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 12)
	box.add_child(all)
	var head := Label.new()
	head.theme_type_variation = &"HeaderLabel"
	head.text = "Заметки"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	all.add_child(head)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_row = row
	all.add_child(row)
	_tabs = VBoxContainer.new()
	_tabs.custom_minimum_size.x = 170.0
	row.add_child(_tabs)
	_body = GridContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_body)
	_foot = HBoxContainer.new()
	_foot.alignment = BoxContainer.ALIGNMENT_CENTER
	_foot.custom_minimum_size.y = 36.0
	_foot.add_theme_constant_override("separation", 16)
	all.add_child(_foot)

## list — [[тема, [{title, text, pics, chain, new}]]…]; recent — [[строка, цвет]…], новая последней
func show_notes(list: Array, recent: Array) -> void:
	_list = list
	_recent = recent
	var names := _names()
	var fresh := list.filter(func(t: Array) -> bool: return (t[1] as Array).any(func(n: Dictionary) -> bool: return n["new"]))
	if not fresh.is_empty():
		_topic = fresh[0][0]
		_page = 0
	elif not names.has(_topic):
		_topic = names[0]
		_page = 0
	_fill()

func _names() -> Array:
	return _list.map(func(t: Array) -> String: return t[0]) + [RECENT]

func _clear(c: Node) -> void:
	for k in c.get_children():
		c.remove_child(k)
		k.queue_free()

func _button(text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(act)
	return b

# размеры и расстояния — config/ui_look.tres; карточки делят то, что осталось
func _sizes() -> void:
	var d := UiLook.def()
	var s := Vector2(d.notes_wide, d.notes_tall).min(get_viewport_rect().size - Vector2(40.0, 2.0 * (d.tabs_top + d.tabs_under + 35.0)))   # посередине, но не на вкладках
	_box.custom_minimum_size = s
	_row.add_theme_constant_override("separation", d.notes_side)
	_tabs.add_theme_constant_override("separation", d.notes_rows)
	_body.add_theme_constant_override("h_separation", d.notes_gap)
	_body.add_theme_constant_override("v_separation", d.notes_gap)
	_card_size = ((s - Vector2(232.0 + d.notes_side + d.notes_gap, 204.0 + d.notes_gap)) * 0.5).floor()

func _fill() -> void:
	_sizes()
	_clear(_tabs)
	_clear(_body)
	_clear(_foot)
	for nm: String in _names():
		var b := _button(nm, func() -> void:
			_topic = nm
			_page = 0
			_fill())
		b.toggle_mode = true
		b.button_pressed = nm == _topic
		b.self_modulate.a = 1.0 if nm == _topic else 0.7
		_tabs.add_child(b)
	if _topic == RECENT:
		_body.columns = 1
		for l: Array in _recent:
			var t := _text(String(l[0]), 19)
			t.autowrap_mode = TextServer.AUTOWRAP_OFF
			t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			t.custom_minimum_size.x = _card_size.x * 2.0
			t.add_theme_color_override("font_color", (l[1] as Color).lerp(Color(1.0, 0.97, 0.9), 0.5))
			_body.add_child(t)
		if _recent.is_empty():
			_body.add_child(_text("Пока тихо", 19))
		return
	_body.columns = 2
	var all: Array = []
	for t: Array in _list:
		if t[0] == _topic:
			all = t[1]
	var pages := maxi(1, ceili(all.size() / float(PER_PAGE)))
	_page = clampi(_page, 0, pages - 1)
	for n: Dictionary in all.slice(_page * PER_PAGE, (_page + 1) * PER_PAGE):
		_body.add_child(_card(n))
	if pages > 1:
		_foot.add_child(_button("‹", _turn.bind(-1, pages)))
		var num := _text("%d / %d" % [_page + 1, pages], 19)
		num.autowrap_mode = TextServer.AUTOWRAP_OFF
		_foot.add_child(num)
		_foot.add_child(_button("›", _turn.bind(1, pages)))

func _turn(by: int, pages: int) -> void:
	_page = posmod(_page + by, pages)
	_fill()

func _text(text: String, px: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Color(1.0, 0.97, 0.9, 0.92))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _card(n: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = _card_size
	p.set_meta("no_glass", true)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1, 1, 1, 0.07)
	st.set_corner_radius_all(10)
	st.set_border_width_all(1)
	st.border_color = Color(1.0, 0.82, 0.4, 0.8) if n["new"] else Color(1, 1, 1, 0.16)
	st.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	v.add_child(head)
	var t := _text(n["title"], 24)
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var pics: Array = n["pics"]
	for i in pics.size():
		if i > 0 and n["chain"]:
			head.add_child(_arrow())
		var r := TextureRect.new()
		IconVox.put(r, pics[i])
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.custom_minimum_size = Vector2(30, 30)
		head.add_child(r)
	if n["chain"] and pics.size() > 1:
		head.add_child(_arrow())
	v.add_child(_text(n["text"], 19))
	return p

func _arrow() -> Label:
	var a := _text("›", 22)
	a.autowrap_mode = TextServer.AUTOWRAP_OFF
	return a
