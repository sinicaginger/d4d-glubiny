@tool
class_name ChapelDef
extends Resource
## СТАРЫЙ ХРАМ: один на весь мир, с колокольней и витражами, рядом статуя ангела и надгробия. Просто красивое место: ни заданий, ни наград.
## Внутрь можно зайти: там скамьи, свечи и цветной свет из окон. Файл — res://config/chapel.tres. Правки действуют сразу.
## Сами рисунки на стёклах — sprites/chapel/glass.png, их можно перерисовать.

@export var enabled := true                                  ## храм есть в мире

@export_group("Где стоит")
@export_range(40.0, 900.0, 10.0) var from_home := 110.0      ## не ближе к началу пути и к деревне, м. Встаёт на ближайшем ровном месте своей земли
@export var biome := "amber"                                 ## на какой земле: id биома из config/surface_biomes (amber — осенний Янтарный лес). Пусто — на любой. Нет такой земли в мире — нет и храма
@export var on_map := true                                   ## виден на карте
@export var title := "Храм Тихого Света"                     ## название на карте

@export_group("Вид")
@export var wall := Color(0.74, 0.72, 0.74)                  ## камень стен
@export var trim := Color(0.86, 0.83, 0.80)                  ## резной камень: углы, рамы, шпили
@export var roof := Color(0.30, 0.36, 0.52)                  ## черепица
@export_range(0.0, 1.0, 0.05) var far_seen := 0.8            ## насколько проступает сквозь дальнюю дымку
@export_range(0.0, 3.0, 0.05) var stained := 1.0             ## яркость цветных пятен от окон на полу и стенах
@export_range(0.0, 3.0, 0.05) var beams := 0.8               ## яркость лучей в воздухе (0 — без них)
@export_range(0.0, 3.0, 0.05) var candles := 1.0             ## свет свечей внутри
@export_range(0.0, 2.0, 0.05) var night_glow := 1.0          ## как сильно окна светятся ночью

@export_group("Рядом")
@export var statue := true                                   ## статуя ангела у входа (гладкая, камень — из config/angel.tres)
@export_range(1.5, 8.0, 0.1) var statue_height := 3.6        ## её рост вместе с крыльями, м
@export var graves := true                                   ## старые надгробия
@export_range(1, 18) var graves_count := 14                  ## сколько их
@export_range(0.5, 2.0, 0.05) var graves_size := 1.35        ## размер
