extends "res://scripts/dungeon/12z9m_fire_night.gd"
# СТИХИИ СВЯЗЫВАЮТ ВСЁ. Правила и числа — config/mix.tres (MixDef), из чего враг и вещь — поле made в config/enemies и config/loot.
# Один вход на всех: _mx_touch(кто, стихия, удар) — огонь, вода, земля или гроза коснулись врага. Меч, стрела, друг, горящая трава,
# удар молнии с неба — всё приходит сюда, поэтому новое оружие, друг или враг встраиваются сами.
# Состояния врага: e["mx_wet"], e["mx_soak"], e["mx_earth"] — до какого времени (_t) мокрый, потушен, заземлён. Горит — burn_t, замёрз — лёд друзей (GF_ICE).
# Вид — scripts/common/mix_fx.gd и пламя из 12n4e_friend_spark.gd.

const MIX_FILE := "res://config/mix.tres"
const MX_SEE := 45.0          # дальше этого от героя никто не мокнет и не тлеет, м
const MX_TICK := 0.25

var _mix_d: MixDef
var _mfx: MixFx
var _mx_ask := 0              # стихия друга, который бьёт умением
var _mx_t := 0.0
var _mx_beat := 0
var _mx_hero := -99.0         # до какого времени герой мокрый
var _mx_was_in := false       # герой был в воде
var _mx_shock_t := -99.0
var _mx_raw := 0.0            # дождь над миром, 0…1
var _mx_news := {}            # что случилось рядом с героем → когда (подсказки, 13e1_notes.gd)

func _mix() -> MixDef:
	if _mix_d == null:
		_mix_d = load(MIX_FILE) as MixDef if ResourceLoader.exists(MIX_FILE) else MixDef.new()
	return _mix_d

func _mx_on() -> bool:
	return _mix().enabled

func _mx_fx() -> MixFx:
	if not is_instance_valid(_mfx) or _mfx.is_queued_for_deletion():
		_mfx = MixFx.new()
		_mfx.name = "MixFx"
		world_root.add_child(_mfx)
	return _mfx

func _fx_list() -> Array:
	return super() + MixFx.warm_list()

func _mx_tell(what: String, at: Vector3) -> void:
	if at.distance_to(player.global_position) < 16.0:
		_mx_news[what] = _t

# ───── КТО КАКОЙ ─────

func _mx_made(e: Dictionary) -> int:
	var d: EnemyDef = Game.enemy_defs.get(String(e["kind"]))
	return d.made if d != null else MixDef.LIVE

func _mx_at(e: Dictionary) -> Vector3:
	return (e["node"] as Node3D).global_position

func _mx_mid(e: Dictionary) -> Vector3:
	return _mx_at(e) + Vector3(0, float(e.get("y", 0.0)) + float(e["h"]) * 0.5, 0)

func _mx_live(e: Dictionary) -> bool:
	return is_instance_valid(e["node"]) and float(e["hp"]) > 0.0 and not bool(e.get("under", false))

func _mx_in(e: Dictionary) -> bool:      # стоит в воде
	var p := _mx_at(e)      # gy — где подошвы: сам узел у парящих выше
	return not bool(e["flying"]) and float(e.get("y", 0.0)) < 1.2 and _mx_pool(Vector3(p.x, float(e.get("gy", p.y)), p.z))

func _mx_pool(p: Vector3) -> bool:
	var c := _cell_of(p)
	return _in_water(c) and p.y < float(liquid_lvl.get(c, -99.0)) + 0.1

func _mx_wet(e: Dictionary) -> bool:
	return float(e.get("mx_wet", -1.0)) > _t or _mx_in(e)

func _mx_big(e: Dictionary) -> bool:
	return String(e["kind"]) == "boss" or float(e.get("poise", 0.0)) >= 0.75

func _mx_ice_of(e: Dictionary) -> Dictionary:
	for q: Dictionary in _gf:
		if int(q["k"]) == GF_ICE and q.has("e") and is_same(q["e"], e) and float(q["t"]) > 0.0:
			return q
	return {}

func _mx_hero_in() -> bool:
	return not riding and not driving and _mx_pool(player.global_position - Vector3(0, 0.9, 0))

func _mx_hero_wet() -> bool:
	return _mx_hero > _t or _mx_hero_in()

# из чего вещь
func _mx_item(it: Dictionary) -> int:
	if it.is_empty():
		return 0
	var d := _lt_def(String(it["thing"])) if it.has("thing") else null
	if d != null:
		return d.made
	var s := String(it.get("name", ""))
	for part: String in _mix().worn_made:
		if s.contains(part):
			return int(_mix().worn_made[part])
	return 0

func _mx_worn(kind: int) -> int:
	return equip.values().filter(func(it: Dictionary) -> bool: return _mx_item(it) == kind).size()

func _mx_cold_hit(elem: String) -> bool:
	if _clim < -0.01:
		return true
	if _el_pal or _mx_ask > 0:
		return _mx_pal_cold()
	if elem != "ice" and elem != "arrow":
		return false
	var w := _weapon()
	var d := _lt_def(String(w["thing"])) if w.has("thing") else null
	return d.cold if d != null else String(w.get("type", "")) == "staff" or String(w.get("name", "")).contains("льд")

func _mx_rubber() -> bool:
	return _mx_item(equip.get("feet", {})) == MixDef.RUBBER

# во сколько раз ток больнее герою: железо на нём, резина на теле
func _mx_zap_k() -> float:
	var k := 1.0 + _mix().metal_more * float(_mx_worn(MixDef.IRON))
	return k * (0.5 if _mx_item(equip.get("body", {})) == MixDef.RUBBER else 1.0)

# ───── УДАР ПО ВРАГУ ─────

# ───── ДРУЗЬЯ И СВЯЗКИ → 12z9n2_pals.gd ─────

func _mx_pal_cold() -> bool:
	return false

func _mx_pair(_a: int, _b: int) -> bool:      # есть ли рядом такая связка; true — сработала, это запомнится
	return false

func _mx_call(_e: Dictionary, _el: int) -> void:      # друг этой стихии подхватывает
	pass

func _mx_lent(_elem: String) -> int:      # стихия, которой поделился друг
	return 0

func _mx_care(_el: int) -> bool:      # рядом друг, который бережёт от этого
	return false

func _ask_hit(f: Dictionary, e: Dictionary, dmg: float, dir: Vector3, push := 6.0) -> void:
	_mx_ask = (f["def"] as CreatureDef).element
	super(f, e, dmg, dir, push)
	_mx_ask = 0

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0, elem := "") -> void:
	if not _mx_on() or not _mx_live(e):
		super(e, base, dir, push, stun, elem)
		return
	var el := _mx_ask if elem == "" else _el_item(_weapon()) if elem == "arrow" and not _el_pal else int(EL_BY.get(elem, 0))
	if el == 0 and not _el_pal and _mx_ask == 0 and _mx_lent(elem) > 0:
		el = _mx_lent(elem)
		elem = EL_HIT[el]
	var ice := _mx_ice_of(e)
	if not ice.is_empty():
		base *= _mix().ice_break
	base *= _mx_k(e, el)
	super(e, base, dir, push, stun, elem)
	if not is_instance_valid(e["node"]):
		return
	if not ice.is_empty() and el != 1:
		_mx_crack(e, ice)
	_mx_touch(e, el, base, _mx_cold_hit(elem), 1 if _el_pal else 0)

# во сколько раз больнее от того, что с ним уже происходит
func _mx_k(e: Dictionary, el: int) -> float:
	var k := 1.0
	match el:
		1:
			if _mx_made(e) == MixDef.ICE:
				k += _mix().ice_melt
			if float(e["poison_t"]) > 0.0:
				k += _mix().poison_flare
		3:
			if float(e["burn_t"]) > 0.0:
				k += _mix().poison_flare * 0.5
		4:
			if _mx_wet(e) or _mx_made(e) in [MixDef.METAL, MixDef.JELLY]:
				k *= _mix().wet_shock
	return k

# ───── ОБЩЕЕ ПРАВИЛО ─────
# el — что коснулось, dmg — сила удара (для тока по соседям), cold — вода ледяная. who: 0 — герой, 1 — друг, 2 — сам мир или враг
func _mx_touch(e: Dictionary, el: int, dmg: float, cold := false, who := 0) -> void:
	match el:
		1: _mx_fire(e, who)
		2: _mx_water(e, cold)
		3:
			e["mx_earth"] = _t + 4.0      # гроза ушла в землю
			if _mx_wet(e) and _mx_pair(2, 3):
				_ask_hold(1, [e], _mix().root_time, Color(0.62, 0.86, 0.5))
		4: _mx_storm(e, dmg, who)

func _mx_fire(e: Dictionary, who := 2) -> void:
	var m := _mix()
	var at := _mx_mid(e)
	var ice := _mx_ice_of(e)
	var made := _mx_made(e)
	if not ice.is_empty() or made == MixDef.ICE or _mx_wet(e):      # вода и лёд съели огонь
		if not ice.is_empty():
			_mx_thaw(ice)
		_mx_out(e)
		if who != 2:
			_mx_fog(at)
		e["mx_wet"] = _t + m.wet_time if made == MixDef.ICE or not ice.is_empty() else -1.0
		_mx_steam(at, float(e["h"]))
		return
	if _el_foe(e) == 1:
		_mx_out(e)
		return
	if who != 1:
		e["own_fire"] = true
	if made == MixDef.GAS and m.gas_boom and not e.has("mx_boom"):
		e["mx_boom"] = true
		_mx_boom.call_deferred(at, String(e["name"]), e)
		return
	var long := made == MixDef.WOOD or made == MixDef.OIL
	e["burn_t"] = maxf(float(e["burn_t"]), (m.burn_wood if long else 3.0) * (m.wild_fire if _mx_pair(1, 3) else 1.0))
	if float(e["poison_t"]) > 0.0:
		e["poison_t"] = 0.0
		_burst(at, Color(1.0, 0.75, 0.35), 8, 2.5)
	_mx_flame(e)
	if who != 2:
		_mx_call(e, 4)
	if randf() < m.grass_chance * (0.25 if who == 1 else 1.0):      # друзья бьют часто: луг не должен гореть всегда
		_mg_light(_mx_at(e))

func _mx_water(e: Dictionary, cold: bool) -> void:
	var m := _mix()
	var at := _mx_mid(e)
	var was := _mx_wet(e)
	if float(e["burn_t"]) > 0.0 or _mx_burning(e):
		_mx_out(e)
		_mx_steam(at, float(e["h"]))
		_mx_fog(at)
	if _el_foe(e) == 1:
		if float(e.get("mx_soak", -1.0)) < _t:
			_mx_steam(at, float(e["h"]) * 1.3)
		e["mx_soak"] = _t + m.soak_time
		e["stun"] = maxf(float(e["stun"]), _gf_hold(e, 0.6))
	elif cold and was and _mx_made(e) != MixDef.ICE and m.freeze > 0.0 and _mx_ice_of(e).is_empty():
		_ask_hold(0, [e], m.freeze, Color(0.8, 0.94, 1.0))
		Audio.play("crate", at, -4.0, 1.7)
		_mx_tell("ice", at)
	e["mx_wet"] = _t + m.wet_time
	_mx_call(e, 4)
	_mx_call(e, 3)
	_mx_fx().drops(at, float(e["rad"]), 0.9)
	_mg_wash(_mx_at(e), 2.2)

func _mx_storm(e: Dictionary, dmg: float, who: int) -> void:
	var m := _mix()
	var made := _mx_made(e)
	var wet := _mx_wet(e)
	if float(e["burn_t"]) > 0.0 and _mx_pair(1, 4):
		_mx_flare(e, dmg * m.flash_dmg, who)
	if made == MixDef.OIL or made == MixDef.WOOD and not wet and randf() < _crd().spark_chance:
		_mx_fire(e, who)
	if wet or made == MixDef.METAL or made == MixDef.JELLY:
		_mx_jolt(e)
		_mx_current(_mx_at(e), dmg, who, e)

# «Вспышка»: ток по горящему
func _mx_flare(e: Dictionary, dmg: float, who: int) -> void:
	var at := _mx_mid(e)
	_mx_out(e)
	_burst(at, Color(1.0, 0.82, 0.6, 0.85), 14, 5.0)
	_mx_fx().steam(at, 1.1, 0.5, 0.9)
	Audio.play("explosion", at, -10.0, 1.5)
	for o: Dictionary in enemies:
		if _mx_live(o) and _mx_mid(o).distance_to(at) < 3.2 and (who != 1 or bool(o["aggro"])):
			_mx_hurt(o, dmg, who)
			o["stun"] = maxf(float(o["stun"]), _gf_hold(o, 0.5))

# «Пар»: в густом пару враги теряются
func _mx_fog(at: Vector3) -> void:
	if not _mx_pair(1, 2):
		return
	_mx_fx().steam(at, 1.9, 0.9, 2.2)
	for o: Dictionary in enemies:
		if _mx_live(o) and bool(o["aggro"]) and _mx_mid(o).distance_to(at) < 3.5:
			o["stun"] = maxf(float(o["stun"]), _gf_hold(o, _mix().steam_stun))

func _mx_jolt(e: Dictionary) -> void:
	e["stun"] = maxf(float(e["stun"]), _gf_hold(e, _mix().shock_stun))
	if not _mx_big(e):
		e["state"] = "chase"
	e["mx_zap"] = _t + _mix().shock_stun      # пока искрит — _mx_look

# ───── ТОК ─────

# разряд в точке at: расходится по воде, перескакивает по мокрым и железным. first — кто его уже получил
func _mx_current(at: Vector3, dmg: float, who: int, first := {}) -> void:
	var m := _mix()
	var wire := m.wire if who != 2 and _mx_pair(2, 4) else 1.0
	var pool := _mx_pool(at)
	if pool:
		var c := _cell_of(at)
		_mx_fx().current(Vector3(at.x, float(liquid_lvl[c]) + 0.05, at.z), m.water_far * wire)
		Audio.play("friend_zap", at, -3.0)
	var done: Array = [first]
	var from: Array = [[at + Vector3(0, 0.4, 0) if first.is_empty() else _mx_mid(first), pool]]
	while not from.is_empty() and done.size() <= m.jump_most:
		var s: Array = from.pop_front()
		for e: Dictionary in enemies:
			if done.size() > m.jump_most:
				break
			if not _mx_live(e) or done.any(func(x: Dictionary) -> bool: return is_same(x, e)) or who == 1 and not bool(e["aggro"]):
				continue
			if who == 2 and _el_foe(e) == 4 or _mx_made(e) == MixDef.STONE:
				continue
			var p := _mx_mid(e)
			var swim := _mx_in(e)
			var d := p.distance_to(s[0])
			if not (bool(s[1]) and swim and d < m.water_far * wire or (_mx_wet(e) or _mx_made(e) == MixDef.METAL) and d < m.jump_far * wire):
				continue
			done.append(e)
			from.append([p, swim])
			SPARK.shoot(_mx_fx(), s[0], p, _elm().color(4).lerp(Color.WHITE, 0.55))
			_mx_hurt(e, dmg * m.jump_dmg * wire * (m.wet_shock if _mx_wet(e) else 1.0), who)
			_mx_jolt(e)
	if done.size() > 1:
		_mx_tell("current", at)
	if pool and _mx_hero_in() and at.distance_to(player.global_position) < m.water_far:
		_mx_shock(dmg * m.foe_shock if who == 2 else max_hp * m.own_shock, at)

# урон не от удара: соседям по току, в воде, в огне. Награды и уровень — как обычно
func _mx_hurt(e: Dictionary, dmg: float, who: int) -> void:
	dmg *= (1.0 + dmg_bonus) * (1.0 - float(e.get("arm", 0.0))) * _gap_k(int(e.get("lvl", floor_level)), CFG.level_gap_dmg, true)
	if who == 1 and _gear().enabled:
		dmg = minf(dmg, maxf(0.0, _gear_left(e)))
	if dmg <= 0.0:
		return
	e["hp"] = float(e["hp"]) - dmg
	if who != 1:
		e["own_dmg"] = float(e.get("own_dmg", 0.0)) + dmg
	e["plate_t"] = CFG.plate_hp_time
	_lab_note("hit", e, dmg)
	_flash_enemy(e)
	if bool(e.get("dormant", false)):
		_wake(e)
	elif not bool(e["aggro"]) and who != 2:
		_alert(e)

# герой в воде под током
func _mx_shock(amount: float, at: Vector3) -> void:
	if _t < _mx_shock_t or not _live():
		return
	_mx_shock_t = _t + 0.9
	var feet := player.global_position - Vector3(0, 0.85, 0)
	if _mx_rubber() or _mx_care(4) or _mx_pair(3, 4):
		_mx_tell("boots", feet)
		_mx_fx().drops(feet, 0.35, 0.25, 1.6)
		return
	_mx_tell("shock", feet)
	last_hit_by = "ток в воде"
	SPARK.shoot(_mx_fx(), feet + Vector3(0.3, 0.1, 0), feet + Vector3(-0.1, 1.1, 0.15), _elm().color(4).lerp(Color.WHITE, 0.6))
	_hurt_player(amount * _mx_zap_k(), at, {}, false)

# ───── ОГОНЬ, ПАР, ЛЁД ─────

func _mx_burning(e: Dictionary) -> bool:
	return _sparks.any(func(s: Dictionary) -> bool: return s.has("e") and is_same(s["e"], e) and float(s["t"]) > FIRE_DIE * 0.5)

func _mx_flame(e: Dictionary) -> void:
	for s: Dictionary in _sparks:
		if s.has("e") and is_same(s["e"], e):
			s["t"] = maxf(float(s["t"]), float(e["burn_t"]))
			return
	if is_instance_valid(_fr_root):
		_spark_fire(_mx_at(e), clampf(float(e["h"]) * 0.55, 0.4, 1.6), float(e["burn_t"]), {"e": e})
		Audio.play("fire", _mx_at(e), -8.0)

func _mx_out(e: Dictionary) -> void:
	e["burn_t"] = 0.0
	for s: Dictionary in _sparks:
		if s.has("e") and is_same(s["e"], e):
			s["t"] = minf(float(s["t"]), 0.3)

func _mx_steam(at: Vector3, h: float) -> void:
	if _mix().steam:
		_mx_fx().steam(at, clampf(h * 0.5, 0.45, 1.5))
	Audio.play("splash", at, -6.0, 1.5)
	_mx_tell("steam", at)

func _mx_thaw(ice: Dictionary) -> void:
	ice["t"] = 0.0
	if is_instance_valid(ice["node"]):
		Vanish.melt(ice["node"], 0.35)

func _mx_crack(e: Dictionary, ice: Dictionary) -> void:
	ice["t"] = 0.0
	var at := _mx_mid(e)
	if is_instance_valid(ice["node"]):
		(ice["node"] as Node).queue_free()
	_burst(at, Color(0.86, 0.96, 1.0, 0.8), 16, 4.5)
	_mx_fx().steam(at, 0.7, 0.45, 0.9)
	Audio.play("crate", at, 0.0, 1.5)
	e["mx_wet"] = _t + _mix().wet_time * 0.4

func _mx_boom(at: Vector3, who: String, e: Dictionary) -> void:
	if not is_inside_tree() or world_root == null:
		return
	_explode(at, who)
	if _mx_live(e):
		e["hp"] = minf(float(e["hp"]), 0.0)

func _explode(pos: Vector3, who := "взрыв") -> void:
	super(pos, who)
	if not _mx_on():
		return
	for e: Dictionary in enemies.duplicate():
		if _mx_live(e) and _mx_mid(e).distance_to(pos) < 4.0 and _mx_made(e) in [MixDef.WOOD, MixDef.OIL, MixDef.GAS, MixDef.ICE]:
			_mx_fire(e)
	_mg_light(pos)

# ───── КАЖДЫЙ КАДР ─────

func _update_enemies(delta: float) -> void:
	super(delta)
	if is_instance_valid(_mfx):
		_mfx.lum = 0.5 if surface and _is_night() else 0.75 if not surface else 1.0
		_mfx.tick(delta)
	if not _mx_on():
		_mg_clear()
		return
	if not _live():
		return
	_mg_lift(delta)
	_mx_arrows()
	_mx_t -= delta
	if _mx_t > 0.0:
		return
	_mx_t = MX_TICK
	_mx_beat += 1
	_mx_raw = clampf(_wx_f("rain", 0.0), 0.0, 1.0) if surface and _wx_active() and _clim >= -0.01 else 0.0
	_mx_hero_tick()
	_mg_tick(MX_TICK)
	var pp := player.global_position
	var k := 0
	for e: Dictionary in enemies:
		k += 1
		if _mx_live(e) and _mx_at(e).distance_squared_to(pp) < MX_SEE * MX_SEE:
			_mx_one(e, k)

func _mx_one(e: Dictionary, k: int) -> void:
	var m := _mix()
	var at := _mx_at(e)
	var fire := _el_foe(e) == 1
	var hot := float(e["burn_t"]) > 0.0
	if _mx_in(e):
		if hot or fire and bool(e["aggro"]) and (_mx_beat + k) % 4 == 0:
			_mx_steam(at + Vector3(0, 0.3, 0), float(e["h"]))
		if hot:
			_mx_out(e)
			hot = false
		e["mx_wet"] = _t + m.wet_time
		if fire and bool(e["aggro"]):      # огню в воде конец: его можно туда столкнуть или заманить
			e["mx_soak"] = _t + 1.0
			_mx_hurt(e, float(e["max_hp"]) * m.drown * (0.3 if _mx_big(e) else 1.0) * 0.5, 2)
		if _el_foe(e) == 4 and bool(e["aggro"]) and float(e.get("mx_pulse", 0.0)) < _t and float(e.get("mx_earth", -1.0)) < _t and float(e["stun"]) <= 0.0:
			e["mx_pulse"] = _t + m.pulse
			if at.distance_to(player.global_position) < m.water_far * 2.5:
				_mx_current(at, float(e["dmg"]), 2, e)
	elif m.rain_wets and _mx_raw > 0.3 and (_mx_beat + k) % 6 == 0 and _rain_cover(at) == 0:
		if hot:
			_mx_out(e)
			_mx_steam(_mx_mid(e), float(e["h"]))
			hot = false
		if fire:
			e["mx_soak"] = maxf(float(e.get("mx_soak", -1.0)), _t + 2.0)
		e["mx_wet"] = maxf(float(e.get("mx_wet", -1.0)), _t + 2.5)
	if hot:
		_mx_flame(e)
		if (_mx_beat + k) % 2 == 0:
			_mx_spread(e)
	# вид: с мокрого капает, под током искрит, потушенный дымится
	if float(e.get("mx_zap", -1.0)) > _t:
		var r := float(e["rad"]) * 1.1
		var a := randf() * TAU
		var o := Vector3(cos(a) * r, float(e["h"]) * randf_range(-0.35, 0.1), sin(a) * r)
		SPARK.shoot(_mx_fx(), _mx_mid(e) + o, _mx_mid(e) + Vector3(-o.x, float(e["h"]) * randf_range(0.1, 0.5), o.z), _elm().color(4).lerp(Color.WHITE, 0.6))
	if (_mx_beat + k) % 3 == 0 and at.distance_squared_to(player.global_position) < 625.0:
		if float(e.get("mx_soak", -1.0)) > _t:
			_mx_fx().steam(_mx_mid(e), float(e["h"]) * 0.3, 0.5, 1.2)
		elif float(e.get("mx_wet", -1.0)) > _t and not _mx_in(e) and _mx_wet_shown():
			_mx_fx().drops(at, float(e["rad"]), 0.14, 0.15, float(e["h"]) * 0.8)

func _mx_wet_shown() -> bool:
	return true

# от горящего загораются деревянные и мазутные соседи, трава и дерево, у которого он стоит
func _mx_spread(e: Dictionary) -> void:
	var m := _mix()
	var at := _mx_at(e)
	var wild := e.has("own_fire") and _mx_pair(1, 3)
	for o: Dictionary in enemies:
		if is_same(o, e) or not _mx_live(o) or float(o["burn_t"]) > 0.0 or not (wild or _mx_made(o) in [MixDef.WOOD, MixDef.OIL, MixDef.GAS]) or _mx_wet(o) or _el_foe(o) == 1 or _mx_made(o) == MixDef.ICE:
			continue
		if _mx_at(o).distance_to(at) < 1.3 + float(e["rad"]) + float(o["rad"]) and randf() < m.spread:
			_mx_fire(o)
			_alert(o)
	if not bool(e["flying"]) and randf() < m.grass_chance * 0.25:
		_mg_light(at)

# ───── ГЕРОЙ ─────

func _mx_hero_tick() -> void:
	var in_ := _mx_hero_in()
	if in_:
		_mx_hero = _t + _mix().wet_time
	elif _mix().rain_wets and _wet > 0.3:
		_mx_hero = maxf(_mx_hero, _t + 2.5)
	if _mx_was_in and not in_:
		_mx_fx().drops(player.global_position - Vector3(0, 0.7, 0), 0.3, 0.3, 0.4, 1.1)
	_mx_was_in = in_
	if not in_ and _mx_hero > _t and _mx_care(1):      # огонёк рядом: сохнешь втрое быстрее
		_mx_hero -= MX_TICK * 2.0
	if timed.has("burn") and _mx_care(2):
		_mx_hero = maxf(_mx_hero, _t + 0.5)
		_mx_fx().drops(player.global_position + Vector3(0, 0.5, 0), 0.3, 0.5, 1.2, 0.5)
	if timed.has("burn") and _mx_hero_wet():
		timed.erase("burn")
		_mx_fx().steam(player.global_position + Vector3(0, -0.2, 0), 0.5, 0.55, 1.1)
		Audio.play("splash", player.global_position, -8.0, 1.5)
		_recalc()

func _mx_ignite_hero(time: float) -> void:
	if _mx_hero_wet() or _indoors(player.global_position):
		return
	var fur := _mx_worn(MixDef.FUR) + _mx_worn(MixDef.STRAW)
	timed["burn"] = maxf(float(timed.get("burn", 0.0)), time * (_mix().fur_burn if fur > 0 else 1.0))

# кто ударил: враг или снаряд, который помнит только имя
func _mx_who(src: Dictionary) -> Dictionary:
	if src.has("kind"):
		return src
	if src.is_empty() and last_hit_by != "":
		for e: Dictionary in enemies:
			if String(e["name"]) == last_hit_by:
				return e
	return {}

func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	if not _mx_on():
		super(amount, from_pos, src, blockable)
		return
	var m := _mix()
	var e := _mx_who(src)
	var el := _el_foe(e) if not e.is_empty() and is_instance_valid(e["node"]) else 0
	if el == 1:
		amount *= m.wet_fire if _mx_hero_wet() else 1.0
	elif el == 4:
		amount *= (m.wet_shock if _mx_hero_wet() else 1.0) * _mx_zap_k() * (1.0 - m.ground_guard if _mx_pair(3, 4) else 1.0)
	if float(e.get("mx_soak", -1.0)) > _t:
		amount *= m.soak_weak
	var was := iframes
	super(amount, from_pos, src, blockable)
	if iframes > was and not e.is_empty() and not blocking and (float(e.get("burn_t", 0.0)) > 0.0 or el == 1 and float(e.get("mx_soak", -1.0)) < _t and randf() < m.hero_burn):
		_mx_ignite_hero(3.0)

# мокрый после воды мёрзнет в холодном краю
func _rain_wet() -> float:
	var k := super()
	if _mx_on() and _clim < -0.01 and _mx_hero > _t and not _mx_hero_in() and not _mx_care(1) and not _in_firelight(player.global_position):
		k = maxf(k, _mix().wet_cold)
	return k

# ───── СТРЕЛЫ, УГОЛЬ, МОЛНИЯ ─────

# стрела прошла через огонь — несёт его дальше
func _mx_arrows() -> void:
	if not _mix().fire_arrow:
		return
	for p: Dictionary in projectiles:
		if not bool(p["fp"]) or p.has("mx_lit") or String(p.get("elem", "")) != "arrow" or not is_instance_valid(p["node"]):
			continue
		var n: Node3D = p["node"]
		if _mx_hot(n.global_position, 0.9):
			p["mx_lit"] = true
			_flame(n, Vector3.ZERO, 0.3)
			Audio.play("fire", n.global_position, -10.0, 1.4)

# рядом живой огонь: костёр, брошенный уголь, трава, дерево, горящий враг
func _mx_hot(p: Vector3, r: float) -> bool:
	for o: Dictionary in _th_fire:
		if p.distance_to((o["pos"] as Vector3) + Vector3(0, 0.6, 0)) < r + 0.3:
			return true
	for f: Array in _fires:
		if p.distance_to((f[0] as Vector3) + Vector3(0, 0.5, 0)) < r + 0.3:
			return true
	for s: Dictionary in _sparks:
		if is_instance_valid(s["node"]) and p.distance_to((s["node"] as Node3D).global_position + Vector3(0, 0.9, 0)) < r + 0.4:
			return true
	for c: Vector2i in _mg:
		if p.distance_to((_mg[c]["at"] as Vector3) + Vector3(0, 0.6, 0)) < r + 0.3:
			return true
	return false

func _proj_effect(p: Dictionary, pos: Vector3, e: Dictionary) -> void:
	super(p, pos, e)
	if not p.has("mx_lit") or not _mx_on():
		return
	if not e.is_empty() and _mx_live(e):
		_mx_fire(e, 0)
	else:
		_mg_light(pos)

func _arrow_hit(p: Dictionary, e: Dictionary, at: Vector3, vel: Vector3) -> void:
	super(p, e, at, vel)
	if p.has("mx_lit") and _mx_on() and _mx_live(e) and not p.has("mx_gave"):
		p["mx_gave"] = true
		_mx_fire(e, 0)

func _stick_arrow(p: Dictionary, pos: Vector3, vel: Vector3) -> void:
	super(p, pos, vel)
	if p.has("mx_lit") and _mx_on():
		_mg_light(pos)
		var c := _spark_tree(pos - vel.normalized() * 0.5, pos)
		if c.x >= 0:
			_spark_tree_on(c)

func _th_burn(p: Vector3) -> void:
	super(p)
	if _mx_on():
		_mg_light(p)

func _wx_strike(p: Vector3, hit_hero: bool) -> void:
	super(p, hit_hero)
	if not _mx_on() or not surface:
		return
	var dmg := 12.0 * _power()
	if _mx_pool(p):
		_mx_current(p, dmg, 2)
	for e: Dictionary in enemies.duplicate():
		if _mx_live(e) and _mx_at(e).distance_to(p) < 3.0:
			_mx_hurt(e, dmg * _mx_k(e, 4), 2)
			_mx_touch(e, 4, dmg, false, 2)
	var c := _spark_tree(p, p)
	if c.x >= 0:
		_spark_tree_on(c)

# ───── ГОРЯЩАЯ ТРАВА ─────

const MG := 1.15             # шаг огня, м
const MG_MOST := 30          # столько мест горит сразу
const MG_MARKS := 40         # пятен золы

var _mg := {}                # клетка огня → {at, t, gen, node, k}
var _mg_ash := {}            # клетка → когда трава вернётся
var _mg_marks: Array[Decal] = []
var _mg_mark_n := 0
var _mg_lamp: OmniLight3D
var _mg_step := 0.0
var _mg_dirty := false       # карту травы пора нарисовать ещё раз
var _mg_root: Node3D
var _mg_wind := Vector2.ZERO      # куда дует, длина не больше 1
static var _mg_tex: GradientTexture2D

func _mg_key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / MG), floori(p.z / MG))

# растёт ли здесь сухая трава, которой можно гореть
func _mg_dry(k: Vector2i) -> Vector3:
	var no := Vector3.INF
	if _mg.has(k) or float(_mg_ash.get(k, -1.0)) > _t or _lit_grass0 == null:
		return no
	var p := Vector3((float(k.x) + 0.5) * MG, 0.0, (float(k.y) + 0.5) * MG)
	var c := _cell_of(p)
	if not _inb(c.x, c.y) or pool_map.size() > 0 and pool_map[_idx(c.x, c.y)] == 1:
		return no
	p.y = _surf_raw(p.x, p.z)
	if Vector2(c - village_cell).length() < 16.0 or _on_road(p, 0.6) or _on_build(p):
		return no
	var px := Vector2i(roundi(p.x / HM_RES), roundi(p.z / HM_RES))
	if px.x < 0 or px.y < 0 or px.x >= _lit_grass0.get_width() or px.y >= _lit_grass0.get_height() or _lit_grass0.get_pixelv(px).r > 0.5:
		return no
	var b := _surf_biome_at(c)
	if b == null or _sg_blades(b) < 0.15:
		return no
	for d: Dictionary in _dom_all:
		var bx: Rect2 = d["box"]
		var q := Vector2(p.x - _dom_o(d).x, p.z - _dom_o(d).z)
		if q.distance_to(q.clamp(bx.position, bx.end)) < 8.0:
			return no
	for g: Dictionary in _gar_all:
		if is_instance_valid(g["root"]) and (g["root"] as Node3D).global_position.distance_to(p) < 6.0:
			return no
	if not tent_at.is_empty() and _tent_pos().distance_to(p) < 7.0:
		return no
	return p

func _mg_light(at: Vector3, gen := 0) -> void:
	if not _mix().grass or not surface or not world_on or _clim < -0.01 or _mx_raw > 0.15 or at.y > _surf_raw(at.x, at.z) + 1.6:
		return
	_mg_put(_mg_key(at), gen)

func _mg_put(k: Vector2i, gen: int) -> void:
	if _mg.size() >= MG_MOST or not is_instance_valid(_fr_root):
		return
	var p := _mg_dry(k)
	if not p.is_finite():
		return
	if not is_instance_valid(_mg_root):
		_mg_root = Node3D.new()
		_mg_root.name = "GrassFire"
		world_root.add_child(_mg_root)
		_mg_lamp = _flame_light(_mg_root, 1.0)
		_mg_lamp.omni_range = 9.0
		_mg_marks.clear()
	var n := Node3D.new()
	_mg_root.add_child(n)
	n.global_position = p
	if _flame_alive():      # не по клеточкам: каждый клочок чуть в стороне и своего роста
		var o := Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
		o.y = _surf_raw(p.x + o.x, p.z + o.z) - p.y
		var bed := FlameBed.ground(randf_range(0.65, 1.15))
		n.add_child(bed)
		bed.position = o
	for i in 0 if _flame_alive() else 2:
		var o := Vector3(randf_range(-0.45, 0.45), 0, randf_range(-0.45, 0.45))
		o.y = _surf_raw(p.x + o.x, p.z + o.z) - p.y - 0.05
		_flame(n, o, randf_range(0.42, 0.68))
	_flame_life(n, 0.05)
	if gen == 0:
		_mg_step = 0.0
		Audio.play("fire", p, -4.0)
	_mg[k] = {"at": p, "t": _mix().grass_time * randf_range(0.8, 1.2), "gen": gen, "node": n, "k": 0.05}
	_mx_tell("grass", p)

func _mg_mark(at: Vector3) -> void:
	if _mg_tex == null:
		_mg_tex = GradientTexture2D.new()
		_mg_tex.width = 64
		_mg_tex.height = 64
		_mg_tex.fill = GradientTexture2D.FILL_RADIAL
		_mg_tex.fill_from = Vector2(0.5, 0.5)
		_mg_tex.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(0.05, 0.045, 0.04, 0.8), Color(0.07, 0.06, 0.05, 0.6), Color(0.1, 0.09, 0.08, 0.0)])
		_mg_tex.gradient = g
	var d: Decal
	if _mg_marks.size() < MG_MARKS:
		d = Decal.new()
		d.texture_albedo = _mg_tex
		d.distance_fade_enabled = true
		d.distance_fade_begin = 45.0
		d.distance_fade_length = 15.0
		_mg_root.add_child(d)
		_mg_marks.append(d)
	else:
		_mg_mark_n = (_mg_mark_n + 1) % MG_MARKS
		d = _mg_marks[_mg_mark_n]
	var w := randf_range(2.0, 2.8)
	d.size = Vector3(w, 1.0, w)
	d.global_position = at
	d.set_meta("till", _t + _mix().grass_back)
	d.modulate.a = 0.0
	d.create_tween().tween_property(d, "modulate:a", 1.0, 1.5)

# вода и дождь гасят
func _mg_wash(at: Vector3, r: float) -> void:
	var did := false
	for k: Vector2i in _mg:
		if (_mg[k]["at"] as Vector3).distance_to(at) < r and float(_mg[k]["t"]) > 0.5:
			_mg[k]["t"] = 0.4
			_mg[k]["gen"] = 99
			did = true
	if did:
		_mx_steam(at + Vector3(0, 0.3, 0), 1.6)

func _mg_tick(dt: float) -> void:
	_mg_step -= dt
	var step := _mg_step <= 0.0
	if step:
		_mg_step = 0.5
	if _mx_raw > 0.15 and not _mg.is_empty():
		_mg_wash(player.global_position, 99.0)
	var m := _mix()
	var feet := player.global_position - Vector3(0, 0.9, 0)
	var mid := Vector3.ZERO
	var heat := 0.0
	var hurt := false
	for k: Vector2i in _mg.keys():
		var c: Dictionary = _mg[k]
		c["t"] = float(c["t"]) - dt
		var at: Vector3 = c["at"]
		if float(c["t"]) <= 0.0 or not is_instance_valid(c["node"]):
			_mg.erase(k)
			_mg_ash[k] = _t + m.grass_back
			_mg_mark(at)
			_mx_fx().steam(at, 0.6, 0.35, 1.8, 1.0)
			if is_instance_valid(c["node"]):
				(c["node"] as Node).queue_free()
			continue
		c["k"] = move_toward(float(c["k"]), clampf(float(c["t"]) / 1.2, 0.0, 1.0), dt * 2.0)
		_flame_life(c["node"], float(c["k"]))
		mid += at * float(c["k"])
		heat += float(c["k"])
		if at.distance_to(feet) < 0.95 and float(c["k"]) > 0.4:
			hurt = true
		if not step:
			continue
		for e: Dictionary in enemies:
			if _mx_live(e) and not bool(e["flying"]) and float(e["burn_t"]) <= 0.5 and _el_foe(e) != 1 and _mx_at(e).distance_to(at) < 0.9 + float(e["rad"]):
				_mx_fire(e)
				_alert(e)
		if int(c["gen"]) < m.grass_far:
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if randf() < m.grass_run * 0.6 * (1.0 + 0.9 * Vector2(o).dot(_mg_wind)):      # по ветру бежит охотнее
					_mg_put(k + o, int(c["gen"]) + 1)
		if int(c["gen"]) < m.grass_far and randf() < 0.12:      # дерево рядом занимается от травы
			var tr := _spark_tree(at + Vector3(0.5, 0, 0), at - Vector3(0.5, 0, 0))
			if tr.x >= 0 and not _sparks.any(func(s: Dictionary) -> bool: return s.has("tree") and s["tree"] == tr):
				_spark_tree_on(tr)
	if is_instance_valid(_mg_lamp):
		if heat > 0.0:
			_mg_lamp.global_position = mid / heat + Vector3(0, 1.3, 0)
		_mg_lamp.light_energy = move_toward(_mg_lamp.light_energy, minf(3.0, heat * 0.5) * randf_range(0.85, 1.0), dt * 6.0)
		_mg_lamp.visible = _mg_lamp.light_energy > 0.02
	if hurt and step and not _mx_hero_wet() and not _mx_care(3) and not driving and not riding:
		if not (CFG.test_on and CFG.god_immortal):
			player_hp = maxf(1.0, player_hp - max_hp * m.grass_hurt)
		hurt_flash = maxf(hurt_flash, 0.3)
		_mx_ignite_hero(1.2)
	if step:
		_mg_grow()
	if step and (not _mg.is_empty() or _mg_dirty or not _mg_ash.is_empty() and _mg_from.distance_to(player.global_position) > 6.0):
		_mg_dirty = not _mg.is_empty()      # и ещё раз, когда догорело последнее
		_mg_draw()

# трава возвращается, когда герой отошёл: на глазах она не вырастает
func _mg_grow() -> void:
	var gone := false
	for k: Vector2i in _mg_ash.keys():
		if float(_mg_ash[k]) < _t and Vector2(k).distance_to(Vector2(_mg_key(player.global_position))) * MG > 30.0:
			_mg_ash.erase(k)
			gone = true
	if gone:
		for d: Decal in _mg_marks:
			if is_instance_valid(d) and float(d.get_meta("till")) < _t:
				d.modulate.a = 0.0
		_mg_dirty = true

# выгоревшие места — травинкам: маленькая карта вокруг пожара, а не вся карта мира (та пересобирается 20 мс и дольше)
const MG_PX := 96
const MG_SIDE := 48.0
var _mg_img: Image
var _mg_map: ImageTexture

func _mg_draw() -> void:
	if _sg_blade_mat == null:
		return
	var all := _mg_ash.keys() + _mg.keys()
	if all.is_empty():
		_sg_blade_mat.set_shader_parameter("burn_at", Vector3.ZERO)
		return
	var o := Vector2(_mg_key(player.global_position)) * MG - Vector2.ONE * MG_SIDE * 0.5
	o = (o / 2.0).round() * 2.0
	if _mg_img == null:
		_mg_img = Image.create(MG_PX, MG_PX, false, Image.FORMAT_RG8)
		_mg_map = ImageTexture.create_from_image(_mg_img)
	_mg_img.fill(Color.BLACK)
	var px := MG_SIDE / float(MG_PX)
	for k: Vector2i in all:
		var q := ((Vector2(k) + Vector2.ONE * 0.5) * MG - o) / px
		if q.x < -2.0 or q.y < -2.0 or q.x > MG_PX + 2.0 or q.y > MG_PX + 2.0:
			continue
		var full := 1.0 if _mg_ash.has(k) else 1.0 - clampf(float(_mg[k]["t"]) / _mix().grass_time, 0.0, 1.0)
		var hot := 0.0 if _mg_ash.has(k) or not _flame_alive() else float(_mg[k]["k"])      # кончики травы тлеют
		for y in range(maxi(0, int(q.y) - 2), mini(MG_PX, int(q.y) + 4)):
			for x in range(maxi(0, int(q.x) - 2), mini(MG_PX, int(q.x) + 4)):
				var near := clampf(2.3 - Vector2(x + 0.5, y + 0.5).distance_to(q) * 0.8, 0.0, 1.0)
				var was := _mg_img.get_pixel(x, y)
				_mg_img.set_pixel(x, y, Color(maxf(was.r, full * near), maxf(was.g, hot * near), 0.0))
	_mg_map.update(_mg_img)
	_sg_blade_mat.set_shader_parameter("burn_t", _mg_map)
	_sg_blade_mat.set_shader_parameter("burn_at", Vector3(o.x, o.y, MG_SIDE))
	_mg_from = player.global_position

var _mg_from := Vector3.INF      # где был герой, когда карту рисовали

# тёплый воздух поднимает раскрытый зонтик
func _mg_lift(delta: float) -> void:
	if _mix().lift <= 0.0 or not surface or not _umbrella_open() or player.is_on_floor() or vel_y > _mix().lift:
		return
	var p := player.global_position
	for a: Vector3 in _mg.values().map(func(c: Dictionary) -> Vector3: return c["at"]) + _th_fire.map(func(o: Dictionary) -> Vector3: return o["pos"]):
		if Vector2(a.x - p.x, a.z - p.z).length() < 1.7 and p.y > a.y and p.y < a.y + 9.0:
			vel_y = move_toward(vel_y, _mix().lift, (CFG.gravity + 16.0) * delta)
			fall_peak = p.y
			_mx_tell("lift", p)
			return

func _mg_clear() -> void:
	if _mg.is_empty() and _mg_ash.is_empty():
		return
	for k: Vector2i in _mg:
		if is_instance_valid(_mg[k]["node"]):
			(_mg[k]["node"] as Node).queue_free()
	_mg.clear()
	_mg_ash.clear()
	for d: Variant in _mg_marks:
		if is_instance_valid(d):
			(d as Node).queue_free()
	_mg_marks.clear()
	if is_instance_valid(_mg_lamp):
		_mg_lamp.light_energy = 0.0
	_mg_draw()

func _surf_stations_build() -> void:
	super()
	_mg.clear()          # мир построен заново, огонь остался в прежнем
	_mg_ash.clear()
	_mg_marks.clear()
	_mx_hero = -99.0
