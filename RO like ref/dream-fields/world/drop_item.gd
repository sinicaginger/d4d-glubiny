# drop_item.gd
extends Node3D

@export var item : ItemData
@onready var sprite : Sprite3D = $Sprite3D
@onready var inv = get_tree().get_first_node_in_group("inv")

func _ready():
	sprite.texture = item.item_sprite

func take():
	inv.add_item(item, 1)
	queue_free()
