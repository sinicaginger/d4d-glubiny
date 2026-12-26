extends SubViewportContainer
## ФОН МЕНЮ: бесконечный спуск камерой по пещерному колодцу (scenes/ui/menu_descent.tscn).
## Колодец собран из кубиков кусками по segment_height метров; кусок, который ушёл вверх за камеру,
## переносится вниз и строится заново по шуму — поэтому спуск не кончается и не повторяется.
## Камера опускается и медленно поворачивается вокруг оси колодца — получается спираль.
## Все числа правятся в инспекторе на узле Descent в сцене меню.

@export_group("Движение")
@export_range(0.0, 10.0, 0.1) var descent_speed := 2.2      ## м/с вниз
@export_range(-1.0, 1.0, 0.01) var turn_speed := 0.15       ## рад/с поворот вокруг оси колодца (картинка медленно кружится)
@export_range(0.0, 5.0, 0.1) var orbit_radius := 0.4        ## на сколько камера отстоит от оси (0 — ровно по центру дыры)
@export_range(-89.0, 0.0, 1.0) var pitch_deg := -87.0       ## наклон камеры вниз (-90 — строго вниз, в дыру)
@export_range(30.0, 110.0, 1.0) var fov := 75.0

@export_group("Колодец")
@export_range(0.25, 2.0, 0.05) var voxel := 0.5             ## размер кубика, м
@export_range(2.0, 16.0, 0.5) var radius := 6.0             ## средний радиус колодца, м
@export_range(0.0, 8.0, 0.1) var roughness := 2.6           ## насколько стены гуляют внутрь-наружу, м
@export_range(0.0, 1.0, 0.05) var ledge_chance := 0.35      ## выступы и карнизы (доля высоты)
@export_range(4.0, 32.0, 1.0) var segment_height := 8.0
@export_range(3, 20) var segments := 9                      ## сколько кусков видно одновременно
@export_range(0.0, 0.05, 0.001) var crystal_share := 0.006  ## доля светящихся кубиков

@export_group("Цвета")
## цвета камня сменяют друг друга с глубиной (полоса на каждые band_depth метров)
@export var rock_colors: Array[Color] = [Color(0.36, 0.31, 0.38), Color(0.27, 0.3, 0.36), Color(0.38, 0.27, 0.27), Color(0.24, 0.3, 0.26)]
@export_range(5.0, 200.0, 1.0) var band_depth := 40.0
@export var crystal_colors: Array[Color] = [Color(0.7, 0.5, 1.0), Color(0.4, 0.9, 1.0), Color(1.0, 0.6, 0.3)]
@export var fog_color := Color(0.16, 0.08, 0.22)
@export_range(0.0, 0.3, 0.005) var fog_density := 0.07
@export var lamp_color := Color(1.0, 0.95, 0.88)
@export_range(0.0, 8.0, 0.1) var lamp_energy := 2.2

var _vp: SubViewport
var _root: Node3D
var _cam: Camera3D
var _noise := FastNoiseLite.new()
var _noise2 := FastNoiseLite.new()
var _segs: Array[Dictionary] = []   # {"top": float, "rock": MultiMeshInstance3D, "glow": MultiMeshInstance3D}
var _depth := 0.0
var _ang := 0.0
var _box: BoxMesh
var _rock_mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not Game.cfg.menu_descent:
		# фон выключен (game_config → menu_descent): вместо колодца — тёмная заливка
		var bg := ColorRect.new()
		bg.color = fog_color.darkened(0.5)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		get_parent().add_child.call_deferred(bg)
		get_parent().move_child.call_deferred(bg, get_index())
		set_process(false)
		visible = false
		return
	stretch = true
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_vp)
	_root = Node3D.new()
	_vp.add_child(_root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = fog_color.darkened(0.5)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = fog_color.lightened(0.3)
	env.ambient_light_energy = 0.35
	env.fog_enabled = true
	env.fog_light_color = fog_color
	env.fog_density = fog_density
	var we := WorldEnvironment.new()
	we.environment = env
	_root.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = fov
	_cam.far = 80.0
	_root.add_child(_cam)
	var lamp := OmniLight3D.new()
	lamp.light_color = lamp_color
	lamp.light_energy = lamp_energy
	lamp.omni_range = 16.0
	lamp.omni_attenuation = 1.2
	lamp.position = Vector3(0, -1.5, 0)
	_cam.add_child(lamp)
	_noise.seed = randi()
	_noise.frequency = 0.09
	_noise.fractal_octaves = 3
	_noise2.seed = _noise.seed + 7
	_noise2.frequency = 0.05
	_box = BoxMesh.new()
	_box.size = Vector3.ONE * voxel
	_rock_mat = StandardMaterial3D.new()
	_rock_mat.vertex_color_use_as_albedo = true
	_rock_mat.roughness = 1.0
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.vertex_color_use_as_albedo = true
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in segments:
		var s := {"top": -float(i) * segment_height + segment_height, "rock": _mmi(_rock_mat), "glow": _mmi(_glow_mat)}
		_segs.append(s)
		_build(s, true)
	_update_cam()

func _mmi(mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _box
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	_root.add_child(mi)
	return mi

# радиус стены в точке: шум на цилиндре (без шва по углу) + карнизы — полосы, где стена резко выходит внутрь
func _wall_r(a: float, y: float) -> float:
	var c := cos(a) * 3.0
	var s := sin(a) * 3.0
	var r := radius + _noise.get_noise_3d(c * 4.0, y, s * 4.0) * roughness
	var l := _noise2.get_noise_3d(c * 2.0, y * 1.6, s * 2.0)
	var th := 1.0 - ledge_chance * 1.4
	if l > th:
		r -= minf((l - th) * 6.0, 1.0) * radius * 0.4
	return maxf(r, orbit_radius + 2.2)

func _rock_col(y: float, k: float) -> Color:
	if rock_colors.is_empty():
		return Color(0.3, 0.3, 0.3)
	var b := -y / band_depth
	var i := floori(b)
	var t := smoothstep(0.7, 1.0, b - float(i))
	var c0: Color = rock_colors[posmod(i, rock_colors.size())]
	var c1: Color = rock_colors[posmod(i + 1, rock_colors.size())]
	var c := c0.lerp(c1, t)
	return c.darkened(0.25 * k).lightened(0.12 * (1.0 - k))

# клетки сетки, где вообще может оказаться стена (кольцо вокруг оси): считаем один раз
var _cand: Array[Vector4] = []   # x, z, расстояние до оси, угол

func _prepare_cells() -> void:
	_cand.clear()
	var vs := voxel
	var r_max := radius + roughness + vs * 3.0
	var r_min := orbit_radius + 2.0
	var ext := int(ceil(r_max / vs))
	for zi in range(-ext, ext + 1):
		for xi in range(-ext, ext + 1):
			var x := (float(xi) + 0.5) * vs
			var z := (float(zi) + 0.5) * vs
			var d := sqrt(x * x + z * z)
			if d >= r_min and d <= r_max:
				_cand.append(Vector4(x, z, d, atan2(z, x)))

# кусок строится по 2 ряда кубиков за кадр, чтобы перестройка не дёргала картинку
func _build(s: Dictionary, all := false) -> void:
	if _cand.is_empty():
		_prepare_cells()
	if not s.has("row"):
		s["row"] = 0
		s["rt"] = [] as Array[Transform3D]
		s["rc"] = [] as Array[Color]
		s["gt"] = [] as Array[Transform3D]
		s["gc"] = [] as Array[Color]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(int(round(float(s["top"]) * 10.0)) + _noise.seed)
		s["rng"] = rng
	var top: float = s["top"]
	var vs := voxel
	var rows := int(round(segment_height / vs))
	var rng2: RandomNumberGenerator = s["rng"]
	var rock_t: Array[Transform3D] = s["rt"]
	var rock_c: Array[Color] = s["rc"]
	var glow_t: Array[Transform3D] = s["gt"]
	var glow_c: Array[Color] = s["gc"]
	var j0: int = s["row"]
	var j1 := rows if all else mini(rows, j0 + 2)
	for j in range(j0, j1):
		var y := top - (float(j) + 0.5) * vs
		for cv: Vector4 in _cand:
			var r := _wall_r(cv.w, y)
			# только поверхность стены толщиной в 2 кубика: дальше всё равно туман
			if cv.z < r or cv.z > r + vs * 2.0:
				continue
			var tr := Transform3D(Basis(), Vector3(cv.x, y, cv.y))
			if rng2.randf() < crystal_share and not crystal_colors.is_empty():
				glow_t.append(tr)
				glow_c.append(crystal_colors[rng2.randi() % crystal_colors.size()])
			else:
				rock_t.append(tr)
				rock_c.append(_rock_col(y, rng2.randf()))
	s["row"] = j1
	if j1 >= rows:
		_fill(s["rock"], rock_t, rock_c)
		_fill(s["glow"], glow_t, glow_c)
		for k in ["row", "rt", "rc", "gt", "gc", "rng"]:
			s.erase(k)

func _fill(mi: MultiMeshInstance3D, ts: Array[Transform3D], cs: Array[Color]) -> void:
	var mm := mi.multimesh
	mm.instance_count = ts.size()
	for i in ts.size():
		mm.set_instance_transform(i, ts[i])
		mm.set_instance_color(i, cs[i])

func _process(delta: float) -> void:
	_depth += descent_speed * delta
	_ang += turn_speed * delta
	_update_cam()
	# кусок ушёл выше камеры — переносим его под самый нижний (не больше одного за кадр, чтобы не дёргалось)
	var cy := -_depth
	for s in _segs:
		if s.has("row"):
			_build(s)   # достраиваем начатый кусок
			return
	var lowest := 1e9
	for s in _segs:
		lowest = minf(lowest, float(s["top"]))
	for s in _segs:
		if float(s["top"]) - segment_height > cy + segment_height * 1.5:
			s["top"] = lowest - segment_height
			_build(s)
			break

func _update_cam() -> void:
	var y := -_depth
	_cam.position = Vector3(cos(_ang) * orbit_radius, y, sin(_ang) * orbit_radius)
	# смотрим по касательной к окружности и вниз: камера кружит и опускается — спираль
	_cam.rotation = Vector3(deg_to_rad(pitch_deg), PI - _ang, 0.0)
