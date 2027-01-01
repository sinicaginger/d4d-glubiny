@tool
class_name AnimeBuild
extends RealBuild
## ПОСТРОЙКИ И ВЕЩИ ИЗ КОРОБОК В АНИМЕ-ВИДЕ (галочка things в config/anime.tres). Код мира складывает их из коробок, как и раньше
## (_vox_box, _rl_part в 07f_surface.gd), а здесь из тех же частей получаются доски со скруглёнными краями, кладка из камней,
## черепица по штуке, круглые бочки и столбы. Мазки и свет — как у своего дома (HomeLook, shaders/home_toon.gdshader).

const LAYER := {"wood": HomeLook.WOOD, "stone": HomeLook.STONE, "rock": HomeLook.STONE, "metal": HomeLook.STONE, "tiles": HomeLook.TILE, "glow": HomeLook.GLOW, "cloth": HomeLook.CLOTH, "leaf": HomeLook.LEAF}

var h: HomeLook
var _rocks: Array = []        # [сетка камня, где стоит]
static var _soft := {}

static func on() -> bool:
	return AnimeBody.conf().things

## одна сетка из записанных частей
static func make(parts: Array, k: RealMesh) -> ArrayMesh:
	var b := AnimeBuild.new()
	b.kit = k
	b.h = HomeLook.new(HomeDef.new())
	b.h._r.seed = hash(str(parts[0])) if not parts.is_empty() else 1
	for p: Array in parts:
		b._part(p)
	return b.done()

func done() -> ArrayMesh:
	var hub := Node3D.new()
	var mi := h.flush(hub)
	var mesh := mi.mesh as ArrayMesh if mi != null else ArrayMesh.new()
	hub.free()
	for q: Array in _rocks:
		var m: ArrayMesh = q[0]
		if m == null:
			continue
		var st := SurfaceTool.new()
		st.append_from(m, 0, q[1])
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, m.surface_get_material(0))
	return mesh

## коробочка со скруглёнными краями вместо простой: вершины без цвета, материал ставит тот, кто зовёт
static func soft_box(size: Vector3, most := 0.05) -> ArrayMesh:
	var key := Vector4(snappedf(size.x, 0.001), snappedf(size.y, 0.001), snappedf(size.z, 0.001), most)
	if _soft.size() > 3000:
		_soft.clear()
	if not _soft.has(key):
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var hs := size * 0.5
		var be := minf(most, minf(hs.x, minf(hs.y, hs.z)) * 0.5)
		for q: Array in HomeLook._box_table():
			v.append((q[0] as Vector3) * (hs - Vector3.ONE * be) + (q[1] as Vector3) * be)
			n.append(q[1])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_soft[key] = m
	return _soft[key]

func _part(p: Array) -> void:
	if String(p[0]) == "path":
		_stones(p[1])
	elif String(p[0]) == "scarecrow":
		_scarecrow(p[1], p[2], p[3])
	elif String(p[0]) == "picket":          # штакетина с острым верхом: [низ, полширины, высота, цвет]
		var w: float = p[2]
		var t: float = p[3]
		h.plate(Transform3D(Basis.IDENTITY, p[1]), PackedVector2Array([Vector2(-w, 0), Vector2(w, 0), Vector2(w, t - w * 1.1), Vector2(0, t), Vector2(-w, t - w * 1.1)]), 0.02, 0.07, HomeLook.WOOD, h._vary(p[4], 0.1), 0.014)
	elif String(p[0]) == "strip":           # жердь по точкам: [точки, ширина, толщина, цвет]
		h.sweep(p[1], Vector3.UP, p[2], p[3], HomeLook.WOOD, h._vary(p[4], 0.08))
	elif String(p[0]) == "lantern":
		h.lantern(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(p[2])), p[1]))
	else:
		super(p)

func _layer(kind: String) -> int:
	return LAYER.get(kind, HomeLook.PLASTER)

# ───── ГРАНИ ─────

func _poly(kind: String, pts: Array, nn: Array, u: Vector3, vd: Vector3, col: Color, org := Vector3.ZERO) -> void:
	if kind == "tiles":
		_tiles(pts, nn[0], u, vd, col)
		return
	var uv := pts.map(func(p: Vector3) -> Vector2: return Vector2((p - org).dot(vd), (p - org).dot(u)) if kind == "wood" else Vector2((p - org).dot(u), (p - org).dot(vd)))
	var c := h._col(col, _layer(kind))
	var n0: Vector3 = nn[0]
	for i in range(2, pts.size()):
		h._tri(pts[0], pts[i - 1], pts[i], n0, nn[i - 1] if i - 1 < nn.size() else n0, nn[i] if i < nn.size() else n0, uv[0], uv[i - 1], uv[i], c)

func _box(mn: Vector3, mx: Vector3, col: Color, kind := "", xf := Transform3D.IDENTITY, bevel := -1.0) -> void:
	if kind == "":
		kind = guess(col)
	var a := mn.min(mx)
	var s := mx.max(mn) - a
	var low := minf(s.x, minf(s.y, s.z))
	if low < 0.002:
		return
	if kind == "glass":
		_pane(a, s, xf)
		return
	var lay := _layer(kind)
	var be := clampf(low * 0.26, 0.004, 0.075) if bevel < 0.0 else 0.01
	if bevel < 0.0 and kind == "wood":
		# широкий щит — из отдельных досок вдоль длинной стороны
		var ax := [0, 1, 2]
		ax.sort_custom(func(i: int, j: int) -> bool: return s[i] > s[j])
		var n := clampi(roundi(s[ax[1]] / 0.34), 1, 16)
		if n > 1 and low < 0.6 and s[ax[1]] > low * 1.9:
			var st := s[ax[1]] / float(n)
			for i in n:
				var q := a
				q[ax[1]] += st * float(i)
				var z := s
				z[ax[1]] = st - minf(0.012, st * 0.06)
				var t: float = h._r.randf_range(-0.03, 0.0) * minf(1.0, s[ax[0]])
				q[ax[0]] -= t * 0.5
				z[ax[0]] += t
				h.box(xf * Transform3D(Basis.IDENTITY, q + z * 0.5), z, lay, h._vary(col, 0.1), minf(be, 0.03), 0.004)
			return
		h.box(xf * Transform3D(Basis.IDENTITY, a + s * 0.5), s, lay, h._vary(col, 0.07), minf(be, 0.045), minf(low * 0.03, 0.012))
		return
	if bevel < 0.0 and kind in ["stone", "rock"] and low > 0.35 and s.y > 0.9:
		_masonry(a, s, col, xf)
		return
	h.box(xf * Transform3D(Basis.IDENTITY, a + s * 0.5), s, lay, h._vary(col, 0.05), be, minf(low * 0.03, 0.015) if kind in ["stone", "rock"] else 0.0)

# столб или стенка из камня: ряды неровных блоков со сдвигом
func _masonry(a: Vector3, s: Vector3, col: Color, xf: Transform3D) -> void:
	var rows := clampi(roundi(s.y / clampf(maxf(s.x, s.z) * 0.45, 0.36, 0.9)), 1, 14)
	var rh := s.y / float(rows)
	var lx := s.x >= s.z
	var ln := s.x if lx else s.z
	for r in rows:
		var n := clampi(roundi(ln / (rh * 1.7)), 1, 9)
		if n == 1 and r % 2 == 1 and ln > rh * 1.2:
			n = 2
		var at := 0.0
		for i in n:
			var w := ln / float(n) if n < 2 else (ln / float(n)) * (1.0 + (0.3 if r % 2 == 0 else -0.3) * (1.0 if i == 0 else (-1.0 if i == n - 1 else 0.0)))
			var out := h._r.randf_range(-0.01, 0.028)
			var z := Vector3(w, rh, s.z + out * 2.0) if lx else Vector3(s.x + out * 2.0, rh, w)
			var c := a + Vector3(at + w * 0.5 if lx else s.x * 0.5, rh * (float(r) + 0.5), s.z * 0.5 if lx else at + w * 0.5)
			h.box(xf * Transform3D(Basis.IDENTITY, c), z, HomeLook.STONE, h._vary(col, 0.1), minf(0.055, rh * 0.16), 0.016)
			at += w

func _pane(a: Vector3, s: Vector3, xf: Transform3D) -> void:
	var m := a + s * 0.5
	for f: float in [-1.0, 1.0]:
		var q := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
		for e: Vector2 in q:
			h._gv.append(xf * (m + Vector3(e.x * s.x * 0.5 * f, e.y * s.y * 0.5, s.z * 0.5 * f)))
			h._gn.append(xf.basis.z * f)
			h._gu.append(Vector2(e.x * s.x * 0.5, (e.y + 1.0) * s.y * 0.5))

# скат: ряды черепицы от края pts[0]–pts[1] вверх, снизу доска
func _tiles(pts: Array, n: Vector3, u: Vector3, vd: Vector3, col: Color) -> void:
	var o: Vector3 = pts[0]
	var up := -vd
	var p2 := pts.map(func(p: Vector3) -> Vector2: return Vector2((p - o).dot(u), (p - o).dot(up)))
	var high := 0.0
	var area := 0.0
	for i in p2.size():
		high = maxf(high, p2[i].y)
		area += (p2[i] as Vector2).cross(p2[(i + 1) % p2.size()]) * 0.5
	var s := maxf(1.25, sqrt(absf(area) / 0.077 / 520.0))
	var c := h._col(col.darkened(0.35), HomeLook.TILE)
	for i in range(2, pts.size()):
		h._tri(pts[0], pts[i - 1], pts[i], n, n, n, p2[0], p2[i - 1], p2[i], c)
	var side := u if u.cross(n).dot(vd) < 0.0 else -u       # X, Y, Z черепицы: вдоль, наружу, вниз
	var tile := h._tile()
	var tilt := Basis(side, n, side.cross(n)) * Basis(Vector3.RIGHT, 0.12)
	var row := 0
	var y := 0.16 * s
	while y < high:
		var x0 := INF
		var x1 := -INF
		for i in p2.size():
			var a: Vector2 = p2[i]
			var b: Vector2 = p2[(i + 1) % p2.size()]
			if (a.y <= y) != (b.y <= y):
				var x := lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
				x0 = minf(x0, x)
				x1 = maxf(x1, x)
		if x1 > x0:
			var m := maxi(1, roundi((x1 - x0) / (0.33 * s)))
			var w := (x1 - x0) / float(m)
			var from := 0.5 if row % 2 == 0 else 0.0
			var cnt := m if row % 2 == 0 else m + 1
			for i in cnt:
				var x := x0 + w * (float(i) + from)
				var half := row % 2 == 1 and (i == 0 or i == cnt - 1)
				if half:
					x += w * 0.25 * (1.0 if i == 0 else -1.0)
				h._put(tile, Transform3D(tilt.scaled_local(Vector3(w / 0.4 * (0.5 if half else 1.0), s, s)), o + u * x + up * y + n * 0.05 * s), HomeLook.TILE, h._vary(col, 0.16))
		y += 0.25 * s
		row += 1

func _lathe(kind: String, o: Vector3, rows: Array, sides: int, cols: Array, axis := Vector3.UP, turn := 0.0, flat := false) -> void:
	var x := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized().rotated(axis, turn)
	var z := axis.cross(x)
	var far := 0.0
	for r: Vector2 in rows:
		far = maxf(far, r.x)
	if not flat and sides > 8 and far > 0.25:
		sides = maxi(sides, 18)
	var lay := _layer(kind)
	var along := h._r.randf() * 4.0
	for i in range(1, rows.size()):
		var r0: Vector2 = rows[i - 1]
		var r1: Vector2 = rows[i]
		var ln := r0.distance_to(r1)
		if ln < 1e-4:
			continue
		var sl := (r1 - r0) / ln
		var cap := absf(sl.y) < 0.2
		# край у крышки и дна светлее
		var e0 := 1.0 if not cap and i > 1 and absf(((rows[i - 1] as Vector2) - rows[i - 2]).normalized().dot(sl)) < 0.6 else 0.0
		var e1 := 1.0 if not cap and i < rows.size() - 1 and absf(((rows[i + 1] as Vector2) - rows[i]).normalized().dot(sl)) < 0.6 else 0.0
		var ca := h._col(cols[mini(i - 1, cols.size() - 1)], lay)
		for j in sides:
			var a0 := TAU * float(j) / float(sides)
			var a1 := TAU * float(j + 1) / float(sides)
			var d0 := x * cos(a0) + z * sin(a0)
			var d1 := x * cos(a1) + z * sin(a1)
			var n0 := (d0 * sl.y - axis * sl.x).normalized()
			var n1 := (d1 * sl.y - axis * sl.x).normalized()
			if flat:
				n0 = (n0 + n1).normalized()
				n1 = n0
			var p := [o + d0 * r0.x + axis * r0.y, o + d1 * r0.x + axis * r0.y, o + d1 * r1.x + axis * r1.y, o + d0 * r1.x + axis * r1.y]
			var uv: Array
			if cap:
				uv = p.map(func(q: Vector3) -> Vector2: return Vector2((q - o).dot(x), (q - o).dot(z)))
			else:
				uv = [Vector2(a0 * far, along), Vector2(a1 * far, along), Vector2(a1 * far, along + ln), Vector2(a0 * far, along + ln)]
			var from := h._v.size()
			if r0.x > 1e-4:
				h._tri(p[0], p[1], p[2], n0, n1, n1, uv[0], uv[1], uv[2], ca)
			if r1.x > 1e-4:
				h._tri(p[0], p[2], p[3], n0, n1, n0, uv[0], uv[2], uv[3], ca)
			if e0 + e1 > 0.0:
				for k in range(from, h._v.size()):
					var t := (h._v[k] - o).dot(axis)
					h._w[k].x = e0 if absf(t - r0.y) < absf(t - r1.y) else e1
		if not cap:
			along += ln
	if kind == "tiles":
		_round_tiles(o, rows, cols[0], axis, x, z)

# черепица по кругу: шатёр башни
func _round_tiles(o: Vector3, rows: Array, col: Color, axis: Vector3, x: Vector3, z: Vector3) -> void:
	var s := 1.4
	var tile := h._tile()
	var odd := 0.0
	for i in range(1, rows.size()):
		var r0: Vector2 = rows[i - 1]
		var r1: Vector2 = rows[i]
		var ln := r0.distance_to(r1)
		var sl := (r1 - r0) / maxf(ln, 0.001)
		if sl.y < 0.2:
			continue
		var y := 0.1
		while y < ln:
			var q := r0 + sl * y
			var n := maxi(5, roundi(TAU * q.x / (0.33 * s)))
			for j in n:
				var a := TAU * (float(j) + odd) / float(n)
				var d := x * cos(a) + z * sin(a)
				var nn := (d * sl.y - axis * sl.x).normalized()
				var dn := -(d * sl.x + axis * sl.y)
				h._put(tile, Transform3D((Basis(nn.cross(dn), nn, dn) * Basis(Vector3.RIGHT, 0.12)).scaled_local(Vector3(TAU * q.x / float(n) / 0.38, s, s)), o + d * q.x + axis * q.y + nn * 0.06), HomeLook.TILE, h._vary(col, 0.16))
			odd = 0.5 - odd
			y += 0.25 * s

# ───── ГЛЫБЫ, ДЕРЕВЦА ─────

func _blob(c: Vector3, r: Vector3, col: Color) -> void:
	if col.g > col.r * 1.08 and col.g > col.b * 1.08:
		_crown(c, r, col)
		return
	if minf(r.x, minf(r.y, r.z)) < 0.3:       # мелкое и мягкое — просто гладкий шарик
		var rows := []
		for i in 9:
			var a := PI * float(i) / 8.0
			rows.append(Vector2(sin(a), -cos(a)))
		var from := h._v.size()
		_lathe("plain", Vector3.ZERO, rows, 14, [col])
		for i in range(from, h._v.size()):
			h._v[i] = c + h._v[i] * r
			h._n[i] = (h._n[i] / r).normalized()
			h._u[i] *= r.x
		return
	var vg := VoxGrid.new()
	var st := maxf(r.x, maxf(r.y, r.z)) / 9.0
	vg.setup(maxf(r.x, r.z) + st, r.y * 2.0 + st, st, st)
	vg.blob(Vector3(0, r.y, 0), r, 1)
	_rocks.append([AnimeRock.build(vg, [Color.BLACK, col, col.darkened(0.12), col], 3, AnimeRock.mat(), 0.0), Transform3D(Basis.IDENTITY, c - Vector3(0, r.y, 0))])

# крона: гладкие шапки и листья по ним
func _crown(c: Vector3, r: Vector3, col: Color) -> void:
	var rng := h._r
	for k in 5:
		var a := TAU * float(k) / 5.0
		var o := c + (Vector3(cos(a) * r.x, rng.randf_range(-0.25, 0.1) * r.y, sin(a) * r.z) * 0.5 if k > 0 else Vector3(0, r.y * 0.25, 0))
		var q := r * rng.randf_range(0.62, 0.74)
		var n := 60
		for i in n:
			var y := 1.0 - 1.7 * (float(i) + 0.5) / float(n)
			var f := sqrt(1.0 - y * y)
			var d := Vector3(cos(2.39996 * i) * f, y, sin(2.39996 * i) * f)
			h._leaf(Transform3D.IDENTITY, o + d * q, d + Vector3(0, 0.35, 0), (q.x + q.y) * 0.32, col.lightened(0.10 * maxf(y, 0.0)).darkened(0.2 * maxf(-y, 0.0)))

func _menhir(p: Vector3, w: float, hh: float, col: Color, moss: Color) -> void:
	var vg := VoxGrid.new()
	vg.setup(w * 1.7, hh + 0.4, 2.0, hh / 26.0)
	var ln := hh + 0.6
	for iy in vg.h:
		for iz in vg.w:
			for ix in vg.w:
				var q := vg.pos(ix, iy, iz)
				var t := clampf((q.y + 0.6) / ln, 0.0, 1.0)
				var a := Vector2(w * lerpf(1.2, 0.72, t), w * lerpf(0.95, 0.6, t))
				var top := hh - absf(q.x) * 0.35
				if q.y < top and pow(absf(q.x) / a.x, 3.0) + pow(absf(q.z) / a.y, 3.0) < 1.0:
					vg.vset(ix, iy, iz, 3 if q.y > top - hh * 0.05 else 1)
	_rocks.append([AnimeRock.build(vg, [Color.BLACK, col, col.darkened(0.2), moss], 3, AnimeRock.mat(), 0.35), Transform3D(Basis.IDENTITY, p)])

func _add(m: ArrayMesh, at: Vector3, turn := 0.0) -> void:
	# остров: сетка из RealBuild, цвета свои. В вершинах — камень, в альфе — сколько травы (цвет травы в UV)
	if m == null:
		return
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var g := Color(a[Mesh.ARRAY_TEX_UV][0].x, a[Mesh.ARRAY_TEX_UV][0].y, a[Mesh.ARRAY_TEX_UV2][0].x)
	var xf := Transform3D(Basis(Vector3.UP, turn), at)
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, ix.size(), 3):
		var k := [ix[t], ix[t + 1], ix[t + 2]]
		var flat := (v[k[1]] - v[k[0]]).cross(v[k[2]] - v[k[0]]).normalized()
		var big := flat.abs().max_axis_index()
		var from := h._v.size()
		var uv := k.map(func(i: int) -> Vector2: return Vector2(v[i].x, v[i].z) if big == 1 else (Vector2(v[i].z, v[i].y) if big == 0 else Vector2(v[i].x, v[i].y)))
		var gr: float = (c[k[0]].a + c[k[1]].a + c[k[2]].a) / 3.0
		var col := Color(c[k[0]], 1.0).lerp(g, smoothstep(0.35, 0.6, gr))
		h._tri(v[k[0]], v[k[1]], v[k[2]], n[k[0]], n[k[1]], n[k[2]], uv[0], uv[1], uv[2], h._col(col, HomeLook.PLASTER if gr > 0.5 else HomeLook.STONE))
		for i in range(from, h._v.size()):
			h._v[i] = xf * h._v[i]
			h._n[i] = xf.basis * h._n[i]

func _tree(p: Vector3, hh: float, leaf: Color) -> void:
	_log(p + Vector3.DOWN * 0.3, p + Vector3.UP * (hh + 0.3), 0.16, Color(0.4, 0.28, 0.17))
	_crown(p + Vector3.UP * (hh + 0.6), Vector3(1.5, 1.2, 1.5), leaf)

func _fire(p: Vector3) -> void:
	for k in 9:
		var a := TAU * float(k) / 9.0
		var r := 0.2 + 0.04 * float(k % 3)
		h.box(Transform3D(Basis(Vector3.UP, -a + 0.3 * float(k % 2)), p + Vector3(cos(a) * 0.68, r * 0.35, sin(a) * 0.68)), Vector3(r * 1.2, r, r * 1.7), HomeLook.STONE, h._vary(Color(0.5, 0.49, 0.5), 0.12), r * 0.28, 0.03)
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.3
		var d := Vector3(cos(a), 0.0, sin(a))
		_log(p + d * 0.5 + Vector3.UP * 0.05, p - d * 0.08 + Vector3.UP * 0.4, 0.075, Color(0.42, 0.27, 0.17))

# полено: кора и светлые спилы
func _log(a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var ln := a.distance_to(b)
	var ax := (b - a).normalized()
	_lathe("wood", a, [Vector2(r, 0), Vector2(r * 1.04, ln * 0.3), Vector2(r * 0.9, ln)], 10, [h._vary(col)], ax)
	for e: Array in [[a, r, -1.0], [b, r * 0.9, 1.0]]:
		var o: Vector3 = e[0]
		_lathe("wood", o, [Vector2(float(e[1]), 0), Vector2(float(e[1]) * 0.8, 0.012 * float(e[2])), Vector2(0, 0.016 * float(e[2]))], 10, [col, col.lerp(Color(0.95, 0.8, 0.58), 0.7)], ax)

# ───── ДВОР ─────

# дорожка: плоские камни [середина, радиус, цвет]
func _stones(list: Array) -> void:
	for q: Array in list:
		var r: float = q[1]
		var poly := PackedVector2Array()
		var n := h._r.randi_range(7, 9)
		for i in n:
			poly.append(Vector2.from_angle(TAU * (float(i) + h._r.randf_range(-0.2, 0.2)) / float(n)) * r * h._r.randf_range(0.86, 1.06))
		var c: Vector3 = q[0]
		h.plate(Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0, -1), Vector3.UP), c), poly, -0.3, 0.035 + h._r.randf_range(0.0, 0.02), HomeLook.STONE, h._vary(q[2], 0.1), 0.03)

func _scarecrow(wood: Color, shirt: Color, straw: Color) -> void:
	var dark := wood.darkened(0.3)
	_log(Vector3(0, -0.4, 0), Vector3(0, 1.5, 0), 0.055, dark)
	_log(Vector3(-0.74, 1.1, 0), Vector3(0.74, 1.12, 0), 0.045, dark)
	# рубаха: колокол и рукава
	var from := h._v.size()
	_lathe("cloth", Vector3(0, 0.56, 0), [Vector2(0.23, 0.0), Vector2(0.28, 0.02), Vector2(0.24, 0.2), Vector2(0.19, 0.36), Vector2(0.21, 0.55), Vector2(0.16, 0.66), Vector2(0.07, 0.72)], 16, [shirt])
	for i in range(from, h._v.size()):
		h._v[i].z *= 0.72
		h._n[i] = (h._n[i] / Vector3(1, 1, 0.72)).normalized()
	for s: float in [-1.0, 1.0]:
		var ax := Vector3(s, 0.02, 0)
		_lathe("cloth", Vector3(s * 0.12, 1.12, 0), [Vector2(0.1, 0.0), Vector2(0.095, 0.25), Vector2(0.13, 0.46), Vector2(0.09, 0.47)], 12, [shirt.darkened(0.08)], ax.normalized())
		_straw(Vector3(s * 0.56, 1.12, 0), ax, 0.22, 16, straw)
	_straw(Vector3(0, 0.6, 0), Vector3.DOWN, 0.24, 26, straw, 0.17)
	# заплатка
	h.box(Transform3D(Basis(Vector3(0, 0, 1), 0.2) * Basis(Vector3.UP, 0.35), Vector3(0.1, 0.8, 0.172)), Vector3(0.15, 0.15, 0.02), HomeLook.CLOTH, Color(0.9, 0.44, 0.38), 0.008)
	# голова-мешок
	var hd := Vector3(0, 1.43, 0)
	var sack := Color(0.95, 0.86, 0.64)
	_lathe("cloth", hd, [Vector2(0.05, -0.23), Vector2(0.12, -0.2), Vector2(0.19, -0.1), Vector2(0.205, 0.02), Vector2(0.17, 0.14), Vector2(0.08, 0.2), Vector2(0.0, 0.21)], 16, [sack.darkened(0.15), sack])
	_lathe("cloth", hd, [Vector2(0.08, -0.25), Vector2(0.085, -0.23), Vector2(0.08, -0.2)], 12, [Color(0.75, 0.32, 0.3)])
	for s: float in [-1.0, 1.0]:
		h.box(Transform3D(Basis(Vector3.UP, s * 0.38), hd + Vector3(s * 0.075, 0.03, 0.188)), Vector3(0.05, 0.06, 0.02), HomeLook.PLASTER, Color(0.2, 0.16, 0.18), 0.01)
		h.box(Transform3D(Basis(Vector3.UP, s * 0.6), hd + Vector3(s * 0.118, -0.035, 0.162)), Vector3(0.055, 0.03, 0.012), HomeLook.PLASTER, Color(0.95, 0.6, 0.52), 0.006)
	var mouth := PackedVector3Array()
	for i in 7:
		var t := float(i) / 6.0 * 2.0 - 1.0
		mouth.append(hd + Vector3(t * 0.07, -0.085 + 0.022 * t * t, 0.196 - 0.012 * t * t))
	h.sweep(mouth, Vector3(0, 1, 0), 0.014, 0.014, HomeLook.PLASTER, Color(0.6, 0.25, 0.25))
	# соломенная шляпа с лентой
	var hat := Transform3D(Basis(Vector3(0, 0, 1), -0.08), Vector3(0, 1.6, 0))
	from = h._v.size()
	_lathe("cloth", Vector3.ZERO, [Vector2(0.17, -0.03), Vector2(0.3, -0.045), Vector2(0.4, -0.02), Vector2(0.41, 0.0), Vector2(0.3, -0.01), Vector2(0.185, 0.02), Vector2(0.175, 0.13), Vector2(0.13, 0.2), Vector2(0.0, 0.22)], 20, [straw.darkened(0.2), straw.darkened(0.1), straw, straw, straw, straw.lightened(0.05)])
	_lathe("cloth", Vector3.ZERO, [Vector2(0.19, 0.015), Vector2(0.197, 0.02), Vector2(0.19, 0.075), Vector2(0.18, 0.08)], 20, [Color(0.86, 0.36, 0.34)])
	for i in range(from, h._v.size()):
		h._v[i] = hat * h._v[i]
		h._n[i] = hat.basis * h._n[i]

# пучок соломы: острые стебли веером
func _straw(o: Vector3, ax: Vector3, ln: float, n: int, col: Color, wide := 0.05) -> void:
	var x := ax.cross(Vector3.FORWARD if absf(ax.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := ax.cross(x).normalized()
	for i in n:
		var a := 2.4 * float(i)
		var r := sqrt((float(i) + 0.5) / float(n))
		var d := x * cos(a) + z * sin(a)
		var p := o + d * r * wide * (Vector3(1, 1, 0.72))
		var tip := p + (ax.normalized() + d * r * 0.55).normalized() * ln * h._r.randf_range(0.7, 1.05)
		var w := d.cross(ax).normalized() * 0.013
		var c := h._col(h._vary(col, 0.14), HomeLook.LEAF)
		h._tri(p - w, p + w, tip, d, d, d, Vector2.ZERO, Vector2(0.03, 0), Vector2(0, ln), c)

# ───── ЛЮБАЯ ФОРМА ИЗ КУБИКОВ → ГЛАДКАЯ ─────

## та же форма, но оплывшая: ступенек нет, цвет — ближайшего кубика. Для корней, мха, сугробов и прочего живого.
## glow — номера цветов, которые светятся сами; blur — сколько раз размыть (тонкое — меньше)
static func soften(vg: VoxGrid, cols: Array, glow := [], blur := 2, mat: Material = null) -> ArrayMesh:
	var gw := vg.w
	var mn := Vector3i(gw, vg.h, gw)
	var mx := Vector3i(-1, -1, -1)
	for q in vg.fill:
		if vg.g[q] != 0:
			var c := Vector3i(q % gw, q / (gw * gw), (q / gw) % gw)
			mn = mn.min(c)
			mx = mx.max(c)
	if mx.x < 0:
		return null
	mn -= Vector3i.ONE * 4
	var w := mx.x - mn.x + 5
	var dz := mx.z - mn.z + 5
	var hh := mx.y - mn.y + 5
	var sy := w * dz
	var f := PackedFloat32Array()
	f.resize(sy * hh)
	for q in vg.fill:
		if vg.g[q] != 0:
			f[((q / (gw * gw) - mn.y) * dz + (q / gw) % gw - mn.z) * w + q % gw - mn.x] = 1.0
	for k in blur:
		for st: int in [1, w, sy]:
			f = RealMesh._blur(f, st)
	# тонкие веточки после размытия не пропадают: где был кубик, там осталось тело
	for q in vg.fill:
		if vg.g[q] != 0:
			var i := ((q / (gw * gw) - mn.y) * dz + (q / gw) % gw - mn.z) * w + q % gw - mn.x
			f[i] = maxf(f[i], 0.62)
	var net := RealMesh.nets(f, w, hh, dz)
	var v: PackedVector3Array = net[0]
	var ix: PackedInt32Array = net[1]
	if ix.is_empty():
		return null
	var nn := RealMesh.normals(v, ix)
	var alpha := 0.0 if mat == null else 1.0        # в своём покрытии альфа — качание от ветра
	var half := float(gw) * 0.5
	var cc := PackedColorArray()
	var u2 := PackedVector2Array()
	for i in v.size():
		var p := v[i] + Vector3(mn)
		var c := Vector3i(p.round())
		var t := 0
		var sum := Color(0, 0, 0)
		var all := 0.0
		var bd := 0.0
		for d: Vector3i in NEAR:
			var q := c + d
			var o := vg.vget(q.x, q.y, q.z)
			if o != 0:
				var far := 1.0 / pow(p.distance_squared_to(Vector3(q)) + 0.3, 2.0)   # цвета соседей перетекают, без клеток
				sum += Color(cols[o]) * far
				all += far
				if far > bd:
					bd = far
					t = o
		t = maxi(t, 1)
		cc.append(Color(sum / all, alpha) if all > 0.0 else Color(cols[t], alpha))
		u2.append(Vector2(4.0, 1.0 if t in glow else 0.0))
		v[i] = Vector3((p.x + 0.5 - half) * vg.s, (p.y + 0.5) * vg.s - vg.below, (p.z + 0.5 - half) * vg.s)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = cc
	arr[Mesh.ARRAY_TEX_UV2] = u2
	arr[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, mat if mat != null else AnimePlant.mat())
	return out

## крупинка: искра, снежинка, брызга. Рисованная круглая, прежняя кубиком
static func dot(size: float) -> PrimitiveMesh:
	if not on():
		var b := BoxMesh.new()
		b.size = Vector3.ONE * size
		return b
	var s := SphereMesh.new()
	s.radial_segments = 7
	s.rings = 3
	dot_size(s, size)
	return s

static func dot_size(m: Mesh, size: float) -> void:
	if m is BoxMesh:
		(m as BoxMesh).size = Vector3.ONE * size
	elif m is SphereMesh:
		(m as SphereMesh).radius = size * 0.6
		(m as SphereMesh).height = size * 1.2

## маленький брусок из главного потока: мягкие углы или прежний ровный
static func small(size: Vector3, most := 0.05) -> Mesh:
	if on() and minf(size.x, minf(size.y, size.z)) < 1.5:   # большие глыбы стоят в стене вплотную: там скос дал бы щель
		return soft_box(size, most)
	var b := BoxMesh.new()
	b.size = size
	return b

## сетка формы из кубиков: рисованная или прежняя — по галочке. own — чужое покрытие: оно само красит по цвету вершин
static func grid(vg: VoxGrid, cols: Array, mat: Material, shade := 0.12, ground := true, body := false, own := false, glow := [], blur := 2) -> ArrayMesh:
	if on():
		return soften(vg, cols, glow, blur, mat if own else null)
	return vg.mesh(cols, mat, shade, ground, false, body)

const NEAR: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1),
	Vector3i(1, 1, 0), Vector3i(-1, 1, 0), Vector3i(1, -1, 0), Vector3i(-1, -1, 0), Vector3i(0, 1, 1), Vector3i(0, 1, -1), Vector3i(0, -1, 1), Vector3i(0, -1, -1), Vector3i(1, 0, 1), Vector3i(-1, 0, 1), Vector3i(1, 0, -1), Vector3i(-1, 0, -1)]
