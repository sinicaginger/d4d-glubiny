@tool
class_name AnimeRock
extends RefCounted
## КАМНИ В АНИМЕ-СТИЛЕ: крупные ровные грани, скошенные светлые рёбра, рисованный свет (shaders/anime_rock.gdshader), сверху мох.
## Форма — тот же камень из кубиков (VoxGrid): он делится на глыбы, и каждая глыба огибается плоскостями. Место, размер и корень прежние.
## Галочка rocks в config/anime.tres. Сняли — камни снова из кубиков (или реалистичные, если стоит real).

const AXES := [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP]

static var _mats := {}

static func on() -> bool:
	return AnimeBody.conf().rocks

## vg — камень из кубиков, цвета: 1 — камень, 2 — пятна, 3 — мох. n — на сколько глыб делить; moss — сколько мха (меньше 0 — как в сетке).
## group: точка → номер части, которую нельзя сливать с другими (края проёма); sides — сколько граней у глыбы
static func build(vg: VoxGrid, cols: Array, n: int, mat: Material, moss := -1.0, group := Callable(), sides := 13) -> ArrayMesh:
	var parts := {}
	var tops := 0
	var green := 0
	var low := 0.0
	for q in vg.fill:
		var t := int(vg.g[q])
		if t == 0:
			continue
		var c := Vector3i(q % vg.w, q / (vg.w * vg.w), (q / vg.w) % vg.w)
		var p := vg.pos(c.x, c.y, c.z)
		low = minf(low, p.y)
		if p.y < -vg.s:
			continue      # корень глыбы вырастят сами
		if vg.vget(c.x, c.y + 1, c.z) == 0:
			tops += 1
			green += 1 if t == 3 else 0
		var g: int = group.call(p) if group.is_valid() else 0
		if not parts.has(g):
			parts[g] = PackedVector3Array()
		parts[g].append(p)
	var m := moss if moss >= 0.0 else clampf(float(green) / maxf(float(tops), 1.0) * 1.3, 0.0, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = vg.fill.size() * 31 + vg.w
	var o := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "e": PackedVector2Array()}
	var all := 0
	for g: int in parts:
		all += (parts[g] as PackedVector3Array).size()
	for g: int in parts:
		var pts: PackedVector3Array = parts[g]
		var k := maxi(1, roundi(float(n) * pts.size() / float(all))) if parts.size() > 1 else n
		for body: PackedVector3Array in _split(pts, k):
			var tone := rng.randf_range(0.93, 1.07)
			var col: Color = cols[1]
			if rng.randf() < 0.3 and cols.size() > 2:
				col = col.lerp(cols[2], 0.45)
			_body(o, body, vg.s, low, rng, col * tone, m, sides, group.is_valid())
	return _done(o, cols, mat)

static func _done(o: Dictionary, cols: Array, mat: Material) -> ArrayMesh:
	if (o["v"] as PackedVector3Array).is_empty():
		return null
	var mc: Color = cols[3] if cols.size() > 3 else cols[1]
	var u1 := PackedVector2Array()
	u1.resize((o["v"] as PackedVector3Array).size())
	u1.fill(Vector2(mc.r, mc.g))
	var u2: PackedVector2Array = o["e"]
	for i in u2.size():
		u2[i] = Vector2(mc.b, u2[i].x)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = o["v"]
	arr[Mesh.ARRAY_NORMAL] = o["n"]
	arr[Mesh.ARRAY_COLOR] = o["c"]
	arr[Mesh.ARRAY_TEX_UV] = u1
	arr[Mesh.ARRAY_TEX_UV2] = u2
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.index()
	var out := st.commit()
	out.surface_set_material(0, mat)
	return out

## камень породы RockDef по плану из RockGen: каждая настройка формы и цвета видна. Глыба — эллипсоид, срезанный плоскостями;
## у гранёного это его же грани и сколы, у бугристого — грани, сдвинутые шумом
static func rock(vg: VoxGrid, rd: RockDef, cols: Array, mat: Material) -> ArrayMesh:
	var plan := vg.plan
	var rng := RandomNumberGenerator.new()
	rng.seed = int(plan["seed"]) + 7
	var o := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "e": PackedVector2Array()}
	var low := -maxf(float(plan["root"]), 0.15)
	var lean: float = plan["lean"]
	var spread := rd.shade * 0.45
	for body: Dictionary in plan["bodies"]:
		var c: Vector3 = body["c"]
		var r: Vector3 = body["r"]
		var bs := Basis(Vector3.UP, float(body["yaw"])).transposed()
		var unit: Array = body["faces"]
		if unit.is_empty():
			unit = _bumps(rd, rng)
		# слои: пласты один на другом, через один — второго цвета
		var top: float = body["top"]
		var n := clampi(ceili((top + 0.05) / rd.layers), 1, 8) if rd.layers > 0.0 else 1
		var step := maxf(rd.layers, (top + 0.05) / float(n)) if n > 1 else 0.0
		var tone := rng.randf_range(0.95, 1.05)
		for i in n:
			var k := 1.0 - 0.15 * rd.layer_step * float(i % 3) - (0.05 if i % 2 == 1 else 0.0)
			var pl: Array[Plane] = []
			for f: Array in unit:
				var u: Vector3 = f[0]
				if u.y < -0.1:      # ниже пояса камень идёт в землю: чем ровнее дно, тем отвеснее бока
					if Vector2(u.x, u.z).length() < 0.45:
						continue
					u = Vector3(u.x, -0.16 * (1.0 - rd.flat_bottom) * u.length(), u.z).normalized()
				var m := bs * Vector3(u.x / r.x, u.y / r.y, u.z / r.z)
				var w := Vector3(m.x, m.y - lean * m.x, m.z)
				var far := float(f[1]) * k + m.dot(c) + m.x * lean * float(plan["from"])
				pl.append(Plane(w.normalized(), far / w.length()))
			var tilt := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * (0.25 * rd.layer_wobble if n > 1 else 0.06)
			var y := minf(top, step * float(i + 1)) if n > 1 else top
			var up := (Vector3.UP + tilt).normalized()
			pl.append(Plane(up, up.dot(Vector3(c.x + lean * (y + float(plan["from"])), y, c.z))))
			if i > 0:
				pl.append(Plane(Vector3.DOWN, -(step * float(i) - maxf(0.12, step * rd.layer_wobble * 0.3))))
				pl.append(Plane(Vector3.DOWN, -low + 1.0))      # у верхних пластов дно видно
			else:
				pl.append(Plane(Vector3.DOWN, -low))
			var col: Color = cols[1]
			if i % 2 == 1:
				col = col.lerp(cols[2], 0.5)
			var size := minf(r.x, minf(r.y, r.z)) if n == 1 else minf(r.x, step * 0.5)
			if n > 1 or maxf(r.x, r.z) < 0.6:
				_shaped(o, pl, size, rng, col * tone, rd, spread, cols[2], n > 1)      # у соседних слоёв грани те же
				continue
			# большой камень расколот на две глыбы: одна чуть меньше и ниже, между ними щель
			var a := rng.randf_range(-0.5, 0.5)
			var cut := (bs * Vector3(cos(a) / r.x, rng.randf_range(-0.25, 0.25) / r.x, sin(a) / r.x)).normalized()
			var at := cut.dot(c) + rng.randf_range(-0.3, 0.3) * r.x
			for side: float in [1.0, -1.0]:
				var half: Array[Plane] = []
				for q: Plane in pl:
					half.append(q if side > 0.0 or q == pl[-1] else Plane(q.normal, q.d - size * rng.randf_range(0.04, 0.2)))
				half.insert(0, Plane(cut * side, at * side + size * 0.03))
				_shaped(o, half, size, rng, col * tone * (1.0 if side > 0.0 else rng.randf_range(0.92, 1.04)), rd, spread, cols[2])
	for sp: Array in plan["spikes"]:
		var a: Vector3 = sp[0]
		var ax: Vector3 = ((sp[1] as Vector3) - a)
		var tall := ax.length()
		ax /= tall
		var side := ax.cross(Vector3.RIGHT if absf(ax.x) < 0.8 else Vector3.BACK).normalized()
		var wide: float = sp[2]
		var pl: Array[Plane] = []
		var spin := rng.randf() * TAU
		for i in 6:
			var d := side.rotated(ax, spin + TAU * (i + rng.randf_range(-0.25, 0.25)) / 6.0)
			var q := (d * tall + ax * wide * 0.6).normalized()      # кверху тоньше, но не в иглу
			pl.append(Plane(q, q.dot(a + d * wide)))
			var f := Vector3(d.x, 0.0, d.z).normalized()      # под основанием — столб того же размера
			if d.y < 0.5 and d.y > -0.5:
				pl.append(Plane(f, f.dot(a) + wide * 1.02))
		var cap := (ax + side.rotated(ax, rng.randf() * TAU) * 0.45).normalized()
		pl.append(Plane(cap, cap.dot(sp[1])))
		pl.append(Plane(Vector3.DOWN, -minf(a.y, low)))
		_shaped(o, pl, wide, rng, (cols[1] as Color) * rng.randf_range(0.95, 1.05), rd, spread, cols[2], true)
	return _done(o, cols, mat)

# грани бугристого камня: чем мельче бугры (noise_scale), тем их больше, чем бугристее — тем дальше каждая от ровного круга
static func _bumps(rd: RockDef, rng: RandomNumberGenerator) -> Array:
	var n := clampi(roundi(9.0 + rd.noise_scale * 9.0), 10, 36)
	var out := []
	var spin := rng.randf() * TAU
	for i in n:
		var y := lerpf(0.97, -0.35, (float(i) + 0.3) / float(n))
		var a := spin + float(i) * 2.39996 + rng.randf_range(-0.25, 0.25)
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y + rng.randf_range(-0.1, 0.1), sin(a) * sqrt(1.0 - y * y)).normalized()
		out.append([d, 0.95 + rd.roughness * rng.randf_range(-0.55, 0.25)])
	return out

# срезать по плоскостям; последняя — дно, его не видно
static func _shaped(o: Dictionary, pl: Array[Plane], size: float, rng: RandomNumberGenerator, col: Color, rd: RockDef, spread: float, spot: Color, all := false) -> void:
	var face := _faces(pl)
	var area := {}
	var sum := 0.0
	for i: int in face:
		area[i] = _area(face[i])
		sum += area[i]
	# крошечные грани выбросить, пока камень от этого не раскрывается
	var big: Array[Plane] = []
	for i in pl.size():
		if all or i == pl.size() - 1 or face.has(i) and area[i] > sum * 0.006:
			big.append(pl[i])
	var less := _faces(big)
	var whole := not less.is_empty()
	for i: int in less:
		for e: Array in less[i]:
			whole = whole and int(e[1]) >= 0 and (e[0] as Vector3).length() < 30.0
	if whole:
		pl = big
		face = less
	if face.size() < 4 or sum > 4000.0:
		return
	_bevel(o, pl, face, clampf(size * 0.10, 0.012, 0.10), rng, col, rd.moss, spread, rd.spots, spot)

# поделить точки на k глыб: середины подальше друг от друга, потом несколько шагов k-средних
static func _split(pts: PackedVector3Array, k: int) -> Array:
	if k <= 1 or pts.size() < k * 6:
		return [pts]
	var mid: Array[Vector3] = []
	var far := PackedFloat32Array()
	far.resize(pts.size())
	far.fill(INF)
	var next := pts[0]
	for p in pts:      # первая — самая высокая
		if p.y > next.y:
			next = p
	for i in k:
		mid.append(next)
		var bd := -1.0
		for j in pts.size():
			far[j] = minf(far[j], pts[j].distance_squared_to(mid[-1]))
			if far[j] > bd:
				bd = far[j]
				next = pts[j]
	var own: Array = []
	for step in 4:
		own.clear()
		for i in k:
			own.append(PackedVector3Array())
		for p in pts:
			var b := 0
			var bd := INF
			for i in k:
				var dd := p.distance_squared_to(mid[i])
				if dd < bd:
					bd = dd
					b = i
			own[b].append(p)
		for i in k:
			var s := Vector3.ZERO
			for p: Vector3 in own[i]:
				s += p
			if not (own[i] as PackedVector3Array).is_empty():
				mid[i] = s / float((own[i] as PackedVector3Array).size())
	return own.filter(func(a: PackedVector3Array) -> bool: return a.size() > 3)

# одна глыба: плоскости вокруг точек → многогранник со скошенными рёбрами
static func _body(o: Dictionary, pts: PackedVector3Array, s: float, low: float, rng: RandomNumberGenerator, col: Color, moss: float, sides: int, axes: bool) -> void:
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = mn.min(p)
		mx = mx.max(p)
	var ground := mn.y < s * 2.0
	var c := (mn + mx) * 0.5
	var ext := (mx - mn) * 0.5 + Vector3.ONE * s * 0.5
	var dirs: Array[Vector3] = []
	var spin := rng.randf() * TAU
	for i in sides:      # равномерно по шару, со сдвигом; снизу граней почти нет
		var y := lerpf(0.97, -0.35 if ground else -0.95, (float(i) + 0.3) / float(sides))
		var a := spin + float(i) * 2.39996 + rng.randf_range(-0.25, 0.25)
		dirs.append(Vector3(cos(a) * sqrt(1.0 - y * y), y + rng.randf_range(-0.1, 0.1), sin(a) * sqrt(1.0 - y * y)).normalized())
	if axes:
		dirs.append_array(AXES)
	var pl: Array[Plane] = []
	for d in dirs:
		# грань вытянутой глыбы повёрнута вслед за её формой
		var q := d if axes else Vector3(d.x / ext.x, d.y / ext.y, d.z / ext.z).normalized().slerp(d, 0.5)
		var h := -INF
		for p in pts:
			h = maxf(h, q.dot(p))
			if ground and p.y < s * 2.0:
				h = maxf(h, q.dot(Vector3(lerpf(p.x, c.x, 0.12), low, lerpf(p.z, c.z, 0.12))))
		pl.append(Plane(q, h + s * 0.2 + (rng.randf() * 0.06 if axes and sides > 0 else 0.0)))      # чуть вразнобой: ровные грани соседних глыб не должны совпасть
	for i in (0 if axes else 2):      # сколы
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 0.9), rng.randf_range(-1, 1)).normalized()
		var h := -INF
		for p in pts:
			h = maxf(h, d.dot(p))
		var h0 := d.dot(c)
		pl.append(Plane(d, h0 + (h - h0) * rng.randf_range(0.72, 0.88)))
	pl.append(Plane(Vector3.DOWN, -(low if ground else mn.y - s * (0.5 if axes else 1.5))))
	# мелкие грани выбросить: остаются крупные
	var face := {}
	var whole := pl.duplicate()
	var turn_off := 0
	for turn in 4:
		face = _faces(pl)
		var area := {}
		var sum := 0.0
		for i: int in face:
			area[i] = _area(face[i])
			sum += area[i]
		var drop: Array[int] = []
		for i in (sides - turn_off if axes else pl.size() - 1):      # ровные края проёма не трогаем
			if not face.has(i) or area[i] < sum * 0.018:
				drop.append(i)
		if drop.is_empty():
			break
		drop.reverse()
		for i in drop:
			pl.remove_at(i)
		turn_off += drop.size()
	face = _faces(pl)
	for i: int in face:
		for e: Array in face[i]:
			if (e[0] as Vector3).distance_to(c) > ext.length() * 3.0 + absf(low):      # без мелкой грани глыба раскрылась — вернуть все
				pl = whole
	face = _faces(pl)
	var bev := clampf(minf(ext.x, minf(ext.y, ext.z)) * 0.10, 0.018, 0.09)
	_bevel(o, pl, face, bev, rng, col, moss)

# грани многогранника: номер плоскости → [[точка, плоскость ребра, что идёт дальше], …]
static func _faces(pl: Array[Plane]) -> Dictionary:
	var out := {}
	for i in pl.size():
		var n := pl[i].normal
		var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := n.cross(u)
		var at := n * pl[i].d
		var poly := [[at + (u + w) * 60.0, -1], [at + (w - u) * 60.0, -1], [at - (u + w) * 60.0, -1], [at + (u - w) * 60.0, -1]]
		for j in pl.size():
			if j == i or poly.is_empty():
				continue
			var cut := []
			for a in poly.size():
				var p: Vector3 = poly[a][0]
				var q: Vector3 = poly[(a + 1) % poly.size()][0]
				var dp := pl[j].distance_to(p)
				var dq := pl[j].distance_to(q)
				if dp <= 0.0:
					cut.append(poly[a])
					if dq > 0.0:
						cut.append([p.lerp(q, dp / (dp - dq)), j])      # дальше ребро идёт по плоскости j
				elif dq <= 0.0:
					cut.append([p.lerp(q, dp / (dp - dq)), poly[a][1]])
			poly = cut
		if poly.size() > 2:
			out[i] = poly
	return out

static func _area(poly: Array) -> float:
	var s := Vector3.ZERO
	for a in range(1, poly.size() - 1):
		s += ((poly[a][0] as Vector3) - poly[0][0]).cross((poly[a + 1][0] as Vector3) - poly[0][0])
	return s.length() * 0.5

static func _bevel(o: Dictionary, pl: Array[Plane], face: Dictionary, bev: float, rng: RandomNumberGenerator, col: Color, moss: float, spread := 0.065, spots := 0.0, spot := Color.BLACK) -> void:
	var bottom := pl.size() - 1
	var inn := {}       # [плоскость, угол] → точка грани, отступившая от угла
	var ends := {}      # ребро [i, j] → его углы
	var corner := {}    # угол → [точка, плоскости]
	var tint := {}
	for i: int in face:
		var poly: Array = face[i]
		var mid := Vector3.ZERO
		for e: Array in poly:
			mid += e[0]
		mid /= float(poly.size())
		var k := rng.randf_range(1.0 - spread, 1.0 + spread)
		var own := col.lerp(spot, clampf(spots * rng.randf_range(0.1, 1.9), 0.0, 1.0)) if spots > 0.0 else col      # у каждой грани второго цвета по-разному
		tint[i] = Color(own.r * k, own.g * k, own.b * k, moss)
		var ring: Array[Vector3] = []
		for a in poly.size():
			var p: Vector3 = poly[a][0]
			var was: int = poly[posmod(a - 1, poly.size())][1]
			var to: int = poly[a][1]
			var tri := [i, was, to]
			tri.sort()
			var key := "%d %d %d" % tri
			if not corner.has(key):
				corner[key] = [p, tri]
			var q := p.move_toward(mid, minf(bev * 1.5, p.distance_to(mid) * 0.4))
			inn["%d|%s" % [i, key]] = q
			ring.append(q)
			for j: int in [was, to]:
				var ek := Vector2i(mini(i, j), maxi(i, j))
				if not ends.has(ek):
					ends[ek] = {}
				ends[ek][key] = p
		if i != bottom:
			for a in range(1, ring.size() - 1):
				_tri(o, ring[0], ring[a], ring[a + 1], pl[i].normal, pl[i].normal, pl[i].normal, tint[i], tint[i], tint[i], 0, 0, 0)
	# середина скоса: чуть внутрь от прежнего ребра
	var m := {}
	for ek: Vector2i in ends:
		if (ends[ek] as Dictionary).size() != 2 or not tint.has(ek.x) or not tint.has(ek.y) or ek.y == bottom:
			continue
		var ks: Array = (ends[ek] as Dictionary).keys()
		var nn := (pl[ek.x].normal + pl[ek.y].normal).normalized()
		var tc: Color = (tint[ek.x] as Color).lerp(tint[ek.y], 0.5)
		if ks.any(func(key: String) -> bool: return not inn.has("%d|%s" % [ek.x, key]) or not inn.has("%d|%s" % [ek.y, key])):
			continue      # в одной точке сошлось больше трёх граней
		for key: String in ks:
			var a: Vector3 = inn["%d|%s" % [ek.x, key]]
			var b: Vector3 = inn["%d|%s" % [ek.y, key]]
			m["%d %d|%s" % [ek.x, ek.y, key]] = ((a + b) * 0.5).lerp(ends[ek][key], 0.4)
		var sharp := clampf((1.0 - pl[ek.x].normal.dot(pl[ek.y].normal)) * 1.5, 0.35, 1.0)      # тупое ребро почти не светится
		for i: int in [ek.x, ek.y]:
			var p0: Vector3 = inn["%d|%s" % [i, ks[0]]]
			var p1: Vector3 = inn["%d|%s" % [i, ks[1]]]
			var m0: Vector3 = m["%d %d|%s" % [ek.x, ek.y, ks[0]]]
			var m1: Vector3 = m["%d %d|%s" % [ek.x, ek.y, ks[1]]]
			var n := pl[i].normal
			_tri(o, p0, p1, m1, n, n, nn, tint[i], tint[i], tc, 0, 0, sharp)
			_tri(o, p0, m1, m0, n, nn, nn, tint[i], tc, tc, 0, sharp, sharp)
	for key: String in corner:
		var tri: Array = corner[key][1]
		if tri[2] == bottom or tri[0] < 0:
			continue
		var nn := Vector3.ZERO
		var mid := Vector3.ZERO
		for i: int in tri:
			nn += pl[i].normal
		nn = nn.normalized()
		var ok := true
		for e: Array in [[0, 1], [1, 2], [0, 2]]:
			var mk := "%d %d|%s" % [tri[e[0]], tri[e[1]], key]
			ok = ok and m.has(mk)
			mid += m.get(mk, Vector3.ZERO)
		if not ok:
			continue
		mid = (mid / 3.0).lerp(corner[key][0], 0.2)
		for e: Array in [[0, 1], [1, 2], [0, 2]]:
			var mm: Vector3 = m["%d %d|%s" % [tri[e[0]], tri[e[1]], key]]
			var mn2 := (pl[tri[e[0]]].normal + pl[tri[e[1]]].normal).normalized()
			for i: int in [tri[e[0]], tri[e[1]]]:
				_tri(o, inn["%d|%s" % [i, key]], mm, mid, pl[i].normal, mn2, nn, tint[i], tint[i], tint[i], 0, 1, 1)

static func _tri(o: Dictionary, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color, ea: float, eb: float, ec: float) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:      # лицевая сторона — по часовой стрелке
		o["v"].append_array([a, c, b])
		o["n"].append_array([na, nc, nb])
		o["c"].append_array([ca, cc, cb])
		o["e"].append_array([Vector2(ea, 0), Vector2(ec, 0), Vector2(eb, 0)])
	else:
		o["v"].append_array([a, b, c])
		o["n"].append_array([na, nb, nc])
		o["c"].append_array([ca, cb, cc])
		o["e"].append_array([Vector2(ea, 0), Vector2(eb, 0), Vector2(ec, 0)])

## только кубики этих цветов: камень, доски и уголь одной постройки собираются отдельно
static func pick(vg: VoxGrid, vals: Array) -> VoxGrid:
	var o := VoxGrid.new()
	o.s = vg.s
	o.w = vg.w
	o.h = vg.h
	o.below = vg.below
	o.g.resize(vg.g.size())
	for q in vg.fill:
		if int(vg.g[q]) in vals:
			o.g[q] = vg.g[q]
			o.fill.append(q)
	return o

## сложить сетки в одну, у каждой свой материал
static func join(list: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for m: ArrayMesh in list:
		if m != null:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0))
			out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(0))
	return out

## рисованный камень; gem — самородки: блеск и своё свечение
static func mat(gem := false, glow := 0.0) -> ShaderMaterial:
	var key := "%s %s" % [gem, glow]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/anime_rock.gdshader")
		m.set_shader_parameter("gem", 1.0 if gem else 0.0)
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("look", AnimeBody.conf().look)
		_mats[key] = m
	return _mats[key]

## камень, пустой внутри: вход в пещеру
static func hollow_mat() -> ShaderMaterial:
	if not _mats.has("hollow"):
		var m := mat().duplicate() as ShaderMaterial
		m.set_shader_parameter("hollow", true)
		_mats["hollow"] = m
	return _mats["hollow"]

static func relight() -> void:
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("look", AnimeBody.conf().look)
