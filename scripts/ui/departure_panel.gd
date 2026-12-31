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
	%Classes.visible = Game.classes_on()
	for i in Game.classes.size():
		var b := Button.new()
		b.toggle_mode = true
		b.text = String(Game.classes[i]["name"])
		var d: HeroClassDef = Game.classes[i]["def"]
		b.icon = ClassPortraits.texture(d.id, d.portrait)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(150, 56)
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
	_show_portrait()
	if Game.classes_on() and cls < Game.classes.size():
		t += "%s — %s\n\n" % [Game.classes[cls]["name"], Game.classes[cls]["desc"]]
	if Game.world_enabled():
		# надмир: список подземелий не нужен, входы в них — на поверхности (выкл. — config/world.tres → enabled)
		%Locations.visible = false
		var hs: Dictionary = Game.sv.get("heroes", {}) if Game.sv.get("heroes") is Dictionary else {}
		var d: HeroClassDef = Game.classes[cls]["def"] if cls < Game.classes.size() else null
		var h: Dictionary = hs.get(d.id, {}) if d != null else {}
		t += ("Надмир: деревня с таверной, вокруг — входы в пещеры.\n" +
			(("Герой этого класса: уровень %d. Продолжить." % int(h.get("level", 1)) if Game.levels_on() else "Герой этого класса уже есть. Продолжить.") if not h.is_empty() else "Новый герой."))
		%Info.text = t
		%Go.disabled = false
		return
	%Locations.visible = true
	if loc_sel < loc_list.size():
		var l := loc_list[loc_sel]
		var fl := l.levels.size() if not l.levels.is_empty() else l.floors
		t += "%s · этажей: %d · сложность %d\n%s" % [l.title, fl, l.tier + 1, l.description]
	%Info.text = t
	%Go.disabled = loc_sel >= loc_list.size() or not Game.is_open(loc_list[loc_sel])

# большой портрет выбранного класса слева от описания (узел %Portrait, если есть в сцене, иначе создаётся)
func _show_portrait() -> void:
	if cls >= Game.classes.size():
		return
	var pr := get_node_or_null("%Portrait") as TextureRect
	if pr == null:
		pr = TextureRect.new()
		pr.name = "Portrait"
		pr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pr.custom_minimum_size = Vector2(144, 144)
		var body: Control = %Info.get_parent()
		body.add_child(pr)
		body.move_child(pr, %Info.get_index())
		pr.unique_name_in_owner = true
		pr.owner = self
	var d: HeroClassDef = Game.classes[cls]["def"]
	pr.texture = ClassPortraits.texture(d.id, d.portrait)

func _go() -> void:
	if Game.world_enabled():
		Game.start_world(cls)   # надмир: пещеры выбираются на месте
		return
	if loc_sel < loc_list.size():
		Game.start_run(loc_list[loc_sel].to_dict(), cls)

func close() -> void:
	hide()
	closed.emit()

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
