@tool
extends EditorPlugin
# Ctrl+S сохраняет открытую сцену, а ресурсы вроде config/world.tres или config/day_cycle.tres ни в одной
# сцене не открыты — их правки остаются только в памяти редактора, и игра их не видит.
# Этот плагин раз в полсекунды сравнивает открытые в редакторе ресурсы из config/ с тем, что было,
# и если что-то поменяли (в том числе вложенный ресурс — фазу суток, биом внутри world.tres) — сохраняет файл.
# Работает и когда игра запущена (она подхватит правку сама), и когда нет.
# И наоборот: файл поменяла игра («Пульт» → «Записать в файлы») — новые значения сразу видны в инспекторе,
# и следующая правка здесь не затрёт их старыми.

var _snap := {}       # путь файла → отпечаток значений
var _mt := {}         # путь файла → время файла, которое редактор уже видел
var _files: PackedStringArray = []
var _t := 0.0
var _scan_t := 0.0

func _process(delta: float) -> void:
	_t -= delta
	_scan_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if _scan_t <= 0.0:
		_scan_t = 10.0
		_files = PackedStringArray()
		_scan("res://config")
	for path: String in _files:
		if not ResourceLoader.has_cached(path):
			continue
		var r := load(path)   # из кэша редактора — тот самый, что правится в инспекторе
		if r == null:
			continue
		var sig := _sig(r, path, 0)
		var mt := FileAccess.get_modified_time(path)
		if _snap.has(path) and String(_snap[path]) != sig:
			_no_nulls(r)
			sig = _sig(r, path, 0)
			ResourceSaver.save(r, path)
			mt = FileAccess.get_modified_time(path)
		elif _mt.has(path) and mt != int(_mt[path]) and _pull(r, path):
			sig = _sig(r, path, 0)
		_mt[path] = mt
		_snap[path] = sig

# файл изменился на диске (игра, Git): новые значения — в открытый ресурс, чтобы следующая правка не вернула старые
func _pull(r: Resource, path: String) -> bool:
	var fresh := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if fresh == null or fresh.get_script() != r.get_script():
		return false
	var any := false
	for p: Dictionary in r.get_property_list():
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var nm := String(p["name"])
		if _val(r.get(nm), path, 0) != _val(fresh.get(nm), path, 0):
			r.set(nm, fresh.get(nm))
			any = true
	if any:
		r.emit_changed()
		r.notify_property_list_changed()
	return any

# после правки скрипта редактор иногда держит вместо числа или цвета пустоту и пишет в файл «поле = null» —
# возвращаем исходное значение из скрипта (пустые картинки и ресурсы не трогаем: там пусто — это нормально)
func _no_nulls(r: Resource) -> void:
	var sc := r.get_script() as Script
	if sc == null:
		return
	for p: Dictionary in sc.get_script_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_STORAGE and not int(p["type"]) in [TYPE_NIL, TYPE_OBJECT] and r.get(p["name"]) == null:
			r.set(p["name"], sc.get_property_default_value(p["name"]))

func _scan(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".tres"):
			_files.append(dir + "/" + f)
	for sub in d.get_directories():
		_scan(dir + "/" + sub)

# значения всех сохраняемых полей; вложенные (в этом же файле) ресурсы — тоже, внешние — только путь
func _sig(r: Resource, file: String, depth: int) -> String:
	if depth > 6:
		return ""
	var out := ""
	for p: Dictionary in r.get_property_list():
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE):
			continue
		var nm := String(p["name"])
		if nm == "script" or nm == "resource_path" or nm == "resource_local_to_scene" or nm == "resource_name":
			continue
		out += nm + "=" + _val(r.get(nm), file, depth) + ";"
	return out

func _val(v: Variant, file: String, depth: int) -> String:
	if v is Resource:
		var rp := (v as Resource).resource_path
		if rp == "" or rp.begins_with(file + "::"):
			return "{" + _sig(v, file, depth + 1) + "}"
		return rp
	if v is Array:
		var s := "["
		for it: Variant in v:
			s += _val(it, file, depth) + ","
		return s + "]"
	return var_to_str(v)
