@tool
class_name WonderMushroom
extends WonderDef
## Прыгучий гриб: сажаешь его, куда смотришь, и он подбрасывает.

@export_group("Числа")
@export_range(2.0, 25.0, 0.5) var hero_up := 9.0             ## на сколько метров подбрасывает героя
@export_range(1.0, 15.0, 0.5) var car_up := 5.0              ## на сколько метров подбрасывает машину и мотоцикл
@export_range(1, 6, 1) var most := 2                         ## сколько грибов стоит сразу (лишний пропадает)
@export_range(2.0, 60.0, 1.0) var far := 30.0                ## как далеко можно бросить, м
@export_range(0.5, 3.0, 0.1) var size := 1.3                 ## радиус шляпки, м

func power() -> String:
	return "mushroom"
