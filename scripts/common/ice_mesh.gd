class_name IceMesh
extends RefCounted
## Лёд из граней: кристаллы, льдины, вход в Ледяную корону. Материал — shaders/ice.gdshader.
## Начало координат — середина короны на снегу, y — вверх. Цвет вершин: r — тон грани, g — темнота прохода, b — высота от низа к острию.

const BASE_R := 13.0
const IN := 7.0             # глубина прохода

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var hard := PackedVector3Array()
var tops: Array[Vector4] = []   # большие кристаллы у земли: x, высота, z, радиус
var peak := Vector3.ZERO        # остриё самого высокого
var rng := RandomNumberGenerator.new()

func _tri(a: Vector3, b: Vector3, d: Vector3, out: Vector3, ka: float, kb: float, kd: float, tone: float, dark := 1.0, solid := true) -> void:
	var nn := (b - a).cross(d - a)
	if nn.length() < 0.00001:
		return
	nn = nn.normalized()
	var p := [a, b, d]
	var k := [ka, kb, kd]
	var ord := [0, 2, 1]        # лицевая сторона — по часовой
	if nn.dot(out) < 0.0:
		nn = -nn
		ord = [0, 1, 2]
	for i: int in ord:
		v.append(p[i])
		n.append(nn)
		c.append(Color(tone, dark, k[i], 1.0))
		if solid:
			hard.append(p[i])

func quad(p: Array, out: Vector3, k: Array, tone: float, dark := 1.0, solid := true) -> void:
	_tri(p[0], p[1], p[2], out, k[0], k[1], k[2], tone, dark, solid)
	_tri(p[0], p[2], p[3], out, k[0], k[2], k[3], tone, dark, solid)

## шестигранный кристалл: от at в сторону to, r — толщина, tip — доля длины, что занимает остриё
func crystal(at: Vector3, to: Vector3, r: float, tip := 0.3, solid := true, sides := 6) -> void:
	var ax := (to - at).normalized()
	var u := ax.cross(Vector3.RIGHT if absf(ax.x) < 0.8 else Vector3.FORWARD).normalized()
	var w := ax.cross(u)
	var turn := rng.randf() * TAU
	var tall := (to - at).length()
	var ring := [[], [], []]
	var skew := (u * rng.randf_range(-1, 1) + w * rng.randf_range(-1, 1)) * r * 0.35   # остриё не посередине
	var hs := [0.0, rng.randf_range(0.35, 0.55), 1.0 - tip]
	var rs := [0.82, 1.0, 0.86]
	for i in sides:
		var a := turn + TAU * i / sides + rng.randf_range(-0.16, 0.16)
		var d := u * cos(a) + w * sin(a)
		for q in 3:
			var h: float = hs[q] + (rng.randf_range(-0.05, 0.05) if q == 2 else 0.0)
			ring[q].append(at + ax * tall * h + d * r * float(rs[q]))
	for i in sides:
		var j := (i + 1) % sides
		var out: Vector3 = (ring[1][i] + ring[1][j]) * 0.5 - (at + ax * tall * hs[1])
		var tone := rng.randf_range(0.2, 0.85)
		for q in 2:
			quad([ring[q][i], ring[q][j], ring[q + 1][j], ring[q + 1][i]], out, [hs[q], hs[q], hs[q + 1], hs[q + 1]], tone + q * 0.06, 1.0, solid)
		_tri(ring[2][i], ring[2][j], to + skew, out + ax * r, hs[2], hs[2], 1.0, clampf(tone + rng.randf_range(0.05, 0.3), 0.0, 1.0), 1.0, solid)

static func build(d: SnowCrownDef) -> IceMesh:
	var m := IceMesh.new()
	m.rng.seed = hash(["snow_crown", d.shape_seed])
	m._crown(d)
	return m

func _crown(d: SnowCrownDef) -> void:
	var r := rng
	# основание: глыба, из которой всё растёт
	var low: Array[Vector3] = []
	var mid: Array[Vector3] = []
	for i in 12:
		var a := TAU * i / 12.0
		low.append(Vector3(cos(a), 0, sin(a)) * BASE_R + Vector3(0, -9, 0))
		mid.append(Vector3(cos(a), 0, sin(a)) * BASE_R * r.randf_range(0.92, 1.0) + Vector3(0, r.randf_range(6.5, 9.5), 0))
	for i in 12:
		var j := (i + 1) % 12
		var out := low[i] + low[j]
		out.y = 0.0
		quad([low[i], low[j], mid[j], mid[i]], out, [0.0, 0.0, 0.2, 0.2], r.randf_range(0.3, 0.7))
		_tri(mid[i], mid[j], Vector3(0, 13, 0), Vector3.UP * 10.0 + out * 0.2, 0.2, 0.2, 0.3, r.randf_range(0.4, 0.8))
	# сама корона: кристаллы по кругу, чуть наружу; средний — выше всех
	for i in d.count:
		var a := TAU * (i + r.randf_range(-0.2, 0.2)) / d.count
		var h := d.tall * (r.randf_range(0.42, 0.62) if i % 2 == 0 else r.randf_range(0.62, 0.82))
		var w := h * r.randf_range(0.062, 0.078) * d.thick
		var dir := Vector3(cos(a), 0, sin(a))
		var at := dir * BASE_R * r.randf_range(0.55, 0.72) - Vector3(0, 5, 0)
		crystal(at, at + Vector3.UP * h + dir * h * r.randf_range(0.2, 0.34), w, r.randf_range(0.2, 0.34))
	peak = Vector3(r.randf_range(-3, 3), d.tall, r.randf_range(-3, 3))
	crystal(Vector3(0, -4, 0), peak, d.tall * 0.085 * d.thick, 0.26)
	crystal(Vector3(4, -4, -3), Vector3(11, d.tall * 0.74, -6), d.tall * 0.055 * d.thick, 0.3)
	# вокруг — обломки поменьше
	for i in 34:
		var a := r.randf() * TAU
		var q := r.randf_range(BASE_R + 3.0, 40.0)
		var h := r.randf_range(2.5, 13.0) * (1.25 - q / 50.0)
		var dir := Vector3(cos(a), 0, sin(a))
		tops.append(Vector4(dir.x * q, h, dir.z * q, h * 0.16 + 0.3))

# обломок ставится уже на настоящий снег
func shard(t: Vector4, y: float) -> void:
	var at := Vector3(t.x, y - 1.6, t.z)
	var out := Vector3(t.x, 0, t.z).normalized()
	for i in 3:
		var k := 1.0 - i * 0.3
		var side := out.rotated(Vector3.UP, rng.randf_range(-1.4, 1.4))
		crystal(at + side * i * t.w * 0.7, at + side * (i * t.w * 0.7 + t.y * 0.3) + Vector3.UP * (t.y * k + 1.6), t.w * (1.0 - i * 0.18), 0.35)

static func round_at(_y: float) -> float:
	return BASE_R * 0.97

## вход: z = 0 — порог, +z наружу, y = 0 — пол
static func gate(seed_: int) -> IceMesh:
	var m := IceMesh.new()
	m.rng.seed = hash(["gate", seed_])
	var g := SandCityMesh.GATE_ARCH
	var arch: Array[Vector2] = [Vector2(-g, 0), Vector2(-g - 0.25, 2.3), Vector2(-g * 0.62, 4.1), Vector2(0.15, 5.6), Vector2(g * 0.7, 3.9), Vector2(g + 0.2, 2.1), Vector2(g, 0)]
	var rim: Array[Vector2] = [Vector2(-4.4, -7), Vector2(-4.2, 3.4), Vector2(-3.0, 6.6), Vector2(0.4, 8.6), Vector2(3.2, 6.2), Vector2(4.3, 3.0), Vector2(4.4, -7)]
	var back := -IN - 5.0
	for i in 6:
		var a := arch[i]
		var b := arch[i + 1]
		var ra := rim[i]
		var rb := rim[i + 1]
		var tone := m.rng.randf_range(0.35, 0.8)
		m.quad([Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(rb.x, rb.y, -0.5), Vector3(ra.x, ra.y, -0.5)], Vector3.BACK, [0.3, 0.3, 0.5, 0.5], tone)
		var o := (ra + rb) * 0.5 - Vector2(0, 1)
		m.quad([Vector3(ra.x, ra.y, -0.5), Vector3(rb.x, rb.y, -0.5), Vector3(rb.x, rb.y, back), Vector3(ra.x, ra.y, back)], Vector3(o.x, o.y, 0), [0.4, 0.4, 0.3, 0.3], tone)
		var inn := Vector2(0, 2.2) - (a + b) * 0.5
		for z in 5:
			var z0 := -IN * z / 5.0
			var z1 := -IN * (z + 1) / 5.0
			var dk := maxf(0.02, 0.75 - z * 0.19)
			m.quad([Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1)], Vector3(inn.x, inn.y, 0), [0.2, 0.2, 0.1, 0.1], tone * 0.8, dk)
			if i == 0:
				m.quad([Vector3(-g, 0, z0), Vector3(g, 0, z0), Vector3(g, 0, z1), Vector3(-g, 0, z1)], Vector3.UP, [0.2, 0.2, 0.1, 0.1], 0.5, dk)
	m.quad([Vector3(-3, -0.5, -IN), Vector3(3, -0.5, -IN), Vector3(3, 7, -IN), Vector3(-3, 7, -IN)], Vector3.BACK, [0, 0, 0, 0], 0.0, 0.01)
	m.quad([Vector3(-g, -7, 0), Vector3(g, -7, 0), Vector3(g, 0, 0), Vector3(-g, 0, 0)], Vector3.BACK, [0, 0, 0.2, 0.2], 0.5)
	# спуск к снегу
	var rw := g + 0.9
	var low := -SandCityMesh.RAMP_LOW
	var far := SandCityMesh.RAMP
	m.quad([Vector3(-rw, 0, 0), Vector3(rw, 0, 0), Vector3(rw, low, far), Vector3(-rw, low, far)], Vector3(0, far, -low), [0.3, 0.3, 0.3, 0.3], 0.6)
	for s: float in [-1.0, 1.0]:
		m.quad([Vector3(rw * s, -7, 0), Vector3(rw * s, -7, far), Vector3(rw * s, low, far), Vector3(rw * s, 0, 0)], Vector3(s, 0, 0), [0, 0, 0.2, 0.2], 0.5)
		m.crystal(Vector3(4.2 * s, -5, -0.6), Vector3(5.6 * s, 9.5 + s, 0.4), 1.25, 0.35)
		m.crystal(Vector3(5.4 * s, -5, 0.6), Vector3(7.6 * s, 5.2 - s * 0.6, 2.0), 0.9, 0.4)
		m.crystal(Vector3(3.3 * s, 5, -1.4), Vector3(4.4 * s, 12.5 - s, -1.2), 0.8, 0.4)
	return m

func mesh(mat: Material) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	var q := ArrayMesh.new()
	q.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	q.surface_set_material(0, mat)
	return q

func body() -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(hard)
	cs.shape = sh
	b.add_child(cs)
	return b
