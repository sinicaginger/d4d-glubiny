extends Control
## ОКНО КОТЕЛКА, ПОДЕЛОК И НАКОВАЛЬНИ (scenes/ui/craft_panel.tscn). Само ничего не решает: кнопки дают сигнал make, делает подземелье (12m2_craft.gd).
## Три вида, config/craft.tres → look: «Карточки» — по 8 на странице, нажатие открывает вещь крупно; «Витрина» — одна вещь посередине, соседние по бокам;
## «Значки» — слева ячейки со значками, справа выбранная вещь. Полосы прокрутки нет ни в одном: листается (card_deck.gd).

signal make(index: int, now: bool)   # now — сразу съесть
signal element(index: int, el: int)   # дать вещи стихию (вкладка «Усилить»)
signal tab_changed(tab: int)
signal closed

enum {CARDS, SHOW, CELLS}
const OK := Color(0.75, 1.0, 0.75)
const NO := Color(1.0, 0.72, 0.6)
const WARM := Color(1, 0.88, 0.62)
const PIC := 120.0        # картинка вещи на её странице

var kind := CARDS
var top := 0.0            # докуда сверху вкладки меню
var _rows: Array = []
var _tabs: Array = []
var _tab := 0
var _info := ""
var _note := ""
var _sel := 0
var _open := false        # «Карточки»: вещь открыта крупно
var _look := false        # вкладка меню: только смотреть
var _page := 0
var _to_sel := true

func _ready() -> void:
	get_viewport().size_changed.connect(func() -> void:
		if is_visible_in_tree():
			_build())
	visibility_changed.connect(func() -> void:
		if not visible:
			_open = false)

## rows — [{title, icon, desc, effect, can, now, do, gold, closed, props: ["Урон 12.6"], needs: [{icon, name, have, need, where}]}]
## ещё: group — под каким заголовком лежит («Значки»), group_at — какой он по счёту; steps {at, names, colors} — ступени крепости,
## change [[что, сейчас, станет]], el — значок стихии на ячейке, elements [{id, icon, title, tell, on, can, needs}] — какую стихию дать
func show_rows(tabs: Array, tab: int, rows: Array, info: String, keep_sel: bool) -> void:
	_tabs = tabs
	_tab = tab
	_rows = rows
	_info = info
	if not keep_sel:
		_sel = 0
		_page = 0
		_to_sel = true
		_open = false
	_sel = clampi(_sel, 0, maxi(0, rows.size() - 1))
	_build()

## true — кнопок «сделать» нет: рецепты открыты из меню, а не у костра
func look_only(on: bool, _menu := false) -> void:
	_look = on

func note(t: String) -> void:
	_note = t
	_left_text()

# слева вверху: что сейчас сделано, а пока ничего — сколько чего есть
func _left_text() -> void:
	if %Head.get_child_count() > 0:
		var l: Label = %Head.get_child(0)
		l.text = _note if _note != "" else _info
		l.modulate = OK if _note != "" else Color(1, 1, 1, 0.7)

## Esc на открытой вещи возвращает к карточкам. false — возвращаться некуда
func back() -> bool:
	if kind != CARDS or not _open:
		return false
	_open = false
	_build()
	return true

func _input(ev: InputEvent) -> void:
	if kind != CARDS or not _open or not is_visible_in_tree() or not ev is InputEventKey or not ev.is_pressed():
		return
	var k := (ev as InputEventKey).physical_keycode
	var step := int(k == KEY_RIGHT or k == KEY_D) - int(k == KEY_LEFT or k == KEY_A)
	if step != 0:
		_go(step)
		get_viewport().set_input_as_handled()

func _go(step: int) -> void:
	_sel = posmod(_sel + step, _rows.size())
	_page = _sel / 8
	_build()

func _build() -> void:
	var scr := get_viewport_rect().size
	var gap := maxf(top, 16.0)
	var d := UiLook.def()   # расстояния — config/ui_look.tres
	var low := float(d.cards_bottom)
	var pad := float(d.cards_pad)
	var box: PanelContainer = %Box
	box.add_theme_stylebox_override("panel", CardDeck.style(Color(0.04, 0.05, 0.09, 0.5), Color(1, 1, 1, 0.55), 1, pad, 18))
	var area := Vector2(minf(scr.x - d.cards_side * 2.0, d.cards_wide), minf(scr.y - gap - low, d.cards_tall)).floor()
	box.custom_minimum_size = area
	box.size = area
	box.position = Vector2((scr.x - area.x) * 0.5, gap + (scr.y - gap - low - area.y) * 0.5).round()
	for p: Control in [%Head, %Body]:
		for c: Node in p.get_children():
			p.remove_child(c)
			c.queue_free()
	var left := CardDeck.label(_info, 16, 0.65, false)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.0
	left.clip_text = true
	left.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	%Head.add_child(left)
	_left_text()
	%Head.add_child(CardDeck.sections(_tabs.map(func(t: String) -> Array: return [t, ""]), _tab, func(i: int) -> void: tab_changed.emit(i)))
	var right := HBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_END
	%Head.add_child(right)
	right.add_child(_flat("×", 34, func() -> void: closed.emit()))
	if _rows.is_empty():
		return
	var in_h: float = area.y - pad * 2.0 - maxf(46.0, %Head.get_combined_minimum_size().y) - 10.0
	var inner := Vector2(area.x - pad * 2.0, in_h)
	match kind:
		CARDS:
			if _open:
				_one(inner)
			else:
				_deck(inner, 4, 2, _card)
		SHOW:
			_deck(inner, 1, 1, _stage)
		_:
			_cells(inner)

func _deck(area: Vector2, c: int, r: int, maker: Callable) -> CardDeck:
	var d := CardDeck.new()
	%Body.add_child(d)
	d.turned.connect(func(p: int) -> void:
		_page = p
		if kind == SHOW:
			_sel = p)
	d.setup(area, c, r, _rows.size(), _sel if kind == SHOW else _page, maker)
	_page = d.page
	return d

# ───── КУСОЧКИ ─────

func _flat(t: String, px: int, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	for s: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pressed.connect(f)
	return b

func _pic(tex: Texture2D, px: float, dim := false) -> TextureRect:
	var t := TextureRect.new()
	if tex != null:
		IconVox.put(t, tex)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.mouse_filter = MOUSE_FILTER_IGNORE
	if dim:
		t.modulate = Color(0.75, 0.78, 0.85, 0.6)
	return t

# крупнее своих точек картинка мыльная: на большом экране показываем её меньше
func _sharp(tex: Texture2D, px: float) -> float:
	return minf(px, tex.get_width() / clampf(get_viewport().get_screen_transform().get_scale().x, 0.5, 3.0)) if tex != null and tex.has_meta("vox_icon") else px

func _name_of(r: Dictionary) -> String:
	return String(r["title"]).trim_suffix(" · новое")

func _fresh(r: Dictionary) -> bool:
	return String(r["title"]).ends_with(" · новое")

# чего и сколько: значок и «3/2»
func _chip(n: Dictionary, px: float) -> Control:
	var h := HBoxContainer.new()
	h.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 3)
	if n["icon"] != null:
		h.add_child(_pic(n["icon"], px))
	var l := CardDeck.label("%d/%d" % [int(n["have"]), int(n["need"])], 15)
	l.modulate = OK if int(n["have"]) >= int(n["need"]) else NO
	h.add_child(l)
	return h

func _do(i: int, wide := 0.0, px := 20) -> Button:
	var r: Dictionary = _rows[i]
	var b := Button.new()
	b.text = String(r.get("do", "Сделать"))
	b.focus_mode = FOCUS_NONE
	b.disabled = not bool(r.get("can", false))
	b.custom_minimum_size = Vector2(wide, 0)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_stylebox_override("normal", CardDeck.style(Color(CardDeck.GOLD, 0.26), Color(CardDeck.GOLD, 0.95), 1, 6.0, 10))
	b.add_theme_stylebox_override("hover", CardDeck.style(Color(CardDeck.GOLD, 0.44), CardDeck.GOLD, 2, 6.0, 10))
	b.add_theme_stylebox_override("pressed", CardDeck.style(Color(CardDeck.GOLD, 0.6), CardDeck.GOLD, 2, 6.0, 10))
	b.add_theme_stylebox_override("disabled", CardDeck.style(Color(0, 0, 0, 0.2), Color(1, 1, 1, 0.2), 1, 6.0, 10))
	b.pressed.connect(func() -> void:
		_sel = i
		make.emit(i, false))
	return b

func _can_do(r: Dictionary) -> bool:
	return not _look and not r.has("closed")

# ───── «КАРТОЧКИ» ─────

func _card(i: int) -> Control:
	var r: Dictionary = _rows[i]
	var can: bool = r.get("can", false)
	var c := CardDeck.card(false, CardDeck.GOLD if can else Color.WHITE)
	var vb: VBoxContainer = c[1]
	var p := _pic(r.get("icon"), 60.0, not can)
	p.size_flags_vertical = SIZE_EXPAND_FILL
	vb.add_child(p)
	var nm := CardDeck.label(_name_of(r), 19, 1.0 if can else 0.8)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.max_lines_visible = 2
	nm.add_theme_constant_override("line_spacing", -5)
	vb.add_child(nm)
	if r.has("closed"):
		var h := CardDeck.label(String(r["desc"]), 14, 0.6)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(h)
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.mouse_filter = MOUSE_FILTER_IGNORE
	chips.add_theme_constant_override("separation", 10)
	for n: Dictionary in r.get("needs", []):
		chips.add_child(_chip(n, 30.0))
	vb.add_child(chips)
	if can and _can_do(r):
		var b := _do(i, 150.0, 18)
		b.size_flags_horizontal = SIZE_SHRINK_CENTER
		vb.add_child(b)
	elif _can_do(r) and not can and String(r.get("effect", "")) != "" and (r["needs"] as Array).all(func(n: Dictionary) -> bool: return int(n["have"]) >= int(n["need"])):
		var why := CardDeck.label(String(r["effect"]).get_slice("\n", 0).get_slice(". ", 0).get_slice(":", 0), 14)      # всё есть, но пока нельзя: почему
		why.modulate = NO
		why.clip_text = true
		why.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		vb.add_child(why)
	if _fresh(r):
		var l := CardDeck.label("новое", 15)
		l.modulate = CardDeck.GOLD
		l.position = Vector2(14, 10)
		(c[0] as Button).add_child(l)
	(c[0] as Button).pressed.connect(func() -> void:
		_sel = i
		_open = true
		_build())
	return c[0]

func _one(area: Vector2) -> void:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = area
	vb.add_theme_constant_override("separation", 12)
	%Body.add_child(vb)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	vb.add_child(bar)
	var all := Button.new()
	all.text = "← Все"
	all.focus_mode = FOCUS_NONE
	all.pressed.connect(back)
	bar.add_child(all)
	var sp := Control.new()
	sp.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_child(sp)
	bar.add_child(_flat("‹", 40, _go.bind(-1)))
	bar.add_child(CardDeck.label("%d / %d" % [_sel + 1, _rows.size()], 16, 0.7))
	bar.add_child(_flat("›", 40, _go.bind(1)))
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 28)
	vb.add_child(row)
	var frame := PanelContainer.new()
	frame.set_meta("no_glass", true)
	frame.custom_minimum_size.x = area.x * 0.42
	frame.add_theme_stylebox_override("panel", CardDeck.style(Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.22), 1, 40.0))
	var p := _pic(_rows[_sel].get("icon"), _sharp(_rows[_sel].get("icon"), 200.0))
	p.size_flags_horizontal = SIZE_SHRINK_CENTER
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	frame.add_child(p)
	row.add_child(frame)
	row.add_child(_page_of(_sel, false, area.x * 0.58 - 28.0))

# ───── СТРАНИЦА ВЕЩИ: название, слова, из чего, кнопки ─────

func _page_of(i: int, pic: bool, w: float) -> Control:
	var r: Dictionary = _rows[i]
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	vb.add_child(head)
	var tw := w
	if pic and r.get("icon") != null:
		var px := _sharp(r["icon"], PIC)
		head.add_child(_pic(r["icon"], px))
		tw -= px + 16.0
	var words := VBoxContainer.new()
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(words)
	words.add_child(_wrap(_name_of(r), 28, 1.0, tw))
	if String(r.get("desc", "")) != "":
		words.add_child(_wrap(String(r["desc"]), 16, 0.85, tw))
	if r.has("steps"):
		_strength(vb, r, w)
	_props(vb, r, w)
	for n: Dictionary in r.get("needs", []):
		vb.add_child(_need(n, w))
	var gold := int(r.get("gold", 0))
	if gold > 0:
		vb.add_child(_wrap("Кузнецу за работу: %d золота" % gold, 17, 0.9, w))
	var sp := Control.new()
	sp.size_flags_vertical = SIZE_EXPAND_FILL
	vb.add_child(sp)
	if _can_do(r) and (r.has("do") or not r.has("steps")):
		vb.add_child(_buttons(i))
	if r.has("elements"):
		_elements(vb, i, w)
	return vb

# ───── КРЕПОСТЬ И СТИХИЯ (вкладка «Усилить») ─────

# три черты: медь, железо, звёздная руда; пройденные — цветом металла
func _marks(s: Dictionary, h: float) -> Control:
	var box := HBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	for k in range(1, (s["names"] as Array).size()):
		var on := k <= int(s["at"])
		var p := Panel.new()
		p.set_meta("no_glass", true)
		p.set_meta("look", "off")
		p.mouse_filter = MOUSE_FILTER_IGNORE
		p.custom_minimum_size = Vector2(h * 2.0, h)
		p.add_theme_stylebox_override("panel", CardDeck.style(s["colors"][k] if on else Color(1, 1, 1, 0.06), s["colors"][k] if on else Color(1, 1, 1, 0.4), 1, 0.0, 2))
		box.add_child(p)
	return box

# ступени подряд и что изменится: «Урон 12 → 16»
func _strength(vb: Control, r: Dictionary, w: float) -> void:
	var s: Dictionary = r["steps"]
	var names: Array = s["names"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	for k in names.size():
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		col.custom_minimum_size.x = floorf((w - 8.0 * (names.size() - 1)) / names.size())
		row.add_child(col)
		var on := k <= int(s["at"])
		var p := Panel.new()
		p.set_meta("no_glass", true)
		p.set_meta("look", "off")
		p.custom_minimum_size.y = 6.0
		p.add_theme_stylebox_override("panel", CardDeck.style(s["colors"][k] if on else Color(1, 1, 1, 0.12), s["colors"][k] if on else Color(1, 1, 1, 0.3), 1, 0.0, 3))
		col.add_child(p)
		col.add_child(CardDeck.label(names[k], 15, 1.0 if k == int(s["at"]) else 0.55))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	vb.add_child(box)
	for c: Array in r.get("change", []):
		box.add_child(_prop(c[0], String(c[1]) + (" → " + String(c[2]) if String(c[2]) != "" else ""), w))

func _elements(vb: Control, i: int, w: float) -> void:
	var list: Array = _rows[i]["elements"]
	if list.is_empty():
		return
	vb.add_child(CardDeck.label(String(_rows[i].get("el_word", "Стихия")), 17, 0.75, false))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	for e: Dictionary in list:
		var on: bool = e["on"]
		var c := CardDeck.card(on, CardDeck.GOLD if e["can"] else Color.WHITE)
		var b: Button = c[0]
		b.custom_minimum_size = Vector2(floorf((w - 8.0 * (list.size() - 1)) / list.size()), 116.0)
		b.disabled = not bool(e["can"])
		b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("normal"))
		b.tooltip_text = "%s: %s" % [e["title"], e["tell"]]
		for n: Dictionary in e["needs"]:
			if int(n["have"]) < int(n["need"]) and String(n["where"]) != "":
				b.tooltip_text += "\n%s: %s" % [n["name"], n["where"]]
		var v: VBoxContainer = c[1]
		for sd: String in ["left", "top", "right", "bottom"]:
			v.set("offset_" + sd, 5 if sd in ["left", "top"] else -5)
		v.add_theme_constant_override("separation", 1)
		v.add_child(_pic(e["icon"], 30.0, not on and not bool(e["can"])))
		v.add_child(CardDeck.label(e["title"], 16, 1.0 if on or e["can"] else 0.75))
		if on:
			v.add_child(CardDeck.label("на вещи", 14, 0.7))
		else:
			for n: Dictionary in e["needs"]:
				var h := _chip(n, 20.0)
				h.size_flags_horizontal = SIZE_SHRINK_CENTER
				v.add_child(h)
		b.pressed.connect(func() -> void:
			_sel = i
			element.emit(i, int(e["id"])))
		row.add_child(b)

# свойства по одному в строке: слева что, справа сколько. Слова без числа — своей строкой
func _props(vb: Control, r: Dictionary, w: float) -> void:
	var rows: Array = (r.get("props", []) as Array) + Array(String(r.get("effect", "")).replace("  ·  ", "\n").split("\n", false))
	if rows.is_empty():
		return
	var box := GridContainer.new()
	box.columns = 2 if kind == SHOW and rows.size() > 2 else 1      # под витриной высоты мало
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("h_separation", 28)
	box.add_theme_constant_override("v_separation", 2)
	vb.add_child(box)
	for t: String in rows:
		var said := PackedStringArray()      # фразы без чисел, идущие подряд, остаются одной строкой
		for s: String in t.split(". ", false):
			var p := _split(s)
			if p.is_empty():
				said.append(s)
				continue
			_said(box, said, w)
			box.add_child(_prop(p[0], p[1], w))
		_said(box, said, w)

func _said(box: Control, said: PackedStringArray, w: float) -> void:
	if not said.is_empty():
		var l := _wrap(". ".join(said), 17, 1.0, w)
		l.modulate = WARM
		box.add_child(l)
		said.clear()

## «Урон 12.6» → [Урон, 12.6]; «Слизень: 3 удара вместо 5» → [Слизень, 3 удара вместо 5]. Не свойство — []
static func _split(s: String) -> PackedStringArray:
	if _num == null:
		_num = RegEx.create_from_string("^([^\\d,:—(]{2,26}?)(?:: | — | )((?:на )?[+x−-]?\\d[^,:]{0,24}|\\[[^\\]]+\\])$")
		_one_word = RegEx.create_from_string("^(\\S{3,18}): ([^,:]{2,34})$")
	for e: RegEx in [_num, _one_word]:
		var m := e.search(s)
		if m != null:
			return [m.get_string(1), m.get_string(2)]
	return []

static var _num: RegEx
static var _one_word: RegEx

func _prop(nm: String, val: String, w: float) -> Control:
	var p := PanelContainer.new()
	p.set_meta("no_glass", true)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.custom_minimum_size.x = w
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.border_color = Color(1, 1, 1, 0.14)
	st.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	h.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(h)
	var a := CardDeck.label(nm, 17, 0.75, false)
	a.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(a)
	var b := CardDeck.label(val, 19, 1.0, false)
	b.modulate = WARM
	h.add_child(b)
	return p

func _buttons(i: int) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(_do(i, 200.0, 24))
	if bool(_rows[i].get("now", false)):
		var b := Button.new()
		b.text = "Приготовить и съесть"
		b.focus_mode = FOCUS_NONE
		b.disabled = not bool(_rows[i].get("can", false))
		b.pressed.connect(func() -> void:
			_sel = i
			make.emit(i, true))
		h.add_child(b)
	return h

# w — ширина: без неё надпись в первый кадр считает себя очень высокой и распирает окно
func _wrap(t: String, px: int, a: float, w: float) -> Label:
	var l := CardDeck.label(t, px, a, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w
	l.add_theme_constant_override("line_spacing", -3)
	return l

func _need(n: Dictionary, w: float) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(_pic(n["icon"], 44.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(v)
	v.add_child(CardDeck.label(String(n["name"]), 18, 1.0, false))
	if String(n["where"]) != "":
		v.add_child(_wrap(String(n["where"]), 14, 0.6, w - 130.0))
	var c := CardDeck.label("%d/%d" % [int(n["have"]), int(n["need"])], 20)
	c.modulate = OK if int(n["have"]) >= int(n["need"]) else NO
	h.add_child(c)
	return h

# ───── «ВИТРИНА»: выбранная вещь посередине, по две соседних с боков ─────

func _stage(i: int) -> Control:
	var all := Control.new()
	all.mouse_filter = MOUSE_FILTER_IGNORE
	var area := Vector2(%Box.size.x - UiLook.def().cards_pad * 2.0 - CardDeck.ARROW * 2.0, 0.0)
	var mid := area.x * 0.5
	for k: int in [-2, 2, -1, 1]:
		if i + k < 0 or i + k >= _rows.size():
			continue
		var r: Dictionary = _rows[i + k]
		var s := 170.0 if absi(k) == 1 else 120.0
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.add_theme_stylebox_override("normal", CardDeck.style(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.16)))
		b.add_theme_stylebox_override("hover", CardDeck.style(Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.7)))
		b.add_theme_stylebox_override("pressed", CardDeck.style(Color(1, 1, 1, 0.2), CardDeck.GOLD))
		b.size = Vector2(s, s)
		b.position = Vector2(mid + signf(k) * (270.0 if absi(k) == 1 else 440.0) - s * 0.5, 150.0 - s * 0.5)
		b.modulate.a = 0.85 if absi(k) == 1 else 0.5
		var p := _pic(r.get("icon"), 0.0, not bool(r.get("can", false)))
		p.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 18)
		b.add_child(p)
		b.pressed.connect(func() -> void: (%Body.get_child(0) as CardDeck).turn(k))
		all.add_child(b)
	var r: Dictionary = _rows[i]
	var frame := Panel.new()
	frame.set_meta("no_glass", true)
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", CardDeck.style(Color(CardDeck.GOLD, 0.12) if r.get("can", false) else Color(1, 1, 1, 0.08), Color(CardDeck.GOLD, 0.9) if r.get("can", false) else Color(1, 1, 1, 0.5), 2, 0.0, 20))
	frame.size = Vector2(200, 200)
	frame.position = Vector2(mid - 100.0, 40)
	all.add_child(frame)
	var big := _pic(r.get("icon"), 0.0)
	big.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 20)
	frame.add_child(big)
	var vb := VBoxContainer.new()
	vb.mouse_filter = MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 8)
	vb.position = Vector2(mid - 380.0, 256)
	vb.size = Vector2(760, 0)
	all.add_child(vb)
	vb.add_child(CardDeck.label(_name_of(r), 28))
	var words := String(r.get("desc", ""))
	if words != "":
		var d := CardDeck.label(words, 16, 0.85)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_constant_override("line_spacing", -3)
		vb.add_child(d)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	for n: Dictionary in r.get("needs", []):
		var t := PanelContainer.new()
		t.set_meta("no_glass", true)
		t.tooltip_text = String(n["where"])
		var full := int(n["have"]) >= int(n["need"])
		t.add_theme_stylebox_override("panel", CardDeck.style(Color(1, 1, 1, 0.07), Color(OK if full else NO, 0.6), 1, 8.0, 12))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		t.add_child(h)
		h.add_child(_pic(n["icon"], 46.0))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -5)
		h.add_child(v)
		v.add_child(CardDeck.label(String(n["name"]), 16, 0.9, false))
		var c := CardDeck.label("%d/%d" % [int(n["have"]), int(n["need"])], 18, 1.0, false)
		c.modulate = OK if full else NO
		v.add_child(c)
		row.add_child(t)
	var mid_box := CenterContainer.new()
	mid_box.mouse_filter = MOUSE_FILTER_IGNORE
	vb.add_child(mid_box)
	var list := VBoxContainer.new()
	mid_box.add_child(list)
	_props(list, r, 340.0)
	if _can_do(r):
		var bs := _buttons(i) as HBoxContainer
		bs.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_child(bs)
	return all

# ───── «ЗНАЧКИ»: ячейки слева, вещь справа ─────

func _cells(area: Vector2) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	%Body.add_child(row)
	var d := CardDeck.new()
	row.add_child(d)
	d.turned.connect(func(p: int) -> void: _page = p)
	d.gap = maxf(0.0, d.gap - 6.0)
	var at := Vector2(area.x * 0.58, area.y)
	if _rows.any(func(r: Dictionary) -> bool: return String(r.get("group", "")) != ""):
		_grouped(d, at)
	else:
		d.setup(at, 6, 6, _rows.size(), _page, _cell)
	_page = d.page
	var side := PanelContainer.new()
	side.set_meta("no_glass", true)
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	side.add_theme_stylebox_override("panel", CardDeck.style(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.22), 1, 20.0))
	side.add_child(_page_of(_sel, true, area.x * 0.42 - 60.0))
	row.add_child(side)

# те же ячейки под заголовками. Страница — сколько рядов влезло; заголовок от своих ячеек не отрывается
const GROUP_H := 30.0

func _grouped(d: CardDeck, at: Vector2) -> void:
	var groups := {}
	for i in _rows.size():
		var k := [int(_rows[i].get("group_at", 0)), String(_rows[i].get("group", ""))]
		groups[k] = groups.get(k, []) + [i]
	var keys := groups.keys()
	keys.sort()
	var inner := at - Vector2(CardDeck.ARROW * 2.0, CardDeck.DOTS + 6.0)
	var s := floorf((inner.x - d.gap * 5.0) / 6.0)
	var tall := floorf(minf(s, (inner.y - d.gap * 5.0) / 6.0))
	var sheets: Array = [[]]      # на листе: [y, заголовок или номер, столбец]
	var y := 0.0
	for k: Array in keys:
		var head := GROUP_H if k[1] != "" else 0.0
		var list: Array = groups[k]
		for from in range(0, list.size(), 6):
			var h := (head if from == 0 else 0.0) + tall
			if y > 0.0 and y + h > inner.y:
				sheets.append([])
				y = 0.0
			if from == 0 and head > 0.0:
				sheets[-1].append([y, k[1], 0])
				y += head
			for j in mini(6, list.size() - from):
				sheets[-1].append([y, list[from + j], j])
			y += tall + d.gap
	if _to_sel:      # окно открылось: на той странице, где выбранное
		_page = maxi(0, sheets.find_custom(func(sh: Array) -> bool: return sh.any(func(x: Array) -> bool: return x[1] is int and x[1] == _sel)))
		_to_sel = false
	d.setup(at, 1, 1, sheets.size(), _page, func(p: int) -> Control:
		var all := Control.new()
		all.mouse_filter = MOUSE_FILTER_IGNORE
		for x: Array in sheets[p]:
			var c: Control = CardDeck.label(x[1], 17, 0.75, false) if x[1] is String else _cell(x[1])
			all.add_child(c)
			c.position = Vector2(float(x[2]) * (s + d.gap), x[0])
			c.size = Vector2(inner.x, GROUP_H) if x[1] is String else Vector2(s, tall)
		return all)

func _cell(i: int) -> Control:
	var r: Dictionary = _rows[i]
	var can: bool = r.get("can", false)
	var c := CardDeck.card(i == _sel, CardDeck.GOLD if can else Color.WHITE)
	var vb: VBoxContainer = c[1]
	for s: String in ["left", "top", "right", "bottom"]:
		vb.set("offset_" + s, 6 if s in ["left", "top"] else -6)
	var p := _pic(r.get("icon"), 30.0, not can)
	p.size_flags_vertical = SIZE_EXPAND_FILL
	vb.add_child(p)
	if r.has("steps"):
		var m := _marks(r["steps"], 7.0)
		m.size_flags_horizontal = SIZE_SHRINK_CENTER
		vb.add_child(m)
	if r.get("el") != null:
		var e := _pic(r["el"], 20.0)
		e.position = Vector2(6, 5)
		e.size = Vector2(20, 20)
		(c[0] as Button).add_child(e)
	(c[0] as Button).pressed.connect(func() -> void:
		_sel = i
		_build())
	return c[0]
