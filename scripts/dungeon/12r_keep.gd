extends "res://scripts/dungeon/12r_first_parcels.gd"
# ЗАМОК С ПОДЗЕМЕЛЬЕМ (config/keep.tres, KeepDef): один большой замок, ближний к деревне. В высокой башне без лестницы
# ходит огонёк, дверь в зале заперта, ключ — на соседней башне. Внизу три яруса (scripts/common/keep_mesh.gd), свои
# существа (config/enemies/keep_*.tres) и крюк-кошка: с ней отсюда выбираются колодцем и попадают в комнату с огоньком.
# Что уже сделано, помнит poi_done героя: ключи «kp:…». Остальные замки не меняются.

const KP_FILE := "res://config/keep.tres"
const KP_GATE1 := Vector3(61.0, 0.0, 53.0)
const KP_GATE2 := Vector3(109.0, -6.0, 72.0)
const KP_ARMS := Vector3(88.0, 0.9, 43.0)        # второй ключ на постаменте в оружейной
const KP_HOOK := Vector3(29.2, -11.55, 98.0)     # крюк на постаменте в нижнем зале
const KP_LEVER := Vector3(90.0, -8.0, 66.0)
const KP_UP := Vector3(61.0, 0.0, 6.0)           # дверь наверх, в зал замка
const KP_WELL := Vector3(9.0, 3.4, 102.0)        # верхний уступ колодца
const KP_GIANT := Vector3(60.0, -14.0, 98.0)

var _kp_d: KeepDef
var _kp_md := ""
var _kp_t := 0.0
var _kp_look: CastleLook            # камень подземелья
var _kp_mesh: KeepMesh              # форма собирается один раз за игру
var _kp_env_was := {}               # каким был воздух пещер до подземелья
var _kp_exit := ""                  # откуда герой выйдет наверх: door, well, gate
var _kp_enter_at := "door"
var _kp_said := false
# подземелье
var _kp_fires: Array = []           # [свет, сила, сдвиг мерцания]
var _kp_mobs := {}                  # ключ «kp:…» → враг, который не возвращается
var _kp_knights: Array = []         # {e, node}
var _kp_boss := {}
var _kp_shy: Array = []             # свечники и тинники
var _kp_parts := {}                 # название → узел: решётки, рычаг, вещи на постаментах
var _kp_blocks := {}                # название → [тело, клетки]
var _kp_water: Node3D
# башня
var _kp_c := {}                     # замок из castles
var _kp_top: Node3D                 # огонёк: {свет, сияния, сам свечник}
var _kp_way := 0.0
var _kp_glass: ShaderMaterial

func _keep() -> KeepDef:
	if _kp_d == null:
		_kp_d = load(KP_FILE) as KeepDef if ResourceLoader.exists(KP_FILE) else KeepDef.new()
	return _kp_d

func _kp_has(what: String) -> bool:
	return poi_done.has("kp:" + what)

func _kp_in() -> bool:
	return loc.has("keep") and not surface

# ───── КАКОЙ ЗАМОК ─────

func _castles_make(list: Array) -> void:
	_kp_c = {}
	var bd := INF
	for p: Dictionary in castles:
		p.erase("kp")
		var d := Vector2((p["cell"] as Vector2i) - village_cell).length()
		if _keep().enabled and (p["def"] as CastleDef).plan == 0 and d < bd:
			bd = d
			_kp_c = p
	if not _kp_c.is_empty():
		_kp_c["kp"] = true
	super(list)

# место не дальше near_village от деревни: сначала как всем замкам, потом потеснее, с насыпью повыше
func _castle_first(c: CastlesDef, d: CastleDef, off: Array) -> Dictionary:
	var k := _keep()
	if not k.enabled or d.plan != 0 or k.near_village <= 0.0:
		return {}
	var rng := RandomNumberGenerator.new()      # свой счётчик: остальные замки ищут места как раньше
	rng.seed = hash("keep") + int(surf_loc.get("seed", 1))
	var t0 := Time.get_ticks_msec()
	for q: Vector2 in [Vector2(1.0, 1.0), Vector2(0.6, 1.0), Vector2(0.4, 1.0), Vector2(1.0, 1.5), Vector2(0.4, 1.5)]:      # теснота, во сколько раз дальше
		var home := _home_far(maxf(c.from_home, _wdef().places_home)) * q.x
		if k.near_village * q.y <= home:
			continue
		var p := _castle_spot(c, d, rng, off, q.x, k.near_village * q.y - home, 4)
		if not p.is_empty():
			print("Замок с подземельем: место искали %d мс, теснота %.1f" % [Time.get_ticks_msec() - t0, q.x])
			return p
	print("Замок с подземельем: рядом с деревней места нет, искали %d мс" % (Time.get_ticks_msec() - t0))
	return {}

func _kp_make_room(p: Dictionary) -> void:
	var at: Vector2i = p["cell"]
	var far := ceili(float(p["half"]) / CELL) + ceili(16.0 / CELL) + 4
	var all: Dictionary = sv.get("ways", {})
	var n := 0
	for id: String in all:
		if id != "s":
			var w: Dictionary = all[id]
			var had: Array = w["at"]
			w["at"] = had.filter(func(a: Array) -> bool: return maxi(absi(int(a[0]) - at.x), absi(int(a[1]) - at.y)) > far)
			n += had.size() - (w["at"] as Array).size()
	print("Замок с подземельем: уступили место: ", n)

# мир построен раньше: один раз ищем замку место поближе, если в подземелье ещё никто не начал
func _castles_better(c: CastlesDef) -> bool:
	var k := _keep()
	if not k.enabled or k.near_village <= 0.0 or float(sv.get("keep_near", -1.0)) == k.near_village:
		return false
	var hs: Variant = sv.get("heroes")
	for h: Variant in ((hs as Dictionary).values() if hs is Dictionary else []):
		if h is Dictionary and ((h as Dictionary).get("pois", []) as Array).any(func(q: Variant) -> bool: return String(q).begins_with("kp:")):
			return false
	if poi_done.any(func(q: Variant) -> bool: return String(q).begins_with("kp:")):
		return false
	sv["keep_near"] = k.near_village
	var was := {}
	for p: Dictionary in castles:
		var far := Vector2((p["cell"] as Vector2i) - village_cell).length() * CELL
		if (p["def"] as CastleDef).plan == 0:
			if far <= k.near_village * 1.5:
				return false
			if int(p["k"]) == 0:
				was = p
	var d: CastleDef = was.get("def")
	if d == null:
		for q: CastleDef in _castle_defs():
			if q.enabled and q.plan == 0 and d == null:
				d = q
	if d == null:
		return false
	var i := castles.find(was)
	if i >= 0:
		castles.remove_at(i)
	var p := _castle_first(c, d, _castle_keep_off())
	if p.is_empty():   # мешают находки, загадка или поляна: те, что прямо под замком, уступят место, остальные и все приюты стоят где стояли
		p = _castle_first(c, d, _castle_keep_off(true))
		if not p.is_empty():
			_kp_make_room(p)
	if p.is_empty():
		if i >= 0:
			castles.insert(i, was)
		return false
	p["k"] = 0
	_castle_place(p)
	print("Замок с подземельем переехал ближе к деревне")
	return true

func _castle_form(p: Dictionary) -> CastleMesh:   # считается в фоновом потоке
	if not p.has("kp"):
		return super(p)
	var m := KeepCastle.build(p["def"], p["k"]) as KeepCastle
	p["room"] = m.room
	p["doors_up"] = m.doors_up
	return m

func _keep_spot() -> Vector3:
	return _kp_c["o"] if not _kp_c.is_empty() else Vector3.INF

func _kp_piece(what: String, to: Node3D, at: Transform3D, look: CastleLook = null) -> Node3D:
	var def := CastleDef.new() if _kp_c.is_empty() else _kp_c["def"] as CastleDef
	var n := (look if look != null else _kp_look).node(KeepMesh.piece(def, what))
	for x: String in ["Body", "Shade", "Far", "FarThin"]:
		var o := n.get_node_or_null(x)
		if o != null:
			n.remove_child(o)
			o.free()
	n.transform = at
	to.add_child(n)
	return n

func _kp_thing(icon: String, to: Node3D, at: Vector3, frame: Vector3) -> Node3D:
	var body := IconVox.body(IconVox.icon([icon], {}, null))
	var n := Node3D.new()
	n.position = at
	to.add_child(n)
	if body != null:
		var t := VoxThing.make(body, frame, true, _vs_material(true))
		n.add_child(t)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.5)
	l.light_energy = 0.35
	l.omni_range = 3.5
	l.position = Vector3(0, 0.9, 0)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 30.0
	n.add_child(l)
	return n

func _kp_spark(flame: float, size: float, grow: float, col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/keep_spark.gdshader")
	m.set_shader_parameter("flame", flame)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("grow", grow)
	m.set_shader_parameter("tint", col)
	return m

# огни одной сеткой: места и яркости
func _kp_sparks(to: Node3D, at: Array, mat: ShaderMaterial, far: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis(), at[i]))
		mm.set_instance_custom_data(i, Color(float(i) * 0.37, 1.0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = far * 0.02
	to.add_child(mi)
	return mi

func _kp_act(act: String, pos: Vector3, more := {}) -> Dictionary:
	var it := {"kind": "kp", "act": act, "pos": pos}
	it.merge(more)
	interacts.append(it)
	return it

func _kp_off(act: String) -> void:
	interacts = interacts.filter(func(it: Dictionary) -> bool: return String(it.get("kind", "")) != "kp" or String(it["act"]) != act)
	if String(cur_interact.get("act", "")) == act:
		cur_interact = {}

# ───── НАВЕРХУ: огонёк, ключ, дверь, колодец ─────

func _kp_dress() -> void:
	var root: Node3D = _kp_c["node"]
	var d := _keep()
	var all := Node3D.new()
	all.name = "Keep"
	root.add_child(all)
	var tr := root.global_transform
	interacts = interacts.filter(func(it: Dictionary) -> bool: return String(it.get("kind", "")) != "kp" and not it.has("kp"))
	_kp_top = null
	# дверь вниз: когда отперта — приоткрыта
	var dn := KeepCastle.DOOR
	var open := _kp_has("door")
	var leaf := Node3D.new()
	leaf.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), dn)
	all.add_child(leaf)
	_kp_piece("door", leaf, Transform3D(Basis(Vector3.UP, -1.1 if open else 0.0), Vector3(-0.84, 0, 0)) * Transform3D(Basis(), Vector3(0.84, 0, 0)), _cst_look)
	_kp_act("down", tr * (dn + Vector3(0.35, 1.0, 0)))
	# ключ на башне с лестницей
	if not _kp_has("key") and not open:
		var kp: Vector3 = (_kp_c["tops"] as Array)[0] + Vector3(0, 0.05, 0)
		_kp_parts["key"] = _kp_thing("key", all, kp, Vector3(0.5, 0.55, 0.5))
		_kp_act("key", tr * kp + Vector3(0, 0.7, 0))
	# колодец закрыт решёткой, пока через него не вылезли изнутри
	var w := KeepCastle.WELL
	if not _kp_has("well"):
		_kp_piece("grate", all, Transform3D(Basis(), w + Vector3(0, 0.72, 0)), _cst_look)
	_kp_act("well", tr * (w + Vector3(0, 0.8, 0)))
	# комната под крышей башни
	var room: Vector3 = _kp_c["room"]
	var n := interacts.size()
	if not _kp_has("tower"):
		_spawn_chest(_kp_c["cell"], 2)
		if interacts.size() > n:
			var it: Dictionary = interacts[-1]
			var at := tr * (room + Vector3(1.5, 0, 0.9))
			(it["node"] as Node3D).global_position = at
			it["pos"] = at + Vector3(0, 0.5, 0)
			it["poi"] = "kp:tower"
			it["kp"] = true
			it["weapon"] = true
	var free := _kp_has("glow")
	if d.light > 0.0 or free:
		_kp_top = Node3D.new()
		_kp_top.position = room
		all.add_child(_kp_top)
		var l := OmniLight3D.new()
		l.name = "L"
		l.light_color = d.light_color
		l.omni_range = 9.0
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 140.0
		_kp_top.add_child(l)
		var spots := []
		for a: float in _kp_c["doors_up"]:
			spots.append(CastleMesh._dir(a) * 4.1 + Vector3(0, 1.5, 0))
		var far := _kp_sparks(_kp_top, spots, _kp_spark(0.0, 4.6, 0.03, d.light_color), d.light_dist)
		far.name = "Far"
		far.visibility_range_end = d.light_dist
		if not free:
			var k := _cr_def("m:keep_candle")
			if k != null:
				var lk := CreatureLook.new()
				lk.name = "Who"
				_kp_top.add_child(lk)
				_cr_dress(lk, k)
				lk.build(k, false, 0.0)
			_kp_act("candle", tr * (room + Vector3(0, 0.9, 0)))
	_kp_windows(root, free and d.windows_after)

# все окна этого замка светятся: свой материал, чтобы не задеть такие же замки
func _kp_windows(root: Node3D, on: bool) -> void:
	_kp_glass = null
	if not on:
		return
	for mi: Node in root.get_children():
		if not mi is MeshInstance3D or (mi as MeshInstance3D).mesh == null:
			continue
		var mesh := (mi as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i) as ShaderMaterial
			if m != null and m.shader != null and m.shader.resource_path.ends_with("castle_glass.gdshader"):
				if _kp_glass == null:
					_kp_glass = m.duplicate()
					_kp_glass.set_shader_parameter("all_lit", 1.0)
				(mi as MeshInstance3D).set_surface_override_material(i, _kp_glass)

func _castle_lamp(now := false) -> void:
	super(now)
	if _kp_glass != null and _cst_look != null and _castles_cfg() != null:
		_kp_glass.set_shader_parameter("lamp", maxf(_cst_look._lamp, 0.0) * _castles_cfg().window_light)

# огонёк бродит по комнате: с земли видно, как он проходит мимо проёмов
func _kp_tower_tick(delta: float) -> void:
	if not is_instance_valid(_kp_top):
		return
	var free := _kp_has("glow")
	_kp_way += delta * (0.0 if free else 0.35 + 0.3 * sin(_t * 0.23))
	var at := Vector3.ZERO if free else CastleMesh._dir(_kp_way) * 1.5
	var who := _kp_top.get_node_or_null("Who") as Node3D
	var near := (_kp_top.global_position - player.global_position).length() < 9.0
	if who != null:
		if near:      # гостья рядом: остановился и смотрит
			at = who.position
			var to := _kp_top.global_transform.affine_inverse() * player.global_position - at
			who.rotation.y = lerp_angle(who.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 5.0))
			_kp_way -= delta * (0.35 + 0.3 * sin(_t * 0.23))
		else:
			who.position = at + Vector3(0, absf(sin(_t * 5.0)) * 0.06, 0)
			who.rotation.y = _kp_way + PI * 0.5
	var l := _kp_top.get_node("L") as OmniLight3D
	l.position = at + Vector3(0, 1.4, 0)
	var day := 0.45 + 0.55 * clampf(maxf(_cst_look._lamp if _cst_look != null else 0.0, 0.0), 0.0, 1.0)
	l.light_energy = _keep().light * (2.6 + 0.3 * sin(_t * 7.0) * sin(_t * 3.1))
	var mm := (_kp_top.get_node("Far") as MultiMeshInstance3D).multimesh
	var ways: Array = _kp_c["doors_up"]
	for i in ways.size():
		var k := 0.75 if free else 0.12 + 0.88 * smoothstep(-0.2, 0.95, cos(_kp_way - float(ways[i])))
		mm.set_instance_custom_data(i, Color(float(i) * 0.37, k * day * _keep().light, 0, 0))
	for it: Dictionary in interacts:
		if String(it.get("act", "")) == "candle":
			it["pos"] = _kp_top.to_global(at) + Vector3(0, 0.9, 0)

# ───── ВНИЗ И НАВЕРХ ─────

func _kp_down(at: String) -> void:
	_kp_enter_at = at
	var title := "Подземелье: %s" % _castle_name(_kp_c)
	var c: Vector2i = _kp_c["cell"]
	_enter_cave({"cell": c, "front": _cell_of(_kp_c["gate"]), "loc": {"id": "keep_down", "name": title, "biome": "crypt", "levels": ["keep"],
		"floors": 1, "tier": 0, "keep": true}})
	_title(title, 3.5)
	_say("", 0.1)

func _kp_leave(at: String) -> void:
	_kp_exit = at
	_exit_flash()

func _exit_tunnel_wanted() -> bool:
	return not loc.has("keep") and super()

func _wake_up() -> void:
	_kp_said = loc.has("keep") and _keep().wake_at_castle
	if _kp_said:
		_kp_exit = "gate"
	super()

func _wake_said() -> String:
	return "Тебя убил: %s. Ты у ворот замка." if _kp_said else super()

func _back_to_surface() -> void:
	super()
	_kp_undress()      # решётка колодца, окна — по тому, что сделано внизу
	_kp_place()
	_kp_exit = ""

func _wk_place() -> void:
	super()
	_kp_place()

# герой выходит там, где вышел, а не в деревне
func _kp_place() -> void:
	if _kp_exit == "" or not surface or _kp_c.is_empty() or not is_instance_valid(_kp_c.get("node")):
		return
	var tr := (_kp_c["node"] as Node3D).global_transform
	var at := KeepCastle.DOOR + Vector3(1.5, 0.2, 0)
	var to := Vector3.RIGHT
	match _kp_exit:
		"well":
			at = KeepCastle.WELL + Vector3(1.9, 0.3, 0.6)
		"gate":
			at = tr.affine_inverse() * (_kp_c["gate"] as Vector3) + Vector3(0, 0.6, 3.5)
			to = Vector3.FORWARD
	var p := tr * at
	if _kp_exit == "gate":
		p.y = _surf_raw(p.x, p.z) + 0.2
	player.global_position = p + Vector3(0, 0.95, 0)
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = player.global_position.y
	var w := tr.basis * to
	player.rotation.y = atan2(-w.x, -w.z)
	_orbit_reset()
	start_cell = _cell_of(p)
	_surf_near_now(start_cell)

# ───── ПОДЗЕМЕЛЬЕ ─────

func _build_floor_now() -> void:
	_kp_env(false)
	_hook_drop()
	_kp_fires = []
	_kp_knights = []
	_kp_mobs = {}
	_kp_boss = {}
	_kp_shy = []
	_kp_parts = {}
	_kp_blocks = {}
	await super()

func _build_custom_floor(path: String) -> void:
	if not loc.has("keep"):
		super(path)
		return
	_kp_arrays()
	_kp_build()
	_kp_fill()
	_finish_floor()
	hunt_t = 1.0e9
	cavein_t = 1.0e9
	_kp_env(true)
	var well := _kp_enter_at == "well"
	player.global_position = (KP_WELL if well else KP_UP + Vector3(0, 0, 2.2)) + Vector3(0, 0.95, 0)
	fall_peak = player.global_position.y
	player.rotation.y = 0.0 if well else PI
	_orbit_reset()
	_reveal()

func _kp_arrays() -> void:
	if _kp_mesh == null:
		_kp_mesh = KeepMesh.make(CastleDef.new() if _kp_c.is_empty() else _kp_c["def"])
	var m := _kp_mesh
	theme = _make_theme()
	traps.clear()
	boss_alive = false
	level_boss = false
	level_hunters = false
	Engine.time_scale = 1.0
	var n := MAP_W * MAP_H
	for nm: String in ["grid", "cave_map", "corr_map", "pool_map", "hole_map", "ore_map", "explored"]:
		var a := PackedByteArray()
		a.resize(n)
		set(nm, a)
	floor_h = m.fl.duplicate()
	ceil_h = m.cl.duplicate()
	for a: Variant in [climb_links, climbs, liq_kind, liquid_lvl, waterfalls, decks, ambush_spots, waves, webs, rock_hp, doors, plates, boulders,
			stalactites, weak_floors, bridge_cells, falling_rocks, feats, flights, coll_floor, nomob_cells]:
		a.clear()
	flight_at = m.flight.duplicate(true)
	var cells := 0
	for i in n:
		grid[i] = FLOOR if m.open[i] == 1 else ROCK
		cells += m.open[i]
		if m.open[i] == 1 and m.fl[i] < KeepMesh.WATER_Y - 0.3 and Rect2i(38, 30, 16, 12).has_point(Vector2i(i % MAP_W, i / MAP_W)):
			var c := Vector2i(i % MAP_W, i / MAP_W)
			pool_map[i] = 1
			liq_kind[c] = "вода"
			liquid_lvl[c] = KeepMesh.WATER_Y
	start_cell = _cell_of(KP_UP + Vector3(0, 0, 2.2))
	stairs_cell = Vector2i(-1, -1)
	merchant_cell = Vector2i(-1, -1)
	feats.append({"rect": Rect2i(0, 0, MAP_W, MAP_H), "kind": "hall", "center": start_cell, "cells": cells, "dist": 0, "room": "custom"})
	flow_from = Vector2i(-999, -999)

func _kp_build() -> void:
	var d := _keep()
	var cc := (_castles_cfg() if _castles_cfg() != null else CastlesDef.new()).duplicate() as CastlesDef
	cc.moss = 0.22
	cc.near_m = 400.0
	_kp_look = CastleLook.new(cc)
	var n := _kp_look.node(_kp_mesh)
	n.name = "Dungeon"
	for x: String in ["Far", "FarThin", "Shade"]:
		if n.has_node(x):
			n.get_node(x).free()
	world_root.add_child(n)
	# факелы
	var fire := []
	for q: Array in _kp_mesh.torches:
		var l := OmniLight3D.new()
		l.position = (q[0] as Vector3) + (q[1] as Vector3) * 0.25
		l.light_color = Color(1.0, 0.62, 0.3)
		l.omni_range = 15.0
		l.light_specular = 0.3
		l.light_energy = 3.0 * d.torch_light
		l.distance_fade_enabled = true
		l.distance_fade_begin = 45.0
		l.distance_fade_length = 15.0
		world_root.add_child(l)
		_kp_fires.append([l, 3.0 * d.torch_light, randf() * 9.0])
		fire.append((q[0] as Vector3) + Vector3(0, 0.16, 0))
	_kp_sparks(world_root, fire, _kp_spark(1.0, 0.9, 0.0, Color(1.0, 0.5, 0.18)), 100.0)
	# дневной свет из отдушин
	for q: Array in _kp_mesh.beams:
		if d.day_light <= 0.0:
			break
		var at: Vector3 = q[0]
		var ln: float = q[1]
		var k := float(q[3]) * d.day_light
		var s := SpotLight3D.new()
		s.position = at
		s.rotation.x = -PI * 0.5
		s.spot_range = ln * 1.5
		s.spot_angle = rad_to_deg(atan(float(q[2]) * 1.7 / ln))
		s.spot_attenuation = 0.6
		s.light_color = Color(0.72, 0.84, 1.0)
		s.light_energy = 14.0 * k
		s.shadow_enabled = float(q[2]) > 2.0
		s.distance_fade_enabled = true
		s.distance_fade_begin = 60.0
		s.distance_fade_shadow = 40.0
		world_root.add_child(s)
		var o := OmniLight3D.new()
		o.position = at - Vector3(0, ln - 1.2, 0)
		o.light_color = Color(0.6, 0.75, 1.0)
		o.light_energy = 1.6 * k
		o.omni_range = ln * 1.1 + 3.0
		o.distance_fade_enabled = true
		o.distance_fade_begin = 60.0
		world_root.add_child(o)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.4
		cm.bottom_radius = q[2]
		cm.height = ln
		cm.cap_top = false
		cm.cap_bottom = false
		cm.radial_segments = 32
		var bm := ShaderMaterial.new()
		bm.shader = load("res://shaders/keep_beam.gdshader")
		bm.set_shader_parameter("power", k)
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = bm
		mi.position = at - Vector3(0, ln * 0.5, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(mi)
	# вода
	var pm := PlaneMesh.new()
	pm.size = Vector2(32.0, 24.0)
	pm.subdivide_width = 31
	pm.subdivide_depth = 23
	var wm := MeshInstance3D.new()
	wm.mesh = pm
	var wt := _liquid_mat("вода").duplicate() as ShaderMaterial      # чёрная стоячая вода, не озёрная синева
	wt.set_shader_parameter("col", Color(0.035, 0.085, 0.1))
	wt.set_shader_parameter("glow", 0.0)
	wt.set_shader_parameter("alpha", 0.8)
	_liquid_mats.append(wt)      # волны двигает общий _liquid_tick
	wm.material_override = wt
	wm.position = Vector3(92.0, KeepMesh.WATER_Y, 72.0)
	wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(wm)
	_kp_water = wm

# твёрдая створка: пока закрыта, сквозь эти клетки не ходят и не видят
func _kp_block(nm: String, at: Vector3, size: Vector3, cells: Array, yaw := 0.0) -> void:
	var b := _static_box(at + Vector3(0, size.y * 0.5, 0), size)
	b.rotation.y = yaw
	_kp_blocks[nm] = [b, cells]
	for c: Vector2i in cells:
		nomob_cells[c] = true

func _kp_open(nm: String, how := Vector3.UP, slow := 1.6) -> void:
	if not _kp_blocks.has(nm):
		return
	var q: Array = _kp_blocks[nm]
	_kp_blocks.erase(nm)
	for c: Vector2i in q[1]:
		nomob_cells.erase(c)
	flow_from = Vector2i(-999, -999)
	(q[0] as Node).queue_free()
	var n: Node3D = _kp_parts.get(nm)
	if is_instance_valid(n):
		var tw := n.create_tween()
		tw.tween_property(n, "position", n.position + how, slow).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(n.queue_free)
	Audio.play("tower_off", player.global_position, -4.0)

func _kp_fill() -> void:
	var d := _keep()
	# двери наверх
	_kp_piece("door", world_root, Transform3D(Basis(), KP_UP))
	_kp_act("up", KP_UP + Vector3(0, 1.0, 0.4))
	_kp_act("up_well", KP_WELL + Vector3(0, 1.0, 0.8))
	# решётка первого яруса, заперта на ключ
	if not _kp_has("gate"):
		_kp_parts["gate1"] = _kp_piece("gate1", world_root, Transform3D(Basis(), KP_GATE1))
		_kp_block("gate1", KP_GATE1, Vector3(6.0, 4.4, 0.2), [Vector2i(29, 26), Vector2i(30, 26), Vector2i(31, 26)])
		_kp_act("gate", KP_GATE1 + Vector3(0, 1.0, -0.3))
	if not _kp_has("arms") and not _kp_has("gate"):
		_kp_parts["arms"] = _kp_thing("key", world_root, KP_ARMS, Vector3(0.5, 0.55, 0.5))
		_kp_act("arms", KP_ARMS + Vector3(0, 0.2, 0))
	# решётка второго яруса и рычаг на островке
	var lv := _kp_piece("lever", world_root, Transform3D(Basis(), KP_LEVER))
	var rod := _kp_piece("rod", lv, Transform3D(Basis(Vector3.RIGHT, 0.6 if _kp_has("lever") else -0.6), Vector3(0, 0.4, 0)))
	_kp_parts["rod"] = rod
	if not _kp_has("lever"):
		_kp_parts["gate2"] = _kp_piece("gate2", world_root, Transform3D(Basis(Vector3.UP, PI * 0.5), KP_GATE2))
		_kp_block("gate2", KP_GATE2, Vector3(0.2, 4.0, 4.0), [Vector2i(54, 35), Vector2i(54, 36)])
		_kp_act("lever", KP_LEVER + Vector3(0, 1.0, 0))
		_kp_act("gate2", KP_GATE2 + Vector3(-0.3, 1.0, 0))
	# камеры
	for i in _kp_mesh.paths.size():
		var p: Vector3 = _kp_mesh.paths[i]
		var nm := "bars%d" % i
		var z := 0.0 if p.z < 74.0 else -0.0
		_kp_parts[nm] = _kp_piece("bars", world_root, Transform3D(Basis(), p + Vector3(0, 0, z)))
		_kp_block(nm, p, Vector3(2.0, 2.7, 0.2), [Vector2i(int(p.x / CELL), 35 if p.z < 74.0 else 38)])
		_kp_act(nm, p + Vector3(0, 1.0, 0.0), {"bars": true})
	# тайный ход из погреба
	var cr: Vector2i = KeepMesh.CRACKS[0]
	var cp := _cc(cr)
	if not _kp_has("crack"):
		grid[_idx(cr.x, cr.y)] = CRACK
		var b := _static_box(cp + Vector3(0, 1.5, 0), Vector3(CELL, 3.0, CELL))
		crack_nodes[cr] = b
		_kp_piece("crack", b, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.75, -1.5, 0)))
	# сундуки
	for q: Array in [["c1", Vector2i(7, 20), 1], ["c2", Vector2i(16, 40), 1], ["c3", Vector2i(46, 41), 2]]:
		if _kp_has(q[0]):
			continue
		var n := interacts.size()
		_spawn_chest(q[1], q[2])
		if interacts.size() > n:
			interacts[-1]["poi"] = "kp:" + String(q[0])
			if q[0] == "c1":
				interacts[-1]["weapon"] = true
	# крюк
	_kp_hook_put()
	_kp_mobs_put(d)

func _kp_hook_put() -> void:
	if _hook_have() or is_instance_valid(_kp_parts.get("hook")):
		return
	_kp_parts["hook"] = _kp_thing("hook", world_root, KP_HOOK, Vector3(0.9, 0.9, 0.9))
	_kp_act("hook", KP_HOOK + Vector3(0, -0.1, 0))

func _kp_mob(id: String, at: Vector3, key := "") -> Dictionary:
	if not Game.enemy_defs.has(id) or (key != "" and _kp_has(key)):
		return {}
	var e := _spawn_enemy(at, id, _keep().level)
	if e.is_empty():
		return e
	(e["node"] as Node3D).global_position = at
	e["gy"] = at.y
	e["home"] = at
	e["wander"] = at
	var ed: EnemyDef = Game.enemy_defs[id]
	e["h"] = ed.model_height      # попадания — по росту модели
	e["rad"] = clampf(ed.model_height * 0.24, 0.3, 1.0)
	if key != "":
		_kp_mobs[key] = e
	return e

func _kp_mobs_put(d: KeepDef) -> void:
	if d.knights:
		for i in KeepMesh.ALIVE.size():
			var q: Vector2i = KeepMesh.NICHES[KeepMesh.ALIVE[i]]
			var e := _kp_mob("keep_knight", _cc(q), "kn%d" % i)
			if e.is_empty():
				# побеждён: ниша пустая
				continue
			e["dormant"] = true
			var st := _kp_piece("statue", e["node"], Transform3D(Basis(Vector3.UP, PI * 0.5 if q.x < 30 else -PI * 0.5), Vector3.ZERO))
			if e.has("m3d_h"):
				(e["m3d_h"] as Node3D).visible = false
			_kp_knights.append({"e": e, "node": st, "way": 0.0})
	var spots := [Vector3(35.0, 0.0, 44.0), Vector3(41.0, -6.0, 67.0), Vector3(64.0, -6.0, 74.0), Vector3(98.0, -14.0, 98.0), Vector3(16.0, 0.0, 45.0), Vector3(80.0, 0.0, 47.0)]
	for i in mini(d.candles, spots.size()):
		var e := _kp_mob("keep_candle", spots[i])
		if e.is_empty():
			continue
		_kp_shy.append(e)
		var l := OmniLight3D.new()
		l.light_color = d.light_color
		l.light_energy = 0.5
		l.omni_range = 7.0
		l.position = Vector3(0, 1.9, 0)
		(e["node"] as Node3D).add_child(l)
	for i in d.mires:
		var e := _kp_mob("keep_mire", [Vector3(84.0, -9.5, 78.5), Vector3(101.0, -9.5, 79.0), Vector3(96.0, -9.5, 66.0)][i])
		if not e.is_empty():
			_kp_shy.append(e)
	if d.giant:
		_kp_boss = _kp_mob("keep_giant", KP_GIANT, "boss")
		if not _kp_boss.is_empty():
			_kp_boss["dormant"] = true
			_kp_boss["sleeper"] = true
			_kp_eyes(false)

func _kp_eyes(on: bool) -> void:
	if not _kp_boss.has("m3d_h"):
		return
	for n: Node in (_kp_boss["m3d_h"] as Node3D).get_children():
		if n is MeshInstance3D and _eye_mats.values().has((n as MeshInstance3D).material_override):
			(n as Node3D).visible = on

func _wake(e: Dictionary) -> void:
	super(e)
	if _kp_in() and is_same(e, _kp_boss):
		_kp_eyes(true)
		shake = maxf(shake, 0.5)
		Audio.play("land_hard", (e["node"] as Node3D).global_position)

# воздух подземелья: холодный полумрак, тёплые огни
func _kp_env(on: bool) -> void:
	if env == null:
		return
	var keys := ["background_mode", "background_color", "ambient_light_source", "ambient_light_color", "ambient_light_energy", "tonemap_mode", "glow_enabled",
		"glow_intensity", "fog_enabled", "fog_mode", "fog_density", "fog_light_color", "fog_light_energy", "fog_sky_affect", "volumetric_fog_enabled"]
	if not on:
		for k: String in _kp_env_was:
			if k == "base_fog":
				base_fog = _kp_env_was[k]
			elif k == "lantern":
				lantern_energy = _kp_env_was[k]
			else:
				env.set(k, _kp_env_was[k])
		_kp_env_was = {}
		return
	if _kp_env_was.is_empty():
		for k: String in keys:
			_kp_env_was[k] = env.get(k)
		_kp_env_was["base_fog"] = base_fog
		_kp_env_was["lantern"] = lantern_energy
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.012, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.5, 0.68)
	env.ambient_light_energy = 0.62 * _keep().dim_light
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.012
	env.fog_light_color = Color(0.09, 0.12, 0.18)
	env.fog_light_energy = 1.0
	env.volumetric_fog_enabled = false
	base_fog = 0.012
	lantern_energy *= 0.35
	RenderingServer.global_shader_parameter_set("far_fog", Vector4(900, 1350, 1.0, 1.0))
	RenderingServer.global_shader_parameter_set("far_low", Vector2.ZERO)

func _dig(pos: Vector3, radius: float) -> bool:
	return false if _kp_in() else super(pos, radius)

func _break_crack(c: Vector2i) -> void:
	if not _kp_in():
		super(c)
		return
	if not crack_nodes.has(c):
		return
	var b: Node3D = crack_nodes[c]
	crack_nodes.erase(c)
	grid[_idx(c.x, c.y)] = FLOOR
	b.queue_free()
	_burst(_cc(c) + Vector3(0.8, 1.3, 0), Color(0.5, 0.5, 0.52), 40, 5.0)
	shake = maxf(shake, 0.4)
	Audio.play("explosion", _cc(c), -8.0)
	_poi_opened("kp:crack")
	_say("За стеной проход!", 2.0)
	flow_from = Vector2i(-999, -999)

func _kp_ripple(p: Vector3) -> void:
	if _kp_in():
		p.y = KeepMesh.WATER_Y
	_burst(p, Color(0.75, 0.88, 0.92), 5, 1.4)

# ───── НАЖАТЬ E ─────

func _interact_text(it: Dictionary) -> String:
	if String(it.get("kind", "")) != "kp":
		return super(it)
	match String(it["act"]):
		"down":
			return "[E] Спуститься в подземелье" if _kp_has("door") else ("[E] Отпереть дверь" if _kp_has("key") else "Заперто. Ключ блестит наверху, на башне с лестницей")
		"well": return "[E] Спуститься в колодец" if _kp_has("well") else "Решётка закрыта изнутри"
		"key", "arms": return "[E] Взять ключ"
		"candle": return "[E] Протянуть руку"
		"up": return "[E] Подняться в замок"
		"up_well": return "[E] Вылезти из колодца"
		"gate": return "[E] Отпереть решётку" if _kp_has("arms") else "Заперто. Нужен ключ"
		"gate2": return "Решётка. Замка нет, цепь уходит под воду"
		"lever": return "[E] Потянуть рычаг"
		"hook": return "[E] Взять крюк"
	return "[E] Отодвинуть засов" if it.has("bars") else ""

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "kp":
		super()
		return
	var it := cur_interact
	var act := String(it["act"])
	var at: Vector3 = it["pos"]
	match act:
		"down":
			if _kp_has("door"):
				_kp_down("door")
			elif _kp_has("key"):
				_poi_opened("kp:door")
				Audio.play("door", at)
				_kp_undress()
				_say("Дверь открыта. Снизу тянет холодом", 2.5)
		"well":
			if _kp_has("well"):
				_kp_down("well")
		"key", "arms":
			_poi_opened("kp:" + act)
			_kp_take(act, at)
			_say("Ключ от подвала замка" if act == "key" else "Ключ от решётки", 2.5)
			if act == "arms":
				_kp_knights_up()
		"candle":
			_kp_befriend(at)
		"up":
			_kp_leave("door")
		"up_well":
			_poi_opened("kp:well")
			_kp_leave("well")
		"gate":
			if _kp_has("arms"):
				_poi_opened("kp:gate")
				_kp_off("gate")
				_kp_open("gate1", Vector3(0, 4.2, 0))
		"lever":
			_poi_opened("kp:lever")
			_kp_off("lever")
			_kp_off("gate2")
			var rod: Node3D = _kp_parts["rod"]
			rod.create_tween().tween_property(rod, "rotation:x", 0.6, 0.5)
			_kp_open("gate2", Vector3(0, 3.9, 0), 2.4)
			shake = maxf(shake, 0.2)
			_say("Где-то загремела цепь", 2.0)
		"hook":
			if not _add_to_inv(_make_hook()):
				_say("Рюкзак полон", 1.5)
				return
			_poi_opened("kp:hook")
			_kp_take(act, at)
			_recalc()
			_title("Крюк-кошка", 3.0)
			_say("Возьми в руку, зажми левую кнопку, прицелься в камень и отпусти. Подтянет, куда попадёшь", 7.0)
			if not _kp_boss.is_empty() and bool(_kp_boss.get("dormant", false)):
				_wake(_kp_boss)      # в зале за спиной загорелись глаза
		_:
			if it.has("bars"):
				_kp_off(act)
				_kp_open(act, Vector3(1.7, 0, 0) if at.z > 74.0 else Vector3(-1.7, 0, 0), 0.7)

func _kp_take(act: String, at: Vector3) -> void:
	Audio.play("pickup", at)
	_burst(at + Vector3(0, 0.3, 0), Color(1.0, 0.85, 0.4), 12, 2.5)
	if is_instance_valid(_kp_parts.get(act)):
		(_kp_parts[act] as Node).queue_free()
	_kp_parts.erase(act)
	_kp_off(act)

# переодеть замок: следующий шаг игры поставит всё заново
func _kp_undress() -> void:
	if not _kp_c.is_empty() and is_instance_valid(_kp_c.get("node")):
		var o := (_kp_c["node"] as Node).get_node_or_null("Keep")
		if o != null:
			(_kp_c["node"] as Node).remove_child(o)
			o.queue_free()
	cur_interact = {}

func _kp_befriend(at: Vector3) -> void:
	var k := _cr_def("m:keep_candle")
	if k == null or _kp_has("glow"):
		return
	_poi_opened("kp:glow")
	_cr_root_make()
	var c := _cr_add(k, at, false, Vector2i(-999, -999))
	(c["node"] as Node3D).global_position = at - Vector3(0, 0.9, 0)
	_kp_undress()
	_cr_befriend(c)

# ───── КАЖДЫЙ ШАГ ─────

func _rope_tick(delta: float) -> void:
	super(delta)
	_kp_hot(delta)
	if surface:
		if not _kp_c.is_empty() and is_instance_valid(_kp_c.get("node")) and _kp_c.has("room") and world_on:
			if not (_kp_c["node"] as Node).has_node("Keep"):
				_kp_dress()
			_kp_tower_tick(delta)
		return
	if not _kp_in():
		return
	var p := player.global_position
	for q: Array in _kp_fires:
		var l: OmniLight3D = q[0]
		if l.global_position.distance_squared_to(p) < 1600.0:
			var t := _t + float(q[2])
			l.light_energy = float(q[1]) * (0.94 + 0.05 * sin(t * 9.0) + 0.05 * sin(t * 5.3 + 1.0) * sin(t * 13.0))
	for nm: String in ["hook", "arms"]:
		if is_instance_valid(_kp_parts.get(nm)):
			(_kp_parts[nm] as Node3D).rotation.y += delta * 0.8
	for key: String in _kp_mobs.keys():
		var e: Dictionary = _kp_mobs[key]
		if float(e["hp"]) <= 0.0:
			_poi_opened("kp:" + key)
			_kp_mobs.erase(key)
			if key == "boss":
				_drop_item(KP_GIANT if not is_instance_valid(e["node"]) else (e["node"] as Node3D).global_position, _make_weapon_unlike(_weapon(), 2))
	# рыцари сходят с мест, когда герой прошёл мимо
	if p.z > 40.0 and p.y > -2.0:
		_kp_knights_up()
	_kp_knights_tick(delta)
	# свечник замечает героя вблизи, тинник — как только герой вошёл в воду
	for e: Dictionary in _kp_shy:
		if bool(e["aggro"]) or not is_instance_valid(e["node"]):
			continue
		var to := (e["node"] as Node3D).global_position - p
		if absf(to.y) < 3.0 and (_in_water(_cell_of(p)) if e["kind"] == "keep_mire" else to.length() < 9.0):
			e["aggro"] = true
	if not _kp_boss.is_empty() and bool(_kp_boss.get("dormant", false)) and is_instance_valid(_kp_boss["node"]):
		var g: Node3D = _kp_boss["node"]
		if g.global_position.distance_to(p) < (3.0 if sneaking else 8.0):
			_wake(_kp_boss)

func _kp_knights_up() -> void:
	for q: Dictionary in _kp_knights:
		var e: Dictionary = q["e"]
		if bool(e.get("dormant", false)) and is_instance_valid(e["node"]) and not EnemyHandle.new(self, e).hero_looks():
			e["dormant"] = false
			e["aggro"] = true

# статуя поворачивается и идёт, только пока на неё не смотрят; слышно, как камень скребёт по камню
func _kp_knights_tick(delta: float) -> void:
	for q: Dictionary in _kp_knights:
		var e: Dictionary = q["e"]
		if not is_instance_valid(e["node"]) or not is_instance_valid(q["node"]):
			continue
		var n := e["node"] as Node3D
		if e.has("m3d_h"):
			(e["m3d_h"] as Node3D).visible = false
		if bool(e.get("dormant", false)):
			continue
		var st: Node3D = q["node"]
		var hit := String(e.get("state", "")) == "windup"
		st.rotation.x = lerp_angle(st.rotation.x, -0.22 if hit else 0.0, minf(1.0, delta * 9.0))
		var was: Vector3 = q.get("at", n.global_position)
		q["at"] = n.global_position
		if hit or not bool((e.get("mem", {}) as Dictionary).get("seen", false)):
			var to := player.global_position - n.global_position
			st.rotation.y = lerp_angle(st.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 8.0))
		q["way"] = float(q["way"]) + was.distance_to(n.global_position)
		if float(q["way"]) > 1.4:
			q["way"] = 0.0
			Audio.play("block", n.global_position, -10.0)

func _kp_hot(delta: float) -> void:
	_kp_t += delta
	if _kp_t < 1.0:
		return
	_kp_t = 0.0
	if not OS.has_feature("editor") or not FileAccess.file_exists(KP_FILE):
		return
	var md := FileAccess.get_md5(KP_FILE)
	if _kp_md != "" and md != _kp_md:
		var on := _keep().enabled
		var nd := Game.reread(KP_FILE) as KeepDef
		if nd != null:
			_kp_d = nd
			if surface and nd.enabled != on and not castles.is_empty():
				interacts = interacts.filter(func(it: Dictionary) -> bool: return String(it.get("kind", "")) != "kp" and not it.has("kp"))
				_castles_make(castles)
			elif surface:
				_kp_undress()
			elif _kp_in():
				_kp_env(false)
				_kp_env(true)
			_log("Замок с подземельем обновлён", Color(0.7, 0.9, 1.0))
	_kp_md = md

# ───── КРЮК-КОШКА ─────
# Зажал левую кнопку (или R) — прицел: зелёный, если долетит. Отпустил — крюк летит, цепляется за камень и подтягивает.
# Над местом есть уступ — герой встаёт на него; стена гладкая — висит и может бросить ещё раз.

var _hk := {}                 # {do: fly|pull|up|hang, to, n, t, ledge}
var _hook_hold := false
var _hook_stop := false
var _hook_reach := false      # под прицелом камень, до которого долетит
var _hook_line: MeshInstance3D
var _hook_node: Node3D

func _make_hook() -> Dictionary:
	return {"slot": "hook", "name": "Крюк-кошка", "rarity": 2, "icon": "hook", "ov": {}, "value": 0, "keep": true}

func _hook_have() -> bool:
	return inv.any(func(it: Dictionary) -> bool: return not it.is_empty() and String(it["slot"]) == "hook")

func _item_desc(it: Dictionary) -> String:
	if String(it.get("slot", "")) == "hook":
		return "Крюк-кошка — возьми в руку, зажми левую кнопку, прицелься в камень и отпусти: подтянет туда. Достаёт на %d м. На стене висишь: пробел — отпустить, или бросай дальше." % roundi(_keep().hook_range)
	return super(it)

func _hook_on() -> bool:
	return not surface or _keep().hook_outside

func _aim_what() -> String:
	var it: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	if not it.is_empty() and String(it["slot"]) == "hook":
		return "hook" if _hook_on() else ""
	return super()

func _aim_tick(delta: float, lmb: bool, rmb: bool, f: bool) -> bool:
	var mine := _aim_free() and _aim_what() == "hook" and not riding
	var held := lmb or (mine and _throw_key())
	if not mine:
		_hook_hold = false
		return super(delta, lmb, rmb, f)
	if f:
		_hook_stop = held
		_hook_hold = false
	elif held and not _hook_stop and attack_cd <= 0.0:
		_hook_hold = true
	var shot := _hook_hold and not held
	if not held:
		_hook_stop = false
		_hook_hold = false
	var keep := aim_keep
	aim_keep = keep or _hook_hold
	var out := super(delta, lmb, rmb, f)
	if _hook_hold or shot:
		aim_keep = keep
	if shot:
		_hook_shoot()
	return out

func _attack() -> void:
	var it: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	if not it.is_empty() and String(it["slot"]) == "hook":
		return
	super()

func _hook_ray() -> Dictionary:
	var a := _eye()
	var to := _aim_point() if _orbit_on() and not _lock_valid() else a + _aim_dir() * 60.0
	return _rope_ray(a, a + (to - a).normalized() * _keep().hook_range)

func _hook_shoot() -> void:
	var d := _keep()
	if stamina < d.hook_cost * 0.5:
		_popup(player.global_position + Vector3(0, 0.8, 0), "нет сил", Color(1.0, 0.9, 0.4))
		return
	attack_cd = maxf(attack_cd, 0.35)
	swing_t = maxf(swing_t, 0.35)
	Audio.play("rope_throw", player.global_position)
	var hit := _hook_ray()
	if hit.is_empty() or hit["collider"] is CharacterBody3D or hit["collider"] is RigidBody3D:
		_say("Не достаёт", 1.0)
		return
	stamina = maxf(0.0, stamina - d.hook_cost)
	var p: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	var hung: bool = not _hk.is_empty() and _hk["do"] == "hang"
	_hk = {"do": "fly", "at": p, "n": n, "t": 0.0, "hung": hung, "from": player.global_position, "slow": 0.0}
	_hk.merge(_hook_plan(p, n))
	_hook_show()

# куда встанет герой: на пол, на уступ над крюком или повиснет у стены
func _hook_plan(p: Vector3, n: Vector3) -> Dictionary:
	if n.y > 0.6:
		return {"to": p + Vector3(0, 0.98, 0), "ledge": Vector3.INF}
	if n.y < -0.3:
		var over := _hook_over(p)
		if not over.is_empty() or n.y < -0.6:
			return over if not over.is_empty() else {"to": p + Vector3(0, -1.35, 0), "ledge": Vector3.INF}
	var w := Vector3(n.x, 0, n.z).normalized()
	var to := p + w * 0.55
	for k: Vector2 in [Vector2(0.35, 2.7), Vector2(0.7, 2.7), Vector2(1.2, 3.2), Vector2(1.8, 3.2)]:      # край скалы бывает покатый: ровное место дальше
		var top := p - w * k.x + Vector3(0, k.y, 0)
		var dn := _rope_ray(top, top + Vector3.DOWN * (k.y + 0.05))
		if dn.is_empty() or (dn["normal"] as Vector3).y < 0.62 or (dn["position"] as Vector3).y < p.y - 0.05:
			continue
		var at: Vector3 = dn["position"]
		# встанет ли в рост и нет ли козырька над краем
		if _rope_ray(at + Vector3(0, 0.15, 0), at + Vector3(0, 1.75, 0)).is_empty() and _rope_ray(p + w * 0.45, Vector3(p.x + w.x * 0.45, at.y + 1.0, p.z + w.z * 0.45)).is_empty():
			return {"to": to, "ledge": at + Vector3(0, 0.98, 0)}
	return {"to": to, "ledge": Vector3.INF}

# крюк снизу вцепился в балкон или козырёк: идём от него к герою до края и смотрим, есть ли сверху пол
func _hook_over(p: Vector3) -> Dictionary:
	var w := player.global_position - p
	w.y = 0.0
	w = w.normalized()
	for i in range(1, 9):
		var q := p + w * (0.3 * i + 0.45) + Vector3(0, -0.6, 0)
		if not _rope_ray(q, q + Vector3(0, 4.0, 0)).is_empty():
			continue
		var top := p + w * (0.3 * i - 0.5) + Vector3(0, 3.2, 0)
		var dn := _rope_ray(top, top + Vector3.DOWN * 3.2)
		if dn.is_empty() or (dn["normal"] as Vector3).y < 0.7:
			return {}
		var at: Vector3 = dn["position"]
		if not _rope_ray(at + Vector3(0, 0.15, 0), at + Vector3(0, 1.75, 0)).is_empty():
			return {}
		return {"to": Vector3(q.x, at.y - 0.6, q.z), "ledge": at + Vector3(0, 0.98, 0)}
	return {}

func _hook_show() -> void:
	if not is_instance_valid(_hook_line):
		_hook_line = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.022
		c.bottom_radius = 0.022
		c.height = 1.0
		c.radial_segments = 6
		c.rings = 1
		_hook_line.mesh = c
		_hook_line.material_override = _mat(Color(0.62, 0.5, 0.33))
		_hook_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(_hook_line)
		_hook_node = Node3D.new()
		var body := IconVox.body(IconVox.icon(["hook"], {}, null))
		if body != null:
			_hook_node.add_child(VoxThing.make(body, Vector3(0.45, 0.45, 0.45), false, _vs_material(true)))
		world_root.add_child(_hook_node)
	_hook_draw(0.0)

func _hook_draw(k: float) -> void:
	if not is_instance_valid(_hook_line):
		return
	var a := _hand_at("hand.R")
	if a == Vector3.INF:
		a = player.global_position + Vector3(0, 0.4, 0)
	var b := a.lerp(_hk["at"], k)
	var d := b - a
	var ln := maxf(0.05, d.length())
	var y := d / ln if d.length() > 0.05 else Vector3.UP
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	_hook_line.global_transform = Transform3D(Basis(x, y * ln, x.cross(y)), (a + b) * 0.5)
	_hook_node.global_transform = Transform3D(Basis(x, y, x.cross(y)), b)

func _hook_drop() -> void:
	_hk = {}
	for n: Variant in [_hook_line, _hook_node]:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_hook_line = null
	_hook_node = null

# true — этот шаг героем распоряжается крюк
func _rope_move(move_in: Vector2, delta: float) -> bool:
	if _hk.is_empty():
		return super(move_in, delta)
	var d := _keep()
	if player_hp <= 0.0 or driving or riding or rope_on:
		_hook_drop()
		return super(move_in, delta)
	_hk["t"] = float(_hk["t"]) + delta
	var p := player.global_position
	var at: Vector3 = _hk["at"]
	match String(_hk["do"]):
		"fly":
			var k := float(_hk["t"]) * 48.0 / maxf(1.0, p.distance_to(at))
			_hook_draw(minf(k, 1.0))
			if k >= 1.0:
				_hk["do"] = "pull"
				_hk["t"] = 0.0
				Audio.play("rope_hook", at)
				_burst(at, Color(0.8, 0.8, 0.75), 6, 2.5)
			elif not _hk["hung"]:
				return false      # пока крюк летит, герой идёт или падает сам
		"pull":
			var to: Vector3 = _hk["to"]
			var way := to - p
			var v := d.hook_speed * clampf(float(_hk["t"]) * 5.0 + 0.25, 0.0, 1.0)
			var step := minf(way.length(), v * delta)
			player.velocity = way.normalized() * step / delta
			player.move_and_slide()
			var went := p.distance_to(player.global_position)
			_hk["slow"] = float(_hk["slow"]) + delta if went < step * 0.35 and way.length() > 0.12 else 0.0
			_hook_draw(1.0)
			if way.length() <= maxf(0.12, v * delta) or float(_hk["slow"]) > 0.25:
				var near := player.global_position.distance_to(to) < 1.7
				_hk["t"] = 0.0
				if _hk["ledge"] != Vector3.INF and near:
					_hk["do"] = "up"
					_hk["from"] = player.global_position
				elif near and (_hk["n"] as Vector3).y < 0.6:
					_hk["do"] = "hang"
					_say("Пробел — отпустить. Или бросай крюк дальше", 2.0)
				else:
					_hook_free(Vector3.ZERO)
		"up":
			var k := clampf(float(_hk["t"]) / 0.4, 0.0, 1.0)
			var a: Vector3 = _hk["from"]
			var b: Vector3 = _hk["ledge"]
			var q := a.lerp(b, smoothstep(0.4, 1.0, k))      # сначала вверх, потом вперёд
			q.y = lerpf(a.y, b.y, smoothstep(0.0, 0.65, k))
			player.global_position = q
			player.velocity = Vector3.ZERO
			if k >= 1.0:
				_hook_free(Vector3.ZERO)
		"hang":
			player.velocity = Vector3.ZERO
			_hook_draw(1.0)
			if jump_buf > 0.0 or (d.hook_hang > 0.0 and float(_hk["t"]) > d.hook_hang):
				jump_buf = 0.0
				var w: Vector3 = _hk["n"]
				_hook_free(Vector3(w.x, 0, w.z) * 2.5)
	vel_y = 0.0
	fall_peak = player.global_position.y
	jump_buf = maxf(0.0, jump_buf - delta)
	return true

func _hook_free(push: Vector3) -> void:
	knock = push
	_hook_drop()

func _aim_frame(delta: float) -> void:
	super(delta)
	if aim_kind == "hook" and aim_k > 0.0:
		var hit := _hook_ray()
		_hook_reach = not hit.is_empty() and not hit["collider"] is CharacterBody3D and not hit["collider"] is RigidBody3D

func _aim_draw() -> void:
	if aim_kind != "hook":
		super()
		return
	var c := _aim_cv.size * 0.5
	if _lock_valid():
		c = cam.unproject_position(_lock_point()) * _aim_cv.size / get_viewport().get_visible_rect().size
	var col := Color(0.55, 1.0, 0.6, aim_k) if _hook_reach else Color(1, 1, 1, 0.45 * aim_k)
	var r := _phys().cross_size * (1.1 if _hook_reach else 1.6)
	for k in 2:
		var cc := Color(0, 0, 0, 0.35 * aim_k) if k == 0 else col
		var w := 4.0 if k == 0 else 2.0
		_aim_cv.draw_arc(c, r, 0.0, TAU, 32, cc, w, true)
		for q in 3:
			var v := Vector2.from_angle(-PI * 0.5 + TAU * float(q) / 3.0)
			_aim_cv.draw_line(c + v * r, c + v * (r + 7.0), cc, w, true)
		_aim_cv.draw_circle(c, 3.0 if k == 0 else 1.8, cc)

func _aim_pose(model: Node) -> void:
	super(model)
	if aim_kind == "hook":
		model.set("aim_kind", 3)

func _aim_grip(mi: MeshInstance3D, hand: Node3D, fit: Transform3D, size: float, mirror: bool, bow: bool) -> void:
	if aim_kind != "hook":
		super(mi, hand, fit, size, mirror, bow)

func _wk_out() -> void:
	super()
	_hook_drop()
