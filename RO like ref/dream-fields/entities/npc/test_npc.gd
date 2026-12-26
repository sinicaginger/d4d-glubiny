# npc.gd
extends StaticBody3D

@export var quest: QuestData
@export var talk_distance: float = 2.0

@onready var quest_window = get_tree().get_first_node_in_group("quest_window")

func open_quest_window():
	if quest_window and quest:
		quest_window.open_quest_window(quest)

func talk():
	open_quest_window()
