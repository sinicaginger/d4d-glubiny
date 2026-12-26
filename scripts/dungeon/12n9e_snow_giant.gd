extends "res://scripts/dungeon/12n9d_warm_lantern.gd"
# ГОРОСТУП: мирный великан в снегах (config/snow_giant.tres, SnowGiantDef). Тело и шаг — scripts/common/snow_giant.gd, здесь — где он ходит и что даёт.
# Ходит по редкой сетке ровных мест в снегах (_giant_net), место помнит sv["giant"]. На остальной мир не влияет: ставится последним.

const GIANT_FILE := "res://config/snow_giant.tres"
const GIANT_STEP := 5            # клеток между узлами сетки (10 м)

var _giant_d: SnowGiantDef = null
var _giant_md := ""
var _giant: SnowGiant
var _giant_kid: SnowGiant
var _giant_net := AStar2D.new()
var _giant_way := PackedVector2Array()
var _giant_rest := false
var _giant_t := 60.0             # сколько ещё идти или лежать, с
var _giant_wool := 0.0
var _giant_save := 0.0
var _giant_drops: Array = []

func _giant_def() -> SnowGiantDef:
	if _giant_d == null:
		_giant_d = load(GIANT_FILE) as SnowGiantDef if ResourceLoader.exists(GIANT_FILE) else null
		if _giant_d == null:
			_giant_d = SnowGiantDef.new()
			_giant_d.enabled = false
	return _giant_d

func _snow_build() -> void:
	super()
	_giant_build()

func _giant_build() -> void:
	for g: SnowGiant in [_giant, _giant_kid]:
		if is_instance_valid(g):
			g.queue_free()
	_giant = null
	_giant_kid = null
	_giant_hop = {}
	_giant_way.clear()
	_giant_md = FileAccess.get_md5(GIANT_FILE) if FileAccess.file_exists(GIANT_FILE) else ""
	var d := _giant_def()
	if not d.enabled or Game.nature_only() or try_biome != null:
		return
	_giant_ways()
	if _giant_net.get_point_count() < 12:
		return
	var was: Array = sv.get("giant", [])
	var at := Vector2(float(was[0]), float(was[1])) if was.size() == 3 and int(was[2]) == MAP_W else _giant_first()
	at = _giant_net.get_point_position(_giant_net.get_closest_point(at))
	var ground := func(x: float, z: float) -> float: return _surf_raw(x, z)
	_giant = SnowGiant.new()
	_giant.name = "SnowGiant"
	_giant.ground = ground
	world_root.add_child(_giant)
	_giant.build(d, 1.0, d.title.hash())
	_giant_rest = _is_night() and d.night_sleep
	_giant.stand(Vector3(at.x, 0, at.y), randf() * TAU, _giant_rest)
	_giant.step.connect(_giant_foot.bind(1.0))
	_giant_t = randf_range(d.walk_minutes.x, d.walk_minutes.y) * 60.0
	if d.calf:
		_giant_kid = SnowGiant.new()
		_giant_kid.name = "SnowGiantCalf"
		_giant_kid.ground = ground
		world_root.add_child(_giant_kid)
		_giant_kid.build(d, d.calf_size, d.title.hash() + 1)
		_giant_kid.stand(_giant_beside(), _giant.yaw, _giant_rest)
		_giant_kid.step.connect(_giant_foot.bind(d.calf_size * 0.5))

# узлы — ровные места в снегах без воды, дорог, домов и частого леса; соседние связаны, если между ними нет обрыва
func _giant_ways() -> void:
	_giant_net.clear()
	var ids := {}
	var shut := _busy_cells().map(func(c: Vector2i) -> Vector2: return Vector2(c))
	for m: Dictionary in shelters + captured_places + castles:
		if m.get("cell") is Vector2i:
			shut.append(Vector2(m["cell"] as Vector2i))
	if snow_crown.has("cell"):
		shut.append(Vector2(snow_crown["cell"] as Vector2i))
	for y in range(GIANT_STEP, MAP_H - GIANT_STEP, GIANT_STEP):
		for x in range(GIANT_STEP, MAP_W - GIANT_STEP, GIANT_STEP):
			var i := _idx(x, y)
			if _surf_biome_at(Vector2i(x, y)).id != "snow" or pool_map[i] == 1 or surf_reach[i] == 0:
				continue
			var at := Vector2(x, y)
			if shut.any(func(q: Vector2) -> bool: return at.distance_to(q) < 20.0):
				continue
			var lo := INF
			var hi := -INF
			var trees := 0
			var ok := true
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var c := Vector2i(x + dx, y + dy)
					var j := _idx(c.x, c.y)
					lo = minf(lo, floor_h[j])
					hi = maxf(hi, floor_h[j])
					ok = ok and pool_map[j] == 0
					if surf_props.has(c) and String(surf_props[c]) in ["tree", "rock"]:
						trees += 1
			if not ok or hi - lo > 5.0 or trees > 3:
				continue
			var id := ids.size()
			ids[Vector2i(x, y)] = id
			_giant_net.add_point(id, Vector2(_cc(Vector2i(x, y)).x, _cc(Vector2i(x, y)).z), 1.0 + trees * 0.7 + (3.0 if surf_road[i] == 1 else 0.0))
	for c: Vector2i in ids:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			var q: Vector2i = c + d * GIANT_STEP
			if ids.has(q) and absf(floor_h[_idx(c.x, c.y)] - floor_h[_idx(q.x, q.y)]) < 4.0:
				_giant_net.connect_points(ids[c], ids[q])
	# только самый большой связный кусок: на островке в пять шагов великану тесно
	var seen := {}
	var best: Array = []
	for id: int in ids.values():
		if seen.has(id):
			continue
		var part := [id]
		seen[id] = true
		var n := 0
		while n < part.size():
			for q: int in _giant_net.get_point_connections(part[n]):
				if not seen.has(q):
					seen[q] = true
					part.append(q)
			n += 1
		if part.size() > best.size():
			best = part
	var keep := {}
	for id: int in best:
		keep[id] = true
	for id: int in ids.values():
		if not keep.has(id):
			_giant_net.remove_point(id)

# в новом мире — где-нибудь неподалёку от короны, чтобы первый раз увидеть обоих
func _giant_first() -> Vector2:
	var o: Vector3 = snow_crown.get("o", _cc(village_cell))
	return Vector2(o.x, o.z)

func _giant_beside() -> Vector3:
	var k := _giant.k
	var w := _giant.position + Vector3(-5.5 * k, 0, -5.0 * k).rotated(Vector3.UP, _giant.yaw)
	return Vector3(w.x, _surf_raw(w.x, w.z), w.z)

func _giant_goal() -> Vector3:
	var at := Vector2(_giant.position.x, _giant.position.z)
	while not _giant_way.is_empty() and at.distance_to(_giant_way[0]) < 5.0:
		_giant_way.remove_at(0)
	if _giant_way.is_empty():
		var from := _giant_net.get_closest_point(at)
		var ids := _giant_net.get_point_ids()
		for i in 12:
			var to := ids[randi() % ids.size()]
			if _giant_net.get_point_position(to).distance_to(at) > 60.0 or i == 11:
				_giant_way = _giant_net.get_point_path(from, to)
				break
		if _giant_way.size() > 40:
			_giant_way = _giant_way.slice(0, 40)
	if _giant_way.is_empty():
		return _giant.position
	return Vector3(_giant_way[0].x, 0, _giant_way[0].y)

# двигается вместе с физикой: на спине стоит герой
func _cargo_pre(hvel: Vector3, sprint: bool, delta: float) -> Vector3:
	if surface and is_instance_valid(_giant) and not _giant.is_queued_for_deletion():
		_giant_tick(delta)
		if not _giant_hop.is_empty():
			_giant_hop_tick(delta)
			return Vector3.ZERO
	return super(hvel, sprint, delta)

func _giant_tick(delta: float) -> void:
	var d := _giant_def()
	var night := _is_night() and d.night_sleep
	_giant_t -= delta
	if night:
		_giant_rest = true
		_giant_t = minf(_giant_t, 8.0)
	elif _giant_t <= 0.0:
		_giant_rest = not _giant_rest
		var m := d.rest_minutes if _giant_rest else d.walk_minutes
		_giant_t = randf_range(m.x, m.y) * 60.0
	var p := _giant.position
	_giant.live(delta, _giant_goal() if not _giant_rest else p, d.walk, _giant_rest)
	if is_instance_valid(_giant_kid):
		var by := _giant_beside()
		var far := _giant_kid.position.distance_to(by)
		_giant_kid.live(delta, by if far > 3.0 else _giant_kid.position + Vector3(sin(_giant.yaw), 0, cos(_giant.yaw)) * (6.0 if _giant.speed > 0.3 else 0.0),
			d.walk * (1.0 if far < 4.0 else 1.5 if far < 9.0 else 2.2), _giant_rest and far < 9.0)
	_giant_wool += p.distance_to(_giant.position)
	if d.wool_every > 0.0 and _giant_wool > d.wool_every:
		_giant_wool = 0.0
		_giant_shed()
	_giant_save -= delta
	if _giant_save <= 0.0:
		_giant_save = 3.0
		sv["giant"] = [snappedf(p.x, 0.1), snappedf(p.z, 0.1), MAP_W]
		_giant_note()

# ───── НА СПИНУ И ОБРАТНО ─────

var _giant_hop: Dictionary = {}   # from, t, up: куда лезет герой

func _giant_top() -> Vector3:
	return _giant.back.global_transform * (Vector3(0.0, 3.1, 0.9) * _giant.k) + Vector3(0, 0.95, 0)

func _giant_foot_place() -> Vector3:
	var p := player.global_position - _giant.position
	var side := 1.0 if p.rotated(Vector3.UP, -_giant.yaw).x > 0.0 else -1.0
	var w := _giant.position + Vector3(4.3 * side * _giant.k, 0, 0.0).rotated(Vector3.UP, _giant.yaw)
	return Vector3(w.x, _surf_raw(w.x, w.z) + 1.0, w.z)

func _find_interact() -> Dictionary:
	var best := super()
	if not surface or driving or riding or rope_on or not is_instance_valid(_giant) or not _giant_hop.is_empty() or not String(best.get("kind", "")) in ["", "plant", "litter", "rope_plan"]:
		return best
	var pp := player.global_position
	var rel := (pp - _giant.back.global_position).rotated(Vector3.UP, -_giant.yaw) / _giant.k
	if absf(rel.x) < 2.6 and absf(rel.z) < 4.6 and rel.y > 1.8:
		return {"kind": "giant", "down": true, "pos": pp}
	if _giant.lie > 0.9 and _giant.reach(pp) < 2.2 and absf(pp.y - _giant.position.y) < 3.0:
		return {"kind": "giant", "down": false, "pos": pp}
	return best

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) == "giant":
		return "[E] Съехать по шерсти" if it["down"] else "[E] Забраться на спину"
	return super(it)

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "giant":
		super()
		return
	_giant_hop = {"from": player.global_position, "t": 0.0, "up": not bool(cur_interact["down"])}
	Audio.play("climb", player.global_position, -3.0)

func _giant_hop_tick(delta: float) -> void:
	if player_hp <= 0.0:
		_giant_hop = {}
		return
	var up: bool = _giant_hop["up"]
	_giant_hop["t"] = float(_giant_hop["t"]) + delta / (1.1 if up else 0.8)
	var k := clampf(float(_giant_hop["t"]), 0.0, 1.0)
	var a: Vector3 = _giant_hop["from"]
	var b := _giant_top() if up else _giant_foot_place()
	var q := a.lerp(b, smoothstep(0.35, 1.0, k) if up else smoothstep(0.0, 0.7, k))   # вверх — сначала по боку, вниз — сначала к краю
	q.y = lerpf(a.y, b.y, smoothstep(0.0, 0.75, k) if up else smoothstep(0.2, 1.0, k)) + (0.35 * sin(k * PI))
	player.global_position = q
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = q.y
	if k >= 1.0:
		_giant_hop = {}

func _giant_shed() -> void:
	_giant_drops = _giant_drops.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	if _giant_drops.size() >= _giant_def().wool_most:
		return
	var it := _mat_item("warmwool", 1 + randi() % 2)
	if it.is_empty():
		return
	var p := _giant.position - Vector3(sin(_giant.yaw), 0, cos(_giant.yaw)) * 6.0 * _giant.k
	_drop_item(Vector3(p.x, _surf_raw(p.x, p.z), p.z), it)
	_giant_drops.append(pickups[-1]["node"])

func _giant_foot(at: Vector3, big: float) -> void:
	var far := at.distance_to(player.global_position)
	if far > 70.0:
		return
	_burst(at + Vector3.UP * 0.2, Color(0.95, 0.97, 1.0), int(10 * big) + 3, 2.2 * big + 0.5)
	Audio.play("land_hard", at, lerpf(-6.0, -26.0, far / 70.0) - (1.0 - big) * 12.0)
	if big > 0.9 and far < 28.0 and _live():
		shake = maxf(shake, _giant_def().shake * (1.0 - far / 28.0))

func _giant_note() -> void:
	var tx := _giant_def().first_note
	if tx == "" or cam == null or scr != "play" or poi_done.has("giant_note"):
		return
	var to := _giant.position + Vector3.UP * 7.0 * _giant.k - cam.global_position
	if to.length() > 130.0 or to.normalized().dot(-cam.global_basis.z) < 0.85 or not _los(cam.global_position, cam.global_position + to - to.normalized() * 8.0):
		return
	poi_done.append("giant_note")
	_say(tx, 6.0)

# у бока и на спине тепло
func _climate_cold(night_rate: float, cloth: int, dt: float) -> float:
	var r := super(night_rate, cloth, dt)
	var d := _giant_def()
	if surface and d.warm_near > 0.0 and is_instance_valid(_giant) and _giant.reach(player.global_position) < d.warm_near and absf(player.global_position.y - _giant.position.y) < 14.0 * _giant.k:
		return minf(r, -d.warm)
	return r

func _sand_hot() -> void:
	super()
	if not surface or try_biome != null or Game.nature_only() or not OS.has_feature("editor") or not FileAccess.file_exists(GIANT_FILE):
		return
	if _giant_md != FileAccess.get_md5(GIANT_FILE):
		_giant_d = Game.reread(GIANT_FILE) as SnowGiantDef
		_giant_build()
