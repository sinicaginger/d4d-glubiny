extends Control
## Окно «Герои» (scenes/ui/heroes_panel.tscn): герои живут отдельно от миров, как в Cube World.
## Открыто для мира (slot) — нажми героя, и он войдёт в этот мир; «Новый герой» — создать прямо в этом мире.
## Открыто из меню без мира — список героев: удалить или создать нового (на фоне, потом обратно в меню).
## Строки создаются кодом, стиль — из темы.

signal closed

var slot := ""      # мир, в который входим ("" — просто список героев)
var world_name := ""
var _del := ""

func _ready() -> void:
	%Back.pressed.connect(func() -> void: closed.emit())
	%New.pressed.connect(func() -> void:
		if slot != "":
			Game.enter_world(slot, "")
		else:
			Game.create_hero_only())
	%Confirm.confirmed.connect(func() -> void:
		Game.hero_delete(_del)
		_sync())
	visibility_changed.connect(_sync)
	_sync()

## open_for("") — просто список; open_for(slot, имя) — выбрать героя для мира
func open_for(s: String, nm := "") -> void:
	slot = s
	world_name = nm
	show()
	_sync()

func _sync() -> void:
	if not visible:
		return
	(get_node("Center/Panel/VBox/Header") as Label).text = "ГЕРОИ" if slot == "" else "КЕМ ИГРАТЬ — %s" % world_name.to_upper()
	for c in %List.get_children():
		c.queue_free()
	var hs := Game.list_heroes()
	%Empty.visible = hs.is_empty()
	for h: Dictionary in hs:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var nm := String(h["name"]) if String(h["name"]) != "" else "Безымянный"
		var cn := "   ·   " + Game.class_name_of(String(h["cls"])) if Game.classes_on() else ""
		b.text = "%s%s%s" % [nm, cn, "   ·   ур. %d" % int(h["level"]) if Game.levels_on() else ""]
		var hid := String(h["id"])
		if slot != "":
			b.pressed.connect(func() -> void: Game.enter_world(slot, hid))
		else:
			b.focus_mode = Control.FOCUS_NONE
		row.add_child(b)
		var d := Button.new()
		d.text = "Удалить"
		d.pressed.connect(func() -> void:
			_del = hid
			%Confirm.popup_centered())
		row.add_child(d)
		%List.add_child(row)
	if not hs.is_empty() and slot != "":
		(%List.get_child(0).get_child(0) as Control).grab_focus.call_deferred()
	else:
		%New.grab_focus.call_deferred()
