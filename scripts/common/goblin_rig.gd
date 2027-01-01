@tool
class_name GoblinRig
extends Node3D
## ГОБЛИН В АНИМЕ-СТИЛЕ (config/anime.tres → goblins): одно тело на скелете вместо отдельных лап. Двигается записанными движениями, как аниме-герой:
## стоит в полуприседе, идёт и бежит, рубит так, что клинок проходит цель ровно в миг удара, стреляет из лука, вздрагивает.
## Фигуры собирает tools/goblins/bake.gd → models/anime/goblins. Движения — animations/hero_motion.res и goblin_motion.res (MotionLib).
## Игра зовёт step() вместо MobModel.animate; кто вместо какого врага — FORMS, у обычных их по две: стая не из близнецов.

const DIR := "res://models/anime/goblins/"
const FORMS := {"thief": ["thief", "thief_b"], "archer": ["archer", "archer_b"], "thief_big": ["thief_big"], "archer_big": ["archer_big"]}
const TALL := {"thief": 1.44, "archer": 1.47, "thief_big": 1.80, "archer_big": 1.74}      # рост, м: герой 1.7
const N := MotionLib.N
# удар: [клип, верх замаха, миг попадания, где кончить, с]. Замах растянут на всё время замаха врага, сам удар — в своей скорости
const CUTS := [["cut_down", 0.37, 0.43, 0.80], ["cut_a", 0.185, 0.245, 0.80], ["cut_c", 0.60, 0.665, 1.10], ["cut_b", 0.205, 0.26, 0.85]]
const SOFT := 0.16          # за сколько секунд поза перетекает в новую

static var _kit := {}       # имя → сетка; только главный поток
static var _skins := {}     # имя → Skin
static var _mats := {}
static var _hero: MotionLib
static var _own: MotionLib

var id := ""                # thief, archer, thief_big…
var form := ""              # какая из фигур
var left := -1.0            # сколько осталось до удара, с — ставит 10_enemies.gd в замахе; −1 — неизвестно
var total := 0.6            # весь замах, с
var hurt := false           # ошеломлён или только что получил
var sk: Skeleton3D
var skin: MeshInstance3D
var bow := false

var _t := -1.0
var _walk := 0.0            # доля круга шагов
var _idle := 0.0
var _st := ""               # что делает
var _in := 0.0              # сколько уже
var _cut := 0
var _go := 0.0              # скорость, сглаженная
var _q: Array[Quaternion] = []
var _a: Array[Quaternion] = []
var _b: Array[Quaternion] = []
var _was: Array[Quaternion] = []
var _hip := Vector3.ZERO
var _hip_was := Vector3.ZERO
var _sway := [0.0, 0.0, 0.0, 0.0]      # уши и хвост: отклонение и скорость
var _yaw := INF
var _own_mat: Array = [null, null]
var _was_done := false      # поза уже перетекла: удар продолжает замах без остановки

func _ready() -> void:
	if sk == null:
		dress(randi() % 1000)

static func has(d: EnemyDef) -> bool:
	return d != null and FORMS.has(d.id) and AnimeBody.conf().goblins and AnimeMob.record == null and ResourceLoader.exists(DIR + String(FORMS[d.id][0]) + ".res")

## всё, что берётся с диска и видеокарты: звать из главного потока, пока не станет true
static func fetch(nm: String) -> bool:
	for f: String in (FORMS[nm] as Array) + FORMS.get(nm + "_big", []):      # вожак нужен сразу вслед за простым
		for p: String in [DIR + f + ".res", DIR + f + "_c.png", DIR + f + "_m.png"]:
			if ResourceLoader.has_cached(p) or _kit.has(f):
				continue
			match ResourceLoader.load_threaded_get_status(p):
				ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
					if ResourceLoader.load_threaded_request(p) == OK:
						return false
				ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					return false
		_take(f)
		for p: String in [DIR + f + ".res", DIR + f + "_c.png", DIR + f + "_m.png"]:
			if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED:
				ResourceLoader.load_threaded_get(p)
	return true

static func _take(f: String) -> void:
	if _hero == null:
		_hero = load("res://animations/hero_motion.res")
		_own = load("res://animations/goblin_motion.res")
	if _kit.has(f):
		return
	var m: Mesh = load(DIR + f + ".res")
	_kit[f] = m
	var s := Skin.new()
	var j: PackedVector3Array = m.get_meta("joints")
	for i in j.size():
		s.add_bind(i, Transform3D(Basis.IDENTITY, -j[i]))
	_skins[f] = s
	_mats[f] = _material(f, false)

static func _material(f: String, fade: bool) -> ShaderMaterial:
	var c := AnimeBody.conf()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/goblin_fade.gdshader" if fade else "res://shaders/goblin.gdshader")
	m.set_shader_parameter("tex", load(DIR + f + "_c.png"))
	m.set_shader_parameter("mask", load(DIR + f + "_m.png"))
	m.set_shader_parameter("cut", 0.5)
	m.set_shader_parameter("look", c.look)
	m.set_shader_parameter("rim", c.rim)
	m.set_shader_parameter("soft", c.soft)
	m.set_shader_parameter("lift", 0.15)      # тёмная кожа в тени не проваливается в черноту
	return m

static func forget() -> void:
	_mats.clear()
	_kit.clear()
	_skins.clear()

static func make(nm: String, tall := 0.0) -> GoblinRig:
	var g := GoblinRig.new()
	g.name = "Mob3D"
	g.id = nm
	g.set_meta("shape", "goblin")
	g.set_meta("goblin", nm)
	g.set_meta("tall", tall if tall > 0.0 else float(TALL[nm]))
	return g

## какая из фигур: n — любое число
func dress(n: int) -> void:
	if id == "":      # копия узла (duplicate) помнит только метки
		id = get_meta("goblin")
	var l: Array = FORMS[id]
	form = l[posmod(n, l.size())]
	_take(form)
	bow = id.begins_with("archer")
	if sk != null:
		remove_child(sk)
		sk.free()
	sk = Skeleton3D.new()
	sk.name = "Bones"
	var j: PackedVector3Array = (_kit[form] as Mesh).get_meta("joints")
	for i in j.size():
		sk.add_bone(MotionLib.ROLES[i] if i < N else ["earL", "earR", "tail"][i - N])
		var up: int = MotionLib.PARENT[i] if i < N else 5
		if up >= 0:
			sk.set_bone_parent(i, up)
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, j[i] - (j[up] if up >= 0 else Vector3.ZERO)))
	sk.reset_bone_poses()
	sk.scale = Vector3.ONE * float(get_meta("tall"))
	skin = MeshInstance3D.new()
	skin.name = "Body"
	skin.mesh = _kit[form]
	skin.skin = _skins[form]
	skin.set_surface_override_material(0, _mats[form])
	skin.extra_cull_margin = 0.4
	sk.add_child(skin)
	add_child(sk)
	skin.skeleton = NodePath("..")
	for l2: Array in [_q, _a, _b, _was]:
		l2.resize(N)
		l2.fill(Quaternion.IDENTITY)
	_idle = float(posmod(n * 37, 100)) * 0.03
	_cut = posmod(n, CUTS.size())
	step(0.0, 0.0, 0.0)

## вспышка от удара, таяние: md — каким цветом умножить. Белый — как обычно
func tint(md: Color) -> void:
	if md.is_equal_approx(Color.WHITE):
		skin.material_override = null
		return
	var k := int(md.a < 0.99)
	if _own_mat[k] == null:
		_own_mat[k] = _material(form, k == 1)
	var m: ShaderMaterial = _own_mat[k]
	var red := md.r > 0.8 and md.g < 0.6      # удар: умножением тёмно-синего красным не сделать — ещё и светится
	m.set_shader_parameter("mod", Color(2.6, 0.8, 0.75, md.a) if red else md)
	m.set_shader_parameter("glow", 0.3 if red else 0.0)
	skin.material_override = m

## половина ширины плеч с руками, м
func body() -> float:
	return float(get_meta("tall")) * 0.2

# ───── движение ─────

## spd — скорость, м/с; att — 0 спокоен, до 0.99 замах, 1 ударил и отходит; t — время
func step(spd: float, att: float, t: float) -> void:
	if sk == null:
		dress(0)
		return
	var dt := clampf(t - _t, 0.0, 0.1) if _t >= 0.0 else 0.0
	_t = t
	position.y = 0.0
	_go = lerpf(_go, spd, 1.0 - exp(-dt * 9.0))
	var st := "walk"
	if att >= 1.0 and _st in ["draw", "raise"] or _st == "loose" and _in < 0.45 or _st == "chop" and _in < float(CUTS[_cut][3]) - float(CUTS[_cut][2]):
		st = "loose" if bow else "chop"
	elif att > 0.0 and att < 1.0:
		st = "draw" if bow else "raise"
	elif hurt:
		st = "hurt"
	if st != _st:
		if st == "raise":
			_cut = (_cut + 1) % CUTS.size()
		if not (_st == "raise" and st == "chop") and not (_st == "draw" and st == "loose"):
			for i in N:
				_was[i] = _q[i]
			_hip_was = _hip
			_in = 0.0 if _st != "" else 9.0
		else:
			_in = 0.0
			_was_done = true
		_st = st
	_in += dt
	_idle += dt
	_legs(dt)
	match st:
		"raise", "chop":
			var c: Array = CUTS[_cut]
			var at: float = minf(float(c[2]) + _in, c[3])
			if st == "raise":
				var rush: float = c[2] - c[1]
				var u := clampf((total - left) / maxf(total - rush, 0.05), 0.0, 1.0)
				at = float(c[1]) * u * (2.0 - u)
				if left < 0.0:
					at = float(c[1]) * minf(_in / 0.35, 1.0)
				elif left < rush:
					at = float(c[2]) - left
			var hip := _hero.sample(c[0], at, _a)
			var run := smoothstep(0.5, 1.8, _go)      # на ходу рубит от пояса
			for i in N:
				if i == 0 or i >= 14:
					_b[i] = _a[i].slerp(_b[i], run)
				else:
					_b[i] = _a[i]
			_hip = hip.lerp(_hip, run)
			# замахивается всем телом, а смотрит на цель
			var g := _b[0] * _b[1] * _b[2] * _b[3] * _b[4]
			_b[5] = _b[5].slerp(g.inverse() * Quaternion(Vector3.RIGHT, 0.10), 0.72)
		"draw", "loose":
			_archer(_in if st == "draw" else 1.0, 0.0 if st == "draw" else clampf(_in / 0.45, 0.0, 1.0))
		"hurt":
			_own.sample("hurt", minf(_in, 0.3), _a)
			for i in range(1, 14):
				_b[i] = _a[i]
	# своя осанка: спина дугой, голова вперёд, локти в стороны
	if st == "walk" or st == "hurt":
		var run := smoothstep(0.4, 2.5, _go)
		_b[2] = _b[2] * Quaternion(Vector3.RIGHT, 0.10)
		_b[3] = _b[3] * Quaternion(Vector3.RIGHT, 0.06 + 0.08 * run)
		_b[4] = _b[4] * Quaternion(Vector3.RIGHT, 0.06)
		_b[5] = _b[5] * Quaternion(Vector3.RIGHT, -0.34 - 0.10 * run) * Quaternion(Vector3.UP, sin(_idle * 0.7) * 0.22 * (1.0 - run))
	var k := 1.0 if _was_done and st in ["chop", "loose"] else smoothstep(0.0, SOFT, _in)
	for i in N:
		_q[i] = _was[i].slerp(_b[i], k) if k < 1.0 else _b[i]
		sk.set_bone_pose_rotation(i, _q[i])
	var h := _hip_was.lerp(_hip, k)
	var r := sk.get_bone_rest(0).origin
	sk.set_bone_pose_position(0, r + h * r.y)
	_loose(dt)

# ноги и общий фон: стойка ↔ шаг ↔ бег. Круг шагов один, длина шага следует за скоростью
func _legs(dt: float) -> void:
	_was_done = false if _in > SOFT else _was_done
	var hipm := sk.get_bone_rest(0).origin.y * sk.scale.y
	var v := _go / maxf(hipm, 0.1)            # в ростах ноги за секунду
	var w: Dictionary = _hero.clips["walk"]
	var j: Dictionary = _hero.clips["jog"]
	var fast := smoothstep(1.2, 4.2, v)
	var lw := _hero.length("walk")
	var lj := _hero.length("jog")
	var stride := lerpf(float(w["speed"]) * lw, float(j["speed"]) * lj, fast)
	_walk = fposmod(_walk + dt * clampf(v / maxf(stride, 0.1), 0.0, 2.6), 1.0)
	var go := smoothstep(0.08, 0.45, v)
	var h := _own.sample("lurk" if not bow else "ready", _idle, _b)
	if not bow:      # не такой глубокий присед
		var h0 := _hero.sample("idle", _idle, _a)
		for i in N:
			_b[i] = _a[i].slerp(_b[i], 0.42)
		h = h0.lerp(h, 0.42)
	if go > 0.0:
		var h1 := _hero.sample("walk", fposmod(_walk - float(w["foot"]), 1.0) * lw, _a)
		for i in N:
			_b[i] = _b[i].slerp(_a[i], go)
		h = h.lerp(h1, go)
		if fast > 0.0:
			var h2 := _hero.sample("jog", fposmod(_walk - float(j["foot"]), 1.0) * lj, _a)
			for i in N:
				_b[i] = _b[i].slerp(_a[i], fast)
			h = h.lerp(h2, fast)
	_hip = h

# лук: боком к цели, левая рука вытянута, правая тянет тетиву к щеке; после выстрела отлетает назад. Считается от поворотов в осях модели
func _archer(pull: float, rel: float) -> void:
	var k := smoothstep(0.0, 0.35, pull)
	var turn := -1.05 * k
	_b[0] = Quaternion(Vector3.UP, turn * 0.35) * _b[0]
	_b[1] = Quaternion(Vector3.UP, turn * 0.25)
	_b[2] = Quaternion(Vector3.UP, turn * 0.25)
	_b[3] = Quaternion(Vector3.UP, turn * 0.15)
	_b[6] = Quaternion.IDENTITY
	_b[10] = Quaternion.IDENTITY
	var g := _b[0] * _b[1] * _b[2] * _b[3]
	var up := Quaternion.IDENTITY
	_b[4] = (g.inverse() * up).slerp(Quaternion.IDENTITY, 0.5)
	_b[5] = (g * _b[4]).inverse() * Quaternion(Vector3.RIGHT, 0.06)
	# левая: «вбок» (+x) → вперёд (+z), большой палец вверх
	var aim := Basis(Vector3(0, 0.02, 1).normalized(), Vector3(1, 0, 0), Vector3(0, 1, 0)).get_rotation_quaternion()
	aim = Basis(Vector3(0.10, 0.0, 1).normalized(), Vector3(-1, 0, 0.10).normalized(), Vector3(0.10, 0.0, 1).normalized().cross(Vector3(-1, 0, 0.10).normalized())).orthonormalized().get_rotation_quaternion()
	var down := Quaternion(Vector3.BACK, -1.25)
	_b[7] = g.inverse() * down.slerp(aim, k)
	_b[8] = Quaternion(Vector3.UP, -0.06)
	_b[9] = Quaternion.IDENTITY
	# правая: локоть назад и вбок, предплечье вперёд к щеке
	var draw := smoothstep(0.15, 0.75, pull) * (1.0 - smoothstep(0.0, 0.18, rel) * 0.55)
	var elbow := Vector3(-0.55, 0.10, 0.85).normalized().slerp(Vector3(-0.80, 0.16, -0.50).normalized(), draw)
	var fore := Vector3(0.45, 0.10, 0.85).normalized().slerp(Vector3(0.52, 0.06, 0.85).normalized(), draw)
	var qa := Quaternion(Vector3.LEFT, elbow)
	var qf := Quaternion(Vector3.LEFT, fore)
	_b[11] = g.inverse() * Quaternion(Vector3.BACK, 1.25).slerp(qa, k)
	_b[12] = (Quaternion(Vector3.BACK, 1.25).slerp(qa, k)).inverse() * Quaternion(Vector3.BACK, 1.25).slerp(qf, k)
	_b[13] = Quaternion.IDENTITY

# уши и хвост волос: отстают от поворота и шага, уши иногда дёргаются
func _loose(dt: float) -> void:
	var yaw := global_rotation.y if is_inside_tree() else 0.0
	var turn := 0.0 if _yaw == INF or dt <= 0.0 else clampf(angle_difference(_yaw, yaw) / dt, -8.0, 8.0)
	_yaw = yaw
	var bob := sin(_walk * TAU * 2.0) * smoothstep(0.3, 3.0, _go)
	var want: Array = [clampf(_go * 0.07, 0.0, 0.4) + bob * 0.10, clampf(turn * 0.06, -0.4, 0.4)]
	for i in 2:
		var x: float = _sway[i * 2]
		var v: float = _sway[i * 2 + 1]
		v += ((want[i] - x) * 130.0 - v * 11.0) * dt
		_sway[i * 2] = clampf(x + v * dt, -0.9, 0.9)
		_sway[i * 2 + 1] = v
	var tw := pow(maxf(0.0, sin(_idle * 1.9)), 40.0) * 0.28
	var low := 0.35 if hurt or _st in ["raise", "draw"] else 0.0      # прижал уши
	sk.set_bone_pose_rotation(22, Quaternion(Vector3.UP, _sway[0] + low - _sway[2] * 0.5) * Quaternion(Vector3.BACK, bob * 0.12 - low * 0.5 + tw))
	sk.set_bone_pose_rotation(23, Quaternion(Vector3.UP, -_sway[0] - low - _sway[2] * 0.5) * Quaternion(Vector3.BACK, -bob * 0.12 + low * 0.5))
	sk.set_bone_pose_rotation(24, Quaternion(Vector3.RIGHT, _sway[0] * 1.4) * Quaternion(Vector3.BACK, _sway[2] * 1.2))
