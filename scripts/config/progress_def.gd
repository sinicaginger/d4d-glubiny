class_name ProgressDef
extends Resource
## Развитие героя: очки за уровень, характеристики, умения, бестиарий. Файл: config/progress.tres

@export var enabled := true
@export_range(0, 10) var stat_points := 2      ## очков характеристик за уровень
@export_range(0, 5) var skill_points := 1      ## очков умений за уровень
@export var stats: Array[StatDef] = []
@export var skills: Array[SkillDef] = []       ## общие умения (есть у всех); умения классов — config/skills/<класс>.tres
@export_range(0, 5000, 5) var reset_gold := 0  ## сколько золота стоит «Сбросить умения» в окне (0 — бесплатно)
@export_range(0.1, 2.0, 0.05) var skill_repeat_delay := 0.4   ## через сколько секунд умение срабатывает повторно (улучшения с b_repeat)
@export_range(0.0, 1.0, 0.05) var skill_min_stamina := 0.5    ## какой доли цены по выносливости хватает, чтобы применить (как у удара: последний раз — в долг)

@export_group("Вид дерева")
@export var tree_cell := Vector2(140, 88)      ## шаг между узлами, px
@export_range(32.0, 96.0, 1.0) var tree_node := 56.0   ## размер узла, px
@export var tree_line := Color(1, 1, 1, 0.25)          ## линия: ещё не изучено
@export var tree_line_on := Color(1.0, 0.85, 0.45)     ## линия и рамка изученного
@export var tree_can := Color(0.6, 1.0, 0.65)          ## рамка узла, который можно взять сейчас

@export_group("Бестиарий")
## Убиваешь врагов одного вида — растёт знание о них: каждые kills_step убийств — ступень, за ступень
## больше урона по этому виду. Картинки и записи — в книге (клавиша — config/creatures.tres → key_album), список — в окне «Развитие».
@export var bestiary := true
@export_range(5.0, 60.0, 1.0) var meet_dist := 22.0      ## враг попадает в книгу, когда герой увидел его не дальше стольких метров
@export_range(1, 500) var kills_step := 25
@export_range(0.0, 0.5, 0.01) var bonus_step := 0.04   ## +4% урона по виду за ступень
@export_range(1, 20) var max_steps := 5

@export_group("Еженедельное (заготовка)")
## Номер недели считается по календарю; событие недели выбирается из списка по кругу. Пока события
## ничего не делают — сюда потом подключатся ночные охоты, мировые боссы и т. п.
@export var weekly := true
@export var weekly_events: Array[String] = ["Ночная охота", "Мировой босс", "Двойная добыча"]

@export_group("Скиллы: есть или нет")
## скиллы есть в игре. Выкл — нет значков, клавиш, дерева и общих умений в окне K и их прибавок; характеристики и бестиарий остаются.
## Изученное и очки не пропадают: вернёшь галочку — всё на месте
@export var skills_on := true
