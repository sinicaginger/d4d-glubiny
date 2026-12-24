@tool
class_name GroundLookDef
extends Resource
## ГЛАДКАЯ ЗЕМЛЯ (опыт): вместо кубиков — ровный рельеф с текстурами и травинками. Файл — res://config/ground.tres.
## Включается в игре: Esc → «Графика» → «Гладкая земля и трава». Рельеф, дороги, вода и биомы — те же, из world.tres:
## меняется только то, как земля нарисована. Сохранила файл при запущенной игре — картинка обновится сама.

@export var on_by_default := false   ## включено сразу у всех, кто не трогал галочку в окне «Графика»

@export_group("Текстуры")
## любые бесшовные картинки. Общий цвет даёт биом (grass_color, cliff_color), дорога и песок — цвета из world.tres
@export var grass_tex: Texture2D
@export var road_tex: Texture2D
@export var sand_tex: Texture2D
@export var rock_tex: Texture2D
@export var rock_normal: Texture2D                          ## неровности скал (карта нормалей), можно пусто
@export_range(0.5, 20.0, 0.1) var grass_size := 2.6         ## сколько метров занимает одна картинка
@export_range(0.5, 20.0, 0.1) var road_size := 2.5
@export_range(0.5, 20.0, 0.1) var sand_size := 3.0
@export_range(0.5, 30.0, 0.1) var rock_size := 7.0
@export_range(0.0, 1.0, 0.05) var own_color := 0.35         ## 0 — цвет только от биома, 1 — цвет самой картинки
@export_range(0.0, 2.0, 0.05) var rock_bumps := 1.0         ## сила неровностей скал
@export_range(5.0, 80.0, 1.0) var rock_angle := 44.0        ## склон круче этого — камень вместо травы, градусов

@export_group("Пятна на лугу")
@export var dry_color := Color(0.56, 0.54, 0.27)            ## подсохшая трава
@export_range(0.0, 1.0, 0.05) var dry_amount := 0.4         ## 0 — луг одного цвета
@export_range(5.0, 200.0, 1.0) var dry_size := 45.0         ## ширина пятен, м

@export_group("Травинки")
@export var blades := true
@export_range(5.0, 200.0, 5.0) var density := 100.0          ## травинок на м² у ног (вдали их меньше, но они шире)
@export_range(16.0, 120.0, 4.0) var distance := 56.0        ## дальше — только текстура, м
@export_range(0.05, 1.5, 0.01) var height := 0.36           ## высота, м
@export_range(0.0, 1.0, 0.05) var height_random := 0.6      ## разброс высоты: пятнами и по травинкам
@export_range(0.005, 0.1, 0.001) var width := 0.026         ## ширина у корня, м
@export_range(0.0, 1.5, 0.05) var bend := 0.55              ## насколько травинки согнуты
@export_range(0.0, 2.0, 0.05) var tip_light := 0.55         ## кончики светлее
@export_range(0.0, 1.0, 0.05) var root_dark := 0.5          ## корни темнее
@export_range(0.0, 1.0, 0.02) var wind := 0.3               ## сила ветра
@export_range(0.0, 5.0, 0.1) var wind_speed := 1.3
@export_range(0.0, 3.0, 0.05) var push := 0.9               ## трава расступается вокруг героя, м (0 — нет)

@export_group("Цветы")
@export var flowers := true                                 ## сколько их — flowers биома, цвета — flower_color в world.tres
@export_range(0.01, 0.2, 0.005) var flower_size := 0.065     ## радиус цветка, м
