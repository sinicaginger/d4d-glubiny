@tool
class_name BiomeDef
extends Resource
## Биом: как выглядят стены и пол, какая жидкость в лужах, какие враги и какой босс.

@export var id := "crypt"
@export var title := "Забытая крипта"

@export_group("Цвета")
@export var wall_color := Color(0.42, 0.4, 0.38)
@export var floor_color := Color(0.36, 0.33, 0.3)
@export var light_color := Color(1.0, 0.7, 0.4)   ## цвет факелов
@export var fog_color := Color(0.06, 0.05, 0.05)
@export var glow_color := Color(1.0, 0.75, 0.4)   ## акцент: кристаллы, руны, полоска босса
@export var liquid_color := Color(0.2, 0.35, 0.6)

@export_group("Текстуры (необязательно)")
## Если задать — стены/пол/потолок рисуются текстурой (повторяется каждые 2 м = одна клетка).
## Цвет выше тогда работает как оттенок: для чистой текстуры поставь белый.
@export var wall_texture: Texture2D
@export var floor_texture: Texture2D
@export var ceiling_texture: Texture2D

## порода стен в рисованных пещерах (config/cliffs). Пусто — общая, из config/cave_look.tres
@export var rock_look: CliffLookDef

@export_group("Мир")
@export_enum("вода", "лава", "кислота", "пустота", "чернила") var liquid := "вода"
## высота потолка обычного зала, м (0 = как обычно, 3.6). Пещеры меняются в той же пропорции, коридоры — нет
## (их высота — game_config → «Генератор пещер (шумы)»).
## Только случайные комнаты; у готовых комнат высота — поле ceiling в их сцене, в шумовых пещерах — cave_gen
@export_range(0.0, 12.0, 0.1) var ceiling_height := 0.0
## залы, а не пещеры: ровные стены с текстурой, прямые коридоры, без нор и сосулек. Выкл — как в game_config → «Генератор подземелья»
@export var halls := false
## даль под землёй цвета fog_color. Выкл — общий фиолетовый туман подземелий
@export var own_air := false
## свет, который есть везде, даже вдали от огней (цвета light_color). 0 — темнота, как в остальных подземельях
@export_range(0.0, 2.0, 0.05) var own_light := 0.0
@export var mobs: Array[String] = ["rat", "skeleton"]     ## id врагов из списка enemies в game_config (повтор = чаще)
@export var elite := ""                                   ## сильный враг у выхода (пусто — огр, с 5-го этажа голем)
@export var boss := "skelking"                             ## id босса
## облик босса: id врага из config/enemies (берётся только вид, не сила). Пусто — обычный
@export var boss_look := ""
@export var boss_title := "Костяной король"
@export var boss_hp := 250.0

@export_group("Комнаты по этажам")
## Какие типы комнат (перетащи файлы из config/rooms/) бывают на 1-м, 2-м и 3-м этаже локации в этом биоме.
## Пусто — список по умолчанию из game_config → «Этажи» (там же галочка floor_progression). 4-й этаж и дальше — как 3-й
@export var rooms_floor_1: Array[RoomDef] = []
@export var rooms_floor_2: Array[RoomDef] = []
@export var rooms_floor_3: Array[RoomDef] = []
## Какие готовые комнаты (сцены из rooms/) ставить на 1-м, 2-м и 3-м этаже. Пусто — все из папки
@export var prefabs_floor_1: Array[PackedScene] = []
@export var prefabs_floor_2: Array[PackedScene] = []
@export var prefabs_floor_3: Array[PackedScene] = []

func _ids(a: Array[RoomDef]) -> Array:
	var out: Array = []
	for r: RoomDef in a:
		if r != null:
			out.append(r.id)
	return out

func _paths(a: Array[PackedScene]) -> Array:
	var out: Array = []
	for p: PackedScene in a:
		if p != null:
			out.append(p.resource_path)
	return out

func to_dict() -> Dictionary:
	var d := {"id": id, "name": title, "wall": wall_color, "floor": floor_color, "light": light_color, "fog": fog_color,
		"glow": glow_color, "pit": liquid_color, "pn": liquid, "mobs": mobs.duplicate(), "boss": boss,
		"boss_name": boss_title, "boss_look": boss_look, "halls": halls, "own_air": own_air, "own_light": own_light, "elite": elite, "boss_hp": boss_hp, "wall_tex": wall_texture, "floor_tex": floor_texture,
		"ceil_tex": ceiling_texture, "rock": rock_look,
		"rooms_f": [_ids(rooms_floor_1), _ids(rooms_floor_2), _ids(rooms_floor_3)],
		"prefabs_f": [_paths(prefabs_floor_1), _paths(prefabs_floor_2), _paths(prefabs_floor_3)]}
	if ceiling_height > 0.0:
		d["ceil"] = ceiling_height
	return d
