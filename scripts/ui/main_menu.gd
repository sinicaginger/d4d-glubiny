extends Control
## ГЛАВНОЕ МЕНЮ (scenes/main_menu.tscn). Все кнопки и картинки — узлы сцены: меняй фон (%Background),
## шрифты и стиль кнопок (тема res://scenes/ui/game_theme.tres), расположение — как угодно.

@export_file("*.tscn") var play_scene := "res://scenes/mascot.tscn"
@export var show_editor_button := true

@export var show_dungeon_button := false   ## старый режим «забеги по подземельям» (через хаб)

var _new_world: Control
var _worlds: Control
var _heroes: Control
var _continue: Button

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.leave_world()   # вернулись из мира — он сохранён
	Audio.set_context("menu", "")
	_backdrop()
	%Play.pressed.connect(func() -> void: Game.go(play_scene))
	%Play.visible = show_dungeon_button
	_world_buttons()
	%Editor.visible = show_editor_button
	%Editor.pressed.connect(func() -> void: Game.go(Game.SCENE_EDITOR))
	%Help.pressed.connect(func() -> void: _panel(%HelpPanel))
	%Settings.pressed.connect(func() -> void:
		_panel(%SettingsPanel)
		%Title.hide())   # окно сбоку, без названия виден сам мир
	%Quit.pressed.connect(func() -> void: get_tree().quit())
	%HelpPanel.closed.connect(_back)
	%SettingsPanel.closed.connect(_back)
	_back()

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
	var dg := vp.get_child(0) if vp.get_child_count() > 0 else null
	return dg == null or not dg.is_node_ready() or bool(dg.call("_surf_busy"))

# настоящий мир по сиду game_config.menu_seed: строится в своём окне (SubViewport) под кнопками.
# Без героя, интерфейса, домов, жителей и мобов; камера облетает стартовую точку (game_config menu_cam_*).
func _world_backdrop() -> Control:
	Loading.begin("menu")   # до сборки фона меню ещё не показывается: экран загрузки (game_config «Экран загрузки»)
	Loading.step("scene")
	var w := (load("res://config/world.tres") as WorldDef).duplicate() as WorldDef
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
	var ps := Loading.fetch(Game.SCENE_DUNGEON) as PackedScene
	var dg := (ps if ps != null else load(Game.SCENE_DUNGEON) as PackedScene).instantiate()
	Loading.step("hero")
	vp.add_child.call_deferred(dg)   # мир строится уже после того, как меню показалось
	return box

var _menu_world: WorldDef = null
func _exit_tree() -> void:
	Game.menu_bg = false
	if _menu_world != null and Game.world == _menu_world:
		Game.world = load("res://config/world.tres") as WorldDef if ResourceLoader.exists("res://config/world.tres") else null

# «Продолжить», «Новый мир», «Миры», «Герои» — как в Minecraft / Cube World. Окна — сцены new_world_panel / worlds_panel / heroes_panel.
# Герои отдельно от миров: создал мир → выбрал (или создал) героя; любой герой входит в любой мир.
func _world_buttons() -> void:
	_new_world = (load("res://scenes/ui/new_world_panel.tscn") as PackedScene).instantiate()
	_worlds = (load("res://scenes/ui/worlds_panel.tscn") as PackedScene).instantiate()
	_heroes = (load("res://scenes/ui/heroes_panel.tscn") as PackedScene).instantiate()
	for p: Control in [_new_world, _worlds, _heroes]:
		add_child(p)
		p.hide()
		if p.has_signal("closed"):
			p.connect("closed", _back)
		else:
			push_error("%s: скрипт окна не загрузился — смотри ошибки в Output" % p.name)
	var box: Control = %Buttons
	_continue = Button.new()
	_continue.name = "Continue"
	var nw := Button.new()
	nw.name = "NewWorld"
	nw.text = "Новый мир"
	var ld := Button.new()
	ld.name = "Worlds"
	ld.text = "Миры"
	var hb := Button.new()
	hb.name = "Heroes"
	hb.text = "Герои"
	for b: Button in [hb, ld, nw, _continue]:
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
	nw.pressed.connect(func() -> void: _panel(_new_world))
	ld.pressed.connect(func() -> void: _panel(_worlds))
	hb.pressed.connect(func() -> void:
		%Buttons.hide()
		_heroes.call("open_for", ""))
	_new_world.connect("made", func(slot: String) -> void:
		_new_world.hide()
		_pick_hero(slot, String(Game.list_worlds().filter(func(x: Dictionary) -> bool: return x["slot"] == slot)[0]["name"])))
	_worlds.connect("pick", func(slot: String) -> void:
		_worlds.hide()
		_pick_hero(slot, String(Game.list_worlds().filter(func(x: Dictionary) -> bool: return x["slot"] == slot)[0]["name"])))
	ld.visible = not Game.list_worlds().is_empty()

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
	if ev.is_action_pressed("ui_cancel") and not %Buttons.visible:
		_back()

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
