@tool
class_name WorldDef
extends Resource
## НАДМИР — открытая поверхность над подземельями (res://config/world.tres).
## Деревня с таверной в середине, вокруг биомы из шумов, входы в пещеры = наши подземелья (LocationDef).
## Герой там постоянный: уровень, вещи и реликвии сохраняются между спусками (у каждого класса свой герой).

@export var enabled := true                               ## выкл — старая схема: окно «В путь» сразу в подземелье
@export var world_seed := 0                               ## 0 — у каждого нового героя свой мир; число — один мир для всех

@export_group("Рельеф")
@export_range(0.005, 0.2, 0.005) var height_freq := 0.06  ## частота шума высот: больше — мельче холмы
@export_range(0.005, 0.2, 0.005) var biome_freq := 0.045  ## частота шума биомов: больше — мельче пятна
@export_range(2, 16) var village_radius := 7              ## ровная площадь деревни, клеток (клетка 2 м)
@export_range(0.0, 30.0, 0.5) var edge_rise := 9.0        ## насколько земля поднимается к краю карты (горы по краю), м
@export_range(1, 12) var edge_width := 6                  ## ширина подъёма у края, клеток
## самый большой перепад между соседними клетками, м. До 1 м — запрыгиваешь сам; больше — обрывы, им ставятся лестницы
@export_range(0.5, 6.0, 0.5) var max_step := 1.0

@export_group("Биомы")
@export var biomes: Array[SurfaceBiomeDef] = []

@export_group("Пещеры")
## какие подземелья стоят входами на поверхности (пусто — все из config/locations)
@export var caves: Array[LocationDef] = []
@export_range(6, 40) var cave_min_dist := 12              ## входы не ближе этого к деревне и друг к другу, клеток
@export_range(1, 6) var levels_per_tier := 2              ## рекомендуемый уровень героя: 1 + tier × это

@export_group("Небо и свет")
@export var sky_top := Color(0.32, 0.52, 0.85)
@export var sky_horizon := Color(0.72, 0.8, 0.9)
@export var fog_color := Color(0.7, 0.78, 0.88)
@export_range(0.0, 0.05, 0.001) var fog_density := 0.004
@export_range(0.0, 3.0, 0.05) var sun_energy := 1.1
@export var sun_color := Color(1.0, 0.95, 0.85)
@export_range(5.0, 90.0, 1.0) var sun_height_deg := 50.0
@export_range(0.0, 2.0, 0.05) var ambient := 0.6

@export_group("Смерть в пещере")
## умерла в пещере — просыпаешься в таверне: уровень и надетое остаются
@export_range(0.0, 1.0, 0.05) var death_gold_loss := 0.3  ## доля золота, которая теряется
@export var death_lose_backpack := true                   ## рюкзак (всё, кроме хотбара) пропадает
@export_range(0, 200) var rest_cost := 10                 ## отдых в таверне (полное здоровье и мана), золото

@export_group("Квесты")
@export_range(1, 6) var quests_offered := 3               ## сколько заданий висит на доске в таверне
@export_range(1, 5) var quests_active := 2                ## сколько можно взять одновременно
@export_range(2, 30) var hunt_min := 5                    ## «Охота»: убить от…
@export_range(2, 40) var hunt_max := 9                    ## …до стольких врагов одного вида
@export_range(0, 500) var gold_per_quest := 40            ## награда золотом (× сложность)
@export_range(0, 500) var xp_per_quest := 30              ## награда опытом (× сложность)
