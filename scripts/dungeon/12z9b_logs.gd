extends "res://scripts/dungeon/12z9_garden.gd"
# БРЁВНА НА ТРАВЕ (config/logs.tres, LogsDef): большие упавшие стволы, топор раскалывает их на поленья. Вид — scripts/common/log_mesh.gd.
# Встают последними на готовый мир, места помнит sv["logs"]: {key, at: [[x, y]…], out: {"x,y" → рассветов прошло}}.

const LOGS_FILE := "res://config/logs.tres"
const LOG_SEE := 190.0

var logs: Array[Dictionary] = []      # {cell, o, dir, half, node, left, given, full, key, props, col}
var _log_d: LogsDef = null
var _log_md := ""
var _log_t := 0.0
var _log_night := false
var _log_forms := {}
var _log_said := 0

func _logd() -> LogsDef:
	if _log_d == null:
		_log_d = load(LOGS_FILE) as LogsDef if ResourceLoader.exists(LOGS_FILE) else null
		if _log_d == null:
			_log_d = LogsDef.new()
			_log_d.enabled = false
	return _log_d

func _surf_car_spawn() -> void:
	super()
	logs.clear()
	_log_build()

func _log_sv() -> Dictionary:
	if not sv.get("logs") is Dictionary:
		sv["logs"] = {}
	var s: Dictionary = sv["logs"]
	if not s.has("out"):
		s["out"] = {}
	return s

# ───── ГДЕ ЛЕЖАТ ─────

# вдоль склона, концы почти на одной высоте. Пусто — здесь не ляжет
func _log_fit(c: Vector2i) -> Dictionary:
	if not _find_free(c) or _valley_floor(c) or _logd().not_in.has(_surf_biome_at(c).id):
		return {}
	var o := _cc(c)
	var g := Vector2(_surf_raw(o.x + 2.5, o.z) - _surf_raw(o.x - 2.5, o.z), _surf_raw(o.x, o.z + 2.5) - _surf_raw(o.x, o.z - 2.5))
	var a := (atan2(g.x, -g.y) if g.length() > 0.35 else float(posmod(hash(c), 628)) * 0.01)
	var dir := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-dir.z, 0, dir.x)
	var half := LogMesh.LONG * _logd().size * 0.5
	var ya := _surf_raw(o.x - dir.x * half, o.z - dir.z * half)
	var yb := _surf_raw(o.x + dir.x * half, o.z + dir.z * half)
	if absf(ya - yb) > half * 0.6:
		return {}
	var low := INF
	var cells: Array[Vector2i] = []
	for i in 9:
		var t := float(i) / 4.0 - 1.0
		for z: float in [-0.6, 0.0, 0.6]:
			var p := o + dir * half * t + side * z
			var q := _cell_of(p)
			if not _find_free(q):
				return {}
			var off := _surf_raw(p.x, p.z) - lerpf(ya, yb, t * 0.5 + 0.5)
			if absf(off) > 0.4:
				return {}
			low = minf(low, off)
			if z == 0.0 and not cells.has(q):
				cells.append(q)
	if _edge_near(o, half):
		return {}
	o.y = (ya + yb) * 0.5 + low * 0.5
	return {"o": o, "dir": Vector3(dir.x * half * 2.0, yb - ya, dir.z * half * 2.0).normalized(), "half": half, "cells": cells}

func _log_find() -> Array:
	var d := _logd()
	var start := _cell_of(_es_from())
	var taken: Array = _busy_cells().map(func(c: Vector2i) -> Array: return [c, 12.0])
	for m: Dictionary in surf_marks:
		taken.append([m["cell"], 5.0 if m.has("find") or String(m["kind"]) in ["vein", "grot"] else float(m.get("radius", 5)) + 4.0])
	var spots: Array[Vector2i] = []
	for y in range(8, MAP_H - 8, 3):
		Loading.tick()
		for x in range(8, MAP_W - 8, 3):
			var c := Vector2i(x, y)
			if _find_free(c) and Vector2(c - start).length() * CELL >= d.near_from.x and taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= float(t[1])):
				spots.append(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("logs") + int(surf_loc.get("seed", 1))
	for q in range(spots.size() - 1, 0, -1):
		var w := rng.randi() % (q + 1)
		var t := spots[q]
		spots[q] = spots[w]
		spots[w] = t
	var by := func(c: Vector2i) -> float: return Vector2(c - start).length() * CELL
	var used: Array[Vector2i] = []
	var close := spots.filter(func(c: Vector2i) -> bool: return by.call(c) <= d.near_from.y)
	var far := spots.filter(func(c: Vector2i) -> bool: return by.call(c) > d.near_from.y)
	var want := roundi(d.per_km * float(MAP_W * MAP_H) * CELL * CELL * 1e-6)
	for part: Array in [[close, d.near], [far, want]]:
		var n := 0
		for c: Vector2i in part[0]:
			if n >= int(part[1]):
				break
			if _surf_far(c, used, d.gap / CELL) and not _log_fit(c).is_empty():
				used.append(c)
				n += 1
	return used.map(func(c: Vector2i) -> Array: return [c.x, c.y])

# ───── ПОСТРОЙКА ─────

func _log_clear() -> void:
	for l: Dictionary in logs:
		if is_instance_valid(l["node"]):
			(l["node"] as Node).queue_free()
		_log_free(l)
	logs.clear()

func _log_free(l: Dictionary) -> void:
	for q: Vector2i in l["props"]:
		if String(surf_props.get(q, "")) == "log":
			surf_props.erase(q)
	l["props"] = []

func _log_build() -> void:
	_log_clear()
	_log_forms.clear()
	var d := _logd()
	if d.enabled and not Game.nature_only() and try_biome == null:
		var key := str([MAP_W, d.near, d.near_from, d.per_km, d.gap, d.not_in, d.size])
		var s := _log_sv()
		if String(s.get("key", "")) != key:
			s["at"] = _log_find()
			s["key"] = key
		for a: Array in s["at"]:
			_log_put(Vector2i(int(a[0]), int(a[1])))
		print("Брёвна: ", logs.size())
	_log_night = _is_night()
	_lit_grass()

func _log_put(c: Vector2i) -> void:
	var f := _log_fit(c)
	if f.is_empty():   # место занял дом
		return
	var b := _surf_biome_at(c)
	var bark: Color = (b.trees[0] as TreeDef).bark if not b.trees.is_empty() and b.trees[0] != null else b.tree_bark
	var l := {"cell": c, "o": f["o"], "dir": f["dir"], "half": f["half"], "cells": f["cells"], "node": null, "left": 0.0, "given": 0, "full": 0,
		"key": _poi_key(c), "props": [], "col": bark, "grass": b.grass_color}
	logs.append(l)
	if not (_log_sv()["out"] as Dictionary).has(l["key"]):
		_log_show(l)

func _log_show(l: Dictionary) -> void:
	var d := _logd()
	l["left"] = float(d.hits)
	l["given"] = 0
	l["full"] = randi_range(mini(d.wood.x, d.wood.y), maxi(d.wood.x, d.wood.y))
	var nd := Node3D.new()
	var x: Vector3 = l["dir"]
	var z := x.cross(Vector3.UP).normalized()
	nd.transform = Transform3D(Basis(x, z.cross(x), z), l["o"])
	world_root.add_child(nd)
	l["node"] = nd
	var k := posmod(hash(l["cell"]), 3)
	var cols := LogMesh.cols(l["col"], d.cut, l["grass"])
	var nm := "%d %s %s" % [k, l["col"], l["grass"]]
	if not _log_forms.has(nm):
		_log_forms[nm] = LogMesh.smooth(k, d.size, d.moss, cols) if AnimeBuild.on() else LogMesh.build(k, d.size, d.moss).mesh(cols, _own_mat(), 0.14, false)
	_mng_mesh(nd, _log_forms[nm], true).visibility_range_end = LOG_SEE
	for q: Vector2i in l["cells"]:
		if not surf_props.has(q):
			surf_props[q] = "log"
			(l["props"] as Array).append(q)
	_mine_purge(l)   # цветы из-под бревна

func _lit_grass() -> void:   # под бревном трава не растёт
	if _lit_grass0 == null or logs.is_empty():
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	for l: Dictionary in logs:
		if float(l["left"]) > 0.01:
			for i in 9:
				var p: Vector3 = (l["o"] as Vector3) + (l["dir"] as Vector3) * float(l["half"]) * (float(i) / 4.0 - 1.0)
				_lit_press(_lit_grass0, Vector2(p.x, p.z), 0.6 * _logd().size)
	super()
	_lit_grass0 = was

# ───── УДАР ─────

# бревно перед героем и ближайшая к нему точка ствола
func _log_aim(reach: float) -> Dictionary:
	var pp := player.global_position
	var look := _look_flat()
	var best := {}
	var bd := reach
	for l: Dictionary in logs:
		var o: Vector3 = l["o"]
		if float(l["left"]) <= 0.01 or absf(o.x - pp.x) > 9.0 or absf(o.z - pp.z) > 9.0:
			continue
		var t := clampf((pp - o).dot(l["dir"]), -float(l["half"]), float(l["half"]))
		var at := o + (l["dir"] as Vector3) * t
		var to := Vector3(at.x - pp.x, 0.0, at.z - pp.z)
		var d := to.length() - LogMesh.R * _logd().size
		if d < bd and absf(at.y - (pp.y - 0.9)) < 2.2 and (to.length() < 0.7 or look.dot(to.normalized()) > 0.35):
			bd = d
			best = {"l": l, "at": at}
	return best

func _log_reach(w: Dictionary) -> float:
	return float(w.get("reach", 2.5)) * CFG.hero_reach + _logd().reach

func _chg_work(w: Dictionary) -> bool:   # кнопку держат, чтобы рубить подряд
	return super(w) or w.has("reach") and _axe_power(w) > 0.0 and surface and world_on and lock_e.is_empty() and not _foe_near(8.0) and not _log_aim(_log_reach(w)).is_empty()

func _do_melee_hit() -> void:
	super()
	if not surface or not world_on or not lock_e.is_empty() or not _weapon().has("reach"):
		return
	var t := _log_aim(_log_reach(_weapon()))
	if t.is_empty():
		return
	var k := _axe_power(_weapon())
	if k > 0.0:
		_log_hit(t["l"], t["at"], k)
	elif not _foe_near(8.0) and Time.get_ticks_msec() - _log_said > 4000:
		_log_said = Time.get_ticks_msec()
		_say(_logd().no_axe, 2.4)

func _log_hit(l: Dictionary, at: Vector3, power: float) -> void:
	var d := _logd()
	var nd: Node3D = l["node"]
	var away := at - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.2 else _look_flat()
	stamina = minf(MAX_STAMINA, stamina + float(_weapon().get("stam", 0.0)) * CFG.hero_attack_stamina * _tire_k() * (1.0 - d.tired))
	l["left"] = float(l["left"]) - power
	var last := float(l["left"]) <= 0.01
	var part := clampf(1.0 - float(l["left"]) / float(d.hits), 0.0, 1.0)
	var chip := at - away * LogMesh.R * d.size * 0.8 + Vector3(0, 0.75 * d.size, 0)
	_chips(chip, d.cut, 8 + roundi(8.0 * part), 3.0)
	_chips(chip, l["col"], 5, 2.2)
	Audio.play("crate", chip, -4.0 + 3.0 * part, 1.15 - 0.2 * part)
	shake = maxf(shake, 0.07 + 0.06 * part)
	var due := int(l["full"]) if last else int(float(l["full"]) * part * 0.6)
	var n := due - int(l["given"])
	l["given"] = due
	if n > 0:
		var p := at - away * (LogMesh.R * d.size + 0.6) + away.cross(Vector3.UP) * randf_range(-0.6, 0.6)
		p.y = _surf_raw(p.x, p.z) + 0.4
		_drop_item(p, _mat_item("wood", n))
	if not last:
		var tw := nd.create_tween()
		var o: Vector3 = l["o"]
		tw.tween_property(nd, "position", o + away * 0.05 - Vector3(0, 0.03, 0), 0.05)
		tw.tween_property(nd, "position", o, 0.13)
		return
	Audio.play("land_hard", at, 0.0, 0.9)
	shake = maxf(shake, 0.2)
	nd.queue_free()
	l["node"] = null
	l["left"] = 0.0
	_log_free(l)
	_log_split(l, away)
	(_log_sv()["out"] as Dictionary)[l["key"]] = 0
	_lit_grass()
	_near_n = -1
	_hero_save()

# бревно распадается на чурбаки: они раскатываются и лежат, пока на них смотрят
func _log_split(l: Dictionary, away: Vector3) -> void:
	var d := _logd()
	var nm := "chunk %s" % l["col"]
	if not _log_forms.has(nm):
		var cols := LogMesh.cols(l["col"], d.cut, l["grass"])
		_log_forms[nm] = LogMesh.chunk_smooth(d.size, cols) if AnimeBuild.on() else LogMesh.chunk_mesh(d.size, cols, _own_mat())
	var dir: Vector3 = l["dir"]
	var side := dir.cross(Vector3.UP).normalized()
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = _log_forms[nm]
		world_root.add_child(mi)
		var r := LogMesh.R * d.size
		var from := (l["o"] as Vector3) + dir * float(l["half"]) * (float(i) * 0.5 - 0.75) + Vector3(0, r * 0.9, 0)
		var go := (away * randf_range(0.5, 1.3) + side * randf_range(-0.7, 0.7)) * d.size
		if Vanish.on():      # теперь лежат долго: раскатываются врозь, чтобы не торчали друг из друга
			go = (away * (0.35 + 0.95 * float(i % 2)) * randf_range(0.9, 1.2) + dir * (float(i) - 1.5) * 0.34) * d.size
		var to := from + go
		to.y = _surf_raw(to.x, to.z) + r * 0.8
		var turn := randf_range(-0.5, 0.5) * (0.7 if Vanish.on() else 1.0)
		var roll := signf(go.dot(side)) * go.length() / r
		var b := Basis(dir, side.cross(dir), side)
		var move := func(t: float) -> void:
			mi.transform = Transform3D(Basis(Vector3.UP, turn * t) * Basis(dir, roll * t) * b, from.lerp(to, t) + Vector3(0, sin(t * PI) * 0.35, 0))
		move.call(0.0)
		_chips(from, d.cut, 6, 3.0)
		var tw := mi.create_tween()
		tw.tween_method(move, 0.0, 1.0, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		if Vanish.on():
			tw.tween_callback(Vanish.lie.bind(mi))
			continue
		tw.tween_interval(1.2 + 0.15 * float(i))
		tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.35).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)

# ───── КАЖДЫЙ КАДР ─────

func _car_frame(delta: float) -> void:
	super(delta)
	_log_t += delta
	if _log_t < 0.9 or not surface or not is_instance_valid(player):
		return
	_log_t = 0.0
	var night := _is_night()
	if _log_night and not night:
		_log_dawn()
	_log_night = night
	if not OS.has_feature("editor") or not FileAccess.file_exists(LOGS_FILE):
		return
	var md := FileWatch.md5(LOGS_FILE)
	if _log_md != "" and md != _log_md:
		_log_d = Game.reread(LOGS_FILE) as LogsDef
		_log_build()
	_log_md = md

func _log_dawn() -> void:
	var out: Dictionary = _log_sv()["out"]
	var back := false
	for l: Dictionary in logs:
		if not out.has(l["key"]):
			continue
		out[l["key"]] = int(out[l["key"]]) + 1
		# не на глазах и не там, где теперь дом
		if _logd().regrow > 0 and int(out[l["key"]]) >= _logd().regrow and (l["o"] as Vector3).distance_to(player.global_position) > 30.0 and not _log_fit(l["cell"]).is_empty():
			out.erase(l["key"])
			_log_show(l)
			back = true
	if back:
		_lit_grass()
