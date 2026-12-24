@tool
extends EnemyBrain
## «Слепой»: не видит, только слышит. Бег слышит издалека, шаг — вблизи, кто крадётся или стоит — почти нет.
## Затаись — и он тебя потеряет: пройдёт к месту, где слышал последний звук, и будет рыскать там.

@export_range(0.0, 1.0, 0.05) var quiet := 0.25        ## тише этого — «не слышно» (стоишь 0, крадёшься ~0.2, шаг ~0.6, бег 1.2)
@export_range(0.5, 15.0, 0.5) var lose := 1.8          ## столько секунд тишины — потерял
@export_range(0.5, 5.0, 0.1) var feel := 1.7           ## ближе этого находит и на ощупь, м

func on_spawn(me: EnemyHandle) -> void:
	me.hunt_by_sound()

func think(me: EnemyHandle, delta: float) -> bool:
	var m := me.memory
	if me.hero_noise() > quiet or me.distance_to_hero() < feel:
		m["silence"] = 0.0
		m["last"] = me.hero_position()
		return false   # слышит — обычная погоня
	m["silence"] = float(m.get("silence", 0.0)) + delta
	if float(m["silence"]) >= lose:
		m["silence"] = 0.0
		me.lose_hero()
		me.say("…", Color(0.8, 0.8, 0.9))
		return true
	me.move_to(m.get("last", me.position()), delta, 0.45)
	return true
