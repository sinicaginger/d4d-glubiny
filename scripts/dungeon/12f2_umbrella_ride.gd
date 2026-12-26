extends "res://scripts/dungeon/12f_car.gd"
# ЗОНТИК НА ТРАНСПОРТЕ: сорвалась с обрыва — зонтик раскрывается над машиной или мотоциклом, и они плавно спускаются;
# заехала в воду — он крутится за кормой, как мотор у лодки. Настройки — config/umbrella_ride.tres (UmbrellaRideDef).
# Здесь решается, что сейчас: езда, полёт или лодка, и рисуется зонтик. Само движение — car_body.gd (_sail_vel) и moto_body.gd.

const UMB_RIDE_FILE := "res://config/umbrella_ride.tres"
const UMB_BOW := 1.15         # дальше вперёд не наклоняется, рад
const UMB_SHADE := 3          # едет по жаре: зонтик над головой просто от солнца

var _ur_d: UmbrellaRideDef
var _ur_md := ""
var _ur_hot := 0.0
var _ur_bank_t := 0.0         # сколько секунд ещё выбирается на берег
var _ur_touch := 0.0          # сколько секунд под зонтиком касается склона
var _ur_flat := 1.0           # насколько ровно внизу: 1 — ровно, 0 — отвесно
var _ur_stuck := 0.0          # сколько секунд упирается в берег с газом
var _ur_node: UmbrellaLook
var _ur_mode := 0             # как зонтик нарисован сейчас
var _ur_k := 0.0              # насколько раскрыт
var _ur_spin := 0.0
var _ur_rps := 0.0
var _ur_drops: CPUParticles3D
var _ur_bow := 0.0            # наклонён вперёд, рад: сзади мешают друзья
var _ur_bow_v := 0.0

func _umb_ride() -> UmbrellaRideDef:
	if _ur_d == null:
		_ur_d = load(UMB_RIDE_FILE) as UmbrellaRideDef if ResourceLoader.exists(UMB_RIDE_FILE) else UmbrellaRideDef.new()
	return _ur_d

func _umb_ride_have() -> bool:
	if not CFG.umbrella:
		return false
	var is_umb := func(it: Dictionary) -> bool: return String(it.get("slot", "")) == "umbrella"
	if not _umb_ride().only_in_hand:
		return inv.any(is_umb)
	return hot_sel < inv.size() and is_umb.call(inv[hot_sel])

# ───── ЧТО СЕЙЧАС: ЕЗДА, ПОЛЁТ ИЛИ ЛОДКА ─────

func _car_drive(delta: float) -> void:
	if is_instance_valid(car):
		_ur_tick(delta)
		if car.sail == CarBody.BOAT:
			car.empty = false     # мотор — сам зонтик, бензин ему не нужен
			_car_stuck = 0.0      # у берега свои правила, см. _ur_ashore
			_car_lie_t = 0.0
	var sank := _car_sunk
	super(delta)
	if sank == 0.0 and _car_sunk > 0.0 and CFG.umbrella and _umb_ride().boat and inv.any(func(it: Dictionary) -> bool: return String(it.get("slot", "")) == "umbrella"):
		_log("С зонтиком в руке можно плыть", Color(0.7, 0.85, 1.0))

func _ur_tick(delta: float) -> void:
	var d := _umb_ride()
	var p := car.global_position
	var was := car.sail
	var now := 0
	var have := _umb_ride_have()
	var lvl := _car_water(p)
	car.sail_def = d
	car.sail_high = p.y - maxf(_ur_ground(p), lvl)
	_ur_bank_t = maxf(0.0, _ur_bank_t - delta)
	if have and d.boat:
		var deep := lvl - _surf_raw(p.x, p.z)
		if deep > d.boat_deep * (0.6 if was == CarBody.BOAT else 0.95) and p.y < lvl - d.boat_deep + 0.35:
			now = CarBody.BOAT
			car.float_y = lvl - d.boat_deep + sin(_t * 1.7) * d.boat_wave
		elif was == CarBody.BOAT and _ur_bank_t > 0.0 and car.on_ground < car.cnt:
			now = CarBody.BOAT   # корма ещё над водой: дотолкать до берега
	if now == 0 and have and d.glide:
		if was == CarBody.GLIDE:
			# задела колёсами отвесный склон — летит дальше; засиделась на нём — всё-таки приземлилась
			var touch := car.on_ground > 0 or car.sail_high < 0.25 or car.linear_velocity.length() < 0.6   # легла и не движется
			_ur_touch = _ur_touch + delta if touch else 0.0
			var flat := car.global_basis.y.y > 0.7 and _ur_flat > 0.7
			var landed := touch and flat and (car.on_ground == car.cnt or car.sail_high < 1.5) or _ur_touch > 1.0
			now = 0 if landed else CarBody.GLIDE
		elif (car.on_ground == 0 or car.global_basis.y.y < 0.5) and car.linear_velocity.y < -1.5 and car.sail_high > d.glide_from:
			_ur_touch = 0.0
			now = CarBody.GLIDE
	if now == CarBody.BOAT:
		_car_tip_t = 0.0
		_ur_ashore(d, lvl, delta)
	else:
		_ur_stuck = 0.0
	if now == was:
		return
	car.sail = now
	car.steady = 1.5 if now == 0 else 0.0
	if now == CarBody.GLIDE:
		car.down = false
		Audio.play("flap", p)
	elif now == CarBody.BOAT:
		car.down = false
		_car_sunk = 0.0
		Audio.play("splash", p)

# что под машиной: земля, мост, хайвей, крыша
func _ur_ground(p: Vector3) -> float:
	var hit := _car_ray(p + Vector3(0, 0.6, 0), p - Vector3(0, 80.0, 0))
	_ur_flat = (hit["normal"] as Vector3).y if not hit.is_empty() else 1.0
	return (hit["position"] as Vector3).y if not hit.is_empty() else _surf_raw(p.x, p.z)

# берег перед носом выше воды — приподнимает и выталкивает на него
func _ur_ashore(d: UmbrellaRideDef, lvl: float, delta: float) -> void:
	var p := car.global_position
	if car.gas < 0.3:
		_ur_stuck = 0.0
		return
	var f := _ur_front()
	if lvl > -INF and d.boat_bank > 0.0:
		var top := -INF
		for s: float in [1.2, 2.0, 2.8, 3.6]:
			var q := p + f * (car.base * 0.5 + s - 0.8)
			if _inb(_cell_of(q).x, _cell_of(q).y):
				top = maxf(top, _surf_raw(q.x, q.z))
		if top > car.float_y + 0.1 and top - lvl <= d.boat_bank:
			car.float_y = top + 0.12
			_ur_bank_t = 1.2
	# всё равно не выходит (камень, забор) — ставим на берег прямо перед носом
	if absf(car.speed) > 0.8:
		_ur_stuck = 0.0
		return
	_ur_stuck += delta
	if _ur_stuck > 1.8:
		_ur_stuck = 0.0
		var xf := _ur_land_spot(true)
		if not xf.is_empty():
			_ur_put(xf[0])

func _ur_front() -> Vector3:
	var f := -car.global_basis.z
	return Vector3(f.x, 0, f.z).normalized()

# ближайшее место на берегу, где машина встанет; ahead — только перед носом
func _ur_land_spot(ahead: bool) -> Array:
	var p := car.global_position
	var f := _ur_front()
	var yaw := atan2(-f.x, -f.z)
	var r := 2.0
	while r <= 11.0:
		for i in (5 if ahead else 16):
			var a := float((i + 1) / 2) * (1.0 if i % 2 == 0 else -1.0) * (0.3 if ahead else TAU / 16.0)
			var q := p + f.rotated(Vector3.UP, a) * r
			if _surf_raw(q.x, q.z) - p.y > maxf(1.0, _umb_ride().boat_bank + 1.0):
				continue
			var got := _car_try(q, yaw, 0.75)
			if not got.is_empty():
				return got
		r += 1.0
	return []

func _ur_put(xf: Transform3D) -> void:
	car.sail = 0
	car.place(xf)
	_car_yaw = car.global_rotation.y
	Audio.play("land", xf.origin)

# E на воде: до берега рукой подать — выходит на берег вместе с машиной
func _car_toggle() -> void:
	if driving and is_instance_valid(car) and car.sail != 0:
		if car.sail == CarBody.GLIDE:
			_say("Сначала приземлись", 1.0)
			return
		if car.linear_velocity.length() > 6.0:
			_say("Сначала притормози", 1.0)
			return
		var xf := _ur_land_spot(false)
		if xf.is_empty():
			_say("Подплыви к берегу", 1.2)
			return
		_ur_put(xf[0])
	super()

# на воде и в воздухе колёса земли не касаются, но это не «перевернулась»
func _car_flipped() -> bool:
	return super() and car.sail == 0

func _car_bad() -> bool:
	return super() and car.sail == 0

func _car_step1(delta: float) -> void:
	super(delta)
	if is_instance_valid(car) and car.sail != 0 and not _car_mine():
		# за рулём больше никого (смерть, другой мир): посреди озера не бросаем
		if car.sail == CarBody.BOAT:
			car.place(_car_good)
		car.sail = 0

# ───── КАК ВЫГЛЯДИТ ─────

func _car_frame(delta: float) -> void:
	super(delta)
	_ur_hot_tick(delta)
	_ur_draw(delta)

# зонтик на транспорте рисуется здесь, а не в руке у пешего героя (dungeon.gd _tp_umbrella)
func _umb_riding() -> bool:
	return driving and is_instance_valid(car) and car_look != null

func _ur_want() -> int:
	if not _umb_riding() or scr != "play":
		return 0
	if car.sail != 0:
		return car.sail
	return UMB_SHADE if _parasol_on() else 0

func _ur_draw(delta: float) -> void:
	var want := _ur_want()
	# сменилось дело — сначала сложиться, потом раскрыться на новом месте
	_ur_k = move_toward(_ur_k, 1.0 if want == _ur_mode and want != 0 else 0.0, delta / (0.25 if want == _ur_mode else 0.12))
	if _ur_k <= 0.0:
		_ur_mode = want
	if not is_instance_valid(_ur_node):
		_ur_node = null
	if _ur_mode == 0 or not _umb_riding():
		_ur_k = 0.0
		if _ur_node != null:
			_ur_node.visible = false
		if _ur_drops != null and is_instance_valid(_ur_drops):
			_ur_drops.emitting = false
		return
	var d := _umb_ride()
	var boat := _ur_mode == CarBody.BOAT
	if _ur_node == null:
		_ur_node = UmbrellaLook.new()
		_ur_node.name = "UmbrellaRide"
		_ur_node.top_level = true
		world_root.add_child(_ur_node)
	var size := d.boat_size if boat else (d.glide_size if _ur_mode == CarBody.GLIDE else 1.0)
	var r := CFG.umbrella_radius * size * (0.75 if boat else 1.0)
	# у большого купола и кубик крупнее: столько же кубиков, что и в руке
	var key := str([boat, r, CFG.umbrella_cube, CFG.umbrella_color, CFG.umbrella_glow_color, CFG.umbrella_glow, car.cnt, _ur_mode])
	if String(_ur_node.get_meta("key", "")) != key:
		_ur_node.set_meta("key", key)
		_ur_node.build(r, CFG.umbrella_cube * maxf(1.0, r / 1.05), 0.75 if boat else (1.35 if _ur_mode == CarBody.GLIDE else 1.1),
				CFG.umbrella_color, CFG.umbrella_glow_color, CFG.umbrella_glow)
	_ur_node.visible = true
	var xf := car_look.global_transform
	if boat:
		_ur_rps = lerpf(_ur_rps, d.boat_spin * (0.12 + 0.88 * absf(car.gas)) * (-1.0 if car.gas < 0.0 else 1.0), 1.0 - exp(-delta * 4.0))
		_ur_spin = wrapf(_ur_spin + _ur_rps * TAU * delta, -PI, PI)
		var stern := car_look.stern()
		# ось — назад и вниз, в воду; руль поворачивает и мотор
		var b := Basis(Vector3.UP, -car.turn * 0.35) * Basis(Vector3.RIGHT, PI * 0.5 + 0.42) * Basis(Vector3.UP, _ur_spin)
		_ur_node.global_transform = xf * Transform3D(b, stern)
		_ur_node.pose(_ur_k)
	else:
		_ur_spin = 0.0
		var sway := Vector3(-0.05 + sin(_t * 1.3) * 0.03, 0, sin(_t * 1.9) * 0.04)
		var tilt := _ur_tilt(_ur_grip(), r, 1.35 if _ur_mode == CarBody.GLIDE else 1.1, 0.6 if _ur_mode == CarBody.GLIDE else UMB_BOW, delta)
		_ur_node.global_transform = Transform3D(xf.basis * Basis(Vector3.RIGHT, -tilt) * Basis.from_euler(sway), xf * _ur_grip())
		_ur_node.pose(_ur_k)
	_ur_spray(boat and d.boat_spray and absf(car.gas) > 0.05 and _car_water(car.global_position) > -INF)

# кто может задеть купол: шары [середина, радиус] в осях того, на чём едем → 12n2b_friends_ride.gd
func _ur_near() -> Array:
	return []

# На сколько зонтик отклонён вперёд, чтобы купол не проходил сквозь друзей за спиной. Подаётся мягко, с отдачей, как от толчка.
# grip — ладонь, r — радиус купола, h — от ладони до его края, всё в осях того, на чём едем
func _ur_tilt(grip: Vector3, r: float, h: float, most: float, delta: float) -> float:
	var want := 0.0
	var near := _ur_near()
	if not near.is_empty():
		while want < most and _ur_hits(near, grip, r, h, want):
			want += 0.05
	delta = minf(delta, 0.05)
	_ur_bow_v += ((want - _ur_bow) * 90.0 - _ur_bow_v * 11.0) * delta
	_ur_bow = clampf(_ur_bow + _ur_bow_v * delta, -0.1, most + 0.15)
	return _ur_bow

func _ur_hits(near: Array, grip: Vector3, r: float, h: float, a: float) -> bool:
	var up := Vector3(0, cos(a), -sin(a))
	var c := grip + up * (h + r * 0.17)
	for q: Array in near:
		var d: Vector3 = q[0] - c
		var along := d.dot(up)
		var side := (d - up * along).length()
		if Vector2(maxf(0.0, side - r), maxf(0.0, absf(along) - r * 0.17)).length() < float(q[1]):
			return true
	return false

# за что держится зонтик: поднятая рука водителя, а у закрытой машины — крыша
func _ur_grip() -> Vector3:
	if not _ur_in_hand():
		return Vector3(0, 1.82, 0.45)
	return car_look.seat() + Vector3(0.24, 0.78, -0.16)

func _ur_in_hand() -> bool:
	return car.cnt == 2 or not (_car_def().roof or _car_def().own_body != null)

# куда тянется правая рука героя; INF — обе на руле
func _umb_hand_at() -> Vector3:
	if _ur_node == null or not is_instance_valid(_ur_node) or _ur_k <= 0.0 or _ur_mode == CarBody.BOAT or _ur_mode == 0 or not _ur_in_hand():
		return Vector3.INF
	return car_look.global_transform * _ur_grip()

func _ur_spray(on: bool) -> void:
	if _ur_drops == null or not is_instance_valid(_ur_drops):
		if not on:
			return
		var p := CPUParticles3D.new()
		p.amount = 60
		p.lifetime = 0.8
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.35
		p.spread = 28.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 4.5
		p.gravity = Vector3(0, -9.0, 0)
		p.scale_amount_min = 0.4
		p.scale_amount_max = 1.1
		var bx := BoxMesh.new()
		bx.size = Vector3.ONE * 0.075
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.86, 0.95, 1.0, 0.8)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.3
		bx.material = m
		p.mesh = bx
		p.top_level = true
		world_root.add_child(p)
		_ur_drops = p
	_ur_drops.emitting = on
	if on:
		var xf := car_look.global_transform
		var at := xf * Vector3(0, 0, car_look.stern().z + 0.75)
		at.y = _car_water(car.global_position) + 0.05
		_ur_drops.global_position = at
		var back := xf.basis.z * (1.0 if car.gas > 0.0 else -1.0)
		_ur_drops.direction = Vector3(back.x, 0.9, back.z).normalized()

func _ur_hot_tick(delta: float) -> void:
	_ur_hot += delta
	if _ur_hot < 1.0:
		return
	_ur_hot = 0.0
	if not OS.has_feature("editor") or not FileAccess.file_exists(UMB_RIDE_FILE):
		return
	var md := FileAccess.get_md5(UMB_RIDE_FILE)
	if _ur_md != "" and md != _ur_md:
		var nd := Game.reread(UMB_RIDE_FILE) as UmbrellaRideDef
		if nd != null:
			_ur_d = nd
	_ur_md = md
