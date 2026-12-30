extends "res://scripts/dungeon/12n4f_friend_gifts.gd"
# НАСЕЛЁННЫЕ ПОЛЯНЫ: просторные места с разными стаями и хозяином-боссом, большей частью прямо на дорогах между деревнями и приютами.
# Настройки — config/glades.tres (GladesDef), кто живёт — config/glades/*.tres (GladeDef).
# Стаи лежат там же, где все остальные (_packs, 07f_surface.gd), с полем "glade": голубая дорога такие не обходит (12f_way.gd).
# Хозяин — отдельная стая из одного, с полем "gboss". Побеждённый — в poi_done, ключ "gl:x,y".
# Клетки хранятся в мире (sv["ways"]), как и приюты: поляна не переезжает.

const GLADE_FILE := "res://config/glades.tres"
const GLADE_DIR := "res://config/glades/"
const GLADE_NEAR: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const GLADE_MIN := 0.62          # какая доля поляны должна быть свободной

var mob_glades: Array = []           # {cell, pos, r, def, lvl, key, in}
var _glade_d: GladesDef
var _glade_off: Array = []       # обычные стаи, которым выпало стоять на поляне: [квадрат, стая]
var _glade_t := 0.0
var _glade_hot_t := 0.0
var _glade_md: Dictionary = {}

func _gl() -> GladesDef:
	if _glade_d == null:
		_glade_d = load(GLADE_FILE) as GladesDef if ResourceLoader.exists(GLADE_FILE) else GladesDef.new()
	return _glade_d

# ───── РАССТАНОВКА ─────

# приюты и почта уже стоят, пешие дороги известны
func _surf_car_spawn() -> void:
	mob_glades = []    # стаи прежнего мира уже убраны
	_glade_off = []
	super()
	_glade_build()

func _glade_build() -> void:
	_glade_clear()
	var d := _gl()
	var kinds := _dir_res(GLADE_DIR).filter(func(r: Resource) -> bool: return r is GladeDef and (r as GladeDef).enabled and (r as GladeDef).often > 0.0)
	if not d.enabled or d.count <= 0 or kinds.is_empty():
		return
	var n := maxi(1, int(round(float(d.count) * _big_k())))
	var r := int(ceil(d.radius / CELL))
	var ok := func(c: Vector2i) -> bool: return c.x > r + 3 and c.y > r + 3 and c.x < MAP_W - r - 4 and c.y < MAP_H - r - 4 and _glade_room(c, r) > 0.0
	var cells := _ways_get("glades%s" % [[d.radius, d.gap, d.from_start, d.on_way]], n, ok, func() -> Array: return _glade_cells(n, r))
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a - village_cell).length_squared() < Vector2(b - village_cell).length_squared())
	var last: Array = []
	for c: Vector2i in cells:
		Loading.tick()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([c, int(surf_loc.get("seed", 1)), "glade"])
		var def := _glade_kind(c, kinds, last, rng)
		if def == null:
			continue
		last.append(def)
		if last.size() > 2:
			last.pop_front()
		_glade_put(c, def, rng)
	_glade_ways()
	print("Населённые поляны: ", mob_glades.size())

func _glade_clear() -> void:
	for q: Vector2i in _packs:
		_packs[q] = (_packs[q] as Array).filter(func(rec: Dictionary) -> bool: return not rec.has("glade"))
	for list: Array in [_packs_live, _packs_q]:
		for i in range(list.size() - 1, -1, -1):
			if (list[i] as Dictionary).has("glade"):
				for e: Dictionary in list[i]["live"]:
					if is_instance_valid(e["node"]):
						(e["node"] as Node).queue_free()
					e["hid"] = true
				list.remove_at(i)
	if not mob_glades.is_empty():
		for i in range(enemies.size() - 1, -1, -1):
			if (enemies[i] as Dictionary).has("hid"):
				if is_same(lock_e, enemies[i]):
					lock_e = {}
				if is_same(focus_enemy, enemies[i]):
					focus_enemy = {}
				enemies.remove_at(i)
	for i in range(surf_marks.size() - 1, -1, -1):
		if String(surf_marks[i]["kind"]) == "glade":
			surf_marks.remove_at(i)
	for o: Array in _glade_off:
		if not _packs.has(o[0]):
			_packs[o[0]] = []
		(_packs[o[0]] as Array).append(o[1])
	_glade_off = []
	mob_glades = []

# дороги считались без полян: забыть и посчитать заново, стражу и тишину — тоже
func _glade_ways() -> void:
	_dry_keep.clear()
	_dry_grid.clear()
	_way_to = Vector2i(-1, -1)   # дорога нынешнего груза — тоже заново
	if _dlv_on() and not cargo.is_empty():
		_guards_set()
		if _dlv().way_dry and _dlv_quiet():
			_dry_hush(_dry_way(_cell_of(player.global_position) if scr == "play" else start_cell, _dlv_cell(cargo)), _dlv().quiet_m)

# насколько здесь просторно: 0 — тесно, круто или мокро, 1 — ровно и пусто
func _glade_room(c: Vector2i, r: int) -> float:
	var n := 0
	var ok := 0
	var lo := INF
	var hi := -INF
	for y in range(-r, r + 1, 3):
		for x in range(-r, r + 1, 3):
			if x * x + y * y > r * r:
				continue
			var q := c + Vector2i(x, y)
			n += 1
			if not _find_free(q) and surf_road[_idx(q.x, q.y)] == 0:
				continue
			ok += 1
			lo = minf(lo, _fh(q))
			hi = maxf(hi, _fh(q))
	var free := float(ok) / float(maxi(1, n))
	if free < GLADE_MIN or hi - lo > 8.0:
		return 0.0
	return clampf(free - (hi - lo) * 0.05, 0.01, 1.0)

func _glade_cells(need: int, r: int) -> Array:
	var d := _gl()
	var out: Array = []
	var start := wild_cell if wild_cell.x >= 0 else village_cell
	var home := maxf(_home_far(_wdef().places_home), minf(d.from_start, float(MAP_W) * CELL * 0.22))
	var gap := d.gap / CELL
	var taken: Array = []   # [клетка, на сколько клеток не подходить]
	for m: Dictionary in surf_marks:
		match String(m["kind"]):
			"boss":   # побеждённый с карты исчезает
				pass
			"find", "chest":
				taken.append([m["cell"], 6.0])
			_:
				taken.append([m["cell"], float(r) + float(m.get("radius", 5)) + 4.0])
	for vz: Dictionary in surf_villages:
		taken.append([vz["cell"], float(r) + float(_wdef().village_radius) + 12.0])
	var fits := func(c: Vector2i) -> bool:
		if c.x < r + 5 or c.y < r + 5 or c.x > MAP_W - r - 6 or c.y > MAP_H - r - 6 or Vector2(c - start).length() * CELL < home or not _home_ok(c, home):
			return false
		if _highway_dist(c) * CELL < d.radius + 10.0 or _surf_biome_at(c) == _coast_biome():
			return false
		return _surf_far(c, out, gap) and taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= float(t[1]))
	var big: Array = get("glades") if get("glades") is Array else []   # большие ровные луга рельефа (07f6_fable.gd): x, y, радиус в клетках
	if d.on_way > 0.0:
		var lim := maxi(1, int(round(float(need) * d.on_way)))
		for p: Array in _glade_legs():
			if out.size() >= lim:
				break
			Loading.tick()
			var way := _dry_way(p[0], p[1])
			var best := Vector2i(-1, -1)
			var bs := 0.0
			for o: Vector2i in out:   # на этой дороге поляна уже есть
				if way.any(func(c: Vector2i) -> bool: return Vector2(c - o).length() < float(r) * 0.6):
					bs = INF
					break
			if bs > 0.0:
				continue
			for i in range(0, way.size(), 4):
				for o: Vector2i in GLADE_NEAR:   # середина — на дороге или чуть в стороне: дорога всё равно идёт через поляну
					var c := way[i] + o * (r / 2)
					if not fits.call(c):
						continue
					var s := _glade_room(c, r)
					if s > 0.0 and _glade_big(c, big):
						s += 0.3
					if s > bs:
						bs = s
						best = c
			if best.x >= 0:
				out.append(best)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(surf_loc.get("seed", 1)), "glade_cells"])
	var good: Array = []
	for t in 500 * maxi(1, int(_big_k() * _big_k())):
		var c := Vector2i(rng.randi_range(r + 5, MAP_W - r - 6), rng.randi_range(r + 5, MAP_H - r - 6))
		if not _find_free(c) or not fits.call(c):
			continue
		if t % 64 == 0:
			Loading.tick()
		var s := _glade_room(c, r)
		if s > 0.0:
			good.append([s + (0.5 if _glade_big(c, big) else 0.0), c])
	for b: Vector3 in big:
		var c := Vector2i(int(b.x), int(b.y))
		if fits.call(c) and _glade_room(c, r) > 0.0:
			good.append([2.0, c])   # середина луга — лучшее место
	good.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for g: Array in good:
		if out.size() >= need:
			break
		if fits.call(g[1]):
			out.append(g[1])
	return out

func _glade_big(c: Vector2i, big: Array) -> bool:
	return big.any(func(b: Vector3) -> bool: return Vector2(c.x - b.x, c.y - b.y).length() < b.z)

# дороги, по которым ходят: от каждого места к трём ближайшим. Сначала — те, что ближе к дому: по ним пойдут раньше
func _glade_legs() -> Array:
	var at: Array[Vector2i] = [village_cell]
	for vz: Dictionary in surf_villages:
		at.append(vz["cell"])
	for s: Dictionary in shelters:
		at.append(s["cell"])
	if wild_cell.x >= 0:
		at.append(wild_cell)
	if not _dlv_on():
		_dry_fill()   # без доставки пешие дороги никто не считал
		for m: Dictionary in surf_marks:
			if String(m["kind"]) in ["captured", "tower", "cave"]:
				at.append(m["cell"])
	var seen := {}
	var out: Array = []
	for a in at:
		var by := at.filter(func(b: Vector2i) -> bool: return b != a and Vector2(b - a).length() * CELL > 120.0)
		by.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return Vector2(x - a).length_squared() < Vector2(y - a).length_squared())
		for b: Vector2i in by.slice(0, 3):
			var key := [a, b] if a < b else [b, a]
			if not seen.has(key):
				seen[key] = true
				out.append(key)
	var off := func(p: Array) -> float: return Vector2(((p[0] as Vector2i) + (p[1] as Vector2i)) / 2 - village_cell).length()
	out.sort_custom(func(p: Array, q: Array) -> bool: return off.call(p) < off.call(q))
	return out

func _glade_kind(c: Vector2i, kinds: Array, last: Array, rng: RandomNumberGenerator) -> GladeDef:
	var b := _surf_biome_at(c)
	var lv := _land_level(c)
	var own: bool = _sb_patch.has(b) or b == _coast_biome()
	var fit := kinds.filter(func(k: GladeDef) -> bool:
		if lv < k.from_level or (k.to_level > 0 and lv > k.to_level):
			return false
		return k.biomes.has(b.id) if not k.biomes.is_empty() else not own)
	var fresh := fit.filter(func(k: GladeDef) -> bool: return not last.has(k))   # соседние поляны — разные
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

func _glade_put(c: Vector2i, def: GladeDef, rng: RandomNumberGenerator) -> void:
	var d := _gl()
	var mobs := def.mobs.filter(func(k: String) -> bool: return Game.enemy_defs.has(k))
	if mobs.size() < def.mobs.size():
		push_warning("Поляна «%s»: в mobs есть враг, которого нет в config/enemies" % def.title)
	var boss := def.boss if d.bosses else ""
	if boss != "" and not Game.enemy_defs.has(boss):
		push_warning("Поляна «%s»: босса «%s» нет в config/enemies" % [def.title, boss])
		boss = ""
	var key := "gl:" + _poi_key(c)
	var g := {"cell": c, "pos": _cc(c), "r": d.radius, "def": def, "lvl": _land_level(c) + d.level_add, "key": key, "in": false,
		"boss": (def.boss_title if def.boss_title != "" else _enemy_title(boss)) if boss != "" else ""}
	mob_glades.append(g)
	surf_marks.append({"cell": c, "kind": "glade", "always": d.on_map, "radius": int(d.radius / CELL), "poi": key, "glade": g})
	# обычные стаи уходят: здесь живут свои
	for q: Vector2i in _packs:
		for i in range((_packs[q] as Array).size() - 1, -1, -1):
			var rec: Dictionary = _packs[q][i]
			if not rec.has("on") and not rec.has("guard") and not rec.has("glade") and Vector2((rec["at"] as Vector3).x - g["pos"].x, (rec["at"] as Vector3).z - g["pos"].z).length() < d.radius + 4.0:
				_glade_off.append([q, rec])
				(_packs[q] as Array).remove_at(i)
	var spots: Array[Vector3] = []
	if boss != "" and (d.boss_back or not poi_done.has(key)):
		var p := _glade_spot(g, rng, 0.1, 0.4, spots)   # хозяин — почти посередине
		if p == Vector3.INF:
			p = g["pos"]
		spots.append(p)
		_glade_pack(g, [[p, boss, false, 1.0]], p, true)
	if mobs.is_empty():
		return
	var k0 := rng.randi() % mobs.size()
	for i in int(round(float(rng.randi_range(mini(def.groups.x, def.groups.y), maxi(def.groups.x, def.groups.y))) * d.mobs_k)):
		var p := _glade_spot(g, rng, 0.3, 0.95, spots)
		if p == Vector3.INF:
			continue
		spots.append(p)
		var kind: String = mobs[(k0 + i) % mobs.size()]   # по кругу: рядом всегда кто-то другой
		var elite := rng.randf() < def.elite
		var ms: Array = []
		var most := (Game.enemy_defs[kind] as EnemyDef).field_max
		for m in rng.randi_range(mini(def.group_size.x, def.group_size.y), maxi(def.group_size.x, def.group_size.y)):
			var q := p + Vector3(rng.randf_range(-2.4, 2.4), 0, rng.randf_range(-2.4, 2.4))
			if most > 0 and m >= most:
				break
			ms.append([q if _find_free(_cell_of(q)) else p, kind, elite and m == 0, 1.0])
		_glade_pack(g, ms, p, false)

func _glade_pack(g: Dictionary, ms: Array, at: Vector3, boss: bool) -> void:
	var rec := {"at": at, "lvl": maxi(1, int(g["lvl"]) + (_gl().boss_level if boss else 0)), "m": ms, "live": [], "glade": g}
	if boss:
		rec["gboss"] = true
		rec["out"] = maxf(PACK_OUT, _gl().boss_see + 40.0)
	var q := _pack_key(at)
	if not _packs.has(q):
		_packs[q] = []
	(_packs[q] as Array).append(rec)

# свободная точка на доле радиуса от a до b, не ближе 8 м к другим
func _glade_spot(g: Dictionary, rng: RandomNumberGenerator, a: float, b: float, off: Array[Vector3]) -> Vector3:
	for t in 40:
		var p := (g["pos"] as Vector3) + Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf() * TAU) * float(g["r"]) * sqrt(rng.randf_range(a * a, b * b))
		var c := _cell_of(p)
		if _find_free(c) and absf(_fh(c) - _fh(g["cell"])) < 9.0 and off.all(func(o: Vector3) -> bool: return Vector2(o.x - p.x, o.z - p.z).length() > 8.0):
			return p
	return Vector3.INF

# ───── ЖИЗНЬ ─────

# враг поляны появился (07f_surface.gd, _pack_wake)
func _glade_born(rec: Dictionary, e: Dictionary) -> void:
	var d := _gl()
	if not rec.has("gboss"):
		e["see"] = d.mobs_see
		return
	var g: Dictionary = rec["glade"]
	var def: GladeDef = g["def"]
	e["gboss"] = g
	e["see"] = d.boss_see
	e["hp"] = float(e["hp"]) * def.boss_hp
	e["max_hp"] = float(e["max_hp"]) * def.boss_hp
	e["dmg"] = float(e["dmg"]) * def.boss_dmg
	e["xp"] = int(float(e["xp"]) * def.boss_xp)
	e["gold"] = int(float(e["gold"]) * def.boss_gold)
	e["name"] = "★ " + String(g["boss"])
	(e["node"] as Node3D).scale = Vector3.ONE * def.boss_scale
	e["h"] = float(e["h"]) * def.boss_scale   # стрелы и захват цели — по росту
	e["rad"] = clampf(float(e["rad"]) * def.boss_scale * 0.7, float(e["rad"]), 1.3)   # в тело не войти, но между деревьями пролезет
	e["reach"] = float(e["reach"]) + float(e["rad"]) * 0.6
	e["poise"] = maxf(float(e["poise"]), 0.8)

func _glade_boss_down(e: Dictionary) -> void:
	var g: Dictionary = e["gboss"]
	var d := _gl()
	if not d.boss_back:
		_poi_opened(String(g["key"]))
	var pos := (e["node"] as Node3D).global_position
	_drop_gold(pos, 30 + int(e.get("lvl", 1)) * 12)
	for k in d.boss_loot:
		_drop_item(pos + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2)), _make_item(["weapon", "body", "head", "shield", "ring", "amulet"][randi() % 6], 3))
	if d.boss_text != "":
		_title(d.boss_text.replace("{boss}", String(g["boss"])).replace("{glade}", (g["def"] as GladeDef).title), 5.0)
	_hero_save()

# жив ли хозяин поляны
func _glade_boss_alive(g: Dictionary) -> bool:
	return String(g["boss"]) != "" and (_gl().boss_back or not poi_done.has(String(g["key"])))

# тихая ли сейчас дорога через поляны: первые доставки (12f_way.gd)
func _glade_calm() -> bool:
	return dlv_n < _gl().calm_first

# поляна, на которой лежит точка ({} — никакой). Для тех, кто расставляет своё в мире
func _glade_at(p: Vector3) -> Dictionary:
	for g: Dictionary in mob_glades:
		if Vector2(g["pos"].x - p.x, g["pos"].z - p.z).length() < float(g["r"]):
			return g
	return {}

func _car_frame(delta: float) -> void:
	super(delta)
	if not surface or scr != "play":
		return
	_glade_hot_t += delta
	if _glade_hot_t > 1.0:
		_glade_hot_t = 0.0
		_glade_hot()
	_glade_t -= delta
	if _glade_t > 0.0:
		return
	_glade_t = 0.5
	var d := _gl()
	var pp := player.global_position
	for g: Dictionary in mob_glades:
		var far := Vector2(g["pos"].x - pp.x, g["pos"].z - pp.z).length()
		if far < d.boss_see + float(g["r"]):   # хозяина видно издалека: появляется раньше обычных стай
			for x in range(-1, 2):
				for y in range(-1, 2):
					for rec: Dictionary in _packs.get(_pack_key(g["pos"]) + Vector2i(x, y), []):
						if rec.has("gboss") and not rec.has("on") and not rec.has("quiet") and not (rec["m"] as Array).is_empty() \
								and Vector2((rec["at"] as Vector3).x - pp.x, (rec["at"] as Vector3).z - pp.z).length() < d.boss_see:
							rec["on"] = true
							_packs_q.append(rec)
		if far < float(g["r"]) + 6.0:
			if not bool(g["in"]):
				g["in"] = true
				if d.title_on:
					_title(_glade_words(g), 3.0)
		elif far > float(g["r"]) + 60.0:
			g["in"] = false

func _glade_words(g: Dictionary) -> String:
	var t := (g["def"] as GladeDef).title
	return "%s\nХозяин: %s" % [t, g["boss"]] if _glade_boss_alive(g) else t

# ───── ПРАВКА НА ХОДУ ─────

func _glade_hot() -> void:
	if not OS.has_feature("editor"):
		return
	var md := {}
	for f: String in [GLADE_FILE] + Game._list_res(GLADE_DIR.trim_suffix("/")):
		if FileAccess.file_exists(f):
			md[f] = FileAccess.get_md5(f)
	if not _glade_md.is_empty() and md != _glade_md and try_biome == null:
		for f: String in md:
			if md[f] != _glade_md.get(f, ""):
				Game.reread(f)
		_glade_d = null
		_glade_build()
		_packs_tick(0.0, true)
		_log("Населённые поляны: новые настройки", Color(1.0, 0.85, 0.6))
	_glade_md = md

# в бестиарии: на каких полянах водится (12n3_beasts.gd)
func _beast_home(d: EnemyDef) -> String:
	var out := super(d)
	if not _gl().enabled:
		return out
	for k: Resource in _dir_res(GLADE_DIR):
		if k is GladeDef and (k as GladeDef).enabled and (k as GladeDef).often > 0.0 and (k as GladeDef).mobs.has(d.id):
			out += (", " if out != "" else "") + (k as GladeDef).title
	return out
