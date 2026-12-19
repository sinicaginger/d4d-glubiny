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

@export_group("Мир")
@export_enum("вода", "лава", "кислота", "пустота", "чернила") var liquid := "вода"
## высота потолка обычного зала, м (0 = как обычно, 3.6). Коридоры и пещеры меняются в той же пропорции.
## Только случайные комнаты; у готовых комнат высота — поле ceiling в их сцене, в шумовых пещерах — cave_gen
@export_range(0.0, 12.0, 0.1) var ceiling_height := 0.0
@export var mobs: Array[String] = ["rat", "skeleton"]     ## id врагов из списка enemies в game_config (повтор = чаще)
@export var elite := ""                                   ## сильный враг у выхода (пусто — огр, с 5-го этажа голем)
@export var boss := "skelking"                             ## id босса
@export var boss_title := "Костяной король"
@export var boss_hp := 250.0

func to_dict() -> Dictionary:
	var d := {"id": id, "name": title, "wall": wall_color, "floor": floor_color, "light": light_color, "fog": fog_color,
		"glow": glow_color, "pit": liquid_color, "pn": liquid, "mobs": mobs.duplicate(), "boss": boss,
		"boss_name": boss_title, "elite": elite, "boss_hp": boss_hp, "wall_tex": wall_texture, "floor_tex": floor_texture,
		"ceil_tex": ceiling_texture}
	if ceiling_height > 0.0:
		d["ceil"] = ceiling_height
	return d
