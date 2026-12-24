class_name StationLook
extends PartKit
## ВИД ЗАПРАВКИ: американская, у шоссе, как в пятидесятых. Стоит вдоль дороги: ось X — вдоль, дорога со стороны −Z,
## (0,0,0) — середина площадки на земле. Большой навес на два ряда колонок, магазин с витринами и гаражом, неоновая
## вывеска на высоком столбе. Детали — part_kit.gd, те же два вида: гладкий и из кубиков.

const PAD := Vector2(26.0, 17.0)                    # площадка: вдоль дороги × вглубь, м
const PUMPS := Rect2(-7.5, -8.2, 15.0, 10.4)         # где наливается: x, z под навесом
const ROWS: Array[float] = [-5.0, -0.6]             # два ряда колонок (z)
var lamps: Array[OmniLight3D] = []
static var _done := {}   # все заправки одинаковы: собираем сетку один раз на вид

func build(realistic: bool, d: FuelDef) -> void:
	real = realistic
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	if not _done.has(real):
		_done[real] = _mesh()
	for m: ArrayMesh in _done[real]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		add_child(mi)
	_extras(d)

func _glow(k: String, c: Color, e: float) -> void:
	var m := _mat(k, c, 0.4)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e

func _mesh() -> Array:
	_mats = {}
	_mat("pad", Color(0.27, 0.27, 0.28), 0.95)
	_mat("walk", Color(0.46, 0.44, 0.41), 0.9)
	_mat("line", Color(0.88, 0.70, 0.22), 0.85)
	_mat("white", Color(0.66, 0.62, 0.54), 0.6)
	_mat("red", Color(0.74, 0.10, 0.08), 0.35)
	_mat("teal", Color(0.16, 0.52, 0.52), 0.45)
	_mat("chrome", Color(0.72, 0.73, 0.75), 0.2, 0.85)
	_mat("metal", Color(0.40, 0.40, 0.42), 0.45, 0.6)
	_mat("rust", Color(0.38, 0.21, 0.13), 0.95, 0.2)
	_mat("black", Color(0.04, 0.04, 0.045), 0.8)
	_mat("glass", Color(0.12, 0.20, 0.24), 0.1, 0.4)
	_glow("glow", Color(1.0, 0.88, 0.66), 0.7)
	_glow("neon", Color(1.0, 0.22, 0.16), 1.2)
	_glow("gold", Color(0.95, 0.58, 0.12), 0.5)
	var out := []
	# площадка с пологими краями: на неё въезжают, а не прыгают. Гладкая в обоих видах: по ней ездят
	_parts = []
	var px := PAD.x * 0.5
	var pz := PAD.y * 0.5
	_taper("pad", -px, px, -pz, pz, -0.5, -px + 0.4, px - 0.4, -pz + 0.4, pz - 0.4, 0.08, 0.02)
	for x: float in [-9.0, 9.0]:   # стрелки «сюда»
		_box("line", x - 0.10, x + 0.10, 0.075, 0.09, -5.4, -2.6, 0.0)
		for s: float in [-1.0, 1.0]:
			_hexa("line", [Vector3(x, 0.075, -2.2), Vector3(x + s * 0.7, 0.075, -3.2), Vector3(x + s * 0.7, 0.075, -3.5), Vector3(x, 0.075, -2.6),
				Vector3(x, 0.09, -2.2), Vector3(x + s * 0.7, 0.09, -3.2), Vector3(x + s * 0.7, 0.09, -3.5), Vector3(x, 0.09, -2.6)], 0.0)
	for k in 4:   # стоянка у магазина
		_box("line", 8.2 + float(k) * 1.4 - 0.05, 8.2 + float(k) * 1.4 + 0.05, 0.075, 0.09, 4.6, 7.8, 0.0)
	out.append(_smooth(_parts))
	# мелкое: колонки, бочки, автоматы
	_parts = []
	cube_m = 0.1
	for z: float in ROWS:
		for x: float in [-2.2, 2.2]:
			_pump(x, z)
	_shop_front()
	out.append(_smooth(_parts) if real else _cubes(_parts))
	# крупное: навес, магазин, вывеска
	_parts = []
	cube_m = 0.2
	for z: float in ROWS:
		_box("walk", -4.6, 4.6, 0.0, 0.24, z - 0.5, z + 0.5, 0.05)
	_canopy()
	_shop()
	_sign()
	out.append(_smooth(_parts) if real else _cubes(_parts))
	return out

# старая колонка с круглым фонарём наверху
func _pump(x: float, z: float) -> void:
	_box("chrome", x - 0.40, x + 0.40, 0.24, 0.38, z - 0.30, z + 0.30, 0.02)
	_box("red", x - 0.36, x + 0.36, 0.38, 1.32, z - 0.26, z + 0.26, 0.06)
	_box("white", x - 0.38, x + 0.38, 1.32, 1.92, z - 0.28, z + 0.28, 0.08)
	_box("chrome", x - 0.39, x + 0.39, 1.29, 1.35, z - 0.29, z + 0.29, 0.01)
	_cyl("chrome", Vector3(x, 1.97, z), Vector3.UP, 0.12, 0.12)
	_cyl("red", Vector3(x, 2.25, z), Vector3.BACK, 0.29, 0.10)
	_cyl("glow", Vector3(x, 2.25, z), Vector3.BACK, 0.23, 0.18)
	for s: float in [-1.0, 1.0]:
		_box("glass", x - 0.26, x + 0.26, 1.46, 1.78, z + s * 0.29 - 0.012, z + s * 0.29 + 0.012, 0.0)
		_box("chrome", x - 0.09, x + 0.09, 0.80, 1.12, z + s * 0.29 - 0.05, z + s * 0.29 + 0.05, 0.02)
		var pts: Array[Vector3] = [Vector3(x + 0.36, 1.25, z + s * 0.20), Vector3(x + 0.52, 0.90, z + s * 0.26), Vector3(x + 0.48, 0.52, z + s * 0.30), Vector3(x + 0.22, 0.44, z + s * 0.33), Vector3(x, 0.85, z + s * 0.34)]
		for k in pts.size() - 1:
			_beam("black", pts[k], pts[k + 1], 0.05)

func _canopy() -> void:
	for x: float in [-4.0, 4.0]:
		for z: float in ROWS:
			_box("white", x - 0.17, x + 0.17, 0.2, 5.0, z - 0.17, z + 0.17, 0.03)
			_box("red", x - 0.20, x + 0.20, 0.24, 1.1, z - 0.20, z + 0.20, 0.03)
	# плоская крыша с наклонным козырьком к дороге и полосами по краю
	_taper("white", -7.6, 7.6, -7.4, 1.6, 4.95, -8.4, 8.4, -8.2, 1.8, 5.75, 0.06)
	_taper("red", -7.92, 7.92, -7.75, 1.68, 5.16, -8.22, 8.22, -8.02, 1.76, 5.42, 0.02)
	_taper("teal", -8.24, 8.24, -8.03, 1.77, 5.46, -8.36, 8.36, -8.13, 1.80, 5.60, 0.02)
	_box("gold", -7.4, 7.4, 4.90, 4.97, -7.25, -7.12, 0.0)   # гирлянда лампочек по краю
	for z: float in ROWS:
		for x: float in [-5.8, 0.0, 5.8]:
			_box("glow", x - 0.9, x + 0.9, 4.89, 4.97, z + 1.1 - 0.16, z + 1.1 + 0.16, 0.0)
	# плавник посередине, как у старых машин
	_hexa("red", [Vector3(-0.2, 5.7, -8.0), Vector3(0.2, 5.7, -8.0), Vector3(0.2, 5.7, 0.8), Vector3(-0.2, 5.7, 0.8),
		Vector3(-0.2, 7.3, -8.6), Vector3(0.2, 7.3, -8.6), Vector3(0.2, 6.0, 0.2), Vector3(-0.2, 6.0, 0.2)], 0.04)

func _shop() -> void:
	# тротуар, стены (внутри пусто), крыша с парапетом
	_box("walk", -8.4, 7.2, 0.0, 0.2, 3.3, 8.3, 0.03)
	_box("white", -8.0, -7.7, 0.2, 3.8, 4.3, 8.1, 0.03)
	_box("white", 6.5, 6.8, 0.2, 3.8, 4.3, 8.1, 0.03)
	_box("white", -7.8, 6.6, 0.2, 3.8, 7.8, 8.1, 0.03)
	_box("teal", -7.8, 1.9, 0.2, 0.9, 4.3, 4.55, 0.02)
	_box("white", -7.8, 6.6, 2.95, 3.8, 4.3, 4.6, 0.02)
	_box("white", 1.7, 2.3, 0.2, 3.0, 4.3, 4.6, 0.02)
	_box("glass", -7.7, 1.7, 0.9, 2.95, 4.38, 4.5, 0.0)
	for x: float in [-5.4, -3.0, -0.9]:
		_box("chrome", x - 0.06, x + 0.06, 0.9, 2.95, 4.32, 4.52, 0.01)
	_box("walk", -7.9, 6.7, 3.7, 3.9, 4.4, 8.0, 0.0)
	# полоса-козырёк: красная с хромом, слева скруглённая башенка под вывеску
	_box("red", -8.3, 7.1, 3.35, 4.05, 3.7, 4.4, 0.05)
	_box("chrome", -8.34, 7.14, 3.28, 3.36, 3.66, 4.4, 0.01)
	_box("chrome", -8.34, 7.14, 4.04, 4.12, 3.66, 4.4, 0.01)
	_box("teal", -6.9, 0.9, 4.1, 5.3, 4.15, 4.5, 0.06)
	_box("neon", -7.0, 1.0, 5.3, 5.4, 4.12, 4.5, 0.0)
	# гараж: подъёмные ворота
	_box("red", 2.35, 6.45, 0.2, 2.95, 4.40, 4.52, 0.0)
	for k in 4:
		_box("white", 2.35, 6.45, 0.22 + float(k) * 0.7, 0.30 + float(k) * 0.7, 4.34, 4.42, 0.0)
	_box("glass", 2.7, 6.1, 1.75, 2.15, 4.34, 4.40, 0.0)

# у входа: дверь, лёд, газировка, бочки, покрышки
func _shop_front() -> void:
	_box("red", -0.85, 0.35, 0.2, 2.75, 4.26, 4.36, 0.02)
	_box("glass", -0.70, 0.20, 0.55, 2.60, 4.22, 4.28, 0.0)
	_box("chrome", 0.05, 0.12, 1.1, 1.7, 4.14, 4.22, 0.01)
	_box("red", -7.5, -6.5, 0.2, 2.15, 3.55, 4.25, 0.05)
	_box("glow", -7.4, -6.6, 1.25, 2.02, 3.51, 3.57, 0.0)
	_box("chrome", -7.4, -6.6, 0.55, 0.75, 3.50, 3.57, 0.01)
	_box("white", -5.9, -4.2, 0.2, 1.55, 3.45, 4.25, 0.06)
	_box("teal", -5.8, -4.3, 1.15, 1.40, 3.42, 3.47, 0.0)
	for q: Array in [["red", 7.55, 7.4], ["teal", 8.25, 7.55], ["rust", 7.85, 6.75]]:
		_cyl(q[0], Vector3(q[1], 0.52, q[2]), Vector3.UP, 0.30, 0.88)
	for k in 4:
		_cyl("black", Vector3(1.95 + 0.04 * float(k % 2), 0.32 + 0.22 * float(k), 3.75), Vector3.UP, 0.36, 0.2)

# Вывеска стоит поперёк дороги, чтобы её было видно издалека с обеих сторон
func _sign() -> void:
	var x := -11.6
	for z: float in [-7.3, -5.3]:
		_box("white", x - 0.13, x + 0.13, 0.0, 11.6, z - 0.13, z + 0.13, 0.02)
	_box("walk", x - 0.6, x + 0.6, 0.0, 0.45, -8.0, -4.6, 0.05)
	_box("chrome", x - 0.30, x + 0.30, 7.6, 10.4, -8.7, -3.9, 0.10)
	_box("red", x - 0.36, x + 0.36, 7.75, 10.25, -8.55, -4.05, 0.10)
	# цена
	_box("white", x - 0.24, x + 0.24, 5.9, 7.2, -8.1, -4.5, 0.05)
	_box("teal", x - 0.26, x + 0.26, 5.75, 5.92, -8.15, -4.45, 0.02)
	# стрелка с лампочками: сверху по дуге вниз, к колонкам
	var pts: Array[Vector2] = [Vector2(-8.6, 10.8), Vector2(-7.4, 11.6), Vector2(-5.6, 11.8), Vector2(-3.9, 11.2), Vector2(-3.0, 9.9), Vector2(-2.8, 8.3)]
	for k in pts.size() - 1:
		_beam("gold", Vector3(x, pts[k].y, pts[k].x), Vector3(x, pts[k + 1].y, pts[k + 1].x), 0.42)
	_hexa("gold", [Vector3(x - 0.2, 7.0, -2.85), Vector3(x + 0.2, 7.0, -2.85), Vector3(x + 0.2, 7.0, -2.65), Vector3(x - 0.2, 7.0, -2.65),
		Vector3(x - 0.2, 8.4, -3.65), Vector3(x + 0.2, 8.4, -3.65), Vector3(x + 0.2, 8.4, -1.85), Vector3(x - 0.2, 8.4, -1.85)], 0.02)
	# звезда на верхушке
	for k in 5:
		var a := TAU * float(k) / 5.0 + PI * 0.5
		var tip := Vector3(x, 12.9 + sin(a) * 1.0, -6.3 + cos(a) * 1.0)
		_cyl("neon", (tip + Vector3(x, 12.9, -6.3)) * 0.5, (tip - Vector3(x, 12.9, -6.3)).normalized(), 0.30, 1.0, 0.03)

func _extras(d: FuelDef) -> void:
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 1.1
	var o := 0.02 if real else 0.22   # кубики чуть выступают за гладкую деталь
	for s: float in [-1.0, 1.0]:
		var turn := s * PI * 0.5
		_text(d.sign_text, f, Vector3(-11.6 + s * (0.36 + o), 9.0, -6.3), turn, 2.0, 4.0, Color(1.0, 0.95, 0.82))
		_text(d.price_text, f, Vector3(-11.6 + s * (0.24 + o), 6.55, -6.3), turn, 0.75, 3.3, Color(0.70, 0.08, 0.06))
	_text(d.shop_text, f, Vector3(-3.0, 4.7, 4.15 - o), PI, 0.95, 7.2, Color(1.0, 0.92, 0.75))
	_text(d.open_text, f, Vector3(-4.2, 2.3, 4.36 - o), PI, 0.42, 1.9, Color(1.0, 0.35, 0.28))
	lamps.clear()
	for q: Array in [[Vector3(0, 4.4, -2.8), 15.0, Color(1.0, 0.88, 0.68), 1.0], [Vector3(-3.0, 3.0, 3.0), 8.0, Color(1.0, 0.45, 0.35), 0.5], [Vector3(-9.6, 8.5, -6.3), 10.0, Color(1.0, 0.55, 0.3), 0.6]]:
		var l := OmniLight3D.new()
		l.position = q[0]
		l.omni_range = q[1]
		l.light_color = q[2]
		l.light_energy = d.light * float(q[3])
		l.distance_fade_enabled = true
		l.distance_fade_begin = 80.0
		l.distance_fade_length = 20.0
		l.visible = false
		add_child(l)
		lamps.append(l)

# надпись высотой h, но не шире w
func _text(t: String, f: Font, at: Vector3, yaw: float, h: float, w: float, c: Color) -> void:
	if t == "":
		return
	var l := Label3D.new()
	l.text = t
	l.font = f
	l.font_size = 128
	l.outline_size = 0
	l.pixel_size = minf(h / 95.0, w / maxf(1.0, f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x))
	l.modulate = c
	l.shaded = false
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 320.0
	add_child(l)

## столкновения: [середина, размер]
static func solids() -> Array:
	var out := [[Vector3(0, -0.21, 0), Vector3(PAD.x - 0.4, 0.58, PAD.y - 0.4)], [Vector3(0, 5.35, -3.2), Vector3(16.4, 0.8, 9.8)],
		[Vector3(-0.6, 2.05, 6.2), Vector3(14.8, 3.9, 3.8)], [Vector3(-0.6, 0.1, 5.8), Vector3(15.6, 0.2, 5.0)],
		[Vector3(-3.0, 4.7, 4.32), Vector3(8.0, 1.2, 0.4)], [Vector3(-5.85, 1.1, 3.88), Vector3(3.4, 1.9, 0.8)],
		[Vector3(1.97, 0.6, 3.75), Vector3(0.72, 0.9, 0.72)], [Vector3(7.9, 0.5, 7.2), Vector3(1.3, 1.0, 1.4)],
		[Vector3(-11.6, 5.8, -7.3), Vector3(0.28, 11.6, 0.28)], [Vector3(-11.6, 5.8, -5.3), Vector3(0.28, 11.6, 0.28)],
		[Vector3(-11.6, 0.22, -6.3), Vector3(1.2, 0.45, 3.4)], [Vector3(-11.6, 8.2, -6.3), Vector3(0.7, 4.4, 4.6)]]
	for z: float in ROWS:
		out.append([Vector3(0, 0.12, z), Vector3(9.2, 0.24, 1.0)])
		for s: float in [-1.0, 1.0]:
			out.append([Vector3(s * 2.2, 1.2, z), Vector3(0.8, 2.1, 0.6)])
			out.append([Vector3(s * 4.0, 2.5, z), Vector3(0.36, 5.0, 0.36)])
	return out
