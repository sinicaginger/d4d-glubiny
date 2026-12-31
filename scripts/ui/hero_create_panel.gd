extends Control
## Создание героя (scenes/ui/hero_create_panel.tscn): герой по центру на фоне домашней зоны (камеру ставит игра),
## слева — имя и форма (причёска, галочки, ползунки), справа — цвета (узел %Colors; убери его — всё уйдёт влево). Строки строятся сами по полям HeroLookDef из списка fields:
## да/нет — галочка, цвет — палитра, список — выпадающий список, число — ползунок.
## Свои части из MagicaVoxel (models/hero/<папка>/*.vox, см. ЧАСТИ_ГЕРОЯ.md) попадают в списки сами: причёски — в «Причёска»
## после встроенных, остальные — отдельными строками; строки нет, пока в папке нет файлов.
## Добавить поле — впиши имя свойства из scripts/config/hero_look_def.gd в fields (и подпись в titles).
## Внешний вид окна и кнопок правится в сцене; узлы ищутся по %Имени.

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

var _base: Resource                       # config/hero_look.tres — от него считаются изменения
var _look := {}
var _ctl := {}                            # поле → контрол
var _drag := false

func _ready() -> void:
	%Go.pressed.connect(func() -> void: done.emit(_look.duplicate(), String(%Name.text).strip_edges()))
	%Random.pressed.connect(_random)
	%Reset.pressed.connect(func() -> void:
		_look.clear()
		_sync_controls()
		changed.emit(_look.duplicate()))
	%Turn.gui_input.connect(_turn_input)

## base — HeroLookDef (config/hero_look.tres), look — уже выбранные изменения, cls_name — подпись класса
func open(base: Resource, look: Dictionary, hero_name: String, cls_name: String) -> void:
	_base = base
	_look = look.duplicate()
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
				c.queue_free()
	_ctl.clear()
	for f: String in fields:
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
