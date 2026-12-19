extends Sprite2D

@export var amplitude: float = 8.0
@export var speed: float = 2.5
@export var snap_pixels: bool = true

var _base_y: float = 0.0
var _time: float = 0.0

func _ready() -> void:
	_base_y = position.y

func _process(delta: float) -> void:
	_time += delta
	var y := _base_y + sin(_time * speed) * amplitude
	position.y = round(y) if snap_pixels else y
