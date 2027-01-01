extends "res://scripts/dungeon/12g_delivery.gd"
# ВЕРЁВКА: сбросить с обрыва на колышке или закинуть наверх с крюком, спуститься, подняться, раскачаться, забрать.
# Настройки — config/rope.tres (RopeDef), сама верёвка (точки, падение, вид) — scripts/common/rope_line.gd.
# Герой на верёвке — груз на натянутой нити: нить огибает край скалы (_rope_hull), дальше последнего изгиба он качается.

const ROPE_FILE := "res://config/rope.tres"
const ROPE_STEP := 0.25        # шаг, с которым щупаем землю впереди, м
const ROPE_KICK := 0.7         # сколько длится прыжок от стены, с
const ROPE_HAND := 0.55        # руки выше середины героя, м

var ropes: Array[RopeLine] = []
var rope_on := false           # герой висит на верёвке (или держится за неё, стоя на уступе)
var placed_ropes: Array = []   # повешенные на надмире: [крюк, x, y, z, dx, dz] — хранятся в мире
var _rope_given := false
var _rope_d: RopeDef
var _rope_cur: RopeLine
var _rope_len := 0.0           # сколько верёвки от закрепа до рук
var _rope_v := Vector3.ZERO    # скорость качания
var _rope_wall := Vector3.ZERO # стена под ногами (нормаль), ZERO — висит в воздухе
var _rope_up := false          # лезет вверх (выносливость не возвращается)
var _rope_cd := 0.0
var _rope_blocked := 0.0
var _rope_kick_t := 0.0        # летит, оттолкнувшись от стены
var _rope_was := INF           # самая короткая нить до рук за этот подъём
var _rope_say_t := 0.0
var _rope_help_t := 25.0       # сколько ещё показывать все клавиши (первые секунды на верёвке), потом только «Отпустить»
var _rope_climb_from := Vector3.ZERO
var _rope_climb_to := Vector3.ZERO
var _rope_climb_t := 0.0
var _rope_plan := {}           # куда сейчас можно повесить: {ok, up, anchor, lip, out, h, why, terrain}
var _rope_plan_t := 0.0
var _rope_thrown := Vector3.ZERO # откуда закинут крюк
var _rope_ring: MeshInstance3D
var _rope_hot_t := 0.0
var _rope_md := ""
var _rope_step_d := 0.0
var _rope_wall_t := 0.0        # сколько ещё помнить стену, которой ноги только что касались
var _rope_n := Vector3.ZERO    # она же с наклоном, плавно: тяга верёвки в эту сторону не толкает
var _rope_eye := Vector3.ZERO  # насколько герой нарисован в стороне от своей опоры: плавность и выступы видимой скалы
var _rope_lag := Vector3.ZERO  # из них плавность
var _rope_push := Vector3.ZERO # и выступы
var _rope_vis_a := Vector3.INF # где он был виден на прошлом шаге физики и где на этом: между ними рисуются кадры
var _rope_vis_b := Vector3.INF
var _rope_pos := Vector3.INF    # где была опора на прошлом шаге
var _rope_stuck := 0.0         # сколько не может спуститься
var _rope_hop := false         # пора перепрыгнуть то, что мешает
var _rope_long: RopeDef = null      # она же с подарком
var _rope_long_of: RopeDef = null

func _rope_def() -> RopeDef:
	if _rope_d == null:
		_rope_d = load(ROPE_FILE) as RopeDef if ResourceLoader.exists(ROPE_FILE) else RopeDef.new()
	var more := _tower_gift("rope")   # подарок рудокопов: верёвка длиннее (12e3_tower_path.gd)
	if more <= 0.0:
		return _rope_d
	if _rope_long == null or _rope_long_of != _rope_d or not is_equal_approx(_rope_long.length, _rope_d.length + more):
		_rope_long = _rope_d.duplicate() as RopeDef
		_rope_long.length = _rope_d.length + more
		_rope_long_of = _rope_d
	return _rope_long

func _rope_works() -> bool:
	return _rope_def().enabled and (surface or _rope_def().in_caves)

func _rope_count() -> int:
	var n := 0
	for it: Dictionary in inv:
		if not it.is_empty() and String(it["slot"]) == "rope":
			n += int(it["count"])
	return n

func _rope_in_hand() -> bool:
	var it: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	return not it.is_empty() and String(it.get("slot", "")) == "rope"

# ───── ЗЕМЛЯ ВПЕРЕДИ ─────

func _rope_ignore() -> Array[RID]:
	var a: Array[RID] = [player.get_rid()]
	if car != null and is_instance_valid(car):
		a.append(car.get_rid())
	return a

func _rope_ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = _rope_ignore()
	return player.get_world_3d().direct_space_state.intersect_ray(q)

func _rope_gy(x: float, z: float, top: float) -> float:
	var h := _rope_ray(Vector3(x, top, z), Vector3(x, top - 90.0, z))
	return (h["position"] as Vector3).y if not h.is_empty() else top - 90.0

# вверх до потолка пещеры, но не выше lim
func _rope_ceil(p: Vector3, lim: float) -> float:
	var h := _rope_ray(p, p + Vector3.UP * lim)
	return (h["position"] as Vector3).y - 0.15 if not h.is_empty() else p.y + lim

# Что впереди в сторону d: подъём (закинуть крюк) или обрыв (сбросить). Пусто — ровно.
# Круто — больше 1.1 м на метр пути (на такое пешком не зайти), полого — меньше 0.9.
func _rope_scan(p: Vector3, d: Vector3, reach_up: float, reach_down: float) -> Dictionary:
	var rd := _rope_def()
	var feet := p.y - 0.9
	var top := _rope_ceil(p, rd.throw_height + 8.0)
	var ys := PackedFloat32Array()
	var y := func(i: int) -> float:
		while ys.size() <= i:
			var q := p + d * (float(ys.size()) * ROPE_STEP)
			ys.append(_rope_gy(q.x, q.z, top))
		return ys[i]
	var at := func(i: int) -> Vector3:
		return Vector3(p.x, 0, p.z) + d * (float(i) * ROPE_STEP) + Vector3(0, y.call(i), 0)
	var lim := int(maxf(reach_up, reach_down) / ROPE_STEP)
	for i in lim + 1:
		var y0: float = y.call(i)
		if absf(y0 - feet) > 1.3:
			break   # дальше уже другой ярус — отсюда не достать
		var y1: float = y.call(i + 4)
		if y1 - y0 > 1.1 and float(i) * ROPE_STEP <= reach_up:
			var j := i
			while j < i + 160 and y.call(j + 4) - y.call(j) > 0.9:
				j += 1
				# щель между глыбами в стене плато — не край: стена продолжается за ней
				if j < i + 150 and y.call(j + 4) - y.call(j) <= 0.9 and _on_plateau(_cell_of(at.call(j))):
					for k in range(12, 2, -1):
						if y.call(j + k) > y.call(j) + 0.9 or y.call(j + k) > y.call(j) - 0.4 and y.call(j + 2) < y.call(j) - 0.8:
							j += k
							break
			var h: float = y.call(j) - feet
			if h < rd.min_height:
				return {}
			if y.call(j + 2) < y.call(j) - 0.8 or y.call(j + 4) < y.call(j) - 1.0:
				return {}   # не уступ, а столб или дерево
			var lip: Vector3 = at.call(j)
			var a: Vector3 = at.call(j + 2) + Vector3(0, 0.05, 0)
			var out := {"ok": true, "up": true, "anchor": a, "lip": lip, "out": -d, "h": h, "why": "",
				"terrain": not surface or _surf_raw(a.x, a.z) > a.y - 1.5}
			if surface and _on_plateau(_cell_of(a)) and minf(_surf_raw(a.x, a.z), _surf_raw(a.x + d.x, a.z + d.z)) < a.y - 1.5:
				return {}      # макушка глыбы, а не край: стоять там негде
			if h > rd.throw_height:
				out["ok"] = false
				out["why"] = "Слишком высоко: %.0f м, крюк летит до %.0f" % [h, rd.throw_height]
			elif Vector2(lip.x - p.x, lip.z - p.z).length() + h > rd.length:
				out["ok"] = false
				out["why"] = "Верёвка коротка: до верха %.0f м" % h
			elif not _rope_ray(Vector3(p.x, lip.y + 0.6, p.z) - d * 0.3, a + Vector3(0, 0.5, 0)).is_empty() \
					or not _rope_ray(p, Vector3(p.x, lip.y + 0.6, p.z) - d * 0.3).is_empty():
				out["ok"] = false
				out["why"] = "Крюк не пролетит: сверху что-то мешает"
			return out
		if y0 - y1 > 1.1 and float(i) * ROPE_STEP <= reach_down:
			var l := i
			while l < i + 4 and y.call(l) - y.call(l + 1) < 0.25:
				l += 1
			var j := l
			while j < l + 160 and y.call(j) - y.call(j + 4) > 0.9:
				j += 1
			var h: float = feet - y.call(j)
			if h < rd.min_height:
				return {}
			var lip: Vector3 = at.call(l)
			var ap := lip - d * 0.9
			ap.y = _rope_gy(ap.x, ap.z, lip.y + 1.5) + 0.05
			if ap.y < lip.y - 1.0:
				return {}
			var free := _rope_ray(p, Vector3(lip.x, maxf(p.y, lip.y + 0.9), lip.z) + d * 0.6).is_empty() \
					and _rope_ray(p - Vector3(0, 0.5, 0), Vector3(lip.x, maxf(p.y - 0.5, lip.y + 0.4), lip.z) + d * 0.6).is_empty()
			return {"ok": free, "up": false, "anchor": ap, "lip": lip, "out": d, "h": h, "why": "" if free else "Край загорожен", "terrain": true}
	return {}

# ломаная вдоль земли от закрепа в сторону out, длиной не меньше len (так лежит верёвка)
func _rope_profile(a: Vector3, out: Vector3, ln: float) -> PackedVector3Array:
	var r := _rope_def().thickness + 0.02
	var path := PackedVector3Array([a])
	var s := 0.0
	var i := 1
	while s < ln and i < 400:
		var q := a + out * (float(i) * ROPE_STEP)
		var last := path[path.size() - 1]
		q.y = _rope_gy(q.x, q.z, last.y + 1.0) + r
		if q.y < last.y - 0.4:
			q += out * 0.06   # на отвесном — чуть от стены
		s += last.distance_to(q)
		path.append(q)
		i += 1
	return path

# Натянутая нить от a до b поверх земли: верхняя выпуклая оболочка рельефа между ними.
func _rope_hull(a: Vector3, b: Vector3) -> PackedVector3Array:
	var fl := Vector3(b.x - a.x, 0, b.z - a.z)
	var dist := fl.length()
	var out := PackedVector3Array([a])
	if dist > 0.05:
		var st := maxf(0.2, dist / 120.0)   # щупаем в одних и тех же местах от закрепа: иначе изгиб прыгает при каждом шаге
		var n := ceili(dist / st)
		var top := maxf(a.y, b.y) + 0.6
		for i in range(1, n):
			var q := a + fl * (float(i) * st / dist)
			q.y = _rope_gy(q.x, q.z, top) + 0.07
			if q.y > top - 0.05:
				continue   # потолок над головой, а не земля
			_rope_hull_add(out, q, a, fl / dist)
	_rope_hull_add(out, b, a, fl / dist if dist > 0.05 else Vector3.RIGHT)
	return out

func _rope_hull_add(h: PackedVector3Array, q: Vector3, a: Vector3, d: Vector3) -> void:
	while h.size() >= 2:
		var p1 := h[h.size() - 2]
		var p2 := h[h.size() - 1]
		var v1 := Vector2((p2 - p1).dot(d), p2.y - p1.y)
		var v2 := Vector2((q - p1).dot(d), q.y - p1.y)
		if v1.x * v2.y - v1.y * v2.x < 0.0:
			break   # изгиб вниз — верёвка здесь лежит на краю
		h.remove_at(h.size() - 1)
	h.append(q)

# ───── ГДЕ СКАЛА ВИДНА ─────
# Выступы скал только нарисованы, столкновения ровные (07g, _sg_push). Верёвка и герой рисуются поверх видимого камня.

# сколько от p наружу (в сторону out) до видимой стены на этой высоте. Меньше нуля — стена позади; −INF — рядом стены нет
func _rope_seen(p: Vector3, out: Vector3) -> float:
	var was := -1.5
	if (_sg_h(p.x + out.x * was, p.z + out.z * was) if sg_on else _surf_h(p + out * was)) <= p.y:
		return -INF
	var o := was + 0.25
	while o <= 1.5:
		var q := p + out * o
		var h := _sg_h(q.x, q.z) if sg_on else _surf_h(q)
		if h <= p.y:
			for i in 4:   # точнее
				var m := (was + o) * 0.5
				var qm := p + out * m
				if (_sg_h(qm.x, qm.z) if sg_on else _surf_h(qm)) <= p.y:
					o = m
				else:
					was = m
			return o + _sg_push(p + out * o)
		was = o
		o += 0.25
	return -INF

# куда сдвинуть героя, чтобы он держался за видимую стену: по самому выступающему месту от рук до ступней
func _rope_push_want() -> Vector3:
	var n := _rope_wall if rope_on else (Vector3((get("wall_n") as Vector3).x, 0, (get("wall_n") as Vector3).z).normalized() if get("wall_on") == true else Vector3.ZERO)
	var hang := n == Vector3.ZERO
	if hang and rope_on and not player.is_on_floor():
		n = _rope_cur.out
	if n == Vector3.ZERO or not surface:
		return Vector3.ZERO
	var far := -INF
	for y: float in [0.75, 0.3, -0.2, -0.75]:
		far = maxf(far, _rope_seen(player.global_position + Vector3(0, y, 0), n))
	if far == -INF:
		return Vector3.ZERO
	var need := far + _rope_def().wall_gap
	return n * clampf(maxf(need, 0.0) if hang else need, -0.5, 2.0)

# после движения героя, каждый шаг физики
func _rope_look(delta: float) -> void:
	var p := player.global_position
	var on: bool = rope_on or get("wall_on") == true
	if not on and _rope_eye == Vector3.ZERO:
		_rope_pos = p
		_rope_vis_b = Vector3.INF
		return
	var sm := _rope_def().smooth
	var step := p - _rope_pos if _rope_pos != Vector3.INF else Vector3.ZERO
	if step.length() > 1.5:
		step = Vector3.ZERO   # перенесли в другое место
		_rope_lag = Vector3.ZERO
		_rope_push = Vector3.ZERO
		_rope_vis_b = Vector3.INF
	if on and sm > 0.0:
		# через край — почти без отставания: иначе герой срежет угол прямо сквозь землю
		_rope_lag = ((_rope_lag - step) * exp(-delta / (sm * (0.3 if _rope_climb_t > 0.0 else 1.0)))).limit_length(1.2)
	else:
		_rope_lag *= exp(-delta * 10.0)
	_rope_push = _rope_push.lerp(_rope_push_want() if on else Vector3.ZERO, 1.0 - exp(-delta * 7.0))
	_rope_eye = _rope_lag + _rope_push
	if not on and _rope_eye.length() < 0.004:
		_rope_eye = Vector3.ZERO
		_rope_lag = Vector3.ZERO
		_rope_push = Vector3.ZERO
	_rope_pos = p
	_rope_vis_a = _rope_vis_b if _rope_vis_b != Vector3.INF else p + _rope_eye
	_rope_vis_b = p + _rope_eye

# сдвиг героя и камеры в этом кадре (dungeon.gd, _tp_update). Кадры идут не в такт с шагами физики — рисуем между ними
func _rope_shift() -> Vector3:
	if _rope_vis_b == Vector3.INF:
		return Vector3.ZERO
	return _rope_vis_a.lerp(_rope_vis_b, clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)) - player.global_position

# верёвки рисуются каждый кадр, а не каждый шаг физики
func _rope_frame() -> void:
	var k := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	for r: RopeLine in ropes:
		if is_instance_valid(r):
			r.frame(k, sg_push_v)

# ───── ПОВЕСИТЬ, СНЯТЬ, СОХРАНИТЬ ─────

func _rope_spawn(a: Vector3, out: Vector3, hook: bool) -> RopeLine:
	var r := RopeLine.new()
	world_root.add_child(r)
	r.setup(_rope_def(), a, out, hook)
	r.ignore = _rope_ignore()
	if surface:
		r.floor_at = func(p: Vector3) -> float: return _surf_raw(p.x, p.z)
		r.seen_at = func(p: Vector3) -> float: return _rope_seen(p, out)
	ropes.append(r)
	return r

func _rope_use(pl: Dictionary) -> void:
	if pl.is_empty():
		return
	if not bool(pl["ok"]):
		_say(String(pl["why"]), 1.8)
		return
	if not _take_one("rope"):
		_say("Верёвки кончились. Они есть у торговца, а повешенную можно забрать", 1.8)
		return
	_recalc()
	var out: Vector3 = pl["out"]
	var a: Vector3 = pl["anchor"]
	var up := bool(pl["up"])
	var hand := player.global_position + Vector3(0, 0.6, 0)
	player.rotation.y = atan2(out.x, out.z) if up else atan2(-out.x, -out.z)
	set("face_t", 0.0)
	var r := _rope_spawn(a, out, up)
	if up:
		r.throw_hook(hand, a)
		Audio.play("rope_throw", hand)
	else:
		# моток летит за край: дальний конец впереди
		r.coil(hand, out * 5.0 + Vector3(0, 2.0, 0), 1.0 / 60.0)
		Audio.play("rope_throw", hand)
		Audio.play("rope_hook", a)
		_burst(a, Color(0.6, 0.5, 0.35), 6, 1.2)
		var short := float(pl["h"]) + 0.9 - r.length
		if short > 1.5:
			_say("Верёвка не достаёт до земли: не хватает %.0f м" % short, 2.5)
	swing_t = maxf(swing_t, 0.35)
	if surface:
		placed_ropes.append([up, a.x, a.y, a.z, out.x, out.z])
	_rope_plan = {}

func _rope_take(r: RopeLine) -> void:
	if r == null or not is_instance_valid(r) or r.flying:
		return
	if not _add_to_inv(_make_rope(1)):
		_say("Рюкзак полон", 1.2)
		return
	if _rope_cur == r:
		_rope_release()
	for i in range(placed_ropes.size() - 1, -1, -1):
		var o: Array = placed_ropes[i]
		if surface and Vector3(float(o[1]), float(o[2]), float(o[3])).distance_to(r.anchor) < 0.1:
			placed_ropes.remove_at(i)
	ropes.erase(r)
	r.queue_free()
	_recalc()
	Audio.play("pickup", player.global_position)
	_log("Верёвка снова в рюкзаке (всего %d)" % _rope_count(), Color(0.9, 0.8, 0.55))

# старый мир убран — вместе с ним и верёвки
func _rope_clear() -> void:
	ropes.clear()
	rope_on = false
	_rope_cur = null
	_rope_plan = {}
	_rope_ring = null

func _respawn_ropes() -> void:
	if not _rope_def().enabled:
		return
	for o: Array in placed_ropes:
		var a := Vector3(float(o[1]), float(o[2]), float(o[3]))
		var out := Vector3(float(o[4]), 0, float(o[5]))
		var r := _rope_spawn(a, out, bool(o[0]))
		_rope_lay.call_deferred(r)   # столкновения мира ещё не готовы — уложится на следующем шаге

func _rope_lay(r: RopeLine) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_instance_valid(r) and r.is_inside_tree():
		r.lay(_rope_profile(r.anchor, r.out, r.length))

# верёвки герою: новому и один раз — уже созданному, если у него их нет
func _rope_give() -> void:
	if _rope_given or not _rope_def().enabled:
		return
	_rope_given = true
	if _rope_count() == 0 and _rope_def().start_count > 0 and _add_to_inv(_make_rope(_rope_def().start_count)):
		_log("В рюкзаке верёвки (%d): у обрыва или скалы их вешает E" % _rope_def().start_count, Color(0.9, 0.8, 0.55))

# ───── ПОДСКАЗКИ И КЛАВИШИ ─────

# предмет «верёвка» для [E]; зовётся, когда рядом больше нечего нажать
func _rope_prompt() -> Dictionary:
	if rope_on:
		return {"kind": "rope_hold", "pos": player.global_position}
	if not _rope_works() or riding or _rope_cd > 0.0:
		return {}
	var p := player.global_position + Vector3(0, 0.2, 0)
	var best: RopeLine = null
	var bd := _rope_def().grab_dist
	for r: RopeLine in ropes:
		if r.flying or r.anchor.distance_to(p) > r.length + 3.0:
			continue
		var nr := r.nearest(p)
		var nd := float(nr[1]) - (1.0 if _rope_at_top(r) and player.is_on_floor() else 0.0)   # наверху она уходит за край: тянемся к колышку дальше
		if nd < bd:
			bd = nd
			best = r
	if best != null:
		return {"kind": "rope", "pos": p, "rope": best}
	if _rope_plan.is_empty() or _rope_count() <= 0:
		return {}
	# E — у самого края или скалы; у домов и построек крюк предлагаем, только когда верёвка в руке
	if not _rope_in_hand() and (not bool(_rope_plan["terrain"]) or not bool(_rope_plan["ok"])):
		return {}
	return {"kind": "rope_plan", "pos": p, "plan": _rope_plan}

func _rope_text(it: Dictionary) -> String:
	match String(it["kind"]):
		"rope_hold":
			if _rope_help_t <= 0.0:
				return "[E] Отпустить"
			return "W / S — вверх, вниз  ·  Shift+S — съехать  ·  A / D — вбок  ·  Пробел — оттолкнуться  ·  [E] Отпустить"
		"rope":
			var r: RopeLine = it["rope"]
			var top := _rope_at_top(r)
			var t := "[E] Спуститься по верёвке" if top else "[E] Взяться за верёвку"
			if _rope_def().take_back and (top or _rope_def().take_below):
				t += "  ·  [F] Забрать"
			return t
		"rope_plan":
			var pl: Dictionary = it["plan"]
			if not bool(pl["ok"]):
				return String(pl["why"])
			var h := float(pl["h"])
			var n := _rope_count()
			if bool(pl["up"]):
				return "[E] Закинуть крюк: %.0f м вверх (верёвок %d)" % [h, n]
			var short := h + 0.9 - _rope_def().length
			return "[E] Сбросить верёвку: %.0f м вниз%s (верёвок %d)" % [h, ", не хватит %.0f м" % short if short > 1.5 else "", n]
	return ""

func _rope_at_top(r: RopeLine, low := 1.2) -> bool:
	return player.global_position.y - 0.9 > r.anchor.y - low

func _rope_act(it: Dictionary) -> void:
	match String(it["kind"]):
		"rope_hold": _rope_release()
		"rope": _rope_grab(it["rope"])
		"rope_plan": _rope_use(it["plan"])

# F рядом с верёвкой
func _rope_key_take() -> bool:
	if String(cur_interact.get("kind", "")) != "rope" or not _rope_def().take_back:
		return false
	var r: RopeLine = cur_interact["rope"]
	if not is_instance_valid(r) or not (_rope_def().take_below or _rope_at_top(r)):
		return false
	_rope_take(r)
	cur_interact = {}
	return true

# левая кнопка с верёвкой в руке (вместо прежней верёвки-картинки)
func _use_rope() -> void:
	if not _rope_def().enabled:
		super._use_rope()
		return
	if rope_on or not _rope_works():
		return
	var pl := _rope_scan(player.global_position, _look_flat(), _rope_def().throw_dist, _rope_def().near + 1.0)
	if pl.is_empty():
		_say("Верёвке нужен обрыв или скала (от %.1f м высотой)" % _rope_def().min_height, 1.6)
		return
	_rope_use(pl)

# ───── НА ВЕРЁВКЕ ─────

func _rope_grab(r: RopeLine) -> void:
	if r == null or not is_instance_valid(r) or r.flying or riding or driving:
		return
	var hand := player.global_position + Vector3(0, ROPE_HAND, 0)
	_rope_cur = r
	rope_on = true
	sitting = false
	set("wall_on", false)
	set("surfing", false)
	r.tail_pin = Vector3.INF
	_rope_len = clampf(RopeLine.path_len(_rope_hull(r.anchor, hand)), 0.5, r.length - 0.2)   # сразу натянута
	_rope_v = Vector3(player.velocity.x, clampf(vel_y, -6.0, 3.0), player.velocity.z) * 0.6
	_rope_wall = Vector3.ZERO
	_rope_climb_t = 0.0
	_rope_kick_t = 0.0
	_rope_wall_t = 0.0
	_rope_hop = false
	_rope_stuck = 0.0
	_rope_blocked = 0.0
	_rope_was = INF
	knock = Vector3.ZERO
	jump_buf = 0.0
	r.wake()
	Audio.play("rope_grab", hand)

func _rope_release(push := true) -> void:
	if _rope_cur != null and is_instance_valid(_rope_cur):
		_rope_cur.grip = -1
		_rope_cur.wake()
	if rope_on:
		vel_y = _rope_v.y if push else 0.0
		if push and not player.is_on_floor():
			knock = Vector3(_rope_v.x, 0, _rope_v.z)   # отпустила в раскачке — летишь дальше
		fall_peak = player.global_position.y
	rope_on = false
	_rope_cur = null
	_rope_up = false
	_rope_cd = 0.35
	jump_buf = 0.0

func _rope_cargo() -> float:
	return float(call("_cargo_weight")) if has_method("_cargo_weight") else 0.0

# движение героя, пока он держится за верёвку. false — не держится
func _rope_move(move_in: Vector2, delta: float) -> bool:
	if not rope_on:
		return false
	if _rope_cur == null or not is_instance_valid(_rope_cur) or not _rope_works():
		rope_on = false
		_rope_cur = null
		return false
	var rd := _rope_def()
	var r := _rope_cur
	var p := player.global_position
	fall_peak = p.y   # спуск по верёвке — не падение (груз тоже цел)
	vel_y = 0.0
	was_floor = player.is_on_floor()
	_rope_up = false
	# перелезаем через край
	if _rope_climb_t > 0.0:
		_rope_climb_t -= delta
		_rope_up = true
		var k := 1.0 - clampf(_rope_climb_t / 0.45, 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		var np := _rope_climb_from.lerp(_rope_climb_to, e)
		np.y = lerpf(_rope_climb_from.y, _rope_climb_to.y, minf(1.0, e * 1.6))   # сначала вверх, потом на край
		player.velocity = (np - p) / maxf(delta, 0.001)
		player.global_position = np
		_rope_v = Vector3.ZERO
		_rope_hold(np + Vector3(0, ROPE_HAND, 0))
		if _rope_climb_t <= 0.0:
			player.velocity = Vector3.ZERO
			if _rope_at_top(r, 0.6):
				_rope_release(false)
				was_floor = true
			else:
				_rope_len = RopeLine.path_len(_rope_hull(r.anchor, np + Vector3(0, ROPE_HAND, 0)))
		return true
	var hand := p + Vector3(0, ROPE_HAND, 0)
	var on := player.is_on_floor()
	_rope_wall_t = maxf(0.0, _rope_wall_t - delta)
	var hull := _rope_hull(r.anchor, hand)
	var total := RopeLine.path_len(hull)
	var hold := hull[hull.size() - 2]                # последний изгиб: вокруг него и качаемся
	var last := hold.distance_to(hand)
	var up := move_in.y < -0.1
	var down := move_in.y > 0.1
	# ── сколько верёвки до рук
	if up:
		if stamina > 0.5:
			_rope_up = true
			stamina = maxf(0.0, stamina - rd.cost_up * float(call("_wx_climb_cost")) * (1.0 + _rope_cargo() * rd.cargo_slow) * delta)
			_rope_len = minf(_rope_len, total) - rd.up_speed / (1.0 + _rope_cargo() * rd.cargo_slow) * delta
		elif not on:
			_rope_len += rd.up_speed * 0.8 * delta   # сил нет — сползает
			_rope_hint("Нет сил лезть: повиси на месте, отдохни")
	elif down:
		_rope_len += (rd.slide_speed if _rope_kick_t > 0.0 or Input.is_physical_key_pressed(KEY_SHIFT) else rd.down_speed) * delta
		_rope_len = minf(_rope_len, total + 0.5)      # лишнего не травит: иначе за краем падаешь на слабине
		if on:
			_rope_len = maxf(_rope_len, total + 0.4)
	if on and not up:
		_rope_len = maxf(_rope_len, total)           # стоишь на ногах — верёвка просто идёт за тобой
	if _rope_len > r.length - 0.2:
		_rope_len = r.length - 0.2
		if down and not on:
			_rope_hint("Верёвка кончилась. До земли %.0f м" % maxf(0.0, p.y - 0.9 - _rope_gy(p.x, p.z, p.y)))
	_rope_len = maxf(_rope_len, maxf(0.4, total - 0.6))
	# ── скорость
	var side := Vector3(cos(orb_yaw), 0, -sin(orb_yaw)) if _orbit_on() else player.global_transform.basis.x
	side = Vector3(side.x, 0, side.z).normalized()
	if on:
		var want := side * move_in.x * rd.wall_side
		if down:
			want += r.out * 2.2
		elif up and total - last > 0.1 or up and hold.y < hand.y + 0.4:
			want -= r.out * 2.2
		_rope_v = Vector3(want.x, -1.0, want.z)
		if jump_buf > 0.0 and not _rope_at_top(r) or _rope_hop:
			_rope_hop = false
			_rope_v = r.out * rd.kick + Vector3(want.x, 2.5 if jump_buf > 0.0 else 4.5, want.z)
			_rope_kick_t = ROPE_KICK   # с уступа — прыжок от скалы
			Audio.play("jump", p)
		jump_buf = 0.0
		# дошла до верха — отпускаем верёвку; встала внизу и жмёшь вниз — тоже
		if up and _rope_at_top(r, 0.6) and Vector2(p.x - r.anchor.x, p.z - r.anchor.z).length() < 1.3:
			_rope_release(false)
			return true
		if down and not _rope_at_top(r):
			var q := p + r.out * 1.6
			if _rope_gy(q.x, q.z, p.y + 1.5) > p.y - 1.9:
				_rope_release(false)
				return true
	else:
		_rope_v.y -= CFG.gravity * delta * (0.35 if _rope_kick_t > 0.0 else 1.0)
		if _rope_wall != Vector3.ZERO and _rope_kick_t <= 0.0:
			# ноги упираются в стену: шаги вбок, без команды — стоит крепко
			var along := _rope_wall.cross(Vector3.UP).normalized()
			if along.dot(side) < 0.0:
				along = -along
			var cur := _rope_v.dot(along)
			_rope_v += along * (move_toward(cur, move_in.x * rd.wall_side, delta * 14.0) - cur)
		else:
			_rope_v += side * move_in.x * rd.swing * delta
			_rope_v *= exp(-delta * 0.25)
		if jump_buf > 0.0:
			jump_buf = 0.0
			if _rope_wall != Vector3.ZERO:
				_rope_v = _rope_wall * rd.kick + side * move_in.x * rd.wall_side + Vector3(0, 0.8, 0)
				_rope_kick_t = ROPE_KICK
				_rope_wall = Vector3.ZERO
				_rope_wall_t = 0.0
				Audio.play("jump", p)
	# ── нить не растягивается
	var free := _rope_len - (total - last)
	if _rope_kick_t > 0.0:   # оттолкнулась: нить на миг ослабла, герой отлетает дугой
		free += 1.6 * _rope_kick_t / ROPE_KICK
		_rope_kick_t -= delta
	var np := hand + _rope_v * delta
	if free < 0.15:
		if not on or up:
			np = RopeLine.along(hull, _rope_len)
			_rope_v = Vector3.ZERO
	else:
		var to := np - hold
		if to.length() > free:
			var dr := to.normalized()
			np = hold + dr * free
			var rad := _rope_v.dot(dr)
			if rad > 0.0:
				_rope_v -= dr * rad
	var mv := ((np - hand) / maxf(delta, 0.001)).limit_length(16.0)
	# верёвка тянет сквозь скалу: вдоль стены — пожалуйста, в саму стену — нет. Иначе герой каждый шаг бьётся об неё и дрожит
	if _rope_wall_t > 0.0 and not on and _rope_kick_t <= 0.0:
		var into := mv.dot(_rope_n)
		if into < 0.0:
			mv -= _rope_n * (into + minf(0.25, -into))   # чуть-чуть прижата, чтобы не отставать от вмятин
	player.velocity = mv
	player.move_and_slide()
	# застряла на выступе — скорость не копится
	_rope_v = _rope_v.limit_length(player.global_position.distance_to(p) / maxf(delta, 0.001) + 1.5)
	var touch := Vector3.ZERO
	var lean := Vector3.ZERO
	for i in player.get_slide_collision_count():
		var n := player.get_slide_collision(i).get_normal()
		var vn := _rope_v.dot(n)
		if vn < 0.0:
			_rope_v -= n * vn
		if n.y < 0.72 and n.y > -0.3:
			touch += Vector3(n.x, 0, n.z).normalized()
			lean += n
	if touch.length() < 0.1 and not on and _rope_v.dot(r.out) < 1.0:
		# чуть оторвалась от стены (неровность) — ноги всё ещё достают
		var h := _rope_ray(p, p - (_rope_wall if _rope_wall != Vector3.ZERO else r.out) * 0.85)
		if not h.is_empty() and absf((h["normal"] as Vector3).y) < 0.75:
			var hn: Vector3 = h["normal"]
			touch = Vector3(hn.x, 0, hn.z).normalized()
			if _rope_wall_t <= 0.0:
				lean = hn
	# стена помнится ещё миг и поворачивает плавно: касание, которое то есть, то нет, не дёргает героя
	var turn := 1.0 - exp(-delta * 12.0)
	if touch.length() > 0.1 and _rope_kick_t <= 0.0:
		var tn := touch.normalized()
		_rope_wall = tn if _rope_wall == Vector3.ZERO or _rope_wall.dot(tn) < -0.5 else _rope_wall.lerp(tn, turn).normalized()
		if lean.length() > 0.1:
			_rope_n = lean.normalized() if _rope_wall_t <= 0.0 or _rope_n.dot(lean) <= 0.0 else _rope_n.lerp(lean.normalized(), turn).normalized()
			_rope_wall_t = 0.25
	elif _rope_wall_t <= 0.0 or _rope_kick_t > 0.0:
		_rope_wall = Vector3.ZERO
	# ── упёрлась в край: перелезть
	var moved := player.global_position.distance_to(p)
	if up and _rope_up:
		# лезет, а ближе к закрепу не становится
		if total < _rope_was - 0.02 or _rope_kick_t > 0.0:
			_rope_was = total
			_rope_blocked = 0.0
		else:
			_rope_blocked += delta
		if (hull.size() > 2 and last < 0.95 and absf(hull[hull.size() - 3].y - hold.y) < 0.8 * maxf(0.3, Vector2(hull[hull.size() - 3].x - hold.x, hull[hull.size() - 3].z - hold.z).length())) \
				or _rope_blocked > 0.3:
			_rope_mantle(hold)
	else:
		_rope_blocked = 0.0
		_rope_was = INF
	# лезет вниз, а не спускается: зажало между скалой и камнем. Отталкивается сама
	var idle := player.global_position.distance_to(p) < 0.006 if on else p.y - player.global_position.y < rd.down_speed * delta * 0.15
	_rope_stuck = _rope_stuck + delta if down and idle and _rope_kick_t <= 0.0 else 0.0
	if _rope_stuck > 0.5:
		_rope_stuck = 0.0
		if on:
			_rope_hop = true
		else:
			_rope_v = r.out * rd.kick + Vector3(0, 2.0, 0)
			_rope_kick_t = ROPE_KICK
			_rope_wall = Vector3.ZERO
			_rope_wall_t = 0.0
	# ── лицом к стене, а в воздухе — к верёвке
	var face := -_rope_wall if _rope_wall != Vector3.ZERO else Vector3(hold.x - p.x, 0, hold.z - p.z)
	if on and down:
		face = -r.out   # спиной к обрыву
	if face.length() > 0.2:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-face.x, -face.z), minf(1.0, delta * 10.0))
	_rope_hold(player.global_position + Vector3(0, ROPE_HAND, 0))
	_rope_step_d += moved
	if _rope_step_d > 1.0:
		_rope_step_d = 0.0
		Audio.play("rope_slide" if down and Input.is_physical_key_pressed(KEY_SHIFT) else "climb", p, -3.0)
	return true

# верёвка в руках: натянута по изгибам, хвост висит ниже и болтается сам
func _rope_hold(hand: Vector3) -> void:
	var r := _rope_cur
	if r == null or not is_instance_valid(r):
		return
	var f := -player.global_transform.basis.z
	var g := hand + Vector3(f.x, 0, f.z).normalized() * 0.22 + Vector3(0, 0.12, 0)
	r.taut = _rope_hull(r.anchor, g)
	r.grip = clampi(int(round(_rope_len / r.seg)), 1, r.pts.size() - 2)
	r.grip_pos = g
	r.grip_eye = _rope_eye

func _rope_mantle(edge: Vector3) -> void:
	var p := player.global_position
	var inward := -_rope_cur.out
	var a := _rope_cur.anchor
	var to_a := Vector3(a.x - edge.x, 0, a.z - edge.z)
	var spots: Array[Vector3] = []
	for k: float in [0.7, 1.0, 1.4]:
		spots.append(edge + inward * k)
		if to_a.length() > k:
			spots.append(edge + to_a.normalized() * k)
	if Vector2(a.x - p.x, a.z - p.z).length() < 2.5:
		spots.append(a)
	for q: Vector3 in spots:
		var h := _rope_ray(Vector3(q.x, maxf(edge.y, p.y) + 1.9, q.z), Vector3(q.x, p.y - 1.0, q.z))
		if h.is_empty() or (h["normal"] as Vector3).y < 0.69:
			continue
		var to := (h["position"] as Vector3) + Vector3(0, 0.95, 0)
		if to.y - p.y > 2.6 or to.y < p.y - 0.4:
			continue
		if to.distance_to(a) > p.distance_to(a) - 0.15:
			continue   # тот же уступ, где уже стоит: ближе к закрепу не станет
		_rope_over(to)
		return
	# ровного места нет: застряла под выступом — подтягиваемся через него вдоль верёвки
	if _rope_blocked > 0.6:
		var hull := _rope_hull(a, p + Vector3(0, ROPE_HAND, 0))
		var q := RopeLine.along(hull, maxf(0.0, RopeLine.path_len(hull) - 1.3)) + _rope_cur.out * 0.35
		q.y = maxf(q.y - ROPE_HAND, _rope_gy(q.x, q.z, maxf(q.y, p.y) + 1.9) + 0.97)
		if q.y - p.y < 2.8:
			_rope_over(q)

func _rope_over(to: Vector3) -> void:
	_rope_climb_from = player.global_position
	_rope_climb_to = to
	_rope_climb_t = 0.45
	_rope_blocked = 0.0
	_rope_was = INF

func _rope_hint(t: String) -> void:
	if _rope_say_t <= 0.0:
		_rope_say_t = 3.0
		_say(t, 2.0)

# ───── ЛАЗАНИЕ БЕЗ ВЕРЁВКИ (game_config «Лазание по скалам») ─────

# можно ли лезть руками на стену в сторону d: только невысокие уступы (wall_climb_max), выше нужна верёвка
func _wall_height_ok(d: Vector3) -> bool:
	if CFG.wall_climb_max <= 0.0 or not _rope_works():
		return true
	if CFG.wall_climb_no_rope and _rope_count() == 0:
		return true
	var p := player.global_position
	var top := _rope_ceil(p, 30.0)
	var prev := _rope_gy(p.x, p.z, p.y + 0.5)
	var feet := minf(prev, p.y - 0.9)
	var j := 1
	while j < 60:
		var q := p + d * (float(j) * 0.25)
		var y := _rope_gy(q.x, q.z, top)
		if y - feet > CFG.wall_climb_max:
			_rope_hint("Руками не залезть: нужна верёвка" + ("" if _rope_count() > 0 else " (её продаёт торговец)"))
			return false
		if y > feet + 0.6 and y - prev < 0.22:
			break   # уступ кончился раньше
		prev = y
		j += 1
	return true

# ───── КАЖДЫЙ ШАГ ─────

func _rope_tick(delta: float) -> void:
	var rd := _rope_def()
	_rope_cd = maxf(0.0, _rope_cd - delta)
	_rope_say_t = maxf(0.0, _rope_say_t - delta)
	if rope_on:
		_rope_help_t = maxf(0.0, _rope_help_t - delta)
	_rope_hot(delta)
	if not rd.enabled:
		if rope_on:
			_rope_release()
		return
	for i in range(ropes.size() - 1, -1, -1):
		var r := ropes[i]
		if not is_instance_valid(r):
			ropes.remove_at(i)
			continue
		if r.flying:
			_rope_thrown = player.global_position
		if r.tail_pin != Vector3.INF:
			# конец закинутой верёвки в руке, пока герой не отошёл и не полез
			if r.flying or r.grip < 0 and player.global_position.distance_to(_rope_thrown) < 2.0:
				r.tail_pin = player.global_position + Vector3(0, 0.3, 0) - player.global_transform.basis.z * 0.35
			else:
				r.tail_pin = Vector3.INF
				r.wake()
		if r.step(delta):
			_burst(r.anchor, Color(0.7, 0.68, 0.6), 8, 2.0)
			Audio.play("rope_hook", r.anchor)
	# куда можно повесить отсюда
	_rope_plan_t -= delta
	if _rope_plan_t <= 0.0:
		_rope_plan_t = 0.2
		_rope_plan = {}
		if not rope_on and not driving and not riding and _rope_works() and player.is_on_floor() and _rope_count() > 0:
			var far := rd.throw_dist if _rope_in_hand() else rd.near
			_rope_plan = _rope_scan(player.global_position, _look_flat(), far, rd.near + (1.0 if _rope_in_hand() else 0.0))
			if not _rope_plan.is_empty():
				for r: RopeLine in ropes:   # тут уже висит
					if r.flying or r.anchor.distance_to(_rope_plan["anchor"]) < 1.5:
						_rope_plan = {}
						break
	_rope_mark()

# кольцо там, где верёвка закрепится (верёвка в руке)
func _rope_mark() -> void:
	var on := _rope_def().show_target and _rope_in_hand() and not _rope_plan.is_empty() and scr == "play" and not rope_on
	if _rope_ring == null or not is_instance_valid(_rope_ring):
		if not on:
			return
		_rope_ring = MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.26
		t.outer_radius = 0.34
		t.rings = 24
		t.ring_segments = 6
		_rope_ring.mesh = t
		_rope_ring.layers = LAYER_MARKS
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.no_depth_test = true
		m.render_priority = WorldText.TEXT
		_rope_ring.material_override = m
		_rope_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(_rope_ring)
	_rope_ring.visible = on
	if on:
		_rope_ring.global_position = (_rope_plan["anchor"] as Vector3) + Vector3(0, 0.08, 0)
		(_rope_ring.material_override as StandardMaterial3D).albedo_color = Color(0.6, 1.0, 0.55) if bool(_rope_plan["ok"]) else Color(1.0, 0.4, 0.3)

# rope.tres поменяли при запущенной игре
func _rope_hot(delta: float) -> void:
	_rope_hot_t += delta
	if _rope_hot_t < 1.0:
		return
	_rope_hot_t = 0.0
	if not OS.has_feature("editor") or not FileAccess.file_exists(ROPE_FILE):
		return
	var md := FileWatch.md5(ROPE_FILE)
	if _rope_md != "" and md != _rope_md:
		var nd := Game.reread(ROPE_FILE) as RopeDef
		if nd != null:
			_rope_d = nd
			for r: RopeLine in ropes:
				if is_instance_valid(r):
					r.def = nd   # длина и звенья — у новых верёвок, остальное сразу
					r.dress()
					r.wake()
			_log("Верёвка обновлена", Color(0.7, 0.9, 1.0))
	_rope_md = md
