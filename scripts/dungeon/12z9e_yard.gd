extends "res://scripts/dungeon/12z9d_calm_night.gd"
# СВОЙ ДВОР: забор, калитка, дорожка, фонарик, скамейка, пугало и грядки. Их ставят по одной штуке, как стены дома, на вкладке «Дом» (12x_home.gd):
# это те же HomePartDef (config/home_parts), только с видом больше 10. Общие настройки — config/garden.tres → «Полив», «Свой двор».
# Мир помнит: sv["yard"] = [{k — вид, x, z — середина, q — поворот по 90°}]. Грядки — в sv["garden"] (12z9_garden.gd).
# Забор и калитка стоят на рёбрах клеток 2 на 2 м. Замкнутый забор — двор (_yd_yards): друзья внутри гуляют сами (_yd_roam), враги не проходят.
# ДЛЯ ДРУГИХ ФАЙЛОВ: _yd_in(точка) — двор, в котором она лежит, {} — ни в каком.

const YD_FENCE := 11
const YD_GATE := 12
const YD_PATH := 13
const YD_LAMP := 14
const YD_BENCH := 15
const YD_SCARE := 16
const YD_BED := 17
const YD_CAN := "leika"
const YD_SIZE := {14: Vector2(0.5, 0.5), 15: Vector2(1.6, 0.6), 16: Vector2(0.6, 0.6), 17: Vector2(2.0, 1.2)}

var _yd_all: Array[Dictionary] = []      # стоят: {h, root, at — середина на земле, edge, lamp, leaf, swing, it}
var _yd_edges := {}                      # ребро Vector3i(клетка x, клетка z, 0 — вдоль x, 1 — вдоль z) → запись из _yd_all
var _yd_yards: Array[Dictionary] = []    # {cells, mid, gates}
var _yd_res: Array[Dictionary] = []      # друзья, что живут во дворе: такие же записи, как в _fr
var _yd_res_t := 0.0
var _yd_was_on := false
var _yd_ghost_y := 0.0
var _yd_gift := {}                       # id друга → через сколько секунд он принесёт подарок
var _yd_pour := 0.0

func _yd_on() -> bool:
	return world_on and _gar().yard and try_biome == null and not Game.nature_only()

func _dom_tab_on() -> bool:
	return super() or _yd_on() or _gar_on()

func _dom_parts() -> Array:
	var home := _dom_on()
	return super().filter(func(p: HomePartDef) -> bool:
		return home if p.kind < YD_FENCE else (_gar_on() if p.kind == YD_BED else _yd_on()))

func _yd_saved() -> Array:
	if not sv.get("yard") is Array:
		sv["yard"] = []
	return sv["yard"]

func _yd_any() -> bool:
	return not _yd_all.is_empty() or not _gar_all.is_empty()

func _yd_near(r: float) -> bool:
	return _yd_all.any(func(b: Dictionary) -> bool: return (b["at"] as Vector3).distance_to(player.global_position) < r) \
		or _gar_all.any(func(b: Dictionary) -> bool: return (b["root"] as Node3D).position.distance_to(player.global_position) < r)

func _yd_where(p: HomePartDef) -> String:
	var t: String = {YD_FENCE: "Встаёт на край клетки 2 на 2 м, секции смыкаются", YD_GATE: "Встаёт на край клетки или вместо секции забора", YD_PATH: "Клетка 2 на 2 м"}.get(p.kind, "Ставят где угодно под открытым небом")
	return t + _dom_gives_text(p)

func _dom_stop_word(p: HomePartDef) -> String:
	if p.kind < YD_FENCE:
		return super(p)
	if not surface:
		return "Строят только под открытым небом"
	return "Грядок уже достаточно" if p.kind == YD_BED and _gar_saved().size() >= _gar().beds else ""

# ───── ГДЕ ВСТАНЕТ ─────

func _yd_mid(e: Vector3i) -> Vector2:
	return Vector2(float(e.x) * CELL + (CELL * 0.5 if e.z == 0 else 0.0), float(e.y) * CELL + (0.0 if e.z == 0 else CELL * 0.5))

func _yd_edge(h: Dictionary) -> Vector3i:
	var q := int(h["q"]) & 1
	return Vector3i(floori(float(h["x"]) / CELL + 0.01), floori(float(h["z"]) / CELL + 0.01), q)

func _yd_ends(e: Vector3i) -> Array[Vector2i]:
	var a := Vector2i(e.x, e.y)
	return [a, a + (Vector2i(1, 0) if e.z == 0 else Vector2i(0, 1))]

func _yd_sides(e: Vector3i) -> Array[Vector2i]:
	var a := Vector2i(e.x, e.y)
	return [a, a - (Vector2i(0, 1) if e.z == 0 else Vector2i(1, 0))]

func _yd_kind() -> int:
	return _dom_part.kind if _dom_mode == "place" and _dom_part != null else 0

func _dom_think() -> void:
	if _yd_kind() < YD_FENCE:
		super()
		return
	_dom_plan = _yd_plan(_yd_kind())
	var key := str(_dom_plan.get("yd"))
	if key != _dom_ghost_key:
		_dom_ghost_key = key
		_dom_ghost_make()
	_dom_tint()

func _yd_plan(kind: int) -> Dictionary:
	var fw := _dom_look()
	var pp := player.global_position
	var h := {"k": kind}
	var why := ""
	if kind == YD_FENCE or kind == YD_GATE:
		var at := Vector2(pp.x + fw.x * 2.1, pp.z + fw.z * 2.1)
		var c := _cell_of(Vector3(at.x, 0, at.y))
		var best := Vector3i.ZERO
		var bs := INF
		for y in range(-1, 3):
			for x in range(-1, 3):
				for ax in 2:
					var e := Vector3i(c.x + x, c.y + y, ax)
					var there: Dictionary = _yd_edges.get(e, {})
					if not there.is_empty() and (kind == YD_FENCE or int(there["h"]["k"]) == YD_GATE):
						continue
					var sc := _yd_mid(e).distance_to(at)
					if kind == YD_FENCE and _yd_joins(e):      # продолжает начатый забор
						sc -= 0.45
					elif kind == YD_GATE and not there.is_empty():
						sc -= 0.8
					if sc < bs:
						bs = sc
						best = e
		var m := _yd_mid(best)
		h.merge({"x": m.x, "z": m.y, "q": best.z})
		why = _yd_edge_bad(best)
	elif kind == YD_PATH:
		var c := _cell_of(pp + fw * 1.8)
		h.merge({"x": (float(c.x) + 0.5) * CELL, "z": (float(c.y) + 0.5) * CELL, "q": absi(hash(c)) % 4})
		why = _yd_cell_bad(c)
		if why == "" and _yd_all.any(func(b: Dictionary) -> bool: return int(b["h"]["k"]) == YD_PATH and _cell_of(b["at"]) == c):
			why = "Здесь уже есть дорожка"
	else:
		var q := posmod(roundi(atan2(fw.x, fw.z) / (PI * 0.5)), 4)
		var p := pp + fw * (1.9 if kind == YD_BED else 1.6)
		h.merge({"x": snappedf(p.x, 0.5), "z": snappedf(p.z, 0.5), "q": q})
		why = _yd_item_bad(kind, h)
	if why == "" and absf(_surf_raw(float(h["x"]), float(h["z"])) - (pp.y - 0.9)) > 2.0:
		why = "Слишком высоко или низко"
	if climbing or wall_on or swimming:
		why = "Встань на землю"
	return {"ok": why == "", "why": why, "yd": h, "o": Vector3(float(h["x"]), _surf_raw(float(h["x"]), float(h["z"])), float(h["z"]))}

func _yd_joins(e: Vector3i) -> bool:
	for v: Vector2i in _yd_ends(e):
		for o: Vector3i in [Vector3i(v.x, v.y, 0), Vector3i(v.x - 1, v.y, 0), Vector3i(v.x, v.y, 1), Vector3i(v.x, v.y - 1, 1)]:
			if o != e and _yd_edges.has(o):
				return true
	return false

func _yd_cell_bad(c: Vector2i) -> String:
	if not _inb(c.x, c.y) or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1:
		return "Здесь не поставить"
	if surf_road.size() > 0 and surf_road[_idx(c.x, c.y)] == 1:
		return "Мешает дорога"
	var what := String(surf_props.get(c, ""))
	if what in ["home", "house", "rock", "chest", "camp", "tent", "tree"]:
		return "Мешает %s" % HM_WHAT.get(what, "то, что здесь стоит")
	return ""

func _yd_edge_bad(e: Vector3i) -> String:
	var bad := 0
	for c: Vector2i in _yd_sides(e):
		if not _inb(c.x, c.y) or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1:
			return "Здесь не поставить"
		if String(surf_props.get(c, "")) in ["home", "house", "rock", "tent"]:
			bad += 1
	if bad == 2:
		return "Место занято"
	var m := _yd_mid(e)
	if _on_road(Vector3(m.x, 0, m.y), 0.1):
		return "Мешает дорога"
	var y: Array = _yd_ends(e).map(func(v: Vector2i) -> float: return _surf_raw(float(v.x) * CELL, float(v.y) * CELL))
	if absf(float(y[0]) - float(y[1])) > 1.6:
		return "Слишком круто"
	for b: Dictionary in _gar_all:      # грядка поперёк
		var l := (b["root"] as Node3D).global_transform.affine_inverse() * Vector3(m.x, (b["root"] as Node3D).position.y, m.y)
		if absf(l.x) < GAR_SIZE.x * 0.5 and absf(l.z) < GAR_SIZE.y * 0.5:
			return "Мешает грядка"
	return ""

func _yd_half(kind: int, q: int) -> Vector2:
	var s: Vector2 = YD_SIZE[kind] * 0.5
	return Vector2(s.y, s.x) if q & 1 else s

func _yd_item_bad(kind: int, h: Dictionary) -> String:
	var at := Vector2(float(h["x"]), float(h["z"]))
	var s := _yd_half(kind, int(h["q"]))
	var me := Rect2(at - s, s * 2.0)
	var lo := INF
	var hi := -INF
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var q := at + Vector2(x * s.x, z * s.y)
			var bad := _yd_cell_bad(_cell_of(Vector3(q.x, 0, q.y)))
			if bad != "":
				return bad
			if _on_build(Vector3(q.x, _surf_raw(q.x, q.y), q.y)):
				return "Это ставят под открытым небом"
			lo = minf(lo, _surf_raw(q.x, q.y))
			hi = maxf(hi, _surf_raw(q.x, q.y))
	if hi - lo > _gar().slope:
		return "Здесь слишком круто"
	for b: Dictionary in _yd_all:
		var k := int(b["h"]["k"])
		var t := Vector2((b["at"] as Vector3).x, (b["at"] as Vector3).z)
		if k == YD_PATH:
			if kind == YD_BED and Rect2(t - Vector2.ONE, Vector2.ONE * 2.0).grow(-0.1).intersects(me):
				return "Мешает дорожка"
			continue
		var th := Vector2(1.0, 0.08) if k < YD_PATH else YD_SIZE[k] * 0.5 as Vector2
		if int(b["h"]["q"]) & 1:
			th = Vector2(th.y, th.x)
		if Rect2(t - th, th * 2.0).grow(-0.02).intersects(me):
			return "Место занято"
	for b: Dictionary in _gar_all:
		var t := Vector2(float(b["h"]["x"]), float(b["h"]["z"]))
		var a := absf(cos(float(b["h"]["yaw"]))) > 0.7
		var th := (Vector2(GAR_SIZE.x, GAR_SIZE.y) if a else Vector2(GAR_SIZE.y, GAR_SIZE.x)) * 0.5
		if Rect2(t - th, th * 2.0).grow(-0.02).intersects(me):
			return "Тут уже есть грядка"
	for it: Dictionary in interacts:
		if String(it["kind"]) in ["gbed", "ybench"] or it.has("pickup") or bool(it.get("used", false)):
			continue
		var v := Vector2((it["pos"] as Vector3).x, (it["pos"] as Vector3).z)
		if me.grow(0.4).has_point(v):
			return "Сначала собери растение" if String(it["kind"]) == "plant" else "Место занято"
	if kind != YD_BED and me.grow(0.35).has_point(Vector2(player.global_position.x, player.global_position.z)):
		return "Отойди на шаг"
	return ""

# дом на забор не поставить
func _dom_land_bad(c: Vector2i, own: Dictionary, n := HM_N) -> String:
	var why := super(c, own, n)
	if why != "" or _yd_all.is_empty():
		return why
	var r := Rect2(Vector2(c) * CELL, Vector2.ONE * CELL * float(n)).grow(-0.1)
	for b: Dictionary in _yd_all:
		if r.has_point(Vector2((b["at"] as Vector3).x, (b["at"] as Vector3).z)):
			return "Мешает то, что ты здесь построил"
	return ""

func _tent_bad(p: Vector3) -> String:
	var why := super(p)
	if why == "":
		for b: Dictionary in _yd_all:
			if int(b["h"]["k"]) != YD_PATH and Vector2((b["at"] as Vector3).x - p.x, (b["at"] as Vector3).z - p.z).length() < TentLook.R * _camp().tent_size + 0.8:
				return "Мешает то, что ты здесь построил"
	return why

# ───── ВИД ─────

func _dom_ghost_make() -> void:
	if _yd_kind() < YD_FENCE:
		super()
		return
	if is_instance_valid(_dom_ghost):
		_dom_ghost.queue_free()
	_dom_ghost = Node3D.new()
	world_root.add_child(_dom_ghost)
	var h: Dictionary = _dom_plan["yd"]
	if int(h["k"]) == YD_BED:
		var lay := _gar_lay(_dom_plan["o"], float(int(h["q"])) * PI * 0.5)
		_dom_ghost.position = Vector3(float(h["x"]), lay.y, float(h["z"]))
		_dom_ghost.rotation.y = float(int(h["q"])) * PI * 0.5
		var mi := MeshInstance3D.new()
		mi.mesh = _gar_box(lay.y - lay.x)
		_dom_ghost.add_child(mi)
	else:
		_yd_build(_dom_ghost, h, true)

# собрать вид в узле root: он встаёт на своё место сам
func _yd_build(root: Node3D, h: Dictionary, ghost: bool) -> Dictionary:
	var k := int(h["k"])
	var at := Vector3(float(h["x"]), 0, float(h["z"]))
	at.y = _surf_raw(at.x, at.z)
	root.position = at
	root.rotation.y = float(int(h["q"])) * PI * 0.5 * (-1.0 if k < YD_PATH else 1.0)
	var out := {}
	var g := _gar()
	var w := g.fence
	var dark := w.darkened(0.25)
	var hy := func(x: float, z: float) -> float:      # земля под точкой узла, от его середины
		var q := root.transform * Vector3(x, 0, z)
		return _surf_raw(q.x, q.z) - at.y
	_vox_begin()
	_rl_as("wood")
	match k:
		YD_FENCE:
			for x: float in [-1.0, 1.0]:
				var y: float = hy.call(x, 0.0)
				_vox_box(Vector3(x - 0.09, y - 0.4, -0.09), Vector3(x + 0.09, y + g.fence_high, 0.09), dark)
				_vox_box(Vector3(x - 0.12, y + g.fence_high, -0.12), Vector3(x + 0.12, y + g.fence_high + 0.08, 0.12), w.lightened(0.12))
			if AnimeBuild.on():
				for r: float in [0.3, 0.68]:
					var line := PackedVector3Array()
					for i in 7:
						var x := lerpf(-0.98, 0.98, float(i) / 6.0)
						line.append(Vector3(x, float(hy.call(x, 0.0)) + g.fence_high * r, -0.01))
					_rl_part(["strip", line, 0.1, 0.06, dark])
				for i in 5:
					var x := -0.68 + 0.34 * float(i)
					_rl_part(["picket", Vector3(x, float(hy.call(x, 0.0)) + 0.08, 0), 0.09, g.fence_high * (0.84 + 0.06 * float(i % 2)) + 0.02, w.lightened(0.05 * float((i * 3) % 4))])
				_rl_as("-")
			for i in 5:
				var x := -0.68 + 0.34 * float(i)
				var y: float = hy.call(x, 0.0)
				var tall := g.fence_high * (0.84 + 0.06 * float(i % 2))
				_vox_box(Vector3(x - 0.09, y + 0.08, 0.02), Vector3(x + 0.09, y + tall, 0.07), w.lightened(0.05 * float((i * 3) % 4)))
				_vox_box(Vector3(x - 0.05, y + tall, 0.02), Vector3(x + 0.05, y + tall + 0.07, 0.07), w.lightened(0.05 * float((i * 3) % 4)))
				for r: float in [0.3, 0.68]:
					_vox_box(Vector3(x - 0.17, y + g.fence_high * r - 0.05, -0.04), Vector3(x + 0.17, y + g.fence_high * r + 0.05, 0.02), dark)
			_dom_flush(root, ghost)
		YD_GATE:
			for x: float in [-1.0, 1.0]:
				var y: float = hy.call(x, 0.0)
				_vox_box(Vector3(x - 0.12, y - 0.4, -0.12), Vector3(x + 0.12, y + g.fence_high + 0.3, 0.12), dark)
				_vox_box(Vector3(x - 0.16, y + g.fence_high + 0.3, -0.16), Vector3(x + 0.16, y + g.fence_high + 0.4, 0.16), w.lightened(0.12))
			_dom_flush(root, ghost)
			var leaf := Node3D.new()
			leaf.position = Vector3(-0.86, maxf(hy.call(-0.8, 0.0), maxf(hy.call(0.8, 0.0), 0.0)), 0)
			root.add_child(leaf)
			_vox_begin()
			_rl_as("wood")
			for i in 6:
				var x := 0.14 + 0.285 * float(i)
				var tall := g.fence_high * (0.72 + 0.06 * absf(float(i) - 2.5))
				_rl_as("-" if AnimeBuild.on() else "wood")
				if AnimeBuild.on():
					_rl_part(["picket", Vector3(x, 0.1, 0), 0.1, tall - 0.06, w.lightened(0.05 * float((i * 3) % 4))])
				_vox_box(Vector3(x - 0.1, 0.1, 0.02), Vector3(x + 0.1, tall, 0.07), w.lightened(0.05 * float((i * 3) % 4)))
			_rl_as("wood")
			for r: float in [0.26, 0.6]:
				_vox_box(Vector3(0.02, g.fence_high * r - 0.05, -0.04), Vector3(1.68, g.fence_high * r + 0.05, 0.02), dark)
			_vox_box(Vector3(1.5, g.fence_high * 0.46, -0.1), Vector3(1.6, g.fence_high * 0.56, 0.12), Color(0.92, 0.74, 0.34))
			_dom_flush(leaf, ghost)
			out["leaf"] = leaf
		YD_PATH:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(Vector2i(roundi(at.x), roundi(at.z)))
			for sp: Vector3 in [Vector3(-0.56, -0.58, 0.38), Vector3(0.34, -0.62, 0.3), Vector3(-0.08, 0.02, 0.36), Vector3(-0.68, 0.4, 0.26), Vector3(0.62, 0.22, 0.32), Vector3(0.02, 0.7, 0.28), Vector3(0.7, 0.8, 0.18), Vector3(-0.56, 0.86, 0.15)]:
				var c := Vector2(sp.x + rng.randf_range(-0.05, 0.05), sp.y + rng.randf_range(-0.05, 0.05))
				var y: float = hy.call(c.x, c.y)
				var tone := w.lightened(rng.randf_range(0.02, 0.2))
				if AnimeBuild.on():
					_rl_part(["path", [[Vector3(c.x, y, c.y), sp.z, tone.lerp(_domd().stone_color, 0.6)]]])
					_rl_as("-")
				for ring: Array in [[1.0, 0.05, dark.darkened(0.1)], [0.84, 0.065, tone], [0.5, 0.075, tone.darkened(0.12)], [0.24, 0.085, tone.lightened(0.05)]]:
					var r: float = sp.z * float(ring[0])      # кругляш из трёх полос
					for b: Vector2 in [Vector2(1.0, 0.42), Vector2(0.76, 0.76), Vector2(0.42, 1.0)]:
						_vox_box(Vector3(c.x - r * b.x, y - 0.25, c.y - r * b.y), Vector3(c.x + r * b.x, y + float(ring[1]), c.y + r * b.y), ring[2])
			_dom_flush(root, ghost)
		YD_LAMP:
			_vox_box(Vector3(-0.17, -0.3, -0.17), Vector3(0.17, 0.12, 0.17), dark.darkened(0.15))
			_vox_box(Vector3(-0.07, 0.12, -0.07), Vector3(0.07, 1.75, 0.07), dark)
			_vox_box(Vector3(-0.05, 1.6, -0.05), Vector3(0.05, 1.7, 0.42), dark)
			_vox_box(Vector3(-0.11, 1.75, -0.11), Vector3(0.11, 1.83, 0.11), w.lightened(0.12))
			_vox_box(Vector3(-0.02, 1.5, 0.32), Vector3(0.02, 1.6, 0.36), Color(0.2, 0.18, 0.2))
			_vox_box(Vector3(-0.15, 1.42, 0.19), Vector3(0.15, 1.5, 0.49), Color(0.25, 0.22, 0.24))
			_vox_box(Vector3(-0.13, 1.1, 0.21), Vector3(0.13, 1.16, 0.47), Color(0.25, 0.22, 0.24))
			for x: float in [-0.12, 0.09]:
				for z: float in [0.22, 0.43]:
					_vox_box(Vector3(x, 1.16, z), Vector3(x + 0.03, 1.42, z + 0.03), Color(0.25, 0.22, 0.24))
			_dom_flush(root, ghost)
			var fl := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.19, 0.25, 0.19)
			var mt := StandardMaterial3D.new()
			mt.albedo_color = _domd().lamp_color
			mt.emission_enabled = true
			mt.emission = _domd().lamp_color
			bm.material = mt
			fl.mesh = bm
			if AnimeBuild.on():
				fl.mesh = AnimeBuild.soft_box(bm.size)
				fl.material_override = mt
			fl.position = Vector3(0, 1.29, 0.34)
			root.add_child(fl)
			out["glow"] = mt
			if not ghost:
				var l := OmniLight3D.new()
				l.light_color = _domd().lamp_color
				l.omni_range = 7.5
				l.light_energy = 0.0
				l.visible = false
				l.position = fl.position + Vector3(0, 0.05, 0)
				l.distance_fade_enabled = true
				l.distance_fade_begin = 45.0
				l.distance_fade_length = 15.0
				root.add_child(l)
				out["lamp"] = l
		YD_BENCH:
			for x: float in [-0.62, 0.62]:
				_vox_box(Vector3(x - 0.07, -0.3, -0.22), Vector3(x + 0.07, 0.4, 0.22), dark)
				_vox_box(Vector3(x - 0.06, 0.4, -0.27), Vector3(x + 0.06, 0.92, -0.19), dark)
			for i in 3:
				_vox_box(Vector3(-0.8, 0.4, -0.24 + 0.17 * float(i)), Vector3(0.8, 0.46, -0.09 + 0.17 * float(i)), w.lightened(0.06 * float(i)))
			for i in 2:
				_vox_box(Vector3(-0.78, 0.58 + 0.2 * float(i), -0.2), Vector3(0.78, 0.73 + 0.2 * float(i), -0.14), w.lightened(0.04 + 0.06 * float(i)))
			_dom_flush(root, ghost)
		YD_SCARE:
			var straw := Color(0.93, 0.78, 0.42)
			var shirt := Color(0.36, 0.5, 0.72)
			if AnimeBuild.on():
				_rl_part(["scarecrow", w, shirt, straw])
				_rl_as("-")
			_vox_box(Vector3(-0.06, -0.4, -0.06), Vector3(0.06, 1.5, 0.06), dark)
			_vox_box(Vector3(-0.72, 1.06, -0.05), Vector3(0.72, 1.16, 0.05), dark)
			_vox_box(Vector3(-0.24, 0.62, -0.15), Vector3(0.24, 1.22, 0.15), shirt)
			_vox_box(Vector3(0.02, 0.7, 0.15), Vector3(0.18, 0.88, 0.17), Color(0.86, 0.4, 0.36))      # заплатка
			for sx: float in [-1.0, 1.0]:
				_vox_box(Vector3(minf(sx * 0.24, sx * 0.58), 1.0, -0.12), Vector3(maxf(sx * 0.24, sx * 0.58), 1.2, 0.12), shirt.darkened(0.08))
				for i in 3:
					_vox_box(Vector3(minf(sx * 0.58, sx * (0.7 + 0.04 * float(i))), 1.02 + 0.06 * float(i), -0.08 + 0.05 * float(i)), Vector3(maxf(sx * 0.58, sx * (0.7 + 0.04 * float(i))), 1.07 + 0.06 * float(i), -0.02 + 0.05 * float(i)), straw)
			for i in 5:
				_vox_box(Vector3(-0.22 + 0.09 * float(i), 0.5 - 0.04 * float(i % 2), -0.1), Vector3(-0.15 + 0.09 * float(i), 0.62, 0.1), straw.darkened(0.06 * float(i % 3)))
			_vox_box(Vector3(-0.19, 1.24, -0.18), Vector3(0.19, 1.6, 0.18), Color(0.95, 0.86, 0.64))
			for x: float in [-0.12, 0.05]:
				_vox_box(Vector3(x, 1.42, 0.18), Vector3(x + 0.07, 1.5, 0.2), Color(0.16, 0.13, 0.14))
			_vox_box(Vector3(-0.08, 1.31, 0.18), Vector3(0.08, 1.34, 0.2), Color(0.75, 0.32, 0.3))
			_vox_box(Vector3(-0.36, 1.6, -0.36), Vector3(0.36, 1.66, 0.36), straw)
			_vox_box(Vector3(-0.2, 1.66, -0.2), Vector3(0.2, 1.72, 0.2), Color(0.8, 0.36, 0.32))
			_vox_box(Vector3(-0.2, 1.72, -0.2), Vector3(0.2, 1.88, 0.2), straw)
			_dom_flush(root, ghost)
	return out

# ───── В МИРЕ ─────

func _surf_stations_build() -> void:
	super()
	_yd_all = []
	_yd_edges = {}
	_yd_yards = []
	_yd_res = []
	_yd_was_on = _yd_on()
	if _yd_was_on:
		for h: Dictionary in _yd_saved():
			_yd_raise(h)
		_yd_find()

# галочку things (config/anime.tres) переключили на ходу: всё, что уже стоит, — в новом виде. swap — форма, иначе только свет
func _things_show(swap: bool) -> void:
	AnimePlant.mat()
	if not swap:
		return
	_rl_swap()                             # растения и постройки из коробок
	_cn_mesh.clear()
	_mine_restyle()
	_lt_mesh.clear()
	_lt_redress(true)
	_log_forms.clear()
	for l: Dictionary in logs:
		if is_instance_valid(l["node"]):
			(l["node"] as Node).queue_free()
			var had := [l["left"], l["given"], l["full"]]
			_log_show(l)
			l["left"] = had[0]
			l["given"] = had[1]
			l["full"] = had[2]
	for b: Dictionary in _gar_all:
		(b["box"] as MeshInstance3D).mesh = _gar_box(b["deep"], bool(b.get("damp", false)))
		b["stage"] = -1
		_gar_show(b)
	for b: Dictionary in _yd_all.duplicate():
		_yd_drop(b)
		_yd_raise(b["h"])
	for n: Node in find_children("*", "Node3D", true, false):
		if n is UmbrellaLook:
			n.set_meta("key", "")

func _yd_raise(h: Dictionary) -> Dictionary:
	var k := int(h["k"])
	var root := Node3D.new()
	root.name = "Yard"
	world_root.add_child(root)
	var b := {"h": h, "root": root, "swing": 0.0}
	b.merge(_yd_build(root, h, false))
	b["at"] = root.position
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).visibility_range_end = 150.0
	if k == YD_FENCE or k == YD_GATE:
		b["edge"] = _yd_edge(h)
		_yd_edges[b["edge"]] = b
	var body := StaticBody3D.new()
	root.add_child(body)
	match k:
		YD_FENCE:
			var y: Array = _yd_ends(b["edge"]).map(func(v: Vector2i) -> float: return _surf_raw(float(v.x) * CELL, float(v.y) * CELL) - root.position.y)
			_dom_solid(body, Vector3(-1.0, minf(y[0], y[1]) - 0.3, -0.08), Vector3(1.0, maxf(y[0], y[1]) * 0.5 + minf(y[0], y[1]) * 0.5 + _gar().fence_high, 0.08))
		YD_LAMP, YD_SCARE:
			_dom_solid(body, Vector3(-0.1, -0.3, -0.1), Vector3(0.1, 1.6, 0.1))
		YD_BENCH:
			_dom_solid(body, Vector3(-0.8, -0.3, -0.27), Vector3(0.8, 0.46, 0.27))
			var it := {"kind": "ybench", "pos": root.position + Vector3(0, 0.6, 0), "node": root}
			b["it"] = it
			interacts.append(it)
		_:
			body.queue_free()
	_yd_all.append(b)
	return b

func _yd_drop(b: Dictionary) -> void:
	if b.has("edge"):
		_yd_edges.erase(b["edge"])
	if b.has("it"):
		interacts.erase(b["it"])
	if is_instance_valid(b["root"]):
		(b["root"] as Node).queue_free()
	_yd_all.erase(b)
	cur_interact = {}

func _lit_grass() -> void:
	if _lit_grass0 == null or _yd_all.is_empty():
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	for b: Dictionary in _yd_all:
		var p := Vector2((b["at"] as Vector3).x, (b["at"] as Vector3).z)
		match int(b["h"]["k"]):
			YD_PATH:
				_lit_press(_lit_grass0, p, 1.15)
			YD_BENCH:
				_lit_press(_lit_grass0, p, 0.8)
	super()
	_lit_grass0 = was

# какие дворы замкнуты: заливка от каждой стороны каждой секции
func _yd_find() -> void:
	_yd_yards = []
	var seen := {}
	for e: Vector3i in _yd_edges:
		for c: Vector2i in _yd_sides(e):
			if seen.has(c) or String(surf_props.get(c, "")) == "home":
				continue
			var cells := {c: true}
			var line: Array[Vector2i] = [c]
			var open := false
			while not line.is_empty():
				var q: Vector2i = line.pop_back()
				for s: Vector2i in HM_SIDES:
					var n := q + s
					if cells.has(n) or _yd_edges.has(_yd_between(q, n)) or String(surf_props.get(n, "")) == "home":
						continue
					cells[n] = true
					line.append(n)
				if cells.size() > _gar().area:
					open = true
					break
			if open:
				continue      # снаружи: seen не трогаем, заливка оборвалась на полпути
			seen.merge(cells)
			var mid := Vector2.ZERO
			for q: Vector2i in cells:
				mid += (Vector2(q) + Vector2.ONE * 0.5) * CELL
			mid /= float(cells.size())
			_yd_yards.append({"cells": cells, "list": cells.keys(), "mid": Vector3(mid.x, _surf_raw(mid.x, mid.y), mid.y)})

func _yd_between(a: Vector2i, b: Vector2i) -> Vector3i:
	return Vector3i(maxi(a.x, b.x), a.y, 1) if a.x != b.x else Vector3i(a.x, maxi(a.y, b.y), 0)

func _yd_in(p: Vector3) -> Dictionary:
	if _yd_yards.is_empty():
		return {}
	var c := _cell_of(p)
	for y: Dictionary in _yd_yards:
		if (y["cells"] as Dictionary).has(c):
			return y
	return {}

# ───── ПОСТАВИТЬ И РАЗОБРАТЬ ─────

func _dom_put() -> void:
	var p := _dom_part
	if p.kind < YD_FENCE:
		super()
		_yd_find()     # новый дом тоже держит двор
		return
	if not _dom_can(p):
		_say("Не хватает материалов", 1.6)
		return
	_dom_pay(p)
	var h: Dictionary = _dom_plan["yd"]
	var at: Vector3 = _dom_plan["o"]
	if p.kind == YD_BED:
		var g := {"x": h["x"], "z": h["z"], "yaw": float(int(h["q"])) * PI * 0.5, "crop": "", "left": 0.0}
		_gar_saved().append(g)
		_surf_wait_all()
		_gar_raise(g)
	else:
		if p.kind == YD_GATE and _yd_edges.has(_yd_edge(h)):
			_yd_unsave(_yd_edges[_yd_edge(h)])
			_dom_refund(_dom_def(YD_FENCE))
		_yd_saved().append(h)
		var had := _yd_yards.size()
		_yd_raise(h)
		if p.kind == YD_FENCE or p.kind == YD_GATE:
			_yd_find()
			if _yd_yards.size() > had:
				Audio.play("tent", at, -2.0, 1.4)
				for f: Dictionary in _fr:
					if is_instance_valid(f["node"]):
						(f["node"] as CreatureLook).cheer = 1.6
	if p.kind in [YD_BED, YD_PATH, YD_BENCH]:
		_lit_grass()
	_burst(at + Vector3(0, 0.3, 0), Color(0.75, 0.62, 0.45), 8, 2.0)
	Audio.play("crate", at, -4.0, 1.1)
	_recalc()
	_dom_store()
	_dom_ghost_key = ""
	_dom_plan = {}
	if _dom_stop_word(p) != "":
		_dom_stop()
	elif not _dom_can(p):
		_dom_stop()
		_say("Материалы кончились", 1.6)
	else:
		_dom_think()

func _yd_unsave(b: Dictionary) -> void:
	for i in _yd_saved().size():
		if is_same(_yd_saved()[i], b["h"]):
			_yd_saved().remove_at(i)
			break
	_yd_drop(b)

# что разбирают: сначала то из двора, на что смотрят, потом дом
func _dom_pick() -> Dictionary:
	if _dom_mode == "undo":
		var fw := _dom_look()
		var pp := player.global_position
		var best := {}
		var bs := -INF
		for b: Dictionary in _yd_all + _gar_all:
			var v := (b["root"] as Node3D).position - pp
			v.y = 0.0
			var sc := fw.dot(v.normalized()) - v.length() * 0.25
			if v.length() < 2.8 and sc > bs and sc > 0.05:
				bs = sc
				best = b
		if not best.is_empty() and _dom_at(pp).is_empty():
			var bed := (best["h"] as Dictionary).has("crop")
			var why := "Сначала собери урожай" if bed and String(best["h"]["crop"]) != "" else ""
			return {"ok": why == "", "why": why, "ydb": best, "kind": YD_BED if bed else int(best["h"]["k"])}
		if _dom_near(6.0).is_empty():
			return {"ok": false, "why": "Подойди к тому, что построено"}
	return super()

func _dom_frame() -> void:
	if not _dom_plan.has("ydb"):
		if _dom_plan.has("b") or is_instance_valid(_dom_mark):
			if not _dom_plan.has("b"):
				_dom_mark.hide()
				return
			super()
		return
	if not is_instance_valid(_dom_mark):
		_dom_plan["b"] = {}
		super()      # создаст рамку
		_dom_plan.erase("b")
	var b: Dictionary = _dom_plan["ydb"]
	var k := int(_dom_plan["kind"])
	var s: Vector3 = {YD_FENCE: Vector3(2.1, 1.3, 0.35), YD_GATE: Vector3(2.3, 1.6, 0.45), YD_PATH: Vector3(2, 0.2, 2), YD_LAMP: Vector3(0.6, 2, 1), YD_BENCH: Vector3(1.8, 1.1, 0.8), YD_SCARE: Vector3(1.6, 2, 0.8), YD_BED: Vector3(2.1, 0.5, 1.3)}[k]
	(_dom_mark.mesh as BoxMesh).size = s
	(_dom_mark.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.85, 0.45, 0.3) if bool(_dom_plan["ok"]) else Color(1.0, 0.4, 0.3, 0.25)
	_dom_mark.global_transform = (b["root"] as Node3D).global_transform.translated_local(Vector3(0, s.y * 0.5, 0))
	_dom_mark.show()

func _dom_prompt() -> String:
	if _dom_plan.has("ydb") and bool(_dom_plan["ok"]):
		return "[E] Разобрать: %s  ·  [Esc] Закончить" % _dom_def_title(int(_dom_plan["kind"]))
	return super()

func _dom_undo() -> void:
	if not _dom_plan.has("ydb"):
		super()
		_yd_find()
		return
	var b: Dictionary = _dom_plan["ydb"]
	var k := int(_dom_plan["kind"])
	var at := (b["root"] as Node3D).position
	if k == YD_BED:
		_gar_unsave(b)
	else:
		_yd_unsave(b)
		_yd_find()
	_dom_refund(_dom_def(k))
	if k in [YD_BED, YD_PATH, YD_BENCH]:
		_lit_grass()
	_burst(at + Vector3(0, 0.4, 0), Color(0.75, 0.62, 0.45), 10, 2.2)
	Audio.play("crate", at, -6.0, 1.3)
	_dom_plan = {}
	_recalc()
	_dom_store()

func _gar_unsave(b: Dictionary) -> void:
	for i in _gar_saved().size():
		if is_same(_gar_saved()[i], b["h"]):
			_gar_saved().remove_at(i)
			break
	_gar_drop(b)

# ───── ВРАГИ СНАРУЖИ ─────

# забор им не перейти. Кто уже внутри (забор построили вокруг него), выходит свободно
func _night_step(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	mv = super(e, pos, mv)
	if _yd_edges.is_empty() or mv.length_squared() < 0.0000001:
		return mv
	var ahead := mv + mv.normalized() * 0.45
	if not _yd_cross(pos, pos + ahead) or not _yd_in(pos).is_empty():
		return mv
	for q: Vector3 in [Vector3(mv.x, mv.y, 0), Vector3(0, mv.y, mv.z)]:
		if Vector2(q.x, q.z).length() > 0.0001 and not _yd_cross(pos, pos + q + q.normalized() * 0.45):
			return q
	return Vector3(0, mv.y, 0)

func _yd_cross(a: Vector3, b: Vector3) -> bool:
	var p := _cell_of(a)
	var q := _cell_of(b)
	if p == q:
		return false
	if p.x != q.x and p.y != q.y:      # через угол
		var m := Vector2i(q.x, p.y)
		return _yd_edges.has(_yd_between(p, m)) or _yd_edges.has(_yd_between(m, q))
	return _yd_edges.has(_yd_between(p, q))

# во дворе никто не появляется
func _spawn_enemy(pos: Vector3, kind: String, lvl := 0) -> Dictionary:
	var y := _yd_in(pos) if surface else {}
	if not y.is_empty():
		var v := pos - (y["mid"] as Vector3)
		v.y = 0.0
		v = v.normalized() if v.length() > 0.1 else Vector3.FORWARD
		for i in 60:
			pos += v
			if _yd_in(pos).is_empty():
				break
		pos += v * 2.0
		pos.y = _surf_h(pos)
	return super(pos, kind, lvl)

func _ds_safe(p: Vector3, r: float) -> bool:
	return super(p, r) or not _yd_in(p).is_empty() or _yd_scared(p)

func _yd_scared(p: Vector3) -> bool:
	return _yd_all.any(func(b: Dictionary) -> bool:
		return int(b["h"]["k"]) == YD_SCARE and Vector2((b["at"] as Vector3).x - p.x, (b["at"] as Vector3).z - p.z).length() < _gar().scare)

func _ds_havens() -> Array[Vector3]:
	var out := super()
	for b: Dictionary in _yd_all:
		if int(b["h"]["k"]) == YD_SCARE:
			out.append(b["at"])
	return out

# ───── ДРУЗЬЯ ВО ДВОРЕ ─────

# через забор они перемахивают
func _fr_floor(p: Vector3) -> Vector3:
	var g := super(p)
	if _yd_edges.is_empty() or not surface:
		return g
	var c := _cell_of(p)
	for e: Vector3i in [Vector3i(c.x, c.y, 0), Vector3i(c.x, c.y + 1, 0), Vector3i(c.x, c.y, 1), Vector3i(c.x + 1, c.y, 1)]:
		if _yd_edges.has(e) and int(_yd_edges[e]["h"]["k"]) == YD_FENCE:
			var d := absf(p.z - float(e.y) * CELL) if e.z == 0 else absf(p.x - float(e.x) * CELL)
			if d < 0.4:
				g.y += _gar().fence_high + 0.15
				break
	return g

func _fr_live(f: Dictionary, i: int, delta: float) -> void:
	var y := _yd_in(player.global_position) if _gar().free_friends and surface and not driving and not riding and not sitting else {}
	if y.is_empty() or _fr_out(f) or not (f["foe"] as Dictionary).is_empty() or _yd_fight():
		f.erase("yd")
		super(f, i, delta)
		return
	_fr_always(f, delta)
	_yd_roam(f, y, delta)

func _yd_fight() -> bool:
	return enemies.any(func(e: Dictionary) -> bool:
		return bool(e["aggro"]) and float(e["hp"]) > 0.0 and is_instance_valid(e["node"]) and (e["node"] as Node3D).global_position.distance_to(player.global_position) < 12.0)

# куда пойти: свободное место во дворе, не на грядке и не вплотную к забору и другим
func _yd_spot(y: Dictionary, me: Dictionary) -> Vector3:
	for t in 14:
		var c: Vector2i = (y["list"] as Array).pick_random()
		var p := Vector3((float(c.x) + randf_range(0.35, 0.65)) * CELL, 0, (float(c.y) + randf_range(0.35, 0.65)) * CELL)
		p.y = _surf_h(p)
		if not _fr_can(p) or String(surf_props.get(c, "")) in ["tree", "rock"]:
			continue
		if _yd_crowd(p, me):
			continue
		return p
	return Vector3.INF

func _yd_crowd(p: Vector3, me: Dictionary) -> bool:
	for b: Dictionary in _gar_all:
		if (b["root"] as Node3D).position.distance_to(p) < 1.7:
			return true
	for b: Dictionary in _yd_all:
		if int(b["h"]["k"]) > YD_PATH and (b["at"] as Vector3).distance_to(p) < 1.1:
			return true
	for f: Dictionary in _fr + _yd_res:
		if not is_same(f, me) and f.has("yd") and (f["yd"]["to"] as Vector3).distance_to(p) < 1.6:
			return true
	return false

func _yd_roam(f: Dictionary, y: Dictionary, delta: float) -> void:
	var lk: CreatureLook = f["node"]
	var pp := player.global_position
	if not f.has("yd"):
		f["yd"] = {"do": "rest", "to": lk.position, "t": randf_range(0.2, 2.5), "help": randf_range(8.0, 25.0)}
	var s: Dictionary = f["yd"]
	var night := _is_night()
	s["t"] = float(s["t"]) - delta
	s["help"] = float(s["help"]) - delta
	lk.doze = move_toward(lk.doze, 1.0 if String(s["do"]) == "sleep" else 0.0, delta * 0.5)
	match String(s["do"]):
		"go", "bed", "gift":
			if String(s["do"]) == "gift":      # к герою, где бы он ни был во дворе
				var v := lk.position - pp
				v.y = 0.0
				s["to"] = pp + (v.normalized() if v.length() > 0.1 else Vector3.RIGHT) * (1.0 + _fr_wide(f))
			lk.eat = 0.0
			var near := Vector2(lk.position.x - (s["to"] as Vector3).x, lk.position.z - (s["to"] as Vector3).z).length() < 0.35
			if not near and float(s["t"]) > 0.0 and float(f["stuck"]) < 1.5:
				_fr_go(f, s["to"], 5.0 if String(s["do"]) == "gift" else 2.2, delta)
				return
			f["stuck"] = 0.0
			f["vel"] = Vector3.ZERO
			if near and String(s["do"]) == "bed":
				_yd_friend_waters(f, s["b"])
			elif near and String(s["do"]) == "gift":
				_yd_give(f)
			s["do"] = "rest"
			s["t"] = randf_range(4.0, 11.0)
			s["mood"] = randi() % 4
			if not near:
				s["to"] = lk.position
		"sleep":
			lk.eat = 0.0
			lk.step(delta, 0.0)
			if not night:
				s["do"] = "rest"
				s["t"] = randf_range(0.5, 4.0)
		_:
			var close := lk.position.distance_to(pp) < 4.0
			var face := atan2(-(pp.x - lk.position.x), -(pp.z - lk.position.z))
			var mood := int(s.get("mood", 0))
			lk.eat = 1.0 if mood < 2 and f["def"].hover <= 0.0 and fmod(float(s["t"]), 5.0) > 1.6 else 0.0
			lk.look_yaw = angle_difference(lk.rotation.y, face) if close and lk.eat == 0.0 else 0.0
			if mood == 2 and not night and float(s["t"]) < 2.0 and not bool(s.get("hop", false)):
				s["hop"] = true
				lk.cheer = 0.9
			lk.step(delta, 0.0)
			if float(s["t"]) > 0.0:
				return
			s["hop"] = false
			if not night and close and float(_yd_gift.get(f["id"], 1.0)) <= 0.0 and _gar().gifts:
				s["do"] = "gift"
				s["t"] = 12.0
				return
			if _gar().help and not night and float(s["help"]) <= 0.0:
				s["help"] = randf_range(25.0, 50.0)
				var b := _yd_dry(y)
				if not b.is_empty():
					var side := (b["root"] as Node3D).global_basis.z * (GAR_SIZE.y * 0.5 + 0.35 + _fr_wide(f))
					var at := (b["root"] as Node3D).position
					s["b"] = b
					s["do"] = "bed"
					s["to"] = at + side if (at + side).distance_to(lk.position) < (at - side).distance_to(lk.position) else at - side
					s["t"] = 20.0
					return
			var to := _yd_spot(y, f)
			if night and randf() < 0.6 or to == Vector3.INF:
				s["do"] = "sleep" if night else "rest"
				s["t"] = 5.0
				return
			s["do"] = "go"
			s["to"] = to
			s["t"] = 18.0

# растущая сухая грядка во дворе, которую ещё никто не взял
func _yd_dry(y: Dictionary) -> Dictionary:
	var a := _gar_all.filter(func(b: Dictionary) -> bool:
		if not _yd_thirsty(b) or not (y["cells"] as Dictionary).has(_cell_of((b["root"] as Node3D).position)):
			return false
		return not (_fr + _yd_res).any(func(f: Dictionary) -> bool: return f.has("yd") and String(f["yd"]["do"]) == "bed" and is_same(f["yd"].get("b"), b)))
	return a.pick_random() if not a.is_empty() else {}

func _yd_friend_waters(f: Dictionary, b: Dictionary) -> void:
	if not is_instance_valid(b["root"]) or String(b["h"]["crop"]) == "":
		return
	var lk: CreatureLook = f["node"]
	var v := (b["root"] as Node3D).position - lk.position
	lk.rotation.y = atan2(-v.x, -v.z)
	lk.cheer = 0.8
	_yd_water(b)

func _yd_water(b: Dictionary) -> void:
	b["h"]["wet"] = _gar().water_minutes
	var p := (b["root"] as Node3D).position
	for i in 4:
		_burst(p + (b["root"] as Node3D).global_basis.x * (-0.75 + 0.5 * float(i)) + Vector3(0, 0.7, 0), Color(0.55, 0.8, 1.0), 5, 1.2)
	Audio.play("gather", p, -8.0, 1.5)
	_gar_show(b)

# подарок: то, что он сам любит, семена или полено
func _yd_give(f: Dictionary) -> void:
	_yd_gift[f["id"]] = _gar().gift_minutes * 60.0
	var pool: Array = (f["def"] as CreatureDef).likes.filter(func(id: String) -> bool: return _materials().has(id))
	pool.append("wood")
	if _gar_on():
		for c: CropDef in _gar_crops():
			pool.append(c.seed)
	var id: String = pool.pick_random()
	var lk: CreatureLook = f["node"]
	var v := player.global_position - lk.position
	lk.rotation.y = atan2(-v.x, -v.z)
	lk.cheer = 1.6
	_popup(lk.position + Vector3(0, lk.top + 0.3, 0), "♥", Color(1.0, 0.6, 0.7))
	_cr_cry(f["def"], lk.position, -5.0, 1.2)
	_drop_item(lk.position + v * 0.45, _mat_item(id))
	_log("%s приносит: %s" % [_cr_name(f["id"]), _mat_title(id).to_lower()], Color(1.0, 0.85, 0.85))

# ── кто остался дома ──

func _yd_home_ids() -> Array:
	if not _gar().live_here or not _crd().enabled or _yd_yards.is_empty():
		return []
	var busy := _fr_ids().duplicate()
	for h: Dictionary in _dom_saved():
		for it: Dictionary in h["items"]:
			if it.has("fr"):
				busy.append(String(it["fr"]))
	return cr_book.keys().filter(func(id: String) -> bool: return _cr_friend(id) and not busy.has(id) and _cr_def(id) != null).slice(0, _gar().live_most)

func _yd_big() -> Dictionary:
	var best := {}
	for y: Dictionary in _yd_yards:
		if best.is_empty() or (y["list"] as Array).size() > (best["list"] as Array).size():
			best = y
	return best

func _yd_res_tick(delta: float) -> void:
	_yd_res_t -= delta
	if _yd_res_t <= 0.0:
		_yd_res_t = 0.5
		var y := _yd_big()
		var want: Array = _yd_home_ids() if not y.is_empty() and surface and (y["mid"] as Vector3).distance_to(player.global_position) < 70.0 else []
		for i in range(_yd_res.size() - 1, -1, -1):
			var f: Dictionary = _yd_res[i]
			if not is_instance_valid(f["node"]):
				_yd_res.remove_at(i)
			elif not want.has(f["id"]) or f["def"] != _fr_form(f["id"]):
				(f["node"] as Node).queue_free()
				_yd_res.remove_at(i)
		for id: String in want:
			if _yd_res.any(func(f: Dictionary) -> bool: return f["id"] == id):
				continue
			var at := _yd_spot(y, {})
			if at == Vector3.INF or not is_instance_valid(_fr_root):
				continue
			_fr_add(id, at, randf() * TAU)
			_yd_res.append(_fr.pop_back())
			break      # по одному за раз: без рывка
	if _yd_res.is_empty() or delta <= 0.0:
		return
	var big := _yd_big()
	if big.is_empty():
		return
	for f: Dictionary in _yd_res:
		if is_instance_valid(f["node"]):
			_fr_always(f, delta)
			_yd_roam(f, big, delta)

func _gar_eaters() -> Array:
	return super() + _yd_res

# ───── E: ПОЛИТЬ, СЕСТЬ, ПОГЛАДИТЬ ─────

func _yd_thirsty(b: Dictionary) -> bool:
	return String(b["h"]["crop"]) != "" and not _gar_ripe(b) and float(b["h"].get("wet", 0.0)) <= 0.0

func _find_interact() -> Dictionary:
	var best := super()
	if sitting and String(best.get("kind", "")) == "ybench":
		return {}
	if best.is_empty() and not driving and not riding and not swimming and _cr_still >= 0.6:
		for f: Dictionary in _yd_res:
			if is_instance_valid(f["node"]) and float(f["pet_t"]) <= 0.0 and (f["node"] as Node3D).position.distance_to(player.global_position - Vector3(0, 0.9, 0)) < 2.7:
				return {"kind": "friend", "f": f, "pos": (f["node"] as Node3D).position}
	return best

func _interact_text(it: Dictionary) -> String:
	match String(it["kind"]):
		"ybench":
			return "[E] Сесть"
		"gbed":
			if _yd_thirsty(it["bed"]) and _mat_count(YD_CAN) > 0:
				return "[E] Полить: %s" % _mat_title(_gar_crop(String(it["bed"]["h"]["crop"])).crop).to_lower()
			elif String(it["bed"]["h"]["crop"]) == "" and _gar_seed() == null:
				return "Грядка ждёт семян"
	return super(it)

func _interact() -> void:
	match String(cur_interact.get("kind", "")):
		"ybench":
			_yd_sit(cur_interact["node"])
			return
		"gbed":
			var b: Dictionary = cur_interact["bed"]
			if _yd_thirsty(b) and _mat_count(YD_CAN) > 0:
				_yd_water(b)
				swing_t = 0.35
				cur_interact = {}
				_hero_save()
				return
			if String(b["h"]["crop"]) == "" and _gar_seed() == null:
				return      # разбирают там же, где строят
	super()

func _yd_sit(n: Node3D) -> void:
	if sitting:
		return
	player.global_position = n.global_transform * Vector3(0, 0.46 + 0.92, 0.0)
	player.velocity = Vector3.ZERO
	player.rotation.y = n.rotation.y + PI
	orb_yaw = player.rotation.y
	cur_interact = {}
	sitting = true
	sit_idle = 0.0
	sit_mouse = false
	sit_pitch0 = orb_pitch

func _attack() -> void:
	if _gar_hand() != YD_CAN or driving or riding or _dom_mode != "" or attack_cd > 0.0 or blocking:
		super()
		return
	attack_cd = 0.5
	swing_t = 0.35
	var best := {}
	var bd := 3.0
	for b: Dictionary in _gar_all:
		var d := (b["root"] as Node3D).position.distance_to(player.global_position - Vector3(0, 0.9, 0))
		if d < bd:
			bd = d
			best = b
	if not best.is_empty() and String(best["h"]["crop"]) != "":
		_yd_water(best)
		_hero_save()
	else:
		_burst(player.global_position + _look_flat() * 1.1 - Vector3(0, 0.3, 0), Color(0.55, 0.8, 1.0), 8, 1.4)

func _recipe_on(r: RecipeDef) -> bool:
	return super(r) and (r.gives != 10 or r.item != YD_CAN or _gar().enabled)

# ───── ВРЕМЯ ─────

func _gar_pass(minutes: float) -> void:
	if _wx_active() and _wx_f("rain", 0.0) > 0.2 and surface:
		for h: Dictionary in _gar_saved():
			h["wet"] = maxf(float(h.get("wet", 0.0)), 1.0)
	super(minutes)

func _car_frame(delta: float) -> void:
	super(delta)
	if Game.menu_bg or player == null or not world_on or not is_instance_valid(world_root):
		return
	if surface and _yd_was_on != _yd_on() and (scr == "play" or scr == "lab"):
		_yd_rebuild()
	if not surface:
		return
	var night := _is_night()
	var pp := player.global_position
	for b: Dictionary in _yd_all:
		if b.has("lamp"):
			var l: OmniLight3D = b["lamp"]
			l.light_energy = move_toward(l.light_energy, _gar().lamp if night else 0.0, delta)
			l.visible = l.light_energy > 0.01
			(b["glow"] as StandardMaterial3D).emission_energy_multiplier = 0.4 + l.light_energy * 1.4
		elif b.has("leaf"):
			var m: Vector3 = b["at"]
			var open := Vector2(pp.x - m.x, pp.z - m.z).length() < 2.0 and absf(pp.y - m.y) < 3.0
			if open and float(b["swing"]) == 0.0:      # от себя
				b["way"] = 1.0 if (b["root"] as Node3D).to_local(pp).z > 0.0 else -1.0
			b["swing"] = move_toward(float(b["swing"]), 1.0 if open else 0.0, delta * 3.0)
			(b["leaf"] as Node3D).rotation.y = float(b.get("way", 1.0)) * 1.75 * smoothstep(0.0, 1.0, float(b["swing"]))
	if scr != "play":
		return
	for f: Dictionary in _fr + _yd_res:
		_yd_gift[f["id"]] = float(_yd_gift.get(f["id"], 90.0)) - delta
	_yd_res_tick(_cr_dt)

func _yd_rebuild() -> void:
	_yd_was_on = _yd_on()
	_dom_stop()
	for b: Dictionary in _yd_all.duplicate():
		_yd_drop(b)
	if _yd_was_on:
		for h: Dictionary in _yd_saved():
			_yd_raise(h)
	_yd_find()
	_lit_grass()

func _gar_hot(delta: float) -> void:
	var was := _gar_d
	super(delta)
	if was != null and _gar_d == null:      # настройки перечитаны: цвета, высота
		_yd_was_on = not _yd_on()

func _prog_save(h: Dictionary) -> void:
	super(h)
	(h["friends"] as Dictionary)["gift"] = _yd_gift.duplicate()

func _prog_load(h: Dictionary) -> void:
	super(h)
	var s: Variant = (h["friends"] as Dictionary).get("gift") if h.get("friends") is Dictionary else null
	_yd_gift = (s as Dictionary).duplicate() if s is Dictionary else {}
