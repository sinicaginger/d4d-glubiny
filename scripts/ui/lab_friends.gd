class_name LabFriends
extends RefCounted
## Пульт → «Мир» → «Существа» → «★ Кто идёт со мной»: отметить любых существ и врагов, и они сразу пойдут рядом, без ловли.
## Это проба (cr_trial в 12n2_friends.gd): дружба и свои друзья в сохранении не меняются.

const PAGE := "★ Кто идёт со мной"
const WHERE := "★ Друзья по биомам"
const DIR := "res://config/creatures/"

# [биом, есть ли он в новых мирах], сначала те, что есть
static func _biomes(w: Control) -> Array:
	var all := Game._list_res("res://config/surface_biomes").map(func(p: String) -> Array: return [load(p), bool(w._maker.has_biome(p))])
	return all.filter(func(x: Array) -> bool: return x[1]) + all.filter(func(x: Array) -> bool: return not x[1])

# где вид живёт. Пустой список в файле — «везде, кроме биомов-пятен», то есть кроме песков и снегов
static func _lives(w: Control, path: String) -> Array:
	var v: Array = w.val(path, "biomes")
	return v if not v.is_empty() else _usual(w)

static func _usual(w: Control) -> Array:
	return _biomes(w).map(func(x: Array) -> SurfaceBiomeDef: return x[0]).filter(func(b: SurfaceBiomeDef) -> bool: return not b.patches)

static func fill_where(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	w._off_boxes(w._gates("res://config/creatures.tres"), "существ в мире не будет")
	var all: Array = Game._list_res(DIR.trim_suffix("/"))
	rows.add_child(ui._note("Отметь под биомом, кто в нём живёт. Ниже — кто вообще есть в игре и как часто встречается."))
	rows.add_child(w.how_many("res://config/creatures.tres|density"))
	for part: Array in _biomes(w):
		var b: SurfaceBiomeDef = part[0]
		rows.add_child(ui._label(b.title + ("" if part[1] else "   (сейчас его нет в новых мирах)"), 17))
		var fl := HFlowContainer.new()
		rows.add_child(fl)
		for path: String in all:
			var c: CheckBox = ui._check(w._title(path), _lives(w, path).has(b), func(_v: bool) -> void: pass)
			c.set_meta("who", path)
			c.set_meta("where", b)
			c.modulate.a = 1.0 if w.val(path, "enabled") else 0.45
			c.tooltip_text = "" if w.val(path, "enabled") else "Выключен: галочка внизу страницы"
			c.toggled.connect(func(on: bool) -> void:
				var has := _lives(w, path)
				var now: Array[SurfaceBiomeDef] = []
				for x: Array in _biomes(w):
					if (on if x[0] == b else has.has(x[0])):
						now.append(x[0])
				if now.is_empty():       # пустой список значит «везде», а не «нигде»
					c.set_pressed_no_signal(true)
					w._msg.text = "Это последний биом, где живёт «%s». Чтобы этого вида не было совсем, сними его галочку внизу." % w._title(path)
					return
				if now == _usual(w):        # как по умолчанию: и новый биом сам попадёт в список
					now.clear()
				w.put(path, "biomes", now))
			fl.add_child(c)
	rows.add_child(ui._label("Кто есть в игре и как часто встречается", 17))
	rows.add_child(ui._note("Чем больше число, тем чаще вид попадается среди тех, кто живёт в том же биоме. 0 — сам не встречается."))
	for path: String in all:
		var h := HBoxContainer.new()
		h.set_meta("field", path + "|often")
		var c: CheckBox = ui._check(w._title(path), w.val(path, "enabled"), func(on: bool) -> void:
			w.put(path, "enabled", on)
			w.fill.call_deferred())
		c.custom_minimum_size.x = 170
		h.add_child(c)
		var e: Control = w._editor(path, w._prop(path, "often"), func(v: Variant) -> void: w.put(path, "often", v))
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(e)
		rows.add_child(h)

static func fill(w: Control, rows: Control) -> void:
	var g: Node = w.g
	var ui: Control = w.ui
	var on: Array = g._fr_ids()
	w._off_boxes(w._gates("res://config/creatures.tres"), "никто не придёт")
	rows.add_child(w.how_many("res://config/creatures.tres|density"))
	rows.add_child(ui._note("Появляются и уходят сразу, сохранять не нужно. Сразу идут не больше %d. Дружба и твои друзья от этого не меняются, после перезапуска игры с тобой снова будут только они. Враги, которых победят пробные друзья, засчитаются как обычно." % g.FR_TRIAL_MAX))
	var n: Label = ui._label("", 15)
	rows.add_child(n)
	var h := HBoxContainer.new()
	rows.add_child(h)
	var mine: Button = ui._button("Вернуть моих друзей", func() -> void:
		g._fr_trial_end()
		w.fill())
	mine.tooltip_text = "Снять все пробные галочки: пойдут те, кто выбран в бестиарии"
	h.add_child(mine)
	h.add_child(ui._button("Никого", func() -> void:
		g._fr_trial([])
		w.fill()))
	var tell := func() -> void:
		var ids: Array = g._fr_ids()
		n.text = "Идут с тобой: %d из %d" % [ids.size(), g.FR_TRIAL_MAX] if g.cr_trial != null else "Идут твои друзья: %d" % ids.size()
		mine.disabled = g.cr_trial == null
	tell.call()
	var big: CheckBox = ui._check("Показать взрослыми", g.cr_trial_grown, func(v: bool) -> void:
		g.cr_trial_grown = v
		var ids: Array = g._fr_ids().duplicate()
		g._fr_trial(ids)
		for id: String in ids:
			g._fr_again(id)
		w.fill.call_deferred())
	big.tooltip_text = "Какими они станут, когда вырастут. Только для пробы"
	rows.add_child(big)
	for part: Array in [["Существа", _creatures()], ["Враги, которых можно приручить", _beasts()]]:
		rows.add_child(ui._label(part[0], 17))
		for id: String in part[1]:
			var d: CreatureDef = g._cr_def(id)
			if d == null:
				continue
			var c: CheckBox = ui._check(d.title, on.has(id), func(_v: bool) -> void: pass)
			c.toggled.connect(func(v: bool) -> void:
				if not g._fr_trial_set(id, v):
					c.set_pressed_no_signal(false)
					w._msg.text = "Сразу идут не больше %d. Сними с кого-нибудь галочку." % g.FR_TRIAL_MAX
				else:
					w._msg.text = ""
				tell.call())
			var vb := VBoxContainer.new()
			vb.add_theme_constant_override("separation", -4)
			rows.add_child(vb)
			vb.add_child(c)
			var t: String = g._cr_help_text(d, 0)
			if t != "":
				var l: Label = ui._label("       " + t, 12)
				l.modulate.a = 0.6
				l.clip_text = true
				l.mouse_filter = Control.MOUSE_FILTER_PASS
				l.tooltip_text = t
				vb.add_child(l)

static func _creatures() -> Array:
	return Game._list_res("res://config/creatures").map(func(p: String) -> String: return (load(p) as CreatureDef).id)

static func _beasts() -> Array:
	var out: Array = []
	for id: String in Game.enemy_defs:
		if (Game.enemy_defs[id] as EnemyDef).tameable:
			out.append("m:" + id)
	return out
