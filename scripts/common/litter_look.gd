class_name LitterLook
extends PartKit
## ВИД МУСОРА И БАКА. Два вида, как у машины: гладкий мятый (real) и из кубиков. Размеры настоящие (банка 12 см),
## увеличивает их config/litter.tres → size. Вещь лежит на земле низом, середина — в начале координат.

const VARIANTS := 4   # сколько по-разному мятых вещей одного вида

var _st := {}         # материал → SurfaceTool
var _rng := RandomNumberGenerator.new()

func make(d: LitterKindDef, variant: int, realistic: bool) -> ArrayMesh:
	real = realistic
	_rng.seed = hash("%d#%d" % [d.shape, variant])
	var c := d.colors[variant % d.colors.size()] if not d.colors.is_empty() else Color.WHITE
	return _crumpled(d, c) if real else _blocky(d, c)

# ───── ГЛАДКИЙ ВИД: гранёные мятые вещи ─────

func _crumpled(d: LitterKindDef, c: Color) -> ArrayMesh:
	_st = {}
	match d.shape:
		0: _can(c, d.color2)
		1: _bottle(c, d.color2)
		2: _bag(c)
		3: _cup(c, d.color2)
		4: _food_box(c, d.color2)
		_: _vial(c, d.color2)
	var low := INF
	for k: String in _st:
		for t: Array in _st[k]:
			for i in 3:
				low = minf(low, (t[i] as Vector3).y)
	var mesh := ArrayMesh.new()
	for k: String in _st:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t: Array in _st[k]:
			s.set_color(t[3])
			s.set_normal(((t[2] as Vector3) - (t[0] as Vector3)).cross((t[1] as Vector3) - (t[0] as Vector3)).normalized())
			for i in 3:
				s.add_vertex((t[i] as Vector3) - Vector3(0, low, 0))
		s.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _skin(k, d.glow))
	return mesh

func _skin(k: String, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.8
	match k:
		"metal":
			m.metallic = 0.55
			m.roughness = 0.38
		"clear":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.18
		"glow":
			m.emission_enabled = glow > 0.0
			m.emission = Color(1.0, 0.62, 0.3)
			m.emission_energy_multiplier = glow
	return m

func _face3(k: String, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	if not _st.has(k):
		_st[k] = []
	(_st[k] as Array).append([a, b, c, col])

func _face4(k: String, a: Vector3, b: Vector3, c: Vector3, e: Vector3, col: Color) -> void:
	_face3(k, a, b, c, col)
	_face3(k, a, c, e, col)

# тело вращения вдоль оси X: кольца [x, радиус, материал и цвет полосы до следующего кольца]; bend мнёт каждую точку
func _turned(rings: Array, n: int, bend: Callable, cap0 := true, cap1 := true) -> void:
	var pts: Array = []
	for r: Array in rings:
		var row := PackedVector3Array()
		for k in n:
			var a := TAU * float(k) / float(n)
			row.append(bend.call(Vector3(r[0], sin(a) * float(r[1]), cos(a) * float(r[1]))))
		pts.append(row)
	for i in rings.size() - 1:
		for k in n:
			var q := (k + 1) % n
			_face4(rings[i][2], pts[i][k], pts[i + 1][k], pts[i + 1][q], pts[i][q], rings[i][3])
	for e: Array in [[cap0, 0, false], [cap1, rings.size() - 1, true]]:
		if not e[0]:
			continue
		var row: PackedVector3Array = pts[e[1]]
		var mid := Vector3.ZERO
		for v: Vector3 in row:
			mid += v / float(n)
		for k in n:
			var a := row[k]
			var b := row[(k + 1) % n]
			var r: Array = rings[mini(int(e[1]), rings.size() - 2)]
			_face3(r[2], mid, b if e[2] else a, a if e[2] else b, r[3])

func _shake(k: float) -> Vector3:
	return Vector3(_rng.randf_range(-k, k), _rng.randf_range(-k, k), _rng.randf_range(-k, k))

func _can(c: Color, band: Color) -> void:
	var tin := Color(0.74, 0.75, 0.77)
	var press := _rng.randf_range(0.45, 0.75)   # насколько смята посередине
	var turn := _rng.randf() * TAU
	var kink := _rng.randf_range(-0.9, 0.9)
	var short := _rng.randf_range(0.72, 0.95)
	var bend := func(p: Vector3) -> Vector3:
		var m := exp(-pow(p.x / 0.024, 2.0))
		var q := Vector2(p.y, p.z).rotated(turn)
		q.x *= 1.0 - press * m
		q.y *= 1.0 + 0.28 * press * m
		q = q.rotated(-turn)
		var b := absf(p.x) * kink * 0.35
		return Vector3(p.x * short, q.x + b, q.y) + _shake(0.0035 * (1.0 if absf(p.x) < 0.052 else 0.2))
	var rows := [[-0.061, 0.025, "metal", tin], [-0.055, 0.033, "metal", c]]
	for x: float in [-0.036, -0.018, 0.0, 0.018, 0.036]:
		rows.append([x, 0.033, "metal", band if x == -0.018 or x == 0.0 else c])
	rows.append([0.055, 0.033, "metal", tin])
	rows.append([0.061, 0.026, "metal", tin])
	_turned(rows, 12, bend)

func _bottle(c: Color, label: Color) -> void:
	var glass := Color(c, 0.5)
	var press := _rng.randf_range(0.3, 0.6)
	var kink := _rng.randf_range(-0.12, 0.12)
	var bend := func(p: Vector3) -> Vector3:
		var m := exp(-pow((p.x + 0.02) / 0.05, 2.0))
		return Vector3(p.x, p.y * (1.0 - press * m), p.z * (1.0 + 0.25 * press * m) + kink * p.x) + _shake(0.004 if p.x < 0.07 else 0.0)
	var rows := [[-0.115, 0.024, "clear", glass], [-0.108, 0.034, "clear", glass], [-0.075, 0.036, "clear", glass], [-0.045, 0.034, "matte", label],
		[-0.015, 0.035, "matte", label], [0.015, 0.034, "clear", glass], [0.045, 0.036, "clear", glass], [0.075, 0.028, "clear", glass],
		[0.095, 0.015, "clear", glass], [0.108, 0.014, "matte", label.darkened(0.15)], [0.109, 0.018, "matte", label.darkened(0.15)], [0.124, 0.018, "matte", label.darkened(0.15)]]
	_turned(rows, 12, bend)

# пакет: сплющенный мешок в складках и две ручки
func _bag(c: Color) -> void:
	var film := Color(c, 0.86)
	var n := 14
	var h := 7
	var ns := FastNoiseLite.new()
	ns.seed = _rng.randi() % 10000
	ns.frequency = 5.0
	var tall := _rng.randf_range(0.75, 1.15)
	var at := func(i: int, k: int) -> Vector3:
		var v := float(i) / float(h)
		var a := TAU * float(k % n) / float(n)
		var r := 0.15 * sin(clampf(v * 0.86 + 0.14, 0.0, 1.0) * PI) + 0.012
		var p := Vector3(cos(a) * r * 1.15, 0.17 * v * tall, sin(a) * r * 0.85)
		var out := Vector3(cos(a), 0.35, sin(a))
		return p + out * (ns.get_noise_3dv(p * 3.0) * 0.075 + (0.012 if k % 2 == 0 else -0.012)) * (0.35 + v * 0.65) + Vector3(0.05 * v * v, 0, 0)
	for i in h:
		for k in n:
			var shade := film.darkened(0.10 * float((i + k) % 2))
			shade.a = film.a
			_face4("clear" if (i + k) % 5 == 0 else "matte", at.call(i, k), at.call(i + 1, k), at.call(i + 1, k + 1), at.call(i, k + 1), shade if (i + k) % 5 == 0 else Color(shade, 1.0))
	var top := Vector3(0.05, 0.165 * tall, 0)
	for s: float in [-1.0, 1.0]:   # ручки
		var o := top + Vector3(0, -0.01, s * 0.03)
		var arc: Array[Vector3] = [o + Vector3(-0.045, 0, 0), o + Vector3(-0.035, 0.05, s * 0.02), o + Vector3(0.01, 0.075, s * 0.045), o + Vector3(0.05, 0.045, s * 0.03), o + Vector3(0.05, 0, 0)]
		for k in arc.size() - 1:
			_face4("matte", arc[k], arc[k + 1], arc[k + 1] + Vector3(0, -0.004, s * 0.022), arc[k] + Vector3(0, -0.004, s * 0.022), Color(c, 1.0))

func _cup(c: Color, lid: Color) -> void:
	var press := _rng.randf_range(0.15, 0.5)
	var bend := func(p: Vector3) -> Vector3:
		var m := exp(-pow((p.x - 0.01) / 0.03, 2.0))
		return Vector3(p.x, p.y * (1.0 - press * m), p.z * (1.0 + 0.2 * press * m)) + _shake(0.002)
	_turned([[-0.065, 0.026, "matte", c], [-0.035, 0.029, "matte", c], [-0.01, 0.032, "matte", c.lerp(lid, 0.75)], [0.012, 0.034, "matte", c.lerp(lid, 0.75)],
		[0.03, 0.036, "matte", c], [0.058, 0.039, "matte", lid], [0.059, 0.043, "matte", lid], [0.068, 0.043, "matte", lid], [0.072, 0.036, "matte", lid], [0.0725, 0.03, "matte", lid]], 14, bend)
	var a := Vector3(0.07, 0.0, 0.004)
	var b := Vector3(0.115, _rng.randf_range(0.0, 0.02), 0.012)
	var e := b + Vector3(0.028, -0.012, _rng.randf_range(-0.03, 0.03))
	for q: Array in [[a, b], [b, e]]:
		for w: Vector3 in [Vector3(0, 0.0035, 0), Vector3(0, 0, 0.0035)]:
			_face4("matte", q[0] - w, q[1] - w, q[1] + w, q[0] + w, Color(0.92, 0.9, 0.86))

# раскрытая коробка: дно с бортами и откинутая крышка
func _food_box(c: Color, spot: Color) -> void:
	var tilt := _rng.randf_range(1.9, 2.6)
	var hinge := Vector3(0, 0.045, -0.08)
	for part in 2:
		var xf := Transform3D()
		if part == 1:
			xf = Transform3D(Basis(Vector3.RIGHT, -tilt), hinge) * Transform3D(Basis(), -hinge) * Transform3D(Basis(Vector3.BACK, PI), Vector3(0, 0.09, 0))
		var lo: Array[Vector3] = []
		var hi: Array[Vector3] = []
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			lo.append(xf * (Vector3(q.x * 0.068, 0, q.y * 0.066) + _shake(0.005)))
			hi.append(xf * (Vector3(q.x * 0.082, 0.045, q.y * 0.08) + _shake(0.007)))
		_face4("matte", lo[0], lo[1], lo[2], lo[3], c.darkened(0.08))
		for k in 4:
			_face4("matte", lo[k], hi[k], hi[(k + 1) % 4], lo[(k + 1) % 4], c.darkened(0.05 * float(k % 2)))
		if part == 0:   # пятно соуса
			var m := xf * Vector3(_rng.randf_range(-0.02, 0.02), 0.003, 0.0)
			for k in 7:
				var a0 := TAU * float(k) / 7.0
				var a1 := TAU * float(k + 1) / 7.0
				_face3("matte", m, m + Vector3(cos(a0), 0, sin(a0)) * 0.032, m + Vector3(cos(a1), 0, sin(a1)) * 0.032, spot)

# пузырёк из-под радости: стекло, металлические колпачки, на донышке ещё светится
func _vial(c: Color, cap: Color) -> void:
	var same := func(p: Vector3) -> Vector3: return p
	var glass := Color(0.8, 0.92, 0.95, 0.35)
	_turned([[-0.075, 0.02, "metal", cap], [-0.072, 0.026, "metal", cap], [-0.05, 0.026, "metal", cap], [-0.049, 0.02, "metal", cap]], 12, same)
	_turned([[-0.05, 0.021, "clear", glass], [0.045, 0.021, "clear", glass]], 12, same, false, false)
	_turned([[0.045, 0.022, "metal", cap], [0.046, 0.026, "metal", cap], [0.06, 0.026, "metal", cap], [0.064, 0.01, "metal", cap], [0.085, 0.007, "metal", cap]], 12, same)
	var rows: Array = []
	for i in 5:
		rows.append([-0.049 + 0.018 * float(i), 0.016 - 0.0028 * float(i), "glow", c])
	_turned(rows, 8, func(p: Vector3) -> Vector3: return Vector3(p.x, minf(p.y, 0.004) - 0.003, p.z))

# ───── ИЗ КУБИКОВ ─────

func _blocky(d: LitterKindDef, c: Color) -> ArrayMesh:
	_mats = {}
	_parts = []
	cube_m = 0.02
	var c2 := d.color2
	_mat("tin", Color(0.74, 0.75, 0.77), 0.4, 0.5)
	_mat("a", c, 0.6)
	_mat("b", c2, 0.7)
	_mat("light", c.lightened(0.35), 0.7)
	if d.glow > 0.0:
		var g := _mat("glow", c, 0.4)
		g.emission_enabled = true
		g.emission = c
		g.emission_energy_multiplier = d.glow
	var k := _rng.randf_range(-0.02, 0.02)
	match d.shape:
		0:
			_box("tin", -0.08, -0.06, 0.0, 0.06, -0.03, 0.03)
			_box("a", -0.06, -0.02, 0.0, 0.08, -0.04, 0.04)
			_box("b", -0.02, 0.02, 0.0, 0.04, -0.04 + k, 0.04 + k)
			_box("a", 0.02, 0.06, 0.0, 0.08, -0.04 + k, 0.04 + k)
			_box("tin", 0.06, 0.08, 0.0, 0.06, -0.03 + k, 0.03 + k)
		1:
			_box("light", -0.12, -0.04, 0.0, 0.08, -0.04, 0.04)
			_box("b", -0.04, 0.02, 0.0, 0.06, -0.04, 0.04)
			_box("a", 0.02, 0.08, 0.0, 0.08, -0.04, 0.04)
			_box("a", 0.08, 0.10, 0.02, 0.06, -0.02, 0.02)
			_box("b", 0.10, 0.14, 0.02, 0.06, -0.02, 0.02)
		2:
			# завязанный узлом: круглый низ, складки через слой, перехват и два уха
			var lay := [0.09, 0.13, 0.14, 0.13, 0.12, 0.09, 0.06, 0.03]
			for i in lay.size():
				var w: float = lay[i]
				var o := Vector2(_rng.randf_range(-0.012, 0.012), _rng.randf_range(-0.012, 0.012))
				var y := 0.02 * float(i)
				var m := "light" if i % 3 == 1 else "a"
				_box(m, o.x - w, o.x + w, y, y + 0.02, o.y - w * 0.55, o.y + w * 0.55)
				_box(m, o.x - w * 0.6, o.x + w * 0.6, y, y + 0.02, o.y - w * 0.85, o.y + w * 0.85)
			for q: float in [-1.0, 1.0]:
				_box("a", minf(0.0, q * 0.06), maxf(0.0, q * 0.06), 0.16, 0.18, -0.01, 0.01)
				_box("light", minf(q * 0.04, q * 0.08), maxf(q * 0.04, q * 0.08), 0.18, 0.22, -0.02 + k, 0.0 + k)
		3:
			_box("a", -0.08, -0.02, 0.0, 0.06, -0.03, 0.03)
			_box("b", -0.02, 0.02, 0.0, 0.08, -0.04, 0.04)
			_box("a", 0.02, 0.06, 0.0, 0.08, -0.04, 0.04)
			_box("b", 0.06, 0.08, 0.0, 0.10, -0.05, 0.05)
			_box("light", 0.08, 0.14, 0.04, 0.06, 0.0, 0.02)
		4:
			_box("a", -0.08, 0.08, 0.0, 0.02, -0.08, 0.08)
			for s: float in [-1.0, 1.0]:
				_box("light", minf(s * 0.08, s * 0.10), maxf(s * 0.08, s * 0.10), 0.0, 0.06, -0.10, 0.10)
			_box("light", -0.08, 0.08, 0.0, 0.06, 0.08, 0.10)
			_box("light", -0.10, 0.10, 0.02, 0.20, -0.12, -0.10)
			_box("b", -0.04, 0.02, 0.02, 0.04, -0.02, 0.04)
		_:
			_box("b", -0.10, -0.06, 0.0, 0.06, -0.03, 0.03)
			_box("glow" if d.glow > 0.0 else "a", -0.06, 0.0, 0.0, 0.04, -0.02, 0.02)
			_box("tin", 0.0, 0.06, 0.0, 0.04, -0.02, 0.02)
			_box("b", 0.06, 0.10, 0.0, 0.06, -0.03, 0.03)
	return _cubes(_parts)

# ───── БАК ─────

const BIN_SIZE := Vector3(0.84, 1.2, 0.84)

## Старая бочка под мусор: облезлая краска, хромированный обод, шапка с окошком. Окошко и надпись — со стороны −Z
func build_bin(realistic: bool, text: String) -> void:
	real = realistic
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_mats = {}
	_parts = []
	cube_m = 0.07
	_mat("teal", Color(0.16, 0.45, 0.45), 0.55)
	_mat("white", Color(0.84, 0.8, 0.7), 0.6)
	_mat("rust", Color(0.38, 0.21, 0.13), 0.95, 0.2)
	_mat("chrome", Color(0.72, 0.73, 0.75), 0.25, 0.8)
	_mat("black", Color(0.03, 0.03, 0.035), 0.9)
	_cyl("rust", Vector3(0, 0.05, 0), Vector3.UP, 0.37, 0.10)
	_cyl("teal", Vector3(0, 0.27, 0), Vector3.UP, 0.36, 0.34)
	_cyl("white", Vector3(0, 0.56, 0), Vector3.UP, 0.362, 0.24)
	_cyl("teal", Vector3(0, 0.77, 0), Vector3.UP, 0.36, 0.18)
	for y: float in [0.30, 0.86]:
		_cyl("chrome", Vector3(0, y, 0), Vector3.UP, 0.385, 0.04)
	_cyl("teal", Vector3(0, 0.99, 0), Vector3.UP, 0.37, 0.22, 0.31)
	_cyl("teal", Vector3(0, 1.14, 0), Vector3.UP, 0.31, 0.08, 0.14)
	_box("chrome", -0.20, 0.20, 0.90, 1.08, -0.385, -0.25, 0.01)
	_box("black", -0.17, 0.17, 0.925, 1.055, -0.395, -0.28, 0.0)
	_add_mesh(self, _parts)
	if text == "":
		return
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = minf(0.0016, 0.38 / maxf(1.0, ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x))
	l.modulate = Color(0.62, 0.1, 0.08)
	l.shaded = true
	l.double_sided = false
	l.position = Vector3(0, 0.56, -0.375 if real else -0.50)
	l.rotation.y = PI
	l.visibility_range_end = 60.0
	WorldText.on_top(l)
	add_child(l)
