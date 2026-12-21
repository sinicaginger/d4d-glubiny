extends "res://scripts/dungeon/03_state.gd"
# ГЛУБИНЫ · подземелье · запуск сцены, пиксель-арт из кода, создание игрока, света и камеры
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── СТАРТ И СОХРАНЕНИЕ ─────────────────────────

func _ready() -> void:
	randomize()
	sv = Game.sv
	if ResourceLoader.exists(SPR + "bat.png"):
		tex_bat = load(SPR + "bat.png")
	if ResourceLoader.exists(SPR + "slime.png"):
		tex_slime = load(SPR + "slime.png")
	_init_scene()
	# на наклоне лестничного марша вверх и вниз одна скорость (без этого вверх медленнее)
	player.floor_constant_speed = true
	player.floor_max_angle = maxf(player.floor_max_angle, deg_to_rad(46.0))
	_init_hud()
	_init_inventory()
	_connect_ui()
	_apply_settings()
	_new_run(Game.run_cls)

func _apply_settings() -> void:
	mouse_sens = MOUSE_SENS * float(sv.get("sens", 1.0))
	Game.apply_settings()

func _save() -> void:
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
	fx_mesh = BoxMesh.new()
	fx_mesh.size = Vector3(0.12, 0.12, 0.12)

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
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.draw.connect(_draw_overlay)
	hud_layer.add_child(overlay)
	for i in HOTBAR:
		var s := _mk_slot(overlay, Vector2.ZERO, 50.0, false)
		if not CFG.ui_glass_hud:
			(s["p"] as Control).material = null   # размытие под хотбаром каждый кадр — дорого (особенно на Retina)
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
	var win := Panel.new()
	win.name = "win"
	win.size = Vector2(780, 580)
	var ws := StyleBoxFlat.new()
	ws.bg_color = Color(0, 0, 0, 0.45)
	ws.border_color = Color(1, 1, 1)
	ws.set_border_width_all(1)
	ws.set_corner_radius_all(10)
	win.add_theme_stylebox_override("panel", ws)
	inv_root.add_child(win)
	var dark := Color(0.92, 0.92, 0.92)
	inv_title = _mk_label(Vector2(16, 8), 20, win, dark, false)
	var pos_eq := {"head": Vector2(16, 44), "body": Vector2(16, 100), "feet": Vector2(16, 156),
		"shield": Vector2(74, 44), "ring": Vector2(74, 100), "amulet": Vector2(74, 156)}
	for s: String in EQ_SLOTS:
		var w := _mk_slot(win, pos_eq[s], 52.0, true)
		(w["p"] as Panel).gui_input.connect(_slot_input.bind("eq", s))
		(w["p"] as Panel).mouse_entered.connect(_slot_hover.bind("eq", s))
		slot_w["eq:" + s] = w
	stats_label = _mk_label(Vector2(140, 40), 13, win, dark, false)
	stats_label.size = Vector2(250, 240)
	var rl := _mk_label(Vector2(16, 264), 14, win, dark, false)
	rl.text = "Реликвии забега:"
	relic_box = HFlowContainer.new()
	relic_box.position = Vector2(16, 290)
	relic_box.size = Vector2(370, 40)
	relic_box.add_theme_constant_override("h_separation", 3)
	relic_box.add_theme_constant_override("v_separation", 3)
	win.add_child(relic_box)
	var bl := _mk_label(Vector2(400, 20), 14, win, dark, false)
	bl.text = "Рюкзак"
	for i in range(HOTBAR, INV_SIZE):
		var k := i - HOTBAR
		var w2 := _mk_slot(win, Vector2(400 + (k % 6) * 56, 44 + (k / 6) * 56), 52.0, true)
		(w2["p"] as Panel).gui_input.connect(_slot_input.bind("inv", i))
		(w2["p"] as Panel).mouse_entered.connect(_slot_hover.bind("inv", i))
		slot_w["inv:%d" % i] = w2
	var hl := _mk_label(Vector2(400, 216), 14, win, dark, false)
	hl.text = "Хотбар (клавиши 1-9, 0)"
	for i in HOTBAR:
		var w3 := _mk_slot(win, Vector2(400 + (i % 6) * 56, 238 + (i / 6) * 56), 52.0, true)
		(w3["p"] as Panel).gui_input.connect(_slot_input.bind("inv", i))
		(w3["p"] as Panel).mouse_entered.connect(_slot_hover.bind("inv", i))
		(w3["hint"] as Label).text = str((i + 1) % 10)
		slot_w["inv:%d" % i] = w3
	shop_panel = Control.new()
	shop_panel.position = Vector2(140, 36)
	shop_panel.size = Vector2(250, 180)
	win.add_child(shop_panel)
	var shl := _mk_label(Vector2(0, 0), 14, shop_panel, dark, false)
	shl.text = "Товары торговца (клик — купить):"
	for i in 8:
		var w4 := _mk_slot(shop_panel, Vector2((i % 4) * 58, 24 + (i / 4) * 74), 52.0, true)
		(w4["p"] as Panel).gui_input.connect(_slot_input.bind("shop", i))
		(w4["p"] as Panel).mouse_entered.connect(_slot_hover.bind("shop", i))
		var price := _mk_label(Vector2(0, 52), 12, w4["p"], Color(1, 0.85, 0.4), false)
		price.size = Vector2(52, 16)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w4["price"] = price
		shop_slots.append(w4)
	detail_label = _mk_label(Vector2(16, 390), 14, win, dark, false)
	detail_label.size = Vector2(748, 120)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	inv_hint = _mk_label(Vector2(16, 528), 12, win, Color(1, 1, 1, 0.5), false)
	inv_hint.size = Vector2(748, 44)
	inv_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	held_icon = TextureRect.new()
	held_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	held_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	held_icon.size = Vector2(44, 44)
	held_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_root.add_child(held_icon)

# сообщение в лог слева внизу (hud.tscn → %Log)
## строка в лог без баннера; key — склеивать подряд идущие строки с тем же ключом
func _log(text: String, col := Color(0.85, 0.85, 0.85), key := "") -> void:
	if hud_ui != null and hud_ui.has_method("add_log"):
		hud_ui.add_log(text, col, key)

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
		hud_ui.add_log(text, col)
	else:
		banner_text = text
		banner_t = _t

# крупная надпись сверху — только название этажа
func _title(text: String, t := 3.0) -> void:
	banner_text = text
	banner_t = t
