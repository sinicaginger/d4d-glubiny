extends Node3D

@onready var container = $SubViewportContainer
@onready var viewport = $SubViewportContainer/SubViewport

func _input(event):
	# Переключение фулскрина на клавишу F11
	if event.is_action_pressed("toggle_fullscreen") or (event is InputEventKey and event.keycode == KEY_F11 and event.pressed):
		toggle_fullscreen()

func toggle_fullscreen():
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	
	# Небольшая задержка, чтобы Godot успел обновить размер окна
	await get_tree().process_frame
	
	# Корректируем контейнер, чтобы пиксели игры оставались квадратными (Aspect Keep)
	_adjust_viewport_aspect()

func _adjust_viewport_aspect():
	# Если вам нужно жесткое сохранение пропорций 800x1500 внутри Fullscreen:
	var target_aspect = 800.0 / 1500.0
	var window_size = DisplayServer.window_get_size()
	var window_aspect = float(window_size.x) / float(window_size.y)
	
	if window_aspect > target_aspect:
		# Экран слишком широкий (черные полосы по бокам)
		var new_width = window_size.y * target_aspect
		container.size = Vector2(new_width, window_size.y)
		container.position = Vector2((window_size.x - new_width) / 2, 0)
	else:
		# Экран слишком узкий (черные полосы сверху/снизу)
		var new_height = window_size.x / target_aspect
		container.size = Vector2(window_size.x, new_height)
		container.position = Vector2(0, (window_size.y - new_height) / 2)
