extends "res://scripts/dungeon/12z9n3_cliff.gd"
# РАСЩЕЛИНА НА ЛУГУ (config/ravine.tres, RavineDef): одна на мир. Форма — scripts/common/ravine_mesh.gd.
# Встаёт самой последней на готовый мир и вырезает себя в карте высот, остальное от неё не сдвигается. Место помнит sv["ravine"].
# Вниз — на верёвке с любого края (12h_rope.gd) или по уступам. Наверх — так же: уступы ниже предела рук (12t_climb.gd).
# Темнота — в шейдере камня (pit): гасит солнце и общий свет, а брошенный свет (12h2_glow.gd) остаётся.

const RAV_FILE := "res://config/ravine.tres"
const RAV_TURNS := 8             # сколько направлений пробуем
const RAV_DARK := 5.0            # на какой глубине темнота полная, м
const RAV_GLINT := 7.0           # блеск: палочка упала не дальше, м

var ravine := {}                 # {cell, o, b, inv, m: RavineMesh, node, props, trees, hm, fh, keys, chest, glint}; пусто — расщелины нет
var _rav_d: RavineDef = null
var _rav_md := ""
var _rav_t := 0.0
var _rav_k := 0.0                # насколько герой внизу: 0 — наверху, 1 — в темноте
var _rav_amb := -1.0             # общий свет, каким его поставили сутки

func _ravd() -> RavineDef:
	if _rav_d == null:
		_rav_d = load(RAV_FILE) as RavineDef if ResourceLoader.exists(RAV_FILE) else null
		if _rav_d == null:
			_rav_d = RavineDef.new()
			_rav_d.enabled = false
	return _rav_d

func _surf_car_spawn() -> void:   # после всех
	super()
	ravine = {}   # узлы ушли вместе с прошлым миром
	_rav_k = 0.0
	_rav_amb = -1.0
	_rav_build()

# ───── ГДЕ ─────

static func _rav_basis(k: int) -> Basis:
	return Basis(Vector3.UP, TAU * float(k) / float(RAV_TURNS))

# мешает только то, что не убрать: деревья уходят, камни и дороги нет
func _rav_free(q: Vector2i) -> bool:
	if q.x < 8 or q.y < 8 or q.x >= MAP_W - 8 or q.y >= MAP_H - 8:
		return false
	var i := _idx(q.x, q.y)
	if pool_map[i] != 0 or surf_road[i] != 0:
		return false
	if surf_props.has(q):
		return String(surf_props[q]) in ["tree", "under_tree"]
	return _walk(q)

# клетки под расщелиной вместе с краем
func _rav_cells(o: Vector3, b: Basis, d: RavineDef) -> Dictionary:
	var out := {}
	var z := -6.5
	while z <= 6.5:
		var x := -d.length * 0.5 - 4.0
		while x <= d.length * 0.5 + 5.0:
			out[_cell_of(o + b * Vector3(x, 0, z))] = true
			x += 1.4
		z += 1.3
	return out

# чем хуже место, тем больше; INF — не встать
func _rav_cost(c: Vector2i, k: int, d: RavineDef, most: float, cells: Array) -> float:
	var o := _cc(c)
	var b := _rav_basis(k)
	var lo := INF
	var hi := -INF
	var trees := 0
	for dq: Vector2i in cells:
		var q := c + dq
		if not _rav_free(q) or _on_build(_cc(q)) or not d.biomes.is_empty() and not _surf_biome_at(q).id in d.biomes:
			return INF
		lo = minf(lo, _fh(q))
		hi = maxf(hi, _fh(q))
		if hi - lo > most:
			return INF
		if String(surf_props.get(q, "")) == "tree":
			if not tree_at.has(q):
				return INF
			trees += 1
	var near := o - b.x * (d.length * 0.5 + 1.0)      # спуск по уступам — не с высокой стороны: дальний край вышел бы мелким
	var far := o + b.x * (d.length * 0.5)
	if _surf_raw(near.x, near.z) - _surf_raw(far.x, far.z) > 2.0:
		return INF
	return (hi - lo) * 8.0 + float(trees) * 4.0

func _rav_cliff() -> Vector2i:      # утёс, если он есть в мире
	for m: Dictionary in surf_marks:
		if String(m["kind"]) == "cliff":
			return m["cell"]
	return Vector2i(-1, -1)

func _rav_find(d: RavineDef) -> Array:      # [x, y, поворот]
	var start := wild_cell if wild_cell.x >= 0 else village_cell
	var gap := (d.length * 0.5 + 5.0) / CELL
	var taken: Array = _busy_cells().map(func(c: Vector2i) -> Array: return [c, gap + 5.0])
	for m: Dictionary in surf_marks:
		taken.append([m["cell"], gap + (3.0 if m.has("find") else float(m.get("radius", 5)) + 4.0)])
	for it: Dictionary in interacts:
		if String(it["kind"]) in ["chest", "npc", "post", "cargo"]:
			taken.append([_cell_of(it["pos"]), gap + 2.0])
	for q: Vector2i in _packs:
		for rec: Dictionary in _packs[q]:
			if rec.has("at") and (rec.has("glade") or rec.has("mine") or rec.has("camp")):
				taken.append([_cell_of(rec["at"]), gap + 6.0])
	for h: Dictionary in sv.get("homes", []):
		taken.append([Vector2i(int(h["cell"][0]), int(h["cell"][1])), gap + 8.0])
	var cl := _rav_cliff()
	var spots: Array = []
	for y in range(14, MAP_H - 14, 3):
		for x in range(14, MAP_W - 14, 3):
			var c := Vector2i(x, y)
			if Vector2(c - start).length() * CELL < d.from_home:
				continue
			var l := Vector2(c - start).length() * CELL
			if cl.x >= 0:      # рядом с утёсом: оттуда её и видно
				var far := Vector2(c - cl).length() * CELL
				l = absf(far - d.from_cliff.x) if far >= d.from_cliff.x and far <= d.from_cliff.y else 1000.0 + l
			spots.append([l, c])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var under: Array = []      # клетки под расщелиной от её середины; вразброс — плохое место видно с первых же
	for k in RAV_TURNS:
		var q: Array = _rav_cells(_cc(Vector2i(50, 50)), _rav_basis(k), d).keys().map(func(x: Vector2i) -> Vector2i: return x - Vector2i(50, 50))
		var mixed: Array = []
		for i in q.size():
			mixed.append(q[(i * 89) % q.size()] if q.size() % 89 != 0 else q[i])
		under.append(mixed)
	for most: float in [2.2, 3.6, 6.2]:      # мир тесный — можно и на склоне
		var best: Array = []
		var top := INF
		for i in spots.size():
			if float(spots[i][0]) > top:
				break
			if i % 200 == 0:
				Loading.tick()
			var c: Vector2i = spots[i][1]
			if not _rav_free(c) or not taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= float(t[1])):
				continue
			for k in RAV_TURNS:
				var f := _rav_cost(c, k, d, most, under[k])
				if f == INF or float(spots[i][0]) + f >= top or _edge_near(_cc(c), d.length * 0.5 + 3.0):
					continue
				top = float(spots[i][0]) + f
				best = [c.x, c.y, k]
		if not best.is_empty():
			return best
	return []

# ───── ПОСТРОЙКА ─────

func _rav_clear() -> void:
	if ravine.is_empty():
		return
	var r := ravine
	ravine = {}
	if is_instance_valid(r["node"]):
		(r["node"] as Node).queue_free()
	_surf_wait_all()      # потоки читают карту высот
	for i: int in r["hm"]:
		surf_hm[i] = r["hm"][i]
	for i: int in r["fh"]:
		floor_h[i] = r["fh"][i]
	for q: Vector2i in r["props"]:
		surf_props.erase(q)
		nomob_cells.erase(q)
	for q: Vector2i in r["trees"]:
		_axe_show(q)
	if r.has("chest"):
		var it: Dictionary = r["chest"]
		interacts = interacts.filter(func(x: Dictionary) -> bool: return not is_same(x, it))
		if is_instance_valid(it["node"]):
			(it["node"] as Node).queue_free()
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return String(m["kind"]) != "ravine")
	_rav_land(r["keys"])

func _rav_build() -> void:
	_rav_clear()
	_rav_md = FileWatch.md5(RAV_FILE) if FileAccess.file_exists(RAV_FILE) else ""
	var d := _ravd()
	if not d.enabled or not sg_on or surf_hn < 2 or Game.nature_only() or try_biome != null:
		return
	var t0 := Time.get_ticks_msec()
	var key := str([MAP_W, d.from_home, d.biomes, d.length])
	var was: Dictionary = sv.get("ravine", {})
	var at: Array = was["at"] if String(was.get("key", "")) == key else _rav_find(d)
	sv["ravine"] = {"key": key, "at": at}
	if at.size() < 3:
		print("Расщелина: не встала — нет ровного места")
		return
	Loading.tick()
	var t1 := Time.get_ticks_msec()
	_rav_put(d, Vector2i(int(at[0]), int(at[1])), int(at[2]))
	print("Расщелина: %s, поиск %d мс, постройка %d мс" % [ravine["cell"], t1 - t0, Time.get_ticks_msec() - t1])

func _rav_put(d: RavineDef, c: Vector2i, k: int) -> void:
	var b := _rav_basis(k)
	var o := _cc(c)
	var m := RavineMesh.new()
	m.setup(d, hash("ravine") + int(surf_loc.get("seed", 1)))
	var trees: Array[Vector2i] = []
	var cells := _rav_cells(o, b, d)
	for q: Vector2i in cells:
		if String(surf_props.get(q, "")) == "tree" and _axe_hide(q):
			trees.append(q)
	# всё считается от дна: у камня внизу своя тень, поэтому ноль — под ним
	var e := o + b * Vector3(-m.half - 0.3, 0, m.mid(-m.half))
	o.y = _surf_raw(e.x, e.z) - m.deep - 2.0
	m.top = m.deep + 2.0
	m.ground = func(x: float, z: float) -> float:
		var w := o + b * Vector3(x, 0, z)
		return _surf_raw(w.x, w.z) - o.y
	var nd := Node3D.new()
	nd.name = "Ravine"
	nd.transform = Transform3D(b, o)
	world_root.add_child(nd)
	for i in 2:      # стены — по ним карабкаются, уступы — земля под ногами
		var body := StaticBody3D.new()
		body.collision_layer = 1 | ROCK_LAYER
		body.set_meta("climb", true)
		nd.add_child(body)
		if i == 0:
			m.wall = body
		else:
			m.base = body
	m.build()
	Loading.tick()
	var cap := _surf_biome_at(c).grass_color.darkened(0.05)
	var mat := _pw_mat().duplicate() as ShaderMaterial
	mat.set_shader_parameter("pit", Vector3(o.y + m.top, RAV_DARK, d.dark))
	var mi := MeshInstance3D.new()
	mi.name = "Stone"
	mi.mesh = RavineMesh.mesh(m.o, cap, mat)
	nd.add_child(mi)
	if d.slabs:
		m.slabs()
		var si := MeshInstance3D.new()
		si.name = "Slabs"
		si.mesh = RavineMesh.mesh(m.s, cap, _pw_mat())
		nd.add_child(si)
	ravine = {"cell": c, "o": o, "b": b, "inv": nd.transform.affine_inverse(), "m": m, "node": nd, "mat": mat, "props": [] as Array[Vector2i], "trees": trees, "hm": {}, "fh": {}, "keys": {}}
	_rav_carve()
	for q: Vector2i in cells:
		var l := _rav_local(_cc(q))
		if m.inside(l.x, l.z, 3.2) or Vector2(l.x - m.half - 2.5, l.z).length() < 4.5:
			if not surf_props.has(q):
				surf_props[q] = "rock"
				(ravine["props"] as Array).append(q)
			nomob_cells[q] = true
	if d.on_map:
		surf_marks.append({"cell": c, "kind": "ravine", "radius": ceili(d.length * 0.25 / CELL)})
	_rav_chest(d, nd, m)
	_rav_purge()
	_rav_land(ravine["keys"])

# вырезать в карте высот: по ней и рисуют землю, и ходят
func _rav_carve() -> void:
	var m: RavineMesh = ravine["m"]
	var o: Vector3 = ravine["o"]
	_surf_wait_all()      # потоки читают карту высот
	var r := ceili((m.half + 3.0) / HM_RES)
	var ci := Vector2i(roundi(o.x / HM_RES), roundi(o.z / HM_RES))
	for j in range(maxi(1, ci.y - r), mini(surf_hn - 1, ci.y + r + 1)):
		for i in range(maxi(1, ci.x - r), mini(surf_hn - 1, ci.x + r + 1)):
			var l := _rav_local(Vector3(float(i) * HM_RES, o.y, float(j) * HM_RES))
			if not m.inside(l.x, l.z, RavineMesh.BACK):
				continue
			var q := j * surf_hn + i
			(ravine["hm"] as Dictionary)[q] = surf_hm[q]
			surf_hm[q] = minf(surf_hm[q], o.y + m.floor_y(l.x, 0.5) - 0.6)      # ниже плит: рельеф земли не торчит между ними
			for dy: int in [-3, 3]:      # кусок рисуется с запасом на соседей
				for dx: int in [-3, 3]:
					(ravine["keys"] as Dictionary)[Vector2i(floori(float(i + dx) * HM_RES / (CELL * 8.0)), floori(float(j + dy) * HM_RES / (CELL * 8.0))) * 8] = true
	for q: Vector2i in _rav_cells(o, ravine["b"], _ravd()):
		var l := _rav_local(_cc(q))
		if m.inside(l.x, l.z):
			(ravine["fh"] as Dictionary)[_idx(q.x, q.y)] = _fh(q)
			floor_h[_idx(q.x, q.y)] = o.y + m.floor_y(l.x)

# земля изменилась: столкновения, трава, куски рядом и вдали
func _rav_land(keys: Dictionary) -> void:
	if is_instance_valid(coll_body) and coll_body.get_child_count() > 0:
		var hs := (coll_body.get_child(0) as CollisionShape3D).shape as HeightMapShape3D
		var n := surf_hn + 1
		if hs != null and hs.map_width == n:
			var data := hs.map_data
			for k: Vector2i in keys:
				var a := Vector2i(Vector2(k) * CELL / HM_RES)
				for j in range(maxi(0, a.y), mini(surf_hn, a.y + 33)):
					for i in range(maxi(0, a.x), mini(surf_hn, a.x + 33)):
						data[j * n + i] = surf_hm[j * surf_hn + i]
			hs.map_data = data
	var tex := _sg_blade_mat.get_shader_parameter("heights") as ImageTexture if _sg_blade_mat != null else null
	if tex != null:
		tex.update(Image.create_from_data(surf_hn, surf_hn, false, Image.FORMAT_RF, surf_hm.to_byte_array()))
	_lit_grass()
	for k: Vector2i in keys:
		if surf_lod.has(k):
			_make_chunk_surf(k)
		var big := Vector2i((Vector2(k) / float(8 * BIG_N)).floor())
		if _big_lod.has(big):
			_big_lod[big] = -1
	_surf_recheck()
	_near_n = -1

func _rav_chest(d: RavineDef, nd: Node3D, m: RavineMesh) -> void:
	if poi_done.has(_rav_key()):
		return
	var c: Vector2i = ravine["cell"]
	for k in range(4, 14):      # обычный сундук ставится на свободную клетку, потом переезжает вниз
		if not _has_prop(c + Vector2i(k, 0)):
			c += Vector2i(k, 0)
			break
	var n := interacts.size()
	_spawn_chest(c, d.chest)
	if interacts.size() == n:
		return
	var it: Dictionary = interacts[-1]
	var l := Vector3(m.half - 2.3, m.top - m.deep + 0.06, m.mid(m.half - 2.3))
	var p := nd.transform * l
	(it["node"] as Node3D).position = p
	var look := (it["node"] as Node3D).get_node_or_null("Model") as Node3D
	if look != null:      # лицом к спуску
		var v := nd.basis * Vector3.LEFT
		look.rotation = Vector3(0, atan2(v.x, v.z), 0)
	it["pos"] = p + Vector3(0, 0.5, 0)
	it["poi"] = _rav_key()
	ravine["chest"] = it
	if d.glint:
		var g := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		g.mesh = qm
		var gm := ShaderMaterial.new()
		gm.shader = load("res://shaders/find_glint.gdshader")
		g.material_override = gm
		g.position = l + Vector3(0, 0.95, 0)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visible = false
		nd.add_child(g)
		ravine["glint"] = g

func _rav_key() -> String:
	return "ravine:" + _poi_key(ravine["cell"])

# на этом месте ничего не растёт и никто не стоит с начала мира
func _rav_purge() -> void:
	interacts = interacts.filter(func(it: Dictionary) -> bool:
		if String(it["kind"]) != "plant" or not _rav_over(it["pos"], 3.2):
			return true
		it["used"] = true
		if is_instance_valid(it.get("node")):
			(it["node"] as Node).queue_free()
		return false)
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]) and _rav_over((e["node"] as Node3D).global_position, 1.5):
			(e["node"] as Node3D).global_position = _rav_out((e["node"] as Node3D).global_position)

func _wk_things_back() -> void:
	super()
	if not ravine.is_empty():
		_rav_purge()

func _lit_grass() -> void:
	if _lit_grass0 == null or ravine.is_empty():
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	var m: RavineMesh = ravine["m"]
	var x := -m.half - 0.5
	while x <= m.half:
		var w := m.hw(clampf(x, -m.half, m.half - 3.4)) + 1.6
		var z := -w
		while z <= w:
			if m.inside(x, z + m.mid(x), 0.4):      # дальше трава растёт до самого края
				var p := (ravine["node"] as Node3D).transform * Vector3(x, 0, z + m.mid(x))
				_lit_press(_lit_grass0, Vector2(p.x, p.z), 0.8)
			z += 0.7
		x += 0.7
	super()
	_lit_grass0 = was

# ───── ЧТО ГДЕ ─────

func _rav_local(p: Vector3) -> Vector3:
	return (ravine["inv"] as Transform3D) * p

func _rav_over(p: Vector3, grow := 0.0) -> bool:
	if ravine.is_empty():
		return false
	var l := _rav_local(p)
	return (ravine["m"] as RavineMesh).inside(l.x, l.z, grow)

func _rav_out(p: Vector3) -> Vector3:      # на траву рядом
	var l := _rav_local(p)
	var m: RavineMesh = ravine["m"]
	var q := (ravine["node"] as Node3D).transform * Vector3(l.x, 0, m.mid(l.x) + (m.hw(minf(l.x, m.half - 3.4)) + 6.0) * (1.0 if l.z >= m.mid(l.x) else -1.0))
	return Vector3(q.x, _surf_raw(q.x, q.z), q.z)

# насколько точка в темноте: 0 — на траве, 1 — на дне
func _rav_deep(p: Vector3) -> float:
	if not _rav_over(p, 0.5):
		return 0.0
	return smoothstep(0.8, RAV_DARK, (ravine["m"] as RavineMesh).top - _rav_local(p).y)

func _surf_h(p: Vector3) -> float:
	var h := super(p)
	if not _rav_over(p):
		return h
	return maxf(h, (ravine["o"] as Vector3).y + (ravine["m"] as RavineMesh).floor_y(_rav_local(p).x))

func _bird_ground(p: Vector3) -> Vector3:
	var g := super(p)
	if _rav_over(p):
		g.y = maxf(g.y, _surf_h(p))
	return g

func _on_build(p: Vector3) -> bool:
	return super(p) or _rav_over(p, 3.0)

func _sr_free(p: Vector2) -> bool:      # глыбы склонов сюда не лезут: стены уже каменные
	return super(p) and not _rav_over(Vector3(p.x, 0, p.y), 4.0)

func _fr_can(p: Vector3) -> bool:      # друзья ждут наверху
	return super(p) and not _rav_over(p, 0.4)

func _spawn_enemy(pos: Vector3, kind: String, lvl := 0) -> Dictionary:
	return super(_rav_out(pos) if _rav_over(pos, 1.5) else pos, kind, lvl)

# верёвка держится за настоящую скалу, а не за дом
func _rope_scan(p: Vector3, d: Vector3, reach_up: float, reach_down: float) -> Dictionary:
	var out := super(p, d, reach_up, reach_down)
	if not out.is_empty() and _rav_over(out["anchor"], 4.0):
		out["terrain"] = true
	return out

# земля под стенами отступила вглубь: герой висит у камня, а не у неё
func _rope_seen(p: Vector3, out: Vector3) -> float:
	return -INF if _rav_over(p, 4.0) else super(p, out)

# ───── ТЕМНОТА И БЛЕСК ─────

func _day_tick(delta: float) -> void:
	if _rav_amb >= 0.0 and _surf_env != null:
		_surf_env.ambient_light_energy = _rav_amb      # сутки видят свой свет нетронутым
		_rav_amb = -1.0
	super(delta)
	var want := _rav_deep(player.global_position) if player != null and not ravine.is_empty() else 0.0
	_rav_k = move_toward(_rav_k, want, delta * 1.2)
	if _rav_k > 0.0 and _surf_env != null:
		_rav_amb = _surf_env.ambient_light_energy
		_surf_env.ambient_light_energy = _rav_amb * (1.0 - _rav_k * _ravd().dark * 0.55)      # сам герой и друзья остаются видны

func _crown_tick(delta: float) -> void:
	super(delta)
	_rav_t += delta
	if ravine.is_empty() or _rav_t < 0.25:
		return
	_rav_t = 0.0
	(ravine["mat"] as ShaderMaterial).set_shader_parameter("look", AnimeBody.conf().look)
	var it: Dictionary = ravine.get("chest", {})
	if it.is_empty():
		return
	var near := func(r: float) -> bool: return glows.any(func(s: Dictionary) -> bool:
		return is_instance_valid(s["body"]) and (s["body"] as Node3D).global_position.distance_to(it["pos"]) < r)
	# сундук красят без темноты расщелины: без света рядом сверху его не видно
	if is_instance_valid(it["node"]) and player != null:
		(it["node"] as Node3D).visible = _ravd().dark < 0.5 or player.global_position.distance_to(it["pos"]) < 6.0 or near.call(RAV_GLINT + 5.0)
	var g: Node3D = ravine.get("glint")
	if is_instance_valid(g):
		g.visible = not bool(it.get("open", false)) and not poi_done.has(_rav_key()) and near.call(RAV_GLINT)

# ───── ПРАВКИ НА ХОДУ ─────

func _sand_hot() -> void:
	super()
	if not surface or try_biome != null or Game.nature_only() or not OS.has_feature("editor") or not FileAccess.file_exists(RAV_FILE):
		return
	if _rav_md != FileWatch.md5(RAV_FILE):
		_rav_d = Game.reread(RAV_FILE) as RavineDef
		_rav_build()
