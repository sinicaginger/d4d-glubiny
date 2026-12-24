@tool
extends EditorScript
## ПРОВЕРКА МИРА. Открой этот файл в редакторе скриптов и нажми File → Run (Ctrl+Shift+X / Cmd+Shift+X).
## В Output появится отчёт: какие биомы и земли есть, что в них растёт и кто живёт, и ОШИБКИ —
## опечатки в id врагов, материалы без источника, породы деревьев, которые нигде не стоят, и т. п.
## Ничего не меняет — только читает config/.

var _err := 0
var _warn := 0

func _run() -> void:
	print("\n══════ ПРОВЕРКА МИРА ══════")
	var enemies := _load_dir("res://config/enemies/")
	var ids := {}
	for e: Resource in enemies:
		ids[String(e.get("id"))] = String(e.get("title"))
	print("Врагов: %d (%s)" % [ids.size(), ", ".join(ids.keys())])
	var world: Resource = load("res://config/world.tres")
	var zones := _load_dir("res://config/zones/")
	var trees := _load_dir("res://config/trees/")
	var mats := _load_dir("res://config/materials/")
	var used_trees := {}
	# биомы мира
	print("\n— Биомы world.tres —")
	var wb: Array = world.get("biomes") if world != null else []
	for b: Resource in wb:
		if b != null:
			_biome("world.tres", b, ids, used_trees)
	# земли
	print("\n— Земли config/zones —")
	for z: Resource in zones:
		var zn := "%s «%s»" % [z.resource_path.get_file(), String(z.get("title"))]
		print("%s: с %d%% пути, ур. %d, стай %d, деревни: %s" % [zn, int(float(z.get("from")) * 100.0), int(z.get("level")), int(z.get("packs")),
			", ".join([String(z.get("village"))] + Array(z.get("more_villages"))) if String(z.get("village")) != "" else "нет"])
		print("   враги на полях (mobs): %s; босс: %s" % [", ".join(Array(z.get("mobs"))), String(z.get("boss")) if String(z.get("boss")) != "" else "нет"])
		if Array(z.get("mobs")).is_empty():
			_w("%s: список mobs пуст — врагов на полях не будет" % zn)
		for m: String in z.get("mobs"):
			if not ids.has(m):
				_e("%s: враг «%s» в mobs не найден в config/enemies" % [zn, m])
		var boss := String(z.get("boss"))
		if boss != "" and not ids.has(boss):
			_e("%s: босс «%s» не найден в config/enemies" % [zn, boss])
		if z.get("biome") != null:
			_biome(zn, z.get("biome"), ids, used_trees)
		else:
			print("   биом: свой не задан — берутся биомы world.tres")
	# биомы с климатом и тёплая одежда
	print("\n— Жара и мороз: config/climates —")
	if world != null and not bool(world.get("climates_on")):
		_w("world.tres → climates_on выключен: этих биомов в мире не будет")
	for b: Resource in _load_dir("res://config/climates/"):
		var bn := b.resource_path.get_file()
		print("%s «%s»: климат днём %.2f, ночью %.2f, доля карты %d%%, не ближе %d%% пути%s" % [bn, String(b.get("title")), float(b.get("climate")),
			float(b.get("climate_night")), int(float(b.get("share")) * 100.0), int(float(b.get("from_home")) * 100.0), "" if bool(b.get("placed")) else " — ВЫКЛЮЧЕН (placed)"])
		_biome(bn, b, ids, used_trees)
		for m: String in b.get("field_mobs"):
			if not ids.has(m):
				_e("%s: враг «%s» в field_mobs не найден в config/enemies" % [bn, m])
	print("\n— Тёплая одежда config/clothes —")
	for c: Resource in _load_dir("res://config/clothes/"):
		print("%s «%s»: защита %d%%, цена %d%s" % [c.resource_path.get_file(), String(c.get("title")), int(float(c.get("warm")) * 100.0), int(c.get("price")),
			", у торговца" if bool(c.get("in_shop")) else ""])
		if not bool(c.get("in_shop")) and float(c.get("loot")) <= 0.0:
			_w("%s: не продаётся и не находится" % c.resource_path.get_file())
	# породы
	print("\n— Породы деревьев config/trees —")
	for t: Resource in trees:
		var tn := t.resource_path.get_file()
		var h: Vector2 = t.get("height")
		print("%s «%s»: высота %.0f–%.0f м, место %d кл., стоит в биомах: %d" % [tn, String(t.get("title")), h.x, h.y, int(t.get("space")), int(used_trees.get(t.resource_path, 0))])
		if not used_trees.has(t.resource_path):
			_w("%s нигде не растёт (добавь в биом → «Деревья» → trees)" % tn)
		if h.y < h.x:
			_w("%s: высота «до» меньше «от»" % tn)
	# камни
	print("\n— Камни config/rocks —")
	for r: Resource in _load_dir("res://config/rocks/"):
		var rn := r.resource_path.get_file()
		print("%s «%s»: лежит в биомах: %d" % [rn, String(r.get("title")), int(used_trees.get(r.resource_path, 0))])
		if not used_trees.has(r.resource_path):
			_w("%s нигде не лежит (добавь в биом → «Камни» → rocks)" % rn)
	_skills()
	# материалы
	print("\n— Материалы config/materials —")
	var mid := {}
	for m: Resource in mats:
		var mn := "%s «%s»" % [m.resource_path.get_file(), String(m.get("title"))]
		var id := String(m.get("id"))
		if mid.has(id):
			_e("%s: id «%s» уже занят файлом %s" % [mn, id, mid[id]])
		mid[id] = m.resource_path.get_file()
		var drops: Array = m.get("drop_from")
		for e: String in drops:
			if not ids.has(e):
				_e("%s: враг «%s» в drop_from не найден" % [mn, e])
		var src := []
		if not drops.is_empty():
			src.append("с врагов (%d%%)" % int(float(m.get("drop_chance")) * 100.0))
		if int(m.get("gather_count")) > 0:
			src.append("на земле ×%d" % int(m.get("gather_count")))
		print("%s: %s%s" % [mn, ", ".join(src) if not src.is_empty() else "НИОТКУДА", ", в заданиях" if bool(m.get("quests")) else ""])
		if src.is_empty():
			(_e if bool(m.get("quests")) else _w).call("%s: не падает с врагов и не лежит на земле%s" % [mn, " — а задания его просят!" if bool(m.get("quests")) else ""])
	# находки
	print("\n— Находки config/finds —")
	for f: Resource in _load_dir("res://config/finds/"):
		var fn := "%s «%s»" % [f.resource_path.get_file(), String(f.get("title"))]
		print("%s: %d шт., путь %d–%d%%%s" % [fn, int(f.get("count")), int(float(f.get("from")) * 100.0), int(float(f.get("to")) * 100.0), "" if bool(f.get("enabled")) else ", ВЫКЛЮЧЕНА"])
		if int(f.get("kind")) == 2 and not ids.has(String(f.get("enemy"))):
			_e("%s: враг «%s» не найден в config/enemies" % [fn, String(f.get("enemy"))])
		if float(f.get("to")) < float(f.get("from")):
			_w("%s: to меньше from — такой находке негде встать" % fn)
	# пещеры
	print("\n— Пещеры (world.tres → caves) —")
	var caves: Array = world.get("caves") if world != null else []
	for c: Resource in caves:
		if c != null:
			print("%s «%s», биом подземелья %s" % [c.resource_path.get_file(), String(c.get("title")), String(c.get("biome"))])
	print("\n══════ ИТОГ: ошибок %d, предупреждений %d ══════\n" % [_err, _warn])

func _biome(where: String, b: Resource, ids: Dictionary, used_trees: Dictionary) -> void:
	var tl: Array = b.get("trees") if b.get("trees") != null else []
	var names: Array[String] = []
	for t: Resource in tl:
		if t == null:
			_w("%s: в biome → trees пустая ячейка" % where)
			continue
		names.append(String(t.get("title")))
		used_trees[t.resource_path] = int(used_trees.get(t.resource_path, 0)) + 1
	print("   биом «%s»: деревья %s (шанс %.3f), простые валуны %.3f, враги лагерей: %s" % [String(b.get("title")),
		", ".join(names) if not names.is_empty() else "нет", float(b.get("tree_chance")), float(b.get("boulder_chance")), ", ".join(Array(b.get("mobs")))])
	var rl: Array = b.get("rocks") if b.get("rocks") != null else []
	var rnames: Array[String] = []
	for r: Resource in rl:
		if r == null:
			_w("%s: в biome → rocks пустая ячейка" % where)
			continue
		rnames.append(String(r.get("title")))
		used_trees[r.resource_path] = int(used_trees.get(r.resource_path, 0)) + 1
	if not rnames.is_empty():
		print("   камни: %s (шанс %.3f)" % [", ".join(rnames), float(b.get("rock_chance"))])
		if float(b.get("rock_chance")) <= 0.0:
			_w("%s: камни выбраны, но rock_chance = 0 — не появятся" % where)
	if not names.is_empty() and float(b.get("tree_chance")) <= 0.0:
		_w("%s: деревья выбраны, но tree_chance = 0 — не вырастут" % where)
	for m: String in b.get("mobs"):
		if not ids.has(m):
			_e("%s: враг «%s» в биоме не найден в config/enemies" % [where, m])

func _load_dir(dir: String) -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var fs := Array(DirAccess.get_files_at(dir))
	fs.sort()
	for f: String in fs:
		var fn := f.trim_suffix(".remap")
		if fn.ends_with(".tres") and not fn.begins_with("_"):
			var r := load(dir + fn)
			if r != null:
				out.append(r)
	return out

func _e(t: String) -> void:
	_err += 1
	push_error("ОШИБКА: " + t)
	print("   ✖ ОШИБКА: " + t)

func _w(t: String) -> void:
	_warn += 1
	print("   ⚠ " + t)

# клавиши, которые заняты не умениями: клавиша → чем. Q и R нет: выученное умение их забирает нарочно
func _busy_keys(cfg: Resource) -> Dictionary:
	var busy := {"W": "ходьба", "A": "ходьба", "S": "ходьба", "D": "ходьба", "E": "действие", "F": "щит", "G": "бомба", "H": "зелье",
		"I": "сумка", "J": "задания", "K": "развитие", "M": "карта", "Y": "лог", "Z": "захват цели"}
	var own := [["key_kick", "пинок"], ["key_torch", "факел"], ["key_fire", "костёр"], ["key_sit", "сесть"],
		["lab_key", "пульт"], ["lab_repeat_key", "повтор боя в пульте"]]
	for h: String in String(cfg.get("hotbar_keys")).split(" ", false):
		own.append([h, "хотбар"])
	for o: Array in own:
		var k := String(cfg.get(o[0])) if o[1] != "хотбар" else String(o[0])
		if busy.has(k):
			_e("game_config: клавиша %s и «%s», и «%s»" % [k, busy[k], o[1]])
		busy[k] = o[1]
	return busy

# деревья умений классов (config/skills) и общие умения (progress.tres): опечатки в id, занятые клавиши, недоступные узлы
func _skills() -> void:
	print("\n— Умения классов config/skills —")
	var common: Array = []
	var pr: Resource = load("res://config/progress.tres")
	if pr != null:
		common = pr.get("skills")
	var cfg: Resource = load("res://config/game_config.tres")
	var skill_keys := String(cfg.get("skill_keys")).split(" ", false)
	var busy := _busy_keys(cfg)
	for c: Resource in _load_dir("res://config/classes/"):
		var cn := "%s «%s»" % [c.resource_path.get_file(), String(c.get("title"))]
		var tree: Resource = c.get("skill_tree")
		if tree == null:
			_w("%s: дерево умений не задано (skill_tree) — на клавишах умений класса ничего не будет" % cn)
			continue
		var by := {}
		var keys := {}
		var cost := 0
		var nth := 0   # какое по счёту умение класса без своей клавиши
		for s: Resource in Array(tree.get("skills")) + common:
			if s == null:
				_w("%s: пустой элемент в списке умений" % cn)
				continue
			var id := String(s.get("id"))
			if by.has(id):
				_e("%s: id «%s» встречается дважды" % [cn, id])
			by[id] = s
			var k := String(s.get("key"))
			if int(s.get("action")) != 0:
				if k == "" and not common.has(s):
					k = skill_keys[nth] if nth < skill_keys.size() else ""
					nth += 1
				if k == "":
					_w("%s: у активного «%s» нет клавиши" % [cn, s.get("name")])
				elif keys.has(k):
					_e("%s: клавиша %s и у «%s», и у «%s»" % [cn, k, keys[k], s.get("name")])
				elif busy.has(k):
					_e("%s: клавиша %s («%s») уже занята: %s" % [cn, k, s.get("name"), busy[k]])
				keys[k] = String(s.get("name"))
		var places := {}
		for s: Resource in tree.get("skills"):
			if s == null:
				continue
			cost += int(s.get("max_rank")) - int(s.get("start_rank"))
			for n: String in s.get("needs"):
				if not by.has(n):
					_e("%s: «%s» — в needs нет такого id: «%s»" % [cn, s.get("name"), n])
				elif int(s.get("needs_rank")) > int((by[n] as Resource).get("max_rank")):
					_e("%s: «%s» требует ранг %d у «%s», а там их всего %d" % [cn, s.get("name"), int(s.get("needs_rank")), n, int((by[n] as Resource).get("max_rank"))])
			var b := String(s.get("boosts"))
			if b != "" and not by.has(b):
				_e("%s: «%s» — в boosts нет такого id: «%s»" % [cn, s.get("name"), b])
			if places.has(s.get("tree_pos")):
				_w("%s: «%s» и «%s» стоят в одном месте дерева" % [cn, s.get("name"), places[s.get("tree_pos")]])
			places[s.get("tree_pos")] = s.get("name")
		print("%s: узлов %d, очков на всё дерево %d, клавиши: %s" % [cn, Array(tree.get("skills")).size(), cost, ", ".join(keys.keys())])
