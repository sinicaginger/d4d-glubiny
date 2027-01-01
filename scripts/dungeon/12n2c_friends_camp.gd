extends "res://scripts/dungeon/12n2b_friends_ride.gd"
# ПРИВАЛ: герой сел отдохнуть или постоял у костра — друзья рассаживаются кругом. Греются, жуют, играют в догонялки, спят,
# а самый близкий друг засыпает у героя на коленях. Встал и пошёл или показался враг — вскакивают и бегут следом.
# Где кто идёт в пути — 12n2_friends.gd (_fr_live), здесь тот же шаг, пока идёт привал. Позы делает CreatureLook: sit(), doze, eat.
# Настройки — config/creatures.tres → «Привал».

const FC_REST := 0        # сидит, смотрит на огонь
const FC_EAT := 1
const FC_PLAY := 2
const FC_SLEEP := 3
const FC_LAP := 4
const FC_FOOD := ["bilberry", "mushroom", "herb", "daisy"]
const FC_LAP_BIG := 0.43    # шире этого на коленях не поместится: ляжет рядом и положит голову

var _fc := {}               # идёт привал: {at (середина круга), fire, t, hero (где герой), yaw, key, spots {id → место}, lap (id)}
var _fc_still := 0.0

func _fr_tick(delta: float) -> void:
	if _live():
		_fc_tick(delta)
	super(delta)

func _fc_on() -> bool:
	return not _fc.is_empty()

func _fc_tick(delta: float) -> void:
	var v := Vector2(player.velocity.x, player.velocity.z).length()
	_fc_still = _fc_still + delta if v < 0.4 and not driving and not riding else 0.0
	var pp := player.global_position
	if not _crd().camp or driving or riding or swimming or climbing or wall_on or rope_on or _fr.is_empty() or not _fr_foe(pp).is_empty():
		_fc = {}
		return
	if _fc.is_empty():
		if not sitting and _fc_still < _crd().camp_wait:
			return
		var fire := _fc_fire(pp, _crd().camp_near)
		if not sitting and fire == Vector3.INF:
			return
		_fc = {"fire": fire != Vector3.INF, "at": fire, "t": 0.0, "key": 0, "spots": {}, "lap": ""}
		return _fc_lay()
	_fc["t"] = float(_fc["t"]) + delta
	if bool(_fc["fire"]) and _fc_fire(_fc["at"], 1.0) == Vector3.INF:   # костёр сложили
		_fc = {}
		return
	if not sitting:
		_fc["lap"] = ""
		var gone := pp.distance_to(_fc["at"]) > _crd().camp_near + 2.0 if bool(_fc["fire"]) else pp.distance_to(_fc["hero"]) > 2.0
		if gone:
			_fc = {}
			return
	_fc_lay()
	_fc_lap_pick()

# ближайший горящий костёр не дальше r (на земле), INF — нет
func _fc_fire(p: Vector3, r: float) -> Vector3:
	var out := Vector3.INF
	for it: Dictionary in interacts:
		if String(it["kind"]) == "campfire":
			var q: Vector3 = it["pos"]
			if q.distance_to(p) < r:
				r = q.distance_to(p)
				out = q - Vector3(0, 0.6, 0)
	return out

# ───── КРУГ: где кому сидеть ─────
# От героя в обе стороны по кругу, ближе всех — самые близкие друзья. Занято деревом или обрывом — место дальше по кругу, потом второй ряд

func _fc_lay() -> void:
	var ids: Array = [_crd().camp_ring, _fc["fire"]]
	for f: Dictionary in _fr:
		ids.append(f["id"])
	ids.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))   # порядок в строю не важен
	if hash(ids) == int(_fc["key"]):
		return
	_fc["key"] = hash(ids)
	_fc["hero"] = player.global_position
	var fs := _fr.duplicate()
	fs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _fc_love(a) > _fc_love(b))
	var sum := 1.5
	for f: Dictionary in fs:
		sum += _fr_wide(f) * 2.0 + 0.15
	var r := clampf(sum / TAU, _crd().camp_ring, _crd().camp_ring + 1.2)
	var pp := player.global_position
	if not bool(_fc["fire"]):      # без огня — круг перед героем
		_fc["at"] = _fr_floor(pp + _look_flat() * r * 0.8)
	var at: Vector3 = _fc["at"]
	var a0 := atan2(pp.x - at.x, pp.z - at.z)
	var spots := {}
	var way := [0.75 / r, 0.75 / r]        # сколько уже занято в каждую сторону от героя, рад
	for i in fs.size():
		var f: Dictionary = fs[i]
		var w := _fr_wide(f)
		var p := Vector3.INF
		while p == Vector3.INF and r < _crd().camp_ring + 5.0:
			var s := 0 if float(way[0]) <= float(way[1]) else 1
			var half := (w + 0.075) / r
			var a := float(way[s]) + half
			if a + half > PI:
				r += 1.3
				way = [0.3, 0.3 + 0.4 / r]
				continue
			var q := at + Vector3(sin(a0 + (a if s == 0 else -a)), 0, cos(a0 + (a if s == 0 else -a))) * (r + w * 0.5 + 0.12 * float(absi(hash(f["id"])) % 3))
			if _fr_can(q) and absf(_fr_floor(q).y - at.y) < 1.2:
				p = _fr_floor(q)
				way[s] = a + half
			else:
				way[s] = a + 0.15
		spots[f["id"]] = p if p != Vector3.INF else (f["node"] as Node3D).position
	_fc["spots"] = spots

func _fc_love(f: Dictionary) -> int:
	return int((cr_book.get(f["id"], {}) as Dictionary).get("hearts", 0)) * 1000 - int(_fr_wide(f) * 100.0)

func _fc_lap_pick() -> void:
	if not _crd().camp_lap or not sitting or not tp_on or String(_fc["lap"]) != "" or float(_fc["t"]) < _crd().camp_lap_after:
		return
	var best := {}
	for f: Dictionary in _fr:
		if best.is_empty() or _fc_love(f) > _fc_love(best):
			best = f
	_fc["lap"] = best["id"]

# место на коленях: точка и поворот. Герой сидит, вытянув правую ногу; большой ложится справа, головой на неё
func _fc_lap_at(f: Dictionary) -> Transform3D:
	var hero := Transform3D(Basis(Vector3.UP, player.rotation.y), player.global_position - Vector3(0, 0.9, 0))
	var w := _fr_wide(f)
	if w <= FC_LAP_BIG:
		return hero * Transform3D(Basis(Vector3.UP, 0.9), Vector3(0.05, 0.16, -0.3))
	var p := hero * Vector3(0.2 + w * 1.25, 0, -0.35)
	p.y = _fr_floor(p).y
	return Transform3D(hero.basis * Basis(Vector3.UP, PI * 0.5), p)

# ───── КАЖДЫЙ ДРУГ ─────

func _fr_live(f: Dictionary, i: int, delta: float) -> void:
	if not _fc_on():
		if not f.has("fc") or _fc_up(f, delta):
			super(f, i, delta)
		return
	_fr_always(f, delta)
	if not f.has("fc"):
		f["fc"] = {"do": FC_REST, "k": 0.0, "t": randf_range(3.0, 9.0), "wait": randf_range(0.0, 0.7), "new": true}
		f["find"] = {}
		f["foe"] = {}
		f["on"] = false
	var c: Dictionary = f["fc"]
	c["t"] = float(c["t"]) - delta
	c.erase("late")
	var lap := String(_fc["lap"]) == String(f["id"])
	if lap != (int(c["do"]) == FC_LAP):
		_fc_do(f, FC_LAP if lap else FC_REST, 6.0)
	if int(c["do"]) != FC_LAP and float(c["t"]) <= 0.0:
		_fc_next(f)
	match int(c["do"]):
		FC_PLAY:
			_fc_play(f, delta)
		FC_LAP:
			_fc_lap(f, delta)
		_:
			_fc_seat(f, delta)

func _fc_do(f: Dictionary, what: int, t: float) -> void:
	var c: Dictionary = f["fc"]
	_fc_food_end(c)
	c["do"] = what
	c["t"] = t
	c.erase("hop")

func _fc_night() -> bool:
	return surface and _is_night()

# чем заняться дальше. Днём больше едят и играют, ночью один за другим засыпают
func _fc_next(f: Dictionary) -> void:
	var c: Dictionary = f["fc"]
	var d := _crd()
	var was := int(c["do"])
	var long := float(_fc["t"])
	var sleep := (0.75 if _fc_night() else 0.15) * clampf(long / 25.0, 0.0, 1.0) if d.camp_sleep and was != FC_SLEEP else 0.0
	var x := randf()
	if x < sleep:
		return _fc_do(f, FC_SLEEP, randf_range(40.0, 90.0) if _fc_night() else randf_range(15.0, 35.0))
	x = randf()
	if d.camp_play and x < 0.35 and was != FC_PLAY and not _fr.any(func(o: Dictionary) -> bool: return o.has("fc") and int(o["fc"]["do"]) == FC_PLAY):
		for o: Dictionary in _fr:
			if not is_same(o, f) and o.has("fc") and int(o["fc"]["do"]) in [FC_REST, FC_EAT] and not o["fc"].has("new"):
				var t := randf_range(7.0, 11.0)
				var way := 1.0 if randf() < 0.5 else -1.0
				for q: Array in [[f, o, true], [o, f, false]]:
					_fc_do(q[0], FC_PLAY, t)
					q[0]["fc"]["mate"] = q[1]["id"]
					q[0]["fc"]["run"] = q[2]       # убегает, а не догоняет
					q[0]["fc"]["way"] = way
				(f["node"] as CreatureLook).cheer = 0.5
				_cr_cry(f["def"], (f["node"] as Node3D).position, -8.0, 1.25)
				return
	if d.camp_eat and x < 0.75 and was != FC_EAT:
		return _fc_do(f, FC_EAT, randf_range(6.0, 11.0))
	_fc_do(f, FC_REST, randf_range(5.0, 12.0))

# дойти, обходя огонь. true — пришёл
func _fc_go(f: Dictionary, goal: Vector3, sp: float, delta: float) -> bool:
	var p := (f["node"] as Node3D).position
	var at: Vector3 = _fc["at"]
	if bool(_fc["fire"]):
		var a := Vector2(p.x - at.x, p.z - at.z)
		var b := Vector2(goal.x - at.x, goal.z - at.z)
		var keep := 1.0 + _fr_wide(f)
		if a.distance_to(b) > 0.6 and Geometry2D.get_closest_point_to_segment(Vector2.ZERO, a, b).length() < keep:
			var turn := signf(a.angle_to(b)) * 0.6
			var q := a.rotated(turn).normalized() * maxf(keep + 0.3, a.length())
			goal = Vector3(at.x + q.x, p.y, at.z + q.y)
	if float(f["stuck"]) > 1.2:      # не пройти — сядет, где стоит
		f["stuck"] = 0.0
		return true
	return _fr_go(f, goal, sp, delta)

# садится или встаёт; true — уже в нужном положении
func _fc_sit(f: Dictionary, down: bool, delta: float) -> bool:
	var c: Dictionary = f["fc"]
	var lk: CreatureLook = f["node"]
	var k := move_toward(float(c["k"]), 1.0 if down else 0.0, delta * 2.8)
	c["k"] = k
	if down or k > 0.0:
		lk.sit(delta, smoothstep(0.0, 1.0, k), false, Vector3.ZERO)
	return k == (1.0 if down else 0.0)

func _fc_seat(f: Dictionary, delta: float) -> void:
	var c: Dictionary = f["fc"]
	var lk: CreatureLook = f["node"]
	var d: CreatureDef = f["def"]
	var p := lk.position
	var goal: Vector3 = (_fc["spots"] as Dictionary).get(f["id"], p)
	if float(c["wait"]) > 0.0:
		c["wait"] = float(c["wait"]) - delta
		lk.step(delta, 0.0)
		return
	var far := Vector2(goal.x - p.x, goal.z - p.z).length()
	if c.has("off") and far < 0.8 or far < 0.2:
		pass
	elif float(c["k"]) > 0.0:
		lk.doze = move_toward(lk.doze, 0.0, delta * 2.0)
		_fc_sit(f, false, delta)
		return
	elif _fc_go(f, goal, d.run * 0.8 if c.has("new") else maxf(1.5, d.walk * 1.6), delta):
		c["off"] = true
	else:
		return
	f["vel"] = Vector3.ZERO
	if c.has("new"):
		c.erase("new")
		lk.cheer = 0.9
		_cr_cry(d, p, -9.0, 1.1)
	var at: Vector3 = _fc["at"]
	lk.rotation.y = lerp_angle(lk.rotation.y, atan2(p.x - at.x, p.z - at.z), 1.0 - exp(-5.0 * delta))
	var what := int(c["do"])
	var asleep := what == FC_SLEEP and float(c["k"]) >= 1.0 and lk.cheer <= 0.0      # погладили — просыпается
	lk.doze = move_toward(lk.doze, 1.0 if asleep else 0.0, delta * (0.35 if asleep else 1.5))
	lk.look_yaw = _fc_look(f)
	if what == FC_EAT and lk.cheer <= 0.0:
		_fc_eat(f, delta)
	if asleep:
		f["cry"] = maxf(f["cry"], 5.0)      # спит — молчит
	_fc_sit(f, true, delta)

# куда смотрит сидящий: на тех, кто играет, на героя, на соседа, а больше всего — на огонь
func _fc_look(f: Dictionary) -> float:
	var lk: CreatureLook = f["node"]
	var to := Vector3.INF
	for o: Dictionary in _fr:
		if o.has("fc") and int(o["fc"]["do"]) == FC_PLAY and bool(o["fc"]["run"]):
			to = (o["node"] as Node3D).position
	if to == Vector3.INF:
		var x := fmod(_t + float(absi(hash(f["id"])) % 170) * 0.1, 17.0)
		if x < 4.0:
			to = player.global_position
		elif x > 14.0:
			to = (_fr[absi(hash(f["id"])) % _fr.size()]["node"] as Node3D).position
	var v := to - lk.position
	return 0.0 if to == Vector3.INF or Vector2(v.x, v.z).length() < 0.2 else angle_difference(lk.rotation.y, atan2(-v.x, -v.z))

# ───── ЕДА ─────

func _fc_eat(f: Dictionary, delta: float) -> void:
	var c: Dictionary = f["fc"]
	var lk: CreatureLook = f["node"]
	if float(c["k"]) < 1.0:
		return
	if not c.has("food"):
		var own: Array = (f["def"] as CreatureDef).likes.filter(func(id: String) -> bool: return _materials().has(id))
		var some: Array = FC_FOOD.filter(func(id: String) -> bool: return _materials().has(id))
		var id: String = own.pick_random() if not own.is_empty() else (some.pick_random() if not some.is_empty() else "")
		c["food"] = null
		if id != "":
			var it := _mat_item(id)
			var s := _sprite3d(_item_tex(it), 0.02, 0.0)
			_item_look(s, s.texture, _item_icon(it))
			_fr_root.add_child(s)
			var q := lk.position - lk.global_basis.z.normalized() * (_fr_wide(f) + 0.22)
			s.position = Vector3(q.x, _fr_floor(q).y + 0.14, q.z)
			c["food"] = s
	lk.eat = 1.0 if fmod(_t + lk.position.x, 2.6) < 1.7 else 0.0      # откусил, прожевал
	c["bite"] = float(c.get("bite", 0.5)) - delta
	if float(c["bite"]) < 0.0 and lk.eat > 0.0:
		c["bite"] = 0.7
		_burst(lk.position - lk.global_basis.z.normalized() * (_fr_wide(f) + 0.1) + Vector3(0, 0.2, 0), Color(0.75, 0.55, 0.6), 2, 0.8)
	if c["food"] != null and is_instance_valid(c["food"]):
		if Vanish.on():
			Vanish.dim(c["food"], 1.0 - clampf(float(c["t"]), 0.0, 1.0))
		else:
			(c["food"] as Node3D).scale = Vector3.ONE * clampf(float(c["t"]) / 5.0, 0.25, 1.0)

func _fc_food_end(c: Dictionary) -> void:
	if c.get("food") != null and is_instance_valid(c["food"]):
		(c["food"] as Node).queue_free()
	c.erase("food")

# ───── ДОГОНЯЛКИ ─────

func _fc_play(f: Dictionary, delta: float) -> void:
	var c: Dictionary = f["fc"]
	var lk: CreatureLook = f["node"]
	var d: CreatureDef = f["def"]
	lk.doze = move_toward(lk.doze, 0.0, delta * 3.0)
	c.erase("off")
	if float(c["k"]) > 0.0:
		_fc_sit(f, false, delta)
		return
	var mate := {}
	for o: Dictionary in _fr:
		if o["id"] == c["mate"] and o.has("fc") and int(o["fc"]["do"]) == FC_PLAY:
			mate = o
	if mate.is_empty() or float(f["stuck"]) > 0.7:
		c["t"] = 0.0
		f["stuck"] = 0.0
		return
	var at: Vector3 = _fc["at"]
	var r := 0.0
	for q: Vector3 in (_fc["spots"] as Dictionary).values():
		r = maxf(r, Vector2(q.x - at.x, q.z - at.z).length())
	r += 1.1
	var p := lk.position
	var a := atan2(p.x - at.x, p.z - at.z) + float(c["way"]) * 0.7
	var goal := at + Vector3(sin(a), 0, cos(a)) * (r + 0.4 * sin(_t * 1.7 + float(hash(f["id"]) % 6)))
	var sp := clampf(d.run * 0.75, 2.5, 5.0)
	var gap := p.distance_to((mate["node"] as Node3D).position)
	if bool(c["run"]):
		sp *= 1.1 if gap < 2.5 else 0.8      # подпускает поближе
	elif gap < 0.7 + _fr_wide(f) + _fr_wide(mate) and float(c["t"]) < 6.0 and not c.has("got"):
		# догнал: теперь убегает сам, в другую сторону
		for q: Dictionary in [f, mate]:
			q["fc"]["run"] = not bool(q["fc"]["run"])
			q["fc"]["way"] = -float(q["fc"]["way"])
			q["fc"]["got"] = true
			(q["node"] as CreatureLook).leap = 1.0
			(q["node"] as CreatureLook).leap_h = 0.6
		_cr_cry(d, p, -7.0, 1.3)
	else:
		sp *= 1.12
	_fr_go(f, goal, sp, delta)
	if float(c["t"]) < 0.1:
		lk.cheer = 1.0

# ───── НА КОЛЕНЯХ ─────

func _fc_lap(f: Dictionary, delta: float) -> void:
	var c: Dictionary = f["fc"]
	var lk: CreatureLook = f["node"]
	var to := _fc_lap_at(f)
	c.erase("off")
	if not c.has("hop"):
		if float(c["k"]) > 0.0 and lk.position.distance_to(to.origin) > 1.1:
			lk.doze = move_toward(lk.doze, 0.0, delta * 2.0)
			_fc_sit(f, false, delta)
			return
		var feet := Vector3(to.origin.x, lk.position.y, to.origin.z)
		if Vector2(feet.x - lk.position.x, feet.z - lk.position.z).length() > 0.9 + _fr_wide(f) * 0.5 and not _fc_go(f, feet, maxf(1.6, (f["def"] as CreatureDef).walk * 1.6), delta):
			return
		f["vel"] = Vector3.ZERO
		c["hop"] = 0.0
		c["from"] = lk.transform
	var u := minf(1.0, float(c["hop"]) + delta / 0.5)
	if u < 1.0 or float(c["hop"]) < 1.0:
		c["hop"] = u
		var a: Transform3D = c["from"]
		var e := smoothstep(0.0, 1.0, u)
		lk.position = a.origin.lerp(to.origin, e) + Vector3(0, sin(u * PI) * 0.35, 0)
		lk.rotation.y = lerp_angle(a.basis.get_euler().y, to.basis.get_euler().y, e)
		if u >= 1.0:
			_cr_cry(f["def"], lk.position, -9.0, 0.9)
	else:
		lk.position = to.origin
		lk.rotation.y = to.basis.get_euler().y
	var asleep := u >= 1.0 and lk.cheer <= 0.0
	lk.doze = move_toward(lk.doze, 1.0 if asleep else 0.0, delta * (0.3 if asleep else 1.5))
	lk.look_yaw = 0.0
	if asleep:
		f["cry"] = maxf(f["cry"], 5.0)
	_fc_sit(f, true, delta)

# ───── ПОДЪЁМ ─────

# привал кончился: просыпается, встаёт, спрыгивает с колен. true — уже на ногах
func _fc_up(f: Dictionary, delta: float) -> bool:
	var c: Dictionary = f["fc"]
	var lk: CreatureLook = f["node"]
	_fc_food_end(c)
	if not c.has("late"):
		c["late"] = randf_range(0.0, 0.25) + 0.35 * lk.doze * randf()
		if lk.doze > 0.5:
			lk.cheer = 0.6
	c["late"] = float(c["late"]) - delta
	lk.doze = move_toward(lk.doze, 0.0, delta * 3.0)
	if float(c["late"]) > 0.0 and float(c["k"]) > 0.0:
		lk.sit(delta, smoothstep(0.0, 1.0, float(c["k"])), false, Vector3.ZERO)
		return false
	var g := _fr_floor(lk.position)
	lk.position.y = move_toward(lk.position.y, g.y, delta * 2.0) if absf(lk.position.y - g.y) < 1.0 else lk.position.y
	if float(c["k"]) > 0.0 and not _fc_sit(f, false, delta):
		return false
	lk.doze = 0.0
	f.erase("fc")
	return true

# сел в машину прямо с привала
func _fc_drop(f: Dictionary) -> void:
	if f.has("fc"):
		_fc_food_end(f["fc"])
		f.erase("fc")
		(f["node"] as CreatureLook).doze = 0.0

func _fr_ride(delta: float) -> void:
	for f: Dictionary in _fr:
		_fc_drop(f)
	super(delta)

func _fr_clear() -> void:
	for f: Dictionary in _fr:
		if f.has("fc"):
			_fc_food_end(f["fc"])
	_fc = {}
	super()

# трава на привале примята, чтобы друзей было видно целиком
func _cr_tramplers() -> PackedVector4Array:
	var out := super()
	if not _fc_on() or not surface or _crd().trample <= 0.0:
		return out
	var at: Vector3 = _fc["at"]
	var r := 0.0
	for q: Vector3 in (_fc["spots"] as Dictionary).values():
		r = maxf(r, Vector2(q.x - at.x, q.z - at.z).length())
	out.insert(0, Vector4(at.x, at.y, at.z, minf(r, 5.0) + 1.0))
	if out.size() > 8:
		out.resize(8)
	return out
