class_name HeroFall
extends RefCounted
## ГИБЕЛЬ ГЕРОЯ: вздрогнул от удара, подломились колени — и дальше тело падает само, по физике.
## Начало (до BUCKLE с) ставит поза, потом тело — одиннадцать твёрдых частей на суставах (движок физики игры): вес, инерция, земля, камни, склон.
## Позу берёт ProcRig вместо походки, пока fallen >= 0. Зовёт игра: scripts/dungeon/12z3_death.gd (_death_fall).

const HIT := 0.13        # доля позы: откинулся от удара
const KNEEL := 0.36      # доля позы: колени были бы на земле
const DROP := 0.27       # на этой доле тело отпускают: ещё летит вниз

# части тела: кость, следующий сустав (докуда тянется), толщина, вес в кг
const PARTS := [
	["hips", "", 0.10, 13.0], ["spine", "head", 0.105, 22.0], ["head", "", 0.10, 5.0],
	["arm_l", "forearm_l", 0.042, 2.4], ["forearm_l", "", 0.038, 1.8], ["arm_r", "forearm_r", 0.042, 2.4], ["forearm_r", "", 0.038, 1.8],
	["thigh_l", "shin_l", 0.062, 8.0], ["shin_l", "foot_l", 0.05, 4.5], ["thigh_r", "shin_r", 0.062, 8.0], ["shin_r", "foot_r", 0.05, 4.5]]
# суставы: часть, к чему крепится, вид, середина сгиба вперёд, на сколько вокруг неё, скручивание, градусы
const JOINTS := [
	["spine", "hips", "cone", 14.0, 26.0, 18.0], ["head", "spine", "cone", 6.0, 38.0, 45.0],
	["arm_l", "spine", "cone", 40.0, 80.0, 40.0], ["arm_r", "spine", "cone", 40.0, 80.0, 40.0],
	["forearm_l", "arm_l", "hinge", 68.0, 66.0, 0.0], ["forearm_r", "arm_r", "hinge", 68.0, 66.0, 0.0],
	["thigh_l", "hips", "cone", 20.0, 36.0, 16.0], ["thigh_r", "hips", "cone", 20.0, 36.0, 16.0],
	["shin_l", "thigh_l", "hinge", -66.0, 64.0, 0.0], ["shin_r", "thigh_r", "hinge", -66.0, 64.0, 0.0]]

var rig: ProcRig
var limp := false        # за рулём или верхом: ноги на месте, тело валится на руль
var side := 1.0          # куда валится: 1 — на правый бок, −1 — на левый, 0 — на живот
var push := 1.0          # сила толчка
var carry := Vector3.ZERO   # с какой скоростью герой двигался, м/с
var wet := false         # в воде: тело медленно тонет
var skip: Array[RID] = []   # обо что тело не бьётся (капсула героя)
var body := {}           # роль → RigidBody3D, когда тело уже отпущено
var _joints: Array[RID] = []
var _box: Node3D
var _snap: Array[Transform3D] = []   # поза, в которой застала гибель
var _was := {}           # где были кости кадр назад: из этого скорость при передаче физике
var _was_t := 0.0

func _init(r: ProcRig) -> void:
	rig = r

func begin() -> void:
	_free()
	_was.clear()
	_was_t = 0.0
	_snap.clear()
	for i in rig.skel.get_bone_count():
		_snap.append(rig.skel.get_bone_pose(i))

func end() -> void:
	_free()
	_snap.clear()

func _free() -> void:
	for j in _joints:
		PhysicsServer3D.free_rid(j)
	_joints.clear()
	body.clear()
	if is_instance_valid(_box):
		_box.queue_free()
	_box = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for j in _joints:
			PhysicsServer3D.free_rid(j)

## t — секунд с гибели, buckle — за сколько подламываются колени
func apply(t: float, buckle: float) -> void:
	if _snap.is_empty():
		begin()
	if limp:
		_slump(clampf(t / 1.3, 0.0, 1.0))
		return
	if not body.is_empty():
		_follow()
		return
	var u := clampf(t / maxf(0.05, buckle), 0.0, 1.0) * DROP
	_pose(u)
	_from_snap(smoothstep(0.0, HIT * 1.2, u))
	if t >= buckle:
		_release(t - _was_t)
		return
	_was_t = t
	for r: Array in PARTS:
		_was[r[0]] = _world(int(rig._b[r[0]]))

## где сейчас грудь (в мире) — туда смотрит камера
func chest() -> Vector3:
	return (body["spine"] as Node3D).global_position if body.has("spine") else _world(int(rig._b["spine"])).origin

func _world(i: int) -> Transform3D:
	return (rig.skel.global_transform * rig.skel.get_bone_global_pose(i)).orthonormalized() if i >= 0 else Transform3D()

func _from_snap(k: float) -> void:
	if k >= 1.0:
		return
	var sk := rig.skel
	for i in mini(_snap.size(), sk.get_bone_count()):
		sk.set_bone_pose_rotation(i, _snap[i].basis.orthonormalized().get_rotation_quaternion().slerp(sk.get_bone_pose_rotation(i), k))
		sk.set_bone_pose_position(i, _snap[i].origin.lerp(sk.get_bone_pose_position(i), k))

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
	var kneel := clampf(inverse_lerp(HIT * 0.7, KNEEL, u), 0.0, 1.0)
	kneel = kneel * kneel * (1.6 - 0.6 * kneel)                        # падает с разгоном
	var hit := sin(clampf(u / (HIT * 2.0), 0.0, 1.0) * PI)
	var knee := fwd * l2 * 0.93 + Vector3.UP * 0.075
	var at := knee + (-fwd * sin(0.42) + Vector3.UP * cos(0.42)) * l1
	var sd := Vector3(-fwd.z * side, 0, 0)     # правая сторона героя
	var tilt := Basis()
	if side != 0.0:   # одна нога подломилась раньше: таз и плечи пошли вбок
		tilt = Basis(Vector3.UP.cross(sd).normalized(), 0.20 * kneel)
	_put(hips, tilt * Basis(right, -0.10 * hit + 0.12 * kneel), (hip0 - fwd * 0.05 * hit).lerp(at, kneel) + sd * 0.07 * kneel)
	_put(b["spine"], tilt * tilt * Basis(right, -0.24 * hit + (0.42 if side != 0.0 else 0.55) * kneel))
	if int(b["head"]) >= 0:
		_put(b["head"], tilt * tilt * Basis(right, -0.42 * hit + 0.85 * kneel))
	for k: String in ["l", "r"]:   # руки обвисают
		var arm: int = b["arm_" + k]
		if arm < 0:
			continue
		var out := Vector3(signf(sk.get_bone_global_rest(arm).origin.x), 0, 0)
		var dn := -Vector3.UP
		var l := k == "l"
		var fa: int = b["forearm_" + k]
		_point(arm, fa, _key([[0.0, out * 0.15 + dn], [HIT, out * 0.57 + dn * 0.8 + fwd * (0.35 if l else 0.1)], [KNEEL, out * 0.18 + dn + fwd * 0.08]], u))
		_point(fa, sk.find_bone((rig.bone_forearm_l if l else rig.bone_forearm_r).replace("forearm", "hand")),
			_key([[0.0, dn + fwd * 0.2], [HIT, out * 0.3 + dn * 0.55 + fwd * (0.8 if l else 0.5)], [KNEEL, dn + fwd * 0.2]], u))
	for leg: Dictionary in rig._legs:
		var fr := sk.get_bone_global_rest(int(leg["foot"])).origin
		var out := Vector3(signf(fr.x), 0, 0)
		rig._two_bone(int(leg["thigh"]), int(leg["shin"]), int(leg["foot"]), Vector3(fr.x, lerpf(ank, 0.085, kneel), fr.z) + out * 0.03 * kneel, (fwd + out * 0.18 * kneel).normalized())
		rig._set_g(int(leg["foot"]), Transform3D(Basis(right, 1.15 * kneel), rig._gp(int(leg["foot"])).origin))

# ───── ТЕЛО ПО ФИЗИКЕ ─────

# отпустить: каждая часть получает свой вес и ту скорость, с какой двигалась
func _release(dt: float) -> void:
	var sk := rig.skel
	var sc := maxf(sk.global_transform.basis.get_scale().y, 0.001)
	var fz := 1.0 if rig.front_z else -1.0
	var space := rig.global_transform.basis.orthonormalized()
	var fwd := space * Vector3(0, 0, fz)
	var to := (space * Vector3(-fz * side, 0, 0) * 1.0 + fwd * 0.35).normalized() if side != 0.0 else fwd
	to = to.rotated(Vector3.UP, randf_range(-0.3, 0.3))   # каждый раз немного иначе
	var twist := randf_range(0.8, 1.8) * (1.0 if randf() < 0.5 else -1.0)
	_box = Node3D.new()
	_box.name = "HeroBody"
	_box.top_level = true
	rig.get_parent().get_parent().add_child(_box)
	_box.global_transform = Transform3D()
	for r: Array in PARTS:
		var i: int = rig._b[r[0]]
		if i < 0:
			continue
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = float(r[3])
		rb.continuous_cd = true
		rb.linear_damp = 0.05 if not wet else 4.0
		rb.angular_damp = 1.6 if not wet else 4.0
		rb.gravity_scale = 1.15 if not wet else 0.12
		var pm := PhysicsMaterial.new()
		pm.friction = 0.9
		pm.bounce = 0.04
		rb.physics_material_override = pm
		var c := CollisionShape3D.new()
		var rad := float(r[2]) * sc
		var g0 := sk.get_bone_global_rest(i).origin
		if String(r[0]) == "hips":   # таз и грудь — лежачие капсулы: на боку не катаются
			c.shape = _pill(rad, 0.30 * sc)
			c.rotation.z = PI * 0.5
		elif String(r[0]) == "spine":
			var hh := sk.get_bone_global_rest(int(rig._b["head"])).origin.y - g0.y if int(rig._b["head"]) >= 0 else 0.44
			var bx := BoxShape3D.new()
			bx.size = Vector3(0.30, hh * 0.86, 0.17) * sc
			c.shape = bx
			c.position.y = hh * 0.46 * sc
		elif String(r[0]) == "head":
			c.shape = SphereShape3D.new()
			(c.shape as SphereShape3D).radius = rad * 1.05
			c.position.y = 0.11 * sc
		else:
			var end := Vector3(0, -0.27, 0)
			var nx: int = rig._b[r[1]] if r[1] != "" else -1
			if nx >= 0:
				end = sk.get_bone_global_rest(nx).origin - g0
			c.shape = _pill(rad, end.length() * sc + rad)
			c.position = end * 0.5 * sc
		rb.add_child(c)
		_box.add_child(rb)
		var now := _world(i)
		rb.global_transform = now
		for x in skip:
			PhysicsServer3D.body_add_collision_exception(rb.get_rid(), x)
		var v := carry
		if _was.has(r[0]) and dt > 0.001:
			var old: Transform3D = _was[r[0]]
			v += (now.origin - old.origin) / dt
			var dq := (now.basis * old.basis.inverse()).get_rotation_quaternion()
			rb.angular_velocity = dq.get_axis() * dq.get_angle() / dt if dq.get_angle() > 0.0001 else Vector3.ZERO
		# толчок: верх тела идёт быстрее ног — валится, а не оседает
		v += to * push * clampf((now.origin.y - rig.global_position.y) / (0.6 * sc), 0.0, 1.0)
		rb.linear_velocity = v.limit_length(9.0)
		if side == 0.0 and (r[0] == "spine" or r[0] == "hips"):   # на живот — вполоборота, а не доской
			rb.angular_velocity += Vector3.UP * twist + fwd * twist * 0.8
		body[r[0]] = rb
	for r: Array in JOINTS:
		if body.has(r[0]) and body.has(r[1]):
			_join(r, sc, fz)

func _pill(r: float, h: float) -> CapsuleShape3D:
	var c := CapsuleShape3D.new()
	c.radius = r
	c.height = maxf(h, r * 2.05)
	return c

# сустав. Углы отсчитываются от прямой стойки, середина сгиба сдвинута: колено не гнётся вперёд, локоть — назад
func _join(r: Array, sc: float, fz: float) -> void:
	var sk := rig.skel
	var a := body[r[1]] as RigidBody3D
	var b := body[r[0]] as RigidBody3D
	var at := (sk.get_bone_global_rest(int(rig._b[r[0]])).origin - sk.get_bone_global_rest(int(rig._b[r[1]])).origin) * sc
	var up: bool = r[0] == "spine" or r[0] == "head"
	var mid := Basis(Vector3.RIGHT, deg_to_rad(float(r[3])) * fz * (1.0 if up else -1.0))
	var j := PhysicsServer3D.joint_create()
	if r[2] == "hinge":   # ось шарнира — Z сустава: поперёк тела
		var f := Basis(Vector3.UP, Vector3(0, 0, 1), Vector3.RIGHT)
		PhysicsServer3D.joint_make_hinge(j, a.get_rid(), Transform3D(mid * f, at), b.get_rid(), Transform3D(f, Vector3.ZERO))
		PhysicsServer3D.hinge_joint_set_flag(j, PhysicsServer3D.HINGE_JOINT_FLAG_USE_LIMIT, true)
		PhysicsServer3D.hinge_joint_set_param(j, PhysicsServer3D.HINGE_JOINT_LIMIT_LOWER, -deg_to_rad(float(r[4])))
		PhysicsServer3D.hinge_joint_set_param(j, PhysicsServer3D.HINGE_JOINT_LIMIT_UPPER, deg_to_rad(float(r[4])))
	else:                 # ось скручивания — X сустава: вдоль кости
		var x := Vector3.UP if up else Vector3.DOWN
		var f := Basis(x, x.cross(Vector3.RIGHT) * -1.0, Vector3.RIGHT)
		f.y = f.z.cross(f.x)
		PhysicsServer3D.joint_make_cone_twist(j, a.get_rid(), Transform3D(mid * f, at), b.get_rid(), Transform3D(f, Vector3.ZERO))
		PhysicsServer3D.cone_twist_joint_set_param(j, PhysicsServer3D.CONE_TWIST_JOINT_SWING_SPAN, deg_to_rad(float(r[4])))
		PhysicsServer3D.cone_twist_joint_set_param(j, PhysicsServer3D.CONE_TWIST_JOINT_TWIST_SPAN, deg_to_rad(float(r[5])))
	PhysicsServer3D.joint_disable_collisions_between_bodies(j, true)
	_joints.append(j)

# кости — по телам
func _follow() -> void:
	var sk := rig.skel
	var inv := sk.global_transform.affine_inverse()
	rig._g.clear()
	for r: Array in PARTS:
		if not body.has(r[0]):
			continue
		var i: int = rig._b[r[0]]
		var xf := inv * (body[r[0]] as Node3D).global_transform
		rig._set_g(i, Transform3D(xf.basis.orthonormalized(), xf.origin if r[0] == "hips" else rig._gp(i).origin))
		_fresh(i)

# значение по ключам [[доля, значение], …], между ними — плавно
func _key(keys: Array, u: float) -> Variant:
	if u <= float(keys[0][0]):
		return keys[0][1]
	for i in range(1, keys.size()):
		if u <= float(keys[i][0]):
			return lerp(keys[i - 1][1], keys[i][1], smoothstep(float(keys[i - 1][0]), float(keys[i][0]), u))
	return keys[-1][1]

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
