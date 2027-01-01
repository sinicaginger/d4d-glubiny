extends "res://scripts/dungeon/12n5_glades.gd"
# ЗАЧЕМ ДРАТЬСЯ: пройти, приручить, освободить, добыть. Сильнее герой становится от путешествий, за обычных врагов опыта почти нет.
# Все числа и галочка — config/purpose.tres (PurposeDef). Галочка снята — ни одна функция здесь ничего не меняет.
# Опыт считает _xp_worth: его зовёт _gain_xp (10_enemies.gd) и все, кто пишет награду словами, — чтобы слова совпадали с делом.

const PUR_FILE := "res://config/purpose.tres"
const PUR_LAND: Array[String] = ["land", "biome", "place", "tower", "find_seen", "find_done", "way", "cargo", "friend", "tame", "captured", "oil", "glade"]   # здесь важно, насколько трудна земля
const PUR_PLACES: Array[String] = ["village", "shelter", "cave", "ruin", "shrine", "captured", "oil", "glade", "birds", "fuel"]

var _pur_d: PurposeDef
var _pur_md := ""
var _pur_hot_t := 0.0
var _pur_t := 0.0
var _pur_lure_t := 0.0
var _pur_free: Array = []        # поляны, чей хозяин только что пал: стая разбегается в следующем кадре
var _pur_wave := Vector4.ZERO    # волна света: x, z, докуда, где сейчас

func _purpose() -> PurposeDef:
	if _pur_d == null:
		_pur_d = load(PUR_FILE) as PurposeDef if ResourceLoader.exists(PUR_FILE) else PurposeDef.new()
	return _pur_d

func _purpose_on() -> bool:
	return world_on and _purpose().enabled

# ───── ОПЫТ ─────

# сколько опыта стоит дело. amount — сколько записано в настройках самой вещи; per — сколько раз считать долю (у посылки — сотни метров);
# lvl — уровень земли, где это случилось (−1 — где стоит герой). Второй раз подряд ничего не прибавляет
func _xp_worth(kind: String, amount: int, per := -1.0, lvl := -1) -> int:
	if not _purpose_on() or amount <= 0:
		return amount
	var d := _purpose()
	var part := 0.0
	if kind == "cargo":
		if per < 0.0:
			return amount   # посчитано в _cargo_pay
		part = d.cargo_100m * per
	elif kind in ["enabled", "foe"] or not (d.get(kind) is float):
		return amount
	else:
		part = float(d.get(kind))
	if kind in PUR_LAND and surface:
		var at := lvl if lvl >= 0 else _land_level(_cell_of(player.global_position))
		part *= clampf(1.0 + d.land_step * float(at - level), d.land_least, maxf(d.land_least, d.land_most))
	return maxi(amount, int(round(part * float(_xp_need()))))

func _xp_foe_k(e: Dictionary) -> float:
	if not _purpose_on():
		return 1.0
	return _purpose().boss_k if e.has("fboss") or e.has("gboss") or String(e["kind"]) == "boss" else _purpose().kill_k

func _quest_reward_text(q: Dictionary) -> String:
	return "%d зол.%s" % [int(q["gold"]), _xp_txt(_xp_worth("quest", int(q["xp"])))]

# новый друг — большое событие, а не «победа над врагом»
func _cr_befriend(c: Dictionary) -> void:
	var k: CreatureDef = c["def"]
	var was := _cr_friend(k.id)
	super(c)
	if _purpose_on():
		_gain_xp(1, "tame" if was else "friend", k.title)

# впервые пришла в место с названием
func _pur_places() -> void:
	if try_biome != null or _purpose().place <= 0.0:
		return
	var pc := _cell_of(player.global_position)
	for mk: Dictionary in surf_marks:
		var kind := String(mk["kind"])
		var c: Vector2i = mk["cell"]
		if absi(c.x - pc.x) > 20 or absi(c.y - pc.y) > 20 or not kind in PUR_PLACES or c == village_cell or bool(mk.get("hide", false)):
			continue
		if Vector2(pc - c).length() > float(mk.get("radius", 8)):
			continue
		var key := "pl:%s:%s" % [kind, _poi_key(c)]
		if surf_found.has(key):
			continue
		var nm := String(call("_place_title", mk))
		if nm == "":
			continue
		surf_found.append(key)
		_gain_xp(1, "place", nm)

# ───── ПРОЙТИ: еда отвлекает ─────

func _lure_can(e: Dictionary) -> bool:
	if bool(e["aggro"]) or float(e["hp"]) <= 0.0 or e.has("gboss") or e.has("fboss") or e.has("watch") or e.has("escort") or e.has("lab") or not is_instance_valid(e["node"]):
		return false
	var d: EnemyDef = Game.enemy_defs.get(String(e["kind"]))
	return d != null and d.tameable and not String(e["name"]).begins_with("Тень: ")

func _lure_on() -> bool:
	return _purpose_on() and _purpose().lure_foes and surface

func _cr_throw() -> float:
	if _lure_on():
		var pp := player.global_position
		for e: Dictionary in enemies:
			if _lure_can(e) and (e["node"] as Node3D).global_position.distance_to(pp) < _purpose().lure_smell + 10.0:
				return _purpose().lure_throw
	return super()

func _lure_k(e: Dictionary) -> float:
	return _purpose().lure_blind if float(e.get("lure_t", -1.0)) > _t else 1.0

func _lure_tick() -> void:
	var d := _purpose()
	for e: Dictionary in enemies:
		if e.has("lure_t") and float(e["lure_t"]) <= _t:   # доел или еды уже нет
			e.erase("lure_t")
			e.erase("pace")
			e["wander_t"] = 0.0
	for b: Dictionary in _cr_baits:
		if not _cr_alive(b):
			continue
		var bp: Vector3 = b["pos"]
		for e: Dictionary in enemies:
			if not _lure_can(e):
				continue
			var ep := (e["node"] as Node3D).global_position
			var far := Vector2(ep.x - bp.x, ep.z - bp.z).length()
			if far > d.lure_smell or absf(ep.y - bp.y) > 6.0:
				continue
			if not e.has("lure_t"):
				var a := randf() * TAU   # каждый встаёт со своей стороны
				e["lure_at"] = bp + Vector3(cos(a), 0, sin(a)) * randf_range(0.7, 1.4)
				_popup(ep + Vector3(0, float(e["h"]) + 0.3, 0), "чует еду", Color(0.85, 1.0, 0.75))
			e["lure_t"] = _t + 0.8
			e["pace"] = d.lure_pace
			e["wander"] = e["lure_at"]
			e["wander_t"] = 0.8
			if far < 2.2:
				b["t"] = minf(float(b["t"]), d.lure_time)

# ───── ОСВОБОДИТЬ: поляна без хозяина ─────

func _glade_is_free(g: Dictionary) -> bool:
	return _purpose_on() and _purpose().glade_free and not _gl().boss_back and String(g["boss"]) != "" and poi_done.has(String(g["key"]))

# есть ли на этом месте монстры поляны (_glade_at — есть ли сама поляна)
func _glade_busy(p: Vector3) -> bool:
	var g := _glade_at(p)
	return not g.is_empty() and not _glade_is_free(g)

func _glade_note(g: Dictionary) -> String:
	return " · " + _purpose().glade_note if _glade_is_free(g) and _purpose().glade_note != "" else ""

func _glade_words(g: Dictionary) -> String:
	return "%s\n%s" % [(g["def"] as GladeDef).title, _purpose().glade_note] if _glade_is_free(g) else super(g)

# освобождённая раньше: стаи здесь больше не живут, ни свои, ни обычные
func _glade_put(c: Vector2i, def: GladeDef, rng: RandomNumberGenerator) -> void:
	super(c, def, rng)
	if _glade_is_free(mob_glades[-1]):
		_glade_empty(mob_glades[-1])

func _glade_empty(g: Dictionary) -> void:
	for q: Vector2i in _packs:
		_packs[q] = (_packs[q] as Array).filter(func(rec: Dictionary) -> bool: return not is_same(rec.get("glade"), g))

func _glade_boss_down(e: Dictionary) -> void:
	super(e)
	if not _purpose_on():
		return
	var d := _purpose()
	var g: Dictionary = e["gboss"]
	var def: GladeDef = g["def"]
	var pos := _ground((e["node"] as Node3D).global_position)
	if d.boss_mats > 0:
		for md: MaterialDef in _materials().values():
			if md.drop_from.any(func(k: String) -> bool: return k == def.boss or def.mobs.has(k)):
				_drop_item(pos + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.6)), _mat_item(md.id, d.boss_mats))
	if _glade_is_free(g):
		_pur_free.append(g)   # список врагов сейчас перебирают: остальных — в следующем кадре

func _glade_run(g: Dictionary) -> void:
	var d := _purpose()
	var gone: Array = []
	for list: Array in [_packs_live, _packs_q]:
		for i in range(list.size() - 1, -1, -1):
			var rec: Dictionary = list[i]
			if is_same(rec.get("glade"), g):
				gone.append_array(rec["live"])
				list.remove_at(i)
	_glade_empty(g)
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var n: Variant = e["node"]
		if not is_instance_valid(n) or float(e["hp"]) <= 0.0:
			continue
		var mine := gone.any(func(o: Dictionary) -> bool: return is_same(o, e))
		if not mine and not (e.has("small") and Vector2((n as Node3D).global_position.x - g["pos"].x, (n as Node3D).global_position.z - g["pos"].z).length() < float(g["r"]) + 10.0):
			continue
		if is_same(focus_enemy, e):
			focus_enemy = {}
		if is_same(lock_e, e):
			lock_e = {}
		enemies.remove_at(i)
		_pur_flee(n)
	if d.glade_text != "":
		_title(d.glade_text.replace("{boss}", String(g["boss"])).replace("{glade}", (g["def"] as GladeDef).title), 5.0)
	_gain_xp(1, "glade", (g["def"] as GladeDef).title)
	if d.wave:
		var pp := player.global_position
		_pur_wave = Vector4(pp.x, pp.z, float(g["r"]) * 2.0, 0.01)
		_burst(pp + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.45), 30, 7.0)
	_pur_guests(g)
	_hero_save()

# бежит прочь и пропадает вдали
func _pur_flee(n: Node3D) -> void:
	var from := n.global_position
	var up := from.y - _bird_ground(from).y
	var away := from - player.global_position
	away.y = 0.0
	away = (away.normalized() if away.length() > 0.1 else Vector3.FORWARD).rotated(Vector3.UP, randf_range(-0.6, 0.6))
	var far := randf_range(12.0, 18.0)
	var size := n.scale
	var tw := n.create_tween()
	tw.tween_interval(randf_range(0.0, 0.5))
	var real := Vanish.on()
	tw.tween_method(func(k: float) -> void:
		var p := from + away * far * k
		n.global_position = _bird_ground(p) + Vector3(0, up + absf(sin(k * 20.0)) * 0.2, 0)
		if real:
			if k > 0.7:
				Vanish.melt(n, 0.75)
		else:
			n.scale = size * (1.0 - smoothstep(0.75, 1.0, k) * 0.95), 0.0, 1.0, 2.6)
	tw.tween_callback(n.queue_free)

# мирные приходят на освобождённую поляну: не на глазах вплотную, а с краю
func _pur_guests(g: Dictionary) -> void:
	if not _crd().enabled:
		return
	var w := _cr_when()
	var kinds := _cr_all().filter(func(k: CreatureDef) -> bool: return k.often > 0.0 and _cr_time_ok(k, w))
	var left := _purpose().glade_guests
	for t in 80:
		if left <= 0 or kinds.is_empty():
			return
		var p := (g["pos"] as Vector3) + Vector3(1, 0, 0).rotated(Vector3.UP, randf() * TAU) * float(g["r"]) * randf_range(0.5, 1.0)
		var c := _cell_of(p)
		var k: CreatureDef = kinds.pick_random()
		if not _find_free(c) or Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() < 14.0 or not _cr_place_ok(k, c):
			continue
		_cr_births.append([k, p, false, Vector2i(-999, -999)])
		left -= 1

# ───── ДОБЫТЬ ─────

# сколько материала ещё не хватает на самый большой из известных рецептов
func _mat_short(id: String) -> int:
	var most := 0
	for r: RecipeDef in _recipes():
		if _recipe_open(r):
			most = maxi(most, int(_recipe_needs(r).get(id, 0)))
	return most - _mat_count(id)

func _mat_drop(kind: String, pos: Vector3) -> void:
	if not _purpose_on() or not _purpose().drop_sure:
		super(kind, pos)
		return
	for md: MaterialDef in _materials().values():
		if not md.drop_from.has(kind):
			continue
		var short := _mat_short(md.id)
		if short > 0:
			_drop_item(pos, _mat_item(md.id, maxi(_mat_drop_n(md), ceili(float(short) / float(_purpose().drop_kills)))))
		elif randf() < md.drop_chance:
			_drop_item(pos, _mat_item(md.id, _mat_drop_n(md)))

func _new_quest(only: Array = []) -> Dictionary:
	var q := super(only)
	if _purpose_on() and String(q.get("kind", "")) == "hunt" and not q.has("few"):
		q["few"] = true   # просьба могла быть собрана по кругу: второй раз не делим
		q["need"] = mini(int(q["need"]), maxi(2, roundi(float(q["need"]) * _purpose().hunt_k)))
	return q

# бестиарий: знание приходит за пару побед, а друг известен целиком
func _beast_every() -> int:
	return _purpose().know_wins if _purpose_on() else super()

func _beast_step(kind: String) -> int:
	if _purpose_on() and _pd().bestiary and kind != "" and _cr_friend("m:" + kind):
		return _pd().max_steps
	return super(kind)

# ───── КАЖДЫЙ КАДР ─────

func _surf_car_spawn() -> void:
	_pur_free = []
	_pur_wave = Vector4.ZERO
	RenderingServer.global_shader_parameter_set("joy_wave", _pur_wave)
	super()

func _car_frame(delta: float) -> void:
	super(delta)
	if not surface or scr != "play" or player == null:
		return
	_purpose_hot(delta)
	if _pur_wave.w > 0.0:
		_pur_wave.w += 16.0 * delta
		if _pur_wave.w > _pur_wave.z:
			_pur_wave = Vector4.ZERO
		RenderingServer.global_shader_parameter_set("joy_wave", _pur_wave)
	if not _purpose_on():
		return
	while not _pur_free.is_empty():
		_glade_run(_pur_free.pop_front())
	_pur_lure_t -= delta
	if _pur_lure_t <= 0.0:
		_pur_lure_t = 0.3
		if _purpose().lure_foes:
			_lure_tick()
	_pur_t -= delta
	if _pur_t > 0.0:
		return
	_pur_t = 1.0
	_pur_places()
	if _purpose().hint_on and not surf_found.has("hint_glade") and _glade_busy(player.global_position):
		surf_found.append("hint_glade")
		_log(_purpose().hint.replace("{sneak}", CFG.key_sneak).replace("{lure}", _crd().key_lure), Color(0.8, 0.95, 1.0))

# правка файла на ходу; галочку переключили — поляны расставляются заново
func _purpose_hot(delta: float) -> void:
	if not OS.has_feature("editor"):
		return
	_pur_hot_t += delta
	if _pur_hot_t < 1.0:
		return
	_pur_hot_t = 0.0
	var md := FileWatch.md5(PUR_FILE)
	if _pur_md != "" and md != _pur_md:
		var was := _purpose_on() and _purpose().glade_free
		Game.reread(PUR_FILE)
		_pur_d = null
		if was != (_purpose_on() and _purpose().glade_free) and try_biome == null:
			_glade_build()
			_packs_tick(0.0, true)
	_pur_md = md
