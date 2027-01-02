@tool
class_name CliffDef
extends Resource
## УТЁС НА ЛУГУ: одна высокая скала недалеко от начала пути. На вершине издалека виден блеск, там сундук и вид на всю округу.
## Низкие уступы берутся руками, на высокие нужна верёвка. Сорвался — съезжаешь на площадку ниже.
## Файл — res://config/cliff.tres. Правки действуют сразу.

@export var enabled := true                                  ## утёс есть в мире

@export_group("Где стоит")
@export_range(60.0, 600.0, 10.0) var from_home := 140.0      ## не ближе к началу пути, м. Встаёт на ближайшем ровном месте
@export var biomes: PackedStringArray = ["home", "meadow"]   ## на какой земле: id биомов из config/surface_biomes. Пусто — на любой
@export var on_map := true                                   ## виден на карте
@export var title := "Утёс Первого Ветра"                    ## название на карте

@export_group("Какой он")
@export var steps: PackedFloat32Array = [2.4, 2.9, 7.5, 2.8, 8.0]   ## высота уступов снизу вверх, м. До 3.4 — руками, выше — с верёвкой
@export_range(9.0, 18.0, 0.5) var wide := 14.0               ## радиус подножия, м
@export_range(2.4, 5.0, 0.1) var shelf := 3.8                ## ширина площадки там, где путь наверх, м
@export var stone := Color(0.60, 0.59, 0.60)                 ## камень
@export_range(0.0, 2.0, 0.1) var grass := 1.0                 ## травинки на площадках: 0 — нет, 2 — вдвое гуще
@export var tree := true                                     ## одинокое дерево на вершине
@export_range(0.0, 1.0, 0.05) var far_seen := 0.95            ## насколько проступает сквозь дальнюю дымку

@export_group("Наверху")
@export var glint := true                                    ## блеск над вершиной, пока сундук закрыт
@export var glint_color := Color(1.0, 0.84, 0.45)            ## его цвет
@export_range(0, 2) var chest := 2                           ## сундук: простой, железный или золотой
@export var umbrella := true                                 ## в сундуке зонтик, если своего ещё нет: на нём можно слететь вниз
@export_range(0.0, 800.0, 20.0) var view := 300.0            ## на сколько метров вокруг открывается карта (0 — не открывается)
