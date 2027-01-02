class_name CreatureAlbum
extends PanelContainer
# БЕСТИАРИЙ: существа (кого видели, с кем подружились, кто идёт рядом) и враги (кого встретили и победили).
# Открывает 12n2_friends.gd (_open_album), клавиша — config/creatures.tres. Данные о врагах — 12n3_beasts.gd.
# Карточки по 8 на странице (card_deck.gd), нажатие открывает страницу зверя: портрет крупно, всё, что о нём известно, и кнопки.
# Не встреченные — тёмный силуэт и подсказка, где и когда искать.

const PLACES := ["где угодно", "на открытом лугу", "под деревьями", "у воды", "у камней"]
const TIMES := ["в любое время", "днём", "ночью", "на рассвете и закате", "в дождь"]
const TEMPERS := ["пугливое", "любопытное: посиди тихо, само подойдёт", "упрямое: увернись от лба или закройся щитом"]
const COLS := 4
const ROWS := 2

var g: Node
var tab := 0       # 0 — существа, 1 — враги
var page := ""     # открыта страница умений этого друга
var at := -1       # открыта страница зверя с этим номером в списке, -1 — карточки
var _pages := [0, 0]     # на какой странице карточек остановились
var _list: Array = []    # CreatureDef или страницы врагов (_beast_pages)
var _spin: Node3D = null # кто крутится на своей странице
var _card_w := 250.0
var _pic_h := 150.0

var _sig := 0      # что было на странице, когда её собирали

## ничего не изменилось с прошлого раза — страница уже готова: портреты зверей заново не снимаются
func open() -> void:
	if get_child_count() > 0 and page == "" and at < 0 and _sig == _state():
		_center()
		return
	fill()

func _state() -> int:
	return [tab, page, at, _pages, _area(), UiLook.def().cards_pad, UiLook.def().cards_gap, UiLook.def().cards_tabs, get_viewport().get_screen_transform().get_scale(), g.cr_book, g.cr_team, g.beast_met, g.beast_kills, g.menu_fresh.get("album", {}),
		g.surface, Game.sv.get("lang"), g.get("_lab_times"), g.cr_book.keys().map(func(id: String) -> Dictionary: return g._gr_view(id))].hash()

func fill() -> void:
	for ch: Node in get_children():
		remove_child(ch)
		ch.queue_free()
	_spin = null
	custom_minimum_size = Vector2.ZERO
	add_theme_stylebox_override("panel", CardDeck.style(Color(0.04, 0.05, 0.09, 0.5), Color(1, 1, 1, 0.55), 1, 0.0, 18))
	if page != "" and g._cr_friend(page) and g._ftree(page) != null:
		add_child(FriendPage.make(self, g, page))
		await get_tree().process_frame
		await get_tree().process_frame
		_center()
		return
	page = ""
	var all: Array = g._cr_all() if g._crd().enabled else []
	var foes: Array = g._beast_pages() if g._pd().bestiary else []
	if all.is_empty():
		tab = 1
	elif foes.is_empty():
		tab = 0
	_list = all if tab == 0 else foes
	at = clampi(at, -1, _list.size() - 1)
	_sig = _state()
	var area := _area()
	var pad := UiLook.def().cards_pad
	var m := MarginContainer.new()
	for s: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, pad if s == "top" or s == "bottom" else pad - 2)
	add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	m.add_child(vb)
	var inner := area - Vector2(pad * 2 - 4, pad * 2)
	if at >= 0:
		vb.custom_minimum_size = inner
		_one(vb, inner)
	else:
		var head := _head(all, foes)
		vb.add_child(head)
		var deck := CardDeck.new()
		vb.add_child(deck)
		var deck_h := inner.y - head.get_combined_minimum_size().y - 12.0
		_card_w = (inner.x - CardDeck.ARROW * 2.0 - UiLook.def().cards_gap * (COLS - 1)) / COLS
		_pic_h = (deck_h - CardDeck.DOTS - 6.0 - UiLook.def().cards_gap * (ROWS - 1)) / ROWS - 20.0 - Game.ui_px(20) * 1.3 - Game.ui_px(15) * 2.5
		deck.turned.connect(func(p: int) -> void: _pages[tab] = p)
		deck.setup(Vector2(inner.x, deck_h), COLS, ROWS, _list.size(), int(_pages[tab]), _small)
	_center()
	await get_tree().process_frame
	if is_inside_tree():
		_center()

# сколько места есть под вкладками меню
func _area() -> Vector2:
	var d := UiLook.def()
	var scr := get_viewport().get_visible_rect().size
	return Vector2(minf(scr.x - d.cards_side * 2.0, d.cards_wide), minf(scr.y - maxf(float(g.call("_menu_top")), 16.0) - d.cards_bottom, d.cards_tall)).floor()

func _center() -> void:
	reset_size()
	var scr := get_viewport().get_visible_rect().size
	var top := maxf(float(g.call("_menu_top")), 16.0)
	position = Vector2((scr.x - size.x) * 0.5, top + maxf(0.0, (scr.y - top - UiLook.def().cards_bottom - size.y) * 0.5)).round()

## Esc на странице зверя возвращает к карточкам. false — возвращаться некуда, меню закроется
func back() -> bool:
	if page != "":
		page = ""
	elif at >= 0:
		at = -1
	else:
		return false
	fill()
	return true

func _process(dt: float) -> void:
	if _spin != null and is_visible_in_tree():
		_spin.rotation.y += dt * 0.5
		if _spin is CreatureLook:
			(_spin as CreatureLook).step(dt, 0.0)

func _input(ev: InputEvent) -> void:
	if at < 0 or page != "" or not is_visible_in_tree() or not ev is InputEventKey or not ev.is_pressed() or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var k := (ev as InputEventKey).physical_keycode
	var step := int(k == KEY_RIGHT or k == KEY_D) - int(k == KEY_LEFT or k == KEY_A)
	if step != 0:
		_go(step)
		get_viewport().set_input_as_handled()

func _go(step: int) -> void:
	at = posmod(at + step, _list.size())
	_pages[tab] = at / (COLS * ROWS)
	fill()

# ───── ВЕРХ: разделы и круг стихий ─────

func _head(all: Array, foes: Array) -> Control:
	var got := all.filter(func(d: CreatureDef) -> bool: return g._cr_friend(d.id)).size()
	var won := foes.filter(func(f: Dictionary) -> bool: return int(f["kills"]) > 0).size()
	var ids := []
	var names := []
	for i in 2:
		if not (all if i == 0 else foes).is_empty():
			ids.append(i)
			names.append(["Существа", "%d / %d" % [got, all.size()]] if i == 0 else ["Враги", "%d / %d" % [won, foes.size()]])
	var row := HBoxContainer.new()
	var left := HBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)
	if tab == 0:
		left.add_child(_gap(CardDeck.ARROW - 8.0))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		left.add_child(col)
		_team_line(col)
	row.add_child(CardDeck.sections(names, ids.find(tab), func(i: int) -> void:
		tab = ids[i]
		fill()))
	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 5)
	row.add_child(right)
	if g._elm().enabled:
		for i: int in [1, 3, 4, 2, 1]:   # круг: каждая сильнее той, что после стрелки
			if right.get_child_count() > 0:
				right.add_child(CardDeck.label("›", 20, 0.7))
			right.add_child(_el_pic(i, 26))
		right.add_child(_gap(CardDeck.ARROW - 8.0))
		right.tooltip_text = "Каждая стихия сильнее той, что после стрелки"
		right.mouse_filter = Control.MOUSE_FILTER_PASS
	return row

# сколько друзей идёт рядом, когда откроется ещё место и какие связки собрались
func _team_line(col: VBoxContainer) -> void:
	var t: Array = g._cr_slots_line()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	row.add_child(CardDeck.label(tr("Рядом") + " " + String(t[0]), 18, 1.0))
	if String(t[1]) != "":
		row.add_child(CardDeck.label(String(t[1]), 15, 0.65))
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for k: int in g._mx_pairs_of(g._cr_els()):
		var l := CardDeck.label("«%s»" % tr(MixDef.PAIRS[k][0]), 16, 1.0)
		l.add_theme_color_override("font_color", g._mx_pair_col(k))
		l.tooltip_text = tr(MixDef.PAIRS[k][1])
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(l)

# что этот друг даёт вместе с каждым из своих
func _pair_rows(id: String, el: int) -> Array:
	var out := []
	if el <= 0 or not g._mix().enabled or not g._mix().pairs or not g._elm().enabled:
		return out
	for o: String in g.cr_book:
		if o == id or not g._cr_friend(o):
			continue
		var d: CreatureDef = g._cr_def(o)
		if d == null or d.element <= 0:
			continue
		var k := mini(el, d.element) * 10 + maxi(el, d.element)
		var i := out.find_custom(func(x: Array) -> bool: return x[0] == k)
		if i < 0:
			out.append([k, [g._cr_name(o)]])
		else:
			out[i][1].append(g._cr_name(o))
	return out.map(func(x: Array) -> Array:
		return ["«%s»" % tr(MixDef.PAIRS[x[0]][0]), "%s: %s" % [", ".join(x[1].slice(0, 3)), tr(MixDef.PAIRS[x[0]][1])], g._mx_pair_col(x[0])])

func _gap(w: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = w
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _el_pic(i: int, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = g._elm().icon(i)
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _label(t: String, px: int, wrap := false) -> Label:
	var l := CardDeck.label(t, px, 1.0, false)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

# ───── КТО НА КАРТОЧКЕ ─────

# одно и то же о существе и о враге: {id, title, known, mine, lord, element, keys, d, foe}
func _who(i: int) -> Dictionary:
	if tab == 0:
		var d: CreatureDef = _list[i]
		return {"id": d.id, "title": d.title, "known": g._cr_seen(d.id), "mine": g._cr_friend(d.id), "lord": false, "element": d.element, "keys": [d.id], "d": d}
	var f: Dictionary = _list[i]
	var e: EnemyDef = f["def"]
	var lord: bool = f.get("lord", false)
	var pal := "m:" + e.id
	return {"id": pal, "title": f["title"], "known": f["known"], "mine": not lord and g._cr_friend(pal), "lord": lord, "element": e.nature,
		"keys": [f["key"]] if lord else [e.id, pal], "d": e, "foe": f}

# [модель, рост, середина]
func _figure(w: Dictionary) -> Array:
	if not w.has("foe"):
		var d: CreatureDef = w["d"]
		var b: Dictionary = g.cr_book.get(d.id, {})
		var form: CreatureDef = g._fr_form(d.id) if w["mine"] else d      # вырос — и на портрете взрослый
		var lk := CreatureLook.new()
		lk.build(form, bool(b.get("rare", false)) and bool(b.get("shiny", false)))
		lk.rotation.y = 0.5
		var h := maxf(0.7, lk.top + 0.1)
		return [lk, h, (h + form.hover) * 0.5]
	var fig: Node3D = g._beast_figure(w["d"])
	if fig.get_meta("model"):
		fig.rotation.y = PI + 0.5
	var fh := maxf(0.5, float(fig.get_meta("h")))
	return [fig, fh, fh * 0.5]

func _small(i: int) -> Control:
	var w := _who(i)
	var on: bool = w["known"] and g._elm().enabled and int(w["element"]) > 0
	var tint: Color = g._elm().color(int(w["element"])) if on else Color.WHITE
	var c := CardDeck.card(w["lord"] or w["mine"] and g.cr_team.has(w["id"]), tint)
	var b: Button = c[0]
	var vb: VBoxContainer = c[1]
	var fg := _figure(w)
	var pic := _portrait(fg[0], fg[1], fg[2], w["known"])
	pic.custom_minimum_size = Vector2(0, _pic_h)
	vb.add_child(pic)
	if fg[0] is CreatureLook:
		(fg[0] as CreatureLook).step(0.01, 0.0)
	var nm := CardDeck.label((g._cr_name(w["id"]) if w["mine"] else String(w["title"])) if w["known"] else "?", 20)
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.clip_text = true
	vb.add_child(nm)
	vb.add_child(_line(w))
	if on:
		var e := _el_pic(int(w["element"]), 30)
		e.position = Vector2(_card_w - 42.0, 12)
		e.size = Vector2(30, 30)
		b.add_child(e)
	var now: Dictionary = g.menu_fresh.get("album", {})
	if (w["keys"] as Array).any(func(k: String) -> bool: return now.has(k)):
		var l := CardDeck.label("новое", 15)
		l.modulate = g._newsd().dot_color
		l.position = Vector2(14, 10)
		b.add_child(l)
	b.pressed.connect(func() -> void:
		at = i
		fill())
	return b

# одна строка под именем: сердечки, счёт побед или где искать
func _line(w: Dictionary) -> Control:
	var l: Label
	if w["mine"]:
		l = CardDeck.label(_hearts_text(w["id"]), 16)
		l.modulate = Color(1.0, 0.7, 0.76)
		var v: Dictionary = g._gr_view(w["id"])
		if not v.is_empty():
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_theme_constant_override("separation", 12)
			row.add_child(l)
			row.add_child(CardDeck.label("Уровень %d" % int(v["lvl"]), 15, 0.8))
			return row
	elif w.has("foe") and int(w["foe"]["kills"]) > 0:
		l = CardDeck.label("Побеждён ×%d" % int(w["foe"]["kills"]), 15)
		l.modulate = Color(1.0, 0.86, 0.6)
	else:
		l = CardDeck.label(_up(_where(w)), 15, 0.7)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.add_theme_constant_override("line_spacing", -4)
	return l

func _where(w: Dictionary) -> String:
	if w.has("foe"):
		var met: Dictionary = w["foe"]["met"]
		return String(met.get("where", "")) if w["known"] else String(w["foe"]["home"])
	var d: CreatureDef = w["d"]
	var land: String = ", ".join(d.biomes.map(func(x: SurfaceBiomeDef) -> String: return tr(x.title)))
	return ", ".join([land, tr(PLACES[d.place]) if d.place > 0 or land == "" else "", tr(_when(d))].filter(func(t: String) -> bool: return t != ""))

func _when(d: CreatureDef) -> String:
	return TIMES[3] if d.time == 4 and not g._wdef().weather_on else TIMES[g._cr_time_of(d)]

func _hearts_text(id: String) -> String:
	var n: int = g._cr_step(id)
	return "♥".repeat(n) + "♡".repeat(maxi(0, (g._crd().bond_steps as Array).size() - n))

# ───── СТРАНИЦА ОДНОГО ─────

func _one(vb: VBoxContainer, inner: Vector2) -> void:
	var w := _who(at)
	var top := HBoxContainer.new()
	vb.add_child(top)
	top.add_child(_btn("← Все", func() -> void:
		at = -1
		fill()))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(_btn("‹", _go.bind(-1)))
	top.add_child(CardDeck.label("%d / %d" % [at + 1, _list.size()], 16, 0.7))
	top.add_child(_btn("›", _go.bind(1)))
	top.add_theme_constant_override("separation", 12)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 28)
	vb.add_child(row)
	# слева — он сам
	var on: bool = w["known"] and g._elm().enabled and int(w["element"]) > 0
	var tint: Color = g._elm().color(int(w["element"])) if on else Color.WHITE
	var frame := PanelContainer.new()
	frame.set_meta("no_glass", true)
	frame.custom_minimum_size.x = inner.x * 0.44
	frame.add_theme_stylebox_override("panel", CardDeck.style(Color(tint, 0.1 if on else 0.06), Color(1, 1, 1, 0.22), 1, 12.0))
	var mates: Array = g._trait_mates(w["id"]) if w["mine"] else []
	if mates.size() < 2:
		row.add_child(frame)
	else:      # таких несколько: под портретом — кто из них пойдёт
		var side := VBoxContainer.new()
		side.add_theme_constant_override("separation", 10)
		row.add_child(side)
		frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
		side.add_child(frame)
		side.add_child(_mates(w["id"], mates, inner.x * 0.44))
	var fg := _figure(w)
	var pic := _portrait(fg[0], fg[1], fg[2], w["known"], 1.35)     # крутится: крылья и хвосты не должны выйти за край
	(pic.get_child(0) as SubViewport).render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	frame.add_child(pic)
	_spin = fg[0]
	if _spin is CreatureLook:
		(_spin as CreatureLook).step(0.01, 0.0)
	# справа — что о нём известно
	var r := VBoxContainer.new()
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rw := inner.x * 0.56 - 28.0
	r.add_theme_constant_override("separation", 10)
	row.add_child(r)
	if w["mine"]:
		r.add_child(_name_edit(w["id"], w["title"]))
		_hearts(r, w["id"])
		var v: Dictionary = g._gr_view(w["id"])
		if not v.is_empty():
			r.add_child(FriendPage.level_bar(self, v, 200.0, 18))
	else:
		var nm := _label(String(w["title"]) if w["known"] else "?", 30, true)
		nm.custom_minimum_size.x = rw
		r.add_child(nm)
	if on:
		r.add_child(_element(int(w["element"])))
	for p: Array in _facts(w):
		r.add_child(_fact(rw, p[0], p[1], p[2] if p.size() > 2 else Color.WHITE))
	var fill_up := Control.new()
	fill_up.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_child(fill_up)
	if w["mine"]:
		r.add_child(_buttons(w["id"]))

# пойманные этого вида, по двое в ряд: мордочка, имя и черты. Нажать — пойдёт этот
const MATES := 4
var _mate_page := 0
var _mate_of := ""

func _mates(id: String, l: Array, width: float) -> Control:
	var now := int(g.cr_book[id].get("mate", 0))
	var last := (l.size() - 1) / MATES
	if _mate_of != id:
		_mate_of = id
		_mate_page = now / MATES
	_mate_page = clampi(_mate_page, 0, last)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	for i in range(_mate_page * MATES, mini(l.size(), (_mate_page + 1) * MATES)):
		var c := CardDeck.card(i == now)
		var b: Button = c[0]
		b.custom_minimum_size = Vector2((width - 8.0) * 0.5, 80)
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.size_flags_vertical = Control.SIZE_EXPAND_FILL
		h.add_theme_constant_override("separation", 8)
		(c[1] as VBoxContainer).add_child(h)
		var t := TextureRect.new()
		t.texture = g._trait_face(id, i)
		t.custom_minimum_size = Vector2(44, 44)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(t)
		var tx := VBoxContainer.new()
		tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tx.alignment = BoxContainer.ALIGNMENT_CENTER
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tx.add_theme_constant_override("separation", -3)
		h.add_child(tx)
		var lines := [[g._trait_mate_name(id, i), 17, 1.0]]
		for t2: FriendTraitDef in g._trait_defs(l[i]["tr"]):
			lines.append([tr(t2.title), 14, 0.75])
		for p: Array in lines:
			var q := CardDeck.label(p[0], p[1], p[2], false)
			q.clip_text = true
			q.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tx.add_child(q)
		b.pressed.connect(func() -> void:
			g._trait_pick(id, i)
			fill())
		grid.add_child(b)
	if last > 0:
		var nav := HBoxContainer.new()
		nav.alignment = BoxContainer.ALIGNMENT_CENTER
		nav.add_theme_constant_override("separation", 12)
		vb.add_child(nav)
		for s: int in [-1, 0, 1]:
			if s == 0:
				nav.add_child(CardDeck.label("%d / %d" % [_mate_page + 1, last + 1], 15, 0.7))
			else:
				nav.add_child(_btn("‹" if s < 0 else "›", func() -> void:
					_mate_page = posmod(_mate_page + s, last + 1)
					fill()))
	return vb

# стихия: кого бьёт и кого боится, значками
func _element(i: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_el_pic(i, 30))
	row.add_child(_label(g._elm().title(i), 19))
	row.add_child(_gap(14))
	row.add_child(CardDeck.label("сильнее", 15, 0.6))
	row.add_child(_el_pic(ElementsDef.beats(i), 26))
	row.add_child(_gap(6))
	row.add_child(CardDeck.label("слабее", 15, 0.6))
	row.add_child(_el_pic(ElementsDef.beaten_by(i), 26))
	return row

func _fact(w: float, name_: String, text: String, col: Color) -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	if name_ != "":
		vb.add_child(CardDeck.label(name_, 14, 0.55, false))
	var l := _label(text, 17, true)
	l.custom_minimum_size.x = w      # иначе в первый кадр надпись очень высокая и распирает окно
	l.modulate = col
	vb.add_child(l)
	return vb

# строки страницы: [подпись, текст, цвет]
func _facts(w: Dictionary) -> Array:
	var out := []
	var green := Color(0.8, 1.0, 0.8)
	if not w.has("foe"):
		var d: CreatureDef = w["d"]
		if w["mine"]:
			var tr_l: Array = g._trait_of(d.id)
			for t: FriendTraitDef in tr_l:
				out.append(["Характер" if t == tr_l[0] else "", _up(tr(t.title)) + ". " + tr(t.text), CardDeck.GOLD])
			out.append(["", d.about])
			out.append(["Помогает", _up(g._cr_help_text(d, g._cr_step(d.id))), green])
			if String(g._gf_text(d)) != "":
				out.append(["", g._gf_text(d), green])
			out.append_array(_pair_rows(d.id, d.element))
			if g._crd().rare and not bool((g.cr_book.get(d.id, {}) as Dictionary).get("rare", false)):
				out.append(["", "Редкий окрас: ещё не встречен", Color(1, 1, 1, 0.6)])
			return out
		out.append(["Где искать", _up(_where(w))])
		if w["known"]:
			out.append(["Нрав", _up(TEMPERS[d.temper])])
			out.append(["Любит", _up(g._cr_likes(d))])
			if String(g._way_text(d)) != "":
				out.append(["", g._way_text(d), green])
		return out.filter(func(p: Array) -> bool: return p[1] != "")
	var f: Dictionary = w["foe"]
	var e: EnemyDef = w["d"]
	if not w["known"]:
		return [["Где искать", _up(String(f["home"]))]]
	var met: Dictionary = f["met"]
	if w["mine"]:
		out.append(["Помогает", _up(g._cr_help_text(g._cr_def(w["id"]), g._cr_step(w["id"]))), green])
	elif String(met.get("where", "")) != "":
		out.append(["Где встречен", "%s%s" % [tr(met["where"]), ", " + tr(String(met["when"])) if String(met.get("when", "")) != "" else ""]])
	var kills: int = f["kills"]
	if kills == 0:
		out.append(["", "Победи, чтобы узнать повадки", Color(1, 1, 1, 0.7)])
	else:
		out.append(["Повадки", _up(g._beast_habit(e))])
		out.append(["Добыча", _up(g._beast_drops(e))])
		var t := "Побеждён ×%d" % kills
		var st: int = g._beast_step(e.id)
		if not w["lord"]:
			if st > 0:
				t += "  ·  +%d%% урона" % int(round(g._beast_bonus(e.id) * 100.0))
			if st < (g._pd() as ProgressDef).max_steps:
				t += "\nДо прибавки ещё %d" % ((st + 1) * g._beast_every() - kills)
		out.append(["", t, Color(1.0, 0.86, 0.6)])
	if not w["mine"] and not w["lord"] and g._crd().tame:
		out.append(["", "Можно приручить: ослабь и угости" if e.tameable else "Приручить нельзя", green if e.tameable else Color(1, 1, 1, 0.6)])
	return out.filter(func(p: Array) -> bool: return p[1] != "")

func _buttons(id: String) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 8)
	row.add_child(_btn("Пусть погуляет" if g.cr_team.has(id) else "Взять с собой", func() -> void:
		g._cr_take(id)
		fill()))
	if g._ask_def(id) != null:
		var free: int = g._ftree_free(id)
		var ab := _btn("Умения" + (" ✦%d" % free if free > 0 else ""), func() -> void:
			page = id
			fill())
		if free > 0:
			ab.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))
		row.add_child(ab)
	var b: Dictionary = g.cr_book[id]
	if bool(b.get("rare", false)) and not id.begins_with("m:"):
		row.add_child(_btn("Обычный" if bool(b.get("shiny", false)) else "Редкий", func() -> void:
			g._cr_shiny(id, not bool(b.get("shiny", false)))
			fill()))
	if g._fr_big(id):      # вырос, но больше нравится маленьким
		var small := bool(b.get("young", false))
		row.add_child(_btn("Взрослый" if small else "Маленький", func() -> void:
			g._fr_young(id, not small)
			fill()))
	return row

# имя друга можно поменять
func _name_edit(id: String, title: String) -> LineEdit:
	var b: Dictionary = g.cr_book[id]
	var nm := LineEdit.new()
	nm.text = g._cr_name(id)
	nm.max_length = 16
	nm.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nm.placeholder_text = title
	nm.tooltip_text = "Нажми и дай своё имя"
	nm.add_theme_font_size_override("font_size", Game.ui_px(24))
	nm.text_changed.connect(func(t: String) -> void:
		b["name"] = "" if t.strip_edges() == title else t.strip_edges())
	nm.text_submitted.connect(func(_t: String) -> void: nm.release_focus())
	return nm

func _hearts(vb: Control, id: String) -> void:
	var n: int = g._cr_step(id)
	var steps: Array = g._crd().bond_steps
	var h := _label("♥".repeat(n) + "♡".repeat(maxi(0, steps.size() - n)) + ("   %d / %d" % [int(g.cr_book[id].get("hearts", 0)), int(steps[n])] if n < steps.size() else ""), 18)
	h.modulate = Color(1.0, 0.7, 0.76)
	vb.add_child(h)

func _up(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)

func _btn(t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", Game.ui_px(15))
	b.pressed.connect(f)
	return b

# снимок модели: один кадр в своём маленьком мире
func _portrait(fig: Node3D, h: float, mid: float, seen: bool, far := 1.0) -> Control:
	var vc := TextureRect.new()      # не SubViewportContainer: тот рисует в точках окна, и на Retina модель мыльная
	vc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vc.stretch_mode = TextureRect.STRETCH_SCALE
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not seen:
		vc.modulate = Color(0, 0, 0, 0.55)
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	vc.add_child(v)
	vc.texture = v.get_texture()
	vc.resized.connect(func() -> void:
		v.size = Vector2i((vc.size * clampf(vc.get_viewport().get_screen_transform().get_scale().x, 0.5, 3.0)).round()).max(Vector2i(2, 2))
		if v.render_target_update_mode in [SubViewport.UPDATE_DISABLED, SubViewport.UPDATE_ONCE]:   # снятый раньше портрет другого размера — переснять
			v.render_target_update_mode = SubViewport.UPDATE_ONCE)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.88, 1.0)
	e.ambient_light_energy = 0.7
	we.environment = e
	v.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, PI + 0.7, 0)
	v.add_child(sun)
	v.add_child(fig)
	var c := Camera3D.new()
	c.fov = 24.0
	v.add_child(c)
	c.position = Vector3(0, h * 0.75, -(h * 1.25 + 0.55) / tan(deg_to_rad(12.0)) * 0.5 * far)
	c.look_at_from_position(c.position, Vector3(0, mid, 0))
	return vc
