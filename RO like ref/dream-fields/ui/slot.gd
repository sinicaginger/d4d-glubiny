# slot.gd
extends Panel

@onready var icon : TextureRect = $TextureRect
@onready var count_label : Label = $LabelCount

var item: ItemData

func set_item(item_data: ItemData, amount: int = 1):
	item = item_data
	
	if item == null:
		icon.texture = null
		count_label.text = ""
		return

	icon.texture = item.item_sprite

	if item.is_stack and amount > 1:
		count_label.text = str(amount)
	else:
		count_label.text = ""

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if event.double_click:
			_use_slot_item()

func _use_slot_item() -> void:
	if item == null:
		return
		
	var inv = get_tree().get_first_node_in_group("inv")
	var player = get_tree().get_first_node_in_group("player")
	
	if inv and player and "stats" in player and player.stats != null:
		inv.use_item(get_index(), player.stats)


# --- ЛОГИКА DRAG & DROP ---

# 1. Запуск перетягивания
func _get_drag_data(_at_position: Vector2):
	if item == null:
		return null # Пустой слот тянуть нельзя

	# Передаем словарь с инфой: какой слот тянем и какой предмет в нем
	var drag_data = {
		"from_index": get_index(),
		"item": item
	}

	# Создаем визуальное превью под курсором
	var preview_texture = TextureRect.new()
	preview_texture.texture = item.item_sprite
	preview_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_texture.custom_minimum_size = Vector2(40, 40)
	
	var preview = Control.new()
	preview.add_child(preview_texture)
	# Центрируем картинку относительно курсора
	preview_texture.position = -preview_texture.custom_minimum_size / 2.0
	
	set_drag_preview(preview)
	return drag_data

# 2. Проверка: можно ли бросить предмет сюда?
func _can_drop_data(_at_position: Vector2, data) -> bool:
	# Проверяем, что передается именно наш словарь драга
	return data is Dictionary and data.has("from_index")

# 3. Завершение перетягивания (Drop)
func _drop_data(_at_position: Vector2, data) -> void:
	var from_index : int = data["from_index"]
	var to_index : int = get_index()

	# Если сбросили в тот же самый слот — ничего не делаем
	if from_index == to_index:
		return

	# Вызываем обмен слотов в инвентаре
	var inv = get_tree().get_first_node_in_group("inv")
	if inv:
		inv.swap_slots(from_index, to_index)
