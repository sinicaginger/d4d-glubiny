class_name VoxThing
extends MeshInstance3D
## Вещь с иконки, стоящая в мире сама по себе: посылка, брошенная палочка. Вписывается в рамку box, пропорции не меняются.
## На иконке настоящая модель (icon_fine.gd) — здесь она же, вместо кубиков.

var body: IconBody
var box := Vector3.ONE       # рамка, м
var on_floor := true         # низ фигуры — в начале координат (иначе там её середина)
var _glow := 0.0

static func make(b: IconBody, frame: Vector3, floor_at_zero: bool, mat: Material) -> VoxThing:
	var t := VoxThing.new()
	t.body = b
	t.box = frame
	t.on_floor = floor_at_zero
	t.material_override = mat
	b.filled.connect(t.fit)
	t.fit()
	return t

func fit() -> void:
	var fine := IconFine.on(body.path)
	set_process(fine and not IconFine.loaded(body.path))
	if is_processing():      # модель читается в фоне: пока пусто, чтобы кубики не мелькали
		mesh = null
		return
	var s := body.size
	if fine:
		mesh = null
		s = IconFine.fill(self, body.path, body.ov)
		light(_glow)
	else:
		IconFine.clear(self)
		mesh = body.mesh
	if s == Vector3.ZERO:
		return
	var k := minf(box.x / s.x, minf(box.y / s.y, box.z / s.z))
	scale = Vector3.ONE * k
	position.y = s.y * k * 0.5 if on_floor else 0.0

func _process(_dt: float) -> void:
	if IconFine.loaded(body.path):
		fit()

## насколько вещь светится сама
func light(k: float) -> void:
	_glow = k
	set_instance_shader_parameter("glow", k)
	var f := get_node_or_null("Fine")
	if f != null:
		for mi: MeshInstance3D in f.get_children():
			mi.set_instance_shader_parameter("glow", k * 0.5)
			mi.cast_shadow = cast_shadow
