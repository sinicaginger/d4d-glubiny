extends "res://scripts/dungeon/12l_transport.gd"
# ПОЛЯНЫ ТОПОТУНОВ: луга, где пасутся ездовые птицы. Настройки — config/bird_fields.tres (BirdFieldsDef), виды — config/birds/*.tres
# (RideBirdDef), вид птицы — scripts/birds/bird_look.gd, кормушка, гнёзда и шесты — field_look.gd.
# Ставится последним, на готовый мир, со своим счётчиком случайностей: сам мир не меняется (кроме стай врагов на поляне, см. quiet), правка настроек переставляет только поляны.
# Едут на птице с поляны тем же кодом, что и на птице у деревни (07f_surface.gd): mount_node — та, на которой сидишь или сидела последней.
# В герое хранятся только приручённые: poi_done, ключ "b:x,y:номер".

const BIRD_FILE := "res://config/bird_fields.tres"
const BIRD_DIR := "res://config/birds/"
const BIRD_AWAKE := 110.0        # дальше этого стайка не ходит и не рисуется, м
const BIRD_FOOD := [1, 2, 3, 5]  # MaterialDef.plant: цветы, куст, гриб, пучок травы

var bird_fields: Array = []      # {cell, pos, birds: [], on}
var _bird_root: Node3D
var _bird_d: BirdFieldsDef
var _bird_rng := RandomNumberGenerator.new()
var _bird_t := 0.0
var _bird_md: Dictionary = {}
var _bird_real := false
var _bird_dirty := false         # настройки поменялись, пока сидишь в седле: переставим, когда слезешь
var my_bird: Dictionary = {}     # птица с поляны, на которой ездишь: {key, def}. Пусто — птица у деревни
var _bird_left: Array = []       # птицы с полян, оставленные где-то ради другой: записи из interacts
var _home_wait := Vector2i(-1, -1)   # где ждёт деревенская птица, пока ездишь на другой
var _home_it: Dictionary = {}
var _bird_trust := {}            # ключ → сколько раз угостили

func _birds() -> BirdFieldsDef:
	if _bird_d == null:
		_bird_d = load(BIRD_FILE) as BirdFieldsDef if ResourceLoader.exists(BIRD_FILE) else BirdFieldsDef.new()
	return _bird_d

# ───── РАССТАНОВКА ─────

func _surf_stations_build() -> void:
	super()
	_bird_left = []   # мир собран заново: брошенные птицы вернулись на свои поляны
	_bird_build()

func _bird_build() -> void:
	if is_instance_valid(_bird_root):
		_bird_root.queue_free()
	for i in range(interacts.size() - 1, -1, -1):
		if String(interacts[i]["kind"]) == "bird":
			interacts.remove_at(i)
	for i in range(surf_marks.size() - 1, -1, -1):
		if String(surf_marks[i]["kind"]) == "birds":
			surf_marks.remove_at(i)
	if String(cur_interact.get("kind", "")) == "bird":
		cur_interact = {}
	bird_fields = []
	_bird_dirty = false
	_bird_real = _car_real()
	_bird_root = Node3D.new()
	_bird_root.name = "BirdFields"
	world_root.add_child(_bird_root)
	BirdLook.forget()
	var d := _birds()
	var kinds := _dir_res(BIRD_DIR).filter(func(r: Resource) -> bool: return r is RideBirdDef and (r as RideBirdDef).enabled and (r as RideBirdDef).often > 0.0)
	if not d.enabled or d.fields <= 0 or kinds.is_empty():
		return
	_bird_rng.seed = hash("birds") + int(surf_loc.get("seed", 1))
	for c: Vector2i in _bird_spots(d):
		_bird_field(c, d, kinds)
	print("Поляны топотунов: ", bird_fields.size())

func _bird_spots(d: BirdFieldsDef) -> Array[Vector2i]:
	var need := maxi(1, int(round(float(d.fields) * _big_k())))
	var home := wild_cell if wild_cell.x >= 0 else village_cell
	var r := int(ceil(d.radius / CELL))
	var taken: Array = _busy_cells()
	for m: Dictionary in surf_marks:
		# побеждённый босс с карты исчезает: по нему не меряем, иначе поляны переехали бы
		if String(m["kind"]) != "boss":
			taken.append(m["cell"])
	var far := _home_far(_wdef().places_home)
	var good: Array = []   # [клетка, насколько хороша]
	for t in 9000:
		var c := Vector2i(_bird_rng.randi_range(r + 5, MAP_W - r - 6), _bird_rng.randi_range(r + 5, MAP_H - r - 6))
		if t < 2500:   # сначала — вокруг старта: первая поляна должна быть недалеко
			var a := _bird_rng.randf() * TAU
			c = home + Vector2i((Vector2(cos(a), sin(a)) * _bird_rng.randf_range(d.from_start, d.from_start + 200.0) / CELL).round())
		if c.x < r + 5 or c.y < r + 5 or c.x > MAP_W - r - 6 or c.y > MAP_H - r - 6 or not _find_free(c):
			continue
		if Vector2(c - home).length() * CELL < d.from_start or not _home_ok(c, maxf(far, 40.0 + d.radius)) or not _surf_far(c, taken, float(r) + 8.0):
			continue
		if _highway_dist(c) * CELL < d.radius + 15.0 or _sb_patch.has(_surf_biome_at(c)) or _surf_biome_at(c) == _coast_biome():
			continue
		if coast_s.size() == MAP_W * MAP_H and coast_s[_idx(c.x, c.y)] < _wdef().beach_width * _coast_k + d.radius:
			continue   # не у шоссе и не в пустыне, снегах или на пляже
		var k := _bird_flat(c, r)
		if k > 0.0:
			good.append([c, k])
	good.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var out: Array[Vector2i] = []
	# первая — ближайшая к старту из тех, что достаточно хороши
	var first := Vector2i(-1, -1)
	for g: Array in good:
		if float(g[1]) >= 0.78 and (first.x < 0 or Vector2(g[0] - home).length() < Vector2(first - home).length()):
			first = g[0]
	if first.x >= 0:
		out.append(first)
	for g: Array in good:
		if out.size() >= need:
			break
		if _surf_far(g[0], out, d.gap / CELL):
			out.append(g[0])
	return out

# насколько место похоже на поляну: 0 — нет, 1 — ровно и пусто
func _bird_flat(c: Vector2i, r: int) -> float:
	var n := 0
	var ok := 0
	var h0 := _fh(c)
	var lo := h0
	var hi := h0
	for y in range(-r, r + 1, 2):
		for x in range(-r, r + 1, 2):
			if x * x + y * y > r * r:
				continue
			var q := c + Vector2i(x, y)
			var i := _idx(q.x, q.y)
			if pool_map[i] == 1 or surf_road[i] == 1 or not _walk(q):
				return 0.0
			lo = minf(lo, _fh(q))
			hi = maxf(hi, _fh(q))
			if hi - lo > 5.0:
				return 0.0
			n += 1
			if _find_free(q):
				ok += 1
	var free := float(ok) / float(n)
	if free < 0.8:
		return 0.0
	return free - (hi - lo) * 0.04

# на поляне спокойно: стаи врагов, которым выпало стоять прямо на ней, не появляются
func _bird_quiet(p: Vector3, far: float) -> void:
	var o := _pack_key(p)
	var n := int(ceil(far / PACK_CELL))
	for y in range(o.y - n, o.y + n + 1):
		for x in range(o.x - n, o.x + n + 1):
			var q := Vector2i(x, y)
			if _packs.has(q):
				_packs[q] = (_packs[q] as Array).filter(func(rec: Dictionary) -> bool:
					return rec.has("on") or Vector2((rec["at"] as Vector3).x - p.x, (rec["at"] as Vector3).z - p.z).length() > far)

func _bird_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, _surf_raw(p.x, p.z), p.z)

func _bird_field(c: Vector2i, d: BirdFieldsDef, kinds: Array) -> void:
	var rng := RandomNumberGenerator.new()   # свой: поляны не зависят друг от друга
	rng.seed = hash(c) + int(surf_loc.get("seed", 1))
	var f := {"cell": c, "pos": _bird_ground(_cc(c)), "birds": [], "on": false, "r": d.radius}
	var root := Node3D.new()
	_bird_root.add_child(root)
	f["root"] = root
	bird_fields.append(f)
	surf_marks.append({"cell": c, "kind": "birds", "always": d.on_map, "radius": int(d.radius / CELL)})
	if d.quiet:
		_bird_quiet(f["pos"], d.radius + 12.0)
	var main := _bird_kind(kinds, rng)   # стайка почти вся одного вида
	if d.feeder:
		var fd := _bird_prop(root, "feeder", main, f["pos"], rng.randf() * TAU, 90.0)
		var b := StaticBody3D.new()
		var s := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(2.5, 0.75, 0.7)
		s.shape = bx
		s.position.y = 0.37
		b.add_child(s)
		fd.add_child(b)
	if d.nests:
		for i in 3:
			var q := _bird_free(f, rng, 0.45, 0.8)
			if q != Vector3.INF:
				_bird_prop(root, "nest", main, q, rng.randf() * TAU, 90.0)
	if d.flags:
		var a0 := rng.randf() * TAU
		for i in 3:
			var a := a0 + TAU * float(i) / 3.0
			var q := (f["pos"] as Vector3) + Vector3(cos(a), 0, sin(a)) * d.radius
			if _find_free(_cell_of(q)):
				_bird_prop(root, "flag", main, _bird_ground(q), rng.randf() * TAU, 0.0, d.flag_height)
	for i in rng.randi_range(mini(d.flock.x, d.flock.y), maxi(d.flock.x, d.flock.y)):
		var kind := main if rng.randf() < 0.75 else _bird_kind(kinds, rng)
		var key := "b:%s:%d" % [_poi_key(c), i]
		var q := _bird_free(f, rng, 0.15, 0.9)
		var yaw := rng.randf() * TAU
		if String(my_bird.get("key", "")) == key or _bird_left.any(func(l: Dictionary) -> bool: return l["key"] == key):
			continue   # на ней ездят
		_bird_add(f, key, kind, q if q != Vector3.INF else f["pos"], yaw)

func _bird_kind(kinds: Array, rng: RandomNumberGenerator) -> RideBirdDef:
	var sum := 0.0
	for k: RideBirdDef in kinds:
		sum += k.often
	var x := rng.randf() * sum
	for k: RideBirdDef in kinds:
		x -= k.often
		if x <= 0.0:
			return k
	return kinds[-1]

func _bird_prop(root: Node3D, what: String, kind: RideBirdDef, at: Vector3, yaw: float, see: float, h := 6.0) -> Node3D:
	var n := BirdFieldLook.put(what, _bird_real, kind, yaw, see, h)
	n.position = at
	root.add_child(n)
	return n

# гладкий вид переключили (config/anime.tres): птицы и всё на полянах — заново
func _bird_restyle() -> void:
	BirdLook.forget()
	_bird_dirty = true
	for it: Dictionary in [_mount_it] + _bird_left:
		if it.get("node") is BirdLook and is_instance_valid(it["node"]):
			var lk: BirdLook = it["node"]
			lk.build(lk.def)
			lk.saddle(true)

# свободная точка поляны на доле радиуса от a до b
func _bird_free(f: Dictionary, rng: RandomNumberGenerator, a: float, b: float) -> Vector3:
	for t in 20:
		var ang := rng.randf() * TAU
		var p := (f["pos"] as Vector3) + Vector3(cos(ang), 0, sin(ang)) * float(f["r"]) * sqrt(rng.randf_range(a * a, b * b))
		if _find_free(_cell_of(p)):
			return _bird_ground(p)
	return Vector3.INF

func _bird_add(f: Dictionary, key: String, kind: RideBirdDef, at: Vector3, yaw: float) -> void:
	var lk := BirdLook.new()
	(f["root"] as Node3D).add_child(lk)
	lk.build(kind, _bird_rng.randf() * 9.0)
	lk.position = at
	lk.rotation.y = yaw
	lk.visible = bool(f["on"])
	if _birds().tame and poi_done.has(key):
		lk.saddle(true)
	var it := {"kind": "bird", "pos": at + Vector3(0, 1.2, 0), "node": lk, "def": kind, "key": key, "field": f, "goal": at, "do": 0, "t": randf_range(0.5, 5.0), "used": riding}
	(f["birds"] as Array).append(it)
	interacts.append(it)

# ───── ПОВАДКИ ─────

func _car_frame(delta: float) -> void:
	super(delta)
	if not surface or not is_instance_valid(_bird_root):
		return
	var d := _birds()
	var pp := player.global_position
	for f: Dictionary in bird_fields:
		var near := Vector2(f["pos"].x - pp.x, f["pos"].z - pp.z).length() < BIRD_AWAKE + float(f["r"])
		if near != bool(f["on"]):
			f["on"] = near
			for b: Dictionary in f["birds"]:
				(b["node"] as Node3D).visible = near
		if near and scr == "play":
			for b: Dictionary in f["birds"]:
				_bird_live(b, f, d, pp, delta)
	if scr == "play":
		for l: Dictionary in _bird_left + ([_mount_it] if not riding else []):
			if l.get("node") is BirdLook and is_instance_valid(l["node"]):
				(l["node"] as BirdLook).step(delta, 0.0)
	_bird_t += delta
	if _bird_t < 1.0:
		return
	_bird_t = 0.0
	_bird_home_again(pp)
	if (_bird_dirty or _bird_real != _car_real()) and not riding:
		_bird_build()
	_bird_hot()

# do: 0 — щиплет траву, 1 — идёт, 2 — стоит и смотрит, 3 — отбегает
func _bird_live(b: Dictionary, f: Dictionary, d: BirdFieldsDef, pp: Vector3, delta: float) -> void:
	var lk: BirdLook = b["node"]
	var p := lk.position
	var to := Vector3(pp.x - p.x, 0, pp.z - p.z)
	var dist := to.length()
	b["t"] = float(b["t"]) - delta
	var wheels := driving and is_instance_valid(car) and car.linear_velocity.length() > 3.0
	var shy := d.tame and not poi_done.has(String(b["key"])) and not sneaking and Vector2(player.velocity.x, player.velocity.z).length() > 1.0
	if int(b["do"]) != 3 and dist < 40.0 and ((wheels and dist < d.fear_wheels) or (shy and dist < d.shy)):
		var away := -to.normalized() if dist > 0.1 else Vector3.RIGHT
		for a: float in [0.0, 0.7, -0.7, 1.4, -1.4, PI]:   # куда отбежать, не упёршись в край поляны
			var q := p + away.rotated(Vector3.UP, a) * 7.0
			if Vector2(q.x - f["pos"].x, q.z - f["pos"].z).length() < float(f["r"]) and _find_free(_cell_of(q)):
				b["goal"] = q
				b["do"] = 3
				b["t"] = 3.0
				break
	var act := int(b["do"])
	if act == 1 or act == 3:
		var g: Vector3 = b["goal"]
		var v := Vector3(g.x - p.x, 0, g.z - p.z)
		if v.length() < 0.4 or float(b["t"]) < 0.0:
			b["do"] = 2
			b["t"] = randf_range(1.0, 3.0)
		else:
			var want := atan2(-v.x, -v.z)
			lk.rotation.y = lerp_angle(lk.rotation.y, want, minf(1.0, delta * (7.0 if act == 3 else 2.5)))
			var sp := (d.run if act == 3 else d.walk) * maxf(0.0, cos(angle_difference(lk.rotation.y, want)))
			var q := p - lk.basis.z * sp * delta
			if _find_free(_cell_of(q)) or not _find_free(_cell_of(p)):
				lk.position = _bird_ground(q)
				b["pos"] = lk.position + Vector3(0, 1.2, 0)
			else:
				b["t"] = -1.0   # дерево на пути — передумала
			lk.look_yaw = 0.0
			lk.graze = 0.0
			lk.step(delta, sp)
			return
	elif float(b["t"]) < 0.0:
		var r := randf()
		b["t"] = randf_range(3.0, 8.0)
		b["do"] = 0 if r < 0.45 else (2 if r < 0.6 else 1)
		if int(b["do"]) == 1:
			var q := _bird_free(f, _bird_rng, 0.12, 0.92)
			if q != Vector3.INF:
				b["goal"] = q
				b["t"] = p.distance_to(q) / maxf(0.2, d.walk) + 3.0
	var sees := dist < d.look_from and not driving
	lk.look_yaw = angle_difference(lk.rotation.y, atan2(-to.x, -to.z)) if sees else 0.0
	lk.graze = 1.0 if act == 0 and not (sees and dist < d.look_from * 0.6) else 0.0
	lk.step(delta, 0.0)

# ───── СЕСТЬ, УГОСТИТЬ ─────

# транспорт открыт? Общая галочка «Транспорт с самого начала» — config/transport.tres (12l_transport.gd)
func _bird_ready() -> bool:
	return not has_method("_tr_ready") or bool(call("_tr_ready", "bird"))

func _bird_tame(b: Dictionary) -> bool:
	return not _birds().tame or poi_done.has(String(b["key"]))

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "bird":
		return super(it)
	var nm := (it["def"] as RideBirdDef).title
	if not _bird_tame(it):
		return "[E] Угостить: %s (%d из %d)" % [nm, int(_bird_trust.get(it["key"], 0)), _birds().treats]
	return "[E] Сесть: %s" % nm if _birds().ride else nm

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "bird":
		super()
		return
	var it := cur_interact
	if not _bird_tame(it):
		_bird_treat(it)
	elif not _birds().ride:
		_bird_glad(it)
	elif not _bird_ready():
		_say(_birds().not_yet_text, 1.8)
	else:
		_mount_toggle()

func _bird_glad(it: Dictionary) -> void:
	_burst((it["pos"] as Vector3) + Vector3(0, 0.8, 0), (it["def"] as RideBirdDef).accent, 8, 2.0)
	Audio.play("flap", it["pos"], -6.0, 1.3)

func _bird_treat(it: Dictionary) -> void:
	var food := ""
	for md: MaterialDef in _materials().values():
		if md.plant in BIRD_FOOD and _mat_count(md.id) > 0:
			food = md.id
			break
	if food == "":
		_say(_birds().no_food_text, 2.0)
		return
	_mat_take(food, 1)
	_bird_glad(it)
	it["do"] = 2
	it["t"] = 6.0
	var n := int(_bird_trust.get(it["key"], 0)) + 1
	_bird_trust[it["key"]] = n
	_popup(it["pos"], "− %s" % _mat_title(food), Color(0.85, 1.0, 0.8))
	if n >= _birds().treats:
		_poi_opened(String(it["key"]))
		(it["node"] as BirdLook).saddle(true)
		_say("%s теперь тебе доверяет" % (it["def"] as RideBirdDef).title, 2.5)
		_hero_save()

# сесть можно на птицу у деревни, на оставленную раньше и на птицу с поляны: сначала она становится «своей», дальше — обычный код
func _mount_toggle() -> void:
	if not riding:
		var it := cur_interact
		if String(it.get("kind", "")) in ["bird", "mount"] and it.get("node") != mount_node and is_instance_valid(it.get("node")):
			_bird_take(it)
	super()
	for it: Dictionary in interacts:   # из седла на соседнюю птицу не пересаживаются: E — слезть
		if String(it["kind"]) in ["bird", "mount"]:
			it["used"] = riding
	if mount_node is BirdLook:
		(mount_node as BirdLook).saddle(true)
		if riding and not driving:
			head.position.y = 0.7 + _wdef().mount_eye + maxf(0.0, (mount_node as BirdLook).seat() - 1.3)

func _bird_take(it: Dictionary) -> void:
	# прежняя остаётся ждать там, где стоит
	if is_instance_valid(mount_node):
		if my_bird.is_empty():
			_home_it = _mount_it
			_home_wait = _cell_of(mount_node.global_position)
		else:
			_mount_it["key"] = my_bird["key"]
			_mount_it["def"] = my_bird["def"]
			_bird_left.append(_mount_it)
	if String(it["kind"]) == "bird":
		var lk: BirdLook = it["node"]
		((it["field"] as Dictionary)["birds"] as Array).erase(it)
		interacts.erase(it)
		lk.reparent(world_root)
		lk.graze = 0.0
		lk.look_yaw = 0.0
		my_bird = {"key": it["key"], "def": it["def"]}
		_mount_it = {"kind": "mount", "pos": it["pos"], "node": lk}
	else:
		for i in range(_bird_left.size() - 1, -1, -1):
			if is_same(_bird_left[i], it):
				_bird_left.remove_at(i)
		my_bird = {"key": it["key"], "def": it["def"]} if it.has("key") else {}
		_mount_it = it
	mount_node = _mount_it["node"]

# брошенная птица сама уходит к своим, когда ты далеко
func _bird_home_again(pp: Vector3) -> void:
	for i in range(_bird_left.size() - 1, -1, -1):
		var l: Dictionary = _bird_left[i]
		var nd: Node3D = l["node"]
		if nd.global_position.distance_to(pp) < 90.0:
			continue
		_bird_left.remove_at(i)
		interacts.erase(l)
		nd.queue_free()
		for f: Dictionary in bird_fields:
			if String(l["key"]).begins_with("b:%s:" % _poi_key(f["cell"])):
				var q := _bird_free(f, _bird_rng, 0.15, 0.9)
				_bird_add(f, l["key"], l["def"], q if q != Vector3.INF else f["pos"], randf() * TAU)

# ближайшая к at клетка, где птица может ждать: у входа в пещеру бывает камень или вода
func _bird_stand(at: Vector2i) -> Vector2i:
	if at.x < 0:
		return at
	for r in 6:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var c := at + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and _walk(c) and pool_map[_idx(c.x, c.y)] != 1:
					return c
	return Vector2i(-1, -1)

# мир собран заново (вышли из пещеры, погибли): своя птица ждёт там, где оставлена, деревенская — там, где её оставили раньше
func _surf_mount_spawn() -> void:
	if my_bird.is_empty() or try_biome != null:
		if not _birds().tame:
			super()
		else:
			riding = false
			head.position.y = 0.7
			mount_node = null
			_mount_it = {}
		return
	var at := mount_cell
	mount_cell = _home_wait
	var mine := my_bird
	my_bird = {}
	_surf_mount_spawn()   # деревенская
	_home_it = _mount_it
	at = _bird_stand(at)
	if at.x < 0:
		mount_cell = Vector2i(-1, -1)
		return   # ждать негде — вернулась к своим
	mount_cell = at
	my_bird = mine
	var lk := BirdLook.new()
	world_root.add_child(lk)
	lk.build(mine["def"])
	lk.saddle(true)
	lk.global_position = _bird_ground(_cc(at))
	lk.rotation.y = randf() * TAU
	mount_node = lk
	_mount_it = {"kind": "mount", "pos": lk.global_position + Vector3(0, 1.2, 0), "node": lk}
	interacts.append(_mount_it)

# ───── ЕЗДА БЕЗ РЫВКОВ ─────
# Физика идёт своими тактами, кадры — своими. Птица, седок и камера рисуются между двумя последними тактами, все с одним и тем же сдвигом.
# По высоте ход ещё и сглажен: мелкие ступеньки земли гасят ноги.
var _rd_a := Vector3.INF
var _rd_b := Vector3.INF
var _rd_yaw := Vector2.ZERO
var _rd_y := 0.0
var _rd_vy := 0.0
var _rd_air := 0.0
var _rd_cam := 0.0
var _rd_k := 1.0   # где этот кадр между тактами; под окнами игра стоит, и он не меняется

func _rope_look(delta: float) -> void:   # сразу после движения героя, каждый такт
	super(delta)
	if not riding or driving or not is_instance_valid(mount_node):
		_rd_b = Vector3.INF
		return
	var p := player.global_position
	var yaw := player.rotation.y
	_rd_air = 0.0 if player.is_on_floor() else _rd_air + delta
	if _rd_b == Vector3.INF or Vector2(p.x - _rd_b.x, p.z - _rd_b.z).length() > 2.0 or absf(p.y - _rd_y) > 2.0:   # сели или перенесло
		_rd_y = p.y
		_rd_vy = 0.0
		_rd_a = p
		_rd_b = p
		_rd_yaw = Vector2(yaw, yaw)
		return
	var k := 0.25 if _rd_air < 0.1 else 0.6
	var was := _rd_y
	_rd_y += _rd_vy * delta
	var off := p.y - _rd_y
	_rd_y = clampf(_rd_y + off * k, p.y - 0.3, p.y + 0.3)
	_rd_vy += off * k * k / (2.0 - k) / delta
	if absf(p.y - was) < 0.0005 and absf(_rd_y - p.y) < 0.002:
		_rd_y = p.y
		_rd_vy = 0.0
	_rd_a = _rd_b
	_rd_b = Vector3(p.x, _rd_y, p.z)
	_rd_yaw = Vector2(_rd_yaw.y, yaw)

func _ride_on() -> bool:
	return _rd_b != Vector3.INF and riding and not driving

func _ride_shift() -> Vector3:
	return _rd_a.lerp(_rd_b, _rd_k) - player.global_position if _ride_on() and tp_on else Vector3.ZERO

func _ride_yaw() -> float:
	return lerp_angle(_rd_yaw.x, _rd_yaw.y, _rd_k) if _ride_on() and tp_on else player.rotation.y

func _ride_cam() -> float:
	return _wdef().mount_cam * smoothstep(0.0, 1.0, _rd_cam)

func _mount_tick(delta: float) -> void:
	_rd_k = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	super(delta)
	_rd_cam = move_toward(_rd_cam, 1.0 if riding and not driving else 0.0, delta * 1.5)
	if riding and not driving and mount_node is BirdLook:
		var lk := mount_node as BirdLook
		var f := -lk.global_basis.z * 0.8
		var p := lk.global_position
		lk.slope = (_surf_raw(p.x + f.x, p.z + f.z) - _surf_raw(p.x - f.x, p.z - f.z)) / 1.6 if surface and _rd_air < 0.1 and absf(_surf_raw(p.x, p.z) - p.y) < 0.6 else 0.0
		# на кочках ноги на миг теряют землю: это ещё не полёт
		lk.still = true
		lk.step(delta, Vector2(player.velocity.x, player.velocity.z).length(), not player.is_on_floor() and (_rd_air > 0.15 or player.velocity.y > 2.0))

func _mount_rider() -> Dictionary:
	return (mount_node as BirdLook).rider() if riding and not driving and is_instance_valid(mount_node) and mount_node is BirdLook else {}

func _mount_k(what: int) -> float:
	if my_bird.is_empty():
		return 1.0
	var d: RideBirdDef = my_bird["def"]
	return d.speed if what == 0 else d.jump

# ───── ПРАВКА НА ХОДУ ─────

func _bird_hot() -> void:
	if not OS.has_feature("editor"):
		return
	var md := {}
	for f: String in [BIRD_FILE] + FileWatch.res(BIRD_DIR.trim_suffix("/")):
		if FileAccess.file_exists(f):
			md[f] = FileWatch.md5(f)
			if f != BIRD_FILE and load(f) is RideBirdDef and FileAccess.file_exists((load(f) as RideBirdDef).own_vox):
				var v := (load(f) as RideBirdDef).own_vox
				md[v] = FileWatch.time(v)
	if not _bird_md.is_empty() and md != _bird_md:
		for f: String in md:
			if f.ends_with(".tres") and md[f] != _bird_md.get(f, ""):
				Game.reread(f)
		_bird_d = null
		_bird_dirty = true
		if mount_node is BirdLook:
			BirdLook.forget()
			(mount_node as BirdLook).build((mount_node as BirdLook).def)
			(mount_node as BirdLook).saddle(true)
		_log("Поляны топотунов: новые настройки" + (" — увидишь, когда слезешь" if riding else ""), Color(1.0, 0.85, 0.6))
	_bird_md = md
