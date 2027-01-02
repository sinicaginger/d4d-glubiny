@tool
class_name UpgradeDef
extends Resource
## УСИЛЕНИЕ ВЕЩЕЙ РУДОЙ (config/upgrade.tres): найденное оружие и броню крепят металлом, и они остаются с героем надолго.
## Вещь простая → медная → железная → звёздная. Насколько каждая ступень сильнее — config/gear.tres. Где лежит руда — config/veins.
## Страница «Усилить» в окне «Крафт»: там же вещи дают стихию (config/recipes, 57a–57d). Код — scripts/dungeon/12z9p_upgrade.gd.

## Выключить — как раньше: медные, железные и звёздные вещи делают заново, стихия лежит среди поделок
@export var enabled := true

@export_group("Чем крепят: медь, железо, звёздная руда")
@export var metals: Array[String] = ["copper", "ore", "star"]   ## id материалов по порядку ступеней
@export var weapon: Array[int] = [5, 6, 5]                  ## сколько руды уходит на оружие
@export var body: Array[int] = [6, 8, 6]                    ## на доспех
@export var head: Array[int] = [3, 3, 3]                    ## на шлем
@export var feet: Array[int] = [3, 3, 3]                    ## на обувь
@export var shield: Array[int] = [4, 5, 4]                  ## на щит

@export_group("Где")
@export_enum("Где угодно", "У костра или дома", "Только дома") var place := 1
@export_range(2.0, 12.0, 0.5) var fire_near := 4.0          ## сколько метров до костра считается «у костра»

@export_group("Находки")
@export var find_raw := true                                ## находки слабее здешних мест: новое даёт сундук, крепость даёт руда
@export_range(0, 3) var find_below := 1                     ## на сколько ступеней слабее. Награда из логова — всегда вровень

@export_group("Слова")
@export var tab := "Усилить"
@export var tab_make := "Сделать"                           ## как зовётся вкладка поделок рядом
@export var need_fire := "Металл поддаётся у огня"
@export var need_home := "Металл поддаётся дома"
@export var full := "Крепче не бывает"
@export var empty := "Оружия и брони пока нет"

func count(slot: String, tier: int) -> int:
	var a: Variant = get(slot)
	return int((a as Array)[clampi(tier, 0, (a as Array).size() - 1)]) if a is Array and not (a as Array).is_empty() else 0
