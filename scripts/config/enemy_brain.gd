@tool
class_name EnemyBrain
extends Resource
## СВОЁ ПОВЕДЕНИЕ ВРАГА НА GDSCRIPT.
## Встроенный ИИ (EnemyDef → «Поведение») умеет ходить, бить, стрелять, прыгать, разгоняться.
## Если нужно что-то своё, сделай скрипт-«мозг»:
##   1. FileSystem → scripts/enemy_brains → правый клик → New Script… → Inherits: EnemyBrain.
##   2. Переопредели нужные функции ниже (остальные можно не писать).
##   3. Открой врага (config/enemies/<id>.tres) → «Своё поведение» → brain → New <имя твоего скрипта>.
## Пример: scripts/enemy_brains/hit_and_run.gd (ударил — убежал — вернулся).
## Что умеет враг (me): смотри scripts/config/enemy_handle.gd — там каждая функция подписана.

## Враг появился на этаже.
func on_spawn(me: EnemyHandle) -> void:
	pass

## Вызывается каждый кадр, пока враг гонится за героем и ничего не делает сам (не замахивается, не прыгает).
## Верни true — ты сам решил, что делать в этот кадр, встроенный ИИ молчит.
## Верни false — дальше работает встроенный ИИ (ai из «Поведения»).
func think(me: EnemyHandle, delta: float) -> bool:
	return false

## Враг получил урон (damage — сколько, уже с бронёй).
func on_hurt(me: EnemyHandle, damage: float) -> void:
	pass

## Враг умер (до выпадения золота и взрывов из «Смерти»).
func on_death(me: EnemyHandle) -> void:
	pass
