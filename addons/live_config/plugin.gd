@tool
extends EditorPlugin
# Ctrl+S сохраняет открытую сцену, а ресурсы вроде config/world.tres или config/day_cycle.tres ни в одной
# сцене не открыты — их правки остаются только в памяти редактора, и игра их не видит.
# Этот плагин раз в полсекунды сравнивает открытые в редакторе ресурсы из config/ с тем, что было,
# и если что-то поменяли (в том числе вложенный ресурс — фазу суток, биом внутри world.tres) — сохраняет файл.
# Работает и когда игра запущена (она подхватит правку сама), и когда нет.

var _snap := {}       # путь файла → отпечаток значений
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
		if _snap.has(path) and String(_snap[path]) != sig:
			ResourceSaver.save(r, path)
		_snap[path] = sig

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
