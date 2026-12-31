extends "res://scripts/dungeon/12o_way_events.gd"
# НАЧАЛО ИГРЫ И РАССКАЗЫ ЖИТЕЛЕЙ: встреча в поле, дорога в деревню за проводником, реплики шагов истории (StoryStepDef.says),
# кто из жителей уже в деревне и кто уже поручает дела (StoryNpcDef). Все слова и числа — в файле истории (world.tres → story).
# Нет истории или выключена — все жители на местах и говорят как раньше.
# В герое хранится только «встреча была»: poi_done, ключ INTRO_KEY.

const INTRO_KEY := "intro"

var _guide := {}            # проводник: {n, state: wait — ждёт героя, talked — зовёт, lead — ведёт, home, face, face0, path, i, t}
var _tell_n := {}           # кто рассказывает (пусто — никто)
var _tell_pages: Array[String] = []
var _tell_i := 0
var _tell_done := Callable()
var _people_t := 0.0

func _intro_on() -> bool:
	var d := _story()
	return d != null and d.enabled and d.intro and world_on and surface and story_i == 0 and not CFG.test_on and not Game.trial() \
		and not poi_done.has(INTRO_KEY) and not Game.nature_only() and try_biome == null and not _npc_of_role(d.intro_who).is_empty()

# ───── КТО УЖЕ В ДЕРЕВНЕ ─────

func _surf_car_spawn() -> void:
	super()
	_guide = {}
	_intro_after()

# и после постройки мира, и после возрождения без неё (12p_wake.gd)
func _intro_after() -> void:
	_lie_end()
	_tell_n = {}
	_after = {}
	_rope_at = Vector2i(-2, -2)
	_rope_way = []
	_rope_none = false
	_box_fix()
	_rope_old()
	_box_show()
	_people_sync(true)
	if _intro_on():
		_guide_place()

func _npc_here(n: Dictionary) -> bool:
	var s := _story_npc(String(n["role"]))
	if s == null or String(n["at"]) != "":
		return true
	var st := _story_step()
	if st != null and st.kind == 0 and st.target == String(n["role"]):
		return true
	if _dlv_on() and dlv_n < s.comes_deliveries:
		return false
	return captured_places.is_empty() or _cap_freed() >= s.comes_towers

func _people_sync(first := false) -> void:
	for n: Dictionary in village_npcs:
		if String(n["at"]) != "":
			continue
		var here := _npc_here(n)
		if here == not n.has("away"):
			continue
		if not first and here and _on_screen(n["pos"]):
			continue   # не из воздуха: появится, когда отвернёшься или отойдёшь
		_npc_away(n, not here)
		if here and not first:
			var s := _story_npc(String(n["role"]))
			if s != null and s.comes_text != "":
				_say(_story_fmt(s.comes_text), 5.0)

func _on_screen(p: Vector3) -> bool:
	return cam != null and cam.global_position.distance_to(p) < 60.0 and cam.is_position_in_frustum(p + Vector3.UP)

func _npc_away(n: Dictionary, away: bool) -> void:
	if away:
		var its := interacts.filter(func(it: Dictionary) -> bool: return String(it.get("npc", "")) == String(n["id"]))
		n["away"] = its
		for it: Dictionary in its:
			interacts.erase(it)
			if is_instance_valid(it.get("node")):
				(it["node"] as Node3D).visible = false   # у торговца это и прилавок
		cur_interact = {}
	else:
		for it: Dictionary in n["away"]:
			interacts.append(it)
			if is_instance_valid(it.get("node")):
				(it["node"] as Node3D).visible = true
		n.erase("away")
	(n["node"] as Node3D).visible = not away
	_npc_solid(n, not away)

func _npc_solid(n: Dictionary, on: bool) -> void:
	for ch: Node in (n["body"] as Node).get_children():
		if ch is CollisionShape3D:
			(ch as CollisionShape3D).set_deferred("disabled", not on)

func _npc_early(n: Dictionary) -> bool:
	var s := _story_npc(String(n.get("role", "")))
	return s != null and String(n.get("at", "")) == "" and _dlv_on() and dlv_n < s.asks_after

# ───── ВСТРЕЧА И ДОРОГА В ДЕРЕВНЮ ─────

func _guide_place() -> void:
	var n := _npc_of_role(_story().intro_who)
	var to := wild_dir if wild_now and start_cell == wild_cell else Vector2(0, -1)
	var a := _cc(start_cell)
	var spot := Vector3.INF
	for ang: float in [0.5, -0.5, 0.25, -0.25, 1.0, -1.0, 1.6, -1.6, 2.4, PI]:   # перед героем, чуть сбоку
		var v := to.rotated(ang) * (2.3 if _story().intro_lie else 3.4)
		var p := a + Vector3(v.x, 0, v.y)
		var c := _cell_of(p)
		if _at_wheels(p, 0.9):
			continue
		if _walk(c) and pool_map[_idx(c.x, c.y)] == 0 and String(surf_props.get(c, "start")) in ["start", "square"] and absf(_surf_h(p) - _surf_h(a)) < 0.9:
			spot = p
			break
	if spot == Vector3.INF:
		return   # встать негде: ждёт в деревне, заговорит, когда подойдёшь
	_guide = {"n": n, "state": "wait", "home": n["pos"], "face0": n["face"], "t": 0.0}
	n["face"] = ((a - spot) * Vector3(1, 0, 1)).normalized()
	_guide_put(spot)
	_guide["cells"] = _guide_cells(_cell_of(spot), _cell_of(_guide["home"]))
	_npc_sit(n, false)
	_lie_start()
	_dry_hush(_way_now, _hush_r())

# пока проводник не довёл, стаи не выходят и на его тропу (12f_way.gd). Дошли — тихо только на дороге с посылкой
func _hush_r() -> float:
	return _dlv().quiet_m if _dlv_quiet() and not _way_now.is_empty() else 0.0

# То же, пока идут пробовать верёвку: до обрыва новичок доходит без драки, босс земли на этой дороге его не трогает
func _dry_hush(way: Array[Vector2i], r: float) -> void:
	var led: Array[Vector2i] = []
	led.assign(_guide.get("cells", []))
	led.append_array(_rope_way)
	_rope_boss()
	if led.is_empty():
		super(way, r)
	elif r <= 0.0:
		super(led, _dlv().quiet_m)
	else:
		super(led + way, r)

func _guide_put(p: Vector3) -> void:
	var n: Dictionary = _guide["n"]
	p.y = _surf_h(p)
	(n["node"] as Node3D).position = p
	(n["body"] as Node3D).position = p + Vector3(0, 0.9, 0)
	n["pos"] = p
	for it: Dictionary in interacts:
		if String(it.get("npc", "")) == String(n["id"]):
			it["pos"] = p + Vector3(0, 1.0, 0)

func _guide_home() -> void:
	var n: Dictionary = _guide["n"]
	_guide_put(_guide["home"])
	n["face"] = _guide["face0"]
	n.erase("walk")
	_npc_solid(n, true)
	_npc_sit(n, _circle_on())
	_guide = {}
	_dry_hush(_way_now, _hush_r())

func _intro_talk() -> void:
	var d := _story()
	var n := _npc_of_role(d.intro_who)
	var pages: Array[String] = []
	if _lie != "":
		pages.append_array(d.intro_wake)
	_lie_n = pages.size()
	pages.append_array(_intro_around())
	pages.append_array(d.intro_says)
	if _box_due() and not _box_find().is_empty() and not _box_carried():
		pages.append_array(d.intro_box)
	pages.append_array(d.intro_go)
	_tell(n, pages, func() -> void:
		_lie_end()
		_poi_opened(INTRO_KEY)
		if not _guide.is_empty():
			_guide["state"] = "talked"
		_quest_hud()
		_hero_save())

# пока не поговорили, справа и посреди экрана ничего не подсказывает: всё скажет проводник
func _intro_hush() -> bool:
	return not _guide.is_empty() and String(_guide["state"]) == "wait"

func _story_tick(delta: float) -> void:
	if _intro_hush():
		return
	super(delta)
	var s := _story_step()
	var step := s != null and s.kind == 13 and surface
	var rope := step or surface and _rope_asked() and story_i > 0   # испытать верёвку: дорога до обрыва тихая
	if step and s.show_on_map:
		_story_cell = _rope_place()
	_story_box(s)
	if rope == _rope_way.is_empty() and (not rope or not _rope_none):
		_rope_way.clear()
		if rope and _dlv().quiet_n > 0 and _rope_place().x >= 0:
			_rope_way = _dry_way(village_cell, _rope_place()).duplicate()
		_rope_none = rope and _rope_way.is_empty()
		_dry_hush(_way_now, _hush_r())

# боссы земель стоят не стаями, их тихая дорога сама не касается
func _rope_boss() -> void:
	for e: Dictionary in enemies:
		if not e.has("fboss") or float(e["hp"]) <= 0.0:
			continue
		if e.has("rope_home"):
			e["home"] = e["rope_home"]
			e.erase("rope_home")
			e.erase("calm")
		if bool(e["aggro"]):
			continue
		var h := Vector2((e["home"] as Vector3).x, (e["home"] as Vector3).z)
		if _rope_way.any(func(c: Vector2i) -> bool: return h.distance_to((Vector2(c) + Vector2(0.5, 0.5)) * CELL) < _dlv().quiet_m):
			e["rope_home"] = e["home"]
			e["calm"] = true
			_dry_aside(e, _rope_way)

func _story_section() -> Dictionary:
	if _intro_hush():
		return {}
	var out := super()
	var w := _weak_text()
	if w != "":
		(out["lines"] as Array).append({"text": w, "state": 3})
	return out

# ───── У ВЫШКИ: видно, что охрана сильнее, а как погасла — человек оттуда рассказывает, что дальше ─────

const AFTER_FAR := 45.0     # дальше от погасшей вышки рассказа нет, м
var _after := {}            # {p — место, says, t — через сколько секунд}

func _weak_text() -> String:
	var s := _story_step()
	if s == null or s.kind != 12 or _story().weak_hint == "":
		return ""
	var p: Dictionary = _heart_place() if s.target != "" else (_cap_live()[0] if not _cap_live().is_empty() else {})
	return _story().weak_hint.format({"guard": int(p["lvl"]), "level": _might()}) if not p.is_empty() and _cap_gap(p) > 0 else ""

func _cap_free(p: Dictionary) -> void:
	if bool(p["done"]):
		return
	var from := story_i
	super(p)
	var d := _story()
	if d == null or not d.enabled:
		return
	for i in range(maxi(0, from), d.steps.size()):   # пришёл раньше, чем позвала история, — расскажут всё равно
		var s := d.steps[i]
		if s.kind == 12 and not s.after.is_empty() and (s.target == _cap_id(p) or s.target == "" and s.count == _cap_freed()):
			_after = {"p": p, "says": s.after, "t": d.after_wait}
			return

func _after_tick(delta: float) -> void:
	_after["t"] = float(_after["t"]) - delta
	if float(_after["t"]) > 0.0 or scr != "play" or not player.is_on_floor():
		return
	var p: Dictionary = _after["p"]
	var best := {}
	var bd := AFTER_FAR
	for m: Dictionary in p["people"]:
		if is_instance_valid(m["node"]):
			var dd := (m["node"] as Node3D).global_position.distance_to(player.global_position)
			if dd < bd:
				bd = dd
				best = m
	if best.is_empty():
		return
	var says: Array[String] = _after["says"]
	_after = {}
	_tell({"id": "captured", "name": (p["def"] as CapturedDef).people_name, "title": "", "role": "", "model": best["model"], "node": best["node"]}, says, func() -> void: pass)

# рассказывать может и тот, кто не живёт в деревне
func _npc_by_id(id: String) -> Dictionary:
	return _tell_n if not _tell_n.is_empty() and String(_tell_n["id"]) == id else super(id)

func _delivery_section() -> Dictionary:
	return {} if _intro_hush() or _box_section() else super()

# ───── ЯЩИК ПОЧТАЛЬОНА: лежит рядом с героем, и первым делом его несут в деревню, под кристалл ─────

const STEP_BOX := 14        # StoryStepDef.kind «Ящик к кристаллу»
const BOX_KEY := "box"      # poi_done: ящик донесён, он стоит под кристаллом
const CRYSTAL_VI := -3      # «адрес» этого ящика (у деревень 0 и больше, своя почта −1, люди у вышек −2)

var _box_node: Node3D

# история сейчас ждёт ящик у кристалла
func _box_due() -> bool:
	var s := _story_step()
	return s != null and s.kind == STEP_BOX and _dlv_on() and not CFG.test_on

func _box_is(c: Dictionary) -> bool:
	return int(c.get("vi", -1)) == CRYSTAL_VI

func _box_find() -> Dictionary:
	for c: Dictionary in _cargos() + cargo_ground:
		if _box_is(c):
			return c
	return {}

func _box_carried() -> bool:
	return _cargos().any(_box_is)

func _box_address(c: Dictionary) -> void:
	c["to"] = [village_cell.x, village_cell.y]
	c["vi"] = CRYSTAL_VI
	c["name"] = _story().box_to
	c["seen_note"] = true   # про бирку уже рассказали: поднимается сразу
	c.erase("home")

func _dlv_aim(c: Dictionary) -> bool:
	if not _box_is(c):
		return super(c)
	_box_address(c)
	return false

func _lost_first() -> void:
	if not _box_due():
		super()
		return
	if _dlv_lost_made or not _dlv().lost_parcel or dlv_n > 0:
		return
	for k: String in _dlv_defs:
		var cd: CargoDef = _dlv_defs[k]
		if not cd.lost or not cd.enabled:
			continue
		var look := Vector2(wild_dir) if wild_now else Vector2.ZERO
		var c := Vector2i(-1, -1)
		for r: float in [2.6, 4.0, 9.0]:
			for even: bool in [true, false]:
				if c.x < 0:
					c = _dlv_spot(start_cell, 1.5, r, look, even)
		if c.x < 0:
			return
		var g := _cargo_new(k, {"cell": village_cell, "vi": CRYSTAL_VI, "name": "", "dist": Vector2(village_cell - c).length() * CELL})
		_box_address(g)
		var p := _cc(c)
		g["lost"] = true
		g["pos"] = [p.x, p.z]
		cargo_ground.append(g)
		_dlv_lost_made = true
		return

# мир начат раньше, а история ещё в самом начале: ящик у почты, в поле или за спиной — теперь его ждут у кристалла
func _box_fix() -> void:
	if story_i == 1 and dlv_n == 0 and poi_done.has(INTRO_KEY) and not poi_done.has(BOX_KEY) \
			and (_cargos() + cargo_ground).any(func(c: Dictionary) -> bool: return _cargo_def(c).lost and not c.has("drop")):
		story_i = 0   # раньше к ящику вели верёвка и кузница; теперь с него всё начинается
		story_n = 0
	if not _box_due() or not _box_find().is_empty() or dlv_n > 0:
		return
	for c: Dictionary in _cargos():
		if _cargo_def(c).lost:
			_box_address(c)
			_cargo_fresh()
			return
	for g: Dictionary in cargo_ground.duplicate():
		if not _cargo_def(g).lost or g.has("drop"):
			continue
		if not _intro_on():
			_box_address(g)
			return
		_ground_remove(g)   # героя ещё не нашли — пусть и ящик лежит рядом с ним
	if _intro_on():
		_dlv_lost_made = false
		_lost_first()
		if not _box_find().is_empty():
			_ground_spawn(_box_find())

# пока героя не окликнули, ничего не зовёт
func _dlv_calls(c: Dictionary) -> bool:
	return super(c) and not (_box_is(c) and _intro_hush())

# справа про ящик уже сказала история: второй раз не повторяем
func _box_section() -> bool:
	return cargo_more.is_empty() and _box_due() and (_box_is(cargo) or cargo.is_empty())

func _box_at() -> Vector3:
	return _dlv_at(village_cell)

func _goal_pos() -> Vector3:
	return _box_at() if _box_is(cargo) else super()

func _dlv_place(c: Dictionary) -> String:
	return String(c["name"]) if _box_is(c) else super(c)

func _goal_who(vi: int) -> String:
	return _story().box_to if vi == CRYSTAL_VI else super(vi)

# на этой дороге засад нет
func _guards_set() -> void:
	if not _box_is(cargo):
		super()
		return
	_way_short = []
	_way_open = false
	_guards_off()

func _goal_box() -> void:
	super()
	for i in range(interacts.size() - 1, -1, -1):
		if String(interacts[i]["kind"]) == "crystal":
			interacts.remove_at(i)
	if surface and _box_carried():
		interacts.append({"kind": "crystal", "pos": _box_at() + Vector3(0, 1.0, 0)})

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) == "crystal":
		return "[E] " + _story().box_put
	return "[E] Взять: %s" % _cargo_def(it["cargo"]).title if String(it["kind"]) == "cargo" and _box_is(it["cargo"]) else super(it)

# донёс: ящик остаётся под кристаллом, тот вспыхивает и поднимается выше
func _box_put() -> void:
	var box := {}
	for c: Dictionary in _cargos():
		if _box_is(c):
			box = c
	if box.is_empty():
		return
	_cargo_lead(box)
	cargo = cargo_more.pop_front() if not cargo_more.is_empty() else {}
	route_pts.clear()
	if not poi_done.has(BOX_KEY):
		poi_done.append(BOX_KEY)
	_box_show()
	_crystal_up = 1.0
	Audio.play("crate", _box_at())
	Audio.play("quest_turn_in")
	_story_event(STEP_BOX)
	_cargo_fresh()
	_hero_save()

func _box_show() -> void:
	if is_instance_valid(_box_node):
		_box_node.queue_free()
	if not surface or not poi_done.has(BOX_KEY):
		return
	for k: String in _dlv_defs:
		if (_dlv_defs[k] as CargoDef).lost:
			_box_node = _cargo_mesh(_dlv_defs[k])
			world_root.add_child(_box_node)
			_box_node.position = _box_at()
			_box_node.rotation.y = 0.5
			return

# цель одна: ящик в траве — кольцо на нём, взял — карта ведёт к кристаллу сама.
# Просят отнести посылку, а в руках пусто — кольцо на ближайшей почте
func _story_box(s: StoryStepDef) -> void:
	if s == null or not surface or not s.show_on_map:
		return
	if s.kind == STEP_BOX:
		for g: Dictionary in cargo_ground:
			if _box_is(g):
				var at := _ground_at(g)
				_story_cell = _cell_of(Vector3(at.x, 0, at.y))
	elif s.kind == 11 and cargo.is_empty() and _story_cell.x < 0:
		var best := INF
		for p: Dictionary in _posts:
			var l := Vector2((p["cell"] as Vector2i) - _cell_of(player.global_position)).length()
			if int(p["vi"]) < SHELTER_VI and l < best:
				best = l
				_story_cell = p["cell"]
		for g: Dictionary in cargo_ground:
			if not g.has("drop") and _dlv_calls(g):
				var at := _ground_at(g)
				_story_cell = _cell_of(Vector3(at.x, 0, at.y))

# первая дорога — за проводником: о зверях по пути расскажем в другой раз
func _cr_first_look(k: CreatureDef, rare: bool) -> void:
	if _guide.is_empty():
		super(k, rare)

func _guide_tick(delta: float) -> void:
	var d := _story()
	var n: Dictionary = _guide["n"]
	var node := n["node"] as Node3D
	var gap := Vector2(player.global_position.x - node.position.x, player.global_position.z - node.position.z).length()
	match String(_guide["state"]):
		"wait":
			_guide["t"] = float(_guide["t"]) + delta
			if _lie == "before":
				return   # пока идёт то, что показано перед встречей
			if float(_guide["t"]) >= (0.8 if _lie != "" else d.intro_after) and gap < 8.0 and player.is_on_floor() and scr == "play":
				_intro_talk()
			elif gap > 60.0 and not _on_screen(node.position):
				_guide_home()   # герой ушёл сам: поговорят в деревне
		"talked":
			if _box_due() and not _box_find().is_empty() and not _box_carried():
				if gap > 60.0 and not _on_screen(node.position):
					_guide_home()   # герой ушёл без ящика — встретятся в деревне
			elif not d.guide:
				if gap > 30.0 and not _on_screen(node.position) and not _on_screen(_guide["home"]):
					_guide_home()
			else:
				_guide["path"] = _guide_path(node.position, _guide["home"])
				_guide["i"] = 0
				_guide["state"] = "lead"
				_npc_solid(n, false)   # идёт сквозь траву и героя, а не толкается
		"lead":
			var path: PackedVector2Array = _guide["path"]
			if path.is_empty() or gap > 70.0:
				if not _on_screen(node.position) and not _on_screen(_guide["home"]) or gap > 90.0:
					_guide_home()
				return
			var at := Vector2(node.position.x, node.position.z)
			var left := d.guide_speed * delta
			# отстал герой — ждёт лицом к нему; пошёл дальше, только когда тот снова близко
			var close := node.position.distance_to(_guide["home"]) < 16.0   # уже в деревне: идёт на своё место
			var hold := not close and gap > (d.guide_wait * 0.7 if bool(_guide.get("hold", false)) else d.guide_wait)
			var i: int = _guide["i"]
			var me := Vector2(player.global_position.x, player.global_position.z)
			if hold and me.distance_to(path[-1]) < at.distance_to(path[-1]):
				hold = false   # герой ушёл вперёд — догоняет
				left *= 1.5
			_guide["hold"] = hold
			n["walk"] = not hold
			if hold:
				n["face"] = Vector3(me.x - at.x, 0, me.y - at.y).normalized()
				return
			while left > 0.0 and i < path.size():
				var v := path[i] - at
				if v.length() > 0.01:
					n["face"] = Vector3(v.x, 0, v.y).normalized()
				if v.length() <= left:
					left -= v.length()
					at = path[i]
					i += 1
				else:
					at += v.normalized() * left
					left = 0.0
			_guide["i"] = i
			_guide_put(Vector3(at.x, 0, at.y))
			if i >= path.size():
				_guide_home()

# путь точками: посуху (12f_way.gd), углы срезаны
func _guide_path(a: Vector3, b: Vector3) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cells := _guide_cells(_cell_of(a), _cell_of(b))
	if cells.is_empty():
		return out
	for k in range(1, cells.size() - 1):
		var p := _cc(cells[k])
		var p0 := _cc(cells[k - 1])
		var p1 := _cc(cells[k + 1])
		if _at_wheels(p, 3.0) or String(surf_props.get(cells[k - 1], "")) == "near_rock" or String(surf_props.get(cells[k + 1], "")) == "near_rock":
			out.append(Vector2(p.x, p.z))   # здесь углов не срезаем
			continue
		out.append(Vector2((p0.x + p.x * 2.0 + p1.x) * 0.25, (p0.z + p.z * 2.0 + p1.z) * 0.25))
	out.append(Vector2(b.x, b.z))
	return out

# машина, мотоцикл или птица стоят здесь (с запасом more, м): на карте проходимых клеток их нет
func _at_wheels(p: Vector3, more: float) -> bool:
	for it: Dictionary in interacts:
		var kind := String(it["kind"])
		if (kind == "car" or kind == "mount") and is_instance_valid(it.get("node")):
			var q := (it["node"] as Node3D).global_transform.affine_inverse() * p
			var half := Vector2(1.1, 2.5) if kind == "car" and int(it.get("veh", 0)) == 0 else Vector2(0.6, 1.2)
			if absf(q.x) < half.x + more and absf(q.z) < half.y + more:
				return true
	return false

# дорога посуху в обход того, что стоит на колёсах
func _guide_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	_dry_keep.erase([a, b, _dry_how()])   # путь мог запомниться, а участок земли — уже смениться: нужен и он
	var way := _dry_way(a, b)
	var grid: AStarGrid2D = _dry_grid.get(_dry_how())
	if way.is_empty() or grid == null or not grid.is_in_boundsv(way[0]) or not grid.is_in_boundsv(way[-1]):
		return way
	# вплотную к камням — только если иначе никак: проводник пройдёт, а герой за ним упрётся
	var hard := {}
	for y in range(grid.region.position.y, grid.region.end.y):
		for x in range(grid.region.position.x, grid.region.end.x):
			var c := Vector2i(x, y)
			if String(surf_props.get(c, "")) == "near_rock":
				hard[c] = grid.get_point_weight_scale(c)
				grid.set_point_weight_scale(c, float(hard[c]) + 8.0)
	var out: Array[Vector2i] = []
	for more: float in [2.0, 1.2, 0.6]:   # стороной не обойти — протискиваемся ближе
		var shut := _guide_shut(grid, way, more)
		out = grid.get_id_path(way[0], way[-1])
		for c: Vector2i in shut:
			grid.set_point_solid(c, false)
		if not out.is_empty():
			break
	for c: Vector2i in hard:
		grid.set_point_weight_scale(c, hard[c])
	return out if not out.is_empty() else way

# закрыть на время клетки, где стоят машина, мотоцикл, птица (с запасом more, м) и соседи
func _guide_shut(grid: AStarGrid2D, way: Array[Vector2i], more: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var shut := func(c: Vector2i) -> void:
		if c != way[0] and c != way[-1] and grid.is_in_boundsv(c) and not grid.is_point_solid(c):
			grid.set_point_solid(c, true)
			out.append(c)
	for it: Dictionary in interacts:
		if String(it["kind"]) in ["car", "mount"]:
			var c0 := _cell_of(it["pos"])
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var c := c0 + Vector2i(dx, dy)
					if _at_wheels(_cc(c), more):
						shut.call(c)
	for n: Dictionary in village_npcs:   # и сквозь соседей не ходит
		if String(n["at"]) == "":
			shut.call(_cell_of(n["pos"]))
	return out

func _npc_tick(delta: float) -> void:
	super(delta)
	if not surface or not world_on:
		return
	_people_t -= delta
	if _people_t <= 0.0:
		_people_t = 0.5
		_people_sync()
	if not _guide.is_empty():
		_guide_tick(delta)
	if not _after.is_empty():
		_after_tick(delta)

# ───── ГЕРОЯ НАХОДЯТ В ПОЛЕ: темно, слышен голос; открыл глаза — лежит в траве, над ним житель; потом сел, потом встал ─────

var _lie := ""              # пусто — на ногах, before — идёт пролог, lie — лежит, sit — сидит
var _lie_t := 0.0
var _lie_n := 0             # сколько реплик слышит лёжа
var _lie_dark := 0.0        # темнота сейчас: 1 — глаза закрыты
var _lie_want := 0.0        # к чему она идёт
var _lie_cam := 0.0         # камера ближе и ниже, пока герой на земле
var _lie_cover: ColorRect

func _lie_start() -> void:
	_lie = "before"
	_lie_t = 0.0
	_lie_n = 0
	_lie_dark = 1.0
	_lie_want = 1.0
	orb_pitch = -0.5
	if _lie_cover == null:
		_lie_cover = ColorRect.new()
		_lie_cover.color = Color.BLACK
		_lie_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		_lie_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var on := talk_ui.get_parent() if talk_ui != null else hud_ui.get_parent()
		on.add_child(_lie_cover)
		if talk_ui != null:
			on.move_child(_lie_cover, talk_ui.get_index())   # поверх игры и полосок, но под словами
	_lie_show()
	_intro_before()

# что рядом с лежащим героем: одна реплика после окликов (12p_angel.gd — статуя)
func _intro_around() -> Array[String]:
	return []

# МЕСТО ДЛЯ ПРОЛОГА: всё, что показывают до встречи в поле. Экран уже чёрный, герой лежит; закончилось — позвать _wake_scene()
func _intro_before() -> void:
	_wake_scene()

# сцена в поле: из черноты слышен голос, герой открывает глаза. Без intro_lie — просто светлеет, и герой на ногах
func _wake_scene() -> void:
	if _lie != "before":
		return
	_guide["t"] = 0.0
	_lie_t = 0.0
	_lie = "lie"
	if not _story().intro_lie:
		_lie_end()

# следующая реплика: после первой открывает глаза, а когда оклики кончились — моргнул и уже сидит
func _lie_page(i: int) -> void:
	if i < _lie_n:
		_lie_want = 0.0
	elif _lie == "lie":
		_lie = "sit"
		_lie_dark = 1.0
		_lie_want = 0.0
		sit_pitch0 = -0.25
		sitting = true

# зовёт dungeon.gd каждый кадр: при разговоре мир стоит, а глаза открываются
func _lie_tick(delta: float) -> void:
	_lie_cam = move_toward(_lie_cam, 0.0 if _lie == "" else 1.0, delta / (1.5 if _lie == "" else 0.1))
	if _lie == "" and _lie_dark <= 0.0:
		return
	_lie_t += delta
	if _lie != "" and _guide.is_empty() and _tell_n.is_empty():
		_lie_end()   # встреча не состоялась
	_lie_dark = move_toward(_lie_dark, _lie_want, delta / 1.4)
	_lie_show()

func _lie_show() -> void:
	if _lie_cover != null:
		_lie_cover.visible = _lie_dark > 0.0
		_lie_cover.color.a = smoothstep(0.0, 1.0, _lie_dark)

func _lie_end() -> void:
	if _lie == "":
		return
	_lie = ""
	_lie_want = 0.0
	sitting = false
	orb_pitch = -0.25

# вид со стороны (dungeon.gd): 0 — как обычно, 1 — показать и при разговоре, 2 — лежит
func _lie_pose() -> int:
	return 0 if _lie == "" else (1 if _lie == "sit" or _lie_t < 0.3 else 2)   # первые кадры стоит в темноте: тело принимает позу

# ───── РАССКАЗ: несколько реплик подряд ─────

func _tell(n: Dictionary, pages: Array[String], done: Callable) -> void:
	if talk_ui == null or pages.is_empty():
		for t: String in pages:
			_say(_story_fmt(t), 6.0)
		done.call()
		return
	_tell_n = n
	_tell_pages = pages
	_tell_i = 0
	_tell_done = done
	_talk_npc_id = String(n["id"])
	_set_scr("talk")
	talk_ui.speed = _wdef().npc_type_speed
	_talk_face(n)
	talk_ui.say(_talk_who(), _story_fmt(pages[0]))

func _talk_next() -> void:
	if _tell_n.is_empty():
		var n := _npc_by_id(_talk_npc_id)
		if _post_mode == "" and _talk_state == "hello" and not n.is_empty() and _npc_early(n):
			# рано просить о помощи: только свои задания (config/quests), случайных не предлагает
			quest_board = quest_board.filter(func(q: Dictionary) -> bool: return String(q.get("npc", "")) != _talk_npc_id or q.has("own"))
			_own_quest_sync(n)
			if not (quest_board + quests).any(func(q: Dictionary) -> bool: return String(q.get("npc", "")) == _talk_npc_id):
				_talk_close()
				return
		super()
		return
	_tell_i += 1
	if _lie != "" and _tell_i < _tell_pages.size():
		_lie_page(_tell_i)
	if _tell_i < _tell_pages.size():
		talk_ui.say(_talk_who(), _story_fmt(_tell_pages[_tell_i]))
	else:
		_talk_close()

# дослушали или пропустили (Esc) — одинаково
func _talk_close() -> void:
	super()
	if not _tell_n.is_empty():
		_tell_n = {}
		_tell_done.call()

func _npc_hello(n: Dictionary) -> String:
	var s := _story_npc(String(n.get("role", "")))
	if s != null and s.early != "" and _npc_early(n):
		return _story_fmt(s.early)
	return super(n)

# кто перед героем: житель родной деревни (за стойкой таверны — хозяйка)
func _npc_front() -> Dictionary:
	var it := cur_interact
	var n := _npc_by_id(String(it.get("npc", "")))
	if n.is_empty() and String(it.get("kind", "")) == "tavern" and not it.has("inn"):
		n = _npc_of_role("keeper")
	return n if not n.is_empty() and String(n["at"]) == "" else {}

func _interact() -> void:
	if String(cur_interact.get("kind", "")) == "crystal":
		_box_put()
		return
	var n := _npc_front()
	if not n.is_empty():
		if _intro_on() and String(n["role"]) == _story().intro_who:
			_intro_talk()
			return
		var s := _story_step()
		if (_rope_asked() or s != null and s.kind == 13) and _rope_count() == 0 and String(n["role"]) == _rope_giver() and not (s != null and s.kind == 0 and s.target == String(n["role"])):
			_tell(n, [_story().rope_again] as Array[String], func() -> void: _rope_gift())
			return
		if _box_due() and _guide.is_empty() and _story().box_hush != "" and not _box_find().is_empty():
			_tell(n, [_story().box_hush] as Array[String], func() -> void: pass)
			return
		if s != null and s.kind == 0 and s.target == String(n["role"]) and not s.says.is_empty():
			_tell(n, _step_says(s), func() -> void: _story_event(0, s.target))
			return
		if not _guide.is_empty() and is_same(_guide["n"], n) and not _story().intro_go.is_empty():
			_tell(n, _story().intro_go, func() -> void: pass)
			return
	super()

# что житель говорит на шаге истории
func _step_says(s: StoryStepDef) -> Array[String]:
	return s.says

# до родной деревни дойти можно всегда; верёвку негде испытать — шаг пропускается
func _story_cant(s: StoryStepDef) -> bool:
	if s.kind == STEP_BOX:
		return _guide.is_empty() and _box_find().is_empty()
	if s.kind == 13:
		return not _rope_def().enabled or _rope_place().x < 0
	if s.kind == 7 and s.target == "captured" and _cap_freed() > 0:
		return true   # вышка уже погашена — дорогу туда герой знает
	return false if s.kind == 7 and s.target == "home" else super(s)

# ───── ВЕРЁВКА: даёт житель (StoryStepDef.gives_rope), испытать — у обрыва рядом с деревней ─────

const ROPE_FAR := 70        # дальше от деревни обрыв не ищем, клеток
const ROPE_HIGH := 5.0      # ищем обрыв повыше, метров; такого нет — подойдёт самый близкий
var _rope_at := Vector2i(-2, -2)   # где испытать верёвку: −2 — ещё не искали, −1 — такого места нет
var _rope_way: Array[Vector2i] = []     # дорога из деревни к этому обрыву, пока он нужен
var _rope_none := false                # дороги туда нет: не искать каждый кадр
var _rope_y0 := INF         # на какой высоте герой взялся за верёвку

func _rope_later() -> bool:
	var d := _story()
	if d == null or not d.enabled or not d.intro or CFG.test_on or not world_on:
		return false
	for i in range(maxi(0, story_i), d.steps.size()):
		if d.steps[i].gives_rope:
			return true
	return false

# при входе в мир: новому герою верёвки даст житель, а не рюкзак
func _rope_give() -> void:
	if _rope_given or not _rope_later():
		super()
		return
	if wild_now and level == 1:
		for i in inv.size():
			if not (inv[i] as Dictionary).is_empty() and String((inv[i] as Dictionary).get("slot", "")) == "rope":
				inv[i] = {}

func _story_check() -> void:
	var was := story_i
	super()
	var d := _story()
	for i in range(was, mini(story_i, d.steps.size() if d != null else 0)):
		if d.steps[i].gives_rope:
			_rope_gift()
			if not d.steps.any(func(s: StoryStepDef) -> bool: return s.kind == 13):   # а в истории такого шага нет
				_rope_ask()

# ─ побочное задание «испытать верёвку»: в герое (poi_done) хранится, что его дали и что оно сделано ─

const ROPE_ASK := "rope_ask"
const ROPE_OK := "rope_ok"

func _rope_ask() -> void:
	if _story().rope_side and not poi_done.has(ROPE_ASK):
		poi_done.append(ROPE_ASK)
		_quest_hud()

func _rope_asked() -> bool:
	var d := _story()
	return d != null and d.enabled and d.rope_side and world_on and poi_done.has(ROPE_ASK) and not poi_done.has(ROPE_OK) \
		and _rope_def().enabled and (not surface or _rope_place().x >= 0)

# кто дал верёвки, тот даст и новые
func _rope_giver() -> String:
	for s: StoryStepDef in _story().steps:
		if s.gives_rope:
			return s.target
	return ""

func _rope_section() -> Dictionary:
	if not _rope_asked():
		return {}
	var d := _story()
	return {"title": d.rope_head, "lines": [{"text": _story_fmt(d.rope_title), "state": 3}, {"text": _story_fmt(d.rope_hint if _rope_count() > 0 else d.rope_lost), "state": 3}]}

func _rope_row() -> Dictionary:
	if not _rope_asked():
		return {}
	var d := _story()
	var t := _story_fmt(d.rope_hint if _rope_count() > 0 else d.rope_lost)
	return {"title": d.rope_head, "desc": "[color=#ffe08a]%s[/color]\n\n[i]%s[/i]" % [_story_fmt(d.rope_title), t.left(1).to_upper() + t.substr(1)],
		"progress": -1.0, "progress_text": "", "reward": "Награда: %d опыта" % _xp_worth("story", d.rope_xp) if d.rope_xp > 0 and _lv_on() else "", "story": true}

func _rope_tried() -> void:
	if not _rope_asked():
		return
	poi_done.append(ROPE_OK)
	var t := _story_fmt(_story().rope_title)
	_log("✔ %s" % t, Color(0.7, 1.0, 0.7))
	Audio.play("quest_done")
	if _story().rope_xp > 0:
		_gain_xp(_story().rope_xp, "story", t, true)
	_quest_hud()
	_hero_save()

# маленькое кольцо у обрыва, только на большой карте
func _delivery_map(origin: Vector2, px: float, clip: Rect2) -> void:
	super(origin, px, clip)
	if big_map and surface and _rope_asked():
		var p := origin + (Vector2(_rope_place()) + Vector2(0.5, 0.5)) * px
		if clip.has_point(p):
			overlay.draw_arc(p, 7.0, 0.0, TAU, 24, Color(0, 0, 0, 0.6), 3.5)
			overlay.draw_arc(p, 7.0, 0.0, TAU, 24, Color(0.85, 0.8, 0.65), 1.6)

# до убранных из истории шагов дошёл раньше: верёвка уже испытана (шагов тогда было на три больше, четвёртый — верёвка)
var _rope_step0 := -1
func _story_load(h: Dictionary) -> void:
	super(h)
	_rope_step0 = -1
	var me: Array = (h.get("stories", {}) as Dictionary).get(_story_id(), [])
	if String(h.get("story_id", "")) == _story_id():
		me = [int(h.get("story", 0)), 0, int(h.get("story_v", 0))]
	if me.size() > 2 and int(me[2]) == 4 and _story_added() < 4:
		_rope_step0 = int(me[0])

func _rope_old() -> void:
	if _rope_step0 == 3:
		_rope_ask()   # задание уже висело — осталось, но теперь побочным
	elif _rope_step0 > 3 and not poi_done.has(ROPE_OK):
		poi_done.append(ROPE_OK)
	_rope_step0 = -1

func _rope_gift() -> void:
	var n := _rope_def().start_count
	if not _rope_def().enabled or n <= 0 or (_rope_given and _rope_count() > 0):
		return
	_rope_given = true
	var it := _make_rope(n)
	if not _add_to_inv(it):
		_drop_item(player.global_position + _look_flat(), it)   # рюкзак полон — ляжет рядом
	_log("Верёвка ×%d: подойди к обрыву или скале и нажми E" % n, Color(0.9, 0.8, 0.55))
	Audio.play("quest_take")
	_hero_save()

# ближайший к деревне обрыв, куда можно дойти и где верёвка закрепится
func _rope_place() -> Vector2i:
	if _rope_at.x != -2:
		return _rope_at
	_rope_at = Vector2i(-1, -1)
	var rd := _rope_def()
	for r in range(4, ROPE_FAR):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1) if absi(dy) == r else [-r, r]:
				var c := village_cell + Vector2i(dx, dy)
				if not _inb(c.x - 3, c.y - 3) or not _inb(c.x + 3, c.y + 3) or dry_map.size() != MAP_W * MAP_H or dry_map[_idx(c.x, c.y)] != 2:
					continue
				var p := _cc(c)
				p.y = _surf_raw(p.x, p.z)
				for v: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
					var q := p + v * 3.5
					q.y = _surf_raw(q.x, q.z)
					if absf(q.y - p.y) < rd.min_height or minf(p.y, q.y) < _wdef().water_level + 0.3:
						continue
					var pl := _rope_scan(p + Vector3(0, 0.9, 0), v, rd.near, rd.near)
					if not pl.is_empty() and bool(pl["ok"]) and bool(pl["terrain"]) and float(pl["h"]) <= minf(rd.throw_height, rd.length * 0.6):
						if _rope_at.x < 0:
							_rope_at = c
						if float(pl["h"]) >= ROPE_HIGH:
							_rope_at = c
							return c
	return _rope_at

func _story_fmt(t: String) -> String:
	if "{cliff}" in t:
		var c := _rope_place()
		var v := Vector2(c - village_cell)
		t = t.replace("{cliff}", "" if c.x < 0 else GOAL_SIDES[posmod(int(round(v.angle() / (PI * 0.25))), 8)] + " от деревни")
	return super(t)

# сколько поднялись или спустились, пока держались
func _rope_tick(delta: float) -> void:
	super(delta)
	if not rope_on:
		_rope_y0 = INF
	elif _rope_y0 == INF:
		_rope_y0 = player.global_position.y
	elif absf(player.global_position.y - _rope_y0) > 2.0:
		_rope_y0 = player.global_position.y
		_story_event(13)
		_rope_tried()
