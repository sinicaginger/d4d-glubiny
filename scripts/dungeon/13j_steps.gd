extends "res://scripts/dungeon/13i_traits.gd"
# ГЛУБИНЫ · подземелье · СЛЕДЫ НА ПЕСКЕ И СНЕГУ (config/steps.tres, StepsDef): герой, враги, друзья, звери, птицы, колёса.
# Все следы — один MultiMesh по кругу: новый ложится на место самого старого. Тают они в шейдере (step_print.gdshader), поэтому
# лежащий след не стоит ничего, а процессору остаётся смотреть, кто рядом сделал шаг. Никого не двигает и ничего не сохраняет.

const FT_FILE := "res://config/steps.tres"
const FT_ROUND := 512.0       # часы следов ходят по кругу: в MultiMesh числа короткие
const FT_NEAR := 45.0         # чьи следы нужны: не дальше от героя, м
enum {FT_SHOE, FT_PAW, FT_LONG, FT_HOOF, FT_FIN, FT_BALL, FT_BIRD, FT_DOT, FT_TYRE, FT_GROOVE}
const FT_FORMS := {0: FT_PAW, 1: FT_LONG, 2: FT_BALL, 3: FT_HOOF, 4: FT_BALL, 5: FT_BALL, 6: FT_FIN, 7: FT_PAW, 8: FT_HOOF, 9: FT_HOOF, 10: FT_FIN, 11: FT_BALL, 12: FT_BALL, 13: FT_BALL, 14: FT_BALL}   # облик (CreatureDef.form) → след
const FT_KINDS := {"iron_dog": FT_PAW, "frosthorn": FT_HOOF, "slime": FT_BALL, "stump": FT_BALL, "ember": FT_BALL, "snowmaw": FT_BALL, "oilling": FT_BALL, "sandray": FT_BALL, "burrower": FT_BALL}   # враги из частей, которые ходят не на двух ногах
const FT_SHAPES := {"beast": FT_PAW, "bug": FT_DOT, "blob": FT_BALL, "shroom": FT_BALL, "": FT_BALL}

var _ft_d: StepsDef
var _ft_md := ""
var _ft_mm: MultiMeshInstance3D
var _ft_now := 0.0
var _ft_i := 0                # сюда ляжет следующий
var _ft_n := 0                # сколько лежит; самый старый — _ft_i − _ft_n
var _ft_end := PackedFloat64Array()   # когда растает каждый, по часам без круга
var _ft_clock := 0.0
var _ft_t := 0.0
var _ft_who: Array = []       # кто рядом: [узел, вид, ширина шага, длина следа, своё время, запись врага]
var _ft_was := {}             # узел → [где был последний след, какая нога, в прыжке ли]
var _ft_side := 1.0
var _ft_last := Vector3.INF   # где герой сделал прошлый шаг
var _ft_roll := {}            # колесо → где кончилась его колея
var _ft_kind := {}            # биом → 0 нет следов, 1 песок, 2 снег

func _ftd() -> StepsDef:
	if _ft_d == null:
		_ft_d = load(FT_FILE) as StepsDef if ResourceLoader.exists(FT_FILE) else StepsDef.new()
	return _ft_d

func _fx_list() -> Array:
	return super() + [["res://shaders/step_print.gdshader", QuadMesh.new()]]

func _surf_car_spawn() -> void:
	super()
	_ft_forget()

func _ft_forget() -> void:
	if is_instance_valid(_ft_mm):
		_ft_mm.queue_free()
	_ft_mm = null
	_ft_i = 0
	_ft_n = 0
	_ft_who = []
	_ft_was = {}
	_ft_roll = {}
	_ft_kind = {}
	_ft_last = Vector3.INF

func _car_frame(delta: float) -> void:
	super(delta)
	if player == null or not surface or not world_on or not is_instance_valid(world_root) or Game.nature_only() or not _live():
		return
	var d := _ftd()
	_ft_t -= delta
	if _ft_t <= 0.0:
		_ft_t = 0.5
		_ft_slow(d)
	if not d.enabled:
		return
	_ft_clock += delta
	_ft_now = fmod(_ft_clock, FT_ROUND)
	for w: Array in _ft_who:
		if is_instance_valid(w[0]):
			_ft_walk(w, d)
	if d.wheels:
		_ft_wheels(d)
	if _ft_n > 0 and is_instance_valid(_ft_mm):
		var m := _ft_mm.material_override as ShaderMaterial
		m.set_shader_parameter("now", _ft_now)
		m.set_shader_parameter("head", float(_ft_i))

# ───── КТО РЯДОМ ─────

# дважды в секунду: кто может наследить, что растаяло, где солнце
func _ft_slow(d: StepsDef) -> void:
	_ft_hot()
	if not d.enabled:
		if is_instance_valid(_ft_mm):
			_ft_forget()
		return
	if is_instance_valid(_ft_mm) and _ft_mm.multimesh.instance_count != d.many:
		_ft_forget()
	_ft_who.clear()
	var pp := player.global_position
	var far := FT_NEAR * FT_NEAR
	if d.mobs:
		for e: Dictionary in enemies:
			if bool(e["flying"]) or bool(e.get("ghostly", false)) or not is_instance_valid(e["node"]):
				continue
			if (e["node"] as Node3D).global_position.distance_squared_to(pp) > far:
				continue
			var kind := _ft_mob(String(e["kind"]))
			var r := float(e["rad"])
			var two := kind == FT_SHOE
			_ft_who.append([e["node"], kind, r * (0.4 if kind != FT_BALL else 0.0), clampf(r * (0.85 if two else 0.7), 0.2, 1.2), d.life_mobs, e])
	if d.friends:
		for f: Dictionary in _fr:
			if not f.has("sit"):
				_ft_beast(f, d.life, pp, far)
		for c: Dictionary in cr_wild:
			if not c.has("trk"):      # за редким зверем тянутся свои следы (13i_traits.gd)
				_ft_beast(c, d.life_mobs, pp, far)
		for g: Variant in [_giant, _giant_kid]:
			if is_instance_valid(g) and not (g as SnowGiant).step.is_connected(_ft_giant):
				(g as SnowGiant).step.connect(_ft_giant.bind(g))
	if d.birds:
		for f: Dictionary in bird_fields:
			if bool(f["on"]):
				for b: Dictionary in f["birds"]:
					if is_instance_valid(b["node"]) and (b["node"] as Node3D).global_position.distance_squared_to(pp) < far:
						_ft_who.append([b["node"], FT_BIRD, 0.16, 0.5, d.life_mobs, null])
	# кто ушёл, того забываем
	if _ft_was.size() > 64:
		_ft_was = {}
	_ft_old()
	if _ft_n > 0 and is_instance_valid(_ft_mm):
		_ft_look(d)

func _ft_beast(c: Dictionary, life: float, pp: Vector3, far: float) -> void:
	var lk := c["node"] as Node3D if is_instance_valid(c["node"]) else null
	var k: CreatureDef = c["def"]
	if lk == null or k.hover > 0.0 or lk.global_position.distance_squared_to(pp) > far:
		return
	var s := sqrt(maxf(0.3, k.size)) * sqrt(maxf(0.5, _crd().big))
	_ft_who.append([lk, int(FT_FORMS.get(k.form, FT_PAW)), 0.12 * s, 0.26 * s, life, null])

func _ft_mob(kind: String) -> int:
	if FT_KINDS.has(kind):
		return FT_KINDS[kind]
	return int(FT_SHAPES.get(MobModel.auto_shape(kind.trim_suffix("_big")), FT_SHOE))

# ───── ШАГИ ─────

func _ft_walk(w: Array, d: StepsDef) -> void:
	var nd: Node3D = w[0]
	var p := nd.global_position
	var was: Array = _ft_was.get(nd, [])
	if was.is_empty():
		_ft_was[nd] = [p, 1.0, false]
		return
	var e: Variant = w[5]
	var v := Vector2(p.x - was[0].x, p.z - was[0].z)
	var far := v.length_squared()
	if e != null and (e as Dictionary).has("hop"):      # прыгает: след там, где приземлился
		var up := float(e.get("hop_y", 0.0)) > 0.02
		var landed: bool = was[2] and not up
		was[2] = up
		if not landed or far < 0.04:
			return
	else:
		var stride := maxf(0.3, float(w[3]) * (1.7 if int(w[1]) in [FT_SHOE, FT_BIRD] else 1.45) * d.size)
		if far < stride * stride:
			return
	was[0] = p
	if far > 25.0:      # перенёсся
		return
	if e != null:
		if bool(e.get("under", false)) or float(e.get("y", 0.0)) > 0.15:
			return
		p.y = float(e["gy"])
	was[1] = -float(was[1])
	var yaw := atan2(-v.x, -v.y)
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * float(was[1]) * float(w[2])
	_ft_print(p + side, yaw, int(w[1]), float(w[3]) * d.size, float(was[1]), float(w[4]))

# ступня героя (или лапа птицы под ним) встала на землю: зовётся вместе со звуком шага
func _ft_hero(at: Vector3) -> void:
	var d := _ftd()
	if not d.enabled or not surface or not world_on or driving or board_on or surfing or swimming or climbing:
		return
	if not (d.birds if riding else d.hero):
		return
	var pp := player.global_position
	var v := Vector2(pp.x - _ft_last.x, pp.z - _ft_last.z) if _ft_last != Vector3.INF else Vector2.ZERO
	_ft_last = pp
	_ft_side = -_ft_side
	var yaw := atan2(-v.x, -v.y) if v.length() > 0.15 and v.length() < 4.0 else player.global_rotation.y
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var off := Vector2(at.x - pp.x, at.z - pp.z)
	if off.length() < 0.06:      # место ступни неизвестно: чуть сбоку от середины
		at += right * _ft_side * (0.2 if riding else 0.13)
	else:
		_ft_side = 1.0 if right.x * off.x + right.z * off.y > 0.0 else -1.0
	at.y = pp.y - 0.9
	_ft_print(at, yaw, FT_BIRD if riding else FT_SHOE, (0.6 if riding else 0.32) * d.size, _ft_side, d.life)

func _ft_giant(at: Vector3, g: SnowGiant) -> void:
	if at.distance_squared_to(player.global_position) < 6400.0:
		_ft_print(at, g.rotation.y, FT_BALL, 1.9 * g.k, 1.0, _ftd().life)

# ───── КОЛЁСА ─────

func _ft_wheels(d: StepsDef) -> void:
	if driving and is_instance_valid(car):
		var moto := car.cnt == 2
		for i in range(car.cnt / 2, car.cnt):      # задние: они катятся по колее передних, две поверх — вдвое темнее
			var w: Dictionary = car.wheels[i]
			if not bool(w["on"]):
				_ft_roll.erase(i)
				continue
			_ft_pull(i, w["at"], _car_def().wheel_width * 1.1 if not moto else 0.17, FT_TYRE, absf(car.speed), d)
	elif board_on or surfing:
		if player.is_on_floor():
			_ft_pull(9, player.global_position - Vector3(0, 0.9, 0), 0.34 if board_on else 0.5, FT_GROOVE, 6.0, d)
		else:
			_ft_roll.erase(9)
	elif not _ft_roll.is_empty():
		_ft_roll = {}

# колея тянется отрезками, кратными 0.5 м: так рисунок протектора на стыках сходится. Быстро едешь — отрезки длиннее
func _ft_pull(key: int, at: Vector3, wide: float, kind: int, speed: float, d: StepsDef) -> void:
	if not _ft_roll.has(key):
		_ft_roll[key] = at
		return
	var a: Vector3 = _ft_roll[key]
	var v := Vector3(at.x - a.x, 0, at.z - a.z)
	var long := 0.5 * clampf(ceilf(speed / 5.0), 1.0, 4.0)
	if v.length() < long:
		return
	if v.length() > 8.0:
		_ft_roll[key] = at
		return
	v = v.normalized()
	while Vector2(at.x - a.x, at.z - a.z).length() >= long:
		var b := a + v * long
		b.y = lerpf(a.y, at.y, clampf(long / maxf(long, Vector2(at.x - a.x, at.z - a.z).length()), 0.0, 1.0))
		var ga := _ft_floor(a)
		var gb := _ft_floor(b)
		if absf(ga.y - a.y) < 0.35 and absf(gb.y - b.y) < 0.35:
			_ft_line(ga, gb, wide, kind, long, d.life)
		a = b
	_ft_roll[key] = a

func _ft_line(a: Vector3, b: Vector3, wide: float, kind: int, long: float, life: float) -> void:
	var mid := (a + b) * 0.5
	var snow := _ft_on(mid)
	if snow < 0:
		return
	var back := (a - b)
	var n := _ft_up(mid)
	var right := n.cross(back).normalized()
	var full := wide * 1.53       # сама колея — 0.72 от половины, дальше валик
	_ft_put(Transform3D(Basis(right * full, back.cross(right).normalized(), back * 1.01), mid), Color(float(kind), long, 1.0, _ft_now), snow, 0.8, full, life)

# ───── КУДА ЛОЖИТСЯ ─────

func _ft_floor(p: Vector3) -> Vector3:
	return _bird_ground(p) if sg_on else Vector3(p.x, _surf_h(p), p.z)

func _ft_up(p: Vector3) -> Vector3:
	if not sg_on:
		return Vector3.UP
	var e := 0.25
	return Vector3(_surf_raw(p.x - e, p.z) - _surf_raw(p.x + e, p.z), 2.0 * e, _surf_raw(p.x, p.z - e) - _surf_raw(p.x, p.z + e)).normalized()

# что под ногой: −1 — следов не бывает, 0 — песок, 1 — снег. p — точка на земле
func _ft_on(p: Vector3) -> int:
	var c := _cell_of(p)
	if not _inb(c.x, c.y):
		return -1
	var wd := _wdef()
	var land := -1
	if p.y < wd.water_level + wd.beach_height + 0.03:      # берег: та же граница, что в шейдере земли
		land = 0
	else:
		var b := _surf_biome_at(c)
		if not _ft_kind.has(b):
			_ft_kind[b] = 1 if _sg_snowy(b) > 0.5 else 0 if _sg_sandy(b) > 0.5 else -1
		land = _ft_kind[b]
	if land < 0 or _road_at(p.x, p.z):
		return -1
	if p.y < wd.water_level + 0.02 or pool_map.size() > 0 and pool_map[_idx(c.x, c.y)] == 1 and p.y < float(liquid_lvl.get(c, -99.0)) + 0.02:
		return -1
	return land

func _ft_print(p: Vector3, yaw: float, kind: int, long: float, side: float, life: float) -> void:
	var g := _ft_floor(p)
	if absf(g.y - p.y) > 0.4:      # стоит на камне, крыльце, мосту
		return
	var snow := _ft_on(g)
	if snow < 0:
		return
	var up := _ft_up(g)
	if up.y < 0.75:      # на круче уже скала
		return
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw)).rotated(Vector3.UP, randf_range(-0.08, 0.08))
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var s := long * 1.3 * randf_range(0.95, 1.05)
	_ft_put(Transform3D(Basis(fwd.cross(up) * s * side, up, -fwd * s), g), Color(float(kind), randf(), 1.0, _ft_now), snow, 1.0, s, life)

func _ft_put(x: Transform3D, info: Color, snow: int, deep: float, wide: float, life: float) -> void:
	if not is_instance_valid(_ft_mm):
		_ft_make()
	var mm := _ft_mm.multimesh
	x.origin += x.basis.y * 0.01
	mm.set_instance_transform(_ft_i, x)
	mm.set_instance_custom_data(_ft_i, info)
	mm.set_instance_color(_ft_i, Color(float(snow), life / maxf(1.0, maxf(_ftd().life, _ftd().life_mobs)), deep, wide / 4.0))
	_ft_end[_ft_i] = _ft_clock + life
	_ft_i = (_ft_i + 1) % mm.instance_count
	if _ft_n == 0:
		_ft_mm.visible = true
		_ft_look(_ftd())
	_ft_n = mini(_ft_n + 1, mm.instance_count)

# растаявшие с конца. Все растаяли — узел не рисуется вовсе
func _ft_old() -> void:
	if _ft_n == 0 or not is_instance_valid(_ft_mm):
		return
	var mm := _ft_mm.multimesh
	while _ft_n > 0:
		var i := posmod(_ft_i - _ft_n, mm.instance_count)
		if _ft_end[i] > _ft_clock:
			break
		mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
		_ft_n -= 1
	_ft_mm.visible = _ft_n > 0

func _ft_make() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = _ftd().many
	_ft_end.resize(mm.instance_count)
	for i in mm.instance_count:
		mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
	_ft_mm = MultiMeshInstance3D.new()
	_ft_mm.name = "Steps"
	_ft_mm.multimesh = mm
	_ft_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ft_mm.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(6000, 2000, 6000))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/step_print.gdshader")
	m.render_priority = -10      # под всем прозрачным: дымом, водой, пылью
	_ft_mm.material_override = m
	_ft_i = 0
	_ft_n = 0
	world_root.add_child(_ft_mm)
	_ft_look(_ftd())

func _ft_look(d: StepsDef) -> void:
	var m := _ft_mm.material_override as ShaderMaterial
	m.set_shader_parameter("life", maxf(d.life, d.life_mobs))
	m.set_shader_parameter("many", float(_ft_mm.multimesh.instance_count))
	m.set_shader_parameter("see", d.see)
	m.set_shader_parameter("dark", d.dark)
	m.set_shader_parameter("deep", Vector2(d.sand_deep, d.snow_deep))
	m.set_shader_parameter("sand_shade", d.sand_shade)
	m.set_shader_parameter("snow_shade", d.snow_shade)
	var sn := _day_sun()
	if sn != null and sn.is_visible_in_tree():
		var at := sn.global_basis.z.normalized()
		m.set_shader_parameter("sun_dir", at)
		m.set_shader_parameter("sun_k", 0.75 * clampf(sn.light_energy, 0.0, 1.0) * smoothstep(0.0, 0.15, at.y))
	else:
		m.set_shader_parameter("sun_k", 0.0)

# ───── ПРАВКА НА ХОДУ ─────

func _ft_hot() -> void:
	if not OS.has_feature("editor"):
		return
	var md := FileWatch.md5(FT_FILE)
	if _ft_md != "" and md != _ft_md:
		Game.reread(FT_FILE)
		_ft_d = null
	_ft_md = md
