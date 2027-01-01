class_name FlatButton
extends RefCounted
## КНОПКА БЕЗ РАМКИ для светлого вида: одни буквы, у выбранной (нажатой, под мышью, в фокусе) — тающая линия и ромбик.

const KINDS := ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]

## px — размер букв, 0 — как в теме
static func put(b: Button, place: String, on: bool, px := 0) -> void:
	if on and px > 0:
		b.add_theme_font_size_override("font_size", px)
	elif b.has_meta("flat_px"):
		b.remove_theme_font_size_override("font_size")
	if on and px > 0:
		b.set_meta("flat_px", true)
	else:
		b.remove_meta("flat_px")
	if not on:
		if b.has_meta("flat_look"):
			for k: String in KINDS:
				b.remove_theme_stylebox_override(k)
			b.queue_redraw()
		b.remove_meta("flat_look")
		return
	if not b.has_meta("flat_look"):
		for k: String in KINDS:
			var e := StyleBoxEmpty.new()
			e.content_margin_left = 18.0
			e.content_margin_right = 18.0
			e.content_margin_top = 4.0
			e.content_margin_bottom = 6.0
			b.add_theme_stylebox_override(k, e)
	b.set_meta("flat_look", place)
	if not b.has_meta("flat_draw"):
		b.set_meta("flat_draw", true)
		b.draw.connect(_mark.bind(b))
	b.queue_redraw()

static func _mark(b: Button) -> void:
	if not b.has_meta("flat_look") or UiLook.mode(b.get_meta("flat_look")) == UiLook.OLD:
		return
	var main := b.button_pressed if b.toggle_mode else b.has_focus() or b.is_hovered()
	if not main and not b.is_hovered():
		return
	# рисуем «старыми» цветами: белое станет чернилами, как и буквы (light_ink.gdshader)
	var c := Vector2(b.size.x * 0.5, b.size.y - 3.0)
	UiLook.fade_line(b, c, b.size.x * (0.46 if b.toggle_mode else 0.36), Color(1, 1, 1, 0.85 if main else 0.4), 1.5)
	if main:
		UiLook.diamond(b, c, 4.5, Color(0.42, 0.62, 0.95) if UiLook.mode(b.get_meta("flat_look")) == UiLook.GLASS else Color.WHITE, false)
