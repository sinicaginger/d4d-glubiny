class_name WornFlap
extends MeshInstance3D
## Пола одежды ниже пояса (WornVox): передняя отходит за тем бедром, что впереди, задняя — за тем, что сзади. Поэтому ноги на бегу не торчат сквозь неё.

var sk: Skeleton3D
var front := true
var give := 0.92     # насколько слушается ног
var _legs: Array[int] = []
var _hips := -1

func setup(s: Skeleton3D, m: Mesh, is_front: bool, how := 0.92) -> void:
	give = how
	sk = s
	mesh = m
	front = is_front
	_hips = s.find_bone("hips")
	for b: String in ["thigh.L", "thigh.R"]:
		if s.find_bone(b) >= 0:
			_legs.append(s.find_bone(b))

func _process(_dt: float) -> void:
	if sk == null or not is_instance_valid(sk) or _hips < 0 or not is_visible_in_tree():
		return
	var inv := sk.get_bone_global_pose(_hips).basis.inverse()
	var a := 0.0
	for i in _legs:
		var v := inv * sk.get_bone_global_pose(i).basis * sk.get_bone_global_rest(i).basis.inverse() * Vector3.DOWN
		var an := atan2(v.z, -v.y)   # вперёд — плюс
		a = maxf(a, an) if front else minf(a, an)
	rotation.x = -clampf(a * give, -1.5, 1.7)
