@tool
class_name FairyTreeDef
extends TreeDef
## СКАЗОЧНОЕ РАСТЕНИЕ: дерево, куст или гриб для аниме-вида. Собирать удобно в игре: P → «Мир» → «Земля» → «★ Деревья и кусты».
## Файлы — в res://config/fairy_trees/. Где растёт — lands. Поля старых деревьев из кубиков (TreeDef) здесь не действуют.

@export_group("Что это")
@export_enum("Дерево", "Куст", "Гриб") var plant := 0
@export_range(0.3, 40.0, 0.1) var tall := 8.0              ## высота, м
@export_range(0.0, 0.6, 0.05) var vary := 0.2               ## насколько они разного роста: 0 — все одинаковые

@export_group("Ствол")
@export_enum("Прямой", "Изогнутый", "Штопор", "Косичка", "Развилка", "Несколько стволов") var trunk := 1
@export_range(0.0, 3.0, 0.05) var trunk_bend := 0.6         ## как сильно изогнут
@export_range(0.3, 3.0, 0.05) var trunk_thick := 1.0        ## толщина
@export_range(0.0, 1.0, 0.05) var veins := 0.5              ## борозды: 0 — ствол гладкий, 1 — свит из толстых жил
@export_range(0.0, 3.0, 0.05) var root_big := 1.0           ## корни: 0 — нет, 3 — огромные
@export_range(0, 4) var boughs := 0                          ## толстых голых сучьев под кроной
@export var bark_a := Color(0.62, 0.44, 0.33)               ## кора на свету
@export var bark_b := Color(0.36, 0.22, 0.24)               ## кора внизу и в тени
@export_range(0.0, 1.0, 0.05) var twigs := 0.0              ## тонкие веточки в листве: 0 — не видно, 1 — много
@export var twig_color := Color(0.62, 0.33, 0.28)           ## их цвет
@export_range(0.0, 1.0, 0.05) var moss := 0.2               ## мох на стволе
@export var moss_color := Color(0.5, 0.7, 0.28)             ## цвет мха

@export_group("Крона")
@export_enum("Облако", "Шар", "Ёлка", "Зонтик", "Плакучая", "Подушки", "Сердце", "Полумесяц", "Завиток", "Купола", "Подушки на ветках") var crown_form := 0
@export_range(0.15, 2.0, 0.01) var crown_wide := 0.8        ## ширина (1 — как высота дерева)
@export_range(0.15, 1.0, 0.01) var crown_tall := 0.6        ## какую часть высоты занимает крона
@export_range(1, 30) var puffs := 9                         ## из скольких комков она собрана
@export_range(0.4, 2.0, 0.05) var puff_big := 1.0           ## размер комков
@export_range(0.0, 1.0, 0.05) var clumps := 0.15             ## видны отдельные облачка: 0 — крона единая, 1 — каждый комок сам по себе
@export_range(0.0, 1.0, 0.05) var airy := 0.4                ## просветы: 0 — крона сплошная, 1 — сквозь неё видно небо и ветви
@export_range(0.0, 1.0, 0.05) var ragged := 0.3             ## неровная: 0 — гладкая, 1 — лохматая
@export_range(0.0, 1.0, 0.05) var hang := 0.0               ## свисающие пряди

@export_group("Листва")
@export_enum("Круглые", "Острые", "Кленовые", "Гинкго", "Сердечки", "Лепестки", "Иголки") var leaf_form := 0
@export_range(0.2, 3.0, 0.05) var leaf_big := 1.0           ## размер листьев
@export_range(0.2, 2.5, 0.05) var fluffy := 1.0             ## пышность: чем больше, тем гуще и тяжелее
@export var leaf_pic: Texture2D                             ## своя картинка пучка листьев (PNG с прозрачностью, серая — цвет даст дерево)
@export_range(0.0, 1.0, 0.05) var leaf_pic_own := 0.0       ## 0 — цвет дерева, 1 — цвета самой картинки

@export_group("Цвет листвы")
@export var leaf_light := Color(0.78, 0.9, 0.36)            ## на солнце
@export var leaf_mid := Color(0.42, 0.72, 0.3)              ## основной
@export var leaf_dark := Color(0.14, 0.42, 0.36)            ## в тени
@export var leaf_two := Color(0.95, 0.85, 0.4)              ## второй цвет
@export_range(0.0, 1.0, 0.05) var leaf_two_part := 0.0      ## сколько второго цвета
@export_enum("Комками", "С макушки", "Снизу") var leaf_two_how := 0
@export_range(0.0, 2.0, 0.05) var leaf_glow := 0.0          ## листва светится сама

@export_group("Украшения")
@export_enum("Нет", "Цветы", "Ягоды", "Яблоки", "Фонарики", "Звёздочки") var decor := 0
@export_range(1, 80) var decor_many := 16                   ## сколько
@export_range(0.2, 3.0, 0.05) var decor_big := 1.0          ## размер
@export var decor_color := Color(1.0, 0.62, 0.74)           ## цвет
@export_range(0.0, 4.0, 0.1) var decor_glow := 0.0          ## светятся

@export_group("Гриб")
@export var spots := true                                   ## пятнышки на шляпке
@export var spots_color := Color(1.0, 0.96, 0.88)

@export_group("Сбить гриб")
@export_range(0.0, 300.0, 1.0) var hp := 20.0              ## здоровье: бьют чем угодно, хоть кулаками. 0 — просто украшение
@export var gives := "mushroom"                             ## что высыпается: id из config/materials. Пусто — ничего
@export var gives_count := Vector2i(2, 4)                   ## сколько, от и до
@export_range(0, 100) var regrow := 3                       ## через сколько рассветов вырастет снова (0 — никогда)

@export_group("Где растёт")
@export var lands: PackedStringArray = []                   ## биомы (id из config/surface_biomes). Пусто — нигде, только в редакторе
@export_range(0.0, 60.0, 0.1) var often := 4.0              ## сколько на гектар (100×100 м)

func _init() -> void:
	title = "Дерево"

## поля, от которых зависит только краска: сетку пересобирать не надо
const PAINT := ["leaf_light", "leaf_mid", "leaf_dark", "leaf_two", "leaf_glow", "decor_color", "decor_glow", "moss", "moss_color", "leaf_pic_own"]
