extends "res://scripts/dungeon/12j_oil.gd"
# ОБОЧИНА: оранжевые конусы и старые автоматы. Настройки — config/roadside.tres (RoadsideDef) и config/vending/*.tres (VendingDef),
# вид — scripts/car/cone_look.gd и vending_look.gd.
# Всё ставится последним, на уже готовый мир, со своим счётчиком случайностей: сам мир от этого не меняется, а правка настроек
# переставляет только конусы и автоматы. В сохранении ничего нет: из номера мира места каждый раз выходят теми же.

const SIDE_FILE := "res://config/roadside.tres"
const SIDE_VEND := "res://config/vending/"
const SIDE_SEE := 170.0          # дальше конусы не рисуются, м

var side_cones: Array = []       # {node, home, live: летит или катится, moved}
var side_vends: Array = []       # записи из interacts и те же поля, если E выключено: {kind, pos, node, def, dead}
var _side_root: Node3D
var _side_d: RoadsideDef
var _side_defs: Array = []
var _side_rng := RandomNumberGenerator.new()
var _side_t := 0.0
var _side_md: Dictionary = {}
var _side_real := false

func _side() -> RoadsideDef:
	if _side_d == null:
		_side_d = load(SIDE_FILE) as RoadsideDef if ResourceLoader.exists(SIDE_FILE) else RoadsideDef.new()
	return _side_d

# ───── РАССТАНОВКА ─────

func _surf_stations_build() -> void:
	super()
	_side_build()

func _side_build() -> void:
	if is_instance_valid(_side_root):
		_side_root.queue_free()
	for it: Dictionary in side_vends:
		interacts.erase(it)
	if String(cur_interact.get("kind", "")) == "vending":
		cur_interact = {}
	side_cones = []
	side_vends = []
	_side_real = _car_real()
	_side_root = Node3D.new()
	_side_root.name = "Roadside"
	world_root.add_child(_side_root)
	var d := _side()
	VendingLook.forget()
	_side_defs = _dir_res(SIDE_VEND).filter(func(r: Resource) -> bool: return r is VendingDef and (r as VendingDef).enabled and (r as VendingDef).often > 0.0)
	_side_shops(d)
	if d.enabled and d.machines and not _side_defs.is_empty():
		_side_rng.seed = hash("vending") + int(surf_loc.get("seed", 1))
		_side_machines(d)
	if d.enabled and d.cones:
		_side_rng.seed = hash("cones") + int(surf_loc.get("seed", 1))
		_side_cones(d)
	print("Обочина: конусов ", side_cones.size(), ", автоматов ", side_vends.size())

# дороги, вдоль которых ставим: шоссе, а если его нет — все
func _side_lines() -> Array:
	if not surf_highway.is_empty():
		return [[surf_highway, surf_highway_hw]]
	var out := []
	for i in surf_road_pts.size():
		out.append([surf_road_pts[i], surf_road_hw[i]])
	return out

func _side_dir(pts: PackedVector2Array, i: int) -> Vector2:
	return (pts[mini(i + 3, pts.size() - 1)] - pts[maxi(i - 3, 0)]).normalized()

# у заправки, внутри хайвея или в воде автоматам и рядам конусов не место
func _side_clear(p: Vector2, away: float) -> bool:
	var c := _cell_of(Vector3(p.x, 0, p.y))
	if c.x < 5 or c.y < 5 or c.x > MAP_W - 6 or c.y > MAP_H - 6 or not _walk(c) or pool_map[_idx(c.x, c.y)] == 1:
		return false
	for s: Dictionary in stations:
		if Vector2(s["pos"].x, s["pos"].z).distance_to(p) < away:
			return false
	return true

# ───── АВТОМАТЫ ─────

# у магазина на заправке: места под автоматы знает station_look.gd
func _side_shops(d: RoadsideDef) -> void:
	var on := d.enabled and d.machines and d.station_row > 0 and not _side_defs.is_empty()
	for s: Dictionary in stations:
		if is_instance_valid(s["look"]) and (s["look"] as StationLook).vending != on:
			(s["look"] as StationLook).vending = on
			(s["look"] as StationLook).build(_car_real(), _fuel())

func _side_machines(d: RoadsideDef) -> void:
	for s: Dictionary in stations:
		if not is_instance_valid(s["look"]):
			continue   # своя модель заправки: где там вход, неизвестно
		var xf := Transform3D(Basis(Vector3.UP, float(s["yaw"])), s["pos"])
		var was: VendingDef = null
		for k in mini(d.station_row, StationLook.VENDING.size()):
			was = _vend_pick(was)
			_vend_put(xf * Transform3D(Basis(), StationLook.VENDING[k]), was, d)
	var spots := _side_spots(d)
	var need := int(round(float(d.stops) * _big_k()))
	var home := _cc(village_cell)
	var put: Array[Vector2] = []
	while put.size() < need and not spots.is_empty():
		# первое место — ближайшее к родной деревне, каждое следующее — подальше от уже занятых
		var best := -1
		var bs := -INF
		for i in spots.size():
			var at: Vector2 = spots[i]["at"]
			var sc := -at.distance_to(Vector2(home.x, home.z))
			if not put.is_empty():
				sc = INF
				for q: Vector2 in put:
					sc = minf(sc, q.distance_to(at))
				if sc < 60.0:
					continue
			if sc > bs:
				bs = sc
				best = i
		if best < 0:
			break
		put.append(spots[best]["at"])
		_side_stop(spots[best], d, put.size() == 1)

# ровные места сбоку от дороги
func _side_spots(d: RoadsideDef) -> Array:
	var out := []
	var half := float(d.in_row) * 0.55 + 0.4
	var far := maxf(40.0, _home_far(maxf(_wdef().places_home, _tale_far())))   # у деревни автоматам не место: там сказка
	for ln: Array in _side_lines():
		var pts: PackedVector2Array = ln[0]
		var hws: PackedFloat32Array = ln[1]
		for i in range(40, pts.size() - 40, 12):
			var dir := _side_dir(pts, i)
			for side: float in [-1.0, 1.0]:
				var to := dir.orthogonal() * side   # от дороги к автоматам
				var at := pts[i] + to * (hws[i] + 1.7)
				if not _side_clear(at, 45.0) or not _home_ok(_cell_of(Vector3(at.x, 0, at.y)), far) or sw_cells.has(_cell_of(Vector3(at.x, 0, at.y))):
					continue
				var lo := INF
				var hi := -INF
				var ok := true
				for a: float in [-half, 0.0, half]:
					for b: float in [-0.9, 0.0, 0.7]:
						var q := at + dir * a + to * b
						var h := _surf_raw(q.x, q.y)
						lo = minf(lo, h)
						hi = maxf(hi, h)
						ok = ok and not _road_at(q.x, q.y) and String(surf_props.get(_cell_of(Vector3(q.x, 0, q.y)), "path")) == "path"
				if ok and hi - lo < 0.45:
					out.append({"at": at, "to": to, "h": hi, "drop": hi - lo})
	return out

# бетонная плита и на ней от одного до in_row автоматов лицом к дороге
# (main — ближайшее к деревне: там полный ряд, и первым стоит автомат из первого файла, то есть кола)
func _side_stop(sp: Dictionary, d: RoadsideDef, main: bool) -> void:
	var at: Vector2 = sp["at"]
	var to: Vector2 = sp["to"]
	var n := d.in_row if main else _side_rng.randi_range(1, d.in_row)
	var xf := Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)), Vector3(at.x, float(sp["h"]) + 0.06, at.y))
	var w := float(n) * 1.08 + 0.7
	var tall := float(sp["drop"]) + 0.5
	var slab := Node3D.new()
	_side_root.add_child(slab)
	slab.transform = xf
	_mesh_box(slab, Vector3(0, -tall * 0.5, -0.1), Vector3(w, tall, 1.7), Color(0.44, 0.42, 0.39))
	_side_solid(xf, Vector3(0, -tall * 0.5, -0.1), Vector3(w, tall, 1.7))
	var was: VendingDef = null
	for k in n:
		was = _side_defs[0] if main and k == 0 else _vend_pick(was)
		var o := Vector3((float(k) - float(n - 1) * 0.5) * 1.08, 0, 0.1)
		_vend_put(xf * Transform3D(Basis(Vector3.UP, _side_rng.randf_range(-0.05, 0.05)), o), was, d)

func _side_solid(xf: Transform3D, mid: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	_side_root.add_child(b)
	b.transform = xf
	var bx := BoxShape3D.new()
	bx.size = size
	var cs := CollisionShape3D.new()
	cs.shape = bx
	cs.position = mid
	b.add_child(cs)

# какой автомат: чаще те, у кого больше often; два одинаковых рядом — только если других нет
func _vend_pick(was: VendingDef) -> VendingDef:
	var pool := _side_defs.filter(func(v: VendingDef) -> bool: return v != was)
	if pool.is_empty():
		pool = _side_defs
	var sum := 0.0
	for v: VendingDef in pool:
		sum += v.often
	var r := _side_rng.randf() * sum
	for v: VendingDef in pool:
		r -= v.often
		if r <= 0.0:
			return v
	return pool[-1]

func _vend_put(xf: Transform3D, v: VendingDef, d: RoadsideDef) -> void:
	var lk := VendingLook.new()
	_side_root.add_child(lk)
	lk.transform = xf
	lk.dead = _side_rng.randf() < d.broken
	lk.blink = _side_rng.randf() < d.flicker
	lk.phase = _side_rng.randf() * 100.0
	lk.build(v, d, _side_real)
	_side_solid(xf, Vector3(0, VendingLook.SIZE.y * 0.5, 0), VendingLook.SIZE)
	var it := {"kind": "vending", "pos": xf * Vector3(0, 1.0, -0.5), "node": lk, "def": v, "dead": lk.dead}
	side_vends.append(it)
	if d.works_on_e:
		interacts.append(it)

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "vending":
		return super(it)
	var v: VendingDef = it["def"]
	return "[E] %s" % v.title + (" (%d зол.)" % v.price if v.price > 0 else "")

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "vending":
		super()
		return
	var it := cur_interact
	var v: VendingDef = it["def"]
	if bool(it["dead"]):
		_say(_side().broken_text, 1.8)
		Audio.play("block", it["pos"], -8.0, 0.6)
		return
	if int(sv.get("gold", 0)) < v.price:
		_say("Не хватает золота", 1.2)
		return
	sv["gold"] = int(sv.get("gold", 0)) - v.price
	_vend_give(it)

## Выдать банку даром: она выпивается сразу. Возвращает, что это было; "" — автомат сломан. Зовётся и отсюда, и когда сдают мусор
func _vend_give(it: Dictionary) -> String:
	if bool(it["dead"]):
		return ""
	var v: VendingDef = it["def"]
	player_hp = minf(max_hp, player_hp + max_hp * v.heal)
	need_rest = minf(100.0, need_rest + v.rest)
	need_warm = minf(100.0, need_warm + v.warm)
	Audio.play("block", it["pos"], -6.0, 0.7)   # банка стукнула о лоток
	Audio.play("potion", player.global_position)
	_say("%s\n%s" % [v.title, v.take_text] if v.take_text != "" else v.title, 2.2)
	return v.title

# ───── КОНУСЫ ─────

func _side_cones(d: RoadsideDef) -> void:
	var mesh := ConeLook.make(_side_real, d)
	var k := d.cone_height / ConeLook.H
	var hull := ConvexPolygonShape3D.new()
	var ps := PackedVector3Array()
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			for q: Vector2 in [Vector2(0.21, 0.0), Vector2(0.21, 0.045), Vector2(0.03, ConeLook.H)]:
				ps.append(Vector3(a * q.x, q.y, b * q.x) * k)
	hull.points = ps
	for ln: Array in _side_lines():
		var pts: PackedVector2Array = ln[0]
		var hws: PackedFloat32Array = ln[1]
		var km := float(pts.size()) * 0.5 / 1000.0
		_side_works(pts, hws, _side_count(d.works * km), d, mesh, hull)
		for n in _side_count(d.lost * km):
			var i := _side_rng.randi_range(20, maxi(20, pts.size() - 20))
			if i >= pts.size():
				continue
			var side := (_side_dir(pts, i).orthogonal()) * (1.0 if _side_rng.randf() < 0.5 else -1.0)
			for j in _side_rng.randi_range(1, 2):
				var p := pts[i] + side * (hws[i] + _side_rng.randf_range(-0.5, 1.1)) + _side_dir(pts, i) * float(j) * _side_rng.randf_range(0.7, 1.6)
				if _side_clear(p, 16.0):
					_side_cone(p, -INF, _side_rng.randf() < 0.45, d, mesh, hull)
	for s: Dictionary in stations:   # по углам въездов: два у одного края площадки, два у другого
		var xf := Transform3D(Basis(Vector3.UP, float(s["yaw"])), s["pos"])
		for j in d.at_station:
			var e := 1.0 if j % 2 == 0 else -1.0
			var q := xf * Vector3(e * (StationLook.PAD.x * 0.5 - 0.7), 0.08, -StationLook.PAD.y * 0.5 + 1.0 + float(j / 2) * 1.5)
			_side_cone(Vector2(q.x, q.z), q.y, false, d, mesh, hull)
	if d.sky_gap > 0.0:
		_side_sky(d, mesh, hull)

func _side_count(x: float) -> int:
	return int(x) + int(_side_rng.randf() < x - floorf(x))

# «дорожные работы», которые никто не закончил: ряд уходит от обочины к середине и тянется вдоль неё. Вторая полоса свободна
func _side_works(pts: PackedVector2Array, hws: PackedFloat32Array, count: int, d: RoadsideDef, mesh: Mesh, hull: Shape3D) -> void:
	var step := 5   # точек по 0.5 м между конусами
	var used: Array[int] = []
	for t in count * 12:
		if used.size() >= count:
			return
		var i0 := _side_rng.randi_range(30, maxi(30, pts.size() - 30 - d.works_cones * step))
		if i0 + d.works_cones * step >= pts.size() or used.any(func(u: int) -> bool: return absi(u - i0) < 240):
			continue
		var side := 1.0 if _side_rng.randf() < 0.5 else -1.0
		var at: Array[Vector2] = []
		for k in d.works_cones:
			var i := i0 + k * step
			var x := lerpf(hws[i] - 0.3, 0.35, clampf(float(k) / 3.0, 0.0, 1.0))
			var p := pts[i] + _side_dir(pts, i).orthogonal() * side * x
			if not _side_clear(p, 40.0):
				break
			at.append(p)
		if at.size() < d.works_cones:
			continue
		used.append(i0)
		for p: Vector2 in at:
			_side_cone(p + Vector2(_side_rng.randf_range(-0.12, 0.12), _side_rng.randf_range(-0.12, 0.12)), -INF, _side_rng.randf() < 0.08, d, mesh, hull)

# поперёк полотна перед каждым обрывом; посередине проезд к плите
func _side_sky(d: RoadsideDef, mesh: Mesh, hull: Shape3D) -> void:
	if sw_strips.is_empty() or not _sw_def().enabled:
		return
	var half := _sw_def().width * 0.5 - 1.2
	var free := _sw_def().slab_width * 0.5 + 0.5
	for g: Dictionary in _sw_gaps:
		for e: Array in [[int(g["i0"]), -1], [int(g["i1"]), 1]]:
			# от обрыва назад, пока под точкой не окажется целое полотно
			var i: int = e[0]
			while i > 4 and i < _sw_line.size() - 5 and absf(_sw_y(_sw_line[i].x, _sw_line[i].y) - _sw_h[i]) > 0.3:
				i += int(e[1])
			i = clampi(i + int(e[1]) * 4, 4, _sw_line.size() - 5)
			var x := _sw_dir(i).orthogonal()
			var o := -half
			while o <= half:
				var p := _sw_line[i] + x * o
				var y := _sw_y(p.x, p.y)
				if absf(o) > minf(free, half - d.sky_gap) and y != -INF:
					_side_cone(p, y, false, d, mesh, hull)
				o += d.sky_gap

func _side_cone(p: Vector2, y: float, lying: bool, d: RoadsideDef, mesh: Mesh, hull: Shape3D) -> void:
	var up := Vector3.UP
	if y == -INF:
		y = _surf_raw(p.x, p.y)
		up = Vector3(_surf_raw(p.x - 0.3, p.y) - _surf_raw(p.x + 0.3, p.y), 0.6, _surf_raw(p.x, p.y - 0.3) - _surf_raw(p.x, p.y + 0.3)).normalized()
	var bs := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, _side_rng.randf() * TAU)
	var pos := Vector3(p.x, y, p.y)
	if lying:
		# на боку: опирается на край основания и на макушку
		var k := d.cone_height / ConeLook.H
		bs = bs * Basis(Vector3.RIGHT, PI * 0.5 + atan2(0.18, ConeLook.H))
		pos += up * 0.21 * k
	var b := RigidBody3D.new()
	b.mass = 3.0
	b.collision_layer = 0   # об конус никто не спотыкается: ни колёса, ни герой, ни взгляды
	b.collision_mask = 1
	b.freeze = true
	b.angular_damp = 1.2
	b.linear_damp = 0.2
	var cs := CollisionShape3D.new()
	cs.shape = hull
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = SIDE_SEE
	b.add_child(mi)
	_side_root.add_child(b)
	b.transform = Transform3D(bs, pos)
	side_cones.append({"node": b, "home": b.transform, "live": false, "moved": false})

# Удар считаем сами, а не физикой: конус улетает, а машина и мотоцикл едут, будто его не было
func _side_knock() -> void:
	var by: Array = []   # [куда смотрит, скорость, половина ширины, половина длины]
	_veh_each(func() -> void:
		if is_instance_valid(car) and car.linear_velocity.length() > 0.7:
			by.append([car.global_transform.affine_inverse(), car.linear_velocity, 0.45 if car.cnt == 2 else 0.95, 1.15 if car.cnt == 2 else 1.95]))
	if not driving and Vector2(player.velocity.x, player.velocity.z).length() > 1.0:
		by.append([Transform3D(Basis(), player.global_position).affine_inverse(), player.velocity * 0.7, 0.42, 0.42])
	if by.is_empty():
		return
	for c: Dictionary in side_cones:
		var b: RigidBody3D = c["node"]
		var p := b.global_position
		for q: Array in by:
			var o: Vector3 = (q[0] as Transform3D) * p
			if absf(o.x) > float(q[2]) + 0.1 or absf(o.z) > float(q[3]) + 0.1 or o.y < -1.3 or o.y > 1.6:
				continue
			var v: Vector3 = q[1]
			if bool(c["live"]) and b.linear_velocity.dot(v) > v.length_squared() * 0.6:
				continue   # уже летит впереди
			var sp := v.length()
			var side := (q[0] as Transform3D).basis.inverse().x * signf(o.x + 0.001)
			b.freeze = false
			b.sleeping = false
			b.linear_velocity = v * randf_range(0.85, 1.1) + side * sp * randf_range(0.1, 0.3) + Vector3.UP * clampf(sp * 0.22, 0.6, 5.0)
			b.angular_velocity = v.cross(Vector3.DOWN).normalized() * minf(sp, 14.0) + Vector3(randf_range(-2, 2), randf_range(-4, 4), randf_range(-2, 2))
			if not bool(c["live"]):
				Audio.play("block", p, clampf(sp - 16.0, -14.0, -2.0), 0.55)
			c["live"] = true
			c["moved"] = true
			break

# ───── КАДР ─────

func _car_frame(delta: float) -> void:
	super(delta)
	if not is_instance_valid(_side_root):
		return
	if scr == "play" and _side().knock:
		_side_knock()
	var night := _is_night()
	var pp := player.global_position
	for it: Dictionary in side_vends:   # мигают только те, что рядом
		var lk: VendingLook = it["node"]
		if lk.blink and not lk.dead and night and lk.global_position.distance_squared_to(pp) < 6400.0:
			var t := _t + lk.phase
			lk.shine(true, 1.0 if sin(t * 0.9) + sin(t * 2.3) < 0.9 else (0.15 if sin(t * 41.0) + sin(t * 27.0) > 0.0 else 0.85))
	_side_t += delta
	if _side_t < 1.0:
		return
	_side_t = 0.0
	for it: Dictionary in side_vends:
		var lk: VendingLook = it["node"]
		if not (lk.blink and night):
			lk.shine(night, 1.0)
	for c: Dictionary in side_cones:
		var b: RigidBody3D = c["node"]
		if bool(c["live"]) and (b.sleeping or b.global_position.y < _surf_raw(b.global_position.x, b.global_position.z) - 3.0):
			b.freeze = true
			c["live"] = false
		if bool(c["moved"]) and _side().stand_up and b.global_position.distance_to(pp) > 90.0 and (c["home"] as Transform3D).origin.distance_to(pp) > 90.0:
			b.freeze = true
			b.transform = c["home"]
			c["live"] = false
			c["moved"] = false
	if _side_real != _car_real():
		_side_build()
	_side_hot()

# правка настроек на ходу
func _side_hot() -> void:
	if not OS.has_feature("editor"):
		return
	var md := {}
	for f: String in [SIDE_FILE] + Game._list_res(SIDE_VEND.trim_suffix("/")):
		if FileAccess.file_exists(f):
			md[f] = FileAccess.get_md5(f)
	if not _side_md.is_empty() and md != _side_md:
		for f: String in md:
			if md[f] != _side_md.get(f, ""):
				Game.reread(f)
		_side_d = null
		_side_build()
		_log("Конусы и автоматы: новые настройки", Color(1.0, 0.85, 0.6))
	_side_md = md
