@tool
class_name ZoneDef
extends Resource
## ЗЕМЛИ надмира (как зоны в WoW): кольца вокруг родной деревни, во все стороны, до края карты.
## Файлы — в res://config/zones/ (берутся все, по порядку имён). Чем дальше земля, тем сильнее враги и лучше добыча.

@export var title := "Земли"
## откуда начинается: доля пути от дома (0) до края карты (1)
@export_range(0.0, 1.0, 0.01) var from := 0.0
## как выглядит эта земля: свой биом (трава, обрывы, деревья, холмы). Пусто — биомы из world.tres по шуму, как раньше
@export var biome: SurfaceBiomeDef
@export_range(1, 80) var level := 1                       ## уровень врагов у начала земли
@export_range(0, 20) var level_span := 3                  ## к дальнему краю земли враги сильнее на столько уровней
@export var mobs: Array[String] = ["slime", "rat"]        ## враги на полях этой земли: id из config/enemies (повтор = чаще)
@export_range(0, 200) var packs := 10                     ## стай в этой земле (× mob_density из world.tres)

@export_group("Деревня")
@export var village := ""                                 ## название деревни (пусто — деревни нет)
@export var more_villages: Array[String] = []              ## ещё деревни в этой земле (названия), в других сторонах света
## беда деревни: так говорит староста, пока босс этих земель жив
@export_multiline var trouble := ""

@export_group("Босс на полях")
@export var boss := ""                                    ## id врага из config/enemies (пусто — без босса)
@export var boss_title := ""                              ## имя над головой
@export_range(1.0, 4.0, 0.1) var boss_scale := 2.4        ## во сколько раз крупнее обычного
@export_range(1.0, 40.0, 0.5) var boss_hp := 12.0         ## множитель здоровья
@export_range(1.0, 5.0, 0.1) var boss_dmg := 1.6          ## множитель урона
@export var boss_shard := false                           ## роняет осколок печати башни колдуна (если shards_needed > 0)

@export_group("Атмосфера")
## поверх суток: множители, белый / 1 — без изменений. Переход между землями плавный
@export var fog_tint := Color(1, 1, 1)                    ## оттенок тумана
@export_range(0.0, 8.0, 0.05) var fog_density_mul := 1.0  ## гуще / реже туман
@export var sky_tint := Color(1, 1, 1)                    ## оттенок неба
@export var light_tint := Color(1, 1, 1)                  ## оттенок солнца и рассеянного света
@export_range(0.0, 3.0, 0.05) var light_mul := 1.0        ## ярче / темнее
