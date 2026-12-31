class_name FriendPage
extends RefCounted
## СТРАНИЦА ДРУГА в бестиарии: портрет, уровень с полоской опыта, большое умение и две ветки.
## Данные — config/friend_trees/*.tres, очки и выученное — 12n4g_friend_tree.gd. Открывает creature_album.gd (page).

const GOLD := Color(1.0, 0.86, 0.48)
const WIDE := 330.0

static func make(al: CreatureAlbum, g: Node, id: String) -> Control:
	var t: FriendTreeDef = g._ftree(id)
	var m := MarginContainer.new()
	for s: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 22)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	m.add_child(row)
	row.add_child(_who(al, g, id, t))
	if g._ftree_on(id):
		var right := VBoxContainer.new()
		right.add_theme_constant_override("separation", 12)
		row.add_child(right)
		var free: int = g._ftree_free(id)
		var top := al._label("Очков: %d" % free, 18)
		top.modulate = GOLD if free > 0 else Color(1, 1, 1, 0.55)
		top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		right.add_child(top)
		var cols := HBoxContainer.new()
		cols.add_theme_constant_override("separation", 22)
		right.add_child(cols)
		cols.add_child(_road(al, g, id, "left", t.left_name, t.left))
		cols.add_child(_road(al, g, id, "right", t.right_name, t.right))
		var foot := HBoxContainer.new()
		foot.alignment = BoxContainer.ALIGNMENT_CENTER
		right.add_child(foot)
		if not ((g.cr_book[id] as Dictionary).get("skills", []) as Array).is_empty():
			foot.add_child(al._btn("Вернуть очки", func() -> void:
				g._ftree_reset(id)
				al.fill()))
	return m

static func _who(al: CreatureAlbum, g: Node, id: String, t: FriendTreeDef) -> Control:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size.x = WIDE
	vb.add_theme_constant_override("separation", 8)
	var back := al._btn("← Все", func() -> void:
		al.page = ""
		al.fill())
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(back)
	var b: Dictionary = g.cr_book[id]
	var form: CreatureDef = g._fr_form(id)
	var lk := CreatureLook.new()
	lk.build(form, bool(b.get("rare", false)) and bool(b.get("shiny", false)))
	lk.rotation.y = 0.5
	var h := maxf(0.7, lk.top + 0.1)
	var pic := al._portrait(lk, h, (h + form.hover) * 0.5, true)
	pic.custom_minimum_size = Vector2(WIDE, 230)
	vb.add_child(pic)
	lk.step(0.01, 0.0)
	var nm := al._label(g._cr_name(id), 26)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(nm)
	var v: Dictionary = g._gr_view(id)
	if not v.is_empty():
		vb.add_child(level_bar(al, v, WIDE, 20))
	var bx := _box(Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.28), 14)
	vb.add_child(bx)
	var q := VBoxContainer.new()
	q.add_theme_constant_override("separation", 5)
	bx.add_child(q)
	var ti := al._label(t.title, 21)
	ti.modulate = Color(1.0, 0.95, 0.8)
	ti.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_child(ti)
	var tx := al._label(t.text, 15, true)
	tx.custom_minimum_size.x = WIDE - 28.0
	tx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tx.modulate.a = 0.85
	q.add_child(tx)
	var cd := al._label("отдых %d с" % roundi(g._ask_every(id)), 14)
	cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd.modulate.a = 0.55
	q.add_child(cd)
	return vb

static func _box(bg: Color, line: Color, pad: int) -> PanelContainer:
	var bx := PanelContainer.new()
	bx.add_theme_stylebox_override("panel", _style(bg, line, pad))
	return bx

static func _style(bg: Color, line: Color, pad: int, w := 1) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = line
	st.set_border_width_all(w)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(pad)
	return st

# дорога снизу вверх не читается с первого взгляда, поэтому первое умение — сверху
static func _road(al: CreatureAlbum, g: Node, id: String, side: String, title: String, list: Array[FriendNodeDef]) -> Control:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size.x = WIDE
	vb.add_theme_constant_override("separation", 0)
	var l := al._label(title, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(l)
	for i in list.size():
		var key := side + str(i)
		var has: bool = g._ftree_has(id, key)
		var can: bool = g._ftree_can(id, key)
		var open: bool = g._ftree_open(id, key)
		var line := ColorRect.new()
		line.color = Color(GOLD, 0.9) if has else Color(1, 1, 1, 0.3 if open else 0.12)
		line.custom_minimum_size = Vector2(3, 16)
		line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(line)
		vb.add_child(_node(al, g, id, key, list[i], has, can, open))
	return vb

static func _node(al: CreatureAlbum, g: Node, id: String, key: String, d: FriendNodeDef, has: bool, can: bool, open: bool) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not can
	b.custom_minimum_size = Vector2(WIDE, 92)
	var bg := Color(1.0, 0.84, 0.42, 0.2) if has else Color(1, 1, 1, 0.08)
	var line := Color(GOLD, 0.95) if has or can else Color(1, 1, 1, 0.2)
	b.add_theme_stylebox_override("normal", _style(bg, line, 10, 2 if has or can else 1))
	b.add_theme_stylebox_override("disabled", _style(bg, line, 10, 2 if has else 1))
	b.add_theme_stylebox_override("hover", _style(Color(1.0, 0.88, 0.5, 0.26), GOLD, 10, 2))
	b.add_theme_stylebox_override("pressed", _style(Color(1.0, 0.88, 0.5, 0.4), GOLD, 10, 2))
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 14
	vb.offset_right = -14
	vb.offset_top = 8
	vb.offset_bottom = -8
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	b.add_child(vb)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)
	var ti := al._label(d.title, 18)
	ti.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(ti)
	var c := al._label("✓" if has else "✦".repeat(d.cost), 17)
	c.modulate = GOLD if has or can else Color(1, 1, 1, 0.6)
	top.add_child(c)
	var tx := al._label(d.text, 15, true)
	tx.custom_minimum_size.x = WIDE - 28.0
	tx.modulate.a = 0.8
	vb.add_child(tx)
	if not has and not open:
		vb.modulate.a = 0.5
	b.pressed.connect(func() -> void:
		if g._ftree_learn(id, key):
			al.fill())
	return b

## «Уровень 4» и полоска опыта под ним
static func level_bar(al: CreatureAlbum, v: Dictionary, w: float, px: int) -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	vb.add_child(top)
	var l := al._label("Уровень %d" % int(v["lvl"]), px)
	l.modulate = Color(1.0, 0.95, 0.8)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(l)
	var n := al._label("наибольший" if bool(v["max"]) else "%d / %d" % [int(v["now"]), int(v["need"])], px - 4)
	n.modulate.a = 0.65
	n.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(n)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = float(v["xp"])
	bar.custom_minimum_size = Vector2(w, 9)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := _style(Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.25), 0)
	bg.set_corner_radius_all(4)
	var fg := _style(GOLD, GOLD, 0, 0)
	fg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	vb.add_child(bar)
	return vb
