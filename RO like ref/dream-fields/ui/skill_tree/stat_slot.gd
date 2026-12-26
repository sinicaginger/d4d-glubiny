extends Control
class_name StatSlotUI

signal level_changed(skill_data: SkillData, new_temp_level: int)

@export var skill_data: SkillData

@onready var name_label: Label = $NameLabel
@onready var level_label: Label = $LevelLabel
@onready var btn_minus: TextureButton = $BtnMinus
@onready var btn_plus: TextureButton = $BtnPlus

var confirmed_level: int = 0
var temp_level: int = 0


func setup(current_level: int) -> void:
	confirmed_level = current_level
	temp_level = current_level
	
	if skill_data and name_label:
		name_label.text = skill_data.skill_name
		
	# Принудительно обновляем UI текста и кнопок
	update_ui(10) # 10 для теста, чтобы проверить активна ли кнопка +


func update_ui(available_points: int) -> void:
	if not skill_data:
		return
		
	if level_label:
		level_label.text = str(temp_level) + "/" + str(skill_data.max_level)
		
	# Кнопка минус активна, если подняли временный уровень выше подтвержденного
	if btn_minus:
		btn_minus.disabled = (temp_level <= confirmed_level)
		
	# Кнопка плюс активна, если есть очки и не достигнут кап
	if btn_plus:
		btn_plus.disabled = (available_points <= 0 or temp_level >= skill_data.max_level)


func confirm_changes() -> void:
	confirmed_level = temp_level


func _on_btn_plus_pressed() -> void:
	temp_level += 1
	level_changed.emit(skill_data, temp_level)


func _on_btn_minus_pressed() -> void:
	if temp_level > confirmed_level:
		temp_level -= 1
		level_changed.emit(skill_data, temp_level)
