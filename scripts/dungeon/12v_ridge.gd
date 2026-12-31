extends "res://scripts/dungeon/12u_mill.gd"
# ПЕРВОЕ ПУТЕШЕСТВИЕ (StoryStartDef.journey, config/story_girl.tres): пастушка просит зажечь сигнальный костёр на высоте.
# Место ищется правилами: высоко, видно от статуи, дойти посуху можно с разных сторон. Ничего не заперто, просьба ждёт сколько угодно.
# Друг, которого гонят собаки (12r_first_parcels.gd), встретится и на этой дороге, и на любой другой. У зажжённого костра подписано, что видно вокруг.
# Дрова — тот же «ящик», что и в 12o_intro.gd, только с другим адресом. В герое: poi_done "ridge", "ridge_lit", "ridge_after", "ridge_gone".
# В мире (sv.ridge) — клетка мачты.

const RG_LIT := "ridge_lit"        # костёр горит
const RG_AFTER := "ridge_after"    # пастушка про него уже поговорила
const RG_GONE := "ridge_gone"      # герой выбрал, куда идти: список мест справа больше не нужен
const RG_TURN := 60.0              # отошёл от прежней дороги на столько — встреча переезжает на новую, м

var _rg_c := Vector2i(-2, -2)      # клетка мачты: −2 — не искали, −1 — такого места нет
var _rg_node: Node3D
var _rg_pal := {}                  # {pal: [x, y]} — где зверёк с собаками
var _rg_from := Vector3.INF        # откуда считали эту дорогу
var _rg_t := 0.0
var _rg_turn := false              # камеру поворачивали к флагу
var _rg_cam: Camera3D
var _rg_seen: Array = []           # [{pos, text}] — что подписано сверху
var _rg_box: Control
var _rg_labs: Array[Label] = []

func _hero_load() -> void:
	_rg_c = Vector2i(-2, -2)
	_rg_pal = {}
	_rg_seen = []
	super()

func _rg_lit() -> bool:
	return _ridge and poi_done.has(RG_LIT)

# ───── ГДЕ КОСТЁР ─────

func _rg_cell() -> Vector2i:
	if _rg_c.x != -2 or dry_map.size() != MAP_W * MAP_H:
		return _rg_c
	var was: Array = sv.get("ridge", [])
	if was.size() == 3 and int(was[2]) == MAP_W:   # однажды поставленный костёр не переезжает
		_rg_c = Vector2i(int(was[0]), int(was[1]))
	else:
		var t0 := Time.get_ticks_msec()
		_rg_c = _rg_find()
		if _rg_c.x >= 0:
			sv["ridge"] = [_rg_c.x, _rg_c.y, MAP_W]
		print("Костёр на высоте: ", _rg_c, ", ", Time.get_ticks_msec() - t0, " мс")
	if _rg_c.x >= 0:
		surf_props[_rg_c] = "ridge"
		_dry_patch([_rg_c])
	return _rg_c

func _rg_start() -> Vector2i:
	return wild_cell if wild_cell.x >= 0 else village_cell

func _rg_find() -> Vector2i:
	var d := _girl_def()
	var a := _rg_start()
	var h0 := _fh(a)
	var look := int(d.top_way / CELL)
	var box := Rect2i(a - Vector2i.ONE * look, Vector2i.ONE * look * 2).intersection(Rect2i(8, 8, MAP_W - 16, MAP_H - 16))
	var list: Array = []   # [оценка, клетка]
	for y in range(box.position.y, box.end.y, 3):
		if y % 30 == 0:
			Loading.tick()
		for x in range(box.position.x, box.end.x, 3):
			var i := y * MAP_W + x
			if dry_map[i] != 2 or surf_road[i] != 0 or pool_map[i] != 0:
				continue
			var c := Vector2i(x, y)
			var up := _fh(c) - h0
			var far := Vector2(c - a).length() * CELL
			if up < 3.0 or far < minf(70.0, d.top_way * 0.4) or Vector2(c - village_cell).length() < 20.0 or not _rg_flat(c):
				continue
			var s := minf(up, 45.0) / 30.0 - absf(far - d.top_way * 0.8) / d.top_way
			s -= 1.0 if up < d.top_high else 0.0
			list.append([s, c])
	list.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) > float(q[0]))
	list = _rg_crater() + list
	# обзор и дорогу считаем только у лучших, по одному на холм
	var top: Array = []
	for e: Array in list:
		if top.all(func(o: Array) -> bool: return Vector2((o[1] as Vector2i) - (e[1] as Vector2i)).length() > 12.0):
			var c: Vector2i = e[1]
			top.append([float(e[0]) + _rg_open(c) * 1.2 + (0.9 if _rg_sees(a, c, d.top_mast * 0.6) else 0.0), c])
		if top.size() >= 40:
			break
	top.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) > float(q[0]))
	var best := Vector2i(-1, -1)
	var bs := -INF
	for e: Array in top.slice(0, 12):
		var c: Vector2i = e[1]
		var way := _dry_way(a, c)
		if way.is_empty() or _dry_raid(way):
			continue
		var s := float(e[0]) - absf(_dry_len(way) - d.top_way) / d.top_way - _fp_hard(way) * 2.0
		if _fp_boss_near(c):
			s -= 2.0
		s -= float(maxi(0, _land_level(c) - _might() - 5)) * 0.1
		if surf_marks.any(func(m: Dictionary) -> bool: return Vector2((m["cell"] as Vector2i) - c).length() < 32.0):   # чужая вышка рядом заслоняет вид
			s -= 1.2
		if s > bs:
			bs = s
			best = c
	return best

# статуя на дне кратера (07f6b_valley.gd): костёр на гребне, в любую из сторон
func _rg_crater() -> Array:
	var out: Array = []
	if has_method("_crater") and not (call("_crater") as Dictionary).is_empty():
		for k in 16:
			var c: Vector2i = call("_crater_rim", Vector2.from_angle(TAU * float(k) / 16.0))
			if c.x >= 0 and dry_map[_idx(c.x, c.y)] == 2:
				out.append([3.0, c])
	return out

# пять метров ровной земли без камней и деревьев
func _rg_flat(c: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			var q := c + Vector2i(x, y)
			if dry_map[_idx(q.x, q.y)] != 2 or surf_props.has(q) or absf(_fh(q) - _fh(c)) > 0.9:
				return false
	return true

# насколько отсюда всё видно: доля сторон, где земля ниже глаз
func _rg_open(c: Vector2i) -> float:
	var n := 0
	for k in 16:
		var v := Vector2.from_angle(TAU * float(k) / 16.0)
		var ok := true
		for r: float in [8.0, 16.0, 30.0, 50.0, 80.0]:
			var q := Vector2i(Vector2(c) + v * r)
			if _inb(q.x, q.y) and _fh(q) > _fh(c) + 1.7:
				ok = false
				break
		n += 1 if ok else 0
	return float(n) / 16.0

# видно ли из a то, что торчит над b на высоту high
func _rg_sees(a: Vector2i, b: Vector2i, high: float) -> bool:
	var n := int(Vector2(b - a).length())
	for k in range(2, n - 2, 2):
		var t := float(k) / float(n)
		if _fh(Vector2i(Vector2(a).lerp(Vector2(b), t))) > lerpf(_fh(a) + 1.7, _fh(b) + high, t):
			return false
	return true

# к костру подходят со стороны статуи: клетка рядом с мачтой, где стоит герой
func _rg_stand() -> Vector2i:
	var c := _rg_cell()
	var v := (Vector2(_rg_start() - c)).normalized()
	var q := _dry_cell(c + Vector2i((v * 1.6).round()), 2, 3)
	return q if q.x >= 0 else c

func _rg_pos() -> Vector3:
	var p := _cc(_rg_cell())
	p.y = _surf_h(p)
	return p

# где горит огонь: рядом с мачтой, к герою ближе
func _rg_fire() -> Vector3:
	var p := _rg_pos()
	var q := _cc(_rg_stand())
	var v := Vector3(q.x - p.x, 0, q.z - p.z).normalized() * 1.3
	p += v
	p.y = _surf_h(p)
	return p

# ───── «ВИДИШЬ ФЛАГ?» — КАМЕРА ПОВОРАЧИВАЕТСЯ К НЕМУ ─────

func _rg_flag() -> Vector3:
	return _rg_pos() + Vector3(0, _girl_def().top_mast, 0)

func _rg_talks() -> bool:
	return _ridge and _rg_cell().x >= 0 and _girl_def().top_look > 0.0 and not _tell_n.is_empty() and not _rg_lit() \
		and _tell_i < _tell_pages.size() and "{ridge}" in _tell_pages[_tell_i]

# куда смотреть, чтобы флаг был в верхней половине кадра
func _rg_pitch(low: float) -> float:
	var v := _rg_flag() - player.global_position
	return clampf(atan2(v.y, Vector2(v.x, v.z).length()) - low, deg_to_rad(CFG.tp_pitch_min), deg_to_rad(CFG.tp_pitch_max))

# своя камера над головой героя: обычная, пока он сидит, стоит низко в траве
func _lie_tick(delta: float) -> void:
	super(delta)
	var on := _rg_talks() and cam != null
	if not on:
		if is_instance_valid(_rg_cam):
			_rg_cam.queue_free()
			_rg_cam = null
			cam.make_current()
		return
	var v := _rg_flag() - player.global_position
	if not is_instance_valid(_rg_cam):
		_rg_turn = true
		orb_yaw = atan2(-v.x, -v.z)   # и потом флаг останется впереди
		_rg_cam = Camera3D.new()
		_rg_cam.far = cam.far
		_rg_cam.fov = cam.fov
		_rg_cam.attributes = cam.attributes
		_rg_cam.environment = cam.environment
		_rg_cam.cull_mask = cam.cull_mask
		world_root.add_child(_rg_cam)
		_rg_cam.global_transform = cam.global_transform
		_rg_cam.make_current()
	var at := player.global_position + Vector3(0, 1.6, 0) + Vector3(v.x, 0, v.z).normalized() * 0.8
	var to := Transform3D(Basis(), at).looking_at(_rg_flag() - Vector3(0, v.length() * 0.05, 0), Vector3.UP)   # ниже — чтобы флаг не закрыло окно слов
	var k := 1.0 - exp(-delta * 2.5)
	_rg_cam.global_transform = _rg_cam.global_transform.interpolate_with(to, k)
	_rg_cam.fov = lerpf(_rg_cam.fov, _girl_def().top_look, k)

# встал на ноги — флаг виден впереди
func _lie_end() -> void:
	var was := _lie
	super()
	if was != "" and _rg_turn:
		orb_pitch = maxf(-0.25, _rg_pitch(0.35))
		sit_pitch0 = orb_pitch
		player.rotation.y = orb_yaw

# ───── МАЧТА И КОСТЁР ─────

func _surf_car_spawn() -> void:
	super()
	_rg_view_off()
	if not _ridge or Game.nature_only() or try_biome != null or not surface or _rg_cell().x < 0:
		return
	_rg_build()
	_rg_look()

func _rg_build() -> void:
	if is_instance_valid(_rg_node):
		_rg_node.queue_free()
	var d := _girl_def()
	var p := _rg_pos()
	var f := _rg_fire()
	var root := Node3D.new()
	root.name = "Ridge"
	world_root.add_child(root)
	_rg_node = root
	var wood := Color(0.42, 0.31, 0.22)
	var dark := Color(0.3, 0.22, 0.17)
	var pole := Node3D.new()
	pole.position = p
	var to := _cc(_rg_start()) - p
	pole.rotation.y = atan2(to.x, to.z)   # полотнище развёрнуто к статуе, а не ребром
	root.add_child(pole)
	var big := clampf(Vector2(_rg_cell() - _rg_start()).length() * CELL / 130.0, 1.0, 3.0)   # флаг видно и за полкилометра
	var h := d.top_mast * lerpf(1.0, 1.5, (big - 1.0) * 0.5)
	_mesh_box(pole, Vector3(0, h * 0.25 - 0.3, 0), Vector3(0.3, h * 0.5 + 0.6, 0.3), dark)
	_mesh_box(pole, Vector3(0, h * 0.7, 0), Vector3(0.2, h * 0.6, 0.2), wood)
	_mesh_box(pole, Vector3(0, h * 0.86, 0), Vector3(2.0, 0.12, 0.12), wood)
	for s: float in [-1.0, 1.0]:   # подпорки
		var b := _mesh_box(pole, Vector3(s * 0.55, 0.9, 0), Vector3(0.14, 2.3, 0.14), wood)
		b.rotation.z = s * 0.5
		b = _mesh_box(pole, Vector3(0, 0.9, s * 0.55), Vector3(0.14, 2.3, 0.14), wood)
		b.rotation.x = -s * 0.5
	var red := Color(0.8, 0.16, 0.13)
	for i in 6:   # флаг, полосами: волной и с рваным краем
		var fl := _mesh_box(pole, Vector3(0.1, h, 0) + Vector3(0.21 + 0.42 * float(i), -0.75 - 0.05 * float(i), sin(float(i) * 1.1) * 0.16) * big, Vector3(0.44, 1.35 - 0.1 * float(i) - (0.25 if i == 5 else 0.0), 0.05) * big, red if i % 2 == 0 else red.darkened(0.14))
		fl.rotation.y = cos(float(i) * 1.1) * 0.35
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_rg_cell())
	for i in 11:   # камни вокруг огня
		var a := TAU * float(i) / 11.0
		var q := f + Vector3(cos(a), 0, sin(a)) * 0.95
		q.y = _surf_h(q) + 0.08
		var st := _mesh_box(root, q, Vector3(rng.randf_range(0.3, 0.46), rng.randf_range(0.26, 0.4), rng.randf_range(0.3, 0.44)), Color(0.5, 0.5, 0.52).darkened(rng.randf_range(0.0, 0.3)))
		st.rotation.y = rng.randf() * TAU
	if _rg_lit():
		for i in 6:   # поленья шалашом
			var a := TAU * float(i) / 6.0
			var lg := _mesh_box(root, f + Vector3(cos(a) * 0.26, 0.34, sin(a) * 0.26), Vector3(0.15, 0.95, 0.15), dark)
			lg.basis = Basis(Vector3(-sin(a), 0, cos(a)).normalized(), 0.5) * lg.basis
	var body := _static_box(p + Vector3(0, 1.5, 0), Vector3(0.9, 3.4, 0.9))
	body.reparent(root)
	if _rg_lit():
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.light_energy = 3.0
		l.omni_range = 14.0
		l.position = f + Vector3(0, 1.4, 0)
		root.add_child(l)
		_fire_add(f, l, true, false, root)
		for i in 2:   # костёр большой: огонь в три языка
			_fire_add(f + Vector3(0.34 if i == 0 else -0.34, 0, 0.12), null, false, false, root)
		var smoke := Node3D.new()
		smoke.position = f
		root.add_child(smoke)
		_smoke_add(smoke, 46.0, Color(0.86, 0.84, 0.82), true, _find_smoke_cubes.bind(46.0, Color(0.86, 0.84, 0.82)))
	for i in range(interacts.size() - 1, -1, -1):
		if interacts[i].has("ridge"):
			interacts.remove_at(i)
	if _rg_lit():
		interacts.append({"kind": "campfire", "pos": f + Vector3(0, 0.6, 0), "ridge": true})
	if not surf_marks.any(func(m: Dictionary) -> bool: return String(m["kind"]) == "ridge"):
		surf_marks.append({"cell": _rg_cell(), "kind": "ridge", "always": true})

# ───── ДРОВА ВМЕСТО ЯЩИКА ─────

func _box_address(c: Dictionary) -> void:
	super(c)
	if _ridge and _rg_cell().x >= 0:
		var q := _rg_stand()
		c["to"] = [q.x, q.y]

func _box_at() -> Vector3:
	return _dlv_at(_rg_stand()) if _ridge and _rg_cell().x >= 0 else super()

func _box_fix() -> void:
	if _ridge and _rg_cell().x < 0:   # высоты в этом мире нет: начало как раньше, с ящиком
		_ridge = false
		poi_done.erase(RIDGE_KEY)
		_girl_story = null
	super()

func _lost_first() -> void:
	if not _ridge or _rg_cell().x < 0:
		super()
		return
	if _dlv_lost_made or not _box_due() or dlv_n > 0 or not _dlv_defs.has(_girl_def().top_cargo):
		return
	var c := Vector2i(-1, -1)
	for r: float in [2.6, 4.0, 9.0]:
		for even: bool in [true, false]:
			if c.x < 0:
				c = _dlv_spot(start_cell, 1.5, r, Vector2(wild_dir) if wild_now else Vector2.ZERO, even)
	if c.x < 0:
		return
	var g := _cargo_new(_girl_def().top_cargo, {"cell": _rg_stand(), "vi": CRYSTAL_VI, "name": "", "dist": Vector2(_rg_cell() - c).length() * CELL})
	_box_address(g)
	var p := _cc(c)
	g["lost"] = true
	g["pos"] = [p.x, p.z]
	cargo_ground.append(g)
	_dlv_lost_made = true

func _box_show() -> void:
	if not _ridge:
		super()

func _box_put() -> void:
	if not _ridge:
		super()
		return
	var box := {}
	for c: Dictionary in _cargos():
		if _box_is(c):
			box = c
	if box.is_empty():
		return
	_cargo_lead(box)
	cargo = cargo_more.pop_front() if not cargo_more.is_empty() else {}
	route_pts.clear()
	poi_done.append(RG_LIT)
	_rg_build()
	_burst(_rg_fire() + Vector3(0, 0.6, 0), Color(1.0, 0.7, 0.3), 24, 3.0)
	Audio.play("quest_turn_in")
	_title(_girl_def().top_lit, 3.5)
	_story_event(STEP_BOX)
	if _girl_def().top_rope != "":
		_say(_story_fmt(_girl_def().top_rope), 6.0)
	_rg_look()
	for v: Dictionary in _rg_seen:
		_surf_reveal(_cell_of(v["pos"]), 10)
	_cargo_fresh()
	_quest_hud()
	_hero_save()

# по дороге есть на что свернуть
func _cargo_take(c: Dictionary) -> void:
	super(c)
	if not _ridge or not _box_is(c) or c.has("met"):
		return
	c["met"] = true
	_rg_plan(_dry_way(_cell_of(player.global_position), _rg_stand()), _girl_def().top_friend)
	var fs := _fp_finds(_dry_way(_cell_of(player.global_position), _rg_stand()))
	if not fs.is_empty() and _fp().find_text != "":
		var f: Dictionary = fs[0]
		_find_learn(f, false)
		_surf_reveal(f["cell"], 6)

func _story_fmt(t: String) -> String:
	if "{ridge}" in t:
		var c := _rg_cell()
		t = t.replace("{ridge}", GOAL_SIDES[posmod(int(round(Vector2(c - _rg_start()).angle() / (PI * 0.25))), 8)] if c.x >= 0 else "")
	return super(t)

# ───── ДРУГ НА ДОРОГЕ, КУДА БЫ НИ ПОШЁЛ ─────

func _rg_plan(way: Array[Vector2i], k: float) -> void:
	_rg_pal = {}
	_rg_from = player.global_position
	if way.size() > 24:
		_fp_mark(_rg_pal, "pal", way, k)

# зовёт 12r_first_parcels.gd четыре раза в секунду, пока у героя нет своей посылки
func _rg_scene() -> Dictionary:
	if not _ridge or not surface or poi_done.has("fp:pal") or not poi_done.has(INTRO_KEY) or not _guide.is_empty() and String(_guide["state"]) == "wait" or _fp_friend_id() == "":
		return {}
	if not _fp_friend.is_empty():   # ушёл от них далеко — пусть расходятся (_fp_leave), встретятся на новой дороге
		var pet: Dictionary = _fp_friend["c"]
		return _rg_pal if _cr_alive(pet) and (pet["node"] as Node3D).global_position.distance_to(player.global_position) < 90.0 else {}
	if _rg_pal.has("pal_ok"):
		return {}
	var p := player.global_position
	if _rg_from == Vector3.INF:
		_rg_from = p
	var gone := Vector2(p.x - _rg_from.x, p.z - _rg_from.z)
	if gone.length() > RG_TURN:
		var to := Vector2.INF
		if _rg_pal.has("pal"):
			var q := _cc(Vector2i(int(_rg_pal["pal"][0]), int(_rg_pal["pal"][1])))
			to = Vector2(q.x - p.x, q.z - p.z)
		if to == Vector2.INF or gone.normalized().dot(to.normalized()) < 0.35:   # идёт не туда: встреча ждёт впереди, на его дороге
			for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8]:
				var v := gone.normalized().rotated(turn) * 80.0
				var c := _dry_cell(_cell_of(p + Vector3(v.x, 0, v.y)), 2, 8)
				if c.x < 0 or Vector2(c - village_cell).length() < 24.0:
					continue
				var way := _dry_way(_cell_of(p), c)
				if way.size() > 24 and _dry_len(way) < 150.0:
					_rg_plan(way, 0.85)
					break
		_rg_from = p
	return _rg_pal

# ───── ЧТО ВИДНО СВЕРХУ ─────

func _rg_look() -> void:
	_rg_seen = []
	var d := _girl_def()
	if not _rg_lit() or not d.view:
		return
	var at := _rg_pos()
	var all: Array = []   # [место, слова, всегда ли]
	var add := func(p: Vector3, t: String, always := false) -> void:
		if p != Vector3.INF and t != "":
			all.append([p, t, always])
	var keep := _fp_castle()
	if keep.x >= 0:
		var nm := ""
		for c: Dictionary in castles:
			if Vector2((c["cell"] as Vector2i) - keep).length() < 30.0:
				nm = _castle_name(c)
		if nm != "":
			add.call(_cc(keep) + Vector3(0, _fh(keep) + 14.0, 0), d.view_castle.replace("{name}", nm))
	if not sand_city.is_empty():
		add.call((sand_city["o"] as Vector3) + Vector3(0, 40, 0), d.view_city)
	var near := INF
	var wp := Vector3.INF
	for e: Array in _wd_defs():   # ближайшее чудо со столбом света
		if _wdc().enabled and _wdc().beam and (e[1] as WonderDef).enabled and not _wd_has(e[0]) and _wd_spots.has(e[0]):
			var q: Vector3 = _wd_spots[e[0]]
			if q.distance_to(at) < near and q.distance_to(at) > 60.0:
				near = q.distance_to(at)
				wp = q + Vector3(0, 20, 0)
	add.call(wp, d.view_wonder)
	add.call(_cc(village_cell) + Vector3(0, _fh(village_cell) + 5.0, 0), d.view_village)
	var live := _cap_live()
	if not live.is_empty():
		add.call(_cc(live[0]["cell"]) + Vector3(0, _fh(live[0]["cell"]) + 16.0, 0), d.view_farm)
	var hp := _heart_place()
	if not hp.is_empty() and not bool(hp["done"]):
		add.call(_cc(hp["cell"]) + Vector3(0, _fh(hp["cell"]) + 40.0, 0), d.view_heart, true)
	for e: Array in all:
		var v := Vector2((e[0] as Vector3).x - at.x, (e[0] as Vector3).z - at.z)
		if _rg_seen.size() >= d.view_max or v.length() > d.view_far and not bool(e[2]) or v.length() < 60.0:
			continue
		_rg_seen.append({"pos": e[0], "text": String(e[1]), "side": GOAL_SIDES[posmod(int(round(v.angle() / (PI * 0.25))), 8)]})

# костёр зажжён, а герой ещё выбирает
func _rg_choose() -> bool:
	return _rg_lit() and not poi_done.has(RG_GONE) and not _rg_seen.is_empty()

func _story_section() -> Dictionary:
	if not _rg_choose() or _intro_hush():
		return super()
	return {"title": _girl_def().view_title, "lines": _rg_seen.map(func(v: Dictionary) -> Dictionary: return {"text": "%s, %s" % [v["text"], v["side"]], "state": 3})}

func _rope_asked() -> bool:
	return super() and not _rg_choose()

# пока она говорит, дальние холмы достраиваются: на них и смотрим
func _world_tick(delta: float) -> void:
	super(delta)
	if _ridge and surface and world_on and scr == "talk" and _lie != "":
		_surf_stream(delta)

# пока выбирает, ни на что одно не показываем
func _story_box(s: StoryStepDef) -> void:
	if _rg_choose():
		_story_cell = Vector2i(-1, -1)
		return
	super(s)

func _car_frame(delta: float) -> void:
	super(delta)
	if not _ridge or not surface:
		return
	_rg_t -= delta
	if _rg_t <= 0.0:
		_rg_t = 0.5
		_rg_quiet()
		if _rg_choose():
			var p := player.global_position
			if not cargo.is_empty() or _rg_seen.any(func(v: Dictionary) -> bool: return Vector2((v["pos"] as Vector3).x - p.x, (v["pos"] as Vector3).z - p.z).length() < 45.0):
				poi_done.append(RG_GONE)
				_quest_hud()
	_rg_view()

# у костра спокойно: звери и враги держатся от мачты поодаль. Кто уже увидел героя, тот увидел
func _rg_quiet() -> void:
	if _rg_cell().x < 0 or player.global_position.distance_to(_rg_pos()) > 110.0:
		return
	var m := _rg_pos()
	for e: Dictionary in enemies:
		if bool(e["aggro"]) or e.has("fboss") or not e.has("home"):
			continue
		var h: Vector3 = e["home"]
		var v := Vector2(h.x - m.x, h.z - m.z)
		if v.length() > 26.0:
			continue
		for k in 8:
			var q := v.normalized().rotated((float(k / 2) + 0.5) * (0.7 if k % 2 == 0 else -0.7) if k > 0 else 0.0) * 34.0
			var c := _cell_of(m + Vector3(q.x, 0, q.y))
			if _inb(c.x, c.y) and dry_map[_idx(c.x, c.y)] == 2:
				e["home"] = Vector3(m.x + q.x, h.y, m.z + q.y)
				e["wander_t"] = 0.0
				break

# подписи в той стороне, где место: видны, только пока стоишь у костра
func _rg_view() -> void:
	var on := not _rg_seen.is_empty() and scr == "play" and not big_map and cam != null and is_instance_valid(_rg_node) and player.global_position.distance_to(_rg_pos()) < 16.0
	if not on:
		if _rg_box != null:
			_rg_box.visible = false
		return
	if _rg_box == null or not is_instance_valid(_rg_box) or _rg_labs.size() != _rg_seen.size():
		_rg_view_off()
		_rg_box = Control.new()
		_rg_box.set_anchors_preset(Control.PRESET_FULL_RECT)
		_rg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if talk_ui != null:
			_rg_box.theme = talk_ui.theme
		var par := talk_ui.get_parent() if talk_ui != null else hud_ui.get_parent()
		par.add_child(_rg_box)
		par.move_child(_rg_box, 0)
		for v: Dictionary in _rg_seen:
			var l := Label.new()
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.add_theme_font_size_override("font_size", 22)
			l.add_theme_color_override("font_color", Color(1.0, 0.97, 0.9))
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
			l.add_theme_constant_override("outline_size", 7)
			_rg_box.add_child(l)
			_rg_labs.append(l)
	_rg_box.visible = true
	var size := _rg_box.get_viewport_rect().size
	var taken: Array[Rect2] = []
	for i in _rg_seen.size():
		var l := _rg_labs[i]
		var p: Vector3 = _rg_seen[i]["pos"]
		l.visible = not cam.is_position_behind(p)
		if not l.visible:
			continue
		var m := Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length()
		l.text = "%s\n%d м" % [_rg_seen[i]["text"], int(round(m / 10.0)) * 10]
		var s := l.get_minimum_size()
		var at := cam.unproject_position(p)
		if at.x < 0.0 or at.x > size.x:
			l.visible = false
			continue
		var r := Rect2(Vector2(clampf(at.x - s.x * 0.5, 8.0, size.x - s.x - 8.0), clampf(at.y - s.y - 10.0, 70.0, size.y * 0.6)), s)
		for k in 5:   # друг на друга не ложатся
			for o in taken:
				if r.intersects(o):
					r.position.y = o.position.y - s.y - 4.0
		taken.append(r)
		l.position = r.position

func _rg_view_off() -> void:
	if is_instance_valid(_rg_box):
		_rg_box.queue_free()
	_rg_box = null
	_rg_labs.clear()

# ───── ПАСТУШКА ─────

func _npc_hello(n: Dictionary) -> String:
	if _ridge and String(n.get("role", "")) == GIRL_KEY and not _rg_lit() and _girl_def().top_wait != "":
		return _story_fmt(_girl_def().top_wait)
	return super(n)

func _talk_npc(it: Dictionary) -> void:
	var n := _npc_by_id(String(it.get("npc", "")))
	if not n.is_empty() and String(n["role"]) == GIRL_KEY and _rg_lit() and not poi_done.has(RG_AFTER) and not _girl_def().top_after.is_empty():
		_tell(n, _girl_def().top_after, func() -> void:
			poi_done.append(RG_AFTER)
			_hero_save())
		return
	super(it)
