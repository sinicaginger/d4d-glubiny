class_name TargetOutline
extends RefCounted
## Тонкая обводка вокруг захваченного врага (game_config → «Захват цели (Z)» → lock_outline…).
## Вешается накладкой (material_overlay) на всё, из чего враг сделан: кубики, свои модели, картинки.
## Свои материалы врага, вспышка от удара и тень остаются как были.

const MASK := preload("res://shaders/target_mask.gdshader")
const LINE := preload("res://shaders/target_outline.gdshader")
const DIRS := 8

var color := Color.RED
var width := 2.0
var skip_layers := 0            # слои, которые не обводим (полоски, надписи, столбы света)
var _on := {}                   # id части → [часть (WeakRef), её накладка]
var _mesh_mat: ShaderMaterial   # одна накладка на все модели; у картинок — своя у каждой

# каждый кадр: обвести root (null — никого). Части могли смениться: дальняя модель, пиксельный вид
func update(root: Node3D) -> void:
	var now := {}
	if root != null and width > 0.0 and color.a > 0.0:
		_collect(root, now)
	for id: int in _on.keys():
		if not now.has(id):
			var old: Variant = (_on[id][0] as WeakRef).get_ref()
			if old != null and (old as GeometryInstance3D).material_overlay == _on[id][1]:
				(old as GeometryInstance3D).material_overlay = null
			_on.erase(id)
	for id: int in now:
		var g: GeometryInstance3D = now[id]
		if not _on.has(id):
			if g is Sprite3D:
				_on[id] = [weakref(g), _chain()]
			else:
				if _mesh_mat == null:
					_mesh_mat = _chain()
				_on[id] = [weakref(g), _mesh_mat]
			g.material_overlay = _on[id][1]
		_tune(_on[id][1], g as Sprite3D)

func _collect(n: Node, out: Dictionary) -> void:
	if n is Node3D and (not (n as Node3D).visible or n.name == CharInk.NODE or (n as Node3D).top_level and n is MeshInstance3D and n.name != "Vox" or n.name == "Shadow"):
		return   # спрятано; чёрная обводка (CharInk); луч взгляда дозорного; тень-пятно
	if n is MeshInstance3D or n is Sprite3D:
		var g := n as GeometryInstance3D
		if g.layers != 0 and g.layers & skip_layers == 0 and g.transparency < 1.0 \
				and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			out[g.get_instance_id()] = g
	for ch in n.get_children():
		_collect(ch, out)

# накладка: метка в трафарете и за ней восемь сдвинутых копий
func _chain() -> ShaderMaterial:
	var first := ShaderMaterial.new()
	first.shader = MASK
	first.render_priority = 100   # сначала метки всех частей, потом линии
	var last := first
	for i in DIRS:
		var m := ShaderMaterial.new()
		m.shader = LINE
		m.render_priority = 101
		last.next_pass = m
		last = m
	return first

func _tune(first: ShaderMaterial, spr: Sprite3D) -> void:
	var m := first
	var i := 0
	while m != null:
		if spr != null:
			m.set_shader_parameter("flat_pic", true)
			m.set_shader_parameter("pic", spr.texture)
			m.set_shader_parameter("billboard", spr.billboard != BaseMaterial3D.BILLBOARD_DISABLED)
		if m != first:
			m.set_shader_parameter("color", color)
			m.set_shader_parameter("shift", Vector2.from_angle(TAU * float(i - 1) / float(DIRS)) * width)
		i += 1
		m = m.next_pass as ShaderMaterial
