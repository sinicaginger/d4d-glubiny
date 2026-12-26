class_name CreatureAlbum
extends PanelContainer
# АЛЬБОМ СУЩЕСТВ: кого видели, с кем подружились, кто идёт рядом. Открывает 12n2_friends.gd (_open_album), клавиша — config/creatures.tres.
# Не встреченные — тёмный силуэт и подсказка, где и когда искать.

const PLACES := ["где угодно", "на открытом лугу", "под деревьями", "у воды", "у камней"]
const TIMES := ["в любое время", "днём", "ночью", "на рассвете и закате", "в дождь"]
const TEMPERS := ["пугливое", "любопытное: посиди тихо, само подойдёт", "упрямое: увернись от лба или закройся щитом"]
const COLS := 4
const CARD := Vector2(262, 0)

var g: Node

func fill() -> void:
	for ch: Node in get_children():
		remove_child(ch)
		ch.queue_free()
	var m := MarginContainer.new()
	for s: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 18)
	add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	m.add_child(vb)
	var all: Array = g._cr_all()
	var got := all.filter(func(d: CreatureDef) -> bool: return g._cr_friend(d.id)).size()
	var head := _label("Альбом существ  ·  друзей %d из %d" % [got, all.size()], 22)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(head)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	sc.add_child(grid)
	for d: CreatureDef in all:
		grid.add_child(_card(d))
	var hint := _label("Рядом идут до %d. %s — бросить угощение, %s или Esc — закрыть" % [g._crd().team, g._crd().key_lure, g._crd().key_album], 15)
	hint.modulate.a = 0.6
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)
	await get_tree().process_frame
	if not is_instance_valid(sc):
		return
	var scr := get_viewport().get_visible_rect().size
	sc.custom_minimum_size = Vector2(grid.get_combined_minimum_size().x + 14.0, minf(grid.get_combined_minimum_size().y, scr.y - 170.0))
	await get_tree().process_frame
	reset_size()
	position = (scr - size) * 0.5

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
	var bx := PanelContainer.new()
	bx.custom_minimum_size = CARD
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1.0, 0.9, 0.6, 0.12) if walks else Color(1, 1, 1, 0.05)
	st.border_color = Color(1.0, 0.85, 0.5, 0.7) if walks else Color(1, 1, 1, 0.12)
	st.set_border_width_all(2 if walks else 1)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(8)
	bx.add_theme_stylebox_override("panel", st)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	bx.add_child(vb)
	vb.add_child(_portrait(d, seen, bool(b.get("rare", false)) and bool(b.get("shiny", false))))
	if mine:
		var nm := LineEdit.new()      # имя можно поменять
		nm.text = g._cr_name(d.id)
		nm.max_length = 16
		nm.alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.placeholder_text = d.title
		nm.tooltip_text = "Нажми и дай своё имя"
		nm.add_theme_font_size_override("font_size", Game.ui_px(18))
		nm.text_changed.connect(func(t: String) -> void:
			b["name"] = "" if t.strip_edges() == d.title else t.strip_edges())
		nm.text_submitted.connect(func(_t: String) -> void: nm.release_focus())
		vb.add_child(nm)
	else:
		var nm := _label(d.title if seen else "?", 18)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(nm)
	var where: String = ", ".join(d.biomes.map(func(x: SurfaceBiomeDef) -> String: return "«%s»" % x.title)) + ": " if not d.biomes.is_empty() else ""
	var when: String = TIMES[d.time]
	if d.time == 4 and not g._wdef().weather_on:
		when = TIMES[3]
	var info := "Искать: %s%s, %s" % [where, PLACES[d.place], when]
	if mine:
		var n: int = g._cr_step(d.id)
		var steps: Array = g._crd().bond_steps
		var h := _label("♥".repeat(n) + "♡".repeat(maxi(0, steps.size() - n)) + ("   %d / %d" % [int(b.get("hearts", 0)), int(steps[n])] if n < steps.size() else ""), 16)
		h.modulate = Color(1.0, 0.7, 0.76)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(h)
		info = d.about
		var hp := _label(_up(g._cr_help_text(d, n)), 14, true)
		hp.modulate = Color(0.8, 1.0, 0.8)
		vb.add_child(hp)
	elif seen:
		info += "\nНрав: %s\nЛюбит: %s" % [TEMPERS[d.temper], g._cr_likes(d)]
	var l := _label(info, 14, true)
	l.modulate.a = 0.75
	vb.add_child(l)
	if mine:
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(sp)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_child(row)
		row.add_child(_btn("Пусть погуляет" if walks else "Взять с собой", func() -> void:
			g._cr_take(d.id)
			fill()))
		if bool(b.get("rare", false)):
			row.add_child(_btn("Обычный" if bool(b.get("shiny", false)) else "Редкий", func() -> void:
				g._cr_shiny(d.id, not bool(b.get("shiny", false)))
				fill()))
	return bx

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
func _portrait(d: CreatureDef, seen: bool, rare: bool) -> Control:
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
	var lk := CreatureLook.new()
	v.add_child(lk)
	lk.build(d, rare)
	lk.step(0.01, 0.0)
	lk.rotation.y = 0.5
	var h := maxf(0.7, lk.top + 0.1)
	var c := Camera3D.new()
	c.fov = 24.0
	v.add_child(c)
	c.position = Vector3(0, h * 0.75, -(h * 1.25 + 0.55) / tan(deg_to_rad(12.0)) * 0.5)
	c.look_at_from_position(c.position, Vector3(0, (h + d.hover) * 0.5, 0))
	return vc
