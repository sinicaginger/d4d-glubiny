extends "res://scripts/dungeon/10_enemies.gd"
# ГЛУБИНЫ · подземелье · атака, снаряды, добыча, взаимодействие
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── БОЙ ИГРОКА ─────────────────────────

func _attack() -> void:
	if attack_cd > 0.0 or blocking or guard_break > 0.0:
		return
	var w := _weapon()
	var typ: String = w.get("type", "melee")
	var dmg: float = float(w["dmg"]) + float(level - 1) * 0.5
	var rate: float = maxf(0.3, float(S.get("rate", 1.0)))
	var dir := -cam.global_transform.basis.z
	var from := cam.global_position + dir * 0.6 + Vector3(0, -0.15, 0)
	match typ:
		"magic":
			var mc: float = float(w["mana"]) * (0.6 if bool(S.get("grimoire", false)) else 1.0)
			if mana < mc:
				_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет маны", Color(0.5, 0.7, 1.0))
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
		"bow":
			var sc: float = w["stam"]
			if stamina < sc:
				_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет сил", Color(1.0, 0.9, 0.4))
				attack_cd = 0.3
				return
			if not bool(S.get("quiver", false)):
				stamina -= sc
			attack_cd = float(w["cd"]) / rate
			swing_t = 0.6
			var knives := w.has("fan")
			_fire(from, dir, float(w["speed"]), dmg, Color(0.85, 0.88, 0.95) if knives else Color(0.95, 0.9, 0.7), 0.6, "arrow",
				int(w.get("pierce", 0)) + int(S.get("pierce", 0)), 0.12 if knives else 0.08, int(w.get("fan", 1)) + int(S.get("pel", 0)))
		_:
			var cost: float = w["stam"]
			if stamina < cost * 0.4:
				_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет сил", Color(1.0, 0.9, 0.4))
				attack_cd = 0.4
				return
			stamina = maxf(0.0, stamina - cost)
			attack_cd = float(w["cd"]) / rate
			swing_t = 1.0
			swing_pending = true

func _fire(from: Vector3, dir: Vector3, spd: float, dmg: float, col: Color, size: float, elem: String, pierce: int, spread: float, n: int) -> void:
	for k in range(n):
		var a := (float(k) - float(n - 1) * 0.5) * spread
		var d := dir.rotated(Vector3.UP, a)
		var ex := {"elem": elem, "pierce": pierce, "bounce": int(S.get("bounce", 0)), "homing": float(S.get("homing", 0.0)),
			"bomb": bool(S.get("bomb", false))}
		if elem == "dark":
			ex["homing"] = float(ex["homing"]) + 3.0
		var big := float(S.get("big", 1.0))
		_spawn_proj(from, d, spd, true, dmg * (1.0 if n == 1 else 0.8), col, size * big, ex)

func _do_melee_hit() -> void:
	var w := _weapon()
	if String(w.get("type", "melee")) != "melee" or not w.has("reach"):
		return
	var reach: float = w["reach"]
	var arc: float = w.get("arc", 0.45)
	var dmg: float = float(w["dmg"]) + float(level - 1) * 0.5
	var stun: float = w.get("stun", 0.0)
	dmg *= 1.0 + float(S.get("melee", 0.0))
	var ench: String = w.get("ench", "")
	var look := _look_flat()
	var pp := player.global_position
	var hit_any := false
	for e: Dictionary in enemies.duplicate():
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			continue
		var to_e := en.global_position - pp
		to_e.y = 0.0
		if to_e.length() <= reach + float(e["rad"]) and look.dot(to_e.normalized()) >= arc and _los(pp, en.global_position):
			_hit_enemy(e, dmg, look, 6.0, stun, ench)
			if randf() < float(S.get("double", 0.0)):
				_hit_enemy(e, dmg * 0.7, look, 2.0, 0.0, ench)
			hit_any = true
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
			var cf := -cam.global_transform.basis.z
			var hp3 := _ray_solid(cam.global_position, cf, reach + 0.8)
			var dr := CFG.melee_dig_radius * clampf(dmg / 8.0, 0.7, 1.8)
			if hp3 != Vector3.INF and _dig(hp3 + cf * 0.15, dr):
				hit_any = true
			elif dist < 1.4:
				_burst(pp + look * (dist - 0.2) + Vector3(0, 0.6, 0), Color(0.7, 0.7, 0.7), 3, 2.0)
			break
		dist += 0.3
	if hit_any:
		shake = maxf(shake, 0.08)
	_noise_at(pp, 5.0)

func _blast(pos: Vector3, dmg: float, rad: float, col: Color) -> void:
	# взрыв игрока: ранит только врагов
	_burst(pos, col, 18, 6.0)
	shake = maxf(shake, 0.15)
	for e: Dictionary in enemies.duplicate():
		var en: Node3D = e["node"]
		if is_instance_valid(en) and en.global_position.distance_to(pos) < rad:
			_hit_enemy(e, dmg, en.global_position - pos, 6.0)
	for i in range(barrels.size() - 1, -1, -1):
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
		var old := pn.global_position
		var pos := old + vel * delta
		pn.global_position = pos
		var c := _cell_of(pos)
		var dead := float(p["life"]) <= 0.0 or pos.y < 0.05
		var tl := _tile(c)
		if (tl != FLOOR and tl != CHASM) or pos.y > ceil_h[_idx(clampi(c.x, 0, MAP_W - 1), clampi(c.y, 0, MAP_H - 1))]:
			if tl == CRACK and fp:
				_break_crack(c)
			if tl == DOOR and fp:
				_hit_door(c, 1)
			if fp and int(p.get("bounce", 0)) > 0 and tl != CRACK and pos.y > 0.05:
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
				var d := en.global_position - pos
				var cy := en.global_position.y + float(e["h"]) * 0.5
				if Vector2(d.x, d.z).length() < float(e["rad"]) + 0.25 * float(p["big"]) and absf(cy - pos.y) < float(e["h"]) * 0.5 + 0.5:
					hits.append(en.get_instance_id())
					_hit_enemy(e, float(p["dmg"]), vel, 4.0, 0.0, elem)
					_proj_effect(p, pos, e)
					if int(p.get("pierce", 0)) > 0:
						p["pierce"] = int(p["pierce"]) - 1
					else:
						dead = true
						break
			if not dead:
				for bi in range(barrels.size() - 1, -1, -1):
					if (barrels[bi]["pos"] as Vector3).distance_to(Vector3(pos.x, 0.5, pos.z)) < 0.7:
						_break_barrel(bi)
						dead = true
						break
		elif not dead:
			var pd := player.global_position - pos
			pd.y = 0.0
			if pd.length() < 0.55 and absf(pos.y - 1.0) < 1.2:
				var hp0 := player_hp
				_hurt_player(float(p["dmg"]), pos - vel.normalized() * 2.0)
				if player_hp < hp0:
					if bool(p.get("poison", false)):
						timed["poison"] = maxf(float(timed.get("poison", 0.0)), 3.0)
					if bool(p.get("burn", false)):
						timed["burn"] = 3.0
					if bool(p.get("slow", false)):
						timed["slowed"] = 2.0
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
		_explode(pos)
		return
	var luck := float(S.get("luck", 0.0))
	var roll := randf() - luck
	if roll < 0.5:
		_drop_gold(pos, randi_range(2 + floor_level * 2, 6 + floor_level * 5))
		if luck > 0.0 and randf() < luck * 2.0:
			_drop_gold(pos, randi_range(2, 6))
	elif roll < 0.58:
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
			_spawn_enemy(_scatter(pos), "rat")
			enemies[enemies.size() - 1]["aggro"] = true
		_popup(pos + Vector3(0, 0.8, 0), "крысы!", Color(1.0, 0.5, 0.4))
	elif randf() < 0.3:
		_popup(pos + Vector3(0, 0.6, 0), "пусто", Color(0.7, 0.7, 0.7))

func _drop_gold(pos: Vector3, amount: int) -> void:
	amount = maxi(1, int(round(float(amount) * float(S.get("goldm", 1.0)))))
	var p := _scatter(pos)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.0, p.z)
	world_root.add_child(root)
	var n := clampi(amount / 6 + 1, 1, 4)
	for k in range(n):
		var s := _sprite3d(_tex("coin"), 0.022, 0.2 + float(k) * 0.06)
		s.shaded = false
		s.position.x = randf_range(-0.15, 0.15)
		s.position.z = randf_range(-0.15, 0.15)
		root.add_child(s)
	pickups.append({"node": root, "kind": "gold", "amount": amount, "t": 0.4})

func _drop_relic(pos: Vector3, rid: String) -> void:
	var p := _scatter(pos)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.0, p.z)
	world_root.add_child(root)
	var s := _sprite3d(_relic_tex(rid), 0.03, 0.6)
	s.shaded = false
	root.add_child(s)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.9, 0.5)
	l.light_energy = 0.8
	l.omni_range = 3.0
	l.position.y = 0.6
	root.add_child(l)
	pickups.append({"node": root, "kind": "relic", "id": rid, "t": 0.8, "spr": s})

func _drop_item(pos: Vector3, it: Dictionary, thrown := false) -> void:
	if it.is_empty():
		return
	var p := _scatter(pos)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.0, p.z)
	world_root.add_child(root)
	var col: Color = RARITY_COLORS[int(it.get("rarity", 0))]
	var s := _sprite3d(_item_tex(it), 0.028, 0.35)
	s.shaded = false
	root.add_child(s)
	var lab := _label3d(_iname(it), col, 0.85, 30)
	lab.pixel_size = 0.006
	lab.visibility_range_end = 6.0
	root.add_child(lab)
	if int(it.get("rarity", 0)) >= 2:
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 0.7
		l.omni_range = 3.0
		l.position.y = 0.4
		root.add_child(l)
	var pk := {"node": root, "kind": "item", "item": it, "t": 2.5 if thrown else 0.6, "thrown": thrown, "spr": s}
	pickups.append(pk)
	interacts.append({"kind": "item", "pos": Vector3(p.x, 0.5, p.z), "node": root, "pickup": pk})

func _take_item(pk: Dictionary) -> bool:
	var item: Dictionary = pk["item"]
	if not _add_to_inv(item):
		_say("Инвентарь полон!", 1.5)
		return false
	_popup((pk["node"] as Node3D).global_position + Vector3(0, 0.9, 0), "+ " + _iname(item), RARITY_COLORS[int(item.get("rarity", 0))])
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

func _update_pickups(delta: float) -> void:
	var pp := player.global_position
	for i in range(pickups.size() - 1, -1, -1):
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
			(pk["spr"] as Node3D).position.y = (0.6 if kind == "relic" else 0.35) + sin(_t * 3.0 + float(i)) * 0.06
		var d := pp - n.global_position
		d.y = 0.0
		if float(pk["t"]) > 0.0:
			continue
		if kind == "item":
			if not bool(pk.get("thrown", false)) and d.length() < 0.9:
				if _add_to_inv_check(pk["item"]):
					_take_item(pk)
				elif not bool(pk.get("full_warned", false)):
					pk["full_warned"] = true
					_say("Инвентарь полон!", 1.5)
			continue
		var mrad := 9.0 if bool(S.get("magnet", false)) else 2.5
		if kind == "gold" and d.length() < mrad:
			n.global_position += d.normalized() * minf(d.length(), (14.0 if mrad > 3.0 else 6.0) * delta)
		if d.length() < 0.8:
			if kind == "gold":
				var a: int = pk["amount"]
				sv["gold"] = int(sv["gold"]) + a
				run_gold += a
				gold_flash = 0.4
				_popup(n.global_position + Vector3(0, 0.8, 0), "+%d зол." % a, Color(1.0, 0.85, 0.3))
			elif kind == "relic":
				var rid: String = pk["id"]
				_apply_relic(rid)
				relic_flash = 1.0
				if rid != "chaos":
					_say("%s\n%s" % [RELICS[rid][0], RELICS[rid][1]], 3.5)
			n.queue_free()
			pickups.remove_at(i)

func _add_to_inv_check(it: Dictionary) -> bool:
	for x: Dictionary in inv:
		if x.is_empty() or _stackable(x, it):
			return true
	return false

# ───────────────────────── ВЗАИМОДЕЙСТВИЕ ─────────────────────────

func _find_interact() -> Dictionary:
	var best: Dictionary = {}
	var bs := -99.0
	var look := _look_flat()
	var pp := player.global_position
	for it: Dictionary in interacts:
		var k: String = it["kind"]
		if (k == "chest" and bool(it["open"])) or (k == "altar" and bool(it["taken"])) or bool(it.get("used", false)):
			continue
		var d: Vector3 = (it["pos"] as Vector3) - pp
		d.y = 0.0
		var dist := d.length()
		if dist > 2.6:
			continue
		var dt := look.dot(d.normalized()) if dist > 0.01 else 1.0
		if dt < 0.55 and dist > 1.2:
			continue
		var sc := dt - dist * 0.2
		if sc > bs:
			bs = sc
			best = it
	return best

func _interact_text(it: Dictionary) -> String:
	match String(it["kind"]):
		"chest": return "[E] Открыть сундук"
		"stairs": return "[E] Спуститься на этаж %d" % (floor_level + 1)
		"merchant": return "[E] Торговать (золото: %d)" % int(sv["gold"])
		"exit": return "[E] Войти в портал: вернуться в таверну с победой"
		"altar":
			var rid: String = it["relic"]
			return "[E] Взять реликвию: %s — %s" % [RELICS[rid][0], RELICS[rid][1]]
		"item":
			var item: Dictionary = (it["pickup"] as Dictionary)["item"]
			return "[E] Подобрать: %s" % _iname(item)
		"devil":
			var drid: String = it["relic"]
			return "[E] Отдать 8 здоровья навсегда за: %s — %s" % [RELICS[drid][0], RELICS[drid][1]]
		"fountain": return "[E] Испить из фонтана"
		"wheel": return "[E] Крутануть колесо фортуны (%d зол.)" % _wheel_cost()
		"shrine": return "[E] Помолиться в святилище"
		"door": return "[E] Открыть дверь  ·  [V] выбить пинком"
	return ""

func _interact() -> void:
	var it := cur_interact
	if it.is_empty():
		return
	match String(it["kind"]):
		"door":
			_open_door(it["door"], true)
		"chest":
			it["open"] = true
			var lid: Node3D = it["lid"]
			var tw := lid.create_tween()
			tw.tween_property(lid, "rotation:x", -1.9, 0.35).set_trans(Tween.TRANS_BACK)
			var q: int = it["quality"]
			var pos: Vector3 = it["pos"]
			var toward := player.global_position - pos
			toward.y = 0.0
			var drop_at := pos + toward.normalized() * 0.9
			var luck := float(S.get("luck", 0.0))
			_drop_gold(drop_at, int(randi_range(8, 18) * (1.0 + float(floor_level) * 0.5) * (1.0 + float(q) * 0.6)))
			if q >= 1 or randf() < 0.55 + luck:
				_drop_item(drop_at, _make_item(_random_slot(), q + 1))
			if randf() < 0.4 + 0.2 * float(q) + luck:
				_drop_item(drop_at, _make_potion())
			if randf() < 0.25:
				_drop_item(drop_at, _make_heal())
			if randf() < 0.06 + 0.12 * float(q) + luck * 0.5:
				_drop_relic(drop_at, _roll_relic())
			if q >= 2:
				_say("Тайник! Здесь кто-то прятал ценности", 2.5)
			elif randf() < 0.08:
				# сундук-мимик
				_spawn_enemy(_scatter(drop_at), "spider")
				enemies[enemies.size() - 1]["aggro"] = true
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
					_say("Благословение жизни: +8 к здоровью", 3.0)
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
			if run_floor >= last_floor:
				_end_run(true)
			else:
				_next_floor()
		"merchant":
			_open_inv(true)
		"exit":
			_end_run(true)

func _wheel_cost() -> int:
	return 10 + floor_level * 4
