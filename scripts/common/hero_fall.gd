class_name HeroFall
extends RefCounted
## ГИБЕЛЬ ГЕРОЯ: вздрогнул от удара, подогнулись колени, повалился вперёд на грудь и затих.
## Позу ставит ProcRig вместо походки, пока fallen >= 0. Длительность — game_config «Смерть», death_fall_time.
## Землю под телом, стены и склоны учитывает игра: scripts/dungeon/12z3_death.gd (_death_fall).

# доли всего падения
const HIT := 0.13        # откинулся от удара
const KNEEL := 0.46      # колени на земле
const LAND := 0.80       # грудь на земле
const LONG := 1.55       # сколько места впереди занимает лежащий, м в росте модели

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
	var sgn := 1.0 if rig.front_z else -1.0
	var fwd := Vector3(0, 0, sgn)
	var right := Vector3.RIGHT * sgn          # вокруг неё плюс — наклон вперёд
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

	# таз: подогнулись колени — вниз и вперёд, дальше едет по дуге вокруг коленей до земли
	var kneel := clampf(inverse_lerp(HIT * 0.7, KNEEL, u), 0.0, 1.0)
	kneel = kneel * kneel * (1.6 - 0.6 * kneel)                        # падает с разгоном
	var tip := clampf(inverse_lerp(KNEEL - 0.05, LAND, u), 0.0, 1.0)
	tip = tip * tip * (0.55 + 0.45 * tip)
	var rest := clampf(inverse_lerp(LAND, 1.0, u), 0.0, 1.0)
	var jolt := sin(rest * PI) * (1.0 - rest)                          # отдача от земли
	var thud := sin(clampf(inverse_lerp(KNEEL, KNEEL + 0.14, u), 0.0, 1.0) * PI)   # колени ударились
	var hit := sin(clampf(u / (HIT * 2.0), 0.0, 1.0) * PI)
	var knee := fwd * l2 * 0.93 + Vector3(0, 0.075, 0)
	var phi := lerpf(-0.42, acos(clampf(0.035 / l1, 0.0, 1.0)), tip)   # наклон бедра от вертикали
	var at := knee + (fwd * sin(phi) + Vector3.UP * cos(phi)) * l1
	var hp := (hip0 - fwd * 0.05 * hit).lerp(at, kneel)
	hp.y += 0.025 * jolt - 0.02 * thud * (1.0 - tip)
	var roll: float = _key([[HIT, 0.0], [KNEEL, 0.10], [LAND, 0.16], [1.0, 0.10]], u)     # на одно плечо
	var turn: float = _key([[HIT, 0.0], [KNEEL, -0.16], [LAND, 0.10], [1.0, 0.10]], u)
	var flat := PI * 0.5
	var p_hip := lerpf(-0.10 * hit + 0.12 * kneel, flat, tip)
	# грудь: от удара назад, на коленях обмякла вперёд, потом летит к земле раньше таза
	var lead := sin(tip * PI) * 0.28
	var p_ch: float = -0.24 * hit + lerpf(0.42 * kneel + 0.10 * thud, flat - 0.02 - 0.07 * jolt, tip) + lead
	p_ch = minf(p_ch, flat + 0.05)
	_put(hips, Basis(Vector3.UP, turn) * Basis(right, p_hip) * Basis(fwd, roll * 0.5), hp)
	var body := Basis(Vector3.UP, turn * 1.6) * Basis(right, p_ch) * Basis(fwd, roll)
	_put(b["spine"], body)
	# голова: мотнулась назад, упала на грудь, на земле лежит щекой
	var hd: int = b["head"]
	if hd >= 0:
		var p_hd: float = -0.42 * hit + lerpf(0.85 * kneel, flat - 0.10 - 0.16 * jolt, tip) - sin(tip * PI) * 0.25
		var cheek := smoothstep(0.35, 1.0, tip) * 1.25
		_put(hd, Basis(Vector3.UP, turn) * Basis(right, p_hd) * Basis(Vector3.UP, -cheek) * Basis(fwd, 0.12 * kneel * (1.0 - tip)))

	# руки обвисают, левая слабо тянется вперёд и ложится у головы, правая остаётся вдоль тела
	for sd: String in ["l", "r"]:
		var arm: int = b["arm_" + sd]
		if arm < 0:
			continue
		var out := Vector3(signf(sk.get_bone_global_rest(arm).origin.x), 0, 0)
		var up: Vector3
		var fo: Vector3
		if sd == "l":
			up = _key([[0.0, out * 0.15 - Vector3.UP], [HIT, out * 0.55 - Vector3.UP * 0.8 + fwd * 0.35], [KNEEL, out * 0.16 - Vector3.UP + fwd * 0.10],
				[0.66, out * 0.45 - Vector3.UP * 0.7 + fwd * 0.75], [LAND, out * 0.85 - Vector3.UP * 0.10 + fwd * 0.55], [1.0, out * 0.86 - Vector3.UP * 0.13 + fwd * 0.50]], u)
			fo = _key([[0.0, -Vector3.UP + fwd * 0.2], [HIT, out * 0.2 - Vector3.UP * 0.5 + fwd * 0.8], [KNEEL, -Vector3.UP + fwd * 0.22],
				[0.66, -Vector3.UP * 0.45 + fwd], [LAND, fwd - out * 0.25 - Vector3.UP * 0.05], [1.0, fwd - out * 0.32 - Vector3.UP * 0.09]], u)
		else:
			up = _key([[0.0, out * 0.15 - Vector3.UP], [HIT, out * 0.6 - Vector3.UP * 0.8 + fwd * 0.1], [KNEEL, out * 0.20 - Vector3.UP + fwd * 0.05],
				[0.66, out * 0.4 - Vector3.UP - fwd * 0.25], [LAND, out * 0.55 - Vector3.UP * 0.12 - fwd * 0.75], [1.0, out * 0.50 - Vector3.UP * 0.16 - fwd * 0.80]], u)
			fo = _key([[0.0, -Vector3.UP + fwd * 0.2], [HIT, out * 0.4 - Vector3.UP * 0.6 + fwd * 0.5], [KNEEL, -Vector3.UP + fwd * 0.18],
				[0.66, -Vector3.UP - fwd * 0.1], [LAND, out * 0.1 - Vector3.UP * 0.05 - fwd], [1.0, out * 0.02 - Vector3.UP * 0.08 - fwd]], u)
		_point(arm, b["forearm_" + sd], up)
		_point(b["forearm_" + sd], sk.find_bone(rig.bone_forearm_l.replace("forearm", "hand") if sd == "l" else rig.bone_forearm_r.replace("forearm", "hand")), fo)

	# ноги: ступни стоят, потом на носках, на земле — вытянуты; правая чуть подогнута в сторону
	for leg: Dictionary in rig._legs:
		var fr := sk.get_bone_global_rest(int(leg["foot"])).origin
		var out := Vector3(signf(fr.x), 0, 0)
		var bent := String(leg["side"]) == "r"
		var to := Vector3(fr.x, lerpf(ank, 0.085, kneel), fr.z) + out * 0.03 * kneel
		if bent:
			to += (fwd * 0.17 + out * 0.10) * tip
		else:
			to += (-fwd * 0.03 + out * 0.05) * tip
		var pole := fwd.lerp((fwd * 0.4 - Vector3.UP * 0.2 + out * (1.6 if bent else 0.25)), tip) + out * 0.18 * kneel
		rig._two_bone(int(leg["thigh"]), int(leg["shin"]), int(leg["foot"]), to, pole.normalized())
		var toe := lerpf(1.15 * kneel, 2.45, tip)
		rig._set_g(int(leg["foot"]), Transform3D(Basis(Vector3.UP, (0.35 if bent else -0.15) * out.x * tip) * Basis(right, toe), rig._gp(int(leg["foot"])).origin))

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
