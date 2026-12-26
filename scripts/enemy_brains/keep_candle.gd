@tool
extends EnemyBrain
## Свечник: пугливый. Подошла близко — убегает, загнали в угол — обжигает. Крадёшься — подпускает.

@export_range(1.0, 12.0, 0.5) var fear := 5.0          ## ближе этого убегает, м
@export_range(0.5, 4.0, 0.1) var corner := 1.6         ## ближе этого отбивается, м

func think(me: EnemyHandle, delta: float) -> bool:
	var d := me.distance_to_hero()
	if d < corner:
		if me.ready_to_attack():
			me.attack()
		return true
	if d < fear * (0.4 if me.hero_noise() < 0.3 else 1.0) and me.hp_ratio() > 0.5:
		me.move_away_from_hero(delta)
	elif d > fear * 2.2 and me.sees_hero():
		me.walk_to_hero(delta, 0.5)      # любопытный: держится неподалёку
	return true
