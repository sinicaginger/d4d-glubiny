class_name LabFairy
extends RefCounted
## Пульт → «Мир» → «Земля» → «★ Деревья и кусты»: собрать своё дерево, куст или гриб. Слева большое превью (fairy_view.gd).
## Каждое растение — файл в config/fairy_trees (FairyTreeDef), общее для всех — config/fairy_look.tres. Новое поле: допиши его в PARTS.

const PAGE := "★ Деревья и кусты: собрать своё"
const KEY := "fairy"
const DIR := "res://config/fairy_trees/"
const L := "res://config/fairy_look.tres"
const BLANK := "res://scripts/config/fairy_tree_def.gd"
# раздел → поля. «дерево:», «гриб:» и так далее — только у них
const PARTS := {
	"Ствол и корни": ["plant", "tall", "vary", "дерево:Ствол", "дерево:trunk", "дерево:trunk_bend", "trunk_thick", "дерево:veins", "дерево:Корни", "дерево:root_big", "гриб:trunk_bend"],
	"Ветви и крона": ["дерево:Ветви", "дерево:boughs", "лист:twigs", "лист:Крона", "дерево:crown_form", "crown_wide", "не куст:crown_tall", "puffs", "лист:puff_big", "лист:clumps", "лист:airy", "ragged", "дерево:hang"],
	"Листья": ["лист:leaf_form", "лист:leaf_big", "лист:fluffy", "гриб:spots"],
	"Цвета": ["leaf_light", "leaf_mid", "leaf_dark", "лист:leaf_glow", "лист:Второй цвет", "лист:leaf_two_part", "лист:leaf_two", "лист:leaf_two_how", "не куст:Ствол", "не куст:bark_a", "не куст:bark_b",
		"дерево:moss", "дерево:moss_color", "лист:twig_color", "гриб:spots_color"],
	"Украшения": ["decor", "есть:decor_many", "есть:decor_big", "есть:decor_color", "есть:decor_glow"],
	"Где растёт": [],
	"Сбить гриб": ["гриб:hp", "гриб:gives", "гриб:gives_count", "гриб:regrow"],
	"Общее": [],
}
# кубики внутри раздела: [кнопка, у кого она есть, что меняет]
const DICE := {
	"Ствол и корни": [["Случайный ствол", "дерево", ["trunk", "trunk_bend", "trunk_thick", "veins"]], ["Случайные корни", "дерево", ["root_big"]]],
	"Ветви и крона": [["Случайные ветви", "лист", ["boughs", "twigs"]], ["Случайная крона", "лист", ["crown_form", "crown_wide", "crown_tall", "puffs", "puff_big", "clumps", "airy", "ragged", "hang"]]],
	"Листья": [["Случайные листья", "лист", ["leaf_form", "leaf_big", "fluffy"]]],
	"Украшения": [["Случайные украшения", "лист", ["decor", "decor_many", "decor_big"]]],
}
const CAPS := {"plant": "Что это", "tall": "Высота, м (герой чуть ниже двух)", "trunk": "Какой ствол", "crown_form": "Форма кроны", "leaf_form": "Какие листья", "puffs": "Из скольких комков собрано",
	"decor": "Что на нём растёт", "leaf_two_how": "Как лежит второй цвет", "crown_wide": "Ширина: 1 — такая же, как высота", "crown_tall": "Какую часть высоты занимает крона"}
const MUSH := {"leaf_light": "Макушка шляпки", "leaf_mid": "Шляпка", "leaf_dark": "Край шляпки", "bark_a": "Ножка на свету", "bark_b": "Ножка внизу", "puffs": "Сколько грибов вместе", "trunk_thick": "Толщина ножки", "trunk_bend": "Как сильно изогнута ножка", "crown_wide": "Ширина шляпки", "crown_tall": "Вытянутая: больше — шляпка как колокольчик", "ragged": "Шляпка неровная"}
const LOOKS := ["many", "wind", "crisp", "sun_through", "amount", "mush_hit"]
# красивые сочетания для «Случайного»: свет, основной, тень, второй, кора, кора в тени
const PALETTES := [
	["d6ec6a", "6fbf4e", "23756a", "f2d667", "a87a5c", "5c3a40"], ["ffe6ee", "ffa9c6", "b565a8", "ffd0dc", "8f6468", "4a2f44"],
	["fff2a0", "ffc93d", "d07a2c", "c9d95a", "a58a74", "5e4a4e"], ["ffb25e", "ee5a3c", "8e2550", "ff9a3c", "8a5f58", "472a3a"],
	["efe0ff", "b698f2", "6350b8", "f7b6e6", "8d7384", "4a3858"], ["c4f2e4", "4fae9f", "20557f", "e8fff4", "8a6a5e", "4a3440"],
	["f4fbff", "9fd4f5", "5a68c4", "dcc8ff", "8b88b0", "43406e"], ["c9ffd0", "4fd0a4", "2a6fa0", "b8f06a", "a07fa0", "573f6b"],
	["ffc9c9", "ff6f91", "a83a86", "ffd0a0", "9a6c6c", "4d2f4a"], ["fff6e0", "ffd2a8", "d98a8a", "ffb0b0", "a8806c", "5c4048"],
	["b8fff4", "58c8e8", "5a5fd0", "c0a0ff", "9aa6d8", "4c4c8a"], ["e8ff9a", "a8cf3a", "3f8a5a", "ffdf5a", "9c7a58", "50383c"],
	["ffd9f5", "e58ae0", "7f4fc0", "ffc0c8", "8a6a8c", "44305c"], ["d2f58c", "58c07a", "1f6d80", "a0e8d0", "b98d6c", "6a4448"]]
const NAME_A := ["Лунн", "Звёздн", "Сонн", "Облачн", "Туманн", "Рассветн", "Медов", "Тих", "Хрустальн", "Шепчущ", "Солнечн", "Янтарн", "Сиренев", "Зимн"]
const NAME_B := {0: ["ый", "дуб", "клён", "ясень", "кедр", "вяз"], 1: ["ый", "куст", "шиповник", "вереск", "можжевельник"], 2: ["ый", "гриб", "груздь", "колокольчик"]}

static func has(path: String, nm: String) -> bool:
	return path.begins_with(DIR) or path == L and nm != "enabled"

static func files() -> Array:
	return Game._list_res(DIR.trim_suffix("/"))

static func current(w: Control) -> String:
	var fs := files()
	return w._fairy_file if fs.has(w._fairy_file) else fs[0] if not fs.is_empty() else ""

# свои поля растения: без тех, что достались от деревьев из кубиков
static func own() -> Array:
	var out: Array = ["title"]
	var mine := false
	for p: Dictionary in FairyTreeDef.new().get_property_list():
		if p["name"] == "Что это":
			mine = true
		if mine and int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out.append(String(p["name"]))
	return out

static func values(w: Control, path: String) -> Dictionary:
	var v := {}
	for nm: String in own():
		v[nm] = w.val(path, nm)
	return v

static func kind(w: Control, path: String) -> String:
	return "%s|%s" % [w.val(path, "plant"), w.val(path, "decor")]

static func fits(tag: String, plant: int, decor: int) -> bool:
	match tag:
		"дерево": return plant == 0
		"гриб": return plant == 2
		"лист": return plant != 2
		"не куст": return plant != 1
		"есть": return decor > 0
	return true

# ───── страница ─────

static func fill(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	var g: Node = w.g
	w._head.hide()
	if not g.surface:
		rows.add_child(ui._note("Ты в пещере: превью появится, когда выйдешь на землю."))
	elif not g.sg_on:
		w._gfx_box("ground", "Гладкая земля и трава")
	if not w.val(L, "enabled"):
		w._off_boxes([[L, "enabled"]], "в мире этих растений нет, собирать и сохранять их можно")
	var path := current(w)
	w._fairy_file = path
	if path == "":
		rows.add_child(ui._button("Собрать первое дерево", func() -> void: _new(w, FairyTreeDef.new(), "Моё дерево")))
		return
	w._fairy_kind = kind(w, path)
	_pick(w, rows, path)
	_name_row(w, rows, path)
	_dice(w, rows, path)
	var cur: String = ui.sub_open.get(KEY, "Ствол и корни")
	if not PARTS.has(cur):
		cur = "Ствол и корни"
	w._sub = ui._strip(PARTS.keys(), func(n: String) -> void:
		ui.sub_open[KEY] = n
		w.fill(), func(n: String) -> bool: return _hot(w, path, n))
	ui._strip_mark(w._sub, cur)
	rows.add_child(w._sub)
	var pl := int(w.val(path, "plant"))
	var dc := int(w.val(path, "decor"))
	_part_dice(w, rows, path, cur, pl)
	for s: String in PARTS[cur]:
		var nm := s.get_slice(":", s.get_slice_count(":") - 1)
		if s.contains(":") and not fits(s.get_slice(":", 0), pl, dc):
			continue
		if not nm.unicode_at(0) < 128:              # это заголовок
			rows.add_child(ui._label(nm, 17))
			continue
		rows.add_child(w._row(path, w._prop(path, nm), MUSH.get(nm, "") if pl == 2 and MUSH.has(nm) else CAPS.get(nm, "")))
	if cur == "Листья" and pl != 2:
		_own_pic(w, rows, path)
	elif cur == "Где растёт":
		_lands(w, rows, path)
	elif cur == "Сбить гриб" and pl != 2:
		rows.add_child(ui._note("Это только для грибов. Деревья рубят топором."))
	elif cur == "Общее":
		rows.add_child(ui._note("Для всех сказочных растений сразу."))
		for nm: String in LOOKS:
			rows.add_child(w._row(L, w._prop(L, nm)))

static func _hot(w: Control, path: String, part: String) -> bool:
	if part == "Общее":
		return LOOKS.any(func(nm: String) -> bool: return (w.pend.get(L, {}) as Dictionary).has(nm))
	var p: Dictionary = w.pend.get(path, {})
	if part == "Где растёт":
		return p.has("lands") or p.has("often")
	return (PARTS[part] as Array).any(func(s: String) -> bool: return p.has(s.get_slice(":", s.get_slice_count(":") - 1)))

static func _go(w: Control, path: String) -> void:
	w._fairy_file = path
	w.fill.call_deferred()

static func _pick(w: Control, rows: Control, path: String) -> void:
	var ui: Control = w.ui
	var h := HBoxContainer.new()
	rows.add_child(h)
	var fs := files()
	var o: OptionButton = w._options()
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shown: Array = []
	for k in 3:
		for f: String in fs:
			if int(w._file_val(f, "plant")) == k:
				o.add_item("%s: %s%s" % [["Дерево", "Куст", "Гриб"][k], w._title(f), "  •" if w.pend.has(f) else ""])
				o.set_item_metadata(o.item_count - 1, f)
				shown.append(f)
				if f == path:
					o.selected = o.item_count - 1
	o.item_selected.connect(func(i: int) -> void: _go(w, o.get_item_metadata(i)))
	var at := shown.find(path)
	h.add_child(ui._button("◀", func() -> void: _go(w, shown[posmod(at - 1, shown.size())])))
	h.add_child(o)
	h.add_child(ui._button("▶", func() -> void: _go(w, shown[(at + 1) % shown.size()])))

static func _name_row(w: Control, rows: Control, path: String) -> void:
	var ui: Control = w.ui
	var h := HBoxContainer.new()
	h.set_meta("field", path + "|title")
	rows.add_child(h)
	var e := LineEdit.new()
	e.text = String(w.val(path, "title"))
	e.placeholder_text = "Название"
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(e)
	var b: Button = ui._button("Сохранить как новое", func() -> void: _new(w, null, e.text))
	b.tooltip_text = "Появится новое растение с этим названием, а прежнее останется каким было.\nЧтобы изменить само прежнее, нажми «Сохранить» внизу"
	h.add_child(b)
	e.text_submitted.connect(func(_t: String) -> void: _new(w, null, e.text))
	var d: Button = ui._button("Удалить", func() -> void: _drop(w, path))
	d.tooltip_text = "Убрать это растение совсем. Вернуть: «Ещё» → «Отменить последнее сохранение»"
	h.add_child(d)

static func _dice(w: Control, rows: Control, path: String) -> void:
	var h := HBoxContainer.new()
	rows.add_child(h)
	for it: Array in [["Случайное", true, true, "Всё разом: форма, листья, цвета"], ["Другая форма", true, false, "Цвета останутся"], ["Другие цвета", false, true, "Форма останется"]]:
		var b: Button = w.ui._button(it[0], func() -> void:
			roll(w, path, it[1], it[2])
			w.fill.call_deferred())
		b.tooltip_text = it[3]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)

static func _part_dice(w: Control, rows: Control, path: String, part: String, pl: int) -> void:
	var h := HBoxContainer.new()
	for it: Array in DICE.get(part, []):
		if not fits(it[1], pl, 0):
			continue
		var b: Button = w.ui._button(it[0], func() -> void:
			roll_part(w, path, it[2])
			w.fill.call_deferred())
		b.tooltip_text = "Остальное останется как есть"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	if h.get_child_count() > 0:
		rows.add_child(h)
	else:
		h.free()

static func _own_pic(w: Control, rows: Control, path: String) -> void:
	rows.add_child(w.ui._label("Свой рисунок листьев", 17))
	var e := LineEdit.new()
	var t := w.val(path, "leaf_pic") as Texture2D
	e.text = t.resource_path if t != null else ""
	e.placeholder_text = "res://sprites/fairy/мой_лист.png"
	e.text_submitted.connect(func(s: String) -> void:
		s = s.strip_edges()
		if s != "" and not (ResourceLoader.exists(s) and load(s) is Texture2D):
			w._msg.text = "Такой картинки в проекте нет: %s" % s
			return
		w.put(path, "leaf_pic", load(s) if s != "" else null))
	rows.add_child(e)
	rows.add_child(w.ui._note("Пучок листьев на прозрачном фоне, лучше серый: цвет ему даст растение. Положи PNG в проект, впиши путь и нажми Enter. Пусто — готовые листья."))
	rows.add_child(w._row(path, w._prop(path, "leaf_pic_own"), "Чьи цвета: 0 — растения, 1 — самой картинки"))

static func _lands(w: Control, rows: Control, path: String) -> void:
	var ui: Control = w.ui
	rows.add_child(ui._note("Отметь земли. Где растёт хоть одно сказочное дерево, прежние деревья не растут. Кусты и грибы прежним не мешают."))
	var none := true
	for it: Array in w._biome_list():
		var b := it[2] as SurfaceBiomeDef
		if b.id == "":
			continue
		none = false
		var live: bool = w._maker.has_biome(it[0]) if it[1] == "enabled" else w.val(it[0], it[1])
		rows.add_child(ui._check("%s%s" % [b.title, "" if live else "   (этой земли в новых мирах нет)"], (w.val(path, "lands") as PackedStringArray).has(b.id), func(on: bool) -> void:
			var l := (w.val(path, "lands") as PackedStringArray).duplicate()
			if on and not l.has(b.id):
				l.append(b.id)
			elif not on and l.has(b.id):
				l.remove_at(l.find(b.id))
			w.put(path, "lands", l)))
	if none:
		return
	rows.add_child(w._row(path, w._prop(path, "often"), "Как часто: сколько на поле 100 на 100 метров"))
	rows.add_child(ui._button("Поставить одно рядом с героем: закрой пульт и посмотри", func() -> void: w._msg.text = w.g._fairy_trial(values(w, path))))

# ───── новое и удалить ─────

static func _new(w: Control, from: FairyTreeDef, named: String) -> void:
	named = named.strip_edges()
	if named == "":
		w._msg.text = "Сначала напиши название."
		return
	var f := from
	if f == null:
		f = FairyTreeDef.new()
		var v := values(w, w._fairy_file)
		for nm: String in v:
			f.set(nm, v[nm])
	if files().any(func(p: String) -> bool: return String(w._file_val(p, "title")) == named):
		var i := 2
		while files().any(func(p: String) -> bool: return String(w._file_val(p, "title")) == "%s %d" % [named, i]):
			i += 1
		named = "%s %d" % [named, i]
	f.title = named
	var num := 40
	for p: String in files():
		num = maxi(num, int(p.get_file().get_slice("_", 0)))
	var to := "%s%02d_mine.tres" % [DIR, num + 1]
	var text := "[gd_resource type=\"Resource\" script_class=\"FairyTreeDef\" format=3]\n\n[ext_resource type=\"Script\" path=\"%s\" id=\"1\"]\n\n[resource]\nscript = ExtResource(\"1\")\n" % BLANK
	var clean := FairyTreeDef.new()
	for nm: String in own():
		text = w.patch(text, clean, nm, f.get(nm))
	if text == "" or not w._store(to, text):
		w._msg.text = "Не получилось создать файл."
		return
	w.pend.erase(w._fairy_file)          # правки ушли в новое, прежнее каким было
	w._undo_push({to: null})
	w._fairy_file = to
	await w._apply([to])
	w.fill()
	w._msg.text = "Готово: «%s». Где ему расти, выбери в «Где растёт»." % named if f.lands.is_empty() else "Готово: «%s»." % named

static func _drop(w: Control, path: String) -> void:
	var fs := files()
	var named: String = w._title(path)
	w.pend.erase(path)
	w._undo_push({path: FileAccess.get_file_as_string(path)})
	DirAccess.remove_absolute(path)
	FileWatch.forget()
	w._fairy_file = fs[posmod(fs.find(path) - 1, fs.size())] if fs.size() > 1 else ""
	await w._apply([path])
	w.fill()
	w._msg.text = "«%s» удалено. Вернуть: «Ещё» → «Отменить последнее сохранение»." % named

# ───── случайное ─────

static func roll(w: Control, path: String, form: bool, color: bool) -> void:
	var pl := int(w.val(path, "plant"))
	var v := {}
	if form:
		_roll_form(v, pl)
	if color:
		_roll_color(v, pl)
	if form and color:
		var nb: Array = NAME_B[pl]
		var a: String = NAME_A.pick_random()
		v["title"] = a + ("ий" if a in ["Тих", "Шепчущ", "Зимн"] else nb[0]) + " " + nb[1 + randi() % (nb.size() - 1)]
	_put(w, path, v)

# случайной станет только эта часть
static func roll_part(w: Control, path: String, only: Array) -> void:
	var v := {}
	_roll_form(v, int(w.val(path, "plant")))
	for nm: String in v.keys():
		if not only.has(nm):
			v.erase(nm)
	# сердце, месяц, завиток и ёлка держатся на одном стволе
	var c := int(v.get("crown_form", w.val(path, "crown_form")))
	if c in [2, 6, 7, 8] and int(v.get("trunk", w.val(path, "trunk"))) > 2:
		v["trunk"] = 1
	_put(w, path, v)

static func _put(w: Control, path: String, v: Dictionary) -> void:
	var ps := {}
	for nm: String in v:
		ps[nm] = snappedf(v[nm], 0.05) if v[nm] is float else v[nm]
	w.put_all(path, ps)

static func _roll_form(v: Dictionary, pl: int) -> void:
	var rf := func(a: float, b: float) -> float: return randf_range(a, b)
	v["ragged"] = rf.call(0.25, 0.6)
	if pl == 2:
		v.merge({"tall": rf.call(0.8, 6.0), "crown_wide": rf.call(0.6, 1.3), "crown_tall": rf.call(0.45, 1.0), "puffs": randi_range(1, 6), "trunk_bend": rf.call(0.3, 1.3), "trunk_thick": rf.call(0.7, 1.4), "spots": randf() < 0.75})
		return
	v["leaf_form"] = randi_range(0, 5)
	v["clumps"] = [0.0, 0.15, 0.15, 0.3, 0.7].pick_random()
	v["airy"] = rf.call(0.2, 0.55)
	v["leaf_big"] = rf.call(0.75, 1.3)
	v["fluffy"] = rf.call(0.8, 1.25)
	v["puff_big"] = rf.call(0.85, 1.2)
	v["decor"] = 0
	if randf() < 0.5:
		v["decor"] = randi_range(1, 2 if pl == 1 else 5)
		v["decor_many"] = randi_range(8, 26)
		v["decor_big"] = rf.call(0.8, 1.3)
	if pl == 1:
		v.merge({"tall": rf.call(0.9, 2.6), "crown_wide": rf.call(1.0, 1.8), "puffs": randi_range(5, 10), "crown_form": [0, 4, 5, 9, 9, 10, 10].pick_random(), "twigs": rf.call(0.2, 0.9)})
		return
	var c: int = [0, 0, 1, 2, 3, 3, 4, 4, 5, 6, 7, 8, 9, 9, 9, 10, 10, 10].pick_random()
	v["crown_form"] = c
	v["trunk"] = randi_range(0, 5) if not c in [2, 6, 7, 8] else [0, 1, 2].pick_random()
	v["tall"] = rf.call(6.0, 15.0)
	v["boughs"] = [0, 0, 1, 2, 3].pick_random() if not c in [2, 6, 7, 8] else 0
	v["twigs"] = rf.call(0.3, 1.0) if c == 10 or randf() < 0.4 else 0.0
	if randf() < 0.55:          # обычное: ровный ствол, небольшие корни
		v["trunk"] = 0 if c in [2, 6, 7, 8] or randf() < 0.5 else [1, 4].pick_random()
		v.merge({"trunk_bend": rf.call(0.1, 0.7), "trunk_thick": rf.call(0.7, 1.2), "veins": rf.call(0.1, 0.5), "root_big": rf.call(0.2, 0.9)})
	else:                       # старое и чудное
		v.merge({"trunk_bend": rf.call(0.8, 2.9) if v["trunk"] == 1 else rf.call(0.5, 1.8), "trunk_thick": rf.call(1.0, 1.9), "veins": rf.call(0.6, 1.0), "root_big": rf.call(1.2, 2.6)})
	# у каждой формы свои удачные пропорции: [ширина от и до, доля кроны от и до, комков от и до]
	var ok: Array = [[0.8, 1.2, 0.6, 0.74, 14, 22], [0.7, 1.0, 0.6, 0.8, 8, 14], [0.4, 0.65, 0.8, 0.9, 6, 10], [0.9, 1.3, 0.25, 0.4, 7, 11], [0.95, 1.25, 0.45, 0.6, 13, 19],
		[0.95, 1.3, 0.55, 0.7, 5, 9], [0.85, 1.0, 0.62, 0.72, 15, 18], [0.7, 0.9, 0.7, 0.8, 16, 20], [0.65, 0.8, 0.75, 0.85, 15, 18],
		[0.7, 1.35, 0.5, 0.78, 6, 12], [0.9, 1.4, 0.45, 0.7, 5, 14]][c]
	v["crown_wide"] = rf.call(ok[0], ok[1])
	v["crown_tall"] = rf.call(ok[2], ok[3])
	v["puffs"] = randi_range(ok[4], ok[5])
	v["hang"] = rf.call(0.5, 0.9) if c == 4 else rf.call(0.2, 0.5) if c in [0, 3] and randf() < 0.2 else 0.0
	if c == 2 and randf() < 0.6:
		v["leaf_form"] = 6

static func _roll_color(v: Dictionary, _pl: int) -> void:
	var p: Array = PALETTES.pick_random()
	var turn := randf_range(-0.03, 0.03)
	var c := func(i: int) -> Color:
		var x := Color(String(p[i]))
		return Color.from_hsv(fposmod(x.h + turn, 1.0), x.s * 0.85, x.v)
	v.merge({"leaf_light": c.call(0), "leaf_mid": c.call(1), "leaf_dark": c.call(2), "leaf_two": c.call(3), "bark_a": c.call(4), "bark_b": c.call(5), "twig_color": (c.call(4) as Color).lerp(Color(0.72, 0.3, 0.26), 0.6)})
	v["leaf_two_part"] = [0.0, 0.2, 0.35, 0.5].pick_random()
	v["leaf_two_how"] = randi_range(0, 2)
	v["leaf_glow"] = 0.15 if randf() < 0.12 else 0.0
	v["moss"] = [0.0, 0.15, 0.3, 0.45].pick_random()
	v["decor_color"] = Color.from_hsv(fposmod((v["leaf_mid"] as Color).h + [0.4, 0.5, 0.6, 0.15].pick_random(), 1.0), randf_range(0.4, 0.75), 1.0)
	v["decor_glow"] = [0.0, 0.0, 1.2].pick_random()

# после каждой правки: показать её на превью
static func show(w: Control) -> void:
	var path := current(w)
	if path == "":
		return
	if w._fairy_kind != "" and kind(w, path) != w._fairy_kind:      # сменилось, что это: у грибов и кустов строки другие
		w._fairy_kind = ""
		w.fill.call_deferred()
	var lk := {}
	for nm: String in LOOKS:
		lk[nm] = w.val(L, nm)
	w._fairy_view.show_plant(values(w, path), lk, path)
	var it := ground(w, path)
	if not it.is_empty():
		w._fairy_view.show_bio(LabGround.bio(w, it), it[2])

# на чьей земле стоит: первая из отмеченных, иначе там, где герой
static func ground(w: Control, path: String) -> Array:
	var list: Array = w._biome_list()
	var lands: PackedStringArray = w.val(path, "lands")
	var g: Node = w.g
	var here: SurfaceBiomeDef = g._surf_biome_at(g._cell_of(g.player.global_position)) if g.surface else null
	for id: String in Array(lands) + ([here.id] if here != null else []):
		for it: Array in list:
			if (it[2] as SurfaceBiomeDef).id == id:
				return it
	return list[0] if not list.is_empty() else []
