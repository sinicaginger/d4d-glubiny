#extends TextureProgressBar
#
#@onready var player = get_tree().get_first_node_in_group("player")
#
#func _physics_process(_delta):
	#max_value = player.stats.max_health
	#value = player.stats.health

extends TextureProgressBar

@onready var player = get_tree().get_first_node_in_group("player")
@onready var hp_amount_label = $"../HPAmountLabel"
var smooth_value: float = 0.0
var smooth_speed: float = 8.0

func _ready():
	if player:
		max_value = player.stats.max_health
		smooth_value = player.stats.health
		value = smooth_value

func _physics_process(delta):
	if !player:
		return	
	max_value = player.stats.max_health

	smooth_value = lerp(
		smooth_value,
		player.stats.health,
		smooth_speed * delta
	)

	value = smooth_value
	
	#hp_amount_label.text = str(player.stats.max_health)
	hp_amount_label.text = str(int(player.stats.health)) + " / " + str(int(player.stats.max_health))
