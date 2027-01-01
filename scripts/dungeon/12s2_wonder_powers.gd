extends "res://scripts/dungeon/12s_wonders.gd"
# ЧТО УМЕЮТ ЧУДЕСА. Каждое спрашивает _wd_pow("слово"): есть ли оно у героя и не спит ли. Слово — power() в файле чуда
# (scripts/config/wonders/), там же его числа. Клавиш новых нет: одни работают сами, другие лежат в колесе (13d_wheel.gd).

# ───── СВЕТЛЯЧОК В БАНКЕ: тянется к спрятанному ─────

var _ff: Node3D
var _ff_at := Vector3.INF       # что он чует
var _ff_t := 0.0
var _ff_ph := 0.0

func _ff_seek(d: WonderFirefly) -> Vector3:
	var pp := player.global_position
	var out := [Vector3.INF, d.reach]
	var near := func(p: Vector3) -> void:
		var v := p.distance_to(pp)
		if v < float(out[1]):
			out[0] = p
			out[1] = v
	if d.chests:
		for it: Dictionary in interacts:
			if String(it["kind"]) == "chest" and not bool(it["open"]):
				near.call(it["pos"])
	if d.finds and surface:
		for f: Dictionary in finds:
			if not bool(f["done"]) and (f["def"] as FindDef).kind in [0, 1, 2, 4, 7, 8, 9, 10]:
				near.call((f["pos"] as Vector3) + Vector3(0, 0.8, 0))
	if d.secrets:
		for id: String in _wd_put:
			near.call(_wd_put[id]["pos"])
		if not surface:
			for c: Vector2i in crack_nodes:
				near.call(_cc(c) + Vector3(0, _fh(c) + 1.0, 0))
	return out[0]

func _ff_tick(delta: float) -> void:
	var d := _wd_pow("firefly") as WonderFirefly
	if d == null or player_hp <= 0.0:
		if is_instance_valid(_ff):
			_ff.queue_free()
		_ff = null
		return
	if not is_instance_valid(_ff):
		_ff = Node3D.new()
		_ff.name = "Firefly"
		var h := MeshInstance3D.new()   # сияние
		var q := QuadMesh.new()
		q.size = Vector2(1.5, 1.5)
		var hm := StandardMaterial3D.new()
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		hm.billboard_keep_scale = true
		hm.albedo_texture = _glow_halo_tex()
		hm.albedo_color = d.color * 1.5
		q.material = hm
		h.mesh = q
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ff.add_child(h)
		var dot := MeshInstance3D.new()   # сам огонёк
		var ball := SphereMesh.new()
		ball.radius = 0.035
		ball.height = 0.07
		ball.radial_segments = 8
		ball.rings = 4
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = d.color.lerp(Color.WHITE, 0.6) * 1.8
		ball.material = m
		dot.mesh = ball
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ff.add_child(dot)
		var l := OmniLight3D.new()
		l.light_color = d.color
		l.omni_range = 6.0
		_ff.add_child(l)
		world_root.add_child(_ff)
		_ff.global_position = player.global_position + Vector3(0, 1, 0)
		_ff_t = 0.0
	_ff_t -= delta
	if _ff_t <= 0.0:
		_ff_t = 1.0
		_ff_at = _ff_seek(d)
	var pp := player.global_position
	var up := 1.5 if driving else 0.75
	var far := _ff_at.distance_to(pp) if _ff_at != Vector3.INF else INF
	var k := clampf(1.0 - far / d.reach, 0.0, 1.0) if far < INF else 0.0
	_ff_ph += delta * lerpf(1.2, 9.0, k * k)
	var to: Vector3
	if far == INF:   # рядом ничего: лениво кружит у плеча
		to = pp + Vector3(cos(_ff_ph * 0.8) * 0.7, up + sin(_ff_ph * 1.7) * 0.12, sin(_ff_ph * 0.8) * 0.7)
	elif far < 5.0:   # вот оно
		to = _ff_at + Vector3(cos(_ff_ph) * 0.35, 0.7 + sin(_ff_ph * 0.7) * 0.15, sin(_ff_ph) * 0.35)
	else:
		var v := (_ff_at - pp) / far
		to = pp + v * ((2.6 if driving else 1.0) + 0.5 * k) + Vector3(0, up + sin(_ff_ph) * 0.1, 0)
	if _ff.global_position.distance_to(pp) > 25.0:
		_ff.global_position = pp + Vector3(0, up, 0)
	_ff.global_position = _ff.global_position.lerp(to, 1.0 - exp(-delta * (14.0 if driving else 5.0)))
	var glow := lerpf(0.35, 1.0, k) * (0.85 + 0.15 * sin(_ff_ph * 2.0))
	_ff.scale = Vector3.ONE * lerpf(0.6, 1.5, k * k)
	(_ff.get_child(2) as OmniLight3D).light_energy = d.light * glow * lerpf(0.3, 1.0, k)

# ───── КОЛОКОЛЬЧИК: сбегаются все друзья ─────

var bell_t := 0.0

func _bell_guests() -> Array:
	return cr_book.keys().filter(func(id: String) -> bool: return int((cr_book[id] as Dictionary).get("n", 0)) > 0 and not cr_team.slice(0, _crd().team).has(id) and _cr_def(id) != null)

func _fr_ids() -> Array:
	var out := super()
	var d := _wd_pow("bell") as WonderBell if bell_t > 0.0 and cr_trial == null else null
	if d != null:
		out.append_array(_bell_guests().slice(0, maxi(0, mini(d.most, FR_TRIAL_MAX) - out.size())))
	return out

func _bell_ring() -> void:
	var d := _wd_pow("bell") as WonderBell
	if d == null:
		return
	var p := player.global_position + Vector3(0, 0.6, 0)
	if bell_t > 0.0:
		bell_t = 0.0
		_bell(p, RIDDLE_NOTES[2], -4.0)
		_say("Гости разбежались по своим делам", 2.0, d.color)
		return
	for i in 3:
		get_tree().create_timer(0.22 * float(i)).timeout.connect(func() -> void: _bell(p, RIDDLE_NOTES[[4, 6, 8][i]]))
	var n := _bell_guests().size()
	if n == 0:
		_say("Звон ушёл далеко, но все, с кем ты дружишь, и так рядом", 3.0, d.color)
		return
	bell_t = d.minutes * 60.0
	_say("Услышали! Бегут", 2.0, d.color)

# ───── САПОГИ ВОДОМЕРКИ: бегом по воде ─────

var water_run := false
var _wr_t := 0.0

func _water_run(pc: Vector2i, _pool: bool, pn: String, lvl: float, wish: Vector3) -> bool:
	var ice := _ask_ice_on()      # Снежень проложил ледяную дорогу (12n4h_friend_ask.gd): и стоять можно, и сапоги не нужны
	if not ice and (not Input.is_physical_key_pressed(KEY_SHIFT) or wish.length() < 0.1 or stamina <= 1.0 or winded):
		return false
	if not _inb(pc.x, pc.y) or pool_map.is_empty() or pool_map[_idx(pc.x, pc.y)] != 1 or not (pn == "вода" or pn == "чернила"):
		return false
	if riding or driving or climbing or get("wall_on") or rope_on or board_on or not ice and (blocking or _wd_pow("striders") == null):
		return false
	var feet := player.global_position.y - 0.9
	if feet > lvl + 0.25 or feet < lvl - 2.5 or vel_y > 1.0 and feet > lvl - 0.1:
		return false
	# у берега дно выше воды: там просто бежит
	return (_surf_raw(player.global_position.x, player.global_position.z) if surface else _fh(pc)) < lvl - 0.15

func _water_run_k() -> float:
	return 1.0 if _ask_ice_on() else (_wd_pow("striders") as WonderStriders).speed

func _water_run_cost() -> float:
	return 0.0 if _ask_ice_on() else (_wd_pow("striders") as WonderStriders).cost

# вместо обычного шага; false — оттолкнулся и прыгнул, дальше считает обычный код
func _water_run_move(hv: Vector3, pc: Vector2i) -> bool:
	var ty := float(liquid_lvl[pc]) + 0.93
	var y := player.global_position.y
	_cloak_n = 0
	fall_peak = y
	if jump_buf > 0.0 and (_ask_ice_on() or (_wd_pow("striders") as WonderStriders).jump) and y > ty - 0.3:
		jump_buf = 0.0
		coyote = 0.0
		vel_y = CFG.jump_velocity
		stamina = maxf(0.0, stamina - CFG.jump_cost)
		water_run = false
		Audio.play("jump", player.global_position)
		return false
	vel_y = clampf((ty - y) * 9.0, -6.0, 5.0)
	player.velocity = Vector3(hv.x, vel_y, hv.z)
	player.move_and_slide()
	set("_was_water", true)
	was_floor = true
	_wr_t -= get_physics_process_delta_time()
	if _wr_t <= 0.0 and not _ask_ice_on():
		_wr_t = 0.16
		_burst(Vector3(player.global_position.x, ty - 0.9, player.global_position.z), Color(0.8, 0.95, 1.0), 5, 1.8)
		if int(_t * 6.0) % 2 == 0:
			Audio.play("swim", player.global_position, -9.0)
	return true

# ───── ОБЛАЧНЫЙ ПЛАЩ: ещё один прыжок в воздухе ─────

var _cloak_n := 0

func _cloak_jump() -> bool:
	var d := _wd_pow("cloak") as WonderCloak
	if d == null or _cloak_n >= d.jumps or (CFG.jump_needs_stamina and stamina < CFG.jump_cost):
		return false
	_cloak_n += 1
	jump_buf = 0.0
	vel_y = CFG.jump_velocity * sqrt(d.high)
	stamina = maxf(0.0, stamina - CFG.jump_cost)
	fall_peak = player.global_position.y
	for i in 6:   # облачко под ногами
		var a := TAU * float(i) / 6.0
		_burst(player.global_position + Vector3(cos(a) * 0.45, -0.95, sin(a) * 0.45), Color(0.95, 0.98, 1.0), 4, 1.3)
	Audio.play("flap", player.global_position)
	return true

# ───── ПРЫГУЧИЙ ГРИБ ─────

var shrooms: Array[Dictionary] = []   # {node, pos, high, cd}
var _soft_y := INF                    # подброшен отсюда: падение считается от этой высоты
var _car_soft := false                # машина в прыжке: приземление не удар

func _shroom_throw() -> void:
	var d := _wd_pow("mushroom") as WonderMushroom
	if d == null or player_hp <= 0.0:
		return
	var eye := _eye()
	var dir := _aim_dir()
	if driving:   # перед машиной, с запасом на ход
		eye = car.global_position + Vector3(0, 1.5, 0)
		dir = (-car.global_basis.z + Vector3(0, -0.12, 0)).normalized()
	var skip: Array[RID] = [player.get_rid()]
	if driving:
		skip.append(car.get_rid())
	var ray := func(a: Vector3, b: Vector3) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(a, b)
		q.exclude = skip
		return player.get_world_3d().direct_space_state.intersect_ray(q)
	var hit: Dictionary = ray.call(eye, eye + dir * d.far)
	var p: Vector3 = hit["position"] + (hit["normal"] as Vector3) * 0.6 if not hit.is_empty() else eye + dir * d.far
	var low: Dictionary = ray.call(p + Vector3(0, 0.3, 0), p - Vector3(0, 80.0, 0))
	if not low.is_empty():
		p = low["position"]
	else:
		p = _ground(p)
	var c := _cell_of(p)
	if _in_water(c) and p.y < float(liquid_lvl.get(c, -INF)) - 0.4 or _inb(c.x, c.y) and pool_map.size() > 0 and pool_map[_idx(c.x, c.y)] == 1 and _pool_hurts(c):
		_say("Там ему не прирасти", 1.5)
		return
	while shrooms.size() >= d.most:
		_shroom_gone(shrooms.pop_front())
	var root := Node3D.new()
	world_root.add_child(root)
	root.global_position = p
	var body := IconVox.body(IconVox.icon([d.icon], {}, _wd_pic(d.icon)))
	if body != null:
		root.add_child(VoxThing.make(body, Vector3(d.size * 2.0, 99.0, d.size * 2.0), true, _vs_material(true)))
	var s := {"node": root, "pos": p, "high": d.size * 0.85, "cd": 0.0}
	shrooms.append(s)
	# летит из руки, падает и вырастает
	var from := eye
	root.scale = Vector3.ONE * 0.15
	var tw := root.create_tween()
	var time := clampf(from.distance_to(p) / 26.0, 0.15, 0.9)
	s["cd"] = time + 0.2
	tw.tween_method(func(k: float) -> void: root.global_position = from.lerp(p, k) + Vector3(0, sin(k * PI) * time * 2.5, 0), 0.0, 1.0, time)
	tw.tween_callback(func() -> void:
		Audio.play("land", p)
		_burst(p + Vector3(0, 0.3, 0), d.color, 12, 3.0))
	tw.tween_property(root, "scale", Vector3(1.0, 0.56, 1.0), 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Audio.play("rope_throw", player.global_position)

func _shroom_gone(s: Dictionary) -> void:
	if is_instance_valid(s["node"]):
		_burst((s["node"] as Node3D).global_position + Vector3(0, 0.5, 0), Color(1.0, 0.75, 0.8), 14, 3.0)
		(s["node"] as Node).queue_free()

func _shroom_squash(s: Dictionary) -> void:
	var n := s["node"] as Node3D
	var tw := n.create_tween()
	n.scale = Vector3(1.2, 0.22, 1.2)
	tw.tween_property(n, "scale", Vector3(1.0, 0.56, 1.0), 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Audio.play("flap", s["pos"])
	_burst((s["pos"] as Vector3) + Vector3(0, 0.9, 0), Color(1.0, 0.8, 0.85), 10, 3.5)

func _shroom_tick(delta: float) -> void:
	var d := _wd_pow("mushroom") as WonderMushroom
	for i in range(shrooms.size() - 1, -1, -1):
		var s := shrooms[i]
		if not is_instance_valid(s["node"]):
			shrooms.remove_at(i)
			continue
		if d == null:
			_shroom_gone(s)
			shrooms.remove_at(i)
			continue
		s["cd"] = maxf(0.0, float(s["cd"]) - delta)
		if float(s["cd"]) > 0.0:
			continue
		var at: Vector3 = s["pos"]
		if driving and is_instance_valid(car):
			var cp: Vector3 = car.global_position
			if Vector2(cp.x - at.x, cp.z - at.z).length() < d.size + 1.0 and absf(cp.y - at.y) < 2.5:
				car.hop(d.car_up)
				_car_soft = true
				s["cd"] = 0.7
				_shroom_squash(s)
			continue
		var p := player.global_position
		var feet := p.y - 0.9 - at.y
		if not riding and not rope_on and not climbing and vel_y < 1.0 and Vector2(p.x - at.x, p.z - at.z).length() < d.size * 0.85 and feet > -0.6 and feet < float(s["high"]) + maxf(0.15, -vel_y * delta * 1.5):
			vel_y = sqrt(2.0 * CFG.gravity * d.hero_up)
			jump_buf = 0.0
			coyote = 0.0
			_cloak_n = 0
			fall_peak = p.y
			_soft_y = p.y
			if board_on:
				board_v *= 1.05
			s["cd"] = 0.25
			_shroom_squash(s)
		for f: Dictionary in _fr:
			var lk := f["node"] as CreatureLook if is_instance_valid(f["node"]) else null
			if lk != null and lk.leap <= 0.0 and Vector2(lk.global_position.x - at.x, lk.global_position.z - at.z).length() < d.size + 0.3 and absf(lk.global_position.y - at.y) < 1.5:
				lk.leap_h = 3.0
				lk.leap = 1.0
				lk.cheer = 1.5
				_shroom_squash(s)
	# после броска вверх падение считается с той высоты, откуда подбросило
	if _soft_y < INF:
		if player.is_on_floor() and vel_y <= 0.0 or swimming or driving:
			_soft_y = INF
		else:
			fall_peak = minf(fall_peak, _soft_y)

# ───── ЛУННЫЕ РЕССОРЫ: прыжок на машине и мотоцикле ─────

var _spr_hold := 0.0
var _spr_cd := 0.0

func _car_drive(delta: float) -> void:
	var d := _wd_pow("springs") as WonderSprings
	_spr_cd = maxf(0.0, _spr_cd - delta)
	if Input.is_physical_key_pressed(KEY_SPACE):
		_spr_hold += delta
	else:
		if d != null and _spr_hold > 0.0 and _spr_hold <= d.tap and _spr_cd <= 0.0:
			_car_hop(d)
		_spr_hold = 0.0
	if _car_soft:   # приземлилась после прыжка: рессоры смягчили
		car.hit_dv = minf(car.hit_dv, 2.4)
		if car.on_ground > 0 and car.aloft <= 0.0:
			_car_soft = false
	super(delta)

func _car_hop(d: WonderSprings) -> void:
	if car.on_ground == 0 or car.sail != 0 or car.dead or car.down or car.global_basis.y.y < 0.4:
		return
	_spr_cd = d.rest
	_car_soft = true
	car.hop(d.moto_up if car.cnt == 2 else d.car_up)
	_bell(car.global_position, RIDDLE_NOTES[0] * 0.5, -8.0)   # пружина
	_burst(car.global_position + Vector3(0, 0.2, 0), Color(0.8, 0.76, 0.65), 14, 3.5)

# ───── ЗЕРКАЛЬЦЕ: домой и обратно ─────

var mirror_t := 0.0             # сколько ещё смотреть
var wd_back := Vector3.INF      # куда вернёт
var _mirror_up := false         # смотрели из пещеры: сначала наверх
var _mirror_hp := 0.0
var _mirror_at := Vector3.ZERO

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["wd_back"] = [wd_back.x, wd_back.y, wd_back.z] if wd_back != Vector3.INF else []

func _prog_load(h: Dictionary) -> void:
	super(h)
	var b: Array = h["wd_back"] if h.get("wd_back") is Array else []
	wd_back = Vector3(b[0], b[1], b[2]) if b.size() == 3 else Vector3.INF
	mirror_t = 0.0
	bell_t = 0.0

# куда ведёт зеркальце; своя кровать — в 12z9g_hearts.gd
func _mirror_door() -> Vector3:
	return Vector3.INF

func _mirror_home() -> bool:
	var door := _mirror_door()
	var at := door if door != Vector3.INF else _cc(village_cell)
	return surface and at.distance_to(Vector3(player.global_position.x, at.y, player.global_position.z)) < 45.0

func _mirror_text() -> String:
	var d := _wd_pow("mirror") as WonderMirror
	if not cargo.is_empty() and not d.with_cargo:
		return "С посылкой не пускает"
	return ("Обратно, на то же место" if wd_back != Vector3.INF else "Ты и так дома") if _mirror_home() else "Домой"

func _mirror_use() -> void:
	var d := _wd_pow("mirror") as WonderMirror
	if d == null or not world_on:
		return
	if not cargo.is_empty() and not d.with_cargo:
		_say(d.text_cargo, 3.0, d.color)
		return
	if _mirror_home() and wd_back == Vector3.INF:
		_say("В зеркальце та самая дверь, что перед тобой", 2.5, d.color)
		return
	mirror_t = maxf(0.05, d.wait)
	_mirror_hp = player_hp
	_mirror_at = player.global_position
	_bell(player.global_position, RIDDLE_NOTES[3], -6.0)

func _mirror_tick(delta: float) -> void:
	if _mirror_up and surface and scr == "play":
		_mirror_up = false
		_mirror_go()
	if mirror_t <= 0.0:
		return
	var d := _wd_pow("mirror") as WonderMirror
	if d == null or player_hp < _mirror_hp - 0.01 or player.global_position.distance_to(_mirror_at) > 1.0 or scr != "play":
		mirror_t = 0.0
		_say("Отражение задрожало и пропало", 2.0)
		return
	mirror_t -= delta
	var a := _t * 5.0
	_burst(player.global_position + Vector3(cos(a) * 0.9, 1.0 - mirror_t, sin(a) * 0.9), d.color, 1, 0.8)
	if mirror_t > 0.0:
		return
	if surface:
		_mirror_go()
	else:
		_mirror_up = true
		_back_to_surface()

func _mirror_go() -> void:
	var home := _mirror_home()
	var to := wd_back
	if home:
		if to == Vector3.INF:
			return
		wd_back = Vector3.INF
	else:
		wd_back = player.global_position
		var g := _cc(_travel_spots()[0]["gate"])
		to = Vector3(g.x, _surf_raw(g.x, g.z) + 1.0, g.z)
		if _mirror_door() != Vector3.INF:
			to = _mirror_door()
	player.global_position = to + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = to.y
	_surf_near_now(_cell_of(to))
	iframes = maxf(iframes, 1.5)
	call("_cave_fade_make")
	get("cave_fade").color = Color.WHITE
	_bell(to, RIDDLE_NOTES[7], -4.0)
	_hero_save()

# ───── КРАСНАЯ НИТЬ: брошенное возвращается ─────

func _thread_far() -> float:
	var d := _wd_pow("thread") as WonderThread
	return d.far if d != null else 120.0

func _thread_turn(f: Dictionary) -> bool:
	if _wd_pow("thread") == null:
		return false
	f["back"] = true
	f["hit"] = []
	_burst((f["node"] as Node3D).global_position, Color(1.0, 0.4, 0.4), 8, 3.0)
	return true

# true — в руке
func _thread_back(f: Dictionary, delta: float) -> bool:
	var d := _wd_pow("thread") as WonderThread
	var n := f["node"] as Node3D
	var hand := player.global_position + Vector3(0, 0.2, 0)
	var a := n.global_position
	var b := a.move_toward(hand, (d.speed if d != null else 30.0) * delta)
	(f["spin"] as Node3D).rotate_x(delta * 17.0)
	n.global_position = b
	if d != null and d.back_hit > 0.0:
		for e: Dictionary in enemies.duplicate():
			if not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0 or (f["hit"] as Array).any(func(x: Dictionary) -> bool: return is_same(x, e)):
				continue
			if _touch(a, b, e, 0.3, 0.2) != Vector3.INF:
				(f["hit"] as Array).append(e)
				_hit_enemy(e, float(f["dmg"]) * d.back_hit, hand - a, _phys().throw_push * 0.5, 0.0, String((f["item"] as Dictionary).get("ench", "")))
	if b.distance_to(hand) > 0.9:
		return false
	n.queue_free()
	var at := int(f.get("slot", 0))
	if at < inv.size() and (inv[at] as Dictionary).is_empty():
		inv[at] = f["item"]
	elif not _add_to_inv(f["item"]):
		_drop_item(player.global_position, f["item"], true)
	_recalc()
	Audio.play("pickup", player.global_position)
	return true

# сама нитка: от руки до оружия
func _thread_tick() -> void:
	if _flying.is_empty() or _wd_pow("thread") == null:
		return
	for f: Dictionary in _flying:
		if not is_instance_valid(f["node"]):
			continue
		var n := f["node"] as Node3D
		var ln := n.get_node_or_null("Line") as MeshInstance3D
		if ln == null:
			ln = MeshInstance3D.new()
			ln.name = "Line"
			ln.top_level = true
			var bx := BoxMesh.new()
			bx.size = Vector3(0.025, 0.025, 1.0)
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.9, 0.12, 0.16)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bx.material = m
			ln.mesh = bx
			ln.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(ln)
		var a := player.global_position + Vector3(0, 0.15, 0) + player.global_basis.x * 0.35
		var v := n.global_position - a
		if v.length() > 0.1:
			ln.global_transform = Transform3D(Basis.looking_at(v.normalized(), Vector3.UP if absf(v.normalized().y) < 0.99 else Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, v.length())), a + v * 0.5)

# ───── МАГНИТНАЯ КАТУШКА ─────

var _coil_t := 0.0

func _coil_tick(delta: float) -> void:
	_coil_t -= delta
	if _coil_t > 0.0 or scr != "play" or not surface or player_hp <= 0.0:
		return
	_coil_t = 0.2
	var d := _wd_pow("coil") as WonderCoil
	if d == null:
		return
	var r := d.car_reach if driving else d.reach
	var pp := player.global_position
	if d.plants:
		_near_things()
		var n := 0
		for it: Dictionary in _near_it.duplicate():
			if String(it["kind"]) != "plant" or bool(it.get("used", false)) or n >= 3:
				continue
			var v := (it["pos"] as Vector3) - pp
			if Vector2(v.x, v.z).length() > r or absf(v.y) > 4.0 or not _add_to_inv_check(_mat_item(String(it["mat"]), 1)):
				continue
			n += 1
			var was := it["node"] as Node3D if is_instance_valid(it["node"]) else null
			if was != null:
				var g := was.duplicate() as Node3D
				world_root.add_child(g)
				g.global_transform = was.global_transform
				_lit_fly(g, 0.0)
			_plant_take(it)
	if d.litter and _lit_def().enabled:
		var near := _lit_near(r)
		var room := _lit_count() < _lit_def().bag
		if near.any(func(e: Array) -> bool: return room and not _lit_kept(_lit_kind(e[1]["kind"]))):
			_lit_take(r)

# ───── КАЖДЫЙ ШАГ ─────

func _rope_tick(delta: float) -> void:
	super(delta)
	if bell_t > 0.0:
		bell_t -= delta
		if bell_t <= 0.0:
			_say("Гости разбежались по своим делам", 2.0)
	if swimming or climbing or rope_on or get("wall_on"):
		_cloak_n = 0
	_ff_tick(delta)
	_shroom_tick(delta)
	_mirror_tick(delta)
	_thread_tick()
	_coil_tick(delta)
