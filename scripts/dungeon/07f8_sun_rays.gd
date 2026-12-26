extends "res://scripts/dungeon/07f7_horizon.gd"
# ГЛУБИНЫ · НАДМИР · ЛУЧИ СОЛНЦА: свет пробивается между деревьями, скалами и облаками, ночью — от луны.
# Настройки — config/day_cycle.tres → «Лучи солнца», сила — sun_rays у каждой фазы (или у биома со своим небом).
# Выключить — окно «Настройки» → «Лучи солнца». Шейдер — shaders/sun_rays.gdshader.
# Солнце далеко за краем экрана, за спиной или закрыто тучами — веер спрятан и не стоит ничего.

const RAY_SPOKES := 192
const RAY_RINGS := 10
const RAY_EDGE := 0.45      # на сколько высот экрана солнце может уйти за край, пока лучи видны
var _rays_mi: MeshInstance3D = null
var _rays_mat: ShaderMaterial = null
var _rays_want := 0.0       # сила по времени суток, биому и погоде
var _rays_k := 1.0          # гаснут, пока солнце перескакивает на новое место (вечером его сменяет луна)
var _rays_dir := Vector3.ZERO

# цвет и сила: зовёт смена суток (12b_world.gd _day_tick), 5 раз в секунду
func _rays_set(power: float, tint: Color, exposure: float) -> void:
	_rays_want = power if bool(Gfx.value("rays")) else 0.0
	if _rays_want <= 0.001:
		return
	if _rays_mi == null or not is_instance_valid(_rays_mi):
		_rays_build()
	var dc: DayCycleDef = call("_cycle")
	var lum := maxf(0.05, tint.get_luminance())
	var c := Color.WHITE.lerp(tint / lum, dc.rays_color)
	# экспозиция у фаз разная: делим на неё, чтобы сила 1 выглядела одинаково днём и ночью
	var k := power * 0.38 / maxf(0.05, exposure)
	# вид: [сила, длина, полосы, ширина, сияние, спад]
	var look: Array = [[1.0, 1.0, 1.0, 0.0, 0.0, 2.0], [0.75, 0.75, 0.0, 0.0, 1.0, 3.0], [0.6, 1.0, 2.6, 0.07, 0.0, 2.0],
		[0.0, 1.0, 0.0, 0.0, 0.0, 2.0], [0.35, 1.0, 1.0, 0.0, 0.0, 2.0]][clampi(dc.rays_look, 0, 4)]
	_rays_mat.set_shader_parameter("col", Vector3(c.r, c.g, c.b) * k * float(look[0]))
	_rays_mat.set_shader_parameter("reach", dc.rays_length * float(look[1]))
	_rays_mat.set_shader_parameter("spread", dc.rays_spread)
	_rays_mat.set_shader_parameter("streaks", minf(1.0, dc.rays_streaks * float(look[2])))
	_rays_mat.set_shader_parameter("wide", float(look[3]))
	_rays_mat.set_shader_parameter("halo", float(look[4]))
	_rays_mat.set_shader_parameter("fade", float(look[5]))
	_beam_col = Vector3(c.r, c.g, c.b) * k

func _rays_tick(delta: float) -> void:
	_beams_tick()
	if _rays_mi == null or not is_instance_valid(_rays_mi):
		return
	var sn: DirectionalLight3D = call("_day_sun")
	if _rays_want <= 0.001 or not surface or cam == null or sn == null or _beams_on():
		_rays_mi.visible = false
		return
	var to := sn.global_transform.basis.z
	if _rays_dir == Vector3.ZERO or _rays_k <= 0.0 or _rays_dir.dot(to) > 0.9995:
		_rays_dir = to
		_rays_k = minf(1.0, _rays_k + delta * 1.5)
	else:
		_rays_k = maxf(0.0, _rays_k - delta * 1.5)
	# где солнце на экране, в высотах экрана от середины
	var v := cam.global_transform.basis.inverse() * _rays_dir
	var seen := 0.0
	if v.z < -0.05:
		var size := cam.get_viewport().get_visible_rect().size
		var half := 0.5 / tan(deg_to_rad(cam.fov) * 0.5)   # cam.fov — по высоте (keep_aspect по умолчанию)
		var p := Vector2(v.x, v.y) / -v.z * half
		var out := (p.abs() - Vector2(size.x / maxf(1.0, size.y), 1.0) * 0.5).max(Vector2.ZERO).length()
		seen = 1.0 - smoothstep(0.0, RAY_EDGE, out)
	seen *= _rays_k
	_rays_mi.visible = seen > 0.01
	if _rays_mi.visible:
		_rays_mi.global_position = cam.global_position
		_rays_mat.set_shader_parameter("sun_dir", _rays_dir)
		_rays_mat.set_shader_parameter("seen", seen)

func _rays_build() -> void:
	var uv := PackedVector2Array()
	var vv := PackedVector3Array()
	var ix := PackedInt32Array()
	var row := RAY_RINGS + 1
	for a in RAY_SPOKES + 1:
		for r in row:
			uv.append(Vector2(float(a) / RAY_SPOKES, float(r) / RAY_RINGS))
			vv.append(Vector3.ZERO)
			if a < RAY_SPOKES and r < RAY_RINGS:
				var i := a * row + r
				ix.append_array(PackedInt32Array([i, i + 1, i + row, i + 1, i + row + 1, i + row]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_rays_mat = ShaderMaterial.new()
	_rays_mat.shader = load("res://shaders/sun_rays.gdshader")
	_rays_mat.render_priority = 100   # поверх воды, дыма и облаков
	_rays_mat.set_shader_parameter("spokes", float(RAY_SPOKES))
	_rays_mi = MeshInstance3D.new()
	_rays_mi.name = "SunRays"
	_rays_mi.mesh = m
	_rays_mi.material_override = _rays_mat
	_rays_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rays_mi.custom_aabb = AABB(Vector3.ONE * -50.0, Vector3.ONE * 100.0)
	_rays_mi.visible = false
	world_root.add_child(_rays_mi)

# ───── СТОЛБЫ У ДЕРЕВЬЕВ (rays_look) ─────
# Косые полосы света стоят в самом мире, возле стволов рядом с камерой. Экран для них не читается: это обычные прозрачные полосы.

const BEAM_R := 24          # клеток вокруг камеры
const BEAM_MAX := 90
var _beam_mi: MultiMeshInstance3D = null
var _beam_mat: ShaderMaterial = null
var _beam_at := Vector2i(-99999, 0)
var _beam_col := Vector3.ONE

func _beams_on() -> bool:
	return (call("_cycle") as DayCycleDef).rays_look == 3

func _beams_tick() -> void:
	var sn: DirectionalLight3D = call("_day_sun")
	if not _beams_on() or _rays_want <= 0.001 or not surface or cam == null or sn == null:
		if is_instance_valid(_beam_mi):
			_beam_mi.visible = false
		return
	if not is_instance_valid(_beam_mi):
		_beam_at = Vector2i(-99999, 0)
		_beam_mat = ShaderMaterial.new()
		_beam_mat.shader = load("res://shaders/sun_beams.gdshader")
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q
		mm.instance_count = BEAM_MAX
		_beam_mi = MultiMeshInstance3D.new()
		_beam_mi.name = "SunBeams"
		_beam_mi.multimesh = mm
		_beam_mi.material_override = _beam_mat
		_beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(_beam_mi)
	var pc := _cell_of(cam.global_position)
	if (pc - _beam_at).length_squared() > 16:   # прошли 8 м — расставить заново
		_beam_at = pc
		_beams_place(pc)
	var to := sn.global_transform.basis.z
	# у самого горизонта столбы легли бы на землю: не ниже 28 градусов
	var up := maxf(to.y, sin(deg_to_rad(28.0)))
	var flat := Vector3(to.x, 0.0, to.z).normalized() * sqrt(1.0 - up * up)
	_beam_mat.set_shader_parameter("axis", Vector3(flat.x, up, flat.z))
	_beam_mat.set_shader_parameter("col", _beam_col * _rays_k)
	_beam_mi.visible = true

func _beams_place(pc: Vector2i) -> void:
	var mm := _beam_mi.multimesh
	var spots: Array = []
	for y in range(pc.y - BEAM_R, pc.y + BEAM_R + 1):
		for x in range(pc.x - BEAM_R, pc.x + BEAM_R + 1):
			var c := Vector2i(x, y)
			if surf_props.get(c, "") == "tree" and c.distance_squared_to(pc) <= BEAM_R * BEAM_R:
				spots.append(c)
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(pc) < b.distance_squared_to(pc))
	var n := 0
	for c: Vector2i in spots:
		var h := hash(c)   # у дерева столбы всегда на одних и тех же местах
		for i in 2 + h % 2:
			if n >= BEAM_MAX:
				break
			var r := hash(h + i * 7919)
			var p := (Vector2(c) + Vector2(0.5, 0.5)) * CELL + Vector2.from_angle(float(r % 628) / 100.0) * (2.5 + float((r >> 10) % 100) * 0.035)
			var size := Vector3(1.0 + float((r >> 17) % 100) * 0.018, 17.0 + float((r >> 5) % 100) * 0.08, 1.0)
			mm.set_instance_transform(n, Transform3D(Basis.from_scale(size), Vector3(p.x, _surf_raw(p.x, p.y) - 0.3, p.y)))
			n += 1
	mm.visible_instance_count = n
	var a := Vector3((float(pc.x) - BEAM_R) * CELL - 12.0, -60.0, (float(pc.y) - BEAM_R) * CELL - 12.0)
	_beam_mi.custom_aabb = AABB(a, Vector3(BEAM_R * 2.0 * CELL + 24.0, 400.0, BEAM_R * 2.0 * CELL + 24.0))
