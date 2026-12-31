@tool
class_name HomePartDef
extends Resource
## ЧТО СТРОЯТ (config/home_parts). Порядок в списке — по имени файла.

@export var enabled := true                                 ## есть в игре
@export var title := "Домик"
@export_multiline var description := ""
@export_enum("Домик", "Комната", "Кровать", "Сундук", "Подставка", "Лежанка", "Пол", "Стена", "Стена с окном", "Стена с дверью", "Крыша", "Забор", "Калитка", "Дорожка", "Фонарик", "Скамейка", "Пугало", "Грядка") var kind := 0
@export_group("Из чего")
@export_range(1, 20) var gives := 1                         ## сколько штук выходит из этих материалов
## id материала (config/materials), имя файла мусора (config/litter) или еды (config/recipes)
@export var need_1 := "wood"
@export_range(0, 200) var count_1 := 1                      ## сколько штук
@export var need_2 := ""                                    ## второй материал (пусто — не нужен)
@export_range(0, 200) var count_2 := 1                      ## сколько штук второго
@export var need_3 := ""                                    ## третий материал (пусто — не нужен)
@export_range(0, 200) var count_3 := 1                      ## сколько штук третьего
