extends "res://scripts/dungeon/12z9l_chapel.gd"
# УТЁС НА ЛУГУ (config/cliff.tres, CliffDef): ярусы из каменных столбов, площадки идут вокруг скалы вверх.
# Встаёт самым последним на готовый мир, остальное от него не сдвигается. Место помнит sv["cliff"].
# Лезут на него обычным карабканьем (12t_climb.gd, метка "climb") и верёвкой (12h_rope.gd).

const CLF_FILE := "res://config/cliff.tres"
const CLF_TURN := 1.3            # на столько радиан вокруг скалы уходит следующий подъём
const CLF_NEAR := 110.0          # дальше — простая форма, м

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

# перепад земли под скалой; INF — здесь не встать
func _clf_flat(c: Vector2i, most: float) -> float:
	var n := ceili((_clfd().wide + 2.0) / CELL)
	var lo := INF
	var hi := -INF
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			if Vector2(x, y).length() > float(n) + 0.3:
				continue
			var q := c + Vector2i(x, y)
			if not _find_free(q) or not _clf_land(q) or _on_build(_cc(q)):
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
			if l >= d.from_home / CELL and _clf_land(c):
				spots.append([l, c])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for most: float in [2.5, 4.5]:   # мир тесный — можно и на склоне
		for i in spots.size():
			if i % 400 == 0:
				Loading.tick()
			var c: Vector2i = spots[i][1]
			if _find_free(c) and taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= float(t[1])) \
					and _clf_flat(c, most) < INF and not _edge_near(_cc(c), d.wide + 1.0):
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
		nomob_cells.erase(q)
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
	for k in tiers.size():
		var t: Dictionary = tiers[k]
		var bottom: float = low - o.y - 1.5 if k == 0 else float(tiers[k - 1]["y"]) - 0.6
		var n := maxi(5, roundi(TAU * (float(t["r"]) - 1.8) / 3.6))
		var turn := rng.randf() * TAU
		_clf_rock(near, far, body, t["at"], float(t["r"]) - 1.6, bottom, t["y"], 10, d.stone, cap, rng)      # середина
		for i in n:
			var w := rng.randf_range(2.1, 2.9)
			var q: Vector3 = (t["at"] as Vector3) + _clf_dir(turn + TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / float(n)) * (float(t["r"]) - w * rng.randf_range(0.9, 1.05))
			_clf_rock(near, far, body, q, w, bottom, float(t["y"]) + rng.randf_range(-0.07, 0.05), 7, d.stone, cap, rng)
		Loading.tick()
	var mi := MeshInstance3D.new()
	mi.mesh = _clf_mesh(near, cap)
	mi.mesh.surface_set_material(0, _pw_mat())
	mi.visibility_range_end = CLF_NEAR + 20.0
	nd.add_child(mi)
	var fi := MeshInstance3D.new()
	fi.mesh = _clf_mesh(far, cap)
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/great_tree.gdshader")
	fm.set_shader_parameter("far_seen", d.far_seen)
	fi.mesh.surface_set_material(0, fm)
	fi.visibility_range_begin = CLF_NEAR + 20.0
	fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nd.add_child(fi)
	var props: Array[Vector2i] = []
	var m := ceili(d.wide / CELL)
	for cy in range(-m, m + 1):
		for cx in range(-m, m + 1):
			var q := c + Vector2i(cx, cy)
			if Vector2(cx, cy).length() * CELL < d.wide and not surf_props.has(q):
				surf_props[q] = "rock"
				nomob_cells[q] = true
				props.append(q)
	cliff = {"cell": c, "o": o, "node": nd, "props": props, "tiers": tiers, "a0": a0}
	if d.on_map:
		surf_marks.append({"cell": c, "kind": "cliff", "radius": ceili(d.wide / CELL)})
	_clf_top_things(d, nd)
	_clf_purge()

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
	if d.tree:
		var td: TreeDef = null
		for t: Resource in _surf_biome_at(cliff["cell"]).trees:
			td = t as TreeDef if td == null else td
		if td != null:
			var tg := _tree_shape(td, "cliff")
			var pair := _tree_pair(tg, _surf_biome_at(cliff["cell"]), true)
			var tr := Node3D.new()
			tr.position = mid + back * 2.0 - Vector3(0, 0.15, 0)
			tr.scale = Vector3.ONE * 0.75
			for i in 2:
				if pair[i] == null:
					continue
				var mi := MeshInstance3D.new()
				mi.mesh = pair[i]
				if i == 0 and pair[1] != null:
					mi.visibility_range_end = CLF_NEAR
				elif i == 1:
					mi.visibility_range_begin = CLF_NEAR
				tr.add_child(mi)
			nd.add_child(tr)
			var post := StaticBody3D.new()
			var cy := CylinderShape3D.new()
			cy.radius = 0.35
			cy.height = 3.0
			var cs := CollisionShape3D.new()
			cs.shape = cy
			cs.position = tr.position + Vector3(0, 1.5, 0)
			post.add_child(cs)
			nd.add_child(post)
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
	var k := _clf_tier(p, p.y - (cliff["o"] as Vector3).y + 1.2)
	return h if k < 0 else maxf(h, (cliff["o"] as Vector3).y + float((cliff["tiers"] as Array)[k]["y"]))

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
				_say("Отсюда видно далеко. Карта вокруг открылась")

# ───── ПРАВКИ НА ХОДУ ─────

func _sand_hot() -> void:
	super()
	if not surface or try_biome != null or Game.nature_only() or not OS.has_feature("editor") or not FileAccess.file_exists(CLF_FILE):
		return
	if _clf_md != FileWatch.md5(CLF_FILE):
		_clf_d = Game.reread(CLF_FILE) as CliffDef
		_clf_build()
