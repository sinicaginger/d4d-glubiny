extends "res://scripts/dungeon/12i_shelters.gd"
# МЕСТА ОЖИВАЮТ: каждая отданная посылка что-то меняет в приюте или деревне. Свет → сад и новые жители → место расцвело:
# созревает урожай, есть просьбы, посылки дороже, своя польза. Хуже место не становится никогда.
# Настройки — config/growth.tres (GrowthDef), польза — config/place_perks, новые жители — config/newcomers.
# Счёт хранится у героя в этом мире, рядом с доставками: grow[vi] = {n, light, garden, crop_t, ask, ask_t, …}, время — минуты игры (grow_min).

const GROW_FILE := "res://config/growth.tres"
const PERK_DIR := "res://config/place_perks/"
const NEW_DIR := "res://config/newcomers"

var grow := {}                     # номер места строкой → счёт
var grow_min := 0.0                # сколько минут сыграно в этом мире этим героем
var vigor_t := 0.0                 # крепкий сон: сколько секунд ещё держится бодрость
var _vigor: PlacePerkDef
var _grow_at := {}                 # vi → что построено: {root, cell, pos, места под всё, people, lights, crop}
var _grow_new := 0                 # ступень, на которую место поднялось от этой посылки
var _grow_d: GrowthDef
var _grow_md := ""
var _grow_night := false

func _growth() -> GrowthDef:
	if _grow_d == null:
		_grow_d = load(GROW_FILE) as GrowthDef if ResourceLoader.exists(GROW_FILE) else null
		if _grow_d == null:
			_grow_d = GrowthDef.new()
	return _grow_d

func _grow_on() -> bool:
	return _dlv_on() and _growth().enabled

# ───── СЧЁТ ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	var s: Dictionary = h["dlv"]
	s["grow"] = grow.duplicate(true)
	s["grow_min"] = grow_min
	s["vigor"] = vigor_t

func _hero_load() -> void:
	super()
	var hs: Variant = sv.get("heroes")
	var w: Variant = (hs as Dictionary).get(_hero_id(), {}) if hs is Dictionary else {}
	var s: Dictionary = (w as Dictionary).get("dlv", {}) if w is Dictionary else {}
	grow = (s.get("grow", {}) as Dictionary).duplicate(true)
	grow_min = float(s.get("grow_min", 0.0))
	vigor_t = float(s.get("vigor", 0.0))
	for k: Variant in poi_done:   # носила сюда ещё до того, как места научились оживать
		var key := String(k)
		if key.begins_with("dlv") and key.substr(3).is_valid_int() and not grow.has(key.substr(3)):
			grow[key.substr(3)] = {"n": 1}

func _grow_of(vi: int) -> Dictionary:
	return grow.get(str(vi), {})

# 0 — ещё ничего, 1 — свет, 2 — сад, 3 — расцвело
func _grow_step(vi: int) -> int:
	return _grow_step_n(int(_grow_of(vi).get("n", 0)))

func _grow_step_n(n: int) -> int:
	var d := _growth()
	return 0 if n < d.light_at else (1 if n < d.garden_at else (2 if n < d.bloom_at else 3))

func _grow_gain(c: Dictionary) -> int:
	return 1 + (_growth().kind_bonus if _cargo_def(c).grows > 0 else 0)

func _dlv_done(c: Dictionary) -> void:
	super(c)
	_grow_new = 0
	var vi := int(c["vi"])
	if vi == -2:
		return
	var kind := _cargo_def(c).grows
	var g := _grow_of(vi)
	if kind > 0:
		var f := "light" if kind == 1 else "garden"
		g[f] = int(g.get(f, 0)) + 1
	_grow_add(vi, g, _grow_gain(c))

func _grow_add(vi: int, g: Dictionary, k: int) -> void:
	var was := _grow_step_n(int(g.get("n", 0)))
	g["n"] = int(g.get("n", 0)) + k
	grow[str(vi)] = g
	if not _grow_on():
		return
	var now := _grow_step_n(int(g["n"]))
	if now > was:
		_grow_new = now
		var d := _growth()
		if now == 3:
			g["crop_t"] = grow_min   # первый урожай уже созрел
			g["told"] = true
		var t: String = [d.title_light if d.lantern_on else d.title_smoke, d.title_garden if d.garden else d.title_folk, d.title_bloom][now - 1]
		var pk := _grow_perk(vi)
		_title("%s\n%s" % [_dlv_village(vi), t], 5.0)
		_log("%s: %s" % [_dlv_village(vi), t.to_lower()], Color(0.75, 1.0, 0.7))
		if pk != null and pk.text != "":
			_log(pk.text, Color(0.75, 0.95, 1.0))
		_grow_learn(vi)
	if surface:
		_grow_build(vi, true)

# семена без сада никому не нужны, лампы без фонарей тоже
func _cargo_offered(cd: CargoDef) -> bool:
	var d := _growth()
	return super(cd) and (cd.grows == 0 or cd.to != "any" or (_grow_on() and (d.lantern_on if cd.grows == 1 else d.garden)))

func _dlv_words(vi: int) -> String:
	var t := super(vi)
	if t != "" or _grow_new == 0:   # у приюта на первую посылку свои слова
		return t
	var d := _growth()
	var s: String = [d.say_light if d.lantern_on else d.say_smoke, d.say_garden if d.garden else d.say_folk, d.say_bloom][_grow_new - 1]
	return "\n\n" + s if s != "" else ""

# ───── СВОЯ ПОЛЬЗА ─────

func _grow_perk(vi: int) -> PlacePerkDef:
	if _grow_step(vi) < 3:
		return null
	if vi >= SHELTER_VI:
		var s := _shelter(vi)
		var f := (s["def"] as ShelterDef).perk if not s.is_empty() else ""
		var p := load(PERK_DIR + f + ".tres") as PlacePerkDef if f != "" and ResourceLoader.exists(PERK_DIR + f + ".tres") else null
		return p if p != null and p.enabled else null
	var all := _dir_res(PERK_DIR).filter(func(r: Resource) -> bool: return r is PlacePerkDef and (r as PlacePerkDef).enabled and (r as PlacePerkDef).villages)
	return all[posmod(vi + 1, all.size())] if not all.is_empty() else null

# рецепт места: открывается, как только место расцвело (12m2_craft.gd)
func _grow_learn(vi: int) -> void:
	var pk := _grow_perk(vi)
	var g := _grow_of(vi)
	if pk != null and pk.kind == 1 and pk.recipe != "" and String(g.get("recipe", "")) != pk.recipe and has_method("_recipe_learn"):
		g["recipe"] = pk.recipe
		call("_recipe_learn", pk.recipe)

func _shelter_rest(vi: int) -> void:
	super(vi)
	var pk := _grow_perk(vi) if _grow_on() else null
	if pk != null and pk.kind == 2 and _shelter_lit(vi):
		_vigor = pk
		vigor_t = pk.minutes * 60.0
		_log("%s: %s" % [pk.title, pk.text], Color(0.75, 0.95, 1.0))
		_hero_save()

func _climate_items(items: Array) -> void:
	super(items)
	if vigor_t > 0.0:
		items.append({"text": "Бодрость", "hint": "", "frac": clampf(vigor_t / ((_vigor.minutes if _vigor != null else 15.0) * 60.0), 0.0, 1.0), "col": Color(0.65, 0.95, 0.7)})

# ───── РАЗГОВОР: просьбы, лавка ─────

func _post_open(vi: int) -> void:
	if _grow_on():
		_grow_learn(vi)
	super(vi)

func _post_more(vi: int) -> Array:
	var out := super(vi)
	if not _grow_on() or _grow_step(vi) < 3:
		return out
	var d := _growth()
	var pk := _grow_perk(vi)
	if pk != null and pk.kind == 3:
		out.append([pk.ask, func() -> void: _open_inv(true)])
	var g := _grow_of(vi)
	if not d.asks:
		return out
	var ask: Dictionary = g.get("ask", {})
	if not ask.is_empty() and _materials().has(String(ask["mat"])):
		if _mat_count(String(ask["mat"])) >= int(ask["n"]):
			out.append([d.ask_give.replace("{what}", _ask_what(ask)), _ask_done.bind(vi)])
		else:
			out.append([d.ask_new, _ask_talk.bind(vi)])
	elif grow_min >= float(g.get("ask_t", 0.0)):
		out.append([d.ask_new, _ask_talk.bind(vi)])
	return out

func _ask_what(ask: Dictionary) -> String:
	return "%s ×%d" % [_mat_title(String(ask["mat"])), int(ask["n"])]

func _ask_say(vi: int, t: String) -> void:
	_post_vi = vi
	_post_offers = []
	_post_extra = []
	_post_say("bye", _post_title(), t)

func _ask_talk(vi: int) -> void:
	var d := _growth()
	var g := _grow_of(vi)
	var ask: Dictionary = g.get("ask", {})
	if not ask.is_empty() and _materials().has(String(ask["mat"])):
		_ask_say(vi, d.ask_wait.replace("{what}", _ask_what(ask)).replace("{have}", str(_mat_count(String(ask["mat"])))))
		return
	var all := d.ask_mats.filter(func(id: String) -> bool: return _materials().has(id))
	var fit := all.filter(func(id: String) -> bool: return _mat_level(_materials()[id]) <= level + 3)
	if fit.is_empty():
		fit = all
	if fit.is_empty():
		_ask_say(vi, d.ask_none)
		return
	ask = {"mat": fit.pick_random(), "n": randi_range(d.ask_n.x, maxi(d.ask_n.x, d.ask_n.y))}
	g["ask"] = ask
	_ask_say(vi, d.ask_say.replace("{what}", _ask_what(ask)))
	_hero_save()

func _ask_done(vi: int) -> void:
	var d := _growth()
	var g := _grow_of(vi)
	var ask: Dictionary = g.get("ask", {})
	if ask.is_empty() or _mat_count(String(ask["mat"])) < int(ask["n"]):
		return
	_mat_take(String(ask["mat"]), int(ask["n"]))
	g.erase("ask")
	g["ask_t"] = grow_min + d.ask_minutes
	var k := 1.0 + d.ask_level * float(level - 1)
	var gold := int(round(float(d.ask_gold) * k))
	var xp := _xp_worth("ask", int(round(float(d.ask_xp) * k)))
	sv["gold"] = int(sv.get("gold", 0)) + gold
	_log_reward("ask", _mat_title(String(ask["mat"])), "%d зол., %d опыта" % [gold, xp])
	Audio.play("quest_turn_in")
	_grow_add(vi, g, 1)
	_ask_say(vi, d.ask_thanks)
	if xp > 0:
		_gain_xp(xp, "ask", _mat_title(String(ask["mat"])), true)
	_recalc()
	_quest_hud()
	_hero_save()

# ───── ПОСЫЛКИ: в знакомое место и подороже ─────

# «any» — в любую деревню или приют
func _dlv_places(kind: String, skip_vi := -9) -> Array:
	return super("village", skip_vi) + super("shelter", skip_vi) if kind == "any" else super(kind, skip_vi)

func _dlv_make_offers(from: Vector2i, vi: int, n: int) -> Array:
	var out := super(from, vi, n)
	if not _grow_on() or vi == -9:
		return out
	var d := _growth()
	if d.old_offer and not out.is_empty() and not out.any(func(c: Dictionary) -> bool: return int(_grow_of(int(c["vi"])).get("n", 0)) > 0):
		var old := _grow_known(from, vi)
		var young := old.filter(func(o: Dictionary) -> bool: return _grow_step(int(o["vi"])) < 3)   # сначала те, кому ещё расти
		if not young.is_empty():
			old = young
		if not old.is_empty():
			var o: Dictionary = old[hash([dlv_n, vi]) % old.size()]
			for i in range(out.size() - 1, -1, -1):
				var to := _cargo_def(out[i]).to
				if to == "any" or to == ("shelter" if int(o["vi"]) >= SHELTER_VI else "village"):
					out[i] = _cargo_new(String(out[i]["id"]), o)
					break
	if _grow_step(vi) == 3 and d.bloom_pay > 1.0:
		for c: Dictionary in out:
			c["bonus"] = d.bloom_pay
	return out

# знакомые места, до которых отсюда не слишком далеко и есть дорога
func _grow_known(from: Vector2i, vi: int) -> Array:
	var d := _dlv()
	var hi := (minf(d.foot_dist, d.dist_max) if _dlv_early() else d.dist_max) * d.way_far
	var out: Array = []
	for o: Dictionary in _dlv_places("any", vi):
		o["dist"] = Vector2((o["cell"] as Vector2i) - from).length() * CELL
		if int(_grow_of(int(o["vi"])).get("n", 0)) > 0 and float(o["dist"]) >= _dist_lo() * 0.6 and float(o["dist"]) <= hi \
				and (not d.way_dry or _dry_ok(o["cell"])) and (not d.way_dry or not _dlv_early() or _way_fair(from, o["cell"])):
			out.append(o)
	return out

func _cargo_pay(c: Dictionary, hp: float) -> Vector2i:
	var p := super(c, hp)
	var k := float(c.get("bonus", 1.0))
	return Vector2i(int(round(float(p.x) * k)), int(round(float(p.y) * k)))

func _cargo_card(c: Dictionary, from: Vector2i, who: String) -> Dictionary:
	var card := super(c, from, who)
	var t := _grow_hint(c) if _grow_on() else ""
	if t != "":
		card["task"] = String(card["task"]) + "\n" + t
	return card

func _grow_hint(c: Dictionary) -> String:
	var d := _growth()
	var out: Array[String] = []
	if float(c.get("bonus", 1.0)) > 1.0:
		out.append(d.card_dear)
	var vi := int(c["vi"])
	if vi != -2:
		var n := int(_grow_of(vi).get("n", 0))
		match _grow_step_n(n):
			0: out.append(d.card_light if d.lantern_on else d.card_smoke)
			1: out.append((d.card_garden if d.garden else d.card_folk).replace("{n}", str(d.garden_at - n)))
			2: out.append(d.card_bloom.replace("{n}", str(d.bloom_at - n)))
		if _cargo_def(c).grows > 0 and d.kind_bonus > 0 and _grow_step_n(n) < 3:
			out.append(d.card_kind)
	return " ".join(out.filter(func(s: String) -> bool: return s != ""))

# ───── ПОСТРОИТЬ ─────

func _surf_car_spawn() -> void:
	_grow_at.clear()
	super()
	if not _grow_on():
		return
	_grow_night = _is_night()
	for p: Dictionary in _posts:
		if _grow_step(int(p["vi"])) > 0:
			_grow_build(int(p["vi"]), false)
			Loading.tick()

# места под всё разом: место растёт дальше, а то, что уже стоит, не переезжает
func _grow_plan(vi: int) -> Dictionary:
	for p: Dictionary in _posts:
		if int(p["vi"]) != vi:
			continue
		var c: Vector2i = p["cell"]
		var out := {"cell": c, "pos": p["pos"], "people": [], "lights": []}
		var rng := _own_rng(c, 501)
		var near: Array[Vector2] = []
		for it: Dictionary in interacts:
			var q: Vector3 = it["pos"]
			if absf(q.x - _cc(c).x) < 40.0 and absf(q.z - _cc(c).z) < 40.0:
				near.append(Vector2(q.x, q.z))
		var free: Array = []
		for dy in range(-14, 15):
			for dx in range(-14, 15):
				var q := c + Vector2i(dx, dy)
				var bad := _grow_fit(q, c, near)
				if bad >= 0.0:
					free.append([Vector2(dx, dy).length() + rng.randf() * 2.5 + bad, q])
		free.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		var d := _growth()
		var taken: Array[Vector2i] = []
		var pick := func(n: int, from: float, to: float, gap: float) -> Array[Vector2i]:
			var got: Array[Vector2i] = []
			for e: Array in free:
				if got.size() >= n:
					break
				var q: Vector2i = e[1]
				var r := Vector2(q - c).length()
				if r < from or r > to or taken.any(func(o: Vector2i) -> bool: return Vector2(o - q).length() < gap):
					continue
				got.append(q)
				taken.append(q)
			return got
		out["stove"] = pick.call(1 if vi < SHELTER_VI else 0, 2.0, 12.0, 0.0)
		out["crop"] = pick.call(1, 2.0, 12.0, 2.5)
		out["lanterns"] = pick.call(mini(d.lanterns, d.lanterns_max), 2.0, 12.0, 2.5)
		out["folk"] = pick.call(maxi(d.folk_garden, d.folk_bloom), 2.5, 12.0, 1.9)
		out["beds"] = pick.call(d.beds_max, 2.5, 13.0, 1.9)
		(out["lanterns"] as Array).append_array(pick.call(d.lanterns_max - d.lanterns, 2.0, 14.0, 2.5))
		out["trees"] = pick.call(d.trees, 4.0, 15.0, 2.3)
		return out
	return {}

# насколько клетка неудобна: 0 — ровная и пустая, больше — склон или под деревом (берём, если лучше нет), −1 — нельзя
func _grow_fit(q: Vector2i, c: Vector2i, near: Array[Vector2]) -> float:
	if not _inb(q.x - 1, q.y - 1) or not _inb(q.x + 1, q.y + 1) or not _walk(q) or pool_map[_idx(q.x, q.y)] == 1 or surf_road[_idx(q.x, q.y)] != 0:
		return -1.0
	var bad := 0.0
	var k := String(surf_props.get(q, ""))
	if k == "under_tree" or k == "near_rock":
		bad = 5.0
	elif k != "" and k != "square":
		return -1.0
	var h := _fh(q)
	if absf(h - _fh(c)) > 4.0:
		return -1.0
	for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var step := absf(_fh(q + n) - h)
		if step > 1.1:
			return -1.0
		if step > 0.6:
			bad += 4.0
	var p := Vector2(_cc(q).x, _cc(q).z)
	for o in near:
		if o.distance_to(p) < 2.6:
			return -1.0
	return bad if Vector2(q - start_cell).length() > 2.0 else -1.0

func _grow_clear(vi: int) -> void:
	var a: Dictionary = _grow_at.get(vi, {})
	if a.is_empty():
		return
	for l: Array in a.get("mms", []):   # чтобы список одинаковых растений не держал снятое
		(l[0] as Array).erase(l[1])
	a["mms"] = []
	a["lights"] = []
	a["bare"] = []
	if is_instance_valid(a.get("root")):
		(a["root"] as Node).queue_free()
	for i in range(interacts.size() - 1, -1, -1):
		if String(interacts[i]["kind"]) == "crop" and int(interacts[i]["vi"]) == vi:
			interacts.remove_at(i)
	cur_interact = {}

func _grow_build(vi: int, fresh: bool) -> void:
	if not _grow_at.has(vi):
		var plan := _grow_plan(vi)
		if plan.is_empty():
			return
		_grow_at[vi] = plan
	_grow_clear(vi)
	var a: Dictionary = _grow_at[vi]
	var d := _growth()
	var g := _grow_of(vi)
	var step := _grow_step(vi)
	var root := Node3D.new()
	world_root.add_child(root)
	a["root"] = root
	if step < 1:
		return
	var plants := {}   # id → [Transform3D]
	var glow: Array[Transform3D] = []
	var seen: Array[Vector3] = []
	var bare: Array = [[a["pos"], 2.2]]   # где трава вытоптана: [место, радиус]
	a["bare"] = bare
	var solid := func(at: Vector3, sz: Vector3) -> void: _static_box(at, sz).reparent(root)
	_vox_begin()
	# фонари
	var wood := _dlv().post_wood
	var n := mini(d.lanterns_max, d.lanterns + d.lanterns_more * int(g.get("light", 0))) if d.lantern_on else 0
	for q: Vector2i in (a["lanterns"] as Array).slice(0, n):
		var p := _grow_pt(q)
		var to := Vector2(a["cell"] - q)
		var s := Vector3(signf(to.x), 0, 0) if absf(to.x) > absf(to.y) else Vector3(0, 0, signf(to.y))
		_grow_box(p, Vector3(0, -0.4, 0), Vector3(0.14, 2.7, 0.14), wood.darkened(0.15))
		_grow_box(p, s * 0.25 + Vector3(0, 2.2, 0), Vector3(0.1, 0.1, 0.1) + s.abs() * 0.55, wood.darkened(0.15))
		_grow_box(p, s * 0.45 + Vector3(0, 2.1, 0), Vector3(0.3, 0.06, 0.3), Color(0.2, 0.2, 0.22))
		var lp := p + s * 0.45 + Vector3(0, 1.93, 0)
		glow.append(Transform3D(Basis(), lp))
		if (a["lights"] as Array).size() < d.lantern_lights:
			var l := _find_lamp(root, 0.0, d.lantern_color, 1.8, 9.0)
			l.position = lp - Vector3(0, 0.1, 0)
			(a["lights"] as Array).append(l)
		surf_props[q] = "grow"
		seen.append(p)
		bare.append([p, 0.6])
	# печка под открытым небом: у приюта труба своя
	var smoke_at := Vector3.INF
	for q: Vector2i in a["stove"]:
		var p := _grow_pt(q)
		_rl_as("stone")
		_grow_box(p, Vector3(0, -0.4, 0), Vector3(1.3, 0.75, 1.1), Color(0.5, 0.47, 0.44))
		_grow_box(p, Vector3(0, 0.35, 0), Vector3(1.1, 0.8, 0.95), Color(0.68, 0.52, 0.42))
		_grow_box(p, Vector3(0.25, 1.15, 0), Vector3(0.36, 1.3, 0.36), Color(0.5, 0.42, 0.38))
		_rl_as()
		_grow_box(p, Vector3(-0.15, 0.45, 0.46), Vector3(0.42, 0.36, 0.06), Color(0.12, 0.08, 0.07))
		glow.append(Transform3D(Basis.from_scale(Vector3(1.0, 0.6, 0.25)), p + Vector3(-0.15, 0.58, 0.49)))
		solid.call(p + Vector3(0, 0.7, 0), Vector3(1.3, 1.5, 1.1))
		smoke_at = p + Vector3(0.25, 2.4, 0)
		bare.append([p + Vector3(0, 0, 0.5), 1.5])
		surf_props[q] = "grow"
	var sh := _shelter(vi)
	if not sh.is_empty() and (sh["def"] as ShelterDef).own_model == null:
		var face: Vector3 = sh["face"]
		smoke_at = _dlv_at(sh["cell"]) + Vector3(-face.z, 0, face.x) * 1.5 + face * -1.4 + Vector3(0, 3.8, 0)
	# грядки: семена дают их сразу, даже если до сада ещё далеко
	n = (d.beds if step >= 2 else 0) + (d.beds_more if step >= 3 else 0) + d.beds_more * int(g.get("garden", 0))
	if not d.garden:
		n = 0
	var rng := _own_rng(a["cell"], 502)
	var crops := _crop_ids(vi)
	var grows := crops.filter(func(id: String) -> bool: return (_materials()[id] as MaterialDef).plant > 0) + d.flower_kinds.filter(func(id: String) -> bool: return _materials().has(id))
	for q: Vector2i in (a["beds"] as Array).slice(0, mini(n, d.beds_max)):
		var p := _grow_pt(q)
		var along := rng.randf() < 0.5
		var sz := Vector3(1.8, 0.3, 1.1) if along else Vector3(1.1, 0.3, 1.8)
		_grow_box(p, Vector3(0, -0.35, 0), sz + Vector3(0, 0.25, 0), wood)
		_grow_box(p, Vector3(0, 0.2, 0), sz * Vector3(0.88, 0, 0.88) + Vector3(0, 0.05, 0), Color(0.26, 0.17, 0.11))
		var id := String(grows[rng.randi() % grows.size()]) if not grows.is_empty() else ""
		for k in 8:
			var o := Vector3((float(k % 4) - 1.5) * 0.4, 0.24, (float(k / 4) - 0.5) * 0.45)
			if not along:
				o = Vector3(o.z, o.y, o.x)
			o += Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06))
			_grow_plant(plants, id, p + o, rng.randf() * TAU, rng.randf_range(0.6, 0.85))
		surf_props[q] = "grow"
		seen.append(p)
		bare.append([p, 1.5])
	# молодые деревья
	if step >= 3 and d.garden:
		for q: Vector2i in a["trees"]:
			var p := _grow_pt(q)
			_rl_as("wood")
			_grow_box(p, Vector3(0, -0.4, 0), Vector3(0.24, 2.2, 0.24), Color(0.42, 0.3, 0.2))
			_rl_as("plain")
			var leaf := Color(0.38, 0.6, 0.3).lerp(Color(0.95, 0.72, 0.78), 0.55 * rng.randf())
			_vox_blob(p + Vector3(0, 2.4, 0), Vector3(1.0, 0.85, 1.0), leaf, rng)
			_vox_blob(p + Vector3(rng.randf_range(-0.4, 0.4), 3.0, rng.randf_range(-0.4, 0.4)), Vector3(0.65, 0.55, 0.65), leaf.lightened(0.1), rng)
			_rl_as()
			solid.call(p + Vector3(0, 1.0, 0), Vector3(0.3, 2.0, 0.3))
			surf_props[q] = "grow"
			seen.append(p)
	# стол, на котором ждёт урожай
	var crop_at := Vector3.INF
	if step >= 3:
		for q: Vector2i in a["crop"]:
			crop_at = _grow_pt(q)
			_grow_box(crop_at, Vector3(0, 0.55, 0), Vector3(1.3, 0.1, 0.8), wood.lightened(0.1))
			for sx: float in [-0.55, 0.55]:
				_grow_box(crop_at, Vector3(sx, -0.3, 0), Vector3(0.12, 0.85, 0.7), wood.darkened(0.2))
			bare.append([crop_at, 1.7])
			solid.call(crop_at + Vector3(0, 0.3, 0), Vector3(1.3, 0.7, 0.8))
			surf_props[q] = "grow"
	var mi := _vox_flush(root)
	if mi != null:
		_grow_far(root, d.far)
	if not glow.is_empty():
		_grow_glow(root, glow)
	if smoke_at != Vector3.INF and d.smoke and d.smoke_height > 0.0:
		var hold := Node3D.new()
		hold.position = smoke_at - Vector3(0, 0.9, 0)
		root.add_child(hold)
		var col := Color(0.86, 0.86, 0.88)
		_smoke_add(hold, d.smoke_height, col, false, _find_smoke_cubes.bind(d.smoke_height, col))
	if step >= 2:
		if d.garden:
			_grow_flowers(a, plants, mini(d.flowers_max, d.flowers * (int(g["n"]) - d.garden_at + 1)))
		_grow_flies(a, root)
	_grow_plants(a, root, plants)
	if crop_at != Vector3.INF:
		a["basket"] = _grow_basket(root, crop_at + Vector3(0, 0.65, 0), crops)
		interacts.append({"kind": "crop", "pos": crop_at + Vector3(0, 0.9, 0), "vi": vi, "node": a["basket"]})
	_grow_people(vi, a, 0 if step < 2 else (d.folk_garden if step == 2 else d.folk_bloom))
	for w: Dictionary in a["people"]:
		bare.append([w["npc"]["pos"], 1.0])
	_fire_grass = true   # траву уберёт _fire_tick, разом для всех
	_grow_show(vi)
	if fresh:
		for p in seen:
			_burst(p + Vector3(0, 0.8, 0), Color(0.75, 1.0, 0.6), 6, 2.0)
		Audio.play("quest_done")

func _grow_pt(q: Vector2i) -> Vector3:
	var p := _cc(q)
	p.y = _surf_h(p)
	return p

# at — середина низа ящика относительно p
func _grow_box(p: Vector3, at: Vector3, sz: Vector3, col: Color) -> void:
	var o := p + at
	_vox_box(o - Vector3(sz.x, 0, sz.z) * 0.5, o + Vector3(sz.x * 0.5, sz.y, sz.z * 0.5), col)

func _grow_far(n: Node, m: float) -> void:
	for v: Node in n.find_children("*", "GeometryInstance3D", true, false):
		(v as GeometryInstance3D).visibility_range_end = m

# огни фонарей одним мешем: их видно издалека и сквозь дымку
func _grow_glow(root: Node3D, at: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.24, 0.3, 0.24)
	mm.mesh = bm
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := _mat(_growth().lantern_color, 3.0)
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = _growth().far_light
	root.add_child(mi)

func _grow_plant(plants: Dictionary, id: String, p: Vector3, turn: float, k: float) -> void:
	if id == "":
		return
	if not plants.has(id):
		plants[id] = []
	(plants[id] as Array).append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * k), p))

# цветы вокруг: чем больше посылок, тем их больше. Прежние остаются на своих местах
func _grow_flowers(a: Dictionary, plants: Dictionary, n: int) -> void:
	var kinds := _growth().flower_kinds.filter(func(id: String) -> bool: return _materials().has(id))
	if kinds.is_empty():
		return
	var rng := _own_rng(a["cell"], 503)
	var o := _cc(a["cell"])
	var clump := Vector2.ZERO
	var id := ""
	var got := 0
	for t in n * 6:
		if got >= n:
			return
		if t % 7 == 0:   # растут куртинками
			clump = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 20.0)
			id = String(kinds[rng.randi() % kinds.size()])
		var q := clump + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.2, 1.6)
		var p := Vector3(o.x + q.x, 0, o.z + q.y)
		var turn := rng.randf() * TAU
		var k := rng.randf_range(0.9, 1.4)
		var c := _cell_of(p)
		if not _inb(c.x, c.y) or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1 or surf_road[_idx(c.x, c.y)] != 0 or not String(surf_props.get(c, "")) in ["", "square", "near_rock", "under_tree"]:
			continue
		p.y = _surf_h(p)
		if absf(p.y - o.y) > 5.0 or absf(_surf_raw(p.x + 0.7, p.z) - _surf_raw(p.x - 0.7, p.z)) > 1.2 or absf(_surf_raw(p.x, p.z + 0.7) - _surf_raw(p.x, p.z - 0.7)) > 1.2:
			continue   # не на обрыве
		_grow_plant(plants, id, p, turn, k)
		got += 1

func _grow_plants(a: Dictionary, root: Node3D, plants: Dictionary) -> void:
	a["mms"] = []
	for id: String in plants:
		var md: MaterialDef = _materials()[id]
		var key := "%s#0" % id
		if not _plant_meshes.has(key):
			_plant_meshes[key] = _plant_mesh(md, key)
		if not _rl_items.has("plant|" + key):
			_rl_item("plant|" + key, func() -> Array: return [_plant_mesh(md, key)], md.title)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _plant_meshes[key]
		var at: Array = plants[id]
		mm.instance_count = at.size()
		for i in at.size():
			mm.set_instance_transform(i, at[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = _growth().far
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var list: Array = _rl_items["plant|" + key]["sets"][0]
		list.append(mm)   # вид «кубики или как в жизни» переключается вместе со всеми
		(a["mms"] as Array).append([list, mm])

func _grow_flies(a: Dictionary, root: Node3D) -> void:
	var n := _growth().fireflies
	if n <= 0:
		return
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.09
	sm.radial_segments = 6
	sm.rings = 3
	var ff: MultiMeshInstance3D = call("_oil_swarm", root, n, sm, 1, Color(0.85, 1.0, 0.45), 6.0)
	ff.position = _grow_pt(a["cell"]) + Vector3(0, 0.6, 0)
	ff.visibility_range_end = 120.0
	var rng := _own_rng(a["cell"], 504)
	for i in n:
		ff.multimesh.set_instance_transform(i, Transform3D())
		ff.multimesh.set_instance_custom_data(i, Color(rng.randf_range(3.0, 16.0), rng.randf(), rng.randf_range(-0.06, 0.06), rng.randf_range(0.5, 2.4)))
	a["flies"] = ff

func _grow_basket(root: Node3D, p: Vector3, crops: Array) -> Node3D:
	var b := Node3D.new()
	b.position = p
	root.add_child(b)
	var wick := Color(0.66, 0.48, 0.28)
	for k in 2:
		var o := Vector3(-0.3 + 0.6 * float(k), 0, 0)
		_mesh_box(b, o + Vector3(0, 0.14, 0), Vector3(0.48, 0.28, 0.48), wick.darkened(0.1 * float(k)))
		var md: MaterialDef = _materials()[crops[k % crops.size()]] if not crops.is_empty() else null
		var col := (md.plant_color if md.plant > 0 else md.tint) if md != null else Color(0.5, 0.7, 0.3)
		for i in 5:
			_mesh_box(b, o + Vector3(-0.12 + 0.12 * float(i % 3), 0.31 + 0.05 * float(i % 2), -0.1 + 0.2 * float(i / 3)), Vector3.ONE * 0.16, col.lightened(0.08 * float(i % 3)))
	_grow_far(b, _growth().far)
	return b

# новые жители: обычные люди с именем и парой слов, дел не поручают
func _grow_people(vi: int, a: Dictionary, n: int) -> void:
	var defs := _dir_res(NEW_DIR + "/").filter(func(r: Resource) -> bool: return r is VillagerDef and (r as VillagerDef).enabled)
	# без сада нет садовника, без фонарей фонарщика
	var idle := [] if _growth().garden else ["01_sadovnik"]
	if not _growth().lantern_on:
		idle.append("04_fonarshchik")
	defs = defs.filter(func(r: Resource) -> bool: return not idle.has(r.resource_path.get_file().get_basename()))
	var people: Array = a["people"]
	if defs.is_empty():
		return
	n = mini(n, mini(defs.size(), (a["folk"] as Array).size()))
	while people.size() < n:
		var k := people.size()
		var q: Vector2i = a["folk"][k]
		var p := _grow_pt(q)
		var face := ((a["pos"] as Vector3) - p) * Vector3(1, 0, 1)
		face = face.normalized() if face.length() > 0.1 else Vector3.FORWARD
		var rng := _own_rng(q, 505)
		var who := _npc_make(defs[posmod(vi + k, defs.size())], p, face, rng, rng.randf() < 0.5, _dlv_village(vi))
		var it := {"kind": "npc", "pos": p + Vector3(0, 1.0, 0), "node": who["node"], "npc": who["id"]}
		interacts.append(it)
		surf_props[q] = "npc"
		people.append({"npc": who, "it": it, "body": world_root.get_child(-1)})   # последним житель ставит своё тело

func _grow_off() -> void:
	for vi: int in _grow_at:
		_grow_clear(vi)
		for w: Dictionary in _grow_at[vi]["people"]:
			for i in range(interacts.size() - 1, -1, -1):
				if is_same(interacts[i], w["it"]):
					interacts.remove_at(i)
			for i in range(village_npcs.size() - 1, -1, -1):
				if is_same(village_npcs[i], w["npc"]):
					village_npcs.remove_at(i)
			for nd: Variant in [w["npc"]["node"], w["body"]]:
				if is_instance_valid(nd):
					(nd as Node).queue_free()
		for k: String in ["stove", "crop", "lanterns", "folk", "beds", "trees"]:
			for q: Vector2i in _grow_at[vi][k]:
				if String(surf_props.get(q, "")) in ["grow", "npc"]:
					surf_props.erase(q)
	_grow_at.clear()

# ───── УРОЖАЙ ─────

# что растёт в этом месте: два своих вида и ещё один, если земля жаркая или холодная
func _crop_ids(vi: int) -> Array:
	var d := _growth()
	var has := func(id: String) -> bool: return _materials().has(id)
	var all := d.crop_mats.filter(has)
	if not d.garden:   # на столе с урожаем цветов тоже нет
		all = all.filter(func(id: String) -> bool: return not d.flower_kinds.has(id))
	var out: Array = []
	for k in mini(2, all.size()):
		out.append(all[posmod(vi + 1 + k, all.size())])
	if _grow_at.has(vi):
		var cl := _surf_biome_at(_grow_at[vi]["cell"]).climate
		if cl > 0.3:
			out.append_array(d.crop_desert.filter(has))
		elif cl < -0.3:
			out.append_array(d.crop_snow.filter(has))
	return out

func _crop_ripe(vi: int) -> bool:
	return _grow_step(vi) == 3 and grow_min >= float(_grow_of(vi).get("crop_t", 0.0))

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "crop":
		return super(it)
	return "[E] " + _growth().crop_take if _crop_ripe(int(it["vi"])) else _growth().crop_wait

func _interact() -> void:
	if String(cur_interact.get("kind", "")) == "crop":
		_crop_take(int(cur_interact["vi"]))
		return
	super()

func _crop_take(vi: int) -> void:
	if not _crop_ripe(vi):
		return
	var d := _growth()
	var g := _grow_of(vi)
	if not g.has("left"):   # в сумку влезло не всё — остальное ждёт в корзине
		var left := {}
		for id: String in _crop_ids(vi):
			left[id] = int(left.get(id, 0)) + randi_range(d.crop_n.x, maxi(d.crop_n.x, d.crop_n.y))
		var pk := _grow_perk(vi)
		if pk != null and pk.kind == 0:
			for id: String in pk.mats:
				if _materials().has(id):
					left[id] = int(left.get(id, 0)) + randi_range(pk.mats_n.x, maxi(pk.mats_n.x, pk.mats_n.y))
		if pk != null and pk.kind == 4:
			torches += pk.torches
			sv["gold"] = int(sv.get("gold", 0)) + pk.gold
			_log("%s: %s" % [pk.title, ", ".join(([("факелы ×%d" % pk.torches)] if pk.torches > 0 else []) + ([("%d зол." % pk.gold)] if pk.gold > 0 else []))], Color(1.0, 0.85, 0.5))
		g["left"] = left
	var at: Vector3 = (cur_interact.get("pos", player.global_position) as Vector3) + Vector3(0, 0.5, 0)
	var left: Dictionary = g["left"]
	for id: String in left.keys():
		if not _materials().has(id) or _add_to_inv(_mat_item(id, int(left[id]))):
			if _materials().has(id):
				_popup(at, "+ %s ×%d" % [_mat_title(id), int(left[id])], Color(0.8, 1.0, 0.8))
				_log("Собрано: %s ×%d" % [_mat_title(id), int(left[id])], Color(0.8, 1.0, 0.8))
				at.y += 0.35
			left.erase(id)
	Audio.play("gather", player.global_position)
	if left.is_empty():
		g.erase("left")
		g.erase("told")
		g["crop_t"] = grow_min + d.crop_minutes
	else:
		_say("Инвентарь полон!", 1.5)
	_grow_show(vi)
	_quest_hud()
	_recalc()
	_hero_save()

# корзины — когда созрело, светлячки и свет фонарей — ночью
func _grow_show(vi: int) -> void:
	var a: Dictionary = _grow_at.get(vi, {})
	if a.is_empty():
		return
	var night := _is_night()
	if is_instance_valid(a.get("basket")):
		(a["basket"] as Node3D).visible = _crop_ripe(vi)
	if is_instance_valid(a.get("flies")):
		(a["flies"] as Node3D).visible = night
	for l: OmniLight3D in a["lights"]:
		l.visible = night

# ───── ВРЕМЯ ИДЁТ ─────

func _goals_tick(delta: float) -> void:
	super(delta)
	if not world_on:
		return
	grow_min += delta / 60.0
	if vigor_t > 0.0:
		vigor_t = maxf(0.0, vigor_t - delta)
		stamina = minf(MAX_STAMINA, stamina + (_vigor.stamina if _vigor != null else 4.0) * delta)
	if _dlv_t != 0.0:   # раз в полсекунды, вместе с доставкой
		return
	var night := _is_night()
	var turn := night != _grow_night
	_grow_night = night
	if not _grow_on():
		return
	for k: String in grow:
		var vi := int(k)
		var g: Dictionary = grow[k]
		if _grow_step(vi) < 3:
			continue
		if turn and not night and _growth().crop_morning:
			g["crop_t"] = minf(float(g.get("crop_t", 0.0)), grow_min)
		if not g.has("told") and _crop_ripe(vi):
			g["told"] = true
			if _posts.any(func(p: Dictionary) -> bool: return int(p["vi"]) == vi):
				_log(_growth().ripe.replace("{place}", _dlv_village(vi)), Color(0.75, 1.0, 0.7))
			_grow_show(vi)
	if turn and surface:
		for vi: int in _grow_at:
			_grow_show(vi)

# growth.tres поправили при запущенной игре
func _dlv_hot() -> void:
	super()
	if not OS.has_feature("editor"):
		return
	var md := FileAccess.get_md5(GROW_FILE)
	if _grow_md != "" and md != _grow_md:
		var nd := Game.reread(GROW_FILE) as GrowthDef
		if nd != null:
			_grow_d = nd
		if surface:
			_grow_off()
			if _grow_on():
				for p: Dictionary in _posts:
					if _grow_step(int(p["vi"])) > 0:
						_grow_build(int(p["vi"]), false)
	_grow_md = md

# ───── КАРТА: сколько ступеней прошло место, где созрел урожай ─────

func _delivery_map(origin: Vector2, px: float, clip: Rect2) -> void:
	super(origin, px, clip)
	if not _grow_on() or not surface or not _growth().on_map:
		return
	for p: Dictionary in _posts:
		var vi := int(p["vi"])
		var st := _grow_step(vi)
		if st == 0 or (st < 3 and not big_map):
			continue
		var at := origin + (Vector2(p["cell"] as Vector2i) + Vector2(0.5, 0.5)) * px
		if not clip.has_point(at) or (not big_map and at.distance_to(clip.get_center()) > clip.size.x * 0.5 - 4.0):
			continue
		if big_map:
			for k in 3:
				var q := at + Vector2(float(k - 1) * 8.0, 17.0)
				overlay.draw_circle(q, 3.6, Color(0, 0, 0, 0.7))
				overlay.draw_circle(q, 2.4, Color(1.0, 0.82, 0.4) if k < st else Color(0.45, 0.45, 0.45))
		if _crop_ripe(vi):
			var q := at + (Vector2(12.0, -10.0) if big_map else Vector2(6.0, -5.0))
			overlay.draw_circle(q, 5.5 if big_map else 3.5, Color(0, 0, 0, 0.7))
			overlay.draw_circle(q, 4.0 if big_map else 2.3, Color(0.5, 1.0, 0.45))
