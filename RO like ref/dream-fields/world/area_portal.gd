extends Area3D

# Путь к сцене, в которую переходим (выбирается через инспектор)
@export_file("*.tscn") var target_scene: String
# Имя точки спавна на новой сцене (например: "SpawnPoint_DoorA")
@export var target_spawn_point: String = ""

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	# Проверяем, что в триггер вошел именно игрок (по группе или имени)
	if body.is_in_group("player"):
		if target_scene != "":
			SceneManager.change_scene(target_scene, target_spawn_point)
