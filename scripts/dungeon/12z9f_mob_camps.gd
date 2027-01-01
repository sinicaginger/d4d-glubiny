extends "res://scripts/dungeon/12z9e_yard.gd"
# ЛАГЕРЯ (config/mob_camps.tres, MobCampsDef): несколько обычных врагов вместе стерегут сундук. Построек нет.
# Встают последними на готовый мир: от них ничего не сдвигается. Места помнит sv["mob_camps"]. Охрана — обычная стая в _packs с полем "camp":
# появляется, прячется и возвращается как все, но побеждённая целиком больше не приходит.
# Сундуки, что просто лежали в поле (12s3_loot.gd, more_chests), при лагерях убираются: из мира, а не из списка sv["loot"].

const CAMPS_FILE := "res://config/mob_camps.tres"
const CAMP_WON := "won:"           # + ключ сундука в poi_done: охрана побеждена, сундук открывается

var mob_camps: Array[Dictionary] = []   # {cell, key, it — сундук, rec — стая, won, near}
var _camps_d: MobCampsDef = null
var _camps_md := ""
var _camps_t := 0.0
var _camps_hot_t := 0.0
var _camps_lone: Array = []        # убранные сундуки: [клетка, какой]. Вернутся, если снять галочку

func _campd() -> MobCampsDef:
	if _camps_d == null:
		_camps_d = load(CAMPS_FILE) as MobCampsDef if ResourceLoader.exists(CAMPS_FILE) else null
		if _camps_d == null:
			_camps_d = MobCampsDef.new()
			_camps_d.enabled = false
	return _camps_d

func _surf_car_spawn() -> void:   # после всех
	super()
	mob_camps.clear()   # узлы ушли вместе с прошлым миром
	_camps_lone.clear()
	_camps_build()

# ───── ГДЕ СТОЯТ ─────

func _camp_start() -> Vector2i:
	return wild_cell if wild_cell.x >= 0 else village_cell

# кто здесь может стеречь: враги с полей биома и те, кто записан в нём для лагерей
func _camp_pool(c: Vector2i) -> Array[String]:
	var b := _surf_biome_at(c)
	var out := _mobs_of(b)
	for k: String in b.camp_kinds:
		if not out.has(k) and Game.enemy_defs.has(k) and (Game.enemy_defs[k] as EnemyDef).enabled:
			out.append(k)
	return out

# ровно и пусто на wide метров вокруг
func _camp_even(c: Vector2i) -> bool:
	var o := _cc(c)
	var h := _surf_raw(o.x, o.z)
	var bad := 0
	for k in 12:
		var v := Vector2.from_angle(TAU * k / 12.0)
		for q: float in [2.0, _campd().wide + 1.0]:
			var p := o + Vector3(v.x, 0, v.y) * q
			if absf(_surf_raw(p.x, p.z) - h) > 1.6:
				return false
			bad += 0 if _find_free(_cell_of(p)) else 1
	return bad <= 4 and not _on_road(o, _campd().road_gap) and not _edge_near(o, _campd().wide)

func _camp_find() -> Array:
	var d := _campd()
	var start := _camp_start()
	var taken: Array = (_busy_cells() + [village_cell]).map(func(c: Vector2i) -> Array: return [c, 18.0])
	for h: Variant in _dom_saved():   # и не под окнами у построенного дома
		if h is Dictionary and h.has("cell"):
			taken.append([Vector2i(int(h["cell"][0]), int(h["cell"][1])), 24.0])
	for m: Dictionary in surf_marks:
		taken.append([m["cell"], 8.0 if m.has("find") or String(m["kind"]) in ["vein", "grot"] else float(m.get("radius", 5)) + 9.0])
	for it: Dictionary in interacts:
		if String(it["kind"]) in ["npc", "post", "cargo"]:
			taken.append([_cell_of(it["pos"]), 12.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("mob camps") + int(surf_loc.get("seed", 1))
	var spots: Array = []   # [жребий, клетка]: место повыше выпадает чаще, его видно издалека
	for y in range(10, MAP_H - 10, 4):
		Loading.tick()
		for x in range(10, MAP_W - 10, 4):
			var c := Vector2i(x, y)
			var luck := rng.randf()
			if not _find_free(c) or _valley_floor(c) or Vector2(c - start).length() * CELL < d.near_from.x \
					or not taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= float(t[1])):
				continue
			var around := 0.0
			for s: Vector2i in [Vector2i(10, 0), Vector2i(-10, 0), Vector2i(0, 10), Vector2i(0, -10)]:
				var q := c + s
				around += _fh(q) * 0.25 if q.x > 0 and q.y > 0 and q.x < MAP_W and q.y < MAP_H else _fh(c) * 0.25
			spots.append([luck + clampf(_fh(c) - around, -2.0, 2.0) * 0.3, c])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var used: Array[Vector2i] = []
	if d.guard_hills:   # холмы уже заняты: новые лагеря — поодаль от них
		for it: Dictionary in interacts:
			if _camp_own(it):
				used.append(_cell_of(it["pos"]))
	var out := []
	for part: Array in [[true, d.near], [false, roundi(d.per_km * float(MAP_W * MAP_H) * CELL * CELL * 1e-6)]]:
		var n := 0
		for s: Array in spots:
			if n >= int(part[1]):
				break
			var c: Vector2i = s[1]
			if (Vector2(c - start).length() * CELL <= d.near_from.y) != bool(part[0]):
				continue
			if not _surf_far(c, used, (minf(d.gap, 80.0) if part[0] else d.gap) / CELL) or _camp_pool(c).is_empty() or not _camp_even(c) or _packs_near(_cc(c), 14.0):
				continue
			used.append(c)
			out.append([c.x, c.y])
			n += 1
	return out

# ───── СУНДУКИ, КОТОРЫЕ УЖЕ СТОЯТ ─────

func _camp_lone_keys() -> Dictionary:
	var out := {}
	for e: Array in (sv.get("loot", {}) as Dictionary).get("at", []):
		out["%d,%d" % [int(e[0]), int(e[1])]] = true
	return out

# сундук на холме или у старта: до него можно дойти, и никто его пока не стережёт
func _camp_own(it: Dictionary) -> bool:
	if String(it.get("kind", "")) != "chest" or not it.has("poi") or bool(it.get("open", false)) or it.has("camp") or it.get("mimic") != null:
		return false
	var key := String(it["poi"])
	if key.split(",").size() != 2 or not key.split(",")[0].is_valid_int() or _camp_lone_keys().has(key):
		return false   # у островов, загадок и пещерок ключи свои
	var c := _cell_of(it["pos"])
	return _reach(c) and not surf_marks.any(func(m: Dictionary) -> bool: return String(m["kind"]) == "ruin" and Vector2((m["cell"] as Vector2i) - c).length() < 5.0)

func _camp_drop_chest(it: Dictionary) -> void:
	if is_instance_valid(it.get("node")):
		(it["node"] as Node).queue_free()
	surf_props.erase(_cell_of(it["pos"]))
	it["used"] = true
	if is_same(cur_interact, it):
		cur_interact = {}

func _camps_take_lone() -> void:
	var lone := _camp_lone_keys()
	interacts = interacts.filter(func(it: Dictionary) -> bool:
		if String(it.get("kind", "")) != "chest" or bool(it.get("open", false)) or not lone.has(String(it.get("poi", ""))):
			return true
		var a := String(it["poi"]).split(",")
		_camps_lone.append([Vector2i(int(a[0]), int(a[1])), int(it.get("grow_q", it["quality"]))])
		_camp_drop_chest(it)
		return false)

# ───── ПОСТРОЙКА ─────

func _camps_clear() -> void:
	for m: Dictionary in mob_camps:
		(m["it"] as Dictionary).erase("camp")
		if bool(m["ours"]) and not bool(m["it"]["open"]):
			_camp_drop_chest(m["it"])
	interacts = interacts.filter(func(it: Dictionary) -> bool: return String(it.get("kind", "")) != "chest" or not bool(it.get("used", false)))
	mob_camps.clear()
	for q: Vector2i in _packs:
		_packs[q] = (_packs[q] as Array).filter(func(rec: Dictionary) -> bool: return not rec.has("camp"))
	var gone := false
	for list: Array in [_packs_live, _packs_q]:
		for i in range(list.size() - 1, -1, -1):
			if (list[i] as Dictionary).has("camp"):
				for e: Dictionary in list[i]["live"]:
					if is_instance_valid(e["node"]):
						(e["node"] as Node).queue_free()
					e["hid"] = true
					gone = true
				list.remove_at(i)
	if gone:
		for i in range(enemies.size() - 1, -1, -1):
			if (enemies[i] as Dictionary).has("hid"):
				if is_same(lock_e, enemies[i]):
					_lock_clear()
				if is_same(focus_enemy, enemies[i]):
					focus_enemy = {}
				enemies.remove_at(i)
	for a: Array in _camps_lone:
		if _surf_free3(a[0], 2.0):
			_poi_chest(a[0], a[1])
	_camps_lone.clear()

func _camps_build() -> void:
	_camps_clear()
	_camps_md = FileAccess.get_md5(CAMPS_FILE) if FileAccess.file_exists(CAMPS_FILE) else ""
	var d := _campd()
	if not d.enabled or Game.nature_only() or try_biome != null or not surface:
		_hg_chests()
		_lit_grass()
		return
	var t0 := Time.get_ticks_msec()
	if d.no_lone:
		_camps_take_lone()
	var key := str([MAP_W, d.near, d.near_from, d.per_km, d.gap, d.road_gap, d.guard_hills, d.wide])
	var s: Dictionary = sv.get("mob_camps", {})
	if String(s.get("key", "")) != key:
		s = {"key": key, "at": _camp_find()}
		sv["mob_camps"] = s
	if d.guard_hills:
		for it: Dictionary in interacts.filter(_camp_own):
			_camp_put(_cell_of(it["pos"]), it, false)
	for a: Array in s["at"]:
		Loading.tick()
		var c := Vector2i(int(a[0]), int(a[1]))
		if poi_done.has(_poi_key(c)) or surf_props.has(c):
			continue   # сундук уже забрали, или здесь что-то построили
		var n := interacts.size()
		var far := minf(1.0, Vector2(c - village_cell).length() / (float(MAP_W) * 0.5))
		var luck := float(posmod(hash([c, "camp chest"]), 1000)) * 0.001
		_poi_chest(c, 2 if luck < lerpf(d.gold_near, d.gold_far, far) else 1)
		if interacts.size() > n:
			_camp_put(c, interacts[-1], true)
	_hg_chests()   # семена грёз прячутся в сундуках, которые остались
	_lit_grass()
	print("Лагеря: %d, одиноких сундуков убрано %d, %d мс" % [mob_camps.size(), _camps_lone.size(), Time.get_ticks_msec() - t0])

func _camp_put(c: Vector2i, it: Dictionary, ours: bool) -> void:
	var d := _campd()
	var pool := _camp_pool(c)
	var key := String(it["poi"])
	var m := {"cell": c, "key": key, "it": it, "ours": ours, "rec": {}, "won": poi_done.has(CAMP_WON + key) or not _wdef().on_packs}
	if pool.is_empty() and not ours:
		return   # здесь никто не водится: пусть лежит
	if int(it["quality"]) < 1:
		it["quality"] = 1
	it["camp"] = m
	mob_camps.append(m)
	if bool(m["won"]):
		return
	var o: Vector3 = _cc(c)
	var near := Vector2(c - _camp_start()).length() * CELL <= maxf(d.near_from.y, _esd().radius if _esd().enabled else 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([c, "camp mobs", int(surf_loc.get("seed", 1))])
	var many := d.mobs_near if near else d.mobs
	var need := rng.randi_range(mini(many.x, many.y), maxi(many.x, many.y))
	var ms: Array = []
	var k0 := rng.randi() % pool.size()
	var turn := rng.randf() * TAU
	var h := _fh(c)
	for i in need:
		# по кругу у сундука; занято или обрыв — чуть дальше или ближе
		for t in 14:
			var v := Vector2.from_angle(turn + TAU * float(i) / float(need) + rng.randf_range(-0.35, 0.35) * float(1 + t / 5)) * d.wide * rng.randf_range(0.5, 1.0)
			var p := o + Vector3(v.x, 0, v.y)
			var q := _cell_of(p)
			if v.length() < 1.6 or not _find_free(q) or absf(_fh(q) - h) > 2.0 \
					or ms.any(func(x: Array) -> bool: return Vector2((x[0] as Vector3).x - p.x, (x[0] as Vector3).z - p.z).length() < 1.3):
				continue
			p.y = _fh(q)
			ms.append([p, _camp_kind(pool, k0 + i, ms), false, 1.0])
			break
	if ms.is_empty():
		m["won"] = true   # на макушке некуда встать даже одному
		return
	if d.leader and not near:
		ms[0][2] = true
	var rec := {"at": o, "lvl": _land_level(c), "m": ms, "live": [], "camp": m}
	m["rec"] = rec
	var k := _pack_key(o)
	if not _packs.has(k):
		_packs[k] = []
	(_packs[k] as Array).append(rec)

# следующий по кругу. Тех, кому тесно вместе (слизни делятся: EnemyDef field_max), — не больше их числа, пока есть кем заменить
func _camp_kind(pool: Array[String], i: int, ms: Array) -> String:
	for t in pool.size():
		var k := pool[(i + t) % pool.size()]
		var most := (Game.enemy_defs[k] as EnemyDef).field_max
		if most <= 0 or ms.filter(func(x: Array) -> bool: return x[1] == k).size() < most:
			return k
	return pool[i % pool.size()]

# под сундуком трава примята
func _lit_grass() -> void:
	if _lit_grass0 == null or mob_camps.is_empty():
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	for m: Dictionary in mob_camps:
		var p: Vector3 = m["it"]["pos"]
		_lit_press(_lit_grass0, Vector2(p.x, p.z), maxf(0.6, _ltc().chest_size * 0.7))
	super()
	_lit_grass0 = was

# ───── ОХРАНА ─────

func _pack_wake(rec: Dictionary) -> bool:
	var done := super(rec)
	if rec.has("camp"):
		for e: Dictionary in rec["live"]:
			e["camp"] = rec["camp"]
	return done

# сколько ещё стережёт. Приручённого в списке врагов уже нет
func _camp_left(m: Dictionary) -> int:
	var rec: Dictionary = m["rec"]
	if rec.is_empty():
		return 0
	if not rec.has("on"):
		return (rec["m"] as Array).size()
	var n := 0 if (rec["live"] as Array).size() > 0 and not rec.has("next") else maxi(0, (rec["m"] as Array).size() - int(rec.get("next", 0)))
	for e: Dictionary in enemies + _nt_gone:   # спрятанные на страшную ночь вернутся на рассвете
		if e.has("camp") and is_same(e["camp"], m) and float(e["hp"]) > 0.0:
			n += 1
	return n

func _camp_shut(it: Dictionary) -> bool:
	return it.has("camp") and _campd().locked and not bool(it["camp"]["won"])

func _camp_win(m: Dictionary) -> void:
	m["won"] = true
	m["rec"]["m0"] = []   # после гибели героя и со временем они не вернутся
	_poi_opened(CAMP_WON + String(m["key"]))
	var it: Dictionary = m["it"]
	if not bool(it["open"]) and _campd().locked:
		Audio.play("chest", it["pos"], -4.0, 1.4)
		_burst((it["pos"] as Vector3) + Vector3(0, 0.5, 0), Color(1.0, 0.85, 0.4), 10, 2.0)
	_hero_save()

func _pack_back(rec: Dictionary, pp: Vector3) -> void:
	if not rec.has("camp") or not bool(rec["camp"]["won"]):
		super(rec, pp)

func _alert(e: Dictionary) -> void:
	super(e)
	if not e.has("camp") or not bool(e["aggro"]) or not _campd().together:
		return
	for o: Dictionary in enemies:
		if o.has("camp") and is_same(o["camp"], e["camp"]) and not bool(o["aggro"]) and not o.has("calm") and not bool(o.get("dormant", false)):
			o["aggro"] = true

# в страшную ночь часть стай прячется, а охрана остаётся вся: иначе сундук не открыть. Страшные тела выключены — прячется и она, сундук ждёт рассвета
func _nt_stays(e: Dictionary) -> bool:
	return e.has("camp") and _ntd().beasts or super(e)

func _interact_text(it: Dictionary) -> String:
	return _campd().locked_text if String(it.get("kind", "")) == "chest" and _camp_shut(it) else super(it)

func _interact() -> void:
	if String(cur_interact.get("kind", "")) == "chest" and _camp_shut(cur_interact):
		Audio.play("crate", cur_interact["pos"], -8.0)
		return
	super()

func _car_frame(delta: float) -> void:
	super(delta)
	if not surface or scr != "play":
		return
	_camps_hot_t += delta
	if _camps_hot_t > 1.0:
		_camps_hot_t = 0.0
		if OS.has_feature("editor") and try_biome == null and not Game.nature_only() and FileAccess.file_exists(CAMPS_FILE) and _camps_md != FileWatch.md5(CAMPS_FILE):
			_camps_d = Game.reread(CAMPS_FILE) as MobCampsDef
			_camps_build()
			_packs_tick(0.0, true)
	_camps_t -= delta
	if _camps_t > 0.0:
		return
	_camps_t = 0.4
	var pp := player.global_position
	for m: Dictionary in mob_camps:
		if not bool(m["won"]) and Vector2((m["it"]["pos"] as Vector3).x - pp.x, (m["it"]["pos"] as Vector3).z - pp.z).length_squared() < 10000.0 and _camp_left(m) == 0:
			_camp_win(m)

# ───── ПУЛЬТ ─────

func _camp_trial() -> String:
	var best := {}
	var pp := player.global_position
	for m: Dictionary in mob_camps:
		if not bool(m["it"]["open"]) and not bool(m["won"]) and (best.is_empty() or (m["it"]["pos"] as Vector3).distance_to(pp) < (best["it"]["pos"] as Vector3).distance_to(pp)):
			best = m
	if best.is_empty():
		return "Рядом нет лагерей с охраной: сними и поставь галочку или начни новый мир"
	var o: Vector3 = best["it"]["pos"]
	for t in 24:
		var p := o + Vector3(24, 0, 0).rotated(Vector3.UP, TAU * t / 24.0)
		if _find_free(_cell_of(p)):
			player.global_position = Vector3(p.x, _surf_raw(p.x, p.z) + 1.0, p.z)
			player.velocity = Vector3.ZERO
			player.rotation.y = atan2(p.x - o.x, p.z - o.z)
			_surf_near_now(_cell_of(p))
			_packs_tick(0.0, true)
			return "Ты у лагеря"
	return "Вокруг ближайшего лагеря некуда встать"
