class_name NightLook
extends Node3D
## СТРАШНЫЙ ВИД НОЧЬЮ (config/night_turn.tres): вместо моба — мясной монстр (NightFlesh), вместо не пойманного друга — его злая тень (NightShade).
## Сама фигурка на ночь прячется, вместо неё стоит этот узел. Меряется она сама, поэтому новым мобам и существам ничего рисовать не нужно.
## Набор кусков на вид — один на всех (_kits), собирается в стороннем потоке. Кто и когда превращается — 12z_night_turn.gd.

static var _kits := {}       # вид → {parts, top, wide, scale, hover}
static var _jobs := {}       # вид → [номер задачи, {куда положить}]: кадр сборку не ждёт
static var _meat: ShaderMaterial
static var _shade: ShaderMaterial
static var _face: ShaderMaterial

var kit := {}
var _nodes: Array[Node3D] = []
var _meshes: Array[MeshInstance3D] = []
var _was: Node3D             # спрятанная фигурка
var _ph := randf() * TAU
var _t := randf() * 9.0
var _open := 0.0
var _flash := 0.0
var _said := 0.0

static func forget() -> void:
	for k: String in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()
	_kits.clear()

## готовый набор; {} — ещё нет (спросить в следующем кадре)
static func ready_kit(key: String) -> Dictionary:
	if _jobs.has(key) and WorkerThreadPool.is_task_completed(_jobs[key][0]):
		WorkerThreadPool.wait_for_task_completion(_jobs[key][0])
		_kits[key] = _jobs[key][1]["kit"]
		_jobs.erase(key)
	return _kits.get(key, {})

# не больше двух сборок сразу: потоки нужны и миру
static func _busy() -> bool:
	return _jobs.values().filter(func(j: Array) -> bool: return not WorkerThreadPool.is_task_completed(j[0])).size() >= 2

static func _start(key: String, make: Callable) -> void:
	var out := {}
	_jobs[key] = [WorkerThreadPool.add_task(func() -> void: out["kit"] = make.call()), out]

static func look(d: NightTurnDef) -> void:
	if _meat == null:
		_meat = ShaderMaterial.new()
		_meat.shader = load("res://shaders/night_flesh.gdshader")
		_shade = ShaderMaterial.new()
		_shade.shader = load("res://shaders/night_shade.gdshader")
		_face = ShaderMaterial.new()
		_face.shader = load("res://shaders/night_face.gdshader")
	_face.set_shader_parameter("eye", d.shade_eyes)
	_face.set_shader_parameter("glow", d.shade_eyes_glow)
	_meat.set_shader_parameter("eye", d.eyes)
	_meat.set_shader_parameter("eye_glow", d.eyes_glow)
	_shade.set_shader_parameter("edge", d.shade.lightened(0.35))
	_shade.set_shader_parameter("edge_k", d.shade_glow)

# треугольники сетки в метрах от держателя. Сетки персонажей помнят, из чего собраны (CharInk.keep): видеокарту не спрашиваем
static func _points(it: Array) -> PackedVector3Array:
	var m: Mesh = it[0]
	if not m.has_meta("ink_from"):
		return (it[1] as Transform3D) * m.get_faces()
	var from: Array = m.get_meta("ink_from")
	var v: PackedVector3Array = from[0]
	if from[2] == null or (from[2] as PackedInt32Array).is_empty():
		return (it[1] as Transform3D) * v
	var pts := PackedVector3Array()
	for i: int in from[2]:
		pts.append(v[i])
	return (it[1] as Transform3D) * pts

# размеры и рельеф: front — клетка (x, y) → самая передняя точка, top — клетка (x, z) → самая верхняя
static func measure(list: Array, v := 0.0) -> Dictionary:
	var box := AABB()
	var front := {}
	var top := {}
	for pts: PackedVector3Array in list:
		for i in range(0, pts.size() - 2, 3):
			var lo := pts[i].min(pts[i + 1]).min(pts[i + 2])
			var hi := pts[i].max(pts[i + 1]).max(pts[i + 2])
			if box.size == Vector3.ZERO:
				box = AABB(lo, hi - lo)
			box = box.expand(lo).expand(hi)
			if v <= 0.0:
				continue
			if hi.z - lo.z < v * 0.2:
				for y in range(floori(lo.y / v + 0.3), ceili(hi.y / v - 0.3)):
					for x in range(floori(lo.x / v + 0.3), ceili(hi.x / v - 0.3)):
						var c := Vector2i(x, y)
						front[c] = maxf(front.get(c, -INF), hi.z)
			elif hi.y - lo.y < v * 0.2:
				for z in range(floori(lo.z / v + 0.3), ceili(hi.z / v - 0.3)):
					for x in range(floori(lo.x / v + 0.3), ceili(hi.x / v - 0.3)):
						var c := Vector2i(x, z)
						top[c] = maxf(top.get(c, -INF), hi.y)
	return {"box": box, "front": front, "top": top}

# ───── С КОГО МЕРИТЬ ─────

## моб (MobModel)
static func kit_mob(key: String, m: Node3D, ed: EnemyDef, nd: NightTurnDef) -> Dictionary:
	if not ready_kit(key).is_empty() or _jobs.has(key) or _busy():
		return _kits.get(key, {})
	look(nd)
	var list: Array = []
	for ch in m.get_children():
		var mi := ch as MeshInstance3D
		if mi != null and mi.mesh != null and mi.name != "Whole":
			list.append(_points([mi.mesh, mi.transform]))
	var legs := 0
	if ed != null:
		for p: MobPartDef in ed.model_parts:
			legs += int(p != null and p.role == 3)
	var id := ed.id if ed != null else key
	var kind := NightFlesh.kind_of(id, String(m.get_meta("shape", "")), legs)
	var flesh := nd.flesh
	var mat := _meat
	_start(key, func() -> Dictionary:
		var box := measure(list)["box"] as AABB
		var k := NightFlesh.build(kind, hash(id), flesh, mat)
		# низкий и широкий меряется по ширине, высокий и тонкий — по росту
		k["scale"] = maxf(0.2, maxf(box.size.y, box.size.x * 0.8 / float(k["wide"])))
		k["low"] = box.position.y
		k["hover"] = 0.0
		return k)
	return {}

## существо (CreatureLook): меряется в покое, как бы оно сейчас ни стояло
static func kit_wild(cd: CreatureDef, lk: CreatureLook, nd: NightTurnDef) -> Dictionary:
	var key := "c|%s|%d|%.2f|%s" % [cd.id, cd.form, lk._size(), cd.own_vox]
	if not ready_kit(key).is_empty() or _jobs.has(key) or _busy():
		return _kits.get(key, {})
	look(nd)
	var list: Array = []
	var base := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * lk._size()), Vector3.ZERO)
	for p: String in lk.parts:
		var mi: MeshInstance3D = lk.parts[p]
		if mi.mesh != null:
			list.append(_points([mi.mesh, base * Transform3D(Basis.IDENTITY, mi.position)]))
	if list.is_empty() and lk.fig != null:   # своя фигурка автора
		for n: Node in lk.fig.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var x := mi.transform
			var up := mi.get_parent()
			while up != lk and up is Node3D:
				x = (up as Node3D).transform * x
				up = up.get_parent()
			if mi.mesh != null and mi.name != "Ink":
				list.append(_points([mi.mesh, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * x]))
	var mat := _shade
	var shade := nd.shade
	var own := cd.coat
	var face := _face
	_start(key, func() -> Dictionary:
		var k := NightShade.build(list, hash(cd.id), shade, own, mat, face)
		k["scale"] = 1.0
		k["low"] = 0.0
		return k)
	return {}

# ───── НАДЕТЬ И ДВИГАТЬ ─────

## встать вместо фигурки was
func wear(k: Dictionary, was: Node3D) -> void:
	kit = k
	_was = was
	was.visible = false
	position.y = float(k["low"])
	scale = Vector3.ONE * float(k["scale"])
	for p: Array in k["parts"]:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.position = p[1]
		if p[2] == "face":
			mi.name = "NightFace"   # лицо без чёрной обводки
			mi.set_instance_shader_parameter("hue", float(p[4]))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 130.0
		add_child(mi)
		_nodes.append(mi)
		_meshes.append(mi)

## снова прежняя фигурка
func off() -> void:
	if is_instance_valid(_was):
		_was.visible = true

## рост целиком, м (до увеличения из настроек)
static func tall(k: Dictionary) -> float:
	return float(k["low"]) + float(k["top"]) * float(k["scale"])

## вспышка от удара и перед замахом, 0…1
func flash(k: float) -> void:
	if absf(k - _flash) < 0.02:
		return
	_flash = k
	for mi in _meshes:
		mi.set_instance_shader_parameter("flash", k)

## v — скорость, м/с; bite — замах: пасть настежь
func step(delta: float, v: float, bite: float) -> void:
	_t += delta
	var go := clampf(v / 1.5, 0.0, 1.0)
	_ph += delta * minf(4.0 + v * 2.2, 20.0) * go
	_open = move_toward(_open, bite, delta * (8.0 if bite > _open else 3.0))
	var hover := float(kit["hover"])
	rotation.x = 0.16 * _open + 0.05 * go
	position.y = float(kit["low"]) + (hover * (1.0 + 0.35 * sin(_t * 1.9)) if hover > 0.0 else absf(sin(_ph)) * 0.03 * go * float(kit["scale"]))
	for i in _nodes.size():
		var p: Array = kit["parts"][i]
		var n := _nodes[i]
		match p[2]:
			"breath", "face":
				var b := sin(_t * 2.1) * float(p[3])
				n.scale = Vector3(1.0 + b, 1.0 - b * 0.7, 1.0 + b)
				if p[2] == "face" and (absf(_open - _said) > 0.02 or _open != _said and (_open == 0.0 or _open == 1.0)):
					_said = _open
					_meshes[i].set_instance_shader_parameter("open", _open)
			"leg":
				var ph := _ph + float(p[4])
				n.rotation = Vector3(cos(ph) * 0.55 * go, cos(ph) * 0.25 * go * float(p[3]), maxf(0.0, sin(ph)) * go * 0.4 * float(p[3]))
			"arm":
				var ph := _ph + float(p[4])
				n.rotation = Vector3(cos(ph) * 0.45 * go - 1.5 * _open, 0.0, float(p[3]) * (0.08 + 0.06 * sin(_t * 1.6 + float(p[4])) + 0.35 * _open))
			"jaw":
				n.rotation.x = float(p[3]) * _open + 0.10 * sin(_t * 5.0)
			"petal":
				var tw := 0.12 + 0.06 * sin(_t * 2.7 + float(i))
				n.quaternion = Quaternion(p[3], float(p[4]) * (tw + (1.0 - tw) * _open))
			"sway":
				var a := float(p[3])
				var w := _t * (2.2 + 2.5 * _open) + float(p[4])
				n.rotation = Vector3(sin(w) * a, sin(w * 0.7 + 1.0) * a * 0.6, cos(w * 0.9) * a)
			"wing":
				n.rotation = Vector3(0.0, float(p[3]) * 0.25, float(p[3]) * (0.15 + 0.55 * sin(_t * (9.0 + 3.0 * go))))
			"hand":
				var w := _t * 1.7 + (0.0 if float(p[3]) > 0.0 else 1.6)
				n.position = (p[1] as Vector3) + Vector3(float(p[3]) * 0.08 * _open, 0.05 * sin(w) + 0.42 * _open, 0.06 * cos(w * 0.8) + 0.10 * _open) * float(kit["top"])
				n.rotation = Vector3(-0.35 + 0.15 * sin(w) - 0.5 * _open, -0.25 * float(p[3]), 0.2 * float(p[3]))
