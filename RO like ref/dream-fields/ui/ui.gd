extends Control

@onready var class_and_level_label: Label = $ClassAndLevelLabel
var player: Node3D = null


func _ready() -> void:
	# Безопасно находим игрока
	player = get_tree().get_first_node_in_group("player")
	
	if is_instance_valid(player) and player.get("stats"):
		# Подключаемся к сигналу левелапа
		if not player.stats.level_up.is_connected(_on_player_level_up):
			player.stats.level_up.connect(_on_player_level_up)
		
		# Задаем начальный текст
		_update_level_text(player.stats.level)


# Вызывается ТОЛЬКО при поднятии уровня
func _on_player_level_up(new_level: int, _earned_points: int) -> void:
	_update_level_text(new_level)

func _update_level_text(level_val: int) -> void:
	if class_and_level_label:
		class_and_level_label.text = "Traveler, level " + str(level_val)
