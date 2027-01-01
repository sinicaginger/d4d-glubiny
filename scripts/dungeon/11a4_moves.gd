extends "res://scripts/dungeon/11a3_charge.gd"
# ГЛУБИНЫ · ПРИЁМЫ ВРАГОВ (config/fight.tres → «Приёмы врагов», сами приёмы — config/moves/*.tres, MoveDef).
# У врага новое состояние "move": на земле загорается пятно (GroundMark), заполняется, потом удар. Оглушили, убили — пятно гаснет.
# Кто что умеет, решает сам приём: списки mobs, hosts и «запасной для» (spare) — поэтому ночные и новые враги без приёма не остаются.

const MOVES := "res://config/moves"
const AIS := ["", "melee", "swarm", "ranged", "leaper", "exploder", "guard", "charger", "caster"]   # по порядку MoveDef.spare
const LEAP_TIME := 0.55

var _mv_all: Array[MoveDef] = []
var _mv_scan := 0.0
var _mv_zones: Array[Dictionary] = []   # пятна: {e, m, s, t, big, node, i}
var _mv_buffs: Array[Dictionary] = []   # панцири: {e, t, node}

func _moves() -> Array[MoveDef]:
	if _mv_all.is_empty():
		for f: String in Game._list_res(MOVES):
			var m := load(f) as MoveDef
			if m != null:
				_mv_all.append(m)
	return _mv_all

func _mv_host(e: Dictionary) -> bool:
	return e.has("gboss") or e.has("fboss") or e.has("host") or String(e["kind"]) == "boss"

# простой враг без супер-ударов (fight.tres → moves_small)
func _mv_plain(e: Dictionary) -> bool:
	return not _fd().moves_small and _fd().moves_small_who.has(String(e["kind"])) and not _mv_host(e)

# что умеет этот враг. Список короткий и собирается заново каждый раз: правки из P видны сразу
func _mv_of(e: Dictionary) -> Array[MoveDef]:
	var out: Array[MoveDef] = []
	var kind := String(e["kind"])
	var host := _mv_host(e)
	for m: MoveDef in _moves():
		if m.enabled and (m.mobs.has(kind) or (host and m.hosts.has(kind))):
			out.append(m)
	if out.is_empty() and not e.has("brain"):
		var ai := String(e["ai"]) if kind != "boss" else "caster"
		for m: MoveDef in _moves():
			if m.enabled and m.spare > 0 and AIS[m.spare] == ai:
				out.append(m)
	return out

func _mv_busy() -> int:
	var n := 0
	for e: Dictionary in enemies:
		n += int(String(e["state"]) == "move")
	return n

# ───── ЖИВОЙ БОЙ (fight.tres → «Живой бой») ─────

var _ans_click := false   # сейчас идёт обычный удар героя: не заряд, не пинок, не умение

func _do_melee_hit() -> void:
	_ans_click = _fd().live_on
	super()
	_ans_click = false

func _ans_stagger() -> float:
	return _fd().live_stagger if _ans_soft else 1.0

func _ans_cone() -> float:
	return _fd().live_aside if _fd().live_on else super()

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0, elem := "") -> void:
	var fd := _fd()
	if float(e.get("miss_t", 0.0)) > _t and fd.live_on:
		base *= fd.miss_damage
	if not _ans_click or _fg_chg > 0.0:
		super(e, base, dir, push, stun, elem)
		return
	var busy := String(e["state"]) in ["windup", "move", "leap", "charge"]
	var hold := _t < float(e.get("ans_rest", 0.0))
	if (busy or hold) and not _flurry_on():
		stun = 0.0
		push *= fd.live_push
	_ans_soft = true
	_ans_hold = hold
	super(e, base, dir, push, stun, elem)
	_ans_soft = false
	_ans_hold = false
	if not hold and float(e["stun"]) > 0.0:
		e["ans_rest"] = _t + float(e["stun"]) + fd.live_rest

# ударил мимо — пошатнулся: момент бить
func _enemy_strike(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float) -> void:
	e.erase("missed")
	super(e, en, pos, dir, dist)
	if not e.has("missed") or not _fd().live_on or _fd().miss_time <= 0.0 or float(e["hp"]) <= 0.0:
		return
	var big := float(e.get("poise", 0.0)) >= 0.75 or String(e["kind"]) == "boss" or _mv_host(e)
	var t := _fd().miss_time * (0.5 if big else 1.0)
	e["miss_t"] = _t + t
	e["stun"] = maxf(float(e["stun"]), t)

func _enemy_ai(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float, delta: float) -> void:
	var st := String(e["state"])
	if st == "move":
		_mv_tick(e, en, pos, dir, dist, delta)
		return
	if _fd().moves_on and not _mv_plain(e) and not bool(e.get("under", false)) and not e.has("small"):
		var cd := float(e.get("mv_cd", randf_range(1.5, 4.5))) - delta
		if cd <= 0.0 and (st == "chase" or st == "idle"):
			cd = 0.4
			if absf(player.global_position.y - 0.9 - float(e["gy"])) < 3.0 and _mv_busy() < _fd().moves_at_once and _los(pos + Vector3(0, 0.8, 0), player.global_position):
				var can := _mv_of(e).filter(func(m: MoveDef) -> bool:
					return dist >= m.range_m.x and dist <= m.range_m.y * _mv_big(e) and not (m.special == 2 and e.has("shell")) and is_same(e.get("mv_last"), m) == false)
				if can.is_empty() and e.has("mv_last"):
					e.erase("mv_last")   # приём один — тот же самый ещё раз
				elif not can.is_empty():
					_mv_start(e, can.pick_random(), dir)
					return
		e["mv_cd"] = cd
	super(e, en, pos, dir, dist, delta * (1.4 if float(e.get("rage", 0.0)) > _t else 1.0))   # после воя всё делает быстрее

# у крупных и пятно крупнее
func _mv_big(e: Dictionary) -> float:
	return clampf(sqrt((e["node"] as Node3D).scale.x), 1.0, 1.7)

func _mv_start(e: Dictionary, m: MoveDef, dir: Vector3) -> void:
	var warn := m.warn * _fd().moves_warn * CFG.enemy_windup_mult
	e["state"] = "move"
	e["token"] = false
	e["mv"] = m
	e["mv_last"] = m
	e["mv_t"] = 0.0
	e["mv_n"] = 0
	e["mv_warn"] = warn
	e["mv_end"] = warn + m.gap * float(m.count - 1)
	e["mv_dir"] = dir
	e["face"] = dir
	e["hit"] = false
	e.erase("cue_t")
	e.erase("mv_from")
	e["mv_cd"] = m.cooldown * randf_range(0.8, 1.25) / maxf(0.1, _fd().moves_often * CFG.enemy_aggression) * (0.55 if _mv_host(e) else 1.0) \
			* (0.7 if _mv_host(e) and float(e["hp"]) < float(e["max_hp"]) * 0.5 else 1.0)
	Audio.play("enemy_windup", (e["node"] as Node3D).global_position)

func _mv_mark(e: Dictionary, i: int) -> void:
	var m: MoveDef = e["mv"]
	var pos := (e["node"] as Node3D).global_position
	var pp := player.global_position
	var big := _mv_big(e)
	var dir: Vector3 = e["mv_dir"]
	var c := Vector3(pos.x, float(e["gy"]), pos.z)
	var r := m.size * big
	if m.shape == 1 or m.how == 3:
		var lead := player.velocity * 0.25 * float(e["mv_warn"])
		lead.y = 0.0
		c = pp + lead.limit_length(2.0) + Vector3(m.spread * sqrt(randf()), 0, 0).rotated(Vector3.UP, randf() * TAU) * (1.0 if m.spread > 0.0 and i > 0 else 0.35)
		if m.how == 3:   # возникнет за спиной
			c = pp - _look_flat() * 1.5
		if m.how == 1 and not bool(e["flying"]) and not _walk(_cell_of(c)):
			c = pp
		c = _ground(Vector3(c.x, pp.y - 0.9, c.z))
	elif m.shape == 0:
		r = maxf(r, float(e["rad"]) + 1.0)
	var s := {"k": [0, 0, 1, 2][m.shape], "c": c, "d": dir, "r": r, "w": m.width * big, "a": deg_to_rad(m.fan) * 0.5}
	var y := c.y
	var h := func(p: Vector3) -> float: return _ground(Vector3(p.x, y, p.z)).y
	var node := GroundMark.build(s, h, m.color)
	world_root.add_child(node)
	GroundMark.fill(node, 0.0, _fd().marks_bright)
	_mv_zones.append({"e": e, "m": m, "s": s, "t": 0.0, "warn": e["mv_warn"], "node": node, "i": i, "big": big, "fell": false})
	if i == 0:
		e["mv_to"] = c

func _mv_tick(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float, delta: float) -> void:
	var m: MoveDef = e["mv"]
	var t := float(e["mv_t"]) + delta
	e["mv_t"] = t
	while int(e["mv_n"]) < m.count and t >= float(e["mv_n"]) * m.gap:
		e["mv_n"] = int(e["mv_n"]) + 1
		_mv_mark(e, int(e["mv_n"]) - 1)
	var spr: Sprite3D = e["spr"]
	var warn := float(e["mv_warn"])
	var bm: Color = e["base_mod"]
	if t < float(e["mv_end"]):
		var hot := m.color.lerp(Color.WHITE, 0.25)
		spr.modulate = Color(hot, bm.a) if int(_t * 10.0) % 2 == 0 else bm
		spr.scale = Vector3.ONE * (1.0 + 0.14 * clampf(t / warn, 0.0, 1.0))
	match m.how:
		1:   # прыжок: последние полсекунды летит в пятно
			var lt := minf(LEAP_TIME, warn * 0.6)
			var q := clampf((t - warn + lt) / lt, 0.0, 1.0)
			if q > 0.0:
				if not e.has("mv_from"):
					e["mv_from"] = pos
					Audio.play("jump", pos, -4.0, 0.8)
				var to: Vector3 = e["mv_to"]
				var at := (e["mv_from"] as Vector3).lerp(to, q)
				pos = _emove(e, pos, Vector3(at.x - pos.x, 0, at.z - pos.z))
				e["lift"] = sin(q * PI) * (1.3 + 0.12 * (e["mv_from"] as Vector3).distance_to(to)) / maxf(0.5, en.scale.y)
		3:
			var gone := smoothstep(warn * 0.25, warn * 0.6, t) if t < warn else 0.0
			spr.modulate.a = bm.a * (1.0 - 0.9 * gone)
			if gone >= 1.0 and not e.has("mv_from"):
				e["mv_from"] = pos
				_burst(pos + Vector3(0, 0.8, 0), m.color, 12, 3.0)
				var to: Vector3 = e["mv_to"]
				if _walk(_cell_of(to)):
					pos = Vector3(to.x, pos.y, to.z)
					e["gy"] = to.y
		4:
			if dist > float(e["rad"]) + 0.9:
				pos = _emove(e, pos, dir * float(e["speed"]) * 0.6 * delta)
			e["face"] = dir
	en.global_position = Vector3(pos.x, en.global_position.y, pos.z)
	if t >= float(e["mv_end"]) + 0.02:
		_mv_calm(e)
		e["state"] = "recover"
		e["tt"] = m.rest * CFG.enemy_recover_mult

func _mv_calm(e: Dictionary) -> void:
	e["lift"] = 0.0
	var spr: Sprite3D = e["spr"]
	if is_instance_valid(spr):
		spr.modulate = e["base_mod"]
		spr.scale = Vector3.ONE

func _update_enemies(delta: float) -> void:
	super(delta)
	_mv_scan += delta
	if _mv_scan > 1.5 and OS.has_feature("editor"):   # положили в папку новый приём
		_mv_scan = 0.0
		if FileWatch.res(MOVES).size() != _mv_all.size():
			_mv_all.clear()
	var i := _mv_zones.size()
	while i > 0:
		i -= 1
		if i >= _mv_zones.size():
			continue
		var z: Dictionary = _mv_zones[i]
		if not is_instance_valid(z["node"]):
			_mv_zones.remove_at(i)
			continue
		var e: Dictionary = z["e"]
		var node: MeshInstance3D = z["node"]
		# сбит, убит или приручен: пятно гаснет без удара
		if not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0 or String(e["state"]) != "move" or not is_same(e.get("mv"), z["m"]) or not _fd().moves_on:
			if is_instance_valid(e["node"]) and is_same(e.get("mv"), z["m"]):
				_mv_calm(e)
				if String(e["state"]) == "move":
					e["state"] = "chase"
			GroundMark.drop(node)
			_mv_zones.remove_at(i)
			continue
		var m: MoveDef = z["m"]
		z["t"] = float(z["t"]) + delta * (0.5 if float(e["slow_t"]) > 0.0 else 1.0)
		var warn := float(z["warn"])
		if m.how == 4 and m.shape == 0:   # вихрь идёт вместе с хозяином
			var p := (e["node"] as Node3D).global_position
			(z["s"] as Dictionary)["c"] = Vector3(p.x, float(e["gy"]), p.z)
			GroundMark.move(node, Vector3(p.x, float(e["gy"]), p.z))
		GroundMark.fill(node, clampf(float(z["t"]) / warn, 0.0, 1.0), _fd().marks_bright)
		if not bool(z["fell"]) and float(z["t"]) > warn - 0.32 and m.look in [1, 2, 3, 4]:
			z["fell"] = true
			_mv_fall(z)
		if m.block and m.damage > 0.0:   # можно отбить: звезда парирования (11a2_parry_cue.gd)
			e["cue_t"] = maxf(0.0, warn - float(z["t"])) if GroundMark.inside(z["s"], player.global_position, 0.6) else INF
		if float(z["t"]) >= warn:
			e.erase("cue_t")
			_mv_zones.remove_at(i)
			GroundMark.flash(node)
			_mv_hit(z)
			if not _live():
				return
	_mv_buffs_tick()

# сверху падает то, чем бьёт приём
func _mv_fall(z: Dictionary) -> void:
	var m: MoveDef = z["m"]
	var s: Dictionary = z["s"]
	if int(s["k"]) != 0 or (m.look == 3 and m.shape != 1):
		return
	var r := float(s["r"])
	var n: int = {1: 1, 2: 11, 3: 3, 4: 4}[m.look]
	for i in n:
		var p := GroundMark.at(s, sqrt(randf()) * (0.9 if n > 1 else 0.0), randf())
		var b := BoxMesh.new()
		match m.look:
			1: b.size = Vector3.ONE * r * 0.75
			2: b.size = Vector3(0.05, 0.9, 0.05)
			3: b.size = Vector3.ONE * r * 0.28
			4: b.size = Vector3(0.22, 1.1, 0.22) * (0.6 + 0.35 * r)
		var node := MeshInstance3D.new()
		node.mesh = b
		node.material_override = _mat(m.color if m.look != 1 else Color(0.5, 0.47, 0.44), 0.0 if m.look == 1 else (1.2 if m.look == 3 else 0.35))
		node.rotation = Vector3(randf() * 0.25, randf() * TAU, randf() * 0.25)
		world_root.add_child(node)
		p.y = _ground(p).y
		node.global_position = p + Vector3(0, 6.5, 0)
		var tw := node.create_tween()
		tw.tween_property(node, "global_position:y", p.y + b.size.y * 0.3, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(randf() * 0.05)
		tw.tween_interval(0.5 + randf() * 0.4)
		if Vanish.on():
			tw.tween_callback(Vanish.melt.bind(node, 0.8))
			continue
		tw.tween_property(node, "scale", Vector3.ONE * 0.01, 0.25)
		tw.tween_callback(node.queue_free)

func _mv_hit(z: Dictionary) -> void:
	var e: Dictionary = z["e"]
	var m: MoveDef = z["m"]
	var s: Dictionary = z["s"]
	var en: Node3D = e["node"]
	var pp := player.global_position
	var c: Vector3 = s["c"]
	var far := c.distance_to(pp)
	# что видно и слышно
	var n := clampi(int(float(s["r"]) * 5.0), 6, 22)
	var dust := {0: Color(0.62, 0.56, 0.48), 1: Color(0.55, 0.5, 0.46)}
	for i in n:
		var p := GroundMark.at(s, sqrt(randf()), randf())
		p.y = _ground(Vector3(p.x, c.y, p.z)).y + 0.25
		_burst(p, dust.get(m.look, m.color) if i % 3 > 0 else m.color, 1, 3.5)
	if m.look == 5:
		_mv_roots(s, m.color)
	Audio.play("land_hard" if m.look in [0, 1, 5] else "explosion" if m.look == 3 else "splash" if m.look == 6 else "crate", c, -4.0, 0.9)
	shake = maxf(shake, 0.25 * clampf(1.0 - far / 14.0, 0.0, 1.0))
	if m.how == 2:   # рывок: сам проносится по полосе
		var v: Vector3 = s["d"]
		e["vel"] = v * sqrt(2.0 * 18.0 * float(s["r"]) * 0.8)
	_mv_special(e, m, c)
	if m.damage <= 0.0:
		return
	var feet := pp.y - 0.9
	var gy := _ground(Vector3(pp.x, feet, pp.z)).y
	var air := feet - gy
	if not GroundMark.inside(s, pp, 0.2) or absf(gy - c.y) > 3.0 or air > (0.35 if m.jump_over else 2.2):
		return
	last_hit_by = String(e["name"])
	var was := iframes
	_hurt_player(float(e["dmg"]) * m.damage * _fd().moves_damage, en.global_position if m.shape != 1 else c, e, m.block)
	if not _live() or was > 0.0 or iframes <= 0.0:
		return   # увернулся или отбил
	var out := pp - (en.global_position if int(s["k"]) != 0 else c)
	out.y = 0.0
	knock += (out.normalized() if out.length() > 0.2 else (s["d"] as Vector3)) * m.push
	match m.effect:
		1: timed["burn"] = maxf(float(timed.get("burn", 0.0)), 3.0)
		2: timed["poison"] = maxf(float(timed.get("poison", 0.0)), 4.0)
		3: timed["slowed"] = maxf(float(timed.get("slowed", 0.0)), 2.5)

func _mv_roots(s: Dictionary, col: Color) -> void:
	for i in clampi(int(float(s["r"]) * 2.2), 5, 16):
		var p := GroundMark.at(s, randf_range(0.08, 1.0), randf_range(0.1, 0.9))
		p.y = _ground(Vector3(p.x, (s["c"] as Vector3).y, p.z)).y
		var b := BoxMesh.new()
		b.size = Vector3(0.14, randf_range(0.7, 1.3), 0.14)
		var node := MeshInstance3D.new()
		node.mesh = b
		node.material_override = _mat(col.darkened(randf_range(0.1, 0.45)))
		node.rotation = Vector3(randf_range(-0.5, 0.5), randf() * TAU, randf_range(-0.5, 0.5))
		world_root.add_child(node)
		node.global_position = p - Vector3(0, b.size.y * 0.6, 0)
		var tw := node.create_tween()
		tw.tween_property(node, "global_position:y", p.y + b.size.y * 0.35, 0.09)
		tw.tween_interval(0.55 + randf() * 0.3)
		tw.tween_property(node, "global_position:y", p.y - b.size.y * 0.7, 0.3)
		tw.tween_callback(node.queue_free)

# ───── ОСОБОЕ: вой, панцирь, подмога, искры ─────

func _mv_special(e: Dictionary, m: MoveDef, c: Vector3) -> void:
	match m.special:
		1:
			for o: Dictionary in enemies:
				if is_instance_valid(o["node"]) and (o["node"] as Node3D).global_position.distance_to(c) < m.size + 4.0 and not o.has("lab_dummy"):
					o["rage"] = _t + m.special_time
					if not bool(o["aggro"]) and not bool(o.get("dormant", false)):
						_alert(o)
					_burst((o["node"] as Node3D).global_position + Vector3(0, float(o["h"]) + 0.3, 0), m.color, 8, 3.0)
		2:
			if not e.has("shell"):
				e["shell"] = e["arm"]
				e["arm"] = 0.92
				var sm := MeshInstance3D.new()   # видимая скорлупа
				var ball := SphereMesh.new()
				ball.radius = float(e["rad"]) / maxf(0.1, (e["node"] as Node3D).scale.x) + 0.35
				ball.height = float(e["h"]) / maxf(0.1, (e["node"] as Node3D).scale.y) + 0.5
				ball.radial_segments = 10
				ball.rings = 5
				sm.mesh = ball
				var mat := _mat(Color(m.color, 0.3), 0.6)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				sm.material_override = mat
				sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				(e["node"] as Node3D).add_child(sm)
				sm.position.y = ball.height * 0.45
				_mv_buffs.append({"e": e, "t": _t + m.special_time, "node": sm})
		3:
			var had := enemies.size()
			var fl := floor_level
			floor_level = int(e.get("lvl", floor_level))
			_summon(c, String(e["kind"]), 2)
			floor_level = fl
			for k in range(had, enemies.size()):
				enemies[k]["xp"] = 0   # подмогой опыт не накрутить
		4:
			_ring(c, 14, 8.0, float(e["dmg"]) * 0.6 * _fd().moves_damage, m.color, {"src": String(e["name"])})

func _mv_buffs_tick() -> void:
	for i in range(_mv_buffs.size() - 1, -1, -1):
		var b: Dictionary = _mv_buffs[i]
		if _t >= float(b["t"]) or not is_instance_valid((b["e"] as Dictionary)["node"]):
			_mv_buff_off(b)
			_mv_buffs.remove_at(i)

func _mv_buff_off(b: Dictionary) -> void:
	var e: Dictionary = b["e"]
	if e.has("shell"):
		e["arm"] = e["shell"]
		e.erase("shell")
		if is_instance_valid(b["node"]):
			(b["node"] as Node).queue_free()

# заряженный удар раскалывает панцирь, и враг стоит оглушённый
func _shell_break(e: Dictionary) -> void:
	if not e.has("shell"):
		return
	for i in range(_mv_buffs.size() - 1, -1, -1):
		if is_same(_mv_buffs[i]["e"], e):
			_mv_buff_off(_mv_buffs[i])
			_mv_buffs.remove_at(i)
	e["chg_rest"] = 0.0
	e["stun"] = maxf(float(e["stun"]), 1.5)
	var p := (e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) * 0.5, 0)
	_burst(p, Color(0.6, 0.9, 1.0), 24, 6.0)
	Audio.play("crate", p, 2.0, 0.7)
