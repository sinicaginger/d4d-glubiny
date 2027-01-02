class_name CaveMesh
extends RefCounted
## ГЛАДКИЕ СТЕНЫ ПЕЩЕРЫ из тех же столбиков, что и кубики (07d_voxel_look.gd): где у столбика пустота — там проход.
## Столбики сглаживаются, и по границе камня и пустоты натягивается одна поверхность. Считается в потоке: только числа, без сцены.

const PAD := 4          # столбиков вокруг куска: соседние куски сходятся без шва

var w := 0              # столбиков в куске
var d := 0
var x0 := 0             # номер первого столбика
var z0 := 0
var vs := 0.4
var cols: Array = []    # (w + 2·PAD) × (d + 2·PAD) столбиков: [низ, верх, …]
var wall := PackedColorArray()    # цвета столбиков: стена и пол
var ground := PackedColorArray()

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()       # цвет стены, a — насколько место выпуклое (ребро) или вогнутое (угол): 0.5 — ровное
var uv := PackedVector2Array()    # цвет пола: r, g
var uv2 := PackedVector2Array()   # b
var ix := PackedInt32Array()

func build() -> void:
	var sw: int = w + PAD * 2
	var sd: int = d + PAD * 2
	var lo: float = INF
	var hi: float = -INF
	for q: PackedFloat32Array in cols:
		if not q.is_empty():
			lo = minf(lo, q[0])
			hi = maxf(hi, q[q.size() - 1])
	if lo > hi:
		return
	var k0: int = floori(lo / vs) - 3
	var h: int = ceili(hi / vs) + 3 - k0
	var lay: int = sw * h            # слой z
	var a := PackedFloat32Array()    # сколько в кубике камня. Порядок: z, высота, x
	a.resize(lay * sd)
	a.fill(1.0)
	for z: int in sd:
		for x: int in sw:
			var q: PackedFloat32Array = cols[z * sw + x]
			var at: int = z * lay + x
			for j: int in range(0, q.size(), 2):
				var y0: float = q[j] / vs - float(k0)
				var y1: float = q[j + 1] / vs - float(k0)
				for k: int in range(maxi(0, floori(y0)), mini(h, ceili(y1))):
					var f: float = minf(y1, float(k + 1)) - maxf(y0, float(k))
					a[at + k * sw] -= f
	a = _blur(a, sw, h, sd)
	var wide: PackedFloat32Array = _blur(_blur(a, sw, h, sd), sw, h, sd)
	var id := PackedInt32Array()
	id.resize(lay * sd)
	# вершины: в каждой восьмёрке соседей, где есть и камень, и пустота
	for z: int in range(PAD - 1, PAD + d):
		for k: int in h - 1:
			var row: int = z * lay + k * sw
			for x: int in range(PAD - 1, PAD + w):
				var i: int = row + x
				var s0: float = a[i]
				var s1: float = a[i + 1]
				var s2: float = a[i + sw]
				var s3: float = a[i + sw + 1]
				var s4: float = a[i + lay]
				var s5: float = a[i + lay + 1]
				var s6: float = a[i + lay + sw]
				var s7: float = a[i + lay + sw + 1]
				var full: int = int(s0 > 0.5) + int(s1 > 0.5) + int(s2 > 0.5) + int(s3 > 0.5) + int(s4 > 0.5) + int(s5 > 0.5) + int(s6 > 0.5) + int(s7 > 0.5)
				if full == 0 or full == 8:
					continue
				var p := Vector3.ZERO
				var m: int = 0
				# рёбра восьмёрки, где камень сменяется пустотой
				if (s0 > 0.5) != (s1 > 0.5): p += Vector3((0.5 - s0) / (s1 - s0), 0, 0); m += 1
				if (s2 > 0.5) != (s3 > 0.5): p += Vector3((0.5 - s2) / (s3 - s2), 1, 0); m += 1
				if (s4 > 0.5) != (s5 > 0.5): p += Vector3((0.5 - s4) / (s5 - s4), 0, 1); m += 1
				if (s6 > 0.5) != (s7 > 0.5): p += Vector3((0.5 - s6) / (s7 - s6), 1, 1); m += 1
				if (s0 > 0.5) != (s2 > 0.5): p += Vector3(0, (0.5 - s0) / (s2 - s0), 0); m += 1
				if (s1 > 0.5) != (s3 > 0.5): p += Vector3(1, (0.5 - s1) / (s3 - s1), 0); m += 1
				if (s4 > 0.5) != (s6 > 0.5): p += Vector3(0, (0.5 - s4) / (s6 - s4), 1); m += 1
				if (s5 > 0.5) != (s7 > 0.5): p += Vector3(1, (0.5 - s5) / (s7 - s5), 1); m += 1
				if (s0 > 0.5) != (s4 > 0.5): p += Vector3(0, 0, (0.5 - s0) / (s4 - s0)); m += 1
				if (s1 > 0.5) != (s5 > 0.5): p += Vector3(1, 0, (0.5 - s1) / (s5 - s1)); m += 1
				if (s2 > 0.5) != (s6 > 0.5): p += Vector3(0, 1, (0.5 - s2) / (s6 - s2)); m += 1
				if (s3 > 0.5) != (s7 > 0.5): p += Vector3(1, 1, (0.5 - s3) / (s7 - s3)); m += 1
				p /= float(m)
				var g := Vector3(s0 + s2 + s4 + s6 - s1 - s3 - s5 - s7, s0 + s1 + s4 + s5 - s2 - s3 - s6 - s7, s0 + s1 + s2 + s3 - s4 - s5 - s6 - s7)
				id[i] = v.size() + 1
				var q := Vector3(float(x0 + x - PAD) + 0.5 + p.x, float(k0 + k) + 0.5 + p.y, float(z0 + z - PAD) + 0.5 + p.z) * vs
				# клетки ровные, а камень — нет: края чуть гуляют (меньше зазора камеры)
				q.x += 0.09 * sin(q.z * 2.3 + sin(q.y * 1.7) * 1.3) + 0.05 * sin(q.z * 5.1 + q.y * 3.1)
				q.z += 0.09 * sin(q.x * 2.1 + sin(q.y * 1.9 + 2.0) * 1.3) + 0.05 * sin(q.x * 4.7 - q.y * 2.9)
				v.append(q)
				n.append(g.normalized() if g.length_squared() > 1e-8 else Vector3.UP)
				var cc: int = z * sw + x
				var wc: Color = wall[cc]
				var gc: Color = ground[cc]
				var t: float = wide[i] + wide[i + 1] + wide[i + sw] + wide[i + sw + 1] + wide[i + lay] + wide[i + lay + 1] + wide[i + lay + sw] + wide[i + lay + sw + 1]
				c.append(Color(wc.r, wc.g, wc.b, clampf(t * 0.125, 0.0, 1.0)))
				uv.append(Vector2(gc.r, gc.g))
				uv2.append(Vector2(gc.b, 0.0))
	# грани: поперёк каждого соседства камня с пустотой
	for z: int in range(PAD, PAD + d):
		for k: int in range(1, h - 1):
			var row: int = z * lay + k * sw
			for x: int in range(PAD, PAD + w):
				var i: int = row + x
				var s: bool = a[i] > 0.5
				if s != (a[i + 1] > 0.5):
					_quad(id[i - sw - lay], id[i - lay], id[i], id[i - sw], s)
				if s != (a[i + sw] > 0.5):
					_quad(id[i - 1 - lay], id[i - 1], id[i], id[i - lay], s)
				if s != (a[i + lay] > 0.5):
					_quad(id[i - 1 - sw], id[i - sw], id[i], id[i - 1], s)

# четыре вершины по кругу; s — камень со стороны меньших координат
func _quad(p: int, q: int, r: int, t: int, s: bool) -> void:
	if p == 0 or q == 0 or r == 0 or t == 0:
		return
	p -= 1
	q -= 1
	r -= 1
	t -= 1
	if not s:
		var m: int = q
		q = t
		t = m
	# режем по короткой стороне: меньше заломов
	if v[p].distance_squared_to(v[r]) <= v[q].distance_squared_to(v[t]):
		ix.append_array(PackedInt32Array([p, r, q, p, t, r]))
	else:
		ix.append_array(PackedInt32Array([p, t, q, q, t, r]))

static func _blur(a: PackedFloat32Array, sw: int, h: int, sd: int) -> PackedFloat32Array:
	var lay: int = sw * h
	for st: int in [1, sw, lay]:
		var b: PackedFloat32Array = a.duplicate()
		for i: int in range(st, a.size() - st):
			b[i] = a[i] * 0.5 + (a[i - st] + a[i + st]) * 0.25
		a = b
	return a

func mesh(mat: Material) -> ArrayMesh:
	if ix.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m
