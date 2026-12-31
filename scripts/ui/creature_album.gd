class_name CreatureAlbum
extends PanelContainer
# БЕСТИАРИЙ: существа (кого видели, с кем подружились, кто идёт рядом) и враги (кого встретили и победили).
# Открывает 12n2_friends.gd (_open_album), клавиша — config/creatures.tres. Данные о врагах — 12n3_beasts.gd.
# Не встреченные — тёмный силуэт и подсказка, где и когда искать.

const PLACES := ["где угодно", "на открытом лугу", "под деревьями", "у воды", "у камней"]
const TIMES := ["в любое время", "днём", "ночью", "на рассвете и закате", "в дождь"]
const TEMPERS := ["пугливое", "любопытное: посиди тихо, само подойдёт", "упрямое: увернись от лба или закройся щитом"]
const COLS := 4
const CARD := Vector2(262, 0)

var g: Node
var tab := 0       # 0 — существа, 1 — враги
var page := ""     # открыта страница умений этого друга

func fill() -> void:
	for ch: Node in get_children():
		remove_child(ch)
		ch.queue_free()
	custom_minimum_size = Vector2.ZERO
	if page != "" and g._cr_friend(page) and g._ftree(page) != null:
		add_child(FriendPage.make(self, g, page))
		await get_tree().process_frame
		await get_tree().process_frame
		reset_size()
		position = (get_viewport().get_visible_rect().size - size) * 0.5
		position.y = maxf(position.y, float(g.call("_menu_top")))
		return
	page = ""
	var m := MarginContainer.new()
	for s: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 18)
	add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	m.add_child(vb)
	var all: Array = g._cr_all() if g._crd().enabled else []
	var foes: Array = g._beast_pages() if g._pd().bestiary else []
	if all.is_empty():
		tab = 1
	elif foes.is_empty():
		tab = 0
	var head := _label("Бестиарий", 22)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(head)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	vb.add_child(tabs)
	var got := all.filter(func(d: CreatureDef) -> bool: return g._cr_friend(d.id)).size()
	var won := foes.filter(func(f: Dictionary) -> bool: return int(f["kills"]) > 0).size()
	for i in 2:
		if (all if i == 0 else foes).is_empty():
			continue
		var tb := _btn("Существа · друзей %d из %d" % [got, all.size()] if i == 0 else "Враги · побеждено %d из %d" % [won, foes.size()], func() -> void:
			tab = i
			fill())
		tb.toggle_mode = true
		tb.button_pressed = tab == i
		tabs.add_child(tb)
	if g._elm().enabled:
		vb.add_child(_circle())
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	sc.add_child(grid)
	if tab == 0:
		for d: CreatureDef in all:
			grid.add_child(_card(d))
	else:
		for f: Dictionary in foes:
			grid.add_child(_foe(f))
	var hint := _label("%s или Esc — закрыть" % g._crd().key_album if tab == 1 else "Рядом идут до %d. %s — бросить угощение, %s или Esc — закрыть" % [g._crd().team, g._crd().key_lure, g._crd().key_album], 15)
	hint.modulate.a = 0.6
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)
	await get_tree().process_frame
	if not is_instance_valid(sc):
		return
	var scr := get_viewport().get_visible_rect().size
	var top := float(g.call("_menu_top"))   # сверху — вкладки меню
	sc.custom_minimum_size = Vector2(grid.get_combined_minimum_size().x + 14.0, minf(grid.get_combined_minimum_size().y, scr.y - 210.0 - maxf(0.0, top - 30.0)))
	await get_tree().process_frame
	reset_size()
	position = (scr - size) * 0.5
	position.y = maxf(position.y, top)

# круг стихий: каждая сильнее той, что после стрелки
func _circle() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	for i: int in [1, 3, 4, 2, 1]:
		if row.get_child_count() > 0:
			var a := _label("сильнее", 13)
			a.modulate.a = 0.6
			row.add_child(a)
		row.add_child(_el_pic(i, 26))
		if row.get_child_count() < 13:
			row.add_child(_label(g._elm().title(i), 15))
	return row

func _el_pic(i: int, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = g._elm().icon(i)
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

# значок стихии в углу портрета
func _mark(pic: Control, i: int) -> Control:
	if i > 0 and g._elm().enabled:
		var t := _el_pic(i, 32)
		t.position = Vector2(CARD.x - 50.0, 2)
		t.size = Vector2(32, 32)
		var box := Control.new()
		box.custom_minimum_size = pic.custom_minimum_size
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.size = pic.custom_minimum_size
		box.add_child(pic)
		box.add_child(t)
		return box
	return pic

func _label(t: String, px: int, wrap := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", Game.ui_px(px))
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = CARD.x - 16.0
	return l

func _card(d: CreatureDef) -> Control:
	var seen: bool = g._cr_seen(d.id)
	var mine: bool = g._cr_friend(d.id)
	var b: Dictionary = g.cr_book.get(d.id, {})
	var walks: bool = g.cr_team.has(d.id)
	var bx := _box(walks)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	bx.add_child(vb)
	var lk := CreatureLook.new()
	var form: CreatureDef = g._fr_form(d.id) if mine else d      # вырос — и на портрете взрослый
	lk.build(form, bool(b.get("rare", false)) and bool(b.get("shiny", false)))
	lk.rotation.y = 0.5
	vb.add_child(_mark(_portrait(lk, maxf(0.7, lk.top + 0.1), (maxf(0.7, lk.top + 0.1) + form.hover) * 0.5, seen), d.element if seen else 0))
	lk.step(0.01, 0.0)
	_fresh(vb, [d.id])
	if mine:
		vb.add_child(_name_edit(d.id, d.title))
	else:
		var nm := _label(d.title if seen else "?", 18)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(nm)
	var where: String = ", ".join(d.biomes.map(func(x: SurfaceBiomeDef) -> String: return "«%s»" % x.title)) + ": " if not d.biomes.is_empty() else ""
	var when: String = TIMES[g._cr_time_of(d)]
	if d.time == 4 and not g._wdef().weather_on:
		when = TIMES[3]
	var info := "Искать: %s%s, %s" % [where, PLACES[d.place], when]
	if mine:
		_hearts(vb, d.id)
		_level(vb, d.id)
		info = d.about
		if String(g._gf_text(d)) != "":
			info += "\n" + String(g._gf_text(d))
		if String(g._el_text(d)) != "":
			info += "\n" + String(g._el_text(d))
		if g._crd().rare and not bool(b.get("rare", false)):
			info += "\nРедкий окрас: ещё не встречен"
		var hp := _label(_up(g._cr_help_text(d, g._cr_step(d.id))), 14, true)
		hp.modulate = Color(0.8, 1.0, 0.8)
		vb.add_child(hp)
	elif seen:
		info += "\nНрав: %s\nЛюбит: %s" % [TEMPERS[d.temper], g._cr_likes(d)]
		for t: String in [g._way_text(d), g._el_text(d)]:
			if t != "":
				info += "\n" + t
	var l := _label(info, 14, true)
	l.modulate.a = 0.75
	vb.add_child(l)
	if mine:
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(sp)
		var row := _team_row(vb, d.id)
		if bool(b.get("rare", false)):
			row.add_child(_btn("Обычный" if bool(b.get("shiny", false)) else "Редкий", func() -> void:
				g._cr_shiny(d.id, not bool(b.get("shiny", false)))
				fill()))
		_grown_btn(row, d.id)
		if g._ask_def(d.id) != null:
			var free: int = g._ftree_free(d.id)
			var ab := _btn("Умения" + (" ✦%d" % free if free > 0 else ""), func() -> void:
				page = d.id
				fill())
			if free > 0:
				ab.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))
			row.add_child(ab)
	return bx

# имя друга можно поменять
func _name_edit(id: String, title: String) -> LineEdit:
	var b: Dictionary = g.cr_book[id]
	var nm := LineEdit.new()
	nm.text = g._cr_name(id)
	nm.max_length = 16
	nm.alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.placeholder_text = title
	nm.tooltip_text = "Нажми и дай своё имя"
	nm.add_theme_font_size_override("font_size", Game.ui_px(18))
	nm.text_changed.connect(func(t: String) -> void:
		b["name"] = "" if t.strip_edges() == title else t.strip_edges())
	nm.text_submitted.connect(func(_t: String) -> void: nm.release_focus())
	return nm

func _hearts(vb: Control, id: String) -> void:
	var n: int = g._cr_step(id)
	var steps: Array = g._crd().bond_steps
	var h := _label("♥".repeat(n) + "♡".repeat(maxi(0, steps.size() - n)) + ("   %d / %d" % [int(g.cr_book[id].get("hearts", 0)), int(steps[n])] if n < steps.size() else ""), 16)
	h.modulate = Color(1.0, 0.7, 0.76)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(h)

# уровень друга: растёт от дороги и боёв вместе (12n4c_friend_grow.gd)
func _level(vb: Control, id: String) -> void:
	var v: Dictionary = g._gr_view(id)
	if v.is_empty():
		return
	vb.add_child(FriendPage.level_bar(self, v, CARD.x - 16.0, 17))

# вырос, но больше нравится маленьким
func _grown_btn(row: Control, id: String) -> void:
	if not g._fr_big(id):
		return
	var small := bool((g.cr_book[id] as Dictionary).get("young", false))
	row.add_child(_btn("Взрослый" if small else "Маленький", func() -> void:
		g._fr_young(id, not small)
		fill()))

func _team_row(vb: Control, id: String) -> HFlowContainer:
	var row := HFlowContainer.new()      # не влезло — кнопки переходят на вторую строку, карточка не шире других
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	vb.add_child(row)
	row.add_child(_btn("Пусть погуляет" if g.cr_team.has(id) else "Взять с собой", func() -> void:
		g._cr_take(id)
		fill()))
	return row

func _box(gold: bool) -> PanelContainer:
	var bx := PanelContainer.new()
	bx.custom_minimum_size = CARD
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1.0, 0.9, 0.6, 0.12) if gold else Color(1, 1, 1, 0.05)
	st.border_color = Color(1.0, 0.85, 0.5, 0.7) if gold else Color(1, 1, 1, 0.12)
	st.set_border_width_all(2 if gold else 1)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(8)
	bx.add_theme_stylebox_override("panel", st)
	return bx

# страница врага: силуэт с подсказкой → встретил (кто это) → победил (повадки, добыча, прибавка к урону)
func _foe(f: Dictionary) -> Control:
	var d: EnemyDef = f["def"]
	var known: bool = f["known"]
	var kills: int = f["kills"]
	var lord: bool = f.get("lord", false)
	var bx := _box(lord)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	bx.add_child(vb)
	var pal := "m:" + d.id
	var mine: bool = not lord and g._cr_friend(pal)
	if mine and g.cr_team.has(pal):
		bx.add_theme_stylebox_override("panel", _box(true).get_theme_stylebox("panel"))
	var fig: Node3D = g._beast_figure(d)
	if fig.get_meta("model"):
		fig.rotation.y = PI + 0.5
	var h := maxf(0.5, float(fig.get_meta("h")))
	vb.add_child(_mark(_portrait(fig, h, h * 0.5, known), d.nature if known else 0))
	_fresh(vb, [f["key"]] if lord else [d.id, pal])
	if mine:
		vb.add_child(_name_edit(pal, d.title))
	else:
		var nm := _label(f["title"] if known else "?", 18, true)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(nm)
	if kills > 0:
		var pd: ProgressDef = g._pd()
		var st: int = g._beast_step(d.id)
		var t := "Побеждён ×%d" % kills
		if not lord and st > 0:
			t += "  ·  +%d%% урона" % int(round(g._beast_bonus(d.id) * 100.0))
		if not lord and st < pd.max_steps:
			t += "\nДо прибавки ещё %d" % ((st + 1) * g._beast_every() - kills)
		var w := _label(t, 14, true)
		w.modulate = Color(1.0, 0.86, 0.6)
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(w)
	var lines: Array[String] = []
	if not known:
		lines.append("Искать: " + String(f["home"]))
	else:
		var met: Dictionary = f["met"]
		if String(met.get("where", "")) != "":
			lines.append("Встречен: %s%s" % [met["where"], ", " + String(met["when"]) if String(met.get("when", "")) != "" else ""])
		if kills == 0:
			lines.append("Победи, чтобы узнать повадки")
		else:
			if String(g._beast_habit(d)) != "":
				lines.append(_up(g._beast_habit(d)))
			if String(g._beast_drops(d)) != "":
				lines.append("Добыча: " + String(g._beast_drops(d)))
			if String(g._el_foe_text(d)) != "":
				lines.append(g._el_foe_text(d))
		if not mine and not lord and g._crd().tame:
			lines.append("Можно приручить: ослабь и угости" if d.tameable else "Приручить нельзя")
	var l := _label("\n".join(lines), 14, true)
	l.modulate.a = 0.75
	vb.add_child(l)
	if mine:
		_hearts(vb, pal)
		_level(vb, pal)
		var hp := _label("Приручён. " + _up(g._cr_help_text(g._cr_def(pal), g._cr_step(pal))), 14, true)
		hp.modulate = Color(0.8, 1.0, 0.8)
		vb.add_child(hp)
		_grown_btn(_team_row(vb, pal), pal)
	return bx

# «новое»: страница изменилась с тех пор, как сюда заглядывали (13b2_news.gd)
func _fresh(vb: Control, keys: Array) -> void:
	var now: Dictionary = g.menu_fresh.get("album", {})
	if not keys.any(func(k: String) -> bool: return now.has(k)):
		return
	var l := _label("новое", 14)
	l.modulate = g._newsd().dot_color
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(l)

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
func _portrait(fig: Node3D, h: float, mid: float, seen: bool) -> Control:
	var vc := SubViewportContainer.new()
	vc.stretch = true
	vc.custom_minimum_size = Vector2(CARD.x - 16.0, 120)
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not seen:
		vc.modulate = Color(0, 0, 0, 0.55)
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	vc.add_child(v)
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
	c.position = Vector3(0, h * 0.75, -(h * 1.25 + 0.55) / tan(deg_to_rad(12.0)) * 0.5)
	c.look_at_from_position(c.position, Vector3(0, mid, 0))
	return vc
