extends Node
# ГЛОБАЛЬНОЕ СОСТОЯНИЕ ИГРЫ (автозагрузка «Game», доступна из любой сцены как Game.что-то).
# Хранит сохранение (золото, улучшения, пройденные локации, настройки), выбор для следующего похода
# и все настройки игры из res://config/game_config.tres (правятся в инспекторе).

const SAVE := "user://glubiny2.save"
const CONFIG := "res://config/game_config.tres"
const SCENE_MENU := "res://scenes/main_menu.tscn"
const SCENE_TAVERN := "res://scenes/tavern.tscn"   # старая таверна (сейчас не используется)
const SCENE_HUB := "res://scenes/mascot.tscn"      # куда попадаешь между забегами: разговор с ней
const SCENE_DUNGEON := "res://scenes/dungeon.tscn"
const SCENE_EDITOR := "res://scenes/level_editor.tscn"

var cfg: GameConfig
var world: WorldDef              # надмир: res://config/world.tres
var sv: Dictionary = {}
# выбор для следующего забега (заполняет окно отправления в таверне, редактор уровней или сцена уровня)
var run_loc: Dictionary = {}
var run_cls := 0
var test_room := ""   # F6 на комнате-заготовке: этаж начинается с неё
# чем кончился последний забег: "win", "lose" или ""
var last_result := ""

# таблицы, собранные из конфига (их читает подземелье)
var classes: Array = []          # [{id, name, desc, icon, def}]
var biomes: Dictionary = {}      # id -> словарь биома
var enemy_defs: Dictionary = {}  # id -> EnemyDef
var perk_defs: Dictionary = {}   # id -> PerkDef

func _ready() -> void:
	reload_config()
	load_game()
	apply_settings()

func reload_config() -> void:
	world = load("res://config/world.tres") as WorldDef if ResourceLoader.exists("res://config/world.tres") else null
	cfg = load(CONFIG) as GameConfig
	if cfg == null:
		push_error("Не найден " + CONFIG)
		cfg = GameConfig.new()
	classes.clear()
	for c: HeroClassDef in cfg.classes:
		if c != null:
			classes.append({"id": c.id, "name": c.title, "desc": c.description, "icon": c.icon_sprite, "def": c})
	biomes.clear()
	for b: BiomeDef in cfg.biomes:
		if b != null:
			biomes[b.id] = b.to_dict()
	enemy_defs.clear()
	for e: EnemyDef in cfg.enemies:
		if e != null:
			enemy_defs[e.id] = e
	# любой .tres из config/enemies подхватывается сам — в список game_config добавлять не обязательно
	for path in _list_res("res://config/enemies"):
		var r := load(path)
		if r is EnemyDef and not enemy_defs.has((r as EnemyDef).id):
			enemy_defs[(r as EnemyDef).id] = r
	# «Где встречается»: враг сам добавляется в список врагов своих биомов
	for e2: EnemyDef in enemy_defs.values():
		for bid in e2.appears_in:
			if biomes.has(bid):
				var mobs: Array = biomes[bid]["mobs"]
				for k in range(e2.appear_weight):
					mobs.append(e2.id)
	perk_defs.clear()
	for p: PerkDef in cfg.perks:
		if p != null:
			perk_defs[p.id] = p

# все ресурсы папки (в собранной игре у файлов бывает суффикс .remap)
func _list_res(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		var n := f.trim_suffix(".remap")
		if n.ends_with(".tres") or n.ends_with(".tscn"):
			out.append(dir.path_join(n))
	out.sort()
	return out

func biome(id: String) -> Dictionary:
	if biomes.has(id):
		return biomes[id]
	return biomes.values()[0] if not biomes.is_empty() else BiomeDef.new().to_dict()

func locations() -> Array[LocationDef]:
	var out: Array[LocationDef] = []
	for l: LocationDef in cfg.locations:
		if l != null:
			out.append(l)
	return out

func is_open(l: LocationDef) -> bool:
	if l.requires.is_empty():
		return true
	for r in l.requires:
		if is_cleared(r):
			return true
	return false

func default_save() -> Dictionary:
	return {"gold": cfg.start_gold if cfg else 40, "perks": {}, "best": 0, "runs": 0, "wins": 0, "kills": 0, "sens": 1.0, "fov": 78.0,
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

func owned_perks() -> Array[PerkDef]:
	var out: Array[PerkDef] = []
	if not cfg.perks_enabled:
		return out   # улучшения временно выключены (game_config → perks_enabled)
	for id: String in (sv["perks"] as Dictionary).keys():
		if perk_defs.has(id):
			out.append(perk_defs[id])
	return out

# купить постоянное улучшение; возвращает текст для игрока
func buy_perk(p: PerkDef) -> String:
	if p == null:
		return ""
	if not perk_defs.has(p.id):
		perk_defs[p.id] = p
	if has_perk(p.id):
		return "Уже куплено: %s." % p.title
	if int(sv["gold"]) < p.price:
		return "Не хватает золота: нужно %d." % p.price
	sv["gold"] = int(sv["gold"]) - p.price
	(sv["perks"] as Dictionary)[p.id] = true
	save_game()
	return "Куплено: %s — %s." % [p.title, p.description]

func start_run(loc: Dictionary, cls: int, room := "") -> void:
	test_room = room   # F6 на комнате-заготовке: этаж начинается с неё
	run_loc = loc.duplicate(true)
	run_cls = cls
	go(SCENE_DUNGEON)

## надмир (config/world.tres): деревня, таверна, входы в пещеры; герой класса cls — постоянный
func start_world(cls: int) -> void:
	var first := String(biomes.keys()[0]) if not biomes.is_empty() else "crypt"
	start_run({"id": "surface", "name": "Надмир", "surface": true, "biome": first, "floors": 1, "tier": 0, "levels": []}, cls)

func world_enabled() -> bool:
	return world != null and world.enabled

func go(scene: String) -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(scene)
