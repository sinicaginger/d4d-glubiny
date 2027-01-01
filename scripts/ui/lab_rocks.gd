class_name LabRocks
extends RefCounted
## Пульт → «Мир» → «Земля» → «★ Камни»: весь камень игры на одной странице. Глыбы в склонах, порода каждого биома, камни на траве
## и форма каждого из них. Всё меняется сразу в мире, форму камня видно ещё и на превью (rock_view.gd). Новое поле: допиши в список ниже.

const PAGE := "★ Камни: в склонах и на траве"
const KEY := "rocks"
const GROUND := "res://config/ground.tres"
const CLIFFS := "res://config/cliffs/"
const DIR := "res://config/rocks/"
const BIOMES := "res://config/surface_biomes/"
const ANIME := "res://config/anime.tres"
const TABS := ["Склоны", "Порода", "Камни на траве", "Форма камня"]
# склоны: поле → подпись
const BLOCKS := {"rock_blocks_amount": "Сколько камня: меньше — больше травы между глыбами", "rock_blocks_size": "Размер глыб", "rock_blocks_out": "Насколько глыбы выступают из склона",
	"rock_blocks_drift": "Плавный переход: на сколько метров песок и снег наползают на глыбы (0 — ровный край)",
	"rock_blocks_grass": "Трава и мох сверху на глыбах (в песках — песок, в снегах — снег)", "rock_blocks_deep": "Глубина трещин и сколов на глыбах", "rock_blocks_pic": "Сколько видно рисунка породы: трещины, сколы, светлые рёбра (0 — чистый камень)",
	"rock_blocks_pic_size": "Крупность рисунка на глыбах", "rock_blocks_bare": "Голый камень вместо травы между глыбами: на склоне круче стольких градусов"}
const OLD := ["rock_angle", "rock_edge_soft", "rock_relief", "rock_detail"]
const CUBES := ["rock_voxels", "rock_voxel_size", "rock_voxel_pic", "rock_voxel_grass"]
const LIE := ["rocks", "rock_chance", "boulder_chance"]
# форма камня: раздел → поля
const PARTS := {
	"Размер": ["size", "height_ratio", "stretch", "lean", "sink", "root"],
	"Форма": ["style", "flat_top", "flat_bottom", "roughness", "noise_scale", "facet_sides", "facet_rings", "facet_jitter", "cuts", "cut_depth"],
	"Груда": ["pieces", "piece_spread", "piece_shrink"],
	"Шпили и слои": ["spikes", "spike_height", "spike_width", "layers", "layer_wobble", "layer_step"],
	"Цвет и мох": ["biome_colors", "stone", "stone2", "spots", "shade", "moss", "moss_color"],
	"Как лежит": ["space", "collision"],
	"Если камни из кубиков или реалистичные": ["voxel_mul", "moss_depth", "real_tex", "real_model"],
}
# что сначала включить, чтобы остальные поля раздела заработали
const NEED := {"Груда": "Разброс и размер остальных видны, когда камней в груде больше одного.", "Шпили и слои": "Высота и толщина шпиля видны, когда шпилей больше нуля, а волны и ступени — когда высота слоя больше нуля.",
	"Если камни из кубиков или реалистичные": "Гладкие рисованные камни эти поля не слушают."}
const ROUND := ["roughness", "noise_scale"]                                            # только у бугристого
const FACET := ["facet_sides", "facet_rings", "facet_jitter", "cuts", "cut_depth"]      # только у гранёного

static func has(path: String, nm: String) -> bool:
	if path == GROUND:
		return nm == "rock_blocks" or nm == "rock_look" or BLOCKS.has(nm) or OLD.has(nm) or CUBES.has(nm)
	if path == ANIME:
		return nm == "rocks"
	if path.begins_with(CLIFFS) or path.begins_with(DIR):
		return true
	return (path.begins_with(BIOMES) or nm.begins_with("biome/")) and (LIE.has(nm.get_file()) or nm.get_file() == "cliff_look")

# правка видна сразу, без сохранения
static func live(path: String, nm: String) -> bool:
	return has(path, nm) and path != ANIME and nm != "title"

static func _pre(it: Array) -> String:
	return "" if it[1] == "enabled" else "biome/"

# биом, с которым работаем: выбранный или тот, где стоит герой
static func biome(w: Control) -> Array:
	var g: Node = w.g
	var list: Array = w._biome_list()
	var here: SurfaceBiomeDef = g._surf_biome_at(g._cell_of(g.player.global_position)) if g.surface else null
	var mine: Array = list[0]
	for it: Array in list:
		if it[0] == w._rock_biome:
			return it
		if it[2] == here:
			mine = it
	return mine

static func rocks_of(w: Control, it: Array) -> Array:
	return (w.val(it[0], _pre(it) + "rocks") as Array).filter(func(r: Variant) -> bool: return r is RockDef)

# какой камень открыт: выбранный, иначе первый из лежащих в этом биоме
static func current(w: Control) -> String:
	var fs := Game._list_res(DIR.trim_suffix("/"))
	if fs.has(w._rock_file):
		return w._rock_file
	for r: RockDef in rocks_of(w, biome(w)):
		if fs.has(r.resource_path):
			return r.resource_path
	return fs[0] if not fs.is_empty() else ""

static func tab(w: Control) -> String:
	var t: String = w.ui.sub_open.get(KEY, TABS[0])
	return t if TABS.has(t) else TABS[0]

# превью вместо мира: только там, где крутят отдельный камень
static func views(w: Control) -> bool:
	return tab(w) == TABS[3] and current(w) != "" and not w._rock_world

static func open_tab(w: Control, t: String) -> void:
	w.ui.sub_open[KEY] = t
	w._open(w._find_page(KEY), "")

static func fill(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	w._head.hide()
	var cur := tab(w)
	w._sub = ui._strip(TABS, func(n: String) -> void:
		ui.sub_open[KEY] = n
		w.fill()
		ui._to_top(rows), func(n: String) -> bool: return _hot(w, n))
	ui._strip_mark(w._sub, cur)
	rows.add_child(w._sub)
	match cur:
		"Склоны": _slopes(w, rows)
		"Порода": _breed(w, rows)
		"Камни на траве": _lie(w, rows)
		_: _form(w, rows)

static func _hot(w: Control, t: String) -> bool:
	for path: String in w.pend:
		for nm: String in w.pend[path]:
			if has(path, nm) and where(path, nm) == t:
				return true
	return false

# на какой вкладке страницы живёт поле
static func where(path: String, nm: String) -> String:
	if path.begins_with(DIR):
		return TABS[3]
	if path.begins_with(CLIFFS) or nm.get_file() in ["cliff_look", "rock_look"]:
		return TABS[1]
	return TABS[0] if path == GROUND else TABS[2]

# ───── склоны ─────

static func _slopes(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	var g: Node = w.g
	if not g.surface:
		rows.add_child(ui._note("Ты в пещере: склоны видно снаружи."))
	elif not g.sg_on:
		w._gfx_box("ground", "Гладкая земля и трава")
	rows.add_child(w._row(GROUND, w._prop(GROUND, "rock_blocks"), "Камень в склонах объёмный, из глыб (без галочки — картинка на ровном склоне)"))
	var go: Button = ui._button("Встать перед ближайшим обрывом", func() -> void: w._msg.text = g._sr_trial())
	go.tooltip_text = "Обрыв окажется слева, в окне игры: крути ползунки и смотри на него"
	rows.add_child(go)
	rows.add_child(ui._note("Рядом с героем камень меняется сразу, дальние горы — когда закроешь пульт."))
	for nm: String in BLOCKS:
		rows.add_child(w._row(GROUND, w._prop(GROUND, nm), BLOCKS[nm]))
	rows.add_child(ui._button("Цвет и форма глыб у каждой породы →", open_tab.bind(w, TABS[1])))
	rows.add_child(ui._label("Ровные стены: если глыбы выключены", 17))
	for nm: String in OLD:
		rows.add_child(w._row(GROUND, w._prop(GROUND, nm)))
	rows.add_child(ui._label("Скалы из кубиков", 17))
	for nm: String in CUBES:
		rows.add_child(w._row(GROUND, w._prop(GROUND, nm)))

# ───── порода ─────

static func _breed(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	var it := biome(w)
	var fs := Game._list_res(CLIFFS.trim_suffix("/"))
	if not fs.has(w._cliff_file):
		var l: Resource = w.val(it[0], _pre(it) + "cliff_look")
		l = l if l != null else w.val(GROUND, "rock_look")
		w._cliff_file = l.resource_path if l != null else fs[0]
	var path: String = w._cliff_file
	rows.add_child(_choose(w, fs, path, func(f: String) -> void:
		w._cliff_file = f
		w.fill()))
	var lies: Array = []
	for b: Array in w._biome_list():
		var v: Resource = w.val(b[0], _pre(b) + "cliff_look")
		v = v if v != null else w.val(GROUND, "rock_look")
		if v != null and v.resource_path == path:
			lies.append(w._title(b[0]))
	rows.add_child(ui._note("Из неё склоны: " + ", ".join(lies) if not lies.is_empty() else "Сейчас её нет ни в одном биоме. Выбрать можно внизу страницы."))
	if w.g.surface:
		var here := _here(w)
		if not lies.has(here):
			rows.add_child(ui._note("Ты стоишь в биоме «%s», там другая порода: здесь её правок не видно." % here))
		var go: Button = ui._button("Встать перед обрывом из этой породы", func() -> void: w._msg.text = w.g._sr_trial(_bios(w, func(b: SurfaceBiomeDef) -> bool:
			var v: Resource = b.cliff_look if b.cliff_look != null else w.g.sg_def.rock_look
			return v != null and v.resource_path == path)))
		rows.add_child(go)
	rows.add_child(ui._label("Глыбы этой породы", 17))
	var add := func(nm: String, cap := "") -> void: rows.add_child(w._row(path, w._prop(path, nm), cap))
	add.call("title", "Название")
	add.call("block_wide", "Ширина глыб: больше — пласты и плиты, меньше — столбы")
	add.call("block_tall", "Высота глыб: больше — столбы, меньше — уступы")
	add.call("rock_tint", "Оттенок камня (белый — как на картинке)")
	add.call("rock_own_color", "Чей цвет: 0 — биома, 1 — картинки камня")
	var done := ["title", "block_wide", "block_tall", "rock_tint", "rock_own_color"]
	var grp := ""
	for p: Dictionary in w._all(path):
		if done.has(p["name"]):
			continue
		if p["group"] != grp:
			grp = p["group"]
			rows.add_child(ui._label({"Картинки": "Картинка: и на глыбах, и на ровных стенах", "Рельеф": "Только ровные стены: рельеф. Глыбы его не слушают", "Налёт сверху": "Только ровные стены: мох и снег. Мох на глыбах — на вкладке «Склоны»"}.get(grp, grp), 17))
		rows.add_child(w._row(path, p))
	rows.add_child(ui._label("Какая порода в каком биоме", 17))
	rows.add_child(w._row(GROUND, w._prop(GROUND, "rock_look"), "Общая: там, где своей нет"))
	for b: Array in w._biome_list():
		rows.add_child(w._row(b[0], w._prop(b[0], _pre(b) + "cliff_look"), w._title(b[0])))

# биом, где стоит герой
static func _here(w: Control) -> String:
	return (w.g._surf_biome_at(w.g._cell_of(w.g.player.global_position)) as SurfaceBiomeDef).title

# номера биомов этого мира, которые подходят
static func _bios(w: Control, fits: Callable) -> Array:
	var all: Array = w.g._surf_biomes()
	return range(all.size()).filter(func(i: int) -> bool: return fits.call(all[i]))

static func _choose(w: Control, fs: Array, path: String, go: Callable, where_lies := {}) -> Control:
	var ui: Control = w.ui
	var h := HBoxContainer.new()
	var o: OptionButton = w._options()
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.fit_to_longest_item = false
	o.clip_text = true
	for f: String in fs:
		o.add_item(w._title(f) + String(where_lies.get(f, "")) + ("  •" if w.pend.has(f) else ""))
		o.set_item_metadata(o.item_count - 1, f)
		if f == path:
			o.selected = o.item_count - 1
	o.item_selected.connect(func(i: int) -> void: go.call_deferred(o.get_item_metadata(i)))
	var at := fs.find(path)
	h.add_child(ui._button("◀", func() -> void: go.call_deferred(fs[posmod(at - 1, fs.size())])))
	h.add_child(o)
	h.add_child(ui._button("▶", func() -> void: go.call_deferred(fs[(at + 1) % fs.size()])))
	return h

# ───── камни на траве ─────

static func _lie(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	rows.add_child(w._row(ANIME, w._prop(ANIME, "rocks"), "Камни гладкие, с рисованными гранями (без галочки — из кубиков)"))
	rows.add_child(ui._label("Какие камни лежат в биоме", 17))
	var it := biome(w)
	var all: Array = w._biome_list()
	rows.add_child(_choose(w, all.map(func(b: Array) -> String: return b[0]), it[0], func(f: String) -> void:
		w._rock_biome = f
		w.fill()))
	if it[1] == "enabled" and not w._maker.has_biome(it[0]):
		rows.add_child(ui._note("Этого биома в новых мирах нет."))
	if w.g.surface:
		var n: int = w.g._surf_biomes().find(it[2])
		if n < 0:
			rows.add_child(ui._note("В этом мире такого биома нет, правки будут видны в новом мире или на прогулке."))
		else:
			if _here(w) != (it[2] as SurfaceBiomeDef).title:
				rows.add_child(ui._note("Ты стоишь в биоме «%s», а это настройки другого: рядом с тобой ничего не изменится." % _here(w)))
			rows.add_child(ui._button("Встать перед камнем этого биома", func() -> void: w._msg.text = w.g._stone_trial("", n)))
	var pre := _pre(it)
	rows.add_child(w._row(it[0], w._prop(it[0], pre + "rocks"), "Какие: один и тот же дважды — попадается чаще"))
	rows.add_child(w._row(it[0], w._prop(it[0], pre + "rock_chance"), "Сколько их: доля мест, где лежит камень. 0.01 — примерно 25 на поле 100 на 100 метров"))
	rows.add_child(w._row(it[0], w._prop(it[0], pre + "boulder_chance"), "Простые валуны цвета скал, так же по доле мест"))
	if ResourceLoader.exists(w.g.ROCK_PLAIN):
		rows.add_child(ui._button("Форма, размер и мох простых валунов →", func() -> void:
			w._rock_file = w.g.ROCK_PLAIN
			open_tab(w, TABS[3])))
	for r: RockDef in rocks_of(w, it):
		rows.add_child(ui._button("Форма, размер и мох: «%s» →" % w._title(r.resource_path), func() -> void:
			w._rock_file = r.resource_path
			open_tab(w, TABS[3])))
	rows.add_child(ui._note("Камни вокруг разложатся заново через несколько секунд после того, как отпустишь ползунок (чем больше мир, тем дольше)." if w.g.surface else "Ты в пещере: камни разложатся, когда выйдешь."))

# ───── форма одного камня ─────

# в каких биомах лежит этот камень
static func _lies(w: Control, path: String) -> Array:
	var out: Array = []
	for b: Array in w._biome_list():
		if rocks_of(w, b).any(func(r: RockDef) -> bool: return r.resource_path == path) or path == w.g.ROCK_PLAIN and float(w.val(b[0], _pre(b) + "boulder_chance")) > 0.0:
			out.append(w._title(b[0]))
	return out

static func _form(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	var g: Node = w.g
	if not g.surface:
		rows.add_child(ui._note("Ты в пещере: превью появится, когда выйдешь на землю."))
	elif not g.sg_on:
		w._gfx_box("ground", "Гладкая земля и трава")
	var fs := Game._list_res(DIR.trim_suffix("/"))
	var path := current(w)
	w._rock_file = path
	if path == "":
		return
	# у каждого камня сразу видно, где он лежит: правка камня, которого рядом нет, вокруг ничего не меняет
	var spots := {}
	for f: String in fs:
		var at := _lies(w, f)
		spots[f] = " — " + (", ".join(at) if not at.is_empty() else "нигде не лежит")
	rows.add_child(_choose(w, fs, path, func(f: String) -> void:
		w._rock_file = f
		w.fill(), spots))
	var lies := _lies(w, path)
	rows.add_child(ui._note("Лежит: " + ", ".join(lies) if not lies.is_empty() else "Пока нигде не лежит: добавь его биому на вкладке «Камни на траве»." if path != g.ROCK_PLAIN else "Пока нигде не лежат: прибавь простых валунов на вкладке «Камни на траве»."))
	if g.surface and not lies.is_empty() and not lies.has(_here(w)):
		var near: Array = []
		for r: RockDef in (g._surf_biome_at(g._cell_of(g.player.global_position)) as SurfaceBiomeDef).rocks:
			if r != null and not near.has(w._title(r.resource_path)):
				near.append(w._title(r.resource_path))
		rows.add_child(ui._note("Рядом с тобой этого камня нет: ты в биоме «%s». %s" % [_here(w), "Там лежат: " + ", ".join(near) + "." if not near.is_empty() else "Там камней пока нет, добавь их на вкладке «Камни на траве»."]))
	if g.surface:
		var eye := HBoxContainer.new()
		rows.add_child(eye)
		if g.sg_on:
			eye.add_child(ui._button("Показать на превью" if w._rock_world else "Показать в мире", func() -> void:
				w._rock_world = not w._rock_world
				w.fill()
				w.count()))
		eye.add_child(ui._button("Встать перед таким камнем", func() -> void:
			w._rock_world = true
			var said: String = g._stone_trial(path)
			w.fill()
			w._msg.text = said))
		rows.add_child(ui._note("В мире все такие камни меняются сразу, как отпустишь ползунок. После размера и посадки они ещё и перекладываются, это несколько секунд."))
	var h := HBoxContainer.new()
	h.set_meta("field", path + "|title")
	rows.add_child(h)
	var e := LineEdit.new()
	e.text = String(w.val(path, "title"))
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.text_changed.connect(func(t: String) -> void: w.put(path, "title", t))
	h.add_child(e)
	var b: Button = ui._button("Сохранить как новый", func() -> void: _new(w, path, e.text))
	b.tooltip_text = "Появится ещё один камень с этим названием, а прежний останется каким был.\nЧтобы изменить сам прежний, нажми «Сохранить» внизу"
	h.add_child(b)
	w._rock_style = int(w.val(path, "style"))
	for part: String in PARTS:
		rows.add_child(ui._label(part, 17))
		if NEED.has(part):
			rows.add_child(ui._note(NEED[part]))
		for nm: String in PARTS[part]:
			if (FACET if w._rock_style == 0 else ROUND).has(nm):
				continue
			rows.add_child(w._row(path, w._prop(path, nm)))

static func values(w: Control, path: String) -> Dictionary:
	var v := {}
	for p: Dictionary in w.props(path):
		v[p["name"]] = w.val(path, p["name"])
	return v

# после каждой правки: показать камень на превью
static func show(w: Control) -> void:
	var path := current(w)
	if path == "":
		return
	if int(w.val(path, "style")) != w._rock_style:      # у бугристого и гранёного строки разные
		w._rock_style = int(w.val(path, "style"))
		w.fill.call_deferred()
	var it := biome(w)
	if w._rock_biome == "":      # на земле того биома, где он лежит
		for b: Array in w._biome_list():
			if rocks_of(w, b).any(func(r: RockDef) -> bool: return r.resource_path == path):
				it = b
				break
	w._rock_view.show_rock(values(w, path), path)
	w._rock_view.show_bio(LabGround.bio(w, it), it[2])

static func _new(w: Control, from: String, named: String) -> void:
	named = named.strip_edges()
	var fs := Game._list_res(DIR.trim_suffix("/"))
	if named == "" or fs.any(func(p: String) -> bool: return String(w._file_val(p, "title")) == named):
		w._msg.text = "Сначала напиши новое название: камень «%s» уже есть." % named if named != "" else "Сначала напиши название."
		return
	var v := values(w, from)
	v["title"] = named
	var num := 20
	for p: String in fs:
		num = maxi(num, int(p.get_file().get_slice("_", 0)))
	var to := "%s%02d_mine.tres" % [DIR, num + 1]
	var clean := RockDef.new()
	var text := "[gd_resource type=\"Resource\" script_class=\"RockDef\" format=3]\n\n[ext_resource type=\"Script\" path=\"res://scripts/config/rock_def.gd\" id=\"1\"]\n\n[resource]\nscript = ExtResource(\"1\")\n"
	for nm: String in v:
		if v[nm] != null:
			text = w.patch(text, clean, nm, v[nm])
	if text == "" or not w._store(to, text):
		w._msg.text = "Не получилось создать файл."
		return
	for nm: String in (w.pend.get(from, {}) as Dictionary):      # правки ушли в новый, прежний каким был
		w._show_now(from, nm, w._file_val(from, nm))
	w.pend.erase(from)
	w._undo_push({to: null})
	w._rock_file = to
	await w._apply([to])
	w.fill()
	w._msg.text = "Готово: «%s». Где ему лежать, выбери на вкладке «Камни на траве»." % named
