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
