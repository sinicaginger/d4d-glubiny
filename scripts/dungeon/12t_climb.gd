extends "res://scripts/dungeon/12s2_wonder_powers.gd"
# КАРАБКАТЬСЯ ТЕЛОМ (config/climb.tres, ClimbDef): герой упёрся в камень или уступ — лезет сам, не выходит — срывается.
# Зовёт _move_player (dungeon.gd) вместо _wall_climb, позу рук и ног рисует ProcRig (grip, skid, trip, uphill).
# Лезть можно только на то, у чего есть метка "climb": земля, камни, валуны (07f_surface.gd). Дома, заборы и деревья — нет.
# Пока герой на стене, включён общий wall_on: выносливость не копится, оружие молчит, _rope_look (12h) прижимает его к видимому камню.

const CLB_FILE := "res://config/climb.tres"
const CLB_R := 0.36        # радиус героя
const CLB_STEP := 0.2      # шаг, с которым щупается уступ
enum {CLB_NO, CLB_UP, CLB_OVER, CLB_SLIP, CLB_SKID}

var clb := CLB_NO               # что делает сейчас
var _clb_d: ClimbDef = null
var _clb_md := ""
var _clb_t := 0.0
var _clb_at := Vector3.INF      # где был в прошлый шаг: перенесли — отпускает
var _clb_push := 0.0
var _clb_wait := 0.0
var _clb_rest := false          # сорвался: пока не отпустишь клавиши, снова не полезет
var _clb_run := 0.0             # недавняя скорость: разбег
var _clb_floor := 0.0           # на какой высоте стоял последний раз
var _clb_y0 := 0.0
var _clb_lim := INF             # выше этого от начала не залезет
var _clb_high := false          # и знает об этом: только пробует
var _clb_ph := 0.0              # фаза перехвата, 0…1
var _clb_n := 0                 # какой перехват по счёту
var _clb_drop := 0.0            # нога соскользнула: ещё столько секунд вниз
var _clb_leap := 0.0
var _clb_stuck := 0.0
var _clb_v := 0.0
var _clb_from := Vector3.ZERO
var _clb_to := Vector3.ZERO
var _clb_lip := Vector3.ZERO
var _clb_len := 0.5
var _clb_steep := 90.0          # крутизна стены под руками, градусов
var _clb_trip := 0.0            # спотыкается: ещё столько секунд
var _clb_trip_v := Vector3.ZERO
var _clb_skid_t := 0.0
var _clb_hill := 0.0
var _clb_said := -100.0
var _clb_limbs: Array = []      # левая рука, правая рука, левая нога, правая нога: {from, to, t}

func _clb_def() -> ClimbDef:
	if _clb_d == null:
		_clb_d = load(CLB_FILE) as ClimbDef if ResourceLoader.exists(CLB_FILE) else null
		if _clb_d == null:
			_clb_d = ClimbDef.new()
			_clb_d.enabled = false
	return _clb_d

func _clb_on() -> bool:
	return surface and _clb_def().enabled

func _clb_stop() -> void:
	if clb == CLB_UP or clb == CLB_OVER or clb == CLB_SLIP:
		wall_on = false
	clb = CLB_NO
	_clb_push = 0.0
	_clb_limbs.clear()

# ───── ЧТО ВПЕРЕДИ ─────

func _clb_ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, SEE_MASK, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(q)

func _clb_ok(h: Dictionary) -> bool:
	return not h.is_empty() and (h["collider"] as Object).has_meta("climb")

# крутая поверхность вплотную: средняя нормаль и ближайшая точка. Пусто — впереди свободно или не камень
func _clb_ahead(dir: Vector3, far: float) -> Dictionary:
	var sum := Vector3.ZERO
	var best := INF
	var at := Vector3.ZERO
	for y: float in [-0.62, -0.25, 0.15, 0.55]:
		var o := player.global_position + Vector3(0, y, 0)
		var h := _clb_ray(o, o + dir * (CLB_R + far))
		if h.is_empty():
			continue
		if not _clb_ok(h):
			return {}
		var n: Vector3 = h["normal"]
		if n.y > 0.62 or n.y < -0.5:
			continue
		sum += n
		var l := o.distance_to(h["position"])
		if l < best:
			best = l
			at = h["position"]
	if sum == Vector3.ZERO or Vector2(sum.x, sum.z).length() < 0.01:
		return {}
	return {"n": sum.normalized(), "at": at, "dist": best}

# край уступа в сторону d: {lip, to, h} — точка края, куда встать и высота над feet; h = INF — выше most. Пусто — лезть некуда
func _clb_scan(d: Vector3, feet: float, most: float) -> Dictionary:
	var p := player.global_position
	var top := float(call("_rope_ceil", p, most + 3.0))
	var ys := PackedFloat32Array()
	var began := false
	var i := 1
	while i < 60:
		while ys.size() <= i + 3:
			var q := p + d * (float(ys.size()) * CLB_STEP)
			var h := _clb_ray(Vector3(q.x, top, q.z), Vector3(q.x, feet - 2.0, q.z))
			if not h.is_empty() and not _clb_ok(h):
				return {}
			ys.append((h["position"] as Vector3).y if not h.is_empty() else -INF)
		var y := ys[i]
		if y - feet > most:
			return {"lip": Vector3.ZERO, "h": INF}
		if y - feet > 0.3:
			began = true
			if ys[i + 2] - y < 0.42 and ys[i + 3] - y < 0.66:
				var l := p + d * (float(i) * CLB_STEP)
				l.y = y
				var to := _clb_stand(l, d)
				if to != Vector3.INF:
					return {"lip": l, "to": to, "h": y - feet}   # не встать — ищем следующий уступ
		elif not began and float(i) * CLB_STEP > 1.4:
			return {}
		i += 1
	return {"lip": Vector3.ZERO, "h": INF}

# где на уступе l встать, если лезть в сторону d (ступни). INF — некуда
func _clb_stand(l: Vector3, d: Vector3) -> Vector3:
	for r: float in [0.3, 0.5, 0.15]:
		var q := l + d * r
		var g := _clb_ray(q + Vector3(0, 1.4, 0), q - Vector3(0, 0.8, 0))
		if not g.is_empty() and (g["normal"] as Vector3).y > 0.62 and _clb_free(g["position"]):
			return g["position"]
	return Vector3.INF

# поместится ли герой стоя в точке (ступни)
func _clb_free(at: Vector3) -> bool:
	var sh := CapsuleShape3D.new()
	sh.radius = CLB_R - 0.05
	sh.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), at + Vector3(0, 1.08, 0))
	q.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# насколько высоко залезет сейчас, м
func _clb_reach() -> float:
	var d := _clb_def()
	var run := clampf((_clb_run - MOVE_SPEED * 1.05) / maxf(0.1, MOVE_SPEED * (SPRINT_MULT - 1.0) * 0.8), 0.0, 1.0)
	return maxf(d.grab, d.reach + d.run_bonus * run - _cargo_weight() * d.cargo_reach)

func _clb_wet() -> float:
	return _wx_f("climb_slip", 0.0) if _wx_active() and not _indoors(player.global_position) else 0.0

func _clb_puff(at: Vector3, n: int, v := 1.4) -> void:
	var k := int(round(float(n) * _clb_def().dust))
	if k > 0:
		_burst(at, _surf_biome_at(_cell_of(at)).cliff_color.lightened(0.15), k, v)

# ───── КАЖДЫЙ ШАГ ─────

# true — герой на стене или съезжает, обычного шага не будет
func _clb_move(hv: Vector3, move_in: Vector2, on_floor: bool, delta: float) -> bool:
	_clb_wait = maxf(0.0, _clb_wait - delta)
	_clb_trip = maxf(0.0, _clb_trip - delta)
	var p := player.global_position
	if clb != CLB_NO and (_clb_at.distance_to(p) > 1.0 or swimming or riding or climbing or (clb != CLB_SKID and not wall_on)):
		_clb_stop()
	_clb_at = p
	if riding or climbing or swimming or surfing or sitting:
		_clb_hill = 0.0
		return false
	if move_in.length() < 0.1:
		_clb_rest = false
		_clb_push = 0.0
	if on_floor:
		_clb_floor = p.y - 0.9
		var rv := player.get_real_velocity()
		_clb_run = maxf(Vector2(rv.x, rv.z).length(), _clb_run - 6.0 * delta)
	var out := false
	match clb:
		CLB_OVER: out = _clb_over(delta)
		CLB_UP: out = _clb_up(hv, move_in, on_floor, delta)
		CLB_SLIP: out = _clb_slip(on_floor, delta)
		_: out = _clb_try(hv, move_in, on_floor, delta) or _clb_skid(hv, on_floor, delta)
	_clb_at = player.global_position
	return out

# упёрлась ли в камень и стоит ли лезть
func _clb_try(hv: Vector3, move_in: Vector2, on_floor: bool, delta: float) -> bool:
	var d := _clb_def()
	var flat := Vector3(hv.x, 0, hv.z)
	if move_in.length() < 0.1 or flat.length() < 0.3 or _clb_rest or _clb_wait > 0.0 or _clb_trip > 0.0 or jump_buf > 0.0 \
			or dodge_t > 0.0 or knock.length() > 1.0 or blocking or swing_t > 0.0 or (not on_floor and not d.catch_air):
		_clb_push = 0.0
		return false
	var dir := flat.normalized()
	var rv := player.get_real_velocity()
	if on_floor and Vector3(rv.x, 0, rv.z).dot(dir) > flat.length() * 0.5:
		_clb_push = maxf(0.0, _clb_push - delta)
		return false   # идёт — не мешаем
	if not on_floor and (vel_y > 3.0 or vel_y < -9.0):
		return false
	var hit := _clb_ahead(dir, 0.3)
	if hit.is_empty():
		_clb_push = 0.0
		return false
	var n := Vector3((hit["n"] as Vector3).x, 0, (hit["n"] as Vector3).z).normalized()
	if dir.dot(-n) < 0.7:
		if dir.dot(-n) < 0.3 or Vector2(rv.x, rv.z).length() > flat.length() * 0.2:
			_clb_push = 0.0
			return false   # идёт вдоль стены
		n = -dir   # застрял в углу между гранями: лезет туда, куда идёт
	_clb_push += delta
	if on_floor and _clb_push < d.push_time:
		return false
	var feet := player.global_position.y - 0.9
	var base := feet if on_floor else minf(_clb_floor, feet)
	var most := _clb_reach()
	var sc := _clb_scan(-n, feet, maxf(most, d.grab) + 0.5)
	if sc.is_empty():
		_clb_wait = 0.15
		return false
	var h: float = sc["h"]
	if h <= d.grab and (on_floor or vel_y < 1.5):
		wall_n = n
		_clb_begin_over(sc)
		return true
	if stamina < 8.0:
		return false   # нет сил: на невысокое ещё залезет, а карабкаться не будет
	var all := h + feet - base   # от земли, а не от прыжка: подпрыгнув, выше не залезешь
	if all > most and (not d.try_high or not on_floor):
		return false
	if not on_floor and vel_y > 0.5:
		return false
	clb = CLB_UP
	wall_on = true
	wall_n = n
	vel_y = 0.0
	_clb_y0 = base
	_clb_high = all > most
	_clb_lim = d.try_height * randf_range(0.85, 1.15) if _clb_high else all + 0.5   # уступ оказался слишком узким — дальше уже скала
	_clb_ph = 0.0
	_clb_n = 0
	_clb_drop = 0.0
	_clb_leap = 0.0
	_clb_stuck = 0.0
	_clb_steep = rad_to_deg(acos(clampf((hit["n"] as Vector3).y, -1.0, 1.0)))
	_clb_holds(true)
	Audio.play("climb", player.global_position, -3.0)
	return true

# лезет: рывками от перехвата к перехвату, вдоль самой поверхности
func _clb_up(hv: Vector3, move_in: Vector2, on_floor: bool, delta: float) -> bool:
	var d := _clb_def()
	var p := player.global_position
	var feet := p.y - 0.9
	if knock.length() > 2.5:   # ударили — руки разжались
		_clb_fall(false)
		return true
	var hit := _clb_ahead(-wall_n, 0.75)
	if hit.is_empty():   # крутое кончилось
		_clb_stop()
		_clb_wait = 0.1
		vel_y = 0.0
		return false
	var n: Vector3 = hit["n"]
	_clb_steep = lerpf(_clb_steep, rad_to_deg(acos(clampf(n.y, -1.0, 1.0))), minf(1.0, delta * 8.0))
	wall_n = wall_n.slerp(Vector3(n.x, 0, n.z).normalized(), minf(1.0, delta * 8.0)).normalized()
	var side := Vector3.UP.cross(wall_n).normalized()
	var want := Vector3(hv.x, 0, hv.z).normalized() if move_in.length() > 0.1 else Vector3.ZERO
	var up_in := want.dot(-wall_n)
	var side_in := want.dot(side)
	if absf(side_in) < 0.35:
		side_in = 0.0
	var w := _cargo_weight()
	# край близко — подтянуться
	if up_in > 0.3:
		var sc := _clb_scan(-wall_n, feet, d.grab)
		if not sc.is_empty() and float(sc["h"]) <= d.grab:
			_clb_begin_over(sc)
			return true
	if on_floor and (up_in < -0.3 or feet - _clb_y0 > 0.5):
		_clb_stop()   # слез или выбрался на пологое место
		_clb_wait = 0.25
		return false
	if jump_buf > 0.0:
		jump_buf = 0.0
		if up_in < -0.3:
			_clb_stop()
			_clb_wait = 0.5
			vel_y = CFG.jump_velocity * 0.8
			player.velocity = wall_n * 4.0 + Vector3(0, vel_y, 0)
			player.move_and_slide()
			return true
		if _clb_leap <= 0.0 and stamina > d.leap_cost * 0.5:
			stamina = maxf(0.0, stamina - d.leap_cost)
			_clb_leap = 0.22
			_clb_ph = 1.0
			_clb_puff(p + Vector3(0, -0.8, 0), 4)
	_clb_leap = maxf(0.0, _clb_leap - delta)
	_clb_drop = maxf(0.0, _clb_drop - delta)
	var moving := absf(up_in) > 0.2 or side_in != 0.0
	if moving:
		_clb_ph += delta * d.moves / (1.0 + w * d.cargo_cost)
	if _clb_ph >= 1.0:
		_clb_ph = fmod(_clb_ph, 1.0)
		_clb_n += 1
		_clb_holds(false)
		Audio.play("climb", p, -6.0)
		var risk := d.slips * (0.07 + _clb_wet() * 0.4 + w * 0.006) * clampf((_clb_steep - 45.0) / 35.0, 0.3, 1.0)
		if _clb_n > 1 and up_in > 0.0 and _clb_leap <= 0.0 and randf() < risk:
			_clb_drop = 0.16
			_clb_puff(p - wall_n * 0.3 + Vector3(0, -0.8, 0), 7)
			Audio.play("land", p, -10.0)
	# вдоль поверхности: пологая — вперёд и вверх, отвесная — только вверх
	var nn := Vector3(n.x, maxf(n.y, 0.0), n.z).normalized()
	var along := (Vector3.UP - nn * nn.y).normalized()
	var pull := 0.35 + 1.3 * sin(PI * _clb_ph)   # подтянулся — перехватил — подтянулся
	var v := along * up_in * d.speed / (1.0 + w * d.cargo_cost) * pull + side * side_in * d.side_speed
	if _clb_leap > 0.0:
		v = along * d.speed * 3.0
	elif _clb_drop > 0.0:
		v = -along * 1.7
	player.velocity = v - nn * 0.7
	vel_y = v.y
	player.move_and_slide()
	player.rotation.y = lerp_angle(player.rotation.y, atan2(wall_n.x, wall_n.z), minf(1.0, delta * 12.0))
	fall_peak = player.global_position.y
	var rose := player.global_position.y - p.y
	_flap_t = 0.0
	# силы
	var hard := clampf(remap(_clb_steep, 50.0, 85.0, 0.5, 1.0), 0.5, 1.0) * _wx_climb_cost() * (1.0 + w * d.cargo_cost)
	stamina = maxf(0.0, stamina - (maxf(rose, 0.0) * d.cost * hard if moving else d.hang_cost * hard * delta))
	_clb_stuck = _clb_stuck + delta if up_in > 0.5 and rose < 0.1 * delta and _clb_drop <= 0.0 else 0.0
	if stamina <= 0.0 or player.global_position.y - 0.9 - _clb_y0 > _clb_lim or _clb_stuck > 0.6:
		_clb_fall(_clb_high or stamina > 0.0)
		return true
	_clb_holds_tick(delta)
	return true

# ───── ПОДТЯНУТЬСЯ НА КРАЙ ─────

func _clb_begin_over(sc: Dictionary) -> void:
	var d := _clb_def()
	var lip: Vector3 = sc["lip"]
	var h: float = sc["h"]
	var w := _cargo_weight()
	clb = CLB_OVER
	wall_on = true
	_clb_from = player.global_position
	_clb_to = (sc["to"] as Vector3) + Vector3(0, 0.93, 0)
	_clb_lip = lip
	_clb_len = maxf(0.28, d.over_time * (0.3 + 0.7 * h) * (1.0 + w * d.cargo_cost))
	_clb_ph = 0.0
	vel_y = 0.0
	stamina = maxf(0.0, stamina - d.cost * 0.35 * h)
	if _clb_limbs.is_empty():
		_clb_holds(true)
	var side := Vector3.UP.cross(wall_n).normalized()
	for i in 2:
		var q := lip - wall_n * 0.08 + side * (0.2 if i == 0 else -0.2)
		var g := _clb_ray(q + Vector3(0, 0.5, 0), q - Vector3(0, 0.6, 0))
		_clb_reset(i, (g["position"] as Vector3) if not g.is_empty() else q)
	if h > 0.7:
		Audio.play("climb", _clb_from, -2.0)

func _clb_over(delta: float) -> bool:
	_clb_ph = minf(1.0, _clb_ph + delta / _clb_len)
	var k := _clb_ph
	# сначала вверх с заминкой посередине, потом вперёд: иначе прошёл бы сквозь край
	var up := smoothstep(0.0, 0.8, k) * 0.7 + smoothstep(0.4, 0.8, k) * 0.3
	var at := _clb_from.lerp(_clb_to, smoothstep(0.4, 1.0, k))
	at.y = lerpf(_clb_from.y, _clb_to.y, up)
	player.global_position = at
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = at.y
	player.rotation.y = lerp_angle(player.rotation.y, atan2(wall_n.x, wall_n.z), minf(1.0, delta * 14.0))
	if k > 0.35 and int(_clb_limbs[2].get("over", 0)) == 0:   # колено на край
		_clb_limbs[2]["over"] = 1
		_clb_reset(2, _clb_lip - wall_n * 0.12 + Vector3.UP.cross(wall_n).normalized() * 0.13)
	_clb_holds_tick(delta * 1.4)
	if k >= 1.0:
		_clb_stop()
		_clb_floor = at.y - 0.93
		_clb_wait = 0.05
		_clb_puff(at + Vector3(0, -0.85, 0), 3, 0.9)
	return true

# ───── СРЫВАЕТСЯ ─────

func _clb_fall(high: bool) -> void:
	clb = CLB_SLIP
	_clb_v = 0.6
	_clb_ph = 0.0
	_clb_rest = true
	var p := player.global_position
	_clb_puff(p - wall_n * 0.3 + Vector3(0, 0.3, 0), 6)
	Audio.play("shield_surf", p, -8.0)
	if high and _t - _clb_said > 40.0 and _rope_def().enabled:
		_clb_said = _t
		_say("Высоко, руками не выйдет: тут нужна верёвка" if _rope_count() == 0 else "Высоко, руками не выйдет: закинь верёвку (E)", 2.5)

func _clb_slip(on_floor: bool, delta: float) -> bool:
	var d := _clb_def()
	_clb_ph += delta
	var hit := _clb_ahead(-wall_n, 0.8)
	if hit.is_empty() or (on_floor and _clb_ph > 0.1) or _clb_ph > 6.0:
		var hard := _clb_v
		_clb_stop()
		_clb_wait = 0.3
		_clb_trip = d.stumble
		_clb_trip_v = wall_n * minf(hard, 3.0) * 0.5
		if on_floor:
			_clb_puff(player.global_position + Vector3(0, -0.85, 0), 8, 1.8)
			Audio.play("land", player.global_position, -4.0)
			shake = maxf(shake, 0.1)
		else:
			vel_y = -hard
		return false
	var n: Vector3 = hit["n"]
	var nn := Vector3(n.x, maxf(n.y, 0.0), n.z).normalized()
	_clb_v = move_toward(_clb_v, d.fall_speed, 12.0 * delta)
	var v := (nn * nn.y - Vector3.UP).normalized() * _clb_v
	player.velocity = v - nn * 0.5
	vel_y = v.y
	player.move_and_slide()
	fall_peak = player.global_position.y   # скользит по камню, а не летит
	if randf() < delta * 14.0:
		_clb_puff(player.global_position - wall_n * 0.35 + Vector3(0, randf_range(-0.8, 0.6), 0), 2)
	_clb_holds(true)   # руки скребут по стене
	return true

# слишком крутой склон: съезжает на ногах, A и D — в сторону, пробел — спрыгнуть
func _clb_skid(hv: Vector3, on_floor: bool, delta: float) -> bool:
	var d := _clb_def()
	if d.skid and not on_floor and vel_y <= 0.0 and jump_buf <= 0.0 and knock.length() < 3.0:
		var p := player.global_position
		var h := _clb_ray(p, p + Vector3.DOWN * 1.6)
		if _clb_ok(h) and (h["normal"] as Vector3).y < 0.62 and (h["normal"] as Vector3).y > cos(deg_to_rad(d.skid_angle)):
			_clb_skid_t += delta
			var n: Vector3 = h["normal"]
			var down := (n * n.y - Vector3.UP).normalized()
			if clb != CLB_SKID:
				# короткий скат у подножия не в счёт: через метр должно быть всё так же круто
				var q := p + Vector3(down.x, 0, down.z).normalized() * 0.8
				if _clb_skid_t < 0.12 or not _clb_ray(q, q + Vector3.DOWN * 2.0).is_empty():
					return false
			if clb != CLB_SKID:
				clb = CLB_SKID
				_clb_v = clampf(player.velocity.dot(down), 1.0, d.skid_speed)
				Audio.play("shield_surf", p, -8.0)
			_clb_v = move_toward(_clb_v, d.skid_speed, 7.0 * delta)
			var side := Vector3.UP.cross(n).normalized()
			var v := down * _clb_v + side * Vector3(hv.x, 0, hv.z).dot(side) * 0.7
			player.velocity = v - n * 0.6
			vel_y = v.y
			player.move_and_slide()
			fall_peak = player.global_position.y
			_clb_run = 0.0
			player.rotation.y = lerp_angle(player.rotation.y, atan2(-v.x, -v.z), minf(1.0, delta * 6.0))
			if randf() < delta * _clb_v * 2.0:
				_clb_puff(player.global_position + Vector3(0, -0.85, 0), 2)
			return true
	_clb_skid_t = 0.0
	if clb == CLB_SKID:
		clb = CLB_NO
		if on_floor and _clb_v > 4.0:
			_clb_trip = d.stumble * 0.6
			_clb_trip_v = Vector3(player.velocity.x, 0, player.velocity.z).limit_length(3.0)
		elif jump_buf > 0.0:
			coyote = 0.12   # оттолкнуться от склона можно
	return false

# обычный шаг по склону: в гору тяжелее, на бегу по крутому может оступиться
func _clb_walk(hv: Vector3, on_floor: bool, delta: float) -> Vector3:
	var d := _clb_def()
	if _clb_trip > 0.0:
		var k := clampf(_clb_trip / maxf(0.05, d.stumble), 0.0, 1.0)
		_clb_hill = move_toward(_clb_hill, 0.0, delta * 4.0)
		return hv * lerpf(0.8, 0.3, k) + _clb_trip_v * k
	var flat := Vector3(hv.x, 0, hv.z)
	var hill := 0.0
	if on_floor and flat.length() > 0.3 and not riding and not swimming and not surfing:
		var n := player.get_floor_normal()
		var ang := rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
		var out := Vector3(n.x, 0, n.z).normalized()
		hill = smoothstep(24.0, 50.0, ang) * maxf(0.0, flat.normalized().dot(-out))
		if ang > 36.0 and dodge_t <= 0.0:
			var risk := (0.1 if flat.length() > MOVE_SPEED * 1.1 else 0.0) + _clb_wet() * 0.15 + maxf(0.0, _cargo_weight() - 6.0) * 0.006
			if randf() < d.trips * risk * smoothstep(36.0, 48.0, ang) * delta:
				_clb_trip = maxf(0.25, d.stumble)
				_clb_trip_v = out * 1.6
				_clb_puff(player.global_position + Vector3(0, -0.85, 0), 6)
				Audio.play("land", player.global_position, -8.0)
	_clb_hill = lerpf(_clb_hill, hill, minf(1.0, delta * 6.0))
	return hv * (1.0 - d.uphill_slow * _clb_hill)

# ───── РУКИ И НОГИ НА КАМНЕ ─────

func _clb_reset(i: int, to: Vector3) -> void:
	var l: Dictionary = _clb_limbs[i]
	l["from"] = _clb_limb(l)
	l["to"] = to
	l["t"] = 0.0

func _clb_limb(l: Dictionary) -> Vector3:
	var k := smoothstep(0.0, 1.0, float(l["t"]))
	return (l["from"] as Vector3).lerp(l["to"], k) + wall_n * sin(PI * k) * 0.14

# за что взяться: side — вбок от середины, y — от середины тела
func _clb_hold(side: float, y: float) -> Vector3:
	var p := player.global_position
	var o := p + Vector3.UP.cross(wall_n).normalized() * side + Vector3(0, y, 0)
	var h := _clb_ray(o + wall_n * 0.2, o - wall_n * 1.6)
	if h.is_empty():   # выше края: рука ложится сверху
		var q := o - wall_n * (CLB_R + 0.3)
		h = _clb_ray(q + Vector3(0, 0.2, 0), q - Vector3(0, 1.2, 0))
		return (h["position"] as Vector3) if not h.is_empty() else o - wall_n * 0.45
	var at: Vector3 = h["position"]
	return at + wall_n * (_sg_push(at) if sg_on and h["collider"] == coll_body else 0.0)

# новый перехват: рука и нога наискосок. all — все сразу
func _clb_holds(all: bool) -> void:
	var fresh := _clb_limbs.is_empty()
	while _clb_limbs.size() < 4:
		_clb_limbs.append({"from": Vector3.ZERO, "to": Vector3.ZERO, "t": 1.0})
	for i in 4:
		if not all and (i == 0 or i == 3) != (_clb_n % 2 == 0):
			continue
		var s := (0.22 if i < 2 else 0.15) * (1.0 if i % 2 == 0 else -1.0)
		var y := (1.05 if i < 2 else -0.22) - (0.22 if all and (i == 1 or i == 2) else 0.0)
		var to := _clb_hold(s, y)
		if fresh or all:
			_clb_limbs[i] = {"from": to, "to": to, "t": 1.0}
		else:
			_clb_reset(i, to)

func _clb_holds_tick(delta: float) -> void:
	for l: Dictionary in _clb_limbs:
		l["t"] = minf(1.0, float(l["t"]) + delta * 6.0)

# поза для модели (зовёт _tp_update)
func _clb_pose(root: Node3D, model: Node) -> void:
	var d := _clb_def()
	var pts: Array[Vector3] = []
	if wall_on and d.hands and not _clb_limbs.is_empty():
		for l: Dictionary in _clb_limbs:
			pts.append(_clb_limb(l))
		if clb == CLB_UP or clb == CLB_SLIP:
			# на пологой скале ложится на неё всем телом
			root.rotate_object_local(Vector3.RIGHT, deg_to_rad(clampf(90.0 - _clb_steep, 0.0, 45.0)) * 0.75)
	model.set("grip", pts)
	model.set("grip_free", clampf((_clb_ph - 0.7) / 0.3, 0.0, 1.0) if clb == CLB_OVER else 0.0)
	model.set("skid", 1.0 if clb == CLB_SKID else 0.0)
	model.set("trip", clampf(_clb_trip / maxf(0.05, d.stumble), 0.0, 1.0))
	model.set("uphill", _clb_hill)

# climb.tres поменяли при запущенной игре
func _clb_hot(delta: float) -> void:
	_clb_t += delta
	if _clb_t < 1.0 or not OS.has_feature("editor") or not FileAccess.file_exists(CLB_FILE):
		return
	_clb_t = 0.0
	var md := FileAccess.get_md5(CLB_FILE)
	if _clb_md != "" and md != _clb_md:
		_clb_d = Game.reread(CLB_FILE) as ClimbDef
		if not _clb_d.enabled:
			_clb_stop()
	_clb_md = md
