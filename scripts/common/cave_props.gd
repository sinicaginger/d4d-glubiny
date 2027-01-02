class_name CaveProps
extends AnimeBuild
## ВЕЩИ ПЕЩЕР без кубиков и пиксельных картинок: факел, бочки, ящик, лестница, лиана, шипы, грибы (те же доски и мазки, что у дома,
## AnimeBuild), ступени и сосульки — из того же камня, что и стены (shaders/cave_rock.gdshader). Одинаковые сетки общие.

static var _made := {}

static func _new(sd: int) -> CaveProps:
	var b := CaveProps.new()
	b.h = HomeLook.new(HomeDef.new())
	b.h._r.seed = sd
	return b

static func _keep(key: String, fill: Callable) -> ArrayMesh:
	if not _made.has(key):
		if _made.size() > 400:
			_made.clear()
		var b := _new(hash(key))
		fill.call(b)
		_made[key] = b.done()
	return _made[key]

## факел на стене: стена со стороны −z, огонь над FIRE
const FIRE := Vector3(0, 0.2, 0.2)
static func torch() -> ArrayMesh:
	return _keep("torch", func(b: CaveProps) -> void:
		var iron := Color(0.26, 0.26, 0.3)
		b._box(Vector3(-0.07, -0.34, -0.06), Vector3(0.07, -0.02, 0.0), iron, "metal")
		b._strut(Vector3(0, -0.12, -0.02), Vector3(0, -0.06, 0.15), 0.045, iron, "metal")
		b._log(Vector3(0, -0.42, 0.02), FIRE + Vector3(0, -0.06, -0.01), 0.042, Color(0.42, 0.27, 0.16))
		var ax := (FIRE - Vector3(0, -0.42, 0.02)).normalized()
		b._lathe("metal", FIRE - ax * 0.24, [Vector2(0.05, 0), Vector2(0.066, 0.01), Vector2(0.066, 0.05), Vector2(0.05, 0.06)], 10, [iron], ax)
		b._lathe("cloth", FIRE - ax * 0.15, [Vector2(0.04, 0), Vector2(0.078, 0.03), Vector2(0.088, 0.1), Vector2(0.05, 0.17), Vector2(0, 0.18)], 10, [Color(0.3, 0.2, 0.15)], ax))

static func barrel(boom: bool) -> ArrayMesh:
	return _keep("barrel%d" % int(boom), func(b: CaveProps) -> void:
		var w := Color(0.62, 0.2, 0.15) if boom else Color(0.55, 0.37, 0.21)
		var iron := Color(0.3, 0.3, 0.34)
		b._lathe("wood", Vector3.ZERO, [Vector2(0.0, 0.02), Vector2(0.33, 0), Vector2(0.39, 0.25), Vector2(0.415, 0.5), Vector2(0.39, 0.75), Vector2(0.33, 1.0), Vector2(0.295, 1.0), Vector2(0.285, 0.95), Vector2(0, 0.95)], 18, [w.darkened(0.3), w, w, w, w, w.lightened(0.1), w.darkened(0.2), w.darkened(0.1)])
		for y: float in [0.12, 0.3, 0.7, 0.88]:
			var r := 0.33 + 0.085 * sin(PI * y)
			b._lathe("metal", Vector3(0, y, 0), [Vector2(r - 0.02, -0.04), Vector2(r + 0.016, -0.035), Vector2(r + 0.016, 0.035), Vector2(r - 0.02, 0.04)], 18, [iron])
		if boom:       # фитиль и светлый пояс: эту видно издалека
			b._lathe("glow", Vector3(0, 0.5, 0), [Vector2(0.41, -0.06), Vector2(0.424, -0.05), Vector2(0.424, 0.05), Vector2(0.41, 0.06)], 18, [Color(1.0, 0.55, 0.15)])
			b.h.sweep(PackedVector3Array([Vector3(0, 0.94, 0), Vector3(0.02, 1.06, 0.01), Vector3(0.09, 1.14, 0.03), Vector3(0.17, 1.12, 0.05)]), Vector3.FORWARD, 0.03, 0.03, HomeLook.CLOTH, Color(0.85, 0.78, 0.6)))

static func crate() -> ArrayMesh:
	return _keep("crate", func(b: CaveProps) -> void:
		var w := Color(0.58, 0.41, 0.25)
		var s := 0.4
		b._box(Vector3(-s, 0.05, -s), Vector3(s, 0.8, s), w.darkened(0.45), "plaster")
		for f in 4:
			var xf := Transform3D(Basis(Vector3.UP, PI * 0.5 * f), Vector3.ZERO)
			for i in 4:
				b._box(Vector3(-s, 0.06 + i * 0.185, s), Vector3(s, 0.235 + i * 0.185, s + 0.03), w, "wood", xf)
			for x: float in [-1.0, 1.0]:
				b._box(Vector3(x * s - 0.06, 0.0, s - 0.01), Vector3(x * s + 0.06, 0.84, s + 0.065), w.darkened(0.15), "wood", xf)
			b.h.bar(xf * Vector3(-s + 0.04, 0.12, s + 0.045), xf * Vector3(s - 0.04, 0.72, s + 0.045), HomeLook.WOOD, w.darkened(0.1), 0.015)
		for i in 4:
			b._box(Vector3(-s - 0.03, 0.8, -s + i * 0.205), Vector3(s + 0.03, 0.85, -s + 0.185 + i * 0.205), w.lightened(0.08), "wood"))

## высота от низа; стена со стороны +z
static func ladder(high: float) -> ArrayMesh:
	return _keep("ladder%.1f" % high, func(b: CaveProps) -> void:
		var w := Color(0.56, 0.38, 0.22)
		for x: float in [-0.36, 0.36]:
			b._log(Vector3(x, -0.05, 0), Vector3(x * 0.94, high, 0), 0.05, w)
		var n := int(high / 0.36)
		for i in n:
			var y := 0.25 + i * 0.36
			b._log(Vector3(-0.43, y + b.h._r.randf_range(-0.02, 0.02), -0.03), Vector3(0.43, y + b.h._r.randf_range(-0.02, 0.02), -0.03), 0.032, w.lightened(0.08)))

static func vine(high: float) -> ArrayMesh:
	return _keep("vine%.1f" % high, func(b: CaveProps) -> void:
		var r: RandomNumberGenerator = b.h._r
		for k in 5:
			var x0 := -0.34 + 0.17 * k
			var ph := r.randf() * TAU
			var path := PackedVector3Array()
			var n := maxi(3, int(high / 0.3))
			var ln := high * (1.0 if k in [1, 3] else r.randf_range(0.7, 0.97))
			for i in n + 1:
				var y := high - ln * float(i) / n
				path.append(Vector3(x0 + sin(y * 1.7 + ph) * 0.07, y, sin(y * 2.3 + ph) * 0.03))
			b.h.sweep(path, Vector3.BACK, 0.04, 0.04, HomeLook.LEAF, b.h._vary(Color(0.3, 0.38, 0.17), 0.15))
			for i in range(1, n):
				for q in 3:
					var out := Vector3(r.randf_range(-0.8, 0.8), r.randf_range(-0.2, 0.4), 1.0 if q == 2 and path[i].y > high - 0.9 else -1.0).normalized()
					b.h._leaf(Transform3D.IDENTITY, path[i] + Vector3(r.randf_range(-0.09, 0.09), r.randf_range(-0.12, 0.12), -0.05), out, r.randf_range(0.13, 0.22), b.h._vary(Color(0.3, 0.52, 0.24), 0.2)))

## шипы ловушки: все сразу, остриями вверх, высота 0.5
static func spikes() -> ArrayMesh:
	return _keep("spikes", func(b: CaveProps) -> void:
		for k in 16:
			var o := Vector3(-0.6 + float(k % 4) * 0.4, 0, -0.6 + float(k / 4) * 0.4)
			b._lathe("metal", o, [Vector2(0.055, 0), Vector2(0.05, 0.12), Vector2(0.026, 0.36), Vector2(0, 0.52)], 6, [Color(0.62, 0.63, 0.7)], Vector3.UP, 0.4 * k, true))

## кучка грибов. list — [где, высота, радиус шляпки]
static func shrooms(list: Array, col: Color) -> ArrayMesh:
	var b := _new(hash(list))
	for q: Array in list:
		var o: Vector3 = q[0]
		var hh: float = q[1]
		var r: float = q[2]
		var ax := Vector3(b.h._r.randf_range(-0.2, 0.2), 1, b.h._r.randf_range(-0.2, 0.2)).normalized()
		b._lathe("plaster", o, [Vector2(r * 0.42, -0.03), Vector2(r * 0.26, hh * 0.5), Vector2(r * 0.24, hh)], 8, [col.darkened(0.45).lerp(Color(0.5, 0.48, 0.5), 0.3)], ax)
		var t := o + ax * hh
		b._lathe("glow", t, [Vector2(r * 0.2, -0.01), Vector2(r * 0.95, -r * 0.18)], 12, [col.darkened(0.35)], ax)
		b._lathe("glow", t, [Vector2(r * 0.95, -r * 0.18), Vector2(r, -r * 0.05), Vector2(r * 0.86, r * 0.3), Vector2(r * 0.5, r * 0.58), Vector2(0, r * 0.68)], 12, [col.darkened(0.15), col, col, col.lightened(0.2)], ax)
	return b.done()

## светящийся кубик → гранёный кристалл
static func gem(size: Vector3) -> Mesh:
	var key := "gem%.2f" % size.x
	if not _made.has(key):
		var r := size.x * 0.62
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for i in 6:
			var a := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0)) * r
			var b := Vector3(cos(TAU * (i + 1) / 6.0), 0, sin(TAU * (i + 1) / 6.0)) * r
			for v: Vector3 in [a, Vector3(0, r * 1.5, 0), b, b, Vector3(0, r * -1.5, 0), a]:
				st.add_vertex(v)
		st.generate_normals()
		_made[key] = st.commit()
	return _made[key]

# ───── ИЗ КАМНЯ СТЕН ─────

## скруглённые глыбы одной сеткой. list — [середина, размер]
static func slabs(list: Array, wall: Color, ground: Color, mat: Material) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for q: Array in list:
		var hs: Vector3 = (q[1] as Vector3) * 0.5
		var be := minf(0.05, minf(hs.x, minf(hs.y, hs.z)) * 0.5)
		for p: Array in HomeLook._box_table():
			v.append((q[0] as Vector3) + (p[0] as Vector3) * (hs - Vector3.ONE * be) + (p[1] as Vector3) * be)
			n.append(p[1])
	return _stone(v, n, PackedFloat32Array(), wall, ground, mat)

## сосулька: остриё в +y на высоте high, основание радиуса r в нуле
static func fang(high: float, r: float, sd: int, wall: Color, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var rows := 7
	var sides := 9
	var at: Array[PackedVector3Array] = []
	var bend := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12)) * high
	for i in rows + 1:
		var t := float(i) / rows
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * j / sides
			var k := r * pow(1.0 - t, 1.25) * (1.0 + 0.16 * sin(a * 3.0 + sd) + rng.randf_range(-0.07, 0.07))
			ring.append(Vector3(cos(a) * k, high * t - (0.15 if i == 0 else 0.0), sin(a) * k) + bend * t * t)
		at.append(ring)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in rows:
		for j in sides:
			var e := (j + 1) % sides
			for u: Array in [[i, j], [i + 1, j], [i, e], [i, e], [i + 1, j], [i + 1, e]]:
				var p: Vector3 = at[u[0]][u[1]]
				v.append(p)
				n.append((Vector3(p.x, 0, p.z) - bend * pow(float(u[0]) / rows, 2.0) + Vector3(cos(TAU * u[1] / sides), 0, sin(TAU * u[1] / sides)) * 0.02).normalized() + Vector3(0, r / high, 0))
	for i in n.size():
		n[i] = n[i].normalized()
	return _stone(v, n, PackedFloat32Array(), wall, wall, mat)

static func _stone(v: PackedVector3Array, n: PackedVector3Array, _bend: PackedFloat32Array, wall: Color, ground: Color, mat: Material) -> ArrayMesh:
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var w := PackedVector2Array()
	c.resize(v.size()); u.resize(v.size()); w.resize(v.size())
	c.fill(Color(wall.r, wall.g, wall.b, 0.5))
	u.fill(Vector2(ground.r, ground.g))
	w.fill(Vector2(ground.b, 0))
	for i in n.size():     # кромки светлее: там, где нормаль наискось
		if maxf(absf(n[i].x), maxf(absf(n[i].y), absf(n[i].z))) < 0.95 and ground != wall:
			c[i].a = 0.4
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_TEX_UV2] = w
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	return m
