extends "res://scripts/dungeon/07e_noise_caves.gd"
# ГЛУБИНЫ · НАДМИР: поверхность над подземельями — рельеф из шумов, биомы, деревня, входы в пещеры
# Настройки — res://config/world.tres (WorldDef, биомы — SurfaceBiomeDef). Ход игры (герой, таверна, квесты) — 12b_world.gd.
# Цепочка файлов: 01_data → 02_api → … → 07e → 07f_surface → 08_hazards → … → dungeon.gd.

const SKY_CEIL := 80.0   # «потолок» поверхности: выше любых холмов, грани потолка не рисуются

func _wdef() -> WorldDef:
	return Game.world if Game.world != null else WorldDef.new()

func _surf_biomes() -> Array[SurfaceBiomeDef]:
	var out: Array[SurfaceBiomeDef] = []
	for b: SurfaceBiomeDef in _wdef().biomes:
		if b != null:
			out.append(b)
	if out.is_empty():
		out.append(SurfaceBiomeDef.new())
	return out

func _surf_biome_at(c: Vector2i) -> SurfaceBiomeDef:
	var bs := _surf_biomes()
	if surf_bmap.size() != MAP_W * MAP_H:
		return bs[0]
	var cc := Vector2i(clampi(c.x, 0, MAP_W - 1), clampi(c.y, 0, MAP_H - 1))
	return bs[mini(surf_bmap[_idx(cc.x, cc.y)], bs.size() - 1)]

# ───── ПОСТРОЕНИЕ ─────

func _build_surface() -> void:
	_clear_world()
	surface = true
	var wd := _wdef()
	gen_rng.seed = int(surf_loc.get("seed", 1))
	floor_key = true
	level_boss = false
	level_hunters = false
	boss_alive = false
	traps.clear()
	Engine.time_scale = 1.0
	# биом-основа: словарь первого биома подземелий, цвета — из биомов надмира
	var base: Dictionary = Game.biome(String(Game.biomes.keys()[0]) if not Game.biomes.is_empty() else "crypt").duplicate(true)
	surf_themes.clear()
	for sb: SurfaceBiomeDef in _surf_biomes():
		surf_themes.append({"wall": sb.cliff_color, "floor": sb.grass_color, "cave": sb.cliff_color.darkened(0.08),
			"light": Color(1.0, 0.85, 0.6), "fog": wd.fog_color, "glow": Color(1.0, 0.9, 0.5),
			"pit": base.get("pit", Color(0.1, 0.1, 0.2)), "pn": "вода"})
	biome = base
	biome["mobs"] = (_surf_biomes()[0] as SurfaceBiomeDef).mobs.duplicate()
	theme = surf_themes[0]
	zone_themes.clear()
	zone_biomes.clear()
	_gen_surface_map()
	# служебные карты, как после генерации подземелья
	hole_map = PackedByteArray()
	hole_map.resize(MAP_W * MAP_H)
	hole_map.fill(0)
	ore_map = PackedByteArray()
	ore_map.resize(MAP_W * MAP_H)
	ore_map.fill(0)
	pool_map = PackedByteArray()
	pool_map.resize(MAP_W * MAP_H)
	pool_map.fill(0)
	prefab_mask = PackedByteArray()
	rock_hp.clear()
	doors.clear()
	plates.clear()
	boulders.clear()
	stalactites.clear()
	weak_floors.clear()
	bridge_cells.clear()
	falling_rocks.clear()
	_ensure_reach()   # террасы и обрывы получают марши и лестницы, как в подземелье
	explored = PackedByteArray()
	explored.resize(MAP_W * MAP_H)
	explored.fill(1)   # поверхность видна на карте целиком
	flow_from = Vector2i(-999, -999)
	_surface_env(true)
	_build_geometry(theme)
	_build_collision()
	_spawn_flights()
	_spawn_climbs()
	_surf_props()
	_surf_village()
	_surf_cave_entrances()
	_surf_mobs()
	# старт: у входа, из которого вышли, иначе у таверны
	start_cell = village_cell + Vector2i(0, 3)
	if cave_from.x >= 0:
		for cv: Dictionary in surf_caves:
			if (cv["cell"] as Vector2i) == cave_from:
				start_cell = cv["front"]
	_finish_floor()
	hunt_t = 1.0e9      # охотников на поверхности нет
	cavein_t = 1.0e9    # обвалов тоже
	if cave_from.x >= 0:
		# лицом от входа
		var d := start_cell - cave_from
		player.rotation.y = atan2(-float(d.x), -float(d.y))

# Высоты и биомы. Деревня в центре (ровная), к краю земля поднимается (горы), между — холмы по шуму.
func _gen_surface_map() -> void:
	var wd := _wdef()
	var bs := _surf_biomes()
	var n := MAP_W * MAP_H
	grid = PackedByteArray()
	grid.resize(n)
	grid.fill(FLOOR)
	ceil_h = PackedFloat32Array()
	ceil_h.resize(n)
	ceil_h.fill(SKY_CEIL)
	cave_map = PackedByteArray()
	cave_map.resize(n)
	cave_map.fill(0)
	corr_map = PackedByteArray()
	corr_map.resize(n)
	corr_map.fill(0)
	floor_h = PackedFloat32Array()
	floor_h.resize(n)
	surf_bmap = PackedByteArray()
	surf_bmap.resize(n)
	climb_links.clear()
	feats.clear()
	surf_props.clear()
	surf_caves.clear()
	var hn := FastNoiseLite.new()
	hn.seed = gen_rng.randi()
	hn.frequency = wd.height_freq
	hn.fractal_octaves = 3
	var bn := FastNoiseLite.new()
	bn.seed = gen_rng.randi()
	bn.frequency = wd.biome_freq
	bn.fractal_octaves = 2
	village_cell = Vector2i(MAP_W / 2, MAP_H / 2)
	var vr := float(wd.village_radius)
	# биомы: значения шума делятся на доли по весам (по рангу, чтобы доли были честными)
	var vals := PackedFloat32Array()
	vals.resize(n)
	for y in MAP_H:
		for x in MAP_W:
			vals[_idx(x, y)] = bn.get_noise_2d(float(x), float(y))
	var sorted := vals.duplicate()
	sorted.sort()
	var tw := 0.0
	for b: SurfaceBiomeDef in bs:
		tw += maxf(0.01, b.weight)
	var cuts: Array[float] = []
	var acc := 0.0
	for b: SurfaceBiomeDef in bs:
		acc += maxf(0.01, b.weight) / tw
		cuts.append(sorted[clampi(int(acc * float(n)) - 1, 0, n - 1)])
	for y in MAP_H:
		for x in MAP_W:
			var i := _idx(x, y)
			var dv := Vector2(x, y).distance_to(Vector2(village_cell))
			var bi := 0
			if dv > vr + 3.0:
				while bi < cuts.size() - 1 and vals[i] > cuts[bi]:
					bi += 1
			surf_bmap[i] = bi
	# высоты: средняя биома + холмы, ступенями биома; у деревни ровно 0; к краю подъём
	for y in MAP_H:
		for x in MAP_W:
			var i := _idx(x, y)
			var b: SurfaceBiomeDef = bs[surf_bmap[i]]
			var h := b.base_height + hn.get_noise_2d(float(x), float(y)) * b.hill_height
			var step := maxf(0.5, b.terrace)
			h = floorf(h / step) * step
			var dv := Vector2(x, y).distance_to(Vector2(village_cell))
			if dv < vr:
				h = 0.0
			elif dv < vr + 4.0:
				h = lerpf(0.0, h, (dv - vr) / 4.0)
			var edge := mini(mini(x, y), mini(MAP_W - 1 - x, MAP_H - 1 - y))
			if edge < wd.edge_width:
				h += wd.edge_rise * pow(1.0 - float(edge) / float(wd.edge_width), 2.0)
			floor_h[i] = roundf(h * 2.0) / 2.0
			if edge < 1:
				grid[i] = ROCK   # самый край — стена гор
	# сглаживание: перепад между соседями не больше max_step (вершины срезаются, ямы не трогаем)
	var ms := wd.max_step
	for it in 12:
		var changed := false
		for y in MAP_H:
			for x in MAP_W:
				var i := _idx(x, y)
				var lo := INF
				for d: Vector2i in N4:
					var nx := x + d.x
					var ny := y + d.y
					if nx >= 0 and ny >= 0 and nx < MAP_W and ny < MAP_H:
						lo = minf(lo, floor_h[_idx(nx, ny)])
				if floor_h[i] > lo + ms + 0.01:
					floor_h[i] = lo + ms
					changed = true
		if not changed:
			break
	start_cell = village_cell
	feats.append({"kind": "hall", "center": village_cell, "rect": Rect2i(village_cell - Vector2i(3, 3), Vector2i(7, 7)), "dist": 0})

# ───── НЕБО ─────

var _surf_env: Environment

# Наверху своё окружение (небо, солнце, лёгкая дымка), окружение подземелья (dungeon.tscn) не меняется:
# узлу WorldEnvironment на время подставляется другое Environment.
func _world_env_node() -> WorldEnvironment:
	for ch in get_children():
		if ch is WorldEnvironment:
			return ch
	return null

func _surface_env(on: bool) -> void:
	var wd := _wdef()
	var we := _world_env_node()
	if on:
		if _surf_env == null:
			_surf_env = Environment.new()
		var e := _surf_env
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = wd.sky_top
		sm.sky_horizon_color = wd.sky_horizon
		sm.ground_horizon_color = wd.sky_horizon
		sm.ground_bottom_color = wd.sky_horizon.darkened(0.3)
		var sk := Sky.new()
		sk.sky_material = sm
		e.background_mode = Environment.BG_SKY
		e.sky = sk
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		e.tonemap_exposure = 1.0
		e.glow_enabled = true
		e.glow_intensity = 0.25
		e.glow_bloom = 0.0
		e.fog_enabled = wd.fog_density > 0.0
		e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		e.fog_light_color = wd.fog_color
		e.fog_light_energy = 1.0
		e.fog_density = wd.fog_density
		e.fog_sky_affect = 0.0
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = wd.sky_horizon
		e.ambient_light_energy = wd.ambient
		if we != null:
			we.environment = e
		if not is_instance_valid(sun):
			sun = DirectionalLight3D.new()
			sun.shadow_enabled = true
			sun.directional_shadow_max_distance = 60.0
			add_child(sun)
		sun.visible = true
		sun.light_energy = wd.sun_energy
		sun.light_color = wd.sun_color
		sun.rotation = Vector3(-deg_to_rad(wd.sun_height_deg), deg_to_rad(35.0), 0.0)
		if is_instance_valid(lantern):
			lantern.visible = false
	else:
		if we != null:
			we.environment = env
		if is_instance_valid(sun):
			sun.visible = false
		if is_instance_valid(lantern):
			lantern.visible = true

# ───── ВОКСЕЛЬНЫЕ ПОСТРОЙКИ (деревья, дома, входы) ─────
# Все кубики копятся в _lk_* массивах и сдаются одним мешем (_vox_flush).

func _vox_begin() -> void:
	if _lk_mat == null:
		_lk_prepare()
	_lk_v = PackedVector3Array()
	_lk_nm = PackedVector3Array()
	_lk_c = PackedColorArray()
	_lk_i = PackedInt32Array()

func _vox_flush() -> void:
	if _lk_v.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _lk_v
	arr[Mesh.ARRAY_NORMAL] = _lk_nm
	arr[Mesh.ARRAY_COLOR] = _lk_c
	arr[Mesh.ARRAY_INDEX] = _lk_i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _lk_mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	world_root.add_child(mi)
	_lk_v = PackedVector3Array()

# ящик из кубиков по 0.25 м с лёгкой пестротой (крона, камень)
func _vox_lumpy(mn: Vector3, mx: Vector3, col: Color, rng: RandomNumberGenerator, holes := 0.0) -> void:
	var s := 0.5
	var x := mn.x
	while x < mx.x - 0.01:
		var z := mn.z
		while z < mx.z - 0.01:
			var y := mn.y
			while y < mx.y - 0.01:
				var edge := x <= mn.x + 0.01 or z <= mn.z + 0.01 or x + s >= mx.x - 0.01 or z + s >= mx.z - 0.01 or y + s >= mx.y - 0.01
				if edge and not (holes > 0.0 and rng.randf() < holes):
					var c := col * rng.randf_range(0.85, 1.08)
					c.a = 1.0
					_vox_box(Vector3(x, y, z), Vector3(minf(x + s, mx.x), minf(y + s, mx.y), minf(z + s, mx.z)), c)
				y += s
			z += s
		x += s

func _surf_props() -> void:
	_vox_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = gen_rng.randi()
	var vr := _wdef().village_radius + 2
	for y in range(2, MAP_H - 2):
		for x in range(2, MAP_W - 2):
			var c := Vector2i(x, y)
			if not _walk(c) or Vector2(c).distance_to(Vector2(village_cell)) < float(vr) or flight_at.has(c) or _climb_cell(c):
				continue
			var b := _surf_biome_at(c)
			var r := rng.randf()
			if r < b.tree_chance:
				_surf_tree(c, b, rng)
			elif r < b.tree_chance + b.boulder_chance:
				_surf_boulder(c, b, rng)
	_vox_flush()

func _climb_cell(c: Vector2i) -> bool:
	for cz: Dictionary in climbs:
		if cz.get("a") == c or cz.get("b") == c:
			return true
	return false

func _surf_tree(c: Vector2i, b: SurfaceBiomeDef, rng: RandomNumberGenerator) -> void:
	var p := _cc(c) + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	var th := rng.randf_range(2.5, 4.0)
	_vox_box(Vector3(p.x - 0.25, p.y - 0.2, p.z - 0.25), Vector3(p.x + 0.25, p.y + th, p.z + 0.25), b.trunk_color)
	var cw := rng.randf_range(1.0, 1.5)
	_vox_lumpy(Vector3(p.x - cw, p.y + th - 0.5, p.z - cw), Vector3(p.x + cw, p.y + th + 1.5, p.z + cw), b.leaf_color, rng, 0.12)
	_vox_lumpy(Vector3(p.x - cw * 0.5, p.y + th + 1.5, p.z - cw * 0.5), Vector3(p.x + cw * 0.5, p.y + th + 2.0, p.z + cw * 0.5), b.leaf_color.lightened(0.05), rng, 0.2)
	_static_box(Vector3(p.x, p.y + 1.5, p.z), Vector3(0.6, 3.0, 0.6))
	surf_props[c] = "tree"

func _surf_boulder(c: Vector2i, b: SurfaceBiomeDef, rng: RandomNumberGenerator) -> void:
	var p := _cc(c)
	var w := rng.randf_range(0.6, 0.9)
	var h := rng.randf_range(0.6, 1.3)
	_vox_lumpy(Vector3(p.x - w, p.y - 0.2, p.z - w), Vector3(p.x + w, p.y + h, p.z + w), b.cliff_color.lightened(0.08), rng)
	_static_box(Vector3(p.x, p.y + h * 0.5, p.z), Vector3(w * 2.0, h + 0.2, w * 2.0))
	surf_props[c] = "rock"

# дом: стены с проёмом двери (смотрит на d), двускатная крыша уступами. size — в клетках
func _surf_house(c: Vector2i, size: Vector2i, d: Vector2i, wall: Color, roof: Color, rng: RandomNumberGenerator) -> Vector3:
	var x0 := float(c.x) * CELL + 0.3
	var z0 := float(c.y) * CELL + 0.3
	var x1 := float(c.x + size.x) * CELL - 0.3
	var z1 := float(c.y + size.y) * CELL - 0.3
	var y0 := 0.0
	var wh := 3.0
	var t := 0.5
	var mid := Vector3((x0 + x1) * 0.5, y0, (z0 + z1) * 0.5)
	var door := Vector3(mid.x + float(d.x) * ((x1 - x0) * 0.5), y0, mid.z + float(d.y) * ((z1 - z0) * 0.5))
	var dw := 0.8   # полуширина двери
	# четыре стены (передняя — двумя кусками вокруг двери) + столкновения
	var walls: Array = []
	for side: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var mn: Vector3
		var mx: Vector3
		match side:
			Vector2i(0, -1): mn = Vector3(x0, y0, z0); mx = Vector3(x1, y0 + wh, z0 + t)
			Vector2i(0, 1): mn = Vector3(x0, y0, z1 - t); mx = Vector3(x1, y0 + wh, z1)
			Vector2i(-1, 0): mn = Vector3(x0, y0, z0); mx = Vector3(x0 + t, y0 + wh, z1)
			_: mn = Vector3(x1 - t, y0, z0); mx = Vector3(x1, y0 + wh, z1)
		if side == d:
			if d.x == 0:
				walls.append([mn, Vector3(door.x - dw, mx.y, mx.z)])
				walls.append([Vector3(door.x + dw, mn.y, mn.z), mx])
				walls.append([Vector3(door.x - dw, y0 + 2.2, mn.z), Vector3(door.x + dw, mx.y, mx.z)])
			else:
				walls.append([mn, Vector3(mx.x, mx.y, door.z - dw)])
				walls.append([Vector3(mn.x, mn.y, door.z + dw), mx])
				walls.append([Vector3(mn.x, y0 + 2.2, door.z - dw), Vector3(mx.x, mx.y, door.z + dw)])
		else:
			walls.append([mn, mx])
	for w: Array in walls:
		var a: Vector3 = w[0]
		var b: Vector3 = w[1]
		_vox_lumpy(a, b, wall, rng)
		_static_box((a + b) * 0.5, b - a)
	# тёмный проём
	var dark := Color(0.06, 0.04, 0.03)
	if d.x == 0:
		_vox_box(Vector3(door.x - dw, y0, door.z - 0.05), Vector3(door.x + dw, y0 + 2.2, door.z + 0.05), dark)
	else:
		_vox_box(Vector3(door.x - 0.05, y0, door.z - dw), Vector3(door.x + 0.05, y0 + 2.2, door.z + dw), dark)
	# крыша уступами вдоль длинной стороны
	var along_x := (x1 - x0) >= (z1 - z0)
	var half := ((z1 - z0) if along_x else (x1 - x0)) * 0.5 + 0.4
	var k := 0
	var ry := y0 + wh
	while half > 0.2:
		if along_x:
			_vox_lumpy(Vector3(x0 - 0.4, ry, mid.z - half), Vector3(x1 + 0.4, ry + 0.5, mid.z + half), roof.darkened(0.04 * float(k % 2)), rng)
		else:
			_vox_lumpy(Vector3(mid.x - half, ry, z0 - 0.4), Vector3(mid.x + half, ry + 0.5, z1 + 0.4), roof.darkened(0.04 * float(k % 2)), rng)
		half -= 0.5
		ry += 0.5
		k += 1
	for yy in range(size.y):
		for xx in range(size.x):
			surf_props[c + Vector2i(xx, yy)] = "house"
	return door

func _surf_village() -> void:
	_vox_begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = gen_rng.randi()
	var v := village_cell
	# таверна: 4×3 клетки к северу от площади, дверь на юг
	var tc := v + Vector2i(-2, -5)
	var door := _surf_house(tc, Vector2i(4, 3), Vector2i(0, 1), Color(0.55, 0.42, 0.28), Color(0.55, 0.2, 0.16), rng)
	tavern_cell = _cell_of(door + Vector3(0, 0, 1.0))
	# два жилых дома по бокам
	_surf_house(v + Vector2i(-7, -1), Vector2i(3, 3), Vector2i(1, 0), Color(0.6, 0.55, 0.45), Color(0.35, 0.3, 0.45), rng)
	_surf_house(v + Vector2i(5, -1), Vector2i(3, 3), Vector2i(-1, 0), Color(0.6, 0.55, 0.45), Color(0.3, 0.42, 0.3), rng)
	# колодец посреди площади
	var wp := _cc(v)
	_vox_lumpy(Vector3(wp.x - 0.75, wp.y, wp.z - 0.75), Vector3(wp.x + 0.75, wp.y + 0.8, wp.z + 0.75), Color(0.5, 0.5, 0.52), rng)
	_vox_box(Vector3(wp.x - 0.5, wp.y + 0.6, wp.z - 0.5), Vector3(wp.x + 0.5, wp.y + 0.7, wp.z + 0.5), Color(0.15, 0.3, 0.5))
	_static_box(Vector3(wp.x, wp.y + 0.4, wp.z), Vector3(1.5, 0.8, 1.5))
	surf_props[v] = "well"
	_vox_flush()
	# вывеска и вход в таверну
	var sign := _label3d("Таверна", Color(1.0, 0.85, 0.5), 0.0, 64)
	sign.position = door + Vector3(0, 3.2, 0.4)
	world_root.add_child(sign)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.75, 0.4)
	lamp.light_energy = 1.2
	lamp.omni_range = 6.0
	lamp.position = door + Vector3(0, 2.6, 0.6)
	world_root.add_child(lamp)
	interacts.append({"kind": "tavern", "pos": door + Vector3(0, 1.0, 0.3), "node": sign})
	# доска заданий у таверны
	var bp := door + Vector3(2.6, 0, 1.2)
	_vox_begin()
	_vox_box(Vector3(bp.x - 0.08, 0, bp.z - 0.08), Vector3(bp.x + 0.08, 1.6, bp.z + 0.08), Color(0.35, 0.24, 0.14))
	_vox_box(Vector3(bp.x - 0.7, 1.0, bp.z - 0.06), Vector3(bp.x + 0.7, 1.9, bp.z + 0.06), Color(0.5, 0.36, 0.2))
	for k in 4:
		_vox_box(Vector3(bp.x - 0.6 + 0.32 * k, 1.15 + 0.1 * (k % 2), bp.z + 0.06), Vector3(bp.x - 0.38 + 0.32 * k, 1.5 + 0.1 * (k % 2), bp.z + 0.08), Color(0.92, 0.88, 0.75))
	_vox_flush()
	var bl := _label3d("Доска заданий", Color(0.95, 0.9, 0.75), 0.0, 40)
	bl.position = bp + Vector3(0, 2.3, 0)
	world_root.add_child(bl)
	_static_box(bp + Vector3(0, 0.9, 0), Vector3(1.4, 1.8, 0.2))
	interacts.append({"kind": "board", "pos": bp + Vector3(0, 1.0, 0.4), "node": bl})
	surf_props[_cell_of(bp)] = "board"
	# торговец на площади
	merchant_cell = v + Vector2i(3, 2)
	_spawn_merchant(merchant_cell)
	surf_props[merchant_cell] = "merchant"

# Входы в пещеры: подземелья из config/locations (или world.caves). Чем сложнее, тем дальше от деревни.
func _surf_cave_entrances() -> void:
	var wd := _wdef()
	var locs: Array[LocationDef] = []
	for l: LocationDef in (wd.caves if not wd.caves.is_empty() else Game.locations()):
		if l != null:
			locs.append(l)
	locs.sort_custom(func(a: LocationDef, b: LocationDef) -> bool: return a.tier < b.tier)
	# кандидаты: ровные клетки (3×3 одной высоты), далеко от деревни
	var cands: Array[Vector2i] = []
	for y in range(4, MAP_H - 4):
		for x in range(4, MAP_W - 4):
			var c := Vector2i(x, y)
			if Vector2(c).distance_to(Vector2(village_cell)) < float(wd.cave_min_dist) or surf_props.has(c):
				continue
			var ok := true
			var h := _fh(c)
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var n := c + Vector2i(dx, dy)
					if not _walk(n) or absf(_fh(n) - h) > 0.01 or flight_at.has(n) or surf_props.has(n):
						ok = false
			if ok:
				cands.append(c)
	# по кругу вокруг деревни: следующий вход — в стороне от прошлых, сложные — дальше
	var placed: Array[Vector2i] = []
	for k in locs.size():
		var want := lerpf(float(wd.cave_min_dist), float(MAP_W) * 0.45, float(k) / float(maxi(1, locs.size() - 1)))
		var best := Vector2i(-1, -1)
		var bs := -INF
		for c: Vector2i in cands:
			var md := 999.0
			for p: Vector2i in placed:
				md = minf(md, Vector2(c).distance_to(Vector2(p)))
			if md < float(wd.cave_min_dist) * 0.8:
				continue
			var s := -absf(Vector2(c).distance_to(Vector2(village_cell)) - want) + minf(md, 30.0) * 0.3 + gen_rng.randf() * 2.0
			if s > bs:
				bs = s
				best = c
		if best.x < 0:
			break
		placed.append(best)
		_surf_cave(best, locs[k])

func _surf_cave(c: Vector2i, l: LocationDef) -> void:
	var wd := _wdef()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(l.id)
	# вход смотрит на деревню
	var to_v := Vector2(village_cell - c)
	var d := Vector2i(int(signf(to_v.x)), 0) if absf(to_v.x) > absf(to_v.y) else Vector2i(0, int(signf(to_v.y)))
	var p := _cc(c)
	var stone := _surf_biome_at(c).cliff_color.lightened(0.05)
	_vox_begin()
	var fw := Vector3(d.x, 0, d.y)
	var sd := Vector3(absf(fw.z), 0, absf(fw.x))
	# холм-курган из кубиков и тёмный проём в нём
	_vox_lumpy(p - sd * 2.2 - fw * 2.0 + Vector3(0, -0.3, 0), p + sd * 2.2 - fw * 0.2 + Vector3(0, 3.2, 0), stone, rng, 0.05)
	var lo := p - sd * 2.2 - fw * 2.0
	var hi := p + sd * 2.2 - fw * 0.2
	_static_box((Vector3(minf(lo.x, hi.x), p.y, minf(lo.z, hi.z)) + Vector3(maxf(lo.x, hi.x), p.y + 3.2, maxf(lo.z, hi.z))) * 0.5,
		Vector3(absf(hi.x - lo.x), 3.2, absf(hi.z - lo.z)))
	var dc := p - fw * 0.15
	var dark := Color(0.02, 0.015, 0.02)
	if d.x == 0:
		_vox_box(Vector3(dc.x - 0.9, p.y, dc.z - 0.05), Vector3(dc.x + 0.9, p.y + 2.3, dc.z + 0.05), dark)
	else:
		_vox_box(Vector3(dc.x - 0.05, p.y, dc.z - 0.9), Vector3(dc.x + 0.05, p.y + 2.3, dc.z + 0.9), dark)
	# столбы-факелы по бокам
	for s: float in [-1.0, 1.0]:
		var tp: Vector3 = dc + sd * 1.4 * s + fw * 0.4
		_vox_box(Vector3(tp.x - 0.1, p.y, tp.z - 0.1), Vector3(tp.x + 0.1, p.y + 1.6, tp.z + 0.1), Color(0.3, 0.2, 0.12))
		_vox_box(Vector3(tp.x - 0.14, p.y + 1.6, tp.z - 0.14), Vector3(tp.x + 0.14, p.y + 1.85, tp.z + 0.14), Color(1.0, 0.7, 0.25))
	_vox_flush()
	var fl := l.levels.size() if not l.levels.is_empty() else l.floors
	var rec := 1 + l.tier * wd.levels_per_tier
	var cleared := Game.is_cleared(l.id)
	var lab := _label3d("%s%s\nэтажей %d · уровень %d+" % ["✓ " if cleared else "", l.title, fl, rec],
		Color(0.7, 1.0, 0.7) if cleared else Color(1.0, 0.85, 0.6), 0.0, 44)
	lab.position = p + Vector3(0, 4.0, 0) + fw * 0.2
	world_root.add_child(lab)
	var front := c + d
	interacts.append({"kind": "cave", "pos": _cc(front) + Vector3(0, 1.0, 0) - fw * 0.6, "node": lab, "loc": l.to_dict(), "cell": c})
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			surf_props[c + Vector2i(dx, dy)] = "cave"
	surf_props.erase(front)
	surf_caves.append({"cell": c, "front": front, "loc": l.id})

# Стаи врагов по биомам: подальше от деревни, сила — по опасности биома.
func _surf_mobs() -> void:
	var wd := _wdef()
	var bs := _surf_biomes()
	var keep_fl := floor_level
	for bi in bs.size():
		var b: SurfaceBiomeDef = bs[bi]
		if b.mobs.is_empty():
			continue
		var cells: Array[Vector2i] = []
		for y in range(2, MAP_H - 2):
			for x in range(2, MAP_W - 2):
				var c := Vector2i(x, y)
				if surf_bmap[_idx(x, y)] == bi and _walk(c) and not surf_props.has(c) \
						and Vector2(c).distance_to(Vector2(village_cell)) > float(wd.village_radius + 6):
					cells.append(c)
		if cells.is_empty():
			continue
		floor_level = 1 + b.danger
		for k in b.packs:
			var c0: Vector2i = cells[gen_rng.randi() % cells.size()]
			var kind: String = b.mobs[gen_rng.randi() % b.mobs.size()]
			if not Game.enemy_defs.has(kind):
				continue
			for m in gen_rng.randi_range(2, 3):
				var cc := c0 + Vector2i(gen_rng.randi_range(-1, 1), gen_rng.randi_range(-1, 1))
				if not _walk(cc) or surf_props.has(cc):
					cc = c0
				_spawn_enemy(_cc(cc) + Vector3(gen_rng.randf_range(-0.4, 0.4), 0, gen_rng.randf_range(-0.4, 0.4)), kind)
	floor_level = keep_fl

# ───── МЕШ ПОВЕРХНОСТИ ─────
# Свой быстрый построитель вместо столбиков 07d: верх клетки — четыре плитки по 1 м, бока — там, где сосед ниже.
# Пестрота «по кубику» — из шейдера кубиков (_lk_mat), поэтому вид тот же, что в пещерах.
# Край карты (камень) рисуется стеной на 3 м выше соседней земли.

func _surf_vh(c: Vector2i) -> float:
	if c.x < 0 or c.y < 0 or c.x >= MAP_W or c.y >= MAP_H:
		return -INF
	if _tile(c) != ROCK:
		return _fh(c)
	var mx := -INF
	for d: Vector2i in N8:
		var n := c + d
		if n.x >= 0 and n.y >= 0 and n.x < MAP_W and n.y < MAP_H and _tile(n) != ROCK:
			mx = maxf(mx, _fh(n))
	return mx + 3.0 if mx > -INF else -INF

func _make_chunk_surf(key: Vector2i) -> void:
	if chunk_nodes.has(key):
		var old: Node = chunk_nodes[key]
		if is_instance_valid(old):
			old.queue_free()
		chunk_nodes.erase(key)
	_vox_begin()
	for y in range(key.y, mini(key.y + 8, MAP_H)):
		for x in range(key.x, mini(key.x + 8, MAP_W)):
			var c := Vector2i(x, y)
			var h := _surf_vh(c)
			if h == -INF:
				continue
			var rock := _tile(c) == ROCK
			var th := _theme_at(c)
			var top: Color = (th["wall"] as Color).lightened(0.1) if rock else th["floor"]
			var side: Color = th["wall"]
			var x0 := float(x) * CELL
			var z0 := float(y) * CELL
			for sy in 2:
				for sx in 2:
					var tc := _shade(top, x * 2 + sx, y * 2 + sy, 7, 0.14)
					var a := Vector3(x0 + sx, h, z0 + sy)
					_lk_quad(a, a + Vector3(1, 0, 0), a + Vector3(1, 0, 1), a + Vector3(0, 0, 1), Vector3.UP, tc, tc, tc, tc)
			for d: Vector2i in N4:
				var nh := _surf_vh(c + d)
				if nh == -INF or nh >= h - 0.01:
					continue
				_surf_side(c, d, nh, h, side, top, rock)
	if _lk_v.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _lk_v
	arr[Mesh.ARRAY_NORMAL] = _lk_nm
	arr[Mesh.ARRAY_COLOR] = _lk_c
	arr[Mesh.ARRAY_INDEX] = _lk_i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _lk_mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	world_root.add_child(mi)
	chunk_nodes[key] = mi
	_lk_v = PackedVector3Array()

# бок клетки c в сторону d от lo до hi: полосы по 0.5 м, верхняя — цвета травы (как у блока травы)
func _surf_side(c: Vector2i, d: Vector2i, lo: float, hi: float, side: Color, top: Color, rock: bool) -> void:
	var x0 := float(c.x) * CELL
	var z0 := float(c.y) * CELL
	var x1 := x0 + CELL
	var z1 := z0 + CELL
	var ax: float
	var az: float
	var bx: float
	var bz: float
	if d.x == 1:
		ax = x1; az = z0; bx = x1; bz = z1
	elif d.x == -1:
		ax = x0; az = z1; bx = x0; bz = z0
	elif d.y == 1:
		ax = x1; az = z1; bx = x0; bz = z1
	else:
		ax = x0; az = z0; bx = x1; bz = z0
	var nrm := Vector3(d.x, 0, d.y)
	var y := hi
	var k := 0
	while y > lo + 0.001:
		var b := maxf(lo, y - 0.5)
		var col := top.darkened(0.12) if k == 0 and not rock else _shade(side, c.x * 3 + d.x, c.y * 3 + d.y, k, 0.16)
		if k > 0:
			col = col.darkened(clampf((hi - y) / 10.0, 0.0, 0.4))
		_lk_quad(Vector3(ax, b, az), Vector3(bx, b, bz), Vector3(bx, y, bz), Vector3(ax, y, az), nrm, col, col, col, col)
		y = b
		k += 1
