class_name HeroMotion
extends RefCounted
## ЗАПИСАННЫЕ ДВИЖЕНИЯ вместо процедурной походки (config/hero_motion.tres, клипы — MotionLib, animations/hero_motion.res).
## Ведёт ProcRig: apply() каждый кадр после его позы. Стоит, идёт, бежит, прыгает и бьёт рубящим; сидя, на стене, с луком и щитом —
## по-прежнему ProcRig поверх этой позы.
## Как устроено: у каждого состояния своя поза из клипа; при смене состояния поза не прыгает, а продолжает своё движение и
## затухает в новую (_off, _spd). Ступня, что стоит на земле, стоит на месте мира (_feet). Урон и темп ударов считает игра:
## клип растягивается так, что клинок проходит цель ровно в миг попадания (HeroStrike.hit).

const N := MotionLib.N
const R := {"hips": 0, "spine": 1, "chest": 2, "upperChest": 3, "neck": 4, "head": 5, "lsh": 6, "lua": 7, "lla": 8, "lh": 9, "rsh": 10, "rua": 11, "rla": 12, "rh": 13,
	"lul": 14, "lll": 15, "lf": 16, "lt": 17, "rul": 18, "rll": 19, "rf": 20, "rt": 21}
# кость героя → наша. chest героя несёт руки, поэтому берёт верх груди
const RIG := {"hips": 0, "spine": 1, "chest": 3, "head": 5, "upper_arm.L": 7, "forearm.L": 8, "hand.L": 9, "upper_arm.R": 11, "forearm.R": 12, "hand.R": 13,
	"thigh.L": 14, "shin.L": 15, "foot.L": 16, "thigh.R": 18, "shin.R": 19, "foot.R": 20}
## кости, которых нет у героя, но есть у модели из файла (VrmHero)
const EXTRA := {"chest": 2, "upperChest": 3, "neck": 4, "leftShoulder": 6, "rightShoulder": 10, "leftToes": 17, "rightToes": 21}

## как меч лежит в кулаке: клинок (+y) — от большого пальца, чуть вперёд, лезвие (x) — к костяшкам; оси кисти героя
static var GRIP := Basis(Vector3.RIGHT, deg_to_rad(18.0)) * Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0))

var rig: ProcRig
var off := false             # эта модель — всегда по-старому (сравнение)
var lib: MotionLib
var on := false              # поза этого кадра — наша (HeroStrike и VrmHero смотрят сюда)
var k := 0.0                 # насколько наша (плавно уступает позе ProcRig)
var glob: Array[Basis] = []  # поворот каждой нашей кости от позы «руки в стороны», в осях модели
var own_swing := false       # этот удар играет клип, старый выпад не нужен

var dash := -1.0             # уворот: сколько прошло, 0…1; −1 — нет (ставит dungeon.gd)
var dash_back := false       # уворот без направления: спиной вперёд
var armed := 0.0             # сколько ещё держать оружие в руке после удара, с

var _ready := false
var _ids := PackedInt32Array()     # наша кость → кость героя (−1 — нет)
var _down: Array[Basis] = []       # покой костей героя: руки вниз
var _q: Array[Quaternion] = []     # поза клипа
var _qb: Array[Quaternion] = []
var _qc: Array[Quaternion] = []
var _out: Array[Quaternion] = []   # что показали в прошлый раз и до того
var _prev: Array[Quaternion] = []
var _hip := Vector3.ZERO
var _hip_out := Vector3.ZERO
var _hip_prev := Vector3.ZERO
var _off: Array[Vector3] = []      # чем показанное отличается от клипа (вектор поворота) и как быстро это меняется
var _spd: Array[Vector3] = []
var _hoff := Vector3.ZERO
var _hspd := Vector3.ZERO
var _half := 0.1                   # за сколько отличие уменьшается вдвое, с
var _state := ""
var _t := 0.0                      # время в состоянии
var _ph := 0.0                     # фаза шага
var _v := 0.0                      # скорость для клипов, сглаженная
var _dir := 0.0                    # куда идёт относительно лица, рад
var _air := 0.0
var _vy := 0.0
var _v0 := 1.0
var _dip := 0.0                    # приземление: пружина коленей
var _dip_v := 0.0
var _lean := Vector2.ZERO          # наклон от разгона, торможения и поворота
var _lean_v := Vector2.ZERO
var _was_v := Vector3.ZERO
var _sw := {}                      # удар: {clip, t, hit, end, from, rate}
var _sw_t := 0.0
var _sw_p := 0.0
var _feet := [{}, {}]
var _low := 0.0
var _look := 0.0
var _dt := 0.016
var _back := false
var _half_step := -1
var _dash_was := -1.0
var _roll_back := false

func _init(r: ProcRig) -> void:
	rig = r
	rig.skel.set_meta("motion", self)

func conf() -> HeroMotionDef:
	return HeroMotionDef.current()

func _setup() -> bool:
	if _ready:
		return lib != null
	_ready = true
	lib = HeroMotionDef.library()
	if lib == null:
		return false
	_ids.resize(N)
	_ids.fill(-1)
	_down.resize(N)
	glob.resize(N)
	for a: Array in [_q, _qb, _qc, _out, _prev, _off, _spd]:
		a.resize(N)
	for b: String in RIG:
		var i: int = RIG[b]
		_ids[i] = rig.skel.find_bone(b)
	for i in N:
		_down[i] = Basis.IDENTITY
		if i in [7, 8, 9]:
			_down[i] = Basis(Vector3.BACK, PI / 2.0 - VrmHero.ARM_OUT)
		elif i in [11, 12, 13]:
			_down[i] = Basis(Vector3.BACK, -PI / 2.0 + VrmHero.ARM_OUT)
	return _ids[0] >= 0 and _ids[14] >= 0 and _ids[18] >= 0

## вести ли эту модель: героя из файла (или любую фигуру героя, если так стоит в настройках). Свои клипы из hero_anim — главнее
func want() -> bool:
	var c := conf()
	if off or c == null or not c.on or not rig.front_z:
		return false
	if not (VrmHero.on(rig.skel) or (c.any_figure and rig.has_meta("hero_self"))):
		return false
	var d := rig.layers.def()
	if rig.layers.active(false) and (d.idle_on or d.walk_on or d.run_on or d.attack_on or d.air_on) and not rig.layers.no_clips:
		return false
	return _setup()

## позу ведёт кто-то другой (карабкается, лезет по верёвке): забыть, где стояли ступни и что показывали.
## Иначе, выбравшись наверх, герой на миг тянул ногу к старому следу под скалой
func forget() -> void:
	_feet = [{}, {}]
	_out.fill(Quaternion())      # начнёт прямо с клипа, переход делает ProcRig._ease
	for a: Array in [_off, _spd]:
		a.fill(Vector3.ZERO)
	_hoff = Vector3.ZERO
	_hspd = Vector3.ZERO
	_ank_off = [Vector3.ZERO, Vector3.ZERO]
	_low = 0.0
	_dip = 0.0
	_dip_v = 0.0
	_sw = {}
	_state = "idle"
	_air = 0.0
	own_swing = false

## свободна ли сейчас поза: сидя, на стене, на доске и при падении ведёт ProcRig
func _free() -> bool:
	return not rig.climbing and rig._sit_k <= 0.001 and rig.ride_board == Vector3.ZERO and rig.skid < 0.3

func apply(dt: float) -> bool:
	on = false
	own_swing = false
	if not want():
		k = 0.0
		armed = 0.0
		return false
	var go := 1.0 if _free() else 0.0
	if k <= 0.0 and go <= 0.0:
		if _state != "":
			forget()
		_state = ""
		return false
	_dt = clampf(dt, 0.0005, 0.1)
	k = move_toward(k, go, _dt / 0.18)
	if go <= 0.0:
		armed = 0.0
		_sw = {}
	on = true
	_move()
	_pose()
	_write()
	return true

# ───── что делает герой ─────

func _enter(s: String, half: float) -> void:
	_state = s
	_t = 0.0
	_half = half
	_jump = true

var _jump := false      # в этом кадре цель сменилась: посчитать отличие заново

func _move() -> void:
	var c := conf()
	var v := rig._vel
	var flat := Vector3(v.x, 0, v.z)
	var inv := rig.skel.global_transform.basis.orthonormalized().inverse()
	var spd := flat.length()
	_t += _dt
	_v = lerpf(_v, spd, 1.0 - exp(-_dt * 14.0))
	if spd > 0.3 and not (_spin and not _sw.is_empty()):
		var lv := inv * flat
		_dir = wrapf(lerp_angle(_dir, atan2(lv.x, lv.z), 1.0 - exp(-_dt * 12.0)), -PI, PI)      # без wrapf угол наматывался до целого оборота, и герой бежал боком
	# наклон: тело клонится туда, куда разгоняется, и откидывается, когда тормозит
	var acc := inv * ((flat - _was_v) / _dt)
	_was_v = flat
	var want_lean := Vector2(acc.x, acc.z).limit_length(28.0) * 0.011 * c.lean if rig._ground else Vector2.ZERO
	_lean_v += ((want_lean - _lean) * 130.0 - _lean_v * 17.0) * _dt
	_lean += _lean_v * _dt
	# удар
	var st := rig.strike
	var slash: bool = st.on and st.kind == HeroStrike.SLASH and not st.hold and (rig.aim <= 0.001 or st.form == HeroStrike.THROW)
	if _began and slash:
		_swing_start(st)
	_began = false
	if not _sw.is_empty():
		_swing_go(st)
	own_swing = not _sw.is_empty()
	armed = conf().hold if own_swing else maxf(0.0, armed - _dt)
	var free := _sw.is_empty() or _v > 0.6      # на бегу ноги бегут, бьёт верх
	# кувырок: пока длится рывок — перекатывается, потом встаёт; побежал или ударил — встаёт на ходу
	var c0 := c.roll and dash >= 0.0 and _dash_was < 0.0 and rig._ground
	_dash_was = dash
	if c0 and lib.has("roll"):
		_sw = {}
		own_swing = false
		_roll_back = dash_back
		_roll_t = 0.0 if _roll_back else c.roll_from
		_enter("roll", 0.045)
	if _state == "roll":
		_air = 0.0 if rig._ground else _air + _dt
		if spd > 1.0:
			var rv := inv * flat
			_dir = atan2(rv.x, rv.z)
		if dash >= 0.0:
			var u := clampf(dash, 0.0, 1.0)
			_roll_t = u if _roll_back else lerpf(c.roll_from, c.roll_to, u)
		else:
			_roll_t += _dt * c.roll_rate * (5.0 if _roll_back else 1.0)
		var up := _roll_t >= 1.0 if _roll_back else _roll_t >= c.roll_up
		if not up and _air < 0.2 and _sw.is_empty():
			return
		if spd > 0.4:
			_ph = 0.3
		_dir = wrapf(_dir, -PI, PI)
		_enter("run" if spd > 0.4 else ("land" if _roll_back else "idle"), 0.09)
	# прыжок
	if not rig._ground:
		_air += _dt
		_vy = v.y
		if _air > 0.03 and _state != "air":
			_v0 = maxf(v.y, 2.0)
			_enter("air", 0.05 if v.y > 1.0 else 0.1)
		return
	if _state == "air":
		_dip_v = -clampf(absf(_vy) * 0.2, 0.3, 1.7) * c.land
		if _v < 0.8 and _air > 0.25:
			_enter("land", 0.05)
		else:
			_ph = 0.0 if spd > 0.3 else _ph
			_enter("run" if spd > 0.3 else "idle", 0.08)
	_air = 0.0
	if _state == "land" and (_t > lib.length("land") - 0.1 or spd > 0.5 or not _sw.is_empty()):
		_enter("run" if spd > 0.5 else "idle", 0.1)
	if _state != "land":
		if spd > 0.35 and _state != "run":
			_dir = atan2((inv * flat).x, (inv * flat).z)      # сразу туда, куда пошёл, а не от прошлой прогулки
			_ph = 0.3 if randf() < 0.5 else 0.8      # одна нога стоит, другая уже выносится вперёд
			_enter("run", 0.07)
		elif spd < 0.2 and _state != "idle":
			_enter("idle", 0.11)
	if not free:
		pass

var _roll_t := 0.0
var _began := false
## новый взмах (зовёт ProcRig вместе с HeroStrike.drive)
func swing_begin() -> void:
	_began = true

# ───── удар ─────

func _swing_start(st: HeroStrike) -> void:
	var c := conf()
	var row := c.cut(st.form, st.side)
	if row.is_empty() or not lib.has(row["clip"]):
		_sw = {}
		return
	_sw = row
	_sw_t = float(row["from"])
	_sw_p = 0.0
	st.side = float(row["side"])       # след клинка и поворот лезвия — по этому взмаху
	_half = 0.028
	_jump = true

func _swing_go(st: HeroStrike) -> void:
	var from: float = _sw["from"]
	var hit: float = _sw["hit"]
	var h := clampf(st.hit, 0.05, 0.7)
	var p := clampf(1.0 - rig._swing / maxf(0.01, st._from), 0.0, 1.0)
	if p < h and rig._swing > 0.0:
		var u := p / h
		_sw_t = lerpf(from, hit, u * (0.55 + 0.45 * u))      # замах чуть задержан, удар разгоняется
	else:
		if _sw_t < hit:
			_sw_t = hit
		if rig._swing <= 0.0 or p > _sw_p:      # на миг попадания игра замирает — замирает и клип
			_sw_t += _dt * float(_sw["rate"])
	_sw_p = p
	var fin: float = _sw["end"]
	if _sw_t >= fin or (rig._swing <= 0.0 and (_v > 0.6 or not rig._ground)):
		_sw = {}
		_half = 0.12
		_jump = true

# ───── поза ─────

func _loco(q: Array[Quaternion]) -> Vector3:
	var H := rig.skel.get_bone_rest(_ids[0]).origin.y * rig.skel.global_transform.basis.get_scale().y      # высота таза в мире
	if _state == "air":
		var j := conf()
		if _vy > 0.0:
			var u := 1.0 - clampf(_vy / _v0, 0.0, 1.0)
			var hp := lib.sample("jump", lerpf(j.jump_from, j.jump_top, u), q)
			return Vector3(hp.x, 0.0, hp.z)
		var a := lib.sample("jump", j.jump_top, q)
		var b := lib.sample("fall", _t, _qc)
		var w := smoothstep(0.0, 5.0, -_vy)
		_mix(q, _qc, w)
		return Vector3(a.lerp(b, w).x, 0.0, a.lerp(b, w).z)
	if _state == "land":
		return lib.sample("land", _t + conf().land_from, q)
	if _state == "roll" and _roll_back:      # без направления — отскок назад на полусогнутых
		var bh := lib.sample("land", conf().land_from, q)
		return Vector3(bh.x, bh.y * 0.6 + sin(clampf(_roll_t, 0.0, 1.0) * PI) * 0.22, bh.z)
	if _state == "roll":
		var rh := lib.sample("roll", _roll_t, q)
		var ry := Quaternion(Vector3.UP, _dir)
		q[0] = ry * q[0]
		rh.y = minf(rh.y, 0.0)      # ныряет низко, а не летит рыбкой
		return ry * rh
	if _state != "run":
		var ih := lib.sample("idle", _t, q)
		return _closed(q, ih)
	# шаг, бег, быстрый бег — в одной фазе; скорость шага такая, чтобы ступня не ехала
	var g := ["walk", "jog", "sprint"]
	var sp := []
	for n: String in g:
		sp.append(float(lib.clips[n]["speed"]) * H)
	var i := 0 if _v < sp[1] else 1
	var w := clampf(inverse_lerp(sp[i], sp[i + 1], _v), 0.0, 1.0)
	if i == 0:
		w = smoothstep(0.1, 0.62, w)       # трусца начинается рано: медленный бег лучше, чем частый шаг
	var La: float = float(sp[i]) * lib.length(g[i])
	var Lb: float = float(sp[i + 1]) * lib.length(g[i + 1])
	var L := lerpf(La, Lb, w)
	var ratio := _v / maxf(0.05, lerpf(sp[i], sp[i + 1], w))
	_reach = clampf(pow(ratio, 0.5), 0.6, 1.25)
	# спиной вперёд: таз смотрит в другую сторону. Порог с запасом, а разворот таза — плавный, иначе ноги
	# перекручивались за один кадр (сорвался спиной вперёд, отступает или идёт боком, целясь)
	var back := absf(_dir) > deg_to_rad(80.0 if _back else 112.0)
	if back != _back:
		_back = back
		_half = maxf(_half, 0.09)
		_jump = true
	_ph = fposmod(_ph + minf(_v, sp[2] * 1.3) / maxf(0.1, L * _reach) * _dt * (-1.0 if back else 1.0), 1.0)
	var a := lib.sample(g[i], (_ph + float(lib.clips[g[i]]["foot"])) * lib.length(g[i]), q)
	var b := lib.sample(g[i + 1], (_ph + float(lib.clips[g[i + 1]]["foot"])) * lib.length(g[i + 1]), _qc)
	_mix(q, _qc, w)
	# боком и назад: таз по ходу, грудь вперёд
	var d := wrapf(_dir + PI, -PI, PI) if back else _dir
	d = clampf(d, -1.2, 1.2)
	if absf(d) > 0.01:
		var y := Quaternion(Vector3.UP, d)
		var hq := q[0]
		q[0] = y * hq
		q[1] = q[0].inverse() * Quaternion(Vector3.UP, d * 0.15) * hq * q[1]
	var hf := int(_ph * 2.0)
	if hf != _half_step:
		_half_step = hf
		rig.steps += 1
		rig.step_at = rig.global_position
	return a.lerp(b, w)

# ───── закрытая стойка тёмной расы ─────

# сами стойки — StandPose
var closed := 0.0            # насколько стоит закрыто
var stand := ""              # какая стойка
var _stand_go := false       # встаёт в неё (а не выходит)
var _breath := 0.0
var _was_at := Vector3.INF
var _toe_k := 0.0              # насколько носки и колени — по стойке
var _toe := [0.0, 0.0]
var _ank := [Vector3.ZERO, Vector3.ZERO]          # где щиколотки были в прошлом кадре
var _ank_off := [Vector3.ZERO, Vector3.ZERO]

var _own := "dark_"            # чьи ползунки у этой стойки: тёмных или светлых
func _tune(nm: String) -> float:
	return conf().get(_own + nm)

func dark() -> bool:
	var d: HeroLookDef = rig.get_meta("look") if rig.has_meta("look") else null
	return d != null and d.mk_race == 1 and VrmHero.pick(d) == HeroMaker.NAME

# руки свободны и ничего не происходит
func _idle_hands() -> bool:
	if _state != "idle" or _t < _tune("wait") or not _sw.is_empty() or armed > 0.0 or rig.strike.charge > 0.0:
		return false
	if rig.hold_k > 0.0 or rig.guard > 0.001 or rig.aim > 0.001 or rig.sneak > 0.001 or rig.uphill > 0.2 or rig.skid > 0.001:
		return false
	for c in rig.skel.get_children():
		if c is BoneAttachment3D and String((c as BoneAttachment3D).bone_name).begins_with("hand"):
			for m in c.find_children("*", "VisualInstance3D", true, false):
				if (m as Node3D).is_visible_in_tree():
					return false
	return true

func _closed(q: Array[Quaternion], hip: Vector3) -> Vector3:
	var c := conf()
	_own = "dark_" if dark() else "light_"
	var pick: int = c.dark_pose if _own == "dark_" else c.light_pose - 1      # −1 — обычная стойка из записи
	if pick < 0 or _own == "dark_" and not c.dark_stance:
		if closed > 0.0:
			_half = 0.14
			_jump = true
		closed = 0.0
		return hip
	var go := _idle_hands()
	if go and closed <= 0.0 or pick > 0 or not stand in ["cross", "waist"]:
		var nw: String = StandPose.NAMES[pick - 1] if pick > 0 else ("waist" if stand == "cross" and closed <= 0.0 else "cross")
		if nw != stand and closed > 0.0:      # выбрали другую, пока стоит: переходит плавно
			_half = 0.14
			_jump = true
		stand = nw
	_stand_go = go
	closed = move_toward(closed, 1.0 if go else 0.0, _dt / (0.9 if go else 0.25))
	_breath = fposmod(_breath + _dt / 4.2, 1.0)
	var w0 := smoothstep(0.0, 1.0, closed)
	if _own == "dark_":      # голова опущена всегда, когда стоит: смотрит исподлобья
		q[4] = q[4] * Quaternion(Vector3.RIGHT, deg_to_rad(4.0 * (1.0 - w0)))
		q[5] = q[5] * Quaternion(Vector3.RIGHT, deg_to_rad(6.0 * (1.0 - w0)))
	if closed <= 0.0:
		return hip
	var p: Dictionary = StandPose.ALL[stand]
	var br := sin(_breath * TAU)
	# таз, корпус, голова; поясница возвращает плечи почти в ровную линию
	var h: Array = p["hip"]
	var ch: Array = p["chest"]
	var hd: Array = p["head"]
	var lean: float = _tune("lean")
	var t := {0: StandPose.e([0, h[2], float(h[1]) * lean]), 1: StandPose.e([0, -float(h[2]) * 0.4, -float(h[1]) * lean]), 2: StandPose.e([float(ch[0]) + br * 1.1, ch[1], float(ch[2]) * lean], 0.5),
		3: StandPose.e([float(ch[0]) + br * 1.1, float(ch[1]) + _tune("turn"), float(ch[2]) * lean], 0.5), 4: StandPose.e([float(hd[0]) + _tune("head"), hd[1], hd[2]], 0.4), 5: StandPose.e([float(hd[0]) + _tune("head"), hd[1], hd[2]], 0.6),
		6: StandPose.e([0, 0, br * 0.9]), 10: StandPose.e([0, 0, -br * 0.9])}
	for i: int in t:
		q[i] = q[i].slerp(t[i], w0)
	var g := q[0] * q[1] * q[2] * q[3]
	for s in 2:
		var o := 7 + s * 4
		var side := 1.0 - 2.0 * s
		var w := smoothstep(0.12 * s, 0.88 + 0.12 * s, closed)
		var a: Dictionary = p[["L", "R"][s]]
		var ud := (StandPose.v(a["u"]) + Vector3(side * _tune("elbow"), 0, _tune("arm_z"))).normalized()
		var fd := (StandPose.v(a.get("f", [0, -1, 0])) + Vector3(0, _tune("arm_y"), 0)).normalized()
		if a.has("w"):      # кисть — в точку: локоть находится сам, u — куда он смотрит
			var sh := rig.skel.get_bone_rest(_ids[o]).origin
			var l1 := rig.skel.get_bone_rest(_ids[o + 1]).origin.length()
			var l2 := rig.skel.get_bone_rest(_ids[o + 2]).origin.length()
			var wr: Array = a["w"]
			var v := Vector3(float(wr[0]) * absf(sh.x) - sh.x, float(wr[1]) * l1, float(wr[2]) * l1) + Vector3(0, _tune("arm_y"), _tune("arm_z")) * l1
			var d1 := clampf(v.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.995)
			var n := v.normalized()
			var ca := clampf((l1 * l1 + d1 * d1 - l2 * l2) / (2.0 * l1 * d1), -1.0, 1.0)
			var el := n * l1 * ca + (ud - n * ud.dot(n)).normalized() * l1 * sqrt(1.0 - ca * ca)
			ud = el.normalized()
			fd = (n * d1 - el).normalized()
		var hq := StandPose.hand((StandPose.v(a["h"]) + Vector3(0, _tune("arm_y"), 0)).normalized(), StandPose.v(a["p"]), side)
		var up := g * Quaternion(Vector3.DOWN, ud)
		var arc := Quaternion(Vector3.DOWN, fd)
		var fo := g * arc.slerp(Quaternion(hq * Vector3.DOWN, fd) * hq, 0.7)
		var d := [_down[o].get_rotation_quaternion().inverse(), _down[o + 1].get_rotation_quaternion().inverse(), _down[o + 2].get_rotation_quaternion().inverse()]
		q[o] = q[o].slerp((g * q[o - 1]).inverse() * up * d[0], w)
		q[o + 1] = q[o + 1].slerp((up * d[0]).inverse() * fo * d[1], w)
		q[o + 2] = q[o + 2].slerp((fo * d[1]).inverse() * g * hq * d[2], w)
	# вес на ноге: она почти прямая, таз над ней
	var sk := rig.skel
	var H := sk.get_bone_rest(_ids[0]).origin.y
	var to := Vector3(float(h[0]) * lean, 0, 0)
	var low := 0.0
	for s in 2:
		var n: String = ["L", "R"][s]
		if p["on"] != "" and p["on"] != n:
			continue
		var o := 14 + s * 4
		var th := t[0] as Quaternion * sk.get_bone_rest(_ids[o]).origin
		var l := (sk.get_bone_rest(_ids[o + 1]).origin.length() + sk.get_bone_rest(_ids[o + 2]).origin.length()) * 0.994
		var ft := _stand_foot(s)
		var dx := Vector2(ft.x - to.x * H - th.x, ft.z - th.z).length()
		low = minf(low, (sk.get_bone_global_rest(_ids[o + 2]).origin.y + sqrt(maxf(0.0, l * l - dx * dx)) - H - th.y) / H)
	to.y = low
	return hip.lerp(to, w0)

# где стоит ступня в закрытой стойке, в осях модели
func _stand_foot(s: int) -> Vector3:
	var c := conf()
	var a: Array = ((StandPose.ALL[stand] as Dictionary)["feet"] as Dictionary)[["L", "R"][s]]
	var H := rig.skel.get_bone_rest(_ids[0]).origin.y
	return Vector3(float(a[0]) * _tune("wide"), 0, float(a[1]) * _tune("step")) * H

var _reach := 1.0
var _yaw := 0.0
var _spin := false

func _mix(a: Array[Quaternion], b: Array[Quaternion], w: float) -> void:
	for i in N:
		a[i] = a[i].slerp(b[i], w)

func _pose() -> void:
	_reach = 1.0
	var hip := _loco(_q)
	if rig.strike.charge > 0.0 and _sw.is_empty() and rig.strike.kind == HeroStrike.SLASH:
		var row := conf().cut(rig.strike.form, 1.0)
		if not row.is_empty() and lib.has(row["clip"]):
			# держит замах: в записи тут прыжок — ноги остаются на земле
			var stand := lib.planted(row["clip"], float(row["from"]), 0) and lib.planted(row["clip"], float(row["from"]), 1)
			hip = _over(hip, row["clip"], float(row["from"]), rig.strike.charge, 1.0 if stand else 0.0)
			own_swing = true
	elif not _sw.is_empty():
		hip = _over(hip, _sw["clip"], _sw_t, 1.0)
	# переход: показанное продолжает двигаться и затухает к клипу
	if _out[0] == Quaternion() and _out[1] == Quaternion() and _out[7] == Quaternion():
		for i in N:
			_out[i] = _q[i]
			_prev[i] = _q[i]
		_hip_out = hip
		_hip_prev = hip
		_jump = false
	if _jump:
		_jump = false
		for i in N:
			_off[i] = _vec(_out[i] * _q[i].inverse())
			_spd[i] = (_vec(_out[i] * _prev[i].inverse()) / _dt_was).limit_length(9.0)
		_hoff = _hip_out - hip
		_hspd = ((_hip_out - _hip_prev) / _dt_was).limit_length(2.0)
	var y := 1.3863 / maxf(0.001, _half)      # критически затухающая пружина
	var e := exp(-y * _dt)
	for i in N:
		_prev[i] = _out[i]
		var j := _spd[i] + _off[i] * y
		_off[i] = e * (_off[i] + j * _dt)
		_spd[i] = e * (_spd[i] - j * y * _dt)
		var a := _off[i].length()
		_out[i] = (Quaternion(_off[i] / a, a) * _q[i]).normalized() if a > 0.0001 else _q[i]
	var hj := _hspd + _hoff * y
	_hoff = e * (_hoff + hj * _dt)
	_hspd = e * (_hspd - hj * y * _dt)
	_hip_prev = _hip_out
	_hip_out = hip + _hoff
	_dt_was = _dt

var _dt_was := 0.016

func _vec(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var a := q.get_angle()
	return q.get_axis() * a if a > 0.0001 else Vector3.ZERO

# удар поверх: стоя — всем телом, на бегу — от поясницы и выше
func _over(hip: Vector3, clip: String, t: float, w: float, stand := 1.0) -> Vector3:
	var h := lib.sample(clip, t, _qb)
	var legs := w * stand * (1.0 - smoothstep(0.4, 1.6, _v)) * (1.0 if rig._ground else 0.0)
	var up := _q[0] * _q[1]
	var up2 := _qb[0] * _qb[1]
	for i in [0, 14, 15, 16, 17, 18, 19, 20, 21]:
		_q[i] = _q[i].slerp(_qb[i], legs)
	_q[1] = _q[0].inverse() * up.slerp(up2, w)
	for i in range(2, 14):
		_q[i] = _q[i].slerp(_qb[i], w)
	return hip.lerp(h, legs)

# ───── на скелет героя ─────

func _write() -> void:
	var sk := rig.skel
	var c := conf()
	var sc := maxf(sk.global_transform.basis.get_scale().y, 0.001)
	var rest := sk.get_bone_rest(_ids[0]).origin
	# приземление
	_dip_v += (-_dip * 190.0 - _dip_v * 19.0) * _dt
	_dip = clampf(_dip + _dip_v * _dt, -0.32, 0.05)
	for i in N:
		var p: int = MotionLib.PARENT[i]
		glob[i] = Basis(_out[i]) if p < 0 else glob[p] * Basis(_out[i])
	if _lean.length() > 0.002:      # наклон корпуса: таз чуть, спина больше
		var a := minf(_lean.length(), 0.4)
		var ax := Vector3.UP.cross(Vector3(_lean.x, 0, _lean.y).normalized())
		for i in N:
			var s := 0.0 if i >= 14 else (0.25 if i == 0 else (0.6 if i < 4 else (0.45 if i < 6 else 0.75)))
			if s > 0.0:
				glob[i] = Basis(ax, a * s) * glob[i]
	if _look > 0.0 and c.look > 0.0:      # бьёт — смотрит вперёд, а не в землю
		var f := glob[5] * Vector3.BACK
		var to := Vector3(f.x * 0.35, f.y * 0.3, maxf(f.z, 0.5)).normalized()
		var tq := Quaternion(f, to)
		for q: Array in [[4, 0.4], [5, 0.9]]:
			glob[q[0]] = Basis(Quaternion.IDENTITY.slerp(tq, float(q[1]) * c.look * _look)) * glob[q[0]]
	_look = move_toward(_look, 0.0 if _sw.is_empty() else 1.0, _dt / 0.12)
	var hip := rest + _hip_out * rest.y + Vector3(0, _dip / sc, 0)
	hip += Vector3(_lean.x, 0, _lean.y) * 0.12 / sc
	# ступни клипа
	var tg := [Vector3.ZERO, Vector3.ZERO]
	var pole := [Vector3.BACK, Vector3.BACK]
	for s in 2:
		var o := 14 + s * 4
		var th := hip + glob[0] * sk.get_bone_rest(_ids[o]).origin
		var kn := th + glob[o] * sk.get_bone_rest(_ids[o + 1]).origin
		var an := kn + glob[o + 1] * sk.get_bone_rest(_ids[o + 2]).origin
		if _state == "run" and _sw_legs() < 0.5:
			an += Vector3(sin(_dir), 0, cos(_dir)) * (Vector3(sin(_dir), 0, cos(_dir)).dot(an - Vector3(th.x, 0, th.z)) * (_reach - 1.0))
		an -= Vector3(0, minf(0.0, _dip) / sc * 1.0, 0)
		tg[s] = an
		var ax := (an - th).normalized()
		var b := (kn - th) - ax * (kn - th).dot(ax)
		pole[s] = b.normalized() if b.length() > 0.015 else glob[o] * Vector3.BACK
	var left := closed > 0.0 and (_state != "idle" or not _sw.is_empty())      # сорвался с места из стойки
	if left:
		closed = 0.0
	_toe_k = move_toward(_toe_k, 1.0 if _stand_go and closed > 0.0 else 0.0, _dt / 0.3)
	if _toe_k > 0.0 and stand != "":      # закрытая стойка: свои места ступней, колено смотрит за носком
		var w := smoothstep(0.0, 1.0, _toe_k)
		for s in 2:
			var o := 14 + s * 4
			var a: Array = ((StandPose.ALL[stand] as Dictionary)["feet"] as Dictionary)[["L", "R"][s]]
			_toe[s] = lerpf(_toe[s], float(a[2]) * _tune("toes"), 1.0 - exp(-_dt * 10.0))
			var yaw := Quaternion(Vector3.UP, deg_to_rad(_toe[s]) * (1.0 - 2.0 * s))
			if _stand_go and closed > 0.0:
				tg[s] = _stand_foot(s) + Vector3(0, sk.get_bone_global_rest(_ids[o + 2]).origin.y, 0)
			pole[s] = (pole[s] as Vector3).slerp(yaw * Vector3.BACK, w)
			for i in [o + 2, o + 3]:
				glob[i] = Basis(glob[i].get_rotation_quaternion().slerp(yaw, w))
	if VrmHero.on(sk):
		(sk.get_node("VrmHero") as VrmHero).relax(float((StandPose.ALL[stand] as Dictionary)["curl"]) * closed if closed > 0.0 else 0.0)
	var drop := _plant(tg, sc)
	for s in 2:      # ступни не прыгают в новую позу, а догоняют её
		if left:
			_ank_off[s] = (_ank[s] as Vector3) - (tg[s] as Vector3)
		_ank_off[s] = (_ank_off[s] as Vector3) * exp(-_dt * 20.0)
		tg[s] = (tg[s] as Vector3) + (_ank_off[s] as Vector3)
		_ank[s] = tg[s]
	_low = lerpf(_low, drop, 1.0 - exp(-_dt * 14.0))
	hip.y -= _low
	for s in 2:
		_leg(14 + s * 4, hip, tg[s], pole[s])
	# запись; k < 1 — делим позу с ProcRig
	for b: String in RIG:
		var i: int = RIG[b]
		var id := _ids[i]
		if id < 0:
			continue
		var p := sk.get_bone_parent(id)
		var pb := Basis.IDENTITY
		if p >= 0:
			var pi: int = RIG.get(sk.get_bone_name(p), -1)
			pb = glob[pi] * _down[pi] if pi >= 0 else Basis.IDENTITY
		var q := (pb.inverse() * glob[i] * _down[i]).get_rotation_quaternion()
		if k < 1.0:
			q = sk.get_bone_pose_rotation(id).slerp(q, k)
		sk.set_bone_pose_rotation(id, q)
	sk.set_bone_pose_position(_ids[0], sk.get_bone_pose_position(_ids[0]).lerp(hip, k))

func _sw_legs() -> float:
	return 0.0 if _sw.is_empty() else 1.0 - smoothstep(0.4, 1.6, _v)

func _leg(o: int, hip: Vector3, to: Vector3, pole: Vector3) -> void:
	var sk := rig.skel
	var r1 := sk.get_bone_rest(_ids[o + 1]).origin
	var r2 := sk.get_bone_rest(_ids[o + 2]).origin
	var a := hip + glob[0] * sk.get_bone_rest(_ids[o]).origin
	var l1 := r1.length()
	var l2 := r2.length()
	var v := to - a
	var d := clampf(v.length(), 0.05, (l1 + l2) * 0.998)
	var n := v.normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var pp := (pole - n * pole.dot(n)).normalized()
	var kn := a + n * l1 * ca + pp * l1 * sqrt(1.0 - ca * ca)
	glob[o] = Basis(rig._arc((glob[o] * r1).normalized(), (kn - a).normalized())) * glob[o]
	glob[o + 1] = Basis(rig._arc((glob[o + 1] * r2).normalized(), (a + n * d - kn).normalized())) * glob[o + 1]

# ступни: та, что на земле, стоит на месте мира; отстала далеко — переступает. Возвращает, насколько опустить таз
func _plant(tg: Array, sc: float) -> float:
	var sk := rig.skel
	var gt := sk.global_transform
	var inv := gt.affine_inverse()
	var drop := 0.0
	var c := conf()
	var run: bool = _state == "run" and _sw_legs() < 0.5
	if _was_at.distance_to(gt.origin) > 1.0:      # перенесли на другое место
		_feet = [{}, {}]
	_was_at = gt.origin
	var yaw := gt.basis.get_euler().y
	_spin = absf(angle_difference(_yaw, yaw)) / _dt > 7.0      # удар с оборотом: ступни крутятся вместе с героем
	_yaw = yaw
	if _state == "idle" and _sw.is_empty() and not (_feet[0] as Dictionary).is_empty() and not (_feet[1] as Dictionary).is_empty():
		var nn: Vector3 = gt.basis.orthonormalized().inverse() * ((_feet[0]["n"] as Vector3) + (_feet[1]["n"] as Vector3)) * 0.5
		var g := Vector3(nn.x, 0, nn.z)      # на склоне стоит уже: одна нога не задирается выше другой
		if g.length() > 0.05:
			var gn := g.normalized()
			for s in 2:
				tg[s] = (tg[s] as Vector3) - gn * (tg[s] as Vector3).dot(gn) * clampf(g.length() * 2.2, 0.0, 0.75)
	for s in 2:
		var f: Dictionary = _feet[s]
		var o := 14 + s * 4
		var ank := sk.get_bone_global_rest(_ids[o + 2]).origin.y
		var up: float = (tg[s] as Vector3).y - ank            # высота ступни в клипе
		var w := gt * Vector3((tg[s] as Vector3).x, 0, (tg[s] as Vector3).z)
		if f.is_empty():
			f.merge({"lock": false, "at": w, "off": Vector3.ZERO, "step": -1.0, "gy": 0.0, "last": w, "n": Vector3.UP})
		if not rig._ground or _state in ["air", "roll"] or _spin and not _sw.is_empty():
			f["lock"] = false
			f["off"] = Vector3.ZERO
			f["step"] = -1.0
			f["last"] = w
			continue
		var lag := (f["at"] as Vector3) - w
		f["at"] = w + Vector3(lag.x, 0, lag.z).limit_length(0.35) + Vector3(0, lag.y, 0)      # дальше нога не дотянется
		var down := up < c.contact * ank * 0.55 if run else true      # на бегу — по высоте, в ударе и приземлении — как у бойца в записи
		if not run and not _sw.is_empty():
			down = lib.planted(_sw["clip"], _sw_t, s)
			if not down:
				f["step"] = -1.0
		var pos := w
		if f["step"] >= 0.0:           # переступает на место
			f["step"] = float(f["step"]) + _dt / c.step_time
			var u := minf(1.0, f["step"])
			var e := u * u * (3.0 - 2.0 * u)
			pos = (f["at"] as Vector3).lerp(w, e)
			up = maxf(up, 0.0) + sin(u * PI) * 0.07 / sc
			if u >= 1.0 or run:
				f["step"] = -1.0
				f["lock"] = not run
				f["at"] = pos
				f["off"] = pos - w
		elif down and c.lock > 0.0:
			if not f["lock"]:
				f["lock"] = true
				f["at"] = f["last"] if (f["last"] as Vector3).distance_to(w) < 0.6 else w
			var gap := (w - (f["at"] as Vector3))
			gap.y = 0.0
			var far := 0.3 if run else (0.05 if _state == "idle" and _sw.is_empty() else 0.3)
			if gap.length() > far:
				if run:
					f["at"] = (f["at"] as Vector3) + gap * (1.0 - far / gap.length())
				elif float((_feet[1 - s] as Dictionary).get("step", -1.0)) < 0.0 or float((_feet[1 - s] as Dictionary)["step"]) > 0.7:
					var g2: float = (_feet[1 - s] as Dictionary).get("gap", 0.0)
					if gap.length() >= g2 or not _feet[1 - s].get("lock", false):
						f["step"] = 0.0
			f["gap"] = gap.length()
			pos = Vector3((f["at"] as Vector3).x, w.y, (f["at"] as Vector3).z).lerp(w, 1.0 - c.lock)
			f["off"] = pos - w
		else:
			if f["lock"]:
				f["lock"] = false
			f["off"] = (f["off"] as Vector3) * exp(-_dt * 14.0)
			f["gap"] = 0.0
			pos = w + (f["off"] as Vector3)
			if not run:      # быстро переставляет ногу — не волочит её по траве
				up += minf(0.07, (pos - (f["last"] as Vector3)).length() / _dt * 0.012) / sc
		f["last"] = pos
		var hit := rig._ray_down(Vector3(pos.x, rig.global_position.y, pos.z))
		var gy := 0.0
		var nn := Vector3.UP
		if not hit.is_empty():
			gy = (inv * (hit["position"] as Vector3)).y
			nn = hit["normal"]
		f["gy"] = lerpf(f["gy"], clampf(gy, -0.5 / sc, 0.5 / sc), 1.0 - exp(-_dt * 25.0))
		f["n"] = (f["n"] as Vector3).lerp(nn, 1.0 - exp(-_dt * 14.0)).normalized()
		var m := inv * pos
		tg[s] = Vector3(m.x, ank + maxf(up, -0.01) + float(f["gy"]), m.z)
		drop = maxf(drop, -float(f["gy"]))
		# подошва ложится по склону
		var ln := gt.basis.orthonormalized().inverse() * (f["n"] as Vector3)
		if ln.y > 0.6:
			var t := Basis(Quaternion(Vector3.UP, ln)) if ln.y < 0.9999 else Basis.IDENTITY
			var kk := 1.0 - clampf(up / 0.12, 0.0, 1.0)
			t = Basis.IDENTITY.slerp(t, kk)
			glob[o + 2] = t * glob[o + 2]
			glob[o + 3] = t * glob[o + 3]
	drop = clampf(drop, 0.0, rig.max_crouch / sc)
	# на крутом камне земля под ногой бывает у самого таза: так высоко ступню не поднимает
	for s in 2:
		var t: Vector3 = tg[s]
		var lift := maxf(0.0, float((_feet[s] as Dictionary)["gy"]))
		var top := (sk.get_bone_global_rest(_ids[14 + s * 4]).origin.y - drop) * 0.5
		tg[s] = Vector3(t.x, maxf(minf(t.y, top), t.y - lift), t.z)
	return drop
