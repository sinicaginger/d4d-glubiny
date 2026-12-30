extends "res://scripts/dungeon/12e_finds.gd"
# ЗАХВАЧЕННЫЕ МЕСТА: двор за сетчатым забором, вышка, щитки, наблюдатели на обходе, спящие стражи и люди, из которых качают радость.
# Виды — config/captured/*.tres (CapturedDef), включить и выключить все разом — world.tres → «Места на карте» → «Захваченные места».
# Порядок: прокрасться → погасить щитки (E) → отключить вышку (E) → по земле идёт волна, возвращая цвет.
# Освобождённые хранятся в герое (poi_done): "cap:x,y" — место, "cb:x,y:i" — щиток.
#
# План двора — в клетках от середины: x — вправо, z — вперёд, к воротам (ворота смотрят на деревню). Забор — квадрат CAP_R.

const CAP_R := 8                 # забор в стольких клетках от середины
const CAP_FENCE := 64            # слой столкновений сетки: герой и машина упираются, а взгляды, камера и стрелы проходят насквозь
const CAP_BOXES := [Vector2i(-7, 5), Vector2i(5, -5), Vector2i(0, -7)]
const CAP_CRATES := [[-5, 4, 3, 1], [4, 3, 1, 3], [-4, -6, 1, 3], [3, -3, 3, 1]]   # [x, z, ширина, длина]: укрытия
const CAP_PATHS := [
	[Vector2(-5, 6), Vector2(5, 6)],
	[Vector2(-6, 3), Vector2(-6, -2.5), Vector2(-2, -2.9), Vector2(-2, 2)],
	[Vector2(6, 5), Vector2(6, -2)]]
const CAP_LOOP := [false, true, false]   # обход по кругу или туда-обратно
const CAP_GUARDS := [Vector2i(-7, -7), Vector2i(7, -7), Vector2i(7, 7), Vector2i(-7, 2)]   # последние двое — подкрепление (12e3_tower_path.gd)
const CAP_PEOPLE := [Vector2i(-3, -6), Vector2i(-1, -6), Vector2i(1, -6), Vector2i(3, -6)]
const CAP_TANKS := [Vector2i(-2, -5), Vector2i(2, -5)]
const CAP_HOLE := -1             # прореха: левая сторона забора, эта клетка по z

var captured_places: Array = []  # {key, def, cell, o (середина двора), fw, sd, done, boxes, watch, guards, people, …}
var _cap_t := 0.0

func _cap_defs() -> Array:
	var out := []
	var dir := "res://config/captured/"
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var fs := Array(DirAccess.get_files_at(dir))
	fs.sort()
	for f: String in fs:
		var fn := f.trim_suffix(".remap")
		if fn.ends_with(".tres"):
			var d := load(dir + fn) as CapturedDef
			if d != null and d.enabled and d.count > 0:
				out.append(d)
	return out

# ───── РАССТАНОВКА ─────

# зовётся до деревьев и камней: земля под двором ровняется, клетки занимаются
func _surf_captured() -> void:
	captured_places.clear()
	nomob_cells.clear()
	_cap_blight()
	if not _wdef().on_captured:
		return
	var rng := RandomNumberGenerator.new()   # свой: остальной мир от этих мест не сдвигается
	rng.seed = hash("captured") + int(surf_loc.get("seed", 1))
	# отступ от деревни: все места сдвигаются на одно и то же, порядок «ферма, застава, копи» остаётся
	var push := _home_far(maxf(_wdef().captured_home, _tale_far()))
	if push > 0.0:
		var first := INF
		for d: CapturedDef in _cap_defs():
			Loading.tick()
			if not d.heart:
				first = minf(first, d.home_from)
		push = maxf(0.0, push - first)
	if not _cap_by_path(rng):   # порядок и расстояния задаёт config/tower_path.tres (12e3_tower_path.gd); выключен — как написано в самих местах
		for d: CapturedDef in _cap_defs():
			Loading.tick()
			if d.heart:
				continue
			for k in int(round(float(d.count) * _big_k())):
				var c := _cap_spot(d, rng, 1.0 if k < d.count else _big_k(), push)
				if c.x < 0:
					push_warning("Захваченное место «%s»: в этом мире нет подходящей ровной земли (home_from–home_to)" % d.title)
					break
				_cap_make(d, c, k)
	_cap_blight()
	print("Захваченные места: ", captured_places.size())

# far_k — большая карта: те, что сверх count, стоят по всему миру, а не только у дома
func _cap_spot(d: CapturedDef, rng: RandomNumberGenerator, far_k := 1.0, push := 0.0) -> Vector2i:
	var busy: Array = _busy_cells()
	for m: Dictionary in captured_places:
		busy.append(m["cell"])
	for cv: Dictionary in surf_caves:
		busy.append(cv["cell"])
	var from := d.home_from
	var to := maxf(d.home_from, d.home_to) * far_k
	if push > 0.0:   # на маленькой карте дальние места прижаты к краю, а не пропадают за ним
		to += push
		from = minf(from + push, maxf(_land_radius() * CELL * 0.7, _home_far(maxf(_wdef().captured_home, _tale_far()))))
	var lim := CAP_R + 6
	var best := Vector2i(-1, -1)
	var bd := INF
	for t in 900:
		var a := rng.randf() * TAU
		var r := lerpf(from, to, rng.randf()) / CELL
		var c := village_cell + Vector2i((Vector2.from_angle(a) * r).round())
		if c.x < lim or c.y < lim or c.x >= MAP_W - lim or c.y >= MAP_H - lim or not _reach(c) or not _surf_far(c, busy, 24.0):
			continue
		if wild_cell.x >= 0 and Vector2(c - wild_cell).length() < 22.0:
			continue
		var lo := INF
		var hi := -INF
		var ok := true
		for y in range(-CAP_R - 2, CAP_R + 3, 2):
			for x in range(-CAP_R - 2, CAP_R + 3, 2):
				var n := c + Vector2i(x, y)
				var i := _idx(n.x, n.y)
				if ok and (not _walk(n) or pool_map[i] == 1 or surf_road[i] == 1 or surf_props.has(n)):
					ok = false
				lo = minf(lo, _fh(n))
				hi = maxf(hi, _fh(n))
		if not ok or lo < _wdef().water_level + 0.8:
			continue
		# чем ровнее, тем лучше: меньше насыпь
		# шоссе: вышку видно с дороги, но двор не у самой обочины
		var off := _highway_dist(c) if _wdef().captured_by_highway else INF
		var sc := hi - lo + (clampf((off - 32.0) * 0.4, 0.0, 6.0) if off < INF else 0.0)
		if hi - lo < 9.0 and sc < bd:
			bd = sc
			best = c
			if bd < 1.5:
				break
	return best

func _cap_cell(p: Dictionary, q: Vector2i) -> Vector2i:
	return (p["cell"] as Vector2i) + (p["ci"] as Vector2i) * q.x + (p["cj"] as Vector2i) * q.y

# точка двора: метры вправо, вверх, вперёд
func _cap_at(p: Dictionary, x: float, y: float, z: float) -> Vector3:
	return (p["o"] as Vector3) + (p["sd"] as Vector3) * x + Vector3(0, y, 0) + (p["fw"] as Vector3) * z

func _cap_make(d: CapturedDef, c: Vector2i, k := 0) -> void:
	var tv := Vector2(village_cell - c)
	var cj := Vector2i(int(signf(tv.x)), 0) if absf(tv.x) > absf(tv.y) else Vector2i(0, int(signf(tv.y)))
	var ci := Vector2i(cj.y, -cj.x) * (-1 if d.mirror else 1)
	# ровная площадка: средняя высота
	var sum := 0.0
	var n := 0
	for y in range(-CAP_R, CAP_R + 1):
		for x in range(-CAP_R, CAP_R + 1):
			sum += _fh(c + Vector2i(x, y))
			n += 1
	var h := sum / float(n)
	var o := _cc(c)
	o.y = h
	var half := (float(CAP_R) + 1.0) * CELL
	_surf_flatten(Rect2(Vector2(o.x, o.z) - Vector2.ONE * half, Vector2.ONE * half * 2.0), h, 9.0)
	for y in range(-CAP_R - 5, CAP_R + 6):
		for x in range(-CAP_R - 5, CAP_R + 6):
			var q := c + Vector2i(x, y)
			if not _inb(q.x, q.y):
				continue
			if maxi(absi(x), absi(y)) <= CAP_R + 2:
				surf_props[q] = "captured"
			var fc := _cc(q)
			floor_h[_idx(q.x, q.y)] = _surf_raw(fc.x, fc.z)
	var key := "cap:" + _poi_key(c)
	var p := {"key": key, "def": d, "k": k, "cell": c, "o": o, "fw": Vector3(cj.x, 0, cj.y), "sd": Vector3(ci.x, 0, ci.y), "ci": ci, "cj": cj,
		"done": poi_done.has(key), "radius": d.blight_radius, "boxes": [], "watch": [], "guards": [], "people": [], "alarm": false, "unseen": 0.0,
		"wave": 0.0, "near": false, "lvl": d.level if d.level > 0 else _land_level(c)}
	_cap_made(p)
	captured_places.append(p)
	surf_marks.append({"cell": c, "kind": "captured", "poi": key, "captured": p, "radius": CAP_R + 2})
	_cap_fence(p)
	_cap_yard(p)
	_cap_tower(p)
	for i in mini(d.boxes, CAP_BOXES.size()):
		_cap_box(p, i)
	_cap_tower_state(p)

# ── места, которые дополняет 12e3_tower_path.gd ──
func _cap_by_path(_rng: RandomNumberGenerator) -> bool:
	return false

func _cap_made(_p: Dictionary) -> void:
	pass

func _cap_guard_n(p: Dictionary) -> int:
	return mini((p["def"] as CapturedDef).guards, 2)

# во сколько раз быстрее обычного замечают наблюдатели
func _cap_sharp(_p: Dictionary) -> float:
	return 1.0

# щитки и пульт сейчас под током?
func _cap_shut(_p: Dictionary) -> String:
	return ""

func _cap_near_text(p: Dictionary) -> String:
	return (p["def"] as CapturedDef).text_near

func _cap_outer(_p: Dictionary) -> void:
	pass

func _cap_freed_now(_p: Dictionary) -> void:
	pass

func _cap_words(_p: Dictionary, _i: int) -> String:
	return ""

# о каких местах сейчас просят жители
func _cap_ask() -> Array:
	return _cap_live()

func _cap_block(p: Dictionary, q: Vector2i) -> void:
	nomob_cells[_cap_cell(p, q)] = true

# ── забор ──
func _cap_fence(p: Dictionary) -> void:
	var d: CapturedDef = p["def"]
	var r := float(CAP_R) * CELL
	var hh := 3.2
	_vox_begin()
	_rl_as("metal")
	for i in range(-CAP_R, CAP_R + 1, 2):
		var x := float(i) * CELL
		for e: Vector2 in [Vector2(x, r), Vector2(x, -r), Vector2(r, x), Vector2(-r, x)]:
			if e.y == r and absf(e.x) < 1.0:
				continue   # ворота
			var a := _cap_at(p, e.x, 0, e.y)
			_vox_box(a + Vector3(-0.07, -0.5, -0.07), a + Vector3(0.07, hh, 0.07), d.metal)
	# столбы ворот повыше, с фонарём
	for s: float in [-1.0, 1.0]:
		var g := _cap_at(p, s * CELL, 0, r)
		_vox_box(g + Vector3(-0.16, -0.5, -0.16), g + Vector3(0.16, 4.2, 0.16), d.metal.darkened(0.2))
		_vox_box(g + Vector3(-0.2, 3.3, -0.2), g + Vector3(0.2, 3.7, 0.2), d.paint)
	_tbox(_cap_at(p, 0, 4.0, r), p["fw"], p["sd"], Vector3(-CELL, 0, -0.12), Vector3(CELL, 0.3, 0.12), d.metal.darkened(0.2))
	_rl_as()
	_vox_flush()
	# сетка: полотнища от угла до угла, кроме ворот и прорехи
	var holed: bool = d.hole
	var hz := float(CAP_HOLE) * CELL
	var spans: Array = [[Vector2(-r, r), Vector2(-CELL, r)], [Vector2(CELL, r), Vector2(r, r)], [Vector2(-r, -r), Vector2(r, -r)], [Vector2(r, -r), Vector2(r, r)]]
	if holed:
		spans.append_array([[Vector2(-r, -r), Vector2(-r, hz - 0.8)], [Vector2(-r, hz + 0.8), Vector2(-r, r)]])
	else:
		spans.append([Vector2(-r, -r), Vector2(-r, r)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Array in spans:
		_cap_net(p, st, s[0], s[1], 0.0, hh)
		_cap_solid(p, s[0], s[1], hh + 1.5)
	if holed:
		# над лазом сетка цела, внизу отогнута
		var a := Vector2(-r, hz - 0.8)
		var b := Vector2(-r, hz + 0.8)
		_cap_net(p, st, a, b, 1.35, hh)
		p["hole_body"] = _cap_solid(p, a, b, hh + 1.5)
		p["hole_at"] = _cap_at(p, -r, 0, hz)
		_vox_begin()
		_vox_box(_cap_at(p, -r, -0.3, hz) - Vector3(0.7, 0, 0.7), _cap_at(p, -r, 0.05, hz) + Vector3(0.7, 0, 0.7), Color(0.3, 0.24, 0.18))
		_vox_flush()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/chain_link.gdshader")
	m.set_shader_parameter("wire", d.metal.lightened(0.25))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(mi)
	p["net"] = m
	for i in range(-CAP_R, CAP_R + 1):
		_cap_block(p, Vector2i(i, -CAP_R))
		_cap_block(p, Vector2i(-CAP_R, i))
		_cap_block(p, Vector2i(CAP_R, i))
		if absi(i) > 0:
			_cap_block(p, Vector2i(i, CAP_R))

func _cap_net(p: Dictionary, st: SurfaceTool, a: Vector2, b: Vector2, y0: float, y1: float) -> void:
	var ln := a.distance_to(b)
	var pts := [[a, y0, 0.0], [b, y0, ln], [b, y1, ln], [a, y1, 0.0]]
	var u := b - a
	var nrm := ((p["sd"] as Vector3) * u.y - (p["fw"] as Vector3) * u.x).normalized()
	for i: int in [0, 1, 2, 0, 2, 3]:
		var q: Array = pts[i]
		st.set_uv(Vector2(q[2], q[1]))
		st.set_normal(nrm)
		st.add_vertex(_cap_at(p, (q[0] as Vector2).x, q[1], (q[0] as Vector2).y))

func _cap_solid(p: Dictionary, a: Vector2, b: Vector2, h: float) -> StaticBody3D:
	var m := (a + b) * 0.5
	var sx := absf(b.x - a.x) + 0.15
	var sz := absf(b.y - a.y) + 0.15
	var side: bool = absf((p["sd"] as Vector3).x) > 0.5
	var body := _static_box(_cap_at(p, m.x, h * 0.5 - 0.5, m.y), Vector3(sx if side else sz, h + 1.0, sz if side else sx))
	body.collision_layer = CAP_FENCE
	body.collision_mask = 0
	return body

# ── двор: ящики, баки, провода, будки ──
func _cap_yard(p: Dictionary) -> void:
	var d: CapturedDef = p["def"]
	var o: Vector3 = p["o"]
	_vox_begin()
	for cr: Array in CAP_CRATES:
		var x0 := (float(cr[0]) - 0.5) * CELL + 0.25
		var x1 := (float(int(cr[0]) + int(cr[2])) - 0.5) * CELL - 0.25
		var z0 := (float(cr[1]) - 0.5) * CELL + 0.25
		var z1 := (float(int(cr[1]) + int(cr[3])) - 0.5) * CELL - 0.25
		_rl_as("metal")
		_tbox(o, p["fw"], p["sd"], Vector3(x0, -0.3, z0), Vector3(x1, 2.3, z1), d.paint.darkened(0.25), true)
		# рёбра контейнера
		var along_x := x1 - x0 > z1 - z0
		var k := 0.5
		while k < (x1 - x0 if along_x else z1 - z0):
			if along_x:
				_tbox(o, p["fw"], p["sd"], Vector3(x0 + k, 0, z0 - 0.06), Vector3(x0 + k + 0.14, 2.2, z1 + 0.06), d.paint.darkened(0.42))
			else:
				_tbox(o, p["fw"], p["sd"], Vector3(x0 - 0.06, 0, z0 + k), Vector3(x1 + 0.06, 2.2, z0 + k + 0.14), d.paint.darkened(0.42))
			k += 0.55
		_tbox(o, p["fw"], p["sd"], Vector3(x0 - 0.08, 2.2, z0 - 0.08), Vector3(x1 + 0.08, 2.36, z1 + 0.08), d.metal)
		for x in int(cr[2]):
			for z in int(cr[3]):
				_cap_block(p, Vector2i(int(cr[0]) + x, int(cr[1]) + z))
	# баки: днище и крышка; внутри светится то, что выкачали
	p["joy"] = []
	for t: Vector2i in CAP_TANKS:
		var m := _cap_at(p, float(t.x) * CELL, 0, float(t.y) * CELL)
		for y: Array in [[-0.2, 0.35], [2.6, 2.9]]:
			_vox_box(m + Vector3(-0.85, y[0], -0.85), m + Vector3(0.85, y[1], 0.85), d.metal)
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			_vox_box(m + Vector3(s.x * 0.78 - 0.07, 0.3, s.y * 0.78 - 0.07), m + Vector3(s.x * 0.78 + 0.07, 2.65, s.y * 0.78 + 0.07), d.metal.darkened(0.2))
		_static_box(m + Vector3(0, 1.4, 0), Vector3(1.7, 3.0, 1.7))
		_cap_block(p, t)
		if not bool(p["done"]):
			var j := _mesh_box(world_root, m + Vector3(0, 1.45, 0), Vector3(1.3, 2.2, 1.3), d.joy, 1.1)
			(p["joy"] as Array).append(j)
	# трубы: от людей к бакам, от баков к вышке
	for q: Vector2i in CAP_PEOPLE:
		var side := -1.0 if q.x < 0 else 1.0
		_tbox(o, p["fw"], p["sd"], Vector3(float(q.x) * CELL - 0.06, 0.06, -11.0), Vector3(float(q.x) * CELL + 0.06, 0.18, -10.0), d.metal.lightened(0.1))
		_tbox(o, p["fw"], p["sd"], Vector3(minf(float(q.x), side * 2.0) * CELL, 0.06, -10.1), Vector3(maxf(float(q.x), side * 2.0) * CELL, 0.18, -9.98), d.metal.lightened(0.1))
	for s: float in [-1.0, 1.0]:
		_tbox(o, p["fw"], p["sd"], Vector3(s * 4.0 - 0.1, 0.05, -9.2), Vector3(s * 4.0 + 0.1, 0.25, -4.0), d.metal.lightened(0.1))
		_tbox(o, p["fw"], p["sd"], Vector3(minf(s * 4.0, s * 2.0), 0.05, -4.2), Vector3(maxf(s * 4.0, s * 2.0), 0.25, -4.0), d.metal.lightened(0.1))
	# будки стражей
	for g: Vector2i in CAP_GUARDS.slice(0, 2):
		var m := _cap_at(p, float(g.x) * CELL, 0, float(g.y) * CELL)
		_vox_box(m + Vector3(-0.95, -0.2, -0.95), m + Vector3(0.95, 0.08, 0.95), d.metal.darkened(0.3))
	_rl_as()
	_vox_flush()

# ── вышка ──
func _cap_strut(a: Vector3, b: Vector3, t: float, col: Color) -> void:
	_rl_part(["strut", a, b, t, col, "metal"])
	_rl_as("-")
	var n := maxi(1, int(ceil(a.distance_to(b) / t)))
	for i in n + 1:
		var q := a.lerp(b, float(i) / float(n)).snapped(Vector3.ONE * t * 0.5)
		_vox_box(q - Vector3.ONE * t * 0.5, q + Vector3.ONE * t * 0.5, col)
	_rl_as("metal")

# решётка вышки; k — во сколько раз толще прутья
func _cap_lattice(m: Vector3, d: CapturedDef, k: float) -> void:
	var H := d.tower_height
	var w0 := 2.2
	var w1 := 0.75
	var sec := 3.5
	var y := 0.4
	while y < H - 0.1:
		var y2 := minf(H, y + sec)
		var a := lerpf(w0, w1, y / H)
		var b := lerpf(w0, w1, y2 / H)
		var cs := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		for i in 4:
			var u: Vector2 = cs[i]
			var v: Vector2 = cs[(i + 1) % 4]
			_cap_strut(m + Vector3(u.x * a, y, u.y * a), m + Vector3(u.x * b, y2, u.y * b), 0.28 * k, d.metal)
			_cap_strut(m + Vector3(u.x * a, y, u.y * a), m + Vector3(v.x * b, y2, v.y * b), 0.16 * k, d.metal.lightened(0.08))
			_cap_strut(m + Vector3(u.x * b, y2, u.y * b), m + Vector3(v.x * b, y2, v.y * b), 0.2 * k, d.paint if int(y / sec) % 2 == 0 else d.metal)
		y = y2

const CAP_FAR := 180.0   # дальше этого — вышка для дали, м

# вышка для дали: прутья толще и голова крупнее, видна сквозь дымку, наверху горит огонь (погасла — не горит)
func _cap_tower_far(p: Dictionary, m: Vector3) -> void:
	var d: CapturedDef = p["def"]
	var H := d.tower_height
	_vox_begin()
	_cap_lattice(Vector3.ZERO, d, 2.6)
	_vox_box(Vector3(-2.2, H, -2.2), Vector3(2.2, H + 3.4, 2.2), d.metal.darkened(0.2))
	var tw := _vox_flush()
	var fire := BoxMesh.new()
	fire.size = Vector3.ONE * 2.4
	var fm := MeshInstance3D.new()
	fm.mesh = fire
	world_root.add_child(fm)
	fm.position = m + Vector3(0, H + 5.2, 0)
	fm.material_override = _mat_far_fire(d.glow)
	p["far_fire"] = fm
	var all: Array[MeshInstance3D] = [fm]
	if tw != null:
		tw.position = m
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/great_tree.gdshader")
		tw.material_override = mat
		all.append(tw)
	for mi in all:
		mi.visibility_range_begin = CAP_FAR
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _mat_far_fire(col: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/great_tree.gdshader")
	mat.set_shader_parameter("tint", col)
	mat.set_shader_parameter("glow", 2.5)
	mat.set_shader_parameter("far_seen", 1.6)
	return mat

func _cap_tower(p: Dictionary) -> void:
	var d: CapturedDef = p["def"]
	var m := _cap_at(p, 0, 0, -CELL)
	var H := d.tower_height
	_vox_begin()
	_rl_as("stone")
	_vox_box(m + Vector3(-2.8, -0.6, -2.8), m + Vector3(2.8, 0.45, 2.8), Color(0.42, 0.42, 0.43))
	_rl_as("metal")
	_cap_lattice(m, d, 1.0)
	# площадка наверху
	_vox_box(m + Vector3(-1.7, H, -1.7), m + Vector3(1.7, H + 0.25, 1.7), d.metal.darkened(0.2))
	for s: Vector2 in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(-1.6, 1.6), Vector2(1.6, 1.6)]:
		_vox_box(m + Vector3(s.x - 0.06, H, s.y - 0.06), m + Vector3(s.x + 0.06, H + 1.1, s.y + 0.06), d.metal)
	# пульт у подножия, лицом к воротам
	_tbox(m, p["fw"], p["sd"], Vector3(-0.75, 0.3, 2.35), Vector3(0.75, 1.5, 2.85), d.paint.darkened(0.2))
	_tbox(m, p["fw"], p["sd"], Vector3(-0.65, 1.5, 2.45), Vector3(0.65, 1.62, 2.85), d.metal)
	_rl_as()
	_vox_flush()
	_static_box(m + Vector3(0, 0.0, 0), Vector3(5.6, 0.9, 5.6))
	_static_box(m + Vector3(0, H * 0.5, 0), Vector3(3.6, H, 3.6))
	for x in range(-1, 2):
		for z in range(-2, 1):
			_cap_block(p, Vector2i(x, z))
	_cap_tower_far(p, m)
	# голова: крутится, один большой глаз и тарелки
	var head := Node3D.new()
	head.position = m + Vector3(0, H + 1.6, 0)
	world_root.add_child(head)
	_vox_begin()
	_rl_as("metal")
	_vox_box(Vector3(-0.9, -0.9, -1.0), Vector3(0.9, 0.9, 0.8), d.metal.darkened(0.15))
	_vox_box(Vector3(-1.15, 0.9, -1.1), Vector3(1.15, 1.1, 1.2), d.paint)
	_vox_box(Vector3(-0.1, 1.1, -0.1), Vector3(0.1, 4.2, 0.1), d.metal)
	for s: float in [-1.0, 1.0]:   # тарелки по бокам
		for k in 3:
			var rr := 0.45 + 0.28 * float(k)
			var x := s * (1.0 + 0.22 * float(k))
			_vox_box(Vector3(minf(x, x + s * 0.2), -rr, -rr), Vector3(maxf(x, x + s * 0.2), rr, rr), d.metal.lightened(0.12 * float(k)))
	_rl_as()
	var hm := _vox_flush(head)
	if hm != null:
		hm.material_override = _own_mat() if not _rl_buildings_on() else hm.material_override
	p["head"] = head
	p["eye"] = _mesh_box(head, Vector3(0, 0, 0.85), Vector3(1.15, 0.8, 0.12), d.glow, 3.0)
	p["blink"] = _mesh_box(head, Vector3(0, 4.3, 0), Vector3.ONE * 0.45, d.glow, 3.0)
	var l := OmniLight3D.new()
	l.omni_range = 26.0
	l.light_energy = 3.0
	l.light_color = d.glow
	l.position = m + Vector3(0, minf(H * 0.35, 9.0), 0) + (p["fw"] as Vector3) * 3.5
	world_root.add_child(l)
	p["lamp"] = l
	p["screen"] = _mesh_box(world_root, m + (p["fw"] as Vector3) * 2.88 + Vector3(0, 1.0, 0), Vector3(0.9 if absf((p["sd"] as Vector3).x) > 0.5 else 0.06, 0.5, 0.9 if absf((p["sd"] as Vector3).z) > 0.5 else 0.06), d.glow, 2.0)
	if not bool(p["done"]):
		var it := {"kind": "captured", "part": "tower", "cap": p, "pos": m + (p["fw"] as Vector3) * 3.1 + Vector3(0, 0.9, 0), "node": head}
		interacts.append(it)
		p["it"] = it

func _cap_box(p: Dictionary, i: int) -> void:
	var d: CapturedDef = p["def"]
	var q: Vector2i = CAP_BOXES[i]
	var m := _cap_at(p, float(q.x) * CELL, 0, float(q.y) * CELL)
	_vox_begin()
	_rl_as("metal")
	_vox_box(m + Vector3(-0.45, -0.3, -0.45), m + Vector3(0.45, 0.25, 0.45), d.metal.darkened(0.3))
	_vox_box(m + Vector3(-0.38, 0.25, -0.38), m + Vector3(0.38, 1.75, 0.38), d.paint)
	_vox_box(m + Vector3(-0.44, 1.75, -0.44), m + Vector3(0.44, 1.87, 0.44), d.metal)
	_vox_box(m + Vector3(-0.07, 1.87, -0.07), m + Vector3(0.07, 2.6, 0.07), d.metal)
	_rl_as()
	_vox_flush()
	_static_box(m + Vector3(0, 0.9, 0), Vector3(0.9, 1.9, 0.9))
	_cap_block(p, q)
	# провод по земле к вышке: светится, пока щиток работает
	var wire := Node3D.new()
	world_root.add_child(wire)
	var to := _cap_at(p, clampf(float(q.x) * CELL, -2.6, 2.6), 0.09, clampf(float(q.y) * CELL, -4.6, 0.6))
	var from := m + Vector3(0, 0.09, 0)
	var corner := Vector3(from.x, from.y, to.z)
	for s: Array in [[from, corner], [corner, to]]:
		var v: Vector3 = (s[1] as Vector3) - (s[0] as Vector3)
		if v.length() > 0.2:
			_mesh_box(wire, ((s[0] as Vector3) + (s[1] as Vector3)) * 0.5, Vector3(absf(v.x) + 0.09, 0.07, absf(v.z) + 0.09), d.glow, 1.6)
	var lamp := _mesh_box(world_root, m + Vector3(0, 2.7, 0), Vector3.ONE * 0.26, d.glow, 3.0)
	var glow_n := Node3D.new()
	glow_n.position = m
	world_root.add_child(glow_n)
	var l := _find_lamp(glow_n, 2.2, d.glow, 1.6, 6.0)
	var key := "cb:%s:%d" % [_poi_key(p["cell"]), i]
	var b := {"i": i, "key": key, "pos": m, "wire": wire, "lamp": lamp, "light": l, "on": not bool(p["done"]) and not poi_done.has(key)}
	(p["boxes"] as Array).append(b)
	if bool(b["on"]):
		b["it"] = {"kind": "captured", "part": "box", "cap": p, "box": b, "pos": m + Vector3(0, 0.9, 0), "node": lamp}
		interacts.append(b["it"])
	_cap_box_show(p, b)

func _cap_box_show(p: Dictionary, b: Dictionary) -> void:
	var d: CapturedDef = p["def"]
	var on: bool = b["on"]
	var mat := _mat(d.glow, 2.0) if on else _mat(Color(0.12, 0.12, 0.13))
	(b["lamp"] as MeshInstance3D).material_override = mat
	(b["light"] as OmniLight3D).visible = on
	for ch: Node in (b["wire"] as Node3D).get_children():
		(ch as MeshInstance3D).material_override = mat

func _cap_boxes_on(p: Dictionary) -> int:
	return (p["boxes"] as Array).filter(func(b: Dictionary) -> bool: return bool(b["on"])).size()

# свет вышки: работает, тревога, погасла
func _cap_tower_state(p: Dictionary) -> void:
	var d: CapturedDef = p["def"]
	var col := d.alarm_color if bool(p["alarm"]) else d.glow
	var mat := _mat(Color(0.1, 0.1, 0.11)) if bool(p["done"]) else _mat(col, 3.5)
	for k: String in ["eye", "blink", "screen"]:
		(p[k] as MeshInstance3D).material_override = mat
	if bool(p["done"]):
		(p["screen"] as MeshInstance3D).material_override = _mat(d.joy, 1.2)
	var l: OmniLight3D = p["lamp"]
	l.light_color = d.joy if bool(p["done"]) else col
	l.visible = not bool(p["done"])
	if is_instance_valid(p.get("far_fire")):
		(p["far_fire"] as Node3D).visible = not bool(p["done"])

# ───── ЖИВЫЕ: наблюдатели, стражи, люди (после врагов мира) ─────

func _captured_people() -> void:
	player.collision_mask |= CAP_FENCE
	for p: Dictionary in captured_places:
		var d: CapturedDef = p["def"]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(p["cell"]) + int(surf_loc.get("seed", 1))
		for i in mini(d.people, CAP_PEOPLE.size()):
			_cap_person(p, i, rng)
		if bool(p["done"]):
			continue
		_cap_crew_put(p)

# наблюдатели и стражи одного места
func _cap_crew_put(p: Dictionary) -> void:
	var d: CapturedDef = p["def"]
	if Game.enemy_defs.has(d.watcher_enemy):
		for i in mini(d.watchers, CAP_PATHS.size()):
			_cap_watcher(p, i)
	if Game.enemy_defs.has(d.guard_enemy):
		for i in mini(_cap_guard_n(p), CAP_GUARDS.size()):
			var g: Vector2i = CAP_GUARDS[i]
			var e := _cap_enemy(p, d.guard_enemy, _cap_at(p, float(g.x) * CELL, 0, float(g.y) * CELL))
			if not e.is_empty():
				e["dormant"] = true
				e["wake_r"] = 0.0
				(p["guards"] as Array).append(e)
	_cap_outer(p)

func _cap_enemy(p: Dictionary, kind: String, at: Vector3) -> Dictionary:
	var e := _spawn_enemy(at, kind, int(p["lvl"]))
	if e.is_empty():
		return e
	at.y = _surf_h(at)
	(e["node"] as Node3D).global_position = at
	e["gy"] = at.y
	e["home"] = at
	e["wander"] = at
	e["cap"] = p
	return e

func _cap_watcher(p: Dictionary, i: int) -> void:
	var path: Array[Vector3] = []
	for v: Vector2 in CAP_PATHS[i]:
		path.append(_cap_at(p, v.x * CELL, 0, v.y * CELL))
	_cap_watcher_on(p, (p["def"] as CapturedDef).watcher_enemy, path, CAP_LOOP[i], i)

# наблюдатель на обходе по точкам path: loop — по кругу, иначе туда и обратно. Им же пользуется хайвей (12e4_skyway_guard.gd)
func _cap_watcher_on(p: Dictionary, kind: String, path: Array[Vector3], loop: bool, i: int) -> Dictionary:
	var d: CapturedDef = p["def"]
	var e := _cap_enemy(p, kind, path[0])
	if e.is_empty():
		return e
	var dir := path[1] - path[0]
	var cone := MeshInstance3D.new()
	cone.mesh = _cap_cone(d.see_far, deg_to_rad(d.see_angle))
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/watch_cone.gdshader")
	m.set_shader_parameter("far_m", d.see_far)
	cone.material_override = m
	cone.top_level = true
	(e["node"] as Node3D).add_child(cone)
	e["watch"] = {"path": path, "loop": loop, "i": 1, "step": 1, "wait": 0.0, "susp": 0.0, "yaw": atan2(dir.x, dir.z), "want": atan2(dir.x, dir.z),
		"goal": Vector3.INF, "goal_t": 0.0, "field": PackedInt32Array(), "back": false, "cone": cone, "mat": m, "ph": float(i) * 1.7}
	(p["watch"] as Array).append(e)
	return e

# плоский веер луча: от ног вперёд (+Z)
func _cap_cone(far: float, ang: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	for i in n:
		var a := -ang * 0.5 + ang * float(i) / float(n)
		var b := -ang * 0.5 + ang * float(i + 1) / float(n)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(b), 0, cos(b)) * far)
		st.add_vertex(Vector3(sin(a), 0, cos(a)) * far)
	return st.commit()

# ── человек: пока вышка работает — серый и ссутуленный ──
func _cap_person(p: Dictionary, i: int, rng: RandomNumberGenerator) -> void:
	if not ResourceLoader.exists("res://models/hero_rig.tscn"):
		return
	var q: Vector2i = CAP_PEOPLE[i]
	var at := _cap_at(p, float(q.x) * CELL, 0, float(q.y) * CELL)
	at.y = _surf_h(at)
	var root := Node3D.new()
	root.position = at
	world_root.add_child(root)
	var model := (load("res://models/hero_rig.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(model)
	model.scale = Vector3.ONE * CFG.hero_model_scale
	model.set("anim_fps", float(CFG.anim_fps))
	var fw: Vector3 = p["fw"]
	model.rotation.y = atan2(fw.x, fw.z) + (0.0 if bool(model.get("front_z")) else PI)
	var body := _static_box(at + Vector3(0, 0.9, 0), Vector3(0.6, 1.8, 0.6))
	if "ignore" in model:
		model.set("ignore", [body.get_rid()] as Array[RID])
	var look := _npc_look(rng, rng.randf() < 0.5, Color.from_hsv(rng.randf(), 0.55, 0.75))
	var m := {"i": i, "node": root, "model": model, "look": look, "free": false}
	(p["people"] as Array).append(m)
	_cap_block(p, q)
	interacts.append({"kind": "captured", "part": "man", "cap": p, "man": m, "pos": at + Vector3(0, 0.9, 0), "node": root})
	_cap_person_show(m, bool(p["done"]))

func _cap_person_show(m: Dictionary, free: bool) -> void:
	m["free"] = free
	var model: Node3D = m["model"]
	var look: HeroLookDef = m["look"]
	if look != null:
		if not free:
			look = look.duplicate() as HeroLookDef
			for k: String in ["skin", "hair", "shirt", "trim", "pants", "boots", "belt_color"]:
				var c: Color = look.get(k)
				var g := c.get_luminance() * 0.8
				look.set(k, c.lerp(Color(g, g, g * 1.04), 0.92))
		HeroVox.apply(model, look, call("_vs_material", true))
		_far_people(model)
	model.set("sneak_crouch", 0.07)
	model.set("sneak_lean", 0.5)
	model.set("sneak", 0.0 if free else 1.0)

# ───── НАБЛЮДАТЕЛЬ: обход, подозрение ─────

# вместо обычного «бродит и смотрит» (10_enemies.gd). Возвращает, где он теперь стоит
func _watch_tick(e: Dictionary, pos: Vector3, delta: float) -> Vector3:
	var w: Dictionary = e["watch"]
	var p: Dictionary = e["cap"]
	var d: CapturedDef = p["def"]
	var pp := player.global_position
	var to := pp - pos
	var flat := Vector2(to.x, to.z)
	var dist := flat.length()
	var seen := false
	var invis := timed.has("invis")
	if not invis and dist < d.see_far and absf(to.y - 0.9) < 6.0 and scr == "play":
		var off := absf(angle_difference(float(w["yaw"]), atan2(to.x, to.z)))
		if off < deg_to_rad(d.see_angle) * 0.5 and _los(pos + Vector3(0, 1.5, 0), pp + Vector3(0, -0.5 if sneaking else 0.3, 0)):
			seen = true
	if seen:
		var k := lerpf(2.2, 0.7, dist / d.see_far) * (d.see_sneak if sneaking else 1.0) * _cap_sharp(p)
		w["susp"] = float(w["susp"]) + delta / maxf(0.05, d.see_time) * k
		w["goal"] = _cap_ground(pp)
		w["goal_t"] = 7.0
		w["field"] = PackedInt32Array()
		w["want"] = atan2(to.x, to.z)
	else:
		var hv := Vector2(player.velocity.x, player.velocity.z).length()
		if not invis and not sneaking and not driving and dist < d.hear and hv > 0.8 and absf(to.y) < 3.0 and _los(pos + Vector3(0, 1.5, 0), pp):
			w["susp"] = maxf(float(w["susp"]), 0.35)
			_watch_go_look(e, pp, 4.0)
		w["susp"] = maxf(0.0, float(w["susp"]) - delta * 0.3)
	if float(w["susp"]) >= 1.0:
		_alert(e)
		return pos
	# куда идёт
	w["yaw"] = lerp_angle(float(w["yaw"]), float(w["want"]), 1.0 - exp(-delta * 4.0))
	if seen and float(w["susp"]) > 0.25:
		return pos   # замер и вглядывается
	var goal: Vector3 = w["goal"]
	var spd := d.walk_speed * (1.5 if bool(p["alarm"]) else 1.0)
	if float(w.get("hear_t", 0.0)) > 0.0:
		w["hear_t"] = float(w["hear_t"]) - delta
		return pos
	if goal != Vector3.INF:
		w["goal_t"] = float(w["goal_t"]) - delta
		var left := Vector2(goal.x - pos.x, goal.z - pos.z).length()
		if left < 1.6 or float(w["goal_t"]) <= 0.0 or bool(w.get("stuck", false)):
			# дошёл (или не пройти): оглядывается и возвращается на обход
			w["look_t"] = float(w.get("look_t", 3.0)) - delta
			w["want"] = float(w["want"]) + sin(_t * 1.6 + float(w["ph"])) * delta * 1.6
			if float(w["look_t"]) <= 0.0:
				w.erase("look_t")
				w.erase("stuck")
				w["goal"] = Vector3.INF
				w["back"] = true
				w["field"] = PackedInt32Array()
			return pos
		return _watch_walk(e, pos, goal, spd * 1.25, delta)
	if float(w["wait"]) > 0.0:
		w["wait"] = float(w["wait"]) - delta
		w["want"] = float(w["base"]) + sin((d.stop_time - float(w["wait"])) / maxf(0.1, d.stop_time) * TAU) * 0.8
		return pos
	var path: Array[Vector3] = w["path"]
	var at := path[int(w["i"])]
	if Vector2(at.x - pos.x, at.z - pos.z).length() < 0.35:
		w["wait"] = d.stop_time
		w["base"] = w["want"]
		w["back"] = false
		w["field"] = PackedInt32Array()
		if bool(w["loop"]):
			w["i"] = (int(w["i"]) + 1) % path.size()
		else:
			if int(w["i"]) + int(w["step"]) >= path.size() or int(w["i"]) + int(w["step"]) < 0:
				w["step"] = -int(w["step"])
			w["i"] = int(w["i"]) + int(w["step"])
		return pos
	return _watch_walk(e, pos, at, spd, delta) if bool(w["back"]) else _watch_step(e, pos, at, spd, delta)

func _cap_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, _surf_h(p), p.z)

func _watch_step(e: Dictionary, pos: Vector3, at: Vector3, spd: float, delta: float) -> Vector3:
	var v := Vector3(at.x - pos.x, 0, at.z - pos.z)
	if v.length() < 0.01:
		return pos
	var w: Dictionary = e["watch"]
	w["want"] = atan2(v.x, v.z)
	return _emove(e, pos, v.normalized() * minf(spd * delta, v.length()))

# идёт в обход ящиков: поле шагов от цели (считается один раз на цель)
func _watch_walk(e: Dictionary, pos: Vector3, at: Vector3, spd: float, delta: float) -> Vector3:
	var w: Dictionary = e["watch"]
	var c := _cell_of(pos)
	var g := _cell_of(at)
	if c == g:
		return _watch_step(e, pos, at, spd, delta)
	var f: PackedInt32Array = w["field"]
	if f.is_empty():
		f = _bfs(g, 26, true, 0.8)
		w["field"] = f
	var best := c
	var bv := f[_idx(c.x, c.y)] if f[_idx(c.x, c.y)] >= 0 else 9999
	for n: Vector2i in N4:
		var q := c + n
		if _inb(q.x, q.y) and f[_idx(q.x, q.y)] >= 0 and f[_idx(q.x, q.y)] < bv:
			bv = f[_idx(q.x, q.y)]
			best = q
	if best == c:
		w["stuck"] = true
		w["back"] = false
		return pos
	return _watch_step(e, pos, _cc(best), spd, delta)

# «что там?» — пойти посмотреть
func _watch_go_look(e: Dictionary, at: Vector3, t := 9.0) -> void:
	var w: Dictionary = e["watch"]
	w["goal"] = _cap_ground(at)
	w["goal_t"] = t
	w["field"] = PackedInt32Array()
	w["wait"] = 0.0
	w.erase("look_t")
	w.erase("stuck")
	var pos := (e["node"] as Node3D).global_position
	w["want"] = atan2(at.x - pos.x, at.z - pos.z)

func _cap_alive(e: Dictionary) -> bool:
	return is_instance_valid(e.get("node")) and float(e["hp"]) > 0.0

func _cap_crew(p: Dictionary) -> Array:
	return ((p["watch"] as Array) + (p["guards"] as Array)).filter(_cap_alive)

# ───── ТРЕВОГА ─────

func _cap_alarm(p: Dictionary) -> void:
	if bool(p["alarm"]) or bool(p["done"]):
		return
	var d: CapturedDef = p["def"]
	p["alarm"] = true
	p["unseen"] = 0.0
	_cap_tower_state(p)
	Audio.play("alarm", (p["o"] as Vector3) + Vector3(0, 8, 0))
	_title(d.text_alarm, 2.5)
	_say(d.text_alarm, 2.5, d.alarm_color)
	for e: Dictionary in _cap_crew(p):
		if bool(e.get("dormant", false)):
			_wake(e)
		e["aggro"] = true

func _cap_calm(p: Dictionary) -> void:
	var d: CapturedDef = p["def"]
	p["alarm"] = false
	_cap_tower_state(p)
	_say(d.text_calm, 3.0)
	for e: Dictionary in _cap_crew(p):
		e["aggro"] = false
		e["token"] = false
		if e.has("watch"):
			var w: Dictionary = e["watch"]
			w["susp"] = 0.0
			w["goal"] = Vector3.INF
			w["back"] = true
			w["wait"] = 0.0
			w["field"] = PackedInt32Array()

# ───── ДЕЙСТВИЯ ГЕРОЯ (E) ─────

func _cap_text(it: Dictionary) -> String:
	var p: Dictionary = it["cap"]
	var d: CapturedDef = p["def"]
	match String(it["part"]):
		"box": return "%s: %s" % [d.text_box, _cap_shut(p).to_lower()] if _cap_shut(p) != "" else "[E] %s: %s" % [d.text_box, d.use_box]
		"man": return "[E] Поговорить: %s" % d.people_name
		"tower":
			var n := _cap_boxes_on(p)
			if n == 0 and _cap_shut(p) != "":
				return "%s: %s" % [d.text_tower, _cap_shut(p).to_lower()]
			return "%s: %d" % [d.text_locked, n] if n > 0 else "[E] %s: %s" % [d.text_tower, d.use_tower]
	return ""

func _cap_use(it: Dictionary) -> void:
	var p: Dictionary = it["cap"]
	var d: CapturedDef = p["def"]
	match String(it["part"]):
		"box":
			var b: Dictionary = it["box"]
			if not bool(b["on"]):
				return
			if _cap_shut(p) != "":
				_burst((b["pos"] as Vector3) + Vector3(0, 1.6, 0), d.glow, 8, 3.0)
				Audio.play("box_zap", b["pos"])
				_say(_cap_shut(p), 2.0, d.alarm_color)
				return
			b["on"] = false
			it["used"] = true
			interacts.erase(it)
			_poi_opened(String(b["key"]))
			_cap_box_show(p, b)
			var at: Vector3 = b["pos"]
			Audio.play("box_off", at)
			_burst(at + Vector3(0, 1.6, 0), d.glow, 18, 4.0)
			_burst(at + Vector3(0, 2.6, 0), Color(1, 1, 0.8), 10, 5.0)
			_say(d.text_box_last if _cap_boxes_on(p) == 0 else d.text_box_off, 3.0, d.joy)
			# щелчок слышно: ближний наблюдатель идёт проверить
			var best := {}
			var bd := d.hear_box
			for e: Dictionary in _cap_crew(p):
				if e.has("watch") and not bool(e["aggro"]):
					var dd := (e["node"] as Node3D).global_position.distance_to(at)
					if dd < bd:
						bd = dd
						best = e
			if not best.is_empty():
				_watch_go_look(best, at, 13.0)
				(best["watch"] as Dictionary)["hear_t"] = 1.6   # сперва прислушивается: есть время уйти
			_hero_save()
		"tower":
			if _cap_boxes_on(p) == 0 and _cap_shut(p) == "":
				_cap_free(p)
			else:
				_burst(it["pos"], d.glow, 8, 3.0)
				Audio.play("box_zap", it["pos"])
		"man":
			var m: Dictionary = it["man"]
			var pool: Array[String] = d.people_free if bool(p["done"]) else d.people_captured
			var own := _cap_words(p, int(m["i"]))
			if own != "" or not pool.is_empty():
				_say("%s: «%s»" % [d.people_name, own if own != "" else pool[int(m["i"]) % pool.size()]], 4.0, Color(0.95, 0.9, 0.7))

# вышка погасла
func _cap_free(p: Dictionary) -> void:
	if bool(p["done"]):
		return
	var d: CapturedDef = p["def"]
	p["done"] = true
	p["hush"] = true   # тихо вокруг, пока герой не уйдёт (12e3_tower_path.gd, _wild_off)
	p["alarm"] = false
	p["wave"] = 0.01
	_poi_opened(String(p["key"]))
	if p.has("it"):
		interacts.erase(p["it"])
	_cap_tower_state(p)
	Audio.play("tower_off", (p["o"] as Vector3) + Vector3(0, 6, 0))
	shake = maxf(shake, 0.5)
	_burst((p["head"] as Node3D).global_position, d.glow, 40, 9.0)
	_burst(_cap_at(p, 0, 1.5, 1.0), d.joy, 40, 7.0)
	var tw := create_tween()   # голова вышки роняет взгляд
	tw.tween_property(p["head"], "rotation:x", 0.7, 1.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	for e: Dictionary in _cap_crew(p):
		_cap_robot_off(e)
	p["watch"] = []
	p["guards"] = []
	for j: Node3D in p["joy"]:   # радость из баков уходит в небо
		var t2 := create_tween()
		t2.set_parallel(true)
		t2.tween_property(j, "scale", Vector3(0.25, 14.0, 0.25), 2.6).set_ease(Tween.EASE_IN)
		t2.tween_property(j, "position:y", j.position.y + 26.0, 2.6).set_ease(Tween.EASE_IN)
		t2.chain().tween_callback(j.queue_free)
	p["joy"] = []
	_title(d.text_free, 4.0)
	_say(d.text_free_log, 5.0, d.joy)
	if d.reward_gold > 0:
		sv["gold"] = int(sv.get("gold", 0)) + d.reward_gold
	if d.reward_xp > 0:
		_gain_xp(d.reward_xp * maxi(1, int(p["lvl"])), "captured", d.title)
	_cap_freed_now(p)
	_story_event(12, _cap_id(p))
	call("_quest_on_free", p)
	_quest_hud()
	_hero_save()

func _cap_id(p: Dictionary) -> String:
	return (p["def"] as CapturedDef).resource_path.get_file().get_basename()

# робот гаснет и валится там, где стоял
func _cap_robot_off(e: Dictionary) -> void:
	var en: Node3D = e["node"]
	if e.has("watch"):
		((e["watch"] as Dictionary)["cone"] as Node3D).queue_free()
	_burst(en.global_position + Vector3(0, 1.4, 0), Color(0.8, 0.95, 1.0), 14, 4.0)
	for i in enemies.size():
		if is_same(enemies[i], e):
			enemies.remove_at(i)
			break
	if is_same(focus_enemy, e):
		focus_enemy = {}
	if is_same(lock_e, e):
		lock_e = {}
	for ch: Node in en.find_children("*", "Label3D", true, false):
		(ch as Node3D).visible = false
	var tw := en.create_tween()
	tw.tween_interval(randf_range(0.1, 0.7))
	tw.tween_property(en, "rotation:x", PI * 0.47, 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _cap_freed() -> int:
	var n := 0
	for k: Variant in poi_done:
		if String(k).begins_with("cap:"):
			n += 1
	return n

# ───── КАЖДЫЙ КАДР ─────

func _captured_tick(delta: float) -> void:
	if not _surf_on or captured_places.is_empty():
		return
	var pp := player.global_position
	_cap_t -= delta
	var slow := _cap_t <= 0.0
	if slow:
		_cap_t = 0.25
		_cap_blight()
	for p: Dictionary in captured_places:
		var d: CapturedDef = p["def"]
		var o: Vector3 = p["o"]
		var dist := Vector2(pp.x - o.x, pp.z - o.z).length()
		if float(p["wave"]) > 0.0:
			_cap_wave(p, delta)
		if slow:
			(p["net"] as ShaderMaterial).set_shader_parameter("cubes", 0.0 if _rl_buildings_on() else 1.0)
		if p.has("hole_body"):   # прореха пропускает только пригнувшегося (и не ловит того, кто уже в ней)
			var at: Vector3 = p["hole_at"]
			var hd := Vector2(pp.x - at.x, pp.z - at.z).length()
			var open: bool = (sneaking and hd < 3.0) or (bool(p.get("hole_open", false)) and hd < 0.75)
			p["hole_open"] = open
			(p["hole_body"] as StaticBody3D).collision_layer = 0 if open else CAP_FENCE
		if bool(p["done"]):
			if dist > 100.0:
				p["hush"] = false
			continue
		var head: Node3D = p["head"]
		head.rotation.y += delta * (2.6 if bool(p["alarm"]) else 0.5)
		var beat := 0.5 + 0.5 * sin(_t * (9.0 if bool(p["alarm"]) else 2.2))
		(p["lamp"] as OmniLight3D).light_energy = 1.2 + 3.0 * beat
		(p["blink"] as Node3D).visible = beat > 0.4
		if dist > 120.0:
			continue
		if not bool(p["near"]) and dist < d.blight_radius * 0.75:
			p["near"] = true
			if _cap_near_text(p) != "":
				_say(_cap_near_text(p), 4.0, Color(0.75, 0.75, 0.78))
		var hot := false
		var seen := false
		for e: Dictionary in _cap_crew(p):
			var en: Node3D = e["node"]
			if bool(e["aggro"]):
				hot = true
				if slow and not seen and en.global_position.distance_to(pp) < 28.0 and _los(en.global_position + Vector3(0, 1.4, 0), pp):
					seen = true
			if e.has("watch"):
				_cap_cone_show(p, e, dist)
		if hot and not bool(p["alarm"]):
			_cap_alarm(p)
		if bool(p["alarm"]):
			if seen:
				p["unseen"] = 0.0
			else:
				p["unseen"] = float(p["unseen"]) + delta
			if float(p["unseen"]) > d.alarm_time or scr == "dead":
				_cap_calm(p)
			elif slow:
				for e: Dictionary in _cap_crew(p):   # потерявшие след идут туда, где видели
					if e.has("watch") and not bool(e["aggro"]) and (e["watch"] as Dictionary)["goal"] == Vector3.INF:
						_watch_go_look(e, p.get("last", pp), 6.0)
			if seen:
				p["last"] = pp

func _cap_cone_show(p: Dictionary, e: Dictionary, dist: float) -> void:
	var w: Dictionary = e["watch"]
	var d: CapturedDef = p["def"]
	var cone: MeshInstance3D = w["cone"]
	if not is_instance_valid(cone):
		return
	var en: Node3D = e["node"]
	cone.visible = dist < 90.0 and en.visible
	if not cone.visible:
		return
	if bool(e["aggro"]):
		var f: Vector3 = e["face"]
		w["yaw"] = atan2(f.x, f.z)
		w["want"] = w["yaw"]
	cone.global_transform = Transform3D(Basis(Vector3.UP, float(w["yaw"])), Vector3(en.global_position.x, (_surf_h(en.global_position) + 0.3 if w.has("outer") else (p["o"] as Vector3).y + 0.14), en.global_position.z))
	var k := clampf(float(w["susp"]), 0.0, 1.0)
	var col := d.alarm_color if bool(e["aggro"]) else d.see_color.lerp(d.doubt_color, minf(1.0, k * 3.0)).lerp(d.alarm_color, clampf(k * 2.0 - 1.0, 0.0, 1.0))
	(w["mat"] as ShaderMaterial).set_shader_parameter("tint", col)
	(w["mat"] as ShaderMaterial).set_shader_parameter("fill", k)

# ───── МЁРТВАЯ ЗЕМЛЯ ─────

# волна света от вышки: за ней возвращаются цвет, трава и люди
func _cap_wave(p: Dictionary, delta: float) -> void:
	var d: CapturedDef = p["def"]
	var w := float(p["wave"]) + d.wave_speed * delta
	for m: Dictionary in p["people"]:
		if not bool(m["free"]) and Vector2((m["node"] as Node3D).global_position.x - (p["o"] as Vector3).x, (m["node"] as Node3D).global_position.z - (p["o"] as Vector3).z).length() < w:
			_cap_person_show(m, true)
			_burst((m["node"] as Node3D).global_position + Vector3(0, 1.2, 0), d.joy, 10, 3.0)
	if w > d.blight_radius + 6.0:
		w = 0.0
	p["wave"] = w
	_cap_blight()

# насколько мертва земля в точке, 0..1 (то же, что в shaders/blight.gdshaderinc)
func _blight_at(q: Vector3) -> float:
	var out := 0.0
	for p: Dictionary in captured_places:
		if bool(p["done"]) and float(p["wave"]) <= 0.0:
			continue
		var r := (p["def"] as CapturedDef).blight_radius
		var o: Vector3 = p["o"]
		var dist := Vector2(q.x - o.x, q.z - o.z).length()
		var k := 1.0 - smoothstep(r * 0.65, r, dist)
		if float(p["wave"]) > 0.0:
			k *= smoothstep(float(p["wave"]) - 4.0, float(p["wave"]), dist)
		out = maxf(out, k)
	return out

# видеокарте — два ближних места (их видно дальше, чем стоят друг от друга дома)
func _cap_blight() -> void:
	var live := captured_places.filter(func(p: Dictionary) -> bool: return not bool(p["done"]) or float(p["wave"]) > 0.0)
	if live.size() > 2 and player != null:
		var pp := player.global_position
		live.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["o"] as Vector3).distance_squared_to(pp) < (b["o"] as Vector3).distance_squared_to(pp))
	for i in 2:
		var v := Vector4.ZERO
		if i < live.size():
			var o: Vector3 = (live[i] as Dictionary)["o"]
			v = Vector4(o.x, o.z, ((live[i] as Dictionary)["def"] as CapturedDef).blight_radius, float((live[i] as Dictionary)["wave"]))
		RenderingServer.global_shader_parameter_set("blight_a" if i == 0 else "blight_b", v)

# серое небо и тусклый свет рядом с работающей вышкой (12b_world.gd → _atmo_target)
func _cap_gloom(out: Dictionary) -> void:
	if captured_places.is_empty():
		return
	var pp := player.global_position
	var k := _blight_at(pp)
	if k <= 0.0:
		return
	for p: Dictionary in captured_places:
		var d: CapturedDef = p["def"]
		var o: Vector3 = p["o"]
		if (bool(p["done"]) and float(p["wave"]) <= 0.0) or Vector2(pp.x - o.x, pp.z - o.z).length() > d.blight_radius:
			continue
		var g := k * d.gloom
		var t := Color.WHITE.lerp(d.gloom_tint, g)
		out["fog"] = (out["fog"] as Color) * t
		out["sky"] = (out["sky"] as Color) * t
		out["light"] = (out["light"] as Color) * t
		out["lm"] = float(out["lm"]) * (1.0 - 0.45 * g)
		out["fogd"] = float(out["fogd"]) * (1.0 + 1.6 * g)
		out["grey"] = maxf(float(out.get("grey", 0.0)), 0.75 * g)
		return

# ───── ЗАДАНИЯ ЖИТЕЛЕЙ И ИСТОРИЯ ─────

# захваченные и ещё не освобождённые, от ближних к деревне
func _cap_live() -> Array:
	var out := captured_places.filter(func(p: Dictionary) -> bool: return not bool(p["done"]))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Vector2((a["cell"] as Vector2i) - village_cell).length() < Vector2((b["cell"] as Vector2i) - village_cell).length())
	return out

func _new_quest(only: Array = []) -> Dictionary:
	if not only.has("free"):
		return super(only)
	# одна такая просьба за раз, сначала о ближнем к деревне месте; остальное — другие дела этого жителя
	var ps := [] if (quests + quest_board).any(func(q: Dictionary) -> bool: return String(q["kind"]) == "free") else _cap_ask()
	var rest := only.filter(func(k: Variant) -> bool: return String(k) != "free")
	if ps.is_empty():
		return call("_new_quest", rest) if not rest.is_empty() else {}
	var p: Dictionary = ps[0]
	var wd := _wdef()
	var k := 1.0 + float(_quest_tier_of(int(p["lvl"])))
	return {"kind": "free", "loc": p["key"], "cell": p["cell"], "title": (p["def"] as CapturedDef).title, "have": 0, "need": 1, "done": false,
		"gold": int(float(wd.gold_per_quest) * k), "xp": int(float(wd.xp_per_quest) * k)}

func _quest_text(q: Dictionary) -> String:
	if String(q["kind"]) != "free":
		return super(q)
	return "%s: вышка молчит, ждёт %s" % [_quest_name0(q), _quest_giver_name(q)] if bool(q.get("done", false)) else _quest_name0(q)

func _quest_name0(q: Dictionary) -> String:
	return String(q["title"]) if String(q["kind"]) == "free" else super(q)

func _quest_desc(q: Dictionary) -> String:
	if String(q["kind"]) != "free":
		return super(q)
	var d := _story()
	var v := Vector2((q["cell"] as Vector2i) - village_cell)
	var side: String = (call("_goal_sides") as Array)[posmod(int(round(v.angle() / (PI * 0.25))), 8)]
	return (d.say_free if d != null else "{place}").format({"place": q["title"], "side": side})

func _quest_card(q: Dictionary) -> Dictionary:
	var c := super(q)
	if String(q["kind"]) == "free":
		c["task"] = "Погасить вышку\n" + _quest_where_turn(q)
	return c

func _quest_on_free(p: Dictionary) -> void:
	for q: Dictionary in quests:
		if String(q["kind"]) == "free" and String(q["loc"]) == String(p["key"]):
			q["have"] = 1
			q["done"] = true
	quest_board = quest_board.filter(func(q: Dictionary) -> bool: return String(q.get("loc", "")) != String(p["key"]))

# шаг истории, который в этом мире не выполнить: захваченных мест больше нет, доставка выключена
func _story_cant(s: StoryStepDef) -> bool:
	match s.kind:
		12: return _cap_live().is_empty()
		7:   # такого места на карте нет: деревни, башня или захваченные места выключены
			if s.target == "captured":
				return _cap_live().is_empty()
			return s.target != "" and not surf_marks.any(func(m: Dictionary) -> bool: return String(m["kind"]) == s.target)
		6: return s.target == "wizard" and not surf_marks.any(func(m: Dictionary) -> bool: return String(m["kind"]) == "wtower")
		11:
			var dl: Resource = load("res://config/delivery.tres") if ResourceLoader.exists("res://config/delivery.tres") else null
			return dl == null or not bool(dl.get("enabled"))
	return false

# тест: рядом с ближним захваченным местом, со стороны ворот
func _cap_test_cell() -> Vector2i:
	var ps := _cap_live()
	return _spot_near(_cap_cell(ps[0], Vector2i(-6, CAP_R + 14))) if not ps.is_empty() else Vector2i(-1, -1)
