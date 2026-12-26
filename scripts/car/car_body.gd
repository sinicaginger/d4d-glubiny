class_name CarBody
extends RigidBody3D
## ФИЗИКА ВНЕДОРОЖНИКА (езда мотоцикла — в moto_body.gd, отсюда он берёт общее: размеры, корпус, перенос).
## Ничего не знает об игре: ей дают газ, руль и ручник, она едет по любым столкновениям.
## Начало координат — на земле под серединой машины, нос смотрит по −Z. Все числа — в CarDef (config/car.tres).
##
## Колесо — обод, который ощупывает землю семью лучами снизу-спереди-сзади, поэтому катится через камни, а не втыкается в них.
## Шина — пружинка между ободом и землёй: пока её сила меньше «сцепление × нагрузка», колесо держит (и на склоне стоит
## намертво), больше — срывается и скользит. Продольная и боковая силы делят одно сцепление: буксуешь — хуже рулишь.

const WHEELBASE := 2.25
const TRACK := 1.42
const MOTO_BASE := 1.42
const RIM: Array[float] = [0.0, -0.35, 0.35, -0.7, 0.7, -1.05, 1.05]   # углы лучей по ободу от «прямо вниз», рад
const WHEEL_INERTIA := 1.6
const WALL := 0.5        # большая машина держится за склон не круче 60°: дальше стена
const RAY_UP := 0.45    # лучи начинаются настолько выше верхней точки хода

var def: CarDef
var gas := 0.0          # −1…1: вперёд / назад (против движения — тормоз)
var turn := 0.0         # −1…1: влево / вправо
var hand := false       # ручник
var parked := true      # за рулём никого: стоит на тормозе
var dead := false       # мотор заглох (глубокая вода)
var empty := false      # бензин кончился
var cnt := 4            # колёс: 4 — машина, 2 — мотоцикл (переднее, заднее)
var base := WHEELBASE
var track := TRACK
var _size := 1.0        # во сколько раз мотоцикл больше обычного
var down := false       # мотоцикл упал: сам больше не держится, пока его не поднимут
var surface_at := Callable()   # (точка, нормаль) → [сцепление ×, качение ×, вид: "grass" "road" "rock" "sand" "snow"]
var water_at := Callable()     # (точка) → высота воды или −INF

var wheels: Array[Dictionary] = []   # {x, z, front, hub, s, w, ang, steer, on, n, load, dx, dy, slip, at, kind}
var steer := 0.0
var gear := 1           # номер в gears; −1 — задний ход
var rpm := 850.0
var speed := 0.0        # вперёд, м/с
var on_ground := 0      # сколько колёс на земле
var hit_dv := 0.0       # самый сильный удар корпусом с прошлого чтения, м/с
var wet := 0.0          # насколько колёса под водой, м
var _shift_t := 0.0
var _v_prev := Vector3.ZERO
var _f_prev := Vector3.ZERO
var _seen_a := Transform3D()   # два последних положения: кадр рисуется между ними
var _seen_b := Transform3D()
var _mu_now := 1.0       # сцепление поверхности под колёсами
var _skip: Array[RID] = []   # чего не щупают лучи колёс
var _put: Array = []    # куда перенести в ближайшем шаге: [Transform3D]
var _fresh := 3         # первые кадры после переноса удары не считать

const GLIDE := 1          # спускается под зонтиком
const BOAT := 2           # плывёт, зонтик — мотор
var sail := 0             # 0 — обычная езда; решает 12f2_umbrella_ride.gd
var sail_def: UmbrellaRideDef
var sail_high := 0.0      # высота над землёй или водой, м
var steady := 0.0         # ещё столько секунд после посадки зонтик не даёт опрокинуться
var float_y := 0.0        # на какой высоте держится на воде

var half := Vector2(0.95, 1.95)   # половина ширины и длины вместе с колёсами
var _big: BigCarDef      # машина с большими колёсами: держится склона
var _form := ""          # по каким размерам собран корпус
var _tilt_to := Vector3.UP # наклон земли под колёсами, сглаженный

var boost := 1.0         # подарок механиков (12e3_tower_path.gd): во сколько раз быстрее обычного

var _hop := 0.0          # подпрыгнуть на столько метров в следующем шаге физики
var aloft := 0.0         # сколько секунд ещё считается прыжком: колёса не тянутся к земле

## подбросить на high метров (лунные рессоры, прыгучий гриб — 12s2_wonder_powers.gd)
func hop(high: float) -> void:
	_hop = high

# скорость вверх для прыжка. Разгон в гору добавляет, но не больше чем в полтора раза: иначе с холма улетает за деревья
func hop_v(vy: float, g: float) -> float:
	var v := sqrt(2.0 * g * _hop)
	return minf(sqrt(v * v + maxf(vy, 0.0) * maxf(vy, 0.0)), v * 1.25)

func setup(d: CarDef) -> void:
	var moto := d is MotoDef
	var sz := (d as MotoDef).size if moto else 1.0
	if sz != 1.0:
		# большой мотоцикл едет так же, как обычный: тяга и тормоз у земли те же, хотя колёса больше
		d = d.duplicate() as CarDef
		d.wheel_radius *= sz
		d.travel *= sz
		d.mass_height *= sz
		d.gear_final *= sz
		d.brake *= sz
		d.hand_brake *= sz
	def = d
	_big = d as BigCarDef
	var form := str([d.wheel_radius, _big.lift, _big.track_width, _big.wheel_base]) if _big != null else ""
	var grown := not wheels.is_empty() and form != _form
	_form = form
	if not moto:
		base = _big.wheel_base if _big != null else WHEELBASE
		track = _big.track_width if _big != null else TRACK
		half = Vector2((track + d.wheel_width) * 0.5, base * 0.5 + d.wheel_radius) if _big != null else Vector2(0.95, 1.95)
	else:
		half = Vector2(0.45, 1.15)
	if wheels.is_empty():
		cnt = 2 if moto else 4
		_size = sz
		if moto:
			track = 0.0
		for i in cnt:
			var side := (-1.0 if i % 2 == 0 else 1.0) if not moto else 0.0
			var front := i < cnt / 2
			wheels.append({"x": side, "z": -1.0 if front else 1.0, "front": front, "s": 0.0, "w": 0.0,
				"ang": 0.0, "steer": 0.0, "on": false, "n": Vector3.UP, "load": 0.0, "dx": 0.0, "dy": 0.0, "slip": 0.0,
				"at": Vector3.ZERO, "kind": "grass"})
		_shapes()
	elif sz != _size or grown:
		for ch in get_children():
			if ch is CollisionShape3D:
				remove_child(ch)
				ch.queue_free()
		_size = sz
		_shapes()
		if is_inside_tree():
			place(global_transform.translated(Vector3(0, 0.25 * sz, 0)))   # вырос — приподнять, чтобы не застрял в земле
	if moto:
		base = MOTO_BASE * sz
	mass = d.mass
	gravity_scale = d.gravity
	collision_mask |= 64   # сетчатые заборы захваченных мест
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, d.mass_height - 0.4 * d.stable, 0.0)
	var size := Vector3(0.6, 1.1, 2.1) * sz if moto else Vector3(1.6, 1.0, 3.3)
	inertia = Vector3(size.z * size.z + size.y * size.y, size.z * size.z + size.x * size.x, (size.x * size.x + size.y * size.y) * 1.25) * d.mass / 12.0
	continuous_cd = true
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.05
	if physics_material_override == null:
		physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.05
	physics_material_override.bounce = 0.05

## тело, сквозь которое машина проезжает: и кузовом, и колёсами
func see_through(b: PhysicsBody3D) -> void:
	_skip = [get_rid()]
	if is_instance_valid(b):
		add_collision_exception_with(b)
		_skip.append(b.get_rid())

func _shapes() -> void:
	if cnt == 2:
		var pts := PackedVector3Array()
		for x: float in [-0.16, 0.16]:
			for q: Vector2 in [Vector2(-0.92, 0.45), Vector2(-0.88, 0.60), Vector2(-0.45, 1.05), Vector2(-0.25, 0.32), Vector2(0.25, 0.32), Vector2(0.92, 0.45), Vector2(0.85, 0.92)]:
				pts.append(Vector3(x, q.y, q.x) * _size)
		_shape(pts)
		return
	if _big != null:
		_big_shapes()
		return
	# низ со срезанными носом и кормой (чтобы не цеплял подъём) и кабина
	var lo := PackedVector3Array()
	for x: float in [-0.76, 0.76]:
		for q: Vector2 in [Vector2(-1.72, 0.62), Vector2(-1.72, 1.12), Vector2(-1.05, 0.40), Vector2(1.05, 0.40), Vector2(1.68, 0.62), Vector2(1.68, 1.12)]:
			lo.append(Vector3(x, q.y, q.x))
	var hi := PackedVector3Array()
	for x: float in [-0.68, 0.68]:
		for q: Vector2 in [Vector2(-0.72, 1.1), Vector2(-0.40, 1.80), Vector2(1.55, 1.80), Vector2(1.66, 1.1)]:
			hi.append(Vector3(x, q.y, q.x))
	_shape(lo)
	_shape(hi)

# Большие колёса торчат за кузов со всех сторон, поэтому корпус начинается выше их осей: в подъём упираются они, а не он.
func _big_shapes() -> void:
	var h := def.wheel_radius + _big.lift
	var zz := base * 0.5
	# пояс вокруг колёс: спереди и сзади клином, чтобы ствол или камень соскользнул вбок, а не застрял между носом и колесом
	var belt := PackedVector3Array()
	for q: Vector3 in [Vector3(0.42, 0.12, zz + 0.62), Vector3(half.x - 0.05, 0.12, zz + 0.05), Vector3(0.42, -0.02, zz - 0.2)]:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				belt.append(Vector3(q.x * sx, h + q.y, q.z * sz))
				belt.append(Vector3(q.x * sx, h + 0.45, q.z * sz))
	_shape(belt)
	# [полуширина, [(z, y)…]]: нос, кабина с дугой, кузов
	for q: Array in [
			[0.40, [Vector2(-zz - 0.5, h + 0.2), Vector2(-zz - 0.45, h + 0.72), Vector2(-0.4, h - 0.1), Vector2(0.6, h - 0.1), Vector2(-0.4, h + 0.8)]],
			[0.72, [Vector2(-0.55, h), Vector2(-0.55, h + 0.8), Vector2(0.3, h + 1.5), Vector2(0.55, h + 1.5), Vector2(0.6, h)]],
			[0.84, [Vector2(0.55, h + 0.3), Vector2(0.55, h + 0.92), Vector2(zz + 0.7, h + 0.4), Vector2(zz + 0.7, h + 0.92)]]]:
		var pts := PackedVector3Array()
		for x: float in [-float(q[0]), float(q[0])]:
			for v: Vector2 in q[1]:
				pts.append(Vector3(x, v.y, v.x))
		_shape(pts)

func _shape(pts: PackedVector3Array) -> void:
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = sh
	add_child(cs)

func _physics_process(_dt: float) -> void:
	_seen_a = _seen_b
	_seen_b = global_transform

## где рисовать машину в этом кадре
func view() -> Transform3D:
	return _seen_a.interpolate_with(_seen_b, clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0))

## Поставить в точку без скорости. Клавиша приходит между шагами физики, и Jolt тут же возвращает узел туда, где тело
## было, — поэтому перенос повторяется внутри шага, в _integrate_forces.
func place(xf: Transform3D) -> void:
	_put = [xf]
	global_transform = xf
	_seen_a = xf
	_seen_b = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	for w: Dictionary in wheels:
		w["w"] = 0.0
		w["dx"] = 0.0
		w["dy"] = 0.0
	gear = 1
	steer = 0.0
	down = false
	_fresh = 6
	hit_dv = 0.0

## середина колеса i в координатах машины
func hub(i: int) -> Vector3:
	var w := wheels[i]
	return Vector3(float(w["x"]) * track * 0.5, def.wheel_radius + float(w["s"]), float(w["z"]) * base * 0.5)

func _curve(r: float) -> float:
	# тяга мотора по оборотам: полка в середине, спад к отсечке
	var k := r / def.rpm_max
	if k >= 1.0:
		return 0.0
	return clampf(0.62 + 1.5 * k - 1.45 * k * k, 0.0, 1.0) * clampf((1.0 - k) / 0.06, 0.0, 1.0)

func _gear_pick(uphill: float, vabs: float) -> void:
	var gs := def.gears
	var n := gs.size()
	if gas < -0.01 and speed < 0.6 or (gear < 0 and speed < 0.3 and gas <= 0.01):
		gear = -1
		return
	if gear < 0:
		gear = 0
	# ползучая передача — только на подъёме или когда мотор не вытягивает
	var first := 0 if n < 2 or uphill > 0.16 else 1
	gear = clampi(gear, first if vabs < 2.0 else 0, n - 1)
	if gear > first and vabs < 1.5:
		gear = first
	var load_k := absf(gas)
	var up := lerpf(0.45, 0.88, load_k) * def.rpm_max
	var wr := vabs / def.wheel_radius * 60.0 / TAU * def.gear_final
	if _shift_t <= 0.0 and on_ground >= cnt / 2:
		if gear < n - 1 and wr * gs[gear] > up and (uphill < 0.12 or wr * gs[gear + 1] > def.rpm_max * 0.42):
			gear += 1
			_shift_t = def.shift_time
		elif gear > first and wr * gs[gear] < up * gs[gear] / gs[gear - 1] * 0.72:
			gear -= 1
			_shift_t = def.shift_time

# ───── ПОД ЗОНТИКОМ И НА ВОДЕ (общее с мотоциклом) ─────

# какой станет скорость через шаг; flat — куда смотрит нос, без наклона
func _sail_vel(v: Vector3, flat: Vector3, g: float, dt: float) -> Vector3:
	var d := sail_def
	var hv := Vector3(v.x, 0, v.z)
	if sail == GLIDE:
		var go := d.glide_speed * (0.5 + 0.5 * clampf(gas, -1.0, 1.0))
		hv = hv.lerp(flat * go, 1.0 - exp(-dt * 0.9))
		var vy := v.y - g * dt
		if vy < -d.glide_fall:
			# падала быстро, а до земли близко — тормозит сильнее, чтобы успеть
			var need := (vy * vy - d.glide_fall * d.glide_fall) / (2.0 * maxf(0.5, sail_high - 1.0))
			vy = move_toward(vy, -d.glide_fall, (g + maxf(16.0, need * 1.2)) * dt)
		return Vector3(hv.x, vy, hv.z)
	var top := d.boat_speed * gas if gas > 0.0 else d.boat_back * gas
	var along := hv.dot(flat)
	var side := hv - flat * along
	along = lerpf(along, top, 1.0 - exp(-dt * 2.0 / d.boat_push))
	hv = flat * along + side * exp(-dt * 2.5)
	var up_v := clampf((float_y - global_position.y) * 3.5, -2.5, 3.5)
	return Vector3(hv.x, lerpf(v.y, up_v, 1.0 - exp(-dt * 6.0)), hv.z)

# поворот, рад/с, вправо +
func _sail_turn(along: float) -> float:
	if sail == GLIDE:
		return turn * deg_to_rad(sail_def.glide_turn)
	var k := clampf(absf(along) / 3.0, 0.3 if absf(gas) > 0.05 else 0.0, 1.0)
	return turn * deg_to_rad(sail_def.boat_turn) * k * (-1.0 if along < -0.3 else 1.0)

func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	if def == null or wheels.is_empty():
		return
	if not _put.is_empty() and not freeze:
		st.transform = _put[0]
		st.linear_velocity = Vector3.ZERO
		st.angular_velocity = Vector3.ZERO
		_seen_a = _put[0]
		_seen_b = _put[0]
		_put = []
	var dt := st.step
	aloft = maxf(0.0, aloft - dt)
	if _hop > 0.0:
		var v := st.linear_velocity
		st.linear_velocity = Vector3(v.x, hop_v(v.y, st.total_gravity.length()), v.z)
		_hop = 0.0
		aloft = 0.35
		_fresh = maxi(_fresh, 3)
	var xf := st.transform
	var up := xf.basis.y
	var fw := -xf.basis.z
	speed = st.linear_velocity.dot(fw)
	var vabs := absf(speed)
	var g := st.total_gravity.length()

	# на колёсах днище и бампер скользят по земле, а не цепляются за каждый склон; лёжа — тормозят
	physics_material_override.friction = 0.05 if up.y > 0.5 else 0.5
	if _big != null and parked:
		physics_material_override.friction = 1.0   # на стоянке не сползает и брюхом

	# удар: скорость изменилась больше, чем могли колёса и тяжесть
	if _fresh > 0:
		_fresh -= 1
	else:
		var dv := (st.linear_velocity - _v_prev - _f_prev * dt).length()
		if st.get_contact_count() > 0:
			hit_dv = maxf(hit_dv, dv)
	_v_prev = st.linear_velocity

	# руль: на скорости поворачивает меньше
	var lim := deg_to_rad(lerpf(def.steer_angle, def.steer_fast, clampf(vabs / 22.0, 0.0, 1.0) ** 0.7))
	# круче, чем держат шины, не поворачивает: иначе сносит наружу
	var hold_mu := def.grip * def.climb * _mu_now * lerpf(3.0, 0.95, def.obey)
	lim = minf(lim, atan(hold_mu * g * base / maxf(1.0, vabs * vabs)))
	steer = move_toward(steer, turn * lim, def.steer_speed * maxf(lim, absf(steer)) * dt * (1.6 if absf(turn) < 0.1 else (4.0 if absf(steer) > lim else 1.0)))

	# газ, тормоз, передача
	var idle := parked or dead or empty or absf(gas) < 0.02
	var want_brake := 0.0
	var hold := false
	var drive_in := 0.0
	if not idle:
		if (gas > 0.0 and speed < -0.7) or (gas < 0.0 and speed > 0.7):
			want_brake = absf(gas)
		else:
			drive_in = gas
	if parked or (idle and st.linear_velocity.length() < 1.4):
		hold = true   # отпустила газ и почти встала — держит тормоз, не скатывается
	_shift_t = maxf(0.0, _shift_t - dt)
	_gear_pick(fw.y * signf(gas if gas != 0.0 else 1.0), vabs)
	var ratio := (def.gear_reverse if gear < 0 else def.gears[gear]) * def.gear_final
	var driven: Array[int] = []
	for i in cnt:
		var fr: bool = wheels[i]["front"]
		if def.drive == 0 or (def.drive == 1 and not fr) or (def.drive == 2 and fr):
			driven.append(i)
	var wavg := 0.0
	for i in driven:
		wavg += float(wheels[i]["w"])
	wavg /= float(driven.size())
	var wr := absf(wavg) * ratio * 60.0 / TAU
	var slip_rpm := def.rpm_idle + absf(drive_in) * maxf(0.0, 2400.0 - def.rpm_idle)   # с места мотор раскручен, сцепление проскальзывает
	var er := maxf(wr, slip_rpm)
	rpm = lerpf(rpm, 0.0 if dead or empty else minf(er, def.rpm_max * 1.05), minf(1.0, dt * 9.0))
	var torque := 0.0
	if absf(drive_in) > 0.0 and _shift_t <= 0.0:
		var top := (def.speed_max * boost if drive_in > 0.0 else def.speed_back) / 3.6
		torque = def.torque * def.power * boost * _curve(er) * ratio * 0.88 * drive_in * clampf((top - vabs) / 1.5, 0.0, 1.0)
	var eb := 0.0
	if absf(drive_in) < 0.02 and not parked:
		eb = def.torque * def.engine_brake * clampf(wr / def.rpm_max, 0.05, 1.0) * ratio

	# колёса
	var part := def.mass / float(cnt)            # сколько веса на одном колесе
	var k := part * pow(TAU * def.spring, 2.0)
	var sag := part * g / k          # пружина стоячей машины сжата на столько; ниже колесо не висит
	var cd := 2.0 * def.damper * sqrt(k * part)
	var R := def.wheel_radius
	var space := st.get_space_state()
	var q := PhysicsRayQueryParameters3D.new()
	if _skip.is_empty():
		_skip = [get_rid()]
	q.exclude = _skip
	q.collision_mask = collision_mask
	on_ground = 0
	# колёса могут и не доставать до дна: тогда глубину меряем по самой машине
	wet = maxf(0.0, float(water_at.call(xf.origin)) - xf.origin.y) if water_at.is_valid() else 0.0
	var s_old := [0.0, 0.0, 0.0, 0.0]
	for i in cnt:
		s_old[i] = float(wheels[i]["s"])
	var ftot := Vector3.ZERO
	for i in cnt:
		var w := wheels[i]
		var lx := float(w["x"]) * track * 0.5
		var lz := float(w["z"]) * base * 0.5
		# руль по Аккерману: внутреннее колесо круче
		var sa := 0.0
		if bool(w["front"]) and absf(steer) > 0.001:
			var tr := base / tan(steer)
			sa = atan(base / (tr - lx))
		w["steer"] = sa
		var hub_top := xf * Vector3(lx, R + def.travel, lz)
		var wf := fw.rotated(up, -sa)
		# обод ощупывает землю
		var best := -INF
		var bn := up
		var bp := Vector3.ZERO
		for a: float in RIM:
			var rim := wf * (sin(a) * R) - up * (cos(a) * R)
			var from := hub_top + rim + up * RAY_UP
			q.from = from
			q.to = from - up * (RAY_UP + def.travel + sag)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			var hn: Vector3 = hit["normal"]
			if hn.dot(up) < 0.25:
				continue   # стена: её держит корпус
			var s := def.travel + RAY_UP - from.distance_to(hit["position"])
			if s > best:
				best = s
				bn = hn
				bp = hit["position"]
		if best > -INF:
			bn = bn.lerp(up, 0.6 * def.obey).normalized()   # каждая грань земли толкает вбок по-своему: сглаживаем до склона под машиной
		var was := bool(w["on"])
		if best <= -sag:
			w["on"] = false
			w["s"] = move_toward(float(w["s"]), -sag, 3.0 * dt)
			w["load"] = 0.0
			w["dx"] = 0.0
			w["dy"] = 0.0
			w["slip"] = 0.0
			var ww := float(w["w"])
			if driven.has(i):
				ww += torque / float(driven.size()) / WHEEL_INERTIA * dt
			ww = move_toward(ww, 0.0, (((want_brake + float(hold)) * def.brake * 0.25) + eb / float(cnt) + 2.0) / WHEEL_INERTIA * dt)
			w["w"] = clampf(ww, -160.0, 160.0)
			w["ang"] = fmod(float(w["ang"]) + float(w["w"]) * dt, TAU)
			continue
		on_ground += 1
		w["on"] = true
		w["n"] = bn
		w["at"] = bp
		var sv := minf(best, def.travel)
		w["s"] = sv
		var r_at := bp - xf.origin
		var v := st.get_velocity_at_local_position(r_at)
		# пружина, амортизатор, отбойник в конце хода
		var vup := -v.dot(bn) / maxf(0.5, bn.dot(up))   # с какой скоростью сжимается
		var fs := k * (sv + sag) + cd * vup * (0.8 if vup > 0.0 else 1.2)
		if best > def.travel * 0.7:
			fs += k * 5.0 * (minf(best, def.travel + 0.25) - def.travel * 0.7) + cd * maxf(0.0, vup)
		fs += k * def.anti_roll * (sv - float(s_old[i ^ 1]))
		var nl := clampf(fs, 0.0, def.mass * g * 4.0)
		w["load"] = nl
		# поверхность
		var sf: Array = surface_at.call(bp, bn) if surface_at.is_valid() else [1.0, 1.0, "grass"]
		w["kind"] = sf[2]
		var mu := def.grip * def.climb * float(sf[0])
		if _big != null:
			mu *= smoothstep(WALL - 0.12, WALL + 0.06, maxf(bn.y, up.y))   # на стену не заезжает: туда — с верёвкой
		_mu_now = lerpf(_mu_now, float(sf[0]), minf(1.0, dt * 8.0))
		if water_at.is_valid():
			wet = maxf(wet, float(water_at.call(bp)) - bp.y)
		# шина
		var side := wf.cross(bn).normalized()
		var lon := bn.cross(side).normalized()
		var vx := v.dot(lon)
		var vy := v.dot(side)
		if not was:
			w["dx"] = 0.0
			w["dy"] = 0.0
		var kt := 60.0 * def.mass
		var lr := def.tire_soft
		var ct := 2.2 * def.mass / (1.0 + absf(vx) * 0.5)
		var om := float(w["w"])
		var a1 := 1.0 + absf(om * R) * dt / lr
		var tq := torque / float(driven.size()) if driven.has(i) else 0.0
		# лишнюю тягу мотор сам не даёт: колесо, которое буксует, не держит вбок, и на склоне уводит
		var tl := lerpf(4.0, 0.92, minf(1.0, def.obey * 1.5)) * mu * nl * R
		tq = clampf(tq, -tl, tl)
		var bq := want_brake * def.brake * (0.3 if bool(w["front"]) else 0.2) * 4.0 / float(cnt) + eb / float(cnt) + nl * def.roll * float(sf[1]) * R
		if hold:
			bq += def.brake   # стояночный: держит все четыре
		if hand and not bool(w["front"]) and not parked:
			bq += def.hand_brake * 0.5
		var aa := kt / a1
		var p := -(aa * float(w["dx"]) + (aa * dt + ct) * vx)
		var qq := (aa * dt + ct) * R
		var ii := dt / WHEEL_INERTIA
		var den := 1.0 + ii * qq * R
		var om2 := move_toward((om + ii * (tq - p * R)) / den, 0.0, ii * bq / den)
		var fx := p + qq * om2
		var dy := (float(w["dy"]) + vy * dt) / a1
		var fy := -(kt * dy + ct * vy)
		var f := Vector2(fx, fy)
		var vs := Vector2(vx - om2 * R, vy).length()
		var cap := mu * nl
		if f.length() > cap:
			# сорвалось: сцепление меньше, лишнее натяжение шины пропадает
			cap *= lerpf(1.0, def.grip_slide, clampf((vs / maxf(3.0, v.length()) - 0.12) / 0.4, 0.0, 1.0))
			f = f.normalized() * cap
			om2 = move_toward(om + ii * (tq - f.x * R), 0.0, ii * bq)
			w["dx"] = -f.x / kt
			w["dy"] = -f.y / kt
		else:
			w["dx"] = (float(w["dx"]) + (vx - om2 * R) * dt) / a1
			w["dy"] = dy
		w["slip"] = vs
		w["w"] = clampf(om2, -160.0, 160.0)
		w["ang"] = fmod(float(w["ang"]) + float(w["w"]) * dt, TAU)
		var force := bn * nl + lon * f.x + side * f.y
		st.apply_force(force, r_at)
		ftot += force

	if sail != 0 and sail_def != null:
		var flat := Vector3(fw.x, 0, fw.z).normalized() if Vector2(fw.x, fw.z).length() > 0.1 else Vector3(up.x, 0, up.z).normalized()
		var fs := (_sail_vel(st.linear_velocity, flat, g, dt) - st.linear_velocity) / dt * def.mass - st.total_gravity * def.mass
		if on_ground > 0 and fs.y < 0.0 or (sail == BOAT and on_ground > 0 and float_y <= xf.origin.y):
			fs.y = 0.0   # уже на колёсах: дальше держат они
		if on_ground > 0 and up.y < 0.75:
			fs.x = 0.0   # колёса упёрлись в кручу: зонтик не затаскивает на стену
			fs.z = 0.0
		st.apply_central_force(fs)
		var want := (up.cross(Vector3.UP) if up.y > 0.0 else fw * (1.0 if xf.basis.x.y < 0.0 else -1.0)) * lerpf(8.0, 3.5, clampf(up.y, 0.0, 1.0)) + Vector3.UP * -_sail_turn(speed)
		st.angular_velocity = st.angular_velocity.lerp(want, 1.0 - exp(-dt * lerpf(14.0, 5.0, clampf(up.y, 0.0, 1.0))))   # летит боком или носом вниз — переворачивает быстрее
		_f_prev = (ftot + fs) / def.mass + st.total_gravity
		return

	if steady > 0.0:
		steady -= dt
		# держит вдоль склона под колёсами и гасит снос вбок
		var nm := Vector3.UP
		for w: Dictionary in wheels:
			if bool(w["on"]):
				nm += w["n"]
		nm = nm.normalized()
		var right := xf.basis.x
		st.angular_velocity = st.angular_velocity.lerp(up.cross(nm) * 5.0 + up * st.angular_velocity.dot(up), 1.0 - exp(-dt * 10.0))
		st.linear_velocity -= right * st.linear_velocity.dot(right) * (1.0 - exp(-dt * 2.0))

	# блокировка: ведущие колёса делятся вращением (на скорости слабее, иначе не повернуть)
	if absf(drive_in) > 0.0 and def.diff_lock > 0.0:
		var avg := 0.0
		for i in driven:
			avg += float(wheels[i]["w"])
		avg /= float(driven.size())
		var lk := def.diff_lock * lerpf(1.0, 0.12, clampf((vabs - 4.0) / 8.0, 0.0, 1.0)) * (1.0 - 0.6 * absf(turn))
		for i in driven:
			wheels[i]["w"] = lerpf(float(wheels[i]["w"]), avg, lk)

	if def.obey > 0.0 and not hand and not parked and up.y > 0.5:
		# послушность: кочки и косогор не разворачивают, нос идёт туда, куда повёрнут руль
		var most := def.grip * def.climb * g / maxf(2.0, vabs)
		var want_w := clampf(-speed * tan(steer) / base, -most, most) if on_ground > 0 else 0.0
		st.apply_torque(up * inertia.y * 14.0 * def.obey * (want_w - st.angular_velocity.dot(up)))

	if _big != null:
		_big_hold(st, xf, g, dt)

	# воздух, вода, наклон в прыжке
	var vel := st.linear_velocity
	var fa := -vel * vel.length() * def.air_drag
	if wet > 0.0:
		fa -= vel * def.mass * clampf(wet, 0.0, 1.5) * 1.1
		if wet > 0.5:
			fa += Vector3.UP * def.mass * g * clampf((wet - 0.5) * 0.6, 0.0, 0.7)
	st.apply_central_force(fa)
	ftot += fa
	if on_ground == 0 and def.air_control > 0.0 and not parked and st.get_contact_count() == 0:
		st.apply_torque((xf.basis.x * -gas + fw * turn) * def.mass * 9.0 * def.air_control)
	_f_prev = ftot / def.mass + st.total_gravity

# Большая машина ложится вдоль склона, на котором стоит, а в прыжке — ровно; у земли её чуть прижимает,
# чтобы на гребнях не взлетала.
func _big_hold(st: PhysicsDirectBodyState3D, xf: Transform3D, g: float, dt: float) -> void:
	var up := xf.basis.y
	var to := Vector3.ZERO
	for w: Dictionary in wheels:
		if bool(w["on"]):
			to += w["n"]
	to = to.normalized() if on_ground > 0 else Vector3.UP
	if to.y < WALL:   # прижалась к стене — не ложится на неё, а выравнивается
		to = Vector3.UP
	_tilt_to = _tilt_to.lerp(to, 1.0 - exp(-dt * (10.0 if on_ground > 0 else 2.0))).normalized()
	var av := st.angular_velocity
	av -= up * av.dot(up)   # руль не трогаем
	var k := _big.hug * def.mass
	var axis := up.cross(_tilt_to)
	if up.dot(_tilt_to) < 0.0:
		axis = axis.normalized() if axis.length() > 0.05 else xf.basis.z   # лежит на крыше: через бок
	st.apply_torque((axis * 22.0 - av * 4.0) * k)
	if on_ground >= 2 and _big.stick > 0.0 and _tilt_to.y > WALL and up.y > WALL:
		st.apply_central_force(-_tilt_to * def.mass * g * _big.stick * clampf(absf(speed) / 8.0, 0.3, 1.0))
