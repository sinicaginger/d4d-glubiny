class_name SlotMark
extends Control
## Ячейка в светлом виде вместо рамки: пустая — точка, выбранная — ромбик под вещью, редкая — цветная черта.
## round_ — ячейка одежды: светлый круг.

var round_ := false
var place := "win"
var _empty := true
var _sel := false
var _col := Color(0, 0, 0, 0)

static func put(p: Control, place_: String, empty: bool, sel: bool, rare: Color) -> void:
	var m := p.get_node_or_null("Mark") as SlotMark
	if m == null:
		m = SlotMark.new()
		m.name = "Mark"
		m.place = place_
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.set_anchors_preset(Control.PRESET_FULL_RECT)
		m.set_meta("look_self", false)
		m.show_behind_parent = true
		p.add_child(m)
		p.move_child(m, 0)
	m.round_ = p.get_meta("look_round", false)
	m._empty = empty
	m._sel = sel
	m._col = rare
	m.show()
	m.queue_redraw()

func _ready() -> void:
	UiLook.me.changed.connect(queue_redraw)

func _draw() -> void:
	var md := UiLook.mode(place)
	if md == UiLook.OLD:
		return
	var c := size * 0.5
	var ink := UiLook.ink(place)
	if round_:
		var r := size.x * 0.5
		if md == UiLook.GLASS:
			for i in 4:
				draw_circle(c, r + 2.0 + i * 2.5, Color(UiLook.paper(), 0.11 * UiLook.def().glow), true, -1.0, true)
			draw_circle(c, r, Color(UiLook.paper(), UiLook.def().paper_solid), true, -1.0, true)
			draw_arc(c, r, 0.0, TAU, 64, Color.WHITE, 1.5, true)
		else:
			draw_circle(c, r, Color(UiLook.def().air_shadow, 0.16), true, -1.0, true)
			draw_arc(c, r, 0.0, TAU, 64, Color(ink, 0.45 if _empty else 0.95), 1.3, true)
		if _col.a > 0.0:
			draw_arc(c, r + 3.0, PI * 0.2, PI * 0.8, 32, _col, 2.5, true)
		return
	if _empty:
		draw_circle(c, 2.6, Color(UiLook.accent(place), 0.9), true, -1.0, true)
	if _col.a > 0.0:
		UiLook.fade_line(self, Vector2(c.x, size.y - 1.0), size.x * 0.4, _col, 2.5)
	if _sel:
		UiLook.diamond(self, Vector2(c.x, size.y + 4.0), 5.0, UiLook.accent(place))
