@tool
class_name CastleDef
extends Resource
## ЗАМОК ИЛИ БАШНЯ из серого кирпича. Файлы — в res://config/castles/ (берутся все). Нужен ещё один — продублируй файл или увеличь count.
## Общее для всех (где стоят, вид камня) — config/castles.tres. Поправила при запущенной игре — замки перестроятся на месте.

@export var enabled := true                                 ## выкл — таких в мире нет
@export var title := "Замок"                                ## название на карте и наверху экрана
@export var more_titles: Array[String] = []                 ## названия следующих таких же, по порядку; кончились — берётся первое
@export_enum("Большой замок", "Малый замок", "Одинокая башня") var plan := 0   ## что строится
@export_range(0, 10) var count := 1                         ## сколько таких на обычной карте (на большой — больше)

@export_group("Где стоит")
@export_range(0.0, 1.0, 0.05) var high := 0.7               ## 0 — где ровнее, 1 — на самом высоком месте, какое найдётся
@export var biomes: Array[String] = []                      ## только в этих биомах (id файла из config/surface_biomes); пусто — в любых

@export_group("Форма")
@export var shape_seed := 1                                 ## другое число — другие выбоины, башни и плющ
@export_range(0.6, 1.8, 0.05) var tall := 1.0               ## во сколько раз выше башни
@export_range(0.0, 1.0, 0.05) var ruin := 0.35              ## сколько разрушено: 0 — целый, 1 — одни стены
@export var roofs := true                                   ## острые крыши на башнях; выкл — только зубцы

@export_group("Цвет")
@export var stone := Color(0.74, 0.75, 0.78)                   ## оттенок кирпича (белый — как нарисован)
@export var roof := Color(0.72, 0.76, 0.86)                    ## оттенок сланца на крышах
@export var cloth := Color(0.34, 0.12, 0.14)                ## знамёна
@export var sign_color := Color(0.72, 0.68, 0.58)           ## меч, вышитый на знамёнах

@export_group("Что ещё")
@export var banners := true                                 ## выцветшие знамёна
@export var statues := true                                 ## каменные рыцари у ворот
@export_range(0, 20) var swords := 7                        ## мечи, воткнутые в землю
@export_range(0.0, 1.0, 0.05) var ivy := 0.5                ## плющ на стенах
@export_range(0.0, 1.0, 0.05) var lit := 0.5                ## в скольких окнах вечером горит свет
