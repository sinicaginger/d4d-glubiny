@tool
class_name GuideDef
extends Resource
## МЫСЛИ ГЕРОЯ (config/guide.tres): едва заметно, справа под картой, где раньше были задачи. Без советов и счётчиков:
## из чего и где взять, показывает меню на Tab. Дела по порядку — config/guide_steps, мысли к случаю — config/guide_tips.
## Правится и при запущенной игре. Код — scripts/dungeon/13e_guide.gd.

@export var enabled := true
@export var thoughts := true                              ## мысль героя: пара слов при входе и при перемене, через несколько секунд тает
@export var icon := false                                 ## значок: маленькая картинка без слов, гаснет, когда дело сделано
@export var tips := true                                  ## мысли и к случаю: вечереет, холодно, рядом дикое существо…

@export_group("Мысль героя")
@export_range(2.0, 30.0, 0.5) var show_time := 6.0        ## сколько держится, с
@export_range(0.0, 60.0, 0.5) var first := 4.0            ## через сколько секунд после входа первая
@export_range(0.0, 600.0, 5.0) var pause := 90.0          ## тишина между двумя мыслями, с
@export_range(0.0, 120.0, 1.0) var again := 15.0          ## о том же деле не чаще, чем раз в столько минут (0 — один раз за вход)
@export var quiet_in_fight := true                        ## пока рядом злой враг, герой ни о чём не думает
@export_range(10, 32) var size := 18                      ## размер букв, пикс.
@export_range(160.0, 600.0, 10.0) var width := 390.0      ## ширина строки, пикс.
@export var color := Color(1.0, 0.97, 0.9, 0.85)

@export_group("Значок")
@export_range(16.0, 96.0, 1.0) var icon_size := 56.0      ## сторона, пикс.
@export_range(0.05, 1.0, 0.05) var icon_alpha := 0.9      ## насколько он виден: 1 — совсем плотный
