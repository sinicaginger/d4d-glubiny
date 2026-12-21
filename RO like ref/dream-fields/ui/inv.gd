# inv.gd
extends Node

var hotbar = null
var hotbar_slots : int = 8
# Храним словари вместо чистых ссылок на итемы: { "item": ItemData, "amount": int }
var hotbar_items: Array = [null, null, null, null, null, null, null, null]
var test_item : ItemData = preload("res://data/items/test_item.tres")
var health_potion_item : ItemData = preload("res://data/items/health_potion_item.tres")

func _ready():
	hotbar = get_tree().get_first_node_in_group("hotbar")
	if hotbar:
		hotbar.call_deferred("setup_hotbar", hotbar_items)
#		call_deferred("add_item", test_item, 5)
#		call_deferred("add_item", health_potion_item, 2)

# Вызов предмета по индексу слота
func use_item(slot_index: int, player_stats: PlayerStats):
	var slot_data = hotbar_items[slot_index]
	if slot_data == null:
		return
		
	var item: ItemData = slot_data["item"]
	
	# Логика применения по типам
	match item.item_type:
		ItemData.ItemType.HP_RECOVERY:
			# Лечим только если здоровье не полное (опционально)
			if player_stats.health < player_stats.max_health:
				player_stats.heal(item.heal_amount)
				consume_item_at_slot(slot_index)
			
		ItemData.ItemType.SP_RECOVERY:
			# Лечим только если здоровье не полное (опционально)
			if player_stats.sp < player_stats.max_sp:
				player_stats.restore_sp(item.sp_restore_amount)
				consume_item_at_slot(slot_index)				
				
		ItemData.ItemType.WEAPON:
			print("Экипировано оружие:", item.item_name)
			
		ItemData.ItemType.ARMOR:
			print("Экипирована броня:", item.item_name)

# Вспомогательная функция траты 1 шт. из конкретного слота
func consume_item_at_slot(slot_index: int):
	var slot_data = hotbar_items[slot_index]
	if slot_data != null:
		slot_data["amount"] -= 1
		
		if slot_data["amount"] <= 0:
			hotbar_items[slot_index] = null
			hotbar.update_slot(slot_index, null, 0)
		else:
			hotbar.update_slot(slot_index, slot_data["item"], slot_data["amount"])

func add_item(item: ItemData, amount: int):
	# 1. Сначала пытаемся найти уже существующий стак, если предмет стакаемый
	if item.is_stack:
		for i in range(hotbar_items.size()):
			var slot_data = hotbar_items[i]
			if slot_data != null and slot_data["item"] == item:
				slot_data["amount"] += amount
				hotbar.update_slot(i, slot_data["item"], slot_data["amount"])
				return

	# 2. Если стака нет (или предмет не стакаемый), ищем первый свободный слот
	for i in range(hotbar_items.size()):
		if hotbar_items[i] == null:
			hotbar_items[i] = { "item": item, "amount": amount }
			hotbar.update_slot(i, item, amount)
			return

# Подсчет предметов в инвентаре/хотбаре
func get_item_count(target_item: ItemData) -> int:
	var count = 0
	for slot_data in hotbar_items:
		if slot_data != null and slot_data["item"] == target_item:
			count += slot_data["amount"]
	return count

# Удаление предметов из инвентаря при сдаче квеста
func remove_item(target_item: ItemData, amount: int):
	var remaining_to_remove = amount
	for i in range(hotbar_items.size()):
		var slot_data = hotbar_items[i]
		if slot_data != null and slot_data["item"] == target_item:
			if slot_data["amount"] > remaining_to_remove:
				slot_data["amount"] -= remaining_to_remove
				hotbar.update_slot(i, slot_data["item"], slot_data["amount"])
				break
			else:
				remaining_to_remove -= slot_data["amount"]
				hotbar_items[i] = null
				hotbar.update_slot(i, null, 0)
				
				if remaining_to_remove <= 0:
					break

# Обмен предметов между двумя слотами (или перемещение в пустой слот)
func swap_slots(from_index: int, to_index: int):
	var temp = hotbar_items[from_index]
	hotbar_items[from_index] = hotbar_items[to_index]
	hotbar_items[to_index] = temp

	# Обновляем оба слота в интерфейсе
	_refresh_slot_ui(from_index)
	_refresh_slot_ui(to_index)

# Вспомогательная функция обнуления / обновления UI слота
func _refresh_slot_ui(index: int):
	var slot_data = hotbar_items[index]
	if slot_data != null:
		hotbar.update_slot(index, slot_data["item"], slot_data["amount"])
	else:
		hotbar.update_slot(index, null, 0)
