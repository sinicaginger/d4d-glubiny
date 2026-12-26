class_name EnemyHandle
extends RefCounted
## Враг глазами скрипта-«мозга» (EnemyBrain). Все расстояния в метрах, клетка = 2 м.

var _d: Node            # подземелье
var _e: Dictionary      # данные врага

func _init(dungeon: Node, data: Dictionary) -> void:
	_d = dungeon
	_e = data

## своя память врага: клади сюда что угодно (таймеры, счётчики), у каждого врага своя
var memory: Dictionary:
	get:
		if not _e.has("mem"):
			_e["mem"] = {}
		return _e["mem"]

## id врага (как в EnemyDef)
func kind() -> String:
	return String(_e["kind"])

func position() -> Vector3:
	return (_e["node"] as Node3D).global_position

## где герой (точка у ног)
func hero_position() -> Vector3:
	return (_d.player as Node3D).global_position - Vector3(0, 0.9, 0)

## расстояние до героя по горизонтали
func distance_to_hero() -> float:
	var p := position()
	var h := hero_position()
	return Vector2(p.x - h.x, p.z - h.z).length()

## видит ли героя (нет стены между ними)
func sees_hero() -> bool:
	return _d._los(position() + Vector3(0, 0.8, 0), _d.player.global_position)

func hp() -> float:
	return float(_e["hp"])

func max_hp() -> float:
	return float(_e["max_hp"])

## доля здоровья: 1 — целый, 0.25 — четверть
func hp_ratio() -> float:
	return float(_e["hp"]) / maxf(0.01, float(_e["max_hp"]))

## можно ли бить или стрелять (перезарядка кончилась)
func ready_to_attack() -> bool:
	return float(_e["cd"]) <= 0.0

## идти к герою. speed — множитель скорости из EnemyDef (1 — обычная)
func move_toward_hero(delta: float, speed := 1.0) -> void:
	move_to(hero_position(), delta, speed)

## убегать от героя
func move_away_from_hero(delta: float, speed := 1.0) -> void:
	var p := position()
	move_to(p + (p - hero_position()), delta, speed)

## обходить героя по кругу (side: 1 — по часовой, -1 — против)
func circle_hero(delta: float, side := 1.0, speed := 1.0) -> void:
	var p := position()
	var to := hero_position() - p
	to.y = 0.0
	move_to(p + to.normalized().rotated(Vector3.UP, PI * 0.5 * signf(side)) * 2.0, delta, speed)

## идти к точке (обходит стены, если знает путь к герою)
func move_to(point: Vector3, delta: float, speed := 1.0) -> void:
	var en: Node3D = _e["node"]
	var p := en.global_position
	var mv := point - p
	mv.y = 0.0
	if mv.length() < 0.05:
		return
	p = _d._emove(_e, p, mv.normalized() * float(_e["speed"]) * speed * delta)
	en.global_position = Vector3(p.x, en.global_position.y, p.z)
	_e["face"] = mv.normalized()

## начать удар как обычно: замах (windup из EnemyDef), потом удар ближнего боя или выстрел — как в «Поведении»
func attack() -> void:
	if float(_e["cd"]) > 0.0:
		return
	_e["state"] = "windup"
	_e["tt"] = float(_e["windup"])

## выстрелить сразу (снаряды из группы «Выстрел»)
func shoot() -> void:
	var p := position()
	var to: Vector3 = _d.player.global_position - p
	to.y = 0.0
	_d._enemy_shoot(_e, p, to.normalized(), to.length())

## телепорт к герою, но не ближе near метров
func blink_to_hero(near := 2.5) -> void:
	_d._blink(_e, near)

## призвать врагов (id из config/enemies), не больше 4 призванных на этаже
func summon(enemy_id: String, count := 1) -> void:
	_d._summon(position(), enemy_id, count)

## кольцо снарядов вокруг себя
func ring(count := 8, speed := 7.0) -> void:
	_d._ring(position(), count, speed, float(_e["dmg"]) * 0.6, (_e["shot"] as Dictionary).get("color", Color(0.9, 0.5, 1.0)))

## подлечиться
func heal(amount: float) -> void:
	_e["hp"] = minf(float(_e["max_hp"]), float(_e["hp"]) + amount)

## прыжок-отскок в сторону от героя
func dash_away(power := 6.0) -> void:
	var p := position()
	var away := p - hero_position()
	away.y = 0.0
	_e["vel"] = away.normalized() * power

## короткая надпись над врагом
func say(text: String, color := Color(1, 1, 1)) -> void:
	_d._popup(position() + Vector3(0, float(_e.get("h", 1.0)) + 0.4, 0), text, color)

# ───── ДЛЯ НОЧНЫХ МОНСТРОВ (scripts/enemy_brains/night_*.gd), но годится всем ─────

## попал ли в кадр камеры (герой его «видит»)
func on_screen() -> bool:
	var c: Camera3D = _d.cam
	var h := float(_e.get("h", 1.5))
	return c != null and (c.is_position_in_frustum(position() + Vector3(0, h * 0.85, 0)) or c.is_position_in_frustum(position() + Vector3(0, h * 0.4, 0)))

## герой смотрит на врага: тот в кадре и впереди героя (со спины не в счёт, даже если его видит камера)
func hero_looks() -> bool:
	if not on_screen():
		return false
	var c: Camera3D = _d.cam
	var f := -c.global_transform.basis.z
	var to := position() - hero_position()
	return f.x * to.x + f.z * to.z > 0.0

## идти к герою в обход скал и обрывов
func walk_to_hero(delta: float, speed := 1.0) -> void:
	var p := position()
	var a := p
	move_toward_hero(delta, speed)
	if position().distance_to(a) < float(_e["speed"]) * speed * delta * 0.3:
		var pd: Vector3 = _d._path_dir(p)
		if pd != Vector3.ZERO:
			move_to(p + pd * 2.0, delta, speed)

## застрял за скалой — незаметно встать за спиной героя в dist метрах
func slip_behind(dist: float) -> bool:
	return _d._beast_slip(_e, dist)

## сколько шума от героя: 0 — стоит, ~0.6 — идёт, 1.2 — бежит, 2 — едет на машине
func hero_noise() -> float:
	return _d._hero_noise()

## не видит героя, а слышит: дальше sight (EnemyDef) — по шуму
func hunt_by_sound() -> void:
	_e["ears"] = true

## забыть героя и рыскать там, где стоит
func lose_hero() -> void:
	_e["aggro"] = false
	_e["token"] = false
	_e["think"] = 1.0
	_e["home"] = position()
	_e["wander_t"] = 0.0

## бросает погоню дальше стольких метров (обычно — game_config aggro_leash)
func set_leash(meters: float) -> void:
	_e["leash"] = meters

## исчезнуть в темноте (без добычи)
func vanish() -> void:
	_e["gone"] = true

## под землёй: не видно и не ранить
func set_under(on: bool) -> void:
	_e["under"] = on
	_d._beast_show(_e, not on)

## врыт в землю на долю роста (0 — стоит как обычно): видно только макушку
func sink(share: float) -> void:
	_e["sunk"] = share * float(_e.get("h", 1.0))
	if is_instance_valid(_e.get("m3d")):   # издалека лапы не двигаются, а врыт он всё равно
		(_e["m3d"] as Node3D).position.y = -float(_e["sunk"])
		for ch in (_e["m3d_h"] as Node3D).get_children():   # огоньки глаз висели бы над снегом
			if ch.has_meta("eye"):
				(ch as Node3D).visible = share <= 0.0

## оглушить на столько секунд
func stun(sec: float) -> void:
	_e["stun"] = maxf(float(_e["stun"]), sec)

func is_under() -> bool:
	return bool(_e.get("under", false))

## не выходить из биома, где появился
func keep_biome() -> void:
	_e["keep_biome"] = true

## комки земли из-под ног
func puff(color: Color, count := 4, power := 2.0) -> void:
	_d._burst(position() + Vector3(0, 0.15, 0), color, count, power)

## ударить сразу, без замаха (k — множитель урона)
func bite(k := 1.0) -> void:
	_d.last_hit_by = String(_e["name"])
	_d._hurt_player(float(_e["dmg"]) * k, position(), _e)

## отнять у героя тепло; возвращает, сколько осталось (0–100)
func chill_hero(amount: float) -> float:
	return _d._chill_hero(amount)

## у каждого врага своя сторона: чтобы двое кружили в разные
func id_side() -> bool:
	return float(_e.get("slot", 1.0)) > 0.0

# ───── ДЛЯ ВОДЯНЫХ (scripts/enemy_brains/keep_mire.gd) ─────

## стоит ли эта точка в воде
func wet(p: Vector3) -> bool:
	return _d._in_water(_d._cell_of(p))

## плыть к точке, не выходя на берег (и под водой, и на виду)
func swim_to(point: Vector3, delta: float, speed := 1.0) -> void:
	var was: Variant = _e.get("under", false)
	_e["under"] = false
	var p := position()
	var mv := point - p
	mv.y = 0.0
	if mv.length() > 0.05:
		mv = mv.normalized() * float(_e["speed"]) * speed * delta
		_e["face"] = mv.normalized()
		for v: Vector3 in [mv, Vector3(mv.x, 0, 0), Vector3(0, 0, mv.z)]:
			if v != Vector3.ZERO and wet(p + v * 6.0) and _d._emove(_e, p, v) != p:
				var q: Vector3 = _d._emove(_e, p, v)
				(_e["node"] as Node3D).global_position = Vector3(q.x, p.y, q.z)
				break
	_e["under"] = was

## круги на воде над тем, кто под водой
func ripple() -> void:
	_d._kp_ripple(position())
