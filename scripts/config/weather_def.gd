@tool
class_name WeatherDef
extends Resource
## Одна погода (ясно, пасмурно, дождь, гроза, туман…). Список погод и как часто они сменяются —
## world.tres → «Погода». Свои погоды — новый файл в config/weather и добавить его в список.

@export var title := "Ясно"
@export_range(0.0, 10.0, 0.1) var weight := 1.0            ## как часто выпадает (относительно других)
@export var minutes := Vector2(3.0, 6.0)                   ## сколько длится, минут игры (случайно в этих пределах)
@export var announce := ""                                 ## строка в журнал, когда начинается (пусто — молча)

@export_group("Небо и свет")
@export var sky_tint := Color(1, 1, 1)                     ## небо умножается на этот цвет (серое — пасмурно)
@export var cloud_tint := Color(1, 1, 1)                   ## облака умножаются на этот цвет (тёмные — грозовые)
@export_range(0.0, 1.0, 0.01) var sky_grey := 0.0           ## небо и туман теряют цвет (1 — совсем серые, как в грозу)
@export_range(0.1, 2.0, 0.01) var light_mul := 1.0          ## солнце и рассеянный свет
@export var fog_tint := Color(1, 1, 1)
@export_range(0.2, 20.0, 0.05) var fog_mul := 1.0           ## густота тумана (× к обычной)

@export_group("Дождь")
@export_range(0.0, 1.0, 0.01) var rain := 0.0              ## сила дождя (0 — нет)
@export var rain_color := Color(0.75, 0.82, 0.95, 0.55)
@export_range(-1.0, 1.0, 0.01) var wind := 0.0             ## наклон струй (ветер)
@export_range(1.0, 4.0, 0.05) var climb_cost := 1.0        ## лезть по скалам дороже во столько раз (BotW: в дождь скользко)
@export_range(0.0, 1.0, 0.01) var climb_slip := 0.0        ## как часто соскальзываешь на скале (0 — никогда, 1 — постоянно)

@export_group("Гроза")
@export var lightning := Vector2(0.0, 0.0)                 ## молния раз в столько секунд (0,0 — молний нет)
@export_range(0.0, 1.0, 0.01) var metal_strike := 0.0      ## шанс, что молния целит в героя с металлом в руках (кинжал, меч, топор…)
