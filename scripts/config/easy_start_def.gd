@tool
class_name EasyStartDef
extends Resource
## ЛЁГКОЕ НАЧАЛО (config/easy_start.tres): вокруг места, где начинается игра, простые враги слабее и пеньков больше.
## Чем дальше от начала, тем всё обычнее. Код — scripts/dungeon/12z7_easy_start.gd. Супер-удары — отдельно: config/fight.tres → moves_small.

@export var enabled := true                                 ## рядом с началом игры простые враги слабее, а пеньков больше
@export_range(0.0, 1000.0, 10.0) var radius := 250.0        ## до скольких метров от начала это действует

@export_group("Кто слабее")
@export var who: Array[String] = ["slime", "stump", "ember"] ## id врагов из config/enemies. Хозяев полян и логов не касается
@export var level_one := true                               ## они здесь всегда первого уровня, какой бы ни была земля
@export_range(0.1, 2.0, 0.05) var hp_k := 0.7               ## здоровье, во сколько раз от обычного
@export_range(0.1, 2.0, 0.05) var dmg_k := 0.85             ## урон, во сколько раз от обычного
@export_range(0.1, 5.0, 0.1) var day_dmg_k := 2.0           ## и ещё во столько раз урон дневных слизней: сами по себе они бьют совсем слабо
@export var split := false                                  ## слизни делятся на двух маленьких

@export_group("Дерево")
@export var wood_count := Vector2i(2, 3)                    ## сколько поленьев падает здесь с пенька, от и до
@export_range(0, 40) var stumps := 10                       ## сколько лишних компаний пеньков рядом с началом. Меняется в новом мире и при новом входе в этот
@export var stump_pack := Vector2i(1, 2)                    ## сколько пеньков в такой компании, от и до
@export var stump_from := Vector2(30.0, 160.0)              ## на каком расстоянии от начала они стоят, м, от и до
@export_range(5.0, 60.0, 1.0) var stump_gap := 20.0         ## не ближе друг к другу и к другим врагам, м
