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
@export var fall_safe_height := 3.2               ## падение выше этого — урон
@export var fall_damage_per_m := 7.5              ## урон за каждый метр сверх безопасного
@export var water_breaks_fall := true             ## в воду можно прыгать с любой высоты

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
## Шрифт интерфейса: Cormorant Garamond (как в dream-fields) или прежний стандартный шрифт Godot с прежними размерами
## Лимит кадров в секунду (0 — без лимита; на Mac с vsync обычно 60/120)
@export_range(0, 360, 1) var fps_limit := 0
## Анимация «рывками», как стоп-моушен: модели и спрайты меняют позу N раз в секунду, а игра и камера идут плавно.
## 0 — плавно. 8–12 — заметные рывки
@export_range(0, 60, 1) var anim_fps := 0
@export_enum("Cormorant Garamond", "Старый (стандартный)") var ui_font := 0
## Чёткость на Retina/HiDPI: интерфейс и шрифты рисуются в полном разрешении экрана, а 3D — в этой доле.
## 0 = авто: 3D как раньше (на Retina ×2 — половина), т.е. игра не тяжелее прежнего. 1 = 3D тоже в полном разрешении.
@export_range(0.0, 1.0, 0.05) var render_scale_3d := 0.0
@export var ui_glass := true                      ## панели и окна — «стекло»: размывают то, что под ними (шейдер scenes/ui/glass_panel.gdshader). Цвета/рамки/скругления — в scenes/ui/game_theme.tres
@export_range(0.0, 10.0, 0.5) var ui_blur := 3.0  ## сила размытия под панелями
@export var ui_glass_slots := true                ## ячейки хотбара и инвентаря тоже стеклянные
@export var ui_glass_hud := false   ## размытие и под ячейками хотбара во время игры (стоит FPS: экран размывается каждый кадр). Окна размыты всегда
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
@export var weapon_hand_rot := Vector3(-90.0, 0.0, -45.0)           ## поворот в руке, градусы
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
@export_range(0.1, 5.0, 0.05) var enemy_hp_mult := 1.0
@export_range(0.1, 5.0, 0.05) var enemy_damage_mult := 1.5
@export_range(0.1, 3.0, 0.05) var enemy_speed_mult := 1.25
## враг идёт не медленнее этой доли шага героя (0.6 при шаге 5.3 — 3.2 м/с); быстрые остаются быстрыми.
## Шагом от погони не уйти, бегом — пока хватает выносливости
@export_range(0.0, 1.2, 0.05) var enemy_min_speed := 0.6
@export_range(0.0, 1.0, 0.01) var enemy_hp_per_floor := 0.22      ## +22% здоровья врагов за этаж
@export_range(0.0, 1.0, 0.01) var enemy_damage_per_floor := 0.15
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

@export_group("Удар")
@export var hitstop := true                               ## короткое замедление при попадании (выключи — не будет совсем)
@export_range(0.0, 3.0, 0.05) var hitstop_length := 1.0   ## длительность: 1 — около 0.05 с, 0.5 — вдвое короче
@export_range(0.01, 1.0, 0.01) var hitstop_speed := 0.08  ## скорость игры во время замедления (1 — без замедления)

@export_group("Бой: уворот, серия, ошеломление, захват цели")
## Уворот-рывок (как в Cube World / BotW): левый Alt или двойное нажатие направления. Неуязвим на время рывка.
@export var dodge_enabled := false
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
@export var combo_enabled := false
@export_range(0.0, 1.5, 0.05) var combo_window := 0.7     ## сколько ждать следующего удара серии, с (0 — без серий)
@export_range(1.0, 3.0, 0.05) var combo_finisher := 1.7   ## урон завершающего удара (×), он же сильнее отбрасывает и оглушает
## Ошеломление (как в Final Fantasy): удары копят шкалу у врага, полная — враг ошеломлён, получает больше урона
@export_range(0.0, 6.0, 0.1) var stagger_gain := 2.4      ## скорость набора (0 — выключено)
@export_range(0.5, 6.0, 0.1) var stagger_time := 2.5      ## сколько враг ошеломлён, с
@export_range(1.0, 3.0, 0.05) var stagger_damage := 1.5   ## урон по ошеломлённому (×)
@export_range(0.0, 1.0, 0.01) var stagger_decay := 0.12   ## шкала убывает в секунду, если не бить
## Захват цели (как Z-таргетинг): колёсико мыши (нажатие) или Z. Камера держит врага, удары и выстрелы — в него
@export var lock_on := true
@export_range(5.0, 40.0, 1.0) var lock_range := 20.0
## камера при захвате цели (Z, вид от третьего лица): уходит за плечо и чуть выше, чтобы враг не прятался за головой
@export_range(-2.5, 2.5, 0.05) var lock_cam_side := 1.1     ## вбок, м (+ вправо)
@export_range(0.0, 3.0, 0.05) var lock_cam_height := 0.7    ## выше, м
@export_range(0.0, 4.0, 0.1) var lock_cam_back := 1.0       ## дальше назад, м
## куда смотрит камера: 0 — на героя, 1 — прямо на врага; между — держит в кадре обоих
@export_range(0.0, 1.0, 0.05) var lock_cam_focus := 0.55
@export_range(1.0, 20.0, 0.5) var lock_cam_speed := 6.0     ## как быстро камера переходит в режим захвата и обратно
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
## Выкл — враги как в sprite_look выше
@export var mob_models := true
## объёмные спрайты и модели (врагов и вещей) не только поворачиваются к камере по Y, но и наклоняются к ней
## (смотришь сверху — видно лицо, а не макушку). Плоские пиксельные спрайты и так смотрят по всем осям (billboard в enemy.tscn)
@export var sprite_tilt := false
@export_range(0.0, 1.0, 0.05) var sprite_tilt_amount := 1.0   ## сколько наклона: 1 — прямо на камеру, 0.5 — вполовину
@export_range(1, 8) var voxel_sprite_depth := 2       ## «Объёмные спрайты»: толщина в пикселях картинки
@export_range(0.2, 1.5, 0.05) var model_thickness := 0.6  ## «Воксельные модели» без .vox: насколько толще к середине фигуры
@export_dir var model_folder := "res://models"         ## папка с моделями .vox (имя файла = имя картинки, например skeleton.vox)

@export_group("Содержимое")
@export var classes: Array[HeroClassDef] = []
@export var biomes: Array[BiomeDef] = []
@export var enemies: Array[EnemyDef] = []
@export var locations: Array[LocationDef] = []
## все улучшения (торговцы в таверне берут из своих списков, а этот нужен для сохранения)
@export var perks: Array[PerkDef] = []
## каталог комнат: из них собирается каждый этаж (вес, биомы, с какого этажа)
@export var rooms: Array[RoomDef] = []
