@tool
class_name WonderBell
extends WonderDef
## Колокольчик: на время сбегаются все, с кем дружишь, а не только команда.

@export_group("Числа")
@export_range(0.5, 30.0, 0.5) var minutes := 5.0             ## сколько минут гости остаются
@export_range(2, 12, 1) var most := 12                       ## сколько друзей сразу, вместе с командой

func power() -> String:
	return "bell"
