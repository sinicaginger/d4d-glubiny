@tool
class_name LitterKindDef
extends Resource
## ВИД МУСОРА. Файлы — в config/litter (берутся все). Новый вид — дубль файла. Общие правила — config/litter.tres.

@export var enabled := true
@export var title := "Мятая банка"
@export_enum("Мятая банка", "Пластиковая бутылка", "Пакет", "Стаканчик", "Коробка от еды", "Пузырёк") var shape := 0   ## как выглядит
@export var colors := PackedColorArray([Color(0.78, 0.12, 0.1)])   ## окраска, у каждой вещи — одна из этих
@export var color2 := Color(0.93, 0.9, 0.82)               ## полоса на банке, этикетка, крышка
@export_range(0.0, 10.0, 0.1) var often := 1.0             ## как часто попадается, по сравнению с другими (0 — никогда)
@export var only_captured := false                         ## лежит только у захваченных мест
@export_range(0, 100) var gold := 1                        ## сколько золота дают, если сдать
@export_range(0.2, 5.0, 0.05) var size := 1.0              ## крупнее, мельче
@export_range(0.0, 5.0, 0.1) var glow := 0.0               ## светится (для пузырька)
@export var own_model: PackedScene                         ## своя модель (.glb или сцена), лежит на земле низом
