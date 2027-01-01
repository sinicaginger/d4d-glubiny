extends "res://scripts/dungeon/12z9m_friend_place.gd"
# ДЕЛА ДЛЯ ДРУЗЕЙ: друга оставляют дома с поручением — огород, стройка или сбор. Настройки — config/friend_work.tres (FriendWorkDef),
# какие бывают дела — config/friend_jobs (FriendJobDef). Поручают в бестиарии, раздел «Дела» (scripts/ui/friend_jobs_cards.gd).
# Время дел идёт вместе с грядками (_gar_pass): герой рядом, далеко, в пещере или спит. Рядом с героем то же самое друг делает на глазах (_fj_act).
# Герой помнит: h["friends"]["jobs"] = {id друга: {job — имя файла, t — накоплено минут}}.
# Мир помнит: sv["fr_basket"] = {x, z, items: {id: сколько}, new: {…}}, sv["fr_plans"] = [{h — как в sv["yard"], t}], sv["fr_home"] — есть ли где работать.
# ДЛЯ ДРУГИХ ФАЙЛОВ: _fj_job(id) — чем занят друг, {} — ничем; _fj_set(id, дело) — поручить: имя файла, "" — просто дома, "near" — рядом с героем.

const FJ_FILE := "res://config/friend_work.tres"
const FJ_DIR := "res://config/friend_jobs/"
const FJ_BED := 0
const FJ_BUILD := 1
const FJ_GATHER := 2

var cr_jobs := {}
var _fj_d: FriendWorkDef = null
var _fj_a: Array = []
var _fj_y := {}                # где работают: двор или земля вокруг дома, как в _yd_yards
var _fj_key := []
var _fj_t := 0.0
var _fj_hot_t := 0.0
var _fj_md := ""
var _fj_node: Node3D = null    # корзина
var _fj_it := {}
var _fj_sig := 0
var _fj_ghosts: Array = []     # намётки в мире: [запись, узел]
var _fj_mat: StandardMaterial3D = null
var _fj_seen := -999.0         # когда герой в последний раз был у корзины

func _fjd() -> FriendWorkDef:
	if _fj_d == null:
		_fj_d = load(FJ_FILE) as FriendWorkDef if ResourceLoader.exists(FJ_FILE) else FriendWorkDef.new()
	return _fj_d

func _fj_on() -> bool:
	return world_on and _fjd().enabled and _crd().enabled and try_biome == null and not Game.nature_only()

func _fj_jobs() -> Array:
	if _fj_a.is_empty():
		_fj_a = _dir_res(FJ_DIR).filter(func(r: Resource) -> bool: return r is FriendJobDef)
	return _fj_a.filter(func(j: FriendJobDef) -> bool: return j.enabled and (j.kind != FJ_BED or _gar_on()))

func _fj_id(j: FriendJobDef) -> String:
	return j.resource_path.get_file().get_basename()

func _fj_job(id: String) -> FriendJobDef:
	if not _fj_on() or not cr_jobs.has(id):
		return null
	for j: FriendJobDef in _fj_jobs():
		if _fj_id(j) == String(cr_jobs[id]["job"]):
			return j
	return null

# кто сейчас при деле, [id…]. kind −1 — при любом
func _fj_ids(kind := -1) -> Array:
	var near := _fr_ids()
	return cr_jobs.keys().filter(func(id: String) -> bool:
		var j := _fj_job(id)
		return j != null and (kind < 0 or j.kind == kind) and _cr_friend(id) and not near.has(id) and _cr_def(id) != null)

func _fj_set(id: String, job: String) -> void:
	if job == "near":
		if not cr_team.has(id):
			_cr_take(id)
		return
	if cr_team.has(id):
		_cr_take(id)
	cr_trial = null
	if job == "":
		cr_jobs.erase(id)
	elif not cr_jobs.has(id) or String(cr_jobs[id]["job"]) != job:
		cr_jobs[id] = {"job": job, "t": 0.0}
	for f: Dictionary in _yd_res:
		if f["id"] == id:
			_fj_end(f)

func _cr_take(id: String) -> void:
	super(id)
	for q: String in cr_team:
		cr_jobs.erase(q)

func _fj_quick(id: String, j: FriendJobDef) -> bool:
	var d := _cr_def(id)
	return d != null and _elm().enabled and j.quick.has(d.element)

func _fj_speed(id: String, j: FriendJobDef) -> float:
	var v := _gr_view(id)
	return _fjd().speed * (j.quick_k if _fj_quick(id, j) else 1.0) * (1.0 + _fjd().per_level * float(maxi(0, int(v.get("lvl", 1)) - 1)))

func _fj_tired(id: String) -> bool:
	return _crd().hp_on and bool((cr_hp.get(id, {}) as Dictionary).get("out", false))

# ───── МЕСТО: ДВОР ИЛИ ЗЕМЛЯ ВОКРУГ ДОМА ─────

func _fj_place() -> Dictionary:
	if not surface:
		return {}
	var b: Dictionary = _dom_all[0] if not _dom_all.is_empty() else {}
	var key := [_yd_yards.size(), _yd_edges.size(), str(b.get("box")), str(b.get("o")), _fjd().around]
	if key == _fj_key:
		return _fj_y
	_fj_key = key
	_fj_y = _yd_big()
	if _fj_y.is_empty() and not b.is_empty():
		var bx: Rect2 = b["box"]
		var o := _dom_o(b)
		var r := Rect2(bx.position + Vector2(o.x, o.z), bx.size)
		var c0 := _cell_of(Vector3(r.position.x, 0, r.position.y))
		var c1 := _cell_of(Vector3(r.end.x - 0.01, 0, r.end.y - 0.01))
		var list: Array = []
		var cells := {}
		for y in range(c0.y - _fjd().around, c1.y + _fjd().around + 1):
			for x in range(c0.x - _fjd().around, c1.x + _fjd().around + 1):
				var c := Vector2i(x, y)
				if not _inb(x, y) or not _walk(c) or pool_map[_idx(x, y)] == 1 or String(surf_props.get(c, "")) in ["home", "house", "rock", "tree"] \
						or surf_road.size() > 0 and surf_road[_idx(x, y)] == 1 or absf(_surf_raw((float(x) + 0.5) * CELL, (float(y) + 0.5) * CELL) - o.y) > 2.5:
					continue
				list.append(c)
				cells[c] = true
		if list.size() > 3:
			var m := r.get_center()
			_fj_y = {"cells": cells, "list": list, "mid": Vector3(m.x, _surf_raw(m.x, m.y), m.y)}
	sv["fr_home"] = not _fj_y.is_empty()
	return _fj_y

func _fj_has_place() -> bool:
	return not _fj_place().is_empty() if surface else bool(sv.get("fr_home", false))

func _yd_res_tick(delta: float) -> void:
	super(delta)
	if _yd_yards.is_empty() and delta > 0.0:
		var y := _fj_place() if not _yd_res.is_empty() else {}
		if y.is_empty():
			return
		for f: Dictionary in _yd_res:
			if is_instance_valid(f["node"]):
				_fr_always(f, delta)
				_yd_roam(f, y, delta)

# без забора дома живут только те, у кого есть дело
func _yd_home_ids() -> Array:
	var work := _fj_ids()
	return (work + super().filter(func(id: String) -> bool: return not work.has(id))).slice(0, _gar().live_most)

# занятый делом друг не сидит одновременно на своей лежанке
func _dom_lives(e: Dictionary) -> bool:
	return super(e) and not (_fj_job(String(e.get("fr", ""))) != null and _fj_has_place())

# ───── КОРЗИНА ─────

func _fj_basket() -> Dictionary:
	if not sv.get("fr_basket") is Dictionary:
		sv["fr_basket"] = {"items": {}, "new": {}}
	return sv["fr_basket"]

func _fj_items() -> Dictionary:
	return _fj_basket()["items"]

func _fj_full() -> bool:
	var n := 0
	for id: String in _fj_items():
		n += int(_fj_items()[id])
	return n >= _fjd().basket

func _fj_put(id: String, n: int, quiet := false) -> void:
	if n <= 0 or not _materials().has(id):
		return
	_fj_items()[id] = int(_fj_items().get(id, 0)) + n
	if not quiet:
		_fj_basket()["new"][id] = int((_fj_basket()["new"] as Dictionary).get(id, 0)) + n

func _fj_pay(id: String, n: int) -> void:
	var left := int(_fj_items().get(id, 0)) - n
	if left > 0:
		_fj_items()[id] = left
	else:
		_fj_items().erase(id)

# «полено ×6, черника ×3»
func _fj_words(items: Dictionary, most := 4) -> String:
	var ids := items.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return int(items[a]) > int(items[b]))
	var out: Array = ids.slice(0, most).map(func(id: String) -> String: return "%s ×%d" % [tr(_mat_title(id)).to_lower(), int(items[id])])
	return ", ".join(out) + ("…" if ids.size() > most else "")

func _fj_take_all() -> void:
	var got := {}
	var full := false
	for id: String in _fj_items().keys():
		var n := int(_fj_items()[id])
		while n > 0:
			var k := n
			while k > 0 and not _add_to_inv(_mat_item(id, k)):
				k /= 2
			if k == 0:
				full = true
				break
			n -= k
			got[id] = int(got.get(id, 0)) + k
		_fj_pay(id, int(_fj_items()[id]) - n)
	_fj_basket()["new"] = {}
	if not got.is_empty():
		_say("Из корзины: %s" % _fj_words(got, 5), 2.5)
		Audio.play("pickup", _fj_it["pos"], -4.0)
		_recalc()
		_hero_save()
	if full:
		_say("Рюкзак полон, остальное лежит в корзине", 2.0)

# место для корзины: у двери, если её нет — у стены или в середине двора
func _fj_spot(y: Dictionary) -> Vector3:
	var from: Vector3 = y["mid"]
	for b: Dictionary in _dom_all:
		for dr: Array in b["doors"]:
			if bool(dr[3]):
				var d: Vector2i = HM_SIDES[int(dr[2])]
				from = _dom_porch(b["o"], dr, 0.9, b["R"]) + Vector3(float(d.y), 0, float(d.x)) * 1.7
				break
	var best := Vector3.INF
	var bd := INF
	for c: Vector2i in y["list"]:
		for k in 4:
			var p := Vector3((float(c.x) + 0.25 + 0.5 * float(k % 2)) * CELL, 0, (float(c.y) + 0.25 + 0.5 * float(k / 2)) * CELL)
			var d := Vector2(p.x - from.x, p.z - from.z).length()
			if d < bd and _yd_item_bad(YD_LAMP, {"x": p.x, "z": p.z, "q": 0}) == "":
				bd = d
				best = Vector3(p.x, _surf_raw(p.x, p.z), p.z)
	return best

func _fj_basket_drop() -> void:
	if not _fj_it.is_empty():
		interacts.erase(_fj_it)
		if is_same(cur_interact, _fj_it):
			cur_interact = {}
	_fj_it = {}
	if is_instance_valid(_fj_node):
		_fj_node.queue_free()
	_fj_node = null
	_fj_sig = 0

func _fj_basket_tick() -> void:
	var y := _fj_place()
	var on := _fj_on() and not y.is_empty() and (not _fj_ids().is_empty() or not _fj_items().is_empty())
	if not on:
		if is_instance_valid(_fj_node):
			_fj_basket_drop()
		return
	var s := _fj_basket()
	if not is_instance_valid(_fj_node):
		_fj_it = {}
		var at := Vector3.INF
		if s.has("x") and (y["cells"] as Dictionary).has(_cell_of(Vector3(float(s["x"]), 0, float(s["z"])))):
			at = Vector3(float(s["x"]), _surf_raw(float(s["x"]), float(s["z"])), float(s["z"]))
		else:
			at = _fj_spot(y)
			if at == Vector3.INF:
				return
			s["x"] = at.x
			s["z"] = at.z
		_fj_node = Node3D.new()
		_fj_node.name = "Basket"
		world_root.add_child(_fj_node)
		_fj_node.position = at
		_fj_node.scale = Vector3.ONE * _fjd().basket_size
		var mi := MeshInstance3D.new()
		mi.mesh = _fj_mesh()
		mi.visibility_range_end = 90.0
		_fj_node.add_child(mi)
		var body := StaticBody3D.new()
		_fj_node.add_child(body)
		_dom_solid(body, Vector3(-0.36, -0.2, -0.36), Vector3(0.36, 0.5, 0.36))
		_fj_it = {"kind": "fbasket", "pos": at + Vector3(0, 0.5, 0), "node": _fj_node}
		interacts.append(_fj_it)
	# что лежит сверху
	var sig := hash(_fj_items())
	if sig != _fj_sig:
		_fj_sig = sig
		for n: Node in _fj_node.get_children():
			if n is Sprite3D:
				n.queue_free()
		var ids := _fj_items().keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return int(_fj_items()[a]) > int(_fj_items()[b]))
		for i in mini(3, ids.size()):
			var sp := _fj_pic(ids[i], 0.42)
			sp.position = [Vector3(0, 0.6, 0.06), Vector3(-0.2, 0.55, -0.08), Vector3(0.21, 0.54, -0.06)][i]
			_fj_node.add_child(sp)

func _fj_pic(id: String, size: float) -> Sprite3D:
	var s := Sprite3D.new()
	var it := _mat_item(id)
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_item_look(s, _item_tex(it), _item_icon(it))
	s.pixel_size = size / float(maxi(1, s.texture.get_width())) if s.texture != null else 0.01
	s.visibility_range_end = 40.0
	return s

# плетёная корзина с ручкой: прутья через один, по краю жгут
func _fj_mesh() -> Mesh:
	var vg := VoxGrid.new()
	vg.setup(0.52, 0.95, 0.12, 0.045)
	for iy in vg.h:
		for ix in vg.w:
			for iz in vg.w:
				var q := vg.pos(ix, iy, iz)
				var r := Vector2(q.x, q.z).length()
				var wide := 0.3 + 0.13 * clampf(q.y / 0.5, 0.0, 1.0)
				if q.y < 0.5 and r < wide and (r > wide - 0.1 or q.y < 0.1):
					var side := int(floor((atan2(q.z, q.x) / TAU + 0.5) * 18.0))
					vg.vset(ix, iy, iz, 3 if q.y > 0.43 or q.y < 0.05 else 1 + (side + int(q.y / 0.09)) % 2)
	for i in 30:
		var a := PI * float(i) / 30.0
		var b := PI * float(i + 1) / 30.0
		vg.line(Vector3(cos(a) * 0.4, 0.46 + sin(a) * 0.42, 0), Vector3(cos(b) * 0.4, 0.46 + sin(b) * 0.42, 0), 0.04, 0.04, 3)
	var w := _fjd().wicker
	return AnimeBuild.grid(vg, [Color.BLACK, w, w.darkened(0.2), w.darkened(0.34)], _own_mat())

# ───── ВРЕМЯ ИДЁТ ─────

func _gar_pass(minutes: float) -> void:
	if minutes > 10000.0 or not _fj_on() or cr_jobs.is_empty() or not _fj_has_place():
		super(minutes)
		return
	# ночь сна и другие большие куски — по две минуты: полил, выросло, собрал, посадил
	var n := clampi(ceili(minutes / 2.0), 1, 60)
	for i in n:
		super(minutes / float(n))
		_fj_pass(minutes / float(n), minutes > 1.0)

func _fj_rests(id: String) -> bool:
	return _fj_tired(id) or _is_night() and not _fjd().at_night

# lump — время пролетело разом: тогда работают все и без дороги туда-сюда
func _fj_pass(minutes: float, lump: bool) -> void:
	for id: String in _fj_ids():
		if _fj_tired(id) or not lump and _fj_rests(id):
			continue
		var j := _fj_job(id)
		var s: Dictionary = cr_jobs[id]
		s["t"] = float(s["t"]) + minutes * _fj_speed(id, j)
		var seen := not lump and _yd_res.any(func(f: Dictionary) -> bool: return f["id"] == id and is_instance_valid(f["node"]))
		for k in 20:
			var t := _fj_task(id, j)
			if t.is_empty():      # делать нечего: время впустую не копится
				s["t"] = 0.0
				break
			if float(s["t"]) < float(t["cost"]):
				break
			if seen:              # подойдёт и сделает сам (_fj_act)
				s["t"] = minf(float(s["t"]), float(t["cost"]) + 1.0)
				break
			_fj_do(id, t)

# ближайшее дело: {do, cost, at, …}; {} — дела нет
func _fj_task(id: String, j: FriendJobDef) -> Dictionary:
	match j.kind:
		FJ_BED:
			for b: Dictionary in _fj_beds(id):
				if b["crop"] != "" and float(b["left"]) <= 0.0:
					return {"do": "reap", "h": b, "cost": _fjd().bed_minutes}
				if b["crop"] == "" and _fj_seed(b) != null:
					return {"do": "sow", "h": b, "cost": _fjd().bed_minutes}
				if b["crop"] != "" and float(b.get("wet", 0.0)) <= 0.0:
					return {"do": "water", "h": b, "cost": _fjd().bed_minutes}
			# все грядки ухожены и засажены: семена не нужны
			if not _gar_saved().is_empty() and _gar_saved().all(func(h: Dictionary) -> bool: return String(h["crop"]) != ""):
				return {}
		FJ_BUILD:
			var p := _fj_plan_for(id)
			if not p.is_empty():
				return {"do": "build", "plan": p, "cost": _fjd().build_minutes + float(_fj_lack(p["h"])) * _fjd().fetch_minutes}
	return {} if _fj_full() else {"do": "bring", "cost": j.minutes}

# грядки; те, к которым уже идёт другой, в конце не стоят — их нет
func _fj_beds(id: String) -> Array:
	return _gar_saved().filter(func(h: Dictionary) -> bool:
		return not _yd_res.any(func(f: Dictionary) -> bool:
			return f["id"] != id and f.has("job") and is_same((f["job"]["task"] as Dictionary).get("h"), h)))

# что посадить: то же, что росло, иначе любые семена из корзины
func _fj_seed(h: Dictionary) -> CropDef:
	var c := _gar_crop(String(h.get("was", "")))
	if c != null and (bool(h.get("keep", false)) or int(_fj_items().get(c.seed, 0)) > 0):
		return c
	for q: CropDef in _gar_crops():
		if int(_fj_items().get(q.seed, 0)) > 0:
			return q
	return null

func _fj_bed_of(h: Dictionary) -> Dictionary:
	for b: Dictionary in _gar_all:
		if is_same(b["h"], h):
			return b
	return {}

func _fj_do(id: String, t: Dictionary) -> void:
	var s: Dictionary = cr_jobs[id]
	var j := _fj_job(id)
	s["t"] = maxf(0.0, float(s["t"]) - float(t["cost"]))
	match String(t["do"]):
		"water":
			var b := _fj_bed_of(t["h"])
			t["h"]["wet"] = _gar().water_minutes
			if not b.is_empty() and surface:
				if _fj_near((b["root"] as Node3D).position, 40.0):
					_yd_water(b)
				else:
					_gar_show(b)
		"reap":
			var h: Dictionary = t["h"]
			var c := _gar_crop(String(h["crop"]))
			if c != null:
				_fj_put(c.crop, randi_range(c.gives.x, maxi(c.gives.x, c.gives.y)))
				h["was"] = h["crop"]
				h["keep"] = randf() < c.seed_back
			h["crop"] = ""
			h["left"] = 0.0
			_fj_bed_show(h, Color(1.0, 0.9, 0.5))
		"sow":
			var h: Dictionary = t["h"]
			var c := _fj_seed(h)
			if c == null:
				return
			if bool(h.get("keep", false)) and _gar_id(c) == String(h.get("was", "")):
				h.erase("keep")
			else:
				_fj_pay(c.seed, 1)
			h["crop"] = _gar_id(c)
			h["left"] = c.minutes * _gar().grow_time
			_fj_bed_show(h, _gar().soil.lightened(0.25))
		"build":
			if not surface or not _fj_build(t["plan"]):
				return
		"bring":
			var what := String(t.get("what", ""))
			if what == "":
				what = _fj_find(j)
			_fj_put(what, randi_range(j.gives.x, maxi(j.gives.x, j.gives.y)))
	_gr_add(id, _fjd().xp)

func _fj_bed_show(h: Dictionary, col: Color) -> void:
	var b := _fj_bed_of(h)
	if b.is_empty() or not surface:
		return
	_gar_show(b)
	var p := (b["root"] as Node3D).position
	if _fj_near(p, 40.0):
		_burst(p + Vector3(0, 0.5, 0), col, 10, 1.8)
		Audio.play("gather", p, -6.0, 1.1)

func _fj_near(p: Vector3, r: float) -> bool:
	return surface and player.global_position.distance_to(p) < r

# что попалось на этот раз
func _fj_find(j: FriendJobDef) -> String:
	var bag := {}
	if j.finds.is_empty():
		for c: CropDef in _gar_crops():
			bag[c.seed] = 1
	for id: String in j.finds:
		if _materials().has(id):
			bag[id] = maxi(0, j.finds[id])
	var sum := 0
	for id: String in bag:
		sum += int(bag[id])
	var r := randi() % maxi(1, sum)
	for id: String in bag:
		r -= int(bag[id])
		if r < 0:
			return id
	return "wood"

# ───── НАМЁТКИ ─────

func _fj_plans() -> Array:
	if not sv.get("fr_plans") is Array:
		sv["fr_plans"] = []
	return sv["fr_plans"]

# каждому строителю своя, по очереди
func _fj_plan_for(id: String) -> Dictionary:
	var ps := _fj_plans() if _fjd().plans and surface else []
	return ps[_fj_ids(FJ_BUILD).find(id) % ps.size()] if not ps.is_empty() else {}

# скольких вещей не хватает в корзине
func _fj_lack(h: Dictionary) -> int:
	var p := _dom_def(int(h["k"]))
	var n := 0
	if p != null and _dom_left(p) <= 0:
		var need := _dom_needs(p)
		for id: String in need:
			n += maxi(0, int(need[id]) - int(_fj_items().get(id, 0)))
	return n

# можно ли здесь вместо материалов поставить намётку
func _fj_may_plan(p: HomePartDef) -> bool:
	if p == null or p.kind < YD_FENCE or not _fj_on() or not _fjd().plans or not surface or _fj_plans().size() >= _fjd().plans_most or _fj_ids(FJ_BUILD).is_empty():
		return false
	var y := _fj_place()
	return not y.is_empty() and (y["mid"] as Vector3).distance_to(player.global_position) < _fjd().plan_far

func _dom_can(p: HomePartDef) -> bool:
	return super(p) or _fj_may_plan(p)

func _dom_put() -> void:
	var p := _dom_part
	if p == null or p.kind < YD_FENCE or super._dom_can(p):
		super()
		return
	if not _fj_may_plan(p):
		_say("Не хватает материалов", 1.6)
		return
	var h: Dictionary = (_dom_plan["yd"] as Dictionary).duplicate()
	_fj_plans().append({"h": h})
	_fj_ghost_add(_fj_plans()[-1])
	Audio.play("ui_click", _dom_plan["o"], -4.0, 0.9)
	_dom_store()
	_dom_ghost_key = ""
	_dom_plan = {}
	if _dom_stop_word(p) != "" or not _dom_can(p):
		_dom_stop()
	else:
		_dom_think()

func _dom_prompt() -> String:
	if _yd_kind() >= YD_FENCE and bool(_dom_plan.get("ok", false)) and not super._dom_can(_dom_part):
		return "[E] Наметить: %s. Построит %s  ·  [Esc] Закончить" % [tr(_dom_part.title), tr(_cr_name(_fj_ids(FJ_BUILD)[0]))] if _fj_may_plan(_dom_part) else super()
	return super()

# следующая секция забора продолжает и намеченные, и на занятое место вторая намётка не встаёт
func _yd_plan(kind: int) -> Dictionary:
	if not _fj_on() or _fj_plans().is_empty():
		return super(kind)
	var put: Array = []
	for p: Dictionary in _fj_plans():
		if int(p["h"]["k"]) < YD_PATH and not _yd_edges.has(_yd_edge(p["h"])):
			put.append(_yd_edge(p["h"]))
			_yd_edges[put[-1]] = {"h": {"k": YD_FENCE}}
	var out := super(kind)
	for e: Vector3i in put:
		_yd_edges.erase(e)
	if bool(out["ok"]) and kind >= YD_PATH:
		for p: Dictionary in _fj_plans():
			var k := int(p["h"]["k"])
			if k >= YD_PATH and (k == YD_PATH) == (kind == YD_PATH) and Vector2(float(p["h"]["x"]) - float(out["yd"]["x"]), float(p["h"]["z"]) - float(out["yd"]["z"])).length() < (1.0 if k == YD_PATH or k != YD_BED and kind != YD_BED else 1.6):
				return out.merged({"ok": false, "why": "Здесь уже намечено"}, true)
	return out

func _fj_bad(h: Dictionary) -> String:
	var k := int(h["k"])
	if k < YD_PATH:
		return "Место занято" if _yd_edges.has(_yd_edge(h)) and not (k == YD_GATE and int(_yd_edges[_yd_edge(h)]["h"]["k"]) == YD_FENCE) else _yd_edge_bad(_yd_edge(h))
	if k == YD_PATH:
		return _yd_cell_bad(_cell_of(Vector3(float(h["x"]), 0, float(h["z"]))))
	if k == YD_BED and _gar_saved().size() >= _gar().beds:
		return "Грядок уже достаточно"
	return _yd_item_bad(k, h)

func _fj_build(pl: Dictionary) -> bool:
	var h: Dictionary = pl["h"]
	var k := int(h["k"])
	var p := _dom_def(k)
	if p == null or _fj_bad(h) != "":
		pl["bad"] = int(pl.get("bad", 0)) + 1
		if p == null or int(pl["bad"]) > 12:      # место так и не освободилось
			_fj_plan_drop(pl)
		return false
	if _dom_left(p) > 0:
		_dom_left_set(p, _dom_left(p) - 1)
	else:
		var need := _dom_needs(p)
		for id: String in need:
			_fj_pay(id, int(need[id]))
		if p.gives > 1:
			_dom_left_set(p, p.gives - 1)
	_fj_plan_drop(pl)
	var at := Vector3(float(h["x"]), _surf_raw(float(h["x"]), float(h["z"])), float(h["z"]))
	if k == YD_BED:
		var g := {"x": h["x"], "z": h["z"], "yaw": float(int(h["q"])) * PI * 0.5, "crop": "", "left": 0.0}
		_gar_saved().append(g)
		_surf_wait_all()
		_gar_raise(g)
	else:
		if k == YD_GATE and _yd_edges.has(_yd_edge(h)):
			_yd_unsave(_yd_edges[_yd_edge(h)])
			_dom_refund(_dom_def(YD_FENCE))
		_yd_saved().append(h)
		_yd_raise(h)
		if k < YD_PATH:
			_yd_find()
	if k in [YD_BED, YD_PATH, YD_BENCH]:
		_lit_grass()
	if _fj_near(at, 50.0):
		_burst(at + Vector3(0, 0.4, 0), Color(0.75, 0.62, 0.45), 12, 2.2)
		Audio.play("crate", at, -2.0, 1.1)
	return true

func _fj_plan_drop(pl: Dictionary) -> void:
	for i in _fj_plans().size():
		if is_same(_fj_plans()[i], pl):
			_fj_plans().remove_at(i)
			break
	for i in range(_fj_ghosts.size() - 1, -1, -1):
		if is_same(_fj_ghosts[i][0], pl):
			if is_instance_valid(_fj_ghosts[i][1]):
				(_fj_ghosts[i][1] as Node).queue_free()
			_fj_ghosts.remove_at(i)

func _fj_ghost_add(pl: Dictionary) -> void:
	var h: Dictionary = pl["h"]
	var n := Node3D.new()
	world_root.add_child(n)
	if int(h["k"]) == YD_BED:
		var at := Vector3(float(h["x"]), 0, float(h["z"]))
		var lay := _gar_lay(at, float(int(h["q"])) * PI * 0.5)
		n.position = Vector3(at.x, lay.y, at.z)
		n.rotation.y = float(int(h["q"])) * PI * 0.5
		var mi := MeshInstance3D.new()
		mi.mesh = _gar_box(lay.y - lay.x)
		n.add_child(mi)
	else:
		_yd_build(n, h, true)
	if _fj_mat == null:
		_fj_mat = StandardMaterial3D.new()
		_fj_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fj_mat.emission_enabled = true
	_fj_mat.albedo_color = _fjd().plan_color
	_fj_mat.emission = Color(_fjd().plan_color, 1.0) * 0.35
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).material_override = _fj_mat
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).visibility_range_end = 90.0
	_fj_ghosts.append([pl, n])

func _fj_ghosts_tick() -> void:
	var on := _fj_on() and _fjd().plans
	if not on or _fj_ghosts.size() != _fj_plans().size() or _fj_ghosts.any(func(g: Array) -> bool: return not is_instance_valid(g[1])):
		for g: Array in _fj_ghosts:
			if is_instance_valid(g[1]):
				(g[1] as Node).queue_free()
		_fj_ghosts = []
		if on:
			for pl: Dictionary in _fj_plans():
				_fj_ghost_add(pl)

func _yd_any() -> bool:
	return super() or _fj_on() and not _fj_plans().is_empty()

func _yd_near(r: float) -> bool:
	return super(r) or _fj_ghosts.any(func(g: Array) -> bool: return is_instance_valid(g[1]) and (g[1] as Node3D).position.distance_to(player.global_position) < r)

# разбирают и намётку: она просто исчезает
func _dom_pick() -> Dictionary:
	if _dom_mode == "undo":
		var fw := _dom_look()
		for g: Array in _fj_ghosts:
			if not is_instance_valid(g[1]):
				continue
			var v := (g[1] as Node3D).position - player.global_position
			v.y = 0.0
			if v.length() < 2.4 and fw.dot(v.normalized()) > 0.6:
				return {"ok": true, "why": "", "ydb": {"h": g[0]["h"], "root": g[1]}, "kind": int(g[0]["h"]["k"]), "fjp": g[0]}
	return super()

func _dom_undo() -> void:
	if not _dom_plan.has("fjp"):
		super()
		return
	_fj_plan_drop(_dom_plan["fjp"])
	Audio.play("ui_click", null, -6.0)
	_dom_plan = {}
	_dom_store()

# ───── НА ГЛАЗАХ У ГЕРОЯ ─────

func _yd_roam(f: Dictionary, y: Dictionary, delta: float) -> void:
	var id: String = f["id"]
	var j := _fj_job(id)
	if j == null or _fr_ids().has(id) or not f.has("yd"):
		_fj_end(f)
		super(f, y, delta)
		return
	if not f.has("job"):
		f["job_t"] = float(f.get("job_t", 0.0)) - delta
		if float(f["job_t"]) <= 0.0 and not _fj_rests(id) and not String(f["yd"]["do"]) in ["sleep", "gift"]:
			f["job_t"] = 0.5
			_fj_start(f, j, y)
	if f.has("job"):
		_fj_act(f, j, delta)
	else:
		super(f, y, delta)

func _fj_end(f: Dictionary) -> void:
	f.erase("job")
	if is_instance_valid(f.get("hold")):
		(f["hold"] as Node).queue_free()
	f.erase("hold")

# шаги: ["go", куда, быстро ли], ["work", куда смотреть, пока не накопится cost], ["hold", вещь], ["do"]
func _fj_start(f: Dictionary, j: FriendJobDef, y: Dictionary) -> void:
	var id: String = f["id"]
	var t := _fj_task(id, j)
	if t.is_empty():
		return
	var have := float(cr_jobs[id]["t"])
	var lk: CreatureLook = f["node"]
	var steps: Array = []
	match String(t["do"]):
		"water", "reap", "sow":
			var h: Dictionary = t["h"]
			var at := Vector3(float(h["x"]), 0, float(h["z"]))
			at.y = _surf_h(at)
			if not _fj_near(at, 90.0):
				return
			var side := Basis(Vector3.UP, float(h["yaw"])) * Vector3(0, 0, GAR_SIZE.y * 0.5 + 0.35 + _fr_wide(f))
			if (at - side).distance_to(lk.position) < (at + side).distance_to(lk.position):
				side = -side
			steps = [["go", at + side, 2.6], ["work", at], ["do"]]
			if String(t["do"]) == "reap" and is_instance_valid(_fj_node):
				var c := _gar_crop(String(h["crop"]))
				steps.append_array([["hold", c.crop if c != null else "wood"], ["go", _fj_side(f, _fj_node.position, 0.55), 3.0], ["drop"]])
		"build":
			var h: Dictionary = t["plan"]["h"]
			var at := Vector3(float(h["x"]), 0, float(h["z"]))
			at.y = _surf_h(at)
			if _fj_lack(h) > 0 and have < float(t["cost"]) * 0.5:      # сначала за материалами
				var out := _fj_out(y)
				steps = [["go", out, 3.2], ["work", out, 4.0], ["hold", "wood"]]
			steps.append_array([["go", _fj_side(f, at, 0.9 if int(h["k"]) != YD_BED else 1.3), 3.2], ["drop"], ["work", at], ["do"]])
		"bring":
			if have < float(t["cost"]) * 0.4:      # пока отдыхает во дворе
				return
			var out := _fj_out(y)
			t["what"] = _fj_find(j)
			steps = [["go", out, 2.8], ["work", out], ["hold", t["what"]], ["go", _fj_side(f, _fj_node.position if is_instance_valid(_fj_node) else y["mid"], 0.55), 2.6], ["do"], ["drop"]]
	f["job"] = {"task": t, "steps": steps, "i": 0, "t": 0.0, "hop": 0.6}
	f["stuck"] = 0.0

func _fj_side(f: Dictionary, at: Vector3, far: float) -> Vector3:
	var v := (f["node"] as Node3D).position - at
	v.y = 0.0
	return at + (v.normalized() if v.length() > 0.1 else Vector3.RIGHT) * (far + _fr_wide(f))

# куда ходит за находками: к дереву или просто за край двора
func _fj_out(y: Dictionary) -> Vector3:
	var mid: Vector3 = y["mid"]
	var r := sqrt(float((y["list"] as Array).size())) * CELL * 0.5
	for k in 24:
		var a := randf() * TAU
		var p := mid + Vector3(cos(a), 0, sin(a)) * (r + randf_range(2.0, 8.0))
		var c := _cell_of(p)
		if not _inb(c.x, c.y) or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1:
			continue
		p.y = _surf_h(p)
		if absf(p.y - mid.y) < 3.0 and _fr_can(p):
			return p
	return mid

func _fj_act(f: Dictionary, _j: FriendJobDef, delta: float) -> void:
	var g: Dictionary = f["job"]
	var lk: CreatureLook = f["node"]
	var id: String = f["id"]
	var steps: Array = g["steps"]
	lk.eat = 0.0
	lk.doze = move_toward(lk.doze, 0.0, delta)
	if int(g["i"]) >= steps.size():
		_fj_end(f)
		f["yd"]["do"] = "rest"
		f["yd"]["t"] = randf_range(1.0, 4.0)
		f["yd"]["to"] = lk.position
		f["job_t"] = randf_range(0.6, 2.5)
		return
	var st: Array = steps[int(g["i"])]
	g["t"] = float(g["t"]) + delta
	var next := true
	match String(st[0]):
		"go":
			var v := Vector2(lk.position.x - (st[1] as Vector3).x, lk.position.z - (st[1] as Vector3).z).length()
			if v > 0.4 and float(g["t"]) < 16.0 and float(f["stuck"]) < 2.0:
				_fr_go(f, st[1], st[2], delta)
				next = false
			else:
				f["stuck"] = 0.0
				f["vel"] = Vector3.ZERO
		"work":
			var v := (st[1] as Vector3) - lk.position
			if Vector2(v.x, v.z).length() > 0.3:
				lk.rotation.y = lerp_angle(lk.rotation.y, atan2(-v.x, -v.z), minf(1.0, delta * 6.0))
			g["hop"] = float(g["hop"]) - delta
			if float(g["hop"]) <= 0.0:
				g["hop"] = randf_range(1.3, 2.4)
				lk.cheer = maxf(lk.cheer, 0.45)
				_burst(lk.position + Vector3(0, 0.2, 0) + Vector3(v.x, 0, v.z).limit_length(0.5), Color(0.72, 0.62, 0.42), 4, 1.3)
				if String((g["task"] as Dictionary)["do"]) == "build":
					Audio.play("crate", lk.position, -14.0, 1.5)
			lk.step(delta, 0.0)
			var still := float(g["t"]) < float(st[2]) if st.size() > 2 else float(cr_jobs[id]["t"]) < float(g["task"]["cost"]) or float(g["t"]) < 1.4
			next = not still or float(g["t"]) > 200.0
		"hold":
			if is_instance_valid(f.get("hold")):
				(f["hold"] as Node).queue_free()
			var s := _fj_pic(String(st[1]), 0.5)
			lk.add_child(s)
			s.position = Vector3(0, lk.top + 0.32, 0)
			f["hold"] = s
		"drop":
			if is_instance_valid(f.get("hold")):
				(f["hold"] as Node).queue_free()
				f.erase("hold")
				lk.cheer = 0.9
				Audio.play("pickup", lk.position, -10.0, 1.2)
		"do":
			var t: Dictionary = g["task"]
			# пока шёл, дело мог сделать герой
			var h: Dictionary = t.get("h", {})
			var ok := true
			match String(t["do"]):
				"water": ok = String(h["crop"]) != "" and float(h.get("wet", 0.0)) <= 0.0
				"reap": ok = String(h["crop"]) != "" and float(h["left"]) <= 0.0
				"sow": ok = String(h["crop"]) == ""
				"build": ok = _fj_plans().any(func(p: Dictionary) -> bool: return is_same(p, t["plan"]))
			if ok:
				lk.cheer = 0.9
				_fj_do(id, t)
				if String(t["do"]) == "bring":
					_burst(lk.position + Vector3(0, 0.7, 0), Color(1.0, 0.92, 0.6), 6, 1.4)
			else:
				steps = []
				g["steps"] = []
	if next:
		g["i"] = int(g["i"]) + 1
		g["t"] = 0.0

# ───── СЛОВА ─────

# что с ним сейчас, для карточки
func _fj_status(id: String) -> String:
	if _fr_ids().has(id):
		return "Идёт рядом"
	var j := _fj_job(id)
	if _fj_tired(id):
		return "Набирается сил"
	if j == null:
		return "Отдыхает дома"
	if not _fj_has_place():
		return "Ждёт, когда появится дом"
	if _fj_rests(id):
		return "Спит до утра"
	match j.kind:
		FJ_BED:
			if not _gar_saved().is_empty():
				return "Грядок под присмотром: %d" % _gar_saved().size()
			return "Корзина полна" if _fj_full() else "Грядок нет, ищет семена"
		FJ_BUILD:
			var n := _fj_plans().size() if _fjd().plans else 0
			if n > 0:
				return "Строит. Намечено: %d" % n
	return "Корзина полна" if _fj_full() else ("Носит материалы" if j.kind == FJ_BUILD else "Собирает вокруг дома")

# дома ли герой: тогда «Дела» есть и в колесе
func _fj_at_home() -> bool:
	if not _fj_on() or not surface or cr_book.keys().filter(_cr_friend).is_empty():
		return false
	var y := _fj_place()
	return not y.is_empty() and (y["mid"] as Vector3).distance_to(player.global_position) < 30.0

func _fj_open() -> void:
	_album_make()
	album_ui.set("tab", 2)
	album_ui.set("at", -1)
	_open_album()

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "fbasket":
		return super(it)
	return "[E] Забрать: %s" % _fj_words(_fj_items()) if not _fj_items().is_empty() else "Корзина пока пуста"

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "fbasket":
		super()
		return
	if not _fj_items().is_empty():
		cur_interact = {}
		_fj_take_all()

# ───── КАЖДЫЙ КАДР ─────

func _surf_stations_build() -> void:
	super()
	_fj_node = null
	_fj_it = {}
	_fj_sig = 0
	_fj_ghosts = []
	_fj_key = []
	_fj_y = {}

func _car_frame(delta: float) -> void:
	super(delta)
	if Game.menu_bg or player == null or not world_on or not is_instance_valid(world_root):
		return
	_fj_hot(delta)
	if not surface or scr != "play" and scr != "lab":
		return
	_fj_t -= delta
	if _fj_t > 0.0:
		return
	_fj_t = 0.5
	_fj_basket_tick()
	_fj_ghosts_tick()
	if is_instance_valid(_fj_node) and _fj_near(_fj_node.position, 25.0):
		var new: Dictionary = _fj_basket()["new"]
		if not new.is_empty():
			if _fjd().tell and _t - _fj_seen > 120.0:
				_log("В корзине прибавилось: %s" % _fj_words(new), Color(1.0, 0.92, 0.75))
			_fj_basket()["new"] = {}
		_fj_seen = _t

func _fj_hot(delta: float) -> void:
	_fj_hot_t += delta
	if _fj_hot_t < 1.1 or not OS.has_feature("editor"):
		return
	_fj_hot_t = 0.0
	var md := FileWatch.md5(FJ_FILE)
	for fn: String in Array(FileWatch.files(FJ_DIR)):
		md += FileWatch.md5(FJ_DIR + fn)
	if _fj_md != "" and md != _fj_md:
		Game.reread(FJ_FILE)
		for fn: String in Array(FileWatch.files(FJ_DIR)):
			Game.reread(FJ_DIR + fn)
		_fj_d = null
		_fj_a = []
		_fj_key = []
		_fj_basket_drop()
	_fj_md = md

func _prog_save(h: Dictionary) -> void:
	super(h)
	(h["friends"] as Dictionary)["jobs"] = cr_jobs.duplicate(true)

func _prog_load(h: Dictionary) -> void:
	super(h)
	var s: Variant = (h["friends"] as Dictionary).get("jobs") if h.get("friends") is Dictionary else null
	cr_jobs = (s as Dictionary).duplicate(true) if s is Dictionary else {}
	for id: String in cr_team:
		cr_jobs.erase(id)
