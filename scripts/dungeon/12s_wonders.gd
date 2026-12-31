extends "res://scripts/dungeon/12r_keep.gd"
# ЧУДЕСА: вещи, которые меняют, как играешь. Здесь — какие есть, где лежат, луч над ними, слухи у жителей, строка в сумке.
# Что каждое умеет — 12s2_wonder_powers.gd. Общие настройки — config/wonders.tres (WondersDef), вещи — config/wonders/*.tres (WonderDef).
# Чудо не предмет рюкзака: его не надевают, не продают и не теряют. Найденные помнит герой (ключ "wonders"), во всех мирах.
# Одни лежат на своём месте с начала (озеро, гора, заправка, замок), другие появляются там, где что-то сделано: огонёк пойман,
# песня спета, хозяин поляны побеждён… Где появилось, помнит мир: poi_done "wd:<имя>:<x>:<y>", о чём рассказали — "wdr:<имя>:<житель>".

const WD_FILE := "res://config/wonders.tres"
const WD_DIR := "res://config/wonders/"
enum { WD_LAKE, WD_PEAK, WD_FUEL, WD_CASTLE, WD_WISP, WD_SONG, WD_GLADE, WD_FREED, WD_SHROOM, WD_FIELD }
const WD_TOLD := 3              # о стольких ненайденных рассказывают; дальше — когда хоть одно найдётся

var wonders := {}               # имя файла → true
var wd_sleep := {}              # выключенные нажатием в сумке
var _wd_c: WondersDef
var _wd_list: Array = []        # [имя, WonderDef] по порядку файлов
var _wd_md := {}
var _wd_spots := {}             # имя → где лежит с начала
var _wd_put := {}               # имя → {node, it, pos}
var _wd_t := 0.0

func _wdc() -> WondersDef:
	if _wd_c == null:
		_wd_c = load(WD_FILE) as WondersDef if ResourceLoader.exists(WD_FILE) else null
		if _wd_c == null:
			_wd_c = WondersDef.new()
			_wd_c.enabled = false
	return _wd_c

func _wd_defs() -> Array:
	if _wd_list.is_empty():
		for d: Resource in _dir_res(WD_DIR):
			if d is WonderDef:
				_wd_list.append([d.resource_path.get_file().get_basename(), d])
	return _wd_list

func _wd_def(id: String) -> WonderDef:
	for e: Array in _wd_defs():
		if e[0] == id:
			return e[1]
	return null

func _wd_has(id: String) -> bool:
	return wonders.has(id) or _wdc().start_all

func _wd_awake(id: String) -> bool:
	return _wd_has(id) and not wd_sleep.has(id)

# чудо с таким умением, если оно есть у героя и не спит; иначе null
func _wd_pow(power: String) -> WonderDef:
	if not _wdc().enabled:
		return null
	var out: WonderDef = null
	for e: Array in _wd_defs():
		var d: WonderDef = e[1]
		if d.enabled and d.power() == power and _wd_awake(e[0]):
			out = d
	return out

# лежат ли чудеса на своих местах; иначе они попадаются в сундуках и у врагов (12s3_loot.gd)
func _wd_placed() -> bool:
	return _wdc().enabled and _wdc().way != 3 and (_wdc().way != 1 or not _lt_on())

func _wd_mine() -> Array:
	return _wd_defs().filter(func(e: Array) -> bool: return (e[1] as WonderDef).enabled and _wd_has(e[0])) if _wdc().enabled else []

# ───── СОХРАНЕНИЕ ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["wonders"] = {"have": wonders.keys(), "sleep": wd_sleep.keys()}

func _prog_load(h: Dictionary) -> void:
	super(h)
	wonders = {}
	wd_sleep = {}
	var s: Dictionary = h["wonders"] if h.get("wonders") is Dictionary else {}
	for id: String in s.get("have", []):
		wonders[id] = true
	for id: String in s.get("sleep", []):
		wd_sleep[id] = true

# ───── ГДЕ ЛЕЖАТ ─────

# самым последним: всё, что стояло раньше, остаётся на местах
func _surf_stations_build() -> void:
	super()
	_wd_spots = {}
	_wd_put = {}
	if not Game.nature_only() and try_biome == null and _wd_placed():
		_wd_places()
		_wd_late = true

func _wd_places() -> void:
	var t0 := Time.get_ticks_msec()
	# однажды положенное не переезжает, что бы ни появилось вокруг
	var was: Dictionary = sv.get("wonders", {})
	if int(was.get("w", 0)) != MAP_W:
		was = {"w": MAP_W}
	for e: Array in _wd_defs():
		Loading.tick()
		var id: String = e[0]
		var d: WonderDef = e[1]
		if not d.enabled:
			continue
		var old: Array = was.get(id, [])
		var p := Vector3.INF
		if old.size() >= 4 and int(old[3]) == d.place:
			p = Vector3(float(old[0]), float(old[1]), float(old[2]))
		else:
			match d.place:
				WD_LAKE: p = _wd_lake()
				WD_PEAK: p = _wd_peak()
				WD_FUEL: p = _wd_fuel()
				WD_CASTLE: p = _wd_castle()
			if p == Vector3.INF:
				continue   # решит _wd_nowhere, когда будет готово всё: и поляны, и загадки
			was[id] = [p.x, p.y, p.z, d.place]
		_wd_spots[id] = p
	sv["wonders"] = was
	print("Чудеса: на местах %d, %d мс" % [_wd_spots.size(), Time.get_ticks_msec() - t0])

# места для чуда в этом мире не нашлось — лежит просто в поле
var _wd_late := false

func _wd_nowhere() -> void:
	_wd_late = false
	var was: Dictionary = sv.get("wonders", {})
	for e: Array in _wd_defs():
		var id: String = e[0]
		var d: WonderDef = e[1]
		if not d.enabled or _wd_spots.has(id) or not (d.place in [WD_LAKE, WD_PEAK, WD_FUEL, WD_CASTLE, WD_FIELD]) and not _wd_places_of(d.place).is_empty():
			continue
		var p := _wd_field(id)
		if p != Vector3.INF:
			_wd_spots[id] = p
			was[id] = [p.x, p.y, p.z, d.place, 1]
	sv["wonders"] = was

# лежит не там, где обещает рассказ
func _wd_lost(id: String) -> bool:
	return _wd_def(id).place != WD_FIELD and ((sv.get("wonders", {}) as Dictionary).get(id, []) as Array).size() > 4

func _wd_free_of(p: Vector3) -> bool:
	return not _wd_spots.values().any(func(q: Vector3) -> bool: return q.distance_to(p) < 12.0)

func _wd_home() -> Vector2:
	return Vector2(village_cell)

# камень посреди озера: до берега можно доплыть, но не дойти по дну
func _wd_lake() -> Vector3:
	for r: int in [170, 340]:
		var x0 := maxi(2, village_cell.x - r)
		var y0 := maxi(2, village_cell.y - r)
		var w := mini(MAP_W - 3, village_cell.x + r) - x0 + 1
		var h := mini(MAP_H - 3, village_cell.y + r) - y0 + 1
		if w < 8 or h < 8:
			return Vector3.INF
		# сколько клеток до берега, на который можно выйти
		var far := PackedInt32Array()
		far.resize(w * h)
		for y in h:
			for x in w:
				var i := (y + y0) * MAP_W + x + x0
				far[y * w + x] = 0 if pool_map[i] == 0 and surf_reach[i] == 1 else 999
		Loading.tick()
		for y in range(1, h):
			for x in range(1, w):
				var j := y * w + x
				far[j] = mini(far[j], mini(far[j - 1], far[j - w]) + 1)
		for y in range(h - 2, -1, -1):
			for x in range(w - 2, -1, -1):
				var j := y * w + x
				far[j] = mini(far[j], mini(far[j + 1], far[j + w]) + 1)
		Loading.tick()
		for deep: float in [CFG.swim_depth + 0.2, 0.3]:   # глубоких озёр рядом нет — хоть какое-нибудь
			var best := Vector2i(-1, -1)
			var bs := INF
			for y in h:
				for x in w:
					var n := far[y * w + x]
					if n < 5 or n > 10:
						continue
					var c := Vector2i(x + x0, y + y0)
					if surf_props.has(c) or not liquid_lvl.has(c) or _pool_hurts(c) or float(liquid_lvl[c]) - _fh(c) < deep:
						continue
					var s := _wd_home().distance_to(Vector2(c)) - 6.0 * float(mini(n, 8))
					if s < bs and _wd_free_of(_cc(c)):
						bs = s
						best = c
			if best.x >= 0:
				var p := _cc(best)
				p.y = float(liquid_lvl[best]) + 0.4
				return p
	return Vector3.INF

func _wd_peak() -> Vector3:
	var all := peaks.duplicate()
	all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _wd_home().distance_to(Vector2(a.x, a.y)) < _wd_home().distance_to(Vector2(b.x, b.y)))
	for pk: Vector3 in all:
		var best := Vector2i(-1, -1)
		var r := int(pk.z)
		for y in range(maxi(3, int(pk.y) - r), mini(MAP_H - 3, int(pk.y) + r)):
			for x in range(maxi(3, int(pk.x) - r), mini(MAP_W - 3, int(pk.x) + r)):
				var c := Vector2i(x, y)
				if _walk(c) and not surf_props.has(c) and (best.x < 0 or _fh(c) > _fh(best)):
					best = c
		if best.x >= 0 and _wd_free_of(_cc(best)):
			return _wd_on_ground(_cc(best))
	return Vector3.INF

func _wd_on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, _surf_raw(p.x, p.z), p.z)

# у ближней заправки
func _wd_fuel() -> Vector3:
	var all := stations.duplicate()
	if all.is_empty() and tr_shed.has("cell"):   # заправки выключены: у сарая с мотоциклом стоит старая колонка
		var o := _wd_on_ground(_cc(tr_shed["cell"]))
		all.append({"cell": tr_shed["cell"], "pos": o})
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _wd_home().distance_to(Vector2(a["cell"] as Vector2i)) < _wd_home().distance_to(Vector2(b["cell"] as Vector2i)))
	for s: Dictionary in all:
		var p := _wd_near(s["pos"], 6.0, 16.0)
		if p != Vector3.INF and _wd_free_of(p):
			return p
	return Vector3.INF

func _wd_castle() -> Vector3:
	var all := castles.filter(func(p: Dictionary) -> bool: return (p["def"] as CastleDef).plan == 1 and is_instance_valid(p.get("node")))
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _wd_home().distance_to(Vector2(a["cell"] as Vector2i)) < _wd_home().distance_to(Vector2(b["cell"] as Vector2i)))
	for c: Dictionary in all:
		var p := (c["node"] as Node3D).transform * Vector3(-4.6, 0.0, 7.0)   # двор, между колодцем и дорожкой (castle_mesh.gd, _small)
		if _wd_free_of(p):
			return Vector3(p.x, maxf(p.y, _surf_raw(p.x, p.z)), p.z)
	return Vector3.INF

# ближайшая свободная ровная точка в кольце вокруг at
func _wd_near(at: Vector3, from: float, to: float) -> Vector3:
	var c0 := _cell_of(at)
	var r := int(to / CELL) + 1
	var best := Vector3.INF
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var c := c0 + Vector2i(x, y)
			if not _inb(c.x, c.y) or surf_props.has(c) or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1:
				continue
			var p := _wd_on_ground(_cc(c))
			var v := Vector2(p.x - at.x, p.z - at.z).length()
			if v >= from and v <= to and absf(p.y - at.y) < 3.0 and not _on_road(p, 0.0) and (best == Vector3.INF or v < Vector2(best.x - at.x, best.z - at.z).length()):
				best = p
	return best

func _wd_field(id: String) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["wonder", id, int(surf_loc.get("seed", 1))])
	for t in 3000:
		var c := village_cell + Vector2i((Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(120.0, 260.0 + float(t) * 0.2) / CELL).round())
		if _inb(c.x - 4, c.y - 4) and _inb(c.x + 4, c.y + 4) and _reach(c) and _surf_free3(c, 0.9) and not _on_road(_cc(c), 4.0) and _wd_free_of(_cc(c)):
			return _wd_on_ground(_cc(c))
	return Vector3.INF

# места, где чудо появляется, когда дело сделано: [где, сделано ли], ближние к деревне — первыми
func _wd_places_of(place: int) -> Array:
	var out: Array = []
	match place:
		WD_WISP, WD_SONG:
			for f: Dictionary in finds:
				if (f["def"] as FindDef).kind == (0 if place == WD_WISP else 7):
					out.append([f["pos"], bool(f["done"])])
		WD_GLADE:
			for g: Dictionary in mob_glades:
				if String(g["boss"]) != "":
					out.append([g["pos"], poi_done.has(String(g["key"]))])
		WD_FREED:
			for p: Dictionary in captured_places:
				out.append([p["o"], bool(p["done"])])
		WD_SHROOM:   # чудо остаётся внизу: наверху его не бывает
			var id := _wd_cave()
			for cv: Dictionary in surf_caves:
				if String(cv["loc"]) == id:
					out.append([_wd_on_ground(_cc(cv["front"])), false])
	var home := _cc(village_cell)
	out.sort_custom(func(a: Array, b: Array) -> bool: return Vector2((a[0] as Vector3).x - home.x, (a[0] as Vector3).z - home.z).length() < Vector2((b[0] as Vector3).x - home.x, (b[0] as Vector3).z - home.z).length())
	return out

# пещера с грибами; нет её в этом мире — ближняя к деревне
func _wd_cave() -> String:
	var best := ""
	var bd := INF
	for cv: Dictionary in surf_caves:
		if String(cv["loc"]) == "shroom":
			return "shroom"
		var d := _wd_home().distance_to(Vector2(cv["cell"] as Vector2i))
		if d < bd and not cv.has("sand"):
			bd = d
			best = String(cv["loc"])
	return best

# который по счёту среди чудес с таким же местом: двум — два разных
func _wd_turn(id: String) -> int:
	var n := 0
	for e: Array in _wd_defs():
		if e[0] == id:
			break
		if (e[1] as WonderDef).enabled and (e[1] as WonderDef).place == _wd_def(id).place:
			n += 1
	return n

# где чудо лежит сейчас (INF — ещё нигде)
func _wd_lies(id: String) -> Vector3:
	if _wd_spots.has(id):
		return _wd_spots[id]
	for k: Variant in poi_done:
		if String(k).begins_with("wd:%s:" % id):
			var a := String(k).split(":")
			return _wd_on_ground(Vector3(float(a[2]), 0, float(a[3])))
	# дело сделано раньше, чем чудеса появились в игре
	var d := _wd_def(id)
	var done := _wd_places_of(d.place).filter(func(p: Array) -> bool: return p[1])
	var n := _wd_turn(id)
	if n >= done.size():
		return Vector3.INF
	var p := _wd_beside(done[n][0], d.place)
	_poi_opened("wd:%s:%.1f:%.1f" % [id, p.x, p.z])
	return p

func _wd_beside(at: Vector3, place: int) -> Vector3:
	var p := _wd_near(at, 9.0 if place == WD_FREED else 2.0, 30.0 if place == WD_FREED else 9.0)
	return p if p != Vector3.INF else _wd_on_ground(at)

# куда идти за чудом: где лежит или где его ждёт дело
func _wd_goal(id: String) -> Vector3:
	var p := _wd_lies(id)
	if p != Vector3.INF:
		return p
	var left := _wd_places_of(_wd_def(id).place).filter(func(q: Array) -> bool: return not q[1])
	return left[mini(_wd_turn(id), left.size() - 1)][0] if not left.is_empty() else Vector3.INF

# дело сделано: чудо появляется здесь
func _wd_event(place: int, at: Vector3) -> void:
	if not _wd_placed():
		return
	for e: Array in _wd_defs():
		var d: WonderDef = e[1]
		if not d.enabled or d.place != place or _wd_has(e[0]) or _wd_spots.has(e[0]) or poi_done.any(func(k: Variant) -> bool: return String(k).begins_with("wd:%s:" % e[0])):
			continue
		var p := _wd_beside(at, place)
		_poi_opened("wd:%s:%.1f:%.1f" % [e[0], p.x, p.z])
		_wd_t = 0.0
		return

func _find_solved(f: Dictionary) -> void:
	var was := bool(f["done"])
	super(f)
	var k := (f["def"] as FindDef).kind
	if not was and bool(f["done"]) and k in [0, 7]:
		_wd_event(WD_WISP if k == 0 else WD_SONG, player.global_position if k == 0 else f["pos"])

func _glade_boss_down(e: Dictionary) -> void:
	var at := (e["node"] as Node3D).global_position
	super(e)
	_wd_event(WD_GLADE, at)

func _cap_free(p: Dictionary) -> void:
	var was := bool(p["done"])
	super(p)
	if not was and bool(p["done"]):
		_wd_event(WD_FREED, p["o"])

# в пещере: лежит у портала. Не взято — останется внизу, хозяин отдаст снова
func _on_boss_dead(pos: Vector3) -> void:
	super(pos)
	if surface or not _wd_placed() or String(loc.get("id", "")) != _wd_cave():
		return
	for e: Array in _wd_defs():
		var d: WonderDef = e[1]
		if d.enabled and d.place == WD_SHROOM and not _wd_has(e[0]) and not _wd_spots.has(e[0]):
			_wd_show(e[0], _ground(pos + Vector3(-1.6, 0, 0.8)))
			return

# ───── НА МЕСТЕ: ВЕЩЬ, КАМЕНЬ, ЛУЧ ─────

func _wd_show(id: String, p: Vector3) -> void:
	var d := _wd_def(id)
	var root := Node3D.new()
	root.name = "Wonder_" + id
	root.position = p
	world_root.add_child(root)
	if surface and _wd_spots.has(id) and d.place == WD_LAKE:
		_wd_boulder(root, p)
	var at := Vector3(0, 0.75, 0)
	var body := IconVox.body(IconVox.icon([d.icon], {}, _wd_pic(d.icon)))
	if body != null:
		var t := VoxThing.make(body, Vector3(1.0, 1.0, 1.0), false, _vs_material(true))
		t.name = "Thing"
		t.position = at
		root.add_child(t)
	var l := OmniLight3D.new()
	l.light_color = d.color
	l.light_energy = 1.4
	l.omni_range = 5.0
	l.position = Vector3(0, 1.3, 0)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 50.0
	root.add_child(l)
	var h := Sprite3D.new()
	h.texture = _glow_halo_tex()
	h.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	h.shaded = false
	h.modulate = Color(d.color, 0.55)
	h.pixel_size = 2.6 / 64.0
	h.position = at
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(h)
	if surface and _wdc().beam:
		_wd_beam(root, d.color, _wdc().beam_height)
	var it := {"kind": "wonder", "id": id, "pos": p + Vector3(0, 0.5, 0), "node": root}
	interacts.append(it)
	_wd_put[id] = {"node": root, "it": it, "pos": p}

func _wd_beam(root: Node3D, col: Color, high: float) -> void:
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.6, high, 0.6)
	mi.mesh = bx
	mi.layers = LAYER_BEAMS
	var sh := ShaderMaterial.new()
	sh.shader = _beam_shader()
	sh.set_shader_parameter("col", col)
	sh.set_shader_parameter("h", high)
	mi.material_override = sh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = high * 0.5
	root.add_child(mi)

# камень со дна до воды, из тех же, что лежат в этих местах
func _wd_boulder(root: Node3D, p: Vector3) -> void:
	var c := _cell_of(p)
	var high := p.y - _surf_raw(p.x, p.z) + 0.5
	var b := _surf_biome_at(c)
	var rd: RockDef = null
	for r: Variant in b.rocks:
		if r is RockDef:
			rd = r
			break
	var wide := maxf(2.6, high * 0.9)
	var m: Mesh = _rock_mesh(rd, "%s#0" % rd.resource_path, b) if rd != null else null
	var mi := MeshInstance3D.new()
	if m != null:
		var bb := m.get_aabb()
		var k := Vector3(wide / bb.size.x, high / bb.end.y, wide / bb.size.z)
		mi.mesh = m
		mi.scale = k
		mi.position = Vector3(-(bb.position.x + bb.size.x * 0.5) * k.x, -high, -(bb.position.z + bb.size.z * 0.5) * k.z)
	else:
		var cy := CylinderMesh.new()
		cy.top_radius = wide * 0.35
		cy.bottom_radius = wide * 0.5
		cy.height = high
		cy.radial_segments = 9
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.5, 0.5, 0.48)
		cy.material = mt
		mi.mesh = cy
		mi.position.y = -high * 0.5
	root.add_child(mi)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = wide * 0.36
	sh.height = high
	cs.shape = sh
	cs.position.y = -high * 0.5
	sb.add_child(cs)
	root.add_child(sb)

func _wd_hide(id: String) -> void:
	var e: Dictionary = _wd_put.get(id, {})
	_wd_put.erase(id)
	if e.is_empty():
		return
	for i in range(interacts.size() - 1, -1, -1):
		if is_same(interacts[i], e["it"]):
			interacts.remove_at(i)
	if is_instance_valid(e["node"]):
		(e["node"] as Node).queue_free()

# раз в секунду: лежит ли каждое там, где должно, и что показать на карте
func _wd_sync() -> void:
	if not surface or try_biome != null or Game.nature_only() or not world_on:
		return
	var on := _wd_placed()
	if on and _wd_late:
		_wd_nowhere()
	for id: String in _wd_put.keys():
		if not is_instance_valid(_wd_put[id]["node"]):
			_wd_hide(id)
	var goals := {}
	for e: Array in _wd_defs():
		var id: String = e[0]
		var d: WonderDef = e[1]
		var need := on and d.enabled and not _wd_has(id)
		var p := _wd_lies(id) if need else Vector3.INF
		if _wd_put.has(id) and (p == Vector3.INF or (_wd_put[id]["pos"] as Vector3).distance_to(p) > 0.5):
			_wd_hide(id)
		if p != Vector3.INF and not _wd_put.has(id):
			_wd_show(id, p)
		if need and _wdc().on_map and _wd_told(id):
			var g := _wd_goal(id)
			if g != Vector3.INF:
				goals[id] = _cell_of(g)
	# отметки: только о тех, про кого рассказали
	for i in range(surf_marks.size() - 1, -1, -1):
		if surf_marks[i].has("wonder"):
			var id := String(surf_marks[i]["wonder"])
			if goals.has(id):
				surf_marks[i]["cell"] = goals[id]
				goals.erase(id)
			else:
				surf_marks.remove_at(i)
	for id: String in goals:
		surf_marks.append({"cell": goals[id], "kind": "wonder", "wonder": id, "always": true})

func _wd_tick(delta: float) -> void:
	_wd_t -= delta
	if _wd_t <= 0.0:
		_wd_t = 1.0
		_wd_hot()
		_wd_sync()
	for id: String in _wd_put:
		var n := _wd_put[id]["node"] as Node3D if is_instance_valid(_wd_put[id]["node"]) else null
		var t := n.get_node_or_null("Thing") as Node3D if n != null else null
		if t != null:
			t.rotation.y += delta * 1.1
			t.position.y = 0.75 + sin(_t * 1.8) * 0.07

func _rope_tick(delta: float) -> void:
	super(delta)
	_wd_tick(delta)

# ───── ВЗЯТЬ ─────

func _interact_text(it: Dictionary) -> String:
	if String(it.get("kind", "")) == "wonder":
		return "%s · %s" % [_wdc().text_take, _wd_def(it["id"]).title]
	return super(it)

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "wonder":
		super()
		return
	var id := String(cur_interact["id"])
	var at: Vector3 = cur_interact["pos"]
	cur_interact = {}
	_wd_hide(id)
	_wd_give(id)
	var d := _wd_def(id)
	_burst(at + Vector3(0, 0.4, 0), d.color, 40, 5.0)
	_bell(at, RIDDLE_NOTES[4])
	_title(d.title, 4.5)
	_hero_save()

func _wd_give(id: String) -> void:
	var d := _wd_def(id)
	if d == null:
		return
	var had := wonders.has(id)
	wonders[id] = true
	wd_sleep.erase(id)
	_wd_t = 0.0
	if had:
		return
	Audio.play("quest_done")
	_log("%s. %s" % [d.title, d.story], d.color.lerp(Color.WHITE, 0.4))
	_log(_wd_does(d), Color(1.0, 0.97, 0.9))
	_news("item_new", "inv", d.title, id, -1, "{name}: теперь с тобой")
	_quest_hud()

func _wd_does(d: WonderDef) -> String:
	var hint := ""
	if d.power() in ["bell", "mushroom", "mirror"] and call("_wheel").enabled:
		hint = " Лежит в колесе (%s)." % call("_wheel").key
	return d.does + hint

func _make_wonder(id: String) -> Dictionary:
	var d := _wd_def(id)
	return {"slot": "wonder", "id": id, "name": d.title, "rarity": 3, "icon": d.icon, "ov": {}, "value": 0}

func _wd_pic(nm: String) -> Texture2D:
	return _tex(nm) if ResourceLoader.exists("res://sprites/%s.png" % nm) else null

func _item_desc(it: Dictionary) -> String:
	if String(it.get("slot", "")) == "wonder":
		var d := _wd_def(String(it["id"]))
		return "%s. %s\n%s" % [d.title, d.story, _wd_does(d)]
	return super(it)

# ───── СТРОКА В СУМКЕ ─────

func _refresh_inv() -> void:
	super()
	var mine := _wd_mine()
	var shop := scr == "shop"
	relic_lbl.text = "Реликвии забега"
	relic_lbl.position.y = 478.0
	relic_box.position.y = 504.0
	if mine.is_empty() or shop:
		return
	if surface:
		for c in relic_box.get_children():
			c.visible = false
		var win := inv_root.get_node("eqwin") as Control   # окно подрастает: строка встаёт под характеристиками
		relic_lbl.position.y = win.size.y - 6.0
		relic_box.position.y = win.size.y + 16.0
		win.size.y += 62.0
		relic_lbl.text = _wdc().text_row
	relic_lbl.visible = true
	relic_box.visible = true
	for e: Array in mine:
		var id: String = e[0]
		var tr := TextureRect.new()
		IconVox.put(tr, IconVox.icon([(e[1] as WonderDef).icon], {}, _wd_pic((e[1] as WonderDef).icon)))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(36, 36)
		tr.set_meta("cell", ["wonder", id])
		tr.modulate = Color(1, 1, 1, 0.3) if wd_sleep.has(id) else Color.WHITE
		if not bool(call("_card_on")):
			tr.tooltip_text = _item_desc(_make_wonder(id))
		tr.gui_input.connect(func(ev: InputEvent) -> void:
			var mb := ev as InputEventMouseButton
			if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
				return
			if wd_sleep.has(id):
				wd_sleep.erase(id)
			else:
				wd_sleep[id] = true
			Audio.play("ui_click", null, -6.0)
			tr.modulate = Color(1, 1, 1, 0.3) if wd_sleep.has(id) else Color.WHITE)
		relic_box.add_child(tr)

func _card_item(c: Control) -> Dictionary:
	if c != null and String((c.get_meta("cell") as Array)[0]) == "wonder":
		var it := _make_wonder(c.get_meta("cell")[1])
		it["sleep"] = wd_sleep.has(it["id"])
		return it
	return super(c)

func _card_text(it: Dictionary, shop := false) -> Array[String]:
	if String(it.get("slot", "")) != "wonder":
		return super(it, shop)
	var d := _wd_def(String(it["id"]))
	var off := bool(it.get("sleep", false))
	return [d.title, "Чудо" + (" · " + _wdc().text_hush if off else ""), "%s\n%s\n%s" % [d.story, _wd_does(d), "Нажми, чтобы разбудить" if off else "Нажми, чтобы уснуло"]]

# ───── СЛУХИ ─────

func _wd_told(id: String) -> bool:
	return poi_done.any(func(k: Variant) -> bool: return String(k).begins_with("wdr:%s:" % id))

# что расскажет этот житель ("" — ничего нового)
func _wd_rumor(npc: String) -> String:
	if not _wd_placed() or not _wdc().rumors or npc == "" or _story_waits(npc):
		return ""
	var told := 0
	var best := ""
	var bd := INF
	for e: Array in _wd_defs():
		var id: String = e[0]
		var d: WonderDef = e[1]
		if not d.enabled or _wd_has(id) or d.rumor == "":
			continue
		if _wd_told(id):
			told += 1
			if poi_done.has("wdr:%s:%s" % [id, npc]):
				return ""   # свой слух уже рассказан, а чудо ещё не нашли
			continue
		var g := _wd_goal(id)
		var far := Vector2(g.x - player.global_position.x, g.z - player.global_position.z).length() if g != Vector3.INF else INF
		if far < bd:
			bd = far
			best = id
	if best == "" or told >= WD_TOLD:
		return ""
	_poi_opened("wdr:%s:%s" % [best, npc])
	_wd_t = 0.0
	var to := _cell_of(_wd_goal(best)) - _cell_of(player.global_position)
	var sides := ["К востоку", "К юго-востоку", "К югу", "К юго-западу", "К западу", "К северо-западу", "К северу", "К северо-востоку"]
	return (_wdc().rumor_field if _wd_lost(best) else _wd_def(best).rumor).format({"side": sides[posmod(int(round(Vector2(to).angle() / (PI * 0.25))), 8)] + " отсюда",
		"far": "недалеко" if bd < 160.0 else "не так уж близко" if bd < 400.0 else "далеко"})

# у пастушки (12o_girl.gd) вместо приветствия сразу список дел: слух она рассказывает перед ним
var _wd_it := {}

func _talk_npc(it: Dictionary) -> void:
	var n := _npc_by_id(String(it.get("npc", "")))
	if not n.is_empty() and String(n["role"]) == GIRL_KEY and talk_ui != null and (story_i >= 3 or _story() == null or not _story().enabled):
		var t := _wd_rumor(String(n["id"]))
		if t != "":
			_talk_npc_id = String(n["id"])
			_post_mode = ""
			_talk_state = "rumor"
			_wd_it = it
			_set_scr("talk")
			talk_ui.speed = _wdef().npc_type_speed
			_talk_face(n)
			talk_ui.say(_talk_who(), t)
			return
	super(it)

func _talk_close() -> void:
	_wd_it = {}
	super()

func _talk_next() -> void:
	if _talk_state == "rumor" and not _wd_it.is_empty():
		var it := _wd_it
		_talk_close()
		_hero_save()
		_talk_npc(it)
		return
	if _post_mode == "" and _talk_state == "hello":
		var t := _wd_rumor(_talk_npc_id)
		if t != "":
			_talk_state = "rumor"
			talk_ui.say(_talk_who(), t)
			return
	if _talk_state == "rumor":
		_talk_state = "hello"   # дальше — как после приветствия, второй раз _wd_rumor промолчит
		_hero_save()
	super()

# ───── ОБЫЧНАЯ ДОБЫЧА: меньше колец, амулетов и сапог «+5» ─────
# Случайная вещь помечается здесь, а решается, когда падает на землю: куплённое, выбранное и сделанное не меняется никогда.

func _make_item(slot: String, bonus := 0) -> Dictionary:
	var it := super(slot, bonus)
	if slot in ["ring", "amulet", "feet"]:
		it["plain"] = true
	return it

func _add_to_inv_check(it: Dictionary) -> bool:
	return String(it.get("slot", "")) == "wonder" or super(it)

func _add_to_inv(it: Dictionary) -> bool:
	if String(it.get("slot", "")) == "wonder":   # не занимает места в рюкзаке
		_wd_give(String(it["id"]))
		return true
	it.erase("plain")
	return super(it)

func _drop_item(pos: Vector3, it: Dictionary, thrown := false) -> void:
	if it.has("plain"):
		it.erase("plain")
		if not thrown and _wdc().enabled and _wdc().way != 3 and randf() < _wdc().fewer_plain:
			var pool := [_make_arrows(randi_range(5, 10)), _make_heal(1), _make_bombs(randi_range(1, 2))]
			if _glow_def().enabled:
				pool.append(_make_glow(randi_range(2, 4)))
			it = pool.pick_random()
	super(pos, it, thrown)

# ───── ПРАВКИ НА ХОДУ ─────

func _wd_hot() -> void:
	if not OS.has_feature("editor"):
		return
	var fs := [WD_FILE]
	for fn: String in FileWatch.files(WD_DIR):
		if fn.ends_with(".tres"):
			fs.append(WD_DIR + fn)
	var again: bool = not _wd_md.is_empty() and fs.size() != _wd_md.size()
	for f: String in fs:
		var md := FileWatch.md5(f)
		if _wd_md.has(f) and _wd_md[f] != md:
			Game.reread(f)
			again = true
		_wd_md[f] = md
	if not again:
		return
	_wd_c = null
	_wd_list = []
	for id: String in _wd_put.keys():
		_wd_hide(id)
	_wd_spots = {}
	if surface and _wd_placed() and try_biome == null:
		_wd_places()
		_wd_late = true
