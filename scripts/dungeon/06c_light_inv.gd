extends "res://scripts/dungeon/06b_item_card.gd"
# ГЛУБИНЫ · подземелье · ИНВЕНТАРЬ С ГЕРОЕМ ПОСЕРЕДИНЕ (config/ui_look.tres → hero_center, только в светлом виде окон)
# Цепочка файлов: … → 06_inventory → 06b_item_card → 06c_light_inv → 07_map_gen → … → dungeon.gd (каждый расширяет предыдущий).
#
# Ячейки и окна те же, что в прежнем виде (04_init_art.gd): здесь они только переставляются и возвращаются обратно.
# Слева — сам герой в одежде (своя копия в маленьком мире, живёт, пока окно открыто), вокруг надетое; справа рюкзак и три числа.

const LI_LEFT := ["head", "body", "feet"]
const LI_RIGHT := ["shield", "ring", "amulet", "pet"]
const LI_EQ := Vector2(440, 566)
const LI_BAG := Vector2(440, 532)
const LI_SLOT := 66.0

var _li_was := false
var _li_old := {}            # узел → [position, size] прежнего вида
var _li_caps := {}           # слот → подпись
var _li_pic: TextureRect
var _li_vp: SubViewport
var _li_key := 0
var _li_deco: Control
var _li_nums := {}           # "HP" → Label
var _li_bars := {}           # "Бодрость" → NeedLine
var _li_low: Control         # низ рюкзака: числа и полоски

func _li_on() -> bool:
	return scr != "shop" and UiLook.mode("win") != UiLook.OLD and UiLook.def().hero_center

func _init_inventory() -> void:
	super()
	UiLook.me.changed.connect(func() -> void:
		if inv_root.visible and (scr == "inv" or scr == "shop"):
			_refresh_inv())
	var hb := inv_root.get_node("hotbar") as Control
	hb.set_meta("look_self", false)
	hb.draw.connect(func() -> void:
		if UiLook.mode("win") == UiLook.GLASS:
			hb.draw_style_box(UiLook.pane(30.0), Rect2(Vector2.ZERO, hb.size).grow_individual(18, 7, 18, 9))
		elif UiLook.mode("win") == UiLook.AIR:
			UiLook.fade_line(hb, Vector2(hb.size.x * 0.5, hb.size.y + 4.0), hb.size.x * 0.56, Color(UiLook.def().air_ink, 0.9)))
	UiLook.me.changed.connect(hb.queue_redraw)
	var motes := LightMotes.new("win")
	inv_root.add_child(motes)
	inv_root.move_child(motes, 1)
	# мир под светлым инвентарём чуть светлее: белое и точки видно и на ярком небе
	var veil := Control.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_meta("look_self", false)
	veil.draw.connect(func() -> void:
		if UiLook.mode("win") != UiLook.OLD and scr == "inv" and CFG.inv_live:
			veil.draw_rect(Rect2(Vector2.ZERO, veil.size), Color(UiLook.paper(), UiLook.def().veil) if UiLook.mode("win") == UiLook.GLASS else Color(UiLook.def().air_shadow, UiLook.def().veil * 1.6)))
	inv_root.add_child(veil)
	inv_root.move_child(veil, 1)
	UiLook.me.changed.connect(veil.queue_redraw)
	inv_root.visibility_changed.connect(veil.queue_redraw)

func _li_put(c: Control, pos: Vector2, sz := Vector2.ZERO) -> void:
	if not _li_old.has(c):
		_li_old[c] = [c.position, c.size]
	c.position = pos
	if sz != Vector2.ZERO:
		c.size = sz

# подписи ячеек одежды: 04_init_art кладёт их в окно сразу за ячейкой
func _li_find_caps() -> void:
	for s: String in EQ_SLOTS:
		var p := slot_w["eq:" + s]["p"] as Control
		var i := p.get_index() + 1
		if i < p.get_parent().get_child_count() and p.get_parent().get_child(i) is Label:
			_li_caps[s] = p.get_parent().get_child(i)

func _li_build() -> void:
	_li_find_caps()
	var eqw := inv_root.get_node("eqwin") as Panel
	var win := inv_root.get_node("win") as Panel
	_li_deco = Control.new()
	_li_deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_li_deco.set_meta("look_self", false)
	_li_deco.draw.connect(_li_draw_deco)
	eqw.add_child(_li_deco)
	eqw.move_child(_li_deco, 0)
	_li_pic = TextureRect.new()
	_li_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_li_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_li_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_li_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_li_pic.position = Vector2(80, 22)
	_li_pic.size = Vector2(280, 524)
	eqw.add_child(_li_pic)
	eqw.move_child(_li_pic, 1)
	_li_pic.visibility_changed.connect(_li_sleep)
	_li_low = Control.new()
	_li_low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(_li_low)
	_li_low.draw.connect(func() -> void:
		for y: float in [0.0, 76.0]:
			UiLook.fade_line(_li_low, Vector2(190, y), 196.0, Color(1, 1, 1, 0.6), 1.5))
	for i in 3:
		var k: String = ["HP", "Урон", "Броня"][i]
		var v := _mk_label(Vector2(i * 130.0, 4), 27, _li_low, Color.WHITE, false)
		v.add_theme_font_override("font", hud_ui.call("_bar_font"))
		var n := _mk_label(Vector2(i * 130.0, 42), 14, _li_low, Color(1, 1, 1, 0.8), false)
		n.text = k
		_li_nums[k] = v
	for i in 2:
		var k: String = ["Бодрость", "Температура"][i]
		var n := _mk_label(Vector2(i * 196.0, 82), 14, _li_low, Color(1, 1, 1, 0.8), false)
		n.text = k
		var b := NeedLine.new()
		b.position = Vector2(i * 196.0, 108)
		b.size = b.custom_minimum_size
		_li_low.add_child(b)
		_li_bars[k] = [n, b]

# переставить всё в светлый вид или вернуть
func _li_layout(on: bool) -> void:
	if on and _li_deco == null:
		_li_build()
	if _li_deco == null:
		return
	var eqw := inv_root.get_node("eqwin") as Panel
	var win := inv_root.get_node("win") as Panel
	for c: Control in [_li_deco, _li_pic, _li_low]:
		c.visible = on
	if on == _li_was:
		return
	_li_was = on
	for k: String in slot_w:
		(slot_w[k] as Dictionary).erase("was")
	if on:
		for s: String in _li_caps:
			_li_put(_li_caps[s], (_li_caps[s] as Label).position)
		# рамка без свечения: светящуюся копию ставит сам UiLook
		var own: Array = eqw.get_meta("look_sb") if eqw.has_meta("look_sb") else ([eqw.get_theme_stylebox("panel")] if eqw.has_theme_stylebox_override("panel") else [])
		eqw.remove_meta("look_sb")
		eqw.set_meta("look_sb0", own)
		eqw.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		eqw.set_meta("look_glass", false)
		for side in 2:
			var names: Array = [LI_LEFT, LI_RIGHT][side]
			for i in names.size():
				if not slot_w.has("eq:" + String(names[i])):
					continue
				var p := slot_w["eq:" + String(names[i])]["p"] as Control
				p.set_meta("look_round", true)
				_li_put(p, Vector2(18.0 if side == 0 else LI_EQ.x - 18.0 - LI_SLOT, 62.0 + i * 118.0), Vector2(LI_SLOT, LI_SLOT))
		for i in range(HOTBAR, INV_SIZE):
			var k := i - HOTBAR
			_li_put(slot_w["inv:%d" % i]["p"], Vector2(27 + (k % 6) * 66, 66 + (k / 6) * 64))
		_li_put(eq_title, Vector2(0, 0), Vector2(LI_EQ.x, 30))
		eq_title.add_theme_constant_override("outline_size", 5)
		eq_title.add_theme_color_override("font_outline_color", Color.BLACK)
		eq_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eq_gold.reparent(win, false)
		_li_put(eq_gold, Vector2(210, 20), Vector2(204, 22))
		_li_put(inv_title, Vector2(28, 12))
		_li_put(detail_label, Vector2(28, 262), Vector2(384, 46))
		_li_put(inv_hint, Vector2(28, 440), Vector2(384, 50))
		_li_low.position = Vector2(28, 312)
		inv_hint.add_theme_font_size_override("font_size", Game.ui_px(12))
		inv_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
		detail_label.add_theme_font_size_override("font_size", Game.ui_px(15))
	else:
		if eqw.has_meta("look_sb0"):
			var own: Array = eqw.get_meta("look_sb0")
			if own.is_empty():
				eqw.remove_theme_stylebox_override("panel")
			else:
				eqw.add_theme_stylebox_override("panel", own[0])
		eqw.remove_meta("look_glass")
		inv_hint.add_theme_font_size_override("font_size", Game.ui_px(11))
		inv_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
		detail_label.add_theme_font_size_override("font_size", Game.ui_px(14))
		eq_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		eq_title.add_theme_constant_override("outline_size", 0)
		eq_gold.reparent(eqw, false)
		for c: Control in _li_old:
			c.position = _li_old[c][0]
			c.size = _li_old[c][1]
		for s: String in _li_caps:
			(_li_caps[s] as Label).material = null
			(_li_caps[s] as Label).add_theme_constant_override("outline_size", 0)
			(_li_caps[s] as Label).add_theme_font_size_override("font_size", Game.ui_px(11))
			(_li_caps[s] as Label).add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
		for k: String in slot_w:
			(slot_w[k]["p"] as Control).remove_meta("look_round")
	UiLook.me.again(eqw)
	UiLook.me.again(win)

func _refresh_inv() -> void:
	var on := _li_on()
	_li_layout(on)
	super()
	if not on:
		return
	var eqw := inv_root.get_node("eqwin") as Control
	var win := inv_root.get_node("win") as Control
	var lines := world_on and bool(call("_wdef").needs_enabled)
	eqw.size = LI_EQ
	win.size = LI_BAG if lines else LI_BAG - Vector2(0, 40)
	detail_label.size = Vector2(384, 46)
	inv_hint.position = Vector2(28, win.size.y - 84.0)
	inv_hint.size = Vector2(384, 50)
	stats_grid.hide()
	lvl_label.visible = _lv_on()
	lvl_label.position = Vector2(14, LI_EQ.y - 74.0)
	_place_windows()
	for s: String in _li_caps:   # подпись: у пустой ячейки — внутри круга, у занятой — под ней
		var p := slot_w["eq:" + s]["p"] as Control
		var c := _li_caps[s] as Label
		var empty: bool = (equip.get(s, {}) as Dictionary).is_empty()
		c.size = Vector2(LI_SLOT + 30.0, 20)
		c.position = p.position + Vector2(-15.0, LI_SLOT * 0.5 - 11.0 if empty else LI_SLOT + 4.0)
		c.add_theme_color_override("font_color", Color.WHITE)
		c.add_theme_color_override("font_outline_color", Color.BLACK)
		c.add_theme_constant_override("outline_size", 0 if empty else 4)
		c.add_theme_font_size_override("font_size", Game.ui_px(12 if empty else 14))
		c.material = UiLook.me.mat("ink", UiLook.mode("win") == UiLook.AIR or not empty, "win")
		p.move_to_front()
		c.move_to_front()
	_li_numbers()
	_li_deco.queue_redraw()
	_li_low.queue_redraw()
	_li_hero()

func _inv_live_tick(delta: float) -> void:
	if not _li_was:
		super(delta)
		return
	_inv_live_t -= delta
	if _inv_live_t <= 0.0:
		_inv_live_t = 0.2
		_li_numbers()

func _li_numbers() -> void:
	var w := _weapon()
	var vals := {"HP": str(int(ceil(player_hp))), "Урон": ("%.1f" % float(w["dmg"])).trim_suffix(".0"), "Броня": ("%.1f" % armor).trim_suffix(".0")}
	for k: String in vals:
		var l := _li_nums[k] as Label
		if l.text != vals[k]:
			l.text = vals[k]
	(_li_nums["HP"] as Label).add_theme_color_override("font_color", Color(1.0, 0.35, 0.35) if player_hp < max_hp * 0.3 else Color.WHITE)
	var lines := world_on and bool(call("_wdef").needs_enabled)
	for k: String in _li_bars:
		for c: Control in _li_bars[k]:
			c.visible = lines
	if lines:
		(_li_bars["Бодрость"][1] as NeedLine).put(need_rest / 100.0, false)
		(_li_bars["Температура"][1] as NeedLine).put(_temp_now(), true)

# сияющий круг под ногами и тонкие линии от надетых вещей к герою
func _li_draw_deco() -> void:
	if UiLook.mode("win") == UiLook.OLD:
		return
	var c := Vector2(LI_EQ.x * 0.5, LI_EQ.y - 46.0)
	var col := UiLook.paper() if UiLook.mode("win") == UiLook.GLASS else UiLook.def().air_ink
	_li_deco.draw_set_transform(c, 0.0, Vector2(1.0, 0.13))
	_li_deco.draw_circle(Vector2.ZERO, 128.0, Color(col, 0.2), true, -1.0, true)
	for i in 4:
		_li_deco.draw_arc(Vector2.ZERO, 128.0 + i * 3.0, 0.0, TAU, 96, Color(col, 0.9 - i * 0.24), 9.0, true)
	_li_deco.draw_set_transform(Vector2.ZERO)
	for s: String in _li_caps:
		if (equip.get(s, {}) as Dictionary).is_empty():
			continue
		var p := slot_w["eq:" + s]["p"] as Control
		var left := p.position.x < LI_EQ.x * 0.5
		var a := p.position + Vector2(LI_SLOT + 5.0 if left else -5.0, LI_SLOT * 0.5)
		var b := a + Vector2(42.0 if left else -42.0, 0)
		_li_deco.draw_polygon(PackedVector2Array([a, b, b + Vector2(0, 1.5), a + Vector2(0, 1.5)]), PackedColorArray([col, Color(col, 0), Color(col, 0), col]))

# ───── ГЕРОЙ ─────

func _li_sleep() -> void:
	if _li_vp == null:
		return
	var on := _li_pic.is_visible_in_tree()
	_li_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_li_vp.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_DISABLED

func _li_hero() -> void:
	var src := tp_root.get_node_or_null("Model") as Node3D if tp_root != null and is_instance_valid(tp_root) else null
	if src == null or src.scene_file_path == "":
		_li_pic.texture = null
		return
	if _li_vp == null:
		_li_vp = _li_room()
		add_child(_li_vp)
	# точек столько, сколько картинка занимает на экране: на Retina герой не мыльный
	var k := clampf(get_viewport().get_screen_transform().get_scale().x, 0.5, 2.0)
	_li_vp.size = Vector2i((_li_pic.size * k).round())
	_li_pic.texture = _li_vp.get_texture()
	var look: HeroLookDef = call("_hero_look")
	var key := [call("_worn_list"), get("hero_look_d"), CFG.hero_model].hash()
	if key == _li_key and _li_vp.has_node("Model"):
		_li_sleep()
		return
	_li_key = key
	var old := _li_vp.get_node_or_null("Model")
	if old != null:
		_li_vp.remove_child(old)
		old.queue_free()
	var m := (load(src.scene_file_path) as PackedScene).instantiate() as Node3D
	m.name = "Model"
	_li_vp.add_child(m)
	if m.has_method("drive") and look != null and CFG.hero_model == null:
		call("_worn_put", m)
		HeroVox.apply(m, look, call("_vs_material", true), CFG.hero_spr(), CFG.hero_sprites_pixel_folder if CFG.hero_sprites_pixel_art else CFG.hero_sprites_folder, CFG.hero_sprites_vertical, CFG.hero_sprites_pixel if CFG.hero_sprites_pixel_art else 0.0, call("_hero_ase"))
	m.rotation.y = 0.0 if m.get("front_z") != false else PI
	_li_sleep()

func _li_room() -> SubViewport:
	var v := SubViewport.new()
	v.name = "InvHero"
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.86, 0.9, 1.0)
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	v.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 32, 0)
	v.add_child(sun)
	var body := StaticBody3D.new()   # пол: стоящий герой ищет его лучом
	var sh := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(20, 1, 20)
	sh.shape = bx
	sh.position.y = -0.5
	body.add_child(sh)
	v.add_child(body)
	var c := Camera3D.new()
	c.fov = 20.0
	v.add_child(c)
	c.look_at_from_position(Vector3(0, 0.98, 1.0 / tan(deg_to_rad(10.0))), Vector3(0, 0.88, 0))
	return v
