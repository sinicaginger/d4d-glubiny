extends "res://scripts/dungeon/12y_axe.gd"
# УГОЛЬНЫЕ ШАХТЫ (config/coal_mine.tres, CoalMineDef): вход в холме, рельсы, вагонетка, россыпь угля и большая компания угольков вокруг.
# Встают самыми последними на готовый мир: деревья, находки и стаи от них не сдвигаются. Места помнит sv["coal_mines"].
# Угольки у шахты — обычная стая (_packs), только больше: появляются, прячутся и возвращаются так же. Вид — scripts/common/mine_mesh.gd.

const MINE_FILE := "res://config/coal_mine.tres"
const MINE_FREE := 5             # столько клеток вокруг должно быть пусто и ровно
const MINE_COAL := [Vector2(-3.0, 2.0), Vector2(2.9, 2.6), Vector2(-2.5, 4.9)]   # где уголь лежит гуще, м от порога (вбок, вперёд)
const MINE_SEE := 230.0          # дальше шахту не рисуем, м

var coal_mines: Array[Dictionary] = []   # {cell, o, fw, sd, node, props, rec}
var _mine_d: CoalMineDef = null
var _mine_md := ""
var _mine_forms := {}

func _mined() -> CoalMineDef:
	if _mine_d == null:
		_mine_d = load(MINE_FILE) as CoalMineDef if ResourceLoader.exists(MINE_FILE) else null
		if _mine_d == null:
			_mine_d = CoalMineDef.new()
			_mine_d.enabled = false
	return _mine_d

func _surf_car_spawn() -> void:   # после всех: логова зон, приюты и замки выбирают себе место здесь же, в super
	super()
	coal_mines.clear()   # узлы ушли вместе с прошлым миром
	_mine_build()

# ───── ГДЕ СТОЯТ ─────

# зелёная земля: не пустыня, не снега и не пляж
func _mine_land(c: Vector2i) -> bool:
	var b := _surf_biome_at(c)
	return absf(b.climate) < 0.3 and b != _coast_biome()

func _mine_ok(c: Vector2i) -> bool:
	if not _find_free(c) or not _mine_land(c) or _valley_floor(c):
		return false
	var lo := INF
	var hi := -INF
	for y in range(-MINE_FREE, MINE_FREE + 1):
		for x in range(-MINE_FREE, MINE_FREE + 1):
			if x * x + y * y > MINE_FREE * MINE_FREE:
				continue
			var q := c + Vector2i(x, y)
			if not _find_free(q):
				return false
			lo = minf(lo, _fh(q))
			hi = maxf(hi, _fh(q))
			if hi - lo > 2.2:
				return false
	return true

func _mine_find(d: CoalMineDef) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var home := d.from_home / CELL
	var start := wild_cell if wild_cell.x >= 0 else village_cell
	var taken: Array = _busy_cells().map(func(c: Vector2i) -> Array: return [c, 18.0])
	for m: Dictionary in surf_marks:
		taken.append([m["cell"], 8.0 if m.has("find") else float(m.get("radius", 5)) + MINE_FREE + 6.0])
	for it: Dictionary in interacts:
		if String(it["kind"]) in ["chest", "npc", "post", "cargo"]:
			taken.append([_cell_of(it["pos"]), MINE_FREE + 2.0])
	var spots: Array[Vector2i] = []
	for y in range(12, MAP_H - 12, 3):
		Loading.tick()
		for x in range(12, MAP_W - 12, 3):
			var c := Vector2i(x, y)
			if Vector2(c - start).length() < home or Vector2(c - village_cell).length() < home or not _mine_ok(c):
				continue
			if taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= float(t[1])):
				spots.append(c)
	if spots.is_empty():
		return out
	# первая — ближе всех к старту: уголь нужен с самого начала. Остальные — где выпадет
	var first := spots[0]
	for c: Vector2i in spots:
		if Vector2(c - start).length_squared() < Vector2(first - start).length_squared():
			first = c
	if d.count > 0:
		out.append(first)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("coal mines") + int(surf_loc.get("seed", 1))
	for t in 400:
		if out.size() >= d.count:
			break
		var c := spots[rng.randi() % spots.size()]
		if _surf_far(c, out, d.gap / CELL):
			out.append(c)
	return out

# ───── ПОСТРОЙКА ─────

func _mine_clear() -> void:
	for p: Dictionary in coal_mines:
		if is_instance_valid(p["node"]):
			(p["node"] as Node).queue_free()
		for q: Vector2i in p["props"]:
			surf_props.erase(q)
			nomob_cells.erase(q)
	for q: Vector2i in _packs:
		_packs[q] = (_packs[q] as Array).filter(func(rec: Dictionary) -> bool: return not rec.has("mine"))
	for list: Array in [_packs_live, _packs_q]:
		for i in range(list.size() - 1, -1, -1):
			if (list[i] as Dictionary).has("mine"):
				for e: Dictionary in list[i]["live"]:
					if is_instance_valid(e["node"]):
						(e["node"] as Node).queue_free()
					e["hid"] = true
				list.remove_at(i)
	if not coal_mines.is_empty():
		for i in range(enemies.size() - 1, -1, -1):
			if (enemies[i] as Dictionary).has("hid"):
				if is_same(lock_e, enemies[i]):
					lock_e = {}
				if is_same(focus_enemy, enemies[i]):
					focus_enemy = {}
				enemies.remove_at(i)
	coal_mines.clear()
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return String(m["kind"]) != "coal_mine")

func _mine_build() -> void:
	_mine_clear()
	_mine_md = FileAccess.get_md5(MINE_FILE) if FileAccess.file_exists(MINE_FILE) else ""
	var d := _mined()
	if not d.enabled or Game.nature_only() or try_biome != null:
		_lit_grass()
		return
	var key := str([MAP_W, d.count, d.gap, d.from_home])
	var was: Dictionary = sv.get("coal_mines", {})
	var at: Array[Vector2i] = []
	if String(was.get("key", "")) == key:
		for a: Array in was["at"]:
			at.append(Vector2i(int(a[0]), int(a[1])))
	else:
		at = _mine_find(d)
		sv["coal_mines"] = {"key": key, "at": at.map(func(c: Vector2i) -> Array: return [c.x, c.y])}
	for i in at.size():
		Loading.tick()
		_mine_put(d, at[i], i)
	_lit_grass()
	print("Угольные шахты: ", at.size())

func _mine_form(nm: String, make: Callable) -> ArrayMesh:
	if not _mine_forms.has(nm):
		_mine_forms[nm] = make.call()
	return _mine_forms[nm]

func _mine_show(nd: Node3D, m: Mesh, xf: Transform3D, hard := false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = xf
	mi.visibility_range_end = MINE_SEE
	nd.add_child(mi)
	if hard:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = _mine_shape(m)
		body.transform = xf
		body.set_meta("climb", true)
		body.add_child(cs)
		nd.add_child(body)

var _mine_styled := []      # [сетка или копии, имя формы, как собрать, столкновение] — у чего есть вид из кубиков и рисованный

# камни переключили на ходу (config/anime.tres → rocks)
func _mine_restyle() -> void:
	_mine_styled = _mine_styled.filter(func(e: Array) -> bool: return is_instance_valid(e[0]))
	for e: Array in _mine_styled:
		_mine_forms.erase(e[1])
	for e: Array in _mine_styled:
		e[0].mesh = _mine_form(e[1], e[2])
		if is_instance_valid(e[3]):
			(e[3] as CollisionShape3D).shape = _mine_shape(e[0].mesh)

func _mine_shape(m: Mesh) -> Shape3D:
	if not m.has_meta("hard"):
		m.set_meta("hard", m.create_trimesh_shape())
	return m.get_meta("hard")

func _mine_put(d: CoalMineDef, c: Vector2i, i: int) -> void:
	var o := _cc(c)
	# вход смотрит под уклон: холм встаёт спиной к склону
	var g := Vector2(_surf_raw(o.x + 6.0, o.z) - _surf_raw(o.x - 6.0, o.z), _surf_raw(o.x, o.z + 6.0) - _surf_raw(o.x, o.z - 6.0))
	var ang := atan2(-g.x, -g.y) if g.length() > 0.3 else float(hash(c) % 628) * 0.01
	var fw := Vector3(sin(ang), 0, cos(ang))
	var sd := Vector3(fw.z, 0, -fw.x)
	o += fw * 1.0
	o.y = _surf_raw(o.x, o.z) + 0.05
	var nd := Node3D.new()
	nd.name = "CoalMine%d" % i
	nd.position = o
	nd.rotation.y = ang
	world_root.add_child(nd)
	var cols := MineMesh.colors(d)
	var mat := _own_mat()
	var hk := i % 2
	var hill_mesh := func() -> ArrayMesh:
		return MineMesh.hill_smooth(hk, cols) if AnimeRock.on() else MineMesh.hill(hk).mesh(cols, mat, 0.14, false)
	var hn := nd.get_child_count()
	_mine_show(nd, _mine_form("hill%d" % hk, hill_mesh), Transform3D.IDENTITY, true)
	_mine_styled.append([nd.get_child(hn), "hill%d" % hk, hill_mesh, (nd.get_child(hn + 1).get_child(0))])
	# завал угля в глубине — стена до свода без метки "climb": герой забирался на кучу и застревал между ней и потолком
	var stop := StaticBody3D.new()
	var stop_cs := CollisionShape3D.new()
	var stop_box := BoxShape3D.new()
	stop_box.size = Vector3(MineMesh.DOOR.x * 2.0 + 0.6, MineMesh.DOOR.y + 1.2, 1.6)
	stop_cs.shape = stop_box
	stop.position = Vector3(0, MineMesh.DOOR.y * 0.5, -3.05)   # передняя грань — у подножия кучи, 2.25 м от порога
	stop.add_child(stop_cs)
	nd.add_child(stop)
	# всё, что лежит перед входом, ложится по земле
	var on_land := func(x: float, z: float, tilt := false) -> Transform3D:
		var y := func(zz: float) -> float:
			var w := o + sd * x + fw * zz
			return maxf(_surf_raw(w.x, w.z) - o.y, -1.6)
		var b := Basis.IDENTITY
		if tilt:
			b = Basis(Vector3.RIGHT, -atan2(y.call(z + 0.4) - y.call(z - 0.4), 0.8))
		return Transform3D(b, Vector3(x, y.call(z), z))
	var rail_mesh := func() -> ArrayMesh:
		return MineMesh.rail_smooth(cols) if AnimeBuild.on() else MineMesh.rail().mesh(cols, mat, 0.1, false)
	var cart_mesh := func() -> ArrayMesh:
		return MineMesh.cart_smooth(cols) if AnimeBuild.on() else MineMesh.cart().mesh(cols, mat, 0.1, false)
	var rail := _mine_form("rail", rail_mesh)
	for k in 12:
		var z := -2.4 + 0.8 * k
		_mine_show(nd, rail, on_land.call(0.0, z, true) if z > 0.6 else Transform3D(Basis.IDENTITY, Vector3(0, 0.05, z)))
		_mine_styled.append([nd.get_child(-1), "rail", rail_mesh, null])
	var cart: Transform3D = on_land.call(0.0, 4.3, true)
	cart.origin.y += 0.1
	hn = nd.get_child_count()
	_mine_show(nd, _mine_form("cart", cart_mesh), cart, true)
	_mine_styled.append([nd.get_child(hn), "cart", cart_mesh, nd.get_child(hn + 1).get_child(0)])
	# россыпь угля: вокруг трёх мест, крупные ближе к середине
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([c, "coal"])
	var lie: Array = [[], [], [], []]
	for k in d.lumps:
		var hp: Vector2 = MINE_COAL[k % MINE_COAL.size()]
		var far := 2.3 * sqrt(rng.randf())
		hp += Vector2.from_angle(rng.randf() * TAU) * far
		if absf(hp.x) < 0.9:
			hp.x = 0.9 if hp.x >= 0.0 else -0.9   # не на рельсах
		if hp.y < 0.7:
			hp.y = 1.4 - hp.y
		var xf: Transform3D = on_land.call(hp.x, hp.y)
		xf.basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * lerpf(1.35, 0.7, far / 2.3) * rng.randf_range(0.75, 1.25))
		(lie[k % lie.size()] as Array).append(xf)
	for k in lie.size():
		if (lie[k] as Array).is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var lump := func() -> ArrayMesh:
			return MineMesh.lump_smooth(k, cols) if AnimeRock.on() else MineMesh.lump(k).mesh(cols, mat, 0.2, false)
		mm.mesh = _mine_form("lump%d" % k, lump)
		_mine_styled.append([mm, "lump%d" % k, lump, null])
		mm.instance_count = (lie[k] as Array).size()
		for j in mm.instance_count:
			mm.set_instance_transform(j, lie[k][j])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = MINE_SEE * 0.5
		nd.add_child(mi)
	_mine_fire(d, nd)
	# занятые клетки: сюда не встанут дом и палатка, а мобы не зайдут внутрь холма
	var props: Array[Vector2i] = []
	var cc := _cell_of(o)
	for y in range(-6, 7):
		for x in range(-6, 7):
			var q := cc + Vector2i(x, y)
			var v := _cc(q) - o
			var lx := v.dot(sd)
			var lz := v.dot(fw)
			var hill := lz < 1.0 and Vector2(lx / 6.6, (lz + 3.4) / 5.0).length() < 1.0
			if (hill or absf(lx) < 1.6 and lz > 0.0 and lz < 6.0) and not surf_props.has(q):
				surf_props[q] = "rock"
				if hill:
					nomob_cells[q] = true
				props.append(q)
	var m := {"cell": c, "o": o, "fw": fw, "sd": sd, "node": nd, "props": props}
	coal_mines.append(m)
	_mine_purge(m)
	if d.on_map:
		surf_marks.append({"cell": c, "kind": "coal_mine", "radius": 6})
	_mine_mobs(d, m, i)

# тлеющий уголь в глубине и фонарь на крепи
func _mine_fire(d: CoalMineDef, nd: Node3D) -> void:
	var hot := StandardMaterial3D.new()
	hot.albedo_color = d.glow
	hot.emission_enabled = true
	hot.emission = d.glow
	hot.emission_energy_multiplier = 2.2
	var put := func(p: Vector3, s: Vector3) -> void:
		var b := AnimeBuild.dot(s.y)
		b.material = hot
		_mine_show(nd, b, Transform3D(Basis.IDENTITY, p))
	for q: Array in [[-0.6, 0.55, -2.55], [0.2, 0.95, -2.6], [0.65, 0.4, -2.5], [-0.1, 0.35, -2.35], [-0.35, 1.15, -2.75]]:
		put.call(Vector3(q[0], q[1], q[2]), Vector3(0.2, 0.2, 0.2))
	put.call(Vector3(1.0, 1.95, 0.65), Vector3(0.18, 0.24, 0.18))
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.2, 0.22)
	for y: float in [1.8, 2.1]:
		var cap := BoxMesh.new()
		cap.size = Vector3(0.26, 0.07, 0.26)
		cap.material = iron
		_mine_show(nd, cap, Transform3D(Basis.IDENTITY, Vector3(1.0, y, 0.65)))
	if d.light > 0.0:
		for q: Array in [[Vector3(0, 0.9, -1.6), 5.0], [Vector3(0.9, 1.9, 1.0), 6.0]]:
			var l := OmniLight3D.new()
			l.position = q[0]
			l.light_color = d.glow
			l.light_energy = d.light
			l.omni_range = q[1]
			l.distance_fade_enabled = true
			l.distance_fade_begin = 50.0
			l.distance_fade_length = 15.0
			nd.add_child(l)

# внутри холма ничего не растёт
func _mine_purge(m: Dictionary) -> void:
	interacts = interacts.filter(func(it: Dictionary) -> bool:
		if String(it["kind"]) != "plant" or not (m["props"] as Array).has(_cell_of(it["pos"])):
			return true
		it["used"] = true
		if is_instance_valid(it.get("node")):
			(it["node"] as Node).queue_free()
		return false)

# трава под рельсами, углём и вагонеткой
func _lit_grass() -> void:
	if _lit_grass0 == null or coal_mines.is_empty():
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	for m: Dictionary in coal_mines:
		var o: Vector3 = m["o"]
		var press := func(x: float, z: float, r: float) -> void:
			var w := o + (m["sd"] as Vector3) * x + (m["fw"] as Vector3) * z
			_lit_press(_lit_grass0, Vector2(w.x, w.z), r)
		for k in 9:
			press.call(0.0, -2.5 + k * 1.2, 1.5)
		for q: Vector2 in MINE_COAL:
			press.call(q.x, q.y, 1.6)
	super()
	_lit_grass0 = was

# ───── УГОЛЬКИ ─────

func _mine_mobs(d: CoalMineDef, m: Dictionary, i: int) -> void:
	var ed := Game.enemy_defs.get(d.mob) as EnemyDef
	if ed == null or not ed.enabled or not _wdef().on_packs:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_wdef().world_seed, "coal mine", m["cell"]])
	var o: Vector3 = m["o"]
	var mid := o + (m["fw"] as Vector3) * 3.5
	var rec := {"at": mid, "lvl": _land_level(m["cell"]), "m": [], "live": [], "mine": i}
	var need := rng.randi_range(d.mobs_from, maxi(d.mobs_from, d.mobs_to))
	for t in need * 12:
		if (rec["m"] as Array).size() >= need:
			break
		var a := rng.randf() * TAU
		var p := mid + Vector3(cos(a), 0, sin(a)) * lerpf(1.5, d.mobs_wide, sqrt(rng.randf()))
		var q := _cell_of(p)
		if not _walk(q) or surf_props.has(q) or pool_map[_idx(q.x, q.y)] == 1:
			continue
		if (rec["m"] as Array).any(func(x: Array) -> bool: return (x[0] as Vector3).distance_to(Vector3(p.x, (x[0] as Vector3).y, p.z)) < 1.4):
			continue
		p.y = _fh(q)
		(rec["m"] as Array).append([p, d.mob, false, 1.0])
	if (rec["m"] as Array).is_empty():
		return
	m["rec"] = rec
	var k := _pack_key(mid)
	if not _packs.has(k):
		_packs[k] = []
	(_packs[k] as Array).append(rec)

# ───── ПРАВКИ НА ХОДУ ─────

func _sand_hot() -> void:
	super()
	if not surface or try_biome != null or Game.nature_only() or not OS.has_feature("editor") or not FileAccess.file_exists(MINE_FILE):
		return
	if _mine_md != FileWatch.md5(MINE_FILE):
		_mine_d = Game.reread(MINE_FILE) as CoalMineDef
		_mine_forms.clear()
		_mine_build()
