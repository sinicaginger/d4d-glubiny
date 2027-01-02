@tool
class_name RavineDef
extends Resource
## РАСЩЕЛИНА НА ЛУГУ: узкая тёмная трещина в камне. Дна сверху не видно: брось вниз светящуюся палочку, и станет видно, что там.
## Спуск — на верёвке с любого края или по уступам с одного конца. Обратно без верёвки — по тем же уступам, руками.
## Файл — res://config/ravine.tres. Правки действуют сразу.

@export var enabled := true                                  ## расщелина есть в мире

@export_group("Где")
@export_range(60.0, 600.0, 10.0) var from_home := 120.0      ## не ближе к началу пути, м. Встаёт на ближайшем ровном месте
@export var from_cliff := Vector2(60, 160)                   ## если в мире есть утёс: от него не ближе и не дальше, м. С утёса её видно
@export var biomes: PackedStringArray = ["home", "meadow"]   ## на какой земле: id биомов из config/surface_biomes. Пусто — на любой
@export var on_map := true                                   ## видна на карте
@export var title := "Тихая расщелина"                       ## название на карте

@export_group("Какая она")
@export_range(6.0, 20.0, 0.5) var depth := 11.0              ## глубина, м
@export_range(3.4, 8.0, 0.1) var width := 4.6                ## ширина, м
@export_range(22.0, 50.0, 1.0) var length := 30.0            ## длина, м
@export_range(2.0, 3.1, 0.1) var step := 2.8                 ## высота уступов, м. До 3.1 — герой залезает руками и спрыгивает без вреда
@export var stone := Color(0.60, 0.59, 0.60)                 ## камень
@export var slabs := true                                    ## стоячие камни у края: по ним расщелину видно издалека
@export_range(0.0, 1.0, 0.05) var dark := 0.94               ## темнота внизу днём: 1 — без света не видно ничего, 0 — светло

@export_group("Внизу")
@export_range(0, 2) var chest := 2                           ## сундук: простой, железный или золотой
@export var glint := true                                    ## сундук блестит, когда рядом с ним упал свет
