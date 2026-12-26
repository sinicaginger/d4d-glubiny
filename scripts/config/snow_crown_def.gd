@tool
class_name SnowCrownDef
extends Resource
## ЛЕДЯНАЯ КОРОНА: посреди снегов стоят огромные ледяные кристаллы, их видно издалека. Ночью к их вершинам спускается сияние.
## В корону можно войти. Файл — res://config/snow_crown.tres. В игре: P → «Мир» → «В пути» → «Ледяная корона».
## Правится при запущенной игре, всё видно сразу.

@export var enabled := true                                  ## корона есть в мире
@export_group("Кристаллы")
@export_range(30.0, 200.0, 5.0) var tall := 105.0            ## высота самого высокого, м
@export_range(5, 16) var count := 9                          ## сколько больших
@export_range(0.5, 2.0, 0.05) var thick := 1.0               ## толщина, во сколько раз от обычной
@export var shape_seed := 1                                  ## другое число — другая корона
@export var ice := Color(0.7, 0.9, 1.0)                      ## светлый лёд
@export var deep := Color(0.1, 0.3, 0.62)                    ## лёд в глубине
@export var core := Color(0.35, 0.8, 1.0)                    ## свет изнутри
@export_range(0.0, 2.0, 0.05) var shine := 0.1              ## сколько света изнутри днём
@export_range(0.0, 3.0, 0.05) var shine_night := 0.3        ## и ночью
@export_range(0.0, 1.0, 0.05) var seen := 0.4                ## насколько видно сквозь дымку издалека
@export_group("Сияние")
@export var aurora := true                                   ## ночью к короне спускается сияние
@export_range(0.0, 3.0, 0.05) var aurora_light := 1.0        ## яркость
@export_range(80.0, 600.0, 10.0) var aurora_high := 330.0    ## как высоко начинается над короной, м
@export_range(50.0, 600.0, 10.0) var aurora_wide := 300.0    ## как широко расходится, м
@export var aurora_low := Color(0.25, 1.0, 0.7)              ## цвет внизу
@export var aurora_top := Color(0.45, 0.35, 1.0)             ## цвет вверху
## что герой замечает, когда видит корону в первый раз (пусто — ничего)
@export_multiline var first_note := "Впереди из снега растёт ледяная корона. Под ней темнеет вход."
@export_group("Залы внутри")
@export var gate := true                                     ## есть вход
@export var title := "Инеаль"                                ## как зовётся (на карте и при входе)
@export_range(1, 6) var floors := 2                          ## сколько этажей; на последнем — хозяин (config/biomes/snow_crown.tres)
@export_range(0, 10) var tier := 1                           ## насколько там труднее, чем снаружи
@export_range(-1, 30) var over_hero := 4                     ## враги внутри не старше героя больше чем на столько уровней (−1 — как вся земля вокруг)
@export var on_map := true                                   ## видна на карте, когда найдена
