extends "res://scripts/dungeon/11a_aim.gd"
# ГЛУБИНЫ · КОГДА ПАРИРОВАТЬ (game_config → «Парирование»): блик на враге, объяснение в первом бою, подсказка внизу экрана.
# Само парирование — 10_enemies.gd (_parry_…). Блик горит ровно столько, сколько есть на нажатие: увидел — жми.
# У красного (тяжёлого) замаха блика нет: его не отбить.

const CUE_NEAR := 9.0          # подсказка говорит о врагах не дальше
const LESSON_WAIT := 25.0      # не нажал за столько секунд — мир идёт дальше, объяснение будет ещё раз
const LESSON_SHOWS := 3        # но не больше стольких раз

var lesson_on := false         # мир замер и ждёт нажатия (10_enemies.gd _time_base)
var _told := 0                 # сколько раз объяснили; LESSON_SHOWS — больше не надо
var _parried := 0              # сколько раз герой парировал (хранится у героя)
var _cues: Array[MeshInstance3D] = []
const CUE_STEP := 1.2             # м: запас на шаг героя к врагу
var _cue_ui: Control
var _cue_dim: ColorRect
var _cue_box: PanelContainer
var _cue_big: Label
var _cue_small: Label
var _cue_held := 0             # какие кнопки щита уже зажаты
var _lesson_ms := 0
var _note := ""                # «рано», «поздно», «получилось»
var _note_ms := 0
var _hit_ms := -9999           # когда герой пропустил удар, который можно было отбить

func _cue_save(h: Dictionary) -> void:
	h["parry_told"] = _told
	h["parry_n"] = _parried

func _cue_load(h: Dictionary) -> void:
	_told = int(h.get("parry_told", 0))
	_parried = int(h.get("parry_n", 0))

# правая кнопка сейчас поднимает щит (с луком и посохом она целится, с камерой как в Ragnarok крутит вид)
func _cue_rmb() -> bool:
	return not _ro_on() and (not _aim_free() or _aim_what() == "")

func _cue_keys() -> String:
	return "F или правую кнопку (два пальца на тачпаде)" if _cue_rmb() else "F"

# через сколько секунд враг ударит так, что это можно отбить; INF — не ударит или не отбить
func _cue_eta(e: Dictionary) -> float:
	var en: Variant = e["node"]
	if not is_instance_valid(en) or not (en as Node3D).visible or float(e["hp"]) <= 0.0 or float(e["stun"]) > 0.0:
		return INF
	var to := player.global_position - (en as Node3D).global_position
	to.y = 0.0
	var dist := to.length()
	match String(e["state"]):
		"windup":
			var ai := String(e["ai"])
			var tt := maxf(0.0, float(e["tt"]))
			if bool(e.get("pending_leap", false)):   # прыгнуть может и в упор: тогда удар придёт сразу после замаха
				return tt + _cue_leap(e, 0.0)
			if bool(e.get("pending_charge", false)):
				return tt + _cue_charge(e, dist) if not e.has("sky") else INF   # у хищной птицы замах свой, её звезда горит в броске
			if bool(e.get("heavy", false)) or ai == "ranged" or ai == "caster" or ai == "exploder":
				return INF
			# CUE_STEP: герой может шагнуть под удар в последний миг, звезда должна гореть и тогда
			var dy := player.global_position.y - 0.9 - float(e["gy"])
			return tt if dist - _lunge_of(e) < float(e["reach"]) + float(e["hit_extra"]) + CUE_STEP and absf(dy) < _dy_reach(1.4, dy, dist) + 0.5 else INF
		"charge":
			if bool(e.get("hit", false)) or (e["cdir"] as Vector3).dot(to.normalized()) < 0.8 and dist > float(e["rad"]) + 0.9 + CUE_STEP:
				return INF
			return _cue_charge(e, dist)
		"leap":
			return _cue_leap(e, float(e["tt"])) if not bool(e.get("hit", false)) else INF
		"move":
			return float(e.get("cue_t", INF))   # приём, который можно отбить: 11a4_moves.gd
	return INF

func _cue_charge(e: Dictionary, dist: float) -> float:
	return maxf(0.0, dist - float(e["rad"]) - 0.9) / maxf(1.0, float(e["charge_v"]))

# через сколько прыжок достанет героя: идём по той же дуге, что в _enemy_ai → "leap"
func _cue_leap(e: Dictionary, from: float) -> float:
	var pp := player.global_position
	var a: Vector3 = (e["node"] as Node3D).global_position
	a.y = float(e["gy"])
	var b := Vector3(pp.x, pp.y - 0.9, pp.z)
	if String(e["state"]) == "leap":
		a = e["leap_a"]
		b = e["leap_b"]
	var v := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var near := INF
	for i in 12:
		var x := from + 0.05 * i
		var t := minf(x / 0.55, 1.0)
		var at := a.lerp(b, t)
		at.y += sin(t * PI) * 1.6
		var h := pp + v * (x - from)
		var far := Vector2(at.x - h.x, at.z - h.z).length()
		near = minf(near, far)
		if far < 1.0 and absf(at.y - (pp.y - 0.9)) < 1.2:
			return x - from
		if t >= 1.0:
			break
	return maxf(0.0, 0.5 - from) if near < 1.0 + CUE_STEP else INF

func _cue_frame(_delta: float) -> void:
	var live := scr == "play" and _live()
	if lesson_on and not live:
		_lesson_end()
	var n := 0
	var first: Dictionary = {}      # кто ударит раньше всех
	var first_eta := INF
	var wind := false               # кто-то рядом замахнулся
	var red := false                # и замах красный
	var how := _parry_with() if live else ""
	if live and CFG.parry_window > 0.0 and (CFG.parry_cue or CFG.parry_lesson or CFG.parry_hints > 0):
		var lead := CFG.parry_window * 0.95
		for e: Dictionary in enemies:
			var st := String(e["state"])
			if st != "windup" and st != "charge" and st != "leap" and not (st == "move" and e.has("cue_t")):
				continue
			var en: Variant = e["node"]
			if not is_instance_valid(en) or (en as Node3D).global_position.distance_to(player.global_position) > CUE_NEAR:
				continue
			wind = true
			red = red or (st == "windup" and bool(e.get("heavy", false)))
			var eta := _cue_eta(e)
			if how == "" or eta > lead:
				continue
			_cue_put(n, (en as Node3D).global_position + Vector3(0, float(e["h"]) * 0.7, 0), 1.0 - eta / lead)
			n += 1
			if eta < first_eta:
				first_eta = eta
				first = e
		if how != "" and CFG.parry_shots:
			for p: Dictionary in projectiles:
				var pn: Variant = p["node"]
				if bool(p["fp"]) or not is_instance_valid(pn):
					continue
				var to := player.global_position - (pn as Node3D).global_position
				var v: Vector3 = p["vel"]
				if v.length() < 0.1 or v.normalized().dot(to.normalized()) < 0.95:
					continue
				var eta2 := to.length() / v.length()
				if eta2 <= lead:
					_cue_put(n, (pn as Node3D).global_position, 1.0 - eta2 / lead)
					n += 1
					first_eta = minf(first_eta, eta2)
	for i in range(n, _cues.size()):
		if is_instance_valid(_cues[i]):
			_cues[i].visible = false
	_lesson_tick(first)
	_cue_hint(live, how, wind, red, first_eta < INF)

# ───── БЛИК ─────

func _cue_put(i: int, at: Vector3, k: float) -> void:
	if not CFG.parry_cue:
		return
	while _cues.size() <= i:
		_cues.append(null)
	if not is_instance_valid(_cues[i]):
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		var m := ShaderMaterial.new()
		m.shader = ShaderWarm.shader("cue", CUE_SHADER)
		m.render_priority = 9
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.layers = LAYER_MARKS
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
		world_root.add_child(mi)
		_cues[i] = mi
	var c := _cues[i]
	if c.get_parent() != world_root:   # ушёл в пещеру или вернулся: блик остался в прежнем мире
		c.get_parent().remove_child(c)
		world_root.add_child(c)
	c.visible = true
	c.global_position = at
	# издалека блик не мельче, чем вблизи
	c.scale = Vector3.ONE * CFG.parry_cue_size * maxf(0.95, cam.global_position.distance_to(at) * 0.15)
	var mat := c.material_override as ShaderMaterial
	mat.set_shader_parameter("k", clampf(k, 0.0, 1.0))
	mat.set_shader_parameter("col", CFG.parry_cue_color)

# звезда с тёмной каймой (видно и на светлой траве) и кольцо, которое сжимается к удару
const CUE_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float k = 0.0;
uniform vec4 col : source_color = vec4(0.55, 0.95, 1.0, 1.0);
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
float star(vec2 p, float r) {
	return 1.0 - smoothstep(0.75, 1.0, (sqrt(abs(p.x)) + sqrt(abs(p.y))) / sqrt(r));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float pop = smoothstep(0.0, 0.12, k);
	float r = mix(0.3, 0.98, pop);
	float d = length(p);
	float s = star(p, r);
	float core = star(p, r * 0.6);
	float rim = star(p * 0.86, r) * 0.55;
	float rr = mix(0.92, 0.2, k);
	float ring = 1.0 - smoothstep(0.025, 0.05, abs(d - rr));
	float ring_rim = (1.0 - smoothstep(0.05, 0.09, abs(d - rr))) * 0.45;
	float lit = max(s, ring);
	vec3 c = mix(col.rgb, vec3(1.0), max(core, ring * 0.4));
	ALBEDO = mix(vec3(0.02, 0.05, 0.1), c * 1.6, lit);
	ALPHA = clamp(max(lit, max(rim, ring_rim)), 0.0, 1.0);
}"

# ───── ПЕРВЫЙ БОЙ ─────

func _cue_pressed() -> int:
	return (int(_cue_rmb() and _mouse_game() and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))) + int(Input.is_physical_key_pressed(KEY_F)) * 2

func _lesson_tick(first: Dictionary) -> void:
	var now := _cue_pressed()
	var fresh := now & ~_cue_held != 0 or (_tap_cue and _cue_rmb())
	_tap_cue = false
	_cue_held = now
	if lesson_on:
		if fresh:
			_told = LESSON_SHOWS
			_lesson_end()
			parry_age = 99.0
			_parry_press()   # и короткое нажатие считается
		elif Input.is_physical_key_pressed(KEY_ALT) or Time.get_ticks_msec() - _lesson_ms > int(LESSON_WAIT * 1000.0) or first.is_empty():
			_lesson_end()
		return
	if first.is_empty() or not CFG.parry_lesson or _told >= LESSON_SHOWS or _parried > 0 or parry_age < CFG.parry_window or fresh or hitstop_until > 0:
		return
	var at := (first["node"] as Node3D).global_position
	if not _parry_faced(at - player.global_position) or not cam.is_position_in_frustum(at + Vector3(0, float(first["h"]) * 0.7, 0)):
		return
	_told += 1
	lesson_on = true
	_lesson_ms = Time.get_ticks_msec()
	Engine.time_scale = _time_base()

func _lesson_end() -> void:
	lesson_on = false
	if hitstop_until == 0 and not get_tree().paused:
		Engine.time_scale = _time_base()

# ───── ПОДСКАЗКА ─────

func _cue_say(t: String) -> void:
	_note = t
	_note_ms = Time.get_ticks_msec()

# герой отбил удар (_parry_ring)
func _cue_done() -> void:
	_parried += 1
	_told = LESSON_SHOWS
	_hit_ms = -9999
	if CFG.parry_hints > 0 and _parried <= CFG.parry_hints:
		_cue_say("Получилось! Враг открыт: бей левой кнопкой")

# герой пропустил удар, который можно было отбить (_hurt_player)
func _cue_missed() -> void:
	if parry_age < 1.5 or blocking:
		_cue_say("Рано. Жми, когда на враге вспыхнет звезда")
	else:
		_hit_ms = Time.get_ticks_msec()

func _cue_hint(live: bool, how: String, wind: bool, red: bool, flare: bool) -> void:
	var now := Time.get_ticks_msec()
	if parry_age < 0.2 and now - _hit_ms < 400:
		_hit_ms = -9999
		_cue_say("Чуть поздно. Жми сразу, как вспыхнет звезда")
	var small := ""
	var fresh := _note != "" and now - _note_ms < 2200
	if live and not ui_hidden and not lesson_on and CFG.parry_hints > 0 and (_parried < CFG.parry_hints or fresh):
		if flare:
			small = "ЖМИ " + _cue_keys() + "!"
		elif fresh:
			small = _note
		elif wind and how == "":
			small = "Удар можно отбить мечом или щитом: возьми их в руки"
		elif wind and red:
			small = "Красный замах не отбить. Уворот: Alt"
		elif wind:
			small = "Замах! Жди звезду на враге и жми " + _cue_keys()
	if _cue_ui == null:
		if small == "" and not lesson_on:
			return
		_cue_build()
	_cue_dim.visible = lesson_on
	_cue_box.visible = lesson_on or small != ""
	_cue_big.visible = lesson_on
	if lesson_on:
		_cue_big.text = "Сейчас ударит. Отбей!"
		small = ("Отпусти щит и нажми ещё раз: %s" if _cue_held != 0 else "Нажми %s") % _cue_keys() \
				+ "\nТак всегда: на враге вспыхнула звезда — сразу жми.\nКрасный замах не отбить, от него уворачивайся: Alt"
	_cue_small.text = small

func _cue_build() -> void:
	_cue_ui = Control.new()
	_cue_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cue_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(_cue_ui)
	_cue_dim = ColorRect.new()
	_cue_dim.color = Color(0.02, 0.03, 0.08, 0.22)
	_cue_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cue_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(_cue_dim)
	_cue_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.72)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 22.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 10.0
	_cue_box.add_theme_stylebox_override("panel", sb)
	_cue_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cue_box.anchor_left = 0.5
	_cue_box.anchor_right = 0.5
	_cue_box.anchor_top = 0.86
	_cue_box.anchor_bottom = 0.86
	_cue_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cue_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_cue_ui.add_child(_cue_box)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cue_box.add_child(col)
	_cue_big = Label.new()
	_cue_small = Label.new()
	for l: Label in [_cue_big, _cue_small]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	_cue_big.add_theme_font_size_override("font_size", 34)
	_cue_big.add_theme_color_override("font_color", CFG.parry_cue_color)
	_cue_small.add_theme_font_size_override("font_size", 22)
