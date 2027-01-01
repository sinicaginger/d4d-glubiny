class_name LabGround
extends RefCounted
## Пульт → «Мир» → «Земля» → «★ Вид земли: песок, снег, луг»: всё, от чего зависит вид самой земли биома, и превью вблизи слева
## (ground_preview.gd). Поля песка и снега — config/ground.tres, цвет и дюны — файл биома. Новое поле: добавь в список ниже.

const PAGE := "★ Вид земли: песок, снег, луг"
const DUNES := ["dune_height", "dune_width", "dune_turn", "dune_sharp", "dune_curve", "dune_mix", "dune_small"]
const BIO := ["grass_color", "sandy", "snowy", "blades", "blade_height", "blade_color"] + DUNES
const MEADOW := ["dry_color", "dry_amount", "dry_size", "spots", "spots_size"]
# разделы страницы: [заголовок, поля песка, поля снега]
const PARTS := [
	["Волны от ветра", ["ripples", "ripple_size", "ripple_waves", "ripple_waves_size", "ripple_turn", "ripple_curve", "ripple_sharp", "ripple_patchy"],
		["snow_ripples", "snow_ripple_size", "snow_waves", "snow_waves_size", "snow_ripple_turn", "snow_ripple_curve", "snow_ripple_sharp", "snow_ripple_patchy"]],
	["Тени и цвет гребешков", ["ripple_dark", "sand_shade", "sand_top"], ["snow_ripple_dark", "snow_shade", "snow_top"]],
	["Пятна и зернистость", ["sand_spots", "sand_spots_size", "sand_grain", "sand_pic"], ["snow_spots", "snow_spots_size", "snow_grain", "snow_pic"]],
	["Блеск", ["glitter", "glitter_size", "sand_sheen", "sand_rim"], ["snow_glitter", "snow_glitter_size", "snow_sheen", "snow_rim"]],
]
const SNOW_DUNES := {"dune_height": "Высота сугробов, м (0 — нет). У воды и у гор они сходят на нет", "dune_width": "От гребня до гребня, м. Шире — положе",
	"dune_turn": "Куда ветер гонит сугробы, градусов: с этой стороны склон крутой", "dune_sharp": "Гребень: 0 — круглый сугроб, 1 — острая кромка", "dune_curve": "Гребни изгибаются: 0 — ровные валы, 1 — петляют",
	"dune_mix": "Сугробы разной высоты: 0 — все одинаковые", "dune_small": "Маленькие сугробы на склонах больших"}
const KINDS := {"sand": "Песок", "snow": "Снег", "grass": "Луг", "bare": "Голая земля"}

# поля, что живут на этой странице
static func has(path: String, nm: String) -> bool:
	if path == "res://config/ground.tres":
		return MEADOW.has(nm) or PARTS.any(func(p: Array) -> bool: return p[1].has(nm) or p[2].has(nm))
	return (path.begins_with("res://config/surface_biomes/") or nm.begins_with("biome/")) and BIO.has(nm.get_file())

static func kind(g: Node, b: SurfaceBiomeDef) -> String:
	return "sand" if g._sg_sandy(b) > 0.5 else "snow" if g._sg_snowy(b) > 0.5 else "grass" if g._sg_blades(b) > 0.005 or g._sg_green(b) > 0.4 else "bare"

# биом вместе с несохранёнными правками
static func bio(w: Control, it: Array) -> SurfaceBiomeDef:
	var b := (it[2] as SurfaceBiomeDef).duplicate() as SurfaceBiomeDef
	var pre := _pre(it)
	for nm: String in BIO + ["beach_color"]:
		b.set(nm, w.val(it[0], pre + nm))
	return b

static func _pre(it: Array) -> String:
	return "" if it[1] == "enabled" else "biome/"

# какой биом открыт: выбранный, тот, где герой, если там песок или снег, иначе первый песчаный
static func current(w: Control) -> Array:
	var g: Node = w.g
	var list: Array = w._biome_list()
	var here: SurfaceBiomeDef = g._surf_biome_at(g._cell_of(g.player.global_position)) if g.surface else null
	var sand: Array = []
	var mine: Array = []
	for it: Array in list:
		if it[0] == w._look_file:
			return it
		var k := kind(g, bio(w, it))
		if k == "sand" and (sand.is_empty() or sand[2] == g._wdef().beach_biome):   # пляж — только если других песков нет
			sand = it
		if it[2] == here and k in ["sand", "snow"]:
			mine = it
	return mine if not mine.is_empty() else sand if not sand.is_empty() else list[0]

static func fill(w: Control, rows: Control) -> void:
	var g: Node = w.g
	var ui: Control = w.ui
	w._head.hide()
	if not g.surface:
		rows.add_child(ui._note("Ты в пещере: превью появится, когда выйдешь на землю."))
	elif not g.sg_on:
		w._gfx_box("ground", "Гладкая земля и трава")
	var it := current(w)
	w._look_file = it[0]
	var path: String = it[0]
	var pre := _pre(it)
	var b := bio(w, it)
	var k := kind(g, b)
	w._look_kind = k
	var list: Array = w._biome_list().map(func(x: Array) -> Array: return [kind(g, bio(w, x)), x])
	var o: OptionButton = w._options()
	o.focus_mode = Control.FOCUS_NONE
	for kd: String in KINDS:
		for x: Array in list:
			if x[0] != kd:
				continue
			o.add_item("%s: %s%s" % [KINDS[kd], w._title(x[1][0]), "" if (w._maker.has_biome(x[1][0]) if x[1][1] == "enabled" else w.val(x[1][0], x[1][1])) else "   (нет в новых мирах)"])
			o.set_item_metadata(o.item_count - 1, x[1][0])
			if x[1][0] == path:
				o.selected = o.item_count - 1
	o.item_selected.connect(func(i: int) -> void:
		w._look_file = o.get_item_metadata(i)
		w.fill())
	rows.add_child(o)
	var add := func(p: String, nm: String, cap := "") -> void: rows.add_child(w._row(p, w._prop(p, nm), cap))
	add.call(path, pre + "grass_color", {"sand": "Цвет песка", "snow": "Цвет снега", "grass": "Цвет травы и земли под ней", "bare": "Цвет земли"}[k])
	rows.add_child(_kinds(w, path, pre, b))
	if k in ["sand", "snow"]:
		rows.add_child(ui._note("Волны, тени, пятна и блеск — общие для всего %s в игре. Цвет и %s — только у этого биома." % (["песка", "дюны"] if k == "sand" else ["снега", "сугробы"])))
		for p: Array in PARTS:
			rows.add_child(ui._label(p[0], 17))
			for nm: String in p[1 if k == "sand" else 2]:
				add.call("res://config/ground.tres", nm)
	else:
		rows.add_child(ui._label("Трава этого биома", 17))
		add.call(path, pre + "blades", "Сколько травинок: 0 — нет, 1 — полная густота, −1 — само, по цвету")
		add.call(path, pre + "blade_height", "Во сколько раз трава выше общей")
		add.call(path, pre + "blade_color", "Цвет травинок; прозрачность — насколько он заменяет цвет земли")
		rows.add_child(ui._label("Пятна на лугу, во всех биомах", 17))
		for nm: String in MEADOW:
			add.call("res://config/ground.tres", nm)
		rows.add_child(ui._button("Густота, ветер, цветы: общая трава →", func() -> void: w._open(w._find_page("res://config/ground.tres"), "")))
	rows.add_child(ui._label("Сугробы: сам рельеф" if k == "snow" else "Дюны: сам рельеф", 17))
	for nm: String in DUNES:
		add.call(path, pre + nm, SNOW_DUNES[nm] if k == "snow" else "")
	rows.add_child(ui._button("Песок у озёр: цвет, ширина, мокрый край →", func() -> void:
		w._shore_file = path
		w._open(w._find_page(LabShore.KEY), "")))
	rows.add_child(ui._button("Картинка земли: размер, поворот, сдвиг →", func() -> void:
		w._tex = "%s|%sground" % [path, pre]
		w._open(w._find_page("tex"), "")))

# что это за земля: песок, снег или обычная. Само — по цвету
static func _kinds(w: Control, path: String, pre: String, b: SurfaceBiomeDef) -> Control:
	var h := HBoxContainer.new()
	h.set_meta("field", path + "|" + pre + "sandy")
	h.add_child(w.ui._label("Что это за земля", 15))
	var o: OptionButton = w._options()
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for t in ["Сама, по цвету", "Песок", "Снег", "Обычная"]:
		o.add_item(t)
	o.selected = 1 if b.sandy > 0.5 else 2 if b.snowy > 0.5 else 0 if b.sandy < 0.0 and b.snowy < 0.0 else 3
	o.item_selected.connect(func(i: int) -> void:
		w._look_kind = ""         # выбрано словом: не возвращать, как было
		w.put(path, pre + "sandy", [-1.0, 1.0, 0.0, 0.0][i])
		w.put(path, pre + "snowy", [-1.0, 0.0, 1.0, 0.0][i])
		w.put(path, pre + "blades", [-1.0, 0.0, 0.0, -1.0][i])   # на песке и снегу травинки не растут
		w.fill.call_deferred())
	h.add_child(o)
	return h

# после каждой правки: показать её на превью
static func show(w: Control) -> void:
	var it := current(w)
	var b := bio(w, it)
	var pre := _pre(it)
	# песок покрасили так, что по цвету его уже не узнать, — он остаётся песком
	if w._look_kind in ["sand", "snow"] and kind(w.g, b) != w._look_kind and b.sandy < 0.0 and b.snowy < 0.0:
		w.put(it[0], pre + ("sandy" if w._look_kind == "sand" else "snowy"), 1.0)   # сначала это: put снова зовёт show
		w.put(it[0], pre + "blades", 0.0)
		return   # put уже показал
	w._look_view.show_bio(b, it[2])
