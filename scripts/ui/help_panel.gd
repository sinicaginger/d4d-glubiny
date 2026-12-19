extends Control
## Окно «Как играть» (scenes/ui/help_panel.tscn). Текст правится прямо в сцене (узел %Text).

signal closed

func _ready() -> void:
	%Back.pressed.connect(func() -> void:
		hide()
		closed.emit())
	visibility_changed.connect(func() -> void:
		if visible:
			_focus.call_deferred(%Back))

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
