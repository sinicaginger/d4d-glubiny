@tool
class_name GladeDef
extends Resource
## КАКАЯ БЫВАЕТ ПОЛЯНА: кто на ней живёт и кто хозяин. Файлы — в res://config/glades/ (берутся все).
## Нужна ещё одна — продублируй файл и поменяй список. Сколько полян и где они — res://config/glades.tres.

@export var enabled := true
@export var title := "Поляна"                             ## название: на карте и когда входишь
@export_range(0.0, 10.0, 0.1) var often := 1.0            ## как часто встречается (0 — никогда)
## в каких биомах: id из config/surface_biomes. Пусто — во всех обычных (кроме пустыни, снегов и берега: им нужен свой файл)
@export var biomes: Array[String] = []
@export_range(1, 200) var from_level := 1                 ## только там, где земля не слабее этого уровня: сильные монстры — подальше от дома
@export_range(0, 200) var to_level := 0                   ## и не сильнее этого (0 — без предела)

@export_group("Стаи")
@export var mobs: Array[String] = ["slime"]               ## кто живёт: id из config/enemies (повтор = чаще). Каждая стая — кто-то один, стаи разные
@export var groups := Vector2i(3, 5)                      ## стай на поляне: от и до
@export var group_size := Vector2i(2, 3)                  ## врагов в стае: от и до
@export_range(0.0, 1.0, 0.05) var elite := 0.15           ## доля стай с элитным во главе

@export_group("Хозяин")
@export var boss := ""                                    ## id врага из config/enemies (пусто — без босса)
@export var boss_title := ""                              ## имя над головой
@export_range(1.0, 5.0, 0.1) var boss_scale := 2.6        ## во сколько раз крупнее обычного
@export_range(1.0, 40.0, 0.5) var boss_hp := 7.0          ## множитель здоровья
@export_range(0.5, 5.0, 0.1) var boss_dmg := 1.4          ## множитель урона
@export_range(1.0, 50.0, 0.5) var boss_xp := 8.0          ## опыта больше, чем за обычного такого врага, во столько раз
@export_range(1.0, 50.0, 0.5) var boss_gold := 8.0        ## и золота
