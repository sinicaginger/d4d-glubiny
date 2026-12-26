@tool
class_name DayCycleDef
extends Resource
## СУТКИ надмира: скорость дня и ночи, когда что начинается, и как выглядит каждая фаза.
## Цвета неба, туман, свет и солнце в любое время суток (и днём тоже) — здесь, в фазах.
## surface_env.tres задаёт остальное: свечение (glow), режим тумана, тонмаппинг; Sun в surface_look.tscn — тени и направление.
## Время суток: 0 — полночь, 0.25 — рассвет, 0.5 — полдень, 0.75 — закат.

@export_group("Настройка света: остановить время")
## включи, запусти игру и крути hold_hour и цвета фаз — небо и свет меняются сразу (файл сохраняется сам).
## В игре то же самое: F8 — остановить/пустить время, F7 — +3 часа
@export var hold_time := false
@export_range(0.0, 24.0, 0.25) var hold_hour := 12.0      ## какой час держать (0 — полночь, 6 — рассвет, 12 — полдень, 18 — закат)

@export_group("Скорость")
@export_range(0.5, 120.0, 0.5) var day_minutes := 10.0    ## светлая часть (от рассвета до заката), минут реального времени
@export_range(0.5, 120.0, 0.5) var night_minutes := 5.0   ## тёмная часть (от заката до рассвета), минут

@export_group("Время фаз")
@export_range(0.0, 1.0, 0.005) var dawn_start := 0.2      ## ночь начинает светлеть
@export_range(0.0, 1.0, 0.005) var dawn := 0.25           ## пик рассвета
@export_range(0.0, 1.0, 0.005) var day_start := 0.3       ## полный день
@export_range(0.0, 1.0, 0.005) var dusk_start := 0.7      ## день начинает краснеть
@export_range(0.0, 1.0, 0.005) var dusk := 0.75           ## пик заката
@export_range(0.0, 1.0, 0.005) var night_start := 0.8     ## полная ночь

@export_group("Фазы")
@export var night: DayPhaseDef
@export var dawn_phase: DayPhaseDef
@export var day: DayPhaseDef
@export var dusk_phase: DayPhaseDef

@export_group("Лучи солнца")
## Сила лучей — у каждой фазы («Лучи солнца» → sun_rays); выключить совсем — в игре: «Настройки» → «Лучи солнца».
@export_range(0.3, 2.5, 0.05) var rays_length := 1.3        ## длина лучей, в высотах экрана
@export_range(0.1, 1.5, 0.05) var rays_spread := 0.5        ## как широко вокруг солнца светится небо: меньше — лучи резче, больше — мягче
@export_range(0.0, 1.0, 0.05) var rays_streaks := 0.35      ## полосы в лучах даже на чистом небе (0 — ровное сияние)
@export_range(0.0, 1.0, 0.05) var rays_color := 1.0         ## сколько цвета солнца в лучах (0 — белые)

@export_group("Радуга")
@export var rainbow := true                                 ## радуга бывает. Встаёт напротив солнца, ночью её нет
@export var rainbow_show := false                           ## держать радугу всегда, чтобы подобрать вид (ночью её всё равно нет)
@export var rainbow_rain := true                            ## после дождя (если погода меняется: world.tres → weather_on)
@export_range(0.0, 60.0, 0.5) var rainbow_every := 8.0      ## при ясном небе: примерно раз в столько минут (0 — только после дождя)
@export var rainbow_water := true                           ## при ясном небе — только у воды, до неё не больше 60 м
@export_range(0.2, 10.0, 0.1) var rainbow_minutes := 1.5    ## сколько минут стоит
@export_range(0.0, 3.0, 0.05) var rainbow_power := 1.0      ## яркость
@export_range(15.0, 60.0, 1.0) var rainbow_size := 42.0     ## размах дуги, градусов (42 — как настоящая)
@export_range(0.5, 10.0, 0.1) var rainbow_width := 3.0      ## толщина, градусов (настоящая — около 2)
@export_range(0.0, 1.0, 0.05) var rainbow_second := 0.3     ## вторая, бледная дуга снаружи (0 — её нет)
@export_range(0.0, 45.0, 1.0) var rainbow_rise := 24.0      ## верх дуги не ниже стольких градусов: у настоящей радуги днём видна только макушка
@export_range(50.0, 3000.0, 10.0) var rainbow_far := 400.0  ## на каком расстоянии стоит, м: что дальше — видно сквозь неё

@export_group("Звёзды")
## сколько звёзд видно — по фазам (у каждой фазы «Звёзды»); здесь — как они выглядят
@export_range(0.0, 1.0, 0.01) var star_density := 0.22      ## частота звёзд (доля «ячеек» неба со звездой)
@export_range(30.0, 400.0, 5.0) var star_scale := 90.0      ## мельче сетка — больше и реже звёзды; крупнее — мельче и гуще
@export_range(0.02, 0.5, 0.01) var star_size := 0.2         ## размер точки звезды
@export_range(0.0, 4.0, 0.05) var star_bright := 1.0        ## яркость
@export_range(0.0, 1.0, 0.01) var star_big := 0.08          ## доля крупных звёзд с лучиками-крестиком
@export_range(0.0, 3.0, 0.05) var star_twinkle := 1.0       ## скорость мерцания (0 — не мерцают)
@export_range(0.0, 1.0, 0.05) var star_twinkle_depth := 0.35   ## насколько сильно мерцают
@export var star_color := Color(1.0, 0.97, 0.9)             ## цвет ярких звёзд
@export var star_color2 := Color(0.7, 0.82, 1.0)            ## цвет тусклых звёзд
@export var star_layer2 := true                             ## второй слой мелких звёзд (гуще в Млечном пути)
@export_group("Млечный путь и падающие звёзды")
@export var milky_color := Color(0.55, 0.5, 0.85)
@export_range(0.5, 1.0, 0.01) var milky_width := 0.82        ## ширина полосы (меньше — шире)
@export var milky_axis := Vector3(0.35, 0.5, 0.79)          ## наклон полосы (ось, вокруг которой она идёт)
@export_range(0.0, 60.0, 0.5) var meteor_every := 7.0       ## падающая звезда раз в столько секунд (0 — нет)
