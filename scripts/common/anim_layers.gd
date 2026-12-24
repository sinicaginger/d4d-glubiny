class_name AnimLayers
extends RefCounted
## Слои анимации поверх процедурной походки ProcRig: клипы и «живость» (HeroAnimDef, config/hero_anim.tres).
## Порядок: поза ProcRig → клипы по частям тела → дыхание, инерция, наклоны → ступни обратно на землю → плавный переход.
## Ни одной галочки — apply() ничего не трогает.

const LEGS := ["thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]
const PART := {"hips": "legs", "thigh_l": "legs", "shin_l": "legs", "foot_l": "legs", "thigh_r": "legs", "shin_r": "legs", "foot_r": "legs",
	"spine": "body", "chest": "body", "head": "head",
	"arm_l": "arms", "forearm_l": "arms", "hand_l": "arms", "arm_r": "arms", "forearm_r": "arms", "hand_r": "arms"}

var rig: ProcRig
var def_own: HeroAnimDef = null   # свои настройки (мастерская); null — общие config/hero_anim.tres
var no_clips := false             # показать без клипов (мастерская, вкладка «Процедурная»)
var off := false                  # эта модель — всегда как раньше (сравнение в мастерской)

var _b := {}                      # роль → кость
var _P: Array[Vector3] = []       # местные положения, повороты и общая поза этого кадра
var _Q: Array[Quaternion] = []
var _G: Array[Transform3D] = []
var _par := PackedInt32Array()
var _sub: Array[PackedInt32Array] = []
var _sgn := 1.0                   # модель смотрит в +Z или в −Z
var _t := 0.0
var _act := ""                    # действие сейчас
var _wt := {}                     # клип действия → насколько он уже включился
var _tm := {}                     # клип действия → время
var _cyc := 0.0                   # фаза шага 0..1 (0 — левая ступня встала)
var _air_t := 0.0
var _sw_from := 0.0
var _sw_prev := 0.0
var _tired := 0.0
var _breath := 0.0
var _vel := Vector3.ZERO          # сглаженная скорость и ускорение (мир)
var _acc := Vector3.ZERO
var _yaw := 0.0
var _yaw_v := 0.0
var _fall := 0.0
var _was_air := false
var _land := 0.0
var _land_v := 0.0
var _spring := {}                 # роль → [поворот, угловая скорость]
var _strafe := 0.0
var _low := 0.0
var _from_q: Array[Quaternion] = []
var _from_p := Vector3.ZERO
var _from_k := 1.0
var _from_len := 0.16
var _last_q: Array[Quaternion] = []
var _last_p := Vector3.ZERO
var _run_k := 0.0
var _ex := {}                     # часть тела → насколько её ведёт клип «точно как нарисовано»
var clip_steps := false           # шаги (звук) считает клип, а не ProcRig

func _init(r: ProcRig) -> void:
	rig = r
	var sk := rig.skel
	_sgn = 1.0 if rig.front_z else -1.0
	_b = rig._b.duplicate()
	for role: String in ["chest", "hand_l", "hand_r"]:
		_b[role] = sk.find_bone(AnimClips.BONES[role])
	for i in sk.get_bone_count():
		_par.append(sk.get_bone_parent(i))
	for i in _par.size():
		var sub := PackedInt32Array()
		for j in _par.size():
			var k := j
			while k >= 0 and k != i:
				k = _par[k]
			if k == i:
				sub.append(j)
		_sub.append(sub)
	_yaw = rig.global_rotation.y

func def() -> HeroAnimDef:
	return def_own if def_own != null else HeroAnimDef.current()

func active(npc: bool) -> bool:
	var d := def()
	return not off and d != null and d.any() and (d.for_npcs or not npc) and _b["hips"] >= 0

func _has(role: String) -> bool:
	return int(_b.get(role, -1)) >= 0

func _fk() -> void:
	for i in _par.size():
		var l := Transform3D(Basis(_Q[i]), _P[i])
		_G[i] = _G[_par[i]] * l if _par[i] >= 0 else l

# повернуть кость вокруг её сустава в осях модели
func _turn(role: String, b: Basis) -> void:
	if not _has(role):
		return
	var i: int = _b[role]
	var pb := _G[_par[i]].basis if _par[i] >= 0 else Basis()
	_Q[i] = (pb.inverse() * b * _G[i].basis).get_rotation_quaternion()
	for j: int in _sub[i]:   # сама кость и всё, что на ней держится
		var l := Transform3D(Basis(_Q[j]), _P[j])
		_G[j] = _G[_par[j]] * l if _par[j] >= 0 else l

func _action() -> String:
	if rig.sitting or rig._sit_k > 0.5:
		return "sit"
	if rig.climbing:
		return "climb"
	if not rig._ground and _air_t > 0.06:
		return "air"
	var spd := Vector2(rig._vel.x, rig._vel.z).length()
	var d := def()
	if d.walk_always and d.walk_on and not no_clips:
		return "walk" if spd > 0.25 else "idle"
	if d.clip_run_speed > 0.0 and (d.walk_on or d.run_on):
		if spd > d.clip_run_speed:
			return "run"
	elif rig._running or spd > rig.run_speed:
		return "run"
	return "walk" if spd > 0.25 else "idle"

func apply(dt: float) -> void:
	var d := def()
	AnimClips.hot()
	dt = clampf(dt, 0.0001, 0.2)
	_t += dt
	var sk := rig.skel
	var n := sk.get_bone_count()
	_P.resize(n)
	_Q.resize(n)
	_G.resize(n)
	for i in n:
		_P[i] = sk.get_bone_pose_position(i)
		_Q[i] = sk.get_bone_pose_rotation(i)
	_fk()
	var sc := maxf(sk.global_transform.basis.get_scale().y, 0.001)
	var fwd := Vector3(0, 0, _sgn)
	_motion(dt)
	var act := _action()
	var swing := rig._swing
	if swing > _sw_prev + 0.01:
		_sw_from = swing   # новый удар
	_sw_prev = swing
	if _act != "" and d.smooth and _last_q.size() == n and (act != _act or (swing <= 0.0) != (_sw_from <= 0.0)):
		_from_q = _last_q.duplicate()
		_from_p = _last_p
		_from_k = 0.0
		_from_len = minf(d.smooth_time, 0.08) if swing > 0.0 else d.smooth_time
	if swing <= 0.0:
		_sw_from = 0.0
	if act != _act:
		if act == "air" or act == "idle":
			_tm[act] = 0.0
		_act = act
	var ground_pose := act in ["idle", "walk", "run"]
	# где ступни по походке ProcRig
	var foot := {}
	var knee := {}
	for sd: String in ["_l", "_r"]:
		if _has("foot" + sd):
			foot[sd] = _G[_b["foot" + sd]].origin
			knee[sd] = fwd
	var flat := {}
	for sd: String in foot:
		flat[sd] = _G[_b["foot" + sd]].basis
	var wl := _clips(d, dt, act, swing, foot, knee, flat, ground_pose, sc)
	_live(d, dt, act, swing, foot, flat, wl, ground_pose, sc)
	# ноги: ступни возвращаются на свои места после всех поворотов корпуса
	for sd: String in foot:
		_leg(sd, foot[sd], knee[sd], flat[sd])
	var hi: int = _b["hips"]
	if _from_k < 1.0 and _from_q.size() == n:
		_from_k = minf(1.0, _from_k + dt / maxf(0.01, _from_len))
		var e := _from_k * _from_k * (3.0 - 2.0 * _from_k)
		for i in n:
			_Q[i] = _from_q[i].slerp(_Q[i], e)
		_P[hi] = _from_p.lerp(_P[hi], e)
	for i in n:
		sk.set_bone_pose_rotation(i, _Q[i].normalized())
		sk.set_bone_pose_position(i, _P[i])
	_last_q = _Q.duplicate()
	_last_p = _P[hi]

# скорость, ускорение, поворот, приземление
func _motion(dt: float) -> void:
	var v := rig._vel
	var k := 1.0 - exp(-dt * 12.0)
	var nv := _vel.lerp(Vector3(v.x, 0, v.z), k)
	_acc = _acc.lerp((nv - _vel) / dt, 1.0 - exp(-dt * 10.0)).limit_length(30.0)
	_vel = nv
	var y := rig.global_rotation.y
	_yaw_v = lerpf(_yaw_v, clampf(wrapf(y - _yaw, -PI, PI) / dt, -8.0, 8.0), 1.0 - exp(-dt * 9.0))
	_yaw = y
	var spd := Vector2(v.x, v.z).length()
	_tired = move_toward(_tired, 1.0 if spd > rig.run_speed else 0.0, dt / (6.0 if spd > rig.run_speed else 10.0))
	if rig._ground:
		if _was_air and _air_t > 0.12:
			_land_v = -clampf(absf(_fall) * 0.22, 0.25, 2.6)
			if def().land:
				for leg: Dictionary in rig._legs:
					leg["planted"] = Vector3.INF   # ступни встают под героя, а не тянутся с места прыжка
		_air_t = 0.0
		_was_air = false
	else:
		_air_t += dt
		_was_air = true
		_fall = minf(v.y, 0.0)

# ---------- клипы ----------

# подмешивает клипы. Возвращает, насколько ноги ведёт клип (0..1)
func _clips(d: HeroAnimDef, dt: float, act: String, swing: float, foot: Dictionary, knee: Dictionary, flat: Dictionary, ground_pose: bool, sc: float) -> float:
	var use: Array = []   # [клип, настройка, время, сила]
	var spd := Vector2(rig._vel.x, rig._vel.z).length()
	var fade := dt / maxf(0.02, d.smooth_time)
	var cad := 1.0
	clip_steps = false
	_ex = {"legs": 0.0, "body": 0.0, "head": 0.0, "arms": 0.0, "hit": 0.0}
	for a: String in HeroAnimDef.ACTIONS:
		var cd: HeroClipDef = d.get(a)
		var now := act == a if a != "attack" else swing > 0.0
		var c := AnimClips.clip(cd.clip) if d.get(a + "_on") and cd != null and not no_clips else {}
		var w := move_toward(float(_wt.get(a, 0.0)), 1.0 if now and not c.is_empty() else 0.0, fade * (2.0 if a == "attack" else 1.0))
		_wt[a] = w
		if c.is_empty() or w <= 0.0:
			continue
		var ln: float = c["len"]
		var t := float(_tm.get(a, 0.0))
		if a == "attack":
			if now:
				t = lerpf(cd.from, cd.to, clampf(1.0 - swing / maxf(0.01, _sw_from), 0.0, 1.0)) * ln
		elif a == "walk" or a == "run":
			if now:
				cad = _cadence(d, dt, a, cd, c, spd, sc)
			t = fposmod(_cyc + float(c["foot0"]), 1.0) * ln
		elif a == "air":
			t = minf(lerpf(cd.from, cd.to, 1.0) * ln, cd.from * ln + _air_t * cd.speed) if now else t
		elif a == "climb":
			t = fposmod(rig._cp / TAU * cd.speed, 1.0) * ln
		else:
			t = fposmod(t + dt * cd.speed, ln) if bool(c["loop"]) else minf(ln, t + dt * cd.speed)
		_tm[a] = t
		use.append([c, cd, t, w])
		if cd.exact and cd.mode == 0:
			for part: String in ["legs", "body", "head", "arms"]:
				_ex[part] = minf(1.0, float(_ex[part]) + w * cd.share(part))
			if a == "attack":
				_ex["hit"] = w * cd.share("body")
	if use.is_empty():
		_strafe = 0.0
		return 0.0
	# среднее из клипов «вместо» по каждой кости
	var clq := {}
	var clw := {}
	var hipd := Vector3.ZERO
	for role: String in PART:
		if not _has(role):
			continue
		var sum := 0.0
		var q := Quaternion()
		for u: Array in use:
			var cd: HeroClipDef = u[1]
			if cd.mode != 0:
				continue
			var w: float = float(u[3]) * cd.share(PART[role])
			if w <= 0.0:
				continue
			var cq := AnimClips.rot(u[0], role, u[2])
			# обычные клипы — в среднем по силе; удар ложится сверху
			var hit := cd == d.attack
			var share := 1.0 if sum <= 0.0 else (w if hit else w / (sum + w))
			sum = maxf(sum, w) if hit else sum + w
			q = q.slerp(cq, share)
			if role == "hips":
				hipd = hipd.lerp(AnimClips.hips(u[0], u[2]), share)
		if sum > 0.0:
			clq[role] = _to_rig(role, q)
			clw[role] = minf(1.0, sum)
	var wl := float(clw.get("hips", 0.0))
	var rest_hip := rig.skel.get_bone_rest(_b["hips"]).origin
	var kleg := rest_hip.y / 0.92   # длинные ноги — больше размах таза
	if _sgn < 0.0:
		hipd = Vector3(-hipd.x, hipd.y, -hipd.z)
	# боком и назад: таз — по ходу движения
	var back := false
	if d.clip_strafe and wl > 0.0 and ground_pose and spd > 0.4:
		var lv := rig.skel.global_transform.basis.inverse() * Vector3(rig._vel.x, 0, rig._vel.z)
		var a := atan2(lv.x * _sgn, lv.z * _sgn)
		back = absf(a) > deg_to_rad(110.0)
		if back:
			a = wrapf(a + PI, -PI, PI)
		_strafe = lerp_angle(_strafe, clampf(a, -1.4, 1.4), 1.0 - exp(-dt * 10.0))
	else:
		_strafe = lerpf(_strafe, 0.0, 1.0 - exp(-dt * 10.0))
	# ступни и колени чистого клипа
	if wl > 0.0:
		var g := {}
		var turn := Basis(Vector3.UP, _strafe)
		for role: String in ["hips"] + LEGS:
			if not _has(role):
				continue
			var i: int = _b[role]
			var r := rig.skel.get_bone_rest(i)
			var bq := Basis(clq.get(role, r.basis.get_rotation_quaternion()) as Quaternion)
			g[role] = Transform3D(turn * bq, rest_hip + hipd * kleg) if role == "hips" else (g[AnimClips.PARENT[role]] as Transform3D) * Transform3D(bq, r.origin)
		var inv := rig.skel.global_transform.affine_inverse()
		var dir := turn * Vector3(0, 0, _sgn)
		var drop := 0.0
		var tg := {}
		for sd: String in foot:
			var f: Vector3 = (g["foot" + sd] as Transform3D).origin
			var along := (f - rest_hip).dot(dir)
			f += dir * along * (cad - 1.0)
			var ry := rig.skel.get_bone_global_rest(_b["foot" + sd]).origin.y
			if d.clip_ground and ground_pose:
				var gy := 0.0
				var hit := rig._ray_down(rig.skel.global_transform * Vector3(f.x, 0, f.z))
				if not hit.is_empty():
					gy = (inv * (hit["position"] as Vector3)).y
				f.y = maxf(f.y, ry) + gy
				drop = maxf(drop, -gy)
			tg[sd] = f
		_low = lerpf(_low, clampf(drop, 0.0, rig.max_crouch / sc), 1.0 - exp(-dt * 14.0))
		var hi: int = _b["hips"]
		_P[hi] = _P[hi].lerp(rest_hip + hipd * kleg - Vector3(0, _low, 0), wl)
		clq["hips"] = Quaternion(turn.get_rotation_quaternion()) * (clq["hips"] as Quaternion)
		if clq.has("spine"):
			var hq: Quaternion = clq["hips"]
			clq["spine"] = hq.inverse() * turn.get_rotation_quaternion().inverse() * hq * (clq["spine"] as Quaternion)
		for sd: String in foot:
			foot[sd] = (foot[sd] as Vector3).lerp(tg[sd], wl)
			var th: Vector3 = (g["thigh" + sd] as Transform3D).origin
			var kn: Vector3 = (g["shin" + sd] as Transform3D).origin
			var an: Vector3 = (g["foot" + sd] as Transform3D).origin
			var ax := (an - th).normalized()
			var side := (kn - th) - ax * (kn - th).dot(ax)
			var pole := side.normalized() if side.length() > 0.02 else dir
			knee[sd] = (knee[sd] as Vector3).lerp(pole, wl)
			flat[sd] = (flat[sd] as Basis).orthonormalized().slerp((g["foot" + sd] as Transform3D).basis.orthonormalized(), wl)
		_clip_steps(act, wl)
	for role: String in clq:
		var i: int = _b[role]
		_Q[i] = _Q[i].slerp(clq[role], clw[role])
	# клипы «поверх»: их поворот прибавляется к позе
	for u: Array in use:
		var cd: HeroClipDef = u[1]
		if cd.mode != 1:
			continue
		var before := {}
		_fk()
		for sd: String in foot:
			before[sd] = _G[_b["foot" + sd]].origin
		for role: String in PART:
			var w: float = float(u[3]) * cd.share(PART[role])
			if w <= 0.0 or not _has(role):
				continue
			var i: int = _b[role]
			var r := rig.skel.get_bone_rest(i).basis.get_rotation_quaternion()
			var add := r.inverse() * _to_rig(role, AnimClips.rot(u[0], role, u[2]))
			_Q[i] = _Q[i] * Quaternion().slerp(add, w)
		_fk()
		for sd: String in foot:
			foot[sd] = (foot[sd] as Vector3) + _G[_b["foot" + sd]].origin - (before[sd] as Vector3)
	_fk()
	return wl

# поворот клипа (оси hero_rig: смотрит в +Z, кости без поворота) → местный поворот кости этой модели
func _to_rig(role: String, q: Quaternion) -> Quaternion:
	if _sgn < 0.0:
		q = Quaternion(-q.x, q.y, -q.z, q.w)   # та же поза, развёрнутая лицом в −Z
	var i: int = _b[role]
	var r := rig.skel.get_bone_global_rest(i).basis.get_rotation_quaternion()
	var pr := rig.skel.get_bone_global_rest(_par[i]).basis.get_rotation_quaternion() if _par[i] >= 0 else Quaternion()
	return pr.inverse() * q * r

# фаза шага. Ноги целиком из клипа — по пройденному пути; иначе в такт ногам ProcRig. Возвращает растяжение шага
func _cadence(d: HeroAnimDef, dt: float, a: String, cd: HeroClipDef, c: Dictionary, spd: float, sc: float) -> float:
	if cd.share("legs") >= 0.99 and cd.mode == 0:
		var ln: float = c["len"]
		var ratio := spd / maxf(0.1, float(c["walk_speed"]) * sc * rig.skel.get_bone_rest(_b["hips"]).origin.y / 0.92)
		var st := clampf(pow(ratio, 0.4), 0.55, 1.45) if d.clip_stretch and not cd.exact else 1.0
		var rate := clampf(ratio / st, 0.3, 4.5 if cd.exact else 3.0) * cd.speed
		var lv := rig.skel.global_transform.basis.inverse() * rig._vel
		if d.clip_strafe and absf(atan2(lv.x * _sgn, lv.z * _sgn)) > deg_to_rad(110.0):
			rate = -rate
		_cyc = fposmod(_cyc + rate * dt / ln, 1.0)
		clip_steps = true
		return st / cd.speed if cd.speed > 1.0 else st
	var want := _cyc
	if rig._running:
		want = rig._rp / TAU
	else:
		for leg: Dictionary in rig._legs:
			if bool(leg["stepping"]):
				want = 0.5 * clampf(float(leg["t"]), 0.0, 1.0) + (0.5 if String(leg["side"]) == "l" else 0.0)
	var df := wrapf(want - _cyc, -0.5, 0.5)
	_cyc = fposmod(_cyc + df * (1.0 - exp(-dt * 18.0)), 1.0)
	return 1.0

# звук шага — когда ступня клипа встаёт на землю
var _step_half := 0
func _clip_steps(act: String, wl: float) -> void:
	if not clip_steps or wl < 0.5 or not (act == "walk" or act == "run"):
		clip_steps = false
		return
	var h := int(_cyc * 2.0)
	if h != _step_half:
		_step_half = h
		rig.steps += 1
		rig.step_at = rig.global_position

# ---------- живость ----------

func _live(d: HeroAnimDef, dt: float, act: String, swing: float, foot: Dictionary, flat: Dictionary, wl: float, ground_pose: bool, sc: float) -> void:
	var spd := Vector2(rig._vel.x, rig._vel.z).length()
	var mv := clampf(spd / 2.0, 0.0, 1.0)
	var still := (1.0 - mv) if act == "idle" or act == "sit" else 0.0
	var hi: int = _b["hips"]
	var right := Vector3(_sgn, 0, 0)   # вокруг неё плюс — наклон вперёд
	var fwd := Vector3(0, 0, _sgn)
	var chest := "chest" if _has("chest") else "spine"
	# части, которые ведёт клип «точно как нарисовано», не трогаем
	var fb := 1.0 - float(_ex.get("body", 0.0))
	var fh := 1.0 - float(_ex.get("head", 0.0))
	var fa := 1.0 - float(_ex.get("arms", 0.0))
	if d.land:
		# пружина коленей после приземления
		var left := dt
		while left > 0.0:
			var h := minf(left, 1.0 / 90.0)
			_land_v += (-_land * 170.0 - _land_v * 17.0) * h
			_land += _land_v * h
			left -= h
		_land = clampf(_land, -0.3, 0.05)
		if absf(_land) > 0.001 and ground_pose:
			_P[hi] += Vector3(0, _land * d.land_power / sc, 0)
			_fk()
			_turn("spine", Basis(right, -_land * 1.3 * d.land_power))
	if d.sway and still > 0.0 and act == "idle":
		var s := sin(_t * 0.55) * 0.7 + sin(_t * 0.23 + 1.0) * 0.5
		var k := d.sway_power * still * fb
		_P[hi] += Vector3(s * 0.035 * k, -absf(s) * 0.008 * k, 0)
		_fk()
		_turn("hips", Basis(Vector3(0, 0, 1), s * 0.045 * k) * Basis(Vector3.UP, sin(_t * 0.31) * 0.06 * k))
		_turn("spine", Basis(Vector3(0, 0, 1), -s * 0.075 * k))
		_turn("head", Basis(Vector3.UP, (sin(_t * 0.37) + sin(_t * 0.17 + 2.0)) * 0.09 * k))
	if d.twist and mv > 0.0 and ground_pose and foot.has("_l") and foot.has("_r"):
		var s := clampf(((foot["_l"] as Vector3) - (foot["_r"] as Vector3)).dot(fwd) / 0.6, -1.0, 1.0)
		var k := d.twist_power * mv * (1.0 - wl) * fb
		_turn("hips", Basis(Vector3.UP, -s * 0.12 * k))
		_turn("spine", Basis(Vector3.UP, s * 0.2 * k))
		_turn(chest, Basis(Vector3.UP, s * 0.14 * k))
		_turn("head", Basis(Vector3.UP, -s * 0.2 * k))
	if d.lean_move and ground_pose:
		var a := rig.skel.global_transform.basis.orthonormalized().inverse() * _acc
		a.y = 0.0
		if a.length() > 0.1:
			var ang := clampf(a.length() * 0.018, 0.0, 0.34) * d.lean_move_power * fb
			var ax := Vector3.UP.cross(a.normalized())
			_turn("hips", Basis(ax, ang * 0.35))
			_turn("spine", Basis(ax, ang * 0.65))
	var hit := 1.0 - float(_ex.get("hit", 0.0))
	if d.attack_body and swing > 0.0 and hit > 0.0:
		var t := clampf(1.0 - swing / maxf(0.01, _sw_from), 0.0, 1.0)
		var env := clampf(swing * 6.0, 0.0, 1.0) * clampf(t * 8.0, 0.0, 1.0) * hit
		var turn := lerpf(-0.55, 0.5, smoothstep(0.1, 0.65, t)) * env * d.attack_body_power
		_P[hi] += (fwd * 0.05 * smoothstep(0.1, 0.5, t) - Vector3(0, 0.05, 0)) * env * d.attack_body_power
		_fk()
		_turn("hips", Basis(Vector3.UP, turn * 0.35))
		_turn("spine", Basis(Vector3.UP, turn * 0.35) * Basis(right, 0.12 * env))
		_turn(chest, Basis(Vector3.UP, turn * 0.3))
		_turn("head", Basis(Vector3.UP, -turn * 0.8))
		_turn("arm_l", Basis(right, turn * 0.8) * Basis(fwd, _out("arm_l") * 0.25 * env))
	if d.arms_loose and act != "climb" and act != "sit":
		var k := d.arms_loose_power * fa
		for sd: String in ["_l", "_r"]:
			if sd == "_r" and swing > 0.0:
				continue
			_turn("arm" + sd, Basis(fwd, _out("arm" + sd) * 0.1 * k))
			_turn("forearm" + sd, Basis(right, -0.28 * k) * Basis(fwd, -_out("arm" + sd) * 0.1 * k))
			_turn("hand" + sd, Basis(right, -0.12 * k))
	if d.arms_follow:
		_follow(d.arms_follow_power * fa, dt, swing, act)
	if d.head_steady and _has("head") and act != "climb":
		var i: int = _b["head"]
		var rest := rig.skel.get_bone_global_rest(i).basis.orthonormalized()
		var now := _G[i].basis.orthonormalized()
		# наклоны гасятся, поворот влево-вправо остаётся
		var rel := now * rest.inverse()
		var f := rel * fwd
		var level := Basis(Vector3.UP, atan2(f.x * _sgn, f.z * _sgn)) * rest
		_turn("head", now.slerp(level, d.head_steady_power * fh) * now.inverse())
	if d.head_turn and act != "climb":
		var a := clampf(_yaw_v * 0.13, -0.6, 0.6) * d.head_turn_power * fh
		_turn(chest, Basis(Vector3.UP, a * 0.25 * fb))
		_turn("head", Basis(Vector3.UP, a * 0.75))
	# свой наклон головы — после «ровной головы», чтобы она его не гасила
	_run_k = move_toward(_run_k, 1.0 if act == "run" else 0.0, dt / 0.25)
	var tilt := d.head_pitch + d.head_pitch_run * _run_k
	if _has("head") and (tilt != 0.0 or d.head_roll != 0.0 or d.head_yaw != 0.0):
		var side := signf(rig.skel.get_bone_global_rest(_b["arm_l"]).origin.x) if _has("arm_l") else 1.0
		_turn("head", Basis(Vector3.UP, deg_to_rad(d.head_yaw)) * Basis(right, deg_to_rad(tilt)) * Basis(Vector3(0, 0, 1), -side * deg_to_rad(d.head_roll)))
	if d.foot_roll and ground_pose and mv > 0.0:
		_roll(d.foot_roll_power * mv * (1.0 - wl), foot, flat, right, fwd)
	if d.breathe:
		_breathe(d, dt, still, swing, right, fwd, chest)

# в какую сторону от тела рука (+1 / −1 вокруг оси вперёд)
func _out(role: String) -> float:
	return signf(rig.skel.get_bone_global_rest(_b[role]).origin.x) * _sgn if _has(role) else 1.0

# вдох быстрее, выдох длиннее, маленькая пауза. Грудь и плечи поднимаются, корпус чуть откидывается, локти расходятся
func _breathe(d: HeroAnimDef, dt: float, still: float, swing: float, right: Vector3, fwd: Vector3, chest: String) -> void:
	var tired := _tired if d.breathe_tired else 0.0
	_breath = fposmod(_breath + dt * d.breathe_rate / 60.0 * (1.0 + 1.3 * tired), 1.0)
	var b := smoothstep(0.0, 0.4, _breath) * (1.0 - smoothstep(0.45, 0.92, _breath))
	var k := (b - 0.35) * d.breathe_power * (1.0 + 0.8 * tired) * maxf(still, 0.35 * tired) * (0.3 if swing > 0.0 else 1.0)
	if absf(k) < 0.0001:
		return
	_P[_b[chest]] += Vector3(0, 0.03 * k, 0)
	for sd: String in ["_l", "_r"]:
		if _has("arm" + sd):
			_P[_b["arm" + sd]] += Vector3(0.012 * _out("arm" + sd) * _sgn, 0.02, 0) * k
	_P[_b["hips"]] += Vector3(0, 0.006 * k, 0)
	_fk()
	_turn(chest, Basis(right, -0.07 * k))
	if _has("head"):
		_turn("head", Basis(right, 0.045 * k))
	for sd: String in ["_l", "_r"]:
		_turn("arm" + sd, Basis(fwd, _out("arm" + sd) * 0.09 * k) * Basis(right, 0.05 * k))

# пружины на плечах и локтях: рука догоняет нужный поворот с опозданием и проскакивает
func _follow(power: float, dt: float, swing: float, act: String) -> void:
	var la := rig.skel.global_transform.basis.orthonormalized().inverse() * _acc
	for q: Array in [["arm_l", 260.0, 19.0], ["forearm_l", 150.0, 12.0], ["arm_r", 260.0, 19.0], ["forearm_r", 150.0, 12.0]]:
		var role: String = q[0]
		if not _has(role):
			continue
		if (role.ends_with("_r") and swing > 0.0) or act == "climb" or power <= 0.02:
			_spring.erase(role)
			continue
		var i: int = _b[role]
		var soft := 1.0 / maxf(0.25, power)
		var goal := _Q[i]
		if role.begins_with("arm"):
			# разгон отбрасывает руки назад, торможение — вперёд, поворот — в сторону
			var push := -la * 0.012 * power
			var ax := Vector3.UP.cross(push.limit_length(0.35))
			var pb := _G[_par[i]].basis.orthonormalized()
			if ax.length() > 0.0005:
				goal = (pb.inverse() * Basis(ax.normalized(), -ax.length()) * pb).get_rotation_quaternion() * goal
		if not _spring.has(role):
			_spring[role] = [goal, Vector3.ZERO]
		var s: Array = _spring[role]
		var cur: Quaternion = s[0]
		var om: Vector3 = s[1]
		var left := dt
		while left > 0.0:
			var h := minf(left, 1.0 / 90.0)
			left -= h
			var df := (goal * cur.inverse()).normalized()
			if df.w < 0.0:
				df = -df
			var ang := df.get_angle()
			var v := df.get_axis() * ang if ang > 0.0001 else Vector3.ZERO
			om += (v * float(q[1]) * soft - om * float(q[2]) * sqrt(soft)) * h
			var step := om * h
			if step.length() > 0.00001:
				cur = (Quaternion(step.normalized(), step.length()) * cur).normalized()
		if cur.angle_to(goal) > 1.3:
			cur = goal.slerp(cur, 1.3 / cur.angle_to(goal))
			om *= 0.5
		_spring[role] = [cur, om]
		_Q[i] = cur
	_fk()

# ступня впереди — на пятке, позади — на носке
func _roll(k: float, foot: Dictionary, flat: Dictionary, right: Vector3, fwd: Vector3) -> void:
	if k <= 0.0:
		return
	var dir := rig.skel.global_transform.basis.orthonormalized().inverse() * rig._vel
	var along := clampf(dir.dot(fwd) / maxf(0.1, dir.length()), -1.0, 1.0)   # боком переката нет
	for sd: String in foot:
		var f: Vector3 = foot[sd]
		var ry := rig.skel.get_bone_global_rest(_b["foot" + sd]).origin.y
		var u := clampf((f - _G[_b["hips"]].origin).dot(fwd) / 0.4, -1.2, 1.2) * along
		var lift := clampf((f.y - ry) / 0.15, 0.0, 1.0)
		var p := 0.0
		if u > 0.0:
			p = -0.38 * smoothstep(0.35, 1.0, u)
		else:
			p = 0.75 * smoothstep(0.15, 1.0, -u) * lerpf(1.0, 0.8, lift)
		p *= k
		flat[sd] = Basis(right, p) * (flat[sd] as Basis)
		# поворот идёт вокруг носка или пятки, поэтому щиколотка приподнимается
		foot[sd] = f + Vector3(0, (0.13 * sin(p) if p > 0.0 else 0.05 * sin(-p)) * (1.0 - lift), 0)

# ---------- нога: две кости к точке ----------

func _leg(sd: String, target: Vector3, pole: Vector3, foot_b: Basis) -> void:
	if not (_has("thigh" + sd) and _has("shin" + sd)):
		return
	var t: int = _b["thigh" + sd]
	var s: int = _b["shin" + sd]
	var f: int = _b["foot" + sd]
	var a := _G[t].origin
	var l1 := _P[s].length()
	var l2 := _P[f].length()
	var to := target - a
	if l1 < 0.0001 or l2 < 0.0001 or to.length() < 0.0001:
		return
	var dist := clampf(to.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.999)
	var dir := to.normalized()
	var ca := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var pp := pole - dir * pole.dot(dir)
	pp = pp.normalized() if pp.length() > 0.001 else Vector3(0, 0, _sgn)
	var kn := a + dir * l1 * ca + pp * l1 * sqrt(1.0 - ca * ca)
	_turn("thigh" + sd, Basis(rig._arc((_G[t].basis * _P[s]).normalized(), (kn - a).normalized())))
	_turn("shin" + sd, Basis(rig._arc((_G[s].basis * _P[f]).normalized(), (a + dir * dist - _G[s].origin).normalized())))
	_turn("foot" + sd, foot_b.orthonormalized() * _G[f].basis.orthonormalized().inverse())
