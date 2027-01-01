class_name AskFx
extends RefCounted
## ВИД БОЛЬШИХ УМЕНИЙ ДРУЗЕЙ: волна, вихрь, льдина, росток, облако, льды на врагах. Гладкие формы, не кубики.
## Только делает узлы; когда и где — 12n4h_friend_ask.gd. Шейдеры готовятся под экраном загрузки (warm_list).

static var _mesh := {}

static func warm_list() -> Array:
	return [["res://shaders/ask_wave.gdshader", crest()], ["res://shaders/ask_swirl.gdshader", cone()], ["res://shaders/ask_ice.gdshader", disc()], ["res://shaders/ask_shell.gdshader", ball()], ["res://shaders/ask_puff.gdshader", ball()]]

static func mat(sh: String, set_ := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ask_%s.gdshader" % sh)
	for k: String in set_:
		m.set_shader_parameter(k, set_[k])
	return m

static func put(root: Node3D, mesh: Mesh, m: Material, at := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.position = at
	mi.scale = size
	return mi

## плавно меняет параметр show; free_ — потом убрать узел
static func show(root: Node3D, m: ShaderMaterial, to: float, time: float, free_ := false) -> void:
	var was: Variant = m.get_shader_parameter("show")
	var tw := root.create_tween()
	tw.tween_method(func(x: float) -> void: m.set_shader_parameter("show", x), float(was) if was != null else 1.0, to, time)
	if free_:
		tw.tween_callback(root.queue_free)

# ───── ФОРМЫ ─────

static func ball() -> SphereMesh:
	if not _mesh.has("ball"):
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 24
		s.rings = 14
		_mesh["ball"] = s
	return _mesh["ball"]

# сетка из рядов точек: rows[i][j], вместе с UV и пеной
static func _grid(rows: Array, uv: Array, foam: Array = []) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = (rows[0] as Array).size()
	for i in rows.size():
		for j in n:
			st.set_uv(uv[i][j])
			if not foam.is_empty():
				st.set_color(Color(foam[j], 0, 0))
			st.add_vertex(rows[i][j])
	for i in rows.size() - 1:
		for j in n - 1:
			var a := i * n + j
			for q: int in [a, a + 1, a + n, a + 1, a + n + 1, a + n]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()

## гребень: едет в сторону −Z, ширина 2 (−1…1 по X), высота 1
static func crest() -> ArrayMesh:
	if _mesh.has("crest"):
		return _mesh["crest"]
	var c := Curve3D.new()
	for p: Array in [[0.15, 0.0], [0.5, 0.35], [0.42, 0.68], [0.08, 0.92], [-0.35, 0.98], [-0.66, 0.74], [-0.42, 1.04], [0.05, 1.12], [0.7, 0.92], [1.5, 0.42], [2.7, 0.0]]:
		c.add_point(Vector3(0, p[1], p[0]))
	for i in range(1, c.point_count - 1):
		var t := (c.get_point_position(i + 1) - c.get_point_position(i - 1)) / (12.0 if i == 5 else 6.0)
		c.set_point_in(i, -t)
		c.set_point_out(i, t)
	var rows: Array = []
	var uvs: Array = []
	var foam: Array = []
	var n := 40
	for j in n:
		var k := float(j) / (n - 1)
		var p := c.sample_baked(k * c.get_baked_length())
		foam.append(clampf(1.0 - Vector2(p.z + 0.5, p.y - 0.95).length() * 1.1, 0.0, 1.0) + (0.75 if p.y < 0.12 else 0.0))
	for i in 25:
		var u := float(i) / 12.0 - 1.0
		var row: Array = []
		var uv: Array = []
		for j in n:
			var k := float(j) / (n - 1)
			var p := c.sample_baked(k * c.get_baked_length())
			row.append(Vector3(u, p.y * (1.0 - 0.45 * pow(absf(u), 3.0)) * (1.0 + 0.05 * sin(u * 9.0)), p.z + u * u * 0.7 + 0.08 * sin(u * 7.0 + 1.0)))
			uv.append(Vector2(u, k))
		rows.append(row)
		uvs.append(uv)
	_mesh["crest"] = _grid(rows, uvs, foam)
	return _mesh["crest"]

## раструб: снизу узкий, радиус вверху 1, высота 1
static func cone() -> ArrayMesh:
	if _mesh.has("cone"):
		return _mesh["cone"]
	var rows: Array = []
	var uvs: Array = []
	for i in 15:
		var y := i / 14.0
		var row: Array = []
		var uv: Array = []
		for j in 33:
			var a := j * TAU / 32.0
			row.append(Vector3(cos(a), 0, sin(a)) * (0.28 + 0.72 * pow(y, 1.4)) + Vector3(0, y, 0))
			uv.append(Vector2(j / 32.0, y))
		rows.append(row)
		uvs.append(uv)
	_mesh["cone"] = _grid(rows, uvs)
	return _mesh["cone"]

static func disc() -> ArrayMesh:
	if _mesh.has("disc"):
		return _mesh["disc"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 28:
		for a: float in [-1.0, i * TAU / 28.0, (i + 1) * TAU / 28.0]:
			var p := Vector3.ZERO if a < 0.0 else Vector3(cos(a), 0, sin(a))
			st.set_normal(Vector3.UP)
			st.set_uv2(Vector2(p.x, p.z))
			st.add_vertex(p)
	_mesh["disc"] = st.commit()
	return _mesh["disc"]

## гнутый стебель: через точки, толщина от r0 к r1
static func tube(pts: Array, r0: float, r1: float) -> ArrayMesh:
	var c := Curve3D.new()
	for p: Vector3 in pts:
		c.add_point(p)
	for i in range(1, c.point_count - 1):
		var t := (c.get_point_position(i + 1) - c.get_point_position(i - 1)) / 6.0
		c.set_point_in(i, -t)
		c.set_point_out(i, t)
	var rows: Array = []
	var uvs: Array = []
	var n := maxi(6, pts.size() * 5)
	var len := c.get_baked_length()
	for i in n + 1:
		var k := float(i) / n
		var p := c.sample_baked(k * len)
		var d := (c.sample_baked(minf(len, k * len + 0.05)) - c.sample_baked(maxf(0.0, k * len - 0.05))).normalized()
		var x := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
		var y := x.cross(d)
		var row: Array = []
		var uv: Array = []
		for j in 11:
			var a := j * TAU / 10.0
			row.append(p + (x * cos(a) + y * sin(a)) * lerpf(r0, r1, k))
			uv.append(Vector2(j / 10.0, k))
		rows.append(row)
		uvs.append(uv)
	return _grid(rows, uvs)

static func green(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.75
	m.rim_enabled = true
	m.rim = 0.5
	m.rim_tint = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## лист-чаша: края приподняты, у края вырез, как у кувшинки
static func pad() -> ArrayMesh:
	if _mesh.has("pad"):
		return _mesh["pad"]
	var rows: Array = []
	var uvs: Array = []
	for i in 9:
		var r := i / 8.0
		var row: Array = []
		var uv: Array = []
		for j in 49:
			var a := 0.16 + j * (TAU - 0.32) / 48.0
			var w := r * (1.0 + 0.04 * sin(a * 9.0))
			row.append(Vector3(cos(a) * w, 0.17 * pow(r, 4.0) - 0.03 * absf(sin(a * 7.0)) * r, sin(a) * w))
			uv.append(Vector2(j / 48.0, r))
		rows.append(row)
		uvs.append(uv)
	_mesh["pad"] = _grid(rows, uvs)
	return _mesh["pad"]

## листок вдоль +Z длиной 1
static func leaf() -> ArrayMesh:
	if _mesh.has("leaf"):
		return _mesh["leaf"]
	var rows: Array = []
	var uvs: Array = []
	for i in 9:
		var k := i / 8.0
		var w := sin(pow(k, 0.7) * PI) * 0.3
		var row: Array = []
		var uv: Array = []
		for j in 5:
			var x := j / 2.0 - 1.0
			row.append(Vector3(x * w, 0.35 * sin(k * 2.4) + absf(x) * w * 0.35, k))
			uv.append(Vector2(x, k))
		rows.append(row)
		uvs.append(uv)
	_mesh["leaf"] = _grid(rows, uvs)
	return _mesh["leaf"]

## гранёный осколок высотой 1
static func shard() -> CylinderMesh:
	if not _mesh.has("shard"):
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.5
		c.height = 1.0
		c.radial_segments = 6
		c.rings = 0
		_mesh["shard"] = c
	return _mesh["shard"]

# ───── ГОТОВЫЕ ВЕЩИ ─────

static func wave(root: Node3D, half: float, tall: float, water: Color) -> ShaderMaterial:
	var m := mat("wave", {"water": water, "show": 0.0})
	put(root, crest(), m, Vector3.ZERO, Vector3(half, tall, tall))
	return m

static func swirl(root: Node3D, r: float, tall: float, tint: Color) -> ShaderMaterial:
	var m := mat("swirl", {"tint": tint, "show": 0.0})
	put(root, cone(), m, Vector3.ZERO, Vector3(r, tall, r))
	put(root, cone(), m, Vector3.ZERO, Vector3(r * 0.55, tall * 1.1, r * 0.55)).rotation.y = 1.7
	return m

static func cloud(root: Node3D, r: float, tint: Color, low: Color, dark := 0.0) -> ShaderMaterial:
	var m := mat("puff", {"tint": tint, "low": low, "dark": dark})
	for q: Array in [[0, 0, 0, 0.62, 0.4], [0.5, -0.03, 0.1, 0.45, 0.32], [-0.52, -0.02, -0.05, 0.46, 0.32], [0.1, -0.04, 0.48, 0.42, 0.3], [-0.12, -0.03, -0.5, 0.42, 0.3], [0.3, 0.16, -0.2, 0.36, 0.28], [-0.28, 0.17, 0.2, 0.38, 0.29], [0.4, -0.05, -0.42, 0.34, 0.24], [-0.4, -0.05, 0.42, 0.34, 0.24]]:
		put(root, ball(), m, Vector3(q[0], q[1], q[2]) * r, Vector3(q[3], q[4], q[3]) * r)
	return m

static func sprout(root: Node3D, tall: float, r: float, leaf_col: Color) -> void:
	var stem := green(leaf_col.darkened(0.25))
	var pts: Array = []
	for i in 6:
		var k := i / 5.0
		pts.append(Vector3(sin(k * 5.0) * 0.35 * sin(k * PI), k * tall, cos(k * 4.0) * 0.3 * sin(k * PI)))
	put(root, tube(pts, 0.34, 0.16), stem).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var vine: Array = []
	for i in 14:
		var k := i / 13.0
		var a := k * 13.0
		vine.append(Vector3(sin(k * 5.0) * 0.35 * sin(k * PI) + cos(a) * 0.36, k * tall * 0.94, cos(k * 4.0) * 0.3 * sin(k * PI) + sin(a) * 0.36))
	put(root, tube(vine, 0.09, 0.03), green(leaf_col.lightened(0.1)))
	var lm := green(leaf_col)
	put(root, pad(), lm, Vector3(0, tall, 0), Vector3(r, r, r)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for i in 6:
		var l := put(root, leaf(), lm, Vector3(0, tall * (0.12 + 0.13 * i), 0), Vector3.ONE * (1.1 - 0.08 * i))
		l.rotation.y = i * 2.4
	for i in 3:
		var l := put(root, leaf(), green(leaf_col.lightened(0.2)), Vector3(0, tall - 0.25, 0), Vector3.ONE * 0.9)
		l.rotation = Vector3(0.5, i * TAU / 3.0 + 0.5, 0)

## что держит врага: 0 — лёд, 1 — корни, 2 — сон
# враг застыл в янтаре: прозрачная глыба выше травы, внизу натёкшая лужа
static func resin(root: Node3D, w: float, h: float) -> void:
	# без света: небо красит прозрачное в розовое
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.55, 0.03, 0.55)
	var thick := m.duplicate() as StandardMaterial3D
	thick.albedo_color = Color(0.95, 0.45, 0.02, 0.9)
	var rim := mat("shell", {"tint": Color(1.0, 0.8, 0.35), "core": 0.05, "glow": 0.5})
	var t := maxf(h * 0.62, 0.95)
	put(root, ball(), m, Vector3(0, t * 0.42, 0), Vector3(w + 0.28, t * 0.62, w + 0.24))
	put(root, ball(), rim, Vector3(0, t * 0.42, 0), Vector3(w + 0.31, t * 0.65, w + 0.27))
	put(root, ball(), thick, Vector3(0, 0.02, 0), Vector3(w + 0.6, 0.12, w + 0.55))
	for i in 7:
		var a := i * TAU / 7.0
		var k := 0.45 + 0.55 * float((i * 3) % 7) / 6.0
		put(root, ball(), thick, Vector3(cos(a) * (w + 0.22), t * 0.3 * k, sin(a) * (w + 0.18)), Vector3(0.13, t * 0.5 * k, 0.13))

static func hold(root: Node3D, k: int, w: float, h: float, col: Color) -> void:
	match k:
		0:
			var m := mat("shell", {"tint": Color(0.7, 0.92, 1.0), "core": 0.22, "glow": 0.25})
			for i in 11:
				var a := i * TAU / 11.0
				var t := h * (0.75 + 0.6 * float((i * 4) % 11) / 10.0)
				var out := w * (0.95 if i % 2 == 0 else 1.25)
				var s := put(root, shard(), m, Vector3(cos(a), 0, sin(a)) * out + Vector3(0, t * 0.42, 0), Vector3(w * 0.75, t, w * 0.75))
				s.rotation = Vector3(sin(a) * -0.22, a, cos(a) * 0.22)
			var im := mat("ice", {"seed": w * 37.0, "show": 1.0})
			put(root, disc(), im, Vector3(0, 0.06, 0), Vector3.ONE * w * 2.4)
		1:
			var m := green(col.darkened(0.3))
			for i in 6:
				var a := i * TAU / 6.0
				var o := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-sin(a), 0, cos(a))
				put(root, tube([o * (w + 0.75) - Vector3(0, 0.15, 0), o * (w + 0.5) + Vector3(0, h * 0.35, 0), o * w * 0.85 + side * 0.3 + Vector3(0, h * 0.7, 0), side * 0.35 + Vector3(0, h * 0.85, 0)], 0.1, 0.025), m)
				put(root, leaf(), green(col), o * w * 0.9 + Vector3(0, h * 0.6, 0), Vector3.ONE * 0.4).rotation.y = -a + PI * 0.5
		2:
			cloud(root, w + 0.35, Color(1, 0.98, 0.97), Color(0.88, 0.86, 0.98)).set_shader_parameter("show", 0.9)
