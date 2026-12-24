@tool
class_name WorldDef
extends Resource
## НАДМИР — открытая поверхность над подземельями (res://config/world.tres).
## Деревня с таверной в середине, вокруг биомы из шумов, входы в пещеры = наши подземелья (LocationDef).
## Герой там постоянный: уровень, вещи и реликвии сохраняются между спусками (у каждого класса свой герой).

@export var enabled := true                               ## выкл — старая схема: окно «В путь» сразу в подземелье
@export var world_seed := 0                               ## 0 — у каждого нового героя свой мир; число — один мир для всех

@export_group("Рельеф")
@export_range(64, 512, 8) var size_cells := 320           ## сторона карты в клетках (клетка 2 м): 320 — 640 м
@export var scale_by_size := true   ## количество стай, лагерей, сундуков, вышек, святилищ, руин растёт с площадью карты
@export_range(64, 512, 8) var size_ref := 184   ## при какой стороне карты числа в этом файле — как написаны (больше карта — больше всего)
@export_range(0.005, 0.2, 0.005) var height_freq := 0.03  ## частота шума холмов: больше — мельче холмы
@export_range(0.002, 0.05, 0.001) var land_freq := 0.008  ## частота шума «больших форм» (долины и возвышенности)
@export_range(0.0, 30.0, 0.5) var land_height := 8.0      ## размах больших форм, м
@export_range(0.0, 3.0, 0.05) var detail_height := 0.5    ## мелкая рябь поверх холмов, м (даёт террасные ступеньки)
@export_range(0.005, 0.2, 0.005) var biome_freq := 0.02   ## частота шума биомов: больше — мельче пятна
@export_range(2, 16) var village_radius := 8              ## ровная площадь деревни, клеток (клетка 2 м)
@export_range(-5.0, 20.0, 0.5) var village_height := 3.0  ## высота площади деревни, м
@export_range(0.0, 30.0, 0.5) var edge_rise := 0.0        ## подъём земли к краю карты, м (0 — края нет, только дымка)
@export_range(1, 12) var edge_width := 6                  ## ширина подъёма у края, клеток
## самый большой перепад между соседними клетками, м. До 1 м — запрыгиваешь сам; больше — обрывы, им ставятся лестницы
@export_range(0.5, 6.0, 0.5) var max_step := 1.0

## Кочки на земле, как пол в пещерах: столбики выше-ниже на столько кубиков по шуму (ровного пола нет).
## −1 — как в пещерах (cave_gen.tres → floor_relief). Ходишь по гладкой земле, кочки — вид.
@export_range(-1, 4) var voxel_relief := -1
@export var relief_noise: FastNoiseLite   ## шум кочек (пусто — floor_noise из cave_gen.tres)

@export_group("Скалы и горы")
## сундуки на вершинах, куда пешком не дойти — только залезть по скале (game_config wall_climb). Лучшая добыча
@export_range(0, 20) var peak_chests := 4
## скальные обрывы: в части карты склоны становятся уступами с отвесными каменными стенами (цвет — cliff_color биома)
@export var cliffs := true
@export_range(0.0, 1.0, 0.01) var cliff_amount := 0.3     ## доля карты со скалами
@export_range(1.0, 12.0, 0.5) var cliff_height := 4.0     ## высота одного уступа (стены), м
@export_range(0.002, 0.08, 0.001) var cliff_freq := 0.025 ## размер скальных мест (меньше — крупнее)
## горы: большие подъёмы земли, всегда уступами с отвесными стенами
@export var mountains := true
@export_range(0.0, 1.0, 0.01) var mountain_amount := 0.14 ## доля карты под горами
@export_range(2.0, 60.0, 1.0) var mountain_height := 24.0 ## высота гор над землёй, м
@export_range(0.002, 0.05, 0.001) var mountain_freq := 0.01
@export_range(0.0, 60.0, 1.0) var cliff_free_radius := 26.0   ## у дома скал и гор нет (клеток)

@export_group("Деревня на горе (эксперимент)")
## Родная деревня стоит на плоской вершине горы, вниз ведёт дорога вокруг склона. Герой появляется на краю
## вершины лицом к миру, и сверху видно далеко. Галочка снята — мир ровно такой, как был.
## Новый мир создавать не нужно: поставь галочку, сохрани (Ctrl+S) — мир перестроится сам. Снимешь — всё вернётся
@export var hill_village := false
@export_range(8.0, 80.0, 1.0) var hill_height := 50.0     ## высота вершины над обычной землёй, м (горы вокруг — около mountain_height)
@export_range(11, 24) var hill_top := 13                  ## радиус плоской вершины, клеток (клетка 2 м; деревне нужно не меньше 11)
@export_range(6, 30) var hill_slope := 17                 ## ширина склона, клеток: меньше — круче и отвеснее, больше — пологая гора
@export_range(0.0, 12.0, 0.5) var hill_ledge := 5.0       ## высота уступов на склоне, м (0 — гладкий склон без стенок)
@export_range(4.0, 10.0, 0.5) var hill_path_width := 5.5  ## ширина дороги вниз, м
@export_range(0.4, 0.95, 0.05) var hill_path_turns := 0.7 ## сколько оборота вокруг горы делает дорога: больше — длиннее и положе
@export var hill_start_view := true                       ## появляться на краю вершины лицом к миру (выкл — на площади, как обычно)
@export_range(100.0, 1500.0, 10.0) var hill_view := 700.0 ## как далеко видно с высоты, м: дальше всё тает в дымке. Внизу дымка обычная
@export_range(0.0, 1.0, 0.05) var hill_haze := 0.45       ## сколько дымки между тобой и далью, если смотреть сверху (0 — воздух чистый, 1 — всё в голубой дымке)
@export var hill_sea := true                              ## вокруг карты море и берег, чтобы сверху не было видно обрезанного края мира
@export_range(4, 20) var hill_coast := 14                 ## ширина берега у края карты, клеток

@export_group("Вода")
@export_range(-10.0, 10.0, 0.25) var water_level := -2.5   ## ниже этой высоты — озёра
@export var water_color := Color(0.15, 0.45, 0.85)
@export var sand_color := Color(0.93, 0.82, 0.5)          ## берег: земля на 0.6 м выше воды и ниже
@export_range(0.0, 3.0, 0.1) var beach_height := 0.6

@export_group("Вид")
## подробность кусков 16×16 м по расстоянию (в кусках): ближе lod_near — кубики как в пещерах (look_voxel),
## до lod_mid — вдвое крупнее, до lod_far — вчетверо, дальше — в восемь раз
@export_range(0, 4) var lod_near := 1
@export_range(1, 8) var lod_mid := 3
@export_range(2, 16) var lod_far := 6
@export var flower_color := Color(1.0, 1.0, 0.97)         ## цветы на лугах
@export var flower_color_2 := Color(1.0, 0.86, 0.3)       ## каждый пятый цветок
@export var windmill := true                              ## мельница у деревни
@export_range(1, 4) var prop_voxel := 2                   ## кубики деревьев, домов, облаков: × look_voxel
@export_range(0, 60) var clouds := 26                     ## сколько облаков (0 — нет)
@export_range(-20.0, 120.0, 1.0) var cloud_height := 45.0 ## высота низа облаков, м
@export var anime_clouds := true                          ## пышные гладкие облака с плоским низом (выкл — облака из кубиков)
## Как стоят облака: кольцом вдали у горизонта вокруг героя (кольцо ходит за ним, до облаков не дойти — как небо)
## или россыпью над картой
@export_enum("Кольцом у горизонта", "Россыпью над картой") var cloud_layout := 0
@export_range(60.0, 1500.0, 10.0) var cloud_ring := 320.0  ## кольцо: ближний радиус, м (дальний — в 1.6 раза больше)
## гладкость облаков: граней по кругу у каждого шара (10 — угловатые, 16 — круглые, 24 — совсем гладкие, но тяжелее для видеокарты)
@export_range(6, 32) var cloud_detail := 16
@export_range(0.25, 1.0, 0.05) var cloud_detail_small := 0.5   ## мелкие бугры облаков — во столько раз проще (1 — как большие шары; меньше — быстрее)
@export_range(0.0, 40.0, 0.5) var cloud_speed := 6.0       ## как быстро плывут облака, м/с (0 — стоят)
@export_range(0.3, 3.0, 0.05) var cloud_size := 1.0       ## размер облаков
@export_range(0.0, 1.0, 0.05) var cloud_tower := 0.6      ## насколько облака растут вверх башнями (0 — плоские гряды)
@export var cloud_lit := Color(1.0, 1.0, 1.0)             ## сторона к солнцу
@export var cloud_shade := Color(0.6, 0.66, 0.9)          ## теневая сторона и низ (голубовато-сиреневый, как в аниме)
@export var cloud_warm := Color(1.0, 0.78, 0.7)           ## тёплый край на границе света и тени (персиковый)
@export_range(0.0, 1.0, 0.05) var cloud_warm_amount := 0.5 ## сколько тёплого края (0 — нет)
@export_range(0.1, 2.0, 0.05) var cloud_bright := 0.75    ## яркость освещённой стороны (меньше — видно больше оттенков, больше — белее)
@export_range(0.01, 0.6, 0.01) var cloud_soft := 0.1      ## мягкость границы света и тени (меньше — резче, «рисованнее»)
@export_range(0.0, 1.0, 0.05) var cloud_sun_tint := 0.3   ## сколько цвета солнца берут облака (0 — всегда белые, 1 — как земля)
@export_range(0, 40) var cirrus := 14                     ## тонкие перистые штрихи высоко в небе (0 — нет)
@export_range(0.0, 1.0, 0.05) var cirrus_alpha := 0.55    ## их прозрачность
## Реалистичнее (как Млечный путь — шумом): 0 у всех — прежние анимешные облака.
## Рецепт «почти настоящие»: cloud_realism 0.8, cloud_puff 0.6, cloud_erode 0.5, cloud_rim 0.6, cloud_under 0.5, cloud_soft 0.3
@export_range(0.0, 1.0, 0.05) var cloud_realism := 0.0    ## свет: 0 — две краски (аниме), 1 — плавный переход, как у настоящих
@export_range(0.0, 1.0, 0.05) var cloud_puff := 0.0       ## клубы по поверхности (шум светлее/темнее, «цветная капуста»)
@export_range(0.03, 1.0, 0.01) var cloud_puff_scale := 0.15   ## мельче/крупнее клубы (больше — мельче)
@export_range(0.0, 1.0, 0.05) var cloud_erode := 0.0      ## рваные, «рассыпающиеся» края (вместо гладких шаров)
@export_range(0.0, 1.0, 0.05) var cloud_rim := 0.0        ## серебристая кайма, когда солнце за облаком
@export_range(0.0, 1.0, 0.05) var cloud_under := 0.0      ## темнее брюхо облака (тяжёлое, дождевое)
## Облачный слой: тонкие облака по всему небу (рисуются шумом на куполе, за кучевыми, ничего не стоят по геометрии).
## Цвета — те же, что у облаков (cloud_lit / cloud_shade, по фазам суток), тают вместе с cloud_alpha фазы
@export_range(0.0, 1.0, 0.05) var sky_clouds := 0.0       ## сколько неба закрыто (0 — нет слоя)
@export_range(0.2, 4.0, 0.05) var sky_cloud_scale := 1.0  ## размер облаков слоя (больше — мельче)
@export_range(0.0, 10.0, 0.1) var sky_cloud_speed := 1.0  ## скорость ветра
@export_range(0.0, 360.0, 5.0) var sky_cloud_wind := 60.0 ## куда дует ветер, градусы
@export_range(0.02, 0.6, 0.01) var sky_cloud_soft := 0.2  ## мягкость краёв (меньше — чётче)
@export_range(0.0, 1.0, 0.05) var sky_cloud_alpha := 0.85 ## плотность (прозрачность) слоя
@export_range(0.0, 1.0, 0.05) var sky_cloud_shadow := 0.6 ## объём: тень на стороне от солнца
@export_range(0.0, 1.0, 0.05) var sky_cloud_stretch := 0.3    ## вытянуты по ветру (перистые полосы)

@export_group("Биомы")
## Биомы ЕСТЬ И В ЗЕМЛЯХ: у каждого файла config/zones/*.tres своё поле biome (вид этой земли) — открой землю,
## разверни biome. Этот список — только биомы «по шуму» для земель без своего биома.
## Враги на полях берутся из mobs ЗЕМЛИ (config/zones), а mobs биома — только для лагерей.
## Весь список: открой scripts/editor/check_world.gd → File → Run (в Output все земли, биомы и враги)
@export var biomes: Array[SurfaceBiomeDef] = []

@export_group("Жара и мороз")
## Большие биомы с климатом (пустыня, снега…) — файлы config/climates/*.tres, берутся все. Новый биом: продублируй файл
## и поменяй id. Галочка снята — их нет, мир как без них. Работает вместе с needs_enabled («Усталость и холод»). Тёплая одежда — config/clothes/*.tres
@export var climates_on := true
@export_range(0.002, 0.03, 0.001) var climate_freq := 0.006   ## размер пятен: меньше — крупнее биомы
@export_range(0, 1000, 10) var climate_min_cells := 300        ## пятна меньше этого (клеток) убираются
@export_range(0.0, 12.0, 0.5) var climate_blend := 4.0         ## граница рассыпается кубиками на столько метров (0 — ровная)
## Жара: полоска «Прохлада» убывает днём на солнце. Спасают зонтик, тень (скала, дом, крона дерева), вода, ночь
@export_range(0.0, 10.0, 0.1) var heat_rate := 1.2             ## убывает в секунду (из 100) при climate = 1
@export_range(0.0, 20.0, 0.1) var cool_rate := 5.0             ## возвращается в секунду в тени и вне жары
@export_range(0.0, 1.0, 0.05) var umbrella_shade := 1.0        ## сколько жары снимает зонтик (1 — всю)
@export var umbrella_auto := true                              ## в жару зонтик раскрывается сам, если выбран в хотбаре (выкл — держать правую кнопку)
@export var shade_works := true                                ## тень от скал, домов и деревьев спасает от жары
@export_range(0.0, 2.0, 0.05) var warm_in_heat := 0.5          ## в тёплой одежде жарче: на столько быстрее при полном комплекте
## Мороз: полоска «Тепло» убывает и днём. Спасают тёплая одежда (поле warm), огонь и дом
@export_range(0.0, 10.0, 0.1) var frost_rate := 1.2            ## убывает в секунду (из 100) при climate = −1
@export_range(0.0, 0.3, 0.01) var plain_warm := 0.05           ## сколько защищает от мороза каждая обычная вещь (голова, тело, ноги)
## Полоска на нуле: здоровье уходит
@export_range(0.0, 0.2, 0.005) var climate_damage := 0.015     ## доля здоровья в секунду (0 — без урона)
@export_range(0.0, 1.0, 0.05) var climate_min_hp := 0.0        ## ниже этой доли здоровья климат не опускает (0 — можно погибнуть)
@export_range(0, 3000, 50) var air_count := 900                ## кубиков снега и пыли вокруг камеры (меньше — быстрее)

@export_group("Открытый мир")
## родная деревня (старт) — в долях карты (0..1). Земли (config/zones) — кольцами вокруг неё во все стороны:
## чем дальше от дома, тем выше уровень. Идти можно куда угодно с самого начала
@export var home_pos := Vector2(0.5, 0.5)
@export_range(0.0, 0.5, 0.01) var land_warp := 0.14       ## неровность границ земель (0 — ровные кольца)
@export_range(0.5, 4.0, 0.1) var mob_density := 1.0       ## множитель стай во всех землях
@export_range(0.0, 0.5, 0.01) var elite_chance := 0.1     ## доля стай с элитным (крупнее, сильнее, больше золота и опыта)
@export var wizard_tower := true                          ## башня колдуна — одно из мест на карте (подземелье внутри)
@export_range(0.1, 1.0, 0.01) var wizard_ring := 0.62     ## на какой доле пути от дома до края стоит башня
## подземелье за дверью башни. Пусто — config/locations/wizard.tres
@export var final_location: LocationDef
@export_range(0, 10) var shards_needed := 0               ## осколков печати, чтобы открыть башню (0 — открыта всегда)

@export_group("День и ночь")
@export var day_night := true
## сутки: скорость дня и ночи, рассвет/день/закат/ночь — небо, туман, свет, солнце (пусто — config/day_cycle.tres)
@export var day_cycle: DayCycleDef
@export_range(0.0, 1.0, 0.01) var start_time := 0.3       ## время нового героя: 0 — полночь, 0.25 — рассвет, 0.5 — полдень
@export_range(0, 99) var torches_start := 8               ## факелов у нового героя (T — поставить; ещё — в сундуках)
@export var torch_color := Color(1.0, 0.68, 0.35)
@export_range(0.5, 6.0, 0.1) var torch_energy := 2.2
@export_range(2.0, 20.0, 0.5) var torch_range := 9.0
@export_range(0, 10) var campfire_cost := 2               ## C — сложить костёр за столько факелов. У костра E — отдых, ночью — до утра

@export_group("Пещеры")
## какие подземелья стоят входами на поверхности (пусто — все из config/locations)
@export var caves: Array[LocationDef] = []
@export_range(6, 80) var cave_min_dist := 34              ## входы не ближе этого к деревне и друг к другу, клеток
@export_range(1, 6) var levels_per_tier := 2              ## рекомендуемый уровень героя: 1 + tier × это
## Вход — проём прямо в скале. Стоит у подножия настоящей скалы или горы, если она есть поблизости;
## скала вокруг проёма достраивается из той же земли (цвет камня — cliff_color биома)
@export_range(0.0, 10.0, 0.5) var cave_seek_cliff := 4.0  ## насколько вход тянется к настоящим скалам (0 — ставится где придётся)
@export_range(6.0, 24.0, 0.5) var cave_rock_height := 9.0 ## высота скалы у входа, м (природная выше — остаётся выше)
@export_range(12.0, 40.0, 1.0) var cave_rock_width := 24.0 ## ширина этой скалы, м
@export_range(2.2, 3.6, 0.1) var cave_mouth_width := 3.0  ## ширина проёма, м
@export_range(2.4, 5.0, 0.1) var cave_mouth_height := 3.0 ## высота проёма, м
@export var cave_torch := true                            ## факел у входа

@export_group("Небо и свет")
## Вид надмира — сцена (по умолчанию scenes/surface_look.tscn): окружение, размытие, солнце, камера.
## Задана — поля неба, дымки, солнца и ambient ниже не используются. Пусто — всё собирается из полей ниже.
@export var look_scene: PackedScene
@export_subgroup("Только если look_scene пусто")
## Пока look_scene задана, поля ниже НЕ действуют: небо — config/surface_env.tres → Sky → Sky Material
## (Sky Top Color, Sky Horizon Color), дымка и ambient — там же, солнце — узел Sun в scenes/surface_look.tscn.
@export var sky_top := Color(0.05, 0.3, 0.95)
@export var sky_horizon := Color(0.45, 0.7, 1.0)
@export var fog_color := Color(0.6, 0.75, 1.0)
@export_range(0.0, 0.05, 0.001) var fog_density := 0.0012
@export_range(0.0, 3.0, 0.05) var sun_energy := 1.3
@export var sun_color := Color(1.0, 0.95, 0.85)
@export_range(5.0, 90.0, 1.0) var sun_height_deg := 50.0
@export_range(0.0, 2.0, 0.05) var ambient := 0.55

@export_group("Смерть в пещере")
## умерла в пещере — просыпаешься в таверне: уровень и надетое остаются
@export_range(0.0, 1.0, 0.05) var death_gold_loss := 0.3  ## доля золота, которая теряется
@export var death_lose_backpack := true                   ## рюкзак (всё, кроме хотбара) пропадает
@export_range(0, 200) var rest_cost := 10                 ## отдых в таверне (полное здоровье и мана), золото

@export_group("Уровни земель")
## Чем дальше от дома, тем выше уровень врагов: плавно, во все стороны, без запретов — дойти можно куда угодно,
## но там тебя «загасят». Уровень земли (ZoneDef.level) остаётся нижней границей.
@export var level_by_distance := true
@export_range(5, 300) var level_edge := 100                  ## уровень на краю земель (дальше, в углах карты, — ещё выше)
@export_range(0.5, 3.0, 0.05) var level_curve := 1.6         ## кривая: больше 1 — у дома уровни растут медленно, к краю быстрее

@export_group("Квесты")
@export_range(1, 12) var quests_offered := 6              ## сколько заданий висит на доске в таверне
@export_range(1, 10) var quests_active := 4               ## сколько можно взять одновременно
## какие задания чаще (вес; 0 — не бывает): охота, «принести» (материалы из config/materials), зачистка пещеры, спуск
@export_range(0, 10) var quest_weight_hunt := 3
@export_range(0, 10) var quest_weight_gather := 3
@export_range(0, 10) var quest_weight_clear := 1
@export_range(0, 10) var quest_weight_delve := 1
@export_range(2, 30) var hunt_min := 5                    ## «Охота»: убить от…
@export_range(2, 40) var hunt_max := 9                    ## …до стольких врагов одного вида
@export_range(0, 500) var gold_per_quest := 40            ## награда золотом (× сложность)
@export_range(0, 500) var xp_per_quest := 30              ## награда опытом (× сложность)
## задания на доске — по уровню героя: охота на врагов земель не выше «твой уровень + N», пещеры и материалы по силам.
## Выкл — как раньше (любые враги, пещеры и материалы)
@export var quests_by_level := true
@export_range(0, 10) var quest_level_ahead := 2

@export_group("Места на карте: вкл/выкл")
## галочки: снял — этих мест на карте нет вовсе (количество ниже в своих группах остаётся, как было)
@export var on_hill_chests := true                        ## сундуки на вершинах холмов
@export var on_peak_chests := true                        ## сундуки на неприступных вершинах (за лазание)
@export var on_camps := true                              ## лагеря врагов
@export var on_start_pois := true                         ## лагерь и сундуки стартовой земли
@export var on_towers := true                             ## смотровые вышки
@export var on_shrines := true                            ## святилища
@export var on_ruins := true                              ## руины со стражем
@export var on_field_bosses := true                       ## боссы земель (ZoneDef.boss) в открытом поле
@export var on_houses := true                             ## жилые дома в деревнях (таверна, доска, торговец, староста и костёр остаются — они нужны для прохождения)
@export var on_well := true                               ## колодец на площади домашней деревни (кристалл над ним — village_crystal)

@export_group("Ночные тени")
## Ночью на надмире из темноты выходят теневые двойники здешних мобов: тёмные, быстрее, сильнее,
## сразу бегут к герою; за них больше опыта. На рассвете тают. В деревне и у костра не появляются.
@export var night_shadows := true
@export_range(0, 20) var night_max := 5                      ## сколько теней одновременно вокруг героя
@export_range(2.0, 60.0, 1.0) var night_every := 10.0        ## раз в сколько секунд выходит новая, с
@export_range(10.0, 60.0, 1.0) var night_dist := 22.0        ## на каком расстоянии от героя появляются, м
@export_range(1.0, 4.0, 0.05) var night_hp := 1.6            ## здоровье (×)
@export_range(1.0, 4.0, 0.05) var night_dmg := 1.4           ## урон (×)
@export_range(1.0, 2.0, 0.05) var night_speed := 1.15        ## скорость (×)
@export_range(1.0, 5.0, 0.1) var night_xp := 2.0             ## опыт и золото (×)
@export_range(0, 10) var night_lvl := 2                       ## на сколько уровней выше земли
@export var night_color := Color(0.16, 0.1, 0.3, 0.92)       ## цвет теней (альфа меньше 1 — полупрозрачные)
@export var night_eyes := Color(1.0, 0.25, 0.2, 1.0)        ## горящие глаза (альфа 0 — без глаз)
@export var night_kinds: Array[String] = []                   ## каких мобов; пусто — тех же, что водятся в этой земле

@export_group("Усталость и холод")
## Мягко, без смерти: ночью на улице холодает, за день набегает усталость. Слева внизу появляется
## тихая надпись. Греет костёр, факел рядом, дом и таверна, одежда; усталость снимает сон в кровати,
## отдых у костра и (понемногу) сидя на X. Совсем замёрзла/устала — чуть медленнее восстанавливается выносливость и шаг
@export var needs_enabled := true
@export_range(0.0, 2.0, 0.05) var cold_rate := 0.3        ## ночью на улице: тепла в секунду (из 100)
@export_range(0.0, 2.0, 0.05) var cold_rate_dusk := 0.1   ## на закате и рассвете
@export_range(0.0, 1.0, 0.05) var cloth_warm := 0.25      ## каждая надетая вещь (голова, тело, ноги) — на столько меньше холодеет
@export_range(0.0, 10.0, 0.1) var warm_fire := 4.0        ## у огня (костёр, факел ближе warm_radius) и в доме: тепла в секунду
@export_range(0.0, 3.0, 0.05) var warm_day := 0.6         ## днём на солнце: тепла в секунду
@export_range(1.0, 12.0, 0.5) var warm_radius := 5.0
@export_range(5.0, 120.0, 1.0) var tired_minutes := 30.0  ## за сколько минут игры (без сна) устаёшь со 100 до 0
@export_range(0.0, 5.0, 0.1) var rest_sit := 1.0          ## сидя: бодрости в секунду (у огня — втрое)
@export_range(0.0, 0.5, 0.01) var needs_slow := 0.08      ## совсем устала: шаг медленнее на столько
@export_range(0.0, 0.8, 0.05) var needs_stamina := 0.3    ## совсем замёрзла или устала: выносливость восстанавливается медленнее на столько

@export_group("Жители деревни")
## В родной деревне задания дают люди (охотник, травница, рудокоп…), а не доска. Кузнец и торговец — отдельные жители.
## Внешность каждого — случайная, из config/hero_look.tres (те же части, другие цвета и причёски); имя — случайное
@export var village_npcs := true
@export_range(1, 3) var npc_quest_givers := 3              ## сколько жителей с заданиями: охотник (охота), травница (принести), рудокоп (пещеры)
@export_range(1, 4) var npc_offers := 2                    ## сколько заданий предлагает каждый за раз
@export var village_board := false                         ## доска заданий у таверны рядом с жителями (выкл — только люди)
@export_range(0.0, 8.0, 0.5) var npc_look_at := 4.0        ## ближе этого жители поворачиваются к герою, м (0 — нет)
## Разговор (окно scenes/ui/npc_dialog.tscn внизу экрана, как в JRPG): приветствие жителя печатается,
## потом вопрос и выбор; выбрала задание — карточка: название, просьба, что сделать, что принести, награда
@export_range(5.0, 200.0, 5.0) var npc_type_speed := 45.0   ## букв в секунду (печатается текст)
@export var npc_ask := "Возьмёшься помочь?"
@export var npc_ask_one := "Есть одно дело. Выслушаешь?"
@export var npc_none := "Пока мне нечего тебе поручить. Заходи позже."
@export var npc_busy := "Сначала закончи то, о чём мы уже договорились. Потом приходи."   ## у героя уже есть задание этого жителя (или занято всё)
@export var npc_thanks := "Спасибо! Возвращайся, как управишься."
@export var npc_bye := "Не сейчас"
@export var npc_full := "Ты уже держишь %d задания из %d. Сдай или брось одно (J — журнал), тогда сможешь взять это."
@export var npc_done := "О, ты всё сделал! Давай посмотрим."
@export var story_show_future := false                      ## в списке заданий справа показывать и будущие шаги истории (выкл — только пройденные и текущий)
@export var npc_portrait := true                          ## портрет жителя над плашкой разговора (бюст стоит на плашке)
@export_range(120.0, 520.0, 10.0) var npc_portrait_size := 300.0   ## размер портрета, px
@export_range(0.5, 3.0, 0.05) var npc_portrait_zoom := 1.0  ## крупнее/мельче в кадре (1 — от груди до макушки)
@export_range(-60.0, 60.0, 1.0) var npc_portrait_turn := 18.0   ## поворот жителя в портрете, градусов (0 — анфас)
## свои картинки портретов (пиксель-арт и т.п.) вместо 3D-копии модели. Пусто — 3D-портрет.
## Низ картинки (грудь) ставится на верх плашки; картинка вписывается в квадрат npc_portrait_size.
@export var npc_portrait_pictures := true                  ## брать свои картинки там, где они заданы
@export var npc_portrait_pixel := true                     ## без сглаживания (для пиксель-арта; размер лучше кратный картинке: 64 px × 4 = 256)
@export var npc_pic_hunter_m: Texture2D                    ## охотник
@export var npc_pic_hunter_f: Texture2D                    ## охотница
@export var npc_pic_herbalist_m: Texture2D                 ## травник
@export var npc_pic_herbalist_f: Texture2D                 ## травница
@export var npc_pic_miner_m: Texture2D                     ## рудокоп
@export var npc_pic_miner_f: Texture2D                     ## рудокопша
@export var npc_pic_merchant_m: Texture2D                  ## торговец
@export var npc_pic_merchant_f: Texture2D                  ## торговка
@export var npc_pic_keeper_m: Texture2D                    ## хозяин таверны
@export var npc_pic_keeper_f: Texture2D                    ## хозяйка таверны
@export var npc_pic_any: Texture2D                         ## для всех остальных (если у роли картинки нет)

@export_group("Находки на поверхности")
## сундуки на вершинах холмов: видно издалека и на карте, лезть — награда. Открытые не появляются снова
@export_range(0, 60) var hill_chests := 36
## лагеря врагов: костёр, палатки, стая побольше и сундук получше
@export_range(0, 60) var camps := 18
@export_range(2, 10) var camp_mobs := 4                   ## врагов в лагере

@export_group("Стартовая земля")
## первая земля из config/zones (вокруг деревни-дома): чем заняться до похода дальше
@export_range(0, 6) var start_camps := 1                  ## маленьких лагерей из врагов первой земли (с сундуком)
@export_range(0, 10) var start_chests := 2                ## простых сундуков на первой земле
@export var start_cave := true                            ## самая лёгкая пещера — на первой земле (а не за её краем)
@export_group("Опыт за врагов (как в WoW)")
## враг ниже тебя по уровню даёт меньше опыта, выше — больше: на каждый уровень разницы ± столько (0.1 = 10%)
@export_range(0.0, 0.5, 0.01) var xp_level_step := 0.1
@export_range(2, 15) var xp_gray_gap := 6                 ## враг ниже тебя на столько уровней — «серый»: почти без опыта (10%)
@export var plate_level_colors := true                    ## имя над врагом окрашено по сложности: серый, зелёный, жёлтый, оранжевый, красный

@export_group("Мир: что искать")
## карта открывается там, где ты был (у каждого героя своя). Выкл — вся карта видна сразу
@export var fog_of_war := true
@export_range(4, 40) var reveal_radius := 12              ## сколько клеток вокруг открывается на карте
@export_range(0, 500) var discover_xp := 12               ## опыт за первый заход в биом (× 1 + опасность биома)
## дороги от деревни к входам в пещеры: идут в обход обрывов и воды
@export var roads := true
@export var road_color := Color(0.6, 0.5, 0.36)
@export_range(1.0, 12.0, 0.25) var road_width := 4.0       ## ширина дороги, м
@export_range(0.0, 4.0, 0.25) var road_edge := 1.5         ## полоса у краёв, где дорога плавно сходится с землёй, м
@export_range(0, 6) var road_smooth := 3                  ## сглаживание поворотов: больше — плавнее
@export var road_flatten := true                          ## своя высота: ровная поперёк, плавная вдоль (без ступеней травы)
@export_range(1.0, 40.0, 0.5) var road_level_len := 10.0  ## на каком отрезке сглаживаются подъёмы вдоль дороги, м
@export_range(0, 4) var road_relief := 0                  ## кочки на дороге, ± кубиков (0 — гладкая)
@export var road_relief_noise: FastNoiseLite              ## шум кочек дороги (пусто — свой мелкий)
## смотровые вышки на холмах: залезь по лестнице — на карте откроется большая округа
@export_range(0, 20) var towers := 7
@export_range(10, 80) var tower_reveal := 40              ## радиус, клеток
## святилища: один раз на героя — благословение навсегда (урон, здоровье, крит, скорость или броня)
@export_range(0, 40) var shrines := 12
## руины: остатки стен, внутри сундук получше и страж (враг сильнее обычных)
@export_range(0, 30) var ruins := 10

@export_group("Кузнец")
## в таверне: улучшить оружие в руке за золото. Цена = smith_cost × smith_growth^(уровень заточки)
@export_range(0, 1000) var smith_cost := 30
@export_range(1.0, 3.0, 0.05) var smith_growth := 1.7
@export_range(0.0, 1.0, 0.01) var smith_dmg := 0.15       ## +урон за ступень (доля от текущего)
@export_range(0, 20) var smith_max := 5                   ## максимум ступеней (+5)

@export_group("Кристалл и острова")
## Летающий кристалл над колодцем в центре деревни: светится, крутится и покачивается
@export var village_crystal := true
@export var crystal_color := Color(0.45, 0.85, 1.0)
@export_range(0.3, 4.0, 0.05) var crystal_size := 1.0
@export_range(1.0, 15.0, 0.1) var crystal_height := 4.5    ## на сколько выше земли висит, м
@export_range(0.0, 8.0, 0.1) var crystal_glow := 2.0       ## сила свечения (и света вокруг)
## Летающие острова: трава сверху, скала конусом снизу. На них можно встать — долететь на птице (пробел).
@export_range(0, 40) var sky_islands := 8
@export_range(0.3, 3.0, 0.05) var island_size := 1.0
@export_range(10.0, 120.0, 1.0) var island_height := 30.0  ## верх острова над самой высокой землёй под ним, м (птица летает до mount_fly_max)
@export var island_chests := true                         ## сундук на каждом острове — награда за полёт

@export_group("Ездовая птица")
## Птица у деревни: E — сесть/слезть. Своя сцена — scenes/entities/mount.tscn (корень — ноги птицы, смотрит по −Z),
## без неё птица собирается из кубиков. Оставишь её у входа в пещеру — она там и ждёт.
@export var mount := true
@export_range(1.0, 4.0, 0.05) var mount_speed := 2.1     ## во сколько раз быстрее пешком (бег на ней не тратит выносливость)
@export_range(1.0, 2.5, 0.05) var mount_jump := 1.35     ## во сколько раз выше прыжок
@export_range(0.0, 2.0, 0.05) var mount_eye := 0.7       ## на сколько выше глаза в седле, м
@export var mount_color := Color(0.25, 0.58, 0.66)       ## перья
@export var mount_belly := Color(0.92, 0.9, 0.8)         ## грудка и хвост
## Полёт: в воздухе держи пробел — птица машет крыльями и набирает высоту (тратит выносливость), отпустишь — планирует
## и садится без урона от падения. Прыжок с земли — тот же пробел.
@export var mount_fly := true
@export_range(1.0, 20.0, 0.5) var mount_fly_lift := 7.0    ## скорость подъёма, м/с
@export_range(0.0, 60.0, 0.5) var mount_fly_cost := 18.0   ## выносливости в секунду взмахов (пока машет, не восстанавливается) (0 — летать сколько угодно)
@export_range(0.5, 20.0, 0.5) var mount_glide := 2.5       ## скорость снижения при планировании, м/с
@export_range(5.0, 200.0, 1.0) var mount_fly_max := 45.0   ## выше этого над землёй не поднимается, м

@export_group("Деревья")
## Все деревья — из файлов пород (TreeDef) в res://config/trees, их выбирает биом (группа «Деревья» → trees, tree_chance).
## Смотреть и крутить породу — scenes/tree_preview.tscn. Размер кубика — look_voxel × prop_voxel.
@export_range(0.5, 2.0, 0.05) var tree_crown := 1.0            ## общий множитель ширины крон
@export_range(0.0, 1.5, 0.05) var tree_crown_gap := 0.9         ## кроны и корни соседних деревьев не налезают: 1 — касаются, меньше — чуть заходят, 0 — как раньше (только space)
@export_range(0.5, 3.0, 0.05) var tree_trunk := 1.0            ## общий множитель толщины стволов
@export_range(1, 12) var tree_variants := 3                    ## сколько разных деревьев каждой породы генерировать (остальные — копии с поворотом)
@export_range(0.0, 400.0, 5.0) var tree_lod_m := 60.0          ## дальше этого (м) деревья огрублены: кубики вдвое крупнее, граней в ~4 раза меньше (0 — всегда полные)
@export var tree_far_shadow := false                            ## тень у дальних огрублённых деревьев (дорого)
@export var tree_lod_fade := true                               ## на границе tree_lod_m дерево плавно перетекает в огрублённое (без «выскакивания»)
@export_range(0.0, 40.0, 1.0) var tree_lod_margin := 10.0        ## ширина этой полосы перехода, м

@export_group("Погода")
## погода сама меняется на открытом мире: дождь, гроза, туман. Каждая погода — файл WeatherDef (config/weather/*.tres).
@export var weather_on := true
@export var weathers: Array[WeatherDef] = []                    ## какие бывают (пусто — все файлы из config/weather; чтобы всегда было ясно — выключи weather_on)
@export_range(1.0, 120.0, 1.0) var weather_fade := 25.0         ## за сколько секунд одна погода перетекает в другую
@export_range(200, 6000, 50) var rain_drops := 1200             ## капель при самом сильном дожде (меньше — быстрее)
@export_range(8.0, 60.0, 1.0) var rain_area := 22.0             ## дождь вокруг камеры: квадрат со стороной, м
@export_range(5.0, 60.0, 1.0) var rain_speed := 26.0            ## скорость капель, м/с
@export var rain_drop := Vector3(0.012, 0.42, 0.012)              ## размер капли-кубика, м
@export var lightning_dist := Vector2(25.0, 90.0) ## молния бьёт на таком расстоянии от героя (если не в него)
@export_range(0.0, 1.0, 0.01) var lightning_damage := 0.35      ## удар молнии в героя: доля здоровья
@export_range(0.5, 5.0, 0.1) var lightning_warn := 2.0          ## столько секунд металл искрит перед ударом (успей убрать оружие)
@export var metal_weapons := PackedStringArray(["dagger", "sword", "axe", "mace", "hammer", "spear"])  ## какое оружие притягивает молнию (по значку)
@export_range(0.0, 1.0, 0.05) var lightning_flash := 0.55       ## вспышка экрана
