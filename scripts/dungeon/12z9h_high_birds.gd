extends "res://scripts/dungeon/12z9h_needs_feel.gd"
# ПТИЦЫ НА ВОЗВЫШЕНИЯХ (config/high_birds.tres, HighBirdsDef). Стая — обычная запись в _packs с полем "sky": появляется и прячется как все.
# Враг — config/enemies/galewing.tres, вид — tools/beasts/figures/galewing*.py, взмахи — MobModel "raptor" (читает метку fly).
# Летает не по общему коду: у птицы e["sky"] = {st, …}, и каждый кадр её ставит _hb_live. e["y"] = 0, e["gy"] — высота самой птицы,
# поэтому ближний удар достаёт её только у земли, а стрела — везде.
# st: soar кружит у дома → ring над героем → aim зависла → dive бросок → down сидит на земле → rise взлетает.
# Высота считается от обычной земли этого мира (_hb_low), поэтому холмы, гребни и плато годятся одинаково. Приставка _hb_.

const HB_FILE := "res://config/high_birds.tres"
const HB_KIND := "galewing"

var high_flocks: Array[Dictionary] = []    # {at, rec}
var _hb_d: HighBirdsDef = null
var _hb_md := ""
var _hb_hot_t := 0.0
var _hb_next := 0.0                         # раньше этого мига никто не бросится
var _hb_low := 0.0                          # высота обычной земли

func _hbd() -> HighBirdsDef:
	if _hb_d == null:
		_hb_d = load(HB_FILE) as HighBirdsDef if ResourceLoader.exists(HB_FILE) else null
		if _hb_d == null:
			_hb_d = HighBirdsDef.new()
			_hb_d.enabled = false
	return _hb_d

func _hb_on() -> bool:
	return _hbd().enabled and surface and try_biome == null and not Game.nature_only() and _wdef().on_packs \
			and Game.enemy_defs.has(HB_KIND) and (Game.enemy_defs[HB_KIND] as EnemyDef).enabled

# ───── ГДЕ ЖИВУТ ─────

func _surf_car_spawn() -> void:   # после всех
	super()
	high_flocks.clear()
	_hb_build()

# обычная земля мира: ниже неё лежит две пятых суши
func _hb_level() -> float:
	var hs := PackedFloat32Array()
	for y in range(6, MAP_H - 6, 6):
		for x in range(6, MAP_W - 6, 6):
			var c := Vector2i(x, y)
			if _walk(c) and pool_map[_idx(x, y)] == 0:
				hs.append(_fh(c))
	if hs.is_empty():
		return INF
	hs.sort()
	return hs[int(float(hs.size()) * 0.4)]

# сюда птица может сесть: без камней, воды и обрыва под ногами
func _hb_flat(c: Vector2i) -> bool:
	var o := _cc(c)
	var h := _surf_raw(o.x, o.z)
	for k in 8:
		var v := Vector2.from_angle(TAU * k / 8.0) * 3.0
		if absf(_surf_raw(o.x + v.x, o.z + v.y) - h) > 2.4:
			return false
	return not _edge_near(o, 1.0)

func _hb_find() -> Array:
	var d := _hbd()
	var start := _camp_start()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("high birds") + int(surf_loc.get("seed", 1))
	var spots: Array = []   # [жребий, клетка]: чем выше место, тем вернее там стая
	for y in range(8, MAP_H - 8, 3):
		Loading.tick()
		for x in range(8, MAP_W - 8, 3):
			var c := Vector2i(x, y)
			var luck := rng.randf()
			var up := _fh(c) - _hb_low
			if up < d.from_height or not _walk(c) or surf_props.has(c) or pool_map[_idx(x, y)] != 0 or Vector2(c - start).length() * CELL < d.from_start:
				continue
			spots.append([luck + clampf(up / d.from_height - 1.0, 0.0, 1.5) * 0.5, c])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var most := roundi(d.per_km * float(MAP_W * MAP_H) * CELL * CELL * 1e-6)
	var used: Array[Vector2i] = []
	var out := []
	for s: Array in spots:
		if out.size() >= most:
			break
		var c: Vector2i = s[1]
		if not _surf_far(c, used, d.gap / CELL) or _village_near(c, 30.0) or not _hb_flat(c):
			continue
		used.append(c)
		out.append([c.x, c.y])
	return out

func _hb_clear() -> void:
	high_flocks.clear()
	for q: Vector2i in _packs:
		_packs[q] = (_packs[q] as Array).filter(func(rec: Dictionary) -> bool: return not rec.has("sky"))
	for list: Array in [_packs_live, _packs_q]:
		for i in range(list.size() - 1, -1, -1):
			if (list[i] as Dictionary).has("sky"):
				for e: Dictionary in list[i]["live"]:
					e["hid"] = true
				list.remove_at(i)
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if not e.has("hid") or not e.has("sky"):
			continue
		if is_same(lock_e, e):
			_lock_clear()
		if is_same(focus_enemy, e):
			focus_enemy = {}
		if is_instance_valid(e["node"]):
			(e["node"] as Node).queue_free()
		enemies.remove_at(i)

func _hb_build() -> void:
	_hb_clear()
	_hb_md = FileAccess.get_md5(HB_FILE) if FileAccess.file_exists(HB_FILE) else ""
	if not _hb_on():
		return
	var t0 := Time.get_ticks_msec()
	var d := _hbd()
	_hb_low = _hb_level()
	var key := str([MAP_W, d.from_height, d.per_km, d.gap, d.from_start, snappedf(_hb_low, 0.1)])
	var s: Dictionary = sv.get("high_birds", {})
	if String(s.get("key", "")) != key:
		s = {"key": key, "at": _hb_find()}
		sv["high_birds"] = s
	for a: Array in s["at"]:
		var c := Vector2i(int(a[0]), int(a[1]))
		var o := _cc(c)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([c, "high birds", int(surf_loc.get("seed", 1))])
		var ms: Array = []
		var turn := rng.randf() * TAU
		var many := rng.randi_range(mini(d.flock.x, d.flock.y), maxi(d.flock.x, d.flock.y))
		var lead := rng.randf() < d.leader
		for i in many:
			var v := Vector2.from_angle(turn + TAU * float(i) / float(many)) * (1.5 if many > 1 else 0.0)
			ms.append([Vector3(o.x + v.x, o.y, o.z + v.y), HB_KIND, lead and i == 0, 1.0])
		var rec := {"at": o, "lvl": _land_level(c), "m": ms, "live": [], "sky": true}
		var k := _pack_key(o)
		if not _packs.has(k):
			_packs[k] = []
		(_packs[k] as Array).append(rec)
		high_flocks.append({"at": o, "rec": rec})
	print("Птицы на возвышениях: %d стай, обычная земля %.1f м, %d мс" % [high_flocks.size(), _hb_low, Time.get_ticks_msec() - t0])

# ───── ПТИЦА ─────

func _spawn_enemy(pos: Vector3, kind: String, lvl := 0) -> Dictionary:
	var e := super(pos, kind, lvl)
	if kind == HB_KIND and not e.is_empty() and surface:
		var p: Vector3 = e["home"]
		var a := randf() * TAU
		e["sky"] = {"st": "soar", "a": a, "way": -1.0 if randf() < 0.5 else 1.0, "k": randf_range(0.8, 1.2), "cd": randf_range(1.0, 2.5), "t": 0.0, "hp": float(e["hp"]),
			"yaw": a, "pitch": 0.0, "roll": 0.0, "flap": 0.0, "fold": 0.0, "claw": 0.0, "v": Vector3.ZERO, "mad": 0.0}
		e["see"] = _hbd().see
		e["y"] = 0.0
		e["leash"] = 60.0
		e["ai"] = "swarm"
		(e["node"] as Node3D).global_position = _hb_soar_at(e)
		e["gy"] = (e["node"] as Node3D).global_position.y
		p.y = _surf_raw(p.x, p.z)
		e["home"] = p
	return e

func _hb_soar_at(e: Dictionary) -> Vector3:
	var s: Dictionary = e["sky"]
	var h: Vector3 = e["home"]
	var r := _hbd().soar_wide * float(s["k"])
	var p := h + Vector3(cos(s["a"]), 0, sin(s["a"])) * r
	p.y = maxf(h.y, _hb_ground(p)) + _hbd().soar_height * float(s["k"]) + sin(_t * 0.5 + float(e["ph"])) * 0.8
	return p

func _hb_ground(p: Vector3) -> float:
	var c := _cell_of(p)
	return _surf_raw(p.x, p.z) if _inb(c.x, c.y) else -99.0

func _update_enemies(delta: float) -> void:
	if surface and player != null and scr != "end":
		for e: Dictionary in enemies:
			if e.has("sky") and float(e["hp"]) > 0.0 and is_instance_valid(e["node"]):
				_hb_live(e, delta)
	super(delta)

# герой забрался к ним: иначе с равнины их не разозлить. Ударил сам — злятся и так
func _hb_near(e: Dictionary) -> bool:
	var h: Vector3 = e["home"]
	var pp := player.global_position
	var far := Vector2(pp.x - h.x, pp.z - h.z).length()
	if float((e["sky"] as Dictionary)["mad"]) > 0.0:
		return far < _hbd().land * 1.6
	return far < _hbd().land and pp.y - 0.9 > h.y - _hbd().guard_below

func _hb_live(e: Dictionary, delta: float) -> void:
	var d := _hbd()
	var s: Dictionary = e["sky"]
	var en: Node3D = e["node"]
	var p := en.global_position
	var pp := player.global_position
	var st := String(s["st"])
	s["t"] = float(s["t"]) + delta
	s["cd"] = float(s["cd"]) - delta
	s["mad"] = maxf(0.0, float(s["mad"]) - delta)
	var hurt := float(e["hp"]) < float(s["hp"]) - 0.01
	s["hp"] = float(e["hp"])
	if hurt:
		s["mad"] = 12.0
		if bool(e["aggro"]) == false and _hb_near(e):
			e["aggro"] = true
	if bool(e["aggro"]) and not _hb_near(e) and not st in ["dive", "down"]:
		e["aggro"] = false
	e["token"] = false
	# ослабла, оглушена или подстрелена в броске — падает
	var weak := e.has("weak_t") and _t < float(e["weak_t"])
	if st != "down" and st != "fall" and (weak or float(e["stun"]) > 0.6 or hurt and d.shot_drops and st in ["aim", "dive"]):
		st = _hb_to(e, "fall")
		s["v"] = (s["v"] as Vector3) * 0.3
	var want := p
	var top := d.soar_speed
	var flap := 0.0
	var fold := 0.0
	var claw := 0.0
	match st:
		"soar":
			e["state"] = "idle"
			s["a"] = float(s["a"]) + float(s["way"]) * d.soar_speed / maxf(2.0, d.soar_wide * float(s["k"])) * delta
			want = _hb_soar_at(e)
			top = d.soar_speed * (1.25 if p.distance_squared_to(want) > 9.0 else 1.0)
			flap = clampf((want.y - p.y) * 0.5, 0.0, 1.0)
			if fmod(_t + float(e["ph"]) * 3.0, 7.0) < 1.2:   # изредка пара взмахов
				flap = maxf(flap, 0.7)
			if bool(e["aggro"]):
				st = _hb_to(e, "ring")
				s["cd"] = randf_range(d.wait.x, d.wait.y)
		"ring":
			e["state"] = "chase"
			if not bool(e["aggro"]):
				st = _hb_to(e, "soar")
				var h: Vector3 = e["home"]
				s["a"] = atan2(p.z - h.z, p.x - h.x)
			else:
				s["a"] = float(s["a"]) + float(s["way"]) * 0.75 * delta
				want = pp + Vector3(cos(s["a"]), 0, sin(s["a"])) * d.ring_wide * float(s["k"])
				want.y = maxf(pp.y - 0.9 + d.ring_height * float(s["k"]), _hb_ground(want) + 2.5)
				top = d.soar_speed * 1.5
				flap = 0.75
				if float(s["cd"]) <= 0.0 and _t >= _hb_next and p.distance_to(want) < 6.0 and _hb_may(e, pp):
					st = _hb_to(e, "aim")
					_hb_next = _t + d.aim + 1.6
					Audio.play_of("enemy_alert", HB_KIND, p, 0.0, 1.35)
		"aim":
			# зависла: чуть отходит вверх и назад, крылья широко, когти вперёд
			e["state"] = "windup"
			e["pending_charge"] = true
			e["tt"] = maxf(0.0, d.aim - float(s["t"]))
			var back := Vector3(p.x - pp.x, 0, p.z - pp.z).normalized()
			want = pp + back * d.ring_wide + Vector3(0, d.ring_height + 0.4 - 0.9, 0)
			want.y = maxf(want.y, _hb_ground(want) + 2.0)
			top = 3.0
			flap = 1.0
			claw = clampf(float(s["t"]) / d.aim, 0.0, 1.0)
			_hb_blink(e, true)
			if float(s["t"]) >= d.aim * CFG.enemy_windup_mult:
				_hb_blink(e, false)
				if not bool(e["aggro"]):
					st = _hb_to(e, "ring")
				else:
					st = _hb_to(e, "dive")
					var to := pp + Vector3(player.velocity.x, 0, player.velocity.z).limit_length(6.0) * 0.18 - Vector3(0, 0.35, 0)
					s["dir"] = (to - p).normalized()
					s["left"] = to.distance_to(p) + 2.2
					e["hit"] = false
					e["cdir"] = Vector3((s["dir"] as Vector3).x, 0, (s["dir"] as Vector3).z).normalized()
		"dive":
			e["state"] = "charge"
			e.erase("pending_charge")
			fold = 1.0
			claw = 1.0
			var dir: Vector3 = s["dir"]
			var go := d.dive_speed * delta
			s["left"] = float(s["left"]) - go
			var np := p + dir * go
			var g := _hb_ground(np)
			var hill := g > np.y + 1.2                     # склон круче броска
			np.y = maxf(np.y, g + 0.1)
			s["v"] = dir * d.dive_speed
			_hb_put(e, np)
			if not bool(e["hit"]) and Vector2(np.x - pp.x, np.z - pp.z).length() < float(e["rad"]) + 0.75 and absf(np.y - (pp.y - 0.3)) < 1.5:
				e["hit"] = true
				last_hit_by = String(e["name"])
				knock += (e["cdir"] as Vector3) * 5.0
				_hurt_player(float(e["dmg"]), np, e)
				if float(e["stun"]) <= 0.0:
					s["v"] = dir * d.dive_speed * 0.5
					st = _hb_to(e, "rise")
			if st == "dive" and (float(s["left"]) <= 0.0 or hill):
				if _hb_land(np):
					st = _hb_to(e, "down")
					_burst(np + Vector3(0, 0.3, 0), Color(0.93, 0.9, 0.82), 10, 3.0)
					Audio.play("crate", np, -8.0, 1.3)
				else:
					st = _hb_to(e, "rise")   # под ней обрыв или вода: не садится
			_hb_pose(e, delta, 0.0, fold, claw)
			return
		"fall":
			e["state"] = "chase"
			_hb_blink(e, false)
			var v: Vector3 = s["v"]
			v.y -= 20.0 * delta
			v.x *= 1.0 - minf(1.0, delta * 2.0)
			v.z *= 1.0 - minf(1.0, delta * 2.0)
			s["v"] = v
			var np := p + v * delta
			var g := _hb_ground(np)
			if np.y <= g:
				np.y = g
				if _hb_land(np):
					st = _hb_to(e, "down")
					_burst(np + Vector3(0, 0.3, 0), Color(0.93, 0.9, 0.82), 12, 3.5)
				else:
					st = _hb_to(e, "rise")
			_hb_put(e, np)
			_hb_pose(e, delta, 0.35, 0.3, 0.3)
			return
		"down":
			e["state"] = "recover"
			s["v"] = (s["v"] as Vector3).move_toward(Vector3.ZERO, delta * 40.0)
			var np := Vector3(p.x, _hb_ground(p), p.z)
			_hb_put(e, np)
			if float(s["t"]) >= d.down and not weak and float(e["stun"]) <= 0.0:
				st = _hb_to(e, "rise")
				Audio.play_of("enemy_alert", HB_KIND, p, -8.0, 1.5)
			_hb_pose(e, delta, 0.0, 0.55, 0.72)
			return
		"rise":
			e["state"] = "chase"
			want = p + Vector3((s["v"] as Vector3).x, 0, (s["v"] as Vector3).z).normalized() * 3.0
			want.y = maxf(_hb_ground(want), pp.y - 0.9) + d.ring_height + 1.0
			top = d.soar_speed * 1.1
			flap = 1.0
			if p.y > maxf(_hb_ground(p), pp.y - 0.9) + d.ring_height * 0.75 or float(s["t"]) > 2.5:
				st = _hb_to(e, "ring" if bool(e["aggro"]) else "soar")
				s["a"] = atan2(p.z - pp.z, p.x - pp.x)
				s["cd"] = randf_range(d.wait.x, d.wait.y)
	# плавно к нужному месту: разгон ограничен, поэтому линии полёта круглые
	var sl := 0.5 if float(e["slow_t"]) > 0.0 else 1.0
	var gap := want - p
	var aimv := gap.normalized() * minf(gap.length() * 2.5, top * sl)
	var vv := (s["v"] as Vector3).move_toward(aimv, delta * (14.0 if st != "soar" else 7.0))
	s["v"] = vv
	var q := p + vv * delta
	q.y = maxf(q.y, _hb_ground(q) + 0.2)
	_hb_put(e, q)
	_hb_pose(e, delta, flap, fold, claw)

func _hb_to(e: Dictionary, st: String) -> String:
	var s: Dictionary = e["sky"]
	if String(s["st"]) == "aim":
		_hb_blink(e, false)
	s["st"] = st
	s["t"] = 0.0
	e.erase("pending_charge")
	return st

func _hb_may(e: Dictionary, pp: Vector3) -> bool:
	return _attackers() < maxi(1, CFG.max_attackers) and not timed.has("invis") and _los((e["node"] as Node3D).global_position, pp) \
			and not enemies.any(func(o: Dictionary) -> bool: return o.has("sky") and String((o["sky"] as Dictionary)["st"]) in ["aim", "dive"])

# здесь можно сесть: не вода, не камень и не обрыв
func _hb_land(p: Vector3) -> bool:
	var c := _cell_of(p)
	return _inb(c.x, c.y) and _walk(c) and pool_map[_idx(c.x, c.y)] == 0 and absf(_hb_ground(p) - p.y) < 1.5

func _hb_blink(e: Dictionary, on: bool) -> void:
	var spr: Sprite3D = e["spr"]
	var bm: Color = e["base_mod"]
	spr.modulate = Color(1.0, 0.9, 0.55, bm.a) if on and int(_t * 12.0) % 2 == 0 else bm

func _hb_put(e: Dictionary, p: Vector3) -> void:
	e["gy"] = p.y
	(e["node"] as Node3D).global_position = p

# наклоны и крылья — в метку fly модели
func _hb_pose(e: Dictionary, delta: float, flap: float, fold: float, claw: float) -> void:
	if not e.has("m3d") or not is_instance_valid(e["m3d"]):
		return
	var s: Dictionary = e["sky"]
	var v: Vector3 = s["v"]
	var st := String(s["st"])
	var fl := Vector2(v.x, v.z).length()
	var pitch := clampf(-atan2(v.y, maxf(fl, 2.0)), -0.7, 1.2)
	var roll := 0.0
	if fl > 1.0:
		var yaw := atan2(v.x, v.z)
		roll = clampf(angle_difference(float(s["yaw"]), yaw) / maxf(delta, 0.001) * -0.35, -0.75, 0.75)
		s["yaw"] = yaw
	if st == "aim":
		pitch = -0.65
		roll = 0.0
	elif st == "down":
		pitch = -0.28
		roll = sin(_t * 9.0) * 0.05
	var k := minf(1.0, delta * (7.0 if st != "dive" else 14.0))
	s["pitch"] = lerpf(float(s["pitch"]), pitch, k)
	s["roll"] = lerpf(float(s["roll"]), roll, k * 0.5)
	s["flap"] = lerpf(float(s["flap"]), flap, k)
	s["fold"] = lerpf(float(s["fold"]), fold, k)
	s["claw"] = lerpf(float(s["claw"]), claw, k)
	(e["m3d"] as Node3D).set_meta("fly", [s["flap"], s["fold"], s["pitch"], s["roll"], s["claw"], 1.0 if st == "down" else 0.0])

# ───── ОБЩИЙ КОД ЕЁ НЕ ДВИГАЕТ ─────

func _enemy_ai(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float, delta: float) -> void:
	if e.has("sky"):
		e["face"] = dir
		return
	super(e, en, pos, dir, dist, delta)

func _emove(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	return pos if e.has("sky") and String((e["sky"] as Dictionary)["st"]) != "down" else super(e, pos, mv)

func _ground_enemy(e: Dictionary, en: Node3D, pos: Vector3, delta: float) -> void:
	if not e.has("sky"):
		super(e, en, pos, delta)
		return
	en.global_position = Vector3(pos.x, float(e["gy"]), pos.z)

func _alert(e: Dictionary) -> void:
	if e.has("sky") and not _hb_near(e) and float(e["hp"]) >= float(e["max_hp"]):
		return
	super(e)

# в книге: где живёт и как дерётся
func _beast_home(d: EnemyDef) -> String:
	var was := super(d)
	if d.id != HB_KIND or not _hbd().enabled:
		return was
	return "возвышения" if was == "" else was + ", возвышения"

func _beast_habit(d: EnemyDef) -> String:
	return "кружит над головой и бросается вниз, промахнётся — сидит на земле" if d.id == HB_KIND else super(d)

# страшной ночью птицы прячутся
func _nt_stays(e: Dictionary) -> bool:
	return not e.has("sky") and super(e)

func _car_frame(delta: float) -> void:
	super(delta)
	if not surface or scr != "play" or not OS.has_feature("editor"):
		return
	_hb_hot_t += delta
	if _hb_hot_t < 1.0:
		return
	_hb_hot_t = 0.0
	if try_biome == null and not Game.nature_only() and FileAccess.file_exists(HB_FILE) and _hb_md != FileWatch.md5(HB_FILE):
		_hb_d = Game.reread(HB_FILE) as HighBirdsDef
		_hb_build()
		_packs_tick(0.0, true)

# ───── ПУЛЬТ ─────

func _hb_trial() -> String:
	var pp := player.global_position
	var best := {}
	for f: Dictionary in high_flocks:
		if not ((f["rec"] as Dictionary)["m"] as Array).is_empty() and (best.is_empty() or (f["at"] as Vector3).distance_to(pp) < (best["at"] as Vector3).distance_to(pp)):
			best = f
	if best.is_empty():
		return "Рядом нет стай: в этом мире нет высоких мест, или птицы выключены"
	var o: Vector3 = best["at"]
	for t in 48:
		var p := o + Vector3(26.0 - float(t / 16) * 7.0, 0, 0).rotated(Vector3.UP, TAU * t / 16.0)
		var c := _cell_of(p)
		if _inb(c.x, c.y) and _walk(c) and not surf_props.has(c) and pool_map[_idx(c.x, c.y)] == 0:
			player.global_position = Vector3(p.x, _surf_raw(p.x, p.z) + 1.0, p.z)
			player.velocity = Vector3.ZERO
			player.rotation.y = atan2(p.x - o.x, p.z - o.z)
			_surf_near_now(c)
			_packs_tick(0.0, true)
			return "Ты у птиц"
	return "Вокруг ближайшей стаи некуда встать"
