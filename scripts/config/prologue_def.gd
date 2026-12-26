@tool
class_name PrologueDef
extends Resource
## ТЁМНОЕ НАЧАЛО: короткая сцена перед самой первой встречей в поле — завод, ряд одинаковых силуэтов, номер на руке героя, чей-то крик.
## Файл — res://config/prologue.tres. Показывается один раз новому герою в новом мире; уже начатых миров не касается.
## Во время сцены Esc, пробел, Enter или E — пропустить.

@export var enabled := true                                   ## показывать. Без галочки игра сразу начинается в поле
@export_range(8.0, 25.0, 0.5) var seconds := 13.0             ## сколько длится вся сцена, с

@export_group("Что в кадре")
@export var number := "0417"                                  ## номер на руке героя: цифры и чёрточка, до 6 знаков
@export var shout := "Беги!"                                  ## что кричат
@export var skip_text := "Esc — пропустить"                   ## подсказка в углу (пусто — без неё, клавиши всё равно работают)
@export_range(3, 16) var row := 9                             ## сколько людей в каждом ряду
@export var suit := Color(0.36, 0.37, 0.38)                   ## роба: одна на всех
@export var light := Color(0.74, 0.79, 0.83)                  ## свет ламп
@export var haze := Color(0.24, 0.26, 0.28)                   ## дымка вдали
@export var alarm := Color(0.95, 0.12, 0.07)                  ## свет тревоги

# Свой крик или свой гул — файлами: sounds/sfx/prologue_shout.wav и sounds/ambient/prologue_hum.ogg
@export_group("Звук")
@export_range(0.0, 1.5, 0.05) var hum := 0.8                  ## громкость гула
@export_range(0.0, 1.5, 0.05) var alarm_volume := 0.6         ## громкость сирены
