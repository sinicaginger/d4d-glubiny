extends "res://scripts/dungeon/12z1b_dread_eye.gd"
# РУКА НА ГОРИЗОНТЕ: страшной ночью из-за гор медленно поднимается огромная рука из сухих чёрных корней. Пальцы шевелятся, иногда она тянется к герою
# и сжимается. Стоит сбоку от глаза, вместе с ним и переезжает. На рассвете уходит за горы.
# Настройки — config/dread.tres → «Рука на горизонте», кора и дымка — shaders/dread_hand.gdshader.

const DH_FINGERS := [   # где растёт на ладони, куда отведён, длины трёх костей, толщина
	[Vector3(-0.46, 0.62, 0.0), 0.34, [0.60, 0.52, 0.50], 0.12],
	[Vector3(-0.17, 0.80, 0.02), 0.11, [0.74, 0.62, 0.56], 0.13],
	[Vector3(0.14, 0.80, 0.02), -0.07, [0.82, 0.68, 0.60], 0.135],
	[Vector3(0.42, 0.68, 0.0), -0.27, [0.72, 0.60, 0.54], 0.125],
	[Vector3(0.50, 0.14, 0.05), -0.95, [0.56, 0.54, 0.50], 0.15],
]
var _dh: Node3D = null
var _dh_joint: Array = []     # на каждый палец — три сустава
var _dh_mat: ShaderMaterial = null
var _dh_up := 0.0             # насколько поднялась, 0..1
var _dh_az := 0.0
var _dh_side := 1.0
var _dh_eye_az := 99.0        # где был глаз, когда она вставала
var _dh_t := 0.0
var _dh_grab := 0.0           # сжимается: 0..1
var _dh_grab_t := 14.0
var _dh_low := 0.0            # край гор в той стороне, рад

func _fx_list() -> Array:
	return super() + [["res://shaders/dread_hand.gdshader", _dh_bone(0.2, 0.15, 1.0, 1)]]

func _dread_tick(delta: float) -> void:
	super(delta)
	_dh_tick(delta)

func _dh_tick(delta: float) -> void:
	var d := _dreadd()
	if not d.hand or _dread_air <= 0.05 or cam == null or player == null:
		if is_instance_valid(_dh) and _dh.visible:
			_dh.visible = false
		_dh_up = 0.0
		_dh_eye_az = 99.0
		return
	if not is_instance_valid(_dh):
		_dh_make()
	var eye_on: bool = d.eye and _eye_here
	var away := absf(angle_difference(_eye_az, _dh_eye_az)) > 0.02 if eye_on else false
	if _dh_eye_az > 90.0 or away and _dh_up <= 0.01:
		var look := -cam.global_transform.basis.z
		_dh_place(_eye_az if eye_on else atan2(look.x, look.z))
		_dh_eye_az = _eye_az if eye_on else 0.0
		away = false
	var want := smoothstep(0.55, 0.95, _dread_air / maxf(0.01, d.strength)) if not away else 0.0
	_dh_up = move_toward(_dh_up, want, delta / (11.0 if want > 0.5 else 4.0 if not away else 0.5))
	_dh_t += delta
	_dh_grab_t -= delta
	if _dh_grab_t <= 0.0:
		_dh_grab_t = randf_range(18.0, 40.0)
	var pull := smoothstep(7.0, 4.5, _dh_grab_t) * smoothstep(0.0, 2.5, _dh_grab_t)   # тянется и медленно сжимается, потом отпускает
	_dh_grab = lerpf(_dh_grab, pull, 1.0 - exp(-delta * 1.6))
	_dh_pose()
	var r := maxf(50.0, cam.far * 0.8)
	var s := r * tan(d.hand_size) / 2.9   # рука в своих мерах высотой 2.9 над запястьем
	var e := _dh_up * _dh_up * (3.0 - 2.0 * _dh_up)
	var foot := r * tan(_dh_low) - s * (-0.3 + 3.4 * (1.0 - e))
	var dir := Vector3(sin(_dh_az), 0.0, cos(_dh_az))
	var sway := sin(_dh_t * 0.23) * 0.05
	var b := Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.BACK, -_dh_side * 0.12 + sway) * Basis(Vector3.RIGHT, 0.08 + 0.22 * _dh_grab + 0.04 * sin(_dh_t * 0.31))
	_dh.visible = not get_tree().root.disable_3d and _dh_up > 0.0
	_dh.global_transform = Transform3D(b.scaled_local(Vector3(_dh_side, 1.0, 1.0) * s), cam.global_position + dir * r + Vector3.UP * foot)
	_dh_mat.set_shader_parameter("base_y", cam.global_position.y + r * tan(_dh_low) - s * 0.2)
	_dh_mat.set_shader_parameter("mist_h", s * 1.5)
	_dh_mat.set_shader_parameter("light", 0.3 / maxf(0.05, _surf_env.tonemap_exposure))
	_dh_mat.set_shader_parameter("body_color", d.hand_color)
	_dh_mat.set_shader_parameter("rim_color", d.hand_rim)
	_dh_mat.set_shader_parameter("mist_color", d.hand_mist)

# сбоку от глаза, с той стороны, где горы ниже
func _dh_place(az: float) -> void:
	var best := INF
	var from := cam.global_position
	for side: float in [-1.0, 1.0]:
		var a := az + side * (_dreadd().eye_size * 0.5 + 0.3 + _dreadd().hand_size * 0.25)
		var hill := 0.0
		for k in 5:
			for j in 22:
				var far := 12.0 + 6.0 * j + 0.5 * j * j
				var p := from + Vector3(sin(a + (k - 2) * 0.06), 0.0, cos(a + (k - 2) * 0.06)) * far
				hill = maxf(hill, atan2(_surf_raw(p.x, p.z) + 3.0 - from.y, far))   # и деревья на них
		if hill < best:
			best = hill
			_dh_az = a
			_dh_side = side
			_dh_low = clampf(hill, 0.0, 0.7)

# пальцы живут каждый сам по себе
func _dh_pose() -> void:
	for i in _dh_joint.size():
		var j: Array = _dh_joint[i]
		var f: Array = DH_FINGERS[i]
		var w := sin(_dh_t * (0.37 + 0.05 * i) + i * 1.7) * 0.5 + sin(_dh_t * 0.91 + i * 2.9) * 0.2
		var thumb := i == 4
		var curl := 0.16 + 0.12 * w + _dh_grab * (0.34 if thumb else 0.42)
		(j[0] as Node3D).basis = Basis(Vector3.BACK, float(f[1]) * (1.0 - 0.45 * _dh_grab)) * Basis(Vector3.RIGHT, curl * 0.7)
		(j[1] as Node3D).basis = Basis(Vector3.RIGHT, 0.18 + curl * 1.1)
		(j[2] as Node3D).basis = Basis(Vector3.RIGHT, 0.24 + curl * 1.0)

func _dh_make() -> void:
	_dh_mat = ShaderMaterial.new()
	_dh_mat.shader = load("res://shaders/dread_hand.gdshader")
	_dh_mat.render_priority = -93   # поверх неба, глаза и зарниц, за горами
	_dh = Node3D.new()
	_dh.name = "DreadHand"
	world_root.add_child(_dh)
	_dh_joint.clear()
	# предплечье и ладонь: несколько стволов рядом
	for a: Array in [[Vector3(-0.13, -1.6, 0.0), 0.02, 0.26, 0.22, 1.8], [Vector3(0.15, -1.6, -0.04), -0.03, 0.24, 0.2, 1.8], [Vector3(0.0, -1.6, 0.13), 0.0, 0.2, 0.2, 1.75],
			[Vector3(-0.16, -0.02, 0.0), 0.42, 0.2, 0.17, 0.74], [Vector3(-0.06, 0.0, 0.03), 0.14, 0.22, 0.19, 0.84], [Vector3(0.06, 0.0, 0.03), -0.1, 0.22, 0.19, 0.84],
			[Vector3(0.14, 0.0, 0.0), -0.38, 0.2, 0.17, 0.76], [Vector3(0.12, -0.12, 0.05), -1.0, 0.18, 0.18, 0.5], [Vector3(0.0, 0.1, -0.05), 0.0, 0.34, 0.3, 0.6]]:
		var n := _dh_part(_dh, _dh_bone(a[2], a[3], a[4], _dh.get_child_count()))
		n.position = a[0]
		n.basis = Basis(Vector3.BACK, a[1])
	for i in DH_FINGERS.size():
		var f: Array = DH_FINGERS[i]
		var up: Node3D = _dh
		var at: Vector3 = f[0]
		var th: float = f[3]
		var js: Array = []
		for k in 3:
			var j := Node3D.new()
			up.add_child(j)
			j.position = at
			var l: float = f[2][k]
			var last := k == 2
			_dh_part(j, _dh_bone(th * (1.0 - 0.2 * k), th * (0.8 - 0.2 * k) if not last else 0.015, l, i * 3 + k + 20))
			js.append(j)
			up = j
			at = Vector3(0.0, l * 0.97, 0.0)
		_dh_joint.append(js)

func _dh_part(to: Node3D, m: Mesh) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = _dh_mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.extra_cull_margin = 4000.0
	to.add_child(n)
	return n

# кость: корявый корень вдоль Y, с узлом у сустава
func _dh_bone(r0: float, r1: float, l: float, sd: int) -> ArrayMesh:
	var fn := FastNoiseLite.new()
	fn.seed = sd
	fn.frequency = 1.7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RI := 11
	const SI := 12
	for i in RI:
		var t := float(i) / (RI - 1)
		var y := lerpf(-r0 * 0.6, l, t)
		var r := lerpf(r0, r1, t) * (1.0 + 0.32 * exp(-pow(t / 0.13, 2.0)) - 0.14 * sin(PI * t))
		if i == 0:
			r *= 0.35
		elif i == RI - 1:
			r *= 0.55
		for s in SI:
			var a := TAU * s / SI + t * 0.7
			var k := r * (1.0 + 0.30 * fn.get_noise_3d(cos(a) * 1.2, y * 1.6, sin(a) * 1.2) + 0.13 * sin(a * 4.0 + sd))
			st.set_smooth_group(0)
			st.add_vertex(Vector3(cos(a) * k, y, sin(a) * k))
	for i in RI - 1:
		for s in SI:
			var p := i * SI + s
			var q := i * SI + (s + 1) % SI
			for ix: int in [p, p + SI, q, q, p + SI, q + SI]:
				st.add_index(ix)
	st.generate_normals()
	return st.commit()
