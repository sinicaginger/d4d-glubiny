@tool
class_name CreatureDef
extends Resource
## СУЩЕСТВО, с которым можно подружиться. Файлы — в res://config/creatures/ (берутся все). Нужно ещё одно — продублируй файл,
## поменяй id, имя, облик и цвета. Своя модель из MagicaVoxel: поле own_vox, заготовки лежат в models/creatures/_templates.

@export var enabled := true                                 ## встречается в мире
@export var id := "puhl"                                    ## латиницей, уникально: по нему хранится дружба
@export var title := "Пухль"                                ## имя вида
@export_multiline var about := ""                           ## строчка в альбоме, когда уже подружились
@export_range(0.0, 10.0, 0.5) var often := 3.0              ## как часто встречается рядом с другими
@export_range(0.02, 1.0, 0.02) var seldom := 1.0            ## редкость: на какой доле подходящих участков живёт на самом деле (1 — на всех, что ему выпали)
@export var group := Vector2i(1, 2)                         ## сколько их рядом: от и до

@export_group("Где и когда")
@export_enum("Где угодно", "Открытый луг", "Под деревьями", "У воды", "У камней") var place := 0
@export_enum("Всегда", "Днём", "Ночью", "На рассвете и закате", "В дождь") var time := 0   ## погода выключена — «В дождь» значит на рассвете и закате
## в каких биомах (перетащи файлы из config/surface_biomes); пусто — в любых, кроме песков и снегов
@export var biomes: Array[SurfaceBiomeDef] = []

@export_group("Повадки")
## Пугливое убегает. Любопытное подходит само, если стоять или сидеть тихо. Упрямое бодается: увернись или закройся щитом, и оно тебя зауважает
@export_enum("Пугливое", "Любопытное", "Упрямое") var temper := 0
@export_range(2.0, 30.0, 0.5) var shy := 11.0               ## с какого расстояния замечает, м
@export_range(0.3, 6.0, 0.1) var nerve := 1.6               ## сколько секунд терпит, пока идёшь к нему в полный рост
@export_range(0.3, 4.0, 0.1) var walk := 1.0                ## бродит, м/с
@export_range(1.0, 15.0, 0.5) var run := 6.0                ## убегает, м/с
@export_range(0.0, 3.0, 0.1) var hover := 0.0               ## парит над землёй, м (0 — прыгает)

@export_group("Знакомство")
@export var likes: Array[String] = ["bilberry"]             ## любимое угощение: id из config/materials. Чужое тоже возьмёт, но поймать момент будет труднее
@export var no_food := false                                ## подружится и без угощения: просто подойди и нажми E. С любимым угощением — легче
@export_range(1, 5) var hits := 2                           ## сколько раз поймать момент
@export_range(0.4, 3.0, 0.05) var ring_time := 1.4          ## за сколько секунд сходится кольцо
@export_range(0.04, 0.4, 0.01) var ring_band := 0.17        ## ширина золотого кольца (доля)

@export_group("Помощь в дороге")
@export_enum("Нет", "Легче бежать", "Легче плыть", "Легче лезть", "Несёт часть груза", "Находит растения и тайники", "Светит", "Греет", "Освежает", "Лечит") var help := 0
@export_range(0.0, 1.0, 0.05) var help_power := 0.3         ## сила помощи: доля сил или груза; для света, тепла и лечения — как сильно
@export_range(0.0, 2.0, 0.05) var light := 0.0              ## светится сам и освещает всё вокруг, и дикий тоже (0 — нет). Днём слабее

@export_group("Помощь в бою")
@export_range(0.2, 4.0, 0.05) var hp := 1.0                 ## запас HP: во столько раз больше или меньше обычного для друзей
@export_range(0.0, 2.0, 0.05) var fight := 0.2              ## удар, доля от удара твоего оружия (0 — в драку не лезет)
@export_range(0.5, 10.0, 0.1) var fight_every := 2.5        ## раз в сколько секунд
@export_enum("Обычный", "Огонь", "Лёд", "Яд", "Молния") var element := 0
@export_range(0.0, 3.0, 0.1) var stun := 0.0                ## оглушает, с

@export_group("Облик")
@export_enum("Пушистый шар", "Листоухий", "Капля", "Рогатый", "Крылатый", "Тучка", "Плоский", "Снежный", "Парусник", "Овечка", "Ластоног", "Огонёк") var form := 0
@export_range(0.4, 3.0, 0.05) var size := 1.0
@export var coat := Color(0.95, 0.86, 0.7)                  ## шёрстка
@export var stripe := Color(0.8, 0.62, 0.42)                ## полосы и пятна
@export var belly := Color(1.0, 0.97, 0.9)                  ## живот и мордочка
@export var accent := Color(0.95, 0.55, 0.5)                ## уши, щёки, кончики
@export var nose := Color(0.3, 0.22, 0.25)                  ## нос, рога
@export var paws := Color(0.7, 0.5, 0.36)                   ## лапы
@export var glow := Color(0.5, 0.95, 1.0)                   ## что светится
@export_range(0.0, 6.0, 0.1) var glow_power := 1.5

@export_subgroup("Редкий окрас")
@export var rare_coat := Color(0.6, 0.75, 1.0)
@export var rare_stripe := Color(0.4, 0.5, 0.85)
@export var rare_accent := Color(1.0, 0.85, 0.35)

@export_subgroup("Своя модель")
@export_file("*.vox") var own_vox := ""                     ## файл из models/creatures. Пусто — простая фигурка
@export_range(0.01, 0.2, 0.005) var own_voxel := 0.035      ## размер кубика, м. В имени файла важнее: puhl@25.vox — кубик 25 мм
