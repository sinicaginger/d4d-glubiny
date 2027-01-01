class_name LightMotes
extends Control
## ТОЧКИ СВЕТА И ПЕРЬЯ в светлом меню (config/ui_look.tres → motes, feathers): медленно всплывают, перья кружат вниз.
## Всё рисует сам, картинок нет. place — чьё место: прежний вид — ничего не рисуется.

var place := "menu"
var _p: Array = []      # [x, y, размер, скорость, фаза]
var _f: Array = []
var _rnd := RandomNumberGenerator.new()
var _dot: GradientTexture2D

func _init(where := "menu") -> void:
	place = where
	name = "Motes"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_meta("look_self", false)
	_rnd.seed = 7
	_dot = GradientTexture2D.new()
	_dot.width = 32
	_dot.height = 32
	_dot.fill = GradientTexture2D.FILL_RADIAL
	_dot.fill_from = Vector2(0.5, 0.5)
	_dot.fill_to = Vector2(1.0, 0.5)
	_dot.gradient = Gradient.new()
	_dot.gradient.offsets = PackedFloat32Array([0.0, 0.16, 0.3, 1.0])
	_dot.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	var d := UiLook.def()
	var on := UiLook.mode(place) != UiLook.OLD
	var n := d.motes if on else 0
	var fn := d.feathers if on else 0
	if n == 0 and fn == 0 and _p.is_empty() and _f.is_empty():
		return
	while _p.size() < n:
		_p.append([_rnd.randf(), _rnd.randf(), pow(_rnd.randf(), 2.5), _rnd.randf_range(0.4, 1.0), _rnd.randf() * TAU])
	_p.resize(n)
	while _f.size() < fn:
		_f.append([_rnd.randf(), _rnd.randf(), _rnd.randf_range(0.75, 1.3), _rnd.randf_range(0.5, 1.0), _rnd.randf() * TAU])
	_f.resize(fn)
	dt = minf(dt, 0.1)
	for m: Array in _p:
		m[4] += dt * 0.7
		m[1] = fposmod(m[1] - dt * 0.012 * m[3] + 0.05, 1.1) - 0.05
		m[0] += sin(m[4]) * dt * 0.006
	for m: Array in _f:
		m[4] += dt * 0.55 * m[3]
		m[1] = fposmod(m[1] + dt * 0.016 * m[3] + 0.1, 1.2) - 0.1
		m[0] = fposmod(m[0] + cos(m[4]) * dt * 0.025 + dt * 0.004 + 0.1, 1.2) - 0.1
	queue_redraw()

func _draw() -> void:
	var d := UiLook.def()
	for m: Array in _p:
		var r := lerpf(3.0, 13.0, m[2]) * d.mote_size
		var a := (0.55 + 0.45 * sin(m[4] * 1.7)) * lerpf(0.95, 0.5, m[2])
		draw_texture_rect(_dot, Rect2(Vector2(m[0], m[1]) * size - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, a))
	for m: Array in _f:
		draw_set_transform(Vector2(m[0], m[1]) * size, sin(m[4]) * 0.6 + 0.95, Vector2(m[2] * (0.8 + 0.2 * cos(m[4] * 0.9)), m[2]) * 1.35)
		_feather()
	draw_set_transform(Vector2.ZERO)

# перо: изогнутый стержень, два опахала с вырезами, пушок у основания
func _feather() -> void:
	var n := 16
	var spine := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		spine.append(Vector2(sin(t * 1.5) * 11.0 - 4.0, lerpf(-44.0, 40.0, t)))
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in n - 2:
			var t := float(i) / (n - 3)
			var w := sin(pow(t, 0.62) * PI) * (16.0 if side < 0.0 else 11.0)
			if i in [6, 10] and side < 0.0 or i == 8 and side > 0.0:
				w *= 0.62   # вырез
			pts.append(spine[i] + Vector2(side * w, -w * 0.35))
			cols.append(Color(0.9, 0.94, 1.0, 0.5))
		for i in range(n - 3, -1, -1):
			pts.append(spine[i])
			cols.append(Color(1, 1, 1, 0.92))
		for i in n - 3:   # полосками: так контур может быть любым
			var j := pts.size() - 1 - i
			draw_polygon(PackedVector2Array([pts[i], pts[i + 1], pts[j - 1], pts[j]]), PackedColorArray([cols[i], cols[i + 1], cols[j - 1], cols[j]]))
			draw_line(pts[i + 1], spine[i + 1] + Vector2(0, 3), Color(0.6, 0.7, 0.92, 0.28), 0.8, true)
	for k in 5:
		draw_line(spine[n - 3], spine[n - 3] + Vector2((k - 2) * 3.2, 5.0 - absf(k - 2)), Color(1, 1, 1, 0.55), 1.0, true)
	draw_polyline(spine, Color(1, 1, 1, 0.95), 1.4, true)
