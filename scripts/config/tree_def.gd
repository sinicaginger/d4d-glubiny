@tool
class_name TreeDef
extends Resource
## ПОРОДА дерева (любого: от куста до великана): вся форма — здесь. Свои файлы клади в res://config/trees/.
## Где растёт — решает биом: группа «Деревья» → trees (перетащи туда файлы пород).
## Крутить удобно в сцене res://scenes/tree_preview.tscn: выбери узел TreePreview, перетащи туда этот файл —
## дерево перестраивается сразу, как меняешь поле.
## Размер кубика общий для мира (look_voxel × prop_voxel), здесь его нет. Длины — в метрах, углы — в градусах.
## Vector2 «от и до» — каждое дерево берёт случайное значение между ними.

@export var title := "Дуб"
@export var height := Vector2(12.0, 19.0)                   ## высота дерева, м
## сколько клеток (по 2 м) вокруг остаются свободными от других деревьев и камней: 0 — вплотную, 3–4 — большое дерево
@export_range(0, 12) var space := 1
@export var collision := true                               ## у ствола есть столкновение (не пройти насквозь)
@export var collision_crown := true                         ## у кроны есть столкновение (цилиндр по листве; можно встать сверху)
@export var collision_roots := true                         ## у корней есть столкновение (низкий цилиндр вокруг ствола)
@export_range(0.3, 1.2, 0.05) var collision_crown_size := 0.8   ## ширина цилиндра кроны × ширины листвы
@export_range(0.3, 1.2, 0.05) var collision_roots_size := 0.75  ## ширина цилиндра корней × размаха корней

@export var rain_dry := true                                ## под кроной сухо в дождь, если она шире полутора метров от середины (погода → tree_drip)

@export_group("Ствол")
@export_range(0.005, 0.15, 0.001) var trunk_thickness := 0.042   ## радиус ствола = доля высоты…
@export var trunk_radius_limits := Vector2(0.45, 1.1)       ## …но не тоньше и не толще, м
@export_range(1.0, 2.5, 0.05) var trunk_flare := 1.2        ## у земли толще во столько раз
## до какой доли высоты идёт ствол (развилка). У ствола «до макушки» — где начинается крона
@export var fork_height := Vector2(0.28, 0.38)
@export var trunk_to_top := false                           ## ствол идёт до самой макушки, ветви растут вдоль него (сосна, берёза)
@export var lean := Vector2(0.0, 0.05)                      ## наклон: на сколько верх уходит вбок (доля высоты)
@export_range(0.0, 1.0, 0.01) var knee := 0.0               ## колено: ствол сначала идёт прямее, потом уходит в наклон (зонтичное)
@export_range(0.0, 3.0, 0.05) var twist := 0.0              ## кривизна: ствол из нескольких колен (× радиус ствола)
@export_range(2, 8) var twist_segments := 4                 ## сколько колен

@export_group("Корни")
@export var roots := Vector2i(4, 6)                         ## сколько корней
@export_range(0.0, 4.0, 0.05) var root_length := 1.0        ## длина (× 2.7 радиуса ствола)
@export_range(0.0, 4.0, 0.05) var root_height := 1.0        ## откуда выходят: × радиус ствола над землёй (высокие — «контрфорсы»)
@export_range(0.1, 1.5, 0.05) var root_thickness := 0.75    ## толщина корня у ствола (× радиус ствола)

@export_group("Главные ветви")
@export var limbs := Vector2i(3, 5)                         ## сколько главных ветвей
@export var limb_angle := Vector2(26.0, 54.0)               ## угол над горизонтом, ° (0 — вбок, 90 — вверх, минус — вниз)
@export var limb_length := Vector2(0.42, 0.55)              ## длина: доля высоты над развилкой
@export_range(0.1, 1.0, 0.01) var limb_thickness := 0.72    ## толщина у основания (× радиус ствола)
@export var limb_zone := Vector2(0.4, 0.88)                 ## (ствол до макушки) на какой доле высоты растут ветви
@export var limb_reach := Vector2(1.6, 3.0)                 ## (ствол до макушки) длина ветви, м

@export_group("Ветвление")
@export_range(0, 5) var depth := 2                          ## сколько раз ветви ветвятся дальше (0 — главные ветви без детей)
@export var kids := Vector2i(2, 3)                          ## на сколько ветвей делится конец ветки
@export var kid_angle := Vector2(20.0, 43.0)                ## угол отхода дочерней ветви от родительской, °
@export var kid_length := Vector2(0.6, 0.78)                ## длина дочерней ветви (× родительской)
@export_range(0.3, 1.0, 0.01) var taper := 0.66             ## к концу ветки радиус × это
@export_range(0.0, 1.0, 0.01) var flatten := 0.25           ## ветви уходят вширь, а не вверх (0 — как растут, 1 — горизонтально)
@export_range(-0.5, 0.5, 0.01) var branch_up := 0.12        ## добавка вверх к направлению дочерних ветвей
@export var tip_rise := Vector2(0.02, 0.12)                 ## концы веток приподняты (доля длины)
@export_range(0.0, 0.4, 0.01) var wobble := 0.12            ## изгиб ветки в середине (доля длины)

@export_group("Листва")
## как растёт листва: шапки на концах ветвей (дуб, сакура, берёза), ярусы вдоль ствола (сосна), плоский зонтик
@export_enum("Шапки на концах ветвей", "Ярусы вдоль ствола", "Плоский зонтик", "Пальма: длинные листья с макушки") var crown_style := 0
@export var leaf_size := Vector2(1.7, 2.6)                  ## радиус шапки, м
@export var leaf_flatness := Vector2(0.55, 0.75)            ## высота шапки / ширина (1 — шар, 0.3 — блин)
@export_range(-1.0, 1.0, 0.05) var leaf_bottom := -0.75     ## срез снизу (−1 — без среза, 0 — полушар)
@export_range(0.0, 0.8, 0.01) var leaf_gaps := 0.22         ## рваный край и просветы
@export_range(0.0, 1.0, 0.01) var leaf_spots := 0.3         ## доля пятен второго цвета
@export_range(1, 8) var leaf_spot_size := 3                 ## размер пятен, кубиков
@export_range(0.0, 1.0, 0.01) var mid_pads := 0.5           ## шанс подушки листвы посреди ветки (крона гуще)
@export var top_cap := true                                 ## шапка над развилкой, чтобы в центре не было дыры
@export var top_cap_size := Vector2(2.4, 3.2)               ## её радиус, м
@export_range(0.0, 0.6, 0.01) var leaf_shade := 0.25        ## низ кроны темнее

@export_group("Ярусы (сосна)")
@export_range(0.8, 6.0, 0.1) var tier_step := 2.3           ## шаг между ярусами, м
@export var tier_width := Vector2(0.27, 0.06)               ## радиус нижнего и верхнего яруса (доля высоты)
@export_range(0.1, 1.0, 0.01) var tier_flatness := 0.26     ## высота яруса / ширина
@export_range(0.0, 1.0, 0.01) var tier_droop := 0.28        ## ветви яруса свисают
@export var tier_branches := Vector2i(5, 7)                 ## ветвей в ярусе
@export_range(0.0, 1.0, 0.01) var tier_inner := 0.62        ## второй, узкий слой над каждым ярусом (0 — нет)

@export_group("Зонтик")
@export var pad_size := Vector2(2.4, 3.3)                   ## радиус «блинов» листвы, м
@export_range(0.05, 0.6, 0.01) var pad_flatness := 0.2      ## толщина блина / ширина
@export var center_pad := true                              ## общий блин над серединой

@export_group("Пальма")
@export var fronds := Vector2i(9, 12)                       ## сколько листьев
@export var frond_length := Vector2(3.0, 4.2)               ## длина листа, м
@export var frond_angle := Vector2(5.0, 60.0)               ## под каким углом лист выходит из макушки, ° (90 — вверх)
@export_range(0.0, 2.0, 0.05) var frond_droop := 1.0        ## как сильно конец листа свисает
@export_range(0.1, 2.0, 0.05) var frond_width := 0.9        ## ширина листа, м
@export var coconuts := Vector2i(0, 4)                      ## кокосов под листьями
@export var coconut_color := Color(0.33, 0.2, 0.1)

@export_group("Свисающие пряди (ива)")
@export_range(0.0, 20.0, 0.1) var strands := 0.0            ## густота прядей с краёв шапок (0 — нет)
@export var strand_length := Vector2(0.35, 0.85)            ## длина (доля высоты от шапки до земли)
@export_range(0.0, 1.0, 0.01) var strand_wide := 0.35       ## доля прядей в два кубика

@export_group("Цвета")
## брать цвета стволов и крон из биома (biome → «Цвета» trunk_color / leaf_color) вместо цветов ниже
@export var biome_colors := false
@export var bark := Color(0.36, 0.24, 0.14)                 ## кора
@export var leaf := Color(0.25, 0.55, 0.18)                 ## листва
@export var leaf2 := Color(0.35, 0.66, 0.25)                ## листва, второй цвет (пятна)
@export_range(0.0, 1.0, 0.01) var bark_marks := 0.0         ## чёрточки на коре (берёза)
@export var bark_marks_color := Color(0.16, 0.15, 0.14)

@export_group("Реалистичный вид")
## Как дерево выглядит при галочке real в config/real_look.tres. Форма (ствол, ветви, шапки) — та же, что задана выше.
## «Сама»: сосновые ярусы — иголки, розовая листва — цветы, берёза — мелкие листья, остальные — листья
@export_enum("Сама", "Листья", "Мелкие листья", "Иголки", "Цветы") var real_leaf := 0
@export var real_leaf_tex: Texture2D                        ## своя картинка веточки с листьями (PNG с прозрачностью); пусто — из real_look.tres
@export var real_bark_tex: Texture2D                        ## своя картинка коры; пусто — из real_look.tres
@export_range(0.2, 3.0, 0.05) var real_leaf_size := 1.0     ## размер веточек × общего
@export_range(0.0, 3.0, 0.05) var real_leaf_amount := 1.0   ## густота листвы × общей
## своя готовая модель (.glb или сцена) вместо собранного дерева: основание ствола — в нуле, ростом станет как дерево
@export var real_model: PackedScene
