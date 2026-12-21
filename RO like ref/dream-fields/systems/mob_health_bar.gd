extends Control

@onready var hp_bar: TextureProgressBar = $TextureProgressBar

var target_marker: Node3D
var _mob_body: Node3D
var camera: Camera3D
var _engaged: bool = false

@export var pixel_y_offset: float = 0.0

func setup(mob: Node3D, stats_ref: MobStats) -> void:
	_mob_body = mob

	if mob.has_node("HPBarMarker"):
		target_marker = mob.get_node("HPBarMarker")
	else:
		target_marker = mob

	top_level = true

	if not is_node_ready():
		await ready

	hp_bar.max_value = stats_ref.max_health
	hp_bar.value = stats_ref.health

	if stats_ref.has_signal("health_changed"):
		stats_ref.health_changed.connect(_on_health_changed)

func set_engaged(v: bool) -> void:
	_engaged = v

func _process(_delta: float) -> void:
	if not is_instance_valid(target_marker):
		queue_free()
		return

	var game_viewport = get_tree().get_first_node_in_group("game_viewport")
	if game_viewport and game_viewport is SubViewport:
		camera = game_viewport.get_camera_3d()
	else:
		camera = get_viewport().get_camera_3d()

	if camera == null or not is_instance_valid(camera):
		visible = false
		return

	if not _engaged:
		visible = false
		return

	var marker_3d_pos = target_marker.global_position

	if camera.is_position_behind(marker_3d_pos):
		visible = false
		return

	if _is_blocked(marker_3d_pos):
		visible = false
		return

	visible = true

	var screen_pos = camera.unproject_position(marker_3d_pos)
	
	# Коррекция координат под SubViewportContainer
	if game_viewport and game_viewport.get_parent() is SubViewportContainer:
		var container = game_viewport.get_parent() as SubViewportContainer
		screen_pos = container.global_position + (screen_pos * (container.size / Vector2(game_viewport.size)))

	screen_pos.y -= pixel_y_offset

	var my_size = size if size != Vector2.ZERO else custom_minimum_size
	if my_size == Vector2.ZERO:
		my_size = Vector2(80, 10)

	global_position = screen_pos - (my_size / 2.0)

func _is_blocked(world_pos: Vector3) -> bool:
	var query = PhysicsRayQueryParameters3D.create(camera.global_position, world_pos)
	query.collide_with_areas = false
	
	# Исключаем моба и все его дочерние хитбоксы/коллизии
	var excludes: Array[RID] = []
	if _mob_body:
		if _mob_body is CollisionObject3D:
			excludes.append(_mob_body.get_rid())
		for child in _mob_body.get_children():
			if child is CollisionObject3D:
				excludes.append(child.get_rid())
				
	query.exclude = excludes

	var result = camera.get_world_3d().direct_space_state.intersect_ray(query)
	return result.size() > 0

func _on_health_changed(new_hp: float) -> void:
	hp_bar.value = new_hp
	if new_hp <= 0:
		queue_free()
