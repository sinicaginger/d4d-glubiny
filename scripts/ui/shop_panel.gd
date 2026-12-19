extends Control
## ОКНО ТОРГОВЦА В ТАВЕРНЕ (scenes/ui/shop_panel.tscn). Строки товаров — сцена item_scene.

signal closed

@export var item_scene: PackedScene = preload("res://scenes/ui/shop_item.tscn")

var station: Node

func _ready() -> void:
	%Close.pressed.connect(close)

func open(st: Node) -> void:
	station = st
	%Title.text = st.display_name()
	%Greeting.text = st.greeting
	%Portrait.texture = st.portrait
	%Portrait.visible = st.portrait != null
	%Message.text = ""
	_fill()
	show()
	_focus.call_deferred(%Close)

func _fill() -> void:
	for c in %Items.get_children():
		c.queue_free()
	for p: PerkDef in station.perks:
		if p == null:
			continue
		var row := item_scene.instantiate()
		%Items.add_child(row)
		row.setup(p)
		row.buy_pressed.connect(_buy)
	%Gold.text = "Золото: %d" % int(Game.sv["gold"])

func _buy(p: PerkDef) -> void:
	%Message.text = Game.buy_perk(p)
	_fill()

func close() -> void:
	hide()
	closed.emit()

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
