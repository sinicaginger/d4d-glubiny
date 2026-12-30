extends "res://scripts/dungeon/12n9b_board.gd"
# ЛЕДЯНАЯ КОРОНА: огромные кристаллы посреди снегов, ночью к ним спускается сияние, внутри — ледяные залы.
# Настройки — config/snow_crown.tres (SnowCrownDef), форма — scripts/common/ice_mesh.gd, лёд — shaders/ice.gdshader, сияние — shaders/aurora.gdshader,
# залы — config/biomes/snow_crown.tres. Ставится на готовый мир после города в песках: остальной мир от короны не меняется.

const CROWN_FILE := "res://config/snow_crown.tres"
const CROWN_R := 44.0

var snow_crown: Dictionary = {}  # o (середина на снегу), cell, node, door, peak; пусто — короны нет
var _crown_d: SnowCrownDef = null
var _crown_md := ""
var _crown_ice: ShaderMaterial
var _crown_air: ShaderMaterial
var _crown_ribs: MeshInstance3D
var _crown_t := 0.0

func _crown_def() -> SnowCrownDef:
	if _crown_d == null:
		_crown_d = load(CROWN_FILE) as SnowCrownDef if ResourceLoader.exists(CROWN_FILE) else null
		if _crown_d == null:
			_crown_d = SnowCrownDef.new()
			_crown_d.enabled = false
	return _crown_d

# самым последним: приюты, загадки и поляны с монстрами уже стоят и от снегов не сдвинутся
func _surf_car_spawn() -> void:
	super()
	_snow_build()

func _snow_build() -> void:
	_crown_build()

func _ice_mat(shine: float, seen := 0.0, snowy := 1.0) -> ShaderMaterial:
	var d := _crown_def()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ice.gdshader")
	m.set_shader_parameter("noise", CastleLook._noise())
	m.set_shader_parameter("light_ice", d.ice)
	m.set_shader_parameter("deep", d.deep)
	m.set_shader_parameter("core", d.core)
	m.set_shader_parameter("shine", shine)
	m.set_shader_parameter("seen", seen)
	m.set_shader_parameter("snowy", snowy)
	return m

func _crown_build() -> void:
	surf_caves = surf_caves.filter(func(cv: Dictionary) -> bool: return not cv.has("crown"))
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return not m.has("crown"))
	if snow_crown.has("node") and is_instance_valid(snow_crown["node"]):
		(snow_crown["node"] as Node).queue_free()
	snow_crown = {}
	_crown_trees_back()
	_crown_ribs = null
	_crown_md = FileAccess.get_md5(CROWN_FILE) if FileAccess.file_exists(CROWN_FILE) else ""
	var d := _crown_def()
	if not d.enabled or Game.nature_only() or try_biome != null:
		return
	var c := _place_spot("snow", "snow_crown", CROWN_R)
	if c.x < 0:
		return
	sv["snow_crown"] = [c.x, c.y, MAP_W]
	var p := _cc(c)
	var y := 0.0
	for i in 16:
		var a := TAU * i / 16.0
		y += _surf_raw(p.x + cos(a) * IceMesh.BASE_R, p.z + sin(a) * IceMesh.BASE_R) / 16.0
	var o := Vector3(p.x, y, p.z)
	var m := IceMesh.build(d)
	_crown_ice = _ice_mat(d.shine, d.seen)
	var nd := Node3D.new()
	nd.name = "SnowCrown"
	nd.position = o
	world_root.add_child(nd)
	snow_crown = {"cell": c, "o": o, "node": nd, "peak": o + m.peak}
	var best := _gate_side(o, IceMesh.round_at, [] as Array[Vector4], true) if d.gate else {}
	_crown_trees(best, o)
	# обломки — на своих местах, но не перед входом и не в воде
	for t in m.tops:
		var w := o + Vector3(t.x, 0, t.z)
		var cc := _cell_of(w)
		if _in_water(cc) or _on_road(w, 3.0) or surf_props.has(cc):
			continue
		if d.gate:
			var rel := w - (best["at"] as Vector3)
			if absf(rel.dot(best["sd"])) < 6.0 + t.w and rel.dot(best["fw"]) > -4.0:
				continue
		m.shard(t, _surf_raw(w.x, w.z) - y)
		_crown_shut(w, t.w * 1.5)
	_crown_shut(o, IceMesh.BASE_R + 1.0)
	var mi := MeshInstance3D.new()
	mi.name = "Ice"
	mi.mesh = m.mesh(_crown_ice)
	nd.add_child(mi)
	nd.add_child(m.body())
	snow_crown["tris"] = m.v.size() / 3
	if d.gate:
		var gn := _gate_node(best, o, nd, d.core)
		var g := IceMesh.gate(d.shape_seed)
		var gi := MeshInstance3D.new()
		gi.mesh = g.mesh(_crown_ice)
		gn.add_child(gi)
		gn.add_child(g.body())
		snow_crown["door"] = _gate_put(best, "snow_crown", "crown", {"id": "snow_crown", "name": d.title, "biome": "snow_crown", "floors": d.floors, "tier": d.tier, "levels": [], "desc": ""}, d.on_map)
	_crown_aurora(d, nd, m.peak)
	_crown_look()

# Деревья, выросшие в самом льду и перед входом, убираются: их рисуют общие наборы, поэтому экземпляр сжимается в точку.
# Всё, что убрано, помнится — корону выключили, и лес на месте
var _crown_cut := []        # [набор, номер, как стоял] или [столкновение]

func _crown_trees(best: Dictionary, o: Vector3) -> void:
	var hit := func(p: Vector3) -> bool:
		var q := Vector2(p.x - o.x, p.z - o.z)
		if q.length() < IceMesh.BASE_R + 2.0:
			return true
		if best.is_empty():
			return false
		var rel := p - (best["at"] as Vector3)
		var z := rel.dot(best["fw"])
		return z > -3.0 and z < 20.0 and absf(rel.dot(best["sd"])) < 6.5
	var near := AABB(o - Vector3(40, 60, 40), Vector3(80, 140, 80))
	for x: Node in world_root.get_children():
		if x is MultiMeshInstance3D and x.has_meta("tree_lod"):
			if not (x as MultiMeshInstance3D).get_aabb().intersects(near):   # места копий читаются с видеокарты: только у ближних
				continue
			var mm := (x as MultiMeshInstance3D).multimesh
			for i in mm.instance_count:
				var t := mm.get_instance_transform(i)
				if hit.call(t.origin):
					_crown_cut.append([mm, i, t])
					mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), t.origin))
		elif x is StaticBody3D and String(x.name) in ["Trees", "TreeCrowns"]:
			for cs: Node in x.get_children():
				if cs is CollisionShape3D and hit.call((cs as CollisionShape3D).position):
					(cs as CollisionShape3D).disabled = true
					_crown_cut.append([cs])

func _crown_trees_back() -> void:
	for q: Array in _crown_cut:
		if is_instance_valid(q[0]):
			if q.size() == 3:
				(q[0] as MultiMesh).set_instance_transform(q[1], q[2])
			else:
				(q[0] as CollisionShape3D).disabled = false
	_crown_cut.clear()

# сквозь лёд враги пути не ищут
func _crown_shut(w: Vector3, r: float) -> void:
	var n := int(ceilf(r / CELL))
	var cc := _cell_of(w)
	for dy in range(-n, n + 1):
		for dx in range(-n, n + 1):
			if Vector2(dx, dy).length() * CELL < r + 0.7:
				nomob_cells[cc + Vector2i(dx, dy)] = true

# ленты закручиваются с неба к вершине
func _crown_aurora(d: SnowCrownDef, nd: Node3D, peak: Vector3) -> void:
	if not d.aurora:
		return
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	const N := 110
	for rib in 3:
		var turn := TAU * rib / 3.0
		for i in N + 1:
			var t := float(i) / N
			var k := pow(1.0 - t, 1.35)
			var a := turn + t * 3.6 + sin(t * 9.0 + rib) * 0.22
			var r := d.aurora_wide * k * (0.75 + 0.2 * rib) + 2.0
			var y := peak.y - 6.0 + d.aurora_high * pow(1.0 - t, 1.1) * (0.85 + 0.15 * rib)
			var h := lerpf(130.0, 34.0, t) * (0.8 + 0.2 * sin(t * 7.0 + rib * 2.0))
			var at := Vector3(peak.x + cos(a) * r, y, peak.z + sin(a) * r)
			v.append_array([at + Vector3.UP * h, at])
			uv.append_array([Vector2(t, 0), Vector2(t, 1)])
			if i < N:
				var q := v.size() - 2
				ix.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_crown_air = ShaderMaterial.new()
	_crown_air.shader = load("res://shaders/aurora.gdshader")
	_crown_air.set_shader_parameter("noise", CastleLook._noise())
	_crown_air.set_shader_parameter("low", d.aurora_low)
	_crown_air.set_shader_parameter("high", d.aurora_top)
	_crown_ribs = MeshInstance3D.new()
	_crown_ribs.name = "Aurora"
	_crown_ribs.mesh = me
	_crown_ribs.material_override = _crown_air
	_crown_ribs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crown_ribs.extra_cull_margin = 60.0
	_crown_ribs.visible = false
	nd.add_child(_crown_ribs)

# ───── ВНУТРИ ─────

func _in_crown() -> bool:
	return not surface and String(loc.get("id", "")) == "snow_crown"

func _finish_floor() -> void:
	if surface and cave_from.x >= 0:
		for cv: Dictionary in surf_caves:
			if cv.has("crown") and cv["cell"] == cave_from:
				start_cell = cv["front"]
	super()
	if _in_crown():
		_sand_halls(_crown_def().shape_seed + 7, Color(0.9, 0.94, 1.0))
		_crown_halls()

# под стенами растут кристаллы, часть светится
func _crown_halls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_crown_def().shape_seed, "crown", run_floor])
	var m := IceMesh.new()
	m.rng.seed = rng.seed
	var lit := 0
	for f: Dictionary in feats:
		var got := 0
		for q: Vector2i in _cells_of(f):
			if got >= 5 or flight_at.has(q) or _has_prop(q) or pool_map[_idx(q.x, q.y)] != 0 or rng.randf() > 0.12:
				continue
			var wall := Vector3.ZERO
			for d: Vector2i in N4:
				if _tile(q + d) == ROCK:
					wall += Vector3(d.x, 0, d.y)
			if wall == Vector3.ZERO:
				continue
			got += 1
			var at := _cc(q) + wall.normalized() * (CELL * 0.5 - 0.15)
			for i in rng.randi_range(2, 4):
				var h := rng.randf_range(0.7, 2.3)
				var lean := -wall.normalized().rotated(Vector3.UP, rng.randf_range(-1.1, 1.1))
				m.crystal(at - Vector3(0, 0.3, 0) + lean * i * 0.12, at + lean * h * 0.45 + Vector3.UP * h, h * 0.13 + 0.05, 0.4, false)
			if got == 1 and lit < 14:
				lit += 1
				var l := OmniLight3D.new()
				l.position = at - wall.normalized() * 0.7 + Vector3.UP * 1.1
				l.light_color = _crown_def().core
				l.light_energy = 0.9
				l.omni_range = 6.0
				l.distance_fade_enabled = true
				l.distance_fade_begin = 24.0
				l.distance_fade_length = 8.0
				world_root.add_child(l)
	if m.v.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "IceCrystals"
	mi.mesh = m.mesh(_ice_mat(0.5, 0.0, 0.3))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(mi)

func _land_level(c: Vector2i) -> int:
	var lv := super(c)
	if snow_crown.has("door") and c == snow_crown["door"]["cell"] and _crown_def().over_hero >= 0:
		return mini(lv, level + _crown_def().over_hero)
	return lv

func _setup_zone_biomes() -> void:
	super()
	if String(loc.get("id", "")) == "snow_crown":
		zone_themes.clear()
		zone_biomes.clear()

# ───── КАЖДЫЙ КАДР ─────

func _sand_tick(delta: float) -> void:
	super(delta)
	if snow_crown.is_empty():
		return
	_crown_t -= delta
	if _crown_t > 0.0:
		return
	_crown_t = 0.12
	_crown_look()
	_crown_note()

func _crown_look() -> void:
	if snow_crown.is_empty() or _crown_ice == null:
		return
	var d := _crown_def()
	var dc := _cycle()
	var night := maxf(smoothstep(dc.dusk - 0.02, dc.dusk + 0.03, day_time), 1.0 - smoothstep(dc.dawn - 0.03, dc.dawn + 0.01, day_time))
	var ex := maxf(0.05, _surf_env.tonemap_exposure) if _surf_env != null else 1.0
	_crown_ice.set_shader_parameter("shine", lerpf(d.shine, d.shine_night / ex * 0.4, night))
	if is_instance_valid(_crown_ribs):
		_crown_ribs.visible = night > 0.01 and float(get("_dread_now")) < 0.99
		_crown_air.set_shader_parameter("power", night * d.aurora_light * 0.5 / ex * (1.0 - float(get("_dread_now"))))   # в страшную ночь сияния нет

func _crown_note() -> void:
	var tx := _crown_def().first_note
	if tx == "" or cam == null or scr != "play" or poi_done.has("crown_note"):
		return
	var to := (snow_crown["o"] as Vector3) + Vector3.UP * 40.0 - cam.global_position
	if to.length() > 420.0 or to.normalized().dot(-cam.global_transform.basis.z) < 0.85 or not _los(cam.global_position, (snow_crown["o"] as Vector3) + Vector3.UP * 60.0 - to.normalized() * 25.0):
		return
	poi_done.append("crown_note")
	_say(tx, 6.0)

func _sand_hot() -> void:
	super()
	if not surface or Game.nature_only() or not OS.has_feature("editor") or not FileAccess.file_exists(CROWN_FILE):
		return
	if _crown_md != FileAccess.get_md5(CROWN_FILE):
		_crown_d = Game.reread(CROWN_FILE) as SnowCrownDef
		_crown_build()
