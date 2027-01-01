extends "res://scripts/dungeon/12z9b_scrap.gd"
# ВЕЩИ НА МЕСТЕ ГИБЕЛИ: всё, что отняла смерть (12z3_death.gd), лежит там, где герой погиб, и ждёт. Настройки — config/death.tres → leave.
# Каждая вещь лежит отдельно и подбирается как любая добыча: наступить или [E]. Кнопки «забрать всё разом» нет.
# Живут в мире: sv["dropped"] = [{hero, at: [x, y, z], things: [{w, k, it / n / id, at: [x, y, z]}]}]. w: "inv" и "eq" — ячейка k, ещё "gold", "torches", "litter", "wonder", "relic".
# Вторая смерть первую кучу не стирает. Погиб в воде — на последнем берегу, в пещере — у входа в неё: этажи каждый раз новые.

const DROP_FAR := 90.0       # дальше не рисуются, м
const DROP_STEP := 0.9       # с такого расстояния подбирается сама (как в 11_combat.gd)

var _drop_put: Array[Dictionary] = []     # что стоит в мире: {pile, thing, node, it}
var _drop_save_t := 0.0                   # подобрал — сохраниться, когда закончит

func _drops() -> Array:
	if not sv.get("dropped") is Array:
		sv["dropped"] = []
	return sv["dropped"]

# прежние сохранения держали золото, факелы и прочее отдельно от вещей: сложить в один список
func _drop_bits(p: Dictionary) -> Array:
	var th: Array = p["things"]
	for k: String in ["gold", "torches"]:
		if int(p.get(k, 0)) > 0:
			th.append({"w": k, "n": int(p[k])})
		p.erase(k)
	if not (p.get("litter", {}) as Dictionary).is_empty():
		th.append({"w": "litter", "n": p["litter"]})
	for id: String in p.get("wonders", []):
		th.append({"w": "wonder", "id": id})
	for id: String in p.get("relics", []):
		if RELICS.has(id):
			th.append({"w": "relic", "id": id})
	for k: String in ["litter", "wonders", "relics", "spots"]:
		p.erase(k)
	return th

# ───── ГИБЕЛЬ ─────

# сравнить, что было до смерти и что осталось: разница и лежит на земле. Новую ношу, которую отнимает _death_loss, добавь сюда
func _death_loss() -> String:
	var bag: Array = _plain(_lab_own_inv())
	var worn: Dictionary = _plain(equip)
	var was := {"gold": int(sv.get("gold", 0)), "torches": torches, "litter": lit_bag.duplicate(), "wonders": wonders.keys(), "relics": relics.duplicate()}
	if not held.is_empty():   # вещь на курсоре в окне инвентаря: в ячейках её уже нет
		bag.append(_plain(held))
	var text := super()
	if not _death().enabled or not _death().leave:
		return text
	var p := {"hero": _hero_id(), "things": [], "gold": int(was["gold"]) - int(sv.get("gold", 0)), "torches": int(was["torches"]) - torches,
		"litter": was["litter"] if lit_bag.is_empty() else {}, "wonders": (was["wonders"] as Array).filter(func(id: String) -> bool: return not wonders.has(id)),
		"relics": was["relics"] if relics.is_empty() else []}
	for i in bag.size():
		if not (bag[i] as Dictionary).is_empty() and (i >= inv.size() or (inv[i] as Dictionary).is_empty()):
			(p["things"] as Array).append({"w": "inv", "k": i, "it": bag[i]})
	for k: String in worn:
		if not (worn[k] as Dictionary).is_empty() and not equip.has(k):
			(p["things"] as Array).append({"w": "eq", "k": k, "it": worn[k]})
	if _drop_bits(p).is_empty():
		return text
	var at := _drop_at()
	p["at"] = [at.x, at.y, at.z]
	if surface:
		_drop_spots(p)
	_drops().append(p)
	return _death().text_left

func _drop_at() -> Vector3:
	if not surface:
		for cv: Dictionary in surf_caves:
			if cv["cell"] == cave_from:
				var f: Vector2i = cv["front"]
				return _cc(f + f - cave_from)
		return _cc(cave_from if cave_from.x >= 0 else start_cell)
	var p := player.global_position
	if _drop_ok(p):
		return _drop_floor(p)
	var land: Vector3 = get("_land_pos")
	if land != Vector3.INF:
		if _drop_ok(land):
			return _drop_floor(land)
		p = land
	for i in range(1, 160):   # по спирали до ближайшего места, куда можно дойти
		var q := p + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * sqrt(float(i)) * CELL
		if _drop_ok(q):
			return _drop_floor(q)
	return _cc(start_cell)

func _drop_ok(p: Vector3) -> bool:
	var c := _cell_of(p)
	return _inb(c.x, c.y) and _walk(c) and not _in_water(c)

# на что ляжет вещь: пол дома, мост, крыша — по лучу вниз, иначе земля
func _drop_floor(p: Vector3) -> Vector3:
	var g := _ground(p)
	var out: Array[RID] = [player.get_rid()]
	for i in 4:
		var rq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), Vector3(p.x, g.y - 1.0, p.z), 1, out)
		var hit := get_world_3d().direct_space_state.intersect_ray(rq)
		if hit.is_empty():
			break
		if hit["collider"] is StaticBody3D:
			return Vector3(p.x, maxf(g.y, (hit["position"] as Vector3).y), p.z)
		out.append(hit["rid"])   # враг, машина или друг — не пол
	return g

func _drop_spots(p: Dictionary) -> void:
	var at := Vector3(float(p["at"][0]), float(p["at"][1]), float(p["at"][2]))
	var th: Array = p["things"]
	for i in th.size():
		if (th[i] as Dictionary).has("at"):
			continue
		var q := at + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.5 + 0.6 * sqrt(float(i)))
		var f := _drop_floor(q) if _drop_ok(q) else Vector3.INF
		if absf(f.y - at.y) > 0.9:
			f = at
		th[i]["at"] = [f.x, f.y, f.z]

# ───── НА ЗЕМЛЕ ─────

func _surf_car_spawn() -> void:
	super()
	_drop_sync()

func _st_back() -> void:   # вышла из пещеры: надмир снова на месте
	super()
	_drop_sync()

func _world_end_run(won: bool) -> bool:
	var r := super(won)
	_drop_sync()
	return r

func _drop_sync() -> void:
	if not surface or not is_instance_valid(world_root):
		return
	for i in range(_drop_put.size() - 1, -1, -1):
		_drop_hide(i)
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return String(m["kind"]) != "my_things")
	if try_biome != null or Game.nature_only():
		return
	for p: Dictionary in _drops():
		if String(p["hero"]) == _hero_id():
			_drop_show(p)

func _drop_hide(i: int) -> void:
	var o: Dictionary = _drop_put[i]
	if is_instance_valid(o["node"]):
		(o["node"] as Node).queue_free()
	for j in interacts.size():
		if is_same(interacts[j], o["it"]):
			interacts.remove_at(j)
			break
	_drop_put.remove_at(i)

func _drop_show(p: Dictionary) -> void:
	var old := p.has("spots")   # из прежнего сохранения: высота уже верна
	var th := _drop_bits(p)
	if th.any(func(t: Dictionary) -> bool: return not t.has("at")):
		if not old:   # погиб в пещере: высота у входа ещё не известна
			var c := _ground(Vector3(float(p["at"][0]), 0, float(p["at"][2])))
			p["at"] = [c.x, c.y, c.z]
		_drop_spots(p)
	for t: Dictionary in th:
		_drop_node(p, t)
	if _death().leave_on_map and not th.is_empty() and not p.has("thrown"):   # брошенное рукой (12z9k_throw_things.gd) на карте не метим
		surf_marks.append({"cell": _cell_of(Vector3(float(p["at"][0]), 0, float(p["at"][2]))), "kind": "my_things", "always": true, "pile": p})

# как она выглядит и зовётся
func _drop_item_of(t: Dictionary) -> Dictionary:
	match String(t["w"]):
		"gold": return {"slot": "coin", "icon": "coin", "name": "золото, %d" % int(t["n"])}
		"torches": return {"slot": "torch", "icon": "torch", "name": "факелы, %d" % int(t["n"])}
		"litter":
			var ks: Array = (t["n"] as Dictionary).keys()
			var it := _mat_item(String(ks[0]))
			return {"slot": "mat", "icon": "gem", "name": "мешок с мусором"} if it.is_empty() else it.merged({"name": "мешок с мусором"}, true)
		"wonder": return _make_wonder(String(t["id"]))
		"relic": return {"slot": "relic", "id": t["id"], "name": RELICS[t["id"]][0]}
	return t["it"]

func _drop_node(p: Dictionary, t: Dictionary) -> void:
	var n := _inst("res://scenes/entities/item.tscn") as Node3D
	n.name = "MyThing"
	n.position = Vector3(float(t["at"][0]), float(t["at"][1]), float(t["at"][2]))
	n.scale = Vector3.ONE * _ltc().mob_size
	world_root.add_child(n)
	var look := _drop_item_of(t)
	var relic := String(t["w"]) == "relic"
	_item_look(n.get_node("Sprite") as Sprite3D, _relic_tex(t["id"]) if relic else _item_tex(look), _relic_icon(t["id"]) if relic else _item_icon(look))
	if String(t["w"]) == "gold" and AnimeBuild.on():   # золото — та же монета, что падает с врагов
		n.scale = Vector3.ONE
		(n.get_node("Sprite") as Sprite3D).hide()
		(n.get_node("Shadow") as Sprite3D).pixel_size *= 0.35
		var coin := _gold_look()
		coin.position.y = GOLD_UP
		n.add_child(coin)
	for s: Node in n.get_children():
		if s is GeometryInstance3D:
			(s as GeometryInstance3D).visibility_range_end = DROP_FAR
	var it := {"kind": "my_things", "pos": n.position + Vector3(0, 0.5, 0), "node": n, "pile": p, "thing": t}
	interacts.append(it)
	_drop_put.append({"pile": p, "thing": t, "node": n, "it": it})

# ───── ПОДОБРАТЬ: ПО ОДНОЙ, КАК ЛЮБУЮ ДОБЫЧУ ─────

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "my_things":
		return super(it)
	return "[E] Подобрать: %s" % _iname(_drop_item_of(it["thing"]))

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "my_things":
		super()
		return
	var it := cur_interact
	cur_interact = {}
	if not _drop_take(it["pile"], it["thing"]):
		_say("Инвентарь полон!", 1.5)

func _update_pickups(delta: float) -> void:
	super(delta)
	if _drop_save_t > 0.0:
		_drop_save_t -= delta
		if _drop_save_t <= 0.0:
			_hero_save()
	var pp := player.global_position
	for i in range(_drop_put.size() - 1, -1, -1):
		if i >= _drop_put.size():
			continue
		var o: Dictionary = _drop_put[i]
		var d: Vector3 = pp - ((o["it"] as Dictionary)["pos"] as Vector3)
		if absf(d.y - 0.4) > 1.7 or Vector2(d.x, d.z).length() > DROP_STEP:
			o.erase("full")
			continue
		if o.has("full") or not CFG.auto_pickup and not String(o["thing"]["w"]) in ["gold", "relic"]:   # золото и реликвии подбираются всегда
			continue
		if not _drop_take(o["pile"], o["thing"]):
			o["full"] = true   # скажет один раз, пока не отойдёт
			_say("Инвентарь полон!", 1.5)

# вещь встаёт туда, где была, если там свободно: надетая надевается. Нет места — лежит дальше
func _drop_take(p: Dictionary, t: Dictionary) -> bool:
	match String(t["w"]):
		"gold": sv["gold"] = int(sv.get("gold", 0)) + int(t["n"])
		"torches": torches += int(t["n"])
		"litter":
			for k: String in t["n"]:
				lit_bag[k] = int(lit_bag.get(k, 0)) + int(t["n"][k])
		"wonder": wonders[String(t["id"])] = true
		"relic": _apply_relic(String(t["id"]))
		_:
			var it: Dictionary = (t["it"] as Dictionary).duplicate(true)
			var k: Variant = t["k"]
			if String(t["w"]) == "eq" and (equip.get(String(k), {}) as Dictionary).is_empty():
				equip[String(k)] = it
				if String(k) == "shield":
					_shield_look(it)
			elif String(t["w"]) == "inv" and int(k) < inv.size() and (inv[int(k)] as Dictionary).is_empty():
				inv[int(k)] = it
			elif not _add_to_inv(it):
				return false
			_weapon_sync_all()
	var look := _drop_item_of(t)
	_popup(player.global_position + Vector3(0, 0.9, 0), "+ " + _iname(look), RARITY_COLORS[int(look.get("rarity", 0))])
	if CFG.log_pickups:
		_log("Подобрано: " + _iname(look), RARITY_COLORS[int(look.get("rarity", 0))])
	Audio.play("gold" if String(t["w"]) == "gold" else "pickup", player.global_position)
	var th: Array = p["things"]
	for i in th.size():
		if is_same(th[i], t):
			th.remove_at(i)
			break
	for i in _drop_put.size():
		if is_same(_drop_put[i]["thing"], t):
			_drop_hide(i)
			break
	if th.is_empty():
		for i in range(_drops().size() - 1, -1, -1):
			if is_same(_drops()[i], p):
				_drops().remove_at(i)
		surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return not m.has("pile") or not is_same(m["pile"], p))
	_recalc()
	_quest_hud()
	_drop_save_t = 1.5
	return true
