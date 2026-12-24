@tool
class_name SkywayDef
extends Resource
## ХАЙВЕЙ НА СТОЛБАХ. Файл — res://config/skyway.tres. Широкая эстакада захватчиков над миром; старое шоссе остаётся внизу
## (world.tres → «Дороги» → «Шоссе»), они соединены съездами. Любая правка перестраивает мир.
## Скорость и расход бензина на нём — как на шоссе: on_highway в car.tres, moto.tres и fuel.tres.

@export var enabled := true                                 ## есть ли хайвей (выкл — мир как без него)

@export_group("Размер")
@export_range(10.0, 80.0, 1.0) var width := 48.0            ## ширина полотна, м (старое шоссе — 7)
@export_range(8.0, 60.0, 1.0) var height := 20.0            ## высота над землёй, м
@export_range(40.0, 300.0, 5.0) var turn_radius := 110.0    ## поворачивает не круче этого радиуса, м
@export_range(2.0, 15.0, 0.5) var slope := 5.0              ## уклон полотна, не больше, градусов

@export_group("Обрушенные пролёты")
@export_range(0.0, 6.0, 0.1) var breaks := 2.0              ## сколько раз на километр полотно обрывается: съезжаешь по упавшей плите и заезжаешь обратно
@export_range(20.0, 150.0, 5.0) var break_len := 50.0       ## сколько метров между упавшими плитами
@export_range(5.0, 20.0, 0.5) var slab_slope := 11.0        ## наклон плиты, градусов: меньше — длиннее и положе
@export_range(6.0, 80.0, 1.0) var slab_width := 24.0        ## ширина плиты внизу, м

@export_group("Съезды")
@export_range(0.0, 6.0, 0.1) var ramps := 2.0               ## сколько боковых съездов на километр
@export_range(5.0, 20.0, 0.5) var ramp_width := 10.0        ## ширина, м
@export_range(4.0, 18.0, 0.5) var ramp_slope := 9.0         ## наклон, градусов

@export_group("Опоры, ограждение, фонари")
@export_range(16.0, 100.0, 2.0) var pillar_every := 36.0    ## через сколько метров опоры
@export_range(0.8, 8.0, 0.1) var pillar_size := 2.8         ## толщина столба, м
@export_range(0.0, 3.0, 0.1) var rail_height := 1.1         ## бортик по краям, м (0 — без него)
@export_range(0.0, 200.0, 4.0) var lamp_every := 48.0       ## фонари посередине, через сколько метров (0 — нет)
@export var lamp_color := Color(1.0, 0.78, 0.45)
@export_range(0.0, 6.0, 0.1) var lamp_glow := 2.0           ## как ярко светятся

@export_group("Надписи")
@export var signs := true                                   ## зелёные щиты над дорогой
@export var exit_text := "СЪЕЗД\nСтарое шоссе"              ## перед съездом
@export var break_text := "ДОРОГИ НЕТ\nСъезд вниз"          ## перед обрывом
@export var edge_text := "КОНЕЦ ДОРОГИ"                     ## у завала на краю мира
@export var title := "Хайвей"                               ## надпись, когда выходишь на него впервые
@export_multiline var text := "Отсюда видно всё, что они забрали. И как далеко ещё до башни."

@export_group("Вид")
@export var road_tex: Texture2D                             ## своя текстура полотна: любая бесшовная картинка
@export_range(0.2, 50.0, 0.1) var road_size := 5.0          ## сколько метров занимает одна картинка
@export var road_color := Color(0.4, 0.4, 0.42)
@export_range(0.0, 1.0, 0.05) var road_own_color := 0.4     ## 0 — красить в road_color, 1 — цвет самой картинки
@export var concrete_color := Color(0.58, 0.56, 0.53)       ## опоры, бортики, низ
@export_range(2.5, 8.0, 0.1) var lane_width := 3.7          ## ширина полосы, м
@export_range(0.0, 1.0, 0.05) var lines := 0.8              ## разметка: 0 — нет, 1 — свежая
@export var line_color := Color(0.85, 0.83, 0.76)
@export var middle_color := Color(0.88, 0.66, 0.2)          ## двойная линия посередине
@export_range(0.0, 1.0, 0.05) var cracks := 0.45            ## трещины
