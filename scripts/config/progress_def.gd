class_name ProgressDef
extends Resource
## Развитие героя: очки за уровень, характеристики, умения, бестиарий. Файл: config/progress.tres

@export var enabled := true
@export_range(0, 10) var stat_points := 2      ## очков характеристик за уровень
@export_range(0, 5) var skill_points := 1      ## очков умений за уровень
@export var stats: Array[StatDef] = []
@export var skills: Array[SkillDef] = []

@export_group("Бестиарий")
## Убиваешь врагов одного вида — растёт знание о них: каждые kills_step убийств — ступень, за ступень
## больше урона по этому виду. Окно «Развитие» показывает список.
@export var bestiary := true
@export_range(1, 500) var kills_step := 25
@export_range(0.0, 0.5, 0.01) var bonus_step := 0.04   ## +4% урона по виду за ступень
@export_range(1, 20) var max_steps := 5

@export_group("Еженедельное (заготовка)")
## Номер недели считается по календарю; событие недели выбирается из списка по кругу. Пока события
## ничего не делают — сюда потом подключатся ночные охоты, мировые боссы и т. п.
@export var weekly := true
@export var weekly_events: Array[String] = ["Ночная охота", "Мировой босс", "Двойная добыча"]
