extends PanelContainer
class_name SkillSlotUI

signal level_changed(skill_data: SkillData, new_temp_level: int)

# Ресурс назначается прямо в инспекторе для каждого слота!
@export var skill_data: SkillData

@onready var icon_rect: TextureRect = $SkillSlot/SkillIcon
@onready var name_label: Label = $SkillSlot/VBoxContainer/SkillName
@onready var level_label: Label = $SkillSlot/LevelHBox/LevelLabel
@onready var btn_down: TextureButton = $SkillSlot/BtnDown
@onready var btn_up: TextureButton = $SkillSlot/BtnUp

var confirmed_level: int = 0
var temp_level: int = 0

func _ready() -> void:
	# Автоматически подключаем кнопки
	if btn_up and not btn_up.pressed.is_connected(_on_btn_up_pressed):
		btn_up.pressed.connect(_on_btn_up_pressed)
	if btn_down and not btn_down.pressed.is_connected(_on_btn_down_pressed):
		btn_down.pressed.connect(_on_btn_down_pressed)

func setup(current_lvl: int) -> void:
	confirmed_level = current_lvl
	temp_level = current_lvl
	
	if skill_data:
		if icon_rect:
			icon_rect.texture = skill_data.icon
		if name_label:
			name_label.text = skill_data.skill_name

func update_ui(available_points: int) -> void:
	if not skill_data:
		return
		
	level_label.text = str(temp_level) + "/" + str(skill_data.max_level)
	
	if temp_level > confirmed_level:
		level_label.modulate = Color.YELLOW
	else:
		level_label.modulate = Color.WHITE
	
	btn_down.visible = temp_level > confirmed_level
	btn_up.visible = (temp_level < skill_data.max_level) and (available_points > 0)

func _on_btn_up_pressed() -> void:
	if temp_level < skill_data.max_level:
		temp_level += 1
		level_changed.emit(skill_data, temp_level)

func _on_btn_down_pressed() -> void:
	if temp_level > confirmed_level:
		temp_level -= 1
		level_changed.emit(skill_data, temp_level)

func confirm_changes() -> void:
	confirmed_level = temp_level

# Добавь эти функции в конец своего SkillSlotUI.gd

func _get_drag_data(_at_position: Vector2) -> Variant:
	if confirmed_level <= 0 or skill_data == null:
		return null # Перетаскивать можно только изученные скиллы!

	# Создаем превью иконки при перетаскивании
	var preview_texture = TextureRect.new()
	preview_texture.texture = skill_data.icon
	preview_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_texture.custom_minimum_size = Vector2(40, 40)

	var preview = Control.new()
	preview.add_child(preview_texture)
	preview_texture.position = -Vector2(20, 20)
	set_drag_preview(preview)

	return skill_data # Передаем сам ресурс скилла
