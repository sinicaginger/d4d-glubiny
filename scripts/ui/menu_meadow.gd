@tool
class_name MenuMeadow
extends Node3D
## ФОН ГЛАВНОГО МЕНЮ: живая поляна из кубиков — холмы, трава, цветы, деревья (твои породы из config/trees),
## небо и облака, камера медленно плывёт по кругу. Сцена scenes/ui/menu_backdrop.tscn, вкл/выкл — game_config
## «Интерфейс» → menu_backdrop. Всё крутится здесь в инспекторе; в редакторе галочка «Пересобрать» показывает результат.

@export var rebuild := false:
	set(v):
		if v and is_inside_tree():
			_build()

@export_group("Земля")
@export var meadow_seed := 7
@export_range(24, 200, 4) var size := 104                 ## поляна: клеток поперёк
@export_range(0.25, 2.0, 0.05) var voxel := 1.0           ## размер кубика земли, м
@export_range(0.0, 12.0, 0.5) var hills := 4.0            ## высота холмов, м
@export_range(0.005, 0.1, 0.005) var hill_scale := 0.03   ## ширина холмов (меньше — шире)
@export var grass := Color(0.27, 0.5, 0.2)
@export var grass2 := Color(0.36, 0.58, 0.24)               ## второй оттенок (пятна)
@export var dirt := Color(0.45, 0.32, 0.2)                ## бока уступов
@export var far_ground := true                            ## за поляной — ровная земля до горизонта

@export_group("Трава и цветы")
@export_range(0.0, 1.0, 0.01) var tufts := 0.35           ## травинок на клетку
@export_range(0.2, 3.0, 0.05) var tuft_height := 1.0      ## высота травинок (×)
@export_range(0.0, 1.0, 0.01) var flowers := 0.12         ## цветов на клетку
@export_range(0.05, 0.6, 0.01) var flower_size := 0.22
@export var flower_colors := PackedColorArray([Color(1, 1, 1), Color(1.0, 0.86, 0.25), Color(1.0, 0.62, 0.75), Color(0.75, 0.7, 1.0)])
@export_range(0.0, 1.0, 0.05) var flower_clumps := 0.7    ## цветы растут куртинками (0 — россыпью)

@export_group("Деревья")
@export var trees: Array[TreeDef] = []                     ## породы (пусто — все из config/trees)
@export_range(0, 60) var tree_count := 16
@export_range(0.0, 0.5, 0.01) var tree_clear := 0.22      ## середина поляны без деревьев (доля размера)
@export_range(0.0, 2.0, 0.05) var tree_voxel := 0.0       ## кубик деревьев, м (0 — как в игре)
@export_range(0.3, 2.0, 0.05) var tree_scale := 1.0

@export_group("Небо и свет")
@export var phase: DayPhaseDef                            ## цвета неба и света (пусто — «день» из config/day_cycle.tres)
@export_range(0, 40) var clouds := 12
@export_range(20.0, 160.0, 1.0) var cloud_height := 55.0
@export_range(0.0, 400.0, 5.0) var fog_near := 60.0       ## туман начинается, м
@export_range(0.0, 2000.0, 10.0) var fog_far := 420.0     ## туман сплошной, м (0 — без тумана)
@export_range(0.2, 3.0, 0.05) var brightness := 1.0       ## яркость кадра (× exposure фазы дня)
@export_range(-180.0, 180.0, 1.0) var sun_turn := 35.0     ## откуда светит солнце, градусов
@export var shadows := true

@export_group("Камера")
@export_range(-10.0, 10.0, 0.1) var cam_speed := 1.2       ## градусов в секунду по кругу (минус — в другую сторону)
@export_range(4.0, 80.0, 0.5) var cam_radius := 26.0
@export_range(0.5, 20.0, 0.1) var cam_height := 3.2        ## над землёй
@export_range(-20.0, 20.0, 0.5) var cam_tilt := 3.0        ## взгляд вверх, градусов
@export_range(20.0, 100.0, 1.0) var cam_fov := 60.0
@export_range(0.0, 1.0, 0.05) var cam_bob := 0.25          ## лёгкое покачивание

var _hm := PackedFloat32Array()
var _cam: Camera3D
var _ang := 0.0
var _t := 0.0

func _ready() -> void:
	_build()

func _process(delta: float) -> void:
	if _cam == null:
		return
	_t += delta
	_ang += deg_to_rad(cam_speed) * delta
	var r := cam_radius
	var p := Vector3(cos(_ang) * r, 0.0, sin(_ang) * r)
	p.y = _h_at(p) + cam_height + sin(_t * 0.4) * cam_bob
	# смотрим по касательной, чуть внутрь круга: поляна проплывает мимо, вдали — деревья и небо
	var fwd := Vector3(-sin(_ang), 0.0, cos(_ang)) * signf(cam_speed if cam_speed != 0.0 else 1.0)
	var look := p + (fwd * 0.8 - p.normalized() * 0.45).normalized() * 20.0
	look.y = p.y + tan(deg_to_rad(cam_tilt)) * 20.0
	_cam.global_transform = Transform3D(Basis(), p).looking_at(look, Vector3.UP)

func _h_at(p: Vector3) -> float:
	var n := size
	var x := clampi(int(floor(p.x / voxel + n * 0.5)), 0, n - 1)
	var z := clampi(int(floor(p.z / voxel + n * 0.5)), 0, n - 1)
	return _hm[z * n + x] if _hm.size() == n * n else 0.0

func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = meadow_seed
	var ph := phase
	if ph == null and ResourceLoader.exists("res://config/day_cycle.tres"):
		var dc: Resource = load("res://config/day_cycle.tres")
		ph = dc.get("day") as DayPhaseDef
	if ph == null:
		ph = DayPhaseDef.new()
	_env(ph)
	_ground(rng)
	_plants(rng)
	_trees(rng)
	_clouds(rng, ph)
	_cam = Camera3D.new()
	_cam.fov = cam_fov
	_cam.far = 2000.0
	add_child(_cam)
	_cam.current = true
	_process(0.0)

func _env(ph: DayPhaseDef) -> void:
	# небо и свет как в игре: config/surface_env.tres + цвета фазы дня
	var we := WorldEnvironment.new()
	var env: Environment = null
	if ResourceLoader.exists("res://config/surface_env.tres"):
		env = (load("res://config/surface_env.tres") as Environment).duplicate(true) as Environment
	if env == null:
		env = Environment.new()
		env.background_mode = Environment.BG_SKY
		env.sky = Sky.new()
		env.sky.sky_material = ProceduralSkyMaterial.new()
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var sm := env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	if sm != null:
		sm.sky_top_color = ph.sky_top
		sm.sky_horizon_color = ph.sky_horizon
		sm.ground_horizon_color = ph.ground_horizon
		sm.ground_bottom_color = ph.ground_bottom
		sm.sky_energy_multiplier = ph.sky_energy
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ph.ambient_color
	env.ambient_light_energy = ph.ambient_energy
	env.tonemap_exposure = ph.exposure * brightness
	env.fog_enabled = fog_far > 0.0
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = ph.fog_color
	env.fog_density = 1.0
	env.fog_depth_begin = fog_near
	env.fog_depth_end = fog_far
	env.fog_sky_affect = ph.fog_sky_affect
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = ph.sun_color
	sun.light_energy = ph.sun_energy
	sun.rotation_degrees = Vector3(-maxf(12.0, ph.sun_height), sun_turn, 0.0)
	sun.shadow_enabled = shadows
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)

func _mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	return m

func _ground(rng: RandomNumberGenerator) -> void:
	var n := size
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = hill_scale
	var spot := FastNoiseLite.new()
	spot.seed = rng.randi()
	spot.frequency = 0.09
	_hm.resize(n * n)
	for z in n:
		for x in n:
			var h := (nz.get_noise_2d(x, z) * 0.5 + 0.5) * hills
			_hm[z * n + x] = floorf(h / voxel) * voxel
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := float(n) * 0.5 * voxel
	for z in n:
		for x in n:
			var h := _hm[z * n + x]
			var x0 := float(x) * voxel - half
			var z0 := float(z) * voxel - half
			var c := grass.lerp(grass2, clampf(spot.get_noise_2d(x, z) * 1.5 + 0.5, 0.0, 1.0))
			c = c.lightened(rng.randf() * 0.04)
			_quad(st, Vector3(x0, h, z0), Vector3(voxel, 0, 0), Vector3(0, 0, voxel), Vector3.UP, c)
			# бока: где сосед ниже
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := x + d.x
				var nz2 := z + d.y
				var nh := _hm[nz2 * n + nx] if nx >= 0 and nx < n and nz2 >= 0 and nz2 < n else (0.0 if far_ground else h - 2.0)
				if nh >= h:
					continue
				var top := c.darkened(0.12)
				var k := h - nh
				var o := Vector3(x0, nh, z0)
				match d:
					Vector2i(1, 0):
						o.x += voxel
						_side(st, o + Vector3(0, 0, voxel), Vector3(0, 0, -voxel), k, Vector3.RIGHT, top)
					Vector2i(-1, 0):
						_side(st, o, Vector3(0, 0, voxel), k, Vector3.LEFT, top)
					Vector2i(0, 1):
						o.z += voxel
						_side(st, o, Vector3(voxel, 0, 0), k, Vector3.BACK, top)
					Vector2i(0, -1):
						_side(st, o + Vector3(voxel, 0, 0), Vector3(-voxel, 0, 0), k, Vector3.FORWARD, top)
	if far_ground:
		var big := 1600.0
		var fc := grass.darkened(0.05)
		_quad(st, Vector3(-big, -0.02, -big), Vector3(big * 2.0, 0, 0), Vector3(0, 0, big * 2.0), Vector3.UP, fc)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat()
	add_child(mi)

func _quad(st: SurfaceTool, o: Vector3, a: Vector3, b: Vector3, nrm: Vector3, c: Color) -> void:
	st.set_color(c)
	st.set_normal(nrm)
	for v: Vector3 in [o, o + a, o + a + b, o, o + a + b, o + b]:
		st.add_vertex(v)

func _side(st: SurfaceTool, o: Vector3, a: Vector3, k: float, nrm: Vector3, c: Color) -> void:
	# верхний кубик бока — травяной, ниже — земля
	var g := minf(k, voxel)
	_quad(st, o + Vector3(0, k - g, 0), Vector3(0, g, 0), a, nrm, c)
	if k > g:
		_quad(st, o, Vector3(0, k - g, 0), a, nrm, dirt)

func _mm(mesh: Mesh, xs: Array, cols: Array) -> void:
	if xs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _plants(rng: RandomNumberGenerator) -> void:
	var n := size
	var half := float(n) * 0.5 * voxel
	var clump := FastNoiseLite.new()
	clump.seed = rng.randi()
	clump.frequency = 0.12
	var bx := BoxMesh.new()
	bx.size = Vector3.ONE
	var tx: Array = []
	var tc: Array = []
	var fx: Array = []
	var fc: Array = []
	for z in n:
		for x in n:
			var h := _hm[z * n + x]
			var base := Vector3(float(x) * voxel - half, h, float(z) * voxel - half)
			var tn := int(tufts * 3.0 + rng.randf())
			for i in tn:
				var hh := rng.randf_range(0.15, 0.32) * tuft_height
				var w := rng.randf_range(0.08, 0.14)
				var p := base + Vector3(rng.randf() * voxel, hh * 0.5, rng.randf() * voxel)
				tx.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, hh, w)), p))
				tc.append(grass2.lerp(grass, rng.randf()).lightened(rng.randf_range(0.0, 0.12)))
			var cl := clump.get_noise_2d(x, z) * 0.5 + 0.5
			var pf := flowers * lerpf(1.0, cl * cl * 3.0, flower_clumps)
			if rng.randf() < pf and not flower_colors.is_empty():
				var col := flower_colors[int(cl * 7.0 + rng.randf() * 1.5) % flower_colors.size()]
				var s := flower_size * rng.randf_range(0.8, 1.2)
				var p2 := base + Vector3(rng.randf_range(0.2, 0.8) * voxel, 0.0, rng.randf_range(0.2, 0.8) * voxel)
				# стебель и цветок
				tx.append(Transform3D(Basis.from_scale(Vector3(0.06, s * 1.6, 0.06)), p2 + Vector3(0, s * 0.8, 0)))
				tc.append(grass.darkened(0.15))
				fx.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.6, s)), p2 + Vector3(0, s * 1.6 + s * 0.3, 0)))
				fc.append(col)
	_mm(bx, tx, tc)
	_mm(bx, fx, fc)

func _trees(rng: RandomNumberGenerator) -> void:
	var defs: Array = trees.duplicate()
	if defs.is_empty():
		var dir := DirAccess.open("res://config/trees")
		if dir != null:
			for f in dir.get_files():
				var fp := f.trim_suffix(".remap")
				if fp.ends_with(".tres"):
					var td := load("res://config/trees/" + fp) as TreeDef
					if td != null:
						defs.append(td)
	if defs.is_empty() or tree_count <= 0:
		return
	var vs := tree_voxel
	if vs <= 0.0:
		vs = 0.5
		var lv := 0.25
		if ResourceLoader.exists("res://config/game_config.tres"):
			var gc: Resource = load("res://config/game_config.tres")
			if gc != null and gc.get("look_voxel") != null:
				lv = float(gc.get("look_voxel"))
		var pv := 2
		if ResourceLoader.exists("res://config/world.tres"):
			var wd := load("res://config/world.tres") as WorldDef
			if wd != null:
				pv = int(wd.prop_voxel)
		vs = TreeGen.voxel_size(lv, pv)
	var n := size
	var half := float(n) * 0.5 * voxel
	var placed: Array[Vector3] = []
	var meshes := {}
	for i in tree_count:
		var p := Vector3.ZERO
		var ok := false
		for tr in 40:
			p = Vector3(rng.randf_range(-half * 0.92, half * 0.92), 0.0, rng.randf_range(-half * 0.92, half * 0.92))
			if Vector2(p.x, p.z).length() < half * tree_clear * 2.0:
				continue
			# не на пути камеры
			if absf(Vector2(p.x, p.z).length() - cam_radius) < 5.0:
				continue
			ok = true
			for q in placed:
				if q.distance_to(p) < 9.0:
					ok = false
			if ok:
				break
		if not ok:
			continue
		placed.append(p)
		var td: TreeDef = defs[rng.randi() % defs.size()]
		var k := "%s#%d" % [td.resource_path, rng.randi() % 3]
		if not meshes.has(k):
			var r2 := RandomNumberGenerator.new()
			r2.seed = hash(k) + meadow_seed
			var tg := TreeGen.new()
			tg.build(td, r2, vs, 1.0, 1.0)
			meshes[k] = tg.mesh(td.bark, td.leaf, td.leaf2, _mat())
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[k]
		p.y = _h_at(p)
		mi.transform = Transform3D(Basis(Vector3.UP, float(rng.randi() % 4) * PI * 0.5).scaled(Vector3.ONE * tree_scale), p)
		add_child(mi)

func _clouds(rng: RandomNumberGenerator, ph: DayPhaseDef) -> void:
	if clouds <= 0:
		return
	# облака из кубиков: плоское дно, кучевые верхушки
	var bx := BoxMesh.new()
	bx.size = Vector3.ONE
	var xs: Array = []
	var cs: Array = []
	var lit := ph.cloud_lit if ph.clouds_own else Color(1, 1, 1)
	var shade := ph.cloud_shade if ph.clouds_own else Color(0.78, 0.82, 0.95)
	for i in clouds:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(90.0, 260.0)
		var c := Vector3(cos(ang) * dist, cloud_height + rng.randf_range(-10.0, 25.0), sin(ang) * dist)
		var w := rng.randf_range(18.0, 40.0)
		var cube := rng.randf_range(3.0, 4.5)
		var nb := int(w / cube)
		for j in nb * 3:
			var lx := rng.randf_range(-w * 0.5, w * 0.5)
			var lz := rng.randf_range(-w * 0.25, w * 0.25)
			var top := (1.0 - absf(lx) / (w * 0.5)) * w * 0.35 * rng.randf_range(0.4, 1.0)
			var hcnt := maxi(1, int(top / cube))
			for y in hcnt:
				var p := c + Vector3(snappedf(lx, cube), float(y) * cube, snappedf(lz, cube))
				xs.append(Transform3D(Basis.from_scale(Vector3.ONE * cube), p))
				cs.append(shade.lerp(lit, clampf(float(y + 1) / float(hcnt), 0.0, 1.0)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bx
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		mm.set_instance_color(i, cs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
