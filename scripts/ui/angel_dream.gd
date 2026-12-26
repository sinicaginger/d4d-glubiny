class_name AngelDream
extends IntroScene
# СОН: чёрный фон, посередине ангел, внизу его слова. В конце он каменеет: герой проснётся у этой самой статуи (12p_angel.gd).
# Настройки и слова — config/angel.tres (AngelDef). Чернота, звук, пропуск — intro_scene.gd.

const COME := 2.2           # из темноты проступает ангел, с
const GONE := 0.9           # в конце темнеет, с
const DUST := 70            # пылинок света вокруг
const FOV := 30.0

var def: AngelDef
var _angel: Angel
var _cam: Camera3D
var _halo: ShaderMaterial
var _rims: Array[OmniLight3D] = []
var _key: DirectionalLight3D
var _dust: MultiMesh
var _seeds: Array[Vector4] = []
var _text: Label
var _more: Label
var _line := -1
var _shown := 0.0
var _wait := 0.0
var _end := -1.0            # слова кончились: сколько прошло, с
var _own: AudioStreamPlayer

func setup(d: AngelDef) -> void:
	def = d
	_open()
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.use_debanding = true
	_stage()
	_cover(def.hint)
	_text = _label(def.text_size, HORIZONTAL_ALIGNMENT_CENTER)
	_text.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_text.anchor_left = 0.16
	_text.anchor_right = 0.84
	_text.offset_left = 0.0
	_text.offset_right = 0.0
	_text.offset_bottom = -76.0
	_text.offset_top = -76.0 - def.text_size * 3.6
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING   # строка сразу стоит на месте, буквы не прыгают
	_more = _label(20, HORIZONTAL_ALIGNMENT_CENTER)
	_more.add_theme_font_override("font", ThemeDB.fallback_font)
	_more.text = "▼"
	_more.offset_bottom = -44.0
	_more.modulate.a = 0.0

func _ready() -> void:
	super()
	var st := Audio.streams("angel", "music")
	if not st.is_empty():
		_own = AudioStreamPlayer.new()
		_own.bus = "SFX"   # музыка поля сейчас выключена вся
		_own.stream = st[0]
		add_child(_own)
		_own.play()

func _stage() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = def.aura
	e.ambient_light_energy = 0.1
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	_vp.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_vp.add_child(_cam)
	_cam.current = true
	_angel = Angel.make(def, 1.0)
	_angel.mat.set_shader_parameter("dusk", Vector2(0.3, 1.1))
	_vp.add_child(_angel)
	# сияние за спиной
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(4.4, 4.4)
	q.mesh = qm
	_halo = ShaderMaterial.new()
	_halo.shader = Shader.new()
	_halo.shader.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 color : source_color;
uniform float power;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = pow(max(0.0, 1.0 - r), 2.2);
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) / 255.0;
	ALBEDO = max(vec3(0.0), color * k * power * 0.075 + (grain - 0.002) * step(r, 1.0) * k);
}"""
	_halo.set_shader_parameter("color", def.aura)
	q.material_override = _halo
	q.position = Vector3(0, 1.9, -1.1)
	_vp.add_child(q)
	_key = DirectionalLight3D.new()
	_key.rotation_degrees = Vector3(-40, -20 if _angel.cube > 0.0 else -42, 0)   # кубикам свет ближе к прямому: сбоку они рябят
	_key.light_color = Color(1.0, 0.95, 0.88)
	_key.shadow_enabled = true
	_key.directional_shadow_max_distance = 12.0
	_key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_vp.add_child(_key)
	var soft := OmniLight3D.new()   # мягкий тёплый свет на лицо
	soft.light_color = Color(1.0, 0.9, 0.8)
	soft.light_energy = 0.22
	soft.light_specular = 0.0
	soft.omni_range = 2.2
	soft.position = Vector3(0.15, 1.5, 1.3)
	_vp.add_child(soft)
	for s: float in [-1.0, 1.0]:   # свет из-за спины очерчивает крылья
		var o := OmniLight3D.new()
		o.light_color = def.aura
		o.omni_range = 5.0
		o.position = Vector3(1.5 * s, 2.3, -1.5)
		_vp.add_child(o)
		_rims.append(o)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.vertex_color_use_as_albedo = true
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.billboard_keep_scale = true
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 32
	gt.height = 32
	gt.gradient = Gradient.new()
	gt.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	dm.albedo_texture = gt
	_dust = MultiMesh.new()
	_dust.transform_format = MultiMesh.TRANSFORM_3D
	_dust.use_colors = true
	var dq := QuadMesh.new()
	dq.size = Vector2(0.03, 0.03)
	_dust.mesh = dq
	_dust.instance_count = DUST
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in DUST:
		_seeds.append(Vector4(rng.randf_range(-1.9, 1.9), rng.randf() * 3.2, rng.randf_range(-1.0, 1.3), rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _dust
	mi.material_override = dm
	mi.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 6, 6))
	_vp.add_child(mi)

func _play(delta: float) -> float:
	var turn := maxf(def.turn_stone, 0.01)
	if _line < 0 and _t > COME * 0.75:
		_next()
	if _line >= 0 and _line < def.lines.size():
		var n := _text.get_total_character_count()
		if _shown < float(n):
			_shown = minf(_shown + def.type_speed * delta, float(n))
			_wait = 0.0
		else:
			_wait += delta
			if def.auto_next > 0.0 and _wait >= def.auto_next:
				_next()
		_text.visible_characters = int(_shown)
		_text.modulate.a = 1.0
		_more.modulate.a = (0.35 + 0.35 * sin(_wait * 4.0)) if _wait > 0.25 and def.auto_next <= 0.0 else 0.0
	if _end >= 0.0:
		_end += delta
		_text.modulate.a = move_toward(_text.modulate.a, 0.0, delta * 3.0)
		_more.modulate.a = 0.0
		if _own != null:
			_own.volume_linear = maxf(0.0, 1.0 - _end / (turn + GONE))
	# живёт или каменеет
	var st := smoothstep(0.0, turn, _end) if _end >= 0.0 and def.turn_stone > 0.0 else 0.0
	var calm := 1.0 - st
	var come := smoothstep(0.0, COME, _t)
	_angel.live(calm)
	_angel.position.y = 0.035 * sin(_t * 0.9) * calm
	_angel.wings((0.05 + 0.055 * sin(_t * 0.9 - 0.6)) * calm, 0.03 * sin(_t * 0.9 - 1.1) * calm)
	_halo.set_shader_parameter("power", def.glow * come * lerpf(1.0, 0.12, st) * (1.0 + 0.08 * sin(_t * 1.7)))
	_key.light_energy = lerpf(0.5, 0.42, st)
	for o in _rims:
		o.light_energy = def.glow * lerpf(0.9, 0.3, st)
	for i in DUST:
		var s := _seeds[i]
		var y := fposmod(s.y + _t * (0.05 + 0.07 * s.w), 3.2)
		_dust.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.5 + s.w)), Vector3(s.x + 0.08 * sin(_t * 0.5 + s.w * 20.0), y, s.z)))
		_dust.set_instance_color(i, Color(def.aura, 0.4 * sin(PI * y / 3.2) * (0.5 + 0.5 * sin(_t * (0.6 + s.w) + s.w * 40.0)) * calm))
	# очень медленно ближе
	var near := smoothstep(0.0, 40.0, _t) * 0.5 + st * 0.35
	_cam.look_at_from_position(Vector3(0.0, 1.35 + near * 0.12, 5.5 - near), Vector3(0.0, 1.13 + near * 0.16, 0.0))
	_hint.modulate.a = 0.45 * smoothstep(COME, COME + 1.0, _t) * (1.0 if _line <= 1 and _end < 0.0 else maxf(0.0, 1.0 - _wait * 4.0) if _line == 2 else 0.0)
	var dark := 1.0 - come
	if _end >= 0.0:
		dark = smoothstep(turn, turn + GONE, _end)
		if _end >= turn + GONE:
			_finish()
			return 1.0
	return dark

func _next() -> void:
	_line += 1
	_shown = 0.0
	_wait = 0.0
	while _line < def.lines.size() and def.lines[_line].strip_edges() == "":
		_line += 1
	if _line >= def.lines.size():
		_end = 0.0
		return
	_text.text = def.lines[_line]
	_text.visible_characters = 0

func _press(ev: InputEvent) -> bool:
	var click := ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var key := ev is InputEventKey and (ev as InputEventKey).physical_keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	if not (click or key) or _line < 0 or _end >= 0.0:
		return false
	if _shown < float(_text.get_total_character_count()):
		_shown = float(_text.get_total_character_count())   # сначала допечатать
	else:
		_next()
	return false

func _finish() -> void:
	_text.hide()
	_more.hide()
	if _own != null:
		_own.stop()
	super()

func almost() -> bool:
	return super() or _end > def.turn_stone + GONE - 0.6
