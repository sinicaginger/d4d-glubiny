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
