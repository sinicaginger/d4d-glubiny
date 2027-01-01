@tool
class_name ElementsDef
extends Resource
## ЧЕТЫРЕ СТИХИИ на всю игру: враги, друзья, оружие, одежда. Одно правило, один круг:
## Огонь → Земля → Гроза → Вода → Огонь. Каждая сильнее той, что после стрелки: бьёт её больнее и легче держит её удары. Обратно — слабее.
## Чья стихия какая — поле element у друга (config/creatures) и у вещи (config/loot), поле nature у врага (config/enemies).
## Стихия земли считается сама: какой стихии больше среди тех, кто там живёт (field_mobs у биома).

@export var enabled := true                                 ## стихии есть в игре. Выкл — все бьют одинаково, значков нет

@export_group("Сила")
@export_range(1.0, 4.0, 0.05) var strong := 1.6             ## удар сильной стихией: во сколько раз больнее (и друг, и твоё оружие)
@export_range(0.1, 1.0, 0.05) var weak := 0.6               ## удар слабой: во сколько раз слабее
@export_range(0.0, 0.5, 0.01) var guard := 0.12             ## каждая надетая вещь сильной стихии снимает такую долю урона
@export_range(0.0, 0.9, 0.05) var guard_max := 0.4          ## но все вместе не больше этой
@export var fire_in_snow := true                            ## в снегах огонь не слабеет: лёд тает. Бьёт как обычно, не сильнее

@export_group("Значки")
@export var icons_foes := true                              ## значок над врагом. У захваченной цели (Z) рядом и то, чем её бить
@export_range(0.0, 60.0, 1.0) var icon_far := 14.0          ## с какого расстояния виден, м
@export_range(12.0, 80.0, 1.0) var icon_size := 34.0        ## размер над врагом
@export var icons_items := true                             ## значок в углу вещи: сумка, хотбар, окошко вещи
@export var icons_friends := true                           ## значок у полоски друга

@export var hot_hint := true                                ## цель выбрана (Z): в хотбаре значок подходящего оружия больше, неподходящего бледнее

@export_group("Первые находки")
## простое оружие разных стихий: по одному из первых сундуков и из первых больших вещей в хламе, по порядку. Имена файлов из config/loot. Пусто — не даём
@export var first_finds: Array[String] = ["truba_groza", "kocherga", "slizkisten"]
@export var first_wire := true                              ## пока у героя не было оружия Грозы, в любом хламе есть медь на него

@export_group("Стихия оружию")
## Поделки «… оружию» в меню: оружие в руке получает стихию, прежняя уходит. Сами рецепты — config/recipes/57*.tres
@export var imbue := true                                   ## можно дать стихию своему оружию

@export_group("Названия и цвета")
@export var titles := PackedStringArray(["Огонь", "Вода", "Земля", "Гроза"])
@export var against := PackedStringArray(["Огня", "Воды", "Земли", "Грозы"])   ## «сильнее …»
@export var colors: Array[Color] = [Color(1.0, 0.42, 0.28), Color(0.36, 0.68, 1.0), Color(0.5, 0.82, 0.38), Color(1.0, 0.8, 0.25)]
@export var strong_text := "сильно!"
@export var weak_text := "слабо"

const FILES: Array[String] = ["", "fire", "water", "earth", "storm"]
const BEATS: Array[int] = [0, 3, 1, 4, 2]                   # кого бьёт стихия с этим номером

static func beats(i: int) -> int:
	return BEATS[i]

static func beaten_by(i: int) -> int:
	return BEATS.find(i) if i > 0 else 0

func title(i: int) -> String:
	return titles[i - 1] if i > 0 else ""

func color(i: int) -> Color:
	return colors[i - 1] if i > 0 else Color.WHITE

func icon(i: int) -> Texture2D:
	return load("res://sprites/elements/%s.svg" % FILES[i]) if i > 0 else null

# значок врага и рядом стихия, которой его бить
func foe_icon(i: int) -> Texture2D:
	return load("res://sprites/elements/foe_%s.svg" % FILES[i]) if i > 0 else null

# во сколько раз удар стихии a сильнее по тому, кто стихии b
func k(a: int, b: int) -> float:
	if not enabled or a <= 0 or b <= 0:
		return 1.0
	return strong if BEATS[a] == b else (weak if BEATS[b] == a else 1.0)
