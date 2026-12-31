extends Control
## Тонкая полоска состояния: одна и та же слева внизу в игре (hud.gd set_needs) и в окне героя (06_inventory.gd).
## Обычная (бодрость) — сколько осталось, 0..1.
## Температура (mid) — от середины: влево холодно, вправо жарко, −1..1; у середины хорошо.
const W := 120.0
const COLD := Color(0.62, 0.8, 1.0)
const HOT := Color(1.0, 0.62, 0.3)
const REST := Color(1.0, 0.85, 0.55)
const LOW := Color(1.0, 0.35, 0.28)   # осталось меньше четверти

var mid := false
var value := 0.0

func _init() -> void:
	custom_minimum_size = Vector2(W, 6)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func put(v: float, from_mid: bool) -> void:
	if v == value and from_mid == mid:
		return
	value = v
	mid = from_mid
	queue_redraw()

func color() -> Color:
	if mid:
		return LOW if absf(value) > 0.75 else (COLD if value < 0.0 else HOT)
	return LOW if value < 0.25 else REST

func _draw() -> void:
	draw_rect(Rect2(0, 2, W, 2), Color(1, 1, 1, 0.18))
	var c := Color(color(), 0.85)
	if not mid:
		draw_rect(Rect2(0, 2, W * clampf(value, 0.0, 1.0), 2), c)
		return
	var x := W * 0.5 * clampf(value, -1.0, 1.0)
	draw_rect(Rect2(W * 0.5 + minf(x, 0.0), 2, absf(x), 2), c)
	draw_rect(Rect2(W * 0.5 - 1.0, 0, 2, 6), Color(1, 1, 1, 0.75))   # середина: хорошо
