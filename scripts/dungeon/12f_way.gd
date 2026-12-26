extends "res://scripts/dungeon/12f_fuel.gd"
# ПЕШИЙ ПУТЬ: куда от дома можно дойти посуху и без отвесных скал и как именно. По нему выбираются приюты и адреса
# посылок (12g, 12i), он же рисуется на карте. Настройки — config/delivery.tres → «Путь: далеко ли и трудно ли».

const DRY_STEP := 1.5       # выше этого между соседними клетками — уже скала, м
const DRY_DEEP := 0.2       # на столько мельче плавания должно быть, чтобы считаться бродом, м
const DRY_SIDE := 60        # насколько клеток дорога может уйти в сторону от прямой
# что стоит на клетке и не даёт пройти
const DRY_BLOCK: Array[String] = ["tree", "rock", "house", "well", "mill", "cave", "tower", "shrine", "ruin", "merchant", "board", "chest",
	"find", "fuel", "shelter", "post", "sign", "transport", "fire", "ladder", "angel", "grave", "ridge"]

var dry_map := PackedByteArray()   # 0 — не пройти, 1 — можно стоять, 2 — сюда дойдёшь от дома
var _dry_keep := {}                # [откуда, куда] → клетки пути
var _dry_grid := {}                # последний участок: соседние вопросы обычно про него же. 0 — тихая, 1 — без оглядки на врагов, 2 — через населённые поляны
var _guards: Array = []            # стража на дорогах нынешнего груза: записи стай из _packs
var guard_won: Array = []          # где стражу уже побили: [x, y]; дорога там свободна насовсем (хранится у героя)
var _dry_quiet: Array = []         # стаи, которые сейчас не выходят на тропу

# считается один раз, когда мир уже стоит: деревья, камни и дома на местах
func _dry_fill() -> void:
	var n := MAP_W * MAP_H
	_dry_keep.clear()
	_dry_grid.clear()
	_dry_quiet.clear()
	_guards.clear()
	var deep := CFG.swim_depth - DRY_DEEP
	var hs := PackedFloat32Array()
	var k := surf_hn / MAP_W
	var k2 := k / 2
	for part: PackedFloat32Array in _par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		o.resize((y1 - y0) * MAP_W)
		for y in range(y0, y1):
			for x in MAP_W:
				o[(y - y0) * MAP_W + x] = surf_hm[(y * k + k2) * surf_hn + x * k + k2]   # = _surf_raw середины клетки
		return o):
		hs.append_array(part)
	dry_map = PackedByteArray()
	for part: PackedByteArray in _par(MAP_H, func(y0: int, y1: int) -> PackedByteArray:
		var o := PackedByteArray()
		o.resize((y1 - y0) * MAP_W)
		for y in range(maxi(1, y0), mini(MAP_H - 1, y1)):
			for x in range(1, MAP_W - 1):
				var i := y * MAP_W + x
				if grid[i] != FLOOR:
					continue
				var h := hs[i]
				if h - hs[i - 1] > DRY_STEP or h - hs[i + 1] > DRY_STEP or h - hs[i - MAP_W] > DRY_STEP or h - hs[i + MAP_W] > DRY_STEP:
					continue   # край обрыва: перейти его нельзя ни вверх, ни вниз
				var c := Vector2i(x, y)
				if pool_map[i] == 1 and float(liquid_lvl.get(c, 99.0)) - h > deep:
					continue
				if String(surf_props.get(c, "")) in DRY_BLOCK:
					continue
				o[(y - y0) * MAP_W + x] = 1
		return o):
		dry_map.append_array(part)
	var from := _dry_cell(village_cell, 1)
	if from.x < 0:
		return
	var st := PackedInt32Array([_idx(from.x, from.y)])
	dry_map[st[0]] = 2
	while not st.is_empty():
		var i := st[-1]
		st.resize(st.size() - 1)
		for nb: int in [i - 1, i + 1, i - MAP_W, i + MAP_W]:   # край карты всегда закрыт, за него не выйти
			if dry_map[nb] == 1:
				dry_map[nb] = 2
				st.append(nb)

# ближайшая к месту клетка, где можно стоять: at — 1 любая, 2 — только та, куда дойдёшь от дома. (−1, −1) — нет
func _dry_cell(c: Vector2i, at := 2, r := 5) -> Vector2i:
	var best := Vector2i(-1, -1)
	if dry_map.size() != MAP_W * MAP_H:
		return best
	var bd := INF
	for y in range(maxi(0, c.y - r), mini(MAP_H, c.y + r + 1)):
		for x in range(maxi(0, c.x - r), mini(MAP_W, c.x + r + 1)):
			var d := Vector2(x - c.x, y - c.y).length_squared()
			if d < bd and dry_map[_idx(x, y)] >= at:
				bd = d
				best = Vector2i(x, y)
	return best

func _dry_ok(c: Vector2i) -> bool:
	return _dry_cell(c).x >= 0

# какой участок из _dry_grid смотрит _dry_way
func _dry_how(bold := false) -> int:
	return 1 if bold else (0 if bool(call("_dlv_quiet")) else 2)

# дорога посуху, подальше от стай и захваченных дворов. Пусто — такой нет. bold — самая короткая, прямо через них
func _dry_way(a: Vector2i, b: Vector2i, bold := false) -> Array[Vector2i]:
	var how := _dry_how(bold)
	var key := [a, b, how]
	if _dry_keep.has(key):
		return _dry_keep[key]
	var out: Array[Vector2i] = []
	var from := _dry_cell(a)
	var to := _dry_cell(b)
	if from.x >= 0 and to.x >= 0:
		var side := DRY_SIDE
		for tries in 3:   # не нашлась рядом — смотрим шире
			Loading.tick()
			var need := Rect2i(from, Vector2i.ONE).expand(to).grow(side).intersection(Rect2i(0, 0, MAP_W, MAP_H))
			if not _dry_grid.has(how) or not (_dry_grid[how] as AStarGrid2D).region.encloses(need):
				_dry_grid[how] = _dry_build(need, how)
			out = (_dry_grid[how] as AStarGrid2D).get_id_path(from, to)
			if not out.is_empty() or need.size == Vector2i(MAP_W, MAP_H):
				break
			side *= 3
	_dry_keep[key] = out
	return out

# участок земли для поиска дороги. Рядом с врагами идти можно, но «дорого»: дорога их обогнёт, если есть где
func _dry_build(r: Rect2i, how: int) -> AStarGrid2D:
	var g := AStarGrid2D.new()
	g.region = r
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	g.fill_solid_region(r)
	for y in range(r.position.y, r.end.y):   # проходимое — целыми отрезками ряда: клетка за клеткой вышло бы в разы дольше
		Loading.tick()
		var row := dry_map.slice(y * MAP_W + r.position.x, y * MAP_W + r.end.x)
		var x := row.find(2)
		while x >= 0:
			var e := x + 1
			while e < row.size() and row[e] == 2:
				e += 1
			g.fill_solid_region(Rect2i(r.position.x + x, y, e - x, 1), false)
			x = row.find(2, e)
	if how == 1:
		return g
	var shy: float = 3.0 if how == 0 else (call("_dlv") as DeliveryDef).way_shy
	var bad: Array = []   # [клетка, радиус, во сколько раз дороже идти]
	for q: Vector2i in _packs:
		for rec: Dictionary in _packs[q]:
			if not (rec["m"] as Array).is_empty() or rec.has("on"):
				bad.append([_cell_of(rec["at"]), 7, 1.0 if rec.has("glade") else shy] if not rec.has("guard") else [_cell_of(rec["at"]), 14, 40.0])
	for m: Dictionary in _dry_held():
		bad.append([m["cell"], int(m.get("radius", 6)) + 12, 40.0])
	for b: Array in bad:
		var c: Vector2i = b[0]
		var a := Rect2i(c - Vector2i.ONE * int(b[1]), Vector2i.ONE * (int(b[1]) * 2 + 1)).intersection(r)
		if a.has_area():
			g.fill_weight_scale_region(a, b[2])
	return g

# дворы захватчиков, которые ещё не освобождены
func _dry_held() -> Array:
	return surf_marks.filter(func(m: Dictionary) -> bool: return String(m["kind"]) == "captured" and not bool(m.get("done", false)) and not poi_done.has(String(m.get("poi", "-"))))

# идёт ли дорога через такой двор
func _dry_raid(way: Array[Vector2i]) -> bool:
	for m: Dictionary in _dry_held():
		var c: Vector2i = m["cell"]
		for i in range(0, way.size(), 3):
			if Vector2(way[i] - c).length() < float(m.get("radius", 6)) + 7.0:
				return true
	return false

func _dry_len(way: Array[Vector2i]) -> float:
	var s := 0.0
	for i in range(1, way.size()):
		s += Vector2(way[i] - way[i - 1]).length()
	return s * CELL

# места, построенные уже после подсчёта (приюты, находки): что в них нельзя пройти насквозь
func _dry_patch(cells: Array) -> void:
	for c: Vector2i in cells:
		for y in range(-3, 4):
			for x in range(-3, 4):
				var q := c + Vector2i(x, y)
				if _inb(q.x, q.y) and String(surf_props.get(q, "")) in DRY_BLOCK:
					dry_map[_idx(q.x, q.y)] = 0
	_dry_keep.clear()
	_dry_grid.clear()

# враг стоит на самой дороге — пусть отойдёт шагов на десять в сторону
func _dry_aside(e: Dictionary, way: Array[Vector2i]) -> void:
	var h: Vector3 = e["home"]
	var free := func(p: Vector2) -> float:
		var m := INF
		for w: Vector2i in way:
			m = minf(m, p.distance_to((Vector2(w) + Vector2(0.5, 0.5)) * CELL))
		return m
	var at := Vector2(h.x, h.z)
	if free.call(at) > 9.0:
		return
	var best := at
	var bf := 0.0
	for k in 12:
		var q := at + Vector2.from_angle(TAU * float(k) / 12.0) * 13.0
		var c := Vector2i((q / CELL).floor())
		if _inb(c.x, c.y) and dry_map[_idx(c.x, c.y)] == 2 and float(free.call(q)) > bf:
			bf = free.call(q)
			best = q
	e["home"] = Vector3(best.x, h.y, best.y)
	e["wander_t"] = 0.0

# пока груз на спине, стаи не выходят ближе r метров к его пути; пустой путь — всё как обычно.
# Кого герой уже видит, остаётся (на глазах никто не исчезает), но сам не нападает, пока не подойдёшь вплотную
func _dry_hush(way: Array[Vector2i], r: float) -> void:
	for rec: Dictionary in _dry_quiet:
		rec.erase("quiet")
		for e: Dictionary in rec["live"]:
			e.erase("calm")
	_dry_quiet.clear()
	if way.is_empty() or r <= 0.0:
		return
	for q: Vector2i in _packs:
		for rec: Dictionary in _packs[q]:
			if rec.has("guard") or (rec.has("glade") and not bool(call("_glade_calm"))):   # эти ждут именно тебя
				continue
			var p := Vector2((rec["at"] as Vector3).x, (rec["at"] as Vector3).z)
			for i in range(0, way.size(), 3):
				if p.distance_to((Vector2(way[i]) + Vector2(0.5, 0.5)) * CELL) < r:
					rec["quiet"] = true
					for e: Dictionary in rec["live"]:
						e["calm"] = true
						if not bool(e["aggro"]):
							_dry_aside(e, way)
					_dry_quiet.append(rec)
					break

# ───── СТРАЖА: короткая дорога и дорогой груз (config/delivery.tres → «Бой в дороге») ─────

# что ждёт по дороге: {short — короткая дорога (пусто — такой нет), open — стражи на ней больше нет, spots — где стерегут: [{at, lvl, short}]}.
# rich — груз, за которым охотятся: засада есть и на тихой дороге; beat — засады, которые с этим грузом уже отбили
func _guard_plan(a: Vector2i, b: Vector2i, rich: bool, beat: Array = []) -> Dictionary:
	var d: DeliveryDef = call("_dlv")
	var out := {"short": [] as Array[Vector2i], "open": false, "spots": []}
	if not d.guards or not d.way_dry:
		return out
	var calm := _dry_way(a, b)
	var bold := _dry_way(a, b, true)
	if calm.is_empty() or bold.is_empty():
		return out
	var spots: Array = out["spots"]
	if _dry_len(bold) < _dry_len(calm) * d.short_from:
		var apart: Array[int] = []   # куски, где короткая дорога далеко от тихой: стража не должна достать до тихой
		for i in range(GUARD_END, bold.size() - GUARD_END, 3):
			var free := true
			for k in range(0, calm.size(), 3):
				if Vector2(calm[k] - bold[i]).length() < GUARD_OFF:
					free = false
					break
			if free:
				apart.append(i)
		if apart.size() >= 2:
			var n := clampi(int(round(_dry_len(bold) / 300.0)), 1, d.guard_groups)
			var left := 0
			var was := Vector2i(-999, -999)
			for k in n:
				var c := _guard_spot(bold, apart.slice(int((float(k) + 0.2) / float(n) * float(apart.size())), maxi(1, int((float(k) + 0.8) / float(n) * float(apart.size())))))
				if c.x < 0:
					continue
				if Vector2(c - was).length() < 30.0:
					continue
				was = c
				if not _guard_near(c, guard_won):
					spots.append({"at": c, "lvl": _land_level(c), "short": true})
					left += 1
			out["short"] = bold
			out["open"] = left == 0
	if rich:
		var way: Array[Vector2i] = bold if bool(out["open"]) else calm
		var n := 1 if _dry_len(way) < 700.0 else 2
		for k in n:
			var w: Vector2 = Vector2(0.4, 0.75) if n == 1 else [Vector2(0.25, 0.5), Vector2(0.6, 0.8)][k]
			var c := _guard_spot(way, range(maxi(GUARD_END, int(float(way.size()) * w.x)), mini(way.size() - GUARD_END / 2, int(float(way.size()) * w.y)), 3))
			if c.x >= 0 and not _guard_near(c, beat):
				spots.append({"at": c, "lvl": _land_level(c), "short": false})
	return out

# где на этом куске стоять страже: там, где земля слабее, — чтобы бой чаще был по силам
func _guard_spot(way: Array[Vector2i], at: Array) -> Vector2i:
	var best := Vector2i(-1, -1)
	var low := 99999
	for i: int in at:
		var l := _land_level(way[i])
		if l < low:
			low = l
			best = way[i]
	return best

const GUARD_END := 38      # ближе стольких клеток к началу и концу пути стражи нет: не у порога
const GUARD_OFF := 13.0    # клеток от тихой дороги

func _guard_near(c: Vector2i, list: Array) -> bool:
	return list.any(func(w: Array) -> bool: return Vector2(int(w[0]) - c.x, int(w[1]) - c.y).length() < 24.0)

# поставить стражу; живой она станет, как любая стая, когда герой подойдёт. Кто уже стоит на своём месте, остаётся
func _guards_on(spots: Array) -> void:
	var at_spot := func(r: Dictionary) -> int: return spots.find_custom(func(s: Dictionary) -> bool: return s["at"] == (r["guard"] as Dictionary)["at"])
	var stay := _guards.filter(func(r: Dictionary) -> bool: return int(at_spot.call(r)) >= 0)
	_guards = _guards.filter(func(r: Dictionary) -> bool: return int(at_spot.call(r)) < 0)
	_guards_off()
	_guards = stay
	for r: Dictionary in _packs_live:   # эти ещё стоят здесь с прошлого раза
		if r.has("guard") and int(at_spot.call(r)) >= 0 and not _guards.any(func(g: Dictionary) -> bool: return is_same(g, r)):
			(_packs[_pack_key(r["at"])] as Array).append(r)
			_guards.append(r)
	var d: DeliveryDef = call("_dlv")
	for s: Dictionary in spots:
		var c: Vector2i = s["at"]
		var here := _guards.filter(func(r: Dictionary) -> bool: return (r["guard"] as Dictionary)["at"] == c)
		if not here.is_empty():
			here[0]["guard"] = s
			continue
		var pool: Array[String] = _surf_biome_at(c).field_mobs
		if pool.is_empty():
			pool = (_lands()[_land_index(c)] as ZoneDef).mobs
		if pool.is_empty():   # на спокойной земле своих врагов нет — приходят из соседней
			for z: ZoneDef in _lands():
				if not z.mobs.is_empty():
					pool = z.mobs
					break
		pool = pool.filter(func(k: String) -> bool: return Game.enemy_defs.has(k))
		if pool.is_empty():
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([c, int(surf_loc.get("seed", 1)), "guard"])
		var rec := {"at": _cc(c), "lvl": maxi(1, int(s["lvl"]) + d.guard_level), "m": [], "live": [], "guard": s}
		for k in d.guard_size:
			var q := c
			for t in 12:
				var o := c + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))
				if _inb(o.x, o.y) and dry_map[_idx(o.x, o.y)] == 2:
					q = o
					break
			(rec["m"] as Array).append([_cc(q) + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)), pool[rng.randi() % pool.size()], k == 0 and d.guard_chief, 1.0])
		var key := _pack_key(rec["at"])
		if not _packs.has(key):
			_packs[key] = []
		(_packs[key] as Array).append(rec)
		_guards.append(rec)
	if not _guards.is_empty():
		_dry_grid.clear()   # тихая дорога, если её придётся искать заново, обойдёт и стражу

# груза на спине больше нет: кто не появился — не появится, кто уже здесь — останется, пока герой рядом
func _guards_off() -> void:
	for rec: Dictionary in _guards:
		for q: Vector2i in _packs:
			(_packs[q] as Array).erase(rec)
		_packs_q.erase(rec)
		if (rec["live"] as Array).is_empty():
			rec.erase("on")
		if rec.has("next"):   # вышла не вся: кто вышел, уйдёт вместе с остальными
			rec.erase("next")
			_packs_live.append(rec)
	if not _guards.is_empty():
		_dry_grid.clear()
	_guards.clear()

# побитая стража: вернуть и забыть. Пусто — все на месте
func _guard_beaten() -> Dictionary:
	for rec: Dictionary in _guards:
		if not rec.has("m0") or rec.has("next"):
			continue
		var gone := (rec["m"] as Array).is_empty()   # ушёл далеко, а живых там не осталось
		if rec.has("on") and not (rec["live"] as Array).is_empty():
			gone = (rec["live"] as Array).all(func(e: Dictionary) -> bool: return float(e["hp"]) <= 0.0 or not is_instance_valid(e["node"]))
		if gone:
			_guards.erase(rec)
			for q: Vector2i in _packs:
				(_packs[q] as Array).erase(rec)
			_dry_grid.clear()
			return rec
	return {}
