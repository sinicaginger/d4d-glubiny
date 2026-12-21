extends Node3D

@export var duration: float = 1.2
@export var arc_height: float = 0.8
@export var pop_distance: float = 1.2
@export var pop_distance_variance: float = 0.4
@export var pop_angle_spread: float = 60.0
@export var settle_offset: Vector3 = Vector3(0.0, 0.6, 0.0)

var elapsed: float = 0.0
var start_pos: Vector3
var pop_pos: Vector3
var end_pos: Vector3

@onready var label: Label3D = $Label3D

func _ready():
	visible = false

func setup(damage_amount: int, spawn_pos: Vector3, color: Color = Color.WHITE):
	elapsed = 0.0
	
	global_position = spawn_pos
	start_pos = spawn_pos

	label.text = str(damage_amount)
	label.modulate = color

	var angle_deg = randf_range(
		-90.0 - pop_angle_spread,
		-90.0 + pop_angle_spread
	)

	var angle_rad = deg_to_rad(angle_deg)

	var dist = pop_distance + randf_range(
		-pop_distance_variance,
		pop_distance_variance
	)

	var direction = Vector3(
		cos(angle_rad),
		0.0,
		sin(angle_rad)
	)

	pop_pos = start_pos + direction * dist
	pop_pos.y += arc_height

	end_pos = pop_pos + settle_offset

	scale = Vector3.ONE
	visible = true

func _process(delta):
	elapsed += delta

	var t = elapsed / duration

	if t >= 1.0:
		queue_free()
		return

	if t < 0.35:
		var pop_t = t / 0.35
		var eased = 1.0 - pow(1.0 - pop_t, 3.0)

		var vertical_arc = sin(pop_t * PI) * arc_height

		global_position = start_pos.lerp(pop_pos, eased)
		global_position.y += vertical_arc
	else:
		var settle_t = (t - 0.35) / 0.65
		global_position = pop_pos.lerp(end_pos, settle_t)

	var alpha = clamp(1.0 - (t - 0.6) / 0.4, 0.0, 1.0)
	label.modulate.a = alpha

	var pulse = (1.0 - t) * 0.3 * sin(t * PI * 6.0)

	if pulse > 0.0:
		scale = Vector3.ONE * (1.0 + pulse)
