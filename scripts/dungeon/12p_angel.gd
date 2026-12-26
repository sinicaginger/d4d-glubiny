extends "res://scripts/dungeon/12p_wake.gd"
# СТАТУЯ АНГЕЛА: стоит там, где просыпается новый герой (wild_cell), это тот самый ангел из сна. Настройки — config/angel.tres.
# После гибели герой очнётся у неё, пока не поспал в палатке или в приюте: дальше решают они (12b3_night.gd, 12i_shelters.gd).

const ANGEL_AT: Array[float] = [-0.62, 0.62, -0.95, 0.95, -1.3, 1.3, PI]   # где стоит относительно взгляда героя, рад
const ANGEL_FAR := 4.6      # от героя, м

var _angel_at := Vector3.INF
const GRAVE_AT: Array[Vector2] = [Vector2(-2.7, 1.0), Vector2(2.8, 1.4), Vector2(-1.5, 3.3), Vector2(4.6, 3.2), Vector2(-4.5, 2.9), Vector2(1.6, 4.2), Vector2(-3.2, 5.4),
	Vector2(3.6, 6.0), Vector2(-6.2, 4.9), Vector2(0.1, 6.6), Vector2(6.4, 5.0), Vector2(-5.0, 7.5), Vector2(-1.9, 8.6), Vector2(2.4, 8.4)]   # от статуи: вбок и за спину, м

var _graves: Array[Vector3] = []
var _angel_wake := false    # сейчас возрождаемся

func _surf_wild_cell() -> Vector2i:
	var c := super()
	_angel_at = Vector3.INF
	_graves.clear()
	var d := Angel.def()
	if c.x < 0 or d == null or not d.statue or Game.nature_only() or not ResourceLoader.exists(Angel.MODEL):
		return c
	var a := _cc(c)
	for ang in ANGEL_AT:
		var v := wild_dir.rotated(ang) * ANGEL_FAR
		var q := _cell_of(a + Vector3(v.x, 0, v.y))
		if not _angel_fits(q, c):
			continue
		_angel_at = a + Vector3(v.x, 0, v.y)
		for dy in range(-3, 4):
			for dx in range(-3, 4):   # рядом не растут деревья и не ложатся камни
				if not surf_props.has(q + Vector2i(dx, dy)):
					surf_props[q + Vector2i(dx, dy)] = "start"
		surf_props[q] = "angel"
		if d.graves:
			_graves_place(c, d)
		break
	return c

# надгробия стоят за спиной статуи и по бокам: между ней и героем и по дороге в деревню пусто
func _graves_place(from: Vector2i, d: AngelDef) -> void:
	var a := Vector2(_angel_at.x, _angel_at.z)
	var h := Vector2(_cc(from).x, _cc(from).z)
	var back := (a - h).normalized()
	var home := Vector2(_cc(village_cell).x, _cc(village_cell).z)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(from)
	for i in GRAVE_AT.size():
		if _graves.size() >= d.graves_count:
			break
		var o := GRAVE_AT[i] + Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35))
		var p := a + back.orthogonal() * o.x + back * o.y
		var q := _cell_of(Vector3(p.x, 0, p.y))
		if not _angel_fits(q, from) or p.distance_to(h) < 3.5 or p.distance_to(Geometry2D.get_closest_point_to_segment(p, h, home)) < 2.2:
			continue
		_graves.append(Vector3(p.x, 0, p.y))
		surf_props[q] = "grave"
		for n: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not surf_props.has(q + n):
				surf_props[q + n] = "start"

func _graves_build(d: AngelDef, a: Angel, face: float) -> void:
	var kinds := a.graves()
	if kinds.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(wild_cell) + 1
	var body := StaticBody3D.new()
	body.name = "Graves"
	var last := -1
	for p in _graves:
		var k := rng.randi() % kinds.size()
		if k == last:   # рядом не стоят одинаковые
			k = (k + 1) % kinds.size()
		last = k
		var s := d.graves_size * rng.randf_range(0.92, 1.12)
		var g := MeshInstance3D.new()
		g.mesh = kinds[k]
		g.material_override = a.mat
		g.scale = Vector3.ONE * s
		g.rotation = Vector3(rng.randf_range(-0.07, 0.05), face + rng.randf_range(-0.2, 0.2), rng.randf_range(-0.07, 0.07))   # от старости покосились
		g.position = Vector3(p.x, _surf_raw(p.x, p.z) - 0.03, p.z)
		g.set_instance_shader_parameter("shift", Vector3(rng.randi() % 40, rng.randi() % 40, rng.randi() % 40) * maxf(a.cube, 0.05))
		body.add_child(g)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var box := g.mesh.get_aabb()
		bs.size = box.size * s * Vector3(0.9, 1.0, 0.9)
		cs.shape = bs
		cs.transform = Transform3D(g.basis.orthonormalized(), g.position + g.basis * box.get_center())
		body.add_child(cs)
	world_root.add_child(body)

func _angel_fits(q: Vector2i, from: Vector2i) -> bool:
	return _inb(q.x, q.y) and _walk(q) and pool_map[_idx(q.x, q.y)] == 0 and surf_road[_idx(q.x, q.y)] == 0 \
		and String(surf_props.get(q, "start")) == "start" and absf(_fh(q) - _fh(from)) < 1.2

func _surf_car_spawn() -> void:   # до super: там герой уже ложится у её ног
	if _angel_at != Vector3.INF and not Game.nature_only() and try_biome == null:
		_angel_build(Angel.def())
	super()

func _angel_build(d: AngelDef) -> void:
	var p := Vector3(_angel_at.x, INF, _angel_at.z)
	var r := d.height * 0.22          # половина камня под ногами
	for o: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		p.y = minf(p.y, _surf_raw(p.x + o.x * r, p.z + o.y * r))   # на склоне нижний угол не висит
	var top := _surf_raw(p.x, p.z) + d.base
	var to := (_cc(wild_cell) - p) * Vector3(1, 0, 1)
	var root := Node3D.new()
	root.name = "Angel"
	root.position = Vector3(p.x, top, p.z)
	root.rotation.y = atan2(to.x, to.z)   # смотрит на того, кто лежит в траве
	var a := Angel.make(d, 0.0)
	a.scale = Vector3.ONE * d.height / Angel.TALL
	root.add_child(a)
	# камень: две плиты, нижняя шире и уходит в землю
	var deep := top - p.y + 0.4
	if d.base > 0.0 and a.cube > 0.0:
		var s := a.cube * a.scale.y
		var g := a.cube_block(roundi(r * 1.075 / s) * 2, maxi(1, roundi(minf(d.base * 0.4, 0.28) / s)), ceili(deep / s))
		g.scale = a.scale
		root.add_child(g)
	elif d.base > 0.0:
		var lip := minf(d.base * 0.4, 0.28)
		_angel_slab(root, a.mat, Vector3(r * 1.75, lip, r * 1.75), -lip * 0.5)
		_angel_slab(root, a.mat, Vector3(r * 2.15, deep - lip, r * 2.15), -lip - (deep - lip) * 0.5)
	var body := StaticBody3D.new()
	for s: Array in [[Vector3(r * 2.1, deep, r * 2.1), -deep * 0.5], [Vector3(r * 1.3, d.height * 0.85, r * 1.1), d.height * 0.42]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = s[0]
		cs.shape = bs
		cs.position.y = s[1]
		body.add_child(cs)
	root.add_child(body)
	world_root.add_child(root)
	_graves_build(d, a, root.rotation.y)
	if d.on_map:
		surf_marks.append({"cell": _cell_of(p), "kind": "angel", "always": true})

func _angel_slab(root: Node3D, m: Material, size: Vector3, y: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _angel_block(size)
	mi.material_override = m
	mi.position.y = y
	root.add_child(mi)

# плита со скошенными рёбрами; цвет вершин — как у модели: r — тень в складках (у земли темнее), g = 0
func _angel_block(size: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	var b := minf(0.05, size.y * 0.25)
	var rings: Array = []
	for lv: Vector2 in [Vector2(-h.y, 0.0), Vector2(h.y - b, 0.0), Vector2(h.y, b)]:
		var x := h.x - lv.y
		var z := h.z - lv.y
		rings.append([Vector3(-x, lv.x, z), Vector3(x, lv.x, z), Vector3(x, lv.x, -z), Vector3(-x, lv.x, -z)])
	var quad := func(q: Array, ao: Array) -> void:
		var n: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[2] as Vector3) - q[0]).normalized()
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.set_color(Color(ao[i], 0.0, 0.0))
			st.add_vertex(q[i])
	for k in 4:
		var j := (k + 1) % 4
		quad.call([rings[0][k], rings[0][j], rings[1][j], rings[1][k]], [0.3, 0.3, 0.95, 0.95])
		quad.call([rings[1][k], rings[1][j], rings[2][j], rings[2][k]], [1.0, 1.0, 1.0, 1.0])
	quad.call(rings[2], [0.9, 0.9, 0.9, 0.9])
	return st.commit()

func _intro_around() -> Array[String]:
	var out := super()
	if _angel_at != Vector3.INF and start_cell == wild_cell and Angel.def().found_text != "":
		out.append(Angel.def().found_text)
	return out

# у подножия трава вытоптана
func _circle_bare(no_grass: Image) -> void:
	super(no_grass)
	if _angel_at == Vector3.INF:
		return
	_angel_bare(no_grass, _angel_at, Angel.def().height * 0.22 + 0.25)
	for p in _graves:
		_angel_bare(no_grass, p, 0.5 * Angel.def().graves_size)

func _angel_bare(no_grass: Image, p: Vector3, r: float) -> void:
	var a := Vector2i(((Vector2(p.x, p.z) - Vector2.ONE * r) / HM_RES).floor())
	var n := int(ceilf(r * 2.0 / HM_RES))
	for y in range(maxi(0, a.y), mini(no_grass.get_height(), a.y + n + 1)):
		for x in range(maxi(0, a.x), mini(no_grass.get_width(), a.x + n + 1)):
			if maxf(absf(float(x) * HM_RES - p.x), absf(float(y) * HM_RES - p.z)) < r:
				no_grass.set_pixel(x, y, Color.WHITE)

# ───── ОЧНУТЬСЯ У СТАТУИ ─────

func _world_end_run(won: bool) -> bool:
	_angel_wake = world_on and not won and not (CFG.death_screen and scr != "dead")   # сначала экран смерти, возрождение — вторым вызовом
	var r := super(won)
	_angel_wake = false
	return r

func _angel_home() -> bool:
	var d := Angel.def()
	return _angel_wake and _angel_at != Vector3.INF and d != null and d.wake

func _wake_cell(c: Vector2i) -> Vector2i:
	var out := super(c)
	return wild_cell if out == c and _angel_home() else out

func _wake_said() -> String:
	return Angel.def().wake_text if _angel_home() and start_cell == wild_cell and Angel.def().wake_text.contains("%s") else super()

# лицом туда же, куда в самый первый раз: ангел перед глазами
func _finish_floor() -> void:
	super()
	if _angel_home() and start_cell == wild_cell:
		player.rotation.y = atan2(-wild_dir.x, -wild_dir.y)
		orb_yaw = player.rotation.y
