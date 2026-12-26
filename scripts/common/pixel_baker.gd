class_name PixelBaker
extends Node
## Снимает модели со всех сторон видеокартой (для PixelView): свой маленький мир, 10 камер без перспективы,
## одна модель за раз, за пару кадров — игра не подвисает. Картинки с прозрачным фоном, 1 пиксель = px м.

const SIDES := {"front": 0.0, "front_left": 45.0, "left": 90.0, "back_left": 135.0, "back": 180.0,
	"back_right": -135.0, "right": -90.0, "front_right": -45.0, "top": 1000.0, "bottom": -1000.0}
static var _inst: PixelBaker = null
var _queue: Array = []   # [mesh, px, key]
var _keys := {}
var _vps := {}           # сторона → SubViewport
var _mi: MeshInstance3D
var _mat: StandardMaterial3D
var _busy: Array = []
var _wait := 0
var _tries := {}         # сколько раз снимок вышел пустым

static func request(mesh: Mesh, px: float, key: String) -> void:
	if _inst == null or not is_instance_valid(_inst):
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null:
			return
		_inst = PixelBaker.new()
		_inst.name = "PixelBaker"
		tree.root.add_child.call_deferred(_inst)
	if _inst._keys.has(key):
		return
	_inst._keys[key] = true
	_inst._queue.append([mesh, px, key])

func _ready() -> void:
	var w := World3D.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	w.environment = env
	var first: SubViewport = null
	for sd: String in SIDES:
		var vp := SubViewport.new()
		vp.transparent_bg = true
		vp.world_3d = w
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.size = Vector2i(8, 8)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var c := Camera3D.new()
		c.projection = Camera3D.PROJECTION_ORTHOGONAL
		c.keep_aspect = Camera3D.KEEP_HEIGHT
		c.near = 0.01
		c.far = 50.0
		vp.add_child(c)
		add_child(vp)
		_vps[sd] = vp
		if first == null:
			first = vp
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.75
	first.add_child(sun)
	sun.look_at_from_position(Vector3(0.35, 0.85, 0.4) * 10.0, Vector3.ZERO, Vector3.UP)
	_mi = MeshInstance3D.new()
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_mat = mat
	first.add_child(_mi)

func _process(_d: float) -> void:
	if not _busy.is_empty():
		_wait -= 1
		if _wait > 0:
			return
		var sides := {}
		var seen := false
		for sd: String in SIDES:
			var img := (_vps[sd] as SubViewport).get_texture().get_image()
			if img == null:
				continue
			img.convert(Image.FORMAT_RGBA8)
			seen = seen or not img.is_invisible()
			sides[sd] = ImageTexture.create_from_image(img)
		# пустой снимок (окно было свёрнуто, кадр не нарисовался) — переснять: с ним вещь (зонтик) стала бы невидимой.
		# Пять раз пусто — остаётся сама модель, без картинок
		var n := int(_tries.get(_busy[2], 0)) + 1
		if seen or n >= 5:
			PixelView.store(_busy[2], {"sides": sides if seen else {}, "center": _busy[3]})
			_tries.erase(_busy[2])
		else:
			_tries[_busy[2]] = n
		_keys.erase(_busy[2])
		_busy = []
	while _busy.is_empty() and not _queue.is_empty():
		var q: Array = _queue.pop_front()
		var mesh: Mesh = q[0]
		if mesh == null or not is_instance_valid(mesh):
			_keys.erase(q[2])
			continue
		var px: float = q[1]
		var ab := mesh.get_aabb()
		var c := ab.get_center()
		var R := ab.size.length() * 0.5 + 0.05
		_mi.mesh = mesh
		_mi.material_override = _mat if _has_colors(mesh) else null   # без цветов в вершинах — свои материалы модели
		for sd: String in SIDES:
			var vp: SubViewport = _vps[sd]
			var cam := vp.get_child(0) as Camera3D
			var fw: Vector3
			var up := Vector3.UP
			var rt: Vector3
			var a: float = SIDES[sd]
			if a > 500.0:
				fw = Vector3.UP; up = Vector3.FORWARD; rt = Vector3.RIGHT
			elif a < -500.0:
				fw = Vector3.DOWN; up = Vector3.BACK; rt = Vector3.RIGHT
			else:
				var r := deg_to_rad(a)
				fw = Vector3(sin(r), 0, cos(r)); rt = Vector3(cos(r), 0, -sin(r))
			# размер снимка — по углам коробки модели, вокруг её середины (середина картинки = середина модели)
			var hu := 0.0
			var hv := 0.0
			for i in 8:
				var d := ab.get_endpoint(i) - c
				hu = maxf(hu, absf(d.dot(rt)))
				hv = maxf(hv, absf(d.dot(up)))
			var iw := maxi(2, int(ceil(hu / px)) * 2 + 2)
			var ih := maxi(2, int(ceil(hv / px)) * 2 + 2)
			vp.size = Vector2i(iw, ih)
			cam.size = float(ih) * px
			cam.look_at_from_position(c + fw * R * 2.0, c, up)
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_busy = [mesh, px, q[2], c]
		_wait = 2

func _has_colors(mesh: Mesh) -> bool:
	if mesh.get_surface_count() == 0 or not mesh is ArrayMesh:
		return false   # цилиндры и коробки (зонтик) — цветов в вершинах нет
	return (mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR) != 0
