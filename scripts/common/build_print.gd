class_name BuildPrint
# ОТПЕЧАТОК ПОСТРОЙКИ МИРА: когда готовый мир с диска (world_cache.gd) ещё годится, а когда его пора считать заново.
# Игра обновляется по нескольку раз в день, и почти все правки мира не касаются: иконки, небо, скалы на вид, звери.
# Поэтому сравниваются не файлы целиком, а только функции, до которых этап постройки на самом деле доходит:
# от главной функции этапа — ко всем, кого она зовёт, и так до конца. Комментарии не считаются.
# Из настроек берутся только поля, которые эти функции читают. Помнить ни о чём не нужно: поменялась функция — этап посчитается заново.

const SHAPE := 1   # поправка от руки: форма мира стала другой из-за того, чего отсюда не видно (новая версия данных, другой автозагрузчик)

# этап → с каких функций начинается
const ROOTS := {
	"land": ["_gen_surface_map"],
	"reach": ["_surf_reach_fill"],
	"caves": ["_surf_cave_entrances"],
	"roads": ["_surf_roads", "_highway_dist"],
}
# сюда не заходим: это хранение самих этапов и то, что только рисует вход в пещеру (места входов от этого не меняются)
const SKIP := ["_stage", "_stage_check", "_stage_input", "_stage_rng", "_cave_roof", "_cave_skin_normals", "_cave_dark", "_tbox", "_shade", "_surf_col",
	"_vox_begin", "_vox_box", "_vox_blob", "_vox_flush", "_rl_as", "_rl_part", "_static_box", "_label3d", "_light_at"]
const DIR := "res://scripts/dungeon"
const DEFS := ["world_def", "zone_def", "surface_biome_def", "road_def", "skyway_def"]

static var _code := {}    # этап → отпечаток функций
static var _words := {}   # этап → {поле настроек: true}
static var _task := -1

## посчитать заранее, пока человек в меню
static func warm() -> void:
	if _task < 0 and _code.is_empty():
		_task = WorkerThreadPool.add_task(_make, false, "build_print")

static func _ready() -> void:
	warm()
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

static func code(stage: String) -> String:
	_ready()
	return _code[stage]

## читает ли этап такое поле настроек
static func reads(stage: String, field: String) -> bool:
	_ready()
	return _words[stage].is_empty() or _words[stage].has(field)

static func _make() -> void:
	var parts := {}   # имя → [тексты: у функции с заменой в другом файле их несколько]
	var funcs := {}
	var whole := ""
	var head := RegEx.create_from_string("^(?:@\\w+(?:\\([^)]*\\))?\\s+)*(?:static\\s+)?(func|var|const|enum|class)\\s+(\\w+)")
	var fs := Array(DirAccess.get_files_at(DIR))
	fs.sort()
	for f: String in fs:
		if f.get_extension() == "gdc":   # собранная игра: текста скриптов в ней нет, сравниваем файлы целиком
			whole += FileAccess.get_md5(DIR.path_join(f))
		if f.get_extension() != "gd":
			continue
		var cur := ""
		var txt := PackedStringArray()
		for l: String in FileAccess.get_file_as_string(DIR.path_join(f)).split("\n"):
			if l.contains("#"):
				l = _bare(l)
			l = l.strip_edges(false, true)
			if l == "":
				continue
			if not l[0] in ["\t", " ", ")", "]", "}"]:
				_put(parts, cur, txt)
				txt = PackedStringArray()
				var m := head.search(l)
				cur = m.get_string(2) if m != null else ""
				if m != null and m.get_string(1) == "func":
					funcs[cur] = true
			txt.append(l)
		_put(parts, cur, txt)
	for f: String in DEFS:   # значения по умолчанию видны и так; здесь — только сами способы хранения
		if FileAccess.file_exists("res://scripts/config/" + f + ".gdc"):
			whole += FileAccess.get_md5("res://scripts/config/" + f + ".gdc")
	var word := RegEx.create_from_string("([.\\w]?)\\b([A-Za-z_]\\w*)(\\s*\\()?")
	for stage: String in ROOTS:
		if parts.is_empty():
			_words[stage] = {}
			_code[stage] = (whole + str(SHAPE)).md5_text()
			continue
		var seen := {}
		var todo: Array = ROOTS[stage].duplicate()
		var words := {}
		while not todo.is_empty():
			var n: String = todo.pop_back()
			if seen.has(n) or n in SKIP or not parts.has(n):
				continue
			seen[n] = true
			for t: String in parts[n]:
				for m: RegExMatch in word.search_all(t):
					var w := m.get_string(2)
					words[w] = true
					# имя после точки — чужое; имя без «_» и без скобок, если это функция, — просто переменная с тем же именем
					if m.get_string(1) != "." and parts.has(w) and (w[0] == "_" or m.get_string(3) != "" or not funcs.has(w)):
						todo.append(w)
		var names := seen.keys()
		names.sort()
		var all := PackedStringArray([str(SHAPE)])
		for n: String in names:
			all.append_array(PackedStringArray(parts[n]))
		_words[stage] = words
		_code[stage] = "\n".join(all).md5_text()

static func _put(parts: Dictionary, n: String, txt: PackedStringArray) -> void:
	if n != "":
		if not parts.has(n):
			parts[n] = []
		parts[n].append("\n".join(txt))

# строка без комментария; «#» внутри кавычек — не комментарий
static func _bare(l: String) -> String:
	var q := ""
	var i := 0
	while i < l.length():
		var c := l[i]
		if q != "":
			if c == "\\":
				i += 1
			elif c == q:
				q = ""
		elif c == "\"" or c == "'":
			q = c
		elif c == "#":
			return l.substr(0, i)
		i += 1
	return l
