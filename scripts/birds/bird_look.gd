@tool
class_name BirdLook
extends Node3D
## ВИД ЕЗДОВОЙ ПТИЦЫ И ЕЁ ДВИЖЕНИЯ. Птица — несколько кусков из кубиков (туловище, голова, лапы, крылья, хвост, седло),
## каждый качается вокруг своего сустава. Куски берутся из файла MagicaVoxel (RideBirdDef.own_vox) или собираются здесь.
## (0,0,0) — земля под птицей, смотрит по −Z. Сетки общие на всех птиц вида.
## Топотун: приземистый, длинное туловище, плоский широкий клюв, два длинных пера-уха назад, хвост веером.

const PIECES := ["body", "head", "leg_l", "leg_r", "wing_l", "wing_r", "tail", "saddle"]
const VOXEL := 0.05
# краски-метки: кубик такого цвета в своей модели красится в цвет вида (перья, полосы, живот, уши, клюв, лапы). Остальные цвета — как нарисованы
const KEYS := [Color8(92, 128, 84), Color8(51, 77, 56), Color8(224, 214, 184), Color8(204, 97, 51), Color8(77, 69, 77), Color8(115, 92, 82)]
const KEY_FIELDS := ["feather", "stripe", "belly", "accent", "beak", "legs"]
const EYE := 7
const SHINE := 8
const SADDLE := 9
const STRAP := 10

static var _kits := {}     # вид и цвета → {кусок: [сетка, сустав]}
static var _seats := {}    # вид и цвета → [высота спины, половина ширины], м
static var _mat: StandardMaterial3D
static var _warned := {}

static var kit_seat := {}  # вид → то же

var def: RideBirdDef
var parts := {}            # кусок → MeshInstance3D
var look_yaw := 0.0        # куда повернуть голову, рад от туловища
var graze := 0.0           # 1 — щиплет траву
var _ph := 0.0
var _head := 0.0
var _low := 0.0
var _go := 0.0
var _air := 0.0
var _t := 0.0

static func forget() -> void:
	_kits.clear()
	_warned.clear()

func build(d: RideBirdDef, phase := 0.0) -> void:
	add_to_group(CharInk.BIRDS)
	def = d
	_t = phase
	for c: Node in get_children():
		c.free()
	parts = {}
	var kit := kit_of(d)
	for p: String in kit:
		var mi := MeshInstance3D.new()
		mi.name = p
		mi.mesh = kit[p][0]
		mi.position = (kit[p][1] as Vector3) * d.size
		mi.scale = Vector3.ONE * d.size
		mi.visibility_range_end = 220.0
		add_child(mi)
		parts[p] = mi
	saddle(false)

## точки, за которые держится седок, в мире: таз, ступни и кисти (слева, справа) — как у мотоцикла
func rider() -> Dictionary:
	var q: Array = kit_seat.get(def, [1.3, 0.4])
	var y := float(q[0]) * def.size + 0.06
	var x := float(q[1]) * def.size + 0.06
	var g := global_transform
	return {"hips": g * Vector3(0, y + 0.1, 0.05),
		"feet": [g * Vector3(-x, y - 0.5, -0.12), g * Vector3(x, y - 0.5, -0.12)],
		"hands": [g * Vector3(-0.16, y + 0.28, -0.42), g * Vector3(0.16, y + 0.28, -0.42)]}

func saddle(on: bool) -> void:
	if parts.has("saddle"):
		(parts["saddle"] as Node3D).visible = on

## v — скорость, м/с; air — в воздухе
func step(delta: float, v: float, air := false) -> void:
	_t += delta
	_go = lerpf(_go, clampf(v / 3.0, 0.0, 1.0), minf(1.0, delta * 8.0))
	_air = move_toward(_air, 1.0 if air else 0.0, delta * 5.0)
	_head = lerp_angle(_head, clampf(look_yaw, -1.2, 1.2), minf(1.0, delta * 4.0))
	_low = move_toward(_low, graze, delta * 1.6)
	_ph += delta * (v * 2.6 / maxf(0.5, def.size))
	var sw := sin(_ph) * lerpf(0.35, 0.85, _go) * minf(1.0, v) * (1.0 - _air)
	_turn("leg_l", Vector3(sw - _air * 0.7, 0, 0))
	_turn("leg_r", Vector3(-sw - _air * 0.7, 0, 0))
	var flap := sin(_t * 15.0) * 0.6 * _air
	_turn("wing_l", Vector3(0, 0, -(0.04 + _air * 0.7 + flap)))
	_turn("wing_r", Vector3(0, 0, 0.04 + _air * 0.7 + flap))
	_turn("tail", Vector3(sin(_t * 1.3) * 0.05 + sin(_ph * 2.0) * 0.06 * _go, sin(_t * 0.9) * 0.12 * (1.0 - _go), 0))
	var peck := _low * (0.95 + 0.12 * sin(_t * 7.0) * _low)
	_turn("head", Vector3(-peck + sin(_ph * 2.0) * 0.09 * _go + sin(_t * 1.7) * 0.03, _head * (1.0 - _low), 0))
	var body: Node3D = parts.get("body")
	if body != null:
		body.rotation = Vector3(0, 0, sin(_ph) * 0.05 * (1.0 - _air) * minf(1.0, v))

func _turn(p: String, r: Vector3) -> void:
	if parts.has(p):
		(parts[p] as Node3D).rotation = r

# ───── СБОРКА ─────

static func kit_of(d: RideBirdDef) -> Dictionary:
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
		g[i] = 1
		fl.append(i)
		cc[i] = pal[int(cells[c])]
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
	for p: String in ["leg", "wing"]:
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
		elif p == "leg" or p == "wing":
			p += "_l" if mid < 0.0 else "_r"
		if not pieces.has(p):
			pieces[p] = {}
		(pieces[p] as Dictionary).merge(out, true)
	if pieces.is_empty():
		_warn(path, "нет ни одного видимого объекта")
		return {}
	# нарисована одна лапа или одно крыло — вторую сделает зеркало
	for p: String in ["leg", "wing"]:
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
		"head": return Vector3i(0, lo.y, hi.z)
		"leg_l", "leg_r": return Vector3i(mid.x, hi.y, mid.z)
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
	_ball(b, Vector3(0, 19.5, 1), Vector3(7.5, 6.5, 14), 1)            # туловище: длинное, спина почти ровная
	_ball(b, Vector3(0, 20.5, -9), Vector3(6, 6, 6), 1)                # грудь вперёд
	_ball(b, Vector3(0, 16.5, -5), Vector3(6, 5, 11), 3)               # светлый живот
	for c: Vector3i in b.keys():
		if c.y >= 21 and posmod(c.z + absi(c.x) / 2, 5) < 2 and c.z > -9:
			b[c] = 2                                                     # полосы уголком
	var hd := {}
	_ball(hd, Vector3(0, 24, -13), Vector3(3.6, 5, 4), 1)               # короткая толстая шея
	_ball(hd, Vector3(0, 30, -17), Vector3(5, 4.4, 5.5), 1)             # широкая голова
	_ball(hd, Vector3(0, 28, -18), Vector3(4.6, 2.6, 5), 3)             # щёки
	_brick(hd, Vector3i(-3, 28, -28), Vector3i(3, 29, -21), 5)          # плоский клюв лопаткой
	_brick(hd, Vector3i(-4, 28, -29), Vector3i(4, 29, -26), 5)
	for sx: int in [-1, 1]:
		var x := 4 if sx > 0 else -5
		_brick(hd, Vector3i(x, 30, -20), Vector3i(x + 1, 33, -17), EYE)
		_brick(hd, Vector3i(x, 32, -20), Vector3i(x + 1, 33, -19), SHINE)
		for i in 15:                                                    # ухо-перо: назад и вверх, к концу цветное
			var q := Vector3(sx * (2.5 + i * 0.22), 33.0 + i * 0.55 - i * i * 0.03, -15.0 + i * 1.05)
			_ball(hd, q, Vector3(1.2, 0.9, 1.3) if i < 11 else Vector3(1.6, 0.9, 1.4), 1 if i < 6 else 4)
	var tail := {}
	for k in range(-3, 4):                                              # хвост веером
		for i in 13:
			var a := float(k) * 0.24
			_ball(tail, Vector3(sin(a) * i, 21.0 + i * 0.5, 13.0 + cos(a) * i), Vector3(1.3, 0.7, 1.2), 2 if k % 2 != 0 else (1 if i < 9 else 4))
	var wing := {}
	_ball(wing, Vector3(-7.5, 20.5, 2), Vector3(1.7, 4.2, 9.5), 1)
	for c: Vector3i in wing.keys():
		if c.z > 5:
			wing[c] = 4 if c.z > 8 else 2
	var leg := {}
	_ball(leg, Vector3(-4, 13.5, 1), Vector3(3, 4.5, 3.6), 1)            # пушистое бедро
	_brick(leg, Vector3i(-5, 1, 0), Vector3i(-3, 11, 2), 6)
	_brick(leg, Vector3i(-5, 0, -5), Vector3i(-3, 2, 4), 6)             # лапа: пальцы вперёд и в стороны
	_brick(leg, Vector3i(-7, 0, -3), Vector3i(-1, 1, 0), 6)
	var sd := {}
	_brick(sd, Vector3i(-5, 26, -3), Vector3i(5, 27, 6), SADDLE)
	_brick(sd, Vector3i(-4, 27, 4), Vector3i(4, 29, 6), SADDLE)
	_brick(sd, Vector3i(-3, 27, -3), Vector3i(3, 28, -2), STRAP)
	for sx: int in [-1, 1]:
		_brick(sd, Vector3i(8 if sx > 0 else -9, 14, 0), Vector3i(9 if sx > 0 else -8, 24, 2), STRAP)
		_brick(sd, Vector3i(5 if sx > 0 else -8, 24, 0), Vector3i(8 if sx > 0 else -5, 26, 2), STRAP)
	return {"pieces": {"body": b, "head": hd, "leg_l": leg, "leg_r": _flip(leg), "wing_l": wing, "wing_r": _flip(wing), "tail": tail, "saddle": sd},
		"joints": {"body": Vector3i.ZERO, "head": Vector3i(0, 22, -10), "leg_l": Vector3i(-4, 15, 1), "leg_r": Vector3i(4, 15, 1),
			"wing_l": Vector3i(-7, 24, 0), "wing_r": Vector3i(7, 24, 0), "tail": Vector3i(0, 21, 13), "saddle": Vector3i.ZERO},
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
