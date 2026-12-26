@tool
class_name CastleLook
extends RefCounted
## Материалы замков и готовый узел по собранной форме (CastleMesh). Вид камня — config/castles.tres, цвета — сам замок.

const DIR := "res://sprites/castle/"
const SIZE := {"brick": 3.6, "stone": 2.4, "slate": 3.0, "flags": 4.0, "wood": 1.6}

var c: CastlesDef
var pics := PicTex.new()
var _mats := {}            # "что|замок" → [материал, что, CastleDef, мох биома]
var _lamp := 0.0
var _lights := []          # [светильник, комната ли]

func _init(def: CastlesDef) -> void:
	c = def

func _mean(t: Texture2D) -> Vector3:
	var im := pics.image(t).duplicate() as Image
	while im.get_width() > 1 and im.get_height() > 1:
		im.shrink_x2()
	var q := im.get_pixel(0, 0).srgb_to_linear()
	return Vector3(maxf(q.r, 0.01), maxf(q.g, 0.01), maxf(q.b, 0.01))

static func _lin(q: Color) -> Vector3:
	var l := q.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)

# cover — чем покрыты уступы в этом биоме: прозрачный — мох из настроек, иначе снег или песок
func mat(kind: String, d: CastleDef, cover := Color(0, 0, 0, 0)) -> Material:
	var key := "%s|%d|%s" % [kind, d.get_instance_id(), cover.to_html()]
	if not _mats.has(key):
		var m: Material = StandardMaterial3D.new() if kind in ["dark", "metal"] else ShaderMaterial.new()
		_mats[key] = [m, kind, d, cover]
		_fill(key)
	return _mats[key][0]

func refresh() -> void:
	for key: String in _mats:
		_fill(key)

func _fill(key: String) -> void:
	var kind: String = _mats[key][1]
	var d: CastleDef = _mats[key][2]
	var cover: Color = _mats[key][3]
	if kind in ["dark", "metal"]:
		var s: StandardMaterial3D = _mats[key][0]
		s.vertex_color_use_as_albedo = true
		s.vertex_color_is_srgb = true
		s.albedo_color = Color(0.03, 0.03, 0.035) if kind == "dark" else Color(0.62, 0.6, 0.58)
		s.metallic = 0.0 if kind == "dark" else 0.55
		s.roughness = 0.95 if kind == "dark" else 0.55
		return
	var m: ShaderMaterial = _mats[key][0]
	match kind:
		"cloth":
			m.shader = load("res://shaders/castle_cloth.gdshader")
			m.set_shader_parameter("cloth", _lin(d.cloth))
			m.set_shader_parameter("sign_col", _lin(d.sign_color))
			m.set_shader_parameter("noise", _noise())
		"glass":
			m.shader = load("res://shaders/castle_glass.gdshader")
			m.set_shader_parameter("glow", _lin(c.window_color))
			m.set_shader_parameter("lamp", maxf(_lamp, 0.0) * c.window_light)
		"ivy":
			m.shader = load("res://shaders/real_leaf.gdshader")
			m.set_shader_parameter("tex", pics.mips(load("res://sprites/real/leaves_small.png"), Color(0.5, 0.5, 0.5)))
			m.set_shader_parameter("cut", 0.35)
			m.set_shader_parameter("glow", 0.25)
			m.set_shader_parameter("wind", 0.0)
			m.set_shader_parameter("flutter", 0.6)
		_:
			m.shader = load("res://shaders/castle.gdshader")
			var t: Texture2D = load("res://sprites/real/planks.png" if kind == "wood" else DIR + kind + ".png")
			m.set_shader_parameter("tex", pics.mips(t, Color(0.5, 0.5, 0.5)))
			m.set_shader_parameter("nrm", pics.mips(load("res://sprites/real/planks_n.png" if kind == "wood" else DIR + kind + "_n.png"), Color(0.5, 0.5, 1.0)))
			m.set_shader_parameter("mean", _mean(t))
			m.set_shader_parameter("size", SIZE[kind])
			var hi: bool = kind in ["brick", "flags"]
			if hi:
				m.set_shader_parameter("high", pics.mips(load(DIR + kind + "_h.png"), Color.WHITE))
			m.set_shader_parameter("depth", c.depth if hi else 0.0)
			m.set_shader_parameter("tint", _lin(d.roof if kind == "slate" else d.stone) * c.bright)
			m.set_shader_parameter("relief", c.relief)
			var own := cover.a > 0.0
			m.set_shader_parameter("moss", 0.0 if kind == "wood" else (maxf(c.moss, 0.6) if own else c.moss) * (0.75 if kind == "slate" else 1.0))
			m.set_shader_parameter("moss_col", _lin(cover if own else c.moss_color))
			m.set_shader_parameter("low", 0.62 if own else 1.0)
			m.set_shader_parameter("damp", 0.0 if kind == "slate" else c.damp)
			m.set_shader_parameter("spots", c.spots)
			m.set_shader_parameter("far_seen", c.far_seen)

static var _nz: ImageTexture
static func _noise() -> ImageTexture:
	if _nz == null:
		var n := FastNoiseLite.new()
		n.seed = 5
		n.frequency = 0.03
		n.fractal_octaves = 4
		var im := n.get_seamless_image(128, 128)
		im.generate_mipmaps()
		_nz = ImageTexture.create_from_image(im)
	return _nz

# вечер: 0 — окна тёмные, 1 — горят
func lamp(k: float) -> void:
	if k < 0.0:   # новые узлы: в следующий раз выставить заново
		_lamp = -1.0
		return
	if absf(k - _lamp) < 0.01:
		return
	_lamp = k
	for key: String in _mats:
		if _mats[key][1] == "glass":
			(_mats[key][0] as ShaderMaterial).set_shader_parameter("lamp", maxf(_lamp, 0.0) * c.window_light)
	_shine()

# комната днём освещена небом из окон, вечером — огнём; у горящих окон — пятно света снаружи
func _shine() -> void:
	_lights = _lights.filter(func(q: Array) -> bool: return is_instance_valid(q[0]))
	for q: Array in _lights:
		var l: OmniLight3D = q[0]
		l.light_color = Color(0.72, 0.8, 0.95).lerp(c.window_color, _lamp)
		l.light_energy = lerpf(2.8, 1.7 * c.window_light, _lamp) if q[1] else _lamp * 0.6 * c.window_light
		l.visible = l.light_energy > 0.02

func _light(root: Node3D, p: Vector3, room: bool) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.omni_range = 11.0 if room else 6.0
	l.omni_attenuation = 1.1
	l.light_specular = 0.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 30.0 if room else 45.0
	l.distance_fade_length = 15.0
	root.add_child(l)
	_lights.append([l, room])

func node(m: CastleMesh, cover := Color(0, 0, 0, 0)) -> Node3D:
	var root := Node3D.new()
	for i in 2:
		var set: Dictionary = m.near if i == 0 else m.far
		var mesh := ArrayMesh.new()
		var thin := ArrayMesh.new()     # листья и ткань: тени от них не нужны
		for kind: String in set:
			var to := thin if kind in ["ivy", "glass", "dark", "cloth"] else mesh
			to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (set[kind] as CastleMesh.Buf).mesh_arrays())
			to.surface_set_material(to.get_surface_count() - 1, mat(kind, m.d, cover))
		for q: ArrayMesh in [mesh, thin]:
			if q.get_surface_count() == 0:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.name = ("Near" if i == 0 else "Far") + ("" if q == mesh else "Thin")
			if i == 0:
				mi.visibility_range_end = c.near_m
			else:
				mi.visibility_range_begin = c.near_m
				mi.visibility_range_end = 1000.0 if q == mesh else 400.0
			if q == thin or i == 0:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
	# тень всегда отбрасывает простая форма: она та же, а граней в разы меньше
	var sh := MeshInstance3D.new()
	sh.name = "Shade"
	sh.mesh = (root.get_node("Far") as MeshInstance3D).mesh
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	sh.visibility_range_end = c.near_m
	root.add_child(sh)
	for p in m.lights:
		_light(root, p, true)
	for i in mini(m.panes.size(), 4):
		_light(root, m.panes[i * m.panes.size() / mini(m.panes.size(), 4)], false)
	_shine()
	var body := StaticBody3D.new()
	body.name = "Body"
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(m.hard)
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)
	return root
