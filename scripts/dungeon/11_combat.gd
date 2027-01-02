extends "res://scripts/dungeon/10b_ro_camera.gd"
# ГЛУБИНЫ · подземелье · атака, снаряды, добыча, взаимодействие
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── БОЙ ИГРОКА ─────────────────────────

var _weary_t := 0.0   # до этого времени «нет сил» второй раз не пишем

# сил на удар нет. Паузы удара (attack_cd) здесь нет нарочно: пока она идёт, силы не возвращаются,
# и частые нажатия держали бы героя без сил сколько угодно
func _weary() -> void:
	if _t < _weary_t:
		return
	_weary_t = _t + 0.6
	_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет сил", Color(1.0, 0.9, 0.4))

# во сколько раз меньше сил берёт удар → 11a3_charge.gd
func _tire_k() -> float:
	return 1.0

func _attack() -> void:
	if driving or get("rope_on") == true:
		return
	if attack_cd > 0.0 or blocking or guard_break > 0.0:
		return
	var hand: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	var use := String(hand.get("slot", ""))
	face_own = NAN
	if _own_way() and use in ["heal", "potion", "food"]:
		face_own = player.rotation.y   # пьёт и ест, как стоял
	elif _own_way() and use != "bomb" and use != "rope" and String(_weapon().get("type", "melee")) == "melee":
		_turn_to_hit(float(_weapon().get("reach", 2.0)) * CFG.hero_reach)
	elif _orbit_on() and (CFG.tp_face_on_attack or ro_on):
		player.rotation.y = _face_yaw()   # свободная камера: бьём туда, куда смотрит камера
		face_t = 0.6   # и ещё немного держим этот разворот (иначе на бегу герой отворачивается до удара)
	# в руке не оружие: зелье — выпить, бомба — бросить, верёвка — спустить
	var held: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	if not held.is_empty():
		match String(held["slot"]):
			"heal", "potion", "food":
				_drink(held)
				attack_cd = 0.35
				swing_t = 0.35
				return
			"bomb":
				_throw_bomb()
				attack_cd = 0.6
				return
			"rope":
				_use_rope()
				attack_cd = 0.4
				return
	var w := _weapon()
	var typ: String = w.get("type", "melee")
	if typ == "builder":
		return   # строительный жезл работает в 11b_builder.gd (держать кнопки)
	var dmg: float = (float(w["dmg"]) + _dmg_up(w)) * CFG.hero_damage
	var rate: float = maxf(0.3, float(S.get("rate", 1.0))) * CFG.hero_attack_speed
	var dir := _aim_dir()
	var from := _eye() + dir * 0.6 + Vector3(0, -0.15, 0)
	match typ:
		"magic":
			var mc: float = float(w["mana"]) * (0.6 if bool(S.get("grimoire", false)) else 1.0)
			if mana < mc:
				_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет MP", Color(0.5, 0.7, 1.0))
				attack_cd = 0.4
				return
			mana -= mc
			attack_cd = float(w["cd"]) / rate
			swing_t = 0.6
			var elem: String = w["elem"]
			var n := 1 + int(S.get("pel", 0))
			if elem == "spark":
				n += 2
			_fire(from, dir, float(w["speed"]), dmg, ELEM[elem], 1.0, elem, int(S.get("pierce", 0)), 0.14 if elem == "spark" else 0.1, n)
			_noise_at(player.global_position, 6.0)
			Audio.play("shoot", player.global_position)
		"bow":
			var sc: float = float(w["stam"]) * CFG.hero_attack_stamina * _tire_k()
			if stamina < sc:
				_weary()
				return
			var needs_ammo := not w.has("noammo")
			if needs_ammo and not _take_one("ammo"):
				_say("Стрелы кончились. Выпущенные лежат там, куда попали", 1.6)
				attack_cd = 0.5
				return
			if not bool(S.get("quiver", false)):
				stamina -= sc
			attack_cd = float(w["cd"]) / rate
			swing_t = 0.6
			Audio.play("shoot", player.global_position)
			var knives := String(w["n"]) == "Метательные ножи" if w.has("n") else w.has("fan")
			var extra := {"ammo": needs_ammo, "wstun": float(w.get("stun", 0.0)), "wpoison": bool(w.get("poison", false)),
				"chain": bool(w.get("chain", false)), "wboom": int(w.get("boom", 0)), "glue": float(w.get("glue", 0.0))}
			_fire(from, dir, float(w["speed"]), dmg, Color(0.85, 0.88, 0.95) if knives else Color(0.95, 0.9, 0.7), 0.6, "arrow",
				int(w.get("pierce", 0)) + int(S.get("pierce", 0)), 0.12 if knives else 0.08, int(w.get("fan", 1)) + int(S.get("pel", 0)), extra)
		_:
			var cost: float = float(w["stam"]) * CFG.hero_attack_stamina * _tire_k()
			if stamina < cost * 0.4:
				_weary()
				return
			stamina = maxf(0.0, stamina - cost)
			attack_cd = float(w["cd"]) / rate
			# серия: удар вовремя после предыдущего — следующий шаг; третий — завершающий (сильнее, но пауза длиннее)
			var now := Time.get_ticks_msec()
			combo_step = (combo_step + 1) % 3 if CFG.combo_enabled and CFG.combo_window > 0.0 and now <= combo_last else 0
			if CFG.combo_enabled and CFG.combo_window > 0.0:
				attack_cd *= 1.3 if combo_step == 2 else 0.85
				combo_last = now + int((attack_cd / _hero_k() + CFG.combo_window) * 1000.0)
			swing_t = 1.0
			swing_pending = true
			swing_what = "fist" if hand.is_empty() else "" if use == "weapon" else "item"
			_hero_lunge(float(w.get("reach", 2.0)) * CFG.hero_reach)
			Audio.play("swing", player.global_position)
			Audio.voice("attack", player.global_position, combo_step == 2)

func _fire(from: Vector3, dir: Vector3, spd: float, dmg: float, col: Color, size: float, elem: String, pierce: int, spread: float, n: int, extra: Dictionary = {}) -> void:
	for k in range(n):
		var a := (float(k) - float(n - 1) * 0.5) * spread
		var d := dir.rotated(Vector3.UP, a)
		var ex := {"elem": elem, "pierce": pierce, "bounce": int(S.get("bounce", 0)), "homing": float(S.get("homing", 0.0)),
			"bomb": bool(S.get("bomb", false))}
		if elem == "dark":
			ex["homing"] = float(ex["homing"]) + 3.0
		ex.merge(extra)
		if k > 0:
			ex["ammo"] = false
		var big := float(S.get("big", 1.0))
		_spawn_proj(from, d, spd, true, dmg * (1.0 if n == 1 else 0.8), col, size * big, ex)

# шаг к врагу при ударе (game_config hero_lunge): захваченная цель или ближайший враг впереди, до которого чуть не достать
func _hero_lunge(reach: float) -> void:
	if CFG.hero_lunge <= 0.0 or not player.is_on_floor() or riding or dodge_t > 0.0:
		return
	var pp := player.global_position
	var look := _look_flat()
	var best := INF
	var to := Vector3.ZERO
	for e: Dictionary in enemies:
		var en: Variant = e["node"]
		if not is_instance_valid(en) or not (en as Node3D).visible:
			continue
		var d := (en as Node3D).global_position - pp
		if absf(d.y) > 2.0:
			continue
		d.y = 0.0
		var gap := d.length() - float(e["rad"]) - reach * 0.7
		if gap > CFG.hero_lunge + reach * 0.3 or look.dot(d.normalized()) < 0.5:
			continue
		var score := gap - (100.0 if is_same(e, lock_e) else 0.0)
		if score < best and _los(pp, (en as Node3D).global_position + Vector3(0, float(e["h"]) * 0.5, 0)):
			best = score
			to = d.normalized() * clampf(gap, 0.0, CFG.hero_lunge)
	if to.length() > 0.05:
		knock += to.normalized() * sqrt(2.0 * 14.0 * to.length())   # knock гаснет на 14 м/с за секунду

func _do_melee_hit() -> void:
	var w := _weapon()
	if String(w.get("type", "melee")) != "melee" or not w.has("reach"):
		return
	var reach: float = float(w["reach"]) * CFG.hero_reach
	var arc: float = float(w.get("arc", 0.45)) - CFG.hero_arc_wide
	var dmg: float = (float(w["dmg"]) + _dmg_up(w)) * CFG.hero_damage
	var stun: float = w.get("stun", 0.0)
	dmg *= 1.0 + float(S.get("melee", 0.0))
	var ench: String = w.get("ench", "")
	var push := 6.0 * float(w.get("push", 1.0)) * CFG.hero_push
	var boom_every := int(w.get("boom", 0))
	if combo_step == 2 and CFG.combo_enabled and CFG.combo_window > 0.0:   # завершающий удар серии
		dmg *= CFG.combo_finisher
		push *= 1.8
		stun = maxf(stun, 0.45)
		arc *= 1.3
		reach *= 1.1
		shake = maxf(shake, 0.16)
	swing_count += 1
	var look := _look_flat()
	var pp := player.global_position
	var hit_any := false
	var hit_enemy := false
	for e: Dictionary in enemies.duplicate():
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			continue
		var to_e := en.global_position - pp
		to_e.y = 0.0
		var vdy := en.global_position.y - float(e["y"]) - (pp.y - 0.9)
		if to_e.length() <= reach + float(e["rad"]) and look.dot(to_e.normalized()) >= arc and vdy > -2.0 and vdy < 1.9 and _los(pp, en.global_position + Vector3(0, float(e["h"]) * 0.5, 0)):
			_hit_enemy(e, dmg, look, push, stun, ench)
			if float(w.get("push", 1.0)) > 2.0:
				e["kicked"] = 0.5
			if bool(w.get("chain", false)):
				_chain_bolt(e, dmg * 0.5, 2)
			if boom_every > 0 and swing_count % boom_every == 0:
				_blast(en.global_position + Vector3(0, 0.6, 0), dmg * 0.6, 2.2, Color(1.0, 0.55, 0.15))
			_own_strike(e, w, dmg)
			if randf() < float(S.get("double", 0.0)):
				_hit_enemy(e, dmg * 0.7, look, 2.0, 0.0, ench)
			hit_any = true
			hit_enemy = true
	if hit_enemy:
		_hitstop(0.045 if stun <= 0.0 else 0.08)
		shake = maxf(shake, clampf(dmg * 0.012, 0.06, 0.2))
	# клинок сбивает вражеские снаряды
	for p: Dictionary in projectiles:
		if bool(p["fp"]):
			continue
		var pn: Node3D = p["node"]
		if is_instance_valid(pn):
			var tp := pn.global_position - pp
			tp.y = 0.0
			if tp.length() < reach and look.dot(tp.normalized()) > 0.4:
				p["life"] = 0.0
				_popup(pn.global_position, "отбито", Color(0.8, 0.9, 1.0))
	for i in range(barrels.size() - 1, -1, -1):
		if i >= barrels.size():   # список мог очиститься посреди цикла (смерть героя, новый этаж)
			continue
		var b: Dictionary = barrels[i]
		var bp: Vector3 = b["pos"]
		var tb := bp - pp
		tb.y = 0.0
		if tb.length() <= reach + 0.4 and look.dot(tb.normalized()) >= 0.3:
			_break_barrel(i)
			hit_any = true
	var dist := 0.6
	while dist <= reach + 0.6:
		var c := _cell_of(pp + look * dist)
		var tl := _tile(c)
		if tl == CRACK:
			_break_crack(c)
			hit_any = true
			break
		if tl == DOOR:
			_hit_door(c, 1)
			hit_any = true
			break
		if tl == ROCK:
			# удар по стене выбивает воксели там, куда смотрит камера
			var cf := _aim_dir()
			if _own_way() and Vector3(cf.x, 0.0, cf.z).normalized().dot(look) < 0.5:
				cf = look   # камера смотрит в другую сторону — долбим то, что перед героем
			var hp3 := _ray_solid(_eye(), cf, reach + 0.8)
			var dr := CFG.melee_dig_radius * clampf(dmg / 8.0, 0.7, 1.8) * sqrt(float(w.get("dig", 1.0)))
			if hp3 != Vector3.INF and _dig(hp3 + cf * 0.15, dr):
				hit_any = true
			elif dist < 1.4:
				_burst(pp + look * (dist - 0.2) + Vector3(0, 0.6, 0), Color(0.7, 0.7, 0.7), 3, 2.0)
			break
		dist += 0.3
	if hit_any:
		shake = maxf(shake, 0.08)
	_noise_at(pp, 5.0)

func _own_strike(_e: Dictionary, _w: Dictionary, _dmg: float) -> void:
	pass   # → 12z9j_own_things.gd

func _blast(pos: Vector3, dmg: float, rad: float, col: Color) -> void:
	# взрыв игрока: ранит только врагов
	_burst(pos, col, 18, 6.0)
	shake = maxf(shake, 0.15)
	for e: Dictionary in enemies.duplicate():
		var en: Node3D = e["node"]
		if is_instance_valid(en) and en.global_position.distance_to(pos) < rad:
			_hit_enemy(e, dmg, en.global_position - pos, 6.0)
	for i in range(barrels.size() - 1, -1, -1):
		if i >= barrels.size():   # список мог очиститься посреди цикла (смерть героя, новый этаж)
			continue
		if (barrels[i]["pos"] as Vector3).distance_to(pos) < rad:
			_break_barrel(i)

# ───────────────────────── СНАРЯДЫ ─────────────────────────

func _spawn_proj(pos: Vector3, dir: Vector3, spd: float, fp: bool, dmg: float, col: Color, big := 1.0, ex: Dictionary = {}) -> void:
	var m := MeshInstance3D.new()
	var elem: String = ex.get("elem", "")
	if elem == "arrow":
		var bm := BoxMesh.new()
		bm.size = Vector3(0.04, 0.04, 0.7)
		m.mesh = bm
		m.material_override = _mat(col, 0.6)
	else:
		var sp := SphereMesh.new()
		sp.radius = 0.16
		sp.height = 0.32
		sp.radial_segments = 8
		sp.rings = 4
		m.mesh = sp
		m.material_override = _mat(col, 2.5)
	m.scale = Vector3.ONE * big
	m.position = pos
	world_root.add_child(m)
	var v := dir.normalized() * spd
	if elem == "arrow" and v.length() > 0.1:
		m.look_at_from_position(pos, pos + v, Vector3.UP if absf(v.normalized().y) < 0.99 else Vector3.RIGHT)
	var p := {"node": m, "vel": v, "fp": fp, "dmg": dmg, "life": 3.5, "col": col, "hit": [], "big": big}
	p.merge(ex)
	projectiles.append(p)

func _nearest_enemy(pos: Vector3, maxd: float, skip: Array) -> Dictionary:
	var best: Dictionary = {}
	var bd := maxd
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if not is_instance_valid(en) or skip.has(en.get_instance_id()):
			continue
		var d := en.global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = e
	return best

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		if i >= projectiles.size():   # список мог очиститься посреди цикла (смерть героя, новый этаж)
			continue
		if i >= projectiles.size():
			continue
		var p: Dictionary = projectiles[i]
		var pn: MeshInstance3D = p["node"]
		if not is_instance_valid(pn):
			projectiles.remove_at(i)
			continue
		p["life"] = float(p["life"]) - delta
		var vel: Vector3 = p["vel"]
		var fp: bool = p["fp"]
		if fp and float(p.get("homing", 0.0)) > 0.0:
			var tgt := _nearest_enemy(pn.global_position, 10.0, p["hit"])
			if not tgt.is_empty():
				var tn: Node3D = tgt["node"]
				var want := (tn.global_position + Vector3(0, float(tgt["h"]) * 0.5, 0) - pn.global_position).normalized() * vel.length()
				vel = vel.lerp(want, clampf(float(p["homing"]) * delta, 0.0, 1.0))
				p["vel"] = vel
		if not fp and float(p.get("ehoming", 0.0)) > 0.0:
			var want2 := (player.global_position - pn.global_position).normalized() * vel.length()
			vel = vel.lerp(want2, clampf(float(p["ehoming"]) * delta, 0.0, 1.0))
			p["vel"] = vel
		if p.has("grav"):
			vel = call("_arrow_fall", p, vel, delta)   # прицельная стрела: дуга (11a_aim.gd)
		var old := pn.global_position
		var pos := old + vel * delta
		pn.global_position = pos
		var c := _cell_of(pos)
		var tl := _tile(c)
		var low := _bottom(c) if tl != ROCK else 0.0
		var dead := float(p["life"]) <= 0.0
		var floor_hit := tl != ROCK and pos.y < low + 0.03
		if floor_hit and fp and String(p.get("elem", "")) == "arrow":
			_stick_arrow(p, Vector3(pos.x, low + 0.05, pos.z), vel)
		# снаряд врага гаснет у самой стены (её кубики выступают в проход) и не проскакивает угол клетки
		if not fp and not floor_hit and (tl == FLOOR or tl == CHASM) and not _shot_free(pos, _shot_margin() * 0.5):
			dead = true
		if _bld_solid(pos):
			dead = true   # кубики строительного жезла — укрытие
		if surface and not dead and old.distance_squared_to(pos) > 0.0:
			# надмир: дома, скалы, деревья — физические; снаряд не пролетает сквозь стену, за которой стоишь
			var rq := PhysicsRayQueryParameters3D.create(old, pos)
			rq.exclude = [player.get_rid()]
			rq.collide_with_areas = false
			rq.collision_mask = SEE_MASK
			var rh := player.get_world_3d().direct_space_state.intersect_ray(rq)
			if not rh.is_empty() and not (rh["collider"] is CharacterBody3D):
				if fp and String(p.get("elem", "")) == "arrow":
					_stick_arrow(p, rh["position"], vel)
				dead = true
		if (tl != FLOOR and tl != CHASM) or floor_hit or pos.y > ceil_h[_idx(clampi(c.x, 0, MAP_W - 1), clampi(c.y, 0, MAP_H - 1))]:
			if tl == ROCK and fp and String(p.get("elem", "")) == "arrow":
				_stick_arrow(p, old, vel)
			if tl == CRACK and fp:
				_break_crack(c)
			if tl == DOOR and fp:
				_hit_door(c, 1)
			if fp and int(p.get("bounce", 0)) > 0 and tl != CRACK and not floor_hit:
				p["bounce"] = int(p["bounce"]) - 1
				var oc := _cell_of(old)
				if _cell_of(Vector3(pos.x, 0, old.z)) != oc and not _walk(_cell_of(Vector3(pos.x, 0, old.z))):
					vel.x = -vel.x
				if _cell_of(Vector3(old.x, 0, pos.z)) != oc and not _walk(_cell_of(Vector3(old.x, 0, pos.z))):
					vel.z = -vel.z
				if pos.y > ceil_h[_idx(clampi(c.x, 0, MAP_W - 1), clampi(c.y, 0, MAP_H - 1))]:
					vel.y = -absf(vel.y)
				p["vel"] = vel
				pn.global_position = old
				continue
			dead = true
		var elem: String = p.get("elem", "")
		if not dead and fp:
			var hits: Array = p["hit"]
			for e: Dictionary in enemies.duplicate():
				var en: Node3D = e["node"]
				if not is_instance_valid(en) or hits.has(en.get_instance_id()):
					continue
				# весь путь за кадр, а не только его конец: быстрая стрела не проскочит насквозь
				var at: Vector3 = call("_touch", old, pos, e, 0.25 * float(p["big"]), 0.12 if p.has("aimed") else 0.5)
				if at != Vector3.INF:
					hits.append(en.get_instance_id())
					if p.has("aimed"):
						call("_arrow_hit", p, e, at, vel)
					else:
						_hit_enemy(e, float(p["dmg"]), vel, 4.0, float(p.get("wstun", 0.0)), "poison" if bool(p.get("wpoison", false)) else elem)
					_proj_effect(p, pos, e)
					if bool(p.get("chain", false)):
						_chain_bolt(e, float(p["dmg"]) * 0.5, 2)
					if int(p.get("wboom", 0)) > 0 and randf() < 1.0 / float(p["wboom"]):
						_blast(pos, float(p["dmg"]) * 0.6, 2.2, Color(1.0, 0.55, 0.15))
					if bool(p.get("ammo", false)) and randf() < 0.4:
						p["ammo"] = false
						_drop_arrows(_ground(en.global_position), 1)
					if int(p.get("pierce", 0)) > 0:
						p["pierce"] = int(p["pierce"]) - 1
					else:
						dead = true
						break
			if not dead:
				for bi in range(barrels.size() - 1, -1, -1):
					if (barrels[bi]["pos"] as Vector3).distance_to(pos) < 0.8:
						_break_barrel(bi)
						dead = true
						break
		elif not dead:
			var pd := player.global_position - pos
			pd.y = 0.0
			if pd.length() < 0.55 and absf(pos.y - player.global_position.y) < 1.0:
				if _parry_shot(p, vel):
					continue
				var hp0 := player_hp
				last_hit_by = String(p.get("src", "снаряд"))
				_hurt_player(float(p["dmg"]), pos - vel.normalized() * 2.0)
				if player_hp < hp0:
					if bool(p.get("poison", false)):
						timed["poison"] = maxf(float(timed.get("poison", 0.0)), 3.0)
					if bool(p.get("burn", false)):
						timed["burn"] = 3.0
					if bool(p.get("slow", false)):
						timed["slowed"] = 2.0
				dead = true
			elif bool(call("_fr_shot", p, pos)):
				dead = true
		if dead:
			if fp and (bool(p.get("bomb", false)) or elem == "fire") and not p.has("boomed"):
				_proj_effect(p, pos, {})
			_burst(pos, p["col"], 4, 2.0)
			pn.queue_free()
			projectiles.erase(p)

func _proj_effect(p: Dictionary, pos: Vector3, e: Dictionary) -> void:
	var elem: String = p.get("elem", "")
	if (elem == "fire" or bool(p.get("bomb", false))) and not p.has("boomed"):
		p["boomed"] = true
		_blast(pos, float(p["dmg"]) * 0.5, 2.2 * float(p["big"]), Color(1.0, 0.55, 0.15))
	if (elem == "bolt" or elem == "storm") and not e.is_empty():
		var en: Node3D = e["node"]
		var skip: Array = [en.get_instance_id()]
		var from := en.global_position
		for k in range(4 if elem == "storm" else 2):
			var nx := _nearest_enemy(from, 6.0, skip)
			if nx.is_empty():
				break
			var nn: Node3D = nx["node"]
			skip.append(nn.get_instance_id())
			for s in range(5):
				_burst(from.lerp(nn.global_position, float(s) / 5.0) + Vector3(0, 0.8, 0), ELEM["bolt"], 1, 0.5)
			_hit_enemy(nx, float(p["dmg"]) * 0.6, nn.global_position - from, 2.0, 0.3, "bolt")
			from = nn.global_position

# ───────────────────────── БОЧКИ И ЛУТ ─────────────────────────

func _break_barrel(i: int) -> void:
	if i < 0 or i >= barrels.size():
		return
	var b: Dictionary = barrels[i]
	var pos: Vector3 = b["pos"]
	var node: Node3D = b["node"]
	barrels.remove_at(i)
	if is_instance_valid(node):
		node.queue_free()
	_burst(pos, Color(0.5, 0.35, 0.2), 14, 4.0)
	_noise_at(pos, 9.0)
	if bool(b["explosive"]):
		_explode(pos, "взрывная бочка")
		return
	var luck := float(S.get("luck", 0.0))
	var roll := randf() - luck
	if roll < 0.5:
		_drop_gold(pos, randi_range(2 + floor_level * 2, 6 + floor_level * 5))
		if luck > 0.0 and randf() < luck * 2.0:
			_drop_gold(pos, randi_range(2, 6))
	elif roll < 0.55:
		_drop_item(pos, _make_arrows(randi_range(3, 8)))
	elif roll < 0.58:
		var r2 := randf()
		if r2 < 0.3:
			_drop_item(pos, _make_bombs(1))
		elif r2 < 0.5:
			_drop_item(pos, _make_rope(1))
		else:
			_drop_item(pos, _make_potion())
	elif roll < 0.63:
		_drop_item(pos, _make_heal())
	elif roll < 0.67 and bool(b["crate"]):
		_drop_item(pos, _make_item(_random_slot()))
	elif roll < 0.675 + luck * 0.1:
		_drop_relic(pos, _roll_relic())
		_say("В бочке что-то блестит!", 2.0)
	elif roll < 0.7:
		# сюрприз: крысы!
		for k in range(2):
			var _se: Dictionary = _spawn_enemy(_scatter(pos), "rat")
			_se["aggro"] = true
		_popup(pos + Vector3(0, 0.8, 0), "крысы!", Color(1.0, 0.5, 0.4))
	elif randf() < 0.3:
		_popup(pos + Vector3(0, 0.6, 0), "пусто", Color(0.7, 0.7, 0.7))

func _drop_gold(pos: Vector3, amount: int) -> void:
	amount = maxi(1, int(round(float(amount) * float(S.get("goldm", 1.0)))))
	var p := _scatter(pos)
	# золото — сцена scenes/entities/gold.tscn
	var root := _inst("res://scenes/entities/gold.tscn")
	root.position = p
	world_root.add_child(root)
	var gs := root.get_node_or_null("Sprite") as Sprite3D
	if gs != null and gs.texture == null:
		gs.texture = _tex("coin")
	var coin: Node3D = gs
	if gs != null and AnimeBuild.on():       # монета моделью: стоит на ребре и крутится (_update_pickups)
		coin = _gold_look()
		coin.position = gs.position
		coin.position.y = GOLD_UP
		coin.rotation.y = randf() * TAU
		root.add_child(coin)
		gs.queue_free()
		root.set_meta("spin", coin)
		var shade := root.get_node_or_null("Shadow") as Sprite3D
		if shade != null:
			shade.pixel_size *= 0.35   # тень по монете, а не по прежней картинке
	pickups.append({"node": root, "kind": "gold", "amount": amount, "t": 0.4, "spr": coin, "sy": coin.position.y if coin else 0.3})

# монета на земле — та же модель, что у иконки
func _gold_look() -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = (AnimeGear._file("coin")["nodes"] as Dictionary).values()[0]
	mi.material_override = AnimeGear.material("coin")
	mi.scale = Vector3.ONE * GOLD_BIG
	mi.visibility_range_end = 70.0
	return mi

func _drop_relic(pos: Vector3, rid: String) -> void:
	if not CFG.relics_enabled:
		_drop_item(pos, _make_item(_random_slot(), 1))   # реликвии выключены — обычный предмет
		return
	var p := _scatter(pos)
	var root := Node3D.new()
	root.position = Vector3(p.x, p.y, p.z)
	world_root.add_child(root)
	var s := _sprite3d(_relic_tex(rid), 0.03, 0.6)
	_item_look(s, _relic_tex(rid), _relic_icon(rid))
	s.shaded = false
	root.add_child(s)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.9, 0.5)
	l.light_energy = 0.8
	l.omni_range = 3.0
	l.position.y = 0.6
	root.add_child(l)
	pickups.append({"node": root, "kind": "relic", "id": rid, "t": 0.8, "spr": s, "sy": 0.6})

func _drop_item(pos: Vector3, it: Dictionary, thrown := false) -> void:
	if it.is_empty():
		return
	var p := _scatter(pos)
	# предмет на полу — сцена scenes/entities/item.tscn (Sprite получает иконку предмета)
	var root := _inst("res://scenes/entities/item.tscn")
	root.position = p
	world_root.add_child(root)
	var col: Color = RARITY_COLORS[int(it.get("rarity", 0))]
	var s := root.get_node("Sprite") as Sprite3D
	_item_look(s, _item_tex(it), _item_icon(it))
	if CFG.world_labels:
		var lab := _label3d(_iname(it), col, 0.85, 24)
		lab.pixel_size = 0.005
		lab.visibility_range_end = 6.0
		root.add_child(lab)
	if int(it.get("rarity", 0)) >= 2 and bool(call("_lt_shine")):
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 0.7
		l.omni_range = 3.0
		l.position.y = 0.4
		root.add_child(l)
	var pk := {"node": root, "kind": "item", "item": it, "t": 2.5 if thrown else 0.6, "thrown": thrown, "spr": s, "sy": s.position.y}
	pickups.append(pk)
	interacts.append({"kind": "item", "pos": Vector3(p.x, p.y + 0.5, p.z), "node": root, "pickup": pk})

func _take_item(pk: Dictionary) -> bool:
	var item: Dictionary = pk["item"]
	if not _add_to_inv(item):
		_say("Инвентарь полон!", 1.5)
		return false
	if String(item.get("slot", "")) == "mat":
		_quest_hud()
	_popup((pk["node"] as Node3D).global_position + Vector3(0, 0.9, 0), "+ " + _iname(item), RARITY_COLORS[int(item.get("rarity", 0))])
	_pick_sound("pickup", player.global_position)
	if CFG.log_pickups:
		_log("Подобрано: " + _iname(item), RARITY_COLORS[int(item.get("rarity", 0))])
	var n: Node3D = pk["node"]
	if is_instance_valid(n):
		n.queue_free()
	pickups.erase(pk)
	for it: Dictionary in interacts:
		if it.has("pickup") and is_same(it["pickup"], pk):
			interacts.erase(it)
			break
	cur_interact = {}
	_recalc()
	return true

# звук подбора: "pickup" или "gold". С нотами — 13g_juicy.gd
func _pick_sound(id: String, at: Vector3) -> void:
	Audio.play(id, at)

func _update_pickups(delta: float) -> void:
	var pp := player.global_position
	for i in range(pickups.size() - 1, -1, -1):
		if i >= pickups.size():   # список мог очиститься посреди цикла (смерть героя, новый этаж)
			continue
		if i >= pickups.size():
			continue
		var pk: Dictionary = pickups[i]
		var n: Node3D = pk["node"]
		if not is_instance_valid(n):
			pickups.remove_at(i)
			continue
		var kind: String = pk["kind"]
		pk["t"] = maxf(0.0, float(pk["t"]) - delta)
		if pk.has("spr"):
			if not pk.has("sway"):   # у каждой вещи своё качание: по номеру в списке оно прыгало, как только рядом что-то подобрали
				pk["sway"] = float(i)
			if kind == "gold" and n.has_meta("spin"):
				(pk["spr"] as Node3D).rotation.y += delta * 2.6
			(pk["spr"] as Node3D).position.y = float(pk.get("sy", 0.6 if kind == "relic" else 0.35)) + sin(_ts * 3.0 + float(pk["sway"])) * 0.06
		var d := pp - n.global_position
		var vdy := absf(d.y - 0.9)
		d.y = 0.0
		if float(pk["t"]) > 0.0 or vdy > 1.7:
			continue
		if kind == "item":
			if CFG.auto_pickup and not bool(pk.get("thrown", false)) and d.length() < 0.9:
				if _add_to_inv_check(pk["item"]):
					_take_item(pk)
				elif not bool(pk.get("full_warned", false)):
					pk["full_warned"] = true
					_say("Инвентарь полон!", 1.5)
			continue
		var mrad := _gold_reach()
		if kind == "gold" and d.length() < mrad and not _pulls_itself():
			n.global_position += d.normalized() * minf(d.length(), (14.0 if mrad > 3.0 else 6.0) * delta)
			n.global_position.y = _fh(_cell_of(n.global_position))
		if kind == "ammo":
			if d.length() < 1.0 and _pick_ammo(pk):
				n.queue_free()
				pickups.remove_at(i)
			continue
		if d.length() < 0.8:
			if kind == "gold":
				var a: int = pk["amount"]
				sv["gold"] = int(sv["gold"]) + a
				run_gold += a
				gold_flash = 0.4
				_pick_sound("gold", n.global_position)
				_popup(n.global_position + Vector3(0, 0.8, 0), "+%d зол." % a, Color(1.0, 0.85, 0.3))
				if CFG.log_pickups:
					_log_sum("gold", a, "Золото: +%d", Color(1.0, 0.85, 0.3))
			elif kind == "relic":
				var rid: String = pk["id"]
				_apply_relic(rid)
				if CFG.log_pickups:
					_log("Реликвия: %s — %s" % [RELICS[rid][0], RELICS[rid][1]], Color(1.0, 0.8, 1.0))
				relic_flash = 0.6
				relic_card = {"id": rid, "t": 2.6}
			n.queue_free()
			pickups.remove_at(i)

func _gold_reach() -> float:
	return 9.0 if bool(S.get("magnet", false)) or _lt_fx("magnet") > 0.0 else 2.5

# вещи притягивает полёт сочной добычи (13g_juicy.gd)
func _pulls_itself() -> bool:
	return false

func _pick_ammo(pk: Dictionary) -> bool:
	if _add_to_inv(_make_arrows(int(pk["amount"]))):
		return true
	return false

func _add_to_inv_check(it: Dictionary) -> bool:
	for x: Dictionary in inv:
		if x.is_empty() or _stackable(x, it):
			return true
	return false

# ───────────────────────── ВЗАИМОДЕЙСТВИЕ ─────────────────────────

# вещей в большом мире тысячи, а нужны те, что рядом: списки обновляются четыре раза в секунду, при телепорте
# и как только вещь появилась или пропала
const GOLD_BIG := 1.1          # во сколько раз монета на земле крупнее настоящей (выходит 13 см)
const GOLD_UP := 0.6           # м: висит над травой, внизу её не найти
const NEAR_IT := 14.0
var _near_it: Array[Dictionary] = []    # до них можно дойти за четверть секунды
var _near_map: Array[Dictionary] = []   # то, что влезает в мини-карту
var _near_beam: Array[Dictionary] = []  # грузы с лучом, где бы ни лежали
var _near_exit: Dictionary = {}         # лестница или выход (для компаса)
var _near_ms := -1000
var _near_n := -1
var _near_last: Dictionary = {}
var _near_at := Vector3.INF

func _near_things() -> void:
	var pp := player.global_position
	var n := interacts.size()
	if n == _near_n and (n == 0 or is_same(interacts[n - 1], _near_last)) and Time.get_ticks_msec() - _near_ms < 250 \
			and pp.distance_squared_to(_near_at) < 16.0:
		return
	_near_n = n
	_near_last = interacts[n - 1] if n > 0 else {}
	_near_ms = Time.get_ticks_msec()
	_near_at = pp
	_near_it.clear()
	_near_map.clear()
	_near_beam.clear()
	_near_exit = {}
	var far := maxf(NEAR_IT, float(CFG.minimap_cells + 2) * CELL + 14.0)
	for it: Dictionary in interacts:
		var k: String = it["kind"]
		if k == "stairs" or k == "exit":
			_near_exit = it
		if it.has("beam"):
			_near_beam.append(it)
		var at: Vector3 = it["pos"]
		var d := maxf(absf(at.x - pp.x), absf(at.z - pp.z))
		if d < far:
			if not it.has("twig"):   # ветки лежат повсюду, на карте от них только рябит
				_near_map.append(it)
			if d < NEAR_IT:
				_near_it.append(it)

# вещь сама прилетит (13g_juicy.gd): «[E] Подобрать» ни к чему
func _comes_itself(_it: Dictionary) -> bool:
	return false

func _find_interact() -> Dictionary:
	if driving:
		return call("_car_prompt")
	_near_things()
	var best: Dictionary = {}
	var bs := -99.0
	var look := _look_flat()
	var pp := player.global_position
	for it: Dictionary in _near_it:
		if absf((it["pos"] as Vector3).x - pp.x) > 8.0:
			continue
		var k: String = it["kind"]
		if (k == "chest" and bool(it["open"])) or (k == "altar" and bool(it["taken"])) or bool(it.get("used", false)):
			continue
		var d: Vector3 = (it["pos"] as Vector3) - pp
		# машина большая и может лежать боком в яме: достаём до борта, а не до середины
		var big := k == "car"
		if absf(d.y + 0.4) > (3.0 if big or k == "crystal" else 1.6):   # кристалл висит высоко: подсказка не пропадает и в прыжке
			continue
		d.y = 0.0
		var dist := maxf(0.0, d.length() - (float(call("_car_reach", it)) if big else 0.0))
		if dist > 2.6 or k == "item" and _comes_itself(it):
			continue
		var dt := look.dot(d.normalized()) if dist > 0.01 else 1.0
		if dt < 0.55 and dist > 1.2 and not big and k != "crystal":   # к машине лицом стоять не нужно, под кристаллом тоже
			continue
		var sc := dt - dist * 0.2
		if k == "npc" and _story_waits(String(it.get("npc", ""))):
			sc += 0.8   # к нему ведёт сюжет: почта или сосед рядом не перехватывают E
		if sc > bs:
			bs = sc
			best = it
	return best if not best.is_empty() and get("rope_on") != true else call("_rope_prompt")

func _interact_text(it: Dictionary) -> String:
	match String(it["kind"]):
		"chest": return "[E] Открыть оружейный сундук" if it.has("weapon") else "[E] Открыть сундук"
		"stairs":
			if not floor_key:
				return "Люк заперт: ключ у хранителя (компас покажет)" if not key_holder.is_empty() and String(key_holder.get("name", "")).begins_with("Хранитель") else "Люк заперт: ключ у стража выхода"
			# этажи считаются внутри пещеры: уровень её врагов здесь ни при чём
			return "[E] Спуститься на этаж %d" % (run_floor + 1) if run_floor < last_floor else "[E] Выйти наверх"
		"merchant":
			if it.has("npc"):
				var mn: Dictionary = call("_npc_by_id", String(it["npc"]))
				if not mn.is_empty():
					return "[E] %s: торговать (золото: %d)" % [_npc_name(mn), int(sv["gold"])]
			return "[E] Торговать (золото: %d)" % int(sv["gold"])
		"npc":
			var nn: Dictionary = call("_npc_by_id", String(it["npc"]))
			if nn.is_empty():
				return ""
			return "[E] Поговорить: %s" % _npc_name(nn)
		"exit": return "[E] Войти в портал: " + ("подняться наверх" if world_on else "вернуться в таверну с победой")
		"altar":
			var rid: String = it["relic"]
			return "[E] Взять реликвию: %s — %s" % [RELICS[rid][0], RELICS[rid][1]]
		"item":
			var item: Dictionary = (it["pickup"] as Dictionary)["item"]
			return "[E] Подобрать: %s" % _iname(item)
		"devil":
			var drid: String = it["relic"]
			return "[E] Отдать 8 HP навсегда за: %s — %s" % [RELICS[drid][0], RELICS[drid][1]]
		"fountain": return "[E] Испить из фонтана"
		"wheel": return "[E] Крутануть колесо фортуны (%d зол.)" % _wheel_cost()
		"shrine": return "[E] Помолиться в святилище"
		"wshrine": return "[E] Помолиться: благословение навсегда"
		"campfire": return _campfire_text()
		"tent": return _tent_text()
		"elder": return "[E] Поговорить со старостой"
		"find": return call("_find_text", it)
		"captured": return call("_cap_text", it)
		"wtower": return "[E] Войти в башню колдуна" + (" (осколков %d из %d)" % [_shards(), _shards_need()] if _shards_need() > 0 else "")
		"door": return "[E] Открыть дверь"
		"tavern":
			var kn: Dictionary = call("_npc_by_id", String(it.get("npc", ""))) if it.has("inn") else call("_npc_of_role", "keeper")
			if not kn.is_empty() and (it.has("inn") or String(kn["at"]) == ""):
				return "[E] Поговорить: %s" % _npc_name(kn)
			return "[E] %s: задания, отдых" % _wdef().inn_name
		"bed": return "[E] Лечь спать (HP и MP полностью, %d зол.)" % _wdef().rest_cost
		"board": return "[E] Посмотреть задания"
		"plant":
			var md: Variant = call("_materials").get(String(it["mat"]))
			return "[E] Собрать: %s" % (md.title if md != null else String(it["mat"]))
		"mount": return "[E] Сесть на птицу"
		"fuel": return String(call("_fuel_text"))
		"car": return String(call("_car_text", it))
		"car_fix": return "[E] Выйти  ·  [F] Поставить на колёса"
		"rope", "rope_hold", "rope_plan": return String(call("_rope_text", it))
		"cave":
			var cl: Dictionary = it["loc"]
			var fl := (cl["levels"] as Array).size() if not (cl["levels"] as Array).is_empty() else int(cl["floors"])
			return "[E] Спуститься: %s (этажей %d)" % [cl["name"], fl]
	return ""

func _interact() -> void:
	var it := cur_interact
	if it.is_empty():
		return
	_story_event(0, String(it["kind"]))
	match String(it["kind"]):
		"plant":
			call("_plant_take", it)
		"rope", "rope_hold", "rope_plan":
			call("_rope_act", it)
		"door":
			_open_door(it["door"], true)
		"chest":
			Audio.play("chest", it["pos"] as Vector3)
			if it.get("mimic") != null:
				var me: Dictionary = it["mimic"]
				it["used"] = true
				_wake(me)
				_hurt_player(float(me["dmg"]) * 1.2, (it["pos"] as Vector3), me)
				return
			it["open"] = true
			if it.has("poi"):
				_poi_opened(String(it["poi"]))
			var cnode: Node3D = it["node"]
			var o_spr := cnode.get_node_or_null("Open") as Sprite3D
			var c_spr := cnode.get_node_or_null("Sprite") as Sprite3D
			if o_spr != null and o_spr.texture != null:
				o_spr.visible = true
				if c_spr != null:
					c_spr.visible = false
			elif c_spr != null:
				c_spr.modulate = Color(0.6, 0.55, 0.5)
			var q: int = it["quality"]
			var pos: Vector3 = it["pos"]
			var toward := player.global_position - pos
			toward.y = 0.0
			var drop_at := pos + toward.normalized() * 0.9
			var luck := float(S.get("luck", 0.0))
			_drop_gold(drop_at, int(randi_range(8, 18) * (1.0 + float(floor_level) * 0.5) * (1.0 + float(q) * 0.6)))
			var listed := bool(call("_lt_chest", it, drop_at, q))   # вещи этих мест: config/loot (12s3_loot.gd)
			if it.has("weapon"):
				# оружейный сундук: на каждом этаже гарантированно другое оружие, чем в руках
				_drop_item(drop_at, _make_weapon_unlike(_weapon(), _roll_rarity(1)))
			elif not listed and (q >= 1 or randf() < 0.55 + luck):
				_drop_item(drop_at, _make_item(_random_slot(), q + 1))
			if not listed and randf() < 0.4 + 0.2 * float(q) + luck:
				_drop_item(drop_at, _make_potion())
			if not listed and randf() < CFG.chest_heal_drop:
				_drop_item(drop_at, _make_heal())
			if randf() < 0.06 + 0.12 * float(q) + luck * 0.5:
				_drop_relic(drop_at, _roll_relic())
			if q >= 2:
				_say("Тайник! Здесь кто-то прятал ценности", 2.5)
			elif randf() < 0.08 and not it.has("weapon"):
				# сундук-мимик
				var _se: Dictionary = _spawn_enemy(_scatter(drop_at), "spider")
				_se["aggro"] = true
				_say("Из сундука выползает паук!", 1.8)
			_burst(pos + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.4), 12, 3.0)
			_noise_at(pos, 6.0)
		"item":
			_take_item(it["pickup"])
		"altar":
			it["taken"] = true
			var rid: String = it["relic"]
			var spr: Node3D = it["spr"]
			if is_instance_valid(spr):
				spr.visible = false
			_apply_relic(rid)
			relic_flash = 1.0
			_burst((it["pos"] as Vector3) + Vector3(0, 1.0, 0), theme["glow"], 20, 4.0)
			if rid != "chaos":
				_say("%s\n%s" % [RELICS[rid][0], RELICS[rid][1]], 3.5)
		"devil":
			it["used"] = true
			var drid: String = it["relic"]
			(it["spr"] as Node3D).visible = false
			S["hp"] = float(S["hp"]) - 8.0
			_apply_relic(drid)
			player_hp = minf(player_hp, max_hp)
			hurt_flash = 0.8
			relic_flash = 0.6
			_burst((it["pos"] as Vector3) + Vector3(0, 1.0, 0), Color(1.0, 0.1, 0.15), 24, 4.0)
			if drid != "chaos":
				_say("Сделка заключена.\n%s — %s" % [RELICS[drid][0], RELICS[drid][1]], 3.5)
			(it["light"] as OmniLight3D).light_energy = 0.3
		"fountain":
			it["used"] = true
			(it["water"] as Node3D).visible = false
			(it["light"] as OmniLight3D).light_energy = 0.2
			if randf() < 0.7:
				player_hp = max_hp
				mana = max_mana
				_say("Прохладная вода. Силы вернулись!", 2.5)
				_burst(player.global_position + _look_flat(), Color(0.4, 0.8, 1.0), 16, 3.0)
			else:
				var ks: Array = POTION_FX.keys()
				var eff: String = ks[randi() % ks.size()]
				_potion_effect(eff)
				_say("Вода странная на вкус...\n%s: %s" % [POTION_FX[eff][0], POTION_FX[eff][1]], 3.5)
		"wheel":
			var cost := _wheel_cost()
			if int(sv["gold"]) < cost:
				_say("Не хватает золота (нужно %d)" % cost, 1.5)
				return
			sv["gold"] = int(sv["gold"]) - cost
			run_gold -= cost
			it["uses"] = int(it["uses"]) + 1
			var wh: Node3D = it["wheel"]
			var tw2 := wh.create_tween()
			tw2.tween_property(wh, "rotation:z", wh.rotation.z + TAU * 3.0 + randf() * TAU, 1.0).set_ease(Tween.EASE_OUT)
			var at: Vector3 = (it["pos"] as Vector3) + (player.global_position - (it["pos"] as Vector3)).normalized() * 0.9
			var r := randf() - float(S.get("luck", 0.0)) * 0.5
			if r < 0.06:
				_drop_relic(at, _roll_relic())
				_say("ДЖЕКПОТ! Реликвия!", 2.5)
			elif r < 0.2:
				_drop_item(at, _make_item(_random_slot(), 2))
				_say("Выигрыш: вещь!", 2.0)
			elif r < 0.4:
				_drop_gold(at, cost * 3)
				_say("Утроил ставку!", 2.0)
			elif r < 0.55:
				_drop_item(at, _make_potion())
				_say("Выигрыш: зелье", 2.0)
			elif r < 0.68:
				_summon((it["pos"] as Vector3), String((biome["mobs"] as Array)[randi() % 4]), 2)
				_say("Колесо разгневалось!", 2.0)
			else:
				_say("Пусто. Ещё разок?", 1.5)
			if int(it["uses"]) >= 4:
				it["used"] = true
				_say("Колесо сломалось.", 2.0)
		"shrine":
			it["used"] = true
			(it["gem"] as Node3D).visible = false
			(it["light"] as OmniLight3D).light_energy = 0.2
			var bl := randi() % 6
			match bl:
				0:
					S["dmg"] = float(S["dmg"]) + 0.1
					_say("Благословение силы: +10% урона", 3.0)
				1:
					S["hp"] = float(S["hp"]) + 8.0
					_recalc()
					player_hp += 8.0
					_say("Благословение жизни: +8 HP", 3.0)
				2:
					S["crit"] = float(S["crit"]) + 0.06
					_say("Благословение удачи: +6% крита", 3.0)
				3:
					S["spd"] = float(S["spd"]) + 0.07
					_say("Благословение ветра: +7% скорости", 3.0)
				4:
					S["armor"] = float(S.get("armor", 0.0)) + 1.5
					_say("Благословение камня: +1.5 брони", 3.0)
				_:
					_drop_relic((it["pos"] as Vector3) + (player.global_position - (it["pos"] as Vector3)).normalized() * 0.9, _roll_relic())
					_say("Святилище одаривает реликвией!", 3.0)
			_recalc()
			relic_flash = 0.5
		"stairs":
			if not floor_key:
				_say("Заперто. Ключ у хранителя где-то в стороне, повыше" if not key_holder.is_empty() and String(key_holder.get("name", "")).begins_with("Хранитель") else "Заперто. Ключ носит страж выхода — он где-то рядом", 2.5)
				return
			if run_floor >= last_floor:
				_end_run(true)
			else:
				_next_floor()
		"merchant":
			_open_inv(true)
		"exit":
			_end_run(true)
		"tavern":
			_open_tavern()
		"board":
			_open_quests(0, true)
		"cave":
			_enter_cave(it)
		"mount":
			_mount_toggle()
		"fuel":
			call("_fuel_can")
		"car":
			call("_car_use", it)
		"car_fix":
			call("_car_toggle")   # за рулём E — всегда выйти, на колёса — F
		"wshrine":
			_world_shrine(it)
		"campfire":
			_campfire_rest()
		"tent":
			_tent_use()
		"elder":
			_talk_elder(it)
		"find":
			call("_find_use", it)
		"captured":
			call("_cap_use", it)
		"npc":
			_talk_npc(it)
		"wtower":
			_wizard_door(it)
		"bed":
			_tavern_rest()

func _wheel_cost() -> int:
	return 10 + floor_level * 4

# ───────────────────────── СТРЕЛЫ И БОМБЫ ─────────────────────────

func _chain_bolt(e: Dictionary, dmg: float, n: int) -> void:
	var en: Node3D = e["node"]
	var skip: Array = [en.get_instance_id()]
	var from := en.global_position
	for k in range(n):
		var nx := _nearest_enemy(from, 6.0, skip)
		if nx.is_empty():
			break
		var nn: Node3D = nx["node"]
		skip.append(nn.get_instance_id())
		for st in range(5):
			_burst(from.lerp(nn.global_position, float(st) / 5.0) + Vector3(0, 0.8, 0), ELEM["bolt"], 1, 0.5)
		nx["hp"] = float(nx["hp"]) - dmg
		_flash_enemy(nx)
		from = nn.global_position

# стрела воткнулась: часто её можно подобрать
func _stick_arrow(p: Dictionary, pos: Vector3, vel: Vector3) -> void:
	if not bool(p.get("ammo", false)) or p.has("stuck"):
		return
	p["stuck"] = true
	if randf() > 0.7:
		return
	var back := pos - vel.normalized() * 0.3
	if not _walk(_cell_of(back)):
		back = pos - vel.normalized() * 0.8
	_drop_arrows(_ground(back), 1)

func _drop_arrows(pos: Vector3, n: int) -> void:
	if not _walk(_cell_of(pos)):
		return
	var root := _inst("res://scenes/entities/item.tscn")
	root.position = pos
	world_root.add_child(root)
	var s := root.get_node("Sprite") as Sprite3D
	s.pixel_size *= 0.8
	_item_look(s, _tex("arrows"), _item_icon({"slot": "ammo", "icon": "arrows"}))
	s.position.y = 0.2
	pickups.append({"node": root, "kind": "ammo", "amount": n, "t": 0.3, "spr": s, "sy": 0.2})

func _throw_bomb() -> void:
	if not _take_one("bomb"):
		_say("Бомб нет", 1.0)
		return
	Audio.play("bomb", player.global_position)
	var b := RigidBody3D.new()
	b.mass = 1.0
	b.collision_layer = 0
	b.collision_mask = 1
	b.continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35
	pm.friction = 0.8
	b.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.16
	cs.shape = sh
	b.add_child(cs)
	var spr := _sprite3d(_tex("bomb"), 0.03, 0.0)
	_item_look(spr, _tex("bomb"), _item_icon({"slot": "bomb", "icon": "bomb"}))
	spr.shaded = false
	b.add_child(spr)
	var dir := _aim_dir()
	b.position = _eye() + dir * 0.6
	world_root.add_child(b)
	b.linear_velocity = dir * 11.0 + Vector3(0, 3.0, 0) + player.velocity * 0.5
	b.angular_velocity = Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
	var tw := b.create_tween()
	tw.tween_property(spr, "modulate", Color(1.6, 0.6, 0.4), 0.2).set_delay(1.0)
	tw.tween_property(spr, "modulate", Color.WHITE, 0.1)
	tw.tween_property(spr, "modulate", Color(1.8, 0.5, 0.3), 0.1)
	tw.tween_property(spr, "modulate", Color.WHITE, 0.1)
	tw.tween_property(spr, "modulate", Color(2.0, 0.4, 0.2), 0.1)
	tw.tween_callback(func() -> void:
		if is_instance_valid(b) and _live():
			_explode(b.global_position, "своя бомба")
			b.queue_free())
