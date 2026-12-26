@tool
extends EnemyBrain
## Каменный рыцарь: пока на него смотришь — статуя. Отвернулась — идёт. Замахнулся — уже не остановишь взглядом.
## Поворачивает и показывает статую scripts/dungeon/12r_keep.gd: она не должна шевелиться на глазах.

@export_range(0.3, 3.0, 0.05) var rush := 1.15         ## во сколько раз быстрее обычного идёт за спиной
@export_range(5.0, 80.0, 1.0) var gaze_dist := 45.0    ## дальше этого взгляд не держит, м

func on_spawn(me: EnemyHandle) -> void:
	me.set_leash(90.0)

func think(me: EnemyHandle, delta: float) -> bool:
	var seen := me.distance_to_hero() < gaze_dist and me.hero_looks() and me.sees_hero()
	me.memory["seen"] = seen
	if seen:
		return true
	if me.distance_to_hero() < 1.9:
		me.attack()
	else:
		me.walk_to_hero(delta, rush)
	return true
