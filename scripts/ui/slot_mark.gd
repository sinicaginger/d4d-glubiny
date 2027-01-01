class_name SlotMark
extends Control
## Ячейка в светлом виде вместо рамки: пустая — точка, выбранная — ромбик под вещью, редкая — цветная черта.
## cell — ячейка рюкзака и одежды: скруглённый квадрат с тонкой рамкой, у редкой вещи рамка её цвета.

const CORNER := 9

var cell := false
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
	m.cell = p.get_meta("look_cell", false)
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
	if cell:
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(CORNER)
		st.corner_detail = 8
		st.anti_aliasing_size = 0.8
		st.bg_color = Color(ink if md == UiLook.GLASS else UiLook.def().air_shadow, 0.05 if _empty else 0.1)
		st.border_color = UiLook.accent(place) if _sel else _col if _col.a > 0.0 else Color(ink, 0.22 if _empty else 0.45)
		st.set_border_width_all(2 if _sel or _col.a > 0.0 else 1)
		draw_style_box(st, Rect2(Vector2.ZERO, size))
		return
	if _empty:
		draw_circle(c, 2.6, Color(UiLook.accent(place), 0.9), true, -1.0, true)
	if _col.a > 0.0:
		UiLook.fade_line(self, Vector2(c.x, size.y - 1.0), size.x * 0.4, _col, 2.5)
	if _sel:
		UiLook.diamond(self, Vector2(c.x, size.y + 4.0), 5.0, UiLook.accent(place))
