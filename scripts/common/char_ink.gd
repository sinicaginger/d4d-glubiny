@tool
class_name CharInk
extends RefCounted
## ЧЁРНАЯ ОБВОДКА ФИГУР (config/ink.tres, кого обводить — решает scripts/dungeon/13b3_ink.gd).
## К каждому куску фигуры подвешен узел «Ink»: та же сетка, но вывернутая и чуть раздутая шейдером shaders/char_ink.gdshader.
## Раздутая сетка собирается в фоновом потоке один раз и хранится при исходной: у одинаковых врагов она общая.

const PEOPLE := &"ink_people"    # в этой группе — все, кого одел HeroVox
const BEASTS := &"ink_beasts"    # существа и друзья (CreatureLook)
const BIRDS := &"ink_birds"      # ездовые птицы (BirdLook)
const ALL := &"char_ink"         # сами узлы обводки
const NODE := "Ink"
const SKIP := ["Shadow", "Umbrella", "Plate", "NightBeast"]
const SHADER := preload("res://shaders/char_ink.gdshader")

var far := 50.0
var skip_layers := 0
var vox: Array = []               # [кусок, его обводка]: сетка меняется с каждым кадром рисунка
var _mat: ShaderMaterial

## запомнить, из чего собрана сетка: спрашивать её потом у видеокарты — рывок кадра
static func keep(m: ArrayMesh, arr: Array) -> void:
	m.set_meta("ink_from", [arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], arr[Mesh.ARRAY_INDEX], arr[Mesh.ARRAY_COLOR]])
	m.remove_meta("ink")
	m.remove_meta("ink_wait")

func look(width: float, color: Color) -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	_mat.set_shader_parameter("width", width)
	_mat.set_shader_parameter("color", color)

## обвести всю фигуру. Можно звать сколько угодно раз: добавит только то, чего нет. show = false — спрятать (фигура тает)
func dress(n: Node, show := true) -> void:
	if n is Node3D:
		var d := n as Node3D
		if not d.visible or n.name == NODE or String(n.name) in SKIP or d.top_level and n is MeshInstance3D and n.name != "Vox":
			return
	if n is MeshInstance3D:
		_part(n, show)
	for ch in n.get_children():
		dress(ch, show)

## сетки-рисунки сменились в этом кадре — сменить и обводку
func follow() -> void:
	for i in range(vox.size() - 1, -1, -1):
		var a: Variant = vox[i][0]
		var b: Variant = vox[i][1]
		if not is_instance_valid(a) or not is_instance_valid(b):
			vox.remove_at(i)
		elif (a as MeshInstance3D).mesh != _of(b):
			_fit(a, b)

func clear(tree: SceneTree) -> void:
	vox.clear()
	for n in tree.get_nodes_in_group(ALL):
		n.queue_free()
		n.name = "InkOld"      # имя свободно уже сейчас: обводку могут вернуть в этом же кадре

func _part(mi: MeshInstance3D, show: bool) -> void:
	var ink := mi.get_node_or_null(NODE) as MeshInstance3D
	var ok := show and _solid(mi)
	if ink == null:
		if not ok:
			return
		ink = MeshInstance3D.new()
		ink.name = NODE
		ink.material_override = _mat
		ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ink.visibility_range_end = far
		ink.layers = mi.layers
		ink.add_to_group(ALL)
		mi.add_child(ink)
		if mi.name == "Vox":
			vox.append([mi, ink])
	if ink.visible != ok:
		ink.visible = ok
	if ok and (_of(ink) != mi.mesh or ink.mesh != _hull(mi.mesh)):
		_fit(mi, ink)

# по какой сетке сделана эта обводка
func _of(ink: Node) -> Mesh:
	return ink.get_meta("of") if ink.has_meta("of") else null

func _fit(mi: MeshInstance3D, ink: MeshInstance3D) -> void:
	ink.set_meta("of", mi.mesh)
	ink.mesh = _hull(mi.mesh)

# сплошная фигура, а не надпись, полоска, свечение или луч
func _solid(mi: MeshInstance3D) -> bool:
	var m := mi.mesh
	if m == null or m is QuadMesh or m is PlaneMesh or m is TextMesh or m is ImmediateMesh or mi.skin != null or m.get_surface_count() == 0:
		return false
	if mi.layers == 0 or mi.layers & skip_layers != 0 or mi.transparency > 0.0 or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false
	var mat := mi.material_override if mi.material_override != null else mi.get_active_material(0)
	if mat is BaseMaterial3D:
		var b := mat as BaseMaterial3D
		return b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and b.blend_mode == BaseMaterial3D.BLEND_MODE_MIX
	return true

# раздутая сетка для m. null — ещё собирается (кадр-другой)
func _hull(m: Mesh) -> ArrayMesh:
	if m == null:
		return null
	if m.has_meta("ink"):
		return m.get_meta("ink") as ArrayMesh
	if m.has_meta("ink_wait"):
		return null
	var from: Array = m.get_meta("ink_from", [])
	if from.is_empty():
		if m.get_surface_count() == 0:
			return null
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var ix := PackedInt32Array()
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var at := v.size()
			var sv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			v.append_array(sv)
			n.append_array(a[Mesh.ARRAY_NORMAL])
			if a[Mesh.ARRAY_INDEX] != null:
				for i: int in a[Mesh.ARRAY_INDEX]:
					ix.append(at + i)
			else:
				for i in sv.size():
					ix.append(at + i)
		from = [v, n, ix]
	m.set_meta("ink_wait", true)
	m.set_meta("ink_from", from)
	var id := [0]
	id[0] = WorkerThreadPool.add_task(func() -> void:
		CharInk._done.call_deferred(m, from, CharInk._swell(from), id), false, "обводка")
	return null

static func _done(m: Mesh, from: Array, arr: Array, id: Array) -> void:
	WorkerThreadPool.wait_for_task_completion(int(id[0]))
	if not is_same(m.get_meta("ink_from", []), from):
		return             # пока собирали, вещь переделали
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.set_meta("ink", am)
	m.remove_meta("ink_wait")

# у каждого угла одно общее направление наружу, иначе на рёбрах кубиков кромка рвётся
static func _swell(from: Array) -> Array:
	var v: PackedVector3Array = from[0]
	var n: PackedVector3Array = from[1]
	var sum := {}
	var keys: Array[Vector3i] = []
	keys.resize(v.size())
	for i in v.size():
		var key := Vector3i((v[i] * 2000.0).round())
		keys[i] = key
		sum[key] = (sum.get(key, Vector3.ZERO) as Vector3) + n[i]
	var out := PackedVector3Array()
	out.resize(v.size())
	for i in v.size():
		var o: Vector3 = sum[keys[i]]
		out[i] = o.normalized() if o.length_squared() > 0.0001 else n[i]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = out
	arr[Mesh.ARRAY_INDEX] = from[2]
	return arr
