extends "res://scripts/dungeon/07f3_water.gd"
# ГЛУБИНЫ · КОСТРЫ: огонь и дым. Настройки — config/fire.tres (FireDef), шейдеры — shaders/campfire*.gdshader.
# Каждый костёр — один меш огня и один меш дыма (MultiMesh общий на всех): всё движение считает видеокарта, коду делать почти нечего.
# Брёвна и камни строит тот, кто ставит костёр; огонь добавляет _fire_add, высокий дым над находкой — _smoke_add.

const FIRE := "res://config/fire.tres"
const FIRE_AWAY := 220.0      # дальше этого огонь не рисуется, м
const FIRE_FLICK := 60.0      # свет дрожит только у ближних костров, м

var _fire_all: Array = []     # {node, vox, real, smoke, light, energy}
var _smoke_all: Array = []    # {node, soft, cubes, make}: высокий дым; make() собирает столб из кубиков
var _fire_mat: ShaderMaterial
var _smoke_mat: ShaderMaterial
var _fire_pics := PicTex.new()
var _fire_mm: MultiMesh
var _smoke_mm := {}           # сколько клубов → MultiMesh
var _fire_wind := Vector2.ZERO
var _fire_grass := false      # появились новые костры: трава у них выгорит
var _fire_t := 0.0
var _fire_t2 := 0.0

# файл держим в памяти: иначе Godot выбрасывает его сразу после вызова и читает с диска заново каждый кадр (~19 мс).
# Правки на ходу приходят сами: Game.reread меняет этот же объект
var _fire_d: FireDef

func _fire_def() -> FireDef:
	if _fire_d == null:
		_fire_d = load(FIRE) as FireDef if ResourceLoader.exists(FIRE) else null
		if _fire_d == null:
			_fire_d = FireDef.new()
	return _fire_d

# огонь костра на земле в точке p. tip — у огня из кубиков есть верхушка; smokes — дымит ли сам
func _fire_add(p: Vector3, light: OmniLight3D = null, tip := true, smokes := true, parent: Node3D = null) -> void:
	var root := Node3D.new()
	(parent if parent != null else world_root).add_child(root)
	var vox := Node3D.new()
	root.add_child(vox)
	_vox_begin()
	_rl_part(["torch", p + Vector3(0, 0.15, 0), 1.0])
	_rl_as("-")
	_vox_box(p + Vector3(-0.25, 0.2, -0.25), p + Vector3(0.25, 0.6, 0.25), Color(1.0, 0.55, 0.15))
	if tip:
		_vox_box(p + Vector3(-0.12, 0.6, -0.12), p + Vector3(0.12, 0.85, 0.12), Color(1.0, 0.85, 0.3))
	_vox_flush(vox)
	var e := {"node": root, "vox": vox, "pos": p, "real": null, "smoke": null, "smokes": smokes and surface,
		"light": light, "energy": light.light_energy if light != null else 0.0}
	_fire_all.append(e)
	_fire_grass = true
	_fire_show(e)

# костёр в точке p сложили: трава там снова растёт
func _fire_gone(p: Vector3) -> void:
	_fire_all = _fire_all.filter(func(e: Dictionary) -> bool: return (e["pos"] as Vector3).distance_to(p) > 0.05)
	_fire_grass = true
	_lit_grass()

# высокий дым (маяк находки): make() собирает прежний столб из кубиков. fire — внизу горит костёр
func _smoke_add(parent: Node3D, high: float, col: Color, fire: bool, make: Callable) -> Node3D:
	var root := Node3D.new()
	root.position.y = 0.9
	parent.add_child(root)
	var e := {"node": root, "high": high, "col": col, "fire": fire, "make": make, "soft": null, "cubes": null}
	_smoke_all.append(e)
	_smoke_show(e)
	return root

# ───── ЧТО ВИДНО СЕЙЧАС ─────

func _fire_show(e: Dictionary) -> void:
	var d := _fire_def()
	if d.fire and e["real"] == null:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = _fire_mesh()
		mi.material_override = _fire_material()
		mi.position = e["pos"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = FIRE_AWAY
		mi.sorting_offset = 0.6   # огонь поверх собственного дыма
		(e["node"] as Node3D).add_child(mi)
		e["real"] = mi
	(e["vox"] as Node3D).visible = not d.fire
	if e["real"] != null:
		var m: MultiMeshInstance3D = e["real"]
		m.visible = d.fire
		var r := d.fire_height * maxf(d.fire_width, 1.0) * 2.0
		m.custom_aabb = AABB(Vector3(-r, -0.5, -r), Vector3(r * 2.0, d.fire_height * 3.5 + 1.0, r * 2.0))
	var on := d.smoke and d.smoke_height > 0.0 and bool(e["smokes"])
	if on and e["smoke"] == null:
		e["smoke"] = _smoke_node(e["node"])
		(e["smoke"] as Node3D).position = (e["pos"] as Vector3) + Vector3(0, 0.75, 0)
	if e["smoke"] != null:
		var s: MultiMeshInstance3D = e["smoke"]
		s.visible = on
		if on:
			_smoke_shape(s, d, d.smoke_height, d.smoke_dense, d.smoke_far, true, d.smoke_color)

func _smoke_show(e: Dictionary) -> void:
	var d := _fire_def()
	var root: Node3D = e["node"]
	if d.smoke:
		if e["soft"] == null:
			e["soft"] = _smoke_node(root)
		_smoke_shape(e["soft"], d, e["high"], d.smoke_dense_far, 0.0, e["fire"], e["col"])
	elif e["cubes"] == null:
		e["cubes"] = (e["make"] as Callable).call()
		root.add_child(e["cubes"])
	if e["soft"] != null:
		(e["soft"] as Node3D).visible = d.smoke
	if e["cubes"] != null:
		(e["cubes"] as Node3D).visible = not d.smoke

func _smoke_node(parent: Node3D) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.material_override = _smoke_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _smoke_shape(mi: MultiMeshInstance3D, d: FireDef, high: float, dense: float, far: float, fire: bool, col: Color) -> void:
	mi.multimesh = _smoke_mesh(clampi(int(24.0 + high * 0.9), 24, 64))
	mi.set_instance_shader_parameter("shape", Vector4(high, dense, far, 1.0 if fire else 0.0))
	var c := col.srgb_to_linear()
	mi.set_instance_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	mi.visibility_range_end = far
	var r := high * (0.35 + d.smoke_spread + d.smoke_wind * 1.3) + 3.0
	mi.custom_aabb = AABB(Vector3(-r, -2, -r), Vector3(r * 2.0, high * (1.1 + d.smoke_spread * d.smoke_width) + 5.0, r * 2.0))

# ───── МЕШИ И МАТЕРИАЛЫ (одни на все костры) ─────

func _fire_quads(n: int) -> MultiMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in [0, 1, 2, 0, 2, 3]:
		var u: Vector2 = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)][i]
		st.set_uv(u)
		st.add_vertex(Vector3(u.x - 0.5, 1.0 - u.y, 0.0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = st.commit()
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D())
	return mm

func _fire_mesh() -> MultiMesh:
	var n := _fire_def().sparks
	if _fire_mm == null:
		_fire_mm = _fire_quads(44)   # зола, угли, задний и передний слой пламени, до 40 искр
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 4:
			_fire_mm.set_instance_custom_data(i, [Color(3, 0, 0), Color(1, 0, 0), Color(0, 0.43, 1), Color(0, 0, 0)][i])
		for i in range(4, 44):
			_fire_mm.set_instance_custom_data(i, Color(2, rng.randf(), rng.randf()))
	_fire_mm.visible_instance_count = 4 + clampi(n, 0, 40)
	return _fire_mm

func _smoke_mesh(n: int) -> MultiMesh:
	if not _smoke_mm.has(n):
		var mm := _fire_quads(n)
		var rng := RandomNumberGenerator.new()
		rng.seed = n
		for i in n:
			mm.set_instance_custom_data(i, Color((float(i) + rng.randf_range(-0.3, 0.3)) / float(n) + 1.0, rng.randf(), rng.randf(), rng.randf()))
		_smoke_mm[n] = mm
	return _smoke_mm[n]

func _fire_material() -> ShaderMaterial:
	if _fire_mat == null:
		_fire_mat = ShaderMaterial.new()
		_fire_mat.shader = load("res://shaders/campfire.gdshader")
		_fire_params()
	return _fire_mat

func _smoke_material() -> ShaderMaterial:
	if _smoke_mat == null:
		_smoke_mat = ShaderMaterial.new()
		_smoke_mat.shader = load("res://shaders/campfire_smoke.gdshader")
		_fire_params()
		_fire_sky()
	return _smoke_mat

func _fire_params() -> void:
	var d := _fire_def()
	if _fire_mat != null:
		for key: String in ["core_color", "flame_color", "tip_color", "embers", "bare"]:
			_fire_mat.set_shader_parameter(key, d.get(key))
		# в кадре языки занимают около двух третей высоты, кадр 2:3
		_fire_mat.set_shader_parameter("size", Vector2(d.fire_width * 0.667, 1.0) * d.fire_height * 1.45)
		_fire_mat.set_shader_parameter("speed", d.fire_speed)
		_fire_mat.set_shader_parameter("bright", d.fire_bright)
		_fire_mat.set_shader_parameter("solid", d.fire_solid)
		_fire_mat.set_shader_parameter("flame_t", _fire_pics.mips(d.flame_tex, Color.BLACK))
	if _smoke_mat != null:
		_smoke_mat.set_shader_parameter("width", d.smoke_width)
		_smoke_mat.set_shader_parameter("spread", d.smoke_spread)
		_smoke_mat.set_shader_parameter("speed", d.smoke_speed)
		_smoke_mat.set_shader_parameter("swirl", d.smoke_swirl)
		_smoke_mat.set_shader_parameter("glow", d.smoke_glow)
		_smoke_mat.set_shader_parameter("fire_col", d.flame_color)
		_smoke_mat.set_shader_parameter("smoke_t", _fire_pics.mips(d.smoke_tex, Color(1, 1, 1, 0)))

# config/fire.tres поменяли на ходу
func _fire_look() -> void:
	_fire_params()
	_fire_clean()
	if _fire_mm != null:
		_fire_mesh()
	for e: Dictionary in _fire_all:
		_fire_show(e)
	for e: Dictionary in _smoke_all:
		_smoke_show(e)
	_fire_grass = true

# костры прежнего мира
func _fire_clean() -> void:
	var live := func(e: Dictionary) -> bool: return is_instance_valid(e["node"])
	_fire_all = _fire_all.filter(live)
	_smoke_all = _smoke_all.filter(live)

# дым освещён тем же солнцем, луной и небом, что и всё вокруг
func _fire_sky() -> void:
	if _smoke_mat == null:
		return
	var sn := _day_sun()
	if sn != null:
		var c := sn.light_color.srgb_to_linear() * sn.light_energy
		_smoke_mat.set_shader_parameter("sun_dir", sn.global_transform.basis.z.normalized())
		c = c.lerp(Color(c.v, c.v, c.v), 0.3)
		_smoke_mat.set_shader_parameter("sun_col", Vector3(c.r, c.g, c.b))
	if _surf_env != null:
		var a := _surf_env.ambient_light_color.srgb_to_linear() * _surf_env.ambient_light_energy
		a = a.lerp(Color(a.v, a.v, a.v), 0.45)   # небо в игре насыщенное, а дым от него серый, не сиреневый
		_smoke_mat.set_shader_parameter("sky_col", Vector3(a.r, a.g, a.b))

# каждый кадр: ветер и дрожь света
func _fire_tick(delta: float) -> void:
	if _fire_all.is_empty() and _smoke_all.is_empty():
		return
	var d := _fire_def()
	_fire_t -= delta
	if _fire_t <= 0.0:
		_fire_t = 0.2
		if _fire_grass:
			_fire_grass = false
			_lit_grass()
		_fire_sky()
		# куда плывут облака, туда и дым; в непогоду сильнее, порывами
		var wa := deg_to_rad(_wdef().sky_cloud_wind)
		var t := Time.get_ticks_msec() * 0.001
		var k := d.smoke_wind * (0.35 + 0.12 * sin(t * 0.21) + 0.08 * sin(t * 0.53) + absf(_wx_f("wind", 0.0)) * 0.9)
		_fire_wind = _fire_wind.lerp(Vector2(sin(wa), -cos(wa)) * k, 0.04 if _fire_wind != Vector2.ZERO else 1.0)
		if _smoke_mat != null:
			_smoke_mat.set_shader_parameter("wind", _fire_wind)
		if _fire_mat != null:
			_fire_mat.set_shader_parameter("wind", _fire_wind * 0.5)
	_fire_t2 += delta
	if _fire_t2 > 1.0:
		_fire_t2 = 0.0
		_fire_clean()
		if OS.has_feature("editor") and _fire_pics.painted():   # картинку перерисовали
			_fire_params()
	if player == null:
		return
	var pp := player.global_position
	for e: Dictionary in _fire_all:
		var l: Variant = e["light"]
		if not is_instance_valid(l) or (e["pos"] as Vector3).distance_squared_to(pp) > FIRE_FLICK * FIRE_FLICK:
			continue
		var s := _ts * d.fire_speed + (e["pos"] as Vector3).x * 1.7
		var n := sin(s * 9.0) * 0.4 + sin(s * 14.3 + 1.0) * 0.35 + sin(s * 23.0 + 2.0) * 0.25
		(l as OmniLight3D).light_energy = float(e["energy"]) * (1.0 + d.flicker * n)
