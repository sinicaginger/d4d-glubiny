@tool
class_name SleepRig
extends Node3D
## ЛУНАТИК (config/anime.tres → lunatics): человек, которого Глаз ведёт во сне на красных нитях. Одно тело на скелете, двигается записанными
## движениями, как герой, а поверх — кукольная осанка: локоть подвешен, голова клонится, нити иногда дёргают. Бьёт так, что клинок проходит цель
## ровно в миг удара; вожаки парят. Побеждён — asleep(): нити рвутся, человек мягко опускается в траву и спит.
## Фигуры собирает tools/lunatics/bake.gd → models/anime/lunatics. Движения — animations/hero_motion.res и lunatic_motion.res (MotionLib).
## Игра зовёт step() вместо MobModel.animate; кто вместо какого врага — FORMS, у обычных их по две: стая не из близнецов.

const DIR := "res://models/anime/lunatics/"
const FORMS := {"thief": ["thief", "thief_b"], "archer": ["archer", "archer_b"], "thief_big": ["thief_big"], "archer_big": ["archer_big"]}
const TALL := {"thief": 1.68, "archer": 1.75, "thief_big": 1.92, "archer_big": 1.88}      # рост, м: герой 1.7
const N := MotionLib.N
# удар: [клип, верх замаха, миг попадания, где кончить, с]. Замах растянут на всё время замаха врага, сам удар — в своей скорости
const CUTS := [["cut_down", 0.37, 0.43, 0.80], ["cut_a", 0.185, 0.245, 0.80], ["cut_c", 0.60, 0.665, 1.10], ["cut_b", 0.205, 0.26, 0.85]]
# осанка: куда смотрят плечи и предплечья (в осях модели: +x — его левая сторона, +z — вперёд), градусы груди, головы и ладоней
const POSE := {
	"thief": {"chest": [10, -4, -9], "head": [16, -4, 20], "uR": [-0.82, 0.10, 0.25], "fR": [-0.10, -0.98, 0.22], "uL": [0.40, -0.85, 0.30], "fL": [0.14, -0.75, 0.60], "pull": 11},
	"thief_b": {"chest": [16, 4, 7], "head": [4, 8, -22], "uL": [0.50, -0.78, -0.35], "fL": [0.22, -0.93, 0.25], "uR": [-0.62, -0.62, -0.45], "fR": [-0.35, -0.92, 0.10], "pull": 7},
	"archer": {"chest": [4, -12, 8], "head": [20, 14, -18], "uL": [0.62, -0.50, 0.50], "fL": [0.30, -0.25, 0.92], "uR": [-0.84, 0.10, -0.30], "fR": [-0.05, -0.95, 0.30], "pull": 11, "roll": -1.3},
	"archer_b": {"chest": [13, 6, -7], "head": [6, -6, 21], "uL": [0.80, -0.20, 0.25], "fL": [0.20, -0.90, 0.35], "uR": [-0.45, -0.86, -0.10], "fR": [-0.25, -0.92, 0.25], "pull": 7},
	"thief_big": {"chest": [4, 0, 0], "head": [14, 6, 10], "uL": [0.80, -0.55, 0.05], "fL": [0.50, -0.82, 0.22], "uR": [-0.80, -0.55, 0.05], "fR": [-0.45, -0.85, 0.22], "pull": 11, "up": 0.16},
	"archer_big": {"chest": [3, -6, 0], "head": [15, -6, -11], "uL": [0.78, -0.45, 0.35], "fL": [0.45, -0.60, 0.66], "uR": [-0.84, -0.42, 0.0], "fR": [-0.40, -0.88, 0.20], "pull": 11, "up": 0.16, "roll": -1.1},
}
# как засыпает: [с, таз, грудь, голова, бедро и голень левой, правой, плечо и предплечье левой, правой]. Подгибаются колени, оседает на пятки
# и клонится на бок. Высота считается сама: чем-нибудь да касается земли
const FALL := [
	[0.40, [6, 0, 2], [14, 0, 4], [30, 0, 10], -38, 74, -30, 66, [0.30, -0.95, 0.10], [0.10, -0.97, 0.20], [-0.30, -0.95, 0.10], [-0.10, -0.97, 0.20]],
	[0.95, [8, 0, -3], [16, 0, 0], [34, 0, -6], -14, 104, -8, 98, [0.35, -0.93, 0.15], [0.10, -0.97, 0.25], [-0.25, -0.95, 0.15], [-0.05, -0.97, 0.25]],
	[1.60, [10, 4, -34], [14, 0, -10], [26, 0, -18], -52, 118, -44, 112, [0.70, -0.60, 0.40], [0.55, -0.75, 0.35], [-0.05, -0.90, 0.42], [0.10, -0.85, 0.50]],
	[2.60, [4, 8, -88], [12, 0, 2], [14, 0, -6], -24, 52, -12, 40, [0.52, -0.10, 0.85], [0.86, 0.02, 0.10], [0.05, -0.42, 0.90], [0.45, -0.32, 0.83]],
]
# чем касается земли: [кость, толщина в долях роста]
const TOUCH := [[0, 0.085], [3, 0.075], [5, 0.055], [7, 0.040], [8, 0.030], [9, 0.022], [11, 0.040], [12, 0.030], [13, 0.022], [15, 0.036], [16, 0.030], [17, 0.012], [19, 0.036], [20, 0.030], [21, 0.012]]
const EMPTY := ["thief_b", "archer_b", "thief_big"]      # глаза открыты, но пустые; остальные идут с закрытыми
const HELD := [5, 8, 9, 12, 13]      # за что держат нити: темя, локти, кисти
const FAR := 45.0           # дальше нити не видны, м
const LAY := 2.9            # опускается в траву, с
const SOFT := 0.16          # за сколько секунд поза перетекает в новую

static var _kit := {}       # имя → сетка; только главный поток
static var _skins := {}     # имя → Skin
static var _mats := {}
static var _web: ArrayMesh
static var _web_mat: ShaderMaterial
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
var _pose := {}
var _up := 0.0              # на сколько парит, м
var _lay := -1.0            # сколько секунд уже засыпает; −1 — на ногах
var _tilt := Quaternion.IDENTITY      # наклон земли под спящим
var _tug := [0.0, 0.0]      # рывок нити: сила и скорость
var _next := 1.0
var _threads: MeshInstance3D
var _was_done := false      # поза уже перетекла: удар продолжает замах без остановки

func _ready() -> void:
	set_process(_lay >= 0.0)      # Godot сам включает _process при появлении в мире, а он здесь только для засыпания
	if sk == null:
		dress(randi() % 1000)

static func has(d: EnemyDef) -> bool:
	return d != null and FORMS.has(d.id) and AnimeBody.conf().lunatics and AnimeMob.record == null and ResourceLoader.exists(DIR + String(FORMS[d.id][0]) + ".res")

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
		_own = load("res://animations/lunatic_motion.res")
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
	m.shader = load("res://shaders/lunatic_fade.gdshader" if fade else "res://shaders/lunatic.gdshader")
	m.set_shader_parameter("tex", load(DIR + f + "_c.png"))
	m.set_shader_parameter("mask", load(DIR + f + "_m.png"))
	m.set_shader_parameter("cut", 0.5)
	m.set_shader_parameter("look", c.look)
	m.set_shader_parameter("rim", c.rim)
	m.set_shader_parameter("soft", c.soft)
	m.set_shader_parameter("lift", 0.15)      # тёмная кожа в тени не проваливается в черноту
	return m

## что показать видеокарте под экраном загрузки: [материал, сетка]
static func warm_list() -> Array:
	if not AnimeBody.conf().lunatics or not ResourceLoader.exists(DIR + "thief.res"):
		return []
	_take("thief")
	return [[_mats["thief"], _kit["thief"]], [_web_look(), _web_mesh()]]

static func forget() -> void:
	_mats.clear()
	_kit.clear()
	_web_mat = null
	_skins.clear()

static func make(nm: String, tall := 0.0) -> SleepRig:
	var g := SleepRig.new()
	g.name = "Mob3D"
	g.id = nm
	g.set_meta("shape", "lunatic")
	g.set_meta("lunatic", nm)
	g.set_meta("tall", tall if tall > 0.0 else float(TALL[nm]))
	return g

## какая из фигур: n — любое число
func dress(n: int) -> void:
	if id == "":      # копия узла (duplicate) помнит только метки
		id = get_meta("lunatic")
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
	_pose = POSE[form]
	_up = float(_pose.get("up", 0.0))
	if _threads == null:
		_threads = MeshInstance3D.new()
		_threads.name = "Threads"
		_threads.mesh = _web_mesh()
		_threads.material_override = _web_look()
		_threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_threads.visibility_range_end = FAR
		_threads.custom_aabb = AABB(Vector3(-1.2, 0, -1.2), Vector3(2.4, 7.0, 2.4))
		add_child(_threads)
	skin.set_instance_shader_parameter("shut", 0.0 if EMPTY.has(form) else 1.0)
	_threads.set_instance_shader_parameter("seed", float(posmod(n * 53, 100)) * 0.37)
	set_process(false)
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
	var red := md.r > 0.8 and md.g < 0.6      # удар: умножением тёмного красным не сделать — ещё и светится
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
	if _lay >= 0.0:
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
	_pull(dt)
	if st == "walk" or st == "hurt":
		_puppet(1.0 if st == "walk" else 0.35)
	if _up > 0.0:
		_hover(st)
	var k := 1.0 if _was_done and st in ["chop", "loose"] else smoothstep(0.0, SOFT, _in)
	for i in N:
		_q[i] = _was[i].slerp(_b[i], k) if k < 1.0 else _b[i]
		sk.set_bone_pose_rotation(i, _q[i])
	var h := _hip_was.lerp(_hip, k)
	var r := sk.get_bone_rest(0).origin
	sk.set_bone_pose_position(0, r + h * r.y)
	sk.position.y = _up * (1.0 + 0.22 * sin(_idle * 1.1)) + float(_tug[0]) * 0.03
	_loose(dt)
	_hold()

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
	var h := _own.sample("sway", _idle * 0.7, _b)
	var h0 := _hero.sample("idle", _idle, _a)
	for i in N:
		_b[i] = _a[i].slerp(_b[i], 0.5)
	h = h0.lerp(h, 0.5)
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
	var low := 0.0
	sk.set_bone_pose_rotation(22, Quaternion(Vector3.UP, _sway[0] + low - _sway[2] * 0.5) * Quaternion(Vector3.BACK, bob * 0.12 - low * 0.5 + tw))
	sk.set_bone_pose_rotation(23, Quaternion(Vector3.UP, -_sway[0] - low - _sway[2] * 0.5) * Quaternion(Vector3.BACK, -bob * 0.12 + low * 0.5))
	sk.set_bone_pose_rotation(24, Quaternion(Vector3.RIGHT, _sway[0] * 1.4) * Quaternion(Vector3.BACK, _sway[2] * 1.2))

# ───── кукла ─────

static func _eu(a: Array) -> Quaternion:
	return Quaternion.from_euler(Vector3(deg_to_rad(a[0]), deg_to_rad(a[1]), deg_to_rad(a[2])))

# нить время от времени дёргает: тело вздрагивает и обвисает
func _pull(dt: float) -> void:
	_next -= dt
	if _next <= 0.0:
		_next = randf_range(1.4, 4.0) / (1.0 + _go * 0.4)
		_tug[1] = float(_tug[1]) + randf_range(5.0, 9.0)
	_tug[1] = float(_tug[1]) + (-float(_tug[0]) * 70.0 - float(_tug[1]) * 7.0) * dt
	_tug[0] = clampf(float(_tug[0]) + float(_tug[1]) * dt, -0.6, 1.0)

# осанка поверх ног: w — насколько
func _puppet(w: float) -> void:
	var run := smoothstep(0.4, 2.8, _go)
	var tug: float = _tug[0]
	var s := _idle * 0.9
	var step2 := sin(_walk * TAU * 2.0) * run
	var side := sin(_walk * TAU) * run
	var c := _eu(_pose["chest"]) * Quaternion.from_euler(Vector3(0.12 * run - tug * 0.10, 0.05 * sin(s * 0.7), 0.05 * sin(s) + side * 0.06))
	var third := Quaternion.IDENTITY.slerp(c, 0.34)
	for i in [1, 2, 3]:
		_b[i] = _b[i].slerp(third * Quaternion.IDENTITY.slerp(_b[i], 0.4), w)
	if _pose.has("roll"):      # лук держит стоймя
		_b[9] = Quaternion(Vector3.RIGHT, float(_pose["roll"]))
	# голова клонится и перекатывается, при рывке вскидывается
	var hd := _eu(_pose["head"]) * Quaternion.from_euler(Vector3(0.10 * sin(s * 0.8 + 1.0) - tug * 0.30 + step2 * 0.07, 0.10 * sin(s * 0.5), 0.10 * sin(s * 0.63) - side * 0.10))
	var half := Quaternion.IDENTITY.slerp(hd, 0.5)
	_b[4] = _b[4].slerp(half, w)
	_b[5] = _b[5].slerp(half, w)
	var g := _b[0] * _b[1] * _b[2] * _b[3]
	for l: Array in [[6, "L", Vector3.RIGHT, 1.0], [10, "R", Vector3.LEFT, -1.0]]:
		var n: int = l[0]
		var held := 1.0 if int(_pose["pull"]) == n + 1 else 0.35      # эту руку держат за локоть
		var ua: Array = _pose["u" + String(l[1])]
		var fa: Array = _pose["f" + String(l[1])]
		var u := Vector3(ua[0], ua[1], ua[2])
		var f := Vector3(fa[0], fa[1], fa[2])
		u += Vector3(0, tug * 0.55 * held + 0.05 * sin(s + n) + step2 * 0.08, -0.35 * run * (1.0 - held) + side * 0.25 * float(l[3]))
		# предплечье висит и качается следом
		f += Vector3(0.10 * sin(s * 1.3 + n), tug * 0.15, 0.10 * sin(s * 1.1 + n * 2.0) - 0.55 * run * held + side * 0.35 * float(l[3]))
		_arm(n, l[2], u, f, g, w)

# рука по двум направлениям в осях модели
func _arm(n: int, axis: Vector3, u: Vector3, f: Vector3, g: Quaternion, w: float) -> void:
	var qu := Quaternion(axis, u.normalized())
	var qf := Quaternion(axis, f.normalized())
	_b[n] = _b[n].slerp(Quaternion.IDENTITY, w)
	_b[n + 1] = _b[n + 1].slerp((g * _b[n]).inverse() * qu, w)
	_b[n + 2] = _b[n + 2].slerp(qu.inverse() * qf, w)
	if n != 6 or not _pose.has("roll"):
		_b[n + 3] = _b[n + 3].slerp(Quaternion.IDENTITY, w)

# вожак парит: ноги свободно висят и отстают
func _hover(_s: String) -> void:
	var back := clampf(_go * 0.10, 0.0, 0.45)
	var s := _idle * 1.1
	_b[0] = Quaternion.IDENTITY.slerp(_b[0], 0.25) * Quaternion(Vector3.RIGHT, back * 0.15)
	_hip = Vector3.ZERO
	for l: Array in [[14, 0.06, 0.20, 0.0], [18, -0.05, 0.42, 1.4]]:
		var n: int = l[0]
		_b[n] = Quaternion.from_euler(Vector3(-float(l[1]) + back * 0.5 + 0.05 * sin(s + float(l[3])), 0, 0))
		_b[n + 1] = Quaternion(Vector3.RIGHT, float(l[2]) + back * 0.7 + 0.07 * sin(s * 0.8 + float(l[3])))
		_b[n + 2] = Quaternion(Vector3.RIGHT, 0.55)
		_b[n + 3] = Quaternion(Vector3.RIGHT, 0.15)

# ───── нити ─────

static func _web_look() -> ShaderMaterial:
	if _web_mat == null:
		_web_mat = ShaderMaterial.new()
		_web_mat.shader = load("res://shaders/sleep_threads.gdshader")
	return _web_mat

static func _web_mesh() -> ArrayMesh:
	if _web != null:
		return _web
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for i in HELD.size():
		for k in 11:
			for x in [-1.0, 1.0]:
				st.set_color(Color.BLACK)
				st.set_uv(Vector2(x, k / 10.0))
				st.set_uv2(Vector2(i, 0))
				st.add_vertex(Vector3.ZERO)
			if k > 0:
				for q in [-2, -1, 0, 0, -1, 1]:
					st.add_index(n + q)
			n += 2
		for c: Array in [[-1.0, 0.0], [1.0, 0.0], [-1.0, 1.0], [1.0, 1.0]]:      # огонёк
			st.set_color(Color(c[1], 0, 0))
			st.set_uv(Vector2(c[0], 0))
			st.set_uv2(Vector2(i, 1))
			st.add_vertex(Vector3.ZERO)
		for q in [0, 1, 2, 2, 1, 3]:
			st.add_index(n + q)
		n += 4
	_web = st.commit()
	return _web

func _hold() -> void:
	var h := sk.get_bone_global_pose(5).basis.get_rotation_quaternion()
	skin.set_instance_shader_parameter("head", Vector4(h.x, h.y, h.z, h.w))
	if not _threads.visible:
		return
	for i in HELD.size():
		var b := sk.get_bone_global_pose(HELD[i])
		var p := b.origin
		if i == 0:
			p = b * Vector3(0, 1.0 - sk.get_bone_global_rest(5).origin.y, -0.01)
		_threads.set_instance_shader_parameter("p%d" % i, sk.transform * p)

# ───── сон ─────

## побеждён: нити рвутся, человек опускается в траву и спит. slope — куда смотрит земля вверх (в мировых осях). Дальше движется сам
func asleep(slope := Vector3.UP) -> void:
	if sk == null or _lay >= 0.0:
		return
	_lay = 0.0
	tint(Color.WHITE)
	var up := (global_basis.orthonormalized().inverse() * slope).normalized()
	_tilt = Quaternion(Vector3.UP, up) if up.y > 0.5 else Quaternion.IDENTITY
	for i in N:
		_was[i] = _q[i]
	_hip_was = _hip
	_threads.extra_cull_margin = 2.0
	skin.set_meta("dots", true)
	set_process(true)

func _process(dt: float) -> void:
	if _lay < 0.0:
		set_process(false)
		return
	_lay += dt
	var u := clampf(_lay / LAY, 0.0, 1.0)
	_threads.visible = _lay < 0.7
	_threads.set_instance_shader_parameter("cut", smoothstep(0.0, 0.7, _lay))
	if u >= 1.0 and fmod(_lay, 0.1) > dt:      # спящий только дышит: хватит и десяти раз в секунду
		return
	if EMPTY.has(form):
		skin.set_instance_shader_parameter("shut", smoothstep(0.3, 1.0, _lay))
	var down := u * u * (3.0 - 2.0 * u)
	var at := _lay * float(FALL[-1][0]) / LAY
	var n := 0
	while n < FALL.size() - 1 and at > float(FALL[n][0]):
		n += 1
	_sleeper(FALL[n], _b)
	var from := _was
	var t0 := 0.0
	if n > 0:
		_sleeper(FALL[n - 1], _a)
		from = _a
		t0 = FALL[n - 1][0]
	var k := clampf((at - t0) / (float(FALL[n][0]) - t0), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k) if n == 0 or n == FALL.size() - 1 else k
	var breath := Quaternion(Vector3.RIGHT, -sin(_lay * 1.5) * 0.02 * u)
	for i in N:
		_q[i] = from[i].slerp(_b[i], k)
		if i == 2 or i == 3:
			_q[i] = _q[i] * breath
		sk.set_bone_pose_rotation(i, _q[i])
	# на землю
	var r := sk.get_bone_rest(0).origin
	sk.set_bone_pose_position(0, r)
	var low := INF
	for c: Array in TOUCH:
		low = minf(low, sk.get_bone_global_pose(c[0]).origin.y - float(c[1]))
	var land := smoothstep(0.0, 0.35, _lay)
	sk.set_bone_pose_position(0, r + Vector3(_hip_was.x * r.y * (1.0 - u), lerpf(_hip_was.y * r.y, -low, land), _hip_was.z * r.y * (1.0 - u)))
	sk.position.y = lerpf(sk.position.y, 0.0, 1.0 - exp(-dt * 4.0))
	sk.quaternion = Quaternion.IDENTITY.slerp(_tilt, down)
	sk.scale = Vector3.ONE * float(get_meta("tall"))
	_hold()

# поза из FALL — в повороты костей
func _sleeper(f: Array, q: Array[Quaternion]) -> void:
	q.fill(Quaternion.IDENTITY)
	q[0] = _eu(f[1])
	var g := q[0]
	for i in [1, 2, 3]:
		q[i] = Quaternion.IDENTITY.slerp(_eu(f[2]), 0.34)
		g *= q[i]
	q[4] = Quaternion.IDENTITY.slerp(_eu(f[3]), 0.5)
	q[5] = q[4]
	for l: Array in [[14, 4], [18, 6]]:
		var n: int = l[0]
		q[n] = Quaternion(Vector3.RIGHT, deg_to_rad(f[l[1]]))
		q[n + 1] = Quaternion(Vector3.RIGHT, deg_to_rad(f[l[1] + 1]))
		q[n + 2] = Quaternion(Vector3.RIGHT, 0.7)
	for l: Array in [[6, Vector3.RIGHT, 8], [10, Vector3.LEFT, 10]]:
		var n: int = l[0]
		var u: Array = f[l[2]]
		var a: Array = f[l[2] + 1]
		var qu := Quaternion(l[1], Vector3(u[0], u[1], u[2]).normalized())
		q[n + 1] = g.inverse() * qu
		q[n + 2] = qu.inverse() * Quaternion(l[1], Vector3(a[0], a[1], a[2]).normalized())
