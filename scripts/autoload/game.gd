extends Node
# ГЛОБАЛЬНОЕ СОСТОЯНИЕ ИГРЫ (автозагрузка «Game», доступна из любой сцены).
# Хранит сохранение (золото, улучшения, пройденные локации, настройки),
# выбор на карте мира (локация и класс героя) и пути к сценам.

const GameData = preload("res://scripts/data/game_data.gd")

const SAVE := "user://glubiny2.save"
const SCENE_MENU := "res://scenes/main_menu.tscn"
const SCENE_TAVERN := "res://scenes/tavern.tscn"
const SCENE_MAP := "res://scenes/world_map.tscn"
const SCENE_DUNGEON := "res://scenes/dungeon.tscn"
const SCENE_EDITOR := "res://scenes/level_editor.tscn"

var sv: Dictionary = {}
# выбор для следующего забега (заполняет карта мира или редактор уровней)
var run_loc: Dictionary = {}
var run_cls := 0
# где стоит герой на карте мира (id локации)
var map_at := ""
# чем кончился последний забег: "win", "lose" или ""
var last_result := ""

func _ready() -> void:
	load_game()
	apply_settings()

func default_save() -> Dictionary:
	return {"gold": 40, "perks": {}, "best": 0, "runs": 0, "wins": 0, "kills": 0, "sens": 1.0, "fov": 78.0,
		"full": false, "seen": {}, "cleared": {}}

func load_game() -> void:
	sv = default_save()
	if FileAccess.file_exists(SAVE):
		var f := FileAccess.open(SAVE, FileAccess.READ)
		if f:
			var d: Variant = f.get_var()
			if d is Dictionary:
				for k in (d as Dictionary).keys():
					sv[k] = (d as Dictionary)[k]
	if not (sv.get("cleared") is Dictionary):
		sv["cleared"] = {}

func save_game() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_var(sv)

func reset_progress() -> void:
	var keep := {"sens": sv.get("sens", 1.0), "fov": sv.get("fov", 78.0), "full": sv.get("full", false)}
	sv = default_save()
	sv.merge(keep, true)
	save_game()

func apply_settings() -> void:
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(sv.get("full", false)) else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want and not (want == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
			DisplayServer.window_set_mode(want)

func is_cleared(loc_id: String) -> bool:
	return (sv["cleared"] as Dictionary).has(loc_id)

func mark_cleared(loc_id: String) -> void:
	if loc_id != "":
		(sv["cleared"] as Dictionary)[loc_id] = true
		save_game()

func has_perk(id: String) -> bool:
	return (sv["perks"] as Dictionary).has(id)

# купить постоянное улучшение; возвращает текст для игрока
func buy_perk(id: String) -> String:
	var p: Array = GameData.PERKS[id]
	if has_perk(id):
		return "Уже куплено: %s." % p[0]
	if int(sv["gold"]) < int(p[2]):
		return "Не хватает золота: нужно %d." % int(p[2])
	sv["gold"] = int(sv["gold"]) - int(p[2])
	(sv["perks"] as Dictionary)[id] = true
	save_game()
	return "Куплено: %s — %s." % [p[0], p[1]]

func start_run(loc: Dictionary, cls: int) -> void:
	run_loc = loc.duplicate(true)
	run_cls = cls
	go(SCENE_DUNGEON)

func go(scene: String) -> void:
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(scene)
