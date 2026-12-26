@tool
class_name CraftDef
extends Resource
## ГОТОВКА И КРАФТ: общие правила. Сами рецепты — config/recipes/*.tres (один рецепт = один файл), из чего — config/materials.
## Присядь у костра (E), ещё раз E — откроется окно: «Котелок» и «Поделки». Металл куют у кузнеца в деревне.

@export_group("Что включено")
@export var cook_on := true                                 ## готовить еду у костра
@export var craft_on := true                                ## мастерить у костра: факелы, стрелы, верёвка, тёплые вещи
@export var smith_on := true                                ## ковать у кузнеца из своей руды
## растут травы, ягоды, грибы и лежит руда для рецептов (материалы с галочкой for_craft). Выкл — собираются только цветы, как раньше
@export var wild_food := true
@export var guess := true                                   ## закрытый рецепт открывается сам, если у костра в сумке есть всё, что в него идёт

@export_group("Сколько")
@export_range(0.0, 5.0, 0.1) var cost := 1.0                ## во сколько раз больше нужно материалов (не меньше одной штуки каждого)
@export_range(0.1, 5.0, 0.1) var last := 1.0                ## во сколько раз дольше действует еда
@export_range(0.1, 5.0, 0.1) var power := 1.0               ## во сколько раз сильнее действует еда

@export_group("Слова")
@export var tab_cook := "Котелок"
@export var tab_craft := "Поделки"
@export var tab_smith := "Наковальня"
@export var fire_text := "Котелок и поделки"                ## подсказка у костра, когда уже сидишь
@export var closed_title := "Что-то ещё"                    ## вместо названия закрытого рецепта
@export var learned := "Теперь понятно, как это делается: {what}"
@export var no_room := "Рюкзак полон"
@export var eaten := "{what}. {effect}"
