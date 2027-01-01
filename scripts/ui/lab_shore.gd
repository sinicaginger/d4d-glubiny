class_name LabShore
extends RefCounted
## Пульт → «Мир» → «Земля» → «★ Песок у озёр»: всё про песок у воды в одном месте, слева — пруд (shore_preview.gd).
## Поля по-прежнему лежат в трёх файлах: цвет биома — в его файле, общий цвет и ширина — в world.tres, остальное — в ground.tres.
## Новое поле берега: добавь в список ниже, больше нигде в пульте оно не появится (lab_world.gd → owner_of).

const PAGE := "★ Песок у озёр"
const KEY := "shore"
const W := "res://config/world.tres"
const GROUND := "res://config/ground.tres"
const PICS := "res://sprites/ground"
const WORLD := ["sand_color", "beach_height"]
# разделы: [заголовок, [[файл, поле, подпись], …]]
const PARTS := [
	["Полоса песка", [
		[W, "beach_height", "Ширина полосы: до какой высоты над водой лежит песок, м. На пологом берегу она шире, на крутом уже. 0 — песок почти только под водой"],
		[GROUND, "sand_edge_rough", "Граница с травой изгибается: 0 — ровно по высоте, больше — заливами и языками"],
		[GROUND, "sand_edge_size", "Длина этих изгибов вдоль берега, м: меньше — чаще"],
		[GROUND, "sand_edge_soft", "Переход в траву: 0 — чёткая граница, больше — песок сходит на нет плавно"]]],
	["Мокрый край", [
		[GROUND, "wet", "Насколько песок у самой воды темнее: 0 — сухой"],
		[GROUND, "wet_height", "До какой высоты над водой он мокрый, м"]]],
	["Рябь на берегу", [
		[GROUND, "ripple_shore", "Волны от ветра и блеск, как в пустыне: 0 — гладкий песок, 1 — в полную силу"]]],
]
const PIC := [
	[GROUND, "sand_own_color", "Чей цвет: 0 — выбранный вверху, 1 — цвет самой картинки"],
	[GROUND, "sand_tint", "Оттенок поверх всего, на всех берегах (белый — без изменений)"],
	[GROUND, "sand_size", "Размер: сколько метров занимает одна картинка"],
	[GROUND, "sand_stretch", "Вытянуть в высоту: 2 — вдвое выше, 0.5 — вдвое ниже"],
	[GROUND, "sand_turn", "Повернуть по часовой стрелке, градусов"],
	[GROUND, "sand_shift", "Сдвинуть вправо и на север, в долях картинки"],
]
const PIC_NAMES := {"sand": "Песок", "dirt": "Земля", "grass": "Трава", "rock": "Камень", "asphalt": "Асфальт", "dread": "Страшная ночь"}

# поля, что живут на этой странице
static func has(path: String, nm: String) -> bool:
	if path == W:
		return WORLD.has(nm)
	if path == GROUND:
		return nm == "sand_tex" or PIC.any(func(r: Array) -> bool: return r[1] == nm) \
			or PARTS.any(func(p: Array) -> bool: return (p[1] as Array).any(func(r: Array) -> bool: return r[0] == GROUND and r[1] == nm))
	return (path.begins_with("res://config/surface_biomes/") or nm.begins_with("biome/")) and nm.get_file() == "beach_color"

# чей берег открыт: выбранный, иначе того биома, где герой
static func current(w: Control) -> Array:
	var g: Node = w.g
	var list: Array = w._biome_list()
	var here: SurfaceBiomeDef = g._surf_biome_at(g._cell_of(g.player.global_position)) if g.surface else null
	var mine: Array = list[0]
	for it: Array in list:
		if it[0] == w._shore_file:
			return it
		if it[2] == here:
			mine = it
	return mine

static func fill(w: Control, rows: Control) -> void:
	var g: Node = w.g
	var ui: Control = w.ui
	w._head.hide()
	if not g.surface:
		rows.add_child(ui._note("Ты в пещере: превью появится, когда выйдешь на землю."))
	elif not g.sg_on:
		w._gfx_box("ground", "Гладкая земля и трава")
	var it := current(w)
	w._shore_file = it[0]
	var path: String = it[0]
	var nm := LabGround._pre(it) + "beach_color"
	var c: Color = w.val(path, nm)
	rows.add_child(ui._label("Цвет", 17))
	rows.add_child(_biomes(w, path))
	rows.add_child(ui._check("Свой цвет песка в этом биоме", c.a > 0.0, func(v: bool) -> void:
		w.put(path, nm, Color(w.val(W, "sand_color"), 1.0) if v else w._prop(path, nm)["def"])   # начинаем с того, что видно
		w.fill.call_deferred()))
	if c.a > 0.0:
		rows.add_child(w._row(path, w._prop(path, nm), "Цвет песка у воды в этом биоме"))
	var users: Array = w._biome_list().filter(func(x: Array) -> bool: return (w.val(x[0], LabGround._pre(x) + "beach_color") as Color).a <= 0.0).map(func(x: Array) -> String: return w._title(x[0]))
	rows.add_child(w._row(W, w._prop(W, "sand_color"), "Общий цвет, для биомов без своего: " + (", ".join(users) if not users.is_empty() else "сейчас таких нет")))
	rows.add_child(ui._note("Всё ниже — общее для всех берегов, и у озёр, и у океана."))
	for p: Array in PARTS:
		rows.add_child(ui._label(p[0], 17))
		for r: Array in p[1]:
			rows.add_child(w._row(r[0], w._prop(r[0], r[1]), r[2]))
	rows.add_child(ui._button("Сами волны и блеск песка → Вид земли", func() -> void: w._open(w._find_page("look"), "")))
	rows.add_child(ui._label("Картинка песка", 17))
	rows.add_child(ui._note("Ею же покрыта голая земля в биомах без травы и своей картинки."))
	rows.add_child(_pics(w))
	for r: Array in PIC:
		rows.add_child(w._row(r[0], w._prop(r[0], r[1]), r[2]))
	rows.add_child(ui._label("Рядом", 17))
	rows.add_child(ui._button("Вода: цвет, прозрачность, пена, прибой →", func() -> void: w._open(w._find_page("res://config/water.tres"), "")))
	rows.add_child(ui._button("Уровень воды: больше или меньше озёр → Земля", w._to_land.bind("water_level")))

static func _biomes(w: Control, path: String) -> Control:
	var o: OptionButton = w._options()
	o.focus_mode = Control.FOCUS_NONE
	for x: Array in w._biome_list():
		var on: bool = w._maker.has_biome(x[0]) if x[1] == "enabled" else w.val(x[0], x[1])
		o.add_item("Берег биома: %s%s" % [w._title(x[0]), "" if on else "   (нет в новых мирах)"])
		o.set_item_metadata(o.item_count - 1, x[0])
		if x[0] == path:
			o.selected = o.item_count - 1
	o.item_selected.connect(func(i: int) -> void:
		w._shore_file = o.get_item_metadata(i)
		w.fill())
	return o

# выбор картинки: всё, что лежит в sprites/ground. Свой PNG, положенный туда, появится в списке сам
static func _pics(w: Control) -> Control:
	var vb := VBoxContainer.new()
	vb.set_meta("field", GROUND + "|sand_tex")
	var now: Texture2D = w.val(GROUND, "sand_tex")
	if now != null:
		vb.add_child(w._thumb(now))
	var o: OptionButton = w._options()
	o.focus_mode = Control.FOCUS_NONE
	o.tooltip_text = "Свою картинку положи в папку sprites/ground: бесшовный PNG"
	var all: Array[String] = []
	for f: String in ResourceLoader.list_directory(PICS):
		if f.get_extension() == "png" and not f.get_basename().ends_with("_n"):   # _n — карты неровностей
			all.append(PICS + "/" + f)
	if now != null and not all.has(now.resource_path):
		all.push_front(now.resource_path)
	for p: String in all:
		var id := p.get_file().get_basename()
		o.add_item(PIC_NAMES.get(id, id) if p.get_base_dir() == PICS else p.trim_prefix("res://"))
		o.set_item_metadata(o.item_count - 1, p)
		if now != null and p == now.resource_path:
			o.selected = o.item_count - 1
	if now == null:
		o.selected = -1
	o.item_selected.connect(func(i: int) -> void:
		w.put(GROUND, "sand_tex", load(o.get_item_metadata(i)))
		w.fill.call_deferred())
	vb.add_child(o)
	return vb

# после каждой правки: показать её на пруду
static func show(w: Control) -> void:
	var it := current(w)
	w._shore_view.show_shore(LabGround.bio(w, it), it[2], w.val(W, "sand_color"), w.val(W, "beach_height"))
