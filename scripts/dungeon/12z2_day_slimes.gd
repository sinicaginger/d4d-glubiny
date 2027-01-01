extends "res://scripts/dungeon/12z_night_tears.gd"
# ДНЕВНЫЕ СЛИЗНИ (config/day_slimes.tres, DaySlimesDef): днём по одному, по двое не спеша припрыгивают к герою слева и справа.
# Это обычные враги (enemies) с пометкой e["stroll"]: пока не заметили героя, просто идут к нему, дальше дерутся как все.
# Прыжок — EnemyDef → hop (10_enemies.gd). В мир не сохраняются, больше max_alive их не бывает.

const DS_FILE := "res://config/day_slimes.tres"
const DS_CLIMB := 1.3   # на такой уступ запрыгивает, м

var _ds_d: DaySlimesDef = null
var _ds_md := ""
var _ds_hot := 0.0
var _ds_t := 0.0            # через сколько секунд прийти следующему
var _ds_think := 0.0
var _ds_side := 1.0         # с какой стороны придёт следующий
var _ds_rest := true        # сейчас спокойно: после этого снова first секунд тишины

func _dsd() -> DaySlimesDef:
	if _ds_d == null:
		_ds_d = load(DS_FILE) as DaySlimesDef if ResourceLoader.exists(DS_FILE) else null
		if _ds_d == null:
			_ds_d = DaySlimesDef.new()
			_ds_d.enabled = false
	return _ds_d

func _update_enemies(delta: float) -> void:
	if surface and world_on:
		_ds_tick(delta)
	super(delta)

func _ds_tick(delta: float) -> void:
	_ds_hot += delta
	if _ds_hot > 1.0:
		_ds_hot = 0.0
		_ds_reread()
	var pp := player.global_position
	for e: Dictionary in enemies:   # не заметил — идёт к герою; в безопасном месте героя не ищут
		if e.has("stroll") and not e.has("nt") and not bool(e["aggro"]) and is_instance_valid(e["node"]):
			var ahead := Vector3(player.velocity.x, 0, player.velocity.z) * minf(3.0, (e["node"] as Node3D).global_position.distance_to(pp) / 6.0)
			e["wander"] = pp + ahead if not _ds_rest else e["home"]   # наперерез, а не вслед
			e["wander_t"] = 1.0
	_ds_t -= delta
	_ds_think -= delta
	if _ds_think > 0.0:
		return
	_ds_think = 0.5
	var calm := _ds_calm(pp)
	var n := _ds_sweep(pp, calm)
	if calm:
		_ds_rest = true
		return
	if _ds_rest:
		_ds_rest = false
		_ds_t = _dsd().first
	if _dsd().wait_fight and _ds_fight(pp):
		_ds_t = maxf(_ds_t, _dsd().after_fight)
		return
	if _ds_t > 0.0 or n >= _dsd().max_alive or not _wev_free(pp):
		return
	var d := _dsd()
	_ds_t = randf_range(d.every.x, maxf(d.every.x, d.every.y))
	if _ds_come(pp).is_empty():
		_ds_t = minf(_ds_t, 3.0)   # встать негде: попробуем чуть позже
	elif n + 1 < d.max_alive and randf() < d.pair:
		_ds_come(pp)

# дерётся ли герой: рядом враг, который его заметил
func _ds_fight(pp: Vector3) -> bool:
	return enemies.any(func(e: Dictionary) -> bool:
		return bool(e["aggro"]) and float(e["hp"]) > 0.0 and is_instance_valid(e["node"]) and (e["node"] as Node3D).global_position.distance_to(pp) < 20.0)

# днём к герою никто не идёт: ночь, дом, костёр, транспорт, другой биом
func _ds_calm(pp: Vector3) -> bool:
	var d := _dsd()
	if not d.enabled or _is_night() or driving or riding or sitting or timed.has("invis") or (CFG.test_on and CFG.god_unseen) or lab_still:
		return true
	if _indoors(pp) or _in_firelight(pp) or not _mobs_at(_cell_of(pp)).has(d.who):
		return true
	return _ds_safe(pp, d.from_safe) or _wev_quiet()

# рядом ли приют, свой дом или палатка
func _ds_safe(p: Vector3, r: float) -> bool:
	return _ds_havens().any(func(h: Vector3) -> bool: return Vector2(p.x - h.x, p.z - h.z).length() < r)

func _ds_havens() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s: Dictionary in shelters:
		out.append(_cc(s["cell"]))
	for b: Dictionary in _dom_all:
		if _dom_shelter(b):
			out.append(b["o"])
	if not tent_at.is_empty():
		out.append(_tent_pos())
	return out

# сколько их осталось; отставшие и застрявшие исчезают, но не на глазах
func _ds_sweep(pp: Vector3, calm: bool) -> int:
	var n := 0
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if not e.has("stroll") or not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0:
			continue
		var en: Node3D = e["node"]
		var p := en.global_position
		var far := Vector2(p.x - pp.x, p.z - pp.z).length()
		if e.has("nt"):   # ночью он уже тварь (12z_night_turn.gd): живёт по её правилам, пока не отстанет
			if far > _dsd().forget and not (cam != null and cam.is_position_in_frustum(p + Vector3(0, 0.5, 0))):
				if is_same(lock_e, e):
					_lock_clear()
				en.queue_free()
				enemies.remove_at(i)
				continue
			n += 1
			continue
		if calm:
			e["aggro"] = bool(e["aggro"]) and far < 8.0 and not _indoors(pp) and not _ds_safe(pp, 8.0)
			if not _ds_rest:
				e["home"] = p
		var seen := cam != null and cam.is_position_in_frustum(p + Vector3(0, 0.5, 0))
		e["st_t"] = float(e.get("st_t", 0.0)) + 0.5
		if float(e["st_t"]) >= 5.0:   # пять секунд ни на шаг не ближе: упёрся
			e["st_t"] = 0.0
			e["stuck"] = not bool(e["aggro"]) and p.distance_to(e.get("st_p", Vector3.INF)) < 1.5
			e["st_p"] = p
		if far > _dsd().forget or not seen and far > 12.0 and (calm or bool(e.get("stuck", false))):
			if is_same(lock_e, e):
				_lock_clear()
			en.queue_free()
			enemies.remove_at(i)
			continue
		n += 1
	return n

# место сбоку: идёт герой — впереди наискосок (иначе он уйдёт раньше), стоит — ровно слева или справа
func _ds_spot(pp: Vector3) -> Vector3:
	var d := _dsd()
	var v := Vector3(player.velocity.x, 0, player.velocity.z)
	var go := v.length() > 1.0
	var fw := v.normalized() if go else _look_flat()
	for t in 48:
		var a := deg_to_rad(randf_range(20.0, 48.0) if go else randf_range(60.0, 115.0)) * _ds_side
		if t % 4 == 3:
			a = -a   # с этой стороны никак: пусть с другой
		var p := pp + fw.rotated(Vector3.UP, a) * randf_range(d.dist.x * (1.0 if t < 24 else 0.65), maxf(d.dist.x, d.dist.y))   # на холмах — и поближе
		if cam != null and cam.is_position_in_frustum(p + Vector3(0, 0.6, 0)):
			if t < 8 or t >= 24:
				continue
			p = pp + (p - pp).normalized() * maxf(d.dist.x, d.dist.y)   # на виду — только издалека, из травы
		var c := _cell_of(p)
		if not _inb(c.x, c.y) or not _reach(c) or surf_props.has(c) or not _mobs_at(c).has(d.who) or _in_firelight(p, 2.0) or _ds_safe(p, 12.0) or _village_near(c, 12.0):
			continue
		p.y = _surf_h(p)
		if _ds_way(p, pp):
			return p
	return Vector3.INF

# пройдёт ли он до героя прямо: без обрывов, воды, стен и камней
func _ds_way(a: Vector3, b: Vector3) -> bool:
	var n := maxi(1, int(a.distance_to(b) / (CELL * 0.5)))
	var was := _cell_of(a)
	for i in n:
		var p := a.lerp(b, float(i) / float(n))
		var c := _cell_of(p)
		if not _inb(c.x, c.y) or surf_props.has(c) or pool_map[_idx(c.x, c.y)] == 1 or not _free_at_h(p, 0.45, was, DS_CLIMB, 4.6):
			return false
		was = c
	return true

func _ds_come(pp: Vector3) -> Dictionary:
	var d := _dsd()
	var p := _ds_spot(pp)
	if p == Vector3.INF:
		return {}
	var keep_fl := floor_level
	floor_level = mini(_land_level(_cell_of(p)), _wild_cap(p))
	var e := _spawn_enemy(p, d.who)
	floor_level = keep_fl
	if e.is_empty():
		return {}
	_ds_side = -_ds_side
	e["stroll"] = true
	e["pace"] = 1.0
	e["speed"] = d.speed
	e["sight"] = minf(float(e["sight"]), 8.0)   # замечает уже рядом, до того прыгает наперерез
	e["climb"] = maxf(float(e["climb"]), DS_CLIMB)
	e["hp"] = float(e["hp"]) * d.hp_k
	e["max_hp"] = e["hp"]
	e["dmg"] = float(e["dmg"]) * d.dmg_k
	e["aggr"] = float(e["aggr"]) * d.often
	e["heavy_k"] = 0.0   # без тяжёлых красных ударов
	if not d.split and String(e["on_death"]) == "split":
		e["on_death"] = "none"
	var en: Node3D = e["node"]
	en.scale = Vector3.ONE * d.size * 0.1   # вырастает из травы
	en.create_tween().tween_property(en, "scale", Vector3.ONE * d.size, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	return e

# застрял углом у высокой ступеньки: протискивается, а не сидит там вечно
func _emove(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	var np := super(e, pos, mv)
	if e.has("stroll") and np == pos and mv.length_squared() > 0.00001:
		np = _slide(pos, _night_step(e, pos, mv), 0.05, _e_climb(e), 4.6)
		if _in_rock(np, float(e["rad"]) * 0.8) and float(e.get("rock_go", 0.0)) < _t and not _in_rock(pos, float(e["rad"]) * 0.8):
			return pos
	return np

# к приюту, своему дому и палатке не подходят. Огонь и деревни — в 12b3_night.gd
func _night_step(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	mv = super(e, pos, mv)
	var len := Vector2(mv.x, mv.z).length()
	if not e.has("stroll") or len < 0.00001:
		return mv
	for h: Vector3 in _ds_havens():
		if absf(h.x - pos.x) < 14.0 and absf(h.z - pos.z) < 14.0:
			mv = _keep_out(e, pos, mv, len, h, 9.0)
	return mv

func _ds_reread() -> void:
	if not OS.has_feature("editor") or not FileAccess.file_exists(DS_FILE):
		return
	var md := FileWatch.md5(DS_FILE)
	if _ds_md != "" and md != _ds_md:
		_ds_d = Game.reread(DS_FILE) as DaySlimesDef
		_ds_t = minf(_ds_t, 2.0)
	_ds_md = md
