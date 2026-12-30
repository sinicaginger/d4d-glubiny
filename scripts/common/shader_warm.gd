class_name ShaderWarm
extends RefCounted
## РИСУНОК ВЕЩЕЙ — ЗАРАНЕЕ. Видеокарта готовит каждый шейдер, когда вещь с ним впервые попала в кадр, и кадр её ждёт: рывок
## (звёзды на закате, блик парирования в первой драке, первый огонёк, ледяной замок). Здесь вещи по одной, вскоре после входа
## в мир, ненадолго ставятся крошечными за спиной камеры: в кадр они не попадают, и всё готовится в фоне.
## Шейдеры держим навсегда: движок забывает готовое, как только исчезла последняя вещь с этим шейдером.
## Новый эффект со своим шейдером: код — через ShaderWarm.shader(), а сам эффект — строкой в _fx_list() (12b3_night.gd).

const EVERY := 4      # кадров между вещами
const STAY := 40      # кадров вещь стоит за камерой

static var _by_name := {}   # имя → общий шейдер
static var _keep := []      # готовые материалы: пусть живут
static var _todo := []      # [материал или путь к .gdshader, сетка или null]
static var _asked := false
static var _out := []       # [узел, кадров осталось]
static var _n := 0
static var _box: ArrayMesh

## один шейдер на всех, кто просит это имя
static func shader(name: String, code: String) -> Shader:
	if not _by_name.has(name):
		var sh := Shader.new()
		sh.code = code
		_by_name[name] = sh
	return _by_name[name]

## раз в кадр, пока есть что готовить. list — откуда взять список (спросим один раз за запуск игры)
static func tick(cam: Camera3D, list: Callable) -> void:
	if not _asked:
		_asked = true
		_todo = list.call()
	if _todo.is_empty() and _out.is_empty():
		return
	for i in range(_out.size() - 1, -1, -1):
		_out[i][1] -= 1
		if _out[i][1] <= 0:
			if is_instance_valid(_out[i][0]):
				(_out[i][0] as Node).queue_free()
			_out.remove_at(i)
	_n += 1
	if _todo.is_empty() or _n % EVERY != 0:
		return
	var it: Array = _todo.pop_front()
	var m: Material = null
	if it[0] is String:
		var sm := ShaderMaterial.new()
		sm.shader = load(it[0])
		m = sm
	else:
		m = it[0]
	_keep.append(m)
	var mi := MeshInstance3D.new()
	mi.mesh = it[1] if it[1] != null else _cube()
	mi.material_override = m
	mi.scale = Vector3.ONE * 0.001
	mi.position = Vector3(0, 0, 3)   # за спиной
	cam.add_child(mi)
	_out.append([mi, STAY])

# треугольник с тем же набором данных, что у кубических моделей: место, нормаль, цвет
static func _cube() -> ArrayMesh:
	if _box == null:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
		a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
		a[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
		_box = ArrayMesh.new()
		_box.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _box
