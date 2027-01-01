@tool
class_name FriendJobDef
extends Resource
## ДЕЛО ДЛЯ ДРУГА (config/friend_jobs): чем он занят дома, пока герой в пути. Общие правила — config/friend_work.tres.
## Новое дело = копия файла: например, второй «Сбор», где приносят только руду.

@export var enabled := true                                 ## есть в игре
@export var title := ""                                     ## название на карточке
@export_enum("Огород", "Стройка", "Сбор") var kind := 2     ## Огород: поливает, собирает урожай и сажает снова. Стройка: строит намеченное во дворе, а без дела носит материалы. Сбор: просто носит вещи
@export var icon := "wood"                                  ## картинка: имя из models/icons
@export_multiline var about := ""                           ## одна строка о деле
@export_range(0.5, 60.0, 0.5) var minutes := 3.0            ## раз во сколько минут приносит находку
@export var gives := Vector2i(1, 3)                         ## сколько приносит за раз: от и до
@export var finds: Dictionary[String, int] = {"wood": 6}    ## что приносит: id из config/materials и как часто (больше число — чаще). Пусто в «Огороде» — семена
@export var quick: Array[int] = []                          ## стихии, у которых дело спорится: 1 огонь, 2 вода, 3 земля, 4 гроза
@export_range(1.0, 4.0, 0.1) var quick_k := 1.5             ## во сколько раз быстрее у таких
