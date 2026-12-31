@tool
class_name ScrapKindDef
extends Resource
## КАКОЙ БЫВАЕТ ХЛАМ: как выглядит, сколько ударов держит и что внутри. Файлы — в res://config/scrap/ (берутся все). Общее — config/scrap.tres.
## Что внутри — id: деталь из config/litter (07_doska, 09_truba…), материал из config/materials (copper, wood…) или еда из config/recipes (kola, shokoladka…).

@export var enabled := true                                  ## есть в мире
@export var title := "Ржавая бочка"
@export_enum("Бочка", "Ящики", "Холодильник", "Телевизор", "Стиральная машина", "Автомат с едой", "Машина") var shape := 0   ## как выглядит
@export var colors := PackedColorArray([Color(0.3, 0.42, 0.42)])   ## окраска, у каждой вещи — одна из этих
@export_range(0.0, 1.0, 0.05) var rusty := 0.45              ## сколько ржавчины
@export_range(0.0, 5.0, 0.1) var often := 1.0                ## как часто попадается, по сравнению с другими
@export var main := false                                    ## большая: стоит в середине места, по одной
@export_range(1, 30) var hits := 3                           ## сколько ударов обычным оружием

@export_group("Что внутри")
@export var drop_1 := ""                                     ## id
@export var count_1 := Vector2i(1, 2)                        ## сколько, от и до
@export_range(0.0, 1.0, 0.05) var chance_1 := 1.0            ## с каким шансом
@export var drop_2 := ""
@export var count_2 := Vector2i(1, 1)
@export_range(0.0, 1.0, 0.05) var chance_2 := 0.5
@export var drop_3 := ""
@export var count_3 := Vector2i(1, 1)
@export_range(0.0, 1.0, 0.05) var chance_3 := 0.5
@export var drop_4 := ""
@export var count_4 := Vector2i(1, 1)
@export_range(0.0, 1.0, 0.05) var chance_4 := 0.3
@export var gold := Vector2i(0, 0)                           ## монеты, от и до
@export_range(0.0, 1.0, 0.01) var thing := 0.05              ## шанс на готовую вещь, как из простого сундука
@export_range(0.0, 1.0, 0.05) var part := 0.0                ## шанс на деталь для вышки (config/materials/tower_part.tres): днём их собирают, ночью ими отключают вышки

func drops() -> Array:   # [id, сколько, шанс]
	var out := []
	for i in range(1, 5):
		if String(get("drop_%d" % i)) != "":
			out.append([String(get("drop_%d" % i)), get("count_%d" % i), get("chance_%d" % i)])
	return out
