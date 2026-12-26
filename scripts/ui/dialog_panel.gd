extends Control
## ОКНО РАЗГОВОРА (scenes/ui/dialog_panel.tscn): бармен и любые болтливые персонажи таверны.
## Реплики задаются у персонажа (узел Station, поле lines).

signal closed

var lines: Array[String] = []

func _ready() -> void:
	%More.pressed.connect(_next)
	%Close.pressed.connect(close)

func open(st: Node) -> void:
	%Name.text = st.display_name()
	%Portrait.texture = st.portrait
	%Portrait.visible = st.portrait != null
	lines = st.lines
	%More.visible = lines.size() > 1
	_next()
	show()
	_focus.call_deferred(%More)

func _next() -> void:
	%Text.text = ("«%s»" % lines[randi() % lines.size()]) if not lines.is_empty() else "..."

func close() -> void:
	hide()
	closed.emit()

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
