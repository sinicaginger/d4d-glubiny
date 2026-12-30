extends "res://scripts/dungeon/12n4c_friend_grow.gd"
# ДРУГ ОТКРЫВАЕТ ПУТЬ: через воду перевозит (help = «Легче плыть»), на скалу поднимает (help = «Легче лезть»).
# Мороз и жара — 12n2_friends.gd (help = «Греет», «Освежает»). Галочка и числа — config/creatures.tres → «Друг открывает путь».
# Кирка и завалы живут отдельно: друг поднимает только на землю и скалы (метка "climb"), ни в замок, ни сквозь породу не проведёт.
# В dungeon.gd это _ferry_k, _ferry_cost, _ferry_up (плавание, вид героя) и _fr_lift_move (движение).

const LIFT_TIME := 0.16          # секунд на метр высоты
var _ferry := {}                 # друг, который везёт по воде
var _ferry_told := {}
var _ferry_y := 0.0              # насколько герой поднят над водой на спине, плавно
var _lift := {}                  # подъём идёт: {f, from, to, t, time}
var _lift_plan := {}             # куда сейчас можно: {f, to, h}
var _lift_t := 0.0

func _paths_on() -> bool:
	return _crd().paths and _crd().help and _crd().enabled

func _fr_path_text(k: CreatureDef) -> String:
	if not _paths_on():
		return ""
	match k.help:
		2: return "перевозит через воду"
		3: return "поднимает на скалы до %d м" % int(_lift_high(k.id))
	return ""

# кто умеет и ближе всех. Едет сидя — не в счёт
func _path_friend(kind: int, far: float) -> Dictionary:
	var best := {}
	for f: Dictionary in _fr:
		if (f["def"] as CreatureDef).help != kind or _fr_out(f) or f.has("sit") or f.has("roll") or not is_instance_valid(f["node"]):
			continue
		var m := (f["node"] as Node3D).global_position.distance_to(player.global_position)
		if m < far:
			far = m
			best = f
	return best

func _fr_tick(delta: float) -> void:
	_ferry_find()
	_lift_find(delta)
	super(delta)
	_ferry_y = move_toward(_ferry_y, _ferry_want(), delta * 2.5)

# ───── ПО ВОДЕ ─────

func _ferry_find() -> void:
	if not _paths_on() or not swimming or driving or riding:
		_ferry = {}
		return
	if not _ferry.is_empty() and _fr.any(func(f: Dictionary) -> bool: return is_same(f, _ferry)):
		return
	_ferry = _path_friend(2, 40.0)
	if not _ferry.is_empty() and not _ferry_told.has(_ferry["id"]):
		_ferry_told[_ferry["id"]] = true
		_say(_crd().ferry_text % _cr_name(_ferry["id"]), 3.0)

func _ferry_here() -> bool:
	return not _ferry.is_empty() and is_instance_valid(_ferry["node"]) and bool(_ferry.get("tow", false))

func _ferry_big() -> bool:
	return _ferry_here() and _fr_form(_ferry["id"]) != _cr_def(_ferry["id"])

func _ferry_k() -> float:
	return (_crd().ferry_grown if _ferry_big() else _crd().ferry_speed) if _ferry_here() else 1.0

func _ferry_cost() -> float:
	return 0.0 if _ferry_here() else 1.0

# высота спины над водой: на ней сидит герой
func _ferry_want() -> float:
	if not _ferry_big():
		return 0.0
	return CFG.swim_float + 0.9 + _ferry_back(_ferry["node"]) - 0.12

func _ferry_back(lk: CreatureLook) -> float:
	return float(lk.back_y()) - _ferry_sink(lk)

func _ferry_sink(lk: CreatureLook) -> float:
	return lk.back_y() * 0.55

func _ferry_up() -> float:
	return _ferry_y if swimming else 0.0

func _fr_live(f: Dictionary, i: int, delta: float) -> void:
	if not _lift.is_empty() and is_same(f, _lift["f"]):
		_fr_always(f, delta)
		(f["node"] as CreatureLook).step(delta, 0.0)
		return
	if _ferry.is_empty() or not is_same(f, _ferry):
		f.erase("tow")
		super(f, i, delta)
		return
	_fr_always(f, delta)
	var lk: CreatureLook = f["node"]
	var pp := player.global_position
	var yaw := _fr_yaw
	var lvl := float(liquid_lvl.get(_cell_of(pp), pp.y + CFG.swim_float))
	var big := _fr_form(f["id"]) != _cr_def(f["id"])
	var at := Vector3(pp.x, lvl - _ferry_sink(lk) + sin(_t * 2.2) * 0.03, pp.z) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.4 if big else -(0.55 + _fr_wide(f)))
	var pull := lk.position.distance_to(at)
	if not bool(f.get("tow", false)):
		lk.position = lk.position.move_toward(at, maxf(12.0, pull * 3.0) * delta)      # спешит на помощь
		if pull < 0.4:
			f["tow"] = true
			_burst(at + Vector3(0, 0.3, 0), Color(0.75, 0.92, 1.0), 16, 3.0)
			_cr_cry(f["def"], at, -4.0, 1.15)
	else:
		lk.position = at
	lk.rotation.y = lerp_angle(lk.rotation.y, yaw, 1.0 - exp(-10.0 * delta))
	lk.look_yaw = 0.0
	lk.eat = 0.0
	f["vel"] = Vector3.ZERO
	f["stuck"] = 0.0
	lk.swim(delta, Vector2(player.velocity.x, player.velocity.z).length())
	stamina = minf(MAX_STAMINA, stamina + 8.0 * delta)
	if player.velocity.length() > 2.0 and randf() < delta * 9.0:
		_burst(at + Basis(Vector3.UP, yaw) * Vector3(randf_range(-0.4, 0.4), _ferry_sink(lk), 0.5), Color(0.8, 0.95, 1.0), 2, 1.4)

# ───── НА СКАЛУ ─────

func _lift_high(id: String) -> float:
	var d := _crd()
	return d.lift_height + d.lift_level * float(_fr_lvl(id) - 1) + (d.lift_grown if _fr_big(id) else 0.0)

func _lift_ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, SEE_MASK, [player.get_rid()])
	q.collide_with_areas = false
	return player.get_world_3d().direct_space_state.intersect_ray(q)

func _lift_find(delta: float) -> void:
	_lift_t -= delta
	if _lift_t > 0.0:
		return
	_lift_t = 0.15
	_lift_plan = {}
	if not _lift.is_empty() or not _paths_on() or not surface or driving or riding or swimming or climbing or wall_on or rope_on or not player.is_on_floor():
		return
	var f := _path_friend(3, 14.0)
	if f.is_empty():
		return
	var top := _lift_spot(player.global_position, _look_flat(), _lift_high(f["id"]))
	if top != Vector3.INF:
		_lift_plan = {"f": f, "to": top, "h": top.y - player.global_position.y}

# край скалы впереди: сюда встанет герой. INF — нечего или слишком высоко
func _lift_spot(p: Vector3, dir: Vector3, high: float) -> Vector3:
	var wall := {}
	for y: float in [-0.2, 0.5]:
		wall = _lift_ray(p + Vector3(0, y, 0), p + Vector3(0, y, 0) + dir * 1.9)
		if not wall.is_empty():
			break
	if wall.is_empty() or not (wall["collider"] as Object).has_meta("climb") or absf((wall["normal"] as Vector3).y) > 0.72:
		return Vector3.INF
	var far := Vector2(wall["position"].x - p.x, wall["position"].z - p.z).length()
	var roof := p.y - 0.9 + high
	# над головой свободно
	var up := _lift_ray(p, Vector3(p.x, roof + 2.0, p.z))
	if not up.is_empty():
		roof = minf(roof, float(up["position"].y) - 2.0)
	var r := far + 0.6
	while r < far + 0.6 + maxf(3.0, high * 0.6):
		var q := Vector3(p.x, 0, p.z) + dir * r
		var dn := _lift_ray(Vector3(q.x, roof + 0.05, q.z), Vector3(q.x, p.y + 0.3, q.z))
		r += 0.45
		if dn.is_empty() or (dn["normal"] as Vector3).y < 0.75 or not (dn["collider"] as Object).has_meta("climb"):
			continue
		var to: Vector3 = (dn["position"] as Vector3) + Vector3(0, 0.95, 0)
		if to.y - p.y < 1.2:       # это и сам перешагнёт
			continue
		# ни сквозь скалу, ни под навес
		if not _lift_ray(Vector3(p.x, to.y + 0.3, p.z), to + Vector3(0, 0.3, 0)).is_empty() or not _lift_ray(to, to + Vector3(0, 1.1, 0)).is_empty():
			continue
		if _edge_open(_cell_of(to)):
			return to
	return Vector3.INF

func _edge_open(c: Vector2i) -> bool:
	return _inb(c.x, c.y) and not (pool_map.size() > 0 and pool_map[_idx(c.x, c.y)] == 1)

func _find_interact() -> Dictionary:
	if not _lift.is_empty():
		return {}
	var best := super()
	if _lift_plan.is_empty() or not String(best.get("kind", "")) in ["", "friend", "rope_plan"] or not cr_meet.is_empty():
		return best
	if not is_instance_valid(_lift_plan["f"]["node"]):
		return best
	return {"kind": "fr_lift", "plan": _lift_plan, "pos": player.global_position + _look_flat()}

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "fr_lift":
		return super(it)
	return "[E] Наверх, %d м: %s поднимет" % [int(round(it["plan"]["h"])), _cr_name(it["plan"]["f"]["id"])]

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "fr_lift":
		super()
		return
	var pl: Dictionary = cur_interact["plan"]
	cur_interact = {}
	_lift_plan = {}
	if not is_instance_valid(pl["f"]["node"]):
		return
	var from := player.global_position
	_lift = {"f": pl["f"], "from": from, "to": pl["to"], "t": 0.0, "time": 0.5 + LIFT_TIME * float(pl["h"])}
	_cr_cry(pl["f"]["def"], from, -3.0, 1.1)
	Audio.play("jump", from)
	_burst(from - Vector3(0, 0.8, 0), Color(0.9, 0.95, 1.0), 16, 3.0)

# → dungeon.gd: пока поднимает, герой не ходит сам
func _fr_lift_move(delta: float) -> bool:
	if _lift.is_empty():
		return false
	var a: Vector3 = _lift["from"]
	var b: Vector3 = _lift["to"]
	_lift["t"] = float(_lift["t"]) + delta
	var k := clampf(float(_lift["t"]) / float(_lift["time"]), 0.0, 1.0)
	# сначала вверх, потом вперёд, и на край опускается сверху
	var y := lerpf(a.y, b.y + 0.35, smoothstep(0.0, 0.78, k)) - 0.35 * smoothstep(0.85, 1.0, k)
	var s := smoothstep(0.62, 0.98, k)
	player.global_position = Vector3(lerpf(a.x, b.x, s), y, lerpf(a.z, b.z, s))
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = player.global_position.y
	jump_buf = 0.0
	var lk: Variant = _lift["f"]["node"]
	if is_instance_valid(lk):
		var c: CreatureLook = lk
		c.global_position = player.global_position - Vector3(0, 0.9 + c.back_y() * 0.9, 0)
		c.rotation.y = player.rotation.y
	if k >= 1.0 or player_hp <= 0.0:
		fall_peak = player.global_position.y
		_lift = {}
	return true

func _fr_clear() -> void:
	super()
	_ferry = {}
	_lift = {}
	_lift_plan = {}
