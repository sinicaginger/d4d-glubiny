extends "res://scripts/dungeon/12d_lab.gd"
# НАХОДКИ НА ПОЛЯНАХ: увидела вдали или на карте — пошла. Виды — config/finds/*.tres (FindDef),
# общие настройки — world.tres → «Места на карте». Решённые хранятся в герое (poi_done, ключ "f:x,y"),
# узнанные (значок вместо «?») — ключ "k:x,y", рассказанные странником — "t:x,y".

const FIND_ICON := ["f_wisp", "f_stones", "f_sleeper", "f_camp", "f_star", "f_view", "f_spring", "f_song", "f_twins", "f_beasts", "f_head"]
const FIND_RIDDLE := 7         # с этого вида начинаются загадки: их ставит и ведёт 12n_riddles.gd
const FIND_LIGHT_FAR := 45.0   # дальше этого лампы находок гаснут (м)

var finds: Array = []          # {key, def, cell, pos, node, done, …поля своего вида}
var _find_t := 0.0
var _find_mats: Array = []     # [материал, цвет] дыма: ночью темнеет вместе с небом
var _star_night := false       # звёзды на эту ночь уже отсчитаны
var _star_left := 0
var _star_wait := 0.0

func _find_defs() -> Array:
	var out := []
	var dir := "res://config/finds/"
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var fs := Array(DirAccess.get_files_at(dir))
	fs.sort()
	for f: String in fs:
		var fn := f.trim_suffix(".remap")
		if fn.ends_with(".tres"):
			var d := load(dir + fn) as FindDef
			if d != null and d.enabled and d.count > 0:
				out.append(d)
	return out

# ───── РАССТАНОВКА ─────

func _surf_finds() -> void:
	finds.clear()
	_find_mats.clear()
	_star_night = false
	_star_left = 0
	var wd := _wdef()
	if not wd.on_finds or wd.finds_density <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("finds") + int(surf_loc.get("seed", 1))
	var taken: Array = _busy_cells()
	# Места должны выйти теми же при каждом входе в мир, что бы герой ни успел сделать: убитый босс и открытый
	# сундук с карты исчезают, поэтому босса не считаем, а клетки открытых сундуков на время занимаем
	for m: Dictionary in surf_marks:
		if String(m["kind"]) != "boss" and not m.has("castle"):   # замок находок не сдвигает: см. _find_put
			taken.append(m["cell"])
	var was: Array[Vector2i] = []
	for k: Variant in poi_done:
		var xy := String(k).split(",")
		if xy.size() == 2 and xy[0].is_valid_int() and xy[1].is_valid_int():
			var oc := Vector2i(int(xy[0]), int(xy[1]))
			if not surf_props.has(oc):
				surf_props[oc] = "chest"
				was.append(oc)
	if wild_cell.x >= 0:
		taken.append(wild_cell)
	# очередь: виды вперемешку, чтобы на первые места (у старта) попали разные
	var queue: Array = []
	var left := {}
	for d: FindDef in _find_defs():
		if d.kind != 4 and d.kind < FIND_RIDDLE and not d.by_way:   # by_way расставит 12i_shelters.gd: ему нужны дороги
			left[d] = maxi(1, int(round(float(_ak(d.count)) * wd.finds_density)))
	while not left.is_empty():
		for d: FindDef in left.keys():
			queue.append(d)
			left[d] = int(left[d]) - 1
			if int(left[d]) <= 0:
				left.erase(d)
	# вокруг старта — по одной в каждой стороне: куда ни пойди, что-то есть
	var home := wild_cell if wild_cell.x >= 0 else village_cell
	var a0 := rng.randf() * TAU
	var near := 0
	var i := 0
	var late: Array = []   # [вид, клетка]: слишком близко к деревне, для них ищется место подальше
	while near < wd.finds_at_start and i < queue.size():
		var d: FindDef = queue[i]
		var c := Vector2i(-1, -1)
		for t in 260:
			var a := a0 + TAU * (float(near) + rng.randf_range(-0.35, 0.35)) / float(wd.finds_at_start)
			var q := home + Vector2i((Vector2(cos(a), sin(a)) * rng.randf_range(16.0, 38.0)).round())
			if _find_fits(d, q, taken, wd.finds_gap * 0.8):
				c = q
				break
		if c.x < 0:
			i += 1   # этот вид сюда не встал (далеко от дома, неровно) — попробуем следующий
			if i >= queue.size():
				near += 1
				i = 0
			continue
		taken.append(c)
		queue.remove_at(i)
		if _village_dist(c) < d.village_far:
			late.append([d, c])
		else:
			_find_put(d, c)
		near += 1
		i = 0
	for d: FindDef in queue:
		Loading.tick()
		for t in 400:
			var q := Vector2i(rng.randi_range(8, MAP_W - 9), rng.randi_range(8, MAP_H - 9))
			if _find_fits(d, q, taken, wd.finds_gap):
				taken.append(q)
				if _village_dist(q) < d.village_far:
					late.append([d, q])
				else:
					_find_put(d, q)
				break
	taken.append_array(surf_marks.filter(func(m: Dictionary) -> bool: return m.has("castle")).map(func(m: Dictionary) -> Vector2i: return m["cell"]))
	for l: Array in late:   # в конце: остальные находки стоят ровно там же, где стояли бы без этого
		var q := _find_aside(l[0], l[1], taken)
		taken.append(q)
		_find_make(l[0], q)
	for oc: Vector2i in was:
		surf_props.erase(oc)
	print("Находки: ", finds.size())

# место выбрано, как если бы замков не было: так остальные находки не переезжают; ту, что попала во двор, не ставим
func _find_put(d: FindDef, c: Vector2i) -> void:
	if not castle_was.has(c):
		_find_make(d, c)

# сколько метров до ближайшей деревни
func _village_dist(c: Vector2i) -> float:
	var best := Vector2(c - village_cell).length()
	for v: Dictionary in surf_villages:
		best = minf(best, Vector2(c - (v["cell"] as Vector2i)).length())
	return best * CELL

# ближайшее к c место не ближе village_far к деревням. На маленькой карте такого может не быть — тогда самое далёкое из найденных
func _find_aside(d: FindDef, c: Vector2i, taken: Array) -> Vector2i:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([c, int(surf_loc.get("seed", 1)), "aside"])
	var best := c
	var bd := _village_dist(c)
	for k in 80:   # кольца всё шире, на каждом — несколько попыток; второй проход — потеснее к соседям
		Loading.tick()
		var gap := _wdef().finds_gap * (1.0 if k < 40 else 0.5)
		for t in 16:
			var q := c + Vector2i((Vector2.from_angle(rng.randf() * TAU) * (6.0 + 5.0 * float(k % 40) + rng.randf() * 5.0)).round())
			var far := _village_dist(q)
			if far > bd and not castle_was.has(q) and _find_fits(d, q, taken, gap):
				if far >= d.village_far:
					return q
				best = q
				bd = far
	return best

func _find_fits(d: FindDef, c: Vector2i, taken: Array, gap: float) -> bool:
	var r := d.leg if d.kind == 1 else 2
	if c.x < r + 4 or c.y < r + 4 or c.x >= MAP_W - r - 4 or c.y >= MAP_H - r - 4 or not _reach(c) or _valley_floor(c):
		return false
	var t := _journey_t(c)
	if t < d.from or t > d.to or not _free_was(c, 0.8) or _highway_dist(c) * CELL < _wdef().highway_quiet or not _surf_far(c, taken, gap):
		return false
	if d.kind != 1:
		return true
	for q: Vector2i in _find_ring(d, c):
		if not _find_free(q) or absf(_fh(q) - _fh(c)) > 2.0:
			return false
	return true

func _find_free(q: Vector2i) -> bool:
	return q.x > 3 and q.y > 3 and q.x < MAP_W - 4 and q.y < MAP_H - 4 and _walk(q) and _reach(q) \
		and pool_map[_idx(q.x, q.y)] == 0 and not surf_props.has(q) and surf_road[_idx(q.x, q.y)] == 0

# клетки камней вокруг середины
func _find_ring(d: FindDef, c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var a0 := float(hash(c) % 628) * 0.01
	for k in d.steps:
		var a := a0 + TAU * float(k) / float(d.steps)
		out.append(c + Vector2i((Vector2(cos(a), sin(a)) * float(d.leg)).round()))
	return out

func _find_make(d: FindDef, c: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()   # свой: решённая находка не сдвигает остальные
	rng.seed = hash(c) + int(surf_loc.get("seed", 1))
	var p := _cc(c)
	p.y = _surf_h(p)
	var root := Node3D.new()
	root.position = p
	world_root.add_child(root)
	var key := "f:" + _poi_key(c)
	var f := {"key": key, "def": d, "cell": c, "pos": p, "node": root, "done": poi_done.has(key)}
	finds.append(f)
	surf_marks.append({"cell": c, "kind": "find", "poi": key, "find": f})
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			surf_props[c + Vector2i(dx, dy)] = "find"
	match d.kind:
		0: _find_wisp(f, rng)
		1: _find_stones(f)
		2: _find_sleeper(f, rng)
		3: _find_camp(f, rng)
		5: _find_view(f, rng)
		6: _find_spring(f, rng)
		_: call("_riddle_make", f, rng)
	if not bool(f["done"]) or d.kind == 3 or d.kind == 6:
		_find_beacon(f)
	elif _find_pays(d):
		_find_chest(f)   # решена, а сундук остался закрытым — он ждёт на месте

func _find_lamp(root: Node3D, y: float, col: Color, energy: float, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = r
	l.position.y = y
	l.distance_fade_enabled = true
	l.distance_fade_begin = FIND_LIGHT_FAR * 0.7
	l.distance_fade_length = FIND_LIGHT_FAR * 0.3
	root.add_child(l)
	return l

# ── огонёк ──
func _find_wisp(f: Dictionary, rng: RandomNumberGenerator) -> void:
	var d: FindDef = f["def"]
	# путь заранее: каждое место видно с предыдущего и до него можно добежать
	var path: Array[Vector2i] = [f["cell"]]
	var a := rng.randf() * TAU
	for k in d.steps:
		var from: Vector2i = path[path.size() - 1]
		var ok := Vector2i(-1, -1)
		for t in 60:
			var a1 := a + rng.randf_range(-0.9, 0.9) * (1.0 + float(t) * 0.05)
			var q := from + Vector2i((Vector2(cos(a1), sin(a1)) * float(d.leg)).round())
			if _find_free(q) and _find_clear(from, q):
				ok = q
				a = a1
				break
		if ok.x < 0:
			break
		path.append(ok)
	f["path"] = path
	f["cell_end"] = path[path.size() - 1]
	if bool(f["done"]):
		return
	f["at"] = 0
	f["left"] = 0.0
	var mi := _mesh_box(f["node"], Vector3(0, 1.3, 0), Vector3.ONE * 0.34 * d.size, d.color, 3.0)
	for k in 4:   # искры-кубики вокруг
		var b := _mesh_box(mi, Vector3(cos(float(k) * PI * 0.5), 0.0, sin(float(k) * PI * 0.5)) * 0.42 * d.size, Vector3.ONE * 0.1 * d.size, d.color, 3.0)
		b.position.y = 0.12 * float(k % 2) - 0.06
	f["body"] = mi
	f["lamp"] = _find_lamp(mi, 0.0, d.color, 1.6, 7.0)

# по прямой между клетками нет стены, обрыва и воды
func _find_clear(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	var h := _fh(a)
	for k in range(1, n + 1):
		var q := Vector2i((Vector2(a).lerp(Vector2(b), float(k) / float(n))).round())
		if not _walk(q) or pool_map[_idx(q.x, q.y)] == 1 or absf(_fh(q) - h) > 1.2:
			return false
		h = _fh(q)
	return true

func _wisp_go(f: Dictionary, i: int) -> void:
	f["at"] = i
	var p := _cc((f["path"] as Array)[i])
	p.y = _surf_h(p)
	f["home"] = p        # место, вокруг которого кружит
	f["to"] = p          # куда летит; нет — уже на месте
	f["dodged"] = 0
	f["rest"] = 0.0
	f["grace"] = 0.8     # только что тронули: снова поймать можно не сразу

# Полёт как у живого светлячка: у огонька есть скорость, её всё время немного сносит в сторону, она то падает, то растёт,
# в дороге он крутит петли и огибает деревья, на месте кружит, от героя отскакивает вбок, потом переводит дух.
func _wisp_tick(f: Dictionary, delta: float, pp: Vector3) -> void:
	delta = minf(delta, 0.05)
	var d: FindDef = f["def"]
	var root: Node3D = f["node"]
	if not f.has("home"):
		f["home"] = f["pos"]
		f["vel"] = Vector2.ZERO
		f["ph"] = float(hash(f["cell"]) % 1000)
		f["high"] = 1.3
	var home: Vector3 = f["home"]
	var at := int(f["at"])
	if at > 0 and d.time_limit > 0.0:
		f["left"] = float(f["left"]) - delta
		if float(f["left"]) <= 0.0:
			_say("%s вернулся на место" % d.title, 2.0)
			_wisp_go(f, 0)
			return
	f["grace"] = maxf(0.0, float(f.get("grace", 0.0)) - delta)
	f["rest"] = maxf(0.0, float(f.get("rest", 0.0)) - delta)
	var pos := Vector2(root.position.x, root.position.z)
	var hero := Vector2(pp.x, pp.z)
	var level := absf(pp.y - root.position.y) < 3.0
	var dist := pos.distance_to(hero)
	# поймала (на первом месте достаточно подойти)
	if level and float(f["grace"]) <= 0.0 and dist < (maxf(d.dodge_dist, d.catch_dist) if at == 0 else d.catch_dist):
		_wisp_caught(f)
		return
	if at > 0 and level and not f.has("to") and float(f["rest"]) <= 0.0 and int(f.get("dodged", 0)) < d.dodges and dist < d.dodge_dist:
		_wisp_dodge(f, pos, hero)
	_wisp_fly(f, delta, pos, hero)
	# мерцание: мягкие вспышки, у каждого огонька свой ход
	var body: Node3D = f["body"]
	var pulse := pow(0.5 + 0.5 * sin(_t * 2.6 + float(f["ph"]) + 1.3 * sin(_t * 0.9)), 1.5)
	body.scale = Vector3.ONE * (1.0 - 0.55 * d.blink * (1.0 - pulse))
	if is_instance_valid(f.get("lamp")):
		(f["lamp"] as OmniLight3D).light_energy = 1.6 * (1.0 - 0.85 * d.blink * (1.0 - pulse))
	body.rotation.y += delta * (1.5 + (f["vel"] as Vector2).length() * 0.4)

func _wisp_caught(f: Dictionary) -> void:
	var d: FindDef = f["def"]
	var at := int(f["at"])
	_burst((f["body"] as Node3D).global_position, d.color, 10, 3.0)
	if at + 1 >= (f["path"] as Array).size():
		_find_solved(f)
		return
	if at == 0:
		_say("Огонёк зовёт за собой. Догоняй!", 2.5, d.color)
	f["left"] = d.time_limit
	_wisp_go(f, at + 1)

# отскок от героя вбок. Только туда, где можно пробежать; некуда — значит, загнала в угол
func _wisp_dodge(f: Dictionary, pos: Vector2, hero: Vector2) -> void:
	var d: FindDef = f["def"]
	var home: Vector3 = f["home"]
	var hc := _cell_of(home)
	var away := (pos - hero).angle()
	var side := 1.0 if randf() < 0.5 else -1.0
	for t in 14:
		var q := pos + Vector2.from_angle(away + side * randf_range(0.3, 1.3)) * d.dodge_len * randf_range(0.75, 1.1)
		side = -side
		var p := Vector3(q.x, 0, q.y)
		var c := _cell_of(p)
		if q.distance_to(Vector2(home.x, home.z)) > d.dodge_len * 1.6 or not _find_free(c) or not _find_clear(hc, c):
			continue
		p.y = _surf_h(p)
		f["to"] = p
		f["dash"] = true
		f["dodged"] = int(f.get("dodged", 0)) + 1
		_burst((f["body"] as Node3D).global_position, d.color, 4, 2.0)
		return

func _wisp_fly(f: Dictionary, delta: float, pos: Vector2, hero: Vector2) -> void:
	var d: FindDef = f["def"]
	var root: Node3D = f["node"]
	var vel: Vector2 = f["vel"]
	var ph: float = f["ph"]
	var t := _t + ph
	var dash := bool(f.get("dash", false))
	var goal: Vector2
	var speed := d.fly_speed
	var grip := 7.0      # как быстро меняет скорость: меньше — плавнее
	var turn := 0.0
	var high := 1.3 + 0.35 * sin(t * 1.7) + 0.2 * sin(t * 3.9)
	if f.has("to"):
		var to: Vector3 = f["to"]
		goal = Vector2(to.x, to.z)
		var left := pos.distance_to(goal)
		if left < 0.7:
			f.erase("to")
			f.erase("dash")
			f.erase("loop")
			f["home"] = to
			if dash:
				f["rest"] = d.rest
		elif dash:
			speed *= 1.7
			grip = 14.0
			turn = 0.4 * d.wobble * sin(t * 9.0)
		else:
			# герой рядом — не дурачится: облетает его и уходит, петлять начинает, когда оторвался
			var gap := pos.distance_to(hero)
			var calm := clampf((gap - 1.5) / 3.0, 0.0, 1.0)
			# чем ближе место, тем прямее: иначе кружил бы около него
			var k := d.wobble * clampf((left - 1.0) / 4.0, 0.0, 1.0) * (0.5 + 0.5 * calm)
			turn = k * (1.2 * sin(t * 2.3) + 0.5 * sin(t * 5.1 + 1.0))
			var front := angle_difference((goal - pos).angle(), (hero - pos).angle())   # герой на пути — в обход с дальней от него стороны
			if absf(front) < 1.6:
				turn -= (1.0 if front >= 0.0 else -1.0) * (1.6 - absf(front)) * (1.0 - calm)
			speed *= 1.0 + 0.25 * (1.0 - calm) + d.jerk * calm * (0.55 * sin(t * 3.1) + 0.35 * sin(t * 7.3))
			high += k * (0.9 + 0.8 * sin(t * 1.9 + 2.0))
			if f.has("loop"):
				f["loop"] = float(f["loop"]) + delta / 0.75
				turn += float(f["loop"]) * TAU * float(f["loop_side"])
				if float(f["loop"]) >= 1.0:
					f.erase("loop")
			elif left > 5.0 and calm >= 1.0 and randf() < delta * 0.7 * d.wobble:
				f["loop"] = 0.0
				f["loop_side"] = 1.0 if randf() < 0.5 else -1.0
			elif left > 2.5:
				# дерево или камень на пути — облетает сбоку
				var ahead := pos + (goal - pos).normalized() * 2.0
				if String(surf_props.get(_cell_of(Vector3(ahead.x, 0, ahead.y)), "")) in ["tree", "rock"]:
					turn += 1.1 if fmod(ph, 2.0) < 1.0 else -1.1
	else:
		# на месте: кружит неровными восьмёрками, на передышке почти висит
		var home: Vector3 = f["home"]
		var r := d.hover * (0.25 if float(f["rest"]) > 0.0 else 1.0)
		goal = Vector2(home.x, home.z) + Vector2(sin(t * 1.3) + 0.45 * sin(t * 2.9), cos(t * 1.7) + 0.4 * sin(t * 3.7 + 1.0)) * r * 0.7
		speed = minf(d.fly_speed * 0.6, pos.distance_to(goal) * 2.5)
		grip = 5.0
	vel = vel.lerp((goal - pos).normalized().rotated(turn) * speed, 1.0 - exp(-delta * grip))
	f["vel"] = vel
	pos += vel * delta
	var ground := _surf_raw(pos.x, pos.y)
	# над землёй плывёт, а не повторяет каждую ступеньку, но под землю не уходит
	root.position = Vector3(pos.x, maxf(ground, lerpf(root.position.y, ground, 1.0 - exp(-delta * 6.0))), pos.y)
	f["high"] = lerpf(float(f["high"]), high, 1.0 - exp(-delta * 4.0))
	(f["body"] as Node3D).position.y = maxf(0.5, float(f["high"]))

# ── камни ──
func _find_stones(f: Dictionary) -> void:
	var d: FindDef = f["def"]
	var stones: Array = []
	var gray := Color(0.5, 0.5, 0.53)
	var moss := _surf_biome_at(f["cell"]).grass_color.darkened(0.15)
	var k := 0
	for c: Vector2i in _find_ring(d, f["cell"]):
		var p := _cc(c)
		p.y = _surf_h(p)
		var h := (4.2 + 0.5 * float(k % 3)) * d.size
		var w := 0.6 * d.size
		_vox_begin()
		_rl_part(["stone", p, w, h, gray, moss])
		_rl_as("-")
		_vox_box(p + Vector3(-w * 1.25, -2.0, -w), p + Vector3(w * 1.25, h * 0.3, w), gray.darkened(0.1))
		_vox_box(p + Vector3(-w, h * 0.3, -w * 0.8), p + Vector3(w, h * 0.8, w * 0.8), gray)
		_vox_box(p + Vector3(-w * 0.75, h * 0.8, -w * 0.65), p + Vector3(w * 0.7, h, w * 0.65), gray.lightened(0.06))
		_vox_box(p + Vector3(-w * 0.75, h, -w * 0.65), p + Vector3(w * 0.3, h + 0.12, w * 0.65), moss)
		_vox_flush()
		_static_box(p + Vector3(0, h * 0.5 - 1.0, 0), Vector3(w * 2.2, h + 2.0, w * 1.8))   # и под землёй: на склоне нижний край открыт
		var rune := Node3D.new()   # руна — светящийся пояс, виден со всех сторон
		rune.position = p
		world_root.add_child(rune)
		for e: Array in [[Vector3(0, h * 0.55, 0), Vector3(w * 0.5, h * 0.22, w * 1.7)], [Vector3(0, h * 0.55, 0), Vector3(w * 2.1, h * 0.22, w * 0.45)]]:
			_mesh_box(rune, e[0], e[1], gray.darkened(0.45))
		surf_props[c] = "find"
		var s := {"node": rune, "pos": p, "left": 0.0, "lit": false}
		stones.append(s)
		if bool(f["done"]):
			_stone_light(f, s, true)
		else:
			interacts.append({"kind": "find", "pos": p + Vector3(0, 0.9, 0), "find": f, "stone": s, "node": rune})
		k += 1
	f["stones"] = stones

func _stone_light(f: Dictionary, s: Dictionary, on: bool) -> void:
	s["lit"] = on
	var d: FindDef = f["def"]
	for ch: Node in (s["node"] as Node3D).get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).material_override = _mat(d.color, 2.6) if on else _mat(Color(0.28, 0.28, 0.3))

func _stones_touch(f: Dictionary, s: Dictionary) -> void:
	if bool(f["done"]) or bool(s["lit"]):
		return
	var d: FindDef = f["def"]
	var any := false
	var all := true
	_stone_light(f, s, true)
	_burst((s["pos"] as Vector3) + Vector3(0, 2.0, 0), d.color, 12, 3.0)
	for o: Dictionary in f["stones"]:
		any = any or (bool(o["lit"]) and not is_same(o, s))
		all = all and bool(o["lit"])
	if all:
		_find_solved(f)
		return
	if not any:
		f["left"] = d.time_limit   # время идёт от первого камня
		_say("Камень запел! Успей зажечь остальные" if d.time_limit > 0.0 else "Камень запел. Зажги остальные", 2.5, d.color)

func _stones_tick(f: Dictionary, delta: float) -> void:
	var d: FindDef = f["def"]
	if d.time_limit <= 0.0 or float(f.get("left", 0.0)) <= 0.0:
		return
	f["left"] = float(f["left"]) - delta
	if float(f["left"]) <= 0.0:
		for s: Dictionary in f["stones"]:
			_stone_light(f, s, false)
		_say("Камни погасли", 1.8)

# ── спящий валун ──
func _find_sleeper(f: Dictionary, rng: RandomNumberGenerator) -> void:
	var d: FindDef = f["def"]
	if bool(f["done"]) or not Game.enemy_defs.has(d.enemy):
		return
	var root: Node3D = f["node"]
	var moss := _surf_biome_at(f["cell"]).grass_color
	var s := d.size
	_vox_begin()
	_rl_as("-")   # это спящий враг: остаётся из кубиков
	# на склоне лежит глубже, чтобы край не висел
	var o := Vector3(0, _stone_y(f["pos"], _disc_foot(1.9 * s), 0.6 * s) - (f["pos"] as Vector3).y, 0)
	_vox_blob(o + Vector3(0, 1.0 * s, 0), Vector3(1.9, 1.6, 1.6) * s, d.color.darkened(0.25), rng)
	_vox_blob(o + Vector3(1.2 * s, 0.7 * s, 0.7 * s), Vector3(1.0, 0.9, 0.9) * s, d.color.darkened(0.35), rng)
	_vox_blob(o + Vector3(-1.4 * s, 0.6 * s, -0.4 * s), Vector3(0.9, 0.8, 1.0) * s, d.color.darkened(0.3), rng)
	_vox_blob(o + Vector3(-0.2 * s, 2.35 * s, 0), Vector3(1.0, 0.4, 0.9) * s, moss.darkened(0.1), rng)
	var mi := _vox_flush(root)
	if mi != null:
		mi.material_override = _own_mat()   # пестрота по сетке мира поползла бы, когда камень дышит
	f["body"] = mi
	var sb := _static_box((f["pos"] as Vector3) + o + Vector3(0, 1.2 * s, 0), Vector3(3.2, 2.4, 2.8) * s)
	f["solid"] = sb
	# E достаёт с любой стороны: точка сама держится у ближнего к герою края камня (_finds_tick)
	var it := {"kind": "find", "pos": (f["pos"] as Vector3) + Vector3(0, 0.9, 0), "find": f, "node": root}
	interacts.append(it)
	f["it"] = it

func _sleeper_wake(f: Dictionary) -> void:
	var d: FindDef = f["def"]
	var p: Vector3 = f["pos"]
	for c: String in ["body", "solid"]:
		if is_instance_valid(f.get(c)):
			(f[c] as Node).queue_free()
		f.erase(c)
	interacts.erase(f["it"])
	f.erase("it")
	for dy in range(-1, 2):   # место свободно: враг встаёт ровно там, где лежал
		for dx in range(-1, 2):
			surf_props.erase((f["cell"] as Vector2i) + Vector2i(dx, dy))
	_burst(p + Vector3(0, 1.2, 0), d.color, 30, 6.0)
	var e := _spawn_enemy(p, d.enemy, _land_level(f["cell"]) + d.enemy_level)
	if e.is_empty():
		return
	e["hp"] = float(e["hp"]) * d.enemy_hp
	e["max_hp"] = e["hp"]
	e["dmg"] = float(e["dmg"]) * d.enemy_dmg
	e["name"] = d.title
	e["find"] = f
	(e["node"] as Node3D).scale = Vector3.ONE * d.enemy_scale
	_wake(e)
	_title("%s просыпается" % d.title, 2.5)

# зовётся из _kill (10_enemies.gd)
func _find_enemy_down(e: Dictionary) -> void:
	var f: Dictionary = e["find"]
	f["pos"] = (e["node"] as Node3D).global_position
	_find_solved(f)

# ── привал странника ──
func _find_camp(f: Dictionary, rng: RandomNumberGenerator) -> void:
	var p: Vector3 = f["pos"]
	_light_node("fire", p, (f["def"] as FindDef).beacon != 1)   # тот же костёр, что складывает герой: у него можно отдохнуть
	var a := rng.randf() * TAU
	var tp := p + Vector3(cos(a), 0, sin(a)) * 2.4
	tp.y = _surf_h(tp)
	var face := Vector3(-cos(a), 0, -sin(a))
	_f_person(tp, face, Color.from_hsv(rng.randf(), 0.35, 0.6), 0, {"pack": true, "look": (f["def"] as FindDef).look})
	f["female"] = bool((people[people.size() - 1] as Dictionary)["female"])
	_vox_begin()
	# бревно-скамья и мешок
	var lp := p - face.rotated(Vector3.UP, 1.3) * 2.0
	lp.y = _surf_h(lp)
	_vox_box(lp + Vector3(-0.8, -0.1, -0.22), lp + Vector3(0.8, 0.4, 0.22), Color(0.36, 0.24, 0.14))
	var bp := tp + face.rotated(Vector3.UP, 1.5) * 0.9
	bp.y = _surf_h(bp)
	_vox_box(bp + Vector3(-0.25, -0.1, -0.2), bp + Vector3(0.25, 0.55, 0.2), Color(0.5, 0.4, 0.25))
	_vox_flush()
	interacts.append({"kind": "find", "pos": tp + Vector3(0, 1.0, 0), "find": f, "node": f["node"]})
	f["told"] = 0
	for o: Variant in poi_done:   # сколько он уже рассказал
		if String(o).begins_with("h:%s|" % f["key"]):
			f["told"] = int(f["told"]) + 1

func _camp_talk(f: Dictionary) -> void:
	var d: FindDef = f["def"]
	if int(f["told"]) >= d.hints:
		_say(d.bye, 3.0)
		return
	# ближайшее место, о котором герой ещё не знает: другая находка или пещера
	var best := {}
	var bd := INF
	for m: Dictionary in surf_marks:
		var mk := String(m["kind"])
		var tk := "t:" + _poi_key(m["cell"])
		if poi_done.has(tk) or not (mk == "find" or mk == "cave"):
			continue
		if mk == "find":
			var o: Dictionary = m["find"]
			if is_same(o, f) or bool(o["done"]) or _find_known(o) or (o["def"] as FindDef).kind in [3, 6]:
				continue
		var dd := Vector2((m["cell"] as Vector2i) - (f["cell"] as Vector2i)).length()
		if dd < bd:
			bd = dd
			best = m
	if best.is_empty():
		_say(d.bye, 3.0)
		return
	var c: Vector2i = best["cell"]
	_poi_opened("t:" + _poi_key(c))
	_poi_opened("h:%s|%s" % [f["key"], _poi_key(c)])
	var nm := _find_place_name(best)
	if best.has("find"):
		_find_learn(best["find"], false)
	_surf_reveal(c, 5)
	_news_mark("map")
	if int(f["told"]) == 0:
		_say(d.hello, 5.0)
	f["told"] = int(f["told"]) + 1
	_title("%s, шагов %d: %s\nотмечено на карте" % [_find_side(c - (f["cell"] as Vector2i)), int(round(bd * CELL / 0.7 / 10.0)) * 10, nm], 5.0)
	_hero_save()

func _find_place_name(m: Dictionary) -> String:
	if m.has("find"):
		return ((m["find"] as Dictionary)["def"] as FindDef).title
	for cv: Dictionary in surf_caves:
		if cv["cell"] == m["cell"] and cv.has("it"):
			return "пещера «%s»" % String(((cv["it"] as Dictionary).get("loc", {}) as Dictionary).get("name", "пещера"))
	return "вход в пещеру"

func _find_side(v: Vector2i) -> String:
	var names := ["На восток", "На юго-восток", "На юг", "На юго-запад", "На запад", "На северо-запад", "На север", "На северо-восток"]
	return names[posmod(int(round(Vector2(v).angle() / (PI * 0.25))), 8)]

# ── обзорное место ──
func _find_view(f: Dictionary, rng: RandomNumberGenerator) -> void:
	var d: FindDef = f["def"]
	var p: Vector3 = f["pos"]
	var s := d.size
	var gray := Color(0.56, 0.55, 0.53)
	var y := -0.4
	_vox_begin()
	_rl_as("-")
	for k in 7:   # камни один на другом, каждый чуть в сторону
		var w := (0.95 - 0.11 * float(k)) * s
		var h := (0.5 if k == 0 else 0.34) * s
		var o := Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)) * s
		_vox_box(p + o + Vector3(-w * 0.5, y, -w * 0.45), p + o + Vector3(w * 0.5, y + h, w * 0.45), gray.darkened(rng.randf_range(0.0, 0.25)))
		y += h
	_vox_box(p + Vector3(-0.04, y, -0.04), p + Vector3(0.04, y + 1.5 * s, 0.04), Color(0.4, 0.3, 0.2))
	_vox_flush()
	_mesh_box(f["node"], Vector3(0.32, y + 1.25 * s, 0), Vector3(0.6, 0.4, 0.04) * s, d.color)
	_static_box(p + Vector3(0, y * 0.5, 0), Vector3(0.9 * s, y, 0.9 * s))
	if not bool(f["done"]):
		interacts.append({"kind": "find", "pos": p + Vector3(0, 0.9, 0), "find": f, "node": f["node"]})

func _view_use(f: Dictionary) -> void:
	_reveal_places(f["cell"], (f["def"] as FindDef).reveal)
	_find_solved(f)

# открыть карту вокруг и узнать все места на этом куске
func _reveal_places(c: Vector2i, metres: float) -> void:
	_surf_reveal(c, int(round(metres / CELL)))
	_news_mark("map")
	for o: Dictionary in finds:
		if Vector2((o["cell"] as Vector2i) - c).length() * CELL <= metres:
			_find_learn(o, false)

# ── источник ──
func _find_spring(f: Dictionary, rng: RandomNumberGenerator) -> void:
	var d: FindDef = f["def"]
	var p: Vector3 = f["pos"]
	var s := d.size
	_vox_begin()
	_rl_as("-")
	for k in 12:
		var a := TAU * float(k) / 12.0
		var q := p + Vector3(cos(a), 0, sin(a)) * 1.75 * s
		q.y = _surf_h(q)
		var w := rng.randf_range(0.32, 0.5) * s
		_vox_box(q + Vector3(-w, -0.4, -w), q + Vector3(w, rng.randf_range(0.2, 0.5) * s, w), Color(0.6, 0.57, 0.52).darkened(rng.randf_range(0.0, 0.3)))
	_vox_flush()
	var water := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6 * s
	cm.bottom_radius = 1.6 * s
	cm.height = 0.5
	cm.radial_segments = 12
	water.mesh = cm
	water.material_override = _mat(d.color, 0.35)
	water.position.y = -0.1
	(f["node"] as Node3D).add_child(water)
	_find_lamp(f["node"], 0.8, d.color, 0.7, 6.0)
	interacts.append({"kind": "find", "pos": p + Vector3(0, 0.7, 0), "find": f, "node": f["node"]})

func _spring_use() -> void:
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]) and (e["node"] as Node3D).global_position.distance_to(player.global_position) < 14.0:
			_say("Рядом враги, не до отдыха", 2.0)
			return
	player_hp = max_hp
	mana = max_mana
	stamina = MAX_STAMINA
	_needs_full()
	_burst(player.global_position + Vector3(0, 0.6, 0), Color(0.7, 0.95, 1.0), 14, 2.5)
	_say("Тепло доходит до самых костей", 2.5)
	_hero_save()

# ── упавшая звезда ──
func _star_tick(delta: float) -> void:
	var night := _is_night()
	if night and not _star_night:
		_star_left = 0
		for d: FindDef in _find_defs():
			if d.kind == 4:
				_star_left += d.count
		_star_wait = randf_range(8.0, 30.0)
	elif not night and _star_night:
		for f: Dictionary in finds.duplicate():
			if (f["def"] as FindDef).kind == 4:
				_star_remove(f)
	_star_night = night
	if not night or _star_left <= 0:
		return
	_star_wait -= delta
	if _star_wait > 0.0:
		return
	_star_wait = randf_range(20.0, 60.0)
	_star_left -= 1
	var pc := _cell_of(player.global_position)
	for d: FindDef in _find_defs():
		if d.kind != 4:
			continue
		for t in 200:
			var a := randf() * TAU
			var c := pc + Vector2i((Vector2(cos(a), sin(a)) * randf_range(25.0, 50.0)).round())
			if c.x > 5 and c.y > 5 and c.x < MAP_W - 6 and c.y < MAP_H - 6 and _find_free(c) and _surf_free3(c, 1.2):
				_star_fall(d, c)
				return

func _star_fall(d: FindDef, c: Vector2i) -> void:
	var p := _cc(c)
	p.y = _surf_h(p)
	var root := Node3D.new()
	root.position = p + Vector3(70.0, 130.0, 40.0)
	world_root.add_child(root)
	for e: Vector3 in [Vector3(0.9, 0.3, 0.3), Vector3(0.3, 0.9, 0.3), Vector3(0.3, 0.3, 0.9)]:
		var mi := _mesh_box(root, Vector3(0, 0.7, 0), e * d.size, d.color, 4.0)
		(mi.material_override as StandardMaterial3D).disable_fog = true   # падает издалека — дымка не прячет
	_find_lamp(root, 0.8, d.color, 2.0, 10.0)
	var f := {"key": "f:star", "def": d, "cell": c, "pos": p, "node": root, "done": false, "fall": 0.0}
	finds.append(f)
	_say("Упала звезда!", 3.0, d.color)
	var tw := root.create_tween()
	tw.tween_property(root, "position", p, 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_burst(p + Vector3(0, 0.5, 0), d.color, 26, 6.0)
		_find_beacon(f)
		surf_marks.append({"cell": c, "kind": "find", "poi": "f:star", "find": f, "known": true})
		_surf_reveal(c, 4)
		var it := {"kind": "find", "pos": p + Vector3(0, 0.6, 0), "find": f, "node": root}
		f["it"] = it
		interacts.append(it))

func _star_remove(f: Dictionary) -> void:
	finds.erase(f)
	if f.has("it"):
		interacts.erase(f["it"])
	for i in range(surf_marks.size() - 1, -1, -1):
		if surf_marks[i].has("find") and is_same(surf_marks[i]["find"], f):
			surf_marks.remove_at(i)
	if is_instance_valid(f["node"]):
		(f["node"] as Node).queue_free()

# ───── ОБЩЕЕ: маяк, узнать, решить ─────

func _find_beacon(f: Dictionary) -> void:
	var d: FindDef = f["def"]
	if d.beacon == 0:
		return
	var root: Node3D = f["node"]
	if d.beacon == 1:
		var col := d.color.lerp(Color(0.95, 0.97, 1.0), 0.75) if d.kind == 6 else d.color   # над водой не дым, а пар
		f["beacon"] = _smoke_add(root, d.beacon_height, col, d.kind == 3, _find_smoke_cubes.bind(d.beacon_height, col))
		return
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.5, d.beacon_height, 0.5)
	mi.mesh = bx
	mi.layers = LAYER_BEAMS
	var sh := ShaderMaterial.new()
	sh.shader = _beam_shader()
	sh.set_shader_parameter("col", d.color)
	sh.set_shader_parameter("h", d.beacon_height)
	mi.material_override = sh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = d.beacon_height * 0.5
	root.add_child(mi)
	f["beacon"] = mi

# дым из кубиков: config/fire.tres без галочки smoke
func _find_smoke_cubes(high: float, col: Color) -> GPUParticles3D:
	# кубики поднимаются и расплываются, картинка — «стоп-моушн», как остальные движения
	var ps := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.12, 1, 0.05)
	pm.spread = 7.0
	pm.gravity = Vector3.ZERO
	var life := 12.0
	pm.initial_velocity_min = high / life * 0.7
	pm.initial_velocity_max = high / life
	pm.scale_min = 0.55
	pm.scale_max = 1.3
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.35
	var sc := Curve.new()
	sc.max_value = 3.2
	sc.add_point(Vector2(0, 0.45))
	sc.add_point(Vector2(1, 3.2))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var g := Gradient.new()
	g.set_color(0, Color(0.62, 0.62, 0.64, 0.7))   # у костра гуще и темнее, наверху светлеет и тает
	g.set_color(1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	ps.process_material = pm
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.9
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.disable_fog = true
	bm.material = m
	_find_mats.append([m, col])
	ps.draw_pass_1 = bm
	ps.amount = 64
	ps.lifetime = life
	ps.preprocess = life
	ps.randomness = 0.6
	ps.fixed_fps = CFG.anim_fps if CFG.anim_fps > 0 else 30
	ps.interpolate = false
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.visibility_aabb = AABB(Vector3(-15, 0, -15), Vector3(30, high + 6.0, 30))
	return ps

static var _beam_sh: Shader
func _beam_shader() -> Shader:
	if _beam_sh == null:
		_beam_sh = Shader.new()
		_beam_sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0);
uniform float h = 100.0;
varying float up;
varying float far;
void vertex() {
	up = VERTEX.y / h + 0.5;
	far = distance((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz, CAMERA_POSITION_WORLD.xz);
	VERTEX.xz *= 1.0 + far * 0.012;   // вдали луч не тоньше пикселя
}
void fragment() {
	ALBEDO = col;
	ALPHA = (1.0 - up) * (1.0 - up) * 0.3 * smoothstep(3.0, 18.0, far);
}
"""
	return _beam_sh

func _find_known(f: Dictionary) -> bool:
	return _wdef().finds_on_map == 2 or bool(f["done"]) or poi_done.has("k" + String(f["key"]).substr(1)) or (f["def"] as FindDef).kind == 4

# показывать ли на карте и как: "" — нет, "find" — вопрос, иначе — значок вида (зовёт 13_hud)
func _find_icon(f: Dictionary) -> String:
	if _find_known(f):
		return FIND_ICON[(f["def"] as FindDef).kind]
	return "find" if _wdef().finds_on_map == 1 else ""

# видна ли находка на ещё не открытой части карты (world finds_map_far)
func _find_near_map(f: Dictionary) -> bool:
	var far := _wdef().finds_map_far
	return far <= 0.0 or _find_known(f) or (f["pos"] as Vector3).distance_to(player.global_position) < far

func _find_learn(f: Dictionary, seen: bool) -> void:
	var key := "k" + String(f["key"]).substr(1)
	if poi_done.has(key):
		return
	_poi_opened(key)
	if seen:
		_title((f["def"] as FindDef).title, 2.2)
		if _wdef().discover_xp > 0:
			_gain_xp(_wdef().discover_xp, "find_seen", (f["def"] as FindDef).title)

# сундук решённой находки: огонёк приводит к нему, у камней он в середине круга
func _find_chest(f: Dictionary) -> void:
	var c: Vector2i = f.get("cell_end", f["cell"])
	var key := "fc:" + _poi_key(c)
	if poi_done.has(key):
		return
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if String(surf_props.get(c + Vector2i(dx, dy), "")) == "find":
				surf_props.erase(c + Vector2i(dx, dy))
	var n := interacts.size()
	_poi_chest(c, _poi_quality(c))
	if interacts.size() > n:
		interacts[interacts.size() - 1]["poi"] = key

# за решение на месте появляется сундук
func _find_pays(d: FindDef) -> bool:
	return d.chest and (d.kind < 2 or d.kind >= FIND_RIDDLE)

func _find_solved(f: Dictionary) -> void:
	if bool(f["done"]):
		return
	var d: FindDef = f["def"]
	f["done"] = true
	if d.kind != 4:
		_poi_opened(String(f["key"]))
	for i in range(interacts.size() - 1, -1, -1):
		if interacts[i].has("find") and is_same(interacts[i]["find"], f):
			interacts.remove_at(i)
	if is_instance_valid(f.get("beacon")):
		(f["beacon"] as Node).queue_free()
	var at: Vector3 = f["pos"]
	if f.has("cell_end"):
		at = _cc(f["cell_end"])
		at.y = _surf_h(at)
	if _find_pays(d):
		_find_chest(f)
	var lv := _land_level(f["cell"])
	var k := 1.0 + 0.25 * float(lv - 1)
	if d.gold > 0:
		_drop_gold(at + Vector3(0, 0.5, 0), int(round(float(d.gold) * k)))
	if randf() < d.item_chance:
		_drop_item(at, _make_item(["weapon", "body", "head", "shield", "ring", "amulet"][randi() % 6], d.item_bonus))
	_burst(at + Vector3(0, 1.0, 0), d.color, 24, 5.0)
	Audio.play("quest_done")
	var told: String = ["Огонёк пойман", "Камни поют вместе", "%s повержен" % d.title, "", d.title, "Отсюда видно далеко", "", "Песня спета", "Узоры сошлись", "Звери смотрят друг на друга", "Загадка разгадана"][d.kind]
	_title(told, 3.0)
	if d.xp > 0:
		_gain_xp(int(round(float(d.xp) * k)), "find_done", told if told != "" else d.title)
	if d.kind == 0 and is_instance_valid(f["node"]):
		(f["node"] as Node).queue_free()
	if d.kind == 4:
		_star_remove(f)
	_hero_save()

func _find_text(it: Dictionary) -> String:
	var f: Dictionary = it["find"]
	var d: FindDef = f["def"]
	match d.kind:
		1: return "" if bool((it["stone"] as Dictionary)["lit"]) else "[E] Коснуться камня"
		2: return "[E] Разбудить: %s · ур. %d" % [d.title, _land_level(f["cell"]) + d.enemy_level]
		3: return "[E] Поговорить со странницей" if bool(f.get("female", false)) else "[E] Поговорить со странником"
		4: return "[E] Поднять звезду"
		5: return "[E] Оглядеться"
		6: return "[E] Согреться в источнике"
	return call("_riddle_text", it)

func _find_use(it: Dictionary) -> void:
	var f: Dictionary = it["find"]
	match (f["def"] as FindDef).kind:
		1: _stones_touch(f, it["stone"])
		2: _sleeper_wake(f)
		3: _camp_talk(f)
		4: _find_solved(f)
		5: _view_use(f)
		6: _spring_use()
		_: call("_riddle_use", it)

var _finds_near: Array = []

func _finds_tick(delta: float) -> void:
	if not _surf_on or not _wdef().on_finds:
		return
	_star_tick(delta)
	var pp := player.global_position
	_find_t -= delta
	var slow := _find_t <= 0.0
	if slow:
		_find_t = 0.25
		var sn := _day_sun()
		var br := clampf(sn.light_energy, 0.22, 1.0) if sn != null else 1.0
		for m: Array in _find_mats:
			var c: Color = m[1]
			(m[0] as StandardMaterial3D).albedo_color = Color(c.r * br, c.g * br, c.b * br, c.a)
	if slow:   # рядом — только они и живут; остальные ждут (на большой карте находок сотни)
		_finds_near = finds.filter(func(f: Dictionary) -> bool:
			return absf((f["pos"] as Vector3).x - pp.x) < 160.0 and absf((f["pos"] as Vector3).z - pp.z) < 160.0)
	for f: Dictionary in _finds_near.duplicate():
		if bool(f["done"]) or not is_instance_valid(f["node"]):
			continue
		var d: FindDef = f["def"]
		var dist := Vector2(pp.x - (f["pos"] as Vector3).x, pp.z - (f["pos"] as Vector3).z).length()
		if slow and dist < _wdef().find_see and d.kind != 4:
			_find_learn(f, true)
		if dist > 140.0:
			continue
		match d.kind:
			0: _wisp_tick(f, delta, pp)
			1: _stones_tick(f, delta)
			7, 8, 9, 10: call("_riddle_tick", f, delta)
			2:
				if is_instance_valid(f.get("body")):
					# дышит, рывками — как все движения (anim_fps)
					var ph := floorf(_t * 6.0) / 6.0
					(f["body"] as Node3D).scale = Vector3(1.0, 1.0 + 0.035 * sin(ph * 1.6), 1.0)
					var v := pp - (f["pos"] as Vector3)
					v.y = 0.0
					var r := minf(v.length(), 2.2 * d.size)
					(f["it"] as Dictionary)["pos"] = (f["pos"] as Vector3) + v.normalized() * r + Vector3(0, clampf(pp.y - (f["pos"] as Vector3).y, -1.0, 1.5), 0)
