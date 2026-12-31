extends "res://scripts/dungeon/12n2_friends.gd"
# ДРУЗЬЯ ЕДУТ С ТОБОЙ: в свой рост, башенками друг на друге: _fr_tower, каждый балансирует на том, кто под ним, и клонится
# вслед за ним с опозданием. На мотоцикле и птице башня одна, за спиной. В машине их несколько, маленьких и кривых, по местам:
# сиденье рядом, два в кузове (с крышей — на крыше), капот, дуга, задний борт — _fr_places_car, кто куда сел — _fr_choose,
# чтобы соседи не лезли друг в друга и в борта — _fr_settle. Кто не поместился, бежит рядом (12n2_friends.gd).
# Физика только для вида: на машину друзья не давят и ничего не весят. Кого выбросило на ухабе, тот кувыркается, догоняет и запрыгивает обратно.
# Такты и кадры: машину рисуют плавно между тактами физики, поэтому друзья качаются по времени кадра (_fr_dt), а скорость машины
# берётся у самой физики. Перепутать — и всех дёргает.
# Позу делает CreatureLook.sit(). Настройки — config/creatures.tres → «Друзья едут с тобой».

const FR_HOP := 0.45        # прыжок на место, с
const FR_FAR := 14.0        # кто дальше — просто оказывается на месте
const FR_STEP := 1.0 / 60.0
const FR_BACK := 0.13        # от таза героя до его спины, м: к ней прижат нижний в башне
const FR_FILL := ["left", "bar", "hood", "left", "tail", "right", "right", "hood", "left", "tail", "right"]   # в каком порядке занимают места в машине: сиденье раньше всех и без второго яруса, повтор — следующий ярус
const FR_SOLID := ["left", "right", "tail", "hood", "bar"]   # чем раньше, тем крупнее друг туда сядет
const FR_PILE := 0.86       # башня: на сколько радиусов выше сидит следующий (мягкие, чуть вминаются)

var _fr_v := Vector3.ZERO   # скорость того, на чём едем
var _fr_at := Vector3.ZERO
var _fr_acc := Vector3.ZERO     # куда толкает, м/с², в мире, за последний такт
var _fr_push := Vector3.ZERO    # то же плавно и в осях машины
var _fr_jolt := 0.0         # самый сильный толчок за последние мгновения
var _fr_air := 0.0
var _fr_lost := 0.0         # сколько ещё никто не выпадет, с
var _fr_up := 0.0           # насколько куча выше головы героя, м: на столько поднимается камера (dungeon.gd)
var _fr_aside := 0.0        # башня за спиной: камера отходит вбок, м
var _fr_part := 0.0         # недосчитанный кусочек шага
var _fr_base := {}          # машина: место -> где стоит низ его башенки, в осях машины
var _fr_plan := {}          # куда ему встать, пока состав не сменится
var _fr_plan_key := 0

func _fr_board() -> bool:
	return (driving or riding) and _crd().ride

func _fr_places() -> int:
	return _crd().ride_car if driving and not car_look is MotoLook else _crd().ride_back

# Где лежать, в осях машины (нос по −Z): seat — низ сидящего рядом с водителем (нет — ездят только за спиной),
# bed — кузов: position — угол пола, size.y — высота борта; hood, bar, tail — верх капота, дуги и заднего борта (нет — там не ездят);
# hero — таз и голова того, кто ведёт. Свои места машина может назвать сама: friend_room() -> {seat, bed, hood, bar, tail}
func _fr_room() -> Dictionary:
	if driving:
		if car_look == null or not is_instance_valid(car_look):
			return {}
		var xf: Transform3D = car_look.global_transform
		var load_h := 0.0
		if is_instance_valid(_dlv_node) and car_look.is_ancestor_of(_dlv_node):
			for c: Dictionary in _cargos():
				load_h += _cargo_def(c).size.y
		if car_look is MotoLook:
			var h: Vector3 = xf.affine_inverse() * (car_look.rider()["hips"] as Vector3)
			return {"xf": xf, "v": car.linear_velocity, "hero": [h, h + Vector3(0, 0.75, -0.1)], "back": maxf(h.y, car_look.cargo_at().y + load_h if load_h > 0.0 else 0.0), "rear": (car as MotoBody).rear_up() if car is MotoBody else 0.0}
		var out := {"seat": Vector3(-car_look.seat().x, 0.74, 0.12), "bed": AABB(Vector3(-0.66, 0.8, 0.6), Vector3(1.32, 0.36, 1.05))}
		if car_look.has_method("friend_room"):
			out = (car_look.call("friend_room") as Dictionary).duplicate()
		var bed: AABB = out["bed"]
		if _car_def().roof:
			bed = AABB(Vector3(-0.62, car_look.cargo_at().y + load_h, -0.3), Vector3(1.24, 0.0, 1.9))
			out.erase("bar")
		elif load_h > 0.0:   # верхом на грузе
			var y: float = maxf(bed.position.y, car_look.cargo_at().y + load_h)
			bed.size.y = maxf(0.0, bed.end.y - y)
			bed.position.y = y
		out["bed"] = bed
		out["hero"] = [car_look.seat(), car_look.eye()]
		out["xf"] = xf
		out["v"] = car.linear_velocity
		return out
	if not is_instance_valid(mount_node):
		return {}
	var mx := Transform3D(Basis(Vector3.UP, mount_node.rotation.y), mount_node.global_position)
	var r := _mount_rider()
	var hips := mx.affine_inverse() * (r["hips"] as Vector3) if not r.is_empty() else Vector3(0, 1.2, 0.05)
	return {"xf": mx, "v": player.velocity, "hero": [hips, hips + Vector3(0, 0.75, 0)], "back": hips.y}

func _ur_near() -> Array:
	var out := super()
	if _fr_board():
		for f: Dictionary in _fr:
			if float(f.get("sit", 0.0)) >= 1.0:
				var b: Dictionary = f["ball"]
				out.append([b["p"], maxf(b["r"], float(b["wide"]) * 0.9)])
	return out

# тело друга в башне: шар радиуса r. p — где середина, turn — как повёрнут, lean, sway — наклон и как быстро, flat, bob — сплющило и пружинит
func _fr_ball(f: Dictionary) -> Dictionary:
	var lk: CreatureLook = f["node"]
	var tall := minf(_crd().ride_big, _crd().ride_grown) if AnimeBeast.friend_on(lk.def) and AnimeBeast.is_grown(lk.def) else _crd().ride_big      # взрослые звери длинные и рогатые: в полный рост не помещаются
	var k := lk.ride_scale(_crd().ride_size, tall)
	var h := absi(hash(f["id"]))
	return {"k": k, "r": lk.ball() * k, "mid": lk.ball_mid() * k, "low": lk.seated()["low"] * k, "front": lk.seated()["front"] * k, "back": lk.seated()["back"] * k, "wide": lk.seated()["wide"] * k, "p": Vector3.ZERO, "turn": Quaternion.IDENTITY, "lean": Vector3.ZERO, "lean0": Vector3.ZERO, "sway": Vector3.ZERO, "flat": 0.0, "flat0": 0.0, "bob": 0.0, "hop": 0.0, "hop0": 0.0, "vy": 0.0,
		"yaw": lerpf(-1.3, 1.3, float(h % 97) / 96.0), "to": TAU * float(h / 9973 % 83) / 83.0}

# мотоцикл и птица: одна башня от седла. i — какой по счёту, prev — кто под ним
func _fr_home(b: Dictionary, i: int, room: Dictionary, prev: Dictionary) -> void:
	b["rest"] = Quaternion(Vector3.UP, 0.0 if i == 0 else float(b["yaw"]) * 0.45)
	b["home"] = Vector3(0, float(room["back"]) + float(b["low"]), (room["hero"][0] as Vector3).z + FR_BACK + float(b["front"])) if i == 0 else _fr_on_top(b, prev)

func _fr_on_top(b: Dictionary, under: Dictionary) -> Vector3:
	return (under["home"] as Vector3) + Vector3(0, (float(under["r"]) + float(b["r"])) * FR_PILE, 0)

# ── МЕСТА В МАШИНЕ ──
# at — на что садятся, wide — кто шире, туда не лезет, tall — кто выше (до середины), заслонит дорогу, give — насколько место можно сдвинуть, чтобы не толкаться,
# yaw — куда смотрят, lean — куда кренится башенка
func _fr_places_car(room: Dictionary) -> Dictionary:
	var bed: AABB = room["bed"]
	var c := bed.get_center()
	var out := {
		"left": {"at": Vector3(c.x - bed.size.x * 0.27, bed.position.y, bed.position.z + bed.size.z * 0.3), "wide": 9.0, "give": Vector2(0.4, 0.35), "yaw": 0.5, "lean": Vector3(-0.12, 0, 0.02)},
		"right": {"at": Vector3(c.x + bed.size.x * 0.27, bed.position.y, bed.position.z + bed.size.z * 0.66), "wide": 9.0, "give": Vector2(0.4, 0.35), "yaw": -0.6, "lean": Vector3(0.12, 0, 0.05)}}
	if room.has("seat"):
		var s: Vector3 = room["seat"]
		out["seat"] = {"at": s, "wide": 0.68, "tall": 0.75, "slim": 0.34, "high": s.y + 0.32, "give": Vector2(0.12, 0.0), "yaw": 0.0, "lean": Vector3(signf(s.x) * 0.1, 0, 0)}
	if room.has("hood"):
		out["hood"] = {"at": room["hood"], "wide": 0.6, "tall": 0.75, "give": Vector2(0.25, 0.15), "yaw": 0.0, "lean": Vector3(0.08, 0, 0)}
	if room.has("bar"):
		out["bar"] = {"at": room["bar"], "wide": 0.62, "give": Vector2(0.35, 0.0), "yaw": 0.15, "lean": Vector3.ZERO}
	if room.has("tail"):
		out["tail"] = {"at": room["tail"], "wide": 0.6, "give": Vector2(0.3, 0.2), "yaw": PI, "lean": Vector3(0, 0, 0.1)}
	return out

# Кто где сидит: f["spot"] — место, f["tier"] — ярус, 0 — самый низ. Место друга не меняется, пока он едет; новых рассаживаем так,
# чтобы крупные были внизу, а мелкие у них на головах
func _fr_choose(on: Array, places: Dictionary) -> void:
	var fresh: Array = []
	var many := {}
	for f: Dictionary in on:
		if f.has("spot") and places.has(f["spot"]):
			many[f["spot"]] = maxi(int(many.get(f["spot"], 0)), int(f["tier"]) + 1)
		else:
			fresh.append(f)
	if fresh.is_empty():
		return
	fresh.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["ball"]["r"] > y["ball"]["r"])
	if places.has("seat") and not many.has("seat"):      # рядом с водителем — самый мелкий из тех, кто влезет
		for i in range(fresh.size() - 1, -1, -1):
			if _fr_fits(fresh[i]["ball"], places["seat"]):
				var f: Dictionary = fresh.pop_at(i)
				f["spot"] = "seat"
				f["tier"] = 0
				many["seat"] = 1
				break
	var free: Array = []      # [ярус, прочность, место]
	var seen := {}
	for n: String in FR_FILL:
		var tier := int(seen.get(n, 0))
		seen[n] = tier + 1
		if free.size() < fresh.size() and tier >= int(many.get(n, 0)) and places.has(n):
			free.append([tier, FR_SOLID.find(n), n])
	free.sort()
	for f: Dictionary in fresh:
		var at := -1
		for i in free.size():
			if _fr_fits(f["ball"], places[free[i][2]]):
				at = i
				break
		var n: String = free.pop_at(at)[2] if at >= 0 else ("left" if int(many.get("left", 0)) <= int(many.get("right", 0)) else "right")
		f["spot"] = n
		f["tier"] = int(many.get(n, 0))
		many[n] = int(f["tier"]) + 1

func _fr_fits(b: Dictionary, place: Dictionary) -> bool:
	return float(b["wide"]) <= float(place["wide"]) and float(b["low"]) <= float(place.get("tall", 9.0))

# Рассадить: вернёт башенки, у каждого в ней home, rest и skew. Башенки стоят так, чтобы не лезть друг в друга и в водителя;
# кто не помещается между бортами, сидит на них сверху
func _fr_settle(on: Array, room: Dictionary, delta: float) -> Array:
	var places := _fr_places_car(room)
	_fr_choose(on, places)
	var towers := {}
	for f: Dictionary in on:
		if not towers.has(f["spot"]):
			towers[f["spot"]] = []
		(towers[f["spot"]] as Array).append(f)
	for n: String in towers:
		(towers[n] as Array).sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["tier"] < y["tier"])
		for i in (towers[n] as Array).size():
			towers[n][i]["tier"] = i
	var key := hash([on.map(func(f: Dictionary) -> Array: return [f["id"], f["spot"], f["tier"]]), room["bed"]])
	if key != _fr_plan_key:
		_fr_plan_key = key
		_fr_plan = _fr_part_towers(towers, places, room)
	var out: Array = []
	for n: String in _fr_base.keys():
		if not towers.has(n):
			_fr_base.erase(n)
	for n: String in towers:
		var pl: Dictionary = places[n]
		_fr_base[n] = (_fr_base.get(n, _fr_plan[n]) as Vector3).lerp(_fr_plan[n], 1.0 - exp(-6.0 * delta))
		var bs: Array = []
		for f: Dictionary in towers[n]:
			var b: Dictionary = f["ball"]
			var i := bs.size()
			b["home"] = (_fr_base[n] as Vector3) + Vector3(0, b["low"], 0) if i == 0 else _fr_on_top(b, bs[i - 1])
			b["rest"] = Quaternion(Vector3.UP, float(pl["yaw"]) + float(b["yaw"]) * (0.15 if n == "seat" and i == 0 else 0.4))
			# кривая: первый кренится наружу, следующий выравнивает и перегибает в другую сторону
			var side := 1.0 if i % 2 == 0 else -1.0
			b["skew"] = (pl["lean"] as Vector3) * (1.0 if i == 0 else side * 1.3) + Vector3(sin(b["to"]), 0, cos(b["to"])) * 0.07
			bs.append(b)
		out.append(bs)
	return out

# куда встать башенкам: каждая у своего места, а кто толкается — расходятся
func _fr_part_towers(towers: Dictionary, places: Dictionary, room: Dictionary) -> Dictionary:
	var bed: AABB = room["bed"]
	var hero: Array = room["hero"]
	if not towers.has("right") or not towers.has("left"):      # кузов весь одному
		for n: String in ["left", "right"]:
			places[n]["at"].x = bed.get_center().x
	var at := {}
	for n: String in towers:
		at[n] = places[n]["at"]
	for pass_ in 12:
		var last := pass_ == 11
		for n: String in towers:
			if n == "left" or n == "right":      # не влез между бортами — садится на них
				var low: Dictionary = towers[n][0]["ball"]
				var p: Vector3 = at[n]
				var fits: bool = absf(p.x - bed.get_center().x) + float(low["wide"]) < bed.size.x * 0.5 + 0.04
				at[n] = Vector3(p.x, bed.position.y if fits else bed.end.y + 0.15 * float(low["wide"]), p.z)      # с запасом: башенка кренится, и бок не должен уйти в борт
			elif n == "seat" and float(towers[n][0]["ball"]["wide"]) > float(places[n]["slim"]):      # широкий — над дверцей, а не в ней
				at[n].y = places[n]["high"]
		if last:
			break
		var push := {}
		for n: String in towers:
			push[n] = Vector2.ZERO
			var y: float = (at[n] as Vector3).y
			for f: Dictionary in towers[n]:
				var b: Dictionary = f["ball"]
				if y < (hero[1] as Vector3).y + 0.25:
					var d := Vector2(at[n].x - hero[0].x, at[n].z - hero[0].z)
					push[n] += d.normalized() * maxf(0.0, float(b["wide"]) + 0.3 - d.length())
				y += float(b["r"]) * 1.7
		var names := towers.keys()
		for i in names.size():
			for j in range(i + 1, names.size()):
				var a: String = names[i]
				var c: String = names[j]
				var d := Vector2(at[a].x - at[c].x, at[a].z - at[c].z)
				var gap := 0.0
				var ya: float = (at[a] as Vector3).y
				for f: Dictionary in towers[a]:
					var ra: float = f["ball"]["r"]
					var yc: float = (at[c] as Vector3).y
					for g: Dictionary in towers[c]:
						var rc: float = g["ball"]["r"]
						if absf(ya + ra - yc - rc) < (ra + rc) * 0.75:
							gap = maxf(gap, (float(f["ball"]["wide"]) + float(g["ball"]["wide"])) * 0.9 - d.length())
						yc += rc * 1.7
					ya += ra * 1.7
				if gap > 0.0:
					push[a] += d.normalized() * gap * 0.5
					push[c] -= d.normalized() * gap * 0.5
		for n: String in towers:
			var home: Vector3 = places[n]["at"]
			var give: Vector2 = places[n]["give"]
			var p: Vector3 = at[n]
			p.x = clampf(p.x + push[n].x, home.x - give.x, home.x + give.x)
			p.z = clampf(p.z + push[n].y, home.z - give.y, home.z + give.y)
			at[n] = p
	return at

# Башня: каждый стоит на том, кто под ним. lean — куда он наклонён, в мире (y не нужен), sway — как быстро.
# Нижнего клонит вместе с седлом, верхних — вслед за нижними, с опозданием; разгон, торможение и поворот толкают вершину сильнее
func _fr_tower(bs: Array, room: Dictionary, acc: Vector3) -> void:
	var dt := FR_STEP
	var xf: Transform3D = room["xf"]
	# мотоцикл на заднем колесе: башня выпрямляется, а не ложится назад вместе с ним
	var sit := xf.basis.y.rotated(xf.basis.x.normalized(), -0.65 * float(room.get("rear", 0.0)))
	var under := Vector3(sit.x, 0, sit.z).limit_length(0.8) * 0.8
	for i in bs.size():
		var b: Dictionary = bs[i]
		b["lean0"] = b["lean"]
		b["hop0"] = b["hop"]
		b["flat0"] = b["flat"]
		if b.has("skew"):
			var skew := xf.basis * (b["skew"] as Vector3)
			under += Vector3(skew.x, 0, skew.z)
		var lean: Vector3 = b["lean"]
		var sway: Vector3 = b["sway"]
		# сам ловит равновесие: верхний машет сильнее
		var t := _t * (1.5 + 0.13 * float(i)) + float(b["to"])
		var own := Vector3(sin(t), 0, cos(t * 0.77)) * (0.02 + 0.022 * float(i)) * _crd().ride_shake
		var k := 46.0 / (1.0 + 0.22 * float(i))
		sway += ((under + own - lean) * k - sway * 4.2 + Vector3(acc.x, 0, acc.z) * _crd().ride_shake * (0.55 + 0.12 * float(i))) * dt
		sway = sway.limit_length(4.0)
		lean += sway * dt
		var off := lean - under
		if off.length() > 0.3:      # дальше держится лапами
			lean = under + off.limit_length(0.3)
			sway *= 0.7
		b["lean"] = lean
		b["sway"] = sway
		under = lean
		# подпрыгивает на кочке и садится обратно
		var up := float(b["hop"])
		var vy := float(b["vy"]) + (acc.y * _crd().ride_shake * (0.5 + 0.14 * float(i)) - 9.8) * dt
		up += vy * dt
		if up <= 0.0:
			if vy < -0.6:
				b["bob"] = float(b["bob"]) + maxf(vy, -4.0) * 0.45
			up = 0.0
			vy = 0.0
		up = minf(up, 0.35)
		b["hop"] = up
		b["vy"] = vy
		_fr_bob(b, 0.0)

# Где башня в этом кадре: снизу вверх, от седла. Считается каждый кадр от нынешнего седла, а не по шагам: иначе вершину дёргало бы
func _fr_stack(bs: Array, xf: Transform3D, part: float) -> void:
	if bs.is_empty():
		return
	var inv := xf.affine_inverse()
	var q := Quaternion(xf.basis)
	var p := xf * (bs[0]["home"] as Vector3)
	var h := 0.0
	for i in bs.size():
		var b: Dictionary = bs[i]
		var lean := (b["lean0"] as Vector3).lerp(b["lean"], part)
		var dir := Vector3(lean.x, 1.0, lean.z).normalized()
		var half := float(b["r"]) * (1.0 + 0.8 * lerpf(b["flat0"], b["flat"], part))
		p += dir * ((h + half) * FR_PILE * float(i > 0) + lerpf(b["hop0"], b["hop"], part) * (1.0 if i > 0 else 0.4))
		h = half
		b["p"] = inv * p
		b["turn"] = (q.inverse() * Quaternion(xf.basis.y.normalized(), dir) * q * (b["rest"] as Quaternion)).normalized()

# сплющивается от удара и пружинит обратно
func _fr_bob(b: Dictionary, hit: float) -> void:
	var bob := float(b["bob"]) - hit
	bob += (-float(b["flat"]) * 210.0 - bob * 9.0) * FR_STEP
	b["bob"] = bob
	b["flat"] = clampf(float(b["flat"]) + bob * FR_STEP, -0.3, 0.25)

func _fr_ride(delta: float) -> void:
	var room := _fr_room()
	if room.is_empty():
		return
	var xf := (room["xf"] as Transform3D).orthonormalized()
	room["xf"] = xf
	_fr_feel(xf, room["v"], delta)
	delta = _fr_dt if _live() else 0.0
	_fr_push = _fr_push.lerp(xf.basis.inverse() * _fr_acc, 1.0 - exp(-14.0 * delta))
	_fr_jolt = maxf(_fr_push.length(), _fr_jolt - 60.0 * delta)
	var tower := not room.has("bed")      # одна за спиной; в машине — несколько
	# кто едет
	var on: Array = []      # сидящие, по порядку
	var fresh := false
	var top := 0.0
	for i in mini(_fr.size(), _fr_places()):
		var f: Dictionary = _fr[i]
		var lk: CreatureLook = f["node"]
		if f.has("roll"):
			continue
		if f.has("back"):      # выпал и догоняет
			f["back"] = float(f["back"]) + delta
			if lk.global_position.distance_to(xf.origin) > 7.0:
				if float(f["back"]) < 4.0:
					continue
				f["new"] = true      # не догнать: оказывается на месте
				_burst(lk.global_position + Vector3(0, 0.4, 0), Color(1.0, 1.0, 0.9), 5, 1.5)
			f.erase("back")
		if not f.has("sit"):
			f["ball"] = _fr_ball(f)
			f["sit"] = 0.0 if lk.global_position.distance_to(xf.origin) < FR_FAR and not f.has("new") else 1.0
			f["from"] = lk.global_transform
			f["wait"] = 0.12 * float(i)
			f["find"] = {}
			f["foe"] = {}
			f["drop"] = true
		f.erase("new")
		var b: Dictionary = f["ball"]
		if tower:
			_fr_home(b, on.size(), room, on[-1]["ball"] if not on.is_empty() else {})
		on.append(f)
	var towers: Array = [on.map(func(f: Dictionary) -> Dictionary: return f["ball"])] if tower else _fr_settle(on, room, delta)
	for f: Dictionary in on:
		var b: Dictionary = f["ball"]
		b["here"] = float(f["sit"]) >= 1.0
		if not b["here"]:
			continue
		if f.has("drop"):      # только что запрыгнул: плюхается сверху
			f.erase("drop")
			b["p"] = b["home"]
			b["hop"] = 0.35
			b["hop0"] = b["hop"]
			b["lean"] = Vector3(xf.basis.y.x, 0, xf.basis.y.z) * 0.8
			b["lean0"] = b["lean"]
			b["sway"] = Vector3.ZERO
			fresh = fresh or not f.has("hopped")
			f.erase("hopped")
		top = maxf(top, (b["p"] as Vector3).y + float(b["r"]))
	# первый раз (загрузка, пульт на паузе) — сразу улёгшиеся
	_fr_part = minf(_fr_part + delta, FR_STEP * 6.0)
	var steps := int(_fr_part / FR_STEP + 0.001)
	_fr_part = maxf(0.0, _fr_part - float(steps) * FR_STEP)
	if fresh:
		steps = 120
	var push := xf.basis * _fr_push if not fresh else Vector3.ZERO
	var rides := 0
	for all: Array in towers:
		var bs := all.filter(func(b: Dictionary) -> bool: return b["here"])
		rides += bs.size()
		for n in steps:
			_fr_tower(bs, room, push)
		_fr_stack(bs, xf, _fr_part / FR_STEP)
	var fly := driving and is_instance_valid(car) and car.on_ground == 0 and car.sail == 0
	var was_air := _fr_air
	_fr_air = _fr_air + delta if fly else 0.0
	for i in on.size():
		var f: Dictionary = on[i]
		var lk: CreatureLook = f["node"]
		var b: Dictionary = f["ball"]
		_fr_always(f, delta)
		f["wait"] = float(f["wait"]) - delta
		var u := float(f["sit"])
		if u < 1.0:
			if float(f["wait"]) <= 0.0:
				u = minf(1.0, u + delta / FR_HOP)
				f["sit"] = u
				f["hopped"] = true
			b["p"] = b["home"]
			b["turn"] = b["rest"]
		var mid := b["p"] as Vector3
		var rot := b["turn"] as Quaternion
		var basis := xf.basis * Basis(rot)
		var to := Transform3D(basis.scaled_local(Vector3.ONE * float(b["k"])), xf * mid - basis * (b["mid"] as Vector3))
		if u < 1.0:
			var e := smoothstep(0.0, 1.0, u)
			var from: Transform3D = f["from"]
			var at := to.origin
			to = Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(basis.get_rotation_quaternion(), e)).scaled_local(Vector3.ONE * lerpf(1.0, b["k"], e)), from.origin.lerp(at, e) + Vector3(0, sin(u * PI) * 0.8, 0))
		lk.global_transform = to
		if _fr_air > 0.35 and lk.cheer <= 0.0:   # полетели!
			lk.cheer = 0.8
			if was_air <= 0.35:
				_cr_cry(f["def"], lk.global_position, -8.0, 1.25)
		# на героя поглядывает, в повороте смотрит туда же
		var t := fmod(_t + float(i) * 3.7, 11.0)
		lk.look_yaw = clampf(-float(b["yaw"]), -0.9, 0.9) if t < 5.0 else clampf(-_fr_push.x * 0.08, -0.7, 0.7)
		lk.sit(delta, u, tower or f["spot"] != "seat" or f["tier"] > 0, Vector3.ZERO, b["flat"])
	var head: float = (room["hero"][1] as Vector3).y + 0.1
	var ek := 1.0 - exp(-3.0 * delta)
	_fr_up = lerpf(_fr_up, clampf(top - head, 0.0, 2.5) * (0.35 if tower else 1.0), ek)
	_fr_aside = lerpf(_fr_aside, minf(1.1, 0.5 + 0.2 * float(rides)) if tower and rides > 0 else 0.0, ek)
	if delta > 0.0:
		_fr_spill(on, xf, delta)

# как качает: по тому, как за такт изменилась скорость. delta — время прошедших тактов, 0 — ни одного
func _fr_feel(xf: Transform3D, v: Vector3, delta: float) -> void:
	if delta <= 0.0:
		return
	var moved := _fr_at == Vector3.ZERO or xf.origin.distance_to(_fr_at) > v.length() * delta * 2.0 + 1.5   # сели или перенесло
	_fr_acc = Vector3.ZERO if moved else ((_fr_v - v) / delta).limit_length(45.0)
	if moved:
		_fr_push = Vector3.ZERO
		_fr_jolt = 0.0
	_fr_v = v
	_fr_at = xf.origin

# сильно тряхнуло — верхний вылетает; перевернулись — вылетают все
func _fr_spill(on: Array, xf: Transform3D, delta: float) -> void:
	_fr_lost -= delta
	var over := xf.basis.y.y < 0.1
	var lim := _crd().ride_drop
	if lim <= 0.0 or not over and (_fr_jolt < lim or _fr_lost > 0.0):
		return
	var top := {}
	for i in range(0 if over else 1, on.size()):
		var f: Dictionary = on[i]
		if float(f["sit"]) >= 1.0 and (over or top.is_empty() or f["ball"]["p"].y > top["ball"]["p"].y):
			top = f
			if over:
				_fr_throw(f, xf)
	if not over and not top.is_empty():
		_fr_throw(top, xf)
		_fr_jolt = 0.0
		_fr_lost = 2.5

func _fr_throw(f: Dictionary, xf: Transform3D) -> void:
	var b: Dictionary = f["ball"]
	f.erase("sit")
	f.erase("spot")
	_fr.erase(f)
	_fr.append(f)      # вернётся наверх, а не в середину
	f["roll"] = 0.0
	f["at"] = xf * (b["p"] as Vector3)
	f["spd"] = _fr_v * 0.75 + xf.basis * (Vector3(signf((b["p"] as Vector3).x) * 1.5, 0, 0.5)) + Vector3(0, 3.0, 0)
	f["rot"] = Quaternion(xf.basis) * (b["turn"] as Quaternion)
	_cr_cry(f["def"], f["at"], -4.0, 1.35)

# кувыркается по земле, встаёт и бежит догонять
func _fr_roll(f: Dictionary, delta: float) -> void:
	var lk: CreatureLook = f["node"]
	var b: Dictionary = f["ball"]
	var r: float = b["r"]
	var v: Vector3 = f["spd"]
	var p: Vector3 = f["at"]
	f["roll"] = float(f["roll"]) + delta
	v.y -= 14.0 * delta
	var q := p + v * delta
	if not _fr_can(q):
		v = Vector3(-v.x * 0.3, v.y, -v.z * 0.3)
		q = p + v * delta
	var fl := _fr_floor(q).y + r * 0.9
	if q.y < fl:
		q.y = fl
		if v.y < -2.0:
			_burst(q - Vector3(0, r * 0.8, 0), Color(0.8, 0.75, 0.6), 5, 1.5)
		v = Vector3(v.x, maxf(0.0, -v.y * 0.4), v.z) * exp(-2.2 * delta)
	f["spd"] = v
	f["at"] = q
	var flat := Vector3(v.x, 0, v.z)
	var turn: Quaternion = f["rot"]
	if flat.length() > 0.2:
		turn = (Quaternion(Vector3.UP.cross(flat).normalized(), minf(14.0, flat.length() / r) * delta) * turn).normalized()
	var done := float(f["roll"]) > 1.3 or float(f["roll"]) > 0.6 and flat.length() < 2.0
	if float(f["roll"]) > 0.9 or done:      # на ноги
		turn = turn.slerp(Quaternion(Vector3.UP, atan2(-flat.x, -flat.z)), 1.0 - exp(-12.0 * delta))
	f["rot"] = turn
	var bs := Basis(turn)
	lk.global_transform = Transform3D(bs.scaled_local(Vector3.ONE * float(b["k"])), q - bs * (b["mid"] as Vector3))
	lk.sit(delta, 1.0, false, Vector3.ZERO)
	if done and q.y < fl + 0.05:
		f.erase("roll")
		f["back"] = 0.0
		f["stuck"] = 0.0
		f["vel"] = flat
		lk.transform = Transform3D(Basis(Vector3.UP, atan2(-flat.x, -flat.z)), q - Vector3(0, r * 0.9, 0))

# приехали: спрыгивает на землю и бежит дальше сам. true — ещё в прыжке
func _fr_leave(f: Dictionary, i: int, delta: float) -> bool:
	var lk: CreatureLook = f["node"]
	if f.has("roll"):
		_fr_roll(f, delta)
		return true
	if not _fr_board():
		f.erase("back")
		_fr_up = 0.0
		_fr_aside = 0.0
	if f.has("sit"):
		f.erase("sit")
		f.erase("spot")
		f["out"] = 0.0
		f["from"] = lk.global_transform
		var p := _fr_spot(i)
		f["to"] = _fr_floor(p if _fr_can(p) else player.global_position)
		f["stuck"] = 0.0
		_fr_at = Vector3.ZERO
		_fr_v = Vector3.ZERO
	if not f.has("out"):
		return false
	f["out"] = float(f["out"]) + delta / FR_HOP
	var u := minf(1.0, float(f["out"]))
	var a: Transform3D = f["from"]
	var fw := -a.basis.z if absf(a.basis.z.normalized().y) < 0.8 else a.basis.y
	lk.scale = Vector3.ONE
	lk.rotation = Vector3(0, atan2(-fw.x, -fw.z), 0)
	lk.scale = Vector3.ONE * lerpf(a.basis.get_scale().x, 1.0, u)
	lk.position = a.origin.lerp(f["to"], u) + Vector3(0, sin(u * PI) * 0.7, 0)
	lk.step(delta, 1.0)
	if u >= 1.0:
		lk.scale = Vector3.ONE
		f.erase("out")
	return true
