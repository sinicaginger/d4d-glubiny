extends "res://scripts/dungeon/12n2_friends.gd"
# ДРУЗЬЯ ЕДУТ С ТОБОЙ: в машине — на сиденьях (трое), на мотоцикле и птице — сзади (двое), держась за героя и друг за друга.
# Кто не поместился, бежит рядом (12n2_friends.gd).
# Садятся и слезают прыжком. Позу и лапки делает CreatureLook.sit(). Настройки — config/creatures.tres → «Друзья едут с тобой».

const FR_HOP := 0.45        # прыжок на место, с
const FR_FAR := 14.0        # кто дальше — просто оказывается на месте

var _fr_v := Vector3.ZERO   # скорость того, на чём едем: по ней качает и радует
var _fr_at := Vector3.ZERO
var _fr_push := Vector3.ZERO
var _fr_acc := Vector3.ZERO
var _fr_air := 0.0

func _fr_board() -> bool:
	return (driving or riding) and _crd().ride

# на чём едем: [где стоит, места (не больше, чем есть; n — сколько желающих): {at — где сидит, w, d — сколько места вширь и вдоль, hold — [левая, правая] точки, за что держаться, moto}]
func _fr_seats(n: int) -> Array:
	var out: Array = []
	if driving:
		if car_look == null or not is_instance_valid(car_look):
			return []
		var load_h := 0.0
		if is_instance_valid(_dlv_node) and car_look.is_ancestor_of(_dlv_node):
			for c: Dictionary in _cargos():
				load_h += _cargo_def(c).size.y
		var xf := car_look.global_transform
		if car_look is MotoLook:
			return [xf, _fr_row(xf.affine_inverse() * (car_look.rider()["hips"] as Vector3), n, 0.5, car_look.cargo_at().y + load_h if load_h > 0.0 else 0.0)]
		# рядом с водителем, остальные сзади; если там груз — верхом на нём
		out.append({"at": Vector3(-car_look.seat().x, 0.74, 0.12), "w": 0.66, "d": 0.8})
		var back := mini(n, 3) - 1
		var y := car_look.cargo_at().y + load_h if load_h > 0.0 and not _car_def().roof else 0.8
		for i in back:
			out.append({"at": Vector3((float(i) - float(back - 1) * 0.5) * (1.1 / float(back)), y, 1.02), "w": minf(0.66, 1.2 / float(back)), "d": 0.75})
		return [xf, out]
	if not is_instance_valid(mount_node):
		return []
	var mx := Transform3D(Basis(Vector3.UP, player.rotation.y), mount_node.global_position)
	var r := _mount_rider()
	return [mx, _fr_row(mx.affine_inverse() * (r["hips"] as Vector3) if not r.is_empty() else Vector3(0, 1.2, 0.05), n, 0.5, 0.0)]

# друг за другом за спиной: первый держится за пояс героя, второй — за первого. Верхом на грузе выше: за плечи
func _fr_row(hips: Vector3, n: int, step: float, on_load: float) -> Array:
	var out: Array = []
	for i in mini(n, 2):
		out.append({"at": Vector3(0, maxf(hips.y - 0.02, on_load), hips.z + 0.44 + step * float(i)), "w": 0.72, "d": step * 1.3, "row": true, "ahead": i - 1})
	var y := hips.y + (0.5 if on_load > hips.y else 0.22)
	if n > 0:
		out[0]["hold"] = [Vector3(-0.16, y, hips.z - 0.02), Vector3(0.16, y, hips.z - 0.02)]
	return out

func _fr_ride(delta: float) -> void:
	var q := _fr_seats(_fr.size())
	if q.is_empty():
		return
	var xf := (q[0] as Transform3D).orthonormalized()
	var seats: Array = q[1]
	# как качает: ускорение в осях машины, плавно. Скорость берём у самой физики: если мерить её по кадрам, при неровных кадрах всех дёргает
	var v: Vector3 = car.linear_velocity if driving else player.velocity
	if delta > 0.0:      # прошли такты физики
		_fr_acc = (xf.basis.inverse() * ((v - _fr_v) / delta)).limit_length(25.0) if _fr_at != Vector3.ZERO and xf.origin.distance_to(_fr_at) < 6.0 else Vector3.ZERO
		_fr_v = v
		_fr_at = xf.origin
		delta = _fr_dt
	elif _live():
		delta = _fr_dt
	_fr_push = _fr_push.lerp(_fr_acc, 1.0 - exp(-5.0 * delta))
	var fly := driving and is_instance_valid(car) and car.on_ground == 0 and car.sail == 0
	var was_air := _fr_air
	_fr_air = _fr_air + delta if fly else 0.0
	for i in mini(_fr.size(), seats.size()):
		var f: Dictionary = _fr[i]
		var s: Dictionary = seats[i]
		var lk: CreatureLook = f["node"]
		_fr_always(f, delta)
		var k := lk.fit(s["w"], s["d"], _crd().ride_tall)
		var at: Vector3 = s["at"]
		var hold: Array = s.get("hold", [])
		if not s.has("row"):   # маленьких в машине подсаживаем повыше, чтобы видели дорогу
			at.y += clampf(1.45 - at.y - lk.sit_top_at(k), 0.0, 0.22)
		if int(s.get("ahead", -1)) >= 0:
			var a: Dictionary = seats[int(s["ahead"])]
			var al: CreatureLook = _fr[int(s["ahead"])]["node"]
			var half := al.sit_half()
			hold = [Vector3(-half.x, half.y, half.z) + (a["pos"] as Vector3), Vector3(half.x, half.y, half.z) + (a["pos"] as Vector3)]
		s["pos"] = at
		if not f.has("sit"):
			f["sit"] = 0.0 if lk.global_position.distance_to(xf * at) < FR_FAR and not f.has("new") else 1.0
			f["from"] = lk.global_transform
			f["wait"] = 0.12 * float(i)
			f["find"] = {}
			f["foe"] = {}
		f.erase("new")
		f["wait"] = float(f["wait"]) - delta
		if float(f["wait"]) <= 0.0:
			f["sit"] = minf(1.0, float(f["sit"]) + delta / FR_HOP)
		var u := float(f["sit"])
		var to := Transform3D(xf.basis.scaled_local(Vector3.ONE * k), xf * at)
		if u < 1.0:
			var e := smoothstep(0.0, 1.0, u)
			to = Transform3D((f["from"] as Transform3D).basis.get_rotation_quaternion().slerp(xf.basis.get_rotation_quaternion(), e), Vector3.ZERO).scaled_local(Vector3.ONE * lerpf(1.0, k, e))
			to.origin = (f["from"] as Transform3D).origin.lerp(xf * at, e) + Vector3(0, sin(u * PI) * 0.8, 0)
		lk.global_transform = to
		if _fr_air > 0.35 and lk.cheer <= 0.0:   # полетели!
			lk.cheer = 0.8
			if was_air <= 0.35:
				_cr_cry(f["def"], lk.global_position, -8.0, 1.25)
		var g: Array = []
		if u >= 1.0:
			for p: Vector3 in hold:
				g.append(xf * p)
		# на героя поглядывает, в повороте смотрит туда же
		var t := fmod(_t + float(i) * 3.7, 11.0)
		lk.look_yaw = (0.9 if at.x > 0.1 else (-0.9 if at.x < -0.1 else 0.0)) if t < 3.0 else clampf(-_fr_push.x * 0.08, -0.7, 0.7)
		lk.sit(delta, u, bool(s.get("row", false)), _fr_push, g)

# приехали: спрыгивает на землю и бежит дальше сам. true — ещё в прыжке
func _fr_leave(f: Dictionary, i: int, delta: float) -> bool:
	var lk: CreatureLook = f["node"]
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
	var fw := -a.basis.z
	lk.scale = Vector3.ONE
	lk.rotation = Vector3(0, atan2(-fw.x, -fw.z), 0)
	lk.scale = Vector3.ONE * lerpf(a.basis.get_scale().x, 1.0, u)
	lk.position = a.origin.lerp(f["to"], u) + Vector3(0, sin(u * PI) * 0.7, 0)
	lk.step(delta, 1.0)
	if u >= 1.0:
		lk.scale = Vector3.ONE
		f.erase("out")
	return true
