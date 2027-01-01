extends "res://scripts/dungeon/12n7_rhythm.gd"
# ЗАМКИ И БАШНИ ИЗ СЕРОГО КИРПИЧА: стоят на холмах, видны издалека, вечером в части окон горит свет.
# Сколько и как выглядит камень — config/castles.tres (CastlesDef), какие бывают — config/castles/*.tres (CastleDef).
# Форму собирает scripts/common/castle_mesh.gd, материалы и узел — castle_look.gd. Здесь — где стоят и что с ними в мире.
# Ставятся до деревьев, со своим счётчиком случайностей: то, что было в мире раньше, остаётся на местах, кроме занятых под двор клеток.

const CST_FILE := "res://config/castles.tres"
const CST_DIR := "res://config/castles/"
const CST_WORLD := ["enabled", "count", "plan", "high", "biomes"]   # эти поля замка меняют землю: нужна постройка мира
const CST_WORLD_ALL := ["enabled", "many", "from_home", "gap"]      # и эти — общие

var castles: Array = []        # {def, k — который из таких, cell, o — середина двора, turn — поворот в четвертях, half, kind, node}
var _cst_look: CastleLook = null
var _cst_md := {}              # файл → отпечаток
var _cst_sig := ""             # расстановка, по которой построен мир
var _cst_t := 0.0
var _castle_held: Array[Vector2i] = []   # клетки прежних приютов и полян: придержаны, пока расставляются находки

func _castles_cfg() -> CastlesDef:
	return load(CST_FILE) as CastlesDef if ResourceLoader.exists(CST_FILE) else null

func _castle_defs() -> Array:
	return _dir_res(CST_DIR).filter(func(r: Resource) -> bool: return r is CastleDef)

func _castle_name(p: Dictionary) -> String:
	var d: CastleDef = p["def"]
	var i := int(p["k"]) - 1
	return d.more_titles[i] if i >= 0 and i < d.more_titles.size() and d.more_titles[i] != "" else d.title

# ───── РАССТАНОВКА ─────

func _surf_captured() -> void:
	super()
	castles.clear()
	_cst_look = null
	_castle_fresh()
	_cst_sig = _castle_sig()
	var c := _castles_cfg()
	if c == null or not c.enabled:
		return
	if not _castles_recall():
		_castles_find(c)
		_castles_remember()
	elif _castles_better(c):
		_castles_remember()
	for p: Dictionary in castles:
		var far := ceili(float(p["half"]) / CELL) + ceili(_castle_blend(p) / CELL) + 1
		for y in range(-far, far + 1):
			for x in range(-far, far + 1):
				castle_zone[(p["cell"] as Vector2i) + Vector2i(x, y)] = true

# деревья и камни мира уже посчитаны: теперь ровняем землю и строим
func _castles_land() -> void:
	if castles.is_empty():
		return
	for q: Vector2i in castle_zone:   # и на две клетки вокруг: там могла кончаться крона несаженного дерева
		for y in range(-2, 3):
			for x in range(-2, 3):
				var n := q + Vector2i(x, y)
				if not castle_was.has(n):
					castle_was[n] = _castle_step(n)
	for q: Vector2i in castle_was:
		if castle_zone.has(q) and ["tree", "under_tree", "rock", "near_rock"].has(String(surf_props.get(q, ""))):
			surf_props.erase(q)
	for p: Dictionary in castles:
		_castle_ground(p)
	_castles_make(castles)
	# места приютов, полян и загадок из сохранения придержать, пока расставляются находки: иначе приют переехал бы
	for a: Array in (sv.get("castles", {}) as Dictionary).get("hold", []):
		for y in range(-1, 2):
			for x in range(-1, 2):
				var n := Vector2i(int(a[0]) + x, int(a[1]) + y)
				if _inb(n.x, n.y) and not surf_props.has(n):
					surf_props[n] = "hold"
					_castle_held.append(n)

# перепад земли между клеткой и соседями; INF — занято
func _castle_step(c: Vector2i) -> float:
	if not _surf_free3(c, INF):
		return INF
	var most := 0.0
	for y in range(-1, 2):
		for x in range(-1, 2):
			most = maxf(most, absf(_fh(c + Vector2i(x, y)) - _fh(c)))
	return most

func _surf_car_spawn() -> void:
	for n: Vector2i in _castle_held:
		if String(surf_props.get(n, "")) == "hold":
			surf_props.erase(n)
	_castle_held.clear()
	super()

# места запоминаются в мире: приюты, поляны и загадки обходят замки, а новые замки — их. Поменялись настройки мест — ищутся заново
func _castle_key() -> String:
	return str([int(surf_loc.get("seed", 1)), MAP_W, _home_far(_wdef().places_home), _cst_sig.md5_text()])

func _castles_remember() -> void:
	var hold := []   # приюты, поляны и загадки, которые были в мире до замков
	for w: Dictionary in (sv.get("ways", {}) as Dictionary).values():
		hold.append_array(w.get("at", []))
	sv["castles"] = {"sig": _castle_key(), "hold": hold.duplicate(true), "at": castles.map(func(p: Dictionary) -> Array:
		var c: Vector2i = p["cell"]
		return [(p["def"] as Resource).resource_path.get_file(), p["k"], c.x, c.y, p["turn"], p["h"], p["rough"]])}

func _castles_recall() -> bool:
	var was: Dictionary = sv.get("castles", {})
	if String(was.get("sig", "")) != _castle_key():
		return false
	for a: Array in was["at"]:
		var d := load(CST_DIR + String(a[0])) as CastleDef
		if d == null:
			continue
		_castle_place({"def": d, "k": int(a[1]), "cell": Vector2i(int(a[2]), int(a[3])), "turn": int(a[4]), "h": float(a[5]), "rough": float(a[6]), "half": CastleMesh.reach(d.plan)})
	return true

# что в этом мире уже есть у героя: сохранённые приюты, поляны, загадки, место, где он стоял, его машина и птица
func _castle_keep_off(shelters_only := false) -> Array:
	var out := []
	var all: Dictionary = sv.get("ways", {})
	for id: String in all:
		if shelters_only and id != "s":
			continue
		for a: Array in (all[id] as Dictionary).get("at", []):
			out.append(Vector2i(int(a[0]), int(a[1])))
	var hs: Variant = sv.get("heroes")
	for h: Variant in ((hs as Dictionary).values() if hs is Dictionary else []):
		if not h is Dictionary:
			continue
		var at: Variant = (h as Dictionary).get("at")
		var vs: Variant = (h as Dictionary).get("veh_at")
		for p: Variant in [at] + (vs if vs is Array else []):
			if p is Array and (p as Array).size() >= 4:
				out.append(Vector2i(int(float(p[0]) / CELL), int(float(p[2]) / CELL)))
		var b: Variant = (h as Dictionary).get("bird_at")
		var tn: Variant = (h as Dictionary).get("tent")
		if tn is Array and (tn as Array).size() >= 3:
			out.append(Vector2i(int(float(tn[0]) / CELL), int(float(tn[2]) / CELL)))
		if b is Array and (b as Array).size() == 2:
			out.append(Vector2i(int(b[0]), int(b[1])))
	return out

# особое место первому замку такого вида (12r_keep.gd: замок с подземельем — ближе к деревне)
func _castle_first(_c: CastlesDef, _d: CastleDef, _keep_off: Array) -> Dictionary:
	return {}

# замки взяты из сохранения; true — один из них переехал, запомнить заново
func _castles_better(_c: CastlesDef) -> bool:
	return false

func _castles_find(c: CastlesDef) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("castles") + int(surf_loc.get("seed", 1))
	var keep := _castle_keep_off()
	for d: CastleDef in _castle_defs():
		if not d.enabled:
			continue
		for k in int(round(float(d.count) * c.many * _big_k())):
			Loading.tick()
			# первый такой — недалеко от дома, остальные — по всему миру
			var p := _castle_first(c, d, keep) if k == 0 else {}
			if p.is_empty() and k == 0:
				p = _castle_spot(c, d, rng, keep, 1.0, 450.0)
			if p.is_empty():
				p = _castle_spot(c, d, rng, keep)
			if p.is_empty():   # тесный мир: ближе к дому и к дорогам, на насыпи повыше
				p = _castle_spot(c, d, rng, keep, 0.6)
			if p.is_empty():
				print("Замки: «%s» — больше нет подходящего места" % d.title)
				break
			p["k"] = k
			_castle_place(p)

# до сохранённых мест: до угла двора дальше, чем до стены; в тесноте — лишь бы насыпь замка их не задела
func _castle_clear(at: Vector2i, keep: Array, hc: int, strict: float) -> bool:
	if strict >= 0.6:
		return _surf_far(at, keep, float(hc) * 1.3 + 15.0)
	var far := hc + ceili(16.0 / CELL) + 4
	return keep.all(func(q: Vector2i) -> bool: return maxi(absi(q.x - at.x), absi(q.y - at.y)) > far)

# место: ровнее и выше соседней земли, без дорог, воды и построек; ворота — туда, откуда можно подойти
func _castle_spot(c: CastlesDef, d: CastleDef, rng: RandomNumberGenerator, keep: Array, strict := 1.0, band := INF, tries := 1) -> Dictionary:
	var half := CastleMesh.reach(d.plan)
	var hc := ceili(half / CELL)
	var lim := hc + 10
	var busy: Array = _busy_cells()
	for m: Dictionary in captured_places + surf_caves:
		busy.append(m["cell"])
	for m: Dictionary in surf_marks:
		if not m.has("castle"):
			busy.append(m["cell"])
	var home := _home_far(maxf(c.from_home, _wdef().places_home)) * strict
	var lr := minf(_land_radius(), (home + band) / CELL)
	var lr0 := minf(home / CELL, lr * 0.9)
	var ids := d.biomes
	var rough := lerpf(5.0, 11.0, clampf(half / 33.0, 0.0, 1.0)) / strict   # больше перепад — слишком большая насыпь, м
	if tries > 1:
		rough = minf(rough, 13.0)
	var edge := 4 if strict >= 1.0 else 2
	var birds: BirdFieldsDef = call("_birds")
	var br := ceili(birds.radius / CELL) if birds != null and birds.enabled else 0
	var show: Vector2 = _valley_keep() if tries > 1 else Vector2.INF
	var best := {}
	var bs := -INF
	var ways := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]
	for t in (8000 if d.plan < 2 else 2600) * tries:
		if t % 200 == 0:
			Loading.tick()
		var at := village_cell + Vector2i((Vector2.from_angle(rng.randf() * TAU) * sqrt(lerpf(lr0 * lr0, lr * lr, rng.randf()))).round())
		var shown := show != Vector2.INF and t < 60
		if shown:   # площадка на склоне кратера уже готова
			at = Vector2i(show) + Vector2i((Vector2.from_angle(float(t)) * float(t) * 0.12).round())
		if at.x < lim or at.y < lim or at.x >= MAP_W - lim or at.y >= MAP_H - lim or not _reach(at) or not (shown or _home_ok(at, home)):
			continue
		if not shown and wild_cell.x >= 0 and Vector2(at - wild_cell).length() * CELL < minf(c.from_home, home) + half:
			continue
		if not ids.is_empty() and not ids.has(_surf_biome_at(at).id):
			continue
		if not _surf_far(at, busy, float(hc) + 14.0 * strict) or not _castle_clear(at, keep, hc, strict):
			continue
		if castles.any(func(q: Dictionary) -> bool: return Vector2(at - (q["cell"] as Vector2i)).length() * CELL < c.gap * strict + half + float(q["half"])):
			continue
		var lo := INF
		var hi := -INF
		var sum := 0.0
		var n := 0
		var ok := true
		for y in range(-hc - edge, hc + edge + 1, 2):
			for x in range(-hc - edge, hc + edge + 1, 2):
				var q := at + Vector2i(x, y)
				var i := _idx(q.x, q.y)
				if grid[i] != FLOOR or pool_map[i] == 1 or surf_road[i] == 1 or surf_props.has(q):
					ok = false
					break
				if maxi(absi(x), absi(y)) <= hc:
					lo = minf(lo, floor_h[i])
					hi = maxf(hi, floor_h[i])
					sum += floor_h[i]
					n += 1
			if not ok:
				break
		if not ok or hi - lo > rough or lo < _wdef().water_level + 1.0:
			continue
		var h := sum / n
		# насколько выше земли вокруг
		var ring := 0.0
		for i in 16:
			ring += _fh(at + Vector2i((Vector2.from_angle(TAU * i / 16.0) * (float(hc) + 8.0)).round())) / 16.0
		var sc := -(hi - lo) + d.high * (clampf(h - ring, -4.0, 6.0) * 1.6 + clampf(h - _wdef().water_level, 0.0, 40.0) * 0.18)
		if tries > 1:
			sc += 14.0 * _valley_sight(at) + (30.0 if shown else 0.0)   # первый замок — там, куда смотрит проснувшийся герой
		if sc < bs - 2.0:
			continue
		if br > 0:   # большая ровная поляна нужнее топотунам
			for q: Vector2i in [Vector2i.ZERO, Vector2i(br, 0), Vector2i(-br, 0), Vector2i(0, br), Vector2i(0, -br)]:
				if _inb(at.x + q.x - br, at.y + q.y - br) and _inb(at.x + q.x + br, at.y + q.y + br) and float(call("_bird_flat", at + q, br)) > 0.7:
					sc -= 6.0
					break
			if sc < bs - 2.0:
				continue
		var home_way := Vector2(village_cell - at).normalized()
		for w in 4:
			var f: Vector2i = ways[w]
			var bad := false
			var was := h
			for s in range(hc + 1, hc + 13):
				var q := at + f * s
				if not _walk(q) or not _reach(q) or pool_map[_idx(q.x, q.y)] == 1 or absf(_fh(q) - was) > (2.5 if s > hc + 6 else 5.0):
					bad = true
					break
				was = _fh(q)
			if bad or absf(was - h) > 7.0:
				continue
			var s2 := sc + home_way.dot(Vector2(f)) * 1.5
			if s2 > bs:
				bs = s2
				best = {"def": d, "cell": at, "turn": w, "h": h, "half": half, "rough": hi - lo}
	return best

func _castle_place(p: Dictionary) -> void:
	var c: Vector2i = p["cell"]
	var o := _cc(c)
	o.y = p["h"]
	p["o"] = o
	p["kind"] = "keep" if (p["def"] as CastleDef).plan == 2 else "castle"
	castles.append(p)

# на скольких метрах вокруг двора земля сходит на нет
func _castle_blend(p: Dictionary) -> float:
	return clampf(float(p["rough"]) * 1.5, 7.0, 16.0)

func _castle_ground(p: Dictionary) -> void:
	var c: Vector2i = p["cell"]
	var o: Vector3 = p["o"]
	var half: float = p["half"]
	var blend := _castle_blend(p)
	_surf_flatten(Rect2(Vector2(o.x, o.z) - Vector2.ONE * (half + 1.0), Vector2.ONE * (half + 1.0) * 2.0), o.y, blend)
	var hc := ceili(half / CELL)
	var far := hc + ceili(blend / CELL) + 1
	for y in range(-far, far + 1):
		for x in range(-far, far + 1):
			var q := c + Vector2i(x, y)
			if not _inb(q.x, q.y):
				continue
			if maxi(absi(x), absi(y)) <= hc:
				surf_props[q] = "castle"
			var fc := _cc(q)
			floor_h[_idx(q.x, q.y)] = _surf_raw(fc.x, fc.z)
	if _castles_cfg().on_map:
		surf_marks.append(_castle_mark(p))

func _castle_mark(p: Dictionary) -> Dictionary:
	return {"cell": p["cell"], "kind": p["kind"], "castle": p, "radius": float(p["half"]) / CELL + 3.0}

# ───── ПОСТРОЙКА ─────

static var _cst_known := {}   # замки каких видов уже собирали с запуска игры

func _castles_make(list: Array) -> void:
	if list.is_empty():
		return
	if _cst_look == null:
		_cst_look = CastleLook.new(_castles_cfg())
	# сама форма считается во всех потоках сразу, но первый замок каждого вида — в одном: так надёжно (почему — у _par в 07f_surface.gd)
	var made := []
	made.resize(list.size())
	var rest: Array[int] = []
	for i in list.size():
		var p: Dictionary = list[i]
		var kind := "%d %s" % [(p["def"] as CastleDef).plan, p.has("kp")]
		if _cst_known.has(kind):
			rest.append(i)
			continue
		_cst_known[kind] = true
		Loading.tick()
		made[i] = _castle_form(p)
	if not rest.is_empty():
		Loading.wait_group(WorkerThreadPool.add_group_task(func(q: int) -> void: made[rest[q]] = _castle_form(list[rest[q]]), rest.size(), -1, true))
	for i in list.size():
		Loading.tick()
		var p: Dictionary = list[i]
		var m: CastleMesh = made[i]
		if is_instance_valid(p.get("node")):
			(p["node"] as Node).queue_free()
		var nd := _cst_look.node(m, _castle_cover(p["cell"]))
		nd.name = "Castle%d" % i
		nd.transform = Transform3D(Basis(Vector3.UP, float(p["turn"]) * PI * 0.5), p["o"])
		world_root.add_child(nd)
		p["node"] = nd
		p["tops"] = m.tops
		p["paths"] = m.paths
		p["gate"] = nd.transform * m.gate
		if not p.has("cut"):   # пол комнат: земля под ним без травы и кочек
			p["cut"] = true
			for r: Rect2 in m.rooms:
				var a := nd.transform * Vector3(r.position.x, 0, r.position.y)
				var b := nd.transform * Vector3(r.end.x, 0, r.end.y)
				_surf_cut.append(Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z)))
			_castle_walls(nd.transform, m.hard)
	_castle_lamp(true)

# карта «здесь трава не растёт» гладкой земли: дорожки из плит, с неровным краем
func _castle_bare(im: Image) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for p: Dictionary in castles:
		if not is_instance_valid(p.get("node")):
			continue
		var tr: Transform3D = (p["node"] as Node3D).transform
		for q: Array in p["paths"]:
			var a := tr * Vector3((q[0] as Vector2).x, 0, (q[0] as Vector2).y)
			var b := tr * Vector3((q[1] as Vector2).x, 0, (q[1] as Vector2).y)
			var n := int(a.distance_to(b) / 0.35) + 1
			for i in n:
				var o := a.lerp(b, float(i) / n)
				var r := float(q[2]) * rng.randf_range(0.36, 0.52)
				for y in range(int((o.z - r) / HM_RES), int((o.z + r) / HM_RES) + 1):
					for x in range(int((o.x - r) / HM_RES), int((o.x + r) / HM_RES) + 1):
						if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height() and Vector2(x * HM_RES - o.x, y * HM_RES - o.z).length() < r:
							im.set_pixel(x, y, Color.WHITE)

# чем покрыты уступы: в снегах — снег, в песках — песок, в остальных местах мох из настроек
func _castle_cover(c: Vector2i) -> Color:
	var b := _surf_biome_at(c)
	return Color(b.grass_color, 1.0) if b.climate != 0.0 or b == _coast_biome() else Color(0, 0, 0, 0)

# враги не ищут путь сквозь стены: клетки, через середину которых проходит стена на высоте груди
func _castle_walls(tr: Transform3D, hard: PackedVector3Array) -> void:
	for i in range(0, hard.size(), 3):
		var a := hard[i]
		var b := hard[i + 1]
		var c := hard[i + 2]
		var n := (b - a).cross(c - a).normalized()
		if absf(n.y) > 0.5 or minf(a.y, minf(b.y, c.y)) > 0.9 or maxf(a.y, maxf(b.y, c.y)) < 0.9:
			continue
		# отрезок, по которому грань режет высоту 0.9 м
		var pts: Array[Vector3] = []
		for e: Array in [[a, b], [b, c], [c, a]]:
			var p: Vector3 = e[0]
			var q: Vector3 = e[1]
			if (p.y - 0.9) * (q.y - 0.9) < 0.0:
				pts.append(p.lerp(q, (0.9 - p.y) / (q.y - p.y)))
		if pts.size() < 2:
			continue
		var k := maxi(1, int(pts[0].distance_to(pts[1]) / 0.5))
		for j in k + 1:
			var w := tr * pts[0].lerp(pts[1], float(j) / k)
			var cell := Vector2i(floori(w.x / CELL), floori(w.z / CELL))
			var m := _cc(cell)
			if maxf(absf(w.x - m.x), absf(w.z - m.z)) < 0.75:
				nomob_cells[cell] = true

# ───── ВЕЧЕР И ПРАВКИ НА ХОДУ ─────

func _captured_tick(delta: float) -> void:
	super(delta)
	_cst_t += delta
	if _cst_t > 0.5:
		_cst_t = 0.0
		_castle_lamp()

func _castle_lamp(now := false) -> void:
	if _cst_look == null or castles.is_empty():
		return
	var dc := _cycle()
	# загорается за полчаса до темноты, гаснет на рассвете
	var k := maxf(smoothstep(dc.dusk - 0.03, dc.dusk + 0.01, day_time), 1.0 - smoothstep(dc.dawn - 0.01, dc.dawn + 0.02, day_time))
	if now:
		_cst_look.lamp(-1.0)   # новые узлы: выставить заново
	_cst_look.lamp(k)

# из чего складывается расстановка: изменилось — нужна постройка мира
func _castle_sig() -> String:
	var c := _castles_cfg()
	if c == null:
		return ""
	var out := str(CST_WORLD_ALL.map(func(f: String) -> Variant: return c.get(f)))
	for d: CastleDef in _castle_defs():
		out += str([d.resource_path, CST_WORLD.map(func(f: String) -> Variant: return d.get(f))])
	return out

# перечитать изменённые файлы; возвращает, какие
func _castle_fresh() -> Array:
	var out := []
	if not OS.has_feature("editor"):
		return out
	var fs: Array = [CST_FILE] if FileAccess.file_exists(CST_FILE) else []
	fs.append_array(FileWatch.res(CST_DIR.trim_suffix("/")))
	for f: String in fs:
		var md := FileWatch.md5(f)
		if _cst_md.has(f) and _cst_md[f] != md:
			Game.reread(f)
			out.append(f)
		_cst_md[f] = md
	return out

func _castle_hot() -> void:
	if not surface or Game.nature_only() or try_biome != null:
		return
	var fs := _castle_fresh()
	if fs.is_empty():
		return
	if _castle_sig() != _cst_sig:
		if _hot_must_wait():
			if not hot_waits:
				_log("Правка сохранена. Увидеть её в этом мире — F9 (%s)" % _hot_eta(), Color(1.0, 0.9, 0.6))
			hot_waits = true
		else:
			_surf_hot(0.0, true)
		return
	# вид: пересобрать на месте
	_cst_look = null
	for i in range(surf_marks.size() - 1, -1, -1):
		if surf_marks[i].has("castle"):
			surf_marks.remove_at(i)
	if _castles_cfg().on_map:
		surf_marks.append_array(castles.map(_castle_mark))
	_castles_make(castles)
	_log("Замки обновлены", Color(0.7, 0.9, 1.0))
