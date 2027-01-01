@tool
class_name HomeDef
extends Resource
## СВОЙ ДОМ (config/home.tres). Вкладка «Дом» в окне «Крафт» и пункт в колесе: выбираешь, что построить, и ставишь перед собой.
## Что бывает и из чего — config/home_parts (файл на каждую постройку). Код — scripts/dungeon/12x_home.gd.

@export var enabled := true                                 ## строительство есть в игре. Выключить — дома исчезнут, но мир их помнит
@export var by_parts := true                                ## включено — дом складывают из частей: пол, стены, окна, двери, крыша. Выключено — ставят готовый домик и комнаты. Уже построенное остаётся в обоих случаях
@export var open_inside := true                             ## когда герой внутри, крыша и ближние к камере стены не рисуются: видно всю комнату
@export var title := "Дом"                                  ## как называется вкладка
@export_range(0.1, 3.0, 0.05) var cost := 1.0               ## множитель: сколько материалов уходит
@export_range(1, 20) var max_homes := 3                     ## сколько домов можно в одном мире
@export_range(1, 30) var max_rooms := 9                     ## сколько комнат в готовом доме
@export_range(1, 200) var max_tiles := 60                   ## сколько плит пола в доме из частей (плита 2 на 2 м)
@export_range(0.3, 4.0, 0.1) var slope := 2.6               ## на каком перепаде земли ещё можно строить, м. Разницу закрывает каменный фундамент
@export_range(0, 6) var seek := 3                           ## место не годится — подвинуть домик на ближайшее хорошее, не дальше стольких клеток (клетка 2 м)
@export_range(1, 60) var chest_slots := 24                  ## сколько ячеек в сундуке
@export var bed_wake := true                                ## после гибели просыпаться в своей кровати, если спал там последний раз
@export var roof_shelter := true                            ## укрытие — только под крышей: без неё в доме мёрзнешь, враги заходят, буря достаёт, в кровати не уснуть. Выключено — хватает и голого пола
@export_range(0.0, 10.0, 0.1) var enemy_dist := 9.0         ## ближе этого враг — не уснуть, м

@export_group("Зачем дом")
@export var craft_only := true                              ## оружие и доспехи из металла куют только дома (галочка at_home у рецепта)
@export var craft_text := "Куётся дома"
@export var heal_only := true                               ## друг, у которого кончилось HP, приходит в себя только дома: за ночь сразу, у стен понемногу
@export var heal_word := "отдохнёт дома"                    ## то же коротко, на полоске уставшего друга
@export var heal_text := "%s: совсем без сил. Дома станет легче"
## почему под картой появилась цель «Свой дом»
@export var goal_title := "Свой дом"
@export var why_sleep := "Дома спится крепче"
@export var why_friend := "Дома другу станет легче"
@export var why_metal := "Дома металл поддаётся"

@export_group("Вид")
@export_enum("Кубики", "Аниме") var look := 1               ## как выглядят дом и мебель: из кубиков или как рисованный фахверк с черепицей. Уже построенное переодевается сразу
@export var vines := true                                   ## плющ на стенах (только в аниме-виде)
@export var chimney := true                                 ## каменная труба на крыше (только в аниме-виде)
@export_range(2.4, 5.0, 0.1) var wall_height := 3.0         ## высота стен, м
@export_range(0.1, 1.0, 0.05) var roof_step := 0.35         ## насколько поднимается каждая ступенька крыши, м
@export var wall_color := Color(0.88, 0.79, 0.64)
@export var beam_color := Color(0.42, 0.27, 0.17)           ## балки и рамы
@export var roof_color := Color(0.67, 0.31, 0.24)
@export var floor_color := Color(0.6, 0.43, 0.27)
@export var stone_color := Color(0.56, 0.55, 0.56)          ## фундамент и крыльцо
@export var shutter_color := Color(0.33, 0.52, 0.5)         ## ставни и дверь
@export var flowers := true                                 ## ящики с цветами под окнами
@export var lamp_color := Color(1.0, 0.76, 0.45)
@export_range(0.0, 4.0, 0.05) var lamp_night := 1.3         ## свет фонаря ночью
@export_range(0.0, 4.0, 0.05) var lamp_day := 0.8          ## и днём
