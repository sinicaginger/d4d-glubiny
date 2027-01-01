class_name ShaderWarm
extends RefCounted
## РИСУНОК ВЕЩЕЙ — ЗАРАНЕЕ. Видеокарта готовит каждый шейдер, когда вещь с ним впервые появилась в мире, и кадр её ждёт: замирание
## (звёзды на закате, блик парирования в первой драке, первый огонёк, замок). Поэтому при первом входе в мир, пока ещё висит
## экран загрузки (loading.gd), все такие вещи на пару кадров ставятся крошечными прямо перед камерой
## (за чёрным экраном их не видно; за спиной нельзя: часть работы видеокарта делает, только когда вещь рисуется), и рядом лампа с тенью. Один раз за запуск игры.
## Шейдеры держим навсегда: движок забывает готовое, как только исчезла последняя вещь с этим шейдером.
## Новый эффект со своим шейдером: код — через ShaderWarm.shader(), а сам эффект — строкой в _fx_list() (12b3_night.gd).

const BATCH := 6      # вещей за кадр: видеокарта готовит их сразу в несколько потоков
const STAY := 3       # кадров после последней вещи

static var _by_name := {}   # имя → общий шейдер
static var _keep := []      # готовые материалы: пусть живут
static var _todo := []      # [материал, путь к .gdshader или готовый узел, сетка или null, прозрачность узла — если нужна]
static var _asked := false
static var _out: Array[Node] = []
static var _left := 0
static var _box: ArrayMesh

## один шейдер на всех, кто просит это имя
static func shader(name: String, code: String) -> Shader:
	if not _by_name.has(name):
		var sh := Shader.new()
		sh.code = code
		_by_name[name] = sh
	return _by_name[name]

## зовёт экран загрузки раз в кадр, когда мир уже собран: true — ещё готовим, подожди
static func busy(vp: Viewport) -> bool:
	var cam := vp.get_camera_3d() if is_instance_valid(vp) else null
	if cam == null:
		return false
	if not _asked:
		for n: Node in vp.get_children():
			if n.has_method("_fx_list"):
				_asked = true
				_todo = n.call("_fx_list")
				_left = STAY
				var lamp := OmniLight3D.new()   # первый огонь с тенью — тоже отдельная подготовка
				lamp.shadow_enabled = true
				lamp.omni_range = 12.0
				lamp.position = Vector3(0, 0, -2)
				cam.add_child(lamp)
				_out.append(lamp)
	if _todo.is_empty():
		_left -= 1
		if _left > 0:
			return true
		for n in _out:
			if is_instance_valid(n):
				n.queue_free()
		_out.clear()
		return false
	for i in mini(BATCH, _todo.size()):
		_put(cam, _todo.pop_front())
	return true

static func _put(cam: Camera3D, it: Array) -> void:
	if it[0] is Node3D:    # готовый узел, например частицы: сам стоит перед камерой
		cam.add_child(it[0])
		(it[0] as Node3D).global_position = cam.to_global(Vector3(0, 0, -1))
		_out.append(it[0])
		return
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
	mi.position = Vector3(0, 0, -1)
	if it.size() > 2:      # прозрачность узла — отдельная подготовка (Vanish: вещь тает)
		mi.transparency = it[2]
	mi.ignore_occlusion_culling = true
	cam.add_child(mi)
	_out.append(mi)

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
