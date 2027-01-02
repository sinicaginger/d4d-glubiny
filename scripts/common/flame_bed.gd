class_name FlameBed
extends MultiMeshInstance3D
## ЖИВОЙ ОГОНЬ: много мелких разных языков, искры и дымок одной сеткой (shaders/flame_bed.gdshader). Движение считает видеокарта.
## ground() — клочок горящей травы, body() — огонь по телу моба или по стволу, blade() — на клинке. Силу огня меняет heat(0…1).

const KINDS := 6            # разных клочков травы; каждый ещё и повёрнут по-своему
static var _mm := {}
static var _mat: ShaderMaterial
static var _noise: ImageTexture

static func ground(size: float) -> FlameBed:
	var b := FlameBed.new()
	b.multimesh = _mesh("g%d" % (randi() % KINDS))
	b.rotation.y = randf() * TAU
	b._start(size)
	return b

## w — радиус тела, h — рост: языки идут по бокам и сверху
static func body(w: float, h: float, size: float) -> FlameBed:
	var b := FlameBed.new()
	b.multimesh = _mesh("b%d" % (randi() % 3))
	b.rotation.y = randf() * TAU
	b.scale = Vector3(w, h, w)
	b._start(size)
	return b

static func blade(size: float) -> FlameBed:
	var b := FlameBed.new()
	b.multimesh = _mesh("w")
	b._start(size)
	return b

func _start(size: float) -> void:
	material_override = material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))
	visibility_range_end = 90.0
	set_instance_shader_parameter("big", size)
	set_instance_shader_parameter("seed", randf())
	heat(0.05)

func heat(k: float) -> void:
	set_instance_shader_parameter("life", k)

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/flame_bed.gdshader")
		var f := FastNoiseLite.new()
		f.seed = 7
		f.frequency = 0.035
		f.fractal_octaves = 3
		var im := f.get_seamless_image(128, 128)
		im.generate_mipmaps()
		_noise = ImageTexture.create_from_image(im)
		_mat.set_shader_parameter("noise_f", _noise)
	return _mat

static func warm_list() -> Array:
	return [["res://shaders/flame_bed.gdshader", _mesh("g0").mesh]]

static func _mesh(k: String) -> MultiMesh:
	if _mm.has(k):
		return _mm[k]
	var r := RandomNumberGenerator.new()
	r.seed = hash(k)
	var list := []      # [место, Color(что, случайное, случайное, насколько высоким бывает)]
	match k[0]:
		"g":
			list.append([Vector3.ZERO, Color(1, r.randf(), 0, 0)])
			for i in 11:
				var a := r.randf() * TAU
				var d := sqrt(r.randf()) * 0.85
				list.append([Vector3(cos(a) * d, 0, sin(a) * d), Color(0, r.randf(), r.randf(), 1.0 if i < 2 else r.randf_range(0.15, 0.6))])
			list.append([Vector3(r.randf_range(-0.3, 0.3), 0, r.randf_range(-0.3, 0.3)), Color(3, r.randf(), r.randf(), 0)])
			for i in 3:
				list.append([Vector3.ZERO, Color(2, r.randf(), r.randf(), 0)])
		"b":
			for i in 13:
				var a := (float(i) + r.randf_range(-0.35, 0.35)) * TAU / 4.3
				var y := 0.05 + 0.75 * float(i) / 12.0
				var d := 1.1 * (1.0 if y < 0.55 else 0.6)
				list.append([Vector3(cos(a) * d, y, sin(a) * d), Color(0, r.randf(), r.randf(), r.randf_range(0.3, 1.0))])
			for i in 2:
				list.append([Vector3(0, 0.8, 0), Color(3, r.randf(), r.randf(), 0)])
			for i in 4:
				list.append([Vector3(0, 0.5, 0), Color(2, r.randf(), r.randf(), 0)])
		_:
			for i in 3:
				list.append([Vector3.ZERO, Color(0, r.randf(), r.randf(), r.randf_range(0.3, 0.8))])
			list.append([Vector3.ZERO, Color(2, r.randf(), r.randf(), 0)])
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
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, list[i][0]))
		mm.set_instance_custom_data(i, list[i][1])
	_mm[k] = mm
	return mm
