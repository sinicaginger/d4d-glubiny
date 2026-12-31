@tool
class_name MaterialDef
extends Resource
## МАТЕРИАЛ (ресурс): шкуры, травы, руда… Файлы — в res://config/materials/ (берутся все).
## Падает с врагов и/или лежит на земле надмира; задания «Принести» просят их в таверне.

@export var id := "herb"                                   ## латиницей, уникально
@export var title := "Трава"
@export_multiline var description := ""                    ## что это (видно в инвентаре)
@export var icon: Texture2D                                ## своя картинка 16×16 (пусто — встроенная иконка ниже)
@export_enum("clover", "mushroom", "gem", "horn", "skull", "heart", "eye", "orb", "coin", "book") var icon_name := "clover"
@export var tint := Color(1, 1, 1)                         ## окраска встроенной иконки (белый — как есть)
@export_range(1, 99) var stack := 20                       ## сколько помещается в одну ячейку
@export_range(0, 500) var value := 3                       ## цена, золото (за задание платят отдельно)

@export_group("С врагов")
@export var drop_from: Array[String] = []                  ## id врагов из config/enemies
@export_range(0.0, 1.0, 0.01) var drop_chance := 0.4       ## шанс выпасть с одного врага
@export var drop_count := Vector2i(1, 1)                   ## сколько штук за раз: от и до

@export_group("На земле (надмир)")
@export_range(0, 400) var gather_count := 0                ## сколько лежит по миру (0 — не лежит)
@export var gather_cluster := Vector2i(1, 1)               ## растут кучками: от и до штук рядом (1,1 — по одному)
@export_range(1, 4) var gather_cluster_r := 2              ## радиус кучки, клеток
## в каких биомах (перетащи файлы из config/surface_biomes); пусто — в любых
@export var gather_biomes: Array[SurfaceBiomeDef] = []
@export_range(0.0, 1.0, 0.01) var gather_from := 0.0       ## не ближе к дому, чем эта доля пути до края карты

@export_range(0.0, 1.0, 0.01) var gather_to := 1.0         ## и не дальше этой доли: растёт только в старых, ближних землях
@export var for_craft := false                             ## растёт, только пока в config/craft.tres включено wild_food
@export var newer := false       ## добавлено позже остальных: место на земле выбирается последним, прежние цветы и травы не сдвигаются
@export var where_text := ""                               ## где искать: видно в окне рецептов (пусто — сложится само из биомов и врагов)

@export_group("Растение (собирать на E)")
## как выглядит на земле: «Предмет» — лежит иконкой (как раньше); остальное — растение/камень из кубиков, собирается на E
@export_enum("Предмет", "Цветы", "Куст", "Гриб", "Кристаллы", "Пучок травы", "Камень с рудой", "Тыква на плетях") var plant := 0
@export var plant_color := Color(0.62, 0.36, 0.9)          ## цветы, ягоды, шляпка, кристалл, вкрапления руды
@export var plant_color2 := Color(0.25, 0.5, 0.18)         ## стебли, листья, ножка, камень
@export_range(0.2, 3.0, 0.05) var plant_size := 0.7        ## высота / ширина, м
@export_enum("Веточками", "Кактус из лепёшек", "Шар (как раньше)") var bush_form := 0   ## какой куст, если вид — «Куст» (и у кубиков, и у реалистичного)
@export_range(0.0, 1.0, 0.01) var plant_dots := 0.35       ## сколько цветов/ягод/пятен (куст, гриб, камень)
@export var plant_yield := Vector2i(1, 3)                  ## сколько даёт за один раз
## размер кубика: × размера кубика мира (look_voxel). 0.5 — мельче, аккуратнее для цветов
@export_range(0.25, 2.0, 0.25) var plant_voxel := 0.5

@export_subgroup("Реалистичный вид")
## работает с галочкой real в config/real_look.tres
@export_enum("По цвету", "Ромашка", "Колокольчик", "Пять лепестков") var real_flower := 0   ## какой цветок, если вид — «Цветы»
@export var real_center := Color(0.96, 0.76, 0.2)          ## середина цветка
@export var real_model: PackedScene                        ## своя модель (.glb или сцена) вместо нарисованного растения

@export_group("Съесть сырым")
## Всё по нулям — не едят. Едят правой кнопкой в рюкзаке, из руки левой кнопкой, а лечебное — ещё и клавишей H, когда нет зелий
@export_range(0.0, 1.0, 0.01) var eat_heal := 0.0          ## доля HP
@export_range(0.0, 100.0, 5.0) var eat_rest := 0.0         ## бодрость (из 100)
@export var eat_cool := false                              ## не страшна жара
@export var eat_warm := false                              ## не страшен мороз
@export_range(0.5, 30.0, 0.5) var eat_minutes := 3.0       ## сколько минут не страшны жара или мороз
@export var friends_love := false                          ## любимая еда всех друзей и диких существ

@export_group("Задания")
@export var quests := true                                 ## можно просить в заданиях «Принести»
@export var quest_amount := Vector2i(3, 8)                 ## сколько просят
@export_range(0.5, 5.0, 0.1) var quest_reward := 1.0       ## награда за задание (× обычной)
