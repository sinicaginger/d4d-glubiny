extends "res://scripts/dungeon/06b_item_card.gd"
# ГЛУБИНЫ · подземелье · ИНВЕНТАРЬ С ГЕРОЕМ ПОСЕРЕДИНЕ (config/ui_look.tres → hero_center, только в светлом виде окон)
# Цепочка файлов: … → 06_inventory → 06b_item_card → 06c_light_inv → 07_map_gen → … → dungeon.gd (каждый расширяет предыдущий).
#
# Ячейки и окна те же, что в прежнем виде (04_init_art.gd): здесь они только переставляются и возвращаются обратно.
# Слева — сам герой в одежде (своя копия в маленьком мире, живёт, пока окно открыто), вокруг надетое; справа рюкзак и характеристики списком.

const LI_LEFT := ["head", "body", "feet"]
const LI_RIGHT := ["shield", "ring", "amulet", "pet"]
const LI_HEAD := 46.0         # черта под заголовком
const LI_SLOT := 58.0

# размеры окон: складываются из расстояний config/ui_look.tres (_li_measure)
var _li_eq := Vector2(440, 552)
var _li_bag := 440.0
var _li_stats := 276.0       # отсюда список характеристик
var _li_pad := 24.0
var _li_sum := 0             # для каких расстояний всё расставлено

var _li_was := false
var _li_old := {}            # узел → [position, size] прежнего вида
var _li_caps := {}           # слот → подпись
var _li_pic: TextureRect
var _li_vp: SubViewport
var _li_key := 0
var _li_yaw := 0.0           # на сколько героя повернули мышью
var _li_deco: Control
var _li_low: Control         # черты и строки под списком характеристик
var _li_rows := 0
var _li_rh := 22.0           # высота строки списка

func _li_on() -> bool:
	return scr != "shop" and UiLook.mode("win") != UiLook.OLD and UiLook.def().hero_center

func _init_inventory() -> void:
	super()
	UiLook.me.changed.connect(func() -> void:
		if inv_root.visible and (scr == "inv" or scr == "shop"):
			_refresh_inv())
	inv_root.visibility_changed.connect(func() -> void:   # имя оружия под хотбаром лезло под нижний край окон
		if hud_ui != null:
			(hud_ui.get_node("Bottom/Weapon") as Label).self_modulate.a = 0.0 if inv_root.visible and _li_on() else 1.0)
	for k: String in slot_w:
		if not k.begins_with("inv:") or int(k.substr(4)) >= HOTBAR:
			(slot_w[k]["p"] as Control).set_meta("look_cell", true)
	for w: Dictionary in shop_slots:
		(w["p"] as Control).set_meta("look_cell", true)
	var hb := inv_root.get_node("hotbar") as Control
	hb.set_meta("look_self", false)
	hb.material = null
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
	_li_deco.draw.connect(func() -> void: _li_rule(_li_deco, LI_HEAD, _li_eq.x))
	eqw.add_child(_li_deco)
	eqw.move_child(_li_deco, 0)
	_li_pic = TextureRect.new()
	_li_pic.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_li_pic.gui_input.connect(_li_turn)
	_li_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_li_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_li_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	eqw.add_child(_li_pic)
	eqw.move_child(_li_pic, 1)
	_li_pic.visibility_changed.connect(_li_sleep)
	_li_low = Control.new()
	_li_low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(_li_low)
	win.move_child(_li_low, 0)
	_li_low.draw.connect(func() -> void:
		_li_rule(_li_low, LI_HEAD, _li_bag)
		_li_rule(_li_low, _li_stats - 7.0, _li_bag)
		for i in range(0, _li_rows, 2):   # строки через одну чуть светлее: глаз не теряет строку
			_li_low.draw_rect(Rect2(_li_pad - 4.0, _li_stats - 1.0 + i * _li_rh, _li_bag - _li_pad * 2.0 + 8.0, _li_rh), Color(1, 1, 1, 0.055)))

# true — расстояния поменялись
func _li_measure() -> bool:
	var d := UiLook.def()
	var sum := [d.inv_pad, d.inv_cells, d.inv_cells_down, d.inv_worn, d.inv_rows].hash()
	if sum == _li_sum:
		return false
	_li_sum = sum
	_li_pad = float(d.inv_pad)
	_li_eq = Vector2(392.0 + _li_pad * 2.0, 62.0 + LI_SLOT * 4.0 + d.inv_worn * 3.0 + 78.0)
	_li_bag = 57.0 * 6.0 + d.inv_cells * 5.0 + _li_pad * 2.0
	_li_stats = 262.0 + d.inv_cells_down * 2.0
	return true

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
	if on and _li_measure() and _li_was:
		_li_spread()
	if on == _li_was:
		return
	_li_was = on
	for k: String in slot_w:
		(slot_w[k] as Dictionary).erase("was")
	if on:
		eq_gold.reparent(win, false)
		stats_grid.reparent(win, false)
		_li_spread()
		detail_label.add_theme_font_size_override("font_size", Game.ui_px(15))
	else:
		stats_grid.add_theme_constant_override("v_separation", 2)
		detail_label.add_theme_font_size_override("font_size", Game.ui_px(14))
		eq_gold.reparent(eqw, false)
		stats_grid.reparent(eqw, false)
		for c: Control in _li_old:
			c.position = _li_old[c][0]
			c.size = _li_old[c][1]
		for s: String in _li_caps:
			(_li_caps[s] as Label).add_theme_font_size_override("font_size", Game.ui_px(11))
			(_li_caps[s] as Label).add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	UiLook.me.again(eqw)
	UiLook.me.again(win)

# места ячеек, надписей и списка
func _li_spread() -> void:
	var d := UiLook.def()
	for s: String in _li_caps:
		_li_put(_li_caps[s], (_li_caps[s] as Label).position)
	for side in 2:
		var names: Array = [LI_LEFT, LI_RIGHT][side]
		for i in names.size():
			if slot_w.has("eq:" + String(names[i])):
				_li_put(slot_w["eq:" + String(names[i])]["p"], Vector2(_li_pad if side == 0 else _li_eq.x - _li_pad - LI_SLOT, 62.0 + i * (LI_SLOT + d.inv_worn)), Vector2(LI_SLOT, LI_SLOT))
	for i in range(HOTBAR, INV_SIZE):
		var k := i - HOTBAR
		_li_put(slot_w["inv:%d" % i]["p"], Vector2(_li_pad + (k % 6) * (57 + d.inv_cells), 58 + (k / 6) * (57 + d.inv_cells_down)), Vector2(57, 57))
	_li_put(eq_title, Vector2(_li_pad, 12))
	_li_put(eq_gold, Vector2(_li_bag - _li_pad - 204.0, 20), Vector2(204, 22))
	_li_put(inv_title, Vector2(_li_pad, 12))
	_li_put(detail_label, Vector2(_li_pad, _li_stats - 30.0), Vector2(_li_bag - _li_pad * 2.0, 24))
	_li_put(stats_grid, Vector2(_li_pad + 4.0, _li_stats), Vector2(_li_bag - _li_pad * 2.0 - 8.0, 200))
	stats_grid.add_theme_constant_override("v_separation", d.inv_rows)
	_li_pic.position = Vector2(_li_pad + 58.0, 52)
	_li_pic.size = _li_eq - Vector2(_li_pad * 2.0 + 116.0, 62)

func _refresh_inv() -> void:
	var on := _li_on()
	_li_layout(on)
	super()
	if not on:
		return
	var eqw := inv_root.get_node("eqwin") as Control
	var win := inv_root.get_node("win") as Control
	var rows := stats_grid.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion()).size() / 2
	var row := _mk_label(Vector2.ZERO, 14, stats_grid, Color.WHITE, false)
	_li_rows = rows
	_li_rh = row.get_combined_minimum_size().y + UiLook.def().inv_rows
	stats_grid.remove_child(row)
	row.free()
	win.size = Vector2(_li_bag, maxf(_li_eq.y, _li_stats + _li_rh * rows + 12.0))
	eqw.size = Vector2(_li_eq.x, win.size.y)
	detail_label.size = Vector2(_li_bag - _li_pad * 2.0, 24)
	lvl_label.visible = _lv_on()
	lvl_label.position = Vector2(14, _li_eq.y - 74.0)
	_place_windows()
	for s: String in _li_caps:
		var c := _li_caps[s] as Label
		c.size = Vector2(LI_SLOT + 30.0, 20)
		c.position = (slot_w["eq:" + s]["p"] as Control).position + Vector2(-15.0, LI_SLOT + 2.0)
		c.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
		c.add_theme_font_size_override("font_size", Game.ui_px(13))
	_li_deco.queue_redraw()
	_li_low.queue_redraw()
	_li_hero()

# черта во всю ширину окна
func _li_rule(c: Control, y: float, w: float) -> void:
	c.draw_line(Vector2(_li_pad - 4.0, y), Vector2(w - _li_pad + 4.0, y), Color(1, 1, 1, 0.35), 1.0)

# ───── ГЕРОЙ ─────

func _li_sleep() -> void:
	if _li_vp == null:
		return
	var on := _li_pic.is_visible_in_tree()
	if not on:
		_li_yaw = 0.0   # в следующий раз снова лицом
		_li_pose()
	_li_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_li_vp.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_DISABLED

# герой поворачивается, пока левая кнопка зажата и мышь ведут вбок
func _li_turn(ev: InputEvent) -> void:
	var mm := ev as InputEventMouseMotion
	if mm != null and mm.button_mask & MOUSE_BUTTON_MASK_LEFT and held.is_empty():
		_li_yaw = wrapf(_li_yaw + mm.relative.x * 0.012, -PI, PI)
		_li_pose()

func _li_pose() -> void:
	var m := _li_vp.get_node_or_null("Model") as Node3D if _li_vp != null else null
	if m != null:
		m.rotation.y = _li_yaw + (0.0 if m.get("front_z") != false else PI)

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
	_li_pose()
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
	e.ambient_light_energy = 0.5   # светлее — и лицо выгорает в белое
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	v.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 32, 0)
	sun.light_energy = 0.6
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
