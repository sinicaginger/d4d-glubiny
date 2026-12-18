@tool
class_name EnemyDef
extends Resource
## Враг. Цифры — на первом этаже; дальше они растут (см. difficulty в game_config).

@export var id := "rat"                          ## id, на который ссылаются биомы и уровни
@export var title := "Пещерная крыса"
@export var hp := 6.0
@export var damage := 3.0
@export var speed := 3.4                         ## м/с
@export var reach := 1.3                         ## дальность атаки (больше 5 — стреляет)
@export var windup := 0.4                        ## замах перед ударом, с
@export_range(0.0, 0.9, 0.05) var armor := 0.0   ## доля поглощённого урона
@export var xp := 3
@export var gold := 1

@export_group("Графика")
## Своя картинка врага (билборд). Пусто — нарисованный кодом спрайт.
@export var texture: Texture2D
@export_range(0.2, 6.0, 0.05) var height_m := 1.0   ## высота картинки в метрах (только для своей текстуры)
@export_range(0.0, 3.0, 0.05) var hover_m := 0.0    ## висит над полом (летающие)

func to_stats() -> Dictionary:
	var st := {"hp": hp, "dmg": damage, "speed": speed, "reach": reach, "windup": windup, "xp": xp, "gold": gold, "name": title}
	if armor > 0.0:
		st["arm"] = armor
	return st
