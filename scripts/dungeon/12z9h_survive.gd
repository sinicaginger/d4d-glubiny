extends "res://scripts/dungeon/12z9h_needs_feel.gd"
# ЗЕМЛИ, ГДЕ БЕЗ НУЖНОЙ ВЕЩИ ИЛИ ДРУГА НЕ ВЫЖИТЬ (config/survive.tres, SurviveDef): жара и мороз опаснее, в глубине земли ещё опаснее,
# в глубине песков пыльные бури. Замков нет. Зонтик и очки делают по рецептам (gives = 13 и 14).
# Биомы не трогает: «глубина» — сколько той же земли вокруг героя, смотрится на ходу.

const SV_FILE := "res://config/survive.tres"
const SV_LOOT := 13
const SV_UMB := 14

var _sv_d: SurviveDef = null
var _sv_md := ""
var _sv_t := 0.0
var _sv_deep := 0.0            # 0 — край земли, 1 — глубина
var _sv_sand := false          # здесь бывают бури
var _sv_wait := 0.0            # до следующей бури, с
var _sv_go := -1.0             # сколько идёт эта буря, с (−1 — тихо); до storm_warn — стена ещё в пути
var _sv_k := 0.0               # буря вокруг героя, 0..1
var _sv_eyes := 0.0            # насколько защищены глаза, плавно
var _sv_dir := Vector3.RIGHT   # откуда идёт
var _sv_wall: MeshInstance3D = null
var _sv_dome: MeshInstance3D = null
var _sv_gust: Array[MeshInstance3D] = []
var _sv_env := {}              # туман без бури
var _sv_fresh := false

func _svd() -> SurviveDef:
	if _sv_d == null:
		_sv_d = load(SV_FILE) as SurviveDef if ResourceLoader.exists(SV_FILE) else null
		if _sv_d == null:
			_sv_d = SurviveDef.new()
			_sv_d.enabled = false
	return _sv_d

func _sv_on() -> bool:
	return _svd().enabled and _climate_on()

# ───── ГЛУБИНА ─────

func _sv_look() -> void:
	_sv_deep = 0.0
	_sv_sand = false
	if not _sv_on():
		return
	var d := _svd()
	var p := player.global_position
	var b := _surf_biome_at(_cell_of(p))
	if b.climate == 0.0 and not _sv_wild(b.id):
		return
	var n := 0
	for r: float in [0.5, 1.0]:
		for i in 8:
			var v := Vector2.from_angle(TAU * i / 8.0) * d.deep_m * r
			var c := _cell_of(p + Vector3(v.x, 0, v.y))
			if c.x >= 0 and c.y >= 0 and c.x < MAP_W and c.y < MAP_H and _surf_biome_at(c).id == b.id:
				n += 1
	_sv_deep = clampf((float(n) - 9.0) / 6.0, 0.0, 1.0)
	_sv_sand = d.storm_biomes.has(b.id) and _sv_deep > 0.5

func _sv_wild(id: String) -> bool:   # земля, где важна глубина
	return _svd().storm_biomes.has(id)

func _sv_hard() -> float:
	return _svd().hurry * (1.0 + _svd().deep_k * _sv_deep)

# ───── ЖАРА И МОРОЗ ─────

func _sv_umb_lvl() -> int:
	var best := 0
	for it: Dictionary in inv:
		if String(it.get("slot", "")) == "umbrella":
			best = maxi(best, int(it.get("lvl", 1)))
	return best

func _sv_umb_hand() -> int:
	return int((inv[hot_sel] as Dictionary).get("lvl", 1)) if hot_sel < inv.size() else 1

func _climate_heat_tick(dt: float) -> void:
	var was := need_cool
	super(dt)
	if not _sv_on() or _clim <= 0.01 or _food_is("cool"):
		return
	var pals := _fr_help(8) * 4.0 * (_svd().hurry - 1.0) * dt
	if need_cool < was:
		need_cool = maxf(0.0, was - (was - need_cool) * _sv_hard())
	elif _sv_deep > 0.0 and not _clim_shade and get("swimming") != true and not driving and (_parasol_on() or _umbrella_open()) and _sv_umb_hand() < 2:
		# простой зонтик в глубине песков спасает не весь
		_clim_cover = false
		need_cool = maxf(0.0, was - _wdef().heat_rate * _clim * _sv_hard() * _sv_deep * _svd().leak * dt)
	need_cool = minf(100.0, need_cool + pals)

func _climate_cold(night_rate: float, cloth: int, dt: float) -> float:
	var r := super(night_rate, cloth, dt)
	if not _sv_on() or _clim >= -0.01 or _food_is("warm") or _lamp_lit():
		return r
	var worn := _warm_worn()
	if r <= 0.0 and worn < 0.99:
		return r   # греет что-то ещё
	# друг, который греет, силён и против такого мороза (сам он греет в 12n2_friends.gd)
	var pals := _fr_help(7) * 4.0 * (_svd().hurry - 1.0)
	var through := (1.0 - worn) + worn * _sv_deep * _svd().leak
	return maxf(r, 0.0) + _wdef().frost_rate * -_clim * maxf(0.0, _sv_hard() * through - (1.0 - worn)) - pals

func _climate_damage(dt: float) -> void:
	super(dt * (_svd().hurt if _sv_on() else 1.0))
	if _sv_on():
		_sv_storm_hurt(dt)

# ───── ПЫЛЬНАЯ БУРЯ ─────

# глаза и рот закрыты: очки, маска или друг, который умеет заслонить от пыли
func _sv_guard() -> float:
	var g := _lt_fx("dust")
	if has_method("_fr_guard"):
		g += float(call("_fr_guard", "dust"))
	return clampf(g, 0.0, 1.0)

# сюда не задувает: крыша, машина, камень или дом с той стороны, откуда ветер
func _sv_hidden() -> bool:
	var p := player.global_position
	if driving or _indoors(p):
		return true
	var from := p + Vector3(0, 0.9, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + _sv_dir * 5.0)
	q.exclude = [player.get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _sv_storm_hurt(dt: float) -> void:
	var d := _svd()
	if _sv_k < 0.6 or d.storm_hurt <= 0.0:
		return
	var k := 1.0 - _sv_guard()
	if k > 0.01 and not _sv_hidden():
		_sv_harm(d.storm_hurt * k * dt, "пыльная буря")

# доля здоровья, и от чего
func _sv_harm(part: float, by: String) -> void:
	if part <= 0.0 or CFG.test_on and CFG.god_immortal or player_hp <= 0.0:
		return
	player_hp = maxf(0.0, player_hp - max_hp * part)
	hurt_flash = maxf(hurt_flash, 0.14)
	if player_hp > 0.0:
		return
	last_hit_by = by
	if int(S.get("revive", 0)) > 0:
		S["revive"] = int(S["revive"]) - 1
		player_hp = max_hp * 0.5
		_say("Второе сердце забилось!", 2.5)
		return
	Audio.play("death")
	_end_run(false)

func _sv_pause() -> float:
	return _svd().storm_every * randf_range(0.67, 1.33)

func _sv_storm_now() -> String:
	if not _sv_on() or not _svd().storms:
		return "Бури выключены или ты не в мире"
	if not _sv_sand:
		return "Бури бывают в глубине песков, дойди туда"
	_sv_wait = 0.0
	return "Идёт"

func _sv_storm_tick(delta: float) -> void:
	var d := _svd()
	var here := _sv_on() and d.storms and _sv_sand
	if _sv_go < 0.0:
		if here:
			_sv_wait -= delta
			if _sv_wait <= 0.0:
				_sv_go = 0.0
				_sv_dir = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
				if not _on_view(_sv_dir) and cam != null:   # чтобы стену было видно: примерно туда, куда смотришь
					var f := -cam.global_basis.z
					_sv_dir = Vector3(f.x, 0, f.z).normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5))
				_say(d.storm_text, 2.5)
	else:
		_sv_go += delta
		if _sv_go > d.storm_warn + d.storm_long or not _sv_on() or not d.storms or _sv_go > d.storm_warn and _sv_deep <= 0.0:
			_sv_go = -1.0
			_sv_wait = _sv_pause()
	var blow := _sv_go >= d.storm_warn
	_sv_k = move_toward(_sv_k, 1.0 if blow else 0.0, delta * (0.6 if blow else 0.25))
	_sv_eyes = move_toward(_sv_eyes, _sv_guard(), delta * 2.0)
	_sv_draw(delta)

func _on_view(v: Vector3) -> bool:
	return cam != null and v.dot(-cam.global_basis.z) > 0.6

func _sv_mat(par: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/dust_storm.gdshader")
	for k: String in par:
		m.set_shader_parameter(k, par[k])
	return m

func _sv_node(mesh: Mesh, m: ShaderMaterial) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.top_level = true
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(n)
	return n

# что висит в воздухе: сколько его, насколько от него защищён, сколько видно без защиты и с ней, густота струй
func _sv_mist() -> Array:
	return [_sv_k, _sv_eyes, _svd().storm_see, _svd().storm_see_on, 1.0]

func _sv_color() -> Color:
	return _svd().storm_color

# цвет пыли при нынешнем свете: ночью она тёмная
func _sv_tint() -> Color:
	var c := _sv_color()
	if _sv_env.is_empty():
		return c
	var l := clampf(((_sv_env["col"] as Color).get_luminance() * float(_sv_env["en"])) * 1.6, 0.12, 1.0)
	return Color(c.r * l, c.g * l, c.b * l)

func _sv_draw(_delta: float) -> void:
	var d := _svd()
	var ms := _sv_mist()
	var mk := float(ms[0])
	var eyes := float(ms[1])
	var way := clampf(_sv_go / maxf(0.1, d.storm_warn), 0.0, 1.0) if _sv_go >= 0.0 else -1.0
	var show := way >= 0.0 and way < 1.0
	if show and not is_instance_valid(_sv_wall):
		_sv_wall = _sv_node(_sv_arc(), _sv_mat({"wall": 1.0, "grain": Vector2(11, 3), "speed": 0.5}))
	if is_instance_valid(_sv_wall):
		_sv_wall.visible = show
		if show:
			var r := lerpf(150.0, 12.0, way)
			_sv_wall.global_transform = Transform3D(Basis.looking_at(_sv_dir, Vector3.UP).scaled_local(Vector3(r, lerpf(46.0, 30.0, way), r)), player.global_position - Vector3(0, 6, 0))
			var wm := _sv_wall.material_override as ShaderMaterial
			wm.set_shader_parameter("k", smoothstep(0.0, 0.15, way))
			wm.set_shader_parameter("tint", _sv_tint())
	if mk > 0.0 and (_sv_gust.is_empty() or not is_instance_valid(_sv_gust[0])):
		_sv_gust.clear()
		for q: Array in [[3.2, 5.0, Vector2(4, 3), 0.9], [7.0, 10.0, Vector2(6, 3), 0.8], [14.0, 18.0, Vector2(9, 4), 0.6]]:
			var c := CylinderMesh.new()
			c.top_radius = q[0]
			c.bottom_radius = q[0]
			c.height = q[1]
			c.cap_top = false
			c.cap_bottom = false
			c.radial_segments = 32
			c.rings = 1
			_sv_gust.append(_sv_node(c, _sv_mat({"grain": q[2], "speed": q[3]})))
	for i in _sv_gust.size():
		var g := _sv_gust[i]
		if not is_instance_valid(g):
			continue
		g.visible = mk > 0.01 and float(ms[4]) > 0.0
		if g.visible:
			g.global_position = cam.global_position
			var gm := g.material_override as ShaderMaterial
			gm.set_shader_parameter("k", mk * float(ms[4]) * lerpf([0.5, 0.65, 0.8][i], [0.12, 0.28, 0.5][i], eyes))
			gm.set_shader_parameter("tint", _sv_tint())
	if mk > 0.0 and not is_instance_valid(_sv_dome):   # облака туман не берёт, их закрывает купол
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		_sv_dome = _sv_node(sm, _sv_mat({"wall": 2.0, "grain": Vector2(8, 6), "speed": 0.25}))
	if is_instance_valid(_sv_dome):
		_sv_dome.visible = mk > 0.01
		if _sv_dome.visible:
			var far := lerpf(ms[2], ms[3], eyes) * 1.3 + 4.0
			_sv_dome.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * far), cam.global_position)
			_sv_dome.sorting_offset = -far
			var dm := _sv_dome.material_override as ShaderMaterial
			dm.set_shader_parameter("k", smoothstep(0.0, 1.0, mk) * lerpf(1.0, 0.94, eyes))
			dm.set_shader_parameter("tint", _sv_tint())
	if is_instance_valid(_air):
		_air.speed_scale = 1.0 + 1.6 * _sv_k

# четверть круга радиусом 1 вокруг −Z, высотой 1
func _sv_arc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	for i in n + 1:
		var a := lerpf(-1.25, 1.25, float(i) / n)
		for y in 2:
			st.set_uv(Vector2(float(i) / n, 1.0 - y))
			st.add_vertex(Vector3(sin(a), y, -cos(a)))
	for i in n:
		for k: int in [0, 1, 2, 2, 1, 3]:
			st.add_index(i * 2 + k)
	return st.commit()

# туман бури поверх обычного. Обычный пересчитывают 5 раз в секунду (_hill_fog), буря плавнее — каждый кадр
func _hill_fog(e: Environment, near: float, far0: float, cur0: float, thick: float) -> void:
	super(e, near, far0, cur0, thick)
	_sv_fresh = true

func _day_tick(delta: float) -> void:
	super(delta)
	var e: Environment = _surf_env
	if e == null:
		return
	if _sv_fresh:
		_sv_fresh = false
		_sv_env = {"a": e.fog_depth_begin, "b": e.fog_depth_end, "c": e.fog_depth_curve, "d": e.fog_density, "col": e.fog_light_color, "en": e.fog_light_energy, "sky": e.fog_sky_affect}
	var ms := _sv_mist()
	if float(ms[0]) <= 0.0 or _sv_env.is_empty():
		return
	var k := smoothstep(0.0, 1.0, float(ms[0]))
	var see := lerpf(ms[2], ms[3], ms[1])
	e.fog_enabled = true
	e.fog_depth_begin = lerpf(float(_sv_env["a"]), 1.0, k)
	e.fog_depth_end = lerpf(float(_sv_env["b"]), see, sqrt(k))
	e.fog_depth_curve = lerpf(float(_sv_env["c"]), 0.8, k)
	e.fog_density = lerpf(float(_sv_env["d"]), 1.0, k)
	e.fog_light_color = (_sv_env["col"] as Color).lerp(_sv_tint(), k)
	e.fog_light_energy = lerpf(float(_sv_env["en"]), 1.0, k)
	e.fog_sky_affect = lerpf(float(_sv_env["sky"]), lerpf(0.97, 0.8, ms[1]), k)
	_horizon_fog(e)

func _car_frame(delta: float) -> void:
	super(delta)
	if player == null or scr != "play" or not surface:
		return
	_sv_t -= delta
	if _sv_t <= 0.0:
		_sv_t = 0.5
		if OS.has_feature("editor"):
			var md := FileWatch.md5(SV_FILE)
			if _sv_md != "" and md != _sv_md:
				Game.reread(SV_FILE)
				_sv_d = null
			_sv_md = md
		_sv_look()
	_sv_storm_tick(delta)

func _surf_car_spawn() -> void:   # новый мир: бури с начала
	super()
	_sv_go = -1.0
	_sv_k = 0.0
	_sv_wait = _sv_pause()

# ───── СДЕЛАТЬ ─────

func _sv_umbrella(lvl: int) -> Dictionary:
	var it := _make_umbrella()
	it["lvl"] = lvl
	if lvl >= 2:
		it["name"] = "Зеркальный зонтик"
		it["rarity"] = 2
		it["value"] = 90
	return it

func _recipe_on(r: RecipeDef) -> bool:
	if r.gives == SV_UMB:
		return _svd().enabled and CFG.umbrella and _sv_umb_lvl() < int(r.item) and (int(r.item) < 2 or _sv_umb_lvl() > 0) and super(r)
	if r.gives == SV_LOOT:
		return _svd().enabled and _lt_def(r.item) != null and super(r)
	return super(r)

func _recipe_make(r: RecipeDef) -> Dictionary:
	if r.gives == SV_UMB:
		return _sv_umbrella(int(r.item))
	if r.gives == SV_LOOT:
		var d := _lt_def(r.item)
		return _at_hero_level(_lt_make.bind(d)) if d != null else {}
	return super(r)

func _recipe_do(r: RecipeDef) -> bool:
	if r.gives == SV_UMB and int(r.item) > 1:   # новый купол на прежнюю ручку: простой зонтик уходит в дело, новый встаёт на его место
		var at := -1
		for i in inv.size():
			if String((inv[i] as Dictionary).get("slot", "")) == "umbrella":
				at = i
		if at < 0 or not _recipe_can(r):
			return false
		var old: Dictionary = inv[at]
		inv[at] = {}
		if super(r):
			var now := inv.find_custom(func(it: Dictionary) -> bool: return String(it.get("slot", "")) == "umbrella")
			if now >= 0 and now != at and (inv[at] as Dictionary).is_empty():
				inv[at] = inv[now]
				inv[now] = {}
			return true
		inv[at] = old
		return false
	return super(r)

func _craft_row(r: RecipeDef) -> Dictionary:
	var row := super(r)
	if _recipe_open(r):
		if r.gives == SV_UMB:
			row["effect"] = "Держит жару и в глубине песков" if int(r.item) > 1 else "Держит жару у края песков"
		elif r.gives == SV_LOOT and _lt_def(r.item) != null and _lt_def(r.item).air > 0.0:
			row["effect"] = "Дышать можно и в ядовитом тумане, и в пыльце"
		elif r.gives == SV_LOOT and _lt_def(r.item) != null and _lt_def(r.item).dust > 0.0:
			row["effect"] = "В пыльную бурю видно и не больно"
	return row

func _sv_trial() -> String:
	var n := 0
	for it: Dictionary in [_sv_umbrella(2), _at_hero_level(_lt_make.bind(_lt_def("ochki"))), _at_hero_level(_lt_make.bind(_lt_def("protivogaz"))), _at_hero_level(_make_cloth.bind(load("res://config/clothes/tulup.tres"))),
			_at_hero_level(_make_cloth.bind(load("res://config/clothes/ushanka.tres"))), _at_hero_level(_make_cloth.bind(load("res://config/clothes/valenki.tres")))]:
		n += 1 if _add_to_inv(it) else 0
	torches += 5
	return "В рюкзаке: %d из 6" % n
