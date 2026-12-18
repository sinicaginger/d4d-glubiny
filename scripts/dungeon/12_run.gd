extends "res://scripts/dungeon/11_combat.gd"
# ГЛУБИНЫ · подземелье · забег: старт, этажи, конец забега, расстановка объектов
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── ЗАБЕГ ─────────────────────────

func _new_run(c: int) -> void:
	cls = clampi(c, 0, CLASSES.size() - 1)
	var cid: String = CLASSES[cls]["id"]
	loc = Game.run_loc.duplicate(true)
	if loc.is_empty():
		loc = {"id": "crypt", "name": "Забытая крипта", "biome": "crypt", "floors": 3, "tier": 0, "levels": []}
	var lv: Array = loc.get("levels", [])
	last_floor = lv.size() if not lv.is_empty() else maxi(1, int(loc.get("floors", 3)))
	run_floor = 1
	floor_level = 1 + int(loc.get("tier", 0)) * 2
	kills = 0
	run_gold = 0
	level = 1
	xp = 0
	hot_sel = 0
	relics.clear()
	timed.clear()
	iframes = 0.0
	attack_cd = 0.0
	swing_t = 0.0
	swing_pending = false
	blocking = false
	guard_break = 0.0
	knock = Vector3.ZERO
	big_map = false
	spirit_t = 0.0
	identified.clear()
	held = {}
	S = {"dmg": 0.0, "rate": 1.0, "spd": 0.0, "pierce": 0, "bounce": 0, "homing": 0.0, "burn": false, "chill": false,
		"bomb": false, "pel": 0, "crit": 0.0, "steal": 0.0, "orbs": 0, "mana": 0.0, "mregen": 0.0, "rage": false, "luck": 0.0,
		"feather": false, "grimoire": false, "revive": 0, "whisper": false, "goldm": 1.0, "hp": 0.0, "big": 1.0, "sregen": 0.0,
		"map": false, "armor": 0.0, "hpmul": 1.0, "melee": 0.0, "trophy": 0, "shop": 1.0}
	# каждый забег 15 цветов зелий получают 15 случайных эффектов из 20
	var effs: Array = POTION_FX.keys()
	effs.shuffle()
	potion_map.clear()
	for i in POTION_COLORS.size():
		potion_map[i] = effs[i]
	inv.clear()
	for i in INV_SIZE:
		inv.append({})
	equip.clear()
	var pk: Dictionary = sv["perks"]
	var sh_lvl := 1 if pk.has("shield") else 0
	match cid:
		"warrior":
			var sw := _make_weapon(0, "Меч")
			sw["name"] = "Солдатский меч"
			inv[0] = sw
			sh_lvl += 1
			S["hp"] = 10.0
			S["armor"] = 1.0
		"ranger":
			inv[0] = _make_weapon(0, "Короткий лук")
			inv[1] = _make_weapon(0, "Кинжал")
			S["spd"] = 0.12
			S["sregen"] = 5.0
		"mage":
			inv[0] = _make_weapon(0, "Посох льда")
			inv[1] = _make_weapon(0, "Жезл искр")
			S["mana"] = 30.0
			S["mregen"] = 1.0
			S["hp"] = -6.0
		"rogue":
			inv[0] = _make_weapon(0, "Кинжал")
			inv[1] = _make_weapon(0, "Метательные ножи")
			S["crit"] = 0.12
			S["goldm"] = 1.25
			sh_lvl = -1
	if sh_lvl >= 0:
		var shs := [{"slot": "shield", "rarity": 0, "name": "Деревянный щит", "block": 0.75, "angle": 80.0, "smult": 1.25, "slow": 0.65, "armor": 1.0, "value": 10},
			{"slot": "shield", "rarity": 1, "name": "Железный щит", "block": 0.88, "angle": 85.0, "smult": 1.0, "slow": 0.6, "armor": 2.0, "value": 30},
			{"slot": "shield", "rarity": 2, "name": "Стальной щит", "block": 0.94, "angle": 95.0, "smult": 0.85, "slow": 0.62, "armor": 3.0, "value": 60}]
		var sh: Dictionary = shs[mini(sh_lvl, 2)]
		_shield_look(sh)
		equip["shield"] = sh
	equip["body"] = {"slot": "body", "rarity": 0, "name": "Потёртая стёганка", "armor": 2.0, "value": 8, "icon": "chest", "ov": (ARMOR_TINT[0] as Dictionary).duplicate()}
	var heals := 1 + (1 if pk.has("potion") else 0) + (1 if pk.has("potion2") else 0)
	inv[2] = _make_heal(heals)
	if pk.has("hp"):
		S["hp"] = float(S["hp"]) + 10.0
	if pk.has("hp2"):
		S["hp"] = float(S["hp"]) + 15.0
	if pk.has("mana"):
		S["mana"] = float(S["mana"]) + 20.0
	if pk.has("gold"):
		S["goldm"] = float(S["goldm"]) + 0.25
	if pk.has("dmg"):
		S["dmg"] = float(S["dmg"]) + 0.15
	if pk.has("dmg2"):
		S["dmg"] = float(S["dmg"]) + 0.15
	if pk.has("map"):
		S["map"] = true
	if pk.has("spd"):
		S["spd"] = float(S["spd"]) + 0.08
	if pk.has("dash"):
		S["sregen"] = float(S["sregen"]) + STAMINA_REGEN * 0.3
	if pk.has("luck"):
		S["luck"] = float(S["luck"]) + 0.08
	if pk.has("armor"):
		S["armor"] = float(S["armor"]) + 2.0
	if pk.has("merchant"):
		S["shop"] = 0.8
	_recalc()
	player_hp = max_hp
	mana = max_mana
	stamina = MAX_STAMINA
	sv["runs"] = int(sv.get("runs", 0)) + 1
	_save()
	_set_scr("play")
	_build_floor()
	if pk.has("relic"):
		_apply_relic(_roll_relic())
	_say("%s · этаж 1/%d\nИщи люк вниз. Бей бочки — в них золото. Алтари хранят реликвии." % [loc["name"], last_floor], 6.0)

func _is_custom_floor() -> bool:
	var lv: Array = loc.get("levels", [])
	return run_floor - 1 < lv.size()

func _is_boss_floor() -> bool:
	if _is_custom_floor():
		return level_boss
	return run_floor >= last_floor

func _next_floor() -> void:
	floor_level += 1
	run_floor += 1
	if floor_level > int(sv.get("best", 0)):
		sv["best"] = floor_level
	_build_floor()
	var bn: String = loc["name"]
	if _is_boss_floor():
		_say("%s · этаж %d/%d\nЗдесь логово: %s. Выход откроется после победы." % [bn, run_floor, last_floor, _boss_name(String(biome["boss"]))], 5.0)
	else:
		_say("%s · этаж %d/%d" % [bn, run_floor, last_floor], 4.0)

func _end_run(won: bool) -> void:
	if scr != "play" and scr != "pause" and scr != "inv" and scr != "shop":
		return
	inv_root.visible = false
	end_won = won
	sv["kills"] = int(sv.get("kills", 0)) + kills
	if floor_level > int(sv.get("best", 0)):
		sv["best"] = floor_level
	if won:
		sv["wins"] = int(sv.get("wins", 0)) + 1
	end_stats = "Класс: %s · %s, этаж %d/%d\nУровень %d · убито врагов %d · золото +%d · реликвий %d" % [
		CLASSES[cls]["name"], loc["name"], run_floor, last_floor, level, kills, maxi(0, run_gold), relics.size()]
	_save()
	_clear_world()
	_set_scr("end")
	Game.last_result = "win" if won else "lose"
	if won:
		Game.mark_cleared(String(loc.get("id", "")))
	_save()
	if String(loc.get("return", "")) != "":
		_set_menu(["Вернуться в редактор", "В таверну", "Главное меню"], ["return", "tavern", "title"])
	else:
		_set_menu(["Вернуться в таверну", "Главное меню"], ["tavern", "title"])

func _make_theme() -> Dictionary:
	var b: Dictionary = BIOMES.get(String(loc.get("biome", "crypt")), BIOMES["crypt"])
	biome = b
	var wall: Color = b["wall"]
	var fl: Color = b["floor"]
	var depth := float(run_floor - 1) * 0.05
	return {"wall": wall.darkened(depth), "floor": fl.darkened(depth), "cave": wall.lerp(Color(0.35, 0.32, 0.3), 0.35).darkened(depth),
		"light": b["light"], "fog": b["fog"], "glow": b["glow"], "pit": b["pit"], "pn": b["pn"]}

# ───────────────────────── ПОСТРОЕНИЕ ЭТАЖА ─────────────────────────

func _clear_world() -> void:
	for c in world_root.get_children():
		c.queue_free()
	for o in orb_nodes:
		o.queue_free()
	orb_nodes.clear()
	enemies.clear()
	projectiles.clear()
	pickups.clear()
	barrels.clear()
	interacts.clear()
	fx.clear()
	torch_lights.clear()
	crack_nodes.clear()
	focus_enemy = {}

func _build_floor() -> void:
	_clear_world()
	gen_rng.seed = randi()
	level_boss = false
	level_hunters = true
	theme = _make_theme()
	if _is_custom_floor():
		_build_custom_floor(String((loc["levels"] as Array)[run_floor - 1]))
		return
	_gen_map()
	var closets := _add_closets()
	traps.clear()
	boss_alive = false
	Engine.time_scale = 1.0
	var th := theme
	_gen_pools()
	explored = PackedByteArray()
	explored.resize(MAP_W * MAP_H)
	explored.fill(0)
	if bool(S.get("map", false)) or timed.has("mapfloor"):
		for i in explored.size():
			if grid[i] != ROCK:
				explored[i] = 1
	flow_from = Vector2i(-999, -999)
	env.background_color = th["fog"]
	env.fog_light_color = th["fog"]
	var far_f: Dictionary = feats[0]
	for f: Dictionary in feats:
		if int(f["dist"]) > int(far_f["dist"]):
			far_f = f
	stairs_cell = far_f["center"]
	bridge_cells.clear()
	_gen_world_features(far_f)
	_build_geometry(th)
	_build_collision()
	if not _is_boss_floor():
		_spawn_hatch(stairs_cell)
	merchant_cell = Vector2i(-1, -1)
	var cands: Array[Dictionary] = []
	for f2: Dictionary in feats:
		if f2 != feats[0] and f2 != far_f and int(f2["dist"]) > 6:
			cands.append(f2)
	cands.shuffle()
	if not cands.is_empty() and (not _is_boss_floor() or randf() < 0.5):
		var mf: Dictionary = cands.pop_back()
		mf["merchant"] = true
		merchant_cell = _free_cell_near(mf["center"])
		_spawn_merchant(merchant_cell)
	# алтарь с реликвией на каждом этаже
	if not cands.is_empty():
		var af: Dictionary = cands.pop_back()
		var ac := _free_cell_near(af["center"])
		if ac != merchant_cell:
			_spawn_altar(ac, _roll_relic())
	# комнаты-события: кровавый алтарь, фонтан, колесо фортуны, святилище
	var evs: Array[String] = ["devil", "fountain", "wheel", "shrine"]
	evs.shuffle()
	var n_ev := 1 + (1 if randf() < 0.6 else 0) + (1 if randf() < 0.25 else 0)
	for k in range(n_ev):
		if cands.is_empty():
			break
		var ef: Dictionary = cands.pop_back()
		var ec := _free_cell_near(ef["center"])
		if ec != merchant_cell and not _has_prop(ec):
			_spawn_event(ec, evs[k % evs.size()])
	for cl: Dictionary in closets:
		var secret := bool(cl["secret"])
		if secret and randf() < 0.45:
			_spawn_altar(cl["cell"], _roll_relic())
		else:
			_spawn_chest(cl["cell"], 2 if secret else 1, -(cl["dir"] as Vector2i))
		if secret:
			_spawn_crack(cl["crack"], th)
	for f3: Dictionary in feats:
		if f3 != feats[0] and String(f3["kind"]) != "cave" and gen_rng.randf() < 0.22:
			var cc := _edge_cell_in(f3)
			if cc.x >= 0:
				_spawn_chest(cc, 0, Vector2i.ZERO)
	_spawn_bridges()
	_spawn_weak_floors()
	_spawn_doors()
	_spawn_plates()
	_spawn_stalactites()
	_decorate(th)
	_spawn_traps()
	_populate(far_f)
	_finish_floor()

# общее завершение постройки этажа (и для случайного, и для своего уровня)
func _finish_floor() -> void:
	floor_time = 0.0
	cavein_t = randf_range(10.0, 20.0)
	hunt_t = randf_range(60.0, 90.0) - float(floor_level) * 2.0
	hunt_n = 3 + floor_level / 3
	falling = 0.0
	compass_on = false
	var sp := _cc(start_cell)
	player.position = Vector3(sp.x, 1.0, sp.z)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	knock = Vector3.ZERO
	if bool(S.get("tmap", false)):
		for it: Dictionary in interacts:
			var ic: Vector2i = _cell_of(it["pos"])
			explored[_idx(ic.x, ic.y)] = 1
	_reveal()

func _gen_pools() -> void:
	pool_map = PackedByteArray()
	pool_map.resize(MAP_W * MAP_H)
	pool_map.fill(0)
	var noise := FastNoiseLite.new()
	noise.seed = gen_rng.randi()
	noise.frequency = 0.16
	for y in range(MAP_H):
		for x in range(MAP_W):
			var i := _idx(x, y)
			if grid[i] != FLOOR or cave_map[i] == 0:
				continue
			if Vector2i(x, y).distance_to(start_cell) < 5.0 or Vector2i(x, y).distance_to(stairs_cell) < 3.0:
				continue
			if noise.get_noise_2d(float(x), float(y)) > 0.32 and _wall_neighbors(Vector2i(x, y)) >= 1:
				pool_map[i] = 1

func _spawn_hatch(c: Vector2i) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	world_root.add_child(root)
	_mesh_box(root, Vector3(0, 0.04, 0), Vector3(1.8, 0.08, 1.8), Color(0.25, 0.25, 0.27))
	_mesh_box(root, Vector3(0, 0.09, 0), Vector3(1.4, 0.04, 1.4), Color(0.02, 0.02, 0.02))
	for k in range(4):
		_mesh_box(root, Vector3(-0.5 + k * 0.33, 0.12, 0), Vector3(0.08, 0.03, 1.3), Color(0.35, 0.24, 0.14))
	var ring := _mesh_box(root, Vector3(0, 0.13, 0), Vector3(1.9, 0.02, 1.9), Color(0.3, 1.0, 0.6), 0.8)
	ring.transparency = 0.6
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0.6, 0)
	l.light_color = Color(0.4, 1.0, 0.6)
	l.light_energy = 0.9
	l.omni_range = 5.0
	root.add_child(l)
	root.add_child(_label3d("Спуск ▼", Color(0.6, 1.0, 0.7), 1.3))
	interacts.append({"kind": "stairs", "pos": Vector3(p.x, 0.5, p.z), "node": root})

func _label3d(text: String, col: Color, y: float, size := 40) -> Label3D:
	var lab := Label3D.new()
	lab.text = text
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.font_size = size
	lab.pixel_size = 0.008
	lab.outline_size = 8
	lab.modulate = col
	lab.position = Vector3(0, y, 0)
	return lab

func _sprite3d(tex: Texture2D, px: float, y: float) -> Sprite3D:
	var spr := Sprite3D.new()
	spr.texture = tex
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.pixel_size = px
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.position.y = y
	return spr

func _spawn_merchant(c: Vector2i) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	world_root.add_child(root)
	var tex := _tex("merchant")
	root.add_child(_sprite3d(tex, 0.08, 24.0 * 0.08 * 0.5))
	var lamp := _mesh_box(root, Vector3(-0.7, 0.9, 0.3), Vector3(0.18, 0.25, 0.18), Color(1.0, 0.8, 0.3), 3.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.45)
	l.light_energy = 1.4
	l.omni_range = 8.0
	lamp.add_child(l)
	_mesh_box(root, Vector3(0.75, 0.35, 0.2), Vector3(0.7, 0.7, 0.5), Color(0.45, 0.3, 0.18))
	root.add_child(_label3d("Торговец", Color(1.0, 0.85, 0.5), 2.3))
	_static_box(Vector3(p.x, 1.0, p.z), Vector3(0.9, 2.0, 0.9))
	interacts.append({"kind": "merchant", "pos": Vector3(p.x, 0.5, p.z), "node": root})
	shop_offers.clear()
	var hp := _make_heal(1)
	hp["value"] = 20 + floor_level * 5
	shop_offers.append(hp)
	var mp := _make_potion()
	mp["value"] = 15 + floor_level * 4
	shop_offers.append(mp)
	for k in range(5):
		var it := _make_item(_random_slot(), 1)
		it["value"] = int(float(it["value"]) * 1.8)
		shop_offers.append(it)
	var rid := _roll_relic()
	shop_offers.append({"slot": "relic", "id": rid, "name": RELICS[rid][0], "rarity": 3, "icon": RELICS[rid][2],
		"ov": {}, "value": 90 + floor_level * 30})
	shop_offers[shop_offers.size() - 1]["tex_relic"] = true
	for o: Dictionary in shop_offers:
		o["value"] = maxi(1, int(float(o["value"]) * float(S.get("shop", 1.0))))

func _spawn_altar(c: Vector2i, rid: String) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	world_root.add_child(root)
	var stone: Color = (theme["wall"] as Color).lightened(0.15)
	_mesh_box(root, Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), stone)
	_mesh_box(root, Vector3(0, 0.74, 0), Vector3(1.05, 0.08, 1.05), stone.lightened(0.1))
	var glow: Color = theme["glow"]
	_mesh_box(root, Vector3(0, 0.79, 0), Vector3(0.7, 0.02, 0.7), glow, 2.0)
	var spr := _sprite3d(_relic_tex(rid), 0.035, 1.35)
	spr.shaded = false
	root.add_child(spr)
	var l := OmniLight3D.new()
	l.light_color = glow
	l.light_energy = 1.2
	l.omni_range = 5.0
	l.position.y = 1.3
	root.add_child(l)
	_static_box(Vector3(p.x, 0.4, p.z), Vector3(0.9, 0.8, 0.9))
	interacts.append({"kind": "altar", "pos": Vector3(p.x, 0.5, p.z), "node": root, "relic": rid, "spr": spr, "taken": false})

func _decorate(th: Dictionary, props := true) -> void:
	var rng := gen_rng
	var lc: Color = th["light"]
	var glow: Color = th["glow"]
	var torches := 0
	for f: Dictionary in (feats if props else []):
		var kind: String = f["kind"]
		var r: Rect2i = f["rect"]
		var n_t := 2 + rng.randi() % 2
		if kind == "cave":
			n_t = rng.randi() % 2
		for t in range(30):
			if n_t <= 0 or torches > 46:
				break
			var c := Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1))
			if not _walk(c):
				continue
			var dirs: Array[Vector2i] = []
			for d: Vector2i in N4:
				if _tile(c + d) == ROCK:
					dirs.append(d)
			if dirs.is_empty():
				continue
			_spawn_torch(c, dirs[rng.randi() % dirs.size()], lc)
			n_t -= 1
			torches += 1
	# лужи (лава, вода, кислота...) — светятся
	var pit: Color = th["pit"]
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = pit
	pmat.emission_enabled = true
	pmat.emission = pit
	pmat.emission_energy_multiplier = 1.2
	var pm := PlaneMesh.new()
	pm.size = Vector2(CELL, CELL)
	var lit := 0
	for y in range(MAP_H):
		for x in range(MAP_W):
			if pool_map[_idx(x, y)] == 1:
				var mi := MeshInstance3D.new()
				mi.mesh = pm
				mi.material_override = pmat
				mi.position = _cc(Vector2i(x, y)) + Vector3(0, 0.03, 0)
				world_root.add_child(mi)
				if (x + y * 3) % 7 == 0 and lit < 20:
					lit += 1
					var pl := OmniLight3D.new()
					pl.light_color = pit
					pl.light_energy = 0.8
					pl.omni_range = 4.0
					pl.position = mi.position + Vector3(0, 0.5, 0)
					world_root.add_child(pl)
	for y in range(MAP_H if props else 0):
		for x in range(MAP_W):
			var c2 := Vector2i(x, y)
			if not _walk(c2) or weak_floors.has(c2) or pool_map[_idx(x, y)] == 1 or c2.distance_to(start_cell) < 2.0 or c2 == stairs_cell or c2.distance_to(merchant_cell) < 1.5:
				continue
			var wn := _wall_neighbors(c2)
			var h := ceil_h[_idx(x, y)]
			var cavey := _is_cave(x, y)
			if _has_prop(c2):
				continue
			var roll := rng.randf()
			if wn == 1 and roll < (0.05 if cavey else 0.075):
				var off := Vector3.ZERO
				for d2: Vector2i in N4:
					if _tile(c2 + d2) == ROCK:
						off += Vector3(d2.x, 0, d2.y) * 0.45
				var crate := rng.randf() < 0.35
				_spawn_barrel(c2, off, crate)
				if rng.randf() < 0.4:
					_spawn_barrel(c2, off * 0.2 + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) * 0.6, false)
			elif cavey and roll < 0.13:
				_spawn_mushrooms(c2, glow, rng.randf() < 0.25)
			elif cavey and wn == 1 and roll < 0.17:
				_spawn_stalagmite(c2, th)
			elif roll < 0.2:
				var bone := _mesh_box(world_root, _cc(c2) + Vector3(rng.randf_range(-0.7, 0.7), 0.03, rng.randf_range(-0.7, 0.7)),
					Vector3(rng.randf_range(0.2, 0.5), 0.06, 0.08), Color(0.82, 0.8, 0.72))
				bone.rotation.y = rng.randf() * TAU
			if cavey and rng.randf() < 0.06:
				var sc := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.25
				cm.bottom_radius = 0.0
				cm.height = rng.randf_range(0.5, 1.2)
				cm.radial_segments = 6
				sc.mesh = cm
				sc.material_override = _mat((th["cave"] as Color).darkened(0.2))
				sc.position = _cc(c2) + Vector3(rng.randf_range(-0.6, 0.6), h - cm.height * 0.5, rng.randf_range(-0.6, 0.6))
				world_root.add_child(sc)

func _spawn_event(c: Vector2i, kind: String) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	world_root.add_child(root)
	var stone: Color = (theme["wall"] as Color).lightened(0.12)
	var it := {"kind": kind, "pos": Vector3(p.x, 0.5, p.z), "node": root, "used": false}
	var lc := Color(1, 1, 1)
	match kind:
		"devil":
			lc = Color(1.0, 0.15, 0.2)
			_mesh_box(root, Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), Color(0.25, 0.05, 0.07))
			_mesh_box(root, Vector3(0, 0.74, 0), Vector3(1.05, 0.08, 1.05), Color(0.4, 0.08, 0.1))
			_mesh_box(root, Vector3(0, 0.79, 0), Vector3(0.7, 0.02, 0.7), lc, 2.5)
			for k in range(2):
				var hrn := _mesh_box(root, Vector3(-0.4 + 0.8 * k, 1.0, -0.4), Vector3(0.08, 0.5, 0.08), Color(0.15, 0.02, 0.03))
				hrn.rotation.z = 0.4 - 0.8 * k
			var rid := _roll_relic()
			var spr := _sprite3d(_relic_tex(rid), 0.035, 1.35)
			spr.shaded = false
			root.add_child(spr)
			it["relic"] = rid
			it["spr"] = spr
			root.add_child(_label3d("Кровавый алтарь", lc, 2.0, 34))
			_static_box(Vector3(p.x, 0.4, p.z), Vector3(0.9, 0.8, 0.9))
		"fountain":
			lc = Color(0.4, 0.8, 1.0)
			_mesh_box(root, Vector3(0, 0.25, 0), Vector3(1.4, 0.5, 1.4), stone)
			var water := _mesh_box(root, Vector3(0, 0.46, 0), Vector3(1.15, 0.06, 1.15), lc, 1.5)
			it["water"] = water
			_mesh_box(root, Vector3(0, 0.8, 0), Vector3(0.25, 0.7, 0.25), stone.lightened(0.1))
			root.add_child(_label3d("Фонтан", lc, 1.7, 34))
			_static_box(Vector3(p.x, 0.3, p.z), Vector3(1.4, 0.6, 1.4))
		"wheel":
			lc = Color(1.0, 0.85, 0.3)
			_mesh_box(root, Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 0.5), Color(0.35, 0.2, 0.12))
			var wheel := Node3D.new()
			wheel.position = Vector3(0, 1.45, 0)
			root.add_child(wheel)
			for k in range(8):
				var sp := _mesh_box(wheel, Vector3.ZERO, Vector3(0.08, 0.9, 0.04), Color(1.0, 0.8, 0.2) if k % 2 == 0 else Color(0.8, 0.2, 0.2), 0.8)
				sp.rotation.z = PI * float(k) / 8.0
			it["wheel"] = wheel
			it["uses"] = 0
			root.add_child(_label3d("Колесо фортуны", lc, 2.2, 34))
			_static_box(Vector3(p.x, 0.5, p.z), Vector3(0.9, 1.0, 0.6))
		"shrine":
			lc = Color(0.9, 0.9, 1.0)
			_mesh_box(root, Vector3(0, 0.15, 0), Vector3(1.3, 0.3, 1.3), stone)
			_mesh_box(root, Vector3(0, 0.9, 0), Vector3(0.5, 1.2, 0.3), stone.lightened(0.15))
			var gem := _mesh_box(root, Vector3(0, 1.7, 0), Vector3(0.25, 0.25, 0.25), lc, 3.0)
			gem.rotation = Vector3(0.6, 0.6, 0)
			it["gem"] = gem
			root.add_child(_label3d("Святилище", lc, 2.3, 34))
			_static_box(Vector3(p.x, 0.6, p.z), Vector3(1.0, 1.2, 0.6))
	var l := OmniLight3D.new()
	l.light_color = lc
	l.light_energy = 1.2
	l.omni_range = 5.0
	l.position.y = 1.4
	root.add_child(l)
	it["light"] = l
	interacts.append(it)

func _spawn_traps() -> void:
	var n := 3 + floor_level / 2
	var tries := 0
	while n > 0 and tries < 400:
		tries += 1
		var c := Vector2i(randi_range(1, MAP_W - 2), randi_range(1, MAP_H - 2))
		if not _walk(c) or c.distance_to(start_cell) < 6.0 or c == stairs_cell or _has_prop(c) or weak_floors.has(c):
			continue
		if pool_map[_idx(c.x, c.y)] == 1 or _wall_neighbors(c) < 2:
			continue
		_make_spikes(c)
		n -= 1

# шипы в полу (выдвигаются по таймеру)
func _make_spikes(c: Vector2i) -> void:
	if true:
		var p := _cc(c)
		var root := Node3D.new()
		root.position = Vector3(p.x, 0, p.z)
		world_root.add_child(root)
		_mesh_box(root, Vector3(0, 0.02, 0), Vector3(1.6, 0.04, 1.6), (theme["floor"] as Color).darkened(0.35))
		var spikes := Node3D.new()
		spikes.position.y = -0.45
		root.add_child(spikes)
		for k in range(16):
			var sp := _mesh_box(spikes, Vector3(-0.6 + float(k % 4) * 0.4, 0.25, -0.6 + float(k / 4) * 0.4), Vector3(0.07, 0.5, 0.07), Color(0.7, 0.7, 0.72))
			sp.rotation.y = 0.78
		traps.append({"cell": c, "node": spikes, "t": randf() * 3.0, "hit": false})

func _update_traps(delta: float) -> void:
	var pc := _cell_of(player.global_position)
	for tr: Dictionary in traps:
		tr["t"] = float(tr["t"]) + delta
		var ph := fmod(float(tr["t"]), 3.0)
		var up := ph > 2.2 and ph < 2.9
		var sp: Node3D = tr["node"]
		sp.position.y = lerpf(sp.position.y, 0.0 if up else (-0.32 if ph > 1.8 else -0.45), clampf(delta * 18.0, 0.0, 1.0))
		if not up:
			tr["hit"] = false
		elif not bool(tr["hit"]):
			if pc == (tr["cell"] as Vector2i):
				tr["hit"] = true
				_hurt_player(4.0 + float(floor_level), player.global_position + Vector3(0, -1, 0), {}, false)
				if scr != "play":
					return
			for e: Dictionary in enemies:
				var en: Node3D = e["node"]
				if is_instance_valid(en) and _cell_of(en.global_position) == (tr["cell"] as Vector2i) and String(e["kind"]) != "bat" and String(e["kind"]) != "ghost":
					e["hp"] = float(e["hp"]) - 5.0
