@tool
class_name WonderStriders
extends WonderDef
## Сапоги водомерки: на бегу держит вода.

@export_group("Числа")
@export_range(0.0, 30.0, 0.5) var cost := 7.0                ## сколько сил в секунду уходит на бег по воде (всего 100)
@export_range(0.5, 2.0, 0.05) var speed := 1.1               ## во сколько раз быстрее обычного бега
@export var jump := true                                     ## с воды можно прыгнуть

func power() -> String:
	return "striders"
