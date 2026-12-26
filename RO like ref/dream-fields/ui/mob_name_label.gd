extends Control

@onready var label: Label = $Label

var _marker: Node3D
var _exclude_body: Node
var _camera: Camera3D

@export var show_always: bool = false
var _hovered: bool = false


func setup(marker: Node3D, exclude_body: Node, display_name: String) -> void:
	_marker = marker
	_exclude_body = exclude_body
	top_level = true

	if not is_node_ready():
		await ready

	label.text = display_name
	label.position = Vector2.ZERO
	
	var min_size = label.get_minimum_size()
	label.size = min_size
	size = min_size


func set_hovered(v: bool) -> void:
	_hovered = v


func _process(_delta):
	if not is_instance_valid(_marker):
		queue_free()
		return

	# Показываем имя ТОЛЬКО при наведении курсора
	if not show_always and not _hovered:
		hide()
		return

	if _camera == null or not is_instance_valid(_camera):
		var game_vp = get_tree().get_first_node_in_group("game_viewport")
		if game_vp and game_vp is SubViewport:
			_camera = game_vp.get_camera_3d()
		else:
			_camera = get_viewport().get_camera_3d()

		if _camera == null:
			hide()
			return

	var world_pos: Vector3 = _marker.global_position

	if _camera.is_position_behind(world_pos):
		hide()
		return

	if _is_blocked(world_pos):
		hide()
		return

	show()

	var screen_pos = _camera.unproject_position(world_pos)
	
	var game_vp = get_tree().get_first_node_in_group("game_viewport")
	if game_vp and game_vp.get_parent() is SubViewportContainer:
		var container = game_vp.get_parent() as SubViewportContainer
		screen_pos = container.global_position + (screen_pos * (container.size / Vector2(game_vp.size)))
	else:
		screen_pos = get_viewport().get_canvas_transform() * screen_pos

	global_position = screen_pos - size * 0.5


func _is_blocked(world_pos: Vector3) -> bool:
	var query = PhysicsRayQueryParameters3D.create(_camera.global_position, world_pos)
	query.collide_with_areas = false

	var excludes: Array[RID] = []
	if _exclude_body:
		if _exclude_body is CollisionObject3D:
			excludes.append(_exclude_body.get_rid())
		for child in _exclude_body.get_children():
			if child is CollisionObject3D:
				excludes.append(child.get_rid())

	query.exclude = excludes

	var result = _camera.get_world_3d().direct_space_state.intersect_ray(query)
	return result.size() > 0
