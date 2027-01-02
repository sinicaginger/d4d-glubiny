extends "res://scripts/dungeon/09_custom_level.gd"
# ГЛУБИНЫ · подземелье · враги, боссы, ИИ
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── ВРАГИ ─────────────────────────

func _boss_name(bk: String) -> String:
	if String(biome.get("boss", "")) == bk and String(biome.get("boss_name", "")) != "":
		return String(biome["boss_name"])
	return {"skelking": "Морфеон, Спящий Король", "sporemother": "Споривелла, Матерь Сияния", "sorrow": "Талассия, Тоска Глубины",
		"forgelord": "Вулкарис, Кователь Звёзд", "abyss": "Ноктеран, Владыка Бездны", "thornking": "Тернивэль, Король Терний"}.get(bk, "Страж")

# Враги на этаже собираются «встречами»: у каждой комнаты бюджет угрозы (game_config → «Темп и враги»),
# на него покупаются враги по их threat. Часть комнат тихие. У выхода один сильный враг, на последнем этаже босс.
func _populate(far_f: Dictionary) -> void:
	var fl := floor_level
	key_holder = {}
	var key_f := _key_room(far_f) if CFG.exit_key and CFG.key_far and not _is_boss_floor() else {}
	var mobs: Array = biome["mobs"]
	var fight: Array[Dictionary] = []
	for f: Dictionary in feats:
		if f == feats[0] or bool(f.get("merchant", false)) or bool(f.get("no_mobs", false)):
			continue
		if f == far_f and _is_boss_floor():
			_spawn_enemy(_cc(f["center"]), "boss")
			boss_alive = true
			continue
		fight.append(f)
	# тихие комнаты: передышка, находки, иногда спящие
	var quiet_n := int(round(float(fight.size()) * CFG.quiet_room_share))
	var order := fight.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := gen_rng.randi_range(0, i)
		var tmp: Dictionary = order[i]
		order[i] = order[j]
		order[j] = tmp
	for f: Dictionary in order:
		if quiet_n <= 0:
			break
		if f != far_f and f != key_f and float(f.get("emult", 1.0)) <= 1.0:
			f["quiet"] = true
			quiet_n -= 1
			_stash(f)
	for f: Dictionary in fight:
		if bool(f.get("quiet", false)):
			continue
		var budget := (float(CFG.room_budget_base) + CFG.room_budget_per_floor * float(fl)) * clampf(float(f.get("emult", 1.0)), 0.0, 1.3)
		if (f == far_f and key_f.is_empty()) or f == key_f:
			var ek := String(biome.get("elite", ""))
			if ek == "" or not Game.enemy_defs.has(ek):
				ek = "ogre" if fl < 5 else "golem"
			var oc := _rand_cell_in(f)
			if oc.x >= 0:
				var g := _spawn_enemy(_cc(oc), ek)
				_make_elite(g)
				budget -= float(_threat_of(ek))
				# страж выхода носит ключ от люка (game_config → «Темп и враги» → exit_key)
				if CFG.exit_key and not _is_boss_floor():
					g["key"] = true
					g["name"] = ("Хранитель ключа: " if f == key_f else "Страж выхода: ") + String(g["name"]).trim_prefix("Элитный: ")
					floor_key = false
					key_holder = g
		_fill_encounter(f, budget, _mobs_at(f["center"]))
	# слишком пусто (много тихих комнат и засад, комнаты у старта) — сначала оживляем тихие, потом добавляем в остальные
	for pass_n in range(2):
		for f: Dictionary in order:
			if enemies.size() >= CFG.min_enemies + fl:
				break
			if pass_n == 0 and not bool(f.get("quiet", false)):
				continue
			if f == far_f or f == key_f:
				continue
			f["quiet"] = false
			_fill_encounter(f, float(CFG.room_budget_base) + CFG.room_budget_per_floor * float(fl), mobs)

# комната хранителя ключа (game_config → key_far): в стороне от прямого пути к люку и повыше, но не у старта.
# Очки: крюк (клеток, не больше 50) + высота пола над люком ×3. Нужна дорога туда и оттуда к люку.
func _key_room(far_f: Dictionary) -> Dictionary:
	var best := {}
	var bs := -INF
	var exit_h := _fh(far_f["center"])
	for f: Dictionary in feats:
		if f == feats[0] or f == far_f or bool(f.get("merchant", false)) or bool(f.get("no_mobs", false)) or String(f["kind"]) == "cavern":
			continue
		var c: Vector2i = f["center"]
		var d := _detour_at(c)
		if d < 0 or Vector2(c - feats[0]["center"]).length() < 8.0:
			continue
		var sc := minf(float(d), 50.0) + (_fh(c) - exit_h) * 3.0 + gen_rng.randf() * 4.0   # слишком далёкий крюк — скучно
		if sc > bs:
			bs = sc
			best = f
	return best

# находка в тихой комнате: сундук или ящики у стены (за передышку — награда)
func _stash(f: Dictionary) -> void:
	var c := _edge_cell_in(f)
	if c.x < 0 or _has_prop(c):
		return
	if gen_rng.randf() < 0.45:
		_spawn_chest(c, 0)
		return
	var placed := 0
	for d: Vector2i in [Vector2i.ZERO] + N4:
		if placed < 3 and _walk(c + d) and _wall_neighbors(c + d) >= 1 and not _has_prop(c + d):
			if _spawn_barrel(c + d, Vector3.ZERO, true):
				placed += 1

func _threat_of(kind: String) -> int:
	var d: EnemyDef = Game.enemy_defs.get(kind)
	return d.threat if d != null else 2

func _pack_of(kind: String) -> int:
	var d: EnemyDef = Game.enemy_defs.get(kind)
	if d == null or d.pack_size.y <= 1:
		return 1
	return gen_rng.randi_range(maxi(1, d.pack_size.x), d.pack_size.y)

func _role_of(kind: String) -> String:
	var d: EnemyDef = Game.enemy_defs.get(kind)
	var ai := d.ai if d != null else "auto"
	if ai == "auto":
		ai = _auto_ai(kind)
	return "back" if ai == "ranged" or ai == "caster" else "front"

# одна встреча: «передний край» (1–2 вида ближнего боя) + максимум один стрелок/колдун сзади
func _fill_encounter(f: Dictionary, budget: float, mobs: Array) -> void:
	var front: Array[String] = []
	var back: Array[String] = []
	for k: String in mobs:
		if k == "mimic" or not Game.enemy_defs.has(k):
			continue
		if _role_of(k) == "back":
			back.append(k)
		else:
			front.append(k)
	if front.is_empty():
		return
	var kinds: Array[String] = [front[gen_rng.randi() % front.size()]]
	if gen_rng.randf() < 0.5:
		kinds.append(front[gen_rng.randi() % front.size()])
	var shooters := 0
	var max_sh := CFG.max_ranged_per_room + (1 if floor_level >= 5 else 0)
	var bodies := 0
	var tries := 0
	while budget >= 1.0 and bodies < CFG.max_bodies_per_room and tries < 12:
		tries += 1
		var k: String = kinds[gen_rng.randi() % kinds.size()]
		var want_back := not back.is_empty() and shooters < max_sh and gen_rng.randf() < 0.45
		if want_back:
			k = back[gen_rng.randi() % back.size()]
		var n := _pack_of(k)
		n = mini(n, CFG.max_bodies_per_room - bodies)
		var cost := float(_threat_of(k) * n)
		if cost > budget + 0.5:
			if n > 1:
				n = maxi(1, int(budget) / maxi(1, _threat_of(k)))
				cost = float(_threat_of(k) * n)
			if cost > budget + 0.5:
				continue
		var c := _encounter_cell(f, want_back)
		if c.x < 0:
			continue
		for i in range(n):
			var pc := c + (Vector2i(gen_rng.randi_range(-1, 1), gen_rng.randi_range(-1, 1)) if i > 0 else Vector2i.ZERO)
			if not _walk(pc) or absf(_fh(pc) - _fh(c)) > 0.6:
				pc = c
			_spawn_enemy(_cc(pc) + Vector3(gen_rng.randf_range(-0.3, 0.3), 0, gen_rng.randf_range(-0.3, 0.3)), k)
		bodies += n
		budget -= cost
		if want_back:
			shooters += 1

# стрелки занимают высокие места комнаты (балконы, уступы), остальные — где угодно, но не у входа героя
func _encounter_cell(f: Dictionary, high: bool) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_h := -INF
	for t in range(8 if high else 3):
		var c := _rand_cell_in(f)
		if c.x < 0 or c.distance_to(start_cell) < 7.0 or pool_map[_idx(c.x, c.y)] == 1:
			continue
		if not high:
			return c
		if _fh(c) > best_h:
			best_h = _fh(c)
			best = c
	return best

func _make_elite(el: Dictionary) -> void:
	el["elite"] = true
	el["hp"] = float(el["hp"]) * 1.8
	el["max_hp"] = el["hp"]
	el["dmg"] = float(el["dmg"]) * 1.3
	el["gold"] = int(el["gold"]) * 3
	el["xp"] = int(el["xp"]) * 2
	el["name"] = "Элитный: " + String(el["name"])
	(el["node"] as Node3D).scale = Vector3.ONE * 1.3
	(el["spr"] as Sprite3D).modulate = Color(1.0, 0.85, 0.5, (el["base_mod"] as Color).a)
	el["base_mod"] = (el["spr"] as Sprite3D).modulate
	_mob3d_grow(el)

# рост врагов с уровнем (game_config «Сложность»): здоровье — растёт вслед за уроном героя (оружие + сила),
# урон — вслед за его здоровьем; так моб своего уровня всегда падает примерно с одинакового числа ударов
func _ehp_k(lv: int) -> float:
	var x := float(maxi(0, lv - 1))
	return 1.0 + CFG.enemy_hp_per_floor * x + CFG.enemy_hp_quad * x * x

# враг старше героя (game_config level_gap_*): по нему урон меньше (to_enemy), он бьёт больнее
func _gap_k(elv: int, per: float, to_enemy: bool) -> float:
	if not _lv_on():
		return 1.0   # без уровней враг силён сам по себе, без поправки на героя
	var d := clampi(elv - _own_lvl(), 0, CFG.level_gap_max)
	if d <= CFG.level_gap_free:
		return 1.0
	var n := float(d - CFG.level_gap_free)
	return maxf(CFG.level_gap_min, 1.0 - per * n) if to_enemy else 1.0 + per * n

func _edmg_k(lv: int) -> float:
	return 1.0 + CFG.enemy_damage_per_floor * float(maxi(0, lv - 1))

# lvl > 0 — уровень задан (пульт), иначе — уровень этажа или земли
func _spawn_enemy(pos: Vector3, kind: String, lvl := 0) -> Dictionary:
	var fl := lvl if lvl > 0 else floor_level
	# не внутри сундука, бочки, торговца, лестницы (мимик — нарочно на месте сундука)
	if kind != "mimic" and _has_prop(_cell_of(pos)):
		var sc := _spot_near(_cell_of(pos), false)
		if sc.x >= 0:
			pos = _cc(sc)
	var mult := _ehp_k(fl) * (1.0 + float(S.get("ehp", 0.0))) * CFG.enemy_hp_mult
	var e: Dictionary = {"kind": kind, "state": "idle", "aggro": false, "cd": randf_range(0.5, 1.5), "tt": 0.0,
		"vel": Vector3.ZERO, "home": pos, "wander": pos, "wander_t": randf() * 3.0, "ph": randf() * 6.0,
		"stun": 0.0, "think": randf() * 0.4, "y": 0.0, "rad": 0.4, "burn_t": 0.0, "burn_tick": 0.0, "slow_t": 0.0,
		"poison_t": 0.0, "face": Vector3.FORWARD, "orb_cd": 0.0, "skill_cd": randf_range(2.0, 4.0), "arm": 0.0,
		"ai": "auto", "flying": false, "climb": 0.65, "poise": 0.0, "aggr": 1.0, "gy": pos.y, "vy": 0.0,
		"slot": randf_range(-PI, PI), "dodge_cd": randf_range(1.0, 3.0),
		"sight": 13.0, "dodge": 0.35, "flee_below": 0.0, "erratic": false, "opens_doors": true, "smashes_doors": false,
		"keep_d": 8.0, "shot": {}, "skill": "none", "on_death": "none", "ghostly": false, "light": Color(0, 0, 0, 0),
		"hit_extra": 0.5, "lunge": -1.0, "rest": -1.0, "heavy_k": -1.0, "leap_d": Vector2(2.5, 7.5), "charge_d": Vector2(4.0, 11.0),
		"charge_v": 11.0, "boom_d": 2.3, "shoot_d": 15.0}
	var st := {}
	var edef: EnemyDef = Game.enemy_defs.get(kind)
	if kind == "boss":
		var bk: String = biome["boss"]
		e["bk"] = bk
		st = {"hp": float(biome.get("boss_hp", 250.0)), "dmg": 12.0, "speed": 2.1, "reach": 2.8, "windup": 0.85, "xp": 150, "gold": 120, "name": _boss_name(bk)}
	elif edef != null:
		st = edef.to_stats()
	else:
		push_warning("Враг не найден в game_config: " + kind)
		st = {"hp": 10.0, "dmg": 4.0, "speed": 2.5, "reach": 1.5, "windup": 0.6, "xp": 5, "gold": 2, "name": kind}
	st["hp"] = float(st["hp"]) * mult
	st["dmg"] = float(st["dmg"]) * _edmg_k(fl) * CFG.enemy_damage_mult
	# не медленнее доли шага героя (game_config → «Сложность» → enemy_min_speed): от врага не уйти просто шагом
	st["speed"] = maxf(float(st["speed"]) * CFG.enemy_speed_mult, CFG.move_speed * CFG.enemy_min_speed)
	e.merge(st, true)
	e["max_hp"] = e["hp"]
	if edef != null and edef.brain != null:
		e["brain"] = edef.brain   # своё поведение (EnemyDef → «Своё поведение»)
	if String(e["ai"]) == "auto":
		e["ai"] = _auto_ai(kind)
	if kind == "boss":
		e["flying"] = true
		e["poise"] = 1.0
	var pic := _mob_pic(e, kind, edef)
	var root: Node3D = pic[0]
	var spr: Sprite3D = pic[1]
	var hpx: float = pic[2]
	var px: float = pic[3]
	var by: float = pic[4]
	e["spr"] = spr
	e["spr_y"] = spr.position.y
	var look_id := String(biome.get("boss_look", "")) if kind == "boss" else ""   # у босса может быть облик врага из config/enemies
	if Game.enemy_defs.has(look_id):
		_mob3d_attach(e, root, spr, Game.enemy_defs[look_id], look_id, hpx * px, by)
	else:
		_mob3d_attach(e, root, spr, edef, kind, hpx * px, by)
	e["shadow"] = root.get_node_or_null("Shadow")
	e["base_mod"] = spr.modulate
	e["h"] = hpx * px
	_luna_h(e)
	e["y"] = by
	var g := _fh(_cell_of(pos))
	e["gy"] = g
	e["home"] = Vector3(pos.x, g, pos.z)
	e["wander"] = e["home"]
	root.position = Vector3(pos.x, g + by, pos.z)
	world_root.add_child(root)
	e["node"] = root
	e["lvl"] = fl
	if lvl <= 0 and world_on and surface and _wdef().level_by_distance:
		var dl := mini(_land_level(_cell_of(pos)), _wild_cap(pos))   # поле: уровень по месту (дальше от дома — сильнее)
		if dl > fl:
			e["lvl"] = dl
			var k := _ehp_k(dl) / _ehp_k(fl)
			var kd := _edmg_k(dl) / _edmg_k(fl)
			e["hp"] = float(e["hp"]) * k
			e["max_hp"] = float(e["max_hp"]) * k
			e["dmg"] = float(e["dmg"]) * kd
	if AnimeBody.conf().grown_level > 0 and int(e["lvl"]) >= AnimeBody.conf().grown_level:
		_mob3d_grow(e)
	_plate_make(e)
	var bc := Color(0.7, 0.15, 0.15)
	match kind:
		"skeleton", "ghost", "wraith", "necro", "drowned", "golem": bc = Color(0.85, 0.85, 0.8)
		"slime", "shroom", "beetle": bc = Color(0.4, 0.8, 0.3)
		"fire_el", "imp", "ember": bc = Color(1.0, 0.5, 0.15)
		"stump": bc = Color(0.62, 0.45, 0.27)
	if edef != null and edef.model_one_color and e.has("m3d"):
		bc = edef.model_body   # брызги — цвета самого врага
	e["base_color"] = bc
	enemies.append(e)
	if e.has("brain"):
		(e["brain"] as EnemyBrain).on_spawn(EnemyHandle.new(self, e))
	return e

# сцена врага с картинкой, ещё не в мире: [сцена, картинка, высота картинки в точках, метров в точке, на сколько висит над землёй]
func _mob_pic(e: Dictionary, kind: String, edef: EnemyDef) -> Array:
	var tex: Texture2D
	var px := 0.07
	var hpx := 16.0
	var by := 0.0
	var gc: Color = biome.get("glow", Color.WHITE)
	# картинка по таблице scripts/common/mob_sprites.gd (bat.png / slime.png — свои, если лежат в sprites/)
	if kind != "boss":
		var row: Array = MobSprites.row(kind)
		tex = _tex(row[0], row[1])
		px = row[2]
		hpx = row[3]
		by = row[4]
	match kind:
		"bat":
			if tex_bat != null:
				tex = tex_bat
				px = 0.035
				hpx = 32.0
		"slime":
			if tex_slime != null:
				tex = tex_slime
				px = 0.045
				hpx = 32.0
		"ogre":
			e["rad"] = 0.7
		"beetle":
			e["rad"] = 0.5
		"golem":
			e["rad"] = 0.75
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
	if tex == null:
		tex = _tex("skeleton")
	# своя картинка врага из game_config (EnemyDef.texture)
	if edef != null and edef.texture != null:
		tex = edef.texture
		hpx = float(tex.get_height())
		px = edef.height_m / hpx
		by = edef.hover_m
	# враг — сцена: своя (EnemyDef.scene), иначе scenes/entities/enemies/<id>.tscn, иначе общая enemy.tscn
	var root: Node3D = null
	if edef != null and edef.scene != null:
		root = edef.scene.instantiate() as Node3D
	if root == null:
		root = _inst("res://scenes/entities/enemies/%s.tscn" % kind)
	if root == null:
		root = _inst("res://scenes/entities/enemy.tscn")
	root.set_meta("enemy", true)   # воксельные модели врагов поворачиваются к игроку (13b_voxel_sprites.gd)
	var spr := root.get_node_or_null("Sprite") as Sprite3D
	if spr == null:
		spr = _sprite3d(tex, px, hpx * px * 0.5)
		root.add_child(spr)
	if edef != null and edef.texture != null:
		spr.texture = null
	if spr.texture == null:
		# картинки в сцене нет — рисуем кодом (или берём sprites/<имя>.png), сохраняя задуманный рост
		if tex.get_height() != int(hpx):
			px = hpx * px / float(tex.get_height())
			hpx = float(tex.get_height())
		spr.texture = tex
		spr.pixel_size = px
		spr.position.y = hpx * px * 0.5
	else:
		hpx = float(spr.texture.get_height())
		px = spr.pixel_size
	if bool(e["ghostly"]) or (kind == "boss" and String(e["bk"]) == "sorrow"):
		spr.modulate = Color(1, 1, 1, 0.75)
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		spr.shaded = false
	var lc: Color = e["light"]
	if lc.a > 0.0:
		spr.shaded = false
		var fl2 := OmniLight3D.new()
		fl2.light_color = Color(lc.r, lc.g, lc.b)
		fl2.light_energy = 0.8
		fl2.omni_range = 4.0
		fl2.position.y = 0.6
		root.add_child(fl2)
	return [root, spr, hpx, px, by]

# ───── 3D-модели врагов из кубиков (scripts/common/mob_model.gd, EnemyDef → «3D-модель») ─────
var _mob3d_cache := {}   # "id|рост" → готовая модель (копируется для каждого врага)

# какая модель нужна: [ключ в _mob3d_cache, форма, сборка]. Пусто — враг остаётся картинкой
func _mob3d_plan(spr: Sprite3D, edef: EnemyDef, kind: String, h: float) -> Array:
	# форма выбрана у врага явно (не «Авто») — модель всегда; «Авто» — по общей галочке game_config mob_models
	if edef == null or edef.model3d == 0 or (edef.model3d == 1 and not CFG.mob_models):
		return []
	var shape: String = MobModel.auto_shape(kind.trim_suffix("_big")) if edef.model3d == 1 else MobModel.SHAPES[edef.model3d]
	if shape == "":
		return []
	var H := edef.model_height if edef.model_height > 0.0 else h
	if shape in ["blob", "shroom", "bug", "beast"]:
		H = H * 0.85   # картинка приземистых — с пустотой сверху
	var key := "%s|%.2f|%d" % [kind, H, spr.texture.get_rid().get_id() if spr.texture != null else 0]
	if _mob3d_cache.has(key):
		return [key, shape]
	var c4: Array = edef.model_colors(spr.texture)
	var mat := _mob_mat(spr.shaded, false)
	var simple := CFG.mob_minimal
	return [key, shape, func() -> Node3D: return MobModel.build(shape, H, edef, [Color.BLACK, c4[0], c4[1], c4[2], c4[3]], mat, simple)]

func _mob3d_put(key: String, m: Node3D) -> void:
	_mob3d_cache[key] = m
	m.set_meta("body", _model_body(m))

# ───── МОДЕЛИ ЗАРАНЕЕ, В ФОНЕ ─────
# Первый враг каждого вида собирается из кубиков: от 5 до 280 мс, прямо посреди бега. Поэтому, когда мир открылся, модели всех
# видов собираются по одной в фоновом потоке, а стая, чья модель ещё не готова, просыпается чуть позже (07f_surface.gd, _pack_wake)

var _mob3d_todo: Array = []        # виды, чьи модели ещё не собраны
var _mob3d_job := {}               # что собирается сейчас: {task, key, kind, out}
var _mob3d_asked := false

# true — вид готов (или собирать нечего), враг этого вида появится без рывка
func _mob3d_ready(kind: String) -> bool:
	if not _mob3d_asked:
		return true
	if String(_mob3d_job.get("kind", "")) == kind:
		return false
	var i := _mob3d_todo.find(kind)
	if i < 0:
		return true
	if i > 0:   # уже нужен — вперёд остальных
		_mob3d_todo.remove_at(i)
		_mob3d_todo.push_front(kind)
	return false

func _mob3d_warm() -> void:
	if not _mob3d_job.is_empty():
		_mob3d_take(_mob3d_job["key"], false)
		return
	if not _mob3d_asked:
		_mob3d_asked = true
		_mob3d_todo = Game.enemy_defs.keys()
	if _mob3d_todo.is_empty():
		return
	var kind: String = _mob3d_todo.pop_front()
	var edef: EnemyDef = Game.enemy_defs.get(kind)
	if edef == null or kind == "boss":
		return
	if SleepRig.has(edef):
		if not SleepRig.fetch(edef.id):
			_mob3d_todo.push_front(kind)
			return
	elif AnimeBeast.mob_on(edef) and not AnimeBeast.fetch(edef.id):
		_mob3d_todo.push_front(kind)       # фигура ещё читается с диска: спросить в следующий раз
		return
	var e := {"ghostly": false, "light": Color(0, 0, 0, 0)}
	e.merge(edef.to_stats(), true)
	var pic := _mob_pic(e, kind, edef)
	var plan := _mob3d_plan(pic[1], edef, kind, float(pic[2]) * float(pic[3]))
	(pic[0] as Node).free()
	if plan.size() < 3:
		return
	var job := {"key": plan[0], "kind": kind, "out": null}
	var build: Callable = plan[2]
	# ПРАВИЛО: в фоне ничего не спрашивать у видеокарты (surface_get_arrays, SurfaceTool.append_from, get_image, mesh.duplicate) и не
	# загружать шейдеры впервые: ответ даёт главный поток, а он может стоять в _mob3d_take и ждать нас — игра зависнет навсегда. Нужное брать до add_task
	job["task"] = WorkerThreadPool.add_task(func() -> void: job["out"] = build.call(), false, "модель врага")
	_mob3d_job = job

# забрать готовую модель у фонового потока. wait — она нужна сейчас же
func _mob3d_take(key: String, wait: bool) -> void:
	if _mob3d_job.is_empty() or _mob3d_job["key"] != key or not (wait or WorkerThreadPool.is_task_completed(_mob3d_job["task"])):
		return
	WorkerThreadPool.wait_for_task_completion(_mob3d_job["task"])
	if _mob3d_cache.has(key):
		(_mob3d_job["out"] as Node).free()
	else:
		_mob3d_put(key, _mob3d_job["out"])
	_mob3d_job = {}

# дождаться фона и выбросить, что он собрал
func _mob3d_stop() -> void:
	if _mob3d_job.is_empty():
		return
	WorkerThreadPool.wait_for_task_completion(_mob3d_job["task"])
	(_mob3d_job["out"] as Node).free()
	_mob3d_todo.push_front(_mob3d_job["kind"])
	_mob3d_job = {}

# врагов поменяли в пульте: собрать заново
func _mob3d_forget() -> void:
	_mob3d_stop()
	_mob3d_cache.clear()
	_mob3d_asked = false

# взрослая фигура вместо детёныша (tools/beasts, config/anime.tres → grown_level): другая модель, повадки и рост врага те же
func _mob3d_grow(e: Dictionary) -> void:
	if bool(e.get("grown", false)) or String(e["kind"]) == "boss":
		return
	e["grown"] = true      # помним и при выключенной галочке: включат — вырастет на глазах
	if AnimeBeast.mob_grows(Game.enemy_defs.get(e["kind"])):
		_mob3d_redo(e)

# полоска жизни и метки — над головой лунатика, а не картинки, по которой он был ростом раньше
func _luna_h(e: Dictionary) -> void:
	var h := _luna_base(e)
	var k := 1.0
	if e.has("m3d") and e["m3d"] is SleepRig:
		k = maxf(1.0, float((e["m3d"] as Node).get_meta("tall")) * 0.95 / maxf(h, 0.1))
	e["h"] = h * k
	e["luna_k"] = k

func _luna_base(e: Dictionary) -> float:
	return float(e["h"]) / float(e.get("luna_k", 1.0))

const GROWN_K := 1.25        # взрослый выше детёныша во столько раз
var _grown_defs := {}

func _grown_def(d: EnemyDef) -> EnemyDef:
	if not _grown_defs.has(d.id):
		_grown_defs[d.id] = [null, null]
	var q: Array = _grown_defs[d.id]
	if q[0] != d:
		var g: EnemyDef = d.duplicate()
		g.id = d.id + "_big"
		g.model_height = d.model_height * GROWN_K
		q[0] = d
		q[1] = g
	(q[1] as EnemyDef).model_body = d.model_body       # цвет могли поменять в пульте
	(q[1] as EnemyDef).model_auto_colors = d.model_auto_colors
	return q[1]

func _mob3d_attach(e: Dictionary, root: Node3D, spr: Sprite3D, edef: EnemyDef, kind: String, h: float, by: float) -> void:
	if bool(e.get("grown", false)) and AnimeBeast.mob_grows(edef):
		edef = _grown_def(edef)
		h *= GROWN_K
		kind += "_big"
	# форма выбрана у врага явно (не «Авто») — модель всегда; «Авто» — по общей галочке game_config mob_models
	var plan := _mob3d_plan(spr, edef, kind, h)
	if plan.is_empty():
		return
	var key: String = plan[0]
	var shape: String = plan[1]
	if not _mob3d_cache.has(key):
		_mob3d_take(key, true)   # эту модель как раз собирает фон — дождаться
	if not _mob3d_cache.has(key):
		_mob3d_put(key, plan[2].call())
	var m: Node3D = (_mob3d_cache[key] as Node3D).duplicate()
	if String(m.get_meta("shape", "")) != "raptor":   # у хищной птицы взмахи свои
		m.set_meta("shape", shape)
	if m is SleepRig:
		if not e.has("luna"):
			e["luna"] = randi() % 1000      # кто из двоих и в какой миг дышит
		(m as SleepRig).dress(e["luna"])
	var holder := Node3D.new()
	holder.name = "Mob3DHolder"
	holder.position.y = -by if shape != "flyer" and shape != "ghost" else 0.0
	holder.add_child(m)
	root.add_child(holder)
	spr.material_override = _mob3d_hide_mat()   # картинку не рисуем (transparency не везде действует)
	spr.layers = 0   # и не отдаём её в отрисовку вовсе: ни камера, ни тени её не видят (экономия вызовов отрисовки)
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.set_meta("no_vs", true)
	e["m3d_slot"] = randi() % 3
	var sh := root.get_node_or_null("Shadow")
	if sh != null:
		(sh as Node3D).visible = false
	e["m3d"] = m
	e["m3d_h"] = holder
	e["m3d_ph"] = randf() * TAU
	e["m3d_prev"] = root.global_position if root.is_inside_tree() else Vector3.INF

# пересобрать модель живому врагу (пульт поменял цвет или форму): стоит там же и так же повёрнут
func _mob3d_redo(e: Dictionary) -> void:
	var edef: EnemyDef = Game.enemy_defs.get(e["kind"])
	if edef == null or not e.has("m3d") or not is_instance_valid(e["node"]) or String(e["kind"]) == "boss":
		return
	var old: Node3D = e["m3d_h"]
	for ch in old.get_children():
		if ch.has_meta("eye"):
			return   # светящиеся глаза висят отдельно — такому только при новом появлении
	var spr: Sprite3D = e["spr"]
	if edef.model3d == 0 or (edef.model3d == 1 and not CFG.mob_models):
		return
	var root: Node3D = e["node"]
	var lod := bool(e.get("m3d_lod", false))
	_mob3d_attach(e, root, spr, edef, e["kind"], _luna_base(e), 0.0)
	_luna_h(e)
	var now: Node3D = e["m3d_h"]
	if now == old:
		return
	now.transform = old.transform
	old.name = "Mob3DOld"
	now.name = "Mob3DHolder"
	if edef.model_one_color:
		e["base_color"] = edef.model_body
	e.erase("m3d_mod")
	e.erase("m3d_mat0")   # материалы вспышки и таяния были от прежней фигуры
	e.erase("m3d_mat1")
	e.erase("body")
	if lod:
		e["m3d_lod"] = false
	old.queue_free()

var _mob3d_hide: ShaderMaterial
var _mob_mats := {}

# материал 3D-мобов: цвет кубиков из вершин (sRGB → линейный), mod — обычный параметр материала.
# (Раньше был «instance uniform»: у сотен мобов × частей тела кончался буфер видеокарты — ошибка
# «Too many instances using shader instance variables».) Непрозрачный — без проблем сортировки;
# полупрозрачный — только пока моб тает (alpha < 1)
func _mob_mat(lit: bool, alpha: bool) -> ShaderMaterial:
	var toon := lit and AnimeBody.conf().mobs and not CFG.mob_minimal
	var key := "%d%d%d" % [int(lit), int(alpha), int(toon)]
	if _mob_mats.has(key):
		return _mob_mats[key]
	if toon:
		_mob_mats[key] = AnimeMob.material(alpha)
		return _mob_mats[key]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back%s%s;
uniform vec4 mod = vec4(1.0);
void fragment() {
	vec3 c = COLOR.rgb;
	ALBEDO = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045))) * mod.rgb;
	%s
	ROUGHNESS = 0.9;
}
""" % [", depth_prepass_alpha" if alpha else "", "" if lit else ", unshaded", "ALPHA = clamp(mod.a, 0.0, 1.0);" if alpha else ""]
	var m := ShaderMaterial.new()
	m.shader = sh
	_mob_mats[key] = m
	return m

# вспышка/окраска моба: белый — общий материал модели; иначе — свой материал этого моба
func _mob3d_tint(e: Dictionary, m: Node3D, md: Color, lit: bool) -> void:
	if m is SleepRig:
		(m as SleepRig).tint(md)
		if CFG.pixel_view:
			PixelView.tint(m, md)
		return
	var plain := md.is_equal_approx(Color.WHITE)
	var mat: ShaderMaterial = null
	if not plain:
		var alpha := md.a < 0.99
		var k := "m3d_mat%d" % int(alpha)
		if not e.has(k):
			e[k] = AnimeBeast.tinted(m, alpha) if m.has_meta("beast") else _mob_mat(lit, alpha).duplicate()
		mat = e[k]
		mat.set_shader_parameter("mod", md)
	for ch in m.get_children():
		(ch as GeometryInstance3D).material_override = mat
	if CFG.pixel_view:
		PixelView.tint(m, md)
var _m3d_frame := 0

func _mob3d_hide_mat() -> ShaderMaterial:
	if _mob3d_hide == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled;\nvoid fragment() { discard; }\n"
		_mob3d_hide = ShaderMaterial.new()
		_mob3d_hide.shader = sh
	return _mob3d_hide

func _mob3d_update(delta: float) -> void:
	# покадровые анимации с «пошаговым» anim_fps — только на тиках, как у спрайтов
	if CFG.anim_fps > 0 and not anim_tick:
		return
	var t := float(Time.get_ticks_msec()) * 0.001
	var pp := player.global_position
	_m3d_frame += 1
	for e: Dictionary in enemies:
		if not e.has("m3d"):
			continue
		var root: Node3D = e["node"]
		if not is_instance_valid(root) or not root.visible:
			continue
		var p := root.global_position
		# дальние (> mob_anim_far м) двигают лапами реже — на таком расстоянии разницы не видно
		var dt := delta
		var far := CFG.mob_anim_far > 0.0 and p.distance_squared_to(pp) > CFG.mob_anim_far * CFG.mob_anim_far
		if far:
			var acc := float(e.get("m3d_acc", 0.0)) + delta
			if (_m3d_frame + int(e.get("m3d_slot", 0))) % 3 != 0:
				e["m3d_acc"] = acc
				continue
			dt = acc
			e["m3d_acc"] = 0.0
		var m: Node3D = e["m3d"]
		var hold: Node3D = e["m3d_h"]
		var prev: Vector3 = e["m3d_prev"]
		var v := Vector3.ZERO if prev == Vector3.INF or dt <= 0.0 else (p - prev) / dt
		e["m3d_prev"] = p
		v.y = 0.0
		var spd := minf(v.length(), 12.0)
		e["m3d_ph"] = float(e["m3d_ph"]) + dt * (3.0 + spd * 2.6)
		# смотрит, куда идёт; стоит — на героя
		# замах, отскок после удара, отступление стаи — лицом к герою (пятится, а не отворачивается)
		var stf := String(e.get("state", ""))
		var face_hero := stf == "windup" or stf == "recover" or stf == "move" or float(e.get("retreat_t", 0.0)) > 0.0 \
				or (bool(e.get("aggro", false)) and p.distance_squared_to(pp) < 36.0 and stf != "charge" and stf != "leap")
		var dir := (pp - p) if face_hero or spd <= 0.3 else v
		if e.has("watch") and not bool(e["aggro"]):   # наблюдатель смотрит туда же, куда его луч
			dir = Vector3(sin(float((e["watch"] as Dictionary)["yaw"])), 0, cos(float((e["watch"] as Dictionary)["yaw"])))
		if e.has("hop") and spd <= 0.3 and not bool(e.get("aggro", false)):
			dir = Vector3.ZERO   # присел между прыжками: смотрит туда же
		dir.y = 0.0
		if dir.length() > 0.05:
			var yaw := atan2(dir.x, dir.z)
			if absf(angle_difference(hold.rotation.y, yaw)) > 0.0005:   # уже смотрит куда надо — не трогаем: каждая запись будит все части
				hold.rotation.y = lerp_angle(hold.rotation.y, yaw, minf(1.0, dt * 10.0))
		# дальние — одним куском (game_config mob_lod): части прячем, лапы не шевелим
		var lod := CFG.mob_lod > 0.0 and p.distance_squared_to(pp) > CFG.mob_lod * CFG.mob_lod
		if lod != bool(e.get("m3d_lod", false)):
			var wh := m.get_node_or_null("Whole") as Node3D
			if wh != null:
				e["m3d_lod"] = lod
				for ch in m.get_children():
					(ch as Node3D).visible = (ch == wh) == lod
		var st: String = e.get("state", "")
		var att := 0.0
		if st == "windup" or st == "move":
			att = 0.6
		elif st == "recover":
			att = 1.0
		if bool(e.get("m3d_lod", false)):
			pass   # кусок целиком: только поворот и масштаб (ниже)
		else:
			if m is SleepRig:
				var g := m as SleepRig
				g.left = float(e["tt"]) if st == "windup" else -1.0
				g.total = float(e["windup"]) * CFG.enemy_windup_mult
				g.hurt = float(e.get("stun", 0.0)) > 0.0
			MobModel.animate(m, float(e["m3d_ph"]), spd if not e.has("hop") else 0.0, att, t + float(e.get("ph", 0.0)), bool(e.get("flying", false)))
			if e.has("sunk"):   # врыт в землю (EnemyHandle.sink)
				m.position.y -= float(e["sunk"])
		var spr: Sprite3D = e["spr"]
		var md := spr.modulate
		if md != e.get("m3d_mod", Color(-1, 0, 0)):   # цвет (вспышка от удара) — только когда поменялся
			e["m3d_mod"] = md
			_mob3d_tint(e, m, md, spr.shaded)
		if not hold.scale.is_equal_approx(spr.scale):
			hold.scale = spr.scale   # смерть, рывки и т. п. масштабируют спрайт

func _auto_ai(kind: String) -> String:
	match kind:
		"rat", "bat", "imp", "hound": return "swarm"
		"spider": return "leaper"
		"archer", "ghost", "fire_el": return "ranged"
		"cultist", "necro": return "caster"
		"ogre", "golem", "beetle": return "charger"
		"bloater": return "exploder"
		"guard": return "guard"
		"mimic": return "ambusher"
	return "melee"

func _flash_enemy(e: Dictionary) -> void:
	var spr: Sprite3D = e["spr"]
	spr.modulate = Color(1, 0.3, 0.3, (e["base_mod"] as Color).a)
	var tw := spr.create_tween()
	tw.tween_property(spr, "modulate", e["base_mod"], 0.15)

func _pool_hurts(c: Vector2i) -> bool:
	var pn := _liq(c)
	return pn == "лава" or pn == "кислота" or pn == "пустота"

func _in_water(c: Vector2i) -> bool:
	return pool_map.size() > 0 and _inb(c.x, c.y) and pool_map[_idx(c.x, c.y)] == 1 and not _pool_hurts(c)

func _alert(e: Dictionary) -> void:
	if bool(e["aggro"]) or timed.has("invis") or bool(e.get("dormant", false)):
		return
	e["aggro"] = true
	var en: Node3D = e["node"]
	Audio.play_of("enemy_alert", String(e["kind"]), en.global_position)
	_popup(en.global_position + Vector3(0, float(e["h"]) + 0.3, 0), "!", Color(1.0, 0.4, 0.2))
	if e.has("stroll"):
		return   # дневной слизень (12z2_day_slimes.gd) сам по себе, стаю рядом не поднимает
	for o: Dictionary in enemies:
		if not bool(o["aggro"]) and not o.has("calm"):
			var on: Node3D = o["node"]
			if on.global_position.distance_to(en.global_position) < CFG.alert_radius and not bool(o.get("dormant", false)):
				o["aggro"] = true

# насколько герой заметен: 1 — идёт в полный рост, меньше — крадётся
func _seen_k() -> float:
	return CFG.sneak_sight if sneaking else 1.0

func _noise_at(p: Vector3, radius: float) -> void:
	if sneaking and p.distance_to(player.global_position) < 3.0:
		radius *= CFG.sneak_noise
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if bool(e.get("dormant", false)):
			if bool(e.get("sleeper", false)) and en.global_position.distance_to(p) < radius * 0.6:
				_wake(e)
			continue
		if not bool(e["aggro"]) and en.global_position.distance_to(p) < radius and _los(en.global_position + Vector3(0, 0.6, 0), p):
			_alert(e)

# обычные удары подряд (11a4_moves.gd): замах не сбивают, ошеломление набирают медленнее
var _ans_soft := false
var _ans_hold := false   # только что вздрагивал: второй раз подряд не вздрогнет

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0, elem := "") -> void:
	if bool(e.get("under", false)):
		return   # под землёй не достать
	var dmg := base * (1.0 + dmg_bonus)
	if CFG.test_on and CFG.god_one_hit:
		dmg = maxf(dmg, float(e.get("hp", 1.0)) * 3.0 + 999.0)
	if bool(S.get("rage", false)):
		dmg *= 1.0 + (1.0 - player_hp / max_hp) * 0.8
	var is_crit := randf() < crit
	if is_crit:
		dmg *= CFG.hero_crit_damage
	Audio.play("crit" if is_crit else "hit", (e["node"] as Node3D).global_position)
	if bool(e.get("dormant", false)):
		dmg *= CFG.hero_sleep_damage   # удар по спящему
		_wake(e)
	elif not bool(e["aggro"]):
		dmg *= CFG.hero_sneak_damage
		_alert(e)
	# щитоносец: спереди почти неуязвим — заходи сбоку, бей пинком или стреляй в спину
	if String(e["ai"]) == "guard" and float(e.get("guard_down", 0.0)) <= 0.0:
		var face: Vector3 = e["face"]
		var hd := Vector3(dir.x, 0, dir.z).normalized()
		if face.dot(hd) < -0.3:
			dmg *= 0.12
			_burst((e["node"] as Node3D).global_position + Vector3(0, 1.0, 0) - hd * 0.4, Color(1.0, 0.9, 0.6), 6, 3.0)
	dmg *= 1.0 - float(e.get("arm", 0.0))
	dmg *= _prog_vs(e)
	dmg *= _gap_k(int(e.get("lvl", floor_level)), CFG.level_gap_dmg, true)
	if _flurry_on():
		dmg *= CFG.flurry_damage
	if float(e.get("stg_t", 0.0)) > 0.0:
		dmg *= CFG.stagger_damage
	if float(e.get("open_t", 0.0)) > 0.0:   # открыт после парирования: первый удар — самый больной
		e["open_t"] = 0.0
		dmg *= CFG.parry_riposte
		_popup((e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) + 0.5, 0), "ответный удар!", Color(1.0, 0.85, 0.35))
		_burst((e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) * 0.6, 0), Color(1.0, 0.85, 0.4), 16, 5.0)
		_hitstop(0.09)
		shake = maxf(shake, 0.25)
	e["hp"] = float(e["hp"]) - dmg
	_lab_note("hit", e, dmg)
	_stagger_add(e, dmg, (1.6 if stun > 0.3 else 1.0) * (1.5 if _flurry_on() else 1.0) * _ans_stagger())
	e["plate_t"] = CFG.plate_hp_time
	if e.has("brain"):
		(e["brain"] as EnemyBrain).on_hurt(EnemyHandle.new(self, e), dmg)
	var heavy := float(e.get("poise", 0.0)) >= 0.75 or String(e["kind"]) == "boss"
	# лёгкий удар не сбивает замах: замахнувшегося врага останавливают только тяжёлое оружие, пинок или оглушение
	var winding := (String(e["state"]) == "windup" or _ans_soft and String(e["state"]) in ["move", "leap", "charge"]) and stun <= 0.0 and (push < 9.0 or _ans_soft)
	# тяжёлое оружие, завершающий удар серии и удар в замедлении сбивают замах
	var breaker := CFG.heavy_breaks_windup and not heavy and (_flurry_on() if _ans_soft else push >= 8.0 or _flurry_on() or float(_weapon().get("dmg", 0.0)) >= 10.0)
	if winding and breaker:
		winding = false
		stun = maxf(stun, 0.35)
		_popup((e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) + 0.3, 0), "сбит!", Color(1.0, 0.85, 0.4))
	if winding:
		push *= 0.15
	e["vel"] = Vector3(dir.x, 0, dir.z).normalized() * push * (1.0 - float(e.get("poise", 0.0)) * 0.8)
	if stun > 0.0 and not heavy:
		e["stun"] = maxf(float(e["stun"]), stun)
		e["state"] = "chase"
	elif not winding and not heavy and not _ans_hold and CFG.hit_flinch > 0.0:
		e["stun"] = maxf(float(e["stun"]), CFG.hit_flinch)   # вздрогнул
	e["squash_t"] = 1.0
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
	_dmg_show(e, dmg, is_crit, elem)
	_burst(en.global_position + Vector3(0, float(e["h"]) * 0.5, 0), e["base_color"], 5)
	focus_enemy = e
	focus_t = 4.0

func _dmg_show(_e: Dictionary, _dmg: float, _is_crit: bool, _elem: String) -> void:
	pass   # → 13g_damage_numbers.gd

func _dmg_friend(_at: Vector3, _dmg: float) -> void:
	pass   # → 13g_damage_numbers.gd

func _ans_stagger() -> float:
	return 1.0   # → 11a4_moves.gd

func _ans_cone() -> float:
	return 0.4   # → 11a4_moves.gd

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	if e.has("brain"):
		(e["brain"] as EnemyBrain).on_death(EnemyHandle.new(self, e))
	var en: Node3D = e["node"]
	var pos := _ground(en.global_position)
	var lab := e.has("lab")   # вызван из пульта: без добычи, опыта и заданий
	_lab_note("kill", e)
	kills += 1
	Audio.play("kill", pos)
	if e.has("fboss"):
		_field_boss_down(e)
	if e.has("gboss"):
		call("_glade_boss_down", e)
	if e.has("find"):
		call("_find_enemy_down", e)
	if String(e["on_death"]) == "explode" and not bool(e.get("fell", false)):
		_explode(pos, String(e["name"]))
	var fell := bool(e.get("fell", false))
	var sleeps := not fell and e.get("m3d") is SleepRig      # лунатик не гибнет: нити рвутся, и он засыпает
	if not sleeps:
		_death_bits(pos, e)
	var g: int = int(e["gold"])
	if g > 0 and randf() < 0.75 and not fell:
		_drop_gold(pos, randi_range(g, g * 2 + floor_level))
	var roll := randf()
	if lab:
		pass
	elif roll < CFG.enemy_heal_drop + float(S.get("luck", 0.0)) * 0.3:
		_drop_item(pos, _make_heal())
	elif roll < CFG.enemy_heal_drop + 0.04 + float(S.get("luck", 0.0)) * 0.3:
		_drop_item(pos, _make_potion())
	# вещь с обычного врага (game_config «Добыча с врагов» → enemy_gear_drop); мелочь от разделившихся не считается
	if not lab and not fell and not bool(e.get("elite", false)) and not e.has("fboss") and not e.has("gboss") and String(e["kind"]) != "boss" and not e.has("small") and randf() < CFG.enemy_gear_drop:
		_drop_item(pos + Vector3(-0.4, 0, 0.3), _make_item(_random_slot(), CFG.enemy_gear_bonus))
	if String(e["ai"]) == "ranged" and randf() < 0.6 and not fell and not lab:
		_drop_item(pos + Vector3(0.3, 0, 0), _make_arrows(randi_range(2, 5)))
	if bool(S.get("whisper", false)):
		mana = minf(max_mana, mana + 6.0)
	var kind: String = e["kind"]
	if not lab:
		_quest_on_kill(kind)
		_mat_drop(kind, pos)
	if bool(e.get("key", false)):
		floor_key = true
		_say("Ключ от люка у тебя — спуск открыт", 3.0)
		_burst(pos + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.3), 20, 4.0)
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
	if String(e["on_death"]) == "spores" and not fell:
		_spore_cloud(pos, 2.6, false)
	if String(e["on_death"]) == "split" and not e.has("small"):
		for s in [-0.5, 0.5]:
			var ne: Dictionary = _spawn_enemy(pos + Vector3(s, 0, 0), kind)
			ne["small"] = true
			if lab:
				ne["lab"] = true
				ne["xp"] = 0
				ne["gold"] = 0
			ne["hp"] = float(ne["hp"]) * 0.35
			ne["aggro"] = true
			(ne["node"] as Node3D).scale = Vector3.ONE * 0.6
	if not lab:
		_gain_xp(int(round(float(e["xp"]) * _xp_mul(int(e.get("lvl", level))) * (1.0 + CFG.xp_mob_level * float(int(e.get("lvl", 1)) - 1)) * _prog_xp_mul() * _xp_foe_k(e))), "foe", String(e["name"]), not CFG.log_kills)
		_prog_kill(e)
	if is_same(focus_enemy, e):
		focus_enemy = {}
	enemies.remove_at(i)
	# тело отлетает по инерции удара и тает (или падает в пропасть)
	var spr: Sprite3D = e["spr"]
	var vel: Vector3 = e["vel"]
	if sleeps:
		_fall_asleep(e)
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
	if CFG.death_puff and not fell and not sleeps:
		_death_pop(e)
	tw.chain().tween_callback(en.queue_free)
	if kind != "rat" and kind != "bat" and kind != "spider":
		_hitstop(0.035)
	if kind == "boss":
		_on_boss_dead(pos)

# лунатик остаётся в мире сам по себе: опускается в траву, спит и пропадает, когда на него не смотрят
const SLEEPS := 14.0
func _fall_asleep(e: Dictionary) -> void:
	var en: Node3D = e["node"]
	var hold: Node3D = e["m3d_h"]
	var at := hold.global_transform
	en.remove_child(hold)
	en.get_parent().add_child(hold)
	at.origin.y = _ground(at.origin).y
	at.basis = at.basis.orthonormalized()
	hold.global_transform = at
	hold.show()
	en.hide()
	# ложится на левый бок вдоль своего +x; земля под ним бывает с уклоном
	var a := _ground(at.origin + at.basis.x * 0.7)
	var b := _ground(at.origin - at.basis.x * 0.7)
	var c := _ground(at.origin + at.basis.z * 0.4)
	var d := _ground(at.origin - at.basis.z * 0.4)
	var up := (c - d).cross(a - b).normalized()
	(e["m3d"] as SleepRig).asleep(up if up.y > 0.6 else Vector3.UP)
	Vanish.lie(hold, SLEEPS)
# кубики, на которые он рассыпается (если он рассыпается по-новому, 13f_strike_fx.gd, их нет)
func _death_bits(pos: Vector3, e: Dictionary) -> void:
	_burst(pos + Vector3(0, 0.6, 0), e["base_color"], 16, 5.0)

# побеждённый рассыпается в своём размере (13f_strike_fx.gd), а не сжимается
func _death_soft() -> bool:
	return false

# побеждённый на миг раздувается, съёживается и лопается облачком; сам узел живёт, сколько и жил, только не виден
const PUFF_AT := 0.2
var _puff_mesh: SphereMesh
func _death_pop(e: Dictionary) -> void:
	var en: Node3D = e["node"]
	var body: Node3D = e["m3d_h"] if is_instance_valid(e.get("m3d_h")) else e["spr"]
	var full := body.scale
	var h := float(e["h"]) * en.scale.y
	var up := float(e.get("y", 0.0)) + h * 0.5
	var col: Color = CFG.death_puff_color.lerp(e["base_color"], CFG.death_puff_tint)
	var tw := en.create_tween()
	tw.tween_property(body, "scale", full * 1.15, PUFF_AT * 0.4).set_ease(Tween.EASE_OUT)
	tw.tween_property(body, "scale", full * 0.45, PUFF_AT * 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		en.hide()
		_puff(en.global_position + Vector3(0, up, 0), h, col))

# облачко из круглых клубов: разлетаются, набухают и тают. h — рост того, кто лопнул
func _puff(at: Vector3, h: float, col: Color) -> void:
	if at.distance_squared_to(player.global_position) > 80.0 * 80.0:
		return
	if Vanish.on():
		_dust(at, h, col)
		return
	if _puff_mesh == null:
		_puff_mesh = SphereMesh.new()
		_puff_mesh.radius = 0.5
		_puff_mesh.height = 1.0
		_puff_mesh.radial_segments = 10
		_puff_mesh.rings = 5
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 1.0
		mat.emission_enabled = true   # своя подсветка: снизу и ночью облачко не чернеет
		mat.emission = Color(0.42, 0.41, 0.4)
		_puff_mesh.material = mat
	var k := clampf(h, 0.5, 5.0) * CFG.death_puff_size
	var p := CPUParticles3D.new()
	p.mesh = _puff_mesh
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = clampi(int(18.0 + h * 5.0), 18, 38)
	p.lifetime = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = k * 0.22
	p.direction = Vector3.UP
	p.spread = 110.0
	p.initial_velocity_min = k * 1.0
	p.initial_velocity_max = k * 2.4
	p.damping_min = k * 2.5
	p.damping_max = k * 4.0
	p.gravity = Vector3(0, 0.9, 0)
	p.scale_amount_min = k * 0.14
	p.scale_amount_max = k * 0.32
	var cv := Curve.new()
	cv.add_point(Vector2(0.0, 0.5))
	cv.add_point(Vector2(0.2, 1.0))
	cv.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = cv
	var gr := Gradient.new()
	gr.set_color(0, col)
	gr.set_color(1, col.darkened(0.14))
	p.color_initial_ramp = gr
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	world_root.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true

# пыль вместо облачка: прозрачные клубы расходятся, растут и тают
var _dust_mesh: QuadMesh
func _dust(at: Vector3, h: float, col: Color) -> void:
	if _dust_mesh == null:
		_dust_mesh = QuadMesh.new()
		_dust_mesh.material = _dust_mat()
	var k := clampf(h, 0.5, 5.0) * CFG.death_puff_size
	var p := CPUParticles3D.new()
	p.mesh = _dust_mesh
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = clampi(int(8.0 + h * 2.0), 8, 16)
	p.lifetime = 1.5
	p.lifetime_randomness = 0.35
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = k * 0.55
	p.direction = Vector3.UP
	p.spread = 95.0
	p.initial_velocity_min = k * 0.5
	p.initial_velocity_max = k * 1.5
	p.damping_min = k * 0.5
	p.damping_max = k * 0.9
	p.gravity = Vector3(0, 0.12, 0)
	p.scale_amount_min = k * 0.75
	p.scale_amount_max = k * 1.15
	var cv := Curve.new()      # только растёт
	cv.add_point(Vector2(0.0, 0.45))
	cv.add_point(Vector2(0.3, 0.8))
	cv.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = cv
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.12, 0.4, 1.0])
	gr.colors = PackedColorArray([Color(col, 0.0), Color(col, 0.26), Color(col, 0.16), Color(col, 0.0)])
	p.color_ramp = gr
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	world_root.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true

func _dust_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/soft_dust.gdshader")
	m.set_shader_parameter("smoke_t", _fire_pics.mips(_fire_def().smoke_tex, Color(1, 1, 1, 0)))
	return m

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
		_say("Хозяин повержен: %s!\nЛокация пройдена. Войди в портал — %s." % [_boss_name(String(biome["boss"])), "поднимешься наверх" if world_on else "вернёшься в таверну с победой"], 6.0)
		# портал — на полу, где упал хозяин: дно пещеры на десятки метров ниже нуля. Над ямой или водой — на ближайшей клетке пола
		var gate := pos
		var gc := _cell_of(pos)
		if not _walk(gc) or pool_map[_idx(gc.x, gc.y)] == 1:
			gate = _ground(_cc(_dry_near(gc)))
		var root := Node3D.new()
		root.position = gate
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
		interacts.append({"kind": "exit", "pos": gate + Vector3(0, 0.5, 0), "node": root})
	else:
		_say("Хозяин повержен: %s!\nЛюк вниз открыт. Не забудь реликвию." % _boss_name(String(biome["boss"])), 5.0)
		var hc := _cell_of(pos)
		if not _walk(hc):
			hc = _free_cell_near(hc)
		_spawn_hatch(hc)

# ближайшая клетка пола без воды и лавы
func _dry_near(c: Vector2i) -> Vector2i:
	for r in range(1, 9):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and _walk(q) and pool_map[_idx(q.x, q.y)] != 1:
					return q
	return _free_cell_near(c)

func _spore_cloud(pos: Vector3, rad: float, hurt_enemies: bool) -> void:
	_burst(pos + Vector3(0, 0.5, 0), Color(0.6, 0.9, 0.3), 22, 3.0)
	var pd := player.global_position - pos
	pd.y = 0.0
	if not hurt_enemies and pd.length() < rad:
		timed["poison"] = maxf(float(timed.get("poison", 0.0)), 4.0)
		last_hit_by = "ядовитые споры"
		_hurt_player(3.0 + float(floor_level), pos, {}, false)

const XP_FILE := "res://config/xp.tres"
var _xp_def: XpDef = null
var _xp_sum := {}   # строка журнала, в которую складывается одинаковое подряд: {kind, t, xp, names}

func _xpd() -> XpDef:
	if _xp_def == null:
		_xp_def = load(XP_FILE) as XpDef if ResourceLoader.exists(XP_FILE) else null
		if _xp_def == null:
			_xp_def = XpDef.new()
	return _xp_def

# за что опыт, словами: kind — поле с текстом в config/xp.tres
func _xp_why(kind: String, name_ := "") -> String:
	return String(_xpd().get(kind)).format({"name": name_}) if kind in _xpd() else ""

# «Доставлено: Мешок писем. Награда: …»
func _log_reward(kind: String, name_: String, what: String) -> void:
	var why := _xp_why(kind, name_) if _xpd().enabled else ""
	_log((why + ". " if why != "" else "") + "Награда: " + what, Color(1.0, 0.85, 0.3))

func _xp_log(amount: int, kind: String, name_: String) -> void:
	var d := _xpd()
	if not d.enabled or _xp_why(kind) == "":
		return
	var key := "xp:" + kind
	if _xp_sum.get("key", "") != key or _t - float(_xp_sum["t"]) > d.sum_time or hud_ui == null or hud_ui.log_last_key() != key:
		_xp_sum = {"key": key, "xp": 0, "names": {}}
	_xp_sum["t"] = _t
	_xp_sum["xp"] = int(_xp_sum["xp"]) + amount
	var ns: Dictionary = _xp_sum["names"]
	ns[name_] = int(ns.get(name_, 0)) + 1
	var parts: Array[String] = []
	var more := 0
	for n: String in ns:
		if parts.size() < d.names:
			parts.append(n + (" ×%d" % ns[n] if int(ns[n]) > 1 else ""))
		else:
			more += int(ns[n])
	var why := _xp_why(kind, ", ".join(PackedStringArray(parts)) + (" и ещё %d" % more if more > 0 else ""))
	# выше последнего уровня опыта уже нет, а кто побеждён — видно
	_log(d.line.format({"why": why, "xp": _xp_sum["xp"]}) if int(_xp_sum["xp"]) > 0 else why, Color(0.75, 0.9, 0.7), key)

# опыт герою. kind, name_ — за что (config/xp.tres); told — о награде уже сказано своей строкой, в журнал не писать
func _gain_xp(amount: int, kind := "", name_ := "", told := false) -> void:
	if level >= CFG.level_cap:
		if kind == "foe" and not told:
			_xp_log(0, kind, name_)
		return
	amount = _xp_worth(kind, amount)
	if (amount > 0 or kind == "foe" and _purpose_on()) and not told:
		_xp_log(amount, kind, name_)
	xp += amount
	var need := _xp_need()
	while xp >= need and level < CFG.level_cap:
		xp -= need
		level += 1
		_prog_level_up()
		_recalc()
		player_hp = minf(max_hp, player_hp + max_hp * CFG.level_up_heal)
		mana = max_mana
		var why := _xp_why(kind, name_)
		_say("%s\n+5 HP, +3 MP, +0.5 к урону" % (_xpd().level_up.format({"level": level, "why": why}) if why != "" else "Новый уровень: %d" % level), 3.0)
		Audio.play("level_up")
		relic_flash = 0.6
		need = _xp_need()

func _xp_need() -> int:
	return CFG.xp_base + int(round(CFG.xp_step * pow(float(level), CFG.xp_pow)))

func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	if not _live():
		return
	if dodge_t > 0.0 and dodge_age <= CFG.dodge_iframes:
		# в рывке неуязвим; увернулся в последний миг от удара врага — шквал
		if not src.is_empty() and CFG.perfect_window > 0.0 and dodge_age <= CFG.perfect_window and not _flurry_on():
			_flurry_start(src)
		return
	if blockable and not src.is_empty() and _parry_now(from_pos):
		_parry(src, from_pos)
		return
	if iframes > 0.0:
		return
	amount *= float(call("_car_armor"))   # за рулём часть урона берёт кузов
	var thorns := float(S.get("thorns", 0.0)) + _lt_fx("thorns")
	if not src.is_empty() and thorns > 0.0:
		src["hp"] = float(src["hp"]) - thorns * _power()
		_flash_enemy(src)
	if bool(S.get("spirit", false)) and spirit_t <= 0.0:
		spirit_t = 12.0
		_popup(player.global_position + _look_flat() * 1.2 + Vector3(0, 0.8, 0), "дух-хранитель", Color(0.9, 0.95, 1.0))
		_burst(player.global_position + Vector3(0, 0.6, 0), Color(0.9, 0.95, 1.0), 12, 3.0)
		iframes = 0.4
		return
	var sh := _shield()
	if blockable and not src.is_empty():
		call("_cue_missed")
	if blockable and blocking and not sh.is_empty():
		var to_src := from_pos - player.global_position
		to_src.y = 0.0
		var look := _look_flat()
		if look.dot(to_src.normalized()) >= cos(deg_to_rad(float(sh["angle"]) * 0.5)):
			var cost := amount * CFG.block_cost * float(sh["smult"])
			if stamina >= cost:
				stamina -= cost
				amount *= 1.0 - float(sh["block"])
				_burst(player.global_position + look * 0.9 + Vector3(0, 0.6, 0), Color(0.9, 0.8, 0.5), 5, 3.0)
				shake = maxf(shake, 0.12)
				knock += -to_src.normalized() * 2.5
				block_vis = 1.0
				Audio.play("block", player.global_position)
				if amount < 0.5:
					_popup(player.global_position + look * 1.2 + Vector3(0, 0.8, 0), "блок", Color(0.8, 0.8, 0.8))
					return
			else:
				stamina = 0.0
				guard_break = CFG.guard_break_time
				blocking = false
				amount *= 0.7
				_say("Щит пробит!", 1.2)
	# броня считается против уровня врага: вещи своего уровня режут урон одинаково на 5-м и на 90-м
	var alv := int(src.get("lvl", floor_level)) if not src.is_empty() else floor_level
	var ak := CFG.armor_k * (1.0 + CFG.armor_k_per_level * float(maxi(0, alv - 1)))
	var dmg := amount * ak / (ak + armor)
	dmg *= _gap_k(alv, CFG.level_gap_hurt, false)
	if timed.has("berserk"):
		dmg *= 1.5
	dmg *= _prog_hurt_mul()   # умение «стойкость» (12d_skills.gd)
	_lab_note("hurt", src, dmg)
	# бессмертие (тест): удар прошёл как обычно — блок, парирование, уворот и отброс работают, — но здоровье цело
	if not (CFG.test_on and CFG.god_immortal):
		player_hp -= dmg
	if CFG.log_damage:
		var who := String(src.get("name", last_hit_by)) if not src.is_empty() else last_hit_by
		if who == "":
			who = "что-то"
		_log_sum("hurt:" + who, dmg, who.left(1).to_upper() + who.substr(1) + ": −%d HP", Color(1.0, 0.55, 0.5))
	iframes = CFG.hurt_iframes
	hurt_flash = 0.6
	shake = maxf(shake, 0.3)
	Audio.play("hurt", player.global_position)
	Audio.voice("hurt", player.global_position, player_hp <= 0.0)
	var kb := player.global_position - from_pos
	kb.y = 0.0
	knock += kb.normalized() * CFG.hurt_knock
	if player_hp <= 0.0:
		if int(S.get("revive", 0)) > 0:
			S["revive"] = int(S["revive"]) - 1
			player_hp = max_hp * 0.5
			iframes = 2.0
			_say("Второе сердце забилось!", 2.5)
			_burst(player.global_position, Color(1.0, 0.3, 0.4), 30, 6.0)
			return
		player_hp = 0.0
		Audio.play("death")
		_end_run(false)

func _e_climb(e: Dictionary) -> float:
	return 99.0 if bool(e["flying"]) else float(e["climb"])

# сдвиг врага с учётом стен, высот и лестниц
func _emove(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	if e.has("night") or e.has("stroll"):
		mv = _night_step(e, pos, mv)   # ночные твари не входят в круг огня и в деревни
	if bool(e.get("under", false)):
		# под землёй камни и уступы не мешают, мешает только вода
		var uc := _cell_of(pos + mv)
		return pos + mv if _inb(uc.x, uc.y) and pool_map[_idx(uc.x, uc.y)] == 0 else pos
	return _round_rock(e, pos, _estep(e, pos, mv), mv)

const ROCK_SEE := 0.35      # м: на столько вперёд враг видит камень
const ROCK_TIRED := 4.0     # с: столько топчется у камня на месте, потом протискивается, а не стоит вечно

# камень на пути: обходит боком и держится выбранной стороны, пока путь прямо не откроется
func _round_rock(e: Dictionary, pos: Vector3, np: Vector3, mv: Vector3) -> Vector3:
	var len := Vector2(mv.x, mv.z).length()
	if not surface or len < 0.00001 or float(e.get("rock_go", 0.0)) > _t or e.has("sky"):
		return np
	var r := float(e["rad"]) * 0.8
	if float(e.get("rock_way", 0.0)) > _t and bool(e["aggro"]) and not bool(e.get("nudged", false)) and (e["vel"] as Vector3).length_squared() < 1.0 \
			and mv.dot(player.global_position - pos) > 0.0:      # сбоку не обойти: идёт к герою по карте, где камни уже отмечены
		var pd := _path_dir(pos)
		if pd != Vector3.ZERO:
			mv = pd * len
			np = _estep(e, pos, mv)
	var fwd := Vector3(mv.x, 0.0, mv.z) / len
	var see := maxf(ROCK_SEE, len)
	if not _in_rock(pos + fwd * see, r) and (np == pos or not _in_rock(np, r)):
		return np
	if _in_rock(pos, r):      # уже в камне: появился в нём или его туда втолкнули — выходит к ближайшему свободному месту
		if not e.has("rock_out") or (e["rock_out"] as Vector3).distance_squared_to(pos) < 0.02 or (e["rock_out"] as Vector3).distance_squared_to(pos) > 40.0:
			e["rock_out"] = _rock_exit(pos, r)
		var to: Vector3 = (e["rock_out"] as Vector3) - pos
		to.y = 0.0
		return pos + to.limit_length(len)
	e.erase("rock_out")
	if bool(e.get("nudged", false)) or (e["vel"] as Vector3).length_squared() > 1.0:      # толкнули: сам он никуда не шёл
		return pos if _in_rock(np, r) else np
	# топчется на месте
	if not e.has("rock_at") or (e["rock_at"] as Vector3).distance_squared_to(pos) > 4.0 or _t - float(e["rock_last"]) > 2.0:
		e["rock_at"] = pos
		e["rock_t"] = _t
	e["rock_last"] = _t
	if _t - float(e["rock_t"]) > 0.8:
		e["rock_way"] = _t + 3.0
	if _t - float(e["rock_t"]) > ROCK_TIRED:
		e.erase("rock_at")
		e["rock_go"] = _t + 1.5
		return np
	var side := float(e.get("rock_side", 0.0))
	if side == 0.0 or float(e.get("rock_hold", 0.0)) < _t:
		side = 0.0
		for a: float in [0.5, 1.0, 1.5]:      # с какой стороны камень кончается раньше
			var left := not _in_rock(pos + fwd.rotated(Vector3.UP, a) * 1.2, r)
			if left != not _in_rock(pos + fwd.rotated(Vector3.UP, -a) * 1.2, r):
				side = 1.0 if left else -1.0
				break
		if side == 0.0:
			side = 1.0 if randf() < 0.5 else -1.0
	e["rock_hold"] = _t + 3.0
	for s: float in [side, -side]:
		for a: float in [0.4, 0.8, 1.2, 1.6, 2.0, 2.5]:
			var v := fwd.rotated(Vector3.UP, a * s)
			if _in_rock(pos + v * see, r):
				continue
			var q := _estep(e, pos, v * len)
			if (q - pos).length_squared() > len * len * 0.1 and not _in_rock(q, r):
				e["rock_side"] = s
				return q
	return pos

func _rock_exit(pos: Vector3, r: float) -> Vector3:
	for far: float in [0.5, 1.0, 1.6, 2.4, 3.5, 5.0]:
		for i in 10:
			var q := pos + Vector3(far, 0, 0).rotated(Vector3.UP, TAU * i / 10.0)
			if _free_at(q, 0.2) and not nomob_cells.has(_cell_of(q)) and not _in_rock(Vector3(q.x, _surf_raw(q.x, q.z), q.z), r):
				return q
	return pos + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 3.0

# шаг по карте клеток: стены, обрывы, лестницы
func _estep(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	if bool(e["flying"]):
		return _slide(pos, mv, float(e["rad"]))
	var drop := 99.0 if float(e.get("kicked", 0.0)) > 0.0 else 4.6
	var np := _slide(pos, mv, float(e["rad"]), _e_climb(e), drop)
	if np == pos and mv.length_squared() > 0.0000001 and _walk(_cell_of(pos)) and not _free_at_h(pos, float(e["rad"]), _cell_of(pos), _e_climb(e), drop):
		# боком уже висит над обрывом или в скале: любой шаг был запрещён, и он замирал насовсем. Отходит к середине своей клетки
		var mid := _cc(_cell_of(pos))
		return pos.move_toward(Vector3(mid.x, pos.y, mid.z), mv.length())
	return np

# сколько врагов сейчас «в атаке» рядом с героем (не больше N одновременно — остальные кружат и ждут)
func _attackers() -> int:
	var n := 0
	for o: Dictionary in enemies:
		var st: String = o["state"]
		if st == "windup" or st == "charge" or st == "leap" or bool(o.get("token", false)):
			n += 1
	return n

# ───── ПОДПИСИ НАД ВРАГАМИ: имя и уровень, полоска здоровья после удара ─────
# Всё — в узле «Plate» над головой врага (Label3D + полоска с шейдером, всегда лицом к камере).

var _plate_shader: Shader

# плашка над врагом (всегда лицом к камере, один размер на экране): имя, ниже уровень, ниже полоска здоровья
const PLATE_PX := 0.0016    # размер «пикселя» плашки на расстоянии 1 м
const BAR_W := 84.0         # полоска, пиксели экрана
const BAR_H := 8.0

func _plate_make(e: Dictionary) -> void:
	if not CFG.enemy_plates:
		return
	var root: Node3D = e["node"]
	var top := float(e["h"]) + 0.25
	if _plate_shader == null:
		_plate_shader = Shader.new()
		_plate_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_test_disabled;
instance uniform float frac = 1.0;
uniform float px = 0.0016;
uniform float bar_h = 11.0;
void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float s = max(0.1, -c.z) * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);   // 1 = пиксель экрана
	VERTEX.y += bar_h * 0.5;
	MODELVIEW_MATRIX = mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), c);
}
void fragment() {
	bool edge = UV.x < 0.015 || UV.x > 0.985 || UV.y < 0.15 || UV.y > 0.85;
	ALBEDO = edge ? vec3(0.0) : (UV.x < frac ? vec3(0.85, 0.12, 0.1) : vec3(0.32, 0.28, 0.28));
}
"""
	var bar := MeshInstance3D.new()
	bar.name = "HpBar"
	bar.layers = LAYER_MARKS
	var q := QuadMesh.new()
	q.size = Vector2(BAR_W, BAR_H)
	bar.mesh = q
	var m := ShaderMaterial.new()
	m.shader = _plate_shader
	m.set_shader_parameter("px", PLATE_PX)
	m.set_shader_parameter("bar_h", BAR_H)
	m.render_priority = WorldText.TEXT
	bar.material_override = m
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	bar.position.y = top
	bar.visible = false
	root.add_child(bar)
	var lab := Label3D.new()
	lab.name = "Plate"
	lab.layers = LAYER_MARKS
	lab.text = "%s\nур. %d" % [String(e["name"]), int(e.get("lvl", 1))]
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.font_size = 26
	lab.outline_size = 8
	lab.line_spacing = -4.0
	lab.fixed_size = true        # один размер на экране, близко и далеко
	lab.no_depth_test = true
	lab.pixel_size = PLATE_PX
	lab.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lab.offset = Vector2(0, BAR_H + 4.0)   # над полоской
	lab.modulate = Color(1.0, 0.92, 0.8) if not String(e["name"]).begins_with("Элитный") else Color(1.0, 0.75, 0.3)
	lab.position.y = top
	lab.visible = false
	WorldText.on_top(lab)
	root.add_child(lab)
	e["plate"] = lab
	e["hpbar"] = bar

func _plate_update(e: Dictionary, pp: Vector3, delta: float) -> void:
	if not e.has("plate"):
		return
	var lab: Label3D = e["plate"]
	var bar: MeshInstance3D = e["hpbar"]
	if not is_instance_valid(lab):
		return
	if float(e.get("plate_k", 1.0)) != plate_k:
		e["plate_k"] = plate_k
		lab.pixel_size = PLATE_PX * plate_k
		(bar.material_override as ShaderMaterial).set_shader_parameter("px", PLATE_PX * plate_k)
	var d2 := (e["node"] as Node3D).global_position.distance_squared_to(pp)
	var near := d2 < CFG.plate_distance * CFG.plate_distance and not bool(e.get("dormant", false)) and not bool(e.get("under", false)) \
			and not (e.has("hush") and float(e["hp"]) >= float(e["max_hp"]))
	var t := float(e.get("plate_t", 0.0))
	if t > 0.0:
		e["plate_t"] = t - delta
	# имя: у захваченной цели, после удара или у всех рядом — выбирает plate_names; кого показать, решает _plates_layout
	var target := CFG.plate_target and not lock_e.is_empty() and is_same(lock_e, e)
	var named := near and (target or CFG.plate_names == 1 or (CFG.plate_names == 0 and t > 0.0))
	if near and String(e.get("plate_n", "")) != String(e["name"]):
		e["plate_n"] = String(e["name"])   # имя меняется после появления (элитный, страж ключа)
		lab.text = "%s\nур. %d" % [String(e["name"]), int(e.get("lvl", 1))]
		var elite := String(e["name"]).contains(":") or String(e["name"]).begins_with("★")
		lab.modulate = Color(1.0, 0.75, 0.3) if elite else Color(1.0, 0.92, 0.8)
		if world_on and _wdef().plate_level_colors:
			lab.modulate = _lvl_color(int(e.get("lvl", level)))
		e["plate_hl"] = _might()
	elif near and world_on and int(e.get("plate_hl", -1)) != _might() and _wdef().plate_level_colors:
		e["plate_hl"] = _might()   # герой вырос — цвет врага пересчитать
		lab.modulate = _lvl_color(int(e.get("lvl", level)))
	var hurt := float(e["hp"]) < float(e["max_hp"]) - 0.01
	bar.visible = near and (CFG.plate_hp_always or t > 0.0 or hurt)
	if bar.visible:
		var fr := clampf(float(e["hp"]) / maxf(1.0, float(e["max_hp"])), 0.0, 1.0)
		if fr != float(e.get("plate_fr", -1.0)):
			e["plate_fr"] = fr
			bar.set_instance_shader_parameter("frac", fr)
	if named or bar.visible:
		# порядок: цель, потом свежий удар, потом ближние (у кого имя уже видно — небольшая фора, чтобы не мигало)
		var pr := 1000.0 if target else (500.0 + t if t > 0.0 else -sqrt(d2) + (1.5 if lab.visible else 0.0))
		_plate_want.append([pr, e, named])
	if not named:
		lab.visible = false

var _plate_want: Array = []   # [важность, враг, положено ли имя]: у кого в этом кадре есть что показать

# подписи не лезут друг на друга: сначала самые важные; кому не хватило места — только полоска, не влезла и она — ничего
func _plates_layout() -> void:
	if _plate_want.is_empty():
		return
	var want := _plate_want
	_plate_want = []
	var cam3 := get_viewport().get_camera_3d()
	if cam3 == null:
		return
	want.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	# пикселей экрана в одном пикселе шрифта; полоска рисуется прямо в пикселях экрана
	var px := PLATE_PX * plate_k * get_viewport().get_visible_rect().size.y * 0.5 / tan(deg_to_rad(cam3.fov) * 0.5)
	var screen := get_viewport().get_visible_rect().grow(80.0)
	var taken: Array[Rect2] = []
	var names := 0
	for w: Array in want:
		var e: Dictionary = w[1]
		if not is_instance_valid(e["plate"]):
			continue
		var lab: Label3D = e["plate"]
		var bar: MeshInstance3D = e["hpbar"]
		var at := lab.global_position
		if cam3.is_position_behind(at):
			lab.visible = false
			bar.visible = false
			continue
		var c := cam3.unproject_position(at)
		if not screen.has_point(c):
			lab.visible = false   # за краем экрана: место и счёт имён не занимает
			bar.visible = false
			continue
		var show_name := bool(w[2]) and (CFG.plate_max == 0 or names < CFG.plate_max)
		if show_name:
			if String(e.get("plate_wt", "")) != lab.text:
				e["plate_wt"] = lab.text
				e["plate_sz"] = ThemeDB.fallback_font.get_multiline_string_size(lab.text, HORIZONTAL_ALIGNMENT_CENTER, -1, lab.font_size)
			var sz: Vector2 = e["plate_sz"]
			sz = Vector2(maxf(sz.x * px, BAR_W), (sz.y + BAR_H + 4.0) * px)
			show_name = _plate_take(taken, Rect2(c.x - sz.x * 0.5, c.y - sz.y, sz.x, sz.y))
		if show_name:
			names += 1
		elif bar.visible:
			bar.visible = _plate_take(taken, Rect2(c.x - BAR_W * 0.5, c.y - BAR_H, BAR_W, BAR_H))
		lab.visible = show_name

# занять место на экране; false — там уже чья-то подпись
func _plate_take(taken: Array[Rect2], rect: Rect2) -> bool:
	for o: Rect2 in taken:
		if o.grow(4.0).intersects(rect):
			return false
	taken.append(rect)
	return true

const FAR_SKIP := 70.0   # м: дальше враги спят и не рисуются (на поверхности их сотни)
var _att_prev := 0
var _crowd: Array = []      # враги рядом с героем в этом кадре: их расталкивает _crowd_push()
var _shoot_prev := 0

func _update_enemies(delta: float) -> void:
	var pp := player.global_position
	var pfeet := pp.y - 0.9
	var invis := timed.has("invis") or (CFG.test_on and CFG.god_unseen)
	var max_tokens := CFG.max_attackers + (1 if floor_level >= 6 else 0)
	# атакующие и стрелки — по прошлому кадру (считаются в цикле ниже только у неспящих: спящие далеко и стоят)
	var tokens := _att_prev
	shooters_now = _shoot_prev
	var att_n := 0
	var shoot_n := 0
	_crowd.clear()
	for i in range(enemies.size() - 1, -1, -1):
		if i >= enemies.size() or scr == "end":   # герой погиб посреди цикла — список врагов уже очищен
			break
		var e: Dictionary = enemies[i]
		var zz := int(e.get("zz", 0))
		if zz > 0:
			e["zz"] = zz - 1   # спит: далёкий, проверим через несколько кадров
			continue
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			enemies.remove_at(i)
			continue
		# далеко (за туманом) и без горения/яда: не рисуем и не считаем совсем
		var far2 := en.global_position.distance_squared_to(pp)
		if far2 > FAR_SKIP * FAR_SKIP and far2 > pow(float(e.get("see", 0.0)), 2.0) and float(e["burn_t"]) <= 0.0 and float(e["poison_t"]) <= 0.0 and float(e["hp"]) > 0.0:
			if en.visible:
				en.visible = false
			e["zz"] = 8 + (i % 5)
			continue
		var st0: String = e["state"]
		if st0 == "windup" or st0 == "charge" or st0 == "leap" or bool(e.get("token", false)):
			att_n += 1
		if st0 == "windup" and (String(e["ai"]) == "ranged" or String(e["ai"]) == "caster"):
			shoot_n += 1
		if not en.visible:
			en.visible = true
		_plate_update(e, pp, delta)
		if float(e["burn_t"]) > 0.0:
			e["burn_t"] = float(e["burn_t"]) - delta
			e["burn_tick"] = float(e["burn_tick"]) - delta
			if float(e["burn_tick"]) <= 0.0:
				e["burn_tick"] = 0.5
				e["hp"] = float(e["hp"]) - 1.5 * _power()
				if Vanish.on():
					for sp in 3:
						_spark_up(en.global_position + Vector3(randf_range(-0.3, 0.3), 0.6, randf_range(-0.3, 0.3)), Color(1.0, 0.5, 0.1))
				else:
					_burst(en.global_position + Vector3(0, 0.6, 0), Color(1.0, 0.5, 0.1), 2, 2.0)
		if float(e["poison_t"]) > 0.0:
			e["poison_t"] = float(e["poison_t"]) - delta
			if fmod(float(e["poison_t"]), 0.7) < delta:
				e["hp"] = float(e["hp"]) - 1.2 * _power()
				_burst(en.global_position + Vector3(0, 0.6, 0), Color(0.4, 1.0, 0.2), 2, 1.5)
		e["slow_t"] = maxf(0.0, float(e["slow_t"]) - delta)
		e["skill_cd"] = float(e["skill_cd"]) - delta
		e["orb_cd"] = maxf(0.0, float(e["orb_cd"]) - delta)
		e["dodge_cd"] = float(e["dodge_cd"]) - delta
		_stagger_tick(e, delta)
		if float(e["hp"]) <= 0.0 and e.has("lab_dummy") and not bool(e.get("fell", false)):
			e["hp"] = e["max_hp"]   # манекен не умирает
		if float(e["hp"]) <= 0.0:
			_kill_enemy(i)
			continue
		var pos := en.global_position
		var to_p := pp - pos
		to_p.y = 0.0
		var dist := to_p.length()
		if e.has("hop"):
			_hop_tick(e, delta, dist)
		if float(e.get("hop_y", 0.0)) <= 0.0 and (dist > 45.0 or (dist > 28.0 and not bool(e["aggro"]) and not e.has("watch") and not e.has("beast") and not e.has("escort") and not e.has("stroll") and not e.has("prowl") and not e.has("nt_go"))):
			# далёкие спокойные стоят на месте; без горения/яда — проверяем их раз в несколько кадров
			if not bool(e["aggro"]) and float(e["burn_t"]) <= 0.0 and float(e["poison_t"]) <= 0.0:
				e["zz"] = 2 + (i % 3)
			continue
		var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD
		var rad: float = e["rad"]
		var kind: String = e["kind"]
		var flyer: bool = e["flying"]
		var sl := 0.5 if float(e["slow_t"]) > 0.0 else 1.0
		sl *= 1.0 - float(S.get("eslow", 0.0))
		if timed.has("slowtime"):
			sl *= 0.5
		if webs.has(_cell_of(pos)) and kind != "spider":
			sl *= 0.5
		var v: Vector3 = e["vel"]
		e["kicked"] = maxf(0.0, float(e.get("kicked", 0.0)) - delta)
		# спящие и засады: ждут, пока не разбудят
		if not bool(e.get("under", false)):
			_crowd.append(e)
		if bool(e.get("dormant", false)):
			if float(e["hp"]) < float(e["max_hp"]) or (dist < float(e.get("wake_r", 0.0)) and not invis):
				_wake(e)
			else:
				_ground_enemy(e, en, pos, delta)
				continue
		if v.length_squared() > 0.01:
			var want := pos + v * delta
			var np := _emove(e, pos, v * delta)
			var fast := v.length() > 4.5 and (float(e["kicked"]) > 0.0 or float(e.get("hp", 1.0)) <= 0.0)
			if fast and not flyer and _tile(_cell_of(want + v.normalized() * rad)) == CHASM:
				e["fell"] = true
				e["hp"] = 0.0
				_popup(pos + Vector3(0, 1.4, 0), "в пропасть!", Color(1.0, 0.8, 0.4))
			elif fast and Vector2(np.x - want.x, np.z - want.z).length() > v.length() * delta * 0.5 and float(e.get("slam_cd", 0.0)) <= 0.0:
				# удар о стену
				e["slam_cd"] = 0.5
				e["hp"] = float(e["hp"]) - (6.0 + v.length()) * _power()
				e["stun"] = maxf(float(e["stun"]), 1.1)
				_burst(np + Vector3(0, 0.8, 0) + v.normalized() * rad, Color(0.6, 0.55, 0.5), 12, 4.0)
				_popup(np + Vector3(0, 1.5, 0), "БАМ!", Color(1.0, 0.6, 0.3))
				shake = maxf(shake, 0.25)
				_flash_enemy(e)
				v = Vector3.ZERO
				if String(e["ai"]) == "guard":
					e["guard_down"] = 2.0
			pos = np
			e["vel"] = v.move_toward(Vector3.ZERO, 18.0 * delta)
		e["slam_cd"] = maxf(0.0, float(e.get("slam_cd", 0.0)) - delta)
		e["guard_down"] = maxf(0.0, float(e.get("guard_down", 0.0)) - delta)
		var ecell := _cell_of(pos)
		if not flyer:
			if _tile(ecell) == CHASM and not bool(e.get("fell", false)):
				e["fell"] = true
				e["hp"] = 0.0
			elif pool_map.size() > 0 and _inb(ecell.x, ecell.y) and pool_map[_idx(ecell.x, ecell.y)] == 1:
				if _pool_hurts(ecell):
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
			spr.rotation.z = sin(_ts * 20.0) * 0.15
			if String(e["state"]) != "chase":
				e["state"] = "chase"
				e["token"] = false
				if not e.has("sky"):
					e["heavy"] = false
					e["pending_leap"] = false      # сбили замах: иначе следующий обычный замах станет прыжком
					e["pending_charge"] = false
			en.global_position = Vector3(pos.x, en.global_position.y, pos.z)
			_ground_enemy(e, en, en.global_position, delta)
			continue
		spr.rotation.z = 0.0
		if invis and bool(e["aggro"]):
			e["aggro"] = false
		if not bool(e["aggro"]) and not e.has("sky") and not String(e["state"]) in ["idle", "chase"]:
			# потерял героя посреди прыжка или замаха: без этого он так и ходил по воздуху и держал чужую очередь бить
			e["state"] = "chase"
			e["lift"] = 0.0
			e["heavy"] = false
			e["pending_leap"] = false
			e["pending_charge"] = false
			spr.scale = Vector3.ONE
			spr.modulate = e["base_mod"]
		if not bool(e["aggro"]):
			e["token"] = false
		e["think"] = float(e["think"]) - delta
		if lab_still or e.has("lab_dummy"):
			if String(e["state"]) != "chase" and String(e["state"]) != "idle":
				e["state"] = "chase"
				e["token"] = false
				spr.scale = Vector3.ONE
				spr.modulate = e["base_mod"]
		elif not bool(e["aggro"]) and e.has("watch"):
			pos = _watch_tick(e, pos, delta * sl)   # наблюдатель ходит дозором (12e2_captured.gd)
			en.global_position = Vector3(pos.x, en.global_position.y, pos.z)
		elif not bool(e["aggro"]):
			if float(e["think"]) <= 0.0 and not invis:
				e["think"] = 0.35
				if dist < float(e["sight"]) * CFG.enemy_sight_mult * _seen_k() * _night_seen_k(e) * (0.12 if e.has("calm") else 1.0) * _lure_k(e) and _los(pos + Vector3(0, 1, 0), pp):
					var sneaky := dist > 5.0 and not e.has("roam") and _look_flat().dot(-dir) < 0.0
					if not sneaky or dist < 7.0 * _seen_k():
						_alert(e)
			e["wander_t"] = float(e["wander_t"]) - delta
			var lead: Variant = (e["escort"] as Dictionary).get("node") if e.has("escort") else null   # страж при дозорном (12e3_tower_path.gd): держится рядом с ним
			if is_instance_valid(lead):
				e["home"] = (lead as Node3D).global_position
				e["wander_t"] = minf(float(e["wander_t"]), 0.8)
			if float(e["wander_t"]) <= 0.0:
				e["wander_t"] = randf_range(2.0, 5.0)
				var h: Vector3 = e["home"]
				e["wander"] = h + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
			var wt: Vector3 = e["wander"]
			var wd := wt - pos
			wd.y = 0.0
			if wd.length() > 0.3:
				pos = _emove(e, pos, wd.normalized() * float(e["speed"]) * float(e.get("pace", 0.35 if lead == null else 0.5)) * float(e.get("hop_v", 1.0)) * delta)
			en.global_position = Vector3(pos.x, en.global_position.y, pos.z)
		else:
			var leash := float(e.get("leash", CFG.aggro_leash))
			if dist > leash or (sneaking and CFG.sneak_escape and dist > maxf(6.0, leash * _seen_k()) \
					and float(e["think"]) <= 0.0 and not _los(pos + Vector3(0, 1, 0), pp)):
				e["aggro"] = false
			if float(e["think"]) <= 0.0:
				e["think"] = 0.3
				# жетон атаки: ближний бой — не больше max_tokens врагов одновременно
				if not bool(e.get("token", false)) and tokens < max_tokens and dist < 6.0:
					e["token"] = true
					tokens += 1
				elif bool(e.get("token", false)) and dist > 9.0:
					e["token"] = false
					tokens -= 1
				if not doors.is_empty() and not flyer and bool(e["opens_doors"]):
					for dn: Vector2i in N4:
						var dc := ecell + dn
						if doors.has(dc) and not bool((doors[dc] as Dictionary)["open"]) and dist < 18.0:
							_open_door(doors[dc], false, bool(e["smashes_doors"]))
							break
			en.global_position = Vector3(pos.x, en.global_position.y, pos.z)
			_enemy_ai(e, en, pos, dir, dist, delta * sl)
			pos = en.global_position
		# не налезать друг на друга: сдвиг посчитан в конце прошлого кадра (_crowd_push)
		var push: Vector2 = e.get("push", Vector2.ZERO)
		if push != Vector2.ZERO:
			e["push"] = Vector2.ZERO
			var was := pos
			e["nudged"] = true
			pos = _emove(e, pos, Vector3(push.x, 0, push.y))
			e["nudged"] = false
			# упёрся в камень или обрыв — пусть подвинется сосед
			e["pin"] = 20 if Vector2(pos.x - was.x, pos.z - was.z).length_squared() < push.length_squared() * 0.25 else maxi(0, int(e.get("pin", 0)) - 1)
		# и на героя
		var dp := pos - pp
		dp.y = 0.0
		if dp.length() < rad + 0.35 and dp.length() > 0.001 and absf(en.global_position.y - pfeet) < 1.5:
			e["nudged"] = true
			pos = _emove(e, pos, dp.normalized() * (rad + 0.35 - dp.length()))
			e["nudged"] = false
		en.global_position = Vector3(pos.x, en.global_position.y, pos.z)
		_ground_enemy(e, en, en.global_position, delta)
		if e.has("hop"):
			var hs := float(e["hop_s"])   # вытянут в полёте, сплющен на земле
			spr.scale = Vector3(1.0 - hs * 0.5, 1.0 + hs, 1.0 - hs * 0.5) * (spr.scale.y if String(e["state"]) == "windup" else 1.0)
			spr.position.y = float(e["spr_y"]) + float(e.get("lift", 0.0))
		elif kind == "slime":
			var sq := absf(sin(_ts * 4.0 + float(e["ph"])))
			spr.scale = Vector3(1.0 + (1.0 - sq) * 0.15, 0.85 + sq * 0.15, 1.0)
			spr.position.y = float(e["spr_y"]) + float(e.get("lift", 0.0))
		elif bool(e["aggro"]) and String(e["state"]) == "chase":
			spr.position.y = float(e["spr_y"]) + float(e.get("lift", 0.0)) + absf(sin(_ts * 9.0 + float(e["ph"]))) * 0.06
		else:
			spr.position.y = float(e["spr_y"]) + float(e.get("lift", 0.0))
		# удар: враг сплющивается и распрямляется (squash_t 1 → 0 за 0.18 с)
		var sqt := float(e.get("squash_t", 0.0))
		if sqt > 0.0 and CFG.hit_squash > 0.0 and String(e["state"]) != "windup":
			sqt = maxf(0.0, sqt - delta / 0.18)
			e["squash_t"] = sqt
			var a := CFG.hit_squash * sqt * sqt
			spr.scale = Vector3(1.0 + a * 0.6, 1.0 - a, 1.0 + a * 0.6)
			if sqt <= 0.0:
				spr.scale = Vector3.ONE
		# «рывками» (anim_fps): картинка врага стоит на месте между обновлениями, тело ходит плавно
		if CFG.anim_fps > 0:
			if not e.has("spr_xz"):
				e["spr_xz"] = Vector2(spr.position.x, spr.position.z)
			var sxz: Vector2 = e["spr_xz"]
			spr.position.x = sxz.x
			spr.position.z = sxz.y
			if anim_tick or not e.has("hold"):
				e["hold"] = spr.global_position
				e["hold_sc"] = spr.scale
			else:
				spr.global_position = e["hold"]
				spr.scale = e["hold_sc"]
	_plates_layout()
	_att_prev = att_n
	_shoot_prev = shoot_n
	_crowd_push(delta)

# сколько места занимает враг, м: половина нарисованной ширины (MobModel), но не меньше rad. rad остаётся для стен и ударов
func _body_of(e: Dictionary) -> float:
	if not e.has("body"):   # один раз, когда рост уже задан (элитный, хозяин поляны, половинка слизня)
		var b := float(e["rad"])
		if e.has("m3d"):
			var m: Node3D = e["m3d"]
			b = maxf(b, float(m.get_meta("body", 0.0)) * (e["node"] as Node3D).scale.x)
		e["body"] = minf(b, 2.2)
	return e["body"]

# половина ширины модели: у длинных (зверь, жук) — ближе к длинной стороне
func _model_body(m: Node3D) -> float:
	if m is SleepRig:
		return (m as SleepRig).body()
	var bb := AABB()
	for ch in m.get_children():
		if ch is VisualInstance3D and ch.name != "Whole":
			var b: AABB = (ch as Node3D).transform * (ch as VisualInstance3D).get_aabb()
			bb = b if bb.size == Vector3.ZERO else bb.merge(b)
	return lerpf(minf(bb.size.x, bb.size.z), maxf(bb.size.x, bb.size.z), 0.65) * 0.5

# враги расступаются (game_config mob_apart): каждый занимает столько места, сколько нарисован. Крупного мелкие не сдвинут.
# Список упорядочен по x, поэтому сверяются только соседи, а не каждый с каждым
func _crowd_push(delta: float) -> void:
	var n := _crowd.size()
	if n < 2 or CFG.mob_apart <= 0.0:
		return
	var keys: Array[Vector2] = []   # x и номер в _crowd
	var at := PackedVector3Array()
	var body := PackedFloat32Array()
	var mass := PackedFloat32Array()   # кто тяжелее, того меньше двигает; прижатого к камню не двигаем
	var big := 0.0
	for i in n:
		var e: Dictionary = _crowd[i]
		var p := Vector3.INF
		var b := 0.0
		if is_instance_valid(e["node"]) and float(e["hp"]) > 0.0:
			p = (e["node"] as Node3D).global_position
			b = _body_of(e) * CFG.mob_apart
			keys.append(Vector2(p.x, i))
			big = maxf(big, b)
		at.append(p)
		body.append(b)
		mass.append(b * b * (30.0 if int(e.get("pin", 0)) > 0 else 1.0))
	keys.sort()
	var k := minf(1.0, delta * 30.0)   # расходятся плавно, без рывка
	for a in keys.size():
		var i := int(keys[a].y)
		var p := at[i]
		for c in range(a + 1, keys.size()):
			var gx := keys[c].x - p.x
			if gx >= body[i] + big:
				break
			var j := int(keys[c].y)
			var md := body[i] + body[j]
			var gz := at[j].z - p.z
			if gx >= md or absf(gz) >= md or absf(at[j].y - p.y) > 2.0:
				continue
			var d2 := gx * gx + gz * gz
			if d2 >= md * md:
				continue
			var d := sqrt(d2)
			var way := Vector2(gx, gz) / d if d > 0.01 else Vector2.from_angle(float((_crowd[i] as Dictionary)["ph"]))
			var share := mass[i] / (mass[i] + mass[j])
			var ei: Dictionary = _crowd[i]
			var ej: Dictionary = _crowd[j]
			if int(ei.get("pin", 0)) > 0 and int(ej.get("pin", 0)) > 0:
				way = way.rotated(1.2)   # зажаты оба — расходятся вбок
			ei["push"] = (ei.get("push", Vector2.ZERO) as Vector2) - way * (md - d) * k * (1.0 - share)
			ej["push"] = (ej.get("push", Vector2.ZERO) as Vector2) + way * (md - d) * k * share

# новый враг появляется рядом с остальными, а не внутри них: занято — ближайшее свободное место вокруг
func _pack_apart(e: Dictionary) -> void:
	if CFG.mob_apart <= 0.0 or not is_instance_valid(e["node"]):
		return
	var en: Node3D = e["node"]
	var p0 := en.global_position
	var body := _body_of(e) * CFG.mob_apart
	var near: Array[Vector3] = []   # x, z, сколько места занимает
	for o: Dictionary in enemies:
		if not is_same(o, e) and is_instance_valid(o["node"]):
			var op := (o["node"] as Node3D).global_position
			if absf(op.x - p0.x) < 10.0 and absf(op.z - p0.z) < 10.0:
				near.append(Vector3(op.x, op.z, _body_of(o) * CFG.mob_apart))
	var free := func(p: Vector3) -> bool:
		return near.all(func(o: Vector3) -> bool: return Vector2(o.x - p.x, o.y - p.z).length() >= o.z + body)
	if near.is_empty() or free.call(p0):
		return
	var g0 := _fh(_cell_of(p0))
	for t in 40:   # по спирали наружу
		var p := p0 + Vector3(0.5 + 0.12 * t, 0, 0).rotated(Vector3.UP, float(e["ph"]) + 2.4 * t)
		var c := _cell_of(p)
		if _walk(c) and not surf_props.has(c) and absf(_fh(c) - g0) < 1.5 and free.call(p):
			var g := _fh(c)
			en.global_position = Vector3(p.x, p0.y + g - g0, p.z)
			e["gy"] = g
			e["home"] = Vector3(p.x, g, p.z)
			e["wander"] = e["home"]
			return

# ПРЫЖКАМИ (EnemyDef → hop): сдвигается только в воздухе, на земле сидит. hop_v — во сколько раз быстрее обычного сейчас (средняя
# скорость прежняя), hop_y — высота над землёй, hop_s — вытянут (+) или сплющен (−)
const HOP_DIP := 0.14   # столько секунд приседает перед прыжком

func _hop_tick(e: Dictionary, delta: float, dist: float) -> void:
	if e.has("nt"):   # ночная тварь на его месте не прыгает: у неё свой ход
		e["hop_v"] = 1.0
		e["hop_y"] = 0.0
		e["hop_s"] = 0.0
		return
	var tm: Vector2 = e["hop_t"]
	var t := float(e.get("hop_ph", -float(e["ph"]) / 6.0 * tm.y))   # меньше нуля — сидит, дальше летит
	if t < 0.0:
		var free := float(e["stun"]) <= 0.0 and not bool(e.get("dormant", false))
		if free and (e["vel"] as Vector3).length_squared() > 9.0:
			t = 0.0       # рывок к герою или отброс удара — тоже прыжок
		elif free and String(e["state"]) != "windup" and _hop_wants(e, dist):
			t = maxf(t, -HOP_DIP) if bool(e.get("hop_sit", false)) else t
			e["hop_sit"] = false
		elif t + delta >= -HOP_DIP:
			e["hop_sit"] = true   # некуда или замахивается: сидит дальше
			t = -HOP_DIP - delta
	t += delta
	if t >= tm.x:   # приземлился
		t = -maxf(tm.y * randf_range(0.8, 1.2), HOP_DIP)
		e["hop_land"] = 1.0
	e["hop_ph"] = t
	var land := maxf(0.0, float(e.get("hop_land", 0.0)) - delta / 0.18)   # шлёпнулся
	e["hop_land"] = land
	if t < 0.0:
		e["hop_v"] = 0.0
		e["hop_y"] = 0.0
		var dip := 0.0 if bool(e.get("hop_sit", false)) else clampf(1.0 + t / HOP_DIP, 0.0, 1.0)   # присел перед прыжком
		e["hop_s"] = -0.26 * land - 0.18 * dip + sin(_ts * 2.4 + float(e["ph"])) * 0.03
		return
	var k := t / tm.x
	e["hop_v"] = (tm.x + tm.y) / tm.x
	e["hop_y"] = float(e["hop"]) * 4.0 * k * (1.0 - k)
	e["hop_s"] = 0.2 * absf(1.0 - 2.0 * k)

func _hop_wants(e: Dictionary, dist: float) -> bool:
	if bool(e["aggro"]) or dist > 45.0:
		return dist <= 45.0
	var w: Vector3 = e["wander"]
	var p := (e["node"] as Node3D).global_position
	return Vector2(w.x - p.x, w.z - p.z).length() > 0.3

# высота врага: шагает по уступам, падает с обрывов (больно), летуны парят
func _ground_enemy(e: Dictionary, en: Node3D, pos: Vector3, delta: float) -> void:
	var c := _cell_of(pos)
	var target := _walk_h(pos) if flight_at.has(c) or surface else _bottom(c)
	var wading := not bool(e["flying"]) and target >= _fh(c) - 0.01 and _efh(c) > _fh(c) + 0.01
	if wading:
		target = _efh(c) - 0.25   # в воде по колено, а не на дне
	var gy: float = e["gy"]
	var kind: String = e["kind"]
	if String(e["state"]) == "leap":
		return
	if bool(e["flying"]):
		gy = lerpf(gy, maxf(target, player.global_position.y - 1.2 if bool(e["aggro"]) else target), minf(1.0, delta * 3.0))
		e["vy"] = 0.0
	elif target >= gy - 0.05:
		var up := target - gy
		gy = lerpf(gy, target, minf(1.0, delta * 30.0)) if up < 0.8 else minf(target, gy + 9.0 * delta) if surface and up < 4.0 else target   # на уступ взбирается, а не возникает наверху
		e["vy"] = 0.0
	else:
		var vy := float(e["vy"]) - CFG.gravity * delta
		e["vy"] = vy
		gy += vy * delta
		if not e.has("fall_from"):
			e["fall_from"] = float(e["gy"])
		if gy <= target:
			var drop := float(e["fall_from"]) - target
			e.erase("fall_from")
			gy = target
			e["vy"] = 0.0
			if drop > CFG.fall_safe_height and not _in_water(c):
				e["hp"] = float(e["hp"]) - (drop - CFG.fall_safe_height) * CFG.fall_damage_per_m * 1.5
				e["stun"] = maxf(float(e["stun"]), 0.8)
				_burst(Vector3(pos.x, gy + 0.2, pos.z), e["base_color"], 10, 3.0)
				_flash_enemy(e)
		if gy < _fh(c) - 5.0:
			e["fell"] = true
			e["hp"] = 0.0
	e["gy"] = gy
	var y: float = e["y"]
	if kind == "bat" or kind == "ghost" or kind == "wraith" or kind == "fire_el" or (kind == "boss" and String(e.get("bk", "")) == "sorrow"):
		y += sin(_t * (5.0 if kind == "bat" else 2.0) + float(e["ph"])) * 0.3
	en.global_position = Vector3(pos.x, gy + y + float(e.get("hop_y", 0.0)), pos.z)
	_enemy_visual_fix(e, en, pos, gy)
	var shn: Node3D = e.get("shadow")
	if shn != null and is_instance_valid(shn):
		shn.global_position = Vector3(pos.x, target + 0.03 if not _in_water(c) else target + 0.5, pos.z)
		shn.visible = target > _fh(c) - 1.0

# картинку врага не прячут стены и пол: она чуть выдвинута к камере (enemy_nudge, м) и приподнята над
# кочками воксельного пола; на столкновения и попадания это не влияет (двигается только Sprite)
func _enemy_visual_fix(e: Dictionary, en: Node3D, pos: Vector3, gy: float) -> void:
	var spr: Node3D = e.get("spr")
	if spr == null or not is_instance_valid(spr) or cam == null:
		return
	var off := Vector3.ZERO
	if CFG.enemy_nudge > 0.0:
		var to := cam.global_position - pos
		to.y = 0.0
		var dl := to.length()
		if dl > 0.6:
			off = to / dl * minf(CFG.enemy_nudge, dl * 0.25)
	# от стен: картинка шире радиуса врага — отодвигаем её от ближних стен (сам враг стоит где стоял)
	var gap := minf(float(e.get("h", 1.0)) * 0.3, CFG.enemy_wall_gap)
	if gap > float(e["rad"]):
		var c := _cell_of(pos)
		var lx := pos.x - float(c.x) * CELL
		var lz := pos.z - float(c.y) * CELL
		for d: Vector2i in N4:
			if _walk(c + d):
				continue
			var dd := (CELL - lx) if d.x == 1 else lx if d.x == -1 else (CELL - lz) if d.y == 1 else lz
			if dd < gap:
				off -= Vector3(d.x, 0, d.y) * (gap - dd)
	var lift := 0.0
	if not bool(e["flying"]):
		lift = maxf(0.0, _vis_floor(pos) - gy)
	var lp := en.global_basis.inverse() * Vector3(off.x, lift, off.z)
	spr.position.x = lp.x
	spr.position.z = lp.z
	e["lift"] = lp.y

func _wake(e: Dictionary) -> void:
	e["dormant"] = false
	e["aggro"] = true
	e["cd"] = 0.0
	var spr: Sprite3D = e["spr"]
	spr.visible = true
	if String(e["kind"]) == "mimic":
		_say("Это не сундук!", 1.5)
		if e.has("wake_tex"):
			spr.texture = e["wake_tex"]
			spr.pixel_size = e["wake_px"]
		if is_instance_valid(e.get("chest_node")):
			(e["chest_node"] as Node3D).queue_free()
		for it: Dictionary in interacts:
			if it.get("mimic") != null and is_same(it["mimic"], e):
				it["used"] = true
	_burst((e["node"] as Node3D).global_position + Vector3(0, 0.8, 0), Color(0.8, 0.8, 0.8), 8, 2.0)

func _enemy_ai(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float, delta: float) -> void:
	var kind: String = e["kind"]
	var ai: String = e["ai"]
	var st: String = e["state"]
	var spd: float = float(e["speed"]) * float(e.get("hop_v", 1.0))
	var reach: float = e["reach"]
	var pp := player.global_position
	var pfeet := pp.y - 0.9
	var see := _los(pos + Vector3(0, 0.8, 0), pp)
	var spr: Sprite3D = e["spr"]
	var dy := pfeet - float(e["gy"])
	if st != "windup" and st != "leap":
		e["face"] = dir
	match st:
		"windup":
			e["tt"] = float(e["tt"]) - delta
			var heavy := bool(e.get("heavy", false))
			var on := int(_t * (9.0 if heavy else 14.0)) % 2 == 0
			var bm: Color = e["base_mod"]
			spr.modulate = (Color(1.0, 0.25, 0.2, bm.a) if heavy else Color(1.0, 0.95, 0.5, bm.a)) if on else bm
			var grow := (0.2 if heavy else 0.08) if ai != "exploder" else 0.35
			spr.scale = Vector3.ONE * (1.0 + grow * (1.0 - float(e["tt"]) / maxf(0.01, float(e["windup"]) * CFG.enemy_windup_mult)))
			if ai == "swarm":
				pos = _emove(e, pos, -dir * 0.6 * delta)
			# взрывник: отойди подальше — и он передумает (как крипер)
			if ai == "exploder" and dist > float(e["boom_d"]) * 2.0:
				e["state"] = "chase"
				spr.modulate = bm
				spr.scale = Vector3.ONE
				e["token"] = false
			elif float(e["tt"]) <= 0.0:
				spr.modulate = bm
				spr.scale = Vector3.ONE
				_enemy_strike(e, en, pos, dir, dist)
				if String(e["state"]) == "windup":
					e["state"] = "recover"
					e["tt"] = (float(e["rest"]) if float(e["rest"]) >= 0.0 else 0.7 if ai != "swarm" else 0.45) * CFG.enemy_recover_mult
					e["token"] = false
		"recover":
			# «ударил — отскочил»: после удара враг отходит и заходит снова
			e["tt"] = float(e["tt"]) - delta
			var back := -dir.rotated(Vector3.UP, 0.6 * (1.0 if float(e["slot"]) > 0.0 else -1.0))
			if ai == "swarm" or ai == "melee" or ai == "guard":
				pos = _emove(e, pos, back * spd * 0.55 * delta)
			if float(e["tt"]) <= 0.0:
				e["state"] = "chase"
				e["cd"] = randf_range(0.5, 1.1) / (float(e["aggr"]) * CFG.enemy_aggression)
		"charge":
			e["tt"] = float(e["tt"]) - delta
			var cdir: Vector3 = e["cdir"]
			var np := _emove(e, pos, cdir * float(e["charge_v"]) * delta)
			if np.distance_to(pos) < 0.05:
				e["tt"] = 0.0
				e["stun"] = 0.9   # врезался в стену — оглушён, бей!
				shake = maxf(shake, 0.25)
				_burst(np + Vector3(0, 1.0, 0) + cdir * 0.6, Color(0.6, 0.55, 0.5), 12, 4.0)
			pos = np
			if not bool(e.get("hit", false)) and Vector2(pos.x - pp.x, pos.z - pp.z).length() < float(e["rad"]) + 0.9 and absf(dy) < 1.6:
				e["hit"] = true
				knock += cdir * 9.0
				_hurt_player(float(e["dmg"]) * 1.3, pos, e)
			if float(e["tt"]) <= 0.0:
				e["state"] = "recover"
				e["tt"] = 1.0
		"leap":
			# прыжок по дуге к тому месту, где герой будет
			e["tt"] = float(e["tt"]) + delta
			var t := clampf(float(e["tt"]) / 0.55, 0.0, 1.0)
			var a: Vector3 = e["leap_a"]
			var b: Vector3 = e["leap_b"]
			var np2 := a.lerp(b, t)
			var flat := _emove(e, pos, Vector3(np2.x - pos.x, 0, np2.z - pos.z))
			pos = flat
			e["gy"] = maxf(lerpf(a.y, b.y, t) + sin(t * PI) * 1.6, _walk_h(pos) if surface else -INF)
			en.global_position = Vector3(pos.x, float(e["gy"]) + float(e["y"]), pos.z)
			if not bool(e.get("hit", false)) and Vector2(pos.x - pp.x, pos.z - pp.z).length() < 1.0 and absf(float(e["gy"]) - pfeet) < 1.2:
				e["hit"] = true
				_hurt_player(float(e["dmg"]) * 1.2, pos, e)
			if t >= 1.0:
				e["state"] = "recover"
				e["tt"] = 0.8
				if not surface:
					e["gy"] = _fh(_cell_of(pos))
			return
		_:
			if e.has("brain") and (e["brain"] as EnemyBrain).think(EnemyHandle.new(self, e), delta):
				return
			_enemy_chase(e, en, pos, dir, dist, delta, see, dy)
			return
	en.global_position = Vector3(pos.x, en.global_position.y, pos.z)

func _enemy_chase(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float, delta: float, see: bool, dy: float) -> void:
	var kind: String = e["kind"]
	var ai: String = e["ai"]
	var spd: float = float(e["speed"]) * float(e.get("hop_v", 1.0))
	var reach: float = e["reach"]
	var pp := player.global_position
	var has_token := bool(e.get("token", false))
	var ranged := ai == "ranged" or ai == "caster"
	# особые умения
	if float(e["skill_cd"]) <= 0.0 and see and dist < 16.0:
		_enemy_skill(e, pos, dir, dist)
		pos = en.global_position
	var mv := Vector3.ZERO
	var side := dir.rotated(Vector3.UP, PI * 0.5) * (1.0 if float(e["slot"]) > 0.0 else -1.0)
	var reachable := absf(dy) < _dy_reach(1.2, dy, dist) or bool(e["flying"])
	var fleeing := float(e["flee_below"]) > 0.0 and float(e["hp"]) < float(e["max_hp"]) * float(e["flee_below"])
	if see and dist < maxf(16.0, float(e["shoot_d"]) + 1.0 if ranged else 0.0):
		if ranged:
			# держат дистанцию, стрейфят, отступают, если подошёл
			var want_d: float = e["keep_d"]
			if dist < want_d - 2.5:
				mv = -dir + side * 0.6
			elif dist > want_d + 2.0:
				mv = dir + side * 0.3
			else:
				mv = side * sin(_t * 0.8 + float(e["ph"]))
		elif ai == "exploder":
			mv = dir
		elif not has_token and dist < 5.5 and ai != "swarm":
			# ждут своей очереди: кружат рядом и делают ложные выпады (не стоят столбом)
			e["feint_t"] = float(e.get("feint_t", randf_range(1.0, 3.0))) - delta
			if float(e["feint_t"]) <= 0.0 and CFG.enemy_feints:
				e["feint_t"] = randf_range(1.5, 3.5) / CFG.enemy_aggression
				e["feint"] = 0.45
			if float(e.get("feint", 0.0)) > 0.0:
				e["feint"] = float(e["feint"]) - delta
				mv = dir if float(e["feint"]) > 0.2 else -dir
			else:
				var want := pp + (-dir).rotated(Vector3.UP, float(e["slot"]) * 0.5) * CFG.enemy_wait_dist
				mv = (want - pos).normalized() + side * 0.4
		elif ai == "swarm" and dist < 6.0 and dist > 2.2 and float(e["slot"]) > PI * (1.0 - 2.0 * CFG.swarm_flank):
			# стая обходит с флангов: целится в точку сбоку/за спиной героя
			var look := _look_flat()
			var flank := pp + look.rotated(Vector3.UP, PI + float(e["slot"]) * 0.9) * 1.3
			mv = (flank - pos)
			mv.y = 0.0
			mv = mv.normalized() if mv.length() > 0.3 else dir
		else:
			mv = dir
		if float(e.get("retreat_t", 0.0)) > 0.0:
			e["retreat_t"] = float(e["retreat_t"]) - delta
			mv = -dir + side * 0.8   # стая: укусил — отскочил, кружит и заходит снова
		if fleeing:
			mv = -dir + side * 0.5   # ранен — убегает (EnemyDef → flee_below)
		elif not reachable and not ranged:
			# герой на уступе — ищем обход по карте
			var pd := _path_dir(pos)
			if pd != Vector3.ZERO:
				mv = pd
	else:
		mv = _path_dir(pos)
		if mv == Vector3.ZERO:
			mv = dir
	if bool(e["erratic"]):
		mv = mv.rotated(Vector3.UP, sin(_t * 3.0 + float(e["ph"])) * 0.9)
	# увернуться от замаха героя
	# один бросок на каждый замах героя (раньше бросали каждый кадр — увороты зависели от FPS)
	if (ai == "swarm" or ai == "melee" or ai == "leaper") and swing_t > 0.6 and dist < 3.2 and float(e["dodge_cd"]) <= 0.0 \
			and int(e.get("seen_swing", -1)) != swing_count:
		e["seen_swing"] = swing_count
		if randf() < float(e["dodge"]):
			e["dodge_cd"] = randf_range(2.0, 4.0)
			e["vel"] = (-dir + side).normalized() * 6.0
	var speed_k := 1.0 if (dist > reach * 0.8 or ranged or not has_token) else 0.0
	if speed_k == 0.0 and float(e["cd"]) > 0.0 and CFG.enemy_strafe > 0.0:
		# у самого героя, ждёт удара: шаг вбок, а не стоит
		mv = side * (1.0 if sin(_t * 1.3 + float(e["ph"])) > 0.0 else -1.0)
		speed_k = CFG.enemy_strafe
	if ai == "guard":
		speed_k *= 0.8
	if mv != Vector3.ZERO:
		var step := mv.normalized() * spd * delta * speed_k
		var np := _emove(e, pos, step)
		# напрямую не пройти (обрыв, угол, уступ) — идём по карте путей к герою, а не упираемся
		if step.length() > 0.0001 and (np - pos).length() < step.length() * 0.3:
			var pd := _path_dir(pos)
			if pd != Vector3.ZERO:
				np = _emove(e, pos, pd * step.length())
				if (np - pos).length() < step.length() * 0.3:   # боком задевает соседнюю клетку, куда нельзя: сперва к середине своей
					var mid := _cc(_cell_of(pos)) - pos
					mid.y = 0.0
					if mid.length() > 0.05:
						np = _emove(e, pos, mid.normalized() * minf(step.length(), mid.length()))
		pos = np
	en.global_position = Vector3(pos.x, en.global_position.y, pos.z)
	var can_atk := float(e["cd"]) <= 0.0 and see and not fleeing
	if not can_atk:
		return
	var shoot_d: float = e["shoot_d"]
	if ranged and dist < shoot_d and not _los_shot(pos + Vector3(0, 1.1, 0), pp + Vector3(0, -0.2, 0)):
		e["cd"] = randf_range(0.3, 0.6)   # стену видно насквозь только по карте клеток — стрелять не через что
		return
	if ranged and dist < shoot_d:
		# стреляют по очереди: не больше max_shooters одновременно, остальные держат дистанцию
		if shooters_now >= CFG.max_shooters:
			e["cd"] = randf_range(0.4, 0.9)
			return
		shooters_now += 1
		e["state"] = "windup"
		e["tt"] = float(e["windup"]) * CFG.enemy_windup_mult
	elif ai == "exploder" and dist < float(e["boom_d"]) and reachable:
		e["state"] = "windup"
		e["tt"] = 1.1
		e["windup"] = 1.1
		_noise_at(pos, 6.0)
	elif ai == "leaper" and dist > (e["leap_d"] as Vector2).x and dist < (e["leap_d"] as Vector2).y and dy < 2.6:
		e["state"] = "windup"
		e["tt"] = 0.5
		e["pending_leap"] = true
	elif ai == "charger" and dist > (e["charge_d"] as Vector2).x and dist < (e["charge_d"] as Vector2).y and reachable:
		e["state"] = "windup"
		e["tt"] = 0.9
		e["pending_charge"] = true
	elif (has_token or ai == "swarm") and dist < reach and reachable:
		e["state"] = "windup"
		e["tt"] = float(e["windup"]) * CFG.enemy_windup_mult
		# тяжёлый удар: долгий красный замах, щитом не отбить — уворачивайся
		e["heavy"] = ai != "swarm" and not bool(call("_mv_plain", e)) and randf() < (float(e["heavy_k"]) if float(e["heavy_k"]) >= 0.0 else CFG.heavy_chance)
		if bool(e["heavy"]):
			e["tt"] = float(e["windup"]) * 1.7 * CFG.enemy_windup_mult
			Audio.play("enemy_windup", (e["node"] as Node3D).global_position)

# насколько выше или ниже достаёт удар: most, а на косогоре — ещё и на сам уклон. Герой на камне или в воздухе — только most
func _dy_reach(most: float, dy: float, dist: float) -> float:
	if not surface or absf(dy) < most:
		return most
	var pp := player.global_position
	return maxf(most, minf(dist * SLOPE + 0.3, 2.2)) if pp.y - 0.9 - _walk_h(pp) < 0.4 else most

# рывок в конце замаха: свой у врага (EnemyDef → lunge) или общий
func _lunge_of(e: Dictionary) -> float:
	return float(e["lunge"]) if float(e["lunge"]) >= 0.0 else CFG.enemy_lunge

func _enemy_strike(e: Dictionary, _en: Node3D, pos: Vector3, dir: Vector3, dist: float) -> void:
	var kind: String = e["kind"]
	var ai: String = e["ai"]
	var pp := player.global_position
	var dy := (pp.y - 0.9) - float(e["gy"])
	if bool(e.get("pending_charge", false)):
		e["pending_charge"] = false
		e["state"] = "charge"
		e["tt"] = 0.9
		e["cdir"] = dir
		e["hit"] = false
		return
	if bool(e.get("pending_leap", false)):
		e["pending_leap"] = false
		e["state"] = "leap"
		e["tt"] = 0.0
		e["hit"] = false
		var tgt := pp + player.velocity * 0.35
		tgt = _ground(tgt)
		if not _walk(_cell_of(tgt)):
			tgt = _ground(pp)
		e["leap_a"] = Vector3(pos.x, float(e["gy"]), pos.z)
		e["leap_b"] = tgt
		return
	if ai == "exploder":
		if not (e.has("gboss") or e.has("fboss")):
			e["hp"] = 0.0   # взрыв или споры — в _kill_enemy по on_death
			return
		if String(e["on_death"]) == "spores":   # хозяин поляны от своих спор не гибнет: облако и обычный удар
			_spore_cloud(pos, 3.4, false)
	if ai == "ranged" or ai == "caster":
		# за время замаха герой мог уйти за угол — тогда выстрела нет
		if _los_shot(pos + Vector3(0, 1.1, 0), player.global_position + Vector3(0, -0.2, 0)):
			_enemy_shoot(e, pos, dir, dist)
		return
	if kind == "ogre" or kind == "boss" or kind == "golem":
		_burst(pos + dir * 1.5, Color(0.6, 0.5, 0.4), 14, 5.0)
		shake = maxf(shake, 0.3)
	var face: Vector3 = e["face"]
	var heavy := bool(e.get("heavy", false))
	e["heavy"] = false
	if heavy:
		_burst(pos + dir * 1.2 + Vector3(0, 0.4, 0), Color(1.0, 0.35, 0.25), 10, 4.0)
		shake = maxf(shake, 0.2)
	# рывок в конце замаха: враг подскакивает к герою (шаг назад больше не спасает — надо увернуться или закрыться)
	var lunge := 0.0
	var lg := _lunge_of(e)
	if lg > 0.0 and not bool(e["flying"]) and float(e["stun"]) <= 0.0:
		lunge = clampf(dist - float(e["reach"]) * 0.6, 0.0, lg * (1.3 if heavy else 1.0))
		if lunge > 0.15:
			e["vel"] = Vector3(dir.x, 0, dir.z).normalized() * sqrt(2.0 * 18.0 * lunge)
	if dist - lunge < float(e["reach"]) + float(e["hit_extra"]) + (0.4 if heavy else 0.0) and face.dot(dir) > (0.2 if heavy else _ans_cone()) and absf(dy) < _dy_reach(1.4, dy, dist):
		last_hit_by = String(e["name"])
		_hurt_player(float(e["dmg"]) * (CFG.heavy_damage if heavy else 1.0), pos, e, not heavy)
		if ai == "guard" or heavy:
			knock += dir * (8.0 if heavy else 6.0)
	else:
		e["missed"] = true
	if ai == "swarm" and CFG.swarm_hit_run > 0.0:
		e["retreat_t"] = CFG.swarm_hit_run * randf_range(0.7, 1.2)
	e["cd"] = randf_range(0.6, 1.3) / float(e["aggr"])

# выстрел по группе «Выстрел» из EnemyDef (стрелки, колдуны, скрипты-«мозги»)
func _enemy_shoot(e: Dictionary, pos: Vector3, dir: Vector3, dist: float) -> void:
	var pp := player.global_position
	var from := pos + Vector3(0, 1.1, 0)
	# стреляют с упреждением
	var lead := player.velocity * clampf(dist / 14.0, 0.0, 0.8)
	lead.y = 0.0
	var aim := pp + lead + Vector3(0, -0.2, 0) - from
	var sh: Dictionary = e["shot"]
	var n := int(sh.get("n", 1))
	var ex := {"src": String(e["name"])}
	match String(sh.get("fx", "none")):
		"arrow": ex["elem"] = "arrow"
		"burn": ex["burn"] = true
		"poison": ex["poison"] = true
		"slow": ex["slow"] = true
		"homing": ex["ehoming"] = 1.6
	for k in range(n):
		var a := (float(k) - float(n - 1) * 0.5) * 0.16
		_spawn_proj(from + dir * 0.5, aim.rotated(Vector3.UP, a), float(sh.get("speed", 10.0)), false, float(e["dmg"]),
			sh.get("color", Color(0.9, 0.8, 0.5)), float(sh.get("size", 0.8)), ex.duplicate())
	e["cd"] = randf_range(1.4, 2.4) / float(e["aggr"])

func _summon(pos: Vector3, kind: String, n: int) -> void:
	var cnt := 0
	for o: Dictionary in enemies:
		if bool(o.get("minion", false)):
			cnt += 1
	for k in range(n):
		if cnt >= 4 or enemies.size() >= CFG.max_alive:
			return
		var c := _cell_of(pos) + Vector2i(randi_range(-2, 2), randi_range(-2, 2))
		if not _walk(c):
			continue
		var m: Dictionary = _spawn_enemy(_cc(c), kind)
		m["aggro"] = true
		m["minion"] = true
		m["gold"] = 0
		if enemies.any(func(x: Dictionary) -> bool: return x.has("lab") and not is_same(x, m)):
			m["lab"] = true   # призван в бою из пульта — тоже без опыта и добычи
			m["xp"] = 0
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
			en.global_position = Vector3(p.x, p.y + float(e["y"]), p.z)
			e["gy"] = p.y
			_burst(p + Vector3(0, 0.6, 0), Color(0.7, 0.3, 1.0), 10, 3.0)
			return

func _enemy_skill(e: Dictionary, pos: Vector3, _dir: Vector3, dist: float) -> void:
	var kind: String = e["kind"]
	var dmg: float = e["dmg"]
	if kind != "boss":
		# умение из EnemyDef (группа «Умение»)
		var cdr: Vector2 = e.get("skill_cdr", Vector2(3.0, 5.0))
		e["skill_cd"] = randf_range(cdr.x, cdr.y)
		var sh: Dictionary = e["shot"]
		var col: Color = sh.get("color", Color(0.7, 0.3, 1.0))
		match String(e["skill"]):
			"blink":
				if dist > 3.0:
					_blink(e, 2.0)
			"summon":
				var sid := String(e.get("summon_id", "skeleton"))
				if Game.enemy_defs.has(sid):
					_summon(pos, sid, int(e.get("summon_n", 2)))
			"ring":
				_ring(pos, 12, 7.0, dmg * 0.5, col)
			"spray":
				_spray(pos, 5, 8.0, dmg * 0.5, col)
		return
	match kind:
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
		_item_look(s, _relic_tex("orbs"), _relic_icon("orbs"))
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

# ───── БОЙ: уворот, идеальный уворот («шквал»), ошеломление, захват цели (game_config «Бой: уворот, серия, ошеломление» и «Захват цели (Z)») ─────

func _flurry_on() -> bool:
	return flurry_until > 0 and Time.get_ticks_msec() < flurry_until

# во время шквала мир медленный, а герой — с обычной скоростью: его шаги и паузы делим на скорость мира
func _hero_k() -> float:
	return 1.0 / maxf(0.05, Engine.time_scale) if _flurry_on() or bool(get("air_aim")) else 1.0

# обычная скорость мира без хитстопа: шквал, прицел из лука в прыжке (game_config bow_air_slow) или 1
func _time_base() -> float:
	if bool(get("lesson_on")):
		return 0.01   # первый бой: мир ждёт, пока игрок нажмёт (11a2_parry_cue.gd)
	if _flurry_on():
		return CFG.flurry_speed
	if Time.get_ticks_msec() < parry_until:
		return CFG.parry_slow
	if bool(get("air_aim")):
		return CFG.bow_air_slow
	return lab_speed

func _dodge(dir: Vector3) -> void:
	if not CFG.dodge_enabled or dodge_t > 0.0 or dodge_cd_t > 0.0 or scr != "play" or riding or climbing or get("rope_on") == true:
		return
	if stamina < CFG.dodge_cost * 0.5:
		_say("Нет сил на уворот", 0.8)
		return
	stamina = maxf(0.0, stamina - CFG.dodge_cost)
	if dir.length() < 0.1:
		dir = -_look_flat()   # без направления — отскок назад
	dodge_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	dodge_t = CFG.dodge_time
	dodge_age = 0.0
	dodge_cd_t = CFG.dodge_time + CFG.dodge_cooldown
	swing_pending = false
	Audio.play("dodge", player.global_position)
	_burst(player.global_position - Vector3(0, 0.7, 0), Color(0.85, 0.8, 0.7), 6, 2.5)

# можно ли снова замедлить мир на ms: между замедлениями — отдых (game_config slow_rest), иначе они идут подряд без конца
func _slow_take(ms: int) -> bool:
	var now := Time.get_ticks_msec()
	if now < _slow_free:
		return false
	_slow_free = now + ms + int(ms * CFG.slow_rest)
	return true

func _flurry_start(src: Dictionary) -> void:
	var ms := int(CFG.flurry_time * 1000.0)
	var slow := _slow_take(ms)
	if slow:
		flurry_until = Time.get_ticks_msec() + ms
		if hitstop_until == 0:
			Engine.time_scale = _time_base()
	_lab_note("dodge", src)
	Audio.play("dodge_perfect", player.global_position)
	_log("Идеальный уворот!", Color(0.6, 0.9, 1.0))
	if not src.is_empty():
		src["stg"] = float(src.get("stg", 0.0)) + 0.35
	if not slow:
		return
	if _flurry_fx == null or not is_instance_valid(_flurry_fx):
		_flurry_fx = ColorRect.new()
		_flurry_fx.color = Color(0.45, 0.7, 1.0, 0.1)
		_flurry_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flurry_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx_layer.add_child(_flurry_fx)
	_flurry_fx.visible = true

# ───── ПАРИРОВАНИЕ: щит или оружие подняты в последний миг (game_config parry_…) ─────

var parry_age := 99.0      # сколько прошло с последнего нажатия щита
var parry_until := 0       # до какого времени (мс) мир замедлен
var _parry_fx: ColorRect = null
var _parry_a := 0.0        # вспышка

# удар оттуда сейчас отобьётся
func _parry_now(from_pos: Vector3) -> bool:
	if CFG.parry_window <= 0.0:
		return false
	if parry_age >= CFG.parry_window:
		return false
	var sh := _shield()
	var half := 65.0
	if not sh.is_empty():
		half = maxf(half, float(sh["angle"]) * 0.5)
	var to := from_pos - player.global_position
	to.y = 0.0
	return _parry_faced(to, half)

# враг перед героем или перед камерой: без захвата цели тело героя может смотреть вбок, а игрок-то врага видит
func _parry_faced(to: Vector3, half := 65.0) -> bool:
	var dir := Vector3(to.x, 0.0, to.z).normalized()
	var c := cos(deg_to_rad(half))
	if _look_flat().dot(dir) >= c:
		return true
	return _orbit_on() and Vector3(-sin(orb_yaw), 0.0, -cos(orb_yaw)).dot(dir) >= c

# чем герой может отбить удар прямо сейчас: "shield", "weapon" или "" — нечем
func _parry_with() -> String:
	if CFG.parry_window <= 0.0 or driving or climbing or wall_on or swimming or riding or guard_break > 0.0 or bool(call("_bld_active")):
		return ""
	if not _shield().is_empty():
		return "shield"
	if not CFG.parry_weapon or inv.size() <= hot_sel or inv[hot_sel].is_empty():
		return ""
	return "weapon" if String(inv[hot_sel]["slot"]) == "weapon" and String(_weapon().get("type", "")) == "melee" else ""

# нажали щит (правая кнопка или F). Щита нет — короткий встречный взмах оружием, даже посреди своего удара
func _parry_press() -> void:
	var how := _parry_with()
	if how == "" or parry_age < 0.3:
		return
	if how == "shield":
		parry_age = 0.0
		return
	parry_age = 0.0
	swing_pending = false
	swing_t = maxf(swing_t, 0.75)
	attack_cd = maxf(attack_cd, 0.25)
	face_own = NAN
	if _own_way():
		_turn_to_hit(3.0)
	else:
		face_t = 0.4
	if _orbit_on() and is_nan(face_own):
		player.rotation.y = _face_yaw()
	Audio.play("swing", player.global_position)

func _parry(src: Dictionary, from_pos: Vector3) -> void:
	var to := from_pos - player.global_position
	to.y = 0.0
	if _orbit_on() and to.length() > 0.1:
		player.rotation.y = atan2(-to.x, -to.z)   # развернулся к тому, кого отбил
		if not is_nan(face_own):
			face_own = player.rotation.y
	_lab_note("parry", src)
	var boss := String(src["kind"]) == "boss"
	var t := CFG.parry_stun * (0.6 if boss else 1.0)
	src["stun"] = maxf(float(src["stun"]), t)
	src["stg_t"] = maxf(float(src.get("stg_t", 0.0)), t)   # мерцает золотом и получает больше урона
	src["open_t"] = t
	src["state"] = "chase"
	src["token"] = false
	src["heavy"] = false
	src["vel"] = to.normalized() * 1.5   # отшатнулся, но достать его можно
	_parry_ring()
	attack_cd = 0.0   # бей в ответ сразу

# звон, вспышка, искры и короткое замедление
func _parry_ring() -> void:
	var at := player.global_position + _look_flat() * 0.9 + Vector3(0, 0.6, 0)
	Audio.play("parry", player.global_position)
	_popup(at + Vector3(0, 0.4, 0), "ПАРИРОВАНИЕ", Color(1.0, 0.95, 0.6))
	call("_cue_done")
	_burst(at, Color(1.0, 1.0, 0.75), 22, 7.0)
	_burst(at, Color(1.0, 0.7, 0.25), 12, 4.0)
	shake = maxf(shake, 0.25)
	iframes = maxf(iframes, 0.35)
	_parry_a = CFG.parry_flash
	_hitstop(0.06)
	var ms := int(CFG.parry_slow_time * 1000.0)
	if ms > 0 and _slow_take(ms):
		parry_until = maxi(hitstop_until, Time.get_ticks_msec()) + ms
		if hitstop_until == 0:
			Engine.time_scale = _time_base()

# вражеский снаряд отбит — летит обратно в того, кто ближе всех к линии выстрела
func _parry_shot(p: Dictionary, vel: Vector3) -> bool:
	var pn: Node3D = p["node"]
	if not CFG.parry_shots or not _parry_now(pn.global_position - vel.normalized() * 2.0):
		return false
	var back := -vel.normalized()
	var best := 0.75
	var to := back
	for e: Dictionary in enemies:
		var en: Variant = e["node"]
		if not is_instance_valid(en) or float(e["hp"]) <= 0.0:
			continue
		var d := (en as Node3D).global_position + Vector3(0, float(e["h"]) * 0.55, 0) - pn.global_position
		if d.length() < 40.0 and d.normalized().dot(back) > best:
			best = d.normalized().dot(back)
			to = d.normalized()
	p["fp"] = true
	p["vel"] = to * maxf(vel.length() * 1.6, 18.0)
	p["dmg"] = float(p["dmg"]) * 2.0
	p["life"] = 3.0
	p["hit"] = []
	p["ehoming"] = 0.0
	if absf(to.y) < 0.99:
		pn.look_at(pn.global_position + to, Vector3.UP)
	_lab_note("parry", {})
	_parry_ring()
	return true

func _parry_tick(delta: float) -> void:
	parry_age += delta
	if parry_until > 0 and Time.get_ticks_msec() >= parry_until:
		parry_until = 0
		if hitstop_until == 0:
			Engine.time_scale = _time_base()
	if _parry_a <= 0.0 and _parry_fx == null:
		return
	if not is_instance_valid(_parry_fx):
		_parry_fx = ColorRect.new()
		_parry_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
		_parry_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx_layer.add_child(_parry_fx)
	_parry_a = maxf(0.0, _parry_a - delta / maxf(0.05, Engine.time_scale) * 1.4)
	_parry_fx.color = Color(1.0, 0.97, 0.85, _parry_a)
	_parry_fx.visible = _parry_a > 0.0

func _flurry_tick() -> void:
	if flurry_until > 0 and Time.get_ticks_msec() >= flurry_until:
		flurry_until = 0
		if hitstop_until == 0:
			Engine.time_scale = _time_base()
	if _flurry_fx != null and is_instance_valid(_flurry_fx):
		_flurry_fx.visible = _flurry_on()

# шкала ошеломления: удар добавляет долю здоровья врага × stagger_gain; полная — враг ошеломлён
func _stagger_add(e: Dictionary, dmg: float, k := 1.0) -> void:
	if CFG.stagger_gain <= 0.0 or float(e.get("stg_t", 0.0)) > 0.0:
		return
	var boss := String(e["kind"]) == "boss"
	var g := dmg / maxf(1.0, float(e["max_hp"])) * CFG.stagger_gain * k * (0.45 if boss else 1.0)
	e["stg"] = float(e.get("stg", 0.0)) + g
	if float(e["stg"]) >= 1.0:
		e["stg"] = 0.0
		e["stg_t"] = CFG.stagger_time
		e["stun"] = maxf(float(e["stun"]), CFG.stagger_time)
		e["state"] = "chase"
		e["token"] = false
		e["heavy"] = false
		var en: Node3D = e["node"]
		_burst(en.global_position + Vector3(0, float(e["h"]) * 0.7, 0), Color(1.0, 0.85, 0.3), 14, 4.0)
		shake = maxf(shake, 0.18)

# каждый кадр у каждого врага: шкала убывает, ошеломлённый мерцает золотом
func _stagger_tick(e: Dictionary, delta: float) -> void:
	if float(e.get("open_t", 0.0)) > 0.0:
		e["open_t"] = float(e["open_t"]) - delta
	var t := float(e.get("stg_t", 0.0))
	if t > 0.0:
		t -= delta
		e["stg_t"] = t
		var spr: Sprite3D = e["spr"]
		var bm: Color = e["base_mod"]
		if t <= 0.0:
			spr.modulate = bm
		else:
			spr.modulate = Color(1.0, 0.85, 0.4, bm.a) if int(_t * 6.0) % 2 == 0 else bm
	elif float(e.get("stg", 0.0)) > 0.0:
		e["stg"] = maxf(0.0, float(e["stg"]) - CFG.stagger_decay * delta)

# захват цели: ближайший к центру экрана враг в радиусе lock_range, которого видно
func _lock_toggle() -> void:
	if not lock_e.is_empty():
		_lock_clear()
		return
	if not CFG.lock_on:
		return
	var best: Dictionary = {}
	var bs := -1.0
	var ad := _aim_dir()
	var eye := _eye()
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if not is_instance_valid(en) or not en.visible or float(e["hp"]) <= 0.0:
			continue
		var c := en.global_position + Vector3(0, float(e["h"]) * 0.5, 0)
		var d := c - eye
		if d.length() > CFG.lock_range:
			continue
		var sc := ad.dot(d.normalized()) - d.length() / CFG.lock_range * 0.3
		if sc > bs and sc > 0.3 and _los(eye, c):
			bs = sc
			best = e
	if best.is_empty():
		return
	lock_e = best
	_lock_mark_show(CFG.lock_mark_color)

func _lock_mark_show(col: Color) -> void:
	if lock_mark == null or not is_instance_valid(lock_mark):
		lock_mark = Label3D.new()
		lock_mark.text = "▼"
		lock_mark.layers = LAYER_MARKS
		lock_mark.pixel_size = 0.004
		lock_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lock_mark.no_depth_test = true
		lock_mark.fixed_size = true
		WorldText.on_top(lock_mark)
		world_root.add_child(lock_mark)
	lock_mark.modulate = col
	lock_mark.outline_size = CFG.lock_mark_outline
	lock_mark.font_size = CFG.lock_mark_size
	lock_mark.visible = true

# за кем сейчас держится камера: захваченный враг, а без него — выбранный друг или житель (12q_pal.gd)
func _cam_goal() -> Dictionary:
	return lock_e

func _lock_clear() -> void:
	lock_e = {}
	if lock_mark != null and is_instance_valid(lock_mark):
		lock_mark.visible = false

func _lock_valid() -> bool:
	if lock_e.is_empty():
		return false
	var env: Variant = lock_e.get("node")   # без типа: освобождённый узел в типизированную переменную — ошибка
	if not is_instance_valid(env):
		_lock_clear()
		if CFG.lock_next:
			_lock_toggle()
			return not lock_e.is_empty()
		return false
	var en: Node3D = env
	# тот же самый враг (по ссылке): has() сравнивает словари по содержимому и после удара мог «не узнать» цель
	if not is_instance_valid(en) or float(lock_e["hp"]) <= 0.0 or not enemies.any(func(x: Dictionary) -> bool: return is_same(x, lock_e)) \
			or en.global_position.distance_to(player.global_position) > CFG.lock_range * 1.4:
		var died := not is_instance_valid(en) or float(lock_e["hp"]) <= 0.0
		_lock_clear()
		if died and CFG.lock_next:
			_lock_toggle()   # цель пала — сразу следующая рядом (если есть)
			return not lock_e.is_empty()
		return false
	return true

func _lock_point() -> Vector3:
	var env: Variant = lock_e.get("node")
	if not is_instance_valid(env):
		return player.global_position
	var en: Node3D = env
	return en.global_position + Vector3(0, float(lock_e["h"]) * 0.55, 0)

# обводка захваченного врага: каждый кадр, чтобы сошла и там, где захват сняли в обход _lock_clear
func _lock_outline_tick() -> void:
	var en: Variant = lock_e.get("node") if CFG.lock_outline and not (ui_hidden and CFG.hide_ui_marks) and not lock_e.is_empty() and float(lock_e["hp"]) > 0.0 else null
	_lock_line_put(en as Node3D if is_instance_valid(en) else null, CFG.lock_outline_color)

func _lock_line_put(n: Node3D, col: Color) -> void:
	lock_line.color = col
	lock_line.width = CFG.lock_outline_width
	lock_line.skip_layers = LAYER_MARKS | LAYER_BEAMS
	lock_line.update(n)

# камера и герой держат захваченного врага
func _lock_tick(delta: float) -> void:
	if not _lock_valid():
		return
	var tp := _lock_point()
	var en: Node3D = lock_e["node"]
	if lock_mark != null and is_instance_valid(lock_mark):
		lock_mark.pixel_size = 0.004 * plate_k
		lock_mark.global_position = en.global_position + Vector3(0, float(lock_e["h"]) + 0.55, 0)
		lock_mark.offset.y = 0.0
		if lock_e.has("plate_sz") and is_instance_valid(lock_e["plate"]) and (lock_e["plate"] as Label3D).visible:
			# над целью видно имя — стрелка встаёт над ним, а не поверх
			lock_mark.global_position = (lock_e["plate"] as Label3D).global_position
			lock_mark.offset.y = ((lock_e["plate_sz"] as Vector2).y + BAR_H + 4.0) * PLATE_PX / 0.004 + lock_mark.font_size * 0.5
	_lock_turn(tp, delta)

# камера и герой поворачиваются к точке. near — ближе этого наклон камеры уже не растёт (друг маленький и стоит вплотную)
func _lock_turn(tp: Vector3, delta: float, near := 0.5) -> void:
	var d := tp - player.global_position
	var yaw := atan2(-d.x, -d.z)
	# настоящее время (стоп-кадр удара не замораживает камеру); вплотную к цели — мягче, направление там скачет
	var rdt := delta / maxf(0.05, Engine.time_scale)
	var k := minf(1.0, rdt * 10.0) * clampf((Vector2(d.x, d.z).length() - 0.6) / 1.6, 0.15, 1.0)
	if _ro_on():
		player.rotation.y = lerp_angle(player.rotation.y, yaw, k)   # камера как в Ragnarok за целью не крутится
		face_t = maxf(face_t, 0.1)
	elif _orbit_on():
		orb_yaw = lerp_angle(orb_yaw, yaw, k)
		var hd := Vector2(d.x, d.z).length()
		var want_pitch := clampf(-atan2(orb_pos.y - tp.y, maxf(near, hd)) - 0.12, deg_to_rad(CFG.tp_pitch_min), deg_to_rad(CFG.tp_pitch_max))
		orb_pitch = lerp_angle(orb_pitch, want_pitch, k * 0.5)
		face_t = maxf(face_t, 0.1)   # герой смотрит на цель, ходит боком
	else:
		player.rotation.y = lerp_angle(player.rotation.y, yaw, k)
		var e2 := tp - head.global_position
		head.rotation.x = lerp_angle(head.rotation.x, atan2(e2.y, Vector2(e2.x, e2.z).length()), k)

# опыт за врага по разнице уровней (как в WoW): ниже тебя — меньше, выше — больше; «серые» — 10%
func _xp_mul(elvl: int) -> float:
	if not world_on:
		return 1.0
	var wd := _wdef()
	var diff := elvl - _might()
	if diff <= -wd.xp_gray_gap:
		return 0.1
	return clampf(1.0 + float(diff) * wd.xp_level_step, 0.1, 2.0)

# цвет уровня врага: серый (почти без опыта), зелёный (легко), жёлтый (ровня), оранжевый, красный (опасно)
func _lvl_color(elvl: int) -> Color:
	var diff := elvl - _might()
	if diff <= -_wdef().xp_gray_gap:
		return Color(0.62, 0.62, 0.62)
	if diff <= -3:
		return Color(0.45, 0.95, 0.45)
	if diff <= 2:
		return Color(1.0, 0.92, 0.45)
	if diff <= 4:
		return Color(1.0, 0.6, 0.25)
	return Color(1.0, 0.3, 0.25)
