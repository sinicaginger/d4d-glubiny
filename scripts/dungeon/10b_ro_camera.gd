extends "res://scripts/dungeon/10_enemies.gd"
# ГЛУБИНЫ · подземелье · КАМЕРА КАК В RAGNAROK ONLINE
# F4 в игре или галочка ro_camera (game_config → «Камера как в Ragnarok Online»).
# Камера висит высоко и далеко, курсор свободен: правая кнопка крутит, колесо приближает, герой бьёт и стреляет
# туда, где курсор. Ходьба по клику — отдельная галочка ro_click_walk.
# Поворот камеры — общий orb_yaw (03_state.gd), наклон и расстояние — свои.

static var _ro_session := -1    # F4 запоминается до выхода из игры: -1 — не трогали, 0 — выкл, 1 — вкл
var _ro_cfg := false            # какой была галочка: переключила её в инспекторе — вид меняется сразу
var _ro_tp0 := true             # было ли третье лицо до включения (туда и вернёмся)
var ro_pitch := 50.0            # наклон сейчас, градусы
var ro_zoom := 16.0             # расстояние, которое выбрано колесом
var _ro_dist := 0.0             # расстояние сейчас (плавно догоняет ro_zoom)
var _ro_lift := 0.0             # на сколько камера сейчас наклонена сильнее из-за склона
var _ro_near0 := 0.05
var _ro_house := 0.0            # >0 — героя закрыл дом: камера смотрит круче
var ro_rot := false             # крутим камеру зажатой кнопкой
var _ro_rot_at := Vector2.ZERO
var ro_point := Vector3.ZERO    # место на земле под курсором
var ro_enemy: Dictionary = {}   # враг под курсором
var ro_item: Dictionary = {}    # житель, сундук и т. п. под курсором (только при ходьбе по клику)
var _ro_cell: MeshInstance3D
var _ro_shape := Input.CURSOR_ARROW

# ───── включение ─────

# начало забега: как в галочке или как было до перехода (F4)
func _ro_start() -> void:
	_ro_cfg = CFG.ro_camera
	if CFG.ro_camera if _ro_session < 0 else _ro_session == 1:
		_ro_set(true)

func _ro_set(on: bool) -> void:
	_crown_off()   # дальше кронами занимается эта камера
	_ro_stop_walk()
	ro_rot = false
	if on:
		if not ro_on:
			_ro_tp0 = tp_on
			_ro_near0 = cam.near
		ro_on = true
		tp_on = true
		orb_pos = Vector3.ZERO
		_ro_reset(false)
		_ro_dist = 0.0
	elif ro_on:
		ro_on = false
		tp_on = _ro_tp0
		tp_dist = 0.0
		cam.near = _ro_near0
		_ro_materials()
		ro_enemy = {}
		ro_item = {}
		_ro_cursor(Input.CURSOR_ARROW)
		if is_instance_valid(_ro_cell):
			_ro_cell.visible = false
		call("_orbit_reset")
	if scr == "play":
		Input.mouse_mode = _mouse_play_mode()

func _ro_toggle() -> void:
	_ro_set(not ro_on)
	_ro_session = 1 if ro_on else 0
	_say("Камера как в Ragnarok (F4 — вернуть обычную)" if ro_on else "Обычная камера", 1.8)

# вид по умолчанию (двойной щелчок кнопкой поворота): наклон и расстояние из настроек, камера смотрит на север
func _ro_reset(yaw := true) -> void:
	ro_pitch = clampf(CFG.ro_pitch, CFG.ro_pitch_min, CFG.ro_pitch_max)
	ro_zoom = clampf(CFG.ro_distance, CFG.ro_zoom_min, CFG.ro_zoom_max)
	if yaw:
		orb_yaw = 0.0

# ───── мышь ─────

# каким должен быть курсор во время игры
func _mouse_play_mode() -> Input.MouseMode:
	return Input.MOUSE_MODE_VISIBLE if _ro_on() and not ro_rot else Input.MOUSE_MODE_CAPTURED

# мышь сейчас управляет игрой, а не окном: захвачена, или включена камера с курсором
func _mouse_game() -> bool:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return true
	return _ro_on() and scr == "play" and not (hud_ui.has_method("log_full_open") and hud_ui.log_full_open())

# какая кнопка крутит камеру (с жезлом строителя правая ломает кубики — крутит колёсико)
func _ro_button() -> MouseButton:
	return MOUSE_BUTTON_MIDDLE if CFG.ro_rotate_button == 1 or bool(call("_bld_active")) else MOUSE_BUTTON_RIGHT

# кнопка нажата мимо окон. true — камера её забрала
func _ro_mouse(mb: InputEventMouseButton) -> bool:
	if mb.button_index == _ro_button():
		if mb.double_click:
			_ro_reset()
		_ro_rot_at = mb.position
		ro_rot = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return true
	if (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN) and not big_map and not mb.ctrl_pressed:
		var k := CFG.ro_zoom_step if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else 1.0 / CFG.ro_zoom_step
		ro_zoom = clampf(ro_zoom * k, CFG.ro_zoom_min, CFG.ro_zoom_max)
		return true
	if mb.button_index == MOUSE_BUTTON_LEFT:
		_ro_lmb = true
		ro_enemy = {}
		ro_item = {}
		_ro_pick(get_viewport().get_mouse_position())   # что под курсором именно в момент нажатия
		_ro_press()
		return true
	return false

func _ro_look(rel: Vector2) -> void:
	if not ro_rot:
		return
	orb_yaw = wrapf(orb_yaw - rel.x * mouse_sens * CFG.ro_mouse, -PI, PI)
	if CFG.ro_tilt:
		ro_pitch = clampf(ro_pitch + rad_to_deg(rel.y * mouse_sens * CFG.ro_mouse), CFG.ro_pitch_min, CFG.ro_pitch_max)

# каждый кадр: галочка, отпущенная кнопка, что под курсором
func _ro_tick() -> void:
	if CFG.ro_camera != _ro_cfg:
		_ro_cfg = CFG.ro_camera
		_ro_session = -1
		if ro_on != _ro_cfg:
			_ro_set(_ro_cfg)
	if ro_on and not tp_on:
		_ro_set(false)
	# имена и полоски врагов на экране того же размера, что и в обычной камере
	var usual := CFG.tp_fov if CFG.tp_fov > 0.0 else float(sv.get("fov", 78.0))
	plate_k = tan(deg_to_rad(CFG.ro_fov) * 0.5) / tan(deg_to_rad(usual) * 0.5) if ro_on else 1.0
	_ro_materials()
	if not ro_on:
		return
	if ro_rot and (scr != "play" or not Input.is_mouse_button_pressed(_ro_button())):
		ro_rot = false
		if scr == "play":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_viewport().warp_mouse(_ro_rot_at)   # курсор там же, где был до поворота
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or scr != "play":
		_ro_lmb = false
	ro_enemy = {}
	ro_item = {}
	var play := scr == "play" and _mouse_game()
	if play and not ro_rot:
		_ro_pick(get_viewport().get_mouse_position())
	_ro_cell_tick(play and not ro_rot and CFG.ro_click_walk and CFG.ro_cell and ro_enemy.is_empty())
	_ro_cursor(Input.CURSOR_ARROW if not play else Input.CURSOR_CROSS if not ro_enemy.is_empty() else Input.CURSOR_POINTING_HAND if not ro_item.is_empty() else Input.CURSOR_ARROW)

func _ro_cursor(s: Input.CursorShape) -> void:
	if s != _ro_shape:
		_ro_shape = s
		Input.set_default_cursor_shape(s)

func _ro_pick(at: Vector2) -> void:
	var from := cam.project_ray_origin(at)
	var dir := cam.project_ray_normal(at)
	ro_point = _ro_ground(from, dir)
	var px := get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))   # пикселей в метре на расстоянии 1 м
	var bd := INF
	for e: Dictionary in enemies:
		var en: Variant = e["node"]
		if not is_instance_valid(en) or not (en as Node3D).visible or float(e["hp"]) <= 0.0:
			continue
		var c := (en as Node3D).global_position + Vector3(0, float(e["h"]) * 0.5, 0)
		var dep := (c - cam.global_position).dot(-cam.global_basis.z)
		if dep < cam.near or c.distance_to(player.global_position) > 40.0:
			continue
		var d := cam.unproject_position(c).distance_to(at)
		if d < bd and d < maxf(CFG.ro_snap, float(e["h"]) * 0.6 * px / dep):
			bd = d
			ro_enemy = e
	if not CFG.ro_click_walk or not ro_enemy.is_empty():
		return
	for it: Dictionary in interacts:
		if bool(it.get("used", false)) or bool(it.get("open", false)) or bool(it.get("taken", false)):
			continue
		var c: Vector3 = (it["pos"] as Vector3) + Vector3(0, 0.6, 0)
		var dep := (c - cam.global_position).dot(-cam.global_basis.z)
		if dep < cam.near or c.distance_to(player.global_position) > 40.0:
			continue
		var d := cam.unproject_position(c).distance_to(at)
		if d < bd and d < maxf(CFG.ro_snap, 0.7 * px / dep):
			bd = d
			ro_item = it

# где луч курсора встречает землю. Идём по карте высот, а не по телам: в пещере луч сверху упёрся бы в потолок
func _ro_ground(from: Vector3, dir: Vector3) -> Vector3:
	var feet := player.global_position.y - 0.9
	if dir.y < -0.01:
		var t := 0.0
		var prev := INF
		while t < 140.0:
			var p := from + dir * t
			var c := _cell_of(p)
			if _inb(c.x, c.y) and (surface or _walk(c)):
				var over := p.y - (_surf_raw(p.x, p.z) if surface else _walk_h(p))
				if over <= 0.0 and (prev < INF or over > -1.0):
					return p - dir * (clampf(-over / maxf(0.01, prev - over), 0.0, 1.0) * 0.4 if prev < INF else 0.0)
				prev = over if over > 0.0 else INF
			else:
				prev = INF
			t += 0.4
		return from + dir * ((from.y - feet) / -dir.y)   # мимо карты: на уровне ног героя
	return player.global_position + Vector3(dir.x, 0, dir.z).normalized() * 30.0

# клетка под курсором, как в Ragnarok
func _ro_cell_tick(on: bool) -> void:
	if not is_instance_valid(_ro_cell):
		if not on:
			return
		_ro_cell = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE
		_ro_cell.mesh = pm
		_ro_cell.layers = LAYER_MARKS
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.disable_fog = true
		_ro_cell.material_override = m
		_ro_cell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ro_cell)
	_ro_cell.visible = on
	if not on:
		return
	(_ro_cell.material_override as StandardMaterial3D).albedo_color = CFG.ro_cell_color
	var p := Vector3(floorf(ro_point.x) + 0.5, ro_point.y, floorf(ro_point.z) + 0.5)
	var n := Vector3.UP
	if surface:
		p.y = _surf_raw(p.x, p.z)
		n = Vector3(_surf_raw(p.x - 0.5, p.z) - _surf_raw(p.x + 0.5, p.z), 1.0, _surf_raw(p.x, p.z - 0.5) - _surf_raw(p.x, p.z + 0.5)).normalized()
	var x := Vector3.RIGHT.slide(n).normalized()
	_ro_cell.global_transform = Transform3D(Basis(x, n, x.cross(n)), p + n * 0.12)

# ───── прицел ─────

# по кому бьём: к кому идём по клику, иначе кто под курсором
func _ro_target() -> Dictionary:
	if not _ro_to_e.is_empty():
		return _ro_to_e
	if not ro_enemy.is_empty() and is_instance_valid(ro_enemy.get("node")):
		return ro_enemy
	return {}

# куда летит выстрел. exact — ровно в точку под курсором (стройка), иначе на высоте груди над ней
func _ro_aim(exact := false) -> Vector3:
	var e := _ro_target()
	var to := ro_point + (Vector3.ZERO if exact else Vector3(0, 0.9, 0))
	if not e.is_empty() and not exact:
		to = (e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) * 0.55, 0)
	var a := to - _eye()
	if Vector2(a.x, a.z).length() < 0.5 and not exact:
		return _look_flat()   # курсор на самом герое
	return a.normalized()

# куда герой поворачивается при ударе: на захваченного врага, к курсору или туда, куда смотрит камера
func _face_yaw() -> float:
	if not _ro_on():
		return orb_yaw
	var d := _aim_dir()
	return atan2(-d.x, -d.z) if Vector2(d.x, d.z).length() > 0.01 else player.rotation.y

# ───── удар туда, куда стоит герой (game_config hit_own_way) ─────

# только свободная камера без захвата цели: в остальных видах герой и так смотрит туда, куда бьёт
func _own_way() -> bool:
	return CFG.hit_own_way and _orbit_on() and not _ro_on() and not _lock_valid()

# перед ударом: сначала туда, куда жмут WASD, потом чуть довернуться к врагу, если он рядом. far — докуда достаёт удар
func _turn_to_hit(far: float) -> void:
	var dir: Vector3 = call("_wish_dir")
	if dir == Vector3.ZERO:
		dir = _look_flat()
	var pp := player.global_position
	var best := deg_to_rad(CFG.hit_help)
	var to := dir
	for e: Dictionary in enemies:
		var en: Variant = e["node"]
		if not is_instance_valid(en) or not (en as Node3D).visible or float(e["hp"]) <= 0.0 or bool(e.get("under", false)):
			continue
		var at := (en as Node3D).global_position
		var d := Vector3(at.x - pp.x, 0.0, at.z - pp.z)
		if d.length() < 0.1 or d.length() > far + float(e["rad"]) + 0.6 or absf(at.y - float(e["y"]) - (pp.y - 0.9)) > 2.0:
			continue
		var a := dir.angle_to(d)
		if a < best and _los(pp, at + Vector3(0, float(e["h"]) * 0.5, 0)):
			best = a
			to = d
	face_own = atan2(-to.x, -to.z)
	face_t = 0.0
	player.rotation.y = face_own

# ───── камера ─────

var _ro_holed := {}             # обычный шейдер → его вариант для этой камеры
var _ro_plain := {}             # и обратно
var _ro_roof: ImageTexture
var _ro_roof_key := 0

# Кубики (пещера, деревья, камни) и реалистичные деревья в этой камере рисуются чуть иначе: у пещеры не видны изнанка
# и свод, а в кроне перед героем — круглое окно (ro_hole). Обычная камера — прежние шейдеры, без лишней работы.
const RO_HOLE := """
uniform vec3 hole_hero;
uniform vec3 hole_eye;
uniform float hole_r = 0.0;
uniform bool roof = false;                    // пещера: свод не рисуется
uniform sampler2D roof_tex : filter_nearest;  // высота среза по клеткам
void fragment() {
	if (!IN_SHADOW_PASS) {
		vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		if (roof && wp.y > texelFetch(roof_tex, clamp(ivec2(wp.xz / %.1f), ivec2(0), textureSize(roof_tex, 0) - 1), 0).r) {
			discard;
		}
		if (hole_r > 0.0 && wp.y > hole_hero.y + 2.0) {
			vec3 ax = hole_eye - hole_hero;
			float t = clamp(dot(wp - hole_hero, ax) / dot(ax, ax), 0.0, 1.0);
			float d = distance(wp, hole_hero + ax * t) / hole_r;
			if (d < 0.75 + 0.25 * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) {
				discard;
			}
		}
	}"""

func _ro_variant(sh: Shader) -> Shader:
	if not _ro_holed.has(sh):
		var v := Shader.new()
		var code := sh.code.replace("void fragment() {", RO_HOLE % CELL)
		if sh == _lk_mat.shader:
			code = code.replace("cull_disabled", "cull_back")
		v.code = code
		_ro_holed[sh] = v
		_ro_plain[v] = sh
	return _ro_holed[sh]

func _ro_materials() -> void:
	if _lk_mat == null or (not _ro_on() and _ro_holed.is_empty()):
		return
	_ro_roof_update()
	var ms: Array = [_lk_mat, _lk_mat_own, _lk_mat_tree, _cv_mat]
	if rl_kit != null:
		for a: Array in rl_kit._mats.values():
			ms.append(a[0])
	for m: ShaderMaterial in ms:
		if m == null or m.shader == null:
			continue
		if not _ro_on():
			if _ro_plain.has(m.shader):
				m.shader = _ro_plain[m.shader]
			continue
		if not _ro_plain.has(m.shader):
			m.shader = _ro_variant(m.shader)
		# на поверхности _lk_mat — сама земля: в ней окно не нужно
		m.set_shader_parameter("hole_r", 0.0 if surface and m == _lk_mat else CFG.ro_hole)
		m.set_shader_parameter("roof", not surface and _ro_roof != null)
		m.set_shader_parameter("roof_tex", _ro_roof)
		m.set_shader_parameter("hole_hero", player.global_position - Vector3(0, 0.9, 0))
		m.set_shader_parameter("hole_eye", cam.global_position)

# ───── ОБЫЧНАЯ КАМЕРА И КРОНЫ (галочка tp_crown) ─────
# Крона камеру не останавливает (_crown_through), а листва и ветки между камерой и героем не рисуются: окно вдоль
# луча «герой — камера», у камеры шире. Шейдер с окном стоит на деревьях, только пока крона рядом с этим лучом:
# discard видеокарте не бесплатен. В проходе теней окна нет — тень от дерева целая.
const CROWN_HOLE := """
uniform vec3 hole_hero;
uniform vec3 hole_eye;
uniform float hole_low = -100000.0;   // листва ниже — под ногами героя, её не трогаем
uniform float hole_r = 0.0;
void fragment() {
	if (!IN_SHADOW_PASS && hole_r > 0.0) {
		vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 ax = hole_eye - hole_hero;
		float len = max(length(ax), 0.01);
		float s = dot(wp - hole_hero, ax) / len;
		if (s > 0.5 && wp.y > hole_low) {
			float t = min(s / len, 1.0);
			float d = distance(wp, hole_hero + ax * t) / (hole_r * mix(1.0, %.1f, t));
			if (d < 0.7 + 0.3 * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) {
				discard;
			}
		}
	}"""
const CROWN_WIDE := 2.0      # у камеры окно шире, чем у героя, во столько раз
const CROWN_WARM := 30       # кадров в начале мира шейдер с окном стоит заранее: соберётся тогда, а не рывком на бегу

var _leafy_holed := {}          # обычный шейдер → с окном
var _leafy_plain := {}          # и обратно
var _leafy_k := 0.0             # окно открыто: 0..1
var _leafy_keep := 0.0          # сколько ещё держать шейдер после того, как окно закрылось, с
var _leafy_warm := CROWN_WARM

func _crown_on() -> bool:
	return CFG.tp_crown and surface and tp_on and not _ro_on()

# тела, которые не должны останавливать обычную камеру
func _crown_through() -> Array[RID]:
	var out: Array[RID] = []
	if _crown_on() and is_instance_valid(tree_crowns):
		out.append(tree_crowns.get_rid())
	return out

# свой дом, в котором стоит герой (12x_home.gd): камера смотрит сквозь него
func _house_through() -> Array[RID]:
	return []

func _crown_mats() -> Array:
	var ms: Array = [_lk_mat_tree]
	if rl_kit != null:
		for key: String in rl_kit._mats:
			if key.begins_with("leaf") or key.begins_with("bark"):
				ms.append(rl_kit._mats[key][0])
	ms.append_array(_fairy_mats())
	return ms.filter(func(m: ShaderMaterial) -> bool: return m != null and m.shader != null)

func _crown_off() -> void:
	_leafy_k = 0.0
	_leafy_keep = 0.0
	for m: ShaderMaterial in _crown_mats():
		if _leafy_plain.has(m.shader):
			m.shader = _leafy_plain[m.shader]

# каждый кадр, после камеры
func _crown_tick(delta: float) -> void:
	if not _crown_on():
		if _leafy_k > 0.0 or _leafy_keep > 0.0:
			_crown_off()
		return
	var hero := player.global_position + Vector3(0, 0.3, 0)
	var eye := cam.global_position
	var near := _crown_near(hero, eye, CFG.tp_crown_size * CROWN_WIDE)
	_leafy_k = move_toward(_leafy_k, 1.0 if near else 0.0, delta / maxf(0.05, Engine.time_scale) * 5.0)
	if _leafy_k > 0.0 or _leafy_warm > 0:
		_leafy_warm = maxi(0, _leafy_warm - 1)
		_leafy_keep = 1.0
	elif _leafy_keep > 0.0:
		_leafy_keep -= delta
		if _leafy_keep <= 0.0:
			_crown_off()
	if _leafy_keep <= 0.0:
		return
	var feet := player.global_position.y - 0.9
	for m: ShaderMaterial in _crown_mats():
		if not _leafy_plain.has(m.shader):
			if not _leafy_holed.has(m.shader):
				var v := Shader.new()
				v.code = m.shader.code.replace("void fragment() {", CROWN_HOLE % CROWN_WIDE)
				_leafy_holed[m.shader] = v
				_leafy_plain[v] = m.shader
			m.shader = _leafy_holed[m.shader]
		m.set_shader_parameter("hole_hero", hero)
		m.set_shader_parameter("hole_eye", eye)
		m.set_shader_parameter("hole_low", feet - 0.05 if eye.y > feet else -100000.0)
		m.set_shader_parameter("hole_r", CFG.tp_crown_size * _leafy_k)

# есть ли крона (или корни) у отрезка «герой — камера»
func _crown_near(a: Vector3, b: Vector3, r: float) -> bool:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var lo := minf(a.y, b.y) - r
	var hi := maxf(a.y, b.y) + r
	var from := ((a2.min(b2) - Vector2.ONE * (tree_top_r + r)) / 8.0).floor()
	var to := ((a2.max(b2) + Vector2.ONE * (tree_top_r + r)) / 8.0).floor()
	for y in range(int(from.y), int(to.y) + 1):
		for x in range(int(from.x), int(to.x) + 1):
			for t: Array in tree_tops.get(Vector2i(x, y), []):
				var c: Vector2 = t[0]
				var d := c.distance_to(Geometry2D.get_closest_point_to_segment(c, a2, b2)) - r
				if d < float(t[1]) and lo < float(t[5]) and hi > float(t[4]) or d < float(t[2]) and lo < float(t[4]) and hi > float(t[3]):
					return true
	return false

func _ro_camera(delta: float) -> void:
	var rdt := delta / maxf(0.05, Engine.time_scale)   # замедление от ударов камеру не тормозит
	var hp := player.global_position + _ride_shift() + Vector3(0, CFG.ro_height - 0.9, 0)
	if CFG.ro_follow > 0.0 and orb_pos != Vector3.ZERO and orb_pos.distance_to(hp) < 8.0:
		orb_pos = orb_pos.lerp(hp, 1.0 - exp(-rdt * CFG.ro_follow))
	else:
		orb_pos = hp
	ro_zoom = clampf(ro_zoom, CFG.ro_zoom_min, CFG.ro_zoom_max)
	_ro_dist = ro_zoom if _ro_dist <= 0.0 else lerpf(_ro_dist, ro_zoom, 1.0 - exp(-rdt * 10.0))
	# склон между камерой и героем: камера поднимается над ним
	var lift := 0.0
	if surface:
		while lift < 80.0 - ro_pitch and _ro_hill(ro_pitch + lift):
			lift += 4.0
	if _ro_house > 0.0:
		# наклон, при котором земля внизу экрана не ближе разреза
		var hf := deg_to_rad(CFG.ro_fov) * 0.5
		while lift < 85.0 - ro_pitch and (_ro_dist * sin(deg_to_rad(ro_pitch + lift)) + CFG.ro_height) * cos(hf) / sin(minf(PI * 0.5, deg_to_rad(ro_pitch + lift) + hf)) < _ro_dist - CFG.ro_cut_gap + 0.3:
			lift += 2.0
	_ro_lift = lerpf(_ro_lift, lift, 1.0 - exp(-rdt * 5.0))
	var b := Basis(Vector3.UP, orb_yaw) * Basis(Vector3.RIGHT, -deg_to_rad(ro_pitch + _ro_lift))
	var cp := orb_pos + b.z * _ro_dist
	cam.global_transform = Transform3D(b, cp)
	# крыша или стена дома закрыла героя: всё, что заметно ближе него к камере, не рисуется
	var near := _ro_near0
	if CFG.ro_cut and surface:
		var q := PhysicsRayQueryParameters3D.create(orb_pos, cp)
		q.exclude = [player.get_rid()] + cam_exclude + _house_through()
		var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
		# сама земля не режется (под ней пустота): от склонов камера уходит вверх
		if not hit.is_empty() and not ["Trees", "TreeCrowns", "Rocks"].has(String((hit["collider"] as Node).name)) \
				and (hit["position"] as Vector3).y > _surf_raw(hit["position"].x, hit["position"].z) + 0.4:
			near = _ro_dist - CFG.ro_cut_gap
			# но не землю у нижнего края экрана; из-за неё камера в доме смотрит чуть круче
			var vs := get_viewport().get_visible_rect().size
			for fx: float in [0.0, 0.5, 1.0]:
				var g := _ro_ground(cam.project_ray_origin(Vector2(vs.x * fx, vs.y)), cam.project_ray_normal(Vector2(vs.x * fx, vs.y)))
				near = minf(near, (g - cp).dot(-b.z) - 0.3)
			near = maxf(_ro_near0, near)
			_ro_house = 0.3
	cam.near = near
	_ro_house = maxf(0.0, _ro_house - rdt)
	tp_dist = _ro_dist
	tp_root.visible = true

# пещера: на какой высоте срезать стены каждой клетки — чуть ниже свода (ro_roof_cut), чтобы его уступы не висели
# над залом. У камня между залами — по самому высокому соседу
func _ro_roof_update() -> void:
	if surface or not _ro_on():
		return
	var key := hash([ceil_h, grid, CFG.ro_roof_cut])
	if key == _ro_roof_key:
		return
	_ro_roof_key = key
	var h := PackedFloat32Array()
	h.resize(MAP_W * MAP_H)
	h.fill(-INF)
	for y in MAP_H:
		for x in MAP_W:
			if grid[y * MAP_W + x] == ROCK:
				continue
			var top := maxf(ceil_h[y * MAP_W + x] - CFG.ro_roof_cut, _fh(Vector2i(x, y)) + 1.2)
			for yy in range(maxi(0, y - 1), mini(MAP_H, y + 2)):
				for xx in range(maxi(0, x - 1), mini(MAP_W, x + 2)):
					var i := yy * MAP_W + xx
					if (xx == x and yy == y) or grid[i] == ROCK:
						h[i] = maxf(h[i], top)
	var img := Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RF, h.to_byte_array())
	_ro_roof = ImageTexture.create_from_image(img)

func _ro_hill(pitch: float) -> bool:
	var back := Basis(Vector3.UP, orb_yaw) * Basis(Vector3.RIGHT, -deg_to_rad(pitch)) * Vector3.BACK
	for i in range(1, 9):
		var p := orb_pos + back * (_ro_dist * float(i) / 8.0)
		if _surf_raw(p.x, p.z) + 0.3 > p.y:
			return true
	return false

# ───── ходьба по клику (галочка ro_click_walk) ─────
# Клик по земле — идти туда, держать — идти за курсором. По врагу — подойти и бить. По жителю, сундуку — подойти
# и сделать то же, что клавиша E. WASD сразу отменяет. С Ctrl — ударить (выпить, бросить) не сходя с места.

var _ro_lmb := false
var _ro_held := 0.0             # сколько держат левую кнопку: короткий клик — точка, дольше — идём за курсором
var _ro_to := Vector3.INF       # куда идём
var _ro_to_e: Dictionary = {}
var _ro_to_it: Dictionary = {}
var _ro_way := PackedVector3Array()   # обход препятствий: середины клеток
var _ro_way_to := Vector3.INF         # для какой цели он посчитан
var _ro_way_t := 0.0
var _ro_next := Vector3.ZERO          # ближайшая точка, к которой идём прямо
var _ro_stuck := 0.0
var _ro_last := Vector3.ZERO

func _ro_stop_walk() -> void:
	_ro_to = Vector3.INF
	_ro_to_e = {}
	_ro_to_it = {}
	_ro_stuck = 0.0
	_ro_way_to = Vector3.INF
	_ro_way_t = 0.0

func _ro_in_place() -> bool:
	return not CFG.ro_click_walk or Input.is_key_pressed(KEY_CTRL) or bool(call("_bld_active"))

# нажали левую кнопку
func _ro_press() -> void:
	if driving:
		return   # за рулём по клику никуда не идём
	if _ro_in_place():
		_ro_stop_walk()
		call("_attack")
		return
	_ro_stop_walk()
	if not ro_enemy.is_empty():
		_ro_to_e = ro_enemy
	elif not ro_item.is_empty():
		_ro_to_it = ro_item
	else:
		_ro_to = ro_point

# кнопку держат (каждый шаг физики)
func _ro_hold(delta: float) -> void:
	if not _ro_lmb:
		_ro_held = 0.0
		return
	_ro_held += delta
	if _ro_in_place():
		call("_attack")
	elif _ro_held > 0.25 and _ro_to_e.is_empty() and _ro_to_it.is_empty() and player.global_position.distance_to(ro_point) > 1.4:
		_ro_to = ro_point

# куда шагать сейчас; ZERO — стоим
func _ro_walk(delta: float) -> Vector3:
	if not CFG.ro_click_walk or driving:
		return Vector3.ZERO
	var pp := player.global_position
	var goal := _ro_to
	if not _ro_to_e.is_empty():
		var en: Variant = _ro_to_e.get("node")
		if not is_instance_valid(en) or float(_ro_to_e["hp"]) <= 0.0:
			_ro_stop_walk()
			return Vector3.ZERO
		goal = (en as Node3D).global_position
		if _ro_in_reach(goal):
			_ro_stuck = 0.0
			if attack_cd <= 0.0:
				call("_attack")
				if not CFG.ro_auto_attack and not _ro_lmb and attack_cd > 0.0:
					_ro_to_e = {}
			return Vector3.ZERO
	elif not _ro_to_it.is_empty():
		goal = _ro_to_it["pos"]
		var f := goal - pp
		f.y = 0.0
		if f.length() < 2.3 and absf(goal.y - pp.y + 0.4) < 1.6:   # те же расстояния, что у клавиши E
			if f.length() > 0.05:
				player.rotation.y = atan2(-f.x, -f.z)
			cur_interact = _ro_to_it
			_ro_stop_walk()
			call("_interact")
			return Vector3.ZERO
	if goal == Vector3.INF:
		return Vector3.ZERO
	var d := goal - pp
	d.y = 0.0
	if d.length() < 0.35:
		_ro_stop_walk()
		return Vector3.ZERO
	# упёрлись и не двигаемся — хватит
	if Vector2(pp.x - _ro_last.x, pp.z - _ro_last.z).length() > 0.02:
		_ro_stuck = 0.0
	else:
		_ro_stuck += delta
	_ro_last = pp
	if _ro_stuck > 0.7:
		_ro_stop_walk()
		return Vector3.ZERO
	_ro_way_t -= delta
	if _ro_way_t <= 0.0:
		_ro_way_t = 0.12
		_ro_next = _ro_steer(pp, goal)
	var n := _ro_next - pp
	n.y = 0.0
	if n.length() < 0.25:
		_ro_way_t = 0.0
	return n.normalized() if n.length() > 0.02 else d.normalized()

# куда идти прямо сейчас: сама цель, если до неё чисто, иначе самая дальняя точка обхода, до которой чисто
func _ro_steer(pp: Vector3, goal: Vector3) -> Vector3:
	if _ro_clear(pp, goal):
		_ro_way_to = Vector3.INF
		return goal
	if _ro_way_to == Vector3.INF or _ro_way_to.distance_to(goal) > 1.5:
		_ro_way = _ro_find(pp, goal)
		_ro_way_to = goal
	# ближайшая точка пути, от неё — вперёд
	var near := 0
	for i in _ro_way.size():
		if Vector2(_ro_way[i].x - pp.x, _ro_way[i].z - pp.z).length() < Vector2(_ro_way[near].x - pp.x, _ro_way[near].z - pp.z).length():
			near = i
	for i in range(mini(near + 6, _ro_way.size() - 1), near, -1):
		if _ro_clear(pp, _ro_way[i]):
			return _ro_way[i]
	return _ro_way[near] if not _ro_way.is_empty() else goal

# обход по клеткам (A*): стены, обрывы, а на надмире ещё дома, деревья и скалы. Не дойти — путь до ближайшего места
func _ro_find(pp: Vector3, goal: Vector3) -> PackedVector3Array:
	var a := _cell_of(pp)
	var g := _cell_of(goal)
	var prev := {a: a}
	var cost := {a: 0}
	var open := {absi(g.x - a.x) + absi(g.y - a.y): [a]}
	var best := a
	var bd := Vector2(g - a).length()
	var left := 900
	while not open.is_empty() and left > 0:
		var f: int = open.keys().min()
		var c: Vector2i = (open[f] as Array).pop_back()
		if (open[f] as Array).is_empty():
			open.erase(f)
		left -= 1
		if c == g:
			best = c
			break
		if Vector2(g - c).length() < bd:
			bd = Vector2(g - c).length()
			best = c
		var cp := pp if c == a else _cc(c)
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + o
			var nc := int(cost[c]) + 1
			if int(cost.get(n, 1 << 30)) <= nc or not _ro_clear(cp, goal if n == g else _cc(n)):
				continue
			cost[n] = nc
			prev[n] = c
			var nf := nc + absi(g.x - n.x) + absi(g.y - n.y)
			if not open.has(nf):
				open[nf] = []
			(open[nf] as Array).append(n)
	var out := PackedVector3Array()
	var q := best
	while q != a:
		out.append(goal if q == g else _cc(q))
		q = prev[q]
	out.append(pp)
	out.reverse()
	return out

func _ro_step() -> float:
	return 1.6 if surface else CFG.step_height   # надмир: склон, на который герой заходит шагом (клетка 2 м)

func _ro_in_reach(at: Vector3) -> bool:
	var d := at - player.global_position
	d.y = 0.0
	var w := _weapon()
	if String(w.get("type", "melee")) == "melee":
		return d.length() <= float(w.get("reach", 1.6)) * CFG.hero_reach + float(_ro_to_e["rad"]) - 0.25
	return d.length() <= CFG.ro_shoot_range and _los(player.global_position, at + Vector3(0, float(_ro_to_e["h"]) * 0.5, 0))

# по прямой можно пройти: везде пол, ступени не выше шага, на надмире нет домов, скал и деревьев
func _ro_clear(a: Vector3, b: Vector3) -> bool:
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var n := int(d.length() / 0.5) + 1
	var pc := _cell_of(a)
	var p0 := a
	for i in range(1, n + 1):
		var p := a + d * (float(i) / float(n))
		var c := _cell_of(p)
		if c != pc and not _can_step(pc, c, _ro_step()):
			return false
		if surface and (surf_props.has(c) or surf_props.has(pc)) and not _ro_gap(p0, p):
			return false
		pc = c
		p0 = p
	return true

# герой пролезает: три луча по ширине плеч
func _ro_gap(a: Vector3, b: Vector3) -> bool:
	var side := Vector3(b.z - a.z, 0, a.x - b.x).normalized() * 0.42
	var space := player.get_world_3d().direct_space_state
	for k: float in [-1.0, 0.0, 1.0]:
		var p := a + side * k
		var r := b + side * k
		p.y = _surf_raw(p.x, p.z) + 0.95
		r.y = _surf_raw(r.x, r.z) + 0.95
		var q := PhysicsRayQueryParameters3D.create(p, r)
		q.exclude = [player.get_rid()]
		q.hit_from_inside = true
		var h := space.intersect_ray(q)
		if not h.is_empty() and not h["collider"] is CharacterBody3D:
			return false
	return true
