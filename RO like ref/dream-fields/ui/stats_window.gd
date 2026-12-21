extends Control
class_name AttributesWindow

@export var available_points: int = 10

# Подтвержденные значения статов (id ресурса: уровень)
var confirmed_attributes: Dictionary = {
	"str": 0,
	"agi": 0,
	"vit": 0,
	"int": 0,
	"dex": 0,
	"luk": 0
}

# Временные изменения до нажатия Accept
var temp_allocations: Dictionary = {}

@onready var points_label: Label = $PointsLabel
@onready var slots_container = $VBoxContainer
var player: Node3D = null


func _ready() -> void:
	_init_player_reference()
	_init_slots()
	_refresh_all_slots()
	_apply_attributes_to_player()


func _init_player_reference() -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	
	if is_instance_valid(player) and player.get("stats"):
		if not player.stats.level_up.is_connected(_on_player_level_up):
			player.stats.level_up.connect(_on_player_level_up)


# Обработчик левелапа игрока
func _on_player_level_up(_new_level: int, earned_points: int) -> void:
	available_points += earned_points
	_refresh_all_slots()


# Инициализация всех StatSlotUI в VBoxContainer
func _init_slots() -> void:
	for slot in slots_container.get_children():
		if slot is StatSlotUI and slot.skill_data:
			var current_lvl = confirmed_attributes.get(slot.skill_data.id, 0)
			slot.setup(current_lvl)
			
			if not slot.level_changed.is_connected(_on_slot_level_changed):
				slot.level_changed.connect(_on_slot_level_changed)


func _get_temp_points_left() -> int:
	var spent = 0
	for attr_id in temp_allocations:
		var slot_temp = temp_allocations[attr_id]
		var slot_conf = confirmed_attributes.get(attr_id, 0)
		spent += (slot_temp - slot_conf)
	return available_points - spent


func _refresh_all_slots() -> void:
	var points_left = _get_temp_points_left()
	if points_label:
		points_label.text = "Ability Points: " + str(points_left)
	
	for slot in slots_container.get_children():
		if slot is StatSlotUI:
			slot.update_ui(points_left)


func _on_slot_level_changed(skill_data: SkillData, new_temp_level: int) -> void:
	temp_allocations[skill_data.id] = new_temp_level
	_refresh_all_slots()


# Нажатие на кнопку Accept
func _on_accept_button_pressed() -> void:
	available_points = _get_temp_points_left()
	
	for attr_id in temp_allocations:
		confirmed_attributes[attr_id] = temp_allocations[attr_id]
		
	for slot in slots_container.get_children():
		if slot is StatSlotUI:
			slot.confirm_changes()
			
	temp_allocations.clear()
	_refresh_all_slots()
	_apply_attributes_to_player()


# Пересчет и передача статов в PlayerStats
func _apply_attributes_to_player() -> void:
	_init_player_reference()
	if is_instance_valid(player) and player.get("stats"):
		var attr_db: Array = []
		for slot in slots_container.get_children():
			if slot is StatSlotUI and slot.skill_data:
				attr_db.append(slot.skill_data)
		
		player.stats.recalculate_stats(confirmed_attributes, attr_db)


# Нажатие на кнопку Close
func _on_close_button_pressed() -> void:
	temp_allocations.clear()
	for slot in slots_container.get_children():
		if slot is StatSlotUI and slot.skill_data:
			slot.temp_level = confirmed_attributes.get(slot.skill_data.id, 0)
			
	_refresh_all_slots()
	hide()


func _on_stats_btn_pressed():
	visible = !visible
	$"../SkillTree".visible = false
	pass # Replace with function body.
