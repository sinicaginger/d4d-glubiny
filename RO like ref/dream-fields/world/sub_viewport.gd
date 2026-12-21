extends SubViewport
#
#@export var target_height: int = 800  # Желаемая пиксельная высота для стиля
#
#func _ready() -> void:
	#get_window().size_changed.connect(_update_viewport_size)
	#_update_viewport_size()
#
#func _update_viewport_size() -> void:
	#var win_size = get_window().size
	#if win_size.y <= 0:
		#return
	#
	## Вычисляем пропорцию главного окна
	#var aspect = float(win_size.x) / float(win_size.y)
	#
	## Ширина подстраивается под пропорции окна, высота остается фиксированной
	#var new_width = int(target_height * aspect)
	#size = Vector2i(new_width, target_height)
