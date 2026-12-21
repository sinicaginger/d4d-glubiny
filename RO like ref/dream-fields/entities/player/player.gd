## система кормит систему, и в коде тоже самое
## - инпут мыши, если клик на что-то попал, дает результат
## - двигаемся либо к точке либо к мобу

# player.gd
extends CharacterBody3D

# preloads
@onready var cam = get_tree().get_first_node_in_group("player_cam")
@onready var sprite = $AnimatedSprite3D3#$Sprite3D
var stats: = PlayerStats.new() # stats.health etc.
var damage_popup_scene = preload("res://ui/damage_popup.tscn")
#var inv = get_tree().get_first_node_in_group("inv")

# player settings
var speed : float = 6.0
var acceleration : float = 130.0
var deceleration : float = 100.0

var mouse_pos = null
var go_to_pos = null

var attack_distance : float = 2.0
var target = null

var item_target = null
var pick_up_distance: float = 1.5

var npc_target = null
var talk_distance: float = 2.0

var attack_timer : float = 0.0
var attack_cooldown_time : float = 1.0

var active_dialog_npc: Node3D = null # NPC, с которым открыто окно
@onready var inventory = get_tree().get_first_node_in_group("inv")
var money = 0

func _ready() -> void:

	if stats:
		stats.died.connect(_on_player_died)
		
	# Проверяем, задана ли точка спавна в SceneManager
	if SceneManager.target_spawn_point != "":
		# Ищем узел с таким именем на новой сцене
		var spawn_node = get_parent().find_child(SceneManager.target_spawn_point, true, false)
		
		if spawn_node and spawn_node is Node3D:
			global_transform = spawn_node.global_transform
		else:
			push_warning("Точка спавна не найдена: " + SceneManager.target_spawn_point)
			
		# Сбрасываем значение после использования
		SceneManager.target_spawn_point = ""

func _physics_process(delta):

	RenderingServer.global_shader_parameter_set("sgt_player_position", global_position)
	if Input.is_action_just_pressed("reload"):
		get_tree().reload_current_scene()

	attack_timer -= delta

	var input_dir = Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_back"
	)

	var move_velocity = Vector3.ZERO

	if input_dir != Vector2.ZERO:
		go_to_pos = null
		item_target = null # Сбрасываем предмет при ходьбе на WASD
		npc_target = null # Сбрасываем NPC при ходьбе на WASD
		_check_and_close_quest_window()
		
		var cam_forward = -cam.global_transform.basis.z
		var cam_right = cam.global_transform.basis.x

		cam_forward.y = 0.0
		cam_right.y = 0.0

		cam_forward = cam_forward.normalized()
		cam_right = cam_right.normalized()

		var move_dir = cam_right * input_dir.x + cam_forward * -input_dir.y
		move_velocity = move_dir.normalized() * speed

	else:
		# follow clicked mob
		if is_instance_valid(target):
			var distance = global_position.distance_to(target.global_position)

			if distance <= attack_distance:
				velocity = velocity.move_toward(
					Vector3.ZERO,
					deceleration * delta
				)
				_attack(target)
				# Если после атаки цель сбросилась (умерла), зануляем точку
				if not is_instance_valid(target):
					go_to_pos = null
			else:
				go_to_pos = target.global_position
				var dir = global_position.direction_to(go_to_pos)
				move_velocity = dir * speed

		# follow clicked NPC
		elif is_instance_valid(npc_target):
			var distance_to_npc = global_position.distance_to(npc_target.global_position)

			if distance_to_npc <= talk_distance:
				velocity = velocity.move_toward(
					Vector3.ZERO,
					deceleration * delta
				)
				active_dialog_npc = npc_target
				npc_target.open_quest_window()
				npc_target = null
				go_to_pos = null
			else:
				go_to_pos = npc_target.global_position
				var dir = global_position.direction_to(go_to_pos)
				move_velocity = dir * speed
		
		# follow clicked position or item
		elif go_to_pos != null:

			if is_instance_valid(item_target):
				go_to_pos = item_target.global_position
				var dist_to_item = global_position.distance_to(item_target.global_position)

				# Добежали до предмета — подбираем
				if dist_to_item <= pick_up_distance:
					if item_target.has_method("take"):
						item_target.take()
					item_target = null
					go_to_pos = null

			# Если бежали просто на точку (или предмет подобрали, но go_to_pos еще не null)
			if go_to_pos != null:
				var dist_to_point = global_position.distance_to(go_to_pos)
				if dist_to_point < 0.2:
					go_to_pos = null # Прибыли — сбрасываем, чтобы не топтаться на месте
					move_velocity = Vector3.ZERO
				else:
					var dir = global_position.direction_to(go_to_pos)
					move_velocity = dir * speed

	_update_dialog_distance_check()

	var rate = acceleration

	if move_velocity == Vector3.ZERO:
		rate = deceleration

	# horizontal movement
	var horizontal_velocity = Vector3(velocity.x, 0.0, velocity.z)
	var target_velocity = Vector3(move_velocity.x, 0.0, move_velocity.z)

	horizontal_velocity = horizontal_velocity.move_toward(
		target_velocity,
		rate * delta
	)

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z

	# gravity
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = 0.0

	if sprite and sprite.has_method("update_direction"):
		sprite.update_direction(velocity, "walk")

	move_and_slide()

var _game_viewport: SubViewport
var _game_container: SubViewportContainer
var _ui_viewport: SubViewport

func _resolve_viewports() -> bool:
	if _game_viewport == null or not is_instance_valid(_game_viewport):
		_game_viewport = get_tree().get_first_node_in_group("game_viewport") as SubViewport
		_game_container = null
		if _game_viewport:
			_game_container = _game_viewport.get_parent() as SubViewportContainer

	if _ui_viewport == null or not is_instance_valid(_ui_viewport):
		_ui_viewport = get_tree().get_first_node_in_group("ui_viewport") as SubViewport

	return _game_viewport != null and _game_container != null


func _is_mouse_over_ui() -> bool:
	return _ui_viewport != null and _ui_viewport.gui_get_hovered_control() != null


# mouse click
func _input(event):
	if event is InputEventMouseButton and \
	event.button_index == MOUSE_BUTTON_LEFT and event.is_pressed():

		if not _resolve_viewports():
			return

		if _is_mouse_over_ui():
			return

		# экранные координаты -> координаты low-res вьюпорта с камерой
		mouse_pos = (event.position - _game_container.global_position) \
			* (Vector2(_game_viewport.size) / _game_container.size)
		_get_mouse_click_result()

# mouse click
#func _input(event):
	#if event is InputEventMouseButton and \
	#event.button_index == MOUSE_BUTTON_LEFT and event.is_pressed():
		#
		#if get_viewport().gui_get_hovered_control() != null:
			#return
#
		## Берем мышь прямо из Viewport камеры игрока
		#mouse_pos = cam.get_viewport().get_mouse_position()
		#_get_mouse_click_result()

func _get_mouse_click_result():
	_check_and_close_quest_window()
		
	var from = cam.project_ray_origin(mouse_pos)
	var to = from + cam.project_ray_normal(mouse_pos) * 1000.0

	var query = PhysicsRayQueryParameters3D.create(from, to)
	#query.exclude = [self]
	query.exclude = [get_rid()]
	query.collide_with_areas = true

	var result = get_world_3d().direct_space_state.intersect_ray(query)

	if result:
		var collider = result.collider
		
		# 1. Клик по мобу — ищем узел с take_damage(), поднимаясь от коллайдера
		if collider.is_in_group("mob"):
			var mob_node = _find_ancestor_with_method(collider, "take_damage")
			if mob_node:
				target = mob_node
				item_target = null
				npc_target = null
				go_to_pos = mob_node.global_position
				return

		# 2. Клик по предмету — ищем узел с take()
		var item_node = _find_ancestor_with_method(collider, "take")
		if item_node:
			target = null
			npc_target = null
			item_target = item_node
			go_to_pos = item_node.global_position
			return

		# 3. Клик по NPC — ищем узел с talk()
		var npc_node = _find_ancestor_with_method(collider, "talk")
		if npc_node:
			target = null
			item_target = null
			npc_target = npc_node
			go_to_pos = npc_node.global_position
			return

		# 4. Клик по земле
		target = null
		item_target = null
		npc_target = null
		go_to_pos = result.position


func _find_ancestor_with_method(node: Node, method_name: String) -> Node:
	var n = node
	while n:
		if n.has_method(method_name):
			return n
		n = n.get_parent()
	return null


# attack
#func _attack(enemy):
	#if attack_timer <= 0:
		#
		#var dir_to_enemy = global_position.direction_to(enemy.global_position)
		#if sprite and sprite.has_method("update_direction"):
			#sprite.update_direction(dir_to_enemy, "idle") # замените "idle" на "attack", если есть анимация удара		
		#
		#print("attack")
		#print(enemy.stats.health)
		#enemy.take_damage(stats.damage, self)
		#attack_timer = attack_cooldown_time / stats.attack_speed
#
	#if enemy.stats.health <= 0:
		#target = null
		#go_to_pos = null

func _attack(enemy):
	if attack_timer <= 0:
		var dir_to_enemy = global_position.direction_to(enemy.global_position)
		if sprite and sprite.has_method("update_direction"):
			sprite.update_direction(dir_to_enemy, "idle")
		
		if enemy.has_method("take_damage"):
			enemy.take_damage(stats.damage, self)
		
		# БЕЗОПАСНЫЙ РАСЧЕТ КУЛДАУНА:
		# attack_cooldown_time (1.0) / stats.attack_speed
		attack_timer = attack_cooldown_time / max(stats.attack_speed, 0.01)

	if enemy.get("stats") and enemy.stats.get("health") <= 0:
		target = null
		go_to_pos = null

func take_damage(value: float):
	stats.take_damage(value)
	_bright_flash()
	_spawn_damage_popup(value)

func _on_player_died() -> void:
	print("Игрок погиб!")
	# Отключаем ввод/обработку физики, чтобы мертвый игрок не двигался
	set_physics_process(false)
	set_process_unhandled_input(false)
	
	# Небольшая задержка перед перезагрузкой (например, 1 секунда)
	await get_tree().create_timer(1.0).timeout
	
	# Перезагружаем текущую сцену
	get_tree().reload_current_scene()

func _spawn_damage_popup(value: float):
	if damage_popup_scene == null:
		return

	var damage_popup = damage_popup_scene.instantiate()
	get_parent().add_child(damage_popup)

	damage_popup.setup(
		value,
		global_position + Vector3(0.0, 1.5, 0.0),
		Color.WHITE
	)

@onready var default_scale: Vector3 = sprite.scale
var flash_tween: Tween

func _bright_flash():
	if flash_tween and flash_tween.is_running():
		flash_tween.kill()

	var hit_scale = Vector3(default_scale.x * 0.8, default_scale.y * 1.25, default_scale.z)

	sprite.scale = hit_scale
	sprite.modulate = Color.RED

	flash_tween = create_tween().set_parallel(true)

	flash_tween.tween_property(sprite, "scale", default_scale, 0.25)\
		.set_trans(Tween.TRANS_BACK)\
		.set_ease(Tween.EASE_OUT)

	flash_tween.tween_property(sprite, "modulate", Color.WHITE, 0.15)



func _update_dialog_distance_check():
	if is_instance_valid(active_dialog_npc):
		var quest_window = get_tree().get_first_node_in_group("quest_window")
		if quest_window and quest_window.visible:
			var dist = global_position.distance_to(active_dialog_npc.global_position)
			var max_dist = active_dialog_npc.talk_distance if "talk_distance" in active_dialog_npc else talk_distance
			
			# Если отошли дальше нормы (+0.5f гистерезис, чтобы окно не хлопало на грани)
			if dist > max_dist + 0.5:
				quest_window.close()
				active_dialog_npc = null
		else:
			active_dialog_npc = null

func _check_and_close_quest_window():
	var quest_window = get_tree().get_first_node_in_group("quest_window")
	if quest_window and quest_window.visible:
		quest_window.close_window()
		active_dialog_npc = null
