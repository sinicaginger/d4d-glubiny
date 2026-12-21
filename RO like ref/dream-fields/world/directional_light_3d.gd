extends DirectionalLight3D

@export var day_length: float = 6000.0
var time: float = 0.0
@export_range(0.0, 24.0) var start_time: float = 12.0

func _ready():
	time = start_time / 24.0
	
func _process(delta):
	time += delta / day_length

	if time >= 1.0:
		time -= 1.0

	# Сдвигаем фазу на 0.25 (чтобы 0.5 было полднем, а 0.0/1.0 — ночью)
	# Или инвертируем синус, чтобы ночью sun_height уходил в минус:
	var sun_height = sin((time - 0.25) * TAU)

	# Когда sun_height < 0 (ночь), night становится от 0.0 до 1.0
	var night = clamp(-sun_height, 0.0, 1.0)

	light_color = Color.WHITE.lerp(
		Color(0.35, 0.45, 1.0),
		night
	)
