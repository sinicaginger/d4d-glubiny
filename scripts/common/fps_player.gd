extends CharacterBody3D
# Простой игрок от первого лица для мирных сцен (таверна).
# Нужны дочерние узлы: CollisionShape3D, Head (Node3D) и Head/Camera3D.

@export var speed := 4.2
@export var sprint_mult := 1.5
const MOUSE_SENS := 0.0022

var enabled := true
@onready var head: Node3D = $Head
@onready var cam: Camera3D = $Head/Camera3D

func _ready() -> void:
	cam.fov = float(Game.sv.get("fov", 78.0))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(ev: InputEvent) -> void:
	if not enabled:
		return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := MOUSE_SENS * float(Game.sv.get("sens", 1.0))
		rotate_y(-(ev as InputEventMouseMotion).relative.x * s)
		head.rotate_x(-(ev as InputEventMouseMotion).relative.y * s)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-80), deg_to_rad(80))
	if ev is InputEventMouseButton and ev.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func look_dir() -> Vector3:
	var f := -global_transform.basis.z
	f.y = 0.0
	return f.normalized()

func _physics_process(delta: float) -> void:
	var mv := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if not enabled:
		mv = Vector2.ZERO
	var fwd := look_dir()
	var right := global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var wish := fwd * (-mv.y) + right * mv.x
	if wish.length() > 1.0:
		wish = wish.normalized()
	var spd := speed * (sprint_mult if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	velocity.x = wish.x * spd
	velocity.z = wish.z * spd
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
