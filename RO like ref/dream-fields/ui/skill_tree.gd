extends Control
class_name SkillTree

@export var available_points: int = 10

var confirmed_skills: Dictionary = {
	"self_heal": 1
}

var temp_allocations: Dictionary = {}

@onready var points_label: Label = $SkillsPointsLabel
@onready var slots_container = $VBoxContainer
var player: Node3D = null


func _ready() -> void:
	_init_player_reference()
	_init_slots()
	_refresh_all_slots()
	_apply_skills_to_player()


func _init_player_reference() -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	
	if is_instance_valid(player) and player.get("stats"):
		if not player.stats.level_up.is_connected(_on_player_level_up):
			player.stats.level_up.connect(_on_player_level_up)


func _on_player_level_up(_new_level: int, earned_skill_points: int) -> void:
	available_points += earned_skill_points
	_refresh_all_slots()


func _init_slots() -> void:
	for slot in slots_container.get_children():
		if slot is SkillSlotUI and slot.skill_data:
			var current_lvl = confirmed_skills.get(slot.skill_data.id, 0)
			slot.setup(current_lvl)
			
			if not slot.level_changed.is_connected(_on_slot_level_changed):
				slot.level_changed.connect(_on_slot_level_changed)


func _get_temp_points_left() -> int:
	var spent = 0
	for skill_id in temp_allocations:
		var slot_temp = temp_allocations[skill_id]
		var slot_conf = confirmed_skills.get(skill_id, 0)
		spent += (slot_temp - slot_conf)
	return available_points - spent


func _refresh_all_slots() -> void:
	var points_left = _get_temp_points_left()
	if points_label:
		points_label.text = "Skills Points: " + str(points_left)
	
	for slot in slots_container.get_children():
		if slot is SkillSlotUI:
			slot.update_ui(points_left)


func _on_slot_level_changed(skill_data: SkillData, new_temp_level: int) -> void:
	temp_allocations[skill_data.id] = new_temp_level
	_refresh_all_slots()


func _on_accept_button_pressed() -> void:
	available_points = _get_temp_points_left()
	
	for skill_id in temp_allocations:
		confirmed_skills[skill_id] = temp_allocations[skill_id]
		
	for slot in slots_container.get_children():
		if slot is SkillSlotUI:
			slot.confirm_changes()
			
	temp_allocations.clear()
	_refresh_all_slots()
	_apply_skills_to_player()


func _apply_skills_to_player() -> void:
	_init_player_reference()
	if is_instance_valid(player) and player.get("stats"):
		var skill_db: Array = []
		for slot in slots_container.get_children():
			if slot is SkillSlotUI and slot.skill_data:
				skill_db.append(slot.skill_data)
		
		player.stats.recalculate_stats(confirmed_skills, skill_db)


func _on_close_button_pressed() -> void:
	temp_allocations.clear()
	for slot in slots_container.get_children():
		if slot is SkillSlotUI and slot.skill_data:
			slot.temp_level = confirmed_skills.get(slot.skill_data.id, 0)
			
	_refresh_all_slots()
	hide()


func _on_skill_tree_btn_pressed() -> void:
	visible = !visible
	$"../StatsWindow".visible = false
