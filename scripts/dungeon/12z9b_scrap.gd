extends "res://scripts/dungeon/12z9b_logs.gd"
# СТАРЫЙ ХЛАМ (config/scrap.tres — ScrapDef, config/scrap/*.tres — ScrapKindDef): брошенные места с бочками, холодильниками, машинами и кусками забора.
# Днём всё это разбивают: детали летят в мешок (lit_bag, как улов в 12z8_fishing.gd), остальное падает на землю. Ночью дело есть у вышек (12z2c_dead_tower.gd).
# Встаёт последним на готовый мир. Места помнит sv["scrap"]: {key, at: [[x, y]…], out: {"x,y/номер" → рассветов прошло}}, найденное — герой, "scrapped": {деталь → штук}.
# Формы — scripts/common/scrap_mesh.gd, краска и мох — от вышки.

const SCR_FILE := "res://config/scrap.tres"
const SCR_DIR := "res://config/scrap/"
const SCR_PART := "tower_part"   # деталь для вышек, материал ночных вышек
const SCR_SEE := 150.0
const SCR_FLAT := 1.5        # на сколько метров земля места может быть выше или ниже середины
# где что стоит от середины места: [точка, поворот]. Первая — для большой вещи
const SCR_SPOTS := [[Vector2(0, -0.6), 0.12], [Vector2(-2.3, 2.6), 0.5], [Vector2(2.0, 3.0), -0.4], [Vector2(4.3, 1.5), -1.0], [Vector2(-4.6, 1.2), 0.9], [Vector2(-0.2, 4.6), 2.6], [Vector2(4.4, -1.4), -0.7], [Vector2(-4.4, -1.6), 0.4]]
const SCR_BACK := -4.4       # забор сзади, м от середины
const SCR_SIDE := 6.0        # и сбоку

var scraps: Array[Dictionary] = []    # {key, kind, o, xf, half, cells, props, node, left, loot, col, v}
var scrapped := {}                    # деталь → сколько нашёл за всё время
var _scr_d: ScrapDef = null
var _scr_ks: Array[ScrapKindDef] = []
var _scr_md := ""
var _scr_t := 0.0
var _scr_night := false
var _scr_yards: Array[Node3D] = []
var _scr_forms := {}
var _scr_bits: Array[Dictionary] = [] # детали на земле: {node, id, t}
var _scr_told := false

func _scrd() -> ScrapDef:
	if _scr_d == null:
		_scr_d = load(SCR_FILE) as ScrapDef if ResourceLoader.exists(SCR_FILE) else null
		if _scr_d == null:
			_scr_d = ScrapDef.new()
			_scr_d.enabled = false
	return _scr_d

func _scr_kinds() -> Array[ScrapKindDef]:
	if _scr_ks.is_empty():
		for r: Resource in _dir_res(SCR_DIR):
			if r is ScrapKindDef and r.enabled and r.often > 0.0:
				_scr_ks.append(r)
	return _scr_ks

func _surf_car_spawn() -> void:
	super()
	_scr_build()

func _scr_sv() -> Dictionary:
	if not sv.get("scrap") is Dictionary:
		sv["scrap"] = {}
	var s: Dictionary = sv["scrap"]
	if not s.has("out"):
		s["out"] = {}
	return s

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["scrapped"] = scrapped.duplicate()

func _hero_load() -> void:
	super()
	scrapped = (Game.hero_get(_hero_id()).get("scrapped", {}) as Dictionary).duplicate()

# ───── ГДЕ СТОИТ ─────

func _scr_even(c: Vector2i) -> bool:
	var o := _cc(c)
	var h := _surf_raw(o.x, o.z)
	var bad := 0
	for k in 12:
		var v := Vector2.from_angle(TAU * k / 12.0)
		for q: float in [3.0, 6.5]:
			var p := o + Vector3(v.x, 0, v.y) * q
			if absf(_surf_raw(p.x, p.z) - h) > SCR_FLAT:
				return false
			bad += 0 if _find_free(_cell_of(p)) else 1
	return bad <= 3 and not _edge_near(o, 7.0)

func _scr_find() -> Array:
	var d := _scrd()
	var start := _cell_of(_es_from())
	var taken: Array = _busy_cells().map(func(c: Vector2i) -> Array: return [c, 18.0])
	for m: Dictionary in surf_marks:
		taken.append([m["cell"], 8.0 if m.has("find") or String(m["kind"]) in ["vein", "grot"] else float(m.get("radius", 5)) + 8.0])
	var spots: Array[Vector2i] = []
	for y in range(10, MAP_H - 10, 4):
		Loading.tick()
		for x in range(10, MAP_W - 10, 4):
			var c := Vector2i(x, y)
			if _find_free(c) and Vector2(c - start).length() * CELL >= d.near_from.x and taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= float(t[1])):
				spots.append(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("scrap") + int(surf_loc.get("seed", 1))
	for q in range(spots.size() - 1, 0, -1):
		var w := rng.randi() % (q + 1)
		var t := spots[q]
		spots[q] = spots[w]
		spots[w] = t
	var by := func(c: Vector2i) -> float: return Vector2(c - start).length() * CELL
	var close := spots.filter(func(c: Vector2i) -> bool: return by.call(c) <= d.near_from.y)
	var far := spots.filter(func(c: Vector2i) -> bool: return by.call(c) > d.near_from.y)
	var used: Array[Vector2i] = []
	for part: Array in [[close, d.near, minf(d.gap, 70.0)], [far, roundi(d.per_km * float(MAP_W * MAP_H) * CELL * CELL * 1e-6), d.gap]]:
		var n := 0
		for c: Vector2i in part[0]:
			if n >= int(part[1]):
				break
			if _surf_far(c, used, float(part[2]) / CELL) and not d.not_in.has(_surf_biome_at(c).id) and not _valley_floor(c) and _scr_even(c):
				used.append(c)
				n += 1
	return used.map(func(c: Vector2i) -> Array: return [c.x, c.y])

# ───── ПОСТРОЙКА ─────

func _scr_clear() -> void:
	for s: Dictionary in scraps:
		_scr_free(s)
	scraps.clear()
	for y in _scr_yards:
		if is_instance_valid(y):
			y.queue_free()
	_scr_yards.clear()
	for b: Dictionary in _scr_bits:
		if is_instance_valid(b["node"]):
			(b["node"] as Node).queue_free()
	_scr_bits.clear()

func _scr_free(s: Dictionary) -> void:
	for q: Vector2i in s["props"]:
		if String(surf_props.get(q, "")) == "scrap":
			surf_props.erase(q)
	s["props"] = []

func _scr_build() -> void:
	_scr_clear()
	_scr_forms.clear()
	var d := _scrd()
	if d.enabled and not Game.nature_only() and try_biome == null and not _scr_kinds().is_empty():
		var key := str([MAP_W, d.near, d.near_from, d.per_km, d.gap, d.not_in])
		var s := _scr_sv()
		if String(s.get("key", "")) != key:
			s["at"] = _scr_find()
			s["key"] = key
		var mats := _dt_mats()
		var link := _dt_link()
		for a: Array in s["at"]:
			Loading.tick()
			_scr_yard(Vector2i(int(a[0]), int(a[1])), mats, link)
		print("Старый хлам: мест %d, вещей %d" % [_scr_yards.size(), scraps.size()])
	_scr_night = _is_night()
	_lit_grass()

func _scr_yard(c: Vector2i, mats: Array, link: Material) -> void:
	var d := _scrd()
	var rng := RandomNumberGenerator.new()   # место всегда собирается одинаково
	rng.seed = hash([c, int(surf_loc.get("seed", 1))])
	var o := _cc(c)
	var yaw := rng.randf() * TAU
	var yard := Node3D.new()
	yard.name = "Scrap_%d_%d" % [c.x, c.y]
	world_root.add_child(yard)
	_scr_yards.append(yard)
	var n := rng.randi_range(mini(d.things.x, d.things.y), maxi(d.things.x, d.things.y))
	var spots := range(1, SCR_SPOTS.size())
	for q in range(spots.size() - 1, 0, -1):
		var w := rng.randi() % (q + 1)
		var t: int = spots[q]
		spots[q] = spots[w]
		spots[w] = t
	spots.push_front(0)
	var was: ScrapKindDef = null
	for i in mini(n, spots.size()):
		var k := _scr_roll(rng, i == 0, was)
		var col := k.colors[rng.randi() % k.colors.size()] if not k.colors.is_empty() else Color.GRAY
		var v := rng.randi() % 3
		var turn := rng.randf_range(-0.35, 0.35) + (PI * 0.5 + 0.2 if k.shape == 6 else PI)   # машина боком, остальное лицом к пустой стороне
		was = k
		var p: Vector2 = SCR_SPOTS[spots[i]][0]
		var at := o + Vector3(p.x, 0, p.y).rotated(Vector3.UP, yaw)
		at.y = _surf_raw(at.x, at.z)
		var s := {"key": "%s/%d" % [_poi_key(c), i], "kind": k, "xf": _dt_lay(at, yaw + turn + float(SCR_SPOTS[spots[i]][1]) * 0.6), "o": at, "half": (ScrapMesh.SIZE[k.shape] as Vector3) * 0.5,
			"props": [], "node": null, "left": 0.0, "col": col, "v": v, "yard": yard, "mats": mats}
		s["cells"] = _scr_cells(s)
		if not _scr_fits(s):
			continue
		scraps.append(s)
		if not (_scr_sv()["out"] as Dictionary).has(s["key"]):
			_scr_show(s)
	if rng.randf() < d.fenced and d.fence > 0.0:
		_scr_fence(yard, o, yaw, rng, mats, link)

func _scr_roll(rng: RandomNumberGenerator, main: bool, was: ScrapKindDef) -> ScrapKindDef:
	var ks := _scr_kinds()
	var pool := ks.filter(func(k: ScrapKindDef) -> bool: return k.main == main and (k != was or ks.size() < 3))
	if pool.is_empty():
		pool = ks
	var sum := 0.0
	for k: ScrapKindDef in pool:
		sum += k.often
	var r := rng.randf() * sum
	for k: ScrapKindDef in pool:
		r -= k.often
		if r <= 0.0:
			return k
	return pool[-1]

func _scr_cells(s: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var h: Vector3 = s["half"]
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var q := _cell_of((s["xf"] as Transform3D) * Vector3(x * h.x * 0.9, 0, z * h.z * 0.9))
			if not out.has(q):
				out.append(q)
	return out

func _scr_fits(s: Dictionary) -> bool:
	return (s["cells"] as Array).all(func(q: Vector2i) -> bool: return _find_free(q) or String(surf_props.get(q, "")) == "scrap") and not _edge_near(s["o"], (s["half"] as Vector3).z)

func _scr_form(nm: String, make: Callable) -> Mesh:
	if not _scr_forms.has(nm):
		_scr_forms[nm] = make.call()
	return _scr_forms[nm]

func _scr_show(s: Dictionary) -> void:
	var k: ScrapKindDef = s["kind"]
	var t := _dtd()
	var v: int = s["v"]
	s["left"] = float(k.hits)
	s["loot"] = []
	s["all"] = 0
	var nd := Node3D.new()
	nd.transform = s["xf"]
	(s["yard"] as Node3D).add_child(nd)
	s["node"] = nd
	_dt_add(nd, _scr_form("%d %d %s %s" % [k.shape, v, s["col"], k.rusty], func() -> Mesh: return ScrapMesh.build(k.shape, v, s["col"], k.rusty)), s["mats"][0], SCR_SEE)
	if t.moss > 0.0:
		_dt_add(nd, _scr_form("moss %d %d" % [k.shape, v], func() -> Mesh: return AnimeBuild.grid(ScrapMesh.moss(k.shape, v), DeadTowerMesh.moss_cols(t.moss_color, t.moss_color, t.moss_color), s["mats"][1], 0.2, false, false, true)), s["mats"][1], 90.0)
	var size: Vector3 = ScrapMesh.SIZE[k.shape]
	_dt_solid(nd, Vector3(0, size.y * 0.5 - 0.2, 0), size + Vector3(0, 0.4, 0))
	for q: Vector2i in s["cells"]:
		if not surf_props.has(q):
			surf_props[q] = "scrap"
			(s["props"] as Array).append(q)
	_mine_purge(s)   # цветы из-под вещи

# забор углом: сзади и с одного бока. Перед открыт
func _scr_fence(yard: Node3D, o: Vector3, yaw: float, rng: RandomNumberGenerator, mats: Array, link: Material) -> void:
	var w := DeadTowerMesh.PANEL
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var line: Array[Vector2] = []
	for i in 5:
		line.append(Vector2(side * (SCR_SIDE - w * 4.0 + w * i), SCR_BACK))
	for i in range(1, 4):
		line.append(Vector2(side * SCR_SIDE, SCR_BACK + w * i))
	for i in line.size() - 1:
		var lives := rng.randf() < _scrd().fence
		var lean: float = [0.0, 0.0, 0.06, -0.1, 0.17, -0.2, 1.3][rng.randi() % 7]
		if not lives:
			continue
		var a := o + Vector3(line[i].x, 0, line[i].y).rotated(Vector3.UP, yaw)
		var b := o + Vector3(line[i + 1].x, 0, line[i + 1].y).rotated(Vector3.UP, yaw)
		a.y = _surf_raw(a.x, a.z)
		b.y = _surf_raw(b.x, b.z)
		if absf(a.y - b.y) > 1.4 or not [a, a.lerp(b, 0.5), b].all(func(p: Vector3) -> bool: return _find_free(_cell_of(p)) or String(surf_props.get(_cell_of(p), "")) == "scrap"):
			continue
		var bx := (b - a) / w
		var flat := Vector3(bx.x, 0, bx.z).normalized()
		_dt_panel(yard, Transform3D(Basis(bx, Vector3.UP.rotated(flat, lean), flat.cross(Vector3.UP)), a), i % 3, lean < 1.0, mats, link)

func _lit_grass() -> void:   # под хламом трава не растёт
	if _lit_grass0 == null or scraps.is_empty():
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	for s: Dictionary in scraps:
		if float(s["left"]) > 0.01:
			var h: Vector3 = s["half"]
			var n := maxi(1, roundi(h.z / 0.6))
			for i in n:
				var p := (s["xf"] as Transform3D) * Vector3(0, 0, h.z * ((float(i) + 0.5) / float(n) * 2.0 - 1.0))
				_lit_press(_lit_grass0, Vector2(p.x, p.z), h.x + 0.25)
	super()
	_lit_grass0 = was

# ───── УДАР ─────

# хлам перед героем: {s, at — ближайшая к герою точка}
func _scr_aim(reach: float) -> Dictionary:
	var pp := player.global_position
	var look := _look_flat()
	var best := {}
	var bd := reach
	for s: Dictionary in scraps:
		var o: Vector3 = s["o"]
		if float(s["left"]) <= 0.01 or absf(o.x - pp.x) > 8.0 or absf(o.z - pp.z) > 8.0 or absf(o.y - (pp.y - 0.9)) > 2.4:
			continue
		var xf: Transform3D = s["xf"]
		var h: Vector3 = s["half"]
		var q := xf.affine_inverse() * pp
		var at := xf * Vector3(clampf(q.x, -h.x, h.x), 0.0, clampf(q.z, -h.z, h.z))
		var to := Vector3(at.x - pp.x, 0.0, at.z - pp.z)
		if to.length() < bd and (to.length() < 0.3 or look.dot(to.normalized()) > 0.4):
			bd = to.length()
			best = {"s": s, "at": at}
	return best

func _scr_reach(w: Dictionary) -> float:
	return float(w.get("reach", 2.0)) * CFG.hero_reach + _scrd().reach - 0.4

func _scr_power(w: Dictionary) -> float:
	if not w.has("n"):   # кулаки
		return _scrd().fists
	return _scrd().heavy if float(w.get("push", 1.0)) >= 1.5 else 1.0

func _chg_work(w: Dictionary) -> bool:   # кнопку держат, чтобы бить подряд
	return super(w) or w.has("reach") and surface and world_on and lock_e.is_empty() and not _foe_near(8.0) and not _scr_aim(_scr_reach(w)).is_empty()

func _do_melee_hit() -> void:
	super()
	var w := _weapon()
	if not surface or not world_on or not lock_e.is_empty() or not w.has("reach") or String(w.get("type", "melee")) != "melee":
		return
	var t := _scr_aim(_scr_reach(w))
	if not t.is_empty():
		stamina = minf(MAX_STAMINA, stamina + float(w.get("stam", 0.0)) * CFG.hero_attack_stamina * _tire_k() * (1.0 - _scrd().tired))
		_scr_hit(t["s"], t["at"], _scr_power(w))

func _kick() -> void:
	var was := kick_cd
	super()
	if kick_cd > was and surface and world_on:
		var t := _scr_aim(1.7)
		if not t.is_empty():
			_scr_hit(t["s"], t["at"], 1.0)

func _explode(pos: Vector3, who := "взрыв") -> void:
	super(pos, who)
	for s: Dictionary in scraps:
		if float(s["left"]) > 0.01 and (s["o"] as Vector3).distance_to(pos) < 4.0 + (s["half"] as Vector3).z * 0.5:
			_scr_hit(s, s["o"], 4.0)

# что внутри: по одной записи на то, что вылетит отдельно
func _scr_fill(k: ScrapKindDef) -> Array:
	var out := []
	for e: Array in k.drops():
		if randf() >= float(e[2]):
			continue
		var n := randi_range(mini(e[1].x, e[1].y), maxi(e[1].x, e[1].y))
		if _need_litter(e[0]) != null:
			for i in n:
				out.append([e[0], 1])
		elif _materials().has(e[0]) or _need_food(e[0]) != null:
			out.append([e[0], n])
		else:
			push_warning("Хлам %s: нет ни детали, ни материала, ни еды «%s»" % [k.title, e[0]])
	var g := randi_range(mini(k.gold.x, k.gold.y), maxi(k.gold.x, k.gold.y))
	if g > 0:
		out.append(["gold", g])
	out.shuffle()
	if _materials().has(SCR_PART) and k.part > 0.0:
		var s := _scr_sv()
		var dry := int(s.get("dry", 0))   # сколько вещей подряд без детали
		var has := randf() < k.part or _scrd().part_sure > 0 and dry >= _scrd().part_sure
		s["dry"] = 0 if has else dry + 1
		if has:
			out.push_front([SCR_PART, 1])
	if randf() < k.thing * (1.0 + _lt_fx("luck")):
		out.push_front(["thing", 1])   # вылетает последней: берём с конца
	return out

func _scr_hit(s: Dictionary, at: Vector3, power: float) -> void:
	var k: ScrapKindDef = s["kind"]
	var nd: Node3D = s["node"]
	var h: Vector3 = s["half"]
	if int(s["all"]) == 0:
		s["loot"] = _scr_fill(k)
		s["all"] = maxi(1, (s["loot"] as Array).size())
	var away := (s["o"] as Vector3) - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.2 else _look_flat()
	s["left"] = float(s["left"]) - power
	var last := float(s["left"]) <= 0.01
	var part := clampf(1.0 - float(s["left"]) / float(k.hits), 0.0, 1.0)
	var wood := k.shape == 1
	var chip := at + Vector3(0, minf(1.0, h.y * 1.3), 0) - away * 0.1
	_burst(chip, s["col"], 6 + roundi(6.0 * part), 3.0)
	if not wood:
		_burst(chip, _dtd().rust, 5, 2.4)
	Audio.play("crate" if wood else "block", chip, -3.0 + 3.0 * part, 1.1 - 0.25 * part)
	shake = maxf(shake, 0.07 + 0.07 * part)
	_hitstop(0.03)
	var loot: Array = s["loot"]
	var keep := 0 if last else ceili(float(s["all"]) * (1.0 - part * 0.6))
	while loot.size() > keep:
		_scr_throw(s, loot.pop_back(), away)
	if not last:   # вздрагивает и кренится
		var xf: Transform3D = s["xf"]
		var ax := Vector3.UP.cross(away).normalized()
		var tilt := func(a: float) -> void: nd.transform = Transform3D(Basis(ax, a) * xf.basis, xf.origin)
		var tw := nd.create_tween()
		var deep := 0.05 if k.shape == 6 else 0.17
		tw.tween_method(tilt, 0.0, deep, 0.05)
		tw.tween_method(tilt, deep, 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	Audio.play("land_hard", at, 1.0, 0.85)
	shake = maxf(shake, 0.24)
	nd.queue_free()
	s["node"] = null
	s["left"] = 0.0
	_scr_free(s)
	_scr_crash(s, away)
	(_scr_sv()["out"] as Dictionary)[s["key"]] = 0
	_near_n = -1
	_hero_save()

# разваливается на куски: разлетаются, кувыркаются и лежат, пока на них смотрят
func _scr_crash(s: Dictionary, away: Vector3) -> void:
	var k: ScrapKindDef = s["kind"]
	var h: Vector3 = s["half"]
	var mid := (s["xf"] as Transform3D) * Vector3(0, h.y, 0)
	_puff(mid, h.y * 1.6, Color(0.78, 0.74, 0.66))
	for i in 16 if k.shape == 6 else 9:
		var mi := MeshInstance3D.new()
		var size := Vector3(randf_range(0.18, 0.5), randf_range(0.04, 0.12), randf_range(0.15, 0.42)) * (1.4 if k.shape == 6 else 1.0)
		var m := DeadTowerMesh.new()
		m.box(Transform3D(), size, (s["col"] as Color).darkened(randf_range(0.0, 0.35)), k.rusty)
		mi.mesh = m.done()
		mi.material_override = s["mats"][0]
		world_root.add_child(mi)
		var from := (s["xf"] as Transform3D) * Vector3(randf_range(-h.x, h.x) * 0.8, randf_range(0.3, 1.7) * h.y, randf_range(-h.z, h.z) * 0.8)
		var to := from + (away * randf_range(0.2, 1.5) + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0)) * 1.2)
		to.y = _surf_raw(to.x, to.z) + 0.05
		var ax := Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), randf_range(-1.0, 1.0)).normalized()
		var a := randf_range(4.0, 9.0)
		var lie := Basis(Vector3.UP, randf() * TAU)
		var up := randf_range(0.5, 1.3)
		var move := func(t: float) -> void:
			mi.transform = Transform3D(Basis(ax, a * (1.0 - t)) * lie, from.lerp(to, t) + Vector3(0, sin(t * PI) * up, 0))
		move.call(0.0)
		var tw := mi.create_tween()
		tw.tween_method(move, 0.0, 1.0, randf_range(0.4, 0.65))
		if Vanish.on():
			tw.tween_callback(Vanish.lie.bind(mi))
			continue
		tw.tween_interval(randf_range(1.6, 2.6))
		tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.3)
		tw.tween_callback(mi.queue_free)

# ───── ЧТО ВЫСЫПАЛОСЬ ─────

# вылетает в сторону героя, чтобы не закатилось под другую вещь
func _scr_throw(s: Dictionary, e: Array, away: Vector3) -> void:
	var id: String = e[0]
	var o: Vector3 = s["o"]
	var h: Vector3 = s["half"]
	var pp := player.global_position
	var near := Vector3(pp.x, o.y, pp.z) - away * 0.2
	var n := pickups.size()
	if id == "gold":
		_drop_gold(near, int(e[1]))
	elif id == "thing":
		var d := _lt_pick(_lt_place(o), 0, false, []) if _lt_on() else null
		_drop_item(near, _lt_make(d) if d != null else _make_item(_random_slot(), 1))
	elif _need_litter(id) != null:
		_scr_bit(id, o + Vector3(0, h.y, 0), near)
	else:
		_drop_item(near, _mat_item(id, int(e[1])))
	for j in range(n, pickups.size()):
		var nd := pickups[j]["node"] as Node3D
		if not is_instance_valid(nd):
			continue
		var from := o + Vector3(0, h.y * 1.2, 0)
		var to := nd.position
		var sc := _pick_k(nd)
		pickups[j]["hop"] = true
		pickups[j]["t"] = maxf(float(pickups[j].get("t", 0.0)), 0.7)
		nd.position = from
		var tw := nd.create_tween()
		tw.tween_method(func(q: float) -> void:
			nd.position = from.lerp(to, q) + Vector3(0, sin(q * PI) * 1.1, 0)
			nd.scale = Vector3.ONE * sc * minf(1.0, 0.4 + q * 2.0), 0.0, 1.0, 0.5)

func _scr_bit(id: String, from: Vector3, near: Vector3) -> void:
	var kd := _lit_kind(id)
	var nd := Node3D.new()
	var p := _lit_piece(kd, randi() % maxi(LitterLook.VARIANTS, kd.colors.size()))
	p.scale = Vector3.ONE * _lit_def().size * kd.size * 1.5
	nd.add_child(p)
	world_root.add_child(nd)
	var to := near + Vector3(randf_range(-1.3, 1.3), 0, randf_range(-1.3, 1.3))
	to.y = _surf_raw(to.x, to.z) + 0.12
	var yaw := randf() * TAU
	nd.global_position = from
	var tw := nd.create_tween()
	tw.tween_method(func(q: float) -> void:
		nd.global_position = from.lerp(to, q) + Vector3(0, sin(q * PI) * 1.2, 0)
		nd.rotation = Vector3(0, yaw + (1.0 - q) * 5.0, 0), 0.0, 1.0, 0.5)
	_scr_bits.append({"node": nd, "id": id, "t": randf_range(0.95, 1.35)})

func _scr_bits_tick(delta: float) -> void:
	for i in range(_scr_bits.size() - 1, -1, -1):
		var b: Dictionary = _scr_bits[i]
		if not is_instance_valid(b["node"]):
			_scr_bits.remove_at(i)
			continue
		b["t"] = float(b["t"]) - delta
		var nd: Node3D = b["node"]
		if float(b["t"]) <= 0.0 and player_hp > 0.0 and nd.global_position.distance_to(player.global_position) < _scrd().pull + 0.9:
			_scr_bits.remove_at(i)
			_lit_fly(nd, 0.0)
			_scr_keep(b["id"])

# в мешок: счёт, строка в логе, новые поделки
func _scr_keep(id: String) -> void:
	var kd := _lit_kind(id)
	var first := not scrapped.has(id)
	var was := _recipes(1).filter(_recipe_on) if first else []
	lit_bag[id] = int(lit_bag.get(id, 0)) + 1
	scrapped[id] = int(scrapped.get(id, 0)) + 1
	Audio.play("pickup", player.global_position, -4.0)
	_log(kd.title + (" ×%d" % int(lit_bag[id]) if int(lit_bag[id]) > 1 else ""), Color(0.85, 0.9, 0.85))
	if first:
		for r: RecipeDef in _recipes(1).filter(_recipe_on):
			if not was.has(r) and _recipe_open(r):
				_news_recipe(r, _recipe_id(r))
	_hero_save()

# ───── КРАФТ: что мастерят из деталей ─────

# детали, которые бывают внутри хлама
func _scr_gives(id: String) -> bool:
	return _scrd().enabled and _scr_kinds().any(func(k: ScrapKindDef) -> bool: return k.drops().any(func(e: Array) -> bool: return e[0] == id and float(e[2]) > 0.0))

# всё нужное можно достать, и хоть одну деталь герой уже находил
func _scr_recipe(r: RecipeDef) -> bool:
	if not _scrd().enabled or not _scrd().crafts or not r.junk or r.where != 1 or not r.enabled or scrapped.is_empty():
		return false
	var had := false
	for id: String in _recipe_needs(r):
		var k := _need_litter(id)
		if k != null:
			if not k.enabled or not _scr_gives(id) and not (_fishd().enabled and k.in_water > 0.0):
				return false
			had = had or scrapped.has(id)
		elif not _materials().has(id) or _mat_where(_materials()[id]) == "":
			return false
	return had

func _recipes(where := -1) -> Array:
	var out := super(where)
	if not _craft().junk_on and (where < 0 or where == 1) and not scrapped.is_empty():
		for r: Resource in _dir_res(RECIPE_DIR):
			if r is RecipeDef and not out.has(r) and _scr_recipe(r):
				out.append(r)
	return out

func _recipe_on(r: RecipeDef) -> bool:
	return super(r) or _scr_recipe(r) and _craft_tab_on(1) and _craft().menu_on

func _need_where(id: String) -> String:
	if _need_litter(id) == null or not _scr_gives(id):
		return super(id)
	return "внутри старого хлама" + ("; ловится удочкой" if _fishd().enabled and _need_litter(id).in_water > 0.0 else "")

# ───── КАЖДЫЙ КАДР ─────

func _car_frame(delta: float) -> void:
	super(delta)
	if not surface or not is_instance_valid(player):
		return
	if not _scr_bits.is_empty():
		_scr_bits_tick(delta)
	_scr_t += delta
	if _scr_t < 0.9:
		return
	_scr_t = 0.0
	var night := _is_night()
	if _scr_night and not night:
		_scr_dawn()
	_scr_night = night
	if not _scr_told and _scrd().first_text != "":
		_scr_hello()
	_scr_hot()

func _scr_hello() -> void:
	if not scrapped.is_empty():
		_scr_told = true
	elif not _scr_night and _live() and not _foe_near(12.0) and scraps.any(func(s: Dictionary) -> bool: return float(s["left"]) > 0.01 and (s["o"] as Vector3).distance_to(player.global_position) < 6.0):
		_scr_told = true
		_say(_scrd().first_text, 3.0)

func _scr_dawn() -> void:
	var out: Dictionary = _scr_sv()["out"]
	var back := false
	for s: Dictionary in scraps:
		if not out.has(s["key"]):
			continue
		out[s["key"]] = int(out[s["key"]]) + 1
		# не на глазах и не там, где теперь дом
		if _scrd().regrow > 0 and int(out[s["key"]]) >= _scrd().regrow and (s["o"] as Vector3).distance_to(player.global_position) > 40.0 and _scr_fits(s):
			out.erase(s["key"])
			_scr_show(s)
			back = true
	if back:
		_lit_grass()

func _scr_hot() -> void:   # правки из P и инспектора
	if not OS.has_feature("editor") or not FileAccess.file_exists(SCR_FILE):
		return
	var md := FileWatch.md5(SCR_FILE) + FileWatch.md5(DT_FILE)
	for f: String in FileWatch.files(SCR_DIR):
		md += str(FileWatch.time(SCR_DIR + f))
	if _scr_md != "" and md != _scr_md:
		_scr_d = Game.reread(SCR_FILE) as ScrapDef
		for f: String in FileWatch.files(SCR_DIR):
			if f.ends_with(".tres"):
				Game.reread(SCR_DIR + f)
		_scr_ks = []
		_scr_build()
	_scr_md = md

# для вышек: есть ли в этом мире хлам, из которого сыплются детали
func _junk_parts() -> bool:
	return _scrd().enabled and _materials().has(SCR_PART) and scraps.any(func(s: Dictionary) -> bool: return (s["kind"] as ScrapKindDef).part > 0.0)

# ───── ПУЛЬТ ─────

func _scr_trial() -> String:
	if scraps.is_empty():
		return "Хлама в этом мире нет: выключен или не нашлось места"
	var pp := player.global_position
	var best := scraps[0]
	for s: Dictionary in scraps:
		if float(s["left"]) > 0.01 and ((s["o"] as Vector3).distance_to(pp) < (best["o"] as Vector3).distance_to(pp) or float(best["left"]) <= 0.01):
			best = s
	var o: Vector3 = best["yard"].get_child(0).global_position if (best["yard"] as Node).get_child_count() > 0 else best["o"]
	for k in 16:
		var p := o + Vector3(7.0, 0, 0).rotated(Vector3.UP, TAU * k / 16.0)
		if _find_free(_cell_of(p)):
			player.global_position = Vector3(p.x, _surf_raw(p.x, p.z) + 1.2, p.z)
			player.velocity = Vector3.ZERO
			return "Ты у ближайшего старого хлама"
	return "Рядом с хламом некуда встать"

func _scr_again() -> String:
	(_scr_sv()["out"] as Dictionary).clear()
	_scr_build()
	return "Весь хлам снова цел"
