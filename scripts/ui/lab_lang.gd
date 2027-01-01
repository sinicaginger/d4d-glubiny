## Английское имя под русским в пульте (P): страница «★ Названия мест» и поля «название» на страницах файлов.
## Пишет в словарь lang/en: где такая строка уже есть — там её и меняет, новые имена складывает в names.json.
## Имя в игре одно, русское; английское находится по нему. Поэтому переименовала русское — английское переходит к новому имени само.

const DIR := "res://lang/en"
const NEW := DIR + "/names.json"
const PLAIN := ["title", "name"]   # эти поля показываем с английским и на страницах файлов

static var _dict := {}      # русский → английский, как сейчас в файлах

static func files() -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".json") and f != LangEn.ADJ:
			out.append(DIR.path_join(f))
	return out

static func read(path: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	return d if d is Dictionary else {}

static func forget() -> void:
	_dict = {}

static func known(ru: String) -> String:
	if _dict.is_empty():
		for f in files():
			_dict.merge(read(f), true)
	return _dict.get(ru.strip_edges(), "")

# есть ли у поля английская строка
static func has(w: Node, path: String, p: Dictionary) -> bool:
	if not path.begins_with("res://config/") or not int(p["type"]) in [TYPE_STRING, TYPE_PACKED_STRING_ARRAY, TYPE_ARRAY] or int(p["hint"]) == PROPERTY_HINT_ENUM:
		return false
	if int(p["type"]) == TYPE_ARRAY and not (w.val(path, p["name"]) as Array).is_typed():
		return false
	if int(p["type"]) == TYPE_ARRAY and (w.val(path, p["name"]) as Array).get_typed_builtin() != TYPE_STRING:
		return false
	return String(p["name"]) in PLAIN or w.owner_of(path, p["name"]) == "names"

static func _lines(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is String:
		out.append(v)
	elif v != null:
		for s: String in v:
			out.append(s)
	return out

# что стоит в английской строке: напечатанное, из словаря или, если русское только что переименовали, прежнее
static func now(w: Node, path: String, nm: String) -> Array[String]:
	if w.en.has(path + "|" + nm):
		return w.en[path + "|" + nm]
	var ru := _lines(w.val(path, nm))
	var was := _lines(w._file_val(path, nm))
	var out: Array[String] = []
	for i in ru.size():
		var t := known(ru[i])
		out.append(t if t != "" or was.size() != ru.size() else known(was[i]))
	return out

static func row(w: Node, path: String, nm: String) -> Control:
	var many: bool = not w.val(path, nm) is String
	var box: BoxContainer = HBoxContainer.new() if not many else VBoxContainer.new()
	var l: Label = w.ui._label("По-английски" + (", строка под строкой" if many else ""), 13)
	box.add_child(l)
	var e: Control = TextEdit.new() if many else LineEdit.new()
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if many:
		(e as TextEdit).custom_minimum_size.y = 74
	e.set("placeholder_text", "перевода нет, будет по-русски")
	box.add_child(e)
	var show := func() -> void:
		e.set("text", "\n".join(now(w, path, nm)))
		l.modulate = Color(1.0, 0.85, 0.45) if w.en.has(path + "|" + nm) else Color(1, 1, 1, 0.6)
	var typed := func() -> void:
		var v: Array[String] = []
		for s in String(e.get("text")).split("\n"):
			v.append(s.strip_edges())
		var k := path + "|" + nm
		w.en.erase(k)
		if v != now(w, path, nm):
			w.en[k] = v
		l.modulate = Color(1.0, 0.85, 0.45) if w.en.has(k) else Color(1, 1, 1, 0.6)
		w.count()
	if many:
		(e as TextEdit).text_changed.connect(typed)
	else:
		(e as LineEdit).text_changed.connect(func(_t: String) -> void: typed.call())
	box.set_meta("show", show)
	show.call()
	return box

# что записать: русское имя → английское ("" — убрать перевод). Звать до записи самих файлов: там ещё видно прежние имена
static func changes(w: Node) -> Dictionary:
	var out := {}
	var keys := {}
	for k: String in w.en:
		keys[k] = true
	for path: String in w.pend:
		for nm: String in w.pend[path]:
			var p: Dictionary = w._prop(path, nm)
			if not p.is_empty() and has(w, path, p):
				keys[path + "|" + nm] = true
	for k: String in keys:
		var path := k.get_slice("|", 0)
		var nm := k.get_slice("|", 1)
		var ru := _lines(w.val(path, nm))
		var en := now(w, path, nm)
		for i in ru.size():
			var r := ru[i].strip_edges()
			var t := en[i] if i < en.size() else ""
			if r != "" and t != known(r):
				out[r] = t
	return out

# записать в словарь. Ответ — прежние тексты файлов для «Отменить» (null — файла не было); "" в ключе — не вышло
static func write(w: Node, ch: Dictionary) -> Dictionary:
	var before := {}
	var left := ch.duplicate()
	for f in files() + [NEW]:
		if before.has(f):
			continue
		var d := read(f)
		var hit := false
		for ru: String in ch:
			if d.has(ru) or f == NEW and left.has(ru) and ch[ru] != "":
				hit = true
				left.erase(ru)
				if ch[ru] == "":
					d.erase(ru)
				else:
					d[ru] = ch[ru]
		if not hit:
			continue
		var was: Variant = FileAccess.get_file_as_string(f) if FileAccess.file_exists(f) else null
		if not w._store(f, JSON.stringify(d, "\t", false)):
			before[""] = f
			continue
		before[f] = was
	return before
