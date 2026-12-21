extends Control
## Окно «Новый мир» (scenes/ui/new_world_panel.tscn): название, сид, размер, враги, острова, горы, герой.
## Значения по умолчанию — из config/world.tres. Внешний вид — в сцене, узлы ищутся по %Имени.

signal closed

const SIZES := [[192, "Маленький (384 м)"], [256, "Средний (512 м)"], [320, "Большой (640 м)"], [384, "Огромный (768 м)"]]

func _ready() -> void:
	%Back.pressed.connect(func() -> void: closed.emit())
	%Create.pressed.connect(_create)
	%RandomSeed.pressed.connect(func() -> void: %Seed.text = str(randi() % 999999 + 1))
	%Mobs.value_changed.connect(func(v: float) -> void: %MobsValue.text = "×%.1f" % v)
	visibility_changed.connect(_sync)
	_sync()

func _sync() -> void:
	if not visible:
		return
	var wd := load("res://config/world.tres") as WorldDef
	%Name.text = "Мир %d" % (Game.list_worlds().size() + 1)
	%Seed.text = ""
	%Size.clear()
	var best := 0
	for i in SIZES.size():
		%Size.add_item(String(SIZES[i][1]), int(SIZES[i][0]))
		if wd != null and absi(int(SIZES[i][0]) - wd.size_cells) < absi(int(SIZES[best][0]) - wd.size_cells):
			best = i
	%Size.select(best)
	if wd != null:
		%Mobs.value = wd.mob_density
		%Islands.value = wd.sky_islands
		%Mountains.button_pressed = wd.mountains
		%Cliffs.button_pressed = wd.cliffs
	%MobsValue.text = "×%.1f" % %Mobs.value
	%Class.clear()
	for c: Dictionary in Game.classes:
		%Class.add_item(String(c["name"]))
	if %Class.item_count > 0:
		%Class.select(0)
	%Name.grab_focus.call_deferred()

# сид: число — как есть; слово — его хеш (как в Minecraft); пусто — случайный
func _seed() -> int:
	var t: String = %Seed.text.strip_edges()
	if t == "":
		return 0
	if t.is_valid_int():
		return absi(t.to_int()) % 2147483647 if t.to_int() != 0 else 1
	return absi(hash(t)) % 2147483647 + 1

func _create() -> void:
	var opts := {"seed": _seed(), "size": %Size.get_selected_id(), "mob_density": %Mobs.value,
		"sky_islands": int(%Islands.value), "mountains": %Mountains.button_pressed, "cliffs": %Cliffs.button_pressed}
	Game.new_world(%Name.text, opts, maxi(0, %Class.selected))
