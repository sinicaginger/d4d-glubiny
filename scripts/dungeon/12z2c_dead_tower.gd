extends "res://scripts/dungeon/12z2b_night_root.gd"
# ЗАБРОШЕННАЯ ВЫШКА (config/dead_tower.tres — DeadTowerDef) стоит над корнем кошмара: место, круг, твари, утро и цветы — его (12z2b_night_root.gd).
# Здесь — сама вышка, контейнеры, забор, столбы с проводами и глаз-прожектор. Мох днём и всё стрёмное ночью показывает shaders/old_yard.gdshader,
# поэтому волна перехода, рассвет и погашенная вышка меняют их сами. Формы — scripts/common/dead_tower_mesh.gd.
# Вышек столько, сколько корней (night_root.tres → count), от слабых земель к сильным. Каждая следующая труднее (_dt_hard), и деталей ей нужно больше (_dt_need).
# ДЛЯ БОЛЬШОГО ГЛАЗА В НЕБЕ: _towers_off() — погасли все вышки, он закрывается.

const DT_FILE := "res://config/dead_tower.tres"
const DT_PART := "tower_part"  # config/materials/tower_part.tres
const DT_FAR := 170.0          # дальше — вышка для дали
const DT_BOXES := [[Vector2(-10.0, -8.5), 0.5], [Vector2(10.5, -5.5), -0.3], [Vector2(8.5, 10.5), 1.25]]   # четвёртый лежит на втором
const DT_YARD := 15.0          # забор: половина стороны, м
const DT_FENCE := [0.05, 0.1, 0.62, 0.3, 0.2, 0.85, 0.95, 0.4, 0.15, 0.25,  0.9, 0.7, 0.35, 0.12, 0.08, 0.45, 0.8, 0.97, 0.5, 0.52,
	0.75, 0.28, 0.18, 0.22, 0.38, 0.65, 0.99, 0.88, 0.42, 0.33,  0.93, 0.96, 0.55, 0.48, 0.91, 0.98, 0.86, 0.58, 0.44, 0.24]   # пролёт цел, если его число не больше fence

var _dt_d: DeadTowerDef = null
var _dt_root: NightRootDef = null    # настройки корня со словами и светом вышки
var _dt_built := false
var _dt_sum := ""
var _dt_forms := {}
var _dt_soon := [-1, null]   # цветущий мох вышки: задание и готовая сетка
var _dt_say := 0.0

func _dtd() -> DeadTowerDef:
	if _dt_d == null:
		_dt_d = load(DT_FILE) as DeadTowerDef if ResourceLoader.exists(DT_FILE) else null
		if _dt_d == null:
			_dt_d = DeadTowerDef.new()
			_dt_d.enabled = false
	return _dt_d

func _nrd() -> NightRootDef:
	if _nr_d == null:
		_dt_root = null
	var d := super()
	var t := _dtd()
	if not t.enabled:
		return d
	if _dt_root == null:
		_dt_root = d.duplicate() as NightRootDef
		for nm: String in ["map_title", "wake_text", "day_text", "start_text", "hold_text", "out_text", "done_title", "all_title"]:
			_dt_root.set(nm, t.get(nm))
		_dt_root.glow_color = t.glow_color.lightened(0.12)
	return _dt_root

# большому глазу смотреть больше нечем
func _towers_off() -> bool:
	return _dtd().enabled and _dtd().close_eye and _nr_built and not night_roots.is_empty() and night_roots.all(func(r: Dictionary) -> bool: return _nr_state(r) > 0)

# ───── МЕСТО ─────

# двору нужно место поровнее, в зелёной земле. Нет такого — покруче, потом любое, где встал бы корень
func _nr_find(at: Array) -> void:
	if not _dtd().enabled:
		super(at)
		return
	var n := at.size()
	var t := _dtd()
	var all := _nrd().count
	if n == 0:   # первая — на зелёной земле, остальные от неё
		_nrd().count = 1
		_nr_own_only = true
		for h: float in [2.8, 5.0]:
			if at.is_empty():
				_dt_even = h
				super(at)
		_nr_own_only = false
		_nrd().count = all
	if t.shore_one and all > 3 and n < all and not at.any(func(a: Array) -> bool: return _dt_beach(Vector2i(int(a[0]), int(a[1])))):
		_dt_shore_find(at)
	if t.snow_one and all > 2 and at.size() < all and not at.any(func(a: Array) -> bool: return _dt_cold(Vector2i(int(a[0]), int(a[1])))):
		_nrd().count = at.size() + 1
		_dt_snow = true
		_dt_from = _land_level(Vector2i(int(at[0][0]), int(at[0][1]))) if not at.is_empty() else 0
		_nr_own_only = true
		for h: float in [2.8, 5.0]:
			if at.size() < _nrd().count:
				_dt_even = h
				super(at)
		_dt_snow = false
		_nrd().count = all
	for q: Array in [[2.8, 0.3, true], [5.0, 0.3, true], [5.0, 9.0, true], [2.8, 0.3, false], [5.0, 0.3, false], [0.0, 9.0, false]]:   # сперва каждой — своя земля
		if at.size() < _nrd().count:
			_dt_even = q[0]
			_dt_climate = q[1]
			_nr_own_only = q[2]
			super(at)
	_dt_even = 0.0
	_nr_own_only = false
	# от слабых земель к сильным. Те, что уже стояли, остаются первыми
	var add := at.slice(n)
	var start := wild_cell if wild_cell.x >= 0 else village_cell
	var hard := func(a: Array) -> float: return _land_level(Vector2i(int(a[0]), int(a[1]))) * 10000.0 + Vector2(int(a[0]) - start.x, int(a[1]) - start.y).length()
	add.sort_custom(func(a: Array, b: Array) -> bool: return hard.call(a) < hard.call(b))
	if n == 0:   # первая — самая простая: не во льду и не у моря
		for i in add.size():
			var c := Vector2i(int(add[i][0]), int(add[i][1]))
			if not _dt_cold(c) and not _dt_beach(c):
				add.push_front(add.pop_at(i))
				break
	at.resize(n)
	at.append_array(add)

var _dt_climate := 0.3
var _dt_snow := false      # ищем место в снегах
var _dt_from := 0          # и не слабее земли первой вышки

func _dt_cold(c: Vector2i) -> bool:
	return _surf_biome_at(c).climate <= -0.3

func _dt_beach(c: Vector2i) -> bool:
	return not coast_s.is_empty() and coast_s[_idx(c.x, c.y)] < _wdef().beach_width * _coast_k

func _dt_dry(c: Vector2i) -> bool:
	return c.x > 5 and c.y > 5 and c.x < MAP_W - 6 and c.y < MAP_H - 6 and _walk(c) and not _in_water(c) and not surf_props.has(c)

# место поровнее на пляже, море рядом
func _dt_shore_find(at: Array) -> void:
	var start := wild_cell if wild_cell.x >= 0 else village_cell
	var used: Array[Vector2i] = []
	for a: Array in at:
		used.append(Vector2i(int(a[0]), int(a[1])))
	var best := Vector2i(-1, -1)
	var bd := INF
	for y in range(12, MAP_H - 12, 2):
		Loading.tick()
		for x in range(12, MAP_W - 12, 2):
			var c := Vector2i(x, y)
			var far := Vector2(c - start).length()
			if far >= bd or not _dt_beach(c) or not _dt_dry(c) or not _surf_far(c, used, _nrd().gap / CELL):
				continue
			var h := _fh(c)
			var ok := true
			var sea := false
			for k in 12:
				var v := Vector2.from_angle(TAU * k / 12.0)
				for q: float in [1.5, 3.5, 6.0]:
					var s := c + Vector2i((v * q).round())
					ok = ok and _dt_dry(s) and absf(_fh(s) - h) < 1.6
				var w := c + Vector2i((v * 11.0).round())
				sea = sea or _inb(w.x, w.y) and _in_water(w)
			if ok and sea and not _edge_near(_cc(c), 2.5):
				bd = far
				best = c
	if best.x >= 0:
		at.append([best.x, best.y])

# спокойный пляж (world.tres → beach_calm) закрыт для мобов и мест. Вокруг вышки — открыт, иначе твари её не защитят
func _dt_shore_open(c: Vector2i) -> void:
	for y in range(-10, 11):
		for x in range(-10, 11):
			var q := c + Vector2i(x, y)
			if _inb(q.x, q.y) and _walk(q) and not _in_water(q):
				surf_reach[_idx(q.x, q.y)] = 1

var _dt_even := 0.0    # на сколько метров земля двора может быть выше или ниже середины (0 — не смотрим)

func _mng_ok(c: Vector2i, free: int, drop: float, edge := true) -> bool:
	if _dt_even <= 0.0:
		return super(c, free, drop, edge)
	if (not _dt_cold(c) or _land_level(c) < _dt_from) if _dt_snow else absf(_surf_biome_at(c).climate) >= _dt_climate:
		return false
	var o := _cc(c)
	var h := _surf_raw(o.x, o.z)
	for k in 12:
		var v := Vector2.from_angle(TAU * k / 12.0)
		for q: float in [7.0, 13.0]:
			if absf(_surf_raw(o.x + v.x * q, o.z + v.y * q) - h) > _dt_even or not _walk(_cell_of(o + Vector3(v.x, 0, v.y) * q)):
				return false
	return super(c, free, drop, edge)

func _nr_clear() -> void:
	for r: Dictionary in night_roots:
		if is_instance_valid(r.get("yard")):
			(r["yard"] as Node).queue_free()
	super()
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return String(m["kind"]) != "dead_tower")

func _nr_build() -> void:
	_dt_built = _dtd().enabled
	_dt_sum = FileWatch.md5(DT_FILE)
	_dt_soon_drop()
	_dt_forms.clear()
	super()

func _nr_make(c: Vector2i, i: int) -> void:
	var n := night_roots.size()
	if _dtd().enabled and _dt_beach(c):
		_dt_shore_open(c)
	super(c, i)
	if _dtd().enabled and night_roots.size() > n:
		_dt_make(night_roots[-1])

# ───── ПОСТРОЙКА ─────

func _dt_form(nm: String, make: Callable) -> Variant:
	if not _dt_forms.has(nm):
		_dt_forms[nm] = make.call()
	return _dt_forms[nm]

func _dt_mats() -> Array:
	var t := _dtd()
	var out := []
	for i in 4:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/old_yard.gdshader")
		m.set_shader_parameter("part", i)
		m.set_shader_parameter("soft", AnimeBuild.on())
		m.set_shader_parameter("rust", t.rust)
		m.set_shader_parameter("moss_color", t.moss_color)
		m.set_shader_parameter("moss", t.moss)
		m.set_shader_parameter("glow_color", t.glow_color)
		out.append(m)
	return out

func _dt_add(nd: Node3D, m: Mesh, mat: Material, see: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.visibility_range_end = see
	nd.add_child(mi)
	return mi

func _dt_solid(nd: Node3D, at: Vector3, size: Vector3, layer := 1) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.position = at
	b.collision_layer = layer
	if layer != 1:
		b.collision_mask = 0
	b.add_child(cs)
	nd.add_child(b)

# точка двора: x, z от середины вышки
func _dt_at(o: Vector3, yaw: float, p: Vector2) -> Vector3:
	var w := o + Vector3(p.x, 0, p.y).rotated(Vector3.UP, yaw)
	w.y = _surf_raw(w.x, w.z)
	return w

# встанет ли сюда вещь: клетки под ней пустые, земля не скачет. Высоты — в out
func _dt_free(o: Vector3, yaw: float, p: Vector2, turn: float, hx: float, hz: float, r: Dictionary, slope := 1.3) -> bool:
	var lo := INF
	var hi := -INF
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var w := _dt_at(o, yaw, p + Vector2(x * hx, z * hz).rotated(-turn))
			var c := _cell_of(w)
			if not _find_free(c) and not (r["props"] as Array).has(c):
				return false
			lo = minf(lo, w.y)
			hi = maxf(hi, w.y)
	return hi - lo < slope

func _dt_take(r: Dictionary, w: Vector3, reach: Vector2, basis_: Basis) -> void:   # клетки заняты: ни мобов, ни травы, ни находок
	var x := -reach.x
	while x <= reach.x:
		var z := -reach.y
		while z <= reach.y:
			var p := w + basis_ * Vector3(x, 0, z)
			var q := _cell_of(p)
			if not surf_props.has(q):
				surf_props[q] = "dead_tower"
				nomob_cells[q] = true
				(r["props"] as Array).append(q)
			(r["press"] as Array).append([Vector2(p.x, p.z), 0.8])
			z += 1.0
		x += 1.0

# вещь ложится по склону
func _dt_lay(w: Vector3, yaw: float) -> Transform3D:
	var e := 1.6
	var n := Vector3(_surf_raw(w.x - e, w.z) - _surf_raw(w.x + e, w.z), e * 2.0, _surf_raw(w.x, w.z - e) - _surf_raw(w.x, w.z + e)).normalized()
	var b := Basis(Vector3.UP, yaw)
	var tilt := Vector3.UP.cross(n)
	if tilt.length() > 0.001:
		b = Basis(tilt.normalized(), Vector3.UP.angle_to(n)) * b
	return Transform3D(b, w - Vector3(0, 0.06, 0))

func _dt_make(r: Dictionary) -> void:
	var t := _dtd()
	var o: Vector3 = r["o"]
	var c: Vector2i = r["cell"]
	var yard := Node3D.new()
	yard.name = "DeadTower%d" % int(r["i"])
	world_root.add_child(yard)
	r["yard"] = yard
	r["press"] = []
	r["mats"] = _dt_mats()
	r["night"] = []
	r["doors"] = []
	r["power"] = 0.0
	r["gaze"] = 0.0
	r["rest"] = 0.0
	# поворот, при котором встаёт больше всего
	var yaw := 0.0
	var most := -1.0
	for k in 8:
		var a := TAU * k / 8.0 + float(posmod(hash(c), 100)) * 0.004
		var n := 0.0
		for b: Array in DT_BOXES:
			n += 1.0 if _dt_free(o, a, b[0], b[1], 1.4, 3.3, r) else 0.0
		for z: float in [22.0, 38.0]:
			n += 0.6 if _dt_free(o, a, Vector2(0, z), 0.0, 0.5, 0.5, r) else 0.0
		if n > most + 0.01:
			most = n
			yaw = a
	r["yaw"] = yaw
	var mats: Array = r["mats"]
	var tw := Node3D.new()
	tw.position = o
	tw.rotation.y = yaw
	yard.add_child(tw)
	r["tw"] = tw
	_dt_add(tw, _dt_form("pylon", func() -> Mesh: return DeadTowerMesh.pylon(t.metal, t.rusty)), mats[0], DT_FAR)
	var far := _dt_add(tw, _dt_form("far", func() -> Mesh: return DeadTowerMesh.pylon(t.metal, t.rusty, 2.3)), mats[0], 0.0)
	far.visibility_range_begin = DT_FAR
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r["moss_mi"] = _dt_add(tw, null, mats[1], 110.0)
	var cl := _dt_add(tw, _dt_form("climb", func() -> Mesh: return AnimeBuild.grid(DeadTowerMesh.climbers(), NightRootMesh.cols(_nrd().root_color.darkened(0.45)), mats[2], 0.14, true, false, true)), mats[2], DT_FAR)
	(r["night"] as Array).append(cl)
	for i in 4:
		var a := DeadTowerMesh.corner(i, 0.0)
		var b := DeadTowerMesh.corner(i, 7.0)
		_dt_solid(tw, (a + b) * 0.5, Vector3(0.7, 8.0, 0.7))
		_dt_solid(tw, a, Vector3(1.3, 0.8, 1.3))
		_dt_take(r, _dt_at(o, yaw, Vector2(a.x, a.z)), Vector2(0.4, 0.4), Basis())
	_dt_boxes(r)
	_dt_fence(r)
	if t.wires:
		_dt_wires(r)
	if t.eye:
		_dt_eye_make(r, r)
		if t.two_eyes > 0 and int(r["i"]) + 1 >= t.two_eyes:   # второй глаз — такой же, только на другой стороне
			var back := Node3D.new()
			back.rotation.y = PI
			tw.add_child(back)
			r["eye2"] = {"tw": back, "o": o, "i": r["i"], "gaze": 0.0, "rest": 0.0}
			_dt_eye_make(r["eye2"], r)
	if t.snow_one and _dt_cold(c):
		_dt_ice_make(r)
	if t.blink:
		_dt_blink_make(r)
	for q: Array in DT_YARD_LAMPS:   # железо освещено изнутри
		var l := OmniLight3D.new()
		l.position = q[0]
		l.light_color = t.glow_color
		l.light_energy = 0.0
		l.omni_range = q[1]
		l.set_meta("k", q[2])
		l.distance_fade_enabled = true
		l.distance_fade_begin = 110.0
		l.distance_fade_length = 30.0
		tw.add_child(l)
		(r["night"] as Array).append(l)
	_dt_show(r)

const DT_YARD_LAMPS := [[Vector3(0, 19.0, 0), 15.0, 5.0], [Vector3(0, 27.0, 0), 13.0, 5.0], [Vector3(-3.0, 4.0, -9.0), 9.0, 1.6]]

# лёд на ногах вышки и вокруг корня
func _dt_ice_make(r: Dictionary) -> void:
	r["ice"] = 1.0 if _nr_state(r) == 0 else 0.0
	var m: Mesh = _dt_form("ice", func() -> Mesh:
		var ice := IceMesh.new()
		ice.rng.seed = 7
		for i in 4:
			for k in 5:
				var y := 0.4 + k * 1.5
				var a := DeadTowerMesh.corner(i, y)
				var out := Vector3(a.x, 0, a.z).normalized().rotated(Vector3.UP, ice.rng.randf_range(-0.9, 0.9))
				ice.crystal(a - out * 0.3 + Vector3(0, -0.9, 0), a + out * ice.rng.randf_range(0.7, 1.6) + Vector3(0, ice.rng.randf_range(1.4, 2.8), 0), ice.rng.randf_range(0.45, 0.85) * (1.2 - k * 0.12))
		for i in 11:
			var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 11.0 + ice.rng.randf_range(-0.2, 0.2))
			var far := ice.rng.randf_range(1.6, 2.7)
			ice.crystal(d * far + Vector3(0, -0.8, 0), d * (far + ice.rng.randf_range(0.2, 0.9)) + Vector3(0, ice.rng.randf_range(1.4, 3.6), 0), ice.rng.randf_range(0.4, 0.8))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = ice.v
		arr[Mesh.ARRAY_NORMAL] = ice.n
		arr[Mesh.ARRAY_COLOR] = ice.c
		var out_m := ArrayMesh.new()
		out_m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return out_m)
	r["ice_mi"] = _dt_add(r["tw"], m, _ice_mat(0.25), 220.0)
	_dt_ice_show(r)

func _dt_ice_show(r: Dictionary) -> void:
	var mi: MeshInstance3D = r["ice_mi"]
	var k: float = r["ice"]
	mi.visible = k > 0.01
	mi.scale = Vector3(lerpf(0.86, 1.0, k), maxf(0.05, k), lerpf(0.86, 1.0, k))

# огонёк на верхушке для обычных ночей
func _dt_blink_make(r: Dictionary) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.disable_fog = true
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.35, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
	var tx := GradientTexture2D.new()
	tx.gradient = g
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = tx
	var q := QuadMesh.new()
	var mi := _dt_add(r["tw"], q, m, 0.0)
	mi.position.y = DeadTowerMesh.TOP + 0.6
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	r["blink"] = mi

# обычная ночь: изредка вздрагивает огонёк той, что проснётся следующей. 0…1
func _dt_blink_k(r: Dictionary) -> float:
	var t := _dtd()
	if _dread_tonight() or _night_dread() < 0.6 or not is_same(r, _nr_next()):
		return 0.0
	var s := fmod(_t, t.blink_every)
	if s > 2.6:
		return 0.0
	return [0.0, 1.0, 0.25, 0.0, 0.9, 0.5, 1.0, 1.0, 0.7, 0.15, 0.6, 0.1, 0.0][int(s * 5.0)]

func _dt_blink_tick(r: Dictionary, far: float) -> void:
	var k := _dt_blink_k(r)
	var mi: MeshInstance3D = r["blink"]
	mi.visible = k > 0.0
	if k > 0.0:
		mi.scale = Vector3.ONE * clampf(far * 0.05, 3.0, 22.0)   # издалека тоже видно
		(mi.material_override as StandardMaterial3D).albedo_color = Color(_dtd().glow_color.lightened(0.2) * (k * 1.4 / maxf(0.05, _surf_env.tonemap_exposure)), 1.0)

func _dt_boxes(r: Dictionary) -> void:
	var t := _dtd()
	var o: Vector3 = r["o"]
	var yaw: float = r["yaw"]
	var mats: Array = r["mats"]
	var cols := [t.box_1, t.box_2, t.box_3, t.box_1.lerp(t.box_3, 0.5)]
	var second := Transform3D()
	var made := {}
	for i in mini(t.containers, 4):
		var xf := Transform3D()
		if i == 3:   # сверху, криво
			if not made.has(1):
				continue
			xf = second * Transform3D(Basis(Vector3.UP, 0.42), Vector3(-0.25, DeadTowerMesh.BOX.y - 0.02, 0.5))
		else:
			var at := Vector2.INF
			for s: float in [0.0, 0.18, -0.18, 0.36, -0.36, 0.55, -0.55]:
				var p: Vector2 = (DT_BOXES[i][0] as Vector2).rotated(s)
				if _dt_free(o, yaw, p, DT_BOXES[i][1], 1.4, 3.3, r):
					at = p
					break
			if at == Vector2.INF:
				continue
			xf = _dt_lay(_dt_at(o, yaw, at), yaw + float(DT_BOXES[i][1]))
			_dt_take(r, xf.origin, Vector2(1.2, 3.0), xf.basis)
		made[i] = true
		if i == 1:
			second = xf
		var nd := Node3D.new()
		nd.transform = xf
		(r["yard"] as Node3D).add_child(nd)
		var col: Color = cols[i]
		var open := i == 0
		_dt_add(nd, _dt_form("box%d" % i, func() -> Mesh: return DeadTowerMesh.container(col, t.rusty, open)), mats[0], 260.0)
		for s: float in [-1.0, 1.0]:
			var dr := _dt_add(nd, _dt_form("door%d%s" % [i, s], func() -> Mesh: return DeadTowerMesh.door(col, t.rusty, -s)), mats[0], 260.0)
			dr.position = Vector3(s * (DeadTowerMesh.BOX.x * 0.5 - 0.1), 0, -DeadTowerMesh.BOX.z * 0.5 + 0.02)
			if open:   # ночью приоткрыта
				(r["doors"] as Array).append([dr, -s * (1.75 if s > 0.0 else 0.5)])
			elif i == 2 and s > 0.0:
				dr.rotation.y = -0.35
		if open:
			(r["night"] as Array).append(_dt_add(nd, _dt_form("stares", func() -> Mesh: return DeadTowerMesh.stares()), mats[2], 90.0))
		if t.moss > 0.0:
			_dt_add(nd, _dt_form("bmoss%d" % i, func() -> Mesh: return AnimeBuild.grid(DeadTowerMesh.box_moss(i), DeadTowerMesh.moss_cols(t.moss_color, t.moss_color, t.moss_color), mats[1], 0.2, false, false, true)), mats[1], 110.0)
		_dt_solid(nd, Vector3(0, DeadTowerMesh.BOX.y * 0.5 - 0.3, 0), DeadTowerMesh.BOX + Vector3(0, 0.6, 0))

func _dt_fence(r: Dictionary) -> void:
	var t := _dtd()
	if t.fence <= 0.0:
		return
	var o: Vector3 = r["o"]
	var yaw: float = r["yaw"]
	var mats: Array = r["mats"]
	var link := _dt_link()
	for i in 40:
		if t.fence < DT_FENCE[i]:
			continue
		var side := i / 10
		var u := -DT_YARD + float(i % 10) * DeadTowerMesh.PANEL
		var a := Vector2(u, -DT_YARD).rotated(side * PI * 0.5)
		var b := Vector2(u + DeadTowerMesh.PANEL, -DT_YARD).rotated(side * PI * 0.5)
		var wa := _dt_at(o, yaw, a)
		var wb := _dt_at(o, yaw, b)
		var ok := absf(wa.y - wb.y) < 1.4
		for q: Vector3 in [wa, wa.lerp(wb, 0.5), wb]:
			ok = ok and (_find_free(_cell_of(q)) or String(surf_props.get(_cell_of(q), "")) == "dead_tower")
		if not ok:
			continue
		var bx := (wb - wa) / DeadTowerMesh.PANEL
		var flat := Vector3(bx.x, 0, bx.z).normalized()
		var lean := 0.0
		match posmod(hash([r["cell"], i]), 7):
			0: lean = 0.16
			1: lean = -0.12
			2: lean = 0.05
		if i == 20 or i == 32:   # этот лежит почти на земле
			lean = 1.32
		_dt_panel(r["yard"], Transform3D(Basis(bx, Vector3.UP.rotated(flat, lean), flat.cross(Vector3.UP)), wa), i % 3, lean < 1.0, mats, link)

# один пролёт: столбы, сетка, чуть мха. Из таких же собран забор у старого хлама (12z9b_scrap.gd)
func _dt_panel(to: Node3D, xf: Transform3D, v: int, hard: bool, mats: Array, link: Material) -> void:
	var t := _dtd()
	var nd := Node3D.new()
	nd.transform = xf
	to.add_child(nd)
	_dt_add(nd, _dt_form("post", func() -> Mesh: return DeadTowerMesh.post(t.metal.darkened(0.1), t.rusty)), mats[0], 150.0)
	var nt := _dt_add(nd, _dt_form("net", func() -> Mesh: return DeadTowerMesh.net()), link, 110.0)
	nt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if t.moss > 0.0:
		_dt_add(nd, _dt_form("fmoss%d" % v, func() -> Mesh: return AnimeBuild.grid(DeadTowerMesh.fence_moss(v), DeadTowerMesh.moss_cols(t.moss_color, t.moss_color, t.moss_color), mats[1], 0.2, false, false, true)), mats[1], 90.0)
	if hard:
		_dt_solid(nd, Vector3(DeadTowerMesh.PANEL * 0.5, DeadTowerMesh.FENCE_H * 0.5, 0), Vector3(DeadTowerMesh.PANEL, DeadTowerMesh.FENCE_H + 0.8, 0.12), CAP_FENCE)

func _dt_link() -> ShaderMaterial:
	var t := _dtd()
	var link := ShaderMaterial.new()
	link.shader = load("res://shaders/chain_link.gdshader")
	link.set_shader_parameter("wire", t.metal.lerp(t.rust, t.rusty * 0.6).lightened(0.15))
	return link

func _dt_wires(r: Dictionary) -> void:
	var o: Vector3 = r["o"]
	var yaw: float = r["yaw"]
	var mats: Array = r["mats"]
	var tw: Node3D = r["tw"]
	var m := DeadTowerMesh.new()
	var ends: Array[Vector3] = []
	var far := []
	for q: Array in [[1, -1.0], [1, 1.0], [0, 1.0]]:
		ends.append(DeadTowerMesh.tip(q[0], q[1]) + Vector3(0, -1.4, 0))
		far.append(0.0)
	var was := ends.duplicate()
	for k in 2:
		var p := Vector2(1.5 if k == 1 else 0.0, 22.0 + 17.0 * k)
		if not _dt_free(o, yaw, p, 0.0, 0.4, 0.4, r):
			break
		var w := _dt_at(o, yaw, p)
		var lean := Basis(Vector3.BACK, [0.09, -0.2][k]) * Basis(Vector3.RIGHT, [-0.05, 0.12][k])
		var xf := tw.global_transform.affine_inverse() * Transform3D(Basis(Vector3.UP, yaw) * lean, w)
		var nd := Node3D.new()
		nd.transform = xf
		tw.add_child(nd)
		_dt_add(nd, _dt_form("pole", func() -> Mesh: return DeadTowerMesh.pole(_dtd().metal)), mats[0], 220.0)
		_dt_solid(nd, Vector3(0, 4.0, 0), Vector3(0.4, 9.0, 0.4))
		_dt_take(r, w, Vector2.ZERO, Basis())
		var tips := [xf * Vector3(-1.35, 8.3, 0), xf * Vector3(1.35, 8.3, 0), xf * Vector3(0, 8.5, 0)]
		for i in 3:
			if k == 1 and i == 1:   # оборвался: лежит на траве
				var g := _dt_at(o, yaw, p + Vector2(3.0, -9.0))
				far[i] = m.wire(was[i], tw.global_transform.affine_inverse() * (g + Vector3(0, 0.05, 0)), 0.5, far[i])
				continue
			far[i] = m.wire(was[i], tips[i], 1.1 if k == 0 else 0.8, far[i])
			was[i] = tips[i]
	for i in 3:   # с другой стороны провода обрезаны и висят
		m.wire(ends[i], ends[i] + Vector3(0.3 * i - 0.2, -[9.0, 14.0, 5.0][i], -0.8 - 0.5 * i), 0.0, 4.0 * i)
	var mi := _dt_add(tw, m.done(), mats[3], 200.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# e — сам глаз (у первого это и есть вышка), r — вышка
func _dt_eye_make(e: Dictionary, r: Dictionary) -> void:
	var t := _dtd()
	var mats: Array = r["mats"]
	var head := Node3D.new()
	head.position = DeadTowerMesh.EYE
	head.rotation = Vector3(-0.75, 0.25, 0)
	head.scale = Vector3.ONE * 1.3
	(e["tw"] as Node3D).add_child(head)
	_dt_add(head, _dt_form("lamp", func() -> Mesh: return DeadTowerMesh.lamp(t.metal.darkened(0.12), t.rusty)), mats[0], DT_FAR)
	var ball := _dt_add(head, _dt_form("ball", func() -> Mesh:
		return _dt_lit(AnimeBuild.grid(DeadTowerMesh.eyeball(), [Color.BLACK, Color(0.6, 0.55, 0.56), Color(0.45, 0.06, 0.05), t.glow_color, Color(0.01, 0.01, 0.01)], mats[2], 0.1, false, true, true), t.glow_color)), mats[2], DT_FAR)
	ball.position.z = -0.45
	var sp := SpotLight3D.new()
	sp.position.z = -1.6
	sp.light_color = t.glow_color.lightened(0.15)
	sp.light_energy = 0.0
	sp.spot_range = t.eye_far + 6.0
	sp.spot_angle = 9.0
	sp.spot_angle_attenuation = 0.4
	sp.spot_attenuation = 0.35
	sp.shadow_enabled = true
	head.add_child(sp)
	var cy := CylinderMesh.new()
	cy.bottom_radius = 0.7
	cy.top_radius = 0.7 + t.eye_far * tan(deg_to_rad(8.0))
	cy.height = t.eye_far
	cy.radial_segments = 24
	cy.rings = 1
	cy.cap_top = false
	cy.cap_bottom = false
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/night_root.gdshader")
	bm.set_shader_parameter("tint", t.glow_color)
	var ray := _dt_add(head, cy, bm, 220.0)
	ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ray.rotation.x = -PI * 0.5
	ray.position.z = -1.4 - t.eye_far * 0.5
	e["head"] = head
	e["spot"] = sp
	e["ray"] = bm
	e["ray_mi"] = ray
	(r["night"] as Array).append_array([ball, sp, ray])
	e["aim"] = Vector3(0, 0, -12)      # куда смотрит, от середины вышки
	e["to"] = e["aim"]
	e["wait"] = 0.0

# радужке — собственный свет
func _dt_lit(m: ArrayMesh, col: Color) -> ArrayMesh:
	var arr := m.surface_get_arrays(0)
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var uv := PackedVector2Array()
	for c: Color in cs:
		uv.append(Vector2(2.6 if c.r > 0.7 and c.r - c.b > (col.r - col.b) * 0.5 else 0.22 if c.r > 0.4 and c.b > 0.3 else 0.5 if c.r > 0.3 else 0.0, 0.0))
	arr[Mesh.ARRAY_TEX_UV] = uv
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out

func _lit_grass() -> void:   # под ногами вышки и контейнерами трава не растёт
	if _lit_grass0 == null or not night_roots.any(func(r: Dictionary) -> bool: return r.has("press")):
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	for r: Dictionary in night_roots:
		for p: Array in r.get("press", []):
			_lit_press(_lit_grass0, p[0], p[1])
	super()
	_lit_grass0 = was

# ───── ДЕНЬ, НОЧЬ, ЦВЕТЫ ─────

# внутри вышки дерево не растёт: только цветы на ней и под ней
func _nr_tree() -> bool:
	return not _dtd().enabled

func _nr_show(r: Dictionary) -> void:
	super(r)
	if r.has("yard"):
		_dt_show(r)

func _dt_show(r: Dictionary) -> void:
	var m: Dictionary = r["mark"]
	if String(m["kind"]) == "night_root":
		m["kind"] = "dead_tower"
	if r["beam"] != null:   # луч бьёт с верхушки
		var b := r["beam"] as MeshInstance3D
		b.position.y = DeadTowerMesh.TOP + 1.0 + _nrd().beam_height * 0.5
	var look := "bloom" if _nr_state(r) == 2 else "moss"
	if look == String(r.get("moss", "")) or _dtd().moss <= 0.0:
		return
	r["moss"] = look
	var t := _dtd()
	var d := _nrd()
	var mats1: Material = r["mats"][1]
	if look == "bloom" and _dt_soon[0] >= 0:   # цветущий мох уже готовится в стороне
		WorkerThreadPool.wait_for_task_completion(_dt_soon[0])
		_dt_soon[0] = -1
		_dt_forms["tmoss_bloom"] = _dt_soon[1]
	var vg: VoxGrid = _dt_form("tmoss", func() -> VoxGrid: return DeadTowerMesh.pylon_moss())
	(r["moss_mi"] as MeshInstance3D).mesh = _dt_form("tmoss_" + look, func() -> Mesh:
		var cols := DeadTowerMesh.moss_cols(t.moss_color, d.petal_1, d.petal_2) if look == "bloom" else DeadTowerMesh.moss_cols(t.moss_color, t.moss_color, t.moss_color.lightened(0.05))
		return AnimeBuild.grid(vg, cols, mats1, 0.2, false, false, true))
	if AnimeBuild.on() and look == "moss" and _dt_soon[0] < 0 and not _dt_forms.has("tmoss_bloom"):   # иначе игра замерла бы на секунду, когда вышка оживает
		var out := [-1, null]
		var bloom := DeadTowerMesh.moss_cols(t.moss_color, d.petal_1, d.petal_2)
		_dt_soon = out
		out[0] = WorkerThreadPool.add_task(func() -> void: out[1] = AnimeBuild.soften(vg, bloom, [], 2, mats1))

func _exit_tree() -> void:
	_dt_soon_drop()
	super()

func _dt_soon_drop() -> void:
	if _dt_soon[0] >= 0:
		WorkerThreadPool.wait_for_task_completion(_dt_soon[0])
	_dt_soon = [-1, null]

# во сколько раз труднее вышка номер i
func _dt_mul(i: int, k := 1.0) -> float:
	return 1.0 + _dtd().harder * k * i

func _dt_hard(r: Dictionary) -> void:
	_nrd()
	if _dt_root == null or r.is_empty():
		return
	var i := int(r["i"])
	_dt_root.lull_time = _nr_d.lull_time * _dt_mul(i, 0.6) * (1.0 if _dt_pal(r, 4).is_empty() else 1.0 - _dtd().zap_help)
	_dt_root.wave_size = mini(6, roundi(_nr_d.wave_size * _dt_mul(i, 1.5)))

func _nr_lull_tick(delta: float) -> void:
	if nr_lull.is_empty() or not _dtd().enabled:
		super(delta)
		return
	var r: Dictionary = nr_lull["r"]
	_dt_hard(r)
	var ice := float(r.get("ice", 0.0))
	var was := maxf(0.04, float(nr_lull["k"]))
	super(delta)
	if nr_lull.is_empty() or bool(nr_lull["out"]):
		return
	var pal := _dt_pal(r, 1) if ice > 0.0 else _dt_pal(r, 4)
	if ice > 0.0:   # сперва тает лёд, вышка ещё не гаснет. Твари уже идут
		nr_lull["k"] = was
		r["ice"] = maxf(0.0, ice - delta * (1.0 if pal.is_empty() else 4.0) / _dtd().ice_time)
		if float(r["ice"]) <= 0.0:
			Audio.play("crate", r["o"], -2.0, 1.6)
	_dt_pal_t -= delta
	if not pal.is_empty() and _dt_pal_t <= 0.0:
		_dt_pal_t = 1.1
		_dt_pal_show(r, pal, ice > 0.0)

# ───── ДРУЗЬЯ ─────

var _dt_pal_t := 0.0

# кто из друзей в круге умеет это: 1 — огонь, 4 — молния (CreatureDef.element)
func _dt_pal(r: Dictionary, element: int) -> Dictionary:
	if _dtd().friends:
		for f: Dictionary in _fr:
			if is_instance_valid(f["node"]) and not _fr_out(f) and (f["def"] as CreatureDef).element == element and (f["node"] as Node3D).global_position.distance_to(r["o"]) < _nrd().ring + 3.0:
				return f
	return {}

func _dt_pal_show(r: Dictionary, f: Dictionary, fire: bool) -> void:
	var lk: CreatureLook = f["node"]
	var d: CreatureDef = f["def"]
	var tw: Node3D = r["tw"]
	lk.cheer = 1.0
	var to := tw.global_transform * (DeadTowerMesh.corner(randi() % 4, randf_range(2.0, 6.0)))
	if fire:
		_burst(to, d.glow, 12, 2.5)
		_burst(to + Vector3(0, 0.6, 0), Color(0.85, 0.95, 1.0), 10, 1.5)
		return
	lk.flash = 1.0
	SPARK.shoot(_fr_root, lk.global_position + Vector3(0, lk.top * 0.6, 0), to, d.glow)
	_burst(to, d.glow, 10, 3.5)
	Audio.play("friend_zap", lk.position, -6.0)

# ───── ДЕТАЛИ ─────

# сколько деталей нужно вышке. Хлама в мире нет — ни одной: _junk_parts() отвечает, стоит ли он здесь
func _dt_need(r: Dictionary) -> int:
	var t := _dtd()
	if not t.enabled or not t.need_parts or not _materials().has(DT_PART) or not has_method("_junk_parts") or not bool(call("_junk_parts")):
		return 0
	return t.parts + t.parts_more * int(r["i"])

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) == "night_root" and nr_lull.is_empty() and _nr_state(it["r"]) == 0:
		var need := _dt_need(it["r"])
		var have := _mat_count(DT_PART) if need > 0 else 0
		if have < need and _dtd().parts_text != "":
			var line := _dtd().parts_text
			return line % [have, need] if line.count("%d") == 2 else line
	if String(it["kind"]) == "night_root" and not nr_lull.is_empty() and not bool(nr_lull["out"]) and float((nr_lull["r"] as Dictionary).get("ice", 0.0)) > 0.0:
		return _dtd().ice_text
	return super(it)

# вышка, которую герой уже видел и которой не хватает деталей
func _dt_short(r: Dictionary) -> bool:
	return _nr_state(r) == 0 and (_nr_sv()["seen"] as Array).has(r["key"]) and _mat_count(DT_PART) < _dt_need(r)

# и она рядом, во дворе
func _dt_short_near() -> bool:
	var p := player.global_position
	return surface and night_roots.any(func(r: Dictionary) -> bool: return (r["o"] as Vector3).distance_squared_to(p) < DT_YARD * DT_YARD and _dt_short(r))

func _nr_start(r: Dictionary) -> void:
	if _mat_count(DT_PART) < _dt_need(r):
		return
	_dt_hard(r)
	super(r)

func _dt_parts_trial() -> String:
	if _nr_next().is_empty() or not _dtd().enabled:
		return "Сейчас нет вышки, которой нужны детали."
	var need := _dt_need(_nr_next())
	if need == 0:
		return "Детали сейчас не нужны: снята их галочка или в мире нет хлама."
	return "Детали в сумке: %d." % need if _add_to_inv(_mat_item(DT_PART, need)) else "В сумке нет места."

func _nr_done(r: Dictionary) -> void:
	_mat_take(DT_PART, _dt_need(r))   # детали остаются в вышке
	super(r)
	if not r.has("tw"):
		return
	var tw: Node3D = r["tw"]
	for i in 6:   # искры с траверс
		_burst(tw.global_transform * (DeadTowerMesh.tip(i / 2, -1.0 if i % 2 == 0 else 1.0)), _dtd().glow_color.lightened(0.3), 14, 4.0)
	Audio.play("tower_off", (r["o"] as Vector3) + Vector3(0, 12, 0))
	shake = maxf(shake, 0.2)

func _car_frame(delta: float) -> void:
	super(delta)
	if not is_instance_valid(player) or not surface or not world_on:
		return
	if _dtd().enabled != _dt_built and _nr_built:
		_nr_d = null
		_nr_build()
	for r: Dictionary in night_roots:
		if r.has("tw"):
			_dt_tick(r, delta)

func _dt_tick(r: Dictionary, delta: float) -> void:
	var t := _dtd()
	var o: Vector3 = r["o"]
	var far := Vector2(o.x - player.global_position.x, o.z - player.global_position.z).length()
	var here := _dread_here(o)
	var live := is_same(_nr_woke, r)
	var lull := float(nr_lull.get("k", 0.0)) if live and not nr_lull.is_empty() else 0.0
	# разгорается с перебоями, гаснет рывками
	r["power"] = move_toward(float(r["power"]), here if live else 0.0, delta / (2.5 if live else 1.1))
	var p: float = r["power"]
	var shaky := 1.0 - p + lull * 0.8
	if shaky > 0.02 and p > 0.0:
		p *= 1.0 - minf(1.0, shaky) * float(posmod(hash(int(_t * 13.0)), 100)) * 0.01
	p *= 1.0 - 0.55 * lull
	var ex := 1.0 / maxf(0.05, _surf_env.tonemap_exposure)
	for m: ShaderMaterial in r["mats"]:
		m.set_shader_parameter("power", p * ex * 0.5)
	for n: Node3D in r["night"]:
		n.visible = here > 0.0
		if n is OmniLight3D:
			(n as OmniLight3D).light_energy = float(n.get_meta("k")) * p * (0.8 + 0.2 * sin(_t * 2.1 + n.position.y))
	for q: Array in r["doors"]:
		var dr := q[0] as Node3D
		dr.rotation.y = lerp_angle(dr.rotation.y, float(q[1]) * smoothstep(0.5, 1.0, here) * (1.0 + 0.05 * sin(_t * 0.8)), 1.0 - exp(-delta * 1.2))
	if p > 0.02 and far < 130.0 and t.hum > 0.0:
		Audio.hold("tower_hum", t.hum * minf(p, 1.0), o + Vector3(0, 8, 0))
	if r.has("blink"):
		_dt_blink_tick(r, far)
	if r.has("ice_mi"):
		if not live and float(r["ice"]) > 0.0 and _nr_state(r) == 0:   # не дотаял — к следующей ночи снова намёрз
			r["ice"] = 1.0
		elif _nr_state(r) > 0:
			r["ice"] = 0.0
		_dt_ice_show(r)
	if r.has("head"):
		_dt_eye(r, delta, p, ex, far)
	if r.has("eye2"):
		_dt_eye(r["eye2"], delta, p, ex, far)

# ───── ГЛАЗ ─────

func _dt_eye(r: Dictionary, delta: float, p: float, ex: float, far: float) -> void:
	var t := _dtd()
	var head: Node3D = r["head"]
	var sp: SpotLight3D = r["spot"]
	var gaze: float = r["gaze"]
	sp.light_energy = 48.0 * p * (1.0 + 0.8 * gaze)
	sp.visible = p > 0.02 and far < 150.0
	(r["ray_mi"] as Node3D).visible = p > 0.02
	(r["ray"] as ShaderMaterial).set_shader_parameter("power", (0.32 + 0.3 * gaze) * p * 0.5 * ex)
	if p <= 0.02:
		r["gaze"] = 0.0
		return
	var tw: Node3D = r["tw"]
	var pp := player.global_position + Vector3(0, 1.0, 0)
	var me := tw.global_transform.affine_inverse() * pp
	var seen := _dt_sees(r, pp)
	r["gaze"] = clampf(gaze + (delta / t.catch_time * _dt_mul(int(r["i"])) if seen else -delta / 1.6), 0.0, 1.0)
	r["rest"] = maxf(0.0, float(r["rest"]) - delta)
	var aim: Vector3 = r["aim"]
	var lulled := not nr_lull.is_empty()
	if lulled:   # его усыпляют: дрожит и косится на героя
		r["to"] = me + Vector3(sin(_t * 7.0), 0, cos(_t * 5.3)) * 2.0
	elif float(r["gaze"]) > 0.15:   # заметил — ведёт за героем
		r["to"] = me
		r["wait"] = 0.9
	else:
		r["wait"] = float(r["wait"]) - delta
		if aim.distance_to(r["to"]) < 0.6 and float(r["wait"]) <= 0.0:
			var a := randf_range(-1.9, 1.9)   # спиной к глазу он не видит
			var far_a := randf_range(7.0, t.eye_far * 0.75)
			r["to"] = Vector3(-sin(a), 0, -cos(a)) * far_a
			r["wait"] = randf_range(0.6, 2.2)
	var spd := (5.0 + 9.0 * float(r["gaze"])) * t.eye_speed * _dt_mul(int(r["i"]))
	var to: Vector3 = r["to"]
	var g := tw.global_transform * to
	to.y = _surf_raw(g.x, g.z) - tw.global_position.y
	# по дуге вокруг вышки, а не сквозь неё
	var pa := atan2(-aim.x, -aim.z)
	var pb := atan2(-to.x, -to.z)
	var ra := maxf(3.0, Vector2(aim.x, aim.z).length())
	pa = move_toward(pa, clampf(pb, -2.3, 2.3), spd * delta / ra)
	ra = move_toward(ra, maxf(3.0, Vector2(to.x, to.z).length()), spd * delta)
	aim = Vector3(-sin(pa) * ra, move_toward(aim.y, to.y, 4.0 * delta), -cos(pa) * ra)
	r["aim"] = aim
	if absf(pa - clampf(pb, -2.3, 2.3)) < 0.03 and absf(ra - Vector2(to.x, to.z).length()) < 0.3:
		r["to"] = aim
	head.look_at(tw.global_transform * aim, Vector3.UP)
	head.scale = Vector3.ONE * 1.3
	if float(r["gaze"]) >= 1.0 and float(r["rest"]) <= 0.0 and not lulled:
		_dt_caught(r)

func _dt_sees(r: Dictionary, pp: Vector3) -> bool:
	if player_hp <= 0.0 or timed.has("invis") or CFG.test_on and CFG.god_unseen:
		return false
	var head: Node3D = r["head"]
	var v := pp - head.global_position
	if v.length() > _dtd().eye_far or (-head.global_transform.basis.z).angle_to(v) > deg_to_rad(8.0):
		return false
	var q := PhysicsRayQueryParameters3D.create(head.global_position + v.normalized() * 2.2, pp, SEE_MASK & 1)
	q.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _dt_caught(r: Dictionary) -> void:
	r["rest"] = _dtd().catch_rest
	Audio.play("alarm", (r["o"] as Vector3) + Vector3(0, 11, 0), -6.0, 0.6)
	if enemies.filter(func(e: Dictionary) -> bool: return e.has("nr")).size() < 5:
		_nr_wave(r["o"])

# ───── ПУЛЬТ ─────

func _dt_words(line: String) -> String:   # кнопки корня говорят про вышку
	return line.replace("Корень проснулся", "Вышка ожила").replace("Земля расцвела", "Вышка погасла, земля расцвела").replace("Корни снова ждут", "Вышки снова ждут") if _dtd().enabled else line

func _nr_trial() -> String:
	return _dt_words(super())

func _nr_bloom_now() -> String:
	return _dt_words(super())

func _nr_again() -> String:
	return _dt_words(super())

func _sand_hot() -> void:
	super()
	if not surface or try_biome != null or Game.nature_only() or not OS.has_feature("editor") or _dt_sum == "" or _dt_sum == FileWatch.md5(DT_FILE):
		return
	Game.reread(DT_FILE)
	_dt_d = null
	_nr_d = null
	_nr_build()

func _lab_look(path: String, nm: String, v: Variant) -> void:
	super(path, nm, v)
	if path == DT_FILE:
		_dt_d = null
		_nr_d = null
		if not nm in ["eye_speed", "catch_time", "catch_rest", "close_eye", "hum"] and not nm.ends_with("_text") and not nm.ends_with("title"):
			_nr_dirty = 0.25

func _lab_look_tick(delta: float) -> void:
	super(delta)
	for r: Dictionary in night_roots:
		if r.has("tw"):
			_dt_tick(r, delta)
