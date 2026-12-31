class_name HeroFall
extends RefCounted
## ГИБЕЛЬ ГЕРОЯ: вздрогнул от удара, подогнулись колени, осел на пятки, завалился на бок и затих.
## Позу ставит ProcRig вместо походки, пока fallen >= 0. Длительность — game_config «Смерть», death_fall_time.
## Землю под телом, стены и склоны учитывает игра: scripts/dungeon/12z3_death.gd (_death_fall).

# доли всего падения
const HIT := 0.13        # откинулся от удара
const KNEEL := 0.36      # колени на земле
const SAG := 0.58        # осел на пятки, упёрся рукой
const LAND := 0.86       # плечо на земле
const SIDE := 0.92       # куда ложится головой: на сколько вправо от «вперёд», рад
const LONG := 0.95       # сколько места в ту сторону занимает лежащий, м в росте модели

var rig: ProcRig
var limp := false        # за рулём или верхом: ноги на месте, тело валится на руль
var _snap: Array[Transform3D] = []   # поза, в которой застала гибель

func _init(r: ProcRig) -> void:
	rig = r

func begin() -> void:
	_snap.clear()
	for i in rig.skel.get_bone_count():
		_snap.append(rig.skel.get_bone_pose(i))

func end() -> void:
	_snap.clear()

## u — доля падения, 0…1
func apply(u: float) -> void:
	if _snap.is_empty():
		begin()
	if limp:
		_slump(u)
	else:
		_pose(u)
		_from_snap(smoothstep(0.0, HIT * 1.2, u))

func _from_snap(k: float) -> void:
	if k >= 1.0:
		return
	var sk := rig.skel
	for i in mini(_snap.size(), sk.get_bone_count()):
		sk.set_bone_pose_rotation(i, _snap[i].basis.orthonormalized().get_rotation_quaternion().slerp(sk.get_bone_pose_rotation(i), k))
		sk.set_bone_pose_position(i, _snap[i].origin.lerp(sk.get_bone_pose_position(i), k))

# значение по ключам [[доля, значение], …], между ними — плавно
func _key(keys: Array, u: float) -> Variant:
	if u <= float(keys[0][0]):
		return keys[0][1]
	for i in range(1, keys.size()):
		if u <= float(keys[i][0]):
			return lerp(keys[i - 1][1], keys[i][1], smoothstep(float(keys[i - 1][0]), float(keys[i][0]), u))
	return keys[-1][1]

func _pose(u: float) -> void:
	var sk := rig.skel
	var b := rig._b
	var fwd := Vector3(0, 0, 1.0 if rig.front_z else -1.0)
	var right := Vector3.RIGHT * fwd.z        # вокруг неё плюс — наклон вперёд
	sk.reset_bone_poses()
	rig._g.clear()
	var hips: int = b["hips"]
	if hips < 0 or rig._legs.is_empty():
		return
	var leg0: Dictionary = rig._legs[0]
	var l1 := sk.get_bone_rest(int(leg0["shin"])).origin.length()
	var l2 := sk.get_bone_rest(int(leg0["foot"])).origin.length()
	var hip0 := sk.get_bone_global_rest(hips).origin
	var ank := sk.get_bone_global_rest(int(leg0["foot"])).origin.y

	# колени подогнулись — сел на пятки — завалился на правый бок — затих
	var kneel := clampf(inverse_lerp(HIT * 0.7, KNEEL, u), 0.0, 1.0)
	kneel = kneel * kneel * (1.6 - 0.6 * kneel)                        # падает с разгоном
	var sag := smoothstep(KNEEL - 0.04, SAG, u)
	var tip := clampf(inverse_lerp(SAG - 0.06, LAND, u), 0.0, 1.0)
	tip = lerpf(tip * tip, smoothstep(0.0, 1.0, tip), 0.55)
	var late := smoothstep(SAG + 0.02, LAND + 0.07, u)                 # голова и руки доходят позже тела
	var thud := sin(clampf(inverse_lerp(KNEEL, KNEEL + 0.12, u), 0.0, 1.0) * PI)
	var hit := sin(clampf(u / (HIT * 2.0), 0.0, 1.0) * PI)

	# куда лёг: AXIS — от таза к голове, front — куда смотрит грудь (вбок и чуть в землю)
	var sd := Vector3(signf(sk.get_bone_global_rest(int(b["arm_r"])).origin.x) if int(b["arm_r"]) >= 0 else -1.0, 0, 0)
	var axis := (sd * sin(SIDE) + fwd * cos(SIDE)).normalized()
	var front := (fwd * sin(SIDE) - sd * cos(SIDE)).normalized()

	var knee := fwd * l2 * 0.93 + Vector3.UP * 0.075
	var at := knee + (-fwd * sin(0.42) + Vector3.UP * cos(0.42)) * l1
	var low := fwd * l2 * 0.14 + sd * 0.05 + Vector3.UP * (0.17 + l1 * 0.36)     # сидит на пятках
	var lie := fwd * l2 * 0.45 + sd * 0.24 + Vector3.UP * 0.135
	var hp := (hip0 - fwd * 0.05 * hit).lerp(at, kneel).lerp(low, sag).lerp(lie, tip)
	hp.y -= 0.02 * thud
	var q_hip := _q(Basis(right, -0.10 * hit + 0.12 * kneel)).slerp(_q(Basis(right, 0.22) * Basis(fwd, _lean(sd, fwd, 0.16))), sag).slerp(_q(_axes(axis + Vector3.UP * 0.05, front - Vector3.UP * 0.10)), tip)
	var q_ch := _q(Basis(right, -0.24 * hit + 0.42 * kneel + 0.08 * thud)).slerp(_q(Basis(right, 0.72) * Basis(fwd, _lean(sd, fwd, 0.30))), sag).slerp(_q(_axes(axis * 0.92 + front * 0.30 + Vector3.UP * 0.12, front - axis * 0.25 - Vector3.UP * 0.32)), tip)
	_put(hips, Basis(q_hip), hp)
	_put(b["spine"], Basis(q_ch))
	# голова: мотнулась назад, упала на грудь, легла виском на землю
	var hd: int = b["head"]
	if hd >= 0:
		var q_hd := _q(Basis(right, -0.42 * hit + 0.85 * kneel)).slerp(_q(Basis(right, 1.15) * Basis(fwd, _lean(sd, fwd, 0.25))), sag).slerp(_q(_axes(axis * 0.80 + front * 0.52 - Vector3.UP * 0.16, front - axis * 0.45 - Vector3.UP * 0.26)), late)
		_put(hd, Basis(q_hd))

	# руки обвисают; правая упирается в землю и подламывается, левая сползает вперёд
	for k: String in ["l", "r"]:
		var arm: int = b["arm_" + k]
		if arm < 0:
			continue
		var out := Vector3(signf(sk.get_bone_global_rest(arm).origin.x), 0, 0)
		var dn := -Vector3.UP
		var up: Vector3
		var fo: Vector3
		if k == "r":
			up = _key([[0.0, out * 0.15 + dn], [HIT, out * 0.6 + dn * 0.8 + fwd * 0.1], [KNEEL, out * 0.20 + dn + fwd * 0.05],
				[SAG - 0.03, out * 0.50 + dn + fwd * 0.12], [LAND, (axis * 0.55 + front * 0.8 + dn * 0.06)], [1.0, axis * 0.55 + front * 0.8 + dn * 0.05]], u)
			fo = _key([[0.0, dn + fwd * 0.2], [HIT, out * 0.4 + dn * 0.6 + fwd * 0.5], [KNEEL, dn + fwd * 0.18],
				[SAG - 0.03, out * 0.25 + dn + fwd * 0.15], [SAG + 0.12, out * 0.8 + dn * 0.35 + fwd * 0.6], [LAND, axis + front * 0.25 + dn * 0.03], [1.0, axis + front * 0.12 + dn * 0.03]], u)
		else:
			up = _key([[0.0, out * 0.15 + dn], [HIT, out * 0.55 + dn * 0.8 + fwd * 0.35], [KNEEL, out * 0.16 + dn + fwd * 0.10],
				[SAG, out * 0.05 + dn + fwd * 0.10], [LAND, front * 0.7 + dn * 0.45 - axis * 0.25], [1.0, front * 0.75 + dn * 0.62 - axis * 0.12]], u)
			fo = _key([[0.0, dn + fwd * 0.2], [HIT, out * 0.2 + dn * 0.5 + fwd * 0.8], [KNEEL, dn + fwd * 0.22],
				[SAG, dn + fwd * 0.30 - out * 0.1], [LAND, front * 0.6 + dn * 0.55 + axis * 0.2], [1.0, front * 0.75 + dn * 0.33 + axis * 0.6]], u)
		var fa: int = b["forearm_" + k]
		_point(arm, fa, up)
		_point(fa, sk.find_bone((rig.bone_forearm_l if k == "l" else rig.bone_forearm_r).replace("forearm", "hand")), fo)

	# ноги: ступни стоят, потом на носках; лежит с подогнутыми коленями, верхняя нога чуть впереди
	for leg: Dictionary in rig._legs:
		var fr := sk.get_bone_global_rest(int(leg["foot"])).origin
		var out := Vector3(signf(fr.x), 0, 0)
		var over := out.x != sd.x
		var to := Vector3(fr.x, lerpf(ank, 0.085, kneel), fr.z) + out * 0.03 * kneel
		var hip_at := rig._gp(int(leg["thigh"])).origin
		var bend := 0.95 if over else 0.60
		var end := hip_at + (front * bend - axis * 0.70).normalized() * l1 + (-front * (0.75 if over else 0.45) - axis * 0.80).normalized() * l2
		end.y = 0.10 if over else 0.06
		to = to.lerp(end, tip)
		var pole := (fwd + out * 0.18 * kneel).lerp(front - axis * 0.2 - Vector3.UP * (0.12 if over else 0.0), tip)
		rig._two_bone(int(leg["thigh"]), int(leg["shin"]), int(leg["foot"]), to, pole.normalized())
		# ступня: на носке, лёжа — продолжает голень
		var shin := rig._gp(int(leg["shin"])).origin
		var foot := rig._gp(int(leg["foot"])).origin
		var toe := (foot - shin).normalized()
		var q_ft := _q(Basis(right, 1.15 * kneel + 0.35 * sag)).slerp(_q(_axes(-toe + front * 0.6, front + toe * 0.9)), tip)
		rig._set_g(int(leg["foot"]), Transform3D(Basis(q_ft), foot))

# наклон в сторону sd как поворот вокруг fwd
func _lean(sd: Vector3, fwd: Vector3, a: float) -> float:
	return a * signf(fwd.cross(Vector3.UP).dot(sd))

func _q(m: Basis) -> Quaternion:
	return m.orthonormalized().get_rotation_quaternion()

# оси модели: up — к голове, front — куда смотрит
func _axes(up: Vector3, front: Vector3) -> Basis:
	var y := up.normalized()
	var z := front * (1.0 if rig.front_z else -1.0)
	z = (z - y * z.dot(y)).normalized()
	return Basis(y.cross(z), y, z)

# за рулём или верхом: обмяк и лёг вперёд, ноги где были
func _slump(u: float) -> void:
	var sk := rig.skel
	for i in mini(_snap.size(), sk.get_bone_count()):
		sk.set_bone_pose(i, _snap[i])
	var right := Vector3.RIGHT * (1.0 if rig.front_z else -1.0)
	var k := smoothstep(0.05, 0.75, u)
	var hit := sin(clampf(u / 0.25, 0.0, 1.0) * PI)
	for r: Array in [["spine", 0.62 * k - 0.15 * hit], ["head", 0.55 * k - 0.2 * hit]]:
		var i: int = rig._b[r[0]]
		if i >= 0:
			sk.set_bone_pose_rotation(i, Basis(right, float(r[1])).get_rotation_quaternion() * sk.get_bone_pose_rotation(i))

# поставить кость поворотом (и местом) в осях модели
func _put(i: int, basis: Basis, at := Vector3.INF) -> void:
	if i < 0:
		return
	var g := rig._gp(i)
	rig._set_g(i, Transform3D(basis * rig.skel.get_bone_global_rest(i).basis, g.origin if at == Vector3.INF else at))
	_fresh(i)

# направить кость туда, где должен быть следующий сустав
func _point(i: int, next: int, dir: Vector3) -> void:
	if i < 0:
		return
	var rest := rig.skel.get_bone_global_rest(i)
	var was := (rig.skel.get_bone_global_rest(next).origin - rest.origin).normalized() if next >= 0 else Vector3.DOWN
	rig._set_g(i, Transform3D(Basis(rig._arc(was, dir.normalized())) * rest.basis, rig._gp(i).origin))
	_fresh(i)

# у костей ниже места посчитаны по-старому: забыть
func _fresh(i: int) -> void:
	for c in rig.skel.get_bone_children(i):
		rig._g.erase(c)
		_fresh(c)
