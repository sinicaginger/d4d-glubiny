extends "res://scripts/dungeon/12n2_friends.gd"
# ДРУЗЬЯ ЕДУТ С ТОБОЙ: в свой рост. В машине один рядом с водителем, остальные свалены горой в кузове (с крышей — на крыше):
# _fr_heap, каждый — мягкий шар в осях машины. На мотоцикле и птице — башней друг на друге: _fr_tower, каждый балансирует
# на том, кто под ним, и клонится вслед за ним с опозданием. Кто не поместился, бежит рядом (12n2_friends.gd).
# Физика только для вида: на машину друзья не давят и ничего не весят. Кого выбросило на ухабе, тот кувыркается, догоняет и запрыгивает обратно.
# Такты и кадры: машину рисуют плавно между тактами физики, поэтому друзья качаются по времени кадра (_fr_dt), а скорость машины
# берётся у самой физики. Перепутать — и всех дёргает.
# Позу и лапки делает CreatureLook.sit(). Настройки — config/creatures.tres → «Друзья едут с тобой».

const FR_HOP := 0.45        # прыжок на место, с
const FR_FAR := 14.0        # кто дальше — просто оказывается на месте
const FR_STEP := 1.0 / 60.0
const FR_PILE := 0.86       # башня: на сколько радиусов выше сидит следующий (мягкие, чуть вминаются)

var _fr_v := Vector3.ZERO   # скорость того, на чём едем
var _fr_at := Vector3.ZERO
var _fr_acc := Vector3.ZERO     # куда толкает, м/с², в мире, за последний такт
var _fr_push := Vector3.ZERO    # то же плавно и в осях машины
var _fr_jolt := 0.0         # самый сильный толчок за последние мгновения
var _fr_air := 0.0
var _fr_lost := 0.0         # сколько ещё никто не выпадет, с
var _fr_up := 0.0           # насколько куча выше головы героя, м: на столько поднимается камера (dungeon.gd)
var _fr_aside := 0.0        # башня за спиной: камера отходит вбок, м
var _fr_part := 0.0         # недосчитанный кусочек шага

func _fr_board() -> bool:
	return (driving or riding) and _crd().ride

func _fr_places() -> int:
	return _crd().ride_car if driving and not car_look is MotoLook else _crd().ride_back

# Где лежать, в осях машины (нос по −Z): seat — низ сидящего рядом с водителем (нет — ездят только за спиной),
# bed — кузов: position — угол пола, size.y — высота борта, выше борта куча торчит свободно; hero — таз и голова того, кто ведёт.
# Своё место машина может назвать сама: friend_room() -> {seat, bed}
func _fr_room() -> Dictionary:
	if driving:
		if car_look == null or not is_instance_valid(car_look):
			return {}
		var xf: Transform3D = car_look.global_transform
		var load_h := 0.0
		if is_instance_valid(_dlv_node) and car_look.is_ancestor_of(_dlv_node):
			for c: Dictionary in _cargos():
				load_h += _cargo_def(c).size.y
		if car_look is MotoLook:
			var h: Vector3 = xf.affine_inverse() * (car_look.rider()["hips"] as Vector3)
			return {"xf": xf, "v": car.linear_velocity, "hero": [h, h + Vector3(0, 0.75, -0.1)], "back": maxf(h.y, car_look.cargo_at().y + load_h if load_h > 0.0 else 0.0), "rear": (car as MotoBody).rear_up() if car is MotoBody else 0.0}
		var out := {"seat": Vector3(-car_look.seat().x, 0.74, 0.12), "bed": AABB(Vector3(-0.66, 0.8, 0.6), Vector3(1.32, 0.36, 1.05))}
		if car_look.has_method("friend_room"):
			out = (car_look.call("friend_room") as Dictionary).duplicate()
		var bed: AABB = out["bed"]
		if _car_def().roof:
			bed = AABB(Vector3(-0.62, car_look.cargo_at().y + load_h, -0.3), Vector3(1.24, 0.0, 1.9))
		elif load_h > 0.0:   # верхом на грузе
			var y: float = maxf(bed.position.y, car_look.cargo_at().y + load_h)
			bed.size.y = maxf(0.0, bed.end.y - y)
			bed.position.y = y
		out["bed"] = bed
		out["hero"] = [car_look.seat(), car_look.eye()]
		out["xf"] = xf
		out["v"] = car.linear_velocity
		return out
	if not is_instance_valid(mount_node):
		return {}
	var mx := Transform3D(Basis(Vector3.UP, player.rotation.y), mount_node.global_position)
	var r := _mount_rider()
	var hips := mx.affine_inverse() * (r["hips"] as Vector3) if not r.is_empty() else Vector3(0, 1.2, 0.05)
	return {"xf": mx, "v": player.velocity, "hero": [hips, hips + Vector3(0, 0.75, 0)], "back": hips.y}

# тело друга в куче: шар радиуса r. p, v — где и куда, turn, spin — как повёрнут и крутится, flat, bob — сплющило и пружинит
func _fr_ball(f: Dictionary) -> Dictionary:
	var lk: CreatureLook = f["node"]
	var k := lk.ride_scale(_crd().ride_size, _crd().ride_big)
	var h := absi(hash(f["id"]))
	return {"k": k, "r": lk.ball() * k, "mid": lk.ball_mid() * k, "p": Vector3.ZERO, "v": Vector3.ZERO, "p0": Vector3.ZERO, "turn0": Quaternion.IDENTITY, "lean": Vector3.ZERO, "sway": Vector3.ZERO, "turn": Quaternion.IDENTITY, "spin": Vector3.ZERO, "flat": 0.0, "bob": 0.0, "flat0": 0.0, "hop": 0.0, "vy": 0.0,
		"yaw": lerpf(-1.3, 1.3, float(h % 97) / 96.0), "tilt": lerpf(0.25, 0.95, float(h / 97 % 89) / 88.0), "to": TAU * float(h / 9973 % 83) / 83.0, "off": Vector3(float(h / 7 % 61) / 60.0 - 0.5, 0, float(h / 11 % 67) / 66.0 - 0.5)}

# куда каждого тянет: он держится. i — какой по счёту, prev — кто уже сел
func _fr_home(b: Dictionary, i: int, room: Dictionary, prev: Array) -> void:
	var r: float = b["r"]
	if room.has("bed"):
		if i == 0 and room.has("seat"):
			b["home"] = (room["seat"] as Vector3) + Vector3(signf((room["seat"] as Vector3).x) * maxf(0.0, r - 0.33), r * 0.9, 0)
			b["grip"] = 45.0
			b["rest"] = Quaternion(Vector3.UP, float(b["yaw"]) * 0.15)
			return
		var bed: AABB = room["bed"]
		b["home"] = Vector3(bed.get_center().x, bed.position.y + r, bed.get_center().z) + (b["off"] as Vector3) * Vector3(bed.size.x, 0, bed.size.z) * 0.7
		b["grip"] = 11.0
		b["rest"] = Quaternion(Vector3(cos(b["to"]), 0, sin(b["to"])), b["tilt"]) * Quaternion(Vector3.UP, b["yaw"])
		return
	b["grip"] = 0.0
	b["rest"] = Quaternion(Vector3.UP, 0.0 if i == 0 else float(b["yaw"]) * 0.45)
	b["home"] = Vector3(0, float(room["back"]) + r * 0.85, (room["hero"][0] as Vector3).z + 0.18 + r * 0.85) if i == 0 else (prev[i - 1]["home"] as Vector3) + Vector3(0, (float(prev[i - 1]["r"]) + r) * FR_PILE, 0)

# Башня: каждый стоит на том, кто под ним. lean — куда он наклонён, в мире (y не нужен), sway — как быстро.
# Нижнего клонит вместе с седлом, верхних — вслед за нижними, с опозданием; разгон, торможение и поворот толкают вершину сильнее
func _fr_tower(bs: Array, room: Dictionary, acc: Vector3) -> void:
	var dt := FR_STEP
	var xf: Transform3D = room["xf"]
	# мотоцикл на заднем колесе: башня выпрямляется, а не ложится назад вместе с ним
	var sit := xf.basis.y.rotated(xf.basis.x.normalized(), -0.65 * float(room.get("rear", 0.0)))
	var under := Vector3(sit.x, 0, sit.z).limit_length(0.8) * 0.8
	for i in bs.size():
		var b: Dictionary = bs[i]
		b["lean0"] = b["lean"]
		b["hop0"] = b["hop"]
		b["flat0"] = b["flat"]
		var lean: Vector3 = b["lean"]
		var sway: Vector3 = b["sway"]
		# сам ловит равновесие: верхний машет сильнее
		var t := _t * (1.5 + 0.13 * float(i)) + float(b["to"])
		var own := Vector3(sin(t), 0, cos(t * 0.77)) * (0.02 + 0.022 * float(i)) * _crd().ride_shake
		var k := 46.0 / (1.0 + 0.22 * float(i))
		sway += ((under + own - lean) * k - sway * 4.2 + Vector3(acc.x, 0, acc.z) * _crd().ride_shake * (0.55 + 0.12 * float(i))) * dt
		sway = sway.limit_length(4.0)
		lean += sway * dt
		var off := lean - under
		if off.length() > 0.3:      # дальше держится лапами
			lean = under + off.limit_length(0.3)
			sway *= 0.7
		b["lean"] = lean
		b["sway"] = sway
		under = lean
		# подпрыгивает на кочке и садится обратно
		var up := float(b["hop"])
		var vy := float(b["vy"]) + (acc.y * _crd().ride_shake * (0.5 + 0.14 * float(i)) - 9.8) * dt
		up += vy * dt
		if up <= 0.0:
			if vy < -0.6:
				b["bob"] = float(b["bob"]) + maxf(vy, -4.0) * 0.45
			up = 0.0
			vy = 0.0
		up = minf(up, 0.35)
		b["hop"] = up
		b["vy"] = vy
		_fr_bob(b, 0.0)

# Где башня в этом кадре: снизу вверх, от седла. Считается каждый кадр от нынешнего седла, а не по шагам: иначе вершину дёргало бы
func _fr_stack(bs: Array, xf: Transform3D, part: float) -> void:
	if bs.is_empty():
		return
	var inv := xf.affine_inverse()
	var q := Quaternion(xf.basis)
	var p := xf * (bs[0]["home"] as Vector3)
	var h := 0.0
	for i in bs.size():
		var b: Dictionary = bs[i]
		var lean := (b["lean0"] as Vector3).lerp(b["lean"], part)
		var dir := Vector3(lean.x, 1.0, lean.z).normalized()
		var half := float(b["r"]) * (1.0 + 0.8 * lerpf(b["flat0"], b["flat"], part))
		p += dir * ((h + half) * FR_PILE * float(i > 0) + lerpf(b["hop0"], b["hop"], part) * (1.0 if i > 0 else 0.4))
		h = half
		b["p"] = inv * p
		b["turn"] = (q.inverse() * Quaternion(xf.basis.y.normalized(), dir) * q * (b["rest"] as Quaternion)).normalized()

# сплющивается от удара и пружинит обратно
func _fr_bob(b: Dictionary, hit: float) -> void:
	var bob := float(b["bob"]) - hit
	bob += (-float(b["flat"]) * 210.0 - bob * 9.0) * FR_STEP
	b["bob"] = bob
	b["flat"] = clampf(float(b["flat"]) + bob * FR_STEP, -0.3, 0.25)

# один шаг кучи: тяжесть и качка, хватка, расталкивание
func _fr_heap(bs: Array, room: Dictionary, g: Vector3) -> void:
	var dt := FR_STEP
	for b: Dictionary in bs:
		var v: Vector3 = b["v"]
		v += (g + ((b["home"] as Vector3) - (b["p"] as Vector3)) * float(b["grip"])) * dt
		b["v"] = (v * (1.0 - 1.6 * dt)).limit_length(9.0)
		b["p0"] = b["p"]
		b["turn0"] = b["turn"]
		b["p"] = (b["p"] as Vector3) + (b["v"] as Vector3) * dt
	var hero: Array = room["hero"]
	for pass_ in 3:
		for i in bs.size():
			var a: Dictionary = bs[i]
			var p: Vector3 = a["p"]
			var r: float = a["r"]
			for j in range(i + 1, bs.size()):
				var c: Dictionary = bs[j]
				var d: Vector3 = p - (c["p"] as Vector3)
				var gap := (r + float(c["r"])) * 0.88 - d.length()      # мягкие: чуть вминаются друг в друга
				if gap > 0.0:
					var n := d.normalized() if d.length_squared() > 0.0001 else Vector3.UP
					var m := pow(float(c["r"]) / r, 3.0)
					p += n * gap * 0.6 * m / (1.0 + m)
					c["p"] = (c["p"] as Vector3) - n * gap * 0.6 / (1.0 + m)
			p = _fr_off(p, hero[0], hero[1], r * 0.9 + 0.2, 0.8)
			a["p"] = _fr_in_bed(p, r, a["grip"] == 45.0, room)
	for b: Dictionary in bs:
		var v := ((b["p"] as Vector3) - (b["p0"] as Vector3)) / dt
		var was: Vector3 = b["v"]
		var hit := v - was
		if hit.length() > 0.05:      # упёрся: гасит скорость и не отлетает от того, что его вытолкнуло
			v = v.limit_length(was.length()) * (1.0 - 9.0 * dt)
		b["v"] = v
		_fr_bob(b, clampf(absf(hit.y) - 0.35, 0.0, 5.0) * 0.55 if was.y < -0.5 else 0.0)
		# поворот: пружинка к тому, как улёгся; толчки и качка его сбивают
		var want: Quaternion = Quaternion(Vector3.BACK, clampf(-_fr_push.x * 0.03, -0.5, 0.5)) * Quaternion(Vector3.RIGHT, clampf(-_fr_push.z * 0.025, -0.4, 0.4)) * (b["rest"] as Quaternion)
		var q: Quaternion = want * (b["turn"] as Quaternion).inverse()
		if q.w < 0.0:
			q = -q
		var spin: Vector3 = b["spin"]
		spin += (Vector3(q.x, q.y, q.z) * 2.0 * 70.0 - spin * 7.0) * dt
		spin += Vector3(hit.z, 0, -hit.x).limit_length(3.0) * 0.12
		b["spin"] = spin.limit_length(9.0)
		if spin.length() > 0.001:
			b["turn"] = (Quaternion(spin.normalized(), spin.length() * dt) * (b["turn"] as Quaternion)).normalized()

# вытолкнуть шар от палки a–b
func _fr_off(p: Vector3, a: Vector3, b: Vector3, r: float, k: float) -> Vector3:
	var c := Geometry3D.get_closest_point_to_segment(p, a, b)
	var d := p - c
	var l := d.length()
	return p if l >= r else p + (d / l if l > 0.001 else Vector3.BACK) * (r - l) * k

func _fr_in_bed(p: Vector3, r: float, in_seat: bool, room: Dictionary) -> Vector3:
	if in_seat:
		var s: Vector3 = room["seat"]
		p.y = maxf(p.y, s.y + r * 0.85)
		p.z = clampf(p.z, s.z - 0.5 + r * 0.7, s.z + 0.25)      # не дальше приборов и не сквозь спинку
		return p
	var bed: AABB = room["bed"]
	var a := bed.position
	var b := bed.end
	if p.x > a.x and p.x < b.x and p.z > a.z - 0.3 and p.z < b.z:
		p.y = maxf(p.y, a.y + r * 0.85)
	if bed.size.y > 0.05:      # на бортах лежат, перевесившись
		p = _fr_off(p, Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), r * 0.8, 0.7)
		p = _fr_off(p, Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), r * 0.8, 0.7)
		p = _fr_off(p, Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), r * 0.8, 0.7)
	# свешиваться можно, вываливаться под колёса и на водителя — нет
	p.x = clampf(p.x, a.x - r * 0.45, b.x + r * 0.45)
	p.z = clampf(p.z, a.z - 0.25 + r * 0.7, b.z + r * 0.6)
	p.y = maxf(p.y, a.y + r * 0.6)
	return p

func _fr_ride(delta: float) -> void:
	var room := _fr_room()
	if room.is_empty():
		return
	var xf := (room["xf"] as Transform3D).orthonormalized()
	room["xf"] = xf
	_fr_feel(xf, room["v"], delta)
	delta = _fr_dt if _live() else 0.0
	_fr_push = _fr_push.lerp(xf.basis.inverse() * _fr_acc, 1.0 - exp(-14.0 * delta))
	_fr_jolt = maxf(_fr_push.length(), _fr_jolt - 60.0 * delta)
	var g := xf.basis.inverse() * Vector3(0, -9.8, 0) + _fr_push * _crd().ride_shake
	var tower := not room.has("bed")
	# кто едет
	var on: Array = []      # сидящие, по порядку
	var bs: Array = []
	var fresh := false
	var top := 0.0
	for i in mini(_fr.size(), _fr_places()):
		var f: Dictionary = _fr[i]
		var lk: CreatureLook = f["node"]
		if f.has("roll"):
			continue
		if f.has("back"):      # выпал и догоняет
			f["back"] = float(f["back"]) + delta
			if lk.global_position.distance_to(xf.origin) > 7.0:
				if float(f["back"]) < 4.0:
					continue
				f["new"] = true      # не догнать: оказывается на месте
				_burst(lk.global_position + Vector3(0, 0.4, 0), Color(1.0, 1.0, 0.9), 5, 1.5)
			f.erase("back")
		if not f.has("sit"):
			f["ball"] = _fr_ball(f)
			f["sit"] = 0.0 if lk.global_position.distance_to(xf.origin) < FR_FAR and not f.has("new") else 1.0
			f["from"] = lk.global_transform
			f["wait"] = 0.12 * float(i)
			f["find"] = {}
			f["foe"] = {}
			f["drop"] = true
		f.erase("new")
		var b: Dictionary = f["ball"]
		_fr_home(b, on.size(), room, on.map(func(x: Dictionary) -> Dictionary: return x["ball"]))
		on.append(f)
		if float(f["sit"]) >= 1.0:
			if f.has("drop"):      # только что запрыгнул: падает на кучу сверху
				f.erase("drop")
				b["p"] = _fr_above(b, bs)
				b["v"] = Vector3(0, -1.5, 0)
				b["turn"] = b["rest"]
				b["p0"] = b["p"]
				b["turn0"] = b["turn"]
				b["hop"] = 0.35
				b["lean"] = Vector3(xf.basis.y.x, 0, xf.basis.y.z) * 0.8
				b["lean0"] = b["lean"]
				b["hop0"] = b["hop"]
				b["sway"] = Vector3.ZERO
				fresh = fresh or not f.has("hopped")
				f.erase("hopped")
			bs.append(b)
			top = maxf(top, (b["p"] as Vector3).y + float(b["r"]))
	# первый раз (загрузка, пульт на паузе) — сразу улёгшиеся
	_fr_part = minf(_fr_part + delta, FR_STEP * 6.0)
	var steps := int(_fr_part / FR_STEP + 0.001)
	_fr_part = maxf(0.0, _fr_part - float(steps) * FR_STEP)
	if fresh:
		steps = 120
	for n in steps if not bs.is_empty() else 0:
		if tower:
			_fr_tower(bs, room, xf.basis * _fr_push if not fresh else Vector3.ZERO)
		else:
			_fr_heap(bs, room, g if not fresh else Vector3(0, -9.8, 0))
	var part := _fr_part / FR_STEP
	if tower:
		_fr_stack(bs, xf, part)
	var fly := driving and is_instance_valid(car) and car.on_ground == 0 and car.sail == 0
	var was_air := _fr_air
	_fr_air = _fr_air + delta if fly else 0.0
	for i in on.size():
		var f: Dictionary = on[i]
		var lk: CreatureLook = f["node"]
		var b: Dictionary = f["ball"]
		_fr_always(f, delta)
		f["wait"] = float(f["wait"]) - delta
		var u := float(f["sit"])
		if u < 1.0:
			if float(f["wait"]) <= 0.0:
				u = minf(1.0, u + delta / FR_HOP)
				f["sit"] = u
				f["hopped"] = true
			b["p"] = _fr_above(b, bs)
			b["turn"] = b["rest"]
		var mid := b["p"] as Vector3
		var rot := b["turn"] as Quaternion
		if u >= 1.0 and not tower:      # между шагами — плавно
			mid = (b["p0"] as Vector3).lerp(mid, part)
			rot = (b["turn0"] as Quaternion).slerp(rot, part)
		var basis := xf.basis * Basis(rot)
		var to := Transform3D(basis.scaled_local(Vector3.ONE * float(b["k"])), xf * mid - basis * (b["mid"] as Vector3))
		if u < 1.0:
			var e := smoothstep(0.0, 1.0, u)
			var from: Transform3D = f["from"]
			var at := to.origin
			to = Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(basis.get_rotation_quaternion(), e)).scaled_local(Vector3.ONE * lerpf(1.0, b["k"], e)), from.origin.lerp(at, e) + Vector3(0, sin(u * PI) * 0.8, 0))
		lk.global_transform = to
		if _fr_air > 0.35 and lk.cheer <= 0.0:   # полетели!
			lk.cheer = 0.8
			if was_air <= 0.35:
				_cr_cry(f["def"], lk.global_position, -8.0, 1.25)
		# на героя поглядывает, в повороте смотрит туда же
		var t := fmod(_t + float(i) * 3.7, 11.0)
		lk.look_yaw = clampf(-float(b["yaw"]), -0.9, 0.9) if t < 5.0 else clampf(-_fr_push.x * 0.08, -0.7, 0.7)
		lk.sit(delta, u, tower, Vector3.ZERO, _fr_grab(on, i, room) if u >= 1.0 else [], b["flat"])
	var head: float = (room["hero"][1] as Vector3).y + 0.1
	var ek := 1.0 - exp(-3.0 * delta)
	_fr_up = lerpf(_fr_up, clampf(top - head, 0.0, 2.5) * (0.35 if tower else 1.0), ek)
	_fr_aside = lerpf(_fr_aside, minf(1.1, 0.5 + 0.2 * float(bs.size())) if tower and not bs.is_empty() else 0.0, ek)
	if delta > 0.0:
		_fr_spill(on, xf, delta)

# как качает: по тому, как за такт изменилась скорость. delta — время прошедших тактов, 0 — ни одного
func _fr_feel(xf: Transform3D, v: Vector3, delta: float) -> void:
	if delta <= 0.0:
		return
	var moved := _fr_at == Vector3.ZERO or xf.origin.distance_to(_fr_at) > v.length() * delta * 2.0 + 1.5   # сели или перенесло
	_fr_acc = Vector3.ZERO if moved else ((_fr_v - v) / delta).limit_length(45.0)
	if moved:
		_fr_push = Vector3.ZERO
		_fr_jolt = 0.0
	_fr_v = v
	_fr_at = xf.origin

# точка над кучей, откуда падать на своё место
func _fr_above(b: Dictionary, bs: Array) -> Vector3:
	var h: Vector3 = b["home"]
	if float(b["grip"]) == 11.0:
		for c: Dictionary in bs:
			var q: Vector3 = c["p"]
			if Vector2(q.x - h.x, q.z - h.z).length() < float(c["r"]) + float(b["r"]) * 0.6:
				h.y = maxf(h.y, q.y + (float(c["r"]) + float(b["r"])) * 0.9)
	return h

# за что держится: первый за спиной — за пояс героя, остальные — за ближайшего соседа. Две точки в мире
func _fr_grab(on: Array, i: int, room: Dictionary) -> Array:
	var xf: Transform3D = room["xf"]
	var b: Dictionary = on[i]["ball"]
	var p: Vector3 = b["p"]
	if room.has("bed") and i == 0:
		return []
	if i == 0:
		var h: Vector3 = room["hero"][0]
		var y := h.y + (0.5 if float(room["back"]) > h.y + 0.05 else 0.22)
		return [xf * Vector3(-0.16, y, h.z - 0.02), xf * Vector3(0.16, y, h.z - 0.02)]
	if not room.has("bed"):      # верхом на том, кто ниже
		var c: Dictionary = on[i - 1]["ball"]
		var hug := Basis(b["turn"] as Quaternion)
		var low := (c["p"] as Vector3) + hug.y * float(c["r"]) * 0.35 - hug.z * float(c["r"]) * 0.45
		return [xf * (low - hug.x * float(c["r"]) * 0.75), xf * (low + hug.x * float(c["r"]) * 0.75)] if float(on[i - 1]["sit"]) >= 1.0 else []
	var best := {}
	var who := ""
	var bd := 99.0
	for j in on.size():
		if j == i or float(on[j]["sit"]) < 1.0:
			continue
		var c: Dictionary = on[j]["ball"]
		var far := ((c["p"] as Vector3) - p).length() - float(c["r"])
		if on[j]["id"] == b.get("hug", ""):
			far -= 0.25     # не перехватывает без нужды
		if far < bd:
			bd = far
			best = c
			who = on[j]["id"]
	if best.is_empty():
		return []
	b["hug"] = who
	var to := (best["p"] as Vector3) - p
	var across := Basis(b["turn"] as Quaternion).x * float(best["r"]) * 0.5
	var at := (best["p"] as Vector3) - to.normalized() * float(best["r"]) * 0.75
	return [xf * (at - across), xf * (at + across)]

# сильно тряхнуло — верхний вылетает; перевернулись — вылетают все
func _fr_spill(on: Array, xf: Transform3D, delta: float) -> void:
	_fr_lost -= delta
	var over := xf.basis.y.y < 0.1
	var lim := _crd().ride_drop
	if lim <= 0.0 or not over and (_fr_jolt < lim or _fr_lost > 0.0):
		return
	var top := {}
	for i in range(0 if over else 1, on.size()):
		var f: Dictionary = on[i]
		if float(f["sit"]) >= 1.0 and (over or top.is_empty() or f["ball"]["p"].y > top["ball"]["p"].y):
			top = f
			if over:
				_fr_throw(f, xf)
	if not over and not top.is_empty():
		_fr_throw(top, xf)
		_fr_jolt = 0.0
		_fr_lost = 2.5

func _fr_throw(f: Dictionary, xf: Transform3D) -> void:
	var b: Dictionary = f["ball"]
	f.erase("sit")
	_fr.erase(f)
	_fr.append(f)      # вернётся наверх, а не в середину
	f["roll"] = 0.0
	f["at"] = xf * (b["p"] as Vector3)
	f["spd"] = _fr_v * 0.75 + xf.basis * ((b["v"] as Vector3) + Vector3(signf((b["p"] as Vector3).x) * 1.5, 0, 0.5)) + Vector3(0, 3.0, 0)
	f["rot"] = Quaternion(xf.basis) * (b["turn"] as Quaternion)
	(f["node"] as CreatureLook).stand()
	_cr_cry(f["def"], f["at"], -4.0, 1.35)

# кувыркается по земле, встаёт и бежит догонять
func _fr_roll(f: Dictionary, delta: float) -> void:
	var lk: CreatureLook = f["node"]
	var b: Dictionary = f["ball"]
	var r: float = b["r"]
	var v: Vector3 = f["spd"]
	var p: Vector3 = f["at"]
	f["roll"] = float(f["roll"]) + delta
	v.y -= 14.0 * delta
	var q := p + v * delta
	if not _fr_can(q):
		v = Vector3(-v.x * 0.3, v.y, -v.z * 0.3)
		q = p + v * delta
	var fl := _fr_floor(q).y + r * 0.9
	if q.y < fl:
		q.y = fl
		if v.y < -2.0:
			_burst(q - Vector3(0, r * 0.8, 0), Color(0.8, 0.75, 0.6), 5, 1.5)
		v = Vector3(v.x, maxf(0.0, -v.y * 0.4), v.z) * exp(-2.2 * delta)
	f["spd"] = v
	f["at"] = q
	var flat := Vector3(v.x, 0, v.z)
	var turn: Quaternion = f["rot"]
	if flat.length() > 0.2:
		turn = (Quaternion(Vector3.UP.cross(flat).normalized(), minf(14.0, flat.length() / r) * delta) * turn).normalized()
	var done := float(f["roll"]) > 1.3 or float(f["roll"]) > 0.6 and flat.length() < 2.0
	if float(f["roll"]) > 0.9 or done:      # на ноги
		turn = turn.slerp(Quaternion(Vector3.UP, atan2(-flat.x, -flat.z)), 1.0 - exp(-12.0 * delta))
	f["rot"] = turn
	var bs := Basis(turn)
	lk.global_transform = Transform3D(bs.scaled_local(Vector3.ONE * float(b["k"])), q - bs * (b["mid"] as Vector3))
	lk.sit(delta, 1.0, false, Vector3.ZERO, [], 0.0)
	if done and q.y < fl + 0.05:
		f.erase("roll")
		f["back"] = 0.0
		f["stuck"] = 0.0
		f["vel"] = flat
		lk.stand()
		lk.transform = Transform3D(Basis(Vector3.UP, atan2(-flat.x, -flat.z)), q - Vector3(0, r * 0.9, 0))

# приехали: спрыгивает на землю и бежит дальше сам. true — ещё в прыжке
func _fr_leave(f: Dictionary, i: int, delta: float) -> bool:
	var lk: CreatureLook = f["node"]
	if f.has("roll"):
		_fr_roll(f, delta)
		return true
	if not _fr_board():
		f.erase("back")
		_fr_up = 0.0
		_fr_aside = 0.0
	if f.has("sit"):
		f.erase("sit")
		f["out"] = 0.0
		f["from"] = lk.global_transform
		var p := _fr_spot(i)
		f["to"] = _fr_floor(p if _fr_can(p) else player.global_position)
		f["stuck"] = 0.0
		lk.stand()
		_fr_at = Vector3.ZERO
		_fr_v = Vector3.ZERO
	if not f.has("out"):
		return false
	f["out"] = float(f["out"]) + delta / FR_HOP
	var u := minf(1.0, float(f["out"]))
	var a: Transform3D = f["from"]
	var fw := -a.basis.z if absf(a.basis.z.normalized().y) < 0.8 else a.basis.y
	lk.scale = Vector3.ONE
	lk.rotation = Vector3(0, atan2(-fw.x, -fw.z), 0)
	lk.scale = Vector3.ONE * lerpf(a.basis.get_scale().x, 1.0, u)
	lk.position = a.origin.lerp(f["to"], u) + Vector3(0, sin(u * PI) * 0.7, 0)
	lk.step(delta, 1.0)
	if u >= 1.0:
		lk.scale = Vector3.ONE
		f.erase("out")
	return true
