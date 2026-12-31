extends Control
## КАРТА В КАРТОЧКЕ ПОСЫЛКИ: кусок большой карты, откуда и куда нести, пешая дорога. Размер — в сцене npc_dialog.tscn.
## Что показать, собирает 12g_delivery.gd (_card_map).

@export var water := Color(0.16, 0.3, 0.42, 0.9)   ## под картой: видно там, где вода и где ещё не открыто

const Way := preload("res://scripts/dungeon/12g_delivery.gd")

var _d := {}
var _pic: Control = null   # сама карта, под метками: у неё свои краски (шейдер)

func put(d: Dictionary) -> void:
	_d = d
	if _pic == null:
		var back := ColorRect.new()
		back.color = water
		back.set_anchors_preset(Control.PRESET_FULL_RECT)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.show_behind_parent = true
		add_child(back)
		_pic = Control.new()
		_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pic.show_behind_parent = true
		_pic.draw.connect(_draw_pic)
		add_child(_pic)
	var look: Dictionary = d["look"]
	_pic.material = look["mat"]
	_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if look["mat"] != null else CanvasItem.TEXTURE_FILTER_NEAREST
	_pic.queue_redraw()
	queue_redraw()

func _at(c: Vector2i) -> Vector2:
	var v: Rect2 = _d["view"]
	return (Vector2(c) + Vector2(0.5, 0.5) - v.position) / v.size * size

func _draw_pic() -> void:
	var all := Rect2(Vector2.ZERO, _d["cells"])
	var v: Rect2 = _d["view"]
	var src := v.intersection(all)   # у края мира картинка кончается раньше окна
	if not src.has_area():
		return
	var m := _pic.material as ShaderMaterial
	if m != null:
		m.set_shader_parameter("reg", Rect2(src.position / all.size, src.size / all.size))
		m.set_shader_parameter("px", size.x / v.size.x)
	_pic.draw_texture_rect_region((_d["look"] as Dictionary)["tex"], Rect2((src.position - v.position) / v.size * size, src.size / v.size * size), src)

func _draw() -> void:
	if _d.is_empty():
		return
	var way: Array = _d["way"]
	if way.size() > 1:
		var pts := PackedVector2Array()
		for i in range(0, way.size(), 2):
			pts.append(_at(way[i]))
		pts.append(_at(way[-1]))
		draw_polyline(pts, Color(0, 0, 0, 0.55), 5.0, true)
		draw_polyline(pts, _d["route_color"], 2.5, true)
	var short: Array = _d.get("short", [])
	for i in range(0, short.size() - 4, 5):   # короткая дорога, которую стерегут, — пунктиром
		draw_line(_at(short[i]), _at(short[i + 3]), Color(0, 0, 0, 0.5), 4.0)
		draw_line(_at(short[i]), _at(short[i + 3]), _d["hard_color"], 2.0)
	for c: Vector2i in _d.get("foes", []):
		Way.foe_mark(self, _at(c), 7.0, _d["hard_color"])
	var gold: Color = _d["goal_color"]
	var b := _at(_d["to"])
	var main := _word_at(b + Vector2(8, 0), String(_d["title"]), 16)
	for s: Array in _d["spots"]:
		var p := _at(s[0])
		if Rect2(Vector2.ZERO, size).has_point(p):
			if not bool(_d["names"]):   # весь мир целиком — имена легли бы друг на друга
				draw_circle(p, 3.5, Color(0, 0, 0, 0.5))
				draw_circle(p, 2.2, Color(1, 1, 1, 0.75))
				continue
			draw_circle(p, 5.0, Color(0, 0, 0, 0.6))
			draw_circle(p, 3.0, Color(1, 1, 1, 0.9))
			if not _word_at(p, String(s[1]), 13).intersects(main):   # имя места, куда нести, важнее
				_word(p, String(s[1]), Color(1, 1, 1, 0.8), 13)
	var a := _at(_d["from"])
	draw_circle(a, 7.0, Color(0, 0, 0, 0.7))
	draw_circle(a, 5.0, Color(1.0, 0.3, 0.2))
	draw_circle(b, 8.0, Color(0, 0, 0, 0.7))
	draw_circle(b, 6.0, gold)
	draw_arc(b, 13.0, 0.0, TAU, 40, Color(0, 0, 0, 0.6), 4.5, true)
	draw_arc(b, 13.0, 0.0, TAU, 40, gold, 2.5, true)
	_word(b + Vector2(8, 0), tr(String(_d["title"])), gold, 16)

# где встанет подпись: справа от точки, а не влезает — слева
func _word_at(p: Vector2, t: String, px: int) -> Rect2:
	var w := get_theme_default_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := p.x + 10.0
	if x + w > size.x - 4.0:
		x = maxf(4.0, p.x - 26.0 - w)
	return Rect2(x, p.y - px * 0.65, w, px)

func _word(p: Vector2, t: String, col: Color, px: int) -> void:
	var f := get_theme_default_font()
	var at := _word_at(p, t, px).position + Vector2(0, px)
	draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.75))
	draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
