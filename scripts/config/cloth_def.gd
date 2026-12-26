@tool
class_name ClothDef
extends Resource
## ТЁПЛАЯ ОДЕЖДА: одна вещь — один файл в res://config/clothes/ (берутся все). Новая вещь: продублируй файл, поменяй поля.
## От мороза защищает сумма warm надетого: 1 и больше — не мёрзнешь совсем. Скорость мороза — world.tres → «Усталость, холод и жара».

@export var title := "Тулуп"
@export_multiline var description := ""                    ## строка в описании вещи
@export_enum("Голова:head", "Тело:body", "Ноги:feet") var slot := "body"
@export_range(0.0, 1.0, 0.05) var warm := 0.5              ## доля мороза, от которой спасает
@export_range(0.0, 15.0, 0.5) var armor := 1.0             ## броня у вещи 1-го уровня (растёт, как у обычных вещей)
@export_range(-0.3, 0.3, 0.01) var speed := 0.0            ## прибавка к скорости (0.05 — +5%)
@export_range(0, 2000) var price := 60                     ## цена, золото

@export_group("Вид")
@export var icon := ""                                     ## картинка sprites/<имя>.png (пусто — обычный шлем / броня / сапоги)
@export var tint := Color(0.5, 0.34, 0.22)                 ## основной цвет иконки
@export var trim := Color(0.93, 0.9, 0.84)                 ## отделка (мех)

@export_group("Откуда")
@export var in_shop := true                                ## продаёт торговец в деревне
@export_range(0.0, 1.0, 0.01) var loot := 0.04             ## шанс найти вместо обычной вещи для этого места
