extends Control
## МЕНЮ ПАУЗЫ (scenes/ui/pause_menu.tscn) — общее для таверны и подземелья.

signal resumed
signal inventory_requested
signal leave_requested      ## «Сдаться / в таверну»
signal menu_requested       ## «Главное меню»
signal save_requested       ## «Сохранить»

const AirWindow := preload("res://scripts/ui/air_window.gd")

@export var show_inventory := true
@export var leave_text := "Сдаться (вернуться в таверну)"

func _ready() -> void:
	%Resume.pressed.connect(func() -> void: resumed.emit())
	%Save.pressed.connect(func() -> void: save_requested.emit())
	%Inventory.pressed.connect(func() -> void: inventory_requested.emit())
	%Settings.pressed.connect(func() -> void:
		_sub(%SettingsPanel)
		_backdrop(false))   # игра видна сбоку: сразу понятно, что меняется
	%Leave.pressed.connect(func() -> void: leave_requested.emit())
	%MainMenu.pressed.connect(func() -> void: menu_requested.emit())
	%SettingsPanel.closed.connect(_main)
	visibility_changed.connect(func() -> void:
		if visible:
			_main())
	AirWindow.make(%Box, "", [$Center/Box/VBox/Header as Control])
	UiLook.title_line(%Title, "win")
	UiLook.me.changed.connect(_air)
	_air()

# в «Воздухе» название и кнопки стоят там же и так же тесно, как в главном меню
func _air() -> void:
	var d := UiLook.def()
	var on := UiLook.mode("win") == UiLook.AIR
	var t := %Title as Label
	t.add_theme_font_size_override("font_size", 147 if on else 94)
	t.anchor_top = 0.36 if on else 0.0
	t.anchor_bottom = t.anchor_top
	t.offset_top = -89.0 if on else 36.0
	t.offset_bottom = 89.0 if on else 182.0
	var c := $Center as Control
	c.anchor_top = 0.28 if on else 0.0
	if on:
		t.offset_top += d.pause_title.y
		t.offset_bottom += d.pause_title.y
	t.offset_left = float(d.pause_title.x) if on else 0.0
	t.offset_right = t.offset_left
	c.offset_left = float(d.pause_move.x) if on else 0.0
	c.offset_right = c.offset_left
	c.offset_top = float(d.pause_move.y) if on else 0.0
	c.offset_bottom = c.offset_top
	if on:   # прямо на мире полупрозрачные буквы не читаются
		%Info.add_theme_color_override("font_color", Color.WHITE)
	else:
		%Info.remove_theme_color_override("font_color")
	var box := $Center/Box/VBox as VBoxContainer
	box.add_theme_constant_override("separation", d.menu_gap if on else 10)
	for b in box.get_children():
		if b is Button:
			if not b.has_meta("row"):
				b.set_meta("row", (b as Button).custom_minimum_size.y)
			FlatButton.put(b as Button, "win", on, d.menu_font)
			(b as Button).custom_minimum_size.y = float(d.menu_row) if on else float(b.get_meta("row"))

## info — строка под заголовком (класс, локация, этаж)
func open(info := "") -> void:
	%Info.text = info
	%Save.text = "Сохранить"
	show()

# в походе на паузе стоит всё дерево сцены, поэтому Esc окно ловит само (в таверне — tavern.gd)
func _unhandled_input(ev: InputEvent) -> void:
	if visible and get_tree().paused and ev is InputEventKey and ev.pressed and not ev.echo and (ev as InputEventKey).physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		back()

## что вышло у «Сохранить»: пишется на самой кнопке, пока пауза открыта
func saved(text: String) -> void:
	%Save.text = text

## показывать ли «Сохранить» (в таверне и подземельях вне мира её нет)
func can_save(on: bool) -> void:
	%Save.visible = on

func is_sub_open() -> bool:
	return %SettingsPanel.visible

func back() -> void:
	if is_sub_open():
		if not %SettingsPanel.back():   # открыты «Создатели» — сначала назад в настройки
			_main()
	else:
		resumed.emit()

func _sub(p: Control) -> void:
	%Box.hide()
	p.show()

# затемнение и название игры
func _backdrop(on: bool) -> void:
	for n: String in ["Dim", "Title"]:
		var c := get_node_or_null(n) as Control
		if c != null:
			c.visible = on

func _main() -> void:
	_backdrop(true)
	%SettingsPanel.hide()
	%Box.show()
	%Inventory.visible = show_inventory
	%Leave.text = leave_text
	_focus.call_deferred(%Resume)

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
