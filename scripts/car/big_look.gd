class_name BigLook
extends CarLook
## ВИД МАШИНЫ С БОЛЬШИМИ КОЛЁСАМИ: узкий нос с мотором наружу, сонные фары, зубастый бампер, открытый кузов-корыто.
## Собрана из чего попало: дверь чужая, один диск чужой, краска облезла. Цвета и мелочи — config/car_big.tres → «Характер».
## Всё, кроме колёс, висит на _rig: его ноль — на раме, высоту задают радиус колеса и lift.

const B_SEAT := Vector3(-0.34, 0.40, 0.14)
const WHEEL_AT := Vector3(-0.34, 0.92, -0.26)     # баранка
const WHEEL_R := 0.17
const SPRING_LEN := 0.6
const INK_SEE := 70.0                             # дальше обводки не видно, м

var _rig: Node3D
var _arms: Array[Dictionary] = []                 # {top: точка на раме, x: где у колеса, n: узел единичной длины по Y}
var _whip: Node3D
var _whip_v := Vector2.ZERO
var _whip_a := Vector2.ZERO
var _seen_v := Vector3.ZERO
var _seen_t := 0

func _b() -> BigCarDef:
	return def as BigCarDef

func _h() -> float:
	return def.wheel_radius + _b().lift

func _zz() -> float:
	return _b().wheel_base * 0.5

func seat() -> Vector3:
	return B_SEAT + Vector3(0, _h(), 0)

func eye() -> Vector3:
	return seat() + Vector3(0, 0.76, -0.1)

func cargo_at() -> Vector3:
	return Vector3(0, _h() + 0.36, 1.05)

func friend_room() -> Dictionary:
	return {"seat": Vector3(0.34, _h() + 0.44, 0.12), "bed": AABB(Vector3(-0.62, _h() + 0.36, 0.66), Vector3(1.24, 0.70, _zz() - 0.05)),
		"hood": Vector3(0, _h() + 0.97, -1.12), "bar": Vector3(0.2, _h() + 1.72, 0.54), "tail": Vector3(0, _h() + 1.01, _zz() + 0.70)}

func stern() -> Vector3:
	return Vector3(0, _h() + 0.25, _zz() + 0.85)

## за что держится водитель: таз, ступни, кисти
func rider() -> Dictionary:
	var g := _rig.global_transform
	var w := g * _swheel.transform
	var s := B_SEAT + Vector3(0, 0.14, -0.02)
	return {"hips": g * s, "feet": [g * Vector3(s.x - 0.12, 0.14, -0.38), g * Vector3(s.x + 0.12, 0.14, -0.38)],
		"hands": [w * Vector3(-WHEEL_R, 0.03, 0.02), w * Vector3(WHEEL_R, 0.03, 0.02)]}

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
	_arms.clear()
	_whip = null
	_make_mats()
	_rig = Node3D.new()
	_rig.position.y = _h()
	add_child(_rig)
	if d.own_body != null:
		add_child(d.own_body.instantiate())
	else:
		_parts = []
		_body_parts()
		_add_mesh(_rig, _parts)
		_signs()
		if _b().flag:
			_flag()
	_swheel = Node3D.new()
	_swheel.position = WHEEL_AT
	_rig.add_child(_swheel)
	if d.own_body == null:
		_parts = []
		for k in 12:
			var a := TAU * float(k) / 12.0
			var b := TAU * float(k + 1) / 12.0
			_beam("black", Vector3(cos(a), sin(a), 0) * WHEEL_R, Vector3(cos(b), sin(b), 0) * WHEEL_R, 0.035)
		for k in 3:
			var a := TAU * (float(k) / 3.0 + 0.25)
			_beam("rim", Vector3.ZERO, Vector3(cos(a), sin(a), 0) * WHEEL_R, 0.022)
		_add_mesh(_swheel, _parts)
	for i in 4:
		var w := Node3D.new()
		add_child(w)
		_wheels.append(w)
	_wheel_all()
	if d.own_body == null:
		_arms_build()
	for s: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(s * 0.27, 0.62, -1.75)
		l.rotation.x = -0.12
		l.spot_range = 46.0
		l.spot_angle = 34.0
		l.spot_attenuation = 0.8
		l.light_color = Color(1.0, 0.92, 0.72)
		l.light_energy = d.lamps
		l.visible = false
		_rig.add_child(l)
		_lamps.append(l)

func pose(body: CarBody) -> void:
	for i in 4:
		var n := _wheels[i]
		var w := body.wheels[i]
		n.position = body.hub(i)
		n.basis = Basis(Vector3.UP, -float(w["steer"])) * Basis(Vector3.RIGHT, -float(w["ang"])) * (Basis(Vector3.UP, PI) if i % 2 == 0 else Basis())
	for a: Dictionary in _arms:
		var hub := body.hub(int(a["i"])) - Vector3(0, _h(), 0)
		var to := Vector3(hub.x - signf(hub.x) * (def.wheel_width * 0.5 + 0.06), hub.y, hub.z)
		_stretch(a["n"], a["top"], to, float(a["len"]))
	_swheel.basis = Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, -body.steer * 4.0)
	_whip_step(body)

# узел длиной len по Y — от точки до точки
func _stretch(n: Node3D, a: Vector3, b: Vector3, length: float) -> void:
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3.BACK).normalized()
	n.transform = Transform3D(Basis(x, y * d.length() / length, x.cross(y)), a)

# антенна — прут на пружине: отстаёт от машины и качается
func _whip_step(body: CarBody) -> void:
	if _whip == null:
		return
	var now := Time.get_ticks_usec()
	var dt := clampf(float(now - _seen_t) * 0.000001, 0.001, 0.05)
	_seen_t = now
	var v := body.linear_velocity
	var push := body.global_basis.inverse() * ((v - _seen_v) / dt).limit_length(30.0)
	_seen_v = v
	var wind := clampf(body.speed * 0.012, -0.1, 0.3)
	_whip_v += (Vector2(wind + push.z * -0.03, push.x * 0.03) - _whip_a) * 60.0 * dt - _whip_v * 3.0 * dt
	_whip_a = (_whip_a + _whip_v * dt).limit_length(0.7)
	_whip.rotation = Vector3(_whip_a.x, 0, _whip_a.y)

# ───── МАТЕРИАЛЫ ─────

func _make_mats() -> void:
	super()
	var b := _b()
	var p: StandardMaterial3D = _mats["paint"]
	p.clearcoat_enabled = false
	p.roughness = 0.7
	p.metallic = 0.0
	_mat("patch", b.patch_color, 0.75)
	_mat("accent", b.accent_color, 0.6)
	_mat("bone", b.bone_color, 0.8)
	_mat("pipe", Color(0.42, 0.33, 0.26), 0.45, 0.7)
	_mat("tire", Color(0.11, 0.105, 0.11), 0.95)
	if b.wear > 0.0 and real:
		var t := _rust(b.wear)
		for k: String in ["paint", "patch"]:
			var m: StandardMaterial3D = _mats[k]
			m.albedo_texture = t
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.8

# облезлая краска: белое — краска, тёмное — ржавчина и грязь
func _rust(k: float) -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = 11
	n.frequency = 0.022
	n.fractal_octaves = 5
	n.fractal_gain = 0.62
	var g := Gradient.new()
	var e := lerpf(0.12, 0.62, k)
	g.offsets = PackedFloat32Array([0.0, e - 0.02, e, e + 0.03, 1.0])
	g.colors = PackedColorArray([Color(0.30, 0.16, 0.09), Color(0.42, 0.24, 0.14), Color(0.62, 0.55, 0.48), Color(0.90, 0.89, 0.87), Color(1, 1, 1)])
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	t.color_ramp = g
	return t

# ───── ОБВОДКА ─────

func _add_mesh(to: Node3D, parts: Array[Dictionary]) -> void:
	super(to, parts)
	if _b().ink > 0.0:
		_ink(to, (to.get_child(-1) as MeshInstance3D).mesh)

# та же сетка, чуть раздутая и вывернутая: из-за края выглядывает чёрная кромка
func _ink(to: Node3D, mesh: Mesh) -> void:
	var out := PackedVector3Array()
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) == _mats["glass"]:
			continue
		var a := mesh.surface_get_arrays(i)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var sum := {}
		for k in vs.size():
			var key := Vector3i(vs[k] * 2000.0)
			sum[key] = (sum.get(key, Vector3.ZERO) as Vector3) + ns[k]
		for k in vs.size():
			out.append(vs[k] + (sum[Vector3i(vs[k] * 2000.0)] as Vector3).normalized() * _b().ink)
	if out.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = out
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.018, 0.02)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	am.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = INK_SEE
	to.add_child(mi)

# ───── КУЗОВ: ноль — на раме ─────

# брусок с разным сечением спереди и сзади: (полуширина, низ, верх, z)
func _loft(m: String, f: Array, b: Array, bevel := 0.03) -> void:
	_hexa(m, [Vector3(-f[0], f[1], f[3]), Vector3(f[0], f[1], f[3]), Vector3(b[0], b[1], b[3]), Vector3(-b[0], b[1], b[3]),
		Vector3(-f[0] * 0.92, f[2], f[3]), Vector3(f[0] * 0.92, f[2], f[3]), Vector3(b[0] * 0.92, b[2], b[3]), Vector3(-b[0] * 0.92, b[2], b[3])], bevel)

func _body_parts() -> void:
	var b := _b()
	var zz := _zz()
	var nz := -zz - 0.38       # кончик носа
	var tz := zz + 0.70        # задний борт
	# рама и пол
	_pair("black", 0.20, 0.32, nz + 0.1, tz - 0.1, -0.07, 0.20, 0.32, nz + 0.1, tz - 0.1, 0.06)
	for z: float in [-zz, 0.0, zz]:
		_box("black", -0.32, 0.32, -0.04, 0.03, z - 0.06, z + 0.06, 0.01)
	_box("trim", -0.64, 0.64, 0.03, 0.10, -0.52, 0.62)
	# нос
	_loft("paint", [0.31, 0.12, 0.52, nz], [0.45, 0.06, 0.74, -0.48], 0.04)
	_hexa("patch", [Vector3(-0.05, 0.60, -1.02), Vector3(0.33, 0.58, -1.08), Vector3(0.40, 0.72, -0.62), Vector3(-0.02, 0.72, -0.56),
		Vector3(-0.05, 0.655, -1.02), Vector3(0.33, 0.645, -1.08), Vector3(0.38, 0.75, -0.62), Vector3(-0.02, 0.755, -0.56)], 0.01)
	for q: Vector3 in [Vector3(-0.01, 0.665, -0.97), Vector3(0.29, 0.655, -1.02), Vector3(0.33, 0.745, -0.66), Vector3(0.02, 0.755, -0.61)]:
		_cyl("bone", q, Vector3.UP, 0.018, 0.02)
	# мотор торчит из капота, над ним воздухозаборник
	_box("black", -0.17, 0.17, 0.5, 0.80, -1.34, -0.88, 0.02)
	_box("rim", -0.20, 0.20, 0.70, 0.76, -1.30, -0.92, 0.015)
	_hexa("rim", [Vector3(-0.19, 0.80, -1.34), Vector3(0.19, 0.80, -1.34), Vector3(0.13, 0.80, -0.88), Vector3(-0.13, 0.80, -0.88),
		Vector3(-0.17, 1.03, -1.40), Vector3(0.17, 1.03, -1.40), Vector3(0.10, 0.90, -0.88), Vector3(-0.10, 0.90, -0.88)], 0.03)
	_hexa("black", [Vector3(-0.15, 0.835, -1.365), Vector3(0.15, 0.835, -1.365), Vector3(0.12, 0.835, -1.2), Vector3(-0.12, 0.835, -1.2),
		Vector3(-0.135, 0.995, -1.41), Vector3(0.135, 0.995, -1.41), Vector3(0.12, 0.97, -1.2), Vector3(-0.12, 0.97, -1.2)], 0.0)
	# трубы: по три на сторону, все разной длины
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var z := -1.24 + 0.17 * float(k)
			var up: float = [0.30, 0.44, 0.36][k] if s < 0.0 else [0.40, 0.33, 0.50][k]
			var p0 := Vector3(s * 0.30, 0.50, z)
			var p1 := Vector3(s * 0.45, 0.62, z + 0.04)
			var p2 := Vector3(s * 0.52, 0.62 + up, z + 0.14)
			_beam("pipe", p0, p1, 0.075)
			_beam("pipe", p1, p2, 0.075)
			_cyl("pipe", p1, Vector3.UP, 0.04, 0.07)
			_cyl("black", p2, (p2 - p1).normalized(), 0.028, 0.012)
	# морда: решётка, сонные фары — одна больше другой
	_box("black", -0.23, 0.23, 0.17, 0.44, nz - 0.03, nz + 0.03, 0.01)
	for k in 5:
		var x := -0.18 + 0.09 * float(k)
		_beam("rim", Vector3(x, 0.18, nz - 0.035), Vector3(x + 0.015, 0.43, nz - 0.035), 0.022)
	for q: Array in [[-0.27, 0.60, 0.175, 0.24], [0.29, 0.58, 0.125, -0.16]]:
		var c := Vector3(q[0], q[1], nz + 0.02)
		var r: float = q[2]
		_cyl("trim", c + Vector3(0, 0, 0.08), Vector3.BACK, r * 0.75, 0.2, r)
		_cyl("rim", c, Vector3.BACK, r, 0.10)
		_cyl("lamp", c - Vector3(0, 0, 0.055), Vector3.BACK, r * 0.84, 0.03)
		if b.eyelids:
			var t: float = q[3] * r       # наклон века
			var y := c.y + r * 0.12
			_hexa("paint", [Vector3(c.x - r * 1.08, y - t, c.z - 0.10), Vector3(c.x + r * 1.08, y + t, c.z - 0.10), Vector3(c.x + r * 1.08, y + t, c.z + 0.06), Vector3(c.x - r * 1.08, y - t, c.z + 0.06),
				Vector3(c.x - r * 0.72, c.y + r * 1.12, c.z - 0.07), Vector3(c.x + r * 0.72, c.y + r * 1.12, c.z - 0.07), Vector3(c.x + r * 0.72, c.y + r * 1.12, c.z + 0.06), Vector3(c.x - r * 0.72, c.y + r * 1.12, c.z + 0.06)], 0.02)
	# бампер-челюсть
	_loft("trim", [0.37, -0.08, 0.10, nz - 0.20], [0.33, -0.06, 0.12, nz + 0.12], 0.03)
	if b.teeth:
		var ts := [0.17, 0.09, 0.12, 0.07, 0.11, 0.08, 0.20] if real else [0.20, 0.12, 0.16, 0.12, 0.24]   # кубикам нужны щели пошире
		for k in ts.size():
			var x := -0.31 + 0.62 * float(k) / float(ts.size() - 1)
			var w := 0.042
			_taper("bone", x - w, x + w, nz - 0.20, nz - 0.13, 0.09, x - 0.012, x + 0.012, nz - 0.19, nz - 0.165, 0.10 + float(ts[k]), 0.008)
	# черепок на носу
	_box("bone", -0.07, 0.07, 0.56, 0.68, nz + 0.10, nz + 0.23, 0.03)
	_box("bone", -0.045, 0.045, 0.52, 0.58, nz + 0.09, nz + 0.18, 0.012)
	for s: float in [-1.0, 1.0]:
		_cyl("black", Vector3(s * 0.032, 0.625, nz + 0.10), Vector3.BACK, 0.021, 0.012)
	# кабина: дверь слева своя, справа чужая
	_box("paint", -0.66, 0.66, 0.06, 0.80, -0.56, -0.47, 0.03)
	_box("trim", -0.60, 0.60, 0.62, 0.84, -0.48, -0.34, 0.03)
	_box("paint", -0.71, -0.64, 0.02, 0.62, -0.54, 0.62, 0.025)
	_box("patch", 0.64, 0.71, 0.02, 0.60, -0.54, 0.62, 0.025)
	for s: float in [-1.0, 1.0]:
		_box("accent", s * 0.713 - 0.006, s * 0.713 + 0.006, 0.10, 0.15, -0.52, 0.60, 0.0)
		_box("rim", s * 0.725 - 0.015, s * 0.725 + 0.015, 0.50, 0.53, 0.36, 0.50, 0.006)
		_box("black", s * 0.52 - 0.34 * float(s < 0.0) + 0.0, s * 0.52 + 0.34 * float(s > 0.0), 0.0, 0.03, 0.62, 0.66, 0.0)
		_beam("black", Vector3(s * 0.74, -0.02, -0.50), Vector3(s * 0.74, -0.02, 0.58), 0.07)   # подножка-труба
		_beam("black", Vector3(s * 0.32, 0.0, -0.30), Vector3(s * 0.74, -0.02, -0.30), 0.05)
		_beam("black", Vector3(s * 0.32, 0.0, 0.40), Vector3(s * 0.74, -0.02, 0.40), 0.05)
	# лобовая рама чуть перекошена
	var tl := Vector3(-0.56, 1.30, -0.36)
	var tr := Vector3(0.58, 1.24, -0.36)
	_beam("black", Vector3(-0.60, 0.78, -0.52), tl, 0.05)
	_beam("black", Vector3(0.60, 0.78, -0.52), tr, 0.05)
	_beam("black", tl, tr, 0.05)
	if def.glass:
		_hexa("glass", [Vector3(-0.58, 0.80, -0.525), Vector3(0.58, 0.80, -0.525), Vector3(0.58, 0.80, -0.515), Vector3(-0.58, 0.80, -0.515),
			Vector3(-0.54, 1.28, -0.372), Vector3(0.56, 1.22, -0.372), Vector3(0.56, 1.22, -0.362), Vector3(-0.54, 1.28, -0.362)], 0.0)
	# сиденья: водительское и кресло из чьей-то гостиной
	_box("seat", -0.56, -0.12, 0.26, 0.42, -0.10, 0.40, 0.05)
	_taper("seat", -0.56, -0.12, 0.34, 0.46, 0.40, -0.53, -0.15, 0.44, 0.54, 1.02, 0.04)
	_box("patch", 0.08, 0.60, 0.24, 0.42, -0.12, 0.42, 0.06)
	_taper("patch", 0.08, 0.60, 0.36, 0.48, 0.40, 0.10, 0.58, 0.42, 0.55, 0.96, 0.05)
	for x: float in [0.09, 0.59]:
		_box("patch", x - 0.05, x + 0.05, 0.40, 0.56, -0.10, 0.40, 0.04)
	# дуга за сиденьями
	for s: float in [-1.0, 1.0]:
		_beam("black", Vector3(s * 0.66, 0.05, 0.60), Vector3(s * 0.60, 1.52, 0.56), 0.075)
		_beam("black", Vector3(s * 0.60, 1.50, 0.56), Vector3(s * 0.80, 1.0, tz - 0.45), 0.06)
	_beam("black", Vector3(-0.60, 1.52, 0.56), Vector3(0.60, 1.52, 0.56), 0.075)
	# прожекторы: один без стекла, один криво висит
	for q: Array in [[-0.44, 0.10, 0.0, "lamp"], [-0.18, 0.085, 0.0, "black"], [0.10, 0.11, 0.05, "lamp"], [0.42, 0.075, -0.35, "lamp"]]:
		var ax := Vector3(q[2], q[2], 1.0).normalized()
		var c := Vector3(q[0], 1.56 + float(q[1]), 0.52)
		_cyl("trim", c, ax, float(q[1]) * 0.7, 0.13, float(q[1]))
		_cyl("rim", c - ax * 0.05, ax, q[1], 0.05)
		_cyl(q[3], c - ax * 0.078, ax, float(q[1]) * 0.82, 0.015)
	if b.horns:
		for q: Array in [[Vector3(-0.70, 1.32, 0.52), Vector3(-0.35, 0.08, -1.0), 0.17], [Vector3(-0.72, 1.06, 0.60), Vector3(-0.8, 0.0, -0.55), 0.13]]:
			var ax := (q[1] as Vector3).normalized()
			var c: Vector3 = q[0]
			_cyl("accent", c + ax * 0.10, ax, 0.035, 0.28, q[2])
			_cyl("black", c + ax * 0.236, ax, float(q[2]) * 0.86, 0.012)
			_cyl("black", c - ax * 0.10, ax, 0.06, 0.12)
	# кузов-корыто: борта сначала отвесные (мимо колёс), выше — вразвалку
	_box("trim", -0.64, 0.64, 0.29, 0.36, 0.62, tz, 0.01)
	for s: float in [-1.0, 1.0]:
		var m := "paint"
		_side_wall(m, s, 0.60, 0.65, 0.30, 0.60, 0.65, 0.76, 0.64, tz)
		_side_wall(m, s, 0.60, 0.65, 0.75, 0.84, 0.90, 1.02, 0.64, tz)
		_beam("black", Vector3(s * 0.87, 1.03, 0.62), Vector3(s * 0.87, 1.03, tz), 0.06)
		_box("tail", s * 0.50 - 0.07, s * 0.50 + 0.07, 0.40, 0.40 + (0.10 if s < 0.0 else 0.16), tz + 0.03, tz + 0.06, 0.015)
	_side_wall("patch", 1.0, 0.655, 0.665, 0.80, 0.86, 0.905, 0.99, zz - 0.42, zz + 0.12)
	_hexa("paint", [Vector3(-0.64, 0.30, tz - 0.03), Vector3(0.64, 0.30, tz - 0.03), Vector3(0.64, 0.30, tz + 0.03), Vector3(-0.64, 0.30, tz + 0.03),
		Vector3(-0.66, 0.76, tz - 0.03), Vector3(0.66, 0.76, tz - 0.03), Vector3(0.66, 0.76, tz + 0.03), Vector3(-0.66, 0.76, tz + 0.03)], 0.015)
	_hexa("patch", [Vector3(-0.66, 0.76, tz - 0.03), Vector3(0.66, 0.76, tz - 0.03), Vector3(0.66, 0.76, tz + 0.03), Vector3(-0.66, 0.76, tz + 0.03),
		Vector3(-0.88, 1.0, tz - 0.03), Vector3(0.88, 1.0, tz - 0.03), Vector3(0.88, 1.0, tz + 0.03), Vector3(-0.88, 1.0, tz + 0.03)], 0.015)
	_box("paint", -0.62, 0.62, 0.30, 0.80, 0.61, 0.66, 0.015)
	# сзади снизу: канистры и выхлоп
	_box("black", -0.44, 0.44, 0.06, 0.12, tz - 0.2, tz + 0.18, 0.01)
	_box("accent", -0.36, -0.08, 0.12, 0.40, tz + 0.03, tz + 0.17, 0.03)
	_box("bone", 0.02, 0.28, 0.12, 0.36, tz + 0.03, tz + 0.17, 0.03)
	_beam("black", Vector3(-0.26, 0.42, tz + 0.10), Vector3(-0.16, 0.42, tz + 0.10), 0.03)
	_beam("black", Vector3(0.10, 0.38, tz + 0.10), Vector3(0.20, 0.38, tz + 0.10), 0.03)

# стенка борта: внизу от x0 до x1, вверху от X0 до X1
func _side_wall(m: String, s: float, x0: float, x1: float, y0: float, X0: float, X1: float, y1: float, z0: float, z1: float) -> void:
	if s < 0.0:
		_taper(m, -x1, -x0, z0, z1, y0, -X1, -X0, z0, z1, y1, 0.012)
	else:
		_taper(m, x0, x1, z0, z1, y0, X0, X1, z0, z1, y1, 0.012)

# надписи; зовут и отдельно, когда слово меняют в пульте
func _signs() -> void:
	for ch in get_children():
		if ch is Label3D:
			remove_child(ch)
			ch.queue_free()
	var b := _b()
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 1.4
	f.variation_transform = Transform2D(Vector2(1, 0.12), Vector2(0.1, 1), Vector2.ZERO)   # от руки, с наклоном
	var o := 0.0 if real else cube_m * 1.1   # кубики чуть выступают за гладкую деталь
	_sign(b.door_text, f, Vector3(-0.716 - o, _h() + 0.32, 0.06), -PI * 0.5, 0.33, 1.04)
	_sign(b.door_text, f, Vector3(0.716 + o, _h() + 0.32, 0.06), PI * 0.5, 0.33, 1.04)
	_sign(b.tail_text, f, Vector3(0, _h() + 0.88, _zz() + 0.736 + o), 0.0, 0.17, 1.3)

# слово любой длины в поле w × h: строки делятся так, чтобы буквы вышли крупнее, длинное слово сжимается, потом мельчает
func _sign(t: String, f: Font, at: Vector3, yaw: float, h: float, w: float) -> void:
	var words := t.strip_edges().split(" ", false)
	if words.is_empty():
		return
	const STEP := 122.0   # между строками, в точках шрифта размером 128
	const CAPS := "ЁЙ"
	const TAILS := "ДЦЩдруцщфgjpqyQ,;"
	var best := 0.0
	var txt := ""
	var thin := 1.0
	var dy := 0.0
	for n in range(1, mini(words.size(), 4) + 1):
		var s := _split(words, n, f)
		var wide := 1.0
		for line in s.split("\n"):
			wide = maxf(wide, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x + 14.0)
		var ends := s.split("\n")
		var up := 26.0 if _has(ends[0], CAPS) else 0.0              # точки над Ё
		var down := 26.0 if _has(ends[-1], TAILS) else 0.0          # хвостики у «р» и «у»
		var by_h := h / (95.0 + up + down + STEP * (n - 1))
		var k := minf(by_h, w / (wide * 0.7))
		if k > best * 1.05:
			best = k
			txt = s
			thin = minf(1.0, w / (wide * k))
			dy = (down - up) * 0.5 * k
	_text(txt, f, at + Vector3(0, dy, 0), yaw, h, w, _b().bone_color)
	var l := get_child(get_child_count() - 1) as Label3D
	l.pixel_size = best
	l.line_spacing = STEP - f.get_height(128)
	l.scale.x = thin
	l.shaded = true   # иначе ночью надписи светятся

func _has(t: String, any: String) -> bool:
	for c in any:
		if t.contains(c):
			return true
	return false

# разложить слова на n строк поровну
func _split(words: PackedStringArray, n: int, f: Font) -> String:
	var full := f.get_string_size(" ".join(words), HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x
	var out := ""
	var line := 1
	for i in words.size():
		if i == 0:
			out = words[0]
			continue
		var past := f.get_string_size(" ".join(words.slice(0, i + 1)), HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x - f.get_string_size(words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x * 0.5
		if line < n and (past > full * line / n or words.size() - i <= n - line):
			out += "\n"
			line += 1
		else:
			out += " "
		out += words[i]
	return out

func _flag() -> void:
	_whip = Node3D.new()
	_whip.position = Vector3(0.62, 1.5, 0.58)
	_rig.add_child(_whip)
	_parts = []
	var mid := Vector3.ZERO if real else Vector3(cube_m, 0, cube_m) * 0.5   # через середину кубика: прут толщиной в один
	_beam("black", mid, mid + Vector3(0, 1.15, 0), 0.022)
	_cyl("rim", Vector3(0, 0.05, 0), Vector3.UP, 0.03, 0.12)
	_cyl("bone", Vector3(0, 1.17, 0), Vector3.UP, 0.03, 0.06)
	_add_mesh(_whip, _parts)
	var q := PlaneMesh.new()
	q.orientation = PlaneMesh.FACE_X
	q.size = Vector2(0.46, 0.27)
	q.subdivide_width = 8
	q.subdivide_depth = 8
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 col : source_color;
void vertex() {
	float k = VERTEX.z + 0.23;
	VERTEX.x += sin(k * 14.0 - TIME * 9.0) * 0.12 * k;
	VERTEX.y *= 1.0 - k * 1.1;
}
void fragment() { ALBEDO = col; ROUGHNESS = 0.9; }"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col", _b().accent_color)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(0, 0.98, 0.24)
	_whip.add_child(mi)

# ───── ПОДВЕСКА: рычаг и пружина тянутся за колесом ─────

func _arms_build() -> void:
	var tube: Array[Dictionary] = []
	_parts = tube
	_cyl("black", Vector3(0, SPRING_LEN * 0.5, 0), Vector3.UP, 0.045, SPRING_LEN)
	var coil: Array[Dictionary] = []
	_parts = coil
	_cyl("rim", Vector3(0, SPRING_LEN * 0.5, 0), Vector3.UP, 0.028, SPRING_LEN)
	for k in 7:
		_cyl("accent", Vector3(0, SPRING_LEN * (0.16 + 0.11 * float(k)), 0), Vector3.UP, 0.068, 0.028)
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var z := -_zz() if i < 2 else _zz()
		for q: Array in [[tube, Vector3(s * 0.28, 0.0, z - 0.16)], [tube, Vector3(s * 0.28, 0.0, z + 0.16)], [coil, Vector3(s * 0.40, 0.46, z)]]:
			var n := Node3D.new()
			_rig.add_child(n)
			if i == 0:
				var parts: Array[Dictionary] = q[0]
				_add_mesh(n, parts)
			else:
				for ch in (_arms[_arms.size() % 3]["n"] as Node3D).get_children():
					n.add_child(ch.duplicate())
			_arms.append({"i": i, "top": q[1], "n": n, "len": SPRING_LEN})

# ───── КОЛЕСО: ось X, наружу +X. Сетка одна на всех, у одного колеса диск чужой ─────

func _wheel_all() -> void:
	if def.own_wheel != null:
		for w: Node3D in _wheels:
			w.add_child(def.own_wheel.instantiate())
		return
	_wheel_make(_wheels[0], "accent")
	for i in [1, 2]:
		for ch in _wheels[0].get_children():
			_wheels[i].add_child(ch.duplicate())
	_wheel_make(_wheels[3], "bone")

func _wheel_make(n: Node3D, disc: String) -> void:
	_parts = []
	var R := def.wheel_radius
	var W := def.wheel_width
	# баллон: середина и два скруглённых плеча
	_cyl("tire", Vector3.ZERO, Vector3.RIGHT, R * 0.90, W * 0.62)
	for s: float in [-1.0, 1.0]:
		_cyl("tire", Vector3(s * W * 0.38, 0, 0), Vector3.RIGHT * s, R * 0.90, W * 0.14, R * 0.83)
		_cyl("tire", Vector3(s * W * 0.47, 0, 0), Vector3.RIGHT * s, R * 0.83, W * 0.05, R * 0.66)
	# грунтозацепы: ёлочкой, крупные, заходят на бок
	var nt := 14 if real else 10
	for k in nt:
		for s: float in [-1.0, 1.0]:
			var a := TAU * (float(k) + (0.5 if s > 0.0 else 0.0)) / float(nt)
			var up := Vector3(0, cos(a), sin(a))
			var tn := Vector3(0, -sin(a), cos(a))
			var e := R * 0.082
			var c: Array = []
			for y: float in [R * 0.80, R]:
				var wide := W * (0.52 if y < R else 0.47)
				for q: Vector2 in [Vector2(0.015, -e - R * 0.10), Vector2(wide, -e), Vector2(wide, e), Vector2(0.015, e - R * 0.10)]:
					c.append(up * y + tn * q.y + Vector3(q.x * s, 0, 0))
			if s < 0.0:
				c = [c[1], c[0], c[3], c[2], c[5], c[4], c[7], c[6]]
			_hexa("tire", c, 0.012)
	# диск: глубокая чаша с болтами по ободу
	_cyl("rim", Vector3(W * 0.47, 0, 0), Vector3.RIGHT, R * 0.62, W * 0.12)
	_cyl(disc, Vector3(W * 0.535, 0, 0), Vector3.RIGHT, R * 0.60, 0.012, R * 0.57)
	_cyl("black", Vector3(W * 0.55, 0, 0), Vector3.RIGHT, R * 0.45, 0.012)
	for k in 10:
		var a := TAU * float(k) / 10.0
		_cyl("rim", Vector3(W * 0.55, cos(a) * R * 0.52, sin(a) * R * 0.52), Vector3.RIGHT, R * 0.035, 0.03)
	for k in 5:
		var a := TAU * float(k) / 5.0
		var d := Vector3(0, cos(a), sin(a))
		_beam(disc, Vector3(W * 0.55, 0, 0) + d * R * 0.08, Vector3(W * 0.55, 0, 0) + d * R * 0.46, R * 0.13)
	_cyl("rim", Vector3(W * 0.60, 0, 0), Vector3.RIGHT, R * 0.15, 0.09, R * 0.10)
	_add_mesh(n, _parts)
