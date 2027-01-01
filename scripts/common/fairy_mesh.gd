@tool
class_name FairyMesh
extends RefCounted
## Сетки и краски сказочных деревьев по форме FairyGen. Три сетки: вблизи, подальше и для самой дали; тень рисует средняя.
## Листва — карточки, которые шейдер fairy_leaf сам поворачивает к камере. Пользуются игра (07h2_fairy.gd) и редактор (fairy_view.gd).

const PIC := "res://sprites/fairy/%s.png"
const LEAVES := ["round", "sharp", "maple", "gingko", "heart", "petal", "needle"]
const DECOR := ["", "d_flower", "d_berry", "d_apple", "d_lantern", "d_star"]
# сколько листьев и во сколько раз крупнее: вблизи, подальше, вдали
const LOD := [[1.0, 1.0], [0.34, 1.6], [0.11, 2.6]]
const MOST := 1700              # карточек листвы вблизи, не больше

var look: FairyLookDef
var pics := PicTex.new()
var mats := {}                  # растение → {leaf, rope, wood, decor}

func _init(l: FairyLookDef) -> void:
	look = l

static func key(f: FairyTreeDef) -> String:
	return f.resource_path if f.resource_path != "" else str(f.get_instance_id())

func leaf_tex(f: FairyTreeDef) -> Texture2D:
	return f.leaf_pic if f.leaf_pic != null else load(PIC % LEAVES[f.leaf_form]) as Texture2D

func _mat(f: FairyTreeDef, kind: String) -> ShaderMaterial:
	var k := key(f)
	if not mats.has(k):
		mats[k] = {"def": f}
	if not mats[k].has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/fairy_wood.gdshader" if kind == "wood" else "res://shaders/fairy_leaf.gdshader")
		mats[k][kind] = m
		_paint(m, f, kind)
	return mats[k][kind]

func _paint(m: ShaderMaterial, f: FairyTreeDef, kind: String) -> void:
	m.set_shader_parameter("wind", look.wind)
	m.set_shader_parameter("soft", lerpf(0.5, 0.03, look.crisp))
	# где спрашивать чужую тень (sun_cast.gdshaderinc): крона — за кроной, ствол — сразу за стволом, на нём лежит тень и своей кроны
	m.set_shader_parameter("body", Vector2(maxf(0.5, f.tall * 0.12), f.tall) if kind == "wood" and f.plant == 0 else Vector2(maxf(0.6, f.tall * f.crown_wide), f.tall))
	if kind == "wood":
		m.set_shader_parameter("moss", f.moss if f.plant == 0 else 0.0)
		m.set_shader_parameter("moss_color", f.moss_color)
		return
	m.set_shader_parameter("through", look.sun_through)
	if kind == "decor":
		m.set_shader_parameter("tex", pics.mips(load(PIC % DECOR[f.decor]) as Texture2D, Color.WHITE))
		m.set_shader_parameter("deco", 1.0)
		m.set_shader_parameter("c_mid", f.decor_color)
		m.set_shader_parameter("c_dark", f.bark_b)
		m.set_shader_parameter("glow", f.decor_glow)
		return
	var t := leaf_tex(f)
	if kind == "rope" and f.leaf_pic == null:
		t = load(PIC % ("strand_petal" if f.leaf_form == 5 else "strand")) as Texture2D
	m.set_shader_parameter("tex", pics.mips(t, Color.WHITE))
	m.set_shader_parameter("clumps", f.clumps)
	m.set_shader_parameter("fan", 1.0 if kind == "leaf" and f.crown_form != 2 and f.leaf_form != 6 else 0.0)
	m.set_shader_parameter("c_light", f.leaf_light)
	m.set_shader_parameter("c_mid", f.leaf_mid)
	m.set_shader_parameter("c_dark", f.leaf_dark)
	m.set_shader_parameter("c_two", f.leaf_two)
	m.set_shader_parameter("own", f.leaf_pic_own if f.leaf_pic != null else 0.0)
	m.set_shader_parameter("glow", f.leaf_glow)

## перекрасить без пересборки
func repaint(f: FairyTreeDef = null) -> void:
	for k: String in mats:
		if f == null or k == key(f):
			var d: FairyTreeDef = f if f != null else mats[k]["def"]
			for kind: String in ["leaf", "rope", "wood", "decor"]:
				if mats[k].has(kind) and not (kind == "decor" and d.decor == 0):
					_paint(mats[k][kind], d, kind)

## краски этой породы заранее: сетки собирают в несколько потоков, а краски у них общие
func ready_mats(f: FairyTreeDef) -> void:
	for kind: String in ["wood", "leaf", "rope"] + (["decor"] if f.decor > 0 else []):
		_mat(f, kind)

func helper() -> FairyMesh:
	var m := FairyMesh.new(look)
	m.mats = mats
	return m

## [вблизи, подальше, вдали]
func trio(g: FairyGen) -> Array:
	var near := one(g, 0)
	var m := one(g, 1)
	near.set_meta("shade", m)
	near.set_meta("roots", g.roots)
	return [near, m, one(g, 2)]

static func tris(m: Mesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		n += (m as ArrayMesh).surface_get_array_index_len(i) / 3
	return n

# ───── сборка ─────

var _g: FairyGen
var _f: FairyTreeDef
var _rn := RandomNumberGenerator.new()
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()
var _w := PackedVector2Array()
var _i := PackedInt32Array()
var _at := PackedVector3Array()       # середины веточек этой сетки
var _q := PackedFloat32Array()        # кора: откуда от оси ветви эта точка и путь вдоль неё

func one(g: FairyGen, lod: int) -> ArrayMesh:
	_g = g
	_f = g.f
	_rn.seed = g.seed_k + lod
	var out := ArrayMesh.new()
	if lod < 2:
		_body(lod)
	for t: Array in g.tubes:
		if lod < 2 and int(t[2]) != 3 or lod == 0 or int(t[2]) in [0, 2]:
			_tube(t, lod)
	for c: Array in g.caps:
		_cap(c, lod)
	_flush(out, "wood")
	_leaves(lod)
	_flush(out, "leaf")
	if lod == 0:
		g.leaf_at = _at.duplicate()
	if not g.ropes.is_empty():
		_ropes(lod)
		_flush(out, "rope")
	if _f.decor > 0:
		_decor(lod)
		_flush(out, "decor")
	var bb := out.get_aabb()
	out.custom_aabb = bb.grow(1.0 + _card() * 2.0)      # карточки шире своих середин
	return out

func _flush(m: ArrayMesh, kind: String) -> void:
	if not _i.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v
		a[Mesh.ARRAY_NORMAL] = _n
		a[Mesh.ARRAY_COLOR] = _c
		a[Mesh.ARRAY_TEX_UV] = _u
		if _w.size() == _v.size():
			a[Mesh.ARRAY_TEX_UV2] = _w
		a[Mesh.ARRAY_INDEX] = _i
		var extra := 0
		if _q.size() == _v.size() * 4:
			a[Mesh.ARRAY_CUSTOM0] = _q
			extra = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, extra)
		m.surface_set_material(m.get_surface_count() - 1, _mat(_f, kind))
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_u = PackedVector2Array()
	_w = PackedVector2Array()
	_i = PackedInt32Array()
	_q = PackedFloat32Array()

func _tube(t: Array, lod: int) -> void:
	if int(t[2]) < 2:
		_skin(t, lod)
		return
	var pts: PackedVector3Array = t[0]
	var rr: PackedFloat32Array = t[1]
	var kind: int = t[2]
	var sides: int = [14, 7, 4][lod] if kind in [0, 2] else [7, 4, 3][lod] if kind == 1 else [4, 3, 3][lod]
	var step: int = [1, 2, 4][lod]
	var ids := PackedInt32Array()
	for i in range(0, pts.size() - 1, step):
		ids.append(i)
	ids.append(pts.size() - 1)
	var dir := (pts[1] - pts[0]).normalized()
	var x := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.FORWARD).normalized()
	var base := _v.size()
	var run := 0.0
	var turn := _rn.randf() * TAU
	for q in ids.size():
		var i := ids[q]
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		x = (x - d * x.dot(d)).normalized()
		var y := d.cross(x)
		if q > 0:
			run += pts[i].distance_to(pts[ids[q - 1]])
		var up := clampf(pts[i].y / maxf(_g.H * 0.55, 0.1), 0.0, 1.0)
		var col := _f.bark_b.lerp(_f.bark_a, smoothstep(0.0, 0.45, up + 0.08))
		if kind == 3:
			col = _f.twig_color * (0.7 + 0.5 * float(q) / float(ids.size()))
		elif kind != 2 and pts[i].y > _g.crown_y0:            # под листвой темнее
			col = col.lerp(_f.bark_b, 0.5 * smoothstep(0.0, 0.3, (pts[i].y - _g.crown_y0) / maxf(_g.H, 0.1)))
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var n := x * cos(a) + y * sin(a)
			# ствол не круглый: пологие рёбра, у земли сильнее
			var rib := 1.0 + (0.13 * sin(a * 3.0 + turn + run * 0.7 / maxf(rr[i], 0.1) * 0.35) + 0.08 * sin(a * 5.0 - turn + run * 0.4)) * (1.0 if kind == 0 else 0.0)
			_v.append(pts[i] + n * rr[i] * rib)
			_n.append(n)
			_c.append(Color(col, 1.0 if kind < 2 else 0.35 if kind == 2 else 0.1))
			_u.append(Vector2(float(s) / float(sides), run))
			_w.append(Vector2.ZERO)
			_q.append_array([n.x * rr[i], n.y * rr[i], n.z * rr[i], run])
	for q in ids.size() - 1:
		for s in sides:
			var a := base + q * (sides + 1) + s
			var b := a + sides + 1
			_i.append_array([a, a + 1, b, a + 1, b + 1, b])

# ───── дерево одним телом ─────
# Жилы, корни и ветви складываются в одно поле «расстояние до коры» с плавным слиянием, и с него снимается одна общая кожа:
# стыков нет, развилки перетекают сами. Совсем тонкое (кончики, веточки) сетке не по зубам — это обычные трубки.

const BODY := [0.22, 0.46]            # сторона клетки в толщинах ствола: вблизи, подальше

func _body(lod: int) -> void:
	var r0: float = _g.r0
	var h: float = maxf(0.02, r0 * float(BODY[lod]))
	var k := 0.09 * r0
	var pad := 3.4 * h + k * 0.3
	# что войдёт в тело: [от, до, радиусы, направление, путь от начала трубки, номер трубки]
	var segs: Array = []
	var box := AABB()
	for ti in _g.tubes.size():
		var t: Array = _g.tubes[ti]
		if int(t[2]) > 1:
			continue
		var pts: PackedVector3Array = t[0]
		var rr: PackedFloat32Array = t[1]
		var run := 0.0
		for i in pts.size() - 1:
			var L := pts[i].distance_to(pts[i + 1])
			if maxf(rr[i], rr[i + 1]) > 0.95 * h and L > 1e-4:
				segs.append([pts[i], pts[i + 1], rr[i] * lerpf(0.5, 1.0, smoothstep(0.9 * h, 2.0 * h, rr[i])), rr[i + 1] * lerpf(0.5, 1.0, smoothstep(0.9 * h, 2.0 * h, rr[i + 1])), L, run, ti])
				var bb := AABB(pts[i], Vector3.ZERO).expand(pts[i + 1]).grow(maxf(rr[i], rr[i + 1]) + pad + h * 2.0)
				box = bb if segs.size() == 1 else box.merge(bb)
			run += L
	if segs.is_empty():
		return
	var o := box.position
	var nx := ceili(box.size.x / h) + 1
	var ny := ceili(box.size.y / h) + 1
	var nz := ceili(box.size.z / h) + 1
	var sy := nx
	var sz := nx * ny
	var n := sz * nz
	const FAR := 1e3
	var F := PackedFloat32Array()      # поле всех законченных трубок
	F.resize(n)
	F.fill(FAR)
	var C := PackedFloat32Array()      # поле текущей
	C.resize(n)
	C.fill(FAR)
	var T := PackedInt32Array()        # чья она
	T.resize(n)
	T.fill(-1)
	var B := PackedFloat32Array()      # самое близкое и какой это отрезок: по нему кладётся рисунок коры
	B.resize(n)
	B.fill(FAR)
	var S := PackedInt32Array()
	S.resize(n)
	var W := PackedFloat32Array()      # рисунок коры: среднее по ближним жилам, чтобы на стыках он не рвался
	W.resize(n)
	var A := PackedVector3Array()
	A.resize(n)
	var P := PackedFloat32Array()
	P.resize(n)
	# две ближайшие жилы: где до них поровну, там борозда
	var D1 := PackedFloat32Array()
	D1.resize(n)
	D1.fill(FAR)
	var D2 := PackedFloat32Array()
	D2.resize(n)
	D2.fill(FAR)
	var one := PackedInt32Array()
	one.resize(n)
	one.fill(-1)
	# путь вдоль трубки считается от основания ствола
	var zero := PackedFloat32Array()
	for t: Array in _g.tubes:
		var best := INF
		var run := 0.0
		var got := 0.0
		for i in t[0].size():
			if i > 0:
				run += (t[0][i] as Vector3).distance_to(t[0][i - 1])
			var far: float = (t[0][i] as Vector3).distance_squared_to(Vector3(0, r0, 0))
			if far < best:
				best = far
				got = run
		zero.append(got)
	var seen := PackedInt32Array()
	for si in segs.size():
		var g: Array = segs[si]
		var p0: Vector3 = (g[0] as Vector3 - o) / h
		var ab: Vector3 = (g[1] as Vector3 - g[0] as Vector3) / h
		var ra: float = float(g[2]) / h
		var rd: float = (float(g[3]) - float(g[2])) / h
		var ti: int = g[6]
		var long: float = g[4]
		var from: float = float(g[5]) - zero[ti]
		var vein: bool = _g.tubes[ti].size() > 3 and _g.tubes[ti][3]
		var inv := 1.0 / ab.length_squared()
		var m := maxf(ra, ra + rd) + pad / h
		var lo := (p0.min(p0 + ab) - Vector3.ONE * m).ceil()
		var hi := (p0.max(p0 + ab) + Vector3.ONE * m).floor()
		var x0 := maxi(0, int(lo.x))
		var x1 := mini(nx - 1, int(hi.x))
		for z in range(maxi(0, int(lo.z)), mini(nz - 1, int(hi.z)) + 1):
			for y in range(maxi(0, int(lo.y)), mini(ny - 1, int(hi.y)) + 1):
				var at := z * sz + y * sy + x0
				var v := Vector3(x0, y, z) - p0
				for x in range(x0, x1 + 1):
					var u := clampf(v.dot(ab) * inv, 0.0, 1.0)
					var d := (v - ab * u).length() - ra - rd * u
					if d < m - ra:
						if T[at] != ti:
							if T[at] < 0:
								seen.append(at)
							else:
								F[at] = _melt(F[at], C[at], k / h)
							T[at] = ti
							C[at] = d
						elif d < C[at]:
							C[at] = d
						var w := (m - ra) - maxf(d, -1.0)
						w = w * w
						w = w * w
						W[at] += w
						A[at] += (v - ab * u) * w
						P[at] += (from + u * long) * w
						if vein:
							if one[at] == ti:
								D1[at] = minf(D1[at], d)
							elif d < D1[at]:
								D2[at] = D1[at]
								D1[at] = d
								one[at] = ti
							elif d < D2[at]:
								D2[at] = d
						if d < B[at]:
							B[at] = d
							S[at] = si
					at += 1
					v.x += 1.0
	var wide := 0.26 * r0 / h
	for at in seen:
		F[at] = _melt(F[at], C[at], k / h)
		var gap := (D2[at] - D1[at]) / wide
		if gap < 2.0:
			gap = exp(-gap * gap * 2.0) * smoothstep(1.2 * wide, 0.2 * wide, D1[at] - F[at])
			F[at] += gap * 0.14 * _f.veins * r0 / h
			D2[at] = gap * minf(1.0, _f.veins * 1.4)
		else:
			D2[at] = 0.0
	# кожа: по точке в каждой клетке, где поле меняет знак
	var id := PackedInt32Array()
	id.resize(n)
	id.fill(-1)
	var cells := PackedInt32Array()
	var off := PackedInt32Array([0, 1, sy, sy + 1, sz, sz + 1, sz + sy, sz + sy + 1])
	var base := _v.size()
	for at0 in seen:
		# клетка — та, у которой эта точка дальний угол нуля: так каждая встретится, ведь вся полоса вокруг кожи пройдена
		var f0 := F[at0]
		if absf(f0) > 3.2:
			continue
		var ix := at0 % nx
		var iy := (at0 / nx) % ny
		var iz := at0 / sz
		if ix < 1 or iy < 1 or iz < 1 or ix >= nx - 2 or iy >= ny - 2 or iz >= nz - 2:
			continue
		var f1 := F[at0 + 1]
		var f2 := F[at0 + sy]
		var f3 := F[at0 + sy + 1]
		var f4 := F[at0 + sz]
		var f5 := F[at0 + sz + 1]
		var f6 := F[at0 + sz + sy]
		var f7 := F[at0 + sz + sy + 1]
		var ins := int(f0 < 0.0) + int(f1 < 0.0) + int(f2 < 0.0) + int(f3 < 0.0) + int(f4 < 0.0) + int(f5 < 0.0) + int(f6 < 0.0) + int(f7 < 0.0)
		if ins == 0 or ins == 8:
			continue
		f1 = minf(f1, 2.0); f2 = minf(f2, 2.0); f3 = minf(f3, 2.0); f4 = minf(f4, 2.0); f5 = minf(f5, 2.0); f6 = minf(f6, 2.0); f7 = minf(f7, 2.0)
		var gx := f1 + f3 + f5 + f7 - f0 - f2 - f4 - f6
		var gy := f2 + f3 + f6 + f7 - f0 - f1 - f4 - f5
		var gz := f4 + f5 + f6 + f7 - f0 - f1 - f2 - f3
		var gr := Vector3(gx, gy, gz) * 0.25
		var val := (f0 + f1 + f2 + f3 + f4 + f5 + f6 + f7) * 0.125
		var q := Vector3(0.5, 0.5, 0.5) - gr * clampf(val / maxf(gr.length_squared(), 0.05), -1.2, 1.2)
		q = q.clamp(Vector3(-0.1, -0.1, -0.1), Vector3(1.1, 1.1, 1.1))
		var pos := o + (Vector3(ix, iy, iz) + q) * h
		# вогнуто — складка между жилами, выпукло — ребро
		var lap := minf(F[at0 - 1], 2.5) + minf(F[at0 + 2], 2.5) + minf(F[at0 - sy], 2.5) + minf(F[at0 + 2 * sy], 2.5) + minf(F[at0 - sz], 2.5) + minf(F[at0 + 2 * sz], 2.5) - 6.0 * val
		var g: Array = segs[S[at0]]
		var bend := lap * lerpf(g[2], g[3], 0.5) / h * 0.44      # у свободной ветви здесь единица
		var fold := smoothstep(0.7, -0.1, bend)
		var a: Vector3 = g[0]
		var ab := (g[1] as Vector3) - a
		var along := ab.normalized().dot(q) * h
		var away := A[at0] / W[at0] * h + q * h - ab.normalized() * along
		id[at0] = _v.size()
		cells.append(at0)
		_v.append(pos)
		_n.append(gr.normalized())
		_c.append(Color.WHITE)
		_u.append(Vector2.ZERO)
		_w.append(Vector2(maxf(fold, D2[at0] * 0.9), D2[at0]))
		_q.append_array([away.x, away.y, away.z, P[at0] / W[at0] + along])
	# между соседними клетками — по четырёхугольнику на каждое ребро, где меняется знак
	var i_from := _i.size()
	for at in cells:
		var s0 := F[at] < 0.0
		for ax in 3:
			var d: int = [1, sy, sz][ax]
			var s1 := F[at + d] < 0.0
			if s0 == s1:
				continue
			var e1: int = [sy, sz, 1][ax]
			var e2: int = [sz, 1, sy][ax]
			var i0 := id[at]
			var i1 := id[at - e1]
			var i2 := id[at - e1 - e2]
			var i3 := id[at - e2]
			if i1 < 0 or i2 < 0 or i3 < 0:
				continue
			if s0:
				_i.append_array([i0, i2, i1, i0, i3, i2])
			else:
				_i.append_array([i0, i1, i2, i0, i2, i3])
	_relax(base, i_from)

# сетка по клеткам чуть рябит: вершины подтягиваются к соседям, нормали берутся с готовой поверхности
func _relax(base: int, from: int) -> void:
	var n := _v.size() - base
	for turn in 2:
		var sum := PackedVector3Array()
		sum.resize(n)
		var num := PackedInt32Array()
		num.resize(n)
		for i in range(from, _i.size(), 6):
			var a := _i[i] - base
			var c := _i[i + 5] - base if _i[i + 1] == _i[i + 5] else _i[i + 2] - base
			var q := PackedInt32Array([a, _i[i + 1] - base, _i[i + 2] - base, (_i[i + 4] - base) if (_i[i + 4] != _i[i + 1] and _i[i + 4] != _i[i + 2]) else c])
			var mid := (_v[base + q[0]] + _v[base + q[1]] + _v[base + q[2]] + _v[base + q[3]]) * 0.25
			for p in q:
				sum[p] += mid
				num[p] += 1
		for p in n:
			if num[p] > 0:
				var to := sum[p] / float(num[p])
				# первый проход сглаживает, второй возвращает толщину
				_v[base + p] = _v[base + p].lerp(to, 0.62 if turn == 0 else -0.3)
	var nn := PackedVector3Array()
	nn.resize(n)
	for i in range(from, _i.size(), 3):
		var a := _i[i]
		var b := _i[i + 1]
		var c := _i[i + 2]
		var f := (_v[c] - _v[a]).cross(_v[b] - _v[a])
		nn[a - base] += f
		nn[b - base] += f
		nn[c - base] += f
	# по две соседние вершины на ребро: свет ложится мягко, без ряби
	for turn in 2:
		var sum := nn.duplicate()
		for i in range(from, _i.size(), 3):
			var f := nn[_i[i] - base] + nn[_i[i + 1] - base] + nn[_i[i + 2] - base]
			for e in 3:
				sum[_i[i + e] - base] += f * 0.3
		nn = sum
	# складки и рёбра тоже без зубцов
	for turn in 2:
		var sum := PackedVector2Array()
		sum.resize(n)
		var num := PackedInt32Array()
		num.resize(n)
		for i in range(from, _i.size(), 3):
			var f := _w[_i[i]] + _w[_i[i + 1]] + _w[_i[i + 2]]
			for e in 3:
				sum[_i[i + e] - base] += f
				num[_i[i + e] - base] += 3
		for p in n:
			if num[p] > 0:
				_w[base + p] = sum[p] / float(num[p])
	for p in n:
		_c[base + p] = _wood(_v[base + p], _w[base + p].x)
	for p in n:
		if nn[p].dot(_n[base + p]) < 0.0:
			nn[p] = -nn[p]
		_n[base + p] = nn[p].normalized()

static func _melt(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25

func _wood(p: Vector3, fold: float) -> Color:
	var dark := 0.35 * smoothstep(0.0, 0.3, (p.y - _g.crown_y0) / maxf(_g.H, 0.1)) if p.y > _g.crown_y0 else 0.0
	var c := _f.bark_a.lerp(_f.bark_b, clampf(fold * 0.8 + dark, 0.0, 1.0))
	return Color(c, 1.0)

# простая трубка; вблизи — только там, где тело уже слишком тонкое для общей кожи
func _skin(t: Array, lod: int) -> void:
	var pts: PackedVector3Array = t[0]
	var rr: PackedFloat32Array = t[1]
	var thin := 2.1 * maxf(0.02, _g.r0 * float(BODY[lod])) if lod < 2 else INF
	var sides: int = [7 if int(t[2]) == 0 else 5, 4, 4][lod]
	var step: int = [1 if int(t[2]) == 0 else 2, 2, 4][lod]
	var ids := PackedInt32Array()
	var runs := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		runs.append(runs[i - 1] + pts[i].distance_to(pts[i - 1]))
	for i in pts.size():
		if (i % step == 0 or i == pts.size() - 1) and (minf(rr[i], rr[mini(i + 1, pts.size() - 1)]) < thin):
			ids.append(i)
	if ids.size() < 2:
		return
	var x := Vector3.ZERO
	var base := _v.size()
	for q in ids.size():
		var i := ids[q]
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if q == 0:
			x = d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.FORWARD)
		x = (x - d * x.dot(d)).normalized()
		var y := d.cross(x)
		for s in sides:
			var a := TAU * float(s) / float(sides)
			var n := x * cos(a) + y * sin(a)
			_v.append(pts[i] + n * rr[i])
			_n.append(n)
			_c.append(_wood(pts[i], 0.0))
			_u.append(Vector2.ZERO)
			_w.append(Vector2.ZERO)
			_q.append_array([n.x * rr[i], n.y * rr[i], n.z * rr[i], runs[i]])
	for q in ids.size() - 1:
		if ids[q + 1] - ids[q] > step:      # между двумя тонкими концами — толстая середина
			continue
		for s in sides:
			var a := base + q * sides + s
			var a2 := base + q * sides + (s + 1) % sides
			_i.append_array([a, a2, a + sides, a2, a2 + sides, a + sides])

# ───── листва ─────

func _card() -> float:
	var r := pow(maxf(_g.size.x * _g.size.y, 0.01), 0.35)
	return clampf((0.5 if _f.plant == 0 else 0.44) * r, 0.1, 2.6) * _f.leaf_big

func _quad(p: Vector3, n: Vector3, w: float, h: float, ang: float, col: Color, down := 0.0) -> void:
	var b := _v.size()
	var cs := cos(ang)
	var sn := sin(ang)
	for k in 4:
		var x := (-0.5 if k == 0 or k == 3 else 0.5)
		var y := (0.5 if k < 2 else -0.5)
		_v.append(p)
		_n.append(n)
		_c.append(col)
		_u.append(Vector2(x + 0.5, 0.5 - y))
		var q := Vector2(x * w, (y - down) * h)
		_w.append(Vector2(q.x * cs - q.y * sn, q.x * sn + q.y * cs))
	_i.append_array([b, b + 1, b + 2, b, b + 2, b + 3])

# насколько точка внутри других комков: там листьев не видно
func _hidden(p: Vector3, own: int) -> bool:
	for i in _g.balls.size():
		if i != own:
			var b: Array = _g.balls[i]
			if ((p - (b[0] as Vector3)) / (b[1] as Vector3)).length_squared() < 0.62:
				return true
	return false

func _two(p: Vector3, k: float) -> float:
	if _f.leaf_two_part <= 0.0:
		return 0.0
	if _f.leaf_two_how == 0:
		return k
	var t := clampf((p.y - _g.crown_y0) / maxf(_g.crown_y1 - _g.crown_y0, 0.1), 0.0, 1.0)
	if _f.leaf_two_how == 2:
		t = 1.0 - t
	return smoothstep(-0.18, 0.18, t - 1.0 + _f.leaf_two_part * 1.1 + _rn.randf_range(-0.08, 0.08))

func _leaves(lod: int) -> void:
	_at.clear()
	if _g.balls.is_empty():
		return
	var card := _card() * float(LOD[lod][1])
	var area := 0.0
	for b: Array in _g.balls:
		var r: Vector3 = b[1]
		area += r.x * (r.x + 2.0 * r.y)
	var want := area / pow(_card(), 2.0) * 9.5 * _f.fluffy * look.amount
	var cut := minf(1.0, float(MOST) * look.amount / maxf(want, 1.0)) * float(LOD[lod][0])
	if want * cut < 14.0:
		cut = minf(1.0, 14.0 / maxf(want, 1.0))
	card *= pow(maxf(1.0, want * float(LOD[lod][0]) / maxf(want * cut, 1.0)), 0.35)
	var fir := _f.crown_form == 2
	var dome := _f.crown_form in [9, 10]
	var fan := 0.22 if not fir and _f.leaf_form != 6 else 0.0      # веточка растёт от своей точки наружу
	if fir:
		cut *= 2.2
		card *= 0.85
	# волны, которые мнут комки: без них крона — стопка шаров; и дыры, сквозь которые видно небо
	var one_ := 1.0 - _f.clumps
	var shape := _f.plant == 0 and _f.crown_form in [6, 7, 8]      # сердце, месяц и завиток должны узнаваться: их не мнём
	var ns := FastNoiseLite.new()
	ns.seed = _g.seed_k & 0xffff
	ns.noise_type = FastNoiseLite.TYPE_SIMPLEX
	ns.fractal_type = FastNoiseLite.FRACTAL_NONE
	ns.frequency = 0.9 / maxf(_g.size.x * 0.5 + _g.size.y * 0.5, 0.1)
	for bi in _g.balls.size():
		var b: Array = _g.balls[bi]
		var c: Vector3 = b[0]
		var r: Vector3 = b[1]
		var n := maxi(3, roundi(want * cut * r.x * (r.x + 2.0 * r.y) / area))
		var small := minf(card, maxf(r.x, r.y) * 1.5)
		var spin := _rn.randf() * TAU
		for i in n:
			var y := 1.0 - 1.62 * (float(i) + 0.5) / float(n)      # снизу листьев мало: комок сверху круглый, снизу рваный
			var a := spin + float(i) * 2.39996
			var w := sqrt(maxf(0.0, 1.0 - y * y))
			var dir := Vector3(cos(a) * w, y, sin(a) * w)
			if dome and y < 0.0:                              # низ у купола плоский
				dir.y *= 0.22
			var deep := 0.84 + _rn.randf_range(-0.16, 0.12) + _rn.randf_range(-0.1, 0.3) * _f.ragged * _f.ragged
			var stray := not fir and _rn.randf() < 0.1 + 0.16 * _f.ragged      # выбившиеся веточки: край не гладкий
			if stray:
				deep += _rn.randf_range(0.04, 0.17)
			if not fir and _rn.randf() < 0.45 * one_:            # часть листвы в глубине: сквозь просветы видна тёмная зелень
				deep *= _rn.randf_range(0.55, 0.95)
			var p := c + dir * r * deep
			if not fir and one_ > 0.0:
				var big := r.x * (0.12 if shape else 0.2 if dome else 0.55) * one_
				p += Vector3(ns.get_noise_3dv(p), ns.get_noise_3dv(p + Vector3(91, 0, 0)) * 0.8, ns.get_noise_3dv(p + Vector3(0, 0, 57))) * big
				var out := ((p - _g.mid) / _g.size).length()
				if out > 1.08:                                   # одиночные пучки не висят в воздухе отдельно от кроны
					p = _g.mid + (p - _g.mid) * 1.08 / out
				if not shape and ns.get_noise_3dv(p * 2.1 + Vector3(0, 33, 0)) < -1.0 + _f.airy * 0.95 + (0.35 if stray else 0.0):
					continue
			if fir:                                           # ярус ёлки: юбка, край опущен
				var k := pow(_rn.randf(), 0.42)
				p = c + Vector3(cos(a) * r.x * k, r.y * (0.75 - 1.5 * k * k) + _rn.randf_range(-0.06, 0.06) * r.x, sin(a) * r.x * k)
				dir = Vector3(cos(a) * k, 0.75 - 0.4 * k, sin(a) * k).normalized()
			if p.y < 0.06 or _hidden(p, bi):
				continue
			_at.append(p)
			var from_mid := ((p - _g.mid) / _g.size).limit_length(1.0)
			var nn := (dir * lerpf(0.22, 0.8, _f.clumps) + from_mid.normalized() * lerpf(0.9, 0.4, _f.clumps) + Vector3(0, 0.12, 0)).normalized()
			var h := clampf((p.y - _g.crown_y0) / maxf(_g.crown_y1 - _g.crown_y0, 0.1), 0.0, 1.0)
			# низ комка и низ кроны темнее, глубина тоже
			var tone := 0.5 + (h - 0.55) * 0.22 + dir.y * 0.3 - 0.05 - clampf(0.84 - deep, 0.0, 0.3) * 0.7 + _rn.randf_range(-0.05, 0.05)
			if not fir:                                       # единая крона: свет сверху вниз по всему дереву, пятнами, а не на каждом комке
				var all := 0.5 + (h - 0.5) * 0.34 + (from_mid.length() - 0.75) * 0.42 + ns.get_noise_3dv(p * 2.6) * 0.2 + _rn.randf_range(-0.11, 0.11)
				tone = lerpf(all, tone, _f.clumps)
				if dome:                                     # каждый купол светлый сверху и темнеет книзу, вся крона тоже; внутри спокойно
					tone = 0.5 + (h - 0.45) * 0.42 + (dir.y - 0.35) * lerpf(0.12, 0.5, _f.clumps) - clampf(0.84 - deep, 0.0, 0.4) * 0.5 + ns.get_noise_3dv(p * 1.7) * 0.12 + _rn.randf_range(-0.035, 0.035)
			if fir:
				tone = 0.44 + (h - 0.5) * 0.2 + (Vector2(p.x - c.x, p.z - c.z).length() / r.x - 0.55) * 0.35 + _rn.randf_range(-0.05, 0.05)
			var s := small * (_rn.randf_range(0.4, 0.62) if stray else _rn.randf_range(0.6, 1.12))
			_quad(p, nn, s, s * (1.0 + fan * 0.6), _rn.randf_range(-0.5, 0.5), Color(clampf(tone, 0.0, 1.0), _two(p, b[2]), 1.0, 0.0), -fan)

func _ropes(lod: int) -> void:
	var step: int = [1, 2, 3][lod]
	for i in range(0, _g.ropes.size(), step):
		var r: Array = _g.ropes[i]
		var p: Vector3 = r[0]
		var len_: float = r[1]
		var w := minf(_card() * 1.25, len_ * 0.6) * (1.0 + 0.45 * float(step - 1))
		var h := clampf((p.y - _g.crown_y0) / maxf(_g.crown_y1 - _g.crown_y0, 0.1), 0.0, 1.0)
		_quad(p, ((r[3] as Vector3) + Vector3(0, 0.25, 0)).normalized(), w, len_, 0.0, Color(0.42 + h * 0.12 + _rn.randf_range(-0.06, 0.06), _two(p - Vector3(0, len_ * 0.5, 0), 0.0), 1.0, 1.0), 0.5)

# украшения держатся за настоящие веточки: комки листвы мнутся, и по самим комкам плоды висели бы в воздухе
func _decor_leaves(lod: int) -> void:
	var own := _at
	if _g.leaf_at.is_empty():                                     # ближней сетки ещё не было: веточки те же, сами листья не нужны
		_rn.seed = _g.seed_k
		_leaves(0)
		_g.leaf_at = _at.duplicate()
		for a: Variant in [_v, _n, _c, _u, _w, _i]:
			a.clear()
	var at := _g.leaf_at
	if at.is_empty():
		return
	_rn.seed = _g.seed_k + 77                                     # во всех сетках на одних местах
	var card := _card()
	var hangs := _f.decor >= 2
	var lamp := _f.decor in [4, 5]
	var s := float([0.0, 0.34, 0.42, 0.3, 0.62, 0.42][_f.decor]) * _f.decor_big * clampf(pow(_g.H / 6.0, 0.35), 0.45, 1.6)
	var reach := pow(card * float(LOD[lod][1]) * 0.3, 2.0)
	var put := PackedVector3Array()
	for t in _f.decor_many * 30:
		if put.size() >= _f.decor_many:
			break
		var p := at[_rn.randi() % at.size()]
		var k := _rn.randf_range(0.8, 1.2)
		var turn := _rn.randf_range(-0.4, 0.4)
		var from_mid := (p - _g.mid) / _g.size
		var h := (p.y - _g.crown_y0) / maxf(_g.crown_y1 - _g.crown_y0, 0.1)
		if from_mid.length() < 0.68 or p.y < s * 1.0 or h > (0.4 if lamp else 0.9 if hangs else 2.0):
			continue
		var close := false
		for o in put:
			close = close or o.distance_squared_to(p) < s * s * 1.2
		if close:
			continue
		put.append(p)
		if lod == 2 and put.size() % 3 != 0:
			continue
		var held := lod == 0
		for o in own:
			if held:
				break
			held = o.distance_squared_to(p) < reach
		if not held:                                              # издали листвы меньше: без веточки и плода нет
			continue
		var dir := from_mid.normalized()
		var big := s * k * (1.0 if lod < 2 else 1.5)
		p += Vector3(dir.x, 0.0 if hangs else dir.y, dir.z) * card * 0.12      # черешок в листьях, к глазу плод выдвигает шейдер
		if lamp:
			p.y -= card * 0.3
		_quad(p, dir, big, big, 0.0 if hangs else turn, Color(0.5, 0, 0.6, 1.0 if hangs else 0.0), 0.5 if hangs else 0.0)

func _decor(lod: int) -> void:
	if not _g.balls.is_empty():
		_decor_leaves(lod)
		return
	_rn.seed = _g.seed_k + 77                                     # во всех сетках на одних местах
	var hangs := _f.decor >= 2
	var s := float([0.0, 0.34, 0.42, 0.3, 0.62, 0.42][_f.decor]) * _f.decor_big * clampf(pow(_g.H / 6.0, 0.35), 0.45, 1.6)
	var many := _f.decor_many
	var src: Array = _g.balls if not _g.balls.is_empty() else _g.caps
	if src.is_empty():
		return
	var tries := 0
	var made := 0
	while made < many and tries < many * 8:
		tries += 1
		var bi := _rn.randi() % src.size()
		var b: Array = src[bi]
		var r: Vector3 = b[1] if b[1] is Vector3 else Vector3(b[1], b[2], b[1])
		var y := _rn.randf_range(-0.35, 0.9) if not hangs else _rn.randf_range(-0.75, 0.35)
		if _f.decor in [4, 5]:
			y = _rn.randf_range(-0.6, -0.1)
		var a := _rn.randf() * TAU
		var w := sqrt(1.0 - y * y)
		var dir := Vector3(cos(a) * w, y, sin(a) * w)
		var p := (b[0] as Vector3) + dir * r * 1.02
		if p.y < s * 0.5 or (b[1] is Vector3 and _hidden(p, bi)):
			continue
		made += 1
		if lod == 2 and made % 3 != 0:
			continue
		var big := s * _rn.randf_range(0.8, 1.2) * (1.0 if lod < 2 else 1.5)
		if _f.decor in [4, 5]:
			p.y -= s * _rn.randf_range(0.1, 0.7)
		_quad(p + dir * _card() * 0.28, dir, big, big, _rn.randf_range(-0.4, 0.4) if not hangs else 0.0, Color(0.5, 0, 0.6, 1.0 if hangs else 0.0), 0.5 if hangs else 0.0)

# ───── шляпка гриба ─────

func _cap(c: Array, lod: int) -> void:
	var o: Vector3 = c[0]
	var w: float = c[1]
	var h: float = c[2]
	var up: Vector3 = c[3]
	var x := up.cross(Vector3.FORWARD).normalized()
	var z := x.cross(up)
	var n: int = [18, 11, 7][lod]
	# профиль от макушки к краю и под шляпку: [доля радиуса, доля высоты]
	var prof := [[0.0, 1.0], [0.22, 0.97], [0.45, 0.87], [0.67, 0.68], [0.85, 0.42], [0.96, 0.16], [1.0, -0.02], [0.95, -0.10], [0.8, -0.02], [0.45, 0.10], [0.12, 0.12]]
	var base := _v.size()
	var turn := _rn.randf() * TAU
	for i in prof.size():
		var a0: Array = prof[maxi(0, i - 1)]
		var a1: Array = prof[mini(prof.size() - 1, i + 1)]
		var t := Vector2((float(a1[0]) - float(a0[0])) * w, (float(a1[1]) - float(a0[1])) * h)
		var nn := Vector2(-t.y, t.x).normalized()
		for s in n + 1:
			var a := TAU * float(s) / float(n)
			var o2 := x * cos(a) + z * sin(a)
			var wave := 1.0 + 0.05 * sin(a * 3.0 + turn) * _f.ragged * 2.0
			_v.append(o + o2 * w * float(prof[i][0]) * wave + up * h * float(prof[i][1]))
			_n.append((o2 * nn.x + up * nn.y).normalized() if i > 0 else up)
			var col := _f.leaf_light.lerp(_f.leaf_mid, smoothstep(0.0, 0.55, float(prof[i][0]))).lerp(_f.leaf_dark, 0.65 * smoothstep(0.7, 1.0, float(prof[i][0])))
			if i > 6:
				col = _f.bark_a.lerp(_f.bark_b, 0.25 + 0.5 * (1.0 - float(prof[i][0])))
			_c.append(Color(col, 0.0))
			_u.append(Vector2(float(s) / float(n), float(i)))
	for i in prof.size() - 1:
		for s in n:
			var a := base + i * (n + 1) + s
			var b := a + n + 1
			_i.append_array([a, b, a + 1, a + 1, b, b + 1])
	if not _f.spots or lod == 2:
		return
	var rn := RandomNumberGenerator.new()
	rn.seed = _g.seed_k + int(w * 1000.0)
	for q in 10:
		var k := sqrt((float(q) + 0.3) / 10.0) * 0.88
		var a := float(q) * 2.39996 + turn
		var r := w * rn.randf_range(0.07, 0.15) * (1.0 - k * 0.3)
		var j := 0
		while float(prof[j + 1][0]) < k:
			j += 1
		var f_ := (k - float(prof[j][0])) / (float(prof[j + 1][0]) - float(prof[j][0]))
		var y := lerpf(prof[j][1], prof[j + 1][1], f_)
		var sl := Vector2((float(prof[j + 1][0]) - float(prof[j][0])) * w, (float(prof[j + 1][1]) - float(prof[j][1])) * h).normalized()
		var o2 := x * cos(a) + z * sin(a)
		var nn := (o2 * -sl.y + up * sl.x).normalized()
		var side := up.cross(o2).normalized()
		var along := side.cross(nn)
		var p := o + o2 * w * k + up * h * y
		var m: int = 7 if lod == 0 else 5
		var b0 := _v.size()
		_v.append(p + nn * (r * 0.2 + w * 0.02))
		_n.append(nn)
		_c.append(Color(_f.spots_color, 0.0))
		_u.append(Vector2.ZERO)
		for s in m:
			var b := TAU * float(s) / float(m)
			var e := side * cos(b) + along * sin(b)
			_v.append(p + e * r + nn * (w * 0.02 - r * 0.12))
			_n.append((nn + e * 0.7).normalized())
			_c.append(Color(_f.spots_color, 0.0))
			_u.append(Vector2.ZERO)
		for s in m:
			_i.append_array([b0, b0 + 1 + s, b0 + 1 + (s + 1) % m])

## крошечный треугольник с тем же набором данных, что у сеток растений (ShaderWarm)
static func scrap(wood: bool) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE])
	if not wood:
		a[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
