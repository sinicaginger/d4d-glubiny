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
