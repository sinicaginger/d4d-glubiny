extends "res://scripts/dungeon/12z2_mining.gd"
# КОРЕНЬ КОШМАРА (config/night_root.tres — NightRootDef): в страшную ночь просыпается один корень, герой усыпляет его, стоя в круге,
# и с рассветом земля вокруг расцветает: цветы, редкий друг или жила, страшных ночей там больше нет.
# Вид — scripts/common/night_root_mesh.gd, луч — shaders/night_root.gdshader, цветы в траве и ковёр издали — bloom_* в shaders/blight.gdshaderinc.
# Встают последними на готовый мир. Мир помнит sv["night_roots"]: {at: [[x, y]…], st: {"x,y" → 1 уснул, ждёт утра / 2 расцвёл}, got: ["x,y"…] друг уже ушёл с героем,
# seen: ["x,y"…]}. Без галочки «Страшная ночь» корней нет.

const NR_FILE := "res://config/night_root.tres"
const NR_SEE := 260.0

var night_roots: Array[Dictionary] = []   # {cell, o, key, i, node, mark, look, heart, light, beam, up}
var nr_lull := {}                  # усыпляет сейчас: {r, k 0…1, wave, mark, sh, out}
var _nr_d: NightRootDef = null
var _nr_sum := ""
var _nr_built := false
var _nr_t := 0.0
var _nr_woke := {}                 # кто бодрствует этой ночью
var _nr_forms := {}
var _nr_put := {}
var _nr_dirty := 0.0
var _nr_own_only := false          # искать только в землях, где корней ещё нет

func _nrd() -> NightRootDef:
	if _nr_d == null:
		_nr_d = load(NR_FILE) as NightRootDef if ResourceLoader.exists(NR_FILE) else null
		if _nr_d == null:
			_nr_d = NightRootDef.new()
			_nr_d.enabled = false
	return _nr_d

func _nr_on() -> bool:
	return _nrd().enabled and _dread_on() and world_on and not Game.nature_only() and try_biome == null

func _nr_sv() -> Dictionary:
	if not sv.get("night_roots") is Dictionary:
		sv["night_roots"] = {}
	var s: Dictionary = sv["night_roots"]
	for k: String in ["at", "got", "seen"]:
		if not s.has(k):
			s[k] = []
	if not s.has("st"):
		s["st"] = {}
	return s

# 0 — ждёт, 1 — уснул этой ночью, 2 — земля расцвела
func _nr_state(r: Dictionary) -> int:
	return int((_nr_sv()["st"] as Dictionary).get(r["key"], 0))

# ───── ГДЕ СТОЯТ ─────

func _surf_car_spawn() -> void:
	super()
	_nr_build()

# ближние к старту, каждый в своей земле. Уже выбранные места не меняются
func _nr_find(at: Array) -> void:
	var d := _nrd()
	var start := wild_cell if wild_cell.x >= 0 else village_cell
	var taken: Array = _busy_cells().map(func(c: Vector2i) -> Array: return [c, 18.0])
	for m: Dictionary in surf_marks:
		taken.append([m["cell"], 7.0 if m.has("find") or String(m["kind"]) in ["vein", "grot"] else float(m.get("radius", 5)) + 8.0])
	var pool: Array = []
	for y in range(12, MAP_H - 12, 4):
		Loading.tick()
		for x in range(12, MAP_W - 12, 4):
			var c := Vector2i(x, y)
			var far := Vector2(c - start).length()
			if far * CELL >= d.from_home and _find_free(c) and taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= float(t[1])):
				# на высоком месте свет видно дальше
				# и сперва зелёные земли: в песках и снегу цветам расти негде; и где враги слабее
				pool.append([far + absf(_surf_biome_at(c).climate) * 150.0 + _land_level(c) * 25.0 - clampf(_fh(c), -5.0, 15.0) * 0.8 + float(posmod(hash([c, int(surf_loc.get("seed", 1))]), 100)) * 0.12, c])
	pool.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var used: Array[Vector2i] = []
	var lands := {}
	if not realms.is_empty():
		lands[_rm_id(start)] = true
	for a: Array in at:
		used.append(Vector2i(int(a[0]), int(a[1])))
		if not realms.is_empty():
			lands[_rm_id(used[-1])] = true
	for own_land: bool in [true, false]:   # сначала — где корней ещё нет
		if not own_land and _nr_own_only:
			return
		for p: Array in pool:
			if at.size() >= d.count:
				return
			var c: Vector2i = p[1]
			if not _surf_far(c, used, d.gap / CELL) or own_land and not realms.is_empty() and lands.has(_rm_id(c)):
				continue
			if not _mng_ok(c, 3, 1.6):
				continue
			used.append(c)
			at.append([c.x, c.y])
			if not realms.is_empty():
				lands[_rm_id(c)] = true

# ───── ПОСТРОЙКА ─────

func _nr_clear() -> void:
	_nr_stop()
	for r: Dictionary in night_roots:
		if is_instance_valid(r["node"]):
			(r["node"] as Node).queue_free()
		for q: Vector2i in r["props"]:
			surf_props.erase(q)
			nomob_cells.erase(q)
	night_roots.clear()
	_nr_woke = {}
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return not String(m["kind"]) in ["night_root", "bloom_land"])

func _nr_build() -> void:
	var woke := String(_nr_woke.get("key", ""))
	_nr_clear()
	_nr_forms.clear()
	_nr_sum = FileWatch.md5(NR_FILE)
	_nr_built = _nr_on()
	if _nr_built:
		var at: Array = _nr_sv()["at"]
		if at.size() < _nrd().count:
			_nr_find(at)
		for i in mini(at.size(), _nrd().count):
			_nr_make(Vector2i(int(at[i][0]), int(at[i][1])), i)
	for r: Dictionary in night_roots:   # крутят настройки ночью — он уже стоит, а не просыпается заново
		if r["key"] == woke and _nr_state(r) == 0:
			_nr_woke = r
			_nr_show(r)
			r["up"] = 1.0
	_nr_bloom_put()
	_lit_grass()

func _nr_make(c: Vector2i, i: int) -> void:
	if surf_props.has(c):   # место занял дом
		return
	var o := _cc(c)
	o.y = _surf_raw(o.x, o.z)
	for a in 8:   # на склоне — по нижнему краю
		var w := o + Vector3.FORWARD.rotated(Vector3.UP, TAU * a / 8.0) * 1.4
		o.y = minf(o.y, _surf_raw(w.x, w.z))
	var nd := Node3D.new()
	nd.name = "NightRoot%d" % i
	nd.position = o
	nd.rotation.y = float(posmod(hash(c), 628)) * 0.01
	world_root.add_child(nd)
	var key := _poi_key(c)
	var props: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			var q := c + Vector2i(x, y)
			if not surf_props.has(q):
				surf_props[q] = "night_root"
				nomob_cells[q] = true
				props.append(q)
	var mark := {"cell": c, "kind": "night_root", "radius": 4, "always": true, "hide": true}
	if _nrd().on_map:
		surf_marks.append(mark)
	var r := {"cell": c, "o": o, "key": key, "i": i, "node": nd, "mark": mark, "props": props, "look": "", "heart": null, "light": null, "beam": null, "up": 0.0}
	night_roots.append(r)
	_nr_show(r)

func _nr_form(nm: String, make: Callable) -> Variant:
	if not _nr_forms.has(nm):
		_nr_forms[nm] = make.call()
	return _nr_forms[nm]

func _nr_add(nd: Node3D, m: Mesh, hard: bool) -> MeshInstance3D:
	var mi := _mng_mesh(nd, m, hard)
	mi.visibility_range_end = NR_SEE
	return mi

func _nr_glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.emission_enabled = true
	m.emission = _nrd().glow_color
	m.emission_energy_multiplier = 2.0
	return m

# сухой днём, живой в страшную ночь, цветущий потом
func _nr_show(r: Dictionary) -> void:
	var d := _nrd()
	var st := _nr_state(r)
	var look := "bloom" if st == 2 else ("awake" if is_same(_nr_woke, r) else "dry")
	(r["mark"] as Dictionary)["hide"] = st == 0 and look != "awake" and not (_nr_sv()["seen"] as Array).has(r["key"])
	(r["mark"] as Dictionary)["kind"] = "bloom_land" if st == 2 else "night_root"
	(r["mark"] as Dictionary)["done"] = st == 0 and look == "dry"
	if look == String(r["look"]):
		return
	r["look"] = look
	r["heart"] = null
	r["light"] = null
	r["beam"] = null
	var nd: Node3D = r["node"]
	nd.scale = Vector3.ONE
	for ch in nd.get_children():
		nd.remove_child(ch)
		ch.queue_free()
	match look:
		"dry":
			_nr_add(nd, _nr_form("dry", func() -> Mesh: return AnimeBuild.grid(NightRootMesh.dry(), NightRootMesh.cols(d.root_color.lightened(0.12)), _own_mat(), 0.14)), true)
		"awake":
			var f: Array = _nr_form("awake", func() -> Array:
				var two := NightRootMesh.awake()
				return [AnimeBuild.grid(two[0], NightRootMesh.cols(d.root_color), _own_mat(), 0.14),
					AnimeBuild.grid(two[1], [Color.BLACK, d.glow_color, d.glow_color, Color.WHITE], _nr_glow_mat(), 0.05, true, false, true)])
			_nr_add(nd, f[0], true)
			r["heart"] = _nr_add(nd, f[1], false)
			r["light"] = _nr_lamp(nd, d.glow_color, 3.0, 18.0)
			for i in 3:   # свет сердца изнутри на кору не попадает: её освещают снаружи
				var l := _nr_lamp(nd, d.glow_color, 0.0, 8.0)
				l.position = Vector3(0, 3.4, 0) + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 3.0) * 3.6
				l.add_to_group("nr_bark")
			if d.beam > 0.0:
				var cy := CylinderMesh.new()
				cy.top_radius = 3.4
				cy.bottom_radius = 1.0
				cy.height = d.beam_height
				cy.radial_segments = 20
				cy.rings = 1
				cy.cap_top = false
				cy.cap_bottom = false
				var bm := ShaderMaterial.new()
				bm.shader = load("res://shaders/night_root.gdshader")
				bm.set_shader_parameter("tint", d.glow_color)
				var b := MeshInstance3D.new()
				b.mesh = cy
				b.material_override = bm
				b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				b.position.y = 4.6 + d.beam_height * 0.5
				nd.add_child(b)
				r["beam"] = b
			r["up"] = 0.0
		"bloom":
			if _nr_tree():
				_nr_add(nd, _nr_form("bloom", func() -> Mesh: return AnimeBuild.grid(NightRootMesh.bloom(), NightRootMesh.cols(d.wood_color, d.petal_1, d.petal_2), _own_mat(), 0.1)), true)
			r["light"] = _nr_lamp(nd, d.petal_1.lerp(Color(1.0, 0.85, 0.6), 0.5), 0.0, 16.0)
			_nr_garden(r)
			if d.petals_fall:
				_nr_petals(nd)

# на месте корня вырастает дерево
func _nr_tree() -> bool:
	return true

func _nr_lamp(nd: Node3D, col: Color, power: float, far: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = NightRootMesh.HEART
	l.light_color = col
	l.light_energy = power
	l.omni_range = far
	l.distance_fade_enabled = true
	l.distance_fade_begin = 80.0
	l.distance_fade_length = 25.0
	nd.add_child(l)
	return l

# кустики цветов из кубиков вокруг дерева: гуще к середине
func _nr_garden(r: Dictionary) -> void:
	var d := _nrd()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(r["cell"])
	var nd: Node3D = r["node"]
	for k in 3:
		var m: Mesh = _nr_form("flower%d" % k, func() -> Mesh:
			var md := MaterialDef.new()
			md.plant = 1
			md.plant_size = 0.75
			var fr := RandomNumberGenerator.new()
			fr.seed = 5 + k
			var p: Color = [d.petal_1, d.petal_2, d.petal_1.lerp(d.glow_color, 0.6)][k]
			if AnimeBuild.on():
				md.plant_color = p
				md.plant_color2 = Color(0.33, 0.56, 0.26)
				md.real_flower = 3
				return AnimePlant.make(md, fr)
			return PlantGen.build(md, fr, 0.09).mesh([Color.BLACK, Color(0.33, 0.52, 0.24), p, Color(1.0, 0.85, 0.4)], _own_mat(), 0.1))
		if m == null:
			continue
		var at: Array[Transform3D] = []
		for i in roundi(130.0 * d.flowers):
			var a := rng.randf() * TAU
			var far := lerpf(3.0 if _nr_tree() else 0.5, minf(d.bloom * 0.5, 26.0), pow(rng.randf(), 1.4))
			var w: Vector3 = (r["o"] as Vector3) + Vector3(cos(a), 0, sin(a)) * far
			var c := _cell_of(w)
			if not (_find_free(c) or (not _nr_tree() and maxi(absi(c.x - (r["cell"] as Vector2i).x), absi(c.y - (r["cell"] as Vector2i).y)) < 2)) or _edge_near(w, 0.3):
				continue
			w.y = _surf_raw(w.x, w.z)
			at.append(nd.transform.affine_inverse() * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.25)), w))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = at.size()
		for i in at.size():
			mm.set_instance_transform(i, at[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 110.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nd.add_child(mi)

func _nr_petals(nd: Node3D) -> void:
	var d := _nrd()
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.position.y = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4.0
	p.direction = Vector3(1, -0.4, 0.6)
	p.spread = 40.0
	p.gravity = Vector3(0.05, -0.12, 0.03)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.particle_flag_rotate_y = true
	var g := Gradient.new()
	g.set_color(0, d.petal_1)
	g.set_color(1, d.petal_2)
	p.color_initial_ramp = g
	var b := BoxMesh.new()
	b.size = Vector3(0.1, 0.025, 0.1)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	b.material = m
	p.mesh = b
	p.visibility_range_end = 70.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nd.add_child(p)

func _lit_grass() -> void:   # под корнем трава не растёт
	if _lit_grass0 == null or night_roots.is_empty():
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	for r: Dictionary in night_roots:
		_lit_press(_lit_grass0, Vector2((r["o"] as Vector3).x, (r["o"] as Vector3).z), 1.7)
	super()
	_lit_grass0 = was

# ───── РАСЦВЕТШАЯ ЗЕМЛЯ ─────

# две ближние к герою — видеокарте
func _nr_bloom_put() -> void:
	var d := _nrd()
	var pp := player.global_position if is_instance_valid(player) else Vector3.ZERO
	var all := night_roots.filter(func(r: Dictionary) -> bool: return _nr_state(r) == 2)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["o"] as Vector3).distance_squared_to(pp) < (b["o"] as Vector3).distance_squared_to(pp))
	for i in 2:
		var v := Vector4.ZERO
		if i < all.size():
			v = Vector4((all[i]["o"] as Vector3).x, (all[i]["o"] as Vector3).z, d.bloom, d.flowers)
		_nr_global(["bloom_a", "bloom_b"][i], v)
	_nr_global("bloom_1", _dread_col(d.petal_1, 1.0))
	_nr_global("bloom_2", _dread_col(d.petal_2, 1.0))

func _nr_global(nm: String, v: Vector4) -> void:
	if _nr_put.get(nm) != v:
		_nr_put[nm] = v
		RenderingServer.global_shader_parameter_set(nm, v)

func _exit_tree() -> void:
	super()
	for nm: String in ["bloom_a", "bloom_b"]:
		RenderingServer.global_shader_parameter_set(nm, Vector4.ZERO)

# в какой усыплённой земле точка: там страшного больше нет
func _nr_calm_at(p: Vector3, k := 1.0) -> bool:
	return not _nr_calm(p, k).is_empty()

func _nr_calm(p: Vector3, k := 1.0) -> Dictionary:
	if _nrd().calm:
		for r: Dictionary in night_roots:
			if _nr_state(r) > 0 and Vector2(p.x - (r["o"] as Vector3).x, p.z - (r["o"] as Vector3).z).length() < _nrd().bloom * k:
				return r
	return {}

func _dread_calm_find() -> void:
	super()
	if not _nrd().calm:
		return
	for r: Dictionary in night_roots:
		if _nr_state(r) == 0:
			continue
		var key := "r" + String(r["key"])
		if _dread_calm.has(key):
			_dread_calm[key][3] = _nrd().bloom
		else:
			_dread_calm[key] = [(r["o"] as Vector3).x, (r["o"] as Vector3).z, _nrd().bloom if _nr_state(r) == 2 else 0.0, _nrd().bloom]

func _nt_can(e: Dictionary) -> bool:
	return super(e) and not _nr_calm_at((e["node"] as Node3D).global_position)

func _nt_take(c: Dictionary, k: float) -> bool:
	return not _nr_calm_at((c["node"] as Node3D).global_position) and super(c, k)

func _nt_step(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	mv = super(e, pos, mv)
	var len := Vector2(mv.x, mv.z).length()
	var r := _nr_calm(pos, 1.1) if len > 0.00001 else {}
	return _keep_out(e, pos, mv, len, r["o"], _nrd().bloom) if not r.is_empty() else mv

func _nt_spot(dist: Vector2) -> Vector3:   # твари сверх мобов в расцветшей земле не появляются
	var p := super(dist)
	return Vector3.INF if p != Vector3.INF and _nr_calm_at(p) else p

func _beast_pick(c: Vector2i, any: bool) -> NightMobDef:
	return null if _nr_calm_at(_cc(c)) else super(c, any)

func _nr_gift(r: Dictionary) -> Vector2i:   # друг, жила
	var g := _nrd().gift
	if g == 3:
		g = int(r["i"]) % 2
	var pal := g != 1 and _crd().enabled
	var ore := g != 0 or not pal
	return Vector2i(int(pal), int(ore and _mng().enabled and not _mng_kinds().is_empty()))

# редкий друг живёт у дерева, пока с ним не подружились
func _nr_friend(r: Dictionary) -> void:
	var o: Vector3 = r["o"]
	if _nr_gift(r).x == 0 or (_nr_sv()["got"] as Array).has(r["key"]) or o.distance_to(player.global_position) > CR_AWAKE:
		return
	if cr_wild.any(func(c: Dictionary) -> bool: return String(c.get("nr", "")) == String(r["key"])) or enemies.any(func(e: Dictionary) -> bool: return e.has("nt_c") and String(e["nt_c"].get("nr", "")) == String(r["key"])) or _nt_shy.any(func(c: Dictionary) -> bool: return String(c.get("nr", "")) == String(r["key"])):
		return
	var w := _cr_when()
	var c: Vector2i = r["cell"]
	var kinds := _cr_all().filter(func(k: CreatureDef) -> bool: return k.often > 0.0 and _cr_time_ok(k, w) and (k.biomes.is_empty() or k.biomes.has(_surf_biome_at(c))))
	if kinds.is_empty():
		return
	var fresh := kinds.filter(func(k: CreatureDef) -> bool: return not bool((cr_book.get(k.id, {}) as Dictionary).get("rare", false)))
	if not fresh.is_empty():
		kinds = fresh
	var k: CreatureDef = kinds[posmod(hash([c, "friend"]), kinds.size())]
	if not CreatureLook.warm(k, true):
		return   # облик ещё собирается
	for t in 20:
		var a := randf() * TAU
		var p := o + Vector3(cos(a), 0, sin(a)) * randf_range(5.0, 11.0)
		if _find_free(_cell_of(p)) and p.distance_to(player.global_position) > 4.0:
			var one := _cr_spawn_near(k.id, p, true)
			if not one.is_empty():
				one["nr"] = r["key"]
			return

func _cr_befriend(c: Dictionary) -> void:
	if c.has("nr"):
		(_nr_sv()["got"] as Array).append(c["nr"])
	super(c)

# жила рядом: обычная, из config/veins, встаёт вместе с остальными
func _mng_build() -> void:
	super()
	for r: Dictionary in night_roots:
		_nr_vein(r)

func _nr_vein(r: Dictionary) -> void:
	if _nr_state(r) != 2 or _nr_gift(r).y == 0:
		return
	var used: Array[Vector2i] = []
	for v: Dictionary in veins:
		if v.get("nr", "") == r["key"]:
			return
		used.append(v["cell"])
	var s := _nr_sv()
	if not s.has("vein"):
		s["vein"] = {}
	var was: Array = (s["vein"] as Dictionary).get(r["key"], [])
	var c := Vector2i(int(was[0]), int(was[1])) if was.size() == 2 else _mng_beside(r["cell"], 4.0, 9.0, used)
	if c.x < 0:
		return
	var kinds := _mng_kinds().filter(func(v: VeinDef) -> bool: return v.where == 0 and _mng_fits(v, c))
	if kinds.is_empty():
		kinds = _mng_kinds()
	kinds.sort_custom(func(a: VeinDef, b: VeinDef) -> bool: return a.need > b.need)   # лучшая из тех, что бывают в этих местах
	s["vein"][r["key"]] = [c.x, c.y]
	var n := veins.size()
	_vein_put(kinds[0], c)
	if veins.size() > n:
		veins[-1]["nr"] = r["key"]
		(veins[-1]["mark"] as Dictionary)["hide"] = false

# ───── ПРОСНУЛСЯ, УСНУЛ, РАСЦВЁЛ ─────

# кто проснётся в эту ночь: ближний к началу из тех, что ещё не уснули
func _nr_next() -> Dictionary:
	for r: Dictionary in night_roots:
		if _nr_state(r) == 0:
			return r
	return {}

# для строки «что стоит сделать»: пусто — сегодня корня нет
func _root_hint() -> String:
	return _nrd().hint if _nr_on() and surface and _dread_tonight() and not _nr_next().is_empty() and not night_roots.any(func(r: Dictionary) -> bool: return _nr_state(r) == 1) else ""

# где он: пульту, подсказкам, компасу. Vector3.INF — сегодня корня нет
func _root_at() -> Vector3:
	return _nr_next()["o"] if _root_hint() != "" else Vector3.INF

func _nr_tick_slow() -> void:
	var k := _night_dread()
	var said := false
	for r: Dictionary in night_roots:   # наступило утро, как бы герой его ни встретил: дошёл, проспал или вошёл в мир
		if _nr_state(r) == 1 and k <= 0.0:
			_nr_sv()["st"][r["key"]] = 2
			_nr_show(r)
			_nr_vein(r)
			_nr_bloom_put()
			_nr_say_bloom(r)
			_news_mark("map")
			said = true
	if said:
		_hero_save()
	var next := {}
	if _dread_tonight() and k >= 0.6 and not night_roots.any(func(r: Dictionary) -> bool: return _nr_state(r) == 1):   # по одному за ночь
		next = _nr_next()
	if not is_same(next, _nr_woke) and (not next.is_empty() or not _nr_woke.is_empty()):
		var was := _nr_woke
		_nr_woke = next
		if not was.is_empty():
			_nr_show(was)
		if not next.is_empty():
			_nr_show(next)
			_nr_word(_nrd().wake_title, _nrd().wake_text, _nrd().glow_color.lightened(0.3))
			Audio.play("enemy_alert", null, -4.0, 0.4)
	var pp := player.global_position
	for r: Dictionary in night_roots:
		var near := (r["o"] as Vector3).distance_to(pp)
		if near < 45.0 and not (_nr_sv()["seen"] as Array).has(r["key"]):
			(_nr_sv()["seen"] as Array).append(r["key"])
			(r["mark"] as Dictionary)["hide"] = false
		if _nr_state(r) == 2:
			_nr_friend(r)
			if r["light"] != null:
				(r["light"] as OmniLight3D).light_energy = 1.6 * k
	if _nr_put.get("bloom_b", Vector4.ZERO) != Vector4.ZERO:   # расцветших больше одной: ближние меняются
		_nr_bloom_put()

# крупная строка и мысль героя; пустое не пишем
func _nr_word(title: String, thought: String, col: Color) -> void:
	if title != "":
		_title(title, 4.0)
	if thought != "" and not call("_tip_say", thought):
		_say(thought, 6.0, col)

func _nr_say_bloom(r: Dictionary) -> void:
	var d := _nrd()
	var g := _nr_gift(r)
	_nr_word(d.all_title if night_roots.size() > 1 and _nr_next().is_empty() else d.bloom_title, d.bloom_friend if g.x > 0 else (d.bloom_vein if g.y > 0 else ""), d.petal_1.lightened(0.3))
	Audio.play("quest_turn_in")

func _nr_start(r: Dictionary) -> void:
	var o: Vector3 = r["o"]
	var sh := {"k": 0, "c": o, "d": Vector3.FORWARD, "r": _nrd().ring, "w": 1.0, "a": PI}
	var m := GroundMark.build(sh, func(p: Vector3) -> float: return _surf_raw(p.x, p.z), _nrd().glow_color)
	world_root.add_child(m)
	GroundMark.fill(m, 0.0, 0.8)
	nr_lull = {"r": r, "k": 0.0, "wave": 0, "mark": m, "out": false}
	Audio.play("quest_take", o)

func _nr_stop() -> void:
	if nr_lull.is_empty():
		return
	if is_instance_valid(nr_lull["mark"]):
		(nr_lull["mark"] as Node).queue_free()
	nr_lull = {}

# сколько друзей помогает: рядом и не устали
func _nr_helpers(o: Vector3) -> int:
	return _fr.filter(func(f: Dictionary) -> bool:
		return is_instance_valid(f["node"]) and not _fr_out(f) and (f["node"] as Node3D).global_position.distance_to(o) < _nrd().ring + 3.0).size()

func _nr_lull_tick(delta: float) -> void:
	if nr_lull.is_empty():
		return
	var d := _nrd()
	var r: Dictionary = nr_lull["r"]
	var o: Vector3 = r["o"]
	var pp := player.global_position
	var far := Vector2(pp.x - o.x, pp.z - o.z).length()
	if not is_same(_nr_woke, r) or far > 60.0 or not surface:
		_nr_stop()
		return
	var out := far > d.ring or driving or player_hp <= 0.0
	nr_lull["out"] = out
	var k := float(nr_lull["k"])
	if out:
		k -= delta * d.slip / d.lull_time
		if k <= 0.0 and d.slip > 0.0:
			_nr_stop()
			return
	else:
		k += delta * (1.0 + d.friend_help * _nr_helpers(o)) / d.lull_time
	nr_lull["k"] = k
	if is_instance_valid(nr_lull["mark"]):
		GroundMark.fill(nr_lull["mark"], clampf(k, 0.0, 1.0), 0.8)
	if not out and int(nr_lull["wave"]) < d.waves and k >= float(nr_lull["wave"]) / float(d.waves) * 0.9 + 0.03:
		nr_lull["wave"] = int(nr_lull["wave"]) + 1
		_nr_wave(o)
	if k >= 1.0:
		_nr_done(r)

# твари идут защищать корень. Это обычные враги, ночь тут же превращает их (12z_night_turn.gd)
func _nr_wave(o: Vector3) -> void:
	var eyes := not _ntd().beasts and _ntd().tears   # страшные тела выключены: слетаются глаза
	var kinds: Array = ["slime", "stump", "ember"].filter(func(k: String) -> bool: return Game.enemy_defs.has(k))
	if kinds.is_empty() and not eyes:
		return
	Audio.play("enemy_alert", o, 0.0, 0.55)
	shake = maxf(shake, 0.12)
	var a0 := randf() * TAU
	for i in _nrd().wave_size:
		for t in 12:
			var a := a0 + TAU * float(i) / float(_nrd().wave_size) + randf_range(-0.4, 0.4)
			var p := o + Vector3(cos(a), 0, sin(a)) * randf_range(12.0, 16.0)
			if not _find_free(_cell_of(p)):
				continue
			p.y = _surf_h(p)
			if eyes:
				var eye := _tear_make(p, 6.0)
				if eye.is_empty():
					continue
				eye["nr"] = true
				eye["tear"]["fast"] = true
				_tear_wide(eye)
				break
			var e := _spawn_enemy(p, kinds.pick_random(), mini(mini(_land_level(_cell_of(o)), _wild_cap(o)), _might() + _nrd().wave_over))
			e["nr"] = true
			e["nt_at"] = 0.0
			e["leash"] = 60.0
			_burst(p + Vector3(0, 0.6, 0), _ntd().puff.lightened(0.15), 14, 3.0)
			break

func _nr_done(r: Dictionary) -> void:
	_nr_stop()
	var d := _nrd()
	var o: Vector3 = r["o"]
	_nr_sv()["st"][r["key"]] = 1
	_nr_woke = {}
	# корень оседает в землю, твари рассыпаются, остальные приходят в себя
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if not is_instance_valid(e["node"]):
			continue
		var at := (e["node"] as Node3D).global_position
		if e.has("nr"):
			_burst(at + Vector3(0, 0.8, 0), d.glow_color, 18, 3.0)
			if is_same(lock_e, e):
				_lock_clear()
			if is_same(focus_enemy, e):
				focus_enemy = {}
			(e["node"] as Node).queue_free()
			enemies.remove_at(i)
		elif e.has("nt") and d.calm and at.distance_to(o) < d.bloom:
			_nt_back(i)
	var nd: Node3D = r["node"]
	for i in 5:
		_burst(o + Vector3(0, 1.2 + i * 1.3, 0), d.glow_color.lerp(d.petal_1, 0.2 * i), 16, 3.5)
	var tw := nd.create_tween()
	tw.tween_property(nd, "scale:y", 0.2, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_puff(o + Vector3(0, 0.6, 0), 2.4, d.root_color.lightened(0.4))
		_nr_show(r))
	for f: Dictionary in _fr:
		if is_instance_valid(f["node"]):
			(f["node"] as CreatureLook).cheer = 2.5
	_nr_word(d.done_title, d.done_text, d.petal_1.lightened(0.3))
	Audio.play("quest_done", o)
	_dread_calm_t = 0.0
	if has_method("_grow_find"):   # находка для роста героя, когда она в игре есть
		call("_grow_find", "root|%d,%d" % [(r["cell"] as Vector2i).x, (r["cell"] as Vector2i).y], o, 1.0)
	_hero_save()

# ───── КЛАВИША E ─────

func _nr_near() -> Dictionary:
	if not surface or driving or riding:
		return {}
	var pp := player.global_position
	for r: Dictionary in night_roots:
		var v := (r["o"] as Vector3) - pp
		if _nr_state(r) == 0 and Vector2(v.x, v.z).length() < 6.0 and absf(v.y) < 5.0:
			return r
	return {}

func _find_interact() -> Dictionary:
	if not nr_lull.is_empty() and surface:
		return {"kind": "night_root", "r": nr_lull["r"], "pos": (nr_lull["r"] as Dictionary)["o"]}
	var best := super()
	var kind := String(best.get("kind", ""))
	if night_roots.is_empty() or not kind in ["", "rope_plan", "plant", "litter", "friend"]:
		return best
	var r := _nr_near()
	if kind == "friend" and not is_same(r, _nr_woke):   # днём друга гладят, ночью он не заслоняет дело
		return best
	return {"kind": "night_root", "r": r, "pos": r["o"]} if not r.is_empty() else best

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "night_root":
		return super(it)
	var d := _nrd()
	if not nr_lull.is_empty():
		var line := d.out_text if bool(nr_lull["out"]) else d.hold_text
		return line % int(clampf(float(nr_lull["k"]), 0.0, 1.0) * 100.0) if line.contains("%d") else line
	return "[E] " + d.start_text if is_same(_nr_woke, it["r"]) else d.day_text

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "night_root":
		super()
		return
	if nr_lull.is_empty() and is_same(_nr_woke, cur_interact["r"]):
		_nr_start(cur_interact["r"])

# ───── КАЖДЫЙ КАДР ─────

func _car_frame(delta: float) -> void:
	super(delta)
	if not is_instance_valid(player) or not surface or not world_on:
		_nr_stop()
		return
	_nr_t += delta
	if _nr_t >= 0.5:
		_nr_t = 0.0
		if _nr_on() != _nr_built:   # включили или выключили в пульте
			_nr_build()
		_nr_tick_slow()
	_nr_lull_tick(delta)
	_nr_pulse(delta)

func _nr_pulse(delta: float) -> void:
	if _nr_woke.is_empty() or not is_instance_valid(_nr_woke["node"]):
		return
	# вырастает из земли, сердце бьётся; засыпая, гаснет
	var r := _nr_woke
	r["up"] = minf(1.0, float(r["up"]) + delta / 3.0)
	var up := ease(float(r["up"]), 0.35)
	(r["node"] as Node3D).scale = Vector3(lerpf(0.6, 1.0, up), lerpf(0.12, 1.0, up), lerpf(0.6, 1.0, up))
	var sleepy := 1.0 - 0.75 * float(nr_lull.get("k", 0.0))
	var beat := (0.75 + 0.25 * sin(_t * lerpf(0.9, 2.6, sleepy))) * sleepy
	if r["heart"] != null:
		var m := (r["heart"] as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
		m.emission_energy_multiplier = 1.0 + 2.4 * beat
	if r["light"] != null:
		(r["light"] as OmniLight3D).light_energy = 6.0 * beat * up
		for l: Node in (r["node"] as Node3D).get_children():
			if l.is_in_group("nr_bark"):
				(l as OmniLight3D).light_energy = 5.0 * beat * up
	if r["beam"] != null:
		((r["beam"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("power", _nrd().beam * 0.85 * (0.8 + 0.2 * beat) * sleepy * up * 0.5 / maxf(0.05, _surf_env.tonemap_exposure))

func _sand_hot() -> void:   # правки в файле — сразу
	super()
	if not surface or try_biome != null or Game.nature_only() or not OS.has_feature("editor") or _nr_sum == FileWatch.md5(NR_FILE):
		return
	Game.reread(NR_FILE)
	_nr_d = null
	_nr_build()

# ползунки в пульте: видно сразу
func _lab_look(path: String, nm: String, v: Variant) -> void:
	super(path, nm, v)
	if path == NR_FILE:
		_nr_d = null
		if not nm in ["lull_time", "ring", "friend_help", "slip", "waves", "wave_size", "calm", "hint"] and not nm.ends_with("_text") and not nm.ends_with("title"):
			_nr_dirty = 0.25

func _lab_look_tick(delta: float) -> void:
	super(delta)
	if _nr_dirty > 0.0:
		_nr_dirty -= delta
		if _nr_dirty <= 0.0 and surface:
			_nr_build()
	_nr_pulse(delta)

# ───── КАРТА ─────

func _rm_map(origin: Vector2, cell_px: float, clip: Rect2) -> void:
	if surface and _nrd().on_map:
		for r: Dictionary in night_roots:
			var c := origin + (Vector2(r["cell"]) + Vector2.ONE * 0.5) * cell_px
			if _nr_state(r) < 2 or not clip.has_point(c):
				continue
			var px := _nrd().bloom / CELL * cell_px
			overlay.draw_circle(c, px, Color(_nrd().petal_1, 0.22), true, -1.0, true)
			overlay.draw_arc(c, px, 0.0, TAU, 40, Color(_nrd().petal_1, 0.75), 1.5, true)
			for i in 14:   # россыпь цветов
				var a := float(posmod(hash([r["cell"], i]), 628)) * 0.01
				var q := c + Vector2.from_angle(a) * px * (0.35 + 0.55 * float(posmod(hash([i, r["cell"]]), 100)) * 0.01)
				overlay.draw_circle(q, maxf(1.2, cell_px * 0.5), Color(_nrd().petal_2 if i % 3 == 0 else _nrd().petal_1, 0.9), true, -1.0, true)
	super(origin, cell_px, clip)

# ───── КНОПКИ В P ─────

func _nr_where(r: Dictionary) -> String:
	var v := (r["o"] as Vector3) - player.global_position
	var side: String = ["к востоку", "к юго-востоку", "к югу", "к юго-западу", "к западу", "к северо-западу", "к северу", "к северо-востоку"][posmod(roundi(atan2(v.z, v.x) / (PI / 4.0)), 8)]
	return "%d м %s" % [roundi(Vector2(v.x, v.z).length()), side]

func _nr_why() -> String:
	if not surface:
		return "Корень растёт только под открытым небом."
	if not _dread_on():
		return "Выключена «Страшная ночь», без неё корней нет."
	if not _nrd().enabled:
		return "Корни выключены галочкой."
	return "В этом мире для корня не нашлось места." if night_roots.is_empty() else ""

func _nr_trial() -> String:
	var why := _nr_why()
	if why != "":
		return why
	if _nr_next().is_empty() or night_roots.any(func(r: Dictionary) -> bool: return _nr_state(r) == 1):
		_nr_again()
	_dread_force(22.0)
	return "Страшная ночь. Корень проснулся: %s, иди на свет." % _nr_where(_nr_next())

func _nr_bloom_now() -> String:
	var why := _nr_why()
	if why != "":
		return why
	var r := _nr_next()
	if r.is_empty():
		return "Все земли уже расцвели."
	_nr_stop()
	_nr_woke = {}
	_nr_sv()["st"][r["key"]] = 1
	_clock_set(9.0)
	_dread_prev = day_time
	_nr_tick_slow()
	return "Утро. Земля расцвела: %s." % _nr_where(r)

func _nr_again() -> String:
	var why := _nr_why()
	if why != "":
		return why
	_nr_stop()
	for k: String in ["st"]:
		(_nr_sv()[k] as Dictionary).clear()
	(_nr_sv()["got"] as Array).clear()
	for i in range(cr_wild.size() - 1, -1, -1):
		if cr_wild[i].has("nr"):
			_cr_gone(cr_wild[i], false)
	_nr_build()
	_mng_build()
	return "Корни снова ждут страшной ночи."
