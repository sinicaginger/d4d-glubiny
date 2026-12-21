extends Sprite3D

var start_y: float
var time: float = 0.0
var amplitude: float = 0.3
var speed: float = 4.0

func _ready():
	start_y = position.y

func _process(delta):
	time += delta
	position.y = start_y + sin(time * speed) * amplitude
