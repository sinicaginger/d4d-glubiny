extends Control
## ОКНО «В ПУТЬ» (scenes/ui/departure_panel.tscn): появляется у двери таверны.
## Выбираешь класс героя и куда идти. Список мест — locations в res://config/game_config.tres.

signal closed

var cls := 0
var loc_list: Array[LocationDef] = []
var loc_sel := 0

func _ready() -> void:
	%Go.pressed.connect(_go)
	%Cancel.pressed.connect(close)

func open() -> void:
	cls = clampi(Game.run_cls, 0, maxi(0, Game.classes.size() - 1))
	for c in %Classes.get_children():
		c.queue_free()
	for i in Game.classes.size():
		var b := Button.new()
		b.toggle_mode = true
		b.text = String(Game.classes[i]["name"])
		var d: HeroClassDef = Game.classes[i]["def"]
		if d.portrait != null:
			b.icon = d.portrait
			b.expand_icon = true
		b.custom_minimum_size = Vector2(150, 48)
		b.pressed.connect(_pick_cls.bind(i))
		%Classes.add_child(b)
	for c in %Locations.get_children():
		c.queue_free()
	loc_list.clear()
	loc_sel = -1
	for l in Game.locations():
		var b := Button.new()
		b.toggle_mode = true
		var open_ := Game.is_open(l)
		b.text = ("✓ " if Game.is_cleared(l.id) else "") + l.title + ("" if open_ else "  (закрыто)")
		b.disabled = not open_
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_pick_loc.bind(loc_list.size()))
		%Locations.add_child(b)
		if open_ and loc_sel < 0 and not Game.is_cleared(l.id):
			loc_sel = loc_list.size()
		loc_list.append(l)
	if loc_sel < 0:
		loc_sel = 0
	_refresh()
	show()
	_focus.call_deferred(%Go)

func _pick_cls(i: int) -> void:
	cls = i
	_refresh()

func _pick_loc(i: int) -> void:
	loc_sel = i
	_refresh()

func _refresh() -> void:
	var i := 0
	for b: Button in %Classes.get_children():
		b.set_pressed_no_signal(i == cls)
		i += 1
	i = 0
	for b: Button in %Locations.get_children():
		b.set_pressed_no_signal(i == loc_sel)
		i += 1
	var t := ""
	if cls < Game.classes.size():
		t += "%s — %s\n\n" % [Game.classes[cls]["name"], Game.classes[cls]["desc"]]
	if loc_sel < loc_list.size():
		var l := loc_list[loc_sel]
		var fl := l.levels.size() if not l.levels.is_empty() else l.floors
		t += "%s · этажей: %d · сложность %d\n%s" % [l.title, fl, l.tier + 1, l.description]
	%Info.text = t
	%Go.disabled = loc_sel >= loc_list.size() or not Game.is_open(loc_list[loc_sel])

func _go() -> void:
	if loc_sel < loc_list.size():
		Game.start_run(loc_list[loc_sel].to_dict(), cls)

func close() -> void:
	hide()
	closed.emit()

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
