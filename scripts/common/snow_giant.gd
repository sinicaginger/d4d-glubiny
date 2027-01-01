class_name SnowGiant
extends Node3D
# Гороступ (config/snow_giant.tres): тело из кубиков, четыре ноги ставят ступни сами — по земле, а не по расписанию.
# Живёт в мире 12n9e_snow_giant.gd: тот говорит, куда идти и пора ли лечь (go, rest), здесь — только шаг, поза и спина, на которой можно стоять.

signal step(at: Vector3)          # ступня встала на землю

const HIP := Vector3(2.0, 6.2, 2.7)     # где начинается нога у взрослого в 10 м, вправо и вперёд
const LEG := 3.6                        # длина одной половины ноги
const UP := 7.0                         # на какой высоте середина тела, когда идёт
const DOWN := 1.75                      # и когда лёг

var ground: Callable                    # func(x, z) -> высота земли
var k := 1.0                            # во сколько раз меньше взрослого в 10 м
var yaw := 0.0
var speed := 0.0
var lie := 0.0                          # 0 — стоит, 1 — лежит
var back: AnimatableBody3D
var _feet: Array[Dictionary] = []       # at, from, to, t (0..1 — в воздухе, −1 — стоит)
var _hull: Node3D
var _head: Node3D
var _legs: Array = []
var _t := 0.0
var _lids: Array[Node3D] = []

func build(d: SnowGiantDef, size: float, seed_: int) -> void:
	k = d.tall / 10.0 * size
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	_t = rng.randf() * 20.0
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.vertex_color_is_srgb = true
	mt.roughness = 1.0
	var cols := [Color.BLACK, d.fur, d.fur_light, d.horn, d.snow, Color(0.13, 0.25, 0.25), Color(0.3, 0.22, 0.17)]
	var v := 0.25
	_hull = Node3D.new()
	add_child(_hull)
	# тело-холм: спина горбом, длинная шерсть свисает юбкой
	var g := VoxGrid.new()
	g.setup(6.5, 11.0, 4.5, v)
	g.blob(Vector3(0, 0.6, 0), Vector3(2.7, 2.5, 4.6), 1)
	g.blob(Vector3(0, 1.5, 0.9), Vector3(2.4, 2.4, 2.9), 1)
	g.blob(Vector3(0, 1.0, -2.2), Vector3(2.3, 2.1, 2.5), 1)
	for i in 46:
		var a := TAU * i / 46.0 + rng.randf_range(-0.05, 0.05)
		var at := Vector3(cos(a) * 2.45, rng.randf_range(-0.6, 0.4), sin(a) * 4.2)
		g.line(at, at + Vector3(cos(a) * 0.12, -rng.randf_range(1.2, 2.5), 0), 0.34, 0.16, 1 if rng.randf() < 0.65 else 2)
	# снег на спине: всё, что сверху
	for z in range(-19, 20):
		for x in range(-12, 13):
			var c := g.cell(Vector3(x * v, 0, z * v))
			var tp := g.top(c.x, c.z)
			if tp < 0:
				continue
			var p := g.pos(c.x, tp, c.z)
			if p.y > 2.35 + sin(p.x * 1.9) * 0.25 + cos(p.z * 1.4) * 0.3:
				for q in rng.randi_range(1, 2):
					g.vset(c.x, tp + 1 - q, c.z, 4)
				if (p - Vector3(0, 0, 0.5)).length() < 4.6:
					g.vset(c.x, tp + 1, c.z, 4)
	for i in d.firs if size > 0.7 else mini(d.firs, 1):
		var z := [1.9, -1.6, -0.1, 3.0, -3.0, 0.9][i] as float
		var x := [-0.7, 0.6, -1.2, 0.6, -0.4, 1.2][i] as float
		var c := g.cell(Vector3(x, 0, z))
		var foot := g.pos(c.x, maxi(0, g.top(c.x, c.z)), c.z)
		var h := rng.randf_range(2.0, 3.2)
		g.line(foot, foot + Vector3.UP * h * 0.5, 0.18, 0.12, 6)
		for r in 4:
			var y := h * (0.28 + r * 0.2)
			g.blob(foot + Vector3(0, y, 0), Vector3(1.0 - r * 0.24, 0.3, 1.0 - r * 0.24), 5, true)
			g.blob(foot + Vector3(0, y + 0.22, 0), Vector3(0.75 - r * 0.2, 0.14, 0.75 - r * 0.2), 4, true)
	g.line(Vector3(0, 0.8, -4.3), Vector3(0, -1.3, -5.2), 0.4, 0.2, 2)
	_put(_hull, AnimeBuild.grid(g, cols, mt, 0.1, false, true), Vector3.ZERO)
	# голова: низко, под шерстяной чёлкой; рога загнуты вперёд полумесяцем
	_head = Node3D.new()
	_head.position = Vector3(0, 0.7, 4.0)
	_hull.add_child(_head)
	var hg := VoxGrid.new()
	hg.setup(4.5, 5.0, 4.0, v)
	hg.blob(Vector3(0, 0, 0.4), Vector3(1.4, 1.35, 1.5), 1)
	hg.blob(Vector3(0, -0.7, 1.6), Vector3(0.95, 1.0, 1.15), 2)
	hg.blob(Vector3(0, -1.15, 2.4), Vector3(0.7, 0.6, 0.6), 2)
	hg.blob(Vector3(0, -0.95, 2.95), Vector3(0.45, 0.25, 0.2), 3, true)
	for i in 13:
		var x := -1.2 + i * 0.2
		hg.line(Vector3(x, 1.05 - absf(x) * 0.3, 0.9), Vector3(x * 1.12, -0.1 - rng.randf() * 0.35 - (0.0 if absf(x) > 0.75 else -0.15), 1.75 - absf(x) * 0.25), 0.26, 0.14, 2)
	for i in 5:
		hg.line(Vector3(-0.5 + i * 0.25, -1.5, 1.7), Vector3(-0.42 + i * 0.21, -2.5 - rng.randf() * 0.6, 1.9), 0.2, 0.12, 2)
	for s: float in [-1.0, 1.0]:
		var pts: Array[Vector3] = [Vector3(1.1, 0.7, 0.1), Vector3(2.3, 1.2, 0.1), Vector3(3.1, 0.7, 0.9), Vector3(3.1, 0.3, 2.1), Vector3(2.5, 0.6, 2.9)]
		for i in 4:
			hg.line(pts[i] * Vector3(s, 1, 1), pts[i + 1] * Vector3(s, 1, 1), 0.46 - i * 0.1, 0.38 - i * 0.1, 3)
		hg.line(Vector3(1.2 * s, 0.3, 0.1), Vector3(2.1 * s, -0.4, -0.1), 0.34, 0.2, 1)
	_put(_head, AnimeBuild.grid(hg, cols, mt, 0.1, false, true), Vector3.ZERO)
	var em := StandardMaterial3D.new()
	em.albedo_color = d.eyes
	em.emission_enabled = true
	em.emission = d.eyes
	em.emission_energy_multiplier = 0.9
	for s: float in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = AnimeBuild.small(Vector3(0.14, 0.4, 0.44), 0.12)
		eye.material_override = em
		eye.position = Vector3(1.0 * s, -0.42, 1.75)
		eye.rotation.y = 0.25 * s
		_head.add_child(eye)
		_lids.append(eye)
	# ноги: бедро в шерсти и голень с копытом, каждая — от сустава вниз
	for i in 4:
		var a := VoxGrid.new()
		a.setup(1.2, 1.0, LEG + 0.6, v)
		a.line(Vector3(0, 0, 0), Vector3(0, -LEG, 0), 0.95, 0.6, 1)
		for q in 9:
			var an := TAU * q / 9.0
			a.line(Vector3(cos(an) * 0.7, -1.3, sin(an) * 0.7), Vector3(cos(an) * 0.75, -2.6 - rng.randf(), sin(an) * 0.75), 0.22, 0.12, 2 if q % 3 == 0 else 1)
		var b := VoxGrid.new()
		b.setup(1.2, 1.0, LEG + 0.6, v)
		b.line(Vector3(0, 0, 0), Vector3(0, -LEG + 0.5, 0), 0.6, 0.55, 1)
		b.line(Vector3(0, -LEG + 0.75, 0), Vector3(0, -LEG + 0.1, 0), 0.75, 0.85, 3, true)
		b.line(Vector3(0, -LEG + 1.3, 0), Vector3(0, -LEG + 0.95, 0), 0.7, 0.8, 2, true)
		var up := Node3D.new()
		var lo := Node3D.new()
		add_child(up)
		add_child(lo)
		_put(up, AnimeBuild.grid(a, cols, mt, 0.1, false, true), Vector3.ZERO)
		_put(lo, AnimeBuild.grid(b, cols, mt, 0.1, false, true), Vector3.ZERO)
		_legs.append([up, lo])
	# твёрдое: спина-горб, бока и голова. На ней стоят, её не толкают
	back = AnimatableBody3D.new()
	back.sync_to_physics = false
	add_child(back)
	for q: Array in [[Vector3(0, 0.2, 0.0), Vector3(4.6, 3.6, 7.6)], [Vector3(0, 1.75, 0.2), Vector3(3.4, 2.7, 5.2)], [Vector3(0, 0.2, 5.0), Vector3(2.2, 2.2, 2.6)]]:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = (q[1] as Vector3) * k
		cs.shape = bx
		cs.position = (q[0] as Vector3) * k
		back.add_child(cs)

func _put(to: Node3D, m: Mesh, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = at
	to.add_child(mi)

func _hip(i: int) -> Vector3:
	return Vector3(HIP.x * (-1.0 if i % 2 == 0 else 1.0), 0.0, HIP.z * (1.0 if i < 2 else -1.0)) * k

func _side(i: int, ahead: float) -> Vector3:
	var h := _hip(i)
	h.x *= lerpf(1.12, 1.0, lie)
	h.z += ahead
	var w := position + h.rotated(Vector3.UP, yaw)
	return Vector3(w.x, float(ground.call(w.x, w.z)), w.z)

# поставить на место разом
func stand(p: Vector3, turn: float, lying: bool) -> void:
	yaw = turn
	lie = 1.0 if lying else 0.0
	position = Vector3(p.x, float(ground.call(p.x, p.z)), p.z)
	_feet.clear()
	for i in 4:
		var f := _side(i, 0.0)
		_feet.append({"at": f, "from": f, "to": f, "t": -1.0})
	_pose(0.0)

# идти к go; rest — пора лечь
func live(delta: float, go: Vector3, walk: float, rest: bool) -> void:
	_t += delta
	var to := Vector3(go.x - position.x, 0, go.z - position.z)
	var want := 0.0
	lie = move_toward(lie, 1.0 if rest and speed < 0.05 else 0.0, delta / 5.0)
	if not rest and lie < 0.02 and to.length() > 1.0:
		var ang := angle_difference(yaw, atan2(to.x, to.z))
		yaw += clampf(ang, -1.0, 1.0) * delta * 0.35 / maxf(0.4, k)
		want = walk * clampf(1.2 - absf(ang) * 0.9, 0.15, 1.0)
	speed = move_toward(speed, want, delta * 0.8)
	var fw := Vector3(sin(yaw), 0, cos(yaw))
	position += fw * speed * delta
	# ступни: идёт та, что отстала сильнее, и её пара накрест; другая пара стоит
	var stride := (1.5 + speed * 0.75) * k
	var air := [false, false]
	for i in 4:
		air[_pair(i)] = air[_pair(i)] or float(_feet[i]["t"]) >= 0.0
	var worst := -1
	var wd := (0.28 if speed > 0.1 else 0.2) * stride
	for i in 4:
		var f := _feet[i]
		if float(f["t"]) >= 0.0:
			f["t"] = float(f["t"]) + delta / clampf(stride / maxf(0.8, speed * 2.6), 0.45 * sqrt(k), 1.5)
			if float(f["t"]) >= 1.0:
				f["t"] = -1.0
				f["at"] = f["to"]
				step.emit(f["at"])
			continue
		var far := (_side(i, 0.0) - (f["at"] as Vector3)).length()
		if far > wd:
			wd = far
			worst = i
	if worst >= 0 and not air[1 - _pair(worst)]:
		for i in 4:
			if _pair(i) == _pair(worst) and float(_feet[i]["t"]) < 0.0:
				_feet[i]["from"] = _feet[i]["at"]
				_feet[i]["to"] = _side(i, stride * 0.45 if speed > 0.1 else 0.0)
				_feet[i]["t"] = 0.0
	_pose(delta)

func _pair(i: int) -> int:
	return 0 if i == 0 or i == 3 else 1

func _pose(delta: float) -> void:
	var low := 0.0
	var side := 0.0
	var pitch := 0.0
	for i in 4:
		var f := _feet[i]
		var t := float(f["t"])
		var at: Vector3 = f["at"]
		if t >= 0.0:
			var e := smoothstep(0.0, 1.0, t)
			at = (f["from"] as Vector3).lerp(f["to"], e) + Vector3.UP * sin(t * PI) * 1.1 * k * (1.0 - lie * 0.7)
		f["now"] = at
		var y: float = (f["to"] as Vector3).y if t >= 0.0 else at.y
		low += y * 0.25
		side += y * (1.0 if i % 2 == 0 else -1.0) * 0.25
		pitch += y * (1.0 if i < 2 else -1.0) * 0.25
	var breath := sin(_t * (1.1 if lie < 0.5 else 0.7))
	var sway := sin(_t * 1.3 * maxf(0.3, speed)) * 0.03 * clampf(speed, 0.0, 1.0)
	var base := low + lerpf(UP, DOWN, smoothstep(0.0, 1.0, lie)) * k + breath * 0.07 * k
	position.y = lerpf(position.y, low, minf(1.0, delta * 2.0) if delta > 0.0 else 1.0)
	var y0 := base if delta <= 0.0 else lerpf(_hull.position.y + position.y, base, minf(1.0, delta * 2.5))
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, clampf(-pitch / (HIP.z * k), -0.3, 0.3)) * Basis(Vector3.BACK, clampf(-side / (HIP.x * k), -0.25, 0.25) + sway)
	_hull.transform = Transform3D(b.scaled(Vector3.ONE * k), Vector3(0, y0 - position.y, 0))
	back.global_transform = Transform3D(b, Vector3(position.x, y0, position.z))
	_head.rotation = Vector3(0.1 + lie * 0.32 + sin(_t * 0.5) * 0.06, sin(_t * 0.31) * 0.28 * (1.0 - lie), 0)
	_head.position.y = 0.7 - lie * 0.55
	var shut := clampf(lie * 1.6 - 0.5, 0.0, 0.92)
	if fmod(_t, 5.3) < 0.16:
		shut = 0.9
	for e in _lids:
		e.scale.y = 1.0 - shut
	# бедро и голень: стоя колени наружу, лёжа — под живот, и ноги поджаты
	for i in 4:
		var hip := position + Vector3(0, y0 - position.y, 0) + b * (_hip(i) + Vector3(0, -0.4 * k, 0))
		var foot: Vector3 = _feet[i]["now"] + Vector3.UP * 0.12 * k
		var ln := LEG * k
		var d := foot - hip
		var far := clampf(d.length(), 0.3 * k, ln * 1.995)
		var ax := d.normalized()
		var bend := (b.z * (0.7 if i < 2 else -0.7) + b.x * (-0.5 if i % 2 == 0 else 0.5)).lerp(b.z * (-1.0 if i < 2 else 1.0), smoothstep(0.1, 0.5, lie))
		bend = (bend - ax * bend.dot(ax)).normalized()
		var knee := hip + ax * far * 0.5 + bend * sqrt(maxf(0.0, ln * ln - far * far * 0.25))
		_limb(_legs[i][0], hip, knee, b.z)
		_limb(_legs[i][1], knee, hip + ax * far, b.z)

func _limb(n: Node3D, from: Vector3, to: Vector3, front: Vector3) -> void:
	var y := (from - to).normalized()
	var x := y.cross(front).normalized()
	n.transform = Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * k), from - position)

# как далеко точка от его бока, м (0 — вплотную или сверху)
func reach(p: Vector3) -> float:
	var q := (p - Vector3(position.x, p.y, position.z)).rotated(Vector3.UP, -yaw)
	return Vector2(maxf(0.0, absf(q.x) - 2.5 * k), maxf(0.0, absf(q.z - 0.5 * k) - 5.0 * k)).length()
