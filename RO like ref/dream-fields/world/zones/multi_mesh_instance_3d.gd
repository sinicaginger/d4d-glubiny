extends MultiMeshInstance3D

@export var grass_mesh: Mesh
@export var instance_count: int = 5000
@export var field_size: float = 30.0
@export var grid_step: float = 2.0 # Порог шага для перерасчета крайних травинок

@onready var player = get_tree().get_first_node_in_group("player")

var last_update_pos: Vector3 = Vector3.ZERO

func _ready() -> void:
	# 1. Жестко сбрасываем позицию самой ноды в ноль,
	# чтобы локальные трансформы инстансов совпадали с мировыми
	global_position = Vector3.ZERO
	global_rotation = Vector3.ZERO
	
	# 2. Увеличиваем радиус отсечения кадра, чтобы Godot не прятал траву
	extra_cull_margin = 100.0

	if not grass_mesh:
		print("❌ ОШИБКА: Закинь меш травы в слот Grass Mesh в инспекторе!")
		return
		
	init_multimesh()
	
	if is_instance_valid(player):
		print("✅ Игрок найден, спавним траву вокруг:", player.global_position)
		last_update_pos = player.global_position
		rebuild_grass_grid(last_update_pos)
	else:
		print("⚠️ Игрок НЕ найден в группе 'player'! Спавним в (0,0,0)")
		rebuild_grass_grid(Vector3.ZERO)

func init_multimesh() -> void:
	var multimesh_res = MultiMesh.new()
	multimesh_res.transform_format = MultiMesh.TRANSFORM_3D
	multimesh_res.mesh = grass_mesh
	multimesh_res.instance_count = instance_count
	self.multimesh = multimesh_res

func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		return

	# Пересчитываем только при смещении игрока на grid_step
	if player.global_position.distance_to(last_update_pos) > grid_step:
		last_update_pos = player.global_position
		rebuild_grass_grid(last_update_pos)

func rebuild_grass_grid(center_pos: Vector3) -> void:
	var snap_x = snapped(center_pos.x, grid_step)
	var snap_z = snapped(center_pos.z, grid_step)
	
	for i in range(instance_count):
		# Фиксированный seed для индекса травинки в ковре
		var rng = RandomNumberGenerator.new()
		rng.seed = i
		
		var offset_x = rng.randf_range(-field_size / 2.0, field_size / 2.0)
		var offset_z = rng.randf_range(-field_size / 2.0, field_size / 2.0)
		
		var world_x = snap_x + offset_x
		var world_z = snap_z + offset_z
		
		# Уникальный seed для фиксированного поворота и размера на этой точке мира
		var point_seed = int(world_x * 73856093) ^ int(world_z * 19349663)
		var point_rng = RandomNumberGenerator.new()
		point_rng.seed = point_seed
		
		var rot_y = point_rng.randf_range(0.0, TAU)
		var scale_factor = point_rng.randf_range(0.8, 1.2)
		
		var basis = Basis().rotated(Vector3.UP, rot_y).scaled(Vector3(scale_factor, scale_factor, scale_factor))
		
		# Ставим на высоту Y игрока
		var world_pos = Vector3(world_x, center_pos.y, world_z)
		
		multimesh.set_instance_transform(i, Transform3D(basis, world_pos))
