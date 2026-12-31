@tool
class_name FishingDef
extends Resource
## РЫБАЛКА НА ХЛАМ (config/fishing.tres): удочкой из воды достают мусор. Рыбы в игре нет, и никому не больно.
## Что ловится и как часто — поле in_water в config/litter/*.tres. Удочка — config/weapons/udochka.tres, рецепт — config/recipes/28g_udochka.tres.
## Код — scripts/dungeon/12z7_fishing.gd. Всё действует сразу.

@export var enabled := true                                 ## рыбалка есть. Выключить — удочку не сделать, готовая воду не замечает

@export_group("Заброс")
@export var far := Vector2(2.5, 9.0)                        ## где может лечь поплавок: от и до, м от героя
@export_range(1.0, 15.0, 0.5) var best := 5.5               ## куда старается попасть, м
@export_range(0.05, 2.0, 0.05) var deep := 0.12             ## мельче этого не ловится, м

@export_group("Поклёвка")
@export var wait := Vector2(3.0, 8.0)                       ## сколько ждать, от и до, с
@export_range(0, 5) var nibbles := 2                        ## сколько раз поплавок может дёрнуться просто так (от нуля до стольких)
@export_range(0.3, 5.0, 0.1) var bite := 1.5                ## поплавок под водой, с: успей нажать
@export var forgive := true                                 ## не успел — поплавок всплывёт, и клюнет снова. Выкл — придётся забросить заново

@export_group("Улов")
@export_range(0.5, 4.0, 0.1) var show_size := 1.5           ## во сколько раз улов крупнее, чем такой же мусор на земле, пока висит на леске
@export_range(0.0, 5.0, 0.1) var show_time := 1.4           ## сколько висит, с
@export var crafts := true                                  ## выловил хлам — в «Крафте» появляется, что из него мастерят (биты, труба, верёвка), даже если остальной хлам выключен

@export_group("Вид")
@export_range(0.8, 4.0, 0.1) var rod_length := 2.1          ## длина удочки в руках, когда рыбачишь, м
@export_range(0.1, 1.0, 0.01) var float_size := 0.34        ## рост поплавка, м
@export_range(0.002, 0.05, 0.001) var line_width := 0.012   ## толщина лески, м
@export var line_color := Color(0.95, 0.96, 0.98, 0.85)     ## цвет лески
