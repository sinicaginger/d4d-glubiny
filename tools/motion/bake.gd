extends SceneTree
## Собирает animations/hero_motion.res из .glb с человеческим скелетом (покой — руки в стороны).
##   godot --headless --script res://tools/motion/bake.gd -- <папка с .glb>
## Файлы: Quaternius, Universal Animation Library 1 и 2 (Standard), CC0 — opengameart.org; назвать UAL1.glb и UAL2.glb.
## Что взять и как назвать — LIST: [файл, анимация (несколько подряд — через «+»), имя у нас, по кругу]

const LIST := [
	["UAL1", "Idle_Loop", "idle", true],
	["UAL1", "Walk_Loop", "walk", true],
	["UAL1", "Jog_Fwd_Loop", "jog", true],
	["UAL1", "Sprint_Loop", "sprint", true],
	["UAL1", "Jump_Start", "jump", false],
	["UAL1", "Jump_Loop", "fall", true],
	["UAL1", "Jump_Land", "land", false],
	["UAL2", "Sword_Regular_A+Sword_Regular_A_Rec", "cut_a", false],
	["UAL2", "Sword_Regular_B+Sword_Regular_B_Rec", "cut_b", false],
	["UAL2", "Sword_Regular_C", "cut_c", false],
	["UAL1", "Sword_Attack", "cut_down", false],
	["UAL1", "Roll", "roll", false],
	["UAL1", "Punch_Jab", "cut_jab", false],
	["UAL1", "Punch_Cross", "cut_cross", false],
	["UAL2", "Melee_Hook+Melee_Hook_Rec", "cut_hook", false],
	["UAL2", "OverhandThrow", "cut_throw", false],
]
# гоблинам (GoblinRig) — отдельным файлом animations/goblin_motion.res:  … -- <папка> goblin
const GOBLIN := [
	["UAL1", "Crouch_Idle_Loop", "lurk", true],
	["UAL1", "Sword_Idle", "ready", true],
	["UAL1", "Hit_Chest", "hurt", false],
]
# наша кость → имена в файлах
const NAMES := {
	"hips": ["DEF-hips", "hips", "pelvis"], "spine": ["DEF-spine.001", "spine", "spine_01"], "chest": ["DEF-spine.002", "spine_02"], "upperChest": ["DEF-spine.003", "chest", "spine_03"],
	"neck": ["DEF-neck", "neck_01"], "head": ["DEF-head", "head", "Head"],
	"leftShoulder": ["DEF-shoulder.L", "clavicle_l"], "leftUpperArm": ["DEF-upper_arm.L", "upperarm.l", "upperarm_l"], "leftLowerArm": ["DEF-forearm.L", "lowerarm.l", "lowerarm_l"], "leftHand": ["DEF-hand.L", "wrist.l", "hand_l"],
	"rightShoulder": ["DEF-shoulder.R", "clavicle_r"], "rightUpperArm": ["DEF-upper_arm.R", "upperarm.r", "upperarm_r"], "rightLowerArm": ["DEF-forearm.R", "lowerarm.r", "lowerarm_r"], "rightHand": ["DEF-hand.R", "wrist.r", "hand_r"],
	"leftUpperLeg": ["DEF-thigh.L", "upperleg.l", "thigh_l"], "leftLowerLeg": ["DEF-shin.L", "lowerleg.l", "calf_l"], "leftFoot": ["DEF-foot.L", "foot.l", "foot_l"], "leftToes": ["DEF-toe.L", "toes.l", "ball_l"],
	"rightUpperLeg": ["DEF-thigh.R", "upperleg.r", "thigh_r"], "rightLowerLeg": ["DEF-shin.R", "lowerleg.r", "calf_r"], "rightFoot": ["DEF-foot.R", "foot.r", "foot_r"], "rightToes": ["DEF-toe.R", "toes.r", "ball_r"]}
const FPS := 30.0

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var lib := MotionLib.new()
	lib.fps = FPS
	var got := {}
	var goblin := "goblin" in OS.get_cmdline_user_args()
	for e: Array in (GOBLIN if goblin else LIST):
		var f: String = e[0]
		if not got.has(f):
			got[f] = _open(dir.path_join(f + ".glb"))
		if (got[f] as Dictionary).is_empty():
			printerr("нет файла ", f)
			continue
		lib.clips[e[2]] = _bake(got[f], e)
	print("запись: ", ResourceSaver.save(lib, "res://animations/%s_motion.res" % ("goblin" if goblin else "hero"), ResourceSaver.FLAG_COMPRESS))
	await process_frame
	OS.kill(OS.get_process_id())

# дерево костей: имя → {rest (местный покой), up (родитель)}; kids — порядок от корня
func _open(path: String) -> Dictionary:
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	if d.append_from_file(path, s) != OK:
		return {}
	var root := d.generate_scene(s)
	var b := {}
	var order := []
	_walk(root, "", b, order)
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	return {"bones": b, "order": order, "ap": ap}

func _walk(n: Node, up: String, b: Dictionary, order: Array) -> void:
	var nm := String(n.name)
	if n is Node3D:
		b[nm] = {"rest": (n as Node3D).transform, "up": up}
		order.append(nm)
	if n is Skeleton3D:
		var sk := n as Skeleton3D
		for i in sk.get_bone_count():
			var p := sk.get_bone_parent(i)
			b[sk.get_bone_name(i)] = {"rest": sk.get_bone_rest(i), "up": sk.get_bone_name(p) if p >= 0 else nm}
			order.append(sk.get_bone_name(i))
	for c in n.get_children():
		_walk(c, nm, b, order)

func _global(src: Dictionary, loc: Dictionary) -> Dictionary:
	var g := {}
	for nm: String in src["order"]:
		var e: Dictionary = src["bones"][nm]
		var t: Transform3D = loc.get(nm, e["rest"])
		g[nm] = (g[e["up"]] as Transform3D) * t if e["up"] != "" and g.has(e["up"]) else t
	return g

func _find(src: Dictionary, role: String) -> String:
	for q: String in NAMES[role]:
		for v: String in [q, q.replace(".", "_")]:
			if (src["bones"] as Dictionary).has(v):
				return v
	return ""

func _bake(src: Dictionary, e: Array) -> Dictionary:
	var c := {}
	for a: String in String(e[1]).split("+"):
		var q := _one(src, a, e)
		if c.is_empty():
			c = q
		else:      # следующий кусок начинается там, где кончился прошлый
			c["rot"] = (c["rot"] as PackedFloat32Array) + (q["rot"] as PackedFloat32Array).slice(MotionLib.N * 4)
			c["hip"] = (c["hip"] as PackedVector3Array) + (q["hip"] as PackedVector3Array).slice(1)
			c["down"] = (c["down"] as PackedByteArray) + (q["down"] as PackedByteArray).slice(1)
			c["n"] = int(c["n"]) + int(q["n"]) - 1
	if String(e[2]).begins_with("cut") or e[2] == "roll":
		_stay(c)
	return c

# в записи удара боец проходит вперёд; в игре героя двигает игра. Общий путь убираем, рывок таза вперёд и назад остаётся
func _stay(c: Dictionary) -> void:
	var h: PackedVector3Array = c["hip"]
	var o := h.duplicate()
	var w := 0.2 * FPS
	for i in h.size():
		var sum := Vector3.ZERO
		var k := 0.0
		for j in range(i - int(w * 3), i + int(w * 3) + 1):
			var g := exp(-0.5 * pow((j - i) / w, 2.0))
			sum += h[clampi(j, 0, h.size() - 1)] * g
			k += g
		sum /= k
		o[i] = Vector3(h[i].x - sum.x, h[i].y, h[i].z - sum.z)
	c["hip"] = o

func _one(src: Dictionary, a: String, e: Array) -> Dictionary:
	var ap: AnimationPlayer = src["ap"]
	var an := ap.get_animation(a)
	var tr := {}
	for t in an.get_track_count():
		var p := an.track_get_path(t)
		var nm := String(p.get_subname(0)) if p.get_subname_count() > 0 else String(p.get_name(p.get_name_count() - 1))
		if not tr.has(nm):
			tr[nm] = {}
		tr[nm][an.track_get_type(t)] = t
	var rest := _global(src, {})
	var bone := {}
	var fix := {}     # поправка покоя: руки ровно в стороны, ноги ровно вниз
	for r: String in MotionLib.ROLES:
		bone[r] = _find(src, r)
	for r: String in MotionLib.ROLES:
		var want := Vector3.ZERO
		var to: String = {"leftUpperArm": "leftLowerArm", "leftLowerArm": "leftHand", "rightUpperArm": "rightLowerArm", "rightLowerArm": "rightHand",
			"leftUpperLeg": "leftLowerLeg", "leftLowerLeg": "leftFoot", "rightUpperLeg": "rightLowerLeg", "rightLowerLeg": "rightFoot"}.get(r, "")
		if r.ends_with("Arm"):
			want = Vector3.RIGHT if r.begins_with("left") else Vector3.LEFT
		elif r.ends_with("Leg"):
			want = Vector3.DOWN
		fix[r] = Basis.IDENTITY
		if to != "" and bone[r] != "":
			var dir := ((rest[bone[to]] as Transform3D).origin - (rest[bone[r]] as Transform3D).origin).normalized()
			fix[r] = Basis(Quaternion(want, dir))
			if want.angle_to(dir) > 0.15:
				print("   покой не «руки в стороны»: ", r, " ", dir)
	var hip0 := (rest[bone["hips"]] as Transform3D).origin
	var n := maxi(2, int(round(an.length * FPS)) + 1)
	var rot := PackedFloat32Array()
	var hip := PackedVector3Array()
	var was: Array[Quaternion] = []
	was.resize(MotionLib.N)
	var feet := []
	for k in n:
		var t := an.length * k / (n - 1)
		var loc := {}
		for nm: String in tr:
			if not (src["bones"] as Dictionary).has(nm):
				continue
			var x: Transform3D = src["bones"][nm]["rest"]
			var q := x.basis.get_rotation_quaternion()
			var pos := x.origin
			if tr[nm].has(Animation.TYPE_ROTATION_3D):
				q = an.rotation_track_interpolate(tr[nm][Animation.TYPE_ROTATION_3D], t)
			if tr[nm].has(Animation.TYPE_POSITION_3D):
				pos = an.position_track_interpolate(tr[nm][Animation.TYPE_POSITION_3D], t)
			loc[nm] = Transform3D(Basis(q).scaled(x.basis.get_scale()), pos)
		var g := _global(src, loc)
		var dg := []
		for i in MotionLib.N:
			var r: String = MotionLib.ROLES[i]
			var pd: Basis = dg[MotionLib.PARENT[i]] if i > 0 else Basis.IDENTITY
			var d := pd
			if bone[r] != "":
				d = (g[bone[r]] as Transform3D).basis.orthonormalized() * (rest[bone[r]] as Transform3D).basis.orthonormalized().inverse() * (fix[r] as Basis)
			dg.append(d)
			var q := (pd.inverse() * d).get_rotation_quaternion()
			if k > 0 and q.dot(was[i]) < 0.0:
				q = -q
			was[i] = q
			rot.append_array([q.x, q.y, q.z, q.w])
		hip.append(((g[bone["hips"]] as Transform3D).origin - hip0) / hip0.y)
		var row := []
		for s in ["leftFoot", "rightFoot"]:
			row.append(((g[bone[s]] as Transform3D).origin - (rest[bone[s]] as Transform3D).origin) / hip0.y)
		row.append((g[bone["rightHand"]] as Transform3D).origin / hip0.y)
		for s in ["leftToes", "rightToes"]:
			row.append(((g[bone[s]] as Transform3D).origin - (rest[bone[s]] as Transform3D).origin) / hip0.y)
		feet.append(row)
	var c := {"n": n, "rot": rot, "hip": hip, "loop": e[3]}
	print("%s ← %s, %d кадров" % [e[2], a, n])
	if e[3]:
		_gait(c, feet)
	else:
		_hand(feet)
		c["down"] = _down(feet)
	return c

# шаг: где левая ступня встаёт (доля круга) и скорость, при которой опорная ступня не едет (высот таза в секунду)
func _gait(c: Dictionary, feet: Array) -> void:
	var n: int = c["n"]
	var v := []
	var low := [1e9, 1e9]
	for r: Array in feet:
		for s in 2:
			low[s] = minf(low[s], r[s].y)
	var down := [[], []]
	for k in n - 1:
		for s in 2:
			var a: Vector3 = feet[k][s]
			var b: Vector3 = feet[(k + 1) % (n - 1)][s]
			var vz := (b.z - a.z) * FPS
			down[s].append(a.y - low[s] < 0.06 and vz < 0.0)
			if down[s][-1]:
				v.append(-vz)
	v.sort()
	c["speed"] = v[v.size() / 2] if not v.is_empty() else 0.0
	c["foot"] = 0.0
	for k in n - 1:
		if down[0][k] and not down[0][(k + n - 2) % (n - 1)]:
			c["foot"] = float(k) / (n - 1)
			break
	print("   скорость ", c["speed"], ", левая встаёт ", c["foot"], "  ", "".join(down[0].map(func(x: bool) -> String: return "L" if x else ".")), " ", "".join(down[1].map(func(x: bool) -> String: return "R" if x else ".")))

# по кадрам: 1 — левая ступня стоит, 2 — правая, 3 — обе
func _down(feet: Array) -> PackedByteArray:
	var o := PackedByteArray()
	for k in feet.size():
		var b := 0
		for s in 2:
			var a: Vector3 = feet[maxi(0, k - 1)][s]
			var z: Vector3 = feet[mini(feet.size() - 1, k + 1)][s]
			if (feet[k][3 + s] as Vector3).y < 0.07 and a.distance_to(z) * FPS / 2.0 < 0.8:      # носок на земле, щиколотка почти не едет
				b |= 1 << s
		o.append(b)
	print("   ступни: ", "".join(Array(o).map(func(x: int) -> String: return ".LR#"[x])))
	return o

func _hand(feet: Array) -> void:
	var s := "   кисть, скорость по кадрам:"
	for k in range(1, feet.size()):
		s += " %.0f" % ((feet[k][2] as Vector3).distance_to(feet[k - 1][2]) * FPS * 10.0)
	print(s)
