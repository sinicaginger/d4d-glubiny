class_name LangEn
extends Translation
## Английский язык игры. Включается в «Настройках» («Язык / Language»), применяет его Game.apply_language().
## Весь код и все настройки остаются на русском: Godot сам спрашивает перевод, когда рисует надпись, кнопку или подсказку.
## Словарь — файлы lang/en/*.json вида "русский текст": "English text". Новый текст = новая строка в любом из них.
## Чего в словаре нет, то остаётся по-русски и ничего не ломает.
## Понимает и составные тексты: "Куплено: %s" подойдёт к «Куплено: Стальной меч.», а «Стальной меч» соберётся из слов.
## Текст, который рисуют сами (draw_string), Godot не переводит: там нужен tr("…").

const DIR := "res://lang/en"
const ADJ := "adjectives.json"   ## прилагательные: пишется одна форма («Стальной»), остальные выводятся сами
const CACHE_MAX := 6000
const LETTERS := "А-Яа-яЁё"
const SPLITS: Array[String] = ["\n", " · ", "  ", ". ", "! ", "? ", "; ", " — ", ": ", ", ", " + ", " / "]

const LOOSE: Array[String] = ["\n", " · ", "  ", ". ", "! ", "? "]   ## отдельные фразы: непереведённая не мешает соседним

var missed := {}            ## чего не нашлось (заполняется, когда keep_missed)
var keep_missed := false

var _exact := {}            # русский → английский, как в файлах
var _low := {}              # то же строчными и без точки на конце
var _tpl := {}              # самое длинное слово шаблона → [шаблоны]
var _tpl_any: Array = []    # шаблоны без целого русского слова
var _cache := {}
var _mx := Mutex.new()
var _cyr := RegEx.create_from_string("[%s]" % LETTERS)
var _word := RegEx.create_from_string("[%s]+(?:-[%s]+)*" % [LETTERS, LETTERS])
var _tags := RegEx.create_from_string("(?s)^((?:\\[[^\\]%s]+\\] ?)*)(.*?)((?:\\[/[^\\]%s]+\\])*)$" % [LETTERS, LETTERS])
var _name := RegEx.create_from_string("^[«\"]?[А-ЯЁ][%s-]*(?: [А-ЯЁ0-9][%s-]*){0,2}[»\"]?$" % [LETTERS, LETTERS])
var _hole := RegEx.create_from_string("%%|%[-+ 0-9.]*[sdf]|\\{\\w+\\}")

func _init() -> void:
	locale = "en"
	for f in ResourceLoader.list_directory(DIR):
		if not f.ends_with(".json"):
			continue
		var js := ResourceLoader.load(DIR.path_join(f), "", ResourceLoader.CACHE_MODE_IGNORE) as JSON
		if js == null or not (js.data is Dictionary):
			push_warning("Словарь %s не читается: проверь запятые и кавычки" % f)
			continue
		for k: String in js.data:
			if f == ADJ:
				_add_adj(k, String(js.data[k]))
			else:
				_add(k, String(js.data[k]))

func _add(ru: String, en: String) -> void:
	if en == "":
		return
	if ru.left(2) in [". ", ", ", "; ", ": "] and en.left(2) == ru.left(2) and ru.length() > 4:   # хвосты, которые код приклеивает к фразе
		_add(ru.substr(2), en.substr(2))
	_exact[ru] = en
	if _hole.search(ru) != null and _add_tpl(ru, en):
		return
	var l := ru.to_lower()
	if not _low.has(l):
		_low[l] = en
	var bare := l.rstrip(".:!?…")
	if bare != l and bare != "" and not _low.has(bare):
		_low[bare] = en.rstrip(".:!?…")

# Стальной → стальная, стальное, стальные (правило то же, что в 05_items.gd _adj)
func _add_adj(ru: String, en: String) -> void:
	_exact[ru] = en
	var w := ru.to_lower()
	var stem := w.left(-2)
	var forms := [w, stem + "ая", stem + "ое", stem + "ые"]
	if w.ends_with("ий"):
		forms = [w, stem + "ая", stem + "яя", stem + "ое", stem + "ее", stem + "ие"]
	for f: String in forms:
		if not _low.has(f):
			_low[f] = en

func _add_tpl(ru: String, en: String) -> bool:
	var re := "(?s)^"
	var kinds: Array[String] = []
	var lit := ""       # всё, кроме подстановок
	var at := 0
	for m in _hole.search_all(ru):
		var part := ru.substr(at, m.get_start() - at)
		re += _esc(part)
		lit += part
		at = m.get_end()
		var h := m.get_string()
		if h == "%%":
			re += "%"
			lit += "%"
			continue
		lit += "\u0001"
		kinds.append(h)
		if h.ends_with("d"):
			re += "([-+−]?\\d+)"
		elif h.ends_with("f"):
			re += "([-+−]?\\d+(?:\\.\\d+)?)"
		else:
			re += "(.*?)" + ("\\s*" if h.begins_with("%-") else "")
	if kinds.is_empty():
		return false
	re += _esc(ru.substr(at)) + "$"
	lit += ru.substr(at)
	if _cyr.search(lit) == null:
		return true   # одни знаки: переводятся сами подстановки
	var best := ""
	for m in _word.search_all(lit):
		var a := m.get_start()
		var b := m.get_end()
		if (a > 0 and lit[a - 1] == "\u0001") or (b < lit.length() and lit[b] == "\u0001"):
			continue   # слово приклеено к подстановке, целиком его в тексте может не быть
		if m.get_string().length() > best.length():
			best = m.get_string()
	var t := {"re": RegEx.create_from_string(re), "en": en, "kinds": kinds, "n": lit.length()}
	if best == "":
		_tpl_any.append(t)
	else:
		if not _tpl.has(best):
			_tpl[best] = []
		(_tpl[best] as Array).append(t)
	return true

func _esc(s: String) -> String:
	var out := ""
	for ch in s:
		out += "\\" + ch if ch in "\\^$.|?*+()[]{}-#" else ch
	return out

func _get_message(src: StringName, _context: StringName) -> StringName:
	var s := String(src)
	if _cyr.search(s) == null:
		return &""
	_mx.lock()
	var got: Variant = _cache.get(src)
	_mx.unlock()
	if got != null:
		return got
	var out := StringName(translate_text(s))
	_mx.lock()
	if _cache.size() > CACHE_MAX:
		_cache.clear()
	_cache[src] = out
	if keep_missed and (out == &"" or _cyr.search(String(out)) != null):
		missed[s] = String(out)
	_mx.unlock()
	return out

func _get_plural_message(src: StringName, plural: StringName, n: int, context: StringName) -> StringName:
	return _get_message(src if n == 1 else plural, context)

## перевод любого текста игры; "" — перевода нет, показывать как есть
func translate_text(s: String, deep := 0) -> String:
	if _exact.has(s):
		return _exact[s]
	if deep > 8:
		return ""
	var core := s.strip_edges()
	if core != s:   # пробелы и переводы строк по краям вернём на место
		var t := translate_text(core, deep + 1)
		if t == "":
			return ""
		var at := s.find(core)
		return s.left(at) + t + s.substr(at + core.length())
	var c := _cased(s)
	if c != "":
		return c
	c = _by_tpl(s, deep)
	if c != "":
		return c
	if s.length() > 2 and s[0] == "«" and s[-1] == "»" and s.count("«") == s.count("»") and (s.count("«") == 1 or s.find("«", 1) < s.find("»")):
		c = translate_text(s.substr(1, s.length() - 2), deep + 1)
		return "“" + c + "”" if c != "" else ""
	var tag := _tags.search(s)   # [i]…[/i], «[E] …»
	if tag != null and tag.get_string(2) != s and not tag.get_string(2).contains("[/"):
		c = translate_text(tag.get_string(2), deep + 1)
		if c != "":
			return tag.get_string(1) + c + tag.get_string(3)
	for sep in SPLITS:
		if s.contains(sep):
			c = _by_parts(s, sep, deep)
			if c != "":
				return c
	return _by_words(s)

# то же слово другими буквами: «меч», «Меч», «МЕЧ»
func _cased(s: String) -> String:
	var en: String = _low.get(s.to_lower(), "")
	if en == "":
		return ""
	if s.length() > 1 and s == s.to_upper():
		return en.to_upper()
	if s[0] != s[0].to_upper():
		return en.to_lower() if en == en.capitalize() or en.substr(1) == en.substr(1).to_lower() else en
	return en[0].to_upper() + en.substr(1)

func _by_tpl(s: String, deep: int) -> String:
	var found: Array = _tpl_any.duplicate()
	var seen := {}
	for m in _word.search_all(s):
		var w := m.get_string()
		if _tpl.has(w) and not seen.has(w):
			seen[w] = true
			found.append_array(_tpl[w])
	if found.is_empty():
		return ""
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["n"] > b["n"])
	for t: Dictionary in found:
		var m := (t["re"] as RegEx).search(s)
		if m == null:
			continue
		var args: Array[String] = []
		for i in (t["kinds"] as Array).size():
			var a := m.get_string(i + 1)
			var e := a if _cyr.search(a) == null else translate_text(a, deep + 1)
			if e == "" and a != "":
				if _name.search(a) == null:
					break
				e = a   # чьё-то имя: остаётся как есть
			args.append(e)
		if args.size() == (t["kinds"] as Array).size():
			return _fill(t["en"], t["kinds"], args)
	return ""

func _fill(en: String, kinds: Array, args: Array[String]) -> String:
	var out := ""
	var at := 0
	var i := 0
	for m in _hole.search_all(en):
		out += en.substr(at, m.get_start() - at)
		at = m.get_end()
		var h := m.get_string()
		if h == "%%":
			out += "%"
		elif h.begins_with("{"):
			var k := kinds.find(h)
			out += args[k] if k >= 0 else h
		else:
			out += args[i] if i < args.size() else ""
			i += 1
	return out + en.substr(at)

func _by_parts(s: String, sep: String, deep: int) -> String:
	var loose := sep in LOOSE
	var parts := s.split(sep)
	var out := PackedStringArray()
	var got := 0     # сколько букв перевелось и сколько осталось
	var left := 0
	var i := 0
	while i < parts.size():
		var p := parts[i]
		var t := ""
		var n := 1
		if _cyr.search(p) == null:
			out.append(p)
			i += 1
			continue
		if parts.size() - i > 1 and parts.size() < 9:   # несколько фраз могли быть записаны одной строкой
			for k in range(parts.size() - i - (1 if i == 0 else 0), 1, -1):
				p = sep.join(parts.slice(i, i + k))
				t = _whole(p, deep + 1)
				if t != "":
					n = k
					break
				p = parts[i]
		if t == "":
			t = translate_text(p, deep + 1)
		if t == "":
			if not loose and _name.search(p.strip_edges()) == null:
				return ""
			t = p
			left += p.length()
		else:
			got += p.length()
		out.append(t)
		i += n
	return sep.join(out) if got > 0 and (got >= left or not loose or sep == "\n") else ""

func _whole(s: String, deep: int) -> String:
	if _exact.has(s):
		return _exact[s]
	var c := _cased(s)
	return c if c != "" else _by_tpl(s, deep)

# «стальной меч», «✓ Полено ×3»: собираем из известных слов, самые длинные куски вперёд. Хоть одно слово неизвестно — не трогаем
func _by_words(s: String) -> String:
	var ws := _word.search_all(s)
	if ws.size() > 12:
		return ""
	var out := ""
	var at := 0
	var i := 0
	while i < ws.size():
		var done := false
		for j in range(ws.size() - 1, i - 1, -1):
			var a := ws[i].get_start()
			var t := _cased(s.substr(a, ws[j].get_end() - a))
			if t != "":
				out += s.substr(at, a - at) + t
				at = ws[j].get_end()
				i = j + 1
				done = true
				break
		if not done:
			return ""
	return (out + s.substr(at)).replace("«", "“").replace("»", "”")
