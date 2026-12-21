@tool
class_name MaterialDef
extends Resource
## МАТЕРИАЛ (ресурс): шкуры, травы, руда… Файлы — в res://config/materials/ (берутся все).
## Падает с врагов и/или лежит на земле надмира; задания «Принести» просят их в таверне.

@export var id := "herb"                                   ## латиницей, уникально
@export var title := "Трава"
@export_multiline var description := ""                    ## что это (видно в инвентаре)
@export var icon: Texture2D                                ## своя картинка 16×16 (пусто — встроенная иконка ниже)
@export_enum("clover", "mushroom", "gem", "horn", "skull", "heart", "eye", "orb", "coin", "book") var icon_name := "clover"
@export var tint := Color(1, 1, 1)                         ## окраска встроенной иконки (белый — как есть)
@export_range(1, 99) var stack := 20                       ## сколько помещается в одну ячейку
@export_range(0, 500) var value := 3                       ## цена, золото (за задание платят отдельно)

@export_group("С врагов")
@export var drop_from: Array[String] = []                  ## id врагов из config/enemies
@export_range(0.0, 1.0, 0.01) var drop_chance := 0.4       ## шанс выпасть с одного врага

@export_group("На земле (надмир)")
@export_range(0, 200) var gather_count := 0                ## сколько лежит по миру (0 — не лежит)
## в каких биомах (перетащи биомы из world.tres или земель); пусто — в любых
@export var gather_biomes: Array[SurfaceBiomeDef] = []
@export_range(0.0, 1.0, 0.01) var gather_from := 0.0       ## не ближе к дому, чем эта доля пути до края карты

@export_group("Задания")
@export var quests := true                                 ## можно просить в заданиях «Принести»
@export var quest_amount := Vector2i(3, 8)                 ## сколько просят
@export_range(0.5, 5.0, 0.1) var quest_reward := 1.0       ## награда за задание (× обычной)
