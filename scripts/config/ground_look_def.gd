@tool
class_name GroundLookDef
extends Resource
## ГЛАДКАЯ ЗЕМЛЯ: ровный рельеф с текстурами и травинками вместо кубиков. Файл — res://config/ground.tres.
## Рельеф, дороги, вода (world.tres) и биомы (config/surface_biomes) — те же: меняется только то, как земля нарисована.
## Правится при запущенной игре: изменение видно через секунду. Стрелка ↺ у поля возвращает исходное значение.
## Своё для отдельного биома (текстуры, высота и цвет травы) — в самом биоме, группа «Гладкая земля».

## ГЛАВНАЯ ГАЛОЧКА: вкл — гладкая земля и трава, выкл — кубики.
## Это та же галочка, что в игре в окне «Настройки»: при запуске из редактора они меняют друг друга
@export var smooth := true

@export_group("Трава: сколько и какая")
@export var blades := true                                  ## травинки вообще (выкл — только текстура)
@export_range(1.0, 250.0, 1.0) var density := 100.0         ## густота: травинок на м² у ног
@export_range(0.03, 2.0, 0.01) var height := 0.36           ## высота, м
@export_range(0.0, 1.0, 0.05) var height_random := 0.6      ## разброс высоты: 0 — стриженый газон, 1 — дикий луг
@export_range(2.0, 100.0, 1.0) var height_patch := 17.0     ## высокие и низкие места чередуются пятнами такой ширины, м
@export_range(0.003, 0.2, 0.001) var width := 0.026         ## ширина травинки у корня, м
@export_range(0.0, 1.0, 0.05) var width_random := 0.45      ## разброс ширины
@export_range(0.0, 1.0, 0.05) var sharp := 0.35             ## сужается к кончику сразу (1) или только на конце (0)

@export_group("Трава: пушистость")
@export_range(0.0, 1.0, 0.05) var fluff := 0.0              ## пушистость: травинок до 2.5 раз больше, они тоньше и расходятся в стороны, как мех (видеокарте тяжелее)
@export_range(0.0, 1.0, 0.05) var tufts := 0.0              ## собрана в кустики: 0 — ровный ковёр, 1 — отдельные пучки
@export_range(0.1, 3.0, 0.05) var tuft_size := 0.5          ## размер кустика, м
@export_range(0.0, 2.0, 0.05) var bend := 0.55              ## насколько травинки согнуты
@export_range(0.0, 1.5, 0.05) var light_soft := 0.25        ## свет на траве: 0 — ровный, больше — каждая травинка ловит его по-своему

@export_group("Трава: цвет")
@export var blade_color := Color(1, 1, 1, 0)                ## свой цвет травинок; прозрачность — насколько он заменяет цвет биома (0 — нисколько)
@export var tip_color := Color(1, 1, 1, 0)                  ## цвет кончиков; прозрачность — насколько он виден
@export_range(0.0, 2.0, 0.05) var tip_light := 0.55         ## кончики светлее
@export_range(0.0, 1.0, 0.05) var root_dark := 0.5          ## корни темнее
@export_range(0.0, 1.0, 0.02) var color_random := 0.36      ## разброс яркости травинок
@export_range(0.0, 1.0, 0.01) var dry_blades := 0.07        ## доля сухих травинок (цвет — dry_color)
@export_range(0.0, 1.0, 0.05) var ground_dark := 0.32       ## земля под травой темнее

@export_group("Трава: своя картинка")
## PNG с прозрачностью: травинка или кустик, корнем вниз. Пусто — обычные травинки. С картинкой ставь density 5–25
@export var blade_tex: Texture2D
@export_range(0.03, 3.0, 0.01) var blade_tex_width := 0.35  ## ширина картинки в мире, м (высота — height)
@export_range(0.0, 1.0, 0.05) var blade_tex_tint := 0.0     ## 0 — цвета картинки как нарисованы, 1 — перекрашены в цвет биома

@export_group("Трава: ветер и герой")
@export_range(0.0, 1.5, 0.02) var wind := 0.3               ## сила ветра
@export_range(0.0, 5.0, 0.1) var wind_speed := 1.3
@export_range(0.0, 360.0, 5.0) var wind_turn := 35.0        ## куда дует, градусов
@export_range(5.0, 150.0, 1.0) var wind_wave := 31.0        ## ширина волн, бегущих по полю, м
@export_range(0.0, 1.0, 0.02) var wind_shiver := 0.18       ## мелкая дрожь
@export_range(0.0, 3.0, 0.05) var push := 0.9               ## трава расступается вокруг героя, м (0 — нет)
@export_range(0.0, 2.0, 0.05) var push_power := 0.9         ## как сильно

@export_group("Трава: вдали (нагрузка)")
@export_range(8.0, 160.0, 4.0) var distance := 56.0         ## дальше — только текстура, м
@export_range(2.0, 60.0, 1.0) var full_distance := 9.0      ## до этого расстояния трава самая густая
@export_range(0.3, 3.0, 0.05) var thinning := 1.25          ## как быстро редеет дальше (оставшиеся травинки шире). Меньше — гуще и тяжелее
@export var blade_shadows := false                          ## травинки отбрасывают тени (красиво и тяжело)

@export_group("Цветы")
@export var flowers := true                                 ## сколько их — ещё и flowers биома, цвета — flower_color и flower_color_2 в world.tres
@export_range(0.0, 10.0, 0.1) var flower_amount := 2.2      ## во сколько раз больше, чем в биоме
@export_range(0.01, 0.4, 0.005) var flower_size := 0.065    ## радиус цветка, м
@export_range(0.1, 4.0, 0.05) var flower_height := 1.0      ## высота относительно травы
@export_range(3, 12) var petals := 5
@export_range(0.1, 1.5, 0.05) var petal_width := 0.5        ## ширина лепестков
@export_range(0.0, 1.0, 0.05) var flower_clumps := 1.0      ## растут полянами (0 — ровно везде)
@export_range(0.0, 1.0, 0.05) var flower_second := 0.2      ## доля второго цвета
@export var flower_center := Color(0.93, 0.77, 0.31)        ## серединка
@export var flower_tex: Texture2D                           ## своя картинка: весь цветок со стеблем, корнем вниз, PNG с прозрачностью
@export_range(0.05, 3.0, 0.05) var flower_tex_height := 0.5 ## высота картинки в мире, м

@export_group("Текстуры")
## картинки дорог — у каждого вида дороги свои: config/roads/*.tres
## рисовать без сглаживания: чёткие пиксели (для пиксель-арта)
@export var pixel_textures := false

@export_subgroup("Трава (земля под травинками)")
@export var grass_tex: Texture2D                            ## любая бесшовная картинка
@export var grass_normal: Texture2D                         ## карта нормалей (неровности), можно пусто
@export_range(0.2, 50.0, 0.1) var grass_size := 2.6         ## сколько метров занимает одна картинка
@export_range(0.1, 10.0, 0.05) var grass_stretch := 1.0      ## вытянуть картинку в высоту: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var grass_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов
@export var grass_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и на север, в долях её размера: 0.5 — на половину
@export_range(0.0, 1.0, 0.05) var grass_own_color := 0.35   ## 0 — цвет от биома (grass_color), 1 — цвет самой картинки
@export var grass_tint := Color(1, 1, 1)                    ## умножается на цвет (белый — без изменений)
@export_range(0.0, 1.0, 0.05) var grass_mix := 0.45         ## подмешать ту же картинку крупнее и под углом: не видно повтора (0 — картинка как есть)

@export_subgroup("Песок у воды и голая земля")
@export var sand_tex: Texture2D
@export var sand_normal: Texture2D
@export_range(0.2, 50.0, 0.1) var sand_size := 3.0
@export_range(0.1, 10.0, 0.05) var sand_stretch := 1.0      ## вытянуть картинку в высоту: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var sand_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов
@export var sand_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и на север, в долях её размера: 0.5 — на половину
@export_range(0.0, 1.0, 0.05) var sand_own_color := 0.35    ## 0 — sand_color из world.tres (или beach_color биома), 1 — цвет картинки
@export var sand_tint := Color(1, 1, 1)
@export_range(0.0, 1.0, 0.05) var wet := 0.28               ## у самой воды песок темнее
@export_range(0.0, 3.0, 0.05) var sand_edge_rough := 0.5    ## граница песка и травы волнами, м

@export_subgroup("Скалы")
## Крутые стены гор и скал — из кубиков, как до гладкой земли. Верх и пологие склоны остаются гладкими, с травой. Породы и рельеф ниже тогда не действуют
@export var rock_voxels := false
@export_range(0.0, 0.5, 0.01) var rock_voxel_size := 0.0    ## сторона кубика скал, м: 0 — как у всего мира (look_voxel в game_config). Меньше — тяжелее
@export_range(0.0, 1.0, 0.05) var rock_voxel_pic := 1.0     ## 1 — каждый кубик берёт цвет у породы скал, 0 — все одного цвета, cliff_color биома
@export_range(0.0, 1.0, 0.05) var rock_voxel_grass := 0.0   ## трава на уступах стен: 1 — зелёные все ступеньки, как было у земли из кубиков
## рисунок на всех скалах мира сразу крупнее или мельче, в обе стороны: 2 — вдвое крупнее, 0.5 — вдвое мельче
@export_range(0.1, 10.0, 0.05) var rock_scale := 1.0
## Порода скал: файл из res://config/cliffs — картинки, рельеф, мох. Пусто — картинка ниже, стены ровные. У биома может быть своя (cliff_look).
## С породой rock_tex, rock_size и остальное до rock_tint не действуют, как и rock_big и rock_layers: всё это есть в её файле
@export var rock_look: CliffLookDef
@export_range(0.0, 3.0, 0.05) var rock_relief := 1.0        ## рельеф всех пород сразу: 0 — стены ровные, 2 — выступы вдвое больше
@export_range(0.1, 1.0, 0.05) var rock_detail := 0.35       ## подробность рельефа, м: меньше — тоньше, но видеокарте тяжелее
@export var rock_tex: Texture2D
@export var rock_normal: Texture2D
@export_range(0.2, 100.0, 0.1) var rock_size := 7.0
@export_range(0.1, 10.0, 0.05) var rock_stretch := 1.0      ## вытянуть картинку в высоту: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var rock_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов
@export var rock_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и вверх, в долях её размера: 0.5 — на половину
@export_range(0.0, 1.0, 0.05) var rock_own_color := 0.35    ## 0 — cliff_color биома, 1 — цвет картинки
@export var rock_tint := Color(1, 1, 1)
@export_range(5.0, 89.0, 1.0) var rock_angle := 44.0        ## склон круче этого — камень вместо травы, градусов
@export_range(0.0, 1.0, 0.02) var rock_edge_soft := 0.12    ## переход травы в камень: 0 — резкий
@export_range(0.0, 1.0, 0.05) var rock_big := 0.7           ## крупные пятна поверх мелкого рисунка (0 — картинка как есть)
@export_range(0.0, 1.0, 0.05) var rock_layers := 0.4        ## горизонтальные слои породы

@export_subgroup("Неровности и блеск")
@export_range(0.0, 3.0, 0.05) var ground_bumps := 1.0       ## сила карт нормалей травы, дороги и песка
@export_range(0.0, 3.0, 0.05) var rock_bumps := 1.0         ## сила карты нормалей скал
@export_range(0.0, 1.0, 0.05) var gloss := 0.05             ## блеск земли: 0 — матовая, 1 — мокрая
@export_range(0.0, 1.0, 0.05) var blade_gloss := 0.2        ## блеск травинок

# Песок и снег удобнее крутить в игре: P → «Мир» → «Земля» → «★ Вид земли: песок, снег, луг». Там превью вблизи, видно сразу.
# Поля у них одинаковые, у снега — с приставкой snow_. Цвет самой земли и высота дюн и сугробов — в биоме
@export_group("Песок: рябь и блеск")
## на песке биомов (surface_biomes → sandy) и на берегу. Высота и форма самих дюн — в биоме, группа «Песок и дюны»
@export_range(0.0, 2.0, 0.05) var ripples := 1.0            ## рябь от ветра: насколько глубокая (0 — нет)
@export_range(0.05, 3.0, 0.01) var ripple_size := 0.32      ## от гребешка до гребешка, м
@export_range(0.0, 2.0, 0.05) var ripple_waves := 0.7       ## волны покрупнее под рябью (0 — нет)
@export_range(0.3, 12.0, 0.1) var ripple_waves_size := 2.2  ## их ширина, м
@export_range(-180.0, 180.0, 5.0) var ripple_turn := 45.0   ## куда дул ветер, градусов: рябь ложится поперёк
@export_range(0.0, 2.0, 0.05) var ripple_curve := 0.7       ## линии ряби изгибаются: 0 — прямые
@export_range(0.0, 1.0, 0.05) var ripple_sharp := 0.5       ## форма волны: 0 — ровная с обеих сторон, 1 — с одной стороны крутой обрывчик
@export_range(0.0, 1.0, 0.05) var ripple_patchy := 0.65     ## рябь пятнами: 0 — ровно везде, 1 — местами пропадает совсем
@export_range(0.0, 1.0, 0.05) var ripple_shore := 0.4       ## рябь и блеск на берегу у воды, доля от песка пустыни
@export_range(0.0, 1.0, 0.01) var ripple_dark := 0.24       ## тени в ряби: впадинки темнее, гребешки светлее
@export var sand_shade := Color(0.72, 0.42, 0.3, 0.0)       ## цвет теней: впадинки и склоны дюн; прозрачность — насколько он виден (0 — нисколько)
@export var sand_top := Color(1.0, 0.93, 0.76, 0.0)         ## цвет гребешков; прозрачность — насколько он виден
@export_range(0.0, 1.0, 0.05) var sand_spots := 0.0         ## большие светлые и тёмные пятна (0 — нет)
@export_range(3.0, 100.0, 1.0) var sand_spots_size := 23.0  ## ширина пятен, м
@export_range(0.0, 1.0, 0.05) var sand_grain := 0.0         ## комочки и зернистость вблизи
@export_range(0.0, 1.0, 0.05) var sand_pic := 1.0           ## сколько видно картинку песка (0 — ровный цвет и только рябь)
@export_range(0.0, 2.0, 0.05) var glitter := 0.7            ## песчинки искрятся на солнце (0 — нет)
@export_range(0.005, 0.1, 0.005) var glitter_size := 0.02   ## размер искры, м
@export_range(0.0, 1.0, 0.05) var sand_sheen := 0.35        ## против солнца песок отливает, как шёлк (0 — матовый)
@export_range(0.0, 1.0, 0.05) var sand_rim := 0.4           ## гребни дюн светлеют по краю, если смотреть вскользь

@export_group("Снег: волны, тени и блеск")
## на снегу биомов (surface_biomes → snowy). Высота самих сугробов — в биоме, группа «Песок и дюны».
## Всё на нуле, а snow_pic на 1 — снег ровный, каким был раньше
@export_range(0.0, 2.0, 0.05) var snow_ripples := 0.5            ## заструги, рябь от ветра: насколько глубокая (0 — нет)
@export_range(0.05, 3.0, 0.01) var snow_ripple_size := 0.7       ## от гребешка до гребешка, м
@export_range(0.0, 2.0, 0.05) var snow_waves := 0.8              ## мягкие волны покрупнее, намело ветром (0 — нет)
@export_range(0.3, 12.0, 0.1) var snow_waves_size := 4.5         ## их ширина, м
@export_range(-180.0, 180.0, 5.0) var snow_ripple_turn := 20.0   ## куда дул ветер, градусов: рябь ложится поперёк
@export_range(0.0, 2.0, 0.05) var snow_ripple_curve := 1.0       ## линии изгибаются: 0 — прямые
@export_range(0.0, 1.0, 0.05) var snow_ripple_sharp := 0.35      ## форма волны: 0 — ровная с обеих сторон, 1 — с одной стороны крутой обрывчик
@export_range(0.0, 1.0, 0.05) var snow_ripple_patchy := 0.9      ## рябь пятнами: 0 — ровно везде, 1 — местами пропадает совсем
@export_range(0.0, 1.0, 0.01) var snow_ripple_dark := 0.1        ## тени в ряби: впадинки темнее, гребешки светлее
@export var snow_shade := Color(0.52, 0.66, 0.92, 0.4)           ## цвет теней: впадинки и склоны сугробов; прозрачность — насколько он виден (0 — нисколько)
@export var snow_top := Color(1.0, 1.0, 1.0, 0.25)               ## цвет гребешков; прозрачность — насколько он виден
@export_range(0.0, 1.0, 0.05) var snow_spots := 0.1              ## большие светлые и тёмные пятна (0 — нет)
@export_range(3.0, 100.0, 1.0) var snow_spots_size := 18.0       ## ширина пятен, м
@export_range(0.0, 1.0, 0.05) var snow_grain := 0.1              ## комочки и зернистость вблизи
@export_range(0.0, 1.0, 0.05) var snow_pic := 0.3                ## сколько видно картинку земли под снегом (0 — ровный снег)
@export_range(0.0, 2.0, 0.05) var snow_glitter := 0.4            ## снежинки искрятся на солнце (0 — нет)
@export_range(0.005, 0.1, 0.005) var snow_glitter_size := 0.015  ## размер искры, м
@export_range(0.0, 1.0, 0.05) var snow_sheen := 0.25             ## против солнца снег блестит, как наст (0 — матовый)
@export_range(0.0, 1.0, 0.05) var snow_rim := 0.2                ## края сугробов светлеют, если смотреть вскользь

@export_group("Пятна на лугу")
@export var dry_color := Color(0.56, 0.54, 0.27)            ## подсохшая трава
@export_range(0.0, 1.0, 0.05) var dry_amount := 0.4         ## 0 — луг одного цвета
@export_range(5.0, 200.0, 1.0) var dry_size := 45.0         ## ширина пятен, м
@export_range(0.0, 1.0, 0.02) var spots := 0.28             ## светлые и тёмные места
@export_range(3.0, 100.0, 1.0) var spots_size := 23.0       ## их ширина, м
