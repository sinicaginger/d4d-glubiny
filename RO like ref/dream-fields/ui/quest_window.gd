extends Control

# quest text preloads
@onready var quest_name = $QuestName
@onready var quest_text = $QuestText
@onready var accept_button = $AcceptButton
@onready var decline_button = $DeclineButton

# needed item / reward visuals
@onready var needed_item_control = $NeededItem
@onready var needed_item_image = $NeededItem/ItemImage
@onready var item_name = $NeededItem/ItemName
@onready var item_amount = $NeededItem/Amount

@onready var reward_control = $Reward
@onready var reward_item_image = $Reward/ItemImage
@onready var reward_item_name = $Reward/ItemName
@onready var reward_item_amount = $Reward/Amount
@onready var money = $Reward/Money

var current_quest: QuestData = null

func _ready():
	visible = false

func open_quest_window(quest: QuestData):
	if quest == null:
		push_warning("open_quest_window(): quest == null — проверь @export var quest у NPC")
		return

	current_quest = quest
	visible = true

	# --- ПРОВЕРКА ЦЕПОЧКИ КВЕСТОВ ---
	while QuestManager.is_quest_completed(current_quest.id):
		if current_quest.next_quest != null:
			current_quest = current_quest.next_quest
		else:
			# Цепочка закончилась, сдали всё!
			quest_name.text = current_quest.quest_name
			quest_text.text = "I have no available quests for you right now."
			accept_button.visible = false
			hide_details() # Прячем требования/награды в пасхальном экране
			return

	quest_name.text = current_quest.quest_name
	display_quest_details(current_quest)

	# Квест НЕ ВЗЯТ
	if not QuestManager.is_quest_active(current_quest.id):
		quest_text.text = current_quest.quest_text
		accept_button.text = "Принять"
		accept_button.visible = true
	# Квест ВЗЯТ
	else:
		if QuestManager.has_enough_items(current_quest):
			quest_text.text = current_quest.completed_text
			accept_button.text = "Завершить"
			accept_button.visible = true
		else:
			quest_text.text = current_quest.in_progress_text
			accept_button.visible = false

# Заполнение визуалов предметов и денег из ресурса
func display_quest_details(quest: QuestData):
	# 1. Требуемый предмет (берётся первый предмет из needed_items)
	if quest.needed_items and not quest.needed_items.is_empty():
		var req_item = quest.needed_items.keys()[0]
		var req_amount = quest.needed_items[req_item]
		
		needed_item_control.visible = true
		item_name.text = req_item.item_name if "item_name" in req_item else req_item.resource_path.get_file()
		item_amount.text = "x" + str(req_amount)
		if "item_sprite" in req_item and req_item.item_sprite:
			needed_item_image.texture = req_item.item_sprite
	else:
		needed_item_control.visible = false

	# 2. Награда предметом (берётся первый предмет из item_reward)
	if quest.item_reward and not quest.item_reward.is_empty():
		var rew_item = quest.item_reward.keys()[0]
		var rew_amount = quest.item_reward[rew_item]
		
		reward_control.visible = true
		reward_item_name.text = rew_item.item_name if "item_name" in rew_item else rew_item.resource_path.get_file()
		reward_item_amount.text = "x" + str(rew_amount)
		if "item_sprite" in rew_item and rew_item.item_sprite:
			reward_item_image.texture = rew_item.item_sprite
	else:
		reward_control.visible = false

	# 3. Награда деньгами
	if quest.money_reward > 0:
		money.visible = true
		money.text = str(quest.money_reward) + " Gold"
	else:
		money.visible = false

func hide_details():
	needed_item_control.visible = false
	reward_control.visible = false
	money.visible = false

func close_window():
	visible = false
	current_quest = null

func _on_accept_button_pressed():
	if current_quest:
		if not QuestManager.is_quest_active(current_quest.id):
			QuestManager.accept_quest(current_quest)
		else:
			QuestManager.complete_quest(current_quest)

	close_window()

func _on_decline_button_pressed():
	close_window()

## quest_window.gd
#extends Control
#
## quest text preloads
#@onready var quest_name = $QuestName
#@onready var quest_text = $QuestText
#@onready var accept_button = $AcceptButton
#@onready var decline_button = $DeclineButton
#
## needed item / reward visuals
#@onready var needed_item_control = $NeededItem
#@onready var needed_item_image = $NeededItem/ItemImage
#@onready var item_name = $NeededItem/ItemName
#@onready var item_amount = $NeededItem/Amount
#
#@onready var reward_control = $Reward
#@onready var reward_item_image = $Reward/ItemImage
#@onready var reward_item_name = $Reward/ItemName
#@onready var reward_item_amount = $Reward/Amount
#@onready var money = $Reward/Money
#
#var current_quest: QuestData = null
#
#func _ready():
	#visible = false
#
#func open_quest_window(quest: QuestData):
	#if quest == null:
		#push_warning("open_quest_window(): quest == null — проверь @export var quest у NPC")
		#return
#
	#current_quest = quest
	#visible = true
#
	## --- ПРОВЕРКА ЦЕПОЧКИ КВЕСТОВ ---
	#while QuestManager.is_quest_completed(current_quest.id):
		#if current_quest.next_quest != null:
			#current_quest = current_quest.next_quest
		#else:
			## Цепочка закончилась, сдали всё!
			#quest_name.text = current_quest.quest_name
			#quest_text.text = "THANKS 4 YR HELP BUD, CYA LATER ALLIGATOR"
			#accept_button.visible = false
			#return
#
	#quest_name.text = current_quest.quest_name
#
	## Квест НЕ ВЗЯТ
	#if not QuestManager.is_quest_active(current_quest.id):
		#quest_text.text = current_quest.quest_text
		#accept_button.text = "Принять"
		#accept_button.visible = true
	## Квест ВЗЯТ
	#else:
		#if QuestManager.has_enough_items(current_quest):
			#quest_text.text = current_quest.completed_text
			#accept_button.text = "Завершить"
			#accept_button.visible = true
		#else:
			#quest_text.text = current_quest.in_progress_text
			#accept_button.visible = false
#
#func close_window():
	#visible = false
	#current_quest = null
#
#func _on_accept_button_pressed():
	#if current_quest:
		#if not QuestManager.is_quest_active(current_quest.id):
			#QuestManager.accept_quest(current_quest)
		#else:
			#QuestManager.complete_quest(current_quest)
#
	#close_window()
#
#func _on_decline_button_pressed():
	#close_window()
