extends "res://scripts/dungeon/07d_voxel_look.gd"
# ГЛУБИНЫ · подземелье · РИСОВАННЫЕ ПЕЩЕРЫ (config/cave_look.tres → CaveLookDef)
# Стены берутся из тех же столбиков, что и кубики (07d), но вместо кубиков — одна гладкая поверхность (CaveMesh) с рисунком породы.
# Здесь же темнота и свет пещеры и камера, которая не выходит за камень. Ходить можно там же: столкновения — по клеткам, как и раньше.

const CAVE_LOOK := "res://config/cave_look.tres"
const CAVE_PARTS := {"wall_tex": "rock_tex", "wall_nrm": "rock_normal", "wall_hgt": "rock_height"}

const CAM_ROUND: Array[Vector2] = [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
	Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]

var _cv_def: CaveLookDef
var _cv_mat: ShaderMaterial
var _cv_cols: Array = []       # столбики всего этажа: [низ, верх, …]; null — не считались (сплошной камень)
var _cv_jobs: Array = []       # [ключ куска, CaveMesh]: стены считаются все сразу, в потоках
var _cv_bulk := false
var _cv_boxes := {}            # размер и цвет → сетка коробки
var _cv_flame_mm: MultiMesh
var _cv_flame_mat: ShaderMaterial
var _cv_live := false           # рисованный ли этот этаж: галочку сняли посреди этажа — он остаётся каким построен
var _cv_env := []              # каким был свет пещеры до нас

func _cv() -> CaveLookDef:
	if _cv_def == null:
		_cv_def = load(CAVE_LOOK) as CaveLookDef
		if _cv_def == null:
			_cv_def = CaveLookDef.new()
	return _cv_def

# рисованный вид здесь и сейчас. В ровных залах (halls) — свои стены с картинкой
func _cv_on() -> bool:
	return not surface and _cv_live and not _halls()

func _cv_smooth() -> bool:
	return _cv_on() and _vox_walls() and not CFG.grid_cubes

# ───── СТЕНЫ ─────

func _build_geometry(th: Dictionary) -> void:
	_cv_cols = []
	_cv_jobs = []
	_cv_bulk = _cv_smooth()
	if _cv_bulk:
		_cv_look()
	super(th)
	if _cv_bulk:
		_cv_bulk = false
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_cv_job, _cv_jobs.size(), -1, true))
		for j: Array in _cv_jobs:
			_cv_put(j[0], j[1])
			Loading.tick()
		_cv_jobs = []

func _cv_job(i: int) -> void:
	var m: CaveMesh = _cv_jobs[i][1]
	m.build()

func _make_chunk_vox(key: Vector2i) -> void:
	if not _cv_smooth():
		super(key)
		_cv_forget(key)
		return
	var n := _lk_n
	var m := CaveMesh.new()
	m.w = mini(8, MAP_W - key.x) * n
	m.d = mini(8, MAP_H - key.y) * n
	m.x0 = key.x * n
	m.z0 = key.y * n
	m.vs = _lk_vs
	# выбоины от ударов, задевающие кусок
	_lk_cdigs.clear()
	_lk_cfloor.clear()
	var bb := Rect2(float(m.x0) * m.vs, float(m.z0) * m.vs, float(m.w) * m.vs, float(m.d) * m.vs).grow(m.vs * CaveMesh.PAD)
	for di in lk_digs.size():
		var dg: Vector4 = lk_digs[di]
		if bb.grow(dg.w).has_point(Vector2(dg.x, dg.z)):
			_lk_cdigs.append(dg)
			_lk_cfloor.append(lk_dig_floor[di])
	var anyc := not _lk_cdigs.is_empty()
	for cy in range(maxi(0, key.y - 1), mini(key.y + 9, MAP_H)):
		for cx in range(maxi(0, key.x - 1), mini(key.x + 9, MAP_W)):
			anyc = anyc or _lk_t(Vector2i(cx, cy)) != ROCK
	if not anyc:
		_cv_put(key, null)
		return
	if _cv_cols.size() != _lk_w * _lk_h:
		_cv_cols.resize(_lk_w * _lk_h)
		_lk_cinfo.clear()
	if not _cv_bulk:
		_lk_cinfo.clear()
	var P := CaveMesh.PAD
	var W := m.w + P * 2
	var D := m.d + P * 2
	m.cols.resize(W * D)
	m.wall.resize(W * D)
	m.ground.resize(W * D)
	var th := {}
	for z in D:
		for x in W:
			var gx := m.x0 + x - P
			var gz := m.z0 + z - P
			var i := z * W + x
			if gx < 0 or gz < 0 or gx >= _lk_w or gz >= _lk_h:
				m.cols[i] = PackedFloat32Array()
			else:
				var g := gz * _lk_w + gx
				if not _cv_bulk or _cv_cols[g] == null:
					_cv_cols[g] = _lk_col(gx, gz)
				m.cols[i] = _cv_cols[g]
			var c := Vector2i(floori(float(gx) / n), floori(float(gz) / n))
			if not th.has(c):
				th[c] = _cv_tone(c)
			m.wall[i] = th[c][0]
			m.ground[i] = th[c][1]
	if _cv_bulk:
		_cv_jobs.append([key, m])
	else:
		m.build()
		_cv_put(key, m)

# кусок перестроен (пробита стена, выбоина): камера посчитает его столбики заново
func _cv_forget(key: Vector2i) -> void:
	if _cv_cols.size() != _lk_w * _lk_h:
		return
	for gz in range(maxi(0, (key.y - 1) * _lk_n), mini((key.y + 9) * _lk_n, _lk_h)):
		for gx in range(maxi(0, (key.x - 1) * _lk_n), mini((key.x + 9) * _lk_n, _lk_w)):
			_cv_cols[gz * _lk_w + gx] = null

func _cv_put(key: Vector2i, m: CaveMesh) -> void:
	if chunk_nodes.has(key):
		var old: Node = chunk_nodes[key]
		if is_instance_valid(old):
			old.queue_free()
		chunk_nodes.erase(key)
	var mesh := m.mesh(_cv_mat) if m != null else null
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	world_root.add_child(mi)
	chunk_nodes[key] = mi

# цвета клетки без пестроты по клеткам: рисунок камня свой
func _cv_tone(c: Vector2i) -> Array:
	var ref := c
	if _lk_t(c) == ROCK:
		for d: Vector2i in N8:
			if _open(c + d):
				ref = c + d
				break
	var th := _theme_at(ref)
	var wc: Color = th["cave"] if _inb(ref.x, ref.y) and _is_cave(ref.x, ref.y) else th["wall"]
	var fc: Color = th["floor"]
	if hole_map.size() > 0 and _inb(ref.x, ref.y) and hole_map[_idx(ref.x, ref.y)] == 1:
		fc = Color(0.03, 0.025, 0.04)
	if _tile(c) == CRACK:
		wc = wc.lightened(0.25)   # хрупкая стена заметно светлее
	return [_cv_soft(wc), _cv_soft(fc)]

# порода стен и пола, сила рисунка
func _cv_look() -> void:
	if _cv_mat == null:
		_cv_mat = ShaderMaterial.new()
		_cv_mat.shader = load("res://shaders/cave_rock.gdshader")
	var d := _cv()
	var own := biome.get("rock") as CliffLookDef
	var w := own if own != null else d.wall
	for k: String in CAVE_PARTS:
		if w != null:
			_cv_mat.set_shader_parameter(k, w.get(CAVE_PARTS[k]))
		if d.ground != null:
			_cv_mat.set_shader_parameter(k.replace("wall", "ground"), d.ground.get(CAVE_PARTS[k]))
	_cv_mat.set_shader_parameter("wall_m", (w.rock_size if w != null else 9.0) * d.picture)
	_cv_mat.set_shader_parameter("ground_m", (d.ground.rock_size if d.ground != null else 9.0) * d.picture)
	_cv_mat.set_shader_parameter("deep", d.cracks)
	_cv_mat.set_shader_parameter("ribs", d.ribs)

# ───── ТЕМНОТА И СВЕТ ─────

# зовёт _biome_air (12_run.gd) после своего: там цвет тумана биома
func _cv_air(floor_new := true) -> void:
	if env == null:
		return
	if floor_new:
		_cv_live = _cv().enabled and AnimeBuild.on()
	if _cv_env.is_empty():
		_cv_env = [env.tonemap_mode, env.tonemap_exposure, env.tonemap_white, env.glow_intensity, env.glow_bloom, env.glow_hdr_threshold,
			env.fog_depth_begin, env.fog_depth_end, env.fog_depth_curve, lantern.light_energy, lantern.omni_range]
	var d := _cv()
	var on := _cv_on()
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if on else _cv_env[0]
	env.tonemap_exposure = d.brightness if on else _cv_env[1]
	env.tonemap_white = 4.0 if on else _cv_env[2]
	env.glow_intensity = d.glow if on else _cv_env[3]
	env.glow_bloom = 0.0 if on else _cv_env[4]
	env.glow_hdr_threshold = 1.0 if on else _cv_env[5]
	env.fog_depth_begin = d.fog_from if on else _cv_env[6]
	env.fog_depth_end = maxf(d.fog_to, d.fog_from + 1.0) if on else _cv_env[7]
	env.fog_depth_curve = 1.0 if on else _cv_env[8]
	lantern_energy = d.lamp if on else _cv_env[9]
	for l: Node in player.find_children("Lantern*", "OmniLight3D", true, false):
		(l as OmniLight3D).light_energy = lantern_energy
		(l as OmniLight3D).omni_range = d.lamp_far if on else float(_cv_env[10])
	if not on:
		return
	env.fog_light_color = d.fog_color.lerp(biome["fog"], d.fog_biome)
	env.fog_light_energy = 1.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = d.base_color
	env.ambient_light_energy = d.base_light

# поменяли настройки в пульте: свет и рисунок камня — сразу, стены и вещи — со следующего этажа
func _cv_hot() -> void:
	if surface or not _cv_live:
		return
	_cv_look()
	_cv_air(false)

# вышли на поверхность: фонарь героя — как был
func _cv_leave() -> void:
	if _cv_env.is_empty() or not is_instance_valid(player):
		return
	lantern_energy = _cv_env[9]
	for l: Node in player.find_children("Lantern*", "OmniLight3D", true, false):
		(l as OmniLight3D).light_energy = lantern_energy
		(l as OmniLight3D).omni_range = _cv_env[10]

# ───── КАМЕРА ─────

# есть ли вокруг точки пустота шириной r: стены, неровный потолок, сосульки и пол — как нарисованы
func _cv_free(p: Vector3, r: float) -> bool:
	if not _vox_walls() or CFG.grid_cubes or _lk_w <= 0:
		# ровные стены: хватает клеток, которые задевает точка (почти всегда она одна)
		var was := Vector2i(-1, -1)
		for o: Vector2 in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]:
			var c := Vector2i(floori((p.x + o.x) / CELL), floori((p.z + o.y) / CELL))
			if c == was:
				continue
			was = c
			if _lk_t(c) == ROCK or _bottom(c) > p.y - r or ceil_h[_idx(c.x, c.y)] < p.y + r:
				return false
		return true
	for u: Vector2 in CAM_ROUND:
		if not _cv_void(p.x + u.x * r, p.z + u.y * r, p.y - r, p.y + r):
			return false
	return true

func _cv_void(x: float, z: float, y0: float, y1: float) -> bool:
	var gx := floori(x / _lk_vs)
	var gz := floori(z / _lk_vs)
	if gx < 0 or gz < 0 or gx >= _lk_w or gz >= _lk_h:
		return false
	if _cv_cols.size() != _lk_w * _lk_h:
		_cv_cols.resize(_lk_w * _lk_h)
	var g := gz * _lk_w + gx
	if _cv_cols[g] == null:
		_cv_cols[g] = _lk_col(gx, gz)
	var q: PackedFloat32Array = _cv_cols[g]
	for j in range(0, q.size(), 2):
		if q[j] <= y0 and q[j + 1] >= y1:
			return true
	return false

# докуда по отрезку from → from + off камера ещё внутри пещеры, м (не дальше far)
func _cam_inside(from: Vector3, off: Vector3, far: float) -> float:
	if surface or not _cv().cam_inside or grid.is_empty():
		return far
	var ln := off.length()
	if ln < 0.01:
		return far
	var dir := off / ln
	var gap := _cv().cam_gap
	var best := 0.3
	var t := 0.3
	while t < far:
		# у самого героя место бывает тесным: там хватает и малого зазора
		if not _cv_free(from + dir * t, minf(gap, 0.08 + t * 0.15)):
			return best
		best = t
		t += 0.12 if t < 1.0 else maxf(0.12, gap * 0.8)
	return far if _cv_free(from + dir * far, gap) else best

# ───── ВЕЩИ ─────

# доски, ступени, двери, алтари: скруглённые, с мазками, как постройки наверху
func _mesh_box(parent: Node3D, pos: Vector3, size: Vector3, col: Color, glow := 0.0) -> MeshInstance3D:
	var m := super(parent, pos, size, col, glow)
	if not _cv_on():
		return m
	if glow > 0.0:
		m.mesh = CaveProps.gem(size) if maxf(size.x, maxf(size.y, size.z)) < minf(size.x, minf(size.y, size.z)) * 1.2 else AnimeBuild.soft_box(size, 0.06)
		return m
	var key := [size.snappedf(0.01), col.to_html()]
	if not _cv_boxes.has(key):
		_cv_boxes[key] = AnimeBuild.make([["box", size * -0.5, size * 0.5, col, ""]], null)
	m.mesh = _cv_boxes[key]
	m.material_override = null
	return m

# модель вместо картинки: картинка остаётся в сцене, но не видна
func _cv_model(root: Node3D, mesh: ArrayMesh) -> MeshInstance3D:
	var s := root.get_node_or_null("Sprite") as Sprite3D
	if s != null:
		s.set_meta("no_vs", true)
		s.visible = false
	var mi := MeshInstance3D.new()
	mi.name = "Model"
	mi.mesh = mesh
	root.add_child(mi)
	return mi

func _spawn_torch(c: Vector2i, d: Vector2i, col: Color) -> void:
	super(c, d, col)
	if not _cv_on() or torch_lights.is_empty():
		return
	var root := torch_lights.back().get_parent() as Node3D
	# стена бугристая: факел — там, где она на самом деле
	var back := Vector3(d.x, 0, d.y)
	if _cv_smooth():
		var at := root.position - back * (CELL * 0.5 - 0.12)
		var t := 0.3
		while t < 1.6 and _cv_void(at.x + back.x * t, at.z + back.z * t, at.y - 0.3, at.y + 0.3):
			t += 0.1
		root.position = at + back * (t - 0.08)
	var m := _cv_model(root, CaveProps.torch())
	m.rotation.y = atan2(-back.x, -back.z)
	var fire := MultiMeshInstance3D.new()
	fire.multimesh = _cv_flame()
	fire.material_override = _cv_flame_mat
	fire.position = CaveProps.FIRE + Vector3(0, -0.1, 0)
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.custom_aabb = AABB(Vector3(-0.6, -0.3, -0.6), Vector3(1.2, 1.8, 1.2))
	m.add_child(fire)

# пламя факела — то же, что у костра (07f4_fire.gd), только маленькое: два языка и три искры
func _cv_flame() -> MultiMesh:
	if _cv_flame_mm == null:
		_cv_flame_mm = call("_fire_quads", 5)
		for i in 5:
			_cv_flame_mm.set_instance_custom_data(i, [Color(0, 0.43, 1), Color(0, 0, 0), Color(2, 0.2, 0.7), Color(2, 0.55, 0.3), Color(2, 0.85, 0.5)][i])
		_cv_flame_mat = (call("_fire_material") as ShaderMaterial).duplicate()
		_cv_flame_mat.set_shader_parameter("size", Vector2(0.56, 0.8))
		_cv_flame_mat.set_shader_parameter("wind", Vector2.ZERO)
	return _cv_flame_mm

func _spawn_barrel(c: Vector2i, offset := Vector3.ZERO, crate := false, explosive := false) -> bool:
	if not super(c, offset, crate, explosive):
		return false
	if _cv_on():
		var b: Dictionary = barrels.back()
		_cv_model(b["node"], CaveProps.crate() if crate else CaveProps.barrel(b["explosive"]))
	return true

func _spawn_mushrooms(c: Vector2i, col: Color, lit: bool) -> void:
	if not _cv_on():
		super(c, col, lit)
		return
	var list := []
	for k in randi_range(3, 6):
		var hgt := randf_range(0.12, 0.42)
		list.append([Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), hgt, 0.07 + hgt * randf_range(0.25, 0.4)])
	var mi := MeshInstance3D.new()
	mi.mesh = CaveProps.shrooms(list, col)
	mi.position = _cc(c)
	world_root.add_child(mi)
	if lit:
		var l := OmniLight3D.new()
		l.position = mi.position + Vector3(0, 0.6, 0)
		l.light_color = col
		l.light_energy = 0.8
		l.omni_range = 4.5
		world_root.add_child(l)

func _spawn_stalagmite(c: Vector2i, th: Dictionary) -> void:
	super(c, th)
	if not _cv_on():
		return
	var b := world_root.get_child(-1)
	for m in b.get_children():
		if m is MeshInstance3D:
			_cv_fang(m, (m.mesh as CylinderMesh).height, 0.45, th["cave"], false)

# конус → каменный клык; середина узла остаётся где была. down — висит с потолка
func _cv_fang(m: MeshInstance3D, high: float, r: float, col: Color, down: bool) -> void:
	if not _cv_on():
		return
	_cv_look()
	var hub := MeshInstance3D.new()
	hub.mesh = CaveProps.fang(high, r, int(absf(m.position.x * 7.0 + m.global_position.z * 13.0)) if m.is_inside_tree() else 1, _cv_soft(col), _cv_mat)
	hub.position.y = high * (0.5 if down else -0.5)
	if down:
		hub.rotation.x = PI
	m.mesh = null
	m.add_child(hub)

# лестница или лиана. Верёвка — прежняя
func _cv_climb(cz: Dictionary) -> bool:
	var kind := String(cz["kind"])
	if not _cv_on() or kind == "rope":
		return false
	var a: Vector2i = cz["a"]
	var d: Vector2i = cz["dir"]
	var high: float = snappedf(float(cz["top"]) - float(cz["bottom"]) + 0.6, 0.1)
	var mi := MeshInstance3D.new()
	mi.mesh = CaveProps.ladder(high) if kind == "ladder" else CaveProps.vine(high)
	mi.position = _cc(a) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.1)
	mi.position.y = float(cz["bottom"])
	mi.rotation.y = atan2(float(d.x), float(d.y))
	world_root.add_child(mi)
	return true

# ступени из камня пола, по четыре на клетку
func _cv_steps(fl: Dictionary, stone: Color) -> bool:
	if not _cv_on():
		return false
	_cv_look()
	var cells: Array = fl["cells"]
	var d: Vector2i = fl["dir"]
	var top: float = fl["top"]
	var bot: float = fl["bot"]
	var fwd := Vector3(d.x, 0, d.y)
	var start := _cc(cells[0]) - fwd * CELL * 0.5
	var n := cells.size() * 4
	var rise := (top - bot) / float(n)
	var tread := float(cells.size()) * CELL / float(n)
	var list := []
	for k in n:
		var hi := top - rise * (float(k) + 0.5)
		var lo := top - rise * float((k / 4 + 1) * 4) - 0.5
		var at := start + fwd * tread * (float(k) + 0.5)
		var wide := CELL + 0.5      # края уходят в стену
		var deep := tread + 0.06
		list.append([Vector3(at.x, (hi + lo) * 0.5, at.z), Vector3(wide, hi - lo, deep) if d.x == 0 else Vector3(deep, hi - lo, wide)])
	var tone := _cv_soft(stone)
	var mi := MeshInstance3D.new()
	mi.mesh = CaveProps.slabs(list, tone.darkened(0.15), tone.lightened(0.04), _cv_mat)
	world_root.add_child(mi)
	return true

# цвет биома, приглушённый: рисунок камня сам тёплый и холодный
func _cv_soft(c: Color) -> Color:
	var g := c.get_luminance()
	return Color(g, g, g).lerp(c, _cv().tint)
