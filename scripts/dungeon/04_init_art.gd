extends "res://scripts/dungeon/03_state.gd"
# ГЛУБИНЫ · подземелье · запуск сцены, пиксель-арт из кода, создание игрока, света и камеры
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── СТАРТ И СОХРАНЕНИЕ ─────────────────────────

func _ready() -> void:
	randomize()
	sv = Game.sv.duplicate(true) if Game.menu_bg else Game.sv   # фон меню ничего не пишет в сохранение
	if ResourceLoader.exists(SPR + "bat.png"):
		tex_bat = load(SPR + "bat.png")
	if ResourceLoader.exists(SPR + "slime.png"):
		tex_slime = load(SPR + "slime.png")
	_init_scene()
	await call("_breath")
	# на наклоне лестничного марша вверх и вниз одна скорость (без этого вверх медленнее)
	player.floor_constant_speed = true
	player.floor_max_angle = maxf(player.floor_max_angle, deg_to_rad(46.0))
	_init_hud()
	_init_inventory()
	_connect_ui()
	_apply_settings()
	Gfx.changed.connect(func(key: String) -> void:
		if Game.menu_slow:
			_gfx_late = true   # мир за меню ещё строится: учесть, когда будет готов
		else:
			call("_gfx_changed", key))
	await call("_breath")
	await _new_run(Game.run_cls)
	if Game.menu_bg:
		if _gfx_late:
			call("_gfx_changed", "")
		call("_menu_bg_start")

var _gfx_late := false

func _apply_settings() -> void:
	mouse_sens = MOUSE_SENS * float(sv.get("sens", 1.0))
	Game.apply_settings()

func _save() -> void:
	if Game.menu_bg:
		return
	Game.save_game()

# ───────────────────────── ПИКСЕЛЬ-АРТ ─────────────────────────

#func _tex(sname: String, over: Dictionary = {}) -> Texture2D:
	#var key := sname
	#for k in over.keys():
		#key += "|" + str(k) + (over[k] as Color).to_html()
	#if tcache.has(key):
		#return tcache[key]
	#var path := SPR + sname + ".png"
	#if over.is_empty() and ResourceLoader.exists(path):
		#tcache[key] = load(path)
		#return tcache[key]
	#var rows: Array = SPR_ROWS[sname]
	#var pal: Dictionary = SPR_PAL[sname]
	#var w := String(rows[0]).length()
	#var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	#img.fill(Color(0, 0, 0, 0))
	#for y in rows.size():
		#var r: String = rows[y]
		#for x in w:
			#var ch := r[x]
			#if ch == ".":
				#continue
			#var c := Color(0.1, 0.047, 0.118)
			#if ch != "k":
				#c = over.get(ch, pal.get(ch, Color.MAGENTA))
			#img.set_pixel(x, y, c)
	#var tx := ImageTexture.create_from_image(img)
	#tcache[key] = tx
	#return tx

func _tex(sname: String, over: Dictionary = {}) -> Texture2D:
	var key := sname
	for k in over.keys():
		key += "|" + str(k) + (over[k] as Color).to_html()
	if tcache.has(key):
		return tcache[key]
	var path := SPR + sname + ".png"
	if ResourceLoader.exists(path):
		var tx: Texture2D = load(path)
		tcache[key] = tx
		return tx
	var rows: Array = SPR_ROWS[sname]
	var pal: Dictionary = SPR_PAL[sname]
	var w := String(rows[0]).length()
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		var r: String = rows[y]
		for x in w:
			var ch := r[x]
			if ch == ".":
				continue
			var c := Color(0.1, 0.047, 0.118)
			if ch != "k":
				c = over.get(ch, pal.get(ch, Color.MAGENTA))
			img.set_pixel(x, y, c)
	var tx := ImageTexture.create_from_image(img)
	tx.set_meta("img", img)   # цвета врага берут отсюда (MobModel.colors_from): спрашивать картинку у видеокарты — рывок кадра
	tx.resource_name = sname   # по этому имени ищется модель models/<имя>.vox (13b_voxel_sprites.gd)
	tcache[key] = tx
	return tx

func _item_tex(it: Dictionary) -> Texture2D:
	if it.is_empty():
		return null
	if it.has("tex") and ResourceLoader.exists(String(it["tex"])):
		return load(String(it["tex"])) as Texture2D   # своя картинка (материалы)
	return _tex(String(it.get("icon", "gem")), it.get("ov", {}))

func _relic_tex(id: String) -> Texture2D:
	var r: Array = RELICS[id]
	var icon: String = r[2]
	var c: Color = r[3]
	var ov := {}
	if c != Color(1, 1, 1):
		match icon:
			"orb": ov = {"O": c, "L": c.lightened(0.6), "D": c.darkened(0.4)}
			"gem": ov = {"L": c, "W": c.lightened(0.7)}
			"potion": ov = {"L": c}
			"horn": ov = {"B": c, "W": c.lightened(0.5)}
			"skull": ov = {"W": c}
			"heart": ov = {"R": c}
			"dagger", "chest", "sword", "axe": ov = {"B": c}
			"ring": ov = {"R": c}
			"coin": ov = {"Y": c}
			"eye": ov = {"I": c}
			"book": ov = {"R": c}
			"bow": ov = {"H": c}
	return _tex(icon, ov)

# ───────────────────────── СЦЕНА ─────────────────────────

func _init_scene() -> void:
	# окружение: если в dungeon.tscn есть свой WorldEnvironment — берём его (туман, свечение, экспозиция правятся там)
	var own := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if own != null and own.environment != null:
		env = own.environment
		own_env = true
	else:
		var we := WorldEnvironment.new()
		env = Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.3, 0.28, 0.33)
		env.ambient_light_energy = 0.9
		env.fog_enabled = true
		env.fog_density = 0.035
		env.glow_enabled = true
		env.glow_intensity = 0.7
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		we.environment = env
		add_child(we)
	base_fog = env.fog_density
	if CFG.cave_dark_backdrop:
		# «фиолетовые точки»: в щель между кубиками (пиксель на стыке граней) виден фон за стеной, а он залит
		# ярким туманом (fog_sky_affect) и ещё раздут свечением. Фон — тёмный и без тумана: щели не видны.
		# Сам туман на стенах и в залах не меняется. Ресурс сцены не трогаем — правим копию
		env = env.duplicate()
		if own != null:
			own.environment = env
		env.fog_sky_affect = 0.0
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.0, 0.0, 0.0)
	Gfx.environment(env, null)
	world_root = Node3D.new()
	add_child(world_root)
	# игрок — отдельная сцена scenes/player.tscn (фонарь, камера, руки настраиваются там)
	player = (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	add_child(player)
	head = player.get_node("Head")
	cam = player.get_node("Head/Camera")
	lantern = player.get_node("Head/Lantern")
	lantern_energy = lantern.light_energy
	_hand_weapon = player.get_node_or_null("Head/Camera/HandWeapon")
	_hand_shield = player.get_node_or_null("Head/Camera/HandShield")
	fx_mesh = AnimeBuild.dot(0.12)

func _mk_label(pos: Vector2, fsize: int, parent: Node, col := Color.WHITE, outline := true) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", Game.ui_px(fsize))
	l.add_theme_color_override("font_color", col)
	if outline:
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 5)
	else:
		l.add_theme_constant_override("outline_size", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _slot_style(sel: bool) -> StyleBoxFlat:
	# минимализм: полупрозрачный чёрный, белая рамка в 1 пиксель; выбранная ячейка — светлее и рамка ярче
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.35) if not sel else Color(1, 1, 1, 0.2)
	sb.border_color = Color(1, 1, 1, 0.45) if not sel else Color(1, 1, 1, 1)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	return sb

# окно инвентаря: полупрозрачная панель с рамкой; тянется за верхнюю полосу (заголовок)
func _mk_window(nm: String, sz: Vector2) -> Panel:
	var w := Panel.new()
	w.name = nm
	w.size = sz
	var ws := StyleBoxFlat.new()
	ws.bg_color = Color(0, 0, 0, 0.45)
	ws.border_color = Color(1, 1, 1)
	ws.set_border_width_all(1)
	ws.set_corner_radius_all(10)
	w.add_theme_stylebox_override("panel", ws)
	w.gui_input.connect(_win_drag.bind(w))
	return w

func _mk_slot(parent: Control, pos: Vector2, sz: float, interactive: bool) -> Dictionary:
	var p := Panel.new()
	p.set_meta("glass_slot", true)
	p.position = pos
	p.size = Vector2(sz, sz)
	p.add_theme_stylebox_override("panel", _slot_style(false))
	p.mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var ic := TextureRect.new()
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(5, 5)
	ic.size = Vector2(sz - 10, sz - 10)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ic)
	var lb := _mk_label(Vector2(2, sz - 21), 14, p)
	lb.size = Vector2(sz - 6, 18)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var hint := _mk_label(Vector2(0, 0), 10, p, Color(1, 1, 1, 0.4), false)
	hint.size = Vector2(sz, 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return {"p": p, "ic": ic, "lb": lb, "hint": hint}

func _init_hud() -> void:
	fx_layer = CanvasLayer.new()
	add_child(fx_layer)   # раньше hud_layer — значит, под ним
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.draw.connect(_draw_overlay)
	overlay.set_meta("look", "hud")
	overlay.set_meta("look_self", false)   # карта и метки рисуются как были
	hud_layer.add_child(overlay)
	_relic_cv = Control.new()
	_relic_cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	_relic_cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_relic_cv.draw.connect(func() -> void:
		if not _relic_pics.is_empty():
			_relic_cv.texture_filter = IconVox.filter(_relic_pics[0][0])
		for r: Array in _relic_pics:
			_relic_cv.draw_texture_rect(r[0], r[1], false))
	overlay.add_child(_relic_cv)
	for i in HOTBAR:
		var s := _mk_slot(overlay, Vector2.ZERO, 50.0, false)
		if not CFG.ui_glass_hud:
			(s["p"] as Control).remove_meta("glass_off")
			(s["p"] as Control).material = null   # размытие под хотбаром каждый кадр — дорого (особенно на Retina)
		(s["p"] as Control).set_meta("cell", ["inv", i])
		hot_slots.append(s)

func _init_inventory() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	inv_root = Control.new()
	inv_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	inv_root.visible = false
	inv_root.gui_input.connect(_inv_bg_input)
	layer.add_child(inv_root)
	var dim := ColorRect.new()
	dim.name = "Dim"   # по имени игра кладёт на него размытие (ui_blur_backdrop)
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_root.add_child(dim)
	# два окна: «Персонаж» (экипировка, характеристики, реликвии забега / товары торговца) и «Рюкзак» (вещи, хотбар).
	# Окна таскаются за заголовок; где поставила — там и откроются (game_config inv_live — игра не останавливается).
	var dark := Color(0.92, 0.92, 0.92)
	var eqw := _mk_window("eqwin", Vector2(420, 570))
	inv_root.add_child(eqw)
	var win := _mk_window("win", Vector2(380, 570))
	inv_root.add_child(win)
	eq_title = _mk_label(Vector2(20, 12), 20, eqw, dark, false)
	eq_gold = _mk_label(Vector2(200, 16), 15, eqw, Color(1.0, 0.85, 0.4), false)
	eq_gold.size = Vector2(200, 22)
	eq_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# экипировка: два ряда по три ячейки, подпись — под ячейкой
	var order := ["head", "body", "feet", "shield", "ring", "amulet", "pet"]
	for i in order.size():
		var sname: String = order[i]
		if not EQ_SLOTS.has(sname):
			continue
		var pos := Vector2(24 + (i % 3) * 72, 52 + (i / 3) * 82)
		if sname == "pet":
			pos = Vector2(258, 134)   # спутник — под строкой уровня, справа
		var w := _mk_slot(eqw, pos, 52.0, true)
		(w["p"] as Panel).gui_input.connect(_slot_input.bind("eq", sname))
		(w["p"] as Panel).mouse_entered.connect(_slot_hover.bind("eq", sname))
		(w["p"] as Panel).set_meta("cell", ["eq", sname])   # окошко вещи (06b_item_card.gd)
		var cap := _mk_label(pos + Vector2(-10, 54), 11, eqw, Color(1, 1, 1, 0.55), false)
		cap.size = Vector2(72, 16)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.text = SLOT_NAMES.get(sname, sname)
		slot_w["eq:" + sname] = w
	lvl_label = _mk_label(Vector2(250, 52), 15, eqw, dark, false)
	lvl_label.size = Vector2(150, 140)
	lvl_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	# характеристики: таблица «название — значение»
	stats_grid = GridContainer.new()
	stats_grid.columns = 2
	stats_grid.position = Vector2(24, 224)
	stats_grid.size = Vector2(372, 200)
	stats_grid.add_theme_constant_override("h_separation", 16)
	stats_grid.add_theme_constant_override("v_separation", 2)
	stats_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eqw.add_child(stats_grid)
	stats_label = _mk_label(Vector2(-1000, -1000), 13, eqw, dark, false)   # старое поле: текстом, для совместимости
	stats_label.visible = false
	relic_lbl = _mk_label(Vector2(24, 478), 14, eqw, dark, false)
	relic_lbl.text = "Реликвии забега"
	relic_box = HFlowContainer.new()
	relic_box.position = Vector2(24, 504)
	relic_box.size = Vector2(372, 40)
	relic_box.add_theme_constant_override("h_separation", 3)
	relic_box.add_theme_constant_override("v_separation", 3)
	eqw.add_child(relic_box)
	# внизу окна «Персонаж» — задания (как вкладка книги героя; в поле то же — клавиша J)
	var qb := Button.new()
	qb.name = "QuestsBtn"
	qb.text = "Задания  (J)"
	qb.anchor_top = 1.0
	qb.anchor_bottom = 1.0
	qb.offset_left = 24.0
	qb.offset_right = 210.0
	qb.offset_top = -46.0
	qb.offset_bottom = -12.0
	qb.focus_mode = Control.FOCUS_NONE
	qb.pressed.connect(func() -> void:
		call("_close_inv")
		_open_quests(1, false))
	eqw.add_child(qb)
	shop_panel = Control.new()
	shop_panel.position = Vector2(24, 224)
	shop_panel.size = Vector2(372, 200)
	eqw.add_child(shop_panel)
	var shl := _mk_label(Vector2(0, 0), 14, shop_panel, dark, false)
	shl.text = "Товары торговца (клик — купить)"
	for i in 12:
		var w4 := _mk_slot(shop_panel, Vector2((i % 4) * 72, 28 + (i / 4) * 78), 52.0, true)
		(w4["p"] as Panel).gui_input.connect(_slot_input.bind("shop", i))
		(w4["p"] as Panel).mouse_entered.connect(_slot_hover.bind("shop", i))
		(w4["p"] as Panel).set_meta("cell", ["shop", i])   # окошко вещи (06b_item_card.gd)
		var price := _mk_label(Vector2(-6, 54), 12, w4["p"], Color(1, 0.85, 0.4), false)
		price.size = Vector2(64, 16)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w4["price"] = price
		shop_slots.append(w4)
	# рюкзак и хотбар
	inv_title = _mk_label(Vector2(20, 12), 20, win, dark, false)
	inv_title.text = "Рюкзак"
	for i in range(HOTBAR, INV_SIZE):
		var k := i - HOTBAR
		var w2 := _mk_slot(win, Vector2(22 + (k % 6) * 56, 52 + (k / 6) * 56), 52.0, true)
		(w2["p"] as Panel).gui_input.connect(_slot_input.bind("inv", i))
		(w2["p"] as Panel).mouse_entered.connect(_slot_hover.bind("inv", i))
		(w2["p"] as Panel).set_meta("cell", ["inv", i])   # окошко вещи (06b_item_card.gd)
		slot_w["inv:%d" % i] = w2
	var rows := int(ceil(float(INV_SIZE - HOTBAR) / 6.0))
	# хотбар при открытом инвентаре — на своём месте внизу экрана (те же ячейки, что в игре, но их можно трогать)
	var hb := Control.new()
	hb.name = "hotbar"
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_root.add_child(hb)
	for i in HOTBAR:
		var w3 := _mk_slot(hb, Vector2(float(i) * 54.0, 0.0), 50.0, true)
		(w3["p"] as Panel).gui_input.connect(_slot_input.bind("inv", i))
		(w3["p"] as Panel).mouse_entered.connect(_slot_hover.bind("inv", i))
		(w3["p"] as Panel).set_meta("cell", ["inv", i])   # окошко вещи (06b_item_card.gd)
		(w3["hint"] as Label).text = _hot_label(i)
		slot_w["inv:%d" % i] = w3
	var dy := 52 + rows * 56 + 12
	detail_label = _mk_label(Vector2(22, dy), 14, win, dark, false)
	var wh := float(dy + 190)
	win.size.y = wh
	detail_label.size = Vector2(336, wh - dy - 64)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	inv_hint = _mk_label(Vector2(22, wh - 60), 11, win, Color(1, 1, 1, 0.5), false)
	inv_hint.size = Vector2(336, 52)
	inv_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	held_icon = TextureRect.new()
	var top := CanvasLayer.new()   # предмет «в руке» — поверх всех окон
	top.layer = 6
	add_child(top)
	held_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	held_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	held_icon.size = Vector2(44, 44)
	held_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	held_icon.visible = false
	top.add_child(held_icon)

# сообщение в лог слева внизу (hud.tscn → %Log)
## строка в лог без баннера; key — склеивать подряд идущие строки с тем же ключом
func _log(text: String, col := Color(0.85, 0.85, 0.85), key := "") -> void:
	if hud_ui != null and hud_ui.has_method("add_log"):
		hud_ui.hint_on = CFG.hint_on
		hud_ui.add_log(text, col, key, key.begins_with("hurt:"))   # сколько отняли, видно по полоске HP: в подсказки не пишем

## складывает число в одну строку лога, пока строки с тем же ключом идут подряд и не прошло 4 с
func _log_sum(key: String, add: float, fmt: String, col: Color) -> void:
	var a: Array = log_acc.get(key, [0.0, -99.0])
	if _t - float(a[1]) > 4.0:
		a[0] = 0.0
	a[0] = float(a[0]) + add
	a[1] = _t
	log_acc[key] = a
	_log(fmt % roundi(float(a[0])), col, key)

func _say(text: String, _t := 2.5, col := Color(1, 1, 1)) -> void:
	if hud_ui != null and hud_ui.has_method("add_log"):
		hud_ui.hint_on = CFG.hint_on
		hud_ui.add_log(text, col)
	else:
		banner_text = text
		banner_t = _t

# крупная надпись сверху — только название этажа
func _title(text: String, t := 3.0) -> void:
	banner_text = text
	banner_t = t
