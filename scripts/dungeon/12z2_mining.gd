extends "res://scripts/dungeon/12z2_day_slimes.gd"
# ДОБЫЧА КИРКОЙ (config/mining.tres — MiningDef, config/veins — VeinDef): жилы руды и заваленные пещерки.
# Кирка — оружие с mine больше нуля (config/weapons). Порода крепче кирки не поддаётся: это и есть ступени.
# Всё встаёт последним на готовый мир, места помнит sv["veins"]: {key, at: {файл жилы → [[x, y]…]}, grots: [[x, y, крепость]…],
# out: {"x,y" → рассветов прошло}, open: ["x,y"…], seen: ["x,y"…]}. Вид — scripts/common/vein_mesh.gd.

const MNG_FILE := "res://config/mining.tres"
const VEIN_DIR := "res://config/veins/"
const MNG_SEE := 210.0
const MNG_TELL: Array[String] = ["Разбивает серую породу: медь, уголь.", "Разбивает серую и рыжую породу: медь, железо.", "Разбивает любую породу, даже синюю."]

const MNG_ANY := "Разбивает любую руду и завалы"

var veins: Array[Dictionary] = []      # {def, cell, o, node, left, r, key, mark, rub, ore}
var grots: Array[Dictionary] = []      # {cell, o, fw, need, left, node, plug, key, mark, props}
var _mng_d: MiningDef = null
var _mng_sum := ""
var _mng_forms := {}
var _mng_night := false
var _mng_t := 0.0
var _mng_said := 0

func _mng() -> MiningDef:
	if _mng_d == null:
		_mng_d = load(MNG_FILE) as MiningDef if ResourceLoader.exists(MNG_FILE) else null
		if _mng_d == null:
			_mng_d = MiningDef.new()
			_mng_d.enabled = false
	return _mng_d

func _mng_kinds() -> Array:
	return _dir_res(VEIN_DIR).filter(func(r: Resource) -> bool: return r is VeinDef and (r as VeinDef).enabled and _materials().has((r as VeinDef).material))

func _mng_print() -> String:
	var s := FileWatch.md5(MNG_FILE) if FileAccess.file_exists(MNG_FILE) else ""
	for p: String in FileWatch.res(VEIN_DIR.trim_suffix("/")):
		s += FileWatch.md5(p)
	return s

func _surf_car_spawn() -> void:   # после шахт и логов: жилы встают рядом с ними
	super()
	veins.clear()
	grots.clear()
	_mng_build()

func _mng_sv() -> Dictionary:
	if not sv.get("veins") is Dictionary:
		sv["veins"] = {}
	var s: Dictionary = sv["veins"]
	for k: String in ["out"]:
		if not s.has(k):
			s[k] = {}
	for k: String in ["open", "seen"]:
		if not s.has(k):
			s[k] = []
	return s

# ───── КИРКА ─────

func _mng_def(it: Dictionary) -> WeaponDef:
	if String(it.get("slot", "")) == "weapon" or it.has("reach"):
		for d: WeaponDef in _weapon_defs():
			if d.mine > 0 and d.title == String(it.get("n", "")):
				return d
	return null

func _mng_power(it: Dictionary) -> int:
	var d := _mng_def(it)
	return d.mine if d != null else 0

# кирку зовут по металлу, а не «Железная медная кирка»
func _make_weapon(rar: int, kind := "", clean := false) -> Dictionary:
	var it := super(rar, kind, clean)
	var d := _mng_def(it)
	if d != null and d.metal.a > 0.0:
		it["name"] = d.title
		it["ov"] = {"W": d.metal.lightened(0.3), "B": d.metal}
	return it

# в руке кирка или топор, а куют «такое же»: берём лучшее настоящее оружие
func _forge_weapon(rar: int, kind := "", clean := false) -> Dictionary:
	return super(rar, kind if kind != "" else _mng_alike(), clean)

func _recipe_make(r: RecipeDef) -> Dictionary:
	return _mng_metal(super(r), r)

func _mng_metal(it: Dictionary, r: RecipeDef) -> Dictionary:
	if r.gives == 7 and r.metal_word != "" and it.has("n"):
		it["name"] = _adj(r.metal_word, String(it.get("g", "m"))) + " " + String(it["n"]).to_lower()
		if r.metal.a > 0.0 and String(it.get("type", "")) == "melee":
			var ov: Dictionary = (it.get("ov", {}) as Dictionary).duplicate()
			ov.merge({"W": r.metal.lightened(0.35), "B": r.metal}, true)
			it["ov"] = ov
	return it

func _mng_alike() -> String:
	var tool := func(it: Dictionary) -> bool: return _mng_power(it) > 0 or _axe_power(it) > 0.0 or bool(call("_fish_rod", it))
	if _weapon().has("n") and not tool.call(_weapon()):
		return ""
	var top := {}
	for it: Dictionary in inv:
		if String(it.get("slot", "")) == "weapon" and it.has("n") and String(it.get("type", "")) == "melee" and not tool.call(it) and (top.is_empty() or float(it.get("dmg", 0.0)) > float(top.get("dmg", 0.0))):
			top = it
	return String(top.get("n", "Меч"))

func _craft_alike() -> String:
	var like := _mng_alike()
	return like if like != "" else String(_weapon().get("n", "Меч"))

func _craft_row(r: RecipeDef) -> Dictionary:
	var row := super(r)
	if r.gives != 7 or not _recipe_open(r):
		return row
	if r.item == "":
		row["effect"] = "Выйдет %s: «%s». Возьми в руку другое оружие, и новое будет того же вида" % [["обычное", "добротное", "редкое", "легендарное"][r.rarity], _craft_alike()]
	elif _weapon_by_file(r.item) != null and _weapon_by_file(r.item).mine > 0:
		row["effect"] = _mng_tell(_weapon_by_file(r.item).mine) + "\n" + String(row["effect"])
	return row

# оружие из металла в списке — таким, каким выйдет
func _recipe_icon(r: RecipeDef) -> Texture2D:
	if r.gives != 7 or r.metal_word == "" or r.icon != null:
		return super(r)
	var like := _mng_alike()
	return _item_icon(_mng_metal(_make_weapon(r.rarity, like if like != "" else String(_weapon().get("n", "Меч")), true), r))

func _item_desc(it: Dictionary) -> String:
	var s := super(it)
	var k := _mng_power(it)
	if k <= 0 or not _mng().enabled:
		return s
	return s + "\n" + _mng_tell(k)

# какая кирка нужна породе на самом деле
func _mng_need(need: int) -> int:
	return 1 if _mng().one_pick else need

func _mng_tell(k: int) -> String:
	return MNG_ANY if _mng().one_pick else MNG_TELL[k - 1]

func _mng_pick_name(need: int) -> String:
	for d: WeaponDef in _weapon_defs():
		if d.mine == need:
			return d.title.to_lower()
	return "кирка покрепче"

# ───── ГДЕ СТОЯТ ─────

func _mng_ok(c: Vector2i, free: int, drop: float, edge := true) -> bool:
	if not _find_free(c) or _valley_floor(c):
		return false
	var h := _fh(c)
	for y in range(-free, free + 1):
		for x in range(-free, free + 1):
			var q := c + Vector2i(x, y)
			if not _find_free(q) or absf(_fh(q) - h) > drop:
				return false
	return not edge or not _edge_near(_cc(c), 1.5 + float(free) * 0.5)

func _mng_fits(d: VeinDef, c: Vector2i) -> bool:
	var l := _land_level(c)
	return l >= d.from_level and (d.to_level <= 0 or l <= d.to_level)

# рядом с местом, но не вплотную
func _mng_beside(at: Vector2i, near: float, far: float, used: Array[Vector2i]) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := INF
	var n := ceili(far)
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var r := Vector2(x, y).length()
			var c := at + Vector2i(x, y)
			var s := r + float(posmod(hash(c), 100)) * 0.03
			if r >= near and r <= far and s < bd and _surf_far(c, used, 4.0) and _mng_ok(c, 1, 1.4):
				bd = s
				best = c
	return best

func _mng_find(d: MiningDef) -> Dictionary:
	var start := wild_cell if wild_cell.x >= 0 else village_cell
	var spots: Array[Vector2i] = []
	var taken: Array = _busy_cells().map(func(c: Vector2i) -> Array: return [c, 14.0])
	for m: Dictionary in surf_marks:
		taken.append([m["cell"], 6.0 if m.has("find") else float(m.get("radius", 5)) + 5.0])
	for y in range(8, MAP_H - 8, 3):
		Loading.tick()
		for x in range(8, MAP_W - 8, 3):
			var c := Vector2i(x, y)
			if _find_free(c) and Vector2(c - start).length() * CELL >= 20.0 and taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= float(t[1])) and _mng_ok(c, 1, 1.4, false):
				spots.append(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("veins") + int(surf_loc.get("seed", 1))
	for q in range(spots.size() - 1, 0, -1):   # свой порядок в каждом мире
		var w := rng.randi() % (q + 1)
		var t := spots[q]
		spots[q] = spots[w]
		spots[w] = t
	spots = _plat_first(spots)   # часть жил — на площадках посреди стен плато: есть зачем туда лезть
	var used: Array[Vector2i] = []
	var out := {"at": {}, "grots": []}
	var easy := func(c: Vector2i) -> float: return Vector2(c - start).length() + 20.0 * float(_land_level(c))   # недалеко и не в пасти у сильных
	var far := func(c: Vector2i, m: float) -> bool: return Vector2(c - start).length() * CELL >= m
	# пещерки — первыми: им нужно больше места
	var room := spots.filter(func(c: Vector2i) -> bool: return far.call(c, d.grot_from_home) and _mng_ok(c, 3, 2.0, false))
	room.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _land_level(a) < _land_level(b))
	for i in d.grot_count:   # слабые завалы — где слабее враги
		var need := 1 + i % 3
		var part: Array = room.slice(room.size() * (need - 1) / 3, room.size() * need / 3)
		if i == 0:   # первая — ближе всех: увидел, разбил, понял
			part = room.duplicate()
			part.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return easy.call(a) < easy.call(b))
		for t in mini(300, part.size() * 3):
			var c: Vector2i = part[rng.randi() % part.size()] if i > 0 else part[mini(t, part.size() - 1)]
			if _surf_far(c, used, d.grot_gap / CELL) and _mng_ok(c, 3, 2.0):
				used.append(c)
				out["grots"].append([c.x, c.y, need])
				break
	for v: VeinDef in _mng_kinds():
		var own: Array[Vector2i] = []
		var id := v.resource_path.get_file().get_basename()
		var there: Array[Vector2i] = []   # своя земля
		if v.land != "":
			there.assign(spots.filter(func(c: Vector2i) -> bool: return _surf_biome_at(c).id == v.land))
		var in_land := there.size() >= 12
		if v.where == 0 or in_land:
			var km := float(MAP_W * MAP_H) * CELL * CELL * 1e-6
			var want := maxi(v.least, roundi(v.per_km * km * (minf(1.0, 2.5 * float(there.size()) / float(spots.size())) if in_land else 1.0)))
			var pool := spots.filter(func(c: Vector2i) -> bool: return far.call(c, v.from_home))
			var fit := pool.filter(func(c: Vector2i) -> bool: return _mng_fits(v, c))
			if in_land:
				fit = _mng_deepest(there, v)
			elif fit.size() < want * 4:   # маленький мир: крепкая руда — там, где всего опаснее
				pool.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _land_level(a) > _land_level(b))
				fit = pool.slice(0, maxi(want * 4, pool.size() / 5))
			if v.need == 1 and not fit.is_empty():   # первая — ближе всех к старту: с неё всё начинается
				var first: Vector2i = fit[0]
				for c: Vector2i in fit:
					if easy.call(c) < easy.call(first) and _surf_far(c, used, 8.0) and _mng_ok(c, 1, 1.4):
						first = c
				if _surf_far(first, used, 8.0) and _mng_ok(first, 1, 1.4):
					own.append(first)
					used.append(first)
			for c: Vector2i in fit:
				if own.size() >= want:
					break
				if _surf_far(c, own, v.gap / CELL) and _surf_far(c, used, 8.0) and _mng_ok(c, 1, 1.4):
					own.append(c)
					used.append(c)
		else:
			var by: Array = []
			if v.where == 2:
				by = coal_mines.map(func(m: Dictionary) -> Array: return [m["cell"], 9.0, 16.0])
			else:
				for r: Dictionary in realms:
					var l: Dictionary = r["lair"]
					if l.has("cell") and int(r["lvl"]) >= v.from_level:
						by.append([l["cell"], 5.0 if String(l["kind"]) == "field" else 8.0, 20.0])
				if by.is_empty():   # мир без зон
					var pool := spots.filter(func(c: Vector2i) -> bool: return far.call(c, v.from_home))
					pool.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _land_level(a) > _land_level(b))
					for c: Vector2i in pool:
						if by.size() < v.least and _surf_far(c, own, v.gap / CELL):
							by.append([c, 0.0, 12.0])
							own.append(c)
					own.clear()
			for b: Array in by:
				if own.size() >= v.least:
					break
				var c := _mng_beside(b[0], b[1], b[2], used)
				if c.x >= 0:
					own.append(c)
					used.append(c)
		out["at"][id] = own.map(func(c: Vector2i) -> Array: return [c.x, c.y])
	return out

# места своей земли: сперва те, что дальше всего от её края
func _mng_deepest(there: Array[Vector2i], v: VeinDef) -> Array[Vector2i]:
	if v.deep <= 0.0:
		return there
	var by: Array = [[], [], [], [], []]
	for c: Vector2i in there:
		var n := 0
		for k in range(1, 5):
			var r := v.deep * k / 4.0 / CELL
			var same := true
			for i in 12:
				var q := c + Vector2i((Vector2.from_angle(TAU * i / 12.0) * r).round())
				if q.x >= 0 and q.y >= 0 and q.x < MAP_W and q.y < MAP_H and _surf_biome_at(q).id != v.land:
					same = false
					break
			if not same:
				break
			n = k
		by[4 - n].append(c)
	var out: Array[Vector2i] = []
	for a: Array in by:
		out.append_array(a)
	return out

# ───── ПОСТРОЙКА ─────

func _mng_clear() -> void:
	for v: Dictionary in veins:
		if is_instance_valid(v["node"]):
			(v["node"] as Node).queue_free()
		if String(surf_props.get(v["cell"], "")) == "vein":
			surf_props.erase(v["cell"])
	for g: Dictionary in grots:
		if is_instance_valid(g["node"]):
			(g["node"] as Node).queue_free()
		for q: Vector2i in g["props"]:
			surf_props.erase(q)
			nomob_cells.erase(q)
		if g.has("chest"):
			var it: Dictionary = g["chest"]
			interacts = interacts.filter(func(x: Dictionary) -> bool: return not is_same(x, it))
			if is_instance_valid(it["node"]):
				(it["node"] as Node).queue_free()
	veins.clear()
	grots.clear()
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return not String(m["kind"]) in ["vein", "grot"])

func _mng_build() -> void:
	_mng_clear()
	_mng_forms.clear()
	_mng_sum = _mng_print()
	var t0 := Time.get_ticks_msec()
	var d := _mng()
	if not d.enabled or Game.nature_only() or try_biome != null:
		_lit_grass()
		return
	var key := str([MAP_W, d.grot_count, d.grot_gap, d.grot_from_home, realms.size(), coal_mines.map(func(m: Dictionary) -> Vector2i: return m["cell"])] + _mng_kinds().map(func(v: VeinDef) -> Array:
		return [v.resource_path.get_file(), v.where, v.least, v.per_km, v.gap, v.from_home, v.from_level, v.to_level, v.land]))
	var deep := str(_mng_kinds().map(func(v: VeinDef) -> float: return v.deep if v.land != "" else 0.0))
	var s := _mng_sv()
	if String(s.get("key", "")) != key:
		s.merge(_mng_find(d), true)
		s["key"] = key
		s["deep"] = deep
	elif String(s.get("deep", "")) != deep:      # прежний мир: в глубину уходят только жилы своих земель, остальное на месте
		var f := _mng_find(d)
		for v: VeinDef in _mng_kinds():
			if v.land != "":
				var id := v.resource_path.get_file().get_basename()
				(s["at"] as Dictionary)[id] = f["at"][id]
		s["deep"] = deep
	for v: VeinDef in _mng_kinds():
		for a: Array in (s["at"] as Dictionary).get(v.resource_path.get_file().get_basename(), []):
			_vein_put(v, Vector2i(int(a[0]), int(a[1])))
	if d.grots:
		for a: Array in s["grots"]:
			_grot_put(Vector2i(int(a[0]), int(a[1])), int(a[2]))
	_mng_night = _is_night()
	_lit_grass()
	print("Жилы: %d, заваленные пещерки: %d, %d мс" % [veins.size(), grots.size(), Time.get_ticks_msec() - t0])

func _mng_form(nm: String, make: Callable) -> Variant:
	if not _mng_forms.has(nm):
		_mng_forms[nm] = make.call()
	return _mng_forms[nm]

# камень рудника: рисованный (anime_rock.gd) или из кубиков. n — на сколько глыб делить, nub — разброс яркости кубиков
func _mng_rock(vg: VoxGrid, cols: Array, n: int, nub: float, inner := true, moss := 0.0, group := Callable()) -> Mesh:
	if AnimeRock.on():
		var c := cols.duplicate()
		c[3] = cols[5]      # цвет мха; светлые кубики породы тут не нужны
		return AnimeRock.build(vg, c, n, AnimeRock.mat(), moss, group)
	return vg.mesh(cols, _own_mat(), nub, inner)

# камни переключили на ходу (config/anime.tres → rocks)
func _mng_restyle() -> void:
	_mng_forms.clear()
	for rec: Dictionary in veins:
		if is_instance_valid(rec["node"]):
			var was := [rec["left"], rec["given"], rec["full"]]
			_vein_show(rec)
			if int(was[0]) > 0:
				rec["left"] = was[0]
				rec["given"] = was[1]
				rec["full"] = was[2]
	for rec: Dictionary in grots:
		if is_instance_valid(rec["node"]):
			_grot_dress(rec)

func _grot_dress(rec: Dictionary) -> void:
	var c: Vector2i = rec["cell"]
	var need: int = rec["need"]
	var rock := _mng().rock(need)
	var k := posmod(hash(c), 2)
	var cols := VeinMesh.rock_cols(_mng().grot_rock, _mng().grot_rock, _surf_biome_at(c).grass_color)
	var moss := _mng().grot_moss
	for what: String in ["hill", "plug"]:
		if is_instance_valid(rec.get(what)):
			(rec[what] as Node3D).get_parent().remove_child(rec[what])
			(rec[what] as Node3D).queue_free()
	rec["hill"] = _mng_mesh(rec["node"], _mng_form("grot%d %s %s %s" % [k, moss, cols[1], cols[5]], func() -> Mesh:
		return _mng_rock(VeinMesh.grot(k, moss), cols, 26, 0.14, false, 0.45 if moss else 0.0, VeinMesh.grot_part)), true)
	rec["plug"] = null
	if (_mng_sv()["open"] as Array).has(rec["key"]):
		return
	var pl := _mng_mesh(rec["node"], _mng_form("plug%d %d" % [k, need], func() -> Mesh:
		return _mng_rock(VeinMesh.plug(k), VeinMesh.rock_cols(rock.darkened(0.3) if need == 1 else rock, rock), 9, 0.16, false)), true)
	pl.position = Vector3(0, 0, -0.35)
	rec["plug"] = pl

func _mng_mesh(nd: Node3D, m: Mesh, hard := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.visibility_range_end = MNG_SEE
	nd.add_child(mi)
	if hard:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = _mine_shape(m)
		body.set_meta("climb", true)
		body.add_child(cs)
		mi.add_child(body)
	return mi

func _mng_mark(c: Vector2i, kind: String, key: String) -> Dictionary:
	var m := {"cell": c, "kind": kind, "radius": 3, "always": true, "hide": not (_mng_sv()["seen"] as Array).has(key)}
	if _mng().on_map:
		surf_marks.append(m)
	return m

func _vein_put(v: VeinDef, c: Vector2i) -> void:
	if surf_props.has(c):   # место занял дом
		return
	var o := _cc(c)
	o.y = _surf_raw(o.x, o.z)
	var nd := Node3D.new()
	nd.position = o
	nd.rotation.y = float(posmod(hash(c), 628)) * 0.01
	world_root.add_child(nd)
	var key := _poi_key(c)
	var rec := {"def": v, "cell": c, "o": o, "node": nd, "key": key, "r": 1.15 * v.size, "left": v.hits, "given": 0, "full": 0}
	rec["mark"] = _mng_mark(c, "vein", key)
	(rec["mark"] as Dictionary)["vein"] = v
	veins.append(rec)
	_vein_show(rec)

# целая или выработанная
func _vein_show(rec: Dictionary) -> void:
	var v: VeinDef = rec["def"]
	var nd: Node3D = rec["node"]
	for ch in nd.get_children():
		nd.remove_child(ch)
		ch.queue_free()
	nd.scale = Vector3.ONE
	var spent := (_mng_sv()["out"] as Dictionary).has(rec["key"])
	rec["left"] = 0 if spent else v.hits
	rec["given"] = 0
	rec["full"] = randi_range(mini(v.amount.x, v.amount.y), maxi(v.amount.x, v.amount.y))
	(rec["mark"] as Dictionary)["done"] = spent
	var k := posmod(hash(rec["cell"]), 3)
	var rock := _mng().rock(v.need)
	var cols := VeinMesh.rock_cols(rock, v.color)
	var id := v.resource_path.get_file()
	if spent:
		if String(surf_props.get(rec["cell"], "")) == "vein":
			surf_props.erase(rec["cell"])
		_mng_mesh(nd, _mng_form("rub%d %s" % [k, id], func() -> Mesh: return _mng_rock(VeinMesh.rubble(k, v.size), cols, 7, 0.14)))
		return
	surf_props[rec["cell"]] = "vein"
	var f: Array = _mng_form("vein%d %s" % [k, id], func() -> Array:
		var two := VeinMesh.vein(k, v.size)
		if AnimeRock.on():
			return [_mng_rock(two[0], cols, 6, 0.14), AnimeRock.build(two[1], [Color.BLACK, v.color, v.color, v.color, v.color], 26, AnimeRock.mat(true, v.glow * 0.25), 0.0, Callable(), 8)]
		return [(two[0] as VoxGrid).mesh(cols, _own_mat(), 0.14), (two[1] as VoxGrid).mesh([Color.BLACK, v.color, v.color, v.color.lightened(0.35), v.color], _vein_mat(v), 0.22)])
	_mng_mesh(nd, f[0], true)
	_mng_mesh(nd, f[1])
	if v.glow > 0.0:
		var l := OmniLight3D.new()
		l.position = Vector3(0, 1.4, 0)
		l.light_color = v.color
		l.light_energy = v.glow
		l.omni_range = 5.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = 50.0
		l.distance_fade_length = 15.0
		nd.add_child(l)

func _vein_mat(v: VeinDef) -> Material:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.metallic = 0.2
	m.metallic_specular = 0.8
	m.roughness = 0.32
	m.emission_enabled = true   # и в тени самородки видно
	m.emission = v.color
	m.emission_energy_multiplier = 0.05 + v.glow * 0.5
	return m

func _grot_put(c: Vector2i, need: int) -> void:
	if surf_props.has(c):
		return
	var o := _cc(c)
	var g := Vector2(_surf_raw(o.x + 5.0, o.z) - _surf_raw(o.x - 5.0, o.z), _surf_raw(o.x, o.z + 5.0) - _surf_raw(o.x, o.z - 5.0))
	var ang := atan2(-g.x, -g.y) if g.length() > 0.3 else float(posmod(hash(c), 628)) * 0.01   # вход под уклон
	var fw := Vector3(sin(ang), 0, cos(ang))
	var sd := Vector3(fw.z, 0, -fw.x)
	o += fw * 1.4
	o.y = _surf_raw(o.x, o.z)
	for k in 6:   # пол ниши не ниже земли под ней
		for x: float in [-0.9, 0.0, 0.9]:
			var w := o - fw * 0.5 * k + sd * x
			o.y = maxf(o.y, minf(_surf_raw(w.x, w.z), o.y + 0.12))
	o.y += 0.04
	var nd := Node3D.new()
	nd.position = o
	nd.rotation.y = ang
	world_root.add_child(nd)
	# к порогу ведёт невидимый пандус: ступенька в траве не должна останавливать
	var slab := BoxShape3D.new()
	slab.size = Vector3(1.8, 0.2, 2.4)
	var ramp := StaticBody3D.new()
	var rs := CollisionShape3D.new()
	rs.shape = slab
	ramp.add_child(rs)
	var out := o + fw * 2.4
	var tilt := clampf(atan2(o.y - _surf_raw(out.x, out.z) + 0.1, 2.0), 0.0, 0.75)
	ramp.transform = Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0, 0, 0.4)) * Transform3D(Basis.IDENTITY, Vector3(0, -0.09, 1.2))
	nd.add_child(ramp)
	var key := _poi_key(c)
	var props: Array[Vector2i] = []
	var cc := _cell_of(o)
	for y in range(-4, 5):
		for x in range(-4, 5):
			var q := cc + Vector2i(x, y)
			var v := _cc(q) - o
			var lz := v.dot(fw)
			if lz < 0.8 and Vector2(v.dot(sd) / 4.4, (lz + 2.2) / 3.6).length() < 1.0 and not surf_props.has(q):
				surf_props[q] = "rock"
				nomob_cells[q] = true
				props.append(q)
	var rec := {"cell": c, "o": o, "fw": fw, "need": need, "left": _mng().grot_hits, "node": nd, "plug": null, "key": key, "props": props}
	rec["mark"] = _mng_mark(c, "grot", key)
	grots.append(rec)
	_grot_dress(rec)
	_mine_purge(rec)
	if (_mng_sv()["open"] as Array).has(key):
		_grot_chest(rec)

func _grot_chest(rec: Dictionary) -> void:
	(rec["mark"] as Dictionary)["done"] = true
	var l := OmniLight3D.new()
	l.position = Vector3(0, 1.5, -0.9)
	l.light_color = Color(1.0, 0.8, 0.5)
	l.light_energy = 1.2
	l.omni_range = 4.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	(rec["node"] as Node3D).add_child(l)
	var key := "g:" + String(rec["key"])
	if poi_done.has(key):
		return
	var n := interacts.size()
	_spawn_chest(_cell_of(rec["o"]) + Vector2i(0, 0), int(rec["need"]) - 1)
	if interacts.size() == n:
		return
	var it: Dictionary = interacts[-1]
	var p: Vector3 = (rec["o"] as Vector3) - (rec["fw"] as Vector3) * 1.45
	var nd := it["node"] as Node3D
	nd.position = p
	var m := nd.get_node_or_null("Model") as Node3D
	if m != null:
		m.rotation.y = atan2((rec["fw"] as Vector3).x, (rec["fw"] as Vector3).z)
	it["pos"] = p + Vector3(0, 0.5, 0)
	it["poi"] = key
	it["grot"] = rec["need"]
	rec["chest"] = it

# за крепким завалом — чудо, которого ещё нет
func _lt_chest(it: Dictionary, at: Vector3, q: int) -> bool:
	var ok := super(it, at, q)
	if int(it.get("grot", 0)) >= 2 and _mng().grot_wonder and _wdc().enabled and _wdc().way != 3:
		var pool := _wd_defs().filter(func(e: Array) -> bool: return (e[1] as WonderDef).enabled and not _wd_has(e[0]) and not _lt_lies(e[0]))
		if not pool.is_empty():
			_drop_item(at, _make_wonder(pool.pick_random()[0]))
	return ok

func _lit_grass() -> void:   # под камнем трава не растёт
	if _lit_grass0 == null or veins.is_empty() and grots.is_empty():
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	for v: Dictionary in veins:
		_lit_press(_lit_grass0, Vector2((v["o"] as Vector3).x, (v["o"] as Vector3).z), 1.5 * (v["def"] as VeinDef).size)
	for g: Dictionary in grots:
		for k in 4:
			var p: Vector3 = (g["o"] as Vector3) + (g["fw"] as Vector3) * (1.6 - 1.3 * k)
			_lit_press(_lit_grass0, Vector2(p.x, p.z), 1.5)
	super()
	_lit_grass0 = was

# ───── УДАР ─────

func _do_melee_hit() -> void:
	super()
	if not surface or not world_on or not lock_e.is_empty() or not _weapon().has("reach"):
		return
	var t := _mng_aim(float(_weapon()["reach"]) * CFG.hero_reach + _mng().reach)
	if not t.is_empty():
		_mng_hit(t)

# жила или завал перед героем
func _mng_aim(reach: float) -> Dictionary:
	var pp := player.global_position
	var look := _look_flat()
	var best := {}
	var bd := reach
	for t: Dictionary in veins + grots:
		if float(t["left"]) <= 0.01 or t.has("need") and t["plug"] == null:
			continue
		var at: Vector3 = t["o"]
		var to := Vector3(at.x - pp.x, 0.0, at.z - pp.z)
		var d := to.length() - float(t.get("r", 0.9))
		if d < bd and absf(at.y - (pp.y - 0.9)) < 2.6 and (to.length() < 0.3 or look.dot(to.normalized()) > 0.4):
			bd = d
			best = t
	return best

func _mng_say(t: String) -> void:
	if Time.get_ticks_msec() - _mng_said > 2500:
		_mng_said = Time.get_ticks_msec()
		_say(t, 2.4)

func _mng_hit(t: Dictionary) -> void:
	var d := _mng()
	var hard := int(t["need"]) if t.has("need") else (t["def"] as VeinDef).need
	var need := _mng_need(hard)
	var k := _mng_power(_weapon())
	var body: Node3D = t["plug"] if t.has("need") else t["node"]
	var away := (t["o"] as Vector3) - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.2 else _look_flat()
	var chip := (t["o"] as Vector3) - away * float(t.get("r", 0.4))
	chip.y = player.global_position.y + 0.1
	if k < need:   # не берёт: искры и звон
		_burst(chip, Color(1.0, 0.85, 0.5), 6, 3.4)
		Audio.play("block", chip, -3.0, 1.45)
		_mng_say(d.no_pick if k == 0 else d.too_hard.replace("{pick}", _mng_pick_name(need)))
		return
	stamina = minf(MAX_STAMINA, stamina + float(_weapon().get("stam", 0.0)) * CFG.hero_attack_stamina * (1.0 - d.tired))
	# кирка крепче породы колет быстрее
	var all := float(d.grot_hits if t.has("need") else (t["def"] as VeinDef).hits)
	t["left"] = float(t["left"]) - (1.0 + d.better * float(k - need))
	var last := float(t["left"]) <= 0.01
	var part := clampf(1.0 - float(t["left"]) / all, 0.0, 1.0)   # сколько уже выбито
	var rock := d.rock(hard)
	# чем ближе к концу, тем больше крошек, глубже трещины и громче камень
	_burst(chip, rock.lightened(0.2), 6 + roundi(12.0 * part), 2.6 + 1.2 * part)
	Audio.play("block", chip, -5.0 + 5.0 * part, 0.72 + 0.3 * part + randf_range(-0.03, 0.03))
	if part > 0.45 and not last:
		Audio.play("land_hard", chip, -14.0 + 9.0 * part, 1.5 - 0.4 * part)
	shake = maxf(shake, 0.06 + 0.08 * part)
	if d.cracks and not last:
		_mng_crack(t, body, chip, part)
	if t.has("def"):
		var v: VeinDef = t["def"]
		_burst(chip, v.color, 7, 3.2)
		# руда сыплется с каждым ударом, остаток — с последним
		var due := int(t["full"]) if last else int(float(t["full"]) * part + 0.001)
		var n := due - int(t["given"])
		t["given"] = due
		if n > 0:
			var side := away.cross(Vector3.UP) * randf_range(-0.7, 0.7)
			var at := (t["o"] as Vector3) - away * (float(t["r"]) + 0.6) + side
			at.y = _surf_raw(at.x, at.z) + 0.4
			_drop_item(at, _mat_item(v.material, n))
	if not last:
		var tw := body.create_tween()
		var rest := body.position
		tw.tween_property(body, "position", rest + away.rotated(Vector3.UP, -(t["node"] as Node3D).rotation.y if t.has("need") else 0.0) * 0.06, 0.05)
		tw.tween_property(body, "position", rest, 0.12)
		if t.has("def"):
			body.scale = Vector3.ONE * (1.0 - 0.1 * part)
		return
	Audio.play("land_hard", chip, 0.0, 0.85)
	shake = maxf(shake, 0.2)
	_puff((t["o"] as Vector3) + Vector3(0, 0.8, 0), 1.8, rock.lightened(0.45))
	for i in 4:
		_burst((t["o"] as Vector3) + Vector3(randf_range(-0.8, 0.8), 0.5 + 0.4 * i, randf_range(-0.8, 0.8)), rock, 7, 3.4)
	if t.has("def"):
		(_mng_sv()["out"] as Dictionary)[t["key"]] = 0
		_vein_show(t)
	else:
		(_mng_sv()["open"] as Array).append(t["key"])
		body.queue_free()
		t["plug"] = null
		_say(d.opened, 2.2, Color(1.0, 0.9, 0.65))
		Audio.play("quest_done", chip)
		_grot_chest(t)
	_near_n = -1
	_hero_save()

# трещины расходятся от места первого удара и растут; брошенный камень так и стоит треснутым
func _mng_crack(t: Dictionary, body: Node3D, chip: Vector3, part: float) -> void:
	var m: ShaderMaterial = t.get("crack")
	if m == null or not is_instance_valid(t.get("cracked")):
		m = ShaderMaterial.new()
		m.shader = load("res://shaders/vein_crack.gdshader")
		var parts: Array = [body] if body is MeshInstance3D else body.get_children()
		for mi: Node in parts:
			if mi is MeshInstance3D:
				(mi as MeshInstance3D).material_overlay = m
				t["cracked"] = mi
		m.set_shader_parameter("at", (t["cracked"] as Node3D).to_local(chip + Vector3(0, 0.1, 0)))
		t["crack"] = m
		t["part"] = 0.0
	var tw := body.create_tween()
	tw.tween_method(func(x: float) -> void: m.set_shader_parameter("part", x), float(t.get("part", 0.0)), part, 0.09)
	t["part"] = part

# с хозяина зоны падает редкая руда
func _rm_win(r: Dictionary, pos: Vector3, xp_too: bool) -> void:
	var fresh := not _rm_clear_done(r)
	super(r, pos, xp_too)
	if fresh and _mng().enabled:
		for v: VeinDef in _mng_kinds():
			var n := randi_range(mini(v.boss_drop.x, v.boss_drop.y), maxi(v.boss_drop.x, v.boss_drop.y))
			if n > 0 and int(r["lvl"]) >= v.from_level:
				_drop_item(pos + Vector3(0, 0, 1.2), _mat_item(v.material, n))

# ───── КАЖДЫЙ КАДР ─────

func _car_frame(delta: float) -> void:
	super(delta)
	_mng_t += delta
	if _mng_t < 0.5 or not surface or not is_instance_valid(player):
		return
	_mng_t = 0.0
	var night := _is_night()
	if _mng_night and not night:
		_mng_dawn()
	_mng_night = night
	var pp := player.global_position
	for t: Dictionary in veins + grots:
		var m: Dictionary = t["mark"]
		if bool(m.get("hide", false)) and (t["o"] as Vector3).distance_to(pp) < _mng().see:
			m["hide"] = false
			(_mng_sv()["seen"] as Array).append(t["key"])

func _mng_dawn() -> void:
	var out: Dictionary = _mng_sv()["out"]
	var wait := _mng().regrow
	for k: String in out.keys():
		out[k] = int(out[k]) + 1
		if wait > 0 and int(out[k]) >= wait:
			for v: Dictionary in veins:
				# не на глазах и не под построенным домом
				if v["key"] == k and not surf_props.has(v["cell"]) and (v["o"] as Vector3).distance_to(player.global_position) > 25.0:
					out.erase(k)
					_vein_show(v)
					break

func _sand_hot() -> void:   # правки в файлах — сразу
	super()
	if not surface or try_biome != null or Game.nature_only() or not OS.has_feature("editor") or _mng_sum == _mng_print():
		return
	Game.reread(MNG_FILE)
	for p: String in Game._list_res(VEIN_DIR.trim_suffix("/")):
		Game.reread(p)
	_mng_d = null
	_mng_build()

# ───── КНОПКИ В P ─────

func _mng_trial() -> String:
	for f: String in ["kirka", "kirka_med", "kirka_zhelezo"]:
		if not _add_to_inv(_make_weapon(1, _weapon_title(f), true)):
			return "В рюкзаке нет места"
	return "Кирки в рюкзаке"

func _mng_refill() -> String:
	var out: Dictionary = _mng_sv()["out"]
	var n := out.size()
	out.clear()
	for v: Dictionary in veins:
		if float(v["left"]) <= 0.01 and not surf_props.has(v["cell"]):
			_vein_show(v)
	return "Снова полны: %d" % n if n > 0 else "Пустых жил нет"
