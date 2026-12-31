extends "res://scripts/dungeon/12e2_captured.gd"
# ПУТЬ ВЫШЕК: захваченные места по порядку от деревни к краю, каждое труднее прежнего; подарки освобождённых людей; ответ
# захватчиков на каждую погашенную вышку; Сердце гула в самом конце. Настройки — config/tower_path.tres (TowerPathDef),
# холод, высота и подарки мест — config/captured/*.tres. Выключить всё это: tower_path.tres → enabled.
#
# Освобождённые хранятся в герое (poi_done): "gift:<файл места>:<какое по счёту>", у Сердца — "heart". По этим ключам место
# остаётся свободным, даже если настройки поменялись и на том же сиде оно встало на другую клетку.
# У места (captured_places[k]) появляется "rank": 0 — ближнее к деревне, дальше по порядку, у Сердца последний.

const PATH_FILE := "res://config/tower_path.tres"
const PATH_FAR := 120.0      # охрана места меняется, только когда герой не ближе этого: у него на глазах никто не возникает
const FINAL_R := 10          # площадка Сердца: столько клеток от середины

var final_cell := Vector2i(-1, -1)   # где стоит Сердце гула (−1 — в этом мире его нет). Известно до дорог: хайвей ведёт сюда

var _path_d: TowerPathDef = null
var _gift_sum := {}          # сумма подарков по полям TowerGiftDef
var _gift_n := -1            # сколько было отметок в poi_done, когда считали
var _path_t := 0.0

func _path() -> TowerPathDef:
	if _path_d == null:
		_path_d = load(PATH_FILE) as TowerPathDef if ResourceLoader.exists(PATH_FILE) else TowerPathDef.new()
	return _path_d

func _path_on() -> bool:
	return _path().enabled and _wdef().on_captured

func _heart_def() -> CapturedDef:
	for d: CapturedDef in _cap_defs():
		if d.heart:
			return d
	return null

func _heart_place() -> Dictionary:
	for p: Dictionary in captured_places:
		if (p["def"] as CapturedDef).heart:
			return p
	return {}

# сколько вышек погашено, Сердце не в счёт
func _cap_freed() -> int:
	if not _path_on():
		return super()
	var n := 0
	for k: Variant in poi_done:
		if String(k).begins_with("gift:"):
			n += 1
	return n

# освобождено мест одного вида: id — имя файла из config/captured без .tres
func _cap_freed_of(id: String) -> int:
	var h := _heart_def()
	if h != null and h.resource_path.get_file().get_basename() == id:
		return 1 if poi_done.has("heart") else 0
	if _path_on():
		var n := 0
		for k: Variant in poi_done:
			if String(k).begins_with("gift:%s:" % id):
				n += 1
		return n
	return captured_places.filter(func(p: Dictionary) -> bool: return bool(p["done"]) and _cap_id(p) == id).size()

# сколько погашенных вышек злят захватчиков: Сердце погасло — уже ни одна
func _anger() -> int:
	return 0 if _path().heart_calms and poi_done.has("heart") else _cap_freed()

# ───── ГДЕ СТОЯТ ─────

# метров от деревни до края земли
func _path_edge() -> float:
	return _land_radius() * CELL

# первое место, последнее и Сердце: метры от деревни
func _path_far() -> Vector3:
	var tp := _path()
	var edge := _path_edge()
	var first := minf(maxf(tp.first_far, _home_far(maxf(_wdef().captured_home, _tale_far()))), edge * 0.6)
	var heart := edge * maxf(tp.heart_share, tp.last_share)
	return Vector3(first, maxf(first, minf(edge * tp.last_share, heart - tp.spread)), heart)   # последняя вышка — всегда перед Сердцем

# насколько неровна земля в квадрате r клеток вокруг c, м; INF — там вода, скала, дорога или уже что-то стоит
func _path_rough(c: Vector2i, r: int) -> float:
	var lo := INF
	var hi := -INF
	for y in range(-r, r + 1, 2):
		for x in range(-r, r + 1, 2):
			var q := c + Vector2i(x, y)
			var i := _idx(q.x, q.y)
			if not _walk(q) or pool_map[i] == 1 or surf_props.has(q) or (surf_road.size() > i and surf_road[i] == 1):
				return INF
			var h := _fh(q)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return hi - lo if lo >= _wdef().water_level + 0.8 else INF

func _path_inside(c: Vector2i, lim: int) -> bool:
	return c.x >= lim and c.y >= lim and c.x < MAP_W - lim and c.y < MAP_H - lim

# место под Сердце. Зовётся до пещер и дорог: дальше всех вышек, на ровном, сухо, пешком дойти можно
func _surf_final() -> void:
	final_cell = Vector2i(-1, -1)
	if not _path_on() or _heart_def() == null or try_biome != null:
		return
	var rng := RandomNumberGenerator.new()   # свой: остальной мир не сдвигается
	rng.seed = hash("heart") + int(surf_loc.get("seed", 1))
	var far := _path_far()
	var busy := _busy_cells()
	var lim := FINAL_R + 30
	# чем дальше ищем, тем меньше просим: на любом сиде место найдётся
	for step: Array in [[0.0, 0.06, 6.0], [-0.06, 0.12, 9.0], [-0.12, 0.25, 14.0], [-0.2, 0.4, 25.0]]:
		var best := Vector2i(-1, -1)
		var bd := INF
		var found := 0
		for t in 1500:
			var r := far.z + _path_edge() * lerpf(step[0], step[1], rng.randf())
			var c := village_cell + Vector2i((Vector2.from_angle(rng.randf() * TAU) * r / CELL).round())
			if not _path_inside(c, lim) or not _reach(c) or not _surf_far(c, busy, 50.0) or (coast_s.size() == MAP_W * MAP_H and coast_s[_idx(c.x, c.y)] < 60.0):
				continue
			var rough := _path_rough(c, FINAL_R)
			if rough > float(step[2]):
				continue
			found += 1
			if rough < bd:
				bd = rough
				best = c
			if found >= 16:
				break
		if best.x >= 0:
			final_cell = best
			break
	if final_cell.x < 0:
		push_warning("Сердце гула: в этом мире для него не нашлось земли")
		return
	for y in range(-FINAL_R, FINAL_R + 1):   # дороги и пещеры сюда не заходят
		for x in range(-FINAL_R, FINAL_R + 1):
			surf_props[final_cell + Vector2i(x, y)] = "captured"

# порядок по кругу: по одному месту каждого вида, потом ещё по одному
func _cap_by_path(rng: RandomNumberGenerator) -> bool:
	if not _path_on():
		return false
	var order: Array = []
	var defs := _cap_defs().filter(func(d: CapturedDef) -> bool: return not d.heart)
	var k := 0
	while true:
		var any := false
		for d: CapturedDef in defs:
			if k < int(round(float(d.count) * _big_k())):
				order.append([d, k])
				any = true
		if not any:
			break
		k += 1
	var far := _path_far()
	var prev := 0.0
	var spots: Array = []
	var got: Array = []
	for i in order.size():
		var d: CapturedDef = order[i][0]
		var want := lerpf(far.x, far.y, float(i) / maxf(1.0, float(order.size() - 1)))
		var c := _path_spot(d, want, prev, spots, rng)
		if c.x < 0:
			push_warning("Путь вышек: для места «%s» не нашлось земли" % d.title)
			continue
		prev = Vector2(c - village_cell).length() * CELL
		spots.append(c)
		got.append(order[i])
	# на тесной карте место могло найтись только ближе прежнего: порядок всё равно идёт от деревни к краю
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - village_cell).length_squared() < (b - village_cell).length_squared())
	for i in spots.size():
		_cap_make(got[i][0], spots[i], int(got[i][1]))
	_trial_keep.clear()   # деревьев ещё нет: преграды на пути потом посчитаются заново
	var h := _heart_def()
	if h != null and final_cell.x >= 0:
		_cap_make(h, final_cell, 0)
	return true

# клетка для места: примерно в want метрах от деревни и не ближе прежнего (prev)
func _path_spot(d: CapturedDef, want: float, prev: float, spots: Array, rng: RandomNumberGenerator) -> Vector2i:
	var tp := _path()
	var busy: Array = _busy_cells()
	for cv: Dictionary in surf_caves:
		busy.append(cv["cell"])
	var others := spots.duplicate()
	if final_cell.x >= 0:
		others.append(final_cell)
	var top := INF if final_cell.x < 0 else Vector2(final_cell - village_cell).length() * CELL - 10.0
	var apart := clampf(_path_edge() * 0.32, 70.0, 220.0) / CELL
	var lim := CAP_R + 6
	for step: Array in [[1.0, 1.0, 9.0], [2.0, 0.75, 9.0], [4.0, 0.55, 12.0], [8.0, 0.4, 18.0], [16.0, 0.3, 30.0]]:   # [разброс, просторность, неровность]
		var best := Vector2i(-1, -1)
		var bd := INF
		var found := 0
		for t in 1200:
			var r := want + tp.spread * float(step[0]) * rng.randf_range(-1.0, 1.0)
			if r > top or r < prev * (1.0 if float(step[0]) < 8.0 else 0.85 if float(step[0]) < 16.0 else 0.0) or r < _path_far().x * 0.8:
				continue
			var c := village_cell + Vector2i((Vector2.from_angle(rng.randf() * TAU) * r / CELL).round())
			if not _path_inside(c, lim) or not _reach(c) or not _surf_far(c, busy, 24.0 if float(step[0]) < 16.0 else CAP_R + 6.0) or not _surf_far(c, others, maxf(float(CAP_R) * 2.0 + 8.0, apart * float(step[1]))):
				continue
			if wild_cell.x >= 0 and Vector2(c - wild_cell).length() * CELL < _path_far().x * (0.6 if float(step[0]) < 8.0 else 0.35):   # и не рядом с тем, где герой появляется
				continue
			var rough := _path_rough(c, CAP_R + 2)
			if rough > float(step[2]):
				continue
			var off := _highway_dist(c)
			var sc := rough + absf(r - want) / tp.spread
			if off < INF and _wdef().captured_by_highway:   # вышку видно с дороги — или, наоборот, до неё надо идти
				sc += (1.0 - d.away) * clampf((off - 32.0) * 0.4, 0.0, 6.0) - d.away * clampf(off * 0.06, 0.0, 9.0)
			# дорогу до места считать долго: если и с лучшей из возможных оно не лучше найденного — не считаем
			if sc - 4.5 - maxf(0.0, d.high) * 12.0 >= bd:
				found += 1
				if found >= 40:
					break
				continue
			if spots.is_empty() and _path_in_view(c, d.tower_height):   # первую вышку прячем за холмом, если он есть
				sc += 6.0
			sc -= minf(3.0, float(int(_way_trial(village_cell, c)["n"]))) * (1.5 if spots.is_empty() else 0.4)   # по дороге есть что одолеть
			sc -= d.high * clampf((_fh(c) - _wdef().water_level) * 0.35, 0.0, 12.0)
			found += 1
			if sc < bd:
				bd = sc
				best = c
			if found >= 40:
				break
		if best.x >= 0:
			return best
	# тесная карта и наугад не нашлось: перебираем её всю и берём клетку, что просторнее других
	var room := Vector2i(-1, -1)
	var rd := float(CAP_R) * 2.0 + 6.0
	var hop := maxi(2, MAP_W / 160)
	for y in range(lim, MAP_H - lim, hop):
		for x in range(lim, MAP_W - lim, hop):
			var c := Vector2i(x, y)
			var r := Vector2(c - village_cell).length() * CELL
			if r > top or r < _path_far().x * 0.7 or not _reach(c) or not _surf_far(c, busy, CAP_R + 6.0) or (wild_cell.x >= 0 and Vector2(c - wild_cell).length() < 24.0):
				continue
			var near := INF
			for o: Vector2i in others:
				near = minf(near, Vector2(c - o).length())
			if near > rd and _path_rough(c, CAP_R + 2) < INF:
				rd = near
				room = c
	return room

# видно ли верхушку вышки в клетке c с деревенской площади
func _path_in_view(c: Vector2i, top: float) -> bool:
	var a := _cc(village_cell)
	var b := _cc(c)
	a.y = _fh(village_cell) + 2.0
	b.y = _fh(c) + top
	for i in range(1, 40):
		var q := a.lerp(b, float(i) / 40.0)
		if _fh(_cell_of(q)) > q.y:
			return false
	return true

# ── у деревни чужого на горизонте нет ──

func _cap_make(d: CapturedDef, c: Vector2i, k := 0) -> void:
	var was := world_root.get_child_count()
	super(d, c, k)
	if not _path_on():
		return
	var nodes: Array = []
	for n: Node in world_root.get_children().slice(was):
		if n is Node3D and not n is CollisionObject3D:
			nodes.append(n)
	var p: Dictionary = captured_places[-1]
	p["look"] = nodes
	p["hid"] = false

# ближе к дому этого расстояния вышек не видно, м
func _path_calm() -> float:
	return _path_far().x * 0.45 if _path().home_clean else 0.0

func _path_look(p: Dictionary, hid: bool) -> void:
	p["hid"] = hid
	for n: Variant in p["look"]:
		if is_instance_valid(n):
			(n as Node3D).visible = not hid
	if not hid:   # что погасло — остаётся погасшим
		_cap_tower_state(p)
		for b: Dictionary in p["boxes"]:
			_cap_box_show(p, b)

func _cap_made(p: Dictionary) -> void:
	if not _path_on():
		return
	var d: CapturedDef = p["def"]
	p["rank"] = captured_places.size()
	p["gift"] = "heart" if d.heart else "gift:%s:%d" % [_cap_id(p), int(p["k"])]
	# место переехало (поменялись настройки) — свободным оно остаётся
	if poi_done.has(p["gift"]):
		p["done"] = true
		if not poi_done.has(p["key"]):
			poi_done.append(p["key"])
	elif bool(p["done"]):   # освобождено до того, как появился путь вышек
		poi_done.append(p["gift"])
	p["lvl"] = _path_level(p)

# ───── НАСКОЛЬКО ТРУДНО ─────

func _path_level(p: Dictionary) -> int:
	var tp := _path()
	var d: CapturedDef = p["def"]
	var lv := d.level if d.level > 0 else tp.first_level + tp.level_step * int(p["rank"])
	if d.heart:
		var live := 0
		for q: Dictionary in captured_places:
			if not (q["def"] as CapturedDef).heart and not bool(q["done"]):
				live += 1
		return lv + tp.heart_per_tower * live
	return lv + tp.anger_level * _anger()

# звери на серой земле у работающей вышки не сильнее её охраны (+ wild_over): иначе к первой вышке пускали бы только через тех, кто втрое старше
func _wild_cap(at: Vector3) -> int:
	var tp := _path()
	var top := super(at)
	if not _path_on() or tp.wild_over < 0:
		return top
	for p: Dictionary in captured_places:
		var o: Vector3 = p["o"]
		if not bool(p["done"]) and Vector2(at.x - o.x, at.z - o.z).length() < (p["def"] as CapturedDef).blight_radius:
			top = mini(top, int(p["lvl"]) + tp.wild_over)
	return top

# у работающей вышки дикие стаи не просыпаются (wild_clear)
func _wild_off(at: Vector3) -> bool:
	var tp := _path()
	if not _path_on() or tp.wild_clear <= 0.0:
		return false
	for p: Dictionary in captured_places:
		var o: Vector3 = p["o"]
		# только что погасла (hush): звери вернутся, когда герой уйдёт, а не ему под ноги
		if (not bool(p["done"]) or bool(p.get("hush", false))) and Vector2(at.x - o.x, at.z - o.z).length() < tp.wild_clear:
			return true
	return false

# на сколько уровней охрана старше героя
func _cap_gap(p: Dictionary) -> int:
	return int(p["lvl"]) - _might()

func _cap_strong(p: Dictionary) -> bool:
	return _path_on() and not bool(p["done"]) and _cap_gap(p) > _path().ask_ahead

func _cap_sharp(p: Dictionary) -> float:
	if not _path_on():
		return 1.0
	var tp := _path()
	return (1.0 + tp.gap_sight * float(maxi(0, _cap_gap(p) - 1)) + tp.sight_step * float(int(p.get("rank", 0)))) * maxf(0.1, 1.0 - _tower_gift("quiet"))

func _cap_shut(p: Dictionary) -> String:
	return _path().text_siren if _path_on() and _path().siren_lock and bool(p["alarm"]) and not _cap_crew(p).is_empty() else ""

func _cap_guard_n(p: Dictionary) -> int:
	var n := super(p)
	var tp := _path()
	if _path_on() and tp.anger_guard_every > 0 and n > 0:
		n += mini(_anger() / tp.anger_guard_every, 2)
	return n

func _cap_near_text(p: Dictionary) -> String:
	if _cap_strong(p):
		return _path().text_strong
	if _path_on() and (p["def"] as CapturedDef).cold > 0.0 and _wdef().needs_enabled and _warm_worn() < 0.5:
		return _path().text_cold
	return super(p)

# пометка на карте рядом с названием
func _cap_map_note(p: Dictionary) -> String:
	return ", " + _path().map_strong if _cap_strong(p) and _path().map_strong != "" else ""

# ───── ДОЗОР ВОКРУГ ВЫШКИ ─────

func _patrol_n(p: Dictionary) -> int:
	var tp := _path()
	if not _path_on() or not tp.patrols or bool(p["done"]):
		return 0
	var a := _anger()
	return (1 if a >= tp.patrol_from else 0) + (1 if tp.patrol_second > 0 and a >= maxi(tp.patrol_second, tp.patrol_from) else 0)

func _cap_outer(p: Dictionary) -> void:
	var d: CapturedDef = p["def"]
	if _patrol_n(p) == 0 or not Game.enemy_defs.has(d.watcher_enemy):
		return
	var ring := _patrol_ring(p)
	if ring.size() < 4:
		return
	for n in _patrol_n(p):
		var path: Array[Vector3] = []
		for i in ring.size():   # второй идёт навстречу и начинает с другой стороны
			path.append(ring[i] if n == 0 else ring[posmod(ring.size() / 2 - i, ring.size())])
		var e := _cap_watcher_on(p, d.watcher_enemy, path, true, n + 4)
		if e.is_empty():
			continue
		var w: Dictionary = e["watch"]
		w["outer"] = true
		w["back"] = true
		if not Game.enemy_defs.has(d.guard_enemy):
			continue
		for i in _path().patrol_dogs:
			var g := _cap_enemy(p, d.guard_enemy, _cap_ground(path[0] + Vector3(1.6 + float(i), 0, 1.6)))
			if not g.is_empty():
				g["escort"] = e
				(p["guards"] as Array).append(g)

# точки обхода по серой земле: только там, где можно пройти
func _patrol_ring(p: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var c: Vector2i = p["cell"]
	var r := maxf((p["def"] as CapturedDef).blight_radius * _path().patrol_ring / CELL, float(CAP_R) + 4.0)
	var n := maxi(8, int(TAU * r / 11.0))
	for i in n:
		var at := c + Vector2i((Vector2.from_angle(TAU * float(i) / float(n)) * r).round())
		var best := Vector2i(-1, -1)
		var bd := INF
		for y in range(-3, 4):
			for x in range(-3, 4):
				var q := at + Vector2i(x, y)
				var far := float(x * x + y * y)
				if far < bd and _path_inside(q, 3) and _reach(q) and _walk(q) and pool_map[_idx(q.x, q.y)] == 0 and not surf_props.has(q) \
						and maxi(absi(q.x - c.x), absi(q.y - c.y)) > CAP_R + 2:
					bd = far
					best = q
		if best.x >= 0:
			out.append(_cap_ground(_cc(best)))
	return out

func _watch_tick(e: Dictionary, pos: Vector3, delta: float) -> Vector3:
	var w: Dictionary = e["watch"]
	if w.has("outer") and (w["goal"] as Vector3) == Vector3.INF:
		if bool(w.get("stuck", false)):   # не пройти — к следующей точке
			w.erase("stuck")
			w["field"] = PackedInt32Array()
			w["i"] = (int(w["i"]) + 1) % (w["path"] as Array).size()
		w["back"] = true   # между точками — в обход камней и деревьев
	return super(e, pos, delta)

# что стоит в охране сейчас; поменялось — охрана места меняется, как только герой далеко
func _crew_sig(p: Dictionary) -> Array:
	return [_path_level(p), _cap_guard_n(p), _patrol_n(p)]

func _cap_crew_put(p: Dictionary) -> void:
	if _path_on():
		p["lvl"] = _path_level(p)
		p["sig"] = _crew_sig(p)
	super(p)

func _cap_crew_drop(p: Dictionary) -> void:
	for e: Dictionary in _cap_crew(p):
		for i in enemies.size():
			if is_same(enemies[i], e):
				enemies.remove_at(i)
				break
		if is_same(focus_enemy, e):
			focus_enemy = {}
		if is_same(lock_e, e):
			lock_e = {}
		(e["node"] as Node3D).queue_free()
	p["watch"] = []
	p["guards"] = []

# ───── КАЖДЫЙ КАДР ─────

func _captured_tick(delta: float) -> void:
	super(delta)
	if not _path_on() or not _surf_on:
		return
	for p: Dictionary in captured_places:
		if p.has("crystal"):
			var cr: Node3D = p["crystal"]
			cr.rotation.y += delta * (0.12 if bool(p["done"]) else 0.5)
			cr.position.y = float(p["crystal_y"]) + sin(_t * 0.7) * 0.8
	_path_t -= delta
	if _path_t > 0.0:
		return
	_path_t = 0.3
	_gift_count()
	var ride: Variant = get("car")   # машина или мотоцикл (12f_car.gd)
	if is_instance_valid(ride):
		ride.boost = 1.0 + _tower_gift("drive")
	var pp := player.global_position
	var home := _cc(village_cell)
	var from_home := Vector2(pp.x - home.x, pp.z - home.z).length()
	for p: Dictionary in captured_places:   # запас в 12 м: на самой границе вышки не мигают
		var hid := from_home < _path_calm() - (12.0 if not bool(p.get("hid", false)) else 0.0)
		if p.has("look") and hid != bool(p["hid"]):
			_path_look(p, hid)
	for p: Dictionary in captured_places:
		if bool(p["done"]) or not p.has("sig") or bool(p["alarm"]) or p["sig"] == _crew_sig(p):
			continue
		var o: Vector3 = p["o"]
		if Vector2(pp.x - o.x, pp.z - o.z).length() > PATH_FAR:
			_cap_crew_drop(p)
			_cap_crew_put(p)
			break   # по одному месту за раз: без рывка

# ───── ПОДАРКИ ─────

func _gift_of(p: Dictionary) -> TowerGiftDef:
	var gs := (p["def"] as CapturedDef).gifts
	var k := int(p.get("k", 0))
	return gs[k] if k < gs.size() else null

const GIFT_FIELDS := ["warm", "tank", "drive", "rope", "climb", "stamina", "quiet", "hp"]

func _gift_count() -> void:
	_gift_n = poi_done.size()
	var was := _gift_sum
	_gift_sum = {}
	if _path_on():
		for d: CapturedDef in _cap_defs():
			var id := d.resource_path.get_file().get_basename()
			for k in d.gifts.size():
				if d.gifts[k] == null or not poi_done.has("heart" if d.heart else "gift:%s:%d" % [id, k]):
					continue
				for f: String in GIFT_FIELDS:
					_gift_sum[f] = float(_gift_sum.get(f, 0.0)) + float(d.gifts[k].get(f))
	if was != _gift_sum:
		_recalc()

# сколько всего подарили: поле из TowerGiftDef
func _tower_gift(f: String) -> float:
	if not world_on:
		return 0.0
	if _gift_n != poi_done.size():
		_gift_count()
	return float(_gift_sum.get(f, 0.0))

func _recalc() -> void:
	super()
	MAX_STAMINA = CFG.max_stamina + _tower_gift("stamina")

func _prog_bonus() -> Dictionary:
	var b := super()
	b["hp"] = float(b["hp"]) + _tower_gift("hp")
	return b

func _warm_worn() -> float:
	return minf(1.0, super() + _tower_gift("warm"))

func _wx_climb_cost() -> float:
	return super() * maxf(0.1, 1.0 - _tower_gift("climb"))

# что говорят освобождённые: о механике, о подарке, остальное — своё
func _cap_words(p: Dictionary, i: int) -> String:
	if not _path_on() or not bool(p["done"]):
		return super(p, i)
	var g := _gift_of(p)
	if i == 0 and g != null and g.who != "":
		return g.who
	if i == 1 and int(p.get("rank", 0)) == 0 and has_method("_veh_have") and not bool(call("_veh_have", 1)):
		return _path().words_mechanic
	return super(p, i)

# ───── ВЫШКА ПОГАСЛА ─────

func _cap_freed_now(p: Dictionary) -> void:
	super(p)
	if not _path_on():
		return
	var tp := _path()
	var heart := (p["def"] as CapturedDef).heart
	_poi_opened(String(p["gift"]))
	_gift_count()
	var g := _gift_of(p)
	if g != null:
		skill_pts += g.points
		if g.points > 0:
			_news_mark("prog")
		_log("%s: %s. %s" % [tp.gift_title, g.title, g.text], Color(1.0, 0.85, 0.4))
		quest_log.push_front({"title": "%s: %s" % [tp.gift_title, g.title], "giver": (p["def"] as CapturedDef).free_title, "desc": g.text, "reward": ""})
		_path_later(5.0, func() -> void:
			_title(g.title, 4.0)
			_say(g.text, 5.0, Color(1.0, 0.9, 0.6)))
	var words := ""
	if heart:
		words = tp.heart_words
	elif not tp.anger_words.is_empty() and not poi_done.has("heart") and not _cap_live().is_empty():
		words = tp.anger_words[clampi(_cap_freed() - 1, 0, tp.anger_words.size() - 1)]
	if words != "":
		_path_later(11.0 if g != null else 6.0, func() -> void:
			_say(words, 5.0, Color(0.8, 0.85, 0.95))
			_log(words, Color(0.8, 0.85, 0.95)))

func _path_later(sec: float, fn: Callable) -> void:
	var tw := create_tween()
	tw.tween_interval(sec)
	tw.tween_callback(fn)

# ───── ХОЛОД ─────

# мороз на серой земле рядом с работающей вышкой, 0..1
func _path_cold(q: Vector3) -> float:
	var out := 0.0
	if not _path_on():
		return out
	for p: Dictionary in captured_places:
		var d: CapturedDef = p["def"]
		if d.cold <= 0.0 or bool(p["done"]):
			continue
		var o: Vector3 = p["o"]
		out = maxf(out, d.cold * (1.0 - smoothstep(d.blight_radius * 0.6, d.blight_radius, Vector2(q.x - o.x, q.z - o.z).length())))
	return out

func _climate_look() -> void:
	super()
	if _climate_on():
		var k := _path_cold(player.global_position)
		if k > 0.02:
			_clim = minf(_clim, -k)

# мороз есть и без снежных биомов: тёплая одежда на прилавке нужна
func _climate_any() -> bool:
	return super() or (_path_on() and captured_places.any(func(p: Dictionary) -> bool: return (p["def"] as CapturedDef).cold > 0.0))

# ───── СЕРДЦЕ ─────

func _cap_tower(p: Dictionary) -> void:
	super(p)
	var d: CapturedDef = p["def"]
	if not d.heart:
		return
	# кристалл над вышкой: его видно издалека
	var root := Node3D.new()
	var y := d.tower_height + 14.0
	root.position = _cap_at(p, 0, y, -CELL)
	world_root.add_child(root)
	p["crystal"] = root
	p["crystal_y"] = root.position.y
	var parts: Array = []
	for i in range(-6, 7):   # две пирамиды из кубов, основаниями друг к другу
		var w := 5.6 * (1.0 - absf(float(i)) / 7.0)
		var b := _mesh_box(root, Vector3(0, float(i) * 1.15, 0), Vector3(w, 1.15, w), d.glow, 2.6)
		b.rotation.y = 0.12 * float(i)
		parts.append(b)
	for i in 6:   # осколки вокруг
		var a := TAU * float(i) / 6.0
		parts.append(_mesh_box(root, Vector3(cos(a) * 6.5, sin(a * 2.0) * 2.5, sin(a) * 6.5), Vector3(0.9, 2.2, 0.9), d.glow, 2.6))
	p["crystal_parts"] = parts

func _cap_tower_state(p: Dictionary) -> void:
	super(p)
	if p.has("crystal_parts"):
		var d: CapturedDef = p["def"]
		var m := _mat(d.joy, 1.6) if bool(p["done"]) else _mat(d.alarm_color if bool(p["alarm"]) else d.glow, 2.6)
		for b: MeshInstance3D in p["crystal_parts"]:
			b.material_override = m

# ───── ИСТОРИЯ И ПРОСЬБЫ ─────

# работающие вышки по порядку; Сердце сюда не входит: о нём говорит только история
func _cap_live() -> Array:
	return super().filter(func(p: Dictionary) -> bool: return not (p["def"] as CapturedDef).heart)

func _cap_ask() -> Array:
	var ps := super()
	if not _path_on() or ps.is_empty():
		return ps
	var tp := _path()
	var dl: Resource = load("res://config/delivery.tres") if ResourceLoader.exists("res://config/delivery.tres") else null
	if dl != null and bool(dl.get("enabled")) and int(get("dlv_n")) < tp.ask_deliveries:
		return []
	return ps.filter(func(p: Dictionary) -> bool: return _cap_gap(p) <= tp.ask_ahead)

func _is_heart_step(s: StoryStepDef) -> bool:
	var h := _heart_def()
	return (s.kind == 7 and s.target == "heart") or (s.kind == 12 and h != null and s.target == h.resource_path.get_file().get_basename())

func _story_cant(s: StoryStepDef) -> bool:
	if _is_heart_step(s):
		return not _path_on() or _heart_place().is_empty() or bool(_heart_place()["done"])
	return super(s)

# кольцо на карте: к какому месту ведёт шаг
func _cap_story_cells(s: StoryStepDef, cells: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if _is_heart_step(s):
		var h := _heart_place()
		if not h.is_empty():
			out.append(h["cell"])
		return out
	if not _path_on():
		return cells
	var live := _cap_live()
	if s.kind == 12 and not live.is_empty():   # сначала ближнее к деревне: оно и легче
		out.append((live[0] as Dictionary)["cell"])
		return out
	for p: Dictionary in live:
		out.append(p["cell"])
	return out

# с какого расстояния место «увидено», клеток
func _cap_story_near() -> float:
	return _path().seen_from / CELL if _path_on() else 12.0
