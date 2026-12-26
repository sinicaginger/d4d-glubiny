extends "res://scripts/dungeon/12f_goals.gd"
# ВНЕДОРОЖНИК И МОТОЦИКЛ: посадка, управление, камера, звук, пыль, удары по врагам. Настройки — config/car.tres
# (CarDef) и config/moto.tres (MotoDef),
# физика — scripts/car/car_body.gd, вид — scripts/car/car_look.gd.
# За рулём riding тоже true («не пешком»): уворот, лазание, умения и так далее выключаются там же, где на птице.

const VEH_FILES := ["res://config/car.tres", "res://config/moto.tres"]
const CAR_BIG := "res://config/car_big.tres"   # машина с большими колёсами: ездит вместо car.tres, если включена в transport.tres
const VEH_NAMES := ["Машина", "Мотоцикл"]
# Поля одной машины. Всё в этом файле работает с «нынешней»: car, car_look, _car_… — это она. Остальные лежат в _veh,
# и _veh_pick(i) меняет их местами. Пока едешь, нынешняя — та, за рулём которой сидишь, иначе — последняя
const VEH_KEEP: Array[String] = ["car", "car_look", "_car_at", "_car_known", "_car_it", "_car_d", "_car_md", "_car_good", "_car_good_t",
	"_car_stuck", "_car_stuck_at", "_car_sunk", "_car_ghost_n", "_car_tip_t", "_car_lie_t", "_car_fix_t", "_car_fix_at", "_car_fix_n", "_car_trail",
	"_car_held", "_car_src", "_car_hot_t", "_car_v", "_car_lamps", "_car_lamps_own", "_car_snd", "_car_skid", "_car_dust", "_car_gas"]
var _veh: Array = [{}, {}]
var _veh_i := 0
var _veh_drv := -1                # на какой едем

var car: CarBody
var car_look: CarLook
var _car_at := Transform3D()      # где машина стояла в последний раз (переживает спуск в пещеру)
var _car_known := false
var _car_it: Dictionary = {}
var _car_d: CarDef
var _car_md := ""
var _car_src := ""                # из какого файла настройки: машин две, выбирает transport.tres → car_big
var _car_hot_t := 0.0
var _car_good := Transform3D()    # последнее место, где она уверенно ехала: сюда её вытаскивает
var _car_good_t := 0.0
var _car_stuck := 0.0
var _car_stuck_at := Vector3.ZERO
var _car_sunk := 0.0
var _car_yaw := 0.0
var _car_orb := 0.0               # orb_yaw/orb_pitch, какими их оставила машина: отличаются — крутят мышью
var _car_orb_p := 0.0
var _car_mouse := 0.0             # сколько секунд мышь не трогают
var _car_cam_k := 0.0
var _car_ghost_n := 0
var _car_lie_t := 0.0             # сколько секунд мотоцикл лежит, а газ нажат
var _car_tip_t := 0.0             # сколько секунд почти не касается земли колёсами
var _car_fix_t := -100.0          # когда и где поставили на колёса в прошлый раз
var _car_fix_at := Vector3.ZERO
var _car_fix_n := 0
var _car_trail: Array[Transform3D] = []   # где машина спокойно ехала: свежие в конце, через 3 м
var _car_held := false            # игра на паузе: машина замерла
var _car_v := [Vector3.ZERO, Vector3.ZERO]
var _car_lamps := false
var _car_lamps_own := false       # фары переключали клавишей
var _car_snd: AudioStreamPlayer3D
var _car_skid: AudioStreamPlayer3D
var _car_dust: Array[CPUParticles3D] = []
var _car_lbl: Label
var _car_kind := "grass"
var _car_gas := 1.0               # бензин: 0 — пусто, 1 — полный бак (12f_fuel.gd)

func _car_def() -> CarDef:
	if _car_d == null:
		var f := _veh_file(_veh_i)
		_car_src = f
		_car_d = load(f) as CarDef if ResourceLoader.exists(f) else (CarDef.new() if _veh_i == 0 else MotoDef.new())
	return _car_d

func _car_big() -> bool:
	return (load("res://config/transport.tres") as TransportDef).car_big

func _veh_file(i: int) -> String:
	return CAR_BIG if i == 0 and _car_big() else VEH_FILES[i]

# галочка «есть в мире» у обеих машин общая
func _veh_on(i: int) -> bool:
	return (load(VEH_FILES[i]) as CarDef).enabled

func _veh_look(d: CarDef) -> CarLook:
	return MotoLook.new() if d is MotoDef else (BigLook.new() if d is BigCarDef else CarLook.new())

func _veh_pick(i: int) -> void:
	if i == _veh_i:
		return
	var old := {}
	for k: String in VEH_KEEP:
		old[k] = get(k)
	_veh[_veh_i] = old
	var now: Dictionary = _veh[i]
	_veh_i = i
	if now.is_empty():
		# первый раз: всё как в начале
		car = null
		car_look = null
		_car_known = false
		_car_it = {}
		_car_d = null
		_car_md = ""
		_car_src = ""
		_car_hot_t = 0.0
		_car_trail = []
		_car_snd = null
		_car_skid = null
		_car_dust = []
		_car_v = [Vector3.ZERO, Vector3.ZERO]
		_car_held = false
		_car_lamps = false
		_car_lamps_own = false
		_car_gas = 1.0
		return
	for k: String in VEH_KEEP:
		set(k, now[k])

func _veh_each(f: Callable) -> void:
	var was := _veh_i
	for i in VEH_FILES.size():
		_veh_pick(i)
		f.call()
	_veh_pick(was)

# сидим именно на этой
func _car_mine() -> bool:
	return driving and _veh_drv == _veh_i

# та, у которой стоит герой: из interacts
func _car_pick(it: Dictionary) -> void:
	if not driving and it.has("veh"):
		_veh_pick(int(it["veh"]))

# вид: общая галочка реалистичного вида; пока её нет — как земля (гладкая или кубики)
func _car_real() -> bool:
	var v: Variant = Gfx.value("real")
	return bool(v) if v is bool else sg_on

# ───── ПОЯВЛЕНИЕ ─────

func _surf_car_spawn() -> void:
	_car_out_state()
	_veh_each(_car_spawn)

func _car_spawn() -> void:
	car = null
	car_look = null
	_car_snd = null
	_car_skid = null
	_car_it = {}
	if not _veh_on(_veh_i) or Game.nature_only() or try_biome != null:
		return
	if not _car_known:
		_car_at = _car_place_near(start_cell)
		_car_known = true
	elif _car_at.origin.y < _surf_raw(_car_at.origin.x, _car_at.origin.z) - 0.5:
		_car_at = _car_on_ground(_car_at.origin, _car_at.basis.get_euler().y)   # мир перестроили, земля стала выше
	car = MotoBody.new() if _car_def() is MotoDef else CarBody.new()
	world_root.add_child(car)
	car.setup(_car_def())
	car.see_through(tree_crowns)
	car.surface_at = _car_surface
	car.water_at = _car_water
	car.place(_car_at)
	_car_good = _car_at
	_car_dress()
	_car_it = {"kind": "car", "veh": _veh_i, "pos": _car_at.origin + Vector3(0, 0.95, 0), "node": car, "on_map": _car_def().on_map}
	interacts.append(_car_it)

func _car_dress() -> void:
	if car_look != null:
		car_look.queue_free()
	car_look = _veh_look(_car_def())
	car_look.top_level = true
	car.add_child(car_look)
	car_look.build(_car_def(), _car_real())
	car_look.set_lamps(_car_lamps)
	car_look.global_transform = car.global_transform
	if _car_snd == null or not is_instance_valid(_car_snd):
		_car_snd = AudioStreamPlayer3D.new()
		_car_skid = AudioStreamPlayer3D.new()
		for a: AudioStreamPlayer3D in [_car_snd, _car_skid]:
			a.bus = "SFX"
			a.unit_size = 8.0
			a.max_distance = 90.0
			car.add_child(a)
		_car_snd.stream = _car_def().engine_sound if _car_def().engine_sound != null else _car_engine_wav(car.cnt)
		_car_skid.stream = _car_noise_wav()
	_car_dust.clear()
	for i in car.cnt:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.amount = 14
		p.lifetime = 1.1
		p.local_coords = false
		p.direction = Vector3(0, 0.6, 0.8)
		p.spread = 35.0
		p.initial_velocity_min = 0.6
		p.initial_velocity_max = 2.0
		p.gravity = Vector3(0, 0.5, 0)
		p.damping_min = 0.8
		p.damping_max = 1.6
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.2
		var cv := Curve.new()
		cv.add_point(Vector2(0, 0.35))
		cv.add_point(Vector2(1, 1.0))
		p.scale_amount_curve = cv
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 0.45))
		gr.set_color(1, Color(1, 1, 1, 0.0))
		p.color_ramp = gr
		var qm: PrimitiveMesh
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if _car_real():
			var q := QuadMesh.new()
			q.size = Vector2(0.9, 0.9)
			qm = q
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.billboard_keep_scale = true
			m.albedo_texture = _car_puff_tex()
		else:
			var bx := BoxMesh.new()
			bx.size = Vector3.ONE * 0.16
			qm = bx
		qm.material = m
		p.mesh = qm
		car_look.add_child(p)
		_car_dust.append(p)

func _car_puff_tex() -> Texture2D:
	var g := GradientTexture2D.new()
	g.width = 32
	g.height = 32
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(1, 1, 1, 1))
	g.gradient.set_color(1, Color(1, 1, 1, 0))
	return g

# ровное место рядом со стартом, по возможности — перед глазами
# тестовый старт перенёс героя (12c_progress.gd) — машина ждёт рядом с новым местом
func _car_bring(c: Vector2i) -> void:
	if not driving:
		_veh_bring(c)

# машина и мотоцикл — к этой клетке, на колёса
func _veh_bring(c: Vector2i) -> void:
	_veh_each(func() -> void:
		if is_instance_valid(car):
			_car_at = _car_place_near(c)
			_car_good = _car_at
			car.place(_car_at)
			_car_it["pos"] = _car_mid())

func _car_place_near(c0: Vector2i) -> Transform3D:
	var look := Vector2(wild_dir) if wild_now and wild_cell.x >= 0 else Vector2(0, 1)
	var want := _car_def().start_dist / CELL
	var best := c0
	var bs := -INF
	for dy in range(-14, 15):
		for dx in range(-14, 15):
			var c := c0 + Vector2i(dx, dy)
			var v := Vector2(dx, dy)
			if v.length() < 2.4 or not _car_free(c):
				continue
			var s := -absf(v.length() - want) + v.normalized().dot(look) * 1.5
			if s > bs:
				bs = s
				best = c
	var p := _cc(best)
	var to := Vector2(best - c0)
	return _car_on_ground(Vector3(p.x, 0, p.z), atan2(-to.x, -to.y) + PI * 0.65)   # боком к герою

func _car_free(c: Vector2i) -> bool:
	if c.x < 4 or c.y < 4 or c.x > MAP_W - 5 or c.y > MAP_H - 5:
		return false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			if not _walk(n) or pool_map[_idx(n.x, n.y)] == 1 or absf(_fh(n) - _fh(c)) > 0.8 or (surf_props.has(n) and str(surf_props[n]) != "start"):
				return false
	var p := _cc(c)
	for it: Dictionary in interacts:
		if Vector2((it["pos"] as Vector3).x - p.x, (it["pos"] as Vector3).z - p.z).length() < 3.5:
			return false
	return true

# по наклону земли, чуть выше неё
func _car_on_ground(p: Vector3, yaw: float) -> Transform3D:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var h := func(q: Vector3) -> Vector3: return Vector3(q.x, _ground_y(q.x, q.z, p.y), q.z)
	var a: Vector3 = h.call(p + f * 1.3)
	var b: Vector3 = h.call(p - f * 1.3)
	var c: Vector3 = h.call(p + r * 0.8)
	var d: Vector3 = h.call(p - r * 0.8)
	var ff := (a - b).normalized()
	var up := (c - d).cross(a - b).normalized()
	if up.y < 0.0:
		up = -up
	var bs := Basis(ff.cross(up).normalized(), up, -ff).orthonormalized()
	return Transform3D(bs, Vector3(p.x, maxf((a.y + b.y) * 0.5, maxf((c.y + d.y) * 0.5, _ground_y(p.x, p.z, p.y))) + 0.12, p.z))

# ───── ЗЕМЛЯ И ВОДА ПОД КОЛЕСОМ ─────

func _car_surface(p: Vector3, n: Vector3) -> Array:
	var d := _car_def()
	var wet := lerpf(1.0, d.in_rain, clampf(_wx_f("rain", 0.0), 0.0, 1.0))
	if _sw_on(p):
		return [d.on_highway * wet, 0.45, "highway"]
	if p.y > _surf_raw(p.x, p.z) + 0.6:
		return [wet, 1.0, "rock"]   # камень, мост, пол дома
	if _road_at(p.x, p.z):
		if _road_high_at(p.x, p.z):
			return [d.on_highway * wet, 0.45, "highway"]
		return [d.on_road * wet, 0.7, "road"]
	var b := _surf_biome_at(_cell_of(p))
	if b.climate < -0.3:
		return [d.on_snow, 2.0, "snow"]
	if n.y < 0.76:
		return [d.on_rock * wet, 1.0, "rock"]
	if b.climate > 0.3 or b == _coast_biome() or p.y < _wdef().water_level + _wdef().beach_height:
		return [d.on_sand, 3.5, "sand"]
	return [wet, 1.4, "grass"]

func _car_water(p: Vector3) -> float:
	var c := _cell_of(p)
	return float(liquid_lvl.get(c, -INF)) if _inb(c.x, c.y) and pool_map[_idx(c.x, c.y)] == 1 else -INF

# ───── СЕСТЬ И ВЫЙТИ ─────

func _car_toggle() -> void:
	if not is_instance_valid(car):
		return
	if driving:
		if car.linear_velocity.length() > 6.0 and car.global_basis.y.y > 0.6:   # из перевёрнутой выйти можно всегда
			_say("Сначала притормози", 1.0)
			return
		_car_exit()
		return
	driving = true
	_veh_drv = _veh_i
	riding = true
	sitting = false
	_ro_stop_walk()
	call("_lock_clear")
	knock = Vector3.ZERO
	blocking = false
	head.position.y = 0.7
	interacts.erase(_car_it)
	cur_interact = {}
	_car_ghost(true)
	cam_exclude.append(car.get_rid())
	car.parked = false
	_car_stuck = 0.0
	_car_yaw = car.global_rotation.y
	_car_mouse = 10.0
	_car_orb = orb_yaw
	_car_orb_p = orb_pitch
	player.rotation.y = _car_yaw
	if not _car_lamps_own:
		_car_set_lamps(_is_night())
	Audio.play("door", car.global_position)
	_log("W S A D — ехать, пробел — ручник", Color(0.8, 0.9, 1.0))
	if car is MotoBody and (_car_def() as MotoDef).rear_angle > 0.0:
		_log("Стрелка ↓ вместе с W — на заднее колесо", Color(0.8, 0.9, 1.0))
	_log("L — фары, E — выйти", Color(0.8, 0.9, 1.0))

# герой и машина не толкают друг друга, пока он в ней; после выхода — ещё мгновение, иначе её подбросит
func _car_ghost(on: bool) -> void:
	_car_ghost_n = 0 if on else 6
	if on and is_instance_valid(car):
		car.add_collision_exception_with(player)
		player.add_collision_exception_with(car)

# герой больше не за рулём (без перемещения): выход, спуск в пещеру, смерть, перестройка мира
func _car_out_state() -> void:
	if driving:
		driving = false
		riding = false
		_car_ghost(false)
		head.position.y = 0.7
		vel_y = 0.0
		player.velocity = Vector3.ZERO
	cam_exclude.clear()
	if _car_lbl != null:
		_car_lbl.visible = false

func _car_exit() -> void:
	var to := _car_exit_spot()
	_car_out_state()
	car.parked = true
	car.gas = 0.0
	car.turn = 0.0
	player.global_position = to
	fall_peak = to.y
	_car_it["pos"] = _car_mid()
	interacts.append(_car_it)
	Audio.play("door", to)

func _car_mid() -> Vector3:
	return car.global_transform * Vector3(0, 0.95, 0)

# Куда встать: ищем вокруг машины по сторонам света, а не по её дверям, — она может лежать на боку, на крыше или
# застрять между камнями. Сначала вплотную и чтобы между машиной и местом не было стены, потом дальше, под открытым небом.
func _car_exit_spot() -> Vector3:
	var mid := _car_mid()
	var side := -car.global_basis.x   # водительская дверь
	var a0 := atan2(side.z, side.x) if Vector2(side.x, side.z).length() > 0.2 else 0.0
	for far: bool in [false, true]:
		var r := 1.2
		while r < (3.4 if not far else 9.0):
			for i in 16:
				var a := a0 + float((i + 1) / 2) * (1.0 if i % 2 == 0 else -1.0) * TAU / 16.0
				var p := _car_stand(mid, Vector3(cos(a), 0, sin(a)) * r, far)
				if p != Vector3.INF:
					return p
			r += 0.35
	# совсем некуда — туда, где машина последний раз нормально ехала
	return _car_good.origin + Vector3(0, 1.3, 0)

func _car_ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [player.get_rid(), car.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(q)

# может ли герой стоять в mid + o; INF — нет
func _car_stand(mid: Vector3, o: Vector3, far: bool) -> Vector3:
	var at := mid + o
	var hit := _car_ray(at + Vector3(0, 30.0 if far else 0.6, 0), at - Vector3(0, 4.0, 0))
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return Vector3.INF
	var p: Vector3 = hit["position"] + Vector3(0, 1.0, 0)
	var up := p.y - 1.0 - mid.y
	if up > (3.0 if far else 0.9) or up < (-4.0 if far else -2.6) or _car_water(p) - p.y > -0.2:
		return Vector3.INF
	if not far and not _car_ray(mid, p).is_empty():
		return Vector3.INF
	var e := p + o.normalized()
	if absf(_ground_y(e.x, e.z, p.y) - _ground_y(p.x, p.z, p.y)) > 1.2:
		return Vector3.INF   # край обрыва
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.75
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.12, 0))
	q.exclude = [player.get_rid()]
	return p if player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() else Vector3.INF

# у входа в пещеру: машина остаётся снаружи, в стороне от прохода
func _car_leave(front: Vector2i, dir: Vector2i) -> void:
	if not driving:
		return
	var p := _cc(front + dir * 2)
	_car_at = _car_on_ground(Vector3(p.x, 0, p.z), atan2(-float(dir.x), -float(dir.y)))
	_car_out_state()

# ───── ЗАСТРЯЛА, ПЕРЕВЕРНУЛАСЬ, УТОНУЛА ─────

# лежит на боку или на крыше, повисла брюхом на камне, встала на дыбы. Мотоцикл лежит, только когда упал (down):
# нос вверх у него — крутой подъём или езда на заднем колесе
func _car_flipped() -> bool:
	return is_instance_valid(car) and (((car.down or car.cnt == 4 and car.global_basis.y.y < 0.6) and car.linear_velocity.length() < 3.0) or _car_tip_t > 1.0)

# самой уже не уехать: перевернулась, упёрлась, повисла на краю
func _car_bad() -> bool:
	return is_instance_valid(car) and (_car_flipped() or _car_stuck > 1.5 or (car.linear_velocity.length() < 1.0 and (car.on_ground < car.cnt * 3 / 4 + car.cnt % 4 / 2 or car.cnt == 4 and car.global_basis.y.y < 0.7)))

func _car_prompt() -> Dictionary:
	return {"kind": "car_fix", "pos": player.global_position} if _car_bad() else {}

func _car_text(it: Dictionary) -> String:
	_car_pick(it)
	if _car_flipped():
		return "[E] Поднять мотоцикл и сесть" if car.cnt == 2 else "[E] Поставить машину на колёса и сесть"
	return "[E] Сесть на мотоцикл" if car.cnt == 2 else "[E] Сесть за руль"

# E рядом с машиной: всегда сажает за руль, а лежащую сначала ставит на колёса
func _car_use(it: Dictionary) -> void:
	_car_pick(it)
	if _car_flipped():
		_car_fix()
	_car_toggle()

# на сколько дальше обычного до неё можно дотянуться: она большая, а из лежащей порой вылезаешь за несколько метров
func _car_reach(it: Dictionary) -> float:
	var was := _veh_i
	_car_pick(it)
	var r := 4.0 if _car_flipped() else maxf(1.2, car.half.x + 0.3)
	_veh_pick(was)
	return r

func _car_fix() -> void:
	if not is_instance_valid(car):
		return
	# второй раз подряд — значит, на прошлом месте не вышло: берём дальше
	var again := _t - _car_fix_t < 20.0 and car.global_position.distance_to(_car_fix_at) < 12.0
	_car_fix_n = _car_fix_n + 1 if again else 0
	var least := 4.0 * float(_car_fix_n)
	if not _car_flipped():
		least = maxf(least, 3.0)   # на колёсах, но не едет: на том же месте толку нет
	var from := car.global_position
	var xf := _car_fix_spot(least)
	_car_fix_t = _t
	_car_fix_at = xf.origin
	car.place(xf)
	_car_stuck = 0.0
	_car_tip_t = 0.0
	_car_lie_t = 0.0
	_car_yaw = car.global_rotation.y
	_car_mouse = 10.0
	Audio.play("land", xf.origin)
	var far := from.distance_to(xf.origin)
	_say("%s на колёсах" % VEH_NAMES[_veh_i] if far < 8.0 else "%s на колёсах, %d м отсюда" % [VEH_NAMES[_veh_i], int(far)], 1.6)

# Куда поставить. По очереди: ровное место рядом → свой след (там она уже проехала) → место похуже, но подальше → дорога → старт.
# Каждое проверено: четыре колеса на земле, кузов ничего не задевает, вперёд есть куда ехать.
func _car_fix_spot(least: float) -> Transform3D:
	var c := _car_mid()
	var f := -car.global_basis.z
	if Vector2(f.x, f.z).length() < 0.4:
		f = car.global_basis.y   # стоит на носу или на корме
	var yaw := atan2(-f.x, -f.z)
	var got := _car_ring(c, yaw, least, least + 7.0, 1.0)
	if got.is_empty():
		for i in range(_car_trail.size() - 1, -1, -1):
			var o := _car_trail[i].origin
			if Vector2(o.x - c.x, o.z - c.z).length() >= maxf(least, 3.0):
				got = _car_try(o, _car_trail[i].basis.get_euler().y, 0.75)
				if not got.is_empty():
					break
	if got.is_empty():
		got = _car_ring(c, yaw, least, least + 40.0, 0.75)
	if got.is_empty():
		var pts: Array[Vector2] = []
		for ml: PackedVector2Array in mount_roads:
			for q: Vector2 in ml:
				pts.append(q)
		pts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(Vector2(c.x, c.z)) < b.distance_squared_to(Vector2(c.x, c.z)))
		for i in mini(pts.size(), 60):
			got = _car_try(Vector3(pts[i].x, 0, pts[i].y), yaw, 0.75) if pts[i].distance_to(Vector2(c.x, c.z)) >= least else []
			if not got.is_empty():
				break
	return got[0] if not got.is_empty() else _car_place_near(start_cell)

func _car_ring(c: Vector3, yaw: float, r0: float, r1: float, soft: float) -> Array:
	var r := r0
	while r < r1:
		var n := 1 if r < 0.1 else (12 if r < 12.0 else 20)
		for i in n:
			var a := yaw + TAU * float(i) / float(n)
			var got := _car_try(c + Vector3(sin(a), 0, cos(a)) * r, yaw, soft)
			if not got.is_empty() and ((car.cnt == 4 and not _car_def() is BigCarDef) or absf((got[0] as Transform3D).origin.y - c.y) < 1.8):   # мотоцикл сам встаёт на ходу: не закидывать его на скалу
				return got
		r += 1.0 if r < 12.0 else 2.0
	return []

# место в точке p, носом поближе к yaw; пусто — не встанет
func _car_try(p: Vector3, yaw: float, soft: float) -> Array:
	var cell := _cell_of(p)
	if not _inb(cell.x - 4, cell.y - 4) or not _inb(cell.x + 4, cell.y + 4):
		return []
	for t: float in [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0, 4.0]:
		var xf := _car_on_ground(p, yaw + t * PI * 0.25)
		if _car_fits(xf, soft):
			return [xf]
	return []

# soft 1 — ровно и просторно, меньше — годится место похуже
func _car_fits(xf: Transform3D, soft: float) -> bool:
	if xf.basis.y.y < 0.88 * lerpf(1.0, soft, 0.6):
		return false
	# земля под колёсами и под днищем — почти плоскость
	var big := maxf(1.0, car.half.x / 0.95)   # во сколько раз шире внедорожника
	for x: float in [-0.75 * big, 0.0, 0.75 * big]:
		for z: float in [-1.6, -0.8, 0.0, 0.8, 1.6]:
			var p := xf * Vector3(x, 0, z)
			var over := _ground_y(p.x, p.z, p.y) - p.y
			if over > 0.22 * big or (over < (-0.45 if big <= 1.0 else -0.3) and x != 0.0) or _car_water(p) > p.y + 0.3:
				return false
	# обочина не обрывается
	for q: Vector3 in [Vector3(-1.9 * big, 0, 0), Vector3(1.9 * big, 0, 0), Vector3(0, 0, -2.8), Vector3(0, 0, 2.8)]:
		var p := xf * q
		if _ground_y(p.x, p.z, p.y) < p.y - 1.4 / soft:
			return false
	# впереди шесть метров, по которым можно ехать
	var f := Vector3(-xf.basis.z.x, 0, -xf.basis.z.z).normalized()
	var h0 := _ground_y(xf.origin.x + f.x * 1.6, xf.origin.z + f.z * 1.6, xf.origin.y)
	for i in range(1, 7):
		var q := xf.origin + f * (1.6 + float(i) * 0.75)
		var h := _ground_y(q.x, q.z, xf.origin.y)
		if h - h0 > 0.45 or h0 - h > 0.75 or _car_water(Vector3(q.x, h, q.z)) > h + 0.4:
			return false
		h0 = h
	var sp := player.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(1.9 * big, 1.35, 3.8)
	var sh := PhysicsShapeQueryParameters3D.new()
	sh.shape = box
	sh.transform = xf * Transform3D(Basis(), Vector3(0, 1.2, 0))
	sh.exclude = [car.get_rid(), player.get_rid()] if driving else [car.get_rid()]
	if not sp.intersect_shape(sh, 1).is_empty():
		return false
	var a := xf * Vector3(0, 1.0, -1.7)
	return _car_ray(a, xf * Vector3(0, 1.2, -5.5)).is_empty()

# ───── ШАГ ФИЗИКИ ─────

# зовётся в начале каждого шага, и на паузе тоже: мир стоит — машина стоит
func _car_step(delta: float) -> void:
	_veh_each(_car_step1.bind(delta))

func _car_step1(delta: float) -> void:
	if not is_instance_valid(car):
		return
	var hold: bool = not _live() or not _car_mine() and car.global_position.distance_squared_to(player.global_position) > 14400.0
	if hold != _car_held:
		_car_held = hold
		if hold:
			_car_v = [car.linear_velocity, car.angular_velocity]
			car.freeze = true
		else:
			car.freeze = false
			car.linear_velocity = _car_v[0]
			car.angular_velocity = _car_v[1]
	if hold:
		return
	if _car_ghost_n > 0:
		_car_ghost_n -= 1
		if _car_ghost_n == 0:
			car.remove_collision_exception_with(player)
			player.remove_collision_exception_with(car)
	_car_at = car.global_transform
	if not _car_mine():
		_car_it["pos"] = _car_mid()
	_car_tip_t = _car_tip_t + delta if car.on_ground * 4 <= car.cnt and car.linear_velocity.length() < 0.8 else 0.0
	if car.global_position.y < _surf_raw(car.global_position.x, car.global_position.z) - 3.0:
		car.place(_car_good)   # провалилась сквозь землю
	# последнее хорошее место
	_car_good_t += delta
	if _car_good_t > 1.0 and car.on_ground == car.cnt and car.global_basis.y.y > 0.88 and car.wet <= 0.0 and absf(car.speed) > 1.0:
		_car_good_t = 0.0
		_car_good = car.global_transform.translated(Vector3(0, 0.1, 0))
		if _car_trail.is_empty() or _car_trail[-1].origin.distance_to(_car_good.origin) > 3.0:
			_car_trail.append(_car_good)
			if _car_trail.size() > 60:
				_car_trail.pop_front()

# вместо ходьбы (зовётся из _move_player)
func _car_drive(delta: float) -> void:
	var d := _car_def()
	var k := func(a: Key, b: Key) -> float:
		return float(Input.is_physical_key_pressed(a)) - float(Input.is_physical_key_pressed(b))
	car.gas = car_test[0] if not car_test.is_empty() else k.call(KEY_W, KEY_S)
	car.turn = car_test[1] if not car_test.is_empty() else k.call(KEY_D, KEY_A)
	car.hand = Input.is_physical_key_pressed(KEY_SPACE) if car_test.is_empty() else false
	if car is MotoBody and car_test.is_empty():
		(car as MotoBody).rear = Input.is_physical_key_pressed(KEY_DOWN)
	if timed.has("confuse"):
		car.turn = -car.turn
	jump_buf = 0.0
	vel_y = 0.0
	knock = Vector3.ZERO
	player.velocity = Vector3.ZERO
	was_floor = true
	falling = 0.0
	player.global_position = car.global_transform * car_look.eye() - Vector3(0, 0.7, 0)
	fall_peak = player.global_position.y
	# застряла: газ есть, хода нет
	if car.global_position.distance_to(_car_stuck_at) > 1.5:
		_car_stuck_at = car.global_position
		_car_stuck = 0.0
	elif absf(car.gas) > 0.5 and not car.empty:   # без бензина F не поможет
		_car_stuck += delta
	# мотоцикл упал или упёрся, а газ нажат — поднимает его сама и едет дальше, без F
	var lifts := d is BigCarDef and (d as BigCarDef).self_lift
	if car.cnt == 2 or lifts:
		_car_lie_t = _car_lie_t + delta if absf(car.gas) > 0.5 and _car_flipped() else 0.0
		if _car_lie_t > 0.7 or (_car_stuck > 2.5 and not lifts):
			_car_fix()
	# вода глубже брода: мотор глохнет, через пару секунд вытягивает на берег
	car.dead = car.wet > d.ford and car.sail != CarBody.BOAT   # с зонтиком-мотором плывёт (12f2_umbrella_ride.gd)
	if car.dead:
		if _car_sunk == 0.0:
			_say("Слишком глубоко", 1.5)
			Audio.play("splash", car.global_position)
		_car_sunk += delta
		if _car_sunk > 2.5:
			car.place(_car_good)
			_car_sunk = 0.0
			car.wet = 0.0
			_log("Мотоцикл вытянуло на берег" if car.cnt == 2 else "Машину вытянуло на берег", Color(0.7, 0.85, 1.0))
	else:
		_car_sunk = 0.0
	# удар
	var dv := car.hit_dv
	car.hit_dv = 0.0
	if dv > 2.5:
		shake = maxf(shake, clampf(dv / 14.0, 0.1, 0.8))
		Audio.play("land_hard" if dv > 5.0 else "land", car.global_position)
	if dv > d.crash_speed and d.crash_damage > 0.0:
		last_hit_by = "авария"
		_car_raw_hit = true
		_hurt_player((dv - d.crash_speed) * d.crash_damage * _power(), car.global_position, {}, false)
		_car_raw_hit = false
		if not _live():
			return
	_car_ram(d)

var car_test: Array = []         # [газ, руль] от проверочного скрипта вместо клавиш
var _car_raw_hit := false

# урон врагов по герою за рулём: часть берёт на себя кузов (зовётся из _hurt_player)
func _car_armor() -> float:
	return 1.0 if _car_raw_hit or not driving else 1.0 - _car_def().armor

func _car_ram(d: CarDef) -> void:
	var v := car.linear_velocity
	var sp := v.length()
	if d.ram_damage <= 0.0 or sp < d.ram_speed:
		return
	var inv_xf := car.global_transform.affine_inverse()
	for i in range(enemies.size() - 1, -1, -1):
		if i >= enemies.size():
			continue
		var e: Dictionary = enemies[i]
		var en: Node3D = e["node"]
		if not is_instance_valid(en) or not en.visible or float(e["hp"]) <= 0.0 or _t < float(e.get("ram_t", 0.0)):
			continue
		var q := inv_xf * en.global_position
		if absf(q.x) > maxf(1.25, car.half.x + 0.2) or absf(q.z) > maxf(2.3, car.half.y + 0.2) or q.y > 1.8 or q.y < -1.6:
			continue
		e["ram_t"] = _t + 0.7
		var dir := Vector3(v.x, 0, v.z).normalized()
		car.apply_central_impulse(-v.normalized() * d.mass * minf(1.2, sp * 0.08))
		shake = maxf(shake, 0.25)
		_hit_enemy(e, d.ram_damage * sp * _power(), dir, 3.0 + sp * 0.6, 0.4)
		if not _live():
			return

# ───── КАДР ─────

# за рулём оружие и щит со спины убраны — иначе торчат сквозь кузов
func _car_gear(model: Node) -> void:
	var sk: Skeleton3D = model.get("skel") if model != null else null
	if sk == null:
		return
	for n: String in ["WeaponBack", "WeaponHand", "ShieldBack", "ShieldHand"]:
		var b := sk.get_node_or_null(n) as Node3D
		if b != null:
			b.visible = not driving

func _car_seat_xf() -> Transform3D:
	# модель героя смотрит по +Z, машина — по −Z
	return car_look.global_transform * Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * _car_def().hero_scale), car_look.seat() - Vector3(0, 0.12 + _car_def().hero_down, 0))

func _car_frame(delta: float) -> void:
	_car_cam_k = move_toward(_car_cam_k, 1.0 if driving else 0.0, delta * 2.0)
	_veh_each(_car_frame1.bind(delta))
	if is_instance_valid(car) and car_look != null:
		_car_hud(_car_def())

func _car_frame1(delta: float) -> void:
	if not is_instance_valid(car) or car_look == null:
		return
	_car_hot(delta)
	var d := _car_def()
	# между шагами физики — плавно
	var xf := car.view()
	car_look.global_transform = xf
	var near := xf.origin.distance_squared_to(player.global_position) < 10000.0
	if near:
		car_look.pose(car)
	if _car_mine():
		player.global_position = xf * car_look.eye() - Vector3(0, 0.7, 0)
		var yaw := xf.basis.get_euler().y
		if bool(call("_orbit_on")) or _car_ro():
			player.rotation.y = yaw
		else:
			player.rotation.y += angle_difference(_car_yaw, yaw)   # от первого лица взгляд поворачивается вместе с машиной
		_car_yaw = yaw
		_car_camera(delta, yaw, d)
	_car_fx(delta, d, near)

func _car_ro() -> bool:
	return _ro_on()

func _car_camera(delta: float, yaw: float, d: CarDef) -> void:
	if not bool(call("_orbit_on")) or _car_ro() or scr != "play":
		return
	if absf(angle_difference(orb_yaw, _car_orb)) > 0.0005 or absf(orb_pitch - _car_orb_p) > 0.0005:
		_car_mouse = 0.0
	_car_mouse += delta
	if d.cam_follow > 0.0 and _car_mouse > d.cam_wait and absf(car.speed) > 1.0:
		var back := car.speed < -1.0 and car.gear < 0
		var k := 1.0 - exp(-delta * d.cam_follow * clampf(absf(car.speed) / 6.0, 0.15, 1.0))
		if not back:
			orb_yaw = lerp_angle(orb_yaw, yaw, k)
		# в гору камера наклоняется вместе с машиной
		var slope := asin(clampf(-car_look.global_basis.z.y, -1.0, 1.0))
		orb_pitch = lerpf(orb_pitch, deg_to_rad(d.cam_pitch) + slope * 0.5, k * 0.6)
	_car_orb = orb_yaw
	_car_orb_p = orb_pitch

func _car_set_lamps(on: bool) -> void:
	_car_lamps = on
	if car_look != null:
		car_look.set_lamps(on)

func _car_key(k: Key) -> void:
	if k == KEY_F and driving:
		# F работает всегда, а не только когда машина сама решила, что застряла
		if car.linear_velocity.length() > 6.0 and car.global_basis.y.y > 0.6:
			_say("Сначала притормози", 1.0)
		else:
			_car_fix()
	if k == KEY_L and driving:
		_car_lamps_own = true
		_car_set_lamps(not _car_lamps)

func _car_fx(delta: float, d: CarDef, near: bool) -> void:
	var on := _car_mine() and not _car_held
	if on and car_look != null:
		car_look.set_brake(car.gas * car.speed < -0.5 or car.hand, _car_lamps)
	# звук
	if on != _car_snd.playing:
		if on:
			_car_snd.play()
			_car_skid.play()
		else:
			_car_snd.stop()
			_car_skid.stop()
	var slip := 0.0
	for i in car.cnt:
		var w := car.wheels[i]
		var s := float(w["slip"]) if bool(w["on"]) else 0.0
		slip = maxf(slip, s)
		var p := _car_dust[i]
		var kind: String = w["kind"]
		var go := near and d.dust and not _car_held and bool(w["on"]) and car.wet <= 0.0 and kind != "rock" \
				and (s > 1.5 or (absf(car.speed) > 7.0 and i >= car.cnt / 2 and kind != "grass"))
		p.emitting = go
		if go:
			p.global_position = (w["at"] as Vector3) + Vector3(0, 0.1, 0)
			var col := Color(0.62, 0.54, 0.42)
			if kind == "snow":
				col = Color(0.95, 0.97, 1.0)
			elif kind == "sand":
				col = _wdef().sand_color
			elif kind == "grass":
				col = Color(0.42, 0.40, 0.28)
			p.color = col
	if on:
		var k := clampf(car.rpm / 3000.0, 0.22, 2.4)
		_car_snd.pitch_scale = k
		_car_snd.volume_db = d.volume + lerpf(-5.0, 1.0, absf(car.gas)) - (60.0 if car.dead or car.empty else 0.0)
		_car_skid.volume_db = lerpf(-60.0, d.volume - 4.0, clampf(slip / 6.0 + absf(car.speed) * 0.008, 0.0, 1.0) ** 0.3) if car.on_ground > 0 else -60.0
		_car_skid.pitch_scale = clampf(0.6 + slip * 0.05, 0.6, 1.4)

func _car_hud(d: CarDef) -> void:
	if _car_lbl == null:
		_car_lbl = Label.new()
		_car_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_car_lbl.offset_top = -64
		_car_lbl.offset_bottom = -34
		_car_lbl.offset_left = -150
		_car_lbl.offset_right = 150
		_car_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_car_lbl.add_theme_font_size_override("font_size", 24)
		_car_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		_car_lbl.add_theme_constant_override("outline_size", 5)
		_car_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_layer.add_child(_car_lbl)
	_car_lbl.visible = driving and d.show_speed and scr == "play" and not big_map
	if _car_lbl.visible:
		# над слотами вещей и умений
		var up := 96.0
		if not hot_slots.is_empty() and (hot_slots[0]["p"] as Control).visible:
			up = maxf(up, _car_lbl.get_viewport_rect().size.y - (hot_slots[0]["p"] as Control).get_global_rect().position.y + 34.0)
		_car_lbl.offset_top = -up - 30.0
		_car_lbl.offset_bottom = -up
		var g := "R" if car.gear < 0 else ("L" if car.gear == 0 and d.gears.size() > 1 else str(car.gear))
		_car_lbl.text = "%d км/ч   %s" % [int(round(absf(car.speed) * 3.6)), g]

# car.tres или галочку вида поменяли при запущенной игре
func _car_hot(delta: float) -> void:
	_car_hot_t += delta
	if _car_hot_t < 1.0:
		return
	_car_hot_t = 0.0
	if car_look.real != _car_real():
		_car_dress()
	var file := _veh_file(_veh_i)
	if _car_src != file:   # выбрали другую машину
		_car_d = null
		_car_md = ""
		_car_new_def(_car_def())
		if car.global_basis.y.y > 0.5:
			car.place(car.global_transform.translated(Vector3(0, 0.35, 0)))
		return
	if not OS.has_feature("editor") or not FileAccess.file_exists(file):
		return
	var md := FileAccess.get_md5(file)
	if _car_md == "":
		_car_md = md
	elif md != _car_md:
		_car_md = md
		var nd := Game.reread(file) as CarDef
		if nd != null:
			_car_new_def(nd)
			_log("%s: новые настройки" % VEH_NAMES[_veh_i], Color(0.7, 0.9, 1.0))

func _car_new_def(nd: CarDef) -> void:
	_car_d = nd
	car.setup(nd)
	if _car_snd != null and is_instance_valid(_car_snd):
		_car_snd.stop()
		_car_snd.stream = nd.engine_sound if nd.engine_sound != null else _car_engine_wav(car.cnt)
	_car_dress()

# ───── ЗВУК, СОБРАННЫЙ КОДОМ ─────

func _car_wav(data: PackedFloat32Array) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(data.size() * 2)
	for i in data.size():
		b.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data = b
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = data.size()
	return w

# четырёхцилиндровый мотор на 3000 об/мин: 100 вспышек в секунду, цилиндры чуть разные
func _car_engine_wav(wheels := 4) -> AudioStreamWAV:
	var n := 22050 / 25 * 8    # восемь полных циклов — петля без щелчка
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var amp := [1.0, 0.82, 0.94, 0.76]
	if wheels == 2:
		amp = [1.0, 0.12, 0.9, 0.1]   # мотоцикл: два цилиндра, тарахтит
	var fire := 22050.0 / 100.0
	var lp := 0.0
	for pass_i in 2:   # второй проход — чтобы фильтр сошёлся на стыке
		for i in n:
			var ph := float(i) / fire
			var c := int(ph) % 4
			var t := (ph - floorf(ph))
			var x: float = amp[c] * exp(-t * 5.0) * sin(TAU * (t * 1.6 + 0.02)) + 0.25 * sin(TAU * ph * 0.5) + 0.12 * sin(TAU * ph * 2.0)
			x += (rng.randf() - 0.5) * 0.18 * exp(-t * 3.0)
			lp += (x - lp) * 0.28
			out[i] = lp * 0.75
	return _car_wav(out)

func _car_noise_wav() -> AudioStreamWAV:
	var n := 22050
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var lp := 0.0
	for i in n:
		lp += (rng.randf() * 2.0 - 1.0 - lp) * 0.22
		out[i] = lp * 0.9
	for i in 1000:   # стык без щелчка
		var k := float(i) / 1000.0
		out[n - 1000 + i] = lerpf(out[n - 1000 + i], out[i] if i < 1 else out[0], k)
	return _car_wav(out)
