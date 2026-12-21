extends Camera3D

@onready var player = get_tree().get_first_node_in_group("player")
@onready var cam_pivot = get_tree().get_first_node_in_group("cam_pivot")

func _physics_process(_delta):
	return
	global_position.x = player.global_position.x
	global_position.z = player.global_position.z
	rotation.y = cam_pivot.rotation.y
	
