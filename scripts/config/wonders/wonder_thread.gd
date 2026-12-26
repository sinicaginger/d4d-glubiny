@tool
class_name WonderThread
extends WonderDef
## Красная нить: брошенное оружие возвращается в руку.

@export_group("Числа")
@export_range(10.0, 120.0, 1.0) var far := 45.0              ## дальше этого не улетает, м
@export_range(5.0, 80.0, 1.0) var speed := 30.0              ## как быстро возвращается, м/с
@export_range(0.0, 2.0, 0.05) var back_hit := 0.5            ## удар на обратном пути, доля от броска (0 — не бьёт)

func power() -> String:
	return "thread"
