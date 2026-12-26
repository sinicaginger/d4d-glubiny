extends Node

# Хранит имя Node3D/Marker3D, у которого должен появиться игрок
var target_spawn_point: String = ""

# Основная функция перехода
func change_scene(scene_path: String, spawn_point_name: String = "") -> void:
	target_spawn_point = spawn_point_name
	get_tree().change_scene_to_file(scene_path)
