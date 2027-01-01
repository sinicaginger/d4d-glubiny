extends Control
## ГЛАВНОЕ МЕНЮ (scenes/main_menu.tscn). Все кнопки и картинки — узлы сцены: меняй фон (%Background),
## шрифты и стиль кнопок (тема res://scenes/ui/game_theme.tres), расположение — как угодно.

@export_file("*.tscn") var play_scene := "res://scenes/mascot.tscn"
@export var show_dungeon_button := false   ## старый режим «забеги по подземельям» (через хаб)

var _new_world: Control
var _worlds: Control
var _heroes: Control
var _continue: Button

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.lab_take()
	Game.leave_world()   # вернулись из мира — он сохранён
	Game.hero_id = ""
	Game.hero_only = false
	Game.create_backdrop = false
	Audio.set_context("menu", "")
	_backdrop()
	%Play.pressed.connect(func() -> void: Game.go(play_scene))
	%Play.visible = show_dungeon_button
	_world_buttons()
	%Editor.visible = Game.cfg.menu_editor
	%Help.visible = Game.cfg.menu_help
	%Editor.pressed.connect(func() -> void: Game.go(Game.SCENE_EDITOR))
	%Help.pressed.connect(func() -> void: _panel(%HelpPanel))
	%Settings.pressed.connect(func() -> void:
		_panel(%SettingsPanel)
		%Title.hide())   # окно сбоку, без названия виден сам мир
	%Quit.pressed.connect(func() -> void: get_tree().quit())
	%HelpPanel.closed.connect(_back)
	%SettingsPanel.closed.connect(_back)
	_light()
	_back()
	if Game.fresh_hero != "":   # героя только что создали: сразу выбираем ему мир
		_open_worlds(Game.fresh_hero)
		Game.fresh_hero = ""
	if Game.lab_again != "":    # фон перестроили из пульта: он вернётся вместе с миром
		_lab_ask()

# ───── ПУЛЬТ АВТОРА ПОВЕРХ МЕНЮ (клавиша lab_key, только из редактора) ─────
# Сам пульт — scripts/ui/lab_panel.gd, его ведёт мир за кнопками (scripts/dungeon/12d_lab.gd). Кнопки меню при этом работают
var _lab_layer: CanvasLayer
var _lab_note: Label
var _lab_soon := false          # попросили раньше, чем мир готов

func _lab_on() -> bool:
	return is_instance_valid(_dungeon) and _dungeon.get("lab_at") == "menu"

func _lab_key(ev: InputEvent) -> bool:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo or not Game.cfg.lab_on or not OS.has_feature("editor"):
		return false
	if k.physical_keycode == KEY_ESCAPE and _lab_on():
		_lab_shut()
		return true
	if k.physical_keycode != OS.find_keycode_from_string(Game.cfg.lab_key) or get_viewport().gui_get_focus_owner() is LineEdit:
		return false
	if _lab_on():
		_lab_shut()
	else:
		_lab_ask()
	return true

func _lab_ask() -> void:
	if _lab_soon:
		return
	if _menu_world == null:
		_lab_say("Пульту нужен живой мир за меню. Включить его: пульт в игре → «Бой и герой» → «Камера и экран» → «Главное меню: фон»")
		get_tree().create_timer(6.0).timeout.connect(_lab_say.bind(""))
		return
	_lab_soon = true
	if not _grown():
		_lab_say("Пульт откроется, как только построится мир за меню")
	while not _grown():
		await _frame()
		if _asked:
			return
	_lab_soon = false
	_lab_say("")
	if _lab_layer == null:
		_lab_layer = CanvasLayer.new()
		_lab_layer.layer = 5
		add_child(_lab_layer)
	_dungeon.call("_lab_open", "menu", _lab_layer)
	_lab_room(-(_dungeon.get("lab_ui") as Control).offset_left)
	if Game.lab_again != "":
		(_dungeon.get("lab_ui") as Control).call("go_spot", Game.lab_again)
		Game.lab_again = ""

func _lab_shut() -> void:
	if _lab_on():
		_dungeon.call("_lab_close")
	_lab_room(0.0)

# пульт закрывает правый край: меню и его окна встают посередине того, что осталось
func _lab_room(w: float) -> void:
	for c: Control in [$Margin, %Subtitle, %Stats, %SettingsPanel, %HelpPanel, _new_world, _worlds, _heroes]:
		if not c.has_meta("lab_right"):
			c.set_meta("lab_right", c.offset_right)
		c.offset_right = float(c.get_meta("lab_right")) - w

func _lab_say(t: String) -> void:
	if _lab_note == null:
		_lab_note = Label.new()
		_lab_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 24)
		_lab_note.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_lab_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lab_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lab_note.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # как и сам пульт, по-русски
		_lab_note.set_meta("look", "menu")
		add_child(_lab_note)
	_lab_note.text = t
	_lab_note.visible = t != ""

func _process(_d: float) -> void:
	if _lab_on():   # эти две кнопки включают галочками
		%Editor.visible = Game.cfg.menu_editor
		%Help.visible = Game.cfg.menu_help

# ───── СВЕТЛЫЙ ВИД (config/ui_look.tres → menu) ─────
# Кнопки без рамок на одном стекле (или прямо на мире), у выбранной — тонкая линия и ромбик; точки света и перья.
func _light() -> void:
	for n: Control in [%Title, %Buttons, %Subtitle, %Stats]:
		n.set_meta("look", "menu")
	UiLook.title_line(%Title, "menu")
	var motes := LightMotes.new("menu")
	add_child(motes)
	move_child(motes, $Margin.get_index())
	var box := %Buttons as VBoxContainer
	box.set_meta("look_self", false)
	box.draw.connect(func() -> void:
		if UiLook.mode("menu") == UiLook.GLASS:
			box.draw_style_box(UiLook.pane(18.0, UiLook.def().paper_solid, 22.0), Rect2(Vector2.ZERO, box.size).grow_individual(0, 14, 0, 14)))
	box.sort_children.connect(_light_move)
	($Margin/Column as Container).sort_children.connect(_light_move)
	UiLook.me.changed.connect(_light_on)
	_light_on()

func _light_on() -> void:
	var d := UiLook.def()
	var md := UiLook.mode("menu")
	var on := md != UiLook.OLD
	var box := %Buttons as VBoxContainer
	box.set_meta("look_glass", md == UiLook.GLASS)
	box.add_theme_constant_override("separation", d.menu_gap if on else 10)
	box.custom_minimum_size.x = d.menu_width if on else 420
	for c in box.get_children():
		if c is Button:
			FlatButton.put(c as Button, "menu", on, d.menu_font)
			(c as Button).custom_minimum_size.y = d.menu_row if on else 46
	for n: Control in [%Title, box, %Subtitle, %Stats]:
		UiLook.me.again(n)
	box.queue_redraw()
	($Margin/Column as Container).queue_sort()

# сдвиги из настроек: столбец каждый раз ставит название и кнопки на свои места заново
func _light_move() -> void:
	if UiLook.mode("menu") == UiLook.OLD or is_queued_for_deletion():
		return
	_light_shift.call_deferred()

func _light_shift() -> void:
	var d := UiLook.def()
	for p: Array in [[%Title, d.title_move], [%Buttons, d.buttons_move]]:
		var c := p[0] as Control
		if c.get_meta("look_at", Vector2.INF) != c.position:
			c.position += Vector2(p[1] as Vector2i)
			c.set_meta("look_at", c.position)

# живая поляна за меню (game_config → menu_backdrop; вид — scenes/ui/menu_backdrop.tscn).
# Ставится сразу над тёмной заливкой: картинка %Background (если задашь), логотипы и кнопки — поверх.
func _backdrop() -> void:
	if not Game.cfg.menu_backdrop:
		return
	var bd: Control = null
	if Game.cfg.menu_backdrop_kind == 0 and ResourceLoader.exists("res://config/world.tres"):
		bd = _world_backdrop()
	elif ResourceLoader.exists("res://scenes/ui/menu_backdrop.tscn"):
		bd = (load("res://scenes/ui/menu_backdrop.tscn") as PackedScene).instantiate()
	if bd == null:
		return
	add_child(bd)
	var bc := get_node_or_null("BackgroundColor")
	move_child(bd, bc.get_index() + 1 if bc != null else 0)
	# открыто окно (настройки, миры, герои…) — мир за ним замирает на последнем кадре и не нагружает компьютер
	var vps := bd.find_children("*", "SubViewport", true, false)
	if vps.is_empty():
		return
	var vp := vps[0] as SubViewport
	%Buttons.visibility_changed.connect(func() -> void:
		if %Buttons.visible or not is_inside_tree():
			Gfx.release()
		else:
			Gfx.hold(vp, _backdrop_busy.bind(vp)))

func _backdrop_busy(_dt: float, vp: SubViewport) -> bool:
	if _menu_world == null:
		return false
	return _lab_on() or not _grown() or bool(_dungeon.call("_surf_busy"))

# настоящий мир по сиду game_config.menu_seed: строится в своём окне (SubViewport) под кнопками.
# Без героя, интерфейса, домов, жителей и мобов; камера облетает стартовую точку (game_config menu_cam_*).
func _world_backdrop() -> Control:
	var kept := Game.kept_world   # вернулись из создания героя: мир уже построен
	Game.kept_world = null
	var slow: bool = Game.cfg.menu_instant and kept == null
	if not slow and kept == null:
		Loading.begin("menu")   # до сборки фона меню ещё не показывается: экран загрузки (game_config «Экран загрузки»)
		Loading.step("scene")
	var w := Game.world if kept != null else (load("res://config/world.tres") as WorldDef).duplicate() as WorldDef
	if Game.cfg.menu_seed != 0:
		w.world_seed = Game.cfg.menu_seed
	Game.world = w
	_menu_world = w
	Game.run_loc = {"id": "surface", "name": "Надмир", "surface": true, "biome": String(Game.biomes.keys()[0]) if not Game.biomes.is_empty() else "crypt", "floors": 1, "tier": 0, "levels": []}
	Game.run_cls = 0
	Game.menu_bg = true
	var box := SubViewportContainer.new()
	box.name = "MenuWorld"
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.handle_input_locally = false
	vp.audio_listener_enable_3d = false
	box.add_child(vp)
	Gfx.add_view(vp)
	_view = vp
	if kept != null:
		_dungeon = kept
		vp.add_child(kept)
		kept.call_deferred("create_to_menu")   # когда окно встанет на экран
		return box
	if slow:
		box.hide()   # пока мир не готов, не рисуется
		_grow.call_deferred(box)
		return box
	var ps := Loading.fetch(Game.SCENE_DUNGEON) as PackedScene
	var dg := (ps if ps != null else load(Game.SCENE_DUNGEON) as PackedScene).instantiate()
	Loading.step("hero")
	_dungeon = dg
	vp.add_child.call_deferred(dg)
	return box

# ───── МЕНЮ СРАЗУ, МИР — ПОТОМ (game_config menu_instant) ─────
# Меню уже на экране, а мир за ним строится по частям (dungeon: Game.menu_slow, _breath). Пока его нет — его же снимок:
# с прошлого запуска, а если такого нет (первый запуск, сменили вид меню) — картинка из комплекта (game_config menu_picture).
const PICTURE := "user://menu_world_%s.jpg"
const OWN_PICTURE := "res://sprites/menu_world.jpg"
const PICTURE_W := 2560         # ширина снимка: на экране Retina он не должен отличаться от живого мира
var _dungeon: Node = null       # мир за кнопками
var _view: SubViewport = null
var _asked := false             # мир уже отдают окну создания героя

# следующий кадр. Меню уже закрывают (нажали «Продолжить») — ждать здесь, пока его не удалят, и ничего больше не делать
func _frame() -> void:
	await Game.get_tree().process_frame
	while not is_inside_tree():
		await Game.get_tree().process_frame

func _grown() -> bool:
	return is_instance_valid(_dungeon) and _dungeon.get("menu_ready") == true

# у каждого вида меню свой снимок: сменили сид, камеру или час — прежний не подходит
func _picture_path() -> String:
	var c: GameConfig = Game.cfg
	var dc := load("res://config/day_cycle.tres") as DayCycleDef if ResourceLoader.exists("res://config/day_cycle.tres") else null
	var hour: float = dc.hold_hour if dc != null and dc.hold_time else c.menu_hour
	# 2 — номер снимка: с 30 декабря по 1 января камера стояла в углу карты, у воды, и такие снимки больше не годятся
	return PICTURE % str(hash([2, c.menu_seed, c.menu_cam_center, c.menu_cam_radius, c.menu_cam_height, c.menu_cam_tilt,
		c.menu_cam_start, c.menu_cam_outward, c.menu_cam_fov, hour]))

func _picture() -> Texture2D:
	var path := _picture_path()
	var img := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if img != null and not img.is_empty():
		return ImageTexture.create_from_image(img)
	var own: String = Game.cfg.menu_picture
	if own == "" or not ResourceLoader.exists(own):
		own = OWN_PICTURE   # пусто или файл пропал: тёмного экрана быть не должно
	return load(own) as Texture2D if ResourceLoader.exists(own) else null

func _grow(box: Control) -> void:
	var pic := TextureRect.new()
	pic.name = "Picture"
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = _picture()
	add_child(pic)
	move_child(pic, box.get_index())   # под миром: он проявляется поверх снимка
	for i in 3:
		await _frame()
	# сцена со всеми скриптами читается с диска в фоне
	var ps: PackedScene = null
	if ResourceLoader.load_threaded_request(Game.SCENE_DUNGEON) == OK:
		while not _asked and ResourceLoader.load_threaded_get_status(Game.SCENE_DUNGEON) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await _frame()
		ps = ResourceLoader.load_threaded_get(Game.SCENE_DUNGEON) as PackedScene
	if ps == null:
		ps = load(Game.SCENE_DUNGEON) as PackedScene
	_dungeon = ps.instantiate()
	Game.menu_slow = not _asked
	_view.add_child(_dungeon)
	while not _asked and not _grown():
		await _frame()
	if _asked:
		return   # дальше миром распоряжается give_world
	Game.menu_slow = false
	box.modulate.a = 0.0
	box.show()
	# первые кадры — самые долгие (видеокарта готовит материалы), а земля вокруг камеры ещё грубая: их не видно
	var t := Time.get_ticks_msec()
	var n := 0
	while n < 20 or (bool(_dungeon.call("_surf_busy")) and Time.get_ticks_msec() - t < 8000):
		await _frame()
		if _asked:
			return
		n += 1
	var tw := create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 1.2)
	tw.tween_callback(pic.queue_free)
	tw.tween_interval(1.5)   # трава и дальняя земля уже точно на месте
	tw.tween_callback(_keep_picture)

# снимок мира без кнопок — на следующий запуск
func _keep_picture() -> void:
	if _asked:
		return
	var img := _view.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var path := _picture_path()
	WorkerThreadPool.add_task(func() -> void:
		for f in DirAccess.get_files_at("user://"):   # снимки прежних видов меню больше не нужны
			if f.begins_with("menu_world") and f.ends_with(".jpg"):
				DirAccess.remove_absolute("user://" + f)
		if img.get_width() > PICTURE_W:
			img.resize(PICTURE_W, img.get_height() * PICTURE_W / img.get_width(), Image.INTERPOLATE_BILINEAR)
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(path, 0.92))

## отдать построенный мир окну создания героя (Game._start_create); null — такого мира за меню нет.
## Ещё строится — достроить сразу, за экраном загрузки
func give_world(world_seed: int) -> Node:
	if _menu_world == null or _menu_world.world_seed != world_seed or _asked:
		return null
	_asked = true
	_lab_shut()
	if not _grown():
		Loading.begin("menu")
		Game.menu_slow = false   # дальше без передышек
		while not _grown():
			await _frame()
		Loading.finish()
	var dg := _dungeon
	dg.call("_lab_drop")
	_dungeon = null
	Game.world = _menu_world
	_menu_world = null   # мир ушёл вместе с окном: при закрытии меню его не трогать
	_view.remove_child(dg)
	return dg

var _menu_world: WorldDef = null
func _exit_tree() -> void:
	Game.menu_slow = false
	Game.menu_bg = false
	if _menu_world != null and Game.world == _menu_world:
		Game.world = load("res://config/world.tres") as WorldDef if ResourceLoader.exists("res://config/world.tres") else null

# «Продолжить», «Миры», «Герои» — как в Minecraft / Cube World. Окна — сцены new_world_panel / worlds_panel / heroes_panel.
# Каким будет новый мир, решает автор игры в пульте (P → «Мир» → «Записать»), здесь — прежнее окно: название, сид, размер, враги, острова, горы.
# «Миры» — и готовые миры, и кнопка «Новый мир»; миров ещё нет — сразу окно нового.
# Герои отдельно от миров: создал мир → выбрал (или создал) героя; любой герой входит в любой мир.
func _world_buttons() -> void:
	_new_world = (load("res://scenes/ui/new_world_panel.tscn") as PackedScene).instantiate()
	_worlds = (load("res://scenes/ui/worlds_panel.tscn") as PackedScene).instantiate()
	_heroes = (load("res://scenes/ui/heroes_panel.tscn") as PackedScene).instantiate()
	for p: Control in [_new_world, _worlds, _heroes]:
		add_child(p)
		p.hide()
		if p.has_signal("closed"):
			p.connect("closed", _close_new if p == _new_world else _back)
		else:
			push_error("%s: скрипт окна не загрузился — смотри ошибки в Output" % p.name)
	var box: Control = %Buttons
	_continue = Button.new()
	_continue.name = "Continue"
	var ld := Button.new()
	ld.name = "Worlds"
	ld.text = "Миры"
	var hb := Button.new()
	hb.name = "Heroes"
	hb.text = "Герои"
	for b: Button in [hb, ld, _continue]:
		b.custom_minimum_size = Vector2(0, 46)
		box.add_child(b)
		box.move_child(b, 0)
	var last := Game.last_world()
	_continue.visible = last != ""
	if last != "":
		var w := Game.list_worlds().filter(func(x: Dictionary) -> bool: return x["slot"] == last)
		var wn := String(w[0]["name"]) if not w.is_empty() else last
		var hid := String(w[0].get("hero", "")) if not w.is_empty() else ""
		var hn := String(Game.hero_get(hid).get("name", ""))
		_continue.text = "Продолжить — %s" % (wn + ("  ·  " + hn if hn != "" else ""))
		_continue.pressed.connect(func() -> void:
			if hn != "":
				Game.enter_world(last)
			else:
				_pick_hero(last, wn))
	ld.pressed.connect(_open_worlds)
	hb.pressed.connect(func() -> void:
		%Buttons.hide()
		_heroes.call("open_for", ""))
	_new_world.connect("made", func(slot: String) -> void:
		_new_world.hide()
		_to_world(slot, String(Game.list_worlds().filter(func(x: Dictionary) -> bool: return x["slot"] == slot)[0]["name"])))
	_worlds.connect("pick", func(slot: String) -> void:
		_worlds.hide()
		_to_world(slot, String(Game.list_worlds().filter(func(x: Dictionary) -> bool: return x["slot"] == slot)[0]["name"])))
	_worlds.connect("fresh", func() -> void:
		_worlds.hide()
		_new_world.show())

var _hero := ""   # герой уже выбран (его только что создали): мир откроется сразу им

# окно «Миры»; hid — герой, который войдёт в выбранный мир ("" — героя выберут после)
func _open_worlds(hid := "") -> void:
	_hero = hid
	%Buttons.hide()
	%Title.hide()   # вернёт _back
	_worlds.set("hero_name", String(Game.hero_get(hid).get("name", "")))
	(_new_world if Game.list_worlds().is_empty() else _worlds).show()

# из окна нового мира — назад к списку миров, а если их нет — в меню
func _close_new() -> void:
	if Game.list_worlds().is_empty():
		_back()
		return
	_new_world.hide()
	_worlds.show()

func _to_world(slot: String, wname: String) -> void:
	if _hero != "":
		Game.enter_world(slot, _hero)
	else:
		_pick_hero(slot, wname)

# выбрать героя для мира (нет героев — сразу создание нового в этом мире)
func _pick_hero(slot: String, wname: String) -> void:
	if Game.list_heroes().is_empty():
		Game.enter_world(slot, "")
		return
	%Buttons.hide()
	_heroes.call("open_for", slot, wname)

func _panel(p: Control) -> void:
	%Buttons.hide()
	p.show()

func _back() -> void:
	%HelpPanel.hide()
	%SettingsPanel.hide()
	%Title.show()
	if _new_world != null:
		_new_world.hide()
		_worlds.hide()
		_heroes.hide()
	%Buttons.show()
	var sv := Game.sv
	%Stats.visible = show_dungeon_button
	%Stats.text = "Золото: %d  ·  Пройдено локаций: %d  ·  Забегов: %d  ·  Убито врагов: %d" % [int(sv.get("gold", 0)),
		(sv.get("cleared", {}) as Dictionary).size(), int(sv.get("runs", 0)), int(sv.get("kills", 0))]
	_focus.call_deferred(_continue if _continue != null and _continue.visible else %Buttons.get_child(0))

func _unhandled_input(ev: InputEvent) -> void:
	if _lab_key(ev):
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("ui_cancel") and not %Buttons.visible:
		if _new_world != null and _new_world.visible:
			_close_new()
		else:
			_back()

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
