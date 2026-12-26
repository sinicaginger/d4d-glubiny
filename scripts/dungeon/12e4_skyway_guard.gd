extends "res://scripts/dungeon/12e3_tower_path.gd"
# КТО ДЕРЖИТ ХАЙВЕЙ: куски, заслоны и дозоры. Настройки — config/skyway.tres → «Захватчики на хайвее».
# 1) хайвей делится между захваченными местами по порядку вдоль пути (_sk_plan), последний кусок — перед финалом;
# 2) заслоны поперёк чужих кусков (_sk_posts): два ряда блоков с проёмами вразнобой — на скорости не проскочить, но пройти можно;
# 3) роботы появляются, когда герой рядом (_sk_band), и живут на полотне: у них свои шаги, земля и взгляд (ниже — «НА ПОЛОТНЕ»);
# 4) вышка отключена (captured_places → done) — кусок свободен (_sk_free).

const SK_NEAR := 150.0      # ближе этого к отряду он выходит, м

var sky_parts: Array = []   # куски по порядку: {i0, i1 — точки трассы, place — захваченное место ({} — последний кусок), free, mat, final}
var sky_posts: Array = []   # заслоны: {i, part, shut: [узлы], open: [узлы], label, boom, bar: блоки для роботов}
var sky_bands: Array = []   # отряды: {i, part, kind: post | patrol, out, def, watch, guards, alarm, unseen, o, lvl, sky}
var _sk_cell := {}          # клетка → номер куска (карта M)
var _sk_t := 0.0
var _sk_at := -1            # на каком куске герой
var _sk_sees: CapturedDef
var _sk_edges: Array[Vector2i] = []

# ───── КУСКИ ─────

func _sw_build() -> void:
	_sk_plan()
	super()
	_sk_posts()

func _sw_near_i(p: Vector2) -> int:
	var best := 0
	var bd := INF
	for i in range(0, _sw_line.size(), 3):
		var d := _sw_line[i].distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	return best

func _sk_done(part: Dictionary) -> bool:
	if not bool(part["final"]):
		return bool((part["place"] as Dictionary)["done"])
	return sky_parts.all(func(o: Dictionary) -> bool: return bool(o["final"]) or bool((o["place"] as Dictionary)["done"]))

func _sk_plan() -> void:
	sky_parts = []
	sky_posts = []
	sky_bands = []
	_sk_cell = {}
	_sk_at = -1
	var d := _sw_def()
	if _sw_line.is_empty() or not d.enabled or not d.guarded:
		return
	var own: Array = []
	for p: Dictionary in captured_places:
		if (p["def"] as CapturedDef).get("heart") == true:   # само место финала куском не владеет
			continue
		var o: Vector3 = p["o"]
		own.append([_sw_near_i(Vector2(o.x, o.z)), p])
	if own.is_empty():
		return
	own.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var world := Rect2(Vector2.ZERO, Vector2(MAP_W, MAP_H) * CELL)
	var from := 0
	while from < _sw_line.size() - 1 and not world.has_point(_sw_line[from]):
		from += 1
	var n := own.size() + 1
	var len := float(_sw_line.size() - from) / float(n)
	for k in n:
		var part := {"i0": from + int(len * float(k)) if k > 0 else 0, "i1": from + int(len * float(k + 1)) - 1 if k < n - 1 else _sw_line.size() - 1,
			"place": own[k][1] if k < n - 1 else {}, "final": k == n - 1, "free": false, "mat": StandardMaterial3D.new()}
		sky_parts.append(part)
	for k in n:
		sky_parts[k]["free"] = _sk_done(sky_parts[k])
		_sk_paint(sky_parts[k])
	# карта M: чей кусок
	var half := d.width * 0.5 + 1.0
	for k in n:
		for i in range(sky_parts[k]["i0"], int(sky_parts[k]["i1"]) + 1):
			var x := _sw_dir(i).orthogonal()
			var o := -half
			while o <= half:
				_sk_cell[Vector2i(((_sw_line[i] + x * o) / CELL).floor())] = k
				o += 1.4

func _sk_paint(part: Dictionary) -> void:
	var d := _sw_def()
	var c := d.lamp_color if bool(part["free"]) else d.enemy_light
	var m: StandardMaterial3D = part["mat"]
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = d.lamp_glow

# на каком куске точка трассы i (−1 — кусков нет)
func _sk_part_i(i: int) -> int:
	for k in sky_parts.size():
		if i <= int(sky_parts[k]["i1"]):
			return k
	return sky_parts.size() - 1

func _sw_lamp(m: Material, p: Vector3) -> Material:
	return m if sky_parts.is_empty() else sky_parts[_sk_part_i(_sw_near_i(Vector2(p.x, p.z)))]["mat"]

func _sw_map_col(c: Vector2i) -> Color:
	var k: int = _sk_cell.get(c, -1)
	if k < 0:
		return super(c)
	return Color(0.93, 0.78, 0.42) if bool(sky_parts[k]["free"]) else Color(0.72, 0.3, 0.26)

# для других: кусок захваченного места — от и до, м по трассе (−1, −1 — нет такого); свободен ли кусок k
func _sw_part_of(place: Dictionary) -> Vector2:
	for part: Dictionary in sky_parts:
		if is_same(part["place"], place):
			return Vector2(part["i0"], part["i1"]) * SKY_STEP
	return Vector2(-1, -1)

func _sw_free_part(k: int) -> bool:
	return k >= 0 and k < sky_parts.size() and bool(sky_parts[k]["free"])

# ───── ЗАСЛОНЫ И МЕСТА ДОЗОРОВ ─────

# полотно цело и во всю ширину на r точек вокруг i
func _sk_whole(i: int, r: int) -> bool:
	if i - r < 4 or i + r > _sw_line.size() - 5:
		return false
	var half := _sw_def().width * 0.5 - 1.5
	for k in range(-r, r + 1, 3):
		var x := _sw_dir(i + k).orthogonal() * half
		for o: Vector2 in [Vector2.ZERO, x, -x]:
			var q := _sw_line[i + k] + o
			if absf(_sw_y(q.x, q.y) - _sw_h[i + k]) > 0.6:
				return false
	for m: Dictionary in _sw_marks:   # не под дорожным щитом
		if absi(int(m["i"]) - i) < 22:
			return false
	for e: Vector2i in _sk_edges:   # и не у завала на краю мира
		if absi(e.x - i) < 45:
			return false
	return true

func _sk_posts() -> void:
	if sky_parts.is_empty():
		return
	var d := _sw_def()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("skyway guard") + int(surf_loc.get("seed", 1))
	var home := (Vector2(village_cell) + Vector2(0.5, 0.5)) * CELL
	var world := Rect2(Vector2.ZERO, Vector2(MAP_W, MAP_H) * CELL).grow(-d.width * 0.5 - 20.0)
	var mats := _sw_mats(d)
	_sk_edges = _sw_edges()
	for k in sky_parts.size():
		var part: Dictionary = sky_parts[k]
		var more := d.final_more if bool(part["final"]) else 1.0
		var ok: Array[int] = []
		for i in range(int(part["i0"]) + 8, int(part["i1"]) - 8, 4):
			if world.has_point(_sw_line[i]) and _sw_line[i].distance_to(home) - d.width * 0.5 > d.guard_home and _sk_whole(i, 14):
				ok.append(i)
		var km := float(int(part["i1"]) - int(part["i0"])) * SKY_STEP / 1000.0
		var used: Array[int] = []
		for kind: String in ["post", "patrol"]:
			var per := (d.posts if kind == "post" else d.patrols) * more
			var want := maxi(1, roundi(per * km)) if per > 0.0 else 0
			var apart := 45 if kind == "post" else 30
			for t in 60:
				if want <= 0 or ok.is_empty():
					break
				var i := ok[rng.randi() % ok.size()]
				if used.any(func(u: int) -> bool: return absi(u - i) < apart):
					continue
				used.append(i)
				want -= 1
				if kind == "post":
					sky_posts.append(_sk_post(i, k, d, mats))
				var y := _sw_h[i]
				sky_bands.append({"i": i, "part": k, "kind": kind, "out": false, "done": false, "def": _sk_def(), "watch": [], "guards": [], "alarm": false,
					"unseen": 0.0, "o": Vector3(_sw_line[i].x, y, _sw_line[i].y), "lvl": maxi(1, _land_level(Vector2i((_sw_line[i] / CELL).floor())) + d.guard_level), "sky": true})
	print("Хайвей держат: кусков ", sky_parts.size(), ", свободно ", sky_parts.filter(func(p: Dictionary) -> bool: return bool(p["free"])).size(),
		", заслонов ", sky_posts.size(), ", дозоров ", sky_bands.size() - sky_posts.size())

func _sk_def() -> CapturedDef:   # чем смотрят наблюдатели на хайвее: взгляд и тревога из skyway.tres, остальное — как у захваченных мест
	if _sk_sees == null:
		_sk_sees = CapturedDef.new()
	var d := _sw_def()
	_sk_sees.see_far = d.see_far
	_sk_sees.see_angle = d.see_angle
	_sk_sees.see_time = d.see_time
	_sk_sees.alarm_time = d.alarm_time
	return _sk_sees

# два ряда блоков (проёмы с разных сторон), будка, ворота со щитом и огнями. Освобождён — блоки сдвинуты к бортикам
func _sk_post(i: int, k: int, d: SkywayDef, mats: Array) -> Dictionary:
	var f2 := _sw_dir(i)
	var f := Vector3(f2.x, 0, f2.y)
	var x := Vector3(-f.z, 0, f.x)
	var half := d.width * 0.5
	var at := func(along: float, side: float) -> Vector3:   # точка на полотне
		var p := _sw_line[i] + f2 * along + Vector2(x.x, x.z) * side
		var y := _sw_y(p.x, p.y)
		return Vector3(p.x, y if y != -INF else _sw_h[i], p.y)
	var part: Dictionary = sky_parts[k]
	var glow: Material = part["mat"]
	var out := {"i": i, "part": k, "bar": []}
	var gaps := [[-12.0, half * 0.35], [12.0, -half * 0.35]]
	for state: String in ["shut", "open"]:
		_sw_begin()
		var count := 0
		for g: Array in gaps:
			var o := -half + 1.9
			while o < half - 0.6:
				if absf(o - float(g[1])) > d.post_gap * 0.5 + 1.3:
					if state == "shut":
						var p: Vector3 = at.call(g[0], o)
						_sw_box(1, p + Vector3(0, 0.8, 0), x * 1.35, Vector3(0, 0.85, 0), f * 0.35)
						_sw_box(1, p + Vector3(0, 0.15, 0), x * 1.35, Vector3(0, 0.2, 0), f * 0.65)
						_sw_box(2, p + Vector3(0, 1.45, 0), x * 1.1, Vector3(0, 0.07, 0), f * 0.38)   # красная полоса: заслон видно издалека
						(out["bar"] as Array).append(Vector2(p.x, p.z))
					else:   # вдоль бортиков, один за другим
						var side := 1.0 if count % 2 == 0 else -1.0
						var p: Vector3 = at.call(-18.0 + float(count / 2) * 3.1, side * (half - 1.4))
						_sw_box(1, p + Vector3(0, 0.8, 0), f * 1.35, Vector3(0, 0.85, 0), x * 0.35)
						_sw_box(1, p + Vector3(0, 0.15, 0), f * 1.35, Vector3(0, 0.2, 0), x * 0.65)
						_sw_box(2, p + Vector3(0, 1.45, 0), f * 1.1, Vector3(0, 0.07, 0), x * 0.38)
						count += 1
				o += 2.75
		out[state] = _sw_flush([mats[0], mats[1], glow])
	# будка и ворота стоят всегда
	_sw_begin()
	for e: float in [-half + 0.7, half - 0.7]:
		_sw_box(1, (at.call(0.0, e) as Vector3) + Vector3(0, 4.6, 0), f * 0.35, Vector3(0, 4.6, 0), x * 0.35)
		_sw_box(2, (at.call(0.0, e) as Vector3) + Vector3(0, 9.5, 0), f * 0.45, Vector3(0, 0.3, 0), x * 0.45)
	var mid: Vector3 = at.call(0.0, 0.0)
	_sw_box(1, mid + Vector3(0, 8.7, 0), f * 0.25, Vector3(0, 0.3, 0), x * (half - 0.5))
	for e: float in [-1.0, 1.0]:   # полоса огней под балкой, видна с обеих сторон
		_sw_box(2, mid + Vector3(0, 8.3, 0), f * 0.1, Vector3(0, 0.07, 0), x * (half - 1.5))
		var b: Vector3 = at.call(e * 2.2, e * (half - 3.6))
		_sw_box(1, b + Vector3(0, 1.3, 0), f * 1.2, Vector3(0, 1.3, 0), x * 1.3)
		_sw_box(1, b + Vector3(0, 2.7, 0), f * 1.5, Vector3(0, 0.1, 0), x * 1.6)
		_sw_box(2, b + Vector3(0, 1.9, 0), f * 1.23, Vector3(0, 0.25, 0), x * 0.8)
	_sw_flush([mats[0], mats[1], glow])
	var labs: Array = []
	for s: float in [1.0, -1.0]:
		var root := Node3D.new()
		root.basis = Basis(x * s, Vector3.UP, -f * s)
		root.position = mid + Vector3(0, 6.2, 0) - f * s * 0.05
		world_root.add_child(root)
		_mesh_box(root, Vector3(0, 0, 0), Vector3(minf(15.0, half * 1.4), 4.0, 0.12), Color(0.13, 0.13, 0.14))
		var lab := Label3D.new()
		lab.font_size = 96
		lab.outline_size = 0
		lab.position = Vector3(0, 0, 0.1)
		WorldText.on_top(lab)
		root.add_child(lab)
		labs.append(lab)
	out["labels"] = labs
	# шлагбаумы в проёмах: их сносит машина, пешком — под них или через них
	var booms: Array = []
	for g: Array in gaps:
		var piv := Node3D.new()
		var side := float(g[1]) - d.post_gap * 0.5
		piv.position = (at.call(g[0], side) as Vector3) + Vector3(0, 1.05, 0)
		piv.basis = Basis(x, Vector3.UP, -f)
		world_root.add_child(piv)
		var arm := Node3D.new()
		piv.add_child(arm)
		_mesh_box(piv, Vector3(-0.1, -0.45, 0), Vector3(0.3, 1.3, 0.3), Color(0.25, 0.25, 0.27))
		for j in 7:
			_mesh_box(arm, Vector3((float(j) + 0.5) * d.post_gap / 7.0, 0, 0), Vector3(d.post_gap / 7.0, 0.12, 0.1), Color(0.8, 0.16, 0.1) if j % 2 == 0 else Color(0.88, 0.86, 0.8))
		var c: Vector3 = at.call(g[0], g[1])
		booms.append({"arm": arm, "at": c, "f": f, "x": x, "gone": false})
	out["booms"] = booms
	_sk_post_show(out, bool(part["free"]))
	return out

func _sk_post_show(post: Dictionary, free: bool) -> void:
	var d := _sw_def()
	for state: String in ["shut", "open"]:
		var on := (state == "open") == free
		var pair: Array = post[state]
		if pair.size() == 2:
			(pair[0] as Node3D).visible = on
			((pair[1] as StaticBody3D).get_child(0) as CollisionShape3D).set_deferred("disabled", not on)
	for lab: Label3D in post["labels"]:
		lab.text = d.post_free_text if free else d.post_text
		var most := 1
		for l: String in lab.text.split("\n"):
			most = maxi(most, l.length())
		lab.pixel_size = minf(0.0165, minf(14.0, d.width * 0.65) / (float(most) * 62.0))
		lab.modulate = Color(1.0, 0.88, 0.6) if free else Color(1.0, 0.35, 0.25)
	if free:
		post["bar"] = []
		for b: Dictionary in post["booms"]:
			if not bool(b["gone"]):
				(b["arm"] as Node3D).rotation.z = PI * 0.47

# ───── ОТРЯДЫ ─────

func _sk_freed() -> int:
	var n := 0
	for part: Dictionary in sky_parts:
		if not bool(part["final"]) and bool(part["free"]):
			n += 1
	return n

# точка на полотне у точки трассы i, в стороне на side м
func _sk_pt(i: int, side: float) -> Vector3:
	i = clampi(i, 2, _sw_line.size() - 3)
	var p := _sw_line[i] + _sw_dir(i).orthogonal() * side
	return Vector3(p.x, _sw_h[i], p.y)

func _sk_band(b: Dictionary) -> void:
	b["out"] = true
	var d := _sw_def()
	var i: int = b["i"]
	var half := d.width * 0.5
	var more := int(floor(float(_sk_freed()) * d.anger))
	if Game.enemy_defs.has(d.watcher_enemy):
		if b["kind"] == "post":   # ходят поперёк, каждый перед своим рядом
			for k in d.post_watchers:
				var s := 1.0 if k % 2 == 0 else -1.0
				var a := i + int(s) * (9 + (k / 2) * 3)
				_sk_watcher(b, [_sk_pt(a, -half * 0.7 * s), _sk_pt(a, half * 0.7 * s)] as Array[Vector3])
		else:
			var r := int(d.patrol_walk * 0.5 / SKY_STEP)
			var lo := i
			var hi := i
			while hi < i + r and _sk_whole(hi + 4, 1):
				hi += 4
			while lo > i - r and _sk_whole(lo - 4, 1):
				lo -= 4
			var n := mini(d.patrol_size + more, 6)
			for k in n:
				var side := (float(k) - float(n - 1) * 0.5) * minf(9.0, (d.width - 8.0) / float(n)) + 1.3
				var path: Array[Vector3] = []
				for j in range(lo, hi + 1, 8):
					path.append(_sk_pt(j, side))
				if k % 2 == 1:   # половина идёт навстречу
					path.reverse()
				if path.size() > 1:
					_sk_watcher(b, path)
	if b["kind"] == "post" and Game.enemy_defs.has(d.dog_enemy):
		for k in mini(d.post_dogs + more, 6):
			var e := _sk_enemy(b, d.dog_enemy, _sk_pt(i + (2 if k % 2 == 0 else -2), (half - 6.5 - float(k / 2) * 1.8) * (1.0 if k % 2 == 0 else -1.0)))
			if not e.is_empty():
				e["dormant"] = true
				e["wake_r"] = 0.0
				(b["guards"] as Array).append(e)

func _sk_enemy(b: Dictionary, kind: String, at: Vector3) -> Dictionary:
	var e := _spawn_enemy(at, kind, int(b["lvl"]))
	if e.is_empty():
		return e
	(e["node"] as Node3D).global_position = at
	e["gy"] = at.y
	e["home"] = at
	e["wander"] = at
	e["cap"] = b
	e["sky"] = true
	return e

func _cap_enemy(p: Dictionary, kind: String, at: Vector3) -> Dictionary:
	return _sk_enemy(p, kind, at) if p.has("sky") else super(p, kind, at)

func _sk_watcher(b: Dictionary, path: Array[Vector3]) -> void:
	var n := (b["watch"] as Array).size()
	_cap_watcher_on(b, _sw_def().watcher_enemy, path, false, n)

func _cap_tower_state(p: Dictionary) -> void:
	if not p.has("sky"):
		super(p)

func _cap_cone_show(p: Dictionary, e: Dictionary, dist: float) -> void:
	super(p, e, dist)
	if not p.has("sky"):
		return
	var cone: MeshInstance3D = (e["watch"] as Dictionary)["cone"]
	if is_instance_valid(cone) and cone.visible:   # луч лежит на полотне, а оно с уклоном
		var yaw := float((e["watch"] as Dictionary)["yaw"])
		var at := (e["node"] as Node3D).global_position
		var f := Vector3(sin(yaw), 0, cos(yaw))
		var far := _sk_deck(at + f * 8.0, float(e["gy"]))
		var tilt := atan2(far - float(e["gy"]), 8.0) if far != -INF else 0.0
		cone.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -tilt), Vector3(at.x, float(e["gy"]) + 0.14, at.z))

# ───── КАЖДЫЙ КАДР ─────

func _captured_tick(delta: float) -> void:
	super(delta)
	if not _surf_on or sky_parts.is_empty():
		return
	var pp := player.global_position
	_sk_t -= delta
	var slow := _sk_t <= 0.0
	if slow:
		_sk_t = 0.25
		for part: Dictionary in sky_parts:
			if not bool(part["free"]) and _sk_done(part):
				_sk_free(part)
		_sk_where(pp)
	for b: Dictionary in sky_bands:
		if bool(sky_parts[int(b["part"])]["free"]):
			continue
		var o: Vector3 = b["o"]
		var dist := Vector2(pp.x - o.x, pp.z - o.z).length()
		if not bool(b["out"]):
			if slow and dist < SK_NEAR:
				_sk_band(b)
			continue
		if dist > SK_NEAR + 60.0:
			continue
		var hot := false
		var seen := false
		for e: Dictionary in _cap_crew(b):
			if bool(e["aggro"]):
				hot = true
				var en: Node3D = e["node"]
				if slow and not seen and en.global_position.distance_to(pp) < 30.0 and _los(en.global_position + Vector3(0, 1.4, 0), pp):
					seen = true
			if e.has("watch"):
				_cap_cone_show(b, e, dist)
		if hot and not bool(b["alarm"]):
			_cap_alarm(b)
			for o2: Dictionary in sky_bands:   # тревогу слышит и ближний заслон
				if not is_same(o2, b) and bool(o2["out"]) and not bool(o2["alarm"]) and absi(int(o2["i"]) - int(b["i"])) < 45:
					for e: Dictionary in _cap_crew(o2):
						if e.has("watch"):
							_watch_go_look(e, pp, 8.0)
		if bool(b["alarm"]):
			b["unseen"] = 0.0 if seen else float(b["unseen"]) + delta
			if float(b["unseen"]) > (b["def"] as CapturedDef).alarm_time or scr == "dead":
				_cap_calm(b)
	if driving:
		_sk_ram(pp)

# надпись, когда въезжаешь на чужой кусок
func _sk_where(pp: Vector3) -> void:
	if not _sw_on(pp):
		return
	var k := _sk_part_i(_sw_near_i(Vector2(pp.x, pp.z)))
	if k == _sk_at:
		return
	_sk_at = k
	var part: Dictionary = sky_parts[k]
	if bool(part["free"]):
		return
	var d := _sw_def()
	var t := d.text_final if bool(part["final"]) else d.text_enemy.replace("{place}", ((part["place"] as Dictionary)["def"] as CapturedDef).title)
	if t != "":
		_say(t, 5.0, d.enemy_light.lightened(0.35))

# машина сносит шлагбаум — и её слышно
func _sk_ram(pp: Vector3) -> void:
	for post: Dictionary in sky_posts:
		if bool(sky_parts[int(post["part"])]["free"]):
			continue
		for b: Dictionary in post["booms"]:
			var to: Vector3 = pp - (b["at"] as Vector3)
			if bool(b["gone"]) or to.length_squared() > 60.0 or absf(to.dot(b["f"])) > 2.4 or absf(to.dot(b["x"])) > _sw_def().post_gap * 0.5 + 0.5 or absf(to.y) > 3.0:
				continue
			b["gone"] = true
			var arm: Node3D = b["arm"]
			var away := signf(-to.dot(b["f"]))
			_burst((b["at"] as Vector3) + Vector3(0, 1.0, 0), Color(0.85, 0.3, 0.2), 16, 5.0)
			shake = maxf(shake, 0.2)
			var tw := arm.create_tween()
			tw.set_parallel(true)
			tw.tween_property(arm, "position", Vector3(1.5, 2.2, -away * 7.0), 0.5).set_ease(Tween.EASE_OUT)
			tw.tween_property(arm, "rotation", Vector3(away * 3.0, 0.8, 1.2), 0.9)
			tw.chain().tween_property(arm, "position:y", -0.95, 0.35).set_ease(Tween.EASE_IN)
			for band: Dictionary in sky_bands:
				if int(band["i"]) == int(post["i"]):
					for e: Dictionary in _cap_crew(band):
						if e.has("watch"):
							_watch_go_look(e, pp, 9.0)

# вышка отключена: кусок свободен
func _sk_free(part: Dictionary) -> void:
	var d := _sw_def()
	part["free"] = true
	_sk_paint(part)
	var k := sky_parts.find(part)
	for b: Dictionary in sky_bands:
		if int(b["part"]) == k:
			b["done"] = true
			b["alarm"] = false
			for e: Dictionary in _cap_crew(b):
				_cap_robot_off(e)
			b["watch"] = []
			b["guards"] = []
	for post: Dictionary in sky_posts:
		if int(post["part"]) == k:
			_sk_post_show(post, true)
			if player.global_position.distance_to(_sk_pt(int(post["i"]), 0.0)) < 160.0:
				_burst(_sk_pt(int(post["i"]), 0.0) + Vector3(0, 1.0, 0), d.concrete_color, 40, 8.0)
	_surf_rev += 1   # карта M перекрасит кусок
	if d.text_free != "":
		_log(d.text_free, d.lamp_color)
	if d.anger > 0.0 and d.text_anger != "" and not sky_parts.all(func(o: Dictionary) -> bool: return bool(o["free"])):
		_log(d.text_anger, d.enemy_light.lightened(0.35))

# ───── НА ПОЛОТНЕ: свои шаги, земля и взгляд ─────

# высота полотна под точкой, если оно рядом с высотой y; иначе −INF
func _sk_deck(p: Vector3, y: float) -> float:
	var s := _sw_y(p.x, p.z)
	return s if s != -INF and absf(s - y) < 2.5 else -INF

func _sk_can(e: Dictionary, p: Vector3) -> bool:
	if _sk_deck(p, float(e["gy"])) == -INF:
		return false
	var half := _sw_def().width * 0.5
	for post: Dictionary in sky_posts:
		for q: Vector2 in post["bar"]:
			if absf(q.x - p.x) > half:
				break   # заслон далеко
			var i: int = post["i"]
			var f := _sw_dir(i)
			var o := Vector2(p.x, p.z) - q
			if absf(o.dot(f)) < 0.95 and absf(o.dot(f.orthogonal())) < 1.75:
				return false
	return true

func _emove(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	if not e.has("sky"):
		return super(e, pos, mv)
	mv.y = 0.0
	if mv.length_squared() < 0.0000001:
		return pos
	if _sk_can(e, pos + mv) or not _sk_can(e, pos):
		return pos + mv if _sk_deck(pos + mv, float(e["gy"])) != -INF else pos
	# упёрся в блок или край — вдоль него, в ту сторону, где ближе проём
	var s: float = e.get("sky_side", 1.0)
	for a: float in [0.8 * s, 1.5 * s, -0.8 * s, -1.5 * s]:
		if _sk_can(e, pos + mv.rotated(Vector3.UP, a)):
			e["sky_side"] = signf(a)
			return pos + mv.rotated(Vector3.UP, a)
	return pos

func _ground_enemy(e: Dictionary, en: Node3D, pos: Vector3, delta: float) -> void:
	if not e.has("sky"):
		super(e, en, pos, delta)
		return
	if String(e["state"]) == "leap":
		return
	var gy: float = e["gy"]
	var y := _sw_y(pos.x, pos.z)
	if y != -INF:
		gy = lerpf(gy, y, minf(1.0, delta * 14.0)) if absf(y - gy) < 0.8 else y
	e["gy"] = gy
	e["vy"] = 0.0
	en.global_position = Vector3(pos.x, gy + float(e["y"]), pos.z)
	var shn: Node3D = e.get("shadow")
	if shn != null and is_instance_valid(shn):
		shn.global_position = Vector3(pos.x, gy + 0.03, pos.z)
		shn.visible = true

func _watch_walk(e: Dictionary, pos: Vector3, at: Vector3, spd: float, delta: float) -> Vector3:
	return _watch_step(e, pos, at, spd, delta) if e.has("sky") else super(e, pos, at, spd, delta)

func _path_dir(from: Vector3) -> Vector3:   # карта путей — про землю внизу
	return Vector3.ZERO if surface and _sw_on(from) else super(from)

func _ground(p: Vector3) -> Vector3:
	if surface and not _sw_grid.is_empty() and _sw_on(p):
		return Vector3(p.x, _sw_y(p.x, p.z), p.z)
	return super(p)

# скалы и вода под полотном взгляду и выстрелу наверху не мешают — только то, что стоит на нём
func _los(a: Vector3, b: Vector3) -> bool:
	if surface and not _sw_grid.is_empty() and _sw_on(a) and _sw_on(b):
		return _phys_clear(a, b)
	return super(a, b)

func _shot_free(p: Vector3, m: float) -> bool:
	if surface and not _sw_grid.is_empty() and _sw_on(p):
		return true
	return super(p, m)
