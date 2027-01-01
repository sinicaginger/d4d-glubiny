extends "res://scripts/dungeon/07f5_dunes.gd"
# ГЛУБИНЫ · НАДМИР · СКАЗОЧНЫЙ РЕЛЬЕФ: просторные поляны, отдельные высокие горы и крупные пологие холмы поверх обычной земли.
# Настройки — config/world.tres → «Сказочный рельеф». Как всё это видно вдали — 07f7_horizon.gd.
# Меняются высоты клеток и карта скал до того, как из них собирается карта высот: дальше дороги, места и пешие пути
# сами ложатся на готовую землю. Озёра и берег остаются на месте, кроме тех, что попали под поляну или гору.
# Своё зерно (не gen_rng): без галочки fable мир ровно прежний.

const PEAK_ROCK := 5.0       # метка в карте скал: здесь уступы высотой peak_ledge, а не как у обычных гор
const FABLE_GRID := 8        # клеток в шаге грубой карты, по которой выбираются места
const FOOT := 0.22           # ширина обхода вокруг подножия горы, в долях её радиуса
const HOME_RING := Vector2(140.0, 235.0)   # гряда холмов вокруг деревни, м

func _fable_on() -> bool:
	return _wdef().fable and not _nature() and try_biome == null and MAP_W >= 192

# число мест на карте в 2 км → на этой карте
func _fable_n(n: int) -> int:
	return int(ceil(float(n) * float(MAP_W * MAP_H) / (1024.0 * 1024.0))) if n > 0 else 0

# rock меняется на месте: возвращаем новую
func _fable_shape(rock: PackedFloat32Array) -> PackedFloat32Array:
	glades = []
	peaks = []
	glade_k = PackedByteArray()
	link_way = {}
	valley = Vector3.ZERO
	if not _fable_on():
		return rock
	_fable_pick(rock)
	var wd := _wdef()
	var sd := hash("fable") + int(surf_loc.get("seed", 1))
	var edge := _fable_noise(sd + 1, 1.0 / 45.0, 3)      # неровный край полян и гор; частоты — на метр
	var roll := _fable_noise(sd + 2, 1.0 / 75.0, 2)      # лёгкие волны на поляне
	var swell := _fable_noise(sd + 3, 1.0 / maxf(wd.big_hills_size, 40.0), 2)
	var ridge := _fable_noise(sd + 4, 1.0 / 70.0, 3)     # рёбра и ложбины на склонах гор
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var fh := floor_h
	var wl := wd.water_level
	var vc := Vector2(village_cell) * CELL
	var gl := glades
	var pk := peaks
	var lv := _glade_y
	var calm := (float(wd.village_radius) + 5.0) * CELL
	# для потоков — всё заранее (см. _par)
	var sea0 := wd.beach_width * _coast_k
	var sea1 := wd.beach_blend * _coast_k
	var big := wd.big_hills
	var ring := wd.home_hills if not _bsn_on() else 0.0
	var wave := wd.glade_roll
	var flat := 1.0 - wd.glade_soft      # с какой доли радиуса поляна переходит в обычную землю
	var led := wd.peak_ledge
	var tall := _peak_h
	var soft := _hill_soft(swell, big, ring) if wd.hill_soft > 0.0 and maxf(big, ring) > 0.0 else PackedFloat32Array()
	var out_h := PackedFloat32Array()
	var out_r := PackedFloat32Array()
	for part: Array in _par(MAP_H, func(y0: int, y1: int) -> Array:
			var h := fh.slice(y0 * MAP_W, y1 * MAP_W)
			var r := rock.slice(y0 * MAP_W, y1 * MAP_W)
			var g := PackedByteArray()
			g.resize(h.size())
			# только те, что задевают эту полосу
			var gs := range(gl.size()).filter(func(j: int) -> bool: return gl[j].y + gl[j].z * 1.4 > y0 and gl[j].y - gl[j].z * 1.4 < y1)
			var ps := range(pk.size()).filter(func(j: int) -> bool: return pk[j].y + pk[j].z * 1.6 > y0 and pk[j].y - pk[j].z * 1.6 < y1)
			var cx := -1
			var cy := y0
			for i in h.size():
				cx += 1
				if cx == MAP_W:
					cx = 0
					cy += 1
				var c := Vector2(float(cx), float(cy))
				var p := c * CELL
				var land := 1.0 if coast_s.is_empty() else smoothstep(0.0, 1.0, (coast_s[y0 * MAP_W + i] - sea0) / sea1)
				if land <= 0.0:
					continue
				var y := h[i]
				var dv := p.distance_to(vc)
				# холмы — только на суше: у воды сходят на нет, и озёра остаются как были
				var dry := smoothstep(0.6, 4.0, y - wl) * land * smoothstep(calm, calm + 60.0, dv)
				if not soft.is_empty():
					y += _hill_soft_at(soft, c) * land * smoothstep(-0.5, 1.5, y - wl) * smoothstep(calm, calm + 60.0, dv)
				elif dry > 0.0:
					var up := _hill_up(swell, p, dv, big, ring)
					y += up * dry
				var wob := edge.get_noise_2d(p.x, p.y)
				for j: int in gs:
					var gd := gl[j]
					var d := c.distance_to(Vector2(gd.x, gd.y)) / gd.z + wob * 0.3
					if d >= 1.0:
						continue
					var k := 1.0 - smoothstep(flat, 1.0, d)
					k *= land * smoothstep(calm, calm + 24.0, dv)
					y = lerpf(y, lv[j] + wave * roll.get_noise_2d(p.x, p.y) * 1.6, k)
					r[i] = 0.0 if k > 0.3 else r[i] * (1.0 - k)
					g[i] = maxi(g[i], int(k * 255.0))
				for j: int in ps:
					var pd := pk[j]
					var d := c.distance_to(Vector2(pd.x, pd.y)) / pd.z + wob * 0.28
					if d >= 1.0 + FOOT:
						continue
					if d > 1.0 - FOOT * 0.3:
						# тропа вокруг подножия: сухо и без скал, поэтому любую гору можно обойти пешком
						var w := smoothstep(1.0 + FOOT, 1.0 + FOOT * 0.6, d) * land
						y = lerpf(y, maxf(y, wl + 2.0), w)
						r[i] *= 1.0 - w
						if d >= 1.0:
							continue
					# от подножия к вершине всё круче; рёбра расходятся от вершины
					var k := 1.0 - maxf(d, 0.0)
					var rid := ridge.get_noise_2d(p.x, p.y)
					var f := pow(k, 1.25) * (1.0 + 0.35 * rid * smoothstep(0.0, 0.35, k)) * land
					var rise := f * tall[j]
					y = lerpf(y, maxf(y, wl + 1.5), smoothstep(0.0, 0.2, k)) + rise
					if rise > led * 0.35:
						r[i] = PEAK_ROCK
				h[i] = y
			return [h, r, g]):
		out_h.append_array(part[0])
		out_r.append_array(part[1])
		glade_k.append_array(part[2])
	floor_h = out_h
	return _valley_shape(out_r)

# насколько холм поднимает землю в точке p (м), dv — до деревни, м
func _hill_up(swell: FastNoiseLite, p: Vector2, dv: float, big: float, ring: float) -> float:
	var up := big * smoothstep(-0.05, 0.55, swell.get_noise_2d(p.x, p.y))
	if dv < HOME_RING.y and dv > HOME_RING.x and ring > 0.0:
		var t := (dv - HOME_RING.x) / (HOME_RING.y - HOME_RING.x)
		var hump := sin(t * PI)
		# в гряде остаются широкие проходы
		up = maxf(up, ring * hump * hump * smoothstep(-0.3, 0.1, swell.get_noise_2d(p.x * 1.6 + 900.0, p.y * 1.6)))
	return up

# те же холмы грубой сеткой (шаг SOFT_STEP клеток), размытой на hill_soft метров: у воды и моря они сходят на нет полого, а не обрывом
const SOFT_STEP := 4
func _hill_soft(swell: FastNoiseLite, big: float, ring: float) -> PackedFloat32Array:
	var wd := _wdef()
	var n := MAP_W / SOFT_STEP + 1
	var vc := Vector2(village_cell) * CELL
	var a := PackedFloat32Array()
	a.resize(n * n)
	for y in n:
		for x in n:
			var i := mini(y * SOFT_STEP, MAP_H - 1) * MAP_W + mini(x * SOFT_STEP, MAP_W - 1)
			var p := Vector2(x, y) * SOFT_STEP * CELL
			a[y * n + x] = _hill_up(swell, p, p.distance_to(vc), big, ring) * smoothstep(0.6, 4.0, floor_h[i] - wd.water_level)
	var r := maxi(1, roundi(wd.hill_soft / (SOFT_STEP * CELL)))
	for turn in 4:            # дважды по строкам и дважды по столбцам
		var b := PackedFloat32Array()
		b.resize(n * n)
		var step := 1 if turn % 2 == 0 else n
		var line := n if turn % 2 == 0 else 1
		for l in n:
			var sum := 0.0
			for k in range(-r, r + 1):
				sum += a[l * line + clampi(k, 0, n - 1) * step]
			for k in n:
				b[l * line + k * step] = sum / (2 * r + 1)
				sum += a[l * line + mini(k + r + 1, n - 1) * step] - a[l * line + maxi(k - r, 0) * step]
		a = b
	return a

func _hill_soft_at(a: PackedFloat32Array, c: Vector2) -> float:
	var n := MAP_W / SOFT_STEP + 1
	var q := c / SOFT_STEP
	var x := int(q.x)
	var y := int(q.y)
	var i := y * n + x
	return lerpf(lerpf(a[i], a[i + 1], q.x - x), lerpf(a[i + n], a[i + n + 1], q.x - x), q.y - y)

# поляна посреди каждого большого места → 07f6c_basins.gd
func _bsn_glades(_look: Callable) -> void:
	pass

func _valley_shape(rock: PackedFloat32Array) -> PackedFloat32Array:
	return rock       # → 07f6b_valley.gd

# место долины у старта: ставит valley → 07f6b_valley.gd
func _valley_pick(_look: Callable) -> void:
	pass

# от подножия новой горы до долины слишком близко?
func _valley_near(_c: Vector2, _r: float) -> bool:
	return false

func _fable_noise(sd: int, freq: float, octaves: int) -> FastNoiseLite:
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.seed = sd
	fn.frequency = freq
	fn.fractal_octaves = octaves
	return fn

# где поляны и горы: по грубой карте выбираются места посуше, поляны — поровнее, горы — там, где уже есть скалы
func _fable_pick(rock: PackedFloat32Array) -> void:
	var wd := _wdef()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("fable places") + int(surf_loc.get("seed", 1))
	var gw := MAP_W / FABLE_GRID
	var fh := floor_h
	var wl := wd.water_level
	# суша, скалы и высота в квадратах грубой карты
	var dry := PackedFloat32Array()
	var stone := PackedFloat32Array()
	var mean := PackedFloat32Array()
	for gy in gw:
		for gx in gw:
			var a := 0.0
			var b := 0.0
			var m := 0.0
			for s in 16:
				var i := (gy * FABLE_GRID + (s / 4) * 2) * MAP_W + gx * FABLE_GRID + (s % 4) * 2
				a += 1.0 if fh[i] > wl + 0.3 else 0.0
				b += minf(rock[i], 2.0) * 0.5
				m += minf(fh[i], 9.0)
			dry.append(a / 16.0)
			stone.append(b / 16.0)
			mean.append(m / 16.0)
	var look := func(c: Vector2, r: float) -> Vector3:   # суша, скалы, средняя высота в круге
		var o := Vector3.ZERO
		var n := 0
		var q := int(ceil(r / FABLE_GRID))
		var at := Vector2i(c / FABLE_GRID)
		for dy in range(-q, q + 1):
			for dx in range(-q, q + 1):
				var x := at.x + dx
				var y := at.y + dy
				if x < 0 or y < 0 or x >= gw or y >= gw or dx * dx + dy * dy > q * q:
					continue
				var i := y * gw + x
				o += Vector3(dry[i], stone[i], maxf(mean[i], wl) * dry[i])
				n += 1
		return Vector3(o.x / n, o.y / n, o.z / maxf(o.x, 0.01))
	var band := (_coast_band() / CELL if _coast_on() else 8.0) + 6.0
	var vc := Vector2(village_cell)
	var spot := func(r: float, near: float, far: float) -> Vector2:
		if far > 0.0:
			return vc + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(near, far)
		return Vector2(rng.randf_range(band + r, MAP_W - band - r), rng.randf_range(band + r, MAP_H - band - r))
	var fits := func(c: Vector2, r: float) -> bool:
		return c.x > band + r and c.y > band + r and c.x < MAP_W - band - r and c.y < MAP_H - band - r
	_glade_y = PackedFloat32Array()
	_peak_h = PackedFloat32Array()
	var clear := (float(wd.village_radius) + 14.0)
	_valley_pick(look)
	if _bsn_on():
		_bsn_glades(look)
	elif valley.z <= 0.0 and wd.start_field_r > 0.0 and hill_r <= 0.0:
		_start_field(look, fits)
	var want := _fable_n(wd.glades) if not _bsn_on() else 0
	for n in want:
		var home := n < mini(3, want)   # первые — недалеко от деревни: просторно с самого начала
		var best := Vector3.ZERO
		var bs := -INF
		var by := 0.0
		for t in 60:
			var r := wd.glade_size / CELL * rng.randf_range(0.7, 1.25)
			var c: Vector2 = spot.call(r, clear + r, 170.0) if home else spot.call(r, 0.0, 0.0)
			if not fits.call(c, r) or c.distance_to(vc) < clear + r:
				continue
			if glades.any(func(g: Vector3) -> bool: return c.distance_to(Vector2(g.x, g.y)) < (g.z + r) * 1.15):
				continue
			var l: Vector3 = look.call(c, r)
			var s := l.x * 2.0 - l.y + rng.randf() * 0.2
			if s > bs:
				bs = s
				best = Vector3(c.x, c.y, r)
				by = l.z
		if bs > -INF:
			glades.append(best)
			_glade_y.append(maxf(by, wl + 2.4))
	var hr := maxf(wd.peak_home, 60.0) / CELL
	for n in _fable_n(wd.peaks):
		var best := Vector3.ZERO
		var bs := -INF
		var bh := 0.0
		for t in 80:
			var k := rng.randf_range(0.7, 1.15)
			var r := wd.peak_size / CELL * k
			var near := n < 4   # первые горы видны от деревни
			var c: Vector2 = spot.call(r, hr + r, hr + r + 110.0) if near else spot.call(r, 0.0, 0.0)
			if not fits.call(c, r) or c.distance_to(vc) < hr + r or _valley_near(c, r):
				continue
			if glades.any(func(g: Vector3) -> bool: return c.distance_to(Vector2(g.x, g.y)) < g.z + r * 1.05):
				continue
			if peaks.any(func(g: Vector3) -> bool: return c.distance_to(Vector2(g.x, g.y)) < (g.z + r) * 1.1):
				continue
			var l: Vector3 = look.call(c, r)
			var s := l.x * 1.5 + l.y + rng.randf() * 0.3
			if near:   # и стоят с разных сторон
				for g: Vector3 in peaks:
					s -= maxf(0.0, (Vector2(g.x, g.y) - vc).normalized().dot((c - vc).normalized())) * 1.2
			if s > bs:
				bs = s
				best = Vector3(c.x, c.y, r)
				bh = wd.peak_height * lerpf(k, rng.randf_range(0.8, 1.15), 0.4)
		if bs > -INF:
			peaks.append(best)
			_peak_h.append(bh)

# большое поле у старта: всегда первое в glades. Деревня — у самого его края, поэтому место старта (wild_start_dist
# от деревни) оказывается на поле, а простор — впереди. Свои броски: остальные поляны выбираются как без него
func _start_field(look: Callable, fits: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("start field place") + int(surf_loc.get("seed", 1))
	var r := minf(_wdef().start_field_r / CELL, float(MAP_W) * 0.17)
	var best := Vector3.ZERO
	var bs := -INF
	var by := 0.0
	for t in 48:
		var c := Vector2(village_cell) + Vector2.from_angle(rng.randf() * TAU) * (r * 0.8 + 10.0)
		if not fits.call(c, r):
			continue
		var l: Vector3 = look.call(c, r)
		var s := l.x * 2.0 - l.y + rng.randf() * 0.2
		if s > bs:
			bs = s
			best = Vector3(c.x, c.y, r)
			by = l.z
	if bs > -INF:
		glades.append(best)
		_glade_y.append(maxf(by, _wdef().water_level + 2.4))

# стоит ли здесь высокая гора; more — на столько клеток шире подножия
func _on_peak(c: Vector2, more := 0.0) -> bool:
	return peaks.any(func(p: Vector3) -> bool: return c.distance_squared_to(Vector2(p.x, p.y)) < (p.z + more) * (p.z + more))

# сколько здесь поляны, 0..1
func _meadow_at(c: Vector2i) -> float:
	return float(glade_k[_idx(c.x, c.y)]) / 255.0 if glade_k.size() == MAP_W * MAP_H else 0.0

# деревья: на поляне — редкие одиночки, под снегом на вершинах — ни одного
func _fable_bare(c: Vector2i) -> bool:
	if peaks.is_empty() and glades.is_empty():
		return false
	var wd := _wdef()
	if wd.peak_snow > 0.0 and _fh(c) > maxf(wd.peak_snow, float(call("_valley_over")) + 25.0) - 4.0:
		return true
	var k := _meadow_at(c)
	return k > 0.0 and float(absi(hash(c)) % 1000) * 0.001 < k * (1.0 - wd.glade_trees)

# ───── ПЕРЕШЕЙКИ ─────
# Чтобы до любых больших земель можно было дойти посуху: если озёра и скалы отрезали кусок суши, в самом узком месте
# насыпается пологая дорожка. Зовётся, когда карта высот уже готова.

const LINK_STEP := 1.4      # круче этого между соседними клетками пешком не пройти, м
const LINK_MIN := 150      # островки меньше стольких клеток пусть остаются островками
const LINK_TAIL := 9        # на столько клеток дорожка заходит на готовую землю
const LINK_WIDE := 6.5     # половина ширины насыпи вместе с откосами, м
const LINK_COST := 9        # во столько раз насыпь «дороже» готовой земли: насыпать как можно меньше

func _fable_link() -> void:
	link_way = {}
	if not _fable_on():
		return
	# новая насыпь может перебить соседнюю, поэтому проверяем ещё раз. Среди высоких гряд кусков больше — и проходов больше
	for t in 24 if _bsn_on() else 3:
		var made := _link_pass()
		if made == 0:
			break

# «Дикая земля»: шоссе, которое прорезало гряды, нет, а площади деревень и тропы могли перебить насыпь — проверить ещё раз, после дорог
func _fable_relink() -> void:
	if not _fable_on():
		return
	var was := link_way
	link_way = {}
	for t in 8:
		if _link_pass() == 0:
			break
	var r := int(ceilf(LINK_WIDE / CELL))
	var seen := {}
	for c: Vector2i in link_way:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if not seen.has(q) and _inb(q.x, q.y):
					seen[q] = true
					var m := _cc(q)
					floor_h[_idx(q.x, q.y)] = _surf_raw(m.x, m.z)
	link_way.merge(was)
	_neck_mark()

# Деревья и камни не должны закрыть единственный пеший выход: просторные куски суши (до стены, обрыва или воды больше NECK клеток)
# соединяются через узкие места тропинками в три клетки, где ничего не растёт
const NECK := 3
func _neck_mark() -> void:
	var wl := _wdef().water_level
	var free := _join_b(_par(MAP_H, func(y0: int, y1: int) -> PackedByteArray:
		var o := PackedByteArray()
		o.resize((y1 - y0) * MAP_W)
		for y in range(maxi(1, y0), mini(MAP_H - 1, y1)):
			for x in range(1, MAP_W - 1):
				var i := y * MAP_W + x
				var h := floor_h[i]
				if h > wl + 0.1 and h - minf(minf(floor_h[i - 1], floor_h[i + 1]), minf(floor_h[i - MAP_W], floor_h[i + MAP_W])) < LINK_STEP:
					o[(y - y0) * MAP_W + x] = 1
		return o))
	var wide := free
	for t in NECK:   # каждый раз край отступает на клетку
		var w := wide
		wide = _join_b(_par(MAP_H, func(y0: int, y1: int) -> PackedByteArray:
			var o := PackedByteArray()
			o.resize((y1 - y0) * MAP_W)
			for y in range(maxi(1, y0), mini(MAP_H - 1, y1)):
				for x in range(1, MAP_W - 1):
					var i := y * MAP_W + x
					if w[i] + w[i - 1] + w[i + 1] + w[i - MAP_W] + w[i + MAP_W] == 5:
						o[(y - y0) * MAP_W + x] = 1
			return o))
	Loading.tick()
	# просторные куски
	var label := PackedInt32Array()
	label.resize(wide.size())
	var best := PackedInt32Array()
	var id := 0
	for i0 in wide.size():
		if wide[i0] == 0 or label[i0] != 0:
			continue
		id += 1
		label[i0] = id
		var st := PackedInt32Array([i0])
		var head := 0
		while head < st.size():
			var i := st[head]
			head += 1
			for nb: int in [i - 1, i + 1, i - MAP_W, i + MAP_W]:
				if wide[nb] == 1 and label[nb] == 0:
					label[nb] = id
					st.append(nb)
		if st.size() > best.size():
			best = st
	Loading.tick()
	# от самого большого — по всей проходимой земле; впервые попали в другой кусок — дорожка назад остаётся свободной
	var from := PackedInt32Array()
	from.resize(wide.size())
	from.fill(-1)
	var met := {0: true}
	for i in best:
		from[i] = i
		met[label[i]] = true
	var line := best
	var at := 0
	while at < line.size():
		var i := line[at]
		at += 1
		if not met.has(label[i]):
			met[label[i]] = true
			var z := i
			while from[z] != z:
				if wide[z] == 0:
					for s in 9:
						link_way[Vector2i(z % MAP_W + s % 3 - 1, z / MAP_W + s / 3 - 1)] = true
				z = from[z]
		for nb: int in [i - 1, i + 1, i - MAP_W, i + MAP_W]:
			if free[nb] == 1 and from[nb] < 0:
				from[nb] = i
				line.append(nb)

# один проход; сколько кусков суши присоединил
func _link_pass() -> int:
	var n := MAP_W * MAP_H
	var wl := _wdef().water_level
	var k := surf_hn / MAP_W
	var k2 := k / 2
	var hs := _join_f(_par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		for y in range(y0, y1):
			for x in MAP_W:
				o.append(surf_hm[(y * k + k2) * surf_hn + x * k + k2])   # = _surf_raw середины клетки
		return o))
	# 0 — не пройти, 1 — сухо и полого
	var free := _join_b(_par(MAP_H, func(y0: int, y1: int) -> PackedByteArray:
		var o := PackedByteArray()
		o.resize((y1 - y0) * MAP_W)
		for y in range(maxi(1, y0), mini(MAP_H - 1, y1)):
			for x in range(1, MAP_W - 1):
				var i := y * MAP_W + x
				var h := hs[i]
				if h > wl + 0.1 and h - minf(minf(hs[i - 1], hs[i + 1]), minf(hs[i - MAP_W], hs[i + MAP_W])) < LINK_STEP:
					o[(y - y0) * MAP_W + x] = 1
		return o))
	# проход у́же трёх клеток не в счёт: его закроет первое же дерево
	var wide := free
	free = _join_b(_par(MAP_H, func(y0: int, y1: int) -> PackedByteArray:
		var o := PackedByteArray()
		o.resize((y1 - y0) * MAP_W)
		for y in range(maxi(2, y0), mini(MAP_H - 2, y1)):
			for x in range(2, MAP_W - 2):
				var i := y * MAP_W + x
				if wide[i] + wide[i - 1] + wide[i + 1] + wide[i - MAP_W] + wide[i + MAP_W] == 5:
					o[(y - y0) * MAP_W + x] = 1
		return o))
	var label := PackedInt32Array()
	label.resize(n)
	var parts: Array = [PackedInt32Array()]   # номер → клетки; 0 — ничьи
	for i0 in n:
		if i0 & 65535 == 0:
			Loading.tick()
		if free[i0] == 0 or label[i0] != 0:
			continue
		var id := parts.size()
		var st := PackedInt32Array([i0])
		label[i0] = id
		var head := 0
		while head < st.size():
			var i := st[head]
			head += 1
			for nb: int in [i - 1, i + 1, i - MAP_W, i + MAP_W]:   # крайние клетки всегда закрыты, за карту не выйти
				if free[nb] == 1 and label[nb] == 0:
					label[nb] = id
					st.append(nb)
		parts.append(st)
	# на плато пологой насыпи не бывает: его кусков здесь нет, а стены непроходимы
	var plat := get("plat_b") as PackedByteArray
	var order := range(1, parts.size()).filter(func(id: int) -> bool: return plat.is_empty() or plat[parts[id][0]] == 0)
	order.sort_custom(func(a: int, b: int) -> bool: return (parts[a] as PackedInt32Array).size() > (parts[b] as PackedInt32Array).size())
	if order.is_empty():
		return 0
	var made := 0
	var joined := {order[0]: true}
	var home := label[_idx(village_cell.x, village_cell.y)]
	for id: int in order:
		var cells: PackedInt32Array = parts[id]
		if joined.has(id) or (cells.size() < LINK_MIN and id != home):
			continue
		Loading.tick()
		var path := _link_path(cells, label, free, joined)
		joined[id] = true   # не вышло — больше к нему не возвращаемся
		if path.is_empty():
			continue
		_link_fill(path)
		made += 1
	return made

# кратчайшая насыпь от куска суши до уже связанных: очередь по корзинам цены
func _link_path(cells: PackedInt32Array, label: PackedInt32Array, free: PackedByteArray, joined: Dictionary) -> PackedVector2Array:
	var plat := get("plat_b") as PackedByteArray
	var far := 1 << 30
	var cost := PackedInt32Array()
	cost.resize(MAP_W * MAP_H)
	cost.fill(far)
	var from := PackedInt32Array()
	from.resize(cost.size())
	from.fill(-1)
	var buckets: Array = [[]]
	for i in cells:
		if free[i - 1] + free[i + 1] + free[i - MAP_W] + free[i + MAP_W] < 4:   # только края куска
			cost[i] = 0
			(buckets[0] as Array).append(i)
	var end := -1
	var b := 0
	while b < buckets.size() and b < 1500 and end < 0:
		var q: Array = buckets[b]
		var at := 0
		while at < q.size():
			var i: int = q[at]
			at += 1
			if cost[i] < b:
				continue
			if joined.has(label[i]):
				end = i
				break
			var x := i % MAP_W
			var y := i / MAP_W
			for nb: int in [i - 1, i + 1, i - MAP_W, i + MAP_W]:
				var nx := nb % MAP_W
				var ny := nb / MAP_W
				if nx < 3 or ny < 3 or nx > MAP_W - 4 or ny > MAP_H - 4 or (not coast_s.is_empty() and coast_s[nb] < 4.0):
					continue
				if not plat.is_empty() and plat[nb] > 0:
					continue
				var c := b + (1 if free[nb] == 1 else LINK_COST)
				if c < cost[nb]:
					cost[nb] = c
					from[nb] = i
					while buckets.size() <= c:
						buckets.append([])
					if c == b:
						q.append(nb)
					else:
						(buckets[c] as Array).append(nb)
		b += 1
	if end < 0:
		return PackedVector2Array()
	var line: Array[int] = []
	while end >= 0:
		line.append(end)
		end = from[end]
	# с обоих концов дорожка заходит на готовую землю: там она плавно сравняется с ней по высоте
	var a := _link_tail(line[0], line[-1], free)
	a.reverse()
	a.append_array(line)
	a.append_array(_link_tail(line[-1], line[0], free))
	var out := PackedVector2Array()
	for i in a:
		out.append(Vector2(i % MAP_W, i / MAP_W) * CELL + Vector2(CELL, CELL) * 0.5)
	return out

# ещё несколько клеток по ровной земле от at, всё дальше от other
func _link_tail(at: int, other: int, free: PackedByteArray) -> Array[int]:
	var out: Array[int] = []
	var o := Vector2(other % MAP_W, other / MAP_W)
	for s in LINK_TAIL:
		var best := -1
		var bd := -1.0
		for nb: int in [at - 1, at + 1, at - MAP_W, at + MAP_W]:
			var d := Vector2(nb % MAP_W, nb / MAP_W).distance_to(o)
			if free[nb] == 1 and d > bd and not out.has(nb):
				bd = d
				best = nb
		if best < 0 or bd < Vector2(at % MAP_W, at / MAP_W).distance_to(o) - 0.01:
			break
		out.append(best)
		at = best
	return out

# дорожка по точкам path: сухая и не круче 0.35 м на метр, края плавно сходят в землю
func _link_fill(path: PackedVector2Array) -> void:
	var pts := path.duplicate()
	for it in 4:
		for i in range(1, pts.size() - 1):
			pts[i] = pts[i] * 0.5 + (pts[i - 1] + pts[i + 1]) * 0.25
	var hs := PackedFloat32Array()
	var low := _wdef().water_level + 0.9
	for p in pts:
		for s in 9:   # здесь не вырастут деревья и не лягут камни
			link_way[Vector2i((p / CELL).floor()) + Vector2i(s % 3 - 1, s / 3 - 1)] = true
		hs.append(maxf(_surf_raw(p.x, p.y), low))
	var lo := hs.duplicate()
	var hi := hs.duplicate()
	for i in range(1, pts.size()):
		var d := 0.35 * pts[i].distance_to(pts[i - 1])
		lo[i] = minf(lo[i], lo[i - 1] + d)
		hi[i] = maxf(hi[i], hi[i - 1] - d)
	for i in range(pts.size() - 2, -1, -1):
		var d := 0.35 * pts[i].distance_to(pts[i + 1])
		lo[i] = minf(lo[i], lo[i + 1] + d)
		hi[i] = maxf(hi[i], hi[i + 1] - d)
	var best := {}   # точка карты высот → [расстояние, высота]
	for i in pts.size():
		var h := (lo[i] + hi[i]) * 0.5
		var cx := int(pts[i].x / HM_RES)
		var cy := int(pts[i].y / HM_RES)
		var r := int(LINK_WIDE / HM_RES)
		for y in range(maxi(0, cy - r), mini(surf_hn, cy + r + 1)):
			for x in range(maxi(0, cx - r), mini(surf_hn, cx + r + 1)):
				var d := Vector2(x, y).distance_to(pts[i] / HM_RES) * HM_RES
				if d > LINK_WIDE:
					continue
				var w := 1.0 / (0.2 + d * d)   # между точками — плавно
				var o: Vector3 = best.get(y * surf_hn + x, Vector3(INF, 0, 0))
				best[y * surf_hn + x] = Vector3(minf(o.x, d), o.y + h * w, o.z + w)
	for q: int in best:
		var o: Vector3 = best[q]
		surf_hm[q] = lerpf(o.y / o.z, surf_hm[q], smoothstep(LINK_WIDE * 0.55, LINK_WIDE, o.x))
