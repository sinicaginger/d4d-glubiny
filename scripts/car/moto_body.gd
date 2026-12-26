class_name MotoBody
extends CarBody
## ЕЗДА МОТОЦИКЛА. По образцу игр (внедорожный мотоцикл в Zelda: Breath of the Wild, байк в Days Gone): не честная физика,
## а управление. Скорость, поворот и наклон задаются прямо, поэтому раскрутить или закинуть мотоцикл ничему нечем:
## ни кочке, ни газу в прыжке, ни стене. Все числа — в MotoDef (config/moto.tres).
##
## Каждый шаг: 1) под обоими колёсами ощупывается земля; 2) скорость раскладывается на «вперёд», «вбок» и «от земли»:
## вперёд толкает газ, вбок гасит резина, к земле прижимает мягкая пружина; 3) нос поворачивается туда, куда жмут руль,
## а наклон в поворот и подъём носа по склону догоняют плавно.

const RISE := 0.75     # на уступ выше этого (м) колесо не лезет: его держит корпус
const HEAVY := 1.8     # в прыжке тяжелее, чем на земле: не висит
const UPHILL := 7.0    # в гору набирает высоту не быстрее этого, м/с: со скалы не выстреливает
const STEEP := 1.25    # самый крутой склон, по которому ложится мотоцикл, рад (72°): круче — стена
const DROOP := 0.28    # земля ушла из-под колёс дальше — это уже прыжок

var _yaw := 0.0
var _rate := 0.0       # поворот сейчас, рад/с, вправо +
var _lean := 0.0       # наклон, вправо +
var _pitch := 0.0      # нос вверх +
var _slope := 0.0      # подъём земли под колёсами вдоль хода
var _dip := 0.0        # клевок носом: газ и тормоз
var rear := false      # просят встать на заднее колесо (стрелка вниз)
var _up := 0.0         # на сколько поднят на заднем колесе, рад. Всё остальное считается так, будто он едет на обоих
var _up_v := 0.0
var _up_t := 0.0
var _up_at := Vector3.ZERO     # на сколько из-за этого сдвинуто начало координат: крутится вокруг оси заднего колеса
var _up_mass := Vector3.ZERO   # и центр тяжести
var _up_go := Vector3.ZERO     # с какой скоростью он сдвигается
var _fell := false     # лежит: дальше обычная физика
var _v_set := Vector3.ZERO
var _flung := false    # подброшен (hop): предел высоты прыжка не действует, пока не сел

func setup(d: CarDef) -> void:
	super(d)
	custom_integrator = true
	_solid(true)

# на ходу толчки его не вращают (поворот задаём сами), лёжа — катится как обычное тело
func _solid(on: bool) -> void:
	_fell = not on
	inertia = Vector3.ONE * mass * (400.0 if on else 0.6)

func place(xf: Transform3D) -> void:
	super(xf)
	_yaw = atan2(xf.basis.z.x, xf.basis.z.z)
	_rate = 0.0
	_lean = 0.0
	_dip = 0.0
	_rear_off()
	_slope = clampf(asin(clampf(-xf.basis.z.y, -1.0, 1.0)), -STEEP, STEEP)
	_pitch = _slope
	_v_set = Vector3.ZERO
	_solid(true)

## на сколько поднят на заднем колесе, рад
func rear_up() -> float:
	return _up

func _rear_off() -> void:
	_up = 0.0
	_up_v = 0.0
	_up_at = Vector3.ZERO
	_up_mass = Vector3.ZERO
	_up_go = Vector3.ZERO

# На заднем колесе: угол плавно догоняет нужный, а корпус поворачивается вокруг оси заднего колеса. Назад не опрокидывается.
func _rear_step(d: MotoDef, v: float, dt: float) -> void:
	var most := minf(deg_to_rad(d.rear_angle), deg_to_rad(80.0) - _slope)   # на крутом подъёме нос и так высоко
	var want := 0.0
	if rear and not (parked or dead or empty or hand) and sail == 0 and gas > -0.02 and (gas > 0.02 or v > 4.0):
		_up_t += dt
		want = maxf(0.0, most) * smoothstep(0.3, 3.5, v) + 0.025 * sin(_up_t * 2.6) * float(v > 3.5)
	else:
		_up_t = 0.0
	var k := d.rear_speed
	_up_v += ((want - _up) * k * k - 2.0 * k * _up_v) * dt
	_up += _up_v * dt
	if _up <= 0.0005 and want <= 0.0:
		_up = 0.0
		_up_v = 0.0
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var tn := f * cos(_slope) + Vector3.UP * sin(_slope)
	var up := Vector3.UP * cos(_slope) - f * sin(_slope)
	var s := sin(_up)
	var c := 1.0 - cos(_up)
	_up_at = up * (d.wheel_radius * c + base * 0.5 * s) + tn * (d.wheel_radius * s - base * 0.5 * c)
	var was := _up_mass
	_up_mass = _up_at - (tn * s + up * c) * center_of_mass.y
	_up_go = (_up_mass - was) / dt

func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	if def == null or wheels.is_empty():
		return
	var d := def as MotoDef
	var dt := st.step
	var grav := st.total_gravity
	var g := maxf(1.0, grav.length())
	if not _put.is_empty() and not freeze:
		st.transform = _put[0]
		st.linear_velocity = Vector3.ZERO
		st.angular_velocity = Vector3.ZERO
		_seen_a = _put[0]
		_seen_b = _put[0]
		_put = []
	var vel := st.linear_velocity
	# удар: столкновение изменило скорость, которую мы задали
	if _fresh > 0:
		_fresh -= 1
	elif st.get_contact_count() > 0:
		hit_dv = maxf(hit_dv, (vel - _v_set).length())
	# столкновение останавливает и отклоняет, но не подкидывает
	if st.get_contact_count() > 0 and not down:
		vel.y = minf(vel.y, maxf(_v_set.y, 0.0))
		vel = vel.limit_length(maxf(_v_set.length(), 1.0))
	if d.fall_hit > 0.0 and hit_dv > d.fall_hit:
		down = true
	if down != _fell:
		_solid(not down)
	physics_material_override.friction = 0.5 if down else 0.0
	var pos := st.transform.origin - _up_at
	wet = maxf(0.0, float(water_at.call(pos)) - pos.y) if water_at.is_valid() else 0.0
	if down:
		_rear_off()
		_lie(st, vel, grav, dt)
		return

	aloft = maxf(0.0, aloft - dt)
	if _hop > 0.0:
		vel.y = hop_v(vel.y, g * HEAVY)
		_hop = 0.0
		aloft = 0.35
		_flung = true
	vel -= _up_go   # как поднимается нос — отдельно, езда об этом не знает

	# ── земля под колёсами ──
	var fh := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var rt := Vector3(cos(_yaw), 0, -sin(_yaw))
	var R := d.wheel_radius
	var space := st.get_space_state()
	var q := PhysicsRayQueryParameters3D.new()
	if _skip.is_empty():
		_skip = [get_rid()]
	q.exclude = _skip
	q.collision_mask = collision_mask
	var half := base * 0.5 * cos(_pitch)
	var tall := base * 0.5 * sin(_pitch)
	var hubs: Array[float] = [-INF, -INF]   # на какой высоте середина колеса, когда оно стоит на земле
	var nrm := Vector3.ZERO
	var mu := 0.0
	var drag := 0.0
	on_ground = 0
	# на скорости держится за землю дальше, иначе подлетал бы на каждой волне. «Прижим» 0 — почти не держится
	var near := (DROOP + 0.012 * minf(vel.length(), 30.0) * d.stick) * _size
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var mid := pos + fh * (half * s) + Vector3.UP * (tall * s)   # точка касания
		var at := Vector3.ZERO
		var n := Vector3.UP
		for a: float in RIM:
			q.from = mid + fh * (sin(a) * R) + Vector3.UP * RISE * maxf(1.0, _size)
			q.to = q.from - Vector3.UP * (RISE * maxf(1.0, _size) + 3.0)
			var hit := space.intersect_ray(q)
			if hit.is_empty() or (hit["normal"] as Vector3).y < 0.2:
				continue
			var h: float = (hit["position"] as Vector3).y + cos(a) * R   # колесо катится по верхушкам, а не втыкается в них
			if h > hubs[i]:
				hubs[i] = h
				at = hit["position"]
				n = hit["normal"]
		var w := wheels[i]
		var gap := mid.y + R - hubs[i]
		w["on"] = gap < near and aloft <= 0.0
		if not bool(w["on"]):
			w["load"] = 0.0
			w["slip"] = 0.0
			continue
		on_ground += 1
		w["n"] = n
		w["at"] = at
		w["load"] = d.mass * g * 0.5
		nrm += n
		var sf: Array = surface_at.call(at, n) if surface_at.is_valid() else [1.0, 1.0, "grass"]
		w["kind"] = sf[2]
		mu += float(sf[0])
		drag += float(sf[1])
		if water_at.is_valid():
			wet = maxf(wet, float(water_at.call(at)) - at.y)
	var air := on_ground == 0
	if not air:
		_flung = false
		mu /= float(on_ground)
		drag /= float(on_ground)
		_mu_now = lerpf(_mu_now, mu, minf(1.0, dt * 10.0))
		nrm = nrm.normalized()

	# куда идёт земля: в прыжке нос заранее ложится под место, куда летим
	var land := hubs[0] > -INF and hubs[1] > -INF
	var way := clampf(atan2(hubs[0] - hubs[1], 2.0 * half), -STEEP, STEEP) if land else _slope
	if air:
		var fall := clampf(atan2(vel.y, maxf(3.0, absf(vel.dot(fh)))), -0.7, 0.6)
		way = lerpf(fall, way, 0.5) if land else fall
		way += -gas * 0.35 * d.air_control * float(not parked)
	_slope = lerp_angle(_slope, way, 1.0 - exp(-dt * (4.0 if air else 22.0)))
	_pitch += clampf((way - _pitch) * (1.0 - exp(-dt * (4.0 if air else 13.0))), -5.0 * dt, 5.0 * dt)

	_rear_step(d, vel.dot(fh * cos(_slope) + Vector3.UP * sin(_slope)), dt)

	if sail != 0 and sail_def != null:
		_sail(st, hubs, vel, fh, g, dt)
		return

	# ── скорость ──
	var tn := fh * cos(_slope) + Vector3.UP * sin(_slope)
	var up := Vector3.UP * cos(_slope) - fh * sin(_slope)
	var vx := vel.dot(tn)
	var vy := vel.dot(rt)
	var vn := vel.dot(up)
	var vabs := absf(vx)
	var idle := parked or dead or empty or absf(gas) < 0.02
	var top := d.speed_max * boost / 3.6
	var lost := 0.0
	if air:
		# в воздухе летит честно, только чуть слушается руля
		vel += grav * HEAVY * dt
		if not _flung:
			vel.y = minf(vel.y, sqrt(2.0 * g * HEAVY * d.jump * _size))
		vel -= vel * vel.length() * d.air_drag / d.mass * dt
		vel += rt * turn * 4.0 * d.air_control * dt
	else:
		# насколько держит склон: до предела — уверенно, круче — сползает
		var most := clampf(atan(d.grip * d.climb * _mu_now), 0.35, STEEP - 0.05)
		var steep := acos(clampf(nrm.y, 0.0, 1.0))
		var hold := 1.0 - smoothstep(most, most + 0.15, steep)
		var gx := -g * sin(_slope)
		var ax := 0.0
		var brk := 0.25 * drag * d.roll / 0.02
		if parked or (idle and vel.length() < 1.6) or (dead and vabs < 3.0):
			brk += 30.0 * hold
			gx *= 1.0 - hold
		elif idle:
			brk += 2.2 * d.engine_brake
		elif gas * vx < -0.5:
			brk += d.brake / (d.mass * d.wheel_radius) * absf(gas) * minf(1.2, _mu_now)
		else:
			var lim := top if gas > 0.0 else d.speed_back / 3.6
			# тяга почти ровная и спадает к предельной скорости; в гору мотор добавляет, сколько нужно
			ax = gas * d.power * boost * 3.6 * clampf(1.0 - pow(vabs / lim, 2.0), 0.0, 1.0) * lerpf(0.5, 1.0, minf(1.0, _mu_now)) * (0.25 + 0.75 * hold)
			if gx * gas < 0.0 and vabs < lim:
				gx *= 1.0 - 0.85 * hold
			_dip = lerpf(_dip, gas * 0.22 * d.wheelie * clampf(1.0 - vabs / 9.0, 0.0, 1.0), 1.0 - exp(-dt * 6.0))
		if hand and not parked:
			brk += d.hand_brake / (d.mass * d.wheel_radius)
		if brk > 6.0 and vabs > 2.0:
			_dip = lerpf(_dip, -0.12 * d.wheelie * signf(vx), 1.0 - exp(-dt * 8.0))
		elif ax == 0.0:
			_dip = lerpf(_dip, 0.0, 1.0 - exp(-dt * 6.0))
		vx = move_toward(vx + (ax + gx) * dt, 0.0, brk * dt)
		vx -= vx * absf(vx) * d.air_drag / d.mass * dt
		var rise := lerpf(1.5, UPHILL, hold)
		if vx * sin(_slope) > rise:
			vx = move_toward(vx, rise / sin(_slope), 60.0 * dt)
		# резина: вбок не едет. Ручник, лёд и масло — скользит
		var old := vy
		var keep := 13.0 * minf(1.3, _mu_now) * d.grip * (0.16 if hand and not parked else 1.0)
		vy += grav.dot(rt) * dt + (1.0 - hold) * g * nrm.dot(rt) * dt
		vy = move_toward(vy, vy * exp(-keep * dt), 32.0 * minf(1.3, _mu_now) * dt)
		# повернул — скорость повернула с ним, а не потерялась
		if absf(old) < absf(vx) * 0.6:
			vx = signf(vx) * sqrt(maxf(0.0, vx * vx + (old * old - vy * vy) * 0.9))
		# пружина: держит на земле, мягко съедает кочки. Прижимает тоже, но не сильнее предела, поэтому с трамплина взлетает
		var want := 0.0
		if land:
			want = (hubs[0] + hubs[1]) * 0.5
		else:
			want = maxf(hubs[0] - tall, hubs[1] + tall)
		var e := (want - R - pos.y) * cos(_slope)
		var kw := pow(TAU * d.spring * (1.0 + 1.6 * clampf(e / d.travel, 0.0, 1.5)), 2.0)
		var cw := 2.0 * (d.damper + 0.4) * sqrt(kw)
		var vn2 := (vn + kw * e * dt) / (1.0 + cw * dt + kw * dt * dt)
		if vn < -7.0 and vn2 - vn > 2.0:
			lost = -vn
		vn2 = minf(vn2, maxf(vn, minf(e * 10.0, 3.5)))   # уступ приподнимает, а не подбрасывает
		vn = maxf(vn2, vn - (g + d.stick * (10.0 + 1.6 * vabs)) * dt)
		vel = tn * vx + rt * vy + up * vn
	if lost > 0.0:
		hit_dv = maxf(hit_dv, lost * 0.45)   # жёсткое приземление
	if wet > 0.0:
		vel -= vel * clampf(clampf(wet, 0.0, 1.5) * 1.1 * dt, 0.0, 0.5)
		if wet > 0.5:
			vel += Vector3.UP * g * clampf((wet - 0.5) * 0.6, 0.0, 0.7) * dt
	speed = vx if not air else vel.dot(tn)

	# ── руль ──
	var fast := clampf(vabs / 22.0, 0.0, 1.0)
	var most_w := deg_to_rad(lerpf(d.turn_slow, d.turn_fast, 1.0 - pow(1.0 - fast, 2.0))) * lerpf(0.55, 1.0, minf(1.0, _mu_now))
	# с места не крутится волчком, но под газом нос отворачивает и у самой стены
	var go := clampf(vabs / 3.0, 0.5 if not idle else 0.0, 1.0)
	var want_w := turn * most_w * go * (-1.0 if vx < -0.3 else 1.0)
	if air:
		want_w = turn * most_w * 0.45
	elif hand:
		want_w *= 1.35
	want_w *= lerpf(1.0, d.rear_turn, clampf(_up / 0.5, 0.0, 1.0))
	if parked:
		want_w = 0.0
	_rate = lerpf(_rate, want_w, 1.0 - exp(-dt * d.steer_speed * (2.5 if not air else 0.8)))
	_yaw = wrapf(_yaw - _rate * dt, -PI, PI)
	var hard := deg_to_rad(d.lean)
	var tilt := clampf(atan(vabs * _rate / g) * 0.9 * (-1.0 if vx < 0.0 else 1.0), -hard, hard)
	if parked:
		tilt = -0.16   # на подножке
	_lean = lerpf(_lean, tilt * cos(_pitch), 1.0 - exp(-dt * 9.0))
	steer = lerpf(steer, turn * deg_to_rad(lerpf(d.steer_angle, d.steer_fast, sqrt(fast))), 1.0 - exp(-dt * 14.0))

	_set_pose(st, vel, dt)
	_look(st, hubs, air, vy, dt, top)

# под зонтиком или на воде: скорость и поворот считает общий код (car_body.gd)
func _sail(st: PhysicsDirectBodyState3D, hubs: Array[float], vel: Vector3, fh: Vector3, g: float, dt: float) -> void:
	vel = _sail_vel(vel, fh, g, dt)
	# земля под колёсами держит, как на ходу
	var y := st.transform.origin.y - _up_at.y
	if on_ground > 0 and hubs[0] > -INF and hubs[1] > -INF:
		vel.y = maxf(vel.y, clampf(((hubs[0] + hubs[1]) * 0.5 - def.wheel_radius - y) * 10.0, -3.0, 4.0))
	speed = vel.dot(fh)
	_rate = lerpf(_rate, _sail_turn(speed), 1.0 - exp(-dt * 4.0))
	_yaw = wrapf(_yaw - _rate * dt, -PI, PI)
	var nose := _slope
	if sail == GLIDE:
		nose = -0.06
	elif on_ground == 0:
		nose = 0.07 * clampf(speed / 6.0, 0.0, 1.0)   # на ходу нос чуть приподнят
	_slope = nose
	_pitch = lerpf(_pitch, nose, 1.0 - exp(-dt * 4.0))
	_dip = lerpf(_dip, 0.0, 1.0 - exp(-dt * 6.0))
	_lean = lerpf(_lean, clampf(_rate * 0.22, -0.4, 0.4), 1.0 - exp(-dt * 5.0))
	steer = lerpf(steer, turn * deg_to_rad(def.steer_angle), 1.0 - exp(-dt * 10.0))
	_set_pose(st, vel, dt)
	_look(st, hubs, false, 0.0, dt, sail_def.boat_speed if sail == BOAT else def.speed_max / 3.6)

func _set_pose(st: PhysicsDirectBodyState3D, vel: Vector3, dt: float) -> void:
	vel += _up_go
	var nose := _pitch + maxf(_dip, -0.2) * (1.0 - clampf(_up / 0.3, 0.0, 1.0)) + _up
	var to := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, nose) * Basis(Vector3.BACK, -_lean)
	var turn_q := (to * st.transform.basis.orthonormalized().inverse()).get_rotation_quaternion()
	if turn_q.w < 0.0:
		turn_q = -turn_q
	var ang := turn_q.get_angle()
	st.angular_velocity = turn_q.get_axis() * minf(ang / dt, 12.0) if ang > 0.0001 else Vector3.ZERO
	st.linear_velocity = vel
	_v_set = vel

# лежит на боку: катится и останавливается сам
func _lie(st: PhysicsDirectBodyState3D, vel: Vector3, grav: Vector3, dt: float) -> void:
	on_ground = 0
	for w: Dictionary in wheels:
		w["on"] = false
		w["slip"] = 0.0
	var damp := 1.0 - minf(1.0, (1.2 if st.get_contact_count() > 0 else 0.1) * dt)
	vel = (vel + grav * dt) * damp
	if wet > 0.0:
		vel -= vel * clampf(wet * 1.5 * dt, 0.0, 0.5)
	st.linear_velocity = vel
	st.angular_velocity = (st.angular_velocity * (1.0 - minf(1.0, 2.5 * dt))).limit_length(6.0)
	speed = vel.dot(-st.transform.basis.z)
	rpm = lerpf(rpm, 0.0 if dead or empty else def.rpm_idle, minf(1.0, dt * 4.0))
	_v_set = vel

# колёса, обороты и передача — для вида, звука, пыли и бензина
func _look(st: PhysicsDirectBodyState3D, hubs: Array[float], air: bool, vy: float, dt: float, top: float) -> void:
	var xf := st.transform
	var R := def.wheel_radius
	if _up > 0.06:
		wheels[0]["on"] = false   # переднее висит: ни пыли, ни следа
	for i in 2:
		var w := wheels[i]
		var c := xf * Vector3(0, R, float(w["z"]) * base * 0.5)
		var s := clampf((hubs[i] - c.y) / maxf(0.5, xf.basis.y.y), -def.travel * 0.6, def.travel) if hubs[i] > -INF else -def.travel * 0.6
		w["s"] = lerpf(float(w["s"]), s, 1.0 - exp(-dt * 30.0))
		var spin := speed / R
		if air and i == 1 and not parked and absf(gas) > 0.02:
			spin = maxf(absf(spin), 12.0) * signf(gas)
		w["w"] = lerpf(float(w["w"]), 0.0 if hand and i == 1 and not parked else spin, 1.0 - exp(-dt * 20.0))
		w["ang"] = fmod(float(w["ang"]) + float(w["w"]) * dt, TAU)
		w["slip"] = absf(vy) if bool(w["on"]) else 0.0
		w["steer"] = steer if i == 0 else 0.0
	# передачи по скорости: мотор набирает обороты и сбрасывает на каждой
	var v := absf(speed) / maxf(3.0, top)
	var n := 5
	var k := clampf(sqrt(v) * float(n), 0.0, float(n) - 0.01)
	var num := int(k)
	if gear > 0 and num == gear - 2 and k > float(gear) - 1.15:
		num = gear - 1   # не щёлкает туда-сюда на границе
	gear = -1 if gas < -0.01 and speed < 0.6 else num + 1
	var part := clampf(k - float(num), 0.0, 1.0)
	var r := lerpf(0.42, 0.88, part) * (1.0 if absf(gas) > 0.02 else 0.8) if v > 0.02 else 0.2 + 0.25 * absf(gas)
	if air and absf(gas) > 0.02:
		r = 0.95
	rpm = lerpf(rpm, 0.0 if dead or empty else maxf(def.rpm_idle, r * def.rpm_max), minf(1.0, dt * 9.0))
