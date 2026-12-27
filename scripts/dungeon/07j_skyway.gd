extends "res://scripts/dungeon/07i_roads.gd"
# ХАЙВЕЙ НА СТОЛБАХ: широкая эстакада над миром. Настройки — config/skyway.tres (SkywayDef), рисунок — shaders/skyway.gdshader.
# Дорога захватчиков: прямой путь через весь мир к финалу. Кто на ней стоит и что её освобождает — 12e4_skyway_guard.gd.
# 1) трасса (_sw_route): от дальнего берега мимо родной деревни к финалу, в обход деревень, пещер и гор, без крутых поворотов;
# 2) обрывы и съезды (_sw_places): там, где внизу сухо, ровно и нет дорог; к их концам обычные дороги тянет _surf_roads;
# 3) земля у концов плит — вровень с ними (_sw_land); 4) сетка, опоры, бортики, фонари и щиты (_sw_build).
# Свои случайные числа: остальной мир (gen_rng) бросает те же кости.

const SKY_FILE := "res://config/skyway.tres"
const SKY_STEP := 2.0         # точки полотна, м
const SKY_THICK := 1.1        # край плиты, м
const SKY_CORE := 2.6         # балка под серединой, м
const SKY_DOCK := 45.0        # последняя плита ложится в стольких метрах от середины финала
const SKY_CHUNK := 24         # точек в одном куске сетки

var sw_strips: Array = []    # полосы полотна: {pts: PackedVector3Array, hw, left, right: где бортик, dmg, kind: main | ramp}
var sw_cells := {}           # клетки под полотном (карта M)
var _sw_d: SkywayDef
var _sw_rng := RandomNumberGenerator.new()
var _sw_grid := {}           # квадрат 8 м → [полоса, точка] рядом
var _sw_ends: Array = []     # концы плит и съездов на земле: {at, dir}
var _sw_gaps: Array = []     # обрывы: {a, b} — концы плит
var _sw_marks: Array = []    # где щиты: {i, text}
var _sw_line := PackedVector2Array()   # вся трасса, как если бы обрывов не было
var _sw_h := PackedFloat32Array()
var _sw_ag: AStarGrid2D        # сетка поиска дорог: к концу плиты должна подойти обычная дорога
var _sw_from := Vector2i.ZERO
var _sw_near := {}            # клетки у края полотна: крона дерева сюда не помещается
var _sw_noise: ImageTexture

func _sw_def() -> SkywayDef:
	if _sw_d == null:
		_sw_d = load(SKY_FILE) as SkywayDef if ResourceLoader.exists(SKY_FILE) else null
		if _sw_d == null:
			_sw_d = SkywayDef.new()
	return _sw_d

func _road_reload() -> void:
	super()
	_sw_d = null

func _surf_roads() -> void:
	sw_strips = []
	sw_cells = {}
	_sw_near = {}
	_sw_grid = {}
	_sw_ends = []
	_sw_gaps = []
	_sw_marks = []
	_sw_line = PackedVector2Array()
	_sw_h = PackedFloat32Array()
	super()

# ───── ГДЕ ПОЛОТНО ─────

# высота полотна над точкой, −INF — его здесь нет
func _sw_y(x: float, z: float) -> float:
	var best := -INF
	for e: Vector2i in _sw_grid.get(Vector2i(int(x / 8.0), int(z / 8.0)), []):
		var s: Dictionary = sw_strips[e.x]
		var p: Vector3 = s["pts"][e.y]
		var t: Vector3 = (s["pts"][e.y + 1] as Vector3) - p
		var f := Vector2(t.x, t.z)
		var o := Vector2(x - p.x, z - p.z)
		var k := o.dot(f) / f.length_squared()
		if k >= -0.2 and k <= 1.2 and absf(o.dot(f.orthogonal().normalized())) <= float(s["hw"][e.y]):
			best = maxf(best, p.y + t.y * clampf(k, 0.0, 1.0))
	return best

# стоит ли точка на полотне
func _sw_on(p: Vector3) -> bool:
	var y := _sw_y(p.x, p.z)
	return y != -INF and p.y > y - 1.0 and p.y < y + 3.0

# опора под ногами на высоте y: полотно, если мы на нём, иначе земля
func _ground_y(x: float, z: float, y: float) -> float:
	var g := _surf_raw(x, z)
	if _sw_grid.is_empty() or y < g + 0.3:
		return g
	var s := _sw_y(x, z)
	return maxf(s, g) if s != -INF and y > s - 2.0 else g

func _sw_free(x: float, z: float, r: float) -> bool:   # летающий остров хайвею не мешает
	for i in range(0, _sw_line.size(), 4):
		if _sw_line[i].distance_to(Vector2(x, z)) < r + _sw_def().width * 0.5:
			return false
	return true

# ───── ТРАССА ─────

# Зовётся из _surf_roads сразу после старого шоссе. Возвращает клетки поиска у концов плит: к ним тянут дороги
func _sw_make(ag: AStarGrid2D, ends: Dictionary, from: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var d := _sw_def()
	if not d.enabled or not _wdef().skyway_now:
		return out
	_sw_rng.seed = hash("skyway") + int(surf_loc.get("seed", 1))
	_sw_line = _sw_route(d)
	if _sw_line.size() < 100:
		_sw_line = PackedVector2Array()
		return out
	_sw_profile(d)
	Loading.tick()
	_sw_ag = ag
	_sw_from = from
	_sw_places(d)
	Loading.tick()
	_sw_ag = null
	_sw_land(ag, d)
	Loading.tick()
	for i in sw_strips.size():
		_sw_index(i)
	for e: Dictionary in _sw_ends:
		var at: Vector2 = (e["at"] as Vector2) + (e["dir"] as Vector2) * 5.0
		var g := Vector2i((at / (CELL * 2.0)).floor())
		if ag.is_in_boundsv(g):
			ag.set_point_solid(g, false)
			ends[g] = e["at"]
			out.append(g)
	print("Хайвей: ", int(float(_sw_line.size()) * SKY_STEP), " м, обрывов ", _sw_gaps.size(), ", съездов вниз ", _sw_ends.size())
	return out

# куда ведёт хайвей: место финала (final_cell, его ставит _surf_final); его нет — ровное сухое место далеко от деревни
func _sw_goal(d: SkywayDef) -> Vector2i:
	var f: Variant = get("final_cell")
	if f is Vector2i and (f as Vector2i).x >= 0:
		return f
	var v := village_cell
	var lim := maxi(34, int(_coast_band() / CELL) + 24) if _coast_on() else 34
	var box := Rect2i(lim, lim, MAP_W - lim * 2, MAP_H - lim * 2)
	var list: Array = []
	for t in 400:
		var c := Vector2i(_sw_rng.randi_range(box.position.x, box.end.x - 1), _sw_rng.randi_range(box.position.y, box.end.y - 1))
		if not _reach(c):
			continue
		var lo := INF
		var hi := -INF
		for k in 12:
			var q := c + Vector2i((Vector2.from_angle(TAU * float(k) / 12.0) * (10.0 if k % 2 == 0 else 18.0)).round())
			if not _walk(q) or pool_map[_idx(q.x, q.y)] == 1 or surf_props.has(q):
				hi = INF
				break
			lo = minf(lo, _fh(q))
			hi = maxf(hi, _fh(q))
		if hi < INF:
			list.append([(hi - lo) * 2.0 - Vector2(c - v).length() / float(MAP_W) * 60.0, c])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var best := Vector2i(-1, -1)
	var bs := INF
	for l: Array in list.slice(0, 150):   # из дальних и ровных — куда хорошо ложится последняя плита
		var s := float(l[0]) + float(_sw_dock(l[1], d)[0])
		if s < bs:
			bs = s
			best = l[1]
	return best

# С какой стороны хайвею подойти к финалу: [насколько плохо, направление от финала наружу]. Лучше всего — со стороны деревни
func _sw_dock(goal: Vector2i, d: SkywayDef) -> Array:
	var to := (Vector2(goal) + Vector2(0.5, 0.5)) * CELL
	var u := (Vector2(village_cell - goal)).normalized()
	var w := minf(d.slab_width, d.width) * 0.5 + 2.0
	var k := tan(deg_to_rad(d.slab_slope))
	var best: Array = [INF, u]
	for t in 25:
		var a := float((t + 1) / 2) * (1.0 if t % 2 == 0 else -1.0) * 0.13
		var f := u.rotated(a)
		var g := _surf_raw(to.x + f.x * SKY_DOCK, to.y + f.y * SKY_DOCK)
		var cost := absf(a) * 4.0
		var s := SKY_DOCK - 3.0
		while s < 170.0:
			var p := to + f * s
			if s < SKY_DOCK + 42.0:
				var c := _sw_touch(p, f.orthogonal(), w)
				cost += 12.0 if c == INF else c * 0.4
			else:
				for o: float in [-w, 0.0, w]:
					var q := p + f.orthogonal() * o
					cost += maxf(0.0, _surf_raw(q.x, q.y) + 3.0 - g - k * (s - SKY_DOCK)) * 0.3
			s += 6.0
		if cost < best[0]:
			best = [cost, f]
	return best

func _sw_route(d: SkywayDef) -> PackedVector2Array:
	const Q := 8              # клеток в квадрате поиска (16 м)
	var gw := MAP_W / Q
	var gh := MAP_H / Q
	var half := d.width * 0.5
	var side := float(Q) * CELL
	var ag := AStarGrid2D.new()
	ag.region = Rect2i(0, 0, gw, gh)
	ag.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	ag.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	ag.update()
	var tops := PackedFloat32Array()
	for gy in gh:
		Loading.tick()
		for gx in gw:
			var h := -INF
			for y in range(0, Q, 2):
				for x in range(0, Q, 2):
					h = maxf(h, _fh(Vector2i(gx * Q + x, gy * Q + y)))
			tops.append(h)
	var sorted := tops.duplicate()
	sorted.sort()
	var low := sorted[sorted.size() / 2]
	var clear := _home_far(_wdef().skyway_home)
	var homes: Array = [[Vector2(village_cell), maxf(maxf(60.0, clear), _tale_far())]]
	for vz: Dictionary in surf_villages:
		homes.append([Vector2(vz["cell"] as Vector2i), 40.0])
	for cv: Dictionary in surf_caves:
		homes.append([Vector2(cv["cell"] as Vector2i), 14.0])
	if tower_cell.x >= 0:
		homes.append([Vector2(tower_cell), 30.0])
	for gy in gh:
		Loading.tick()
		for gx in gw:
			var p := (Vector2(gx, gy) + Vector2(0.5, 0.5)) * side
			var w := 1.0 + maxf(0.0, tops[gy * gw + gx] - low - 5.0) * 0.25
			if _on_peak(p / CELL, 22.0):
				w += 40.0   # высокие горы обходит: над ними полотно ушло бы под облака
			for v: Array in homes:
				var far := p.distance_to((v[0] as Vector2) * CELL) - half - float(v[1])
				if far < 0.0:
					w += 25.0
				elif far < 30.0:
					w += 3.0
			# рядом со старым шоссе, но не точно над ним
			var off := _highway_dist(Vector2i(p / CELL)) * CELL
			if off < half + 14.0:
				w += 2.0
			ag.set_point_weight_scale(Vector2i(gx, gy), w)
	var world := Vector2(MAP_W, MAP_H) * CELL
	var way: Array[Vector2] = []
	var home := (Vector2(village_cell) + Vector2(0.5, 0.5)) * CELL
	var goal := _sw_goal(d)
	var to := (Vector2(goal) + Vector2(0.5, 0.5)) * CELL if goal.x >= 0 else home + Vector2.from_angle(_sw_rng.randf() * TAU) * world.x * 0.4
	var ahead := (to - home).normalized()
	# мимо дома — в стороне: не ближе сказочной земли и skyway_home
	var by := home + ahead.orthogonal() * (1.0 if _sw_rng.randf() < 0.5 else -1.0) * (maxf(maxf(clear, _tale_far()), 60.0) + half + side)
	by = by.clamp(Vector2.ONE * (half + 25.0), world - Vector2.ONE * (half + 25.0))
	var back := -(to - by).normalized().rotated(_sw_rng.randf_range(-0.35, 0.35))
	var t := INF
	for ax in 2:
		if absf(back[ax]) > 0.01:
			t = minf(t, ((world[ax] - 40.0 if back[ax] > 0.0 else 40.0) - by[ax]) / back[ax])
	# конец — перед площадкой финала, там, где плите есть куда лечь; последние 130 м — прямо
	var dock: Vector2 = _sw_dock(goal, d)[1] if goal.x >= 0 else -ahead
	var stop := to + dock * SKY_DOCK
	var pre := (stop + dock * 130.0).clamp(Vector2.ONE * (half + 25.0), world - Vector2.ONE * (half + 25.0))
	way = [by + back * maxf(t, 0.0), by, by.lerp(pre, 0.5), pre]
	var line := PackedVector2Array()
	var prev := Vector2i(-1, -1)
	for i in way.size():
		Loading.tick()
		var g0 := Vector2i((way[i] / side).floor())
		var g := g0
		var bs := INF
		for dy in range(-5, 6):
			for dx in range(-5, 6):
				var q := g0 + Vector2i(dx, dy)
				if q.x < 2 or q.y < 2 or q.x > gw - 3 or q.y > gh - 3:
					continue
				var s := ag.get_point_weight_scale(q) + Vector2(dx, dy).length() * 0.35
				if s < bs:
					bs = s
					g = q
		g = g.clamp(Vector2i(1, 1), Vector2i(gw - 2, gh - 2))
		if prev.x >= 0 and g != prev:
			for q: Vector2i in ag.get_id_path(prev, g):
				if line.is_empty() or line[line.size() - 1] != (Vector2(q) + Vector2(0.5, 0.5)) * side:
					line.append((Vector2(q) + Vector2(0.5, 0.5)) * side)
				ag.set_point_weight_scale(q, ag.get_point_weight_scale(q) + 20.0)
		prev = g
	if line.size() < 6:
		return PackedVector2Array()
	line = _sw_untie(line, half)
	line[line.size() - 1] = pre
	for k in 8:
		line.append(pre.lerp(stop, float(k + 1) / 8.0))
	# край полотна не ближе 9 м к стене на краю мира; за край уходит только начало
	for i in line.size():
		line[i] = line[i].clamp(Vector2.ONE * (half + 9.0), world - Vector2.ONE * (half + 9.0))
	# начало — за краем мира: дорога откуда-то издалека
	var p0 := line[0]
	var gone := Vector2.ZERO
	var near := INF
	for e: Array in [[p0.x, Vector2.LEFT], [world.x - p0.x, Vector2.RIGHT], [p0.y, Vector2.UP], [world.y - p0.y, Vector2.DOWN]]:
		if float(e[0]) < near:
			near = e[0]
			gone = e[1]
	line.insert(0, p0 + gone * (near + (clampf(_wdef().view_far, 60.0, 500.0) + 40.0 if _coast_on() else 60.0)))   # над океаном — уходит в дымку
	var pts := _sw_even(line)
	pts = _road_soft(pts, int(45.0 / SKY_STEP), 3)
	for it in 40:   # слишком крутые повороты распрямляются
		Loading.tick()
		pts = _sw_even(pts)
		if _sw_bend(pts) >= d.turn_radius:
			break
		pts = _road_soft(pts, int(30.0 / SKY_STEP), 2)
	return pts

# петли (путь вернулся к себе ближе, чем на две ширины) срезаем
func _sw_untie(line: PackedVector2Array, half: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var i := 0
	while i < line.size():
		out.append(line[i])
		var to := i + 1
		for j in range(mini(line.size() - 1, i + 40), i + 2, -1):
			var gap := line[j].distance_to(line[i])
			if float(j - i) * 16.0 > gap * 1.8 and gap < half * 4.0 + 20.0:
				to = j
				break
		i = to
	return out

func _sw_even(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([line[0]])
	var left := SKY_STEP
	for i in range(1, line.size()):
		var a := line[i - 1]
		var l := a.distance_to(line[i])
		var at := left
		while at <= l:
			out.append(a.lerp(line[i], at / l))
			at += SKY_STEP
		left = at - l
	return out

func _sw_bend(pts: PackedVector2Array) -> float:
	var r := INF
	for i in range(10, pts.size() - 10, 2):
		var a := absf((pts[i] - pts[i - 10]).angle_to(pts[i + 10] - pts[i]))
		r = minf(r, SKY_STEP * 10.0 / maxf(a, 0.0001))
	return r

func _sw_dir(i: int) -> Vector2:
	return (_sw_line[mini(_sw_line.size() - 1, i + 2)] - _sw_line[maxi(0, i - 2)]).normalized()

# высота: земля, сглаженная вдоль, плюс height; над скалой — с запасом; уклон не больше slope
func _sw_profile(d: SkywayDef) -> void:
	var n := _sw_line.size()
	var half := d.width * 0.5
	var mid := PackedVector2Array()
	var top := PackedFloat32Array()
	for i in n:
		var side := _sw_dir(i).orthogonal()
		var hm := -INF
		var sum := 0.0
		for k in range(-3, 4):
			var q := _sw_line[i] + side * half * float(k) / 3.0
			var h := maxf(_surf_raw(q.x, q.y), _wdef().water_level)
			hm = maxf(hm, h)
			sum += h / 7.0
		mid.append(Vector2(sum, 0.0))
		top.append(hm)
	mid = _road_soft(mid, int(60.0 / SKY_STEP), 2)
	_sw_h.resize(n)
	for i in n:
		_sw_h[i] = maxf(mid[i].x + d.height, top[i] + SKY_CORE + 5.0)
	var dh := tan(deg_to_rad(d.slope)) * SKY_STEP
	for i in range(1, n):
		_sw_h[i] = maxf(_sw_h[i], _sw_h[i - 1] - dh)
	for i in range(n - 2, -1, -1):
		_sw_h[i] = maxf(_sw_h[i], _sw_h[i + 1] - dh)
	var v := PackedVector2Array()
	for h: float in _sw_h:
		v.append(Vector2(h, 0.0))
	v = _road_soft(v, 12, 2)
	for i in n:
		_sw_h[i] = v[i].x

# ───── ОБРЫВЫ И СЪЕЗДЫ ─────

# насколько плохо здесь касаться земли полосой w вокруг p; INF — нельзя
func _sw_touch(p: Vector2, side: Vector2, w: float) -> float:
	var lo := INF
	var hi := -INF
	for k in range(-2, 3):
		var q := p + side * w * float(k) * 0.5
		var c := Vector2i((q / CELL).floor())
		if c.x < 6 or c.y < 6 or c.x > MAP_W - 7 or c.y > MAP_H - 7 or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1 or surf_props.has(c) or not _reach(c):
			return INF
		for r: Rect2 in _surf_cut:
			if r.grow(6.0).has_point(q):
				return INF
		var h := _surf_raw(q.x, q.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	if _highway_dist(Vector2i((p / CELL).floor())) * CELL < w + 9.0:
		return INF
	if (p / CELL).distance_to(Vector2(village_cell)) * CELL < _tale_far():   # в сказочную землю съездов нет
		return INF
	if lo < _wdef().water_level + 0.3:
		return INF
	return hi - lo

# подойдёт ли к концу съезда обычная дорога
func _sw_linked(at: Vector2, dir: Vector2) -> bool:
	var g := Vector2i(((at + dir * 5.0) / (CELL * 2.0)).floor())
	return _sw_ag.is_in_boundsv(g) and not _sw_ag.is_point_solid(g) and not _sw_ag.get_id_path(g, _sw_from).is_empty()

func _sw_slab_linked(sl: Dictionary) -> bool:
	return _sw_linked(_sw_line[int(sl["end"])], _sw_dir(int(sl["end"])) * float(sl["s"]))

# плита от точки i трассы вниз в сторону s: {pts, hw, cost}; пусто — не ложится
func _sw_slab(i: int, s: int, d: SkywayDef) -> Dictionary:
	var n := _sw_line.size()
	var g := _surf_raw(_sw_line[i].x, _sw_line[i].y)
	# i — конец плиты на земле; вверх по трассе ищем, где плита встречается с полотном
	var k := tan(deg_to_rad(d.slab_slope)) * SKY_STEP
	var up := i
	var y := g
	while y < _sw_h[up]:
		up -= s
		y += k
		if up < 45 or up > n - 5:
			return {}
	var len := absi(up - i)
	var w1 := minf(d.slab_width, d.width) * 0.5
	var cost := 0.0
	for j in range(0, len, 3):
		var q := i - s * j
		var yy := g + k * float(j)
		var p := _sw_line[q]
		var side := _sw_dir(q).orthogonal()
		if yy - g < 5.0:
			var c := _sw_touch(p, side, w1 + 2.0)
			if c == INF:
				return {}
			cost = maxf(cost, c)
		for m in range(-1, 2):   # бугор выше плиты
			var o := p + side * w1 * float(m)
			cost += maxf(0.0, _surf_raw(o.x, o.y) - yy + 1.0) * 0.3
	return {"end": i, "up": up, "s": s, "g": g, "len": len, "cost": cost}

func _sw_places(d: SkywayDef) -> void:
	var n := _sw_line.size()
	var taken: Array = []   # занятые куски трассы [от, до]
	var free := func(a: int, b: int) -> bool:
		for t: Array in taken:
			if a < int(t[1]) + 25 and b > int(t[0]) - 25:
				return false
		return true
	var holes: Array = []
	# перед финалом полотно кончается: последняя плита ложится на землю
	var stop := n - 1
	for i in range(n - 6, n / 2, -3):
		Loading.tick()
		var sl := _sw_slab(i, 1, d)
		if not sl.is_empty() and float(sl["cost"]) < 6.0 and _sw_slab_linked(sl):
			holes.append([sl, {}])
			stop = int(sl["up"])
			taken.append([stop, n])
			break
	# обрывы: две плиты навстречу
	var gap := int(d.break_len / SKY_STEP)
	var list: Array = []
	for i in range(60, stop, 6):
		Loading.tick()
		var a := _sw_slab(i, 1, d)
		if a.is_empty():
			continue
		for more: int in [0, 10, 20, 30]:   # встречной плите негде лечь — ищем ей место чуть дальше
			var b := _sw_slab(i + gap + more, -1, d) if i + gap + more < stop else {}
			if b.is_empty():
				continue
			var near := _highway_dist(Vector2i((_sw_line[i] / CELL).floor())) * CELL if not _hw_dots.is_empty() else 0.0
			list.append([float(a["cost"]) + float(b["cost"]) + minf(near, 100.0) * 0.03 + float(more) * 0.2, a, b])
			break
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var km := float(n) * SKY_STEP / 1000.0
	var want := roundi(d.breaks * km)
	var apart := int(260.0 / SKY_STEP)
	for it in 2:   # сперва пореже, потом как выйдет
		for l: Array in list:
			var from := int(l[1]["up"])
			var to := int(l[2]["up"])
			if want > 0 and free.call(from, to) and taken.all(func(t: Array) -> bool: return absi((int(t[0]) + int(t[1])) / 2 - (from + to) / 2) > apart / (it * 2 + 1)) \
					and _sw_slab_linked(l[1]) and _sw_slab_linked(l[2]):
				holes.append([l[1], l[2]])
				taken.append([from, to])
				_sw_marks.append({"i": from - 25, "s": 1, "text": d.break_text})
				_sw_marks.append({"i": to + 25, "s": -1, "text": d.break_text})
				want -= 1
	# боковые съезды
	var side_list: Array = []
	for i in range(60, stop - 40, 8):
		Loading.tick()
		for s: float in [1.0, -1.0]:
			for along: int in [1, -1]:
				var r := _sw_ramp(i, s, along, d)
				if not r.is_empty():
					side_list.append(r)
	side_list.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["cost"] < y["cost"])
	var cuts: Array = []
	want = roundi(d.ramps * km)
	for r: Dictionary in side_list:
		if want > 0 and free.call(int(r["from"]), int(r["to"])) and _sw_linked(r["at"], r["dir"]):
			taken.append([r["from"], r["to"]])
			cuts.append(r)
			want -= 1
	# полотно — куски между обрывами
	holes.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]["up"]) < int(y[0]["up"]))
	var at := 0
	for h: Array in holes:
		_sw_main(at, int(h[0]["up"]), d, cuts, h[0])
		if (h[1] as Dictionary).is_empty():
			at = -1
			break
		at = int(h[1]["up"])
		_sw_gaps.append({"a": _sw_line[int(h[0]["end"])], "b": _sw_line[int(h[1]["end"])], "i0": h[0]["end"], "i1": h[1]["end"], "y0": h[0]["g"], "y1": h[1]["g"]})
		_sw_next = h[1]
	if at >= 0:
		_sw_main(at, n - 1, d, cuts, {})
	for r: Dictionary in cuts:
		sw_strips.append(r["strip"])
		_sw_ends.append({"at": r["at"], "dir": r["dir"], "y": r["g"]})
		_sw_marks.append({"i": int(r["i"]) - 30 * int(r["along"]), "s": r["along"], "text": d.exit_text})

var _sw_next := {}   # плита, с которой начинается следующий кусок полотна

# кусок полотна a..b; tail — упавшая плита в конце, _sw_next — в начале
func _sw_main(a: int, b: int, d: SkywayDef, cuts: Array, tail: Dictionary) -> void:
	var half := d.width * 0.5
	var pts := PackedVector3Array()
	var hw := PackedFloat32Array()
	var left := PackedByteArray()
	var right := PackedByteArray()
	var dmg := PackedFloat32Array()
	var w1 := minf(d.slab_width, d.width) * 0.5
	var slab := func(sl: Dictionary, j: int) -> void:   # j — от земли
		var q := int(sl["end"]) - int(sl["s"]) * j
		var t := float(j) / float(sl["len"])
		pts.append(Vector3(_sw_line[q].x, lerpf(float(sl["g"]) - 0.02, _sw_h[int(sl["up"])], t), _sw_line[q].y))
		var jag := _sw_rng.randf_range(-0.9, 0.9) if t < 0.9 else 0.0
		hw.append(minf(half, lerpf(w1, half, smoothstep(0.55, 0.95, t)) + jag))
		left.append(1 if t > 0.62 and _sw_rng.randf() < 0.8 else 0)
		right.append(1 if t > 0.62 and _sw_rng.randf() < 0.8 else 0)
		dmg.append(1.0 - t * 0.6)
	if not _sw_next.is_empty():
		for j in int(_sw_next["len"]):
			slab.call(_sw_next, j)
		_sw_ends.append({"at": _sw_line[int(_sw_next["end"])], "dir": -_sw_dir(int(_sw_next["end"])), "y": _sw_next["g"]})
		_sw_next = {}
	for i in range(a, b + 1):
		pts.append(Vector3(_sw_line[i].x, _sw_h[i], _sw_line[i].y))
		hw.append(half)
		var l := 1
		var r := 1
		for c: Dictionary in cuts:
			if i >= int(c["open0"]) and i <= int(c["open1"]):
				if float(c["side"]) > 0.0:
					r = 0
				else:
					l = 0
		left.append(l)
		right.append(r)
		dmg.append(0.0)
	if not tail.is_empty():
		for j in range(int(tail["len"]) - 1, -1, -1):
			slab.call(tail, j)
		_sw_ends.append({"at": _sw_line[int(tail["end"])], "dir": _sw_dir(int(tail["end"])), "y": tail["g"]})
	# перелом у плиты — без трамплина
	var ys := PackedVector2Array()
	for p: Vector3 in pts:
		ys.append(Vector2(p.y, 0.0))
	ys = _road_soft(ys, 4, 2)
	for i in pts.size():
		pts[i].y = ys[i].x
	sw_strips.append({"pts": pts, "hw": hw, "left": left, "right": right, "dmg": dmg, "kind": "main"})

# Боковой съезд от точки i: сторона side (+1 — справа по ходу трассы), along — в какую сторону вдоль неё спускается
func _sw_ramp(i: int, side: float, along: int, d: SkywayDef) -> Dictionary:
	var n := _sw_line.size()
	var half := d.width * 0.5
	var rw := d.ramp_width * 0.5
	var k := tan(deg_to_rad(d.ramp_slope)) * SKY_STEP
	const JOIN := 22   # точек на отвод от полотна
	var pts := PackedVector3Array()
	var hw := PackedFloat32Array()
	var inner := PackedByteArray()
	var outer := PackedByteArray()
	var dmg := PackedFloat32Array()
	var y := 0.0
	var open := 0
	var cost := 0.0
	var g := 0.0
	var j := 0
	while true:
		var q := i + along * j
		if q < 45 or q > n - 6 or j > 260:
			return {}
		var off := lerpf(half - rw, half + rw - 0.3, smoothstep(0.0, 1.0, float(j) / float(JOIN)))
		off += 12.0 * smoothstep(0.0, 1.0, float(j - JOIN - 8) / 45.0)
		var nr := -_sw_dir(q).orthogonal() * side   # orthogonal() в Godot смотрит влево
		var p := _sw_line[q] + nr * off
		var c := Vector2i((p / CELL).floor())
		if c.x < 6 or c.y < 6 or c.x > MAP_W - 7 or c.y > MAP_H - 7:
			return {}
		if j <= JOIN + 8:
			y = _sw_h[q] - 0.03
		else:
			y -= k * smoothstep(0.0, 1.0, float(j - JOIN - 8) / 8.0)
		g = _surf_raw(p.x, p.y)
		if off - rw < half - 0.05:
			open = j
		if y < g + 5.0:
			var t := _sw_touch(p, nr, rw + 2.0)
			if t == INF:
				return {}
			cost = maxf(cost, t)
		pts.append(Vector3(p.x, y, p.y))
		hw.append(rw)
		inner.append(1 if off - rw > half + 0.4 else 0)
		outer.append(1 if off + rw > half + 0.3 and y > g + 0.8 else 0)
		dmg.append(0.0)
		if y <= g + 0.02:
			break
		j += 1
	if pts.size() < 40:
		return {}
	pts[pts.size() - 1].y = g - 0.02
	if not _hw_dots.is_empty():
		cost += _highway_dist(Vector2i((Vector2(pts[pts.size() - 1].x, pts[pts.size() - 1].z) / CELL).floor())) * CELL * 0.03
	# поближе к родной деревне: первый съезд искать не придётся
	cost += _sw_line[i].distance_to(Vector2(village_cell) * CELL) * 0.012
	if (side > 0.0) != (along > 0):
		cost += 4.0   # съезжать удобнее вправо
	var e := pts[pts.size() - 1]
	var e0 := pts[pts.size() - 4]
	# «право» полосы — по её собственному ходу
	var flip := (side > 0.0) == (along > 0)
	return {"i": i, "side": side, "along": along, "cost": cost, "from": mini(i, i + along * j), "to": maxi(i, i + along * j),
		"open0": mini(i, i + along * (open + 1)), "open1": maxi(i, i + along * (open + 1)), "at": Vector2(e.x, e.z), "g": g,
		"dir": Vector2(e.x - e0.x, e.z - e0.z).normalized(),
		"strip": {"pts": pts, "hw": hw, "left": inner if flip else outer, "right": outer if flip else inner, "dmg": dmg, "kind": "ramp"}}

func _sw_index(si: int) -> void:
	var s: Dictionary = sw_strips[si]
	var pts: PackedVector3Array = s["pts"]
	for i in pts.size() - 1:
		var r := float(s["hw"][i]) + 2.0
		for y in range(int((pts[i].z - r) / 8.0), int((pts[i].z + r) / 8.0) + 1):
			for x in range(int((pts[i].x - r) / 8.0), int((pts[i].x + r) / 8.0) + 1):
				var k := Vector2i(x, y)
				if not _sw_grid.has(k):
					_sw_grid[k] = []
				(_sw_grid[k] as Array).append(Vector2i(si, i))

# ───── ЗЕМЛЯ ─────

# Где полотно ниже двух метров, земля поднимается к нему насыпью, а бугры выше — срезаны. Дороги эти места обходят
func _sw_land(ag: AStarGrid2D, d: SkywayDef) -> void:
	const EASE := 9.0
	var want := {}   # точка карты высот → номер в списках ниже
	var w_key := PackedFloat64Array()
	var w_y := PackedFloat64Array()
	var w_out := PackedFloat64Array()   # расстояние за краем
	var w_tip := PackedFloat64Array()
	var all := sw_strips.duplicate()
	for g: Dictionary in _sw_gaps:   # между плитами можно проехать: полоса земли без ям и бугров
		var line := PackedVector3Array()
		var wide := PackedFloat32Array()
		# проезд идёт от плиты к плите, а если его пересекает старое шоссе — через полотно шоссе, вровень с ним
		var marks: Array = [[int(g["i0"]), float(g["y0"])]]
		for i in range(int(g["i0"]) + 1, int(g["i1"])):
			var q := Vector2i((_sw_line[i] / HM_RES).round())
			if surf_rmask[q.y * surf_hn + q.x] == 1:
				marks.append([i, surf_hm[q.y * surf_hn + q.x]])
		marks.append([int(g["i1"]), float(g["y1"])])
		var at := 0
		for i in range(int(g["i0"]), int(g["i1"]) + 1):
			while i > int(marks[at + 1][0]):
				at += 1
			var t := smoothstep(0.0, 1.0, float(i - int(marks[at][0])) / float(maxi(1, int(marks[at + 1][0]) - int(marks[at][0]))))
			line.append(Vector3(_sw_line[i].x, lerpf(marks[at][1], marks[at + 1][1], t) + 0.12, _sw_line[i].y))
			wide.append(minf(d.slab_width * 0.5, 9.0))
		all.append({"pts": line, "hw": wide})
	for s: Dictionary in all:
		var pts: PackedVector3Array = s["pts"]
		var ends := {}   # край → лежит ли он на земле
		for e: int in [0, pts.size() - 1]:
			ends[e] = pts[e].y - _surf_raw(pts[e].x, pts[e].z) < 1.0
		for i in pts.size():
			Loading.tick()
			var p := pts[i]
			var clear := p.y - _surf_raw(p.x, p.z)
			var hw: float = s["hw"][i]
			var tip := -1.0   # сколько метров до лежащего на земле края; −1 — полоса между плитами
			if s.has("kind"):
				tip = 999.0
				for e: int in [0, pts.size() - 1]:
					if ends[e]:
						tip = minf(tip, pts[e].distance_to(p))
			if clear < 6.0:
				for y in range(int((p.z - hw) / 4.0), int((p.z + hw) / 4.0) + 1):
					for x in range(int((p.x - hw) / 4.0), int((p.x + hw) / 4.0) + 1):
						var g := Vector2i(x, y)
						if ag.is_in_boundsv(g):
							ag.set_point_weight_scale(g, 60.0)
			var r := hw + EASE
			var t := Vector2(pts[mini(pts.size() - 1, i + 1)].x - pts[maxi(0, i - 1)].x, pts[mini(pts.size() - 1, i + 1)].z - pts[maxi(0, i - 1)].z).normalized()
			for jj in range(maxi(0, int((p.z - r) / HM_RES)), mini(surf_hn - 1, int((p.z + r) / HM_RES) + 1) + 1):
				for ii in range(maxi(0, int((p.x - r) / HM_RES)), mini(surf_hn - 1, int((p.x + r) / HM_RES) + 1) + 1):
					var o := Vector2(float(ii) * HM_RES - p.x, float(jj) * HM_RES - p.z)
					var q := jj * surf_hn + ii
					var dist := o.length()
					if dist > r or tip > 14.0 and p.y - surf_hm[q] > 3.0:
						continue
					var out := maxf(0.0, dist - hw)
					# из всех точек полотна над этим местом решает ближайшая
					var key := absf(o.dot(t)) + out * 4.0
					var at: int = want.get(q, -1)
					if at < 0:
						want[q] = w_key.size()
						w_key.append(key)
						w_y.append(p.y)
						w_out.append(out)
						w_tip.append(tip)
					elif key < w_key[at]:
						w_key[at] = key
						w_y[at] = p.y
						w_out[at] = out
						w_tip[at] = tip
	var cells := {}
	for q: int in want:
		Loading.tick()
		if surf_rmask[q] == 1:
			continue   # старое шоссе не трогаем
		var w: int = want[q]
		var y := w_y[w]
		var out := w_out[w]
		var tip := w_tip[w]
		if tip < 0.0:
			surf_hm[q] = lerpf(y - 0.12, surf_hm[q], smoothstep(0.0, 1.0, out / EASE))
		else:
			# у края земля подходит к плите вплотную, дальше уходит из-под неё; сбоку срезана откосом, без стен
			var top := y - 0.12 - clampf(tip * 0.12, 0.0, 1.5)
			surf_hm[q] = minf(surf_hm[q], lerpf(top, maxf(top, surf_hm[q]), smoothstep(0.0, 1.0, out / EASE)))
			if tip < 14.0:
				surf_hm[q] = maxf(surf_hm[q], y - 0.12 - tip * 0.35 - out * 0.5)
		_road_h0[q] = surf_hm[q]
		cells[Vector2i(int(float(q % surf_hn) * HM_RES / CELL), int(float(q / surf_hn) * HM_RES / CELL))] = true
	for c: Vector2i in cells:
		if _inb(c.x, c.y):
			var fc := _cc(c)
			floor_h[_idx(c.x, c.y)] = _surf_raw(fc.x, fc.z)

# Под полотном не растут деревья и ничего не стоит. low — только там, где низко: зовётся до заправок (под высоким полотном
# они стоят спокойно), второй раз — после них, со всей остальной площадью
func _sw_under(low := false) -> void:
	for g: Dictionary in _sw_gaps:   # проезд между плитами тоже чист
		for i in range(int(g["i0"]), int(g["i1"]) + 1):
			var m := _cell_of(Vector3(_sw_line[i].x, 0, _sw_line[i].y))
			for y in range(-5, 6):
				for x in range(-5, 6):
					var c := m + Vector2i(x, y)
					if _inb(c.x, c.y) and Vector2(x, y).length() < 5.5:
						_sw_near[c] = true
						if not surf_props.has(c):
							surf_props[c] = "path"
	for s: Dictionary in sw_strips:
		var pts: PackedVector3Array = s["pts"]
		for i in pts.size():
			var p := pts[i]
			if low and p.y - _surf_raw(p.x, p.z) > 15.0:
				continue
			var r := float(s["hw"][i])
			for y in range(int((p.z - r - 6.0) / CELL), int((p.z + r + 6.0) / CELL) + 1):
				for x in range(int((p.x - r - 6.0) / CELL), int((p.x + r + 6.0) / CELL) + 1):
					if not _inb(x, y):
						continue
					var c := Vector2i(x, y)
					var far := Vector2((float(x) + 0.5) * CELL - p.x, (float(y) + 0.5) * CELL - p.z).length() - r
					if far < 0.5:
						sw_cells[c] = true
						if not surf_props.has(c):
							surf_props[c] = "path"
					elif far < 6.0:
						_sw_near[c] = true

# где полотно у самой земли, травинки сквозь него не торчат
func _sw_bare(no_grass: Image) -> void:
	for s: Dictionary in sw_strips:
		var pts: PackedVector3Array = s["pts"]
		for i in pts.size():
			if pts[i].y - _surf_raw(pts[i].x, pts[i].z) > 1.6:
				continue
			var r := int(float(s["hw"][i]) / HM_RES)
			var c := Vector2i(int(pts[i].x / HM_RES), int(pts[i].z / HM_RES))
			for y in range(-r, r + 1):
				var w := int(sqrt(float(r * r - y * y)))
				no_grass.fill_rect(Rect2i(c.x - w, c.y + y, w * 2 + 1, 1), Color.WHITE)

func _road_verge() -> void:
	super()
	_sw_under()

func _prop_blocked(c: Vector2i) -> bool:
	return _sw_near.has(c) or super(c)

# ───── СЕТКА ─────

var _sw_st: Array = []   # [полотно, бетон, свет]: SurfaceTool

# углы — против часовой стрелки, если смотреть снаружи
func _sw_quad(m: int, a: Vector3, b: Vector3, c: Vector3, e: Vector3, uv: Array = [], hw := 0.0, dmg := 0.0) -> void:
	var st: SurfaceTool = _sw_st[m]
	var nm := (b - a).cross(c - a)
	if nm.length_squared() < 0.000001:
		nm = (c - a).cross(e - a)
	st.set_normal(nm.normalized())
	st.set_uv2(Vector2(hw, dmg))
	var v := [a, b, c, e]
	for k: int in [0, 2, 1, 0, 3, 2]:
		st.set_uv(uv[k] if uv.size() == 4 else Vector2.ZERO)
		st.add_vertex(v[k])

# брус: середина, оси (половины сторон)
func _sw_box(m: int, c: Vector3, x: Vector3, y: Vector3, z: Vector3) -> void:
	if x.cross(y).dot(z) < 0.0:
		z = -z
	for f: Array in [[x, y, z], [-x, z, y], [y, z, x], [-y, x, z], [z, x, y], [-z, y, x]]:
		var o: Vector3 = c + f[0]
		_sw_quad(m, o - f[1] - f[2], o + f[1] - f[2], o + f[1] + f[2], o - f[1] + f[2])

var _sw_mat_list: Array[ShaderMaterial] = []   # полотно, бетон, съезды

# картинка и разметка полотна: зовётся и при правке config/skyway.tres на ходу
func _sw_look() -> void:
	var d := _sw_def()
	for m in _sw_mat_list:
		m.set_shader_parameter("road_tex", d.road_tex)
		m.set_shader_parameter("road_size", maxf(d.road_size, 0.05))
		m.set_shader_parameter("lay", PicTex.lay(d.road_turn, d.road_shift, d.road_size, true))
		m.set_shader_parameter("stretch", maxf(d.road_stretch, 0.05))
		m.set_shader_parameter("own", d.road_own_color if d.road_tex != null else 0.0)
		m.set_shader_parameter("road_color", d.road_color)
		m.set_shader_parameter("line_color", d.line_color)
		m.set_shader_parameter("lines", d.lines)
		m.set_shader_parameter("cracks", d.cracks)

func _sw_mats(d: SkywayDef) -> Array:
	if _sw_noise == null:
		var nz := FastNoiseLite.new()
		nz.seed = 7
		nz.frequency = 0.02
		nz.fractal_octaves = 4
		var im := nz.get_seamless_image(256, 256)
		im.generate_mipmaps()
		_sw_noise = ImageTexture.create_from_image(im)
	var out := []
	for deck: bool in [true, false]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/skyway.gdshader")
		m.set_shader_parameter("deck", deck)
		m.set_shader_parameter("noise_t", _sw_noise)
		m.set_shader_parameter("concrete", d.concrete_color)
		m.set_shader_parameter("middle_color", d.middle_color)
		m.set_shader_parameter("lane", d.lane_width)
		m.set_shader_parameter("cube", 0.0 if sg_on else 0.25)
		out.append(m)
	var ramp: ShaderMaterial = out[0].duplicate()
	ramp.set_shader_parameter("marks", false)
	_sw_mat_list.append_array([out[0], out[1], ramp])
	_sw_look()
	var glow := StandardMaterial3D.new()
	glow.albedo_color = d.lamp_color
	glow.emission_enabled = true
	glow.emission = d.lamp_color
	glow.emission_energy_multiplier = d.lamp_glow
	out.append(glow)
	out.append(ramp)
	return out

func _sw_build() -> void:
	_sw_mat_list.clear()   # материалы прежнего мира
	_sw_rng.seed = hash("skyway mesh") + int(surf_loc.get("seed", 1))   # после пещеры обломки лежат там же
	if sw_strips.is_empty():
		return
	var d := _sw_def()
	_sw_rng.seed = hash("skyway look") + int(surf_loc.get("seed", 1))
	var mats := _sw_mats(d)
	for s: Dictionary in sw_strips:
		Loading.tick()
		var n: int = (s["pts"] as PackedVector3Array).size()
		var a := 0
		while a < n - 1:
			var b := mini(n - 1, a + SKY_CHUNK)
			if n - 1 - b < 4:
				b = n - 1
			_sw_begin()
			_sw_piece(s, a, b, d)
			_sw_pillars(s, a, b, d)
			_sw_flush([mats[0] if s["kind"] == "main" else mats[3], mats[1], _sw_lamp(mats[2], (s["pts"] as PackedVector3Array)[(a + b) / 2])])
			a = b
	for g: Dictionary in _sw_gaps:
		_sw_begin()
		_sw_ruin(g, d)
		_sw_flush([mats[0], mats[1], mats[2]])
	for e: Vector2i in _sw_edges():
		Loading.tick()
		_sw_begin()
		_sw_heap(e, d)
		_sw_flush([mats[0], mats[1], mats[2]])
		if d.signs:
			_sw_sign({"i": e.x - e.y * 14, "s": e.y, "text": d.edge_text}, d, mats)
	if d.signs:
		for m: Dictionary in _sw_marks:
			_sw_sign(m, d, mats)

# чем светят фонари у точки p и какого цвета полотно на карте: свой кусок или чужой — 12e4_skyway_guard.gd
func _sw_lamp(m: Material, _p: Vector3) -> Material:
	return m

func _sw_map_col(_c: Vector2i) -> Color:
	return Color(0.66, 0.65, 0.63)

# где трасса уходит за край мира: [точка, куда по трассе край: −1 — назад, 1 — вперёд]. Полотно там целиком внутри мира
func _sw_edges() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var half := _sw_def().width * 0.5
	var world := Rect2(Vector2.ZERO, Vector2(MAP_W, MAP_H) * CELL)
	var inside := func(i: int) -> bool:
		var x := _sw_dir(i).orthogonal() * half
		var r := world.grow(-7.0)
		return r.has_point(_sw_line[i] + x) and r.has_point(_sw_line[i] - x)
	var n := _sw_line.size()
	for s: int in [-1, 1]:   # с начала трассы и с её конца
		var end := 0 if s < 0 else n - 1
		if n == 0 or world.has_point(_sw_line[end]):
			continue
		var i := end
		while i > 0 and i < n - 1 or i == end:
			i -= s
			if inside.call(i):
				if _sw_on(Vector3(_sw_line[i].x, _sw_h[i] + 0.5, _sw_line[i].y)):
					out.append(Vector2i(i, s))
				break
	return out

# завал у края мира: бетонные блоки поперёк всего полотна, за ними обломки. Дальше ехать некуда, и это видно
func _sw_heap(e: Vector2i, d: SkywayDef) -> void:
	var at := _sw_line[e.x]
	var f2 := _sw_dir(e.x) * float(e.y)
	var f := Vector3(f2.x, 0, f2.y)
	var x := Vector3(-f.z, 0, f.x)
	var c := Vector3(at.x, _sw_h[e.x], at.y)
	var half := d.width * 0.5
	var n := maxi(2, int(ceil(d.width / 3.2)))
	var w := d.width / float(n)
	for i in n:
		var p := c + x * (-half + w * (float(i) + 0.5))
		var bs := Basis(Vector3.UP, _sw_rng.randf_range(-0.06, 0.06))
		var h := _sw_rng.randf_range(1.0, 1.25)
		_sw_box(1, p + Vector3(0, h, 0), bs * x * (w * 0.5 + 0.05), Vector3(0, h, 0), bs * f * 0.5)
	for i in n * 2:
		var p := c + x * _sw_rng.randf_range(-half + 2.0, half - 2.0) + f * _sw_rng.randf_range(1.8, 4.5)
		var sz := Vector3(_sw_rng.randf_range(0.8, 2.4), _sw_rng.randf_range(0.4, 1.4), _sw_rng.randf_range(0.6, 1.6))
		var bs := Basis.from_euler(Vector3(_sw_rng.randf_range(-0.5, 0.5), _sw_rng.randf() * TAU, _sw_rng.randf_range(-0.4, 0.4)))
		_sw_box(1, p + Vector3(0, sz.y * 0.8, 0), bs.x * sz.x, bs.y * sz.y, bs.z * sz.z)

func _sw_begin() -> void:
	_sw_st = []
	for k in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_sw_st.append(st)

# возвращает [сетка, тело] (пусто — нечего строить)
func _sw_flush(mats: Array) -> Array:
	var mesh := ArrayMesh.new()
	var solid := PackedVector3Array()
	for k in 3:
		var arr: Array = (_sw_st[k] as SurfaceTool).commit_to_arrays()
		if arr[Mesh.ARRAY_VERTEX] == null or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[k])
		if k < 2:
			solid.append_array(arr[Mesh.ARRAY_VERTEX])
	_sw_st = []
	if solid.is_empty():
		return []
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	world_root.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(solid)
	cs.shape = sh
	body.add_child(cs)
	world_root.add_child(body)
	return [mi, body]

func _sw_piece(s: Dictionary, a: int, b: int, d: SkywayDef) -> void:
	var pts: PackedVector3Array = s["pts"]
	var n := pts.size()
	var main: bool = s["kind"] == "main"
	var nr := func(i: int) -> Vector3:
		var t := pts[mini(n - 1, i + 1)] - pts[maxi(0, i - 1)]
		return Vector3(-t.z, 0, t.x).normalized()   # вправо по ходу
	var rail := d.rail_height
	for i in range(a, b):
		var p := pts[i]
		var q := pts[i + 1]
		var x0: Vector3 = nr.call(i)
		var x1: Vector3 = nr.call(i + 1)
		var w0: float = s["hw"][i]
		var w1: float = s["hw"][i + 1]
		var v0 := float(i) * SKY_STEP
		var v1 := v0 + SKY_STEP
		var dm: float = s["dmg"][i]
		var l0 := p - x0 * w0
		var r0 := p + x0 * w0
		var l1 := q - x1 * w1
		var r1 := q + x1 * w1
		_sw_quad(0, l0, r0, r1, l1, [Vector2(-w0, v0), Vector2(w0, v0), Vector2(w1, v1), Vector2(-w1, v1)], w0, dm)
		var dn := Vector3(0, -SKY_THICK, 0)
		_sw_quad(1, l1, l1 + dn, l0 + dn, l0, [], 0.0, dm)
		_sw_quad(1, r0, r0 + dn, r1 + dn, r1, [], 0.0, dm)
		# низ: плита и утолщение посередине
		var c := 0.62 if main else 0.5
		var core := Vector3(0, -(SKY_CORE if main else 1.7), 0)
		var kl0 := p - x0 * w0 * c + core
		var kr0 := p + x0 * w0 * c + core
		var kl1 := q - x1 * w1 * c + core
		var kr1 := q + x1 * w1 * c + core
		_sw_quad(1, l1 + dn, kl1, kl0, l0 + dn, [], 0.0, dm)
		_sw_quad(1, kl1, kr1, kr0, kl0, [], 0.0, dm)
		_sw_quad(1, r0 + dn, kr0, kr1, r1 + dn, [], 0.0, dm)
		if rail > 0.0:
			for e: Array in [[l0, l1, x0, x1, s["left"][i]], [r0, r1, -x0, -x1, s["right"][i]]]:
				if int(e[4]) == 0:
					continue
				var hh := Vector3(0, rail * (1.0 if dm < 0.05 else _sw_rng.randf_range(0.35, 1.0)), 0)
				var m0: Vector3 = (e[0] as Vector3) + (e[2] as Vector3) * 0.2
				var m1: Vector3 = (e[1] as Vector3) + (e[3] as Vector3) * 0.2
				_sw_box(1, (m0 + m1) * 0.5 + hh * 0.5, (m1 - m0) * 0.5, hh * 0.5, (e[2] as Vector3) * 0.2)
	# торцы
	for e: Array in [[0, a == 0, 1.0], [n - 1, b == n - 1, -1.0]]:
		if bool(e[1]):
			var i: int = e[0]
			var x: Vector3 = nr.call(i) * float(s["hw"][i])
			var dn := Vector3(0, -SKY_CORE * 0.8, 0)
			if float(e[2]) > 0.0:
				_sw_quad(1, pts[i] - x, pts[i] - x + dn, pts[i] + x + dn, pts[i] + x)
			else:
				_sw_quad(1, pts[i] + x, pts[i] + x + dn, pts[i] - x + dn, pts[i] - x)

# столб из земли до балки; внизу дорога — столба нет
func _sw_leg(p: Vector3, top: float, w: float, f: Vector3) -> bool:
	for o: Vector2 in [Vector2.ZERO, Vector2(w, w), Vector2(-w, w), Vector2(w, -w), Vector2(-w, -w)]:
		if _road_at(p.x + o.x, p.z + o.y):
			return false
	for r: Rect2 in _surf_cut:
		if r.grow(w + 1.0).has_point(Vector2(p.x, p.z)):
			return false
	for e: Vector2i in _sw_grid.get(Vector2i(int(p.x / 8.0), int(p.z / 8.0)), []):   # съезд внизу столб не пересекает
		var q: Vector3 = sw_strips[e.x]["pts"][e.y]
		if q.y < top - 1.5 and Vector2(q.x - p.x, q.z - p.z).length() < float(sw_strips[e.x]["hw"][e.y]) + w:
			return false
	var g := _surf_raw(p.x, p.z) - 1.5
	if top - g < 2.5:
		return false
	var x := f * w * 0.5
	var z := Vector3(-f.z, 0, f.x) * w * 0.5
	_sw_box(1, Vector3(p.x, (g + top) * 0.5, p.z), x, Vector3(0, (top - g) * 0.5, 0), z)
	_sw_box(1, Vector3(p.x, g + 1.9, p.z), x * 1.45, Vector3(0, 1.0, 0), z * 1.45)   # подошва
	return true

func _sw_pillars(s: Dictionary, a: int, b: int, d: SkywayDef) -> void:
	var pts: PackedVector3Array = s["pts"]
	var n := pts.size()
	var main: bool = s["kind"] == "main"
	var every := maxi(4, int((d.pillar_every if main else minf(d.pillar_every, 24.0)) / SKY_STEP))
	var lamp := int(d.lamp_every / SKY_STEP)
	for i in range(a, b):
		var p := pts[i]
		var t := pts[mini(n - 1, i + 1)] - pts[maxi(0, i - 1)]
		var f := Vector3(t.x, 0, t.z).normalized()
		var x := Vector3(-f.z, 0, f.x)
		var hw: float = s["hw"][i]
		if i % every == every / 2 and p.y - _surf_raw(p.x, p.z) > 4.5:
			var w := d.pillar_size if main else minf(d.pillar_size, 1.8)
			var low := SKY_CORE if main else 1.7
			var legs: Array = [0.0]
			if main:
				legs = [-0.5, 0.5] if hw < 34.0 else [-0.6, 0.0, 0.6]
			var beam := p.y - low - w * 0.45
			var any := false
			for l: float in legs:
				for k: float in [0.0, 0.18, -0.18, 0.36, -0.36]:   # внизу дорога — столб сдвигается вбок
					if _sw_leg(p + x * hw * clampf(l + (k if main else 0.0), -0.85, 0.85), beam, w, f):
						any = true
						break
			if any:
				_sw_box(1, Vector3(p.x, beam, p.z), f * w * 0.6, Vector3(0, w * 0.45, 0), x * hw * (0.82 if main else 0.8))
		if main and lamp > 0 and i % lamp == lamp / 2 and float(s["dmg"][i]) == 0.0:
			_sw_box(1, p + Vector3(0, 0.35, 0), f * 0.6, Vector3(0, 0.35, 0), x * 0.35)
			_sw_box(1, p + Vector3(0, 5.0, 0), f * 0.11, Vector3(0, 5.0, 0), x * 0.11)
			_sw_box(1, p + Vector3(0, 9.9, 0), f * 0.08, Vector3(0, 0.08, 0), x * 3.4)
			for e: float in [-1.0, 1.0]:
				_sw_box(2, p + Vector3(0, 9.78, 0) + x * 2.9 * e, f * 0.2, Vector3(0, 0.07, 0), x * 0.6)

# обрыв: одинокие опоры и обломки, посередине можно проехать
func _sw_ruin(g: Dictionary, d: SkywayDef) -> void:
	var lane := func(p: Vector3) -> bool:   # тут едут: трасса между плитами или сама плита
		for i in range(int(g["i0"]) - 3, int(g["i1"]) + 4):
			if _sw_line[i].distance_to(Vector2(p.x, p.z)) < 12.5:
				return true
		return _sw_y(p.x, p.z) != -INF or _road_at(p.x, p.z)
	var a: Vector2 = g["a"]
	var b: Vector2 = g["b"]
	var f2 := (b - a).normalized()
	var f := Vector3(f2.x, 0, f2.y)
	var x := Vector3(-f.z, 0, f.x)
	var half := d.width * 0.5
	var m := (a + b) * 0.5
	var c := Vector3(m.x, _surf_raw(m.x, m.y), m.y)
	for e: float in [-0.62, 0.62]:
		var p := c + x * half * e
		if lane.call(p):
			continue
		_sw_leg(p, _surf_raw(p.x, p.z) + d.height * _sw_rng.randf_range(0.45, 0.85), d.pillar_size, f)
	var len := a.distance_to(b) * 0.5 + 25.0
	for k in int(26.0 * d.width / 48.0) + 6:
		var side := (1.0 if k % 2 == 0 else -1.0) * _sw_rng.randf_range(0.0, 1.0)
		var p := c + f * _sw_rng.randf_range(-len, len) + x * (signf(side) * (minf(d.slab_width * 0.5, half) + 3.0) + side * maxf(2.0, half - d.slab_width * 0.5 - 3.0))
		if lane.call(p):
			continue
		p.y = _surf_raw(p.x, p.z)
		var sz := Vector3(_sw_rng.randf_range(0.6, 2.6), _sw_rng.randf_range(0.3, 0.8), _sw_rng.randf_range(0.6, 2.0))
		var bs := Basis.from_euler(Vector3(_sw_rng.randf_range(-0.5, 0.5), _sw_rng.randf() * TAU, _sw_rng.randf_range(-0.4, 0.4)))
		_sw_box(1, p + Vector3(0, sz.y * 0.5, 0), bs.x * sz.x, bs.y * sz.y, bs.z * sz.z)

# зелёный щит на раме над своей половиной дороги
func _sw_sign(m: Dictionary, d: SkywayDef, mats: Array) -> void:
	var i: int = clampi(int(m["i"]), 4, _sw_line.size() - 5)
	var f2 := _sw_dir(i) * float(m["s"])
	var f := Vector3(f2.x, 0, f2.y)
	var x := Vector3(-f.z, 0, f.x)   # вправо по ходу
	var p := Vector3(_sw_line[i].x, _sw_h[i], _sw_line[i].y)
	if not _sw_on(p + Vector3(0, 0.5, 0)):
		return
	var half := d.width * 0.5
	_sw_begin()
	for e: float in [1.0, half - 0.4]:
		_sw_box(1, p + x * e + Vector3(0, 4.2, 0), f * 0.16, Vector3(0, 4.2, 0), x * 0.16)
	_sw_box(1, p + x * half * 0.5 + Vector3(0, 8.2, 0), f * 0.14, Vector3(0, 0.14, 0), x * half * 0.5)
	_sw_box(1, p + x * half * 0.5 + Vector3(0, 6.2, 0), f * 0.1, Vector3(0, 0.1, 0), x * half * 0.5)
	_sw_flush([mats[0], mats[1], mats[2]])
	var root := Node3D.new()
	root.basis = Basis(x, Vector3.UP, -f)   # лицом к тому, кто едет по f
	root.position = p + x * half * 0.5 + Vector3(0, 7.2, 0) - f * 0.3
	world_root.add_child(root)
	var w := minf(half * 0.8, 11.0)
	_mesh_box(root, Vector3.ZERO, Vector3(w + 0.3, 3.7, 0.12), Color(0.85, 0.85, 0.8))
	_mesh_box(root, Vector3(0, 0, 0.05), Vector3(w, 3.4, 0.12), Color(0.05, 0.3, 0.18))
	var lab := Label3D.new()
	lab.text = String(m["text"])
	lab.font_size = 96
	lab.outline_size = 0
	var most := 1
	for l: String in lab.text.split("\n"):
		most = maxi(most, l.length())
	lab.pixel_size = minf(0.0135, w * 0.9 / (float(most) * 56.0))
	lab.modulate = Color(0.95, 0.95, 0.9)
	lab.position = Vector3(0, 0, 0.125)
	WorldText.on_top(lab)
	root.add_child(lab)
