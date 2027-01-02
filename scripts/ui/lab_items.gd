class_name LabItems
extends RefCounted
## Пульт → «Вещи»: все вещи игры картинками, нажал — вещь в рюкзаке. Только для проб, как и весь пульт.
## Список собирается сам: новый файл в config/weapons, clothes, recipes (блюда), materials или litter появится здесь без правок.
## Щиты, броня и украшения — GEAR в 05_items.gd. Вещь, которую создаёт отдельная функция (_make_…), дописать в _gear() ниже.

const ALL := "Всё"
const COUNTS := [1, 5, 10, 20]
const RARITY := ["обычное", "добротное", "редкое", "легендарное"]
const CELL := Vector2(118, 104)

static var _tab := "Оружие"
static var _find := ""
static var _n := 1
static var _rar := 0

static func build(page: Control, ui: Control) -> void:
	var find := LineEdit.new()
	var box: VBoxContainer = ui._scroll(page)
	var show := func() -> void: _fill(box, ui)
	var strip: OptionButton = ui._pick_tabs(["Чудеса", "Оружие", "Броня", "Снаряжение", "Зелья", "Еда", "Материалы", "Мусор", ALL], func(n: String) -> void:
		_tab = n
		_find = ""
		find.text = ""
		show.call()
		ui._to_top(box))
	strip.fit_to_longest_item = false
	ui._pick_mark(strip, _tab)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	page.add_child(h)
	h.add_child(strip)
	var n_pick := OptionButton.new()
	n_pick.tooltip_text = "Сколько штук давать за одно нажатие. Оружие, броня и украшения — всегда по одной"
	for c: int in COUNTS:
		n_pick.add_item("%d шт." % c)
	n_pick.selected = COUNTS.find(_n)
	n_pick.item_selected.connect(func(i: int) -> void: _n = COUNTS[i])
	var r_pick := OptionButton.new()
	r_pick.tooltip_text = "Каким выйдет оружие, щит, броня и украшение. Сила — под врагов там, где стоит герой, а у меди, железа и звёздного — не ниже их земель"
	for t: String in RARITY:
		r_pick.add_item(t)
	r_pick.selected = _rar
	r_pick.item_selected.connect(func(i: int) -> void:
		_rar = i
		show.call())
	for o: OptionButton in [n_pick, r_pick]:
		o.focus_mode = Control.FOCUS_NONE
		h.add_child(o)
	find.placeholder_text = "поиск: меч, кола…"
	find.clear_button_enabled = true
	find.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	find.text = _find
	find.text_changed.connect(func(t: String) -> void:
		_find = t.strip_edges().to_lower()
		show.call())
	h.add_child(find)
	page.move_child(box.get_parent(), -1)   # список — под полоской и поиском
	page.set_meta("show", show)

## все вещи: [{tab, it — образец, make: сколько → вещь, to: "" рюкзак, "bag" мешок для мусора, "torch" факелы}]
static func list(g: Node) -> Array:
	var out: Array = []
	var add := func(tab: String, make: Callable, to := "") -> void:
		var it: Dictionary = make.call(1)
		if not it.is_empty():
			out.append({"tab": tab, "it": it, "make": make, "to": to})
	for w: Resource in g._weapon_defs():
		add.call("Оружие", func(_k: int) -> Dictionary: return _for_land(g, _rar, g._make_weapon.bind(_rar, w.get("title"), true)))
	for slot: String in g.GEAR:
		for row: Dictionary in g.GEAR[slot]:
			add.call("Броня", func(_k: int) -> Dictionary: return _for_land(g, _rar, g._make_gear.bind(slot, row, _rar)))
	for d: ClothDef in g._cloth_defs():
		add.call("Броня", func(_k: int) -> Dictionary: return _for_land(g, 0, g._make_cloth.bind(d)))
	for d: LootThingDef in g._lt_things():   # config/loot: у каждой своя редкость, выбор сверху на них не действует
		if d.kind != 7:
			add.call("Оружие" if d.kind == 0 else "Броня", func(_k: int) -> Dictionary: return _for_land(g, d.rarity, g._lt_make.bind(d)))
	_gear(g, add)
	add.call("Зелья", g._make_heal)
	for pc: int in g.POTION_COLORS.size():
		if g.potion_map.has(pc):
			add.call("Зелья", func(k: int) -> Dictionary:
				var it: Dictionary = g._make_potion()
				it.merge({"pc": pc, "count": k, "ov": {"L": g.POTION_COLORS[pc][1]}}, true)
				return it)
	for r: RecipeDef in g._recipes():
		if r.gives == 0:
			add.call("Еда", func(k: int) -> Dictionary: return g._food_item(r, k))
	for id: String in g._materials():
		add.call("Материалы", func(k: int) -> Dictionary: return g._mat_item(id, k))
	for l: LitterKindDef in g._lit_kinds():
		if l.food == "":   # кола и шоколадки — уже в «Еде»
			add.call("Мусор", func(k: int) -> Dictionary: return g._mat_item(g._lit_id(l), k), "bag")
	return out

# сила вещи — под врагов вокруг: вещь первого уровня в дальней земле почти не спасает
static func _for_land(g: Node, tier: int, f: Callable) -> Dictionary:
	var lv: int = maxi(g._craft_lvl(), g._near_lvl())
	if not g._lv_on() and g._gear().enabled and tier < g._gear().foe_level.size():
		lv = maxi(lv, g._gear().foe_level[tier])
	var was: int = g.floor_level
	g.floor_level = maxi(1, lv)
	g._up_made = true      # из пульта — готовой силы, а не сырой находкой
	var it: Dictionary = f.call()
	g._up_made = false
	g.floor_level = was
	return it

static func _gear(g: Node, add: Callable) -> void:
	for f: Callable in [g._make_arrows, g._make_bombs, g._make_rope, g._make_glow]:
		add.call("Снаряжение", f)
	add.call("Снаряжение", func(k: int) -> Dictionary: return {"slot": "torch", "name": "Факел", "icon": "torch", "count": k, "ov": {}}, "torch")
	add.call("Снаряжение", func(_k: int) -> Dictionary: return g._make_umbrella())
	add.call("Снаряжение", func(_k: int) -> Dictionary: return g._make_pet())
	for e: Array in g._wd_defs():
		if (e[1] as WonderDef).enabled:
			add.call("Чудеса", func(_k: int) -> Dictionary: return g._make_wonder(e[0]), "wonder")

## положить: сколько влезло. Одинаковые складываются в стопку, поэтому по одной
static func give(g: Node, e: Dictionary, n: int) -> int:
	var got := 0
	match String(e["to"]):
		"bag":
			var id := String(e["it"]["id"])
			g.lit_bag[id] = int(g.lit_bag.get(id, 0)) + n
			got = n
		"torch":
			g.torches += n
			got = n
		"wonder":
			g._wd_give(String(e["it"]["id"]))
			got = 1
		_:
			while got < n and g._add_to_inv((e["make"] as Callable).call(1)):
				got += 1
	g._recalc()
	g._hero_save()
	return got

static func many(e: Dictionary) -> bool:
	return (e["it"] as Dictionary).has("count")

static func title(g: Node, it: Dictionary) -> String:
	if String(it["slot"]) == "potion":   # у героя оно ещё может быть «мутным», здесь — что внутри и какого цвета
		var pc := int(it["pc"])
		return "%s (%s)" % [g.POTION_FX[g.potion_map[pc]][0], g.POTION_COLORS[pc][0]]
	return g._iname(it)

static func _have(g: Node, e: Dictionary) -> int:
	var it: Dictionary = e["it"]
	match String(e["to"]):
		"bag": return int(g.lit_bag.get(String(it["id"]), 0))
		"torch": return g.torches
		"wonder": return int(g._wd_has(String(it["id"])))
	var n := 0
	for x: Dictionary in g.inv:
		if not x.is_empty() and (g._stackable(x, it) or not many(e) and String(x["slot"]) == String(it["slot"]) and String(x.get("name", "")) == String(it["name"])):
			n += int(x.get("count", 1))
	return n

static func _fill(box: VBoxContainer, ui: Control) -> void:
	var g: Node = ui.g
	ui._wipe(box)
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for e: Dictionary in list(g):
		if title(g, e["it"]).to_lower().contains(_find) if _find != "" else _tab in [ALL, e["tab"]]:
			grid.add_child(_cell(e, ui))
	if grid.get_child_count() == 0:
		box.add_child(ui._note("Ничего не нашлось"))
	box.add_child(grid)
	if _find == "" and _tab == "Мусор":
		box.add_child(ui._note("Мусор ложится не в рюкзак, а в мешок для мусора: из него берут поделки у костра."))

static func _cell(e: Dictionary, ui: Control) -> Button:
	var g: Node = ui.g
	var it: Dictionary = e["it"]
	var nm := title(g, it)
	var b: Button = ui._button("", Callable())
	b.custom_minimum_size = CELL
	b.set_meta("title", nm)
	b.tooltip_text = nm if String(it["slot"]) == "torch" or e["to"] == "bag" else (nm + "\n" + g.POTION_FX[g.potion_map[int(it["pc"])]][1] if String(it["slot"]) == "potion" else g._item_desc(it))
	var ic := TextureRect.new()
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2((CELL.x - 56.0) * 0.5, 4)
	ic.size = Vector2(56, 56)
	IconVox.put(ic, IconVox.icon(["torch"], {}, g._tex("torch"), IconVox.redrawn(g._tex("torch"))) if e["to"] == "torch" else g._item_icon(it))
	b.add_child(ic)
	var l: Label = ui._label(nm, 12)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.max_lines_visible = 2
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_constant_override("line_spacing", -3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(3, 61)
	l.size = Vector2(CELL.x - 6.0, 40)
	b.add_child(l)
	var c: Label = ui._label("", 13)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c.position = Vector2(CELL.x - 46.0, 2)
	c.size = Vector2(40, 18)
	b.add_child(c)
	var count := func() -> void:
		var k := _have(g, e)
		c.text = str(k) if k > 0 else ""
	count.call()
	b.pressed.connect(func() -> void:
		var want := _n if many(e) else 1
		var got := give(g, e, want)
		count.call()
		var where: String = {"bag": "В мешке для мусора", "torch": "Факелы"}.get(e["to"], "В рюкзаке")
		if got == want:
			ui._status.text = "%s: %s%s" % [where, nm, " +%d" % got if want > 1 else ""]
		else:
			ui._status.text = "Рюкзак полон, не влезло: %s" % nm if got == 0 else "Рюкзак полон, влезло %d из %d: %s" % [got, want, nm])
	return b
