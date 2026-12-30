@tool
class_name GuideDef
extends Resource
## ПОДСКАЗКИ НА ЭКРАНЕ (config/guide.tres). Две части, обе справа под картой, где раньше были задачи:
## тихая строка «чем стоит заняться» (по порядку, из config/guide_steps) и подсказки к случаю, которые всплывают и гаснут (config/guide_tips).
## Правится и при запущенной игре. Код — scripts/dungeon/13e_guide.gd.

@export var enabled := true                               ## строка «чем стоит заняться». Она прячется, пока в том же месте есть задания или посылки
@export var tips := true                                  ## подсказки к случаю: вечереет, холодно, рядом дикое существо…

@export_group("Когда всплывают подсказки")
@export_range(2.0, 30.0, 0.5) var show_time := 9.0        ## сколько держится одна подсказка, с
@export_range(0.0, 300.0, 5.0) var pause := 40.0          ## тишина между двумя разными подсказками, с
@export_range(0.0, 120.0, 1.0) var first := 15.0          ## после входа в мир первые секунды без подсказок
@export var quiet_in_fight := true                        ## пока рядом злой враг, новые подсказки ждут

@export_group("Вид")
@export_range(10, 32) var size := 18                      ## размер букв, пикс.
@export_range(160.0, 600.0, 10.0) var width := 390.0      ## ширина строки, пикс.
@export var color := Color(1.0, 0.97, 0.9, 1.0)           ## чем заняться
@export var note_color := Color(0.93, 0.91, 0.86, 0.95)    ## вторая строка: из чего и где
@export var tip_color := Color(1.0, 0.88, 0.58, 1.0)      ## всплывающая подсказка

@export_group("Слова")
@export var need := "{what} {have} из {need}"             ## сколько уже собрано: «полено 1 из 2»
