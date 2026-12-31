# Общие функции рисования интерфейса (тот же стиль, что в подземелье).
# Вызов: UiDraw.txt(self, позиция, "текст", размер, цвет)

static func txt(ci: CanvasItem, p: Vector2, s: String, sz: int = 18, col: Color = Color.WHITE, w: float = -1.0, al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := ThemeDB.fallback_font
	s = TranslationServer.translate(s)
	ci.draw_multiline_string(f, p + Vector2(1.5, float(sz) + 1.5), s, al, w, sz, -1, Color(0, 0, 0, 0.85))
	ci.draw_multiline_string(f, p + Vector2(0, float(sz)), s, al, w, sz, -1, col)

static func bg(ci: CanvasItem, s: Vector2, acc: Color, t: float) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, s), Color(0.04, 0.025, 0.06))
	for i in 7:
		var a := t * 0.15 + float(i) * 0.9
		ci.draw_circle(Vector2(s.x * (0.5 + 0.45 * sin(a * 1.3 + float(i))), s.y * (0.5 + 0.4 * cos(a))), s.y * (0.2 + 0.05 * float(i % 3)), Color(acc.r, acc.g, acc.b, 0.045))
	ci.draw_rect(Rect2(0, s.y - 6, s.x, 6), Color(acc.r, acc.g, acc.b, 0.5))

# рисует список кнопок; возвращает их прямоугольники (для кликов)
static func menu(ci: CanvasItem, items: Array, x: float, y: float, w: float, h: float, acc: Color, numbered := true, size := 18) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var mp := ci.get_local_mouse_position()
	for i in items.size():
		var r := Rect2(x, y + float(i) * h, w, h - 6.0)
		rects.append(r)
		var hov := r.has_point(mp)
		ci.draw_rect(r, Color(acc.r * 0.3, acc.g * 0.3, acc.b * 0.3, 0.95) if hov else Color(0.07, 0.04, 0.09, 0.92))
		ci.draw_rect(r, acc if hov else acc.darkened(0.55), false, 2.0)
		var label := ("[%d] %s" % [i + 1, items[i]]) if numbered and i < 9 else str(items[i])
		txt(ci, r.position + Vector2(14, (h - 6.0 - float(size)) * 0.5 - 2.0), label, size, Color.WHITE if hov else Color(0.88, 0.84, 0.92), w - 24.0)
	return rects

static func panel(ci: CanvasItem, r: Rect2, acc: Color) -> void:
	ci.draw_rect(r, Color(0.06, 0.035, 0.05, 0.94))
	ci.draw_rect(r, acc.darkened(0.3), false, 2.0)
