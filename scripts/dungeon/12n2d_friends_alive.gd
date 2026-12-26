extends "res://scripts/dungeon/12n2c_friends_camp.gd"
# ДРУЗЬЯ ЖИВЫЕ В ДОРОГЕ: на скорости высовываются и визжат, в прыжке ликуют, ночью засыпают, в мороз дрожат и жмутся друг к другу,
# оборачиваются на зверей, врагов, находки и вышки. Где кто сидит и как качается — 12n2b_friends_ride.gd, места здесь не трогаются:
# меняется только настроение CreatureLook (thrill, doze, chill, peek, gaze).
# Настройки — config/creatures.tres → «Друзья живые в дороге».

const FA_LOOK := 4.5         # сколько смотрят, с
const FA_AGAIN := 90.0       # на то же самое второй раз — не раньше, с

var _fa_calm := 0.0          # сколько едем спокойно, с
var _fa_fast := 0.0          # 0…1: насколько быстро
var _fa_yell := 0.0          # до следующего общего визга, с
var _fa_flew := 0.0          # сколько длился полёт
var _fa_see := {}            # на что смотрят: {node | pos, key, t}
var _fa_seen := {}           # ключ → когда смотрели
var _fa_see_t := 0.0

func _fr_add(id: String, at: Vector3, yaw := 0.0) -> void:
	super(id, at, yaw)
	if not _fr.is_empty() and _fr[-1]["id"] == id:
		(_fr[-1]["node"] as CreatureLook).blinks = _crd().alive

func _fr_tick(delta: float) -> void:
	if _live() and _crd().alive:
		_fa_look_tick(delta)
		_fa_yells(delta)
	else:
		_fa_see = {}
	for f: Dictionary in _fr:
		_fa_mood(f, delta)
	super(delta)

# настроение пешком: мёрзнет и засматривается. В дороге остальное добавит _fr_ride
func _fa_mood(f: Dictionary, delta: float) -> void:
	var lk: CreatureLook = f["node"]
	lk.blinks = _crd().alive
	if not _live():
		return
	lk.chill = move_toward(lk.chill, 1.0 if _fa_cold(f) else 0.0, delta * 0.8)
	lk.gaze = _fa_gaze(f)
	if not f.has("sit"):
		lk.thrill = move_toward(lk.thrill, 0.0, delta * 3.0)
		lk.peek = lk.peek.move_toward(Vector3.ZERO, delta)
		if not f.has("fc"):
			lk.doze = move_toward(lk.doze, 0.0, delta * 3.0)      # выпал сонным или приехали

# ───── МОРОЗ ─────

func _fa_cold(f: Dictionary) -> bool:
	if not _crd().alive or not _crd().alive_cold or not surface or (f["def"] as CreatureDef).help == 7:
		return false       # тому, кто сам греет, мороз нипочём
	if _fc_on() and bool(_fc["fire"]) and f.has("fc") and float(f["fc"]["k"]) > 0.5:
		return false       # отогрелся у огня
	return _clim < -0.2 or _is_night() and _wdef().needs_enabled and need_warm < 45.0

# ───── НА ЧТО СМОТРЯТ ─────

func _fa_look_tick(delta: float) -> void:
	if not _fa_see.is_empty():
		_fa_see["t"] = float(_fa_see["t"]) + delta
		if float(_fa_see["t"]) > FA_LOOK or not _crd().alive_look or _fa_see.has("node") and not is_instance_valid(_fa_see["node"]):
			_fa_see = {}
			_fa_see_t = randf_range(3.0, 7.0)
		return
	_fa_see_t -= delta
	if _fa_see_t > 0.0 or not _crd().alive_look or _fr.is_empty() or not surface or _fc_on():
		return
	_fa_see_t = 0.6
	_fa_see = _fa_find()
	if _fa_see.is_empty():
		return
	_fa_seen[_fa_see["key"]] = _t
	if _fa_seen.size() > 60:
		_fa_seen.erase(_fa_seen.keys()[0])
	var f: Dictionary = _fr.pick_random()
	if (f["node"] as CreatureLook).doze < 0.3:
		_cr_cry(f["def"], (f["node"] as Node3D).global_position, -9.0, 1.2)

func _fa_find() -> Dictionary:
	var pp := player.global_position
	var best := {}
	var bd := _crd().alive_see
	var fresh := func(key: Variant) -> bool: return not _fa_seen.has(key) or _t - float(_fa_seen[key]) > FA_AGAIN
	for c: Dictionary in cr_wild:
		if _cr_alive(c):
			var n: Node3D = c["node"]
			var far := n.global_position.distance_to(pp) * 0.7      # родня интереснее всего
			if far < bd and fresh.call(n.get_instance_id()):
				bd = far
				best = {"node": n, "key": n.get_instance_id(), "t": 0.0}
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]) and not bool(e.get("under", false)) and float(e["hp"]) > 0.0:
			var n: Node3D = e["node"]
			var far := n.global_position.distance_to(pp)
			if far < bd and fresh.call(n.get_instance_id()):
				bd = far
				best = {"node": n, "key": n.get_instance_id(), "t": 0.0}
	for q: Dictionary in interacts:
		if String(q["kind"]) in ["chest", "find", "cargo", "parcel"] and not bool(q.get("used", false)) and not bool(q.get("open", false)):
			var at: Vector3 = q["pos"]
			var far := at.distance_to(pp)
			if far < bd and far > 3.0 and fresh.call(at):
				bd = far
				best = {"pos": at, "key": at, "t": 0.0}
	if best.is_empty():      # ничего живого рядом — вышка или деревня вдали
		bd = _crd().alive_see * 3.0
		for m: Dictionary in surf_marks:
			if String(m["kind"]) in ["tower", "captured", "village", "cave"]:
				var at := _cc(m["cell"])
				var far := Vector2(at.x - pp.x, at.z - pp.z).length()
				if far < bd and far > 25.0 and fresh.call(m["cell"]):
					bd = far
					best = {"pos": Vector3(at.x, pp.y + 2.0, at.z), "key": m["cell"], "t": 0.0}
	return best

# куда повернуть голову: каждый замечает чуть позже соседа. INF — никуда
func _fa_gaze(f: Dictionary) -> float:
	var late := 0.9 * float(absi(hash(f["id"])) % 100) * 0.01
	if _fa_see.is_empty() or float(_fa_see["t"]) < late or float(_fa_see["t"]) > FA_LOOK - 0.9 + late:
		return INF
	var lk: CreatureLook = f["node"]
	var at: Vector3 = (_fa_see["node"] as Node3D).global_position if _fa_see.has("node") else _fa_see["pos"]
	var v := lk.global_basis.orthonormalized().inverse() * (at - lk.global_position)
	return atan2(-v.x, -v.z)

# ───── ВИЗГ ─────

func _fa_yells(delta: float) -> void:
	_fa_yell -= delta
	for f: Dictionary in _fr:
		if f.has("yell"):
			f["yell"] = float(f["yell"]) - delta
			if float(f["yell"]) <= 0.0:
				f.erase("yell")
				(f["node"] as CreatureLook).cheer = maxf((f["node"] as CreatureLook).cheer, 0.7)
				_cr_cry(f["def"], (f["node"] as Node3D).global_position, -7.0, randf_range(1.3, 1.5))

# хором, но вразнобой; кричат не больше пятерых
func _fa_chorus(on: Array) -> void:
	_fa_yell = 14.0
	var n := 0
	for f: Dictionary in on:
		if (f["node"] as CreatureLook).doze < 0.5:
			if n < 5:
				f["yell"] = 0.02 + 0.16 * float(n) + randf() * 0.1
			n += 1

# ───── В МАШИНЕ, НА МОТОЦИКЛЕ, ВЕРХОМ ─────

func _fr_ride(delta: float) -> void:
	if _fr_dt > 0.0 and _live():
		_fa_ride(_fr_dt)
	super(delta)

func _fa_ride(dt: float) -> void:
	var d := _crd()
	var on: Array = _fr.filter(func(f: Dictionary) -> bool: return float(f.get("sit", 0.0)) >= 1.0)
	if on.is_empty():
		_fa_calm = 0.0
		return
	var fast := smoothstep(d.alive_from * 0.8, d.alive_from * 1.5, _fr_v.length()) if d.alive and d.alive_speed else 0.0
	if fast > 0.6 and _fa_fast <= 0.6 and _fa_yell <= 0.0:
		_fa_chorus(on)
	_fa_fast = fast
	# полёт: восторг, а приземлились — визг хором
	var fly := d.alive and d.alive_jump and _fr_air > 0.2
	if _fr_air > 0.0:
		_fa_flew = _fr_air
	else:
		if _fa_flew > 0.5 and d.alive and d.alive_jump:
			_fa_chorus(on)
		_fa_flew = 0.0
	# сон: спокойная ночная дорога убаюкивает по одному, тряска будит всех
	var night := d.alive and d.alive_sleep and surface and _is_night()
	if not night or _fr_jolt > d.alive_wake or _fr_air > 0.3 or not _fr_foe(player.global_position).is_empty():
		_fa_calm = 0.0
	else:
		_fa_calm += dt
	var room := _fr_room()
	if room.is_empty():
		return
	var axes := (room["xf"] as Transform3D).basis.orthonormalized()
	var heap := room.has("bed")
	var mid := Vector3.ZERO
	for f: Dictionary in on:
		mid += f["ball"]["p"] / float(on.size())
	for i in on.size():
		var f: Dictionary = on[i]
		var lk: CreatureLook = f["node"]
		var b: Dictionary = f["ball"]
		var h := absi(hash(f["id"]))
		# первый — рядом с водителем или прямо за спиной — следит за дорогой
		var nap := (i > 0 or on.size() == 1 and not heap) and _fa_calm > d.alive_nap + float(i - 1) * d.alive_nap * 0.45 and lk.cheer <= 0.0
		if not nap and lk.doze > 0.6 and _fa_calm < 0.1:      # разбудили
			lk.cheer = 0.5
		lk.doze = move_toward(lk.doze, 1.0 if nap else 0.0, dt * (0.3 if nap else 3.0))
		if lk.doze > 0.5:
			f["cry"] = maxf(f["cry"], 4.0)
		var t := maxf(fast, 1.0 if fly else 0.0) * (1.0 - lk.doze)
		lk.thrill = move_toward(lk.thrill, t, dt * 2.5)
		# высовывается в свою сторону, по очереди глубже и мельче; спящий и замёрзший — наоборот, к своим
		var p: Vector3 = b["p"]
		var side := signf(p.x) if heap and absf(p.x) > 0.12 else (1.0 if h % 2 == 0 else -1.0)
		var out := Vector3(side * (0.12 + 0.07 * sin(_t * 0.6 + float(h % 60) * 0.1)), 0.05, -0.05) * lk.thrill
		if heap:
			var near := mid - p
			out += near.limit_length(1.0) * Vector3(1, 0, 1) * 0.12 * maxf(lk.chill, lk.doze * 0.6)
		else:
			out += Vector3(0, 0, -0.05) * lk.chill
		var want := lk.global_basis.orthonormalized().inverse() * (axes * out) / maxf(0.2, float(b["k"]))
		lk.peek = lk.peek.lerp(want, 1.0 - exp(-4.0 * dt))
