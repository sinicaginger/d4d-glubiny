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
	var id_file := {}   # id врага → файл
	for e: Resource in enemies:
		var eid := String(e.get("id"))
		var ef := e.resource_path.get_file()
		if ids.has(eid):
			_e("%s: id «%s» уже занят файлом %s — в игре будет только тот, этого врага нет" % [ef, eid, id_file[eid]])
			continue
		if eid != ef.get_basename():
			_w("%s: внутри id «%s» — в mobs и boss пиши его, а не имя файла" % [ef, eid])
		id_file[eid] = ef
		ids[eid] = String(e.get("title"))
	print("Врагов: %d (%s)" % [ids.size(), ", ".join(ids.keys())])
	var world: Resource = load("res://config/world.tres")
	var zones := _load_dir("res://config/zones/")
	var trees := _load_dir("res://config/trees/")
	var mats := _load_dir("res://config/materials/")
	var used_trees := {}
	# уровни на самом деле: по расстоянию от дома, как в игре (12b/07f _land_levels), но без шума границ
	var size := float(world.get("size_cells"))
	var home: Vector2 = world.get("home_pos")
	var hc := home * size
	var near := minf(minf(hc.x, size - hc.x), minf(hc.y, size - hc.y))
	var far := Vector2(maxf(hc.x, size - hc.x), maxf(hc.y, size - hc.y)).length()
	var rad := maxf(20.0, (near + far) * 0.5 - 4.0)
	var calm := float(world.get("level_calm"))
	var lv_at := func(t: float) -> int:
		if not bool(world.get("level_by_distance")):
			return 1
		return 1 + int(round(float(int(world.get("level_edge")) - 1) * pow(maxf(0.0, t * rad - calm) / maxf(1.0, rad - calm), float(world.get("level_curve")))))
	# биомы
	print("\n— Биомы config/surface_biomes —")
	var biomes := _load_dir("res://config/surface_biomes/")
	var where := {}   # биом → где лежит
	var vb: Resource = world.get("village_biome")
	if vb == null:
		_w("world.tres: village_biome пуст — под деревней будет биом без настроек")
	else:
		where[vb.resource_path] = ["родная деревня"]
	for z: Resource in zones:
		var zb: Resource = z.get("biome")
		if zb == null:
			continue
		if not zb.resource_path.begins_with("res://config/surface_biomes/") or zb.resource_path.contains("::"):
			_w("%s: биом лежит не в config/surface_biomes — сохрани его туда отдельным файлом (правой кнопкой по полю biome → «Сохранить как»)" % z.resource_path.get_file())
			_biome(z.resource_path.get_file(), zb, ids, used_trees)
			continue
		where[zb.resource_path] = where.get(zb.resource_path, []) + ["земля %s" % z.resource_path.get_file()]
	var beach := world.get("beach_biome") as Resource
	if beach != null:
		where[beach.resource_path] = where.get(beach.resource_path, []) + ["пляж по краям мира%s" % ("" if bool(world.get("ocean")) else " (сейчас выключен: world.tres → ocean)")]
	elif bool(world.get("ocean")):
		_w("world.tres: океан включён, а beach_biome пуст — на берегу не будет ни песка, ни пальм")
	var bid := {}
	for b: Resource in biomes:
		var bn := b.resource_path.get_file()
		var at: Array = where.get(b.resource_path, [])
		if not bool(b.get("enabled")):
			print("%s «%s» — выключен (enabled), в мире его нет" % [bn, String(b.get("title"))])
			bid[String(b.get("id"))] = bn
			_biome(bn, b, ids, used_trees)
			continue
		if bool(b.get("patches")):
			at = at + ["пятнами: %d%% карты, не ближе %d%% пути" % [int(float(b.get("share")) * 100.0), int(float(b.get("from_home")) * 100.0)]]
		print("%s «%s» — %s" % [bn, String(b.get("title")), ", ".join(at) if not at.is_empty() else "своей земли нет: займёт землю выключенного биома или ляжет пятнами"])
		if bid.has(String(b.get("id"))):
			_e("%s: id «%s» уже занят файлом %s" % [bn, String(b.get("id")), bid[String(b.get("id"))]])
		bid[String(b.get("id"))] = bn
		if float(b.get("climate")) != 0.0 or float(b.get("climate_night")) != 0.0:
			print("   климат: днём %.2f, ночью %.2f (−1 мороз, 1 пекло)%s" % [float(b.get("climate")), float(b.get("climate_night")), "" if bool(world.get("needs_enabled")) else " — не действует: world.tres → needs_enabled выключен"])
		_biome(bn, b, ids, used_trees)
	# земли
	print("\n— Земли config/zones —")
	var bosses_on := bool(world.get("on_field_bosses"))
	var bosses_off: Array[String] = []   # боссы, которых не будет из-за выключенной галочки
	for z: Resource in zones:
		var zn := z.resource_path.get_file()
		var nx := 1.0
		for z2: Resource in zones:
			if float(z2.get("from")) > float(z.get("from")):
				nx = minf(nx, float(z2.get("from")))
		var l0 := maxi(int(z.get("level")), lv_at.call(float(z.get("from"))))
		var l1 := maxi(int(z.get("level")) + int(z.get("level_span")), lv_at.call(nx))
		print("%s: с %d%% пути, враги %d–%d уровня (level в файле — не ниже %d), стай %d, деревни: %s" % [zn, int(float(z.get("from")) * 100.0), l0, l1, int(z.get("level")), int(z.get("packs")),
			", ".join([String(z.get("village"))] + Array(z.get("more_villages"))) if String(z.get("village")) != "" else "нет"])
		print("   босс: %s" % _boss_line(z, ids, bosses_on))
		var boss := String(z.get("boss"))
		if boss != "" and not ids.has(boss):
			_e("%s: босс «%s» не найден в config/enemies — на поле его не будет" % [zn, boss])
		elif boss != "" and not bosses_on:
			bosses_off.append("«%s»" % String(z.get("boss_title")))
		var zb: Resource = z.get("biome") if z.get("biome") != null else vb
		print("   биом: %s" % (String(zb.get("title")) if zb != null else "нет"))
	if not bosses_off.is_empty():
		_w("боссы на полях выключены галочкой: world.tres → «Боссы на полях и башня колдуна» → on_field_bosses. Не появятся: %s" % ", ".join(bosses_off))
	# тёплая одежда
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
	_people(ids)
	_skills()
	_litter()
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
		if src.is_empty() and String(m.get("where_text")) != "":   # делают сами, растёт на грядке, прячется в кустах
			src.append(String(m.get("where_text")))
		print("%s: %s%s" % [mn, ", ".join(src) if not src.is_empty() else "НИОТКУДА", ", в заданиях" if bool(m.get("quests")) else ""])
		if src.is_empty():
			(_e if bool(m.get("quests")) else _w).call("%s: не падает с врагов и не лежит на земле%s" % [mn, " — а задания его просят!" if bool(m.get("quests")) else ""])
	_recipes(mats, bool((load("res://config/craft.tres") as Resource).get("wild_food")))
	# находки
	print("\n— Находки config/finds —")
	for f: Resource in _load_dir("res://config/finds/"):
		var fn := "%s «%s»" % [f.resource_path.get_file(), String(f.get("title"))]
		print("%s: %d шт., путь %d–%d%%%s" % [fn, int(f.get("count")), int(float(f.get("from")) * 100.0), int(float(f.get("to")) * 100.0), "" if bool(f.get("enabled")) else ", ВЫКЛЮЧЕНА"])
		if int(f.get("kind")) == 2 and not ids.has(String(f.get("enemy"))):
			_e("%s: враг «%s» не найден в config/enemies" % [fn, String(f.get("enemy"))])
		if float(f.get("to")) < float(f.get("from")):
			_w("%s: to меньше from — такой находке негде встать" % fn)
		if int(f.get("kind")) == 10:
			for r: String in f.get("riddles"):
				if r.split("|", false).size() < 3:
					_w("%s: в загадке «%s» нужны ответы: «загадка | верный | неверный»" % [fn, r.left(30)])
	# события в дороге
	print("\n— Неожиданное в дороге config/way_events —")
	for f: Resource in _load_dir("res://config/way_events/"):
		var fn := "%s «%s»" % [f.resource_path.get_file(), String(f.get("title"))]
		print("%s: частота %.1f%s" % [fn, float(f.get("often")), "" if bool(f.get("enabled")) else ", ВЫКЛЮЧЕНО"])
		for i: String in f.get("foe_ids"):
			if not ids.has(i):
				_e("%s: враг «%s» не найден в config/enemies" % [fn, i])
		for i: String in f.get("materials"):
			if not ResourceLoader.exists("res://config/materials/%s.tres" % i):
				_w("%s: материал «%s» не найден в config/materials" % [fn, i])
	# населённые поляны
	print("\n— Поляны с монстрами config/glades —")
	var gls: Resource = load("res://config/glades.tres")
	print("полян %d, на дорогах %d%%%s" % [int(gls.get("count")), int(float(gls.get("on_way")) * 100.0), "" if bool(gls.get("enabled")) else " — ВЫКЛЮЧЕНЫ"])
	for gd: Resource in _load_dir("res://config/glades/"):
		var gn := "%s «%s»" % [gd.resource_path.get_file(), String(gd.get("title"))]
		print("%s: %s; хозяин: %s, с %d уровня%s" % [gn, ", ".join(Array(gd.get("mobs"))), String(gd.get("boss_title")) if String(gd.get("boss")) != "" else "нет", int(gd.get("from_level")), "" if bool(gd.get("enabled")) else ", ВЫКЛЮЧЕНА"])
		for m: String in Array(gd.get("mobs")) + ([gd.get("boss")] if String(gd.get("boss")) != "" else []):
			if not ids.has(m):
				_e("%s: враг «%s» не найден в config/enemies" % [gn, m])
	# ночные монстры
	print("\n— Кто выходит ночью config/night_mobs —")
	var bids := {}
	for b: Resource in _load_dir("res://config/surface_biomes/"):
		bids[String(b.get("id"))] = true
	for z: Resource in _load_dir("res://config/zones/"):
		bids[z.resource_path.get_file().get_basename().lstrip("0123456789_")] = true
	for nm: Resource in _load_dir("res://config/night_mobs/"):
		var nn := "%s «%s»" % [nm.resource_path.get_file(), String(nm.get("enemy"))]
		print("%s: где — %s%s" % [nn, ", ".join(Array(nm.get("biomes"))) if not Array(nm.get("biomes")).is_empty() else "везде", "" if bool(nm.get("enabled")) else ", ВЫКЛЮЧЕН"])
		if not ids.has(String(nm.get("enemy"))):
			_e("%s: такого врага нет в config/enemies" % nn)
		for bi: String in nm.get("biomes"):
			if not bids.has(bi):
				_e("%s: нет ни биома, ни земли «%s» (config/surface_biomes, config/zones)" % [nn, bi])
	print("\n— Захваченные места config/captured —")
	var hearts := 0
	for f: Resource in _load_dir("res://config/captured/"):
		var fn := "%s «%s»" % [f.resource_path.get_file(), String(f.get("title"))]
		print("%s: %d шт., от деревни %d–%d м%s" % [fn, int(f.get("count")), int(f.get("home_from")), int(f.get("home_to")), "" if bool(f.get("enabled")) else ", ВЫКЛЮЧЕНО"])
		for k: String in ["watcher_enemy", "guard_enemy"]:
			if not ids.has(String(f.get(k))):
				_e("%s: враг «%s» не найден в config/enemies" % [fn, String(f.get(k))])
		if float(f.get("home_to")) < float(f.get("home_from")):
			_w("%s: home_to меньше home_from" % fn)
		if bool(f.get("heart")):
			hearts += 1
		for g: Variant in f.get("gifts"):
			if g == null:
				_e("%s: в списке gifts пустая строка" % fn)
	if hearts > 1:
		_w("Сердце гула одно на мир, а heart включён у %d мест: действует первое" % hearts)
	var tp: Resource = load("res://config/tower_path.tres") if ResourceLoader.exists("res://config/tower_path.tres") else null
	if tp != null and bool(tp.get("enabled")):
		print("Путь вышек включён: первая от %d м, дальше по порядку (home_from и home_to не действуют). Сердце — %s" % [int(tp.get("first_far")), "есть" if hearts > 0 else "нет, ни у одного места не включён heart"])
	print("\n— Мазутные озёра config/oil_lakes —")
	for f: Resource in _load_dir("res://config/oil_lakes/"):
		var fn := "%s «%s»" % [f.resource_path.get_file(), String(f.get("title"))]
		print("%s: %d шт., от деревни %d–%d м%s" % [fn, int(f.get("count")), int(f.get("home_from")), int(f.get("home_to")), "" if bool(f.get("enabled")) else ", ВЫКЛЮЧЕНО"])
		if not ids.has(String(f.get("enemy"))):
			_e("%s: враг «%s» не найден в config/enemies" % [fn, String(f.get("enemy"))])
		if float(f.get("home_to")) < float(f.get("home_from")):
			_w("%s: home_to меньше home_from" % fn)
	# грузы
	print("\n— Грузы config/cargo —")
	var lost := 0
	for g: Resource in _load_dir("res://config/cargo/"):
		var gn := "%s «%s»" % [g.resource_path.get_file(), String(g.get("title"))]
		print("%s: %s кг, куда: %s%s" % [gn, str(g.get("kg")), String(g.get("to")), "" if bool(g.get("enabled")) else ", ВЫКЛЮЧЕН"])
		if String(g.get("ask")) == "" and not bool(g.get("lost")):
			_w("%s: пустая просьба (ask)" % gn)
		lost += int(bool(g.get("lost")) and bool(g.get("enabled")))
	if lost > 1:
		_w("первая посылка (lost) отмечена в %d грузах: в поле ляжет только одна" % lost)
	# приюты
	print("\n— Приюты config/shelters —")
	for h: Resource in _load_dir("res://config/shelters/"):
		print("%s «%s», живёт: %s%s" % [h.resource_path.get_file(), String(h.get("title")), String(h.get("keeper")), "" if bool(h.get("enabled")) else ", ВЫКЛЮЧЕН"])
	# пещеры
	print("\n— Пещеры config/locations —")
	var dungeon_biomes := {}
	for d: Resource in _load_dir("res://config/biomes/"):
		dungeon_biomes[String(d.get("id"))] = String(d.get("title")) if d.get("title") != null else ""
	for c: Resource in _load_dir("res://config/locations/"):
		print("%s «%s»: уровень %d, биом подземелья %s" % [c.resource_path.get_file(), String(c.get("title")), 1 + int(c.get("tier")) * int(world.get("levels_per_tier")), String(c.get("biome"))])
		if not dungeon_biomes.has(String(c.get("biome"))):
			_e("%s: биома подземелья «%s» нет в config/biomes" % [c.resource_path.get_file(), String(c.get("biome"))])
	print("\n══════ ИТОГ: ошибок %d, предупреждений %d ══════\n" % [_err, _warn])

# босс земли одной строкой: кто, как зовут, появится ли
func _boss_line(z: Resource, ids: Dictionary, on: bool) -> String:
	var b := String(z.get("boss"))
	if b == "":
		return "нет"
	return "%s «%s»%s" % [b, String(z.get("boss_title")), "" if on and ids.has(b) else " — НЕ ПОЯВИТСЯ"]

func _biome(where: String, b: Resource, ids: Dictionary, used_trees: Dictionary) -> void:
	var tl: Array = b.get("trees") if b.get("trees") != null else []
	var names: Array[String] = []
	for t: Resource in tl:
		if t == null:
			_w("%s: в trees пустая ячейка" % where)
			continue
		names.append(String(t.get("title")))
		used_trees[t.resource_path] = int(used_trees.get(t.resource_path, 0)) + 1
	print("   биом «%s»: деревья %s (шанс %.3f), простые валуны %.3f, на полях: %s, в лагерях: %s" % [String(b.get("title")),
		", ".join(names) if not names.is_empty() else "нет", float(b.get("tree_chance")), float(b.get("boulder_chance")), ", ".join(Array(b.get("field_mobs"))) if not Array(b.get("field_mobs")).is_empty() else "никого",
		", ".join(Array(b.get("camp_kinds"))) if not Array(b.get("camp_kinds")).is_empty() else "как на полях"])
	var rl: Array = b.get("rocks") if b.get("rocks") != null else []
	var rnames: Array[String] = []
	for r: Resource in rl:
		if r == null:
			_w("%s: в rocks пустая ячейка" % where)
			continue
		rnames.append(String(r.get("title")))
		used_trees[r.resource_path] = int(used_trees.get(r.resource_path, 0)) + 1
	if not rnames.is_empty():
		print("   камни: %s (шанс %.3f)" % [", ".join(rnames), float(b.get("rock_chance"))])
		if float(b.get("rock_chance")) <= 0.0:
			_w("%s: камни выбраны, но rock_chance = 0 — не появятся" % where)
	if not names.is_empty() and float(b.get("tree_chance")) <= 0.0:
		_w("%s: деревья выбраны, но tree_chance = 0 — не вырастут" % where)
	for m: String in Array(b.get("field_mobs")) + Array(b.get("camp_kinds")):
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
		"I": "сумка", "J": "задания", "K": "развитие", "M": "карта", "Y": "лог", "Z": "захват цели",
		"F3": "замер скорости", "F4": "камера Ragnarok", "F5": "вид от третьего лица", "F6": "прыжок по миру (проверка)", "F7": "перемотка времени",
		"F8": "остановка времени", "F9": "построить мир", "F10": "поза удара"}
	var own := [["key_kick", "пинок"], ["key_torch", "факел"], ["key_fire", "костёр"], ["key_tent", "палатка"], ["key_sit", "сесть"], ["key_sneak", "красться"], ["key_hide_ui", "спрятать интерфейс"], ["key_rec", "запись видео"],
		["lab_key", "пульт"], ["lab_repeat_key", "повтор боя в пульте"]]
	if not bool(cfg.get("kick_on")):   # пинок выключен: его клавиша свободна
		own.remove_at(0)
	for h: String in String(cfg.get("hotbar_keys")).split(" ", false):
		own.append([h, "хотбар"])
	for o: Array in own:
		var k := String(cfg.get(o[0])) if o[1] != "хотбар" else String(o[0])
		if busy.has(k):
			_e("game_config: клавиша %s и «%s», и «%s»" % [k, busy[k], o[1]])
		busy[k] = o[1]
	var cl: Resource = load("res://config/cleaner.tres")
	if cl != null and bool(cl.get("enabled")):
		var ck := String(cl.get("key"))
		if busy.has(ck):
			_e("cleaner.tres: клавиша %s уже занята: %s" % [ck, busy[ck]])
		busy[ck] = "очиститель"
	var gl: Resource = load("res://config/glow.tres")
	if gl != null and bool(gl.get("enabled")):
		var gk := String(gl.get("key"))
		if busy.has(gk):
			_e("glow.tres: клавиша %s уже занята: %s" % [gk, busy[gk]])
		busy[gk] = "светящаяся палочка"
	var wh: Resource = load("res://config/wheel.tres")
	if wh != null and bool(wh.get("enabled")):
		var wk := String(wh.get("key"))
		if busy.has(wk):
			_e("wheel.tres: клавиша %s уже занята: %s" % [wk, busy[wk]])
		if bool((load("res://config/progress.tres") as Resource).get("skills_on")):   # пока скиллы выключены, их клавиши свободны
			busy[wk] = "колесо действий"
	return busy

func _litter() -> void:
	var d: Resource = load("res://config/litter.tres")
	if d == null or not bool(d.get("enabled")):
		return
	print("\n— Мусор config/litter —")
	var usual := 0
	for k: Resource in _load_dir("res://config/litter/"):
		var on := bool(k.get("enabled")) and float(k.get("often")) > 0.0
		print("%s «%s»: %s, %d зол.%s" % [k.resource_path.get_file(), k.get("title"), "попадается ×%.1f" % float(k.get("often")) if on else "не попадается", int(k.get("gold")), ", только у захваченных мест" if bool(k.get("only_captured")) else ""])
		if on and not bool(k.get("only_captured")):
			usual += 1
	if usual == 0:
		_w("litter: нет ни одного включённого вида без only_captured — у дорог будет пусто")
	if not bool(d.get("bin_home")) and float(d.get("bins_highway")) <= 0.0:
		_w("litter.tres: баков нет — сдать мусор можно только в автомат")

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

# жители (config/villagers) и свои задания (config/quests): опечатки в role и target, повторы, просьбы, которые перебивает история
func _people(mobs: Dictionary) -> void:
	print("\n— Жители config/villagers —")
	var world: Resource = load("res://config/world.tres")
	var roles := {}
	var st: Resource = world.get("story")
	for v: Resource in _load_dir("res://config/villagers/"):
		var fn := v.resource_path.get_file()
		var role := String(v.get("role"))
		if not bool(v.get("enabled")):
			print("%s: выключен" % fn)
			continue
		if role == "" or roles.has(role):
			_e("%s: role «%s» %s" % [fn, role, "пустой" if role == "" else "уже занят файлом %s" % roles[role]])
		roles[role] = fn
		for k: String in v.get("kinds"):
			if not k in ["hunt", "gather", "clear", "delve", "free", "deliver"]:
				_e("%s: kinds — нет такого вида просьб: «%s»" % [fn, k])
		var by_story := ""
		if st != null and bool(st.get("enabled")):
			for n: Resource in st.get("npcs"):
				if n != null and n.get("role") == role and not (n.get("gives") as Array).is_empty():
					by_story = " — сейчас решает история: %s" % ", ".join(n.get("gives"))
		print("%s: %s, просьбы: %s%s" % [fn, v.get("title_m"), ", ".join(v.get("kinds")) if not (v.get("kinds") as Array).is_empty() else "нет", by_story])
	print("\n— Свои задания config/quests —")
	var known := {"hunt": mobs, "gather": {}, "clear": {}, "delve": {}}
	for m: Resource in _load_dir("res://config/materials/"):
		known["gather"][String(m.get("id"))] = true
	for l: Resource in _load_dir("res://config/locations/"):
		known["clear"][String(l.get("id"))] = true
		known["delve"][String(l.get("id"))] = true
	var quests := _load_dir("res://config/quests/")
	var names := quests.map(func(q: Resource) -> String: return q.resource_path.get_file().get_basename())
	for q: Resource in quests:
		var fn := q.resource_path.get_file()
		if not (known[q.get("kind")] as Dictionary).has(q.get("target")):
			_e("%s: target «%s» — такого нет (%s)" % [fn, q.get("target"), {"hunt": "враги, config/enemies", "gather": "материалы, config/materials"}.get(q.get("kind"), "пещеры, config/locations")])
		if not roles.has(q.get("giver")):
			_e("%s: giver «%s» — нет такого включённого жителя" % [fn, q.get("giver")])
		var after := String(q.get("after")).trim_suffix(".tres")
		if after != "" and (not names.has(after) or after == fn.get_basename()):
			_e("%s: after «%s» — нет такого задания" % [fn, after])
		print("%s: «%s», %s%s" % [fn, q.get("title"), q.get("giver"), "" if bool(q.get("enabled")) else " (выключено)"])

# рецепты: из чего есть, что получится, можно ли это добыть
func _recipes(mats: Array, wild: bool) -> void:
	print("\n— Рецепты config/recipes —")
	var src := {}
	for m: Resource in mats:
		src[String(m.get("id"))] = not (m.get("drop_from") as Array).is_empty() or (int(m.get("gather_count")) > 0 and (wild or not bool(m.get("for_craft"))))
	var gar := load("res://config/garden.tres")
	for c: Resource in _load_dir("res://config/crops/"):   # сад
		for k: String in ["seed", "crop"]:
			if not src.has(String(c.get(k))):
				_e("%s: %s «%s» — нет такого материала в config/materials" % [c.resource_path.get_file(), k, c.get(k)])
		if bool(c.get("enabled")) and (bool(gar.get("enabled")) or bool(gar.get("berries")) and bool(c.get("wild"))):
			src[String(c.get("crop"))] = true
	for k: Resource in _load_dir("res://config/litter/"):   # мусор и еда тоже идут в дело
		src[k.resource_path.get_file().get_basename()] = bool(k.get("enabled")) and float(k.get("often")) > 0.0
		if float(k.get("in_water")) > 0.0 and bool(k.get("enabled")):   # ловится удочкой
			src[k.resource_path.get_file().get_basename()] = true
		if String(k.get("food")) != "" and not ResourceLoader.exists("res://config/recipes/%s.tres" % k.get("food")):
			_e("%s: food «%s» — такого файла нет в config/recipes" % [k.resource_path.get_file(), k.get("food")])
	for r: Resource in _load_dir("res://config/recipes/"):
		if int(r.get("gives")) == 0:
			src[r.resource_path.get_file().get_basename()] = bool(r.get("enabled"))
	for v: Resource in _load_dir("res://config/vending/"):
		if String(v.get("food")) != "" and not src.has(String(v.get("food"))):
			_e("%s: food «%s» — такого файла нет в config/recipes" % [v.resource_path.get_file(), v.get("food")])
	for r: Resource in _load_dir("res://config/home_parts/"):   # свой дом
		for i in range(1, 4):
			var id := String(r.get("need_%d" % i))
			if id != "" and int(r.get("count_%d" % i)) > 0 and not src.has(id):
				_e("%s: «%s» нет ни в config/materials, ни в config/litter, ни среди еды" % [r.resource_path.get_file(), id])
			elif id != "" and int(r.get("count_%d" % i)) > 0 and not src[id]:
				_w("%s: «%s» негде взять (не растёт и не падает с врагов)" % [r.resource_path.get_file(), id])
	for r: Resource in _load_dir("res://config/recipes/"):
		if int(r.get("where")) == 3:
			continue
		if String(r.get("leaves")) != "" and not src.has(String(r.get("leaves"))):
			_e("%s: leaves «%s» — такого файла нет в config/litter" % [r.resource_path.get_file(), r.get("leaves")])
		var rn := "%s «%s»" % [r.resource_path.get_file(), String(r.get("title"))]
		var needs: Array[String] = []
		for i in range(1, 5):
			var id := String(r.get("need_%d" % i))
			if id == "" or int(r.get("count_%d" % i)) <= 0:
				continue
			needs.append("%s ×%d" % [id, int(r.get("count_%d" % i))])
			if not src.has(id):
				_e("%s: «%s» нет ни в config/materials, ни в config/litter, ни среди еды" % [rn, id])
			elif not src[id]:
				_w("%s: «%s» негде взять (не растёт и не падает с врагов)" % [rn, id])
		print("%s: %s%s%s" % [rn, ", ".join(needs), "" if bool(r.get("known")) else ", закрыт", "" if bool(r.get("enabled")) else ", ВЫКЛЮЧЕН"])
		if needs.is_empty():
			_w("%s: ничего не требует" % rn)
		var item := String(r.get("item"))
		match int(r.get("gives")):
			6:
				if not ResourceLoader.exists("res://config/clothes/%s.tres" % item):
					_e("%s: item «%s» — такого файла нет в config/clothes" % [rn, item])
			7:
				if item != "" and not ResourceLoader.exists("res://config/weapons/%s.tres" % item):
					_e("%s: item «%s» — такого файла нет в config/weapons" % [rn, item])
			8:
				if not item in ["shield", "head", "body", "feet"]:
					_e("%s: item «%s» — нужно shield, head, body или feet" % [rn, item])
			12:
				if not ResourceLoader.exists("res://config/wonders/%s.tres" % item):
					_e("%s: item «%s» — такого чуда нет в config/wonders" % [rn, item])
			13:
				if not ResourceLoader.exists("res://config/loot/%s.tres" % item):
					_e("%s: item «%s» — такой вещи нет в config/loot" % [rn, item])
			14:
				if not item in ["1", "2"]:
					_e("%s: item «%s» — нужно 1 или 2" % [rn, item])
			10:
				if not src.has(item):
					_e("%s: item «%s» — такого материала нет" % [rn, item])
