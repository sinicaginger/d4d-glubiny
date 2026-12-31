extends Control
## Цель справа под мини-картой (13e3_goal.gd): картинка, слово, чего не хватает со счётчиком. Подобранное прилетает сюда.
## Собрано всё — карточка светится, и на ней клавиша. Над нужным в мире — значок; не видно его — он у края экрана, в ту сторону и идти.

const INK := Color(1.0, 0.97, 0.9)
const GOLD := Color(1.0, 0.82, 0.4)

var top := 216.0          # под мини-картой
var map_w := 184.0        # её ширина: карточка стоит по её середине
var _card: PanelContainer
var _style: StyleBoxFlat
var _pic: TextureRect
var _title: Label
var _needs: HBoxContainer
var _key: Label
var _word: Label
var _go: HBoxContainer
var _rows := {}          # id → {box, pic, num, have}
var _air := {}           # id → сколько летит
var _shape := ""
var _ready_now := false
var _mark_at := Vector2.INF
var _mark_dir := Vector2.ZERO
var _mark_pic: Texture2D
var _mark_text := ""
var _mark_a := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.set_meta("no_glass", true)
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.05, 0.05, 0.08, 0.62)
	_style.set_corner_radius_all(10)
	_style.set_border_width_all(1)
	_style.content_margin_left = 8.0
	_style.content_margin_right = 12.0
	_style.content_margin_top = 4.0
	_style.content_margin_bottom = 4.0
	_card.add_theme_stylebox_override("panel", _style)
	add_child(_card)
	var row := _box(8)
	_card.add_child(row)
	_pic = _image(38.0)
	row.add_child(_pic)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)
	_title = _label(18)
	col.add_child(_title)
	_needs = _box(10)
	col.add_child(_needs)
	_go = _box(6)
	col.add_child(_go)
	_key = _label(15)
	var cap := StyleBoxFlat.new()
	cap.bg_color = GOLD
	cap.set_corner_radius_all(5)
	cap.content_margin_left = 7.0
	cap.content_margin_right = 7.0
	_key.add_theme_stylebox_override("normal", cap)
	_key.add_theme_color_override("font_color", Color(0.16, 0.1, 0.04))
	_key.add_theme_constant_override("outline_size", 0)
	_go.add_child(_key)
	_word = _label(17)
	_word.add_theme_color_override("font_color", GOLD)
	_go.add_child(_word)
	_card.hide()

func _box(gap: int) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_constant_override("separation", gap)
	return b

func _image(px: float) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.pivot_offset = Vector2(px, px) * 0.5
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _label(px: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", INK)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _set_pic(t: TextureRect, tex: Texture2D) -> void:
	if t.texture != tex and tex != null:
		IconVox.put(t, tex)

## g: {key, title, pic, needs: [{id, pic, have, n}], word, cap}; пусто — цели нет
func show_goal(g: Dictionary) -> void:
	if g.is_empty():
		_card.hide()
		_shape = ""
		_air.clear()
		return
	var fresh := not _card.visible
	_card.show()
	var shape := "%s|%s" % [g["key"], (g["needs"] as Array).map(func(n: Dictionary) -> String: return n["id"])]
	if shape != _shape:
		_shape = shape
		_air.clear()
		_rows.clear()
		for c in _needs.get_children():
			_needs.remove_child(c)
			c.queue_free()
		for n: Dictionary in g["needs"]:
			var b := _box(3)
			var p := _image(24.0)
			_set_pic(p, n["pic"])
			b.add_child(p)
			var l := _label(17)
			b.add_child(l)
			_needs.add_child(b)
			_rows[n["id"]] = {"pic": p, "num": l, "have": -1}
		if not fresh:
			_pop(_pic, 1.45)
	_set_pic(_pic, g["pic"])
	_title.text = g["title"]
	var full := true
	for n: Dictionary in g["needs"]:
		var r: Dictionary = _rows[n["id"]]
		var have := clampi(int(n["have"]) - int(_air.get(n["id"], 0)), 0, int(n["n"]))
		full = full and have >= int(n["n"])
		if have != int(r["have"]):
			if int(r["have"]) >= 0 and have > int(r["have"]):
				_pop(r["pic"], 1.6)
			r["have"] = have
			(r["num"] as Label).text = "%d / %d" % [have, n["n"]]
			(r["num"] as Label).add_theme_color_override("font_color", GOLD if have >= int(n["n"]) else INK)
	_ready_now = full and String(g["word"]) != ""
	_needs.visible = not _rows.is_empty() and not _ready_now
	_go.visible = _ready_now
	_word.text = g["word"]
	_key.text = g["cap"]
	_key.visible = String(g["cap"]) != ""

func _pop(c: Control, k: float) -> void:
	c.scale = Vector2.ONE * k
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## подобранное летит из мира в свою ячейку
func fly_in(id: String, from: Vector2, tex: Texture2D) -> void:
	if not _rows.has(id):
		return
	_air[id] = int(_air.get(id, 0)) + 1
	var shape := _shape
	_fly(from, ((_rows[id] as Dictionary)["pic"] as Control).get_global_rect().get_center() - global_position, tex, 32.0, func() -> void:
		if shape == _shape:
			_air[id] = maxi(0, int(_air.get(id, 0)) - 1))

## сделанное летит с карточки туда, где теперь лежит
func fly_out(to: Vector2, tex: Texture2D) -> void:
	_fly(_pic.get_global_rect().get_center() - global_position, to, tex, 38.0, Callable())

func _fly(a: Vector2, b: Vector2, tex: Texture2D, px: float, done: Callable) -> void:
	var t := _image(px)
	_set_pic(t, tex)
	add_child(t)
	t.size = Vector2(px, px)
	var mid := (a + b) * 0.5 + Vector2(0.0, -70.0)
	var tw := create_tween()
	tw.tween_property(t, "scale", Vector2.ONE, 0.2).from(Vector2.ONE * 0.4)
	tw.parallel().tween_method(func(k: float) -> void:
		t.position = a.lerp(mid, k).lerp(mid.lerp(b, k), k) - t.size * 0.5, 0.0, 1.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if done.is_valid():
			done.call()
		t.queue_free())

## сколько места карточка заняла под картой
func height() -> float:
	return _card.size.y + 8.0 if _card.visible else 0.0

## at — где нужное на экране, dir — куда к нему, если его не видно (иначе ноль)
func set_mark(at: Vector2, dir: Vector2, tex: Texture2D, text: String) -> void:
	if at.is_finite():
		if _card.visible and _card.get_rect().grow(30.0).has_point(at):   # не поверх карточки
			at.x = _card.position.x - 30.0
		_mark_at = at if not _mark_at.is_finite() or _mark_a <= 0.0 else _mark_at.lerp(at, 0.35)
		_mark_dir = dir
		_mark_pic = tex
		_mark_text = text
	_mark_a = move_toward(_mark_a, 1.0 if at.is_finite() else 0.0, 0.06)

func _process(_d: float) -> void:
	if _card.visible:
		_card.reset_size()
		_card.position = Vector2(size.x - 18.0 - maxf(_card.size.x, (map_w + _card.size.x) * 0.5), top)
		var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
		_style.border_color = Color(GOLD, 0.55 + 0.45 * k) if _ready_now else Color(INK, 0.22)
		_style.bg_color = Color(0.22, 0.15, 0.05, 0.72) if _ready_now else Color(0.05, 0.05, 0.08, 0.62)
	queue_redraw()

func _draw() -> void:
	if _mark_a <= 0.0 or _mark_pic == null or not _mark_at.is_finite():
		return
	var r := 15.0
	var a := _mark_a
	if _mark_dir != Vector2.ZERO:
		var n := _mark_dir.orthogonal()
		var tip := _mark_at + _mark_dir * (r + 11.0)
		draw_colored_polygon(PackedVector2Array([tip, _mark_at + _mark_dir * (r + 3.0) + n * 6.5, _mark_at + _mark_dir * (r + 3.0) - n * 6.5]), Color(0.99, 0.95, 0.84, a))
	else:
		draw_colored_polygon(PackedVector2Array([_mark_at + Vector2(0, r + 8.0), _mark_at + Vector2(-6, r - 2.0), _mark_at + Vector2(6, r - 2.0)]), Color(0.99, 0.95, 0.84, 0.95 * a))
	draw_circle(_mark_at, r, Color(0.99, 0.95, 0.84, 0.95 * a))
	draw_arc(_mark_at, r, 0.0, TAU, 40, Color(0.36, 0.25, 0.12, 0.9 * a), 1.8, true)
	draw_texture_rect(_mark_pic, Rect2(_mark_at - Vector2(11.5, 11.5), Vector2(23, 23)), false, Color(1, 1, 1, a))
	if _mark_text != "":
		var f := get_theme_default_font()
		var word := tr(_mark_text)
		var at := _mark_at + Vector2(-40.0, -r - 5.0)
		draw_string_outline(f, at, word, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 14, 5, Color(0, 0, 0, 0.6 * a))
		draw_string(f, at, word, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 14, Color(INK, a))
