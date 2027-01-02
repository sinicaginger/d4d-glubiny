extends "res://scripts/dungeon/12n9f_great_tree.gd"
# НЕОЖИДАННОЕ В ДОРОГЕ: пройдено достаточно метров — впереди по ходу что-то случается. Правила — config/way_events.tres (WayEventsDef),
# что бывает — config/way_events/*.tres (WayEventDef). Одновременно живёт одно событие (way_ev), в сохранение ничего не пишется.
# Новый вид: строка в WayEventDef.kind, ветка в _wev_start и в _wev_live; закончить — _wev_end(получилось ли).

const WAY_FILE := "res://config/way_events.tres"
const WAY_DIR := "res://config/way_events/"

const RUN_HALF := 34.0               # стайка: сколько метров бежит до дороги и после неё

var way_ev := {}                     # {def, node, pos, t, …поля своего вида}; пусто — ничего не происходит
var _wev_d: WayEventsDef
var _wev_left := 0.0                 # сколько ещё пройти до следующего, м
var _wev_rest := 0.0                 # и сколько подождать, с
var _wev_try_t := 0.0
var _wev_at := Vector3.INF
var _wev_head := Vector2.ZERO        # куда идёт герой (сглажено)
var _wev_last: Array[String] = []    # два прошлых события: подряд не повторяются
var _wev_md := {}
var _wev_goods: Array = []

func _wev_def() -> WayEventsDef:
	if _wev_d == null:
		_wev_d = load(WAY_FILE) as WayEventsDef if ResourceLoader.exists(WAY_FILE) else WayEventsDef.new()
	return _wev_d

func _surf_car_spawn() -> void:
	super()
	way_ev = {}   # узлы прошлого мира уже убраны вместе с ним
	_wev_at = Vector3.INF
	_wev_left = _wev_def().first
	_wev_rest = 0.0

func _world_tick(delta: float) -> void:
	super(delta)
	if world_on and surface and _live():
		_wev_tick(delta)

func _wev_wheels() -> bool:
	return driving or riding

func _wev_tick(delta: float) -> void:
	var d := _wev_def()
	var pp := player.global_position
	_wev_try_t -= delta
	var slow := _wev_try_t <= 0.0
	if slow:
		_wev_try_t = 0.5
		_wev_hot()
	if _wev_at != Vector3.INF:
		var v := Vector2(pp.x - _wev_at.x, pp.z - _wev_at.z)
		var m := v.length()
		if m < 20.0:   # больше — это перенос, а не дорога
			_wev_left -= m / (d.wheels if _wev_wheels() else 1.0)
			if m > 0.001:
				_wev_head = _wev_head.lerp(v / m, 1.0 - exp(-m * 0.5))
	_wev_at = pp
	_wev_rest -= delta
	if not way_ev.is_empty():
		if not is_instance_valid(way_ev["node"]):
			way_ev = {}
			return
		if _dread_hush():   # страшная ночь застала встречу: она тихо кончается
			_wev_end(false, true)
			return
		_wev_live(way_ev, delta, pp)
		return
	if not slow or not d.enabled or _dread_hush() or try_biome != null or _wev_left > 0.0 or _wev_rest > 0.0 or not _wev_free(pp):
		return
	var pool := _wev_pool()
	while not pool.is_empty():
		var sum := 0.0
		for e: WayEventDef in pool:
			sum += e.often
		var r := randf() * sum
		var pick: WayEventDef = pool[-1]
		for e: WayEventDef in pool:
			r -= e.often
			if r <= 0.0:
				pick = e
				break
		if _wev_start(pick):
			return
		pool.erase(pick)
	_wev_left = 15.0   # здесь негде — попробуем чуть дальше

# можно ли сейчас чему-то случиться
func _wev_free(pp: Vector3) -> bool:
	var d := _wev_def()
	if swimming or climbing or wall_on or rope_on or sitting:
		return false
	if _glade_busy(pp):   # вокруг и так монстры
		return false
	var lead: Dictionary = get("_guide")   # проводник рядом: первая встреча важнее (12o_intro.gd)
	if not lead.is_empty() and (lead["n"]["pos"] as Vector3).distance_to(pp) < 60.0:
		return false
	var c := _cell_of(pp)
	if Vector2(c - village_cell).length() * CELL < d.from_village:
		return false
	for v: Dictionary in surf_villages:
		if Vector2(c - (v["cell"] as Vector2i)).length() * CELL < d.from_village:
			return false
	for m: Dictionary in _dry_held():   # у двора захватчиков своих забот хватает
		if Vector2(c - (m["cell"] as Vector2i)).length() < float(m.get("radius", 6)) + 25.0:
			return false
	if d.calm:
		for e: Dictionary in enemies:
			if bool(e["aggro"]) and not e.has("stroll") and is_instance_valid(e["node"]) and (e["node"] as Node3D).global_position.distance_to(pp) < 35.0:
				return false
	return true

# первые посылки дорога тихая (delivery.tres → quiet_n): врагов события тогда не приводят
func _wev_quiet() -> bool:
	return not cargo.is_empty() and _dlv_quiet()

func _wev_pool() -> Array:
	var out := []
	var far := Vector2(_cell_of(player.global_position) - village_cell).length() * CELL
	for e: Resource in _dir_res(WAY_DIR):
		var d := e as WayEventDef
		if d == null or not d.enabled or d.often <= 0.0 or d.from > far or _wev_last.has(d.resource_path):
			continue
		if d.when != 0 and _is_night() != (d.when == 2) or d.kind == 1 and _wev_quiet():
			continue
		out.append(d)
	return out

# место впереди по ходу: свободно, ровно и, если можно, видно с дороги. INF — не нашлось
func _wev_spot(lo: float, hi: float, wide := 0.7) -> Vector3:
	var pp := player.global_position
	var pc := _cell_of(pp)
	var a := _wev_head.angle() if _wev_head.length() > 0.2 else Vector2(_look_flat().x, _look_flat().z).angle()
	var k := _wev_def().wheels_ahead if _wev_wheels() else 1.0
	var spare := Vector3.INF
	for t in 60:
		var w := wide * (1.0 + float(t) * 0.04)
		var q := Vector2(pp.x, pp.z) + Vector2.from_angle(a + randf_range(-w, w)) * randf_range(lo, hi) * k
		var c := Vector2i((q / CELL).floor())
		if not _inb(c.x - 5, c.y - 5) or not _inb(c.x + 5, c.y + 5) or not _find_free(c) or not _surf_free3(c, 1.4):
			continue
		var p := _cc(c)
		p.y = _surf_h(p)
		if absf(p.y - pp.y) > 9.0:
			continue
		if _find_clear(pc, c):
			return p
		if spare == Vector3.INF:
			spare = p
	return spare

# место для начала события. С колёс оно дальше и ближе к направлению езды: иначе за полсотни метров вбок его не заметить
func _wev_first(d: WayEventDef) -> Vector3:
	var w := _wev_def()
	var k := _rhy_early() if d.kind != 7 else 1.0   # стайка пробежит раньше, чем к ней подъедешь
	return _wev_spot(w.ahead.x * k, w.ahead.y * k, 0.7 / k)

# ───── НАЧАЛО И КОНЕЦ ─────

# «Показать рядом» в пульте: начать это событие сейчас. Возвращает, почему не вышло ("" — началось)
func _wev_show(path: String) -> String:
	if not surface or player == null:
		return "Сначала выйди из пещеры."
	var d := load(path) as WayEventDef
	if d == null:
		return "Это не событие."
	if _dread_hush():
		return "Сейчас страшная ночь, встреч в ней нет. Дождись утра или сними галочку на странице «Страшная ночь»."
	if not way_ev.is_empty():
		_wev_end(false, true)
	if _wev_start(d):
		return ""
	return "Поблизости нет неизвестных находок, вести некуда." if d.kind == 2 else "Впереди нет ровного места. Отойди и повернись к простору."

func _wev_start(d: WayEventDef) -> bool:
	var p := _wev_first(d) if d.kind != 4 else player.global_position
	if d.kind == 2:
		p = _wev_spot(9.0, 16.0)
	if p == Vector3.INF:
		return false
	var root := Node3D.new()
	root.position = p
	var ev := {"def": d, "node": root, "pos": p, "t": 0.0}
	world_root.add_child(root)
	var ok := true
	match d.kind:
		0: _sack_make(ev)
		1: ok = _wev_lost_make(ev)
		2: ok = _wev_guide_make(ev)
		3: _stars_make(ev)
		4: _whale_make(ev)
		5: _trader_make(ev)
		6: _dig_make(ev)
		7: ok = _run_make(ev)
	if not ok:
		root.queue_free()
		return false
	way_ev = ev
	_wev_last.append(d.resource_path)
	if _wev_last.size() > 2:
		_wev_last.pop_front()
	if not d.notes.is_empty():
		_say(d.notes[randi() % d.notes.size()], 4.0, d.color.lerp(Color.WHITE, 0.4))
	return true

func _wev_live(ev: Dictionary, delta: float, pp: Vector3) -> void:
	var d: WayEventDef = ev["def"]
	ev["t"] = float(ev["t"]) + delta
	var dist := Vector2(pp.x - (ev["pos"] as Vector3).x, pp.z - (ev["pos"] as Vector3).z).length()
	if dist > _wev_def().lose * (_wev_def().wheels_ahead if _wev_wheels() else 1.0) * _rhy_early() and d.kind != 4:
		_wev_end(false, true)
		return
	match d.kind:
		0: _sack_tick(ev, delta, pp)
		1: _wev_lost_tick(ev, delta, pp, dist)
		2: _wev_guide_tick(ev, delta, pp)
		3: _stars_tick(ev, delta, pp)
		4: _whale_tick(ev, delta, pp)
		5: _trader_tick(ev, delta, pp, dist)
		6: _dig_tick(ev, dist)
		7: _run_tick(ev, delta)

# won — получилось (надпись и награда), hush — исчезнуть молча
func _wev_end(won: bool, hush := false) -> void:
	var ev := way_ev
	way_ev = {}
	if ev.is_empty():
		return
	var w := _wev_def()
	_wev_left = randf_range(w.every.x, w.every.y)
	_wev_rest = w.rest
	var d: WayEventDef = ev["def"]
	for i in range(interacts.size() - 1, -1, -1):
		if String(interacts[i]["kind"]) == "way":
			interacts.remove_at(i)
	if String(cur_interact.get("kind", "")) == "way":
		cur_interact = {}
	for e: Dictionary in ev.get("foes", []):   # кто не успел ввязаться в бой, уходит; остальные дерутся дальше
		if _wev_alive(e) and not bool(e["aggro"]):
			(e["node"] as Node3D).queue_free()
			enemies.erase(e)
	for s: Dictionary in ev.get("shards", []):
		if is_instance_valid(s.get("node")):
			_wev_fade(s["node"])
	if is_instance_valid(ev["node"]):
		_wev_fade(ev["node"])
	if won:
		if d.done != "":
			_title(d.done, 3.0)
			Audio.play("quest_done")
		_hero_save()
	elif not hush and d.fail != "":
		_say(d.fail, 2.5)

func _wev_fade(n: Node3D) -> void:
	for b: Node in n.find_children("*", "CollisionObject3D", true, false):
		b.queue_free()
	if Vanish.on():
		Vanish.melt(n, 1.0)
		return
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)

func _wev_pay(d: WayEventDef, at: Vector3) -> void:
	var k := 1.0 + 0.25 * float(_land_level(_cell_of(at)) - 1)
	if d.gold > 0:
		_drop_gold(at + Vector3(0, 0.5, 0), int(round(float(d.gold) * k)))
	if randf() < d.item_chance:
		_drop_item(at, _make_item(_random_slot(), d.item_bonus))
	_wev_mats(d, at)
	if d.xp > 0:
		_gain_xp(int(round(float(d.xp) * k)), "way", d.title)

func _wev_mats(d: WayEventDef, at: Vector3) -> void:
	for id: String in d.materials:
		var it := _mat_item(id, randi_range(d.materials_count.x, maxi(d.materials_count.x, d.materials_count.y)))
		if not it.is_empty():
			_drop_item(at, it)

func _wev_use(ev: Dictionary, at: Vector3) -> void:
	ev["it"] = {"kind": "way", "pos": at, "node": ev["node"]}
	interacts.append(ev["it"])

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "way":
		return super(it)
	if way_ev.is_empty():
		return ""
	match (way_ev["def"] as WayEventDef).kind:
		1: return "[E] Поговорить"
		5: return "[E] Посмотреть товар (золото: %d)" % int(sv.get("gold", 0))
		6: return "[E] Раскопать"
	return ""

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "way":
		super()
		return
	if way_ev.is_empty():
		return
	match (way_ev["def"] as WayEventDef).kind:
		1: _wev_lost_talk(way_ev)
		5: _trader_talk(true)
		6: _dig_open(way_ev)

# кусок тела из вокселей: blobs = [[центр, размеры, цвет], …]
func _wev_part(par: Node3D, at: Vector3, blobs: Array, s: float, cube: float) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := Node3D.new()
	n.position = at * s
	par.add_child(n)
	_vox_begin()
	_rl_as("-")
	for b: Array in blobs:
		_vox_blob((b[0] as Vector3) * s, (b[1] as Vector3) * s, b[2], rng, false, cube * s / maxf(0.05, _pv()))
	var mi := _vox_flush(n)
	if mi != null:
		_rl_own(mi)
	return n

# ───── МЕШОЧНИК ─────

func _sack_make(ev: Dictionary) -> void:
	var d: WayEventDef = ev["def"]
	var root: Node3D = ev["node"]
	var body := Node3D.new()
	root.add_child(body)
	var s := d.size
	var c := d.color
	_wev_part(body, Vector3.ZERO, [
		[Vector3(0, 0.54, 0), Vector3(0.44, 0.36, 0.4), c],
		[Vector3(0, 0.84, 0.02), Vector3(0.27, 0.24, 0.25), c.darkened(0.06)],
		[Vector3(0, 1.26, 0.03), Vector3(0.27, 0.13, 0.25), c.lightened(0.1)],
		[Vector3(0, 1.08, 0.02), Vector3(0.2, 0.09, 0.2), Color(0.75, 0.2, 0.2)],   # завязка
		[Vector3(0.3, 0.5, 0.2), Vector3(0.17, 0.15, 0.2), c.lightened(0.22)],   # заплатка
	], s, 0.06)
	for sx: float in [-1.0, 1.0]:
		_mesh_box(body, Vector3(0.15 * sx, 0.64, -0.41) * s, Vector3(0.13, 0.17, 0.05) * s, Color(0.08, 0.06, 0.05))
		_mesh_box(body, Vector3(0.12 * sx, 0.68, -0.44) * s, Vector3(0.05, 0.06, 0.03) * s, Color(1, 1, 1), 0.6)
		var leg := _mesh_box(root, Vector3(0.18 * sx, 0.12, 0) * s, Vector3(0.18, 0.24, 0.26) * s, c.darkened(0.4))
		ev["leg%d" % int(sx)] = leg
	_mesh_box(body, Vector3(0.05, 1.42, 0.05) * s, Vector3(0.16, 0.12, 0.16) * s, Color(1.0, 0.82, 0.3), 0.7)   # монета торчит
	_find_lamp(root, 1.0, Color(1.0, 0.8, 0.4), 0.5, 4.0)
	ev["body"] = body
	ev["mood"] = "idle"
	ev["mt"] = 0.0
	ev["left"] = d.life
	ev["yaw"] = randf() * TAU
	ev["v"] = 0.0

func _sack_tick(ev: Dictionary, delta: float, pp: Vector3) -> void:
	var d: WayEventDef = ev["def"]
	var root: Node3D = ev["node"]
	var p := root.position
	var v := Vector2(p.x - pp.x, p.z - pp.z)
	var dist := v.length()
	ev["mt"] = float(ev["mt"]) - delta
	var reach := d.catch_dist + (1.2 if _wev_wheels() else 0.0)
	if dist < reach and absf(pp.y - p.y) < 3.0 and float(ev["t"]) > 0.5:
		_burst(p + Vector3(0, 0.8, 0), Color(1.0, 0.82, 0.3), 22, 5.0)
		_wev_pay(d, p)
		_wev_end(true)
		return
	var want := 0.0
	match String(ev["mood"]):
		"idle":   # топчется и позвякивает, пока не заметит
			if float(ev["mt"]) <= 0.0:
				ev["mt"] = randf_range(1.2, 2.4)
				ev["yaw"] = float(ev["yaw"]) + randf_range(-1.2, 1.2)
				_bell(p, RIDDLE_NOTES[randi_range(8, 11)], -14.0)
			if dist < d.see * (0.5 if sneaking else 1.0):
				ev["mood"] = "run"
				ev["mt"] = d.run_time
				_say("Мешок увидел тебя и дал дёру", 2.5, Color(1.0, 0.85, 0.5))
			elif float(ev["t"]) > 120.0:
				_wev_end(false, true)
				return
		"run":
			want = d.speed
			ev["left"] = float(ev["left"]) - delta
			ev["coin"] = float(ev.get("coin", 1.0)) - delta
			if float(ev["coin"]) <= 0.0 and d.drip > 0:
				ev["coin"] = 1.3
				_drop_gold(p + Vector3(0, 0.4, 0), d.drip)
				_bell(p, RIDDLE_NOTES[randi_range(8, 11)], -10.0)
			if float(ev["mt"]) <= 0.0:
				ev["mood"] = "rest"
				ev["mt"] = d.rest_time
		"rest":
			ev["left"] = float(ev["left"]) - delta
			if float(ev["mt"]) <= 0.0:
				ev["mood"] = "run" if dist < d.see * 1.5 else "idle"
				ev["mt"] = d.run_time
	if float(ev["left"]) <= 0.0:
		_burst(p + Vector3(0, 0.4, 0), Color(0.5, 0.4, 0.28), 18, 3.0)
		_wev_end(false)
		return
	if want > 0.0:
		var a := _sack_dir(p, v.normalized().angle(), float(ev["yaw"]))
		if a == INF:   # загнали в угол
			want = 0.0
		else:
			ev["yaw"] = lerp_angle(float(ev["yaw"]), a, 1.0 - exp(-delta * 7.0))
	ev["v"] = lerpf(float(ev["v"]), want, 1.0 - exp(-delta * 6.0))
	var step := Vector2.from_angle(float(ev["yaw"])) * float(ev["v"]) * delta
	var np := Vector3(p.x + step.x, 0, p.z + step.y)
	if float(ev["v"]) > 0.05 and _wev_can(p, np):
		np.y = lerpf(p.y, _surf_h(np), 1.0 - exp(-delta * 14.0))
		root.position = np
		ev["pos"] = np
	root.rotation.y = -float(ev["yaw"]) - PI * 0.5
	var run := clampf(float(ev["v"]) / 3.0, 0.0, 1.0)
	var ph := _t * 13.0
	var body: Node3D = ev["body"]
	body.position.y = absf(sin(ph)) * 0.28 * run
	body.rotation.z = sin(ph) * 0.16 * run
	var puff := 0.06 * sin(_t * 9.0) if String(ev["mood"]) == "rest" else 0.02 * sin(_t * 2.5)   # запыхался
	body.scale = Vector3(1.0 + puff, 1.0 - puff, 1.0 + puff)
	(ev["leg1"] as Node3D).position.z = sin(ph) * 0.22 * run
	(ev["leg-1"] as Node3D).position.z = -sin(ph) * 0.22 * run

func _wev_can(a: Vector3, b: Vector3) -> bool:
	var c := _cell_of(b)
	return _inb(c.x - 2, c.y - 2) and _inb(c.x + 2, c.y + 2) and (c == _cell_of(a) or _find_free(c) and absf(_fh(c) - _fh(_cell_of(a))) < 1.3)

# куда бежать: от героя, а если там не пройти — вбок, ближе к прежнему ходу. INF — некуда
func _sack_dir(p: Vector3, away: float, now: float) -> float:
	var best := INF
	var bs := INF
	for k in 16:
		var a := away + TAU * float(k) / 16.0
		var off := absf(angle_difference(away, a))
		if off > 2.2:
			continue
		var ok := true
		for m: float in [1.6, 3.2]:
			var q := p + Vector3(cos(a), 0, sin(a)) * m
			if not _wev_can(p, q):
				ok = false
				break
		if not ok:
			continue
		var s := off + 0.6 * absf(angle_difference(now, a))
		if s < bs:
			bs = s
			best = a
	return best

# ───── ЛЮДИ НА ДОРОГЕ ─────

func _wev_person(ev: Dictionary, pack: bool) -> void:
	var root: Node3D = ev["node"]
	if not ResourceLoader.exists("res://models/hero_rig.tscn"):
		return
	var model := (load("res://models/hero_rig.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(model)
	model.scale = Vector3.ONE * CFG.hero_model_scale
	model.set("anim_fps", float(CFG.anim_fps))
	var body := _static_box((ev["pos"] as Vector3) + Vector3(0, 0.9, 0), Vector3(0.6, 1.8, 0.6))
	body.reparent(root)
	if "ignore" in model:
		model.set("ignore", [body.get_rid()] as Array[RID])
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var look := _npc_look(rng, rng.randf() < 0.5, Color.from_hsv(rng.randf(), 0.5, 0.7))
	if look != null:
		look.backpack = pack
		look.bedroll = pack
		HeroVox.apply(model, look, call("_vs_material", true))
	_far_people(root)
	ev["model"] = model

func _wev_face(ev: Dictionary, delta: float, pp: Vector3) -> void:
	var m: Node3D = ev.get("model")
	if m == null or not is_instance_valid(m):
		return
	var v := pp - (ev["pos"] as Vector3)
	m.rotation.y = lerp_angle(m.rotation.y, atan2(v.x, v.z) + (0.0 if bool(m.get("front_z")) else PI), 1.0 - exp(-delta * 4.0))

func _wev_hello(d: WayEventDef) -> String:
	return d.hello[randi() % d.hello.size()] if not d.hello.is_empty() else ""

func _wev_alive(e: Dictionary) -> bool:
	return float(e["hp"]) > 0.0 and is_instance_valid(e["node"]) and not (e["node"] as Node).is_queued_for_deletion()

# враги вокруг точки: свои у события или местные
func _wev_foes(d: WayEventDef, at: Vector3, r: float) -> Array:
	var c := _cell_of(at)
	var ids: Array = d.foe_ids.filter(func(i: String) -> bool: return Game.enemy_defs.has(i))
	if ids.is_empty():
		ids = _mobs_at(c).filter(func(i: String) -> bool: return Game.enemy_defs.has(i))
	var out := []
	if ids.is_empty():
		return out
	var n := randi_range(d.foes.x, maxi(d.foes.x, d.foes.y))
	var a0 := randf() * TAU
	for k in n:
		var a := a0 + TAU * float(k) / float(n)
		var p := at + Vector3(cos(a), 0, sin(a)) * r
		if not _find_free(_cell_of(p)):
			p = at + Vector3(cos(a), 0, sin(a)) * r * 0.5
		p.y = _surf_h(p)
		var e := _spawn_enemy(p, String(ids[randi() % ids.size()]), maxi(1, _land_level(c) + d.foe_level))
		if not e.is_empty():
			out.append(e)
	return out

# ── путник в беде ──

func _wev_lost_make(ev: Dictionary) -> bool:
	ev["foes"] = _wev_foes(ev["def"], ev["pos"], 3.4)
	if (ev["foes"] as Array).is_empty():
		return false
	_wev_person(ev, false)
	var m: Node3D = ev.get("model")
	if m != null:   # сжался
		m.set("sneak_crouch", 0.12)
		m.set("sneak_lean", 0.6)
		m.set("sneak", 1.0)
	return true

func _wev_lost_tick(ev: Dictionary, delta: float, pp: Vector3, dist: float) -> void:
	var d: WayEventDef = ev["def"]
	if not ev.has("safe"):
		if (ev["foes"] as Array).any(_wev_alive):
			if float(ev["t"]) > d.life and dist > 25.0:
				_wev_end(false, true)
			return
		ev["safe"] = true
		ev["t"] = 0.0
		var m: Node3D = ev.get("model")
		if m != null and is_instance_valid(m):
			m.set("sneak", 0.0)
		_say("Путник машет тебе рукой", 3.0, d.color)
		_wev_use(ev, (ev["pos"] as Vector3) + Vector3(0, 0.9, 0))
	_wev_face(ev, delta, pp)
	if float(ev["t"]) > 60.0 and dist > 25.0:
		_wev_end(false, true)

func _wev_lost_talk(ev: Dictionary) -> void:
	var d: WayEventDef = ev["def"]
	var text := _wev_hello(d)
	if d.tells:
		var f := _wev_unknown(ev["pos"], 0.0, INF)
		if not f.is_empty():
			var v: Vector2i = (f["cell"] as Vector2i) - _cell_of(ev["pos"])
			text += " %s отсюда я видел странное место, отметил тебе на карте." % _find_side(v)
			_find_learn(f, false)
			_surf_reveal(f["cell"], 6)
	_wev_pay(d, (ev["pos"] as Vector3).lerp(player.global_position, 0.6))
	_wev_end(true)
	if text.strip_edges() != "":
		_post_say("bye", d.title, text.strip_edges())

# ближайшая находка, о которой герой ещё не знает
func _wev_unknown(at: Vector3, lo: float, hi: float) -> Dictionary:
	var best := {}
	var bd := hi
	for f: Dictionary in finds:
		if bool(f["done"]) or (f["def"] as FindDef).kind == 4 or poi_done.has("k" + String(f["key"]).substr(1)):
			continue
		var m := (f["pos"] as Vector3).distance_to(at)
		if m >= lo and m < bd:
			bd = m
			best = f
	return best

# ── бродячий торговец ──

func _trader_make(ev: Dictionary) -> void:
	var d: WayEventDef = ev["def"]
	_wev_person(ev, true)
	var root: Node3D = ev["node"]
	# тюк с товаром и фонарь на палке
	_mesh_box(root, Vector3(1.0, 0.4, 0.2), Vector3(0.9, 0.8, 0.7), Color(0.45, 0.32, 0.2))
	_mesh_box(root, Vector3(1.0, 0.86, 0.2), Vector3(0.96, 0.14, 0.76), Color(0.6, 0.25, 0.2))
	_mesh_box(root, Vector3(1.05, 1.02, 0.15), Vector3(0.3, 0.2, 0.3), Color(0.35, 0.5, 0.45))
	_mesh_box(root, Vector3(-0.9, 1.0, 0.1), Vector3(0.08, 2.0, 0.08), Color(0.35, 0.24, 0.15))
	_mesh_box(root, Vector3(-0.72, 1.85, 0.1), Vector3(0.44, 0.06, 0.06), Color(0.35, 0.24, 0.15))
	_mesh_box(root, Vector3(-0.55, 1.62, 0.1), Vector3(0.22, 0.32, 0.22), d.color, 2.0)
	_find_lamp(root, 1.6, d.color, 1.2, 8.0)
	_wev_goods = [_make_heal(randi_range(1, 2))]
	while _wev_goods.size() < d.goods:
		var r := randf()
		if r < 0.25:
			_wev_goods.append(_make_potion())
		elif r < 0.5 and not _materials().is_empty():
			var ids: Array = _materials().keys()
			_wev_goods.append(_mat_item(String(ids[randi() % ids.size()]), randi_range(3, 5)))
		else:
			_wev_goods.append(_make_item(_random_slot(), d.goods_bonus))
	_wev_use(ev, (ev["pos"] as Vector3) + Vector3(0, 0.9, 0))

func _trader_tick(ev: Dictionary, delta: float, pp: Vector3, dist: float) -> void:
	_wev_face(ev, delta, pp)
	if dist < 14.0:
		ev["t"] = minf(float(ev["t"]), maxf(0.0, (ev["def"] as WayEventDef).life - 30.0))   # при тебе не уйдёт
	elif float(ev["t"]) > (ev["def"] as WayEventDef).life and dist > 25.0:
		_wev_end(false, true)

func _trader_price(it: Dictionary) -> int:
	return maxi(1, int(ceil(float(it.get("value", 5)) * float(it.get("count", 1)) * (way_ev["def"] as WayEventDef).price)))

func _trader_talk(first: bool) -> void:
	var d: WayEventDef = way_ev["def"]
	if talk_ui == null:
		return
	var ch: Array = []
	for it: Dictionary in _wev_goods:
		var n := int(it.get("count", 1))
		ch.append("%s%s: %d зол." % [_iname(it), " ×%d" % n if n > 1 else "", _trader_price(it)])
	ch.append("Уйти")
	var text := _wev_hello(d) if first else "Хороший выбор. Ещё что-нибудь?"
	if _wev_goods.is_empty():
		text = "Вот и налегке! Доброй дороги."
		ch = []
	_post_say("trade", d.title, "%s\nУ тебя %d зол." % [text, int(sv.get("gold", 0))], ch)

func _talk_choice(i: int) -> void:
	if _post_mode != "trade":
		super(i)
		return
	if way_ev.is_empty() or i < 0 or i >= _wev_goods.size():
		_talk_close()
		return
	var it: Dictionary = _wev_goods[i]
	var cost := _trader_price(it)
	if int(sv.get("gold", 0)) < cost:
		_post_say("trade_no", (way_ev["def"] as WayEventDef).title, "На это у тебя не хватает: нужно %d, а есть %d." % [cost, int(sv.get("gold", 0))])
		return
	sv["gold"] = int(sv["gold"]) - cost
	_wev_goods.remove_at(i)
	_drop_item(player.global_position, it)
	Audio.play("buy")
	_hero_save()
	_trader_talk(false)

func _talk_next() -> void:
	if _post_mode == "trade_no" and not way_ev.is_empty():
		_trader_talk(false)
		return
	super()

# ───── ВЗРЫХЛЁННАЯ ЗЕМЛЯ ─────

func _dig_make(ev: Dictionary) -> void:
	var d: WayEventDef = ev["def"]
	var root: Node3D = ev["node"]
	var soil := Color(0.34, 0.24, 0.16)
	for k in 9:
		var a := TAU * float(k) / 9.0
		var r := 0.75 * d.size if k > 0 else 0.0
		var h := (0.5 if k == 0 else randf_range(0.22, 0.34)) * d.size
		var b := _mesh_box(root, Vector3(cos(a) * r, h * 0.3, sin(a) * r), Vector3(randf_range(0.5, 0.8), h, randf_range(0.5, 0.8)) * d.size, soil.lightened(randf_range(0.0, 0.12)))
		b.rotation.y = randf() * TAU
	_mesh_box(root, Vector3(0.5, 0.75, -0.3) * d.size, Vector3(0.09, 1.3, 0.09), Color(0.5, 0.36, 0.22)).rotation.z = -0.25   # забытая лопата
	ev["spark"] = _mesh_box(root, Vector3(-0.1, 0.42, 0.1) * d.size, Vector3(0.18, 0.18, 0.18), d.color, 2.5)
	_find_lamp(root, 0.8, d.color, 0.8, 5.0)
	_wev_use(ev, (ev["pos"] as Vector3) + Vector3(0, 0.6, 0))

func _dig_tick(ev: Dictionary, dist: float) -> void:
	var k := pow(0.5 + 0.5 * sin(_t * 3.0), 3.0)
	(ev["spark"] as Node3D).scale = Vector3.ONE * (0.3 + 1.2 * k)
	(ev["spark"] as Node3D).rotation.y = _t * 2.0
	if float(ev["t"]) > (ev["def"] as WayEventDef).life and dist > 25.0:
		_wev_end(false, true)

func _dig_open(ev: Dictionary) -> void:
	var d: WayEventDef = ev["def"]
	var p: Vector3 = ev["pos"]
	_burst(p + Vector3(0, 0.5, 0), Color(0.34, 0.24, 0.16), 26, 5.0)
	_wev_pay(d, p)
	var trap := randf() < d.ambush and not _wev_quiet()
	_wev_end(true)
	if not trap:
		return
	_title("Засада!", 2.0)
	for e: Dictionary in _wev_foes(d, p, 5.0):
		_burst((e["node"] as Node3D).global_position + Vector3(0, 0.3, 0), Color(0.34, 0.24, 0.16), 10, 4.0)
		_wake(e)

# ───── ОСКОЛКИ: звездопад и капли света с кита ─────

func _shard_add(ev: Dictionary, to: Vector3, from: Vector3, wait: float) -> void:
	var d: WayEventDef = ev["def"]
	if not ev.has("shards"):
		ev["shards"] = []
	(ev["shards"] as Array).append({"to": to, "from": from, "wait": wait, "k": 0.0, "live": d.life, "got": false})

# true — все до одного упали и собраны или погасли
func _shards_tick(ev: Dictionary, delta: float, pp: Vector3) -> bool:
	var d: WayEventDef = ev["def"]
	var all := true
	for s: Dictionary in ev.get("shards", []):
		if s.has("over"):
			continue
		all = false
		if float(s["wait"]) > 0.0:
			s["wait"] = float(s["wait"]) - delta
			continue
		if not s.has("node"):
			var n := Node3D.new()
			world_root.add_child(n)
			for e: Vector3 in [Vector3(0.6, 0.2, 0.2), Vector3(0.2, 0.6, 0.2), Vector3(0.2, 0.2, 0.6)]:
				(_mesh_box(n, Vector3.ZERO, e * d.size, d.color, 3.5).material_override as StandardMaterial3D).disable_fog = true
			_find_lamp(n, 0.0, d.color, 1.2, 6.0)
			s["node"] = n
		var n: Node3D = s["node"]
		if not is_instance_valid(n):
			s["over"] = true
			continue
		n.rotation.y += delta * 2.0
		var to: Vector3 = s["to"]
		if float(s["k"]) < 1.0:
			s["k"] = minf(1.0, float(s["k"]) + delta / (1.3 if d.kind == 3 else 4.5))
			var k := float(s["k"])
			n.position = (s["from"] as Vector3).lerp(to + Vector3(0, 0.8, 0), k * k if d.kind == 3 else k)
			if d.kind == 4:
				n.position.x += sin(k * 9.0) * 1.2 * (1.0 - k)   # капли кита опускаются, покачиваясь
			if k >= 1.0:
				_burst(to + Vector3(0, 0.5, 0), d.color, 12, 4.0)
				_bell(to, RIDDLE_NOTES[2], -8.0)
			continue
		s["live"] = float(s["live"]) - delta
		n.position.y = to.y + 0.8 + 0.12 * sin(_t * 2.2 + to.x)
		if float(s["live"]) < 8.0:   # догорает
			if Vanish.on():
				Vanish.dim(n, 1.0 - float(s["live"]) / 8.0)
			else:
				n.scale = Vector3.ONE * maxf(0.05, float(s["live"]) / 8.0)
		if Vector2(pp.x - to.x, pp.z - to.z).length() < (3.2 if _wev_wheels() else 1.7) and absf(pp.y - to.y) < 3.5:
			s["over"] = true
			ev["got"] = int(ev.get("got", 0)) + 1
			_burst(n.position, d.color, 14, 4.0)
			_bell(to, RIDDLE_NOTES[mini(3 + int(ev["got"]), RIDDLE_NOTES.size() - 1)])   # каждый следующий звенит выше
			var kl := 1.0 + 0.25 * float(_land_level(_cell_of(to)) - 1)
			if d.gold > 0:
				_drop_gold(to + Vector3(0, 0.4, 0), int(round(float(d.gold) * kl)))
			if d.xp > 0:
				_gain_xp(int(round(float(d.xp) * kl)), "way", d.title)
			if d.kind == 4:
				player_hp = minf(max_hp, player_hp + max_hp * 0.1)
				stamina = MAX_STAMINA
			n.queue_free()
		elif float(s["live"]) <= 0.0:
			s["over"] = true
			n.queue_free()
	return all

func _stars_make(ev: Dictionary) -> void:
	var d: WayEventDef = ev["def"]
	var n := randi_range(d.count.x, maxi(d.count.x, d.count.y))
	var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	ev["side"] = side
	for k in n:
		var p := _wev_spot(10.0, 34.0, 1.5)
		if p != Vector3.INF:
			_shard_add(ev, p, p + side * 45.0 + Vector3(0, 90, 0), 0.8 + 1.3 * float(k))
	ev["n"] = (ev.get("shards", []) as Array).size()
	ev["sky"] = 0.0

func _stars_tick(ev: Dictionary, delta: float, pp: Vector3) -> void:
	var d: WayEventDef = ev["def"]
	# пока падают осколки, небо чертят и дальние звёзды
	ev["sky"] = float(ev["sky"]) - delta
	if float(ev["t"]) < 16.0 and float(ev["sky"]) <= 0.0:
		ev["sky"] = randf_range(0.25, 0.8)
		var a := randf() * TAU
		var m := _mesh_box(world_root, pp + Vector3(cos(a) * randf_range(60, 150), randf_range(70, 110), sin(a) * randf_range(60, 150)), Vector3(0.35, 0.35, 9.0), d.color, 4.0)
		(m.material_override as StandardMaterial3D).disable_fog = true
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var go := -(ev["side"] as Vector3) * 70.0 + Vector3(0, -45, 0)
		m.look_at_from_position(m.position, m.position + go, Vector3.UP)
		var tw := m.create_tween()
		tw.tween_property(m, "position", m.position + go, 0.9)
		if Vanish.on():
			tw.parallel().tween_property(m, "transparency", 1.0, 0.9).set_ease(Tween.EASE_IN)
		else:
			tw.parallel().tween_property(m, "scale", Vector3(0.1, 0.1, 0.3), 0.9).set_ease(Tween.EASE_IN)
		tw.tween_callback(m.queue_free)
	if _shards_tick(ev, delta, pp):
		var won := int(ev["n"]) > 0 and int(ev.get("got", 0)) >= int(ev["n"])
		if won and randf() < d.item_chance:
			_drop_item(pp, _make_item(_random_slot(), d.item_bonus))
		_wev_end(won, int(ev.get("got", 0)) > 0)

# ───── НЕБЕСНЫЙ КИТ ─────

func _whale_make(ev: Dictionary) -> void:
	var d: WayEventDef = ev["def"]
	var root: Node3D = ev["node"]
	var pp := player.global_position
	var a := (_wev_head.angle() if _wev_head.length() > 0.2 else randf() * TAU) + (1.0 if randf() < 0.5 else -1.0) * randf_range(0.9, 1.5)
	var dir := Vector3(cos(a), 0, sin(a))
	var over := pp + Vector3(_wev_head.x, 0, _wev_head.y) * 16.0   # проплывёт чуть впереди
	root.position = over - dir * 130.0 + Vector3(0, d.height, 0)
	root.rotation.y = atan2(-dir.x, -dir.z)
	ev["dir"] = dir
	ev["y"] = root.position.y
	var s := d.size
	var back := Color(0.3, 0.42, 0.58)
	var belly := Color(0.82, 0.88, 0.92)
	var part := _wev_part.bind(s, 0.5)
	# морда смотрит по −Z
	var body: Node3D = part.call(root, Vector3.ZERO, [[Vector3(0, 0, 0), Vector3(3.6, 3.2, 8.0), back], [Vector3(0, -0.9, -1.0), Vector3(3.2, 2.7, 7.4), belly], [Vector3(0, 0.2, -5.0), Vector3(3.1, 2.6, 4.6), back]])
	var tail: Node3D = part.call(root, Vector3(0, 0.2, 6.4), [[Vector3(0, 0, 2.2), Vector3(2.1, 1.8, 4.4), back]])
	var fluke: Node3D = part.call(tail, Vector3(0, 0, 5.6), [[Vector3(-2.0, 0, 1.0), Vector3(2.4, 0.5, 1.5), back.darkened(0.1)], [Vector3(2.0, 0, 1.0), Vector3(2.4, 0.5, 1.5), back.darkened(0.1)]])
	var fl: Node3D = part.call(root, Vector3(-3.0, -1.2, -2.6), [[Vector3(-2.0, 0, 0.6), Vector3(2.8, 0.5, 1.2), back.darkened(0.08)]])
	var fr: Node3D = part.call(root, Vector3(3.0, -1.2, -2.6), [[Vector3(2.0, 0, 0.6), Vector3(2.8, 0.5, 1.2), back.darkened(0.08)]])
	for sx: float in [-1.0, 1.0]:
		_mesh_box(body, Vector3(2.75 * sx, -0.5, -6.3) * s, Vector3(0.5, 0.5, 0.5) * s, Color(0.05, 0.06, 0.1))
		for k in 7:   # огоньки по бокам
			_mesh_box(body, Vector3((3.5 - 0.045 * pow(float(k) - 2.6, 2.0) * 2.0) * sx, 0.5 + 0.5 * sin(float(k) * 1.7), -4.6 + 1.7 * float(k)) * s, Vector3.ONE * (0.28 + 0.1 * float(k % 3)) * s, d.color, 3.0)
	ev["tail"] = tail
	ev["fluke"] = fluke
	ev["fins"] = [fl, fr]
	ev["drop"] = randi_range(d.count.x, maxi(d.count.x, d.count.y))
	ev["next"] = 0.0
	ev["song"] = 0.5

func _whale_tick(ev: Dictionary, delta: float, pp: Vector3) -> void:
	var d: WayEventDef = ev["def"]
	var root: Node3D = ev["node"]
	var t := float(ev["t"])
	var gone: bool = ev.has("gone")
	if not gone:
		root.position += (ev["dir"] as Vector3) * d.speed * delta
		root.position.y = float(ev["y"]) + 1.6 * sin(t * 0.5)
		root.rotation.x = -0.05 * cos(t * 0.5)
		(ev["tail"] as Node3D).rotation.x = 0.16 * sin(t * 1.1)
		(ev["fluke"] as Node3D).rotation.x = 0.35 * sin(t * 1.1 - 0.9)
		((ev["fins"] as Array)[0] as Node3D).rotation.z = 0.25 * sin(t * 0.8)
		((ev["fins"] as Array)[1] as Node3D).rotation.z = -0.25 * sin(t * 0.8)
		ev["song"] = float(ev["song"]) - delta
		if float(ev["song"]) <= 0.0:
			ev["song"] = randf_range(3.5, 6.0)
			var near := root.position.lerp(pp, 0.7)   # слышно издалека
			_bell(near, RIDDLE_NOTES[[0, 1, 2, 3][randi() % 4]] * 0.25, 6.0)
		# капли падают, пока кит над тобой
		var flat := Vector2(root.position.x - pp.x, root.position.z - pp.z).length()
		ev["next"] = float(ev["next"]) - delta
		if int(ev["drop"]) > 0 and flat < 42.0 and float(ev["next"]) <= 0.0:
			ev["next"] = 1.4
			var p := _wev_spot(5.0, 20.0, 2.0)
			if p != Vector3.INF:
				ev["drop"] = int(ev["drop"]) - 1
				ev["n"] = int(ev.get("n", 0)) + 1
				_shard_add(ev, p, Vector3(lerpf(root.position.x, p.x, 0.6), root.position.y - 3.0 * d.size, lerpf(root.position.z, p.z, 0.6)), 0.0)
		if t * d.speed > 270.0:
			ev["gone"] = true
			root.visible = false
	var all := _shards_tick(ev, delta, pp)
	if gone and (all or t * d.speed > 270.0 + d.life * d.speed):
		var n := int(ev.get("n", 0))
		_wev_end(n > 0 and int(ev.get("got", 0)) >= n, true)

# ───── СВЕТЛЯЧКИ-ПРОВОДНИКИ ─────

func _wev_guide_make(ev: Dictionary) -> bool:
	var d: WayEventDef = ev["def"]
	var from := _cell_of(ev["pos"])
	var path: Array[Vector3] = []
	var cells: Array[Vector2i] = []
	var f := {}
	var lo := 45.0
	for t in 5:   # к ближайшей, до которой есть сухая дорога
		f = _wev_unknown(ev["pos"], lo, 330.0)
		if f.is_empty():
			return false
		lo = (f["pos"] as Vector3).distance_to(ev["pos"]) + 0.1
		if dry_map.size() == MAP_W * MAP_H:
			cells = _dry_way(from, f["cell"])
		elif _find_clear(from, f["cell"]):
			cells = [from, f["cell"]]
		if not cells.is_empty():
			break
	if cells.is_empty():
		return false
	for i in range(0, cells.size(), 3):
		path.append(_cc(cells[i]))
	path.append(_cc(cells[-1]))
	ev["path"] = path
	ev["i"] = 0
	ev["find"] = f
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := AnimeBuild.dot(0.09 * d.size)
	mm.mesh = bm
	mm.instance_count = maxi(4, d.count.x)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat(d.color, 4.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 8, 8))
	(ev["node"] as Node3D).add_child(mi)
	_find_lamp(ev["node"], 1.4, d.color, 1.3, 9.0)
	ev["mm"] = mm
	ev["wide"] = 2.4
	ev["go"] = false
	_wev_guide_swarm(ev)
	return true

func _wev_guide_swarm(ev: Dictionary) -> void:
	var mm: MultiMesh = ev["mm"]
	var w := float(ev["wide"])
	for i in mm.instance_count:
		var h := float(i) * 2.399
		var t := _t * (0.9 + 0.35 * sin(h)) + h * 3.0
		var r := w * (0.35 + 0.65 * absf(sin(h * 1.7)))
		var p := Vector3(cos(t) * r, 1.3 + 0.9 * sin(t * 0.7 + h) + 0.3 * sin(t * 2.1), sin(t * 1.1 + h) * r)
		var k := 0.45 + 0.75 * pow(0.5 + 0.5 * sin(_t * 3.0 + h * 5.0), 2.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * k), p))

func _wev_guide_tick(ev: Dictionary, delta: float, pp: Vector3) -> void:
	var d: WayEventDef = ev["def"]
	var root: Node3D = ev["node"]
	var path: Array = ev["path"]
	var p := root.position
	var gap := Vector2(pp.x - p.x, pp.z - p.z).length()
	if gap < 9.0:
		if not bool(ev["go"]):
			ev["go"] = true
			_bell(p, RIDDLE_NOTES[7], -6.0)
	elif gap > 15.0:
		ev["go"] = false
	if gap < 20.0:
		ev["t"] = 0.0   # идёшь следом — не разлетятся
	elif float(ev["t"]) > d.life:
		_wev_end(false, true)
		return
	ev["wide"] = lerpf(float(ev["wide"]), 1.1 if bool(ev["go"]) else 2.4, 1.0 - exp(-delta * 2.0))
	if bool(ev["go"]):
		var i := int(ev["i"])
		var to: Vector3 = path[i]
		var v := Vector2(to.x - p.x, to.z - p.z)
		if v.length() < 1.0:
			if i + 1 >= path.size() or p.distance_to((ev["find"] as Dictionary)["pos"]) < 9.0:
				_burst(p + Vector3(0, 1.5, 0), d.color, 24, 5.0)
				_find_learn(ev["find"], true)
				if d.xp > 0:
					_gain_xp(d.xp, "way", d.title)
				_wev_end(true)
				return
			ev["i"] = i + 1
		else:
			var sp := maxf(d.speed, Vector2(player.velocity.x, player.velocity.z).length() * 1.15)   # от всадника не отстают
			v = v.normalized() * minf(v.length(), sp * delta)
			p.x += v.x
			p.z += v.y
	p.y = lerpf(p.y, _surf_raw(p.x, p.z), 1.0 - exp(-delta * 3.0))
	root.position = p
	ev["pos"] = p
	_wev_guide_swarm(ev)

# ───── БЕГУЩАЯ СТАЙКА ─────

func _run_make(ev: Dictionary) -> bool:
	var d: WayEventDef = ev["def"]
	var kinds := _dir_res(BIRD_DIR).filter(func(r: Resource) -> bool: return r is RideBirdDef and (r as RideBirdDef).enabled)
	if kinds.is_empty():
		return false
	var mid: Vector3 = ev["pos"]
	var a := (_wev_head.angle() if _wev_head.length() > 0.2 else 0.0) + PI * 0.5
	for t in 40:   # поперёк дороги и так, чтобы по пути не было ни воды, ни обрыва
		if t % 10 == 9:
			var q := _wev_spot(_wev_def().ahead.x * 0.6, _wev_def().ahead.y, 1.2)
			if q != Vector3.INF:
				mid = q
				ev["pos"] = q
		var b := a + randf_range(-0.12, 0.12) * float(t % 10)
		var dir := Vector3(cos(b), 0, sin(b)) * (1.0 if randf() < 0.5 else -1.0)
		var c0 := _cell_of(mid - dir * RUN_HALF)
		var c1 := _cell_of(mid + dir * RUN_HALF)
		if _inb(c0.x - 3, c0.y - 3) and _inb(c0.x + 3, c0.y + 3) and _inb(c1.x - 3, c1.y - 3) and _inb(c1.x + 3, c1.y + 3) and _find_clear(_cell_of(mid), c0) and _find_clear(_cell_of(mid), c1):
			ev["dir"] = dir
			break
	if not ev.has("dir"):
		return false
	var dir: Vector3 = ev["dir"]
	var orth := Vector3(-dir.z, 0, dir.x)
	var birds := []
	var def: RideBirdDef = kinds[randi() % kinds.size()]
	for k in randi_range(d.count.x, maxi(d.count.x, d.count.y)):
		var b := BirdLook.new()
		(ev["node"] as Node3D).add_child(b)
		b.build(def, randf() * 9.0)
		b.top_level = true
		b.position = mid - dir * (RUN_HALF + randf_range(0.0, 9.0)) + orth * randf_range(-4.0, 4.0)
		b.scale = Vector3.ONE * randf_range(0.8, 1.05)
		b.rotation.y = atan2(-dir.x, -dir.z)
		birds.append({"n": b, "v": d.speed * randf_range(0.9, 1.12), "ph": randf() * 6.0})
	ev["birds"] = birds
	return true

func _run_tick(ev: Dictionary, delta: float) -> void:
	var d: WayEventDef = ev["def"]
	var dir: Vector3 = ev["dir"]
	var orth := Vector3(-dir.z, 0, dir.x)
	var mid: Vector3 = ev["pos"]
	var far := true
	for b: Dictionary in ev["birds"]:
		var n: BirdLook = b["n"]
		var p := n.position + dir * float(b["v"]) * delta + orth * sin(_t * 1.7 + float(b["ph"])) * 0.8 * delta
		var c := _cell_of(p)
		if _inb(c.x, c.y) and String(surf_props.get(c, "")) in ["tree", "rock"]:   # огибает
			p += orth * delta * 5.0
		var gone := (p - mid).dot(dir)
		p.y = _surf_raw(p.x, p.z)
		n.position = p
		n.step(delta, float(b["v"]))
		if gone < RUN_HALF + 2.0:
			far = false
		if not ev.has("lost") and gone > 0.0:   # кто-то обронил
			ev["lost"] = true
			_wev_mats(d, p)
			if d.gold > 0:
				_drop_gold(p + Vector3(0, 0.5, 0), d.gold)
			if d.xp > 0:
				_gain_xp(d.xp, "way", d.title)
	if far or float(ev["t"]) > d.life:
		_wev_end(true)

# ───── ПРАВКА НА ХОДУ ─────

func _wev_hot() -> void:
	if not OS.has_feature("editor"):
		return
	var md := {}
	for f: String in [WAY_FILE] + FileWatch.res(WAY_DIR.trim_suffix("/")):
		if FileAccess.file_exists(f):
			md[f] = FileWatch.time(f)
	if not _wev_md.is_empty() and md != _wev_md:
		for f: String in md:
			if md[f] != _wev_md.get(f, 0):
				Game.reread(f)
		_wev_d = null
		_wev_left = minf(_wev_left, _wev_def().every.y)
	_wev_md = md
