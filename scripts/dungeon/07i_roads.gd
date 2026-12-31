extends "res://scripts/dungeon/07h_mountain_roads.gd"
# ДОРОГИ. Где идут и как петляют — world.tres → «Дороги»; виды (ширина, картинка, колеи, трава) — config/roads/*.tres.
# 1) поиск пути по сетке 4 м в обход воды и обрывов (_surf_roads); 2) путь сглаживается и петляет, но только там, где свободно
# (_road_add); 3) дорога ложится на карту высот шагом 0.5 м (_road_paint): край, середина и вид — в surf_rside, surf_rmid, surf_rkind.
# Свои случайные числа: остальной мир (gen_rng) бросает те же кости.

const ROAD_KINDS := 16       # больше видов шейдер земли не держит
const ROAD_SIDE := 1.5       # на сколько за краем дороги ещё пишем вид и расстояния, м

var _road_cache: Array[RoadDef] = []
var _road_seed := 0
var _road_rng := RandomNumberGenerator.new()
var _road_own := {}          # клетка поиска (4 м) → точки дорог в ней
var _road_bad := {}          # клетки поиска, где круто
var _road_kind := -1         # вид, на котором кончилась прошлая дорога
var _road_h0 := PackedFloat32Array()   # высоты до дорог
var _road_md := PackedFloat32Array()   # сколько до ближайшей середины, м
var _road_exits: Array = []            # съезды с шоссе: {at, dir, name}
var _hw_dots := PackedVector2Array()   # редкие точки шоссе: быстро узнать, далеко ли до него
var _hw_calm: Array[int] = []         # середины прямых кусков шоссе: здесь полотно ещё и ровное
var _hw_map := PackedFloat32Array()
var _road_hs: Array = []               # высоты полотна каждой дороги, по точкам surf_road_pts
var _road_brim := PackedFloat32Array() # клетка поиска → 1 у самого обрыва, 0 — далеко от него (пусто — road_bank = 0)
var _road_w := PackedFloat32Array()    # чья высота главнее: ближе к середине — больше

func _road_defs() -> Array[RoadDef]:
	if _road_cache.is_empty():
		var out: Array[RoadDef] = []
		if DirAccess.dir_exists_absolute("res://config/roads"):
			for pth: String in Game._list_res("res://config/roads"):
				var r := load(pth) as RoadDef
				if r != null and out.size() < ROAD_KINDS:
					out.append(r)
		if out.is_empty():
			out.append(RoadDef.new())
		_road_cache = out
	return _road_cache

func _road_reload() -> void:
	_road_cache = []

func _surf_roads() -> void:
	surf_road = PackedByteArray()
	surf_road.resize(MAP_W * MAP_H)
	surf_rmask = PackedByteArray()
	surf_road_pts = []
	surf_road_hw = []
	_road_open()
	var wd := _wdef()
	if not wd.roads:
		_hill_path_mark()
		_mount_roads_mark()
		_road_close()
		return
	# поиск пути — по сетке 2×2 клетки (вчетверо меньше точек; дорога потом всё равно сглаживается)
	var GW := MAP_W / 2
	var GH := MAP_H / 2
	var ag := AStarGrid2D.new()
	ag.region = Rect2i(0, 0, GW, GH)
	ag.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	ag.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	ag.update()
	var lim := maxf(wd.max_step, 1.0) + 0.01
	var wn := FastNoiseLite.new()
	wn.seed = _road_seed
	wn.frequency = 0.05
	wn.fractal_octaves = 2
	var solid := PackedByteArray()   # занятые клетки: для потоков всё заранее (см. _par)
	solid.resize(MAP_W * MAP_H)
	for i in solid.size():
		solid[i] = 1 if grid[i] != FLOOR or pool_map[i] == 1 else 0
	var walls := _plat_walls()   # стены плато: дороги не идут ни сквозь них, ни вплотную
	for i in walls.size():
		if walls[i] == 1:
			solid[i] = 1
	for q: Vector2i in surf_props:
		if q.x >= 0 and q.y >= 0 and q.x < MAP_W and q.y < MAP_H:
			solid[q.y * MAP_W + q.x] = 1
	var wander := wd.road_wander * 5.0
	# вес каждой точки: −1 — нельзя; считается во всех потоках, в сетку заносится здесь
	var wparts := _par(GH, func(y0: int, y1: int) -> Array:
		var o := PackedFloat32Array()
		var steep: Array[Vector2i] = []
		for gy in range(y0, y1):
			for gx in GW:
				var i := gy * 2 * MAP_W + gx * 2
				if solid[i] + solid[i + 1] + solid[i + MAP_W] + solid[i + MAP_W + 1] >= 2:
					o.append(-1.0)
					continue
				var h := floor_h[i]
				var st := 0.0
				if gx * 2 + 2 < MAP_W: st = maxf(st, absf(floor_h[i + 2] - h))
				if gy * 2 + 2 < MAP_H: st = maxf(st, absf(floor_h[i + MAP_W * 2] - h))
				if gx >= 1: st = maxf(st, absf(floor_h[i - 2] - h))
				if gy >= 1: st = maxf(st, absf(floor_h[i - MAP_W * 2] - h))
				st *= 0.5
				# road_wander: где-то «почва хуже», и дорога делает крюк
				var ww := wander * clampf(0.5 + wn.get_noise_2d(gx, gy) * 1.4, 0.0, 1.0)
				o.append(1.0 + ww + st * 4.0 + (30.0 if st > lim else 0.0))
				if st > lim:
					steep.append(Vector2i(gx, gy))
		return [o, steep])
	_road_brim_make(GW, GH)
	var gi := 0
	for part: Array in wparts:
		for v: float in part[0]:
			if v >= 0.0 and not _road_brim.is_empty():
				v += _road_brim[gi] * BRIM_COST
			if v < 0.0:
				ag.set_point_solid(Vector2i(gi % GW, gi / GW), true)
			else:
				ag.set_point_weight_scale(Vector2i(gi % GW, gi / GW), v)
			gi += 1
		for g: Vector2i in part[1]:
			_road_bad[g] = true
	# дома и тоннели — сквозь них дорога не идёт
	for r: Rect2 in _surf_cut:
		for y in range(int(r.position.y / (CELL * 2.0)), int(r.end.y / (CELL * 2.0)) + 1):
			for x in range(int(r.position.x / (CELL * 2.0)), int(r.end.x / (CELL * 2.0)) + 1):
				var g2 := Vector2i(x, y)
				if ag.is_in_boundsv(g2) and r.has_point(Vector2(float(x) * CELL * 2.0 + CELL, float(y) * CELL * 2.0 + CELL)):
					ag.set_point_solid(g2, true)
	var from := (village_cell + Vector2i(0, 3)) / 2
	if ag.is_point_solid(from):
		from += Vector2i(0, 1)
	var lines: Array = []
	if hill_r > 0.0:
		# с горы — только по своей дороге: гора для поиска пути закрыта, остальные дороги начинаются у подножия
		var hc := Vector2(village_cell)
		for gy in GH:
			Loading.tick()
			for gx in GW:
				if (Vector2(gx, gy) * 2.0 + Vector2(0.5, 0.5)).distance_to(hc) < hill_r + 1.0:
					ag.set_point_solid(Vector2i(gx, gy), true)
		var foot := hill_path[hill_path.size() - 1] / (CELL * 2.0)
		var bd0 := INF
		for gy in range(maxi(0, int(foot.y) - 6), mini(GH, int(foot.y) + 7)):
			for gx in range(maxi(0, int(foot.x) - 6), mini(GW, int(foot.x) + 7)):
				var dd0 := (Vector2(gx, gy) + Vector2(0.5, 0.5)).distance_to(foot)
				if dd0 < bd0 and not ag.is_point_solid(Vector2i(gx, gy)):
					bd0 = dd0
					from = Vector2i(gx, gy)
		var hl := hill_path.duplicate()
		if bd0 < INF:
			hl.append((Vector2(from) + Vector2(0.5, 0.5)) * CELL * 2.0)
		lines.append(hl)
	if not ag.is_in_boundsv(from) or ag.is_point_solid(from):
		for hl2: PackedVector2Array in lines:
			_road_add(hl2, -1.0, false)
		for ml: PackedVector2Array in mount_roads:
			_road_add(ml, -1.0, true)
		_road_close()
		return
	for hl2: PackedVector2Array in lines:
		_road_add(hl2, -1.0, false)
	# дороги расходятся от дома во все стороны: к каждой деревне и к башне от ближайшего уже связанного места
	var todo: Array[Vector2i] = []
	for vz: Dictionary in surf_villages:
		todo.append((vz["gate"] as Vector2i) / 2)
	if tower_gate.x >= 0:
		todo.append(tower_gate / 2)
	for ml: PackedVector2Array in mount_roads:   # к подножию каждой горы, дальше — по вырубленному подъёму
		todo.append(Vector2i((ml[0] / (CELL * 2.0)).floor()))
		for i in range(4, ml.size()):   # чужая дорога поперёк подъёма не идёт
			var mg := Vector2i((ml[i] / (CELL * 2.0)).floor())
			for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if ag.is_in_boundsv(mg + o) and mg + o != from:
					ag.set_point_solid(mg + o, true)
	var high := _highway_make(ag, from)
	var done: Array[Vector2i] = [from]
	var ends := {}   # клетка поиска → точная точка подножия горы
	for ml: PackedVector2Array in mount_roads:
		ends[Vector2i((ml[0] / (CELL * 2.0)).floor())] = ml[0]
	todo.append_array(_sw_make(ag, ends, from))   # концы плит и съездов хайвея (07j_skyway.gd): дороги тянутся и к ним
	if not high.is_empty():   # от родной деревни — съезд к шоссе; дальше дороги могут начинаться и от него
		var h0 := high[0]
		for g4: Vector2i in high:
			if Vector2(g4 - from).length() < Vector2(h0 - from).length():
				h0 = g4
		_road_link(ag, h0, from, h0, "Родная деревня", ends, true)
		done.append_array(high)
	while not todo.is_empty():
		Loading.tick()
		var bi := -1
		var bj := -1
		var bd := INF
		for i in todo.size():
			for j in done.size():
				var dd := Vector2(todo[i] - done[j]).length()
				if dd < bd:
					bd = dd
					bi = i
					bj = j
		var to: Vector2i = todo[bi]
		var src: Vector2i = done[bj]
		var want := to
		todo.remove_at(bi)
		if ag.is_in_boundsv(to) and ag.is_point_solid(to):
			for o: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, 2)]:
				if ag.is_in_boundsv(to + o) and not ag.is_point_solid(to + o):
					to += o
					break
		if not ag.is_in_boundsv(to) or ag.is_point_solid(to):
			continue
		var nm := ""
		for vz: Dictionary in surf_villages:
			if (vz["gate"] as Vector2i) / 2 == want:
				nm = vz["name"]
		if _road_link(ag, src, to, want, nm, ends):
			done.append(to)
	for ml: PackedVector2Array in mount_roads:
		_road_add(ml, -1.0, true)
	_road_close()

# Дорога src → to; false — пути нет. Где дорога уже лежит, второй раз не кладём: новая отходит от старой
func _road_link(ag: AStarGrid2D, src: Vector2i, to: Vector2i, want: Vector2i, nm: String, ends: Dictionary, join := false) -> bool:
	var path := ag.get_id_path(src, to)
	if path.is_empty():
		return false
	# join: в конце пути уже есть своя дорога (спуск с горы) — доходим до неё
	var tail := path.size()
	while join and tail > 0 and _road_own.has(path[tail - 1]):
		tail -= 1
	var k0 := -1
	for i in tail:
		if _road_own.has(path[i]):
			k0 = i
	var line := PackedVector2Array()
	for i in range(maxi(0, k0), mini(path.size(), tail + 1)):
		line.append((Vector2(path[i]) + Vector2(0.5, 0.5)) * CELL * 2.0)
	if line.is_empty():
		return true
	if k0 >= 0:
		line[0] = _road_near(line[0])
	if tail < path.size():
		line[line.size() - 1] = _road_near(line[line.size() - 1])
	if ends.has(want):
		line.append(ends[want])
	for part: PackedVector2Array in _road_outside(line):
		var pts := _road_add(part, _wdef().road_curves, false, -1, ends.has(want) and part[part.size() - 1] == line[line.size() - 1])
		_road_soften(ag, pts)
		if nm != "" and part[0] == line[0] and _highway_on(line[0]):
			_road_exits.append({"at": line[0], "dir": pts[mini(40, pts.size() - 1)] - line[0], "name": nm})
	return true

# куски дороги дальше roads_home от родной деревни (world.tres → «Как далеко от деревни»); 0 — вся дорога
func _road_outside(line: PackedVector2Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var far := _home_far(_wdef().roads_home)
	if far <= 0.0:
		if line.size() > 1:
			out.append(line)
		return out
	far += _wdef().road_curves   # изгиб может увести дорогу чуть ближе
	var home := (Vector2(village_cell) + Vector2(0.5, 0.5)) * CELL
	var part := PackedVector2Array()
	for p: Vector2 in line:
		if p.distance_to(home) >= far:
			part.append(p)
			continue
		if part.size() > 3:   # обрывки в пару шагов не нужны
			out.append(part)
		part = PackedVector2Array()
	if part.size() > 3 or part.size() == line.size() and part.size() > 1:
		out.append(part)
	return out

func _road_soften(ag: AStarGrid2D, pts: PackedVector2Array) -> void:
	for p: Vector2 in pts:
		var g := Vector2i((p / (CELL * 2.0)).floor())
		if ag.is_in_boundsv(g):
			ag.set_point_weight_scale(g, 0.4)

# ───── ШОССЕ ─────
# Обычная жизнь у дороги: от берега, за холмами мимо родной деревни, через середину карты разными землями и до другого берега.
# Из деревни её не видно (_home_seen), к краю карты она не жмётся: у моря только начало и конец.
# Включена башня колдуна (world.tres → wizard_tower) — кончается у неё. Возвращает клетки поиска, откуда могут отходить съезды

func _highway_make(ag: AStarGrid2D, from: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var wd := _wdef()
	var defs := _road_defs()
	var kind := -1
	for i in defs.size():
		if defs[i].highway:
			kind = i
	if not wd.highway or kind < 0:
		return out
	# своя сетка: шоссе не петляет, крутого не любит, деревни обходит
	var GW := ag.region.size.x
	var GH := ag.region.size.y
	var hg := AStarGrid2D.new()
	hg.region = ag.region
	hg.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	hg.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	hg.update()
	var wt := _join_f(_par(GH, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		for gy in range(y0, y1):
			for gx in GW:
				var g := Vector2i(gx, gy)
				if gx < 3 or gy < 3 or gx > GW - 4 or gy > GH - 4 or ag.is_point_solid(g):
					o.append(-1.0)
					continue
				var c := g * 2
				var h := _fh(c)
				var st := 0.0
				for q: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
					st = maxf(st, absf(_fh(c + q) - h))
				o.append(1.0 + st * 3.0 + (40.0 if _road_bad.has(g) else 0.0) + (0.0 if _road_brim.is_empty() else _road_brim[gy * GW + gx] * BRIM_COST))
		return o))
	for i in wt.size():
		if wt[i] < 0.0:
			hg.set_point_solid(Vector2i(i % GW, i / GW), true)
		else:
			hg.set_point_weight_scale(Vector2i(i % GW, i / GW), wt[i])
	var keep := func(c: Vector2i, r: int, w: float) -> void:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var g := c + Vector2i(dx, dy)
				if hg.is_in_boundsv(g) and Vector2(dx, dy).length() <= float(r):
					hg.set_point_weight_scale(g, hg.get_point_weight_scale(g) + w)
	for vz: Dictionary in surf_villages:
		keep.call((vz["cell"] as Vector2i) / 2, 9, 12.0)
	var clear := _home_far()
	var edge := float(mini(mini(village_cell.x, MAP_W - 1 - village_cell.x), mini(village_cell.y, MAP_H - 1 - village_cell.y))) * CELL
	var near := maxf(minf(wd.highway_home * minf(1.0, edge / 800.0), edge * 0.75), clear)   # так близко шоссе подходит к деревне, м. Карта маленькая — ближе
	var core: Array[Vector2i] = []   # отодвинуто далеко — внутрь этого круга шоссе не заходит, даже если в обход труднее
	if near >= 60.0:
		var cr := int((near + 8.0) / (CELL * 2.0))
		for dy in range(-cr, cr + 1):
			for dx in range(-cr, cr + 1):
				var cg := from + Vector2i(dx, dy)
				if Vector2(dx, dy).length() <= float(cr) and hg.is_in_boundsv(cg) and not hg.is_point_solid(cg):
					core.append(cg)
					hg.set_point_solid(cg, true)
	var pass_r := near / (CELL * 2.0)   # тут шоссе проходит ближе всего к деревне
	near += clampf((near - 70.0) * 0.1, 0.0, 15.0)   # сглаживание поворотов срезает дугу внутрь: берём с запасом
	keep.call(from, maxi(maxi(6, int((near - 12.0) / (CELL * 2.0))), int(clear / (CELL * 2.0)) + 2), 12.0 if near < 60.0 else 60.0)
	for cv: Dictionary in surf_caves:
		keep.call((cv["cell"] as Vector2i) / 2, 5, 12.0)
	# что видно из деревни — обходим (дальше view_far всё в дымке), вдоль края карты не едем
	var seen := _home_seen(minf(near + 160.0, wd.view_far) if wd.view_far > 0.0 else 120.0) if wd.highway_hidden else {}
	var beside := {}   # и рядом с видным — запас: сглаживание сдвигает дорогу на несколько метров
	for g: Vector2i in seen:
		for o: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			beside[g + o] = true
	var shore := _coast_band() if _coast_on() else 0.0
	var brim := maxf(40.0, (edge - shore) * 0.22)
	for gy in GH:
		Loading.tick()
		for gx in GW:
			var bg := Vector2i(gx, gy)
			if hg.is_point_solid(bg):
				continue
			var rim := float(mini(mini(gx, GW - 1 - gx), mini(gy, GH - 1 - gy))) * CELL * 2.0 - shore
			var add := 14.0 * clampf(1.0 - rim / brim, 0.0, 1.0) + (90.0 if seen.has(bg) else 12.0 if beside.has(bg) else 0.0)
			if add > 0.0:
				hg.set_point_weight_scale(bg, hg.get_point_weight_scale(bg) + add)
	var home := Vector2(from)
	var ring := maxf(_land_radius() * wd.highway_ring * 0.5, near / (CELL * 2.0))
	var goal := Vector2(tower_gate) / 2.0 if tower_gate.x >= 0 else home + Vector2.from_angle(_road_rng.randf() * TAU) * ring
	var turn := deg_to_rad(wd.highway_turn) * (1.0 if _road_rng.randf() < 0.5 else -1.0)
	var a1 := (goal - home).angle()
	var a0 := a1 - turn
	# край мира в стороне, откуда приходит шоссе. Есть океан — оно начинается у пляжа
	var lip := maxf(4.0, _coast_band() / (CELL * 2.0) + 3.0) if _coast_on() else 4.0
	var dir := Vector2.from_angle(a0 - signf(turn) * 0.9)
	var t := INF
	for ax in 2:
		if absf(dir[ax]) > 0.01:
			t = minf(t, ((float(GW - 1) - lip if dir[ax] > 0.0 else lip) - home[ax]) / dir[ax])
	var way: Array[Vector2] = [home + dir * t]
	way.append(_highway_pass(hg, home, a0 - signf(turn) * 0.3, pass_r))
	var steps := maxi(1, int(ceil(absf(turn) / 0.7)))
	var met := {_surf_biome_at(from * 2): true}
	for i in range(0, steps):
		var turned := float(i) / float(steps)
		way.append(_highway_land(hg, home, lerpf(a0 + signf(turn) * 0.5, a1, turned), near / (CELL * 2.0), lerpf(ring, goal.distance_to(home), turned), met))
	way.append(goal)
	if tower_gate.x < 0:   # башни нет: дальше до берега (океан выключен — до края мира)
		var de := Vector2.from_angle(a1 + signf(turn) * 0.25)
		var te := INF
		for ax in 2:
			if absf(de[ax]) > 0.01:
				te = minf(te, ((float(GW - 1) - lip if de[ax] > 0.0 else lip) - home[ax]) / de[ax])
		way.append(home + de * te)
	if _coast_on():
		for i in way.size():
			Loading.tick()
			way[i] = way[i].clamp(Vector2.ONE * lip, Vector2(GW - 1, GH - 1) - Vector2.ONE * lip)
	var line := _highway_trace(hg, way)
	if line.size() < 90 and not core.is_empty():   # в обход деревни не пройти (вода, скалы) — тогда мимо неё
		for cg: Vector2i in core:
			hg.set_point_solid(cg, false)
			hg.set_point_weight_scale(cg, hg.get_point_weight_scale(cg) + 60.0)
		line = _highway_trace(hg, way)
	line = _highway_noloop(line)
	if line.size() < 20:
		return out
	var pts := _road_add(line, wd.road_curves, false, kind)
	surf_highway = pts
	surf_highway_hw = surf_road_hw[surf_road_hw.size() - 1]
	for i in range(0, pts.size(), 12):
		Loading.tick()
		_hw_dots.append(pts[i])
	_road_soften(ag, pts)
	for i in range(30, pts.size() - 20, 40):
		Loading.tick()
		var g := Vector2i((pts[i] / (CELL * 2.0)).floor())
		if ag.is_in_boundsv(g) and not ag.is_point_solid(g):
			out.append(g)
	# высоты клеток — по насыпи
	var ri := surf_road.find(1)
	while ri >= 0:
		Loading.tick()
		var fc := _cc(Vector2i(ri % MAP_W, ri / MAP_W))
		floor_h[ri] = _surf_raw(fc.x, fc.z)
		ri = surf_road.find(1, ri + 1)
	print("Шоссе: ", int(float(pts.size()) * HM_RES), " м")
	return out

# путь через все точки по очереди; до какой не добраться — ту пропускаем
func _highway_trace(hg: AStarGrid2D, way: Array[Vector2]) -> PackedVector2Array:
	var line := PackedVector2Array()
	var last := Vector2i(-1, -1)
	for wi in way.size():
		Loading.tick()
		var g := _highway_free(hg, Vector2i(way[wi].round()), 14)
		if g.x < 0 or g == last:
			continue
		if last.x < 0:
			last = g
			continue
		var path := hg.get_id_path(last, g)
		if path.size() < 2:
			if line.is_empty():   # начало на отрезанном берегу — начинаем со следующей
				last = g
			continue
		if wi + 1 < way.size():   # точка в тупике: дальше ехать тем же путём назад — до неё не доезжаем
			var next := _highway_free(hg, Vector2i(way[wi + 1].round()), 14)
			var on := hg.get_id_path(g, next) if next.x >= 0 else []
			var turn := path.size() - 1
			for q: Vector2i in on:
				var k := path.size() - 1
				var near := -1
				while k > 0 and near < 0:
					if Vector2(path[k] - q).length() < 4.0:
						near = k
					k -= 1
				if near < 0:
					break
				turn = mini(turn, near)
			if path.size() - turn > 10:
				path = path.slice(0, turn + 1)
				g = path[turn]
				if path.size() < 2:
					continue
		for q: Vector2i in path:
			line.append((Vector2(q) + Vector2(0.5, 0.5)) * CELL * 2.0)
			hg.set_point_weight_scale(q, hg.get_point_weight_scale(q) + 25.0)   # назад по себе не идём
		last = g
	return line
 
# где шоссе подходит к деревне ближе всего: ровное и невидимое из деревни место у круга near, примерно с той стороны, откуда оно идёт
func _highway_pass(hg: AStarGrid2D, home: Vector2, ang: float, near: float) -> Vector2:
	var best := home + Vector2.from_angle(ang) * near * 1.1
	var bs := INF
	for i in range(-15, 16):
		for k in 6:
			var r := near * (1.05 + 0.05 * float(k))
			var p := home + Vector2.from_angle(ang + float(i) * 0.06) * r
			var g := Vector2i(p.round())
			if not hg.is_in_boundsv(g) or hg.is_point_solid(g) or not _reach(g * 2):
				continue
			var s := hg.get_point_weight_scale(g) + absf(float(i)) * 0.3 + float(k) * 2.0
			if s < bs:
				bs = s
				best = p
	return best

# точка дуги под этим углом: земля, где шоссе ещё не было, — не ближе near от деревни и около ring (всё в клетках поиска)
func _highway_land(hg: AStarGrid2D, home: Vector2, ang: float, near: float, ring: float, met: Dictionary) -> Vector2:
	var best := home + Vector2.from_angle(ang) * ring
	var bs := INF
	for da: float in [0.0, -0.15, 0.15]:
		for k in 13:
			var r := lerpf(near * 1.1, maxf(ring * 1.6, near * 1.3), float(k) / 12.0)
			var p := home + Vector2.from_angle(ang + da) * r
			var g := Vector2i(p.round())
			if not hg.is_in_boundsv(g) or hg.is_point_solid(g) or not _reach(g * 2):
				continue
			var s := absf(r - ring) / ring + hg.get_point_weight_scale(g) * 0.02 + (0.0 if not met.has(_surf_biome_at(g * 2)) else 0.7)
			if s < bs:
				bs = s
				best = p
	met[_surf_biome_at(Vector2i(best.round()) * 2)] = true
	return best

# что видно из родной деревни и с места, где появляется новый герой: клетки поиска (4 м) не дальше far метров.
# Из каждой точки смотрим лучами во все стороны и помним самый высокий гребень на пути: что ниже него — за холмом
func _home_seen(far: float) -> Dictionary:
	var eyes: Array[Vector2] = [Vector2.ZERO]
	for r: float in [30.0, float(_wdef().wild_start_dist) * CELL if _wdef().wild_start else 0.0]:
		if r > 0.0:
			for k in 8:
				eyes.append(Vector2.from_angle(float(k) * TAU / 8.0) * r)
	var home := (Vector2(village_cell) + Vector2(0.5, 0.5)) * CELL
	var out := {}
	var rays := int(far * TAU / 5.0)
	for part: Dictionary in _par(eyes.size(), func(y0: int, y1: int) -> Dictionary:   # каждый взгляд — своя задача
		var o := {}
		for e in range(y0, y1):
			var at := home + eyes[e]
			var ec := Vector2i((at / CELL).floor())
			if not _inb(ec.x, ec.y):
				continue
			var y := _fh(ec) + 3.5   # глаза камеры: она за спиной героя и выше него
			for i in rays:
				var dir := Vector2.from_angle(float(i) * TAU / float(rays))
				var top := -INF
				var d := 6.0
				while d < far:
					var q := at + dir * d
					var c := Vector2i((q / CELL).floor())
					if c.x < 0 or c.y < 0 or c.x >= MAP_W or c.y >= MAP_H:
						break
					var h := floor_h[c.y * MAP_W + c.x]
					if (h + 3.0 - y) / d > top:   # 3 м — насыпь и указатель на ней
						o[Vector2i((q / (CELL * 2.0)).floor())] = true
					top = maxf(top, (h - y) / d)
					d += 3.0
		return o, 1):
		out.merge(part)
	return out

func _highway_free(hg: AStarGrid2D, c: Vector2i, r: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bs := INF
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var g := c + Vector2i(dx, dy)
			if not hg.is_in_boundsv(g) or hg.is_point_solid(g):
				continue
			var cc := g * 2
			if not _reach(cc):
				continue
			var s := Vector2(dx, dy).length() + hg.get_point_weight_scale(g) * 1.5
			if s < bs:
				bs = s
				best = g
	return best

func _highway_clear(a: Vector2, b: Vector2) -> bool:
	for k in 9:
		var p := a.lerp(b, float(k) / 8.0)
		if _road_blocked(p, 4.0, a.lerp(b, 0.0 if k < 5 else 1.0)):
			return false
	return true

# зашли в тупик и вернулись той же дорогой — тупик срезаем
func _highway_noloop(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var i := 0
	while i < line.size():
		out.append(line[i])
		var j := mini(line.size() - 1, i + 110)
		var to := i + 1
		while j > i + 1:
			var gap := line[j].distance_to(line[i])
			if (gap < 13.0 and j - i > 6 or gap < 30.0 and j - i <= 45 and float(j - i) * CELL * 2.0 > gap * 1.9) and (gap < 6.0 or _highway_clear(line[i], line[j])):
				to = j
				break
			j -= 1
		i = to
	return out

func _highway_on(p: Vector2) -> bool:
	for q: Vector2 in _hw_dots:
		if q.distance_to(p) < 7.0:
			return true
	return false

func _road_high_at(x: float, z: float) -> bool:
	var q := clampi(int(z / HM_RES + 0.5), 0, surf_hn - 1) * surf_hn + clampi(int(x / HM_RES + 0.5), 0, surf_hn - 1)
	var defs := _road_defs()
	return surf_rkind[q] < defs.size() and defs[surf_rkind[q]].highway

# сколько клеток до шоссе (INF — шоссе нет)
func _highway_dist(c: Vector2i) -> float:
	if _hw_dots.is_empty():
		return INF
	var w := MAP_W / 4 + 1
	if _hw_map.is_empty():   # считаем один раз, по квадратам 8×8 м
		var gap := 0.1   # самое большое расстояние между соседними точками
		for i in range(1, _hw_dots.size()):
			gap = maxf(gap, _hw_dots[i].distance_to(_hw_dots[i - 1]))
		gap *= 1.01
		_hw_map = _join_f(_par(MAP_H / 4 + 1, func(y0: int, y1: int) -> PackedFloat32Array:
			var o := PackedFloat32Array()
			var n := _hw_dots.size()
			for i in range(y0 * w, y1 * w):
				var p := (Vector2(posmod(i, w), int(float(i) / float(w))) * 4.0 + Vector2(2, 2)) * CELL
				var d := INF
				var r := INF
				var k := 0
				while k < n:
					var d2 := _hw_dots[k].distance_squared_to(p)
					if d2 < d:
						d = d2
						r = sqrt(d)
					# до точки ещё далеко — ближайшие за ней тоже дальше найденного: перепрыгиваем
					k += maxi(1, int((sqrt(d2) - r) / gap))
				o.append(r / CELL)
			return o))
	return _hw_map[clampi(c.y / 4, 0, MAP_H / 4) * w + clampi(c.x / 4, 0, MAP_W / 4)]

# обочина шоссе свободна: ни деревьев, ни камней (зовётся после заправок — их площадки у самой дороги)
func _road_verge() -> void:
	for i in range(0, surf_highway.size(), 2):
		var c := Vector2i((surf_highway[i] / CELL).floor())
		var r := surf_highway_hw[i] + 3.0
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var q := c + Vector2i(dx, dy)
				if _inb(q.x, q.y) and not surf_props.has(q) and ((Vector2(q) + Vector2(0.5, 0.5)) * CELL).distance_to(surf_highway[i]) < r:
					surf_props[q] = "path"

# указатели на съездах: столб и доска, повёрнутая к деревне
func _road_signs() -> void:
	_foot_bridges()
	if not _wdef().highway_signs:
		return
	_highway_end()
	for e: Dictionary in _road_exits:
		var d: Vector2 = (e["dir"] as Vector2).normalized()
		var at: Vector2 = Vector2.INF
		for s: float in [6.5, 8.0, 10.0]:   # у съезда, сбоку от грунтовки и от шоссе
			for k: float in [4.0, -4.0]:
				var q: Vector2 = (e["at"] as Vector2) + d * s + d.orthogonal() * k
				if at == Vector2.INF and not _road_at(q.x, q.y) and String(surf_props.get(_cell_of(Vector3(q.x, 0, q.y)), "path")) == "path":
					at = q
		if at == Vector2.INF:
			continue
		var root := Node3D.new()
		root.position = Vector3(at.x, _surf_raw(at.x, at.y), at.y)
		root.rotation.y = atan2(-d.y, d.x)   # +X доски — к деревне
		world_root.add_child(root)
		var wood := Color(0.42, 0.31, 0.21)
		_mesh_box(root, Vector3(-0.75, 1.1, 0), Vector3(0.18, 3.2, 0.18), wood)
		_mesh_box(root, Vector3(0.55, 2.0, 0), Vector3(2.4, 0.6, 0.1), wood.lightened(0.15))
		_mesh_box(root, Vector3(1.88, 2.0, 0), Vector3(0.3, 0.32, 0.09), wood.lightened(0.15))
		for f: float in [1.0, -1.0]:
			var lab := Label3D.new()
			lab.text = String(e["name"])
			lab.font_size = 48
			lab.pixel_size = minf(0.0075, 2.2 / ThemeDB.fallback_font.get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x)   # длинное название — мельче, но на доске
			lab.modulate = Color(0.95, 0.9, 0.78)
			lab.outline_size = 0
			lab.position = Vector3(0.6, 2.0, 0.056 * f)
			lab.rotation.y = 0.0 if f > 0.0 else PI
			lab.visibility_range_end = 60.0
			WorldText.on_top(lab)
			root.add_child(lab)
		surf_props[_cell_of(root.position)] = "sign"

# конечная старого шоссе: щит, скамейка лицом к морю
func _highway_end() -> void:
	var n := surf_highway.size()
	if n < 60 or tower_gate.x >= 0 or _wdef().highway_end_text == "":
		return
	var f := (surf_highway[n - 1] - surf_highway[n - 12]).normalized()
	var x := Vector2(-f.y, f.x)
	var stand := func(q: Vector2) -> Node3D:
		var root := Node3D.new()
		root.position = Vector3(q.x, _surf_raw(q.x, q.y), q.y)
		root.rotation.y = atan2(-f.x, -f.y)   # +Z — к тому, кто приехал
		world_root.add_child(root)
		surf_props[_cell_of(root.position)] = "sign"
		return root
	var s: Node3D = stand.call(surf_highway[n - 1] + f * 9.5)
	var steel := Color(0.5, 0.5, 0.48)
	for e: float in [-1.5, 1.5]:
		_mesh_box(s, Vector3(e, 1.0, 0), Vector3(0.12, 3.6, 0.12), steel)
	_mesh_box(s, Vector3(0, 2.3, 0.08), Vector3(4.0, 1.5, 0.08), Color(0.9, 0.88, 0.8))
	_mesh_box(s, Vector3(0, 2.3, 0.1), Vector3(3.84, 1.34, 0.08), Color(0.16, 0.36, 0.42))
	var lab := Label3D.new()
	lab.text = _wdef().highway_end_text
	lab.font_size = 64
	lab.outline_size = 0
	var most := 1
	for l: String in lab.text.split("\n"):
		most = maxi(most, l.length())
	lab.pixel_size = minf(0.0075, 3.5 / (float(most) * 36.0))
	lab.modulate = Color(0.95, 0.93, 0.85)
	lab.position = Vector3(0, 2.3, 0.15)
	WorldText.on_top(lab)
	s.add_child(lab)
	var b: Node3D = stand.call(surf_highway[n - 1] + f * 9.0 + x * 5.0)
	var wood := Color(0.42, 0.31, 0.21)
	_mesh_box(b, Vector3(0, 0.48, 0), Vector3(1.9, 0.08, 0.5), wood.lightened(0.1))
	_mesh_box(b, Vector3(0, 0.85, 0.24), Vector3(1.9, 0.45, 0.07), wood.lightened(0.1))
	for e: float in [-0.75, 0.75]:
		_mesh_box(b, Vector3(e, 0.1, 0), Vector3(0.1, 0.8, 0.45), wood)

# Мостки на тропах: где тропа ныряет в ложбину, поверху лежат доски. Можно по ним, можно низом
var _foot_decks: Array[PackedVector2Array] = []   # [начало, конец] каждых мостков: под ними и на них ничего не растёт
func _foot_bridges() -> void:
	_foot_decks.clear()
	var wd := _wdef()
	if not wd.foot_bridges or wd.tale_home <= 0.0:
		return
	var home := (Vector2(village_cell) + Vector2(0.5, 0.5)) * CELL
	var far := _tale_far()
	var made: Array[Vector2] = []
	for pts: PackedVector2Array in surf_road_pts:
		if pts == surf_highway:
			continue
		var h := PackedFloat32Array()
		for q: Vector2 in pts:
			h.append(_surf_raw(q.x, q.y))
		var i := 8
		while i < pts.size() - 24:
			if pts[i].distance_to(home) > far or made.any(func(m: Vector2) -> bool: return m.distance_to(pts[i]) < 45.0):
				i += 4
				continue
			var best := -1
			var bs := 1.1   # ложбина мельче — доски ни к чему
			for l in range(16, 45, 4):
				var j := i + l
				if j >= pts.size() - 4 or absf(h[j] - h[i]) > float(l) * HM_RES * 0.22:
					continue
				var a := pts[i]
				var b := pts[j]
				var deep := 0.0
				var ok := true
				for k in range(1, l):
					var q := a.lerp(b, float(k) / float(l))
					var y := lerpf(h[i], h[j], float(k) / float(l))
					var g := _surf_raw(q.x, q.y)
					if g > y - 0.02 and k > 2 and k < l - 2 or String(surf_props.get(Vector2i((q / CELL).floor()), "path")) != "path":
						ok = false
						break
					deep = maxf(deep, y - g)
				if ok and deep - float(l) * 0.012 > bs:
					bs = deep - float(l) * 0.012
					best = j
			if best < 0:
				i += 4
				continue
			_foot_bridge(Vector3(pts[i].x, h[i], pts[i].y), Vector3(pts[best].x, h[best], pts[best].y))
			made.append(pts[i])
			i = best + 20
	if not made.is_empty():
		print("Мостки на тропах: ", made.size())

func _foot_bridge(a: Vector3, b: Vector3) -> void:
	_foot_decks.append(PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z)]))
	var root := Node3D.new()
	var f := (b - a).normalized()
	var x := f.cross(Vector3.UP).normalized()
	root.transform = Transform3D(Basis(x, x.cross(f).normalized(), -f), a)
	root.set_meta("bridge", true)
	world_root.add_child(root)
	var len := a.distance_to(b)
	var wood := Color(0.45, 0.34, 0.23)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(a.snapped(Vector3.ONE))
	for e: float in [-0.55, 0.55]:   # два бревна
		_mesh_box(root, Vector3(e, -0.12, -len * 0.5), Vector3(0.2, 0.2, len + 0.8), wood.darkened(0.2))
	var n := int(len / 0.36)
	for i in n:
		if rng.randf() < 0.06 and i > 1 and i < n - 2:
			continue   # доски не хватает: перешагнуть можно
		var m := _mesh_box(root, Vector3(rng.randf_range(-0.05, 0.05), 0.02, -(float(i) + 0.5) * len / float(n)), Vector3(1.6, 0.06, 0.3), wood.lightened(rng.randf_range(-0.05, 0.12)))
		m.rotation.y = rng.randf_range(-0.05, 0.05)
	for z: float in [0.3, len * 0.5, len - 0.3]:   # опоры и перила с одной стороны
		var p := root.transform * Vector3(-0.72, 0, -z)
		var g := _surf_raw(p.x, p.z)
		_mesh_box(root, Vector3(-0.72, (g - p.y + 0.95) * 0.5 - 0.1, -z), Vector3(0.11, p.y - g + 1.15, 0.11), wood)
	_mesh_box(root, Vector3(-0.72, 0.92, -len * 0.5), Vector3(0.08, 0.08, len), wood)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.6, 0.2, len + 0.3)
	cs.shape = sh
	cs.position = Vector3(0, -0.05, -len * 0.5)
	body.add_child(cs)
	root.add_child(body)

# ───── ФОРМА ─────

func _road_open() -> void:
	_road_reload()
	_road_seed = hash("roads") + int(surf_loc.get("seed", 1))
	_road_rng.seed = _road_seed
	_road_own = {}
	_road_bad = {}
	_road_kind = -1
	_road_h0 = surf_hm
	surf_hm = surf_hm.duplicate()
	_road_w = PackedFloat32Array()
	_road_w.resize(surf_hm.size())
	var n := surf_hn * surf_hn
	surf_rmask.resize(n)
	surf_rkind = PackedByteArray()
	surf_rkind.resize(n)
	surf_rmid = PackedByteArray()
	surf_rmid.resize(n)
	surf_rmid.fill(128)
	surf_rdash = PackedByteArray()
	surf_rdash.resize(n)
	_road_md = PackedFloat32Array()
	_road_md.resize(n)
	_road_md.fill(INF)
	_road_hs = []
	_road_brim = PackedFloat32Array()
	surf_highway = PackedVector2Array()
	surf_highway_hw = PackedFloat32Array()
	_road_exits = []
	_hw_dots = PackedVector2Array()
	_hw_map = PackedFloat32Array()
	surf_rside = PackedByteArray()
	surf_rside.resize(n)
	_road_rn = null
	var wd := _wdef()
	if wd.road_relief > 0:
		var src: FastNoiseLite = wd.road_relief_noise
		if src == null:
			src = FastNoiseLite.new()
			src.frequency = 0.4
		_road_rn = src.duplicate() as FastNoiseLite

func _road_close() -> void:
	_road_banks()
	_road_h0 = PackedFloat32Array()
	_road_w = PackedFloat32Array()
	_road_md = PackedFloat32Array()
	_road_hs = []
	_road_brim = PackedFloat32Array()
	_road_own = {}
	_road_bad = {}

# ближайшая точка уже проложенных дорог
func _road_near(p: Vector2) -> Vector2:
	var g := Vector2i((p / (CELL * 2.0)).floor())
	var out := p
	var bd := INF
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			for q: Vector2 in _road_own.get(g + Vector2i(dx, dy), PackedVector2Array()):
				if q.distance_squared_to(p) < bd:
					bd = q.distance_squared_to(p)
					out = q
	return out

# ломаная → точки через 0.5 м
func _road_dots(line: PackedVector2Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in line.size() - 1:
		var n := maxi(1, int(round(line[i].distance_to(line[i + 1]) / HM_RES)))
		for k in n:
			pts.append(line[i].lerp(line[i + 1], float(k) / float(n)))
	pts.append(line[line.size() - 1])
	return pts

# скользящее среднее; у концов окно сужается, сами концы на месте
func _road_soft(pts: PackedVector2Array, win: int, passes := 2) -> PackedVector2Array:
	var n := pts.size()
	for it in passes:
		var sx := PackedFloat64Array()
		var sy := PackedFloat64Array()
		sx.resize(n + 1)
		sy.resize(n + 1)
		for i in n:
			Loading.tick()
			sx[i + 1] = sx[i] + pts[i].x
			sy[i + 1] = sy[i] + pts[i].y
		var out := pts.duplicate()
		for i in n:
			Loading.tick()
			var w := mini(win, mini(i, n - 1 - i))
			var k := 1.0 / float(2 * w + 1)
			out[i] = Vector2((sx[i + w + 1] - sx[i - w]) * k, (sy[i + w + 1] - sy[i - w]) * k)
		pts = out
	return pts

# сюда дорогу сдвигать нельзя: вода, обрыв, дом, камень, край карты
# near — для шоссе: до этой точки; склон, если он не выше 5 м, оно срежет или засыплет
func _road_blocked(p: Vector2, hw: float, near := Vector2.INF) -> bool:
	if near != Vector2.INF:
		if absf(_surf_raw(p.x, p.y) - _surf_raw(near.x, near.y)) > 5.0:
			return true
	elif _road_bad.has(Vector2i((p / (CELL * 2.0)).floor())):
		return true
	if not _road_brim.is_empty():   # и к обрыву её не подвигаем
		var g := Vector2i((p / (CELL * 2.0)).floor())
		if g.x < 0 or g.y < 0 or g.x >= MAP_W / 2 or g.y >= MAP_H / 2 or _road_brim[g.y * (MAP_W / 2) + g.x] > 0.4:
			return true
	for o: Vector2 in [Vector2.ZERO, Vector2(hw, 0), Vector2(-hw, 0), Vector2(0, hw), Vector2(0, -hw)]:
		var c := Vector2i(((p + o) / CELL).floor())
		if c.x < 4 or c.y < 4 or c.x > MAP_W - 5 or c.y > MAP_H - 5 or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1 or surf_props.has(c):
			return true
	for r: Rect2 in _surf_cut:
		if r.grow(hw + 1.0).has_point(p):
			return true
	return false

# следующий вид дороги: по share, не тот же, что сейчас
func _road_pick(mount: bool) -> int:
	var defs := _road_defs()
	var sum := 0.0
	var w := PackedFloat32Array()
	for i in defs.size():
		var ok := not defs[i].highway and (defs[i].on_mountains if mount else defs[i].on_plain)
		w.append(defs[i].share if ok and i != _road_kind else 0.0)
		sum += w[i]
	if sum <= 0.0:   # выбирать не из чего: остаётся прежний, а если его здесь не бывает — первый подходящий
		if _road_kind >= 0 and (mount and defs[_road_kind].on_mountains or not mount and defs[_road_kind].on_plain):
			return _road_kind
		for i in defs.size():
			if not defs[i].highway and (defs[i].on_mountains if mount else defs[i].on_plain):
				return i
		return 0
	var t := _road_rng.randf() * sum
	for i in defs.size():
		t -= w[i]
		if w[i] > 0.0 and t <= 0.0:
			return i
	return maxi(0, _road_kind)

# curves < 0 — линия уже готова (подъём в гору, дорога с холма): её не двигаем. Возвращает итоговые точки
# high — номер вида шоссе (−1 — обычная дорога)
func _road_add(line: PackedVector2Array, curves: float, mount: bool, high := -1, rise := false) -> PackedVector2Array:
	var wd := _wdef()
	var defs := _road_defs()
	var pts := _road_dots(line)
	pts = _road_soft(pts, 4)   # углы сетки
	var n := pts.size()
	# виды: где какой и насколько уже перешёл в следующий
	var ka := PackedByteArray()
	var kb := PackedByteArray()
	var kt := PackedFloat32Array()
	ka.resize(n)
	kb.resize(n)
	kt.resize(n)
	var kind := high if high >= 0 else _road_pick(mount)
	if high < 0:
		_road_kind = kind
	var every := wd.road_kind_len / HM_RES
	var next := every * _road_rng.randf_range(0.6, 1.4) if every > 0.0 and not mount and high < 0 else INF
	var i0 := 0
	while i0 < n:
		Loading.tick()
		var i1 := n
		var kn := kind
		if float(i0) + next < float(n) - 60.0:   # короткий хвост вида не меняет
			i1 = i0 + maxi(60, int(next))
			kn = _road_pick(mount)
			_road_kind = kn
		for i in range(i0, mini(i1, n)):
			ka[i] = kind
			kb[i] = kn
			kt[i] = clampf(1.0 - float(i1 - i) / 24.0, 0.0, 1.0)   # переход — 12 м
		kind = kn
		i0 = i1
		next = every * _road_rng.randf_range(0.6, 1.4)
	if high < 0 and not mount:
		_foot_kinds(pts, ka, kb, kt)
	var ns := FastNoiseLite.new()
	ns.seed = _road_rng.randi() & 0xffff
	ns.frequency = 1.0
	ns.fractal_type = FastNoiseLite.FRACTAL_NONE
	var hw := PackedFloat32Array()
	hw.resize(n)
	for i in n:
		Loading.tick()
		var s := float(i) * HM_RES
		var a := defs[ka[i]]
		var b := defs[kb[i]]
		hw[i] = 0.5 * lerpf(a.width, b.width, kt[i]) * (1.0 + lerpf(a.width_random, b.width_random, kt[i]) * clampf(ns.get_noise_2d(s / 28.0, 50.0) * 1.8, -1.0, 1.0))
		if mount:
			hw[i] = minf(hw[i], wd.mountain_road_width * 0.5)
		hw[i] = maxf(hw[i], 0.5)
	if high >= 0 and tower_gate.x < 0:   # конечная у берега: площадка, где разворачиваются
		for i in range(maxi(0, n - 36), n):
			hw[i] = lerpf(hw[i], maxf(hw[i], 8.0), smoothstep(0.0, 1.0, float(i - n + 36) / 14.0))
	if curves >= 0.0 and n > 8:
		pts = _road_bend(pts, hw, ka, kb, kt, curves, ns, int(wd.highway_smooth / HM_RES) if high >= 0 else wd.road_smooth * 10)
	for i in pts.size():
		Loading.tick()
		var g := Vector2i((pts[i] / (CELL * 2.0)).floor())
		if not _road_own.has(g):
			_road_own[g] = PackedVector2Array()
		var l: PackedVector2Array = _road_own[g]
		l.append(pts[i])
		_road_own[g] = l
	surf_road_pts.append(pts)
	surf_road_hw.append(hw)
	_road_paint(pts, hw, ka, kb, kt, high >= 0, rise)
	return pts

# ── сказочная земля: вокруг родной деревни — только тропы (RoadDef → foot). Транспорта в начале игры нет ──
func _foot_kinds(pts: PackedVector2Array, ka: PackedByteArray, kb: PackedByteArray, kt: PackedFloat32Array) -> void:
	var far := INF if _wdef().wild_land else _tale_far()   # в дикой земле тропы везде
	var defs := _road_defs()
	var trail := -1
	for i in defs.size():
		if defs[i].foot and not defs[i].highway:
			trail = i
	if far <= 0.0 or trail < 0:
		return
	var home := (Vector2(village_cell) + Vector2(0.5, 0.5)) * CELL
	for i in pts.size():
		var out := pts[i].distance_to(home) - far
		if out <= 0.0:
			ka[i] = trail
			kb[i] = trail
			kt[i] = 0.0
		elif out < 14.0:   # тропа раздаётся в дорогу
			kb[i] = ka[i]
			ka[i] = trail
			kt[i] = out / 14.0

func _road_bend(pts: PackedVector2Array, hw: PackedFloat32Array, ka: PackedByteArray, kb: PackedByteArray, kt: PackedFloat32Array, curves: float, ns: FastNoiseLite, win: int) -> PackedVector2Array:
	var wd := _wdef()
	var defs := _road_defs()
	var n := pts.size()
	var high := defs[ka[0]].highway
	var wave := wd.road_curve_len * (2.5 if high else 1.0)   # у шоссе изгибы длинные
	var mid := _road_soft(pts, win)
	var want := mid.duplicate()
	for i in n:
		Loading.tick()
		var dir := mid[mini(n - 1, i + 4)] - mid[maxi(0, i - 4)]
		if dir.length_squared() < 0.0001:
			continue
		var s := float(i) * HM_RES
		var amp := curves * lerpf(defs[ka[i]].curvy, defs[kb[i]].curvy, kt[i])
		# у концов сходит на нет: деревня и перекрёсток остаются на месте
		amp *= smoothstep(0.0, 1.0, minf(1.0, float(mini(i, n - 1 - i)) * HM_RES / maxf(8.0, wave * 0.4)))
		if not _road_brim.is_empty():   # на склоне не петляет
			var e := dir.normalized() * 5.0
			var gx := absf(_surf_raw(mid[i].x + e.x, mid[i].y + e.y) - _surf_raw(mid[i].x - e.x, mid[i].y - e.y))
			var gz := absf(_surf_raw(mid[i].x - e.y, mid[i].y + e.x) - _surf_raw(mid[i].x + e.y, mid[i].y - e.x))
			amp *= 1.0 - smoothstep(0.08, 0.25, maxf(gx, gz) * 0.1)
		var v := ns.get_noise_2d(s * 1.4 / wave, 0.0) * 1.5
		if not high:
			v += ns.get_noise_2d(s * 3.5 / wave, 20.0) * 0.35
		want[i] = mid[i] + dir.normalized().orthogonal() * amp * clampf(v, -1.2, 1.2)
	# где мешает вода, обрыв или дом — прижимаемся к найденному пути; переход плавный
	var k := PackedFloat32Array()
	k.resize(n)
	k.fill(1.0)
	var reach := 80 if high else 32
	for it in 8:
		var bad := PackedInt32Array()
		for i in range(0, n, 2):
			Loading.tick()
			if k[i] > 0.0 and _road_blocked(pts[i].lerp(want[i], k[i]), hw[i], pts[i] if high else Vector2.INF):
				bad.append(i)
		if bad.is_empty():
			break
		var cut := PackedFloat32Array()
		cut.resize(n)
		var pow_ := 1.0 if it >= 5 else 0.45
		for i in bad:
			Loading.tick()
			for j in range(maxi(0, i - reach), mini(n, i + reach + 1)):
				var f := smoothstep(0.0, 1.0, 1.0 - float(absi(j - i)) / float(reach)) * pow_
				if f > cut[j]:
					cut[j] = f
		for i in n:
			Loading.tick()
			k[i] *= 1.0 - cut[i]
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		Loading.tick()
		out[i] = pts[i].lerp(want[i], k[i])
	if high:
		out = _highway_ease(_road_soft(out, 26), hw)
		return _highway_ease(_road_soft(_road_calm(out, hw, true), 14), hw)
	return _road_calm(_road_soft(out, 5), hw, false)

# Крутые повороты шоссе (радиус меньше TURN_R) спрямляем: на скорости с них вылетает машина
const TURN_R := 16.0

func _highway_ease(pts: PackedVector2Array, hw: PackedFloat32Array) -> PackedVector2Array:
	var n := pts.size()
	for it in 14:
		var w := PackedFloat32Array()
		w.resize(n)
		var any := false
		for i in range(12, n - 12, 3):
			var a := pts[i] - pts[i - 12]
			var b := pts[i + 12] - pts[i]
			if absf(a.angle_to(b)) * TURN_R < (a.length() + b.length()) * 0.5:
				continue
			any = true
			for k in range(maxi(0, i - 70), mini(n, i + 71)):
				w[k] = maxf(w[k], smoothstep(0.0, 1.0, 1.0 - float(absi(k - i)) / 70.0))
		if not any:
			break
		var soft := _road_soft(pts, 30)
		var out := pts.duplicate()
		for i in n:
			if w[i] > 0.0:
				out[i] = pts[i].lerp(soft[i], w[i])
				if _road_house(out[i], hw[i]):
					return pts
		pts = out
	return pts

# дом, заправка, камень или край карты — туда шоссе не спрямить (воду и склон оно пройдёт насыпью)
func _road_house(p: Vector2, hw: float) -> bool:
	var c := Vector2i((p / CELL).floor())
	if c.x < 4 or c.y < 4 or c.x > MAP_W - 5 or c.y > MAP_H - 5 or surf_props.has(c):
		return true
	for r: Rect2 in _surf_cut:
		if r.grow(hw + 1.0).has_point(p):
			return true
	return false

# Среди изгибов — короткие прямые куски вдоль сторон света: у таких мест встают заправки (12f_fuel.gd).
# Берём то, что и так почти прямое, и чуть доворачиваем; рядом с перекрёстками и деревнями — нет
const CALM_HALF := 32     # половина прямого куска, точек по 0.5 м
const CALM_EASE := 40     # на скольких точках он переходит в изгиб
const CALM_EVERY := 150   # не чаще, точек

func _road_calm(pts: PackedVector2Array, hw: PackedFloat32Array, high: bool) -> PackedVector2Array:
	var n := pts.size()
	var all := CALM_HALF + (CALM_EASE * 2 if high else CALM_EASE)
	var spots := []
	for i in range(all, n - all, 6):
		var a := pts[i - CALM_HALF]
		var b := pts[i + CALM_HALF]
		var ax := 1 if absf(b.x - a.x) > absf(b.y - a.y) else 0   # какую координату выравниваем
		var lo := INF
		var hi := -INF
		var hl := INF
		var hh := -INF
		for k in range(-CALM_HALF, CALM_HALF + 1, 4):
			lo = minf(lo, pts[i + k][ax])
			hi = maxf(hi, pts[i + k][ax])
			# высоты и по обочинам: ровное место с обеих сторон лучше
			for o: float in [-11.0, 0.0, 11.0]:
				var q := pts[i + k]
				q[ax] += o
				var h := _surf_raw(q.x, q.y)
				hl = minf(hl, h)
				hh = maxf(hh, h)
		if hi - lo < (24.0 if high else 15.0):
			spots.append([hi - lo + (hh - hl) * 3.0, i, ax, (hi + lo) * 0.5])
	spots.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var used: Array[int] = []
	var homes: Array = [village_cell]
	for sp: Array in spots:
		var i: int = sp[1]
		if used.any(func(u: int) -> bool: return absi(u - i) < CALM_EVERY):
			continue
		# заправка должна поместиться хотя бы с одной стороны
		var m := pts[i]
		m[sp[2]] = sp[3]
		var off := Vector2.ZERO
		off[sp[2]] = hw[i] + 9.0
		if minf(_station_rough(m + off, sp[2] == 1, homes, 0.0), _station_rough(m - off, sp[2] == 1, homes, 0.0)) > (6.5 if high else 4.5):
			continue
		# переход в изгиб — подлиннее; мешает вода или обрыв — короче
		for e: int in ([CALM_EASE * 2, CALM_EASE, CALM_EASE / 2] if high else [CALM_EASE]):
			var out := pts.duplicate()
			var ok := true
			for k in range(-CALM_HALF - e, CALM_HALF + e + 1):
				var w := 1.0 - smoothstep(0.0, 1.0, float(absi(k) - CALM_HALF) / float(e))
				var q := pts[i + k]
				q[sp[2]] = lerpf(q[sp[2]], sp[3], w)
				out[i + k] = q
				if high and q.distance_to(pts[i + k]) > float(e) * 0.14 or k % 4 == 0 and q.distance_to(pts[i + k]) > 0.6 \
						and _road_blocked(q, hw[i + k], pts[i + k] if high else Vector2.INF) and not _road_blocked(pts[i + k], hw[i + k]):
					ok = false
					break
			if ok:
				pts = out
				used.append(i)
				break
	if high:
		_hw_calm = used
	return pts

# ───── НА КАРТУ ─────

# Высота дороги своя: вдоль пути сглажена (без ступеней травы), поперёк ровная, к краям плавно сходится с землёй
func _road_paint(pts: PackedVector2Array, hw: PackedFloat32Array, ka: PackedByteArray, kb: PackedByteArray, kt: PackedFloat32Array, high := false, rise := false) -> void:
	var wd := _wdef()
	var defs := _road_defs()
	var n := pts.size()
	var win := maxi(1, int((wd.highway_level_len if high else wd.road_level_len) / HM_RES * 0.5))
	var sum := PackedFloat64Array()
	sum.resize(n + 1)
	for i in n:
		Loading.tick()
		sum[i + 1] = sum[i] + _surf_raw(pts[i].x, pts[i].y)
	var hs := PackedFloat32Array()
	hs.resize(n)
	for i in n:
		Loading.tick()
		# к концам окно сжимается: конец дороги вровень с тем, к чему она подошла, — без ступеньки у подножия горы
		var i0 := maxi(0, i - win)
		var i1 := mini(n, i + win + 1)
		if not high:
			var w := mini(win, mini(i, n - 1 - i))
			i0 = i - w
			i1 = i + w + 1
		hs[i] = (sum[i1] - sum[i0]) / float(i1 - i0)
	if high:   # не круче highway_slope: посередине между «только срезать» и «только подсыпать»
		for i in n:
			Loading.tick()
			hs[i] = maxf(hs[i], wd.water_level + 1.2)   # у воды — насыпь
		var smax := tan(deg_to_rad(wd.highway_slope))
		var sm := PackedFloat32Array()
		sm.resize(n)
		sm.fill(smax)
		for c: int in _hw_calm:   # под заправку — без уклона
			for k in range(maxi(0, c - CALM_HALF - 8), mini(n, c + CALM_HALF + 9)):
				sm[k] = 0.0
		var lo := hs.duplicate()
		var hi := hs.duplicate()
		for i in range(1, n):
			Loading.tick()
			var dh := sm[i] * pts[i].distance_to(pts[i - 1])
			lo[i] = minf(lo[i], lo[i - 1] + dh)
			hi[i] = maxf(hi[i], hi[i - 1] - dh)
		for i in range(n - 2, -1, -1):
			Loading.tick()
			var dh := sm[i + 1] * pts[i].distance_to(pts[i + 1])
			lo[i] = minf(lo[i], lo[i + 1] + dh)
			hi[i] = maxf(hi[i], hi[i + 1] - dh)
		for i in n:
			Loading.tick()
			hs[i] = (lo[i] + hi[i]) * 0.5
		# переломы — плавные: горка, а не трамплин
		var run := PackedFloat64Array()
		run.resize(n + 1)
		for i in n:
			Loading.tick()
			run[i + 1] = run[i] + hs[i]
		for i in n:
			Loading.tick()
			var w := mini(10, mini(i, n - 1 - i))
			hs[i] = (run[i + w + 1] - run[i - w]) / float(2 * w + 1)
	elif wd.road_bank > 0.0:
		hs = _road_even(pts, hs)
	var bank := PackedFloat32Array()   # на сколько метров насыпь шире обычной обочины
	bank.resize(n)
	if rise and n > 8:   # к подножию горы и к плите хайвея — плавный въезд насыпью, а не стенка в последние метры
		var run := PackedFloat32Array()
		run.resize(n)
		for i in range(1, n):
			Loading.tick()
			run[i] = run[i - 1] + pts[i].distance_to(pts[i - 1])
		var end := hs[n - 1]
		var k := maxf(tan(deg_to_rad(12.0)), absf(end - hs[0]) / maxf(run[n - 1], 1.0) * 1.05)
		var was := hs.duplicate()
		for i in n:
			Loading.tick()
			var far := (run[n - 1] - run[i]) * k
			hs[i] = clampf(hs[i], end - far, end + far)
		var add := PackedFloat64Array()
		add.resize(n + 1)
		for i in n:
			Loading.tick()
			add[i + 1] = add[i] + hs[i]
		for i in n:
			Loading.tick()
			var w := mini(6, mini(i, n - 1 - i))
			hs[i] = (add[i + w + 1] - add[i - w]) / float(2 * w + 1)
			bank[i] = absf(hs[i] - was[i]) * 1.1
	_road_hs.append(hs)
	var edge0 := wd.highway_edge if high else wd.road_edge
	var flat := wd.road_flatten
	# сама укладка — во всех потоках, полосами карты: каждая полоса берёт точки дороги по порядку и пишет только свои строки.
	# Что нужно в цикле — заранее (см. _par в 07f_surface.gd)
	var len_ := _of(defs, "line_len")
	var wide_ := PackedByteArray()
	for d: RoadDef in defs:
		wide_.append(1 if d.highway else 0)
	var side_v := PackedVector2Array()
	var dash := PackedByteArray()
	var low := MAP_H
	var top := -1
	for i in n:
		side_v.append((pts[mini(n - 1, i + 2)] - pts[maxi(0, i - 2)]).normalized().orthogonal())
		dash.append(clampi(int(128.0 + 127.0 * cos(TAU * float(i) * HM_RES / len_[ka[i]])), 0, 255))
		var rs := hw[i] + maxf(ROAD_SIDE, edge0 + bank[i])
		low = mini(low, maxi(0, int((pts[i].y - rs) / CELL) - 1))
		top = maxi(top, mini(MAP_H - 1, int((pts[i].y + rs) / CELL) + 1))
	if top < low:
		return
	# у массива не должно быть второго хозяина: иначе первая запись из потока начала бы копировать его
	surf_rmask[0] = surf_rmask[0]
	surf_road[0] = surf_road[0]
	surf_rside[0] = surf_rside[0]
	_road_md[0] = _road_md[0]
	surf_rmid[0] = surf_rmid[0]
	surf_rdash[0] = surf_rdash[0]
	surf_rkind[0] = surf_rkind[0]
	_road_w[0] = _road_w[0]
	surf_hm[0] = surf_hm[0]
	var k := int(round(CELL / HM_RES))
	_par(top - low + 1, func(c0: int, c1: int) -> void:
		var row0 := (low + c0) * k
		var row1 := mini(surf_hn, (low + c1) * k) - 1
		for i in n:
			var edge := edge0 + bank[i]
			var r := hw[i]
			var p := pts[i]
			var rs := r + maxf(ROAD_SIDE, edge)
			var y0 := maxi(row0, int(ceil((p.y - rs) / HM_RES)))
			var y1 := mini(row1, int((p.y + rs) / HM_RES))
			if y0 > y1:
				continue
			var h := hs[i]
			var sv := side_v[i]
			var x0 := maxi(0, int(ceil((p.x - rs) / HM_RES)))
			var x1 := mini(surf_hn - 1, int((p.x + rs) / HM_RES))
			for jj in range(y0, y1 + 1):
				var dy := float(jj) * HM_RES - p.y
				for ii in range(x0, x1 + 1):
					var dx := float(ii) * HM_RES - p.x
					var d := sqrt(dx * dx + dy * dy)
					if d > rs:
						continue
					var q := jj * surf_hn + ii
					if d <= r and surf_rmask[q] == 0:
						surf_rmask[q] = 1
						surf_road[mini(int(float(jj) * HM_RES / CELL), MAP_H - 1) * MAP_W + mini(int(float(ii) * HM_RES / CELL), MAP_W - 1)] = 1
					var sd := clampi(int(128.0 + (r - d) * 32.0), 1, 255)
					var was := surf_rside[q]
					# на перекрёстке пиксель достаётся той дороге, к чьей середине ближе
					if d < _road_md[q] and (sd >= 128 or sd > was) and (high or was < 128 or wide_[surf_rkind[q]] == 0):
						_road_md[q] = d
						surf_rmid[q] = clampi(int(128.0 + 32.0 * (d if dx * sv.x + dy * sv.y >= 0.0 else -d)), 1, 255)
						surf_rdash[q] = dash[i]
						surf_rkind[q] = kb[i] if kt[i] > 0.0 and kt[i] > float(posmod(absi(hash(Vector2i(ii >> 1, jj >> 1))), 1000)) / 1000.0 else ka[i]
					if sd > was:
						surf_rside[q] = sd
					if flat and d <= r + edge:
						var w := 1.0 if d <= r else 1.0 - (d - r) / maxf(0.01, edge)
						w += maxf(0.0, 1.0 - d / maxf(r, 0.5)) * 0.5   # внутри — чья середина ближе
						if high and d <= r:
							w += 2.0   # съезды полотно шоссе не ломают
						if w > _road_w[q]:
							_road_w[q] = w
							surf_hm[q] = lerpf(_road_h0[q], h, minf(w, 1.0)))

# ───── ОТКОСЫ (world.tres → «Дороги» → «Высота» → road_bank) ─────
# Дорога лежит на земле, а не на выступе: от кромки земля сходит полого, чем больше перепад, тем шире склон.
# И держится подальше от обрывов: у самого края её вести дорого.

const BRIM_COST := 16.0    # во сколько обходится клетка у самого обрыва
const BRIM_FAR := 5        # за сколько клеток поиска (по 4 м) обрыв уже мешает
const BANK_MAX := 30.0     # шире откос не бывает, м
const ROAD_STEEP := 0.36   # просёлки и тропы: м вверх на метр пути (20°)
const BANK_STEP := 4       # откос считается по каждой такой точке дороги (по 0.5 м)

# просёлок и тропа не лезут на уступ в лоб: не круче ROAD_STEEP, лишнее срезано и подсыпано поровну. Концы остаются на своей высоте
func _road_even(pts: PackedVector2Array, hs: PackedFloat32Array) -> PackedFloat32Array:
	var n := pts.size()
	var run := PackedFloat32Array()
	run.resize(n)
	for i in range(1, n):
		run[i] = run[i - 1] + pts[i].distance_to(pts[i - 1])
	var k := maxf(ROAD_STEEP, absf(hs[n - 1] - hs[0]) / maxf(run[n - 1], 0.5) * 1.05)
	var lo := hs.duplicate()
	for i in n:
		var far := (run[n - 1] - run[i]) * k
		lo[i] = clampf(clampf(hs[i], hs[0] - run[i] * k, hs[0] + run[i] * k), hs[n - 1] - far, hs[n - 1] + far)
	var hi := lo.duplicate()
	for i in range(1, n):
		var d := (run[i] - run[i - 1]) * k
		lo[i] = minf(lo[i], lo[i - 1] + d)
		hi[i] = maxf(hi[i], hi[i - 1] - d)
	for i in range(n - 2, -1, -1):
		var d := (run[i + 1] - run[i]) * k
		lo[i] = minf(lo[i], lo[i + 1] + d)
		hi[i] = maxf(hi[i], hi[i + 1] - d)
	for i in n:
		Loading.tick()
		lo[i] = (lo[i] + hi[i]) * 0.5
	return lo

func _road_brim_make(GW: int, GH: int) -> void:
	if _wdef().road_bank <= 0.0:
		return
	var steep := _join_f(_par(GH, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		for gy in range(y0, y1):
			for gx in GW:
				var x := mini(gx * 2, MAP_W - 3)
				var y := mini(gy * 2, MAP_H - 3)
				var s := 0.0   # самый большой перепад между соседними клетками, м на 2 м
				for i: int in [y * MAP_W + x, y * MAP_W + x + 1, (y + 1) * MAP_W + x, (y + 1) * MAP_W + x + 1]:
					s = maxf(s, maxf(absf(floor_h[i + 1] - floor_h[i]), absf(floor_h[i + MAP_W] - floor_h[i])))
				var wet := pool_map[y * MAP_W + x] == 1 or pool_map[(y + 1) * MAP_W + x + 1] == 1   # лучше не по самой кромке воды
				o.append(maxf(smoothstep(0.9, 1.7, s), 0.6 if wet else 0.0))
		return o))
	# ближе к обрыву — дороже: спад по строкам, потом по столбцам
	var fall := func(src: PackedFloat32Array, step: int) -> PackedFloat32Array:
		return _join_f(_par(GH, func(y0: int, y1: int) -> PackedFloat32Array:
			var o := PackedFloat32Array()
			for gy in range(y0, y1):
				for gx in GW:
					var at := gx if step == 1 else gy
					var most := GW if step == 1 else GH
					var v := 0.0
					for k in range(maxi(-BRIM_FAR + 1, -at), mini(BRIM_FAR, most - at)):
						v = maxf(v, src[gy * GW + gx + k * step] - float(absi(k)) / float(BRIM_FAR))
					o.append(v)
			return o))
	_road_brim = fall.call(fall.call(steep, 1), GW)

func _road_banks() -> void:
	var slope := _wdef().road_bank
	if slope <= 0.0 or not _wdef().road_flatten or _road_h0.is_empty():
		return
	var best := {}   # точка карты высот → (вес, сумма высот, сумма весов)
	for ri in _road_hs.size():
		var pts: PackedVector2Array = surf_road_pts[ri]
		var hw: PackedFloat32Array = surf_road_hw[ri]
		var hs: PackedFloat32Array = _road_hs[ri]
		var n := pts.size()
		var m := (n + BANK_STEP - 1) / BANK_STEP
		var wide: Array = [_bank_wide(pts, hw, hs, -1.0, slope), _bank_wide(pts, hw, hs, 1.0, slope)]
		for a in m:
			Loading.tick()
			var i := a * BANK_STEP
			var p := pts[i]
			var side := (pts[mini(n - 1, i + 3)] - pts[maxi(0, i - 3)]).normalized().orthogonal()
			var wl: float = wide[0][a]
			var wr: float = wide[1][a]
			var r := hw[i]
			var rs := r + maxf(wl, wr)
			for jj in range(maxi(0, int(ceil((p.y - rs) / HM_RES))), mini(surf_hn - 1, int((p.y + rs) / HM_RES)) + 1):
				var dy := float(jj) * HM_RES - p.y
				for ii in range(maxi(0, int(ceil((p.x - rs) / HM_RES))), mini(surf_hn - 1, int((p.x + rs) / HM_RES)) + 1):
					var q := jj * surf_hn + ii
					if surf_rmask[q] == 1:
						continue
					var dx := float(ii) * HM_RES - p.x
					var d := maxf(0.0, sqrt(dx * dx + dy * dy) - r)
					# сбоку — ширина своей стороны, впереди и сзади — между ними
					var t := clampf((dx * side.x + dy * side.y) / maxf(d + r, 0.1) * 0.5 + 0.5, 0.0, 1.0)
					var w := lerpf(wl, wr, t)
					if d >= w:
						continue
					var k := 1.0 / pow(d + 0.4, 4.0)   # у кромки главнее ближайшая точка, дальше они сливаются
					var o: Vector3 = best.get(q, Vector3.ZERO)
					best[q] = Vector3(maxf(o.x, 1.0 - smoothstep(0.0, w, d)), o.y + hs[i] * k, o.z + k)
	var wet := _wdef().water_level + 0.15
	var cells := {}
	for q: int in best:
		var c := Vector2i(mini(int(float(q % surf_hn) * HM_RES / CELL), MAP_W - 1), mini(int(float(q / surf_hn) * HM_RES / CELL), MAP_H - 1))
		if not _bank_free(c):
			continue
		var o: Vector3 = best[q]
		var h := lerpf(_road_h0[q], o.y / o.z, o.x)
		if _road_h0[q] > wet:
			h = maxf(h, wet)   # новых луж откос не роет
		surf_hm[q] = h
		cells[c] = true
	for c: Vector2i in cells:   # высота клеток — по новой земле
		var fc := _cc(c)
		var i := _idx(c.x, c.y)
		floor_h[i] = _surf_raw(fc.x, fc.z)
		if pool_map[i] == 1 and floor_h[i] >= _wdef().water_level - 0.1:   # откос вышел из воды: здесь теперь берег
			pool_map[i] = 0
			liquid_lvl.erase(c)

# у домов, входов и прочих мест откос землю не трогает
func _bank_free(c: Vector2i) -> bool:
	if not _inb(c.x, c.y) or grid[_idx(c.x, c.y)] != FLOOR or String(surf_props.get(c, "path")) != "path":
		return false
	var p := (Vector2(c) + Vector2(0.5, 0.5)) * CELL
	for r: Rect2 in _surf_cut:
		if r.grow(1.5).has_point(p):
			return false
	return true

# ширина откоса с одной стороны: до места, где склон в 1 м на slope метров встречает землю
func _bank_wide(pts: PackedVector2Array, hw: PackedFloat32Array, hs: PackedFloat32Array, sg: float, slope: float) -> PackedFloat32Array:
	var n := pts.size()
	var edge := maxf(_wdef().road_edge, 1.0)
	var want := PackedFloat32Array()
	var most := PackedFloat32Array()   # дальше — дом или другое место
	for i in range(0, n, BANK_STEP):
		Loading.tick()
		var side := (pts[mini(n - 1, i + 3)] - pts[maxi(0, i - 3)]).normalized().orthogonal() * sg
		var w := edge
		var stop := BANK_MAX
		var o := 0.5
		while o <= BANK_MAX:
			var p := pts[i] + side * (hw[i] + o)
			if not _bank_free(Vector2i((p / CELL).floor())):
				stop = maxf(edge, o - 0.5)
				break
			var q := clampi(int(p.y / HM_RES + 0.5), 0, surf_hn - 1) * surf_hn + clampi(int(p.x / HM_RES + 0.5), 0, surf_hn - 1)
			if absf(_road_h0[q] - hs[i]) * slope > o:
				w = o + 1.0
			o += 1.0
		want.append(w)
		most.append(stop)
	# вдоль дороги ширина меняется плавно
	var m := want.size()
	var out := PackedFloat32Array()
	for a in m:
		var v := 0.0
		var lim := INF
		for k in range(maxi(0, a - 6), mini(m, a + 7)):
			v = maxf(v, want[k] - float(absi(k - a)) * 1.5)
			lim = minf(lim, most[k] + float(absi(k - a)) * 1.5)
		out.append(clampf(v, edge, maxf(edge, lim)))
	return out

# ───── ВИД ─────

# вид дороги в клетке карты (M)
func _road_cell_color(i: int) -> Color:
	var q := int((float(i / MAP_W) + 0.5) * CELL / HM_RES) * surf_hn + int((float(i % MAP_W) + 0.5) * CELL / HM_RES)
	var defs := _road_defs()
	return defs[mini(surf_rkind[q], defs.size() - 1)].road_color if q < surf_rkind.size() else defs[0].road_color

# кубики: цвет столбика дороги; прозрачный — здесь дорога заросла травой. Зовётся из потоков: только читает
func _road_tone(x: float, z: float) -> Color:
	var defs := _road_defs()
	var i := clampi(int(x / HM_RES + 0.5), 0, surf_hn - 1)
	var j := clampi(int(z / HM_RES + 0.5), 0, surf_hn - 1)
	var q := j * surf_hn + i
	var d := defs[mini(surf_rkind[q], defs.size() - 1)]
	var fx := clampf(x / HM_RES, 0.0, float(surf_hn - 1) - 0.001)
	var fz := clampf(z / HM_RES, 0.0, float(surf_hn - 1) - 0.001)
	var qi := int(fz) * surf_hn + int(fx)
	var tx := fx - floorf(fx)
	var tz := fz - floorf(fz)
	var m := lerpf(lerpf(surf_rmid[qi], surf_rmid[qi + 1], tx), lerpf(surf_rmid[qi + surf_hn], surf_rmid[qi + surf_hn + 1], tx), tz) / 32.0 - 4.0
	var inner := surf_rside[q] > 192
	if d.lines > 0.0:
		if inner and absf(m) < 0.16 and surf_rdash[q] > 128:
			return d.road_color.lerp(d.line_color, d.lines)
		if absf(surf_rside[q] - 140) < 7:
			return d.road_color.lerp(d.side_color, d.lines)
	m = absf(m)
	var half := d.rut_width * 0.5
	var in_rut := d.ruts > 0.0 and absf(m - d.rut_gap * 0.5) < maxf(half, 0.13)
	if not in_rut:
		var rnd := float(absi(hash(Vector2i(int(x * 2.0), int(z * 2.0)))) % 1000) / 1000.0
		if m < d.rut_gap * 0.5 - half and rnd < d.grass_middle or rnd < d.grass_patches * 0.6:
			return Color(0, 0, 0, 0)
	return d.road_color.darkened(d.ruts * 0.35 if in_rut else 0.0)
