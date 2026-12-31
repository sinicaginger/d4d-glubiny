class_name LabStart
extends RefCounted
## Пульт → «Мир» → «Герой» → «★ Вещи в начале игры»: всё, что новый герой получает сразу, на одной странице.
## Сами числа лежат рядом со своими вещами (верёвки — в rope.tres, факелы — в world.tres), больше они нигде не показываются
## (lab_world.gd → owner_of). Новая вещь у нового героя — новая строка в ROWS.

const PAGE := "★ Вещи в начале игры"
const KEY := "start"
const HERO := "res://config/hero_start.tres"
const GC := "res://config/game_config.tres"
const W := "res://config/world.tres"
# [заголовок] или [файл, поле, подпись]. Вещь, которой сейчас нет в игре, сама уходит в конец страницы
const ROWS := [
	["Оружие и щит"], [HERO, "start_weapons", "Оружие. Первые два — в нижнем ряду, остальное в рюкзаке"], [HERO, "spare_weapon", "Ещё одно случайное простое оружие"], [HERO, "shield_level", "Щит"],
	[GC, "start_arrows", "Стрелы"], [HERO, "bombs", "Бомбы"],
	["Одежда"], [HERO, "coat", "Потёртая стёганка (+2 брони)"],
	["Лечение, свет, золото"], [HERO, "heals", "Зелья лечения"], [W, "torches_start", "Факелы"], ["res://config/glow.tres", "start_count", "Светящиеся палочки"], [GC, "start_gold", "Золото"],
	["Для дороги"], ["res://config/rope.tres", "start_count", "Верёвки"], [GC, "start_umbrella", "Зонтик"], ["res://config/board.tres", "at_start", "Песчаная доска"],
	["res://config/warm_lantern.tres", "at_start", "Тёплый фонарь"], ["res://config/cleaner.tres", "from_start", "Очиститель мазута"], [GC, "pet_start", "Шарик-спутник"],
]
const NOW := ["at_start", "from_start"]   # эти даёт сразу и тому герою, что уже есть

static func has(path: String, nm: String) -> bool:
	return path == HERO or ROWS.any(func(r: Array) -> bool: return r.size() > 1 and r[0] == path and r[1] == nm)

static func when(path: String, nm: String) -> String:
	if path == HERO and nm.ends_with("_bonus"):   # прибавки считаются заново при каждом входе в мир, и у старого героя
		return "next"
	return "live" if NOW.has(nm) else "world" if nm == "start_gold" else "hero"

static func fill(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	w._head.text = "С этим просыпается новый герой. У того, кем ты уже играешь, вещи не меняются."
	if w.val(GC, "classes_on"):
		rows.add_child(ui._note("Сейчас включены классы: оружие, щит, стёганка, зелья, бомбы и прибавки у каждого класса свои, в config/classes. Числа отсюда для них — только стрелы лучнику и то, что ниже."))
	rows.add_child(ui._button("Дать этот набор мне сейчас, для пробы", func() -> void:
		w._msg.text = "Сначала «Сохранить»: дам то, что записано." if w.pend.keys().any(func(p: String) -> bool: return (w.pend[p] as Dictionary).keys().any(func(nm: String) -> bool: return has(p, nm))) else w.g._start_give()))
	var head := ""
	var off: Array = []
	for r: Array in ROWS:
		if r.size() == 1:
			head = r[0]
			continue
		var gates: Array = w._gates(r[0], "", r[1])
		if not gates.is_empty():
			off.append([r, gates])
			continue
		if head != "":
			rows.add_child(ui._label(head, 17))
			head = ""
		_add(w, rows, r)
	if not off.is_empty():
		rows.add_child(ui._label("Этих вещей сейчас нет в игре", 17))
		for o: Array in off:
			w._off_boxes(o[1], "новый герой этого не получает")
			_add(w, rows, o[0])
	rows.add_child(ui._label("Прибавки героя", 17))
	for p: Dictionary in w.props(HERO):
		if p["top"] == "Бонусы":
			rows.add_child(w._row(HERO, p))
	rows.add_child(ui._label("Имя и картинка", 17))
	for p: Dictionary in w.props(HERO):
		if p["top"] == "Основное" and p["name"] in ["title", "portrait"]:
			rows.add_child(w._row(HERO, p, "Как зовут, если имя не введено" if p["name"] == "title" else "Портрет слева вверху (пусто — лицо самого героя)"))

static func _add(w: Control, rows: Control, r: Array) -> void:
	var p: Dictionary = w._prop(r[0], r[1])
	if not p.is_empty():
		rows.add_child(w._row(r[0], p, r[2]))

## всё оружие игры по названиям — для списка
static func weapons(g: Node) -> Dictionary:
	var out := {}
	for d: Resource in g._weapon_defs():
		out[String(d.get("title"))] = String(d.get("title"))
	return out
