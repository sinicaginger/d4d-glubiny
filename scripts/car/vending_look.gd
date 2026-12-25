class_name VendingLook
extends PartKit
## ВИД СТАРОГО АВТОМАТА: лицом к −Z, (0,0,0) — середина низа. Три корпуса (VendingDef.shape), надписи и цвета — из config/vending.
## Детали — part_kit.gd, те же два вида: гладкий и из кубиков.

const SIZE := Vector3(0.95, 1.9, 0.75)
var lamp: OmniLight3D
var dead := false        # сломан: не светится
var blink := false       # лампа мигает
var phase := 0.0
var _glows: Array[StandardMaterial3D] = []
var _signs: Array[Label3D] = []
var _light := 0.0
static var _done := {}   # одинаковые автоматы делят сетку
static var _skins := {}  # картинки облезлой краски

static func forget() -> void:
	_done.clear()
	_skins.clear()

func build(d: VendingDef, side: RoadsideDef, realistic: bool) -> void:
	real = realistic
	_light = side.light
	if d.own_model != null:
		add_child(d.own_model.instantiate())
	else:
		var key := [d.resource_path, real]
		if not _done.has(key):
			_done[key] = _mesh(d, side.wear)
		var mi := MeshInstance3D.new()
		mi.mesh = _done[key]
		mi.visibility_range_end = 260.0
		add_child(mi)
		for i in mi.mesh.get_surface_count():   # лампа у каждого своя: один мигает, другой погас
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m.emission_enabled:
				m = m.duplicate()
				mi.set_surface_override_material(i, m)
				_glows.append(m)
		_labels(d)
	lamp = OmniLight3D.new()
	lamp.position = Vector3(0, 1.45, -1.0)
	lamp.omni_range = 5.5
	lamp.light_color = d.glow
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 60.0
	lamp.distance_fade_length = 20.0
	add_child(lamp)
	shine(false, 1.0)

## k — сколько света сейчас (мигание), 0…1
func shine(night: bool, k: float) -> void:
	if dead:
		k = 0.0
	lamp.light_energy = _light * k
	lamp.visible = night and _light > 0.0 and k > 0.02
	for m: StandardMaterial3D in _glows:
		m.emission_energy_multiplier = (0.75 if night else 0.3) * k
	for l: Label3D in _signs:   # надписи не освещаются сами: ночью на тёмном автомате их почти не видно
		l.modulate.a = 1.0 if not night else lerpf(0.25, 1.0, k)

# ───── краска ─────

# Краска, выцветшая и облезлая до ржавчины: картинка готовится один раз на цвет
func _paint(k: String, c: Color, rough: float, wear: float, seed_i := 1) -> void:
	var m := _mat(k, c, rough)
	if not real or wear <= 0.0:
		return
	var key := [c, wear, seed_i]
	if not _skins.has(key):
		var ns := FastNoiseLite.new()
		ns.seed = seed_i
		ns.frequency = 0.022
		ns.fractal_octaves = 5
		var n := 128
		var src := ns.get_seamless_image(n, n)
		ns.seed = seed_i + 7
		ns.frequency = 0.008
		var fade := ns.get_seamless_image(n, n)
		var img := Image.create(n, n, true, Image.FORMAT_RGB8)
		var edge := lerpf(1.0, 0.6, wear)
		for y in n:
			for x in n:
				var v := src.get_pixel(x, y).r
				var o := c.lerp(Color(0.62, 0.58, 0.52), fade.get_pixel(x, y).r * 0.3 * wear)
				o = o.darkened((1.0 - v) * 0.25 * wear)
				o = o.lerp(Color(0.24, 0.115, 0.06).lightened(v * 0.12), smoothstep(edge, edge + 0.05, v))
				img.set_pixel(x, y, o)
		img.generate_mipmaps()
		_skins[key] = ImageTexture.create_from_image(img)
	m.albedo_color = Color.WHITE
	m.albedo_texture = _skins[key]
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.9

# ───── корпуса ─────

func _mesh(d: VendingDef, wear: float) -> ArrayMesh:
	_mats = {}
	_parts = []
	cube_m = 0.05
	_paint("body", d.body, 0.45, wear, 3)
	_paint("trim", d.trim, 0.55, wear * 0.7, 11)
	_paint("foot", Color(0.16, 0.15, 0.15), 0.8, wear, 5)
	_mat("chrome", Color(0.66, 0.66, 0.67), 0.28, 0.8)
	_mat("black", Color(0.03, 0.03, 0.035), 0.7)
	_mat("glass", Color(0.05, 0.08, 0.09), 0.08, 0.3)
	_glow("glow", d.trim.lerp(d.glow, 0.5), 0.3)
	_glow("lit", d.glow.darkened(0.45), 0.3)
	_box("foot", -0.42, 0.42, 0.0, 0.12, -0.30, 0.34, 0.01)
	match d.shape:
		1: _snacks()
		2: _coffee()
		_: _bottles(d)
	return _smooth(_parts) if real else _cubes(_parts)

# круглый верх с вывеской, слева узкая дверца: из ячеек торчат пробки
func _bottles(d: VendingDef) -> void:
	_box("body", -0.46, 0.46, 0.10, 1.44, -0.34, 0.36, 0.06)
	_cyl("body", Vector3(0, 1.43, 0.01), Vector3.BACK, 0.46, 0.70)
	_cyl("chrome", Vector3(0, 1.45, -0.345), Vector3.BACK, 0.41, 0.03)
	_cyl("glow", Vector3(0, 1.45, -0.36), Vector3.BACK, 0.375, 0.04)
	_box("body", -0.43, 0.43, 0.95, 1.235, -0.39, -0.30, 0.02)   # перемычка: низ круга срезан
	_box("chrome", -0.44, 0.44, 1.225, 1.255, -0.40, -0.30, 0.005)
	_box("chrome", -0.40, -0.13, 0.30, 1.17, -0.40, -0.33, 0.015)
	_box("lit", -0.37, -0.16, 0.33, 1.14, -0.408, -0.38, 0.0)
	_mat("cap", d.sign_color.lightened(0.15), 0.35, 0.3)
	for k in 6:
		var y := 0.40 + float(k) * 0.135
		if real:
			_cyl("black", Vector3(-0.265, y, -0.410), Vector3.BACK, 0.052, 0.012)
		_cyl("cap", Vector3(-0.265, y, -0.425), Vector3.BACK, 0.034, 0.035)
	_box("chrome", -0.12, -0.095, 0.55, 0.95, -0.45, -0.42, 0.005)   # ручка дверцы
	_box("trim", -0.05, 0.40, 0.52, 0.90, -0.355, -0.33, 0.02)
	_coins(0.24, 1.07)
	_box("chrome", 0.0, 0.36, 0.20, 0.42, -0.375, -0.33, 0.015)
	_box("black", 0.03, 0.33, 0.23, 0.39, -0.385, -0.36, 0.0)

func _coins(x: float, y: float) -> void:
	_box("chrome", x - 0.13, x + 0.13, y - 0.085, y + 0.085, -0.425, -0.35, 0.015)
	_box("black", x - 0.07, x - 0.055, y - 0.035, y + 0.045, -0.430, -0.42, 0.0)
	_cyl("black", Vector3(x + 0.05, y + 0.01, -0.427), Vector3.BACK, 0.028, 0.012)

# полки за стеклом
func _snacks() -> void:
	_box("body", -0.47, 0.47, 0.10, 1.88, -0.12, 0.36, 0.03)
	_box("body", -0.47, -0.40, 0.10, 1.88, -0.36, -0.10, 0.02)
	_box("body", 0.18, 0.47, 0.10, 1.88, -0.36, -0.10, 0.02)
	_box("body", -0.42, 0.20, 0.10, 0.52, -0.36, -0.10, 0.02)
	_box("body", -0.42, 0.20, 1.54, 1.88, -0.36, -0.10, 0.02)
	_box("chrome", -0.45, 0.45, 1.555, 1.845, -0.385, -0.35, 0.015)
	_box("glow", -0.42, 0.42, 1.585, 1.815, -0.395, -0.37, 0.0)
	_box("lit", -0.40, 0.18, 0.52, 1.54, -0.135, -0.115, 0.0)
	for q: Array in [[-0.42, -0.385, 0.50, 1.56], [0.155, 0.19, 0.50, 1.56]]:
		_box("chrome", q[0], q[1], q[2], q[3], -0.375, -0.345, 0.005)
	for q: Array in [[0.50, 0.535], [1.525, 1.56]]:
		_box("chrome", -0.42, 0.19, q[0], q[1], -0.375, -0.345, 0.005)
	var cs: Array[Color] = [Color(0.78, 0.14, 0.08), Color(0.92, 0.66, 0.10), Color(0.12, 0.40, 0.55), Color(0.24, 0.48, 0.18), Color(0.85, 0.40, 0.08), Color(0.55, 0.16, 0.36)]
	for i in cs.size():
		_mat("p%d" % i, cs[i], 0.35)
	for r in 4:
		var y := 0.56 + float(r) * 0.245
		_box("chrome", -0.395, 0.165, y - 0.018, y, -0.33, -0.13, 0.0)
		for k in 4:
			if (r * 5 + k * 3) % 11 == 4:
				continue   # это уже купили
			var x := -0.325 + float(k) * 0.14
			var h := 0.15 + 0.03 * float((r + k * 2) % 3)
			var m := "p%d" % ((r * 2 + k + int(r == 2)) % cs.size())
			_box(m, x - 0.052, x + 0.052, y, y + h, -0.29, -0.20, 0.015)
			_box("trim", x - 0.035, x + 0.035, y + h * 0.42, y + h * 0.7, -0.296, -0.285, 0.0)
	_coins(0.325, 1.33)
	for r in 4:
		for k in 2:
			_box("trim", 0.255 + 0.08 * k, 0.315 + 0.08 * k, 0.94 + 0.065 * r, 0.985 + 0.065 * r, -0.375, -0.35, 0.006)
	_box("chrome", -0.34, 0.12, 0.22, 0.42, -0.375, -0.33, 0.015)
	_box("black", -0.31, 0.09, 0.25, 0.39, -0.385, -0.36, 0.0)

# вывеска с чашкой, ряд кнопок и окошко со стаканчиком
func _coffee() -> void:
	_box("body", -0.45, 0.45, 0.10, 1.84, -0.12, 0.36, 0.04)
	_box("body", -0.45, 0.45, 1.02, 1.84, -0.35, -0.08, 0.04)
	_box("body", -0.45, 0.45, 0.10, 0.62, -0.35, -0.08, 0.03)
	_box("body", -0.45, -0.18, 0.60, 1.04, -0.35, -0.08, 0.0)
	_box("body", 0.18, 0.45, 0.60, 1.04, -0.35, -0.08, 0.0)
	_box("chrome", -0.41, 0.41, 1.14, 1.79, -0.375, -0.33, 0.02)
	_box("glow", -0.38, 0.38, 1.17, 1.76, -0.385, -0.36, 0.0)
	# чашка на вывеске
	_taper("body", -0.09, 0.09, -0.40, -0.38, 1.24, -0.13, 0.13, -0.40, -0.38, 1.42, 0.0)
	_box("body", 0.12, 0.19, 1.38, 1.405, -0.40, -0.38, 0.0)
	_box("body", 0.165, 0.19, 1.30, 1.40, -0.40, -0.38, 0.0)
	_box("body", 0.10, 0.19, 1.29, 1.315, -0.40, -0.38, 0.0)
	_box("body", -0.17, 0.17, 1.205, 1.225, -0.40, -0.38, 0.0)
	# окошко
	_box("lit", -0.18, 0.18, 0.62, 1.02, -0.135, -0.115, 0.0)
	_box("chrome", -0.18, 0.18, 0.60, 0.635, -0.36, -0.10, 0.005)
	_box("chrome", -0.05, 0.05, 0.94, 1.02, -0.27, -0.17, 0.01)
	_cyl("trim", Vector3(0, 0.70, -0.22), Vector3.UP, 0.040, 0.13, 0.056)
	_coins(0.315, 0.90)
	for k in 4:
		_box("trim", -0.385, -0.24, 0.68 + 0.08 * k, 0.735 + 0.08 * k, -0.37, -0.34, 0.008)
	_box("trim", -0.36, 0.36, 0.24, 0.50, -0.365, -0.34, 0.015)

func _labels(d: VendingDef) -> void:
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 1.0
	var o := 0.006 if real else 0.05   # кубики чуть выступают за гладкую деталь
	var ink := d.sign_color
	match d.shape:
		1:
			_text(d.sign_text, f, Vector3(0, 1.70, -0.396 - o), PI, 0.17, 0.72, ink)
		2:
			_text(d.sign_text, f, Vector3(0, 1.61, -0.386 - o), PI, 0.19, 0.62, ink)
			_text(d.small_text, f, Vector3(0, 0.37, -0.366 - o), PI, 0.10, 0.60, ink)
		_:
			_text(d.sign_text, f, Vector3(0, 1.50, -0.381 - o), PI, 0.24, 0.62, ink)
			_text(d.small_text, f, Vector3(0.175, 0.71, -0.356 - o), PI, 0.10, 0.38, ink)
	for ch in get_children():
		if ch is Label3D:
			(ch as Label3D).visibility_range_end = 70.0
			_signs.append(ch)
