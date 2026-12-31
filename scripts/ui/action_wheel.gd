class_name ActionWheel
extends Control
## КОЛЕСО ДЕЙСТВИЙ: только вид. Пункты и выбор даёт подземелье (scripts/dungeon/13d_wheel.gd), размеры и цвета — config/wheel.tres.
## Кольцо — то же стекло, что у панелей (scenes/ui/glass.tres), шрифт — из темы.

# части колеса: [середина дуги, ширина дуги, мест] в градусах, 0 — вправо, 90 — вниз. Места постоянные, рука их запоминает
const PARTS := {"things": [-90.0, 180.0, 0], "camp": [135.0, 90.0, 5], "friends": [67.5, 45.0, 3], "cargo": [22.5, 45.0, 2]}
const ASK_STEP := 17.0          # место на одного друга в части «Попроси друга», градусов
const FULL := {"asks": "Попроси друга"}      # название части, если в wheel.tres её нет
const POP := 0.12      # за сколько секунд раскрывается (настоящих: время в игре почти стоит)

var _d: WheelDef
var arcs := PARTS         # части с учётом того, есть ли кого просить: arcs_for
var _items: Array[Dictionary] = []
var _sel := -1
var _born := 0
var _ring := Control.new()
var _top := Control.new()

## друзья с большими умениями стоят справа, вещи сдвигаются влево. asks — сколько друзей, cargo — несёт ли герой посылку
static func arcs_for(asks: int, cargo: bool) -> Dictionary:
	if asks <= 0:
		return PARTS
	var out := PARTS.duplicate()
	var low := 15.0 if cargo else 45.0
	if cargo:
		out["cargo"] = [30.0, 30.0, 2]
	else:
		out.erase("cargo")
	var w := maxf(34.0, ASK_STEP * asks)
	out["asks"] = [low - w * 0.5, w, 0]
	out["things"] = [(-180.0 + low - w) * 0.5, 180.0 + low - w, 0]
	return out

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	theme = load("res://scenes/ui/game_theme.tres")
	for c: Control in [_ring, _top]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.set_anchors_preset(PRESET_FULL_RECT)
		add_child(c)
	draw.connect(func() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, _d.dim * _pop())))
	_ring.draw.connect(_draw_ring)
	_top.draw.connect(_draw_top)
	_top.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func open(d: WheelDef, items: Array[Dictionary], glass: bool) -> void:
	_d = d
	_items = items
	_sel = -1
	_born = Time.get_ticks_msec()
	_ring.material = load("res://scenes/ui/glass.tres") if glass else null
	show()
	_redraw()

func choose(i: int) -> void:
	_sel = i
	_redraw()

func _process(_dt: float) -> void:
	if visible:
		_redraw()   # раскрывается, а иконки в первый раз дорисовываются на глазах

func _redraw() -> void:
	queue_redraw()
	_ring.queue_redraw()
	_top.queue_redraw()

func _pop() -> float:
	return ease(clampf(float(Time.get_ticks_msec() - _born) / 1000.0 / POP, 0.0, 1.0), 0.4)

func _mid() -> float:
	return _d.radius * lerpf(0.86, 1.0, _pop())

func _steps(arc: float) -> int:
	return maxi(3, int(absf(arc) / 0.05))

func _sector(from: float, to: float, r0: float, r1: float) -> PackedVector2Array:
	var c := size * 0.5
	var pts := PackedVector2Array()
	var n := _steps(to - from)
	for i in n + 1:
		pts.append(c + Vector2.from_angle(lerpf(from, to, float(i) / float(n))) * r1)
	for i in n + 1:
		pts.append(c + Vector2.from_angle(lerpf(to, from, float(i) / float(n))) * r0)
	return pts

func _draw_ring() -> void:
	var r := _mid()
	var b := _d.band * 0.5
	for i in 8:   # целиком кольцо одним многоугольником не нарисовать
		_ring.draw_colored_polygon(_sector(TAU * float(i) / 8.0, TAU * float(i + 1) / 8.0, r - b, r + b), _d.back)
	for i in 4:   # середина: светлее кольца, чтобы название читалось и поверх героя
		_ring.draw_colored_polygon(_sector(TAU * float(i) / 4.0, TAU * float(i + 1) / 4.0, 0.0, r - b).slice(0, -_steps(TAU / 4.0)), Color(_d.back, _d.back.a * 0.65))
	if _sel >= 0:
		var e := _items[_sel]
		_ring.draw_colored_polygon(_sector(float(e["a"]) - float(e["half"]), float(e["a"]) + float(e["half"]), r - b, r + b), _d.pick)

func _draw_top() -> void:
	var c := size * 0.5
	var r := _mid()
	var b := _d.band * 0.5
	var k := _pop()
	var thin := Color(_d.line, _d.line.a * k)
	var faint := Color(_d.line, _d.line.a * 0.28 * k)
	_top.draw_arc(c, r - b, 0.0, TAU, 128, thin, 1.2, true)
	_top.draw_arc(c, r + b, 0.0, TAU, 128, thin, 1.2, true)
	# границы частей ярче, между соседями бледнее
	for part: String in arcs:
		for s: float in [-0.5, 0.5]:
			var dir := Vector2.from_angle(deg_to_rad(float(arcs[part][0]) + float(arcs[part][1]) * s))
			_top.draw_line(c + dir * (r - b), c + dir * (r + b), Color(thin, thin.a * 0.6), 1.5, true)
	var shown := {}
	for e in _items:
		shown[e["part"]] = true
		for s: float in [-1.0, 1.0]:
			var dir := Vector2.from_angle(float(e["a"]) + float(e["half"]) * s)
			_top.draw_line(c + dir * (r - b), c + dir * (r + b), faint, 1.0, true)
	for i in _items.size():
		var e := _items[i]
		var at := c + Vector2.from_angle(float(e["a"])) * r
		var s := _d.icon * (1.22 if i == _sel else 1.0)
		var tex: Texture2D = e["icon"]
		if tex != null:
			var ts := tex.get_size() * s / maxf(tex.get_width(), tex.get_height())
			_top.draw_texture_rect(tex, Rect2(at - ts * 0.5, ts), false, Color(1, 1, 1, k * (1.0 if i == _sel or _sel < 0 else 0.8) * (0.4 if bool(e.get("dim", false)) else 1.0)))
		if float(e.get("rest", 1.0)) < 1.0:      # ещё отдыхает: дуга показывает, сколько прошло
			_top.draw_arc(at, _d.icon * 0.52, -PI * 0.5, -PI * 0.5 + TAU * float(e["rest"]), 28, Color(thin, thin.a * 0.8), 2.0, true)
		if bool(e["now"]):   # в руке
			var a := float(e["a"])
			_top.draw_arc(c, r - b + 4.0, a - float(e["half"]) * 0.55, a + float(e["half"]) * 0.55, 12, thin, 3.0, true)
		if int(e["n"]) > 1:
			_text("×%d" % int(e["n"]), at + Vector2(0, _d.icon * 0.5 + 9.0), 80.0, _d.text_size, thin)
	if _sel >= 0:
		var e := _items[_sel]
		for q: float in [r - b, r + b]:
			_top.draw_arc(c, q, float(e["a"]) - float(e["half"]), float(e["a"]) + float(e["half"]), 24, Color(_d.line, k), 3.0, true)
	# названия частей — снаружи, на своих местах
	for part: String in shown:
		var name_ := tr(String(_d.parts.get(part, FULL.get(part, ""))))
		var a := deg_to_rad(float(arcs[part][0]))
		var font := get_theme_font(&"font", &"Label")
		var half := font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.ui_px(_d.text_size)).x * 0.5
		var dir := Vector2.from_angle(a)
		_text(name_, c + dir * (r + b + 16.0) + Vector2(dir.x * half, dir.y * 4.0), 300.0, _d.text_size, thin)
	# середина: что выбрано
	var w := (r - b) * 1.62
	if _items.is_empty():
		_text("Сейчас здесь ничего не сделать", c, w, _d.text_size, thin)
	elif _sel < 0:
		_text("Поведи в сторону нужного", c, w, _d.text_size, Color(thin, thin.a * 0.7))
	else:
		var title := _para(String(_items[_sel]["title"]), &"Button", _d.title_size, w)
		var about := _para(String(_items[_sel]["text"]), &"Label", _d.text_size, w)
		var th := title.get_size().y
		var y := c.y - (th + (about.get_size().y if _items[_sel]["text"] != "" else 0.0)) * 0.5
		_put(title, Vector2(c.x - w * 0.5, y), Color(_d.line, k))
		if _items[_sel]["text"] != "":
			_put(about, Vector2(c.x - w * 0.5, y + th), thin)

func _para(t: String, kind: StringName, px: int, w: float) -> TextParagraph:
	var p := TextParagraph.new()
	p.alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.width = w
	p.max_lines_visible = 4
	p.add_string(tr(t), get_theme_font(&"font", kind), Game.ui_px(px))
	return p

func _put(p: TextParagraph, at: Vector2, col: Color) -> void:
	p.draw_outline(_top.get_canvas_item(), at, 5, Color(0, 0, 0, 0.75 * col.a))
	p.draw(_top.get_canvas_item(), at, col)

# строка серединой в точке
func _text(t: String, at: Vector2, w: float, px: int, col: Color) -> void:
	var p := _para(t, &"Label", px, w)
	_put(p, at - p.get_size() * Vector2(0, 0.5) - Vector2(w * 0.5, 0), col)
