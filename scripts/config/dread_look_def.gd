@tool
class_name DreadLookDef
extends Resource
## ОДИН ВИД СТРАШНОЙ НОЧИ. Какой сейчас — config/dread.tres → look. Файлы — config/dread, порядок по имени файла.

@export var title := ""                                     ## название

@export_group("Мясо на земле")
@export_range(0.0, 1.0, 0.02) var skin := 0.6               ## какую долю земли, травы, деревьев и камней оно закрывает
@export var skin_color := Color(0.6, 0.33, 0.31)            ## цвет на буграх
@export var skin_deep := Color(0.27, 0.09, 0.12)             ## цвет в складках
@export_range(0.0, 1.0, 0.05) var wet := 0.8                ## мокрый блеск
@export_range(10.0, 150.0, 1.0) var spot_size := 60.0       ## размер пятен, м
@export_range(1.0, 20.0, 0.5) var fold_size := 6.0          ## размер складок, м
@export_range(0.0, 1.0, 0.05) var grass_low := 0.95         ## насколько ниже там трава

@export_group("Жилы и лианы")
@export_range(0.0, 1.0, 0.02) var vein := 0.7               ## толщина (0 — их нет)
@export var vein_color := Color(0.12, 0.03, 0.12)            ## цвет
@export_range(2.0, 40.0, 0.5) var vein_size := 14.0         ## размер сети, м: меньше — чаще
@export_range(0.0, 10.0, 0.1) var vein_glow := 2.0          ## как светятся, когда бьётся сердце
@export_range(0.0, 2.0, 0.05) var beat := 0.55              ## ударов сердца в секунду

@export_group("Отростки из земли")
@export_range(0.0, 1.0, 0.02) var stalks := 0.5             ## сколько их там, где мясо и жилы (0 — нет)
@export_range(0.2, 8.0, 0.1) var stalk_tall := 2.0          ## высота, м
@export_range(0.02, 0.5, 0.01) var stalk_thick := 0.15      ## толщина у земли, м
@export_range(0.0, 4.0, 0.1) var stalk_move := 1.0          ## как быстро шевелятся

@export_group("Остальной мир")
@export_range(0.0, 1.0, 0.05) var fade := 0.6               ## насколько тускнеет то, что осталось собой
@export var water_color := Color(0.3, 0.02, 0.03)           ## цвет воды
@export_range(0.0, 1.0, 0.05) var water := 0.85             ## сколько его

@export_group("Небо")
@export var sky_top := Color(0.05, 0.0, 0.02)               ## верх
@export var sky_low := Color(0.62, 0.13, 0.1)               ## у горизонта
@export_range(0.0, 4.0, 0.05) var sky_energy := 2.0         ## яркость
@export var cloud_top := Color(0.5, 0.13, 0.13)             ## верх облаков
@export var cloud_low := Color(0.12, 0.02, 0.05)            ## низ облаков
@export_range(0.0, 1.0, 0.05) var stars := 0.0              ## сколько остаётся звёзд

@export_group("Туман")
@export var fog_color := Color(0.42, 0.13, 0.12)             ## цвет
@export_range(0.0, 60.0, 1.0) var fog_near := 4.0           ## где начинается, м
@export_range(20.0, 600.0, 5.0) var fog_far := 170.0        ## где закрывает всё, м
@export_range(0.2, 4.0, 0.05) var fog_curve := 0.8          ## как нарастает: меньше — густо уже рядом
@export_range(0.0, 3.0, 0.05) var fog_energy := 1.4         ## яркость

@export_group("Свет")
@export var moon_color := Color(1.0, 0.8, 0.74)             ## цвет луны
@export_range(0.0, 8.0, 0.1) var moon := 2.4                ## сила луны
@export var ambient_color := Color(0.8, 0.6, 0.75)          ## цвет в тени
@export_range(0.0, 2.0, 0.01) var ambient := 0.25           ## сила света в тени
@export_range(0.05, 2.0, 0.01) var exposure := 0.3          ## общая яркость кадра

@export_group("В воздухе")
@export_range(0.0, 1.0, 0.05) var ash := 0.5                ## сколько хлопьев (0 — нет)
@export var ash_color := Color(0.6, 0.5, 0.48)              ## цвет
@export_range(0.01, 0.3, 0.005) var ash_size := 0.05        ## размер, м
@export_range(-2.0, 2.0, 0.05) var ash_fall := 0.35         ## как быстро падают, м в секунду (минус — летят вверх)
@export_range(0.0, 3.0, 0.05) var ash_drift := 0.4          ## как их сносит и кружит

@export_group("Зарницы")
@export var storm := Vector2(14.0, 35.0)                    ## вспышка за тучами раз в столько секунд, от и до (0 и 0 — нет)
@export var storm_color := Color(1.0, 0.12, 0.1)            ## цвет
@export_range(0.0, 5.0, 0.1) var storm_power := 1.5         ## яркость
@export var storm_bolt := true                              ## бывает и сама молния
