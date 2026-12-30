extends Control
## Окно «Новый мир» в меню (scenes/ui/new_world_panel.tscn): название и сид. Всё остальное — как настроил автор игры:
## config/world.tres и файлы биомов, их пишет пульт (P → «Мир» → «Записать»).

signal closed
signal made(slot: String)   ## мир создан — дальше выбор героя

func _ready() -> void:
	%Back.pressed.connect(func() -> void: closed.emit())
	%RandomSeed.pressed.connect(func() -> void: %Seed.text = str(WorldMaker.seed_of("")))
	%Create.pressed.connect(_create)
	for e: LineEdit in [%Name, %Seed]:
		e.text_submitted.connect(func(_t: String) -> void: _create())
	visibility_changed.connect(_shown)
	_shown()

func _shown() -> void:
	if is_visible_in_tree():
		%Name.text = "Мир %d" % (Game.list_worlds().size() + 1)
		%Seed.text = ""
		%Create.grab_focus.call_deferred()

func _create() -> void:
	made.emit(Game.new_world(%Name.text, WorldMaker.opts_of(WorldMaker.defaults(), WorldMaker.seed_of(%Seed.text))))
