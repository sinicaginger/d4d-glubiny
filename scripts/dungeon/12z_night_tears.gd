extends "res://scripts/dungeon/12z_night_turn.gd"
# ЛЕТАЮЩИЕ ГЛАЗА страшной ночи: младшие братья глаза в небе (12z1b_dread_eye.gd). Спускаются с его стороны и плывут над землёй закрытыми и СЛУШАЮТ.
# Услышала шаги — открывается tear_open секунд, поворачиваясь к герою. Успел победить её или уйти — тихо. Открылась — просыпаются остальные вокруг,
# слетаются, окружают и по одной бросаются. Потеряли героя — закрываются и плывут дальше.
# Это обычные враги (enemies) с пометкой e["tear"] = {st, look, …}: закрытая — dormant, открытая — aggro. В config/enemies их нет.
# Настройки — config/night_turn.tres (NightTurnDef, tear_*), вид — scripts/common/tear_eye.gd (TearEye). Приставка _tear_.

const TEAR_SKY := 26.0             # с такой высоты падает новая, м
const TEAR_FAR := 75.0             # отстала дальше — её больше нет
const TEAR_WHITE := Color(0.66, 0.62, 0.66)   # про запас: цвета большого глаза, пока его нет
const TEAR_IRIS := Color(1.0, 0.5, 0.22)
const TEAR_RIM := Color(0.62, 0.03, 0.04)

var _tear_wait := 0.0              # через сколько секунд упадёт следующая
var _tear_next := 0.0              # раньше этого мига никто не бросится
var _tear_n := 0                   # сколько их сейчас
var _tear_dirty := false           # в пульте крутят вид или числа

# цвета — на всех сразу
func _tear_paint() -> void:
	var dd := _dreadd()
	var c := func(nm: String, own: Color) -> Color: return dd.get(nm) if nm in dd else own
	TearEye.paint(_ntd(), c.call("eye_white", TEAR_WHITE), c.call("eye_color", TEAR_IRIS), c.call("eye_rim", TEAR_RIM))

# ───── КАЖДЫЙ КАДР ─────

func _update_enemies(delta: float) -> void:
	_tear_tick(delta)
	super(delta)

func _tear_tick(delta: float) -> void:
	if player == null or not surface:
		return
	var k := _nt_k() if _ntd().tears else 0.0
	if k <= 0.0 and _tear_n == 0:
		return
	_tear_wait -= delta
	if k >= 0.5 and _tear_wait <= 0.0:
		_tear_wait = 0.5      # первые спускаются один за другим
		_tear_more(1, Vector2(16.0, 40.0), TEAR_SKY)
	_tear_all(delta, k)

func _tear_all(delta: float, k: float) -> void:
	var pp := player.global_position
	_tear_n = 0
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if not e.has("tear") or float(e["hp"]) <= 0.0:
			continue
		var p := (e["node"] as Node3D).global_position
		if k <= 0.0 or _dread_here(p) < 0.15 or p.distance_to(pp) > TEAR_FAR:
			_nt_puff(e["node"])
			_nt_drop(i)
			continue
		_tear_n += 1
		_tear_live(e, pp, delta)

# n штук за раз на таком расстоянии; from — на сколько метров выше своего места появляется. Лишние уходят
func _tear_more(n: int, dist: Vector2, from: float) -> void:
	var d := _ntd()
	var have := 0
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].has("tear") and not enemies[i].has("nr"):   # защитники корня — сверх счёта
			have += 1
			if have > d.tear_count:
				_nt_puff(enemies[i]["node"])
				_nt_drop(i)
	for j in mini(n, d.tear_count - have):
		var p := _tear_spot(dist)
		if p != Vector3.INF and _dread_here(p) >= 0.5:
			_tear_make(p, from)

# спускаются с той стороны, где большой глаз
func _tear_spot(dist: Vector2) -> Vector3:
	var eye: Array = call("_dread_eye") if has_method("_dread_eye") else []
	var best := Vector3.INF
	var top := -INF
	for t in (3 if eye.size() > 1 and float(eye[1]) > 0.0 else 1):
		var p := _nt_spot(dist)
		if p == Vector3.INF:
			break
		var v := (p - player.global_position).normalized().dot(eye[0]) if eye.size() > 1 else 0.0
		if v > top:
			top = v
			best = p
	return best

func _tear_make(p: Vector3, from: float) -> Dictionary:
	var d := _ntd()
	var ed := EnemyDef.new()      # враг на одну ночь: в списках врагов его нет
	ed.id = "tear"
	ed.title = d.tear_name
	ed.ai = "swarm"
	ed.hp = d.tear_hp
	ed.damage = d.tear_damage
	ed.xp = 5
	ed.gold = 0
	ed.reach = 1.2
	ed.windup = 0.6
	ed.speed = d.tear_speed
	ed.sight = d.tear_hear * 1.3
	ed.flying = true
	ed.model3d = 0
	Game.enemy_defs[ed.id] = ed
	var keep_fl := floor_level
	floor_level = mini(_land_level(_cell_of(p)), _wild_cap(p))
	var e := _spawn_enemy(p, ed.id)
	floor_level = keep_fl
	Game.enemy_defs.erase(ed.id)
	if e.is_empty():
		return e
	var root: Node3D = e["node"]
	var spr: Sprite3D = e["spr"]
	spr.material_override = _mob3d_hide_mat()
	spr.layers = 0
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.set_meta("no_vs", true)
	var sh := root.get_node_or_null("Shadow") as Node3D
	if sh != null:
		sh.visible = false
		e["shadow"] = null
	_tear_paint()
	var look := TearEye.new()
	root.add_child(look)
	look.rotation.y = randf() * TAU
	e["ai"] = "tear"
	e["flying"] = true
	e["base_color"] = d.tear_lid.lightened(0.12)
	e["dormant"] = true
	e["sleeper"] = true      # шум боя рядом тоже будит: _noise_at → _wake
	e["leash"] = maxf(d.tear_gather, d.tear_hear * 2.0) + 8.0
	e["charge_v"] = 9.0
	e["poise"] = 0.0
	e["tear"] = {"st": "drift", "look": look, "open": 0.0, "h": randf_range(0.75, 1.3), "way": randf() * TAU, "turn": 0.0, "lost": 0.0, "wait": 0.0, "think": randf() * 0.3, "prev": p, "v": 0.0, "side": -1.0 if randf() < 0.5 else 1.0}
	e["y"] = d.tear_height * float(e["tear"]["h"]) + from
	_tear_size(e)
	root.position.y = float(e["gy"]) + float(e["y"])
	return e

func _tear_size(e: Dictionary) -> void:
	var d := _ntd()
	var look: TearEye = e["tear"]["look"]
	look.scale = Vector3.ONE * d.tear_size * 0.46      # веки чуть толще самого глаза
	look.position.y = d.tear_size * 0.5
	e["h"] = d.tear_size
	e["rad"] = clampf(d.tear_size * 0.5, 0.3, 0.9)

# ───── ОДИН ГЛАЗ ─────

func _tear_blind() -> bool:
	return _nt_safe or timed.has("invis") or CFG.test_on and CFG.god_unseen

func _tear_live(e: Dictionary, pp: Vector3, delta: float) -> void:
	var d := _ntd()
	var t: Dictionary = e["tear"]
	var root: Node3D = e["node"]
	var p := root.global_position
	var st := String(t["st"])
	var far := Vector2(p.x - pp.x, p.z - pp.z).length()
	var high := d.tear_height * float(t["h"]) + sin(_t * 0.9 + float(e["ph"])) * 0.18
	var act := String(e["state"])
	var dive := act == "windup" or act == "charge"
	t["think"] = float(t["think"]) - delta
	var think := float(t["think"]) <= 0.0
	if think:
		t["think"] = 0.2
	match st:
		"drift":
			t["open"] = move_toward(float(t["open"]), 0.0, delta * 1.5)
			t["turn"] = clampf(float(t["turn"]) + randf_range(-1.0, 1.0) * delta, -0.35, 0.35)
			t["way"] = float(t["way"]) + float(t["turn"]) * delta
			if far > 20.0:   # не теряется: сносит обратно к герою
				t["way"] = lerp_angle(float(t["way"]), atan2(pp.x - p.x, pp.z - p.z), delta * 0.5)
			if think:   # куда можно, проверяет раз в think, а плывёт каждый кадр
				var mv := Vector3(sin(t["way"]), 0.0, cos(t["way"])) * 0.55
				var q := _emove(e, p, mv * 0.5) - p
				t["go"] = Vector3(q.x, 0.0, q.z) * 2.0
				if Vector2(q.x, q.z).length() < 0.1:
					t["way"] = float(t["way"]) + 0.5
			p += t.get("go", Vector3.ZERO) * delta
			var down := float(e["y"]) < high + 3.0
			if float(t["wait"]) > 0.0:   # разбудили остальные: у каждой своя заминка
				t["wait"] = float(t["wait"]) - delta
				if float(t["wait"]) <= 0.0 and not _tear_blind():
					t["st"] = "peek"
					t["fast"] = true
			elif think and down and far < _tear_ears() and not _tear_blind() and _los(p + Vector3(0, 0.4, 0), pp):
				t["st"] = "peek"
				t["fast"] = false
				Audio.play_of("enemy_alert", "tear", p, -9.0, 1.7)
		"peek":
			t["open"] = minf(1.0, float(t["open"]) + delta / maxf(0.1, 0.5 if t.get("fast", false) else d.tear_open))
			if _tear_blind():
				t["st"] = "drift"
			elif float(t["open"]) >= 1.0:
				if t.get("fast", false) or far < d.tear_hear * 1.6 and _los(p + Vector3(0, 0.4, 0), pp):
					_tear_wide(e)
				else:
					t["st"] = "drift"
		"open":
			t["open"] = minf(1.0, float(t["open"]) + delta * 5.0)
			high *= 0.85
			if dive:
				high = 0.3
			if _nt_safe and bool(e["aggro"]):
				_nt_lose(e)
			t["lost"] = 0.0 if bool(e["aggro"]) else float(t["lost"]) + delta
			if float(t["lost"]) > 2.5:
				t["st"] = "drift"
				t["lost"] = 0.0
				e["dormant"] = true
				e["token"] = false
				e["state"] = "idle"
	# высота: новая падает быстро и у земли замирает
	var y := float(e["y"])
	e["y"] = move_toward(y, high, delta * (clampf(absf(y - high) * 0.9, 0.5, 11.0) if not dive else 5.0))
	if far > 26.0 or bool(e["dormant"]):   # далёких и спящих общий код с места не двигает
		e["gy"] = lerpf(float(e["gy"]), _walk_h(p), minf(1.0, delta * 3.0))
		root.global_position = Vector3(p.x, float(e["gy"]) + float(e["y"]), p.z)
	var was: Vector3 = t["prev"]
	t["prev"] = p
	t["v"] = lerpf(float(t["v"]), minf(Vector2(p.x - was.x, p.z - was.z).length() / maxf(delta, 0.001), 12.0), minf(1.0, delta * 8.0))
	var look: TearEye = t["look"]
	var to := pp + Vector3(0, 0.3, 0) - root.global_position - Vector3(0, float(e["h"]) * 0.5, 0)
	var see := st != "drift"
	var yaw := atan2(-to.x, -to.z) if see else float(t["way"]) + PI
	look.rotation.y = lerp_angle(look.rotation.y, yaw, minf(1.0, delta * (7.0 if see else 1.2)))
	var tip := clampf(atan2(to.y, maxf(1.0, Vector2(to.x, to.z).length())), -0.6, 0.6) if see else 0.0
	look.rotation.x = lerpf(look.rotation.x, tip + (0.35 if act == "windup" else -0.3 if act == "charge" else 0.0), minf(1.0, delta * 8.0))
	look.rotation.z = sin(_t * 0.7 + float(e["ph"])) * 0.07
	var md := (e["spr"] as Sprite3D).modulate
	look.flash(clampf((md.get_luminance() - (e["base_mod"] as Color).get_luminance()) * 1.3, 0.0, 1.0) if act == "windup" or float(e.get("squash_t", 0.0)) > 0.0 else 0.0)
	look.step(delta, float(t["open"]), float(t["v"]), dive)

# с какого расстояния спящая слышит героя сейчас
func _tear_ears() -> float:
	var n := _hero_noise()
	return _ntd().tear_hear * clampf(n / 1.2, 0.0, 1.5) if not sneaking or n > 1.0 else 0.0

# распахнулась: зовёт остальных
func _tear_wide(e: Dictionary) -> void:
	var t: Dictionary = e["tear"]
	var p := (e["node"] as Node3D).global_position
	t["st"] = "open"
	t["lost"] = 0.0
	e["dormant"] = false
	e["aggro"] = true
	e["cd"] = randf_range(1.2, 2.4)
	e["home"] = p
	if not t.get("fast", false):
		Audio.play_of("enemy_alert", "tear", p, -2.0, 0.7)
	var r := _ntd().tear_gather
	for o: Dictionary in enemies:
		if o.has("tear") and String(o["tear"]["st"]) == "drift" and float(o["tear"]["wait"]) <= 0.0:
			var far := (o["node"] as Node3D).global_position.distance_to(p)
			if far < r:
				o["tear"]["wait"] = 0.25 + far / 22.0 + randf() * 0.4

func _wake(e: Dictionary) -> void:
	if not e.has("tear"):
		super(e)
		return
	var t: Dictionary = e["tear"]
	if float(e["hp"]) < float(e["max_hp"]):
		_tear_wide(e)
	elif String(t["st"]) == "drift" and not _tear_blind():
		t["st"] = "peek"
		t["fast"] = false

# ───── ОТКРЫТЫЕ: окружают и смотрят, по одной бросаются ─────

func _enemy_ai(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float, delta: float) -> void:
	if not e.has("tear") or String(e["state"]) in ["windup", "charge", "recover"]:
		var was := knock
		super(e, en, pos, dir, dist, delta)
		if e.has("tear") and String(e["state"]) == "charge":
			knock = was + (knock - was) * 0.4      # маленькая: далеко не отбрасывает
		return
	var d := _ntd()
	var t: Dictionary = e["tear"]
	e["face"] = dir
	e["token"] = false
	e["state"] = "chase"
	var pp := player.global_position
	var a := float(e["slot"]) + _t * 0.3
	var want := pp + Vector3(cos(a), 0.0, sin(a)) * d.tear_ring * (0.85 + 0.15 * float(t["h"]))
	var mv := Vector3(want.x - pos.x, 0.0, want.z - pos.z)
	var far := mv.length()
	if far > 0.05:
		pos = _emove(e, pos, mv / far * minf(float(e["speed"]) * clampf(far / 1.5, 0.25, 1.0) * delta, far))
		en.global_position = Vector3(pos.x, en.global_position.y, pos.z)
	if _nt_green(pp) != Vector2.ZERO:   # герой там, где трава живая: висят у края и смотрят
		return
	if float(e["cd"]) <= 0.0 and _t >= _tear_next and dist < d.tear_ring + 2.5 and _attackers() < maxi(1, CFG.max_attackers) \
			and not enemies.any(func(o: Dictionary) -> bool: return o.has("tear") and String(o["state"]) in ["windup", "charge"]) and _los(pos + Vector3(0, 0.5, 0), pp):
		e["state"] = "windup"
		e["tt"] = float(e["windup"]) * CFG.enemy_windup_mult
		e["pending_charge"] = true
		e["cd"] = randf_range(3.5, 6.0)
		_tear_next = _t + 2.8

# ───── ПРАВИЛА НОЧИ — КАК У ТВАРЕЙ ─────

func _nt_can(e: Dictionary) -> bool:
	return not e.has("tear") and super(e)

func _nt_again() -> void:
	super()
	_tear_again()

func _night_seen_k(e: Dictionary) -> float:
	if e.has("tear"):
		return 0.0 if _nt_safe else 1.0
	return super(e)

func _alert(e: Dictionary) -> void:
	if e.has("tear") and _nt_safe:
		return
	super(e)

func _emove(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	return super(e, pos, _nt_step(e, pos, mv) if e.has("tear") else mv)

func _tame_ok(e: Dictionary) -> bool:
	return not e.has("tear") and super(e)

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	if e.has("tear"):
		_tear_wait = _ntd().tear_every
		var look: TearEye = e["tear"]["look"]
		if Vanish.on():
			Vanish.melt(look, 0.7)
		else:
			look.create_tween().tween_property(look, "scale", Vector3.ONE * 0.05, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	super(i)

# ───── КРУТЯТ В ПУЛЬТЕ ─────

func _tear_again() -> void:
	_tear_dirty = false
	_tear_paint()
	for e: Dictionary in enemies:
		if e.has("tear") and float(e["hp"]) > 0.0:
			_tear_size(e)
			e["name"] = _ntd().tear_name

func _lab_look(path: String, nm: String, v: Variant) -> void:
	super(path, nm, v)
	if path == NT_FILE and nm in ["tear_lid", "tear_size", "tear_glow", "tear_name"] or nm in ["eye_white", "eye_color", "eye_rim"]:
		_tear_dirty = true
	elif path == NT_FILE and nm in ["tear_hp", "tear_damage", "tear_speed", "tear_hear"]:   # эти числа врагу дают при рождении: придут новые
		for i in range(enemies.size() - 1, -1, -1):
			if enemies[i].has("tear"):
				_nt_drop(i)

func _lab_look_tick(delta: float) -> void:
	super(delta)
	if player == null or not surface:
		return
	if _tear_dirty:
		_tear_again()
	var k := _nt_k() if _ntd().tears else 0.0
	if k <= 0.0 and _tear_n == 0:
		return
	if k >= 0.5:
		_tear_more(3, Vector2(8.0, 26.0), 0.0)
	for e: Dictionary in enemies:
		if e.has("tear") and bool(e["dormant"]) and float(e["y"]) < TEAR_SKY * 0.5:
			e["y"] = _ntd().tear_height * float(e["tear"]["h"])
	_tear_all(0.0, k)
	for e: Dictionary in enemies:
		if e.has("tear"):
			(e["tear"]["look"] as TearEye).step(delta, float(e["tear"]["open"]), 0.0)
