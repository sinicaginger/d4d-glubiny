@tool
extends Camera3D

@onready var pivot = get_tree().get_first_node_in_group("cam_pivot")

@export var target_node: Node3D 

@export_group("Distance & FOV")
@export_range(1.0, 100.0) var min_distance: float = 8.0
@export_range(1.0, 100.0) var max_distance: float = 20.0:
	set(value):
		max_distance = value
		if not Engine.is_editor_hint():
			target_z = clamp(target_z, min_distance, max_distance)

@export_range(1.0, 170.0) var camera_fov: float = 50.0:
	set(value):
		camera_fov = value
		fov = camera_fov

@export_group("Rotation Limits (Deg)")
@export_range(-89.0, 89.0) var y_rot_down_deg: float = -70.0
@export_range(-89.0, 89.0) var y_rot_up_deg: float = -35.0

@export_group("Controls & Smooth")
@export var sens: float = 0.005
@export var scroll_speed: float = 1.0
@export var move_smooth_speed: float = 15.0
@export var rot_smooth_speed: float = 12.0
@export var zoom_smooth_speed: float = 10.0

var target_pivot_rot: Vector3
var target_z: float

var y_rot_down: float:
	get: return deg_to_rad(y_rot_down_deg)

var y_rot_up: float:
	get: return deg_to_rad(y_rot_up_deg)


func _ready():
	fov = camera_fov
	target_z = max_distance
	
	# Камера просто отдвигается по оси Z внутри пивота
	position = Vector3(0, 0, target_z)
	rotation = Vector3.ZERO

	if pivot:
		# Мгновенно телепортируем пивот к игроку при старте
		if target_node:
			pivot.global_position = target_node.global_position
		
		# Задаем базовый поворот (наклон по X и направление по Y)
		pivot.rotation = Vector3(y_rot_up, 0.0, 0.0)
		target_pivot_rot = pivot.rotation


func _input(event):
	if Engine.is_editor_hint():
		return

	if event is InputEventMouseMotion and Input.is_action_pressed("right_click"):
		target_pivot_rot.y -= event.relative.x * sens
		target_pivot_rot.x -= event.relative.y * sens
		
		var min_angle = min(y_rot_up, y_rot_down)
		var max_angle = max(y_rot_up, y_rot_down)
		target_pivot_rot.x = clamp(target_pivot_rot.x, min_angle, max_angle)

	if event is InputEventPanGesture:
		target_z -= event.delta.y * scroll_speed
		target_z = clamp(target_z, min_distance, max_distance)


func _process(delta):
	if Engine.is_editor_hint():
		fov = camera_fov
		return

	# 1. Следование за игроком (без lerp при первом кадре, чтобы не отставать)
	if is_instance_valid(target_node) and pivot:
		pivot.global_position = pivot.global_position.lerp(
			target_node.global_position, 
			move_smooth_speed * delta
		)

	# 2. Поворот пивота
	if pivot:
		var min_angle = min(y_rot_up, y_rot_down)
		var max_angle = max(y_rot_up, y_rot_down)
		target_pivot_rot.x = clamp(target_pivot_rot.x, min_angle, max_angle)

		pivot.rotation.x = lerp_angle(pivot.rotation.x, target_pivot_rot.x, rot_smooth_speed * delta)
		pivot.rotation.y = lerp_angle(pivot.rotation.y, target_pivot_rot.y, rot_smooth_speed * delta)

	# 3. Зум
	position.z = lerp(position.z, target_z, zoom_smooth_speed * delta)
