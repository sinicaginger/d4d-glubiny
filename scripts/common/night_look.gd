class_name NightLook
extends Node3D
## СТРАШНЫЙ ВИД НОЧЬЮ (config/night_turn.tres): зубастая пасть, горящие глаза, шипы, мясо и длинные лапы поверх любой фигурки из кубиков.
## Меряется сама фигурка, поэтому подходит и мобам (MobModel), и существам (CreatureLook), и новым тоже. Набор кусков на вид — один на всех (_kits).
## Узел стоит рядом с фигуркой (не внутри неё), лицом к +Z, и каждый кадр повторяет её движения. Кто и когда превращается — 12z_night_turn.gd.

const DARK := 1
const GUM := 2
const TOOTH := 3
const FLESH := 4
const SPIKE := 5
const LIMB := 6

static var _kits := {}       # вид → набор (build_kit)
static var _eye_mat: ShaderMaterial
static var _mat: ShaderMaterial

var kit := {}
var body: Array[Node3D] = []     # от держателя до туловища: их сдвиги перемножаются
var head: Array[Node3D] = []     # то же до головы; нет головы — туловище
var _skin: Node3D
var _face: Node3D
var _maw: Node3D
var _legs: Array[Node3D] = []
var _ph := randf() * TAU
var _t := randf() * 9.0
var _open := 0.0

static var _jobs := {}       # вид → [номер задачи, {куда положить}]: набор собирается в стороннем потоке, 10–30 мс кадр не ждёт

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

static func _start(key: String, body_: Array, head_: Array, eyes: Array, band: Vector2, legs: bool, d: NightTurnDef) -> Dictionary:
	if _jobs.has(key):
		return {}
	var out := {}
	var mat := _dull()
	var flesh := d.flesh
	var b := body_.map(_points)
	var h := head_.map(_points)
	_jobs[key] = [WorkerThreadPool.add_task(func() -> void: out["kit"] = build_kit(key, b, h, eyes, band, legs, flesh, mat)), out]
	return {}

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

# материал кусков: краски из вершин, как у мобов; светлое (зубы) и красное (мясо) чуть видно и в полной темноте
static func _dull() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = Shader.new()
		_mat.shader.code = """
shader_type spatial;
void fragment() {
	vec3 c = COLOR.rgb;
	c = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	ALBEDO = c;
	ROUGHNESS = 0.8;
	EMISSION = c * (smoothstep(0.25, 0.7, c.g) * 0.16 + smoothstep(0.1, 0.25, c.r - c.g) * 0.22);
}
"""
	return _mat

static func look(d: NightTurnDef) -> void:
	if _eye_mat == null:
		_eye_mat = ShaderMaterial.new()
		_eye_mat.shader = Shader.new()
		_eye_mat.shader.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, shadows_disabled;\nuniform vec3 col : source_color;\nuniform float k = 1.0;\nvoid fragment() { ALBEDO = mix(vec3(0.0), col * k, step(0.5, COLOR.r)); }\n"
	_eye_mat.set_shader_parameter("col", d.eyes)
	_eye_mat.set_shader_parameter("k", maxf(0.2, d.eyes_glow))

# ───── ИЗ ЧЕГО СОБРАНО ─────

## body, head — треугольники (_points) лицом к +Z, в метрах; eyes — [Vector3, радиус] нарисованных глаз (можно пусто);
## band — на какой доле роста лицо, если головы отдельно нет; legs — нужны ли свои лапы
static func build_kit(key: String, body_: Array, head_: Array, eyes: Array, band: Vector2, legs: bool, flesh: Color, mat: ShaderMaterial) -> Dictionary:
	var b := _measure(body_ + head_)
	var box: AABB = b["box"]
	var H := box.size.y
	var v := clampf(H / 22.0, 0.022, 0.12)
	b = _measure(body_ + head_, v)
	var f := b if head_.is_empty() else _measure(head_, v)
	var front: Dictionary = f["front"]
	var fb: AABB = f["box"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	# лицо: та часть передней стороны, что ближе всего к зрителю
	var y0 := fb.position.y + fb.size.y * (band.x if head_.is_empty() else 0.05)
	var y1 := fb.position.y + fb.size.y * (band.y if head_.is_empty() else 0.95)
	var zmax := -INF
	for c: Vector2i in front:
		if (float(c.y) + 0.5) * v > y0 and (float(c.y) + 0.5) * v < y1 and absf(float(c.x)) * v < fb.size.x * 0.3:
			zmax = maxf(zmax, front[c])
	var w := 0.0
	var top := y0
	var low := y1
	for c: Vector2i in front:
		var y := (float(c.y) + 0.5) * v
		if y > y0 and y < y1 and front[c] > zmax - fb.size.z * 0.42:
			w = maxf(w, absf(float(c.x) + 0.5) * v)
			top = maxf(top, y)
			low = minf(low, y)
	var tall := maxf(top - low, v * 6.0)
	var ey := low + tall * 0.7
	var ex := w * 0.45
	var er := maxf(v * 1.4, minf(w, tall) * 0.15)
	if not eyes.is_empty():
		var c0: Vector3 = eyes[0][0]
		ey = clampf(c0.y, low + tall * 0.35, top)
		ex = maxf(absf(c0.x), v)
		er = maxf(er, float(eyes[0][1]) * 1.05)
	var my := clampf(ey - er - tall * 0.2, low + v * 2.0, top - v * 3.0)   # середина пасти — под глазами
	var zat := func(x: float, y: float) -> float:
		for r in 4:
			for o: Vector2i in ([Vector2i.ZERO] if r == 0 else [Vector2i(-r if x > 0.0 else r, 0), Vector2i(0, r), Vector2i(0, -r)]):
				var q := Vector2i(floori(x / v), floori(y / v)) + o
				if front.has(q):
					return front[q]
		return -INF
	var cols: Array = [Color.BLACK, Color(0.05, 0.0, 0.015), flesh.darkened(0.35), Color(0.93, 0.87, 0.7), flesh, Color(0.13, 0.07, 0.09), Color(0.2, 0.09, 0.1)]
	var out := {"mid": Vector3(0, my, 0), "legs": [], "lift": 0.0, "h": H, "top": box.end.y, "low": box.position.y, "wide": box.size.x}
	var side := maxf(maxf(box.size.x, box.size.z), H) * 0.5 + absf(box.get_center().x) + absf(box.get_center().z)

	# ── пасть: от щеки до щеки, рваная, зубы в два ряда ──
	var g := _grid(side + v * 4.0, box.end.y + H * 0.2, v)
	var half := w * 0.86
	var gap := maxf(v * 1.6, tall * 0.13)
	var n := maxi(3, floori(half / v))
	for i in range(-n, n + 1):
		var x := float(i) * v
		var u := x / maxf(half, 0.001)
		var mid := my + u * u * tall * 0.17
		var h := gap * sqrt(maxf(0.0, 1.0 - u * u)) + v * 0.4
		var up := ceili(h / v)
		for j in range(-up - 1, up + 2):
			var y := mid + float(j) * v
			var z: float = zat.call(x, y)
			if z == -INF:
				continue
			var rim := absi(j) == up + 1 or absi(i) == n
			g.put(Vector3(x, y, z + v * 0.5), GUM if rim else DARK)
			if rim:
				g.put(Vector3(x, y, z + v * 1.5), GUM)
		if posmod(i, 2) == 0 and absi(i) < n:
			var long := 1 + int(h > v * 1.5) + int(posmod(i, 4) == 0 and h > v * 2.2)
			for s: int in [1, -1]:
				for k in long + 1:
					var y := mid + float(s * (up - k)) * v
					var z: float = zat.call(x, y)
					if z > -INF:
						g.put(Vector3(x, y, z + v * 1.5), TOOTH)
	out["maw"] = _shift(g.mesh(cols, mat, 0.12, false, false, true), Vector3(0, my, 0))

	# ── глаза: два больших на месте прежних и мелкие где попало ──
	var ge := _grid(side + v * 4.0, box.end.y + H * 0.2, v * 0.5)
	var spots: Array = [[ex, ey, er], [-ex, ey + er * 0.25, er * 0.9]]
	for k in 4:
		var a := rng.randf_range(-1.0, 1.0) * w * 0.8
		var y := rng.randf_range(ey + er * 1.5, maxf(ey + er * 1.6, top - v))
		spots.append([a, y, er * rng.randf_range(0.35, 0.55)])
	for i in spots.size():
		var s: Array = spots[i]
		var z: float = zat.call(s[0], s[1])
		if z == -INF:
			continue
		var r: float = s[2]
		var c := Vector3(s[0], s[1], z)
		ge.blob(c, Vector3(r * 1.35, r * 1.25, v * 1.0), 1)            # провал вокруг
		ge.blob(c + Vector3(0, 0, v * 0.55), Vector3(r * 0.85, r * 0.75, v * 1.0), 2, true)
		if i < 2:                                                  # щель зрачка
			ge.blob(c + Vector3(0, 0, v * 1.3), Vector3(v * 0.3, r * 0.65, v * 0.5), 1, true)
	out["eyes"] = ge.mesh([Color.BLACK, Color(0, 0, 0), Color(1, 1, 1)], _eye_mat, 0.0, false)

	# ── спина: шипы и вылезшее мясо ──
	var gs := _grid(side + H * 0.6, box.end.y + H * 0.6, v)
	var roof: Dictionary = b["top"]
	var rows := 5
	for i in rows:
		var k := float(i) / float(rows - 1)
		var z := lerpf(box.position.z + box.size.z * 0.12, box.position.z + box.size.z * 0.62, k)
		for x: float in [0.0] if i % 2 == 0 else [-0.24, 0.24]:
			var px := x * box.size.x + rng.randf_range(-1.0, 1.0) * v
			var q := Vector2i(floori(px / v), floori(z / v))
			if not roof.has(q):
				continue
			var p := Vector3(px, float(roof[q]) - v, z)
			var long := H * rng.randf_range(0.22, 0.42) * (1.0 if x == 0.0 else 0.7)
			gs.line(p, p + Vector3(x * long * 0.9, long, -long * rng.randf_range(0.35, 0.7)), v * 1.6, v * 0.75, SPIKE)
			gs.blob(p, Vector3.ONE * v * 1.9, FLESH)
	var bf: Dictionary = b["front"]
	for k in 9:
		var y := rng.randf_range(box.position.y + H * 0.1, box.end.y - H * 0.1)
		var x := rng.randf_range(-0.42, 0.42) * box.size.x
		var q := Vector2i(floori(x / v), floori(y / v))
		if absf(y - my) < gap + v * 3.0 or absf(y - ey) < er * 1.6 or not bf.has(q):
			continue
		for j in 7:
			var o := Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2))
			if bf.has(q + o):
				gs.put(Vector3((float(q.x + o.x) + 0.5) * v, (float(q.y + o.y) + 0.5) * v, float(bf[q + o]) + v * 0.4), FLESH if j % 3 > 0 else GUM)
	out["skin"] = gs.mesh(cols, mat, 0.12, false, false, true)

	# ── лапы: у кого своих длинных нет, тех поднимают над землёй; остальным вырастают из спины ──
	var lift := H * 0.55 if legs else 0.0
	out["lift"] = lift
	var floor_y := box.position.y - lift
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var fz := 1.0 if i < 2 else -1.0
		var hip: Vector3
		var knee: Vector3
		var foot: Vector3
		if legs:
			hip = Vector3(sx * box.size.x * 0.3, box.position.y + H * 0.22, box.get_center().z + fz * box.size.z * 0.25)
			knee = hip + Vector3(sx * (box.size.x * 0.3 + H * 0.22), H * 0.32, fz * H * 0.2)
			foot = Vector3(hip.x + sx * (box.size.x * 0.3 + H * 0.5), floor_y, hip.z + fz * H * 0.42)
		else:
			hip = Vector3(sx * box.size.x * 0.12, box.position.y + H * (0.72 if i < 2 else 0.55), box.position.z + box.size.z * 0.3)
			knee = hip + Vector3(sx * H * 0.42, H * (0.42 if i < 2 else 0.2), -H * 0.16)
			foot = knee + Vector3(sx * H * 0.18, -H * 0.42, H * 0.42)
		var gl := VoxGrid.new()
		var far := maxf(maxf((knee - hip).length(), (foot - hip).length()), H * 0.4) + v * 4.0
		gl.setup(far, far, far, v)
		gl.line(Vector3.ZERO, knee - hip, v * 1.2, v * 0.95, LIMB)
		gl.line(knee - hip, foot - hip, v * 1.0, v * 0.8, LIMB)
		gl.blob(knee - hip, Vector3.ONE * v * 1.5, FLESH, true)
		out["legs"].append([gl.mesh(cols, mat, 0.12, false, false, true), hip, sx, fz])
	return out

static func _grid(half: float, height: float, v: float) -> VoxGrid:
	var g := VoxGrid.new()
	g.setup(half, height, v * 4.0, v, 0.01)
	return g

# сдвинуть сетку так, чтобы точка at стала нулём: пасть раскрывается от своей середины
static func _shift(m: ArrayMesh, at: Vector3) -> Array:
	return [m, at]

# размеры и рельеф: front — клетка (x, y) → самая передняя точка, top — клетка (x, z) → самая верхняя
static func _measure(list: Array, v := 0.0) -> Dictionary:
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
	if not ready_kit(key).is_empty():
		return _kits[key]
	var bodies: Array = []
	var heads: Array = []
	for ch in m.get_children():
		var mi := ch as MeshInstance3D
		if mi == null or mi.mesh == null or mi.name == "Whole":
			continue
		if String(mi.name).begins_with("Head"):
			heads.append([mi.mesh, mi.transform])
		elif String(mi.name) == "Body":
			bodies.append([mi.mesh, mi.transform])
	if bodies.is_empty():
		for ch in m.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
				bodies.append([(ch as MeshInstance3D).mesh, (ch as MeshInstance3D).transform])
	var shape := String(m.get_meta("shape", ""))
	var eyes: Array = []
	var own_legs := false
	if ed != null and shape == "custom":
		var H := ed.model_height if ed.model_height > 0.0 else 1.0
		var hi := 0.0
		for p: MobPartDef in ed.model_parts:
			if p != null and p.color == 3 and absf(p.pos.x) > 0.01:
				eyes.append([p.pos * H, maxf(p.size.x, p.size.y) * H * 0.5])
			if p != null and p.role == 3:
				hi = maxf(hi, p.pos.y)
		own_legs = hi > 0.3
	var band: Vector2 = {"biped": Vector2(0.7, 1.0), "beast": Vector2(0.5, 1.0), "flyer": Vector2(0.5, 0.95), "ghost": Vector2(0.55, 1.0), "bug": Vector2(0.15, 0.75), "shroom": Vector2(0.2, 0.6)}.get(shape, Vector2(0.08, 0.95))
	var legs := shape in ["blob", "shroom"] or shape == "custom" and not own_legs
	return _start(key, bodies, heads, eyes, band, legs, nd)

## существо (CreatureLook): меряется в покое, как бы оно сейчас ни стояло
static func kit_wild(cd: CreatureDef, lk: CreatureLook, nd: NightTurnDef) -> Dictionary:
	var key := "c|%s|%d|%.2f|%s" % [cd.id, cd.form, lk._size(), cd.own_vox]
	if not ready_kit(key).is_empty():
		return _kits[key]
	var bodies: Array = []
	var heads: Array = []
	var base := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * lk._size()), Vector3.ZERO)
	for p: String in lk.parts:
		var mi: MeshInstance3D = lk.parts[p]
		if mi.mesh != null and (p == "body" or p == "head"):
			(heads if p == "head" else bodies).append([mi.mesh, base * Transform3D(Basis.IDENTITY, mi.position)])
	if bodies.is_empty() and heads.is_empty():
		for p: String in lk.parts:
			var mi: MeshInstance3D = lk.parts[p]
			if mi.mesh != null:
				bodies.append([mi.mesh, base * Transform3D(Basis.IDENTITY, mi.position)])
	var eyes: Array = []
	if cd.own_vox == "" and lk.fig == null:
		var src := CreatureLook.simple(cd.form)
		var s := float(src["s"])
		var sum := Vector3.ZERO
		var n := 0
		var lo := Vector2.INF
		var hi := -Vector2.INF
		for p: String in src["pieces"]:
			for q: Vector3i in src["pieces"][p]:
				if int(src["pieces"][p][q]) == CreatureLook.EYE and q.x < 0:   # модель смотрит по −Z: её левый глаз — наш правый
					var at := base * (Vector3(q) * s + Vector3.ONE * s * 0.5)
					sum += at
					n += 1
					lo = lo.min(Vector2(at.x, at.y))
					hi = hi.max(Vector2(at.x, at.y))
		if n > 0:
			eyes = [[sum / float(n), maxf(hi.x - lo.x, hi.y - lo.y) * 0.5]]
	return _start(key, bodies, heads, eyes, Vector2(0.1, 0.95), cd.hover <= 0.0, nd)

# ───── НАДЕТЬ И ДВИГАТЬ ─────

func wear(k: Dictionary, body_: Array[Node3D], head_: Array[Node3D]) -> void:
	kit = k
	body = body_
	head = head_ if not head_.is_empty() else body_
	_skin = Node3D.new()
	_face = Node3D.new()
	add_child(_skin)
	add_child(_face)
	_put(_skin, kit["skin"], Vector3.ZERO)
	_maw = Node3D.new()
	_maw.position = kit["maw"][1]
	_face.add_child(_maw)
	_put(_maw, kit["maw"][0], -(kit["maw"][1] as Vector3))
	var e := _put(_face, kit["eyes"], Vector3.ZERO)
	if e != null:
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.layers = 1
	for l: Array in kit["legs"]:
		var n := _put(self, l[0], l[1])
		if n != null:
			_legs.append(n)
	for q: Node3D in body:
		_rest_b = _rest_b * q.transform
	for q: Node3D in head:
		_rest_h = _rest_h * q.transform
	_rest_b = _rest_b.affine_inverse()
	_rest_h = _rest_h.affine_inverse()

var _rest_b := Transform3D.IDENTITY
var _rest_h := Transform3D.IDENTITY

static func _put(to: Node3D, m: Mesh, at: Vector3) -> MeshInstance3D:
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = at
	to.add_child(mi)
	return mi

## v — скорость, м/с; bite — замах: пасть настежь
func step(delta: float, v: float, bite: float) -> void:
	_t += delta
	_ph += delta * minf(4.0 + v * 2.4, 22.0) * clampf(v, 0.0, 1.0)
	_open = move_toward(_open, bite, delta * (9.0 if bite > _open else 3.0))
	var b := Transform3D.IDENTITY
	for q: Node3D in body:
		b = b * q.transform
	b = b * _rest_b
	var h := Transform3D.IDENTITY
	for q: Node3D in head:
		h = h * q.transform
	h = h * _rest_h
	# голова подёргивается
	var tw := sin(_t * 31.0) * 0.05 * smoothstep(0.86, 1.0, sin(_t * 1.7))
	_skin.transform = b
	_face.transform = h
	_maw.scale = Vector3(1.0 + 0.04 * _open, 0.62 + 0.08 * sin(_t * 2.3) + 1.1 * _open + tw, 1.0)
	var go := clampf(v / 2.0, 0.0, 1.0)
	for i in _legs.size():
		var l: Array = kit["legs"][i]
		var p := _ph + (0.0 if (i == 0 or i == 3) else PI)
		var up := maxf(0.0, sin(p)) * go
		_legs[i].position = (l[1] as Vector3) + Vector3(0, b.origin.y, 0)
		if float(kit["lift"]) > 0.0:
			_legs[i].rotation = Vector3(0, cos(p) * 0.4 * go * float(l[2]), up * 0.45 * float(l[2]) + sin(_t * 1.3 + float(i)) * 0.02)
		else:
			_legs[i].rotation = Vector3(-0.9 * _open, sin(_t * 1.9 + float(i) * 1.7) * 0.18, sin(_t * 1.4 + float(i)) * 0.12 * float(l[2]))
