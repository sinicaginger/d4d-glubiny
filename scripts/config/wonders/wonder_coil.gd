@tool
class_name WonderCoil
extends WonderDef
## Магнитная катушка: растения и мусор сами летят к герою.

@export_group("Числа")
@export_range(1.0, 15.0, 0.5) var reach := 5.0               ## с какого расстояния притягивает пешком, м
@export_range(1.0, 20.0, 0.5) var car_reach := 7.0           ## и на ходу из машины, м
@export var plants := true                                   ## травы, ягоды, грибы
@export var litter := true                                   ## мусор

func power() -> String:
	return "coil"
