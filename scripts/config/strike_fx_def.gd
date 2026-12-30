@tool
class_name StrikeFxDef
extends Resource
## ЭФФЕКТЫ УДАРОВ КАК В АНИМЕ: след за клинком, вспышка попадания, волна по земле, хвосты стрел и магии, взрыв.
## Только вид: урон, дальность и скорость ударов те же. Файл — config/strike_fx.tres, всё меняется сразу, мир не перестраивается.

@export var enabled := true                                   ## вкл — эффекты ударов видны
@export_range(0.0, 0.2, 0.01) var pixel := 0.0                ## из квадратиков: сторона квадратика, м (0 — гладкие, 0.06 — пиксельные)
@export_range(0.5, 4.0, 0.1) var glow := 1.4                  ## яркость белой середины

@export_group("След оружия")
@export var slash := true                                     ## дуга за клинком («вшух»), у копья и рапиры — прямой укол
@export var slash_color := Color(0.38, 0.78, 1.0)             ## цвет следа
@export var slash_rim := Color(0.09, 0.24, 0.62)              ## цвет края следа: тёмный, чтобы читался на светлом
@export var slash_element := true                             ## у огненного, ледяного и другого зачарованного оружия след своего цвета
@export_range(0.3, 2.0, 0.05) var slash_size := 0.85          ## размер дуги (1 — ровно докуда достаёт оружие)
@export_range(0.05, 1.0, 0.05) var slash_thick := 0.55        ## ширина полосы
@export_range(0.0, 1.0, 0.02) var slash_stay := 0.22          ## сколько секунд след тает после взмаха
@export_range(1.0, 2.0, 0.05) var slash_finisher := 1.25      ## завершающий удар серии: во сколько раз след больше

@export_group("Попадание")
@export var hit := true                                       ## вспышка-звезда там, где удар попал во врага
@export var hit_color := Color(1.0, 0.83, 0.3)                ## цвет вспышки
@export var hit_rim := Color(0.88, 0.26, 0.06)                ## цвет края вспышки
@export_range(0.2, 3.0, 0.05) var hit_size := 1.15            ## размер вспышки, м
@export_range(0.05, 1.0, 0.01) var hit_time := 0.28           ## сколько секунд видна
@export var hurt := true                                      ## красная вспышка, когда ударили героя
@export var hurt_color := Color(1.0, 0.3, 0.34)               ## её цвет

@export_group("Волна по земле")
@export var wave := true                                      ## молот и завершающий удар поднимают волну и пыль
@export var wave_color := Color(1.0, 0.94, 0.78)              ## цвет волны
@export_range(0.3, 3.0, 0.05) var wave_size := 1.0            ## размер (×)

@export_group("Стрелы, магия, взрывы")
@export var trail := true                                     ## хвост за стрелой, заклинанием и брошенным оружием
@export_range(0.2, 6.0, 0.1) var trail_length := 2.6          ## длина хвоста, м
@export var boom := true                                      ## взрыв: вспышка, волна и клубы дыма
@export var kick := true                                      ## облачко воздуха от пинка
