extends Control
## МЕНЮ ПАУЗЫ (scenes/ui/pause_menu.tscn) — общее для таверны и подземелья.

signal resumed
signal inventory_requested
signal leave_requested      ## «Сдаться / в таверну»
signal menu_requested       ## «Главное меню»
signal save_requested       ## «Сохранить»

@export var show_inventory := true
@export var leave_text := "Сдаться (вернуться в таверну)"

func _ready() -> void:
	%Resume.pressed.connect(func() -> void: resumed.emit())
	%Save.pressed.connect(func() -> void: save_requested.emit())
	%Inventory.pressed.connect(func() -> void: inventory_requested.emit())
	%Help.pressed.connect(func() -> void: _sub(%HelpPanel))
	%Settings.pressed.connect(func() -> void:
		_sub(%SettingsPanel)
		_backdrop(false))   # игра видна сбоку: сразу понятно, что меняется
	%Leave.pressed.connect(func() -> void: leave_requested.emit())
	%MainMenu.pressed.connect(func() -> void: menu_requested.emit())
	%HelpPanel.closed.connect(_main)
	%SettingsPanel.closed.connect(_main)
	visibility_changed.connect(func() -> void:
		if visible:
			_main())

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
	return %HelpPanel.visible or %SettingsPanel.visible

func back() -> void:
	if is_sub_open():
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
	%HelpPanel.hide()
	%SettingsPanel.hide()
	%Box.show()
	%Inventory.visible = show_inventory
	%Leave.text = leave_text
	_focus.call_deferred(%Resume)

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
