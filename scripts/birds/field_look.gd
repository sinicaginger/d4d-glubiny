class_name BirdFieldLook
extends PartKit
## ЧТО СТОИТ НА ПОЛЯНЕ: кормушка, гнездо, шест с лентами. (0,0,0) — земля. Собирается из деталей, как машина: гладко или кубиками.

static func make(what: String, realistic: bool, colors: Array, h := 6.0) -> ArrayMesh:
	var k := BirdFieldLook.new()
	k.real = realistic
	k._mat("wood", Color(0.42, 0.29, 0.18), 0.9)
	k._mat("dark", Color(0.29, 0.2, 0.13), 0.9)
	k._mat("straw", Color(0.7, 0.58, 0.34), 1.0)
	k._mat("straw2", Color(0.5, 0.38, 0.2), 1.0)
	k._mat("inside", Color(0.27, 0.19, 0.11), 1.0)
	k._mat("egg", Color(0.8, 0.86, 0.82), 0.5)
	k._mat("berry", Color(0.55, 0.13, 0.25), 0.5)
	k._mat("leaf", Color(0.3, 0.46, 0.2), 0.9)
	for i in colors.size():
		k._mat("c%d" % i, colors[i], 0.8)
	match what:
		"feeder": k._feeder()
		"nest": k._nest()
		_: k._flag(h, colors.size())
	var m := k._smooth(k._parts) if realistic else k._cubes(k._parts)
	k.free()
	return m

func _feeder() -> void:
	for x: float in [-0.95, 0.95]:
		_beam("dark", Vector3(x, 0.0, -0.35), Vector3(x, 0.75, 0.2), 0.11)
		_beam("dark", Vector3(x, 0.0, 0.35), Vector3(x, 0.75, -0.2), 0.11)
	_box("wood", -1.2, 1.2, 0.42, 0.5, -0.3, 0.3)
	for z: float in [-0.34, 0.26]:
		_box("wood", -1.25, 1.25, 0.44, 0.74, z, z + 0.08)
	for x: float in [-1.25, 1.17]:
		_box("wood", x, x + 0.08, 0.44, 0.74, -0.34, 0.34)
	_box("leaf", -1.15, 1.15, 0.5, 0.64, -0.26, 0.26, 0.05)
	for i in 14:
		_cyl("berry", Vector3(-1.0 + 0.155 * i, 0.67, 0.16 * sin(i * 2.4)), Vector3.UP, 0.055, 0.08, 0.035)

func _nest() -> void:
	for ring: Array in [[0.68, 0.1], [0.76, 0.26], [0.8, 0.42]]:
		for i in 16:
			var a := TAU * i / 16.0 + float(ring[1])
			var b := a + 0.55
			_beam("straw" if (i + int(float(ring[1]) * 10.0)) % 3 > 0 else "straw2", Vector3(cos(a) * ring[0], ring[1], sin(a) * ring[0]), Vector3(cos(b) * ring[0], float(ring[1]) + 0.05, sin(b) * ring[0]), 0.17)
	_cyl("inside", Vector3(0, 0.15, 0), Vector3.UP, 0.7, 0.3)
	for e: Vector2 in [Vector2(-0.17, 0.05), Vector2(0.16, 0.12), Vector2(0.03, -0.19)]:
		_cyl("egg", Vector3(e.x, 0.36, e.y), Vector3.UP, 0.09, 0.14, 0.13)
		_cyl("egg", Vector3(e.x, 0.49, e.y), Vector3.UP, 0.13, 0.12, 0.05)

func _flag(h: float, n: int) -> void:
	_beam("wood", Vector3(0, -0.4, 0), Vector3(0, h, 0), 0.13)
	_beam("dark", Vector3(-0.55, h - 0.25, 0), Vector3(0.55, h - 0.25, 0), 0.09)
	for i in 6:   # ленты разной длины с перекладины
		var x := -0.5 + 0.2 * i
		var l := h * (0.2 + 0.09 * absf(sin(i * 2.1)))
		_taper("c%d" % (i % maxi(1, n)), x - 0.05, x + 0.05, 0.05 + l * 0.12, 0.09 + l * 0.12, h - 0.25 - l, x - 0.07, x + 0.07, -0.02, 0.02, h - 0.25, 0.005)
