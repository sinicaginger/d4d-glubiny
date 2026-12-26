class_name WorldCache
# ГОТОВЫЙ МИР НА ДИСКЕ: рельеф, места пещер и дороги, посчитанные при первом входе, лежат в user://world_cache/<мир>.bin.
# В следующий раз они читаются оттуда, а не считаются заново (кто зовёт — _stage в 07f_surface.gd).
# Файл не сохранение: его можно удалить, мир посчитается снова и выйдет тем же.
# key — отпечаток всего, от чего зависит счёт; не совпал — файла как будто нет

const DIR := "user://world_cache"
const VERSION := 4      # поменялся вид самого файла — прибавить единицу
const KEEP := 4         # для скольких миров хранить: большой мир занимает десятки мегабайт
const BLOCK := 1024     # байт: такими кусками хранится, что изменилось в большой карте

static var _task := -1  # запись идёт в фоне, пока игра уже началась

static func path_of(slot: String) -> String:
	return DIR.path_join(slot + ".bin")

static func forget(slot: String) -> void:
	wait()
	if FileAccess.file_exists(path_of(slot)):
		DirAccess.remove_absolute(path_of(slot))

static func wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

## что лежит для этого мира; {} — ничего или посчитано по другим настройкам
static func read(slot: String, key: String) -> Dictionary:
	wait()
	if not FileAccess.file_exists(path_of(slot)):
		return {}
	var f := FileAccess.open_compressed(path_of(slot), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or f.get_32() != VERSION or f.get_pascal_string() != key:
		return {}
	var v: Variant = f.get_var()
	# последнее слово дописывается в самом конце: нет его — файл оборван
	if f.get_pascal_string() != "end" or not (v is Dictionary):
		return {}
	return v

## записать в фоне. data больше никто не должен менять
static func write(slot: String, key: String, data: Dictionary) -> void:
	wait()
	_task = WorkerThreadPool.add_task(_write.bind(slot, key, data), false, "world_cache")

static func _write(slot: String, key: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var tmp := path_of(slot) + ".tmp"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_32(VERSION)
	f.store_pascal_string(key)
	data["roads"]["surf_hm"] = diff(data["land"]["surf_hm"], data["roads"]["surf_hm"])
	f.store_var(data)
	f.store_pascal_string("end")
	f.close()
	DirAccess.rename_absolute(tmp, path_of(slot))   # целиком или никак: игру могли закрыть посреди записи
	_trim()

# давно не нужные — долой
static func _trim() -> void:
	var fs := Array(DirAccess.get_files_at(DIR)).filter(func(n: String) -> bool: return n.ends_with(".bin"))
	fs.sort_custom(func(a: String, b: String) -> bool:
		return FileAccess.get_modified_time(DIR.path_join(a)) > FileAccess.get_modified_time(DIR.path_join(b)))
	for n: String in fs.slice(KEEP):
		DirAccess.remove_absolute(DIR.path_join(n))

# ───── РАЗНИЦА ДВУХ КАРТ ─────
# Высоты до дорог и после них отличаются только у дорог: вторую карту незачем хранить целиком

## [сколько байт взять из первой, байты второй, сколько снова из первой, …]
static func diff(a: PackedFloat32Array, b: PackedFloat32Array) -> Array:
	var x := a.to_byte_array()
	var y := b.to_byte_array()
	var out := []
	var from := 0
	var same := true
	for i in range(0, y.size(), BLOCK):
		var eq := x.slice(i, i + BLOCK) == y.slice(i, i + BLOCK)
		if eq != same:
			out.append(i - from if same else y.slice(from, i))
			from = i
			same = eq
	out.append(y.size() - from if same else y.slice(from))
	return out

static func patch(a: PackedFloat32Array, d: Array) -> PackedFloat32Array:
	var x := a.to_byte_array()
	var out := PackedByteArray()
	for part: Variant in d:
		if part is int:
			out.append_array(x.slice(out.size(), out.size() + int(part)))
		else:
			out.append_array(part)
	return out.to_float32_array()
