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
@export var start_arrows := 30                    ## стрел в колчане у лучника/на старте с луком

@export_group("Движение и падения")
@export var gravity := 20.0
@export var jump_velocity := 6.6                  ## прыжок ≈ 1.1 м — хватает, чтобы залезть на уступ в 1 м
@export var step_height := 0.65                   ## на такие ступеньки герой заходит сам
@export var climb_speed := 3.2                    ## скорость на лестницах и лианах
@export var fall_safe_height := 3.2               ## падение выше этого — урон
@export var fall_damage_per_m := 7.5              ## урон за каждый метр сверх безопасного
@export var water_breaks_fall := true             ## в воду можно прыгать с любой высоты

@export_group("Интерфейс")
@export var text_popups := false                  ## всплывающие надписи («+золото», «блок», «пусто»…)
@export var damage_numbers := false               ## цифры урона над врагами
@export var world_labels := false                 ## надписи над предметами, люком, торговцем
@export var show_hotbar := false                  ## ряд слотов 1-6 внизу экрана (клавиши 1-6 работают всегда)

@export_group("Сложность")
@export_range(0.1, 5.0, 0.05) var enemy_hp_mult := 1.0
@export_range(0.1, 5.0, 0.05) var enemy_damage_mult := 1.25
@export_range(0.1, 3.0, 0.05) var enemy_speed_mult := 1.1
@export_range(0.0, 1.0, 0.01) var enemy_hp_per_floor := 0.22      ## +22% здоровья врагов за этаж
@export_range(0.0, 1.0, 0.01) var enemy_damage_per_floor := 0.15
@export_range(0.0, 5.0, 0.05) var gold_mult := 1.0
@export var compass_after_sec := 50.0             ## через сколько секунд на этаже появляется компас
@export var hunters := true                       ## стаи охотников, если долго бродишь

@export_group("Темп и враги")
## Комната получает бюджет угрозы: base + per_floor × этаж. Враг стоит своё threat (крыса 1, огр 6).
@export_range(0, 30) var room_budget_base := 3
@export_range(0.0, 5.0, 0.1) var room_budget_per_floor := 1.0
@export_range(0, 12) var max_bodies_per_room := 6          ## больше врагов в одной комнате не будет
@export_range(0.0, 0.9, 0.05) var quiet_room_share := 0.35 ## доля тихих комнат (без врагов, только находки)
@export_range(0, 60) var min_enemies := 10                 ## меньше врагов на этаже не будет (+1 за этаж): тихие комнаты оживут
@export_range(1, 4) var max_ranged_per_room := 1           ## стрелков и колдунов в одной комнате (с 5-го этажа +1)
@export_range(1, 4) var max_attackers := 2                 ## сколько врагов бьют одновременно, остальные ждут
@export_range(0, 3) var max_shooters := 1                  ## сколько стрелков стреляют одновременно
@export var exit_key := true                       ## люк заперт, пока не убит страж выхода (он носит ключ)
@export var hunt_after_sec := 240.0                ## охота выходит, если пробыл на этаже дольше (один раз за этаж)
@export_range(0, 8) var hunt_size := 3
@export_range(10, 200) var max_alive := 40         ## потолок живых врагов на этаже (призыв и охота не превысят)

@export_group("Удар")
@export var hitstop := true                               ## короткое замедление при попадании (выключи — не будет совсем)
@export_range(0.0, 3.0, 0.05) var hitstop_length := 1.0   ## длительность: 1 — около 0.05 с, 0.5 — вдвое короче
@export_range(0.01, 1.0, 0.01) var hitstop_speed := 0.08  ## скорость игры во время замедления (1 — без замедления)

@export_group("Разрушаемые стены")
@export var destructible_walls := true            ## стены из вокселей можно разбивать
@export_range(0.1, 2.0, 0.05) var voxel_size := 0.5   ## размер вокселя, м (клетка = 2 м)
@export_range(0.1, 2.0, 0.05) var melee_dig_radius := 0.55   ## сколько выбивает удар оружием
@export_range(0.1, 3.0, 0.05) var kick_dig_radius := 0.7
@export_range(0.1, 4.0, 0.05) var blast_dig_radius := 1.4    ## взрывы
@export_range(0.1, 1.0, 0.05) var open_at := 0.45             ## доля выбитой стены, после которой клетка становится проходом
@export var debris := true                         ## разлетающиеся кубики

@export_group("Генерация уровней")
@export_range(1, 4) var zones := 3                  ## ярусов на этаже: чем дальше от старта, тем ниже ярус
@export_range(2.0, 8.0, 0.5) var zone_drop := 4.5   ## высота яруса, м (атриум — нижний зал на ярус ниже балкона)
@export_range(2, 6) var flight_cells := 3           ## длина лестницы на один ярус, в клетках по 2 м (3 клетки и 4.5 м — уклон 37°, круче 45° герой не зайдёт)
@export var rooms_per_floor := 9                  ## сколько комнат на этаже (плюс коридоры)
@export_range(0.0, 1.0, 0.05) var tunnel_trap_chance := 0.35   ## шанс сюрприза в коридоре (ловушка, лужа, обвал)

@export_group("Содержимое")
@export var classes: Array[HeroClassDef] = []
@export var biomes: Array[BiomeDef] = []
@export var enemies: Array[EnemyDef] = []
@export var locations: Array[LocationDef] = []
## все улучшения (торговцы в таверне берут из своих списков, а этот нужен для сохранения)
@export var perks: Array[PerkDef] = []
## каталог комнат: из них собирается каждый этаж (вес, биомы, с какого этажа)
@export var rooms: Array[RoomDef] = []
