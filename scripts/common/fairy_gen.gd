@tool
class_name FairyGen
extends TreeGen
## Форма сказочного дерева, куста или гриба (FairyTreeDef): трубки ствола и ветвей, комки листвы, пряди. Без кубиков.
## Сетки по ней собирает FairyMesh. Поля размеров (r0, h0, crown_r…) — те же, что у TreeGen: по ним мир ставит дерево и его столкновения.

var f: FairyTreeDef
var tubes: Array = []            # [точки, радиусы, 0 — ствол, 1 — ветка, 2 — ножка гриба]
var balls: Array = []            # комки: [середина, полуоси, второй цвет 0..1]
var roots: Array = []            # корни по точкам: под ними не растёт трава
var ropes: Array = []            # пряди: [верх, длина, ширина, наружу]
var mid := Vector3.ZERO          # середина кроны
var size := Vector3.ONE          # её полуоси
var leaf_at := PackedVector3Array()   # где на самом деле выросли веточки (пишет FairyMesh): на них висят плоды и фонарики
var caps: Array = []             # шляпки: [середина низа, радиус, высота, наклон]
var _r: RandomNumberGenerator

func build(def: TreeDef, rng: RandomNumberGenerator, _voxel := 0.0, _crown_mul := 1.0, _trunk_mul := 1.0) -> void:
	d = def
	f = def as FairyTreeDef
	_r = rng
	seed_k = rng.randi()
	y0 = 0.0
	H = f.tall * (1.0 + rng.randf_range(-f.vary, f.vary))
	r0 = 0.058 * pow(H, 0.85) * f.trunk_thick
	if f.plant == 1:
		_bush()
	elif f.plant == 2:
		_mushroom()
	else:
		_tree()
	measure()

func measure() -> void:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for b: Array in balls:
		lo = lo.min((b[0] as Vector3) - (b[1] as Vector3))
		hi = hi.max((b[0] as Vector3) + (b[1] as Vector3))
	for c: Array in caps:
		lo = lo.min((c[0] as Vector3) - Vector3(c[1], 0.0, c[1]))
		hi = hi.max((c[0] as Vector3) + Vector3(c[1], c[2], c[1]))
	if lo.x == INF:
		lo = Vector3(-r0, H, -r0)
		hi = Vector3(r0, H, r0)
	crown_c = (lo + hi) * 0.5
	crown_r = maxf(hi.x - lo.x, hi.z - lo.z) * 0.5
	crown_y0 = maxf(lo.y, 0.0)
	crown_y1 = hi.y
	root_h = r0 * 1.2
	root_r = r0 * (1.0 + f.root_big * 1.3) if f.plant == 0 else r0
	h0 = maxf(0.5, crown_y0)

func far() -> TreeGen:
	return self

func free_grid() -> void:
	pass

# ───── ствол ─────

static func _bez(a: Vector3, b: Vector3, c: Vector3, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / float(n)
		out.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
	return out

func _tube(pts: PackedVector3Array, ra: float, rb: float, kind: int, flare := 0.0) -> void:
	var rr := PackedFloat32Array()
	for i in pts.size():
		var t := float(i) / float(maxi(1, pts.size() - 1))
		rr.append(lerpf(ra, rb, pow(t, 0.8)) * (1.0 + flare * exp(-maxf(pts[i].y, 0.0) / maxf(ra * 1.5, 0.05))))
	tubes.append([pts, rr, kind])

func _tree() -> void:
	var tall := H * f.crown_tall
	size = Vector3(H * f.crown_wide * 0.5, tall * 0.5, H * f.crown_wide * 0.5)
	var az := _r.randf() * TAU
	var side := Vector3(cos(az), 0, sin(az))
	var end_y := H - tall * (0.12 if f.crown_form == 2 else 0.9 if f.crown_form == 7 else 0.72 if f.crown_form in [6, 8] else 0.98 if f.trunk == 4 else 0.68 if f.trunk < 3 and f.crown_form in [0, 1, 3, 4, 5, 9, 10] else 0.45)
	var b := f.trunk_bend
	var top := side * H * 0.10 * b * (0.0 if f.trunk == 0 else 1.0) + Vector3(0, end_y, 0)
	var cross := side.cross(Vector3.UP)
	var fl := 0.4 + f.root_big * 0.45
	var tips: Array = []          # откуда растут ветви: [точка, радиус]
	var spine := PackedVector3Array()
	match f.trunk:
		2, 3:
			var many := 1 if f.trunk == 2 else 3
			var turns := 1.6 if many == 1 else 1.3
			for q in many:
				var pts := PackedVector3Array()
				var n := 22
				for i in n + 1:
					var t := float(i) / float(n)
					var a := az + TAU * (turns * t + float(q) / float(many))
					var rad := r0 * (0.75 + 0.5 * b) * (1.0 - 0.45 * t) if many > 1 else H * 0.055 * b * sin(PI * minf(t * 1.15, 1.0)) * (1.0 + 0.3 * t)
					pts.append(Vector3(cos(a) * rad, lerpf(-0.5, end_y, t), sin(a) * rad))
				if many > 1:
					_tube(pts, r0 * 0.62, r0 * 0.28, 0, fl)
				if q == 0:
					spine = pts
				tips.append([pts[pts.size() - 1], r0 * 0.4])
			top = Vector3(0, end_y, 0)
		5:
			var arms := 3 + _r.randi() % 3
			for q in arms:
				var a := az + TAU * float(q) / float(arms) + _r.randf_range(-0.3, 0.3)
				var o := Vector3(cos(a), 0, sin(a))
				var e := o * size.x * 0.5 + Vector3(0, end_y + _r.randf_range(-0.2, 0.05) * tall, 0)
				var pts := _bez(o * r0 * 0.7 + Vector3(0, -0.5, 0), o * (r0 + size.x * 0.25 * (1.0 - b * 0.4)) + Vector3(0, end_y * 0.5, 0), e, 12)
				_tube(pts, r0 * 0.6, r0 * 0.25, 0, fl)
				tips.append([e, r0 * 0.28])
				if q == 0:
					spine = pts
			top = Vector3(0, end_y, 0)
		_:
			var n := 16
			for i in n + 1:
				var t := float(i) / float(n)
				var w := side * sin(t * PI * 1.55) * H * 0.075 * b + cross * sin(t * PI * 2.3 + 0.6) * H * 0.03 * b - cross * sin(0.6) * H * 0.03 * b * (1.0 - t) if f.trunk in [1, 4] else side * sin(t * 5.0) * r0 * 0.15
				spine.append(Vector3(0, lerpf(-0.5, end_y, t), 0) + w + side * H * 0.10 * b * t * t * (1.0 if f.trunk in [1, 4] else 0.0))
			top = spine[n]
			tips.append([top, r0 * 0.45])
	lean = Vector3(top.x, 0, top.z) * 0.4
	mid = Vector3(top.x, H - tall * 0.5, top.z)
	if f.crown_form == 7:          # месяц стоит нижним рогом на стволе
		mid.x += size.x * 0.05
	var bundle := f.trunk in [0, 1, 2, 4]      # ствол из жил: корень, ствол и ветвь — одна жила
	if not bundle:
		_roots(spine)
	_crown()
	if bundle:
		_strands(spine)
	_twigs()
	# ветви: к комкам, до которых ствол не достаёт сам
	if bundle:
		return
	if not f.crown_form in [2, 6, 7, 8]:
		var got := 0
		var forks: Array = []      # где толстые ветви делятся: дальше ветки растут уже из них, а не из ствола
		for c: Array in balls:
			var p: Vector3 = c[0]
			var ra: Vector3 = c[1]
			var from: Vector3 = tips[0][0]
			var fr: float = tips[0][1]
			for t: Array in tips:
				if p.distance_to(t[0]) < p.distance_to(from):
					from = t[0]
					fr = t[1]
			if got >= 6:
				from = forks[0][0]
				for t: Array in forks:
					if p.distance_to(t[0]) < p.distance_to(from):
						from = t[0]
			elif f.crown_form == 5 or f.trunk < 2:   # со ствола, чуть ниже комка
				var want := p.y - Vector2(p.x - from.x, p.z - from.z).length() * 0.5 - H * 0.05 * _r.randf()
				for q in spine:
					if q.y > H * (1.0 - f.crown_tall) * 0.86 and absf(q.y - want) < absf(from.y - want):
						from = q
			if from.distance_to(p) < ra.y * 0.9 or got > 22:
				continue
			got += 1
			var e := p - Vector3(0, ra.y * 0.35, 0)
			var bend := from.lerp(e, 0.55) + Vector3(0, -from.distance_to(e) * 0.12, 0)
			var pts := _bez(from, bend, e, 7)
			var thick := r0 * clampf(0.3 + 0.32 * ra.x / maxf(size.x * 0.35, 0.01), 0.25, 0.6) * (1.0 if got <= 6 else 0.5)
			_tube(pts, minf(thick, _thick_at(from)) if got <= 6 else thick, r0 * 0.09, 1)
			if got <= 6:
				forks.append([pts[4], thick * 0.6])

# гладкая линия через точки [место, радиус]
func _smooth(k: Array, kind := 0, vein := false) -> void:
	var pts := PackedVector3Array()
	var rr := PackedFloat32Array()
	var n := k.size()
	for i in n - 1:
		var p0: Vector3 = k[maxi(i - 1, 0)][0]
		var p1: Vector3 = k[i][0]
		var p2: Vector3 = k[i + 1][0]
		var p3: Vector3 = k[mini(i + 2, n - 1)][0]
		var parts := clampi(ceili(p1.distance_to(p2) / maxf(0.12, 0.75 * maxf(k[i][1], k[i + 1][1]))), 1, 6)
		for q in parts:
			var t := float(q) / float(parts)
			pts.append(p1.cubic_interpolate(p2, p0, p3, t))
			rr.append(lerpf(k[i][1], k[i + 1][1], t))
	pts.append(k[n - 1][0])
	rr.append(k[n - 1][1])
	tubes.append([pts, rr, kind, vein])      # vein — жила ствола: между жилами FairyMesh прорезает борозды

# Ствол — несколько толстых жил, скрученных вместе. Каждая внизу уходит корнем в землю, а вверху — ветвью в крону; FairyMesh сплавляет их в одно тело.
func _strands(spine: PackedVector3Array) -> void:
	var n := 4 + (1 if f.trunk_thick > 1.2 else 0)
	var az := _r.randf() * TAU
	var twist := _r.randf_range(0.7, 1.5) * (0.5 + 0.5 * f.trunk_bend) * (1.0 if _r.randf() < 0.5 else -1.0)
	var ph := _r.randf() * TAU
	var m := spine.size() - 1
	var len_ := 0.0
	for i in m:
		len_ += spine[i].distance_to(spine[i + 1])
	var free := not f.crown_form in [2, 6, 7, 8]
	# рамка вдоль оси
	var xs := PackedVector3Array()
	var ys := PackedVector3Array()
	var ax := Vector3.RIGHT
	for i in m + 1:
		var dir := (spine[mini(i + 1, m)] - spine[maxi(i - 1, 0)]).normalized()
		ax = (ax - dir * ax.dot(dir)).normalized()
		xs.append(ax)
		ys.append(dir.cross(ax))
	var fat := func(t: float) -> float:       # толщина ствола: наплывы, а не ровный конус
		return r0 * (lerpf(1.0, 0.7 if free else 0.35, t) + 0.12 * sin(t * 9.0 + ph) * t * (1.3 - t) + 0.25 * exp(-t * 7.0))
	var used := {}
	var limbs: Array = []           # точки ветвей: от них пойдут ветки потоньше
	var core: Array = []
	for i in range(1, m + 1, 2):
		var t := float(i) / float(m)
		core.append([spine[i], (fat.call(t) as float) * lerpf(0.8, 0.5, f.veins)])
	_smooth(core)
	for i in n:
		var a := az + TAU * float(i) / float(n) + _r.randf_range(-0.22, 0.22)
		var big := _r.randf_range(0.85, 1.2)
		var k: Array = []
		var o := Vector3(cos(a), 0, sin(a))
		# корень, от кончика к стволу
		if f.root_big > 0.01:
			var far_ := r0 * (1.6 + f.root_big * 1.9 * big)
			var sw := _r.randf_range(-0.5, 0.5)
			var hump := _r.randf_range(0.1, 0.45)
			var way := func(q: float) -> Vector3:
				return o.rotated(Vector3.UP, sw * q * q + 0.32 * sin(q * 6.5 + ph + a) * q)
			k.append([(way.call(1.0) as Vector3) * far_ + Vector3(0, -r0 * 0.02, 0), r0 * 0.07])
			k.append([(way.call(0.8) as Vector3) * lerpf(r0, far_, 0.76) + Vector3(0, r0 * 0.1, 0), r0 * 0.21 * big])
			k.append([(way.call(0.55) as Vector3) * lerpf(r0, far_, 0.48) + Vector3(0, r0 * (0.16 + hump * 0.5), 0), r0 * 0.28 * big])
			k.append([(way.call(0.25) as Vector3) * lerpf(r0, far_, 0.2) + Vector3(0, r0 * (0.34 + hump), 0), r0 * 0.4 * big])
			var path := PackedVector3Array()
			for q in 3:
				for u in 3:
					path.append((k[q][0] as Vector3).lerp(k[q + 1][0], u / 3.0))
			roots.append(path)
			if big > 0.98 and f.root_big > 0.5:            # раздваивается
				var sd := 1.0 if _r.randf() < 0.5 else -1.0
				var c0: Vector3 = k[2][0]
				var side_ := o.rotated(Vector3.UP, 0.9 * sd)
				var L := (far_ - r0) * 0.62
				var tip := c0 + side_.rotated(Vector3.UP, -0.2 * sd) * L
				tip.y = -r0 * 0.02
				_smooth([[(k[3][0] as Vector3).lerp(c0, 0.5), r0 * 0.24], [c0 + side_ * L * 0.2 - Vector3(0, c0.y * 0.25, 0), r0 * 0.23], [c0 + side_.rotated(Vector3.UP, 0.12 * sd) * L * 0.62 - Vector3(0, c0.y * 0.6, 0), r0 * 0.17], [tip, r0 * 0.05]])
				roots.append(PackedVector3Array([c0 + side_ * L * 0.25, c0 + side_ * L * 0.5, c0 + side_ * L * 0.75, tip]))
		else:
			k.append([Vector3(o.x * r0 * 0.6, -0.3, o.z * r0 * 0.6), r0 * 0.5])
		# по стволу, обвивая ось
		var leave := 1.0 if not free else (0.62 + 0.38 * fposmod(float(i) * 0.618 + 0.3, 1.0) if f.trunk != 4 else 1.0)
		var i0 := 1
		while i0 < m and spine[i0].y < r0 * 1.1:
			i0 += 1
		var at := Vector3.ZERO
		var outward := o
		var up_dir := Vector3.UP
		for q in range(i0, m + 1, 2 if m > 14 else 1):
			var t := float(q) / float(m)
			if t > leave and q > i0:
				break
			var aa := a + twist * (t - float(i0) / float(m))
			outward = xs[q] * cos(aa) + ys[q] * sin(aa)
			var R: float = fat.call(t)
			at = spine[q] + outward * R * lerpf(0.42, 0.68, f.veins)
			k.append([at, R * 0.47 * lerpf(1.0, big, 0.8)])
			up_dir = (spine[mini(q + 1, m)] - spine[maxi(q - 1, 0)]).normalized()
		# ветвь: выходит вбок, локтем поворачивает вверх и уходит в комок листвы
		if free and not balls.is_empty():
			var flat := Vector3(outward.x, 0, outward.z).normalized()
			var best := -1
			var score := -INF
			for j in balls.size():
				var to: Vector3 = (balls[j][0] as Vector3) - at
				var sc := flat.dot(Vector3(to.x, 0, to.z).normalized()) * 1.2 + (balls[j][1] as Vector3).x / maxf(size.x, 0.01) - (2.5 if used.has(j) else 0.0) - (1.5 if to.y < 0.0 else 0.0)
				if sc > score:
					score = sc
					best = j
			used[best] = true
			var ra: Vector3 = balls[best][1]
			var e: Vector3 = (balls[best][0] as Vector3) - Vector3(0, ra.y * 0.2, 0)
			_limb(k, at, up_dir, e, k[-1][1], limbs)
			# развилка: от локтя вбок отходит ветка покороче
			var fk: Array = limbs[-2]
			var fp: Vector3 = fk[0]
			var fr: float = fk[1]
			var fd: Vector3 = fk[2]
			var sd := fd.cross(Vector3.UP).normalized() * (1.0 if _r.randf() < 0.5 else -1.0)
			var L := e.distance_to(at) * _r.randf_range(0.2, 0.3)
			var go := (fd * 0.5 + sd * 0.8 + Vector3(0, 0.25, 0)).normalized()
			_smooth([[fp - fd * fr * 2.0, fr * 0.7], [fp + go * L * 0.35, fr * 0.6], [fp + go * L * 0.7 + Vector3(0, L * 0.16, 0), fr * 0.4], [fp + go * L + Vector3(0, L * 0.42, 0), r0 * 0.04]])
		else:
			k.append([spine[m] + up_dir * r0 * 0.3, r0 * 0.12])
		_smooth(k, 0, true)
	if not free:
		return
	# голые сучья
	for i in f.boughs:
		var q := clampi(roundi(float(m) * _r.randf_range(0.4, 0.75)), 1, m - 1)
		var aa := _r.randf() * TAU
		var o := xs[q] * cos(aa) + ys[q] * sin(aa)
		var R: float = fat.call(float(q) / float(m))
		var L := len_ * _r.randf_range(0.3, 0.45)
		var c := spine[q] + o * R * 0.6
		var el := c + o * L * 0.4 + Vector3(0, L * 0.05, 0)
		var e := el + o * L * 0.3 + Vector3(0, L * 0.55, 0)
		_smooth([[c, R * 0.42], [c + o * L * 0.2, R * 0.3], [el, R * 0.25], [el.lerp(e, 0.5) + o * L * 0.06, R * 0.17], [e, R * 0.05]])
		_smooth([[el, R * 0.2], [el + o * L * 0.25 + Vector3(0, L * 0.12, 0), R * 0.14], [el + o * L * 0.55 + Vector3(0, L * 0.3, 0), R * 0.04]])
	# к остальным комкам — ветки потоньше от ближайшей ветви
	for j in balls.size():
		if used.has(j) or limbs.is_empty():
			continue
		var e: Vector3 = (balls[j][0] as Vector3) - Vector3(0, (balls[j][1] as Vector3).y * 0.2, 0)
		var from: Array = limbs[0]
		for l: Array in limbs:
			if e.distance_to(l[0]) + (3.0 if (l[0] as Vector3).y > e.y else 0.0) < e.distance_to(from[0]) + (3.0 if (from[0] as Vector3).y > e.y else 0.0):
				from = l
		if e.distance_to(from[0]) < (balls[j][1] as Vector3).y * 0.8 or e.y < (from[0] as Vector3).y - 0.1 * size.y:
			continue
		var fr: float = from[1]
		var k: Array = [[(from[0] as Vector3) - (from[2] as Vector3) * fr * 2.2, fr * 0.55]]
		_limb(k, from[0], from[2], e, fr * 0.7, [])
		_smooth(k, 1)

func _limb(k: Array, at: Vector3, dir: Vector3, e: Vector3, r: float, keep: Array) -> void:
	var to := e - at
	var L := to.length()
	var flat := Vector3(to.x, 0, to.z)
	var wob := Vector3(_r.randf_range(-1, 1), _r.randf_range(-0.6, 0.6), _r.randf_range(-1, 1)) * L * 0.12
	var p1 := at + dir * minf(L * 0.14, r * 2.2) + flat * 0.16
	var p2 := at + flat * 0.52 + Vector3(0, to.y * 0.28, 0) + wob
	var p3 := at + flat * 0.84 + Vector3(0, to.y * 0.66, 0) - wob * 0.7
	k.append([p1, r * 0.78])
	k.append([p2, maxf(r * 0.62, r0 * 0.07)])
	k.append([p3, maxf(r * 0.42, r0 * 0.05)])
	k.append([e, r0 * 0.04])
	keep.append([p1.lerp(p2, 0.6), r * 0.62, (p2 - p1).normalized()])
	keep.append([p2, r * 0.55, (p3 - p2).normalized()])
	keep.append([p3, r * 0.36, (e - p3).normalized()])

# корень начинается ребром на стволе, стекает вниз и долго ползёт по земле, петляя и сужаясь; толстые раздваиваются
func _roots(spine: PackedVector3Array) -> void:
	if f.root_big <= 0.01:
		return
	var n := 5 + _r.randi() % 2
	var az := _r.randf() * TAU
	var solid := f.trunk < 3 or f.trunk == 4
	for i in n:
		var a := az + TAU * float(i) / float(n) + _r.randf_range(-0.3, 0.3)
		var k := _r.randf_range(0.7, 1.15)
		_root(spine, a, k, solid, 0.0)
		if k > 0.85 and f.root_big > 0.6:
			var sd := 1.0 if _r.randf() < 0.5 else -1.0
			_root(spine, a + 0.34 * sd, k * 0.75, solid, 0.5 * sd)

func _root(spine: PackedVector3Array, a: float, k: float, solid: bool, fork: float) -> void:
	var o := Vector3(cos(a), 0, sin(a))
	var turn := _r.randf_range(-0.35, 0.35) + fork
	var far_ := r0 * (1.6 + f.root_big * 2.9 * k)
	var up := minf(r0 * (0.9 + f.root_big * 0.8 * k) if solid else r0 * 0.8, H * (1.0 - f.crown_tall) * 0.7)
	var fat := r0 * clampf(0.34 + f.root_big * 0.10, 0.3, 0.6) * (0.6 + 0.4 * k)
	var ph := _r.randf() * TAU
	var pts := PackedVector3Array()
	var rr := PackedFloat32Array()
	for q in 15:
		var t := float(q) / 14.0
		var r := fat * (lerpf(0.3, 1.0, smoothstep(0.0, 0.3, t)) if t < 0.3 else lerpf(1.0, 0.16, pow((t - 0.3) / 0.7, 0.95)))
		var run := maxf(0.0, (t - 0.22) / 0.78)
		var y := up * pow(1.0 - minf(t / 0.42, 1.0), 1.7) + r * 0.6 + r0 * 0.10 * sin(run * 8.0 + ph) * run * (1.0 - run) - (fat * 0.9 + 0.1) * smoothstep(0.88, 1.0, t)
		var out := r0 * lerpf(0.3, 1.0, smoothstep(0.0, 0.34, t)) + (far_ - r0) * pow(run, 1.15)
		var c := _along(spine, y) if solid else Vector3.ZERO
		var w := 1.0 - smoothstep(0.2, 0.5, t)
		pts.append(Vector3(c.x * w, y, c.z * w) + o.rotated(Vector3.UP, turn * run * run + 0.22 * sin(run * 6.0 + ph) * run) * out)
		rr.append(r)
	tubes.append([pts, rr, 0])
	roots.append(pts)

# точка ствола на этой высоте
static func _along(spine: PackedVector3Array, y: float) -> Vector3:
	for i in spine.size() - 1:
		if spine[i + 1].y >= y and spine[i + 1].y > spine[i].y:
			return spine[i].lerp(spine[i + 1], clampf((y - spine[i].y) / (spine[i + 1].y - spine[i].y), 0.0, 1.0))
	return spine[-1] if not spine.is_empty() else Vector3.ZERO

# ───── крона ─────

func _ball(p: Vector3, r: Vector3) -> void:
	var k := 0.0
	if f.leaf_two_how == 0 and f.leaf_two_part > 0.0:
		k = 1.0 if _r.randf() < f.leaf_two_part else 0.0
	var j := 1.0 + _r.randf_range(-0.22, 0.22) * f.ragged
	balls.append([p, r * f.puff_big * j, k])

func _crown() -> void:
	var n := maxi(1, f.puffs)
	var sx := size.x
	var sy := size.y
	match f.crown_form:
		9:      # большой купол с плоским низом, в нём несколько куполов поменьше
			var y0_ := mid.y - sy
			_ball(Vector3(mid.x, y0_ + sy * 0.95, mid.z), Vector3(sx * 0.62, sy * 1.05, sx * 0.62))
			var low := maxi(3, roundi((n - 1) * 0.6))
			var az := _r.randf() * TAU
			for i in n - 1:
				var ring := i < low
				var a := az + TAU * (float(i) / float(low) if ring else float(i - low) / float(maxi(1, n - 1 - low)) + 0.13) + _r.randf_range(-0.3, 0.3)
				var k := _r.randf_range(0.42, 0.54) if ring else _r.randf_range(0.36, 0.46)
				var o := sx * (1.0 - k) * (1.0 if ring else 0.72) * _r.randf_range(0.9, 1.08)
				var y := y0_ + sy * (_r.randf_range(0.0, 0.34) if ring else _r.randf_range(0.6, 0.95))
				_ball(Vector3(mid.x + cos(a) * o, y, mid.z + sin(a) * o), Vector3(sx * k, sy * (k + 0.36), sx * k))
		10:     # подушки листвы на концах ветвей, между ними пусто
			var az := _r.randf() * TAU
			for i in n:
				var t := (float(i) + 0.5) / float(n)
				var k := clampf(0.86 / pow(float(n), 0.34), 0.26, 0.6) * _r.randf_range(0.8, 1.2) * (1.0 - 0.15 * t)
				var o := sqrt(maxf(0.0, 1.0 - pow(t, 1.6))) * (1.0 - k * 0.72)
				var a := az + float(i) * 2.39996 + _r.randf_range(-0.3, 0.3)
				_ball(mid + Vector3(cos(a) * sx * o, sy * (-0.86 + 1.5 * t) + _r.randf_range(-0.08, 0.08) * sy, sin(a) * sx * o), Vector3(sx * k, sx * k * _r.randf_range(0.5, 0.66), sx * k))
		0, 4:
			if n == 1:
				_ball(mid, size)
			else:
				# крона — отдельные облачка на ветвях: крупные в середине, мелкие по краям, между ними видно небо
				_ball(mid + Vector3(0, size.y * 0.05, 0), size * (Vector3(0.46, 0.6, 0.46) if n > 6 else Vector3(0.6, 0.86, 0.6)))
				var az := _r.randf() * TAU
				for i in n - 1:
					var t := (float(i) + 0.5) / float(n - 1)
					var y := lerpf(0.92, -0.62, pow(t, 0.9))
					var a := az + float(i) * 2.39996 + _r.randf_range(-0.35, 0.35) * f.ragged
					var w := sqrt(maxf(0.0, 1.0 - y * y))
					var k := clampf(0.98 / pow(float(n), 0.36), 0.2, 0.6) * _r.randf_range(1.0 - 0.45 * f.ragged, 1.0 + 0.5 * f.ragged)
					var dir := Vector3(cos(a) * w, y, sin(a) * w)
					var flat := lerpf(0.92, 0.66, clampf(float(n - 6) / 8.0, 0.0, 1.0))      # чем их больше, тем они площе
					_ball(mid + dir * size * (1.0 - k * 0.7) * (1.0 + _r.randf_range(-0.12, 0.26) * f.ragged), Vector3(k * sx, k * minf(sx, sy * 1.25) * flat, k * sx))
		1:
			_ball(mid, size)
		2:
			var tiers := maxi(2, n)
			for i in tiers:
				var t := float(i) / float(tiers - 1)
				var w := sx * lerpf(1.0, 0.16, pow(t, 0.85))
				var y := mid.y - sy + (2.0 * sy) * (0.1 + 0.84 * t)
				var o := Vector3(_r.randf_range(-1, 1), 0, _r.randf_range(-1, 1)) * sx * 0.06 * f.ragged
				_ball(Vector3(mid.x * (0.4 + 0.6 * t), y, mid.z * (0.4 + 0.6 * t)) + o, Vector3(w, maxf(sy / float(tiers) * 1.25, w * 0.3), w))
		3:
			_ball(mid + Vector3(0, sy * 0.25, 0), Vector3(sx * 0.62, sy * 0.62, sx * 0.62))
			for i in n - 1:
				var a := float(i) * TAU / float(maxi(1, n - 1)) + _r.randf_range(-0.2, 0.2)
				var k := _r.randf_range(0.36, 0.46) if n > 5 else 0.52
				_ball(mid + Vector3(cos(a) * sx * (1.0 - k), sy * _r.randf_range(-0.35, 0.05), sin(a) * sx * (1.0 - k)), Vector3(sx * k, sy * 0.5, sx * k))
		5:
			for i in n:
				var t := float(i) / float(maxi(1, n - 1))
				var a := float(i) * 2.39996 + 0.7
				var k := lerpf(0.46, 0.36, t) * _r.randf_range(0.85, 1.15)
				var o := sx * (1.0 - k) * (1.0 - pow(t, 3.0))
				_ball(Vector3(mid.x + cos(a) * o, mid.y - sy + 2.0 * sy * (0.12 + 0.76 * t), mid.z + sin(a) * o), Vector3(sx * k, sx * k * 0.42, sx * k))
		6:
			var m := maxi(12, n)
			for i in m:
				var t := TAU * (float(i) + 0.5) / float(m)
				var x := 16.0 * pow(sin(t), 3.0) / 17.0
				var y := (13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t) + 2.5) / 15.0
				_flat(x * 0.76, y * 0.76, 0.25)
			for p: Vector2 in [Vector2(-0.36, 0.28), Vector2(0.36, 0.28), Vector2(0, -0.12), Vector2(0, -0.45), Vector2(0, 0.12)]:
				_flat(p.x, p.y, 0.36 if p.y > -0.4 else 0.22)
		7:
			var m := maxi(9, n)
			for i in m:
				var t := (float(i) + 0.5) / float(m)
				var a := lerpf(-0.62, 0.62, t) * PI + PI
				var k := 0.05 + 0.27 * pow(sin(t * PI), 0.8)
				_flat(cos(a) * 0.74 + 0.12, sin(a) * 0.82, k)
		8:
			var m := maxi(9, n)
			for i in m:
				var t := float(i) / float(m - 1)
				var k := lerpf(0.62, 0.07, pow(t, 0.62))
				var p := Vector2(0.0, -0.62 + t * 1.3)
				if t > 0.5:                        # макушка загибается завитком
					var a := (t - 0.5) / 0.5 * PI * 1.35
					p = Vector2(0.27 * (1.0 - cos(a)), 0.03 + 0.62 * minf(1.0, (t - 0.5) * 3.2) + 0.24 * sin(a))
				_flat(p.x, p.y, k, true)
	if f.hang > 0.0 or f.crown_form == 4:
		_hang(f.hang if f.crown_form != 4 else maxf(0.35, f.hang))

# комок плоской фигуры: сердце и месяц видны с двух сторон
func _flat(x: float, y: float, k: float, full := false) -> void:
	_ball(mid + Vector3(x * size.x, y * size.y, 0), Vector3(k * size.x, k * minf(size.y, size.x) * (1.0 if not full else 0.9), k * size.x * (1.0 if full else 0.85)))

func _hang(k: float) -> void:
	var list := balls.duplicate()
	for i in roundi(10.0 + 46.0 * k):
		var b: Array = list[_r.randi() % list.size()]
		var a := _r.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a))
		var p := (b[0] as Vector3) + o * (b[1] as Vector3).x * _r.randf_range(0.6, 0.98) - Vector3(0, (b[1] as Vector3).y * 0.25, 0)
		if Vector2(p.x - mid.x, p.z - mid.z).length() < size.x * 0.45:
			continue
		ropes.append([p, clampf((p.y - 0.4) * _r.randf_range(0.45, 0.95) * (0.5 + 0.5 * k), 0.4, H), 1.0, o])

# толщина ствола в этом месте: ветвь не должна быть толще
func _thick_at(p: Vector3) -> float:
	var best := INF
	var r := r0
	for t: Array in tubes:
		if int(t[2]) == 0:
			var pts: PackedVector3Array = t[0]
			for i in pts.size():
				var dd := pts[i].distance_squared_to(p)
				if dd < best:
					best = dd
					r = t[1][i]
	return maxf(r * 0.68, r0 * 0.12)

# тонкие веточки: расходятся веером из-под комка к его верху и видны между листьями
func _twigs() -> void:
	if f.twigs <= 0.0:
		return
	for b: Array in balls:
		var c: Vector3 = b[0]
		var r: Vector3 = b[1]
		var low := c - Vector3(0, r.y * 0.3, 0)
		var n := roundi((3.0 + 7.0 * f.twigs))
		var az := _r.randf() * TAU
		for i in n:
			var a := az + TAU * float(i) / float(n) + _r.randf_range(-0.3, 0.3)
			var up := _r.randf_range(0.05, 0.85)
			var e := c + Vector3(cos(a) * cos(up) * r.x, sin(up) * r.y * 0.95, sin(a) * cos(up) * r.z) * _r.randf_range(0.85, 1.02)
			_tube(_bez(low, low.lerp(e, 0.5) + Vector3(0, r.y * 0.25, 0), e, 5), clampf(r.x * 0.035, 0.012, 0.09), 0.008, 3)

func _bush() -> void:
	r0 = 0.05
	size = Vector3(H * f.crown_wide * 0.5, H * 0.5, H * f.crown_wide * 0.5)
	mid = Vector3(0, H * 0.46, 0)
	_crown()
	for b: Array in balls:   # куст сидит на земле, а не висит над ней
		var low := (b[0] as Vector3).y - (b[1] as Vector3).y
		if f.crown_form in [0, 1, 4] and low > 0.0 and (b[0] as Vector3).y < H * 0.45:
			b[0] = (b[0] as Vector3) - Vector3(0, low, 0)
	if f.crown_form == 10:   # подушки держатся на своих стебельках
		_twigs()
		for b: Array in balls:
			var e := (b[0] as Vector3) - Vector3(0, (b[1] as Vector3).y * 0.25, 0)
			_tube(_bez(Vector3(e.x * 0.1, -0.2, e.z * 0.1), Vector3(e.x * 0.75, e.y * 0.35, e.z * 0.75), e, 8), 0.045 * H * f.trunk_thick, 0.012 * H * f.trunk_thick, 3)

func _mushroom() -> void:
	r0 = 0.10 * H * f.trunk_thick
	var many := clampi(f.puffs, 1, 7) if f.crown_form == 0 else 1
	var az := _r.randf() * TAU
	for i in many:
		var k := 1.0 if i == 0 else _r.randf_range(0.32, 0.62)
		var a := az + float(i) * 2.39996
		var o := Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else H * f.crown_wide * _r.randf_range(0.36, 0.55))
		var w := H * f.crown_wide * 0.5 * k
		var ch := H * f.crown_tall * 0.55 * k
		var e := o + Vector3(cos(a + 1.0), 0, sin(a + 1.0)) * H * 0.12 * f.trunk_bend * k + Vector3(0, H * k - ch, 0)
		_tube(_bez(o + Vector3(0, -0.3, 0), o * 1.05 + Vector3(0, H * k * 0.5, 0), e + Vector3(0, ch * 0.3, 0), 9), r0 * k, r0 * k * 0.72, 2, 0.5)
		caps.append([e, w, ch, Vector3(e.x - o.x, H * k, e.z - o.z).normalized()])
	mid = caps[0][0]
	size = Vector3(caps[0][1], caps[0][2], caps[0][1])
