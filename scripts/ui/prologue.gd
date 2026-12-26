class_name Prologue
extends CanvasLayer
# ТЁМНОЕ НАЧАЛО: сцена поверх игры в своём маленьком мире (SubViewport). Настройки — config/prologue.tres (PrologueDef).
# Начинается и кончается чёрным экраном. Кто и когда её показывает — scripts/dungeon/12p_prologue.gd.

signal ended        ## экран чёрный: пора начинать игру под ним

const RIG := "res://models/hero_rig.tscn"
const FONT := "res://scenes/ui/fonts/CormorantGaramond-BoldItalic.ttf"
const WALK := 1.15          # м/с: идут в ногу
const RUN := 5.2
const GAP := 1.35           # между людьми в ряду, м
const LANE := 1.75          # между рядами, м
const HERO_AT := 0          # который с конца в среднем ряду — герой (0 — последний: со спины его никто не закрывает)
# когда что начинается, доли всей длины
const T_ROW := 0.07         # из темноты проступает ряд
const T_ARM := 0.42         # номер на руке
const T_FACE := 0.63        # тревога, лицо героя
const T_SHOUT := 0.67
const T_RUN := 0.71
const T_BLACK := 0.90
const FADE := 0.5           # как быстро чернота потом тает, с

# цифры 3×5: по строке на ряд точек
const DOTS := {
	"0": "111101101101111", "1": "010110010010111", "2": "111001111100111", "3": "111001111001111", "4": "101101111001001",
	"5": "111100111001111", "6": "111100111101111", "7": "111001010010010", "8": "111101111101111", "9": "111101111001111", "-": "000000111000000"}

var def: PrologueDef
var _t := 0.0
var _over := false          # уже отдали управление, чернота тает
var _skip := -1.0           # пропускают: сколько до полной черноты, с
var _alpha := 1.0
var _box: SubViewportContainer
var _vp: SubViewport
var _cam: Camera3D
var _env: Environment
var _hero: ProcRig
var _crowd: Array[ProcRig] = []
var _lamps: Array[Light3D] = []
var _red: OmniLight3D
var _black: ColorRect
var _word: Label
var _hint: Label
var _hum: AudioStreamPlayer
var _mute := {}             # шина → была ли выключена
var _siren := 0.0
var _steps := 0
var _shouted := false
var _rng := RandomNumberGenerator.new()

## look — внешность героя, mat — материал кубиков героя, sc — его размер
func setup(d: PrologueDef, look: HeroLookDef, mat: Material, sc: float) -> void:
	def = d
	layer = 100   # выше игры и её окон, ниже экрана загрузки (128)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box = SubViewportContainer.new()
	_box.stretch = true
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_fill(_box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.audio_listener_enable_3d = false
	_box.add_child(_vp)
	_hall()
	_people(look, mat, sc)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(_black)
	_word = _label(96, HORIZONTAL_ALIGNMENT_CENTER)
	_word.text = def.shout
	_word.hide()
	_hint = _label(20, HORIZONTAL_ALIGNMENT_RIGHT)
	_hint.text = def.skip_text
	_hint.modulate = Color(1, 1, 1, 0)

func _fill(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)

func _label(px: int, side: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", load(FONT))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Color(0.93, 0.93, 0.9))
	l.horizontal_alignment = side
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(l)
	l.offset_right = -40.0 if side == HORIZONTAL_ALIGNMENT_RIGHT else 0.0
	l.offset_bottom = -28.0 if side == HORIZONTAL_ALIGNMENT_RIGHT else -110.0
	return l

func _ready() -> void:
	for b: String in ["Music", "Ambient"]:   # птиц и ветра поля здесь не слышно
		var i := AudioServer.get_bus_index(b)
		if i >= 0:
			_mute[i] = AudioServer.is_bus_mute(i)
			AudioServer.set_bus_mute(i, true)
	var id := Audio.first(["prologue_hum", "tower_hum"], "ambient")
	if id != "":
		_hum = AudioStreamPlayer.new()
		_hum.bus = "SFX"
		_hum.stream = Audio._ring(Audio.streams(id, "ambient")[0])
		_hum.volume_linear = 0.0
		add_child(_hum)

func _exit_tree() -> void:
	_sound_back()

func _sound_back() -> void:
	for i: int in _mute:
		AudioServer.set_bus_mute(i, _mute[i])
	_mute.clear()

# ───── ЦЕХ ─────

func _hall() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = def.haze
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = def.light
	_env.ambient_light_energy = 0.12
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = 3.0
	_env.fog_depth_end = 34.0
	_env.fog_light_color = def.haze
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.adjustment_enabled = true   # цвета здесь выцвели
	we.environment = _env
	_vp.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.near = 0.03
	_vp.add_child(_cam)
	_cam.current = true
	# пол с телом: ноги ставят себя на него сами (ProcRig)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(30, 1, 160)
	cs.shape = bs
	body.position = Vector3(0, -0.5, 30)
	body.add_child(cs)
	_vp.add_child(body)
	var iron := _mat(Color(0.2, 0.21, 0.22))
	var dark := _mat(Color(0.1, 0.105, 0.11))
	_boxes([Transform3D(Basis.from_scale(Vector3(30, 1, 160)), Vector3(0, -0.5, 30))], iron)
	var posts: Array[Transform3D] = []
	var beams: Array[Transform3D] = []
	for i in 22:
		var z := -14.0 + i * 4.0
		for s: float in [-1.0, 1.0]:
			posts.append(Transform3D(Basis.from_scale(Vector3(0.55, 6.0, 0.55)), Vector3(3.9 * s, 3.0, z)))
			posts.append(Transform3D(Basis.from_scale(Vector3(0.8, 0.5, 0.8)), Vector3(3.9 * s, 0.25, z)))
		beams.append(Transform3D(Basis.from_scale(Vector3(8.6, 0.35, 0.35)), Vector3(0, 5.2, z)))
	for s: float in [-1.0, 1.0]:   # трубы вдоль цеха и рельс, по которому идёт ряд
		beams.append(Transform3D(Basis.from_scale(Vector3(0.5, 0.5, 160)), Vector3(3.0 * s, 4.6, 30)))
		beams.append(Transform3D(Basis.from_scale(Vector3(0.24, 0.24, 160)), Vector3(3.5 * s, 3.9, 30)))
		posts.append(Transform3D(Basis.from_scale(Vector3(0.06, 0.05, 160)), Vector3(LANE * 0.5 * s, 0.025, 30)))
	_boxes(posts, dark)
	_boxes(beams, dark)
	var tubes: Array[Transform3D] = []
	for i in 6:
		var z := -4.0 + i * 5.0
		tubes.append(Transform3D(Basis.from_scale(Vector3(1.6, 0.06, 0.12)), Vector3(0, 4.4, z)))
		var l := SpotLight3D.new()
		l.position = Vector3(0, 4.35, z)
		l.rotation.x = -PI * 0.5
		l.spot_range = 7.0
		l.spot_angle = 46.0
		l.spot_attenuation = 0.8
		l.light_color = def.light
		l.light_energy = 0.0
		l.shadow_enabled = i < 3
		_vp.add_child(l)
		_lamps.append(l)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = def.light
	_boxes(tubes, glow)
	_red = OmniLight3D.new()
	_red.light_color = def.alarm
	_red.omni_range = 14.0
	_red.light_energy = 0.0
	_vp.add_child(_red)

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.75
	return m

func _boxes(at: Array[Transform3D], m: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	_vp.add_child(mi)

# ───── ЛЮДИ ─────

func _people(look: HeroLookDef, mat: Material, sc: float) -> void:
	var ps := load(RIG) as PackedScene
	_hero = ps.instantiate() as ProcRig
	var me := _robe(look)
	HeroVox.apply(_hero, me, mat)
	# остальные — одна и та же фигура: без лица и причёски героя
	var any := _robe(load("res://config/hero_look.tres") as HeroLookDef)
	for s: String in HeroParts.SLOTS:
		any.set(HeroParts.key(s), "")
	any.hair_style = 0
	any.skin = def.suit.lightened(0.1)
	any.eyes = any.skin
	var one := ps.instantiate() as ProcRig
	HeroVox.apply(one, any, mat)
	for lane in [-1, 0, 1]:
		for i in def.row:
			var r := _hero
			if lane != 0 or i != mini(HERO_AT, def.row - 1):
				r = one.duplicate(DUPLICATE_SIGNALS | DUPLICATE_GROUPS | DUPLICATE_SCRIPTS) as ProcRig
				_crowd.append(r)
			r.scale = Vector3.ONE * sc
			r.position = Vector3(LANE * lane, 0, GAP * i)
			_vp.add_child(r)
	one.free()
	for r in _crowd:
		for g: Node in r.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).set_instance_shader_parameter("mod", Color(0.42, 0.43, 0.45))
	_stamp()

func _robe(look: HeroLookDef) -> HeroLookDef:
	var d := look.duplicate() as HeroLookDef
	for s: String in HeroParts.SLOTS:
		if s != "hair" and s != "head":
			d.set(HeroParts.key(s), "")
	for f: String in ["gloves", "belt", "skirt", "collar", "cape", "backpack", "bedroll"]:
		d.set(f, false)
	d.sleeves = 0
	d.shirt = def.suit
	d.trim = def.suit
	d.pants = def.suit.darkened(0.2)
	d.boots = def.suit.darkened(0.45)
	return d

# номер — на внешней стороне левого предплечья, читается от локтя к кисти
func _stamp() -> void:
	var sk := _hero._find_skel(_hero)
	if sk == null or sk.find_bone("forearm.L") < 0 or def.number == "":
		return
	var txt := def.number.left(6)
	var img := Image.create_empty(txt.length() * 4 + 1, 7, false, Image.FORMAT_RGBA8)
	for k in txt.length():
		var dots: String = DOTS.get(txt[k], "")
		for i in dots.length():
			if dots[i] == "1":
				img.set_pixel(1 + k * 4 + i % 3, 1 + i / 3, Color.WHITE)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color(0.07, 0.08, 0.12)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var arm := AABB()
	for ba: Node in sk.get_children():
		if ba is BoneAttachment3D and (ba as BoneAttachment3D).bone_name == "forearm.L":
			for c: Node in ba.get_children():
				if c is MeshInstance3D and (c as MeshInstance3D).visible and (c as MeshInstance3D).mesh != null:
					arm = (c as MeshInstance3D).transform * (c as MeshInstance3D).mesh.get_aabb()
	if arm.size == Vector3.ZERO:
		arm = AABB(Vector3(-0.055, -0.25, -0.055), Vector3(0.11, 0.25, 0.11))
	var q := QuadMesh.new()
	var w := arm.size.y * 0.55
	q.size = Vector2(w, minf(w * 7.0 / img.get_width(), arm.size.z * 0.85))
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.transform = Transform3D(Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT), arm.get_center() + Vector3(arm.size.x * 0.5 + 0.002, 0, 0))
	var at := BoneAttachment3D.new()
	at.bone_name = "forearm.L"
	sk.add_child(at)
	at.add_child(mi)

# поднимает руку к глазам: k — насколько
func _raise(k: float) -> void:
	var sk := _hero.skel
	if sk == null or k <= 0.0:
		return
	for b: Array in [["upper_arm.L", -0.75, 0.0], ["forearm.L", -0.8, 0.0]]:
		var i := sk.find_bone(b[0])
		if i >= 0:
			sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(Quaternion(Vector3.RIGHT, float(b[1])), k))

# ───── ХОД СЦЕНЫ ─────

func _process(delta: float) -> void:
	if _over:
		_alpha = move_toward(_alpha, 0.0, delta / FADE)
		_black.color.a = _alpha
		if _alpha <= 0.0:
			queue_free()
		return
	if Loading.is_open():
		return   # экран загрузки ещё тает: под ним чернота
	delta = minf(delta, 0.05)
	_t += delta
	var k := _t / def.seconds
	if k >= 1.0:
		_finish()
		return
	_move(delta, k)
	_shoot(k)
	_lights(k)
	_sounds(delta, k)
	var dark := 1.0 - smoothstep(T_ROW, T_ROW + 0.12, k)
	if k >= T_BLACK:
		dark = 1.0
	if _skip >= 0.0:
		_skip -= delta
		dark = maxf(dark, 1.0 - _skip / 0.3)
		if _skip <= 0.0:
			_finish()
			return
	_black.color.a = clampf(dark, 0.0, 1.0)
	_word.visible = k >= T_SHOUT and k < T_BLACK + 0.03 and _skip < 0.0
	if _word.visible:
		var sh := 5.0 * (1.0 - smoothstep(T_SHOUT, T_SHOUT + 0.1, k))
		_word.position = Vector2(_rng.randf_range(-sh, sh), _rng.randf_range(-sh, sh))
	_hint.modulate.a = 0.45 * smoothstep(T_ROW, T_ROW + 0.1, k) * (1.0 - smoothstep(T_ARM, T_ARM + 0.08, k))

func _move(delta: float, k: float) -> void:
	for r in _crowd:   # крик слышит только герой: ряд идёт дальше
		r.position.z += WALK * delta
		r.drive(delta, Vector3(0, 0, WALK), true)
	var v := Vector3(0, 0, WALK)
	if k >= T_RUN:
		var go := smoothstep(T_RUN, T_RUN + 0.04, k)
		v = Vector3(1.6 * go * (1.0 if _hero.position.x < LANE * 0.5 else 0.0), 0, lerpf(WALK, RUN, go))   # из ряда — в проход
	elif k >= T_SHOUT:
		v = Vector3.ZERO   # замер
	_hero.position += v * delta
	_hero.drive(delta, v, true)
	_raise(smoothstep(T_ARM - 0.05, T_ARM + 0.06, k) * (1.0 - smoothstep(T_SHOUT, T_SHOUT + 0.03, k)))

func _shoot(k: float) -> void:
	var p := _hero.position
	var sc := _hero.scale.x
	if k < T_ARM:
		# со спины, медленнее ряда: люди уходят в серый свет
		var a := inverse_lerp(T_ROW, T_ARM, k)
		_look(Vector3(0.75, 1.6 * sc, p.z - 3.4 - a * 1.1), Vector3(0.15, 1.0 * sc, p.z + 3.0), 40.0)
	elif k < T_FACE:
		var sk := _hero.skel
		var i := sk.find_bone("forearm.L")
		var at := sk.global_transform * (sk.get_bone_global_pose(i) * Vector3(0, -0.13, 0)) if i >= 0 else p + Vector3(0.3, 1.0, 0)
		var a := inverse_lerp(T_ARM, T_FACE, k)
		_look(at + Vector3(0.95 - a * 0.12, 0.2, -0.12), at, 26.0)
	else:
		# лицом к герою; побежал — камера пятится и не успевает
		var z := p.z + lerpf(2.7, 1.9, smoothstep(T_RUN, T_BLACK, k))
		var sh := 0.0 if k < T_SHOUT else 0.022
		_look(Vector3(1.0 + _rng.randf_range(-sh, sh), 1.3 * sc + _rng.randf_range(-sh, sh), z), Vector3(p.x, 1.28 * sc, p.z), 44.0)

func _look(from: Vector3, to: Vector3, fov: float) -> void:
	_cam.fov = fov
	_cam.look_at_from_position(from, to)

func _lights(k: float) -> void:
	var red := k >= T_FACE
	for i in _lamps.size():
		# лампы дрожат, каждая по-своему; по тревоге почти гаснут
		var f := 1.0 if sin(_t * 31.0 + i * 1.7) * sin(_t * 7.3 + i * 4.1) > -0.72 else 0.35
		_lamps[i].light_energy = f * (1.1 if red else 5.0)
	if _hero.position.z > _lamps[1].position.z + 5.0:   # лампы идут вместе с рядом: тянутся вперёд бесконечно
		_lamps[0].position.z += _lamps.size() * 5.0
		_lamps.push_back(_lamps.pop_front())
	_red.position = _hero.position + Vector3(-1.6, 2.6, 2.2)
	_red.light_energy = (1.2 + 5.0 * pow(absf(sin(_t * 4.2)), 2.0)) if red else 0.0
	_env.fog_light_color = def.haze.lerp(def.alarm.darkened(0.9), 1.0 if red else 0.0)
	_env.background_color = _env.fog_light_color
	_env.adjustment_saturation = 0.9 if red else 0.45

func _sounds(delta: float, k: float) -> void:
	if _hum != null:
		if not _hum.playing and k < T_BLACK:
			_hum.play()
		var to := 0.0 if k >= T_BLACK or _skip >= 0.0 else def.hum * smoothstep(0.0, T_ROW * 2.0, k) * (1.3 if k >= T_FACE else 1.0)
		_hum.volume_linear = move_toward(_hum.volume_linear, to, delta * (8.0 if to <= 0.0 else 1.0))
	if k >= T_BLACK or _skip >= 0.0:
		return
	if _hero.steps != _steps:
		_steps = _hero.steps
		if k > T_ROW * 0.5:
			Audio.play("step", null, -2.0, 0.75 if k < T_RUN else 1.0)   # весь ряд — в ногу
	if k >= T_FACE:
		_siren -= delta
		if _siren <= 0.0:
			_siren = 1.0
			Audio.play("alarm", null, linear_to_db(maxf(0.001, def.alarm_volume)))
	if k >= T_SHOUT and not _shouted:
		_shouted = true
		if not Audio.streams("prologue_shout").is_empty():
			Audio.play("prologue_shout")

func _finish() -> void:
	_over = true
	_alpha = 1.0
	_black.color.a = 1.0
	_word.hide()
	_hint.hide()
	_box.hide()
	if _hum != null:
		_hum.stop()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sound_back()
	ended.emit()

## вот-вот кончится: поле под чернотой пора рисовать
func almost() -> bool:
	return _over or _skip >= 0.0 or _t > def.seconds - 0.6

func _input(ev: InputEvent) -> void:
	if _over:
		return
	var key := ev as InputEventKey
	if key != null:
		if key.physical_keycode >= KEY_F1 and key.physical_keycode <= KEY_F12:
			return   # запись видео, снимок
		if key.pressed and not key.echo and _skip < 0.0 and not Loading.is_open() and key.physical_keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
			_skip = 0.3
	if key != null or ev is InputEventMouseButton:
		get_viewport().set_input_as_handled()
