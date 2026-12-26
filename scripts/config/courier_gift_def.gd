@tool
class_name CourierGiftDef
extends Resource
## ПОДАРОК КУРЬЕРУ: то, чем благодарят за несколько доставок. Остаётся навсегда и делает дорогу легче.
## Лежат списком в config/delivery.tres → «Подарки курьеру».

@export var title := "Мягкие лямки"
@export_multiline var text := "Груз легче."               ## что написано, когда подарили
@export_range(1, 200) var after := 1                      ## после скольких доставок
@export_range(0.0, 1.0, 0.05) var light := 0.0            ## груз мешает идти меньше на эту долю (0.3 — на 30 %)
@export_range(0.0, 1.0, 0.05) var soft := 0.0             ## падения и удары портят груз меньше на эту долю
@export var umbrella := false                             ## дарят зонтик. Пока его нет, посылки не зовут в жаркие края
@export var dry := false                                  ## вода груз больше не портит
@export_range(0.0, 1.0, 0.05) var climate := 0.0          ## жара и мороз портят груз меньше на эту долю
