@tool
class_name RoomDef
extends Resource
## Тип комнаты из каталога. Этаж собирается из комнат как из лего: генератор вырезает форму,
## а потом каждая комната «обставляется» по своему типу (высоты, жидкости, ловушки, враги, награда).
## Список типов и что они делают — README, раздел «Каталог комнат».

@export_enum("hall", "pillars", "terraces", "pit", "lava_lake", "flooded", "cascade", "nest",
	"gauntlet", "vault", "arena", "barracks", "gallery", "shaft", "collapsed", "grove", "library", "chasm_bridge", "shrine")
var id := "hall"
@export var title := "Зал"
## что в комнате (описание для тебя, на игру не влияет; правила обстановки — 08b_rooms.gd → _furnish_rooms)
@export_multiline var what_inside := ""
@export_range(0.0, 10.0, 0.1) var weight := 1.0      ## как часто встречается (0 — никогда)
@export var min_floor := 1                           ## с какого этажа (сквозной номер с учётом сложности локации)
@export var max_per_floor := 3                       ## не больше стольких на этаже
## в каких биомах (пусто — во всех). id биомов: crypt, shroom, flooded, forge, abyss, forest
@export var biomes: Array[String] = []
@export_range(0.0, 3.0, 0.05) var enemy_mult := 1.0  ## множитель числа врагов в комнате
