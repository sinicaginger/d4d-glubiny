@tool
class_name FuelDef
extends Resource
## БЕНЗИН И ЗАПРАВКИ. Файл — res://config/fuel.tres. Общий для машины и мотоцикла; птица бензина не просит.
## На сколько метров хватает бака — у каждой своё: config/car.tres и config/moto.tres → «ГЛАВНОЕ» → tank_range.

@export var enabled := true                                 ## бензин кончается, на карте стоят заправки (выкл — едь сколько хочешь)

@export_group("Заправки")
@export_range(1, 30) var stations := 5                      ## сколько их на карте. Стоят у шоссе (нет шоссе — у обычных дорог). Меньше — дальше друг от друга, маршрут важнее
@export_range(10, 200, 5) var from_village := 18            ## не ближе к деревне, клеток (клетка — 2 м)
@export var on_map := true                                  ## все заправки видны на карте с самого начала (выкл — пока не найдёшь)
@export_range(0.0, 60.0, 0.5) var fill_time := 6.0          ## за сколько секунд наливается полный бак: просто встань у колонки
@export_range(0, 500) var price := 0                        ## сколько золота стоит полный бак (0 — даром)
@export var sign_text := "GAS"                              ## большая вывеска на столбе
@export var price_text := "REGULAR 29¢"                     ## табличка с ценой под ней (просто надпись; пусто — без неё)
@export var shop_text := "FOOD MART"                        ## над магазином
@export var open_text := "OPEN"                             ## неон в витрине
@export_range(0.0, 10.0, 0.1) var light := 3.0              ## свет под навесом ночью (0 — темно)
@export var own_model: PackedScene                          ## своя модель вместо моей: площадка 26×17 м, длинной стороной (X) вдоль дороги, дорога со стороны −Z

@export_group("Расход")
@export_range(1.0, 5.0, 0.1) var uphill := 2.0              ## в крутую гору (30°) уходит во столько раз больше
@export_range(0.3, 3.0, 0.05) var on_road := 0.8            ## по дороге: × к обычному
@export_range(0.3, 3.0, 0.05) var on_highway := 0.55        ## по шоссе
@export_range(0.3, 5.0, 0.05) var on_sand := 1.5            ## по песку
@export_range(0.3, 5.0, 0.05) var on_snow := 1.3            ## по снегу
@export_range(0.0, 1.0, 0.05) var coast := 0.2              ## накатом, без газа: × к обычному

@export_group("Кончился")
@export_range(0.0, 1.0, 0.05) var can := 0.35               ## канистра: какая доля бака в ней. Берётся на заправке пешком (E), выливается сама, когда бак пуст (0 — нет канистр)
@export var can_start := true                               ## в начале игры канистра уже с собой
@export_range(0.0, 1.0, 0.05) var low := 0.25               ## меньше этой доли бака — полоска краснеет
@export var show_range := true                              ## писать под скоростью, на сколько метров хватит
