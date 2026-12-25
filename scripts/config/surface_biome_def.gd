@tool
class_name SurfaceBiomeDef
extends Resource
## БИОМ НАДМИРА (поверхности): луга, холмы, пустыня, снега… Один файл — один биом: res://config/surface_biomes/*.tres.
## Как он выглядит, что на нём растёт, какой там климат и воздух — всё здесь и больше нигде.
## В мире есть ровно те биомы, у которых стоит enabled. Место им находится само: биом земли лежит на своей земле
## (config/zones/*.tres → biome), биом с patches — пятнами поверх земель, остальные занимают земли, чей биом выключен,
## а если таких нет — тоже ложатся пятнами. Включать и пробовать удобнее в игре: P → «Мир» → «Биомы».
## Новый биом: там же кнопка «Создать», или продублируй файл и поменяй id и title.
## (Биомы ПОДЗЕМЕЛИЙ — другое: BiomeDef, res://config/biomes.)

@export var enabled := true                               ## есть в мире. Выключен — его место занимают включённые
@export var id := "meadow"                                ## короткое имя латиницей, у каждого биома своё
@export var title := "Луга"                               ## название: видно в игре при входе в пятно и в проверке мира

@export_group("Пятнами поверх земель")
## лежит большими пятнами поверх любых земель. Так сделаны пустыня и снега, выбирать биом в земле для этого не нужно.
## Жаркие и холодные всегда в разных сторонах карты, у каждого сида — по-своему.
## Размер пятен — world.tres → «Биомы и земли»
@export var patches := false
@export_range(0.0, 0.5, 0.01) var share := 0.18            ## какую часть карты (дальше from_home) занимает
@export_range(0.0, 1.0, 0.01) var from_home := 0.24        ## не ближе к дому: доля пути до края карты

@export_group("Цвета")
@export var grass_color := Color(0.33, 0.55, 0.22)        ## верх клеток (трава, мох, камень)
@export var cliff_color := Color(0.42, 0.33, 0.24)        ## бока уступов и обрывов
## цвет берега у воды в этом биоме (альфа 0 — sand_color мира)
@export var beach_color := Color(1, 1, 1, 0)

@export_group("Климат")
## днём: 0 — обычно, 1 — пекло, −1 — мороз (0.5 — вдвое слабее). Скорости, урон и защита — world.tres → «Усталость, холод и жара».
## Работает в любом биоме: можно сделать холодной или жаркой любую землю
@export_range(-1.0, 1.0, 0.05) var climate := 0.0
@export_range(-1.0, 1.0, 0.05) var climate_night := 0.0   ## то же ночью (на рассвете и закате — посередине)
@export var enter_text := ""                               ## строка при входе в биом (пусто — без неё)
@export_range(0.0, 1.0, 0.05) var air := 0.0               ## снег или пыль в воздухе: сколько (0 — нет)
@export var air_color := Color(1, 1, 1, 0.9)
@export_range(0.01, 0.3, 0.005) var air_size := 0.05       ## размер кубика-снежинки, м
@export_range(0.0, 20.0, 0.1) var air_fall := 1.6          ## падает вниз, м/с
@export_range(0.0, 30.0, 0.1) var air_wind := 0.8          ## несёт ветром вбок, м/с

@export_group("Атмосфера")
## поверх суток (config/day_cycle.tres) и погоды: множители, белый / 1 — без изменений. Переход между биомами плавный.
## В пятне (patches) умножается ещё и атмосфера земли под ним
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
## сколько здесь скал и гор относительно мира (world.tres → «Скалы и горы»): 1 — как везде, 0 — открытая земля
@export_range(0.0, 1.0, 0.05) var cliffs_mul := 1.0

@export_group("Наполнение")
@export_range(0.0, 0.5, 0.01) var boulder_chance := 0.0   ## доля клеток с простым валуном-коробкой (свои камни — группа «Камни»)
@export_range(0.0, 0.5, 0.005) var flowers := 0.03         ## цветы (вблизи): доля мест
@export_range(0.0, 0.5, 0.005) var grass_tufts := 0.06     ## пучки травы (вблизи): доля мест
## растут ли здесь «общие» растения из config/materials (фиалки и т. п.). Выкл — только те, у кого этот биом в gather_biomes
@export var wild_plants := true

@export_group("Враги")
## Обычно здесь пусто: кто водится, решает земля (config/zones → mobs), уровень — расстояние от дома.
## Заполни, если в этом биоме свои враги (id из config/enemies, повтор = чаще)
@export var field_mobs: Array[String] = []                ## стаи на полях (пусто — враги земли)
@export var camp_kinds: Array[String] = []                ## лагеря и руины (пусто — враги земли)

@export_group("Деревья")
## какие деревья растут: перетащи файлы пород из res://config/trees (повтор = чаще). Пусто — деревьев нет
@export var trees: Array[TreeDef] = []
@export_range(0.0, 0.5, 0.005) var tree_chance := 0.03    ## доля клеток, где пробует вырасти дерево
## перекрасить все деревья биома в цвета ниже (выкл — у каждой породы свои; породы с biome_colors берут эти цвета всегда)
@export var tree_recolor := false
@export var tree_bark := Color(0.36, 0.24, 0.14)
@export var tree_leaf := Color(0.25, 0.55, 0.18)
@export var tree_leaf2 := Color(0.35, 0.66, 0.25)

@export_group("Камни")
## какие камни лежат: перетащи файлы из res://config/rocks (повтор = чаще). Пусто — только простые валуны (boulder_chance)
@export var rocks: Array[RockDef] = []
@export_range(0.0, 0.5, 0.005) var rock_chance := 0.02    ## доля клеток, где пробует лечь камень

@export_group("Гладкая земля")
## только для гладкой земли; общее для всех биомов — res://config/ground.tres. Пусто или 1 — как там
## сколько травинок: 0 — нет, 1 — полная густота. −1 — само: зелёный или бирюзовый grass_color — трава,
## песочный, белый и серый — голая земля этого цвета; grass_tufts 0 — без травинок
@export_range(-1.0, 1.0, 0.05) var blades := -1.0
@export_range(0.1, 4.0, 0.05) var blade_height := 1.0     ## во сколько раз трава выше общей
@export var blade_color := Color(1, 1, 1, 0)              ## цвет травинок; прозрачность — насколько он заменяет grass_color
@export var ground_tex: Texture2D                         ## своя текстура земли
@export var ground_normal: Texture2D                      ## её неровности (карта нормалей)
@export_range(0.0, 50.0, 0.1) var ground_size := 0.0      ## метров на картинку (0 — как в ground.tres)
@export_range(-1.0, 1.0, 0.05) var ground_own_color := -1.0   ## 0 — цвет биома, 1 — цвет картинки, −1 — как в ground.tres
@export var cliff_tex: Texture2D                          ## своя текстура скал
@export var cliff_normal: Texture2D
@export_range(0.0, 100.0, 0.1) var cliff_size := 0.0
@export_range(-1.0, 1.0, 0.05) var cliff_own_color := -1.0
