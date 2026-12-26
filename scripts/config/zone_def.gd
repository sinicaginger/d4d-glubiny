@tool
class_name ZoneDef
extends Resource
## ЗЕМЛИ надмира (как зоны в WoW): кольца вокруг родной деревни, во все стороны, до края карты.
## Файлы — в res://config/zones/ (берутся все, по порядку имён). Чем дальше земля, тем сильнее враги и лучше добыча.
## Здесь — кто живёт, деревни и босс. Как земля выглядит (трава, холмы, деревья, туман) — в её биоме.

@export var enabled := true                               ## выкл — такой земли нет, её место занимает предыдущая
@export var title := "Земли"
## откуда начинается: доля пути от дома (0) до края карты (1)
@export_range(0.0, 1.0, 0.01) var from := 0.0
## как выглядит эта земля: файл из res://config/surface_biomes. Пусто или этот биом выключен — земле достанется один из включённых
@export var biome: SurfaceBiomeDef
## уровень врагов НЕ НИЖЕ этого. Обычно он выше: растёт с расстоянием от дома (world.tres → level_edge, level_curve).
## Сколько выходит на самом деле — пишет проверка мира (scripts/editor/check_world.gd) и надпись при входе в землю
@export_range(1, 80) var level := 1
@export_range(0, 20) var level_span := 3                  ## к дальнему краю земли «не ниже» растёт на столько
@export var mobs: Array[String] = ["slime", "rat"]        ## враги этой земли, на полях и в лагерях: id из config/enemies (повтор = чаще). Если у биома свой список field_mobs, на полях живут они
@export_range(0, 200) var packs := 10                     ## стай в этой земле (× mob_density из world.tres). У биома своё число (packs) — в нём действует оно

@export_group("Деревня")
@export var village := ""                                 ## название деревни (пусто — деревни нет)
@export var more_villages: Array[String] = []              ## ещё деревни в этой земле (названия), в других сторонах света
## беда деревни: так говорит староста, пока босс этих земель жив
@export_multiline var trouble := ""

@export_group("Босс на полях")
## id врага из config/enemies (пусто — без босса). Чтобы боссы стояли на полях, в world.tres должна быть включена
## галочка on_field_bosses. Убитый герою больше не встретится
@export var boss := ""
@export var boss_title := ""                              ## имя над головой
@export_range(1.0, 4.0, 0.1) var boss_scale := 2.4        ## во сколько раз крупнее обычного
@export_range(1.0, 40.0, 0.5) var boss_hp := 12.0         ## множитель здоровья
@export_range(1.0, 5.0, 0.1) var boss_dmg := 1.6          ## множитель урона
@export_range(1.0, 50.0, 0.5) var boss_xp := 12.0         ## опыта больше, чем за обычного такого врага, во столько раз
@export_range(1.0, 50.0, 0.5) var boss_gold := 10.0       ## и золота
@export var boss_shard := false                           ## роняет осколок печати башни колдуна (если shards_needed > 0)
