extends Camera3D

@export var player_camera: Camera3D

func _process(_delta: float) -> void:
	if not is_instance_valid(player_camera):
		return
	
	# Полностью синхронизируем мировое положение и вращение (включая пивот и зум)
	global_transform = player_camera.global_transform
	
	# Синхронизируем параметры линзы (пропорции идеальны, поэтому расхождений не будет)
	projection = player_camera.projection
	fov = player_camera.fov
	near = player_camera.near
	far = player_camera.far
	keep_aspect = player_camera.keep_aspect
	h_offset = player_camera.h_offset
	v_offset = player_camera.v_offset
