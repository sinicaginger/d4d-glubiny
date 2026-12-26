extends "res://scripts/dungeon/12f2_umbrella_ride.gd"
# БЕНЗИН И ЗАПРАВКИ: расход, канистра, полоска бака, расстановка заправок. Настройки — config/fuel.tres (FuelDef),
# запас хода — tank_range у машины и мотоцикла, вид заправки — scripts/car/station_look.gd.
# Клеток заправок нет в сохранении: они каждый раз выходят теми же из номера мира. Бак и канистра хранятся у героя.

const FUEL_FILE := "res://config/fuel.tres"

var stations: Array = []    # {cell, pos, yaw, look}
var fuel_can := false       # канистра с собой
var _fuel_d: FuelDef
var _fuel_md := ""
var _fuel_hot_t := 0.0
var _fuel_said := false     # про пустой бак уже сказано
var _fuel_low := false
var _fuel_fill := false     # сейчас наливается
var _fuel_paid := 0.0
var _fuel_k := 1.0          # средний расход за последние полсотни метров: в гору и по песку запас хода честно тает
var _fuel_bar: ColorRect
var _fuel_bar_in: ColorRect
var _fuel_lbl: Label

func _fuel() -> FuelDef:
	if _fuel_d == null:
		_fuel_d = load(FUEL_FILE) as FuelDef if ResourceLoader.exists(FUEL_FILE) else FuelDef.new()
	return _fuel_d

# ───── СОХРАНЕНИЕ (у героя в этом мире) ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	var tanks := []
	_veh_each(func() -> void: tanks.append(_car_gas))
	h["fuel"] = {"tanks": tanks, "can": fuel_can}

func _hero_load() -> void:
	super()
	var hs: Variant = sv.get("heroes")
	var w: Variant = (hs as Dictionary).get(_hero_id(), {}) if hs is Dictionary else {}
	var s: Dictionary = (w as Dictionary).get("fuel", {}) if w is Dictionary else {}
	var tanks: Array = s.get("tanks", [])
	fuel_can = bool(s.get("can", _fuel().can_start)) and _fuel().can > 0.0
	_veh_each(func() -> void: _car_gas = clampf(float(tanks[_veh_i]), 0.0, 1.0) if _veh_i < tanks.size() else 1.0)

# ───── РАССТАНОВКА ─────

# Стоят у дороги и вдоль неё: площадка — у самой обочины ровного прямого куска, лицом к дороге.
# Каждая следующая — как можно дальше от уже стоящих: по карте расходятся ровно, и до ближайшей везде похожий путь
func _surf_stations() -> void:
	stations.clear()
	var d := _fuel()
	if not d.enabled:
		return
	var homes: Array = [village_cell]
	for vz: Dictionary in surf_villages:
		homes.append(vz["cell"])
	var spots := _station_spots(homes, float(d.from_village))
	var wild := false
	var apart := STATION_APART
	var need := int(round(float(d.stations) * _big_k()))   # больше карта — больше заправок
	while stations.size() < need:
		var best := {}
		var bs := -INF
		for sp: Dictionary in spots:
			var far := float(MAP_W) * 0.4
			for s: Dictionary in stations:
				far = minf(far, Vector2((sp["cell"] as Vector2i) - (s["cell"] as Vector2i)).length())
			var sc := far - float(sp["rough"]) * 5.0
			if far >= apart and sc > bs:
				bs = sc
				best = sp
		if best.is_empty():
			if wild:
				break
			if apart > 14.0 and not surf_highway.is_empty():
				apart -= 6.0   # у шоссе тесно — лучше поближе друг к другу, чем в поле
				continue
			wild = true   # у дорог места кончились (или дорог нет) — остальные в чистом поле
			spots = _station_wild(homes, float(d.from_village))
			continue
		_station_put(best)
	print("Заправки: ", stations.size(), ", у дороги: ", stations.filter(func(s: Dictionary) -> bool: return bool(s["road"])).size())

const STATION_APART := 26.0   # не ближе друг к другу, клеток

# места у дорог: дорога там идёт прямо вдоль одной из сторон света и почти без уклона
func _station_spots(homes: Array, away: float) -> Array:
	var out: Array = []
	var half := int(StationLook.PAD.x * 0.5 / HM_RES)
	for ri in surf_road_pts.size():
		if not surf_highway.is_empty() and surf_road_pts[ri] != surf_highway:
			continue   # есть шоссе — заправки только у него
		var pts: PackedVector2Array = surf_road_pts[ri]
		var hws: PackedFloat32Array = surf_road_hw[ri]
		for i in range(half, pts.size() - half, 3):
			var a := pts[i - half]
			var b := pts[i + half]
			var c := pts[i]
			var along_x := absf(b.x - a.x) > absf(b.y - a.y)
			var bend := 0.0
			var lo := INF
			var hi := -INF
			for k in range(-half, half + 1, 4):
				var q := pts[i + k]
				bend = maxf(bend, absf(q.y - c.y) if along_x else absf(q.x - c.x))
				if bend > 1.2:
					break
				var h := _surf_raw(q.x, q.y)
				lo = minf(lo, h)
				hi = maxf(hi, h)
			if bend > 1.2 or hi - lo > (2.2 if surf_highway.is_empty() else 4.0):
				continue
			var hw := 0.0   # дорога здесь где шире, где уже: отступаем от самого широкого места
			for k in range(-half, half + 1, 4):
				hw = maxf(hw, hws[i + k])
			var off := hw + StationLook.PAD.y * 0.5
			for side: float in [-1.0, 1.0]:
				# от дороги к середине площадки; −Z заправки смотрит на дорогу
				var to := Vector2(0, side) if along_x else Vector2(side, 0)
				var m := c + to * (off + bend * 0.5)
				var rough := _station_rough(m, along_x, homes, away)
				if rough < (4.5 if surf_highway.is_empty() else 6.5):
					out.append({"cell": _cell_of(Vector3(m.x, 0, m.y)), "at": m, "h": (lo + hi) * 0.5, "yaw": atan2(to.x, to.y), "rough": rough + (hi - lo), "road": true, "wide": hw * 2.0})
	return out

func _station_wild(homes: Array, away: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("fuel") + int(surf_loc.get("seed", 1))
	var edge := maxi(16, int(MAP_W * 0.09))
	var out: Array = []
	for t in 500:
		var p := _cc(Vector2i(rng.randi_range(edge, MAP_W - 1 - edge), rng.randi_range(edge, MAP_H - 1 - edge)))
		var turn := rng.randi() % 4
		var rough := _station_rough(Vector2(p.x, p.z), turn % 2 == 0, homes, away)
		if rough < 3.2:
			out.append({"cell": _cell_of(p), "at": Vector2(p.x, p.z), "h": _surf_raw(p.x, p.z), "yaw": float(turn) * PI * 0.5, "rough": rough, "road": false})
	return out

func _station_rect(m: Vector2, along_x: bool) -> Rect2:
	var size := StationLook.PAD if along_x else Vector2(StationLook.PAD.y, StationLook.PAD.x)
	return Rect2(m - size * 0.5, size)

# перепад земли под площадкой, м; INF — занято, вода, обрыв или слишком близко к деревне
func _station_rough(m: Vector2, along_x: bool, homes: Array, away: float) -> float:
	var r := _station_rect(m, along_x).grow(1.0)
	var c0 := Vector2i((r.position / CELL).floor())
	var c1 := Vector2i((r.end / CELL).floor())
	if c0.x < 12 or c0.y < 12 or c1.x > MAP_W - 13 or c1.y > MAP_H - 13 or not _surf_far(_cell_of(Vector3(m.x, 0, m.y)), homes, away) \
			or not _home_ok(_cell_of(Vector3(m.x, 0, m.y)), _home_far()):
		return INF
	for cv: Dictionary in surf_caves:   # вход в пещеру не загораживаем
		if r.grow(8.0).has_point((Vector2(cv["cell"] as Vector2i) + Vector2(0.5, 0.5)) * CELL):
			return INF
	var road := _station_rect(m, along_x).grow(-1.5)
	var lo := INF
	var hi := -INF
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			var q := Vector2i(x, y)
			if not _walk(q) or pool_map[_idx(x, y)] == 1 or surf_props.has(q) or not _reach(q):
				return INF
			if surf_road[_idx(x, y)] == 1 and road.has_point((Vector2(q) + Vector2(0.5, 0.5)) * CELL):
				return INF   # поперёк площадки идёт другая дорога
			lo = minf(lo, _fh(q))
			hi = maxf(hi, _fh(q))
	return hi - lo

func _station_put(sp: Dictionary) -> void:
	var m: Vector2 = sp["at"]
	var h: float = sp["h"]
	var yaw: float = sp["yaw"]
	var r := _station_rect(m, absf(sin(yaw)) < 0.5)
	var flat := r.grow(1.0)
	if bool(sp["road"]):   # дорога у площадки — вровень с ней
		var to := Vector2(sin(yaw), cos(yaw)) * (float(sp["wide"]) + 1.5)
		flat = flat.merge(Rect2(flat.position - to, flat.size))
	_surf_flatten(flat, h, 8.0 if surf_highway.is_empty() else 16.0)   # у шоссе — плавнее: по нему едут быстро
	_surf_cut.append(r.grow(-0.2))
	var c0 := Vector2i((r.position / CELL).floor())
	var c1 := Vector2i((r.end / CELL).floor())
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			surf_props[Vector2i(x, y)] = "fuel"
	stations.append({"cell": sp["cell"], "pos": Vector3(m.x, h, m.y), "yaw": yaw, "look": null, "road": sp["road"]})
	surf_marks.append({"cell": sp["cell"], "kind": "fuel", "always": _fuel().on_map})

# точка под навесом, где наливается бензин
func _station_near(s: Dictionary, p: Vector3) -> bool:
	var o := (p - (s["pos"] as Vector3)).rotated(Vector3.UP, -float(s["yaw"]))
	return absf(o.y) < 3.0 and StationLook.PUMPS.has_point(Vector2(o.x, o.z))

func _surf_stations_build() -> void:
	var d := _fuel()
	for s: Dictionary in stations:
		Loading.tick()
		var xf := Transform3D(Basis(Vector3.UP, float(s["yaw"])), s["pos"])
		if d.own_model != null:
			var own := d.own_model.instantiate() as Node3D
			world_root.add_child(own)
			own.global_transform = xf
		else:
			var lk := StationLook.new()
			world_root.add_child(lk)
			lk.global_transform = xf
			lk.build(_car_real(), d)
			s["look"] = lk
		var body := StaticBody3D.new()
		world_root.add_child(body)
		body.global_transform = xf
		for q: Array in StationLook.solids():
			var bx := BoxShape3D.new()
			bx.size = q[1]
			var cs := CollisionShape3D.new()
			cs.shape = bx
			cs.position = q[0]
			body.add_child(cs)
		if d.can > 0.0:
			for z: float in StationLook.ROWS:
				for x: float in [-2.2, 2.2]:
					interacts.append({"kind": "fuel", "pos": xf * Vector3(x, 1.0, z)})

# ───── КАНИСТРА ─────

func _fuel_text() -> String:
	return "Канистра уже полная" if fuel_can else "[E] Взять канистру бензина" + (" (%d зол.)" % _can_price() if _can_price() > 0 else "")

func _can_price() -> int:
	return int(ceilf(float(_fuel().price) * _fuel().can))

func _fuel_can() -> void:
	if fuel_can:
		return
	if int(sv.get("gold", 0)) < _can_price():
		_say("Не хватает золота", 1.2)
		return
	sv["gold"] = int(sv.get("gold", 0)) - _can_price()
	fuel_can = true
	Audio.play("pickup", player.global_position)
	_log("Канистра с собой: выльется сама, когда бак опустеет", Color(1.0, 0.85, 0.6))

func _fuel_pour() -> void:
	fuel_can = false
	_car_gas = maxf(_car_gas, _fuel().can)
	_fuel_said = false
	_say("Канистра вылита в бак", 1.6)
	Audio.play("splash", car.global_position)

# ───── РАСХОД ─────

func _car_toggle() -> void:
	super()
	_fuel_said = false
	_fuel_low = false
	_fuel_k = 1.0

func _car_drive(delta: float) -> void:
	var d := _fuel()
	if d.enabled and _car_gas <= 0.0 and fuel_can and d.can > 0.0:
		_fuel_pour()
	car.empty = d.enabled and _car_gas <= 0.0
	super(delta)
	if not d.enabled or not driving or not is_instance_valid(car):
		return
	_fuel_use(d, delta)
	_fuel_station(d, delta)
	if _car_gas <= 0.0 and not _fuel_said and not fuel_can:
		_fuel_said = true
		_say("Бензин кончился", 2.5)
		if d.can > 0.0:
			_log("На любой заправке пешком дадут канистру (M — карта)", Color(1.0, 0.8, 0.6))
	elif _car_gas < d.low and not _fuel_low:
		_fuel_low = true
		_say("Бензина мало", 1.6)
	elif _car_gas > d.low + 0.05:
		_fuel_low = false

func _fuel_use(d: FuelDef, delta: float) -> void:
	if car.on_ground == 0 or car.dead or _car_gas <= 0.0:
		return
	# буксующие колёса жгут бензин, хотя машина стоит
	var spin := 0.0
	var kind := "grass"
	for w: Dictionary in car.wheels:
		spin += absf(float(w["w"])) * car.def.wheel_radius / float(car.cnt)
		if bool(w["on"]):
			kind = w["kind"]
	var gas := absf(car.gas) > 0.05 and car.gas * car.speed > -0.5
	var way := (maxf(absf(car.speed), spin) if gas else absf(car.speed)) * delta
	var k := d.coast
	if gas:
		var up := clampf(-car.global_basis.z.y * signf(car.speed) * 2.0, 0.0, 1.6)
		k = lerpf(1.0, d.uphill, up)
	k *= {"road": d.on_road, "sand": d.on_sand, "snow": d.on_snow, "highway": d.on_highway}.get(kind, 1.0) as float
	_fuel_k = lerpf(_fuel_k, maxf(k, 0.7), clampf(way / 50.0, 0.0, 1.0))
	_car_gas = maxf(0.0, _car_gas - way * k / maxf(10.0, _car_def().tank_range * (1.0 + _tower_gift("tank"))))

func _fuel_station(d: FuelDef, delta: float) -> void:
	var here := false
	if _car_gas < 1.0 and absf(car.speed) < 1.5:
		for s: Dictionary in stations:
			if _station_near(s, car.global_position):
				here = true
	if here and d.price > 0 and int(sv.get("gold", 0)) <= 0 and _fuel_paid <= 0.0:
		if not _fuel_fill:
			_say("Нет золота на бензин", 1.6)
		_fuel_fill = true
		return
	if here and not _fuel_fill:
		_say("Заправка", 1.2)
	if not here and _fuel_fill and _car_gas >= 1.0:
		_say("Полный бак", 1.5)
		Audio.play("pickup", car.global_position)
	_fuel_fill = here
	if not here:
		return
	var add := minf(1.0 - _car_gas, delta / maxf(0.1, d.fill_time))
	if d.price > 0:
		_fuel_paid -= add * float(d.price)
		if _fuel_paid < 0.0:   # платим по монете
			_fuel_paid += 1.0
			sv["gold"] = maxi(0, int(sv.get("gold", 0)) - 1)
	_car_gas = minf(1.0, _car_gas + add)
	_fuel_said = false

# ───── ЭКРАН ─────

func _car_hud(cd: CarDef) -> void:
	super(cd)
	if _car_lbl == null:
		return
	if _fuel_bar == null:
		_fuel_bar = ColorRect.new()
		_fuel_bar.color = Color(0, 0, 0, 0.5)
		_fuel_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fuel_bar_in = ColorRect.new()
		_fuel_bar_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fuel_bar.add_child(_fuel_bar_in)
		_fuel_lbl = Label.new()
		_fuel_lbl.add_theme_font_size_override("font_size", 15)
		_fuel_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		_fuel_lbl.add_theme_constant_override("outline_size", 4)
		_fuel_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_fuel_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_layer.add_child(_fuel_bar)
		hud_layer.add_child(_fuel_lbl)
	var d := _fuel()
	var on := driving and d.enabled and scr == "play" and not big_map
	_fuel_bar.visible = on
	_fuel_lbl.visible = on and d.show_range
	if not on:
		return
	# над скоростью
	var s := _car_lbl.get_viewport_rect().size
	var y := s.y + _car_lbl.offset_top - 12.0
	_fuel_bar.position = Vector2(s.x * 0.5 - 80.0, y)
	_fuel_bar.size = Vector2(160, 7)
	var red := _car_gas < d.low
	_fuel_bar_in.position = Vector2(1, 1)
	_fuel_bar_in.size = Vector2(158.0 * _car_gas, 5)
	_fuel_bar_in.color = Color(1.0, 0.35, 0.2) if red else Color(1.0, 0.78, 0.35)
	if d.show_range:
		var tank := cd.tank_range * (1.0 + _tower_gift("tank"))
		var m := _car_gas * tank / _fuel_k
		var t := "бензина на %d м" % (int(m / 10.0) * 10) + ("  ·  канистра" if fuel_can else "")
		var way: float = float(call("_route_len")) if has_method("_route_len") else 0.0
		_fuel_lbl.text = t + ("  ·  путь %d м" % (int(way / 10.0) * 10) if way > 1.0 else "")
		_fuel_lbl.modulate = Color(1.0, 0.6, 0.5) if red or way > m + (d.can * tank if fuel_can else 0.0) else Color(1, 1, 1)
		_fuel_lbl.size = Vector2(500, 20)
		_fuel_lbl.position = Vector2(s.x * 0.5 - 250.0, y - 24.0)

func _car_frame(delta: float) -> void:
	super(delta)
	if (_fuel_bar != null) and not driving:
		_fuel_bar.visible = false
		_fuel_lbl.visible = false
	_fuel_hot_t += delta
	if _fuel_hot_t < 1.0:
		return
	_fuel_hot_t = 0.0
	var night := _is_night()
	for s: Dictionary in stations:
		if not is_instance_valid(s["look"]):
			continue
		var lk: StationLook = s["look"]
		if lk.real != _car_real():
			lk.build(_car_real(), _fuel())
		for l: OmniLight3D in lk.lamps:
			l.visible = night and _fuel().light > 0.0
	if not OS.has_feature("editor") or not FileAccess.file_exists(FUEL_FILE):
		return
	var md := FileAccess.get_md5(FUEL_FILE)
	if _fuel_md != "" and md != _fuel_md:
		var nd := Game.reread(FUEL_FILE) as FuelDef
		if nd != null:
			_fuel_d = nd
			for s: Dictionary in stations:
				if is_instance_valid(s["look"]):
					(s["look"] as StationLook).build(_car_real(), nd)
			_log("Бензин: новые настройки (сколько заправок — после F9)", Color(1.0, 0.85, 0.6))
	_fuel_md = md
