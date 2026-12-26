@tool
extends EnemyBrain
## Тинник: живёт под водой, на берег не выходит. Герой вошёл в воду — плывёт к нему, под водой его выдают круги;
## рядом выныривает и бьёт. Вышла из воды — уходит на дно.

@export_range(1.0, 6.0, 0.1) var rise := 2.6           ## ближе этого выныривает, м
@export_range(0.3, 3.0, 0.05) var swim := 0.9          ## скорость под водой, доля обычной

func on_spawn(me: EnemyHandle) -> void:
	me.set_under(true)
	me.set_leash(60.0)

func think(me: EnemyHandle, delta: float) -> bool:
	var m := me.memory
	var wet := me.wet(me.hero_position()) and me.hero_position().y < me.position().y + 2.0
	var d := me.distance_to_hero()
	if not wet or d > rise * 2.0:
		if not me.is_under():
			me.set_under(true)
			me.puff(Color(0.5, 0.7, 0.75), 10, 3.0)
	elif me.is_under() and d < rise:
		me.set_under(false)
		me.puff(Color(0.6, 0.8, 0.85), 18, 4.5)
		m["wait"] = 0.35
	m["wait"] = maxf(0.0, float(m.get("wait", 0.0)) - delta)
	if not wet:
		return true
	if d > 1.7:
		me.swim_to(me.hero_position(), delta, swim)
		m["puff"] = float(m.get("puff", 0.0)) - delta
		if me.is_under() and float(m["puff"]) <= 0.0:
			m["puff"] = 0.3
			me.ripple()
	elif not me.is_under() and float(m["wait"]) <= 0.0 and me.ready_to_attack():
		me.attack()
	return true
