@tool
extends EditorPlugin
# Ctrl+S сохраняет открытую сцену, а ресурсы вроде config/world.tres или config/day_cycle.tres ни в одной
# сцене не открыты — их правки остаются только в памяти редактора, и игра их не видит.
# Этот плагин примерно раз в секунду сравнивает открытые в редакторе ресурсы из config/ с тем, что было,
# и если что-то поменяли (в том числе вложенный ресурс — фазу суток, биом внутри world.tres) — сохраняет файл.
# Работает и когда игра запущена (она подхватит правку сама), и когда нет.
# И наоборот: файл поменяла игра («Пульт» → «Записать в файлы») — новые значения сразу видны в инспекторе,
# и следующая правка здесь не затрёт их старыми.

var _snap := {}       # путь файла → отпечаток значений
var _mt := {}         # путь файла → время файла, которое редактор уже видел
var _shapes := {}     # путь файла → {скрипт: его поля по порядку}
var _calm := {}       # путь файла → сколько проверок подряд ещё не сохранять
var _files: PackedStringArray = []
var _t := 0.0
var _scan_t := 0.0
var _at := 0             # до какого файла дошла проверка
var _away := false       # редактор не активен: ты в игре или в другой программе
var _last := false       # проверить всё ещё раз и отдыхать

# Файлов сотни, и проверить их все — около 0,1 с. Поэтому за раз — не дольше SLICE, а пока редактор не активен,
# проверок нет совсем: править в нём некому, а процессор нужен игре. Вернулась в редактор — проверка сразу.
const SLICE := 3000      # мкс
const AWAY_SLEEP := 300000   # пока идёт игра, а редактор не активен, он перерисовывается не чаще 3 раз в секунду (обычно 10)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_away = true
		_last = true     # правка могла быть сделана за миг до этого
		_at = 0
		_t = 0.0
		_doze.call_deferred()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_away = false    # частоту редактор возвращает сам
		_last = false
		_at = 0
		_t = 0.0
		_scan_t = 0.0

func _doze() -> void:
	if _away and EditorInterface.is_playing_scene():
		OS.low_processor_usage_mode_sleep_usec = maxi(OS.low_processor_usage_mode_sleep_usec, AWAY_SLEEP)

func _process(delta: float) -> void:
	_t -= delta
	_scan_t -= delta
	if _t > 0.0 or (_away and not _last):
		return
	if _at == 0 and _scan_t <= 0.0:
		_scan_t = 10.0
		_files = PackedStringArray()
		_scan("res://config")
	var t0 := Time.get_ticks_usec()
	while _at < _files.size():
		_check(_files[_at])
		_at += 1
		if not _last and Time.get_ticks_usec() - t0 > SLICE:
			return
	_at = 0
	_t = 0.5
	if _away:
		_last = false
		_doze()

func _check(path: String) -> void:
	if not ResourceLoader.has_cached(path):
		return
	var r := load(path)   # из кэша редактора — тот самый, что правится в инспекторе
	if r == null:
		return
	var sig := _sig(r, path, 0)
	var mt := FileAccess.get_modified_time(path)
	# в скрипт добавили или убрали поле (пришло из Git): редактор на ходу сдвигает значения на соседние поля.
	# Такое не сохраняем, а берём с диска
	var shape := {}
	_shape(r, path, 0, shape)
	var old: Dictionary = _shapes.get(path, {})
	for k: String in shape:
		if old.has(k) and old[k] != shape[k]:
			_calm[path] = 8
	_shapes[path] = shape
	if int(_calm.get(path, 0)) > 0:
		_calm[path] = int(_calm[path]) - 1
		_pull(r, path)
		_mt[path] = mt
		_snap[path] = _sig(r, path, 0)
		return
	if _snap.has(path) and String(_snap[path]) != sig:
		_no_nulls(r)
		sig = _sig(r, path, 0)
		ResourceSaver.save(r, path)
		mt = FileAccess.get_modified_time(path)
	elif _mt.has(path) and mt != int(_mt[path]) and _pull(r, path):
		sig = _sig(r, path, 0)
	_mt[path] = mt
	_snap[path] = sig

# какие поля у ресурса и вложенных в него: по скриптам
func _shape(r: Resource, file: String, depth: int, out: Dictionary) -> void:
	var sc := r.get_script() as Script
	if sc == null or depth > 6:
		return
	if not out.has(sc.resource_path):
		var names := PackedStringArray()
		for p: Dictionary in sc.get_script_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_STORAGE:
				names.append(String(p["name"]))
		out[sc.resource_path] = names
	for p: Dictionary in r.get_property_list():
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var v: Variant = r.get(String(p["name"]))
		for it: Variant in (v if v is Array else [v]):
			if it is Resource and ((it as Resource).resource_path == "" or (it as Resource).resource_path.begins_with(file + "::")):
				_shape(it, file, depth + 1, out)

# файл изменился на диске (игра, Git): новые значения — в открытый ресурс, чтобы следующая правка не вернула старые
func _pull(r: Resource, path: String) -> bool:
	var fresh := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if fresh == null or fresh.get_script() != r.get_script():
		return false
	var any := false
	for p: Dictionary in r.get_property_list():
		var nm := String(p["name"])
		# у ресурса без скрипта (surface_env.tres — Environment) все поля свои, движка
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE or r.get_script() == null and nm != "script" and not nm.begins_with("resource_")):
			continue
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
