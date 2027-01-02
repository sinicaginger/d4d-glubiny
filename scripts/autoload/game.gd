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
	BuildPrint.warm()   # в фоне: по нему вход в мир решает, что взять с диска
	reload_config()
	load_game()
	apply_settings()
	get_tree().node_added.connect(_glass_node)
	get_tree().node_added.connect(_light_node)
	add_child(UiLook.new())   # светлый вид меню и окон (config/ui_look.tres); после _glass_node: он решает последним
	_apply_ui_font()
	_plain_checks()

# пустая галочка движка тёмная, на тёмном стекле окон её не видно: рамка посветлее, одна на все окна
func _plain_checks() -> void:
	var th := ThemeDB.get_project_theme()
	if th == null:
		return
	for it: Array in [["unchecked", 0.8], ["unchecked_disabled", 0.35]]:
		var box := Image.create(18, 18, false, Image.FORMAT_RGBA8)
		box.fill(Color(1, 1, 1, it[1]))
		box.fill_rect(Rect2i(2, 2, 14, 14), Color(0.05, 0.06, 0.1, 0.9))
		th.set_icon(it[0], "CheckBox", ImageTexture.create_from_image(box))

# game_config «Интерфейс» → ui_font = 1: вернуть прежний шрифт и размеры (тема правится только в памяти, файл не меняется)
func _apply_ui_font() -> void:
	if cfg == null or cfg.ui_font != 1:
		return
	var th := ThemeDB.get_project_theme()
	if th == null:
		return
	th.default_font = null
	th.default_font_size = 18
	for t: StringName in [&"Button", &"HeaderLabel", &"TitleLabel", &"CheckBox", &"CheckButton"]:
		th.clear_font(&"font", t)
	th.clear_font(&"bold_font", &"RichTextLabel")
	th.clear_font_size(&"font_size", &"Button")
	th.set_font_size(&"font_size", &"HeaderLabel", 30)
	th.set_font_size(&"font_size", &"TitleLabel", 72)
	th.set_font_size(&"font_size", &"SmallLabel", 15)
	th.set_constant(&"outline_size", &"Label", 3)
	th.set_constant(&"outline_size", &"HeaderLabel", 3)
	th.set_constant(&"outline_size", &"TitleLabel", 3)

# «Стекло» под каждой панелью (game_config «Интерфейс» → ui_glass): Panel/PanelContainer получают
# материал scenes/ui/glass.tres, если у узла нет своего материала и нет метки no_glass.
# Ячейки инвентаря помечены glass_slot и стеклянные только при ui_glass_slots.
const GLASS_MAT := preload("res://scenes/ui/glass.tres")

# дальние огни гаснут (game_config light_fade) — Forward+ не считает их для каждого пикселя
func _light_node(n: Node) -> void:
	if n is DirectionalLight3D:
		# тени солнца: каждая «часть» — ещё один проход всей сцены в карту теней
		if cfg != null and cfg.sun_shadow_splits > 0:
			(n as DirectionalLight3D).directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][cfg.sun_shadow_splits - 1]
		Gfx.sun(n as DirectionalLight3D)   # окно «Настройки» → тени
		return
	if not (n is OmniLight3D or n is SpotLight3D) or cfg == null or cfg.light_fade <= 0.0:
		return
	var l := n as Light3D
	if l.distance_fade_enabled:
		return
	l.distance_fade_enabled = true
	l.distance_fade_begin = cfg.light_fade
	l.distance_fade_length = cfg.light_fade * 0.25
	l.distance_fade_shadow = cfg.light_fade * 0.5

var _glass_on := true   # окно «Настройки» → размытие под окнами

## размытие под окнами на ходу: без него окна — тех же цветов, только плотнее (scenes/ui/no_blur_panel.gdshader)
func set_glass(on: bool) -> void:
	if on == _glass_on:
		return
	_glass_on = on
	for c: CanvasItem in get_tree().root.find_children("*", "CanvasItem", true, false):
		if on:
			if not c.has_meta("glass_off"):
				continue
			c.remove_meta("glass_off")
			c.material = GLASS_MAT
		elif c.material == GLASS_MAT:
			_glass_put(c)

func _glass_node(n: Node) -> void:
	if cfg == null or not cfg.ui_glass:
		return
	if n is ColorRect and cfg.get("ui_blur_backdrop") == true and (n.name in [&"Dim", &"Background"] or n.has_meta("glass")) and not n.has_meta("no_glass"):
		if (n as ColorRect).material == null:
			GLASS_MAT.set_shader_parameter("blur_amount", cfg.ui_blur)
			_glass_put(n as ColorRect)
		return
	if not (n is Panel or n is PanelContainer):
		return
	var c := n as Control
	if c.material != null or c.has_meta("no_glass"):
		return
	if c.has_meta("glass_slot") and not cfg.ui_glass_slots:
		return
	GLASS_MAT.set_shader_parameter("blur_amount", cfg.ui_blur)
	_glass_put(c)

func _glass_put(c: CanvasItem) -> void:
	if _glass_on:
		c.material = GLASS_MAT
	else:
		c.set_meta("glass_off", true)   # включат размытие — set_glass вернёт
		# ячейки и затемнение фона остаются просто полупрозрачными
		c.material = null if c is ColorRect or c.has_meta("glass_slot") else _no_blur_mat()

var _no_blur: ShaderMaterial
func _no_blur_mat() -> ShaderMaterial:
	if _no_blur == null:
		_no_blur = ShaderMaterial.new()
		_no_blur.shader = load("res://scenes/ui/no_blur_panel.gdshader")
	return _no_blur

func ui_px(sz: int) -> int:
	if cfg == null or cfg.ui_font == 1:
		return sz
	return int(round(sz * cfg.ui_font_scale))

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
	# биомы подземелий и враги — все файлы из папок; порядок биомов — cfg.biome_order, остальные следом
	var bs := {}
	for path in _list_res("res://config/biomes"):
		var b := load(path) as BiomeDef
		if b != null:
			bs[b.id] = b
	for bid: String in cfg.biome_order + bs.keys():
		if bs.has(bid) and not biomes.has(bid):
			biomes[bid] = (bs[bid] as BiomeDef).to_dict()
	enemy_defs.clear()
	for path in _list_res("res://config/enemies"):
		var e := load(path) as EnemyDef
		if e != null and not enemy_defs.has(e.id):
			enemy_defs[e.id] = e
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

## перечитать файл настроек, изменённый во время игры: все, кто держит этот ресурс, видят новые значения.
## Своё, а не CACHE_MODE_REPLACE: тот берёт только то, что записано в файле, а значения по умолчанию Godot в файл не пишет —
## поле, которое вернули к исходному, осталось бы прежним
func reread(path: String) -> Resource:
	var old := load(path)
	var fresh := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if old == null or fresh == null or old.get_script() != fresh.get_script():
		return fresh if fresh != null else old
	for p: Dictionary in fresh.get_property_list():
		var nm := String(p["name"])
		# у ресурса без скрипта (surface_env.tres — Environment) все поля свои, движка
		if int(p["usage"]) & PROPERTY_USAGE_STORAGE and (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE or fresh.get_script() == null and nm != "script" and not nm.begins_with("resource_")):
			old.set(nm, fresh.get(nm))
	return old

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
	return {"gold": cfg.start_gold if cfg else 40, "perks": {}, "best": 0, "runs": 0, "wins": 0, "kills": 0, "sens": 1.0, "vol_master": 1.0, "vol_music": 1.0, "vol_sfx": 1.0, "vol_ambient": 1.0, "fov": 78.0,
		"full": false, "lang": "ru", "rec_mode": "reel", "gfx": {}, "seen": {}, "cleared": {}}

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

var save_ok := true   ## false — последнее сохранение не записалось на диск (кнопка «Сохранить» скажет об этом)

func save_game() -> void:
	if world_slot != "":
		# в мире: всё — в файл мира, а настройки и «последний мир» — в общий файл
		DirAccess.make_dir_recursive_absolute(WORLDS_DIR)
		var wf := FileAccess.open(_world_path(world_slot), FileAccess.WRITE)
		if wf:
			wf.store_var(sv)
		else:
			save_ok = false
		var g := _read(SAVE)
		for k: String in GLOBAL_KEYS:
			if sv.has(k):
				g[k] = sv[k]
		g["last_world"] = world_slot
		var gf := FileAccess.open(SAVE, FileAccess.WRITE)
		if gf:
			gf.store_var(g)
		return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_var(sv)

# ───── МИРЫ (как в Minecraft / Cube World): у каждого свой сид, настройки и герои ─────
# Файл мира — user://worlds/<имя>.save (всё сохранение: герои, золото, открытые сундуки, карта).
# В общем файле SAVE — настройки (мышь, обзор, экран, графика) и имя последнего мира для «Продолжить».
const WORLDS_DIR := "user://worlds"
const GLOBAL_KEYS := ["vol_master", "vol_music", "vol_sfx", "vol_ambient", "sens", "fov", "full", "gfx", "lang", "rec_mode"]
var world_slot := ""          # имя файла текущего мира ("" — не в мире)
var menu_bg := false          # мир строится как фон главного меню (scripts/ui/main_menu.gd): без героя, сохранений, домов и мобов
var menu_slow := false        # …и строится по частям, пока меню уже на экране (game_config menu_instant)
var create_backdrop := false  # идёт окно создания героя в мире-фоне (char_create_fast или char_create_seed): героя не сохраняем

## сейчас строится или стоит мир-фон (меню, быстрое создание героя): маленький, одна природа — без деревень, дорог, жителей и врагов
func nature_only() -> bool:
	return menu_bg or (cfg.char_create_fast and (hero_only or create_backdrop))

func _read(path: String) -> Dictionary:
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f:
			var d: Variant = f.get_var()
			if d is Dictionary:
				return d
	return {}

func _world_path(slot: String) -> String:
	return WORLDS_DIR.path_join(slot + ".save")

func _slug(name: String) -> String:
	var out := ""
	for ch in name.strip_edges():
		out += ch if ch.is_valid_identifier() or ch.is_valid_int() or ch.unicode_at(0) > 127 else "_"
	return out if out != "" else "мир"

## список миров: [{slot, name, seed, opts, time (unix), heroes}] — новые сверху
func list_worlds() -> Array:
	var out: Array = []
	DirAccess.make_dir_recursive_absolute(WORLDS_DIR)
	for f in DirAccess.get_files_at(WORLDS_DIR):
		if not f.ends_with(".save"):
			continue
		var slot := f.get_basename()
		var d := _read(_world_path(slot))
		var w: Dictionary = d.get("world", {})
		out.append({"slot": slot, "name": String(w.get("name", slot)), "seed": int(w.get("seed", 0)), "opts": w.get("opts", {}),
			"time": FileAccess.get_modified_time(_world_path(slot)), "heroes": (d.get("heroes", {}) as Dictionary).size() if d.get("heroes") is Dictionary else 0,
			"hero": String(w.get("hero", ""))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["time"]) > int(b["time"]))
	return out

func last_world() -> String:
	var g := _read(SAVE)
	var slot := String(g.get("last_world", ""))
	return slot if slot != "" and FileAccess.file_exists(_world_path(slot)) else ""

## создать мир: opts — {seed, size, mob_density, mountains, cliffs, sky_islands}; возвращает имя файла.
## Героя в него выбирают потом (окно «Герои»): герои живут отдельно от миров, как в Cube World.
func new_world(name: String, opts: Dictionary) -> String:
	var slot := _slug(name)
	var n := 2
	while FileAccess.file_exists(_world_path(slot)):
		slot = "%s_%d" % [_slug(name), n]
		n += 1
	leave_world()
	var keep := {}
	for k: String in GLOBAL_KEYS:
		keep[k] = sv.get(k)
	sv = default_save()
	sv.merge(keep, true)
	if int(opts.get("seed", 0)) == 0:
		opts["seed"] = randi() % 999999 + 1
	if not opts.has("field"):
		opts["field"] = _roll_field(int(opts["seed"]))
	if not opts.has("crater"):
		opts["crater"] = _start_crater()
	if not opts.has("mill"):
		opts["mill"] = _start_mill()
	if not opts.has("realms"):
		opts["realms"] = _start_realms()
	if not opts.has("land"):
		opts["land"] = _start_land()
	if not opts.has("biome_start"):
		opts["biome_start"] = _biome_start((load("res://config/world.tres") as WorldDef).biomes_far)
	sv["world"] = {"name": name.strip_edges() if name.strip_edges() != "" else slot, "seed": int(opts["seed"]), "opts": opts}
	world_slot = slot
	save_game()
	world_slot = ""
	load_game()
	return slot

# ───── ПРОБНЫЙ МИР (P → «Мир» → «Земля») ─────
# Настоящий мир с тем же сидом и размером, но по нынешним настройкам. Гуляет в нём копия героя, поэтому свой мир и свой герой целы.
# Пробный мир всегда один: следующий заменяет прошлый.
const TRIAL_HERO := "proba"

func trial() -> bool:
	return world_slot != "" and ((sv.get("world", {}) as Dictionary).get("opts", {}) as Dictionary).has("trial")

func trial_start(land := {}, edits := {}) -> void:
	var w: Dictionary = sv.get("world", {})
	var o: Dictionary = w.get("opts", {})
	var from: Array = o["trial"] if trial() else [world_slot, hero_id]
	var opts := {"seed": int(w.get("seed", 1)), "size": int(o.get("size", 320)), "trial": from}
	if not land.is_empty():
		opts.merge(land, true)
	for it: Dictionary in list_worlds():
		if (it["opts"] as Dictionary).has("trial"):
			delete_world(it["slot"])
	var h := hero_get(String(from[1])).duplicate(true)
	h["name"] = "Проба"
	hero_put(TRIAL_HERO, h)
	_lend_next = edits           # уходя из прежнего мира, игра возвращает одолженное, поэтому новое — уже на входе
	enter_world(new_world("Проба", opts), TRIAL_HERO)

## перестроить текущий мир по другому рельефу: только по просьбе человека. Рядом остаётся копия мира «прежний».
## Сид и размер прежние; места, которые мир запомнил на старой земле, ищутся заново
func world_remake(opts: Dictionary) -> void:
	if world_slot == "" or trial():
		return
	save_game()
	var old := _read(_world_path(world_slot))
	var n := 1
	while FileAccess.file_exists(_world_path("%s_old%d" % [world_slot, n])):
		n += 1
	old["world"]["name"] = "%s (прежний)" % String(old["world"].get("name", world_slot))
	var f := FileAccess.open(_world_path("%s_old%d" % [world_slot, n]), FileAccess.WRITE)
	if f == null:
		return   # без копии чужую землю не трогаем
	f.store_var(old)
	f.close()
	var o: Dictionary = sv["world"].get("opts", {})
	for k: String in ["mountains", "cliffs", "field", "crater", "biome_start", "land"]:
		o[k] = opts[k]
	o["realms"] = _start_realms()
	sv["world"]["opts"] = o
	for k: String in ["realms", "castles", "sand_city", "snow_crown", "ice_blocks", "ice_gone", "giant", "keep_near", "ridge", "wonders", "ways", "felled", "mushrooms", "coal_mines", "veins", "mob_camps", "high_birds"]:
		sv.erase(k)
	# где стояли герой, машина и птица — место на прежней земле: теперь там может быть озеро или скала. Все встают в начало
	if sv.get("heroes") is Dictionary:
		for h: Variant in (sv["heroes"] as Dictionary).values():
			if h is Dictionary:
				for k: String in ["at", "at_size", "veh_at", "bird_at"]:
					h.erase(k)
	save_game()
	WorldCache.forget(world_slot)
	enter_world(world_slot, hero_id)

# «Попробовать» в пульте: несохранённые правки действуют в пробном мире, а в файлы не попадают
var _lend_next := {}
var _lent_res: Array[Resource] = []
var lent := {}                   # файл → {поле: каким было}
var lab_tried := ""              # с какими правками построен пробный мир
var lab_keep := {}               # несохранённое в пульте: переживает переход из мира в мир (lab_world.gd)

var lab_unsaved: Array = []      # то же для ползунков боя и героя: [[путь, поле], …] (lab_panel.gd)
var lab_again := ""              # перестраивают фон меню из пульта: открыть пульт на этой странице снова
var lab_late := {}               # сохранено из меню или из создания героя, а мир за окном стоит по-старому: взять перед следующим миром

func lab_take() -> void:
	for path: String in lab_late:
		if ResourceLoader.exists(path) and ResourceLoader.has_cached(path):
			reread(path)
	lab_late = {}

func lend(edits: Dictionary) -> void:
	take_back()
	for path: String in edits:
		var r := load(path) as Resource
		if r == null:
			continue
		lent[path] = {}
		_lent_res.append(r)      # пока на файл никто не смотрит, Godot забыл бы его вместе с правкой
		for nm: String in edits[path]:
			var at: Resource = r.get(nm.get_slice("/", 0)) if nm.contains("/") else r     # «night/sky» — поле вложенного ресурса
			if at == null:
				continue
			var key := nm.get_slice("/", 1) if nm.contains("/") else nm
			var old: Variant = at.get(key)
			lent[path][nm] = old
			var x: Variant = edits[path][nm]
			if old is Array and x is Array:      # список с типом принимает только такой же
				var a: Array = (old as Array).duplicate()
				a.assign(x)
				x = a
			at.set(key, x)

func take_back() -> void:
	for path: String in lent:
		var r := load(path) as Resource
		for nm: String in lent[path]:
			var at: Resource = r.get(nm.get_slice("/", 0)) if nm.contains("/") else r
			at.set(nm.get_slice("/", 1) if nm.contains("/") else nm, lent[path][nm])
	lent = {}
	_lent_res.clear()

func trial_end() -> void:
	var from: Array = sv["world"]["opts"]["trial"]
	if not FileAccess.file_exists(_world_path(String(from[0]))):
		return
	leave_world()
	enter_world(String(from[0]), String(from[1]))

# какие биомы держать подальше от начала игры: id → м (from_start биома). Записывается в мир навсегда
func _biome_start(far := true) -> Dictionary:
	var out := {}
	if not far:
		return out
	for p: String in _list_res("res://config/surface_biomes"):
		var b := load(p) as SurfaceBiomeDef
		if b != null and b.from_start > 0.0:
			out[b.id] = b.from_start
	return out

# Как лежит земля: эти поля world.tres записываются в мир, когда он создаётся, и дальше берутся из него.
# Здесь — значения, с которыми стоят миры, созданные до этой записи (26 декабря)
const LAND := {"fable": true, "glades": 26, "glade_size": 75.0, "peaks": 14, "peak_height": 115.0, "big_hills": 11.0, "home_hills": 9.0,
	"open_land": 0.45, "cliff_amount": 0.31, "cliff_height": 3.0, "mountain_amount": 0.22, "cliff_free_radius": 44.0, "rock_passes": 5.0,
	"climate_freq": 0.006}
# Появились позже: в мирах, где этого не записано, их нет
const LAND_NEW := {"basins": false, "basin_size": 420.0, "basin_ridge": 42.0, "basin_wide": 95.0, "basin_vary": 0.6, "basin_rocks": 0.4, "basin_levels": 14.0, "round_tops": 0.0,
	"basin_biomes": [], "biome_hills": 1.0, "wild_land": false, "glade_soft": 0.28, "hill_soft": 0.0, "peaks_on": true, "big_hills_on": true, "hills_on": true, "biomes_on": [], "road_bank": 0.0, "start_biome": "",
	"big_lands": false, "land_inner": 0.35, "plateaus": false, "plateau_biomes": [], "plateau_height": 36.0, "plateau_shelf": 0.5}
# Какие биомы в мире, где это не записано: такие были отмечены до 30 декабря, когда включили пустыню, снега и Сияющее безбрежье
const BIOMES_OLD: PackedStringArray = ["beach", "meadow"]
# Тоже записываются. Здесь — как было в world.tres до 30 декабря: на этом стоят миры, где не записано
const LAND_MORE := {"height_freq": 0.03, "land_height": 8.0, "land_freq": 0.008, "detail_height": 0.5, "detail_freq": 0.05, "max_step": 1.0, "cliff_freq": 0.025, "mountain_height": 24.0,
	"mountain_freq": 0.01, "mountain_ledge": 2.0, "mountain_solid": 0.15, "open_land_freq": 0.007, "rock_passes_every": 45.0, "glade_roll": 1.6, "glade_trees": 0.15, "peak_size": 120.0,
	"peak_ledge": 10.0, "peak_home": 260.0, "peak_snow": 72.0, "big_hills_size": 170.0, "water_level": -1.25, "ocean": true, "ocean_width": 60.0, "beach_width": 40.0,
	"mountain_roads": 6, "roads": true, "highway": true}

func land_fields() -> Array:
	return LAND.keys() + LAND_NEW.keys() + LAND_MORE.keys()

func _start_land() -> Dictionary:
	var wd := load("res://config/world.tres") as WorldDef if ResourceLoader.exists("res://config/world.tres") else null
	var out := {}
	if wd != null:
		for k: String in land_fields():
			out[k] = wd.get(k)
		out["biomes_on"] = biomes_marked()
		if not wd.cliffs:
			out["basin_rocks"] = 0.0
	return out

## id биомов, отмеченных в файлах (config/surface_biomes → enabled)
func biomes_marked() -> PackedStringArray:
	var out := PackedStringArray()
	for p: String in _list_res("res://config/surface_biomes"):
		var b := load(p) as SurfaceBiomeDef
		if b != null and b.enabled:
			out.append(b.id)
	return out

## Страница «Земля» пишет рельеф в файлы. Уже созданные миры не должны от этого сдвинуться: чего в их записи нет, то записывается
## сейчас, пока файлы прежние
func freeze_worlds() -> void:
	var wd := load("res://config/world.tres") as WorldDef
	var fill := func(d: Dictionary) -> bool:
		var w: Dictionary = d.get("world", {})
		if w.is_empty():
			return false
		var o: Dictionary = w.get("opts", {})
		var land: Dictionary = o.get("land", {})
		var n := o.size() + land.size()
		for k: String in ["mountains", "cliffs"]:
			if not o.has(k):
				o[k] = wd.get(k)
		for k: String in LAND_MORE:
			if not land.has(k):
				land[k] = LAND_MORE[k]
		if not land.has("biomes_on"):
			land["biomes_on"] = _biomes_of(land)
		o["land"] = land
		w["opts"] = o
		return o.size() + land.size() != n
	for f in DirAccess.get_files_at(WORLDS_DIR):
		if f.ends_with(".save"):
			var d := _read(WORLDS_DIR.path_join(f))
			if fill.call(d):
				var out := FileAccess.open(WORLDS_DIR.path_join(f), FileAccess.WRITE)
				if out:
					out.store_var(d)
	if world_slot != "":
		fill.call(sv)

# долина или возвышение вокруг места старта (0 — обычная земля). Записывается в мир навсегда
func _start_crater() -> bool:
	var wd := load("res://config/world.tres") as WorldDef if ResourceLoader.exists("res://config/world.tres") else null
	return wd != null and wd.start_crater

# мельница с рожью и овечками у места старта. Записывается в мир навсегда
func _start_mill() -> bool:
	var d := load("res://config/mill.tres") as MillDef if ResourceLoader.exists("res://config/mill.tres") else null
	return d != null and d.enabled

# зоны со своей силой врагов и местом, которое можно зачистить (config/realms.tres). Записывается в мир навсегда
func _start_realms() -> bool:
	var d := load("res://config/realms.tres") as RealmsDef if ResourceLoader.exists("res://config/realms.tres") else null
	return d != null and d.enabled

# большое поле у старта: выпало ли оно миру с этим сидом, радиус в метрах (0 — нет). Записывается в мир навсегда
func _roll_field(sd: int) -> float:
	var wd := load("res://config/world.tres") as WorldDef if ResourceLoader.exists("res://config/world.tres") else null
	if wd == null:
		return 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("start field") + sd
	return wd.start_field_size if rng.randf() < wd.start_field else 0.0

## войти в мир героем hid (из «Продолжить» или окна «Герои»); hid "?" — тем, кем играли тут в последний раз,
## "" — новым героем (откроется создание героя: внешность, имя, класс)
func enter_world(slot: String, hid := "?") -> void:
	var d := _read(_world_path(slot))
	if d.is_empty():
		return
	lab_take()
	var keep := {}
	for k: String in GLOBAL_KEYS:
		keep[k] = sv.get(k)
	sv = default_save()
	for k in d.keys():
		sv[k] = d[k]
	sv.merge(keep, true)
	if not (sv.get("cleared") is Dictionary):
		sv["cleared"] = {}
	world_slot = slot
	hero_only = false
	var w: Dictionary = sv.get("world", {})
	if hid == "?":
		hid = String(w.get("hero", ""))
	if hid != "" and hero_get(hid).is_empty():
		hid = ""
	hero_id = hid
	if hid != "":
		w["hero"] = hid
	sv["world"] = w
	var cls := class_index(String(hero_get(hid).get("cls", ""))) if hid != "" else maxi(0, pending_cls)
	take_back()
	lend(_lend_next)
	_lend_next = {}
	world = apply_world_opts(load("res://config/world.tres") as WorldDef)
	save_game()
	# новый герой и задан сид фона (game_config char_create_seed): сначала окно создания в мире-фоне,
	# потом (_close_create) — снова сюда, уже готовым героем
	create_backdrop = false
	if cfg.char_create and (cfg.char_create_fast or cfg.char_create_seed > 0) and hid == "" and world != null:
		create_backdrop = true
		_start_create(cls)
		return
	start_world(cls)

## вернуться из мира (главное меню): сохранить мир, дальше — общий файл
func leave_world() -> void:
	if world_slot == "":
		return
	take_back()
	save_game()
	world_slot = ""
	world = load("res://config/world.tres") as WorldDef if ResourceLoader.exists("res://config/world.tres") else null
	load_game()

# ───── ГЕРОИ: отдельно от миров (user://heroes.save), любой герой входит в любой мир ─────
# У героя с собой: уровень, опыт, вещи, характеристики, умения, бестиарий, внешность, имя, класс.
# У мира про каждого героя: задания, открытые места, карта, костры, время суток, сюжет (sv.heroes[id]).
const HEROES := "user://heroes.save"
const HERO_KEYS := ["name", "cls", "look", "level", "xp", "hp", "inv", "equip", "relics", "potions", "known", "umb", "ropes_given", "glow_given", "bow_given", "parry_told", "parry_n", "throws", "throw_seen",
	"warm", "rest", "stats", "skills", "spts", "kpts", "kills", "recipes", "food", "friends", "met", "wonders", "grown", "fished", "scrapped"]
var hero_id := ""           # кем сейчас играем ("" — новый герой, ещё не создан)
var hero_only := false      # окно создания героя из меню («Герои» → «Новый герой»): мир-фон, потом обратно в меню
var pending_cls := 0

func heroes_all() -> Dictionary:
	_migrate_heroes()
	var d := _read(HEROES)
	return d.get("list", {}) if d.get("list") is Dictionary else {}

func hero_get(hid: String) -> Dictionary:
	return heroes_all().get(hid, {}) if hid != "" else {}

func hero_put(hid: String, h: Dictionary) -> void:
	var d := _read(HEROES)
	var l: Dictionary = d.get("list", {}) if d.get("list") is Dictionary else {}
	h["time"] = int(Time.get_unix_time_from_system())
	l[hid] = h
	d["list"] = l
	d["v"] = 2
	var f := FileAccess.open(HEROES, FileAccess.WRITE)
	if f:
		f.store_var(d)
	else:
		save_ok = false

func hero_delete(hid: String) -> void:
	var d := _read(HEROES)
	if d.get("list") is Dictionary:
		(d["list"] as Dictionary).erase(hid)
		var f := FileAccess.open(HEROES, FileAccess.WRITE)
		if f:
			f.store_var(d)

func new_hero_id() -> String:
	return "h%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 100000]

func class_index(cid: String) -> int:
	for i in classes.size():
		if String((classes[i]["def"] as HeroClassDef).id) == cid:
			return i
	return 0

## у героя есть уровни и опыт; нет — вместо них находки (config/hero_grow.tres, код — 12z4_hero_grow.gd)
func levels_on() -> bool:
	var d := load("res://config/hero_grow.tres") as HeroGrowDef if ResourceLoader.exists("res://config/hero_grow.tres") else null
	return d == null or not d.enabled

## классы героя в игре (game_config classes_on); выключены — все начинают одинаково, config/hero_start.tres
func classes_on() -> bool:
	return cfg.classes_on or cfg.hero_start == null

## стартовые вещи и бонусы: класса номер i или общие. Класс героя в сохранении остаётся, галочку можно вернуть
func hero_def(i: int) -> HeroClassDef:
	return classes[i]["def"] if classes_on() else cfg.hero_start

func class_name_of(cid: String) -> String:
	return String(classes[class_index(cid)]["name"]) if not classes.is_empty() else ""

## список героев для окон: [{id, name, cls, level, time}] — свежие сверху
func list_heroes() -> Array:
	var out: Array = []
	var all := heroes_all()
	for hid: String in all.keys():
		var h: Dictionary = all[hid]
		out.append({"id": hid, "name": String(h.get("name", "")), "cls": String(h.get("cls", "")), "level": int(h.get("level", 1)), "time": int(h.get("time", 0))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["time"]) > int(b["time"]))
	return out

## создать героя из меню: окно создания на мире-фоне (char_create_seed или сид из world.tres), мир не сохраняется
func create_hero_only() -> void:
	leave_world()
	hero_only = true
	hero_id = ""
	create_backdrop = false
	_start_create(maxi(0, pending_cls))

# окно создания героя на мире-фоне. Быстрое (char_create_fast): за меню уже стоит такой же мир — берём его целиком,
# без загрузки; нет его (фон меню выключен или сид другой) — строится такой же маленький
func _start_create(cls: int) -> void:
	var w := (load("res://config/world.tres") as WorldDef).duplicate() as WorldDef
	if cfg.char_create_seed > 0:
		w.world_seed = cfg.char_create_seed
	elif cfg.char_create_fast and cfg.menu_seed != 0:
		w.world_seed = cfg.menu_seed
	elif w.world_seed == 0:
		w.world_seed = 1
	var menu := get_tree().current_scene
	if cfg.char_create_fast and menu != null and menu.has_method("give_world"):
		var dg: Node = await menu.call("give_world", w.world_seed)
		if dg != null:
			_swap_scene(dg)
			menu_bg = false
			dg.call("menu_to_create")
			return
	if not lab_late.is_empty():
		var sd := w.world_seed
		lab_take()
		w = (load("res://config/world.tres") as WorldDef).duplicate() as WorldDef
		w.world_seed = sd
	world = w
	start_world(cls)

## герой создан из меню: дальше выбор мира для него (main_menu.gd, fresh_hero). Мир-фон остаётся тем же, меню открывается сразу
var kept_world: Node = null
var fresh_hero := ""       # только что созданный герой: меню сразу откроет ему выбор мира
func create_to_menu(dg: Node) -> void:
	var keep := nature_only() and cfg.menu_backdrop and cfg.menu_backdrop_kind == 0 and (cfg.menu_seed == 0 or world.world_seed == cfg.menu_seed)
	hero_only = false
	if not keep:
		go(SCENE_MENU)
		return
	menu_bg = true
	kept_world = dg
	get_tree().root.remove_child.call_deferred(dg)
	_swap_scene.call_deferred((load(SCENE_MENU) as PackedScene).instantiate())

# сменить сцену на уже готовую. Прежняя картинка тает поверх новой: первый кадр мира в другом окне видеокарта готовит дольше
func _swap_scene(to: Node) -> void:
	var tree := get_tree()
	Gfx.release()
	var img := tree.root.get_texture().get_image()
	if img != null and not img.is_empty():
		var top := CanvasLayer.new()
		top.layer = 100
		var pic := TextureRect.new()
		pic.texture = ImageTexture.create_from_image(img)
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		top.add_child(pic)
		add_child(top)
		var tw := top.create_tween()
		tw.tween_interval(0.15)
		tw.tween_property(pic, "modulate:a", 0.0, 0.35)
		tw.tween_callback(top.queue_free)
	var old := tree.current_scene
	if old != null and old.is_inside_tree():
		tree.root.remove_child(old)
	tree.root.add_child(to)
	tree.current_scene = to
	if old != null:
		old.queue_free()

# старые сохранения: герои жили внутри мира по классу (heroes[id класса]) — разносим один раз:
# герой → в общий список, его задания и карта остаются в мире под новым id
var _migrated := false
func _migrate_heroes() -> void:
	if _migrated:
		return
	_migrated = true
	var hd := _read(HEROES)
	if int(hd.get("v", 0)) >= 2:
		return
	var l: Dictionary = hd.get("list", {}) if hd.get("list") is Dictionary else {}
	DirAccess.make_dir_recursive_absolute(WORLDS_DIR)
	for fn in DirAccess.get_files_at(WORLDS_DIR):
		if not fn.ends_with(".save"):
			continue
		var path := WORLDS_DIR.path_join(fn)
		var d := _read(path)
		if not (d.get("heroes") is Dictionary):
			continue
		var hs: Dictionary = d["heroes"]
		var nhs := {}
		var w: Dictionary = d.get("world", {}) if d.get("world") is Dictionary else {}
		for cid: String in hs.keys():
			var h: Dictionary = hs[cid]
			if not h.has("level"):
				nhs[cid] = h
				continue
			var hid := "%s_%s" % [fn.get_basename(), cid]
			var g := {}
			var wh := {}
			for k: String in h.keys():
				if k in HERO_KEYS:
					g[k] = h[k]
				else:
					wh[k] = h[k]
			g["cls"] = cid
			if String(g.get("name", "")) == "":
				g["name"] = "%s (%s)" % [class_name_of(cid), String(w.get("name", fn.get_basename()))]
			g["time"] = FileAccess.get_modified_time(path)
			l[hid] = g
			nhs[hid] = wh
			if String(w.get("hero", "")) == "" and classes.size() > 0 and class_index(cid) == int(w.get("cls", 0)):
				w["hero"] = hid
		d["heroes"] = nhs
		d["world"] = w
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_var(d)
	hd["list"] = l
	hd["v"] = 2
	var hf := FileAccess.open(HEROES, FileAccess.WRITE)
	if hf:
		hf.store_var(hd)

func delete_world(slot: String) -> void:
	if slot == world_slot:
		leave_world()
	DirAccess.remove_absolute(_world_path(slot))
	WorldCache.forget(slot)

## поменять настройку текущего мира в его файле. Пишется отдельно от героя: в тестовом режиме герой не сохраняется, а мир — должен
func set_world_opt(key: String, v: Variant) -> void:
	if world_slot == "":
		return
	var w: Dictionary = sv.get("world", {})
	var o: Dictionary = w.get("opts", {})
	o[key] = v
	w["opts"] = o
	sv["world"] = w
	var d := _read(_world_path(world_slot))
	if d.is_empty():
		return
	var dw: Dictionary = d.get("world", {})
	var dop: Dictionary = dw.get("opts", {})
	dop[key] = v
	dw["opts"] = dop
	d["world"] = dw
	var f := FileAccess.open(_world_path(world_slot), FileAccess.WRITE)
	if f:
		f.store_var(d)

## настройки мира поверх config/world.tres (копия: сам файл не меняется)
func apply_world_opts(base: WorldDef) -> WorldDef:
	if base == null or world_slot == "":
		return base
	var w: Dictionary = sv.get("world", {})
	var wd := base.duplicate() as WorldDef
	opts_apply(wd, w.get("opts", {}))
	wd.world_seed = int(w.get("seed", 1))
	return wd

## настройки мира (opts из Game.new_world) поверх world.tres. Ими же пользуется превью (scripts/ui/world_maker.gd)
func opts_apply(wd: WorldDef, o: Dictionary) -> void:
	wd.world_seed = int(o.get("seed", 1))
	# мир без записанного размера создан, когда размер был один — 320; иначе новый размер в world.tres переделал бы его
	wd.size_cells = int(o.get("size", 320))
	wd.start_field_r = float(o.get("field", 0.0))   # миры, созданные до этой настройки, остаются как были
	wd.crater_now = bool(o.get("crater", false))
	wd.skyway_now = bool(o.get("skyway", true))
	wd.mill_now = bool(o.get("mill", false))
	wd.realms_now = bool(o.get("realms", false))
	wd.biome_start = o.get("biome_start", {})       # и пустыня в них лежит там же, где лежала
	land_apply(wd, o.get("land", {}))
	if o.has("mob_density"):
		wd.mob_density = float(o["mob_density"])
	if o.has("mountains"):
		wd.mountains = bool(o["mountains"])
	if o.has("cliffs"):
		wd.cliffs = bool(o["cliffs"])
	if o.has("sky_islands"):
		wd.sky_islands = int(o["sky_islands"])

# биомы мира по его записи. У миров 27–30 декабря с местами за возвышенностями свой список, basin_biomes: его читает _bio_on
func _biomes_of(land: Dictionary) -> PackedStringArray:
	if land.has("biomes_on"):
		return PackedStringArray(land["biomes_on"])
	return PackedStringArray() if land.get("basins", false) and not (land.get("basin_biomes", []) as Array).is_empty() else BIOMES_OLD

# раскладка земли этого мира (opts "land") поверх world.tres
func land_apply(wd: WorldDef, land: Dictionary) -> void:
	wd.round_late = 0.0 if land.is_empty() or land.has("round_tops") else wd.round_tops   # мир начат до скругления вершин
	for k: String in LAND:
		wd.set(k, land.get(k, LAND[k]))
	for k: String in LAND_NEW:
		wd.set(k, land.get(k, LAND_NEW[k]))
	for k: String in LAND_MORE:
		wd.set(k, land.get(k, LAND_MORE[k]))
	wd.biomes_on = _biomes_of(land)
	if not wd.fable or not wd.peaks_on:
		wd.peaks = 0
		wd.peak_snow = 0.0
	if not wd.fable or not wd.big_hills_on:
		wd.big_hills = 0.0
	if not wd.hills_on:
		wd.biome_hills = 0.0
		wd.home_hills = 0.0
	if wd.wild_land:
		wd.mountain_roads = 0
		wd.highway = false
		wd.skyway_now = false
	wd.fable = true   # поляны, поле у старта, кратер и насыпи через воду делает тот же код, они нужны и без высоких гор

func reset_progress() -> void:
	var keep := {"sens": sv.get("sens", 1.0), "fov": sv.get("fov", 78.0), "full": sv.get("full", false), "hints": sv.get("hints", true), "gfx": sv.get("gfx", {}), "lang": sv.get("lang", "ru"), "rec_mode": sv.get("rec_mode", "reel")}
	for k: String in ["vol_master", "vol_music", "vol_sfx", "vol_ambient"]:
		if sv.has(k):
			keep[k] = sv[k]
	sv = default_save()
	sv.merge(keep, true)
	save_game()

## язык игры: "ru" — как написано, "en" — через словарь lang/en (scripts/common/lang_en.gd). Меняется на ходу
var lang_en: LangEn
func apply_language() -> void:
	var en := String(sv.get("lang", "ru")) == "en"
	if en == (lang_en != null):
		return
	if en:
		lang_en = LangEn.new()
		TranslationServer.add_translation(lang_en)
		TranslationServer.set_locale("en")
	else:
		TranslationServer.remove_translation(lang_en)
		lang_en = null
		TranslationServer.set_locale("ru")
	get_tree().root.propagate_notification(NOTIFICATION_TRANSLATION_CHANGED)

## словарь поменяли в пульте: взять новый сразу
func reload_language() -> void:
	if lang_en == null:
		return
	TranslationServer.remove_translation(lang_en)
	lang_en = null
	apply_language()

func apply_settings() -> void:
	apply_language()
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
	start_run({"id": "surface", "name": "", "surface": true, "biome": first, "floors": 1, "tier": 0, "levels": []}, cls)

func world_enabled() -> bool:
	return world != null and world.enabled

# из мира сразу в другой мир (перестройка, пробный, новый): сначала прежний уходит целиком, и видеокарта его дорисовывает.
# Иначе она ещё читает память старого мира, а туда уже кладётся новый: на Mac от этого возможны рваные мигающие куски
func _old_world_out() -> void:
	var tree := get_tree()
	tree.unload_current_scene()
	for i in 4:
		await tree.process_frame
	if DisplayServer.get_name() != "headless":
		tree.root.get_texture().get_image()   # ждёт все начатые кадры

func go(scene: String) -> void:
	Gfx.release()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if scene == SCENE_DUNGEON:
		Loading.begin("world %d" % (world.size_cells if world != null else 0))   # чёрный экран — сразу по нажатию
		Loading.step("scene")
		if get_tree().current_scene != null and get_tree().current_scene.get("surface") == true:
			await _old_world_out()
		var ps := Loading.fetch(scene) as PackedScene
		if ps != null:
			get_tree().change_scene_to_packed(ps)
			Loading.step("hero")
			return
	get_tree().change_scene_to_file(scene)
