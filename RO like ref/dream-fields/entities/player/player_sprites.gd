extends AnimatedSprite3D

var facing_dir: Vector3 = Vector3.BACK # Направление, куда смотрит персонаж в 3D
var last_facing: String = "down"
var last_flip_h: bool = false

func _process(_delta: float):
	# Пересчитываем спрайт каждый кадр, чтобы реагировать на вращение камеры
	pass
	_update_sprite_facing("idle")

func update_direction(move_velocity: Vector3, action: String = "walk"):
	var horizontal_vel = Vector3(move_velocity.x, 0.0, move_velocity.z)

	# Если идем — обновляем вектор направления взгляда
	if horizontal_vel.length_squared() > 0.01:
		facing_dir = horizontal_vel.normalized()
		_update_sprite_facing(action)
	else:
		_update_sprite_facing("idle")

func _update_sprite_facing(action: String):
	var camera = get_tree().get_first_node_in_group("player_cam")
	if not camera:
		return

	# 1. Направление камеры на плоскости XZ
	var cam_forward = -camera.global_transform.basis.z
	cam_forward.y = 0
	cam_forward = cam_forward.normalized()

	# 2. Угол между направлением взгляда персонажа и камерой
	var angle_rad = facing_dir.signed_angle_to(cam_forward, Vector3.UP)
	var angle_deg = rad_to_deg(angle_rad)

	# 3. Определяем ракурс
	var facing_data = _get_facing_from_angle(angle_deg)
	last_facing = facing_data.facing
	last_flip_h = facing_data.flip_h

	# 4. Применяем анимацию
	var anim_name = action + "_" + last_facing
	if not sprite_frames.has_animation(anim_name):
		anim_name = "idle_" + last_facing

	_apply_anim(anim_name, last_flip_h)

func _get_facing_from_angle(deg: float) -> Dictionary:
	var f = fmod(deg + 360.0, 360.0)

	if f >= 337.5 or f < 22.5:
		return {"facing": "up", "flip_h": false}
	elif f >= 22.5 and f < 67.5:
		return {"facing": "up_right", "flip_h": false} # Спина-вправо
	elif f >= 67.5 and f < 112.5:
		return {"facing": "right", "flip_h": false}    # Вправо
	elif f >= 112.5 and f < 157.5:
		return {"facing": "down_right", "flip_h": false} # Лицо-вправо
	elif f >= 157.5 and f < 202.5:
		return {"facing": "down", "flip_h": false}
	elif f >= 202.5 and f < 247.5:
		return {"facing": "down_right", "flip_h": true}  # Лицо-влево (отзеркалено)
	elif f >= 247.5 and f < 292.5:
		return {"facing": "right", "flip_h": true}       # Влево (отзеркалено)
	else: # 292.5 - 337.5
		return {"facing": "up_right", "flip_h": true}    # Спина-влево (отзеркалено)

func _apply_anim(anim_name: String, do_flip: bool):
	flip_h = do_flip
	if sprite_frames.has_animation(anim_name):
		if animation != anim_name:
			play(anim_name)

func face_direction(dir: Vector3):
	if dir.length_squared() > 0.01:
		facing_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	_update_sprite_facing("idle")
