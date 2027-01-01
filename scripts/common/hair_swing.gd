@tool
class_name HairSwing
extends Node3D
## ФИЗИКА ВОЛОС, шарфов, кос и хвостов: отстают на бегу, качаются при остановке и повороте, взлетают в прыжке, шевелятся от ветра.
## Настройки — config/anime.tres, группа «Волосы». Подходит любому скелету, где у пряди есть своя цепочка костей:
##   HairSwing.hang(скелет, [[корень, конец], …], {"head": кость, "neck": …, "chest": …, "hips": …, "arm_l": …, "arm_r": …})
## Звать, когда скелет уже в дереве: вне дерева симулятор молча остаётся неподвижным.
## Считает SpringBoneSimulator3D. Прядь живёт в системе, которая едет вместе с героем, а бег и ветер — это сила:
## так волосы не улетают горизонтально в машине и не рвутся, когда герой проснулся в другом месте.

const CALM := 2.4        # встречный воздух растёт всё медленнее, м/с: шаг и бег видно, на мотоцикле — не дыбом
const AIR := 13.0         # насколько воздух держит прядь, 1/с
const JOLT := 20.0       # толчок при резкой остановке не сильнее, м/с²
const PART := 0.75       # видна такая доля размаха
const BOB := 0.88        # какую долю тряски головы волосы не замечают: на бегу голова ходит вверх-вниз на треть метра
const JUMP := 2.5        # сдвиг за кадр больше этого — герой перенёсся, а не пробежал, м
const GAP := 0.004       # в покое между прядью и телом хотя бы столько, м

var _sk: Skeleton3D
var _sp: SpringBoneSimulator3D
var _list: Array = []         # [упругость м/с², затухание 1/с]
var _dt := 0.0                # под какую длину кадра настроены пряди
var _mean := 1.0 / 60.0
var _was := Vector3.INF
var _v := Vector3.ZERO        # скорость героя, сглаженная
var _air := Vector3.ZERO      # встречный воздух
var _t := 0.0
var _calm := 3
var _open := false            # под открытым небом — есть ветер
var _look_t := 0.0
var _wind := Vector3.ZERO
var _soft := -1.0          # сила ветра в окне создания героя; меньше нуля — мы не в нём
static var _ground: Resource

static func hang(sk: Skeleton3D, chains: Array, body := {}) -> HairSwing:
	if chains.is_empty():
		return null
	var h := HairSwing.new()
	h.name = "Hair"
	h._sk = sk
	h.top_level = true
	h.process_priority = 1000      # после всех, кто двигает героя
	sk.add_child(h)
	h._make(chains, body)
	return h

# ставит систему отсчёта прядей: место героя плюс почти вся тряска головы
class Pin extends SkeletonModifier3D:
	var who: Node3D
	var head := -1
	func _process_modification_with_delta(_delta: float) -> void:
		var sk := get_skeleton()
		var nod := Vector3.ZERO
		if head >= 0:      # от покоя головы, а не от земли: герой стал выше (ползунок «Рост») — для волос это не рывок вверх
			var at := sk.get_bone_global_rest(head).origin
			nod = at + (sk.get_bone_global_pose(head).origin - at) * BOB
		who.global_transform = Transform3D(Basis.IDENTITY, sk.global_position + sk.global_basis * nod)

# последний после симулятора: помнит, как пряди видны, и плавно уводит их от прежней модели к новой
class Ease extends SkeletonModifier3D:
	const LONG := 0.6
	var seen := {}      # кость → поворот на экране
	var from := {}
	var t := 0.0
	var on := false     # помнить нужно только в окне создания
	func _process_modification_with_delta(delta: float) -> void:
		var sk := get_skeleton()
		if not from.is_empty():
			t += delta
			var k := smoothstep(0.0, LONG, t)
			for b: String in from:
				var i := sk.find_bone(b)
				if i >= 0:
					sk.set_bone_pose_rotation(i, (from[b] as Quaternion).slerp(sk.get_bone_pose_rotation(i), k))
			if k >= 1.0:
				from = {}
		if on:
			for b: String in seen:
				seen[b] = sk.get_bone_pose_rotation(sk.find_bone(b))

var _ease: Ease

## герой пересобран с другой причёской: общие пряди (и шарф, хвост) продолжают с того же места, ветер — с той же волны
func take(h: HairSwing) -> void:
	for k: String in ["_was", "_v", "_air", "_t", "_wind", "_soft", "_open", "_look_t"]:
		set(k, h.get(k))
	if h._ease.on:
		for b: String in _ease.seen:
			if h._ease.seen.has(b):
				_ease.from[b] = h._ease.seen[b]
				_ease.seen[b] = h._ease.seen[b]
		_ease.on = true

## те же пряди, но голова или тело другого размера
func refit(body: Dictionary) -> void:
	_solid(body, _dots())

## настройку поменяли в пульте
static func retune(tree: SceneTree) -> void:
	for h: HairSwing in tree.get_nodes_in_group("hair_swing"):
		h._dt = 0.0

func _make(chains: Array, body: Dictionary) -> void:
	add_to_group("hair_swing")
	var sp := SpringBoneSimulator3D.new()
	sp.name = "Spring"
	var pin := Pin.new()       # раньше симулятора: ему нужна поза этого же кадра
	pin.name = "HairPin"
	pin.who = self
	pin.head = int(body.get("head", -1))
	_sk.add_child(pin)
	_sk.add_child(sp)
	_sp = sp
	sp.influence = PART
	# размеры костей меняются ползунками на ходу (VrmHero.change): симулятор по этому сигналу начинал бы волосы заново из покоя
	for c: Dictionary in _sk.get_signal_connection_list("rest_updated"):
		if (c["callable"] as Callable).get_object() == sp:
			_sk.rest_updated.disconnect(c["callable"])
	global_position = _sk.global_position
	_ease = Ease.new()
	_ease.name = "HairEase"
	_sk.add_child(_ease)
	sp.setting_count = chains.size()
	for i in chains.size():
		var root := _sk.find_bone(chains[i][0])
		var b := _sk.find_bone(chains[i][1])
		var n := 0
		var long := 0.0
		while root >= 0 and b >= 0 and b != root:
			_ease.seen[_sk.get_bone_name(b)] = _sk.get_bone_pose_rotation(b)
			long += _sk.get_bone_rest(b).origin.length()
			b = _sk.get_bone_parent(b)
			n += 1
		if n == 0:
			_list.append([])
			continue
		sp.set_root_bone_name(i, chains[i][0])
		sp.set_end_bone_name(i, chains[i][1])
		sp.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		sp.set_center_node(i, sp.get_path_to(self))
		sp.set_radius(i, 0.008)
		var w := TAU * remap(clampf(long, 0.06, 0.6), 0.06, 0.6, 4.0, 2.2)      # короткая прядь дрожит чаще длинной
		_list.append([w * w * lerpf(long / n, long, 0.35), w * 0.95])
		_ease.seen[chains[i][0]] = _sk.get_bone_pose_rotation(root)
	_ends = chains
	_solid(body, _dots())

var _ends: Array = []
var _balls := {}      # место → шар

# где в покое висят кости прядей
func _dots() -> PackedVector3Array:
	var o := PackedVector3Array()
	for c: Array in _ends:
		var root := _sk.find_bone(c[0])
		var b := _sk.find_bone(c[1])
		while root >= 0 and b >= 0 and b != root:
			o.append(_sk.get_bone_global_rest(b).origin)
			b = _sk.get_bone_parent(b)
	return o

# голова, шея, плечи и спина, сквозь которые волосы не проходят. Каждый шар — не больше, чем позволяет причёска в покое
func _solid(body: Dictionary, dots: PackedVector3Array) -> void:
	var at := func(k: String) -> Vector3: return _sk.get_bone_global_rest(body[k]).origin
	for c: Array in [["head", Vector3(0, 0.075, 0), 0.09], ["neck", Vector3(0, 0.02, 0), 0.05], ["arm_l", Vector3.ZERO, 0.055], ["arm_r", Vector3.ZERO, 0.055],
			["chest", Vector3.ZERO, 0.1, "neck"], ["hips", Vector3.ZERO, 0.11, "chest"]]:
		if int(body.get(c[0], -1)) < 0 or c.size() > 3 and int(body.get(c[3], -1)) < 0:
			continue
		var a: Vector3 = at.call(c[0]) + c[1]
		var b: Vector3 = at.call(c[3]) if c.size() > 3 else a
		var r: float = c[2]
		for p in dots:
			r = minf(r, p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)) - 0.008 - GAP)
		if r < 0.025:
			continue
		var k := _sk.global_basis.get_scale().x      # размеры шаров — в метрах мира, а кости уже с размером героя
		var s: SpringBoneCollision3D = _balls.get(c[0])
		var is_new := s == null
		if c.size() > 3:
			if is_new:
				s = SpringBoneCollisionCapsule3D.new()
			s.set("radius", r * k)
			s.set("height", (a.distance_to(b) + r * 2.0) * k)
		else:
			if is_new:
				s = SpringBoneCollisionSphere3D.new()
			s.set("radius", r * k)
		if is_new:
			_balls[c[0]] = s
			_sp.add_child(s)
		s.bone = body[c[0]]
		var inv := _sk.get_bone_global_rest(body[c[0]]).affine_inverse()
		s.position_offset = inv * ((a + b) * 0.5)
		if c.size() > 3:
			s.rotation_offset = inv.basis.get_rotation_quaternion() * Quaternion(Vector3.UP, (b - a).normalized())

func _process(delta: float) -> void:
	var c := AnimeBody.conf()
	_sp.active = c.hair and _sk.is_visible_in_tree()
	var p := _sk.global_position
	if not _sp.active or delta <= 0.0:
		_was = p
		_calm = 3
		return
	var step := p - _was
	_was = p
	if _calm > 0:      # только что оделся: пряди начинают из покоя, а не прилетают из начала мира
		_calm -= 1
		_sp.reset()
	if not step.is_finite() or step.length() > JUMP:
		step = _v * delta
	_v = _v.lerp(step / delta, 1.0 - exp(-delta / 0.06))      # шаг физики и кадр не совпадают — без сглаживания дрожит
	var fast := _v.length()
	var air := _v * (CALM / (fast + CALM))
	var push := (_air - air) / delta
	_air = air
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.7
		_look()
	_t += delta
	var gust := 0.45 + 0.35 * sin(_t * 0.9 + p.x * 0.1) + 0.3 * sin(_t * 2.3 + p.z * 0.13) + 0.12 * sin(_t * 5.3)
	_sp.external_force = (push.limit_length(JOLT) + (_wind * (c.hair_wind if _soft < 0.0 else _soft) * maxf(gust, 0.0) - air) * AIR) * delta
	_mean = lerpf(_mean, clampf(delta, 0.004, 0.05), 0.05)
	if _dt == 0.0 or absf(_mean / _dt - 1.0) > 0.15:
		_tune(c)

# упругость и затухание считаны под длину кадра: на 30 и на 60 кадрах волосы качаются одинаково
func _tune(c: AnimeDef) -> void:
	_dt = _mean
	for i in _list.size():
		if not _list[i].is_empty():
			_sp.set_stiffness(i, _list[i][0] * _dt / maxf(c.hair_soft, 0.1))
			_sp.set_drag(i, 1.0 - exp(-_list[i][1] * _dt))

# дует ли здесь: под открытым небом, туда же, куда клонится трава (config/ground.tres)
func _look() -> void:
	var g := get_tree().current_scene
	_open = g != null and g.get("surface") == true and not (g.has_method("_indoors") and g.call("_indoors", global_position))
	_soft = g.get("CFG").char_create_wind if g != null and g.get("scr") == "create" else -1.0
	_ease.on = _soft >= 0.0
	if _ground == null:
		_ground = load("res://config/ground.tres")
	var d := Vector2.from_angle(deg_to_rad(_ground.wind_turn)) * clampf(_ground.wind, 0.0, 1.0)
	_wind = Vector3(d.x, 0, d.y) if _open else Vector3.ZERO
