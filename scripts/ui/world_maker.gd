class_name WorldMaker
extends Control
# «Мастерская мира»: слева все настройки, по которым создаётся мир, справа объёмное превью (world_preview.gd).
# Открывается из меню («Новый мир») и из P → «Мир» → «Главное». Повернул ползунок — мир пересчитался, ничего строить не нужно.
# Настройки действуют в новом мире: уходят в Game.new_world (opts) и пишутся в config/world.tres и файлы биомов (store),
# поэтому здесь всегда то, что в файлах. В SAVE — только сид (а если файл не записать, в собранной игре, — и остальное).

signal closed
signal made(slot: String)        ## мир создан — дальше выбор героя

const SAVE := "user://world_maker.json"
const W := "res://config/world.tres"
const SIZES := [[192, "Маленький, 384 м"], [256, "Средний, 512 м"], [320, "Большой, 640 м"], [512, "Очень большой, 1 км"], [768, "Огромный, 1,5 км"], [1024, "Гигантский, 2 км"]]
# [заголовок] или [поле WorldDef, подпись, галочки, без которых это не действует]: «!x» — когда x снята, «x|y» — хватит одной,
# несколько через запятую — нужны все. Поля с «·» — свои, см. defaults и store.
# Сначала основа (поляны), дальше то, что ложится поверх: у каждого слоя своя галочка, снята — слоя нет совсем.
# Этих полей нет больше нигде: в пульте (P) вместо них кнопка сюда (см. owned)
const ROWS := [
	["Основа: поляны"],
	["land_height", "Плавные перепады земли, м (0 — ровная как стол)"], ["land_freq", "Как часто они (меньше — шире)"],
	["glades", "Просторных полян без деревьев и озёр, на 2 км"], ["glade_size", "Радиус такой поляны, м", "glades"], ["glade_roll", "Поляны волнистые, м", "glades"], ["glade_trees", "Деревья на полянах", "glades"],
	["·field", "Начало на большом поле"], ["start_field_size", "Радиус этого поля, м", "·field"],
	["detail_height", "Мелкие бугорки, м (на превью не видны)"], ["detail_freq", "Частота бугорков (на превью не видны)", "detail_height"], ["max_step", "Перепад между соседними клетками, до м"],
	["Основа: биомы"],
	["·biomes", "Какие есть в мире"], ["·far", "Пустыня и снега далеко от начала"], ["climate_freq", "Пятна биомов (меньше — крупнее)", "!basins"],
	["Основа: вода и край мира"],
	["water_level", "Уровень воды, м (выше — больше озёр)"], ["ocean", "Пляж и океан по краям"], ["beach_width", "Ширина пляжа, м", "ocean"], ["ocean_width", "Вода до стены мира, м", "ocean"],
	["Поверх: холмы"],
	["hills_on", "Холмы"], ["biome_hills", "Во сколько раз выше, чем задано у биома", "hills_on"], ["height_freq", "Частота (меньше — шире)", "hills_on"], ["home_hills", "Гряда вокруг деревни, м", "hills_on,!basins"],
	["Поверх: крупные пологие холмы"],
	["big_hills_on", "Крупные пологие холмы"], ["big_hills", "Высота, м", "big_hills_on"], ["big_hills_size", "Размер, м", "big_hills_on"],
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
	["basin_rocks", "Сколько на них скал", "basins,cliffs"], ["basin_levels", "Места на разной высоте, м", "basins"],
	["Поверх: кратер у начала"],
	["start_crater", "Начало на дне огромного кратера"],
	["Дороги (на превью не видны)"],
	["roads", "Грунтовки и тропы между местами"], ["road_bank", "Откос у дорог: сколько метров в сторону на метр перепада (0 — обрыв у кромки)", "roads"], ["wild_land", "Дикая земля: без дорог для машин, только пешие тропы"], ["mountain_roads", "Дороги, вырубленные в горах: на сколько вершин", "!wild_land,mountains"],
]
# в превью не видны — пересчитывать его незачем
const BLIND := ["mountain_roads", "wild_land", "roads", "road_bank", "detail_height", "detail_freq"]
# всё, что ложится поверх полян, и как это назвать
const TOPS := {"hills_on": "холмы", "big_hills_on": "крупные пологие холмы", "cliffs": "скалы", "mountains": "горы", "peaks_on": "высокие вершины", "basins": "возвышенности между биомами", "start_crater": "кратер у начала"}

var trial := Callable()          ## задано (из P) — есть кнопка «Пробный мир»: сюда уходят opts и keep (записать настройки в файлы)
var create := Callable()         ## задано (из P) — кто создаёт мир: (название, opts, keep). Иначе создаём сами и говорим made
var remake := Callable()         ## задано (из P, в своём мире) — кнопка «Перестроить этот мир»: (opts, keep)
var v := {}                      # поле → значение
var _def := {}                   # то же из файлов
var _hint := {}                  # поле → описание из WorldDef
var _name: LineEdit
var _seed: LineEdit
var _size: OptionButton
var _rows: VBoxContainer
var _pv: WorldPreview
var _tell: Label
var _legend: HFlowContainer
var _up: Button
var _gen: Node
var _thread: Thread
var _wait := -1.0                # через сколько секунд пересчитать (−1 — не нужно)
var _live: Array = []            # [строка, поле-галочка]: что приглушить
var _name0 := ""
var _empty: Texture2D

static func defaults() -> Dictionary:
	var wd := load(W) as WorldDef
	var d := {"size": wd.size_cells, "·far": wd.biomes_far, "·field": wd.start_field > 0.0, "·biomes": Array(Game.biomes_marked())}
	for r: Array in ROWS:
		if r.size() > 1 and not String(r[0]).begins_with("·"):
			d[r[0]] = wd.get(r[0])
	return d

## поля world.tres, которые крутят здесь: в пульте их нет
static func owned() -> Array:
	var out: Array = ["size_cells", "world_seed", "start_field", "biomes_far"]
	for r: Array in ROWS:
		if r.size() > 1 and not String(r[0]).begins_with("·"):
			out.append(r[0])
	return out

static func saved() -> Dictionary:
	var d := defaults()
	if FileAccess.file_exists(SAVE):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if j is Dictionary:
			for k: String in j:
				if d.has(k):
					d[k] = type_convert(j[k], typeof(d[k]))
				elif k == "seed":
					d[k] = String(j[k])
	return d

## записать выбранное в файлы. Возвращает прежние тексты {путь: текст} — для «Отменить последнюю запись»
static func store(d: Dictionary, sd: String) -> Dictionary:
	var wd := load(W) as WorldDef
	var lab := load("res://scripts/ui/lab_world.gd") as GDScript   # правка одного поля в тексте файла — там
	var to := {W: {"size_cells": int(d["size"]), "biomes_far": bool(d["·far"]), "start_field": (wd.start_field if wd.start_field > 0.0 else 1.0) if d["·field"] else 0.0}}
	for k: String in d:
		if not k.begins_with("·") and k != "size" and k != "seed":
			to[W][k] = d[k]
	for p: String in Game._list_res("res://config/surface_biomes"):
		var b := load(p) as SurfaceBiomeDef
		if b != null:
			to[p] = {"enabled": (d["·biomes"] as Array).has(b.id)}
	Game.freeze_worlds()
	var before := {}
	var left := {"seed": sd}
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
			left.merge(d)
			continue
		f.store_string(t)
		f.close()
		before[p] = text
		Game.reread(p)
	var j := FileAccess.open(SAVE, FileAccess.WRITE)
	if j:
		j.store_string(JSON.stringify(left, "\t"))
	return before

## настройки → opts для Game.new_world
static func opts_of(d: Dictionary, sd: int) -> Dictionary:
	var land := Game._start_land()
	for k: String in land:
		if d.has(k):
			land[k] = d[k]
	land["biomes_on"] = PackedStringArray(d["·biomes"])
	if not d["cliffs"]:
		land["basin_rocks"] = 0.0   # скалы сняты — их нет и на возвышенностях
	return {"seed": sd, "size": int(d["size"]), "mountains": bool(d["mountains"]), "cliffs": bool(d["cliffs"]),
		"field": float(d["start_field_size"]) if d["·field"] else 0.0, "crater": bool(d["start_crater"]), "biome_start": Game._biome_start(bool(d["·far"])), "land": land}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = load("res://scenes/ui/game_theme.tres")
	var box := Image.create(18, 18, false, Image.FORMAT_RGBA8)   # пустая галочка: в теме её рамки на тёмном не видно
	box.fill(Color(1, 1, 1, 0.55))
	box.fill_rect(Rect2i(2, 2, 14, 14), Color(0.05, 0.06, 0.1, 0.9))
	_empty = ImageTexture.create_from_image(box)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.11, 0.16)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	for p: Dictionary in (load(W) as WorldDef).get_property_list():
		_hint[p["name"]] = p
	_def = defaults()
	v = saved()
	if remake.is_valid():        # превью сразу показывает этот мир: каким он станет
		var w: Dictionary = Game.sv["world"]
		v["seed"] = str(int(w.get("seed", 1)))
		v["size"] = int((w.get("opts", {}) as Dictionary).get("size", 320))
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 14)
	add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	m.add_child(h)
	_left(h)
	_right(h)
	visibility_changed.connect(_shown)
	_shown()

func _left(h: HBoxContainer) -> void:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size.x = 470
	vb.add_theme_constant_override("separation", 7)
	h.add_child(vb)
	vb.add_child(_label("Новый мир", 26))
	_name = LineEdit.new()
	vb.add_child(_line("Название", _name))
	_seed = LineEdit.new()
	_seed.placeholder_text = "число или слово"
	_seed.tooltip_text = "Из одного сида с одними настройками всегда выходит один и тот же мир"
	_seed.text_changed.connect(func(_t: String) -> void: _touch(0.5))
	var sr := _line("Сид", _seed)
	sr.add_child(_button("Другой", func() -> void:
		_seed.text = str(randi() % 999999 + 1)
		_touch(0.0)))
	vb.add_child(sr)
	_size = OptionButton.new()
	_size.focus_mode = Control.FOCUS_NONE
	for s: Array in SIZES:
		_size.add_item(s[1], s[0])
	_size.item_selected.connect(func(_i: int) -> void:
		v["size"] = _size.get_selected_id()
		_touch(0.0))
	vb.add_child(_line("Размер", _size))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_right", 12)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(pad)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 5)
	pad.add_child(_rows)
	var b := HBoxContainer.new()
	vb.add_child(b)
	for it: Array in [["Только поляны", _bare, "Снять всё, что «поверх»: холмы, скалы, горы, вершины. Числа не забудутся"], ["Перемешать", _shake, "Случайные числа у того, что включено, и другой сид. Галочки не трогает"], ["Вернуть", _reset, "Как записано в config/world.tres"]]:
		var x := _button(it[0], it[1])
		x.tooltip_text = it[2]
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_child(x)
	var b2 := HBoxContainer.new()
	vb.add_child(b2)
	b2.add_child(_button("Назад", func() -> void: closed.emit()))
	if trial.is_valid():
		var t := _button("Пробный мир", func() -> void:
			trial.call(opts_of(v, _seed_num()), store.bind(v.duplicate(true), _seed.text)))
		t.tooltip_text = "Построить и сразу погулять копией героя. Твой мир и герой целы"
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b2.add_child(t)
	if remake.is_valid():
		var ask := ConfirmationDialog.new()
		ask.dialog_autowrap = true
		ask.min_size = Vector2i(520, 0)
		ask.dialog_text = "Земля этого мира станет такой, как на превью. Герой и вещи останутся, а деревня, дороги и места могут встать иначе. Рядом появится копия «до перестройки»: если не понравится, она есть в списке миров."
		ask.ok_button_text = "Перестроить"
		ask.cancel_button_text = "Нет"
		ask.confirmed.connect(func() -> void: remake.call(opts_of(v, _seed_num()), store.bind(v.duplicate(true), _seed.text)))
		add_child(ask)
		var r := _button("Перестроить этот мир", func() -> void: ask.popup_centered())
		r.tooltip_text = "Свой мир помнит рельеф, с которым создан, и сам не меняется. Эта кнопка меняет его. Сид и размер останутся прежние"
		vb.add_child(r)
	var c := _button("Создать мир", _create)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b2.add_child(c)

func _right(h: HBoxContainer) -> void:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(vb)
	var top := HBoxContainer.new()
	vb.add_child(top)
	_tell = _label("", 15)
	_tell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_tell)
	_up = _button("", func() -> void: _pv.stand(not _pv.standing()))
	top.add_child(_up)
	_pv = WorldPreview.new()
	_pv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pv.stood.connect(func(_on: bool) -> void: _say())
	vb.add_child(_pv)
	_legend = HFlowContainer.new()
	_legend.add_theme_constant_override("h_separation", 16)
	vb.add_child(_legend)

func _shown() -> void:
	if not is_visible_in_tree():
		return
	if _name.text == "" or _name.text == _name0:
		_name0 = "Мир %d" % (Game.list_worlds().size() + 1)
		_name.text = _name0
	if _seed.text == "":
		_seed.text = String(v.get("seed", str(randi() % 999999 + 1)))
	_fill()
	_touch(0.0)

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
		_rows.add_child(row)
		if r.size() > 2:
			_live.append([row, r[2]])
	_dim()

func _row(k: String, t: String) -> Control:
	if k == "·biomes":
		return _biomes()
	if v[k] is bool:
		var c := CheckBox.new()
		c.text = t
		c.focus_mode = Control.FOCUS_NONE
		c.add_theme_icon_override("unchecked", _empty)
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

func _biomes() -> Control:
	var f := HFlowContainer.new()
	for p: String in Game._list_res("res://config/surface_biomes"):
		var b := load(p) as SurfaceBiomeDef
		if b == null or b.id in ["home", "beach"]:
			continue
		var c := CheckBox.new()
		c.text = b.title
		c.focus_mode = Control.FOCUS_NONE
		c.add_theme_color_override("font_color", b.grass_color.lerp(Color.WHITE, 0.45))
		c.add_theme_color_override("font_pressed_color", b.grass_color.lerp(Color.WHITE, 0.45))
		c.add_theme_icon_override("unchecked", _empty)
		c.button_pressed = b.id in (v["·biomes"] as Array)
		c.toggled.connect(func(on: bool) -> void:
			var a: Array = (v["·biomes"] as Array).duplicate()
			a.erase(b.id)
			if on:
				a.append(b.id)
			_put("·biomes", a))
		f.add_child(c)
	return f

func _put(k: String, x: Variant) -> void:
	v[k] = x
	_dim()
	if not k in BLIND:
		_touch(0.2)

func _dim() -> void:
	for l: Array in _live:
		var on := Array(String(l[1]).split(",")).all(func(all: String) -> bool:
			return Array(all.split("|")).any(func(k: String) -> bool: return bool(v[k.trim_prefix("!")]) != k.begins_with("!")))
		(l[0] as Control).modulate.a = 1.0 if on else 0.35

func _shake() -> void:
	_seed.text = str(randi() % 999999 + 1)
	var set_r := func(k: String, lo: float, hi: float) -> void:
		var st := float(String(_hint[k]["hint_string"]).split(",")[2]) if String(_hint[k]["hint_string"]).count(",") > 1 else 1.0
		v[k] = type_convert(snappedf(randf_range(lo, hi), st), typeof(_def[k]))
	for q: Array in [["basin_size", 320.0, 620.0], ["basin_ridge", 25.0, 80.0], ["basin_wide", 65.0, 140.0], ["basin_vary", 0.3, 1.0], ["basin_rocks", 0.1, 0.8], ["basin_levels", 0.0, 30.0],
			["mountain_amount", 0.05, 0.35], ["mountain_height", 15.0, 45.0], ["cliff_amount", 0.1, 0.45], ["cliff_height", 2.0, 6.0], ["peaks", 3.0, 18.0], ["peak_height", 60.0, 140.0],
			["big_hills", 4.0, 20.0], ["biome_hills", 0.7, 1.8], ["open_land", 0.0, 0.5], ["water_level", -3.0, 0.0]]:
		set_r.callv(q)
	_fill()
	_touch(0.0)

func _bare() -> void:
	for k: String in TOPS:
		v[k] = false
	_fill()
	_touch(0.0)

func _reset() -> void:
	v = _def.duplicate(true)
	_fill()
	_touch(0.0)

# сид: число — как есть; слово — его хеш (как в Minecraft)
func _seed_num() -> int:
	var t := _seed.text.strip_edges()
	if t.is_valid_int():
		return absi(t.to_int()) % 2147483647 if t.to_int() != 0 else 1
	return absi(hash(t)) % 2147483647 + 1

func _create() -> void:
	var o := opts_of(v, _seed_num())
	var keep := store.bind(v.duplicate(true), _seed.text)
	_seed.text = str(randi() % 999999 + 1)   # следующий мир — другой
	if create.is_valid():
		create.call(_name.text, o, keep)
	else:
		keep.call()
		_def = defaults()
		made.emit(Game.new_world(_name.text, o))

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
	var wd := (load(W) as WorldDef).duplicate() as WorldDef
	Game.opts_apply(wd, opts_of(v, _seed_num()))
	_thread = Thread.new()
	_thread.start(_gen.make.bind(wd))
	_say()

func _exit_tree() -> void:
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

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or not ev is InputEventKey or not ev.pressed:
		return
	if (ev as InputEventKey).physical_keycode != KEY_ESCAPE:
		if not get_viewport().gui_get_focus_owner() is LineEdit:   # клавиши игры под окном молчат
			get_viewport().set_input_as_handled()
	else:
		get_viewport().set_input_as_handled()
		if _pv.standing():
			_pv.stand(false)
		else:
			closed.emit()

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
	l.custom_minimum_size.x = 100
	h.add_child(l)
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(w)
	return h
