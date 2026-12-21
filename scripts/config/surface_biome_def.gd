@tool
class_name SurfaceBiomeDef
extends Resource
## Биом НАДМИРА (поверхности): луга, лес, скалы… Список — в res://config/world.tres → biomes.
## Где какой биом, решает шум «карта биомов»: значение шума делится на равные доли по списку
## (с учётом веса), у деревни всегда первый биом списка.

@export var id := "meadow"
@export var title := "Луга"
@export_range(0.0, 10.0, 0.1) var weight := 1.0          ## доля карты (относительно других биомов)

@export_group("Цвета")
@export var grass_color := Color(0.33, 0.55, 0.22)        ## верх клеток (трава, мох, камень)
@export var cliff_color := Color(0.42, 0.33, 0.24)        ## бока уступов и обрывов
@export var trunk_color := Color(0.36, 0.24, 0.14)        ## стволы деревьев
@export var leaf_color := Color(0.22, 0.45, 0.18)         ## кроны

@export_group("Атмосфера")
## поверх суток: множители, белый / 1 — без изменений. Переход между землями плавный
@export var fog_tint := Color(1, 1, 1)                    ## оттенок тумана
@export_range(0.0, 8.0, 0.05) var fog_density_mul := 1.0  ## гуще / реже туман
@export var sky_tint := Color(1, 1, 1)                    ## оттенок неба
@export var light_tint := Color(1, 1, 1)                  ## оттенок солнца и рассеянного света
@export_range(0.0, 3.0, 0.05) var light_mul := 1.0        ## ярче / темнее

@export_group("Рельеф")
@export_range(-10.0, 20.0, 0.5) var base_height := 0.0    ## средняя высота земли, м
@export_range(0.0, 20.0, 0.5) var hill_height := 2.0      ## размах холмов, м (± от средней)
## шаг высоты: 0.5 — плавные склоны (заходишь пешком), 2–4 — террасы с обрывами (обрывы получают лестницы)
@export_range(0.5, 6.0, 0.5) var terrace := 0.5
## перепад между соседними клетками в этом биоме, м (0 — как max_step мира). 3–6 — обрывы и скалы
@export_range(0.0, 8.0, 0.5) var max_step := 0.0

@export_group("Наполнение")
@export_range(0.0, 0.5, 0.01) var tree_chance := 0.03     ## доля клеток с деревом
@export_range(0.0, 0.5, 0.01) var boulder_chance := 0.0   ## доля клеток с валуном
@export_range(0.0, 0.5, 0.005) var flowers := 0.03         ## цветы (вблизи): доля мест
@export_range(0.0, 0.5, 0.005) var grass_tufts := 0.06     ## пучки травы (вблизи): доля мест
@export var mobs: Array[String] = ["rat", "slime"]        ## id врагов из config/enemies (повтор = чаще)
@export_range(0, 20) var packs := 4                       ## стай на биом за один выход на поверхность
@export_range(0, 10) var danger := 0                      ## сила врагов: как на этаже 1 + danger

@export_group("Большие деревья")
## какие породы растут в этом биоме (можно несколько). Ничего не отмечено — как в world.tres (big_tree_kind)
@export_flags("Дуб", "Сосна", "Ива", "Сакура", "Зонтичное", "Древо-великан", "Берёза") var big_tree_kinds := 0
@export_range(0.0, 3.0, 0.05) var big_tree_density := 1.0  ## гуще / реже, чем в среднем по миру (0 — больших деревьев нет)
## свои цвета породы: сакура розовая, берёза белая, сосна тёмная… Выключено — кора и листва из цветов биома
@export var big_tree_natural := true
@export var big_tree_leaf := Color(0, 0, 0, 0)            ## листва больших деревьев (прозрачный — по породе / цвет крон)
@export var big_tree_leaf2 := Color(0, 0, 0, 0)           ## второй цвет листвы, пятнами (прозрачный — светлее основного)
@export var big_tree_bark := Color(0, 0, 0, 0)            ## кора (прозрачный — по породе / цвет стволов)
