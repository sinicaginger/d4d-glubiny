extends "res://scripts/dungeon/13g_damage_numbers.gd"
# ГЛУБИНЫ · подземелье · СОЧНАЯ ДОБЫЧА (config/juicy.tres, JuicyDef): выскочила, полетела к герою, прозвенела.
# Цепочка файлов: 01_data → … → 13e4_night_goal → 13f_strike_fx → 13g_damage_numbers → 13g_juicy → dungeon.gd (каждый расширяет предыдущий).
#
# Сколько чего выпало, решают другие файлы. Здесь — только как оно вылетает и как попадает к герою.
# Новое место с добычей: var n := pickups.size(), потом _drop_item/_drop_gold как обычно, потом _jc_pop(n, откуда, куда).
# Подобрать по-прежнему решает _update_pickups (11_combat.gd): прилетевшее кладётся герою под ноги.

const JC_FILE := "res://config/juicy.tres"
const JC_SCALE := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]   # пентатоника, полутоны: любая из нот подходит к соседним

var _jc_d: JuicyDef
var _jc_fly: Array[Dictionary] = []   # летят к герою: {pk, from, t, long, side, size}; t < 0 — ждёт своей очереди на земле
var _jc_scan := 0.0
var _jc_last := 0.0                   # через сколько секунд влетит последняя из летящих
var _jc_n := 0                        # какая вещь подряд
var _jc_ms := -99999

func _jcd() -> JuicyDef:
	if _jc_d == null:
		_jc_d = load(JC_FILE) as JuicyDef if ResourceLoader.exists(JC_FILE) else JuicyDef.new()
	return _jc_d

# ───── ВЫСКАКИВАЕТ ─────

# кучки среди pickups с номера n рассыпать на отдельные вещи; всего остаётся столько же
func _jc_split(n: int) -> void:
	var most := _jcd().pieces
	for j in range(n, pickups.size()):
		var pk := pickups[j]
		if not is_instance_valid(pk["node"]) or bool(pk.get("thrown", false)) or pk.has("hop"):
			continue
		var gold: bool = pk["kind"] == "gold"
		var it: Dictionary = pk.get("item", {})
		if not gold and (pk["kind"] != "item" or not String(it.get("slot", "")) in ["mat", "ammo", "heal"]):
			continue
		var all := int(pk["amount"]) if gold else int(it.get("count", 1))
		var k := mini(most, all)
		if k < 2:
			continue
		var at := (pk["node"] as Node3D).position
		for i in k:
			var part := all / k + (1 if i < all % k else 0)
			if i == 0:
				if gold:
					pk["amount"] = part
				else:
					it["count"] = part
			elif gold:
				_drop_gold(at, 1)
				pickups[-1]["amount"] = part   # прибавки к золоту уже посчитаны
			else:
				var one := it.duplicate(true)
				one["count"] = part
				_drop_item(at, one)

# всё новое (pickups с номера n) вылетает из from и веером ложится в сторону way
func _jc_pop(n: int, from: Vector3, way: Vector3) -> void:
	if not _jcd().enabled or not _jcd().pop or world_root == null:
		return
	_jc_split(n)
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else Vector3.BACK
	var many := pickups.size() - n
	for i in many:
		var pk := pickups[n + i]
		var nd := pk["node"] as Node3D
		if not is_instance_valid(nd) or pk.has("hop"):
			continue
		pk["hop"] = true
		var to := nd.position
		for q in 4:
			var turn := (float(i) + 0.5) / float(many) * 2.0 - 1.0
			var p := from + way.rotated(Vector3.UP, turn * 1.1 + randf_range(-0.2, 0.2)) * randf_range(0.7, 1.3)
			if _free_at(p, 0.2) and absf(_ground(p).y - to.y) < 0.9:
				to = _ground(p)
				break
		for it: Dictionary in interacts:
			if it.has("pickup") and is_same(it["pickup"], pk):
				it["pos"] = to + Vector3(0, 0.5, 0)
				break
		var wait := 0.05 * float(i)
		var long := randf_range(0.42, 0.52)
		pk["t"] = wait + long + 0.32   # взлетает за 0.12 с до конца (_jc_look), чтобы не исчезнуть прямо под ногами
		var sc := _pick_k(nd)
		nd.scale = Vector3.ONE * sc
		var shade := nd.get_node_or_null("Shadow") as Node3D   # тень живёт на земле
		if shade != null:
			shade.hide()
		nd.position = from
		nd.hide()
		var high := _ltc().mob_hop_height * randf_range(0.75, 1.0)
		var tw := nd.create_tween()
		tw.tween_interval(wait)
		tw.tween_callback(nd.show)
		tw.tween_method(func(q: float) -> void: nd.position = from.lerp(to, q) + Vector3(0, sin(q * PI) * high, 0), 0.0, 1.0, long)
		if shade != null:
			tw.tween_callback(shade.show)
		tw.tween_method(func(q: float) -> void: nd.position = to + Vector3(0, sin(q * PI) * _hop_back(), 0), 0.0, 1.0, 0.18)
		_jc_shine(pk, wait, wait + long)

# упав, вещь едва качнётся: дальше её плавно поднимает полёт
func _hop_back() -> float:
	return 0.06 if _jcd().enabled else super()

# враги: сам прыжок — в 12s3_loot.gd
func _lt_hop(n: int, at: Vector3, up: float) -> void:
	if not _jcd().enabled:
		super(n, at, up)
		return
	if _ltc().mob_hop:
		_jc_split(n)
	super(n, at, up)
	for j in range(n, pickups.size()):
		var t := float(pickups[j]["t"])
		if pickups[j].has("hop"):
			pickups[j]["t"] = t + 0.13
			_jc_shine(pickups[j], t - _ltc().mob_lie - 0.2 - _ltc().mob_hop_time, t - _ltc().mob_lie - 0.2)

func _lt_open(it: Dictionary, n: int) -> void:
	super(it, n)
	if _jcd().enabled:
		for j in range(n, pickups.size()):
			pickups[j]["hop"] = true
			pickups[j]["t"] = float(pickups[j]["t"]) + 0.5   # из сундука — дать разглядеть
			_jc_shine(pickups[j], 0.16, 0.62)

func _mng_hit(t: Dictionary) -> void:
	var n := pickups.size()
	super(t)
	if pickups.size() > n:
		var o: Vector3 = t["o"]
		var way := player.global_position - o
		way.y = 0.0
		_jc_pop(n, Vector3(o.x, player.global_position.y - 0.1, o.z) + way.normalized() * float(t.get("r", 0.4)), way)

func _log_hit(l: Dictionary, at: Vector3, power: float) -> void:
	var n := pickups.size()
	super(l, at, power)
	_jc_pop(n, at + Vector3(0, 0.7, 0), player.global_position - at)

func _axe_thud(at: Vector3, away: Vector3, tall: float, cols: Array, luck: bool) -> void:
	var n := pickups.size()
	super(at, away, tall, cols, luck)
	_jc_pop(n, at + away * 1.2 + Vector3(0, 0.5, 0), player.global_position - at)

func _break_barrel(i: int) -> void:
	var at: Vector3 = barrels[i]["pos"] if i >= 0 and i < barrels.size() else Vector3.ZERO
	var n := pickups.size()
	super(i)
	_jc_pop(n, at + Vector3(0, 0.4, 0), player.global_position - at)

# ───── ЛЕТИТ К ГЕРОЮ ─────

func _update_pickups(delta: float) -> void:
	if _jcd().enabled and _jcd().magnet:
		_jc_look(delta)
	if not _jc_fly.is_empty():
		_jc_move(delta)
	super(delta)

# всё тянет только полёт: вторая сила на ту же вещь — рывок
func _pulls_itself() -> bool:
	return _jcd().enabled and _jcd().magnet and not driving

# кого пора притянуть: весь список — десять раз в секунду
func _jc_look(delta: float) -> void:
	_jc_scan -= delta
	if _jc_scan > 0.0 or driving or player_hp <= 0.0:
		return
	_jc_scan = 0.1
	var d := _jcd()
	var pp := player.global_position
	var go := []
	for pk: Dictionary in pickups:
		if float(pk["t"]) > (0.12 if pk.has("hop") else 0.0) or bool(pk.get("thrown", false)) or pk.has("full_warned") or pk["kind"] == "relic" or not is_instance_valid(pk["node"]):
			continue
		var fresh := pk.has("hop")
		var v := (pk["node"] as Node3D).global_position - pp
		var far := Vector2(v.x, v.z).length()
		var need := _bgl_wants(pk)   # нужное для цели тянется издалека, даже если лежит давно
		var reach := d.far if fresh or need else d.near
		if pk["kind"] == "gold":
			reach = maxf(reach, _gold_reach())
		if far > reach or absf(v.y + 0.9) > (3.0 if fresh else 1.7):
			continue
		if pk["kind"] == "item" and (not CFG.auto_pickup or not _add_to_inv_check(pk["item"])):
			continue
		if pk["kind"] == "ammo" and not _add_to_inv_check(_make_arrows(1)):
			continue
		if far > 1.0 and not need and not (fresh and surface) and not _los(pp, (pk["node"] as Node3D).global_position + Vector3(0, 0.5, 0)):
			continue
		go.append([far, pk])   # выпавшее под открытым небом стена не держит: его часто загораживает сам камень, из которого оно вылетело
	go.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for g: Array in go:
		var pk: Dictionary = g[1]
		var nd := pk["node"] as Node3D
		var long := d.fly * (0.7 + float(g[0]) / 10.0)   # у самых ног тоже не дёргается, а поднимается
		var come := maxf(long, _jc_last + (d.gap if _jc_last < 1.0 else 0.02))   # влетают по одной, но большая куча не тянется полминуты
		_jc_last = come
		var shade := nd.get_node_or_null("Shadow") as Node3D
		if shade != null:
			shade.hide()
		_jc_fly.append({"pk": pk, "from": nd.global_position, "t": long - come, "long": long, "side": randf_range(-0.5, 0.5) * minf(1.0, float(g[0]) / 3.0), "up": clampf(float(g[0]) * 0.14, 0.12, 0.5), "size": nd.scale.x})
		pk["t"] = 1.0
		if _jc_rare(pk) and _sfx_on():
			_sfx.trail(nd, 0.07, 1.4, _jc_col(pk))

func _jc_move(delta: float) -> void:
	_jc_last = maxf(0.0, _jc_last - delta)
	var to := player.global_position + Vector3(0, 0.1, 0)
	for i in range(_jc_fly.size() - 1, -1, -1):
		var f := _jc_fly[i]
		var pk: Dictionary = f["pk"]
		if not is_instance_valid(pk["node"]):
			_jc_fly.remove_at(i)
			continue
		var nd := pk["node"] as Node3D
		f["t"] = float(f["t"]) + delta
		var q := clampf( float(f["t"]) / float(f["long"]), 0.0, 1.0)
		if q >= 1.0 or player_hp <= 0.0:
			_jc_fly.remove_at(i)
			nd.scale = Vector3.ONE * float(f["size"])
			nd.global_position = _ground(player.global_position) if player_hp > 0.0 else _ground(nd.global_position)
			nd.global_position.y = maxf(nd.global_position.y, player.global_position.y - 1.5)   # в прыжке тоже ловит
			pk["t"] = 0.0   # дальше обычный подбор: рюкзак, золото, звук
			continue
		pk["t"] = 1.0
		var from: Vector3 = f["from"]
		var e := q * q * (1.8 - 0.8 * q)   # трогается с места плавно и разгоняется
		var side := (to - from).cross(Vector3.UP).normalized() * float(f["side"])
		nd.global_position = from.lerp(to, e) + (side + Vector3(0, float(f["up"]), 0)) * pow(sin(q * PI), 2.0)   # и вбок, и вверх — тоже с нуля
		nd.scale = Vector3.ONE * lerpf(float(f["size"]), minf(1.0, float(f["size"])), e)

func _comes_itself(it: Dictionary) -> bool:
	var pk: Dictionary = it.get("pickup", {})
	return _jcd().enabled and _jcd().magnet and CFG.auto_pickup and pk.has("hop") and not pk.has("full_warned") and not bool(pk.get("thrown", false)) and _add_to_inv_check(pk["item"])

# ───── ЗВУК ─────

func _pick_sound(id: String, at: Vector3) -> void:
	var d := _jcd()
	if not d.enabled or not d.notes:
		super(id, at)
		return
	var now := Time.get_ticks_msec()
	_jc_n = _jc_n + 1 if now - _jc_ms < int(d.notes_rest * 1000.0) else 0
	_jc_ms = now
	Audio.play(id, at, -5.0)
	Audio.play("loot_note", at, d.notes_volume, pow(2.0, float(JC_SCALE[mini(_jc_n, JC_SCALE.size() - 1)]) / 12.0))

func _take_item(pk: Dictionary) -> bool:
	var at := player.global_position
	var ok := super(pk)
	if ok and _jcd().enabled and _jc_rare(pk) and _sfx_on():
		_sfx.flash(at + Vector3(0, 0.15, 0), 0.9 * _jcd().rare_size, 0.4, _jc_col(pk), 0.3, 0.0, 0.6, 1.4)
	return ok

# ───── РЕДКАЯ ВЕЩЬ ─────

func _jc_rare(pk: Dictionary) -> bool:
	if not _jcd().rare or pk["kind"] != "item":
		return false
	var it: Dictionary = pk["item"]
	return String(it.get("slot", "")) == "wonder" or int(it.get("rarity", 0)) >= _jcd().rare_from or _jcd().rare_things.has(String(it.get("id", "")))

func _jc_col(pk: Dictionary) -> Color:
	return _sfx_soft(RARITY_COLORS[clampi(maxi(2, int((pk["item"] as Dictionary).get("rarity", 0))), 0, RARITY_COLORS.size() - 1)])

# a — через сколько секунд вылетит, b — когда упадёт
func _jc_shine(pk: Dictionary, a: float, b: float) -> void:
	if not _jc_rare(pk):
		return
	pk["t"] = float(pk["t"]) + _jcd().rare_wait
	var nd := pk["node"] as Node3D
	var col := _jc_col(pk)
	var k := _jcd().rare_size
	var tw := nd.create_tween()
	tw.tween_interval(maxf(0.01, a))
	tw.tween_callback(func() -> void:
		Audio.play("loot_rare", nd.global_position)
		if _sfx_on():
			_sfx.flash(nd.global_position + Vector3(0, 0.2, 0), 1.3 * k, 0.5, col, 0.4, 0.0, 1.0, 1.2)
			_sfx.trail(nd, 0.09, 1.2, col))
	tw.tween_interval(maxf(0.01, b - a))
	tw.tween_callback(func() -> void:
		if _sfx_on():
			var at := nd.global_position + Vector3(0, 0.35, 0)
			_sfx.flash(at, 1.7 * k, 0.75, col, -0.3, 0.0, 1.0, 1.7)
			_sfx.motes(Transform3D(Basis.IDENTITY, at), 1, 0.9 * k, 2.0, 1.1, col, 0.06))
