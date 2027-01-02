extends "res://scripts/dungeon/12v_ridge.gd"
# ЗОНЫ: у каждого места своё имя, одна сила врагов и одно логово. Зачистил — нашёл вещи лучше — по силам следующая.
# Настройки — config/realms.tres (RealmsDef). Только в мирах, созданных с зонами (Game.new_world → opts.realms).
# Середины и границы — от гряд рельефа (bsn_sites, 07f6c_basins.gd), рельеф здесь не меняется. Сила растёт от соседа к соседу, считая от дома.
# Логово: город в песках, корона, замок или пещера, если они в зоне есть, иначе поляна с хозяином (устройство полян — 12n5_glades.gd, кто живёт — config/lairs).
# В герое: poi_done "rm:x,y" — зона зачищена, surf_found "rm:x,y" — герой здесь был. В мире (sv.realms) — клетки логов в поле.

const RM_FILE := "res://config/realms.tres"
const RM_DIR := "res://config/lairs/"          # кто живёт в логовах (GladeDef)
const RM_CASTLE := "res://config/lairs/castle.tres"
const RM_GRID := 4                # через сколько клеток пробуется земля зоны
const RM_TINY := 60               # меньше стольких проб сухой земли — не зона, а кромка у моря
const RM_SLOTS: Array[String] = ["weapon", "body", "shield", "head", "feet", "ring", "amulet"]

var realms: Array[Dictionary] = []   # {i, at: клетка, key, lvl, hop, name, tiny, mid, lair: {kind, cell, title}}
var _rm_d: RealmsDef = null
var _rm_s := 0.0                  # от середины до середины, клеток
var _rm_amp := 0.0
var _rm_wn: FastNoiseLite
var _rm_gl: GladesDef = null      # по каким правилам стоят логова
var _rm_yard: Array[Vector2i] = []   # пока расставляется двор замка
var _rm_now := -1                 # зона, о которой уже сказано
var _rm_was := -1
var _rm_t := 0.0
var _rm_hot_t := 0.0
var _rm_md := ""
var _rm_cave := -1                # зона, чьё логово — подземелье, где сейчас герой
var _rm_say: Array = []           # слова после победы: ждут, пока погаснут прежние

func _rmd() -> RealmsDef:
	if _rm_d == null:
		_rm_d = load(RM_FILE) as RealmsDef if ResourceLoader.exists(RM_FILE) else null
		if _rm_d == null:
			_rm_d = RealmsDef.new()
			_rm_d.enabled = false
	return _rm_d

func _rm_on() -> bool:
	return not realms.is_empty() and world_on and _rmd().enabled

# ───── КАК ПОДЕЛЕН МИР ─────

func _rm_prep() -> void:
	realms.clear()
	_rm_now = -1
	_rm_was = -1
	_rm_cave = -1
	_rm_say = []
	_land_left = {}
	_land_wait = []
	_land_last = []
	var wd := _wdef()
	if not wd.realms_now or Game.nature_only() or try_biome != null:
		return
	_rm_s = wd.basin_size * _bsn_k() / CELL
	_rm_amp = _rm_s * 0.22
	_rm_wn = _bsn_warp()
	var at: Array[Vector2] = []
	if _bsn_on() and not bsn_sites.is_empty():
		for s: Array in bsn_sites:
			at.append(s[0])
	else:
		at = _rm_own_sites()
	for i in at.size():
		realms.append({"i": i, "at": at[i], "key": "rm:%d,%d" % [int(at[i].x), int(at[i].y)], "hop": -1, "lvl": 1, "name": "", "tiny": true, "mid": at[i], "lair": {}})
	_rm_measure()
	_rm_levels()
	_rm_names()

# рельеф без мест за возвышенностями: такие же места, только без гряд между ними
func _rm_own_sites() -> Array[Vector2]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("realms") + int(surf_loc.get("seed", 1))
	var home := Vector2(village_cell)
	var out: Array[Vector2] = [home]
	var far := int(ceil(float(MAP_W) / _rm_s)) + 1
	for gy in range(-far, far + 1):
		for gx in range(-far, far + 1):
			var j := Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))
			var c := home + Vector2(float(gx) + (0.5 if gy & 1 else 0.0) + j.x, float(gy) * 0.87 + j.y) * _rm_s
			if (gx != 0 or gy != 0) and minf(minf(c.x, c.y), minf(MAP_W - c.x, MAP_H - c.y)) > 0.0:
				out.append(c.round())
	out.sort_custom(func(a: Vector2, b: Vector2) -> bool: return home.distance_squared_to(a) < home.distance_squared_to(b))
	return out

# в какой зоне клетка. Граница сдвинута тем же шумом, что и граница биома
func _rm_id(c: Vector2i) -> int:
	var p := Vector2(float(c.x) + _rm_wn.get_noise_2d(c.x, c.y) * _rm_amp, float(c.y) + _rm_wn.get_noise_2d(c.x + 5000.0, c.y) * _rm_amp)
	var best := -1
	var bd := INF
	for r: Dictionary in realms:
		var d := p.distance_squared_to(r["at"])
		if d < bd:
			bd = d
			best = int(r["i"])
	return best

# сколько в зоне сухой земли, куда можно дойти, и где её середина
func _rm_measure() -> void:
	var n := PackedInt32Array()
	n.resize(realms.size())
	var mid: Array[Vector2] = []
	mid.resize(realms.size())
	for y in range(RM_GRID, MAP_H - RM_GRID, RM_GRID):
		for x in range(RM_GRID, MAP_W - RM_GRID, RM_GRID):
			var c := Vector2i(x, y)
			if not _reach(c) or pool_map[_idx(x, y)] == 1:
				continue
			var i := _rm_id(c)
			n[i] += 1
			mid[i] += Vector2(c)
	for r: Dictionary in realms:
		var i := int(r["i"])
		r["tiny"] = n[i] < RM_TINY and i != 0
		if n[i] > 0:
			r["mid"] = mid[i] / float(n[i])

func _rm_near(r: Dictionary) -> Array:
	return realms.filter(func(o: Dictionary) -> bool: return not is_same(o, r) and not bool(o["tiny"]) and (o["at"] as Vector2).distance_to(r["at"]) < _rm_s * 1.45)

# сила: сколько зон нужно пройти от дома. Кромки у моря берут её у ближайшей зоны
func _rm_levels() -> void:
	var d := _rmd()
	for r: Dictionary in realms:
		r["hop"] = -1
	realms[0]["hop"] = 0
	var todo: Array = [realms[0]]
	while not todo.is_empty():
		var r: Dictionary = todo.pop_front()
		for o: Dictionary in _rm_near(r):
			if int(o["hop"]) < 0:
				o["hop"] = int(r["hop"]) + 1
				todo.append(o)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("realm odd") + int(surf_loc.get("seed", 1))
	var calm := false   # рядом с домом хотя бы одна зона обычной силы
	for r: Dictionary in realms:
		var up := rng.randf() < d.odd
		if int(r["hop"]) < 0:
			var by := INF
			for o: Dictionary in realms:
				var far := (o["at"] as Vector2).distance_to(r["at"])
				if int(o["hop"]) >= 0 and not bool(o["tiny"]) and far < by:
					by = far
					r["edge"] = int(o["hop"]) + 1
		var h := int(r["hop"]) if int(r["hop"]) >= 0 else int(r.get("edge", 1))
		if h == 1 and not bool(r["tiny"]) and not calm:
			up = false
			calm = true
		r["lvl"] = d.first + d.step * (h + (1 if up and h > 0 else 0))
		var b := _surf_biome_at(Vector2i(r["mid"])) if h > 0 and _wdef().big_lands and not bool(r["tiny"]) else null
		if b != null and b.foes != Vector2i.ZERO:
			r["lvl"] = clampi(int(r["lvl"]), b.foes.x, b.foes.y)

func _rm_names() -> void:
	var d := _rmd()
	var used := {}
	var pull := func(k: String) -> String:   # свой порядок в каждом мире
		if not used.has(k):
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("realm names" + k) + int(surf_loc.get("seed", 1))
			var l := Array(d.names_hot if k == "hot" else d.names_cold if k == "cold" else d.names)
			for q in range(l.size() - 1, 0, -1):
				var w := rng.randi() % (q + 1)
				var t: String = l[q]
				l[q] = l[w]
				l[w] = t
			used[k] = l
		return "" if (used[k] as Array).is_empty() else String((used[k] as Array).pop_front())
	for r: Dictionary in realms:
		var b := _surf_biome_at(Vector2i(r["mid"]))
		if int(r["i"]) == 0:
			continue
		var t: String = "" if bool(r["tiny"]) else pull.call("hot" if b.climate > 0.3 else "cold" if b.climate < -0.3 else "")
		r["name"] = t if t != "" else b.title
	# первая зона — после всех, чтобы у остальных имена не поменялись. Имя биома ей нельзя: зона шире его,
	# и в «Лугах» наверху было написано «Поля грёз»
	if not realms.is_empty():
		var t: String = d.home_name if d.home_name != "" and not _biome_named(d.home_name) else pull.call("")
		realms[0]["name"] = t if t != "" else _surf_biome_at(Vector2i(realms[0]["mid"])).title

# так зовут какой-то биом
func _biome_named(t: String) -> bool:
	return Game._list_res("res://config/surface_biomes").any(func(p: String) -> bool: return String(load(p).title) == t)

func _rm_name_at(c: Vector2i) -> String:
	return String(realms[_rm_id(c)]["name"])

func _rm_clear_done(r: Dictionary) -> bool:
	return poi_done.has(String(r["key"]))

# ───── СИЛА ─────

func _land_level(c: Vector2i) -> int:
	if try_biome == null and _rm_on():
		return int(realms[_rm_id(c)]["lvl"])
	return super(c)

func _land_levels(zi: int) -> Vector2i:
	if not _rm_on():
		return super(zi)
	var out := Vector2i(9999, 0)
	for r: Dictionary in realms:
		if _land_index(Vector2i(r["at"])) == zi:
			out = Vector2i(mini(out.x, int(r["lvl"])), maxi(out.y, int(r["lvl"])))
	return out if out.y > 0 else super(zi)

func _cave_sign_level(l: LocationDef, c: Vector2i) -> int:
	return _land_level(c) if _rm_on() else super(l, c)

func _cave_level(l: LocationDef) -> int:   # задания в эту пещеру
	if _rm_on():
		for cv: Dictionary in surf_caves:
			if cv.get("loc", "") == l.id:
				return _land_level(cv["cell"])
	return super(l)

# подземелье силы своей зоны, а не своего файла
func _enter_cave(it: Dictionary) -> void:
	_rm_cave = -1
	if _rm_on():
		var r := realms[_rm_id(it["cell"])]
		var lair: Dictionary = r["lair"]
		if String(lair.get("kind", "")) == "cave" and lair["cell"] == it["cell"]:
			_rm_cave = int(r["i"])
		it = it.duplicate()
		var l := (it["loc"] as Dictionary).duplicate(true)
		l["tier"] = (int(r["lvl"]) - 1) / 2
		it["loc"] = l
	super(it)

# ───── ЛОГОВА ─────

func _rm_rules() -> GladesDef:
	var d := _rmd()
	_rm_gl = GladesDef.new()
	_rm_gl.radius = d.radius
	_rm_gl.mobs_k = d.mobs
	_rm_gl.boss_see = d.boss_see
	_rm_gl.boss_loot = 0   # добыча у зон своя (_rm_win), и слова свои
	_rm_gl.boss_text = ""
	return _rm_gl

func _glade_clear() -> void:
	super()
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return String(m["kind"]) != "lair")

func _glade_build() -> void:
	super()
	for r: Dictionary in realms:
		r["lair"] = {}
	if _rm_on() and _rmd().lairs:
		_rm_lairs()

func _rm_lairs() -> void:
	var d := _rmd()
	var was: Dictionary = sv.get("realms", {})
	var sig := str([MAP_W, realms.size(), _rm_s, d.radius, d.from_start, d.dungeons, d.castles])
	if String(was.get("sig", "")) != sig:
		was = {"sig": sig, "at": {}}
	var kinds := _dir_res(RM_DIR).filter(func(k: Resource) -> bool: return k is GladeDef and (k as GladeDef).enabled and (k as GladeDef).often > 0.0 and (k as GladeDef).boss != "")
	var rules := _rm_rules()
	var last: Array = []
	var n := {}
	for r: Dictionary in realms:
		if bool(r["tiny"]):
			continue
		Loading.tick()
		var lair := _rm_big_lair(r)
		if String(lair.get("kind", "")) != "cave":
			var def: GladeDef = null
			var rad := d.radius
			var c := Vector2i(-1, -1)
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([r["key"], int(surf_loc.get("seed", 1)), "lair"])
			if String(lair.get("kind", "")) == "castle":
				def = load(RM_CASTLE) as GladeDef
				c = lair["cell"]
				rad = float(lair["half"])
				_rm_yard = _rm_yard_of(c, rad)
				if _rm_yard.size() < 30:
					continue
			else:
				var k := String(r["key"])
				var w: Array = (was["at"] as Dictionary).get(k, [])
				if w.size() != 3:
					w = [-1, -1, 0.0]
					for part: float in [1.0, 0.7, 0.5]:   # тесно — логово поменьше
						c = _rm_spot(r, d.radius * part)
						if c.x >= 0:
							w = [c.x, c.y, d.radius * part]
							break
				c = Vector2i(int(w[0]), int(w[1]))
				rad = float(w[2])
				was["at"][k] = w
				if c.x < 0:
					continue
				def = _rm_kind(r, c, kinds, last, rng)
				last.append(def)
				if last.size() > 3:
					last.pop_front()
			if def == null:
				continue
			var own := _glade_d   # поляны в игре могут быть выключены или настроены иначе: логова стоят по своим правилам
			rules.radius = rad
			_glade_d = rules
			_glade_put(c, def, rng)
			_glade_d = own
			_rm_yard = []
			var g: Dictionary = mob_glades[-1]
			g["r"] = rad
			g["realm"] = r["i"]
			g["title"] = def.title if not lair.has("title") else lair["title"]
			surf_marks[-1]["kind"] = "lair"
			surf_marks[-1]["always"] = d.map_lairs
			if String(lair.get("kind", "")) == "castle":   # замок и так на карте
				surf_marks.pop_back()
			lair.merge({"kind": "field", "cell": c, "title": g["title"]})
		r["lair"] = lair
		n[lair["kind"]] = int(n.get(lair["kind"], 0)) + 1
	sv["realms"] = was
	print("Зоны: %d, логова: %s" % [realms.filter(func(r: Dictionary) -> bool: return not bool(r["tiny"])).size(), n])

# большое место, которое уже стоит в зоне: город или корона, потом замок, потом пещера поближе к середине
func _rm_big_lair(r: Dictionary) -> Dictionary:
	var d := _rmd()
	var i := int(r["i"])
	var cave := {}
	var top := -INF
	if d.dungeons:
		for cv: Dictionary in surf_caves:
			if not cv.has("it") or _rm_id(cv["cell"]) != i:
				continue
			var s := -Vector2(cv["cell"] as Vector2i).distance_to(r["at"]) + (10000.0 if cv.has("sand") or cv.has("crown") else 0.0)
			if s > top:
				top = s
				cave = {"kind": "cave", "cell": (cv["it"] as Dictionary)["cell"], "title": String(((cv["it"] as Dictionary)["loc"] as Dictionary).get("name", ""))}
	if d.castles and top < 5000.0 and (load(RM_CASTLE) as GladeDef).enabled:
		for p: Dictionary in castles:
			if _rm_id(p["cell"]) == i and float(p["half"]) >= 14.0:
				return {"kind": "castle", "cell": p["cell"], "half": float(p["half"]) * 0.9, "title": _castle_name(p)}
	return cave

# просторное место поближе к середине зоны, не у старта и не на чужом дворе
func _rm_spot(r: Dictionary, meters: float) -> Vector2i:
	var d := _rmd()
	var i := int(r["i"])
	var rad := int(ceil(meters / CELL))
	var start := wild_cell if wild_cell.x >= 0 else village_cell
	var best := Vector2i(-1, -1)
	var top := -INF
	var reach := int(_rm_s * 0.75)
	var mid := Vector2i(r["mid"])
	for y in range(mid.y - reach, mid.y + reach + 1, 5):
		for x in range(mid.x - reach, mid.x + reach + 1, 5):
			var c := Vector2i(x, y)
			if x < rad + 5 or y < rad + 5 or x > MAP_W - rad - 6 or y > MAP_H - rad - 6 or not _find_free(c) or _rm_id(c) != i:
				continue
			var far := Vector2(c - mid).length() / _rm_s
			if top >= 1.0 - far * 1.5:
				continue
			if i == 0 and (Vector2(c - start).length() * CELL < d.from_start or Vector2(c - village_cell).length() * CELL < d.from_start):
				continue
			var ok := true
			for m: Dictionary in surf_marks:
				var gap := 4.0 if String(m["kind"]) in ["find", "chest"] else float(rad) + float(m.get("radius", 5)) + 2.0
				if String(m["kind"]) != "boss" and Vector2(c - (m["cell"] as Vector2i)).length() < gap:
					ok = false
					break
			if not ok or surf_villages.any(func(v: Dictionary) -> bool: return Vector2(c - (v["cell"] as Vector2i)).length() < float(rad + _wdef().village_radius + 8)):
				continue
			var s := _glade_room(c, rad)
			if s > 0.0 and s - far * 1.5 > top:
				top = s - far * 1.5
				best = c
	return best

# кто живёт: свои для этого биома, а нет таких — общие. Не те же, что в прошлых логовах
func _rm_kind(r: Dictionary, c: Vector2i, kinds: Array, last: Array, rng: RandomNumberGenerator) -> GladeDef:
	var id := _surf_biome_at(c).id
	var lv := int(r["lvl"])
	var fit := kinds.filter(func(k: GladeDef) -> bool: return lv >= k.from_level and (k.to_level <= 0 or lv <= k.to_level))
	var own := fit.filter(func(k: GladeDef) -> bool: return k.biomes.has(id))
	fit = own if not own.is_empty() else fit.filter(func(k: GladeDef) -> bool: return k.biomes.is_empty())
	var fresh := fit.filter(func(k: GladeDef) -> bool: return not last.has(k))
	if not fresh.is_empty():
		fit = fresh
	var sum := 0.0
	for k: GladeDef in fit:
		sum += k.often
	var x := rng.randf() * sum
	for k: GladeDef in fit:
		x -= k.often
		if x <= 0.0:
			return k
	return fit[-1] if not fit.is_empty() else null

# двор замка: клетки между стенами, куда можно выйти от ворот, не под крышей
func _rm_yard_of(c: Vector2i, meters: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var far := int(meters * 0.62 / CELL)
	var open := func(q: Vector2i) -> bool:
		if maxi(absi(q.x - c.x), absi(q.y - c.y)) > far or nomob_cells.has(q) or not _walk(q):
			return false
		var p := _cc(q)
		return not _surf_cut.any(func(r: Rect2) -> bool: return r.has_point(Vector2(p.x, p.z)))
	if not open.call(c):
		return out
	var seen := {c: true}
	var todo: Array[Vector2i] = [c]
	while not todo.is_empty():
		var q: Vector2i = todo.pop_back()
		var inner := true
		for v: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var w := q + v
			if not open.call(w):
				inner = false
			elif not seen.has(w):
				seen[w] = true
				todo.append(w)
		if inner:   # у самой стены не стоят
			out.append(q)
	return out

func _glade_spot(g: Dictionary, rng: RandomNumberGenerator, a: float, b: float, off: Array[Vector3]) -> Vector3:
	if _rm_yard.is_empty():
		return super(g, rng, a, b, off)
	for t in 40:
		var p := _cc(_rm_yard[rng.randi() % _rm_yard.size()])
		if off.all(func(o: Vector3) -> bool: return Vector2(o.x - p.x, o.z - p.z).length() > 6.0):
			return p
	return Vector3.INF

func _glade_pack(g: Dictionary, ms: Array, at: Vector3, boss: bool) -> void:
	if not _rm_yard.is_empty() and not boss:   # во дворе: каждый на своей клетке рядом
		var near := _rm_yard.filter(func(q: Vector2i) -> bool: return Vector2(q - _cell_of(at)).length() < 2.5)
		for i in ms.size():
			ms[i][0] = _cc(near[i % near.size()])
	super(g, ms, at, boss)

func _glade_words(g: Dictionary) -> String:
	if not g.has("realm"):
		return super(g)
	return "%s\nХозяин: %s" % [g["title"], g["boss"]] if _glade_boss_alive(g) else ""

func _lair_name(g: Dictionary) -> String:
	return String(g.get("title", (g["def"] as GladeDef).title))

# ───── ЗАЧИЩЕНО ─────

func _glade_boss_down(e: Dictionary) -> void:
	var g: Dictionary = e["gboss"]
	var own := _glade_d
	if g.has("realm"):
		_glade_d = _rm_rules()
	super(e)
	_glade_d = own
	if g.has("realm") and _rm_on():
		_rm_win(realms[int(g["realm"])], (e["node"] as Node3D).global_position, not (_purpose_on() and _purpose().glade_free))

func _on_boss_dead(pos: Vector3) -> void:
	super(pos)
	if _rm_cave >= 0 and run_floor >= last_floor and _rm_cave < realms.size():
		_rm_win(realms[_rm_cave], pos, true)

# xp_too — опыта за это место больше никто не даёт (за поляну его уже дал 12n6_purpose.gd)
func _rm_win(r: Dictionary, pos: Vector3, xp_too: bool) -> void:
	if _rm_clear_done(r):
		return
	var d := _rmd()
	poi_done.append(String(r["key"]))
	for k in d.gifts:
		_drop_item(pos + Vector3(1.4, 0, 0).rotated(Vector3.UP, TAU * float(k) / float(maxi(1, d.gifts)) + 0.6), _rm_gift(r, k))
	var t := d.cleared.replace("{name}", String(r["name"]))
	var nx := _rm_next(r)
	if d.next != "" and not nx.is_empty():
		t += "\n" + d.next.replace("{next}", String(nx["name"]))
	_rm_say = [t, 2.6]
	if xp_too and d.xp_clear > 0.0:
		var easy := clampf(1.0 - 0.15 * float(level - int(r["lvl"]) - 2), 0.2, 1.0)   # старая слабая зона учит меньшему
		_gain_xp(maxi(1, int(round(d.xp_clear * easy * float(_xp_need())))), "realm", String(r["name"]))
	_hero_save()

# куда теперь: соседняя незачищенная зона, самая слабая из тех, что не слабее этой
func _rm_next(r: Dictionary) -> Dictionary:
	var best := {}
	for o: Dictionary in _rm_near(r):
		if _rm_clear_done(o) or (o["lair"] as Dictionary).is_empty() or int(o["lvl"]) < int(r["lvl"]):
			continue
		if best.is_empty() or int(o["lvl"]) < int(best["lvl"]):
			best = o
	return best

func _rm_worn(slot: String) -> Dictionary:
	if slot != "weapon":
		return equip.get(slot, {})
	var top := {}   # лучшее из своего оружия, а не то, что сейчас в руке
	for it: Dictionary in inv:
		if String(it.get("slot", "")) == "weapon" and String(it.get("type", "")) != "builder" and (top.is_empty() or _rm_score(it) > _rm_score(top)):
			top = it
	return top

func _rm_score(it: Dictionary) -> float:
	if it.is_empty():
		return 0.0
	if String(it["slot"]) == "weapon":
		return float(it.get("dmg", 0.0)) / maxf(0.1, float(it.get("cd", 1.0)))
	return float(it.get("armor", 0.0)) + float(it.get("hp", 0.0)) * 0.15 + float(it.get("dmgp", 0.0)) * 10.0

# вещь лучше той, что на герое: k-я по слабости ячейка
func _rm_gift(r: Dictionary, k: int) -> Dictionary:
	var slots := RM_SLOTS.duplicate()
	var weak := func(s: String) -> float:
		var w := _rm_worn(s)
		return float(w.get("il", 1)) if not w.is_empty() else -1.0 + 0.1 * float(RM_SLOTS.find(s))
	slots.sort_custom(func(a: String, b: String) -> bool: return weak.call(a) < weak.call(b) if weak.call(a) != weak.call(b) else RM_SLOTS.find(a) < RM_SLOTS.find(b))
	var own := _rm_worn("weapon")
	if k == 0 and float(own.get("il", 1)) < float(r["lvl"]) + 1.0:   # первым — оружие: без него дальше не пройти
		slots.erase("weapon")
		slots.push_front("weapon")
	var slot: String = slots[k % slots.size()]
	var was := floor_level
	floor_level = int(r["lvl"]) + _rmd().better
	var old := _rm_worn(slot)
	var best := {}
	for t in 10:
		var rar := maxi(1, _roll_rarity(1)) if t < 7 else 3
		var it := _make_weapon(rar, String(old.get("n", ""))) if slot == "weapon" else _make_item(slot, 1 if t < 7 else 3)
		if not it.has("il"):   # одежда от мороза и прочее без силы — не награда
			continue
		if best.is_empty() or _rm_score(it) > _rm_score(best):
			best = it
		if _rm_score(best) > _rm_score(old) * 1.05:
			break
	floor_level = was
	return best

# ───── СИЛА ВЕЩИ ─────

func _rm_stamp(it: Dictionary) -> Dictionary:
	if _rm_on() and not it.is_empty() and String(it.get("slot", "")) in ["weapon", "shield", "head", "body", "feet", "ring", "amulet"]:
		it["il"] = floor_level
	return it

func _make_weapon(rar: int, kind := "", clean := false) -> Dictionary:
	return _rm_stamp(super(rar, kind, clean))

func _make_gear(slot: String, row: Dictionary, rar: int) -> Dictionary:
	return _rm_stamp(super(slot, row, rar))

func _lt_make(d: LootThingDef) -> Dictionary:
	return _rm_stamp(super(d))

func _item_desc(it: Dictionary) -> String:
	var t := super(it)
	if not it.has("il") or not _rmd().item_level or _rmd().item_line == "":
		return t
	var rows := t.split("\n")
	rows.insert(1, _rmd().item_line.replace("{level}", str(int(it["il"]))))
	return "\n".join(rows)

# ───── КАЖДЫЙ КАДР ─────

# насколько здешние сильнее героя: 0 — намного слабее, 1 — по силам, 2 — сильнее, 3 — намного сильнее
func _rm_danger(lvl: int) -> int:
	var up := lvl - _might()
	return 0 if up <= -4 else 1 if up <= 1 else 2 if up <= 4 else 3

# ───── НАЗВАНИЕ ЗЕМЛИ ПРИ ВХОДЕ: опасность — лёгким оттенком, без слов (scripts/ui/land_title.gd) ─────

var _land_left := {}              # земля → когда герой был в ней последний раз
var _land_last: Array = []
var _land_wait: Array = []        # [имя, цвет]: ждёт, пока погаснет другая надпись

func _land_say(title: String, lvl: int, key: String, free: bool) -> void:
	var d := _rmd()
	var now := _t
	var was := float(_land_left.get(key, -INF))
	_land_left[key] = now
	if was <= now and now - was < d.title_again:   # топчется на границе или забежал ненадолго
		return
	if not d.big_title or not hud_ui.has_method("land_title"):
		_title(title, 4.0)
		return
	var k := 0 if free else _rm_danger(lvl)
	_land_wait = [title, d.tint_calm if k < 2 else d.tint_hard if k == 2 else d.tint_deadly]
	_land_tick()

func _land_tick() -> void:
	if _land_wait.is_empty() or banner_t > 0.0 and banner_text != "":
		return
	var d := _rmd()
	hud_ui.land_title(_land_wait[0], _land_wait[1], d.title_size, d.title_time, d.title_high)
	_land_last = _land_wait
	_land_wait = []

# крупно, где герой очнулся или вышел из пещеры; если земля вот-вот назовёт себя сама — дважды не пишется
func _title_where(t: float) -> void:
	var nm := String(call("_where_now"))
	if surface and _rm_on() and not realms.is_empty():
		var i := _rm_id(_cell_of(player.global_position))
		if i != _rm_now and not (_rm_now < 0 and i == 0) and nm == String(realms[i]["name"]):
			return
	if nm != "":
		_title(nm, t)

# другая крупная надпись важнее: название земли уходит, а если его не успели прочитать — вернётся после неё
func _title(text: String, t := 3.0) -> void:
	super(text, t)
	if text != "" and hud_ui != null and hud_ui.has_method("land_leave") and hud_ui.land_leave() and _land_wait.is_empty():
		_land_wait = _land_last

func _car_frame(delta: float) -> void:
	super(delta)
	if scr == "play":
		_land_tick()
	if realms.is_empty() or scr != "play" or player == null:
		return
	if not _rm_say.is_empty():
		_rm_say[1] = float(_rm_say[1]) - delta
		if float(_rm_say[1]) <= 0.0:
			_title(_rm_say[0], 5.5)
			_rm_say = []
	_rm_hot(delta)
	_rm_t -= delta
	if _rm_t > 0.0 or not surface or not _rm_on():
		return
	_rm_t = 0.6
	var i := _rm_id(_cell_of(player.global_position))
	if i != _rm_was:   # на границе туда-сюда: новая зона, только если не вышел сразу
		_rm_was = i
		return
	if i == _rm_now:
		_land_left[String(realms[i]["key"])] = _t
	if i == _rm_now or bool(realms[i]["tiny"]):
		return
	var first := _rm_now < 0
	_rm_now = i
	var r := realms[i]
	var seen := surf_found.has(String(r["key"]))
	if not seen:
		surf_found.append(String(r["key"]))
	if first and i == 0:   # начало игры и так полно слов
		return
	_land_say(String(r["name"]), int(r["lvl"]), String(r["key"]), _rm_clear_done(r))
	if not seen and _wdef().discover_xp > 0 and i != 0:
		_gain_xp(_wdef().discover_xp * 2, "land", String(r["name"]), _rmd().big_title)   # имя и так крупно на экране

# правка файла на ходу: сила, логова и имена — сразу, и у стай, которые ещё не проснулись
func _rm_hot(delta: float) -> void:
	if not OS.has_feature("editor"):
		return
	_rm_hot_t += delta
	if _rm_hot_t < 1.0:
		return
	_rm_hot_t = 0.0
	var md := FileWatch.md5(RM_FILE)
	var defs: Array = Array(FileWatch.files(RM_DIR))
	for f: String in defs:
		md += FileWatch.md5(RM_DIR + f)
	if _rm_md != "" and md != _rm_md:
		Game.reread(RM_FILE)
		for f: String in defs:
			Game.reread(RM_DIR + f)
		_rm_d = null
		if surface:
			_rm_levels()
			_rm_names()
			for q: Vector2i in _packs:
				for rec: Dictionary in _packs[q]:
					if not rec.has("glade") and not rec.has("guard"):
						rec["lvl"] = _land_level(_cell_of(rec["at"]))
			_glade_build()
			_packs_tick(0.0, true)
	_rm_md = md

# ───── КАРТА ─────

func _rm_map(origin: Vector2, cell_px: float, clip: Rect2) -> void:
	if not surface or not _rm_on() or not _rmd().map_names:
		return
	var f := ThemeDB.fallback_font
	var px := CFG.map_label_size + 4
	var busy: Array[Rect2] = []
	for sp: Array in get("_map_spots"):   # значки и подписи мест не закрывать
		busy.append(Rect2((sp[0] as Vector2) - Vector2.ONE * 11.0, Vector2.ONE * 22.0))
		if String(sp[1]) in ["village", "wtower", "shelter", "captured", "castle", "keep", "great_tree", "chapel", "cliff", "ravine"] and String(sp[2]) != "":
			busy.append(call("_map_word", sp[0], 8.0, String(sp[2]), clip))
	var known := {}   # где был и что рядом: чтобы было видно, куда идти дальше
	for r: Dictionary in realms:
		if surf_found.has(String(r["key"])):
			known[r["i"]] = true
			for o: Dictionary in _rm_near(r):
				known[o["i"]] = true
	for r: Dictionary in realms:   # от дома наружу: ближние важнее
		if bool(r["tiny"]):
			continue
		var mid: Vector2 = r["mid"]
		if explored[_idx(int(mid.x), int(mid.y))] == 0 and not known.has(r["i"]):
			continue
		var done := _rm_clear_done(r)
		var t := ("✓ " if done else "") + tr(String(r["name"]))
		var sz := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		var p := Vector2.INF
		for k: float in [0.0, -1.0, 1.0, -2.0, 2.0, -3.0, 3.0]:   # занято — чуть выше или ниже
			var q := origin + mid * cell_px + Vector2(-sz.x * 0.5, (k - 0.5) * sz.y)
			q.x = clampf(q.x, clip.position.x + 34.0, clip.end.x - sz.x - 34.0)
			var box := Rect2(q, sz)
			if clip.encloses(box) and not busy.any(func(b: Rect2) -> bool: return b.intersects(box)):
				p = q
				busy.append(box)
				break
		if p == Vector2.INF:
			continue
		overlay.draw_string_outline(f, p + Vector2(0, float(px)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0.1, 0.07, 0.05, 0.85))
		call("_txt", p, t, px, Color(0.75, 0.95, 0.8, 0.8) if done else _lvl_color(int(r["lvl"])))
