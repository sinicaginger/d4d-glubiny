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
var _cv_env := []              # каким был свет пещеры до нас

func _cv() -> CaveLookDef:
	if _cv_def == null:
		_cv_def = load(CAVE_LOOK) as CaveLookDef
		if _cv_def == null:
			_cv_def = CaveLookDef.new()
	return _cv_def

# рисованный вид здесь и сейчас. В ровных залах (halls) — свои стены с картинкой
func _cv_on() -> bool:
	return not surface and _cv().enabled and not _halls()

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
	return [wc, fc]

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
func _cv_air() -> void:
	if env == null:
		return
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

# ───── ВЕЩИ ИЗ КОРОБОК ─────

# доски, ступени, двери, алтари: скруглённые, с мазками, как постройки наверху
func _mesh_box(parent: Node3D, pos: Vector3, size: Vector3, col: Color, glow := 0.0) -> MeshInstance3D:
	var m := super(parent, pos, size, col, glow)
	if not _cv_on() or not AnimeBuild.on():
		return m
	if glow > 0.0:
		m.mesh = AnimeBuild.soft_box(size, 0.06)
		return m
	var key := [size.snappedf(0.01), col.to_html()]
	if not _cv_boxes.has(key):
		_cv_boxes[key] = AnimeBuild.make([["box", size * -0.5, size * 0.5, col, ""]], null)
	m.mesh = _cv_boxes[key]
	m.material_override = null
	return m
