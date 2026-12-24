@tool
extends EnemyBrain
## «Замирает под взглядом»: пока герой на него смотрит — стоит и смотрит. Отвернулась — идёт, и быстро.
## Ударила — на миг срывается с места, даже если смотришь.

@export_range(0.5, 4.0, 0.05) var rush := 1.5          ## во сколько раз быстрее обычного идёт, когда не смотришь
@export_range(5.0, 80.0, 1.0) var gaze_dist := 45.0    ## дальше этого взгляд не держит, м
@export_range(0.0, 5.0, 0.1) var unfreeze := 1.2       ## после удара не замирает столько секунд
@export_range(0.0, 60.0, 1.0) var patience := 14.0     ## смотришь не отрываясь столько секунд — уходит в темноту (0 — не уходит)
@export_range(0.0, 10.0, 0.5) var stuck := 2.0         ## столько секунд не может подойти (скала, обрыв) — окажется за спиной (0 — нет)
@export_range(1.0, 6.0, 0.1) var grab := 2.6           ## ближе этого взгляд уже не спасает, м

func on_spawn(me: EnemyHandle) -> void:
	me.set_leash(70.0)

func think(me: EnemyHandle, delta: float) -> bool:
	var m := me.memory
	m["free"] = maxf(0.0, float(m.get("free", 0.0)) - delta)
	var d := me.distance_to_hero()
	if d <= grab:
		return false   # дотянулся: дальше бьёт как обычный враг
	if float(m["free"]) <= 0.0 and d < gaze_dist and me.hero_looks():
		m["stare"] = float(m.get("stare", 0.0)) + delta
		if patience > 0.0 and float(m["stare"]) > patience and d > 8.0:
			me.vanish()
		return true
	m["stare"] = maxf(0.0, float(m.get("stare", 0.0)) - delta * 0.5)
	me.walk_to_hero(delta, rush)
	# раз в stuck секунд сверяемся, стал ли ближе
	m["check"] = float(m.get("check", 0.0)) + delta
	if stuck > 0.0 and float(m["check"]) >= stuck:
		m["check"] = 0.0
		if d > float(m.get("was", 999.0)) - 0.5 and d < 25.0:
			me.slip_behind(7.0)
		m["was"] = d
	return true

func on_hurt(me: EnemyHandle, _damage: float) -> void:
	me.memory["free"] = unfreeze
