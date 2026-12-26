@tool
class_name WonderFirefly
extends WonderDef
## Светлячок в банке: летит у плеча и тянется к ближайшему спрятанному.

@export_group("Числа")
@export_range(20.0, 300.0, 5.0) var reach := 110.0           ## за сколько метров чует
@export var chests := true                                   ## чует закрытые сундуки
@export var finds := true                                    ## чует находки и загадки
@export var secrets := true                                  ## чует хрупкие стены в пещерах и другие чудеса
@export_range(0.0, 3.0, 0.1) var light := 1.2                ## как ярко светит рядом с находкой

func power() -> String:
	return "firefly"
