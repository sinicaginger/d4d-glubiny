class_name SkillTreeView
extends Control
## Рисует дерево умений (окно «Развитие»): узлы, линии, ранги. Само ничего не решает: данные даёт 12c_progress.gd,
## наведение и клик уходят сигналами. Размеры и цвета — config/progress.tres → «Вид дерева».

signal hovered(id: String)
signal picked(id: String)

var selected := "":
	set(v):
		selected = v
		queue_redraw()
var _n: Array = []
var _tr: SkillTreeDef
var _pd: ProgressDef
var _org := Vector2.ZERO
const TOP := 34.0

func setup(nodes: Array, tree: SkillTreeDef, look: ProgressDef) -> void:
	_n = nodes
	_tr = tree
	_pd = look
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for d: Dictionary in _n:
		lo = lo.min(d["pos"])
		hi = hi.max(d["pos"])
	if _n.is_empty():
		return
	_org = Vector2(_pd.tree_cell.x * 0.5, TOP + _pd.tree_node * 0.5) - lo * _pd.tree_cell
	custom_minimum_size = (hi - lo) * _pd.tree_cell + Vector2(_pd.tree_cell.x, _pd.tree_node + TOP + 12.0)

func _at(d: Dictionary) -> Vector2:
	return _org + (d["pos"] as Vector2) * _pd.tree_cell

func _node_at(p: Vector2) -> String:
	for d: Dictionary in _n:
		if Rect2(_at(d) - Vector2.ONE * _pd.tree_node * 0.5, Vector2.ONE * _pd.tree_node).has_point(p):
			return d["id"]
	return ""

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var id := _node_at(ev.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id != "" else Control.CURSOR_ARROW
		if id != "" and id != selected:
			hovered.emit(id)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var id := _node_at(ev.position)
		if id != "":
			hovered.emit(id)
			picked.emit(id)

func _draw() -> void:
	if _pd == null:
		return
	var font := get_theme_default_font()
	var fs := Game.ui_px(12)
	var by := {}
	for d: Dictionary in _n:
		by[d["id"]] = d
	for i in mini(_tr.branches.size(), _tr.branch_x.size()):
		var x := _org.x + _tr.branch_x[i] * _pd.tree_cell.x
		draw_string(font, Vector2(x - 150.0, 18.0), tr(_tr.branches[i]), HORIZONTAL_ALIGNMENT_CENTER, 300.0, Game.ui_px(15), Color(1, 0.88, 0.6))
	# линии уголком: вниз, вбок, вниз — без сглаживания, под пиксельные значки
	for pass_ in 2:
		for d: Dictionary in _n:
			for nid: String in d["needs"]:
				if not by.has(nid):
					continue
				var on: bool = int(by[nid]["rank"]) > 0 and int(d["rank"]) > 0
				if on != (pass_ == 1):
					continue
				var a := _at(by[nid])
				var b := _at(d)
				var my := (a.y + b.y) * 0.5
				var c := _pd.tree_line_on if on else _pd.tree_line
				draw_polyline(PackedVector2Array([a, Vector2(a.x, my), Vector2(b.x, my), b]), c, 2.0)
	var sz := _pd.tree_node
	for d: Dictionary in _n:
		var c := _at(d)
		var r := Rect2((c - Vector2.ONE * sz * 0.5).round(), Vector2.ONE * sz)
		var rank := int(d["rank"])
		var known := rank > 0
		draw_rect(r, Color(0.07, 0.07, 0.1, 0.96))
		var tex: Texture2D = d["tex"]
		var mod := Color.WHITE if known else (Color(1, 1, 1, 0.75) if bool(d["open"]) else Color(0.45, 0.45, 0.5, 0.6))
		if tex != null:
			draw_texture_rect(tex, r.grow(-4.0), false, mod)
		else:
			draw_string(font, Vector2(r.position.x, c.y + 8.0), tr(String(d["name"])).left(2), HORIZONTAL_ALIGNMENT_CENTER, sz, Game.ui_px(18), mod)
		var col := _pd.tree_can if bool(d["can"]) else (_pd.tree_line_on if known else _pd.tree_line)
		draw_rect(r, col, false, 2.0 if bool(d["active"]) else 1.0)
		if bool(d["active"]):
			draw_rect(r.grow(3.0), Color(col, col.a * 0.6), false, 1.0)   # активное — двойная рамка
		if String(d["id"]) == selected:
			draw_rect(r.grow(6.0), Color(1, 1, 1, 0.8), false, 1.0)
		if String(d["key"]) != "":
			_label(font, r.position + Vector2(4, fs), d["key"], fs, Color.WHITE)
		# ранг (или нужный уровень) — на плашке в нижнем углу узла, чтобы не спорил с линиями
		var low := "%d/%d" % [rank, int(d["max"])] if int(d["lvl"]) == 0 else tr("ур.%d" % int(d["lvl"]))
		var w := font.get_string_size(low, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pl := Rect2(r.end - Vector2(w + 6.0, fs + 1.0), Vector2(w + 5.0, fs))
		draw_rect(pl, Color(0.05, 0.05, 0.08, 0.85))
		_label(font, Vector2(pl.position.x + 3.0, r.end.y - 3.0), low, fs, Color(1, 0.75, 0.5) if int(d["lvl"]) > 0 else (Color.WHITE if known else Color(1, 1, 1, 0.7)))

func _label(font: Font, p: Vector2, t: String, fs: int, col: Color) -> void:
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
