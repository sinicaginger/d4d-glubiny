@tool
class_name AxeDef
extends Resource
## РУБКА ДЕРЕВЬЕВ (config/axe.tres): топором расчищают поляну. Рубит любое оружие, у которого chop больше нуля (config/weapons: топор, секира).
## Дерево как материал идёт с пеньков (config/materials/wood.tres: drop_chance, drop_count), с деревьев — чуть-чуть. Код — scripts/dungeon/12y_axe.gd.

@export var enabled := true                                 ## деревья можно рубить. Выключить — топор снова только оружие, срубленное не вырастает

@export_group("Сколько рубить")
@export_range(1.0, 20.0, 0.5) var hits_per_m := 6.0         ## ударов на метр радиуса ствола: тонкое падает быстрее
@export var hits := Vector2i(3, 9)                          ## но не меньше и не больше стольких ударов
@export_range(0.0, 1.0, 0.05) var tired := 0.4              ## сколько сил уходит на удар по дереву: 1 — как в бою
@export_range(0.0, 3.0, 0.1) var reach := 0.6               ## на столько метров дальше обычного достаёт до ствола

@export_group("Что даёт")
@export_range(0.0, 1.0, 0.01) var wood_chance := 0.15       ## шанс, что с дерева упадёт полено
@export_range(1, 20) var wood_count := 1                    ## сколько поленьев, если повезло
@export var wood := "wood"                                  ## что падает: id из config/materials

@export_group("Как падает")
@export_range(0.3, 3.0, 0.1) var fall_time := 1.0           ## во сколько раз дольше падает
@export_range(0.0, 10.0, 0.5) var lie := 1.5                ## сколько секунд лежит, прежде чем исчезнуть
@export_range(0.0, 1.0, 0.05) var shake := 0.25             ## как вздрагивает экран от удара о землю
