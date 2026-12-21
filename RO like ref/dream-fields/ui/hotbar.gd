# hotbar.gd
extends HBoxContainer
var items: Array = [] # список

func setup_hotbar(item_list: Array):
	items = item_list
	for i in get_child_count():
		var slot_data = items[i]
		if slot_data != null:
			get_child(i).set_item(slot_data["item"], slot_data["amount"])
		else:
			get_child(i).set_item(null, 0)
		
func update_slot(index: int, item, amount):
	get_child(index).set_item(item, amount)
