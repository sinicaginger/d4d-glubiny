@tool
class_name LocationDef
extends Resource
## Место, куда можно отправиться из таверны: данж, лес, пещеры...

@export var id := "crypt"
@export var title := "Забытая крипта"
@export_multiline var description := ""
@export var biome := "crypt"                     ## биом ПОДЗЕМЕЛЬЯ: id файла из config/biomes
@export_range(1, 20) var floors := 3             ## этажей (если levels пуст); на последнем — босс
@export_range(0, 10) var tier := 0               ## сложность: враги как на этаже 1 + tier*2
@export var requires: Array[String] = []         ## откроется после прохождения любой из этих локаций (пусто — открыта)
## Свои уровни по порядку этажей: сцены из levels/ (сделанные в Godot) или .txt из игрового редактора.
## Если список не пуст — этажей столько, сколько уровней.
@export_file("*.tscn", "*.txt") var levels: Array[String] = []

func to_dict() -> Dictionary:
	return {"id": id, "name": title, "biome": biome, "floors": floors, "tier": tier, "levels": levels.duplicate(),
		"desc": description}
