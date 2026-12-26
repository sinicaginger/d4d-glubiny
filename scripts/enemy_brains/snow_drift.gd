@tool
extends EnemyBrain
## «Сугроб»: врыт в снег по макушку и ползёт к герою, будто просто сугроб. Вблизи вздыбливается и бьёт.
## Далеко от героя снова прячется. Пока он сугроб, его можно ударить первым: тогда он вылезет оглушённым.

@export_range(1.0, 8.0, 0.1) var burst := 2.9         ## ближе этого вздыбливается, м
@export_range(0.1, 2.0, 0.05) var warn := 0.45        ## столько секунд дрожит перед этим
@export_range(4.0, 30.0, 0.5) var hide_far := 9.0     ## дальше этого снова прячется, м
@export_range(0.2, 0.9, 0.05) var sunk := 0.62        ## на какую долю роста врыт
@export_range(0.1, 1.5, 0.05) var creep := 0.35       ## скорость под снегом (× обычной)
@export var dust := Color(0.93, 0.96, 1.0)            ## цвет снега

func on_spawn(me: EnemyHandle) -> void:
	me.memory["low"] = true
	me.sink(sunk)
	me.keep_biome()

func think(me: EnemyHandle, delta: float) -> bool:
	var m := me.memory
	if not bool(m.get("low", false)):
		if me.distance_to_hero() > hide_far and me.ready_to_attack():
			m["low"] = true
			me.puff(dust, 14, 2.5)
			me.sink(sunk)
			return true
		return false
	if me.distance_to_hero() > burst and float(m.get("warn", 0.0)) <= 0.0:
		# смотрят прямо на него — замирает
		if not me.hero_looks() or me.distance_to_hero() < burst + 1.5:
			me.walk_to_hero(delta, creep)
		return true
	m["warn"] = float(m.get("warn", 0.0)) + delta
	me.sink(sunk + sin(float(m["warn"]) * 60.0) * 0.03)
	if float(m["warn"]) >= warn:
		m["warn"] = 0.0
		_rise(me)
		if me.distance_to_hero() < burst:
			me.bite(1.0)
	return true

func on_hurt(me: EnemyHandle, _damage: float) -> void:
	if bool(me.memory.get("low", false)):
		_rise(me)
		me.stun(1.2)

func _rise(me: EnemyHandle) -> void:
	me.memory["low"] = false
	me.memory["warn"] = 0.0
	me.sink(0.0)
	me.puff(dust, 34, 6.0)
