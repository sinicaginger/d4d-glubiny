class_name GroundPreview
extends Control
# Превью страницы «★ Вид земли» (lab_ground.gd): клочок земли 128×128 м слева от пульта. Материалы, небо и солнце — те же, что в игре,
# только карты мира заменены на один биом, поэтому видно ровно то, что будет в мире.
# Тянешь — крутится, колесо или два пальца — ближе и дальше.

const GEN := preload("res://scripts/ui/ground_preview_gen.gd")
const SIDE := 128.0
const STEP := 0.5
const LEVEL := 8.0            # на столько выше воды лежит клочок, м
const EDGE := 18.0            # к краю он выравнивается, м
const FAR := 6000.0           # дальше края — ровная земля до горизонта
const OWN := ["biome_a", "biome_b", "beach", "layer_map", "roads", "road_px", "map_m", "fields", "heights", "no_grass", "burn_t", "burn_at", "blade_map", "eye", "hero", "critter_n"]
const HOURS := [["Утро", 7.5], ["День", 14.5], ["Закат", 17.7], ["Ночь", 0.0]]
const NEAR_FAR := {"Вблизи": [5.0, 0.42], "Издали": [48.0, 0.3]}

var g: Node = null
var ui: Control = null
var _vp: SubViewport
var _box: SubViewportContainer
var _cam: Camera3D
var _sun: DirectionalLight3D
var _land: MeshInstance3D
var _mat := ShaderMaterial.new()
var grassy := true      # показывать траву
var _blade := ShaderMaterial.new()
var _tiles: Array[MeshInstance3D] = []
var _hero: Node3D
var _tell: Label
var _hours: Array[Button] = []
var _gen: Node
var _bio: SurfaceBiomeDef
var _hm := PackedFloat32Array()
var _hn := 0
var _dunes := ""              # с какими дюнами собран рельеф
var _ix := PackedInt32Array()
var _hour := 14.5
var _yaw := 0.6
var _pitch := 0.42
var _dist := 5.0
var far_max := 60.0          # дальше не отъехать, м
var _drag := false
var _dirty := false
var _relief := -1.0           # через сколько секунд пересобрать рельеф (−1 — не нужно)
var _more := 0
var _was3d := false

func setup(dungeon: Node, panel: Control) -> void:
	g = dungeon
	ui = panel
	top_level = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.11, 0.16)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 12)
	add_child(m)
	var vb := VBoxContainer.new()
	m.add_child(vb)
	var h := HBoxContainer.new()
	vb.add_child(h)
	_views(h)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(gap)
	for it: Array in HOURS:
		var b: Button = ui._button(it[0], func() -> void:
			_hour = it[1]
			_mark()
			g._sky_preview(_bio, _hour)
			_dirty = true)
		b.toggle_mode = true
		h.add_child(b)
		_hours.append(b)
	_mark()
	_tell = ui._note("Тяни — крутить, колесо или два пальца — ближе и дальше. Герой стоит для масштаба.")
	vb.add_child(_tell)
	_box = SubViewportContainer.new()
	_box.stretch = true
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_box.gui_input.connect(_on_input)
	_box.resized.connect(func() -> void: _dirty = true)
	vb.add_child(_box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_box.add_child(_vp)
	_sun = DirectionalLight3D.new()
	_vp.add_child(_sun)
	_cam = Camera3D.new()
	_cam.near = 0.05
	_cam.far = 9000.0
	_cam.fov = 60.0
	_vp.add_child(_cam)
	_land = MeshInstance3D.new()
	_land.material_override = _mat
	_vp.add_child(_land)
	visibility_changed.connect(_shown)
	get_viewport().size_changed.connect(_place)

# кнопки слева сверху: откуда смотреть
func _views(h: HBoxContainer) -> void:
	for nm: String in NEAR_FAR:
		h.add_child(ui._button(nm, func() -> void: look(NEAR_FAR[nm][0], NEAR_FAR[nm][1])))

# где стоит герой и куда смотрит камера
# на сколько выше воды лежит ровная земля вокруг
func _level() -> float:
	return LEVEL

# форма рельефа: h — высота в месте p, какой она вышла из дюн и холмиков (shore_preview.gd роет здесь пруд)
func _form(_p: Vector2, h: float) -> float:
	return h

# ниже этого камера не опускается
func _floor(p: Vector2) -> float:
	return _h(p) + 0.4

func _hero_at() -> Vector2:
	return Vector2(SIDE, SIDE) * 0.5

func _look_at() -> Vector3:
	var m := _hero_at()
	return Vector3(m.x, _h(m) + 0.6, m.y)

func _mark() -> void:
	for i in _hours.size():
		_hours[i].set_pressed_no_signal(is_equal_approx(HOURS[i][1], _hour))

func look(dist: float, pitch: float) -> void:
	_dist = dist
	_pitch = pitch
	_dirty = true

func _place() -> void:
	global_position = Vector2.ZERO
	size = Vector2(ui.global_position.x, get_viewport_rect().size.y)
	_dirty = true

func _shown() -> void:
	var on := is_visible_in_tree()
	if on != _was3d:
		_was3d = on
		get_tree().root.disable_3d = on      # игра под превью не рисуется, всё достаётся ему
		if not on:
			g._sky_preview(null)
			g._sg_show(null)
	if on:
		_place.call_deferred()

## показать землю биома b (с несохранёнными правками); src — он же, как в игре: по нему игра знает картинку
func show_bio(b: SurfaceBiomeDef, src: SurfaceBiomeDef) -> void:
	var other: bool = _bio == null or _bio.id != b.id or g.sg_show != src or g.sky_show == null
	_bio = b
	if other:
		g._sg_show(src)
		g._sky_preview(b, _hour)
	var sig := str(b.get_property_list().filter(func(p: Dictionary) -> bool: return String(p["name"]).begins_with("dune_")).map(func(p: Dictionary) -> Variant: return b.get(p["name"])))
	if sig != _dunes:
		_relief = 0.12 if _dunes != "" and not other else 0.0
		_dunes = sig
	_dirty = true

func _process(dt: float) -> void:
	if not is_visible_in_tree() or _bio == null:
		return
	if _relief >= 0.0:
		_relief -= dt
		if _relief < 0.0:
			_build()
			_dirty = true
	if _dirty and not _hm.is_empty():
		_dirty = false
		_redraw()
		_more = 4                # новое небо доезжает до картинки не с первого кадра
	if _more > 0:
		_more -= 1
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _exit_tree() -> void:
	if _was3d:
		get_tree().root.disable_3d = false
	if _gen != null:
		_gen.free()
		_gen = null

# ───── земля ─────

func _build() -> void:
	if _gen == null:
		_gen = GEN.new()
	var y0: float = g._wdef().water_level + _level()
	_hm = _gen.make(g._wdef(), _bio, _level())
	_hn = _gen.surf_hn
	var fn := FastNoiseLite.new()
	fn.seed = 4
	fn.frequency = 0.03
	fn.fractal_octaves = 2
	for j in _hn:
		var ez := minf(float(j), float(_hn - 1 - j)) * STEP
		for i in _hn:
			var e := smoothstep(0.0, EDGE, minf(ez, minf(float(i), float(_hn - 1 - i)) * STEP))
			var q := j * _hn + i
			_hm[q] = _form(Vector2(i, j) * STEP, y0 + (_hm[q] - y0 + fn.get_noise_2d(float(i) * STEP, float(j) * STEP) * 1.6) * e)   # чуть холмисто: на ровном свет не играет
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	vv.resize(_hn * _hn)
	nn.resize(_hn * _hn)
	for j in _hn:
		var up := maxi(j - 1, 0) * _hn
		var dn := mini(j + 1, _hn - 1) * _hn
		for i in _hn:
			var q := j * _hn + i
			vv[q] = Vector3(float(i) * STEP, _hm[q], float(j) * STEP)
			nn[q] = Vector3(_hm[j * _hn + maxi(i - 1, 0)] - _hm[j * _hn + mini(i + 1, _hn - 1)], 2.0 * STEP, _hm[up + i] - _hm[dn + i]).normalized()
	if _ix.is_empty():
		for j in _hn - 1:
			for i in _hn - 1:
				var a := j * _hn + i
				_ix.append_array([a, a + 1, a + _hn + 1, a, a + _hn + 1, a + _hn])
		var b := _hn * _hn
		for k in 4:
			_ix.append_array([b + k, b + (k + 1) % 4, b + 4 + (k + 1) % 4, b + k, b + 4 + (k + 1) % 4, b + 4 + k])
	for f: float in [-FAR, 0.0]:   # кайма до горизонта: внешний край, потом внутренний
		for c: Vector2 in [Vector2(f, f), Vector2(SIDE - f, f), Vector2(SIDE - f, SIDE - f), Vector2(f, SIDE - f)]:
			vv.append(Vector3(c.x, y0, c.y))
			nn.append(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_INDEX] = _ix
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_land.mesh = me
	_blade.set_shader_parameter("heights", ImageTexture.create_from_image(Image.create_from_data(_hn, _hn, false, Image.FORMAT_RF, _hm.to_byte_array())))

func _h(p: Vector2) -> float:
	var q := Vector2i((p / STEP).round()).clamp(Vector2i.ZERO, Vector2i(_hn - 1, _hn - 1))
	return _hm[q.y * _hn + q.x]

static func _dot(c: Color) -> ImageTexture:
	var im := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	im.set_pixel(0, 0, c)
	return ImageTexture.create_from_image(im)

# всё, что сейчас стоит у земли в игре, кроме карт мира
func _copy(from: ShaderMaterial, to: ShaderMaterial) -> void:
	to.shader = from.shader
	for u: Dictionary in from.shader.get_shader_uniform_list():
		var nm: String = u["name"]
		if not OWN.has(nm):
			to.set_shader_parameter(nm, from.get_shader_parameter(nm))
	to.set_shader_parameter("map_m", SIDE)
	to.set_shader_parameter("road_px", Vector2(SIDE, 0.0))
	to.set_shader_parameter("fields", Vector4.ZERO)
	to.set_shader_parameter("roads", _dot(Color(0, 0, 0, 0)))
	to.set_shader_parameter("biome_a", _dot(Color(_bio.grass_color, g._sg_blades(_bio))))
	to.set_shader_parameter("biome_b", _dot(Color(_bio.cliff_color, clampf(_bio.flowers * 5.5, 0.0, 1.0))))

func _redraw() -> void:
	if g.sg_mat == null or not g.sg_on or not g.surface:
		return
	_copy(g.sg_mat, _mat)
	_mat.set_shader_parameter("beach", _dot(Color(_bio.beach_color, g._sg_sandy(_bio))))
	_mat.set_shader_parameter("layer_map", _dot(Color8(g._sg_show_l.x, g._sg_show_l.y, roundi(g._sg_snowy(_bio) * 255.0))))
	_cam.environment = g._surf_env
	_cam.attributes = g._surf_cattr
	var s: DirectionalLight3D = g._day_sun()
	if s != null:
		for nm in ["light_color", "light_energy", "light_indirect_energy", "light_specular", "light_angular_distance", "shadow_enabled", "shadow_bias", "shadow_normal_bias", "shadow_blur", "shadow_opacity", "directional_shadow_mode", "sky_mode"]:
			_sun.set(nm, s.get(nm))
		_sun.directional_shadow_max_distance = 60.0
		_sun.global_basis = s.global_basis
	var mid := _hero_at()
	if _hero == null:
		_hero = _figure()
	if _hero != null:
		_hero.global_position = Vector3(mid.x, _h(mid), mid.y)
	var at := _look_at()
	var eye := at + Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch)) * _dist
	eye.y = maxf(eye.y, _floor(Vector2(eye.x, eye.z)))
	_cam.look_at_from_position(eye, at)
	_grass(eye)

# герой стоит ровно, для масштаба: своя модель, а не копия живой, та замирает на бегу
func _figure() -> Node3D:
	var m := (load("res://models/hero_rig.tscn") as PackedScene).instantiate() as Node3D
	m.process_mode = Node.PROCESS_MODE_DISABLED
	_vp.add_child(m)
	m.scale = Vector3.ONE * g.CFG.hero_model_scale
	m.rotation.y = 0.6
	var look_def: HeroLookDef = g._hero_look()
	if look_def != null:
		HeroVox.apply(m, look_def, g._vs_material(true))
	return m

# травинки: те же плитки, что в игре
func _grass(eye: Vector3) -> void:
	var on: bool = grassy and g._sg_blades(_bio) > 0.005 and g._sg_far() > 0.0 and not g._sg_meshes.is_empty()
	if not on:
		for t in _tiles:
			t.visible = false
		return
	_copy(g._sg_blade_mat, _blade)
	_blade.set_shader_parameter("blade_map", _dot(Color(g._sg_over(g._sg_over(_bio.grass_color, g.sg_def.blade_color), _bio.blade_color), clampf(_bio.blade_height / 4.0, 0.0, 1.0))))
	_blade.set_shader_parameter("no_grass", _dot(Color.BLACK))
	_blade.set_shader_parameter("eye", eye)
	_blade.set_shader_parameter("hero", Vector3(_hero_at().x, _h(_hero_at()), _hero_at().y))
	_blade.set_shader_parameter("critter_n", 0)
	var side: float = g.SG_TILE
	var n := int(SIDE / side)
	if _tiles.is_empty():
		for i in n * n:
			var t := MeshInstance3D.new()
			t.material_override = _blade
			t.position = Vector3(float(i % n), 0.0, float(i / n)) * side
			t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			t.custom_aabb = AABB(Vector3(-1.0, -40.0, -1.0), Vector3(side + 2.0, 100.0, side + 2.0))
			_vp.add_child(t)
			_tiles.append(t)
	for t in _tiles:
		var near := Vector2(maxf(0.0, maxf(t.position.x - eye.x, eye.x - t.position.x - side)), maxf(0.0, maxf(t.position.z - eye.z, eye.z - t.position.z - side))).length()
		t.visible = near < g._sg_far()
		if t.visible:
			t.mesh = g._sg_meshes[g._sg_part(near)]

# ───── мышь и тачпад ─────

func _on_input(ev: InputEvent) -> void:
	var zoom := 0.0
	if ev is InputEventMouseButton:
		var b := ev as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			_drag = b.pressed
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = -maxf(b.factor, 0.1)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = maxf(b.factor, 0.1)
	elif ev is InputEventPanGesture:
		zoom = (ev as InputEventPanGesture).delta.y * 0.3
	elif ev is InputEventMagnifyGesture:
		zoom = (1.0 - (ev as InputEventMagnifyGesture).factor) * 8.0
	elif ev is InputEventMouseMotion and _drag:
		var r := (ev as InputEventMouseMotion).relative
		_yaw -= r.x * 0.006
		_pitch = clampf(_pitch + r.y * 0.005, 0.03, 1.5)
		_dirty = true
	if zoom != 0.0:
		_dist = clampf(_dist * (1.0 + clampf(zoom, -3.0, 3.0) * 0.08), 1.2, far_max)
		_dirty = true
	if zoom != 0.0 or _drag:
		_box.accept_event()
