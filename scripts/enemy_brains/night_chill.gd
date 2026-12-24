@tool
extends EnemyBrain
## «Стужа»: не бьёт сразу — кружит рядом и вытягивает тепло. Кончилось тепло — нападает.
## Спасают огонь, отвар и оружие: сама она слабая.

@export_range(2.0, 30.0, 0.5) var aura := 12.0         ## ближе этого вытягивает тепло, м
@export_range(0.0, 30.0, 0.5) var drain := 5.0         ## тепла в секунду (из 100)
@export_range(2.0, 15.0, 0.5) var keep := 6.0          ## на таком расстоянии кружит, м

func think(me: EnemyHandle, delta: float) -> bool:
	var d := me.distance_to_hero()
	var left := 100.0
	if d < aura and me.sees_hero():
		left = me.chill_hero(drain * delta)
	if left <= 1.0:
		return false   # замёрзла: теперь нападает
	if d > keep + 1.5:
		me.move_toward_hero(delta, 1.0)
	elif d < keep - 1.5:
		me.move_away_from_hero(delta, 0.8)
	else:
		me.circle_hero(delta, 1.0 if me.id_side() else -1.0, 0.7)
	return true
