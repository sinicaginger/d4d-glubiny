class_name HeroStrike
extends RefCounted
## УДАР ВСЕМ ТЕЛОМ поверх любой позы героя (походка ProcRig, свои клипы): замах, выпад вперёд, возврат.
## Числа — game_config «Бой: удар героя, щит, пинок», поля strike_…. Ведёт ProcRig: begin() на новый удар, apply() каждый кадр.
## Клинок проходит середину взмаха ровно в миг попадания (game_config hero_hit_moment).
## Если на удар поставлен свой клип (config/hero_anim.tres, attack_on), выпад не включается: клип играет как нарисован.

const SLASH := 1   # рубящий удар рукой
const SHOT := 2    # выстрел и заклинание: рука выбрасывается вперёд
# виды взмаха без оружия (form): кулаки по шагам серии и бросок из-за головы
const JAB := 5
const CROSS := 6
const HOOK := 7
const THROW := 8
const BASE := {JAB: 1, CROSS: 1, HOOK: 3, THROW: 2}   # на какой прежний взмах похожи — для фигур без записанных движений

var rig: ProcRig
# ставит игра (take)
var on := false
var kind := SLASH
var alternate := true
var lunge := 0.35      # м
var lean := 0.35       # рад
var twist := 0.7       # рад
var hit := 0.22        # доля взмаха, когда удар попадает
var power := 1.0       # завершающий удар серии — больше 1
var hold := false      # F10: замереть, чтобы поправить хват оружия
var form := -1         # вид взмаха: −1 — как в game_config, 0 наискось, 1 укол, 2 сверху вниз, 3 вбок, 4 вбок с оборотом, дальше — JAB…THROW
var charge := 0.0      # держит набранный замах (заряженный удар), 0…1
# сам удар
var side := 1.0        # 1 — справа налево, −1 — обратный, слева направо
var _from := 1.0       # с какого значения начался взмах
var _age := 99.0       # сколько прошло с начала прошлого удара, с
var _snap: Array[Quaternion] = []   # поза прошлого удара, если новый начался раньше, чем тот закончился
var _snap_p := Vector3.ZERO
var _live := false

func _init(r: ProcRig) -> void:
	rig = r

## числа из game_config
func take(cfg: GameConfig) -> void:
	on = cfg.strike_body
	lunge = cfg.strike_lunge
	lean = deg_to_rad(cfg.strike_lean)
	twist = deg_to_rad(cfg.strike_twist)
	alternate = cfg.strike_alternate
	hit = cfg.hero_hit_moment

## этот удар — всем телом (иначе — старый взмах одной рукой)
func active() -> bool:
	if not on or kind == 0 or rig._b["hips"] < 0 or rig._b["spine"] < 0:
		return false
	var d := rig.layers.def() if rig.layers != null else null
	return d == null or not (rig.layers.active(false) and d.attack_on and not rig.layers.no_clips)

## время идёт; swing — сколько осталось взмаха, was — сколько было кадр назад
func drive(dt: float, swing: float, was: float) -> void:
	_age += dt
	if swing <= was + 0.01 or hold:
		return
	_from = swing
	side = -side if alternate and kind == SLASH and _age < 1.3 and form in [-1, 0, 3, 4] else 1.0
	_age = 0.0
	_snap.clear()
	if _live:
		for i in rig.skel.get_bone_count():
			_snap.append(rig.skel.get_bone_pose_rotation(i))
		_snap_p = rig.skel.get_bone_pose_position(rig._b["hips"])

func apply() -> void:
	_live = false
	var swing := rig._swing
	if (swing <= 0.0 and charge <= 0.0) or not active():
		return
	_live = true
	if swing <= 0.0:   # заряжает: стоит в набранном замахе
		side = 1.0
		_pose(charge, -1.15, 0.0, 0.0)
		return
	var h := clampf(hit, 0.08, 0.6)
	var p := clampf(1.0 - swing / maxf(0.01, _from), 0.0, 1.0)
	if hold:   # F10: 0.9 — замах, 0.5 — попадание, 0.15 — конец взмаха
		p = h * 0.55 if swing > 0.7 else (h if swing > 0.3 else h * 1.5)
	var wind := smoothstep(0.0, h * 0.55, p)                  # набрал замах
	# удар: разгоняется до попадания (0.5 — клинок прямо перед собой), потом мягко гаснет
	var q := clampf(inverse_lerp(h * 0.55, h, p), 0.0, 1.0)
	var r := clampf(inverse_lerp(h, h * 2.0, p), 0.0, 1.0)
	var go := q * q * 0.5 if p < h else 1.0 - 0.5 * (1.0 - r) * (1.0 - r)
	var back := smoothstep(clampf(h * 2.0, 0.5, 0.8), 1.0, p)       # возврат
	if kind == SHOT:   # снаряд вылетает сразу — рука уже впереди
		wind = smoothstep(0.0, 0.14, p)
		go = wind
	var k := (1.0 if not _snap.is_empty() else wind) * (1.0 - back)
	var s := lerpf(-1.0, 1.0, go)                              # −1 — замах, 1 — конец удара
	_pose(k, s, go, back)
	if not _snap.is_empty() and wind < 1.0:
		var sk := rig.skel
		for i in mini(_snap.size(), sk.get_bone_count()):
			sk.set_bone_pose_rotation(i, _snap[i].slerp(sk.get_bone_pose_rotation(i), wind))
		var hi: int = rig._b["hips"]
		sk.set_bone_pose_position(hi, _snap_p.lerp(sk.get_bone_pose_position(hi), wind))

# повернуть кость (и всё, что на ней) вокруг её сустава в осях модели
func _turn(i: int, b: Basis) -> void:
	if i >= 0:
		_put(i, b * rig.skel.get_bone_global_pose(i).basis)

func _put(i: int, global: Basis) -> void:
	var par := rig.skel.get_bone_parent(i)
	var pb := rig.skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
	rig.skel.set_bone_pose_rotation(i, (pb.inverse() * global).orthonormalized().get_rotation_quaternion())

func _pose(k: float, s: float, go: float, back: float) -> void:
	var sk := rig.skel
	var b := rig._b
	var sgn := 1.0 if rig.front_z else -1.0
	var fwd := Vector3(0, 0, sgn)
	var right := Vector3.RIGHT * sgn          # вокруг неё плюс — наклон вперёд
	var sc := maxf(sk.global_transform.basis.get_scale().y, 0.001)
	var hips: int = b["hips"]
	var slash := kind == SLASH
	var sd := side if slash else 1.0
	var spd := Vector2(rig._vel.x, rig._vel.z).length()
	# на бегу и в прыжке ноги заняты своим делом: выпад делает корпус
	var stand := (1.0 - smoothstep(0.4, 1.8, spd)) if rig._ground else 0.0
	var feet: Array[Vector3] = []
	var soles: Array[Basis] = []
	for leg: Dictionary in rig._legs:
		var fg := sk.get_bone_global_pose(int(leg["foot"]))
		feet.append(fg.origin)
		soles.append(fg.basis)
	# корпус: в замахе чуть назад, в ударе вперёд и вниз
	var reach := lunge / sc * power * (1.0 if slash else 0.45)
	var f := lerpf(-0.22 if slash else 0.0, 1.0, go) * k
	var mv := fwd * reach * f * lerpf(0.4, 1.0, stand)
	var drop := reach * 0.42 * go * k * stand
	sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips) + mv - Vector3(0, drop, 0))
	var tw := s * sd * twist * k * (1.0 if slash else 0.6)
	var ln := lerpf(-0.35 if slash else 0.0, 1.0, go) * lean * k * power * (1.0 if slash else 0.5)
	var head: int = b["head"]
	var hb := sk.get_bone_global_pose(head).basis if head >= 0 else Basis()
	_turn(hips, Basis(Vector3.UP, tw * 0.35) * Basis(right, ln * 0.25))
	_turn(b["spine"], Basis(Vector3.UP, tw * 0.65) * Basis(right, ln * 0.75))
	if head >= 0:   # голова смотрит на врага
		_put(head, Basis(Vector3.UP, tw * 0.2) * Basis(right, ln * 0.35) * hb)
	_arms(k, go, sd, tw, ln, sgn, right, slash)
	# ноги: при рубящем справа шагает правая, при обратном — левая; задняя стоит и встаёт на носок
	rig._g.clear()
	for i in sk.get_bone_count():
		rig._g[i] = sk.get_bone_global_pose(i)
	for i in rig._legs.size():
		var leg: Dictionary = rig._legs[i]
		var lead := (String(leg["side"]) == "r") == (sd > 0.0)
		var t := feet[i]
		var st := go * (1.0 - back)
		if lead:
			t += fwd * reach * 1.45 * st * stand
			t.y += 0.09 / sc * (sin(go * PI) + 0.6 * sin(back * PI)) * stand
		else:
			t += (fwd * 0.05 + Vector3(0, 0.05, 0)) / sc * st * stand
		t += mv * (1.0 - stand)   # на ходу ступни едут вместе с телом
		var pole := (fwd + Vector3(sk.get_bone_global_rest(int(leg["foot"])).origin.x * 0.6, 0, 0)).normalized()
		rig._two_bone(int(leg["thigh"]), int(leg["shin"]), int(leg["foot"]), t, pole)
		_put(int(leg["foot"]), Basis(right, 0.35 * st * stand) * soles[i] if not lead else soles[i])

func _arms(k: float, go: float, sd: float, tw: float, ln: float, sgn: float, right: Vector3, slash: bool) -> void:
	var sk := rig.skel
	var b := rig._b
	var body := Basis(Vector3.UP, tw) * Basis(right, ln)
	var arm: int = b["arm_r"]
	var fa: int = b["forearm_r"]
	if arm >= 0:
		var ar := Basis(Vector3.RIGHT, -1.5 * sgn)
		var bend := 0.1
		if slash:
			ar = Basis()
			# рука идёт по дуге в наклонной плоскости: сверху-справа вниз-влево или обратно
			var sweep := lerpf(-1.25, 0.8, go) if sd > 0.0 else lerpf(1.15, -1.0, go)
			var up := 1.5
			var look: int = BASE.get(form, form)
			match (rig.swing_style if look < 0 else [1, 1, 0, 2, 2][look]):
				0:   # сверху вниз
					sweep *= 0.25
					up = lerpf(2.75, 0.75, go)
				1:
					ar = Basis(Vector3.BACK, -rig.swing_tilt * sgn * sd)
			ar = ar * Basis(Vector3.UP, sweep) * Basis(Vector3.RIGHT, -up * sgn)
			if look == 1:   # укол: кулак у бедра, потом рука прямо вперёд
				ar = Basis(Vector3.UP, -tw * 0.8) * Basis(Vector3.RIGHT, -lerpf(-0.75, 1.45, smoothstep(0.0, 0.5, go)) * sgn)
			bend = lerpf(1.25 if look != 1 else 1.9, 0.12, smoothstep(0.0, 0.55, go))   # локоть согнут в замахе и распрямляется к попаданию
		_blend(arm, body * ar * sk.get_bone_global_rest(arm).basis, k)
		if fa >= 0:
			_blend(fa, body * ar * Basis(Vector3.RIGHT, -bend * sgn) * sk.get_bone_global_rest(fa).basis, k)
	# левая рука уравновешивает: в замахе впереди, в ударе уходит назад и в сторону
	arm = b["arm_l"]
	fa = b["forearm_l"]
	if arm >= 0:
		var out := signf(sk.get_bone_global_rest(arm).origin.x)
		var ar := Basis(Vector3.BACK, out * lerpf(0.25, 0.6, go)) * Basis(Vector3.RIGHT, -lerpf(0.9, -0.55, go) * sgn)
		_blend(arm, body * ar * sk.get_bone_global_rest(arm).basis, k * 0.85)
		if fa >= 0:
			_blend(fa, body * ar * Basis(Vector3.RIGHT, -lerpf(1.1, 0.6, go) * sgn) * sk.get_bone_global_rest(fa).basis, k * 0.85)

# довести кость до поворота target (в осях модели) на долю k
func _blend(i: int, target: Basis, k: float) -> void:
	var q := rig.skel.get_bone_global_pose(i).basis.orthonormalized().get_rotation_quaternion()
	_put(i, Basis(q.slerp(target.orthonormalized().get_rotation_quaternion(), k)))
