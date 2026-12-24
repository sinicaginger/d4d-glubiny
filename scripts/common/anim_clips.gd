@tool
class_name AnimClips
extends RefCounted
## КЛИПЫ ГЕРОЯ. Откуда берутся:
##  1) animations/hero_clips.tres — библиотека, её правишь в Godot на сцене scenes/hero_clips.tscn (вкладка «Анимация»);
##  2) файлы .glb и .fbx в animations/import — чужие анимации на человеческом скелете (Mixamo, Quaternius, KayKit, свои
##     из Blender). Кости узнаются по именам, движение само переносится на скелет героя.

const LIB := "res://animations/hero_clips.tres"
const DIR := "res://animations/import/"
## роль → кость models/hero_rig.tscn. В клипах повороты — в осях этого скелета
const BONES := {"hips": "hips", "spine": "spine", "chest": "chest", "head": "head",
	"arm_l": "upper_arm.L", "forearm_l": "forearm.L", "hand_l": "hand.L",
	"arm_r": "upper_arm.R", "forearm_r": "forearm.R", "hand_r": "hand.R",
	"thigh_l": "thigh.L", "shin_l": "shin.L", "foot_l": "foot.L",
	"thigh_r": "thigh.R", "shin_r": "shin.R", "foot_r": "foot.R"}
const PARENT := {"hips": "", "spine": "hips", "chest": "spine", "head": "chest",
	"arm_l": "chest", "forearm_l": "arm_l", "hand_l": "forearm_l", "arm_r": "chest", "forearm_r": "arm_r", "hand_r": "forearm_r",
	"thigh_l": "hips", "shin_l": "thigh_l", "foot_l": "shin_l", "thigh_r": "hips", "shin_r": "thigh_r", "foot_r": "shin_r"}
## длины костей hero_rig (без пропорций из hero_look): по ним клип меряет шаг
const REST := {"hips": Vector3(0, 0.92, 0), "spine": Vector3(0, 0.12, 0), "chest": Vector3(0, 0.2, 0), "head": Vector3(0, 0.24, 0),
	"arm_l": Vector3(0.22, 0.2, 0), "forearm_l": Vector3(0, -0.27, 0), "hand_l": Vector3(0, -0.25, 0),
	"arm_r": Vector3(-0.22, 0.2, 0), "forearm_r": Vector3(0, -0.27, 0), "hand_r": Vector3(0, -0.25, 0),
	"thigh_l": Vector3(0.1, -0.04, 0), "shin_l": Vector3(0, -0.4, 0), "foot_l": Vector3(0, -0.4, 0),
	"thigh_r": Vector3(-0.1, -0.04, 0), "shin_r": Vector3(0, -0.4, 0), "foot_r": Vector3(0, -0.4, 0)}

static var _files := {}      # файл → {имя → Animation, уже на скелете героя}
static var _lib: AnimationLibrary = null
static var _lib_mt := 0
static var _next := 0
static var _info := {}       # имя → разобранный клип (clip())

static func library() -> AnimationLibrary:
	if _lib == null and ResourceLoader.exists(LIB):
		_lib = load(LIB) as AnimationLibrary
		_lib_mt = FileAccess.get_modified_time(LIB) if FileAccess.file_exists(LIB) else 0
	return _lib

## запуск из редактора: сохранила сцену с клипами — игра подхватит
static func hot() -> void:
	var now := Time.get_ticks_msec()
	if Engine.is_editor_hint() or not OS.has_feature("editor") or now < _next:
		return
	_next = now + 700
	if _lib != null and FileAccess.file_exists(LIB) and FileAccess.get_modified_time(LIB) != _lib_mt:
		var n := ResourceLoader.load(LIB, "", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
		_lib_mt = FileAccess.get_modified_time(LIB)
		if n != null:
			_lib = n
			_info.clear()

## все клипы, какие можно выбрать
static func names() -> PackedStringArray:
	var out := PackedStringArray()
	if library() != null:
		for a in library().get_animation_list():
			if a != &"RESET":
				out.append(a)
	if DirAccess.dir_exists_absolute(DIR):
		for f in ResourceLoader.list_directory(DIR):
			if f.get_extension().to_lower() in ["glb", "gltf", "fbx"]:
				for a: String in _file(f):
					out.append("%s: %s" % [f.get_basename(), a])
	return out

static func animation(nm: String) -> Animation:
	if library() != null and library().has_animation(nm):
		return library().get_animation(nm)
	if ": " in nm:
		var base := nm.get_slice(": ", 0)
		for e: String in [".glb", ".fbx", ".gltf"]:
			if ResourceLoader.exists(DIR + base + e):
				return _file(base + e).get(nm.substr(base.length() + 2))
	return null

static func _file(f: String) -> Dictionary:
	if _files.has(f):
		return _files[f]
	var out := {}
	_files[f] = out
	var ps := load(DIR + f) as PackedScene
	if ps == null:
		return out
	var n := ps.instantiate()
	var sk := _find(n, "Skeleton3D") as Skeleton3D
	var ap := _find(n, "AnimationPlayer") as AnimationPlayer
	if sk != null and ap != null:
		for a in ap.get_animation_list():
			if a == "RESET":
				continue
			var r := retarget(n, sk, ap.get_animation(a))
			if r != null:
				out[String(a).get_slice("|", String(a).get_slice_count("|") - 1).replace(",", " ")] = r
	n.free()
	return out

static func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r != null:
			return r
	return null

# ---------- разбор клипа для игры ----------

## {anim, len, loop, rot: роль → дорожка, pos: дорожка таза, foot0: доля цикла, где левая ступня встаёт на землю,
##  walk_speed: скорость, на которой ступни не скользят, м/с}
static func clip(nm: String) -> Dictionary:
	if nm == "":
		return {}
	if _info.has(nm):
		return _info[nm]
	var a := animation(nm)
	var c := parse(a) if a != null and a.length > 0.01 else {}
	_info[nm] = c
	return c

static func parse(a: Animation, gait := true) -> Dictionary:
	var c := {"anim": a, "len": a.length, "loop": a.loop_mode != Animation.LOOP_NONE, "rot": {}, "pos": -1}
	var by_bone := {}
	for r: String in BONES:
		by_bone[BONES[r]] = r
	for t in a.get_track_count():
		var role: String = by_bone.get(String(a.track_get_path(t).get_concatenated_subnames()), "")
		if role == "" or not a.track_is_enabled(t) or a.track_get_key_count(t) == 0:
			continue
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			c["rot"][role] = t
		elif a.track_get_type(t) == Animation.TYPE_POSITION_3D and role == "hips":
			c["pos"] = t
	if gait:
		_gait(c)
	return c

static func rot(c: Dictionary, role: String, t: float) -> Quaternion:
	var tr: int = (c["rot"] as Dictionary).get(role, -1)
	return (c["anim"] as Animation).rotation_track_interpolate(tr, t) if tr >= 0 else Quaternion()

## сдвиг таза от покоя, м (в размерах hero_rig)
static func hips(c: Dictionary, t: float) -> Vector3:
	return (c["anim"] as Animation).position_track_interpolate(int(c["pos"]), t) - (REST["hips"] as Vector3) if int(c["pos"]) >= 0 else Vector3.ZERO

## поза клипа в осях модели: роль → Transform3D
static func pose(c: Dictionary, t: float) -> Dictionary:
	var g := {}
	for r: String in BONES:
		var o: Vector3 = REST[r]
		if r == "hips":
			o += hips(c, t)
		var loc := Transform3D(Basis(rot(c, r, t)), o)
		g[r] = (g[PARENT[r]] as Transform3D) * loc if PARENT[r] != "" else loc
	return g

static func _gait(c: Dictionary) -> void:
	const N := 48
	var ln: float = c["len"]
	var z := PackedFloat32Array()
	var y := PackedFloat32Array()
	for i in N:
		var p: Vector3 = (pose(c, ln * float(i) / N)["foot_l"] as Transform3D).origin
		z.append(p.z)
		y.append(p.y)
	var lo := INF
	for v in y:
		lo = minf(lo, v)
	var best := 0
	var sum := 0.0
	var cnt := 0
	for i in N:
		if z[i] > z[best]:
			best = i
		var j := (i + 1) % N
		if y[i] < lo + 0.05 and y[j] < lo + 0.05 and z[i] > z[j]:   # опора: ступня едет назад под телом
			sum += (z[i] - z[j]) * N / ln
			cnt += 1
	c["foot0"] = float(best) / N
	c["walk_speed"] = maxf(0.3, sum / cnt) if cnt > 0 else 1.0

# ---------- перенос чужой анимации на скелет героя ----------

# слова в именах костей (после очистки: только буквы и цифры, без стороны)
const WORDS := {
	"hips": ["hips", "pelvis", "hip"], "spine": ["spine", "abdomen", "spine0", "spine01", "spine1", "torso"],
	"chest": ["upperchest", "spine3", "spine03", "chest", "spine2", "spine02", "torso", "spine1", "spine01"], "head": ["head"],
	"arm": ["upperarm", "arm", "uparm"], "forearm": ["forearm", "lowerarm", "lowarm"], "hand": ["hand", "wrist"],
	"thigh": ["thigh", "upleg", "upperleg"], "shin": ["shin", "calf", "lowerleg", "leg", "lowleg"], "foot": ["foot", "ankle"],
	"neck": ["neck", "neck01", "neck1"], "toe": ["toebase", "toes", "toe", "ball"]}

# имя кости → [слово, сторона]
static func _split(nm: String) -> Array:
	var s := nm.get_slice(":", nm.get_slice_count(":") - 1).to_lower()
	var side := ""
	for pr: String in ["neo_", "bip01", "bip001", "def-", "mixamorig_", "mixamorig", "cc_base_", "b_"]:
		s = s.trim_prefix(pr)
	for q: Array in [["left", "l"], ["right", "r"]]:
		if q[0] in s:
			side = q[1]
			s = s.replace(q[0], "")
	if side == "":
		for sd: String in ["l", "r"]:
			for sep: String in [".", "_", "-", " "]:
				if s.ends_with(sep + sd):
					side = sd
					s = s.trim_suffix(sep + sd)
				elif s.begins_with(sd + sep):
					side = sd
					s = s.trim_prefix(sd + sep)
				elif sep + sd + sep in s:
					side = sd
					s = s.replace(sep + sd + sep, "")
	var out := ""
	for ch in s:
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
	return [out, side]

static func _map(sk: Skeleton3D) -> Dictionary:
	var by := {}
	for i in sk.get_bone_count():
		var s := _split(sk.get_bone_name(i))
		var k: String = s[0] + "|" + s[1]
		if not by.has(k):
			by[k] = i
	var m := {}
	for role: String in ["hips", "spine", "chest", "neck", "head", "arm_l", "arm_r", "forearm_l", "forearm_r", "hand_l", "hand_r",
			"thigh_l", "thigh_r", "shin_l", "shin_r", "foot_l", "foot_r", "toe_l", "toe_r"]:
		var sd := role.right(1) if role.ends_with("_l") or role.ends_with("_r") else ""
		var w := role.trim_suffix("_" + sd) if sd != "" else role
		for x: String in WORDS[w]:
			if by.has(x + "|" + sd) and not (role == "chest" and by[x + "|"] == m.get("spine", -1)):
				m[role] = by[x + "|" + sd]
				break
	return m

## anim — анимация скелета sk внутри сцены root. Возвращает новую Animation на костях hero_rig (null — скелет не похож на человека)
static func retarget(root: Node, sk: Skeleton3D, anim: Animation, fps := 15.0) -> Animation:
	var m := _map(sk)
	for need: String in ["hips", "head", "arm_l", "arm_r", "forearm_l", "forearm_r", "thigh_l", "thigh_r", "shin_l", "shin_r"]:
		if not m.has(need):
			push_warning("Клипы: в скелете нет кости «%s» — анимация не перенесена" % need)
			return null
	# скелет → сцена (в .glb и .fbx между ними бывает поворот и масштаб)
	var top := sk.transform
	var p := sk.get_parent()
	while p != null and p != root:
		if p is Node3D:
			top = (p as Node3D).transform * top
		p = p.get_parent()
	var n := sk.get_bone_count()
	var tr_r := {}
	var tr_p := {}
	var tr_s := {}
	for t in anim.get_track_count():
		var b := sk.find_bone(String(anim.track_get_path(t).get_concatenated_subnames()))
		if b < 0:
			continue
		match anim.track_get_type(t):
			Animation.TYPE_ROTATION_3D: tr_r[b] = t
			Animation.TYPE_POSITION_3D: tr_p[b] = t
			Animation.TYPE_SCALE_3D: tr_s[b] = t
	var fk := func(tm: float) -> Array[Transform3D]:   # tm < 0 — поза покоя
		var g: Array[Transform3D] = []
		for i in n:
			var r := sk.get_bone_rest(i)
			if tm >= 0.0:
				var q := anim.rotation_track_interpolate(tr_r[i], tm) if tr_r.has(i) else r.basis.get_rotation_quaternion()
				var o := anim.position_track_interpolate(tr_p[i], tm) if tr_p.has(i) else r.origin
				var s := anim.scale_track_interpolate(tr_s[i], tm) if tr_s.has(i) else r.basis.get_scale()
				r = Transform3D(Basis(q).scaled_local(s), o)
			var par := sk.get_bone_parent(i)
			g.append((g[par] if par >= 0 else top) * r)
		return g
	var rest: Array[Transform3D] = fk.call(-1.0)
	var at := func(g: Array[Transform3D], role: String) -> Vector3:
		return g[int(m[role])].origin
	# куда смотрит: левое бедро должно быть со стороны +X. Доворот — кратный 90° (поза покоя бывает вполоборота)
	var lr: Vector3 = at.call(rest, "thigh_l") - at.call(rest, "thigh_r")
	var yaw := Basis(Vector3.UP, snappedf(atan2(lr.z, lr.x), PI * 0.5))
	# наша кость → направление чужой в покое
	var al := {}
	var frame := func(left: Vector3, up: Vector3) -> Basis:
		var y := up.normalized()
		var x := (left - y * left.dot(y)).normalized()
		return Basis(x, y, x.cross(y))
	var neck := "neck" if m.has("neck") else "head"
	var hip_up := "spine" if m.has("spine") else neck
	var shoulders: Vector3 = at.call(rest, "arm_l") - at.call(rest, "arm_r")
	al["hips"] = frame.call(lr, at.call(rest, hip_up) - (at.call(rest, "thigh_l") + at.call(rest, "thigh_r")) * 0.5)
	if m.has("chest"):
		al["chest"] = frame.call(shoulders, at.call(rest, neck) - at.call(rest, "chest"))
	if m.has("spine"):
		al["spine"] = frame.call(lr.normalized() + shoulders.normalized(), at.call(rest, "chest" if m.has("chest") else neck) - at.call(rest, "spine"))
	for sd: String in ["_l", "_r"]:
		for q: Array in [["arm", "forearm"], ["forearm", "hand"], ["hand", ""], ["thigh", "shin"], ["shin", "foot"]]:
			var a: String = q[0] + sd
			var dir := Vector3.ZERO
			if q[1] != "" and m.has(a) and m.has(q[1] + sd):
				dir = at.call(rest, q[1] + sd) - at.call(rest, a)
			elif q[0] == "hand" and m.has("hand" + sd):
				dir = at.call(rest, "hand" + sd) - at.call(rest, "forearm" + sd)   # кисть — продолжение предплечья
			if dir.length() > 0.00001:
				al[a] = Basis(_arc(Vector3.DOWN, dir.normalized()))
	var leg: float = (at.call(rest, "thigh_l") as Vector3).distance_to(at.call(rest, "shin_l")) + ((at.call(rest, "shin_l") as Vector3).distance_to(at.call(rest, "foot_l")) if m.has("foot_l") else 0.0)
	var k := 0.8 / maxf(leg, 0.000001)   # бедро и голень героя вместе — 0.8 м
	var out := Animation.new()
	out.length = anim.length
	var cnt := maxi(2, int(ceil(anim.length * fps)) + 1)
	# первая и последняя поза одинаковые — это цикл: последний ключ лишний, Godot сам замыкает на первый
	var g0: Array[Transform3D] = fk.call(0.0)
	var g1: Array[Transform3D] = fk.call(anim.length)
	var cycle := true
	for role: String in BONES:
		if m.has(role) and g0[int(m[role])].basis.orthonormalized().get_rotation_quaternion().angle_to(g1[int(m[role])].basis.orthonormalized().get_rotation_quaternion()) > 0.25:
			cycle = false
	if cycle:
		out.loop_mode = Animation.LOOP_LINEAR
	var tr := {}
	for role: String in BONES:
		if m.has(role):
			var t := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(t, NodePath("HeroRig/Skeleton3D:" + BONES[role]))
			out.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
			tr[role] = t
	var tp := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(tp, NodePath("HeroRig/Skeleton3D:hips"))
	out.track_set_interpolation_type(tp, Animation.INTERPOLATION_CUBIC)
	var pos: Array[Vector3] = []
	var last := {}
	for f in cnt:
		var tm := minf(anim.length, float(f) / float(cnt - 1) * anim.length)
		var g: Array[Transform3D] = fk.call(tm)
		var gb := {}
		for role: String in BONES:
			var par: Basis = gb.get(PARENT[role], Basis())
			if m.has(role):
				var i: int = m[role]
				var d := g[i].basis.orthonormalized() * rest[i].basis.orthonormalized().inverse()
				gb[role] = (yaw * d * (al.get(role, yaw.inverse()) as Basis)).orthonormalized()
				var q := (par.inverse() * (gb[role] as Basis)).get_rotation_quaternion()
				if last.has(role) and (last[role] as Quaternion).dot(q) < 0.0:
					q = -q
				last[role] = q
				if not cycle or f < cnt - 1:
					out.rotation_track_insert_key(tr[role], tm, q)
			else:
				gb[role] = par
		var hp: Vector3 = (at.call(g, "thigh_l") + at.call(g, "thigh_r")) * 0.5
		pos.append(yaw * hp * k)
	# таз: без ухода вперёд и вбок (в игре героя двигает сама игра)
	var drift := pos[cnt - 1] - pos[0]
	var mid := Vector3.ZERO
	for f in cnt:
		pos[f] -= Vector3(drift.x, 0, drift.z) * float(f) / float(cnt - 1) if Vector2(drift.x, drift.z).length() > 0.25 else Vector3.ZERO
		mid += pos[f] / float(cnt)
	for f in cnt:
		if cycle and f == cnt - 1:
			break
		var o := pos[f] - Vector3(mid.x, 0, mid.z)
		out.position_track_insert_key(tp, float(f) / float(cnt - 1) * anim.length, Vector3(o.x, o.y + 0.04, o.z))
	_to_floor(out, tp)
	return out

# сдвинуть таз по высоте так, чтобы нижняя точка ступней за весь клип была на земле
static func _to_floor(a: Animation, tp: int) -> void:
	var c := {"anim": a, "len": a.length, "rot": {}, "pos": tp}
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			for r: String in BONES:
				if BONES[r] == String(a.track_get_path(t).get_concatenated_subnames()):
					c["rot"][r] = t
	var lo := INF
	for i in 33:
		var g := pose(c, a.length * i / 32.0)
		lo = minf(lo, minf((g["foot_l"] as Transform3D).origin.y, (g["foot_r"] as Transform3D).origin.y))
	for i in a.track_get_key_count(tp):
		a.track_set_key_value(tp, i, (a.track_get_key_value(tp, i) as Vector3) + Vector3(0, 0.08 - lo, 0))

static func _arc(a: Vector3, b: Vector3) -> Quaternion:
	return Quaternion(Vector3.BACK, PI) if a.dot(b) < -0.9999 else Quaternion(a, b)

# ---------- клип из нескольких поз ----------
# Поза: {"t": время, "q": роль → поворот кости, "p": место таза}. Ключи всех костей стоят в одни и те же моменты,
# поэтому в Godot на дорожке видно ровно столько столбиков, сколько поз. Между позами Godot сам ведёт плавно.

static func pose_at(c: Dictionary, t: float) -> Dictionary:
	var q := {}
	for r: String in BONES:
		q[r] = rot(c, r, t)
	return {"t": t, "q": q, "p": (REST["hips"] as Vector3) + hips(c, t)}

static func from_poses(poses: Array, ln: float, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = ln
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for r: String in BONES:
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath("HeroRig/Skeleton3D:" + BONES[r]))
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
		var last := Quaternion()
		for p: Dictionary in poses:
			var q: Quaternion = (p["q"][r] as Quaternion).normalized()
			if last.dot(q) < 0.0:
				q = -q
			last = q
			a.rotation_track_insert_key(t, p["t"], q)
	var tp := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(tp, NodePath("HeroRig/Skeleton3D:hips"))
	a.track_set_interpolation_type(tp, Animation.INTERPOLATION_CUBIC)
	for i in poses.size():
		a.position_track_insert_key(tp, poses[i]["t"], poses[i]["p"])
		a.add_marker("Поза %d" % (i + 1), poses[i]["t"])   # подписи над дорожками в Godot
	return a

## моменты, где у клипа стоят ключи (общие для всех костей)
static func key_times(a: Animation) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for t in a.get_track_count():
		for k in a.track_get_key_count(t):
			var x := a.track_get_key_time(t, k)
			var had := false
			for y in out:
				had = had or absf(x - y) < 0.004
			if not had:
				out.append(x)
	out.sort()
	return out

## клип из n поз, похожий на этот. n = 0 — сколько нужно, чтобы движение осталось прежним (не больше 8)
static func fewer(a: Animation, n := 0) -> Animation:
	var c := parse(a)
	if n > 0:
		return _fewer(c, n)[0]
	var best: Array = []
	var tries := [3, 4, 5, 6, 8]
	if bool(c["loop"]):
		tries = [4, 6, 8] if float(c["walk_speed"]) > 0.6 else [2, 4, 6, 8]   # шаг — не меньше четырёх поз
	for i: int in tries:
		best = _fewer(c, i)
		if float(best[1]) < 0.035:
			break
	return best[0]

# → [анимация, среднее отличие суставов, м]
static func _fewer(c: Dictionary, n: int) -> Array:
	var ln: float = c["len"]
	var ref: Array = []
	const S := 24
	for i in S:
		ref.append(pose(c, ln * i / S))
	if bool(c["loop"]):
		# позы через равные промежутки. У шага первая — левая нога впереди, у остальных — где получается точнее
		var gait := float(c["walk_speed"]) > 0.6
		var best: Array = []
		for k in (1 if gait else 6):
			var sh: float = float(c["foot0"]) * ln if gait else ln * k / (6.0 * n)
			var ps: Array = []
			for i in n:
				var p := pose_at(c, fposmod(sh + ln * i / n, ln))
				p["t"] = ln * i / n
				ps.append(p)
			var an := from_poses(ps, ln, true)
			var e := _differ(parse(an, false), ref, sh)
			if best.is_empty() or e < float(best[1]):
				best = [an, e]
		return best
	# удар, прыжок: крайние позы на месте, остальные сдвигаются туда, где движение повторяется точнее
	n = maxi(2, n)
	var ts := PackedFloat32Array()
	for i in n:
		ts.append(ln * i / (n - 1))
	var make := func(at: PackedFloat32Array) -> Animation:
		var ps: Array = []
		for t in at:
			ps.append(pose_at(c, t))
		return from_poses(ps, ln, false)
	var an: Animation = make.call(ts)
	var err := _differ(parse(an, false), ref, 0.0)
	for step: float in [0.1, 0.05, 0.034]:
		var moved := true
		var guard := 0
		while moved and guard < 6:
			moved = false
			guard += 1
			for i in range(1, n - 1):
				for d: float in [-step, step]:
					var at := ts.duplicate()
					at[i] += d
					if at[i] < at[i - 1] + 0.05 or at[i] > at[i + 1] - 0.05:
						continue
					var x: Animation = make.call(at)
					var e := _differ(parse(x, false), ref, 0.0)
					if e < err - 0.0001:
						an = x
						err = e
						ts = at
						moved = true
	return [an, err]

static func _differ(c: Dictionary, ref: Array, shift: float) -> float:
	var sum := 0.0
	var ln: float = c["len"]
	for i in ref.size():
		var g := pose(c, fposmod(ln * i / ref.size() - shift, ln))
		for r: String in ["head", "forearm_l", "hand_l", "forearm_r", "hand_r", "shin_l", "foot_l", "shin_r", "foot_r"]:
			sum += (g[r] as Transform3D).origin.distance_to((ref[i][r] as Transform3D).origin)
	return sum / (ref.size() * 9.0)

## положить анимацию в библиотеку. Имя уже занято — добавится номер: чужие и твои клипы не затираются.
## over — записать поверх клипа с этим именем
static func store(nm: String, a: Animation, over := false) -> String:
	var lib := library()
	if lib == null:
		lib = AnimationLibrary.new()
		_lib = lib
	var free := nm
	var i := 2
	while lib.has_animation(free) and not over:
		free = "%s_%d" % [nm, i]
		i += 1
	if lib.has_animation(free):
		lib.remove_animation(free)
	lib.add_animation(free, a)
	var uid := ResourceLoader.get_resource_uid(LIB)
	if ResourceSaver.save(lib, LIB) != OK:
		return ""
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(LIB, uid)   # сцена с клипами ссылается на этот номер
	_lib_mt = FileAccess.get_modified_time(LIB)
	_info.clear()
	return free
