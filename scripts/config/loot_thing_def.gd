@tool
class_name LootThingDef
extends Resource
## Одна вещь и то, откуда она берётся. Новая — копия любого файла из config/loot с другим именем: поменять название, модель, места, врагов и числа.
## Модель — models/icons/<модель>.vox (MagicaVoxel): она и на иконке, и в руках, и на земле. Имя файла помнят сохранения, потом его не менять.
## Числа брони, здоровья и урона — для первого уровня, дальше растут вместе с землёй, где вещь нашлась.

@export var enabled := true                                  ## есть в игре
@export var title := ""                                      ## как называется
@export_multiline var description := ""                      ## два слова о вещи
@export var icon := ""                                       ## модель: имя файла из models/icons
@export_enum("Оружие", "Щит", "На голову", "На тело", "На ноги", "Кольцо", "На шею", "Припасы") var kind := 5   ## что это
@export_enum("Обычная", "Добротная", "Редкая", "Легендарная") var rarity := 0   ## редкие чаще лежат в хороших сундуках

@export_enum("Никакая", "Огонь", "Вода", "Земля", "Гроза") var element := 0   ## стихия: оружие бьёт ею, одежда и щит держат удары той, что слабее (config/elements.tres)

## Из чего сделано. Резина не пускает ток, железо притягивает его, мех и солома хорошо горят (правила — config/mix.tres)
@export_enum("Обычное", "Резина", "Железо", "Мех", "Солома и дерево") var made := 0   ## из чего сделано
@export var cold := false                                    ## ледяное оружие: мокрый враг от него замерзает

@export_group("Откуда")
@export var places: Array[String] = []                       ## в сундуках каких мест. Никаких — в любых
@export_range(0.0, 5.0, 0.1) var weight := 1.0               ## как часто среди вещей этих мест (0 — в сундуках не лежит, 2 — вдвое чаще)
@export var mobs: Array[String] = []                         ## с каких врагов падает
@export_range(0.0, 1.0, 0.01) var mob_chance := 0.08         ## шанс с одного такого врага
@export var only_here := false                               ## есть только на землях из «places»: и в сундуках, и с врагов

@export_group("Припасы")
@export var stack := ""                                      ## что именно: arrows, bomb, rope, glow, heal, potion или имя материала и еды (ore, kola…)
@export var count := Vector2i(1, 1)                          ## сколько штук, от и до

@export_group("Оружие и щит")
@export var base := ""                                       ## как бьёт: имя файла из config/weapons (mech, bulava, korotkiy_luk…)
@export_range(0.3, 3.0, 0.05) var power := 1.0               ## урон, во сколько раз от того оружия
@export_range(0.3, 3.0, 0.05) var pause := 1.0               ## время между ударами, во сколько раз (меньше — быстрее)
@export_enum("Нет", "Тяжёлый и отбрасывает", "Быстрый но слабее", "Возвращает здоровье", "Каждый 4-й удар взрывается", "Молния перескакивает на соседей", "Длинный", "Острый", "Отшвыривает", "Рушит стены", "Два лишних снаряда", "Пробивает насквозь", "Приклеивает к земле (лук)", "Каждый 4-й удар усыпляет", "Каждый 4-й удар роняет звезду") var trick := 0   ## особенность
@export_range(0.0, 1.0, 0.01) var block := 0.0               ## щит: какую долю урона держит
@export_range(30.0, 180.0, 5.0) var angle := 80.0            ## щит: насколько широко закрывает, градусов

@export_group("Числа")
@export_range(0.0, 20.0, 0.5) var armor := 0.0               ## броня
@export_range(-50.0, 100.0, 1.0) var hp := 0.0               ## здоровье
@export_range(-0.5, 1.0, 0.01) var damage := 0.0             ## урон, доля (0.1 — на десятую больше)
@export_range(0.0, 0.5, 0.01) var crit := 0.0                ## чаще удар в полтора раза сильнее, доля
@export_range(-0.3, 0.5, 0.01) var speed := 0.0              ## скорость, доля
@export_range(0.0, 0.3, 0.01) var steal := 0.0               ## часть урона возвращается здоровьем
@export_range(0.0, 100.0, 1.0) var mana := 0.0               ## мана
@export_range(0.0, 20.0, 0.5) var stamina := 0.0             ## быстрее возвращаются силы, в секунду

@export_group("Что даёт")
@export_range(0.0, 1.0, 0.05) var jump := 0.0                ## прыжок выше, доля
@export_range(0.0, 1.0, 0.05) var fall := 0.0                ## мягче падать: какая доля удара пропадает
@export_range(0.0, 2.0, 0.05) var swim := 0.0                ## плыть и идти по воде быстрее, доля
@export_range(0.0, 0.9, 0.05) var climb := 0.0               ## лазать легче: на сколько меньше уходит сил
@export_range(0.0, 1.0, 0.05) var warm := 0.0                ## греет: доля мороза, которую снимает
@export_range(0.0, 1.0, 0.05) var cool := 0.0                ## спасает от жары, доля
@export_range(0.0, 1.0, 0.05) var air := 0.0                 ## чистый воздух: спасает от ядовитого тумана и пыльцы, доля
@export_range(0.0, 1.0, 0.05) var dust := 0.0                ## спасает в пыльную бурю, доля
@export_range(0.0, 1.0, 0.05) var rain := 0.0                ## в нём не мокнешь под дождём, доля
@export_range(0.0, 1.0, 0.05) var light := 0.0               ## светит вокруг героя
@export_range(0.0, 3.0, 0.1) var regen := 0.0                ## здоровье возвращается само, в секунду
@export_range(0.0, 20.0, 0.5) var thorns := 0.0              ## кто ударил — ранится сам
@export_range(0.0, 2.0, 0.05) var gold := 0.0                ## больше золота, доля
@export var magnet := false                                  ## золото летит к тебе издалека
@export_range(0.0, 1.0, 0.05) var luck := 0.0                ## чаще выпадают вещи, доля
@export_range(0.0, 1.0, 1.0) var hide := 0.0                 ## постоишь не шевелясь — враги теряют тебя из виду
@export_range(0.0, 12.0, 0.5) var blink := 0.0               ## уворот переносит на столько метров сквозь врагов (0 — обычный)
@export_range(0.0, 0.8, 0.05) var pal := 0.0                 ## умение выбранного друга готово быстрее и бьёт сильнее, доля

const SLOTS: Array[String] = ["weapon", "shield", "head", "body", "feet", "ring", "amulet", "stack"]
const TRICKS: Array[String] = ["", "heavy", "quick", "vamp", "boom", "chain", "long", "sharp", "push", "digger", "multi", "pierce", "glue", "nap", "star"]
const ELEMS: Array[String] = ["", "fire", "ice", "poison", "bolt"]
const FX: Array[String] = ["jump", "fall", "swim", "climb", "cool", "dust", "air", "rain", "light", "regen", "thorns", "gold", "luck", "hide", "blink", "pal"]

func slot() -> String:
	return SLOTS[kind]

func id() -> String:
	return resource_path.get_file().get_basename()
