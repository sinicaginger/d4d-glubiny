#extends Sprite3D
#
#var last_dir_x: float = 1.0
#
#func update_direction(velocity: Vector3):
	#var cam = get_tree().get_first_node_in_group("player_cam")
#
	#if cam == null:
		#return
#
	#if velocity.length_squared() < 0.01:
		#return
#
	#var screen_dir = velocity.normalized().dot(cam.global_transform.basis.x)
#
	#if abs(screen_dir) > 0.1:
		#last_dir_x = screen_dir
		#flip_h = last_dir_x > 0.0

extends Sprite3D

var last_dir_x: float = 1.0

# Для анимации прыжка/слайма
var is_jumping: bool = false
var base_scale: Vector3 = Vector3.ONE
var base_pos_y: float = 0.0

func _ready():
	base_scale = scale
	base_pos_y = position.y

func update_direction(velocity: Vector3):
	var cam = get_tree().get_first_node_in_group("player_cam")

	if cam == null:
		return

	# Проверяем движение для анимации слайма
	var is_moving = velocity.length_squared() > 0.01
	
	if is_moving and not is_jumping:
		_play_jump_tween()
	elif not is_moving and not is_jumping and scale != base_scale:
		scale = base_scale
		position.y = base_pos_y

	if not is_moving:
		return

	var screen_dir = velocity.normalized().dot(cam.global_transform.basis.x)

	if abs(screen_dir) > 0.1:
		last_dir_x = screen_dir
		flip_h = last_dir_x > 0.0

func _play_jump_tween():
	is_jumping = true
	var tween = create_tween().set_parallel(false)
	
	# 1. Подготовка (приседание)
	tween.tween_property(self, "scale", Vector3(base_scale.x * 1.2, base_scale.y * 0.7, base_scale.z), 0.1)
	tween.parallel().tween_property(self, "position:y", base_pos_y, 0.1)
	
	# 2. Взлет (вытягивание вверх)
	tween.tween_property(self, "scale", Vector3(base_scale.x * 0.8, base_scale.y * 1.3, base_scale.z), 0.15)
	tween.parallel().tween_property(self, "position:y", base_pos_y + 0.3, 0.15)
	
	# 3. Приземление (плюх)
	tween.tween_property(self, "scale", Vector3(base_scale.x * 1.15, base_scale.y * 0.85, base_scale.z), 0.1)
	tween.parallel().tween_property(self, "position:y", base_pos_y, 0.1)
	
	# 4. Возврат в норму
	tween.tween_property(self, "scale", base_scale, 0.1)
	
	tween.chain().tween_callback(func(): is_jumping = false)
