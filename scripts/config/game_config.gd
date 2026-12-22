@tool
class_name GameConfig
extends Resource
## ВСЕ НАСТРОЙКИ ИГРЫ. Открой res://config/game_config.tres — всё правится в инспекторе.

@export_group("Герой")
@export var move_speed := 4.3
@export var sprint_mult := 1.55
@export var sprint_cost := 20.0                  ## выносливость в секунду бега (100 выносливости — 5 с бега)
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
@export var climb_glow := true                    ## лианы и лестницы на уступах видны в темноте (светящиеся края) и отмечены на карте
@export var climb_glow_color := Color(0.55, 1.0, 0.6)
## ЛАЗАНИЕ ПО СКАЛАМ (как в Cube World / BotW): иди в отвесную стену — герой цепляется. W/S — вверх/вниз, A/D — вбок,
## пробел — прыжок от стены (с W — рывок вверх). Тратит выносливость; кончилась — срываешься. Наверху сам вылезает на край
@export var wall_climb := true
@export var wall_climb_caves := false             ## и в пещерах/подземельях (там стены — стены комнат)
@export_range(0.5, 6.0, 0.1) var wall_climb_speed := 2.0     ## вверх-вниз, м/с
@export_range(0.5, 6.0, 0.1) var wall_climb_side := 1.6      ## вбок, м/с
@export_range(0.0, 40.0, 0.5) var wall_climb_cost := 7.0     ## выносливости в секунду, пока лезешь (вися на месте — треть)
@export_range(0.0, 60.0, 1.0) var wall_climb_jump_cost := 15.0   ## рывок вверх по стене
@export_range(0.0, 1.0, 0.05) var wall_climb_grab := 0.2     ## сколько секунд упираться в стену, чтобы зацепиться (не липнуть случайно)
@export var fall_safe_height := 3.2               ## падение выше этого — урон
@export var fall_damage_per_m := 7.5              ## урон за каждый метр сверх безопасного
@export var water_breaks_fall := true             ## в воду можно прыгать с любой высоты
@export var step_sound_feet := true               ## звук шага — когда ступня модели встаёт на землю (выкл — каждые step_every м из config/audio.tres)
@export_range(0.0, 0.3, 0.01) var step_sound_gap := 0.08   ## не чаще, с (чтобы две ноги разом не щёлкали дважды)
@export_range(0.0, 30.0, 0.5) var jump_cost := 4.0         ## выносливости за прыжок
@export var jump_needs_stamina := false           ## без выносливости прыгать нельзя (выкл — прыжок всегда, как в BotW; после долгого бега раньше не прыгал)
@export var air_sprint := false                   ## можно включить бег в воздухе (выкл — в прыжке скорость та, что была при отрыве)
@export var shield_surf := false                  ## катание на щите (BotW): держи блок щитом и прыгни — катишься с горки; A/D — поворот, отпусти блок — слезть
@export_range(0.0, 30.0, 0.5) var shield_surf_cost := 5.0   ## выносливости на запрыгивание
@export_range(0.0, 10.0, 0.1) var shield_surf_push := 2.5   ## толчок вперёд при запрыгивании, м/с
@export_range(0.0, 3.0, 0.05) var shield_surf_slope := 1.2  ## как сильно разгоняет склон
@export_range(0.0, 20.0, 0.1) var shield_surf_friction := 2.2 ## торможение на ровном, м/с за секунду
@export_range(0.5, 5.0, 0.1) var shield_surf_steer := 2.0   ## скорость поворота, рад/с
@export_range(3.0, 40.0, 0.5) var shield_surf_max := 16.0   ## предельная скорость, м/с
@export var shield_surf_offset := Vector3(0, 0.04, 0)      ## щит под ногами: смещение от ступней
@export var shield_surf_rot := Vector3(-90, 0, 0)          ## щит под ногами: поворот, градусы
@export var bow_air_slowmo := true                ## лук в прыжке (как в BotW): в воздухе зажми ПКМ с луком в руке — время замедляется
@export_range(0.05, 1.0, 0.05) var bow_air_slow := 0.3     ## скорость мира в замедлении
@export_range(0.0, 60.0, 0.5) var bow_air_cost := 18.0     ## выносливости в секунду (настоящую), пока замедлено
@export_range(0.0, 5.0, 0.1) var bow_air_height := 1.0     ## замедление включается, когда ты выше земли на столько метров
@export var bow_air_tint := Color(0.85, 0.75, 0.45, 0.08) ## лёгкий оттенок экрана в замедлении
@export_group("Плавание")
@export var swim_enabled := true                  ## в глубокой воде герой плывёт (как в BotW): медленно и за выносливость
@export_range(0.5, 3.0, 0.05) var swim_depth := 1.3        ## глубже этого (м) — уже плывёшь, а не идёшь по дну
@export_range(0.0, 1.5, 0.05) var swim_float := 0.45       ## насколько центр героя ниже поверхности (видно голову и плечи)
@export_range(0.2, 1.5, 0.05) var swim_speed := 0.55       ## скорость в воде (× обычной)
@export_range(0.5, 3.0, 0.05) var swim_sprint := 1.0       ## Shift в воде — рывок: скорость (× обычной ходьбы)
@export_range(0.0, 30.0, 0.5) var swim_cost := 5.0         ## выносливости в секунду, пока плывёшь
@export_range(0.0, 1.0, 0.05) var swim_idle := 0.3         ## держаться на месте — доля этой траты
@export_range(0.0, 60.0, 0.5) var swim_sprint_cost := 20.0 ## выносливости в секунду при рывке в воде
@export_range(0.0, 1.0, 0.01) var swim_drown_damage := 0.15 ## силы кончились: теряешь долю здоровья, и тебя выносит на берег

@export_group("Интерфейс")
@export var r_restart := true                     ## R — перезапустить этаж (новая раскладка, герой и вещи те же)
@export_range(1, 12) var log_lines := 5           ## сколько строк лога видно слева внизу
@export_range(0.0, 60.0, 0.5) var log_time := 8.0 ## через сколько секунд строка лога гаснет (0 — не гаснет, уходит только вверх)
@export_range(0.0, 1.0, 0.05) var log_bg := 0.0   ## тёмная подложка под строками лога (0 — без неё, как было)
@export var log_pickups := true                   ## писать в лог подобранное: вещи, золото (суммой), реликвии
@export var log_kills := true                     ## писать в лог убитых врагов и опыт за них
@export var log_damage := true                    ## писать в лог, кто и на сколько тебя ранил
@export var enemy_plates := true                  ## над врагами плашка: имя, ниже уровень, ниже полоска здоровья (после удара)
@export_range(4.0, 60.0, 1.0) var plate_distance := 20.0   ## с какого расстояния видно подписи врагов, м
@export_range(1.0, 30.0, 0.5) var plate_hp_time := 6.0     ## сколько секунд после удара видна полоска здоровья (у раненых видна всегда)
@export var plate_hp_always := false                ## полоска здоровья видна всегда, даже у целых
@export var auto_pickup := true                   ## подбирать вещи, просто наступив на них; выкл — только по E (золото, стрелы и реликвии подбираются всегда)
@export var mascot_dialog := false                ## между забегами: разговор с ней (портрет, реплики). Выключено — только меню
@export var text_popups := false                  ## всплывающие надписи («+золото», «блок», «пусто»…)
@export var damage_numbers := false               ## цифры урона над врагами
@export var world_labels := false                 ## надписи над предметами, люком, торговцем
@export var show_hotbar := false                  ## ряд из 10 слотов внизу экрана (клавиши 1–9 и 0 работают всегда)
@export var perks_enabled := false                 ## улучшения за золото между забегами (выкл — пункта «Улучшения» нет, купленные не действуют)
@export var menu_descent := false                 ## фон меню — спуск по колодцу (выкл — тёмный фон)
## ТЕСТ ВИДА: герой из плоских картинок — каждая часть (голова, тело, руки, ноги…) рисуется той стороной,
## с которой на неё смотришь (спереди / сзади / слева / справа). Свои картинки клади в hero_sprites_folder
## как <часть>_<сторона>.png (head_front.png, chest_left.png… 1 пиксель = 1 кубик героя, середина = середина части);
## каких нет — снимаются с кубиков сами. Имена частей = имена костей (hips, spine, chest, head, upper_arm_l, forearm_l, hand_l, thigh_l, shin_l, foot_l…)
@export var hero_sprites := false
@export_dir var hero_sprites_folder := "res://sprites/hero_parts/"
## стороны: front, back, left, right, top (сверху: верх картинки — спина), bottom (снизу: верх картинки — грудь)
## пиксель-арт версия: свои картинки со своими размерами и пропорциями (не снимки с кубиков) из hero_sprites_pixel_folder,
## пиксель — hero_sprites_pixel метров. Части, которых там нет, — снимки с кубиков
@export var hero_sprites_pixel_art := false
@export_dir var hero_sprites_pixel_folder := "res://sprites/hero_parts_pixel/"
## файл Aseprite с анимациями (слой = часть, тег = сторона или действие/сторона: walk/front, run/left, air/back…);
## Godot читает его сам и перечитывает после каждого сохранения. Пусто или нет файла — картинки из папки выше
@export_file("*.aseprite") var hero_sprites_aseprite := "res://sprites/hero_parts_pixel/hero.aseprite"
@export_range(0.005, 0.06, 0.001) var hero_sprites_pixel := 0.015   ## размер пикселя картинки в мире, м
@export_range(20.0, 89.0, 1.0) var hero_sprites_vertical := 55.0   ## камера круче этого угла над/под частью — вид сверху/снизу
@export var hero_portrait_model := true           ## портрет героя слева вверху: у класса нет своей картинки — снимок модели героя (как у жителей)
@export_range(32, 256, 8) var hero_portrait_px := 96       ## размер этого снимка, px
@export_range(0.5, 3.0, 0.05) var hero_portrait_zoom := 1.15
@export_range(-180.0, 180.0, 1.0) var hero_portrait_turn := 15.0
@export var menu_backdrop := true                 ## фон главного меню — настоящий мир у стартовой точки (выкл — тёмный фон)
@export_enum("Мир по сиду", "Поляна-заготовка") var menu_backdrop_kind := 0   ## мир: строится твой мир (world.tres) по сиду menu_seed без домов, жителей и мобов; поляна — scenes/ui/menu_backdrop.tscn
@export var menu_seed := 7                        ## сид мира для фона меню (подбирай: меняй число — другой вид)
@export var menu_cam_center := Vector3(0, 0, 0)   ## точка, вокруг которой ходит камера: смещение от стартовой точки героя, м
@export_range(2.0, 200.0, 0.5) var menu_cam_radius := 18.0   ## радиус круга камеры, м
@export_range(0.5, 80.0, 0.5) var menu_cam_height := 3.0     ## высота камеры над землёй, м
@export_range(-40.0, 40.0, 0.5) var menu_cam_tilt := 4.0     ## поднять/опустить взгляд, м
@export_range(-10.0, 10.0, 0.05) var menu_cam_speed := 1.5   ## скорость облёта, градусов в секунду (0 — стоит)
@export_range(0.0, 360.0, 1.0) var menu_cam_start := 0.0     ## откуда начинать облёт, градусы
@export var menu_cam_outward := true              ## смотреть наружу, на дали (выкл — на центр круга)
@export_range(20.0, 110.0, 1.0) var menu_cam_fov := 62.0
@export_range(0.0, 24.0, 0.25) var menu_hour := 9.0          ## время суток на фоне меню, часы
@export var menu_time_flow := false               ## время идёт (выкл — всегда menu_hour)
@export var menu_weather := false                 ## погода меняется и на фоне меню
## Шрифт интерфейса: Cormorant Garamond (как в dream-fields) или прежний стандартный шрифт Godot с прежними размерами
## Лимит кадров в секунду (0 — без лимита; на Mac с vsync обычно 60/120)
@export_range(0, 360, 1) var fps_limit := 0
## Анимация «рывками», как стоп-моушен: модели и спрайты меняют позу N раз в секунду, а игра и камера идут плавно.
## 0 — плавно. 8–12 — заметные рывки
@export_range(0, 60, 1) var anim_fps := 10
@export_enum("Cormorant Garamond", "Старый (стандартный)") var ui_font := 0
## Чёткость на Retina/HiDPI: интерфейс и шрифты рисуются в полном разрешении экрана, а 3D — в этой доле.
## 0 = авто: 3D как раньше (на Retina ×2 — половина), т.е. игра не тяжелее прежнего. 1 = 3D тоже в полном разрешении.
@export_range(0.0, 1.0, 0.05) var render_scale_3d := 0.0
## Огни (факелы, фонари, костры) дальше этого расстояния плавно гаснут и не считаются видеокартой. На 60+ м их свет
## на земле всё равно почти не виден. 0 — все огни всегда
@export_range(0.0, 200.0, 5.0) var light_fade := 60.0
## Тени солнца: на сколько частей делится расстояние теней. Каждая часть — ещё один проход сцены для видеокарты.
## 4 — чётче вдали, 2 — почти так же и заметно легче, 1 — легче всего (вдали тени размытее). «Как в сцене» — не трогать
@export_enum("Как в сцене", "1 часть", "2 части", "4 части") var sun_shadow_splits := 2
## Сглаживание краёв 3D (MSAA). «Выкл» заметно легче на Retina; «Как в проекте» — project.godot (сейчас 2×)
@export_enum("Как в проекте:-1", "Выкл:0", "2×:1", "4×:2") var msaa_3d := -1
@export var inv_live := false   ## инвентарь не ставит игру на паузу (как в WoW): мир и враги идут, герой ходит на WASD, окна таскаются за заголовок
## Новый герой сначала попадает в окно создания (scenes/ui/hero_create_panel.tscn) на фоне домашней зоны
@export var char_create := true
## Фон окна создания: 0 — домашняя зона своего мира; число — всегда мир с этим сидом (выбери красивый),
## после «В путь» загружается настоящий мир (пара секунд)
@export var char_create_seed := 0
@export var char_create_cam := Vector3(0.0, 1.25, 2.9)   ## камера при создании: x — сдвиг вбок (0 — герой по центру), y — высота, z — расстояние, м
@export_range(-180.0, 180.0, 1.0) var char_create_yaw := 0.0   ## с какой стороны смотрит камера: 0 — спереди, 30 — вполоборота, 180 — со спины
@export_range(0.0, 2.0, 0.05) var char_create_look_y := 0.95   ## куда смотрит камера: высота над ступнями, м
@export_range(0.0, 120.0, 1.0) var char_create_fov := 0.0    ## угол обзора камеры (0 — как в игре; меньше — «телевик», герой крупнее, фон ближе)
@export_range(-1.0, 24.0, 0.25) var char_create_hour := -1.0  ## время суток на фоне, часы (−1 — как есть)
@export_range(0.0, 4.0, 0.1) var char_create_light := 1.5   ## подсветка героя спереди в окне создания (0 — без неё)
@export_range(0.0, 60.0, 0.5) var char_create_spin := 6.0          ## камера сама медленно облетает героя, градусов в секунду (0 — стоит)
@export_range(0.0, 10.0, 0.5) var char_create_spin_pause := 2.5    ## после поворота героя мышью камера стоит столько секунд, потом снова кружит
@export var char_create_blur := true   ## размытие под окнами создания героя (стоит FPS на Retina: экран размывается каждый кадр, пока камера кружит)
@export var ui_glass := true                      ## панели и окна — «стекло»: размывают то, что под ними (шейдер scenes/ui/glass_panel.gdshader). Цвета/рамки/скругления — в scenes/ui/game_theme.tres
@export_range(0.0, 10.0, 0.5) var ui_blur := 3.0  ## сила размытия под панелями
@export var ui_glass_slots := true                ## ячейки хотбара и инвентаря тоже стеклянные
@export var ui_glass_hud := false   ## размытие и под ячейками хотбара во время игры (стоит FPS: экран размывается каждый кадр). Окна размыты всегда
## карта надмира (M и мини-карта). Все стили, кроме «Клеток», — суша силуэтом прямо поверх игры, без рамки;
## настройки ниже работают во всех. В пещерах — всегда клетки
@export_enum("Клетки", "Силуэт суши", "Акварель", "Чернила", "Пергамент", "Тёмная (MMO)") var map_style := 1
@export_range(0.2, 1.5, 0.05) var map_bright := 0.75     ## яркость суши на карте-силуэте
@export_range(0.0, 4.0, 0.25) var map_outline := 1.5     ## толщина белой обводки, пикселей
@export var map_outline_color := Color(1, 1, 1, 0.95)
@export_range(0.0, 1.0, 0.05) var map_ragged := 0.5      ## насколько рваный край мира (0 — ровный квадрат)
@export_range(0.0, 1.0, 0.05) var map_alpha := 0.92      ## непрозрачность суши (меньше — сквозь неё видно игру)
@export_range(0.0, 2.0, 0.05) var map_detail := 1.0      ## мелкие детали карты: кроны леса, скалы на склонах, зерно
@export_range(0.0, 2.0, 0.05) var map_saturation := 1.0  ## насыщенность цветов суши (0 — серая)
@export_range(0.0, 2.0, 0.05) var map_relief := 1.0      ## сила рельефа (свет и тень склонов, 0 — плоская)
@export_range(0.0, 360.0, 5.0) var map_light_angle := 315.0   ## откуда свет на карте, градусы по часовой от верха (0 — сверху, 315 — сверху слева)
@export_range(0.0, 2.0, 0.05) var map_forest := 1.0      ## кроны леса на зелёных равнинах (0 — нет)
@export_range(0.0, 1.0, 0.05) var map_snow := 1.0        ## снег на вершинах (0 — нет)
@export_range(0.0, 1.0, 0.05) var map_contours := 0.0    ## линии высот, как на топокарте (в «Чернилах» и «Пергаменте» они есть всегда)
@export_range(4, 40) var map_contour_step := 14          ## сколько линий высот от низа до верха
@export_range(0.0, 1.0, 0.05) var map_paper := 0.0       ## фактура бумаги поверх суши (в «Акварели» и «Пергаменте» — всегда)
@export var map_tint := Color(1, 1, 1, 0)                ## окраска суши: цвет и сила (альфа; 0 — нет)
@export var map_ink_color := Color(0.02, 0.02, 0.04, 0.6)   ## цвет «чернил» (стиль «Чернила»: заливка суши; альфа — прозрачность)
@export var map_road_color := Color(0.52, 0.52, 0.52)    ## дороги
@export var map_road_edge := Color(0.95, 0.95, 0.95)     ## кайма дорог
@export var ui_blur_backdrop := true   ## размывать и задний затемнённый фон окон (пауза, магазин, таверна…): узлы ColorRect с именем Dim/Background или с метаданными glass
@export_range(0.8, 2.0, 0.05) var ui_font_scale := 1.25   ## множитель размера надписей, которые создаются кодом (инвентарь, хотбар): у Cormorant мелкие буквы

@export_group("Камера")
@export var third_person := false                 ## начинать с вида от третьего лица (F5 переключает в игре)
@export_range(1.5, 8.0, 0.1) var tp_distance := 3.2   ## на сколько метров камера позади героя (у стены — ближе)
@export_range(-0.5, 2.0, 0.05) var tp_height := 0.45  ## на сколько камера выше глаз
@export_range(-1.5, 1.5, 0.05) var tp_side := 0.0     ## сдвиг вбок (плечо): + вправо, − влево
## Свободная камера: мышь крутит камеру вокруг героя, WASD — движение относительно камеры, герой сам
## поворачивается туда, куда идёт (при ударе — туда, куда смотрит камера). Выкл — камера всегда за спиной.
@export var tp_orbit := true
@export_range(0.1, 3.0, 0.05) var tp_mouse := 1.0      ## чувствительность мыши для этой камеры (× обычной)
@export_range(-89.0, 0.0, 1.0) var tp_pitch_min := -70.0   ## насколько можно посмотреть сверху, градусы
@export_range(0.0, 89.0, 1.0) var tp_pitch_max := 45.0     ## насколько снизу
@export_range(1.0, 30.0, 0.5) var tp_turn_speed := 12.0    ## как быстро герой поворачивается в сторону шага
@export_range(0.0, 30.0, 0.5) var tp_follow := 0.0         ## плавность: камера догоняет героя (0 — жёстко, без отставания)
@export_range(0.0, 120.0, 1.0) var tp_fov := 0.0           ## угол обзора в третьем лице (0 — как в первом)
@export var tp_face_on_attack := true                    ## при ударе/выстреле герой разворачивается туда, куда смотрит камера
## Своя 3D-модель героя вместо картинок: сцена .tscn / .glb / .gltf / .fbx или меш .obj (перетащи файл сюда).
## .obj без анимаций: при ходьбе модель сама покачивается (hero_model_bob).
## Ещё проще — без поля: положи models/hero_<класс>.vox или models/hero.vox (MagicaVoxel), подхватится само.
@export_custom(PROPERTY_HINT_RESOURCE_TYPE, "PackedScene,Mesh") var hero_model: Resource
@export_range(0.0, 0.5, 0.01) var hero_model_bob := 0.06   ## покачивание при ходьбе, м (если у модели нет своих анимаций)
@export_range(0.05, 10.0, 0.05) var hero_model_scale := 1.0   ## масштаб модели
@export_range(-180.0, 180.0, 5.0) var hero_model_yaw := 0.0   ## поворот, если модель смотрит не туда (обычно 0 или 180)
@export_range(-5.0, 5.0, 0.01) var hero_model_offset_y := 0.0   ## поднять/опустить модель, м
@export var hero_model_feet := true   ## сама ставит ноги модели на пол (по нижней точке модели)
@export var hero_model_weapon := true             ## рисовать оружие в руке поверх модели (картинкой)
## ОРУЖИЕ НА СПИНЕ (модель со скелетом): выбранное оружие — объёмное, из кубиков по его картинке, висит за спиной,
## при ударе переходит в правую руку. Выкл — как раньше, плоская картинка сбоку
@export var weapon_back := true
@export_range(0.3, 4.0, 0.05) var weapon_back_size := 1.5           ## длина оружия, м (у Клауда меч почти с него ростом)
@export_range(1, 16) var weapon_back_depth := 3                    ## толщина в кубиках
@export var weapon_back_offset := Vector3(0.0, 0.12, -0.2)          ## от груди: x вбок, y вверх, z назад (−)
@export var weapon_back_rot := Vector3(0.0, 0.0, -90.0)             ## поворот на спине, градусы (z — наклон через плечо)
@export var weapon_hand_attack := true                             ## при ударе — в руке; выкл — всегда на спине
@export var weapon_hand_offset := Vector3(0.0, -0.08, 0.0)          ## от кисти правой руки
@export var weapon_hand_rot := Vector3(0.0, 90.0, -135.0)           ## НЕ используется, если есть config/weapon_grips (там хват для каждого оружия). поворот в руке, градусы (так клинок продолжает руку, лезвием по ходу удара)
@export_range(-180.0, 180.0, 5.0) var weapon_hand_roll := 0.0       ## доворот клинка вокруг своей оси в руке (90 — плашмя)
@export_enum("Сверху вниз", "Наискосок", "Сбоку") var attack_swing := 1   ## как герой бьёт (3-е лицо, модель со скелетом); клинок сам встаёт ребром по ходу удара
## ЩИТ на герое (3-е лицо, модель со скелетом): за спиной, а пока держишь блок (ПКМ) — в левой руке
@export var shield_show := true
@export_range(0.2, 1.5, 0.05) var shield_size := 0.6               ## размер щита, м
@export_range(1, 8) var shield_depth := 2                          ## толщина в кубиках
@export var shield_back_offset := Vector3(0.0, 0.05, -0.27)         ## на спине — от груди: x вбок, y вверх, z назад (−)
@export var shield_back_rot := Vector3(0.0, 180.0, 0.0)             ## поворот на спине, градусы
@export var shield_hand_offset := Vector3(0.0, 0.0, 0.1)            ## в руке — от кисти левой руки
@export var shield_hand_rot := Vector3(0.0, 0.0, 0.0)               ## поворот в руке, градусы
@export var shield_in_hand := false                                ## всегда в руке (выкл — в руке только в блоке)
## не оружие (склянки, верёвка, бомбы…) — всегда в руке, на спину не вешается
@export_range(0.1, 1.5, 0.05) var item_hand_size := 0.4            ## размер вещи в руке, м
@export var item_hand_offset := Vector3(0.0, -0.1, 0.06)           ## от кисти правой руки
@export var item_hand_rot := Vector3(0.0, 90.0, 0.0)               ## поворот вещи в руке, градусы
## Если своя модель не задана — встроенная модель со скелетом (models/hero_rig.tscn) с процедурной походкой:
## ноги встают на землю, корпус качается. Выкл — как раньше (картинка героя). Свою модель со скелетом — см. README.
@export var hero_rig := true
## внешность героя из кубиков (HeroLookDef: размер кубика, пропорции, лицо, причёска, одежда, цвета) — для hero_rig.
## Пусто — ящики из models/hero_rig.tscn. Смотреть и крутить — scenes/hero_preview.tscn
@export var hero_look: HeroLookDef
## Походка модели со скелетом (встроенной и своей). Выкл — значения из самой модели (корень сцены, скрипт ProcRig)
@export var gait_from_config := true
@export_range(0.0, 0.4, 0.005) var gait_walk_hop := 0.08     ## ходьба: насколько тело подлетает в каждом шаге, м (0 — ступает по земле)
@export_range(0.0, 0.5, 0.01) var gait_step_height := 0.22   ## ходьба: как высоко поднимается нога, м
@export_range(0.0, 0.2, 0.005) var gait_bob := 0.06          ## ходьба: покачивание корпуса, м
@export_range(0.05, 0.6, 0.01) var gait_step_time := 0.26    ## ходьба: длительность шага, с
@export_range(0.0, 20.0, 0.1) var gait_run_speed := 1.8      ## с какой скорости ноги идут беговым циклом с полётом, м/с (ниже — обычные шаги; 0 — всегда шаги)
@export_range(0.0, 0.6, 0.01) var gait_run_flight := 0.35    ## бег: доля шага, когда обе ноги в воздухе (больше — «полётнее»)
@export_range(0.0, 0.6, 0.01) var gait_run_hop := 0.22        ## бег: высота подлёта всего тела, м
@export_range(0.0, 0.3, 0.005) var gait_run_sway := 0.06     ## бег: таз качается с боку на бок, рад
@export_range(0.0, 0.3, 0.005) var gait_run_bob := 0.08      ## бег: насколько корпус проседает при приземлении, м
@export_range(0.0, 0.8, 0.01) var gait_run_lift := 0.42      ## бег: как высоко поднимается нога, м
@export_range(0.05, 0.6, 0.01) var gait_step_time_run := 0.15   ## бег: длительность шага при 6 м/с, с
## анимации из AnimationPlayer внутри модели (имена как в модели; пусто — не играть)
@export var anim_idle := "idle"
@export var anim_walk := "walk"
@export var anim_run := "run"
@export var anim_jump := "jump"
@export var anim_attack := "attack"
## картинки героя: sprites/hero_<класс>.png (стоит), _w1/_w2 (шаги), _back, _back_w1, _back_w2 (со спины); иначе общие hero*.png
## или нарисованные кодом (цвет одежды — по классу)

@export_group("Сложность")
@export_range(0.1, 5.0, 0.05) var enemy_hp_mult := 2.2
@export_range(0.1, 5.0, 0.05) var enemy_damage_mult := 1.5
@export_range(0.1, 3.0, 0.05) var enemy_speed_mult := 1.25
## враг идёт не медленнее этой доли шага героя (0.6 при шаге 5.3 — 3.2 м/с); быстрые остаются быстрыми.
## Шагом от погони не уйти, бегом — пока хватает выносливости
@export_range(0.0, 1.2, 0.05) var enemy_min_speed := 0.6
@export_range(0.0, 1.0, 0.01) var enemy_hp_per_floor := 0.15      ## +15% здоровья врагов за уровень (этаж)
@export_range(0.0, 0.02, 0.0005) var enemy_hp_quad := 0.0045    ## и ещё квадратично: на высоких уровнях здоровье догоняет урон героя (оружие растёт, сила копится)
@export_range(0.0, 1.0, 0.01) var enemy_damage_per_floor := 0.3   ## +30% урона врагов за уровень — вслед за здоровьем героя
## враг старше тебя (как в WoW): за каждый уровень разницы сверх level_gap_free —
## твой урон по нему меньше на level_gap_dmg, его урон по тебе больше на level_gap_hurt (считается до level_gap_max уровней)
@export_range(0.0, 0.3, 0.01) var level_gap_dmg := 0.1
@export_range(0.0, 0.5, 0.01) var level_gap_hurt := 0.12
@export_range(0, 5) var level_gap_free := 1                ## разница до стольких уровней — без поправки
@export_range(1, 30) var level_gap_max := 10
@export_range(0.05, 1.0, 0.05) var level_gap_min := 0.15   ## урон по старшему врагу не меньше этой доли
@export_range(1.0, 50.0, 0.5) var armor_k := 10.0                ## броня: урон × k / (k + броня), k растёт с уровнем врага (+16% за уровень, как вещи)
@export_range(0.0, 1.0, 0.01) var armor_k_per_level := 0.16      ## на сколько k растёт за уровень врага (0 = броня одинакова против всех)
@export_range(0.0, 5.0, 0.05) var gold_mult := 1.0
@export var compass_after_sec := 50.0             ## через сколько секунд на этаже появляется компас
@export var hunters := true                       ## стаи охотников, если долго бродишь

@export_group("Ловушки")
@export var boulders := false                      ## плиты с катящимся валуном (выключено: плиты стреляют дротиками)
@export var stalactites := false                   ## сталактиты падают, когда проходишь под ними (свои метки «v» в уровнях работают всегда)
@export var weak_floors := false                   ## проваливающийся пол в коридорах: трясётся и уходит вниз, падаешь на этаж ниже (метки в своих комнатах работают всегда)
@export var cone_decor := false                    ## каменные конусы в пещерах: сталагмиты из пола и сосульки на потолке (только вид)
@export var cave_ins := false                      ## камни сами падают с потолка пещеры (тень на полу, потом удар)

@export_group("Лечение")
## лечение — редкость: зелье, уровень и находки возвращают меньше, чем отнимает ошибка
@export_range(0.05, 1.0, 0.05) var heal_potion := 0.35          ## зелье лечения: доля от максимума здоровья
@export_range(0.0, 1.0, 0.05) var level_up_heal := 0.25         ## новый уровень лечит на эту долю
## Развитие (окно K): очки, характеристики, умения, бестиарий — в config/progress.tres
## Кривая опыта: до следующего уровня нужно xp_base + xp_step × уровень^xp_pow (каждый уровень чуть дольше)
@export_range(5, 500) var level_cap := 100
@export_range(0, 500) var xp_base := 20
@export_range(1.0, 100.0, 1.0) var xp_step := 18.0
@export_range(1.0, 2.5, 0.05) var xp_pow := 1.3
@export_range(0.0, 0.5, 0.01) var xp_mob_level := 0.1       ## враг даёт больше опыта с каждым своим уровнем (+10% за уровень)
@export_range(0.0, 0.3, 0.01) var enemy_heal_drop := 0.02       ## шанс, что враг уронит зелье лечения
@export_range(0.0, 1.0, 0.05) var chest_heal_drop := 0.15       ## шанс зелья лечения в сундуке

@export_group("Темп и враги")
## Комната получает бюджет угрозы: base + per_floor × этаж. Враг стоит своё threat (крыса 1, огр 6).
@export_range(0, 30) var room_budget_base := 3
@export_range(0.0, 5.0, 0.1) var room_budget_per_floor := 1.0
@export_range(0, 12) var max_bodies_per_room := 6          ## больше врагов в одной комнате не будет
@export_range(0.0, 0.9, 0.05) var quiet_room_share := 0.25 ## доля тихих комнат (без врагов, только находки)
@export_range(0, 60) var min_enemies := 10                 ## меньше врагов на этаже не будет (+1 за этаж): тихие комнаты оживут
@export_range(1, 4) var max_ranged_per_room := 1           ## стрелков и колдунов в одной комнате (с 5-го этажа +1)
@export_range(1, 4) var max_attackers := 3                 ## сколько врагов бьют одновременно, остальные ждут
@export_range(0.2, 2.0, 0.05) var enemy_sight_mult := 0.75   ## с какого расстояния враги замечают героя: × их «зрение» (меньше — можно пройти мимо)
@export_range(0.0, 15.0, 0.5) var alert_radius := 4.5        ## заметивший враг поднимает соседей в этом радиусе, м (0 — никого)
@export_range(8.0, 60.0, 1.0) var aggro_leash := 24.0        ## дальше стольких метров враг бросает погоню
@export_range(0, 3) var max_shooters := 1                  ## сколько стрелков стреляют одновременно
@export var exit_key := true                       ## люк заперт, пока не убит страж выхода (он носит ключ)
## страж с ключом стоит не у люка, а в стороне от пути, повыше: прыжками вниз до люка дойти можно, но без ключа он закрыт
@export var key_far := true
## сундуки на прямом пути к люку хуже (−1 к качеству), в далёких ответвлениях лучше (+1). Оружейный сундук не трогается
@export var loot_off_path := true
@export var hunt_after_sec := 240.0                ## охота выходит, если пробыл на этаже дольше (один раз за этаж)
@export_range(0, 8) var hunt_size := 3
@export_range(10, 200) var max_alive := 40         ## потолок живых врагов на этаже (призыв и охота не превысят)
## картинка врага выдвинута к камере на столько метров — не прячется в стене за ним (на попадания не влияет)
@export_range(0.0, 1.0, 0.05) var enemy_nudge := 0.4
## картинка врага отодвигается от ближней стены на столько (сам враг не сдвигается) — не уходит в стену
@export_range(0.0, 0.9, 0.05) var enemy_wall_gap := 0.5

@export_group("Смерть")
## Экран смерти: мир замирает, экран за death_fade секунд темнеет и размывается (как стекло окон), герой падает;
## кнопки «Возродиться» (в таверне, как раньше) и «Выйти в меню». Выключено — сразу очнуться в таверне
@export var death_screen := true
@export_range(0.2, 5.0, 0.1) var death_fade := 1.5          ## за сколько секунд темнеет, с
@export_range(0.0, 1.0, 0.05) var death_dim := 0.55          ## насколько темно в конце (0 — только размытие)
@export_range(0.0, 10.0, 0.5) var death_blur := 4.0          ## сила размытия в конце
@export var death_fall := true                               ## герой падает на землю (по кадрам, как вся анимация)
@export_range(0.1, 2.0, 0.05) var death_fall_time := 0.5     ## за сколько падает, с
@export var death_title := "Ты пала"
@export var death_killer := "Тебя убил: %s"
@export var death_respawn_text := "Возродиться"
@export var death_exit_text := "Выйти в меню"

@export_group("Удар")
@export var hitstop := true                               ## короткое замедление при попадании (выключи — не будет совсем)
@export_range(0.0, 3.0, 0.05) var hitstop_length := 1.8   ## длительность: 1 — около 0.05 с, 0.5 — вдвое короче
@export_range(0.01, 1.0, 0.01) var hitstop_speed := 0.08  ## скорость игры во время замедления (1 — без замедления)
@export_range(0.0, 0.5, 0.01) var hit_flinch := 0.18      ## враг вздрагивает от удара и на столько секунд замирает (замах не сбивает)
@export_range(0.0, 0.6, 0.01) var hit_squash := 0.25      ## насколько враг «сплющивается» от удара (0 — нет)
@export var heavy_breaks_windup := true                   ## удар тяжёлым оружием (топор, молот, булава), завершающий удар серии и удар в замедлении сбивают замах врага
@export_range(0.0, 2.0, 0.05) var swarm_hit_run := 0.3     ## стайные (крысы, псы, мыши, бесы) укусив отскакивают на столько секунд и заходят снова (0 — не отскакивают)
@export_range(0.0, 3.0, 0.05) var enemy_lunge := 1.4      ## враги ближнего боя в конце замаха делают рывок на столько метров (0 — бьют с места; отбежать уже не так просто)
@export_range(0.5, 3.0, 0.05) var enemy_aggression := 1.35   ## как часто враги бьют (×; больше — чаще, меньше пауз между ударами)
@export var enemy_feints := true                               ## кто ждёт очереди — делает ложные выпады, а не кружит молча
@export_range(1.5, 6.0, 0.1) var enemy_wait_dist := 2.6        ## на каком расстоянии ждущие кружат вокруг героя, м
@export_range(0.0, 1.0, 0.05) var enemy_strafe := 0.45         ## у самого героя между ударами шагают вбок (доля скорости; 0 — стоят)
@export_range(0.0, 1.0, 0.05) var swarm_flank := 0.4           ## доля стаи, что заходит с флангов и со спины (остальные — в лоб)

@export_group("Бой: уворот, серия, ошеломление, захват цели")
## Уворот-рывок (как в Cube World / BotW): левый Alt или двойное нажатие направления. Неуязвим на время рывка.
@export var dodge_enabled := true
@export var dodge_doubletap := true                       ## уворот двойным нажатием W/A/S/D
@export_range(3.0, 25.0, 0.5) var dodge_speed := 12.0     ## скорость рывка, м/с
@export_range(0.1, 1.0, 0.01) var dodge_time := 0.32      ## длительность рывка, с
@export_range(0.0, 1.0, 0.01) var dodge_iframes := 0.28   ## сколько из них неуязвим, с
@export_range(0.0, 60.0, 1.0) var dodge_cost := 16.0      ## выносливость за уворот
@export_range(0.0, 2.0, 0.05) var dodge_cooldown := 0.3   ## пауза между увороты, с
## Идеальный уворот (как «шквал» в BotW): увернулся в последний миг перед ударом — мир замедляется,
## твои удары сильнее. 0 — выключено
@export_range(0.0, 0.5, 0.01) var perfect_window := 0.2   ## насколько поздно надо увернуться, с
@export_range(0.5, 5.0, 0.1) var flurry_time := 1.6       ## сколько длится замедление (реальных секунд)
@export_range(0.1, 1.0, 0.05) var flurry_speed := 0.35    ## скорость мира в замедлении (ты двигаешься как обычно)
@export_range(1.0, 4.0, 0.1) var flurry_damage := 2.0     ## урон в замедлении (×)
## Серия ударов ближнего боя: удары подряд складываются в серию из 3; третий — завершающий
@export var combo_enabled := true
@export_range(0.0, 1.5, 0.05) var combo_window := 0.7     ## сколько ждать следующего удара серии, с (0 — без серий)
@export_range(1.0, 3.0, 0.05) var combo_finisher := 1.7   ## урон завершающего удара (×), он же сильнее отбрасывает и оглушает
## Ошеломление (как в Final Fantasy): удары копят шкалу у врага, полная — враг ошеломлён, получает больше урона
@export_range(0.0, 6.0, 0.1) var stagger_gain := 2.4      ## скорость набора (0 — выключено)
@export_range(0.5, 6.0, 0.1) var stagger_time := 2.5      ## сколько враг ошеломлён, с
@export_range(1.0, 3.0, 0.05) var stagger_damage := 1.5   ## урон по ошеломлённому (×)
@export_range(0.0, 1.0, 0.01) var stagger_decay := 0.12   ## шкала убывает в секунду, если не бить
## Захват цели (как Z-таргетинг): колёсико мыши (нажатие) или Z. Камера держит врага, удары и выстрелы — в него
@export var map_legend := true   ## на большой карте (M) — легенда значков и подписи деревень, пещер с уровнем
@export_range(100.0, 400.0, 2.0) var minimap_size := 184.0   ## мини-карта: размер на экране, px
@export_range(8, 60, 1) var minimap_cells := 22               ## мини-карта: сколько клеток видно от героя до края (больше — мельче)
@export_range(0.0, 0.25, 0.005) var minimap_edge_soft := 0.015 ## мини-карта: ширина растворения края (0 — резкий край, 0.12 — как было)
@export var minimap_ring := Color(1, 1, 1, 0.85)              ## обводка мини-карты (прозрачная — без обводки)
@export_range(0.0, 6.0, 0.5) var minimap_ring_width := 1.5
@export var map_arrow_camera := true                 ## стрелка на карте смотрит туда же, куда камера (выкл — куда повёрнут герой)
@export_range(0, 512, 4) var map_view_cells := 0       ## большая карта при открытии: 0 — весь мир (как раньше); число — столько клеток вокруг героя (клетка = 2 м)
@export_range(8, 200, 2) var map_zoom_min := 40         ## колесо мыши приближает карту к герою до стольких клеток поперёк (меньше — крупнее)
@export_range(0.5, 0.95, 0.05) var map_zoom_step := 0.8 ## шаг колеса: доля от видимого за один щелчок (меньше — резче)
@export var map_pixel_snap := true                       ## весь мир — целое число пикселей на клетку (чётче, но карта может быть чуть меньше экрана)
@export_range(0.0, 24.0, 0.5) var map_icon_big := 0.0     ## размер значков на большой карте, px (0 — как раньше, по размеру клетки)
@export_range(2.0, 16.0, 0.5) var map_icon_mini := 4.5    ## размер значков на мини-карте, px
@export_range(9, 32, 1) var map_label_size := 16          ## подписи деревень и пещер на большой карте, px
@export var cave_dark_backdrop := true   ## в пещерах фон за стенами тёмный и без тумана — не видно «фиолетовых точек» в щелях между кубиками
@export var cave_exit_tunnel := true   ## у старта первого этажа пещеры — углубление к белому свету: войти в него = выйти наружу
@export var cave_exit_light := 3.0   ## яркость света из этого проёма
@export var sit_enabled := true                           ## X — сесть на землю и отдохнуть (модель со скелетом садится)
@export_range(0.0, 10.0, 0.25) var sit_regen := 1.5        ## сидя: здоровья в секунду (выносливость — вдвое быстрее)
@export var lock_on := true
@export_range(5.0, 40.0, 1.0) var lock_range := 20.0
## камера при захвате цели (Z, вид от третьего лица): уходит за плечо и чуть выше, чтобы враг не прятался за головой
@export_range(-2.5, 2.5, 0.05) var lock_cam_side := 1.1     ## вбок, м (+ вправо)
@export_range(0.0, 3.0, 0.05) var lock_cam_height := 0.7    ## выше, м
@export_range(0.0, 4.0, 0.1) var lock_cam_back := 1.0       ## дальше назад, м
## куда смотрит камера: 0 — на героя, 1 — прямо на врага; между — держит в кадре обоих
@export_range(0.0, 1.0, 0.05) var lock_cam_focus := 0.55
@export_range(1.0, 30.0, 0.5) var lock_cam_smooth := 7.0   ## как плавно камера следит за целью (меньше — плавнее; враг от удара дёргается — камера нет)
@export_range(1.0, 20.0, 0.5) var lock_cam_speed := 6.0     ## как быстро камера переходит в режим захвата и обратно
@export var lock_next := true                              ## захваченный враг пал — цель сама переходит на ближайшего
@export_range(0.0, 1.0, 0.05) var lock_mouse := 0.0          ## мышь при захвате цели: 0 — камера стоит на цели, мышь её не сдвигает; 1 — крутится как обычно
@export_range(12, 96) var lock_mark_size := 30                ## треугольник над целью: размер
@export_range(0, 16) var lock_mark_outline := 3               ## его обводка (0 — без обводки)
@export var lock_mark_color := Color(1.0, 0.45, 0.35)
## Тяжёлые удары врагов: долгий красный замах, щитом не отбить — только увернуться
@export_range(0.0, 1.0, 0.01) var heavy_chance := 0.25
@export_range(1.0, 3.0, 0.05) var heavy_damage := 1.8

@export_group("Разрушаемые стены")
@export var destructible_walls := true            ## стены из вокселей можно разбивать
@export_range(0.1, 2.0, 0.05) var voxel_size := 0.5   ## размер вокселя, м (клетка = 2 м)
@export_range(0.1, 2.0, 0.05) var melee_dig_radius := 0.55   ## сколько выбивает удар оружием
@export_range(0.1, 3.0, 0.05) var kick_dig_radius := 0.7
@export_range(0.1, 4.0, 0.05) var blast_dig_radius := 1.4    ## взрывы
@export_range(0.1, 1.0, 0.05) var open_at := 0.45             ## доля выбитой стены, после которой клетка становится проходом
@export var debris := true                         ## разлетающиеся кубики

@export_group("Генератор подземелья")
## Стиль этажа:
## «Готовые комнаты» (по умолчанию) — комнаты, нарисованные в редакторе (сцены в prefab_folder), генератор
##   выбирает, поворачивает, расставляет и соединяет коридорами. Можно смешать со случайными: prefab_share.
##   Подгруппы «Случайные комнаты: …» действуют на случайную часть (стиль — mix_style).
## «Пещеры и залы» — комнаты генерирует сам: круглые залы, пещеры, извилистые норы, уступы, ямы, шахты, каскады.
## «Коробки» — сам, но только прямоугольные залы и прямые коридоры, пол ровный на ярусе.
## «Шумовые пещеры» — вся карта из шумов (залы, ходы, высоты, ущелья, озёра), настройки — cave_gen ниже.
@export_enum("Пещеры и залы", "Коробки", "Готовые комнаты", "Шумовые пещеры") var gen_style := 2
@export_dir var prefab_folder := "res://rooms"    ## папка комнат для стиля «Готовые комнаты»
## «Готовые комнаты»: доля готовых среди комнат этажа (старт и выход — всегда готовые, если такие есть).
## 1 — только готовые, 0.5 — половина готовых, половина случайных, 0 — все случайные, кроме старта и выхода
@export_range(0.0, 1.0, 0.05) var prefab_share := 0.6
## какими делать случайные комнаты рядом с готовыми
@export_enum("Пещеры и залы", "Коробки") var mix_style := 0
@export var rooms_per_floor := 9                  ## сколько комнат на этаже; с каждым этажом +1, до +4
@export_range(1, 4) var room_gap := 1             ## клеток камня между комнатами (минимум: «Коробки» — 2, «Готовые комнаты» — 3)
@export_range(0, 10) var extra_loops_min := 2     ## петли: лишние коридоры между случайными комнатами, чтобы был выбор пути
@export_range(0, 10) var extra_loops_max := 4
@export_range(0.0, 1.0, 0.05) var tunnel_trap_chance := 0.35   ## шанс сюрприза в коридоре (ловушка, лужа, обвал)

@export_subgroup("Коридоры")
## доля «каменных» коридоров; остальные — пещерные (неровные стены, сталактиты).
## В «Пещерах и залах» каменный коридор ещё и прямой с одним поворотом, пещерный — извилистая нора
@export_range(0.0, 1.0, 0.05) var straight_tunnels := 0.35
@export_range(0.0, 1.5, 0.05) var burrow_wiggle := 0.7          ## насколько петляют коридоры (0 — почти прямые)
## коридоры между комнатами разной высоты на одном ярусе — плавные спуски ступенями по 0.5 м (не в «Коробках»)
@export var tunnel_slopes := true
@export_range(2.4, 8.0, 0.1) var tunnel_height := 3.0        ## высота каменного коридора, м (высота потолка биома на коридоры не влияет)
@export_range(2.4, 8.0, 0.1) var cave_tunnel_height := 3.0   ## высота пещерного коридора и самого низкого места норы, м
@export_range(0.0, 6.0, 0.1) var burrow_height_var := 1.8    ## на сколько метров нора местами выше (по шуму)
## ширина коридоров, м. Сетка уровня — клетки по 2 м, поэтому коридор вырезается в 1–3 клетки, а лишнее
## закрывают стены: 3 м = 2 клетки, и с каждой стороны стена выступает на 0.5 м (кубики и столкновения).
## Без «Воксельного вида» стены рисуются по клеткам, и коридор будет ровно в клетку (2, 4 или 6 м)
@export_range(2.0, 6.0, 0.5) var corridor_width := 3.0

@export_subgroup("Ярусы и лестницы")
@export_range(1, 4) var zones := 3                  ## ярусов на этаже: чем дальше от старта, тем ниже ярус
@export_range(2.0, 8.0, 0.5) var zone_drop := 4.5   ## высота яруса, м (атриум — нижний зал на ярус ниже балкона)
@export_range(2, 8) var flight_cells := 3           ## длина ступенчатой лестницы на один ярус, в клетках по 2 м (меньше не будет)
@export_range(20.0, 45.0, 1.0) var flight_max_deg := 38.0   ## марш не круче этого угла: при большой высоте яруса (zone_drop) он сам станет длиннее
@export var flights := true                         ## ступенчатые лестницы между ярусами (выключено — обрывы: вниз прыжком или по верёвке, вверх стремянкой или лианой)
## комнаты одного яруса стоят выше или ниже друг друга до стольких метров, шагом 0.5 (не в «Коробках»)
@export_range(0.0, 3.0, 0.5) var room_height_jitter := 1.0

@export_subgroup("Вода и спуски («Пещеры и залы»)")
## стык ярусов без лестницы — обрыв. Доля таких обрывов с водопадом (ручей наверху, озерцо внизу — прыгать без урона)
@export_range(0.0, 1.0, 0.05) var cliff_waterfalls := 0.15
@export var atrium_waterfall := false                       ## водопад с балкона атриума в нижний зал
@export_range(0.0, 1.0, 0.05) var river_chance := 0.2       ## шанс реки или трещины поперёк простого зала
@export_range(0.0, 1.0, 0.05) var river_chasm_share := 0.55 ## из них трещина в бездну (остальное — река)
@export_range(0.0, 1.0, 0.05) var puddle_amount := 0.25     ## лужи в пещерах (0 — нет, 0.5 — как было раньше, 1 — много)
@export_range(0.0, 2.0, 0.05) var water_rooms := 0.5        ## множитель веса комнат с жидкостью: затопленный зал, огненное озеро, каскад

@export_subgroup("Случайные комнаты: формы (вес)")
@export_range(0.0, 10.0, 0.1) var shape_hall := 2.0     ## прямоугольный зал
@export_range(0.0, 10.0, 0.1) var shape_round := 1.0    ## круглый зал с неровным краем (только «Пещеры и залы»)
@export_range(0.0, 10.0, 0.1) var shape_cave := 2.0     ## пещера (только «Пещеры и залы»)
@export_range(0.0, 10.0, 0.1) var shape_pillars := 1.0  ## зал с колоннами
@export_range(0.0, 10.0, 0.1) var shape_cross := 1.0    ## крест

@export_subgroup("Случайные комнаты: размеры (клеток по 2 м)")
@export_range(3, 20) var hall_size_min := 5
@export_range(3, 20) var hall_size_max := 9
@export_range(5, 24) var cave_size_min := 10
@export_range(5, 24) var cave_size_max := 17
@export_range(5, 20) var round_size_min := 7
@export_range(5, 20) var round_size_max := 11

@export_subgroup("Случайные комнаты: детали (только «Пещеры и залы»)")
@export var cave_puddles := true                                ## лужи в просторных пещерах, их всегда можно обойти
@export_range(0.0, 1.0, 0.05) var podium_chance := 0.5          ## помост со ступенями в центре зала
@export_range(0, 8) var hall_niches_min := 2                    ## ниши в стенах зала
@export_range(0, 8) var hall_niches_max := 5
@export_range(0.0, 1.0, 0.05) var hall_rubble_chance := 0.5     ## завал камней в углу зала
## комнаты с перепадами из каталога: уступы, яма, шахта, каскад — с лестницами и лианами
@export var height_rooms := true

@export_group("Наполнение этажа")
## Что ставится на каждом этаже и где. Порядок (см. README «Как строится этаж»): торговец → алтарь → события →
## тайники → сундуки на пути → обстановка комнат по их типу (config/rooms) → факелы, бочки, грибы → враги.
@export var merchant := true                       ## торговец в одной из комнат (на этаже босса — с шансом ниже)
@export_range(0.0, 1.0, 0.05) var merchant_boss_chance := 0.5
## РЕЛИКВИИ вообще (из забегов-рогаликов). Выкл — их нет нигде: вместо реликвии падает обычный предмет,
## у торговца нет реликвий, нет алтарей и кровавого алтаря
@export var relics_enabled := false
@export var relic_altar := true                    ## алтарь с реликвией в одной из комнат
@export_range(0, 4) var events_per_floor := 2      ## комнат-событий: кровавый алтарь, фонтан, колесо, святилище
@export_range(0, 8) var closets_base := 3          ## тайников (комнатка 3×3 за проходом): столько + номер этажа…
@export_range(0, 8) var closets_extra_max := 3     ## …но прибавка не больше этой
@export_range(0.0, 1.0, 0.05) var secret_altar_chance := 0.45   ## в тайнике за трещиной: алтарь вместо сундука
@export_range(0, 4) var path_chests := 2           ## сундуков по пути к люку (1-я, 2-я… трети пути)
@export var weapon_chest := true                   ## первый из них — оружейный
@export_range(0, 6) var torches_min := 2           ## факелов на комнату: от…
@export_range(0, 6) var torches_max := 3           ## …до (в пещерах 0–1)
@export_range(0, 120) var torches_floor_max := 46  ## на весь этаж не больше
@export_range(0.0, 0.5, 0.01) var barrel_chance := 0.09       ## у стены в зале — бочка с таким шансом на клетку
@export_range(0.0, 0.5, 0.01) var barrel_chance_cave := 0.06  ## то же в пещере
@export_range(0.0, 1.0, 0.05) var crate_share := 0.35         ## доля ящиков среди бочек
@export_range(0.0, 1.0, 0.01) var explosive_share := 0.1      ## доля взрывных бочек
@export_range(0.0, 0.5, 0.01) var mushroom_chance := 0.04     ## грибы на клетке пещеры (сверх бочек)

@export_group("Этажи")
## Каждый этаж локации интереснее предыдущего: свой набор типов комнат и число ярусов.
## Наборы ниже — по умолчанию; у биома можно задать свои (BiomeDef → «Комнаты по этажам»). Выключи — весь каталог на всех этажах
@export var floor_progression := true
@export var rooms_floor_1: PackedStringArray = ["hall", "pillars", "terraces", "barracks", "library", "shrine", "grove", "collapsed"]
@export var rooms_floor_2: PackedStringArray = ["hall", "pillars", "terraces", "nest", "gauntlet", "gallery", "chasm_bridge", "flooded", "grove", "collapsed", "vault"]
@export var rooms_floor_3: PackedStringArray = ["pillars", "arena", "gallery", "chasm_bridge", "pit", "shaft", "cascade", "lava_lake", "nest", "gauntlet", "vault", "shrine"]
## ярусов на 1-м, 2-м, 3-м этаже (больше ярусов — больше перепадов высоты)
@export var zones_by_floor: PackedInt32Array = [2, 3, 3]

@export_group("Биомы на этаже")
## ярусы одного этажа — разные биомы: верх — биом локации, ниже — следующие по списку biome_order
## (свои враги, цвета, жидкость). На этаже с боссом — только биом локации.
@export var layered_biomes := true
@export var biome_order: Array[String] = ["crypt", "forest", "shroom", "flooded", "forge", "abyss"]

@export_group("Генератор пещер (шумы)")
## шумы для стиля «Шумовые пещеры», большой пещеры и воксельного вида. Открой файл — там все шумы с превью
@export var cave_gen: CaveGenDef

@export_group("Большая пещера")
## огромная пещера через все ярусы: с края видно дно и врагов внизу. Каждый раз одна из четырёх форм:
## спираль по краю, чаша уступами, трещина поперёк, провал с колоннами. Озеро на дне — не всегда
@export var big_cavern := true
@export_range(0.0, 1.0, 0.05) var cavern_chance := 0.6  ## шанс, что на этаже будет такая пещера
@export_range(10, 24) var cavern_size_min := 14     ## клеток по 2 м
@export_range(10, 28) var cavern_size_max := 18
@export_range(0.0, 1.0, 0.05) var cavern_lake := 0.3  ## озеро на дне: и шанс (+10%), и доля дна под водой

@export_group("Строительный жезл")
@export_range(0, 9) var start_ropes := 3          ## верёвок в рюкзаке в начале забега (спустить с края обрыва до низа)
## ЗОНТИК: возьми в руку (хотбар) и держи правую кнопку / F — раскрыт. В воздухе — медленно спускаешься (и без урона
## от падения), на земле — закрывает спереди как лёгкий щит; раскрыл в миг удара — парирование. Позже — укрытие от кислотного дождя
@export var umbrella := true
@export var start_umbrella := true                ## выдать зонтик (новому герою и один раз — уже созданному)
@export_range(0.5, 8.0, 0.1) var umbrella_fall := 2.0      ## скорость спуска с раскрытым зонтиком, м/с
@export_range(0.5, 2.0, 0.05) var umbrella_air := 1.15     ## насколько быстрее летишь вперёд под зонтиком
@export_range(0.0, 0.9, 0.05) var umbrella_block := 0.35   ## какую долю урона спереди забирает (щит — больше)
@export_range(30.0, 240.0, 5.0) var umbrella_angle := 140.0   ## ширина защиты спереди, градусы
@export var umbrella_color := Color(0.86, 0.36, 0.52)     ## купол (на модели героя)
## всегда в слоте 6 хотбара, запас не ограничен. Левая кнопка: клик — кубик builder_cube к грани, куда смотришь;
## держать — растёт «червь» по прицелу, круто вниз — столб под ногами поднимает тебя.
## Правая (держать) — стирает построенное; стену выкапывает, пол опускает, потолок поднимает.
## Размер и цвет кубиков — как у стен (воксельный вид: look_voxel и цвет биома)
@export var builder := true
@export_range(0.15, 1.5, 0.05) var builder_radius := 0.5    ## толщина «червя» (радиус), м
@export_range(1.0, 30.0, 0.5) var builder_speed := 7.0      ## как быстро растёт «червь», м/с
@export_range(2.0, 12.0, 0.5) var builder_reach := 6.0      ## дальше этого от тебя «червь» не уходит
@export_range(0.01, 0.3, 0.01) var builder_rate := 0.03     ## шаг роста при удержании, с (столб: подъём на кубик за 2 шага)
@export_range(0.2, 1.5, 0.05) var builder_dig_radius := 0.6 ## сколько камня выкапывает правая кнопка за раз
@export_range(0.25, 2.0, 0.25) var builder_cube := 1.0     ## кубик по клику, м (ставится по сетке этого размера)
@export_range(0.1, 0.6, 0.02) var builder_hold := 0.22     ## держишь левую дольше — уже не кубик, а «червь», с
@export_range(0.25, 2.0, 0.25) var builder_dig_step := 0.5 ## на сколько правая кнопка опускает пол / поднимает потолок за раз, м
@export_range(0.5, 8.0, 0.5) var builder_dig_depth := 3.0  ## не глубже (и не выше) стольких метров от исходного
@export_range(0.25, 2.0, 0.25) var builder_block := 0.5    ## размер кубика без воксельного вида, м
@export_range(1000, 200000, 1000) var builder_max := 60000 ## предел кубиков на этаж (чтобы не тормозило)

@export_group("Воксельный вид")
## Ровная сетка: стены, пол и потолок — из одинаковых больших кубов grid_cube, без сдвигов по шуму
## (как в Wizordum). Стены ровно по клеткам, пол и потолок плоские, у кубиков видны грани. Нужен включённый voxel_look
@export var grid_cubes := false
@export_range(0.5, 2.0, 0.5) var grid_cube := 1.0              ## размер куба в режиме ровной сетки, м (делит 2 м: 0.5, 1 или 2)
## стены, пол и потолок из маленьких кубиков с неровными краями (как в Levers and Chests).
## Ходить можно там же, где и без галочки: меняется только вид.
@export var voxel_look := true
@export_range(0.1, 1.0, 0.05) var look_voxel := 0.25          ## размер кубика, м (клетка — 2 м). Меньше — красивее и медленнее
## как лежат кубики (неровность стен, слои, рельеф пола, сосульки) — шумы в cave_gen (группа «Генератор пещер»)
## как выглядят враги, предметы, бочки, сундуки, факелы и вещи в руках:
## «Пиксели» — плоские картинки; «Объёмные спрайты» — пиксель = кубик, толщина voxel_sprite_depth;
## «Воксельные модели» — объёмные фигуры: своя модель model_folder/<имя картинки>.vox (MagicaVoxel), иначе «надутая» картинка
@export_enum("Пиксели", "Объёмные спрайты", "Воксельные модели") var sprite_look := 2
## ВРАГИ — 3D-МОДЕЛИ ИЗ КУБИКОВ (настоящие, с лапами и головой, шагают). Форма и цвета — в config/enemies → «3D-модель».
## Выкл — враги с формой «Авто» как в sprite_look выше; у кого форма выбрана явно (Человечек, Своя из частей…) — всё равно модель
@export var mob_models := true
## простые модели врагов: части-коробки с плоскими гранями, без глаз, ровный цвет без разброса
@export var mob_minimal := true
## арена («Ловушка! Выходы закрыты»): если волна не добита за столько секунд, она считается пройденной (решётки не держат вечно)
@export_range(10.0, 180.0, 5.0) var arena_wave_time := 45.0
## дальше этого (м) модель врага рисуется одним куском без шевеления лап (1 вызов отрисовки вместо 5–10). 0 — всегда по частям
@export_range(0.0, 80.0, 1.0) var mob_lod := 22.0
@export_range(0.0, 80.0, 1.0) var mob_anim_far := 30.0     ## дальше этого (м) лапы мобов двигаются реже (каждый 3-й кадр); 0 — всегда каждый кадр
## объёмные спрайты и модели (врагов и вещей) не только поворачиваются к камере по Y, но и наклоняются к ней
## (смотришь сверху — видно лицо, а не макушку). Плоские пиксельные спрайты и так смотрят по всем осям (billboard в enemy.tscn)
@export var sprite_tilt := false
@export_range(0.0, 1.0, 0.05) var sprite_tilt_amount := 1.0   ## сколько наклона: 1 — прямо на камеру, 0.5 — вполовину
@export_range(1, 8) var voxel_sprite_depth := 2       ## «Объёмные спрайты»: толщина в пикселях картинки
@export_range(0.2, 1.5, 0.05) var model_thickness := 0.6  ## «Воксельные модели» без .vox: насколько толще к середине фигуры
@export_dir var model_folder := "res://models"         ## папка с моделями .vox (имя файла = имя картинки, например skeleton.vox)

@export_group("Спутник")
## слот «Спутник» в окне героя. Пока один спутник — летающий шарик, который светит рядом
@export var pet_on := true
@export var pet_start := true                              ## выдать шарик (новому герою и один раз — уже созданному)
@export var pet_name := "Светлячок"
@export var pet_color := Color(1.0, 0.86, 0.45)
@export_range(0.1, 1.0, 0.02) var pet_size := 0.3          ## размер шарика, м
@export_range(0.0, 8.0, 0.1) var pet_glow := 0.4           ## свечение самих кубиков
@export_range(0.0, 8.0, 0.1) var pet_light := 5.0          ## яркость света ночью и в пещерах
@export_range(0.0, 1.0, 0.05) var pet_day_light := 0.15    ## днём — такая доля
@export_range(1.0, 30.0, 0.5) var pet_light_range := 12.0  ## дальность света, м
@export var pet_shadows := false                           ## свет даёт тени (красивее, но тяжелее)
@export_range(0.0, 4.0, 0.1) var pet_height := 1.0         ## высота над серединой героя (≈ голова), м
@export_range(0.1, 3.0, 0.05) var pet_orbit := 0.6         ## радиус круга вокруг головы, м
@export_range(-6.0, 6.0, 0.1) var pet_orbit_speed := 1.2   ## скорость кружения, оборотов… в радианах/с (минус — в другую сторону)
@export_range(0.0, 1.0, 0.02) var pet_bob := 0.15          ## покачивание вверх-вниз, м
@export_range(0.0, 10.0, 0.1) var pet_bob_speed := 2.2
@export_range(0.5, 20.0, 0.5) var pet_follow := 12.0       ## как быстро догоняет
@export_range(0.0, 6.0, 0.1) var pet_spin := 1.0           ## вращение

@export_group("Тест: прыжок по уровням и бессмертие")
## Включи и запусти игру: герой окажется там, где по логике мира должен быть на уровне test_level —
## с этим уровнем, очками развития, вещами под уровень, золотом и пройденной историей. F6 в игре — сделать это ещё раз.
## Пока test_on включён, герой НЕ сохраняется (test_save), чтобы настоящий герой не испортился.
@export var test_on := false
@export_range(1, 100) var test_level := 10                ## на какой уровень перебросить
@export var test_on_start := true                         ## сразу при входе в мир (выкл — только по F6)
@export var test_save := false                            ## сохранять героя в тестовом режиме (обычно выкл)
@export var test_move := true                             ## перенести в землю этого уровня (уровень земли = уровню героя)
@export_range(-5, 5) var test_land_offset := 0            ## земля на столько уровней старше/младше героя
@export var test_gear := true                             ## выдать вещи этого уровня (оружие того же вида, щит, броня, кольцо, амулет)
@export_range(-1, 3) var test_gear_rarity := -1           ## редкость вещей: -1 — случайная, как в игре; 0 обычная … 3 легендарная
@export var test_stats_auto := true                       ## раздать очки характеристик поровну (выкл — оставить нерастраченными)
@export var test_story := true                            ## пройти историю до этого уровня (шаг StoryStepDef.test_level, 0 — по шагам «Уровень»)
@export_range(1, 100) var test_story_end := 20            ## к какому уровню обычно пройдена вся история (для шагов без test_level)
@export_range(0, 2000) var test_gold_per_level := 40      ## золота за каждый уровень
@export_range(0, 20) var test_potions := 5                ## зелий лечения
@export var test_log := "res://test_log.txt"              ## куда писать, что поменялось (пусто — никуда); пишет и в лог игры
@export_subgroup("Режим бога")
@export var god_immortal := false                         ## не получать урон
@export var god_stamina := false                          ## бесконечная выносливость
@export var god_mana := false                             ## бесконечная мана
@export var god_one_hit := false                          ## враги умирают с одного удара
@export var god_unseen := false                           ## враги тебя не замечают
@export_range(0.5, 5.0, 0.1) var god_speed := 1.0         ## множитель скорости бега
@export var god_no_fall := false                          ## без урона от падения

@export_group("Содержимое")
@export var classes: Array[HeroClassDef] = []
@export var biomes: Array[BiomeDef] = []
@export var enemies: Array[EnemyDef] = []
@export var locations: Array[LocationDef] = []
## все улучшения (торговцы в таверне берут из своих списков, а этот нужен для сохранения)
@export var perks: Array[PerkDef] = []
## каталог комнат: из них собирается каждый этаж (вес, биомы, с какого этажа)
@export var rooms: Array[RoomDef] = []
