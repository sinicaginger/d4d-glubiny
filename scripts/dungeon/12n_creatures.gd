extends "res://scripts/dungeon/12m3_take_light.gd"
# СУЩЕСТВА: дикие — где живут, повадки, угощение и знакомство. Друзья, которые идут рядом, — 12n2_friends.gd.
# Настройки — config/creatures.tres (CreaturesDef), какие бывают — config/creatures/*.tres (CreatureDef), вид — scripts/creatures/creature_look.gd.
# На постройку мира не влияют: рядом с героем участок мира (CR_LAND) сам решает, кто на нём живёт, — по номеру мира, дню и времени суток.
# Поэтому завтра на том же лугу будет кто-то другой, а мир остаётся прежним.

const CR_FILE := "res://config/creatures.tres"
const CR_DIR := "res://config/creatures/"
const CR_LAND := 20              # сторона участка, клеток (40 м)
const CR_AWAKE := 95.0           # участки не дальше этого заселены, м
const CR_RING := 96.0            # с такого радиуса сходится кольцо знакомства, точек экрана
const CR_GOAL := 0.36            # где золотое кольцо, доля от CR_RING

var cr_wild: Array = []          # {def, rare, node, pos, goal, do, t, alert, land, fed, runs, trust, cry, still}
var cr_book := {}                # id → {seen, n (сколько раз подружились), rare (есть редкий), hearts, name, shiny (показывать редкий)}
var _cr_making := false          # знакомятся прямо сейчас: эта дружба настоящая и во время пробы из пульта
var cr_team: Array = []          # id друзей, которые идут рядом
var cr_meet := {}                # знакомство: {c, need, got, miss, k (1 → 0), band, fav, food}
var _cr_d: CreaturesDef
var _cr_kinds: Array = []
var _cr_lands := {}              # участок → под какое время он заселён
var _cr_births: Array = []       # кто вот-вот появится: [вид, где, редкий, участок]
var _cr_root: Node3D
var _cr_baits: Array = []        # {pos, mat, node, t}
var _cr_day := 0
var _cr_clock := 0.0
var _cr_t := 0.0
var _cr_md := {}
var _cr_still := 0.0             # сколько секунд герой не шевелится
var _cr_ring: Control
var _cr_told := false

func _crd() -> CreaturesDef:
	if _cr_d == null:
		_cr_d = load(CR_FILE) as CreaturesDef if ResourceLoader.exists(CR_FILE) else CreaturesDef.new()
		CreatureLook.big = _cr_d.big
	return _cr_d

func _cr_all() -> Array:
	if _cr_kinds.is_empty():
		_cr_kinds = _dir_res(CR_DIR).filter(func(r: Resource) -> bool: return r is CreatureDef and (r as CreatureDef).enabled)
	return _cr_kinds

func _cr_def(id: String) -> CreatureDef:
	for k: CreatureDef in _cr_all():
		if k.id == id:
			return k
	return null

func _cr_name(id: String) -> String:
	var own := String((cr_book.get(id, {}) as Dictionary).get("name", ""))
	var d := _cr_def(id)
	return own if own != "" else (d.title if d != null else id)

# голос вида: sounds/sfx/cr_<id>.wav; у приручённых врагов — их же рык (12n4_tame.gd)
func _cr_cry(k: CreatureDef, p: Vector3, vol := 0.0, pitch := 1.0) -> void:
	Audio.play("cr_" + k.id, p, vol, pitch)

func _cr_dress(_lk: CreatureLook, _k: CreatureDef) -> void:
	pass       # → 12n4_tame.gd: модель врага вместо существа

func _cr_friend(id: String) -> bool:
	return int((cr_book.get(id, {}) as Dictionary).get("n", 0)) > 0

# ───── КТО ГДЕ ЖИВЁТ ─────

# «день», «ночь», «заря» и отдельно дождь: сменилось — на участках живут другие
func _cr_when() -> String:
	var dc := _cycle()
	var w := "day"
	if _is_night():
		w = "night"
	if absf(day_time - dc.dawn) < 0.045 or absf(day_time - dc.dusk) < 0.045:
		w = "dusk"
	return w + ("+rain" if _wx_active() and _wx_f("rain", 0.0) > 0.25 else "")

# когда выходит: поле time у вида. Свои правила ночи — 12z9d_calm_night.gd
func _cr_time_of(d: CreatureDef) -> int:
	return d.time

func _cr_time_ok(d: CreatureDef, w: String) -> bool:
	match _cr_time_of(d):
		1: return w.begins_with("day")
		2: return w.begins_with("night")
		3: return w.begins_with("dusk")
		4: return w.ends_with("+rain") if _wdef().weather_on else w.begins_with("dusk")
	return true

func _cr_near_prop(c: Vector2i, what: Array, r: int) -> bool:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if what.has(String(surf_props.get(c + Vector2i(x, y), ""))):
				return true
	return false

func _cr_near_water(c: Vector2i, r: int) -> bool:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var q := c + Vector2i(x, y)
			if _inb(q.x, q.y) and pool_map[_idx(q.x, q.y)] == 1:
				return true
	return false

func _cr_place_ok(d: CreatureDef, c: Vector2i) -> bool:
	if d.biomes.is_empty():
		if _surf_biome_at(c).climate != 0.0:   # пески, снега: туда — только кому они записаны
			return false
	elif not d.biomes.has(_surf_biome_at(c)):
		return false
	match d.place:
		1: return not _cr_near_prop(c, ["tree", "under_tree", "rock"], 2) and not _cr_near_water(c, 2)
		2: return _cr_near_prop(c, ["tree", "under_tree"], 2)
		3: return _cr_near_water(c, 4)
		4: return _cr_near_prop(c, ["rock", "near_rock"], 2)
	return true

func _cr_cell_ok(c: Vector2i) -> bool:
	if not _find_free(c) or _cr_home_near(c):
		return false
	if call("_glade_busy", _cc(c)):
		return false       # поляна с врагами у дороги: мирным там не место
	var d := _crd()
	return not (d.fear_towers and _blight_at(_cc(c)) > 0.05)

func _cr_home_near(c: Vector2i) -> bool:
	return village_cell.x >= 0 and Vector2(c - village_cell).length() * CELL < _crd().from_village + 24.0

# сколько их на этом участке и как часто редкие: у великих деревьев иначе (12n9f_great_tree.gd)
func _cr_land_density(_land: Vector2i) -> float:
	return _crd().density

func _cr_land_rare(_land: Vector2i) -> int:
	return _crd().rare_one_in

# выпал ли редкий окрас. roll — бросок, one_in — один из стольких → 12n4b_friend_ways.gd
func _cr_is_rare(_k: CreatureDef, roll: int, one_in: int) -> bool:
	return roll % maxi(1, one_in) == 0

func _cr_settle(land: Vector2i, w: String) -> void:
	var d := _crd()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([land, w, _cr_day, "creatures", int(surf_loc.get("seed", 1))])
	if rng.randf() >= _cr_land_density(land):
		return
	var kinds := _cr_all().filter(func(k: CreatureDef) -> bool: return k.often > 0.0 and _cr_time_ok(k, w))
	if kinds.is_empty():
		return
	# сначала — кому выпало здесь жить, потом — есть ли тут для него место. Нет — пробует другой
	for turn in mini(3, kinds.size()):
		var sum := 0.0
		for k: CreatureDef in kinds:
			sum += k.often
		var x := rng.randf() * sum
		var who: CreatureDef = kinds[-1]
		for k: CreatureDef in kinds:
			x -= k.often
			if x <= 0.0:
				who = k
				break
		for t in 10:
			var c := land * CR_LAND + Vector2i(rng.randi_range(0, CR_LAND - 1), rng.randi_range(0, CR_LAND - 1))
			if not _cr_cell_ok(c) or not _cr_place_ok(who, c):
				continue
			if who.seldom < 1.0 and rng.randf() >= who.seldom:
				return
			for i in rng.randi_range(mini(who.group.x, who.group.y), maxi(who.group.x, who.group.y)):
				var p := _cc(c) + Vector3(rng.randf_range(-3.0, 3.0), 0, rng.randf_range(-3.0, 3.0)) * (0.0 if i == 0 else 1.0)
				if _cr_cell_ok(_cell_of(p)):
					_cr_births.append([who, p, _cr_is_rare(who, rng.randi(), _cr_land_rare(land)), land])
			return
		kinds.erase(who)

func _cr_add(k: CreatureDef, p: Vector3, rare: bool, land: Vector2i) -> Dictionary:
	var lk := CreatureLook.new()
	_cr_root.add_child(lk)
	_cr_dress(lk, k)
	lk.build(k, rare, randf() * 9.0)
	lk.position = _bird_ground(p)
	lk.rotation.y = randf() * TAU
	var c := {"def": k, "rare": rare, "node": lk, "home": lk.position, "goal": lk.position, "do": 0, "t": randf_range(0.5, 4.0), "alert": 0.0, "land": land,
		"fed": 0.0, "fav": false, "runs": 0, "trust": 0, "cry": randf_range(2.0, 12.0), "mark": null}
	cr_wild.append(c)
	return c

## поставить существо рядом с точкой: для событий в дороге и проверок. Пустой словарь — не вышло
func _cr_spawn_near(id: String, p: Vector3, rare := false) -> Dictionary:
	var k := _cr_def(id)
	if k == null or not surface:
		return {}
	_cr_root_make()
	return _cr_add(k, p, rare, Vector2i(-999, -999))

func _cr_root_make() -> void:
	if is_instance_valid(_cr_root):
		return
	_cr_root = Node3D.new()   # мир построен заново — и жители вместе с ним
	_cr_root.name = "Creatures"
	world_root.add_child(_cr_root)
	cr_wild = []
	_cr_baits = []
	_cr_births = []
	_cr_lands = {}
	cr_meet = {}

# Мир могли построить заново (правка в P, F9, пещера, смерть, загрузка), и узлы удалены вместе с ним, а записи о них ещё здесь.
# Зовётся до всякого обращения к node: кадр сначала ищет, с чем поговорить (_find_interact), и только потом двигает существ
func _cr_purge() -> void:
	for i in range(cr_wild.size() - 1, -1, -1):
		if not _cr_alive(cr_wild[i]):
			cr_wild.remove_at(i)
	for i in range(_cr_baits.size() - 1, -1, -1):
		if not _cr_alive(_cr_baits[i]):
			_cr_baits.remove_at(i)
	if not cr_meet.is_empty() and not _cr_alive(cr_meet["c"]):
		_cr_meet_end()

func _cr_alive(c: Dictionary) -> bool:
	return is_instance_valid(c["node"]) and not (c["node"] as Node).is_queued_for_deletion()

func _cr_gone(c: Dictionary, puff := true) -> void:
	if is_instance_valid(c["node"]):
		var n: Node3D = c["node"]
		if puff:
			_burst(n.global_position + Vector3(0, 0.3, 0), Color(0.6, 0.8, 0.45), 9, 2.0)
		n.queue_free()
	for i in range(cr_wild.size() - 1, -1, -1):   # erase сравнивал бы словари по содержимому
		if is_same(cr_wild[i], c):
			cr_wild.remove_at(i)
	if is_same(cr_meet.get("c"), c):
		_cr_meet_end()

func _cr_lands_tick(pp: Vector3) -> void:
	var w := _cr_when()
	var pc := _cell_of(pp)
	var o := Vector2i(floori(float(pc.x) / CR_LAND), floori(float(pc.y) / CR_LAND))
	var n := int(ceil(CR_AWAKE / (CR_LAND * CELL)))
	for i in range(cr_wild.size() - 1, -1, -1):
		var c: Dictionary = cr_wild[i]
		var far := (c["node"] as Node3D).position.distance_to(pp)
		if far > CR_AWAKE + 50.0:
			_cr_gone(c, false)
		elif far > 32.0 and not _cr_time_ok(c["def"], w):
			_cr_gone(c, false)   # его время вышло: уходит, пока никто не смотрит
	for k: Vector2i in _cr_lands.keys():
		if maxi(absi(k.x - o.x), absi(k.y - o.y)) > n + 1:
			_cr_lands.erase(k)
	var made := 0
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var k := o + Vector2i(x, y)
			var mid := Vector3((float(k.x) + 0.5) * CR_LAND * CELL, 0, (float(k.y) + 0.5) * CR_LAND * CELL)
			var far := Vector2(mid.x - pp.x, mid.z - pp.z).length()
			if far > CR_AWAKE or String(_cr_lands.get(k, "")) == w:
				continue
			if _cr_lands.has(k) and far < 45.0:
				continue   # на глазах никто не появляется
			if made >= 3:
				return     # остальные — через полсекунды: без рывка кадра
			_cr_lands[k] = w
			if not cr_wild.any(func(c: Dictionary) -> bool: return c["land"] == k):
				_cr_settle(k, w)
				made += 1

# по одному за кадр, а новый облик собирается по куску: стадо сразу — рывок в 30 мс
func _cr_births_tick() -> void:
	if _cr_births.is_empty():
		return
	var b: Array = _cr_births[0]
	if not CreatureLook.warm(b[0], b[2]):
		return
	_cr_births.pop_front()
	_cr_add(b[0], b[1], b[2], b[3])

# ───── КАЖДЫЙ КАДР ─────

# Герой, машина и камера сдвигаются по тактам физики (60 в секунду), а кадров бывает меньше или неровно: за один кадр то один такт,
# то два. Пока герой движется, существа шагают на столько же тактов, иначе рядом с ним они дрожали бы; стоит — по времени кадра
var _cr_dt := 0.0
var _cr_pf := 0

func _car_frame(delta: float) -> void:
	var pf := Engine.get_physics_frames()
	_cr_dt = minf(0.12, float(pf - _cr_pf) / float(Engine.physics_ticks_per_second) * Engine.time_scale)
	_cr_pf = pf
	if player == null or not driving and player.velocity.length_squared() < 0.25:
		_cr_dt = delta
	super(delta)
	if Game.nature_only() or player == null or not is_instance_valid(world_root):
		return
	_cr_purge()
	if _cr_clock - day_time > 0.5:
		_cr_day += 1       # полночь: завтра на лугах другие
	_cr_clock = day_time
	if surface and world_on and _crd().enabled:
		_cr_root_make()
		if _live():
			_cr_tick(_cr_dt)
	elif _crd().enabled and not cr_meet.is_empty() and is_instance_valid(_cr_root):
		if _live():            # в пещере: знакомство с ослабевшим врагом
			_cr_live(cr_meet["c"], player.global_position, 0.0, _cr_dt)
			_cr_meet_tick(_cr_dt)
	elif is_instance_valid(_cr_root):
		_cr_root.queue_free()
		_cr_root = null
		cr_wild = []
		_cr_births = []
		cr_meet = {}
	_cr_ring_tick()

func _cr_tick(delta: float) -> void:
	var pp := player.global_position
	_cr_t -= delta
	if _cr_t <= 0.0:
		_cr_t = 0.5
		_cr_hot()
		_cr_lands_tick(pp)
	else:
		_cr_births_tick()
	var speed := car.linear_velocity.length() if driving and is_instance_valid(car) else Vector2(player.velocity.x, player.velocity.z).length()
	_cr_still = _cr_still + delta if speed < 0.4 else 0.0
	for i in range(_cr_baits.size() - 1, -1, -1):
		var b: Dictionary = _cr_baits[i]
		b["t"] = float(b["t"]) - delta
		if float(b["t"]) <= 0.0:
			(b["node"] as Node3D).queue_free()
			_cr_baits.remove_at(i)
	for c: Dictionary in cr_wild.duplicate():
		if is_instance_valid(c["node"]):
			_cr_live(c, pp, speed, delta)
	_cr_meet_tick(delta)

# кто сейчас мнёт траву: ближайшие к камере, x y z и радиус (шейдер травы берёт не больше восьми)
func _cr_tramplers() -> PackedVector4Array:
	var out := PackedVector4Array()
	var r := _crd().trample
	if not surface or not _crd().enabled or r <= 0.0:
		return out
	var pp := player.global_position
	var near := []
	for c: Dictionary in cr_wild:
		if is_instance_valid(c["node"]):
			var p := (c["node"] as Node3D).position
			var far := p.distance_squared_to(pp)
			if far < 3600.0:
				near.append([far, Vector4(p.x, p.y, p.z, r * sqrt((c["def"] as CreatureDef).size))])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for q: Array in near.slice(0, 8):
		out.append(q[1])
	return out

# do: 0 — щиплет траву, 1 — идёт, 2 — стоит, 3 — убегает, 4 — идёт к угощению, 5 — ест, 6 — подходит из любопытства, 7 — разбегается и бодает, 8 — знакомится
func _cr_live(c: Dictionary, pp: Vector3, speed: float, delta: float) -> void:
	var k: CreatureDef = c["def"]
	var lk: CreatureLook = c["node"]
	var p := lk.position
	var to := Vector3(pp.x - p.x, 0, pp.z - p.z)
	var dist := to.length()
	if dist > 70.0:
		return
	c["t"] = float(c["t"]) - delta
	c["fed"] = maxf(0.0, float(c["fed"]) - delta)
	c["cry"] = float(c["cry"]) - delta
	if float(c["cry"]) <= 0.0:
		c["cry"] = randf_range(7.0, 16.0)
		if dist < 26.0:
			_cr_cry(k, p + Vector3(0, 0.4, 0), -7.0)
	if dist < 24.0 and not _cr_seen(k.id) and cam.is_position_in_frustum(p + Vector3(0, 0.4, 0)):
		_cr_first_look(k, c["rare"])
	if c["rare"] and randf() < delta * 1.3:
		_burst(p + Vector3(randf_range(-0.3, 0.3), lk.top * 0.8, randf_range(-0.3, 0.3)), Color(1.0, 0.95, 0.6), 1, 0.7)
	var act := int(c["do"])
	# издали видно: выпрыгнет над травой и снова в неё
	if act <= 2 and _crd().leap_every > 0.0 and dist > _crd().leap_from and k.hover <= 0.0:
		c["leap_t"] = float(c.get("leap_t", randf() * _crd().leap_every)) - delta
		if float(c["leap_t"]) <= 0.0:
			c["leap_t"] = _crd().leap_every * randf_range(0.7, 1.4)
			lk.leap = 1.0
			lk.leap_h = _crd().leap_height
			_burst(p + Vector3(0, 0.7, 0), k.accent.lerp(Color(1.0, 0.95, 0.6), 0.5), 10, 2.2)
	# насторожённость: быстрее и ближе идёшь, скорее заметит. Крадёшься или стоишь — не боится; пока ест — боится меньше
	if act != 3 and act != 7 and act != 8:
		var noise := clampf(speed / maxf(0.5, MOVE_SPEED), 0.0, 2.5)
		if sneaking or speed < 0.4 or _cr_pity(k):
			noise = 0.0
		var up := 0.0
		if dist < k.shy and not _cr_blind():
			up = noise * lerpf(1.6, 0.7, dist / k.shy) / maxf(0.1, k.nerve)
			if (-lk.basis.z).dot(to.normalized()) < -0.2:
				up *= 0.6          # подходишь со спины
			if act == 5 or float(c["fed"]) > 0.0:
				up *= 0.4
		c["alert"] = clampf(float(c["alert"]) + (up * delta if up > 0.0 else -delta * 0.3), 0.0, 1.0)
		if float(c["alert"]) >= 1.0:
			if k.temper == 2 and int(c["trust"]) == 0 and not driving and not riding:
				c["do"] = 7
				c["t"] = 1.0     # роет землю копытом, потом бросок
				_cr_cry(k, p, -2.0, 0.75)
			else:
				_cr_flee(c, to)
			act = int(c["do"])
	if k.help == 7 and dist < 5.0:      # у того, кто греет, согреешься и до знакомства
		need_warm = minf(100.0, need_warm + 4.0 * k.help_power * delta)
	_cr_glow(lk, k, delta)
	_cr_mark(c, dist)
	lk.scared = 1.0 if (float(c["alert"]) > 0.35 and act < 3) or act == 7 and float(c["t"]) > 0.0 else 0.0
	lk.eat = 1.0 if act == 5 or act == 0 and float(c["alert"]) < 0.2 and k.hover <= 0.0 else 0.0
	var face := atan2(-to.x, -to.z)
	lk.look_yaw = angle_difference(lk.rotation.y, face) if dist < k.shy + 3.0 and act != 3 and act != 5 else 0.0
	match act:
		1, 4:
			if act == 4 and _cr_bait_near(c["goal"]).is_empty():
				c["do"] = 2
				c["t"] = 1.0
			elif _cr_go(c, c["goal"], k.walk * (1.7 if act == 4 else 1.0), delta, 0.7 if act == 4 else 0.3):
				if act == 4:
					c["do"] = 5
					c["t"] = _crd().eat_time
					var b := _cr_bait_near(c["goal"])
					b["t"] = minf(float(b["t"]), _crd().eat_time)
					c["fav"] = _cr_loves(k, String(b["mat"]))
					c["fed"] = _crd().eat_time + 12.0
				else:
					c["do"] = 2
					c["t"] = randf_range(1.0, 3.0)
			elif float(c["t"]) < 0.0:
				c["do"] = 2
				c["t"] = 1.5
			return
		3:
			if _cr_go(c, c["goal"], k.run, delta, 0.6) or float(c["t"]) < 0.0:
				if dist < k.shy * 1.3 and int(c["runs"]) < 4:
					_cr_flee(c, to)
				elif int(c["runs"]) >= 3:
					_cr_gone(c)      # спряталось: набегались
				else:
					c["do"] = 2
					c["t"] = 3.0
					c["alert"] = 0.3
			return
		5:
			lk.step(delta, 0.0)
			if float(c["t"]) < 0.0:
				c["do"] = 2
				c["t"] = 2.0
				lk.cheer = 0.8
			return
		6:
			var pity := _cr_pity(k)
			if speed > 0.4 and not sneaking and not pity or dist > (34.0 if pity else 16.0):
				c["do"] = 2
				c["t"] = 1.0
			elif _cr_go(c, pp, k.run if pity else k.walk * 1.2, delta, 1.9):
				c["do"] = 2
				c["t"] = 6.0
				lk.cheer = 0.9
				_cr_cry(k, p, -4.0, 1.15)
			return
		7:
			_cr_butt(c, to, dist, delta)
			return
		8:
			lk.rotation.y = lerp_angle(lk.rotation.y, face, minf(1.0, delta * 6.0))
			lk.look_yaw = 0.0
			lk.step(delta, 0.0)
			return
	lk.step(delta, 0.0)
	if float(c["alert"]) > 0.35:
		if act != 2:
			c["do"] = 2
			c["t"] = 1.0
		return
	# угощение на земле чует издалека
	for b: Dictionary in _cr_baits:
		if (b["pos"] as Vector3).distance_to(p) < _crd().smell and float(c["fed"]) < 3.0 and (_cr_loves(k, String(b["mat"])) or (b["pos"] as Vector3).distance_to(p) < _crd().smell * 0.5):
			c["do"] = 4
			c["goal"] = b["pos"]
			c["t"] = 12.0
			return
	if k.temper == 1 and (_cr_still > 1.5 and dist < 14.0 or _cr_pity(k) and dist < 30.0) and dist > 3.0 and not driving:
		c["do"] = 6
		return
	if float(c["t"]) < 0.0:
		var r := randf()
		c["t"] = randf_range(2.5, 6.0)
		c["do"] = 0 if r < 0.4 else (2 if r < 0.55 else 1)
		if r > 0.93:
			lk.cheer = 0.8
		if int(c["do"]) == 1:
			var a := randf() * TAU
			var q := (c["home"] as Vector3) + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, 7.0)
			if _find_free(_cell_of(q)):
				c["goal"] = q
				c["t"] = p.distance_to(q) / maxf(0.2, k.walk) + 2.0

# тот, кто греет, спешит к замёрзшему сам и не боится его шагов
func _cr_pity(k: CreatureDef) -> bool:
	return k.help == 7 and k.temper == 1 and _clim < -0.01 and need_warm < 60.0 and not driving and not riding

# собственный свет и искры. Днём светит слабее; на морозе разгорается
func _cr_glow(lk: CreatureLook, k: CreatureDef, delta: float) -> void:
	if k.light > 0.0:
		lk.lamp_k = move_toward(lk.lamp_k, (1.0 if not surface or _is_night() else 0.35) * (1.25 if _clim < -0.01 else 1.0), delta * 0.5)
	if CreatureLook.is_flame(k.form) and randf() < delta * (2.2 - 1.8 * lk.doze):
		var a := randf() * TAU
		_spark_up(lk.global_position + Vector3(cos(a) * 0.2, lk.top * randf_range(0.5, 0.95), sin(a) * 0.2), k.glow.lerp(k.belly, randf()))
	elif CreatureLook.is_bolt(k.form) and randf() < delta * (1.2 - lk.doze):
		_burst(lk.global_position + Vector3(0, lk.top * randf_range(0.3, 0.8), 0), k.glow, 1, 2.2)

func _cr_blind() -> bool:
	return CFG.test_on and CFG.god_unseen

# шаг к цели; true — пришло (или упёрлось)
func _cr_go(c: Dictionary, goal: Vector3, sp: float, delta: float, stop: float) -> bool:
	var lk: CreatureLook = c["node"]
	var p := lk.position
	var v := Vector3(goal.x - p.x, 0, goal.z - p.z)
	if v.length() < stop:
		lk.step(delta, 0.0)
		return true
	var want := atan2(-v.x, -v.z)
	lk.rotation.y = lerp_angle(lk.rotation.y, want, minf(1.0, delta * 8.0))
	var go := sp * maxf(0.0, cos(angle_difference(lk.rotation.y, want)))
	var q := p - lk.basis.z * go * delta
	lk.step(delta, go)
	if _find_free(_cell_of(q)) or not _find_free(_cell_of(p)):
		q = _bird_ground(q)
		if _in_rock(q, 0.3) and not _in_rock(p, 0.3):      # камень: боком вдоль него
			var s := float(c.get("side", 1.0))
			for a: float in [0.8 * s, 1.5 * s, -0.8 * s, -1.5 * s]:
				var o := _bird_ground(p + (q - p).rotated(Vector3.UP, a))
				if not _in_rock(o, 0.3) and _find_free(_cell_of(o)):
					c["side"] = signf(a)
					lk.position = o
					return false
			return true
		lk.position = q
		return false
	return true

func _cr_flee(c: Dictionary, to: Vector3) -> void:
	var lk: CreatureLook = c["node"]
	var k: CreatureDef = c["def"]
	c["do"] = 3
	c["runs"] = int(c["runs"]) + 1
	c["alert"] = 0.0
	c["goal"] = lk.position
	c["t"] = 3.5
	if is_same(cr_meet.get("c"), c):
		_cr_meet_end()
	if int(c["runs"]) == 1:
		_cr_cry(k, lk.position, -3.0, 1.3)
	var away := -to.normalized() if to.length() > 0.1 else Vector3.RIGHT
	for a: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
		for far: float in [13.0, 7.0]:
			var q := lk.position + away.rotated(Vector3.UP, a) * far
			if _find_free(_cell_of(q)) and _find_free(_cell_of(lk.position.lerp(q, 0.5))):
				c["goal"] = q
				return

# упрямое: разбег и удар лбом. Увернулась или закрылась щитом — зауважало
func _cr_butt(c: Dictionary, to: Vector3, dist: float, delta: float) -> void:
	var k: CreatureDef = c["def"]
	var lk: CreatureLook = c["node"]
	if float(c["t"]) > 0.0:
		lk.rotation.y = lerp_angle(lk.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 10.0))
		lk.eat = 1.0
		lk.step(delta, 0.0)
		c["goal"] = lk.position + to + to.normalized() * 4.0
		return
	var hit := dist < 1.3 * maxf(1.0, k.size) and absf(player.global_position.y - 0.9 - lk.position.y) < 1.2
	if hit and iframes <= 0.0 and dodge_t <= 0.0:     # перекат сквозь него — тоже увернулся
		lk.lunge = 1.0
		if blocking:
			_burst(lk.position - lk.basis.z * 0.8 + Vector3(0, 0.8, 0), Color(1.0, 0.9, 0.6), 12, 4.0)
			Audio.play("block", lk.position)
			_cr_respect(c)
		else:
			_hurt_player(max_hp * 0.06, lk.position, {}, false)
			player.velocity += to.normalized() * 6.0
			c["do"] = 2
			c["t"] = 2.5
			c["alert"] = 0.0
	elif _cr_go(c, c["goal"], k.run * 1.3, delta, 0.8) or float(c["t"]) < -2.5:
		_cr_respect(c)

func _cr_respect(c: Dictionary) -> void:
	c["trust"] = 1
	c["do"] = 2
	c["t"] = 8.0
	c["alert"] = 0.0
	c["fed"] = 25.0     # и пока не боится
	(c["node"] as CreatureLook).cheer = 1.0
	_popup((c["node"] as Node3D).position + Vector3(0, 1.4, 0), "зауважало!", Color(1.0, 0.88, 0.5))

# знак над головой: «?» — насторожилось, «!» — сейчас убежит
func _cr_mark(c: Dictionary, dist: float) -> void:
	var a := float(c["alert"])
	var l: Label3D = c["mark"]
	var on := a > 0.12 and dist < 25.0 and int(c["do"]) != 8
	if l == null:
		if not on:
			return
		l = Label3D.new()
		l.layers = LAYER_MARKS
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.font_size = 64
		l.outline_size = 16
		l.pixel_size = 0.0065
		WorldText.on_top(l)
		(c["node"] as Node3D).add_child(l)
		c["mark"] = l
	l.visible = on
	if on:
		l.text = "!" if a > 0.7 else "?"
		l.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.45, 0.25), a)
		l.position.y = (c["node"] as CreatureLook).top + 0.35
		l.scale = Vector3.ONE * (0.8 + a * 0.6)

func _cr_seen(id: String) -> bool:
	return cr_book.has(id)

func _cr_first_look(k: CreatureDef, rare: bool) -> void:
	cr_book[k.id] = {"seen": true, "n": 0, "hearts": 0}
	if not _news("creature_new", "album", k.title + (", редкий окрас" if rare else ""), k.id, 0):
		_log("Новое существо: %s%s. Альбом — %s" % [k.title, ", да ещё редкого окраса" if rare else "", _crd().key_album], Color(0.8, 1.0, 0.75))
	if not _cr_told and cr_team.is_empty() and not cr_book.values().any(func(b: Dictionary) -> bool: return int(b.get("n", 0)) > 0):
		_cr_told = true
		_say("Тихие шаги (%s) его не пугают, угощение радует. %s бросает его издалека" % [CFG.key_sneak, _crd().key_lure], 5.0)

# ───── УГОЩЕНИЕ ─────

# чем угостить: любимое, если есть, иначе любые цветы, ягоды, грибы, трава
func _cr_loves(k: CreatureDef, food: String) -> bool:
	return food != "" and (k.likes.has(food) or food == _crd().treat or _food_lure(food))

# чем угостить: сначала любимое, потом общее лакомство, потом любые ягоды, цветы и грибы
func _cr_food(k: CreatureDef) -> String:
	if k != null:
		for id: String in k.likes:
			if _mat_count(id) > 0:
				return id
	if _crd().treat != "" and _mat_count(_crd().treat) > 0:
		return _crd().treat
	for it: Dictionary in inv:   # шоколадка
		if String(it.get("slot", "")) == "food" and _food_lure(String(it["id"])):
			return String(it["id"])
	for md: MaterialDef in _materials().values():
		if md.plant in BIRD_FOOD and _mat_count(md.id) > 0:
			return md.id
	return ""

# что отдать при знакомстве: кому угощение не обязательно, у того не тратим что попало, только любимое
func _cr_gift(k: CreatureDef) -> String:
	var food := _cr_food(k)
	return "" if _cr_nofood(k) and not _cr_loves(k, food) else food

# → 12n4b_friend_ways.gd: у каждого свой способ подружиться
func _cr_nofood(k: CreatureDef) -> bool:
	return k.no_food

# чего он ещё ждёт. Пусто — можно знакомиться
func _cr_way_say(_c: Dictionary) -> String:
	return ""

func _cr_likes(k: CreatureDef) -> String:
	var out: Array[String] = []
	for id: String in k.likes:
		if _materials().has(id):
			out.append(_mat_title(id).to_lower())
	return ", ".join(out)

# бросить угощение на землю: перед собой, а если рядом кто-то есть — то, что он любит
func _cr_lure() -> void:
	if not surface or driving or riding or swimming or not _crd().enabled:
		return
	var near: CreatureDef = null
	var best := 30.0
	for c: Dictionary in cr_wild:
		var far := (c["node"] as Node3D).position.distance_to(player.global_position)
		if far < best:
			best = far
			near = c["def"]
	var food := _cr_food(near)
	if food == "":
		_say(_crd().no_food_text % (_cr_likes(near) if near != null and _cr_seen(near.id) else "ягоды, цветы, грибы"), 2.5)
		return
	var p := player.global_position + _look_flat() * _cr_throw()
	if not _walk(_cell_of(p)):
		p = player.global_position
	p = _bird_ground(p)
	_mat_take(food, 1)
	_recalc()
	var s := _sprite3d(_item_tex(_mat_item(food)), 0.03, 0.25)
	_item_look(s, s.texture, _item_icon(_mat_item(food)))
	_cr_root.add_child(s)
	s.position = p + Vector3(0, 0.25, 0)
	_cr_baits.append({"pos": p, "mat": food, "node": s, "t": 45.0})
	Audio.play("drop", p, -4.0)
	_popup(p, "− %s" % _mat_title(food), Color(0.85, 1.0, 0.8))

# на сколько метров летит угощение → 12n6_purpose.gd: рядом враги — дальше
func _cr_throw() -> float:
	return 3.0

func _cr_bait_near(p: Vector3) -> Dictionary:
	for b: Dictionary in _cr_baits:
		if (b["pos"] as Vector3).distance_to(p) < 0.5:
			return b
	return {}

# ───── ЗНАКОМСТВО ─────
# Угостила (E) — вокруг существа сходится кольцо. Нажать E, когда оно ляжет на золотое, столько раз, сколько просит вид.

func _cr_reach() -> Dictionary:
	var pp := player.global_position - Vector3(0, 0.9, 0)
	var best := {}
	var bd := _crd().reach
	for c: Dictionary in cr_wild:
		var v := (c["node"] as Node3D).position - pp
		if int(c["do"]) in [3, 7] or absf(v.y) > 1.8:
			continue
		v.y = 0.0
		var far := v.length()
		if far < bd and (far < 1.3 or _look_flat().dot(v.normalized()) > 0.3):
			bd = far
			best = c
	return best

func _find_interact() -> Dictionary:
	_cr_purge()
	if not cr_meet.is_empty() and not driving and not riding:
		return {"kind": "creature", "c": cr_meet["c"], "pos": ((cr_meet["c"] as Dictionary)["node"] as Node3D).position}
	var best := super()
	if driving or riding or not surface or cr_wild.is_empty() or not String(best.get("kind", "")) in ["", "rope_plan", "plant", "litter"]:
		return best
	var c := _cr_reach()
	return {"kind": "creature", "c": c, "pos": (c["node"] as Node3D).position} if not c.is_empty() else best

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "creature":
		return super(it)
	var k: CreatureDef = (it["c"] as Dictionary)["def"]
	if not cr_meet.is_empty():
		return ""      # подсказка — под самим кольцом (_cr_ring_draw)
	var wait := _cr_way_say(it["c"])
	if wait != "":
		return wait
	var food := _cr_gift(k)
	if food == "" and _cr_nofood(k):
		return "[E] Протянуть руки: %s" % k.title
	if food == "":
		return "%s. %s" % [k.title, _crd().no_food_text % _cr_likes(k)]
	return "[E] Угостить: %s (%s%s)" % [k.title, _mat_title(food).to_lower(), ", любимое" if _cr_loves(k, food) else ""]

func _interact() -> void:
	_cr_purge()
	if String(cur_interact.get("kind", "")) != "creature":
		super()
		return
	if not cr_meet.is_empty():
		_cr_press()
		return
	var c: Dictionary = cur_interact["c"]
	if not _cr_alive(c):
		return
	var k: CreatureDef = c["def"]
	var wait := _cr_way_say(c)
	if wait != "":
		_say(wait, 2.5)
		return
	var food := _cr_gift(k)
	if food == "" and not _cr_nofood(k):
		_say(_crd().no_food_text % _cr_likes(k), 2.0)
		return
	if food != "":
		_mat_take(food, 1)
		_recalc()
		_popup((c["node"] as Node3D).position + Vector3(0, 1.0, 0), "− %s" % _mat_title(food), Color(0.85, 1.0, 0.8))
	var band := k.ring_band * (_crd().favourite if _cr_loves(k, food) or bool(c["fav"]) else 1.0) * (_crd().quiet if sneaking or sitting else 1.0)
	cr_meet = {"c": c, "need": k.hits, "got": 0, "miss": 0, "k": 1.0, "band": band, "loops": 0, "flash": 0.0}
	c["do"] = 8
	c["alert"] = 0.0
	_cr_cry(k, (c["node"] as Node3D).position, -3.0, 1.1)

func _cr_press() -> void:
	var c: Dictionary = cr_meet["c"]
	var k: CreatureDef = c["def"]
	var lk: CreatureLook = c["node"]
	if absf(float(cr_meet["k"]) - CR_GOAL) <= float(cr_meet["band"]) * 0.5:
		cr_meet["got"] = int(cr_meet["got"]) + 1
		cr_meet["k"] = 1.0
		cr_meet["loops"] = 0
		cr_meet["flash"] = 1.0
		lk.cheer = 0.6
		_burst(lk.position + Vector3(0, lk.top, 0), Color(1.0, 0.85, 0.45), 8, 2.0)
		_cr_cry(k, lk.position, -3.0, 1.1 + 0.12 * float(cr_meet["got"]))
		if int(cr_meet["got"]) >= int(cr_meet["need"]):
			_cr_befriend(c)
	else:
		_cr_missed()

func _cr_missed() -> void:
	var c: Dictionary = cr_meet["c"]
	cr_meet["miss"] = int(cr_meet["miss"]) + 1
	cr_meet["k"] = 1.0
	cr_meet["flash"] = -1.0
	if int(cr_meet["miss"]) > _crd().misses:
		var p := (c["node"] as Node3D).position
		_say(_cr_ran_text(c), 1.8)
		_cr_meet_end()
		_cr_flee(c, player.global_position - p)

func _cr_ran_text(c: Dictionary) -> String:
	return _crd().ran_text % (c["def"] as CreatureDef).title

func _cr_meet_end() -> void:
	if cr_meet.is_empty():
		return
	var c: Dictionary = cr_meet["c"]
	if int(c["do"]) == 8:
		c["do"] = 2
		c["t"] = 2.0
	cr_meet = {}

func _cr_meet_tick(delta: float) -> void:
	if cr_meet.is_empty():
		return
	var c: Dictionary = cr_meet["c"]
	if not is_instance_valid(c["node"]) or driving or riding or hurt_flash > 0.5 or (c["node"] as Node3D).position.distance_to(player.global_position) > _crd().reach + 2.5:
		_cr_meet_end()     # отошла, ударили — не до знакомства
		return
	var k: CreatureDef = c["def"]
	# каждый пойманный момент — кольцо быстрее
	cr_meet["k"] = float(cr_meet["k"]) - delta / (k.ring_time * pow(0.86, float(cr_meet["got"])))
	cr_meet["flash"] = move_toward(float(cr_meet["flash"]), 0.0, delta * 3.0)
	if float(cr_meet["k"]) <= 0.0:
		cr_meet["k"] = 1.0
		cr_meet["loops"] = int(cr_meet["loops"]) + 1
		if int(cr_meet["loops"]) >= 3:
			_cr_missed()   # заскучало
			if not cr_meet.is_empty():
				cr_meet["loops"] = 0

func _cr_befriend(c: Dictionary) -> void:
	var k: CreatureDef = c["def"]
	var lk: CreatureLook = c["node"]
	var b: Dictionary = cr_book.get(k.id, {"seen": true, "n": 0, "hearts": 0})
	var first := int(b.get("n", 0)) == 0
	b["n"] = int(b.get("n", 0)) + 1
	if c["rare"]:
		b["rare"] = true
		b["shiny"] = true
	cr_book[k.id] = b
	_burst(lk.position + Vector3(0, 0.6, 0), k.accent, 22, 4.0)
	_burst(lk.position + Vector3(0, 0.9, 0), Color(1.0, 0.9, 0.5), 14, 3.0)
	Audio.play("cr_friend", lk.position, -2.0)
	if first:
		_title(_crd().friend_text % k.title, 3.0)
		if not _news("creature_friend", "album", k.title, k.id, int(k.id.begins_with("m:"))):
			_log("%s — %s" % [_crd().friend_text % k.title, _cr_help_text(k, 0)], Color(1.0, 0.9, 0.6))
		if cr_team.size() < _cr_slots():
			cr_team.append(k.id)
	else:
		_cr_making = true
		_cr_hearts(k.id, 15)
		_cr_making = false
		_say(_cr_again_text(c), 2.5)
		if c["rare"]:
			if not _news("creature_color", "album", k.title, k.id, int(k.id.begins_with("m:"))):
				_log("%s: теперь есть и редкий окрас, включается в альбоме" % k.title, Color(1.0, 0.95, 0.7))
	cr_meet = {}
	c["do"] = 2
	_cr_gone(c, false)
	_cr_joined(k.id, lk.position, lk.rotation.y)
	_hero_save()

# что сказать, когда подружились с таким же ещё раз → 13i_traits.gd
func _cr_again_text(c: Dictionary) -> String:
	return _crd().again_text % (c["def"] as CreatureDef).title

# → 12n2_friends.gd
# сколько друзей может идти рядом → 12z9n2_pals.gd
func _cr_slots() -> int:
	return _crd().team

func _cr_hearts(_id: String, _n: int) -> void:
	pass

func _cr_joined(_id: String, _at: Vector3, _yaw: float) -> void:
	pass

func _cr_help_text(_k: CreatureDef, _st: int) -> String:
	return ""

# ───── КОЛЬЦО НА ЭКРАНЕ ─────

func _cr_ring_tick() -> void:
	if _cr_ring == null:
		if cr_meet.is_empty():
			return
		_cr_ring = Control.new()
		_cr_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cr_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cr_ring.draw.connect(_cr_ring_draw)
		hud_layer.add_child(_cr_ring)
	_cr_ring.visible = not cr_meet.is_empty() and scr == "play"
	if _cr_ring.visible:
		_cr_ring.queue_redraw()

func _cr_ring_draw() -> void:
	if cr_meet.is_empty() or not _cr_alive(cr_meet["c"]):
		return
	var lk: CreatureLook = (cr_meet["c"] as Dictionary)["node"]
	if not is_instance_valid(lk):
		return
	var at := lk.global_position + Vector3(0, lk.top * 0.55, 0)
	if cam.is_position_behind(at):
		return
	# холст интерфейса и картинка мира могут быть разного размера
	var vs := cam.get_viewport().get_visible_rect().size
	var p := cam.unproject_position(at) / vs * _cr_ring.size
	var u := _cr_ring.size.y / 720.0
	var gold := Color(1.0, 0.82, 0.38)
	var band := float(cr_meet["band"]) * CR_RING * u
	var r := CR_RING * u
	_cr_ring.draw_arc(p, CR_GOAL * r, 0.0, TAU, 64, Color(0, 0, 0, 0.35), band + 4.0 * u, true)
	_cr_ring.draw_arc(p, CR_GOAL * r, 0.0, TAU, 64, Color(gold, 0.6), band, true)
	var k := float(cr_meet["k"])
	var hit := absf(k - CR_GOAL) <= float(cr_meet["band"]) * 0.5
	_cr_ring.draw_arc(p, maxf(2.0, k * r), 0.0, TAU, 72, Color(0, 0, 0, 0.45), 6.0 * u, true)
	_cr_ring.draw_arc(p, maxf(2.0, k * r), 0.0, TAU, 72, Color.WHITE if hit else Color(1, 1, 1, 0.75), 3.5 * u, true)
	var f := float(cr_meet["flash"])
	if f != 0.0:
		_cr_ring.draw_arc(p, r * (1.35 - 0.3 * absf(f)), 0.0, TAU, 64, Color(gold if f > 0.0 else Color(1.0, 0.35, 0.3), absf(f)), 5.0 * u, true)
	var n := int(cr_meet["need"])
	for i in n:   # точки под кольцом: сколько моментов уже поймано
		var q := p + Vector2((float(i) - float(n - 1) * 0.5) * 20.0, 118.0) * u
		_cr_ring.draw_circle(q, 7.0 * u, Color(0, 0, 0, 0.5))
		_cr_ring.draw_circle(q, 5.0 * u, gold if i < int(cr_meet["got"]) else Color(1, 1, 1, 0.3))
	var font := _cr_ring.get_theme_default_font()
	var px := Game.ui_px(18)
	var tx := tr("[E] когда кольцо ляжет на золотое")
	var at2 := p + Vector2(-font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, 150.0 * u)
	_cr_ring.draw_string_outline(font, at2, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.6))
	_cr_ring.draw_string(font, at2, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)

# ───── ПРАВКА НА ХОДУ ─────

func _cr_hot() -> void:
	if not OS.has_feature("editor"):
		return
	var md := {}
	for f: String in [CR_FILE] + FileWatch.res(CR_DIR.trim_suffix("/")):
		if FileAccess.file_exists(f):
			md[f] = FileWatch.md5(f)
			var v := (load(f) as CreatureDef).own_vox if load(f) is CreatureDef else ""
			if v != "" and FileAccess.file_exists(v):
				md[v] = FileWatch.time(v)
	if not _cr_md.is_empty() and md != _cr_md:
		for f: String in md:
			if f.ends_with(".tres") and md[f] != _cr_md.get(f, ""):
				Game.reread(f)
		_cr_d = null
		_cr_kinds = []
		CreatureLook.forget()
		_cr_fresh()
		_log("Существа: новые настройки", Color(1.0, 0.85, 0.6))
	_cr_md = md

# заселить всё заново
func _cr_fresh() -> void:
	_cr_meet_end()
	for c: Dictionary in cr_wild.duplicate():
		_cr_gone(c, false)
	_cr_births = []
	_cr_lands = {}
