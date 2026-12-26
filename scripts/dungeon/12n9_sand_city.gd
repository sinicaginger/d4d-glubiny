extends "res://scripts/dungeon/12n8_castles.gd"
# ГОРОД В ПЕСКАХ: в небе над пустыней висит вверх ногами город-мираж, его видно за километр. Прямо под ним из песка торчат купола
# настоящего города, в большом куполе — вход. Настройки — config/sand_city.tres (SandCityDef), форма — scripts/common/sand_city_mesh.gd,
# мираж — shaders/mirage.gdshader, камень — материалы замков (castle_look.gd) в цветах песчаника.
# Ставится последним, на готовый мир, со своим счётчиком случайностей: остальной мир от него не меняется.

const SAND_FILE := "res://config/sand_city.tres"
const SAND_R := 54.0          # м: в этом круге торчат купола

var sand_city: Dictionary = {}   # o (середина на земле города), y (песок в середине), cell, node, door; пусто — города нет
var _sand_d: SandCityDef = null
var _sand_mesh: SandCityMesh = null
var _sand_md := ""
var _sand_mi: Array[MeshInstance3D] = []   # мираж: место и цвет
var _sand_mat: Array[ShaderMaterial] = []
var _sand_cst: CastleLook = null
var _sand_k := -1.0           # насколько мираж проступил; −1 — ещё не знаем
var _sand_t := 0.0

func _sand_def() -> SandCityDef:
	if _sand_d == null:
		_sand_d = load(SAND_FILE) as SandCityDef if ResourceLoader.exists(SAND_FILE) else null
		if _sand_d == null:
			_sand_d = SandCityDef.new()
			_sand_d.enabled = false
	return _sand_d

func _surf_stations_build() -> void:
	super()
	_sand_build()
	if not Game.nature_only():
		_gather_put(true)

# ───── МЕСТО ─────

# середина самого большого ровного и пустого куска пустыни
func _sand_spot() -> Vector2i:
	return _place_spot("desert", "sand_city", SAND_R)

# то же для любой земли: биом, где в сохранении помнить место, радиус в метрах
func _place_spot(land: String, key: String, rad: float) -> Vector2i:
	var bi := -1
	var bs := _surf_biomes()
	for i in bs.size():
		if bs[i].id == land:
			bi = i
	if bi < 0:
		return Vector2i(-1, -1)
	# однажды поставленное не переезжает, что бы ни появилось вокруг
	var was: Array = sv.get(key, [])
	if was.size() == 3 and int(was[2]) == MAP_W and surf_bmap[int(was[1]) * MAP_W + int(was[0])] == bi:
		return Vector2i(int(was[0]), int(was[1]))
	var r := int(rad / CELL)
	var taken := []   # находки и прочая мелочь: лучше мимо, но можно и рядом
	for m: Dictionary in surf_marks:
		if not m.has("castle"):
			taken.append([Vector2(m["cell"] as Vector2i), 4.0 if m.has("find") else maxf(14.0, float(m.get("radius", 0)) + 4.0), 8.0 if m.has("find") else 60.0])
	if key != "sand_city":   # чудеса ложатся позже города, но раньше остальных мест
		for p: Vector3 in (get("_wd_spots") as Dictionary).values():
			taken.append([Vector2(_cell_of(p)), 6.0, 60.0])
	# сюда нельзя совсем: замки, деревни, приюты, захваченные места
	var shut := []
	for p: Dictionary in castles:
		shut.append([Vector2(p["cell"] as Vector2i), float(p["half"]) / CELL + r + 4.0])
	for m: Dictionary in captured_places + shelters + surf_villages:
		if m.get("cell") is Vector2i:
			shut.append([Vector2(m["cell"] as Vector2i), r + 12.0])
	for c: Vector2i in _busy_cells():
		shut.append([Vector2(c), r + 12.0])
	var best := Vector2i(-1, -1)
	var top := -INF
	for y in range(r, MAP_H - r, 6):
		for x in range(r, MAP_W - r, 6):
			var i := y * MAP_W + x
			if surf_bmap[i] != bi or pool_map[i] == 1 or surf_reach[i] == 0 or grid[i] != FLOOR:
				continue
			var at := Vector2(x, y)
			if shut.any(func(t: Array) -> bool: return at.distance_to(t[0]) < float(t[1])):
				continue
			var s := 0.0
			for t: Array in taken:
				s -= clampf(1.0 - (at.distance_to(t[0]) - float(t[1])) / r, 0.0, 1.0) * float(t[2])
			s -= at.distance_to(Vector2(village_cell)) * CELL * 0.01   # ближе к дому: мираж должно быть видно с начала игры
			if s < top - 70.0:
				continue
			var lo := INF
			var hi := -INF
			for dy in range(-r, r + 1, 6):
				for dx in range(-r, r + 1, 6):
					if dx * dx + dy * dy > r * r:
						continue
					var j := (y + dy) * MAP_W + x + dx
					lo = minf(lo, floor_h[j])
					hi = maxf(hi, floor_h[j])
					s += 1.0 if surf_bmap[j] == bi else -2.0
					if pool_map[j] == 1:
						s -= 3.0
					if surf_road[j] == 1:
						s -= 4.0
					if s < top - 90.0:
						break
			s -= maxf(0.0, hi - lo - 9.0) * 2.0
			if s > top and not _sand_bridge(x, y, r):
				top = s
				best = Vector2i(x, y)
	return best if top > -40.0 else Vector2i(-1, -1)

# над этим местом проходит эстакада
func _sand_bridge(x: int, y: int, r: int) -> bool:
	for dy in range(-r, r + 1, 4):
		for dx in range(-r, r + 1, 4):
			if dx * dx + dy * dy <= r * r and float(call("_sw_y", (x + dx) * CELL, (y + dy) * CELL)) > -1000.0:
				return true
	return false

# ───── ПОСТРОЙКА ─────

func _sand_build() -> void:
	surf_caves = surf_caves.filter(func(cv: Dictionary) -> bool: return not cv.has("sand"))
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return not m.has("sand"))
	if sand_city.has("node") and is_instance_valid(sand_city["node"]):
		(sand_city["node"] as Node).queue_free()
	for mi in _sand_mi:
		if is_instance_valid(mi):
			mi.queue_free()
	_sand_mi.clear()
	_sand_mat.clear()
	sand_city = {}
	_sand_k = -1.0
	_sand_md = FileAccess.get_md5(SAND_FILE) if FileAccess.file_exists(SAND_FILE) else ""
	var d := _sand_def()
	if not d.enabled or Game.nature_only() or try_biome != null:
		return
	var c := _sand_spot()
	if c.x < 0:
		return
	sv["sand_city"] = [c.x, c.y, MAP_W]
	var p := _cc(c)
	# песок лежит волнами: берём среднюю высоту вокруг большого купола
	var y := 0.0
	for i in 16:
		var a := TAU * i / 16.0
		y += _surf_raw(p.x + cos(a) * 19.0, p.z + sin(a) * 19.0) / 16.0
	sand_city = {"cell": c, "o": Vector3(p.x, y - d.deep, p.z), "y": y}
	_sand_mesh = SandCityMesh.build(d.shape_seed)
	_sand_real(d)
	_sand_mirage(d)

func _sand_real(d: SandCityDef) -> void:
	var low := INF
	var o: Vector3 = sand_city["o"]
	for i in 200:
		var a := i * 2.4
		var r := sqrt(i / 200.0) * 72.0
		low = minf(low, _surf_raw(o.x + cos(a) * r, o.z + sin(a) * r))
	var m := SandCityMesh.build(d.shape_seed)
	m.cut_below(low - o.y - 1.0)
	var look := CastleDef.new()
	# сами картинки кирпича и сланца тёмно-серые: чтобы на свету вышел выбранный цвет, оттенок берётся светлее
	look.stone = d.stone * 1.55
	look.roof = d.roof * 2.1
	_sand_cst = CastleLook.new(_castles_cfg() if _castles_cfg() != null else CastlesDef.new())
	var nd := Node3D.new()
	nd.name = "SandCity"
	nd.position = o
	if d.gate:
		_sand_gate(d, look, nd)
	_sand_node(m, look, nd)
	world_root.add_child(nd)
	sand_city["node"] = nd
	sand_city["tris"] = m.hard.size() / 3
	# сквозь купола враги пути не ищут
	for t in m.tops:
		var w := Vector3(o.x + t.x, 0.0, o.z + t.z)
		if o.y + t.y < _surf_raw(w.x, w.z):
			continue
		var n := int(ceilf(t.w * 1.3 / CELL))
		var cc := Vector2i(floori(w.x / CELL), floori(w.z / CELL))
		for dy in range(-n, n + 1):
			for dx in range(-n, n + 1):
				if Vector2(dx, dy).length() * CELL < t.w * 1.3 + 0.7:
					nomob_cells[cc + Vector2i(dx, dy)] = true

# сетка с камнем замков и твёрдая форма — внутрь узла to
func _sand_node(m: SandCityMesh, look: CastleDef, to: Node3D) -> void:
	var mesh := ArrayMesh.new()
	var glass := ArrayMesh.new()
	var sand := Color(_surf_biome_at(sand_city["cell"]).grass_color, 1.0)
	for k: String in m.bufs:
		var b: CastleMesh.Buf = m.bufs[k]
		if b.ix.is_empty():
			continue
		var q := glass if k == "glass" else mesh
		q.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b.mesh_arrays())
		q.surface_set_material(q.get_surface_count() - 1, _sand_cst.mat("brick" if k == "wall" else "slate" if k == "dome" else "glass", look, sand))
	for q: ArrayMesh in [mesh, glass]:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		if q == glass:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 400.0
		to.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(m.hard)
	cs.shape = sh
	body.add_child(cs)
	to.add_child(body)

# вход: сторона большого купола, где песок лежит ровнее всего; пол — чуть выше песка, перед ним пологий спуск
func _sand_gate(d: SandCityDef, look: CastleDef, nd: Node3D) -> void:
	var o: Vector3 = sand_city["o"]
	var best := _gate_side(o, SandCityMesh.hall_r, _sand_mesh.tops)
	var gn := _gate_node(best, o, nd, d.window_color)
	_sand_node(SandCityMesh.gate(), look, gn)
	sand_city["door"] = _gate_put(best, "sand_city", "sand", {"id": "sand_city", "name": d.title, "biome": "sand_city", "floors": d.floors, "tier": d.tier, "levels": [], "desc": ""}, d.on_map)

# у круглой постройки с серединой o и радиусом round_at(высота) — сторона, где перед входом ровнее всего
func _gate_side(o: Vector3, round_at: Callable, tops: Array[Vector4], open_view := false) -> Dictionary:
	var home := _cc(village_cell) - o
	var best := {}
	var top := -INF
	for i in 48:
		var a := TAU * i / 48.0
		var fw := Vector3(cos(a), 0, sin(a))
		var sd := Vector3(-fw.z, 0, fw.x)
		var g := _surf_raw(o.x + fw.x * 20.0, o.z + fw.z * 20.0)
		var r := float(round_at.call(g - o.y)) + SandCityMesh.GATE_IN + 0.6
		var hi := -INF
		for z in range(-7, 1):
			for x: float in [-1.8, 0.0, 1.8]:
				var q := o + fw * (r + z) + sd * x
				hi = maxf(hi, _surf_raw(q.x, q.z))
		var y := hi + 0.12
		var s := 0.0
		for z in range(1, 15):
			for x: float in [-1.8, 0.0, 1.8]:
				var q := o + fw * (r + z) + sd * x
				var ramp := y - SandCityMesh.RAMP_LOW * minf(z / SandCityMesh.RAMP, 1.0)
				var dy := _surf_raw(q.x, q.z) - ramp
				s -= maxf(0.0, dy - 0.5) * 2.0 + (maxf(0.0, -dy - 0.2) * 3.0 if z >= 6 else 0.0)   # завалило спуск; спуск обрывается в воздухе
				if surf_props.has(Vector2i(floori(q.x / CELL), floori(q.z / CELL))):
					s -= 3.0
				if _in_water(Vector2i(floori(q.x / CELL), floori(q.z / CELL))):
					s -= 6.0
		for t in tops:   # башни прямо перед входом
			var rel := Vector3(t.x, 0, t.z) - fw * (r + 6.0)
			if rel.length() < t.w * 1.4 + 7.0 and o.y + t.y > y:
				s -= 25.0
		if open_view:   # не упираться в скалу и не висеть над обрывом, и чтобы сюда можно было дойти
			var was := y
			for z in range(8, 31, 2):
				var q := o + fw * (r + z)
				var h := _surf_raw(q.x, q.z)
				var c := _cell_of(q)
				s -= maxf(0.0, h - y - 1.5) * 1.5 + maxf(0.0, absf(h - was) - 1.6) * 3.0 + (4.0 if not _inb(c.x, c.y) or surf_reach[_idx(c.x, c.y)] == 0 else 0.0)
				was = h
		s += fw.dot(home.normalized()) * 4.0
		if s > top:
			top = s
			best = {"fw": fw, "sd": sd, "r": r, "y": y, "score": s}
	best["at"] = Vector3(o.x, 0, o.z) + (best["fw"] as Vector3) * float(best["r"]) + Vector3.UP * float(best["y"])
	return best

func _gate_node(best: Dictionary, o: Vector3, nd: Node3D, light: Color) -> Node3D:
	var fw: Vector3 = best["fw"]
	var gn := Node3D.new()
	gn.name = "Gate"
	gn.transform = Transform3D(Basis(Vector3.UP.cross(fw), Vector3.UP, fw), (best["at"] as Vector3) - o)
	nd.add_child(gn)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 3.6, -1.6)
	l.light_color = light
	l.light_energy = 2.2
	l.omni_range = 9.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
	gn.add_child(l)
	return gn

# записать вход: он ведёт в loc_d; mark — метка, по которой его убирают при перестройке
func _gate_put(best: Dictionary, id: String, mark: String, loc_d: Dictionary, on_map: bool) -> Dictionary:
	var fw: Vector3 = best["fw"]
	var at: Vector3 = best["at"]
	var cell := _cell_of(at - fw * 1.5)
	var front := _cell_of(at + fw * 7.5)
	var it := {"kind": "cave", "loc": loc_d, "cell": cell, "front": front}
	surf_caves.append({mark: true, "cell": cell, "front": front, "loc": id, "mouth": at, "fw": fw, "sd": best["sd"], "hw": SandCityMesh.GATE_ARCH, "it": it})
	if on_map:
		surf_marks.append({mark: true, "cell": cell, "kind": "cave"})
	for z in range(-7, 1):
		for x in range(-3, 4):
			nomob_cells[_cell_of(at + fw * z * 1.6 + (best["sd"] as Vector3) * x * 1.6)] = true
	return {"cell": cell, "pos": at, "fw": fw, "score": best["score"]}

# вышли из города — встать перед его воротами: при постройке мира вход ставится позже, чем выбирается место героя
func _finish_floor() -> void:
	if surface and cave_from.x >= 0:
		for cv: Dictionary in surf_caves:
			if cv.has("sand") and cv["cell"] == cave_from:
				start_cell = cv["front"]
	super()
	if not surface and String(loc.get("id", "")) == "sand_city":
		_sand_halls(_sand_def().shape_seed, Color(0.9, 0.72, 0.46))

# ───── ЗАЛЫ ─────

# в каждом зале висит стеклянная лампа, под стенами лежит нанесённый песок
func _sand_halls(seed_: int, dust: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_, run_floor])
	var heap: Array[Transform3D] = []
	var n := 0
	for f: Dictionary in feats:
		var c := _cell_of(_cc(f["center"]))
		if _walk(c) and not flight_at.has(c):
			_sand_lamp(c, n % 3 == 2)
			n += 1
		for q: Vector2i in _cells_of(f):
			if flight_at.has(q) or _has_prop(q) or pool_map[_idx(q.x, q.y)] != 0 or rng.randf() > 0.4:
				continue
			for d: Vector2i in N4:
				if _tile(q + d) == ROCK:
					var at := _cc(q) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.1)
					var r := rng.randf_range(0.7, 1.5)
					heap.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, rng.randf_range(0.18, 0.5), r)), at))
					break
	if heap.is_empty():
		return
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 14
	ball.rings = 6
	var mt := StandardMaterial3D.new()
	mt.albedo_color = dust
	mt.roughness = 1.0
	ball.material = mt
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ball
	mm.instance_count = heap.size()
	for i in heap.size():
		mm.set_instance_transform(i, heap[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = "SandHeaps"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(mi)

func _sand_lamp(c: Vector2i, teal: bool) -> void:
	var p := _cc(c)
	var top := ceil_h[_idx(c.x, c.y)]
	var hang := minf(p.y + 3.4, top - 0.7)
	if hang < p.y + 2.3:
		return
	var col := Color(biome["glow"]) if teal else Color(biome["light"])
	var root := Node3D.new()
	root.name = "SandLamp"
	root.position = Vector3(p.x, hang, p.z)
	world_root.add_child(root)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.5, 0.34, 0.16)
	brass.roughness = 0.6
	var glass := StandardMaterial3D.new()
	glass.albedo_color = col.darkened(0.3)
	glass.emission_enabled = true
	glass.emission = col
	glass.emission_energy_multiplier = 1.6
	# цепь, крышка, гранёная чаша
	for r: Array in [[0.02, 0.02, top - hang, (top - hang) * 0.5, brass, 5], [0.05, 0.26, 0.16, 0.24, brass, 8], [0.26, 0.2, 0.3, 0.02, glass, 8], [0.2, 0.03, 0.22, -0.24, glass, 8], [0.03, 0.0, 0.14, -0.42, brass, 6]]:
		var m := CylinderMesh.new()
		m.top_radius = r[0]
		m.bottom_radius = r[1]
		m.height = r[2]
		m.radial_segments = r[5]
		m.rings = 0
		m.material = r[4]
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.position.y = r[3]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 1.5
	l.omni_range = 13.0
	l.omni_attenuation = 1.4
	l.position.y = -0.1
	root.add_child(l)

# насколько трудно в городе: как в его земле, но не старше героя больше, чем разрешено
func _land_level(c: Vector2i) -> int:
	var lv := super(c)
	if not sand_city.is_empty() and sand_city.has("door") and c == sand_city["door"]["cell"] and _sand_def().over_hero >= 0:
		return mini(lv, level + _sand_def().over_hero)
	return lv

# в городе все ярусы свои, без чужих пещер
func _setup_zone_biomes() -> void:
	super()
	if String(loc.get("id", "")) == "sand_city":
		zone_themes.clear()
		zone_biomes.clear()

func _sand_mirage(d: SandCityDef) -> void:
	var mesh := _sand_mesh.one_mesh(d.stone, d.roof)
	var o: Vector3 = sand_city["o"]
	for i in 2:
		var mt := ShaderMaterial.new()
		mt.shader = load("res://shaders/mirage.gdshader")
		mt.render_priority = -94 + i   # поверх звёзд и облачного слоя; второй — цвет — сразу за первым
		mt.set_shader_parameter("solid", float(i))
		mt.set_shader_parameter("tall", mesh.get_aabb().size.y)
		var mi := MeshInstance3D.new()
		mi.name = "Mirage%d" % i
		mi.mesh = mesh
		mi.material_override = mt
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16384.0   # шейдер подвигает его к концу дымки: куда смотрит камера, движок сам не поймёт
		mi.visible = false
		world_root.add_child(mi)
		_sand_mi.append(mi)
		_sand_mat.append(mt)
	_sand_hang(d)

func _sand_hang(d: SandCityDef) -> void:
	for mi in _sand_mi:
		mi.transform = Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * d.size), Vector3((sand_city["o"] as Vector3).x, float(sand_city["y"]) + d.height, (sand_city["o"] as Vector3).z))

# ───── КАЖДЫЙ КАДР ─────

func _sand_tick(delta: float) -> void:
	if sand_city.is_empty():
		return
	_sand_t -= delta
	if _sand_t > 0.0:
		return
	_sand_t = 0.1
	_sand_look()
	_sand_note()

# мираж впервые перед глазами
func _sand_note() -> void:
	var tx := _sand_def().first_note
	if tx == "" or _sand_k < 0.5 or scr != "play" or poi_done.has("sand_note") or _sand_mi.is_empty() or not _sand_mi[0].visible:
		return
	var to := _sand_mi[0].global_position - Vector3(0, _sand_def().height * 0.4, 0) - cam.global_position
	if to.length() > 900.0 or to.normalized().dot(-cam.global_transform.basis.z) < 0.85:
		return
	poi_done.append("sand_note")
	_say(tx, 6.0)

func _sand_look() -> void:
	if sand_city.is_empty() or cam == null or _surf_env == null or _sand_mat.size() < 2 or not is_instance_valid(_sand_mi[0]):
		return
	var d := _sand_def()
	var o: Vector3 = sand_city["o"]
	var eye := cam.global_position
	var far := Vector2(o.x - eye.x, o.z - eye.z).length()
	var dc := _cycle()
	var night := maxf(smoothstep(dc.dusk - 0.03, dc.dusk + 0.01, day_time), 1.0 - smoothstep(dc.dawn - 0.01, dc.dawn + 0.02, day_time))
	if _sand_cst != null:
		_sand_cst.lamp(night)
	# вблизи мираж тает: под ним — только песок и настоящие купола
	var k := smoothstep(d.gone_near, maxf(d.gone_from, d.gone_near + 1.0), far) if d.mirage else 0.0
	_sand_k = k
	for mi in _sand_mi:
		mi.visible = k > 0.01
	if k <= 0.01:
		return
	# цвета — за дымкой: тогда мираж не горит в сумерках и не чернеет днём
	var ex := maxf(0.05, _surf_env.tonemap_exposure)
	var air := _surf_env.fog_light_color.srgb_to_linear() * _surf_env.fog_light_energy
	var a := Vector3(air.r, air.g, air.b)
	var sun := _day_sun()
	var warm := Vector3.ONE
	var to_sun := Vector3(0.4, 0.7, 0.3)
	if sun != null:
		var l := sun.light_color.srgb_to_linear()
		warm = Vector3(l.r, l.g, l.b)
		to_sun = sun.global_transform.basis.z
	var win := d.window_color.srgb_to_linear()
	var lum := a.dot(Vector3(0.3, 0.59, 0.11))
	var dim := a.lerp(Vector3(1.0, 0.86, 0.74) * lum, 0.6)   # тень тёплая: стены светят друг на друга
	for m in _sand_mat:
		m.set_shader_parameter("amount", k)
		m.set_shader_parameter("haze", d.haze)
		m.set_shader_parameter("shimmer", d.shimmer)
		m.set_shader_parameter("melt", d.melt)
		m.set_shader_parameter("to_sun", to_sun)
		m.set_shader_parameter("air", a)
		m.set_shader_parameter("lit", warm * lum * 3.4 * (1.0 - night * 0.6))
		m.set_shader_parameter("shade", dim * 1.05)
		m.set_shader_parameter("lamp", Vector3(win.r, win.g, win.b) * night * d.night_light * 1.1 / ex)

# ───── ПРАВКИ НА ХОДУ ─────

func _sand_hot() -> void:
	if not surface or Game.nature_only() or not OS.has_feature("editor") or not FileAccess.file_exists(SAND_FILE):
		return
	var md := FileAccess.get_md5(SAND_FILE)
	if _sand_md == md:
		return
	Game.reread(SAND_FILE)
	# город ставится на готовый мир, поэтому и место, и форма меняются сразу
	_sand_build()
	_sand_look()
