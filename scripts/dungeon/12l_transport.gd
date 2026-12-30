extends "res://scripts/dungeon/12l_litter.gd"
# КАК ДОСТАЁТСЯ ТРАНСПОРТ: сарай с ржавым мотоциклом, детали, механик, машина во дворе вышки. Настройки — config/transport.tres (TransportDef).
# Места каждый раз выходят теми же из номера мира и не хранятся. В герое (poi_done): "veh:moto", "veh:car" — получено,
# "veh:seen" — сарай замечен, "veh:ask" — механик рассказал о деталях, "veh:p0…" — деталь поднята, "veh:g0…" — отдана.
# Нужное место в мире не нашлось — транспорт всё равно достаётся: нет сарая (или он выключен галочкой shed) — мотоцикл сам появится рядом, нет вышек — машина в поле.

const TR_FILE := "res://config/transport.tres"
const TR_KEYS: Array[String] = ["veh:car", "veh:moto"]   # по номеру: VEH_FILES
const TR_CAR := Vector2i(2, 3)       # где во дворе стоит машина: клетки вправо и к воротам
const TR_R := 2                      # сарай занимает столько клеток от середины

var tr_shed := {}                    # {cell, o, fw, sd} — середина сарая, вперёд (открытая сторона), вбок
var tr_parts: Array = []             # {i, key, cell, pos, node, it, beam}
var tr_car := {}                     # {xf, cap}: где ждёт машина и во дворе какой вышки ({} — в поле)
var _tr_d: TransportDef
var _tr_md := ""
var _tr_t := 0.0
var _tr_was := false                 # каким было from_start в прошлый раз
var _tr_bird := true                 # птице у деревни уже можно быть
var _tr_bike: Node3D
var _tr_man: Node3D
var _tr_auto: Node3D

func _tr() -> TransportDef:
	if _tr_d == null:
		_tr_d = load(TR_FILE) as TransportDef if ResourceLoader.exists(TR_FILE) else TransportDef.new()
	return _tr_d

# есть ли у героя: 0 — машина, 1 — мотоцикл
func _veh_have(i: int) -> bool:
	return _tr().from_start or poi_done.has(TR_KEYS[i])

# можно ли уже ездить: "car", "moto", "bird"
func _tr_ready(what: String) -> bool:
	match what:
		"car": return _veh_have(0)
		"moto": return _veh_have(1)
	if _tr().from_start or what == "bird" and _tr_tame():
		return true
	return _veh_have(1) if _tr_towers().is_empty() and _tr().bird_after > 0 else _tr_freed(_tr().bird_after)   # вышек нет — птица после мотоцикла

# птиц приручают на пастбищах (config/bird_fields.tres → tame) — тогда ждать вышек незачем
func _tr_tame() -> bool:
	var f := "res://config/bird_fields.tres"
	return ResourceLoader.exists(f) and load(f).get("tame") == true

# погашено столько вышек (или все, если их меньше; вышек в мире нет — ждать нечего)
func _tr_freed(need: int) -> bool:
	var ps := _tr_towers()
	return ps.filter(func(p: Dictionary) -> bool: return bool(p["done"])).size() >= mini(need, ps.size())

# вышки от ближней к дальней, без последней, главной
func _tr_towers() -> Array:
	var ps := captured_places.filter(func(p: Dictionary) -> bool: return (p["def"] as Resource).get("heart") != true)
	var far := func(p: Dictionary) -> float: return float(p["rank"]) if p.has("rank") else Vector2((p["cell"] as Vector2i) - village_cell).length()
	ps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return far.call(a) < far.call(b))
	return ps

func _tr_home() -> Vector2i:
	return wild_cell if wild_cell.x >= 0 else village_cell

# ───── РАССТАНОВКА (после дорог и вышек, до деревьев) ─────

func _surf_captured() -> void:
	super()
	tr_shed = {}
	tr_parts.clear()
	tr_car = {}
	_tr_bike = null
	_tr_man = null
	_tr_auto = null
	var d := _tr()
	var rng := RandomNumberGenerator.new()   # свой: остальной мир от сарая не сдвигается
	rng.seed = hash("transport") + int(surf_loc.get("seed", 1))
	# у деревни — сказка, ничего железного: сарай стоит за её границей, в той стороне, где первая вышка
	var tale := _tale_far()
	var from := _home_far(maxf(d.shed_from, tale))
	var ps := _tr_towers()
	var side := rng.randf() * TAU
	if not ps.is_empty():
		side = Vector2(((ps[0] as Dictionary)["cell"] as Vector2i) - village_cell).angle()
	var c := _tr_spot(rng, village_cell, from, from + d.shed_band, TR_R + 1, true, side) if d.shed else Vector2i(-1, -1)
	if c.x >= 0:
		_tr_shed_make(c)
		var a0 := rng.randf() * TAU
		for i in mini(d.parts, 3):
			var q := _tr_spot(rng, c, d.parts_from, maxf(d.parts_from, d.parts_to), 1, false, a0 + TAU * float(i) / 3.0, tale)
			if q.x >= 0:
				_tr_part_make(q, tr_parts.size())
	if not ps.is_empty():
		var p: Dictionary = ps[int(round(float(ps.size() - 1) * d.car_where))]
		if ps.size() > 1 and d.car_where >= 0.5 and p == ps[0]:
			p = ps[1]
		var at := _cap_at(p, float(TR_CAR.x) * CELL, 0.0, float(TR_CAR.y) * CELL)
		var fw: Vector3 = p["fw"]
		tr_car = {"xf": Transform3D(Basis(Vector3.UP, atan2(-fw.x, -fw.z)), at), "cap": p}
		if not _tr_ready("car"):   # патруль её обходит; забрали — двор снова пуст (со следующей постройки мира)
			for y in range(-1, 2):
				for x in range(-1, 2):
					_cap_block(p, TR_CAR + Vector2i(x, y))
	else:
		var r := _land_radius() * CELL
		var q := _tr_spot(rng, village_cell, r * 0.4, r * 0.6, 2, false)
		if q.x >= 0:
			_tr_pad(q, 1)
			tr_car = {"xf": Transform3D(Basis(), _dlv_at(q)), "cap": {}, "cell": q}
	print("Транспорт: сарай ", tr_shed.get("cell", "нет"), ", деталей ", tr_parts.size(), ", машина ", "у вышки" if not ps.is_empty() else ("в поле" if not tr_car.is_empty() else "нет"))

# ровное место на расстоянии from–to (м) от середины; free — сколько клеток вокруг свободно, ang — в какой стороне искать.
# Не нашлось — ищем шире: место должно быть в любом мире
func _tr_spot(rng: RandomNumberGenerator, mid: Vector2i, from: float, to: float, free: int, seen: bool, ang := INF, tale := 0.0) -> Vector2i:
	var busy := _busy_cells()
	busy.append(_tr_home())
	for cv: Dictionary in surf_caves:
		busy.append(cv["cell"])
	if not tr_shed.is_empty():
		busy.append(tr_shed["cell"])
	for p: Dictionary in tr_parts:
		busy.append(p["cell"])
	var away := _home_far(maxf(_wdef().places_home, tale))
	var ps := _tr_towers()
	var lvl := (int((ps[0] as Dictionary)["lvl"]) if not ps.is_empty() else 1) + 1
	for wide in 5:
		var best := Vector2i(-1, -1)
		var bs := INF
		for t in 400:
			var a := rng.randf() * TAU if ang == INF or wide > 2 else ang + rng.randf_range(-0.7, 0.7) * float(wide + 1)
			var c := mid + Vector2i((Vector2.from_angle(a) * lerpf(from, to, rng.randf()) / CELL).round())
			if c.x < free + 4 or c.y < free + 4 or c.x >= MAP_W - free - 4 or c.y >= MAP_H - free - 4 or not _reach(c) or not _surf_far(c, busy, 8.0):
				continue
			if wide < 4 and not _home_ok(c, away):
				continue
			var lo := INF
			var hi := -INF
			var ok := true
			for y in range(-free, free + 1):
				for x in range(-free, free + 1):
					var n := c + Vector2i(x, y)
					var i := _idx(n.x, n.y)
					if not _walk(n) or pool_map[i] == 1 or surf_road[i] != 0 or surf_props.has(n):
						ok = false
					lo = minf(lo, _fh(n))
					hi = maxf(hi, _fh(n))
			if not ok or lo < _wdef().water_level + 0.5 or hi - lo > 1.5 + float(wide):
				continue
			var near := false
			for p: Dictionary in captured_places:
				near = near or Vector2((p["cell"] as Vector2i) - c).length() < float(CAP_R) + 9.0
			if near:
				continue
			var s := hi - lo + float(maxi(0, _land_level(c) - lvl)) * 0.7   # не среди врагов сильнее, чем у первой вышки
			if seen:   # вывеску видно, когда подходишь со стороны деревни
				s += 0.0 if _tr_sees(c + Vector2i((Vector2(mid - c).normalized() * 35.0).round()), c) else 4.0
			if s < bs:
				bs = s
				best = c
		if best.x >= 0:
			return best
		to = to * 1.3 + 20.0
		if wide > 1:   # дальше границы места нет вовсе — лучше ближе, чем нигде
			from *= 0.7
	return Vector2i(-1, -1)

func _tr_sees(a: Vector2i, b: Vector2i) -> bool:
	var n := int(Vector2(b - a).length())
	for k in range(2, n):
		var t := float(k) / float(n)
		if _fh(Vector2i(Vector2(a).lerp(Vector2(b), t))) > lerpf(_fh(a) + 1.7, _fh(b) + 6.0, t):
			return false
	return true

# ровная площадка в r клеток от середины
func _tr_pad(c: Vector2i, r: int) -> float:
	var h := 0.0
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			h += _fh(c + Vector2i(x, y))
			surf_props[c + Vector2i(x, y)] = "transport"
	h /= float((r * 2 + 1) * (r * 2 + 1))
	var o := _cc(c)
	var half := (float(r) + 0.5) * CELL
	var rect := Rect2(Vector2(o.x, o.z) - Vector2.ONE * half, Vector2.ONE * half * 2.0)
	_surf_flatten(rect, h, 4.0)
	for y in range(-r - 3, r + 4):
		for x in range(-r - 3, r + 4):
			var q := c + Vector2i(x, y)
			if _inb(q.x, q.y):
				var p := _cc(q)
				floor_h[_idx(q.x, q.y)] = _surf_raw(p.x, p.z)
	return h

# ── сарай: задняя и боковые стены из досок, косая крыша, старая колонка и вывеска на столбе ──
func _tr_shed_make(c: Vector2i) -> void:
	var h := _tr_pad(c, TR_R)
	var tv := Vector2(_tr_home() - c)   # открыт к старту
	var fw := Vector3(signf(tv.x), 0, 0) if absf(tv.x) > absf(tv.y) else Vector3(0, 0, signf(tv.y))
	var sd := Vector3(fw.z, 0, -fw.x)
	var o := _cc(c)
	o.y = h
	tr_shed = {"cell": c, "o": o, "fw": fw, "sd": sd}
	surf_marks.append({"cell": c, "kind": "moto_shed", "radius": TR_R + 1, "hide": not poi_done.has("veh:seen")})
	_surf_cut.append(Rect2(Vector2(o.x, o.z) - Vector2.ONE * 3.4, Vector2.ONE * 6.8))
	for z in range(TR_R + 1, TR_R + 6):   # выезд: здесь не вырастет дерево
		for x in range(-1, 2):
			var q := c + Vector2i(int(fw.x), int(fw.z)) * z + Vector2i(int(sd.x), int(sd.z)) * x
			if _inb(q.x, q.y) and not surf_props.has(q):
				surf_props[q] = "transport"
	var wood := Color(0.36, 0.27, 0.2)
	var iron := Color(0.4, 0.24, 0.16)
	_vox_begin()
	_rl_as("wood")
	_tbox(o, fw, sd, Vector3(-3.0, -0.4, -3.0), Vector3(3.0, 0.08, 1.4), wood.darkened(0.35))
	for k in 12:   # доски задней стены, кое-где щели
		var x := -3.0 + 0.5 * float(k)
		_tbox(o, fw, sd, Vector3(x + 0.02, 0.0, -3.0), Vector3(x + 0.48, 2.5 - 0.35 * float(k % 5 == 3), -2.86), wood.darkened(0.06 * float(k % 3)))
	for s: float in [-1.0, 1.0]:
		for k in 8:
			var z := -2.9 + 0.5 * float(k)
			if k == 5 and s > 0.0:
				continue   # одной доски нет
			_tbox(o, fw, sd, Vector3(minf(s * 3.0, s * 2.86), 0.0, z), Vector3(maxf(s * 3.0, s * 2.86), 2.45 + 0.07 * float(k), z + 0.46), wood.darkened(0.06 * float(k % 3)))
		_tbox(o, fw, sd, Vector3(s * 2.93 - 0.1, 0.0, 1.2), Vector3(s * 2.93 + 0.1, 3.05, 1.4), wood.darkened(0.25))
	_rl_as("metal")
	for k in 6:   # крыша поднимается к входу
		_tbox(o, fw, sd, Vector3(-3.3, 2.5 + 0.1 * float(k), -3.3 + 0.86 * float(k)), Vector3(3.3, 2.62 + 0.1 * float(k), -2.4 + 0.86 * float(k)), iron.lightened(0.06 * float(k % 2)))
	_rl_as("wood")
	_tbox(o, fw, sd, Vector3(-2.8, 0.75, -2.8), Vector3(-0.6, 0.87, -2.0), wood.lightened(0.08))   # верстак
	for x: float in [-2.7, -0.8]:
		_tbox(o, fw, sd, Vector3(x, 0.0, -2.7), Vector3(x + 0.12, 0.75, -2.1), wood.darkened(0.2))
	_rl_as("metal")
	_tbox(o, fw, sd, Vector3(-2.4, 0.87, -2.6), Vector3(-1.8, 1.12, -2.3), Color(0.5, 0.12, 0.1))
	# колонка: давно пустая
	_tbox(o, fw, sd, Vector3(3.5, -0.3, 2.2), Vector3(4.5, 0.16, 3.0), Color(0.45, 0.44, 0.42))
	_tbox(o, fw, sd, Vector3(3.68, 0.16, 2.35), Vector3(4.32, 1.25, 2.85), Color(0.5, 0.2, 0.15))
	_tbox(o, fw, sd, Vector3(3.68, 1.25, 2.35), Vector3(4.32, 1.8, 2.85), Color(0.72, 0.68, 0.6))
	_tbox(o, fw, sd, Vector3(3.8, 1.4, 2.83), Vector3(4.2, 1.65, 2.87), Color(0.12, 0.12, 0.12))
	# столб с вывеской
	_tbox(o, fw, sd, Vector3(-4.1, -0.5, 2.5), Vector3(-3.86, 7.4, 2.74), iron.darkened(0.2))
	_tbox(o, fw, sd, Vector3(-5.2, 5.7, 2.5), Vector3(-2.76, 7.1, 2.72), Color(0.55, 0.2, 0.14))
	_tbox(o, fw, sd, Vector3(-5.05, 5.85, 2.7), Vector3(-2.91, 6.95, 2.76), Color(0.78, 0.72, 0.6))
	_rl_as()
	_vox_flush()
	# лампа под крышей: старая, но горит
	_mesh_box(world_root, _tr_at(0.3, 2.45, 0.2), Vector3(0.24, 0.16, 0.24), Color(1.0, 0.78, 0.45), 2.5)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.78, 0.5)
	lamp.light_energy = 2.2
	lamp.omni_range = 7.0
	lamp.position = _tr_at(0.3, 2.2, 0.6)
	world_root.add_child(lamp)
	var yaw := atan2(fw.x, fw.z)
	if _tr().sign_text != "":
		var l := Label3D.new()
		l.text = _tr().sign_text
		l.font_size = 96
		l.pixel_size = 0.0085
		l.outline_size = 0
		l.modulate = Color(0.5, 0.14, 0.1)
		l.shaded = true
		l.position = _tr_at(-3.98, 6.4, 2.78)
		l.rotation.y = yaw
		WorldText.on_top(l)
		world_root.add_child(l)
	for q: Array in [[Vector3(0, 1.25, -2.93), Vector3(6.0, 2.6, 0.2)], [Vector3(-2.93, 1.25, -0.8), Vector3(0.2, 2.6, 4.3)], [Vector3(2.93, 1.25, -0.8), Vector3(0.2, 2.6, 4.3)],
			[Vector3(0, 2.8, -0.9), Vector3(6.6, 0.3, 4.8)], [Vector3(-1.7, 0.45, -2.4), Vector3(2.2, 0.9, 0.8)], [Vector3(4.0, 0.9, 2.6), Vector3(0.8, 1.9, 0.7)], [Vector3(-3.98, 3.4, 2.62), Vector3(0.3, 7.6, 0.3)]]:
		var at: Vector3 = q[0]
		var sz: Vector3 = q[1]
		_static_box(_tr_at(at.x, at.y, at.z), (sd * sz.x + fw * sz.z).abs() + Vector3(0, sz.y, 0))

# точка у сарая: метры вбок, вверх, вперёд
func _tr_at(x: float, y: float, z: float) -> Vector3:
	return (tr_shed["o"] as Vector3) + (tr_shed["sd"] as Vector3) * x + Vector3(0, y, 0) + (tr_shed["fw"] as Vector3) * z

func _tr_part_make(c: Vector2i, i: int) -> void:
	surf_props[c] = "transport"
	var o := _cc(c)
	_surf_cut.append(Rect2(Vector2(o.x, o.z) - Vector2(1.7, 1.5), Vector2(3.4, 3.0)))   # без травы: иначе деталь в ней не видно
	tr_parts.append({"i": i, "key": "veh:p%d" % i, "cell": c, "pos": _dlv_at(c), "node": null, "it": {}, "beam": null})

func _tr_part_name(i: int) -> String:
	var ns := _tr().part_names
	return ns[i] if i < ns.size() else "Деталь %d" % (i + 1)

# ───── ПОЯВЛЕНИЕ ─────

func _surf_car_spawn() -> void:
	_tr_was = _tr().from_start
	_tr_bird = _tr_ready("bird")
	super()
	if not Game.nature_only() and try_biome == null:
		_tr_sync()

func _car_spawn() -> void:
	if _veh_have(_veh_i):
		super()
		return
	car = null
	car_look = null
	_car_snd = null
	_car_skid = null
	_car_it = {}
	_car_known = false

# очнулись после смерти: транспорт — туда же, где герой (transport.tres → after_death)
func _world_end_run(won: bool) -> bool:
	var woke := world_on and not won and not (CFG.death_screen and scr != "dead") and try_biome == null   # первый вызов только открывает экран смерти
	var r := super(won)
	if woke and _tr().after_death and surface:
		_tr_follow()
		_hero_save()
	return r

func _tr_follow() -> void:
	var c := _cell_of(player.global_position)
	if not driving:
		_veh_bring(c)
	# птица: только та, на которой ездили, — нетронутая деревенская ждёт дома
	if riding or not is_instance_valid(mount_node) or mount_cell.x < 0:
		return
	for r: int in range(2, 9):
		for k in r * 8:
			var q := c + Vector2i((Vector2.from_angle(TAU * float(k) / float(r * 8)) * float(r)).round())
			if _car_free(q):
				mount_cell = q
				mount_node.global_position = _dlv_at(q)
				_mount_it["pos"] = mount_node.global_position + Vector3(0, 1.2, 0)
				return

func _surf_mount_spawn() -> void:
	if try_biome != null or _tr_ready("bird"):
		super()
		return
	riding = false
	mount_node = null
	_mount_it = {}

# что сейчас должно стоять в мире: зовётся при постройке, раз в секунду и после каждого события
func _tr_sync() -> void:
	var d := _tr()
	var turned := _tr_was != d.from_start
	_tr_was = d.from_start
	if not driving:
		var was := _veh_i
		for i in VEH_FILES.size():
			_veh_pick(i)
			if _veh_have(i) and not is_instance_valid(car) and _veh_on(i):
				if turned:   # галочку включили на ходу — рядом с героем, а не у далёкого старта
					_car_at = _car_place_near(_cell_of(player.global_position))
					_car_known = true
				_car_spawn()
			elif not _veh_have(i) and is_instance_valid(car):
				_tr_unlist(_car_it)
				car.queue_free()
				_car_spawn()
		_veh_pick(was)
	var bird := _tr_ready("bird")   # птица у деревни: только когда это переменилось
	if bird != _tr_bird and not riding and (get("my_bird") as Dictionary).is_empty():
		_tr_bird = bird
		if is_instance_valid(mount_node):
			_tr_unlist(_mount_it)
			mount_node.queue_free()
			mount_node = null
		_surf_mount_spawn()
	var moto_on := _veh_on(1)
	var car_on := _veh_on(0)
	# ржавый мотоцикл
	var want := moto_on and not tr_shed.is_empty() and not _veh_have(1)
	if want and not is_instance_valid(_tr_bike):
		_tr_bike = _tr_prop(1, Transform3D(Basis(Vector3.UP, atan2(-(tr_shed["sd"] as Vector3).x, -(tr_shed["sd"] as Vector3).z)) * Basis(Vector3.BACK, 0.16), _tr_at(0.5, 0.08, -0.2)), Vector3(0.5, 1.0, 1.9), "bike", 0.8)
	elif not want:
		_tr_drop(_tr_bike)
		_tr_bike = null
	# механик: пришёл, как только погасла вышка, и остаётся после починки
	want = moto_on and not d.from_start and not tr_shed.is_empty() and (_veh_have(1) and not poi_done.has("fp:moto") or _tr_freed(d.moto_after))   # fp:moto — мотоцикл дали за посылку (12r_first_parcels.gd), сарай ещё пустой
	if want and not is_instance_valid(_tr_man):
		_tr_man_make()
	elif not want:
		_tr_drop(_tr_man)
		_tr_man = null
	if moto_on and tr_shed.is_empty() and not _veh_have(1) and _tr_freed(maxi(1, d.moto_after)):
		_tr_give(1, _car_place_near(_cell_of(player.global_position)))   # сарай выключен или ему не нашлось места
	# детали: лежат с самого начала, но светятся и видны на карте, когда о них рассказали
	for p: Dictionary in tr_parts:
		want = moto_on and not _veh_have(1) and not poi_done.has(p["key"])
		if want and not is_instance_valid(p["node"]):
			_tr_part_build(p)
		elif not want:
			_tr_drop(p["node"])
			p["node"] = null
			p["beam"] = null
		var lit: bool = want and poi_done.has("veh:ask")
		if lit and p["beam"] == null and d.part_beam > 0.0:
			p["beam"] = _way_beam(p["node"], 0.6, d.part_beam, Color(1.0, 0.72, 0.35))
		_tr_mark(p["cell"], "moto_part", lit, {"part": p["i"]})
	# машина захватчиков
	want = car_on and not tr_car.is_empty() and not _veh_have(0)
	if is_instance_valid(_tr_auto) and String(_tr_auto.get_meta("file", "")) != _veh_file(0):   # выбрали другую машину
		_tr_drop(_tr_auto)
		_tr_auto = null
	if want and not is_instance_valid(_tr_auto):
		_tr_auto = _tr_prop(0, tr_car["xf"], Vector3(2.0, 1.7, 4.2) if not _car_big() else Vector3(2.3, 2.2, 4.4), "auto", 1.0)
		_tr_auto.set_meta("file", _veh_file(0))
	elif not want:
		_tr_drop(_tr_auto)
		_tr_auto = null
	if want and (tr_car["cap"] as Dictionary).is_empty():
		_tr_mark(tr_car["cell"], "car_park", true)
	elif tr_car.has("cell"):
		_tr_mark(tr_car["cell"], "car_park", false)

func _tr_mark(c: Vector2i, kind: String, on: bool, more := {}) -> void:
	for i in surf_marks.size():
		var m: Dictionary = surf_marks[i]
		if m["cell"] == c and String(m["kind"]) == kind:
			if not on:
				surf_marks.remove_at(i)
			return
	if on:
		var m := {"cell": c, "kind": kind}
		m.merge(more)
		surf_marks.append(m)

func _tr_unlist(it: Dictionary) -> void:
	interacts.erase(it)
	if cur_interact == it:
		cur_interact = {}

func _tr_drop(n: Variant) -> void:
	if not is_instance_valid(n):
		return
	var node := n as Node3D
	if node.has_meta("it"):
		_tr_unlist(node.get_meta("it"))
	node.queue_free()

func _tr_it(node: Node3D, part: String, at: Vector3, more := {}) -> void:
	var it := {"kind": "transport", "part": part, "pos": at, "node": node}
	it.merge(more)
	node.set_meta("it", it)
	interacts.append(it)

func _tr_solid(root: Node3D, at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	b.add_child(cs)
	b.position = at
	root.add_child(b)

# машина или мотоцикл, на которых ещё не поедешь: только вид и твёрдый короб
func _tr_prop(i: int, xf: Transform3D, size: Vector3, part: String, reach_y: float) -> Node3D:
	var cd := (load(_veh_file(i)) as CarDef).duplicate() as CarDef
	if i == 1:
		cd.paint = _tr().rust
		cd.trim_color = _tr().rust.darkened(0.35)
		cd.rim_color = _tr().rust.darkened(0.2)
		size *= (cd as MotoDef).size
	var root := Node3D.new()
	world_root.add_child(root)
	root.global_transform = xf
	var lk := _veh_look(cd)
	root.add_child(lk)
	lk.build(cd, _car_real())
	lk.set_lamps(false)
	_tr_solid(root, Vector3(0, size.y * 0.5, 0), size)
	_tr_it(root, part, xf.origin + Vector3(0, reach_y, 0))
	return root

func _tr_man_make() -> void:
	var at := _tr_at(1.9, 0.0, 1.9)
	at.y = _surf_h(at)
	var root := _f_person(at, tr_shed["fw"], _tr().cloth, 1)
	_tr_it(root, "man", at + Vector3(0, 1.0, 0))
	_tr_man = root

func _tr_part_build(p: Dictionary) -> void:
	var root := Node3D.new()
	world_root.add_child(root)
	root.global_position = p["pos"]
	var rust := _tr().rust
	# хлам, под которым она лежит
	_mesh_box(root, Vector3(-0.55, 0.18, -0.3), Vector3(0.9, 0.5, 0.7), Color(0.4, 0.31, 0.22))
	_mesh_box(root, Vector3(-0.5, 0.5, -0.35), Vector3(0.6, 0.14, 0.5), rust.darkened(0.2)).rotation.y = 0.5
	_tr_solid(root, Vector3(-0.55, 0.25, -0.3), Vector3(0.9, 0.7, 0.7))
	var col := rust.lightened(0.08)
	match int(p["i"]):
		0:
			for t: Array in [[0.33, 0.13, Color(0.08, 0.08, 0.08)], [0.2, 0.15, col]]:
				var m := MeshInstance3D.new()
				var cy := CylinderMesh.new()
				cy.top_radius = t[0]
				cy.bottom_radius = t[0]
				cy.height = t[1]
				m.mesh = cy
				m.material_override = _mat(t[2])
				m.position = Vector3(0.35, 0.34, 0.1)
				m.rotation = Vector3(PI * 0.5 - 0.35, 0.4, 0)
				root.add_child(m)
		1:
			_mesh_box(root, Vector3(0.35, 0.2, 0.1), Vector3(0.5, 0.4, 0.4), col)
			for k in 4:
				_mesh_box(root, Vector3(0.35, 0.44 + 0.07 * float(k), 0.1), Vector3(0.34, 0.035, 0.34), col.lightened(0.2))
			_mesh_box(root, Vector3(0.35, 0.56, 0.1), Vector3(0.22, 0.34, 0.22), col.darkened(0.2))
		_:
			_mesh_box(root, Vector3(0.35, 0.2, 0.1), Vector3(0.36, 0.3, 0.62), col)
			_mesh_box(root, Vector3(0.35, 0.38, 0.18), Vector3(0.13, 0.08, 0.13), col.lightened(0.3))
	for ch: Node in root.get_children():   # крупнее настоящего, чтобы заметить издали
		if ch is MeshInstance3D:
			(ch as Node3D).position *= 1.35
			(ch as Node3D).scale *= 1.35
	var i := int(p["i"])
	_tr_it(root, "part", (p["pos"] as Vector3) + Vector3(0.3, 0.6, 0.1), {"i": i})
	p["node"] = root

# ───── ДЕЛА ─────

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "transport":
		return super(it)
	match String(it["part"]):
		"bike": return "[E] Осмотреть ржавый мотоцикл"
		"man": return "[E] Поговорить: %s" % _tr().mechanic
		"part": return "[E] Взять деталь: %s" % _tr_part_name(int(it["i"]))
	var cp: Dictionary = tr_car["cap"]
	return "[E] Сесть за руль" if cp.is_empty() or bool(cp["done"]) else "[E] Угнать машину"

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "transport":
		super()
		return
	var it := cur_interact
	match String(it["part"]):
		"bike":
			_post_say("bye", "Ржавый мотоцикл", _tr().rusty)
		"man":
			_tr_talk()
		"part":
			_poi_opened("veh:p%d" % int(it["i"]))
			Audio.play("pickup", it["pos"])
			_log("%s, %d кг. Отнеси механику к сараю" % [_tr_part_name(int(it["i"])), int(_tr().part_kg)] if poi_done.has("veh:ask") \
				else "%s, %d кг. От мотоцикла, пригодится" % [_tr_part_name(int(it["i"])), int(_tr().part_kg)], Color(1.0, 0.85, 0.6))
			_tr_sync()
			_hero_save()
		"auto":
			_tr_steal()

func _tr_talk() -> void:
	var d := _tr()
	var who := "%s · сарай" % d.mechanic
	if _veh_have(1):
		_post_say("bye", who, d.after)
		return
	var first := not poi_done.has("veh:ask")
	_poi_opened("veh:ask")
	var left := PackedStringArray()
	var gave := false
	for p: Dictionary in tr_parts:
		var g := "veh:g%d" % int(p["i"])
		if poi_done.has(p["key"]):
			gave = gave or not poi_done.has(g)
			_poi_opened(g)
		else:
			var v: Vector2i = (p["cell"] as Vector2i) - (tr_shed["cell"] as Vector2i)
			left.append("%s: %s, %d м" % [_tr_part_name(int(p["i"])), _find_side(v).to_lower(), int(round(Vector2(v).length() * CELL / 10.0)) * 10])
	if left.is_empty():
		_post_say("bye", who, d.done)
		if cave_fade != null:   # пока чинит — темно, потом светлеет
			cave_fade.color.a = 1.0
		Audio.play("quest_turn_in")
		var fw: Vector3 = tr_shed["fw"]
		_tr_give(1, _car_on_ground(_tr_at(0.0, 0.0, 4.2), atan2(-fw.x, -fw.z)))
		_title("Мотоцикл на ходу", 3.0)
	else:
		_post_say("bye", who, (d.hello if first else (d.got + "\n" + d.wait if gave else d.wait)) + "\n" + "\n".join(left))
		if gave:
			Audio.play("quest_take")
		_tr_sync()
		_hero_save()

# машина или мотоцикл теперь свои: настоящие встают на место
func _tr_give(i: int, xf: Transform3D) -> void:
	_poi_opened(TR_KEYS[i])
	var was := _veh_i
	_veh_pick(i)
	_car_at = xf
	_car_known = true
	_car_gas = 1.0
	_veh_pick(was)
	_tr_sync()
	_hero_save()

func _tr_steal() -> void:
	var cp: Dictionary = tr_car["cap"]
	var xf: Transform3D = tr_car["xf"]
	_tr_drop(_tr_auto)
	_tr_auto = null
	_tr_give(0, _car_on_ground(xf.origin, xf.basis.get_euler().y))
	_veh_pick(0)
	if is_instance_valid(car):
		_car_toggle()
	_say(_tr().car_text, 4.0)
	if not cp.is_empty() and not bool(cp["done"]) and _tr().car_alarm:
		_cap_alarm(cp)

# ───── ВЕС ДЕТАЛЕЙ ─────

func _tr_kg() -> float:
	var n := 0
	for p: Dictionary in tr_parts:
		if poi_done.has(p["key"]) and not poi_done.has("veh:g%d" % int(p["i"])):
			n += 1
	return float(n) * _tr().part_kg if n > 0 and not _veh_have(1) else 0.0

func _cargo_pre(hv: Vector3, run: bool, delta: float) -> Vector3:
	if surface and not driving:
		var w := _tr_kg()
		if w > 0.0:
			var d := _dlv()
			hv *= maxf(d.slow_least, 1.0 - w * d.slow_per_kg)
			if run and player.is_on_floor():
				stamina = maxf(0.0, stamina - w * d.run_per_kg * delta)
	return super(hv, run, delta)

# дальние и тяжёлые посылки дают, когда есть на чём ехать (12g_delivery.gd)
func _ride_open() -> bool:
	if VEH_FILES.any(func(f: String) -> bool: return (load(f) as CarDef).enabled):
		return _veh_have(0) or _veh_have(1)
	return super()

# ───── ЗАМЕТКИ И КАДР ─────

func _goal_note(m: Dictionary) -> String:
	var t := ""
	if bool(m.get("hide", false)):
		return ""
	match String(m["kind"]):
		"moto_shed":
			t = _tr().shed_note if not _veh_have(1) else ""
		"car_park":
			t = _tr().car_note
		_:
			return super(m)
	if t == "":
		return ""
	var v := (m["cell"] as Vector2i) - _cell_of(player.global_position)
	var ds := Vector2(v).length() * CELL
	t = t.replace("{side}", GOAL_SIDES[posmod(int(round(Vector2(v).angle() / (PI * 0.25))), 8)])
	t = t.replace("{far}", "совсем рядом" if ds < 50.0 else ("неподалёку" if ds < 150.0 else "вдалеке"))
	return t.substr(0, 1).to_upper() + t.substr(1)

func _car_frame(delta: float) -> void:
	super(delta)
	_tr_t += delta
	if _tr_t < 1.0 or not surface or Game.nature_only() or try_biome != null:
		return
	_tr_t = 0.0
	if OS.has_feature("editor") and FileAccess.file_exists(TR_FILE):
		var md := FileAccess.get_md5(TR_FILE)
		if _tr_md != "" and md != _tr_md:
			Game.reread(TR_FILE)
			_log("Транспорт: новые настройки", Color(0.7, 0.9, 1.0))
		_tr_md = md
	if not tr_shed.is_empty() and not poi_done.has("veh:seen") and (tr_shed["o"] as Vector3).distance_to(player.global_position) < _tr().note_near:
		_poi_opened("veh:seen")
		for m: Dictionary in surf_marks:
			if String(m["kind"]) == "moto_shed":
				m["hide"] = false
	_tr_sync()
