@tool
class_name BirdLook
extends Node3D
## ВИД ЕЗДОВОЙ ПТИЦЫ И ЕЁ ДВИЖЕНИЯ. Птица — несколько кусков из кубиков (туловище, голова, лапы, крылья, хвост, седло),
## каждый качается вокруг своего сустава. Куски берутся из файла MagicaVoxel (RideBirdDef.own_vox) или собираются здесь.
## (0,0,0) — земля под птицей, смотрит по −Z. Сетки общие на всех птиц вида.
## ОБЫЧНЫЙ ВИД — вылепленный и расписанный (tools/beasts/figures/topotun.py → models/anime/beasts/topotun.glb): светлые перья, синие крылья,
## хохол и хвост. Раскрытые крылья (open) видны в прыжке и когда птица потягивается. Галочка friends в config/anime.tres выключена или задан own_vox — кубики.
## Топотун: высокий, на длинных ногах, грудь вперёд, шея дугой, хохолок и два длинных пера-уха назад, хвост веером.
## Походка — от пройденного пути: ступня ставится на землю и стоит, пока туловище проходит над ней. Чем быстрее, тем длиннее шаг, а не чаще.

const PIECES := ["body", "neck", "head", "crest", "leg_l", "leg_r", "shin_l", "shin_r", "foot_l", "foot_r", "wing_l", "wing_r", "tail", "saddle"]
const PAIRS := ["leg", "shin", "foot", "wing"]
const VOXEL := 0.05
# краски-метки: кубик такого цвета в своей модели красится в цвет вида (перья, полосы, живот, уши, клюв, лапы). Остальные цвета — как нарисованы
const KEYS := [Color8(92, 128, 84), Color8(51, 77, 56), Color8(224, 214, 184), Color8(204, 97, 51), Color8(77, 69, 77), Color8(115, 92, 82)]
const KEY_FIELDS := ["feather", "stripe", "belly", "accent", "beak", "legs"]
const ID := "topotun"
const SEAT := [1.84, 0.46]   # спина вылепленной птицы: высота и половина ширины, м
const EYE := 7
const SHINE := 8
const SADDLE := 9
const STRAP := 10

static var _kits := {}     # вид и цвета → {кусок: [сетка, сустав]}
static var _seats := {}    # вид и цвета → [высота спины, половина ширины], м
static var _mat: StandardMaterial3D
static var _toon: ShaderMaterial      # гладкий вид (config/anime.tres → friends)
static var _warned := {}
static var _mats := {}     # вид и цвета → [перья, закрытые глаза]

static var kit_seat := {}  # вид → то же

var def: RideBirdDef
var parts := {}            # кусок → MeshInstance3D
var look_yaw := 0.0        # куда повернуть голову, рад от туловища
var graze := 0.0           # 1 — щиплет траву
var slope := 0.0           # подъём земли впереди, м на метр: ступни встают на склон
var frame: Node3D          # туловище со всем, что на нём: качается над ногами
var _joint_at := {}        # кусок → сустав, м
var _ph := 0.0             # шаги: 1 — полный цикл, левая и правая
var _head := 0.0
var _low := 0.0
var _go := 0.0
var _air := 0.0
var _run := 0.0
var _slope := 0.0
var _bank := 0.0
var _yaw := INF
var _t := 0.0
var still := false         # под седоком: не потягивается. Ставят каждый кадр
var _open := 0.0           # раскрыты ли крылья
var _shut: ShaderMaterial  # закрытые глаза

static func forget() -> void:
	_kits.clear()
	_mats.clear()
	_warned.clear()

func build(d: RideBirdDef, phase := 0.0) -> void:
	add_to_group(CharInk.BIRDS)
	def = d
	_t = phase
	for c: Node in get_children():
		c.free()
	parts = {}
	_joint_at = {}
	_yaw = INF
	frame = Node3D.new()
	frame.name = "Frame"
	add_child(frame)
	var kit := kit_of(d)
	var mats: Array = mats_of(d) if drawn(d) else []
	_shut = mats[1] if not mats.is_empty() else null
	for p: String in kit:
		var mi := MeshInstance3D.new()
		mi.name = p
		mi.mesh = kit[p][0]
		mi.position = (kit[p][1] as Vector3) * d.size
		mi.scale = Vector3.ONE * d.size
		mi.visibility_range_end = 220.0
		if not mats.is_empty():
			mi.set_surface_override_material(0, mats[0])
		(self if p.get_slice("_", 0) in ["leg", "shin", "foot"] else frame).add_child(mi)
		parts[p] = mi
		_joint_at[p] = mi.position
	saddle(false)
	step(0.0, 0.0)

## высота спины, м
func seat() -> float:
	return float((kit_seat.get(def, [1.3, 0.4]) as Array)[0]) * def.size

## точки, за которые держится седок, в мире: таз, ступни и кисти (слева, справа) — как у мотоцикла
func rider() -> Dictionary:
	var q: Array = kit_seat.get(def, [1.3, 0.4])
	var y := float(q[0]) * def.size + 0.06
	var x := float(q[1]) * def.size + 0.06
	var g := global_transform * frame.transform   # таз, стремена и руки ходят вместе с седлом
	var z := (_joint_at.get("neck", Vector3(0, 0, -0.45)) as Vector3).z
	if drawn(def):   # ступни — в стременах
		x = 0.6 * def.size
		y += 0.06
	return {"hips": g * Vector3(0, y + 0.1 - (0.06 if drawn(def) else 0.0), 0.05),
		"feet": [g * Vector3(-x, y - 0.55, -0.12), g * Vector3(x, y - 0.55, -0.12)],
		"hands": [g * Vector3(-0.17, y + 0.2, minf(-0.35, z + 0.02)), g * Vector3(0.17, y + 0.2, minf(-0.35, z + 0.02))],
		"lean": 0.1 + 0.14 * _run - frame.rotation.x * 0.6}

func saddle(on: bool) -> void:
	if parts.has("saddle"):
		(parts["saddle"] as Node3D).visible = on

## v — скорость, м/с; air — в воздухе
func step(delta: float, v: float, air := false) -> void:
	var k := def.size
	_t += delta
	_go = lerpf(_go, clampf(v / 0.8, 0.0, 1.0), 1.0 - exp(-delta * 9.0))
	_run = lerpf(_run, smoothstep(2.2, 5.5, v), 1.0 - exp(-delta * 6.0))
	_air = move_toward(_air, 1.0 if air else 0.0, delta * 5.0)
	_head = lerp_angle(_head, clampf(look_yaw, -1.4, 1.4), 1.0 - exp(-delta * 4.0))
	_low = move_toward(_low, graze, delta * 1.3)
	_slope = lerpf(_slope, clampf(slope, -0.8, 0.8), 1.0 - exp(-delta * 8.0))
	if delta > 0.0:   # в повороте кренится внутрь
		var turn := angle_difference(_yaw, rotation.y) / delta if _yaw != INF else 0.0
		_yaw = rotation.y
		_bank = lerpf(_bank, clampf(turn * v * 0.012, -0.17, 0.17), 1.0 - exp(-delta * 5.0))
	# длина шага растёт со скоростью; пока ступня на земле, туловище проходит не дальше, чем достаёт нога
	var stride := (1.5 + 0.34 * minf(v, 14.0)) * k
	_ph = fposmod(_ph + delta * v / stride * (1.0 - _air), 1.0)
	var reach := minf(stride * 0.62, 1.15 * k)
	var duty := reach / stride
	var on := _go * (1.0 - _air)
	var beat := (_ph - duty * 0.5) * TAU * 2.0   # 0 — опорная нога ровно под туловищем
	frame.position = Vector3(0, (-cos(beat) * lerpf(-0.018, 0.05, _run) * on - 0.05 * _run * on + sin(_t * 1.6) * 0.006 * (1.0 - _go)) * k, 0)
	frame.rotation = Vector3(atan(_slope) * 0.45 - 0.05 * _run * on + sin(beat) * 0.018 * _run * on + 0.12 * _air - 0.42 * _low, 0,
		_bank + sin(_ph * TAU) * 0.03 * on * (1.0 - _run * 0.6))
	var hip := Vector3(0, (_joint_at.get("leg_l", Vector3.ZERO) as Vector3).y, 0)   # клонится вокруг бёдер, а не вокруг земли
	frame.position += hip - hip.rotated(Vector3.RIGHT, frame.rotation.x)
	_leg("l", _ph, duty, reach, on)
	_leg("r", fposmod(_ph + 0.5, 1.0), duty, reach, on)
	var flap := sin(_t * 13.0) * 0.6 * _air
	_turn("wing_l", Vector3(0, 0, -(0.03 + _air * 0.8 + flap + 0.05 * _run * on * (1.0 - cos(beat)))))
	_turn("wing_r", Vector3(0, 0, 0.03 + _air * 0.8 + flap + 0.05 * _run * on * (1.0 - cos(beat))))
	_wings(delta, flap)
	_turn("tail", Vector3(sin(_t * 1.3) * 0.04 + sin(beat - 1.2) * 0.05 * on - 0.12 * _run, sin(_t * 0.9) * 0.1 * (1.0 - _go) - _bank * 0.8, 0))
	var fwd := -0.2 * _run * on - 0.25 * _air
	var sway := sin(beat - 0.6) * 0.03 * on + sin(_t * 1.1) * 0.02 * (1.0 - _go)
	var peck := _low * (0.06 * sin(_t * 6.0) * _low)
	if parts.has("neck"):
		# шея качается, а голова плывёт ровно: так птицы держат взгляд
		_turn("neck", Vector3(fwd + sway - _low * 1.95 + peck, _head * 0.35 * (1.0 - _low), 0))
		var n: Node3D = parts["neck"]
		var h: Node3D = parts.get("head")
		if h != null:
			h.position = n.transform * (((_joint_at["head"] as Vector3) - (_joint_at["neck"] as Vector3)) / k)
			h.rotation = Vector3(-(fwd + sway) * 0.9 - frame.rotation.x * 0.8 * (1.0 - _low) - _low * 0.35 + peck, _head * (1.0 - _low), -frame.rotation.z * 0.8)
	else:
		_turn("head", Vector3(-_low * 0.95 + peck + sway * 2.0, _head * (1.0 - _low), 0))
	if parts.has("crest") and parts.has("head"):
		var h: Node3D = parts["head"]
		var c: Node3D = parts["crest"]
		c.position = h.transform * (((_joint_at["crest"] as Vector3) - (_joint_at["head"] as Vector3)) / k)
		c.basis = h.basis.orthonormalized() * Basis.from_euler(Vector3(0.06 * _run + sin(beat - 1.8) * 0.06 * on + sin(_t * 1.9) * 0.03 + 0.08 * _air, 0, 0)).scaled(Vector3.ONE * k)

# крылья вылепленной птицы: сложенные или раскрытые. Раскрывает в прыжке и изредка, когда стоит без седока
func _wings(delta: float, flap: float) -> void:
	if not parts.has("open_l"):
		return
	var q := fposmod(_t, 19.0)
	var rest := smoothstep(0.0, 0.5, q) * smoothstep(3.2, 2.6, q) if not still and _go < 0.1 and _low < 0.1 else 0.0
	still = false
	_open = move_toward(_open, maxf(rest, 1.0 if _air > 0.02 else 0.0), delta * 4.5)
	var on := _open > 0.15
	var k := smoothstep(0.0, 1.0, _open)
	var up := lerpf(-1.15, 0.22 + (flap * 0.75 if _air > 0.02 else sin(_t * 7.0) * 0.16), k)
	for s: String in ["l", "r"]:
		var w: Node3D = parts["open_" + s]
		w.visible = on
		(parts["wing_" + s] as Node3D).visible = not on
		if on:
			var side := -1.0 if s == "l" else 1.0
			w.basis = Basis.from_euler(Vector3(0, side * 0.7 * (1.0 - k), side * up)).scaled_local(Vector3(lerpf(0.45, 1.0, k), 1, 1) * def.size)
	if _shut != null:   # моргает
		(parts["head"] as MeshInstance3D).set_surface_override_material(0, _shut if fposmod(_t, 4.3) < 0.13 else mats_of(def)[0])

# нога из трёх кусков: бедро, голень и лапа. ph — где она в шаге: сначала стоит на земле (duty), потом переносится вперёд
func _leg(side: String, ph: float, duty: float, reach: float, on: float) -> void:
	var hip: Node3D = parts.get("leg_" + side)
	if hip == null:
		return
	var k := def.size
	var at: Vector3 = _joint_at["leg_" + side]
	hip.position = frame.transform * at
	var z := 0.0
	var up := 0.0
	var toe := 0.0
	if ph < duty:
		z = lerpf(-0.5, 0.5, ph / duty) * reach
		toe = -0.5 * smoothstep(0.75, 1.0, ph / duty) * _run
	else:
		var q := (ph - duty) / (1.0 - duty)
		var m := reach * minf(1.1, (1.0 - duty) / duty)   # отрывается и встаёт с той же скоростью, с какой уходит земля
		var q2 := q * q
		var q3 := q2 * q
		z = (2.0 * q3 - 3.0 * q2 + 1.0) * reach * 0.5 + (q3 - 2.0 * q2 + q) * m - (3.0 * q2 - 2.0 * q3) * reach * 0.5 + (q3 - q2) * m
		up = pow(sin(PI * pow(q, 0.8)), 1.3) * lerpf(0.16, 0.5, _run) * k
		toe = -1.1 * sin(PI * pow(q, 0.75)) * lerpf(0.6, 1.0, _run) - 0.5 * (1.0 - smoothstep(0.0, 0.25, q)) * _run
	z *= on
	up *= on
	toe = toe * on - 0.9 * _air
	if not parts.has("shin_" + side):   # своя модель с цельной лапой: качается от бедра
		hip.rotation = Vector3(-atan2(z, at.y * 0.95) - 0.5 * _air, 0, 0)
		return
	var shin: Node3D = parts["shin_" + side]
	var hock: Vector3 = _joint_at["shin_" + side]
	var foot: Vector3 = _joint_at.get("foot_" + side, Vector3(hock.x, 0.1 * k, at.z))
	var t := Vector2(foot.y + up - _slope * (foot.z + z), foot.z + z)   # (вверх, назад)
	t = t.lerp(Vector2(hip.position.y - (at.y - foot.y) * 0.62, foot.z + (0.45 if side == "l" else 0.3) * k), _air)
	var h := Vector2(hip.position.y, hip.position.z)
	var r1 := Vector2(hock.y - at.y, hock.z - at.z)
	var r2 := Vector2(foot.y - hock.y, foot.z - hock.z)
	var d := (t - h).limit_length((r1.length() + r2.length()) * 0.995)
	var l := maxf(d.length(), absf(r1.length() - r2.length()) + 0.02)
	var u := d.normalized()
	var a := (r1.length_squared() - r2.length_squared() + l * l) / (2.0 * l)
	var bend := Vector2(-u.y, u.x)   # колено птицы смотрит назад
	if bend.y < 0.0:
		bend = -bend
	var kn := h + u * a + bend * sqrt(maxf(0.0, r1.length_squared() - a * a))
	hip.rotation = Vector3((kn - h).angle() - r1.angle(), 0, 0)
	shin.position = Vector3(hip.position.x, kn.x, kn.y)
	shin.rotation = Vector3((h + d - kn).angle() - r2.angle(), 0, 0)
	if parts.has("foot_" + side):
		var f: Node3D = parts["foot_" + side]
		f.position = Vector3(hip.position.x, h.x + d.x, h.y + d.y)
		f.rotation = Vector3(toe + atan(_slope) * (1.0 - _air), 0, 0)

func _turn(p: String, r: Vector3) -> void:
	if parts.has(p):
		(parts[p] as Node3D).rotation = r

# ───── СБОРКА ─────

## вылепленная ли это птица
static func drawn(d: RideBirdDef) -> bool:
	return d.own_vox == "" and AnimeBody.conf().friends and AnimeMob.record == null and AnimeBeast.has(ID)

## [перья, с закрытыми глазами]
static func mats_of(d: RideBirdDef) -> Array:
	var key := [d.feather.to_rgba32(), d.wing.to_rgba32()]
	if not _mats.has(key):
		var l := []
		for tex: String in ["_c", "_shut"]:
			var m := AnimeBeast.material(ID, d.feather, false, tex)
			m.set_shader_parameter("body", Vector2(1.6, 2.6) * d.size)
			m.set_shader_parameter("dye2", BirdFieldLook.dye(d.wing))
			m.set_shader_parameter("two", 1.0)
			l.append(m)
		_mats[key] = l
	return _mats[key]

static func kit_of(d: RideBirdDef) -> Dictionary:
	if drawn(d):
		kit_seat[d] = SEAT
		return AnimeBeast._kit(ID)
	var own := d.own_vox != "" and FileAccess.file_exists(d.own_vox)
	if d.own_vox != "" and not own:
		_warn(d.own_vox, "нет такого файла, взята простая птица")
	var key := [d.own_vox if own else "", FileAccess.get_modified_time(d.own_vox) if own else 0, d.own_voxel]
	for f: String in KEY_FIELDS:
		key.append((d.get(f) as Color).to_rgba32())
	var h := hash(key)
	if _kits.has(h):
		kit_seat[d] = _seats[h]
		return _kits[h]
	var src := from_vox(d.own_vox, voxel_of(d)) if own else {}
	if src.is_empty():
		src = simple()
	var pal: Array = (src["palette"] as Array).duplicate()
	for k in KEYS.size():
		for i in pal.size():
			if (pal[i] as Color).to_rgba32() == (KEYS[k] as Color).to_rgba32():
				pal[i] = d.get(KEY_FIELDS[k])
	var kit := {}
	for p: String in src["pieces"]:
		var at: Vector3i = src["joints"][p]
		var m := _mesh(src["pieces"][p], at, pal, src["s"])
		if m != null:
			kit[p] = [m, Vector3(at) * float(src["s"])]
	_kits[h] = kit
	# где спина: верх туловища над лапами
	var top := 0
	var wide := 0
	for c: Vector3i in src["pieces"].get("body", {}):
		if absi(c.x) <= 1 and absi(c.z) <= 2:
			top = maxi(top, c.y + 1)
		if absi(c.z) <= 2:
			wide = maxi(wide, c.x + 1)
	_seats[h] = [float(top) * float(src["s"]), float(wide) * float(src["s"])]
	kit_seat[d] = _seats[h]
	return kit

static func voxel_of(d: RideBirdDef) -> float:
	var mm := d.own_vox.get_file().get_basename().get_slice("@", 1) if "@" in d.own_vox.get_file() else ""
	return clampf(float(mm) * 0.001, 0.01, 0.2) if mm.is_valid_float() and float(mm) > 0.0 else d.own_voxel

static func _warn(path: String, what: String) -> void:
	if not _warned.has(path + what):
		_warned[path + what] = true
		push_warning("Птица %s: %s" % [path, what])

static func _mesh(cells: Dictionary, at: Vector3i, pal: Array, s: float) -> ArrayMesh:
	if cells.is_empty():
		return null
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.9
	var lo := Vector3i.MAX
	var hi := Vector3i.MIN
	for c: Vector3i in cells:
		lo = lo.min(c)
		hi = hi.max(c)
	var w := maxi(hi.x - lo.x, hi.z - lo.z) + 1
	var ht := hi.y - lo.y + 1
	var g := PackedByteArray()
	g.resize(w * w * ht)
	var fl := PackedInt32Array()
	var cc := {}
	for c: Vector3i in cells:
		var r := c - lo
		var i := (r.y * w + r.z) * w + r.x
		g[i] = int(cells[c]) + 1
		fl.append(i)
		cc[i] = pal[int(cells[c])]
	if AnimeMob.record != null or AnimeBody.conf().friends:
		if _toon == null:
			_toon = AnimeMob.material()
		var soft := AnimeMob.mesh(g, w, ht, s, Vector3(lo - at) * s, [Color.BLACK] + pal, _toon)
		if soft != null:
			return soft
	return VoxGrid.greedy(g, fl, w, ht, s, Vector3(lo - at) * s, cc, false, _mat, 0.08, 0.05, 0.35, 0.0, true)

# ───── СВОЯ МОДЕЛЬ ─────

# MagicaVoxel (лицом к тебе, вверх — z) → игра (лицом по −Z, вверх — y)
static func to_game(c: Vector3i) -> Vector3i:
	return Vector3i(-c.x - 1, c.z, c.y)

static func to_mv(c: Vector3i) -> Vector3i:
	return Vector3i(-c.x - 1, c.z, c.y)

static func _piece(raw: String) -> String:
	var s := HeroParts.norm(raw)
	for p: String in PIECES:
		if s == p or s.begins_with(p + "_"):
			return p
	for p: String in PAIRS:
		if s.begins_with(p):
			return p
	return ""

## {"pieces": {кусок: {клетка: номер цвета}}, "joints": {кусок: клетка}, "palette", "s"} или {} — файл не подошёл
static func from_vox(path: String, s: float) -> Dictionary:
	var v := VoxFile.read(path)
	if v.has("error"):
		_warn(path, v["error"])
		return {}
	var pieces := {}
	var joints := {}
	for o: Dictionary in v["objects"]:
		var cells: Dictionary = o["cells"]
		var nm := HeroParts.norm(String(o["name"]))
		if cells.is_empty():
			continue
		if nm.begins_with("_joint_"):
			joints[nm.trim_prefix("_joint_")] = to_game(cells.keys()[0])
			continue
		if nm.begins_with("_") or bool(o["hidden"]):
			continue
		var out := {}
		var mid := 0.0
		for c: Vector3i in cells:
			var q := to_game(c)
			out[q] = int(cells[c])
			mid += float(q.x) + 0.5
		var p := _piece(nm)
		if p == "" and String(o["group"]) != "":
			p = _piece(String(o["group"]))
		if p == "":
			p = "body"   # без имени — часть туловища: птица просто не шевелит этим куском
		elif p in PAIRS:
			p += "_l" if mid < 0.0 else "_r"
		if not pieces.has(p):
			pieces[p] = {}
		(pieces[p] as Dictionary).merge(out, true)
	if pieces.is_empty():
		_warn(path, "нет ни одного видимого объекта")
		return {}
	# нарисована одна лапа или одно крыло — вторую сделает зеркало
	for p: String in PAIRS:
		for q: Array in [["_l", "_r"], ["_r", "_l"]]:
			if pieces.has(p + q[0]) and not pieces.has(p + q[1]):
				var m := {}
				for c: Vector3i in pieces[p + q[0]]:
					m[Vector3i(-c.x - 1, c.y, c.z)] = pieces[p + q[0]][c]
				pieces[p + q[1]] = m
				if joints.has(p + q[0]):
					var j: Vector3i = joints[p + q[0]]
					joints[p + q[1]] = Vector3i(-j.x, j.y, j.z)
	# низ — на землю, как бы высоко её ни нарисовали
	var low := 1 << 20
	for p: String in pieces:
		for c: Vector3i in pieces[p]:
			low = mini(low, c.y)
	for p: String in pieces:
		var m := {}
		for c: Vector3i in pieces[p]:
			m[c - Vector3i(0, low, 0)] = pieces[p][c]
		pieces[p] = m
		joints[p] = (joints[p] as Vector3i) - Vector3i(0, low, 0) if joints.has(p) else _joint(p, m)
	return {"pieces": pieces, "joints": joints, "palette": v["palette"], "s": s}

# сустав куска, если в файле его нет: лапа — сверху, голова — снизу сзади, крыло — сверху у туловища, хвост — спереди
static func _joint(p: String, cells: Dictionary) -> Vector3i:
	var lo := Vector3i.MAX
	var hi := Vector3i.MIN
	for c: Vector3i in cells:
		lo = lo.min(c)
		hi = hi.max(c)
	var mid := (lo + hi + Vector3i.ONE) / 2
	match p:
		"head", "neck": return Vector3i(0, lo.y, hi.z)
		"crest": return Vector3i(0, lo.y, lo.z)
		"leg_l", "leg_r", "shin_l", "shin_r", "foot_l", "foot_r": return Vector3i(mid.x, hi.y, mid.z)
		"wing_l": return Vector3i(hi.x, hi.y, mid.z)
		"wing_r": return Vector3i(lo.x, hi.y, mid.z)
		"tail": return Vector3i(0, mid.y, lo.z)
	return Vector3i.ZERO

# ───── ПРОСТАЯ ПТИЦА ─────

static func simple() -> Dictionary:
	var pal: Array = [Color.BLACK]
	pal.append_array(KEYS)
	pal.append_array([Color8(26, 22, 30), Color8(245, 245, 240), Color8(118, 66, 48), Color8(70, 44, 36)])
	var b := {}
	_ball(b, Vector3(0, 28, 1), Vector3(8.5, 8, 13), 1)                # туловище
	_ball(b, Vector3(0, 29.5, -8.5), Vector3(8, 9, 8), 1)              # грудь вперёд и вверх
	_ball(b, Vector3(0, 30, 11), Vector3(6, 5.6, 6.5), 1)
	for c: Vector3i in b.keys():
		var top := c.y - 29.0 - maxf(0.0, -c.z - 4.0) * 0.55
		if top < -3.5 + 0.6 * sin(float(c.x) * 1.7 + float(c.z)):
			b[c] = 3                                                     # светлый живот и грудь
		elif c.y >= 30 and posmod(c.z + absi(c.x) / 2, 5) < 2 and c.z > -7:
			b[c] = 2                                                     # полосы уголком
	var nk := {}
	for i in 25:                                                        # шея дугой: от груди вперёд и вверх
		var q := float(i) / 24.0
		var c := Vector3(0, lerpf(31.0, 52.0, q), -10.0 - 5.0 * sin(q * PI * 0.62) - 1.5 * q)
		_ball(nk, c, Vector3(lerpf(7.0, 3.7, pow(q, 0.6)), 2.6, lerpf(7.0, 3.9, pow(q, 0.6))), 1)
	for c: Vector3i in nk.keys():
		var mid := -10.0 - 5.0 * sin(clampf((c.y - 31.0) / 21.0, 0.0, 1.0) * PI * 0.62)
		if float(c.z) < mid - 2.0 - maxf(0.0, float(c.y) - 41.0) * 0.5:
			nk[c] = 3
		elif float(c.z) > mid + 1.5 and posmod(c.y, 4) < 2:
			nk[c] = 2
	var hd := {}
	_ball(hd, Vector3(0, 55, -16.5), Vector3(5, 4.6, 6), 1)             # голова
	_ball(hd, Vector3(0, 53, -18), Vector3(4.8, 2.8, 4.8), 3)           # щёки
	_brick(hd, Vector3i(-3, 53, -27), Vector3i(3, 56, -20), 5)          # клюв: широкий у основания, концом вниз
	_brick(hd, Vector3i(-4, 52, -24), Vector3i(4, 54, -20), 5)
	_brick(hd, Vector3i(-2, 52, -29), Vector3i(2, 55, -26), 5)
	for sx: int in [-1, 1]:
		var x := 4 if sx > 0 else -5
		_brick(hd, Vector3i(x, 54, -20), Vector3i(x + 1, 57, -17), EYE)
		_brick(hd, Vector3i(x, 56, -20), Vector3i(x + 1, 57, -19), SHINE)
		_brick(hd, Vector3i(x, 57, -21), Vector3i(x + 1, 58, -15), 2)  # бровь
	var cr := {}
	for sx: int in [-1, 1]:
		for i in 16:                                                    # ухо-перо: вверх, в стороны и назад, но не в лицо седоку
			var q := Vector3(sx * (3.0 + i * 0.42), 57.0 + i * 1.15 - i * i * 0.032, -15.0 + i * 0.75)
			_ball(cr, q, Vector3(1.4, 1.1, 1.5) if i < 9 else Vector3(1.9, 1.3, 1.7), 1 if i < 6 else 4)
	for i in 11:                                                        # хохолок
		_ball(cr, Vector3(0, 58.5 + i * 0.95 - i * i * 0.02, -18.0 + i * 0.8), Vector3(1.2, 1.3, 1.5), 2 if i < 6 else 4)
	var tail := {}
	for k in range(-3, 4):                                              # хвост веером: длинные перья вверх и дугой назад
		var far := 25 - absi(k) * 2
		for i in far:
			var a := float(k) * 0.2
			_ball(tail, Vector3(sin(a) * i, 31.0 + i * (1.15 - absi(k) * 0.12) - i * i * 0.028, 13.0 + cos(a) * i * 0.92),
				Vector3(1.8 + i * 0.05, 1.1, 1.5), 4 if i >= far - 7 else (2 if k % 2 != 0 else 1))
	var wing := {}
	_ball(wing, Vector3(-8.4, 29.5, 1), Vector3(2.2, 6.4, 10), 1)
	_ball(wing, Vector3(-7.6, 29, 10), Vector3(1.8, 4.2, 10), 1)        # маховые перья заходят за спину
	for c: Vector3i in wing.keys():
		var low := float(c.z) * 0.6 - float(c.y - 30)
		if low > 8.5:
			wing[c] = 4
		elif low > 5.0 or low > 1.0 and posmod(c.z, 4) == 0:
			wing[c] = 2
	var leg := {}
	for i in 13:                                                        # пушистое бедро, сужается к колену
		var q := float(i) / 12.0
		_ball(leg, Vector3(-5, lerpf(23.5, 14.5, q), lerpf(0.0, 4.6, q)), Vector3(lerpf(4.4, 2.2, q), 2.8, lerpf(6.4, 2.5, q)), 1)
	var shin := {}
	for i in 25:
		var q := float(i) / 24.0
		_ball(shin, Vector3(-5, lerpf(14.0, 1.8, q), lerpf(4.8, 0.0, q)), Vector3.ONE * lerpf(2.0, 1.6, q), 6)
	var foot := {}
	_brick(foot, Vector3i(-6, 0, -8), Vector3i(-4, 2, 2), 6)            # три пальца вперёд, один назад
	_brick(foot, Vector3i(-6, 0, 2), Vector3i(-4, 1, 5), 6)
	for i in 6:
		_brick(foot, Vector3i(-7 - i / 2, 0, -i - 1), Vector3i(-5 - i / 2, 2 if i < 4 else 1, -i + 1), 6)
		_brick(foot, Vector3i(-5 + i / 2, 0, -i - 1), Vector3i(-3 + i / 2, 2 if i < 4 else 1, -i + 1), 6)
	_brick(foot, Vector3i(-6, 0, -9), Vector3i(-4, 1, -7), 5)
	var sd := {}
	_brick(sd, Vector3i(-5, 36, -4), Vector3i(5, 37, 6), SADDLE)
	_brick(sd, Vector3i(-4, 36, 5), Vector3i(4, 39, 7), SADDLE)
	_brick(sd, Vector3i(-2, 37, -5), Vector3i(2, 39, -4), STRAP)
	for sx: int in [-1, 1]:
		_brick(sd, Vector3i(10 if sx > 0 else -12, 22, -2), Vector3i(12 if sx > 0 else -10, 32, 0), STRAP)
		_brick(sd, Vector3i(5 if sx > 0 else -10, 32, -2), Vector3i(10 if sx > 0 else -5, 36, 0), STRAP)
	return {"pieces": {"body": b, "neck": nk, "head": hd, "crest": cr, "leg_l": leg, "leg_r": _flip(leg), "shin_l": shin, "shin_r": _flip(shin),
			"foot_l": foot, "foot_r": _flip(foot), "wing_l": wing, "wing_r": _flip(wing), "tail": tail, "saddle": sd},
		"joints": {"body": Vector3i.ZERO, "neck": Vector3i(0, 32, -9), "head": Vector3i(0, 52, -15), "crest": Vector3i(0, 58, -16),
			"leg_l": Vector3i(-5, 26, 0), "leg_r": Vector3i(5, 26, 0), "shin_l": Vector3i(-5, 14, 5), "shin_r": Vector3i(5, 14, 5),
			"foot_l": Vector3i(-5, 2, 0), "foot_r": Vector3i(5, 2, 0),
			"wing_l": Vector3i(-7, 34, 0), "wing_r": Vector3i(7, 34, 0), "tail": Vector3i(0, 31, 13), "saddle": Vector3i.ZERO},
		"palette": pal, "s": VOXEL}

static func _flip(a: Dictionary) -> Dictionary:
	var m := {}
	for c: Vector3i in a:
		m[Vector3i(-c.x - 1, c.y, c.z)] = a[c]
	return m

static func _ball(d: Dictionary, c: Vector3, r: Vector3, v: int) -> void:
	var a := Vector3i((c - r).floor())
	var b := Vector3i((c + r).ceil())
	for y in range(a.y, b.y + 1):
		for z in range(a.z, b.z + 1):
			for x in range(a.x, b.x + 1):
				if ((Vector3(x, y, z) + Vector3.ONE * 0.5 - c) / r).length_squared() <= 1.0:
					d[Vector3i(x, y, z)] = v

static func _brick(d: Dictionary, a: Vector3i, b: Vector3i, v: int) -> void:
	for y in range(a.y, b.y):
		for z in range(a.z, b.z):
			for x in range(a.x, b.x):
				d[Vector3i(x, y, z)] = v

## записать простую птицу файлом MagicaVoxel: заготовка, поверх которой рисуется своя
static func template(path: String) -> int:
	var src := simple()
	var objs: Array = []
	for p: String in src["pieces"]:
		var cells := {}
		var lo := Vector3i.MAX
		var hi := Vector3i.MIN
		for c: Vector3i in src["pieces"][p]:
			var q := to_mv(c)
			cells[q] = src["pieces"][p][c]
			lo = lo.min(q)
			hi = hi.max(q)
		lo -= Vector3i.ONE * 4
		hi += Vector3i.ONE * 4
		objs.append({"name": p, "hidden": false, "lo": lo, "size": hi - lo + Vector3i.ONE, "cells": cells})
		if p != "body" and p != "saddle":
			var j := to_mv(src["joints"][p])
			objs.append({"name": "_joint_" + p, "hidden": true, "lo": j, "size": Vector3i.ONE, "cells": {j: 4}})
	return VoxFile.write(path, objs, src["palette"])
