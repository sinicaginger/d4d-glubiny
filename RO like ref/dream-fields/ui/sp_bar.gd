extends TextureProgressBar

@onready var player = get_tree().get_first_node_in_group("player")
@onready var sp_amount_label = $"../SPAmountLabel"
var smooth_value: float = 0.0
var smooth_speed: float = 8.0

func _ready():
	if player:
		max_value = player.stats.max_sp
		smooth_value = player.stats.sp
		value = smooth_value

func _physics_process(delta):
	if !player:
		return
	max_value = player.stats.max_sp

	smooth_value = lerp(
		smooth_value,
		player.stats.sp,
		smooth_speed * delta
	)

	value = smooth_value
	
	sp_amount_label.text = str(int(player.stats.sp)) + " / " + str(int(player.stats.max_sp))
