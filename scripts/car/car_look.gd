class_name CarLook
extends PartKit
## ВИД ВНЕДОРОЖНИКА: одни и те же детали рисуются двумя способами — гладкие с фасками и материалами
## (краска, стекло, резина) или из кубиков. Физика — car_body.gd. Цвета и свои модели — config/car.tres.
## Начало координат — на земле под серединой машины, нос по −Z, руль слева.

var def: CarDef
var _wheels: Array[Node3D] = []
var _axles: Array[Node3D] = []
var _swheel: Node3D
var _lamps: Array[SpotLight3D] = []

const SEAT := Vector3(-0.34, 0.72, 0.16)    # сиденье водителя
const EYE := Vector3(-0.34, 1.45, 0.06)     # глаза за рулём

## где сидит герой и где его глаза
func seat() -> Vector3:
	return SEAT

func eye() -> Vector3:
	return EYE

## куда кладётся груз: на крышу, без крыши — в кузов за сиденьями
func cargo_at() -> Vector3:
	return Vector3(0, 1.86, 0.5) if def.roof or def.own_body != null else Vector3(0, 0.76, 1.12)

## сколько места друзьям: seat — рядом с водителем, bed — пустой объём сзади (position — угол пола, size.y — высота борта),
## hood, bar, tail — верх капота, дуги и запаски, там тоже сидят
func friend_room() -> Dictionary:
	var out := {"seat": Vector3(-SEAT.x, 0.74, 0.12), "bed": AABB(Vector3(-0.6, 0.8, 0.65), Vector3(1.2, 0.37, 0.9))}
	if def.own_body == null:      # у своей модели капот и дуга неизвестно где
		out.merge({"hood": Vector3(0.18, 1.16, -1.14), "bar": Vector3(0.24, 1.77, 0.56), "tail": Vector3(0, 1.38, 1.80)})
	return out

## где зонтик-мотор, когда машина плывёт
func stern() -> Vector3:
	return Vector3(0, 0.92, 1.72)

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
	if d.own_body != null:
		var own := d.own_body.instantiate()
		add_child(own)
	else:
		_parts = []
		_body_parts()
		_add_mesh(self, _parts)
	# руль крутится отдельно
	_swheel = Node3D.new()
	_swheel.position = Vector3(-0.34, 1.10, -0.27)
	_swheel.rotation.x = -0.45
	add_child(_swheel)
	if d.own_body == null:
		_parts = []
		for k in 12:
			var a := TAU * float(k) / 12.0
			var b := TAU * float(k + 1) / 12.0
			_beam("black", Vector3(cos(a), sin(a), 0) * 0.17, Vector3(cos(b), sin(b), 0) * 0.17, 0.03)
		_box("black", -0.16, 0.16, -0.02, 0.02, -0.012, 0.012, 0.005)
		_box("black", -0.02, 0.02, -0.16, 0.0, -0.012, 0.012, 0.005)
		_box("trim", -0.05, 0.05, -0.05, 0.05, -0.02, 0.025, 0.01)
		_add_mesh(_swheel, _parts)
	for i in 4:
		var w := Node3D.new()
		add_child(w)
		_wheels.append(w)
		_wheel_fill(w, i % 2 == 0)
	for i in 2:
		var ax := Node3D.new()
		add_child(ax)
		_parts = []
		_cyl("trim", Vector3.ZERO, Vector3.RIGHT, 0.045, CarBody.TRACK - 0.2)
		_cyl("trim", Vector3(0.12, 0, 0), Vector3.RIGHT, 0.12, 0.2)
		_add_mesh(ax, _parts)
		_axles.append(ax)
	if d.own_body == null:
		var spare := Node3D.new()
		spare.position = Vector3(0.0, 1.02, 1.70 + d.wheel_width * 0.5)
		spare.rotation.y = -PI * 0.5
		spare.scale = Vector3.ONE * minf(1.0, 0.36 / d.wheel_radius)
		add_child(spare)
		_wheel_fill(spare, false)
	for s: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(s * 0.52, 0.92, -1.80)
		l.rotation.x = -0.07
		l.spot_range = 42.0
		l.spot_angle = 32.0
		l.spot_attenuation = 0.8
		l.light_color = Color(1.0, 0.94, 0.8)
		l.light_energy = d.lamps
		l.visible = false
		add_child(l)
		_lamps.append(l)

func set_lamps(on: bool) -> void:
	for l: SpotLight3D in _lamps:
		l.visible = on and def.lamps > 0.0
	for k: String in ["lamp", "tail"]:
		var m: StandardMaterial3D = _mats[k]
		m.emission_energy_multiplier = (4.0 if k == "lamp" else 2.5) if on else 0.15

func set_brake(on: bool, lamps_on: bool) -> void:
	(_mats["tail"] as StandardMaterial3D).emission_energy_multiplier = 5.0 if on else (2.5 if lamps_on else 0.15)

## колёса, мосты и руль — по физике
func pose(body: CarBody) -> void:
	for i in 4:
		var w := body.wheels[i]
		var n := _wheels[i]
		n.position = body.hub(i)
		var left := i % 2 == 0
		var ang := float(w["ang"])
		n.basis = Basis(Vector3.UP, -float(w["steer"])) * Basis(Vector3.RIGHT, -ang) * (Basis(Vector3.UP, PI) if left else Basis())
	for i in _axles.size():
		var a := body.hub(i * 2)
		var b := body.hub(i * 2 + 1)
		_axles[i].position = (a + b) * 0.5
		_axles[i].rotation.z = atan2(b.y - a.y, b.x - a.x)
	_swheel.basis = Basis(Vector3.RIGHT, -0.45) * Basis(Vector3.BACK, -body.steer * 5.0)

# ───── МАТЕРИАЛЫ ─────

func _make_mats() -> void:
	_mats = {}
	var p: StandardMaterial3D = _mat("paint", def.paint, 0.38, 0.25)
	p.clearcoat_enabled = real
	p.clearcoat = 0.7
	p.clearcoat_roughness = 0.12
	_mat("roof", def.roof_color, 0.45, 0.1)
	_mat("trim", def.trim_color, 0.85)
	_mat("black", Color(0.02, 0.02, 0.022), 0.9)
	_mat("tire", Color(0.035, 0.035, 0.037), 0.95)
	_mat("rim", def.rim_color, 0.35, 0.8)
	_mat("seat", def.seat_color, 0.9)
	_mat("plate", Color(0.85, 0.85, 0.82), 0.6)
	_mat("amber", Color(1.0, 0.45, 0.05), 0.3)
	var lm: StandardMaterial3D = _mat("lamp", Color(0.92, 0.94, 0.95), 0.1, 0.2)
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.93, 0.78)
	lm.emission_energy_multiplier = 0.15
	var tm: StandardMaterial3D = _mat("tail", Color(0.5, 0.02, 0.02), 0.25)
	tm.emission_enabled = true
	tm.emission = Color(1.0, 0.05, 0.02)
	tm.emission_energy_multiplier = 0.15
	var g: StandardMaterial3D = _mat("glass", Color(0.10, 0.14, 0.15, 0.28), 0.04, 0.3)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.cull_mode = BaseMaterial3D.CULL_DISABLED

func _body_parts() -> void:
	var Z := CarBody.WHEELBASE * 0.5
	# рама, пол, мотор
	_box("black", -0.52, 0.52, 0.44, 0.56, -1.6, 1.6)
	_box("black", -0.72, 0.72, 0.54, 0.60, -0.62, 1.60, 0.01)
	_box("black", -0.46, 0.46, 0.5, 1.0, -1.60, -0.60)
	_pair("black", 0.44, 0.70, 0.60, 1.60, 0.56, 0.44, 0.70, 0.60, 1.60, 0.99, 0.01)   # арки изнутри сзади
	# капот и крылья
	_taper("paint", -0.74, 0.74, -1.66, -0.60, 0.99, -0.72, 0.72, -1.64, -0.60, 1.10, 0.03)
	_taper("paint", -0.60, 0.60, -1.60, -0.58, 1.10, -0.57, 0.57, -1.54, -0.58, 1.16, 0.025)
	_box("black", -0.62, 0.62, 1.10, 1.15, -0.66, -0.52, 0.01)   # решётка под дворниками
	# морда: решётка с пятью прорезями, круглые фары
	_taper("paint", -0.75, 0.75, -1.72, -1.58, 0.66, -0.74, 0.74, -1.70, -1.58, 1.06, 0.03)
	_box("trim", -0.70, 0.70, 0.77, 1.02, -1.745, -1.68, 0.02)
	for k in 6:
		var x := -0.30 + 0.12 * float(k)
		_box("paint", x - 0.018, x + 0.018, 0.80, 0.99, -1.765, -1.72, 0.008)
	for s: float in [-1.0, 1.0]:
		_cyl("rim", Vector3(s * 0.52, 0.90, -1.76), Vector3.BACK, 0.122, 0.05)
		_cyl("lamp", Vector3(s * 0.52, 0.90, -1.775), Vector3.BACK, 0.105, 0.05, 0.09)
		_cyl("amber", Vector3(s * 0.665, 0.965, -1.755), Vector3.BACK, 0.035, 0.03)
	# бамперы
	_taper("trim", -0.74, 0.74, -1.80, -1.60, 0.46, -0.80, 0.80, -1.90, -1.60, 0.56, 0.02)
	_box("trim", -0.80, 0.80, 0.56, 0.70, -1.90, -1.60, 0.03)
	_box("rim", -0.30, 0.30, 0.44, 0.50, -1.80, -1.60, 0.02)
	for s: float in [-1.0, 1.0]:
		_cyl("lamp", Vector3(s * 0.62, 0.63, -1.905), Vector3.BACK, 0.05, 0.03)
		_box("tail", s * 0.68 - 0.09, s * 0.68 + 0.09, 0.60, 0.69, 1.86, 1.895, 0.01)
		_box("amber", s * 0.51 - 0.06, s * 0.51 + 0.06, 0.61, 0.68, 1.86, 1.89, 0.01)
	_taper("trim", -0.80, 0.80, 1.58, 1.87, 0.55, -0.80, 0.80, 1.58, 1.87, 0.72, 0.03)
	_box("plate", -0.24, 0.24, 0.58, 0.69, 1.86, 1.885, 0.005)
	_box("plate", -0.24, 0.24, 0.58, 0.68, -1.925, -1.895, 0.005)
	# борта: двери, задняя четверть
	_pair("paint", 0.69, 0.76, -0.60, 0.56, 0.62, 0.69, 0.76, -0.60, 0.56, 1.16)
	_pair("trim", 0.66, 0.77, -0.60, 0.58, 0.48, 0.66, 0.79, -0.60, 0.58, 0.62, 0.02)
	_pair("paint", 0.69, 0.76, 0.56, 1.66, 0.96, 0.69, 0.76, 0.56, 1.66, 1.16)
	_pair("paint", 0.60, 0.76, 1.60, 1.70, 0.60, 0.60, 0.76, 1.60, 1.70, 1.16)
	_pair("black", 0.755, 0.765, 0.47, 0.485, 0.64, 0.755, 0.765, 0.47, 0.485, 1.15, 0.0)   # щели двери
	_pair("black", 0.755, 0.765, -0.565, -0.55, 0.64, 0.755, 0.765, -0.565, -0.55, 1.15, 0.0)
	_pair("trim", 0.755, 0.785, 0.28, 0.42, 1.04, 0.755, 0.785, 0.28, 0.42, 1.075, 0.008)
	_box("paint", -0.74, 0.74, 0.60, 1.16, 1.62, 1.71)
	# расширители арок — углом, как у настоящего
	for z: float in [-Z, Z]:
		var pts: Array[Vector2] = [Vector2(z - 0.56, 0.58), Vector2(z - 0.41, 0.99), Vector2(z + 0.41, 0.99), Vector2(z + 0.56, 0.58)]
		for k in 3:
			_strip("trim", pts[k], pts[k + 1], 0.085, 0.70, 0.86, 0.02)
	# кабина
	_pair("paint", 0.67, 0.745, -0.66, -0.56, 1.14, 0.62, 0.69, -0.42, -0.33, 1.76, 0.015)
	_taper("paint", -0.70, 0.70, -0.66, -0.60, 1.14, -0.69, 0.69, -0.635, -0.575, 1.20, 0.01)
	if def.roof:
		_taper("paint", -0.66, 0.66, -0.44, -0.36, 1.71, -0.65, 0.65, -0.42, -0.34, 1.78, 0.01)
		_pair("paint", 0.67, 0.745, 0.44, 0.56, 1.14, 0.63, 0.69, 0.44, 0.56, 1.78, 0.015)
		_pair("paint", 0.66, 0.745, 1.46, 1.69, 1.14, 0.62, 0.69, 1.42, 1.64, 1.78, 0.015)
		_pair("paint", 0.63, 0.695, -0.40, 1.62, 1.71, 0.62, 0.69, -0.40, 1.62, 1.78, 0.01)
		_box("paint", -0.66, 0.66, 1.70, 1.78, 1.57, 1.64, 0.01)
		_taper("roof", -0.72, 0.72, -0.48, 1.70, 1.77, -0.66, 0.66, -0.40, 1.64, 1.85, 0.025)
		for k in 5:
			var x := -0.44 + 0.22 * float(k)
			_box("roof", x - 0.03, x + 0.03, 1.845, 1.862, -0.25, 1.5, 0.008)
	else:
		for s: float in [-1.0, 1.0]:
			_beam("black", Vector3(s * 0.62, 1.1, 0.62), Vector3(s * 0.60, 1.74, 0.56), 0.06)
			_beam("black", Vector3(s * 0.60, 1.74, 0.56), Vector3(s * 0.62, 1.1, 1.45), 0.05)
			_beam("black", Vector3(s * 0.60, 1.74, 0.56), Vector3(s * 0.65, 1.74, -0.36), 0.05)
		_beam("black", Vector3(-0.60, 1.74, 0.56), Vector3(0.60, 1.74, 0.56), 0.06)
		_taper("paint", -0.66, 0.66, -0.44, -0.36, 1.70, -0.65, 0.65, -0.42, -0.34, 1.76, 0.01)
	if def.glass:
		_taper("glass", -0.67, 0.67, -0.625, -0.615, 1.19, -0.63, 0.63, -0.405, -0.395, 1.73, 0.0)
		if def.roof:
			_pair("glass", 0.715, 0.722, -0.56, 0.44, 1.16, 0.665, 0.672, -0.34, 0.44, 1.72, 0.0)
			_pair("glass", 0.715, 0.722, 0.56, 1.46, 1.16, 0.665, 0.672, 0.56, 1.42, 1.72, 0.0)
			_taper("glass", -0.66, 0.66, 1.665, 1.672, 1.16, -0.62, 0.62, 1.61, 1.617, 1.72, 0.0)
	# зеркала, салон
	for s: float in [-1.0, 1.0]:
		_box("trim", s * 0.84 - 0.08, s * 0.84 + 0.08, 1.19, 1.33, -0.56, -0.49, 0.02)
		_box("rim", s * 0.84 - 0.065, s * 0.84 + 0.065, 1.205, 1.315, -0.495, -0.484, 0.0)
		var x := s * 0.34
		_box("seat", x - 0.24, x + 0.24, 0.60, 0.74, -0.10, 0.40, 0.05)
		_taper("seat", x - 0.24, x + 0.24, 0.33, 0.46, 0.72, x - 0.21, x + 0.21, 0.44, 0.55, 1.30, 0.04)
		_box("seat", x - 0.12, x + 0.12, 1.33, 1.48, 0.46, 0.55, 0.03)
	_box("trim", -0.68, 0.68, 0.94, 1.15, -0.62, -0.40, 0.04)
	_box("trim", -0.09, 0.09, 0.60, 0.80, -0.45, 0.25, 0.03)
	_beam("rim", Vector3(0, 0.78, -0.12), Vector3(0, 0.97, -0.18), 0.02)
	_box("seat", -0.55, 0.55, 0.62, 0.80, 0.85, 1.25, 0.05)
	_taper("seat", -0.55, 0.55, 1.18, 1.30, 0.78, -0.53, 0.53, 1.28, 1.38, 1.22, 0.04)

# ───── КОЛЕСО: ось X, наружу +X ─────

func _wheel_fill(n: Node3D, _left: bool) -> void:
	if def.own_wheel != null:
		n.add_child(def.own_wheel.instantiate())
		return
	_parts = []
	var R := def.wheel_radius
	var W := def.wheel_width
	_cyl("tire", Vector3.ZERO, Vector3.RIGHT, R * 0.95, W * 0.72)
	_cyl("tire", Vector3(W * 0.40, 0, 0), Vector3.RIGHT, R * 0.95, W * 0.16, R * 0.86)
	_cyl("tire", Vector3(-W * 0.40, 0, 0), Vector3.LEFT, R * 0.95, W * 0.16, R * 0.86)
	var nt := 22
	for k in nt if real else 0:
		var a := TAU * float(k) / float(nt)
		for s: float in [-1.0, 1.0]:
			var aa := a + (PI / float(nt) if s > 0.0 else 0.0)
			var up := Vector3(0, cos(aa), sin(aa))
			var tn := Vector3(0, -sin(aa), cos(aa))
			var c: Array = []
			for y: float in [R * 0.93, R]:
				var e := R * 0.075
				for q: Vector2 in [Vector2(0.03, -e), Vector2(W * 0.47, -e * 0.8), Vector2(W * 0.47, e * 0.8), Vector2(0.03, e)]:
					c.append(up * y + tn * q.y + Vector3(q.x * s, 0, 0))
			if s < 0.0:
				c = [c[1], c[0], c[3], c[2], c[5], c[4], c[7], c[6]]
			_hexa("tire", c, 0.008)
	_cyl("black", Vector3(W * 0.39, 0, 0), Vector3.RIGHT, R * 0.60, W * 0.22)
	_cyl("rim", Vector3(W * 0.485, 0, 0), Vector3.RIGHT, R * 0.64, 0.02)
	_cyl("black", Vector3(W * 0.50, 0, 0), Vector3.RIGHT, R * 0.56, 0.012)
	for k in 6:
		var a := TAU * float(k) / 6.0
		var d := Vector3(0, cos(a), sin(a))
		_beam("rim", Vector3(W * 0.49, 0, 0) + d * R * 0.12, Vector3(W * 0.49, 0, 0) + d * R * 0.60, 0.075)
	_cyl("rim", Vector3(W * 0.51, 0, 0), Vector3.RIGHT, R * 0.2, 0.06, R * 0.15)
	_cyl("black", Vector3(W * 0.55, 0, 0), Vector3.RIGHT, R * 0.1, 0.05)
	_add_mesh(n, _parts)
