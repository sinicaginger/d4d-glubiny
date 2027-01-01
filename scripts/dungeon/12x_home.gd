extends "res://scripts/dungeon/12w_realms.gd"
# СВОЙ ДОМ: игрок ставит готовый домик из добытых материалов, пристраивает комнаты и обставляет их.
# Настройки — config/home.tres (HomeDef), что строят и из чего — config/home_parts (HomePartDef).
# Дом — это комнаты 3×3 клетки, стоящие по сетке мира. Земля под ним не меняется: перепад закрывает каменный фундамент.
# Хранится в мире, sv["homes"]: [{cell: [x, y], door: [комната, сторона], rooms: [[x, y]…], items: [{k, x, z, q, inv | it | fr}]}],
# x и z — метры от угла первой комнаты, q — четверть оборота. Высота пола не хранится: она выходит из земли.
# Дом ИЗ ЧАСТЕЙ (галочка by_parts) хранится там же, но вместо door и rooms у него: tiles: [[x, y]…] — плиты пола по клетке,
# walls: [[x, y, 0 — северный край плиты | 1 — западный, вид: 7 стена, 8 с окном, 9 с дверью]…], roof: [[x, y]…].
# Оба вида живут в мире рядом. Начатые заготовки (из полена выходит несколько частей) — sv["home_left"].

const HM_FILE := "res://config/home.tres"
const HM_DIR := "res://config/home_parts/"
const HM_TAB := 10                # номер вкладки в окне крафта (0–2 заняты)
const HM_N := 3                   # сторона комнаты, клеток
const HM_R := 6.0                 # она же, м
const HM_T := 0.15                # полтолщины стены
const HM_DOOR := 0.75             # полширины двери
const HM_ARCH := 1.5              # полширины прохода между комнатами
const HM_UP := 0.15               # пол выше самой высокой точки земли под домом
const HM_PIECES := [6, 7, 8, 9, 10]   # из чего складывают дом из частей: пол, стена, с окном, с дверью, крыша
const HM_SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const HM_SIZE := {2: Vector2(1.15, 2.15), 3: Vector2(1.0, 0.65), 4: Vector2(0.75, 0.75), 5: Vector2(1.2, 1.2)}   # мебель: ширина и глубина

var _dom_d: HomeDef = null
var _dom_parts_a: Array = []
var _dom_all: Array[Dictionary] = []   # построенные: {h — запись в мире, root, o — угол на высоте пола, rects, lamps, doors, its, nests, R — сторона комнаты или плиты, lines, top}
var _dom_mode := ""                # "" · place · move · undo
var _dom_part: HomePartDef = null
var _dom_from: Dictionary = {}     # что переставляют: {b, i}
var _dom_ghost: Node3D = null
var _dom_ghost_key := ""
var _dom_plan := {}                # куда встанет: {ok, why, …}
var _dom_mark: MeshInstance3D = null   # рамка вокруг того, что разбирают или берут
var _dom_mute := false             # кнопку мыши ещё не отпустили: это не удар
var _dom_was_on := false
var _dom_hot_t := 0.0
var _dom_md := ""
var _dom_sleeping := false
var _dom_slept := false            # последний раз герой спал дома
var _dom_bed: Array = []           # где: клетка дома и место кровати
var _dom_mats: Array[StandardMaterial3D] = []
var hchest_ui: Control = null
var _dom_chest: Dictionary = {}

func _domd() -> HomeDef:
	if _dom_d == null:
		_dom_d = load(HM_FILE) as HomeDef if ResourceLoader.exists(HM_FILE) else HomeDef.new()
	return _dom_d

func _dom_parts() -> Array:
	if _dom_parts_a.is_empty():
		_dom_parts_a = _dir_res(HM_DIR).filter(func(r: Resource) -> bool: return r is HomePartDef)
	var skip := [0, 1] if _domd().by_parts else HM_PIECES
	return _dom_parts_a.filter(func(p: HomePartDef) -> bool: return p.enabled and not skip.has(p.kind))

func _dom_on() -> bool:
	return world_on and _domd().enabled and try_biome == null and not Game.nature_only()

# есть ли что строить: дом или хотя бы двор (12z9e_yard.gd)
func _dom_tab_on() -> bool:
	return _dom_on()

func _dom_saved() -> Array:
	if not sv.get("homes") is Array:
		sv["homes"] = []
	return sv["homes"]

func _dom_def(kind: int) -> HomePartDef:
	if _dom_parts_a.is_empty():
		_dom_parts()
	for p: HomePartDef in _dom_parts_a:
		if p.kind == kind:
			return p
	return null

# ───── ГДЕ ЧТО ─────

func _dom_o(b: Dictionary) -> Vector3:
	return b["o"]

func _dom_rect(o: Vector3, r: Vector2i, R := HM_R) -> Rect2:
	return Rect2(o.x + float(r.x) * R, o.z + float(r.y) * R, R, R)

# комнаты готового дома или плиты пола дома из частей
func _dom_rooms(h: Dictionary) -> Array[Vector2i]:
	return _dom_cells(h["tiles"] if h.has("tiles") else h["rooms"])

func _dom_cells(a: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r: Array in a:
		out.append(Vector2i(int(r[0]), int(r[1])))
	return out

func _dom_unit(h: Dictionary) -> float:
	return CELL if h.has("tiles") else HM_R

# дом, в котором точка p. {} — не в доме
func _dom_at(p: Vector3) -> Dictionary:
	for b: Dictionary in _dom_all:
		for r: Rect2 in b["rects"]:
			if r.has_point(Vector2(p.x, p.z)):
				return b
	return {}

func _dom_room_at(b: Dictionary, p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - _dom_o(b).x) / float(b["R"])), floori((p.z - _dom_o(b).z) / float(b["R"])))

func _dom_ground(r: Rect2) -> Vector2:   # самая низкая и самая высокая земля
	var lo := INF
	var hi := -INF
	var n := 12 if r.size.x > CELL else 4
	for j in n + 1:
		for i in n + 1:
			var y := _surf_raw(r.position.x + r.size.x * float(i) / float(n), r.position.y + r.size.y * float(j) / float(n))
			lo = minf(lo, y)
			hi = maxf(hi, y)
	return Vector2(lo, hi)

func _dom_mid(o: Vector3, r: Vector2i, R := HM_R) -> Vector3:
	return o + Vector3((float(r.x) + 0.5) * R, 0.0, (float(r.y) + 0.5) * R)

# точка двери снаружи
func _dom_porch(o: Vector3, door: Array, far: float, R := HM_R) -> Vector3:
	var d: Vector2i = HM_SIDES[int(door[2])]
	return _dom_mid(o, Vector2i(int(door[0]), int(door[1])), R) + Vector3(float(d.x), 0.0, float(d.y)) * (R * 0.5 + far)

func _dom_look() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _face_yaw()) if _orbit_on() else _look_flat()

# пол дома вместо земли под ним: по нему ходят друзья и лежат вещи
func _dom_floor(x: float, z: float) -> float:
	for b: Dictionary in _dom_all:
		for r: Rect2 in b["rects"]:
			if r.has_point(Vector2(x, z)):
				return _dom_o(b).y
	return -INF

func _surf_h(p: Vector3) -> float:
	return super(p) if _dom_all.is_empty() else maxf(super(p), _dom_floor(p.x, p.z))

func _bird_ground(p: Vector3) -> Vector3:
	var g := super(p)
	if not _dom_all.is_empty():
		g.y = maxf(g.y, _dom_floor(p.x, p.z))
	return g

# друзья проходят в дверь, а не сквозь стены
func _fr_can(p: Vector3) -> bool:
	return super(p) and (_dom_all.is_empty() or not _dom_in_wall(p))

func _dom_in_wall(p: Vector3) -> bool:
	for b: Dictionary in _dom_all:
		var l := Vector2(p.x - _dom_o(b).x, p.z - _dom_o(b).z)
		if not (b["box"] as Rect2).grow(1.0).has_point(l):
			continue
		for w: Array in b["walls"]:
			if (w[0] as Rect2).grow(0.2).has_point(l):
				return true
	return false

# враги, что появились бы внутри, появляются снаружи
func _spawn_enemy(pos: Vector3, kind: String, lvl := 0) -> Dictionary:
	if not _dom_all.is_empty():
		pos = _dom_out(pos)
	return super(pos, kind, lvl)

func _dom_out(p: Vector3) -> Vector3:
	var b := _dom_at(p)
	if b.is_empty():
		return p
	var bx: Rect2 = b["box"]
	var c := _dom_o(b) + Vector3(bx.get_center().x, 0.0, bx.get_center().y)
	var v := Vector3(p.x - c.x, 0.0, p.z - c.z)
	v = v.normalized() if v.length() > 0.1 else Vector3.FORWARD
	var q := c + v * (bx.size.length() * 0.5 + 2.0)
	return Vector3(q.x, _surf_raw(q.x, q.z), q.z)

# ───── МИР ПОСТРОЕН: ДОМА НА МЕСТАХ ─────

func _surf_stations_build() -> void:
	super()
	_dom_stop()
	_dom_all = []
	_dom_chest = {}
	_dom_was_on = _dom_on()
	_dom_was_roof = _domd().roof_shelter
	if _dom_was_on:
		for h: Dictionary in _dom_saved():
			_dom_all.append(_dom_raise(h))
		_dom_purge()

func _wk_things_back() -> void:
	super()
	_dom_purge()

# внутри дома ничего не растёт и не лежит с начала мира
func _dom_purge() -> void:
	if _dom_all.is_empty():
		return
	interacts = interacts.filter(func(it: Dictionary) -> bool:
		if String(it["kind"]) != "plant" or _dom_at(it["pos"]).is_empty():
			return true
		it["used"] = true
		if is_instance_valid(it.get("node")):
			(it["node"] as Node).queue_free()
		return false)
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]) and not _dom_at((e["node"] as Node3D).global_position).is_empty():
			(e["node"] as Node3D).global_position = _dom_out((e["node"] as Node3D).global_position)

# трава под полом: карту травы пересобирает 12l_litter.gd
func _lit_grass() -> void:
	if _lit_grass0 == null or _dom_all.is_empty():
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	for b: Dictionary in _dom_all:
		for r: Rect2 in b["rects"]:
			_lit_grass0.fill_rect(Rect2i(Vector2i((r.position / HM_RES).floor()), Vector2i((r.size / HM_RES).ceil()) + Vector2i.ONE), Color.WHITE)
		for dr: Array in b["doors"]:
			if bool(dr[3]):
				var p := _dom_porch(b["o"], dr, 0.8, b["R"])
				_lit_press(_lit_grass0, Vector2(p.x, p.z), 0.9)
	super()
	_lit_grass0 = was

# дом из записи h: узлы, столкновения, клетки, знак на карте. Землю вокруг перерисовывает _dom_land
func _dom_raise(h: Dictionary) -> Dictionary:
	var c := Vector2i(int(h["cell"][0]), int(h["cell"][1]))
	var o := Vector3(float(c.x) * CELL, 0.0, float(c.y) * CELL)
	var rooms := _dom_rooms(h)
	var R := _dom_unit(h)
	var nn := roundi(R / CELL)
	var lo := INF
	var hi := -INF
	var box := Rect2(Vector2(rooms[0]) * R, Vector2.ONE * R)
	for r: Vector2i in rooms:
		var g := _dom_ground(_dom_rect(o, r, R))
		lo = minf(lo, g.x)
		hi = maxf(hi, g.y)
		box = box.merge(Rect2(Vector2(r) * R, Vector2.ONE * R))
		for y in nn:
			for x in nn:
				var n := c + r * nn + Vector2i(x, y)
				if pool_map.size() > 0 and pool_map[_idx(n.x, n.y)] == 1:
					hi = maxf(hi, float(liquid_lvl.get(n, hi)))   # землю пересоздали, и тут теперь вода
				surf_props[n] = "home"
				if _dom_shuts(h, r):
					nomob_cells[n] = true
	var rects := _dom_rects(o, rooms, R)
	var mc := _cell_of(_dom_mid(o, rooms[0], R))
	o.y = hi + HM_UP
	var b := {"h": h, "o": o, "R": R, "rects": rects, "box": box, "lo": lo, "hi": hi, "deep": o.y - lo + 0.4, "lamps": [], "its": [], "nests": [], "mark": mc}
	b["walls"] = _dom_walls(h)
	b["doors"] = _dom_doors(b["walls"], rooms)
	var root := StaticBody3D.new()
	root.name = "Home"
	root.position = o
	world_root.add_child(root)
	b["root"] = root
	_dom_shell(root, b, false)
	_dom_rain(b)
	for i in (h["items"] as Array).size():
		_dom_item_show(b, h["items"][i])
	for r: Rect2 in rects:
		_surf_cut.append(r)
	surf_marks.append({"cell": mc, "kind": "home"})
	return b

# площадь дома прямоугольниками: плиты одного ряда — одним куском
func _dom_rects(o: Vector3, rooms: Array[Vector2i], R: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r: Vector2i in rooms:
		if R < HM_R and rooms.has(r + Vector2i.LEFT):
			continue
		var q := _dom_rect(o, r, R)
		var n := 1
		while R < HM_R and rooms.has(r + Vector2i(n, 0)):
			n += 1
		q.size.x = R * float(n)
		out.append(q)
	return out

func _dom_drop(b: Dictionary) -> void:
	_surf_wait_all()   # потоки читают _surf_cut
	_surf_cut = _surf_cut.filter(func(r: Rect2) -> bool: return not (b["rects"] as Array).has(r))
	for r: Rect2 in b["rects"]:
		var c := Vector2i(floori(r.position.x / CELL + 0.01), floori(r.position.y / CELL + 0.01))
		for y in roundi(r.size.y / CELL):
			for x in roundi(r.size.x / CELL):
				surf_props.erase(c + Vector2i(x, y))
				nomob_cells.erase(c + Vector2i(x, y))
	var mc: Vector2i = b["mark"]
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return String(m["kind"]) != "home" or m["cell"] != mc)
	interacts = interacts.filter(func(it: Dictionary) -> bool: return not it.has("hm") or not is_same(it["hm"], b))
	cur_interact = {}
	if is_instance_valid(b["root"]):
		(b["root"] as Node).queue_free()
	_dom_all.erase(b)

# дом поменялся: собрать заново и перерисовать землю под ним
# land = false — пол прежний, землю не трогать
func _dom_redo(h: Dictionary, also: Array[Rect2] = [], land := true) -> Dictionary:
	_surf_wait_all()
	for b: Dictionary in _dom_all.duplicate():
		if is_same(b["h"], h):
			also.append_array(b["rects"])
			_dom_drop(b)
	var b := {}
	if _dom_saved().any(func(x: Dictionary) -> bool: return is_same(x, h)):
		b = _dom_raise(h)
		_dom_all.append(b)
		also.append_array(b["rects"])
		_dom_purge()
	if land:
		_dom_land(also)
	else:
		_near_n = -1
	return b

func _dom_land(rects: Array[Rect2]) -> void:
	_lit_grass()
	var seen := {}
	for r: Rect2 in rects:
		for x: float in [r.position.x - 0.6, r.end.x + 0.6]:
			for z: float in [r.position.y - 0.6, r.end.y + 0.6]:
				var k := Vector2i(floori(x / (CELL * 8.0)), floori(z / (CELL * 8.0))) * 8
				if not seen.has(k) and surf_lod.has(k):
					_make_chunk_surf(k)
				seen[k] = true
	_surf_recheck()
	_near_n = -1   # что рядом — пересчитать сразу

func _dom_store() -> void:
	_hero_save()

# ───── ВИД ДОМА ─────

# стены: [прямоугольник от угла дома, сторона, что: 0 — глухая, 1 — с дверью, 2 — проход в другую комнату (по кускам),
# комната, от и до вдоль стены, окна: середина и полуширина]
func _dom_walls(h: Dictionary) -> Array:
	if h.has("tiles"):
		return _dom_part_walls(h)
	var rooms := _dom_rooms(h)
	var out: Array = []
	var dr: Array = h["door"]
	for r: Vector2i in rooms:
		for s in 4:
			var kind := 0
			if rooms.has(r + HM_SIDES[s]):
				if s == 0 or s == 3:
					continue   # общую стену строит сосед
				kind = 2
			elif int(dr[0]) == r.x and int(dr[1]) == r.y and int(dr[2]) == s:
				kind = 1
			var hole := [0.0, HM_DOOR, HM_ARCH][kind] as float
			if hole > 0.0:
				out.append([_dom_span(r, s, 0.0, HM_R * 0.5 - hole), s, kind, r, 0.0, HM_R * 0.5 - hole, [Vector2((HM_R * 0.5 - hole) * 0.5, 0.42)] if kind == 1 else []])
				out.append([_dom_span(r, s, HM_R * 0.5 + hole, HM_R), s, kind, r, HM_R * 0.5 + hole, HM_R, [Vector2((HM_R * 1.5 + hole) * 0.5, 0.42)] if kind == 1 else []])
			else:
				out.append([_dom_span(r, s, 0.0, HM_R), s, 0, r, 0.0, HM_R, [Vector2(1.7, 0.5), Vector2(4.3, 0.5)]])
	return out

func _dom_part_walls(h: Dictionary) -> Array:
	var tiles := _dom_rooms(h)
	var out: Array = []
	for w: Array in h["walls"]:
		var r := Vector2i(int(w[0]), int(w[1]))
		var s := 0 if int(w[2]) == 0 else 3
		if not tiles.has(r):   # пол с другой стороны: наружу смотрит эта
			r += HM_SIDES[s]
			s = (s + 2) % 4
		var m := CELL * 0.5
		if int(w[3]) == 9:
			out.append([_dom_span(r, s, 0.0, m - HM_DOOR, HM_T, CELL), s, 1, r, 0.0, m - HM_DOOR, []])
			out.append([_dom_span(r, s, m + HM_DOOR, CELL, HM_T, CELL), s, 1, r, m + HM_DOOR, CELL, []])
		else:
			out.append([_dom_span(r, s, 0.0, CELL, HM_T, CELL), s, 0, r, 0.0, CELL, [Vector2(m, 0.5)] if int(w[3]) == 8 else []])
	return out

# двери: [комната x, y, сторона, наружу ли]
func _dom_doors(walls: Array, rooms: Array[Vector2i]) -> Array:
	var out: Array = []
	for w: Array in walls:
		if int(w[2]) == 1 and float(w[4]) == 0.0:
			out.append([w[3].x, w[3].y, w[1], not rooms.has((w[3] as Vector2i) + HM_SIDES[int(w[1])])])
	return out

func _dom_span(r: Vector2i, s: int, a: float, b: float, t := HM_T, R := HM_R) -> Rect2:
	var x := float(r.x) * R
	var z := float(r.y) * R
	match s:
		0: return Rect2(x + a, z - t, b - a, t * 2.0)
		2: return Rect2(x + a, z + R - t, b - a, t * 2.0)
		1: return Rect2(x + R - t, z + a, t * 2.0, b - a)
	return Rect2(x - t, z + a, t * 2.0, b - a)

func _dom_bx(q: Rect2, y0: float, y1: float, col: Color, out := 0.0, below := false) -> void:   # below — видно и снизу
	if below:
		_dom_beam(Vector3(q.position.x, y0, q.position.y), Vector3(q.end.x, y1, q.end.y), col)
		return
	_vox_box(Vector3(q.position.x - out, y0, q.position.y - out), Vector3(q.end.x + out, y1, q.end.y + out), col)

func _dom_solid(root: Node3D, mn: Vector3, mx: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = mx - mn
	cs.shape = sh
	cs.position = (mn + mx) * 0.5
	root.add_child(cs)

# сдать собранное: кубики или настоящие доски (config/real_look.tres)
func _dom_flush(root: Node3D, ghost := false) -> void:
	var parts := _rl_parts
	_rl_parts = []
	var mi := _vox_flush(root)
	if mi != null and AnimeBuild.on() and _domd().look == 1:
		mi.mesh = AnimeBuild.make(parts, rl_kit)
	elif mi != null and not ghost and _rl_buildings_real():
		mi.visible = false
		root.add_child(RealBuild.build(parts, rl_kit))

# Дом собран слоями, чтобы камера видела комнату: низ, стены по линиям и верх — отдельными узлами (_dom_see)
func _dom_shell(root: Node3D, b: Dictionary, ghost: bool) -> void:
	var h: Dictionary = b["h"]
	var rooms := _dom_rooms(h)
	var R := _dom_unit(h)
	_vox_begin()
	_dom_sh_floor(null if ghost else root, rooms, R, b["deep"])
	_dom_sh_posts(b["walls"], rooms, R)
	for dr: Array in _dom_doors(b["walls"], rooms):
		if bool(dr[3]):
			_dom_steps(root, b["o"], dr, b["deep"], ghost, R)
	_dom_flush(root, ghost)
	b["lines"] = []
	b["hs"] = []
	_dom_sh_walls(root, b, R, ghost)
	var roofed := _dom_cells(h["roof"]) if h.has("roof") else rooms
	if roofed.is_empty():
		return
	var top := Node3D.new()
	root.add_child(top)
	b["top"] = top
	_dom_sh_top(top, null if ghost else root, roofed, R)
	_dom_flush(top, ghost)
	if ghost:
		return
	var d := _domd()
	for at: Vector2 in _dom_lamp_spots(roofed, R):
		var p := Vector3(at.x, d.wall_height - 0.55, at.y)
		_mesh_box(top, p + Vector3(0, 0.3, 0), Vector3(0.05, 0.5, 0.05), d.beam_color)
		_mesh_box(top, p, Vector3(0.26, 0.3, 0.26), d.lamp_color, 1.6)
		_mesh_box(top, p + Vector3(0, 0.19, 0), Vector3(0.34, 0.07, 0.34), d.beam_color)
		var l := _find_lamp(root, p.y - 0.35, d.lamp_color, d.lamp_day, 7.5)
		l.position.x = p.x
		l.position.z = p.z
		(b["lamps"] as Array).append(l)

# фонари: в каждой комнате; под крышей из частей — по одному на кусок примерно 3 на 3 плиты
func _dom_lamp_spots(roofed: Array[Vector2i], R: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var left := roofed.duplicate()
	while not left.is_empty():
		if R == HM_R:
			out.append((Vector2(left.pop_back()) + Vector2.ONE * 0.5) * R)
			continue
		var best: Array = []
		for r: Vector2i in roofed:
			var near := left.filter(func(q: Vector2i) -> bool: return maxi(absi(q.x - r.x), absi(q.y - r.y)) <= 1)
			if near.size() > best.size():
				best = near
		var sum := Vector2.ZERO
		for q: Vector2i in best:
			sum += Vector2(q) + Vector2.ONE * 0.5
			left.erase(q)
		out.append(sum / float(best.size()) * R)
	return out

func _dom_sh_floor(solid: Node3D, rooms: Array[Vector2i], R: float, deep: float) -> void:
	var d := _domd()
	for r: Vector2i in rooms:
		var q := Rect2(Vector2(r) * R, Vector2.ONE * R)
		_rl_as("stone")
		_dom_bx(q, -deep, -0.08, d.stone_color, 0.22)
		_rl_as("wood")
		for k in roundi(R * 2.0):
			_vox_box(Vector3(q.position.x, -0.08, q.position.y + float(k) * 0.5), Vector3(q.end.x, 0.0, q.position.y + float(k + 1) * 0.5), d.floor_color.darkened(0.07 * float((k + r.x + r.y) & 1)))
	if solid != null:
		_dom_sh_floor_solid(solid, rooms, R, deep)

func _dom_sh_floor_solid(solid: Node3D, rooms: Array[Vector2i], R: float, deep: float) -> void:
	for r: Vector2i in rooms:
		_dom_solid(solid, Vector3(float(r.x) * R - 0.2, -deep, float(r.y) * R - 0.2), Vector3(float(r.x + 1) * R + 0.2, 0.0, float(r.y + 1) * R + 0.2))

# столбы: у готового дома по углам комнат, у дома из частей — где стены сходятся углом или кончаются
func _dom_post_spots(walls: Array, rooms: Array[Vector2i], R: float) -> Array[Vector2i]:
	var ends := {}
	if R == HM_R:
		for r: Vector2i in rooms:
			for v: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				ends[r + v] = []
	else:
		for w: Array in walls:
			if float(w[4]) > 0.0:
				continue
			var s := int(w[1])
			var v := (w[3] as Vector2i) + (Vector2i(1, 0) if s == 1 else (Vector2i(0, 1) if s == 2 else Vector2i.ZERO))
			var along := Vector2i(0, 1) if s % 2 == 1 else Vector2i(1, 0)
			for k: Array in [[v, along], [v + along, -along]]:
				ends[k[0]] = ends.get(k[0], []) + [k[1]]
	var out: Array[Vector2i] = []
	for v: Vector2i in ends:
		var a: Array = ends[v]
		if a.size() != 2 or (a[0] as Vector2i) != -(a[1] as Vector2i):   # иначе стена идёт прямо
			out.append(v)
	return out

func _dom_sh_posts(walls: Array, rooms: Array[Vector2i], R: float) -> void:
	_rl_as("wood")
	var wh := _domd().wall_height
	for v: Vector2i in _dom_post_spots(walls, rooms, R):
		_vox_box(Vector3(float(v.x) * R - 0.22, 0.0, float(v.y) * R - 0.22), Vector3(float(v.x) * R + 0.22, wh, float(v.y) * R + 0.22), _domd().beam_color)

func _dom_wall_lines(walls: Array) -> Dictionary:
	var lines := {}
	for w: Array in walls:
		var s: int = w[1]
		var r: Vector2i = w[3]
		var k := Vector2i(s % 2, (r.x if s % 2 == 1 else r.y) + (1 if s == 1 or s == 2 else 0))   # поперёк чего и какая по счёту
		lines[k] = lines.get(k, []) + [w]
	return lines

# стены по линиям: линию между камерой и героем можно убрать, порог внизу остаётся
func _dom_sh_walls(root: Node3D, b: Dictionary, R: float, ghost: bool) -> void:
	var d := _domd()
	var lines := _dom_wall_lines(b["walls"])
	_vox_begin()
	_rl_as("wood")
	for w: Array in b["walls"]:
		_dom_bx(_dom_span(w[3], w[1], w[4], w[5], HM_T + 0.04, R), 0.0, 0.25, d.beam_color)
	_dom_flush(root, ghost)
	for k: Vector2i in lines:
		var nd := Node3D.new()
		root.add_child(nd)
		(b["lines"] as Array).append({"n": nd, "ax": k.x, "at": float(k.y) * R})
		_vox_begin()
		for w: Array in lines[k]:
			_dom_sh_wall(null if ghost else root, w, R)
		_dom_flush(nd, ghost)
		for w: Array in lines[k]:
			if int(w[2]) == 1 and float(w[4]) == 0.0:
				_dom_door(nd, b, [w[3].x, w[3].y, w[1]], R)

# во что упираются: стена и перемычка над проёмом
func _dom_wall_solid(solid: Node3D, w: Array, R: float) -> void:
	var wh := _domd().wall_height
	var q: Rect2 = w[0]
	_dom_solid(solid, Vector3(q.position.x, 0.0, q.position.y), Vector3(q.end.x, wh, q.end.y))
	if int(w[2]) == 0 or float(w[4]) > 0.0:
		return
	var g := HM_DOOR if int(w[2]) == 1 else HM_ARCH
	q = _dom_span(w[3], w[1], R * 0.5 - g, R * 0.5 + g, HM_T, R)
	_dom_solid(solid, Vector3(q.position.x, 2.3 if int(w[2]) == 1 else 2.5, q.position.y), Vector3(q.end.x, wh, q.end.y))

func _dom_sh_wall(solid: Node3D, w: Array, R: float) -> void:
	var d := _domd()
	var wh := d.wall_height
	var s: int = w[1]
	var r: Vector2i = w[3]
	var a: float = w[4]
	var e: float = w[5]
	if solid != null:
		_dom_wall_solid(solid, w, R)
	# края проёмов спрятаны в рамах и косяках: вровень с ними они рябили бы
	var end := e
	var at := a
	if int(w[2]) > 0:
		end -= 0.05 if a == 0.0 else 0.0
		at += 0.05 if a > 0.0 else 0.0
	_rl_as("plaster")
	for n: Vector2 in w[6]:
		var u0 := n.x - n.y - 0.04
		var u1 := n.x + n.y + 0.04
		_dom_bx(_dom_span(r, s, at, u0, HM_T, R), 0.0, wh - 0.06, d.wall_color)
		_dom_bx(_dom_span(r, s, u0, u1, HM_T, R), 0.0, 0.98, d.wall_color)
		_dom_bx(_dom_span(r, s, u0, u1, HM_T, R), 2.12, wh - 0.06, d.wall_color)
		at = u1
	_dom_bx(_dom_span(r, s, at, end, HM_T, R), 0.0, wh - 0.06, d.wall_color)
	for n: Vector2 in w[6]:
		_dom_window(r, s, n, d, R)
	if a > 0.0:
		return
	_rl_as("wood")
	_dom_bx(_dom_span(r, s, 0.0, R, HM_T + 0.05, R), wh - 0.22, wh - 0.02, d.beam_color)   # верх чуть ниже крыши: вровень с ней он рябил бы, когда крыши не видно
	if int(w[2]) == 0:
		return
	# перемычка над дверью или проходом, косяки
	var g := HM_DOOR if int(w[2]) == 1 else HM_ARCH
	var top := 2.3 if int(w[2]) == 1 else 2.5
	var m := R * 0.5
	_rl_as("plaster")
	_dom_bx(_dom_span(r, s, m - g - 0.06, m + g + 0.06, HM_T, R), top + 0.05, wh - 0.06, d.wall_color)
	_rl_as("wood")
	_dom_bx(_dom_span(r, s, m - g - 0.14, m + g + 0.14, HM_T + 0.07, R), top, top + 0.18, d.beam_color, 0.0, true)
	_dom_bx(_dom_span(r, s, m - g - 0.14, m - g, HM_T + 0.07, R), 0.0, top, d.beam_color)
	_dom_bx(_dom_span(r, s, m + g, m + g + 0.14, HM_T + 0.07, R), 0.0, top, d.beam_color)

# крыша и потолок с балками
func _dom_sh_top(_top: Node3D, solid: Node3D, roofed: Array[Vector2i], R: float) -> void:
	var d := _domd()
	var wh := d.wall_height
	_vox_begin()
	_dom_roof(roofed, wh, d, R, solid)
	var cc := d.floor_color.lightened(0.12)
	for r: Vector2i in roofed:
		_rl_as("-")   # у ящиков нет нижних граней
		var q := Rect2(Vector2(r) * R, Vector2.ONE * R).grow(0.5)
		_lk_quad(Vector3(q.position.x, wh, q.position.y), Vector3(q.end.x, wh, q.position.y), Vector3(q.end.x, wh, q.end.y), Vector3(q.position.x, wh, q.end.y), Vector3.DOWN, cc, cc, cc, cc)
		_rl_as("wood")
		_rl_part(["box", Vector3(q.position.x, wh - 0.05, q.position.y), Vector3(q.end.x, wh, q.end.y), cc, "wood"])
		var x := 1.5 if R == HM_R else 1.0
		while x < R:
			_dom_beam(Vector3(float(r.x) * R + x - 0.1, wh - 0.18, float(r.y) * R), Vector3(float(r.x) * R + x + 0.1, wh, float(r.y + 1) * R), d.beam_color)
			x += 1.5

func _dom_beam(mn: Vector3, mx: Vector3, col: Color) -> void:
	_vox_box(mn, mx, col)
	_lk_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z), Vector3.DOWN, col, col, col, col)

func _dom_window(r: Vector2i, s: int, n: Vector2, d: HomeDef, R := HM_R) -> void:
	_rl_as("wood")
	var a := n.x - n.y
	var e := n.x + n.y
	_dom_bx(_dom_span(r, s, a - 0.1, e + 0.1, HM_T + 0.06, R), 0.92, 1.02, d.beam_color)
	_dom_bx(_dom_span(r, s, a - 0.1, e + 0.1, HM_T + 0.06, R), 2.08, 2.2, d.beam_color, 0.0, true)
	_dom_bx(_dom_span(r, s, a - 0.08, a, HM_T + 0.04, R), 1.02, 2.08, d.beam_color)
	_dom_bx(_dom_span(r, s, e, e + 0.08, HM_T + 0.04, R), 1.02, 2.08, d.beam_color)
	_dom_bx(_dom_span(r, s, n.x - 0.03, n.x + 0.03, 0.03, R), 1.02, 2.08, d.beam_color)
	_dom_bx(_dom_span(r, s, a, e, 0.03, R), 1.52, 1.58, d.beam_color)
	# снаружи: ставни и ящик с цветами
	var dv := Vector2(HM_SIDES[s])
	for u: float in [a - 0.08 - n.y * 0.7, e + 0.08]:
		var q := _dom_span(r, s, u, u + n.y * 0.7, 0.04, R)
		q.position += dv * (HM_T + 0.04)
		_dom_bx(q, 1.0, 2.1, d.shutter_color)
	if d.flowers:
		var q := _dom_span(r, s, a - 0.05, e + 0.05, 0.11, R)
		q.position += dv * (HM_T + 0.15)
		_dom_bx(q, 0.7, 0.9, d.beam_color.lightened(0.15))
		var cols := [Color(0.95, 0.55, 0.62), Color(1.0, 0.86, 0.45), Color(0.98, 0.96, 0.92), Color(0.72, 0.6, 0.95)]
		var k := 0
		var u := a
		while u < e - 0.05:
			var f := _dom_span(r, s, u, u + 0.12, 0.07, R)
			f.position += dv * (HM_T + 0.15)
			_dom_bx(f, 0.9, 0.98 + 0.05 * float(k % 2), Color(0.42, 0.62, 0.32))
			_dom_bx(f, 0.98 + 0.05 * float(k % 2), 1.08 + 0.05 * float(k % 2), cols[(k + r.x * 3 + r.y + s) % 4 if (k + r.x * 3 + r.y + s) >= 0 else 0])
			u += 0.17
			k += 1

# крыша ступеньками: чем дальше от края, тем выше. Годится для комнат, стоящих как угодно
func _dom_roof(rooms: Array[Vector2i], wh: float, d: HomeDef, R := HM_R, solid: Node3D = null) -> void:
	var on := {}
	var m := roundi(R * 2.0)
	for r: Vector2i in rooms:
		for z in range(-1, m + 1):
			for x in range(-1, m + 1):
				on[Vector2i(r.x * m + x, r.y * m + z)] = true
	var k := 0
	_rl_as("tiles")
	while not on.is_empty() and k < 40:
		var y0 := wh + float(k) * d.roof_step
		var left := on.duplicate()
		for c: Vector2i in on:
			if not left.has(c):
				continue
			var w := 1
			while left.has(c + Vector2i(w, 0)):
				w += 1
			while left.has(c + Vector2i(-1, 0)):
				c.x -= 1
				w += 1
			var n := 1
			while range(w).all(func(i: int) -> bool: return left.has(c + Vector2i(i, n))):
				n += 1
			while range(w).all(func(i: int) -> bool: return left.has(c + Vector2i(i, -1))):
				c.y -= 1
				n += 1
			for z in n:
				for x in w:
					left.erase(c + Vector2i(x, z))
			var mn := Vector3(float(c.x) * 0.5, y0, float(c.y) * 0.5)
			var mx := Vector3(float(c.x + w) * 0.5, y0 + d.roof_step, float(c.y + n) * 0.5)
			_vox_box(mn, mx, d.roof_color.darkened(0.07 * float(k % 2)))
			if solid != null:
				_dom_solid(solid, mn, mx)
		var next := {}
		for c: Vector2i in on:
			var all := true
			for z in range(-1, 2):
				for x in range(-1, 2):
					all = all and on.has(c + Vector2i(x, z))
			if all:
				next[c] = true
		on = next
		k += 1

# крыльцо: ступеньки до земли, под ногами — ровный скат
func _dom_steps(root: Node3D, o: Vector3, door: Array, deep: float, ghost: bool, R := HM_R) -> void:
	var d: Vector2i = HM_SIDES[int(door[2])]
	var dv := Vector3(float(d.x), 0.0, float(d.y))
	var sd := Vector3(-dv.z, 0.0, dv.x)
	var st := _dom_porch(Vector3.ZERO, door, 0.15, R)
	_rl_as("stone")
	var n := _dom_step_count(o, door, R)
	for i in n:
		var p := st + dv * (0.36 * float(i) + 0.18)
		var a := p - dv * 0.18 - sd * 1.1
		var b := p + dv * 0.18 + sd * 1.1
		_vox_box(Vector3(minf(a.x, b.x), -deep, minf(a.z, b.z)), Vector3(maxf(a.x, b.x), -0.18 * float(i + 1), maxf(a.z, b.z)), _domd().stone_color.lightened(0.06 * float((i + 1) % 2)))
	if not ghost and n > 0:
		_dom_steps_solid(root, door, deep, n, R)

# сколько ступенек до земли
func _dom_step_count(o: Vector3, door: Array, R: float) -> int:
	var d: Vector2i = HM_SIDES[int(door[2])]
	var n := 0
	while n < 16:
		var p := _dom_porch(Vector3.ZERO, door, 0.15, R) + Vector3(float(d.x), 0.0, float(d.y)) * (0.36 * float(n) + 0.18)
		if -0.18 * float(n) - 0.05 <= _surf_raw(o.x + p.x, o.z + p.z) - o.y:
			break
		n += 1
	return n

func _dom_steps_solid(root: Node3D, door: Array, deep: float, n: int, R: float) -> void:
	var d: Vector2i = HM_SIDES[int(door[2])]
	var dv := Vector3(float(d.x), 0.0, float(d.y))
	var sd := Vector3(-dv.z, 0.0, dv.x)
	var st := _dom_porch(Vector3.ZERO, door, 0.15, R)
	var pts := PackedVector3Array()
	for w: float in [-1.1, 1.1]:
		pts.append(st - dv * 0.2 + sd * w)
		pts.append(st + sd * w)
		pts.append(st + dv * (0.36 * float(n) + 0.3) + sd * w + Vector3(0, -0.18 * float(n) - 0.15, 0))
		pts.append(st - dv * 0.2 + sd * w + Vector3(0, -deep, 0))
		pts.append(st + dv * (0.36 * float(n) + 0.3) + sd * w + Vector3(0, -deep, 0))
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	root.add_child(cs)

# дверь на петле: сама открывается тому, кто подошёл
func _dom_door(root: Node3D, b: Dictionary, dr: Array, R: float) -> void:
	var d := _domd()
	var hinge := _dom_hinge(root, b, dr, R)
	var sx := signf(float((b["hs"] as Array)[-1]["turn"]))
	var w := HM_DOOR * 2.0
	_mesh_box(hinge, Vector3(sx * w * 0.5, 1.14, 0.0), Vector3(w, 2.26, 0.09), d.shutter_color)
	for y: float in [0.45, 1.85]:
		_mesh_box(hinge, Vector3(sx * w * 0.5, y, 0.0), Vector3(w * 0.94, 0.14, 0.13), d.beam_color)
	_mesh_box(hinge, Vector3(sx * (w - 0.16), 1.1, 0.0), Vector3(0.08, 0.08, 0.2), Color(0.9, 0.72, 0.35))

# петля: её качает _dom_tick
func _dom_hinge(root: Node3D, b: Dictionary, dr: Array, R: float) -> Node3D:
	var hinge := Node3D.new()
	var s := int(dr[2])
	var dv := Vector3(float(HM_SIDES[s].x), 0.0, float(HM_SIDES[s].y))
	var m := _dom_porch(Vector3.ZERO, dr, 0.0, R)
	hinge.position = m - dv.cross(Vector3.UP) * HM_DOOR
	hinge.rotation.y = atan2(dv.x, dv.z)
	root.add_child(hinge)
	# у hinge ось Z — наружу, X — вдоль стены
	var sx := signf((m - hinge.position).dot(hinge.basis.x))
	(b["hs"] as Array).append({"n": hinge, "at": m, "yaw": hinge.rotation.y, "turn": sx * 1.75, "swing": 0.0})
	return hinge

# ───── МЕБЕЛЬ ─────

func _dom_furn(kind: int, root: Node3D, ghost: bool) -> void:
	var d := _domd()
	var wood := d.floor_color.darkened(0.12)
	var dark := d.beam_color
	_vox_begin()
	_rl_as("wood")
	match kind:
		2:
			_vox_box(Vector3(-0.55, 0.0, -1.05), Vector3(0.55, 1.0, -0.95), dark)
			_vox_box(Vector3(-0.55, 0.0, 0.95), Vector3(0.55, 0.62, 1.05), dark)
			_vox_box(Vector3(-0.52, 0.12, -0.95), Vector3(0.52, 0.34, 0.95), wood)
			_rl_as("cloth")
			_vox_box(Vector3(-0.49, 0.34, -0.93), Vector3(0.49, 0.5, 0.93), Color(0.94, 0.9, 0.82))
			_vox_box(Vector3(-0.36, 0.5, -0.86), Vector3(0.36, 0.64, -0.5), Color(0.99, 0.97, 0.93))
			_vox_box(Vector3(-0.54, 0.3, -0.35), Vector3(0.54, 0.57, 0.94), d.shutter_color.lightened(0.15))
			_vox_box(Vector3(-0.545, 0.3, -0.35), Vector3(0.545, 0.59, -0.15), Color(0.96, 0.9, 0.78))
		3:
			_vox_box(Vector3(-0.46, 0.06, -0.28), Vector3(0.46, 0.44, 0.28), wood)
			_vox_box(Vector3(-0.48, 0.44, -0.3), Vector3(0.48, 0.58, 0.3), wood.lightened(0.1))
			_vox_box(Vector3(-0.44, 0.58, -0.24), Vector3(0.44, 0.66, 0.24), wood.lightened(0.14))
			for x: float in [-0.34, 0.26]:
				_vox_box(Vector3(x, 0.0, -0.31), Vector3(x + 0.08, 0.68, 0.31), dark)
			_vox_box(Vector3(-0.07, 0.36, 0.28), Vector3(0.07, 0.52, 0.34), Color(0.92, 0.74, 0.34))
		4:
			_vox_box(Vector3(-0.34, 0.0, -0.34), Vector3(0.34, 0.12, 0.34), dark)
			_vox_box(Vector3(-0.2, 0.12, -0.2), Vector3(0.2, 0.72, 0.2), wood)
			_vox_box(Vector3(-0.32, 0.72, -0.32), Vector3(0.32, 0.82, 0.32), dark)
			_rl_as("cloth")
			_vox_box(Vector3(-0.25, 0.82, -0.25), Vector3(0.25, 0.86, 0.25), Color(0.7, 0.28, 0.32))
		5:
			for k in 12:   # корзинка: брёвнышки по кругу
				var a := TAU * float(k) / 12.0
				var c := Vector3(cos(a), 0.0, sin(a)) * 0.5
				_vox_box(c + Vector3(-0.1, 0.0, -0.1), c + Vector3(0.1, 0.24 + 0.04 * float(k % 2), 0.1), wood.lightened(0.05 * float(k % 3)))
			_rl_as("cloth")
			_vox_box(Vector3(-0.42, 0.0, -0.42), Vector3(0.42, 0.13, 0.42), Color(0.76, 0.72, 0.4))
			_vox_box(Vector3(-0.3, 0.13, -0.3), Vector3(0.3, 0.19, 0.3), Color(0.93, 0.66, 0.6))
	_dom_flush(root, ghost)

func _dom_item_pos(b: Dictionary, it: Dictionary) -> Vector3:
	return _dom_o(b) + Vector3(float(it["x"]), 0.0, float(it["z"]))

func _dom_item_show(b: Dictionary, it: Dictionary) -> void:
	var kind := int(it["k"])
	if not HM_SIZE.has(kind):
		return
	var n := Node3D.new()
	n.position = Vector3(float(it["x"]), 0.0, float(it["z"]))
	n.rotation.y = float(it["q"]) * PI * 0.5
	(b["root"] as Node3D).add_child(n)
	_dom_furn(kind, n, false)
	var s := _dom_half(kind, int(it["q"]))
	if kind != 5:
		var tall := [0.0, 0.0, 0.5, 0.62, 0.82][kind] as float
		_dom_solid(b["root"], n.position - Vector3(s.x, 0.0, s.y), n.position + Vector3(s.x, tall, s.y))
	var e := {"kind": "hm_item", "pos": _dom_item_pos(b, it) + Vector3(0, 0.6, 0), "hm": b, "it": it, "node": n}
	if kind == 2:   # к кровати подходят сбоку: подсказка у середины
		e["pos"] += n.basis.z * 0.2
	interacts.append(e)
	(b["its"] as Array).append(e)
	if kind == 4:
		_dom_trophy(e)
	if kind == 5:
		(b["nests"] as Array).append(e)

func _dom_half(kind: int, q: int) -> Vector2:
	var s: Vector2 = HM_SIZE[kind] * 0.5
	return Vector2(s.y, s.x) if posmod(q, 2) == 1 else s

func _dom_trophy(e: Dictionary) -> void:
	var old: Variant = e.get("show")
	if is_instance_valid(old):
		(old as Node).queue_free()
	e.erase("show")
	var it: Dictionary = (e["it"] as Dictionary).get("it", {})
	if it.is_empty():
		return
	var root := _inst("res://scenes/entities/item.tscn")
	root.position = Vector3(0, 0.95, 0)
	(root.get_node("Shadow") as Node3D).hide()
	_item_look(root.get_node("Sprite") as Sprite3D, _item_tex(it), _item_icon(it))
	(e["node"] as Node3D).add_child(root)
	e["show"] = root

# ───── ЧТО СТРОИТЬ: ВКЛАДКА «ДОМ» ─────

func _dom_open() -> void:
	_craft_open(false, true)
	_craft_tab = HM_TAB
	_craft_note("")
	_craft_show(false)

func _craft_tab_on(where: int) -> bool:
	return _dom_tab_on() if where == HM_TAB else super(where)

func _craft_tabs() -> Array:
	var t := super()
	return t + [HM_TAB] if _craft_view and _dom_tab_on() else t

func _craft_tab_name(t: int) -> String:
	return _domd().title if t == HM_TAB else super(t)

func _dom_needs(p: HomePartDef) -> Dictionary:
	var out := {}
	for i in range(1, 4):
		var id := String(p.get("need_%d" % i))
		var n := int(p.get("count_%d" % i))
		if id != "" and n > 0:
			out[id] = int(out.get(id, 0)) + maxi(1, roundi(float(n) * _domd().cost))
	return out

# начатые заготовки: из одной порции материалов выходит p.gives частей
func _dom_left(p: HomePartDef) -> int:
	return int((sv.get("home_left", {}) as Dictionary).get(str(p.kind), 0))

func _dom_left_set(p: HomePartDef, n: int) -> void:
	if not sv.get("home_left") is Dictionary:
		sv["home_left"] = {}
	sv["home_left"][str(p.kind)] = n

func _dom_pay(p: HomePartDef) -> void:
	if _dom_left(p) > 0:
		_dom_left_set(p, _dom_left(p) - 1)
		return
	var n := _dom_needs(p)
	for id: String in n:
		_mat_take(id, int(n[id]))
	if p.gives > 1:
		_dom_left_set(p, p.gives - 1)

# вернуть за одну часть: заготовкой, а набралась целая порция — материалами
func _dom_refund(p: HomePartDef) -> void:
	if p == null:
		return
	if p.gives > 1:
		_dom_left_set(p, _dom_left(p) + 1)
		if _dom_left(p) < p.gives:
			return
		_dom_left_set(p, _dom_left(p) - p.gives)
	var n := _dom_needs(p)
	for id: String in n:
		if _need_litter(id) != null:
			lit_bag[id] = int(lit_bag.get(id, 0)) + int(n[id])
			continue
		for i in int(n[id]):
			_dom_give(_mat_item(id))

func _dom_can(p: HomePartDef) -> bool:
	if _dom_left(p) > 0:
		return true
	var n := _dom_needs(p)
	return n.keys().all(func(id: String) -> bool: return _mat_count(id) >= int(n[id]))

# почему строить пока нечего; "" — можно
func _dom_stop_word(p: HomePartDef) -> String:
	if not surface:
		return "Строят только под открытым небом"
	match p.kind:
		0:
			if _dom_saved().size() >= _domd().max_homes:
				return "Домов уже %d, больше нельзя. Лишний можно разобрать" % _dom_saved().size()
		1:
			if _dom_saved().is_empty():
				return "Сначала нужен домик"
		6:
			pass
		7, 8, 9, 10:
			if not _dom_saved().any(func(h: Dictionary) -> bool: return h.has("tiles")):
				return "Сначала положи пол"
		_:
			if _dom_saved().is_empty():
				return "Сначала нужен дом: это ставят внутри"
	return ""

func _craft_show(keep: bool) -> void:
	if _craft_tab != HM_TAB:
		super(keep)
		return
	var tabs := _craft_tabs()
	var rows: Array = []
	_craft_rows = []
	for p: HomePartDef in _dom_parts():
		var bad := _dom_stop_word(p)
		var needs := _dom_needs(p)
		_craft_rows.append(p)
		rows.append({"title": p.title, "desc": p.description, "can": bad == "" and _dom_can(p), "now": false, "gold": 0, "icon": _wheel_icon("home_%d" % p.kind),
			"effect": bad if bad != "" else _yd_where(p) if p.kind > 10 else ["Займёт место 6 на 6 м", "Подойди к дому и встань лицом к стене", "Ставят внутри дома", "Ставят внутри дома. Ячеек: %d" % _domd().chest_slots, "Ставят внутри дома", "Ставят внутри дома",
				"Плита 2 на 2 м", "Встаёт на край пола", "Встаёт на край пола или вместо глухой стены", "Встаёт на край пола или вместо глухой стены", "Кладут над полом, держится на стенах"][p.kind] + _dom_gives_text(p),
			"needs": needs.keys().map(func(id: String) -> Dictionary: return _need_row(id, int(needs[id]))), "do": "Построить" if p.kind < 2 else ("Ставить" if p.kind > 5 else "Поставить")})
	if not _dom_saved().is_empty() or _yd_any():
		var near := surface and not _dom_near(14.0).is_empty()
		var piece := _dom_saved().any(func(h: Dictionary) -> bool: return h.has("tiles"))
		for m: Array in [["move", "Переставить мебель", "Взять кровать, сундук или другое и поставить иначе. Вещи внутри останутся."], ["undo", "Разобрать", "Убирать по одной части или мебель. Все материалы вернутся." if piece else "Убрать мебель, комнату или весь дом. Все материалы вернутся."]]:
			if m[0] == "undo":
				near = near or _yd_near(14.0)
			elif _dom_saved().is_empty():
				continue
			_craft_rows.append(m[0])
			rows.append({"title": m[1], "desc": m[2], "can": near, "now": false, "gold": 0, "icon": _wheel_icon("home_" + String(m[0])), "effect": "" if near else "Подойди к тому, что построено", "needs": [], "do": "Выбрать"})
	craft_ui.look_only(false, _craft_view)
	craft_ui.show_rows(tabs.map(_craft_tab_name), tabs.find(HM_TAB), rows,
		"Домов: %d  ·  %s" % [_dom_saved().size(), ", ".join(_dom_stock())], keep)

func _dom_gives_text(p: HomePartDef) -> String:
	if p.gives < 2:
		return ""
	return ". Из этого выйдет %d шт." % p.gives + ("  ·  Уже готово: %d" % _dom_left(p) if _dom_left(p) > 0 else "")

# что уже лежит в сумке из нужного для стройки
func _dom_stock() -> Array:
	var ids := {}
	for p: HomePartDef in _dom_parts():
		for id: String in _dom_needs(p):
			ids[id] = true
	return ids.keys().map(func(id: String) -> String: return "%s: %d" % [_mat_title(id).to_lower(), _mat_count(id)])

func _craft_warm_list() -> Array[Callable]:
	var out := super()
	if _dom_on():
		for p: HomePartDef in _dom_parts():
			out.append(_wheel_icon.bind("home_%d" % p.kind))
	return out

func _wheel_icon(nm: String) -> Texture2D:
	return IconVox.icon([nm], {}, null)

func _craft_make(i: int, now: bool) -> void:
	if _craft_tab != HM_TAB:
		super(i, now)
		return
	if i < 0 or i >= _craft_rows.size():
		return
	var r: Variant = _craft_rows[i]
	if r is HomePartDef:
		if _dom_stop_word(r) != "" or not _dom_can(r):
			return
		_craft_close()
		_dom_begin("place", r)
	elif surface and (not _dom_near(14.0).is_empty() or String(r) == "undo" and _yd_near(14.0)):
		_craft_close()
		_dom_begin(String(r), null)

func _craft_open(forge: bool, view := false) -> void:
	super(forge, view)
	if craft_ui != null and _craft_tab == HM_TAB and not _craft_tabs().has(HM_TAB):
		_craft_tab = _craft_tabs()[0]
		_craft_show(false)

# ───── СТАВИМ ─────

# kind: "" — любой дом, "room" — готовый, "part" — из частей
func _dom_near(r: float, kind := "") -> Dictionary:
	var best := {}
	var bd := r
	for b: Dictionary in _dom_all:
		if kind != "" and (kind == "part") != (b["h"] as Dictionary).has("tiles"):
			continue
		var bx: Rect2 = b["box"]
		var p := Vector2(player.global_position.x - _dom_o(b).x, player.global_position.z - _dom_o(b).z)
		var d := p.distance_to(p.clamp(bx.position, bx.end))
		if d < bd:
			bd = d
			best = b
	return best

func _dom_begin(mode: String, part: HomePartDef) -> void:
	_dom_stop()
	_dom_mode = mode
	_dom_part = part
	_dom_mute = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_dom_think()

func _dom_stop() -> void:
	_dom_mode = ""
	_dom_part = null
	_dom_from = {}
	_dom_plan = {}
	_dom_seek_key = []
	_dom_ghost_key = ""
	if is_instance_valid(_dom_ghost):
		_dom_ghost.queue_free()
	_dom_ghost = null
	if is_instance_valid(_dom_mark):
		_dom_mark.queue_free()
	_dom_mark = null

# мышь и Esc, пока ставят. Зовёт _input в dungeon.gd. true — событие забрали
func _dom_input(ev: InputEvent) -> bool:
	if _dom_mode == "" or scr != "play" or big_map:
		return false
	var mb := ev as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_dom_mute = true
		_dom_act()
		return true
	var ke := ev as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.physical_keycode == KEY_ESCAPE:
		_dom_stop_show()
		return true
	return false

func _attack() -> void:
	if _dom_mode == "" and not _dom_mute:
		super()

func _aim_free() -> bool:
	return super() and _dom_mode == "" and not _dom_mute

func _find_interact() -> Dictionary:
	if _dom_mode == "" or driving:
		return super()
	# стройка не мешает спать: в палатке, а если здесь всё равно не поставить — и в кровати
	var build := {"kind": "hm_build", "pos": player.global_position}
	if not _sleep_ok() and not _tent_inside():
		return build
	var it := super()
	var bed := String(it.get("kind", "")) == "hm_item" and int(it["it"]["k"]) == 2 and not bool(_dom_plan.get("ok", false))
	return it if String(it.get("kind", "")) == "tent" and (_tent_inside() or not bool(_dom_plan.get("ok", false))) or bed else build

func _tent_inside() -> bool:
	return false   # → 12x2_tent.gd

# лёг спать — стройка закончена
func _tent_use() -> void:
	super()
	if scr == "sleep" and _dom_mode != "":
		_dom_stop_show()

# куда встанет и можно ли. Зовётся каждый кадр, пока ставят: дорогая проверка — только когда место сменилось
func _dom_think() -> void:
	match _dom_mode:
		"place":
			var key := ""
			match _dom_part.kind:
				0:
					_dom_plan = _dom_plan_home()
				1:
					_dom_plan = _dom_plan_room()
				6:
					_dom_plan = _dom_plan_floor()
				7, 8, 9:
					_dom_plan = _dom_plan_wall(_dom_part.kind)
				10:
					_dom_plan = _dom_plan_roof()
				_:
					_dom_plan = _dom_plan_furn(_dom_part.kind)
			key = str([_dom_plan.get("h"), _dom_plan.get("y"), _dom_plan.get("it"), _dom_plan.get("room"), _dom_plan.get("tile"), _dom_plan.get("edge"), _dom_plan.get("roof")])
			if key != _dom_ghost_key:
				_dom_ghost_key = key
				_dom_ghost_make()
			_dom_tint()
		"move", "undo":
			_dom_plan = _dom_pick()
			_dom_frame()

func _dom_plan_home() -> Dictionary:
	var fw := _dom_look()
	var s := 0   # сторона, которой дом смотрит на героя
	for i in 4:
		if Vector2(HM_SIDES[i]).dot(Vector2(-fw.x, -fw.z)) > Vector2(HM_SIDES[s]).dot(Vector2(-fw.x, -fw.z)):
			s = i
	var m := player.global_position + fw * 7.0
	var c := Vector2i(roundi((m.x - HM_R * 0.5) / CELL), roundi((m.z - HM_R * 0.5) / CELL))
	var key := [c, s, _cell_of(player.global_position)]
	if key == _dom_seek_key and _dom_plan.has("h"):
		return _dom_plan
	_dom_seek_key = key
	# не годится — ближайшее место рядом, что годится
	var first := {}
	var best := {}
	var bd := INF
	var n := _domd().seek
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var far := Vector2(x, y).length()
			if far >= bd or far > float(n) + 0.5:
				continue
			var p := _dom_try(c + Vector2i(x, y), s)
			if far == 0.0:
				first = p
			if bool(p["ok"]):
				best = p
				bd = far
	return best if not best.is_empty() else (first if not first.is_empty() else _dom_try(c, s))

var _dom_seek_key := []

func _dom_try(c: Vector2i, s: int) -> Dictionary:
	var h := {"cell": [c.x, c.y], "door": [0, 0, s], "rooms": [[0, 0]], "items": []}
	var o := Vector3(float(c.x) * CELL, 0.0, float(c.y) * CELL)
	var why := _dom_land_bad(c, {})
	var g := _dom_ground(_dom_rect(o, Vector2i.ZERO))
	o.y = g.y + HM_UP
	if why == "" and g.y - g.x > _domd().slope:
		why = "Слишком круто, нужно место поровнее"
	if why == "":
		var p := _dom_porch(o, h["door"], 1.4)
		var pc := _cell_of(p)
		var up := _surf_raw(p.x, p.z) - o.y
		if not _walk(pc) or _in_water(pc) or up > 0.4 or up < -2.8 or ["tree", "rock", "home", "house"].has(String(surf_props.get(pc, ""))):
			why = "Перед дверью нет места"
	return {"ok": why == "", "why": why, "h": h, "o": o, "y": o.y, "deep": o.y - g.x + 0.4}

const HM_WHAT := {"tree": "дерево", "under_tree": "дерево", "rock": "камень", "near_rock": "камень", "path": "тропа", "yard": "твоя постройка", "home": "твой дом", "house": "дом", "chest": "сундук", "camp": "лагерь", "tent": "палатка", "bed": "грядка"}

# почему на этой земле не построить комнату с углом в клетке c. own — дом, к которому пристраивают
func _dom_land_bad(c: Vector2i, own: Dictionary, n := HM_N) -> String:
	for y in range(-1, n + 1):
		for x in range(-1, n + 1):
			var q := c + Vector2i(x, y)
			if q.x < 4 or q.y < 4 or q.x > MAP_W - 5 or q.y > MAP_H - 5 or not _walk(q):
				return "Здесь дом не поставить"
			if pool_map[_idx(q.x, q.y)] == 1:
				return "Слишком близко к воде"
			var edge := x < 0 or y < 0 or x == n or y == n
			var what := String(surf_props.get(q, ""))
			if surf_road.size() > 0 and surf_road[_idx(q.x, q.y)] == 1:
				return "Мешает дорога"
			if what == "home":
				if own.is_empty():
					return "Мешает твой дом"
				if not edge:
					return "Здесь уже комната"
			elif what != "" and what != "mat" and not (edge and what in ["under_tree", "near_rock", "path"]):
				return "Мешает %s" % HM_WHAT.get(what, "то, что здесь стоит")
	var r := Rect2(Vector2(c) * CELL, Vector2.ONE * CELL * float(n))
	for it: Dictionary in interacts:
		if it.has("hm") or it.has("pickup") or String(it["kind"]) == "plant" or bool(it.get("used", false)):
			continue
		if r.grow(0.6).has_point(Vector2((it["pos"] as Vector3).x, (it["pos"] as Vector3).z)):
			return "Место занято: сначала убери то, что здесь стоит"
	for m: Dictionary in surf_marks:
		if String(m["kind"]) != "home" and Vector2(m["cell"]).distance_to(Vector2(c) + Vector2.ONE * float(n) * 0.5) < 2.5 + float(n) * 0.5:
			return "Слишком близко к другому месту"
	if n > 1 and r.grow(0.7).has_point(Vector2(player.global_position.x, player.global_position.z)):
		return "Отойди: ты стоишь на этом месте"
	return ""

func _dom_plan_room() -> Dictionary:
	var b := _dom_near(9.0, "room")
	if b.is_empty():
		return {"ok": false, "why": "Подойди к готовому домику"}
	var rooms := _dom_rooms(b["h"])
	var o := _dom_o(b)
	# изнутри — за стену, на которую смотрят; снаружи — куда смотрят
	var at := player.global_position + _dom_look() * 4.0
	var best := Vector2i.ZERO
	var bd := INF
	for r: Vector2i in rooms:
		for d: Vector2i in HM_SIDES:
			var q := r + d
			if rooms.has(q):
				continue
			var m := _dom_mid(o, q)
			var dd := Vector2(m.x - at.x, m.z - at.z).length()
			if dd < bd:
				bd = dd
				best = q
	var dr: Array = b["h"]["door"]
	var q := _dom_rect(o, best)
	var g := _dom_ground(q)
	var why := ""
	if rooms.size() >= _domd().max_rooms:
		why = "В доме уже %d комнат, больше нельзя" % rooms.size()
	elif best == Vector2i(int(dr[0]), int(dr[1])) + HM_SIDES[int(dr[2])]:
		why = "Здесь выход из дома"
	elif g.y > o.y - 0.03:
		why = "Земля здесь выше пола"
	elif o.y - g.x > _domd().slope + 1.2:
		why = "Слишком круто, нужно место поровнее"
	else:
		why = _dom_land_bad(Vector2i(int(b["h"]["cell"][0]), int(b["h"]["cell"][1])) + best * HM_N, b)
		if why == "" and q.grow(0.4).has_point(Vector2(_dom_porch(o, dr, 1.0).x, _dom_porch(o, dr, 1.0).z)):
			why = "Здесь выход из дома"
	return {"ok": why == "", "why": why, "b": b, "room": best, "o": o, "y": o.y, "deep": o.y - g.x + 0.4}

func _dom_plan_furn(kind: int) -> Dictionary:
	var b := _dom_at(player.global_position)
	if b.is_empty():
		return {"ok": false, "why": "Это ставят внутри: зайди в дом"}
	var fw := _dom_look()
	var q := 0
	for i in 4:
		if Vector2(sin(float(i) * PI * 0.5), cos(float(i) * PI * 0.5)).dot(Vector2(-fw.x, -fw.z)) > Vector2(sin(float(q) * PI * 0.5), cos(float(q) * PI * 0.5)).dot(Vector2(-fw.x, -fw.z)) + 0.001:
			q = i
	var s := _dom_half(kind, q)
	var o := _dom_o(b)
	var rooms := _dom_rooms(b["h"])
	var at := player.global_position + fw * (0.75 + absf(fw.x) * s.x + absf(fw.z) * s.y)
	var l := Vector2(snappedf(at.x - o.x, 0.25), snappedf(at.z - o.z, 0.25))
	var why := ""
	if (b["h"] as Dictionary).has("tiles"):
		# плиты мельче кровати: ближайшее место, где она вся на полу и не в стене
		var best := Vector2.INF
		for y in range(-5, 6):
			for x in range(-5, 6):
				var t := l + Vector2(x, y) * 0.25
				if t.distance_to(l) < best.distance_to(l) and _dom_furn_bad(b, Rect2(t - s, s * 2.0)) == "":
					best = t
		if best != Vector2.INF:
			l = best
		why = _dom_furn_bad(b, Rect2(l - s, s * 2.0))
	else:
		var r := _dom_room_at(b, at)
		if not rooms.has(r):
			r = _dom_room_at(b, player.global_position)
		var in0 := Vector2(r) * HM_R + Vector2.ONE * (HM_T + 0.08) + s
		var in1 := Vector2(r + Vector2i.ONE) * HM_R - Vector2.ONE * (HM_T + 0.08) - s
		l = l.clamp(in0, in1)
		why = _dom_furn_bad(b, Rect2(l - s, s * 2.0))
	var me := Rect2(l - s, s * 2.0)
	# герой на пути — сам отступит назад, если есть куда
	var pp := Vector2(player.global_position.x - o.x, player.global_position.z - o.z)
	var step := pp
	if why == "" and kind != 5:
		var k := 0.0
		while k < 2.4 and me.grow(0.38).has_point(step):
			k += 0.1
			step = pp - Vector2(fw.x, fw.z) * k
		if me.grow(0.38).has_point(step) or step != pp and (not rooms.has(Vector2i((step / float(b["R"])).floor())) or _dom_in_wall(o + Vector3(step.x, 0.0, step.y)) or _dom_busy(b, step)):
			why = "Отойди на шаг"
	return {"ok": why == "", "why": why, "b": b, "o": o, "step": step - pp, "it": {"k": kind, "x": l.x, "z": l.y, "q": q}}

# почему мебель сюда не встанет
func _dom_furn_bad(b: Dictionary, me: Rect2) -> String:
	var R: float = b["R"]
	for it: Dictionary in b["h"]["items"]:
		if _dom_from.has("it") and is_same(it, _dom_from["it"]):
			continue
		var t := _dom_half(int(it["k"]), int(it["q"]))
		if Rect2(Vector2(float(it["x"]), float(it["z"])) - t, t * 2.0).grow(0.04).intersects(me):
			return "Здесь уже стоит мебель"
	if R < HM_R:
		var rooms := _dom_rooms(b["h"])
		for y in range(floori(me.position.y / R), floori(me.end.y / R) + 1):
			for x in range(floori(me.position.x / R), floori(me.end.x / R) + 1):
				if not rooms.has(Vector2i(x, y)):
					return "Здесь не хватает пола"
	for w: Array in b["walls"]:
		if R < HM_R and (w[0] as Rect2).grow(0.06).intersects(me):
			return "Мешает стена"
		if int(w[2]) > 0 and float(w[4]) == 0.0:
			var g := HM_DOOR if int(w[2]) == 1 else HM_ARCH * 0.7
			if _dom_span(w[3], w[1], R * 0.5 - g, R * 0.5 + g, 1.1 if R == HM_R else 0.8, R).intersects(me):
				return "Так не пройти: здесь дверь" if int(w[2]) == 1 else "Так не пройти в соседнюю комнату"
	return ""

# стоит ли в этой точке мебель
func _dom_busy(b: Dictionary, p: Vector2) -> bool:
	for it: Dictionary in b["h"]["items"]:
		var t := _dom_half(int(it["k"]), int(it["q"]))
		if int(it["k"]) != 5 and Rect2(Vector2(float(it["x"]), float(it["z"])) - t, t * 2.0).grow(0.35).has_point(p):
			return true
	return false

# что под взглядом: мебель, а для разборки ещё комната и весь дом
func _dom_pick() -> Dictionary:
	var b := _dom_near(6.0)
	if b.is_empty():
		return {"ok": false, "why": "Подойди к своему дому"}
	var fw := _dom_look()
	var pp := player.global_position
	var best := {}
	var bs := 0.0
	for e: Dictionary in b["its"]:
		var v := _dom_item_pos(b, e["it"]) - pp
		v.y = 0.0
		var sc := fw.dot(v.normalized()) - v.length() * 0.2
		if v.length() < 3.2 and (sc > bs or best.is_empty() and v.length() < 1.2):
			bs = sc
			best = e
	if not best.is_empty():
		var why := ""
		if _dom_mode == "undo" and not (best["it"].get("inv", []) as Array).all(func(x: Dictionary) -> bool: return x.is_empty()):
			why = "В сундуке вещи: сначала достань их"
		return {"ok": why == "", "why": why, "b": b, "e": best}
	if _dom_mode == "move":
		return {"ok": false, "why": "Посмотри на мебель вблизи", "b": b}
	if (b["h"] as Dictionary).has("tiles"):
		return _dom_pick_piece(b)
	var rooms := _dom_rooms(b["h"])
	if rooms.size() == 1:
		var bad := "Сначала разбери мебель внутри" if not (b["h"]["items"] as Array).is_empty() else ""
		return {"ok": bad == "", "why": bad, "b": b, "all": true, "room": rooms[0]}
	var r := _dom_room_at(b, pp + fw * 2.0)
	if not rooms.has(r):
		r = _dom_room_at(b, pp)
	if not rooms.has(r):
		return {"ok": false, "why": "Посмотри на комнату или мебель", "b": b}
	var why := ""
	if not _dom_items_in(b, r).is_empty():
		why = "Сначала разбери мебель в этой комнате"
	elif r == Vector2i(int(b["h"]["door"][0]), int(b["h"]["door"][1])):
		why = "Комнату с дверью разбирают последней"
	elif not _dom_whole(rooms, r):
		why = "Без этой комнаты дом распадётся на части"
	return {"ok": why == "", "why": why, "b": b, "room": r}

func _dom_items_in(b: Dictionary, r: Vector2i) -> Array:
	return (b["h"]["items"] as Array).filter(func(it: Dictionary) -> bool: return Vector2i(floori(float(it["x"]) / HM_R), floori(float(it["z"]) / HM_R)) == r)

func _dom_whole(rooms: Array[Vector2i], without: Vector2i) -> bool:
	var left := rooms.filter(func(r: Vector2i) -> bool: return r != without)
	var seen := {left[0]: true}
	var q := [left[0]]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d: Vector2i in HM_SIDES:
			if left.has(c + d) and not seen.has(c + d):
				seen[c + d] = true
				q.append(c + d)
	return seen.size() == left.size()

func _dom_ghost_make() -> void:
	if is_instance_valid(_dom_ghost):
		_dom_ghost.queue_free()
	_dom_ghost = null
	if not _dom_plan.has("o"):
		return
	var g := Node3D.new()
	g.position = _dom_plan["o"]
	world_root.add_child(g)
	_dom_ghost = g
	if _dom_plan.has("tile") or _dom_plan.has("edge") or _dom_plan.has("roof"):
		_dom_ghost_piece(g)
	elif _dom_plan.has("it"):
		var it: Dictionary = _dom_plan["it"]
		g.position += Vector3(float(it["x"]), 0.02, float(it["z"]))
		g.rotation.y = float(it["q"]) * PI * 0.5
		_dom_furn(int(it["k"]), g, true)
	elif _dom_plan.has("h"):
		_dom_shell(g, {"h": _dom_plan["h"], "o": _dom_plan["o"], "deep": _dom_plan["deep"], "walls": _dom_walls(_dom_plan["h"])}, true)
	else:   # комната: дом без крыльца показывать незачем — только коробка с крышей
		var r: Vector2i = _dom_plan["room"]
		_vox_begin()
		_dom_bx(Rect2(Vector2(r) * HM_R, Vector2.ONE * HM_R), -float(_dom_plan["deep"]), _domd().wall_height, _domd().wall_color)
		var one: Array[Vector2i] = [r]
		_dom_roof(one, _domd().wall_height, _domd())
		_dom_flush(g, true)

func _dom_tint() -> void:
	if not is_instance_valid(_dom_ghost):
		return
	if _dom_mats.is_empty():
		for c: Color in [Color(1.0, 0.45, 0.35, 0.42), Color(0.5, 1.0, 0.65, 0.42)]:
			var m := StandardMaterial3D.new()
			m.albedo_color = c
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.emission_enabled = true
			m.emission = Color(c, 1.0) * 0.35
			_dom_mats.append(m)
	var want := _dom_mats[int(bool(_dom_plan["ok"]))]
	if _dom_ghost.has_meta("tint") and _dom_ghost.get_meta("tint") == want:
		return
	_dom_ghost.set_meta("tint", want)
	for n: Node in _dom_ghost.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).material_override = want
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# светлая коробка вокруг выбранного
func _dom_frame() -> void:
	if not is_instance_valid(_dom_mark):
		_dom_mark = MeshInstance3D.new()
		_dom_mark.mesh = BoxMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_dom_mark.material_override = m
		_dom_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(_dom_mark)
	_dom_mark.visible = _dom_plan.has("e") or _dom_plan.has("room") or _dom_plan.has("aabb")
	if not _dom_mark.visible:
		return
	(_dom_mark.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.85, 0.45, 0.3) if bool(_dom_plan["ok"]) else Color(1.0, 0.4, 0.3, 0.25)
	var b: Dictionary = _dom_plan["b"]
	if _dom_plan.has("aabb"):
		var bb: AABB = _dom_plan["aabb"]
		(_dom_mark.mesh as BoxMesh).size = bb.size
		_dom_mark.global_position = _dom_o(b) + bb.get_center()
	elif _dom_plan.has("e"):
		var it: Dictionary = _dom_plan["e"]["it"]
		var s := _dom_half(int(it["k"]), int(it["q"]))
		(_dom_mark.mesh as BoxMesh).size = Vector3(s.x * 2.0 + 0.12, 1.1, s.y * 2.0 + 0.12)
		_dom_mark.global_position = _dom_item_pos(b, it) + Vector3(0, 0.56, 0)
	else:
		(_dom_mark.mesh as BoxMesh).size = Vector3(HM_R - 0.5, 0.06, HM_R - 0.5)
		_dom_mark.global_position = _dom_mid(_dom_o(b), _dom_plan["room"]) + Vector3(0, 0.06, 0)

func _dom_back_text(p: HomePartDef) -> String:
	var n := _dom_needs(p) if p != null else {}
	return ", ".join(n.keys().map(func(id: String) -> String: return "%s: %d" % [_mat_title(id).to_lower(), int(n[id])]))

func _dom_prompt() -> String:
	var tail := "  ·  [Esc] Закончить"
	if not bool(_dom_plan.get("ok", false)):
		return String(_dom_plan.get("why", "")) + tail
	match _dom_mode:
		"place":
			var left := ""
			if _dom_part.kind > 5:
				var n := _dom_left(_dom_part)
				var need := _dom_needs(_dom_part)
				if not need.is_empty():
					n += _dom_part.gives * int(need.keys().map(func(id: String) -> int: return _mat_count(id) / int(need[id])).min())
				left = "  ·  хватит ещё на %d" % n
			return "[E] Поставить: %s" % _dom_part.title + left + tail
		"move":
			return "[E] Взять: %s" % _dom_item_title(_dom_plan["e"]["it"]) + tail
	if _dom_plan.has("e"):
		return "[E] Разобрать: %s. Вернётся %s" % [_dom_item_title(_dom_plan["e"]["it"]), _dom_back_text(_dom_def(int(_dom_plan["e"]["it"]["k"])))] + tail
	if _dom_plan.has("piece"):
		return "[E] Разобрать: %s" % _dom_def_title(int(_dom_plan["piece"])) + tail
	return "[E] Разобрать %s. Вернётся %s" % ["дом" if _dom_plan.has("all") else "эту комнату", _dom_back_text(_dom_def(0 if _dom_plan.has("all") else 1))] + tail

func _dom_item_title(it: Dictionary) -> String:
	return _dom_def_title(int(it["k"]))

func _dom_def_title(kind: int) -> String:
	var p := _dom_def(kind)
	return p.title if p != null else "часть дома"

# поставить, взять или разобрать то, что показано
func _dom_act() -> void:
	_dom_think()
	if not bool(_dom_plan.get("ok", false)):
		_say(String(_dom_plan.get("why", "")), 1.6)
		return
	match _dom_mode:
		"place":
			_dom_put()
		"move":
			var e: Dictionary = _dom_plan["e"]
			_dom_from = {"b": _dom_plan["b"], "it": e["it"]}
			_dom_part = _dom_def(int(e["it"]["k"]))
			_dom_mode = "place"
			(e["node"] as Node3D).hide()
			_dom_mark.queue_free()
			_dom_mark = null
			_dom_think()
		"undo":
			_dom_undo()

func _dom_put() -> void:
	var p := _dom_part
	var plan := _dom_plan
	var moved: Dictionary = _dom_from.get("it", {})
	if moved.is_empty():
		if not _dom_can(p):
			_say("Не хватает материалов", 1.6)
			return
		_dom_pay(p)
	if HM_PIECES.has(p.kind):
		_dom_put_piece(p, plan)
		return
	var h: Dictionary
	var at: Vector3
	match p.kind:
		0:
			h = plan["h"]
			_dom_saved().append(h)
			at = _dom_mid(plan["o"], Vector2i.ZERO)
		1:
			h = plan["b"]["h"]
			(h["rooms"] as Array).append([plan["room"].x, plan["room"].y])
			at = _dom_mid(plan["o"], plan["room"])
		_:
			h = plan["b"]["h"]
			var it: Dictionary = plan["it"]
			if not moved.is_empty():
				if not is_same(h, _dom_from["b"]["h"]):   # перенесли в другой дом
					var was: Dictionary = _dom_from["b"]["h"]
					_dom_del(was, moved)
					(h["items"] as Array).append(moved)
					_dom_redo(was)
				moved.merge(it, true)
			else:
				(h["items"] as Array).append(it)
			at = _dom_item_pos({"o": plan["o"]}, it)
			player.global_position += Vector3(plan["step"].x, 0.0, plan["step"].y)
	_dom_stop()
	_dom_redo(h)
	for i in (6 if p.kind < 2 else 1):
		_burst(at + Vector3(randf_range(-2.5, 2.5) if p.kind < 2 else 0.0, 0.4, randf_range(-2.5, 2.5) if p.kind < 2 else 0.0), Color(0.75, 0.62, 0.45), 8, 2.4)
	Audio.play("tent", at)
	if moved.is_empty():
		_log("Построено: %s" % p.title, Color(1.0, 0.85, 0.6))
	_recalc()
	_dom_store()

func _dom_del(h: Dictionary, it: Dictionary) -> void:
	var a: Array = h["items"]
	for i in range(a.size() - 1, -1, -1):
		if is_same(a[i], it):
			a.remove_at(i)

func _dom_give(it: Dictionary) -> void:
	if not _add_to_inv(it):
		_drop_item(player.global_position, it)

func _dom_undo() -> void:
	var b: Dictionary = _dom_plan["b"]
	var h: Dictionary = b["h"]
	var p: HomePartDef
	var rects: Array[Rect2] = []
	rects.append_array(b["rects"])
	if _dom_plan.has("piece"):
		p = _dom_def(int(_dom_plan["piece"]))
		_dom_cut_piece(h, _dom_plan)
	elif _dom_plan.has("e"):
		var it: Dictionary = _dom_plan["e"]["it"]
		p = _dom_def(int(it["k"]))
		if not (it.get("it", {}) as Dictionary).is_empty():
			_dom_give(it["it"])
		_dom_del(h, it)
	elif _dom_plan.has("all"):
		p = _dom_def(0)
		var all := _dom_saved()
		for i in range(all.size() - 1, -1, -1):
			if is_same(all[i], h):
				all.remove_at(i)
	else:
		p = _dom_def(1)
		var r: Vector2i = _dom_plan["room"]
		h["rooms"] = (h["rooms"] as Array).filter(func(x: Array) -> bool: return Vector2i(int(x[0]), int(x[1])) != r)
	var at := player.global_position
	_dom_redo(h, rects, not _dom_plan.has("piece") or int(_dom_plan["piece"]) == 6)
	# материалы возвращаются по стопкам: сколько потратили по нынешним ценам
	_dom_refund(p)
	_burst(at + _dom_look(), Color(0.75, 0.62, 0.45), 14, 2.6)
	Audio.play("tent", at)
	if p != null and not _dom_plan.has("piece"):
		_log("Разобрано: %s" % p.title, Color(1.0, 0.85, 0.6))
	if _dom_saved().is_empty():
		_dom_stop()
	_recalc()
	_dom_store()

# ───── ДОМ ИЗ ЧАСТЕЙ ─────

# плита пола: у своего дома — к ближайшему краю, иначе начало нового дома
func _dom_plan_floor() -> Dictionary:
	var at := player.global_position + _dom_look() * 2.4
	var b := _dom_near(5.0, "part")
	if not b.is_empty():
		var tiles := _dom_rooms(b["h"])
		var best := Vector2i.ZERO
		var bd := INF
		for r: Vector2i in tiles:
			for d: Vector2i in HM_SIDES:
				var m := _dom_mid(_dom_o(b), r + d, CELL)
				var far := Vector2(m.x - at.x, m.z - at.z).length()
				if far < bd and not tiles.has(r + d):
					bd = far
					best = r + d
		if bd < 3.0:
			var c0 := Vector2i(int(b["h"]["cell"][0]), int(b["h"]["cell"][1]))
			var g := _dom_ground(_dom_rect(_dom_o(b), best, CELL))
			var lo := minf(g.x, float(b["lo"]))
			var hi := maxf(g.y, float(b["hi"]))
			var why := _dom_land_bad(c0 + best, b, 1)
			if tiles.size() >= _domd().max_tiles:
				why = "В доме уже %d плит пола, больше нельзя" % tiles.size()
			elif why == "" and hi - lo > _domd().slope + 1.2:
				why = "Слишком круто, нужно место поровнее"
			var o := Vector3(_dom_o(b).x, hi + HM_UP, _dom_o(b).z)
			return {"ok": why == "", "why": why, "b": b, "tile": best, "o": o, "y": o.y, "deep": o.y - g.x + 0.4}
	var c := _cell_of(at)
	var key := [c, _dom_all.size(), "floor"]
	if key == _dom_seek_key and _dom_plan.has("tile"):
		return _dom_plan
	_dom_seek_key = key
	var why := ""
	for d: Vector2i in [Vector2i.ZERO] + HM_SIDES + [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var bad := _dom_land_bad(c + d, {}, 1)
		if d == Vector2i.ZERO:
			why = bad
		if bad == "":
			c += d
			why = ""
			break
	if _dom_saved().size() >= _domd().max_homes:
		why = "Домов уже %d, больше нельзя. Лишний можно разобрать" % _dom_saved().size()
	var o := Vector3(float(c.x) * CELL, 0.0, float(c.y) * CELL)
	var g := _dom_ground(_dom_rect(o, Vector2i.ZERO, CELL))
	o.y = g.y + HM_UP
	return {"ok": why == "", "why": why, "h": {"cell": [c.x, c.y], "tiles": [[0, 0]], "walls": [], "roof": [], "items": []}, "tile": Vector2i.ZERO, "o": o, "y": o.y, "deep": o.y - g.x + 0.4}

# края плит: ключ — [плита, 0 — северный край | 1 — западный]
func _dom_edges(r: Vector2i) -> Array[Vector3i]:
	return [Vector3i(r.x, r.y, 0), Vector3i(r.x + 1, r.y, 1), Vector3i(r.x, r.y + 1, 0), Vector3i(r.x, r.y, 1)]

func _dom_edge_mid(e: Vector3i) -> Vector2:
	return Vector2(float(e.x) + (0.5 if e.z == 0 else 0.0), float(e.y) + (0.0 if e.z == 0 else 0.5)) * CELL

func _dom_edge_rect(e: Vector3i) -> Rect2:
	return _dom_span(Vector2i(e.x, e.y), 0 if e.z == 0 else 3, 0.0, CELL, HM_T, CELL)

func _dom_edge_map(h: Dictionary) -> Dictionary:   # край → вид стены на нём
	var out := {}
	for w: Array in h["walls"]:
		out[Vector3i(int(w[0]), int(w[1]), int(w[2]))] = int(w[3])
	return out

func _dom_here(b: Dictionary) -> Vector2:   # герой от угла дома
	return Vector2(player.global_position.x - _dom_o(b).x, player.global_position.z - _dom_o(b).z)

# на какой край встанет стена: перед героем; другая стена там заменяется. Пусто — края рядом нет
func _dom_wall_edge(b: Dictionary, kind: int, pp: Vector2, fw: Vector2) -> Array[Vector3i]:
	var on := _dom_edge_map(b["h"])
	var out: Array[Vector3i] = []
	var bd := 2.6
	for r: Vector2i in _dom_rooms(b["h"]):
		for e: Vector3i in _dom_edges(r):
			var m := _dom_edge_mid(e)
			var far := m.distance_to(pp + fw * 1.4)
			if far < bd and int(on.get(e, 0)) != kind and (m - pp).dot(fw) > -0.1:
				bd = far
				out = [e]
	return out

func _dom_plan_wall(kind: int) -> Dictionary:
	var b := _dom_near(4.0, "part")
	if b.is_empty():
		return {"ok": false, "why": "Подойди к полу своего дома"}
	var fw := Vector2(_dom_look().x, _dom_look().z)
	var pp := _dom_here(b)
	var at := _dom_wall_edge(b, kind, pp, fw)
	if at.is_empty():
		return {"ok": false, "why": "Встань лицом к краю пола", "b": b}
	var best: Vector3i = at[0]
	var why := ""
	var q := _dom_edge_rect(best)
	for it: Dictionary in b["h"]["items"]:
		var t := _dom_half(int(it["k"]), int(it["q"]))
		if Rect2(Vector2(float(it["x"]), float(it["z"])) - t, t * 2.0).intersects(q.grow(0.6 if kind == 9 else 0.0)):
			why = "Мешает мебель"
	# герой на этом краю — отступит назад
	var step := pp
	var k := 0.0
	while k < 1.6 and q.grow(0.4).has_point(step):
		k += 0.1
		step = pp - fw * k
	if q.grow(0.4).has_point(step) or step != pp and _dom_in_wall(_dom_o(b) + Vector3(step.x, 0.0, step.y)):
		why = "Отойди на шаг"
	return {"ok": why == "", "why": why, "b": b, "edge": best, "o": _dom_o(b), "y": _dom_o(b).y, "step": step - pp}

func _dom_roof_held(r: Vector2i, roof: Array[Vector2i], on: Dictionary) -> bool:
	return _dom_edges(r).any(func(e: Vector3i) -> bool: return on.has(e)) or HM_SIDES.any(func(d: Vector2i) -> bool: return roof.has(r + d))

func _dom_plan_roof() -> Dictionary:
	var b := _dom_near(6.0, "part")
	if b.is_empty():
		return {"ok": false, "why": "Подойди к своему дому"}
	var fw := Vector2(_dom_look().x, _dom_look().z)
	var at := _dom_here(b) + fw * 1.4
	var roof := _dom_cells(b["h"]["roof"])
	var on := _dom_edge_map(b["h"])
	var best := Vector2i.ZERO
	var bd := INF
	var free := false
	for r: Vector2i in _dom_rooms(b["h"]):
		if roof.has(r):
			continue
		free = true
		var far := ((Vector2(r) + Vector2.ONE * 0.5) * CELL).distance_to(at)
		if far < bd and _dom_roof_held(r, roof, on):
			bd = far
			best = r
	if bd > 7.0:
		return {"ok": false, "why": "Крыша уже над всем полом" if not free else ("Сначала поставь стены: крыша держится на них" if bd == INF else "Подойди ближе"), "b": b}
	return {"ok": true, "why": "", "b": b, "roof": best, "o": _dom_o(b), "y": _dom_o(b).y}

func _dom_ghost_piece(g: Node3D) -> void:
	_vox_begin()
	if _dom_plan.has("tile"):
		_dom_sh_floor(null, [_dom_plan["tile"]] as Array[Vector2i], CELL, _dom_plan["deep"])
	elif _dom_plan.has("roof"):
		_dom_sh_top(g, null, [_dom_plan["roof"]] as Array[Vector2i], CELL)
	else:
		var e: Vector3i = _dom_plan["edge"]
		var tiles: Array = _dom_plan["b"]["h"]["tiles"]
		for w: Array in _dom_part_walls({"tiles": tiles, "walls": [[e.x, e.y, e.z, _dom_part.kind]]}):
			_dom_sh_wall(null, w, CELL)
			g.scale = Vector3.ONE * 1.002   # поверх стены, которую заменят
	_dom_flush(g, true)

func _dom_put_piece(p: HomePartDef, plan: Dictionary) -> void:
	var h: Dictionary = plan["h"] if plan.has("h") else plan["b"]["h"]
	var at: Vector3 = plan["o"]
	if plan.has("h"):
		_dom_saved().append(h)
		at += Vector3(1, 0, 1)
	elif plan.has("tile"):
		(h["tiles"] as Array).append([plan["tile"].x, plan["tile"].y])
		at = _dom_mid(at, plan["tile"], CELL)
	elif plan.has("roof"):
		(h["roof"] as Array).append([plan["roof"].x, plan["roof"].y])
		at = _dom_mid(at, plan["roof"], CELL) + Vector3(0, _domd().wall_height, 0)
	else:
		var e: Vector3i = plan["edge"]
		var was := int(_dom_edge_map(h).get(e, 0))
		if was > 0:   # другая стена на том же месте: прежняя возвращается
			_dom_wall_del(h, e)
			_dom_refund(_dom_def(was))
		(h["walls"] as Array).append([e.x, e.y, e.z, p.kind])
		at += Vector3(_dom_edge_mid(e).x, 1.0, _dom_edge_mid(e).y)
		player.global_position += Vector3(plan["step"].x, 0.0, plan["step"].y)
	var b := _dom_redo(h, [], plan.has("tile"))
	_dom_lift(b)
	_burst(at + Vector3(0, 0.3, 0), Color(0.75, 0.62, 0.45), 8, 2.0)
	Audio.play("tent", at)
	_recalc()
	_dom_store()
	# части ставят подряд, пока есть из чего
	_dom_ghost_key = ""
	_dom_seek_key = []
	_dom_plan = {}
	if not _dom_can(p):
		_dom_stop()
		_say("Материалы кончились", 1.6)
	else:
		_dom_think()

# пол лёг под ногами или поднялся: герой — на нём
func _dom_lift(b: Dictionary) -> void:
	if b.is_empty():
		return
	var pp := player.global_position
	for r: Rect2 in b["rects"]:
		if r.grow(0.5).has_point(Vector2(pp.x, pp.z)) and pp.y < _dom_o(b).y + 0.95 and pp.y > float(b["lo"]) - 1.0:
			player.global_position.y = _dom_o(b).y + 0.95
			return

func _dom_wall_del(h: Dictionary, e: Vector3i) -> void:
	h["walls"] = (h["walls"] as Array).filter(func(w: Array) -> bool: return Vector3i(int(w[0]), int(w[1]), int(w[2])) != e)

# вся ли крыша держится: от каждой её части по крыше можно дойти до стены
func _dom_roof_ok(roof: Array[Vector2i], on: Dictionary) -> bool:
	var q := roof.filter(func(r: Vector2i) -> bool: return _dom_edges(r).any(func(e: Vector3i) -> bool: return on.has(e)))
	var seen := {}
	for r: Vector2i in q:
		seen[r] = true
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d: Vector2i in HM_SIDES:
			if roof.has(c + d) and not seen.has(c + d):
				seen[c + d] = true
				q.append(c + d)
	return seen.size() == roof.size()

# что разобрать: стена вплотную перед героем, потом крыша над ним, потом пол
func _dom_pick_piece(b: Dictionary) -> Dictionary:
	var h: Dictionary = b["h"]
	var fw := Vector2(_dom_look().x, _dom_look().z)
	var pp := _dom_here(b)
	var on := _dom_edge_map(h)
	var roof := _dom_cells(h["roof"])
	var tiles := _dom_rooms(h)
	var wh := _domd().wall_height
	var out := {"ok": false, "why": "Посмотри на часть дома вблизи", "b": b}
	var bd := 1.7
	for e: Vector3i in on:
		var far := _dom_edge_mid(e).distance_to(pp + fw * 1.1)
		if far < bd and (_dom_edge_mid(e) - pp).dot(fw) > 0.0:
			bd = far
			var less := on.duplicate()
			less.erase(e)
			var ok := _dom_roof_ok(roof, less)
			var q := _dom_edge_rect(e).grow(0.1)
			out = {"ok": ok, "why": "" if ok else "На этой стене держится крыша: сначала разбери её", "b": b, "piece": on[e], "edge": e, "aabb": AABB(Vector3(q.position.x, 0.0, q.position.y), Vector3(q.size.x, wh, q.size.y))}
	if bool(out["ok"]):
		return out
	var near := func(a: Array[Vector2i], reach: float) -> Vector2i:
		var best := Vector2i.MAX
		var d := reach
		for r: Vector2i in a:
			var far := ((Vector2(r) + Vector2.ONE * 0.5) * CELL).distance_to(pp + fw * 1.2)
			if far < d:
				d = far
				best = r
		return best
	# крыша: с ближней части, без которой остальная не повиснет
	var may: Array[Vector2i] = []
	for r: Vector2i in roof:
		var less := roof.duplicate()
		less.erase(r)
		if _dom_roof_ok(less, on):
			may.append(r)
	var t: Vector2i = near.call(may, 5.0)
	if t != Vector2i.MAX:
		return {"ok": true, "why": "", "b": b, "piece": 10, "roof": t, "aabb": AABB(Vector3(float(t.x) * CELL, wh, float(t.y) * CELL), Vector3(CELL, 0.7, CELL))}
	if out.has("piece"):
		return out
	t = near.call(tiles, 2.6)
	if t == Vector2i.MAX:
		return out
	var why := ""
	var rc := Rect2(Vector2(t) * CELL, Vector2.ONE * CELL)
	for it: Dictionary in h["items"]:
		var s := _dom_half(int(it["k"]), int(it["q"]))
		if Rect2(Vector2(float(it["x"]), float(it["z"])) - s, s * 2.0).intersects(rc):
			why = "Сначала разбери мебель"
	for i in 4:
		if on.has(_dom_edges(t)[i]) and not tiles.has(t + HM_SIDES[i]):
			why = "Сначала разбери стену на этой плите"
	if roof.has(t):
		why = "Сначала разбери крышу"
	if why == "" and tiles.size() > 1 and not _dom_whole(tiles, t):
		why = "Без этой плиты дом распадётся на части"
	return {"ok": why == "", "why": why, "b": b, "piece": 6, "tile": t, "aabb": AABB(Vector3(rc.position.x, -0.05, rc.position.y), Vector3(CELL, 0.12, CELL))}

func _dom_cut_piece(h: Dictionary, plan: Dictionary) -> void:
	if plan.has("edge"):
		_dom_wall_del(h, plan["edge"])
		return
	var key := "tiles" if plan.has("tile") else "roof"
	var r: Vector2i = plan["tile"] if plan.has("tile") else plan["roof"]
	h[key] = (h[key] as Array).filter(func(x: Array) -> bool: return Vector2i(int(x[0]), int(x[1])) != r)
	if (h["tiles"] as Array).is_empty():
		var all := _dom_saved()
		for i in range(all.size() - 1, -1, -1):
			if is_same(all[i], h):
				all.remove_at(i)

# ───── КАМЕРА ВНУТРИ ─────
# Герой в доме — камера стоит где обычно, даже за стеной, а крыша и стены между ней и героем не рисуются (галочка open_inside).
# Тень от них остаётся, поэтому внутри по-прежнему свет фонаря, а не полдень.

func _dom_inside() -> Dictionary:
	if _dom_all.is_empty() or not surface or player == null:
		return {}
	var b := _dom_at(player.global_position)
	if b.is_empty():
		return {}
	var y := player.global_position.y - _dom_o(b).y
	return b if y > 0.3 and y < _domd().wall_height else {}

# ── дождь ──

# где над плитами крыша: у готового дома — над всеми комнатами
func _dom_roofed(h: Dictionary) -> Array[Vector2i]:
	return _dom_cells(h["roof"]) if h.has("roof") else _dom_rooms(h)

# сюда врагам хода нет. Плита под открытым небом — проходной двор
func _dom_shuts(h: Dictionary, r: Vector2i) -> bool:
	return not _domd().roof_shelter or not h.has("roof") or _dom_cells(h["roof"]).has(r)

# дом считается домом: над ним есть хоть кусок крыши
func _dom_shelter(b: Dictionary) -> bool:
	return not _domd().roof_shelter or not _dom_roofed(b["h"]).is_empty()

func _indoors(p: Vector3) -> bool:
	if not super(p):
		return false
	var b := _dom_at(p)
	return b.is_empty() or _dom_shuts(b["h"], _dom_room_at(b, p))

func _on_build(p: Vector3) -> bool:
	return super(p) or not _dom_at(p).is_empty()

func _rain_off(p: Vector3) -> bool:
	return super(p) and _dom_at(p).is_empty()

func _rain_roof(p: Vector3) -> bool:
	var b := _dom_at(p)
	return super(p) if b.is_empty() else _dom_roofed(b["h"]).has(_dom_room_at(b, p))

# под каждой крышей — невидимая коробка, капли в ней исчезают. Нет крыши — льёт на пол, стены ни при чём
func _dom_rain(b: Dictionary) -> void:
	var h: Dictionary = b["h"]
	var top := _domd().wall_height + 0.3
	for r: Rect2 in _dom_rects(Vector3.ZERO, _dom_roofed(h), b["R"]):
		var c := GPUParticlesCollisionBox3D.new()
		c.size = Vector3(r.size.x + 0.8, top + 0.5, r.size.y + 0.8)
		c.position = Vector3(r.get_center().x, (top - 0.5) * 0.5, r.get_center().y)
		(b["root"] as Node3D).add_child(c)

func _house_through() -> Array[RID]:
	var b := _dom_inside() if _domd().open_inside else {}
	var out := super()
	if not b.is_empty() and is_instance_valid(b["root"]):
		out.append((b["root"] as StaticBody3D).get_rid())
	return out

# после камеры, каждый кадр
func _crown_tick(delta: float) -> void:
	super(delta)
	if _dom_all.is_empty() or not is_instance_valid(world_root):
		return
	var me := _dom_inside() if _domd().open_inside and tp_on else {}
	for b: Dictionary in _dom_all:
		if not is_instance_valid(b["root"]):
			continue
		var on := not me.is_empty() and is_same(b, me)
		if b.has("top"):
			# крышу кладут — она видна насквозь, иначе не понять, где уже есть
			_dom_veil(b["top"], 0 if not on else (2 if _dom_mode == "place" and _dom_part.kind == 10 else 1))
		var eye := cam.global_position - _dom_o(b)
		var pp := player.global_position - _dom_o(b)
		for l: Dictionary in b["lines"]:
			var p := (pp.x if int(l["ax"]) == 1 else pp.z) - float(l["at"])
			var c := (eye.x if int(l["ax"]) == 1 else eye.z) - float(l["at"])
			_dom_veil(l["n"], 1 if on and c * signf(p) < 0.3 else 0)

# 0 — видно, 1 — не видно, но тень есть, 2 — полупрозрачно
func _dom_veil(n: Node3D, how: int) -> void:
	if int(n.get_meta("veil", 0)) == how:
		return
	n.set_meta("veil", how)
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.has_meta("shade"):
			gi.set_meta("shade", gi.cast_shadow)
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if how == 1 else gi.get_meta("shade")
		gi.transparency = 0.6 if how == 2 else 0.0

# ───── ЖИЗНЬ В ДОМЕ ─────

func _interact_text(it: Dictionary) -> String:
	match String(it["kind"]):
		"hm_build":
			return _dom_prompt()
		"hm_item":
			var e: Dictionary = it["it"]
			match int(e["k"]):
				2:
					return "[E] " + _sleep_word() if _sleep_ok() else "Кровать. Спать ещё рано"
				3:
					var n := (e.get("inv", []) as Array).filter(func(x: Dictionary) -> bool: return not x.is_empty()).size()
					return "[E] Открыть сундук%s" % ("  ·  вещей: %d" % n if n > 0 else "")
				4:
					var on: Dictionary = e.get("it", {})
					if not on.is_empty():
						return "[E] Забрать: %s" % _iname(on)
					var hand: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
					return "Возьми в руку то, что хочешь поставить" if hand.is_empty() else "[E] Поставить: %s" % _iname(hand)
				5:
					return _dom_nest_text(e)
	return super(it)

func _interact() -> void:
	var it := cur_interact
	match String(it.get("kind", "")):
		"hm_build":
			_dom_act()
			return
		"hm_item":
			var e: Dictionary = it["it"]
			match int(e["k"]):
				2:
					_dom_sleep(it)
				3:
					_dom_chest_open(it)
				4:
					var on: Dictionary = e.get("it", {})
					if not on.is_empty():
						if not _add_to_inv(on):
							_say("В рюкзаке нет места", 1.6)
							return
						e.erase("it")
					elif inv.size() > hot_sel and not (inv[hot_sel] as Dictionary).is_empty():
						var h: Dictionary = inv[hot_sel]
						var one: Dictionary = h.duplicate(true)
						if int(h.get("count", 1)) > 1:
							one["count"] = 1
							h["count"] = int(h["count"]) - 1
						else:
							inv[hot_sel] = {}
						e["it"] = _plain(one)
					else:
						return
					_dom_trophy(it)
					Audio.play("ui_click")
					_recalc()
					_dom_store()
				5:
					_dom_nest_use(e)
			return
	super()

# ── кровать ──

func _dom_sleep(it: Dictionary) -> void:
	if not _sleep_ok():
		_say("Ещё светло. Кровать дождётся ночи%s" % (" или дождя" if _camp().sleep_rain and _wx_active() else ""), 2.0)
		return
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]) and float(e["hp"]) > 0.0 and bool(e["aggro"]) and (e["node"] as Node3D).global_position.distance_to(player.global_position) < _domd().enemy_dist:
			_say("Рядом кто-то есть, не до сна", 2.0)
			return
	var b: Dictionary = it["hm"]
	if not _dom_shuts(b["h"], _dom_room_at(b, it["pos"])):
		_say("Над кроватью нет крыши", 2.0)
		return
	_dom_bed = [int(b["h"]["cell"][0]), int(b["h"]["cell"][1]), float(it["it"]["x"]), float(it["it"]["z"])]
	_dom_sleeping = true
	var dist := _camp().tent_enemy_dist
	_camp().tent_enemy_dist = 0.0   # стены: сонные враги снаружи не мешают
	_tent_use()
	_camp().tent_enemy_dist = dist
	_dom_sleeping = scr == "sleep"

func _sleep_pass() -> void:
	if not _dom_sleeping:
		super()
		_dom_slept = false
		return
	var amb := _ambushed
	var t: Variant = tent_at[4] if tent_at.size() > 4 else null
	_ambushed = true   # дома не будят
	super()
	_ambushed = amb
	if t != null:
		tent_at[4] = false   # просыпаться после гибели теперь здесь, а не в палатке
	set("_shelter_last", -1)
	_dom_slept = true
	_dom_sleeping = false

func _dom_bed_at() -> Vector3:
	if not _dom_slept or _dom_bed.size() < 4 or not _domd().bed_wake or int(get("_shelter_last")) >= 0:
		return Vector3.INF
	for b: Dictionary in _dom_all:
		if int(b["h"]["cell"][0]) == int(_dom_bed[0]) and int(b["h"]["cell"][1]) == int(_dom_bed[1]):
			for it: Dictionary in b["h"]["items"]:
				if int(it["k"]) == 2 and absf(float(it["x"]) - float(_dom_bed[2])) < 0.1 and absf(float(it["z"]) - float(_dom_bed[3])) < 0.1:
					return _dom_by_bed(b, it)
	return Vector3.INF

# где встать у кровати: середина комнаты, а в доме из частей — ближайшая свободная плита
func _dom_by_bed(b: Dictionary, it: Dictionary) -> Vector3:
	var at := Vector2(float(it["x"]), float(it["z"]))
	var R: float = b["R"]
	if R == HM_R:
		return _dom_mid(_dom_o(b), Vector2i((at / R).floor()))
	var best := _dom_item_pos(b, it) + Vector3(0, 0.8, 0)
	var bd := INF
	for r: Vector2i in _dom_rooms(b["h"]):
		var q := (Vector2(r) + Vector2.ONE * 0.5) * R
		if q.distance_to(at) < bd and not _dom_busy(b, q):
			bd = q.distance_to(at)
			best = _dom_o(b) + Vector3(q.x, 0.0, q.y)
	return best

var _dom_woke := false

func _tent_wake() -> bool:
	var p := _dom_bed_at() if surface else Vector3.INF
	if p == Vector3.INF:
		return super()
	player.global_position = p + Vector3(0, 1.0, 0)
	player.velocity = Vector3.ZERO
	fall_peak = p.y + 1.0
	_dom_woke = true
	return true

func _world_end_run(won: bool) -> bool:
	_dom_woke = false
	var r := super(won)
	if _dom_woke:
		_say("Ты снова дома, в своей кровати", 3.0, Color(1.0, 0.8, 0.65))
	return r

func _night_save(h: Dictionary) -> void:
	super(h)
	h["home_bed"] = _dom_bed.duplicate() if _dom_slept else []

func _night_load(h: Dictionary) -> void:
	super(h)
	_dom_bed = (h.get("home_bed", []) as Array).duplicate()
	_dom_slept = _dom_bed.size() == 4

# ── друг на лежанке ──

# В записи лежанки: fr — кто живёт, try — взят на пробу из пульта (дружбы с ним ещё нет), big — на пробу взрослым.

# живёт ли здесь кто-то: свой друг или пробный
func _dom_lives(e: Dictionary) -> bool:
	var id := String(e.get("fr", ""))
	return id != "" and _cr_def(id) != null and (_cr_friend(id) or bool(e.get("try", false)))

func _dom_nest_form(e: Dictionary) -> CreatureDef:
	var id := String(e["fr"])
	return _gr_form(_cr_def(id)) if bool(e.get("big", false)) and not _cr_friend(id) else _fr_form(id)

func _dom_nest_name(e: Dictionary) -> String:
	var id := String(e["fr"])
	return _dom_nest_form(e).title if not _cr_friend(id) and bool(e.get("big", false)) else _cr_name(id)

func _dom_nest_text(e: Dictionary) -> String:
	if _dom_lives(e):
		return ("[E] Отпустить домой: %s" if _fr_ids().has(String(e["fr"])) else "[E] Позвать с собой: %s") % _dom_nest_name(e)
	var id := _dom_nest_next()
	if id != "":
		return "[E] Поселить здесь: %s" % _cr_name(id)
	return "Лежанка свободна: у всех, кто с тобой, уже есть своя" if not _fr_ids().is_empty() else "Лежанка ждёт друга: подружись с кем-нибудь"

# кого поселить: сначала того, кто идёт рядом (и пробного тоже), потом остальных друзей без своего места
func _dom_nest_next() -> String:
	var busy := {}
	for h: Dictionary in _dom_saved():
		for it: Dictionary in h["items"]:
			if _dom_lives(it):
				busy[String(it["fr"])] = true
	for id: String in _fr_ids() + cr_book.keys().filter(_cr_friend):
		if not busy.has(id) and _cr_def(id) != null:
			return id
	return ""

# идти с героем или остаться дома. Проба из пульта от этого не кончается. false — рядом нет места
func _dom_nest_go(id: String, on: bool) -> bool:
	if _cr_friend(id) and cr_team.has(id) != on:
		var was: Variant = cr_trial
		_cr_take(id)
		cr_trial = was
	return _fr_ids().has(id) == on or _fr_trial_set(id, on)

func _dom_nest_use(e: Dictionary) -> void:
	if _dom_lives(e):
		var on := not _fr_ids().has(String(e["fr"]))
		if not on:
			e["big"] = _fr_form(e["fr"]) != _cr_def(e["fr"])
		if not _dom_nest_go(e["fr"], on):
			_say("С тобой уже идёт слишком много друзей", 1.6)
			return
		_log("%s %s" % [_dom_nest_name(e), "идёт с тобой" if on else "остаётся дома"], Color(1.0, 0.85, 0.6))
	else:
		var id := _dom_nest_next()
		if id == "":
			return
		e["fr"] = id
		e["try"] = not _cr_friend(id)
		e["big"] = _fr_form(id) != _cr_def(id)
		_dom_nest_go(id, false)
		_log("%s живёт у тебя дома" % _dom_nest_name(e), Color(1.0, 0.85, 0.6))
	_dom_store()

func _dom_nests_tick(b: Dictionary, delta: float) -> void:
	var near := player.global_position.distance_to(_dom_o(b)) < 45.0
	for e: Dictionary in b["nests"]:
		var id := String((e["it"] as Dictionary).get("fr", ""))
		var want := near and _crd().enabled and _dom_lives(e["it"]) and not _fr_ids().has(id)
		var form := _dom_nest_form(e["it"]) if want else null
		var lk: Variant = e.get("look")
		if lk != null and (not want or not is_instance_valid(lk) or e["look_def"] != form):
			if is_instance_valid(lk):
				(lk as Node).queue_free()
			e.erase("look")
			lk = null
		if want and lk == null:
			var n := CreatureLook.new()
			_cr_dress(n, form)
			(b["root"] as Node3D).add_child(n)
			var bk: Dictionary = cr_book.get(id, {})
			n.build(form, bool(bk.get("rare", false)) and bool(bk.get("shiny", false)), randf() * 6.0)
			n.position = (e["node"] as Node3D).position + Vector3(0, 0.17, 0)
			n.rotation.y = (e["node"] as Node3D).rotation.y + PI
			e["look"] = n
			e["look_def"] = form
			lk = n
		if lk != null:
			var c := lk as CreatureLook
			c.doze = move_toward(c.doze, 1.0 if _is_night() else 0.0, delta * 0.4)
			if c.doze < 0.5 and player.global_position.distance_to(c.global_position) < 3.5:
				c.cheer = maxf(c.cheer, 0.2) if not bool(e.get("hi", false)) else c.cheer
				e["hi"] = true
			elif player.global_position.distance_to(c.global_position) > 8.0:
				e["hi"] = false
			c.step(delta, 0.0)

# ── сундук ──

func _dom_chest_open(it: Dictionary) -> void:
	var e: Dictionary = it["it"]
	var a: Array = e.get("inv", [])
	while a.size() < _domd().chest_slots:
		a.append({})
	e["inv"] = a
	_dom_chest = e
	if hchest_ui == null:
		hchest_ui = (load("res://scenes/ui/home_chest.tscn") as PackedScene).instantiate()
		pause_ui.get_parent().add_child(hchest_ui)
		hchest_ui.take.connect(_dom_chest_take)
		hchest_ui.put.connect(_dom_chest_put)
		hchest_ui.closed.connect(_dom_chest_close)
	Audio.play("chest", it["pos"])
	_set_scr("hchest")
	_dom_chest_show()
	hchest_ui.show()

func _dom_chest_show() -> void:
	var row := func(it: Dictionary) -> Dictionary:
		if it.is_empty():
			return {}
		return {"title": _iname(it), "n": int(it.get("count", 1)), "icon": _item_icon(it), "tip": _item_desc(it)}
	hchest_ui.show_all(inv.map(row), HOTBAR, (_dom_chest["inv"] as Array).map(row))

func _dom_chest_take(i: int) -> void:
	var a: Array = _dom_chest["inv"]
	if i < 0 or i >= a.size() or (a[i] as Dictionary).is_empty():
		return
	if not _add_to_inv((a[i] as Dictionary).duplicate(true)):
		hchest_ui.note("В рюкзаке нет места")
		return
	a[i] = {}
	_dom_chest_after()

func _dom_chest_put(i: int) -> void:
	if i < 0 or i >= inv.size() or (inv[i] as Dictionary).is_empty():
		return
	var it: Dictionary = _plain(inv[i])
	var a: Array = _dom_chest["inv"]
	# к такой же стопке, а остаток или целиком — в пустую ячейку
	for x: Dictionary in a:
		if _stackable(x, it) and int(it.get("count", 1)) > 0:
			var k := mini(_stack_max(x) - int(x["count"]), int(it["count"]))
			x["count"] = int(x["count"]) + maxi(0, k)
			it["count"] = int(it["count"]) - maxi(0, k)
	if int(it.get("count", 1)) > 0:
		var free := a.find({})
		if free < 0:
			(inv[i] as Dictionary)["count"] = it.get("count", 1)
			hchest_ui.note("Сундук полон")
			_dom_chest_show()
			return
		a[free] = it
	inv[i] = {}
	_dom_chest_after()

func _dom_chest_after() -> void:
	hchest_ui.note("")
	Audio.play("ui_click")
	_recalc()
	_dom_chest_show()

func _dom_chest_close() -> void:
	_set_scr("play")
	_dom_store()

# ───── КАЖДЫЙ КАДР ─────

func _car_frame(delta: float) -> void:
	super(delta)
	if Game.menu_bg or player == null or not world_on or not is_instance_valid(world_root):
		return
	_dom_hot(delta)
	if _dom_mute and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_dom_mute = false
	if _dom_mode != "":
		if scr != "play" or not surface or driving or riding or swimming or player_hp <= 0.0 or not _dom_tab_on():
			_dom_stop_show()
		else:
			_dom_think()
	if not surface:
		return
	var night := _is_night()
	for b: Dictionary in _dom_all:
		if not is_instance_valid(b["root"]):
			continue
		var lit := (_domd().lamp_night if night else _domd().lamp_day)
		for l: OmniLight3D in b["lamps"]:
			l.light_energy = move_toward(l.light_energy, lit, delta)
		_dom_nests_tick(b, delta)
		var pp := player.global_position
		for hg: Dictionary in b["hs"]:
			var m: Vector3 = _dom_o(b) + (hg["at"] as Vector3)
			var open := Vector2(pp.x - m.x, pp.z - m.z).length() < 1.9 and absf(pp.y - m.y) < 3.0
			if not open:
				for f: Dictionary in _fr:
					if is_instance_valid(f.get("node")) and Vector2((f["node"] as Node3D).position.x - m.x, (f["node"] as Node3D).position.z - m.z).length() < 1.3:
						open = true
			hg["swing"] = move_toward(float(hg["swing"]), 1.0 if open else 0.0, delta * 3.2)
			(hg["n"] as Node3D).rotation.y = float(hg["yaw"]) + float(hg["turn"]) * smoothstep(0.0, 1.0, float(hg["swing"]))

# взятую и не поставленную мебель — на место
func _dom_stop_show() -> void:
	if _dom_from.has("b"):
		for e: Dictionary in _dom_from["b"]["its"]:
			if is_instance_valid(e["node"]):
				(e["node"] as Node3D).show()
	_dom_stop()

# галочку сняли или вернули, поменяли цвета и размеры — дома перестраиваются на ходу
var _dom_was_roof := true

func _dom_hot(delta: float) -> void:
	_dom_hot_t += delta
	if _dom_hot_t < 0.7:
		return
	_dom_hot_t = 0.0
	var md := ""
	if OS.has_feature("editor"):
		md = FileWatch.md5(HM_FILE)
		for f: String in Array(FileWatch.files(HM_DIR)):
			md += FileWatch.md5(HM_DIR + f)
		if _dom_md != "" and md != _dom_md:
			Game.reread(HM_FILE)
			for f: String in Array(FileWatch.files(HM_DIR)):
				Game.reread(HM_DIR + f)
			_dom_d = null
			_dom_parts_a = []
			_dom_was_on = not _dom_on()
	_dom_md = md
	if surface and (_dom_was_on != _dom_on() or _dom_was_roof != _domd().roof_shelter) and (scr == "play" or scr == "lab"):
		_dom_was_on = _dom_on()
		_dom_was_roof = _domd().roof_shelter
		_dom_rebuild()

func _dom_rebuild() -> void:
	_dom_stop_show()
	_surf_wait_all()
	var land: Array[Rect2] = []
	for b: Dictionary in _dom_all.duplicate():
		land.append_array(b["rects"])
		_dom_drop(b)
	if _dom_on():
		_dom_parts()
		for h: Dictionary in _dom_saved():
			var b := _dom_raise(h)
			_dom_all.append(b)
			land.append_array(b["rects"])
		_dom_purge()
	_dom_land(land)

# кнопка в P: всё для пробы
func _dom_trial() -> String:
	var got: Array[String] = []
	var sum := {}
	for p: HomePartDef in _dom_parts():
		var n := _dom_needs(p)
		var k := ceili(float({6: 9, 7: 8, 8: 4, 9: 2, 10: 9}.get(p.kind, 1)) / float(maxi(1, p.gives)))   # дом из частей: 3 на 3 плиты
		for id: String in n:
			sum[id] = int(sum.get(id, 0)) + int(n[id]) * k
	for id: String in sum:
		for i in int(sum[id]):
			if _need_litter(id) != null:
				lit_bag[id] = int(lit_bag.get(id, 0)) + 1
			else:
				_dom_give(_mat_item(id))
		got.append("%s: %d" % [_mat_title(id).to_lower(), int(sum[id])])
	return "В сумке прибавилось: " + ", ".join(got)
