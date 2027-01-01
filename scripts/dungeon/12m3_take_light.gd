extends "res://scripts/dungeon/12m2_craft.gd"
# УБРАТЬ ЗА СОБОЙ: свой костёр складывается той же клавишей, что и ставится (key_fire), воткнутый факел забирают на E.
# Настройки — config/camp.tres «Костёр и факел: убрать». Чужие костры (привал странника, лагеря врагов) не трогаем.

# клавиша key_fire: рядом свой костёр — сложить, иначе — поставить перед собой
func _fire_key() -> void:
	var f := _fire_near()
	if f.is_empty():
		_place_light("fire")
		return
	var kit := f.has("kit")
	var back := 0 if kit else roundi(_wdef().campfire_cost * _camp().fire_back)
	_light_take(f, back)
	sitting = false   # сидела у огня — встаёт; друзья на привале встанут сами (12n2c_friends_camp.gd)
	_burst((f["pos"] as Vector3) + Vector3(0, 0.3, 0), Color(0.5, 0.47, 0.44), 12, 1.6)
	if kit:   # сделан в «Крафте» — так целым и возвращается; рюкзак полон — остаётся лежать
		var it := _mat_item(FIRE_KIT)
		if not _add_to_inv(it):
			_drop_item(f["pos"], it)
	if _surf_on:
		_hero_save()
	_log("Костёр сложен" + (", факелов: %d (+%d)" % [torches, back] if back > 0 else ""), Color(1.0, 0.8, 0.5))

# свой костёр, который сейчас сложится; пусто — рядом такого нет
func _fire_near() -> Dictionary:
	return _light_near("fire") if _camp().fire_fold else {}

# ближайший свой огонь этого вида, до которого можно дотянуться
func _light_near(kind: String) -> Dictionary:
	if driving or riding or climbing or wall_on or rope_on or swimming:
		return {}
	_own_lights = _own_lights.filter(func(l: Dictionary) -> bool: return is_instance_valid(l["node"]))
	var feet := player.global_position - Vector3(0, 0.9, 0)
	var best := {}
	var bd := _camp().take_reach
	for l: Dictionary in _own_lights:
		if String(l["kind"]) != kind or not (l["node"] as Node3D).is_inside_tree() or (l["node"] as Node3D).is_queued_for_deletion():
			continue   # надмир снят со сцены, пока герой в пещере
		var d := (l["pos"] as Vector3).distance_to(feet)
		if d < bd:
			bd = d
			best = l
	return best

func _light_take(l: Dictionary, back: int) -> void:
	var p: Vector3 = l["pos"]
	torches += back
	_own_lights.erase(l)
	for i in range(placed_lights.size() - 1, -1, -1):   # не точным сравнением: из сохранения числа приходят чуть округлёнными
		var o: Array = placed_lights[i]
		if _surf_on and String(o[0]) == String(l["kind"]) and Vector3(float(o[1]), float(o[2]), float(o[3])).distance_to(p) < 0.05:
			placed_lights.remove_at(i)
			break
	if String(l["kind"]) == "fire":
		for i in range(interacts.size() - 1, -1, -1):
			if String(interacts[i]["kind"]) == "campfire" and (interacts[i]["pos"] as Vector3).distance_to(p) < 0.7:
				interacts.remove_at(i)
		_fire_gone(p)
	(l["node"] as Node).queue_free()
	cur_interact = {}
	_fires_t = 0.0   # круг огня пропадает сразу
	Audio.play("pickup", player.global_position)
	if _surf_on:
		_hero_save()

# ───── ПОДПИСЬ ─────

# зовётся, когда рядом больше нечего нажать: у своего огня подпись видна, даже если стоишь к нему спиной
func _rope_prompt() -> Dictionary:
	var r := super()
	if not r.is_empty() and String(r["kind"]) != "rope_plan":
		return r
	var t := _light_near("torch") if _camp().torch_take else {}
	if not t.is_empty():
		return {"kind": "torch", "pos": t["pos"], "light": t}
	var f := _fire_near() if r.is_empty() else {}
	return {"kind": "campfire", "pos": (f["pos"] as Vector3) + Vector3(0, 0.6, 0), "back": true} if not f.is_empty() else r

func _interact_text(it: Dictionary) -> String:
	match String(it.get("kind", "")):
		"torch":
			return "[E] Забрать факел"
		"campfire":
			var f := _fire_near()
			if not f.is_empty() and (f["pos"] as Vector3).distance_to(it["pos"]) < 0.7:
				return "%s  ·  [%s] Сложить костёр" % [super(it), CFG.key_fire]
	return super(it)

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "torch":
		super()
		return
	var l: Dictionary = cur_interact["light"]
	if is_instance_valid(l["node"]):
		_light_take(l, 1)
		_log("Факел снова у тебя, всего: %d" % torches, Color(1.0, 0.8, 0.5))
