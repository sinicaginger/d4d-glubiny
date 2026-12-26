@tool
class_name WonderSprings
extends WonderDef
## Лунные рессоры: машина и мотоцикл прыгают.

@export_group("Числа")
@export_range(0.5, 10.0, 0.1) var car_up := 2.6              ## высота прыжка машины, м
@export_range(0.5, 10.0, 0.1) var moto_up := 2.8             ## высота прыжка мотоцикла, м
@export_range(0.05, 0.6, 0.01) var tap := 0.25               ## дольше этого пробел — ручной тормоз, а не прыжок, с
@export_range(0.0, 5.0, 0.1) var rest := 0.8                 ## отдых между прыжками, с

func power() -> String:
	return "springs"
