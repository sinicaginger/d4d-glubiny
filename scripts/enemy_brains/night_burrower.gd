@tool
extends EnemyBrain
## «Под землёй»: идёт под песком — видно только, как вспухает земля. Рядом с героем вырывается наверх,
## бьёт и зарывается снова. Под землёй его не ранить. Со своей земли (биома) не уходит.

@export_range(1.0, 8.0, 0.1) var burst := 3.2          ## ближе этого вырывается, м
@export_range(0.1, 3.0, 0.05) var warn := 0.7          ## столько секунд земля дрожит перед этим — успей отскочить
@export_range(1.0, 20.0, 0.5) var above := 4.5         ## сколько секунд дерётся наверху
@export_range(0.5, 3.0, 0.05) var dig_speed := 1.25    ## скорость под землёй (× обычной)
@export var dust := Color(0.86, 0.74, 0.5)             ## цвет песка

func on_spawn(me: EnemyHandle) -> void:
	me.set_under(true)
	me.keep_biome()

func think(me: EnemyHandle, delta: float) -> bool:
	var m := me.memory
	if not me.is_under():
		m["up"] = float(m.get("up", above)) - delta
		if float(m["up"]) <= 0.0:
			me.puff(dust, 16, 3.5)
			me.set_under(true)
			return true
		return false
	m["dust"] = float(m.get("dust", 0.0)) - delta
	if float(m["dust"]) <= 0.0:
		m["dust"] = 0.12
		me.puff(dust, 3, 1.6)
	if me.distance_to_hero() < burst or float(m.get("warn", 0.0)) > 0.0:
		m["warn"] = float(m.get("warn", 0.0)) + delta
		if float(m["warn"]) >= warn:
			m["warn"] = 0.0
			m["up"] = above
			me.puff(dust, 30, 6.0)
			me.set_under(false)
			if me.distance_to_hero() < burst:
				me.bite(1.0)
		return true
	me.walk_to_hero(delta, dig_speed)
	return true
