@tool
class_name CropDef
extends Resource
## ЧТО РАСТЁТ НА ГРЯДКЕ (config/crops). Новое растение = копия файла. Общие правила — config/garden.tres.

@export var enabled := true                                 ## есть в игре
@export var seed := "seed_bilberry"                         ## что сажают: id из config/materials
@export var crop := "bilberry"                              ## что вырастает: id из config/materials, вид на грядке тоже его
@export_range(0.1, 120.0, 0.5) var minutes := 6.0           ## сколько минут растёт
@export var gives := Vector2i(5, 8)                         ## сколько собирают с грядки: от и до
@export_range(0.0, 1.0, 0.05) var seed_back := 1.0          ## шанс, что семена вернутся вместе с урожаем
@export_range(1, 6) var plants := 3                         ## сколько кустиков на грядке

@export_group("Дикий куст")
@export var wild := false                                   ## такой же растёт в мире сам: сколько и где — у материала (gather_count, gather_biomes)
@export_range(0.0, 1.0, 0.05) var wild_seed := 0.35         ## шанс найти семена, когда собираешь дикий куст
