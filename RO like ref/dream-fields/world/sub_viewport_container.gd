extends SubViewportContainer

@export var base_resolution: Vector2 = Vector2(1280, 800) # Базовый размер твоего мира
@export var sub_viewport: SubViewport

func _ready() -> void:
	if not sub_viewport:
		sub_viewport = get_node_or_null("SubViewport")
	
	if sub_viewport:
		sub_viewport.size = base_resolution
	
	# Отключаем встроенный стрейч, управляем масштабом вручную через scale
	stretch = false
	
	get_window().size_changed.connect(_on_window_resized)
	_on_window_resized()


func _on_window_resized() -> void:
	if not is_instance_valid(sub_viewport):
		return
		
	var win_size = get_window().size
	if win_size.x <= 0 or win_size.y <= 0:
		return

	# Считаем единый коэффициент масштабирования с сохранением пропорций (aspect ratio)
	var scale_x = float(win_size.x) / base_resolution.x
	var scale_y = float(win_size.y) / base_resolution.y
	var s = min(scale_x, scale_y) # Или используй floor(min(scale_x, scale_y)) для чистого пиксель-арта

	# Применяем scale к контейнеру — теперь геометрия вьюпорта вообще не меняется, меняется только масштаб зума на экране
	scale = Vector2(s, s)
	
	# Центрируем контейнер в окне
	var scaled_size = base_resolution * s
	position = (Vector2(win_size) - scaled_size) * 0.5
