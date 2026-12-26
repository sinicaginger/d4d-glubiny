@tool
class_name RoadDef
extends Resource
## ВИД ДОРОГИ. Файлы — в res://config/roads/: берутся все. Новый вид — продублируй файл и поменяй.
## Где дороги идут и как сильно петляют — world.tres → «Дороги».
## Картинку, цвет, колеи и траву можно менять прямо во время игры; ширина, изгибы и «где» перестраивают мир.

@export var title := "Дорога"
@export_range(0.0, 10.0, 0.1) var share := 1.0            ## как часто встречается относительно других видов (0 — не встречается)
## это шоссе: оно одно на весь мир и идёт своим путём (world.tres → «Дороги» → «Шоссе»), у него стоят заправки
@export var highway := false
@export var on_plain := true                              ## бывает на равнине: между деревнями
@export var on_mountains := true                          ## бывает на подъёмах в горы (там не шире, чем mountain_road_width в world.tres)

@export_group("Форма")
@export_range(1.0, 8.0, 0.25) var width := 4.0            ## ширина, м
@export_range(0.0, 0.6, 0.05) var width_random := 0.2     ## где-то шире, где-то уже: 0.2 — на пятую часть в обе стороны
@export_range(0.0, 3.0, 0.1) var curvy := 1.0             ## петляет сильнее или слабее других: × к road_curves из world.tres

@export_group("Картинка")
## Своя текстура: перетащи сюда любую бесшовную картинку (PNG, JPG). Видна, когда земля гладкая
@export var road_tex: Texture2D
@export var road_normal: Texture2D                        ## карта нормалей (неровности), можно пусто
@export_range(0.2, 50.0, 0.1) var road_size := 2.5        ## сколько метров занимает одна картинка
@export_range(0.1, 10.0, 0.05) var road_stretch := 1.0      ## вытянуть картинку в высоту: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var road_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов
@export var road_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и на север, в долях её размера: 0.5 — на половину
@export_range(0.0, 1.0, 0.05) var road_own_color := 0.35  ## 0 — красить в road_color, 1 — цвет самой картинки
@export var road_color := Color(0.6, 0.5, 0.36)           ## цвет дороги; из кубиков — он же
@export var road_tint := Color(1, 1, 1)                   ## умножается на цвет (белый — без изменений)

@export_group("Край")
@export_range(0.0, 1.0, 0.05) var road_edge_soft := 0.3   ## 0 — чёткий, 1 — размытый
@export_range(0.0, 2.0, 0.05) var road_edge_rough := 0.6  ## неровный: на сколько метров трава заходит на дорогу и дорога на траву

@export_group("Асфальт")
@export_range(0.0, 1.0, 0.05) var cracks := 0.0           ## трещины: 0 — нет, 1 — весь растрескался
@export_range(0.0, 1.0, 0.05) var lines := 0.0            ## разметка: 0 — нет, 0.5 — стёрлась, 1 — свежая
@export var line_color := Color(0.85, 0.68, 0.25)         ## цвет прерывистой линии посередине
@export var side_color := Color(0.8, 0.8, 0.76)           ## цвет линий по краям
@export_range(2.0, 20.0, 0.5) var line_len := 8.0         ## штрих и промежуток вместе, м

@export_group("Колеи и трава")
@export_range(0.0, 1.0, 0.05) var ruts := 0.0             ## две колеи от колёс: 0 — нет, 1 — тёмные, глубокие
@export_range(0.8, 4.0, 0.05) var rut_gap := 1.6          ## между серединами колей, м
@export_range(0.1, 1.2, 0.05) var rut_width := 0.4        ## ширина одной колеи, м
@export_range(0.0, 1.0, 0.05) var grass_middle := 0.0     ## трава полосой посередине, между колеями
@export_range(0.0, 1.0, 0.05) var grass_patches := 0.0    ## дорога местами заросла: 0 — чистая, 1 — почти вся в траве
@export_group("Пешая земля")
@export var foot := false                                 ## пешая тропа: вокруг родной деревни (world.tres → tale_home) бывает только такая
