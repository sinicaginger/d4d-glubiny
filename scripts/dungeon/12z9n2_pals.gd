extends "res://scripts/dungeon/12z9n_mix.gd"
# ДРУЗЬЯ И СТИХИИ: друзья подхватывают стихии друг друга и героя, команда из разных стихий даёт связки, места в команде открываются.
# Числа — config/mix.tres («Друзья», «Связки команды») и config/creatures.tres («Места в команде»). Имена связок — MixDef.PAIRS.
# Связка смотрит на стихии, а не на виды: новый друг или приручённый враг встраивается сам.

var _mx_pal := {}            # друг, который сейчас бьёт
var _mx_team: Array[int] = []      # стихии тех, кто рядом и не устал
var _mx_pairs: Array[int] = []     # связки, которые сейчас есть (ключи MixDef.PAIRS)
var _mx_team_key := "-"
var _mx_lend := 0
var _mx_lend_t := -99.0
var cr_pairs := {}           # связка → уже срабатывала (очки тренера)
var _mx_slots_was := -1

# ───── ЧЬЯ СТИХИЯ РЯДОМ ─────

func _mx_pal_el(f: Dictionary) -> int:
	return (f["def"] as CreatureDef).element

func _mx_near(f: Dictionary) -> bool:
	return is_instance_valid(f["node"]) and not _fr_out(f) and (f["node"] as Node3D).global_position.distance_to(player.global_position) < 16.0

func _mx_team_tick() -> void:
	var els: Array[int] = []
	var who := ""
	for f: Dictionary in _fr:
		if _mx_pal_el(f) > 0 and not _fr_out(f) and is_instance_valid(f["node"]):
			els.append(_mx_pal_el(f))
			who += String(f["id"]) + ","
	if who == _mx_team_key:
		return
	var old := _mx_pairs
	_mx_team_key = who
	_mx_team = els
	_mx_pairs = _mx_pairs_of(els)
	for k: int in _mx_pairs:
		if not old.has(k):
			_log("Связка «%s»: %s" % [tr(MixDef.PAIRS[k][0]), tr(MixDef.PAIRS[k][1])], _mx_pair_col(k))

func _mx_pairs_of(els: Array) -> Array[int]:
	var out: Array[int] = []
	if not _mx_on() or not _mix().pairs or not _elm().enabled:
		return out
	for i in els.size():
		for j in range(i + 1, els.size()):
			var k := mini(els[i], els[j]) * 10 + maxi(els[i], els[j])
			if not out.has(k):
				out.append(k)
	return out

func _mx_pair_col(k: int) -> Color:
	return _elm().color(k / 10).lerp(_elm().color(k % 10), 0.5).lerp(Color.WHITE, 0.45)

func _mx_pair(a: int, b: int) -> bool:
	var k := mini(a, b) * 10 + maxi(a, b)
	if not _mx_pairs.has(k):
		return false
	_mx_found(k)
	return true

func _mx_found(k: int) -> void:
	if not cr_pairs.has(k):
		cr_pairs[k] = true
		_mx_tell("pair", player.global_position)

func _mx_care(el: int) -> bool:
	return _mix().care and _fr.any(func(f: Dictionary) -> bool: return _mx_pal_el(f) == el and _mx_near(f))

func _mx_pal_cold() -> bool:
	if not _mx_pal.is_empty():
		return _mx_icy(_mx_pal)
	return _fr.any(_mx_icy)      # способность, пущенная раньше: хозяин где-то рядом

func _mx_icy(f: Dictionary) -> bool:
	var id := String(f["id"])
	var e: EnemyDef = Game.enemy_defs.get(id.trim_prefix("m:")) if id.begins_with("m:") else null
	return (f["def"] as CreatureDef).cold or e != null and e.made == MixDef.ICE

# ───── ДРУГ ПОДХВАТЫВАЕТ ─────

# на кого стихия el подействует сильнее обычного
func _mx_ripe(e: Dictionary, el: int) -> bool:
	match el:
		1: return float(e["burn_t"]) <= 0.0 and not _mx_wet(e) and (_mx_made(e) in [MixDef.WOOD, MixDef.OIL, MixDef.GAS] or float(e["poison_t"]) > 0.0) or _mx_made(e) == MixDef.ICE
		2: return _el_foe(e) == 1 and float(e.get("mx_soak", -1.0)) < _t or not _mx_wet(e) and _mx_team.has(4)
		3: return _mx_wet(e) and _mx_pairs.has(23)
		4: return _mx_wet(e) or _mx_made(e) == MixDef.METAL or float(e["burn_t"]) > 0.0 and _mx_pairs.has(14)
	return false

func _fr_foe(p: Vector3) -> Dictionary:
	var best := super(p)
	if _mx_pal.is_empty() or best.is_empty() or not _mx_on() or not _mix().pals:
		return best
	var f := _mx_pal
	var c: Dictionary = f.get("mx_foe", {})
	if not c.is_empty() and float(f.get("mx_foe_t", 0.0)) > _t and _mx_live(c) and bool(c["aggro"]) and _mx_at(c).distance_to(player.global_position) < _crd().fight_from * 1.5:
		return c
	var el := _mx_pal_el(f)
	if _mx_ripe(best, el):
		return best
	var bd := _mx_at(best).distance_to(p) + 4.0      # ради своей стихии пройдёт лишних четыре метра
	for e: Dictionary in enemies:
		if _mx_live(e) and bool(e["aggro"]) and not bool(e.get("dormant", false)) and float(e.get("weak_t", 0.0)) <= _t and _mx_at(e).distance_to(player.global_position) < _crd().fight_from and absf(_mx_at(e).y - p.y) < 4.0:
			var d := _mx_at(e).distance_to(p)
			if d < bd and _mx_ripe(e, el):
				bd = d
				best = e
	return best

func _fr_fight(f: Dictionary, delta: float) -> bool:
	_mx_pal = f
	var did := super(f, delta)
	_mx_pal = {}
	return did

# стихия уже легла на врага: друг, чья стихия с ней встречается, бьёт сразу
func _mx_call(e: Dictionary, el: int) -> void:
	if not _mix().pals or not _crd().fight or not _mx_live(e) or el == 3 and not _mx_pairs.has(23) or el == 4 and float(e["burn_t"]) > 0.0 and not _mx_pairs.has(14):
		return
	for f: Dictionary in _fr:
		if _mx_pal_el(f) != el or is_same(f, _mx_pal) or not _mx_near(f) or float((f["def"] as CreatureDef).fight) <= 0.0 or float(f.get("mx_rest", -99.0)) > _t:
			continue
		f["mx_rest"] = _t + _mix().pal_rest
		f["cd"] = minf(float(f["cd"]), 0.25)
		f["mx_foe"] = e
		f["mx_foe_t"] = _t + 2.5
		e["mx_combo"] = true
		(f["node"] as CreatureLook).cheer = 1.0
		return

# подхваченного друзья бьют сверх обычной доли (12z5_gear.gd)
func _gear_left(e: Dictionary) -> float:
	return super(e) + (float(e["max_hp"]) * _mix().pal_more if e.has("mx_combo") and _mx_on() else 0.0)

func _ask_hit(f: Dictionary, e: Dictionary, dmg: float, dir: Vector3, push := 6.0) -> void:
	_mx_pal = f
	super(f, e, dmg, dir, push)
	_mx_pal = {}

func _mx_k(e: Dictionary, el: int) -> float:
	var k := super(e, el)
	if _el_pal or _mx_ask > 0:
		if _mx_raw > 0.3 and _mix().pals:
			k *= _mix().pal_rain if el == 2 or el == 4 else 1.0 / _mix().pal_rain if el == 1 else 1.0
		if el > 0 and _mx_pair(el, el):
			k *= _mix().same
	return k

# ───── ДРУГ ДЕЛИТСЯ СТИХИЕЙ ─────

func _ask_go(f: Dictionary) -> bool:
	var did := super(f)
	if did and _mx_on() and _mix().lend > 0.0 and _elm().enabled and _mx_pal_el(f) > 0:
		_mx_lend = _mx_pal_el(f)
		_mx_lend_t = _t + _mix().lend
		_mx_tell("lend", player.global_position)
		if _el_item(_weapon()) == 0 and is_instance_valid(f["node"]):
			_log("%s делится стихией: %s" % [_cr_name(f["id"]), tr(_elm().title(_mx_lend))], _elm().color(_mx_lend).lerp(Color.WHITE, 0.4))
	return did

func _mx_lent(elem: String) -> int:
	return _mx_lend if _mx_lend_t > _t and (elem == "" or elem == "arrow") and _mx_on() else 0

# ───── МЕСТА В КОМАНДЕ ─────

func _cr_rank() -> int:      # очки тренера
	var d := _crd()
	var n := cr_pairs.size() * d.slots_pair
	for id: String in cr_book:
		if _cr_friend(id):
			n += d.slots_new + _cr_step(id) * d.slots_bond
	return n

func _cr_slots() -> int:
	var d := _crd()
	if not d.slots or d.slots_at.is_empty():
		return super()
	var n := _cr_rank()
	return maxi(1, d.slots_at.filter(func(x: int) -> bool: return n >= x).size())

func _cr_slots_tick() -> void:
	var n := _cr_slots()
	if _mx_slots_was > 0 and n > _mx_slots_was and _crd().slots:
		_title(_crd().slots_text, 3.0)
		_mx_tell("slot", player.global_position)
	_mx_slots_was = n

# что написать в бестиарии
func _cr_slots_line() -> Array:
	var d := _crd()
	var n := _cr_slots()
	var out := ["%d / %d" % [mini(cr_team.size(), n), n], ""]
	if d.slots and n < d.slots_at.size():
		out[1] = "ещё одно место: %d / %d" % [_cr_rank(), d.slots_at[n]]
	return out

# стихии команды, как она записана (в бестиарии мир стоит, и друзья ещё не подошли)
func _cr_els() -> Array:
	var out := []
	for id: String in _fr_ids():
		var d := _cr_def(id)
		if d != null and d.element > 0:
			out.append(d.element)
	return out

func _cr_take(id: String) -> void:
	cr_team = cr_team.slice(0, _cr_slots())      # места считают с первого: лишние в старом сохранении дома
	super(id)

func _prog_save(h: Dictionary) -> void:
	super(h)
	(h["friends"] as Dictionary)["pairs"] = cr_pairs.keys()

func _prog_load(h: Dictionary) -> void:
	super(h)
	cr_pairs = {}
	for k: Variant in (h.get("friends", {}) as Dictionary).get("pairs", []):
		cr_pairs[int(k)] = true
	_mx_slots_was = -1
	_mx_team_key = "-"
	_mx_pairs = []
	_mx_lend_t = -99.0

func _mx_hero_tick() -> void:
	super()
	_mx_team_tick()

func _fr_tick(delta: float) -> void:
	super(delta)
	if _crd().enabled and player != null and Engine.get_physics_frames() % 30 == 0:
		_cr_slots_tick()
