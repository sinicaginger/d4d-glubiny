@tool
class_name DungeonLevel
extends Node3D
## УРОВЕНЬ, СДЕЛАННЫЙ В РЕДАКТОРЕ GODOT.
## В сцене два GridMap с палитрой res://levels/tiles/level_tiles.tres:
##   Tiles   — пол, пещерный пол, вода/лава, пропасть, мосты, хрупкие стены. Пустая клетка = сплошная стена.
##   Objects — старт игрока (P), выход (X), двери, сундуки, бочки, ловушки, враги, босс.
## Выбери GridMap в дереве сцены, кисть в палитре снизу и рисуй в 3D-окне (клетка = 2 метра).
## F6 (Run Current Scene) — сразу сыграть этот уровень.
## Чтобы уровень попал в игру: в res://config/locations/<место>.tres добавь путь сцены в levels.

@export var level_name := "Мой уровень"
@export_enum("crypt", "forest", "shroom", "flooded", "forge", "abyss") var biome := "crypt"
@export_range(2.4, 12.0, 0.2) var ceiling := 3.6        ## высота потолка, м
@export var hunters := false                              ## стаи охотников, если долго бродишь
@export var auto_decor := false                           ## игра сама добавит бочки, кости, факелы

const MAX := 64

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# запущено напрямую (F6) — играем этот уровень
	if get_tree().current_scene == self:
		var g := get_node("/root/Game")
		g.start_run.call_deferred({"id": "test_" + name, "name": level_name, "biome": biome, "floors": 1, "tier": 0,
			"levels": [scene_file_path]}, g.run_cls)

## символ клетки по имени предмета палитры: имя начинается с символа ("." Пол, "k" Скелет...)
static func item_char(ml: MeshLibrary, id: int) -> String:
	if ml == null or id < 0:
		return ""
	var n := ml.get_item_name(id)
	return n.substr(0, 1) if n.length() > 0 else ""

## превращает уровень в текстовую карту (тот же формат, что у игрового редактора)
func to_level_dict() -> Dictionary:
	var cells := {}
	var layers: Array[GridMap] = []
	for c in get_children():
		if c is GridMap:
			layers.append(c)
	# сначала Tiles, потом Objects (объект поверх пола)
	layers.sort_custom(func(a: GridMap, b: GridMap) -> bool: return a.name == "Tiles" and b.name != "Tiles")
	var mn := Vector2i(999, 999)
	var mx := Vector2i(-999, -999)
	for gm in layers:
		for v: Vector3i in gm.get_used_cells():
			var ch := item_char(gm.mesh_library, gm.get_cell_item(v))
			if ch == "":
				continue
			var k := Vector2i(v.x, v.z)
			cells[k] = ch
			mn = Vector2i(mini(mn.x, k.x), mini(mn.y, k.y))
			mx = Vector2i(maxi(mx.x, k.x), maxi(mx.y, k.y))
	var rows: Array = []
	if not cells.is_empty():
		# рамка из стены вокруг нарисованного
		var w := mini(mx.x - mn.x + 3, MAX)
		var h := mini(mx.y - mn.y + 3, MAX)
		for y in h:
			var r := ""
			for x in w:
				var k := Vector2i(x - 1, y - 1) + mn
				r += String(cells.get(k, "#")) if x > 0 and y > 0 and x < w - 1 and y < h - 1 else "#"
			rows.append(r)
	return {"name": level_name, "biome": biome, "ceiling": ceiling, "hunters": 1 if hunters else 0,
		"decor": 1 if auto_decor else 0, "rows": rows}

## собирает узел уровня из текстовой карты (так игровой редактор делает .tscn)
static func from_level_dict(lv: Dictionary) -> DungeonLevel:
	var ml: MeshLibrary = load("res://levels/tiles/level_tiles.tres")
	var ids := {}
	for id in ml.get_item_list():
		ids[item_char(ml, id)] = id
	var root := DungeonLevel.new()
	root.name = "Level"
	root.level_name = String(lv.get("name", "Уровень"))
	root.biome = String(lv.get("biome", "crypt"))
	root.ceiling = float(lv.get("ceiling", 3.6))
	root.hunters = int(lv.get("hunters", 0)) != 0
	root.auto_decor = int(lv.get("decor", 0)) != 0
	var tiles := _new_map("Tiles", ml)
	var objs := _new_map("Objects", ml)
	root.add_child(tiles)
	root.add_child(objs)
	tiles.owner = root
	objs.owner = root
	var LF = load("res://scripts/data/level_file.gd")
	var rows: Array = lv.get("rows", [])
	for y in rows.size():
		var r: String = rows[y]
		for x in r.length():
			var ch := r[x]
			if ch == "#" or not ids.has(ch):
				continue
			var grp: String = LF.TILES[ch][2] if LF.TILES.has(ch) else "Клетки"
			if grp == "Клетки":
				tiles.set_cell_item(Vector3i(x, 0, y), ids[ch])
			else:
				tiles.set_cell_item(Vector3i(x, 0, y), ids["."])
				objs.set_cell_item(Vector3i(x, 0, y), ids[ch])
	return root

static func _new_map(nm: String, ml: MeshLibrary) -> GridMap:
	var g := GridMap.new()
	g.name = nm
	g.mesh_library = ml
	g.cell_size = Vector3(2, 2, 2)
	g.cell_center_y = false
	return g
