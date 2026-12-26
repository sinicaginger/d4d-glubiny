extends "res://scripts/dungeon/12n3_beasts.gd"
# ПРИРУЧИТЬ ВРАГА: ослабел в бою → угостить (E) → поймать моменты кольцом → идёт рядом, как остальные друзья (12n2_friends.gd).
# Правила — config/creatures.tres → «Приручить врага»; кого можно и чем поможет — config/enemies/*.tres → «Приручить».
# В книге и в отряде приручённый враг — "m:<id врага>", CreatureDef для него собирается здесь.

var _tm_defs := {}
var _tm_t := 0.0
var _tm_told := false

func _tame_ok(e: Dictionary) -> bool:
	var d: EnemyDef = Game.enemy_defs.get(String(e["kind"]))
	return d != null and d.tameable and not (e.has("fboss") or e.has("gboss") or e.has("lab") or e.has("small") or bool(e.get("key", false)) or String(e["name"]).begins_with("Тень: "))

func _tame_weak(e: Dictionary) -> bool:
	return float(e["hp"]) > 0.0 and float(e["hp"]) <= float(e["max_hp"]) * _crd().tame_hp and not bool(e.get("under", false)) and is_instance_valid(e["node"]) and _tame_ok(e)

func _tame_on() -> bool:
	return world_on and _crd().enabled and _crd().tame

func _cr_def(id: String) -> CreatureDef:
	if not id.begins_with("m:"):
		return super(id)
	if _tm_defs.has(id):
		return _tm_defs[id]
	var d: EnemyDef = Game.enemy_defs.get(id.substr(2))
	if d == null:
		return null
	var k := CreatureDef.new()
	k.id = id
	k.title = d.title
	k.likes = d.tame_likes
	k.hits = _crd().tame_hits
	k.ring_time = _crd().tame_ring
	k.ring_band = _crd().tame_band
	k.run = clampf(d.speed * 1.5, 5.0, 9.0)
	k.hover = float(MobSprites.row(d.id)[4]) if d.texture == null else d.hover_m
	k.help = d.tame_help
	k.help_power = d.tame_power
	k.fight = d.tame_fight
	k.fight_every = 2.2
	k.element = d.tame_element
	k.size = d.tame_size
	k.accent = d.model_accent
	k.coat = d.model_body
	k.paws = d.model_accent
	k.glow = Color(1.0, 0.85, 0.6)
	_tm_defs[id] = k
	return k

func _cr_dress(lk: CreatureLook, k: CreatureDef) -> void:
	if k.id.begins_with("m:") and Game.enemy_defs.has(k.id.substr(2)):
		lk.fig = _beast_figure(Game.enemy_defs[k.id.substr(2)])

func _cr_cry(k: CreatureDef, p: Vector3, vol := 0.0, pitch := 1.0) -> void:
	if k.id.begins_with("m:"):
		Audio.play_of("enemy_alert", k.id.substr(2), p, vol, pitch)
	else:
		super(k, p, vol, pitch)

func _cr_seen(id: String) -> bool:
	return id.begins_with("m:") or super(id)

func _cr_hot() -> void:
	super()
	_tm_defs = {}      # правка в P видна при следующем знакомстве и у тех, кого позовёшь снова

func _car_frame(delta: float) -> void:
	super(delta)
	_tm_t -= delta
	if _tm_t > 0.0 or Game.menu_bg or player == null or not _live() or not _tame_on():
		return
	_tm_t = 0.15
	for e: Dictionary in enemies:
		if e.has("weak_t") or not bool(e["aggro"]) or not _tame_weak(e):
			continue
		e["weak_t"] = _t + _crd().tame_spare
		e["stun"] = maxf(float(e["stun"]), _crd().tame_stun)
		_popup((e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) + 0.3, 0), "ослаб", Color(1.0, 0.9, 0.5))
		if not _tm_told:
			_tm_told = true
			_say(_crd().weak_text % String(e["name"]), 3.5)

func _find_interact() -> Dictionary:
	var best := super()
	if not cr_meet.is_empty() or driving or riding or not _tame_on() or not String(best.get("kind", "")) in ["", "rope_plan", "plant", "litter", "friend", "creature"]:
		return best
	var bd := _crd().reach + 0.6
	for e: Dictionary in enemies:
		if not _tame_weak(e) or not bool(e["aggro"]):
			continue
		var far := (e["node"] as Node3D).global_position.distance_to(player.global_position + Vector3(0, -0.9, 0))
		if far < bd:
			bd = far
			best = {"kind": "tame", "e": e, "pos": (e["node"] as Node3D).global_position}
	return best

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "tame":
		return super(it)
	var k := _cr_def("m:" + String(it["e"]["kind"]))
	var food := _cr_food(k)
	if food == "":
		return "%s ослаб. %s" % [k.title, _crd().no_food_text % _cr_likes(k)]
	return "[E] Приручить: %s (%s%s)" % [k.title, _mat_title(food).to_lower(), ", любимое" if _cr_loves(k, food) else ""]

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "tame":
		super()
		return
	var e: Dictionary = cur_interact["e"]
	var i := -1
	for j in enemies.size():
		if is_same(enemies[j], e):
			i = j
	if i < 0 or not _tame_weak(e):
		return
	var k := _cr_def("m:" + String(e["kind"]))
	if _cr_food(k) == "":
		_say(_crd().no_food_text % _cr_likes(k), 2.0)
		return
	# на время знакомства врага в мире нет: вместо него — существо с его моделью
	enemies.remove_at(i)
	if is_same(focus_enemy, e):
		focus_enemy = {}
	var n: Node3D = e["node"]
	n.visible = false
	_cr_root_make()
	var c := _cr_add(k, n.global_position, false, Vector2i(-999, -999))
	var lk: CreatureLook = c["node"]
	lk.position = _bird_ground(n.global_position) if surface else _ground(n.global_position)
	var to := player.global_position - lk.position
	lk.rotation.y = atan2(-to.x, -to.z)
	c["foe"] = e
	hurt_flash = 0.0
	cur_interact = {"kind": "creature", "c": c, "pos": lk.position}
	super()

func _cr_ran_text(c: Dictionary) -> String:
	return _crd().angry_text % (c["def"] as CreatureDef).title if c.has("foe") else super(c)

# сорвалось, отошла или ударили другие — он снова враг
func _cr_meet_end() -> void:
	var c: Dictionary = cr_meet.get("c", {})
	super()
	if not c.has("foe"):
		return
	var e: Dictionary = c["foe"]
	c.erase("foe")
	if _cr_alive(e):
		(e["node"] as Node3D).visible = true
		e["aggro"] = true
		e["stun"] = 0.6
		e["cd"] = 0.8
		enemies.append(e)
	if is_instance_valid(c["node"]):
		_cr_gone(c, false)

func _cr_flee(c: Dictionary, to: Vector3) -> void:
	if not (c["def"] as CreatureDef).id.begins_with("m:"):
		super(c, to)

func _cr_befriend(c: Dictionary) -> void:
	var e: Dictionary = c.get("foe", {})
	c.erase("foe")
	super(c)
	if e.is_empty():
		return
	# для заданий и опыта приручить — то же, что победить. Добычи нет: он сам теперь с тобой
	if not beast_met.has(_beast_key(e)):
		_beast_meet(e)
	_quest_on_kill(String(e["kind"]))
	if e.has("find"):
		call("_find_enemy_down", e)
	if not _purpose_on():      # иначе опыт за дружбу даёт 12n6_purpose.gd
		_gain_xp(int(round(float(e["xp"]) * _xp_mul(int(e.get("lvl", level))))), "tame", String(e["name"]))
	e["hp"] = 0.0      # для стаи, стражи и заданий его больше нет
	if is_instance_valid(e["node"]):
		(e["node"] as Node3D).queue_free()
