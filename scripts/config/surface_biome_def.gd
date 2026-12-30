@tool
class_name SurfaceBiomeDef
extends Resource
## БИОМ НАДМИРА (поверхности): луга, холмы, пустыня, снега… Один файл — один биом: res://config/surface_biomes/*.tres.
## Как он выглядит, что на нём растёт, какой там климат и воздух — всё здесь и больше нигде.
## В мире есть ровно те биомы, у которых стоит enabled. Место им находится само: биом земли лежит на своей земле
## (config/zones/*.tres → biome), биом с patches — пятнами поверх земель, остальные занимают земли, чей биом выключен,
## а если таких нет — тоже ложатся пятнами. Включать и пробовать удобнее в игре: P → «Мир» → «Биомы».
## Новый биом: там же кнопка «Создать», или продублируй файл и поменяй id и title.
## (Биомы ПОДЗЕМЕЛИЙ — другое: BiomeDef, res://config/biomes.)

@export var enabled := true                               ## есть в мире. Выключен — его место занимают включённые
@export var id := "meadow"                                ## короткое имя латиницей, у каждого биома своё
@export var title := "Луга"                               ## название: видно в игре при входе в пятно и в проверке мира

@export_group("Пятнами поверх земель")
## лежит большими пятнами поверх любых земель. Так сделаны пустыня и снега, выбирать биом в земле для этого не нужно.
## Жаркие и холодные всегда в разных сторонах карты, у каждого сида — по-своему.
## Размер пятен — world.tres → «Биомы и земли»
@export var patches := false
@export_range(0.0, 0.5, 0.01) var share := 0.18            ## какую часть карты (дальше from_home) занимает
@export_range(0.0, 1.0, 0.01) var from_home := 0.24        ## не ближе к дому: доля пути до края карты
## не ближе к родной деревне и началу игры, м (0 — хватит from_home). Запоминается, когда мир создаётся: уже начатые миры
## не меняются. На маленькой карте — не дальше 60 % пути до края, чтобы биому осталось место
@export_range(0.0, 1500.0, 10.0) var from_start := 0.0

@export_group("Цвета")
@export var grass_color := Color(0.33, 0.55, 0.22)        ## верх клеток (трава, мох, камень)
@export var cliff_color := Color(0.42, 0.33, 0.24)        ## бока уступов и обрывов
## цвет берега у воды в этом биоме (альфа 0 — sand_color мира)
@export var beach_color := Color(1, 1, 1, 0)

@export_group("Климат")
## днём: 0 — обычно, 1 — пекло, −1 — мороз (0.5 — вдвое слабее). Скорости, урон и защита — world.tres → «Усталость, холод и жара».
## Работает в любом биоме: можно сделать холодной или жаркой любую землю
@export_range(-1.0, 1.0, 0.05) var climate := 0.0
@export_range(-1.0, 1.0, 0.05) var climate_night := 0.0   ## то же ночью (на рассвете и закате — посередине)
@export var enter_text := ""                               ## строка при входе в биом (пусто — без неё)
@export_range(0.0, 1.0, 0.05) var air := 0.0               ## снег или пыль в воздухе: сколько (0 — нет)
@export var air_color := Color(1, 1, 1, 0.9)
@export_range(0.01, 0.3, 0.005) var air_size := 0.05       ## размер кубика-снежинки, м
@export_range(0.0, 20.0, 0.1) var air_fall := 1.6          ## падает вниз, м/с
@export_range(0.0, 30.0, 0.1) var air_wind := 0.8          ## несёт ветром вбок, м/с

@export_group("Атмосфера")
## поверх суток (config/day_cycle.tres) и погоды: множители, белый / 1 — без изменений. Переход между биомами плавный.
## В пятне (patches) умножается ещё и атмосфера земли под ним.
## Оттенки неба и тумана действуют в то время суток, где у биома нет своих (группы «Небо и туман: …» ниже)
@export var fog_tint := Color(1, 1, 1)                    ## оттенок тумана
@export_range(0.0, 8.0, 0.05) var fog_density_mul := 1.0  ## гуще / реже туман
@export var sky_tint := Color(1, 1, 1)                    ## оттенок неба
@export var light_tint := Color(1, 1, 1)                  ## оттенок солнца и рассеянного света
@export_range(0.0, 3.0, 0.05) var light_mul := 1.0        ## ярче / темнее

# Четыре одинаковые группы: рассвет, день, закат, ночь. Удобнее крутить в игре: P → «Мир» → «★ Небо и туман биомов».
# Между временами суток и между биомами всё перетекает плавно. Погода и захваченные вышки ложатся поверх.
@export_group("Небо и туман: рассвет")
## свои небо и туман в это время суток. Выкл — общие из config/day_cycle.tres с оттенками из «Атмосферы»
@export var dawn_own := false
@export var dawn_sky_top := Color(0.25, 0.35, 0.7)  ## небо над головой
@export var dawn_sky_horizon := Color(1.0, 0.62, 0.45)  ## небо у горизонта
@export var dawn_ground_horizon := Color(0.9, 0.58, 0.45)  ## сразу под горизонтом (видно с высоты)
@export var dawn_ground_bottom := Color(0.35, 0.35, 0.45)  ## глубоко под горизонтом (видно с высоты)
@export_range(0.0, 4.0, 0.01) var dawn_sky_energy := 0.8  ## яркость неба
@export_range(0.0, 3.0, 0.05) var dawn_sun_rays := 1.0  ## сила лучей солнца (ночью — луны): 0 — лучей нет
@export_range(0.0, 1.0, 0.05) var dawn_stars := 0.0  ## сколько видно звёзд
@export_range(0.0, 1.0, 0.05) var dawn_milky_way := 0.0  ## Млечный путь
@export_range(0.0, 1.0, 0.05) var dawn_cloud_alpha := 1.0  ## сколько видно облаков: 0 — облаков нет
@export var dawn_cloud_tint := Color(1, 1, 1)  ## оттенок облаков (белый — без изменений)
@export var dawn_fog_color := Color(0.95, 0.66, 0.55)  ## цвет тумана
@export_range(0.0, 4.0, 0.01) var dawn_fog_amount := 0.78  ## густота: 0 — тумана нет, до 1 — всё заметнее, но даль ещё видна, 1 — у конца тумана не видно ничего, больше 1 — конец подходит ближе (2 — примерно вдвое)
@export_range(0.0, 300.0, 1.0) var dawn_fog_near := 10.0  ## где туман начинается, м от камеры: ближе всё чистое
@export_range(0.0, 1000.0, 5.0) var dawn_fog_far := 0.0  ## дальность: где туман закрывает всё, м (0 — у конца видимости мира, дальше него не бывает)
@export_range(0.2, 6.0, 0.02) var dawn_fog_curve := 0.66  ## как туман нарастает: меньше 1 — дымка уже рядом, 1 — ровно, больше — вблизи чисто, а вдали стена
@export_range(0.0, 3.0, 0.01) var dawn_fog_energy := 1.0  ## яркость тумана: 1 — ровно его цвет, меньше — темнее, больше — светится
@export_range(0.0, 1.0, 0.01) var dawn_fog_sky_affect := 0.06  ## сколько тумана ложится на само небо
@export_range(0.0, 1.0, 0.01) var dawn_fog_low := 0.0  ## туман в низинах, у воды и в ямах: 0 — нет, 0.1 — лёгкий, 0.5 — как молоко
@export_range(0.0, 40.0, 0.5) var dawn_fog_low_top := 4.0  ## до какой высоты над водой он поднимается, м

@export_group("Небо и туман: день")
## свои небо и туман в это время суток. Выкл — общие из config/day_cycle.tres с оттенками из «Атмосферы»
@export var day_own := false
@export var day_sky_top := Color(0.05, 0.3, 0.95)  ## небо над головой
@export var day_sky_horizon := Color(0.45, 0.7, 1.0)  ## небо у горизонта
@export var day_ground_horizon := Color(0.45, 0.7, 1.0)  ## сразу под горизонтом (видно с высоты)
@export var day_ground_bottom := Color(0.315, 0.49, 0.7)  ## глубоко под горизонтом (видно с высоты)
@export_range(0.0, 4.0, 0.01) var day_sky_energy := 1.0  ## яркость неба
@export_range(0.0, 3.0, 0.05) var day_sun_rays := 0.5  ## сила лучей солнца (ночью — луны): 0 — лучей нет
@export_range(0.0, 1.0, 0.05) var day_stars := 0.0  ## сколько видно звёзд
@export_range(0.0, 1.0, 0.05) var day_milky_way := 0.0  ## Млечный путь
@export_range(0.0, 1.0, 0.05) var day_cloud_alpha := 1.0  ## сколько видно облаков: 0 — облаков нет
@export var day_cloud_tint := Color(1, 1, 1)  ## оттенок облаков (белый — без изменений)
@export var day_fog_color := Color(0.38, 0.608, 1.0)  ## цвет тумана
@export_range(0.0, 4.0, 0.01) var day_fog_amount := 1.0  ## густота: 0 — тумана нет, до 1 — всё заметнее, но даль ещё видна, 1 — у конца тумана не видно ничего, больше 1 — конец подходит ближе (2 — примерно вдвое)
@export_range(0.0, 300.0, 1.0) var day_fog_near := 10.0  ## где туман начинается, м от камеры: ближе всё чистое
@export_range(0.0, 1000.0, 5.0) var day_fog_far := 0.0  ## дальность: где туман закрывает всё, м (0 — у конца видимости мира, дальше него не бывает)
@export_range(0.2, 6.0, 0.02) var day_fog_curve := 0.66  ## как туман нарастает: меньше 1 — дымка уже рядом, 1 — ровно, больше — вблизи чисто, а вдали стена
@export_range(0.0, 3.0, 0.01) var day_fog_energy := 1.0  ## яркость тумана: 1 — ровно его цвет, меньше — темнее, больше — светится
@export_range(0.0, 1.0, 0.01) var day_fog_sky_affect := 0.0  ## сколько тумана ложится на само небо
@export_range(0.0, 1.0, 0.01) var day_fog_low := 0.0  ## туман в низинах, у воды и в ямах: 0 — нет, 0.1 — лёгкий, 0.5 — как молоко
@export_range(0.0, 40.0, 0.5) var day_fog_low_top := 4.0  ## до какой высоты над водой он поднимается, м

@export_group("Небо и туман: закат")
## свои небо и туман в это время суток. Выкл — общие из config/day_cycle.tres с оттенками из «Атмосферы»
@export var dusk_own := false
@export var dusk_sky_top := Color(0.2, 0.2, 0.5)  ## небо над головой
@export var dusk_sky_horizon := Color(0.45, 0.7, 1.0)  ## небо у горизонта
@export var dusk_ground_horizon := Color(0.9, 0.42, 0.28)  ## сразу под горизонтом (видно с высоты)
@export var dusk_ground_bottom := Color(0.3, 0.25, 0.35)  ## глубоко под горизонтом (видно с высоты)
@export_range(0.0, 4.0, 0.01) var dusk_sky_energy := 2.09  ## яркость неба
@export_range(0.0, 3.0, 0.05) var dusk_sun_rays := 1.0  ## сила лучей солнца (ночью — луны): 0 — лучей нет
@export_range(0.0, 1.0, 0.05) var dusk_stars := 0.0  ## сколько видно звёзд
@export_range(0.0, 1.0, 0.05) var dusk_milky_way := 0.0  ## Млечный путь
@export_range(0.0, 1.0, 0.05) var dusk_cloud_alpha := 1.0  ## сколько видно облаков: 0 — облаков нет
@export var dusk_cloud_tint := Color(1, 1, 1)  ## оттенок облаков (белый — без изменений)
@export var dusk_fog_color := Color(0.878, 0.49, 0.352)  ## цвет тумана
@export_range(0.0, 4.0, 0.01) var dusk_fog_amount := 1.0  ## густота: 0 — тумана нет, до 1 — всё заметнее, но даль ещё видна, 1 — у конца тумана не видно ничего, больше 1 — конец подходит ближе (2 — примерно вдвое)
@export_range(0.0, 300.0, 1.0) var dusk_fog_near := 10.0  ## где туман начинается, м от камеры: ближе всё чистое
@export_range(0.0, 1000.0, 5.0) var dusk_fog_far := 0.0  ## дальность: где туман закрывает всё, м (0 — у конца видимости мира, дальше него не бывает)
@export_range(0.2, 6.0, 0.02) var dusk_fog_curve := 0.66  ## как туман нарастает: меньше 1 — дымка уже рядом, 1 — ровно, больше — вблизи чисто, а вдали стена
@export_range(0.0, 3.0, 0.01) var dusk_fog_energy := 1.0  ## яркость тумана: 1 — ровно его цвет, меньше — темнее, больше — светится
@export_range(0.0, 1.0, 0.01) var dusk_fog_sky_affect := 0.11  ## сколько тумана ложится на само небо
@export_range(0.0, 1.0, 0.01) var dusk_fog_low := 0.0  ## туман в низинах, у воды и в ямах: 0 — нет, 0.1 — лёгкий, 0.5 — как молоко
@export_range(0.0, 40.0, 0.5) var dusk_fog_low_top := 4.0  ## до какой высоты над водой он поднимается, м

@export_group("Небо и туман: ночь")
## свои небо и туман в это время суток. Выкл — общие из config/day_cycle.tres с оттенками из «Атмосферы»
@export var night_own := false
@export var night_sky_top := Color(0.0, 0.0, 0.184)  ## небо над головой
@export var night_sky_horizon := Color(0.45, 0.7, 1.0)  ## небо у горизонта
@export var night_ground_horizon := Color(0.06, 0.08, 0.16)  ## сразу под горизонтом (видно с высоты)
@export var night_ground_bottom := Color(0.03, 0.04, 0.08)  ## глубоко под горизонтом (видно с высоты)
@export_range(0.0, 4.0, 0.01) var night_sky_energy := 1.15  ## яркость неба
@export_range(0.0, 3.0, 0.05) var night_sun_rays := 0.2  ## сила лучей солнца (ночью — луны): 0 — лучей нет
@export_range(0.0, 1.0, 0.05) var night_stars := 1.0  ## сколько видно звёзд
@export_range(0.0, 1.0, 0.05) var night_milky_way := 1.0  ## Млечный путь
@export_range(0.0, 1.0, 0.05) var night_cloud_alpha := 1.0  ## сколько видно облаков: 0 — облаков нет
@export var night_cloud_tint := Color(1, 1, 1)  ## оттенок облаков (белый — без изменений)
@export var night_fog_color := Color(0.227, 0.306, 0.445)  ## цвет тумана
@export_range(0.0, 4.0, 0.01) var night_fog_amount := 1.0  ## густота: 0 — тумана нет, до 1 — всё заметнее, но даль ещё видна, 1 — у конца тумана не видно ничего, больше 1 — конец подходит ближе (2 — примерно вдвое)
@export_range(0.0, 300.0, 1.0) var night_fog_near := 10.0  ## где туман начинается, м от камеры: ближе всё чистое
@export_range(0.0, 1000.0, 5.0) var night_fog_far := 0.0  ## дальность: где туман закрывает всё, м (0 — у конца видимости мира, дальше него не бывает)
@export_range(0.2, 6.0, 0.02) var night_fog_curve := 0.66  ## как туман нарастает: меньше 1 — дымка уже рядом, 1 — ровно, больше — вблизи чисто, а вдали стена
@export_range(0.0, 3.0, 0.01) var night_fog_energy := 1.0  ## яркость тумана: 1 — ровно его цвет, меньше — темнее, больше — светится
@export_range(0.0, 1.0, 0.01) var night_fog_sky_affect := 0.0  ## сколько тумана ложится на само небо
@export_range(0.0, 1.0, 0.01) var night_fog_low := 0.0  ## туман в низинах, у воды и в ямах: 0 — нет, 0.1 — лёгкий, 0.5 — как молоко
@export_range(0.0, 40.0, 0.5) var night_fog_low_top := 4.0  ## до какой высоты над водой он поднимается, м

@export_group("Рельеф")
@export_range(-10.0, 20.0, 0.5) var base_height := 0.0    ## средняя высота земли, м
@export_range(0.0, 20.0, 0.5) var hill_height := 2.0      ## размах холмов, м (± от средней)
## шаг высоты: 0.5 — плавные склоны (заходишь пешком), 2–4 — террасы с обрывами (обрывы получают лестницы)
@export_range(0.5, 6.0, 0.5) var terrace := 0.5
## перепад между соседними клетками в этом биоме, м (0 — как max_step мира). 3–6 — обрывы и скалы
@export_range(0.0, 8.0, 0.5) var max_step := 0.0
## сколько здесь скал и гор относительно мира (world.tres → «Скалы и горы»): 1 — как везде, 0 — открытая земля
@export_range(0.0, 1.0, 0.05) var cliffs_mul := 1.0

@export_group("Песок и дюны")
## есть ли на земле песчаная рябь и блеск (сами они — config/ground.tres → «Песок: рябь и блеск»): 0 — нет, 1 — да.
## −1 — само: песочный grass_color без травинок — песок
@export_range(-1.0, 1.0, 0.05) var sandy := -1.0
## то же для снега: заструги, блеск и голубые тени (сами они — config/ground.tres → «Снег: волны, тени и блеск»): 0 — нет, 1 — да.
## −1 — само: почти белый grass_color без травинок — снег
@export_range(-1.0, 1.0, 0.05) var snowy := -1.0
## высота дюн, м (0 — дюн нет). Работает в любом биоме: в снегах выйдут снежные барханы. У воды и у гор дюны
## сходят на нет, а мелких обрывов среди них не бывает: из песка поднимаются только горы (их доля — cliffs_mul)
@export_range(0.0, 20.0, 0.5) var dune_height := 0.0
@export_range(15.0, 200.0, 1.0) var dune_width := 55.0    ## от гребня до гребня, м. Шире — положе; уже — круче, но круче 32° дюна сама становится ниже
@export_range(-180.0, 180.0, 5.0) var dune_turn := 30.0   ## куда ветер гонит дюны, градусов: с этой стороны склон крутой, с другой — пологий
@export_range(0.0, 1.0, 0.05) var dune_sharp := 0.85      ## гребень: 0 — круглый холм, 1 — острая кромка
@export_range(0.0, 1.0, 0.05) var dune_curve := 0.6       ## гребни изгибаются: 0 — ровные валы, 1 — петляют
@export_range(0.0, 1.0, 0.05) var dune_mix := 0.45        ## дюны разной высоты: 0 — все одинаковые, 1 — от совсем низких до самых высоких
@export_range(0.0, 1.0, 0.05) var dune_small := 0.5       ## маленькие дюны на пологих склонах больших

@export_group("Наполнение")
@export_range(0.0, 0.5, 0.01) var boulder_chance := 0.0   ## доля клеток с простым валуном-коробкой (свои камни — группа «Камни»)
@export_range(0.0, 0.5, 0.005) var flowers := 0.03         ## цветы (вблизи): доля мест
@export_range(0.0, 0.5, 0.005) var grass_tufts := 0.06     ## пучки травы (вблизи): доля мест
## растут ли здесь «общие» растения из config/materials (фиалки и т. п.). Выкл — только те, у кого этот биом в gather_biomes
@export var wild_plants := true

@export_group("Враги")
## Единственный список врагов этого биома: кого здесь нет, тот на полях сам не появится (id из config/enemies, повтор = чаще).
## Уровень — расстояние от дома. Отдельно живут логова зон, поляны с монстрами и ночные чудища
@export var field_mobs: Array[String] = []                ## стаи на полях, засады и события (пусто — никого). Сколько стай — packs в конце файла
@export var camp_kinds: Array[String] = []                ## лагеря и руины (пусто — те же, что на полях)

@export_group("Деревья")
## какие деревья растут: перетащи файлы пород из res://config/trees (повтор = чаще). Пусто — деревьев нет
@export var trees: Array[TreeDef] = []
@export_range(0.0, 0.5, 0.005) var tree_chance := 0.03    ## доля клеток, где пробует вырасти дерево
## перекрасить все деревья биома в цвета ниже (выкл — у каждой породы свои; породы с biome_colors берут эти цвета всегда)
@export var tree_recolor := false
@export var tree_bark := Color(0.36, 0.24, 0.14)
@export var tree_leaf := Color(0.25, 0.55, 0.18)
@export var tree_leaf2 := Color(0.35, 0.66, 0.25)

@export_group("Камни")
## какие камни лежат: перетащи файлы из res://config/rocks (повтор = чаще). Пусто — только простые валуны (boulder_chance)
@export var rocks: Array[RockDef] = []
@export_range(0.0, 0.5, 0.005) var rock_chance := 0.02    ## доля клеток, где пробует лечь камень

@export_group("Гладкая земля")
## только для гладкой земли; общее для всех биомов — res://config/ground.tres. Пусто или 1 — как там
## сколько травинок: 0 — нет, 1 — полная густота. −1 — само: зелёный или бирюзовый grass_color — трава,
## песочный, белый и серый — голая земля этого цвета; grass_tufts 0 — без травинок
@export_range(-1.0, 1.0, 0.05) var blades := -1.0
@export_range(0.1, 4.0, 0.05) var blade_height := 1.0     ## во сколько раз трава выше общей
@export var blade_color := Color(1, 1, 1, 0)              ## цвет травинок; прозрачность — насколько он заменяет grass_color
@export var ground_tex: Texture2D                         ## своя текстура земли
@export var ground_normal: Texture2D                      ## её неровности (карта нормалей)
@export_range(0.0, 50.0, 0.1) var ground_size := 0.0      ## метров на картинку (0 — как в ground.tres)
@export_range(0.1, 10.0, 0.05) var ground_stretch := 1.0      ## вытянуть в высоту, × к общему из ground.tres: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var ground_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов (прибавляется к общему)
@export var ground_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и на север, в долях её размера: 0.5 — на половину (прибавляется к общему)
@export_range(-1.0, 1.0, 0.05) var ground_own_color := -1.0   ## 0 — цвет биома, 1 — цвет картинки, −1 — как в ground.tres
## порода скал этого биома: файл из res://config/cliffs. Пусто — cliff_tex, а без неё — общая из ground.tres (rock_look).
## С породой cliff_tex, cliff_normal, cliff_size и cliff_own_color не действуют
@export var cliff_look: CliffLookDef
@export var cliff_tex: Texture2D                          ## своя текстура скал
@export var cliff_normal: Texture2D
@export_range(0.0, 100.0, 0.1) var cliff_size := 0.0       ## метров на картинку скал (0 — как в ground.tres)
## рисунок на скалах этого биома крупнее или мельче, в обе стороны, × к rock_scale из ground.tres: 2 — вдвое крупнее, 0.5 — вдвое мельче
@export_range(0.1, 10.0, 0.05) var cliff_scale := 1.0
@export_range(0.1, 10.0, 0.05) var cliff_stretch := 1.0      ## вытянуть в высоту, × к общему из ground.tres: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var cliff_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов (прибавляется к общему)
@export var cliff_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и вверх, в долях её размера: 0.5 — на половину (прибавляется к общему)
@export_range(-1.0, 1.0, 0.05) var cliff_own_color := -1.0

@export_group("Враги: сколько стай")
## сколько стай на полях этого биома, на весь биом: 0 — ни одной, −1 — как обычно на таком расстоянии от старта (config/zones → packs).
## Умножается на mob_density из world.tres и растёт с размером карты, как и у земли
@export_range(-1, 400) var packs := -1

# ───── небо и туман по времени суток: имена полей для игры и пульта ─────

const SKY_PHASES := {"dawn": "Рассвет", "day": "День", "dusk": "Закат", "night": "Ночь"}
# поле биома (без «dawn_») → ключ в значениях суток (12b_world.gd → _phase_vals)
const SKY_KEYS := {"sky_top": "top", "sky_horizon": "hor", "ground_horizon": "ghor", "ground_bottom": "gbot", "sky_energy": "bg",
	"sun_rays": "rays", "stars": "st", "milky_way": "mw", "cloud_alpha": "ca", "cloud_tint": "ct", "fog_color": "fog", "fog_amount": "fogd", "fog_near": "fnear", "fog_far": "ffar", "fog_curve": "fcur",
	"fog_energy": "fen", "fog_sky_affect": "fsky", "fog_low": "flow", "fog_low_top": "ftop"}
const SKY_TINTS := ["fog_tint", "fog_density_mul", "sky_tint", "light_tint", "light_mul"]

# поле одного из времён суток: "dusk_fog_color" → "dusk", чужое поле → ""
static func sky_phase(nm: String) -> String:
	var ph := nm.get_slice("_", 0)
	var rest := nm.trim_prefix(ph + "_")
	return ph if SKY_PHASES.has(ph) and (rest == "own" or SKY_KEYS.has(rest)) else ""

# только про небо, туман и свет: мир из-за такой правки ни строить, ни красить не нужно
static func sky_field(nm: String) -> bool:
	return SKY_TINTS.has(nm) or sky_phase(nm) != ""
