# ФОРМАТ УРОВНЕЙ. Уровень бывает двух видов:
#   1) сцена .tscn с GridMap (делается в редакторе Godot, см. scripts/levels/dungeon_level.gd)
#   2) текстовый файл .txt (делается в игровом редакторе уровней или в блокноте) — формат ниже.
#
#   ; комментарий
#   name = Моя пещера         — название (показывается при входе)
#   biome = crypt             — палитра, жидкость и враги: crypt, forest, shroom, flooded, forge, abyss
#   ceiling = 3.6             — высота потолка в метрах
#   hunters = 1               — 1: стаи охотников приходят, если долго бродишь; 0: нет
#   decor = 0                 — 1: игра сама добавит бочки, кости, грибы и факелы; 0: только то, что нарисовано
#   map:
#   ##########
#   #P..k...X#
#   ##########
#
# Карта до 64×64 клеток, клетка = 2 метра. Края карты всегда стена. Символы — в TILES ниже.
const MAX_W := 64
const MAX_H := 64

# символ: [название, цвет в редакторе, группа]
const TILES := {
	"#": ["Стена", Color(0.25, 0.22, 0.2), "Клетки"],
	".": ["Пол", Color(0.62, 0.58, 0.52), "Клетки"],
	",": ["Пол пещеры (неровные стены, сталактиты)", Color(0.5, 0.46, 0.38), "Клетки"],
	"%": ["Хрупкая стена (ломается ударом)", Color(0.75, 0.55, 0.3), "Клетки"],
	"~": ["Жидкость биома (вода / лава / кислота)", Color(0.25, 0.45, 0.9), "Клетки"],
	"_": ["Пропасть (падение на этаж ниже)", Color(0.05, 0.04, 0.05), "Клетки"],
	"=": ["Мост над пропастью", Color(0.55, 0.38, 0.2), "Клетки"],
	"x": ["Проваливающийся пол", Color(0.55, 0.42, 0.35), "Клетки"],
	"+": ["Проход (комнаты-заготовки: сюда подводится коридор)", Color(0.95, 0.95, 0.4), "Клетки"],
	"D": ["Дверь", Color(0.6, 0.38, 0.18), "Объекты"],
	"d": ["Дверь с ловушкой", Color(0.85, 0.3, 0.15), "Объекты"],
	"P": ["Старт игрока", Color(0.3, 0.9, 1.0), "Объекты"],
	"X": ["Выход (люк вниз / портал)", Color(0.3, 1.0, 0.5), "Объекты"],
	"C": ["Сундук", Color(0.95, 0.8, 0.25), "Объекты"],
	"G": ["Богатый сундук", Color(1.0, 0.6, 0.1), "Объекты"],
	"B": ["Бочка", Color(0.7, 0.5, 0.3), "Объекты"],
	"T": ["Факел", Color(1.0, 0.7, 0.3), "Объекты"],
	"M": ["Торговец", Color(0.5, 0.7, 1.0), "Объекты"],
	"A": ["Алтарь с реликвией", Color(1.0, 0.4, 1.0), "Объекты"],
	"E": ["Событие (фонтан, колесо, святилище, кровавый алтарь)", Color(0.9, 0.2, 0.4), "Объекты"],
	"^": ["Шипы", Color(0.75, 0.75, 0.8), "Ловушки"],
	"o": ["Нажимная плита (валун или дротики)", Color(0.85, 0.85, 0.5), "Ловушки"],
	"v": ["Сталактит", Color(0.6, 0.6, 0.65), "Ловушки"],
	"1": ["Случайный враг биома", Color(1.0, 0.3, 0.3), "Враги"],
	"2": ["Стая врагов биома", Color(1.0, 0.15, 0.15), "Враги"],
	"Z": ["Босс локации", Color(0.7, 0.0, 0.0), "Враги"],
	"r": ["Крыса", Color(0.75, 0.5, 0.4), "Враги"],
	"s": ["Паук", Color(0.45, 0.35, 0.35), "Враги"],
	"m": ["Нетопырь", Color(0.5, 0.4, 0.6), "Враги"],
	"l": ["Слизень", Color(0.4, 0.9, 0.4), "Враги"],
	"k": ["Скелет", Color(0.9, 0.9, 0.85), "Враги"],
	"a": ["Лунатик-лучник", Color(0.4, 0.75, 0.3), "Враги"],
	"g": ["Забытый сон", Color(0.75, 0.85, 1.0), "Враги"],
	"O": ["Огр", Color(0.85, 0.6, 0.4), "Враги"],
	"f": ["Гриб-пыхтун", Color(0.75, 0.3, 0.9), "Враги"],
	"j": ["Панцирный жук", Color(0.3, 0.5, 0.35), "Враги"],
	"w": ["Утонувший сон", Color(0.45, 0.7, 0.65), "Враги"],
	"i": ["Прислужник Глаза", Color(0.9, 0.3, 0.15), "Враги"],
	"h": ["Огненный дух", Color(1.0, 0.55, 0.1), "Враги"],
	"Y": ["Голем", Color(0.55, 0.55, 0.6), "Враги"],
	"u": ["Сборщик гавваха", Color(0.55, 0.3, 0.7), "Враги"],
	"n": ["Усыпитель", Color(0.7, 0.55, 0.85), "Враги"],
	"q": ["Жнец гавваха", Color(0.35, 0.3, 0.45), "Враги"],
}
# символ врага -> вид врага в игре
const ENEMIES := {"r": "rat", "s": "spider", "m": "bat", "l": "slime", "k": "skeleton", "a": "archer", "g": "ghost",
	"O": "ogre", "f": "shroom", "j": "beetle", "w": "drowned", "i": "imp", "h": "fire_el", "Y": "golem",
	"u": "cultist", "n": "necro", "q": "wraith"}

static func empty_level() -> Dictionary:
	var rows: Array = []
	for y in 24:
		var r := ""
		for x in 32:
			r += "#" if x == 0 or y == 0 or x == 31 or y == 23 else "."
		rows.append(r)
	rows[2] = rows[2].substr(0, 2) + "P" + rows[2].substr(3)
	rows[20] = rows[20].substr(0, 28) + "X" + rows[20].substr(29)
	return {"name": "Новый уровень", "biome": "crypt", "ceiling": 3.6, "hunters": 0, "decor": 0, "rows": rows}

static func load_level(path: String) -> Dictionary:
	# уровень-сцена из редактора Godot (scripts/levels/dungeon_level.gd)
	if path.ends_with(".tscn") or path.ends_with(".scn"):
		if not ResourceLoader.exists(path):
			return {}
		var ps := load(path) as PackedScene
		if ps == null:
			return {}
		var n := ps.instantiate()
		var out: Dictionary = n.to_level_dict() if n.has_method("to_level_dict") else {}
		n.free()
		return out
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var lv := {"name": path.get_file().get_basename(), "biome": "crypt", "ceiling": 3.6, "hunters": 1, "decor": 0, "rows": []}
	var in_map := false
	while not f.eof_reached():
		var line := f.get_line()
		if in_map:
			if line.strip_edges() == "" or line.begins_with(";"):
				continue
			(lv["rows"] as Array).append(line.rstrip("\r").substr(0, MAX_W))
			continue
		var t := line.strip_edges()
		if t == "" or t.begins_with(";"):
			continue
		if t == "map:":
			in_map = true
			continue
		var eq := t.find("=")
		if eq > 0:
			var k := t.substr(0, eq).strip_edges()
			var v := t.substr(eq + 1).split(";")[0].strip_edges()
			match k:
				"ceiling": lv[k] = clampf(v.to_float(), 2.4, 12.0)
				"hunters", "decor": lv[k] = v.to_int()
				_: lv[k] = v
	if (lv["rows"] as Array).size() > MAX_H:
		lv["rows"] = (lv["rows"] as Array).slice(0, MAX_H)
	return lv

static func save_level(path: String, lv: Dictionary) -> bool:
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_line("; Уровень для «Глубин». Символы карты описаны в res://scripts/data/level_file.gd")
	f.store_line("name = " + str(lv.get("name", "Уровень")))
	f.store_line("biome = " + str(lv.get("biome", "crypt")))
	f.store_line("ceiling = " + str(lv.get("ceiling", 3.6)))
	f.store_line("hunters = " + str(lv.get("hunters", 0)))
	f.store_line("decor = " + str(lv.get("decor", 0)))
	f.store_line("map:")
	for r in lv.get("rows", []):
		f.store_line(str(r))
	return true

# символ в клетке (за пределами карты — стена)
static func cell(lv: Dictionary, x: int, y: int) -> String:
	var rows: Array = lv.get("rows", [])
	if y < 0 or y >= rows.size():
		return "#"
	var r: String = rows[y]
	if x < 0 or x >= r.length():
		return "#"
	return r[x]
