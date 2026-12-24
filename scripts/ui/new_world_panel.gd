extends Control
## Окно «Новый мир» (scenes/ui/new_world_panel.tscn): название, сид, размер, враги, острова, горы.
## Героя выбирают после (окно «Герои»): герои отдельно от миров.
## Значения по умолчанию — из config/world.tres. Внешний вид — в сцене, узлы ищутся по %Имени.

signal closed
signal made(slot: String)   ## мир создан — дальше выбор героя

const SIZES := [[192, "Маленький (384 м)"], [256, "Средний (512 м)"], [320, "Большой (640 м)"], [512, "Очень большой (1 км)"], [768, "Огромный (1,5 км)"], [1024, "Гигантский (2 км)"]]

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
	# через get(): если редактор ещё не перечитал WorldDef, скрипт всё равно грузится
	var wd: Resource = load("res://config/world.tres")
	%Name.text = "Мир %d" % (Game.list_worlds().size() + 1)
	%Seed.text = ""
	%Size.clear()
	var best := 0
	for i in SIZES.size():
		%Size.add_item(String(SIZES[i][1]), int(SIZES[i][0]))
		var sc := int(wd.get("size_cells")) if wd != null and wd.get("size_cells") != null else 192
		if absi(int(SIZES[i][0]) - sc) < absi(int(SIZES[best][0]) - sc):
			best = i
	%Size.select(best)
	if wd != null:
		if wd.get("mob_density") != null: %Mobs.value = float(wd.get("mob_density"))
		if wd.get("sky_islands") != null: %Islands.value = int(wd.get("sky_islands"))
		if wd.get("mountains") != null: %Mountains.button_pressed = bool(wd.get("mountains"))
		if wd.get("cliffs") != null: %Cliffs.button_pressed = bool(wd.get("cliffs"))
	%MobsValue.text = "×%.1f" % %Mobs.value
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
	made.emit(Game.new_world(%Name.text, opts))
