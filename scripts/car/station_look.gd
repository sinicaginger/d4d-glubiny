class_name StationLook
extends PartKit
## ВИД ЗАПРАВКИ: площадка, навес на двух опорах, две колонки, будка и высокая вывеска. Въезд — вдоль оси X,
## (0,0,0) — середина площадки на земле. Детали — part_kit.gd, те же два вида: гладкий и из кубиков.

const PAD := Vector2(10.0, 8.0)
var lamp: OmniLight3D
static var _done := {}   # все заправки одинаковы: собираем сетку один раз на вид

func build(realistic: bool, text: String, light: float) -> void:
	real = realistic
	cube_m = 0.125
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	if not _done.has(real):
		_done[real] = _mesh()
	for m: ArrayMesh in _done[real]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		add_child(mi)
	_extras(text, light)

func _mesh() -> Array:
	_mats = {}
	_parts = []
	_mat("pad", Color(0.36, 0.35, 0.33), 0.95)
	_mat("curb", Color(0.62, 0.58, 0.50), 0.9)
	_mat("white", Color(0.80, 0.76, 0.68), 0.7)
	_mat("red", Color(0.62, 0.17, 0.10), 0.55)
	_mat("metal", Color(0.38, 0.38, 0.39), 0.45, 0.6)
	_mat("rust", Color(0.36, 0.20, 0.12), 0.95, 0.2)
	_mat("black", Color(0.04, 0.04, 0.045), 0.8)
	_mat("glass", Color(0.10, 0.16, 0.19), 0.15, 0.3)
	var gl := _mat("glow", Color(1.0, 0.92, 0.72), 0.4)
	gl.emission_enabled = true
	gl.emission = Color(1.0, 0.86, 0.6)
	gl.emission_energy_multiplier = 1.6
	# площадка с пологими краями: на неё въезжают, а не прыгают
	_taper("pad", -PAD.x * 0.5, PAD.x * 0.5, -PAD.y * 0.5, PAD.y * 0.5, -0.5, -PAD.x * 0.5 + 0.3, PAD.x * 0.5 - 0.3, -PAD.y * 0.5 + 0.3, PAD.y * 0.5 - 0.3, 0.08, 0.02)
	var pad := _smooth(_parts)   # площадка гладкая в обоих видах: по ней ездят
	_parts = []
	_box("curb", -2.6, 2.6, 0.05, 0.24, -0.45, 0.45, 0.04)
	# колонки
	for s: float in [-1.0, 1.0]:
		var x := s * 1.0
		_box("red", x - 0.32, x + 0.32, 0.24, 1.35, -0.24, 0.24, 0.04)
		_box("white", x - 0.34, x + 0.34, 1.35, 1.80, -0.26, 0.26, 0.04)
		_box("metal", x - 0.34, x + 0.34, 0.24, 0.36, -0.26, 0.26, 0.02)
		_cyl("glow", Vector3(x, 1.98, 0), Vector3.BACK, 0.19, 0.16)
		for z: float in [-1.0, 1.0]:
			_box("glass", x - 0.24, x + 0.24, 1.42, 1.70, z * 0.265 - 0.01, z * 0.265 + 0.01, 0.0)
			_box("black", x - 0.10, x + 0.10, 0.86, 1.14, z * 0.27 - 0.05, z * 0.27 + 0.05, 0.02)
			var pts: Array[Vector3] = [Vector3(x + 0.30, 1.30, z * 0.20), Vector3(x + 0.44, 0.95, z * 0.24), Vector3(x + 0.42, 0.55, z * 0.27), Vector3(x + 0.20, 0.45, z * 0.30), Vector3(x, 0.88, z * 0.31)]
			for k in pts.size() - 1:
				_beam("black", pts[k], pts[k + 1], 0.045)
	# навес
	for s: float in [-1.0, 1.0]:
		_box("metal", s * 2.3 - 0.11, s * 2.3 + 0.11, 0.2, 3.75, -0.11, 0.11, 0.02)
		_box("rust", s * 2.3 - 0.14, s * 2.3 + 0.14, 0.24, 0.62, -0.14, 0.14, 0.02)
		for z: float in [-1.0, 1.0]:
			_beam("metal", Vector3(s * 2.3, 3.0, 0), Vector3(s * 2.3, 3.72, z * 1.1), 0.09)
	_box("white", -3.7, 3.7, 3.74, 4.06, -2.5, 2.5, 0.05)
	_box("red", -3.76, 3.76, 3.82, 3.98, -2.56, 2.56, 0.02)
	_box("rust", -3.4, -1.2, 4.05, 4.09, -1.6, 0.4, 0.0)
	for x: float in [-1.7, 1.7]:
		_box("glow", x - 0.7, x + 0.7, 3.70, 3.745, -0.16, 0.16, 0.01)
	# будка
	_box("white", 2.2, 4.4, 0.0, 2.45, 2.3, 3.7, 0.03)
	_box("red", 2.1, 4.5, 2.42, 2.62, 2.2, 3.8, 0.03)
	_box("glass", 2.5, 3.5, 1.1, 2.0, 2.27, 2.31, 0.0)
	_box("rust", 3.7, 4.2, 0.08, 2.0, 2.26, 2.31, 0.01)
	_cyl("rust", Vector3(1.75, 0.45, 3.2), Vector3.UP, 0.29, 0.86)
	_cyl("red", Vector3(1.15, 0.45, 3.45), Vector3.UP, 0.29, 0.86)
	# вывеска
	_box("metal", -4.45, -4.29, 0.0, 7.2, 3.02, 3.18, 0.02)
	_box("red", -5.35, -3.39, 5.75, 7.15, 2.98, 3.22, 0.04)
	_box("white", -5.25, -3.49, 5.45, 5.72, 3.0, 3.2, 0.02)
	return [pad, _smooth(_parts) if real else _cubes(_parts)]

func _extras(text: String, light: float) -> void:
	for z: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = text
		l.font_size = 160
		l.pixel_size = 0.0055
		l.outline_size = 0
		l.modulate = Color(1.0, 0.93, 0.78)
		l.shaded = false
		l.position = Vector3(-4.37, 6.45, 3.1 + z * (0.135 if real else 0.3))
		l.rotation.y = 0.0 if z > 0.0 else PI
		l.visibility_range_end = 260.0
		add_child(l)
	lamp = OmniLight3D.new()
	lamp.position = Vector3(0, 3.3, 0)
	lamp.omni_range = 13.0
	lamp.light_color = Color(1.0, 0.85, 0.6)
	lamp.light_energy = light
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 70.0
	lamp.distance_fade_length = 20.0
	lamp.visible = false
	add_child(lamp)

## столкновения: [середина, размер] — колонки с бордюром, опоры, крыша, будка, столб
static func solids() -> Array:
	return [[Vector3(0, -0.21, 0), Vector3(PAD.x - 0.3, 0.58, PAD.y - 0.3)], [Vector3(0, 0.14, 0), Vector3(5.2, 0.2, 0.9)],
		[Vector3(-1, 1.1, 0), Vector3(0.7, 1.9, 0.56)], [Vector3(1, 1.1, 0), Vector3(0.7, 1.9, 0.56)],
		[Vector3(-2.3, 2, 0), Vector3(0.28, 3.6, 0.28)], [Vector3(2.3, 2, 0), Vector3(0.28, 3.6, 0.28)],
		[Vector3(0, 3.9, 0), Vector3(7.4, 0.34, 5.0)], [Vector3(3.3, 1.3, 3.0), Vector3(2.2, 2.6, 1.4)],
		[Vector3(1.45, 0.45, 3.32), Vector3(1.1, 0.9, 0.7)], [Vector3(-4.37, 3.5, 3.1), Vector3(0.2, 7.2, 0.2)]]
