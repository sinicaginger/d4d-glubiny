@tool
class_name MillDef
extends Resource
## МЕЛЬНИЦА у места, где просыпается герой: рядом поле ржи и луг с овечками-друзьями. Рожь жнут (E), мельница мелет её в муку, из муки пекут хлеб.
## Файл — res://config/mill.tres, правится при запущенной игре: P → «Мир» → «Деревня» → «Мельница, рожь и овечки».
## Место выбирается, когда мир создаётся: в уже начатых мирах мельница не появляется.

@export var enabled := true                                  ## ставить мельницу в новых мирах
@export var title := "Мельница"                              ## как называется на карте
@export var on_map := true                                   ## отмечать на карте

@export_group("Мельница")
@export_range(0.7, 1.5, 0.05) var size := 1.0                ## размер (1 — двенадцать метров до кончика крыши)
@export_range(24.0, 60.0, 1.0) var away := 37.0              ## сколько от героя, м. Для новых миров
@export var stone := Color(0.63, 0.61, 0.6)                  ## камень внизу
@export var wall := Color(0.95, 0.89, 0.77)                  ## стены
@export var wood := Color(0.5, 0.35, 0.23)                   ## балки, дверь, крылья
@export var roof := Color(0.3, 0.47, 0.6)                    ## крыша
@export var cloth := Color(0.97, 0.94, 0.86)                 ## ткань на крыльях
@export var patch := Color(0.86, 0.45, 0.36)                 ## заплатки и полосы на ткани
@export var lights := true                                   ## свет в окнах и над дверью
@export_range(0.0, 2.0, 0.05) var turn := 0.45               ## как быстро крутятся крылья (0 — стоят)

@export_group("Рожь")
@export var rye := true                                      ## поле ржи рядом с мельницей
@export var rye_size := Vector2(44.0, 26.0)                  ## ширина и глубина поля, м. Меняется после постройки мира
@export_range(0.5, 2.0, 0.05) var rye_height := 1.15         ## высота, м
@export_range(5.0, 60.0, 1.0) var rye_thick := 34.0          ## колосьев на квадратный метр вблизи
@export_range(0.0, 2.0, 0.05) var rye_wind := 0.62           ## как сильно клонится от ветра. Порывы те же, что у травы
@export_range(40.0, 250.0, 5.0) var rye_far := 170.0         ## дальше поле не рисуется, м
@export var rye_low := Color(0.58, 0.52, 0.24)               ## цвет у земли
@export var rye_top := Color(0.93, 0.74, 0.34)               ## цвет стеблей наверху
@export var rye_ear := Color(1.0, 0.83, 0.45)                ## цвет колосьев
@export_range(1, 10) var rye_take := 2                       ## сколько ржи за один раз (E)
@export_range(0.5, 3.0, 0.1) var rye_cut := 1.1              ## какой круг сжинается за раз, м
@export_range(0.0, 60.0, 0.5) var rye_grow := 6.0            ## через сколько минут сжатое снова вырастает (0 — сразу)

@export_group("Мука")
@export var grind := true                                    ## мельница мелет рожь (E у жёрнова слева от двери)
@export_range(1, 10) var grind_rye := 2                      ## сколько ржи уходит
@export_range(1, 10) var grind_flour := 1                    ## сколько муки выходит

@export_group("Овечки")
@export var sheep := true                                    ## луг с овечками рядом с мельницей
@export_range(0, 14) var sheep_count := 7                    ## сколько их
@export_range(4.0, 20.0, 0.5) var sheep_field := 9.0         ## как широко разбредаются, м
## как их зовут, по порядку. Хватит не всем — остальные просто овечки
@export var sheep_names: Array[String] = ["Булка", "Облачко", "Кнопка", "Клубок", "Соня", "Пуговка", "Зефир"]
