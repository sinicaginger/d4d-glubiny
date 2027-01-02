extends "res://scripts/dungeon/13g_juicy.gd"
# ГЛУБИНЫ · подземелье · СЛЕДЫ РЕДКИХ ЗВЕРЕЙ (config/tracks.tres, TracksDef): следы на траве → редкий зверь → его тайник.
# Зверь — обычная запись в cr_wild (12n_creatures.gd) с полем "trk": знакомятся с ним как со всеми, здесь только куда он идёт и чего боится.
# Одновременно живут одни следы (trk), в сохранение ничего не пишется.
# trk.mood: wait — зверя ещё нет, он в конце следов; eat — щиплет траву; lead — идёт к тайнику; bolt — убегает; dig — копает.

const TRK_FILE := "res://config/tracks.tres"
const TRK_MAX := 700          # отпечатков сразу; лишние пропадают с самых старых
const TRK_PX := 320           # карта примятой травы: точек на сторону
const TRK_SIDE := 96.0        # и метров
const TRK_SEE := 75.0         # зверь появляется, когда до него столько, м
const TRK_LOSE := 170.0       # ушли от следов дальше этого — они пропали
const TRK_COLD := 15.0        # за сколько секунд остывают
const TRK_SHAPES := {0: 0, 1: 1, 2: 4, 3: 2, 4: 4, 5: 4, 6: 3, 7: 0, 8: 2, 9: 2, 10: 3, 11: 5, 12: 5, 13: 4, 14: 4}   # облик (CreatureDef.form) → отпечаток (foot_print.gdshader)

var trk := {}                 # {def, rare, mood, den, way — куда идёт (точки), long — длина, s — сколько прошёл, c — запись зверя, bolts, watch, rest, hold}
var _trk_d: TracksDef
var _trk_md := ""
var _trk_left := 0.0          # сколько ещё пройти до следующих, м
var _trk_rest := 0.0
var _trk_at := Vector3.INF
var _trk_t := 0.0
var _trk_last: Array[String] = []
var _trk_list: Array = []     # отпечатки: [где, куда, какой, случайное, размер]
var _trk_mm: MultiMeshInstance3D
var _trk_fade := 0.0          # 1 — свежие, 0 — остыли
var _trk_img: Image
var _trk_tex: ImageTexture
var _trk_o := Vector2.INF     # угол карты травы
var _trk_dirty := false

func _trkd() -> TracksDef:
	if _trk_d == null:
		_trk_d = load(TRK_FILE) as TracksDef if ResourceLoader.exists(TRK_FILE) else TracksDef.new()
	return _trk_d

func _fx_list() -> Array:
	return super() + [["res://shaders/foot_print.gdshader", QuadMesh.new()]]

func _surf_car_spawn() -> void:
	super()
	_trk_forget()
	_trk_at = Vector3.INF
	_trk_left = _trkd().first
	_trk_rest = 0.0

# мир построен заново, узлы ушли вместе с ним
func _trk_forget() -> void:
	trk = {}
	_trk_list = []
	_trk_fade = 0.0
	if is_instance_valid(_trk_mm):
		_trk_mm.queue_free()
	_trk_mm = null
	_trk_press_off()

func _car_frame(delta: float) -> void:
	super(delta)
	if not surface and not trk.is_empty():
		_trk_forget()

func _cr_tick(delta: float) -> void:
	super(delta)
	_trk_tick(delta)

func _trk_tick(delta: float) -> void:
	var d := _trkd()
	var pp := player.global_position
	_trk_t -= delta
	var slow := _trk_t <= 0.0
	if slow:
		_trk_t = 0.5
		_trk_hot()
	var wheels := driving or riding
	if _trk_at != Vector3.INF:
		var m := Vector2(pp.x - _trk_at.x, pp.z - _trk_at.z).length()
		if m < 20.0 and not wheels:   # больше — это перенос, а не дорога
			_trk_left -= m
	_trk_at = pp
	_trk_rest -= delta
	if trk.is_empty():
		if _trk_fade > 0.0:
			_trk_fade = maxf(0.0, _trk_fade - delta / TRK_COLD)
			_trk_look()
			if _trk_fade <= 0.0:
				_trk_forget()
		elif slow and d.enabled and _trk_left <= 0.0 and _trk_rest <= 0.0 and not wheels and try_biome == null \
				and way_ev.is_empty() and (d.by_night or not _is_night()) and not _dread_hush() and _wev_free(pp):
			if not _trk_start(1):
				_trk_left = 2.0    # здесь негде — попробуем чуть дальше. По одной пробе: иначе рывок кадра
		return
	if not d.enabled or _dread_hush():
		_trk_end()
		return
	if not is_instance_valid(_trk_mm):
		_trk_forget()
		return
	if slow:
		_trk_far(pp)
		if trk.is_empty():
			return
	if String(trk["mood"]) == "wait" and pp.distance_to(trk["den"]) < TRK_SEE:
		_trk_come()
	_trk_look()

# ушли совсем далеко — следы пропали; рядом с первыми отпечатками — мысль о них
func _trk_far(pp: Vector3) -> void:
	var best := INF
	for q: Array in _trk_list:
		best = minf(best, (q[0] as Vector3).distance_squared_to(pp))
	if trk.has("c") and not _cr_alive(trk["c"]):
		trk.erase("c")       # превратился, убран — ищем его там же, где был
		trk["mood"] = "wait"
	var at: Vector3 = (trk["c"]["node"] as Node3D).position if trk.has("c") else trk["den"]
	best = minf(best, at.distance_squared_to(pp))
	if best > TRK_LOSE * TRK_LOSE:
		_trk_end()
	elif best < 64.0 and not trk.has("told"):
		trk["told"] = true
		if not _trkd().notes.is_empty():
			_say(_trkd().notes[randi() % _trkd().notes.size()], 4.0, Color(1.0, 0.95, 0.8))
		_mx_news["trail"] = _t

# ───── НАЧАЛО И КОНЕЦ ─────

# из пульта: проложить следы прямо сейчас
func _trk_trial() -> String:
	if not surface or player == null:
		return "Сначала выйди из пещеры."
	if not _trkd().enabled or not _crd().enabled:
		return "Следы или существа выключены: P → «Мир» → «Что есть в игре» → «Существа и друзья»."
	if _dread_hush():
		return "В страшную ночь следов нет. Они снова появятся утром."
	_trk_end()
	_trk_forget()
	_cr_root_make()
	return "Следы проложены. Закрой пульт: они начинаются впереди." if _trk_start() else "Вокруг нет простора для следов. Отойди на открытое место."

func _trk_start(tries := 12) -> bool:
	var d := _trkd()
	var pp := player.global_position
	var look := atan2(_look_flat().x, _look_flat().z)
	for n in tries:
		var a := look + randf_range(-0.5, 0.5) * (1.0 + 0.3 * float(n))
		var from := pp + Vector3(sin(a), 0, cos(a)) * randf_range(d.ahead.x, d.ahead.y)
		if not _trk_ok(from, from):
			continue
		# наискосок через дорогу героя: так их легче заметить
		var way := _trk_way(from, look + randf_range(0.3, 1.0) * (1.0 if randf() < 0.5 else -1.0), randf_range(d.length.x, d.length.y))
		if way.is_empty():
			continue
		var k := _trk_pick(_cell_of(way[-1]))
		if k == null:
			continue
		trk = {"def": k, "rare": _crd().rare and randf() < d.rare_coat, "den": way[-1], "bolts": 0, "watch": 0.0, "rest": 0.0, "hold": ""}
		_trk_go(way, "wait")
		_trk_last.append(k.id)
		if _trk_last.size() > 3:
			_trk_last.pop_front()
		_trk_list = []
		_trk_fade = 1.0
		_trk_make()
		while float(trk["s"]) < float(trk["long"]):
			_trk_step(0.1)
		return true
	return false

func _trk_lives(k: CreatureDef, c: Vector2i) -> bool:
	var b := _surf_biome_at(c)
	return b.climate == 0.0 if k.biomes.is_empty() else k.biomes.has(b)

func _trk_pick(c: Vector2i) -> CreatureDef:
	var w := _cr_when()
	var pool := _cr_all().filter(func(k: CreatureDef) -> bool: return k.often > 0.0 and _cr_time_ok(k, w) and _trk_lives(k, c))
	var fresh := pool.filter(func(k: CreatureDef) -> bool: return not _trk_last.has(k.id))
	if not fresh.is_empty():
		pool = fresh
	var sum := 0.0
	var ks: Array[float] = []
	for k: CreatureDef in pool:
		ks.append(1.0 if bool((cr_book.get(k.id, {}) as Dictionary).get("rare", false)) else _trkd().new_more)
		sum += ks[-1]
	var x := randf() * sum
	for i in pool.size():
		x -= ks[i]
		if x <= 0.0:
			return pool[i]
	return pool[-1] if not pool.is_empty() else null

# всё: следы остывают. Зверь, если он ещё здесь, дальше живёт сам
func _trk_end() -> void:
	if trk.is_empty():
		return
	_trk_free()
	if trk.has("c"):
		(trk["c"] as Dictionary).erase("trk")
		trk["c"]["home"] = (trk["c"]["node"] as Node3D).position if _cr_alive(trk["c"]) else Vector3.ZERO
		trk["c"]["do"] = 2
		trk["c"]["t"] = 2.0
	trk = {}
	_trk_left = randf_range(_trkd().every.x, _trkd().every.y)
	_trk_rest = _trkd().rest

# ───── ПУТЬ ─────

func _trk_ok(a: Vector3, b: Vector3) -> bool:
	var ha := _surf_raw(a.x, a.z)
	for t: float in [0.5, 1.0]:
		var q := a.lerp(b, t)
		if not _find_free(_cell_of(q)) or _in_rock(_bird_ground(q), 0.35):
			return false
	return absf(_surf_raw(b.x, b.z) - ha) < 1.1 and not _cr_home_near(_cell_of(b)) and not _glade_busy(b) and not _indoors(b)

# извилистый путь по свободной земле, точки через ~0.5 м. Пусто — не нашёлся
func _trk_way(from: Vector3, yaw: float, want: float) -> PackedVector3Array:
	for n in 6:
		var y0 := yaw + randf_range(-0.5, 0.5) * float(n)
		var at := from
		var head := y0
		var bend := 0.0
		var pts := PackedVector3Array([from])
		var gone := 0.0
		while gone < want:
			bend = clampf(bend + randf_range(-0.22, 0.22), -0.35, 0.35)
			var ok := false
			for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2]:
				var h := head + bend + turn
				if absf(h - y0) > 1.5:    # не кружит на месте
					continue
				var q := at + Vector3(sin(h), 0, cos(h)) * 2.5
				if _trk_ok(at, q):
					head = h
					at = q
					ok = true
					break
			if not ok:
				break
			pts.append(at)
			gone += 2.5
		if gone < want * 0.75 or _edge_near(at, 1.0):
			continue
		var out := PackedVector3Array()
		for i in pts.size() - 1:
			for j in 5:
				out.append(pts[i].cubic_interpolate(pts[i + 1], pts[maxi(0, i - 1)], pts[mini(pts.size() - 1, i + 2)], float(j) / 5.0))
		out.append(at)
		for i in out.size():
			out[i] = _bird_ground(out[i])
		return out
	return PackedVector3Array()

func _trk_go(way: PackedVector3Array, mood: String) -> void:
	var long := 0.0
	for i in way.size() - 1:
		long += Vector2(way[i + 1].x - way[i].x, way[i + 1].z - way[i].z).length()
	trk["way"] = way
	trk["long"] = long
	trk["s"] = 0.0
	trk["i"] = 0
	trk["in"] = 0.0
	trk["mark"] = 0.0
	trk["at"] = way[0]
	trk["yaw"] = atan2(way[0].x - way[1].x, way[0].z - way[1].z)
	trk["mood"] = mood
	trk["stop"] = randf_range(_trkd().stops.x, _trkd().stops.y)

# пройти m метров по пути, оставляя следы. true — пришёл
func _trk_step(m: float) -> bool:
	var way: PackedVector3Array = trk["way"]
	trk["s"] = float(trk["s"]) + m
	trk["in"] = float(trk["in"]) + m
	while int(trk["i"]) < way.size() - 1:
		var a := way[int(trk["i"])]
		var b := way[int(trk["i"]) + 1]
		var v := Vector2(b.x - a.x, b.z - a.z)
		if float(trk["in"]) < v.length():
			trk["at"] = a.lerp(b, float(trk["in"]) / maxf(0.01, v.length()))
			trk["yaw"] = atan2(-v.x, -v.y)
			break
		trk["in"] = float(trk["in"]) - v.length()
		trk["i"] = int(trk["i"]) + 1
	var size := _trk_size()
	var big := size * _trkd().print_size
	trk["mark"] = float(trk["mark"]) - m
	if float(trk["mark"]) <= 0.0:
		trk["mark"] = 0.42 * big
		trk["foot"] = -float(trk.get("foot", 1.0))
		var shape: int = TRK_SHAPES.get((trk["def"] as CreatureDef).form, 0)
		var one := shape in [4, 5]     # прыгает на одном месте: след в одну линию
		var side := Vector3(cos(float(trk["yaw"])), 0, -sin(float(trk["yaw"]))) * float(trk["foot"]) * (0.05 if one else 0.15) * big
		_trk_add((trk["at"] as Vector3) + side, float(trk["yaw"]) + randf_range(-0.15, 0.15), shape, (0.36 if one else 0.3) * big * randf_range(0.92, 1.08))
	if int(trk["i"]) >= way.size() - 1:
		trk["s"] = trk["long"]
		trk["at"] = way[-1]
		return true
	return false

func _trk_size() -> float:
	return sqrt(maxf(0.3, (trk["def"] as CreatureDef).size)) * sqrt(maxf(0.5, _crd().big) / 1.6)

# ───── ЗВЕРЬ ─────

func _trk_come() -> void:
	if not CreatureLook.warm(trk["def"], trk["rare"]):    # облик собирается по куску: без рывка кадра
		return
	var c := _cr_spawn_near((trk["def"] as CreatureDef).id, trk["den"], trk["rare"])
	if c.is_empty():
		_trk_end()
		return
	c["trk"] = true
	c["trust"] = 1          # подкрасться к нему уже было испытанием: догонялок и сидения рядом не ждёт
	c["counted"] = true
	trk["c"] = c
	trk["mood"] = "eat"

# от своего зверя не избавляются, когда сменилось время суток или до него далеко
func _cr_lands_tick(pp: Vector3) -> void:
	var mine := {}
	if trk.has("c"):
		for i in range(cr_wild.size() - 1, -1, -1):
			if is_same(cr_wild[i], trk["c"]):
				mine = cr_wild[i]
				cr_wild.remove_at(i)
	super(pp)
	if not mine.is_empty():
		cr_wild.append(mine)

func _cr_live(c: Dictionary, pp: Vector3, speed: float, delta: float) -> void:
	if c.has("trk_kind"):     # привёл к тайнику и героя больше не боится
		c["alert"] = 0.0
	if not c.has("trk") or trk.is_empty() or int(c["do"]) == 8:
		super(c, pp, speed, delta)
		return
	var d := _trkd()
	var lk: CreatureLook = c["node"]
	var to := Vector3(pp.x - lk.position.x, 0, pp.z - lk.position.z)
	var dist := to.length()
	match String(trk["mood"]):
		"eat":
			if int(c["do"]) == 6:    # сам не подходит
				c["do"] = 2
				c["t"] = 1.0
			super(c, pp, speed, delta)
			if trk.is_empty() or String(trk["mood"]) != "eat" or int(c["do"]) in [4, 5, 8] or not _cr_alive(c):
				return
			if dist < d.watch_far and float(c["alert"]) < 0.35 and cam.is_position_in_frustum(lk.position + Vector3(0, 0.4, 0)):
				if not trk.has("seen"):
					trk["seen"] = true
					_mx_news["trail_beast"] = _t
				trk["watch"] = float(trk["watch"]) + delta
				if float(trk["watch"]) > d.watch and not _trk_lead(c):
					trk["watch"] = d.watch - 4.0    # отсюда не пройти: попасётся и попробует ещё
					trk["stuck"] = int(trk.get("stuck", 0)) + 1
					if int(trk["stuck"]) > 2:       # никак: тайник прямо здесь
						trk["at"] = lk.position
						trk["mood"] = "dig"
						trk["dig"] = 0.0
						c["do"] = 3
		"lead":
			_trk_leading(c, to, dist, speed, delta)
		"bolt":
			lk.scared = 1.0
			if _trk_move(c, (c["def"] as CreatureDef).run, delta):
				_trk_ran(c)
		"dig":
			_trk_dig(c, delta)

# пошёл к тайнику
func _trk_lead(c: Dictionary) -> bool:
	var d := _trkd()
	var lk: CreatureLook = c["node"]
	var v := lk.position - player.global_position
	var way := _trk_way(lk.position, atan2(v.x, v.z) + randf_range(-0.9, 0.9), randf_range(d.lead.x, d.lead.y))
	if way.is_empty():
		way = _trk_way(lk.position, randf() * TAU, d.lead.x)
	if way.is_empty():
		return false
	_trk_go(way, "lead")
	c["do"] = 3 if c.has("tame") else 2
	return true

func _trk_leading(c: Dictionary, to: Vector3, dist: float, speed: float, delta: float) -> void:
	var d := _trkd()
	var k: CreatureDef = c["def"]
	var lk: CreatureLook = c["node"]
	var tame := c.has("tame")
	var stands := float(trk["rest"]) > 0.0
	if not tame:
		var noise := 0.0 if sneaking or speed < 0.4 or _cr_blind() else clampf(speed / maxf(0.5, MOVE_SPEED), 0.0, 2.5)
		var up := noise * lerpf(1.6, 0.7, dist / k.shy) / maxf(0.1, k.nerve) * (1.0 if stands else 0.6) if dist < k.shy else 0.0
		c["alert"] = clampf(float(c["alert"]) + (up * delta if up > 0.0 else -delta * 0.3), 0.0, 1.0)
		if float(c["alert"]) >= 1.0:
			_cr_flee(c, to)
			return
	_cr_glow(lk, k, delta)
	_cr_mark(c, dist)
	var scared := float(c["alert"]) > 0.35
	lk.scared = 1.0 if scared else 0.0
	lk.eat = 0.0
	var look := angle_difference(lk.rotation.y, atan2(-to.x, -to.z))
	lk.look_yaw = look if stands or dist > d.watch_far or scared else 0.0
	if stands or scared or dist > d.watch_far:
		trk["rest"] = float(trk["rest"]) - delta
		if tame and dist > d.watch_far * 0.5 and randf() < delta * 0.6:
			lk.cheer = 0.8      # зовёт
		lk.step(delta, 0.0)
		return
	trk["stop"] = float(trk["stop"]) - d.lead_speed * delta
	if float(trk["stop"]) <= 0.0:
		trk["stop"] = randf_range(d.stops.x, d.stops.y)
		trk["rest"] = randf_range(1.6, 2.8) * (0.5 if tame else 1.0)
		_cr_cry(k, lk.position + Vector3(0, 0.4, 0), -8.0)
	if _trk_move(c, d.lead_speed * (1.5 if tame else 1.0), delta):
		trk["mood"] = "dig"
		trk["dig"] = 0.0
		c["do"] = 3             # пока копает, не знакомятся
		c["alert"] = 0.0
		_cr_mark(c, dist)

func _trk_move(c: Dictionary, sp: float, delta: float) -> bool:
	var lk: CreatureLook = c["node"]
	var done := _trk_step(sp * delta)
	# идёт ровно по пути; первые шаги догоняет начало
	var at: Vector3 = trk["at"]
	lk.position = lk.position.lerp(at, 1.0 - exp(-12.0 * delta)) if lk.position.distance_to(at) < 3.0 else at
	lk.position = _bird_ground(lk.position)
	lk.rotation.y = lerp_angle(lk.rotation.y, float(trk["yaw"]), 1.0 - exp(-8.0 * delta))
	lk.look_yaw = 0.0
	lk.eat = 0.0
	lk.step(delta, sp)
	return done

# спугнули: убегает, следы тянутся дальше
func _cr_flee(c: Dictionary, to: Vector3) -> void:
	if not c.has("trk") or trk.is_empty() or c.has("tame"):
		super(c, to)
		return
	if String(trk["mood"]) == "bolt":
		return
	if is_same(cr_meet.get("c"), c):
		_cr_meet_end()
	var d := _trkd()
	var lk: CreatureLook = c["node"]
	trk["bolts"] = int(trk["bolts"]) + 1
	trk["watch"] = 0.0
	trk["rest"] = 0.0
	c["alert"] = 0.0
	c["do"] = 3
	_cr_mark(c, 99.0)
	_cr_cry(c["def"], lk.position, -3.0, 1.3)
	var away := atan2(-to.x, -to.z)
	var way := _trk_way(lk.position, away, randf_range(d.bolt.x, d.bolt.y))
	if way.is_empty():
		_say(d.lost_text, 3.0)
		c.erase("trk")
		c["runs"] = 2        # бежать некуда: отбегает и прячется, как любое дикое
		trk.erase("c")
		_trk_end()
		super(c, to)
		return
	_trk_go(way, "bolt")

func _trk_ran(c: Dictionary) -> void:
	var d := _trkd()
	var lk: CreatureLook = c["node"]
	lk.scared = 0.0
	trk["den"] = lk.position
	c["home"] = lk.position
	if int(trk["bolts"]) > d.chances:
		_say(d.lost_text, 3.0)
		_trk_drop(c)
		trk.erase("c")
		_trk_end()
		return
	_say(d.ran_text, 3.0)
	trk["mood"] = "eat"
	c["do"] = 2
	c["t"] = 2.0
	c["alert"] = 0.0

# зверь растаял, а не лопнул
func _trk_drop(c: Dictionary) -> void:
	for i in range(cr_wild.size() - 1, -1, -1):
		if is_same(cr_wild[i], c):
			cr_wild.remove_at(i)
	if _cr_alive(c):
		if Vanish.on():
			Vanish.melt(c["node"])
		else:
			(c["node"] as Node).queue_free()

# ───── ТАЙНИК ─────

func _trk_dig(c: Dictionary, delta: float) -> void:
	var lk: CreatureLook = c["node"]
	var was := float(trk["dig"])
	var t := was + delta
	trk["dig"] = t
	var at := _bird_ground(lk.position - lk.basis.z * 0.9)
	lk.eat = 1.0
	lk.look_yaw = 0.0
	lk.step(delta, 0.0)
	if was == 0.0:
		_trk_add(at, lk.rotation.y, 6, 1.5)
	if t < 2.2:
		if int(t / 0.32) != int(was / 0.32):
			_burst(at + Vector3(0, 0.15, 0), Color(0.36, 0.27, 0.19), 7, 3.0)
			Audio.play("step", at, -4.0, randf_range(0.7, 0.9))
		return
	lk.eat = 0.0
	lk.cheer = 1.4
	_burst(at + Vector3(0, 0.2, 0), Color(0.36, 0.27, 0.19), 16, 4.5)
	_cr_cry(c["def"], lk.position, -2.0, 1.15)
	_trk_pay(at)
	_say(_trkd().found_text, 3.5, Color(1.0, 0.92, 0.65))
	_mx_news["trail_cache"] = _t
	if c.has("tame"):
		if String(trk["hold"]) != "":
			_cr_gone(c, false)
		else:
			_trk_drop(c)
		trk.erase("c")
	else:
		c["trk_kind"] = true
		c["fed"] = 30.0
	_trk_end()

func _trk_pay(at: Vector3) -> void:
	var d := _trkd()
	var n := pickups.size()
	var from := at + Vector3(0, 0.5, 0)
	if not _lt_chest({"pos": at}, at, d.gift):
		_drop_item(at, _make_item(_random_slot(), d.gift + 1))
	if d.gold > 0:
		_drop_gold(at, int(round(float(d.gold) * (1.0 + 0.25 * float(_land_level(_cell_of(at)) - 1)))))
	_jc_pop(n, from, player.global_position - at)

# ───── ПОДРУЖИЛИСЬ ─────
# Друг сам ведёт к тайнику. Ведёт его двойник, а место рядом с героем пустует (_fr_ids), пока не придут: два одинаковых рядом ни к чему

func _fr_ids() -> Array:
	var out := super()
	var hold := String(trk.get("hold", ""))
	return out if hold == "" else out.filter(func(id: String) -> bool: return id != hold)

func _cr_befriend(c: Dictionary) -> void:
	if not c.has("trk") or trk.is_empty():
		super(c)
		return
	var id := (c["def"] as CreatureDef).id
	var lk: CreatureLook = c["node"]
	var at := lk.position
	var yaw := lk.rotation.y
	var rare: bool = c["rare"]
	trk.erase("c")
	c.erase("trk")
	if not _fr.any(func(f: Dictionary) -> bool: return f["id"] == id):
		trk["hold"] = id
	super(c)
	var g := _cr_spawn_near(id, at, rare)
	if g.is_empty():
		_trk_end()
		return
	(g["node"] as Node3D).rotation.y = yaw
	(g["node"] as CreatureLook).cheer = 1.6
	g["trk"] = true
	g["tame"] = true
	g["trust"] = 1
	g["counted"] = true
	trk["c"] = g
	trk["rest"] = 1.5
	if _trk_lead(g):
		_say(_trkd().friend_text, 3.0, Color(1.0, 0.92, 0.65))
	else:       # отсюда никуда не пройти: тайник прямо здесь
		trk["mood"] = "dig"
		trk["dig"] = 0.0
		g["do"] = 3

# двойник больше не нужен: настоящий друг встаёт на его место
func _trk_free() -> void:
	var hold := String(trk.get("hold", ""))
	var at: Vector3 = trk.get("at", player.global_position)
	var yaw := float(trk.get("yaw", 0.0))
	trk["hold"] = ""
	if trk.has("c") and (trk["c"] as Dictionary).has("tame"):
		var c: Dictionary = trk["c"]
		trk.erase("c")
		if _cr_alive(c):
			at = (c["node"] as Node3D).position
			yaw = (c["node"] as Node3D).rotation.y
		_cr_gone(c, false)
	if hold != "":
		_cr_joined(hold, at, yaw)

# ───── КАК ВЫГЛЯДЯТ ─────

func _trk_make() -> void:
	if is_instance_valid(_trk_mm):
		_trk_mm.queue_free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = TRK_MAX
	mm.visible_instance_count = 0
	_trk_mm = MultiMeshInstance3D.new()
	_trk_mm.name = "Tracks"
	_trk_mm.multimesh = mm
	_trk_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foot_print.gdshader")
	_trk_mm.material_override = m
	# размер узла считать не по отпечаткам: они прибавляются на ходу
	_trk_mm.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(6000, 2000, 6000))
	world_root.add_child(_trk_mm)
	_trk_o = Vector2.INF

func _trk_add(p: Vector3, yaw: float, shape: int, size: float) -> void:
	if _trk_list.size() >= TRK_MAX:
		_trk_list = _trk_list.slice(100)
		_trk_list.append([_bird_ground(p), yaw, shape, randf(), size])
		for i in _trk_list.size():
			_trk_put(i)
		_trk_o = Vector2.INF
		return
	_trk_list.append([_bird_ground(p), yaw, shape, randf(), size])
	_trk_put(_trk_list.size() - 1)
	if _trk_o != Vector2.INF:
		_trk_press(_trk_list[-1])

func _trk_put(i: int) -> void:
	var mm := _trk_mm.multimesh
	var t: Array = _trk_list[i]
	var p: Vector3 = t[0]
	var e := 0.15
	var up := Vector3(_surf_raw(p.x - e, p.z) - _surf_raw(p.x + e, p.z), 2.0 * e, _surf_raw(p.x, p.z - e) - _surf_raw(p.x, p.z + e)).normalized()
	var fwd := Vector3(-sin(float(t[1])), 0, -cos(float(t[1])))
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var size := float(t[4])
	mm.set_instance_transform(i, Transform3D(Basis(fwd.cross(up), up, -fwd) * Basis.from_scale(Vector3(size, 1.0, size) * 1.45), p + up * 0.03))
	var air := _surf_biome_at(_cell_of(p)).climate
	var col := Color(0.46, 0.27, 0.13)          # земля под травой
	if air < 0.0:
		col = Color(0.74, 0.8, 0.9)            # снег
	elif air > 0.0:
		col = Color(0.78, 0.6, 0.4)            # песок
	elif int(t[2]) == 5:
		col = Color(0.33, 0.26, 0.22)          # подпалина
	mm.set_instance_color(i, col)
	mm.set_instance_custom_data(i, Color(float(t[2]), float(t[3]), 1.0))
	mm.visible_instance_count = _trk_list.size()

# раз в кадр: настройки и примятая трава
func _trk_look() -> void:
	if not is_instance_valid(_trk_mm):
		return
	var d := _trkd()
	var m := _trk_mm.material_override as ShaderMaterial
	m.set_shader_parameter("dark", d.dark)
	m.set_shader_parameter("fade", _trk_fade)
	if not sg_on or _sg_blade_mat == null:
		return
	var pp := player.global_position
	if _trk_o == Vector2.INF or Vector2(pp.x, pp.z).distance_to(_trk_o + Vector2.ONE * TRK_SIDE * 0.5) > 12.0:
		_trk_o = (Vector2(pp.x, pp.z) / 4.0).round() * 4.0 - Vector2.ONE * TRK_SIDE * 0.5
		if _trk_img == null:
			_trk_img = Image.create(TRK_PX, TRK_PX, false, Image.FORMAT_R8)
			_trk_tex = ImageTexture.create_from_image(_trk_img)
		_trk_img.fill(Color.BLACK)
		for t: Array in _trk_list:
			_trk_press(t)
		_trk_dirty = true
	if _trk_dirty:
		_trk_dirty = false
		_trk_tex.update(_trk_img)
	_sg_blade_mat.set_shader_parameter("trail_light", d.press_light * _trk_fade)
	_sg_blade_mat.set_shader_parameter("trail_t", _trk_tex)
	_sg_blade_mat.set_shader_parameter("trail_at", Vector4(_trk_o.x, _trk_o.y, TRK_SIDE, d.press * _trk_fade))

func _trk_press(t: Array) -> void:
	var k := float(TRK_PX) / TRK_SIDE
	var p := (Vector2((t[0] as Vector3).x, (t[0] as Vector3).z) - _trk_o) * k - Vector2(0.5, 0.5)
	var r := maxf(_trkd().press_wide, float(t[4]) * 0.6) * k
	for y in range(maxi(0, int(p.y - r)), mini(TRK_PX, int(p.y + r) + 2)):
		for x in range(maxi(0, int(p.x - r)), mini(TRK_PX, int(p.x + r) + 2)):
			var v := 1.0 - Vector2(x, y).distance_to(p) / r
			if v > _trk_img.get_pixel(x, y).r:
				_trk_img.set_pixel(x, y, Color(v, 0, 0))
	_trk_dirty = true

func _trk_press_off() -> void:
	_trk_o = Vector2.INF
	if _sg_blade_mat != null:
		_sg_blade_mat.set_shader_parameter("trail_at", Vector4.ZERO)

# ───── ПРАВКА НА ХОДУ ─────

func _trk_hot() -> void:
	if not OS.has_feature("editor"):
		return
	var md := FileWatch.md5(TRK_FILE)
	if _trk_md != "" and md != _trk_md:
		Game.reread(TRK_FILE)
		_trk_d = null
		_trk_o = Vector2.INF
	_trk_md = md
