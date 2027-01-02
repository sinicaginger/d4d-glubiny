class_name WorldMaker
extends VBoxContainer
# Земля мира: страница пульта (P → «Мир» → «Земля»), а слева от пульта, поверх игры, объёмное превью (world_preview.gd).
# Повернул ползунок — превью пересчиталось, ничего строить не нужно. «Записать» кладёт настройки в config/world.tres и файлы биомов (store):
# это и есть настройки самой игры, по ним создаётся мир у любого игрока («Новый мир» в меню, scripts/ui/new_world_panel.gd).
# Уже созданные миры помнят свою землю и от записи не меняются: для них «Перестроить этот мир».
# Кнопки записи, пробы и постройки — общие на весь «Мир», внизу пульта (lab_world.gd).

signal changed                   ## что-то повернули: пульту пора пересчитать несохранённое

const W := "res://config/world.tres"
const SIZES := [[192, "Маленький, 384 м"], [256, "Средний, 512 м"], [320, "Большой, 640 м"], [512, "Очень большой, 1 км"], [768, "Огромный, 1,5 км"], [1024, "Гигантский, 2 км"]]
# [заголовок] или [поле WorldDef, подпись, галочки, без которых это не действует]: «!x» — когда x снята, «x|y» — хватит одной,
# несколько через запятую — нужны все. Поля с «·» — свои, см. defaults и store.
# Сначала основа (поляны), дальше то, что ложится поверх: у каждого слоя своя галочка, снята — слоя нет совсем.
# Этих полей нет больше нигде: на других страницах пульта вместо них кнопка сюда (см. owned)
const ROWS := [
	["Основа: поляны"],
	["land_height", "Плавные перепады земли, м (0 — ровная как стол)"], ["land_freq", "Как часто они (меньше — шире)"],
	["glades", "Просторных полян без деревьев и озёр, на 2 км"], ["glade_size", "Радиус такой поляны, м", "glades"], ["glade_roll", "Поляны волнистые, м", "glades"], ["glade_soft", "Плавный край поляны (больше — положе спуск с холмов)", "glades"], ["glade_trees", "Деревья на полянах", "glades"],
	["·field", "Начало на большом поле"], ["start_field_size", "Радиус этого поля, м", "·field"],
	["detail_height", "Мелкие бугорки, м (на превью не видны)"], ["detail_freq", "Частота бугорков (на превью не видны)", "detail_height"], ["max_step", "Перепад между соседними клетками, до м"],
	["Основа: биомы"],
	["start_biome", "С какого биома начинается мир"], ["·biomes", "Какие есть в мире"], ["·far", "Пустыня и снега далеко от начала"], ["climate_freq", "Пятна биомов (меньше — крупнее)", "!basins"],
	["Основа: вода и край мира"],
	["water_level", "Уровень воды, м (выше — больше озёр)"], ["ocean", "Пляж и океан по краям"], ["beach_width", "Ширина пляжа, м", "ocean"], ["ocean_width", "Вода до стены мира, м", "ocean"],
	["Поверх: холмы"],
	["hills_on", "Холмы"], ["biome_hills", "Во сколько раз выше, чем задано у биома", "hills_on"], ["height_freq", "Частота (меньше — шире)", "hills_on"], ["home_hills", "Гряда вокруг деревни, м", "hills_on,!basins"],
	["Поверх: крупные пологие холмы"],
	["big_hills_on", "Крупные пологие холмы"], ["big_hills", "Высота, м", "big_hills_on"], ["big_hills_size", "Размер, м", "big_hills_on"], ["hill_soft", "Сгладить их склоны, м (0 — у озёр бывают обрывы)", "big_hills_on|hills_on"],
	["Поверх: скалы"],
	["cliffs", "Скалы: склоны становятся обрывами (на ровной поляне их почти нет)"], ["cliff_amount", "Сколько", "cliffs"], ["cliff_height", "Высота уступа, м", "cliffs|mountains"], ["cliff_freq", "Частота (меньше — крупнее)", "cliffs"],
	["Поверх: горы"],
	["mountains", "Горы"], ["mountain_amount", "Сколько", "mountains"], ["mountain_height", "Высота, м", "mountains"], ["mountain_ledge", "Высота уступов, во сколько раз больше скал", "mountains"],
	["mountain_solid", "Сплошные хребты (больше — меньше проходов)", "mountains"], ["mountain_freq", "Частота (меньше — крупнее массивы)", "mountains"],
	["Где скал и гор нет"],
	["cliff_free_radius", "У деревни, клеток по 2 м", "cliffs|mountains"], ["open_land", "Доля земли без них", "cliffs|mountains"], ["open_land_freq", "Размер таких мест (меньше — крупнее)", "cliffs|mountains"],
	["rock_passes", "Ширина проходов сквозь них, клеток", "cliffs|mountains"], ["rock_passes_every", "Проходы через столько клеток", "cliffs|mountains"],
	["Поверх: отдельные высокие вершины"],
	["peaks_on", "Высокие вершины"], ["peaks", "Сколько, на 2 км", "peaks_on"], ["peak_height", "Высота, м", "peaks_on"], ["peak_size", "Радиус подножия, м", "peaks_on"],
	["peak_ledge", "Высота уступа, м", "peaks_on"], ["peak_home", "Не ближе к деревне, м", "peaks_on"], ["peak_snow", "Снег с высоты, м (0 — нет)", "peaks_on"],
	["Поверх: возвышенности между биомами"],
	["basins", "Мир поделен на места, между ними возвышенности"],
	["basin_size", "Размер места, м", "basins"], ["basin_ridge", "Высота возвышенностей, м", "basins"],
	["basin_wide", "Ширина склона, м (меньше — круче)", "basins"], ["basin_vary", "Вершины и перевалы (0 — ровный вал)", "basins"],
	["round_tops", "Скруглить вершины, м (0 — бывают острые конусы)", "basins"],
	["basin_rocks", "Сколько на них скал", "basins,cliffs"], ["basin_levels", "Места на разной высоте, м", "basins"],
	["Поверх: большие земли и плато"],
	["big_lands", "Каждый биом — одна большая земля (снято — биомы кусочками, у каждого места свой)", "basins"],
	["land_inner", "Холмы внутри земли, доля высоты гряд между землями", "basins,big_lands"],
	["plateaus", "Высокие плато: подняться можно только по верёвке", "basins,big_lands"],
	["plateau_biomes", "Какие биомы лежат наверху", "basins,big_lands,plateaus"],
	["plateau_height", "Насколько плато выше земли вокруг, м", "basins,big_lands,plateaus"],
	["plateau_shelf", "Сколько стены с широкими площадками на полпути (остальное отвесно)", "basins,big_lands,plateaus"],
	["Поверх: кратер у начала"],
	["start_crater", "Начало на дне огромного кратера"],
	["Дороги (на превью не видны)"],
	["roads", "Грунтовки и тропы между местами"], ["road_bank", "Откос у дорог: сколько метров в сторону на метр перепада (0 — обрыв у кромки)", "roads"], ["wild_land", "Дикая земля: без дорог для машин, только пешие тропы"], ["mountain_roads", "Дороги, вырубленные в горах: на сколько вершин", "!wild_land,mountains"],
]
# в превью не видны — пересчитывать его незачем
const BLIND := ["mountain_roads", "wild_land", "roads", "road_bank", "detail_height", "detail_freq"]
# всё, что ложится поверх полян, и как это назвать
const TOPS := {"hills_on": "холмы", "big_hills_on": "крупные пологие холмы", "cliffs": "скалы", "mountains": "горы", "peaks_on": "высокие вершины", "basins": "возвышенности между биомами", "plateaus": "плато", "start_crater": "кратер у начала"}

var v := {}                      # поле → значение
var _def := {}                   # то же из файлов
var _hint := {}                  # поле → описание из WorldDef
var _seed := 0                   # сид мира на превью: сначала — того, где ты сейчас
var _size: OptionButton
var _sets: HFlowContainer
var _rows: VBoxContainer
var _pane: Control               # всё, что слева от пульта
var _other: Button
var _pv: WorldPreview
var _tell: Label
var _legend: HFlowContainer
var _up: Button
var _gen: Node
var _thread: Thread
var _shows := ""                 # что сейчас на превью
var _wait := -1.0                # через сколько секунд пересчитать (−1 — не нужно)
var _live: Array = []            # [строка, поле-галочка]: что приглушить

static func defaults() -> Dictionary:
	var wd := load(W) as WorldDef
	var d := {"size": wd.size_cells, "·far": wd.biomes_far, "·field": wd.start_field > 0.0, "·biomes": Array(Game.biomes_marked()), "·files": {}}
	for r: Array in ROWS:
		if r.size() > 1 and not String(r[0]).begins_with("·"):
			d[r[0]] = wd.get(r[0])
	d["plateau_biomes"] = Array(wd.plateau_biomes)
	return d

## поля world.tres, которые крутят здесь: в пульте их нет
static func owned() -> Array:
	var out: Array = ["size_cells", "world_seed", "start_field", "biomes_far"]
	for r: Array in ROWS:
		if r.size() > 1 and not String(r[0]).begins_with("·"):
			out.append(r[0])
	return out

## записать выбранное в файлы. Возвращает прежние тексты {путь: текст} — для «Отменить последнюю запись»
static func store(d: Dictionary) -> Dictionary:
	var wd := load(W) as WorldDef
	var lab := load("res://scripts/ui/lab_world.gd") as GDScript   # правка одного поля в тексте файла — там
	var to := {W: {"size_cells": int(d["size"]), "biomes_far": bool(d["·far"]), "start_field": (wd.start_field if wd.start_field > 0.0 else 1.0) if d["·field"] else 0.0}}
	for k: String in d:
		if not k.begins_with("·") and k != "size":
			to[W][k] = PackedStringArray(d[k]) if k == "plateau_biomes" else d[k]
	for p: String in Game._list_res("res://config/surface_biomes"):
		var b := load(p) as SurfaceBiomeDef
		if b != null:
			to[p] = {"enabled": (d["·biomes"] as Array).has(b.id)}
	for p: String in d["·files"]:       # готовая земля меняет и вид биомов: файл → {поле: значение}
		if FileAccess.file_exists(p):
			to[p] = (to.get(p, {}) as Dictionary).merged(d["·files"][p])
	Game.freeze_worlds()
	var before := {}
	for p: String in to:
		var r := load(p)
		var text := FileAccess.get_file_as_string(p)
		var t := text
		for k: String in to[p]:
			if not lab._same(r.get(k), to[p][k]):
				t = lab.patch(t, r, k, to[p][k])
		if t == text:
			continue
		var f := FileAccess.open(p, FileAccess.WRITE) if t != "" and OS.has_feature("editor") else null
		if f == null:
			continue
		f.store_string(t)
		f.close()
		FileWatch.forget()
		before[p] = text
		Game.reread(p)
	return before

## настройки → opts для Game.new_world
static func opts_of(d: Dictionary, sd: int) -> Dictionary:
	var land := Game._start_land()
	for k: String in land:
		if d.has(k):
			land[k] = d[k]
	land["biomes_on"] = PackedStringArray(d["·biomes"])
	land["plateau_biomes"] = PackedStringArray(d["plateau_biomes"])
	if not d["cliffs"]:
		land["basin_rocks"] = 0.0   # скалы сняты — их нет и на возвышенностях
	return {"seed": sd, "size": int(d["size"]), "mountains": bool(d["mountains"]), "cliffs": bool(d["cliffs"]),
		"field": float(d["start_field_size"]) if d["·field"] else 0.0, "crater": bool(d["start_crater"]), "biome_start": Game._biome_start(bool(d["·far"])), "land": land}

func _ready() -> void:
	for p: Dictionary in (load(W) as WorldDef).get_property_list():
		_hint[p["name"]] = p
	_def = defaults()
	v = _def.duplicate(true)
	_seed = int((Game.sv.get("world", {}) as Dictionary).get("seed", randi() % 999999 + 1))
	add_theme_constant_override("separation", 6)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left()
	_right()
	visibility_changed.connect(_shown)
	_shown()

func _left() -> void:
	# листается всё, вместе с кнопками сверху: на экране ноутбука каждая неподвижная строка отнимает место у настроек
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_right", 12)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(pad)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	pad.add_child(box)
	var why := _label("Это правила, по которым создаются все новые миры, у тебя и у игроков. На превью — один из таких миров.", 14)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.modulate.a = 0.7
	box.add_child(why)
	var b := HBoxContainer.new()
	box.add_child(b)
	for it: Array in [["Только поляны", _bare, "Снять всё, что «поверх»: холмы, скалы, горы, вершины. Числа не забудутся"], ["Перемешать", _shake, "Случайные числа у того, что включено. Галочки не трогает"], ["Как сохранено", reset, "Вернуть то, что в файлах игры"]]:
		var x := _button(it[0], it[1])
		x.tooltip_text = it[2]
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_child(x)
	_sets = HFlowContainer.new()
	box.add_child(_sets)
	_fill_sets()
	_size = OptionButton.new()
	_size.focus_mode = Control.FOCUS_NONE
	for s: Array in SIZES:
		_size.add_item(s[1], s[0])
	_size.item_selected.connect(func(_i: int) -> void: _put("size", _size.get_selected_id()))
	_size.set_meta("field", W + "|size_cells")
	box.add_child(_line("Размер новых миров", _size))
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 5)
	box.add_child(_rows)

# превью: слева от пульта, во всю высоту. top_level — чтобы колонка его не раскладывала; прячется вместе со страницей
func _right() -> void:
	_pane = Control.new()
	_pane.top_level = true
	_pane.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_pane)
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.11, 0.16)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pane.add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 12)
	_pane.add_child(m)
	var vb := VBoxContainer.new()
	m.add_child(vb)
	var top := HBoxContainer.new()
	vb.add_child(top)
	_other = _button("Другой такой мир", func() -> void:
		_seed = randi() % 999999 + 1
		_touch(0.0))
	_other.tooltip_text = "Правила те же, а мир другой: так видно, что они дают каждый раз"
	top.add_child(_other)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	_up = _button("", func() -> void: _pv.stand(not _pv.standing()))
	top.add_child(_up)
	_tell = _label("", 14)
	_tell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_tell)
	_pv = WorldPreview.new()
	_pv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pv.stood.connect(func(_on: bool) -> void: _say())
	vb.add_child(_pv)
	_legend = HFlowContainer.new()
	_legend.add_theme_constant_override("h_separation", 16)
	vb.add_child(_legend)
	get_viewport().size_changed.connect(_place)

func _place() -> void:
	var room := (get_parent().get("ui") as Control)   # пульт: превью занимает всё слева от него
	_pane.global_position = Vector2.ZERO
	_pane.size = Vector2(room.global_position.x, get_viewport_rect().size.y)

var _was3d := false
func _shown() -> void:
	var on := is_visible_in_tree()
	if on != _was3d:
		_was3d = on
		get_tree().root.disable_3d = on      # игра под превью не рисуется, всё достаётся ему
	if not on:
		return
	_place.call_deferred()
	sync()

## взять из файлов то, что здесь не трогали
func sync() -> void:
	var nw := defaults()                     # файлы могли поменять в другом месте: своё несохранённое остаётся
	for k: String in nw:
		if v[k] == _def[k]:
			v[k] = nw[k]
	_def = nw
	_fill()
	_touch(0.0)

## сколько здесь изменено и не записано
func edits() -> int:
	return v.keys().filter(func(k: String) -> bool: return v[k] != _def[k]).size()

## будет ли биом в новых мирах
func has_biome(path: String) -> bool:
	var b := load(path) as SurfaceBiomeDef
	if b == start_biome() and (v["basins"] or v["start_biome"] != ""):
		return true              # на нём мир начинается, галочка тут не спрашивается
	return (v["·biomes"] as Array).has(b.id) and (b.id != "beach" or v["ocean"])

## что изменено: поле → значение
func edited() -> Dictionary:
	var out := {}
	for k: String in v:
		if v[k] != _def[k]:
			out[k] = v[k]
	return out

## записать в файлы игры; вернуть прежние тексты
func flush() -> Dictionary:
	var before := store(v)
	_def = defaults()
	v = _def.duplicate(true)
	if is_visible_in_tree():
		_fill()
	return before

func reset() -> void:
	v = _def.duplicate(true)
	_fill()
	_touch(0.0)
	changed.emit()

## мир с превью: opts для Game.new_world
func opts() -> Dictionary:
	return opts_of(v, _seed)

## сид: число — как есть; слово — его хеш (как в Minecraft); пусто — случайный
static func seed_of(t: String) -> int:
	t = t.strip_edges()
	if t == "":
		return randi() % 999999 + 1
	if t.is_valid_int():
		return absi(t.to_int()) % 2147483647 if t.to_int() != 0 else 1
	return absi(hash(t)) % 2147483647 + 1

func _fill() -> void:
	for c in _rows.get_children():
		c.free()
	_live.clear()
	for i in SIZES.size():
		if absi(int(SIZES[i][0]) - int(v["size"])) < absi(_size.get_selected_id() - int(v["size"])):
			_size.select(i)
	for r: Array in ROWS:
		if r.size() == 1:
			var l := _label(r[0], 18)
			l.modulate = Color(1.0, 0.86, 0.6)
			_rows.add_child(l)
			continue
		var row := _row(r[0], r[1])
		row.set_meta("field", W + "|" + String(r[0]))
		_rows.add_child(row)
		if r.size() > 2:
			_live.append([row, r[2]])
	_dim()

func _row(k: String, t: String) -> Control:
	if k == "·biomes":
		return _biomes()
	if k == "start_biome":
		return _start(t)
	if k == "plateau_biomes":
		return _high(t)
	if v[k] is bool:
		var c := CheckBox.new()
		c.text = t
		c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.focus_mode = Control.FOCUS_NONE
		c.button_pressed = v[k]
		c.toggled.connect(func(on: bool) -> void: _put(k, on))
		return c
	var hs := String(_hint[k]["hint_string"]).split(",")
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	var cap := _label(t, 14)
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(cap)
	var h := HBoxContainer.new()
	vb.add_child(h)
	var s := HSlider.new()
	var b := SpinBox.new()
	for x: Range in [s, b]:
		x.min_value = float(hs[0])
		x.max_value = float(hs[1])
		x.step = float(hs[2]) if hs.size() > 2 else 1.0
		x.value = v[k]
		h.add_child(x)
	s.focus_mode = Control.FOCUS_NONE
	s.scrollable = false          # колесо листает список, а не крутит ползунок
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = 96
	var whole := v[k] is int
	var go := func(x: float) -> void:
		s.set_value_no_signal(x)
		b.set_value_no_signal(x)
		_put(k, int(x) if whole else x)
	s.value_changed.connect(go)
	b.value_changed.connect(go)
	return vb

# с какого биома начинается мир. Выбран тот, что и так был бы первым, — в файле пусто
func _start(t: String) -> Control:
	var h := HBoxContainer.new()
	var l := _label(t, 14)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	for p: String in Game._list_res("res://config/surface_biomes"):
		var b := load(p) as SurfaceBiomeDef
		if b == null or b.id == "beach":
			continue
		o.add_item(b.title)
		o.set_item_metadata(o.item_count - 1, b)
		if b == start_biome():
			o.selected = o.item_count - 1
	o.item_selected.connect(func(i: int) -> void:
		var b := o.get_item_metadata(i) as SurfaceBiomeDef
		_put("start_biome", "" if b == _first_biome() else b.id)
		_fill.call_deferred())
	h.add_child(o)
	return h

static func _first_biome() -> SurfaceBiomeDef:
	var wd := load(W) as WorldDef
	if wd.village_biome != null:
		return wd.village_biome
	var first: ZoneDef = null
	for p: String in Game._list_res("res://config/zones"):
		var z := load(p) as ZoneDef
		if z != null and z.enabled and (first == null or z.from < first.from):
			first = z
	return first.biome if first != null else null

func start_biome() -> SurfaceBiomeDef:
	for p: String in Game._list_res("res://config/surface_biomes"):
		if v["start_biome"] != "" and (load(p) as SurfaceBiomeDef).id == v["start_biome"]:
			return load(p)
	return _first_biome()

func _biomes() -> Control:
	var f := HFlowContainer.new()
	for p: String in Game._list_res("res://config/surface_biomes"):
		var b := load(p) as SurfaceBiomeDef
		if b == null or b.id == "beach":
			continue
		var c := CheckBox.new()
		c.text = b.title
		c.focus_mode = Control.FOCUS_NONE
		c.add_theme_color_override("font_color", b.grass_color.lerp(Color.WHITE, 0.45))
		c.add_theme_color_override("font_pressed_color", b.grass_color.lerp(Color.WHITE, 0.45))
		c.button_pressed = b.id in (v["·biomes"] as Array)
		if b == start_biome() and has_biome(p):      # у старта он есть и без галочки
			c.text += " (у старта всегда%s)" % (", с галочкой и дальше" if v["start_biome"] != "" else "")
			if v["start_biome"] == "" and v["basins"]:
				c.button_pressed = true
				c.disabled = true
		c.toggled.connect(func(on: bool) -> void:
			var a: Array = (v["·biomes"] as Array).duplicate()
			a.erase(b.id)
			if on:
				a.append(b.id)
			_put("·biomes", a)
			_fill.call_deferred())
		f.add_child(c)
	return f

# какие биомы лежат на плато: только те, что есть в мире, отметка остальных помнится
func _high(t: String) -> Control:
	var f := HFlowContainer.new()
	f.add_child(_label(t + ":", 14))
	for p: String in Game._list_res("res://config/surface_biomes"):
		var b := load(p) as SurfaceBiomeDef
		if b == null or b.id == "beach" or b == start_biome() or not b.id in (v["·biomes"] as Array):
			continue
		var c := CheckBox.new()
		c.text = b.title
		c.focus_mode = Control.FOCUS_NONE
		c.button_pressed = b.id in (v["plateau_biomes"] as Array)
		c.toggled.connect(func(on: bool) -> void:
			var a: Array = (v["plateau_biomes"] as Array).duplicate()
			a.erase(b.id)
			if on:
				a.append(b.id)
			_put("plateau_biomes", a))
		f.add_child(c)
	return f

func _put(k: String, x: Variant) -> void:
	v[k] = x
	_dim()
	changed.emit()
	if not k in BLIND:
		_touch(0.2)

func _dim() -> void:
	for l: Array in _live:
		var on := Array(String(l[1]).split(",")).all(func(all: String) -> bool:
			return Array(all.split("|")).any(func(k: String) -> bool: return bool(v[k.trim_prefix("!")]) != k.begins_with("!")))
		(l[0] as Control).modulate.a = 1.0 if on else 0.35

func _shake() -> void:
	var set_r := func(k: String, lo: float, hi: float) -> void:
		var st := float(String(_hint[k]["hint_string"]).split(",")[2]) if String(_hint[k]["hint_string"]).count(",") > 1 else 1.0
		v[k] = type_convert(snappedf(randf_range(lo, hi), st), typeof(_def[k]))
	for q: Array in [["basin_size", 320.0, 620.0], ["basin_ridge", 25.0, 80.0], ["basin_wide", 65.0, 140.0], ["basin_vary", 0.3, 1.0], ["basin_rocks", 0.1, 0.8], ["basin_levels", 0.0, 30.0],
			["mountain_amount", 0.05, 0.35], ["mountain_height", 15.0, 45.0], ["cliff_amount", 0.1, 0.45], ["cliff_height", 2.0, 6.0], ["peaks", 3.0, 18.0], ["peak_height", 60.0, 140.0],
			["big_hills", 4.0, 20.0], ["biome_hills", 0.7, 1.8], ["open_land", 0.0, 0.5], ["water_level", -3.0, 0.0]]:
		set_r.callv(q)
	_fill()
	_touch(0.0)
	changed.emit()

func _bare() -> void:
	for k: String in TOPS:
		v[k] = false
	_fill()
	_touch(0.0)
	changed.emit()

# ───── готовые земли: всё, что на этой странице, одним нажатием ─────
# Файл = одна земля: config/lab_sets/land/<название>.json, поле → значение. Нажатие меняет только страницу и превью, в игру кладёт «Записать».
# Земля, которой ещё нет среди готовых, перед этим сама сохраняется как «Моя земля», поэтому вернуться к ней можно всегда.

const LANDS := "res://config/lab_sets/land/"
const GONE := "removed/"         # сюда уходит удалённое крестиком: папка внутри LANDS, вернуть можно и через год

func _fill_sets() -> void:
	for c in _sets.get_children():
		c.queue_free()
	_sets.add_child(_label("Готовые земли:", 14))
	for nm: String in land_names():
		var b := _button(nm, land_use.bind(nm))
		b.tooltip_text = "Поставить эту землю на страницу и на превью. В игру она попадёт после «Сохранить». Нынешняя сохранится рядом"
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 0)
		pair.add_child(b)
		var x := _button("×", land_drop.bind(nm))
		x.tooltip_text = "Убрать «%s» из готовых. Вернуть можно кнопкой «Удалённые». Страница и миры не меняются" % nm
		pair.add_child(x)
		_sets.add_child(pair)
	var keep := _button("+ Запомнить эту", func() -> void: land_keep(v, "Моя земля", true))
	keep.tooltip_text = "Сохранить то, что сейчас на странице. Файлы лежат в config/lab_sets/land, их можно переименовать"
	_sets.add_child(keep)
	var gone := land_names(GONE)
	if not gone.is_empty():
		var m := MenuButton.new()
		m.text = "Удалённые: %d" % gone.size()
		m.flat = false
		m.tooltip_text = "Выбери землю, чтобы вернуть её в готовые"
		m.add_theme_font_size_override("font_size", keep.get_theme_font_size("font_size"))
		for nm: String in gone:
			m.get_popup().add_item("Вернуть «%s»" % nm)
		m.get_popup().index_pressed.connect(func(i: int) -> void: land_back(gone[i]))
		_sets.add_child(m)

func land_drop(nm: String) -> void:
	_land_move(nm, "", GONE)

func land_back(nm: String) -> void:
	_land_move(nm, GONE, "")

func _land_move(nm: String, from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(LANDS + to)
	DirAccess.rename_absolute(LANDS + from + nm + ".json", LANDS + to + _free_name(nm, to) + ".json")
	_fill_sets()

# название, которого в папке ещё нет
static func _free_name(nm: String, dir := "") -> String:
	var to := nm
	var n := 2
	while FileAccess.file_exists(LANDS + dir + to + ".json"):
		to = "%s %d" % [nm, n]
		n += 1
	return to

static func land_names(dir := "") -> Array:
	var out := []
	for f in DirAccess.get_files_at(LANDS + dir) if DirAccess.dir_exists_absolute(LANDS + dir) else PackedStringArray():
		if f.ends_with(".json"):
			out.append(f.trim_suffix(".json"))
	return out

# земля из файла поверх base: чего в файле нет, то как в base
static func land_read(nm: String, base: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(LANDS + nm + ".json"))
	if d is Dictionary:
		for k: String in d:
			if base.has(k):
				out[k] = d[k] if d[k] is Array or d[k] is Dictionary else type_convert(d[k], typeof(base[k]))
	return out

static func _same_land(a: Dictionary, b: Dictionary) -> bool:
	return a.keys().all(func(k: String) -> bool:
		if a[k] is Array:
			var x: Array = a[k].duplicate()
			var y: Array = b[k].duplicate()
			x.sort()
			y.sort()
			return x == y
		return is_equal_approx(a[k], b[k]) if a[k] is float else a[k] == b[k])

## сохранить землю d, если такой ещё нет среди готовых. asked — нажали «Запомнить»; сама собой удалённая земля не возвращается
func land_keep(d: Dictionary, nm: String, asked := false) -> void:
	for o: String in land_names() + ([] if asked else land_names(GONE).map(func(t: String) -> String: return GONE + t)):
		if _same_land(d, land_read(o, d)):
			return
	var to := _free_name(nm)
	DirAccess.make_dir_recursive_absolute(LANDS)
	var f := FileAccess.open(LANDS + to + ".json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "\t"))
		f.close()
	_fill_sets()

func land_use(nm: String) -> void:
	var to := land_read(nm, _def)
	var now := {}                    # как сейчас то, что эта земля меняет в файлах биомов
	for p: String in to["·files"]:
		if FileAccess.file_exists(p):
			now[p] = {}
			for k: String in to["·files"][p]:
				now[p][k] = load(p).get(k)
	land_keep(_def.merged({"·files": now}, true), "Моя земля")
	if edits() > 0 and v["·files"].is_empty():
		land_keep(v.merged({"·files": now}, true), "Моя земля")
	v = to
	_fill()
	_touch(0.0)
	changed.emit()

# ───── пересчёт превью ─────

func _touch(after: float) -> void:
	_wait = after
	_say()

func _say() -> void:
	_up.text = "Посмотреть сверху" if _pv.standing() else "Встать туда, где начало"
	if _wait >= 0.0 or _thread != null:
		_tell.text = "Считаю мир…"
	elif _pv.standing():
		_tell.text = "Так видно с земли. Тяни — оглядеться, колесо — идти вперёд и назад."
	else:
		var on: Array = TOPS.keys().filter(func(k: String) -> bool: return v[k]).map(func(k: String) -> String: return TOPS[k])
		_tell.text = "Самая высокая точка %d м. %s Тяни — крутить, колесо — ближе, щелчок по земле — встать туда. Сверху высоты вытянуты в 1,6 раза." % [int(_pv._data.get("top", 0.0)),
			("Сейчас одни поляны, поверх ничего." if on.is_empty() else "Высоту дают: %s." % ", ".join(on)) + (" Ещё в игре у пещер будут свои скалы." if (load("res://config/world.tres") as WorldDef).on_caves else "")]

func _process(dt: float) -> void:
	if _thread != null:
		if _thread.is_alive():
			return
		var d: Variant = _thread.wait_to_finish()
		_thread = null
		if d is Dictionary:
			_pv.show_world(d)
			_show_legend(d["biomes"])
		_say()
	if _wait < 0.0 or not is_visible_in_tree() or Loading._on:
		return
	_wait -= dt
	if _wait >= 0.0:
		return
	_wait = -1.0
	if _gen == null:
		_gen = (load("res://scripts/ui/world_preview_gen.gd") as GDScript).new()
	var o := opts()
	if str(o) == _shows:
		_say()
		return                    # вернулись на страницу, а мир тот же
	_shows = str(o)
	var wd := (load(W) as WorldDef).duplicate() as WorldDef
	Game.opts_apply(wd, o)
	_thread = Thread.new()
	_thread.start(_gen.make.bind(wd))
	_say()

func _exit_tree() -> void:
	if _was3d:
		get_tree().root.disable_3d = false
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if _gen != null:
		_gen.free()
		_gen = null

func _show_legend(list: Array) -> void:
	for c in _legend.get_children():
		c.queue_free()
	for b: Dictionary in list:
		var h := HBoxContainer.new()
		var r := ColorRect.new()
		r.color = b["color"]
		r.custom_minimum_size = Vector2(16, 16)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(r)
		h.add_child(_label("%s %d%%" % [b["title"], roundi(float(b["part"]) * 100.0)], 14))
		_legend.add_child(h)

# Esc: с земли превью — наверх, и только потом пульт закрывается
func _input(ev: InputEvent) -> void:
	if is_visible_in_tree() and ev is InputEventKey and ev.pressed and (ev as InputEventKey).physical_keycode == KEY_ESCAPE and _pv.standing():
		get_viewport().set_input_as_handled()
		_pv.stand(false)

func _label(t: String, px: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", Game.ui_px(px))
	return l

func _button(t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	return b

func _line(t: String, w: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := _label(t, 15)
	l.custom_minimum_size.x = 170
	h.add_child(l)
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(w)
	return h
