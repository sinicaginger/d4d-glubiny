extends Control
## Создание героя (scenes/ui/hero_create_panel.tscn): герой по центру на фоне домашней зоны (камеру ставит игра),
## слева — имя и форма (причёска, галочки, ползунки), справа — цвета (узел %Colors; убери его — всё уйдёт влево). Строки строятся сами по полям HeroLookDef из списка fields:
## да/нет — галочка, цвет — палитра, список — выпадающий список, число — ползунок.
## Свои части из MagicaVoxel (models/hero/<папка>/*.vox, см. ЧАСТИ_ГЕРОЯ.md) попадают в списки сами: причёски — в «Причёска»
## после встроенных, остальные — отдельными строками; строки нет, пока в папке нет файлов.
## Добавить поле — впиши имя свойства из scripts/config/hero_look_def.gd в fields (и подпись в titles).
## Внешний вид окна и кнопок правится в сцене; узлы ищутся по %Имени.

##
## АНИМЕ-ГЕРОЙ: верхняя строка «Герой» — «Свой герой» (собрать из частей, поля mk_*, разделы SECT ниже), готовый герой из models/vroid
## или «Кубики» (обычная фигура, строки fields). Строка видна с галочкой char_create_ready в game_config. Новый герой начинает со своего. Собирает его scripts/common/hero_maker.gd

signal changed(look: Dictionary)          ## что поменяно относительно config/hero_look.tres
signal done(look: Dictionary, hero_name: String)
signal turn(radians: float)               ## повернуть героя (тянут мышью по левой части экрана)

@export var fields := PackedStringArray(["figure", "face", "hair_style", "own_head", "own_hat", "own_body", "own_arms", "own_legs", "own_back", "bangs", "hair_length", "hair", "skin", "eyes", "shirt", "trim",
	"pants", "boots", "sleeves", "skirt", "collar", "cape", "backpack", "gloves", "belt", "boot_height", "voice"])
@export var titles := {
	"voice": "Голос", "figure": "Фигура", "face": "Лицо", "hair_style": "Причёска", "bangs": "Чёлка", "hair_length": "Длина волос", "hair": "Волосы", "skin": "Кожа",
	"eyes": "Глаза", "shirt": "Рубаха", "trim": "Отделка", "pants": "Штаны", "boots": "Сапоги", "sleeves": "Рукава",
	"skirt": "Юбка", "collar": "Воротник", "cape": "Плащ", "backpack": "Рюкзак", "gloves": "Перчатки", "belt": "Пояс",
	"boot_height": "Высота сапог", "glove_color": "Цвет перчаток", "belt_color": "Цвет пояса", "backpack_color": "Цвет рюкзака",
	"own_head": "Голова", "own_hat": "Головной убор", "own_body": "Тело", "own_arms": "Руки", "own_legs": "Ноги", "own_back": "За спиной",
	"skirt_length": "Длина юбки", "cape_length": "Длина плаща"}
## Имена своих частей по-русски: папка/файл → подпись (например hair/braid@25 → Коса). Нет в списке — имя файла
@export var part_titles := {"hair/primer_vihry@20": "Вихры (пример)"}
@export var turn_speed := 0.01            ## поворот героя: радиан на пиксель
## Палитры для «Случайно» (поле → цвета); поля, которых тут нет, получают случайный цвет
@export var palettes := {
	"skin": [Color(0.98, 0.84, 0.7), Color(0.95, 0.78, 0.62), Color(0.84, 0.64, 0.48), Color(0.66, 0.46, 0.32), Color(0.45, 0.3, 0.2)],
	"hair": [Color(0.12, 0.1, 0.1), Color(0.36, 0.22, 0.14), Color(0.6, 0.36, 0.18), Color(0.9, 0.78, 0.5), Color(0.85, 0.85, 0.88),
		Color(0.7, 0.2, 0.2), Color(0.55, 0.45, 0.85), Color(0.95, 0.6, 0.75)],
	"eyes": [Color(0.08, 0.06, 0.08), Color(0.2, 0.35, 0.6), Color(0.25, 0.45, 0.25), Color(0.45, 0.28, 0.15)]}

# разделы сборки своего героя: [поля слева, цвета справа, насколько близко камера]
const SECT := {
	"Тело": [["mk_race", "mk_sex", "mk_height", "mk_build", "mk_head", "mk_ears", "mk_tail", "voice"], ["mk_skin"], 0.0],
	"Лицо": [["mk_eye_shape", "mk_eye_size", "mk_iris", "mk_brow", "mk_face", "mk_smile", "mk_odd_eyes"], ["mk_eyes", "mk_eye2", "mk_skin"], 1.0],
	"Волосы": [["mk_front", "mk_back", "mk_extra", "mk_tips_on"], ["mk_hair", "mk_tips"], 0.8],
	"Одежда": [["mk_top", "mk_bottom", "mk_shoes", "mk_socks", "mk_neck", "mk_belts", "mk_bracers"], ["mk_cloth", "mk_cloth2", "mk_low", "mk_legs", "mk_leather", "mk_scarf"], 0.0]}
const MK_TITLES := {"mk_race": "Раса", "mk_sex": "Кто", "mk_height": "Рост", "mk_build": "Телосложение", "mk_head": "Голова", "mk_ears": "Ушки", "mk_tail": "Хвост", "mk_eye_shape": "Форма глаз", "mk_eye_size": "Размер глаз",
	"mk_iris": "Радужка", "mk_brow": "Брови", "mk_face": "Овал лица", "mk_smile": "Улыбка", "mk_odd_eyes": "Разные глаза", "mk_front": "Чёлка", "mk_back": "Сзади", "mk_extra": "Хвосты", "mk_tips_on": "Цветные кончики",
	"mk_top": "Верх", "mk_bottom": "Низ", "mk_shoes": "Обувь", "mk_socks": "Чулки", "mk_neck": "На шее", "mk_belts": "Ремни и сумки", "mk_bracers": "Наручи", "mk_skin": "Кожа", "mk_eyes": "Глаза", "mk_eye2": "Второй глаз",
	"mk_hair": "Волосы", "mk_tips": "Кончики", "mk_cloth": "Одежда", "mk_cloth2": "Рубашка", "mk_low": "Низ", "mk_legs": "Чулки", "mk_leather": "Сапоги и ремни", "mk_scarf": "Шарф"}
# названия вещей: у девушки и у парня
const MK_NAMES := {"mk_top": [["Нет", "Корсет", "Жилет", "Платье"], ["Нет", "Рубаха с жилетом", "Куртка", "Мантия"]],
	"mk_bottom": [["Нет", "Шорты", "Юбка"], ["Нет", "Штаны", "Бриджи"]], "mk_shoes": [["Нет", "Сапоги", "Туфли", "Башмаки"], ["Нет", "Сапоги", "Ботинки"]]}
const MK_COLORS := {
	"mk_skin": ["ffe9df", "ffdbc7", "f6c9a8", "e3aa82", "bd7f58", "8a5638"],
	"mk_hair": ["2a2630", "5a3a2a", "9a5f34", "cc8542", "f0cf8a", "f2eef6", "c23a34", "e8839f", "8f78cf", "4a68b0", "4aa39a"],
	"mk_tips": ["f29eb8", "8fd0ff", "b79cff", "ffd27a", "ff7a5a", "ffffff", "4a3a6a"],
	"mk_eyes": ["3380d9", "35a8a0", "4aa34a", "e0a020", "a0522d", "c8324a", "9a5fd6", "6a7080"],
	"mk_cloth": ["9e2433", "b8562a", "c9962f", "3d6a44", "2f7f86", "2f4a8c", "6a3d86", "3a3644", "d98aa4"],
	"mk_cloth2": ["f5ebd6", "ffffff", "d9cfe6", "c9dcea", "e6cfa8", "4a4450"],
	"mk_low": ["5c4030", "3a3644", "2f3f66", "4a5a38", "7a2f3a", "8a7a66", "e6dccb"],
	"mk_legs": ["3d2b38", "f4f0f6", "2a2a3a", "7a2f3a", "3f5a7a", "6b5546"],
	"mk_leather": ["854f29", "5a3422", "3a2a2a", "a8743c", "7a2a26", "4a4f5a", "e6dccb"],
	"mk_scarf": ["29618c", "b8452f", "4a7a48", "c9962f", "7a4a96", "f0e6d6", "3a3644"]}
const MK_RACE_SAY := ["Живут на светлых полянах. Когда-то дружили с тёмными", "Живут в мрачных землях. Когда-то дружили со светлыми"]
# краски тёмной расы; чего тут нет — как у светлых
const MK_DARK := {
	"mk_skin": ["8d93bd", "7f88b4", "a6a8c8", "9a93b4", "8f9aa8", "6d7599"],
	"mk_hair": ["e6e8f4", "c9cfe6", "b9a6ee", "8a86a0", "3a3550", "1f1c2a", "7a2f4a", "5f86b8"],
	"mk_eyes": ["e0324a", "b06cff", "ffc02e", "ff7a2a", "6fd8ff", "d8dcf0"],
	"mk_cloth": ["33204a", "231b33", "1c1f3a", "4a1626", "1f3a3c", "3a3644", "5a5f78"],
	"mk_cloth2": ["6d6f8c", "5a2140", "4a1f3e", "2a2f4a", "c9cbe0", "2a2630"]}
var _races := {}                          # раса → каким герой был в ней: вернулись — ничего не потеряно
var _sect := "Тело"
var full := 0.0                           # 1 — герой крупно и целиком (читает игра)
var near := 0.0                           # куда смотрит камера: 0 — весь герой, 1 — лицо (читает игра)
static var spin := -1                     # галочка «Крутить камеру»: 1 — да (читает игра); помнится, пока игра открыта
var _was := ""                            # кем герой был, когда окно открыли
var _top: Control                         # строка «Герой» и кнопки разделов

var _base: Resource                       # config/hero_look.tres — от него считаются изменения
var _look := {}
var _ctl := {}                            # поле → контрол
var _drag := false

func _ready() -> void:
	if spin < 0:
		spin = 1 if Game.cfg.char_create_turning else 0
	var cb := CheckBox.new()
	cb.name = "Spin"
	cb.text = "Крутить камеру"
	cb.button_pressed = spin == 1
	cb.toggled.connect(func(on: bool) -> void: spin = 1 if on else 0)
	%Scroll.get_parent().add_child(cb)
	var dice := NameDice.new()
	%Name.get_parent().add_child(dice)
	dice.pressed.connect(func() -> void:
		var mine := _doll() == HeroMaker.NAME
		dice.roll(int(_val("mk_race")) if mine else 0, int(_val("mk_sex")) if mine else randi() % 2))
	dice.rolled.connect(func(who: String) -> void: %Name.text = who)
	%Go.pressed.connect(func() -> void: done.emit(_look.duplicate(), String(%Name.text).strip_edges()))
	%Random.pressed.connect(_random)
	%Reset.pressed.connect(func() -> void:
		var doll: String = _look.get("doll", "")
		_look.clear()
		if doll != "":
			_look["doll"] = doll
		if doll == HeroMaker.NAME:
			_look["mk_ears"] = HeroMaker.RACES[0]["mk_ears"]
		_races.clear()
		_build()
		changed.emit(_look.duplicate()))
	%Turn.gui_input.connect(_turn_input)

## base — HeroLookDef (config/hero_look.tres), look — уже выбранные изменения, cls_name — подпись класса
func open(base: Resource, look: Dictionary, hero_name: String, cls_name: String) -> void:
	_base = base
	_look = look.duplicate()
	if _look.is_empty() and HeroMaker.ready():      # новый герой: сразу собираем своего
		_look["doll"] = HeroMaker.NAME
		_look["mk_ears"] = HeroMaker.RACES[0]["mk_ears"]
		(func() -> void: changed.emit(_look.duplicate())).call_deferred()
	_sect = "Тело"
	_was = _doll()
	_races.clear()
	%Name.text = hero_name
	%Class.text = "Класс: " + cls_name if cls_name != "" else ""
	%Class.visible = cls_name != ""
	_build()
	show()

## выбор класса у нового героя: строка «Класс» со списком (вместо подписи %Class) и описание класса под ней.
## classes — [{name, desc}]; выбранный номер — в cls_sel (его читает игра по «В путь»)
var cls_sel := -1
var _cls_row: Control
func set_classes(classes: Array, sel: int) -> void:
	cls_sel = sel
	var lab := get_node_or_null("%Class") as Label
	if _cls_row != null and is_instance_valid(_cls_row):
		_cls_row.queue_free()
		_cls_row = null
	if classes.is_empty() or lab == null:
		return
	lab.hide()
	var box := VBoxContainer.new()
	var row := HBoxContainer.new()
	var t := Label.new()
	t.text = "Класс"
	t.custom_minimum_size = Vector2(150, 0)
	row.add_child(t)
	var ob := OptionButton.new()
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c: Dictionary in classes:
		ob.add_item(String(c.get("name", "")))
	ob.select(clampi(sel, 0, classes.size() - 1))
	row.add_child(ob)
	box.add_child(row)
	var d := Label.new()
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(0, 0)
	d.modulate = Color(1, 1, 1, 0.7)
	d.text = String(classes[ob.selected].get("desc", ""))
	d.visible = d.text != ""
	box.add_child(d)
	ob.item_selected.connect(func(i: int) -> void:
		cls_sel = i
		d.text = String(classes[i].get("desc", ""))
		d.visible = d.text != ""
		_fit.call_deferred())
	lab.get_parent().add_child(box)
	lab.get_parent().move_child(box, lab.get_index() + 1)
	_cls_row = box
	_fit.call_deferred()

func _prop(f: String) -> Dictionary:
	if _base == null:
		return {}
	for p: Dictionary in _base.get_property_list():
		if String(p["name"]) == f:
			return p
	return {}

func _val(f: String) -> Variant:
	return _look[f] if _look.has(f) else (_base.get(f) if _base != null else null)

func _put(f: String, v: Variant) -> void:
	if _base != null and _base.get(f) == v:
		_look.erase(f)
	else:
		_look[f] = v
	changed.emit(_look.duplicate())

func _put_all(vals: Dictionary) -> void:
	for f: String in vals:
		if _base != null and _base.get(f) == vals[f]:
			_look.erase(f)
		else:
			_look[f] = vals[f]
	changed.emit(_look.duplicate())

# список, где пункт ставит сразу несколько полей (они лежат в метаданных пункта): встроенные причёски вместе со своими, части
func _choices(items: Array) -> OptionButton:
	var ob := OptionButton.new()
	for it: Array in items:
		ob.add_item(String(it[0]))
		ob.set_item_metadata(ob.item_count - 1, it[1])
	ob.item_selected.connect(func(i: int) -> void: _put_all(ob.get_item_metadata(i)))
	return ob

func _own_items(slot: String) -> Array:
	var out := []
	for nm: String in HeroParts.list(slot):
		out.append([String(part_titles.get(slot + "/" + nm, HeroParts.title(nm))), {HeroParts.key(slot): nm}])
	return out

func _build() -> void:
	for box: Node in [get_node_or_null("%Rows"), get_node_or_null("%Colors")]:
		if box != null:
			for c in box.get_children():
				box.remove_child(c)      # сразу, иначе окно меряет высоту вместе со старыми строками
				c.queue_free()
	_ctl.clear()
	_head()
	var doll := _doll()
	if doll == HeroMaker.NAME:
		_build_mine()
		return
	near = 0.0
	full = 0.0
	for f: String in fields if doll == "Кубики" else PackedStringArray(["voice"]):
		var p := _prop(f)
		if p.is_empty():
			continue
		var slot := f.trim_prefix("own_") if f.begins_with("own_") else ""
		if slot != "" and (not HeroParts.SLOTS.has(slot) or HeroParts.list(slot).is_empty()):
			continue
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.text = String(titles.get(f, f))
		lab.custom_minimum_size = Vector2(150, 0)
		row.add_child(lab)
		var t := int(p["type"])
		var c: Control
		if slot != "":
			c = _choices([["Нет" if slot in HeroParts.OVER else "Обычные" if slot in ["arms", "legs"] else "Обычная" if slot == "head" else "Обычное", {f: ""}]] + _own_items(slot))
		elif f == "hair_style":
			var items := []
			var names := String(p["hint_string"]).split(",")
			for i in names.size():
				items.append([names[i].get_slice(":", 0), {"hair_style": i, "own_hair": ""}])
			c = _choices(items + _own_items("hair"))
		elif t == TYPE_BOOL:
			var cb := CheckBox.new()
			cb.toggled.connect(func(on: bool) -> void: _put(f, on))
			c = cb
		elif t == TYPE_COLOR:
			var cp := ColorPickerButton.new()
			cp.edit_alpha = false
			cp.custom_minimum_size = Vector2(160, 30)
			cp.color_changed.connect(func(col: Color) -> void: _put(f, col))
			c = cp
		elif t == TYPE_INT and int(p["hint"]) == PROPERTY_HINT_ENUM:
			var ob := OptionButton.new()
			for it: String in String(p["hint_string"]).split(","):
				ob.add_item(it.get_slice(":", 0))
			ob.item_selected.connect(func(i: int) -> void: _put(f, i))
			c = ob
		elif t == TYPE_FLOAT or t == TYPE_INT:
			var sl := HSlider.new()
			var hs := String(p["hint_string"]).split(",")
			sl.min_value = float(hs[0]) if hs.size() > 1 else 0.0
			sl.max_value = float(hs[1]) if hs.size() > 1 else 1.0
			sl.step = float(hs[2]) if hs.size() > 2 else (1.0 if t == TYPE_INT else 0.01)
			sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sl.value_changed.connect(func(v: float) -> void: _put(f, int(v) if t == TYPE_INT else v))
			c = sl
		else:
			continue
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		var right := get_node_or_null("%Colors")
		(right if t == TYPE_COLOR and right != null else %Rows).add_child(row)
		_ctl[f] = c
	_sync_controls()
	_fit.call_deferred()

# ───── аниме-герой ─────

func _doll() -> String:
	var v := String(_val("doll")) if _val("doll") != null else ""
	if v == "":
		v = AnimeBody.conf().hero
	return v if v != "" else "Кубики"

# стрелки ‹ › вместо списка: каждое нажатие сразу видно на герое
func _stepper(names: Array, now: int, put: Callable) -> Control:
	var h := HBoxContainer.new()
	var lab := Label.new()
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.clip_text = true
	var at := [posmod(now, names.size())]
	lab.text = names[at[0]]
	for s: int in [-1, 1]:
		var b := Button.new()
		b.text = "‹" if s < 0 else "›"
		b.custom_minimum_size = Vector2(38, 0)
		b.pressed.connect(func() -> void:
			at[0] = posmod(at[0] + s, names.size())
			lab.text = names[at[0]]
			put.call(at[0]))
		h.add_child(b)
	h.add_child(lab)
	h.move_child(lab, 1)
	return h

func _line(title: String, c: Control, to: Node) -> void:
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = title
	lab.custom_minimum_size = Vector2(142, 0)
	row.add_child(lab)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(c)
	to.add_child(row)

func _head() -> void:
	if _top != null and is_instance_valid(_top):
		_top.queue_free()
	_top = VBoxContainer.new()
	var scroll: Control = %Scroll
	scroll.get_parent().add_child(_top)
	scroll.get_parent().move_child(_top, scroll.get_index())
	var all := Array(VrmHero.list())
	if HeroMaker.ready():
		all.push_front(HeroMaker.NAME)
	all.append("Кубики")
	if HeroMaker.ready() and not Game.cfg.char_create_ready:      # готовых не предлагаем; кто уже такой — может остаться или собрать своего
		all = [HeroMaker.NAME] if _was == HeroMaker.NAME else [HeroMaker.NAME, _was]
	if all.size() > 1:
		_line("Герой", _stepper(all, all.find(_doll()), func(i: int) -> void:
			_put("doll", all[i])
			_build.call_deferred()), _top)
	if _doll() != HeroMaker.NAME:
		return
	var tabs := HBoxContainer.new()
	var g := ButtonGroup.new()
	for s: String in SECT:
		var b := Button.new()
		b.text = s
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = s == _sect
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_sect = s
			_build.call_deferred())
		tabs.add_child(b)
	_top.add_child(tabs)

func _build_mine() -> void:
	var boy := int(_val("mk_sex")) == 1
	near = SECT[_sect][2]
	full = 1.0 if _sect == "Одежда" else 0.0
	for f: String in SECT[_sect][0]:
		if f == "mk_bottom" and not boy and int(_val("mk_top")) == 3:      # платье само до колен
			continue
		var p := _prop(f)
		var c: Control
		if int(p["type"]) == TYPE_BOOL:
			var cb := CheckBox.new()
			cb.button_pressed = bool(_val(f))
			cb.toggled.connect(func(on: bool) -> void:
				_put(f, on)
				if f in ["mk_tips_on", "mk_odd_eyes"]:
					_build.call_deferred())
			c = cb
		elif int(p["type"]) == TYPE_INT:
			c = _stepper(_names(f), int(_val(f)), func(i: int) -> void:
				if f == "mk_race":
					_race(i)
					return
				_put(f, i)
				if f in ["mk_sex", "mk_top", "mk_socks", "mk_neck"]:
					_build.call_deferred())
		else:
			var hs := String(p["hint_string"]).split(",")
			var sl := HSlider.new()
			sl.min_value = float(hs[0])
			sl.max_value = float(hs[1])
			sl.step = float(hs[2])
			sl.value = float(_val(f))
			sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sl.value_changed.connect(func(v: float) -> void: _put(f, v))
			c = sl
		_line(MK_TITLES.get(f, titles.get(f, f)), c, %Rows)
		if f == "mk_race":
			var say := Label.new()
			say.text = MK_RACE_SAY[clampi(int(_val(f)), 0, 1)]
			say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			say.modulate = Color(1, 1, 1, 0.7)
			%Rows.add_child(say)
	for f: String in SECT[_sect][1]:
		if f == "mk_eye2" and not _val("mk_odd_eyes") or f == "mk_tips" and not _val("mk_tips_on") or f == "mk_legs" and int(_val("mk_socks")) == 0 or f == "mk_scarf" and int(_val("mk_neck")) != 1:
			continue
		%Colors.add_child(_paints(f))
	_fit.call_deferred()

# другая раса: ставит её ушки, глаза и краски, причёска и одежда остаются. Прежние краски помнятся до закрытия окна
func _race(i: int) -> void:
	var was := {}
	for f: String in HeroMaker.RACES[1]:
		was[f] = _val(f)
	_races[int(_val("mk_race"))] = was
	var to := {}
	for f: String in HeroMaker.RACES[1]:
		to[f] = _base.get(f)
	to.merge(_races.get(i, HeroMaker.RACES[i]), true)
	_put_all(to)
	_build.call_deferred()

func _pal(f: String) -> Array:
	var k := "mk_eyes" if f == "mk_eye2" else f
	return MK_DARK[k] if int(_val("mk_race")) == 1 and MK_DARK.has(k) else MK_COLORS[k]

func _names(f: String) -> Array:
	if MK_NAMES.has(f):
		return MK_NAMES[f][clampi(int(_val("mk_sex")), 0, 1)]
	var o := []
	for it: String in String(_prop(f)["hint_string"]).split(","):
		o.append(it.get_slice(":", 0))
	return o

# цвет: готовые краски в ряд и своя
func _paints(f: String) -> Control:
	var v := VBoxContainer.new()
	var lab := Label.new()
	lab.text = MK_TITLES.get(f, f)
	v.add_child(lab)
	var fl := HFlowContainer.new()
	var cp := ColorPickerButton.new()
	for h: String in _pal(f):
		var b := Button.new()
		b.custom_minimum_size = Vector2(28, 28)
		b.set_meta("look_self", false)      # краска — как есть, светлый вид меню её не перекрашивает
		for st: String in ["normal", "hover", "pressed", "focus"]:
			var s := StyleBoxFlat.new()
			s.bg_color = Color(h)
			s.set_corner_radius_all(14)
			s.set_border_width_all(2)
			s.border_color = Color(0.45, 0.47, 0.6, 0.55 if st == "normal" else 1.0)
			b.add_theme_stylebox_override(st, s)
		b.pressed.connect(func() -> void:
			cp.color = Color(h)
			_put(f, Color(h)))
		fl.add_child(b)
	cp.edit_alpha = false
	cp.custom_minimum_size = Vector2(56, 28)
	cp.color = _val(f)
	cp.color_changed.connect(func(c: Color) -> void: _put(f, c))
	fl.add_child(cp)
	v.add_child(fl)
	return v

func _random_mine() -> void:
	var was := _look.duplicate()
	_look = {"doll": HeroMaker.NAME}
	for f: String in ["voice", "figure"]:
		if was.has(f):
			_look[f] = was[f]
	_look["mk_sex"] = randi() % 2
	var dark := int(was.get("mk_race", 0)) == 1      # раса остаётся выбранной
	_look["mk_race"] = 1 if dark else 0
	for s: String in SECT:
		for f: String in SECT[s][0]:
			if f in ["voice", "mk_sex", "mk_race"]:
				continue
			var p := _prop(f)
			var v: Variant
			if int(p["type"]) == TYPE_BOOL:
				v = randf() < (0.7 if f in ["mk_belts", "mk_bracers"] else 0.2)
			elif int(p["type"]) == TYPE_INT:
				var n := _names(f).size()
				v = randi() % n
				if f in ["mk_top", "mk_bottom", "mk_shoes"]:      # одетым
					v = randi_range(1, n - 1)
				elif f == "mk_ears" and (dark or randf() < 0.75):
					v = HeroMaker.RACES[1 if dark else 0]["mk_ears"]
				elif f in ["mk_tail", "mk_extra"] and (randf() < 0.6 or dark and f == "mk_tail"):
					v = 0
				elif f == "mk_eye_shape":      # злодейский взгляд — у тёмных
					v = randi_range(6, 7) if dark else randi() % 6
				elif f == "mk_brow":
					v = [1, 4, 5][randi() % 3] if dark else randi() % 5
			else:
				var hs := String(p["hint_string"]).split(",")      # ближе к середине: крайности — руками
				v = snappedf(clampf(randfn(float(_base.get(f)), (float(hs[1]) - float(hs[0])) * 0.16), float(hs[0]), float(hs[1])), float(hs[2]))
			_look[f] = v
		for f: String in SECT[s][1]:
			var pal := _pal(f)
			_look[f] = Color(String(pal[randi() % pal.size()]))
	if _look["mk_ears"] > 0 and _look["mk_ears"] < 3 and _look["mk_tail"] == 0:      # к ушкам — свой хвост
		_look["mk_tail"] = _look["mk_ears"]
	_build()
	changed.emit(_look.duplicate())

# окна по высоте содержимого; левое не выше экрана (max_height_part) — дальше прокрутка
@export_range(0.3, 1.0, 0.05) var max_height_part := 0.8
func _fit() -> void:
	var sc := get_node_or_null("%Scroll") as ScrollContainer
	var rows := get_node_or_null("%Rows") as Control
	if sc != null and rows != null:
		sc.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, size.y * max_height_part - 160.0)
	for b: String in ["%Box", "%Box2"]:
		var c := get_node_or_null(b) as Control
		if c != null:
			c.size.y = 0.0
			c.reset_size()
	var cl := get_node_or_null("%Colors") as Control
	if cl != null and get_node_or_null("%Box2") != null:
		(get_node("%Box2") as Control).visible = cl.get_child_count() > 0

# контролы показывают текущие значения (без сигналов — иначе каждое значение записалось бы в изменения)
func _sync_controls() -> void:
	for f: String in _ctl.keys():
		var c: Control = _ctl[f]
		var v: Variant = _val(f)
		if c is CheckBox:
			(c as CheckBox).set_pressed_no_signal(bool(v))
		elif c is ColorPickerButton:
			(c as ColorPickerButton).color = v
		elif c is OptionButton and (c as OptionButton).item_count > 0 and (c as OptionButton).get_item_metadata(0) is Dictionary:
			var ob := c as OptionButton
			ob.select(0)
			for i in ob.item_count:
				var m: Dictionary = ob.get_item_metadata(i)
				# своя причёска важнее встроенной: у её пункта есть только own_hair
				if m.keys().all(func(k: String) -> bool: return _val(k) == m[k]):
					ob.select(i)
		elif c is OptionButton:
			(c as OptionButton).select(int(v))
		elif c is HSlider:
			(c as HSlider).set_value_no_signal(float(v))

func _random() -> void:
	if _doll() == HeroMaker.NAME:
		_random_mine()
		return
	# герой картинками (game_config hero_sprites): своя часть сменила бы весь вид на кубики — случайно её не надеваем
	var cfg := load("res://config/game_config.tres") as GameConfig if ResourceLoader.exists("res://config/game_config.tres") else null
	var flat := cfg != null and cfg.hero_spr()
	for f: String in _ctl.keys():
		if f == "voice":   # голос случайно не меняем: он идёт за видом
			continue
		var c: Control = _ctl[f]
		var v: Variant
		if c is OptionButton and (c as OptionButton).get_item_metadata(0) is Dictionary:
			var ob := c as OptionButton
			var pool := range(ob.item_count).filter(func(i: int) -> bool:
				return not flat or not (ob.get_item_metadata(i) as Dictionary).keys().any(func(k: String) -> bool: return k.begins_with("own_") and ob.get_item_metadata(i)[k] != ""))
			var m: Dictionary = ob.get_item_metadata(pool[randi() % pool.size()])
			for k: String in m:
				if _base != null and _base.get(k) == m[k]:
					_look.erase(k)
				else:
					_look[k] = m[k]
			continue
		if c is CheckBox:
			v = randf() < 0.4
		elif c is ColorPickerButton:
			var pal: Array = palettes.get(f, [])
			v = pal[randi() % pal.size()] if not pal.is_empty() else Color.from_hsv(randf(), randf_range(0.25, 0.7), randf_range(0.3, 0.85))
		elif c is OptionButton:
			v = randi() % maxi(1, (c as OptionButton).item_count)
		elif c is HSlider:
			var sl := c as HSlider
			v = snappedf(randf_range(sl.min_value, sl.max_value), sl.step)
			if _prop(f).get("type") == TYPE_INT:
				v = int(v)
		if _base != null and _base.get(f) == v:
			_look.erase(f)
		else:
			_look[f] = v
	_sync_controls()
	changed.emit(_look.duplicate())

func _turn_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = (ev as InputEventMouseButton).pressed
	elif ev is InputEventMouseMotion and _drag:
		turn.emit((ev as InputEventMouseMotion).relative.x * turn_speed)
