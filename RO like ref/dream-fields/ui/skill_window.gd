extends Panel

#func _ready() -> void:
	#if material == null:
		#push_error("%s: material не назначен" % name)
		#return
	## ОБЯЗАТЕЛЬНО: без duplicate() rect_size шарится между ВСЕМИ панелями
	## с этим материалом, и любая другая панель перезатирает твой размер.
	#material = material.duplicate()
	#_sync_rect_size()
#
#func _notification(what: int) -> void:
	#if what == NOTIFICATION_RESIZED and material:
		#_sync_rect_size()
#
#func _sync_rect_size() -> void:
	#material.set_shader_parameter("rect_size", size)
