extends CharacterBody3D

@export var stats_resource: MobStats
var stats: MobStats

var speed: float = 2.0
var player = null
var target = null

var chase_distance: float = 10.0
var attack_distance: float = 2.0
var attack_timer: float = 0.0
var attack_cooldown_time: float = 1.2

var wander_target = null
var wander_distance: float = 5.0
var wander_pause_timer: float = 0.0
var wander_pause_time: float = randf_range(3.0, 4.0)

@export var item_res : ItemData
@export var drop_item_scene : PackedScene
var damage_popup_scene = preload("res://ui/damage_popup.tscn")
@onready var sprite = $Sprite3D2

enum MobType {
	AGGRESSIVE,
	NEUTRAL,
	FRIEND
}

@export var mob_type: MobType = MobType.NEUTRAL
@export var display_name: String = "Monster"

enum State {
	IDLE,
	WANDER,
	CHASE,
	ATTACK,
	DEAD
}

var state = State.IDLE

var hp_bar_scene: PackedScene = preload("res://systems/mob_health_bar.tscn")
var hp_bar_instance

var name_label_scene: PackedScene = preload("res://ui/mob_name_label.tscn")
var name_label_instance
@onready var name_marker: Node3D = $NameMarker

@export var hp_bar_linger_time: float = 3.0
var _hp_bar_linger_timer: float = 0.0

func _ready():
	player = get_tree().get_first_node_in_group("player")

	if stats_resource:
		stats = stats_resource.duplicate()
	else:
		stats = MobStats.new()
		
	stats.init_stats()
	_spawn_hp_bar()
	_spawn_name_label()
	
var move_dir := Vector3.ZERO

func _physics_process(delta):
	attack_timer -= delta
	wander_pause_timer -= delta
	_hp_bar_linger_timer = max(_hp_bar_linger_timer - delta, 0.0)

	if player:
		var distance = global_position.distance_to(player.global_position)

		match state:
			State.IDLE:
				_idle_state(distance)
			State.WANDER:
				_wander_state(delta, distance)
			State.CHASE:
				_chase_state(delta, distance)
			State.ATTACK:
				_attack_state(distance)
			State.DEAD:
				_dead_state()

	_update_hp_bar_visibility()

	if stats and stats.health <= 0:
		state = State.DEAD

	if sprite and sprite.has_method("update_direction"):
		sprite.update_direction(move_dir)
	
	velocity.x = move_dir.x * speed
	velocity.z = move_dir.z * speed
	
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = 0
		
	move_and_slide()

func _idle_state(distance):
	move_dir = Vector3.ZERO
	if mob_type == MobType.AGGRESSIVE:
		if distance < chase_distance:
			target = player
			state = State.CHASE
		else:
			state = State.WANDER
	else:
		state = State.WANDER
		
var check_stucking_timer : float = 0.0
var check_stucking_time : float = 0.5
var _wander_last_pos: Vector3 = Vector3.INF

func _wander_state(delta, distance):
	if mob_type == MobType.AGGRESSIVE and distance < chase_distance:
		state = State.CHASE
		return

	if wander_pause_timer > 0:
		move_dir = Vector3.ZERO
		return

	if wander_target == null:
		_set_wander_target()
		_wander_last_pos = Vector3.INF
		check_stucking_timer = 0.0

	if _wander_last_pos != Vector3.INF:
		if global_position.distance_to(_wander_last_pos) < 0.01:
			check_stucking_timer += delta
		else:
			check_stucking_timer = 0.0

		if check_stucking_timer >= check_stucking_time:
			wander_target = null
			check_stucking_timer = 0.0
			_wander_last_pos = Vector3.INF
			wander_pause_timer = wander_pause_time
			move_dir = Vector3.ZERO
			return

	_wander_last_pos = global_position
	move_dir = global_position.direction_to(wander_target)

	if global_position.distance_to(wander_target) < 0.5:
		wander_target = null
		wander_pause_timer = wander_pause_time
		move_dir = Vector3.ZERO

func _set_wander_target():
	var offset = Vector3(
		randf_range(-wander_distance, wander_distance),
		0.0,
		randf_range(-wander_distance, wander_distance)
	)
	wander_target = global_position + offset

func _chase_state(delta, distance):
	if target == null:
		target = player
	
	if distance > chase_distance:
		state = State.IDLE
	elif distance <= attack_distance:
		state = State.ATTACK
	else:
		_chase_target(delta)

func _attack_state(distance):
	move_dir = Vector3.ZERO
	if distance > attack_distance:
		state = State.CHASE
		return

	if attack_timer <= 0:
		_attack_target()
		attack_timer = attack_cooldown_time / stats.attack_speed

func _dead_state():
	if is_instance_valid(hp_bar_instance):
		hp_bar_instance.queue_free()	

	if is_instance_valid(name_label_instance):
		name_label_instance.queue_free()
	
	velocity = Vector3.ZERO
	_spawn_item()
	
	if player and "stats" in player:
		player.stats.add_exp(stats.exp_reward)
		
	queue_free()
	
func _chase_target(_delta):
	move_dir = global_position.direction_to(target.global_position)
	
func _attack_target():
	if target and target.has_method("take_damage"):
		target.take_damage(stats.damage)

func take_damage(value: float, attacker):
	stats.take_damage(value, attacker)
	_bright_flash()
	_spawn_damage_popup(value)
	_hp_bar_linger_timer = hp_bar_linger_time

	if mob_type == MobType.NEUTRAL:
		target = attacker
		state = State.CHASE
		
func _spawn_item():
	if drop_item_scene == null:
		return
	var item = drop_item_scene.instantiate()
	item.item = item_res
	get_parent().add_child(item)
	item.global_position = global_position
	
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

func _bright_flash():
	if sprite == null:
		return
	var base_scale = sprite.scale 
	var hit_scale = Vector3(base_scale.x * 0.8, base_scale.y * 1.25, base_scale.z)

	sprite.scale = hit_scale
	sprite.modulate = Color.RED

	var tween = create_tween().set_parallel(true)
	tween.tween_property(sprite, "scale", base_scale, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.15)

func _spawn_hp_bar() -> void:
	if hp_bar_scene == null:
		return
		
	hp_bar_instance = hp_bar_scene.instantiate()
	
	var ui_layer = get_tree().get_first_node_in_group("ui") 
	if ui_layer:
		ui_layer.add_child(hp_bar_instance)
	else:
		get_tree().current_scene.add_child(hp_bar_instance)
		
	hp_bar_instance.setup(self, stats)

func _spawn_name_label() -> void:
	if name_label_scene == null:
		return

	name_label_instance = name_label_scene.instantiate()

	var ui_layer = get_tree().get_first_node_in_group("ui")
	if ui_layer:
		ui_layer.add_child(name_label_instance)
	else:
		get_tree().current_scene.add_child(name_label_instance)

	var marker: Node3D = name_marker if name_marker else self
	name_label_instance.setup(marker, self, display_name)

func _update_hp_bar_visibility() -> void:
	if not is_instance_valid(hp_bar_instance):
		return

	# Передаем true, если идет бой, идет таймер после удара ИЛИ у моба неполное ХП
	var is_damaged = stats.health < stats.max_health
	var engaged = (state == State.CHASE or state == State.ATTACK) or _hp_bar_linger_timer > 0.0 or is_damaged
	
	# Примечание: Если нужно, чтобы HP-бар висел ВСЕГДА (даже у целого моба вне боя), раскомментируйте строчку ниже:
	# engaged = true

	hp_bar_instance.set_engaged(engaged)

func set_hovered(v: bool) -> void:
	if is_instance_valid(name_label_instance):
		name_label_instance.set_hovered(v)
