extends Resource
class_name ItemData

@export var item_name : String = "New Item"
@export var item_sprite : Texture2D
@export var description : String = "Item description."

enum ItemType {
	HP_RECOVERY,
	SP_RECOVERY,
	WEAPON,
	ARMOR,
	MATERIAL
}

@export var item_type : ItemType = ItemType.HP_RECOVERY
@export var heal_amount : float = 20.0
@export var sp_restore_amount : float = 0.0

@export var is_stack : bool = true
@export var stack_amount : int = 64

		
# дабл клик по итему в хотбаре
# if ItemType == EATABLE:
	#player.stats.heal(heal_amount?)
#
#
