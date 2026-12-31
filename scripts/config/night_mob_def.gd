@tool
class_name NightMobDef
extends Resource
## КТО ВЫХОДИТ НОЧЬЮ. Один файл — один ночной монстр: res://config/night_mobs/*.tres (берутся все).
## Здесь — где и как часто он приходит. Сам монстр (здоровье, урон, модель) — config/enemies/<enemy>.tres,
## его повадки — там же, «Своё поведение» → brain.
## Новый: продублируй файл и выбери врага. Огня боятся все; на рассвете все исчезают.
## Тени-двойники здешних мобов — отдельно: world.tres → «Ночные тени».

@export var enabled := true
@export var enemy := "tall"                                  ## id из config/enemies
@export var biomes: Array[String] = []                       ## где выходит; пусто — везде. Здесь id биома (config/surface_biomes)
## или короткое имя земли: home — это config/zones/01_home.tres
@export_range(0.0, 10.0, 0.1) var weight := 1.0              ## как часто именно он среди здешних (2 — вдвое чаще)
@export_range(1, 6) var max_alive := 1                       ## сколько таких сразу
@export_range(5.0, 300.0, 1.0) var first := 12.0             ## через сколько секунд темноты может прийти первый
@export_range(5.0, 300.0, 1.0) var every := 45.0             ## и потом не чаще раза в столько секунд
@export var dist := Vector2(24.0, 34.0)                      ## на каком расстоянии от героя появляется, м (от и до)
@export_range(0, 200) var from_village := 24                 ## не ближе к деревням, клеток (клетка 2 м)
@export_range(0, 20) var level_add := 1                      ## на сколько уровней выше земли
@export var stalk := true                                    ## чует героя: бредёт к нему, даже пока не видит (слепые идут только на звук)
@export var show_name := false                               ## имя над головой видно сразу (выкл — только после удара)

@export_group("Звук")
## имя звука: файл sounds/sfx/<имя>.wav (или .ogg, .mp3; варианты — <имя>_2.wav…). Свой — положи под тем же именем
@export var sound := ""
@export var sound_every := Vector2(6.0, 14.0)                ## раз в сколько секунд, от и до
@export_range(-30.0, 12.0, 1.0) var sound_volume := 0.0

var anywhere := false   # выходит и на соседнюю землю: ставит обычная ночь (12z9d_calm_night.gd) своим ночным врагам
