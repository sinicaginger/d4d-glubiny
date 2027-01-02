extends "res://scripts/dungeon/12z9n3_react.gd"
# УТЁС НА ЛУГУ (config/cliff.tres, CliffDef): ярусы из каменных столбов, площадки идут вокруг скалы вверх.
# Встаёт самым последним на готовый мир, остальное от него не сдвигается. Место помнит sv["cliff"].
# Лезут на него обычным карабканьем (12t_climb.gd, метка "climb") и верёвкой (12h_rope.gd).

const CLF_FILE := "res://config/cliff.tres"
const CLF_TURN := 1.3            # на столько радиан вокруг скалы уходит следующий подъём
const CLF_NEAR := 72.0           # дальше — простая форма, её видно сквозь дымку, м
const CLF_NEXT := ["ravine", "castle", "keep", "great_tree", "chapel", "dead_tower", "lair", "wtower", "shrine"]

var cliff := {}                  # {cell, o, node, props, tiers: [{at, r, y}], glint}; пусто — утёса нет
var _clf_d: CliffDef = null
var _clf_md := ""
var _clf_t := 0.0

func _clfd() -> CliffDef:
	if _clf_d == null:
		_clf_d = load(CLF_FILE) as CliffDef if ResourceLoader.exists(CLF_FILE) else null
		if _clf_d == null:
			_clf_d = CliffDef.new()
			_clf_d.enabled = false
	return _clf_d

func _surf_car_spawn() -> void:   # после всех
	super()
	cliff = {}   # узлы ушли вместе с прошлым миром
	_clf_build()

# ───── ГДЕ СТОИТ ─────

func _clf_land(c: Vector2i) -> bool:
	return _clfd().biomes.is_empty() or _surf_biome_at(c).id in _clfd().biomes

# деревья и трава для сбора не мешают: под скалой их просто не станет
func _clf_free(q: Vector2i) -> bool:
	var what := String(surf_props.get(q, ""))
	if what not in ["tree", "under_tree", "mat"]:
		return _find_free(q)
	surf_props.erase(q)
	var ok := _find_free(q)
	surf_props[q] = what
	return ok

# перепад земли под скалой; INF — здесь не встать
func _clf_flat(c: Vector2i, most: float) -> float:
	var n := ceili((_clfd().wide + 1.0) / CELL)
	var lo := INF
	var hi := -INF
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			if Vector2(x, y).length() > float(n) + 0.3:
				continue
			var q := c + Vector2i(x, y)
			if not _clf_free(q) or (Vector2(x, y).length() < float(n) * 0.7 and not _clf_land(q)) or _on_build(_cc(q)):
				return INF
			lo = minf(lo, _fh(q))
			hi = maxf(hi, _fh(q))
			if hi - lo > most:
				return INF
	return hi - lo

func _clf_find(d: CliffDef) -> Array:
	var start := wild_cell if wild_cell.x >= 0 else village_cell
	var gap := d.wide / CELL
	var taken: Array = _busy_cells().map(func(c: Vector2i) -> Array: return [c, gap + 8.0])
	for m: Dictionary in surf_marks:
		taken.append([m["cell"], gap + (3.0 if m.has("find") else float(m.get("radius", 5)) + 5.0)])
	for it: Dictionary in interacts:
		if String(it["kind"]) in ["chest", "npc", "post", "cargo"]:
			taken.append([_cell_of(it["pos"]), gap + 3.0])
	for q: Vector2i in _packs:
		for rec: Dictionary in _packs[q]:
			if rec.has("at") and (rec.has("glade") or rec.has("mine") or rec.has("camp")):
				taken.append([_cell_of(rec["at"]), gap + 8.0])
	var spots: Array = []
	for y in range(14, MAP_H - 14, 3):
		for x in range(14, MAP_W - 14, 3):
			var c := Vector2i(x, y)
			var l := Vector2(c - start).length()
			if l >= d.from_home * 0.7 / CELL and _clf_land(c):
				spots.append([l, c])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	# [перепад земли, доля расстояния до старта, доля отступа от соседей]: мир тесный — условия мягче
	for how: Array in [[2.5, 1.0, 1.0], [4.5, 1.0, 1.0], [4.5, 1.0, 0.35], [7.0, 0.7, 0.35]]:
		for i in spots.size():
			if i % 400 == 0:
				Loading.tick()
			var c: Vector2i = spots[i][1]
			if float(spots[i][0]) >= d.from_home * float(how[1]) / CELL and _clf_free(c) \
					and taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= gap + 1.0 + (float(t[1]) - gap) * float(how[2])) \
					and _clf_flat(c, how[0]) < INF:
				return [c.x, c.y]
	return []

# ───── ПОСТРОЙКА ─────

func _clf_clear() -> void:
	if cliff.is_empty():
		return
	if is_instance_valid(cliff["node"]):
		(cliff["node"] as Node).queue_free()
	for q: Vector2i in cliff["props"]:
		surf_props.erase(q)
	for q: Vector2i in cliff["under"]:
		nomob_cells.erase(q)
	var felled: PackedInt32Array = PackedInt32Array(sv.get("felled", []))
	for q: Vector2i in cliff["trees"]:      # утёса нет — деревья снова на месте, кроме срубленных
		var cut := false
		for i in range(0, felled.size() - 1, 2):
			cut = cut or (felled[i] == q.x and felled[i + 1] == q.y)
		if _axe_off.has(q) and not cut:
			_axe_show(q)
	if cliff.has("chest"):
		var it: Dictionary = cliff["chest"]
		interacts = interacts.filter(func(x: Dictionary) -> bool: return not is_same(x, it))
		if is_instance_valid(it["node"]):
			(it["node"] as Node).queue_free()
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return String(m["kind"]) != "cliff")
	cliff = {}

func _clf_build() -> void:
	_clf_clear()
	_clf_md = FileWatch.md5(CLF_FILE) if FileAccess.file_exists(CLF_FILE) else ""
	var d := _clfd()
	if not d.enabled or d.steps.is_empty() or Game.nature_only() or try_biome != null:
		return
	var key := str([MAP_W, d.from_home, d.biomes, d.wide])
	var was: Dictionary = sv.get("cliff", {})
	var same := String(was.get("key", "")) == key
	var at: Array = was["at"] if same else _clf_find(d)
	sv["cliff"] = {"key": key, "at": at, "seen": same and bool(was.get("seen", false))}
	if at.size() < 2:
		print("Утёс: не встал — нет ровного места")
		return
	Loading.tick()
	var t0 := Time.get_ticks_msec()
	_clf_put(d, Vector2i(int(at[0]), int(at[1])))
	print("Утёс: %s, высота %.0f м, %d мс" % [cliff["cell"], float((cliff["tiers"] as Array)[-1]["y"]), Time.get_ticks_msec() - t0])

# где стоит подножие подъёма на ярус k, в осях скалы
static func _clf_dir(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))

func _clf_put(d: CliffDef, c: Vector2i) -> void:
	var o := _cc(c)
	# первый подъём — там, где земля выше всего: тогда уступ нигде не окажется ниже задуманного
	var a0 := 0.0
	o.y = -INF
	var low := INF
	for k in 24:
		var v := _clf_dir(TAU * k / 24.0) * (d.wide + 1.0)
		var h := _surf_raw(o.x + v.x, o.z + v.z)
		low = minf(low, h)
		if h > o.y:
			o.y = h
			a0 = TAU * k / 24.0
	var cap := _surf_biome_at(c).grass_color.darkened(0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cliff") + int(surf_loc.get("seed", 1))
	var tiers: Array[Dictionary] = []
	var r := d.wide
	var mid := Vector3.ZERO
	var y := 0.0
	for k in d.steps.size():
		if k > 0:      # площадка широкая там, где следующий подъём, и узкая с другой стороны
			var s := (d.shelf + 0.5) * 0.5
			if r - s < 4.5:
				break
			mid -= _clf_dir(a0 + CLF_TURN * k) * (d.shelf - s)
			r -= s
		y += d.steps[k]
		tiers.append({"at": mid, "r": r, "y": y})
	var nd := Node3D.new()
	nd.name = "Cliff"
	nd.position = o
	world_root.add_child(nd)
	var body := StaticBody3D.new()
	body.collision_layer = 1 | ROCK_LAYER
	body.set_meta("climb", true)
	nd.add_child(body)
	var near := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "e": PackedVector2Array()}
	var far := near.duplicate(true)
	var tall: Array = []
	for k in tiers.size():
		var t: Dictionary = tiers[k]
		var bottom: float = low - o.y - 1.5 if k == 0 else float(tiers[k - 1]["y"]) - 0.6
		var n := maxi(5, roundi(TAU * (float(t["r"]) - 1.8) / 3.1))
		var turn := rng.randf() * TAU
		_clf_rock(near, far, body, t["at"], float(t["r"]) - 1.1, bottom, t["y"], 10, d.stone, cap, rng)      # середина
		for i in n:
			var w := rng.randf_range(2.1, 2.9)
			var an := turn + TAU * (float(i) + rng.randf_range(-0.14, 0.14)) / float(n)
			var q: Vector3 = (t["at"] as Vector3) + _clf_dir(an) * (float(t["r"]) - w * rng.randf_range(1.0, 1.12))
			var high := float(t["y"]) + rng.randf_range(-0.07, 0.05)
			if not _clf_open(an - a0, k):      # мимо этого места не ходят: здесь стена идёт выше, до чужого уступа или к вершине
				var most: float = float(tiers[-1]["y"]) + 1.5
				for j in range(tiers.size() - 1, k, -1):
					if _clf_open(an - a0, j):
						most = float(tiers[j]["y"]) - 0.9
				var up := most - high
				up *= rng.randf_range(0.45, 1.0) if k < tiers.size() - 1 else rng.randf_range(0.3, 1.0)
				if up > 0.5 and _clf_lane(tiers, a0, q, w, high + up):
					high += up
					q -= _clf_dir(an) * rng.randf_range(0.0, 0.5)
					tall.append([Vector2(q.x, q.z), w * 0.9, high])
			_clf_rock(near, far, body, q, w, bottom, high, 7, d.stone, cap, rng)
		Loading.tick()
	for i in 9:      # низкие камни у подножия, подальше от первого подъёма
		var an := a0 + rng.randf_range(1.0, TAU - 1.0)
		var w := rng.randf_range(1.0, 2.0)
		var q := _clf_dir(an) * (d.wide + rng.randf_range(-0.6, 0.5))
		var g := _surf_raw(o.x + q.x, o.z + q.z) - o.y
		_clf_rock(near, far, body, q, w, g - 1.5, g + rng.randf_range(0.5, 1.9), 6, d.stone, cap, rng)
	var mi := MeshInstance3D.new()
	mi.mesh = _clf_mesh(near, cap)
	mi.mesh.surface_set_material(0, _pw_mat())
	mi.visibility_range_end = CLF_NEAR
	nd.add_child(mi)
	if d.tree:      # крона для дали
		var top: Vector3 = (tiers[-1]["at"] as Vector3) - _clf_dir(a0 + CLF_TURN * float(tiers.size() - 1)) * 3.4 + Vector3(0, tiers[-1]["y"], 0)
		for b: Array in [[Vector3(0, 5.6, 0), 2.6], [Vector3(1.5, 4.7, 0.4), 1.8], [Vector3(-1.4, 4.9, -0.6), 1.9]]:
			_clf_ball(far, top + b[0], b[1], Color(0.3, 0.52, 0.24))
	var fi := MeshInstance3D.new()
	fi.mesh = _clf_mesh(far, cap)
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/great_tree.gdshader")
	fm.set_shader_parameter("far_seen", d.far_seen)
	fi.mesh.surface_set_material(0, fm)
	fi.visibility_range_begin = CLF_NEAR
	fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nd.add_child(fi)
	var trees: Array[Vector2i] = []
	var m := ceili(d.wide / CELL) + 2
	for cy in range(-m, m + 1):
		for cx in range(-m, m + 1):
			var q := c + Vector2i(cx, cy)
			if Vector2(cx, cy).length() * CELL < d.wide + 2.5 and _axe_hide(q):
				trees.append(q)
	var props: Array[Vector2i] = []
	var under: Array[Vector2i] = []      # все клетки под скалой: мобы тут не заводятся
	for cy in range(-m, m + 1):
		for cx in range(-m, m + 1):
			var q := c + Vector2i(cx, cy)
			if Vector2(cx, cy).length() * CELL < d.wide and not surf_props.has(q):
				surf_props[q] = "rock"
				props.append(q)
			if Vector2(cx, cy).length() * CELL < d.wide:
				nomob_cells[q] = true
				under.append(q)
	cliff = {"cell": c, "o": o, "node": nd, "props": props, "tiers": tiers, "a0": a0, "trees": trees, "under": under, "tall": tall}
	if d.on_map:
		surf_marks.append({"cell": c, "kind": "cliff", "radius": ceili(d.wide / CELL)})
	_clf_top_things(d, nd)
	_clf_purge()

# по этой стороне площадки ходят: от подъёма на ярус k до следующего; наверху открыт край над подъёмом
static func _clf_open(a: float, k: int) -> bool:
	return absf(angle_difference(a, CLF_TURN * (float(k) + 0.5))) < CLF_TURN * 0.5 + (0.62 if k < 4 else 1.1)

# высокий столб не заслоняет ни одну стену, на которую лезут: верёвке и рукам нужно ровное место перед ней и за краем
static func _clf_lane(tiers: Array[Dictionary], a0: float, q: Vector3, w: float, high: float) -> bool:
	for k in range(1, tiers.size()):
		if high < float(tiers[k - 1]["y"]) + 0.3:
			continue
		var v := _clf_dir(a0 + CLF_TURN * float(k))
		var l := q - (tiers[k]["at"] as Vector3)
		var along := clampf(l.dot(v), float(tiers[k]["r"]) - 3.6, float(tiers[k]["r"]) + 2.5)
		if Vector2(l.x - v.x * along, l.z - v.z * along).length() < w + 1.5:
			return false
	return true

# каменный столб: бока почти отвесные, верх ровный — на нём стоят
func _clf_rock(near: Dictionary, far: Dictionary, body: StaticBody3D, at: Vector3, r: float, y0: float, y1: float, sides: int, stone: Color, cap: Color, rng: RandomNumberGenerator) -> void:
	var pl: Array[Plane] = []
	var spin := rng.randf() * TAU
	for i in sides:
		var a := spin + TAU * (float(i) + rng.randf_range(-0.22, 0.22)) / float(sides)
		var v := _clf_dir(a) + Vector3(0, rng.randf_range(0.02, 0.09), 0)
		v = v.normalized()
		pl.append(Plane(v, v.dot(Vector3(at.x, y1, at.z)) + r * rng.randf_range(0.93, 1.0)))
	for i in 3 if y1 - y0 > 5.0 and sides < 9 else 0:      # сколы пониже края
		var a := rng.randf() * TAU
		var v := (_clf_dir(a) + Vector3(0, rng.randf_range(-0.35, 0.35), 0)).normalized()
		pl.append(Plane(v, v.dot(Vector3(at.x, lerpf(y0, y1, rng.randf_range(0.3, 0.75)), at.z)) + r * rng.randf_range(0.86, 0.94)))
	pl.append(Plane(Vector3.UP, y1))
	pl.append(Plane(Vector3.DOWN, -y0))
	var faces := AnimeRock._faces(pl)
	var k := rng.randf_range(0.9, 1.08)
	var col := Color(stone.r * k, stone.g * k, stone.b * k)
	AnimeRock._bevel(near, pl, faces, 0.16, rng, col, 1.0)
	var pts := {}
	for i: int in faces:
		var poly: Array = faces[i]
		for e: Array in poly:
			pts[(e[0] as Vector3).snapped(Vector3.ONE * 0.01)] = true
		if i < pl.size() - 1:
			var fc := cap if pl[i].normal.y > 0.9 else col
			for j in range(1, poly.size() - 1):
				AnimeRock._tri(far, poly[0][0], poly[j][0], poly[j + 1][0], pl[i].normal, pl[i].normal, pl[i].normal, fc, fc, fc, 0, 0, 0)
	var sh := ConvexPolygonShape3D.new()
	sh.points = PackedVector3Array(pts.keys())
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)

static func _clf_ball(far: Dictionary, at: Vector3, r: float, col: Color) -> void:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 1.7
	sm.radial_segments = 9
	sm.rings = 4
	var a := sm.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		if (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]).length() > 0.0001:
			AnimeRock._tri(far, at + v[ix[i]], at + v[ix[i + 1]], at + v[ix[i + 2]], n[ix[i]], n[ix[i + 1]], n[ix[i + 2]], col, col, col, 0, 0, 0)

static func _clf_mesh(o: Dictionary, cap: Color) -> ArrayMesh:
	var u1 := PackedVector2Array()
	u1.resize((o["v"] as PackedVector3Array).size())
	u1.fill(Vector2(cap.r, cap.g))
	var u2: PackedVector2Array = (o["e"] as PackedVector2Array).duplicate()
	for i in u2.size():
		u2[i] = Vector2(cap.b, u2[i].x)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = o["v"]
	arr[Mesh.ARRAY_NORMAL] = o["n"]
	arr[Mesh.ARRAY_COLOR] = o["c"]
	arr[Mesh.ARRAY_TEX_UV] = u1
	arr[Mesh.ARRAY_TEX_UV2] = u2
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.index()
	return st.commit()

func _clf_top_things(d: CliffDef, nd: Node3D) -> void:
	var top: Dictionary = (cliff["tiers"] as Array)[-1]
	var mid: Vector3 = (top["at"] as Vector3) + Vector3(0, top["y"], 0)
	var back := -_clf_dir(float(cliff["a0"]) + CLF_TURN * float((cliff["tiers"] as Array).size() - 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cliff green") + int(surf_loc.get("seed", 1))
	var land := _surf_biome_at(cliff["cell"])
	if d.tree:
		var at := mid + back * 3.4 - Vector3(0, 0.15, 0)
		if _clf_plant(nd, land, 0, at, 8.0, rng):
			var post := StaticBody3D.new()
			var cy := CylinderShape3D.new()
			cy.radius = 0.35
			cy.height = 3.0
			var cs := CollisionShape3D.new()
			cs.shape = cy
			cs.position = at + Vector3(0, 1.5, 0)
			post.add_child(cs)
			nd.add_child(post)
	for t: Array in cliff["tall"]:      # кусты на выступах, куда не ходят
		if rng.randf() < 0.3 and float(t[2]) < float(top["y"]) - 2.0:
			_clf_plant(nd, land, 1, Vector3((t[0] as Vector2).x, float(t[2]) - 0.08, (t[0] as Vector2).y), rng.randf_range(1.0, 1.6), rng)
	if d.grass > 0.0:
		_clf_grass(d, nd, rng)
	if poi_done.has(_clf_key()):
		return
	var n := interacts.size()
	_spawn_chest(cliff["cell"] + Vector2i(ceili(d.wide / CELL) + 1, 0), d.chest)
	if interacts.size() == n:
		return
	var it: Dictionary = interacts[-1]
	var p := nd.position + mid + back.rotated(Vector3.UP, 1.5) * 1.4
	(it["node"] as Node3D).position = p
	var m := (it["node"] as Node3D).get_node_or_null("Model") as Node3D
	if m != null:
		m.rotation.y = atan2(-back.x, -back.z)
	it["pos"] = p + Vector3(0, 0.5, 0)
	it["poi"] = _clf_key()
	cliff["chest"] = it
	if d.glint:
		var g := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		g.mesh = qm
		var gm := ShaderMaterial.new()
		gm.shader = load("res://shaders/cliff_glint.gdshader")
		gm.set_shader_parameter("tint", d.glint_color)
		g.material_override = gm
		g.position = p - nd.position + Vector3(0, 1.3, 0)
		g.extra_cull_margin = 30.0
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nd.add_child(g)
		cliff["glint"] = g

# дерево (0) или куст (1) здешней породы ростом high
func _clf_plant(nd: Node3D, land: SurfaceBiomeDef, what: int, at: Vector3, high: float, rng: RandomNumberGenerator) -> bool:
	var of: Array = (_fy_lands.get(land.id, {}) as Dictionary).get("trees", []).map(func(t: Array) -> TreeDef: return t[0])
	of = of.filter(func(f: FairyTreeDef) -> bool: return f.plant == what and f.tall < 16.0 and (what == 1 or f.hang < 0.2 and f.crown_form != 4))
	if what == 0:      # на маленькой вершине крона не должна лежать на земле
		of.sort_custom(func(f: FairyTreeDef, g: FairyTreeDef) -> bool: return f.crown_tall < g.crown_tall)
		of = of.slice(0, 2)
	if of.is_empty() and what == 0:
		of = Array(land.trees)
	if of.is_empty():
		return false
	var td: TreeDef = of[rng.randi() % of.size()]
	var set_ := _tree_pair(_tree_shape(td, td.resource_path + "#0"), land, true).filter(func(m: Variant) -> bool: return m != null)
	if set_.is_empty():
		return false
	var tr := Node3D.new()
	tr.position = at
	tr.rotation.y = rng.randf() * TAU
	tr.scale = Vector3.ONE * minf(high / maxf(0.5, (set_[0] as Mesh).get_aabb().end.y), 1.2)
	var edge := [0.0, 45.0, 120.0]
	for i in set_.size():
		var mi := MeshInstance3D.new()
		mi.mesh = set_[i]
		mi.visibility_range_begin = edge[i]
		mi.visibility_range_end = edge[i + 1] if i + 1 < set_.size() else 0.0
		tr.add_child(mi)
	nd.add_child(tr)
	return true

# травинки на площадках
func _clf_grass(d: CliffDef, nd: Node3D, rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var v := _clf_dir(rng.randf() * TAU)
		var side := Vector3(-v.z, 0, v.x) * 0.028
		var o := _clf_dir(rng.randf() * TAU) * rng.randf() * 0.2
		var h := rng.randf_range(0.28, 0.5)
		var m := o + v * 0.05 + Vector3(0, h * 0.6, 0)
		var e := o + v * rng.randf_range(0.14, 0.24) + Vector3(0, h, 0)
		for f: Array in [[o - side, 0.0], [o + side, 0.0], [m + side * 0.8, 0.6], [o - side, 0.0], [m + side * 0.8, 0.6], [m - side * 0.8, 0.6], [m - side * 0.8, 0.6], [m + side * 0.8, 0.6], [e, 1.0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0, f[1]))
			st.add_vertex(f[0])
	var spots: Array[Transform3D] = []
	var ts: Array = cliff["tiers"]
	for k in ts.size():
		var c: Vector3 = ts[k]["at"]
		var r := float(ts[k]["r"]) - 0.75
		for i in int(r * r * PI * 2.2 * d.grass):
			var p := c + _clf_dir(rng.randf() * TAU) * r * sqrt(rng.randf())
			if k + 1 < ts.size() and Vector2(p.x - ts[k + 1]["at"].x, p.z - ts[k + 1]["at"].z).length() < float(ts[k + 1]["r"]) + 0.1:
				continue
			if (cliff["tall"] as Array).any(func(t: Array) -> bool: return Vector2(p.x, p.z).distance_to(t[0]) < float(t[1]) * 1.1):
				continue
			spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.25)), Vector3(p.x, float(ts[k]["y"]) - 0.08, p.z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cliff_grass.gdshader")
	mat.set_shader_parameter("tint", _surf_biome_at(cliff["cell"]).grass_color)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	nd.add_child(mi)

func _clf_key() -> String:
	return "cliff:" + _poi_key(cliff["cell"])

# внутри камня ничего не растёт и никто не стоит с начала мира
func _clf_purge() -> void:
	interacts = interacts.filter(func(it: Dictionary) -> bool:
		if String(it["kind"]) != "plant" or _clf_tier(it["pos"], INF) < 0:
			return true
		it["used"] = true
		if is_instance_valid(it.get("node")):
			(it["node"] as Node).queue_free()
		return false)

func _wk_things_back() -> void:
	super()
	if not cliff.is_empty():
		_clf_purge()

# ───── ЧТО ПОД НОГАМИ ─────

# самый высокий ярус под точкой, который не выше most; -1 — мимо скалы
func _clf_tier(p: Vector3, most: float) -> int:
	if cliff.is_empty():
		return -1
	var l := p - (cliff["o"] as Vector3)
	var ts: Array = cliff["tiers"]
	for k in range(ts.size() - 1, -1, -1):
		var at: Vector3 = ts[k]["at"]
		if float(ts[k]["y"]) <= most and Vector2(l.x - at.x, l.z - at.z).length() < float(ts[k]["r"]) - 0.3:
			return k
	return -1

func _surf_h(p: Vector3) -> float:
	var h := super(p)
	if cliff.is_empty():
		return h
	var o: Vector3 = cliff["o"]
	var most := p.y - o.y + 1.2
	var k := _clf_tier(p, most)
	if k >= 0:
		h = maxf(h, o.y + float((cliff["tiers"] as Array)[k]["y"]))
	if Vector2(p.x - o.x, p.z - o.z).length() < 20.0:
		for t: Array in cliff["tall"]:
			if float(t[2]) <= most and Vector2(p.x - o.x, p.z - o.z).distance_to(t[0]) < float(t[1]):
				h = maxf(h, o.y + float(t[2]))
	return h

func _on_build(p: Vector3) -> bool:
	return super(p) or _clf_tier(p, INF) >= 0

# верёвку предлагаем и без неё в руке: это скала, а не дом
func _rope_scan(p: Vector3, d: Vector3, reach_up: float, reach_down: float) -> Dictionary:
	var out := super(p, d, reach_up, reach_down)
	if not out.is_empty() and _clf_tier(out["anchor"], INF) >= 0:
		out["terrain"] = true
	return out

func _lt_chest(it: Dictionary, at: Vector3, q: int) -> bool:
	if not cliff.is_empty() and String(it.get("poi", "")) == _clf_key() and _clfd().umbrella and CFG.umbrella and not _has_umbrella():
		_drop_item(at, _make_umbrella())
	return super(it, at, q)

# ───── БЛЕСК И ВИД ─────

func _crown_tick(delta: float) -> void:
	super(delta)
	_clf_t += delta
	if cliff.is_empty() or player == null or _clf_t < 0.3:
		return
	_clf_t = 0.0
	var g: Node3D = cliff.get("glint")
	if is_instance_valid(g):
		g.visible = not poi_done.has(_clf_key()) and not bool((cliff["chest"] as Dictionary).get("open", false))
	var s: Dictionary = sv["cliff"]
	if not bool(s.get("seen", false)) and player.is_on_floor():
		var ts: Array = cliff["tiers"]
		if _clf_tier(player.global_position, INF) == ts.size() - 1 and player.global_position.y - 0.9 > (cliff["o"] as Vector3).y + float(ts[-1]["y"]) - 0.5:
			s["seen"] = true
			if _clfd().view > 0.0:
				_reveal_places(cliff["cell"], _clfd().view)
			_say(_clf_next())

# куда отсюда пойти дальше: ближайшее заметное место
func _clf_next() -> String:
	var best := INF
	var out := "Отсюда видно далеко"
	for m: Dictionary in surf_marks:
		var v := Vector2((m["cell"] as Vector2i) - (cliff["cell"] as Vector2i))
		var l := v.length() * CELL
		if String(m["kind"]) not in CLF_NEXT or l < 50.0 or l > 500.0:
			continue
		if String(m["kind"]) == "ravine":      # расщелина — пара утёсу
			l = 0.0
		var nm := String(call("_map_mark_name", m))
		if l < best and nm != "":
			best = l
			out = "Отсюда видно далеко: {side} {name}".replace("{side}", GOAL_SIDES[posmod(int(round(v.angle() / (PI * 0.25))), 8)]).replace("{name}", nm)
	return out

# ───── ПРАВКИ НА ХОДУ ─────

func _sand_hot() -> void:
	super()
	if not surface or try_biome != null or Game.nature_only() or not OS.has_feature("editor") or not FileAccess.file_exists(CLF_FILE):
		return
	if _clf_md != FileWatch.md5(CLF_FILE):
		_clf_d = Game.reread(CLF_FILE) as CliffDef
		_clf_build()
