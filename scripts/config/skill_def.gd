class_name SkillDef
extends Resource
## Умение (окно «Развитие», K). Общие умения лежат в config/progress.tres, умения классов — в config/skills/<класс>.tres.
## Активное — на клавише, действие выбирается из списка; пассивное — постоянные прибавки за каждый ранг;
## улучшение — пассивный узел дерева, который усиливает другое умение (поле «Что усиливает»).
## Поля с «_rank» прибавляются за каждый ранг выше первого.

@export var id := "dash"                  ## уникальное имя латиницей: по нему хранится ранг в сохранении (не меняй у готовых)
@export var name := "Рывок"
@export_multiline var desc := ""
@export var icon: Texture2D               ## значок; пусто — берётся sprites/skills/<id>.png, у улучшений — значок того, что они усиливают
@export_range(1, 100) var need_level := 1 ## с какого уровня героя можно взять
@export_range(1, 20) var max_rank := 5
@export_range(0, 20) var start_rank := 0  ## сколько рангов есть сразу, бесплатно (первое умение класса — 1)

@export_group("Место в дереве")
@export var tree_pos := Vector2.ZERO      ## столбец и строка в дереве класса (можно дробные: 1.5)
@export var needs: Array[String] = []     ## id узлов, от которых идёт линия: нужно изучить ЛЮБОЙ из них (пусто — доступно сразу)
@export_range(1, 20) var needs_rank := 1  ## до какого ранга изучить этот узел

@export_group("Активное")
@export_enum("Пассивное", "Рывок", "Вихрь / волна вокруг", "Клич", "Удар перед собой", "Прыжок с ударом", "Стойкость", "Снаряд", "Телепорт", "Град по площади", "Скрыться", "Отскок с выстрелом", "Шаг за спину врагу") var action := 0
@export var key := ""                     ## своя клавиша: R, Q, B…; она важнее хотбара и обычных действий. Пусто у умения класса — по порядку из game_config → «Умения и хотбар» → skill_keys
@export_range(0.0, 100.0, 1.0) var stamina := 15.0       ## выносливости за применение
@export_range(0.0, 200.0, 1.0) var mana := 0.0           ## маны за применение
@export_range(0.0, 120.0, 0.5) var cooldown := 7.0       ## перезарядка, с
@export_range(-10.0, 0.0, 0.1) var cooldown_rank := -0.6 ## перезарядка за ранг
@export_range(0.0, 5.0, 0.05) var power := 1.0           ## урон (× урона оружия в руке); у клича — прибавка урона (0.2 — +20%), у стойкости — доля урона, которую гасит
@export_range(0.0, 2.0, 0.01) var power_rank := 0.25
@export_range(0.0, 40.0, 0.1) var reach := 4.0           ## дальность: рывок, прыжок, телепорт, отскок, удар, как далеко падает град, где искать врага; у вихря, клича и стойкости — радиус, м
@export_range(0.0, 5.0, 0.05) var reach_rank := 0.5
@export_range(0.0, 15.0, 0.1) var radius := 2.5          ## прыжок и град — радиус удара; скрыться — радиус дыма, м
@export_range(0.0, 3.0, 0.05) var radius_rank := 0.0
@export_range(0.0, 30.0, 0.5) var duration := 8.0        ## клич, стойкость, град, скрыться — сколько длится, с
@export_range(0.0, 10.0, 0.1) var duration_rank := 1.0
@export_range(0.0, 3.0, 0.05) var stun := 0.3            ## оглушение врагов, с
@export_range(0.0, 20.0, 0.5) var push := 6.0            ## отбрасывание
@export_enum("Без стихии:", "Огонь:fire", "Лёд:ice", "Яд:poison", "Молния:bolt", "Тьма:dark", "Искры:spark", "Кровь:blood", "Буря:storm") var elem := ""

@export_group("Снаряд, град, отскок")
@export var arrows := false               ## летят стрелы / ножи, а не шары (стрелы не тратятся)
@export_range(1, 40) var count := 1       ## сколько снарядов разом
@export_range(0.0, 1.0, 0.01) var spread := 0.12         ## угол между снарядами, рад
@export_range(4.0, 60.0, 1.0) var speed := 20.0          ## скорость снаряда, м/с
@export_range(0, 10) var pierce := 0      ## сквозь скольких врагов пролетает
@export_range(0.1, 3.0, 0.05) var tick := 0.5            ## град: раз в сколько секунд бьёт по площади

@export_group("Пассивное (за ранг)")
@export var p_dmg := 0.0                  ## урон, доля (0.03 — +3%)
@export var p_armor := 0.0
@export var p_hp := 0.0
@export var p_crit := 0.0                 ## шанс крита, доля
@export var p_speed := 0.0                ## скорость, доля
@export var p_stamina := 0.0              ## восстановление выносливости, доля от обычного
@export var p_mana := 0.0                 ## запас маны
@export var p_mana_regen := 0.0           ## маны в секунду
@export var p_xp := 0.0                   ## опыт и золото, доля
@export var p_night := 0.0                ## урон по ночным теням, доля

@export_group("Улучшение другого умения (за ранг)")
@export var boosts := ""                  ## что усиливает: id умения (war_smash…); пусто — ничего
@export_range(-2.0, 5.0, 0.01) var b_power := 0.0
@export_range(-30.0, 30.0, 0.1) var b_cooldown := 0.0    ## секунд к перезарядке (−1 — быстрее на секунду)
@export_range(-50.0, 50.0, 1.0) var b_cost := 0.0        ## к цене (выносливости или маны; −2 — дешевле на 2)
@export_range(-10.0, 20.0, 0.1) var b_reach := 0.0
@export_range(-5.0, 10.0, 0.1) var b_radius := 0.0
@export_range(-10.0, 20.0, 0.1) var b_duration := 0.0
@export_range(-2.0, 5.0, 0.05) var b_stun := 0.0
@export_range(0, 20) var b_count := 0                    ## ещё снарядов
@export_range(0, 10) var b_pierce := 0
@export_range(0, 5) var b_repeat := 0                    ## умение срабатывает ещё раз само (через skill_repeat_delay)
@export_range(0.0, 1.0, 0.01) var b_heal := 0.0          ## при применении лечит, доля здоровья
@export_enum("Не менять:", "Огонь:fire", "Лёд:ice", "Яд:poison", "Молния:bolt", "Тьма:dark", "Искры:spark", "Кровь:blood", "Буря:storm") var b_elem := ""
