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

@export_group("Поведение")
## как враг воюет:
## melee — подходит и бьёт; swarm — стайный, окружает и кусает с флангов; ranged — держит дистанцию, стрейфит;
## leaper — прыгает издалека; exploder — подкрадывается и взрывается; guard — щит спереди, бить сбоку/пинком;
## charger — разбег; caster — колдует и призывает; ambusher — прячется (мимик, лежит в засаде)
@export_enum("auto", "melee", "swarm", "ranged", "leaper", "exploder", "guard", "charger", "caster", "ambusher") var ai := "auto"
@export var flying := false                      ## летает: не боится пропастей и высот
@export_range(0.0, 10.0, 0.1) var climb := 0.65  ## на какую высоту запрыгивает (м). Пауки — 2.5
@export_range(0.0, 1.0, 0.05) var poise := 0.0   ## устойчивость: 1 — удары не сбивают замах
@export_range(0.5, 2.0, 0.05) var aggression := 1.0   ## как часто атакует (кулдаун делится на это)

@export_group("Встречи")
## «цена» врага в бюджете комнаты: крыса 1, скелет 2, лучник 3, огр 6. Чем больше, тем меньше врагов рядом с ним
@export_range(1, 12) var threat := 2
## стая: сколько особей приходит вместе (1–1 — одиночка). Стая стоит threat × число особей
@export var pack_size := Vector2i(1, 1)

@export_group("Сцена")
## Своя сцена врага (scenes/entities/enemies/<id>.tscn). Внутри нужен Sprite3D с именем Sprite
## и (необязательно) Shadow. Пусто — общая сцена scenes/entities/enemy.tscn.
@export var scene: PackedScene

@export_group("Графика")
## Своя картинка врага (билборд). Пусто — нарисованный кодом спрайт.
@export var texture: Texture2D
@export_range(0.2, 6.0, 0.05) var height_m := 1.0   ## высота картинки в метрах (только для своей текстуры)
@export_range(0.0, 3.0, 0.05) var hover_m := 0.0    ## висит над полом (летающие)

func to_stats() -> Dictionary:
	var st := {"hp": hp, "dmg": damage, "speed": speed, "reach": reach, "windup": windup, "xp": xp, "gold": gold, "name": title}
	if armor > 0.0:
		st["arm"] = armor
	st["ai"] = ai
	st["flying"] = flying
	st["climb"] = climb
	st["poise"] = poise
	st["aggr"] = aggression
	st["threat"] = threat
	return st
