@tool
class_name FileWatch
extends RefCounted
## ОТПЕЧАТКИ ФАЙЛОВ НАСТРОЕК В ФОНЕ. Запущенная из редактора игра раз в секунду смотрит, не сохранили ли что-нибудь в config.
## Таких проверок десятки, и раньше каждая сама читала файлы с диска посреди кадра: раз в секунду — рывок.
## Теперь диск читает фоновый поток, а проверки берут готовое. Правка приходит в игру самое большее на секунду позже.
## Правило: в проверке, которая идёт сама по таймеру, — FileWatch, а не FileAccess. Спросить можно только из главного потока.
## Первый раз о файле или папке читается сразу, дальше — из памяти.

const EVERY := 700   # мс между обходами

static var _md := {}      # файл → md5
static var _tm := {}      # файл → время правки
static var _ls := {}      # папка → файлы
static var _task := -1
static var _got := []     # что принёс поток: [номер обхода, md5, время, папки]
static var _turn := 0     # забыли всё (forget) — старый обход не в счёт
static var _next := 0

static func md5(path: String) -> String:
	_beat()
	if not _md.has(path):
		_md[path] = FileAccess.get_md5(path)
	return _md[path]

static func time(path: String) -> int:
	_beat()
	if not _tm.has(path):
		_tm[path] = _time(path)
	return _tm[path]

static func files(dir: String) -> PackedStringArray:
	_beat()
	if not _ls.has(dir):
		_ls[dir] = _files(dir)
	return _ls[dir]

## все .tres и .tscn папки по алфавиту, с путями (как Game._list_res)
static func res(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in files(dir):
		var n := f.trim_suffix(".remap")
		if n.ends_with(".tres") or n.ends_with(".tscn"):
			out.append(dir.path_join(n))
	out.sort()
	return out

## игра сама только что записала файлы: в следующий раз прочитать с диска
static func forget() -> void:
	_turn += 1
	_md.clear()
	_tm.clear()
	_ls.clear()

static func _time(path: String) -> int:
	return FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0

static func _files(dir: String) -> PackedStringArray:
	return DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()

static func _beat() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_next = Time.get_ticks_msec() + EVERY
		if int(_got[0]) == _turn:
			_md.merge(_got[1], true)
			_tm.merge(_got[2], true)
			_ls.merge(_got[3], true)
		return
	if Time.get_ticks_msec() < _next:
		return
	var a := [_turn, _md.keys(), _tm.keys(), _ls.keys()]
	_task = WorkerThreadPool.add_task(func() -> void:
		var out := [a[0], {}, {}, {}]
		for p: String in a[1]:
			out[1][p] = FileAccess.get_md5(p)
		for p: String in a[2]:
			out[2][p] = _time(p)
		for p: String in a[3]:
			out[3][p] = _files(p)
		_got = out, false, "файлы настроек")
