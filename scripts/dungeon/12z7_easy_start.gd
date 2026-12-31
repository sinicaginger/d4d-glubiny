extends "res://scripts/dungeon/12z6_build.gd"
# ЛЁГКОЕ НАЧАЛО (config/easy_start.tres, EasyStartDef): рядом с началом игры слизни, пеньки и угольки слабее, пеньков больше, дерева с них тоже.
# Лишние пеньки — обычные стаи в _packs: своим счётом и после всех остальных, поэтому в мире больше ничего не сдвигается.

const ES_FILE := "res://config/easy_start.tres"

var _es_d: EasyStartDef = null
var _es_md := ""
var _es_t := 0.0
var _es_strong := false     # сейчас просыпается хозяин или охрана: их не трогаем
var _es_wood := false       # сейчас падает добыча рядом с началом

func _esd() -> EasyStartDef:
	if _es_d == null:
		_es_d = load(ES_FILE) as EasyStartDef if ResourceLoader.exists(ES_FILE) else null
		if _es_d == null:
			_es_d = EasyStartDef.new()
			_es_d.enabled = false
	return _es_d

func _es_from() -> Vector3:
	return _cc(wild_cell if wild_cell.x >= 0 else village_cell)

func _es_near(p: Vector3) -> bool:
	if not _esd().enabled or not surface or not world_on or try_biome != null:
		return false
	var o := _es_from()
	return Vector2(p.x - o.x, p.z - o.z).length() < _esd().radius

func _pack_wake(rec: Dictionary) -> bool:
	_es_strong = rec.has("gboss") or rec.has("glade") or rec.has("guard")
	var done := super(rec)
	_es_strong = false
	return done

# уровень назван заранее (логова, захваченные места, пульт) — враг нужен именно таким
func _spawn_enemy(pos: Vector3, kind: String, lvl := 0) -> Dictionary:
	var e := super(pos, kind, lvl)
	var d := _esd()
	if e.is_empty() or lvl > 0 or _es_strong or not d.who.has(kind) or not _es_near(pos):
		return e
	var hp := d.hp_k
	var dmg := d.dmg_k
	if d.level_one and int(e["lvl"]) > 1:
		hp *= _ehp_k(1) / _ehp_k(int(e["lvl"]))
		dmg *= _edmg_k(1) / _edmg_k(int(e["lvl"]))
		e["lvl"] = 1
	e["hp"] = float(e["hp"]) * hp
	e["max_hp"] = float(e["max_hp"]) * hp
	e["dmg"] = float(e["dmg"]) * dmg
	if not d.split and String(e["on_death"]) == "split":
		e["on_death"] = "none"
	return e

func _ds_come(pp: Vector3) -> Dictionary:
	var e := super(pp)
	if not e.is_empty() and _es_near((e["node"] as Node3D).global_position):
		e["dmg"] = float(e["dmg"]) * _esd().day_dmg_k
	return e

# ───── ДЕРЕВО ─────

func _mat_drop(kind: String, pos: Vector3) -> void:
	_es_wood = _es_near(pos)
	super(kind, pos)
	_es_wood = false

func _mat_drop_n(md: MaterialDef) -> int:
	var n := super(md)
	var w := _esd().wood_count
	return maxi(n, randi_range(mini(w.x, w.y), maxi(w.x, w.y))) if _es_wood and md.id == "wood" else n

func _surf_mobs() -> void:
	super()
	var d := _esd()
	if not d.enabled or d.stumps <= 0 or try_biome != null or not _wdef().on_packs:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_wdef().world_seed, "easy_stumps"])
	var o := _es_from()
	var n := 0
	for t in d.stumps * 60:
		if n >= d.stumps:
			break
		var p := o + Vector3(rng.randf_range(d.stump_from.x, maxf(d.stump_from.x, d.stump_from.y)), 0, 0).rotated(Vector3.UP, rng.randf() * TAU)
		var c := _cell_of(p)
		if not _es_stump_ok(c) or _village_near(c, 12.0) or _packs_near(_cc(c), d.stump_gap):
			continue
		var rec := {"at": _cc(c), "lvl": 1, "m": [], "live": []}
		for i in rng.randi_range(mini(d.stump_pack.x, d.stump_pack.y), maxi(d.stump_pack.x, d.stump_pack.y)):
			var q := c + Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
			(rec["m"] as Array).append([_cc(q if _es_stump_ok(q) else c) + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)), "stump", false, 1.0])
		var k := _pack_key(rec["at"])
		if not _packs.has(k):
			_packs[k] = []
		(_packs[k] as Array).append(rec)
		n += 1
	print("Пеньки у начала: ", n)

# список врагов биома — правда: где пеньков нет, там их и не прибавляем
func _es_stump_ok(c: Vector2i) -> bool:
	return _inb(c.x, c.y) and _walk(c) and not surf_props.has(c) and pool_map[_idx(c.x, c.y)] == 0 and _reach(c) and not _valley_floor(c) and _mobs_at(c).has("stump")

func _car_frame(delta: float) -> void:
	super(delta)
	_es_t += delta
	if _es_t < 1.0 or not OS.has_feature("editor"):
		return
	_es_t = 0.0
	if not FileAccess.file_exists(ES_FILE):
		return
	var md := FileWatch.md5(ES_FILE)
	if _es_md != "" and md != _es_md:
		_es_d = Game.reread(ES_FILE) as EasyStartDef
	_es_md = md
