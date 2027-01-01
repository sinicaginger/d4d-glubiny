extends RefCounted
## СТИЛИ ПОЛОСОК HP, ST, MP (config/ui_look.tres → bar_style). Рисует одну полоску на чужом узле; зовёт её scripts/ui/hud_light.gd.
## Новый стиль: имя в конец bar_style (scripts/config/ui_look_def.gd) и ветка в fill() здесь.
## Толщина h у каждого стиля своя: GROW умножает общую настройку «толщина полосок».

enum {PLAIN, SKETCH, VIVID, SHIFT, MIST, GLASSY, SLANT, BITS, GEM}
const GROW := [1.0, 0.6, 1.0, 1.1, 1.2, 2.2, 1.9, 1.7, 0.5]

# k — сколько полно (0…1), ghost — докуда было до удара, track — цвет пустой части
static func draw(n: CanvasItem, style: int, x0: float, x1: float, y: float, bar: float, k: float, ghost: float, c: Color, track: Color, air: bool) -> void:
	style = clampi(style, 0, GROW.size() - 1)
	var h: float = bar * float(GROW[style])
	var w := x1 - x0
	var x := x0 + w * k
	var was := Color(1.0, 0.72, 0.45, 0.95)
	match style:
		SLANT:
			_slant(n, x0, x1, y, h, track, track)
			if ghost > k:
				_slant(n, x0, x0 + w * ghost, y, h, was, was)
		BITS:
			_bits(n, x0, x1, x1, y, h, track, track)
			if ghost > k:
				_bits(n, x0, x0 + w * ghost, x1, y, h, was, was)
		GLASSY:
			line(n, x0, x1, y, h + 3.0, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.75))
			line(n, x0, x1, y, h, Color(c.lerp(Color.WHITE, 0.72), 1.0), Color(c.lerp(Color.WHITE, 0.72), 1.0))
			if ghost > k:
				line(n, x0, x0 + w * ghost, y, h, was, was)
		_:
			line(n, x0, x1, y, h, track, track)
			if ghost > k:
				line(n, x, x0 + w * ghost, y, h, was, was)
	if k > 0.0:
		_fill(n, style, x0, x, x1, y, h, c, air)

static func _fill(n: CanvasItem, style: int, x0: float, x: float, x1: float, y: float, h: float, c: Color, air: bool) -> void:
	var tip := Vector2(x, y)
	match style:
		PLAIN:
			line(n, x0, x, y, h, c, c)
			n.draw_line(Vector2(x0 + 1.0, y - h * 0.22), Vector2(x, y - h * 0.22), Color(1, 1, 1, 0.35), maxf(1.0, h * 0.25), true)
			_spark(n, tip, h, c)
			n.draw_arc(tip, h * 0.72, 0.0, TAU, 20, c, 1.2, true)
		SKETCH:   # как на первом рисунке: нежный цвет светлеет к концу, на конце белый огонёк
			line(n, x0, x, y, h, c.lerp(Color.WHITE, 0.3), c.lerp(Color.WHITE, 1.0 if air else 0.62))
			for i in 4:
				n.draw_circle(tip, h * (1.3 + i * 0.75), Color(Color.WHITE if air else c.lerp(Color.WHITE, 0.45), 0.34 - i * 0.07), true, -1.0, true)
			n.draw_circle(tip, h * 1.15, Color.WHITE, true, -1.0, true)
		VIVID:
			line(n, x0, x, y, h, c.darkened(0.12), c.lerp(Color.WHITE, 0.55))
			_spark(n, tip, h, c)
		SHIFT:   # один цвет переходит в соседний
			var to := Color.from_hsv(fposmod(c.h + (0.13 if c.h < 0.5 and c.h > 0.2 else -0.13 if c.h > 0.8 else -0.11 if c.h > 0.5 else -0.1), 1.0), c.s * 0.8, minf(1.0, c.v * 1.05))
			line(n, x0, x, y, h, c, to)
			n.draw_circle(tip, h * 0.5, to, true, -1.0, true)
			n.draw_line(Vector2(x0 + 1.0, y - h * 0.24), Vector2(x, y - h * 0.24), Color(1, 1, 1, 0.3), maxf(1.0, h * 0.22), true)
		MIST:   # проступает из ничего
			line(n, x0, x, y, h, Color(c, 0.0), c)
			_spark(n, tip, h * 0.85, c)
		GLASSY:
			line(n, x0, x, y, h, c, c.lerp(Color.WHITE, 0.25))
			n.draw_circle(tip, h * 0.5, c.lerp(Color.WHITE, 0.25), true, -1.0, true)
			line(n, x0 + h * 0.2, maxf(x0 + h * 0.2, x - h * 0.1), y - h * 0.22, h * 0.24, Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.6))
		SLANT:
			_slant(n, x0, x, y, h, c, c.lerp(Color.WHITE, 0.5))
		BITS:
			_bits(n, x0, x, x1, y, h, c, c.lerp(Color.WHITE, 0.45))
		GEM:
			line(n, x0, x, y, h, c, c)
			var r := h * 2.6
			n.draw_circle(tip, r * 1.5, Color(c.lerp(Color.WHITE, 0.5), 0.28), true, -1.0, true)
			var p := PackedVector2Array([tip - Vector2(0, r), tip + Vector2(r, 0), tip + Vector2(0, r), tip - Vector2(r, 0), tip - Vector2(0, r)])
			n.draw_colored_polygon(p.slice(0, 4), Color.WHITE)
			n.draw_polyline(p, c, 1.6, true)

static func _spark(n: CanvasItem, at: Vector2, h: float, c: Color) -> void:
	for i in 3:
		n.draw_circle(at, h * (0.75 + i * 0.5), Color(c.lerp(Color.WHITE, 0.55), 0.3 - i * 0.08), true, -1.0, true)
	n.draw_circle(at, h * 0.72, Color.WHITE, true, -1.0, true)

## линия с переходом цвета и круглыми концами
static func line(n: CanvasItem, x0: float, x1: float, y: float, h: float, a: Color, b: Color) -> void:
	if x1 - x0 < 0.5:
		return
	n.draw_polyline_colors(PackedVector2Array([Vector2(x0, y), Vector2(x1, y)]), PackedColorArray([a, b]), h, true)
	if a.a > 0.7:   # у прозрачной круг просвечивал бы сквозь линию
		n.draw_circle(Vector2(x0, y), h * 0.5, a, true, -1.0, true)
	if b.a > 0.7:
		n.draw_circle(Vector2(x1, y), h * 0.5, b, true, -1.0, true)

static func _slant(n: CanvasItem, x0: float, x1: float, y: float, h: float, a: Color, b: Color) -> void:
	if x1 - x0 < 1.0:
		return
	var s := h * 0.35   # наклон
	var p := PackedVector2Array([Vector2(x0 + s, y - h * 0.5), Vector2(x1 + s, y - h * 0.5), Vector2(x1 - s, y + h * 0.5), Vector2(x0 - s, y + h * 0.5)])
	n.draw_polygon(p, PackedColorArray([a, b, b, a]))
	if a.a > 0.7:
		p.append(p[0])
		n.draw_polyline_colors(p, PackedColorArray([a, b, b, a, a]), 1.0, true)
		n.draw_line(Vector2(x0 + s * 0.7, y - h * 0.28), Vector2(x1 + s * 0.7, y - h * 0.28), Color(1, 1, 1, 0.4), 1.0, true)

# десять долек; неполная последняя — короче. full — где кончилась бы полная полоска
static func _bits(n: CanvasItem, x0: float, x1: float, full: float, y: float, h: float, a: Color, b: Color) -> void:
	var one := (full - x0) / 10.0
	for i in 10:
		var l := x0 + one * i
		var r := minf(l + one - h * 0.45, x1)
		if r - l < 1.0:
			break
		_slant(n, l, r, y, h, a.lerp(b, i / 10.0), a.lerp(b, (i + 1) / 10.0))
