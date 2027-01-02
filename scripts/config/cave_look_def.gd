@tool
class_name CaveLookDef
extends Resource
## ВИД ПЕЩЕР (config/cave_look.tres): рисованный камень вместо кубиков, темнота вместо яркого тумана, камера не выходит за стены.
## Свет и камера меняются сразу, стены — со следующего этажа или входа в пещеру. Ровных залов (у биома стоит halls) вид не касается.

@export var enabled := true                                 ## стены, пол и вещи в пещерах рисованные. Выключить — прежние кубики и яркий фиолетовый туман

@export_group("Стены")
## порода стен, если у пещеры нет своей (в файле биома — rock_look)
@export var wall: CliffLookDef
## порода пола
@export var ground: CliffLookDef
@export_range(0.25, 1.0, 0.05) var detail := 0.4            ## размер неровностей, м: меньше — подробнее, но этаж дольше строится
@export_range(0.3, 3.0, 0.05) var picture := 0.55           ## крупность рисунка камня
@export_range(0.0, 1.0, 0.05) var tint := 0.55             ## сколько в камне цвета самой пещеры (0 — серый)
@export_range(0.0, 2.0, 0.05) var cracks := 1.0             ## глубина трещин и сколов
@export_range(0.0, 1.0, 0.05) var ribs := 0.6               ## светлые рёбра и тёмные углы
@export_range(0.0, 0.3, 0.01) var floor_bumps := 0.05       ## кочки на полу, м

@export_group("Темнота и свет")
@export_range(0.0, 1.0, 0.01) var base_light := 0.3        ## сколько видно без всякого огня (0 — чернота)
@export var base_color := Color(0.55, 0.6, 0.95)            ## какого цвета эта темнота
@export_range(0.2, 2.5, 0.05) var brightness := 1.0         ## яркость картинки целиком
@export_range(0.0, 2.0, 0.05) var glow := 0.45              ## сияние вокруг огней, лавы и кристаллов
@export var fog_color := Color(0.07, 0.06, 0.13)            ## цвет дали
@export_range(0.0, 1.0, 0.05) var fog_biome := 0.5          ## сколько в нём своего цвета пещеры (fog_color в файле биома)
@export_range(0.0, 60.0, 1.0) var fog_from := 9.0           ## с какого расстояния даль темнеет, м
@export_range(10.0, 200.0, 1.0) var fog_to := 60.0          ## и где темнота полная, м
@export_range(0.0, 4.0, 0.05) var lamp := 1.1               ## яркость света вокруг героя
@export_range(3.0, 20.0, 0.5) var lamp_far := 9.0           ## докуда он достаёт, м
@export_range(0.0, 4.0, 0.05) var torch := 2.4              ## яркость факелов на стенах

@export_group("Камера")
@export var cam_inside := true                              ## камера не выходит за стены, потолок и пол пещеры
@export_range(0.1, 1.0, 0.05) var cam_gap := 0.3            ## сколько держать до камня, м
