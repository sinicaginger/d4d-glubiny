extends Resource
class_name QuestData

@export var id : String = "quest_01"
@export var quest_name : String = "New Quest"
@export_multiline() var quest_text : String = "Quest text"
@export_multiline() var quest_text_ru : String = "Quest text"
@export_multiline() var in_progress_text : String = "In progress text"
@export_multiline() var completed_text : String = "Compelted text"

@export var needed_items: Dictionary[ItemData, int] = {}
@export var item_reward: Dictionary[ItemData, int] = {}
@export var money_reward: int = 100

@export var next_quest: QuestData

enum Status { NOT_STARTED, ACTIVE, COMPLETED }
var status : Status = Status.NOT_STARTED
