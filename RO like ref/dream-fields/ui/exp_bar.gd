extends TextureProgressBar

@onready var player = get_tree().get_first_node_in_group("player")
@onready var exp_label = $"../ExpLabel"
@onready var lvl_label = $"../LevelLabel"

var smooth_value: float = 0.0
@export var smooth_speed: float = 8.0

func _ready():
	if player and player.stats:
		max_value = player.stats.exp_next
		smooth_value = player.stats.exp_amount
		value = smooth_value

func _physics_process(delta):
	if not player or not player.stats:
		return

	# Обновляем макс. значение под текущий уровень
	max_value = player.stats.exp_next

	# Плавная интерполяция текущего опыта
	smooth_value = lerp(smooth_value, float(player.stats.exp_amount), smooth_speed * delta)
	value = smooth_value

	# Текст выводим сразу актуальный (или int(smooth_value), если нужен плавный счетчик цифр)
	#exp_label.text = "Exp: " + str(roundi(player.stats.exp_amount)) + " / " + str(roundi(player.stats.exp_next))
	exp_label.text = str(roundi(player.stats.exp_amount)) + " / " + str(roundi(player.stats.exp_next))
	lvl_label.text = "" + str(player.stats.level)
