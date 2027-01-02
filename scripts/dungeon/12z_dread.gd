extends "res://scripts/dungeon/12z_coal_mine.gd"
# СТРАШНАЯ НОЧЬ: с заката до рассвета мир превращается. Часы общие с тварями — _night_dread (12b_world.gd).
# Настройки — config/dread.tres (DreadDef), виды — config/dread/*.tres (DreadLookDef).
# Землю, траву, деревья, камни и воду красит видеокарта: параметры dread_* в shaders/blight.gdshaderinc, рисунок — sprites/ground/dread.png.
# Небо, туман и свет — _dread_sky: поверх того, что насчитали сутки и биом. Днём и без галочки не стоит ничего.

const DREAD_FILE := "res://config/dread.tres"
const DREAD_LOOKS := "res://config/dread/"
const DREAD_ASH := 700             # хлопьев при ash = 1
const DREAD_BOX := 26.0            # в кубе с такой стороной вокруг камеры, м
const DREAD_CELL := 5.0            # отросткам — по одному месту на клетку с такой стороной, м
const DREAD_RING := 9              # и столько клеток в каждую сторону от героя

var _dread_d: DreadDef = null
var _dread_l: Array[DreadLookDef] = []
var _dread_now := 0.0              # насколько страшная сейчас земля, 0..1
var _dread_air := 0.0              # и небо со светом: при переходе волной (12z1_dread_wave.gd) они меняются не разом
var _dread_sent := {}              # что уже у видеокарты
var _dread_calm := {}              # спокойные места: ключ → [x, z, радиус сейчас, нужный]
var _dread_calm_t := 0.0
var _dread_ash: MeshInstance3D = null
var _dread_stalk: MeshInstance3D = null
var _dread_storm: MeshInstance3D = null
var _dread_storm_t := 8.0          # до следующей вспышки, с
var _dread_flash := 0.0            # сколько вспышке осталось, с
var _dread_md := ""
var _dread_md_t := 0.0
var _dread_left := 0               # сколько обычных ночей до страшной: 0 — ближайшая (или идущая сейчас) страшная
var _dread_prev := -1.0            # который час был в прошлом кадре
var _dread_told := false           # об этой ночи уже предупредили

func _dreadd() -> DreadDef:
	if _dread_d == null:
		_dread_d = load(DREAD_FILE) as DreadDef if ResourceLoader.exists(DREAD_FILE) else null
		if _dread_d == null:
			_dread_d = DreadDef.new()
			_dread_d.enabled = false
	return _dread_d

func _dread_look() -> DreadLookDef:
	if _dread_l.is_empty():
		for pth: String in Game._list_res(DREAD_LOOKS.trim_suffix("/")):
			var l := load(pth) as DreadLookDef
			if l != null:
				_dread_l.append(l)
		if _dread_l.is_empty():
			_dread_l.append(DreadLookDef.new())
	return _dread_l[clampi(_dreadd().look, 0, _dread_l.size() - 1)]

# одна галочка на всё ночное превращение: мир, твари, друзья спрашивают её здесь
func _dread_on() -> bool:
	return _dreadd().enabled

# ───── КАКАЯ НОЧЬ СТРАШНАЯ ─────

# ближайшая ночь (или та, что идёт сейчас) — страшная? Мир, твари и друзья превращаются только тогда
func _dread_tonight() -> bool:
	return _dread_on() and (_dreadd().every <= 1 or _dread_left <= 0)

# идёт страшная ночь, и добрых чудес в ней нет: упавшей звезды (12e_finds.gd), росчерков в небе (07f_surface.gd), встреч в дороге (12o_way_events.gd)
func _dread_hush() -> bool:
	return _dreadd().no_wonders and _dread_tonight() and _is_night()

# ночь прошла
func _dread_passed() -> void:
	var n := _dreadd().every
	if not _dread_on():
		return
	if _dread_left <= 0:
		_dread_left = maxi(0, n - 1 + (randi_range(-1, 1) if n >= 3 else 0))
	else:
		_dread_left -= 1
	_dread_told = false

func _dread_count() -> void:
	if not world_on or _surf_env == null:
		return
	var dc := _cycle()
	if _dread_prev >= 0.0 and (_dread_prev < dc.dawn or _dread_prev > dc.dusk) and not _is_night():
		_dread_passed()
	_dread_prev = day_time
	_dread_left = mini(_dread_left, _dreadd().every)      # в пульте сделали чаще
	if _dread_told or not surface or scr != "play" or _is_night() or _dreadd().every <= 1 or not _dread_tonight() or Game.nature_only():
		return
	_dread_told = true
	var blind: bool = not _dreadd().eye or has_method("_towers_off") and call("_towers_off")
	var warn := _dreadd().warn_title_blind if blind else _dreadd().warn_title
	if warn != "":
		_title(warn, 8.0)
	if _dreadd().warn_text != "":
		_say(_dreadd().warn_text, 7.0, Color(1.0, 0.6, 0.5))

# заснул засветло, проснулся утром: ночь проспал целиком
func _sleep_pass() -> void:
	var was := day_time
	var light := not _is_night()
	super()
	if light and not _is_night() and day_time < was:
		_dread_passed()

func _dread_line() -> String:
	if not surface or not world_on or _is_night() or _dreadd().every <= 1 or not _dread_tonight():
		return ""
	return _dreadd().warn_line

func _night_save(h: Dictionary) -> void:
	super(h)
	h["dread_in"] = _dread_left

func _night_load(h: Dictionary) -> void:
	super(h)
	_dread_left = int(h.get("dread_in", _dreadd().every - 1))
	_dread_prev = -1.0
	_dread_told = false

# кнопки «Показать»: пусть эта ночь будет страшной, какая бы она ни была по счёту
func _dread_force(hour: float) -> void:
	_dread_left = 0
	_dread_told = true
	_clock_set(hour)
	_dread_prev = day_time

# может ли здесь и сегодня быть страшно
func _dread_gate() -> bool:
	return _dread_tonight() and world_on and surface and _surf_on and not Game.nature_only()

# насколько страшно сейчас: небо и свет
func _dread_k() -> float:
	var k := _night_dread()
	return k * k * (3.0 - 2.0 * k)

# и земля
func _dread_k_land() -> float:
	return _dread_k()

func _dread_shown() -> float:
	if not _dread_gate() or get_tree().root.disable_3d or sky_show != null:   # пульт показывает чистое небо биома
		return 0.0
	return _dreadd().strength

func _dread_want() -> float:
	return _dread_k() * _dread_shown()

# превратилось ли уже это место, 0..1: по нему превращаются твари (12z_night_turn.gd)
func _dread_here(_p: Vector3) -> float:
	return _night_dread() if _dread_tonight() else 0.0

# а хоть какое-нибудь
func _dread_any() -> float:
	return _dread_here(Vector3.ZERO)

# ───── НЕБО, ТУМАН, СВЕТ ─────

func _dread_sky(v: Dictionary) -> Dictionary:
	var k := _dread_want()
	if k <= 0.0:
		return v
	var l := _dread_look()
	return _mix_vals(v, {"top": l.sky_top, "hor": l.sky_low, "ghor": l.sky_low, "gbot": l.sky_top, "bg": l.sky_energy,
		"fog": l.fog_color, "fogd": 1.0, "fsky": 0.0, "fnear": l.fog_near, "ffar": minf(l.fog_far, float(v["ffar"])), "fcur": l.fog_curve,
		"fen": l.fog_energy, "flow": v["flow"], "ftop": v["ftop"], "ambc": l.ambient_color, "amb": l.ambient, "sunc": l.moon_color, "sun": l.moon,
		"elev": v["elev"], "exp": l.exposure, "cl": l.cloud_top, "cs": l.cloud_low, "cw": l.cloud_top, "cb": v["cb"],
		"cf": 1.0, "cft": l.cloud_top, "cfb": l.cloud_low, "st": float(v["st"]) * l.stars, "ca": v["ca"], "mw": float(v["mw"]) * l.stars,
		"rays": 0.0, "ct": Color.WHITE}, k)

# ───── ЗЕМЛЯ И ВСЁ, ЧТО НА НЕЙ ─────

func _dread_put(nm: String, v: Vector4) -> void:
	if _dread_sent.get(nm) != v:
		_dread_sent[nm] = v
		RenderingServer.global_shader_parameter_set(nm, v)

func _dread_col(c: Color, a: float) -> Vector4:
	var l := c.srgb_to_linear()
	return Vector4(l.r, l.g, l.b, a)

func _dread_paint() -> void:
	var l := _dread_look()
	_dread_put("dread", Vector4(_dread_now, l.dead, l.vine, l.fade))
	if _dread_now <= 0.0:
		return
	_dread_put("dread_dead", _dread_col(l.dead_color, l.grass_low))
	_dread_put("dread_stain", _dread_col(l.stain_color, l.stain))
	_dread_put("dread_vine", _dread_col(l.vine_color, 1.0))
	_dread_put("dread_size", Vector4(l.dead_size, l.stain_size, l.vine_size, 0.0))
	_dread_put("dread_water", _dread_col(l.water_color, l.water))

# дом, палатка, огни, деревни: четыре ближних. Новое место отвоёвывает землю постепенно
func _dread_calm_find() -> void:
	var d := _dreadd()
	var want := {}
	if d.calm_home > 0.0:
		for b: Dictionary in _dom_all:
			var box := Rect2()
			for r: Rect2 in b["rects"]:
				box = r if box.size == Vector2.ZERO else box.merge(r)
			var c := box.get_center()
			want["h%d,%d" % [int(c.x), int(c.y)]] = [c.x, c.y, box.size.length() * 0.5 + d.calm_home]
	if d.calm_tent > 0.0 and not tent_at.is_empty():
		want["t%d,%d" % [int(tent_at[0]), int(tent_at[2])]] = [float(tent_at[0]), float(tent_at[2]), d.calm_tent]
	if d.calm_fire > 0.0:
		for f: Array in _fires:
			var p: Vector3 = f[0]
			if float(f[1]) > 0.0:
				want["f%d,%d" % [roundi(p.x), roundi(p.z)]] = [p.x, p.z, float(f[1]) * d.calm_fire * 1.25]   # у края страшное уже видно: круг огня внутри
	if d.calm_village:
		var vr := float(_wdef().village_radius) * 2.0 * CELL + 6.0
		var at: Array = [village_cell]
		for z: Dictionary in surf_villages:
			at.append(z["cell"])
		for c: Vector2i in at:
			var p := _cc(c)
			want["v%d,%d" % [c.x, c.y]] = [p.x, p.z, vr * 1.2]
	var first := _dread_calm.is_empty() or _dread_now < 0.05
	for key: String in _dread_calm:
		_dread_calm[key][3] = 0.0
	for key: String in want:
		var w: Array = want[key]
		if _dread_calm.has(key):
			_dread_calm[key][3] = w[2]
		else:   # вечером, пока не началось, круги готовы сразу
			_dread_calm[key] = [w[0], w[1], w[2] if first else 0.0, w[2]]

func _dread_calm_put(delta: float) -> void:
	var near: Array = []
	var pp := player.global_position
	for key: String in _dread_calm.keys():
		var c: Array = _dread_calm[key]
		c[2] = move_toward(float(c[2]), float(c[3]), _dreadd().calm_speed * delta)
		if float(c[2]) <= 0.0 and float(c[3]) <= 0.0:
			_dread_calm.erase(key)
			continue
		near.append([Vector2(pp.x - float(c[0]), pp.z - float(c[1])).length() - float(c[2]), c])
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for i in 4:
		var c: Array = near[i][1] if i < near.size() else [0.0, 0.0, 0.0]
		_dread_put(["dread_calm_a", "dread_calm_b", "dread_calm_c", "dread_calm_d"][i], Vector4(c[0], c[1], c[2], 0.0))

# ───── ПЕПЕЛ И ЗАРНИЦЫ ─────

func _dread_ash_tick() -> void:
	var l := _dread_look()
	var on := _dread_air > 0.02 and l.ash > 0.0 and not _indoors(player.global_position)
	if not on:
		if is_instance_valid(_dread_ash):
			_dread_ash.visible = false
		return
	if not is_instance_valid(_dread_ash):
		_dread_ash = MeshInstance3D.new()
		_dread_ash.name = "DreadAsh"
		_dread_ash.mesh = _dread_ash_mesh()
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/dread_ash.gdshader")
		m.set_shader_parameter("box", DREAD_BOX)
		_dread_ash.material_override = m
		_dread_ash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dread_ash.custom_aabb = AABB(Vector3.ONE * -DREAD_BOX * 0.5, Vector3.ONE * DREAD_BOX)
		world_root.add_child(_dread_ash)
	_dread_ash.visible = true
	_dread_ash.global_position = cam.global_position
	var mat := _dread_ash.material_override as ShaderMaterial
	mat.set_shader_parameter("amount", l.ash * _dread_air)
	mat.set_shader_parameter("size", l.ash_size)
	mat.set_shader_parameter("fall", l.ash_fall)
	mat.set_shader_parameter("drift", l.ash_drift)
	mat.set_shader_parameter("color", l.ash_color)
	mat.set_shader_parameter("light", 0.35 / maxf(0.05, _surf_env.tonemap_exposure))   # на экране цвет не зависит от яркости кадра

func _dread_ash_mesh() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 13
	var vv := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in DREAD_ASH:
		var p := Vector3(r.randf(), r.randf(), r.randf())
		var q := Vector2(r.randf(), float(i) / DREAD_ASH)
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			vv.append(p)
			uv.append(c)
			uv2.append(q)
		ix.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

# отростки: карты земли берут у травинок (07g_smooth_ground.gd), без гладкой земли их нет
func _dread_stalk_tick() -> void:
	var l := _dread_look()
	if _dread_now <= 0.02 or l.stalks <= 0.0 or not sg_on or _sg_blade_mat == null:
		if is_instance_valid(_dread_stalk):
			_dread_stalk.visible = false
		return
	if not is_instance_valid(_dread_stalk):
		_dread_stalk = MeshInstance3D.new()
		_dread_stalk.name = "DreadStalks"
		_dread_stalk.mesh = _dread_stalk_mesh()
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/dread_stalk.gdshader")
		sm.set_shader_parameter("cell", DREAD_CELL)
		sm.set_shader_parameter("far_m", DREAD_CELL * DREAD_RING)
		_dread_stalk.material_override = sm
		_dread_stalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dread_stalk.custom_aabb = AABB(Vector3.ONE * -DREAD_CELL * (DREAD_RING + 1), Vector3.ONE * DREAD_CELL * (DREAD_RING + 1) * 2.0)
		world_root.add_child(_dread_stalk)
	_dread_stalk.visible = true
	_dread_stalk.global_position = player.global_position
	var m := _dread_stalk.material_override as ShaderMaterial
	for nm: String in ["heights", "no_grass", "roads", "road_px", "sand_y", "map_m"]:
		var v: Variant = _sg_blade_mat.get_shader_parameter(nm)
		if _dread_sent.get("stalk_" + nm) != v:
			_dread_sent["stalk_" + nm] = v
			m.set_shader_parameter(nm, v)
	m.set_shader_parameter("hero", player.global_position)
	m.set_shader_parameter("amount", l.stalks)
	m.set_shader_parameter("tall", l.stalk_tall)
	m.set_shader_parameter("thick", l.stalk_thick)
	m.set_shader_parameter("move", l.stalk_move)

func _dread_stalk_mesh() -> ArrayMesh:
	var vv := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for z in range(-DREAD_RING, DREAD_RING + 1):
		for x in range(-DREAD_RING, DREAD_RING + 1):
			if x * x + z * z > DREAD_RING * DREAD_RING:
				continue
			var near := x * x + z * z <= 9   # вдали стебли проще
			var rings := 14 if near else 8
			var sides := 7 if near else 4
			for i in rings:
				for s in sides:
					var at := vv.size()
					vv.append(Vector3(x, 0, z))
					cc.append(Color(float(i) / (rings - 1), 0, 0))
					uv.append(Vector2(TAU * s / sides, 0))
					if i < rings - 1:
						var nx := at - s + (s + 1) % sides
						ix.append_array([at, at + sides, nx, nx, at + sides, nx + sides])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_COLOR] = cc
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _dread_storm_tick(delta: float) -> void:
	var l := _dread_look()
	if _dread_flash <= 0.0:
		if is_instance_valid(_dread_storm):
			_dread_storm.visible = false
		if _dread_air < 0.6 or l.storm.y <= 0.0:
			return
		_dread_storm_t -= delta
		if _dread_storm_t <= 0.0:
			_dread_strike()
		return
	_dread_flash -= delta
	var t := 0.7 - _dread_flash   # две вспышки подряд, вторая слабее
	var k := maxf(exp(-pow((t - 0.06) / 0.05, 2.0)), exp(-maxf(0.0, t - 0.22) * 7.0) * smoothstep(0.17, 0.22, t) * 0.8)
	_dread_storm.global_position = cam.global_position
	_dread_storm.scale = Vector3.ONE * maxf(50.0, cam.far * 0.86)
	(_dread_storm.material_override as ShaderMaterial).set_shader_parameter("flash", k * l.storm_power * 0.3 / maxf(0.05, _surf_env.tonemap_exposure))

func _dread_strike() -> void:
	var l := _dread_look()
	_dread_storm_t = maxf(1.0, randf_range(l.storm.x, maxf(l.storm.x, l.storm.y)))
	_dread_flash = 0.7
	if not is_instance_valid(_dread_storm):
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 32
		s.rings = 16
		_dread_storm = MeshInstance3D.new()
		_dread_storm.name = "DreadStorm"
		_dread_storm.mesh = s
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/dread_storm.gdshader")
		sm.render_priority = -94   # за деревьями и горами, поверх неба и облаков
		_dread_storm.material_override = sm
		_dread_storm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(_dread_storm)
	_dread_storm.visible = true
	var m := _dread_storm.material_override as ShaderMaterial
	var look := -cam.global_transform.basis.z   # чаще в той стороне, куда смотрят
	m.set_shader_parameter("at", Vector2(atan2(look.x, look.z) + randf_range(-0.9, 0.9), randf_range(0.3, 0.6)))
	m.set_shader_parameter("seed", randf() * 50.0)
	m.set_shader_parameter("bolt", 1.0 if l.storm_bolt and randf() < 0.6 else 0.0)
	m.set_shader_parameter("color", l.storm_color)
	m.set_shader_parameter("flash", 0.0)

# ───── КАЖДЫЙ КАДР ─────

func _dread_tick(delta: float) -> void:
	_dread_now = _dread_k_land() * _dread_shown()
	_dread_air = _dread_want()
	if _dread_now <= 0.0 and float((_dread_sent.get("dread", Vector4.ONE) as Vector4).x) <= 0.0:
		if is_instance_valid(_dread_ash) and _dread_ash.visible:
			_dread_ash.visible = false
		if is_instance_valid(_dread_stalk) and _dread_stalk.visible:
			_dread_stalk.visible = false
		if is_instance_valid(_dread_storm) and _dread_storm.visible:
			_dread_storm.visible = false
			_dread_flash = 0.0
		return
	_dread_paint()
	if _dread_now <= 0.0:
		_dread_calm.clear()
	if _dread_now <= 0.0 or cam == null or player == null:
		return
	_dread_calm_t -= delta
	if _dread_calm_t <= 0.0:
		_dread_calm_t = 0.5
		_dread_calm_find()
	_dread_calm_put(delta)
	_dread_ash_tick()
	_dread_stalk_tick()
	_dread_storm_tick(delta)

func _car_frame(delta: float) -> void:
	super(delta)
	_dread_count()
	_dread_tick(delta)
	if not OS.has_feature("editor"):
		return
	_dread_md_t += delta
	if _dread_md_t < 1.0:
		return
	_dread_md_t = 0.0
	var md := FileWatch.md5(DREAD_FILE)
	for pth: String in FileWatch.res(DREAD_LOOKS.trim_suffix("/")):
		md += FileWatch.md5(pth)
	if _dread_md != "" and md != _dread_md:
		Game.reread(DREAD_FILE)
		for pth: String in Game._list_res(DREAD_LOOKS.trim_suffix("/")):
			Game.reread(pth)
		_dread_d = null
		_dread_l.clear()
		_dn_t = 0.0
	_dread_md = md

# пульт открыт, мир на паузе: ночь красится и там
func _lab_look_tick(delta: float) -> void:
	super(delta)
	_dread_tick(delta)

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("dread", Vector4.ZERO)   # параметр общий: меню и другие сцены чистые
	RenderingServer.global_shader_parameter_set("sun_cast", Vector4.ZERO)

# ───── КНОПКИ В P ─────

# посмотреть ночь сейчас: часы встают на полночь, как от ползунка «Который час»
func _dread_show() -> String:
	if not surface:
		return "Страшная ночь бывает только под открытым небом."
	if not _dreadd().enabled:
		return "Страшная ночь выключена галочкой."
	_dread_force(0.0)
	return "Полночь. Крути: видно сразу."

func _dread_day() -> String:
	_clock_set(12.0)
	return "Полдень."
