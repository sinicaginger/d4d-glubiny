@tool
class_name TreeGen
extends RefCounted
## Генератор большого дерева из кубиков по породе (TreeDef). Им пользуются игра (07f_surface.gd) и
## сцена-превью scenes/tree_preview.tscn. Сначала build() — сетка кубиков (форма), потом mesh() — грани с цветами.

const SEAM := 0.006   # грани чуть шире клетки, как у стен (без щелей между гранями)

var d: TreeDef
var g := PackedByteArray()      # 0 пусто, 1 кора, 2 листва, 3 листва-пятна, 4 кокос
var fill := PackedInt32Array()
var w := 0
var h := 0
var s := 0.5
var seed_k := 0
var crown := 1.0
var y0 := 1.0                   # сетка начинается на 1 м ниже земли: корни уходят в землю
var H := 10.0
var r0 := 0.5
var h0 := 3.0
var lean := Vector3.ZERO
var _axis: Array = []           # точки оси ствола снизу вверх
var _caps: Array = []           # [центр, радиус] шапок — для прядей
# та же форма без кубиков — для реалистичного вида (RealMesh): высоты считаются от низа сетки, земля на y0
var real_limbs: Array = []      # [начало, конец, радиус начала, радиус конца]
var real_pads: Array = []       # [центр, полуоси] шапок листвы
var real_strands: Array = []    # [верх, длина] прядей
var real_fronds: Array = []     # листья пальмы: точки вдоль листа
var real_nuts: Array = []       # [центр, радиус] кокосов

static func voxel_size(look_voxel: float, prop_voxel: int) -> float:
	var n := maxi(1, int(round(2.0 / maxf(look_voxel, 0.01))))
	return 2.0 / float(n) * float(prop_voxel)

func hsh(x: int, y: int, z: int) -> float:
	var q := (x * 73856093) ^ (y * 19349663) ^ (z * 83492791) ^ seed_k
	q = (q ^ (q >> 13)) * 1274126177
	return float((q ^ (q >> 16)) & 0xffff) / 65535.0

func vset(ix: int, iy: int, iz: int, v: int) -> void:
	if ix < 0 or iz < 0 or iy < 0 or ix >= w or iz >= w or iy >= h:
		return
	var q := (iy * w + iz) * w + ix
	var o := g[q]
	if o == 0:
		fill.append(q)
		g[q] = v
	elif v == 1 and o != 4:
		g[q] = 1   # кора важнее листвы

func ball(p: Vector3, r: float) -> void:
	var half := float(w) * 0.5
	var cx := p.x / s + half
	var cy := p.y / s
	var cz := p.z / s + half
	var rv := maxf(r / s, 0.5)
	var n := int(ceil(rv))
	var r2 := rv * rv
	for iy in range(int(floor(cy)) - n, int(floor(cy)) + n + 1):
		var dy := float(iy) + 0.5 - cy
		for iz in range(int(floor(cz)) - n, int(floor(cz)) + n + 1):
			var dz := float(iz) + 0.5 - cz
			for ix in range(int(floor(cx)) - n, int(floor(cx)) + n + 1):
				var dx := float(ix) + 0.5 - cx
				if dx * dx + dy * dy + dz * dz <= r2:
					vset(ix, iy, iz, 1)

func limb(a: Vector3, b: Vector3, ra: float, rb: float) -> void:
	real_limbs.append([a, b, ra, rb])
	var n := maxi(1, int(ceil(a.distance_to(b) / (s * 0.6))))
	for i in n + 1:
		var t := float(i) / float(n)
		ball(a.lerp(b, t), lerpf(ra, rb, t))

func leaves(c: Vector3, r: Vector3, gaps: float, keep := true) -> void:
	real_pads.append([c, r])
	if keep:
		_caps.append([c, r.x])
	var half := float(w) * 0.5
	var nx := int(ceil(r.x / s)) + 1
	var ny := int(ceil(r.y / s)) + 1
	var cx := int(floor(c.x / s + half))
	var cy := int(floor(c.y / s))
	var cz := int(floor(c.z / s + half))
	var sp := maxi(1, d.leaf_spot_size)
	for iy in range(-ny, ny + 1):
		var vy := (float(iy) + 0.5) * s / r.y
		if vy < d.leaf_bottom:
			continue   # срез снизу
		for iz in range(-nx, nx + 1):
			var vz := (float(iz) + 0.5) * s / r.z
			for ix in range(-nx, nx + 1):
				var vx := (float(ix) + 0.5) * s / r.x
				var dd := vx * vx + vy * vy + vz * vz
				if dd > 1.0:
					continue
				var X := cx + ix
				var Y := cy + iy
				var Z := cz + iz
				# край рваный: чем ближе к поверхности шапки, тем чаще пропуск
				if dd > 0.55 and hsh(X, Y, Z) < gaps * (dd - 0.55) / 0.45 * 2.0:
					continue
				var spot := hsh(floori(float(X) / sp), floori(float(Y) / sp) + 911, floori(float(Z) / sp)) < d.leaf_spots
				vset(X, Y, Z, 3 if spot else 2)

func strand(p: Vector3, len: float, floor_y: float) -> void:
	real_strands.append([p, minf(len, p.y - floor_y)])
	var half := float(w) * 0.5
	var ix := int(floor(p.x / s + half))
	var iz := int(floor(p.z / s + half))
	var iy := int(floor(p.y / s))
	var n := int(len / s)
	var fy := int(ceil(floor_y / s))
	var wide := hsh(ix, 7, iz) < d.strand_wide
	for i in n:
		if iy - i < fy:
			break
		var v := 3 if hsh(ix, iy - i, iz + 51) < d.leaf_spots else 2
		vset(ix, iy - i, iz, v)
		if wide and i < n * 2 / 3:
			vset(ix + 1, iy - i, iz, v)
		if i % 5 == 4:
			var k := hsh(ix, iy - i, iz)
			if k < 0.2:
				ix += 1
			elif k > 0.8:
				iz += 1

static func _rv(rng: RandomNumberGenerator, v: Vector2) -> float:
	return rng.randf_range(minf(v.x, v.y), maxf(v.x, v.y))

static func _ri(rng: RandomNumberGenerator, v: Vector2i) -> int:
	return rng.randi_range(mini(v.x, v.y), maxi(v.x, v.y))

func axis_at(y: float) -> Vector3:
	for i in range(1, _axis.size()):
		var a: Vector3 = _axis[i - 1]
		var b: Vector3 = _axis[i]
		if y <= b.y or i == _axis.size() - 1:
			return a.lerp(b, clampf((y - a.y) / maxf(b.y - a.y, 0.001), 0.0, 1.0))
	return Vector3(0, y, 0)

func branch(p: Vector3, dir: Vector3, len: float, r: float, depth: int, rng: RandomNumberGenerator) -> void:
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var mid := p + dir * len * 0.5 + side * rng.randf_range(-d.wobble, d.wobble) * len + Vector3.UP * rng.randf_range(0.0, d.wobble * 0.7) * len
	var end := p + dir * len
	end.y += len * _rv(rng, d.tip_rise)
	var re := r * d.taper
	var rm := (r + re) * 0.5
	limb(p, mid, r, rm)
	limb(mid, end, rm, re)
	if depth <= 0 or re < s * 0.5:
		var cr := _rv(rng, d.leaf_size) * crown
		leaves(end + Vector3.UP * cr * 0.25, Vector3(cr, cr * _rv(rng, d.leaf_flatness), cr), d.leaf_gaps)
		return
	if depth == 1 and rng.randf() < d.mid_pads:   # подушка листвы посреди ветки — крона гуще
		var cm := _rv(rng, d.leaf_size) * 0.7 * crown
		leaves(mid + Vector3.UP * cm * 0.4, Vector3(cm, cm * 0.6, cm), d.leaf_gaps, false)
	var nk := _ri(rng, d.kids)
	var az0 := rng.randf() * TAU
	for k in nk:
		var az := az0 + TAU * float(k) / float(maxi(nk, 1)) + rng.randf_range(-0.5, 0.5)
		var tilt := deg_to_rad(_rv(rng, d.kid_angle))
		var nd := dir * cos(tilt) + side.rotated(dir, az) * sin(tilt)
		nd.y = nd.y * (1.0 - d.flatten) + d.branch_up
		branch(end, nd.normalized(), len * _rv(rng, d.kid_length), re, depth - 1, rng)

static func _dir(az: float, el_deg: float) -> Vector3:
	var el := deg_to_rad(el_deg)
	return Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))

## собрать форму. voxel — размер кубика, crown_mul / trunk_mul — общие множители мира
func build(def: TreeDef, rng: RandomNumberGenerator, voxel: float, crown_mul := 1.0, trunk_mul := 1.0) -> void:
	d = def
	s = voxel
	crown = crown_mul
	H = _rv(rng, d.height)
	var big_leaf := maxf(maxf(d.leaf_size.y, d.pad_size.y), d.top_cap_size.y) * crown
	var reach := H * maxf(maxf(d.limb_length.y, d.tier_width.x), 0.3) * 1.6 * sqrt(crown) + d.limb_reach.y
	if d.crown_style == 3:
		reach = d.frond_length.y * crown
	w = int(ceil((2.0 * (reach + big_leaf) + H * absf(d.lean.y) * 2.0 + 4.0) / s))
	h = int(ceil((H * 1.3 + big_leaf + 4.0) / s))
	g = PackedByteArray()
	g.resize(w * w * h)
	fill = PackedInt32Array()
	_caps.clear()
	real_limbs.clear()
	real_pads.clear()
	real_strands.clear()
	real_fronds.clear()
	real_nuts.clear()
	seed_k = rng.randi()
	r0 = clampf(H * d.trunk_thickness, d.trunk_radius_limits.x, d.trunk_radius_limits.y) * trunk_mul
	h0 = H * _rv(rng, d.fork_height)
	var ld := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
	var lean_top := ld * H * _rv(rng, d.lean)
	var base := Vector3(0, y0 - 0.6, 0)
	var top_y := y0 + (H * 0.97 if d.trunk_to_top else h0)
	# ствол: ломаная ось, наклон нарастает к верху (колено — сначала прямо, потом вбок), кривизна — колена
	var segs := maxi(1, d.twist_segments if d.twist > 0.0 else (3 if d.knee > 0.0 else 1))
	_axis = [base]
	var prev := base
	var r_end := s * 0.5 if d.trunk_to_top else r0
	for i in segs:
		var t := float(i + 1) / float(segs)
		var pt := Vector3(0, lerpf(base.y, top_y, t), 0) + lean_top * pow(t, 1.0 + d.knee * 3.0)
		if i < segs - 1 and d.twist > 0.0:
			pt += Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * r0 * d.twist
		var t0 := float(i) / float(segs)
		limb(prev, pt, lerpf(r0 * d.trunk_flare, r_end, t0), lerpf(r0 * d.trunk_flare, r_end, t))
		_axis.append(pt)
		prev = pt
	var fork: Vector3 = axis_at(y0 + h0)
	lean = Vector3(fork.x, 0, fork.z)
	# корни
	var nr := _ri(rng, d.roots)
	for i in nr:
		var a := TAU * float(i) / float(maxi(nr, 1)) + rng.randf_range(-0.3, 0.3)
		var dr := Vector3(cos(a), 0, sin(a))
		limb(Vector3(0, y0 + r0 * 0.9 * d.root_height, 0), Vector3(0, y0 - 0.2, 0) + dr * r0 * rng.randf_range(2.2, 3.2) * d.root_length, r0 * d.root_thickness, s * 0.6)
	var dep := d.depth
	match d.crown_style:
		1:
			_tiers(rng, top_y)
		2:
			_umbrella(rng, fork)
		3:
			_palm(rng, axis_at(top_y))
		_:
			if d.trunk_to_top:
				var nb := _ri(rng, d.limbs)
				for i in nb:
					var y := y0 + H * _rv(rng, d.limb_zone)
					var ax := axis_at(y)
					var t := (y - y0) / H
					branch(ax, _dir(rng.randf() * TAU, _rv(rng, d.limb_angle)), _rv(rng, d.limb_reach) * sqrt(crown), maxf(r0 * d.limb_thickness * (1.0 - t * 0.6), s * 0.5), dep, rng)
				if d.top_cap:
					var tc := _rv(rng, d.top_cap_size) * crown
					leaves(axis_at(top_y), Vector3(tc, tc * 1.1, tc), d.leaf_gaps)
			else:
				var nl := _ri(rng, d.limbs)
				var az0 := rng.randf() * TAU
				var len0 := (H - h0) * _rv(rng, d.limb_length)
				for i in nl:
					var a := az0 + TAU * float(i) / float(maxi(nl, 1)) + rng.randf_range(-0.35, 0.35)
					branch(fork, _dir(a, _rv(rng, d.limb_angle)), len0 * rng.randf_range(0.85, 1.1) * sqrt(crown), r0 * d.limb_thickness, dep, rng)
				if d.top_cap:
					var tc := _rv(rng, d.top_cap_size) * crown
					leaves(fork + Vector3(0, len0 * 0.75, 0), Vector3(tc, tc * 0.7, tc), d.leaf_gaps)
	# пряди: с краёв шапок свисает листва
	if d.strands > 0.0:
		var floor_y := y0 + 0.7
		for cp: Array in _caps:
			var c: Vector3 = cp[0]
			var cr: float = cp[1]
			var ns := int(cr * cr * d.strands / maxf(s, 0.1))
			for j in ns:
				var a := rng.randf() * TAU
				var rr := cr * sqrt(rng.randf_range(0.35, 1.0))
				var p := c + Vector3(cos(a) * rr, -cr * 0.3, sin(a) * rr)
				strand(p, (p.y - floor_y) * _rv(rng, d.strand_length), floor_y)
	if d.crown_style == 1 or d.crown_style == 3 or d.trunk_to_top:
		h0 = maxf(h0, 1.0)

func _tiers(rng: RandomNumberGenerator, top_y: float) -> void:
	var n := maxi(3, int((top_y - y0 - h0) / maxf(d.tier_step, 0.3)) + 1)
	for i in n:
		var t := float(i) / float(n - 1)
		var y := y0 + lerpf(h0, H * 0.9, t)
		var ax := axis_at(y)
		var R := lerpf(H * d.tier_width.x, H * d.tier_width.y, t) * crown * rng.randf_range(0.88, 1.1)
		var nb := _ri(rng, d.tier_branches)
		var a0 := rng.randf() * TAU
		for j in nb:   # ветви яруса
			var a := a0 + TAU * float(j) / float(maxi(nb, 1))
			limb(ax, ax + Vector3(cos(a), -d.tier_droop, sin(a)) * R * 0.85, maxf(r0 * 0.4 * (1.0 - t * 0.6), s * 0.5), s * 0.5)
		var th := maxf(R * d.tier_flatness, s * 2.0)
		leaves(ax + Vector3(0, -R * 0.12, 0), Vector3(R, th, R), d.leaf_gaps)
		if d.tier_inner > 0.0:
			leaves(ax + Vector3(0, R * 0.14, 0), Vector3(R * d.tier_inner, th * 0.92, R * d.tier_inner), d.leaf_gaps, false)
	if d.top_cap:
		var tc := _rv(rng, d.top_cap_size) * crown
		leaves(axis_at(top_y), Vector3(tc, tc * 1.8, tc), 0.0)

func _umbrella(rng: RandomNumberGenerator, fork: Vector3) -> void:
	var nl := _ri(rng, d.limbs)
	var az0 := rng.randf() * TAU
	var top := 0.0
	var spread := 0.0
	var pads := []
	for i in nl:
		var a := az0 + TAU * float(i) / float(maxi(nl, 1)) + rng.randf_range(-0.3, 0.3)
		var ll := (H - h0) * _rv(rng, d.limb_length) * sqrt(crown)
		var end := fork + _dir(a, _rv(rng, d.limb_angle)) * ll
		limb(fork, end, r0 * d.limb_thickness, r0 * d.limb_thickness * d.taper)
		var nk := maxi(1, _ri(rng, d.kids)) if d.depth > 0 else 0
		var ends := [end] if nk == 0 else []
		for k in nk:   # каждая ветвь ещё раз делится
			var a2 := a + deg_to_rad(_rv(rng, d.kid_angle)) * (1.0 if k % 2 == 0 else -1.0)
			var e2 := end + Vector3(cos(a2), 0.55, sin(a2)) * ll * _rv(rng, d.kid_length) * 0.4
			limb(end, e2, r0 * d.limb_thickness * d.taper, maxf(r0 * d.limb_thickness * d.taper * d.taper, s * 0.5))
			ends.append(e2)
		for e: Vector3 in ends:
			pads.append(e)
			top = maxf(top, e.y)
			spread = maxf(spread, Vector2(e.x - fork.x, e.z - fork.z).length())
	# плоские «блины» листвы на одной высоте: зонтик
	for e: Vector3 in pads:
		var R := _rv(rng, d.pad_size) * crown
		leaves(Vector3(e.x, top + 0.2, e.z), Vector3(R, maxf(R * d.pad_flatness, s * 2.0), R), d.leaf_gaps)
	if d.center_pad and not pads.is_empty():
		var R0 := maxf(spread * 0.75, 2.5)
		leaves(Vector3(fork.x, top + 0.5, fork.z), Vector3(R0, maxf(R0 * d.pad_flatness * 0.7, s * 2.0), R0), d.leaf_gaps)

# пальма: листья дугой из макушки, конец свисает; под ними кокосы
func _palm(rng: RandomNumberGenerator, top: Vector3) -> void:
	for i in _ri(rng, d.coconuts):
		var a := rng.randf() * TAU
		var r := maxf(0.17, s * 0.55)
		var c := top + Vector3(cos(a), 0, sin(a)) * (r0 * 0.5 + r) - Vector3.UP * r * 1.2
		real_nuts.append([c, 0.17])
		vset(int(floor(c.x / s + float(w) * 0.5)), int(floor(c.y / s)), int(floor(c.z / s + float(w) * 0.5)), 4)
	var n := _ri(rng, d.fronds)
	var a0 := rng.randf() * TAU
	for i in n:
		var a := a0 + TAU * float(i) / float(maxi(n, 1)) + rng.randf_range(-0.2, 0.2)
		# листья чередуются: одни торчат вверх, другие уже опустились
		var up := lerpf(d.frond_angle.x, d.frond_angle.y, fposmod(float(i) * 0.618, 1.0))
		var ln := _rv(rng, d.frond_length) * crown
		var el := deg_to_rad(up + rng.randf_range(-6.0, 6.0))
		var fall := deg_to_rad(95.0) * d.frond_droop * rng.randf_range(0.85, 1.15)
		var pts := PackedVector3Array([top + Vector3.UP * 0.1])
		const SEG := 8
		for k in SEG:
			var t := (float(k) + 0.5) / float(SEG)
			var e := maxf(el - fall * t, deg_to_rad(-80.0))
			pts.append(pts[k] + Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * ln / float(SEG))
		real_fronds.append(pts)
		_frond(pts, Vector3(-sin(a), 0, cos(a)), i)

# лист из кубиков: полоса вдоль дуги, к концу у́же, края рваные
func _frond(pts: PackedVector3Array, side: Vector3, id: int) -> void:
	var half := float(w) * 0.5
	var m := pts.size() - 1
	var steps := int(ceil(float(m) * pts[0].distance_to(pts[1]) / (s * 0.5)))
	for q in steps + 1:
		var t := float(q) / float(steps)
		var f := t * float(m)
		var k := mini(int(f), m - 1)
		var p := pts[k].lerp(pts[k + 1], f - float(k))
		var wd := d.frond_width * 0.5 * minf(1.0, t * 5.0 + 0.2) * (1.0 - t * t * 0.85)
		var nw := int(ceil(wd / (s * 0.5)))
		for j in range(-nw, nw + 1):
			var u := float(j) * s * 0.5
			if absf(u) > wd:
				continue
			var v := p + side * u - Vector3.UP * absf(u) * 0.5   # половинки листа опущены от жилки
			var ix := int(floor(v.x / s + half))
			var iy := int(floor(v.y / s))
			var iz := int(floor(v.z / s + half))
			if absf(u) > s * 0.6 and hsh(ix, iy + id * 7, iz) < d.leaf_gaps:
				continue
			vset(ix, iy, iz, 3 if hsh(q / 3, id, 5) < d.leaf_spots else 2)

static func _shade(base: Color, x: int, y: int, k: int, amount: float) -> Color:
	var q := absi(hash(Vector3i(x, y, k))) % 1000
	var v := 1.0 + (float(q) / 1000.0 - 0.5) * amount
	return Color(base.r * v, base.g * v, base.b * v)

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

static func _grow(v: Vector3, m: Vector3, n: Vector3) -> Vector3:
	var e := Vector3(signf(v.x - m.x), signf(v.y - m.y), signf(v.z - m.z)) * SEAM
	if absf(n.y) < 0.5:
		e = Vector3(0.0, minf(e.y, 0.0), 0.0)
	return v + e - n * e.dot(n)

func _quad(a: Vector3, b: Vector3, c: Vector3, dd: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = dd
		dd = t
		var tc := cb
		cb = cd
		cd = tc
	var m := (a + b + c + dd) * 0.25
	var base := _v.size()
	_v.append_array([_grow(a, m, n), _grow(b, m, n), _grow(c, m, n), _grow(dd, m, n)])
	_n.append_array([n, n, n, n])
	_c.append_array([ca, cb, cc, cd])
	_i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

## грани с цветами (только наружные). Форму можно красить много раз — в разные биомы
func mesh(bark: Color, leaf: Color, leaf2: Color, mat: Material, twin := false) -> ArrayMesh:
	# цвет каждого кубика; грани одного цвета сливаются (VoxGrid.greedy): без градиента и двойных рёбер
	var half := float(w) * 0.5
	var sy := w * w
	var cols := [Color.BLACK, bark, leaf, leaf2, d.coconut_color]
	var cc := {}
	for q in fill:
		var v := g[q]
		var ix := q % w
		var iz := (q / w) % w
		var iy := q / sy
		var bc: Color = cols[v]
		if v == 1 and d.bark_marks > 0.0 and hsh(ix >> 1, iy, iz >> 1) < d.bark_marks:
			bc = d.bark_marks_color   # чёрточки на коре
		var k := _shade(bc, ix * 7 + iy, iz * 5 - iy, 3, 0.12 if v == 1 else 0.1)
		if v != 1:
			k = k.darkened(clampf(d.leaf_shade - float(iy) * s / H * d.leaf_shade * 1.2, 0.0, d.leaf_shade))   # низ кроны темнее
		cc[q] = k
	var o := Vector3(-half * s, -y0, -half * s)
	var m := VoxGrid.greedy(g, fill, w, h, s, o, cc, false, mat, 0.1, 0.05, 0.35)
	if twin:
		VoxGrid.shade_twin(m, g, fill, w, h, s, o, false, mat)
	return m

## размеры по кубикам (в метрах, от основания ствола): крона — центр и радиус по листве, высота низа/верха;
## корни — размах коры у земли. Нужны для столкновений и чтобы кроны соседних деревьев не налезали
var crown_c := Vector3.ZERO
var crown_r := 0.0
var crown_y0 := 0.0
var crown_y1 := 0.0
var root_r := 0.0
var root_h := 0.0
func measure() -> void:
	var half := float(w) * 0.5
	var sy := w * w
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	root_h = r0 * d.root_height + r0 * d.root_thickness + 0.3
	root_r = r0
	var leaves_n := 0
	for q in fill:
		var v := g[q]
		var p := Vector3((float(q % w) + 0.5 - half) * s, float(q / sy) * s + s * 0.5 - y0, (float((q / w) % w) + 0.5 - half) * s)
		if v == 1:
			if p.y > -0.1 and p.y < root_h:
				root_r = maxf(root_r, Vector2(p.x, p.z).length())
		else:
			lo = lo.min(p)
			hi = hi.max(p)
			leaves_n += 1
	if leaves_n == 0:
		crown_c = Vector3(0, h0, 0)
		crown_r = r0
		crown_y0 = h0
		crown_y1 = h0
		return
	crown_c = (lo + hi) * 0.5
	crown_r = maxf(hi.x - lo.x, hi.z - lo.z) * 0.5
	crown_y0 = lo.y
	crown_y1 = hi.y

## освободить сетку (после того как все цвета сделаны)
func free_grid() -> void:
	g = PackedByteArray()
	fill = PackedInt32Array()

var _far: TreeGen
## огрублённая форма для дальних деревьев (считается один раз)
func far() -> TreeGen:
	if _far == null:
		_far = half()
	return _far

## огрублённая копия формы: кубики вдвое крупнее (для дальних деревьев — в ~4 раза меньше граней)
func half() -> TreeGen:
	var o := TreeGen.new()
	o.d = d
	o.s = s * 2.0
	o.w = (w + 1) / 2
	o.h = (h + 1) / 2
	o.y0 = y0
	o.H = H
	o.r0 = r0
	o.h0 = h0
	o.lean = lean
	o.seed_k = seed_k
	o.g.resize(o.w * o.w * o.h)
	var cnt := {}
	for q in fill:
		var ix := q % w
		var iz := (q / w) % w
		var iy := q / (w * w)
		var oq := ((iy >> 1) * o.w + (iz >> 1)) * o.w + (ix >> 1)
		var v := g[q]
		# кора — если в восьмёрке коры 2+ кубика или там одна кора, иначе листва
		var c: int = cnt.get(oq, 0)
		if v == 1:
			c += 16
		cnt[oq] = c + 1
		if o.g[oq] == 0:
			o.fill.append(oq)
			o.g[oq] = v if v != 4 else 2
	for oq: int in o.fill:
		var c: int = cnt[oq]
		var bark_n := c >> 4
		if bark_n >= 2 or bark_n == (c & 15):
			o.g[oq] = 1
		elif o.g[oq] == 1:
			o.g[oq] = 2
	return o
