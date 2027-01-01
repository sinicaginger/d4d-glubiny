extends "res://scripts/dungeon/07f9_rainbow.gd"
# ГЛУБИНЫ · НАДМИР · СЕРОЕ НЕБО ВДАЛИ: в стороне Сердца гула небо серое от дыма, под ним очертание завода. Видно, куда идти.
# Настройки — config/smog.tres (SmogDef). Шейдер — shaders/smog.gdshader.
# Это кусок купола вокруг камеры, один вызов отрисовки. Стоит сразу за концом дымки: деревья и горы на горизонте его закрывают,
# а облака и всё, что в дымке уже растворилось, — за ним. Отвернулась от него — видеокарта его не рисует.

const SMOG_FILE := "res://config/smog.tres"
const SMOG_NEAR := 60.0     # м: ближе сторону уже не меняем, иначе у самого Сердца небо крутилось бы вокруг головы
# завод: [середина, ширина, высота] в сотых долях его ширины. Трубы — отдельно, из них идёт дым
const SMOG_BLOCKS := [[-43, 12, 5], [-34, 9, 9], [-25, 13, 7], [-15, 10, 13], [-6, 14, 10], [3, 9, 17], [11, 13, 12], [20, 10, 15], [29, 14, 8], [38, 9, 10], [45, 9, 4]]
const SMOG_STACKS := [[-2, 2.6, 27], [15, 2.2, 23], [-20, 2.4, 20], [31, 2.0, 18], [-37, 1.8, 15], [7, 1.8, 24], [-11, 1.6, 21]]

var _smog_d: SmogDef = null
var _smog_mi: MeshInstance3D = null
var _smog_mat: ShaderMaterial = null
var _smog_k := -1.0         # насколько проступило; −1 — ещё не знаем (вошли в мир: сразу как должно быть)
var _smog_t := 0.0
var _smog_to := Vector3.FORWARD   # куда смотреть, чтобы увидеть
var _smog_r := 400.0

func _smog_def() -> SmogDef:
	if _smog_d == null:
		_smog_d = load(SMOG_FILE) as SmogDef if ResourceLoader.exists(SMOG_FILE) else null
		if _smog_d == null:
			_smog_d = SmogDef.new()
	return _smog_d

# почему серого неба сейчас нет; "" — есть
func _smog_why() -> String:
	var d := _smog_def()
	if not surface or Game.nature_only() or try_biome != null:
		return "Серое небо видно только в самом мире, под открытым небом."
	if not d.enabled:
		return "Серое небо выключено галочкой."
	if (call("_heart_place") as Dictionary).is_empty():
		return "В этом мире нет Сердца: проверь галочки «Захваченные места» и «Путь вышек». На самой маленькой карте ему может не хватить земли."
	if d.clears and poi_done.has("heart"):
		return "Сердце погасло, и небо над ним расчистилось."
	var n: int = call("_cap_freed")
	if n < d.from_towers:
		return "Появится после погашенных вышек: %d. Сейчас погашено: %d." % [d.from_towers, n]
	return ""

func _smog_tick(delta: float, now := false) -> void:
	_smog_t -= delta
	if _smog_t <= 0.0 or now:
		_smog_t = 0.2
		_smog_look(now)
	if is_instance_valid(_smog_mi) and _smog_mi.visible and cam != null:
		_smog_mi.global_transform = Transform3D(Basis.looking_at(_smog_to, Vector3.UP).scaled(Vector3.ONE * _smog_r), cam.global_position)

func _smog_look(now: bool) -> void:
	var d := _smog_def()
	var on := _smog_why() == ""
	if cam == null or _surf_env == null or not surface or not d.enabled or (call("_heart_place") as Dictionary).is_empty():
		_smog_k = -1.0
	elif _smog_k < 0.0 or now:
		_smog_k = 1.0 if on else 0.0
	else:
		_smog_k = move_toward(_smog_k, 1.0 if on else 0.0, 0.2 / maxf(d.fade_time, 0.2))
	if _smog_k <= 0.0:
		if is_instance_valid(_smog_mi):
			_smog_mi.visible = false
		return
	if not is_instance_valid(_smog_mi):
		_smog_build()
	_smog_mi.visible = true
	# где Сердце
	var o: Vector3 = (call("_heart_place") as Dictionary)["o"]
	var eye := cam.global_position
	var flat := Vector3(o.x - eye.x, 0.0, o.z - eye.z)
	var far := flat.length()
	if far > SMOG_NEAR or _smog_mi.get_meta("fresh", true):
		_smog_to = flat.normalized() if far > 0.1 else Vector3.FORWARD
		_smog_mi.set_meta("fresh", false)
	_smog_r = minf(_surf_env.fog_depth_end + 60.0, cam.far * 0.85)
	# вблизи расползается
	var home := _cc(village_cell)   # на маленькой карте от самой деревни близко: там расползается позже
	var wide := minf(d.spread_from, Vector2(o.x - home.x, o.z - home.z).length() * 0.5)
	var near := 1.0 - smoothstep(SMOG_NEAR, maxf(wide, SMOG_NEAR + 1.0), far) if d.spread_from > 0.0 else 0.0
	var size := Vector2(lerpf(d.width * 0.5, maxf(d.width * 0.5, 120.0), near), lerpf(d.height, maxf(d.height, 70.0), near))
	_smog_mi.custom_aabb = _smog_box(size)
	var m := _smog_mat
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("amount", smoothstep(0.0, 1.0, _smog_k))
	for nm: String in ["thick", "soft", "ragged", "speed"]:
		m.set_shader_parameter(nm, d.get(nm))
	# яркость идёт за дымкой: днём цвет на экране примерно такой, как выбран (0.6 — поправка на свечение), вечером и ночью темнее
	var ex := maxf(0.05, _surf_env.tonemap_exposure)
	var fog := _surf_env.fog_light_color.srgb_to_linear() * _surf_env.fog_light_energy
	var lum := maxf(0.001, fog.r * 0.3 + fog.g * 0.59 + fog.b * 0.11)
	var bright := maxf(0.6 * clampf(lum * ex / 0.33, 0.0, 1.0), d.night_light * d.night_light) / ex
	var tint := Color.WHITE.lerp(Color(fog.r / lum, fog.g / lum, fog.b / lum), d.sun_tint)
	for c: Array in [["lit", d.color], ["dark", d.color_dark], ["body", d.factory_color]]:
		var l := (c[1] as Color).srgb_to_linear()
		m.set_shader_parameter(c[0], Vector3(l.r * tint.r, l.g * tint.g, l.b * tint.b) * bright)
	# завод: настоящего размера и на своём месте, пока до него далеко
	var per := rad_to_deg(1.0 / maxf(far, 150.0)) * d.factory_size * 0.01
	var base := clampf(rad_to_deg(atan2(o.y - eye.y, maxf(far, 150.0))), -1.0, 3.0)
	m.set_shader_parameter("per_m", per)
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("body_a", smoothstep(_surf_env.fog_depth_end * 0.9, _surf_env.fog_depth_end + 60.0, far) if d.factory else 0.0)
	m.set_shader_parameter("body_haze", d.factory_haze)
	var st: Array[Vector4] = []
	for s: Array in SMOG_STACKS:
		st.append(Vector4(float(s[0]) * per, base + (float(s[2]) * d.factory_tall - 0.5) * per, maxf(float(s[1]) * per * 0.7, 0.35) * d.plume_width, float(s[0]) * 0.37))
	m.set_shader_parameter("stacks", st)
	m.set_shader_parameter("stack_n", mini(d.plumes, st.size()))
	m.set_shader_parameter("plume_a", d.plume_thick * smoothstep(100.0, 300.0, far))   # у подножия столбы были бы во всё небо
	m.set_shader_parameter("lean", d.plume_lean)
	if float(_smog_mi.get_meta("tall", 0.0)) != d.factory_tall:
		_smog_mesh(d.factory_tall)

# во что помещается кусок купола: по нему движок решает, рисовать ли
func _smog_box(size: Vector2) -> AABB:
	var out := AABB(Vector3(0, 0, -1), Vector3.ZERO)
	for i in 13:
		for e in [-4.0, size.y * 0.5, size.y]:
			var x := deg_to_rad(lerpf(-size.x, size.x, float(i) / 12.0))
			var y := deg_to_rad(e)
			out = out.expand(Vector3(sin(x) * cos(y), sin(y), -cos(x) * cos(y)))
	return out.grow(0.03)

func _smog_build() -> void:
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.seed = 7
	nz.frequency = 0.018
	nz.fractal_octaves = 5
	var im := nz.get_seamless_image(256, 256)
	im.generate_mipmaps()
	_smog_mat = ShaderMaterial.new()
	_smog_mat.shader = load("res://shaders/smog.gdshader")
	_smog_mat.render_priority = -95   # поверх звёзд и облачного слоя, под радугой, водой и лучами
	_smog_mat.set_shader_parameter("noise", ImageTexture.create_from_image(im))
	_smog_mi = MeshInstance3D.new()
	_smog_mi.name = "Smog"
	_smog_mi.material_override = _smog_mat
	_smog_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(_smog_mi)
	_smog_mesh(_smog_def().factory_tall)

# сетка неба, потом поверх неё завод: порядок внутри меша и есть порядок рисования
func _smog_mesh(tall: float) -> void:
	var vv := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	var nx := 32
	var ny := 10
	for y in ny + 1:
		for x in nx + 1:
			uv.append(Vector2(float(x) / nx * 2.0 - 1.0, float(y) / ny))
			uv2.append(Vector2.ZERO)
			if x < nx and y < ny:
				var i := y * (nx + 1) + x
				ix.append_array([i, i + 1, i + nx + 1, i + 1, i + nx + 2, i + nx + 1])
	# x, низ, верх, половина ширины внизу и наверху
	var quads: Array = []
	for b: Array in SMOG_BLOCKS:
		var h := float(b[2]) * tall
		quads.append([float(b[0]), -30.0, h, float(b[1]) * 0.55, float(b[1]) * 0.55])
		quads.append([float(b[0]) - float(b[1]) * 0.2, h, h + 1.6 * tall, float(b[1]) * 0.2, float(b[1]) * 0.2])   # надстройка на крыше
	for s: Array in SMOG_STACKS:
		var h := float(s[2]) * tall
		quads.append([float(s[0]), -30.0, h, float(s[1]) * 0.62, float(s[1]) * 0.36])
		quads.append([float(s[0]), h - 1.0, h, float(s[1]) * 0.5, float(s[1]) * 0.5])   # ободок трубы
	for q: Array in quads:
		var i := uv.size()
		uv.append_array([Vector2(q[0] - q[3], q[1]), Vector2(q[0] + q[3], q[1]), Vector2(q[0] - q[4], q[2]), Vector2(q[0] + q[4], q[2])])
		for k in 4:
			uv2.append(Vector2(1.0, 0.0))
		ix.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
	vv.resize(uv.size())   # точки расставляет шейдер
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_smog_mi.mesh = m
	_smog_mi.set_meta("tall", tall)

# пульт: повернуть камеру к серому небу. "" — вышло, иначе почему его нет
func _lab_to_smog() -> String:
	if get("lab_at") != "":
		return "Это видно только в самой игре."
	var no := _smog_why()
	if no != "":
		return no
	_smog_tick(0.0, true)
	var yaw := atan2(-_smog_to.x, -_smog_to.z)
	player.rotation.y = yaw
	set("orb_yaw", yaw)
	set("orb_pitch", deg_to_rad(4.0))
	return ""
