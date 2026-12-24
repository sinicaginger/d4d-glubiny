class_name CarLook
extends Node3D
## ВИД ВНЕДОРОЖНИКА: одни и те же детали рисуются двумя способами — гладкие с фасками и материалами
## (краска, стекло, резина) или из кубиков. Физика — car_body.gd. Цвета и свои модели — config/car.tres.
## Начало координат — на земле под серединой машины, нос по −Z, руль слева.

var def: CarDef
var real := true
var _parts: Array[Dictionary] = []   # {m, p: 8 углов} или {m, c, ax, r, l, r2}
var _mats := {}
var _wheels: Array[Node3D] = []
var _axles: Array[Node3D] = []
var _swheel: Node3D
var _lamps: Array[SpotLight3D] = []

const SEAT := Vector3(-0.34, 0.72, 0.16)    # сиденье водителя
const EYE := Vector3(-0.34, 1.45, 0.06)     # глаза за рулём

func build(d: CarDef, realistic: bool) -> void:
	def = d
	real = realistic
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
	for i in 2:
		var a := body.hub(i * 2)
		var b := body.hub(i * 2 + 1)
		_axles[i].position = (a + b) * 0.5
		_axles[i].rotation.z = atan2(b.y - a.y, b.x - a.x)
	_swheel.basis = Basis(Vector3.RIGHT, -0.45) * Basis(Vector3.BACK, -body.steer * 5.0)

# ───── МАТЕРИАЛЫ ─────

func _make_mats() -> void:
	_mats = {}
	var set_m := func(k: String, c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		_mats[k] = m
		return m
	var p: StandardMaterial3D = set_m.call("paint", def.paint, 0.38, 0.25)
	p.clearcoat_enabled = real
	p.clearcoat = 0.7
	p.clearcoat_roughness = 0.12
	set_m.call("roof", def.roof_color, 0.45, 0.1)
	set_m.call("trim", def.trim_color, 0.85)
	set_m.call("black", Color(0.02, 0.02, 0.022), 0.9)
	set_m.call("tire", Color(0.035, 0.035, 0.037), 0.95)
	set_m.call("rim", def.rim_color, 0.35, 0.8)
	set_m.call("seat", def.seat_color, 0.9)
	set_m.call("plate", Color(0.85, 0.85, 0.82), 0.6)
	set_m.call("amber", Color(1.0, 0.45, 0.05), 0.3)
	var lm: StandardMaterial3D = set_m.call("lamp", Color(0.92, 0.94, 0.95), 0.1, 0.2)
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.93, 0.78)
	lm.emission_energy_multiplier = 0.15
	var tm: StandardMaterial3D = set_m.call("tail", Color(0.5, 0.02, 0.02), 0.25)
	tm.emission_enabled = true
	tm.emission = Color(1.0, 0.05, 0.02)
	tm.emission_energy_multiplier = 0.15
	var g: StandardMaterial3D = set_m.call("glass", Color(0.10, 0.14, 0.15, 0.28), 0.04, 0.3)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.cull_mode = BaseMaterial3D.CULL_DISABLED

# ───── ДЕТАЛИ ─────

# брусок по 8 углам: 0–3 низ, 4–7 верх, в каждом (−x−z, +x−z, +x+z, −x+z)
func _hexa(m: String, c: Array, bevel := 0.02) -> void:
	_parts.append({"m": m, "p": PackedVector3Array(c), "b": bevel})

func _box(m: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, bevel := 0.02) -> void:
	_taper(m, x0, x1, z0, z1, y0, x0, x1, z0, z1, y1, bevel)

func _taper(m: String, x0: float, x1: float, z0: float, z1: float, y0: float, X0: float, X1: float, Z0: float, Z1: float, y1: float, bevel := 0.02) -> void:
	_hexa(m, [Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1),
		Vector3(X0, y1, Z0), Vector3(X1, y1, Z0), Vector3(X1, y1, Z1), Vector3(X0, y1, Z1)], bevel)

# обе стороны сразу: x от середины
func _pair(m: String, x0: float, x1: float, z0: float, z1: float, y0: float, X0: float, X1: float, Z0: float, Z1: float, y1: float, bevel := 0.02) -> void:
	_taper(m, x0, x1, z0, z1, y0, X0, X1, Z0, Z1, y1, bevel)
	_taper(m, -x1, -x0, z0, z1, y0, -X1, -X0, Z0, Z1, y1, bevel)

# планка в плоскости борта: от (z, y) до (z, y), толщина t, по x от x0 до x1 (и зеркально)
func _strip(m: String, a: Vector2, b: Vector2, t: float, x0: float, x1: float, bevel := 0.015) -> void:
	if a.x > b.x:
		var s := a
		a = b
		b = s
	var n := (b - a).normalized().orthogonal() * t * 0.5
	if n.y < 0.0:
		n = -n
	for q: Vector2 in [Vector2(x0, x1), Vector2(-x1, -x0)]:
		_hexa(m, [Vector3(q.x, a.y - n.y, a.x - n.x), Vector3(q.y, a.y - n.y, a.x - n.x), Vector3(q.y, b.y - n.y, b.x - n.x), Vector3(q.x, b.y - n.y, b.x - n.x),
			Vector3(q.x, a.y + n.y, a.x + n.x), Vector3(q.y, a.y + n.y, a.x + n.x), Vector3(q.y, b.y + n.y, b.x + n.x), Vector3(q.x, b.y + n.y, b.x + n.x)], bevel)

func _beam(m: String, a: Vector3, b: Vector3, t: float) -> void:
	_cyl(m, (a + b) * 0.5, (b - a).normalized(), t * 0.5, a.distance_to(b))

func _cyl(m: String, c: Vector3, ax: Vector3, r: float, l: float, r2 := -1.0) -> void:
	_parts.append({"m": m, "c": c, "ax": ax, "r": r, "l": l, "r2": r if r2 < 0.0 else r2})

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

# ───── СБОРКА ─────

func _add_mesh(to: Node3D, parts: Array[Dictionary]) -> void:
	var mesh := _smooth(parts) if real else _cubes(parts)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	to.add_child(mi)

const FACES := [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [3, 2, 1, 0]]

func _smooth(parts: Array[Dictionary]) -> ArrayMesh:
	var st := {}
	for p: Dictionary in parts:
		var k: String = p["m"]
		if not st.has(k):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			st[k] = s
		if p.has("p"):
			_hexa_mesh(st[k], p["p"], float(p["b"]))
		else:
			_cyl_mesh(st[k], p)
	var mesh := ArrayMesh.new()
	for k: String in st:
		(st[k] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mats[k])
	return mesh

func _tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	# лицом наружу: по часовой стрелке, если смотреть с конца нормали
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	for q: Array in [[a, na], [b, nb], [c, nc]]:
		s.set_normal(q[1])
		s.add_vertex(q[0])

# брусок с фасками: грани чуть сжаты, между ними полоски с нормалями соседних граней — выглядит скруглённым
func _hexa_mesh(s: SurfaceTool, p: PackedVector3Array, bevel: float) -> void:
	var mid := Vector3.ZERO
	for v: Vector3 in p:
		mid += v / 8.0
	var nrm: Array[Vector3] = []
	var at: Array[Dictionary] = []   # по грани: угол → точка
	for f: Array in FACES:
		var n := (p[f[2]] - p[f[0]]).cross(p[f[3]] - p[f[1]]).normalized()
		if n.dot((p[f[0]] + p[f[2]]) * 0.5 - mid) < 0.0:
			n = -n
		nrm.append(n)
		var d := {}
		for k in 4:
			var c := p[f[k]]
			var e1 := p[f[(k + 1) % 4]] - c
			var e2 := p[f[(k + 3) % 4]] - c
			d[f[k]] = c + e1.normalized() * minf(bevel, e1.length() * 0.3) + e2.normalized() * minf(bevel, e2.length() * 0.3)
		at.append(d)
		_tri(s, d[f[0]], d[f[1]], d[f[2]], n, n, n)
		_tri(s, d[f[0]], d[f[2]], d[f[3]], n, n, n)
	if bevel <= 0.0:
		return
	for a in 6:
		for b in range(a + 1, 6):
			var sh: Array = []
			for v: int in FACES[a]:
				if (FACES[b] as Array).has(v):
					sh.append(v)
			if sh.size() == 2:
				_tri(s, at[a][sh[0]], at[a][sh[1]], at[b][sh[1]], nrm[a], nrm[a], nrm[b])
				_tri(s, at[a][sh[0]], at[b][sh[1]], at[b][sh[0]], nrm[a], nrm[b], nrm[b])
	for v in 8:
		var fs: Array = []
		for a in 6:
			if (FACES[a] as Array).has(v):
				fs.append(a)
		_tri(s, at[fs[0]][v], at[fs[1]][v], at[fs[2]][v], nrm[fs[0]], nrm[fs[1]], nrm[fs[2]])

func _cyl_mesh(s: SurfaceTool, p: Dictionary) -> void:
	var ax: Vector3 = p["ax"]
	var c: Vector3 = p["c"]
	var h := ax * float(p["l"]) * 0.5
	var r: float = p["r"]
	var r2: float = p["r2"]
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := ax.cross(u)
	var n := clampi(int(r * 220.0), 8, 40)
	var sl := (r - r2) / maxf(0.001, float(p["l"]))
	for k in n:
		var d0 := u * cos(TAU * k / n) + w * sin(TAU * k / n)
		var d1 := u * cos(TAU * (k + 1) / n) + w * sin(TAU * (k + 1) / n)
		var n0 := (d0 + ax * sl).normalized()
		var n1 := (d1 + ax * sl).normalized()
		_tri(s, c - h + d0 * r, c - h + d1 * r, c + h + d1 * r2, n0, n1, n1)
		_tri(s, c - h + d0 * r, c + h + d1 * r2, c + h + d0 * r2, n0, n1, n0)
		_tri(s, c + h, c + h + d0 * r2, c + h + d1 * r2, ax, ax, ax)
		_tri(s, c - h, c - h + d0 * r, c - h + d1 * r, -ax, -ax, -ax)

# те же детали, набранные кубиками
func _cubes(parts: Array[Dictionary]) -> ArrayMesh:
	var cs := def.cube
	var g := {}      # клетка → материал
	for p: Dictionary in parts:
		var lo := Vector3.INF
		var hi := -Vector3.INF
		var planes: Array[Plane] = []
		if p.has("p"):
			var pts: PackedVector3Array = p["p"]
			var mid := Vector3.ZERO
			for v: Vector3 in pts:
				lo = lo.min(v)
				hi = hi.max(v)
				mid += v / 8.0
			for f: Array in FACES:
				var n := (pts[f[2]] - pts[f[0]]).cross(pts[f[3]] - pts[f[1]]).normalized()
				var o := (pts[f[0]] + pts[f[1]] + pts[f[2]] + pts[f[3]]) * 0.25
				if n.dot(o - mid) < 0.0:
					n = -n
				planes.append(Plane(n, o))
		else:
			var e := Vector3.ONE * float(p["r"]) + (p["ax"] as Vector3).abs() * float(p["l"]) * 0.5
			lo = (p["c"] as Vector3) - e
			hi = (p["c"] as Vector3) + e
		var a := Vector3i((lo / cs).floor())
		var b := Vector3i((hi / cs).floor())
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				for z in range(a.z, b.z + 1):
					var v := (Vector3(x, y, z) + Vector3(0.5, 0.5, 0.5)) * cs
					var inside := true
					if p.has("p"):
						for pl: Plane in planes:
							if pl.distance_to(v) > cs * 0.42 * (1.0 if p["m"] != "glass" else 1.1):
								inside = false
								break
					else:
						var q := v - (p["c"] as Vector3)
						var t := q.dot(p["ax"])
						inside = absf(t) <= float(p["l"]) * 0.5 + cs * 0.4 and (q - (p["ax"] as Vector3) * t).length() <= float(p["r"]) + cs * 0.2
					if inside and not (p["m"] == "glass" and g.has(Vector3i(x, y, z))):
						g[Vector3i(x, y, z)] = p["m"]
	var st := {}
	for c: Vector3i in g:
		var m: String = g[c]
		for d: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]:
			if g.has(c + d) and (g[c + d] != "glass" or m == "glass"):
				continue
			if not st.has(m):
				var s := SurfaceTool.new()
				s.begin(Mesh.PRIMITIVE_TRIANGLES)
				st[m] = s
			var n := Vector3(d)
			var u := Vector3(d.y, d.z, d.x)
			var w := Vector3(d.z, d.x, d.y)
			var o := (Vector3(c) + Vector3(0.5, 0.5, 0.5) + n * 0.5) * cs
			var k := 0.5 * cs
			_tri(st[m], o - u * k - w * k, o + u * k - w * k, o + u * k + w * k, n, n, n)
			_tri(st[m], o - u * k - w * k, o + u * k + w * k, o - u * k + w * k, n, n, n)
	var mesh := ArrayMesh.new()
	for m: String in st:
		(st[m] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mats[m])
	return mesh
