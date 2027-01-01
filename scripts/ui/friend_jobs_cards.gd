class_name FriendJobsCards
extends RefCounted
## РАЗДЕЛ «ДЕЛА» в бестиарии: карточка на каждого друга, под ней значки — рядом, огород, стройка, сбор, дома.
## Кто чем занят и что из этого выходит — scripts/dungeon/12z9n_friend_jobs.gd. Открывает creature_album.gd (tab 2).

const GOLD := Color(1.0, 0.86, 0.5)
const PIC := 34.0

static func ids(g: Node) -> Array:
	if not g._fj_on():
		return []
	var out: Array = g.cr_book.keys().filter(func(id: String) -> bool: return g._cr_friend(id) and g._cr_def(id) != null)
	# сначала те, кто рядом, потом занятые
	out.sort_custom(func(a: String, b: String) -> bool: return rank(g, a) < rank(g, b))
	return out

static func rank(g: Node, id: String) -> int:
	var at: int = g.cr_book.keys().find(id)
	return at + (0 if g.cr_team.has(id) else 1000)

static func state(g: Node) -> Array:
	return ids(g).map(func(id: String) -> String: return g._fj_status(id) + str((g.cr_jobs.get(id, {}) as Dictionary).get("job", "")))

static func card(al: CreatureAlbum, id: String) -> Control:
	var g := al.g
	var near: bool = g.cr_team.has(id)
	var job: FriendJobDef = g._fj_job(id)
	var d: CreatureDef = g._cr_def(id)
	var on: bool = g._elm().enabled and d.element > 0
	var c := CardDeck.card(near, g._elm().color(d.element) if on else Color.WHITE)
	var b: Button = c[0]
	var vb: VBoxContainer = c[1]
	b.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var form: CreatureDef = g._fr_form(id)
	var bk: Dictionary = g.cr_book[id]
	var lk := CreatureLook.new()
	g._cr_dress(lk, form)
	lk.build(form, bool(bk.get("rare", false)) and bool(bk.get("shiny", false)))
	lk.rotation.y = 0.5
	var h := maxf(0.7, lk.top + 0.1)
	var pic := al._portrait(lk, h, (h + form.hover) * 0.5, true)
	pic.custom_minimum_size = Vector2(0, maxf(40.0, al._pic_h - PIC - 6.0))
	vb.add_child(pic)
	lk.step(0.01, 0.0)
	var nm := CardDeck.label(g._cr_name(id), 20)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(nm)
	var line := CardDeck.label(g._fj_status(id), 15, 0.75)
	line.clip_text = true
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(line)
	if on:
		var e := al._el_pic(d.element, 30)
		e.position = Vector2(al._card_w - 42.0, 12)
		e.size = Vector2(30, 30)
		b.add_child(e)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)
	var say := func(t: String) -> void: line.text = t
	var back := func() -> void: line.text = g._fj_status(id)
	var pick := func(what: String) -> void:
		g._fj_set(id, what)
		al.fill()
	row.add_child(_pick(g._wheel_pic("heart"), near, "Рядом с героем", pick.bind("near"), say, back))
	for j: FriendJobDef in g._fj_jobs():
		var q: bool = g._fj_quick(id, j)
		row.add_child(_pick(g._wheel_pic(j.icon), job == j and not near, al.tr(j.title) + (al.tr(", дело спорится") if q else ""), pick.bind(g._fj_id(j)), say, back, q, al.tr(j.about)))
	row.add_child(_pick(g._wheel_pic("do_home"), job == null and not near, "Просто дома", pick.bind(""), say, back))
	return b

static func _pick(tex: Texture2D, now: bool, text: String, act: Callable, say: Callable, back: Callable, quick := false, about := "") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(PIC, PIC)
	b.tooltip_text = about
	b.add_theme_stylebox_override("normal", CardDeck.style(Color(GOLD, 0.2) if now else Color(1, 1, 1, 0.05), Color(GOLD, 0.95) if now else Color(1, 1, 1, 0.2), 2 if now else 1, 2.0, 9))
	b.add_theme_stylebox_override("hover", CardDeck.style(Color(1, 1, 1, 0.16), Color(GOLD, 1.0) if now else Color(1, 1, 1, 0.85), 2, 2.0, 9))
	b.add_theme_stylebox_override("pressed", CardDeck.style(Color(GOLD, 0.3), GOLD, 2, 2.0, 9))
	var t := TextureRect.new()
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.offset_left = 3
	t.offset_top = 3
	t.offset_right = -3
	t.offset_bottom = -3
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.texture = tex
	t.modulate.a = 1.0 if now else 0.75
	b.add_child(t)
	if quick:      # точка: этой стихии такое дело по душе
		var dot := Panel.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", CardDeck.style(GOLD, GOLD, 0, 0.0, 4))
		dot.position = Vector2(PIC - 8.0, 1)
		dot.size = Vector2(7, 7)
		b.add_child(dot)
	b.mouse_entered.connect(say.bind(text))
	b.mouse_exited.connect(back)
	b.pressed.connect(act)
	return b
