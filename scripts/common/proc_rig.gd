class_name ProcRig
extends Node3D
## Процедурная анимация модели со скелетом (Skeleton3D): ноги сами встают на землю (луч вниз + IK на два сустава),
## шаги чередуются, корпус опускается на ступенях и склонах, качается и наклоняется по ходу, руки машут.
## Положи этот скрипт на корень сцены модели. Skeleton3D ищется внутри сам; имена костей — ниже (как в твоей модели).
## Встроенная модель: models/hero_rig.tscn. Как подставить свою — README, раздел «Модель героя со скелетом».
## Игра каждый кадр вызывает drive(): скорость героя, стоит ли на земле, замах оружия.

@export_group("Кости (имена как в скелете; пусто — кости нет)")
@export var bone_hips := "hips"
@export var bone_spine := "spine"
@export var bone_head := "head"
@export var bone_thigh_l := "thigh.L"
@export var bone_shin_l := "shin.L"
@export var bone_foot_l := "foot.L"
@export var bone_thigh_r := "thigh.R"
@export var bone_shin_r := "shin.R"
@export var bone_foot_r := "foot.R"
@export var bone_arm_l := "upper_arm.L"
@export var bone_forearm_l := "forearm.L"
@export var bone_arm_r := "upper_arm.R"
@export var bone_forearm_r := "forearm.R"

@export_group("Походка")
@export var front_z := true                 ## модель смотрит в +Z (выкл — в −Z). Колени гнутся вперёд
@export_range(0.1, 1.5, 0.01) var step_length := 0.4    ## на месте: насколько нога может съехать, прежде чем герой переступит, м
@export_range(0.0, 0.5, 0.01) var step_height := 0.2    ## как высоко поднимается нога в шаге, м
@export_range(0.05, 0.6, 0.01) var step_time := 0.26    ## длительность шага шагом, с
@export_range(0.05, 0.6, 0.01) var step_time_run := 0.15   ## длительность шага на бегу (6 м/с), с — чем меньше, тем чаще и легче шаги
@export_range(0.0, 2.0, 0.05) var step_lead := 1.0      ## куда ставить ступню: 1 — на полшага впереди бедра, 0 — прямо под ним
@export_range(0.0, 0.2, 0.005) var bob := 0.06          ## корпус подпрыгивает, пока нога в воздухе, м (лёгкая «пружинящая» походка)
@export_range(0.0, 0.5, 0.01) var lean := 0.1           ## наклон корпуса вперёд на скорости, рад на 5 м/с
@export_range(0.0, 1.5, 0.01) var arm_swing := 0.55     ## мах руками, рад
@export_range(0.0, 2.0, 0.01) var arm_bend := 0.25      ## локти согнуты, рад
@export_range(0.0, 1.5, 0.01) var arm_bend_swing := 0.3 ## насколько локоть сгибается ещё, когда рука уходит в мах
@export_range(-0.3, 1.2, 0.01) var arm_out := 0.0       ## руки в стороны от тела, рад
@export_range(0.0, 0.6, 0.01) var hip_turn := 0.08      ## таз поворачивается влево-вправо в такт шагам, рад
@export_range(0.0, 0.7, 0.01) var air_tuck := 0.25      ## в прыжке ноги поджаты, м
@export_range(0.0, 0.3, 0.005) var knee_bend := 0.07    ## на ходу корпус чуть ниже — колени согнуты, ноги не прямые, м
@export_range(0.0, 0.8, 0.01) var max_crouch := 0.45    ## насколько корпус может опуститься к ноге, что стоит ниже, м
@export_range(0.0, 1.0, 0.01) var foot_lift := 0.0      ## высота щиколотки над подошвой (0 — взять из скелета)
@export_range(0.0, 2.0, 0.05) var stance := 1.0           ## стоит вольно: вес на одной ноге, вторая чуть согнута и отставлена (0 — по стойке смирно)
@export_group("Бег")
@export_range(0.0, 20.0, 0.1) var run_speed := 3.8      ## с какой скорости герой бежит (ноги по циклу, с подпрыгиванием), м/с
@export_range(0.0, 0.3, 0.005) var run_bob := 0.1       ## подскок корпуса на бегу, м
@export_range(0.0, 0.8, 0.01) var run_lift := 0.34      ## как высоко нога отрывается сзади-спереди на бегу, м
@export_range(0.1, 0.8, 0.01) var run_stride := 0.42    ## полшага бега: насколько ступня выносится вперёд/назад, м
@export_range(0.0, 0.6, 0.01) var run_lean := 0.18      ## дополнительный наклон вперёд на бегу, рад
@export_range(0.0, 2.0, 0.05) var run_arms := 1.0       ## мах руками на бегу, рад
@export_range(0.0, 2.0, 0.01) var run_arm_bend := 0.25  ## локти согнуты на бегу, рад
@export_range(-0.3, 1.2, 0.01) var run_arm_out := 0.0   ## руки в стороны на бегу, рад
## полёт на бегу: доля шага, когда обе ноги в воздухе (0 — одна нога всегда на земле, 0.4 — длинные прыжки)
@export_range(0.0, 0.6, 0.01) var run_flight := 0.3
@export_range(0.0, 0.6, 0.01) var run_hop := 0.16       ## насколько всё тело (с ногами) взлетает в полёте на бегу, м
@export_range(0.0, 0.3, 0.005) var run_sway := 0.06     ## таз покачивается с боку на бок в такт шагам, рад
@export_group("Лёгкий шаг")
## при ходьбе в каждом шаге тело чуть подлетает, опорная нога встаёт на носок — шаг пружинит, не «прилипает»
@export_range(0.0, 0.4, 0.005) var walk_hop := 0.06

@export_group("Лазание по скалам")
@export_range(0.0, 3.2, 0.05) var climb_reach := 2.6      ## руки вверх над головой, рад (поочерёдно тянутся)
@export_range(0.0, 1.5, 0.05) var climb_arm_swing := 0.45 ## насколько руки ходят вверх-вниз по очереди, рад
@export_range(0.0, 0.6, 0.01) var climb_knee := 0.3       ## ноги поочерёдно подтягиваются к груди, м
@export_range(0.0, 0.6, 0.01) var climb_wall := 0.22      ## ступни и руки ближе к стене (вперёд), м
@export_range(0.5, 10.0, 0.1) var climb_cycle := 3.0      ## темп перехватов на метр подъёма
@export_range(-0.8, 0.8, 0.02) var rope_arms_in := 0.3    ## на верёвке руки сведены к середине, рад
@export_group("Сидя")
@export_range(0.0, 0.6, 0.01) var sit_height := 0.08    ## высота таза над землёй сидя, м
@export_range(-0.8, 0.6, 0.01) var sit_lean := -0.35    ## наклон корпуса вперёд/назад (минус — назад, опереться)
@export_range(-0.6, 0.6, 0.01) var sit_tilt := 0.22     ## наклон корпуса вбок (плюс — к правой руке)
@export_subgroup("Левая нога")
@export_range(0.0, 1.0, 0.01) var sit_leg_l_fwd := 0.3   ## ступня впереди таза, м (больше — нога вытянута)
@export_range(-0.3, 0.4, 0.01) var sit_leg_l_side := 0.1 ## ступня в сторону, м
@export_range(0.0, 0.5, 0.01) var sit_leg_l_up := 0.0    ## ступня над землёй, м
@export_range(-1.0, 1.0, 0.05) var sit_leg_l_knee := 0.0 ## колено наружу (+) / внутрь (−)
@export_subgroup("Правая нога")
@export_range(0.0, 1.0, 0.01) var sit_leg_r_fwd := 0.85
@export_range(-0.3, 0.4, 0.01) var sit_leg_r_side := 0.06
@export_range(0.0, 0.5, 0.01) var sit_leg_r_up := 0.0
@export_range(-1.0, 1.0, 0.05) var sit_leg_r_knee := 0.0
@export_subgroup("Левая рука")
@export_range(-3.2, 3.2, 0.05) var sit_arm_l_fwd := 0.9  ## рука вперёд (+) / назад (−), рад
@export_range(-1.6, 1.6, 0.05) var sit_arm_l_side := 0.1 ## рука в сторону от тела, рад
@export_range(0.0, 2.5, 0.05) var sit_arm_l_bend := 0.8  ## сгиб локтя, рад
@export_subgroup("Правая рука")
@export_range(-3.2, 3.2, 0.05) var sit_arm_r_fwd := -0.45
@export_range(-1.6, 1.6, 0.05) var sit_arm_r_side := 0.35
@export_range(0.0, 2.5, 0.05) var sit_arm_r_bend := 0.0
@export_subgroup("")
@export_range(0.0, 0.6, 0.01) var lotus_height := 0.12  ## медитирует: высота таза, м
@export_range(-0.5, 0.5, 0.01) var lotus_lean := 0.04   ## и наклон спины вперёд
@export_range(0.0, 0.3, 0.01) var lotus_hand := 0.08    ## кисти над коленями, м
@export_range(0.5, 10.0, 0.1) var sit_speed := 3.0      ## как быстро садится и встаёт
@export_group("Прочее")
@export_flags_3d_physics var ground_mask := 1           ## слои, по которым ходят ноги
@export_range(0.0, 30.0, 1.0) var anim_fps := 0.0
@export_enum("Сверху вниз", "Наискосок", "Сбоку") var swing_style := 1   ## удар правой рукой (игра ставит из game_config attack_swing)
@export_range(0.0, 1.2, 0.05) var swing_tilt := 0.6      ## «Наискосок»: наклон плоскости удара, рад (0 — как «Сбоку»)       ## поза обновляется N раз в секунду («рывками», как стоп-моушен); 0 — каждый кадр

var skel: Skeleton3D
var steps := 0                # сколько раз ступня встала на землю (звук шага берёт отсюда)
var step_at := Vector3.ZERO   # где встала последняя
var ignore: Array[RID] = []   # что лучи не видят (тело героя)
var _b := {}                  # имя роли → индекс кости
var _legs: Array = []         # [{thigh, shin, foot, planted, from, to, t, stepping, side}]
var _vel := Vector3.ZERO
var _ground := true
var _swing := 0.0
var _phase := 0.0
var _crouch := 0.0
var _easy := 0.0              # насколько сейчас стоит вольно (0…stance)
var _air := 0.0
var _running := false
var _rp := 0.0   # фаза бегового цикла
var _prev_pos := Vector3.ZERO
var _acc := 0.0
var _ready_ok := false
var _g := {}                  # кость → глобальная (в осях скелета) поза этого кадра

func _ready() -> void:
	skel = _find_skel(self)
	if skel == null:
		push_warning("ProcRig: в модели нет Skeleton3D")
		return
	for role: String in ["hips", "spine", "head", "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r", "arm_l", "forearm_l", "arm_r", "forearm_r"]:
		var nm: String = get("bone_" + role)
		_b[role] = skel.find_bone(nm) if nm != "" else -1
	for side in ["l", "r"]:
		var t: int = _b["thigh_" + side]
		var s: int = _b["shin_" + side]
		var f: int = _b["foot_" + side]
		if t >= 0 and s >= 0 and f >= 0:
			_legs.append({"thigh": t, "shin": s, "foot": f, "side": side, "planted": Vector3.INF, "from": Vector3.ZERO, "to": Vector3.ZERO, "t": 0.0, "stepping": false})
	_prev_pos = global_position
	_ready_ok = true
	layers = AnimLayers.new(self)
	strike = HeroStrike.new(self)
	motion = HeroMotion.new(self)
	fall = HeroFall.new(self)

## ожил: ступни встанут заново
func fall_end() -> void:
	fallen = -1.0
	fall.end()
	_sit_k = 0.0
	for leg: Dictionary in _legs:
		leg["planted"] = Vector3.INF
		leg["stepping"] = false

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for ch in n.get_children():
		var s := _find_skel(ch)
		if s != null:
			return s
	return null

## Вызывает игра каждый кадр. Без вызова скорость считается по сдвигу модели.
var climbing := false
var on_rope := false   # лезет по верёвке: руки сведены к ней, а не разведены по стене
var sitting := false   # сидит на земле (игра ставит по X): колени вверх, руки на коленях
var lotus := false     # сидит скрестив ноги, спина прямая, кисти на коленях (жители у кристалла)
var sneak := 0.0       # крадётся: 0 — в полный рост, 1 — пригнулся (игра ставит сама, game_config «Красться»)
var sneak_crouch := 0.24   # насколько ниже таз, м
var sneak_lean := 0.55     # наклон спины вперёд, рад
var guard := 0.0       # щит: 0 — рука свободна, 1 — левая рука держит щит перед собой (game_config «Щит»)
var guard_pos := Vector3(-0.1, -0.12, 0.34)   # где кисть, от плеча, м: наружу, вверх, вперёд
var ride := {}         # едет на мотоцикле: {hips, feet: [л, п], hands: [л, п]} — точки в мире (moto_look.gd)
var hold_at := Vector3.ZERO   # правая кисть держит вещь в этой точке мира (зонтик)
var hold_k := 0.0             # 0 — рука свободна, 1 — кисть точно на вещи
var fallen := -1.0            # сколько секунд назад погиб (ставит игра); меньше нуля — жив
var fall_time := 0.45         # за сколько подламываются колени, дальше — физика, с
var _sit_k := 0.0      # 0 — стоит, 1 — сидит (плавно)
var _cp := 0.0   # фаза перехватов на стене

func drive(delta: float, vel: Vector3, on_ground: bool, swing := 0.0, climb := false) -> void:
	climbing = climb
	if climb:
		_cp += delta * (vel.length() * climb_cycle + 0.3)
	_vel = vel
	_ground = on_ground
	if strike != null:
		if swing > _swing + 0.01:
			motion.swing_begin()
		strike.drive(delta, swing, _swing)
	_swing = swing
	_drive_frame = Engine.get_process_frames()
	_tick(delta)

var _drive_frame := -100
func _process(delta: float) -> void:
	if Engine.get_process_frames() - _drive_frame <= 2:
		return   # ведёт игра через drive()
	var c := get_viewport().get_camera_3d()
	if c != null and c.global_position.distance_squared_to(global_position) > 6400.0:
		_prev_pos = global_position
		return   # за 80 м шагов не разглядеть
	# сам по себе (NPC, превью): скорость по сдвигу, земля — по лучу
	if delta > 0.0:
		_vel = (global_position - _prev_pos) / delta
	_ground = not _ray_down(global_position).is_empty()
	_tick(delta)

func _tick(delta: float) -> void:
	if not _ready_ok or not is_inside_tree() or not is_visible_in_tree():
		_prev_pos = global_position
		return
	_prev_pos = global_position
	if fallen >= 0.0:   # погиб: вместо походки — падение
		fall.apply(fallen, fall_time)
		return
	_ldt += delta
	_sit_k = move_toward(_sit_k, 1.0 if sitting else 0.0, delta * sit_speed)
	if _sit_k > 0.001:
		if anim_fps > 0.0:
			_acc += delta
			if _acc < 1.0 / anim_fps:
				return
			_acc = fmod(_acc, 1.0 / anim_fps)
		for leg: Dictionary in _legs:
			if leg["planted"] == Vector3.INF:
				leg["planted"] = _rest_foot_world(leg)
			leg["stepping"] = false
		_pose_sit(_sit_k * _sit_k * (3.0 - 2.0 * _sit_k))
		_layers()
		return
	if climbing:
		for leg: Dictionary in _legs:
			leg["planted"] = Vector3.INF   # со стены — потом ступни встанут заново
		if anim_fps > 0.0:
			_acc += delta
			if _acc < 1.0 / anim_fps:
				return
			_acc = fmod(_acc, 1.0 / anim_fps)
		if grip.size() == 4:
			if not _ease_on:
				motion.forget()
				_grip_was.clear()
			_grip_dt = delta
			_pose_grip()
			_ease(delta, true)
			_knees()
			_ldt = 0.0
		else:
			_pose_climb()
			_layers()
			_knees()
		return
	var st := steps
	_feet(delta)
	if layers.clip_steps:
		steps = st   # ноги ведёт клип — шаги считает он
	if anim_fps > 0.0:
		_acc += delta
		if _acc < 1.0 / anim_fps:
			return
		_acc = fmod(_acc, 1.0 / anim_fps)
	_pose()
	_layers()
	if ride_board == Vector3.ZERO:
		_knees_due = true
	_ease(delta, false)
	if _knees_due:
		_knees_due = false
		_knees()      # после перехода тоже: между двумя верными позами колено могло пройти боком

# клипы и «живость» поверх позы (config/hero_anim.tres). Нет галочек — поза остаётся как есть
var layers: AnimLayers = null
var strike: HeroStrike = null   # удар всем телом (hero_strike.gd)
var motion: HeroMotion = null   # записанные движения вместо походки (hero_motion.gd, config/hero_motion.tres)
var fall: HeroFall = null       # гибель: колени подломились, дальше тело падает по физике (hero_fall.gd)
var _ldt := 0.0   # время с прошлой позы (при anim_fps поза обновляется реже)
func _layers() -> void:
	if motion.apply(_ldt):
		layers.clip_steps = true      # шаги считает запись
	elif layers.active(Engine.get_process_frames() - _drive_frame > 2):
		layers.apply(_ldt)
	else:
		layers.clip_steps = false
	_ldt = 0.0
	if sneak > 0.001 and not climbing and _sit_k <= 0.001:
		_sneak_pose(sneak * sneak * (3.0 - 2.0 * sneak))
	if climbing:
		_skid_k = 0.0
		_trip_k = 0.0
	if (skid > 0.001 or _skid_k > 0.004 or trip > 0.001 or _trip_k > 0.004 or uphill > 0.01) and not climbing and _sit_k <= 0.001:
		_slope_pose()
	if ride_board != Vector3.ZERO and not climbing and _sit_k <= 0.001:
		_board_stand()
	if motion.on and hold_k > 0.0 and _swing <= 0.0 and not climbing and _sit_k <= 0.001:
		_hold_pose(hold_k)      # записанные движения не знают про зонт и удочку: рука висела, а зонт — в воздухе
	if guard > 0.001 and not climbing and _sit_k <= 0.001:
		_guard_pose(guard * guard * (3.0 - 2.0 * guard))
	if aim > 0.001 and aim_kind > 0 and not climbing and _sit_k <= 0.001:
		# бросает: замах уступает самому броску
		var out := 1.0 - smoothstep(0.0, strike.hit * 0.7, 1.0 - _swing) if _swing > 0.0 and strike.form == HeroStrike.THROW else 1.0
		_aim_pose(aim * aim * (3.0 - 2.0 * aim) * out)
	if (_swing > 0.0 or strike.charge > 0.0) and not climbing and _sit_k <= 0.001 and (aim <= 0.001 or aim_kind == 3) and not motion.own_swing:
		strike.apply()

# едет стоя на доске: ступни по краям доски, руки в стороны. Длина — от середины до ступни, м, направление — нос доски (в осях модели)
var ride_board := Vector3.ZERO
var ride_sway := 0.0   # −1…1: поворот, руки ловят равновесие
func _board_stand() -> void:
	var sc := maxf(skel.global_transform.basis.get_scale().y, 0.001)
	var fwd := Vector3(0, 0, 1.0 if front_z else -1.0)
	var side := Vector3.UP.cross(fwd)
	_g.clear()
	for i in skel.get_bone_count():
		_g[i] = skel.get_bone_global_pose(i)
	for leg: Dictionary in _legs:
		# которая нога ближе к носу, решает сторона тела: ноги не перекрещиваются
		var hip: Vector3 = (_g[int(leg["thigh"])] as Transform3D).origin
		var mine := signf(hip.x * ride_board.x + hip.z * ride_board.z)
		var at := ride_board * (mine if mine != 0.0 else 1.0) / sc
		_two_bone(int(leg["thigh"]), int(leg["shin"]), int(leg["foot"]), at + Vector3(0, (_ankle(leg) + 0.07) / sc, 0), fwd)
	for r: Array in [["arm_l", 1.0], ["arm_r", -1.0]]:
		var i: int = _b[r[0]]
		if i < 0:
			continue
		var par := skel.get_bone_parent(i)
		var pb := skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
		var out := signf(skel.get_bone_global_rest(i).origin.x) * (0.75 + 0.25 * ride_sway * float(r[1]))
		skel.set_bone_pose_rotation(i, (pb.inverse() * Basis(Vector3.BACK, out) * skel.get_bone_global_pose(i).basis).orthonormalized().get_rotation_quaternion())

# пригнуться поверх любой позы (походка или клип): таз ниже, спина вперёд, голова смотрит прямо, ступни на своих местах
func _sneak_pose(k: float) -> void:
	var hips: int = _b["hips"]
	if hips < 0:
		return
	var sc := maxf(skel.global_transform.basis.get_scale().y, 0.001)
	var fwd := Vector3(0, 0, 1.0 if front_z else -1.0)
	var feet: Array[Vector3] = []
	for leg: Dictionary in _legs:
		feet.append(skel.get_bone_global_pose(int(leg["foot"])).origin)
	# удар сам приседает: вместе с ним ниже не садится, иначе пятка уходит под таз
	var hp := skel.get_bone_pose_position(hips)
	var deep := clampf(hp.y - skel.get_bone_rest(hips).origin.y * KNEE_LOW, 0.0, sneak_crouch / sc)
	skel.set_bone_pose_position(hips, hp - Vector3(0, deep, 0) * k - fwd * 0.06 / sc * k)
	var side := Vector3.UP.cross(fwd)
	for r: Array in [["spine", sneak_lean], ["head", -sneak_lean * 0.8]]:
		var i: int = _b[r[0]]
		if i >= 0:
			var g := skel.get_bone_global_pose(i)
			var par := skel.get_bone_parent(i)
			var pb := skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
			skel.set_bone_pose_rotation(i, (pb.inverse() * Basis(side, float(r[1]) * k) * g.basis).orthonormalized().get_rotation_quaternion())
	_g.clear()
	for i in skel.get_bone_count():
		_g[i] = skel.get_bone_global_pose(i)
	for i in _legs.size():
		_two_bone(int(_legs[i]["thigh"]), int(_legs[i]["shin"]), int(_legs[i]["foot"]), feet[i], fwd)

var aim := 0.0         # прицел: 0 — нет, 1 — целится (11a_aim.gd)
var aim_kind := 0      # 1 — лук, 2 — посох, 3 — замах для броска оружия
var aim_draw := 0.0    # натяжение тетивы
var aim_pitch := 0.0   # вверх или вниз, рад

# целится поверх любой позы: правая рука с луком или посохом вытянута к цели, левая тянет тетиву к щеке
func _aim_pose(k: float) -> void:
	var ar: int = _b["arm_r"]
	var fr: int = _b["forearm_r"]
	var al: int = _b["arm_l"]
	var fl: int = _b["forearm_l"]
	var sp: int = _b["spine"]
	var hd: int = _b["head"]
	if ar < 0 or fr < 0 or al < 0 or fl < 0 or sp < 0:
		return
	var sgn := 1.0 if front_z else -1.0
	var fwd := Vector3(0, 0, sgn)
	var right := Vector3.UP.cross(fwd)   # плюс вокруг неё — наклон вперёд
	var was: Array[Quaternion] = []
	for i in skel.get_bone_count():
		was.append(skel.get_bone_pose_rotation(i))
	var hb := skel.get_bone_global_pose(hd).basis if hd >= 0 else Basis()
	# стоит боком: плечо с луком впереди; в замахе для броска — наоборот, рука с оружием сзади
	var rx := signf(skel.get_bone_global_rest(ar).origin.x)
	var turn := (0.85 if aim_kind == 1 else (0.35 if aim_kind == 2 else -0.6)) * -rx * sgn
	var par := skel.get_bone_parent(sp)
	var pb := skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
	skel.set_bone_pose_rotation(sp, (pb.inverse() * Basis(right, -aim_pitch * 0.4) * Basis(Vector3.UP, turn) * skel.get_bone_global_pose(sp).basis).orthonormalized().get_rotation_quaternion())
	if hd >= 0:
		var hp := skel.get_bone_global_pose(skel.get_bone_parent(hd)).basis
		skel.set_bone_pose_rotation(hd, (hp.inverse() * Basis(right, -aim_pitch * 0.6) * hb).orthonormalized().get_rotation_quaternion())
	_g.clear()
	for i in skel.get_bone_count():
		_g[i] = skel.get_bone_global_pose(i)
	var ra := skel.get_bone_global_rest(ar)
	var rf := skel.get_bone_global_rest(fr)
	var ln := (rf.origin - ra.origin).length() * 2.05   # длина руки
	var dir := Basis(right, -aim_pitch) * fwd
	var sr := _gp(ar).origin
	if aim_kind == 3:
		_reach_arm(ar, fr, ra, rf, sr + Vector3(rx * 0.15, 0.62, 0) * ln - fwd * ln * 0.35)
		_reach_arm(al, fl, skel.get_bone_global_rest(al), skel.get_bone_global_rest(fl), _gp(al).origin + dir * ln * 0.9)
	else:
		var grip := sr + dir * ln * 0.97
		_reach_arm(ar, fr, ra, rf, grip)
		if aim_kind == 1:
			var cheek := grip - dir * ln * lerpf(0.4, 1.15, aim_draw)
			_reach_arm(al, fl, skel.get_bone_global_rest(al), skel.get_bone_global_rest(fl), cheek)
	for i in was.size():
		skel.set_bone_pose_rotation(i, was[i].slerp(skel.get_bone_pose_rotation(i), k))

# правая кисть держит вещь в точке hold_at поверх любой позы: ладонь внутрь, большой палец вверх
func _hold_pose(k: float) -> void:
	var arm: int = _b["arm_r"]
	var fa: int = _b["forearm_r"]
	if arm < 0 or fa < 0:
		return
	var bones: Array[int] = [arm, fa]
	var hand := skel.find_bone("hand.R")
	if hand >= 0:
		bones.append(hand)
	var was: Array[Quaternion] = []
	for i in bones:
		was.append(skel.get_bone_pose_rotation(i))
		skel.set_bone_pose_rotation(i, skel.get_bone_rest(i).basis.get_rotation_quaternion())
	_g.clear()
	for i in skel.get_bone_count():
		_g[i] = skel.get_bone_global_pose(i)
	_g.erase(fa)      # локоть — уже от новой руки
	_reach_arm(arm, fa, skel.get_bone_global_rest(arm), skel.get_bone_global_rest(fa), skel.global_transform.affine_inverse() * hold_at)
	for i in bones.size():
		skel.set_bone_pose_rotation(bones[i], was[i].slerp(skel.get_bone_pose_rotation(bones[i]), k))

# щит перед собой поверх любой позы: левая кисть впереди плеча, повёрнута как в покое — щит смотрит вперёд при любом наклоне спины
func _guard_pose(k: float) -> void:
	var arm: int = _b["arm_l"]
	var fa: int = _b["forearm_l"]
	if arm < 0 or fa < 0:
		return
	var sc := maxf(skel.global_transform.basis.get_scale().y, 0.001)
	var ra := skel.get_bone_global_rest(arm)
	var hand := skel.find_bone("hand.L")
	var bones: Array[int] = [arm, fa]
	if hand >= 0:
		bones.append(hand)
	var was: Array[Quaternion] = []
	for i in bones:
		was.append(skel.get_bone_pose_rotation(i))
	_g.clear()
	for i in skel.get_bone_count():
		_g[i] = skel.get_bone_global_pose(i)
	var off := Vector3(guard_pos.x * signf(ra.origin.x), guard_pos.y, guard_pos.z * (1.0 if front_z else -1.0)) / sc
	_reach_arm(arm, fa, ra, skel.get_bone_global_rest(fa), skel.get_bone_global_pose(arm).origin + off)
	if hand >= 0:
		var pb := skel.get_bone_global_pose(skel.get_bone_parent(hand)).basis
		skel.set_bone_pose_rotation(hand, (pb.inverse() * skel.get_bone_global_rest(hand).basis).orthonormalized().get_rotation_quaternion())
	for i in bones.size():
		skel.set_bone_pose_rotation(bones[i], was[i].slerp(skel.get_bone_pose_rotation(bones[i]), k))

func _ray_down(p: Vector3) -> Dictionary:
	var w := get_world_3d()
	if w == null:
		return {}
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.4, ground_mask, ignore)
	return w.direct_space_state.intersect_ray(q)

# где нога стоит в покое (в мире): точка под бедром на уровне корня модели
func _rest_foot_world(leg: Dictionary) -> Vector3:
	var r := skel.get_bone_global_rest(int(leg["foot"])).origin
	return skel.global_transform * Vector3(r.x, 0.0, r.z)

func _ankle(leg: Dictionary) -> float:
	if foot_lift > 0.0:
		return foot_lift
	return skel.get_bone_global_rest(int(leg["foot"])).origin.y * skel.global_transform.basis.get_scale().y

# шаги: каждая нога стоит на месте, пока корпус не уйдёт вперёд на длину шага, потом переставляется дугой
# чуть впереди бедра. Длина шага = скорость × время шага, поэтому ноги не вытягиваются далеко вперёд.
func _feet(delta: float) -> void:
	var hv := Vector3(_vel.x, 0.0, _vel.z)
	var spd := hv.length()
	var k := clampf(spd / 6.0, 0.0, 1.0)
	var dur := lerpf(step_time, step_time_run, k)
	var stride := maxf(0.14, spd * dur)               # сколько проходит корпус за один шаг
	var lead := hv * dur * 0.5 * step_lead             # ступня встаёт на полшага впереди бедра
	_phase += spd * delta / maxf(0.1, stride * 2.0) * TAU
	_running = _ground and run_speed > 0.0 and spd > run_speed
	_hop_y = 0.0
	if _running:
		_run_feet(delta, hv, spd)
		return
	var any_step := false
	for leg: Dictionary in _legs:
		if bool(leg["stepping"]):
			any_step = true
	_air = 0.0
	for leg: Dictionary in _legs:
		var rest := _rest_foot_world(leg)
		var want := rest + lead
		var hit := _ray_down(want)
		var tgt := (hit["position"] as Vector3) if not hit.is_empty() else want
		var p: Vector3 = leg["planted"]
		if not _ground:
			# в прыжке ноги поджаты под корпусом
			leg["planted"] = rest + Vector3.UP * air_tuck
			leg["stepping"] = false
			leg["tuck"] = true
			continue
		if p == Vector3.INF or p.distance_to(rest) > 2.5 or bool(leg.get("tuck", false)):   # приземлился: поджатая нога сразу на землю
			leg["planted"] = tgt
			leg["tuck"] = false
			continue
		if bool(leg["stepping"]):
			leg["t"] = float(leg["t"]) + delta / dur
			var t := minf(1.0, float(leg["t"]))
			if spd > 0.2:
				leg["to"] = tgt   # цель уточняется по ходу
			var e := t * t * (3.0 - 2.0 * t)
			var a: Vector3 = leg["from"]
			var b: Vector3 = leg["to"]
			var lift := sin(t * PI) * step_height * clampf(0.5 + spd / 5.0, 0.5, 1.2)
			leg["planted"] = a.lerp(b, e) + Vector3.UP * lift
			_air = maxf(_air, sin(t * PI))
			if t >= 1.0:
				leg["stepping"] = false
				leg["planted"] = b
				if a.distance_to(b) > 0.12:   # переминание на месте — без звука
					steps += 1
					step_at = b
			continue
		var far := Vector2(p.x - tgt.x, p.z - tgt.z).length()
		var need := far > stride * 1.4 + 0.05 or absf(p.y - tgt.y) > 0.35 or (spd < 0.2 and far > step_length * 0.3)
		if need and not any_step:
			leg["stepping"] = true
			leg["t"] = 0.0
			leg["from"] = p
			leg["to"] = tgt
			any_step = true
	_walk_hop(spd)

# лёгкий шаг: пока одна нога в махе, тело приподнимается, опорная встаёт на носок
func _walk_hop(spd: float) -> void:
	if walk_hop <= 0.0 or not _ground or spd < 0.3:
		return
	_hop_y = _air * walk_hop * clampf(spd / 3.0, 0.4, 1.2)

# бег: ноги по циклу — толчок, полёт (обе ноги в воздухе, run_flight), приземление.
# Опорная нога едет по земле назад, маховая летит вперёд дугой. В полёте всё тело поднимается на run_hop.
var _hop_y := 0.0   # подъём всего тела (и ступней) над землёй сейчас, м
func _run_feet(delta: float, hv: Vector3, spd: float) -> void:
	var half := clampf(run_stride * (0.7 + spd / 12.0), 0.2, 0.7)
	_rp = fmod(_rp + TAU * spd / (4.0 * half) * delta, TAU)
	var fw := hv.normalized()
	var duty := clampf(0.5 - run_flight * 0.5, 0.2, 0.5)   # доля цикла, когда нога на земле
	_air = 0.0
	var any_down := false
	var fl := 0.0
	for leg: Dictionary in _legs:
		var u := fmod(_rp / TAU + (0.0 if String(leg["side"]) == "l" else 0.5), 1.0)
		var rest := _rest_foot_world(leg)
		var fo := 0.0
		var lift := 0.0
		if u < duty:   # опора: ступня на земле, едет назад
			var t := u / duty
			if float(leg.get("stance", -1.0)) < 0.0:   # нога только что коснулась земли
				steps += 1
				step_at = rest + fw * lerpf(half * 0.8, -half, t)
			fo = lerpf(half * 0.8, -half, t)
			any_down = true
			leg["stance"] = t
		else:          # мах: пятка подлетает сзади, нога выносится вперёд
			var t := (u - duty) / (1.0 - duty)
			fo = lerpf(-half, half * 0.8, t * t * (3.0 - 2.0 * t))
			lift = sin(t * PI) * run_lift
			leg["stance"] = -1.0
		var want := rest + fw * fo
		var hit := _ray_down(want)
		var gy: float = (hit["position"] as Vector3).y if not hit.is_empty() else want.y
		leg["planted"] = Vector3(want.x, gy + lift, want.z)
		leg["stepping"] = false
		leg["to"] = leg["planted"]
	# корпус плавно ходит вверх-вниз: ниже всего в середине опоры, выше всего в полёте (обе ноги в воздухе)
	var u0 := fmod(_rp / TAU, 0.5) * 2.0   # 0..1 внутри полушага
	var d2 := duty * 2.0
	fl = (1.0 - cos(TAU * (u0 - d2 * 0.5))) * 0.5
	var sk := clampf(0.6 + (spd - run_speed) / 4.0, 0.6, 1.2)   # медленная трусца прыгает ниже быстрого бега
	_hop_y = fl * run_hop * sk
	_air = fl

func _gp(i: int) -> Transform3D:
	if _g.has(i):
		return _g[i]
	var par := skel.get_bone_parent(i)
	var t := (_gp(par) if par >= 0 else Transform3D()) * skel.get_bone_rest(i)
	_g[i] = t
	return t

func _set_g(i: int, t: Transform3D) -> void:
	_g[i] = t
	var par := skel.get_bone_parent(i)
	var loc := (_gp(par).affine_inverse() if par >= 0 else Transform3D()) * t
	skel.set_bone_pose_position(i, loc.origin)
	skel.set_bone_pose_rotation(i, loc.basis.orthonormalized().get_rotation_quaternion())

func _pose() -> void:
	skel.reset_bone_poses()
	_g.clear()
	var inv := skel.global_transform.affine_inverse()
	var sc := skel.global_transform.basis.get_scale().y
	var hv := Vector3(_vel.x, 0.0, _vel.z)
	var spd := hv.length()
	var fwd := Vector3(0, 0, 1.0 if front_z else -1.0)
	# насколько опустить корпус: к ноге, которая стоит ниже пола модели
	var floor_y := skel.global_position.y
	var low := 0.0
	for leg: Dictionary in _legs:
		var p: Vector3 = leg["planted"]
		if p != Vector3.INF and not bool(leg["stepping"]):
			low = maxf(low, floor_y - p.y)
	var mv := clampf(spd / 3.0, 0.0, 1.0) if _ground else 0.0
	var want_crouch := clampf(low, 0.0, max_crouch) + knee_bend * mv
	_crouch = lerpf(_crouch, want_crouch, 0.35)
	var bob_y := (_air - 0.5) * bob * mv
	if _running:
		# в опоре корпус проседает (колено пружинит), в полёте всё тело поднимается на run_hop
		var st := 0.0
		for leg: Dictionary in _legs:
			st = maxf(st, sin(clampf(float(leg.get("stance", -1.0)), 0.0, 1.0) * PI) if float(leg.get("stance", -1.0)) >= 0.0 else 0.0)
		bob_y = -st * run_bob
	bob_y += _hop_y
	# вольная стойка: таз над опорной ногой и чуть набок, плечи в обратную сторону; пошёл или бьёт — выпрямляется
	_easy = lerpf(_easy, stance if _ground and spd < 0.15 and _swing <= 0.0 and low < 0.12 else 0.0, 0.12)
	var es := 1.0 if get_instance_id() % 4 < 2 else -1.0   # у каждого своя опорная нога
	var hips: int = _b["hips"]
	if hips >= 0:
		var hg := _gp(hips)
		hg.origin += Vector3(0, (-_crouch + bob_y) / maxf(sc, 0.001), 0)
		# лёгкий поворот таза в такт шагам
		hg.basis = Basis(Vector3.UP, sin(_phase) * hip_turn * clampf(spd / 3.0, 0.0, 1.0)) * hg.basis
		if _running and run_sway > 0.0:
			hg.basis = Basis(fwd, sin(_rp) * run_sway) * hg.basis
		if _easy > 0.01:
			hg.origin += Vector3(es * 0.022, -0.012, 0) * _easy
			hg.basis = Basis(Vector3.BACK, es * 0.05 * _easy) * hg.basis
		_set_g(hips, hg)
	# наклон по ходу движения (в осях скелета)
	var spine: int = _b["spine"]
	if spine >= 0:
		var vl := skel.global_transform.basis.inverse() * hv
		vl.y = 0.0
		var sg := _gp(spine)
		if vl.length() > 0.05:
			var axis := Vector3.UP.cross(vl.normalized())
			sg.basis = Basis(axis.normalized(), lean * clampf(spd / 5.0, 0.0, 1.6) + (run_lean if _running else 0.0)) * sg.basis
			_set_g(spine, sg)
		elif _easy > 0.01:
			sg.basis = Basis(Vector3.BACK, -es * 0.085 * _easy) * sg.basis
			_set_g(spine, sg)
	# ноги: IK на два сустава к точке, где стоит ступня
	for leg: Dictionary in _legs:
		var p: Vector3 = leg["planted"]
		if p == Vector3.INF:
			continue
		var hop := _hop_y if bool(leg["stepping"]) else _hop_y * 0.85   # опорная при ходьбе — на носок
		if _running:
			hop = 0.0 if float(leg.get("stance", -1.0)) >= 0.0 else _hop_y   # на бегу опорная стоит на земле
		var tgt := inv * (p + Vector3.UP * (_ankle(leg) + hop))
		var out_leg := signf(skel.get_bone_global_rest(int(leg["thigh"])).origin.x)
		if _easy > 0.01 and out_leg != es:   # свободная нога: в сторону и вперёд, колено наружу
			tgt += (Vector3(out_leg * 0.045, 0, 0) + fwd * 0.055) * _easy
		_two_bone(int(leg["thigh"]), int(leg["shin"]), int(leg["foot"]), tgt, (fwd + Vector3(out_leg * 0.25 * _easy, 0, 0)).normalized())
	# руки: мах противоходом ногам, правая — замах оружием
	var amp := arm_swing * clampf(spd / 4.0, 0.0, 1.2) if _ground else 0.4
	for side in ["l", "r"]:
		var arm: int = _b["arm_" + side]
		if arm < 0:
			continue
		# рука идёт вместе с противоположной ногой: левая рука — с правой ногой
		var ang := 0.0
		var fw := skel.global_transform.basis * fwd
		fw.y = 0.0
		fw = fw.normalized()
		if _running:
			var p := _rp + (PI if side == "l" else 0.0)   # левая рука — с правой ногой
			ang = -sin(p) * run_arms
		else:
			for leg: Dictionary in _legs:
				if String(leg["side"]) != side and leg["planted"] != Vector3.INF:
					var off: Vector3 = (leg["planted"] as Vector3) - _rest_foot_world(leg)
					ang = -clampf(off.dot(fw) / 0.35, -1.0, 1.0) * amp   # минус: вращение вокруг X уводит руку назад
		if side == "r" and (_swing > 0.0 or strike.charge > 0.0) and strike.active():
			pass   # руку поведёт HeroStrike — после походки и клипов
		elif side == "r" and _swing > 0.0 and swing_style > 0:
			_pose_slash(arm, _b["forearm_r"])
			continue
		elif side == "r" and _swing > 0.0:
			ang = -lerpf(0.0, 2.2, clampf(_swing * 1.5, 0.0, 1.0))
		ang *= 1.0 if front_z else -1.0
		var ag := _gp(arm)
		var out := (run_arm_out if _running else arm_out + 0.03 * _easy) * signf(skel.get_bone_global_rest(arm).origin.x)
		ag.basis = Basis(Vector3.BACK, out) * Basis(Vector3.RIGHT, ang) * ag.basis
		_set_g(arm, ag)
		var fa: int = _b["forearm_" + side]
		if fa >= 0:
			var fg := _gp(fa)
			var bend := ((run_arm_bend if _running else arm_bend) + absf(ang) * arm_bend_swing) * (1.0 if front_z else -1.0)
			fg.basis = Basis(Vector3.RIGHT, -bend) * fg.basis
			_set_g(fa, fg)
			if side == "r" and hold_k > 0.0 and _swing <= 0.0:
				var ra := skel.get_bone_global_rest(arm)
				var rf := skel.get_bone_global_rest(fa)
				var bone := rf.origin - ra.origin
				var hand := fg.origin + fg.basis * rf.basis.inverse() * bone * 1.05
				_reach_arm(arm, fa, ra, rf, hand.lerp(inv * hold_at, hold_k))

# удар поперёк: рука вытянута вперёд и проходит справа налево (наискосок — сверху-справа вниз-влево), лезвие идёт ребром
func _pose_slash(arm: int, fa: int) -> void:
	var sgn := 1.0 if front_z else -1.0
	var t := clampf(_swing * 1.5, 0.0, 1.0)                # 1 — замах справа, 0 — конец удара слева
	var lift := clampf(_swing * 6.0, 0.0, 1.0)              # в самом конце рука опускается
	var sweep := lerpf(0.9, -1.3, t)                         # минус — вправо (для обеих сторон модели)
	var tilt := (swing_tilt if swing_style == 1 else 0.0) * -sgn
	var axis := Basis(Vector3.BACK, tilt) * Vector3.UP
	var ag := _gp(arm)
	ag.basis = Basis(axis, sweep * lift) * Basis(Vector3.RIGHT, -1.45 * lift * sgn) * ag.basis
	_set_g(arm, ag)
	if fa >= 0:
		var fg := _gp(fa)
		fg.basis = Basis(Vector3.RIGHT, -0.15 * sgn) * fg.basis
		_set_g(fa, fg)

# сидя на земле: таз опускается, ступни впереди, колени вверх, руки на коленях; k — насколько сел
func _pose_sit(k: float) -> void:
	if not ride.is_empty():
		_pose_ride()
		return
	skel.reset_bone_poses()
	_g.clear()
	var sc := maxf(skel.global_transform.basis.get_scale().y, 0.001)
	var sgn := 1.0 if front_z else -1.0
	var fwd := Vector3(0, 0, sgn)
	var inv := skel.global_transform.affine_inverse()
	var hips: int = _b["hips"]
	if hips >= 0:
		var hg := _gp(hips)
		var rest_y := hg.origin.y
		var down := maxf(0.0, rest_y - (lotus_height if lotus else sit_height) / sc) * k
		hg.origin += Vector3(0, -down, 0) - fwd * (0.06 / sc) * k
		_set_g(hips, hg)
	var spine: int = _b["spine"]
	if spine >= 0:
		var sg := _gp(spine)
		sg.basis = Basis(fwd, -(0.0 if lotus else sit_tilt) * sgn * k) * Basis(Vector3.RIGHT, (lotus_lean if lotus else sit_lean) * sgn * k) * sg.basis
		_set_g(spine, sg)
	# каждая нога и рука — свои поля (левая/правая — со стороны самого героя)
	for leg: Dictionary in _legs:
		var rf := skel.get_bone_global_rest(int(leg["foot"])).origin
		var side := 1.0 if rf.x > 0.0 else -1.0
		var lft := (side > 0.0) == front_z   # у модели, смотрящей в +Z, её левая сторона — +X
		var lf: float = sit_leg_l_fwd if lft else sit_leg_r_fwd
		var ls: float = sit_leg_l_side if lft else sit_leg_r_side
		var lu: float = sit_leg_l_up if lft else sit_leg_r_up
		var kn: float = sit_leg_l_knee if lft else sit_leg_r_knee
		var seat := Vector3(rf.x + side * ls / sc, rf.y + lu / sc, rf.z) + fwd * (lf / sc)
		var stand: Vector3 = inv * ((leg["planted"] as Vector3) + Vector3.UP * _ankle(leg))
		var pole := (fwd + Vector3.UP + Vector3(side * kn, 0, 0)).normalized()
		if lotus:   # ступня под другим коленом, колено в сторону
			seat = Vector3(-side * 0.1 / sc, (0.09 if lft else 0.04) / sc, rf.z) + fwd * ((0.3 if lft else 0.36) / sc)
			pole = (fwd * 0.5 + Vector3(side, 0.15, 0)).normalized()
		_two_bone(int(leg["thigh"]), int(leg["shin"]), int(leg["foot"]), stand.lerp(seat, k), pole)
	for sd in ["l", "r"]:
		var arm: int = _b["arm_" + sd]
		if arm < 0:
			continue
		var ag := _gp(arm)
		var aside := 1.0 if skel.get_bone_global_rest(arm).origin.x > 0.0 else -1.0
		if lotus and int(_b["forearm_" + sd]) >= 0:   # кисть на своём колене
			for leg: Dictionary in _legs:
				if skel.get_bone_global_rest(int(leg["foot"])).origin.x * aside > 0.0:
					var hand := _gp(int(leg["shin"])).origin + Vector3(0, lotus_hand / sc, 0)
					_reach_arm(arm, int(_b["forearm_" + sd]), skel.get_bone_global_rest(arm), skel.get_bone_global_rest(int(_b["forearm_" + sd])),
						(ag.origin + Vector3(aside * 0.1, -0.5, 0) / sc).lerp(hand, k))
			continue
		var lft := (aside > 0.0) == front_z
		var af: float = sit_arm_l_fwd if lft else sit_arm_r_fwd
		var asd: float = sit_arm_l_side if lft else sit_arm_r_side
		var ab: float = sit_arm_l_bend if lft else sit_arm_r_bend
		ag.basis = Basis(Vector3(0, 0, 1), asd * aside * k) * Basis(Vector3.RIGHT, -af * sgn * k) * ag.basis
		_set_g(arm, ag)
		var fa: int = _b["forearm_" + sd]
		if fa >= 0:
			var fg := _gp(fa)
			fg.basis = Basis(Vector3.RIGHT, -ab * sgn * k) * fg.basis
			_set_g(fa, fg)
			if sd == "r" and hold_k > 0.0:   # за рулём держит зонтик
				_reach_arm(arm, fa, skel.get_bone_global_rest(arm), skel.get_bone_global_rest(fa), inv * hold_at)

# верхом на мотоцикле: таз на сиденье, ступни на подножках, кисти на руле
func _pose_ride() -> void:
	skel.reset_bone_poses()
	_g.clear()
	var inv := skel.global_transform.affine_inverse()
	var sgn := 1.0 if front_z else -1.0
	var fwd := Vector3(0, 0, sgn)
	var hips: int = _b["hips"]
	if hips >= 0:
		var hg := _gp(hips)
		hg.origin = inv * (ride["hips"] as Vector3)
		_set_g(hips, hg)
	var spine: int = _b["spine"]
	if spine >= 0:
		var sg := _gp(spine)
		sg.basis = Basis(Vector3.RIGHT, float(ride.get("lean", 0.28)) * sgn) * sg.basis
		_set_g(spine, sg)
	for leg: Dictionary in _legs:
		var rx := skel.get_bone_global_rest(int(leg["foot"])).origin.x
		var at := inv * ((ride["feet"][0] as Vector3))
		var bt := inv * ((ride["feet"][1] as Vector3))
		var tgt := at if (at.x > bt.x) == (rx > 0.0) else bt
		_two_bone(int(leg["thigh"]), int(leg["shin"]), int(leg["foot"]), tgt + Vector3(0, _ankle(leg), 0) / maxf(skel.global_transform.basis.get_scale().y, 0.001),
			(fwd + Vector3.UP * 0.5 + Vector3(signf(rx) * 0.25, 0, 0)).normalized())
	for sd in ["l", "r"]:
		var arm: int = _b["arm_" + sd]
		var fa: int = _b["forearm_" + sd]
		if arm < 0 or fa < 0:
			continue
		var ra := skel.get_bone_global_rest(arm)
		var rf := skel.get_bone_global_rest(fa)
		var at := inv * ((ride["hands"][0] as Vector3))
		var bt := inv * ((ride["hands"][1] as Vector3))
		var bar := at if (at.x > bt.x) == (ra.origin.x > 0.0) else bt
		_reach_arm(arm, fa, ra, rf, bar.lerp(inv * hold_at, hold_k) if sd == "r" else bar)

# рука дотягивается кистью до точки; кости кисти в скелете нет, её место — продолжение предплечья
func _reach_arm(arm: int, fa: int, ra: Transform3D, rf: Transform3D, target: Vector3) -> void:
	var bone := rf.origin - ra.origin
	var l1 := bone.length()
	var l2 := l1 * 1.05
	var ag := _gp(arm)
	var to := target - ag.origin
	var d := clampf(to.length(), 0.01, (l1 + l2) * 0.999)
	var dir := to.normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var side := signf(ra.origin.x)
	var pole := Vector3(side * 0.8, -0.6, 0)
	pole = (pole - dir * pole.dot(dir)).normalized()
	var elbow := ag.origin + dir * l1 * ca + pole * l1 * sqrt(1.0 - ca * ca)
	var up_dir := (ag.basis * ra.basis.inverse() * bone).normalized()
	_set_g(arm, Transform3D(Basis(_arc(up_dir, (elbow - ag.origin).normalized())) * ag.basis, ag.origin))
	var fg := _gp(fa)
	var fdir := (fg.basis * rf.basis.inverse() * bone).normalized()
	_set_g(fa, Transform3D(Basis(_arc(fdir, (ag.origin + dir * d - fg.origin).normalized())) * fg.basis, fg.origin))

# поза на стене: руки над головой перехватываются по очереди, ноги по очереди подтягиваются, корпус у стены
func _pose_climb() -> void:
	skel.reset_bone_poses()
	_g.clear()
	var sgn := 1.0 if front_z else -1.0
	var fwd := Vector3(0, 0, sgn)
	var spine: int = _b["spine"]
	if spine >= 0:
		var sg := _gp(spine)
		sg.basis = Basis(Vector3.RIGHT, 0.12 * sgn) * sg.basis
		_set_g(spine, sg)
	for side in ["l", "r"]:
		var ph := _cp + (PI if side == "l" else 0.0)
		var arm: int = _b["arm_" + side]
		if arm >= 0:
			var ag := _gp(arm)
			ag.basis = Basis(Vector3.RIGHT, -(climb_reach + sin(ph) * climb_arm_swing) * sgn) * ag.basis  # минус = вперёд/вверх, как в ходьбе
			if on_rope:
				ag.basis = Basis(Vector3.BACK, rope_arms_in * signf(ag.origin.x)) * ag.basis
			_set_g(arm, ag)
			var fa: int = _b["forearm_" + side]
			if fa >= 0:
				var fg := _gp(fa)
				fg.basis = Basis(Vector3.RIGHT, -(0.35 + (0.5 - 0.5 * sin(ph)) * 0.7) * sgn) * fg.basis
				_set_g(fa, fg)
	for leg: Dictionary in _legs:
		var ph := _cp + (0.0 if String(leg["side"]) == "l" else PI)
		var r := skel.get_bone_global_rest(int(leg["foot"])).origin
		var up := (0.5 + 0.5 * sin(ph)) * climb_knee
		var tgt := Vector3(r.x, r.y + up + 0.08, r.z) + fwd * (climb_wall + up * 0.4)
		_two_bone(int(leg["thigh"]), int(leg["shin"]), int(leg["foot"]), tgt, fwd)

# карабкается: кисти и ступни на самих камнях (точки мира даёт игра, 12t_climb.gd)
var grip: Array[Vector3] = []   # две кисти, две ступни; пусто — общая поза лазания
var _knees_due := false
var _grip_dt := 0.016
var _grip_was := {}             # конечность → [где её цель была, насколько показанное от неё отстало], в осях модели
var grip_free := 0.0            # 0 — держится, 1 — уже встал
var _ease_t := 0.0
var _ease_on := false
var _ease_q: Array[Quaternion] = []
var _ease_p := Vector3.ZERO

func _pose_grip() -> void:
	skel.reset_bone_poses()
	_g.clear()
	var inv := skel.global_transform.affine_inverse()
	var sc := maxf(skel.global_transform.basis.get_scale().y, 0.001)
	var fwd := Vector3(0, 0, 1.0 if front_z else -1.0)
	var right := Vector3.UP.cross(fwd)
	var pts: Array[Vector3] = []
	for q in grip:
		pts.append(inv * q)
	var hold := 1.0 - grip_free
	var hips: int = _b["hips"]
	if hips >= 0:
		# таз переваливается к той ноге, что выше, и подсаживается, если обе близко
		var hg := _gp(hips)
		var hi := pts[2] if pts[2].y > pts[3].y else pts[3]
		var dy := absf(pts[2].y - pts[3].y) * sc
		hg.origin += Vector3(signf(hi.x) * 0.05 / sc, -0.06 / sc, 0) * hold - fwd * 0.05 / sc * hold
		hg.basis = Basis(fwd, -signf(hi.x) * fwd.z * clampf(dy, 0.0, 0.4) * 0.35 * hold) * hg.basis
		_set_g(hips, hg)
	var spine: int = _b["spine"]
	if spine >= 0:
		var up := pts[0] if pts[0].y > pts[1].y else pts[1]
		var low := maxf(0.0, _gp(spine).origin.y + 0.1 / sc - maxf(pts[0].y, pts[1].y)) * sc   # руки ниже груди — выжимается, наклонясь вперёд
		var sg := _gp(spine)
		sg.basis = Basis(Vector3.UP, -signf(up.x) * fwd.z * 0.16 * hold) * Basis(right, (0.14 + clampf(low * 1.6, 0.0, 0.7)) * hold) * sg.basis
		_set_g(spine, sg)
	var head: int = _b["head"]
	if head >= 0:
		var g := _gp(head)
		g.basis = Basis(right, -0.35 * hold) * g.basis   # смотрит, куда лезет
		_set_g(head, g)
	for leg: Dictionary in _legs:
		var rx := skel.get_bone_global_rest(int(leg["foot"])).origin
		var i := 2 if (pts[2].x > pts[3].x) == (rx.x > 0.0) else 3
		var tgt := (pts[i] - fwd * 0.1 / sc + Vector3(0, _ankle(leg) * 0.5 / sc, 0)).lerp(rx, grip_free)
		if knees_on:
			tgt = _grip_soft(leg["side"], _foothold(leg, tgt, fwd), sc)
		_two_bone(int(leg["thigh"]), int(leg["shin"]), int(leg["foot"]), tgt, (fwd + Vector3(signf(rx.x) * 0.35, 0.1, 0)).normalized())
	for side in ["l", "r"]:
		var arm: int = _b["arm_" + side]
		var fa: int = _b["forearm_" + side]
		if arm < 0 or fa < 0:
			continue
		var ra := skel.get_bone_global_rest(arm)
		var i := 0 if (pts[0].x > pts[1].x) == (ra.origin.x > 0.0) else 1
		var rest := _gp(arm).origin + Vector3(signf(ra.origin.x) * 0.1, -0.5, 0) / sc
		_reach_arm(arm, fa, ra, skel.get_bone_global_rest(fa), _grip_soft("h" + String(side), pts[i].lerp(rest, grip_free), sc))

# опора сменилась рывком (сорвался — все четыре сразу): рука и нога доезжают до новой, а не перескакивают за кадр
func _grip_soft(k: String, to: Vector3, sc: float) -> Vector3:
	var w: Array = _grip_was.get(k, [to, Vector3.ZERO])
	var off: Vector3 = w[1]
	var jump: Vector3 = (w[0] as Vector3) - to
	if jump.length() * sc > 0.1:
		off += jump
	off *= exp(-_grip_dt * 13.0)
	_grip_was[k] = [to, off]
	return to + off

# опора, до которой нога дотянется по-человечески. Камень бывает и на высоте таза, и уже позади (перевалил через выступ):
# тогда колено складывалось до конца и нога уходила за спину. Такая ступня ищет опору ниже, под собой
func _foothold(leg: Dictionary, to: Vector3, fwd: Vector3) -> Vector3:
	var a := _gp(int(leg["thigh"])).origin
	var full := skel.get_bone_rest(int(leg["shin"])).origin.length() + skel.get_bone_rest(int(leg["foot"])).origin.length()
	var v := to - a
	v.y = minf(v.y, -0.3 * full)
	var ahead := v.dot(fwd)
	v += fwd * (clampf(ahead, 0.08 * full, 0.6 * full) - ahead)
	var out := signf(skel.get_bone_global_rest(int(leg["foot"])).origin.x)
	v.x = clampf(v.x * out, -0.05 * full, 0.3 * full) * out      # ноги не перекрещиваются
	var flat := v.x * v.x + v.z * v.z
	var least := 0.56 * full      # ближе — пятка прижата к бедру
	v.y = minf(v.y, -sqrt(maxf(0.0, least * least - flat)))
	return a + v

# поза не перескакивает, когда герой хватается за камень и встаёт на ноги: 0.16 с одно перетекает в другое
func _ease(delta: float, on: bool) -> void:
	if on != _ease_on:
		_ease_on = on
		_ease_t = 0.16 if _ease_q.size() == skel.get_bone_count() else 0.0
	var hips: int = _b["hips"]
	if _ease_t > 0.0:
		_ease_t -= delta
		var k := clampf(1.0 - _ease_t / 0.16, 0.0, 1.0)
		for i in _ease_q.size():
			skel.set_bone_pose_rotation(i, _ease_q[i].slerp(skel.get_bone_pose_rotation(i), k))
		if hips >= 0:
			skel.set_bone_pose_position(hips, _ease_p.lerp(skel.get_bone_pose_position(hips), k))
	_ease_q.resize(skel.get_bone_count())
	for i in _ease_q.size():
		_ease_q[i] = skel.get_bone_pose_rotation(i)
	if hips >= 0:
		_ease_p = skel.get_bone_pose_position(hips)

var skid := 0.0     # съезжает по крутому на ногах: присел, откинулся, руки в стороны
var trip := 0.0     # споткнулся: клюнул вперёд, руки ловят равновесие
var uphill := 0.0   # идёт в крутую гору: наклонился вперёд
var _skid_k := 0.0
var _trip_k := 0.0
func _slope_pose() -> void:
	var hips: int = _b["hips"]
	if hips < 0:
		return
	_skid_k = lerpf(_skid_k, skid, 0.2)
	_trip_k = lerpf(_trip_k, sin(PI * sqrt(trip)), 0.25)      # сам по себе обрывался: поза исчезала за кадр
	var tk := _trip_k
	var sc := maxf(skel.global_transform.basis.get_scale().y, 0.001)
	var fwd := Vector3(0, 0, 1.0 if front_z else -1.0)
	var right := Vector3.UP.cross(fwd)
	var feet: Array[Vector3] = []
	for leg: Dictionary in _legs:
		var f := skel.get_bone_global_pose(int(leg["foot"])).origin
		var r := skel.get_bone_global_rest(int(leg["foot"])).origin
		var lead := 0.22 if r.x > 0.0 else 0.02
		feet.append(f.lerp(Vector3(r.x * 1.3, r.y + 0.05 / sc, r.z) + fwd * lead / sc, _skid_k))
	skel.set_bone_pose_position(hips, skel.get_bone_pose_position(hips) - Vector3(0, (0.3 * _skid_k + 0.14 * tk) / sc, 0) - fwd * 0.16 / sc * _skid_k)
	for q: Array in [["spine", 0.32 * uphill + 0.6 * tk - 0.12 * _skid_k], ["head", -0.24 * uphill - 0.3 * tk]]:
		var i: int = _b[q[0]]
		if i >= 0:
			var par := skel.get_bone_parent(i)
			var pb := skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
			skel.set_bone_pose_rotation(i, (pb.inverse() * Basis(right, float(q[1])) * skel.get_bone_global_pose(i).basis).orthonormalized().get_rotation_quaternion())
	var out := maxf(_skid_k * 0.95, tk * 1.1)
	if out > 0.01:
		for r: Array in [["arm_l", 1.0], ["arm_r", -1.0]]:
			var i: int = _b[r[0]]
			if i < 0:
				continue
			var par := skel.get_bone_parent(i)
			var pb := skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
			var wave := sin(Time.get_ticks_msec() * 0.012 + float(r[1])) * 0.25
			skel.set_bone_pose_rotation(i, (pb.inverse() * Basis(Vector3.BACK, signf(skel.get_bone_global_rest(i).origin.x) * out * (1.0 + wave)) * skel.get_bone_global_pose(i).basis).orthonormalized().get_rotation_quaternion())
	_g.clear()
	for i in skel.get_bone_count():
		_g[i] = skel.get_bone_global_pose(i)
	# входит и выходит постепенно: раньше колени и ступни в начале и в конце перескакивали за один кадр
	var w := clampf(maxf(_skid_k, tk) * 4.0, 0.0, 1.0)
	for i in _legs.size():
		var ids := [int(_legs[i]["thigh"]), int(_legs[i]["shin"]), int(_legs[i]["foot"])]
		var old := ids.map(func(b: int) -> Quaternion: return skel.get_bone_pose_rotation(b))
		_two_bone(ids[0], ids[1], ids[2], feet[i], fwd)
		for j in 3:
			skel.set_bone_pose_rotation(ids[j], (old[j] as Quaternion).slerp(skel.get_bone_pose_rotation(ids[j]), w))

func _two_bone(t: int, s: int, f: int, target: Vector3, pole: Vector3) -> void:
	var gt0 := _gp(t)
	var a := gt0.origin
	var shin_loc := skel.get_bone_rest(s)
	var foot_loc := skel.get_bone_rest(f)
	var l1 := shin_loc.origin.length()
	var l2 := foot_loc.origin.length()
	if l1 < 0.0001 or l2 < 0.0001:
		return
	var to := target - a
	var d := clampf(to.length(), 0.01, (l1 + l2) * 0.999)
	var dir := to.normalized() if to.length() > 0.0001 else Vector3.DOWN
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var h := l1 * sqrt(1.0 - ca * ca)
	var pp := pole - dir * pole.dot(dir)
	pp = pp.normalized() if pp.length() > 0.0001 else Vector3.FORWARD
	var knee := a + dir * l1 * ca + pp * h
	var foot_p := a + dir * d
	# бедро
	var r0 := (gt0.basis * shin_loc.origin).normalized()
	var r1 := (knee - a).normalized()
	var gt := Transform3D(Basis(_arc(r0, r1)) * gt0.basis, a)
	_set_g(t, gt)
	# голень
	var gs0 := gt * shin_loc
	var s0 := (gs0.basis * foot_loc.origin).normalized()
	var s1 := (foot_p - gs0.origin).normalized()
	var gs := Transform3D(Basis(_arc(s0, s1)) * gs0.basis, gs0.origin)
	_set_g(s, gs)
	# ступня — ровно, как в покое (не крутится вместе с голенью)
	var hips: int = _b["hips"]
	var gf := Transform3D(skel.get_bone_global_rest(f).basis, gs * foot_loc.origin)
	if hips >= 0:
		var yaw := _gp(hips).basis * skel.get_bone_global_rest(hips).basis.inverse()
		gf.basis = yaw * gf.basis
	_set_g(f, gf)

# ───── КОЛЕНИ ─────

var knees_on := true                      # выключает только проверка «до и после»
const KNEE_LOW := 0.66                    # ниже этой доли своей высоты таз от щита и подкрадывания не опускается
const KNEE_OUT := deg_to_rad(38.0)        # насколько колено может уйти наружу от «прямо перед тазом»
const KNEE_IN := deg_to_rad(20.0)         # и внутрь
const KNEE_FOLD := deg_to_rad(138.0)      # предел сгиба
const TOE_MAX := deg_to_rad(32.0)         # и насколько носок — в сторону от колена

## последнее слово о ногах, после всех поз и клипов: колено гнётся только вперёд, чашечка — на сгибе, носок — за коленом.
## Таз и щиколотки остаются на местах. Без этого выпад, щит и поворот таза, сложившись, выворачивали ногу назад
func _knees() -> void:
	var hips: int = _b["hips"]
	if hips < 0 or not knees_on or not has_meta("hero_self"):
		return
	var hb := (skel.get_bone_global_pose(hips).basis * skel.get_bone_global_rest(hips).basis.inverse()).orthonormalized()
	var face := hb * Vector3(0, 0, 1.0 if front_z else -1.0)
	for leg: Dictionary in _legs:
		var t: int = leg["thigh"]
		var s: int = leg["shin"]
		var f: int = leg["foot"]
		var gt := skel.get_bone_global_pose(t)
		var gs := skel.get_bone_global_pose(s)
		var gf := skel.get_bone_global_pose(f)
		var to := gf.origin - gt.origin
		if to.length() < 0.01:
			continue
		var n := to.normalized()
		# «вперёд» для этой ноги: перёд таза, повёрнутый вместе с ней
		var ahead := Quaternion(-hb.y, n) * face if n.dot(hb.y) < 0.98 else hb.y
		ahead = (ahead - n * ahead.dot(n)).normalized()
		var kn := gs.origin - gt.origin
		var b := kn - n * kn.dot(n)
		var far := b.length() / maxf(kn.length(), 0.001)
		# у почти прямой ноги сгиб смотрит куда попало — берём «вперёд»
		var ang := ahead.signed_angle_to(b.normalized(), n) * smoothstep(0.04, 0.16, far) if far > 0.01 else 0.0
		var out := signf(skel.get_bone_global_rest(t).origin.x) * (1.0 if front_z else -1.0)
		# синус: колено, смотревшее назад, выходит вперёд плавно, а не прыгает с одного бока на другой
		ang = clampf(sin(ang) * -out, -KNEE_IN, KNEE_OUT) * -out
		var pole := ahead.rotated(n, ang)
		var l1 := skel.get_bone_rest(s).origin.length()
		var l2 := skel.get_bone_rest(f).origin.length()
		var near := sqrt(l1 * l1 + l2 * l2 - 2.0 * l1 * l2 * cos(PI - KNEE_FOLD))      # сильнее колено не складывается
		var d := clampf(to.length(), near, (l1 + l2) * 0.999)
		var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
		var knee := gt.origin + n * l1 * ca + pole * l1 * sqrt(1.0 - ca * ca)
		var ax := pole.cross(n).normalized()      # ось сустава: одна у бедра и голени
		_hinge(t, s, knee - gt.origin, ax)
		_hinge(s, f, gt.origin + n * d - knee, ax)
		# носок
		var fr := skel.get_bone_global_rest(f).basis.orthonormalized()
		var fb := gf.basis.orthonormalized()
		var toe := fb * (fr.inverse() * Vector3(0, 0, 1.0 if front_z else -1.0))
		var off := asin(clampf(toe.dot(ax), -1.0, 1.0))
		if absf(off) > TOE_MAX:
			var up := fb * (fr.inverse() * Vector3.UP)
			var turn := absf(off) - TOE_MAX
			var q := Basis(up, turn)
			if absf(asin(clampf((q * toe).dot(ax), -1.0, 1.0))) > absf(off):
				q = Basis(up, -turn)
			fb = q * fb
		var pb := skel.get_bone_global_pose(s).basis.orthonormalized()
		skel.set_bone_pose_rotation(f, (pb.inverse() * fb).get_rotation_quaternion())

# кость i смотрит вдоль dir (к кости next), ось колена — ax
func _hinge(i: int, next: int, dir: Vector3, ax: Vector3) -> void:
	var r := skel.get_bone_global_rest(i).basis.orthonormalized()
	var y := (r * skel.get_bone_rest(next).origin).normalized()
	var x := Vector3(0, 0, 1.0 if front_z else -1.0).cross(y).normalized()      # та же ось в покое, колено вперёд
	var rest := Basis(x, y, x.cross(y))
	var yy := dir.normalized()
	var xx := (ax - yy * ax.dot(yy)).normalized()
	var g := Basis(xx, yy, xx.cross(yy)) * rest.transposed() * r
	var p := skel.get_bone_parent(i)
	var pb := skel.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY
	skel.set_bone_pose_rotation(i, (pb.inverse() * g).get_rotation_quaternion())

func _arc(a: Vector3, b: Vector3) -> Quaternion:
	var c := a.cross(b)
	var dt := a.dot(b)
	if c.length() < 0.000001:
		return Quaternion() if dt > 0.0 else Quaternion(Vector3.RIGHT, PI)
	return Quaternion(a, b)
