class_name WorldPreview
extends SubViewportContainer
# Объёмное превью мира для «Мастерской мира» (world_maker.gd). Данные считает world_preview_gen.gd.
# Сверху: тянешь — крутится, колесо — ближе и дальше, щелчок по земле — встать туда. С земли: тянешь — оглядываешься, колесо — идёшь.

signal stood(on: bool)      ## встали на землю или вернулись наверх

const CELL := 2.0
const UP := 1.6             # сверху высоты чуть вытянуты, иначе с двух километров земля кажется плоской
const NEAR := 360           # клеток в подробном куске вокруг стоящего
const SHADER := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D colors : source_color, filter_linear, repeat_disable;
uniform float side = 2048.0;
uniform float up = 1.6;
uniform float top = 90.0;
uniform float water = 0.0;
uniform vec4 hole = vec4(0.0);
varying vec2 at;
varying vec2 pos;
float hh(vec2 u) { vec2 t = textureLod(heights, u, 0.0).rg; return t.r + t.g; }
void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	at = pos / side + 0.5;
	VERTEX.y = hh(at);
}
void fragment() {
	if (at.x < 0.0 || at.y < 0.0 || at.x > 1.0 || at.y > 1.0) { discard; }
	if (abs(pos.x - hole.x) < hole.z && abs(pos.y - hole.y) < hole.z) { discard; }
	float e = 2.0 / side;
	float dx = hh(at + vec2(e, 0.0)) - hh(at - vec2(e, 0.0));
	float dy = hh(at + vec2(0.0, e)) - hh(at - vec2(0.0, e));
	vec3 n = normalize(vec3(-dx * up, 4.0, -dy * up));
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	float steep = length(vec2(dx, dy)) / 4.0;
	float h = hh(at);
	vec3 c = texture(colors, at).rgb;
	c = mix(c, c * 0.35 + vec3(0.17, 0.155, 0.14), smoothstep(0.95, 1.6, steep));
	c = mix(c, vec3(0.86, 0.77, 0.52), 1.0 - smoothstep(0.3, 1.0, h - water));
	ALBEDO = c * mix(0.88, 1.2, clamp(h / top, 0.0, 1.0));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"

var _vp: SubViewport
var _root: Node3D
var _cam: Camera3D
var _env: Environment
var _land: MeshInstance3D       # вся карта, крупной сеткой
var _near: MeshInstance3D       # подробный кусок вокруг стоящего
var _sea: MeshInstance3D
var _trees: MultiMeshInstance3D
var _marks: Node3D
var _data := {}
var _stand := false
var _at := Vector2.ZERO         # где стоим, м от середины карты
var _yaw := 0.7
var _pitch := 0.75
var _dist := 0.0
var _look := Vector2.ZERO       # куда смотрим с земли: поворот и наклон
var _press := Vector2.INF
var _moved := 0.0
var _more := 0

func _init() -> void:
	stretch = true
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.62, 0.77, 0.92)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.72, 0.8, 0.95)
	_env.ambient_light_energy = 0.55
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = _env.background_color
	_env.fog_density = 1.0
	_env.fog_depth_begin = 60.0
	_env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = _env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.62, 0.9, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.15
	_vp.add_child(sun)
	_cam = Camera3D.new()
	_cam.near = 0.5
	_vp.add_child(_cam)
	_root = Node3D.new()
	_vp.add_child(_root)
	var sh := Shader.new()
	sh.code = SHADER
	_land = _plane(sh)
	_near = _plane(sh)
	_near.visible = false
	_sea = MeshInstance3D.new()
	_sea.mesh = PlaneMesh.new()
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.16, 0.42, 0.66)
	wm.roughness = 0.35
	_sea.material_override = wm
	_root.add_child(_sea)
	_trees = MultiMeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 2.4
	cone.height = 9.0
	cone.radial_segments = 6
	cone.rings = 1
	var tm := StandardMaterial3D.new()
	tm.vertex_color_use_as_albedo = true
	tm.vertex_color_is_srgb = true
	tm.roughness = 1.0
	cone.material = tm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = cone
	_trees.multimesh = mm
	_trees.position.y = 4.0
	_root.add_child(_trees)
	_marks = Node3D.new()
	_vp.add_child(_marks)       # не в _root: он вытянут, а подписи — нет
	resized.connect(redraw)
	visibility_changed.connect(redraw)

func _plane(sh: Shader) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = PlaneMesh.new()
	var sm := ShaderMaterial.new()
	sm.shader = sh
	m.material_override = sm
	_root.add_child(m)
	return m

## данные от world_preview_gen.make(). Взгляд остаётся прежним, меняется только земля
func show_world(d: Dictionary) -> void:
	var first := _data.is_empty() or int(_data["w"]) != int(d["w"])
	_data = d
	var side := float(d["w"]) * CELL
	var ht := ImageTexture.create_from_image(d["img_h"])
	var ct := ImageTexture.create_from_image(d["img_c"])
	for m: MeshInstance3D in [_land, _near]:
		var sm := m.material_override as ShaderMaterial
		sm.set_shader_parameter("heights", ht)
		sm.set_shader_parameter("colors", ct)
		sm.set_shader_parameter("side", side)
		sm.set_shader_parameter("top", maxf(float(d["top"]), 40.0))
		sm.set_shader_parameter("water", float(d["water"]))
		m.custom_aabb = AABB(Vector3(-side, -60.0, -side), Vector3(side * 2.0, 400.0, side * 2.0))
	var pm := _land.mesh as PlaneMesh
	if pm.size.x != side:
		pm.size = Vector2(side, side)
		pm.subdivide_width = mini(int(d["w"]) - 1, 511)
		pm.subdivide_depth = pm.subdivide_width
	var nm := _near.mesh as PlaneMesh
	if nm.subdivide_width != NEAR - 1:
		nm.size = Vector2(NEAR, NEAR) * CELL
		nm.subdivide_width = NEAR - 1
		nm.subdivide_depth = NEAR - 1
	(_sea.mesh as PlaneMesh).size = Vector2(side, side) * (3.0 if d["ocean"] else 1.0)
	_sea.position.y = float(d["water"])
	var tr: PackedFloat32Array = d["trees"]
	_trees.multimesh.instance_count = tr.size() / 16
	if not tr.is_empty():
		_trees.multimesh.buffer = tr
	for c in _marks.get_children():
		c.free()
	for p: Array in (d["places"] as Array).slice(1):   # нулевое — дом, у него свои подписи
		_mark(p[0], p[1], Color.WHITE, 26.0)
	_mark(Vector2(d["village"]), "● Деревня", Color(1.0, 0.72, 0.5), 12.0)
	_mark(d["start"], "▼ Здесь начало", Color(1.0, 0.9, 0.35), 12.0)
	if first:
		_dist = side * 1.12
		if _stand:
			stand(false)
	redraw()

func _mark(c: Vector2, t: String, col: Color, lift: float) -> void:
	var l := Label3D.new()
	l.text = t
	l.modulate = col
	l.outline_modulate = Color(0.05, 0.07, 0.12, 0.85)
	l.outline_size = 10
	l.font_size = 30
	l.pixel_size = 0.00062
	l.fixed_size = true
	l.no_depth_test = true
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var p := (c + Vector2(0.5, 0.5) - Vector2.ONE * float(_data["w"]) * 0.5) * CELL
	l.position = Vector3(p.x, (height(p) + lift) * UP, p.y)
	if lift < 20.0 and col.g < 0.8:
		l.offset.y = -34.0       # «Деревня» — строкой ниже «Здесь начало»: они рядом
	_marks.add_child(l)

## высота земли, м; p — м от середины карты
func height(p: Vector2) -> float:
	if _data.is_empty():
		return 0.0
	var w := int(_data["w"])
	var h: PackedFloat32Array = _data["h"]
	var q := p / CELL + Vector2.ONE * w * 0.5 - Vector2(0.5, 0.5)
	var c := Vector2i(q.floor()).clamp(Vector2i.ZERO, Vector2i(w - 2, w - 2))
	var f := (q - Vector2(c)).clampf(0.0, 1.0)
	var i := c.y * w + c.x
	return lerpf(lerpf(h[i], h[i + 1], f.x), lerpf(h[i + w], h[i + w + 1], f.x), f.y)

## встать на землю (at — м от середины карты; без него — где просыпается герой) или вернуться наверх
func stand(on: bool, at := Vector2.INF) -> void:
	if _data.is_empty():
		return
	_stand = on
	if on:
		_at = at if at != Vector2.INF else (Vector2(_data["start"]) - Vector2.ONE * float(_data["w"]) * 0.5) * CELL
		_look = Vector2(_yaw, 0.0)
	redraw()
	stood.emit(on)

func standing() -> bool:
	return _stand

func redraw() -> void:
	if _data.is_empty() or not is_visible_in_tree():
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var up := 1.0 if _stand else UP
	_root.scale = Vector3(1.0, up, 1.0)
	var side := float(_data["w"]) * CELL
	for m: MeshInstance3D in [_land, _near]:
		(m.material_override as ShaderMaterial).set_shader_parameter("up", up)
	_near.visible = _stand
	_marks.visible = not _stand
	_env.fog_enabled = _stand
	_env.fog_depth_end = 900.0
	var hole := Vector4.ZERO
	if _stand:
		var y := maxf(height(_at), float(_data["water"])) + 2.2
		_near.position = Vector3(snappedf(_at.x, CELL), 0.0, snappedf(_at.y, CELL))
		hole = Vector4(_near.position.x, _near.position.z, NEAR * CELL * 0.5 - CELL, 0.0)
		_cam.fov = 75.0
		_cam.far = 2200.0
		_cam.position = Vector3(_at.x, y, _at.y)
		_cam.rotation = Vector3(_look.y, _look.x, 0.0)
	else:
		_cam.fov = 42.0
		_cam.far = side * 5.0
		var mid := Vector3(0.0, 0.0, side * 0.0)
		_cam.position = mid + Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch)) * _dist
		_cam.look_at(mid)
	(_land.material_override as ShaderMaterial).set_shader_parameter("hole", hole)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_more = 3

# новое небо и туман доезжают до картинки не с первого кадра
func _process(_dt: float) -> void:
	if _more > 0:
		_more -= 1
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if is_visible_in_tree() else SubViewport.UPDATE_DISABLED

func _gui_input(ev: InputEvent) -> void:
	if _data.is_empty():
		return
	var zoom := 0.0
	if ev is InputEventMouseButton:
		var b := ev as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				_press = b.position
				_moved = 0.0
			else:
				if _press != Vector2.INF and _moved < 6.0 and not _stand:
					var p := _pick(b.position)
					if p != Vector2.INF:
						stand(true, p)
				_press = Vector2.INF
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = -maxf(b.factor, 0.1)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = maxf(b.factor, 0.1)
	elif ev is InputEventPanGesture:
		zoom = (ev as InputEventPanGesture).delta.y * 0.3
	elif ev is InputEventMagnifyGesture:
		zoom = (1.0 - (ev as InputEventMagnifyGesture).factor) * 8.0
	elif ev is InputEventMouseMotion and _press != Vector2.INF:
		var r := (ev as InputEventMouseMotion).relative
		_moved += r.length()
		if _moved >= 6.0:
			if _stand:
				_look = Vector2(_look.x + r.x * 0.004, clampf(_look.y + r.y * 0.004, -1.2, 1.2))
			else:
				_yaw -= r.x * 0.006
				_pitch = clampf(_pitch + r.y * 0.005, 0.12, 1.5)
			redraw()
	if zoom != 0.0:
		if _stand:   # идём вперёд или назад
			var lim := float(_data["w"]) * CELL * 0.5 - 4.0
			_at = (_at + Vector2(-sin(_look.x), -cos(_look.x)) * -zoom * 6.0).clampf(-lim, lim)
		else:
			_dist = clampf(_dist * (1.0 + clampf(zoom, -3.0, 3.0) * 0.08), 120.0, float(_data["w"]) * CELL * 1.8)
		redraw()
		accept_event()

# куда на земле указывает мышь
func _pick(p: Vector2) -> Vector2:
	var o := _cam.project_ray_origin(p)
	var d := _cam.project_ray_normal(p)
	var lim := float(_data["w"]) * CELL * 0.5
	var t := 0.0
	while t < _dist * 3.0:
		var q := o + d * t
		if absf(q.x) < lim and absf(q.z) < lim and q.y <= height(Vector2(q.x, q.z)) * UP:
			return Vector2(q.x, q.z)
		t += 4.0
	return Vector2.INF
