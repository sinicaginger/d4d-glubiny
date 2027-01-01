class_name CardDeck
extends VBoxContainer
## КОЛОДА КАРТОЧЕК: одинаковые карточки по страницам вместо полосы прокрутки. Бестиарий (creature_album.gd) и крафт (craft_panel.gd).
## Листается стрелками по бокам, точками снизу, двумя пальцами или колесом, клавишами ← → и A D.
## Карточки строятся только для открытой страницы: так дешевле и по времени, и по моделям.

signal turned(page: int)

const GOLD := Color(1.0, 0.86, 0.5)
const ARROW := 46.0          # место под стрелку сбоку
const DOTS := 26.0
const SWIPE := 2.5           # сколько нужно провести двумя пальцами, чтобы перелистнуть
const REST := 0.16           # секунд: столько тишины — и жест закончен: один взмах листает одну страницу

var cols := 4
var rows := 2
var count := 0
var page := 0
var gap := float(UiLook.def().cards_gap)   # между карточками; менять до setup
var make: Callable           # (номер) -> Control

var _grid := Control.new()
var _dots := Control.new()
var _prev: Button
var _next: Button
var _card := Vector2.ZERO
var _swipe := 0.0
var _quiet := 1.0        # сколько секунд пальцы молчат
var _swiped := false
var _tween: Tween

func _init() -> void:
	add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	_prev = _arrow("‹", -1)
	_next = _arrow("›", 1)
	row.add_child(_prev)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_grid)
	row.add_child(_next)
	_dots.custom_minimum_size.y = DOTS
	_dots.draw.connect(_draw_dots)
	_dots.gui_input.connect(_dots_input)
	add_child(_dots)

## место под колоду целиком вместе со стрелками и точками; размер карточки считается отсюда
func setup(area: Vector2, c: int, r: int, n: int, at: int, maker: Callable) -> void:
	cols = c
	rows = r
	count = n
	make = maker
	page = clampi(at, 0, pages() - 1)
	var inner := area - Vector2(ARROW * 2.0, DOTS + 6.0)
	_card = ((inner - Vector2(gap * (cols - 1), gap * (rows - 1))) / Vector2(cols, rows)).floor()
	_grid.custom_minimum_size = inner
	_fill(0)

func card_size() -> Vector2:
	return _card

func pages() -> int:
	return maxi(1, ceili(float(count) / float(cols * rows)))

func turn(step: int) -> void:
	var to := clampi(page + step, 0, pages() - 1)
	if to == page:
		return
	page = to
	turned.emit(page)
	_fill(step)

func _fill(step: int) -> void:
	for ch: Node in _grid.get_children():
		_grid.remove_child(ch)
		ch.queue_free()
	var sheet := Control.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.add_child(sheet)
	var from := page * cols * rows
	for i in mini(cols * rows, count - from):
		var c: Control = make.call(from + i)
		c.custom_minimum_size = _card
		c.size = _card
		c.position = Vector2(i % cols, i / cols) * (_card + Vector2(gap, gap))
		sheet.add_child(c)
	for b: Button in [_prev, _next]:
		var on := page > 0 if b == _prev else page < pages() - 1
		b.disabled = not on
		b.modulate.a = 1.0 if on else 0.0   # место остаётся, карточки не прыгают
	_dots.queue_redraw()
	if _tween != null:
		_tween.kill()
	if step != 0 and is_inside_tree():
		sheet.position.x = 36.0 * step
		sheet.modulate.a = 0.0
		_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_tween.tween_property(sheet, "position:x", 0.0, 0.2)
		_tween.tween_property(sheet, "modulate:a", 1.0, 0.16)

func _arrow(t: String, step: int) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.x = ARROW
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 54)
	for s: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	b.add_theme_color_override("font_hover_color", GOLD)
	b.pressed.connect(turn.bind(step))
	return b

# ───── ТОЧКИ ─────

func _dot_at(i: int) -> Vector2:
	return Vector2(_dots.size.x * 0.5 + (float(i) - float(pages() - 1) * 0.5) * 22.0, DOTS * 0.5)

func _draw_dots() -> void:
	if pages() < 2:
		return
	for i in pages():
		_dots.draw_circle(_dot_at(i), 5.5 if i == page else 3.5, GOLD if i == page else Color(1, 1, 1, 0.45), true, -1.0, true)

func _dots_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	for i in pages():
		if absf(mb.position.x - _dot_at(i).x) < 11.0:
			turn(i - page)
			return

# ───── ЖЕСТЫ И КЛАВИШИ ─────

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or count == 0:
		return
	if ev is InputEventPanGesture:
		var p := (ev as InputEventPanGesture).delta
		_swipe_by(p.x if absf(p.x) > absf(p.y) else p.y)
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var b := (ev as InputEventMouseButton).button_index
		if b >= MOUSE_BUTTON_WHEEL_UP and b <= MOUSE_BUTTON_WHEEL_RIGHT:
			_swipe_by(SWIPE * (1.0 if b == MOUSE_BUTTON_WHEEL_DOWN or b == MOUSE_BUTTON_WHEEL_RIGHT else -1.0))
			get_viewport().set_input_as_handled()
	elif ev is InputEventKey and ev.is_pressed() and not get_viewport().gui_get_focus_owner() is LineEdit:
		var k := (ev as InputEventKey).physical_keycode
		var step := int(k == KEY_RIGHT or k == KEY_D) - int(k == KEY_LEFT or k == KEY_A)
		if step != 0:
			_flip(step)
			get_viewport().set_input_as_handled()

# долгий кадр (страница собирается) за тишину не считается, иначе один взмах листал бы дважды
func _process(dt: float) -> void:
	_quiet += minf(dt, 0.04)

# пальцы уже убраны, а тачпад ещё шлёт инерцию: до тишины второй раз не листаем
func _swipe_by(d: float) -> void:
	if _quiet > REST:
		_swipe = 0.0
		_swiped = false
	_quiet = 0.0
	if _swiped:
		return
	_swipe += d
	if absf(_swipe) >= SWIPE:
		_swiped = true
		_flip(1 if _swipe > 0.0 else -1)

# без кнопки: кнопки щёлкают сами
func _flip(step: int) -> void:
	if page + step >= 0 and page + step < pages():
		Audio.play("ui_click")
	turn(step)

# ───── ОБЩИЙ ВИД: карточка и переключатель разделов ─────

static func style(bg: Color, line: Color, w := 1, pad := 10.0, r := 14) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = line
	st.set_border_width_all(w)
	st.set_corner_radius_all(r)
	st.set_content_margin_all(pad)
	st.anti_aliasing_size = 0.8
	return st

## карточка-кнопка; всё, что внутри, кладётся в возвращённый VBox. gold — выделена
static func card(gold: bool, tint := Color.WHITE) -> Array:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.clip_contents = true
	var bg := Color(tint.r, tint.g, tint.b, 0.09) if tint != Color.WHITE else Color(1, 1, 1, 0.07)
	var line := Color(GOLD, 0.85) if gold else Color(1, 1, 1, 0.22)
	b.add_theme_stylebox_override("normal", style(bg, line, 2 if gold else 1))
	b.add_theme_stylebox_override("hover", style(Color(bg, bg.a + 0.1), Color(GOLD, 1.0) if gold else Color(1, 1, 1, 0.8), 2))
	b.add_theme_stylebox_override("pressed", style(Color(bg, bg.a + 0.16), GOLD, 2))
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 12
	vb.offset_right = -12
	vb.offset_top = 10
	vb.offset_bottom = -10
	vb.add_theme_constant_override("separation", 4)
	b.add_child(vb)
	return [b, vb]

static func label(t: String, px: int, a := 1.0, center := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", Game.ui_px(px))
	l.modulate.a = a
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

## переключатель разделов: слова, под открытым золотая черта. names — [[название, приписка]], приписка мельче
static func sections(names: Array, now: int, go: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", UiLook.def().cards_tabs)
	for i in names.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for s: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", 8)
		b.add_child(h)
		var l := label(names[i][0], 24)
		l.add_theme_font_override("font", load("res://scenes/ui/fonts/CormorantGaramond-Bold.ttf") if Game.cfg.ui_font == 0 else ThemeDB.fallback_font)
		h.add_child(l)
		if String(names[i][1]) != "":
			var n := label(names[i][1], 16, 0.7)
			n.size_flags_vertical = Control.SIZE_SHRINK_END
			h.add_child(n)
		h.modulate.a = 1.0 if i == now else 0.5
		var line := ColorRect.new()
		line.color = GOLD
		line.visible = i == now
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		line.offset_top = -2
		b.add_child(line)
		var fit := func() -> void: b.custom_minimum_size = h.get_combined_minimum_size() + Vector2(0, 6)
		h.minimum_size_changed.connect(fit)
		b.ready.connect(fit)
		b.mouse_entered.connect(func() -> void: h.modulate.a = 1.0)
		b.mouse_exited.connect(func() -> void: h.modulate.a = 1.0 if i == now else 0.5)
		b.pressed.connect(func() -> void:
			if i != now:
				go.call(i))
		row.add_child(b)
	return row
