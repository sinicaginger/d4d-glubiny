extends "res://scripts/dungeon/07g2_slope_rocks.gd"
# ГЛУБИНЫ · РЕАЛИСТИЧНЫЙ ВИД надмира: деревья с корой и листвой, гладкие камни — вместо кубиков.
# Галочка (real) и настройки — res://config/real_look.tres (RealLookDef); та же галочка — в окне «Настройки» (Gfx, ключ real).
# Меши собирает RealMesh (scripts/common/real_mesh.gd). Где что стоит, размеры и столкновения — те же, что у кубиков:
# при переключении в уже расставленных копиях (MultiMesh) меняется только меш.

const RL_CONFIG := "res://config/real_look.tres"

var rl_def: RealLookDef
var rl_kit: RealMesh
var _rl_on := false
var _rl_mtime := 0
var _rl_t := 0.0

func _rl_trees_on() -> bool:
	return _rl_on and rl_def.trees

func _rl_buildings_on() -> bool:
	return _rl_on and rl_def.buildings or AnimeBuild.on()

func _rl_plants_on() -> bool:
	return _rl_on and rl_def.plants

func _rl_rocks_on() -> bool:
	return _rl_on and rl_def.rocks or AnimeRock.on()

# начало сборки мира
func _rl_begin() -> void:
	if rl_def == null:
		rl_def = Gfx.look_def("real") as RealLookDef
		if rl_def == null:
			rl_def = RealLookDef.new()
		rl_kit = RealMesh.new(rl_def)
		_rl_mtime = _rl_time()
	elif _rl_changed():
		_rl_reload()
	_rl_on = bool(Gfx.value("real"))
	_rl_items.clear()
	_rl_builds.clear()

func _rl_time() -> int:
	return int(FileWatch.time(RL_CONFIG)) if OS.has_feature("editor") else 0

func _rl_changed() -> bool:
	var mt := _rl_time()
	if mt == _rl_mtime:
		return false
	_rl_mtime = mt
	return true

# файл поменяли в инспекторе. true — поменялась форма, меши собрать заново
func _rl_reload() -> bool:
	var f := ResourceLoader.load(RL_CONFIG, "", ResourceLoader.CACHE_MODE_IGNORE) as RealLookDef
	var shape := false
	if f == null:
		return false
	for p: Dictionary in f.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p["usage"]) & PROPERTY_USAGE_STORAGE:
			var key: String = p["name"]
			if rl_def.get(key) != f.get(key):
				shape = shape or not key in RealMesh.LOOK
				rl_def.set(key, f.get(key))
	return shape

# ───── ДЕРЕВЬЯ ─────

# меши породы: [ближний, дальний]
func _rl_tree_pair(tg: TreeGen, cl: Array, far: bool) -> Array:
	return rl_kit.tree(tg, cl[0], cl[1], cl[2], far)

func _rl_rock(rd: RockDef, make: Callable, cols: Array) -> ArrayMesh:
	if AnimeRock.on():
		var vg: VoxGrid = make.call(maxf(rd.size.x, rd.size.y) / 16.0 / maxf(rd.voxel_mul, 0.05))
		return AnimeRock.rock(vg, rd, cols, AnimeRock.mat())
	return rl_kit.rock(rd, make, cols)

# простой валун биома (boulder_chance)
func _rl_boulder(rad: Vector3, stone: Color, moss: Color, root := 0.0) -> ArrayMesh:
	var vg := VoxGrid.new()
	var s := maxf(rad.x, rad.z) * 2.0 / (14.0 if AnimeRock.on() else float(rl_def.rock_detail))
	vg.setup(maxf(rad.x, rad.z) + s, rad.y * 1.4 + s, maxf(rad.y * 0.6, root) + s, s)
	# не шар: основная глыба, плечо сбоку и срезанная макушка
	vg.blob(Vector3(0, rad.y * 0.25, 0), rad * Vector3(0.95, 0.85, 0.95), 1)
	vg.blob(Vector3(rad.x * 0.35, rad.y * 0.55, -rad.z * 0.2), rad * Vector3(0.6, 0.6, 0.7), 1)
	vg.blob(Vector3(-rad.x * 0.4, rad.y * 0.1, rad.z * 0.35), rad * Vector3(0.6, 0.55, 0.6), 1)
	vg.lip = maxf(0.2, rad.y * 0.35)
	vg.grow_root(root)
	if AnimeRock.on():
		return AnimeRock.build(vg, [Color.BLACK, stone, stone.darkened(0.15), moss], 2, AnimeRock.mat(), 0.35)
	return rl_kit.stone(vg, [Color.BLACK, stone, stone.darkened(0.15), moss])

# ───── ВХОД В ПЕЩЕРУ ─────

const CAVE_STEP := 0.25   # подробность скалы над входом, м

# гладкая скала с тоннелем вместо столбиков. Только вместе с гладкой землёй: снаружи на скале лежит её материал.
# again — собрать заново (поменялись настройки камней)
func _rl_caves(again := false) -> void:
	var on := sg_on and _rl_rocks_on() and _sg_cube <= 0.0   # в скале из кубиков и вход из кубиков
	for cv: Dictionary in surf_caves:
		if not cv.has("skin"):
			continue
		if again and is_instance_valid(cv.get("real")):
			(cv["real"] as Node3D).queue_free()
			cv.erase("real")
		if on and not cv.has("real"):
			cv["real"] = _rl_cave(cv)
			world_root.add_child(cv["real"])
		if is_instance_valid(cv.get("real")):
			(cv["real"] as Node3D).visible = on
		for mi: Variant in (cv["arch"] as Array) + [cv["skin"]]:
			if is_instance_valid(mi):
				(mi as MeshInstance3D).visible = not on

# рисованные скалы вокруг спокойнее цвета биома: тоннель и обломки им под стать
func _cave_tone(c: Color) -> Color:
	if not AnimeRock.on():
		return c
	var g := c.get_luminance()
	return c.lerp(Color(g * 1.12, g * 1.12, g * 1.28), 0.6)

# плотность скалы в узлах сетки: под верхом скалы (карта высот до того, как прорубили тоннель) и вне тоннеля — камень
func _rl_cave(cv: Dictionary) -> Node3D:
	var root := Node3D.new()
	var m: Vector3 = cv["mouth"]
	var fw: Vector3 = cv["fw"]
	var sd: Vector3 = cv["sd"]
	var hw: float = cv["hw"]
	var ht: float = cv["ht"]
	var stone := _cave_tone(cv["stone"])
	var rock: PackedFloat32Array = cv["rock"]   # полоса карты высот, начинается с rock_z метров
	var rz: float = cv["rock_z"]
	var st := CAVE_STEP
	var area := _cave_rect(m, fw, sd, TUN_SLOT + 1.0, -TUN_LEN - 1.5, 1.5)
	var nx := ceili(area.size.x / st) + 1
	var nz := ceili(area.size.y / st) + 1
	var o := Vector3(area.position.x, m.y - 1.0, area.position.y)
	var top := PackedFloat32Array()
	top.resize(nx * nz)
	var high := 0.0
	for j in nz:
		for i in nx:
			var x := o.x + i * st
			var z := o.z + j * st
			var t := _hm_at(rock, x, z - rz)
			# где снаружи и так стоит земля, скала уходит под неё
			t -= 0.15 * (1.0 - smoothstep(0.0, 0.3, t - _hm_at(surf_hm, x, z)))
			top[j * nx + i] = t
			high = maxf(high, t)
	var ny := ceili((high - o.y) / st) + 3
	var no := FastNoiseLite.new()
	no.seed = hash(cv["loc"])
	no.frequency = 0.45
	no.fractal_octaves = 3
	var den := PackedFloat32Array()
	den.resize(nx * nz * ny)
	var rough := 0.25 + rl_def.rock_rough
	for j in nz:
		for i in nx:
			var x := o.x + i * st - m.x
			var z := o.z + j * st - m.z
			var s := x * sd.x + z * sd.z
			var f := x * fw.x + z * fw.z
			var open := smoothstep(-2.5, 0.5, f)
			var a := pow(absf(s) / (hw * (1.06 + 0.1 * open)), 2.8)
			var roof := ht + 0.25 * open
			var bed := m.y + 0.03 - maxf(0.0, f - 0.2) * 0.8 + no.get_noise_3d(x, 40.0, z) * 0.1
			for k in ny:
				var y := o.y + k * st
				var q := (k * nz + j) * nx + i
				var up := top[j * nx + i] - y
				var h := maxf(y - m.y, 0.0) / roof
				var tun := (sqrt(a + h * h) - 1.0) * hw + no.get_noise_3d(x, y, z) * rough
				tun = maxf(tun, -TUN_LEN - f)
				den[q] = maxf(minf(up, tun), bed - y) / st + 0.5
	var net := RealMesh.nets(den, nx, ny, nz)
	var v: PackedVector3Array = net[0]
	var ix: PackedInt32Array = net[1]
	var tone := FastNoiseLite.new()
	tone.frequency = 0.5
	var cc := PackedColorArray()
	cc.resize(v.size())
	var kind := PackedFloat32Array()   # меньше нуля — стена тоннеля
	kind.resize(v.size())
	for i in v.size():
		v[i] = o + v[i] * st
		var f := (v[i] - m).dot(fw)
		# стены тоннеля и ободок вокруг устья — камень, остальное — материал земли, как у скалы вокруг
		var sx := absf((v[i] - m).dot(sd)) / (hw * 1.16)
		var hh := maxf(v[i].y - m.y, 0.0) / (ht + 0.25)
		kind[i] = maxf(pow(minf(sx, 3.0), 2.8) + hh * hh - 1.3, (f - 0.4) * 2.0)
		var c := stone.darkened(0.12 + tone.get_noise_3dv(v[i]) * 0.2).darkened(_cave_dark(f))
		cc[i] = Color(c, 0.0)
	var nn := RealMesh.normals(v, ix)
	var out_i := PackedInt32Array()
	var in_i := PackedInt32Array()
	for i in range(0, ix.size(), 3):
		# по границе треугольник режется: край проёма ровный, без зубцов
		var ins := PackedInt32Array()
		var outs := PackedInt32Array()
		for k in 3:
			var a := ix[i + k]
			var b := ix[i + (k + 1) % 3]
			(ins if kind[a] < 0.0 else outs).append(a)
			if (kind[a] < 0.0) != (kind[b] < 0.0):
				var t := kind[a] / (kind[a] - kind[b])
				ins.append(v.size())
				outs.append(v.size())
				v.append(v[a].lerp(v[b], t))
				nn.append(nn[a].lerp(nn[b], t).normalized())
				cc.append(cc[a].lerp(cc[b], t))
		for k in range(1, ins.size() - 1):
			in_i.append_array([ins[0], ins[k], ins[k + 1]])
		for k in range(1, outs.size() - 1):
			out_i.append_array([outs[0], outs[k], outs[k + 1]])
	var uv := PackedVector2Array()
	uv.resize(v.size())
	var mesh := ArrayMesh.new()
	for part: Array in [[out_i, sg_mat], [in_i, AnimeRock.hollow_mat() if AnimeRock.on() else rl_kit.stone_mat()]]:
		if (part[0] as PackedInt32Array).is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nn
		arr[Mesh.ARRAY_COLOR] = cc
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv
		arr[Mesh.ARRAY_INDEX] = part[0]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, part[1])
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	# обломки у стен
	var grass := _surf_biome_at(cv["cell"]).grass_color
	for e: Array in cv["debris"]:
		var b := MeshInstance3D.new()
		b.mesh = _rl_boulder(e[1], _cave_tone(e[2]), grass)
		b.position = e[0]
		b.rotation.y = (e[0] as Vector3).x * 7.0
		root.add_child(b)
	return root

# ───── ДОМА И ПОСТРОЙКИ ─────

var _rl_builds: Array = []   # [{vox: меш из кубиков, parts: его части, real: реалистичный или null}]

# постройка из кубиков готова: запомнить её части и, если надо, показать реалистичную вместо неё
func _rl_built(vox: MeshInstance3D, parts: Array) -> void:
	var e := {"vox": vox, "parts": parts, "real": null}
	_rl_builds.append(e)
	if _rl_buildings_on():
		_rl_build_show(e)

func _rl_build_show(e: Dictionary) -> void:
	var vox: MeshInstance3D = e["vox"]
	if not e.has("cubes"):
		e["cubes"] = vox.mesh
	var own := vox.has_meta("own")       # своё покрытие для кубиков (_rl_own)
	if AnimeBuild.on():                  # аниме-вид — в том же узле: место, поворот и тень уже его
		vox.mesh = AnimeBuild.make(e["parts"], rl_kit)
		if own:
			vox.material_override = null
		vox.visible = true
		return
	vox.mesh = e["cubes"]
	if own:
		vox.material_override = _own_mat()
	var on := _rl_buildings_on()
	if on and e["real"] == null:
		e["real"] = RealBuild.build(e["parts"], rl_kit)
		vox.get_parent().add_child(e["real"])
	vox.visible = not on
	if e["real"] != null:
		(e["real"] as Node3D).visible = on

# у постройки из кубиков своё покрытие (пятна не ползут, когда она движется). Рисованной оно не нужно
func _rl_own(mi: MeshInstance3D) -> void:
	mi.set_meta("own", true)
	mi.material_override = null if _rl_buildings_on() else _own_mat()

# собрать всё заново в нынешнем виде и подставить в уже стоящие копии
# stones — только камни (галочка rocks в config/anime.tres): растения не трогать, так быстрее
func _rl_swap(stones := false) -> void:
	_prop_meshes.clear()
	if not stones:
		_plant_forget()
	_rl_remake(_rl_items.keys().filter(func(k: String) -> bool: return not (stones and k.begins_with("plant|"))))
	_rl_caves(true)
	_rl_builds = _rl_builds.filter(func(e: Dictionary) -> bool: return is_instance_valid(e["vox"]))
	for e: Dictionary in _rl_builds:
		if is_instance_valid(e["real"]):
			(e["real"] as Node3D).queue_free()
		e["real"] = null
		_rl_build_show(e)

# собрать сетки заново и раздать их всем, кто с ними стоит
func _rl_remake(keys: Array) -> void:
	for key: String in keys:
		var e: Dictionary = _rl_items[key]
		var meshes: Array = (e["make"] as Callable).call()
		e["made"] = meshes
		for i in 3:
			for mm: Variant in e["sets"][i]:   # MultiMesh или отдельный MeshInstance3D (его могли уже сорвать)
				if not is_instance_valid(mm):
					continue
				# нет своего меша — тот, что подробнее на ступень
				var j := mini(i, meshes.size() - 1)
				while j > 0 and meshes[j] == null:
					j -= 1
				mm.mesh = meshes[j]
		for mm: Variant in e["shades"]:
			if is_instance_valid(mm):
				mm.mesh = _shade_mesh(meshes[0])
		var sh := e["shape"] as ConcavePolygonShape3D
		if sh != null and meshes[0] != null:
			sh.set_faces((meshes[0] as ArrayMesh).get_faces())

# перелепить только камни этих пород
func _rl_swap_rocks(paths: Array) -> void:
	var plain := paths.has(ROCK_PLAIN)
	if plain:
		_prop_meshes.clear()
	_rl_remake(_rl_items.keys().filter(func(k: String) -> bool: return plain and k.begins_with("prop|") or k.begins_with("rock|") and paths.any(func(p: String) -> bool: return k.contains(p + "#"))))

# галочка — на ходу
func _rl_switch() -> void:
	var on := bool(Gfx.value("real"))
	if on == _rl_on:
		return
	_rl_on = on
	_rl_swap()

func _rl_tick(delta: float) -> void:
	if not OS.has_feature("editor") or rl_def == null:
		return
	_rl_t += delta
	if _rl_t < 1.0:
		return
	_rl_t = 0.0
	var painted := _rl_on and rl_kit.pics.painted()
	var changed := _rl_changed()
	if not changed and not painted:
		return
	var shape := _rl_reload() if changed else false
	rl_kit.refresh()
	if _rl_on != bool(Gfx.value("real")):
		_rl_switch()
	elif _rl_on and shape:
		_rl_swap()
	_log("Реалистичный вид обновлён" if _rl_on else "Мир из кубиков", Color(0.7, 0.9, 1.0))
