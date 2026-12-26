extends Node3D
## ТАВЕРНА «ПОСЛЕДНИЙ ОГОНЁК» — мирная сцена между забегами.
## Ходишь по залу (WASD + мышь), подходишь к персонажам (узлы со скриптом station.gd) и жмёшь E.
## Все окна — отдельные сцены в scenes/ui (их можно перерисовать), расстановка — в самой tavern.tscn.

@export var interact_distance := 2.8
@export_multiline var welcome_text := "Таверна «Последний огонёк». Подходи к торговцам (E), дверь ведёт в путь."
@export_multiline var win_text := "С возвращением, победитель! Золото в кармане — потрать его с умом."
@export_multiline var lose_text := "Тебя вытащили из глубин едва живым. Отдохни у огня и подготовься получше."

@onready var player: CharacterBody3D = $Player
@onready var shop: Control = %ShopPanel
@onready var dialog: Control = %DialogPanel
@onready var departure: Control = %DeparturePanel
@onready var pause: Control = %PauseMenu

var stations: Array[Node] = []
var near: Node = null
var banner_t := 0.0

func _ready() -> void:
	_collect(self)
	for p: Control in [shop, dialog, departure]:
		p.closed.connect(_close)
	pause.resumed.connect(_close)
	pause.leave_requested.connect(func() -> void: Game.go(Game.SCENE_MENU))
	pause.menu_requested.connect(func() -> void: Game.go(Game.SCENE_MENU))
	match Game.last_result:
		"win": %Banner.text = win_text
		"lose": %Banner.text = lose_text
		_: %Banner.text = welcome_text
	Game.last_result = ""
	banner_t = 6.0
	_close()

func _collect(n: Node) -> void:
	for c in n.get_children():
		if c.has_method("is_station"):
			stations.append(c)
		_collect(c)

func _any_open() -> bool:
	return shop.visible or dialog.visible or departure.visible or pause.visible

func _process(d: float) -> void:
	banner_t = maxf(0.0, banner_t - d)
	%Banner.modulate.a = clampf(banner_t, 0.0, 1.0)
	%Gold.text = "Золото: %d" % int(Game.sv["gold"])
	if not _any_open():
		near = _find_near()
	%Prompt.visible = near != null and not _any_open()
	if near != null:
		%Prompt.text = near.prompt()

func _find_near() -> Node:
	var best: Node = null
	var bs := -99.0
	var pp := player.global_position
	var look: Vector3 = player.look_dir()
	for s: Node in stations:
		var d: Vector3 = (s as Node3D).global_position - pp
		d.y = 0.0
		var dist := d.length()
		if dist > interact_distance:
			continue
		var dt := look.dot(d.normalized()) if dist > 0.01 else 1.0
		if dt < 0.5 and dist > 1.3:
			continue
		var sc := dt - dist * 0.2
		if sc > bs:
			bs = sc
			best = s
	return best

func _open(s: Node) -> void:
	match String(s.kind):
		"exit": departure.open()
		"talk": dialog.open(s)
		_: shop.open(s)
	_ui_mode(true)

func _ui_mode(on: bool) -> void:
	player.enabled = not on
	%Crosshair.visible = not on
	%Hint.visible = not on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED

func _close() -> void:
	shop.hide()
	dialog.hide()
	departure.hide()
	pause.hide()
	_ui_mode(false)

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		if ev is InputEventMouseButton and ev.pressed and not _any_open():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	var k := int((ev as InputEventKey).physical_keycode)
	if not _any_open():
		if k == KEY_E and near != null:
			_open(near)
		elif k == KEY_ESCAPE:
			pause.open("Таверна «Последний огонёк»")
			_ui_mode(true)
	elif k == KEY_ESCAPE:
		if pause.visible and pause.is_sub_open():
			pause.back()
		else:
			_close()
	elif k == KEY_E and not departure.visible:
		_close()
