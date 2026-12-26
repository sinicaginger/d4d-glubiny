class_name VoxThing
extends MeshInstance3D
## Вещь с иконки, стоящая в мире сама по себе: посылка, брошенная палочка. Вписывается в рамку box, пропорции не меняются.

var body: IconBody
var box := Vector3.ONE       # рамка, м
var on_floor := true         # низ фигуры — в начале координат (иначе там её середина)

static func make(b: IconBody, frame: Vector3, floor_at_zero: bool, mat: Material) -> VoxThing:
	var t := VoxThing.new()
	t.body = b
	t.box = frame
	t.on_floor = floor_at_zero
	t.mesh = b.mesh
	t.material_override = mat
	b.filled.connect(t.fit)
	t.fit()
	return t

func fit() -> void:
	if body.size == Vector3.ZERO:
		return
	var s := body.size
	var k := minf(box.x / s.x, minf(box.y / s.y, box.z / s.z))
	scale = Vector3.ONE * k
	position.y = s.y * k * 0.5 if on_floor else 0.0
