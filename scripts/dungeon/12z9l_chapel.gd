extends "res://scripts/dungeon/12z9k_throw_things.gd"
# СТАРЫЙ ХРАМ (config/chapel.tres, ChapelDef): один на мир, рядом статуя ангела и надгробия. Вид — scripts/common/chapel_mesh.gd.
# Встаёт самым последним на готовый мир, остальное от него не сдвигается. Место помнит sv["chapel"].
# Внутри сухо в дождь, врагам туда хода нет. Убежищем от холода и усталости храм не считается.

const CHP_FILE := "res://config/chapel.tres"
const CHP_NEAR := 190.0          # дальше — простая форма, м
const CHP_SITE := Rect2(-11.0, -14.5, 27.5, 32.5)        # весь двор в осях храма: x, z, м
const CHP_BOX: Array[Rect2] = [Rect2(-6.4, -14.2, 13.0, 25.0), Rect2(-10.1, 4.9, 6.0, 6.0)]   # стены с контрфорсами и колокольня
const CHP_STATUE := Vector2(8.6, 13.0)
const CHP_GRAVES: Array[Vector2] = [Vector2(11.6, 10.6), Vector2(8.9, 8.4), Vector2(13.9, 8.0), Vector2(11.2, 6.4), Vector2(8.6, 4.2), Vector2(13.7, 4.4), Vector2(11.3, 2.2), Vector2(8.7, 0.2),
	Vector2(13.8, 0.4), Vector2(11.0, -2.0), Vector2(8.8, -4.2), Vector2(13.5, -4.0), Vector2(11.2, -6.4), Vector2(8.3, -8.4), Vector2(14.2, 11.6), Vector2(13.6, -8.2), Vector2(10.6, -10.6), Vector2(-9.5, 1.4)]

var chapel := {}                 # {cell, o, turn, node, props, cut, lamps}; пусто — храма нет
var _chp_d: ChapelDef = null
var _chp_md := ""
var _chp_night := -1.0
var _chp_sun := Vector3.ZERO

func _chpd() -> ChapelDef:
	if _chp_d == null:
		_chp_d = load(CHP_FILE) as ChapelDef if ResourceLoader.exists(CHP_FILE) else null
		if _chp_d == null:
			_chp_d = ChapelDef.new()
			_chp_d.enabled = false
	return _chp_d

func _surf_car_spawn() -> void:   # после всех
	super()
	chapel = {}   # узлы ушли вместе с прошлым миром
	_chp_build()

# ───── ГДЕ СТОИТ ─────

static func _chp_turn(k: int) -> Basis:
	return Basis(Vector3.UP, PI * 0.5 * float(k))

# прямоугольник из осей храма — в мир
static func _chp_rect(r: Rect2, o: Vector3, k: int) -> Rect2:
	var b := _chp_turn(k)
	var p := b * Vector3(r.position.x, 0, r.position.y)
	var q := b * Vector3(r.end.x, 0, r.end.y)
	return Rect2(Vector2(minf(p.x, q.x) + o.x, minf(p.z, q.z) + o.z), Vector2(absf(p.x - q.x), absf(p.z - q.z)))

func _chp_cells(r: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(floori(r.position.y / CELL), ceili(r.end.y / CELL)):
		for x in range(floori(r.position.x / CELL), ceili(r.end.x / CELL)):
			out.append(Vector2i(x, y))
	return out

# своя ли земля: биом из настроек
func _chp_land(c: Vector2i) -> bool:
	return _chpd().biome == "" or _surf_biome_at(c).id == _chpd().biome

# перепад земли под стенами; INF — здесь не встать
func _chp_flat(c: Vector2i, k: int, most: float) -> float:
	var o := _cc(c)
	var site := _chp_cells(_chp_rect(CHP_SITE, o, k))
	for i: int in [0, site.size() - 1, site.size() / 2, site.size() / 4, site.size() * 3 / 4]:   # сначала быстро
		if not _chp_land(site[i]) or not _find_free(site[i]):
			return INF
	var lo := INF
	var hi := -INF
	for q in site:
		if not _chp_land(q) or not _find_free(q) or _on_build(_cc(q)):
			return INF
		lo = minf(lo, _fh(q))
		hi = maxf(hi, _fh(q))
		if hi - lo > most * 2.3:
			return INF
	lo = INF
	hi = -INF
	for q in _chp_cells(_chp_rect(CHP_BOX[0], o, k)):
		lo = minf(lo, _fh(q))
		hi = maxf(hi, _fh(q))
	var fr := o + _chp_turn(k) * Vector3(0, 0, ChapelMesh.ZF + 4.5)
	var down := maxf(0.0, hi - _surf_raw(fr.x, fr.z))      # перед дверью обрывается — лестница выйдет длинной
	return hi - lo + down * 0.5 if hi - lo < most and down < 2.6 else INF

func _chp_find(d: ChapelDef) -> Array:      # [x, y, поворот]
	var start := wild_cell if wild_cell.x >= 0 else village_cell
	var taken: Array = _busy_cells().map(func(c: Vector2i) -> Array: return [c, 24.0])
	for m: Dictionary in surf_marks:
		taken.append([m["cell"], 12.0 if m.has("find") else float(m.get("radius", 5)) + 16.0])
	for it: Dictionary in interacts:
		if String(it["kind"]) in ["chest", "npc", "post", "cargo"]:
			taken.append([_cell_of(it["pos"]), 12.0])
	for q: Vector2i in _packs:
		for rec: Dictionary in _packs[q]:
			if rec.has("at") and (rec.has("glade") or rec.has("mine") or rec.has("camp")):
				taken.append([_cell_of(rec["at"]), 14.0])
	var home := d.from_home / CELL
	var spots: Array = []
	for y in range(18, MAP_H - 18, 3):
		for x in range(18, MAP_W - 18, 3):
			var c := Vector2i(x, y)
			var l := Vector2(c - start).length()
			if l >= home and _chp_land(c) and Vector2(c - village_cell).length() >= home:
				spots.append([l, c])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var best := _chp_pick(spots, taken, start, 1.7, 1.0)
	return best if not best.is_empty() else _chp_pick(spots, taken, start, 2.7, 0.7)   # мир тесный: можно на склоне и ближе к соседям

func _chp_pick(spots: Array, taken: Array, start: Vector2i, most: float, apart: float) -> Array:
	var best: Array = []
	var top := INF
	var n := 0
	for s: Array in spots:
		if float(s[0]) > top:          # дальше уже не будет лучше
			break
		n += 1
		if n % 400 == 0:
			Loading.tick()
		var c: Vector2i = s[1]
		if not _find_free(c) or not taken.all(func(t: Array) -> bool: return Vector2(c - (t[0] as Vector2i)).length() >= float(t[1]) * apart):
			continue
		for k in 4:
			var f := _chp_flat(c, k, most)
			if f == INF or float(s[0]) + f * 25.0 >= top or _edge_near(_cc(c), 15.0):
				continue
			# при равных — дверью к началу пути
			var v := _chp_turn(k) * Vector3.BACK
			var to := Vector2(start - c).normalized()
			top = float(s[0]) + f * 25.0 + 12.0 * (1.0 - Vector2(v.x, v.z).dot(to))
			best = [c.x, c.y, k]
	return best

# ───── ПОСТРОЙКА ─────

func _chp_clear() -> void:
	if chapel.is_empty():
		return
	if is_instance_valid(chapel["node"]):
		(chapel["node"] as Node).queue_free()
	_surf_wait_all()   # потоки читают _surf_cut
	for r: Rect2 in chapel["cut"]:
		_surf_cut.erase(r)
	for q: Vector2i in chapel["props"]:
		surf_props.erase(q)
		nomob_cells.erase(q)
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return String(m["kind"]) != "chapel")
	chapel = {}

func _chp_build() -> void:
	_chp_clear()
	_chp_md = FileWatch.md5(CHP_FILE) if FileAccess.file_exists(CHP_FILE) else ""
	var d := _chpd()
	if not d.enabled or Game.nature_only() or try_biome != null:
		return
	var key := str([MAP_W, d.from_home, d.biome])
	var was: Dictionary = sv.get("chapel", {})
	var at: Array = was["at"] if String(was.get("key", "")) == key else _chp_find(d)
	sv["chapel"] = {"key": key, "at": at}
	if at.size() < 3:
		print("Храм: не встал — в мире нет земли «%s» или ровного места на ней" % d.biome)
		return
	Loading.tick()
	_chp_put(d, Vector2i(int(at[0]), int(at[1])), int(at[2]))
	_dom_land(chapel["cut"])
	print("Храм: ", chapel["cell"])

func _chp_put(d: ChapelDef, c: Vector2i, k: int) -> void:
	var o := _cc(c)
	var b := _chp_turn(k)
	var lo := INF
	var hi := -INF
	for bx in CHP_BOX:
		var r := _chp_rect(bx, o, k)
		for y in range(0, int(r.size.y) + 1):
			for x in range(0, int(r.size.x) + 1):
				var g := _surf_raw(r.position.x + x, r.position.y + y)
				lo = minf(lo, g)
				hi = maxf(hi, g)
	o.y = hi + 0.12
	var deep := o.y - lo + 0.5
	var steps := 1      # лестница идёт вниз, пока не дойдёт до земли
	while steps < 24:
		var e := o + b * Vector3(0, 0, ChapelMesh.ZF + 0.65 + 0.42 * steps)
		if _surf_raw(e.x, e.z) >= o.y - 0.18 * steps - 0.1:
			break
		steps += 1
	var nd := Node3D.new()
	nd.name = "Chapel"
	nd.transform = Transform3D(b, o)
	world_root.add_child(nd)
	ChapelMesh.mats()
	for i in 2:
		var m := ChapelMesh.new(d.wall, d.trim, d.roof).build(deep, steps, i == 1)
		Loading.tick()
		for part: String in (["body", "glass", "beam"] if i == 0 else ["body", "glass"]):
			var mi := MeshInstance3D.new()
			mi.name = part + str(i)
			mi.mesh = m[part]
			if part != "body" or i == 1:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if i == 0:
				mi.visibility_range_end = CHP_NEAR if part != "beam" else 45.0
			else:
				mi.visibility_range_begin = CHP_NEAR
			if part == "beam":      # шейдер вытягивает лучи за пределы окон
				mi.extra_cull_margin = 8.0
			nd.add_child(mi)
	var body := StaticBody3D.new()
	ChapelMesh.solid(body, deep, steps)
	nd.add_child(body)
	var fur := StaticBody3D.new()
	ChapelMesh.furniture(fur)
	nd.add_child(fur)
	# под крышей дождя нет
	var rain := GPUParticlesCollisionBox3D.new()
	rain.size = Vector3(10.4, 17.0, 22.6)
	rain.position = Vector3(0, 8.0, -1.4)
	nd.add_child(rain)
	var lamps: Array[OmniLight3D] = []
	for z: float in [4.5, -7.4]:
		var l := OmniLight3D.new()
		l.position = Vector3(0, 3.6, z)
		l.light_color = Color(1.0, 0.72, 0.42)
		l.omni_range = 11.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = 50.0
		l.distance_fade_length = 15.0
		nd.add_child(l)
		lamps.append(l)
	# клетки: под стенами заняты, врагам внутрь хода нет
	var props: Array[Vector2i] = []
	for bx in CHP_BOX:
		for q in _chp_cells(_chp_rect(bx, o, k)):
			if not surf_props.has(q):
				surf_props[q] = "house"
				props.append(q)
			nomob_cells[q] = true
	var cut: Array[Rect2] = [_chp_rect(Rect2(-4.6, -8.2, 9.2, 17.8), o, k), _chp_rect(Rect2(-3.0, -11.6, 6.0, 3.4), o, k)]
	_surf_cut.append_array(cut)
	chapel = {"cell": c, "o": o, "turn": k, "inv": nd.transform.affine_inverse(), "node": nd, "props": props, "cut": cut, "lamps": lamps, "bare": []}
	for i in 7:      # плиты дорожки
		var p := Vector3(0.35 * sin(float(i) * 2.1), 0, ChapelMesh.ZF + 1.4 + 0.42 * steps + 1.05 * i)
		(chapel["bare"] as Array).append([p, 0.75])
	_chp_path(nd, o, b)
	if d.statue or d.graves:
		_chp_stones(d, nd, o, b, props)
	if d.on_map:
		surf_marks.append({"cell": c, "kind": "chapel", "radius": 9})
	_chp_purge()
	_chp_night = -1.0
	_chp_sun = Vector3.ZERO

func _chp_ground(o: Vector3, b: Basis, x: float, z: float) -> float:      # высота земли от пола храма
	var w := o + b * Vector3(x, 0, z)
	return _surf_raw(w.x, w.z) - o.y

func _chp_path(nd: Node3D, o: Vector3, b: Basis) -> void:
	var m := HomeLook.new(HomeDef.new())
	for e: Array in chapel["bare"]:
		var p: Vector3 = e[0]
		for s: float in [-1.0, 1.0]:
			var x := p.x + s * 0.52
			var z := p.z + s * 0.12
			var g := (_chp_ground(o, b, x, z + 0.4) - _chp_ground(o, b, x, z - 0.4)) / 0.8
			m.box(Transform3D(Basis(Vector3.RIGHT, -atan(g)) * Basis(Vector3.UP, sin(z * 9.0 + s) * 0.15), Vector3(x, _chp_ground(o, b, x, z) - 0.02, z)), Vector3(0.98, 0.16, 0.9), HomeLook.STONE, m._vary(_chpd().trim.darkened(0.08), 0.1), 0.06, 0.04)
	var mi := m.flush(nd)
	mi.visibility_range_end = 90.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# статуя и надгробия: те же, что у начала пути (config/angel.tres), только всегда гладкие
func _chp_stones(d: ChapelDef, nd: Node3D, o: Vector3, b: Basis, props: Array[Vector2i]) -> void:
	var ad := Angel.def()
	if ad == null or not ResourceLoader.exists(Angel.MODEL):
		return
	ad = ad.duplicate() as AngelDef
	ad.voxel = false
	var a := Angel.make(ad, 0.0)
	var busy := func(x: float, z: float, kind: String) -> void:
		var q := _cell_of(o + b * Vector3(x, 0, z))
		if not surf_props.has(q):
			surf_props[q] = kind
			props.append(q)
	var body := StaticBody3D.new()
	nd.add_child(body)
	if d.statue:
		var r := d.statue_height * 0.22
		var lo := INF
		for v: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			lo = minf(lo, _chp_ground(o, b, CHP_STATUE.x + v.x * r, CHP_STATUE.y + v.y * r))
		var top := _chp_ground(o, b, CHP_STATUE.x, CHP_STATUE.y) + 0.7
		var root := Node3D.new()
		root.position = Vector3(CHP_STATUE.x, top, CHP_STATUE.y)
		root.rotation.y = -0.35      # чуть к дорожке
		nd.add_child(root)
		a.scale = Vector3.ONE * d.statue_height / Angel.TALL
		root.add_child(a)
		var deep := top - lo + 0.4
		_angel_slab(root, a.mat, Vector3(r * 1.75, 0.28, r * 1.75), -0.14)
		_angel_slab(root, a.mat, Vector3(r * 2.15, deep - 0.28, r * 2.15), -0.14 - deep * 0.5)
		for s: Array in [[Vector3(r * 2.1, deep, r * 2.1), -deep * 0.5], [Vector3(r * 1.3, d.statue_height * 0.85, r * 1.1), d.statue_height * 0.42]]:
			var cs := ChapelMesh._bx(body, Vector3.ZERO, s[0])
			cs.transform = root.transform * Transform3D(Basis.IDENTITY, Vector3(0, s[1], 0))
		(chapel["bare"] as Array).append([Vector3(CHP_STATUE.x, 0, CHP_STATUE.y), r + 0.35])
		busy.call(CHP_STATUE.x, CHP_STATUE.y, "angel")
	var kinds := a.graves()
	if d.graves and not kinds.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(chapel["cell"])
		var last := -1
		for i in mini(d.graves_count, CHP_GRAVES.size()):
			var p := CHP_GRAVES[i] + Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35))
			var kd := rng.randi() % kinds.size()
			if kd == last:
				kd = (kd + 1) % kinds.size()
			last = kd
			var s := d.graves_size * rng.randf_range(0.9, 1.15)
			var g := MeshInstance3D.new()
			g.mesh = kinds[kd]
			g.material_override = a.mat
			g.transform = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.07, 0.05), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.07, 0.07))).scaled(Vector3.ONE * s), Vector3(p.x, _chp_ground(o, b, p.x, p.y) - 0.04, p.y))
			g.set_instance_shader_parameter("shift", Vector3(rng.randi() % 40, rng.randi() % 40, rng.randi() % 40) * 0.05)
			g.visibility_range_end = 150.0
			nd.add_child(g)
			var box := g.mesh.get_aabb()
			var cs := ChapelMesh._bx(body, Vector3.ZERO, box.size * s * Vector3(0.9, 1.0, 0.9))
			cs.transform = Transform3D(g.basis.orthonormalized(), g.position + g.basis * box.get_center())
			(chapel["bare"] as Array).append([Vector3(p.x, 0, p.y), 0.45 * s])
			busy.call(p.x, p.y, "grave")
	if not d.statue:
		a.free()

# внутри ничего не растёт и никто не стоит с начала мира
func _chp_purge() -> void:
	interacts = interacts.filter(func(it: Dictionary) -> bool:
		if String(it["kind"]) != "plant" or not _chp_over(it["pos"]):
			return true
		it["used"] = true
		if is_instance_valid(it.get("node")):
			(it["node"] as Node).queue_free()
		return false)
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]) and _chp_over((e["node"] as Node3D).global_position):
			(e["node"] as Node3D).global_position = _chp_out((e["node"] as Node3D).global_position)

func _wk_things_back() -> void:
	super()
	if not chapel.is_empty():
		_chp_purge()

func _lit_grass() -> void:
	if _lit_grass0 == null or chapel.is_empty():
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	for bx in CHP_BOX:
		var r := _chp_rect(bx.grow(-0.5), chapel["o"], chapel["turn"])
		_lit_grass0.fill_rect(Rect2i(Vector2i((r.position / HM_RES).ceil()), Vector2i((r.size / HM_RES).floor())), Color.WHITE)
	for e: Array in chapel["bare"]:
		var p: Vector3 = (chapel["o"] as Vector3) + _chp_turn(chapel["turn"]) * (e[0] as Vector3)
		_lit_press(_lit_grass0, Vector2(p.x, p.z), e[1])
	super()
	_lit_grass0 = was

# ───── ВНУТРИ ─────

func _chp_local(p: Vector3) -> Vector3:
	return (chapel["inv"] as Transform3D) * p

func _chp_over(p: Vector3) -> bool:      # над пятном храма
	if chapel.is_empty():
		return false
	var l := _chp_local(p)
	return CHP_BOX.any(func(r: Rect2) -> bool: return r.has_point(Vector2(l.x, l.z)))

# в зале, отступив от стен на gap
static func _chp_hall(l: Vector3, gap := 0.0) -> bool:
	if l.z > ChapelMesh.ZB:
		return absf(l.x) < ChapelMesh.W - gap and l.z < ChapelMesh.ZF - ChapelMesh.T - gap or absf(l.x) < ChapelMesh.DOOR[0] - gap and l.z < ChapelMesh.ZF + 1.0
	return Vector2(l.x, l.z - ChapelMesh.ZB).length() < ChapelMesh.W * 0.951 - gap

func _chp_in(p: Vector3) -> bool:
	if chapel.is_empty():
		return false
	var l := _chp_local(p)
	return l.y > -0.8 and l.y < 12.0 and _chp_hall(l, -0.1)

func _chp_out(p: Vector3) -> Vector3:
	var q: Vector3 = (chapel["o"] as Vector3) + _chp_turn(chapel["turn"]) * Vector3(signf(_chp_local(p).x) * 7.0, 0, ChapelMesh.ZF + 8.0)
	return Vector3(q.x, _surf_raw(q.x, q.z), q.z)

func _chp_floor(p: Vector3) -> float:
	var l := _chp_local(p)
	return (chapel["o"] as Vector3).y if _chp_hall(l, -0.2) else -INF

func _surf_h(p: Vector3) -> float:
	return super(p) if chapel.is_empty() else maxf(super(p), _chp_floor(p))

func _bird_ground(p: Vector3) -> Vector3:
	var g := super(p)
	if not chapel.is_empty():
		g.y = maxf(g.y, _chp_floor(p))
	return g

func _fr_can(p: Vector3) -> bool:      # друзья заходят в дверь, а не сквозь стены
	return super(p) and (not _chp_over(p) or _chp_hall(_chp_local(p), 0.3))

func _spawn_enemy(pos: Vector3, kind: String, lvl := 0) -> Dictionary:
	return super(_chp_out(pos) if _chp_over(pos) else pos, kind, lvl)

func _indoors(p: Vector3) -> bool:      # не дом: холод и усталость прежние
	return super(p) and not _chp_in(p)

func _on_build(p: Vector3) -> bool:
	return super(p) or _chp_over(p)

func _rain_roof(p: Vector3) -> bool:
	return super(p) or _chp_in(p)

# ───── СВЕТ ─────

func _crown_tick(delta: float) -> void:
	super(delta)
	if chapel.is_empty() or player == null:
		return
	var d := _chpd()
	var far := player.global_position.distance_to(chapel["o"])
	var want := float(_is_night())
	var n := want if _chp_night < 0.0 else move_toward(_chp_night, want, delta * 0.25)
	if n != _chp_night:
		_chp_night = n
		ChapelMesh.mat.set_shader_parameter("glow", n)
		ChapelMesh.glass.set_shader_parameter("glow", n * d.night_glow)
		for l: OmniLight3D in chapel["lamps"]:
			if is_instance_valid(l):
				l.light_energy = lerpf(0.5, 3.6, n) * d.candles
	if _chp_sun == Vector3.ZERO:
		ChapelMesh.mat.set_shader_parameter("look", AnimeBody.conf().look)
		ChapelMesh.mat.set_shader_parameter("stained", d.stained)
		ChapelMesh.mat.set_shader_parameter("far_seen", d.far_seen)
		ChapelMesh.glass.set_shader_parameter("far_seen", d.far_seen)
	if far < 60.0 or _chp_sun == Vector3.ZERO:
		var sn := _day_sun()
		if sn == null or not sn.visible:
			return
		var s := _chp_turn(chapel["turn"]).inverse() * sn.global_basis.z
		if s.distance_to(_chp_sun) > 0.002:
			_chp_sun = s
			ChapelMesh.beam.set_shader_parameter("sun", s)
		ChapelMesh.beam.set_shader_parameter("tint", sn.light_color)
		ChapelMesh.beam.set_shader_parameter("power", 0.10 * d.beams * clampf(sn.light_energy, 0.0, 1.3) * smoothstep(0.03, 0.2, s.y))

# ───── ПРАВКИ НА ХОДУ ─────

func _sand_hot() -> void:
	super()
	if not surface or try_biome != null or Game.nature_only() or not OS.has_feature("editor") or not FileAccess.file_exists(CHP_FILE):
		return
	if _chp_md != FileWatch.md5(CHP_FILE):
		_chp_d = Game.reread(CHP_FILE) as ChapelDef
		var old: Array = chapel.get("cut", [])
		_chp_build()
		if chapel.is_empty() and not old.is_empty():
			_dom_land(old)
