extends "res://scripts/dungeon/12x_home.gd"
# ПАЛАТКА В МИРЕ: где встаёт, из чего собрана, что под ней и вокруг, камера внутри.
# Вид — scripts/common/tent_look.gd (TentLook), настройки — config/camp.tres. Сон, засада и сохранение — 12b3_night.gd.

var tent_look: TentLook
var _tent_lamp: OmniLight3D
var _tent_key_was := []            # с какими настройками вида собрана: поменяли — собрать заново
var _tent_check := 0.0
var _tent_cells: Array[Vector2i] = []   # клетки, занятые палаткой: их отдадим при сборке
var _tent_plants: Array[Dictionary] = []   # цветы под полом: спрятаны, пока палатка стоит
var _tent_inv := Transform3D.IDENTITY   # из мира в метры палатки

func _tent_near() -> bool:
	return not tent_at.is_empty() and _camp().tent_on and _tent_pos().distance_to(player.global_position) < TentLook.reach() * _camp().tent_size + 3.2

# точка p внутри (по полу). grow — с запасом наружу
func _tent_in(p: Vector3, grow := 0.0) -> bool:
	if tent_at.is_empty() or not is_instance_valid(tent_node) or absf(p.x - float(tent_at[0])) > 9.0 or absf(p.z - float(tent_at[2])) > 9.0:
		return false
	return TentLook.apothem(_tent_inv * p) < TentLook.reach() + grow

# ───── ПОСТАВИТЬ И СВЕРНУТЬ ─────

# клавиша key_tent и пункт колеса: рядом со своей палаткой — свернуть, иначе — поставить перед собой
func _tent_key() -> void:
	var cd := _camp()
	if not cd.tent_on:
		return
	if not surface:
		_say("Под землёй палатку не поставить", 1.5)
		return
	if riding or climbing or wall_on or swimming or not player.is_on_floor():
		return
	if _tent_near():
		_tent_remove()
		_log("Палатка свёрнута", Color(1.0, 0.85, 0.6))
		_hero_save()
		return
	if not tent_at.is_empty() and not cd.tent_anywhere:
		_say("Палатка осталась на прошлой стоянке, она отмечена на карте", 2.5)
		return
	if _indoors(player.global_position):
		_say("Под крышей палатка ни к чему", 1.8)
		return
	var fw := _dom_look()
	var at := _tent_place(fw)
	if at["why"] != "":
		_say(at["why"], 1.8)
		return
	_tent_remove()
	var p: Vector3 = at["p"]
	var to := player.global_position - p   # вход — к герою
	tent_at = [p.x, p.y, p.z, atan2(to.x, to.z), false]
	_tent_show()
	if tent_look != null:
		tent_look.pose(0.0)
		create_tween().tween_method(tent_look.pose, 0.0, 1.0, 0.55)
	_burst(p + Vector3(0, 0.3, 0), Color(0.7, 0.62, 0.45), 14, 3.0)
	Audio.play("tent", p)
	_log("Палатка поставлена", Color(1.0, 0.85, 0.6))
	_hero_save()

# место перед героем, а если рядом есть заметно ровнее — там: {p, why}
func _tent_place(fw: Vector3) -> Dictionary:
	var s := _camp().tent_size
	TentLook.warm_up(_camp())   # от формы зависит, сколько нужно места
	var from := player.global_position + fw * ((TentLook.reach() + TentLook.FLAP) * s + 1.1)
	var first := ""
	var best := Vector3.INF
	var bs := INF
	for ring in int(_camp().tent_seek) + 1:
		for k in (1 if ring == 0 else ring * 8):
			var q := from + fw.rotated(Vector3.UP, TAU * float(k) / float(maxi(1, ring * 8))) * float(ring)
			q.y = _surf_h(q)
			var why := _tent_bad(q)
			if why == "" and _tent_drop + float(ring) * 0.35 < bs:
				best = q
				bs = _tent_drop + float(ring) * 0.35
			if first == "":
				first = why
	return {"p": best, "why": ""} if best != Vector3.INF else {"p": from, "why": first}

var _tent_drop := 0.0   # перепад земли на месте, что проверяли последним

# почему здесь не поставить; "" — можно
func _tent_bad(p: Vector3) -> String:
	var cd := _camp()
	var r := TentLook.reach() * cd.tent_size
	var me := player.global_position
	if Vector2(p.x - me.x, p.z - me.z).length() < r + 0.9:
		return "Тут тесно, отойди немного"
	if absf(p.y - (me.y - 0.9)) > 3.2:
		return "Здесь палатку не поставить"
	var lo := p.y
	var hi := p.y
	var door := Vector3(me.x - p.x, 0, me.z - p.z).normalized() * (r + 1.0)
	for k in 26:   # середина, полрадиуса, край, чуть дальше края и место перед входом
		var a := TAU * float(k % 8) / 8.0
		var far: float = [r * 0.5, r, r + 0.5][k / 8] if k < 24 else 0.0
		var w := p + (Vector3(sin(a), 0, cos(a)) * far if k < 24 else door * float(k - 24))
		var c := _cell_of(w)
		if not _inb(c.x, c.y) or not _walk(c) or _in_water(c) or pool_map[_idx(c.x, c.y)] == 1:
			return "Здесь палатку не поставить"
		if surf_road.size() > 0 and surf_road[_idx(c.x, c.y)] == 1:
			return "Мешает дорога"
		if _indoors(w) and not _tent_in(w):
			return "Мешает постройка"
		var what := String(surf_props.get(c, ""))
		if what != "" and what != "mat" and what != "tent" and not (what in ["under_tree", "near_rock", "path"]):
			return "Мешает %s" % HM_WHAT.get(what, "то, что здесь стоит")
		if k < 16:
			var y := _surf_raw(w.x, w.z)
			lo = minf(lo, y)
			hi = maxf(hi, y)
	_tent_drop = hi - lo
	if hi - lo > cd.tent_slope * cd.tent_size * TentLook.reach() / TentLook.R:
		return "Слишком круто, нужно место поровнее"
	for it: Dictionary in interacts:
		var ip: Vector3 = it["pos"]
		if absf(ip.x - p.x) < r + 1.0 and absf(ip.z - p.z) < r + 1.0 and not String(it["kind"]) in ["plant", "tent"] and not it.has("pickup") and not bool(it.get("used", false)):
			if Vector2(ip.x - p.x, ip.z - p.z).length() < r + 0.6:
				return "Место занято: сначала убери то, что здесь стоит"
	return ""

func _tent_remove() -> void:
	interacts = interacts.filter(func(it: Dictionary) -> bool: return String(it["kind"]) != "tent")
	cur_interact = {}
	if is_instance_valid(tent_node):
		tent_node.queue_free()
	tent_node = null
	tent_look = null
	_tent_lamp = null
	tent_at = []
	_surf_wait_all()   # потоки читают surf_props
	for c: Vector2i in _tent_cells:
		surf_props.erase(c)
		nomob_cells.erase(c)
	_tent_cells = []
	for it: Dictionary in _tent_plants:
		if is_instance_valid(it.get("node")):
			(it["node"] as Node3D).visible = true
			interacts.append(it)
	_tent_plants = []
	_near_n = -1
	_lit_grass()

# мир построен заново: старые узлы и клетки ушли вместе с ним
func _respawn_lights() -> void:
	tent_look = null
	_tent_lamp = null
	_tent_cells = []
	_tent_plants = []
	if _camp().tent_on and _camp().tent_scene == null:
		TentLook.warm_up(_camp())
	super()

# палатка встаёт, где стояла. Последней: её клетки не должны сдвигать то, что расставляет мир
func _surf_stations_build() -> void:
	super()
	if not tent_at.is_empty() and _camp().tent_on:
		_tent_show()

func _tent_show() -> void:
	var cd := _camp()
	var p := _tent_pos()
	var s := cd.tent_size
	_tent_key_was = _tent_view()
	var root := StaticBody3D.new()
	root.name = "Tent"
	world_root.add_child(root)
	tent_node = root
	TentLook.warm_up(cd)   # отсюда известна форма
	root.global_transform = _tent_lay(p, float(tent_at[3]), TentLook.reach() * s)
	_tent_inv = (root.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO)).affine_inverse()
	var solids: Array[PackedVector3Array] = []
	if cd.tent_scene != null:
		var own := cd.tent_scene.instantiate() as Node3D
		own.scale = Vector3.ONE * s
		root.add_child(own)
		solids = [PackedVector3Array([Vector3(-TentLook.reach(), 0, -TentLook.reach()), Vector3(TentLook.reach(), 0, -TentLook.reach()), Vector3(-TentLook.reach(), 0, TentLook.reach()), Vector3(TentLook.reach(), 0, TentLook.reach()), Vector3(0, TentLook.high(), 0)])]
	else:
		tent_look = TentLook.new()
		tent_look.build(cd)
		tent_look.scale = Vector3.ONE * s
		root.add_child(tent_look)
		solids = TentLook.solids()
	for pts: PackedVector3Array in solids:
		for i in pts.size():
			pts[i] *= s
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		var cs := CollisionShape3D.new()
		cs.shape = sh
		root.add_child(cs)
	if cd.lamp > 0.0:
		_tent_lamp = OmniLight3D.new()
		_tent_lamp.light_color = cd.lamp_color
		_tent_lamp.omni_range = 5.5 * s
		_tent_lamp.position = Vector3(0.0, TentLook.high() - 0.95, 0.0) * s
		_tent_lamp.light_energy = 0.0
		root.add_child(_tent_lamp)
	interacts.append({"kind": "tent", "pos": root.global_position + Vector3(0, 0.6, 0) if cd.tent_scene == null else root.global_transform * Vector3(0, 0.6, TentLook.reach() * s + 0.6)})
	# под полом ничего не растёт, враги внутрь не ходят
	_surf_wait_all()
	var n := ceili((TentLook.reach() * s) / CELL) + 1
	var mc := _cell_of(p)
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var c := mc + Vector2i(x, y)
			var mid := Vector3((float(c.x) + 0.5) * CELL, p.y, (float(c.y) + 0.5) * CELL)
			if _tent_in(mid, 0.3) and not surf_props.has(c) and not nomob_cells.has(c):
				surf_props[c] = "tent"
				nomob_cells[c] = true
				_tent_cells.append(c)
	interacts = interacts.filter(func(it: Dictionary) -> bool:
		if String(it["kind"]) != "plant" or not _tent_in(it["pos"], 0.15):
			return true
		if is_instance_valid(it.get("node")):
			(it["node"] as Node3D).visible = false
		_tent_plants.append(it)
		return false)
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]) and _tent_in((e["node"] as Node3D).global_position, 0.3):
			(e["node"] as Node3D).global_position = _tent_out((e["node"] as Node3D).global_position)
	_near_n = -1
	_lit_grass()

# пол лежит вдоль склона и выше всех кочек под собой
func _tent_lay(p: Vector3, yaw: float, r: float) -> Transform3D:
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var sd := Vector3.UP.cross(f)
	var g := func(q: Vector3) -> Vector3: return Vector3(q.x, _surf_raw(q.x, q.z), q.z)
	var up: Vector3 = (g.call(p + f * r) - g.call(p - f * r)).cross(g.call(p + sd * r) - g.call(p - sd * r)).normalized()
	if up.y < 0.0:
		up = -up
	sd = up.cross(f).normalized()
	var lift := -INF
	for k in 25:
		var a := TAU * float(k % 12) / 12.0
		var q := p + (Vector3(sin(a), 0, cos(a)) * (r * (0.5 if k < 12 else (1.0 if TentLook.shape == TentLook.DOME else 1.2))) if k < 24 else Vector3.ZERO)
		var plane := p.y - (up.x * (q.x - p.x) + up.z * (q.z - p.z)) / up.y
		lift = maxf(lift, _surf_raw(q.x, q.z) - plane)
	return Transform3D(Basis(sd, up, sd.cross(up)), p + Vector3(0, lift, 0))

# ближайшая точка снаружи
func _tent_out(p: Vector3) -> Vector3:
	var c := _tent_pos()
	var v := Vector3(p.x - c.x, 0, p.z - c.z)
	v = v.normalized() if v.length() > 0.1 else Vector3.BACK
	var q := c + v * (TentLook.reach() * _camp().tent_size + 1.5)
	return Vector3(q.x, _surf_raw(q.x, q.z), q.z)

func _tent_wake_at() -> Vector3:
	if tent_look == null:
		return tent_node.global_transform * Vector3(0, 1.0, TentLook.reach() * _camp().tent_size + 1.0)
	return tent_node.global_transform * (Vector3(0, TentLook.FLOOR, 0.3) * _camp().tent_size) + Vector3(0, 1.0, 0)

# ───── МИР ВОКРУГ ─────

func _indoors(p: Vector3) -> bool:
	return super(p) or _tent_in(p)

func _tent_floor(p: Vector3) -> float:
	if tent_look == null or not _tent_in(p):
		return -INF
	var t := tent_node.global_transform
	var n := t.basis.y
	return t.origin.y + TentLook.FLOOR * _camp().tent_size - (n.x * (p.x - t.origin.x) + n.z * (p.z - t.origin.z)) / n.y

func _surf_h(p: Vector3) -> float:
	return super(p) if tent_look == null else maxf(super(p), _tent_floor(p))

func _bird_ground(p: Vector3) -> Vector3:
	var g := super(p)
	if tent_look != null:
		g.y = maxf(g.y, _tent_floor(p))
	return g

# друзья заходят через вход, а не сквозь стенки
func _fr_can(p: Vector3) -> bool:
	if not super(p):
		return false
	if tent_node == null or not _tent_in(p, 0.35):
		return true
	var l := _tent_inv * p
	return tent_look != null and (TentLook.apothem(l) < TentLook.reach() - 0.35 or (absf(l.x) < TentLook.DOOR - 0.15 and l.z > 0.0))

func _spawn_enemy(pos: Vector3, kind: String, lvl := 0) -> Dictionary:
	return super(_tent_out(pos) if _tent_in(pos, 0.3) else pos, kind, lvl)

# трава под полом и у входа
func _lit_grass() -> void:
	if _lit_grass0 == null or tent_at.is_empty() or not is_instance_valid(tent_node):
		super()
		return
	var was := _lit_grass0
	_lit_grass0 = was.duplicate() as Image
	var r := (TentLook.reach() + 0.1) * _camp().tent_size
	var c := _tent_pos()
	var door := c + tent_node.global_basis.z * (r + 0.6)
	for y in range(int((c.z - r * 1.1) / HM_RES), int((c.z + r * 1.1) / HM_RES) + 2):
		for x in range(int((c.x - r * 1.1) / HM_RES), int((c.x + r * 1.1) / HM_RES) + 2):
			if x >= 0 and y >= 0 and x < was.get_width() and y < was.get_height() and _tent_in(Vector3(float(x) * HM_RES, c.y, float(y) * HM_RES), 0.15):
				_lit_grass0.set_pixel(x, y, Color.WHITE)
	_lit_press(_lit_grass0, Vector2(door.x, door.z), 0.8)
	super()
	_lit_grass0 = was

# ───── СВЕТ И КАМЕРА ─────

func _tent_view() -> Array:
	var cd := _camp()
	return [cd.tent_on, cd.tent_scene, cd.tent_shape, cd.tent_size, cd.tent_color, cd.tent_color2, cd.tent_glow_color, cd.tent_glow, cd.bed_color, cd.lamp_color, cd.lamp > 0.0]

func _night_tick(delta: float) -> void:
	super(delta)
	if tent_at.is_empty():
		return
	_tent_check -= delta
	if _tent_check <= 0.0:   # крутят вид в пульте — палатка меняется сразу
		_tent_check = 0.4
		if _tent_view() != _tent_key_was and is_instance_valid(world_root) and surface:
			var at := tent_at
			_tent_remove()
			tent_at = at
			_tent_key_was = _tent_view()
			if _camp().tent_on:
				_tent_show()
	var on := _camp().lamp if surface and _is_night() else 0.0
	if is_instance_valid(_tent_lamp):
		_tent_lamp.light_energy = on * (1.3 + 0.06 * sin(_t * 7.0))
	if tent_look != null:
		tent_look.light(on * 0.8)

func _tent_inside() -> bool:
	if tent_look == null or not surface or player == null or not _tent_in(player.global_position, -0.1):
		return false
	var l := _tent_inv * player.global_position
	return l.y < TentLook.roof(l) + 0.1   # выше — стоит на скате, а не под ним

func _house_through() -> Array[RID]:
	var out := super()
	if _camp().tent_open and _tent_inside():
		out.append((tent_node as StaticBody3D).get_rid())
	return out

# герой внутри: стенки между ним и камерой не рисуются, тень от них остаётся
func _crown_tick(delta: float) -> void:
	super(delta)
	if tent_look == null or not is_instance_valid(tent_look):
		return
	var on := _camp().tent_open and tp_on and _tent_inside()
	var eye := _tent_inv * cam.global_position
	var out := on and (TentLook.apothem(eye) > TentLook.reach() * 0.75 or eye.y > TentLook.high() * 0.8)
	for i in tent_look.petals.size():
		_dom_veil(tent_look.petals[i], 1 if out and eye.dot(TentLook.side(i, tent_look.petals.size())) > -0.35 * TentLook.reach() else 0)
	_dom_veil(tent_look.head, 1 if out and eye.y > 1.6 else 0)
