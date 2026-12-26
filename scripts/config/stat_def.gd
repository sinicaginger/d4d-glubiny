class_name StatDef
extends Resource
## Характеристика героя (окно «Развитие», K): что даёт ОДНО вложенное очко.

@export var id := "str"
@export var name := "Сила"
@export_multiline var desc := ""          ## подпись в окне; пусто — соберётся из прибавок
@export var dmg := 0.0                    ## урон, доля (0.03 — +3%)
@export var hp := 0.0                     ## здоровье
@export var crit := 0.0                   ## шанс крита, доля
@export var speed := 0.0                  ## скорость бега, доля
@export var stamina_regen := 0.0          ## восстановление выносливости, доля от обычного
@export var mana := 0.0
@export var armor := 0.0
