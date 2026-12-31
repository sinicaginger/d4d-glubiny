extends "res://scripts/dungeon/12f_way.gd"
# ДОСТАВКА: взять груз на почте (или найти в поле), выбрать путь на карте, донести целым, получить плату и подарок.
# Правила — config/delivery.tres (DeliveryDef), грузы — config/cargo/*.tres (CargoDef).
# Груз — словарь из простых значений (так он и хранится у героя в этом мире):
#   {id, hp 0..100, to [x, y], vi (номер деревни, −1 — родная, −2 — не деревня), name, dist, lost, pos [x, z] (лежит на земле)}

const DLV_FILE := "res://config/delivery.tres"
const CARGO_DIR := "res://config/cargo/"
const SHELTER_VI := 100            # vi приютов: 100, 101 … (12i_shelters.gd)

var cargo := {}                    # что герой несёт (пусто — ничего). Посылок несколько — это та, к чьему адресату ведёт карта
var cargo_more: Array = []         # остальные за спиной. Все вместе — _cargos()
var cargo_ground: Array = []       # что лежит на земле
var route_pts: Array[Vector2i] = []
var dlv_n := 0                     # сколько доставлено
var _dlv_d: DeliveryDef
var _dlv_md := ""
var _dlv_defs := {}                # id (имя файла) → CargoDef
var _dlv_lost_made := false
var _dlv_t := 0.0
var _dlv_last := ""
var _dlv_warn := ""                # о какой порче уже сказано
var _dlv_move := false             # идёт шаг движения: падения и аварии считаются там
var _dlv_fly := true
var _dlv_dv := 0.0
var _dlv_peak := 0.0
var _dlv_air := false
var _dlv_beam: MeshInstance3D
var _dlv_node: Node3D              # груз на спине или в машине
var _dlv_node_id := ""
var _posts: Array = []             # {cell, vi, pos}
var _goal := {}                    # кто ждёт груз у вышки или другого места: {to, root, who, spot, face, done}
var _post_mode := ""               # разговор на почте: "", offers, card, bye, lost
var _post_vi := -1
var _post_words := ""
var _post_offers: Array = []
var _post_pick := {}
var _post_lost := {}
var _post_extra: Array = []        # что ещё можно на этой почте: [слова, Callable]
var _legs: Array = []              # участки пути: [клетка, клетка, трудный ли]
var _legs_len := 0.0
var _way_now: Array[Vector2i] = []   # пеший путь до места, куда нести
var _way_to := Vector2i(-1, -1)
var _way_short: Array[Vector2i] = []  # короткий, но его стерегут; пусто — такого нет или он уже свободен
var _way_bold := false             # герой сейчас идёт по короткому
var _way_at := 0                   # докуда по нему уже дошли
var _way_ms := 0
var _dmap_o := Vector2.ZERO         # большая карта: где клетка (0, 0) и сколько пикселей в клетке
var _dmap_px := 0.0
var _dmap_clip := Rect2()

func _dlv() -> DeliveryDef:
	if _dlv_d == null:
		_dlv_d = load(DLV_FILE) as DeliveryDef if ResourceLoader.exists(DLV_FILE) else DeliveryDef.new()
		if _dlv_d == null:
			_dlv_d = DeliveryDef.new()
		_dlv_scan(ResourceLoader.CACHE_MODE_REUSE)
	return _dlv_d

func _dlv_scan(mode: ResourceLoader.CacheMode) -> void:
	_dlv_defs.clear()
	for f: String in ResourceLoader.list_directory(CARGO_DIR):
		if f.ends_with(".tres"):
			var d := (Game.reread(CARGO_DIR + f) if mode == ResourceLoader.CACHE_MODE_REPLACE_DEEP else ResourceLoader.load(CARGO_DIR + f, "", mode)) as CargoDef
			if d != null:
				_dlv_defs[f.get_basename()] = d

func _dlv_on() -> bool:
	return world_on and _dlv().enabled and not Game.nature_only()

func _cargo_def(c: Dictionary) -> CargoDef:
	_dlv()
	var d: CargoDef = _dlv_defs.get(String(c.get("id", "")))
	return d if d != null else CargoDef.new()   # файл груза удалили — донесёт простой ящик

func _dlv_cell(c: Dictionary) -> Vector2i:
	var a: Array = c["to"]
	return Vector2i(int(a[0]), int(a[1]))

# ───── СОХРАНЕНИЕ (у героя в этом мире) ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["dlv"] = {"n": dlv_n, "back": cargo.duplicate(true), "more": cargo_more.duplicate(true), "ground": cargo_ground.duplicate(true), "lost": _dlv_lost_made, "won": guard_won.duplicate(true),
		"route": route_pts.map(func(p: Vector2i) -> Array: return [p.x, p.y])}

func _hero_load() -> void:
	super()
	var hs: Variant = sv.get("heroes")
	var w: Variant = (hs as Dictionary).get(_hero_id(), {}) if hs is Dictionary else {}
	var s: Dictionary = (w as Dictionary).get("dlv", {}) if w is Dictionary else {}
	dlv_n = int(s.get("n", 0))
	cargo = (s.get("back", {}) as Dictionary).duplicate(true)
	cargo_more = (s.get("more", []) as Array).duplicate(true)
	cargo_ground = (s.get("ground", []) as Array).duplicate(true)
	_dlv_lost_made = bool(s.get("lost", false))
	guard_won = (s.get("won", []) as Array).duplicate(true)
	route_pts.clear()
	for p: Array in s.get("route", []):
		route_pts.append(Vector2i(int(p[0]), int(p[1])))

# ───── НА КАРТЕ МИРА ─────

func _surf_car_spawn() -> void:
	_posts.clear()
	_dlv_beam = null
	_dlv_node = null
	_dlv_node_id = ""
	_legs.clear()
	_way_now = []
	_way_to = Vector2i(-1, -1)
	_way_short = []
	_goal = {}
	if _dlv_on():
		_dry_fill()
	if _dlv_on():
		_post_build(village_cell, -1)   # своя почта и приюты есть и без дальних деревень (world.tres → far_villages)
		for vi in surf_villages.size():
			_post_build(surf_villages[vi]["cell"], vi)
		if not surf_villages.is_empty():
			_lost_first()
		for c: Dictionary in cargo_ground:
			_ground_spawn(c)
	super()   # куда нести и кто там ждёт — в конце 12i_shelters.gd, когда стоят и приюты

# тестовый старт перенёс героя — нетронутая первая посылка ждёт рядом с новым местом
func _car_bring(c: Vector2i) -> void:
	for g: Dictionary in cargo_ground.duplicate():
		if bool(g.get("lost", false)) and not g.has("seen") and not g.has("drop") and not g.has("home"):
			_ground_remove(g)
			_lost_make(c)
			if not cargo_ground.is_empty():
				_ground_spawn(cargo_ground[-1])
			break
	super(c)

# свободная ровная клетка на расстоянии от a до b клеток; look — в какую сторону лучше
# even — только там, куда от c0 можно подойти прямо: без обрыва и воды между ними
func _dlv_spot(c0: Vector2i, a: float, b: float, look := Vector2.ZERO, even := false) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bs := INF
	var r := int(ceilf(b))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var v := Vector2(dx, dy)
			var c := c0 + Vector2i(dx, dy)
			if v.length() < a or v.length() > b or not _inb(c.x - 2, c.y - 2) or not _inb(c.x + 2, c.y + 2):
				continue
			var s := v.length() - v.normalized().dot(look) * 2.0
			if s >= bs or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1 or surf_props.has(c) or surf_road[_idx(c.x, c.y)] != 0:
				continue
			var ok := true
			for n: Vector2i in [c + Vector2i(1, 0), c + Vector2i(-1, 0), c + Vector2i(0, 1), c + Vector2i(0, -1)]:
				if not _walk(n) or absf(_fh(n) - _fh(c)) > 0.6 or (surf_props.has(n) and String(surf_props[n]) != "square"):
					ok = false
			var p := _cc(c)
			for it: Dictionary in interacts:
				if ok and Vector2((it["pos"] as Vector3).x - p.x, (it["pos"] as Vector3).z - p.z).length() < 3.0:
					ok = false
			if ok and even:
				ok = _dlv_even(c0, c)
			if ok:
				bs = s
				best = c
	return best

func _dlv_even(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	var h := _fh(a)
	for i in range(1, n + 1):
		var q := Vector2i((Vector2(a).lerp(Vector2(b), float(i) / float(n))).round())
		if absf(_fh(q) - h) > 1.0 or not _walk(q) or pool_map[_idx(q.x, q.y)] == 1:
			return false
		h = _fh(q)
	return true

func _dlv_at(c: Vector2i) -> Vector3:
	var p := _cc(c)
	p.y = _surf_raw(p.x, p.z)
	return p

func _post_build(v: Vector2i, vi: int) -> void:
	var c := _dlv_spot(v, 3.0, 11.0)
	if c.x < 0:
		c = _dlv_spot(v, 3.0, 24.0)   # у площади ровного места нет — чуть дальше
	if c.x < 0:
		return
	var d := _dlv()
	var p := _dlv_at(c)
	var to := Vector2(v - c)
	var face := Vector3(signf(to.x), 0, 0) if absf(to.x) > absf(to.y) else Vector3(0, 0, signf(to.y))
	var who := p + face * 1.25 + Vector3(-face.z, 0, face.x) * 0.4
	var tall := 3.0
	if d.own_model != null or d.post_fairy:
		who = p + face * 1.5 + Vector3(face.z, 0, -face.x) * 1.15   # сбоку от прилавка, под вывеской
		tall = 5.7
		_post_house(p, face)
	else:
		_post_shed(p, face)
	who.y = _surf_h(who)
	_f_person(who, face, d.post_cloth)
	var lab := _label3d(d.post_name, Color(0.8, 0.95, 1.0), 0.0, 44)
	lab.position = p + Vector3(0, tall, 0)
	world_root.add_child(lab)
	surf_props[c] = "post"
	interacts.append({"kind": "post", "pos": who + Vector3(0, 1.0, 0), "vi": vi, "node": lab})
	_posts.append({"cell": c, "vi": vi, "pos": who})

# домик почты (scripts/common/post_house.gd) или своя модель
var _post_mesh: Array = []   # [вид, меш домика, меш мелочей]: один на все деревни
func _post_house(p: Vector3, face: Vector3) -> void:
	var d := _dlv()
	var root := Node3D.new()
	root.position = p
	root.rotation.y = atan2(face.x, face.z)
	world_root.add_child(root)
	if d.own_model != null:
		root.add_child(d.own_model.instantiate())
	else:
		var key := [d.post_wood, d.post_roof, d.post_owl]
		if _post_mesh.is_empty() or _post_mesh[0] != key:
			if _lk_mat == null:
				_lk_prepare()
			_post_mesh = [key, PostHouse.house(d.post_wood, d.post_roof, _lk_mat), PostHouse.things(d.post_wood, d.post_owl, _lk_mat)]
		for k in [1, 2]:
			var mi := MeshInstance3D.new()
			mi.mesh = _post_mesh[k]
			if k == 2:
				mi.visibility_range_end = 70.0   # письма и сова издалека не видны
			root.add_child(mi)
		if d.post_lights:
			var warm := Color(1.0, 0.75, 0.45)
			_mesh_box(root, PostHouse.LAMP, Vector3(0.2, 0.28, 0.2), warm, 3.0)
			_find_lamp(root, 0.0, warm, 1.6, 9.0).position = PostHouse.LAMP + Vector3(0.0, -0.3, 0.5)
			_find_lamp(root, 0.0, warm, 1.3, 4.0).position = PostHouse.INSIDE
	_static_box(p + Vector3(0, 1.3, 0) - face * 0.3, Vector3(2.0, 3.4, 2.0))
	_static_box(p + Vector3(0, 0.6, 0) + face * 0.85 + Vector3(face.z, 0, -face.x) * -0.31, (Vector3(face.z, 0, face.x) * 1.8 + face * 0.7).abs() + Vector3(0, 0.6, 0))

# прежний навес на столбах
func _post_shed(p: Vector3, face: Vector3) -> void:
	var d := _dlv()
	var side := Vector3(-face.z, 0, face.x)
	var box := func(at: Vector3, sz: Vector3, col: Color) -> void:   # at: x вбок, y вверх, z вперёд
		var o := p + side * at.x + Vector3(0, at.y, 0) + face * at.z
		var h := (side * sz.x + face * sz.z).abs() * 0.5
		_vox_box(o - Vector3(h.x, 0, h.z), o + Vector3(h.x, sz.y, h.z), col)
	_vox_begin()
	_rl_as("plain")   # остаётся из кубиков и в реалистичном виде
	box.call(Vector3(0, -0.4, 0), Vector3(2.4, 0.55, 1.5), d.post_wood.darkened(0.15))
	for sx: float in [-1.1, 1.1]:
		box.call(Vector3(sx, 0.1, -0.6), Vector3(0.12, 2.3, 0.12), d.post_wood)
		box.call(Vector3(sx, 0.1, 0.6), Vector3(0.12, 2.0, 0.12), d.post_wood)
	for k in 4:   # навес уступами
		box.call(Vector3(0, 2.4 - 0.1 * float(k), -0.75 + 0.5 * float(k)), Vector3(2.8, 0.12, 0.52), d.post_roof.darkened(0.08 * float(k % 2)))
	box.call(Vector3(-0.55, 0.15, -0.3), Vector3(0.7, 0.5, 0.5), Color(0.66, 0.5, 0.32))
	box.call(Vector3(-0.5, 0.65, -0.3), Vector3(0.45, 0.35, 0.4), Color(0.75, 0.62, 0.42))
	box.call(Vector3(0.45, 0.15, -0.4), Vector3(0.5, 0.75, 0.35), Color(0.5, 0.55, 0.45))
	box.call(Vector3(0.45, 0.45, -0.4), Vector3(0.52, 0.08, 0.37), Color(0.85, 0.7, 0.35))
	_rl_as()
	_vox_flush()
	_static_box(p + Vector3(0, 0.4, 0), (side * 2.4 + face * 1.4).abs() + Vector3(0, 1.2, 0))

# самая первая посылка: в деревню, а если дальних деревень нет — в приют (зовёт 12i_shelters.gd, когда приюты стоят)
func _lost_first() -> void:
	if not _dlv_lost_made and _dlv().lost_parcel and dlv_n == 0:
		_lost_make(start_cell)

func _lost_make(near: Vector2i) -> void:
	var id := ""
	for k: String in _dlv_defs:
		if (_dlv_defs[k] as CargoDef).lost and (_dlv_defs[k] as CargoDef).enabled:
			id = k
	if id == "":
		return
	var want := _dlv().lost_dist / CELL
	var look := Vector2(wild_dir) if wild_now else Vector2.ZERO
	var c := _dlv_spot(near, maxf(1.5, want - 1.0), want + 5.0, look, true)
	if c.x < 0:   # вокруг одни обрывы — хоть где-нибудь рядом
		c = _dlv_spot(near, maxf(1.5, want - 1.0), want + 5.0, look)
	var dest := _dlv_dests(near, "village" if not surf_villages.is_empty() else "shelter", -8)
	if c.x < 0 or dest.is_empty():
		return
	var g := _cargo_new(id, dest[0])
	var p := _cc(c)
	g["lost"] = true
	g["pos"] = [p.x, p.z]
	cargo_ground.append(g)
	_dlv_lost_made = true

func _ground_spawn(c: Dictionary) -> void:
	var a: Array = c["pos"]
	var p := Vector3(float(a[0]), 0, float(a[1]))
	p.y = _surf_raw(p.x, p.z)
	var n := _cargo_mesh(_cargo_def(c))
	n.position = p
	n.rotation.y = float(hash(int(p.x)) % 6)
	world_root.add_child(n)
	interacts.append({"kind": "cargo", "pos": p + Vector3(0, 0.9, 0), "cargo": c, "node": n})

func _ground_remove(c: Dictionary) -> void:
	for i in range(cargo_ground.size() - 1, -1, -1):
		if is_same(cargo_ground[i], c):
			cargo_ground.remove_at(i)
	for i in range(interacts.size() - 1, -1, -1):
		if interacts[i].has("cargo") and is_same(interacts[i]["cargo"], c):
			if is_instance_valid(interacts[i]["node"]):
				(interacts[i]["node"] as Node).queue_free()
			interacts.remove_at(i)
	cur_interact = {}

# груз несут не в деревню, а к вышке или другому месту: там его ждёт человек у помоста с фонарём.
# Поставил груз на землю — человек остаётся, донёс — груз стоит на помосте, пока мир не построят заново
func _goal_box() -> void:
	for i in range(interacts.size() - 1, -1, -1):
		if String(interacts[i]["kind"]) == "cargo_in":
			interacts.remove_at(i)
	if cargo.is_empty() or int(cargo["vi"]) != -2 or not surface:
		return
	var to := _dlv_cell(cargo)
	if not _goal.is_empty() and _goal["to"] == to and _goal.has("done") and is_instance_valid(_goal["root"]) and (_goal["who"] as Vector3).distance_to(player.global_position) < 60.0:
		_goal.erase("done")   # сюда же несут ещё одну: ждёт тот же человек
	if _goal.is_empty() or _goal["to"] != to or _goal.has("done") or not is_instance_valid(_goal["root"]):
		# кому только что отдали, не исчезает на глазах
		if not _goal.is_empty() and is_instance_valid(_goal["root"]) and not (_goal.has("done") and (_goal["who"] as Vector3).distance_to(player.global_position) < 60.0):
			(_goal["root"] as Node).queue_free()
		_goal_build(to)
	interacts.append({"kind": "cargo_in", "pos": (_goal["who"] as Vector3) + Vector3(0, 1.0, 0)})

func _goal_build(to: Vector2i) -> void:
	var d := _dlv()
	var c := _dlv_spot(to, 1.5, 6.0)
	if c.x < 0:
		c = _dlv_spot(to, 1.5, 16.0)
	if c.x < 0:
		c = to
	var p := _dlv_at(c)
	var away := Vector2(c - to)   # лицом от вышки
	var face := Vector3(0, 0, 1)
	if away != Vector2.ZERO:
		face = Vector3(signf(away.x), 0, 0) if absf(away.x) > absf(away.y) else Vector3(0, 0, signf(away.y))
	var side := Vector3(-face.z, 0, face.x)
	var root := Node3D.new()
	world_root.add_child(root)
	var spot := p + side * -0.55   # куда встанет груз
	var who := p + side * 0.55
	who.y = _surf_h(who)
	var box := func(at: Vector3, sz: Vector3, col: Color) -> void:   # at: x вбок, y вверх, z вперёд
		var o := spot + side * at.x + Vector3(0, at.y, 0) + face * at.z
		var h := (side * sz.x + face * sz.z).abs() * 0.5
		_vox_box(o - Vector3(h.x, 0, h.z), o + Vector3(h.x, sz.y, h.z), col)
	_vox_begin()
	_rl_as("plain")
	box.call(Vector3(0, -0.4, 0), Vector3(1.0, 0.65, 0.9), d.post_wood)
	box.call(Vector3(-0.4, 0.25, -0.35), Vector3(0.12, 1.9, 0.12), d.post_wood.darkened(0.2))
	box.call(Vector3(-0.2, 2.05, -0.35), Vector3(0.5, 0.1, 0.1), d.post_wood.darkened(0.2))
	_rl_as()
	_f_person(who, face, d.goal_cloth, 1).reparent(root)   # убирается вместе с местом
	_vox_flush(root)
	var warm := Color(1.0, 0.75, 0.45)
	var lamp := spot + face * -0.35 + Vector3(0, 1.85, 0)
	_mesh_box(root, lamp, Vector3(0.2, 0.28, 0.2), warm, 3.0)
	var l := _find_lamp(root, 0.0, warm, 2.0, 10.0)
	l.position = lamp + face * 0.4
	_goal = {"to": to, "root": root, "who": who, "spot": spot + Vector3(0, 0.25, 0), "face": face}

# где стоит тот, кому отдавать груз (INF — такого места в мире нет)
func _goal_pos() -> Vector3:
	if cargo.is_empty():
		return Vector3.INF
	if int(cargo["vi"]) == -2:
		return _goal["who"] if not _goal.is_empty() and _goal["to"] == _dlv_cell(cargo) else Vector3.INF
	for p: Dictionary in _posts:
		if int(p["vi"]) == int(cargo["vi"]):
			return p["pos"]
	return Vector3.INF

func _goal_who(_vi: int) -> String:   # имя смотрителя приюта → 12i_shelters.gd
	return _dlv().goal_who if int(cargo.get("vi", -1)) == -2 else _dlv().post_who

# Мир перестроили (биомы, горы, число деревень) — деревни и приюты встали на другие клетки. Груз помнит, куда его несут,
# по названию: такого места больше нет — его ждут в ближайшем к старому
func _dlv_aim_all() -> void:
	for g: Dictionary in cargo_ground:
		_dlv_aim(g)
	for q: Dictionary in quest_board + quests:
		if String(q["kind"]) == "deliver":
			_dlv_aim(q["cargo"])
		elif String(q["kind"]) in ["clear", "delve", "free"]:   # место могли переименовать: в задании — нынешнее название
			q["title"] = _quest_place(q)
	for c: Dictionary in _cargos():
		if _dlv_aim(c):
			_log(_dlv().moved.replace("{to}", _dlv_place(c)), Color(1.0, 0.85, 0.6))

# как сейчас зовут место из задания
func _quest_place(q: Dictionary) -> String:
	if String(q["kind"]) == "free":
		for p: Dictionary in captured_places:
			if String(p["key"]) == String(q["loc"]):
				return (p["def"] as CapturedDef).title
		return String(q["title"])
	var l := _loc_def(String(q["loc"]))
	return l.title if l != null else String(q["title"])

# true — теперь это другое место
func _dlv_aim(c: Dictionary) -> bool:
	var vi := int(c["vi"])
	var kind := "shelter" if vi >= SHELTER_VI else ("village" if vi != -2 else _cargo_def(c).to)
	var all := _dlv_places(kind)
	if all.is_empty():
		all = _dlv_places("village") + _dlv_places("shelter")
	if all.is_empty():
		return false
	var same := all.filter(func(o: Dictionary) -> bool: return String(o["name"]) == String(c["name"]))
	var was := _dlv_cell(c)
	if same.is_empty():   # переименовали, а стоит там же — это то же место
		same = all.filter(func(o: Dictionary) -> bool: return o["cell"] == was)
	var best := {}
	for o: Dictionary in (same if not same.is_empty() else all):
		if best.is_empty() or Vector2((o["cell"] as Vector2i) - was).length() < Vector2((best["cell"] as Vector2i) - was).length():
			best = o
	var at: Vector2i = best["cell"]
	if Vector2(at - was).length() > 12.0:   # место отодвинулось — и плата за дорогу другая
		var a: Array = c.get("pos", [])
		var here := _cell_of(Vector3(float(a[0]), 0, float(a[1]))) if a.size() == 2 else start_cell
		c["dist"] = maxf(float(c["dist"]), Vector2(at - here).length() * CELL)
	c["to"] = [at.x, at.y]
	c["vi"] = int(best["vi"])
	c["name"] = String(best["name"])
	return same.is_empty()

# ───── ЧТО, КУДА, ЗА СКОЛЬКО ─────

# места, куда можно нести из клетки: [{cell, vi, name, dist}], подходящие по расстоянию — первыми, ближние вперёд
func _dlv_dests(from: Vector2i, kind: String, skip_vi: int) -> Array:
	var d := _dlv()
	var out := _dlv_places(kind, skip_vi)
	var good: Array = []
	var lo := _dist_lo()
	var hi := maxf(lo, (minf(d.foot_dist, d.dist_max) if _dlv_early() else d.dist_max) * d.way_far)
	if d.way_dry:   # на остров и за отвесные скалы не посылают, если есть куда ещё
		var dry := out.filter(func(o: Dictionary) -> bool: return _dry_ok(o["cell"]))
		if not dry.is_empty():
			out = dry
	var cool := _umb_wait() and not _has_umbrella()   # без зонтика в пески не посылают
	if cool:
		var shady := out.filter(func(o: Dictionary) -> bool: return not _hot_cell(o["cell"]))
		if not shady.is_empty():
			out = shady
	for o: Dictionary in out:
		o["dist"] = Vector2((o["cell"] as Vector2i) - from).length() * CELL
		if float(o["dist"]) >= lo and float(o["dist"]) <= hi:
			good.append(o)
	if cool and skip_vi != -9 and good.size() > 1:   # и через пески тоже; если иначе никак — туда, где их меньше
		var least := 1 << 30
		for o: Dictionary in good:
			o["hot"] = _hot_way(from, o["cell"])
			least = mini(least, int(o["hot"]))
		good = good.filter(func(o: Dictionary) -> bool: return int(o["hot"]) <= maxi(least, 3))
	if d.way_dry and _dlv_early() and skip_vi != -9 and good.size() > 1:   # и не в такой обход, что легче махнуть рукой
		var near := good.filter(func(o: Dictionary) -> bool: return _way_fair(from, o["cell"]))
		if near.is_empty():   # все в обход — туда, где он короче
			good.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _dry_len(_dry_way(from, a["cell"])) < _dry_len(_dry_way(from, b["cell"])))
			near = good.slice(0, 1)
		good = near
	if _dlv_early() and good.size() > 2:   # из них — где враги слабее
		good.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _land_level(a["cell"]) < _land_level(b["cell"]))
		good = good.slice(0, maxi(2, (good.size() + 1) / 2))
	if d.way_hard > 0 and not good.is_empty():   # из них — те, до которых есть что преодолеть
		var top := 0
		for o: Dictionary in good:
			o["trial"] = int(_way_trial(from, o["cell"])["n"])
			top = maxi(top, int(o["trial"]))
		good = good.filter(func(o: Dictionary) -> bool: return int(o["trial"]) >= mini(top, d.way_hard))
	var by := func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"])
	good.sort_custom(by)
	if not good.is_empty():
		return good
	var off := func(o: Dictionary) -> float: return maxf(lo - float(o["dist"]), float(o["dist"]) - hi)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return off.call(a) < off.call(b))
	return out.slice(0, 2)

# есть ли на чём ехать: до этого зовут только туда, куда дойдёшь пешком. Транспорт, который открывается по игре,
# отвечает здесь сам (переопределить дальше по цепочке)
func _ride_open() -> bool:
	return dlv_n >= _dlv().foot_n

# начало игры: ехать не на чем или первые доставки ещё не сделаны. Зовут недалеко и дают лёгкое, даже если мотоцикл есть сразу
func _dlv_early() -> bool:
	return not _ride_open() or dlv_n < _dlv().foot_n

# пешая дорога есть, не идёт через захваченный двор и не длиннее прямой больше чем в way_round раз
func _way_fair(a: Vector2i, b: Vector2i) -> bool:
	var w := _dry_way(a, b)
	return not w.is_empty() and not _dry_raid(w) and _dry_len(w) <= Vector2(b - a).length() * CELL * _dlv().way_round + 40.0

# ближе посылки не носят, м. На маленькой карте дальше трети её стороны не уйти
func _dist_lo() -> float:
	return minf(_dlv().dist_min * _dlv().way_far, float(mini(MAP_W, MAP_H)) * CELL * 0.35)

# все такие места в мире: [{cell, vi, name}]
func _dlv_places(kind: String, skip_vi := -9) -> Array:
	var out: Array = []
	if kind == "village" or kind == "shelter":
		for p: Dictionary in _posts:
			if int(p["vi"]) != skip_vi and (int(p["vi"]) >= SHELTER_VI) == (kind == "shelter"):
				out.append({"cell": p["cell"], "vi": p["vi"], "name": _dlv_village(int(p["vi"]))})
	else:
		for m: Dictionary in surf_marks:
			if String(m["kind"]) == kind:
				out.append({"cell": m["cell"], "vi": -2, "name": _dlv_mark_name(m)})
	return out

func _dlv_village(vi: int) -> String:
	return String((surf_villages[vi] as Dictionary)["name"]) if vi >= 0 and vi < surf_villages.size() else _dlv().home_name

func _dlv_mark_name(m: Dictionary) -> String:
	if m.has("name"):
		return String(m["name"])
	match String(m["kind"]):
		"tower": return "старая вышка"
		"cave": return "вход в пещеру"
	return "место на карте"

func _cargo_new(id: String, o: Dictionary) -> Dictionary:
	var c: Vector2i = o["cell"]
	return {"id": id, "hp": 100.0, "to": [c.x, c.y], "vi": int(o["vi"]), "name": String(o["name"]), "dist": float(o["dist"])}

# посылки на выбор: одни и те же, пока что-нибудь не доставлено
# можно ли сейчас просить отнести такой груз (12i2_growth.gd)
func _cargo_offered(_cd: CargoDef) -> bool:
	return true

func _dlv_make_offers(from: Vector2i, vi: int, n: int) -> Array:
	_dlv()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(surf_loc.get("seed", 1)), vi, dlv_n, "dlv"])
	var out: Array = []
	var pool: Array[String] = []
	for k: String in _dlv_defs:
		var cd: CargoDef = _dlv_defs[k]
		if cd.enabled and cd.share > 0.0 and not cd.lost and _cargo_offered(cd) and (not _dlv_early() or cd.kg <= _dlv().foot_kg):
			pool.append(k)
	var used := {}
	var cool := _umb_wait() and not _has_umbrella()
	var hot := {}   # без зонтика через пески не посылают; такая посылка — только если других нет вовсе
	while out.size() < n and not pool.is_empty():
		var sum := 0.0
		for k in pool:
			sum += (_dlv_defs[k] as CargoDef).share
		var x := rng.randf() * sum
		var id := pool[-1]
		for k in pool:
			x -= (_dlv_defs[k] as CargoDef).share
			if x <= 0.0:
				id = k
				break
		pool.erase(id)
		var ds := _dlv_dests(from, (_dlv_defs[id] as CargoDef).to, vi).filter(func(o: Dictionary) -> bool: return not used.has(o["cell"]))
		if ds.is_empty():
			ds = _dlv_dests(from, (_dlv_defs[id] as CargoDef).to, vi)
		if cool:
			var shady := ds.filter(func(o: Dictionary) -> bool: return not _hot_cell(o["cell"]) and _hot_way(from, o["cell"]) <= 3)
			if shady.is_empty() and not ds.is_empty() and hot.is_empty():
				hot = _cargo_new(id, ds[0])
			ds = shady
		if ds.is_empty():
			continue
		var o: Dictionary = ds[rng.randi() % ds.size()]
		used[o["cell"]] = true
		out.append(_cargo_new(id, o))
	if out.is_empty() and not hot.is_empty():
		out.append(hot)
	if vi != -9 and _dlv().rich and dlv_n >= _dlv().rich_after and out.size() > 1:   # одна из посылок — дорогая
		var at := 0   # та, что идёт в самую слабую землю: засаду должно быть можно побить
		for i in out.size():
			if _land_level(_dlv_cell(out[i])) < _land_level(_dlv_cell(out[at])):
				at = i
		(out[at] as Dictionary)["rich"] = true
	return out

func _cargo_pay(c: Dictionary, hp: float) -> Vector2i:
	var d := _dlv()
	var cd := _cargo_def(c)
	var k := d.reward * (d.rich_pay if bool(c.get("rich", false)) else 1.0) * lerpf(d.pay_least, 1.0, clampf(hp / 100.0, 0.0, 1.0))
	var way := float(c["dist"]) / 100.0 * (1.0 + cd.kg / 40.0)
	return Vector2i(int(round((way * d.gold_per_100m + cd.gold) * k)), int(round(float(_xp_worth("cargo", int(round(way * d.xp_per_100m + cd.xp)), way, _land_level(_dlv_cell(c)))) * k)))

func _dlv_side(c: Dictionary, from: Vector2i) -> String:
	return GOAL_SIDES[posmod(int(round(Vector2(_dlv_cell(c) - from).angle() / (PI * 0.25))), 8)]

func _dlv_fmt(t: String, c: Dictionary, from: Vector2i) -> String:
	var s := t.replace("{to}", String(c["name"])).replace("{side}", _dlv_side(c, from))
	return s

func _dlv_place(c: Dictionary) -> String:
	return ("деревня " if int(c["vi"]) != -2 and int(c["vi"]) < SHELTER_VI else "") + String(c["name"])

func _cargo_fear(cd: CargoDef) -> Array[String]:
	var fear: Array[String] = []
	if cd.fragile >= 2.0:
		fear.append("ударов")
	if cd.wet > 0.0:
		fear.append("воды")
	if cd.heat > 0.0:
		fear.append("жары")
	if cd.cold > 0.0:
		fear.append("мороза")
	return fear

# кого можно встретить: top — самый высокий уровень земли по дороге
func _card_foes(top: int) -> String:
	return "\n" + ("Места там опасные." if top > _might() + 5 else ("Встретить могут всякое." if top >= _might() - 5 else "Дорога тихая."))

# карточка груза: куда, через какие земли, чего боится, сколько заплатят
func _cargo_card(c: Dictionary, from: Vector2i, who: String) -> Dictionary:
	var cd := _cargo_def(c)
	var to := _dlv_cell(c)
	var lands: Array[String] = []
	var top := 0
	var n := maxi(1, int(Vector2(to - from).length() / 4.0))
	for k in n + 1:
		var q := Vector2i(Vector2(from).lerp(Vector2(to), float(k) / float(n)).round())
		var t := String(_surf_biome_at(q).title)
		if t != "" and not lands.has(t):
			lands.append(t)
		top = maxi(top, _land_level(q))
	var way := "Куда: %s, %s. По прямой %d м." % [_dlv_place(c), _dlv_side(c, from), int(round(float(c["dist"]) / 10.0)) * 10]
	if not lands.is_empty():
		way += "\nПо пути: %s." % ", ".join(lands).to_lower()
	var plan := _guard_plan(from, to, bool(c.get("rich", false)))
	if _dlv_quiet() and _dlv().card_quiet != "" and _dlv().way_dry and not _dry_way(from, to).is_empty():
		way += "\n" + _dlv().card_quiet
	else:
		way += _card_foes(top)
	way += _card_more(from, to) + _card_guards(plan)
	if not cargo.is_empty() and _dlv().weight > 0.0:
		way += "\n" + (_dlv().card_with.replace("{kg}", str(int(round(_carry_felt(c))))) if _carry_ok(c) else _dlv().carry_heavy)
	var fear := _cargo_fear(cd)
	var pay := _cargo_pay(c, 100.0)
	return {"map": _card_map(from, to, String(c["name"]), plan), "map_open": _dlv().card_map_open, "title": cd.title + (" · " + _dlv().rich_word if bool(c.get("rich", false)) else ""), "giver": who, "ask": "«%s»" % _dlv_fmt(cd.ask if cd.ask != "" else cd.note, c, from), "task": way,
		"bring": "%s кг%s%s" % [String.num(cd.kg, 1).trim_suffix(".0"), _dlv().card_strong.replace("{kg}", str(int(round(_cargo_felt(cd.kg * _dlv().weight * _gift("light")))))) if _strong_kg() >= 1.0 and _dlv().weight > 0.0 else "", ("  ·  боится: " + ", ".join(fear)) if not fear.is_empty() else "  ·  выдержит многое"],
		"reward": "%d золота%s, если донести целым" % [pay.x, _xp_txt(pay.y, " · ")]}

# карта в карточке: тот же рисунок, что на большой карте, откуда и куда нести и пешая дорога
func _card_map(from: Vector2i, to: Vector2i, title: String, plan := {}) -> Dictionary:
	var d := _dlv()
	if not d.card_map or not surface or _map_look().is_empty():
		return {}
	var way: Array[Vector2i] = []
	if d.way_line:
		way = _dry_way(from, to)
	var box := Rect2(Vector2(from), Vector2.ONE).expand(Vector2(to) + Vector2.ONE)
	for c: Vector2i in way:
		box = box.expand(Vector2(c))
	var short: Array[Vector2i] = []
	var foes: Array = []
	if d.way_line and not plan.is_empty():
		if bool(plan["open"]):
			way = plan["short"]
		else:
			short = plan["short"]
		foes = (plan["spots"] as Array).map(func(s: Dictionary) -> Vector2i: return s["at"])
	for c: Vector2i in short:
		box = box.expand(Vector2(c))
	var side := maxf(box.size.x, box.size.y) * 1.25 + 16.0
	var spots: Array = []
	for p: Dictionary in _posts:
		var vi := int(p["vi"])
		if p["cell"] != to and (vi < SHELTER_VI or d.shelter_on_map or poi_done.has("dlv%d" % vi)):
			spots.append([p["cell"], _dlv_village(vi)])
	return {"look": _map_look(), "cells": Vector2(MAP_W, MAP_H), "names": d.card_map_zoom,
		"view": Rect2(box.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side) if d.card_map_zoom else Rect2(0, 0, MAP_W, MAP_H),
		"from": from, "to": to, "title": title, "way": way, "short": short, "foes": foes, "hard_color": d.hard_color, "spots": spots, "goal_color": d.goal_color, "route_color": d.route_color}

# короткая дорога и засады словами: насколько короче и по силам ли те, кто там стоит
func _card_guards(plan: Dictionary) -> String:
	var d := _dlv()
	var out := ""
	var top := {true: 0, false: 0}
	for s: Dictionary in plan["spots"]:
		top[s["short"]] = maxi(top[s["short"]], int(s["lvl"]) + d.guard_level)
	var short: Array[Vector2i] = plan["short"]
	if not short.is_empty():
		var m := str(int(round(_dry_len(short) / 10.0)) * 10)
		out += "\n" + (d.card_open if bool(plan["open"]) else d.card_short + " " + _guard_word(top[true])).replace("{m}", m)
	if int(top[false]) > 0:
		out += "\n" + d.card_rich + " " + _guard_word(top[false])
	return out

func _guard_word(lv: int) -> String:
	var d := _dlv()
	# отряд опаснее одиночки своего уровня, поэтому «по силам» — это уровень не выше твоего
	return d.guard_weak if lv < _might() - 4 else (d.guard_even if lv <= _might() else (d.guard_strong if lv <= _might() + 4 else d.guard_deadly))

# что встретится у прямой дороги: ночлег, заправки, захваченные земли
func _card_more(from: Vector2i, to: Vector2i) -> String:
	var d := _dlv()
	var fuel := 0
	var bad := false
	for m: Dictionary in surf_marks:
		var k := String(m["kind"])
		if k != "fuel" and k != "captured":
			continue
		var c: Vector2i = m["cell"]
		var off := Vector2(c).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(c), Vector2(from), Vector2(to)))
		if k == "fuel" and off < 20.0:
			fuel += 1
		elif k == "captured" and off < float(m.get("radius", 6)) + 4.0 and not bool(m.get("done", false)) and not poi_done.has(String(m.get("poi", "-"))):
			bad = true
	var t := _way_trial(from, to)
	var what: Array[String] = []
	for w: Array in [["cliffs", "обрывы"], ["water", "глубокая вода"], ["climbs", "крутые подъёмы"], ["woods", "чаща"]]:
		if int(t[w[0]]) > 0:
			what.append("%s (%d)" % [w[1], int(t[w[0]])])
	var dry := ""
	if d.way_dry:
		var w := _dry_way(from, to)
		dry = d.card_wet if w.is_empty() else d.card_round.replace("{m}", str(int(round(_dry_len(w) / 10.0)) * 10))
	return ("\n" + d.card_hard.replace("{what}", ", ".join(what)) if not what.is_empty() and d.card_hard != "" else "") + ("\n" + dry if dry != "" else "") + ("\n" + d.card_captured if bad else "") + ("\n" + d.card_fuel % fuel if fuel > 0 else "")

# ───── РАЗГОВОР НА ПОЧТЕ (то же окно, что у жителей) ─────

func _interact_text(it: Dictionary) -> String:
	match String(it["kind"]):
		"post":
			if not _cargo_for(int(it["vi"])).is_empty():
				return "[E] Отдать: %s" % _cargo_names(_cargo_for(int(it["vi"])))
			return "[E] %s: взять груз" % _dlv().post_name if _cargos().size() < _dlv().carry_n else "[E] %s" % _dlv().post_name
		"cargo":
			var c: Dictionary = it["cargo"]
			return "[E] %s: %s" % ["Осмотреть" if bool(c.get("lost", false)) else "Поднять", _cargo_def(c).title]
		"cargo_in":
			return "[E] Отдать: %s" % _cargo_names(_cargo_for(-2)) if not cargo.is_empty() else ""
	return super(it)

func _interact() -> void:
	var it := cur_interact
	match String(it.get("kind", "")):
		"post":
			_post_open(int(it["vi"]))
		"cargo":
			_cargo_look(it["cargo"])
		"cargo_in":
			_cargo_hand(-2)
		_:
			super()

func _post_say(mode: String, who: String, text: String, choices: Array = []) -> void:
	_post_mode = mode
	if talk_ui == null:
		_say(text, 4.0)
		_post_mode = ""
		return
	if scr != "talk":
		_set_scr("talk")
	talk_ui.speed = _wdef().npc_type_speed
	if talk_ui.has_method("portrait"):
		talk_ui.portrait(null)
	talk_ui.say(who, text, choices)

func _post_title() -> String:
	return "%s · %s" % [_dlv().post_who, _dlv_village(_post_vi)]

func _post_open(vi: int) -> void:
	var d := _dlv()
	_post_vi = vi
	_post_offers = []
	_post_extra = _post_more(vi)
	_post_words = _post_hello(vi)
	if _cargo_hand(vi):
		return
	if not cargo.is_empty() and _cargos().size() >= d.carry_n:
		_post_words = d.post_busy
		_post_talk()
		return
	var from := _cell_of(player.global_position)
	var mine := _cargos() + cargo_ground   # уже взятое второй раз не предложат
	_post_offers = _dlv_make_offers(from, vi, d.offers).filter(func(o: Dictionary) -> bool:
		return not mine.any(func(c: Dictionary) -> bool: return c["id"] == o["id"] and c["name"] == o["name"]))
	if _post_offers.is_empty():
		_post_words = d.post_none
	_post_talk()

# предложить можно хоть что-то — с выбором, иначе просто слова
func _post_talk() -> void:
	if _post_offers.is_empty() and _post_extra.is_empty():
		_post_say("bye", _post_title(), _post_words)
	else:
		_post_ask()

func _post_hello(_vi: int) -> String:
	return _dlv().post_hello

func _post_more(_vi: int) -> Array:
	return []   # → 12i_shelters.gd

func _post_ask() -> void:
	if _post_mode == "lost" or (_post_offers.is_empty() and _post_extra.is_empty()):
		_talk_close()
		return
	var ch: Array = []
	for c: Dictionary in _post_offers:
		ch.append("%s%s  ·  %s, %d м" % [_cargo_def(c).title, "  ·  " + _dlv().rich_word if bool(c.get("rich", false)) else "", _dlv_place(c), int(round(float(c["dist"]) / 10.0)) * 10])
	for e: Array in _post_extra:
		ch.append(e[0])
	ch.append(_dlv().post_take)
	_post_say("offers", _post_title(), _post_words, ch)

func _talk_step(st: String) -> void:
	if _post_mode != "":
		_post_ask()   # «назад» с карточки
		return
	super(st)

func _talk_next() -> void:
	if _post_mode != "":
		_talk_close()
		return
	super()

func _talk_choice(i: int) -> void:
	match _post_mode:
		"":
			super(i)
		"offers":
			var ex := i - _post_offers.size()
			if i < 0 or ex >= 0:
				_talk_close()
				if ex >= 0 and ex < _post_extra.size():
					((_post_extra[ex] as Array)[1] as Callable).call()
				return
			_post_pick = _post_offers[i]
			talk_ui.card(_cargo_card(_post_pick, _cell_of(player.global_position), _post_title()), true, "")
		"lost":
			_talk_close()
			if i == 0 and _carry_ok(_post_lost):
				_ground_remove(_post_lost)
				_cargo_take(_post_lost)

func _talk_accept() -> void:
	if _post_mode == "":
		super()
		_dlv_adopt()
		return
	var c := _post_pick
	_post_pick = {}
	if not c.is_empty() and not _carry_ok(c):   # не поднять — пусть выберет другую
		_post_words = _dlv().carry_heavy
		_post_ask()
		return
	_talk_close()
	if not c.is_empty():
		_cargo_take(c)

func _talk_close() -> void:
	_post_mode = ""
	super()

# ───── ВЗЯТЬ, ПОСТАВИТЬ, ОТДАТЬ ─────

func _cargo_look(c: Dictionary) -> void:
	if not _carry_ok(c):
		_say(_dlv().post_busy if _cargos().size() >= _dlv().carry_n else _dlv().carry_heavy, 2.5)
		return
	var cd := _cargo_def(c)
	var note := _dlv().drop_note if c.has("drop") else cd.note
	if bool(c.get("lost", false)) and note != "" and talk_ui != null and not c.has("seen_note"):
		_post_lost = c
		c["seen"] = true
		var d := _dlv()
		_post_say("lost", d.lost_who, _dlv_fmt(note, c, _cell_of(player.global_position)), [d.lost_yes, d.lost_no])
		return
	var at := _ground_at(c)
	var pile := [c]
	if c.has("from") and not c.has("drop"):   # своё: ставили вместе — вместе и поднимаем
		pile.append_array(cargo_ground.filter(func(g: Dictionary) -> bool:
			return not is_same(g, c) and g.has("from") and not g.has("drop") and _ground_at(g).distance_to(at) < 3.5))
	for g: Dictionary in pile:
		if _carry_ok(g):
			_ground_remove(g)
			_cargo_take(g)

func _ground_at(c: Dictionary) -> Vector2:
	var a: Array = c["pos"]
	return Vector2(float(a[0]), float(a[1]))

# ───── НЕСКОЛЬКО ПОСЫЛОК СРАЗУ ─────

func _cargos() -> Array:
	return [] if cargo.is_empty() else [cargo] + cargo_more

# сколько килограммов кажется всё вместе; plus — ещё не взятая
func _carry_felt(plus := {}) -> float:
	var kg := 0.0
	for c: Dictionary in _cargos() + ([] if plus.is_empty() else [plus]):
		kg += _cargo_def(c).kg
	return _cargo_felt(kg * _dlv().weight * _gift("light"))

# одну поднимешь любую, дальше — по числу и по весу
func _carry_ok(c: Dictionary) -> bool:
	return cargo.is_empty() or (_cargos().size() < _dlv().carry_n and _carry_felt(c) <= _dlv().carry_kg)

# что из ноши отдают здесь: vi места, −2 — человеку у помоста (он ждёт нынешнюю и всё, что идёт туда же)
func _cargo_for(vi: int) -> Array:
	return _cargos().filter(func(c: Dictionary) -> bool: return int(c["vi"]) == vi and (vi != -2 or _dlv_cell(c) == _dlv_cell(cargo)))

func _cargo_names(list: Array) -> String:
	return ", ".join(list.map(func(c: Dictionary) -> String: return _cargo_def(c).title))

# отдать всё, что ждут здесь; false — ничего такого нет
var _bye_words := ""
func _cargo_hand(vi: int) -> bool:
	var list := _cargo_for(vi)
	_bye_words = ""
	for c: Dictionary in list:
		_cargo_lead(c)
		_cargo_deliver()
	return not list.is_empty()

# теперь карта ведёт к адресату этой посылки
func _cargo_lead(c: Dictionary) -> void:
	if is_same(c, cargo) or not cargo_more.any(func(x: Dictionary) -> bool: return is_same(x, c)):
		return
	var all := _cargos()
	cargo = c
	cargo_more = all.filter(func(x: Dictionary) -> bool: return not is_same(x, c))
	_cargo_fresh()

# клавиша key_next
func _cargo_next() -> void:
	if cargo_more.is_empty() or scr != "play" or not _dlv_on():
		return
	cargo_more.append(cargo)
	cargo = cargo_more.pop_front()
	_cargo_fresh()
	_say("%s, %s" % [_cargo_def(cargo).title, _dlv_place(cargo)], 2.0)
	Audio.play("ui_open")

# ноша стала другой: адресат, стража, линия на карте, список справа
func _cargo_fresh() -> void:
	_goal_box()
	_way_drop()
	if cargo.is_empty():
		_guards_off()
	else:
		_guards_set()
	_legs_count()
	_quest_hud()

func _cargo_take(c: Dictionary) -> void:
	if cargo.is_empty():
		cargo = c
	else:
		cargo_more.append(c)
	c.erase("pos")
	c.erase("lost")
	c.erase("drop")
	_dlv_warn = ""
	_dlv_aim(c)
	if not c.has("from"):
		var pc := _cell_of(player.global_position)
		c["from"] = [pc.x, pc.y]
	var cd := _cargo_def(c)
	if not _news("cargo_new", "cargo", cd.title):
		_log("%s: %s, %s" % [cd.title, _dlv_place(c), _dlv_side(c, _cell_of(player.global_position))], Color(0.95, 0.9, 0.7))
	_log("Клавиша «%s» — поставить на землю, M — карта и путь" % _dlv().key_drop if cargo_more.is_empty() else "Клавиша «%s» — к кому идти сначала" % _dlv().key_next, Color(0.8, 0.9, 1.0))
	Audio.play("quest_take")
	Audio.play("crate", player.global_position)
	_cargo_fresh()
	_hero_save()

# клавиша key_drop
func _cargo_put() -> void:
	if cargo.is_empty() or scr != "play" or not _dlv_on():
		return
	if not surface or driving or riding or bool(get("swimming")) or not player.is_on_floor() or _sw_on(player.global_position):
		_say("Здесь груз не поставить", 1.5)
		return
	var p := player.global_position + _look_flat() * 1.0
	if not _walk(_cell_of(p)) or absf(_surf_raw(p.x, p.z) - (player.global_position.y - 0.9)) > 0.6:
		p = player.global_position
	_cargo_lay(p)
	Audio.play("crate", p)
	_hero_save()

func _cargo_lay(p: Vector3) -> void:
	var all := _cargos()
	cargo = {}
	cargo_more = []
	var side := _look_flat().cross(Vector3.UP).normalized() * 0.9
	for i in all.size():
		var c: Dictionary = all[i]
		var q := p + side * float([0, 1, -1, 2, -2, 3, -3, 4][i % 8])
		if surface and (not _walk(_cell_of(q)) or _in_water(_cell_of(q))):
			q = p
		c["pos"] = [q.x, q.z]
		cargo_ground.append(c)
		if surface:
			_ground_spawn(c)
	_goal_box()
	_quest_hud()

func _cargo_deliver() -> void:
	var d := _dlv()
	var c := cargo
	var cd := _cargo_def(c)
	var hp := float(c["hp"])
	var pay := _cargo_pay(c, hp)
	cargo = cargo_more.pop_front() if not cargo_more.is_empty() else {}
	route_pts.clear()
	dlv_n += 1
	sv["gold"] = int(sv.get("gold", 0)) + pay.x
	_log_reward("cargo", cd.title, "%d зол.%s" % [pay.x, _xp_txt(pay.y)])
	Audio.play("quest_turn_in")
	if int(c["vi"]) != -2:
		_poi_opened("dlv%d" % int(c["vi"]))   # сюда уже приносили: этим может пользоваться сюжет
	_dlv_done(c)
	var words := (cd.thanks_bad if hp < 50.0 and cd.thanks_bad != "" else cd.thanks) + _dlv_words(int(c["vi"]))
	if _bye_words != words:   # отдали сразу несколько — слова подряд
		words = _bye_words + ("\n" if _bye_words != "" else "") + words
	_bye_words = words
	if int(c["vi"]) != -2:
		_post_vi = int(c["vi"])
		_post_offers = []
		_post_extra = []
		_post_say("bye", _post_title(), words)
	else:
		_goal["done"] = true
		if is_instance_valid(_goal.get("root")):
			var box := _cargo_mesh(cd)
			(_goal["root"] as Node3D).add_child(box)
			box.position = _goal["spot"]
			var face: Vector3 = _goal["face"]
			box.rotation.y = atan2(face.x, face.z)
		_post_say("bye", "%s · %s" % [d.goal_who, String(c["name"])], words)
	for g: CourierGiftDef in d.gifts:
		if g != null and _gift_after(g) == dlv_n:
			_title("%s\n%s" % [g.title, g.text], 6.0)
			_log("%s. %s" % [g.title, g.text], Color(0.75, 0.95, 1.0))
	_umb_gift()
	_story_event(11, String(c["id"]))
	if pay.y > 0:
		_gain_xp(pay.y, "cargo", cd.title, true)
	_cargo_fresh()
	_hero_save()

# зовётся на каждую отданную посылку → 12i2_growth.gd: место от неё меняется
func _dlv_done(_c: Dictionary) -> void:
	pass

func _dlv_words(_vi: int) -> String:
	return ""   # → 12i_shelters.gd: слова, когда сюда донесли впервые

# ───── ВЕС ─────

# после скольких доставок дарят (первые посылки сдвигают → 12r_first_parcels.gd)
func _gift_after(g: CourierGiftDef) -> int:
	return g.after

func _gift(field: String) -> float:
	var k := 1.0
	for g: CourierGiftDef in _dlv().gifts:
		if g != null and dlv_n >= _gift_after(g):
			k *= 1.0 - float(g.get(field))
	return k

# зонтик в подарок: за доставку, а если срок уже прошёл (подарок передвинули в настройках) — при входе в мир
func _umb_gift() -> void:
	if not _umb_wait() or not _dlv().gifts.any(func(g: CourierGiftDef) -> bool: return g != null and g.umbrella and dlv_n >= _gift_after(g)):
		return
	_umb_given = true
	if _has_umbrella():   # успел купить
		return
	var it := _make_umbrella()
	if not _add_to_inv(it):
		_drop_item(player.global_position + _look_flat(), it)
		_log("Рюкзак полон, зонтик лежит рядом", Color(1.0, 0.8, 0.9))
		return
	_log("В рюкзаке зонтик: возьми в руку и держи правую кнопку", Color(1.0, 0.8, 0.9))

# зонтик ещё подарят
func _umb_wait() -> bool:
	return CFG.umbrella and not _umb_given and _dlv_on() and _dlv().gifts.any(func(g: CourierGiftDef) -> bool: return g != null and g.umbrella)

func _hot_cell(c: Vector2i) -> bool:
	return _surf_biome_at(c).climate > 0.01

# сколько клеток пешей дороги идёт по жаре
func _hot_way(a: Vector2i, b: Vector2i) -> int:
	var n := 0
	for c: Vector2i in _dry_way(a, b):
		if _hot_cell(c):
			n += 1
	return n

func _gift_dry() -> bool:
	return _dlv().gifts.any(func(g: CourierGiftDef) -> bool: return g != null and g.dry and dlv_n >= _gift_after(g))

# сколько груз весит для героя, кг (0 — ничего не несёт или груз везёт машина)
func _cargo_weight() -> float:
	return 0.0 if cargo.is_empty() or driving or not _dlv_on() else _carry_felt()

func _cargo_kg() -> float:
	if cargo.is_empty() or driving or not _dlv_on():
		return 0.0
	var kg := 0.0
	for c: Dictionary in _cargos():
		kg += _cargo_def(c).kg
	return kg * _dlv().weight * _gift("light")

# с уровнем герой крепче: часть веса он уже не замечает. Совсем невесомым груз не станет
func _strong_kg() -> float:
	return _dlv().strong_kg * float(_body_lvl() - 1)

func _cargo_felt(kg: float) -> float:
	return maxf(kg * 0.2, kg - _strong_kg())

# до и после шага движения (зовёт dungeon.gd вокруг _move_player): вес, падение, авария
func _cargo_pre(hv: Vector3, run: bool, delta: float) -> Vector3:
	_dlv_move = not cargo.is_empty() and _dlv_on()
	if not _dlv_move:
		return hv
	var d := _dlv()
	var wd := _wdef()
	var w := _cargo_weight()
	_dlv_fly = wd.mount_fly
	if w > 0.0:
		var slow := maxf(d.slow_least, 1.0 - w * d.slow_per_kg)
		hv *= lerpf(slow, 1.0, 0.6) if riding else slow   # птице легче, чем герою
		if run and not riding and player.is_on_floor():
			stamina = maxf(0.0, stamina - w * d.run_per_kg * delta)
		if riding and _cargo_kg() > d.bird_max_kg:
			wd.mount_fly = false
			if _dlv_fly and jump_buf > 0.0 and _dlv_warn != "bird":
				_dlv_warn = "bird"
				_say(d.bird_heavy, 2.0)
	_dlv_dv = car.hit_dv if driving and is_instance_valid(car) else 0.0
	_dlv_peak = fall_peak
	_dlv_air = not was_floor and not driving and not climbing
	return hv

func _cargo_post() -> void:
	if not _dlv_move:
		return
	_dlv_move = false
	_wdef().mount_fly = _dlv_fly
	var d := _dlv()
	if driving:
		if _dlv_dv > d.crash_from:
			_cargo_harm((_dlv_dv - d.crash_from) * d.crash_per, true)
	elif _dlv_air and player.is_on_floor() and not climbing and not _in_water(_cell_of(player.global_position)):
		var drop := _dlv_peak - player.global_position.y
		var from := d.fall_from + (float(call("_jump_rise", true)) if riding else 0.0)   # прыжок верхом выше, но мягче
		if drop > from:
			_cargo_harm((drop - from) * d.fall_per_m, true)

func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	if cargo.is_empty() or _dlv_move or driving:
		super(amount, from_pos, src, blockable)
		return
	hurt_flash = minf(hurt_flash, 0.59)
	block_vis = minf(block_vis, 0.99)
	super(amount, from_pos, src, blockable)
	if hurt_flash >= 0.6 and block_vis < 1.0 and not src.is_empty() and not cargo.is_empty():
		_cargo_harm(_dlv().hit, true)

# подлатать посылку: рецепт «Починить посылку» (12m2_craft.gd). true — было что чинить
func _cargo_mend(pct: float) -> bool:
	var worst := {}   # чинят самую помятую
	for c: Dictionary in _cargos():
		if worst.is_empty() or float(c["hp"]) < float(worst["hp"]):
			worst = c
	if worst.is_empty() or float(worst["hp"]) >= 99.5:
		return false
	worst["hp"] = minf(100.0, float(worst["hp"]) + pct)
	_quest_hud()
	return true

# целость самой помятой посылки на спине, %; −1 — ничего не несёшь
func _cargo_worst() -> float:
	var out := -1.0
	for c: Dictionary in _cargos():
		out = float(c["hp"]) if out < 0.0 else minf(out, float(c["hp"]))
	return out

# bump — от удара (важна хрупкость), иначе вода, жара, мороз
func _cargo_harm(pct: float, bump: bool) -> void:
	var most := 0.0
	for c: Dictionary in _cargos():
		most = maxf(most, _cargo_harm1(c, pct, bump))
	if bump and most >= 1.0:
		Audio.play("crate", player.global_position)
		_popup(player.global_position + Vector3(0, 1.1, 0), "груз −%d%%" % int(round(most)), Color(1.0, 0.75, 0.4))

# одной посылке; вернёт, сколько она потеряла
func _cargo_harm1(c: Dictionary, pct: float, bump: bool) -> float:
	var d := _dlv()
	var cd := _cargo_def(c)
	pct *= d.damage * (cd.fragile * _gift("soft") if bump else 1.0)
	if pct <= 0.0:
		return 0.0
	c["hp"] = float(c["hp"]) - pct
	if float(c["hp"]) <= 0.0:
		var left := _cargos().filter(func(x: Dictionary) -> bool: return not is_same(x, c))
		cargo = left.pop_front() if not left.is_empty() else {}
		cargo_more = left
		_cargo_fresh()
		_title(d.broken if cargo.is_empty() else "%s: %s" % [cd.title, d.broken.to_lower()], 4.0)
		Audio.play("land_hard", player.global_position)
		_burst(player.global_position + Vector3(0, 0.6, 0), cd.color, 18, 4.0)
		_hero_save()
	return pct

func _dlv_weather(dt: float) -> void:
	if cargo.is_empty() or not surface:
		return
	var cl := _surf_biome_at(_cell_of(player.global_position)).climate
	var why := ""
	var what := ""
	for c: Dictionary in _cargos():
		var cd := _cargo_def(c)
		var bad := ""
		if bool(get("swimming")) and cd.wet > 0.0 and not _gift_dry():
			bad = "мокнет"
			_cargo_harm1(c, cd.wet * dt, false)
		if cl > 0.3 and cd.heat > 0.0:
			bad = "портится от жары"
			_cargo_harm1(c, cd.heat * cl * _gift("climate") * dt, false)
		elif cl < -0.3 and cd.cold > 0.0:
			bad = "портится от мороза"
			_cargo_harm1(c, cd.cold * -cl * _gift("climate") * dt, false)
		if bad != "" and why == "":
			why = bad
			what = cd.title
	if why != "" and why != _dlv_warn and not cargo.is_empty():
		_say("%s: %s" % [what, why], 2.5, Color(1.0, 0.8, 0.5))
	if why != "":
		_dlv_warn = why
	elif _dlv_warn != "bird":
		_dlv_warn = ""

# смерть: груз остаётся там, где герой упал (в пещере — у входа)
func _world_end_run(won: bool) -> bool:
	if world_on and not won and not cargo.is_empty():
		_cargo_harm(_dlv().death / maxf(0.01, _dlv().damage), false)
		if not cargo.is_empty():
			var p := player.global_position
			if surface and (not _walk(_cell_of(p)) or _in_water(_cell_of(p))):
				p = get("_land_pos")
			if not surface:
				p = _cc(cave_from)
				for cv: Dictionary in surf_caves:
					if cv["cell"] == cave_from:
						p = _cc((cv["front"] as Vector2i) + (cv["front"] as Vector2i) - cave_from)
			_cargo_lay(p)
	return super(won)

# таверна уводит в другую деревню мгновенно — с грузом так нельзя, иначе дороги нет
func _tavern_action(i: int) -> void:
	if i >= 0 and i < _tavern_actions.size() and String((_tavern_actions[i] as Array)[0]) == "travel" and not cargo.is_empty() and _dlv_on():
		_say(_dlv().no_travel, 2.5)
		return
	super(i)
	_dlv_adopt()

# ───── ДОСТАВКА КАК ЗАДАНИЕ ЖИТЕЛЯ (вид "deliver" в занятиях жителя) ─────

func _new_quest(only: Array = []) -> Dictionary:
	if not only.has("deliver"):
		return super(only)
	if _dlv_on() and surface and not _posts.is_empty() and (only.size() == 1 or randi() % only.size() == 0):
		var from := _cell_of(player.global_position)
		var at := -1
		var bd := INF
		for p: Dictionary in _posts:
			var dd := Vector2((p["cell"] as Vector2i) - village_cell).length()
			if dd < bd:
				bd = dd
				at = int(p["vi"])
				from = p["cell"]
		var os := _dlv_make_offers(from, at, 8)
		if not os.is_empty():
			var c: Dictionary = os[randi() % os.size()]
			var pay := _cargo_pay(c, 100.0)
			return {"kind": "deliver", "cargo": c, "loc": "%s>%s" % [c["id"], c["name"]], "title": _cargo_def(c).title,
				"have": 0, "need": 1, "done": false, "gold": pay.x, "xp": pay.y}
	var rest := only.filter(func(k: Variant) -> bool: return String(k) != "deliver")
	return super(rest) if not rest.is_empty() else {}

func _quest_text(q: Dictionary) -> String:
	return "Доставить: %s" % String(q["title"]) if String(q["kind"]) == "deliver" else super(q)

func _quest_name0(q: Dictionary) -> String:
	return "Доставить: %s, %s" % [String(q["title"]), _dlv_place(q["cargo"])] if String(q["kind"]) == "deliver" else super(q)

func _quest_desc(q: Dictionary) -> String:
	if String(q["kind"]) == "deliver":
		return _dlv_fmt(_cargo_def(q["cargo"]).ask, q["cargo"], village_cell)
	return super(q)

func _quest_card(q: Dictionary) -> Dictionary:
	return _cargo_card(q["cargo"], village_cell, _quest_giver_text(q)) if String(q["kind"]) == "deliver" else super(q)

func _quest_action(what: String, i: int) -> void:
	super(what, i)
	_dlv_adopt()

# взятое задание «доставить» — это сам груз на спине: в списке заданий оно не лежит
func _dlv_adopt() -> void:
	for q: Dictionary in quests.duplicate():
		if String(q["kind"]) != "deliver":
			continue
		quests.erase(q)
		if _carry_ok(q["cargo"]):
			_cargo_take((q["cargo"] as Dictionary).duplicate(true))
		else:
			quest_board.append(q)
			_say(_dlv().post_busy if _cargos().size() >= _dlv().carry_n else _dlv().carry_heavy, 2.5)
		_quest_hud()

# Зовёт ли груз за собой: столб света, дорога на карте, строка справа. Пока история ведёт в другое место,
# ящик почтальона молчит → 12o_intro.gd
func _dlv_calls(c: Dictionary) -> bool:
	return not c.is_empty()

# ───── СПРАВА НА ЭКРАНЕ ─────

func _delivery_section() -> Dictionary:
	if not _dlv_on():
		return {}
	var d := _dlv()
	var lines: Array = []
	if not cargo.is_empty() and not _dlv_calls(cargo):
		return {}
	if not cargo.is_empty():
		var hp := float(cargo["hp"])
		lines.append({"text": "%s, %s" % [_cargo_def(cargo).title, _dlv_place(cargo)], "state": 1})
		lines.append({"text": "%s, %d%%" % [d.state_good if hp > 85.0 else (d.state_mid if hp > 40.0 else d.state_bad), int(ceilf(hp))], "state": 3})
		var gp := _goal_pos()
		if surface and d.goal_near != "" and gp != Vector3.INF and Vector2(gp.x - player.global_position.x, gp.z - player.global_position.z).length() < 40.0:
			lines.append({"text": d.goal_near.replace("{who}", _goal_who(int(cargo["vi"]))), "state": 1})
		for c: Dictionary in cargo_more:
			lines.append({"text": "%s, %s, %d%%" % [_cargo_def(c).title, _dlv_place(c), int(ceilf(float(c["hp"])))], "state": 3})
	else:
		for c: Dictionary in cargo_ground:
			if c.has("drop") and not c.has("seen"):
				continue   # оброненные кем-то: о них узнаёшь в пути
			if not _dlv_calls(c):
				continue
			lines.append({"text": d.home_hint if c.has("home") and bool(c.get("lost", false)) else d.lost_hint if bool(c.get("lost", false)) else "Оставлено: %s" % _cargo_def(c).title, "state": 3})
		if lines.is_empty() and d.idle_hint != "":
			lines.append({"text": d.idle_hint, "state": 3})
	return {} if lines.is_empty() else {"title": d.section, "lines": lines}

func _goals_tick(delta: float) -> void:
	super(delta)
	if not world_on:
		return
	_dlv_t += delta
	if _dlv_t < 0.5:
		return
	var dt := _dlv_t
	_dlv_t = 0.0
	_dlv_hot()
	if not _dlv_on():
		if is_instance_valid(_dlv_beam):
			_dlv_beam.visible = false
		return
	_dlv_weather(dt)
	if surface:
		_guards_tick()
		var pc := _cell_of(player.global_position)
		if not cargo_more.is_empty() and Vector2(_dlv_cell(cargo) - pc).length() * CELL > 40.0:   # пришли к кому-то из остальных — он и ждёт
			for c: Dictionary in cargo_more:
				if Vector2(_dlv_cell(c) - pc).length() * CELL < 40.0:
					_cargo_lead(c)
					break
		while not route_pts.is_empty() and Vector2(route_pts[0] - pc).length() < 4.0:
			route_pts.pop_front()
		if big_map or not route_pts.is_empty() or not cargo.is_empty():
			_legs_count()
		_beam_tick()
	var now := str(_delivery_section())
	if now != _dlv_last:
		_dlv_last = now
		_quest_hud()

# delivery.tres или груз поправили при запущенной игре
func _dlv_hot() -> void:
	if not OS.has_feature("editor"):
		return
	var md := FileWatch.md5(DLV_FILE)
	for f: String in FileWatch.files(CARGO_DIR):
		md += FileWatch.md5(CARGO_DIR + f)
	if _dlv_md != "" and md != _dlv_md:
		var nd := Game.reread(DLV_FILE) as DeliveryDef
		if nd != null:
			_dlv_d = nd
		_dlv_scan(ResourceLoader.CACHE_MODE_REPLACE_DEEP)
		_dlv_node_id = ""
		_log("Доставка обновлена", Color(0.7, 0.9, 1.0))
	_dlv_md = md

# ───── ПУТЬ НА КАРТЕ ─────

func _route_on() -> bool:
	return _dlv_on() and surface and _dlv().route

# открыта большая карта с точками пути: нужен курсор
func _map_cursor() -> bool:
	return big_map and scr == "play" and _route_on()

func _mouse_play_mode() -> Input.MouseMode:
	return Input.MOUSE_MODE_VISIBLE if _map_cursor() else super()

# клик по большой карте. true — карта его забрала
func _map_click(mb: InputEventMouseButton) -> bool:
	if not _map_cursor() or (mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT):
		return false
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if not route_pts.is_empty():
			route_pts.pop_back()
	else:
		_route_add(overlay.get_local_mouse_position())
	_legs_count()
	_beam_tick()
	return true

func _route_add(at: Vector2) -> void:
	if _dmap_px <= 0.0 or not _dmap_clip.has_point(at):
		return
	var c := Vector2i(((at - _dmap_o) / _dmap_px).floor())
	if _inb(c.x, c.y) and route_pts.size() < 24:
		route_pts.append(c)
		Audio.play("ui_open")

# длина намеченного пути, м: через точки до места, куда нести (0 — ни точек, ни груза)
func _route_len() -> float:
	return _legs_len

func _legs_count() -> void:
	_legs.clear()
	_legs_len = 0.0
	if not surface or player == null:
		return
	var pts: Array[Vector2i] = [_cell_of(player.global_position)]
	if _way_follow(pts[0]):
		var line := _way_short if _way_bold else _way_now
		for i in range(_way_at, line.size(), 4):
			pts.append(line[i])
		pts.append(line[-1])
		for i in pts.size() - 1:
			_legs.append([pts[i], pts[i + 1], _way_bold])
			_legs_len += Vector2(pts[i + 1] - pts[i]).length() * CELL
		return
	pts.append_array(route_pts)
	if _dlv_calls(cargo):
		pts.append(_dlv_cell(cargo))
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		_legs_len += Vector2(b - a).length() * CELL
		var n := maxi(1, maxi(absi(b.x - a.x), absi(b.y - a.y)))
		var was := a
		var from := a
		var hard := false
		for k in range(1, n + 1):
			var q := Vector2i(Vector2(a).lerp(Vector2(b), float(k) / float(n)).round())
			if not _inb(q.x, q.y):
				continue
			var h := absf(_fh(q) - _fh(was)) > 1.3 \
					or (pool_map[_idx(q.x, q.y)] == 1 and float(liquid_lvl.get(q, -99.0)) - _fh(q) > CFG.swim_depth)
			if h != hard or k % 6 == 0 or k == n:   # короткие куски: у края мини-карты путь обрывается ровно
				_legs.append([from, q, hard or h])
				from = q
				hard = h
			was = q

# куда ведёт пешая дорога: к адресату, а если он на скале — к её подножию → 12r_first_parcels.gd
func _dlv_foot(c: Dictionary) -> Vector2i:
	return _dlv_cell(c)

# нести есть что, своих точек на карте нет — показываем пешую дорогу. Свернул с неё — ищем новую, но не чаще раза в 4 с
func _way_follow(pc: Vector2i) -> bool:
	if not _dlv_calls(cargo) or not surface or not _dlv().way_dry:
		_way_drop()
		return false
	var to := _dlv_foot(cargo)
	var off := INF
	if _way_to == to:
		for i in _way_now.size():
			var l := Vector2(_way_now[i] - pc).length()
			if l < off:
				off = l
				_way_at = i
	_way_bold = false
	if _way_to == to and not _way_short.is_empty():   # свернул на короткий — ведём по нему
		var off2 := INF
		var at2 := 0
		for i in _way_short.size():
			var l := Vector2(_way_short[i] - pc).length()
			if l < off2:
				off2 = l
				at2 = i
		if off2 < 14.0 and off2 < off - 2.0:
			_way_bold = true
			_way_at = at2
			off = off2
	var ms := Time.get_ticks_msec()
	if (_way_to != to or off > 14.0) and (_way_to != to or ms - _way_ms > 4000):
		_way_ms = ms
		_way_to = to
		_way_at = 0
		_way_now = _dry_way(pc, to, _way_open and Vector2(_cargo_from() - pc).length() < 20.0).duplicate()
		_dry_hush(_way_now, _dlv().quiet_m if _dlv_quiet() else 0.0)
	return _dlv().way_line and route_pts.is_empty() and not _way_now.is_empty()

func _cargo_from(c: Dictionary = cargo) -> Vector2i:
	var a: Array = c.get("from", [-1, -1])
	return Vector2i(int(a[0]), int(a[1]))

# пока с грузом, голубая дорога тихая (quiet_n = 100 — всегда)
func _dlv_quiet() -> bool:
	return _dlv().quiet_n >= 100 or dlv_n < _dlv().quiet_n

# кто ждёт на дорогах этого груза: при взятии, при входе в мир и когда стражу побили
var _way_open := false
var _way_free: Array[Vector2i] = []   # короткая дорога нынешней посылки, свободна она или нет
func _guards_set() -> void:
	_way_short = []
	_way_open = false
	if cargo.is_empty() or not surface:
		_guards_off()
		return
	var spots: Array = []
	for c: Dictionary in _cargos():
		var plan := _guard_plan(_cargo_from(c), _dlv_cell(c), bool(c.get("rich", false)), c.get("beat", []))
		for s: Dictionary in plan["spots"]:
			if not spots.any(func(o: Dictionary) -> bool: return Vector2((o["at"] as Vector2i) - (s["at"] as Vector2i)).length() < 12.0):
				s["of"] = c
				spots.append(s)
		if is_same(c, cargo):
			_way_open = plan["open"]
			if not _way_open:
				_way_short = plan["short"]
			_way_free = plan["short"]
	_guards_on(spots)

func _guards_tick() -> void:
	if _guards.is_empty():
		return
	var rec := _guard_beaten()
	if rec.is_empty():
		return
	var d := _dlv()
	var s: Dictionary = rec["guard"]
	var c: Vector2i = s["at"]
	var gold := int(round(float(d.guard_gold) * (1.0 + 0.1 * float(int(rec["lvl"]) - 1))))
	if gold > 0:
		_drop_gold(player.global_position + _look_flat() * 1.2, gold)
	if bool(s["short"]):
		guard_won.append([c.x, c.y])
	else:
		var of: Dictionary = s["of"]
		if not of.has("beat"):
			of["beat"] = []
		(of["beat"] as Array).append([c.x, c.y])
	# груз могли поставить на землю, чтобы драться налегке: тогда всё остальное решится, когда его поднимут
	var more := _guards.any(func(g: Dictionary) -> bool: return bool((g["guard"] as Dictionary)["short"]) == bool(s["short"]) and is_same((g["guard"] as Dictionary)["of"], s["of"]))
	if not cargo.is_empty():
		var was := _way_open
		_guards_set()
		if _way_open and not was:   # стерегли здесь — теперь это и есть тихая дорога
			_way_now = _way_free
			_way_bold = false
			_dry_hush(_way_now, d.quiet_m if _dlv_quiet() else 0.0)
	_say(d.guard_part if more else d.guard_done, 3.0)
	_hero_save()

func _way_drop() -> void:
	if _way_to.x >= 0:
		_way_to = Vector2i(-1, -1)
		_way_now = []
		_dry_hush(_way_now, 0.0)

# метка стражи: ромб с перекладиной. Ею же рисует карта в карточке (scripts/ui/way_map.gd)
static func foe_mark(on: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	for k: Array in [[r + 2.5, Color(0, 0, 0, 0.75)], [r, col]]:
		var q: float = k[0]
		on.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -q), p + Vector2(q, 0), p + Vector2(0, q), p + Vector2(-q, 0)]), k[1])
	on.draw_line(p + Vector2(-r, -r) * 0.4, p + Vector2(r, r) * 0.4, Color(0, 0, 0, 0.85), r * 0.35)
	on.draw_line(p + Vector2(r, -r) * 0.4, p + Vector2(-r, r) * 0.4, Color(0, 0, 0, 0.85), r * 0.35)

# зовёт 13_hud после значков карты
func _delivery_map(origin: Vector2, px: float, clip: Rect2) -> void:
	if not _dlv_on() or not surface:
		return
	var d := _dlv()
	if big_map:
		_dmap_o = origin
		_dmap_px = px
		_dmap_clip = clip
	var at := func(c: Vector2i) -> Vector2: return origin + (Vector2(c) + Vector2(0.5, 0.5)) * px
	var mid := clip.get_center()
	var rr := clip.size.x * 0.5 - 3.0
	var seen := func(p: Vector2) -> bool: return clip.has_point(p) and (big_map or p.distance_to(mid) < rr)
	if d.route:
		for l: Array in _legs:
			var a: Vector2 = at.call(l[0])
			var b: Vector2 = at.call(l[1])
			if seen.call(a) and seen.call(b):
				overlay.draw_line(a, b, Color(0, 0, 0, 0.55), 5.0 if big_map else 3.5)
				overlay.draw_line(a, b, d.hard_color if bool(l[2]) else d.route_color, 2.5 if big_map else 1.8)
		for c: Vector2i in route_pts:
			var p: Vector2 = at.call(c)
			if seen.call(p):
				overlay.draw_circle(p, 6.0 if big_map else 4.0, Color(0, 0, 0, 0.7))
				overlay.draw_circle(p, 4.0 if big_map else 2.5, d.route_color)
	if _dlv_calls(cargo) and d.way_line and route_pts.is_empty():
		if not _way_bold:
			for i in range(0, _way_short.size() - 4, 4):   # короткая дорога — пунктиром
				var a: Vector2 = at.call(_way_short[i])
				var b: Vector2 = at.call(_way_short[i + 2])
				if seen.call(a) and seen.call(b):
					overlay.draw_line(a, b, Color(0, 0, 0, 0.5), 4.0 if big_map else 3.0)
					overlay.draw_line(a, b, d.hard_color, 2.0 if big_map else 1.6)
		for g: Dictionary in _guards:
			var p: Vector2 = at.call((g["guard"] as Dictionary)["at"])
			if seen.call(p):
				foe_mark(overlay, p, 6.0 if big_map else 4.0, d.hard_color)
	for c: Dictionary in cargo_more:
		var p: Vector2 = at.call(_dlv_cell(c))
		if seen.call(p):
			call("_map_icon", p, "cargo", 8.0 if big_map else 5.0)
	if _dlv_calls(cargo):
		var p: Vector2 = at.call(_dlv_cell(cargo))
		if not seen.call(p):   # за краем — стрелкой у края
			p = mid + (p - mid) * ((rr - 4.0) / maxf(1.0, maxf(absf((p - mid).x), absf((p - mid).y)) if big_map else (p - mid).length()))
		call("_map_icon", p, "cargo", 11.0 if big_map else 7.0)
	if big_map and d.route:
		var t := "ЛКМ — точка пути, ПКМ — убрать последнюю"
		if _legs_len > 0.0:
			t = "Путь: %d м  ·  %s" % [int(round(_legs_len / 10.0)) * 10, t]
		if _legs.any(func(l: Array) -> bool: return bool(l[2])):
			t += "  ·  оранжевое — обрыв или глубокая вода" if not route_pts.is_empty() else "  ·  здесь стерегут"
		call("_txt", Vector2(clip.position.x, clip.end.y + 12.0), t, CFG.map_label_size, Color(1, 1, 1, 0.9))

func _beam_tick() -> void:
	var d := _dlv()
	var c := Vector2i(-1, -1)
	var col := d.goal_color
	if not route_pts.is_empty() and d.route:
		c = route_pts[0]
		col = d.route_color
	elif _dlv_calls(cargo):
		c = _dlv_cell(cargo)
	elif cargo.is_empty():
		for g: Dictionary in cargo_ground:
			if not g.has("drop") and _dlv_calls(g):
				var a: Array = g["pos"]
				c = _cell_of(Vector3(float(a[0]), 0, float(a[1])))
	if c.x < 0 or not d.beam:
		if is_instance_valid(_dlv_beam):
			_dlv_beam.visible = false
		return
	if not is_instance_valid(_dlv_beam):
		_dlv_beam = MeshInstance3D.new()
		var bx := BoxMesh.new()
		_dlv_beam.mesh = bx
		_dlv_beam.layers = LAYER_BEAMS
		var sh := ShaderMaterial.new()
		sh.shader = _beam_shader()
		_dlv_beam.material_override = sh
		_dlv_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(_dlv_beam)
	(_dlv_beam.mesh as BoxMesh).size = Vector3(0.4, d.beam_height, 0.4)
	var m := _dlv_beam.material_override as ShaderMaterial
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("h", d.beam_height)
	_dlv_beam.visible = true
	var at := _dlv_at(c)
	if (route_pts.is_empty() or not d.route) and _dlv_calls(cargo):
		var gp := _goal_pos()
		if gp != Vector3.INF:
			at = gp + Vector3(0, 2.3, 0)   # над головой того, кому отдавать
	_dlv_beam.global_position = at + Vector3(0, d.beam_height * 0.5, 0)

# ───── КАК ВЫГЛЯДИТ ─────

func _cargo_mesh(cd: CargoDef) -> Node3D:
	var root := Node3D.new()
	if cd.own_model != null:
		root.add_child(cd.own_model.instantiate())
		return root
	var s := cd.size
	var glow := maxf(cd.glow.r, maxf(cd.glow.g, cd.glow.b))
	var body := IconVox.body(_cargo_icon(cd))   # та же модель, что на иконке посылки
	if body != null:
		var t := VoxThing.make(body, s, true, _vs_material(true))
		if glow > 0.01:
			t.set_instance_shader_parameter("glow", 1.5 * glow)
		root.add_child(t)
		return root
	_mesh_box(root, Vector3(0, s.y * 0.5, 0), s, cd.color)
	_mesh_box(root, Vector3(0, s.y * 0.96, 0), Vector3(s.x * 1.05, s.y * 0.12, s.z * 1.05), cd.color.darkened(0.2))
	for x: float in [-0.28, 0.28]:
		_mesh_box(root, Vector3(s.x * x, s.y * 0.5, 0), Vector3(s.x * 0.1, s.y * 1.06, s.z * 1.08), cd.band)
	if glow > 0.01:
		_mesh_box(root, Vector3(0, s.y * 0.5, 0), Vector3(s.x * 0.3, s.y * 0.4, s.z * 1.06), cd.glow, 1.5)
	return root

func _car_frame(delta: float) -> void:
	super(delta)
	_cargo_show()

# на спине героя (кость груди), на крыше или в кузове машины
func _cargo_show() -> void:
	var want: Node = null
	if not cargo.is_empty() and _dlv_on():
		if driving and car_look != null and is_instance_valid(car_look):
			want = car_look
		elif not driving and tp_root != null and is_instance_valid(tp_root):
			want = tp_root
	var id := ",".join(_cargos().map(func(c: Dictionary) -> String: return String(c["id"]))) if want != null else ""
	if is_instance_valid(_dlv_node) and id == _dlv_node_id and want != null and want.is_ancestor_of(_dlv_node):
		return
	if is_instance_valid(_dlv_node):
		_dlv_node.queue_free()
	_dlv_node = null
	_dlv_node_id = id
	if want == null:
		return
	var defs := _cargos().map(func(c: Dictionary) -> CargoDef: return _cargo_def(c))
	defs.sort_custom(func(a: CargoDef, b: CargoDef) -> bool: return a.kg > b.kg)   # тяжёлое внизу
	var cd: CargoDef = defs[0]
	_dlv_node = Node3D.new()
	var up := 0.0
	for o: CargoDef in defs:
		var box := _cargo_mesh(o)
		_dlv_node.add_child(box)
		box.position = Vector3(0, up, (cd.size.z - o.size.z) * 0.5)
		up += o.size.y
	if want == car_look:
		car_look.add_child(_dlv_node)
		_dlv_node.position = car_look.cargo_at()
		return
	var at := Transform3D(Basis(), Vector3(0, 1.38 - cd.size.y * 0.5, -0.2 - cd.size.z * 0.5))   # модель смотрит по +Z
	var model := tp_root.get_node_or_null("Model")
	var sk: Skeleton3D = model.get("skel") if model != null and model.has_method("drive") else null
	var bone := sk.find_bone("chest") if sk != null else -1
	if bone < 0:
		tp_root.add_child(_dlv_node)
		_dlv_node.transform = at
		return
	var ba := sk.get_node_or_null("CargoBack") as BoneAttachment3D
	if ba == null:
		ba = BoneAttachment3D.new()
		ba.name = "CargoBack"
		ba.bone_name = "chest"
		sk.add_child(ba)
	ba.add_child(_dlv_node)
	var to_sk := (tp_root.global_transform.affine_inverse() * sk.global_transform).affine_inverse()
	_dlv_node.transform = sk.get_bone_global_rest(bone).affine_inverse() * to_sk * at
