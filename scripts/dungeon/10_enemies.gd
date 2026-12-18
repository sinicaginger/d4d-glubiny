extends "res://scripts/dungeon/09_custom_level.gd"
# ГЛУБИНЫ · подземелье · враги, боссы, ИИ
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── ВРАГИ ─────────────────────────

func _boss_name(bk: String) -> String:
	return {"skelking": "Костяной король", "sporemother": "Матка-грибница", "sorrow": "Тоска Глубины",
		"forgelord": "Владыка кузни", "abyss": "Владыка Бездны", "thornking": "Терновый король"}.get(bk, "Страж")

func _populate(far_f: Dictionary) -> void:
	var fl := floor_level
	var mobs: Array = biome["mobs"]
	for f: Dictionary in feats:
		if f == feats[0] or f.get("merchant", false):
			continue
		var n := clampi(int(f["cells"]) / 16, 2, 5) + fl / 4
		if f == far_f and _is_boss_floor():
			_spawn_enemy(_cc(f["center"]), "boss")
			boss_alive = true
			continue
		if f == far_f and randf() < 0.6:
			var oc := _rand_cell_in(f)
			if oc.x >= 0:
				_spawn_enemy(_cc(oc), "ogre" if fl < 5 else "golem")
				enemies[enemies.size() - 1]["elite"] = true
		for i in range(n):
			var c := _rand_cell_in(f)
			if c.x < 0 or c.distance_to(start_cell) < 7.0:
				continue
			var k2: String = mobs[randi() % mobs.size()]
			# стаи мелочи: 3–5 особей
			if (k2 == "rat" or k2 == "spider" or k2 == "imp" or k2 == "bat") and randf() < 0.7:
				for pk2 in range(randi_range(2, 4)):
					var pc2 := c + Vector2i(randi_range(-1, 1), randi_range(-1, 1))
					if _walk(pc2):
						_spawn_enemy(_cc(pc2) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), k2)
			_spawn_enemy(_cc(c), k2)
			# редкий элитный враг: крупнее, сильнее, богаче
			if randf() < 0.06 + 0.015 * float(fl):
				var el: Dictionary = enemies[enemies.size() - 1]
				el["elite"] = true
				el["hp"] = float(el["hp"]) * 2.2
				el["max_hp"] = el["hp"]
				el["dmg"] = float(el["dmg"]) * 1.4
				el["gold"] = int(el["gold"]) * 3
				el["xp"] = int(el["xp"]) * 2
				el["name"] = "Элитный: " + String(el["name"])
				(el["node"] as Node3D).scale = Vector3.ONE * 1.3
				(el["spr"] as Sprite3D).modulate = Color(1.0, 0.85, 0.5, (el["base_mod"] as Color).a)
				el["base_mod"] = (el["spr"] as Sprite3D).modulate
	for t in range(8 + fl / 2):
		var c2 := Vector2i(randi_range(1, MAP_W - 2), randi_range(1, MAP_H - 2))
		if _walk(c2) and c2.distance_to(start_cell) > 9.0 and _is_cave(c2.x, c2.y):
			_spawn_enemy(_cc(c2), mobs[randi() % 4])

func _spawn_enemy(pos: Vector3, kind: String) -> void:
	var mult := (1.0 + 0.22 * float(floor_level - 1)) * (1.0 + float(S.get("ehp", 0.0)))
	var e: Dictionary = {"kind": kind, "state": "idle", "aggro": false, "cd": randf_range(0.5, 1.5), "tt": 0.0,
		"vel": Vector3.ZERO, "home": pos, "wander": pos, "wander_t": randf() * 3.0, "ph": randf() * 6.0,
		"stun": 0.0, "think": randf() * 0.4, "y": 0.0, "rad": 0.4, "burn_t": 0.0, "burn_tick": 0.0, "slow_t": 0.0,
		"poison_t": 0.0, "face": Vector3.FORWARD, "orb_cd": 0.0, "skill_cd": randf_range(2.0, 4.0), "arm": 0.0}
	var st := {}
	match kind:
		"rat": st = {"hp": 6.0, "dmg": 3.0, "speed": 3.4, "reach": 1.3, "windup": 0.4, "xp": 3, "gold": 1, "name": "Пещерная крыса"}
		"spider": st = {"hp": 7.0, "dmg": 4.0, "speed": 3.9, "reach": 1.4, "windup": 0.35, "xp": 4, "gold": 1, "name": "Паук"}
		"bat": st = {"hp": 5.0, "dmg": 3.0, "speed": 3.6, "reach": 1.4, "windup": 0.3, "xp": 4, "gold": 1, "name": "Нетопырь"}
		"slime": st = {"hp": 18.0, "dmg": 5.0, "speed": 1.5, "reach": 1.5, "windup": 0.7, "xp": 8, "gold": 4, "name": "Слизень"}
		"ghost": st = {"hp": 12.0, "dmg": 5.0, "speed": 2.0, "reach": 9.0, "windup": 0.9, "xp": 9, "gold": 5, "name": "Призрак"}
		"skeleton": st = {"hp": 16.0, "dmg": 6.0, "speed": 2.3, "reach": 1.9, "windup": 0.6, "xp": 10, "gold": 6, "name": "Скелет"}
		"archer": st = {"hp": 11.0, "dmg": 5.0, "speed": 2.2, "reach": 12.0, "windup": 0.8, "xp": 10, "gold": 8, "name": "Гоблин-лучник"}
		"ogre": st = {"hp": 75.0, "dmg": 12.0, "speed": 1.9, "reach": 2.6, "windup": 0.95, "xp": 50, "gold": 50, "name": "Огр"}
		"shroom": st = {"hp": 9.0, "dmg": 9.0, "speed": 2.6, "reach": 1.6, "windup": 0.8, "xp": 6, "gold": 2, "name": "Гриб-пыхтун"}
		"beetle": st = {"hp": 22.0, "dmg": 6.0, "speed": 2.0, "reach": 1.6, "windup": 0.7, "xp": 12, "gold": 5, "name": "Панцирный жук", "arm": 0.5}
		"drowned": st = {"hp": 26.0, "dmg": 7.0, "speed": 1.8, "reach": 1.9, "windup": 0.75, "xp": 12, "gold": 7, "name": "Утопленник"}
		"imp": st = {"hp": 10.0, "dmg": 5.0, "speed": 3.8, "reach": 1.5, "windup": 0.35, "xp": 9, "gold": 4, "name": "Бес"}
		"fire_el": st = {"hp": 16.0, "dmg": 7.0, "speed": 1.8, "reach": 10.0, "windup": 0.8, "xp": 12, "gold": 6, "name": "Огненный дух"}
		"golem": st = {"hp": 90.0, "dmg": 14.0, "speed": 1.5, "reach": 2.6, "windup": 1.0, "xp": 45, "gold": 30, "name": "Каменный голем", "arm": 0.3}
		"cultist": st = {"hp": 15.0, "dmg": 6.0, "speed": 2.1, "reach": 11.0, "windup": 0.9, "xp": 14, "gold": 10, "name": "Культист"}
		"necro": st = {"hp": 20.0, "dmg": 5.0, "speed": 2.0, "reach": 10.0, "windup": 1.0, "xp": 20, "gold": 14, "name": "Некромант"}
		"wraith": st = {"hp": 18.0, "dmg": 8.0, "speed": 3.4, "reach": 1.8, "windup": 0.45, "xp": 16, "gold": 8, "name": "Призрачный жнец"}
		"boss":
			var bk: String = biome["boss"]
			e["bk"] = bk
			var bhp := {"skelking": 220.0, "sporemother": 260.0, "sorrow": 240.0, "forgelord": 320.0, "abyss": 420.0}
			st = {"hp": float(bhp.get(bk, 250.0)), "dmg": 12.0, "speed": 2.1, "reach": 2.8, "windup": 0.85, "xp": 150, "gold": 120, "name": _boss_name(bk)}
	st["hp"] = float(st["hp"]) * mult
	st["dmg"] = float(st["dmg"]) * (1.0 + 0.15 * float(floor_level - 1)) * 1.25
	st["speed"] = float(st["speed"]) * 1.1
	e.merge(st, true)
	e["max_hp"] = e["hp"]
	var root := Node3D.new()
	var tex: Texture2D
	var px := 0.07
	var hpx := 16.0
	var by := 0.0
	var gc: Color = biome.get("glow", Color.WHITE)
	match kind:
		"bat":
			tex = tex_bat if tex_bat != null else _tex("ghost", {"W": Color(0.4, 0.35, 0.5)})
			px = 0.035 if tex_bat != null else 0.06
			hpx = 32.0 if tex_bat != null else 16.0
			by = 1.3
		"slime":
			tex = tex_slime if tex_slime != null else _tex("ghost", {"W": Color(0.3, 0.9, 0.4)})
			px = 0.045 if tex_slime != null else 0.07
			hpx = 32.0 if tex_slime != null else 16.0
		"rat":
			tex = _tex("rat")
			px = 0.06
		"spider":
			tex = _tex("spider")
			px = 0.065
		"ghost":
			tex = _tex("ghost")
			px = 0.075
			by = 0.5
		"skeleton":
			tex = _tex("skeleton")
			px = 0.075
			hpx = 24.0
		"archer":
			tex = _tex("goblin")
			px = 0.065
			hpx = 24.0
		"ogre":
			tex = _tex("ogre")
			px = 0.11
			hpx = 24.0
			e["rad"] = 0.7
		"shroom":
			tex = _tex("mushroom", {"R": Color(0.75, 0.3, 0.9), "W": Color(0.95, 0.9, 0.7)})
			px = 0.07
		"beetle":
			tex = _tex("spider", {"B": Color(0.25, 0.4, 0.3), "e": Color(1.0, 0.85, 0.2)})
			px = 0.08
			e["rad"] = 0.5
		"drowned":
			tex = _tex("skeleton", {"W": Color(0.45, 0.7, 0.65), "e": Color(0.6, 1.0, 1.0)})
			px = 0.078
			hpx = 24.0
		"imp":
			tex = _tex("demon", {"S": Color(0.85, 0.25, 0.15), "C": Color(0.3, 0.08, 0.05), "e": Color(1, 0.9, 0.3)})
			px = 0.05
			hpx = 24.0
		"fire_el":
			tex = _tex("orb", {"O": Color(1.0, 0.45, 0.1), "L": Color(1.0, 0.9, 0.4), "D": Color(0.6, 0.15, 0.05)})
			px = 0.07
			by = 0.6
		"golem":
			tex = _tex("ogre", {"O": Color(0.5, 0.5, 0.52), "L": Color(0.65, 0.65, 0.68), "B": Color(0.3, 0.3, 0.32), "e": Color(1.0, 0.5, 0.1)})
			px = 0.12
			hpx = 24.0
			e["rad"] = 0.75
		"cultist":
			tex = _tex("goblin", {"G": Color(0.45, 0.25, 0.6), "L": Color(0.6, 0.4, 0.75), "B": Color(0.2, 0.1, 0.25), "e": Color(1.0, 0.3, 0.3)})
			px = 0.068
			hpx = 24.0
		"necro":
			tex = _tex("skeleton", {"W": Color(0.7, 0.55, 0.85), "e": Color(0.4, 1.0, 0.5)})
			px = 0.08
			hpx = 24.0
		"wraith":
			tex = _tex("ghost", {"W": Color(0.35, 0.3, 0.45)})
			px = 0.085
			by = 0.3
		"boss":
			hpx = 24.0
			e["rad"] = 0.85
			match String(e["bk"]):
				"skelking":
					tex = _tex("skeleton", {"W": Color(0.95, 0.88, 0.6), "e": Color(1.0, 0.3, 0.2)})
					px = 0.15
				"sporemother":
					tex = _tex("ogre", {"O": Color(0.4, 0.65, 0.35), "L": Color(0.6, 0.85, 0.5), "B": Color(0.25, 0.4, 0.2), "e": Color(1, 0.9, 0.3)})
					px = 0.15
				"sorrow":
					tex = _tex("ghost", {"W": Color(0.5, 0.75, 1.0)})
					px = 0.2
					hpx = 16.0
					by = 0.4
				"thornking":
					tex = _tex("ogre", {"O": Color(0.35, 0.28, 0.16), "L": Color(0.45, 0.6, 0.25), "B": Color(0.2, 0.14, 0.08), "e": Color(1.0, 0.85, 0.2)})
					px = 0.16
				"forgelord":
					tex = _tex("ogre", {"O": Color(0.55, 0.25, 0.15), "L": Color(0.9, 0.45, 0.2), "B": Color(0.3, 0.1, 0.05), "e": Color(1, 0.9, 0.3)})
					px = 0.16
				_:
					tex = _tex("demon", {"S": gc.darkened(0.15), "C": gc.darkened(0.6), "e": Color(1, 1, 0.6)})
					px = 0.16
	var spr := _sprite3d(tex, px, hpx * px * 0.5)
	if kind == "ghost" or kind == "wraith" or (kind == "boss" and String(e["bk"]) == "sorrow"):
		spr.modulate = Color(1, 1, 1, 0.75)
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		spr.shaded = false
	if kind == "fire_el":
		spr.shaded = false
		var fl2 := OmniLight3D.new()
		fl2.light_color = Color(1.0, 0.5, 0.2)
		fl2.light_energy = 0.8
		fl2.omni_range = 4.0
		fl2.position.y = 0.6
		root.add_child(fl2)
	root.add_child(spr)
	e["spr"] = spr
	e["base_mod"] = spr.modulate
	e["h"] = hpx * px
	e["y"] = by
	root.position = Vector3(pos.x, by, pos.z)
	world_root.add_child(root)
	e["node"] = root
	var bc := Color(0.7, 0.15, 0.15)
	match kind:
		"skeleton", "ghost", "wraith", "necro", "drowned", "golem": bc = Color(0.85, 0.85, 0.8)
		"slime", "shroom", "beetle": bc = Color(0.4, 0.8, 0.3)
		"fire_el", "imp": bc = Color(1.0, 0.5, 0.15)
	e["base_color"] = bc
	enemies.append(e)

func _flash_enemy(e: Dictionary) -> void:
	var spr: Sprite3D = e["spr"]
	spr.modulate = Color(1, 0.3, 0.3, (e["base_mod"] as Color).a)
	var tw := spr.create_tween()
	tw.tween_property(spr, "modulate", e["base_mod"], 0.15)

func _alert(e: Dictionary) -> void:
	if bool(e["aggro"]) or timed.has("invis"):
		return
	e["aggro"] = true
	var en: Node3D = e["node"]
	_popup(en.global_position + Vector3(0, float(e["h"]) + 0.3, 0), "!", Color(1.0, 0.4, 0.2))
	for o: Dictionary in enemies:
		if not bool(o["aggro"]):
			var on: Node3D = o["node"]
			if on.global_position.distance_to(en.global_position) < 7.0:
				o["aggro"] = true

func _noise_at(p: Vector3, radius: float) -> void:
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if not bool(e["aggro"]) and en.global_position.distance_to(p) < radius and _los(en.global_position, p):
			_alert(e)

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0, elem := "") -> void:
	var dmg := base * (1.0 + dmg_bonus)
	if bool(S.get("rage", false)):
		dmg *= 1.0 + (1.0 - player_hp / max_hp) * 0.8
	var is_crit := randf() < crit
	if is_crit:
		dmg *= 2.0
	if not bool(e["aggro"]):
		dmg *= 1.5
		_alert(e)
	if String(e["kind"]) == "boss" and not focus_enemy.is_empty() and not is_same(focus_enemy, e):
		pass
	dmg *= 1.0 - float(e.get("arm", 0.0))
	e["hp"] = float(e["hp"]) - dmg
	var heavy := String(e["kind"]) == "ogre" or String(e["kind"]) == "boss"
	e["vel"] = Vector3(dir.x, 0, dir.z).normalized() * push * (0.2 if heavy else 1.0)
	if stun > 0.0 and not heavy:
		e["stun"] = maxf(float(e["stun"]), stun)
		e["state"] = "chase"
	if bool(S.get("burn", false)) or elem == "fire":
		e["burn_t"] = 3.0
	if bool(S.get("chill", false)) or elem == "ice":
		e["slow_t"] = 2.5
	if bool(S.get("venom", false)) or elem == "poison":
		e["poison_t"] = 4.0
	if elem == "blood":
		player_hp = minf(max_hp, player_hp + dmg * 0.2)
	if float(S.get("crystal", 0.0)) > 0.0:
		mana = minf(max_mana, mana + float(S["crystal"]))
	if lifesteal > 0.0:
		player_hp = minf(max_hp, player_hp + dmg * lifesteal)
	_flash_enemy(e)
	var en: Node3D = e["node"]
	var top := float(e["h"]) + float(e["y"])
	_popup(en.global_position + Vector3(0, top - float(e["y"]), 0), str(int(round(dmg))) + ("!" if is_crit else ""),
		Color(1.0, 0.8, 0.2) if is_crit else Color.WHITE)
	_burst(en.global_position + Vector3(0, float(e["h"]) * 0.5, 0), e["base_color"], 5)
	focus_enemy = e
	focus_t = 4.0

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	var en: Node3D = e["node"]
	var pos := en.global_position
	pos.y = 0.0
	kills += 1
	var fell := bool(e.get("fell", false))
	_burst(pos + Vector3(0, 0.6, 0), e["base_color"], 16, 5.0)
	var g: int = int(e["gold"])
	if g > 0 and randf() < 0.75 and not fell:
		_drop_gold(pos, randi_range(g, g * 2 + floor_level))
	var roll := randf()
	if roll < 0.05 + float(S.get("luck", 0.0)) * 0.3:
		_drop_item(pos, _make_heal())
	elif roll < 0.09 + float(S.get("luck", 0.0)) * 0.3:
		_drop_item(pos, _make_potion())
	if bool(S.get("whisper", false)):
		mana = minf(max_mana, mana + 6.0)
	var kind: String = e["kind"]
	if bool(e.get("elite", false)):
		_drop_item(pos + Vector3(0.6, 0, 0), _make_item(_random_slot(), 2))
		if randf() < 0.25:
			_drop_relic(pos + Vector3(-0.6, 0, 0), _roll_relic())
	if bool(S.get("bloodbath", false)):
		player_hp = minf(max_hp, player_hp + 2.0)
	if bool(S.get("trophy_on", false)) and int(S.get("trophy", 0)) < 40:
		S["trophy"] = int(S.get("trophy", 0)) + 1
		_recalc()
	if bool(S.get("storm", false)):
		var nx := _nearest_enemy(pos, 7.0, [en.get_instance_id()])
		if not nx.is_empty():
			var nn: Node3D = nx["node"]
			for s in range(5):
				_burst(pos.lerp(nn.global_position, float(s) / 5.0) + Vector3(0, 0.8, 0), ELEM["bolt"], 1, 0.5)
			nx["hp"] = float(nx["hp"]) - 8.0 * _power()
			_flash_enemy(nx)
	if kind == "shroom":
		_spore_cloud(pos, 2.2, false)
	if kind == "slime" and not e.has("small"):
		for s in [-0.5, 0.5]:
			_spawn_enemy(pos + Vector3(s, 0, 0), "slime")
			var ne: Dictionary = enemies[enemies.size() - 1]
			ne["small"] = true
			ne["hp"] = float(ne["hp"]) * 0.35
			ne["aggro"] = true
			(ne["node"] as Node3D).scale = Vector3.ONE * 0.6
	_gain_xp(int(e["xp"]))
	if is_same(focus_enemy, e):
		focus_enemy = {}
	enemies.remove_at(i)
	# тело отлетает по инерции удара и тает (или падает в пропасть)
	var spr: Sprite3D = e["spr"]
	var vel: Vector3 = e["vel"]
	var tw := en.create_tween()
	tw.set_parallel(true)
	if fell:
		tw.tween_property(en, "position:y", en.position.y - 9.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(spr, "rotation:z", 4.0, 0.9)
	else:
		var fling := Vector3(vel.x, 0, vel.z) * 0.12
		var dst := en.position + fling
		if not _walk(_cell_of(dst)):
			dst = en.position
		tw.tween_property(en, "position:x", dst.x, 0.35).set_ease(Tween.EASE_OUT)
		tw.tween_property(en, "position:z", dst.z, 0.35).set_ease(Tween.EASE_OUT)
		tw.tween_property(spr, "rotation:z", (1.4 if randf() < 0.5 else -1.4), 0.3)
		tw.tween_property(spr, "position:y", float(e["h"]) * 0.2, 0.3)
		tw.tween_property(spr, "modulate:a", 0.0, 0.6).set_delay(0.3)
	tw.chain().tween_callback(en.queue_free)
	if kind != "rat" and kind != "bat" and kind != "spider":
		_hitstop(0.035)
	if kind == "boss":
		_on_boss_dead(pos)

func _on_boss_dead(pos: Vector3) -> void:
	boss_alive = false
	shake = 0.8
	relic_flash = 1.0
	_drop_item(pos + Vector3(1.0, 0, 0), _make_item(_random_slot(), 3))
	_drop_gold(pos, 40 + floor_level * 15)
	for e: Dictionary in enemies:
		if bool(e.get("minion", false)):
			e["hp"] = 0.0
	var ac := _cell_of(pos) + Vector2i(0, 2)
	if not _walk(ac):
		ac = _free_cell_near(ac)
	_spawn_altar(ac, _roll_relic())
	if run_floor >= last_floor:
		_say("%s повержен!\nЛокация пройдена. Войди в портал — вернёшься в таверну с победой." % _boss_name(String(biome["boss"])), 6.0)
		var root := Node3D.new()
		root.position = Vector3(pos.x, 0, pos.z)
		world_root.add_child(root)
		var ring := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.3
		cyl.bottom_radius = 1.3
		cyl.height = 0.1
		ring.mesh = cyl
		ring.material_override = _mat(Color(1.0, 0.9, 0.5), 2.0)
		root.add_child(ring)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.9, 0.5)
		l.position.y = 1.0
		l.omni_range = 9.0
		root.add_child(l)
		root.add_child(_label3d("Портал на поверхность", Color(1.0, 0.9, 0.5), 1.8))
		interacts.append({"kind": "exit", "pos": Vector3(pos.x, 0.5, pos.z), "node": root})
	else:
		_say("%s повержен!\nЛюк вниз открыт. Не забудь реликвию." % _boss_name(String(biome["boss"])), 5.0)
		var hc := _cell_of(pos)
		if not _walk(hc):
			hc = _free_cell_near(hc)
		_spawn_hatch(hc)

func _spore_cloud(pos: Vector3, rad: float, hurt_enemies: bool) -> void:
	_burst(pos + Vector3(0, 0.5, 0), Color(0.6, 0.9, 0.3), 22, 3.0)
	var pd := player.global_position - pos
	pd.y = 0.0
	if not hurt_enemies and pd.length() < rad:
		timed["poison"] = maxf(float(timed.get("poison", 0.0)), 4.0)
		_hurt_player(3.0 + float(floor_level), pos, {}, false)

func _gain_xp(amount: int) -> void:
	xp += amount
	var need := _xp_need()
	while xp >= need:
		xp -= need
		level += 1
		_recalc()
		player_hp = minf(max_hp, player_hp + max_hp * 0.5)
		mana = max_mana
		_say("Новый уровень: %d!\n+5 к здоровью, +3 к мане, +0.5 к урону" % level, 3.0)
		relic_flash = 0.6
		need = _xp_need()

func _xp_need() -> int:
	return 20 + level * 18

func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	if scr != "play" or iframes > 0.0:
		return
	if not src.is_empty() and float(S.get("thorns", 0.0)) > 0.0:
		src["hp"] = float(src["hp"]) - float(S["thorns"]) * _power()
		_flash_enemy(src)
	if bool(S.get("spirit", false)) and spirit_t <= 0.0:
		spirit_t = 12.0
		_popup(player.global_position + _look_flat() * 1.2 + Vector3(0, 0.8, 0), "дух-хранитель", Color(0.9, 0.95, 1.0))
		_burst(player.global_position + Vector3(0, 0.6, 0), Color(0.9, 0.95, 1.0), 12, 3.0)
		iframes = 0.4
		return
	var sh := _shield()
	if blockable and blocking and not sh.is_empty():
		var to_src := from_pos - player.global_position
		to_src.y = 0.0
		var look := _look_flat()
		if look.dot(to_src.normalized()) >= cos(deg_to_rad(float(sh["angle"]) * 0.5)):
			if block_t < 0.22 and not src.is_empty():
				src["stun"] = 1.6
				src["state"] = "chase"
				src["vel"] = -to_src.normalized() * 5.0
				_popup(player.global_position + look * 1.2 + Vector3(0, 0.8, 0), "ПАРИРОВАНИЕ", Color(0.5, 1.0, 1.0))
				_burst(player.global_position + look * 0.9 + Vector3(0, 0.6, 0), Color(1.0, 1.0, 0.7), 10, 4.0)
				shake = maxf(shake, 0.15)
				return
			var cost := amount * 2.4 * float(sh["smult"])
			if stamina >= cost:
				stamina -= cost
				amount *= 1.0 - float(sh["block"])
				_burst(player.global_position + look * 0.9 + Vector3(0, 0.6, 0), Color(0.9, 0.8, 0.5), 5, 3.0)
				shake = maxf(shake, 0.12)
				knock += -to_src.normalized() * 2.5
				block_vis = 1.0
				if amount < 0.5:
					_popup(player.global_position + look * 1.2 + Vector3(0, 0.8, 0), "блок", Color(0.8, 0.8, 0.8))
					return
			else:
				stamina = 0.0
				guard_break = 1.0
				blocking = false
				amount *= 0.7
				_say("Щит пробит!", 1.2)
	var dmg := amount * 10.0 / (10.0 + armor)
	if timed.has("berserk"):
		dmg *= 1.5
	player_hp -= dmg
	iframes = 0.3
	hurt_flash = 0.6
	shake = maxf(shake, 0.3)
	var kb := player.global_position - from_pos
	kb.y = 0.0
	knock += kb.normalized() * 4.0
	if player_hp <= 0.0:
		if int(S.get("revive", 0)) > 0:
			S["revive"] = int(S["revive"]) - 1
			player_hp = max_hp * 0.5
			iframes = 2.0
			_say("Второе сердце забилось!", 2.5)
			_burst(player.global_position, Color(1.0, 0.3, 0.4), 30, 6.0)
			return
		player_hp = 0.0
		_end_run(false)

func _update_enemies(delta: float) -> void:
	var pp := player.global_position
	var invis := timed.has("invis")
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			enemies.remove_at(i)
			continue
		if float(e["burn_t"]) > 0.0:
			e["burn_t"] = float(e["burn_t"]) - delta
			e["burn_tick"] = float(e["burn_tick"]) - delta
			if float(e["burn_tick"]) <= 0.0:
				e["burn_tick"] = 0.5
				e["hp"] = float(e["hp"]) - 1.5 * _power()
				_burst(en.global_position + Vector3(0, 0.6, 0), Color(1.0, 0.5, 0.1), 2, 2.0)
		if float(e["poison_t"]) > 0.0:
			e["poison_t"] = float(e["poison_t"]) - delta
			if fmod(float(e["poison_t"]), 0.7) < delta:
				e["hp"] = float(e["hp"]) - 1.2 * _power()
				_burst(en.global_position + Vector3(0, 0.6, 0), Color(0.4, 1.0, 0.2), 2, 1.5)
		e["slow_t"] = maxf(0.0, float(e["slow_t"]) - delta)
		e["skill_cd"] = float(e["skill_cd"]) - delta
		e["orb_cd"] = maxf(0.0, float(e["orb_cd"]) - delta)
		if float(e["hp"]) <= 0.0:
			_kill_enemy(i)
			continue
		var pos := en.global_position
		var to_p := pp - pos
		to_p.y = 0.0
		var dist := to_p.length()
		if dist > 45.0:
			continue
		var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD
		var rad: float = e["rad"]
		var kind: String = e["kind"]
		var sl := 0.5 if float(e["slow_t"]) > 0.0 else 1.0
		sl *= 1.0 - float(S.get("eslow", 0.0))
		if timed.has("slowtime"):
			sl *= 0.5
		var v: Vector3 = e["vel"]
		var flyer := kind == "bat" or kind == "ghost" or kind == "wraith" or kind == "fire_el" or kind == "boss"
		e["kicked"] = maxf(0.0, float(e.get("kicked", 0.0)) - delta)
		if v.length_squared() > 0.01:
			var want := pos + v * delta
			var np := _slide(pos, v * delta, rad)
			var fast := v.length() > 4.5 and (float(e["kicked"]) > 0.0 or float(e.get("hp", 1.0)) <= 0.0)
			if fast and not flyer and _tile(_cell_of(want + v.normalized() * rad)) == CHASM:
				# сбит в пропасть
				e["fell"] = true
				e["hp"] = 0.0
				_popup(pos + Vector3(0, 1.4, 0), "в пропасть!", Color(1.0, 0.8, 0.4))
			elif fast and np.distance_to(want) > v.length() * delta * 0.5 and float(e.get("slam_cd", 0.0)) <= 0.0:
				# удар о стену
				e["slam_cd"] = 0.5
				e["hp"] = float(e["hp"]) - (6.0 + v.length()) * _power()
				e["stun"] = maxf(float(e["stun"]), 1.1)
				_burst(np + Vector3(0, 0.8, 0) + v.normalized() * rad, Color(0.6, 0.55, 0.5), 12, 4.0)
				_popup(np + Vector3(0, 1.5, 0), "БАМ!", Color(1.0, 0.6, 0.3))
				shake = maxf(shake, 0.25)
				_flash_enemy(e)
				v = Vector3.ZERO
			pos = np
			e["vel"] = v.move_toward(Vector3.ZERO, 18.0 * delta)
		e["slam_cd"] = maxf(0.0, float(e.get("slam_cd", 0.0)) - delta)
		var ecell := _cell_of(pos)
		if not flyer:
			if _tile(ecell) == CHASM and not bool(e.get("fell", false)):
				e["fell"] = true
				e["hp"] = 0.0
				_popup(pos + Vector3(0, 1.4, 0), "в пропасть!", Color(1.0, 0.8, 0.4))
			elif pool_map.size() > 0 and _inb(ecell.x, ecell.y) and pool_map[_idx(ecell.x, ecell.y)] == 1:
				var epn: String = theme.get("pn", "")
				if epn == "лава" or epn == "кислота" or epn == "пустота":
					e["pool_t"] = float(e.get("pool_t", 0.0)) - delta
					if float(e["pool_t"]) <= 0.0:
						e["pool_t"] = 0.6
						e["hp"] = float(e["hp"]) - (3.0 + float(floor_level)) * (3.0 if float(e["kicked"]) > 0.0 else 1.0)
						_burst(pos + Vector3(0, 0.3, 0), theme["pit"], 5, 2.0)
						_flash_enemy(e)
		e["cd"] = maxf(0.0, float(e["cd"]) - delta)
		var spr: Sprite3D = e["spr"]
		if float(e["stun"]) > 0.0:
			e["stun"] = float(e["stun"]) - delta
			spr.rotation.z = sin(_t * 20.0) * 0.15
			en.global_position = Vector3(pos.x, en.global_position.y, pos.z)
			continue
		spr.rotation.z = 0.0
		if invis and bool(e["aggro"]):
			e["aggro"] = false
		e["think"] = float(e["think"]) - delta
		if not bool(e["aggro"]):
			if float(e["think"]) <= 0.0 and not invis:
				e["think"] = 0.35
				var sight := 13.0 if kind != "bat" else 9.0
				if dist < sight and _los(pos + Vector3(0, 1, 0), pp):
					var sneaky := dist > 5.0 and _look_flat().dot(-dir) < 0.0
					if not sneaky or dist < 7.0:
						_alert(e)
			e["wander_t"] = float(e["wander_t"]) - delta
			if float(e["wander_t"]) <= 0.0:
				e["wander_t"] = randf_range(2.0, 5.0)
				var h: Vector3 = e["home"]
				e["wander"] = h + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
			var wt: Vector3 = e["wander"]
			var wd := wt - pos
			wd.y = 0.0
			if wd.length() > 0.3:
				pos = _slide(pos, wd.normalized() * float(e["speed"]) * 0.35 * delta, rad)
		else:
			if dist > 32.0:
				e["aggro"] = false
			if float(e["think"]) <= 0.0:
				e["think"] = 0.3
				if not doors.is_empty() and not flyer and kind != "rat" and kind != "spider" and kind != "slime":
					for dn: Vector2i in N4:
						var dc := ecell + dn
						if doors.has(dc) and not bool((doors[dc] as Dictionary)["open"]) and dist < 18.0:
							_open_door(doors[dc], false, kind == "ogre" or kind == "golem")
							break
			_enemy_ai(e, en, pos, dir, dist, delta * sl)
			pos = en.global_position
		for o: Dictionary in enemies:
			if is_same(o, e):
				continue
			var on: Node3D = o["node"]
			if not is_instance_valid(on):
				continue
			var dd := pos - on.global_position
			dd.y = 0.0
			var md := rad + float(o["rad"])
			if dd.length() < md and dd.length() > 0.001:
				pos = _slide(pos, dd.normalized() * (md - dd.length()) * 0.5, rad)
		var y: float = e["y"]
		if kind == "bat" or kind == "ghost" or kind == "wraith" or kind == "fire_el" or (kind == "boss" and String(e["bk"]) == "sorrow"):
			y += sin(_t * (5.0 if kind == "bat" else 2.0) + float(e["ph"])) * 0.3
		elif kind == "slime":
			var sq := absf(sin(_t * 4.0 + float(e["ph"])))
			spr.scale = Vector3(1.0 + (1.0 - sq) * 0.15, 0.85 + sq * 0.15, 1.0)
		elif bool(e["aggro"]) and String(e["state"]) == "chase":
			spr.position.y = float(e["h"]) * 0.5 + absf(sin(_t * 9.0 + float(e["ph"]))) * 0.06
		en.global_position = Vector3(pos.x, y, pos.z)

func _enemy_ai(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float, delta: float) -> void:
	var kind: String = e["kind"]
	var st: String = e["state"]
	var spd: float = e["speed"]
	var rad: float = e["rad"]
	var reach: float = e["reach"]
	var pp := player.global_position
	var see := _los(pos + Vector3(0, 0.5, 0), pp)
	var spr: Sprite3D = e["spr"]
	if st != "windup":
		e["face"] = dir
	match st:
		"windup":
			e["tt"] = float(e["tt"]) - delta
			var on := int(_t * 14.0) % 2 == 0
			var bm: Color = e["base_mod"]
			spr.modulate = Color(1.0, 0.95, 0.5, bm.a) if on else bm
			spr.scale = Vector3.ONE * (1.0 + 0.08 * (1.0 - float(e["tt"]) / maxf(0.01, float(e["windup"]))))
			if kind == "bat" or kind == "rat" or kind == "spider":
				pos = _slide(pos, -dir * 0.6 * delta, rad)
			if float(e["tt"]) <= 0.0:
				spr.modulate = bm
				spr.scale = Vector3.ONE
				_enemy_strike(e, en, pos, dir, dist)
				if String(e["state"]) == "windup":
					e["state"] = "recover"
					e["tt"] = 0.6 if kind != "rat" else 0.4
		"recover":
			e["tt"] = float(e["tt"]) - delta
			if kind == "bat":
				pos = _slide(pos, (-dir).rotated(Vector3.UP, 0.8) * spd * delta, rad)
			if float(e["tt"]) <= 0.0:
				e["state"] = "chase"
				e["cd"] = randf_range(0.3, 0.85)
		"charge":
			e["tt"] = float(e["tt"]) - delta
			var cdir: Vector3 = e["cdir"]
			var np := _slide(pos, cdir * 11.0 * delta, rad)
			if np.distance_to(pos) < 0.05:
				e["tt"] = 0.0
				shake = maxf(shake, 0.25)
			pos = np
			if not bool(e.get("hit", false)) and pos.distance_to(pp) < rad + 1.0:
				e["hit"] = true
				_hurt_player(float(e["dmg"]) * 1.2, pos, e)
			if float(e["tt"]) <= 0.0:
				e["state"] = "recover"
				e["tt"] = 1.0
		_:
			var want_dist := 0.0
			if kind == "archer" or kind == "cultist":
				want_dist = 7.0
			elif kind == "ghost" or kind == "fire_el":
				want_dist = 5.0
			elif kind == "necro":
				want_dist = 8.0
			# особые умения
			if float(e["skill_cd"]) <= 0.0 and see and dist < 16.0:
				_enemy_skill(e, pos, dir, dist)
				pos = en.global_position
			var mv := Vector3.ZERO
			if see and dist < 14.0:
				mv = dir
				if want_dist > 0.0 and dist < want_dist:
					mv = -dir + dir.rotated(Vector3.UP, PI * 0.5) * sin(_t + float(e["ph"]))
				elif want_dist > 0.0 and dist < want_dist + 3.0:
					mv = dir.rotated(Vector3.UP, PI * 0.5) * sin(_t * 0.7 + float(e["ph"])) * 0.6
			else:
				mv = _path_dir(pos)
				if mv == Vector3.ZERO:
					mv = dir
			if kind == "bat":
				mv = mv.rotated(Vector3.UP, sin(_t * 3.0 + float(e["ph"])) * 0.9)
			if dist > reach * 0.8 or want_dist > 0.0:
				pos = _slide(pos, mv.normalized() * spd * delta, rad)
			var can_atk := float(e["cd"]) <= 0.0 and see
			if can_atk and want_dist > 0.0 and dist < 14.0:
				e["state"] = "windup"
				e["tt"] = float(e["windup"])
			elif can_atk and dist < reach:
				e["state"] = "windup"
				e["tt"] = float(e["windup"])
			elif can_atk and (kind == "ogre" or kind == "boss" or kind == "golem" or kind == "beetle") and dist > 4.0 and dist < 11.0 and randf() < 0.012:
				e["state"] = "windup"
				e["tt"] = 0.9
				e["pending_charge"] = true
	en.global_position = Vector3(pos.x, en.global_position.y, pos.z)

func _enemy_strike(e: Dictionary, _en: Node3D, pos: Vector3, dir: Vector3, dist: float) -> void:
	var kind: String = e["kind"]
	if bool(e.get("pending_charge", false)):
		e["pending_charge"] = false
		e["state"] = "charge"
		e["tt"] = 0.9
		e["cdir"] = dir
		e["hit"] = false
		return
	if kind == "archer" or kind == "ghost" or kind == "fire_el" or kind == "cultist" or kind == "necro":
		var from := pos + Vector3(0, 1.1, 0)
		var aim := player.global_position + Vector3(0, -0.2, 0) - from
		match kind:
			"archer": _spawn_proj(from + dir * 0.5, aim, 11.0, false, float(e["dmg"]), Color(0.9, 0.8, 0.5), 0.6, {"elem": "arrow"})
			"ghost": _spawn_proj(from + dir * 0.5, aim, 7.0, false, float(e["dmg"]), Color(0.6, 0.8, 1.0), 1.0)
			"fire_el": _spawn_proj(from + dir * 0.5, aim, 9.0, false, float(e["dmg"]), Color(1.0, 0.5, 0.15), 1.2, {"burn": true})
			"cultist": _spawn_proj(from + dir * 0.5, aim, 6.0, false, float(e["dmg"]), Color(0.7, 0.3, 1.0), 1.0, {"ehoming": 1.6})
			"necro": _spawn_proj(from + dir * 0.5, aim, 8.0, false, float(e["dmg"]), Color(0.4, 1.0, 0.5), 0.9)
		e["cd"] = randf_range(1.6, 2.6)
		return
	if kind == "shroom":
		_spore_cloud(pos, 2.6, false)
		e["hp"] = 0.0
		return
	if kind == "ogre" or kind == "boss":
		_burst(pos + dir * 1.5, Color(0.6, 0.5, 0.4), 14, 5.0)
		shake = maxf(shake, 0.3)
	var face: Vector3 = e["face"]
	if dist < float(e["reach"]) + 0.5 and face.dot(dir) > 0.4:
		_hurt_player(float(e["dmg"]), pos, e)

func _summon(pos: Vector3, kind: String, n: int) -> void:
	var cnt := 0
	for o: Dictionary in enemies:
		if bool(o.get("minion", false)):
			cnt += 1
	for k in range(n):
		if cnt >= 8:
			return
		var c := _cell_of(pos) + Vector2i(randi_range(-2, 2), randi_range(-2, 2))
		if not _walk(c):
			continue
		_spawn_enemy(_cc(c), kind)
		var m: Dictionary = enemies[enemies.size() - 1]
		m["aggro"] = true
		m["minion"] = true
		m["gold"] = 0
		_burst(_cc(c) + Vector3(0, 0.5, 0), Color(0.5, 1.0, 0.6), 10, 3.0)
		cnt += 1

func _ring(pos: Vector3, n: int, spd: float, dmg: float, col: Color, ex: Dictionary = {}) -> void:
	for k in range(n):
		var ang := TAU * float(k) / float(n) + _t
		_spawn_proj(pos + Vector3(0, 1.2, 0), Vector3(cos(ang), 0, sin(ang)), spd, false, dmg, col, 1.0, ex)

func _spray(pos: Vector3, n: int, spd: float, dmg: float, col: Color, ex: Dictionary = {}) -> void:
	var from := pos + Vector3(0, 1.2, 0)
	var aim := player.global_position - from
	for k in range(n):
		var a := (float(k) - float(n - 1) * 0.5) * 0.16
		_spawn_proj(from, aim.rotated(Vector3.UP, a), spd, false, dmg, col, 1.0, ex)

func _blink(e: Dictionary, near: float) -> void:
	var en: Node3D = e["node"]
	for t in range(20):
		var c := _cell_of(player.global_position) + Vector2i(randi_range(-3, 3), randi_range(-3, 3))
		var p := _cc(c)
		if _walk(c) and p.distance_to(player.global_position) > near and _free_at(p, float(e["rad"])):
			_burst(en.global_position + Vector3(0, 0.6, 0), Color(0.7, 0.3, 1.0), 10, 3.0)
			en.global_position = Vector3(p.x, en.global_position.y, p.z)
			_burst(p + Vector3(0, 0.6, 0), Color(0.7, 0.3, 1.0), 10, 3.0)
			return

func _enemy_skill(e: Dictionary, pos: Vector3, _dir: Vector3, dist: float) -> void:
	var kind: String = e["kind"]
	var dmg: float = e["dmg"]
	match kind:
		"imp":
			e["skill_cd"] = randf_range(3.0, 5.0)
			if dist > 3.0:
				_blink(e, 2.0)
		"necro":
			e["skill_cd"] = randf_range(6.0, 9.0)
			_summon(pos, "skeleton", 2)
		"wraith":
			e["skill_cd"] = randf_range(4.0, 6.0)
			if dist > 4.0:
				_blink(e, 2.5)
		"boss":
			var half := float(e["hp"]) < float(e["max_hp"]) * 0.5
			e["skill_cd"] = randf_range(3.0, 4.5) * (0.65 if half else 1.0)
			var gc: Color = biome["glow"]
			match String(e["bk"]):
				"skelking":
					if randf() < 0.5:
						_summon(pos, "skeleton", 2 if not half else 3)
					else:
						_ring(pos, 12, 7.0, dmg * 0.5, Color(0.95, 0.9, 0.7))
				"sporemother":
					if randf() < 0.45:
						_summon(pos, "shroom", 3)
					else:
						_spray(pos, 7 if half else 5, 8.0, dmg * 0.5, Color(0.6, 1.0, 0.3), {"poison": true})
				"sorrow":
					_ring(pos, 18 if half else 14, 6.5, dmg * 0.5, Color(0.5, 0.75, 1.0), {"slow": true})
					if randf() < 0.5:
						_blink(e, 4.0)
				"thornking":
					if randf() < 0.4:
						_summon(pos, "spider", 3)
					else:
						_spray(pos, 9 if half else 6, 9.0, dmg * 0.5, Color(0.5, 0.8, 0.25), {"poison": true})
				"forgelord":
					_spray(pos, 9 if half else 7, 10.0, dmg * 0.55, Color(1.0, 0.45, 0.1), {"burn": true})
					if half and randf() < 0.4:
						_summon(pos, "fire_el", 2)
				_:
					var r := randf()
					if r < 0.35:
						_ring(pos, 20 if half else 16, 7.0, dmg * 0.5, gc)
					elif r < 0.65:
						for k in range(3):
							_spawn_proj(pos + Vector3(0, 1.5, 0), Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)), 5.0, false, dmg * 0.6, Color(0.7, 0.3, 1.0), 1.3, {"ehoming": 1.8})
					else:
						_summon(pos, "wraith", 2)
		_:
			e["skill_cd"] = 99.0

func _update_orbs(delta: float) -> void:
	var n := int(S.get("orbs", 0))
	while orb_nodes.size() < n:
		var s := _sprite3d(_relic_tex("orbs"), 0.03, 0.0)
		s.shaded = false
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(s)
		orb_nodes.append(s)
	while orb_nodes.size() > n:
		orb_nodes.pop_back().queue_free()
	orb_ang += delta * 3.0
	for i in orb_nodes.size():
		var a := orb_ang + TAU * float(i) / float(orb_nodes.size())
		var o := orb_nodes[i]
		o.global_position = player.global_position + Vector3(cos(a) * 1.8, 0.0, sin(a) * 1.8)
		for e: Dictionary in enemies:
			var en: Node3D = e["node"]
			if is_instance_valid(en) and float(e["orb_cd"]) <= 0.0 and Vector2(o.global_position.x - en.global_position.x, o.global_position.z - en.global_position.z).length() < 0.9:
				e["orb_cd"] = 0.5
				_hit_enemy(e, 3.0 * _power(), en.global_position - player.global_position, 4.0)
