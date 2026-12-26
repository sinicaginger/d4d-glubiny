@tool
class_name DayPhaseDef
extends Resource
## Одна фаза суток (рассвет, день, закат, ночь). Между фазами всё плавно перетекает.
## Файл со всеми фазами: res://config/day_cycle.tres.

## ВКЛ — все поля ниже НЕ действуют: небо, туман, свет и солнце берутся из config/surface_env.tres
## и узла Sun в scenes/surface_look.tscn. ВЫКЛ (обычно) — действуют поля ниже.
@export var use_scene := false

@export_group("Небо")
@export var sky_top := Color(0.05, 0.3, 0.95)
@export var sky_horizon := Color(0.45, 0.7, 1.0)
@export var ground_horizon := Color(0.45, 0.7, 1.0)
@export var ground_bottom := Color(0.3, 0.45, 0.7)
@export_range(0.0, 4.0, 0.01) var sky_energy := 1.0       ## яркость неба (background energy)

@export_group("Туман")
@export var fog_color := Color(0.38, 0.6, 1.0)
@export_range(0.0, 4.0, 0.01) var fog_amount := 1.0      ## густота тумана: множитель к fog_density из surface_env.tres
@export_range(0.0, 1.0, 0.01) var fog_sky_affect := 0.0   ## сколько тумана ложится на небо

@export_group("Свет")
@export var ambient_color := Color(0.72, 0.85, 1.0)       ## рассеянный свет (тени не чёрные)
@export_range(0.0, 4.0, 0.01) var ambient_energy := 0.4
@export var sun_color := Color(1.0, 0.81, 0.24)
@export_range(0.0, 8.0, 0.05) var sun_energy := 3.0
@export_range(-10.0, 90.0, 1.0) var sun_height := 40.0    ## высота солнца (ночью — луны) над горизонтом, градусы
@export_range(0.05, 4.0, 0.01) var exposure := 0.4        ## общая яркость кадра (tonemap exposure)

@export_group("Лучи солнца")
## сила лучей, что пробиваются между деревьями, скалами и облаками (ночью — от луны): 0 — лучей нет.
## Длина, цвет и полосы — выше, в самих сутках: «Лучи солнца»
@export_range(0.0, 3.0, 0.05) var sun_rays := 0.5

@export_group("Облака")
## ВКЛ — облака в эту фазу берут цвета ниже; ВЫКЛ — цвета из config/world.tres («Облака»).
## Между фазами цвета плавно перетекают (в т.ч. между фазой со своими цветами и фазой без них).
@export var clouds_own := false
@export var cloud_lit := Color(1.0, 1.0, 1.0)              ## сторона к солнцу (и перистые облака)
@export var cloud_shade := Color(0.6, 0.66, 0.9)           ## теневая сторона и низ
@export var cloud_warm := Color(1.0, 0.78, 0.7)            ## тёплая полоса у границы света
@export_range(0.1, 2.0, 0.05) var cloud_bright := 0.75     ## яркость освещённой стороны

@export_group("Облака ночью")
## 0 — облака объёмные (освещены солнцем/луной), 1 — ровные, одним цветом с плавным переходом снизу вверх:
## шары, из которых они сложены, не видны. Ночью луна слабая, и объём выглядит как «шар на шаре» — тут ставь 0.8–1.
@export_range(0.0, 1.0, 0.05) var cloud_flat := 0.0
@export var cloud_flat_top := Color(0.36, 0.4, 0.6)        ## цвет верха ровных облаков
@export var cloud_flat_bottom := Color(0.16, 0.18, 0.32)   ## цвет низа ровных облаков
## видимость облаков в эту фазу: 1 — как есть, меньше — тают (мелкой зернистостью, без просвечивающих шаров), 0 — облаков нет
@export_range(0.0, 1.0, 0.05) var cloud_alpha := 1.0

@export_group("Звёзды")
@export_range(0.0, 1.0, 0.05) var stars := 0.0             ## сколько видно звёзд (ночь — 1, сумерки — немного)
@export_range(0.0, 1.0, 0.05) var milky_way := 0.0         ## Млечный путь — полоса через всё небо
