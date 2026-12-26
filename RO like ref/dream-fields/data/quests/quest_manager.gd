# quest_manager.gd

extends Node

var active_quests: Dictionary = {}
var completed_quests: Dictionary = {}

func is_quest_active(quest_id: String) -> bool:
	return active_quests.has(quest_id)

func is_quest_completed(quest_id: String) -> bool:
	return completed_quests.has(quest_id)

func accept_quest(quest: QuestData):
	if not is_quest_active(quest.id) and not is_quest_completed(quest.id):
		active_quests[quest.id] = quest
		print("Квест принят: ", quest.quest_name)

# Проверка предметов
func has_enough_items(quest: QuestData) -> bool:
	# Если квест вообще не требует предметов — его можно сдать сразу
	if quest.needed_items.is_empty():
		return true

	var player = get_tree().get_first_node_in_group("player")
	if not player or not player.inventory:
		return false # Нет игрока или инвентаря = сдать НЕЛЬЗЯ

	var inv = player.inventory

	# Проверяем каждый предмет из словаря требований
	for item in quest.needed_items.keys():
		var required_amount = quest.needed_items[item]
		var player_amount = inv.get_item_count(item)
		
		# Если у игрока меньше предметов, чем нужно — отказ!
		if player_amount < required_amount:
			return false

	return true

# Сдача квеста
func complete_quest(quest: QuestData):
	if not is_quest_active(quest.id):
		return

	var player = get_tree().get_first_node_in_group("player")
	var inv = player.inventory if player else null

	# 1. Забираем нужные предметы
	if inv:
		for item in quest.needed_items.keys():
			var amount = quest.needed_items[item]
			inv.remove_item(item, amount)

	# 2. Выдаем награды
	if player:
		if quest.money_reward > 0 and "money" in player:
			player.money += quest.money_reward

		if inv and not quest.item_reward.is_empty():
			for reward_item in quest.item_reward.keys():
				var amount = quest.item_reward[reward_item]
				inv.add_item(reward_item, amount) # Передаем и предмет, и его количество разом

	# 3. Переводим в завершенные
	completed_quests[quest.id] = quest
	active_quests.erase(quest.id)
	print("Квест сдан: ", quest.quest_name)
