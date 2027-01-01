@tool
class_name CaveLookDef
extends Resource
## ПЕЩЕРЫ: КАМЕРА (config/cave_look.tres). Меняется сразу.

@export_group("Камера")
@export var cam_inside := true                              ## камера не выходит за стены, потолок и пол пещеры
@export_range(0.1, 1.0, 0.05) var cam_gap := 0.3            ## сколько держать до камня, м
