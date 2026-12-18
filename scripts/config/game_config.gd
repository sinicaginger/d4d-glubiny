@tool
class_name GameConfig
extends Resource
## ВСЕ НАСТРОЙКИ ИГРЫ. Открой res://config/game_config.tres — всё правится в инспекторе.

@export_group("Герой")
@export var move_speed := 4.3
@export var sprint_mult := 1.55
@export var sprint_cost := 13.0                  ## выносливость в секунду бега
@export var base_hp := 30.0
@export var max_stamina := 100.0
@export var stamina_regen := 15.0
@export var base_mana := 40.0
@export var mana_regen := 3.0
@export var mouse_sensitivity := 0.0022
@export var start_gold := 40

@export_group("Сложность")
@export_range(0.1, 5.0, 0.05) var enemy_hp_mult := 1.0
@export_range(0.1, 5.0, 0.05) var enemy_damage_mult := 1.25
@export_range(0.1, 3.0, 0.05) var enemy_speed_mult := 1.1
@export_range(0.0, 1.0, 0.01) var enemy_hp_per_floor := 0.22      ## +22% здоровья врагов за этаж
@export_range(0.0, 1.0, 0.01) var enemy_damage_per_floor := 0.15
@export_range(0.0, 5.0, 0.05) var gold_mult := 1.0
@export var compass_after_sec := 50.0             ## через сколько секунд на этаже появляется компас
@export var hunters := true                       ## стаи охотников, если долго бродишь

@export_group("Разрушаемые стены")
@export var destructible_walls := true            ## стены из вокселей можно разбивать
@export_range(0.1, 2.0, 0.05) var voxel_size := 0.5   ## размер вокселя, м (клетка = 2 м)
@export_range(0.1, 2.0, 0.05) var melee_dig_radius := 0.55   ## сколько выбивает удар оружием
@export_range(0.1, 3.0, 0.05) var kick_dig_radius := 0.7
@export_range(0.1, 4.0, 0.05) var blast_dig_radius := 1.4    ## взрывы
@export_range(0.1, 1.0, 0.05) var open_at := 0.45             ## доля выбитой стены, после которой клетка становится проходом
@export var debris := true                         ## разлетающиеся кубики

@export_group("Содержимое")
@export var classes: Array[HeroClassDef] = []
@export var biomes: Array[BiomeDef] = []
@export var enemies: Array[EnemyDef] = []
@export var locations: Array[LocationDef] = []
## все улучшения (торговцы в таверне берут из своих списков, а этот нужен для сохранения)
@export var perks: Array[PerkDef] = []
