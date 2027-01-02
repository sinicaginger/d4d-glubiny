extends "res://scripts/dungeon/13f_strike_fx.gd"
# ГЛУБИНЫ · подземелье · ЦИФРЫ УРОНА (config/damage_numbers.tres, DamageNumbersDef): когда, какие и какого цвета. Рисует scripts/common/damage_numbers.gd.
# Цепочка файлов: 01_data → … → 13f_strike_fx → 13g_damage_numbers → dungeon.gd (каждый расширяет предыдущий).
#
# Удар (героя, друга, стрелы) сообщает о себе сам: _hit_enemy в 10_enemies.gd → _dmg_show.
# Всё остальное (огонь, яд, ток по воде, стена) ловится по упавшему e["hp"], поэтому новому источнику урона ничего писать не надо.
# e["hp"] ровно 0.0 — врага убрала сама игра (пропасть, взорвался): это не урон, цифры нет.

const DN_FILE := "res://config/damage_numbers.tres"
const DN_REST := 0.45      # урон не от удара: не чаще одной цифры за столько секунд, остальное складывается

var _dn: DamageNumbers
var _dn_d: DamageNumbersDef

func _dnd() -> DamageNumbersDef:
	if _dn_d == null:
		_dn_d = load(DN_FILE) as DamageNumbersDef if ResourceLoader.exists(DN_FILE) else DamageNumbersDef.new()
	return _dn_d

func _dn_on() -> bool:
	if not _dnd().enabled or world_root == null or not world_root.is_inside_tree():
		return false
	if not is_instance_valid(_dn) or _dn.is_queued_for_deletion():
		_dn = DamageNumbers.new(_dnd(), LAYER_MARKS)
		_dn.name = "DamageNumbers"
		world_root.add_child(_dn)
	return true

func _update_fx(delta: float) -> void:
	super(delta)
	if not _dn_on():
		if is_instance_valid(_dn):
			_dn.clear()
		return
	for e: Dictionary in enemies:
		_dn_watch(e)
	_dn.tick(delta)

func _dn_add(at: Vector3, n: float, col: Color, size: float, big := false, sign := "") -> void:
	var c := get_viewport().get_camera_3d()
	if c == null or c.global_position.distance_to(at) > _dnd().far:
		return
	_dn.add(at, "%s%d%s" % [sign, maxi(1, roundi(n)), "!" if big else ""], col, size, big)

# из верхней половины тела, не из полоски здоровья над головой
func _dn_at(e: Dictionary) -> Vector3:
	return (e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) * 0.7, 0)

func _dn_tint(el: int, base: Color) -> Color:
	return base.lerp(_elm().color(el), _dnd().element) if el > 0 and _elm().enabled else base

# ───── УДАР ─────

func _dmg_show(e: Dictionary, dmg: float, is_crit: bool, elem: String) -> void:
	super(e, dmg, is_crit, elem)
	if not _dn_on():
		return
	_dn_watch(e, dmg)      # сначала то, что накопилось до удара
	var d := _dnd()
	var pal := _el_pal or _mx_ask > 0
	if pal and not d.friends:
		return
	var el := _mx_ask if elem == "" else int(EL_BY.get(elem, 0))
	var k := _el_k(el, e)
	var size := d.friend_size if pal else 1.0
	if k > 1.01 or _mx_on() and (_mx_k(e, el) > 1.01 or not _mx_ice_of(e).is_empty()):
		size *= d.strong_size
	elif k < 0.99:
		size *= d.weak_size
	if is_crit:
		size *= d.crit_size
	_dn_add(_dn_at(e), dmg, _dn_tint(el, d.crit_color if is_crit else d.color), size, is_crit)

# ───── ОСТАЛЬНОЙ УРОН ─────

# hit — урон удара, который только что показан отдельно
func _dn_watch(e: Dictionary, hit := 0.0) -> void:
	var hp := float(e["hp"])
	var was := float(e.get("dn_hp", hp + hit))
	if e.get("dn_max") != e["max_hp"]:      # враг стал другим (ночь, сложность): это не рана
		was = hp + hit
		e["dn_max"] = e["max_hp"]
	e["dn_hp"] = hp
	var lost := was - hp - hit
	if lost > 0.01 and hp != 0.0:
		e["dn_sum"] = float(e.get("dn_sum", 0.0)) + lost
	if float(e.get("dn_sum", 0.0)) >= 0.5 and (_t >= float(e.get("dn_t", 0.0)) or hp <= 0.0):
		_dn_flush(e)

func _dn_flush(e: Dictionary) -> void:
	var n := float(e["dn_sum"])
	e["dn_sum"] = 0.0
	e["dn_t"] = _t + DN_REST
	if not _dnd().slow or not is_instance_valid(e["node"]) or bool(e.get("fell", false)):
		return
	var el := 0
	if float(e.get("mx_zap", -1.0)) > _t:
		el = 4
	elif float(e["burn_t"]) > 0.0:
		el = 1
	elif float(e["poison_t"]) > 0.0:
		el = 3
	elif float(e.get("mx_soak", -1.0)) > _t:
		el = 2
	_dn_add(_dn_at(e), n, _dn_tint(el, _dnd().color), _dnd().slow_size)

func _kill_enemy(i: int) -> void:
	if _dn_on():
		_dn_watch(enemies[i])      # последний урон: в следующем кадре врага уже нет в списке
	super(i)

# урон по другу (12n2e_friends_hp.gd)
func _dmg_friend(at: Vector3, dmg: float) -> void:
	super(at, dmg)
	if _dnd().friends_hurt and _dn_on():
		_dn_add(at, dmg, _dnd().hurt_color, _dnd().friend_size, false, "−")
