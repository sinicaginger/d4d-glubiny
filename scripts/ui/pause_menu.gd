extends Control
## МЕНЮ ПАУЗЫ (scenes/ui/pause_menu.tscn) — общее для таверны и подземелья.

signal resumed
signal inventory_requested
signal leave_requested      ## «Сдаться / в таверну»
signal menu_requested       ## «Главное меню»

@export var show_inventory := true
@export var leave_text := "Сдаться (вернуться в таверну)"

func _ready() -> void:
	%Resume.pressed.connect(func() -> void: resumed.emit())
	%Inventory.pressed.connect(func() -> void: inventory_requested.emit())
	%Help.pressed.connect(func() -> void: _sub(%HelpPanel))
	%Settings.pressed.connect(func() -> void: _sub(%SettingsPanel))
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
	show()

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

func _main() -> void:
	%HelpPanel.hide()
	%SettingsPanel.hide()
	%Box.show()
	%Inventory.visible = show_inventory
	%Leave.text = leave_text
	_focus.call_deferred(%Resume)

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
