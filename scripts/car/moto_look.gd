class_name MotoLook
extends CarLook
## ВИД МОТОЦИКЛА: рама, вилка с рулём, колёса на спицах. Детали — те же бруски и трубки, что у машины (part_kit.gd).
## Начало координат — на земле под серединой, нос по −Z. Цвета и свои модели — config/moto.tres.

const M_SEAT := Vector3(0.0, 0.93, 0.26)    # где таз седока
const M_EYE := Vector3(0.0, 1.62, 0.12)
const HEAD := Vector3(0.0, 0.97, -0.43)     # рулевая колонка
const RAKE := 0.43                          # её наклон
const PEG := Vector3(0.24, 0.40, 0.12)      # подножка
const GRIP := Vector3(0.34, 0.20, 0.10)     # ручка руля — от колонки
var _fork: Node3D
var _all: Node3D      # вся модель: увеличивается целиком (moto.tres → size)

func _k() -> float:
	return (def as MotoDef).size

func seat() -> Vector3:
	return M_SEAT * _k()

func eye() -> Vector3:
	return M_EYE * _k()

func cargo_at() -> Vector3:
	return Vector3(0, 0.97, 0.83) * _k()   # багажник за сиденьем

func friend_room() -> Dictionary:
	return {}   # сидят друг за другом, см. 12n2b_friends_ride.gd

func stern() -> Vector3:
	return Vector3(0, 0.88, 0.98) * _k()

## точки, за которые держится седок, в мире: таз, ступни и кисти (слева, справа)
func rider() -> Dictionary:
	var g := _all.global_transform
	var f := g * _fork.transform
	return {"hips": g * M_SEAT, "feet": [g * Vector3(-PEG.x, PEG.y, PEG.z), g * PEG], "hands": [f * Vector3(-GRIP.x, GRIP.y, GRIP.z), f * GRIP]}

func build(d: CarDef, realistic: bool) -> void:
	def = d
	real = realistic
	cube_m = d.cube
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_wheels.clear()
	_axles.clear()
	_lamps.clear()
	_make_mats()
	_all = Node3D.new()
	_all.scale = Vector3.ONE * _k()
	add_child(_all)
	_fork = Node3D.new()
	_all.add_child(_fork)
	_fork.position = HEAD
	_fork.basis = Basis(Vector3.RIGHT, RAKE)
	if d.own_body != null:
		_all.add_child(d.own_body.instantiate())
	else:
		_parts = []
		_body_parts()
		_add_mesh(_all, _parts)
		_parts = []
		_fork_parts()
		_add_mesh(_fork, _parts)
	for i in 2:
		var w := Node3D.new()
		_all.add_child(w)
		_wheels.append(w)
		_wheel_fill(w, false)
	var l := SpotLight3D.new()
	l.position = Vector3(0, -0.02, -0.26)
	l.rotation.x = -RAKE - 0.07
	l.spot_range = 40.0
	l.spot_angle = 34.0
	l.spot_attenuation = 0.8
	l.light_color = Color(1.0, 0.94, 0.8)
	l.light_energy = d.lamps
	l.visible = false
	_fork.add_child(l)
	_lamps.append(l)

func pose(body: CarBody) -> void:
	var fb := Basis(Vector3.RIGHT, RAKE) * Basis(Vector3.UP, -body.steer * 1.4)
	_fork.basis = fb
	for i in 2:
		var spin := Basis(Vector3.RIGHT, -float(body.wheels[i]["ang"]))
		_wheels[i].position = body.hub(i) / _k()
		_wheels[i].basis = (fb * Basis(Vector3.RIGHT, -RAKE) if i == 0 else Basis()) * spin

func _body_parts() -> void:
	# рама
	_beam("trim", HEAD, Vector3(0, 0.42, -0.30), 0.055)
	_beam("trim", HEAD, Vector3(0, 0.80, 0.10), 0.06)
	for s: float in [-1.0, 1.0]:
		_beam("trim", Vector3(s * 0.05, 0.42, -0.30), Vector3(s * 0.10, 0.31, -0.10), 0.04)
		_beam("trim", Vector3(s * 0.10, 0.31, -0.10), Vector3(s * 0.10, 0.31, 0.22), 0.04)
		_beam("trim", Vector3(s * 0.10, 0.31, 0.22), Vector3(s * 0.08, 0.80, 0.22), 0.04)
		_beam("trim", Vector3(s * 0.08, 0.80, 0.10), Vector3(s * 0.10, 0.86, 0.86), 0.035)
		_beam("trim", Vector3(s * 0.08, 0.48, 0.24), Vector3(s * 0.09, 0.80, 0.62), 0.03)
		_beam("rim", Vector3(s * 0.115, 0.42, 0.20), Vector3(s * 0.115, 0.34, 0.71), 0.05)   # маятник
		_beam("black", Vector3(s * 0.10, PEG.y - 0.03, PEG.z), Vector3(s * 0.31, PEG.y - 0.03, PEG.z), 0.035)   # подножки
		_beam("rim", Vector3(s * 0.135, 0.40, 0.66), Vector3(s * 0.12, 0.78, 0.46), 0.03)   # амортизаторы
		_cyl("black", Vector3(s * 0.128, 0.58, 0.56), Vector3(0, 0.88, -0.47).normalized(), 0.036, 0.22)
	# мотор: картер, цилиндр с рёбрами, крышки
	_box("trim", -0.12, 0.12, 0.33, 0.56, -0.20, 0.20, 0.04)
	_cyl("rim", Vector3(0, 0.44, 0.08), Vector3.RIGHT, 0.10, 0.29)
	_cyl("rim", Vector3(0, 0.44, -0.10), Vector3.RIGHT, 0.075, 0.27)
	for k in 5:
		var y := 0.565 + 0.035 * float(k)
		_box("rim", -0.095, 0.095, y, y + 0.018, -0.21 - 0.006 * float(k), 0.0 - 0.006 * float(k), 0.004)
	_box("trim", -0.07, 0.07, 0.56, 0.75, -0.19, -0.03, 0.01)
	_taper("rim", -0.10, 0.10, -0.30, 0.16, 0.27, -0.13, 0.13, -0.38, 0.18, 0.33, 0.01)   # защита снизу
	# выхлоп справа
	_beam("rim", Vector3(0.05, 0.66, -0.22), Vector3(0.14, 0.40, -0.30), 0.045)
	_beam("rim", Vector3(0.14, 0.40, -0.30), Vector3(0.165, 0.38, 0.16), 0.045)
	_beam("rim", Vector3(0.165, 0.38, 0.16), Vector3(0.185, 0.56, 0.42), 0.045)
	_cyl("black", Vector3(0.19, 0.62, 0.64), Vector3(0, 0.22, 0.97).normalized(), 0.055, 0.46)
	# бак, сиденье, бока
	_taper("paint", -0.10, 0.10, -0.38, 0.10, 0.79, -0.155, 0.155, -0.34, 0.08, 0.92, 0.05)
	_taper("paint", -0.155, 0.155, -0.34, 0.08, 0.92, -0.09, 0.09, -0.27, 0.04, 1.02, 0.05)
	_cyl("rim", Vector3(0, 1.025, -0.13), Vector3.UP, 0.04, 0.02)
	_taper("seat", -0.12, 0.12, 0.04, 0.80, 0.84, -0.13, 0.13, 0.08, 0.80, 0.94, 0.04)
	_pair("paint", 0.09, 0.12, 0.10, 0.40, 0.60, 0.10, 0.135, 0.06, 0.52, 0.84, 0.02)
	# заднее крыло, багажник, фонарь
	_taper("paint", -0.09, 0.09, 0.62, 1.02, 0.80, -0.10, 0.10, 0.60, 1.05, 0.86, 0.015)
	for s: float in [-1.0, 1.0]:
		_beam("black", Vector3(s * 0.15, 0.96, 0.60), Vector3(s * 0.15, 0.96, 1.02), 0.022)
		_beam("black", Vector3(s * 0.15, 0.96, 0.66), Vector3(s * 0.09, 0.82, 0.62), 0.02)
	for z: float in [0.84, 0.93, 1.02]:
		_beam("black", Vector3(-0.15, 0.96, z), Vector3(0.15, 0.96, z), 0.02)
	_box("tail", -0.06, 0.06, 0.84, 0.90, 1.04, 1.07, 0.01)
	_box("plate", -0.09, 0.09, 0.68, 0.79, 1.02, 1.03, 0.003)

# всё, что поворачивается с рулём: ось Y — вдоль вилки
func _fork_parts() -> void:
	for s: float in [-1.0, 1.0]:
		_beam("rim", Vector3(s * 0.095, 0.08, 0), Vector3(s * 0.095, -0.45, 0), 0.04)
		_beam("trim", Vector3(s * 0.095, -0.34, 0), Vector3(s * 0.095, -0.70, 0), 0.055)
		_beam("black", Vector3(s * 0.03, 0.10, 0.0), Vector3(s * 0.17, 0.19, 0.04), 0.028)
		_beam("black", Vector3(s * 0.17, 0.19, 0.04), Vector3(s * 0.28, 0.20, 0.08), 0.028)
		_beam("trim", Vector3(s * 0.27, 0.20, 0.075), Vector3(s * 0.41, 0.20, 0.125), 0.042)
		_beam("rim", Vector3(s * 0.26, 0.20, 0.03), Vector3(s * 0.38, 0.20, 0.05), 0.012)
		_beam("black", Vector3(s * 0.25, 0.20, 0.07), Vector3(s * 0.31, 0.36, 0.05), 0.012)   # зеркала
		_box("black", s * 0.33 - 0.055, s * 0.33 + 0.055, 0.33, 0.40, 0.03, 0.055, 0.01)
	_box("trim", -0.125, 0.125, 0.06, 0.10, -0.04, 0.05, 0.01)
	_box("trim", -0.125, 0.125, -0.12, -0.08, -0.04, 0.05, 0.01)
	_box("paint", -0.11, 0.11, -0.12, 0.14, -0.16, -0.05, 0.03)
	_cyl("rim", Vector3(0, 0.0, -0.17), Vector3.BACK, 0.092, 0.05)
	_cyl("lamp", Vector3(0, 0.0, -0.19), Vector3.BACK, 0.080, 0.04, 0.065)
	_taper("paint", -0.075, 0.075, -0.40, 0.14, -0.29, -0.06, 0.06, -0.42, 0.14, -0.265, 0.01)   # высокое крыло

func _wheel_fill(n: Node3D, _left: bool) -> void:
	if def.own_wheel != null:
		n.add_child(def.own_wheel.instantiate())
		return
	_parts = []
	var R := def.wheel_radius
	var W := def.wheel_width * 0.5
	var seg := 28 if real else 20
	var ring := func(m: String, r0: float, r1: float, w0: float, w1: float) -> void:
		for k in seg:
			var c: Array = []
			for q: Array in [[r0, w0], [r1, w1]]:
				for e: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
					var a := TAU * (float(k) + e.y) / float(seg)
					c.append(Vector3(e.x * float(q[1]), cos(a) * float(q[0]), sin(a) * float(q[0])))
			_hexa(m, c, 0.0)
	ring.call("tire", R * 0.76, R * 0.88, W * 0.75, W)
	ring.call("tire", R * 0.88, R * 0.965, W, W * 0.7)
	ring.call("rim", R * 0.70, R * 0.77, W * 0.62, W * 0.72)
	if real:   # шашки протектора
		for k in 30:
			var a := TAU * float(k) / 30.0
			var x := [0.0, -W * 0.55, W * 0.55][k % 3] as float
			var up := Vector3(0, cos(a), sin(a))
			var tn := Vector3(0, -sin(a), cos(a))
			var c: Array = []
			for y: float in [R * 0.93, R]:
				for q: Vector2 in [Vector2(-W * 0.3, -0.014), Vector2(W * 0.3, -0.014), Vector2(W * 0.3, 0.014), Vector2(-W * 0.3, 0.014)]:
					c.append(up * y + tn * q.y + Vector3(x + q.x, 0, 0))
			_hexa("tire", c, 0.004)
	for k in 16 if real else 6:
		var a := TAU * float(k) / (16.0 if real else 6.0)
		var s := (1.0 if k % 2 == 0 else -1.0) if real else 0.0
		_beam("rim", Vector3(s * 0.05, cos(a + 0.2 * s) * 0.05, sin(a + 0.2 * s) * 0.05), Vector3(s * 0.01, cos(a), sin(a)) * Vector3(1, R * 0.71, R * 0.71), 0.008 if real else 0.04)
	_cyl("trim", Vector3.ZERO, Vector3.RIGHT, 0.055, 0.15)
	_cyl("rim", Vector3(-0.07, 0, 0), Vector3.RIGHT, 0.11, 0.008)   # тормозной диск
	_add_mesh(n, _parts)
