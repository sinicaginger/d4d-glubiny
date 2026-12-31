extends "res://scripts/dungeon/12z9b_scrap.gd"
# ВЕЩИ НА МЕСТЕ ГИБЕЛИ: всё, что отняла смерть (12z3_death.gd), лежит там, где герой погиб, и ждёт. Настройки — config/death.tres → leave.
# Живут в мире: sv["dropped"] = [{hero, at: [x, y, z], things: [{w: "inv"/"eq", k: ячейка, it}], gold, torches, litter, wonders, relics, spots}].
# Вторая смерть первую кучу не стирает. Погиб в воде — на последнем берегу, в пещере — у входа в неё: этажи каждый раз новые.

const DROP_SEEN := 16        # столько вещей видно на земле, остальные лежат под ними
const DROP_FAR := 90.0       # дальше не рисуются, м

var _drop_put: Array[Dictionary] = []     # что стоит в мире: {pile, node, it}

func _drops() -> Array:
	if not sv.get("dropped") is Array:
		sv["dropped"] = []
	return sv["dropped"]

func _drop_count(p: Dictionary) -> int:
	return (p["things"] as Array).size() + (p["relics"] as Array).size() + (p["wonders"] as Array).size()

func _drop_empty(p: Dictionary) -> bool:
	return _drop_count(p) == 0 and int(p["gold"]) <= 0 and int(p["torches"]) <= 0 and (p["litter"] as Dictionary).is_empty()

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
	if _drop_empty(p):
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
	var spots: Array = []
	for i in DROP_SEEN:
		var q := at + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.4 + 0.52 * sqrt(float(i)))
		var f := _drop_floor(q) if _drop_ok(q) else Vector3.INF
		if absf(f.y - at.y) > 0.9:
			f = at
		spots.append([f.x, f.y, f.z])
	p["spots"] = spots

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
	if not p.has("spots"):
		var c := _ground(Vector3(float(p["at"][0]), 0, float(p["at"][2])))
		p["at"] = [c.x, c.y, c.z]
		_drop_spots(p)
	var at := Vector3(float(p["at"][0]), float(p["at"][1]), float(p["at"][2]))
	var root := Node3D.new()
	root.name = "MyThings"
	root.position = at
	world_root.add_child(root)
	var pics: Array = []         # [картинка, модель, какой была вещь]
	for t: Dictionary in p["things"]:
		pics.append([_item_tex(t["it"]), _item_icon(t["it"])])
	for id: String in p["relics"]:
		if RELICS.has(id):
			pics.append([_relic_tex(id), _relic_icon(id)])
	if int(p["gold"]) > 0 or pics.is_empty():
		pics.push_front([_tex("coin"), _item_icon({"slot": "coin", "icon": "coin"})])
	for i in mini(pics.size(), DROP_SEEN):
		var n := _inst("res://scenes/entities/item.tscn") as Node3D
		n.position = Vector3(float(p["spots"][i][0]), float(p["spots"][i][1]), float(p["spots"][i][2])) - at
		n.scale = Vector3.ONE * _ltc().mob_size
		root.add_child(n)
		_item_look(n.get_node("Sprite") as Sprite3D, pics[i][0], pics[i][1])
		for s: Node in n.get_children():
			if s is GeometryInstance3D:
				(s as GeometryInstance3D).visibility_range_end = DROP_FAR
	var it := {"kind": "my_things", "pos": at + Vector3(0, 0.5, 0), "node": root, "pile": p}
	interacts.append(it)
	_drop_put.append({"pile": p, "node": root, "it": it})
	if _death().leave_on_map:
		surf_marks.append({"cell": _cell_of(at), "kind": "my_things", "always": true})

# ───── ПОДОБРАТЬ ─────

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "my_things":
		return super(it)
	var n := _drop_count(it["pile"])
	return "[E] " + _death().text_take + ("  ·  %d" % n if n > 0 else "")

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "my_things":
		super()
		return
	_drop_take(cur_interact["pile"])
	cur_interact = {}

# сперва надетое и каждая вещь в свою ячейку, потом остальное куда влезет. Что не влезло, остаётся лежать
func _drop_take(p: Dictionary) -> void:
	var had := _drop_count(p)
	var late: Array = []
	for t: Dictionary in p["things"]:
		var it: Dictionary = (t["it"] as Dictionary).duplicate(true)
		if String(t["w"]) == "eq" and (equip.get(String(t["k"]), {}) as Dictionary).is_empty():
			equip[String(t["k"])] = it
		elif String(t["w"]) == "inv" and int(t["k"]) < inv.size() and (inv[int(t["k"])] as Dictionary).is_empty():
			inv[int(t["k"])] = it
		else:
			late.append(t)
	p["things"] = late.filter(func(t: Dictionary) -> bool: return not _add_to_inv((t["it"] as Dictionary).duplicate(true)))
	_weapon_sync_all()
	if not (equip.get("shield", {}) as Dictionary).is_empty():
		_shield_look(equip["shield"])
	sv["gold"] = int(sv.get("gold", 0)) + int(p["gold"])
	torches += int(p["torches"])
	for k: String in p["litter"]:
		lit_bag[k] = int(lit_bag.get(k, 0)) + int(p["litter"][k])
	for id: String in p["wonders"]:
		wonders[id] = true
	for id: String in p["relics"]:
		if RELICS.has(id):
			_apply_relic(id)
	p["gold"] = 0
	p["torches"] = 0
	p["litter"] = {}
	p["wonders"] = []
	p["relics"] = []
	_recalc()
	_quest_hud()
	Audio.play("pickup", player.global_position)
	var left := _drop_count(p)
	if left > 0:
		_say("Рюкзак полон! Осталось лежать: %d" % left, 2.5)
	else:
		for i in range(_drops().size() - 1, -1, -1):
			if is_same(_drops()[i], p):
				_drops().remove_at(i)
	if had > left:
		_log("Свои вещи снова с тобой: %d" % (had - left), Color(1.0, 0.88, 0.6))
	_hero_save()
	_drop_sync()
