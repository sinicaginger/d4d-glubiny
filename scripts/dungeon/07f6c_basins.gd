extends "res://scripts/dungeon/07f6b_valley.gd"
# ГЛУБИНЫ · НАДМИР · БОЛЬШИЕ МЕСТА ЗА ВОЗВЫШЕННОСТЯМИ: мир поделен на большие места, у каждого свой биом, между ними — гряды.
# С поляны видно только её саму и склоны вокруг; взобрался на гребень — открылось следующее место.
# Настройки — config/world.tres → «Большие места за возвышенностями» (basin…). Записываются в мир, когда он создаётся (Game.LAND),
# поэтому в старых мирах всё прежнее. Своё зерно, не gen_rng.

var bsn_sites: Array = []   # места: [середина (клетка, Vector2), номер биома в _surf_biomes(), насколько выше дома, м]. Нулевое — дом
var plat_b := PackedByteArray()   # большие земли на плато: 0 — внизу, 1 — стена и земля вплотную к ней, 2 — наверху, 3 — площадка на полпути. Пусто — плато в мире нет
var _plat_e := PackedFloat32Array()   # клеток до середины стены: минус — внизу, плюс — наверху. Нужна, только пока строится земля
var _plat_n: Array[FastNoiseLite] = []
const PLAT_ROCK := 9.0      # метка в карте скал: здесь стена плато, обычных уступов нет
const PLAT_EDGE := 11.0     # половина ширины полосы, внутри которой проходят стены, клеток
const LAND_ORDER := ["meadow", "desert", "amber", "mire", "wilds", "snow", "wastes"]   # какая земля ближе к дому: чем дальше, тем труднее
const BSN_STEP := 4         # клеток в шаге грубой карты: гряды плавные, точнее не нужно

func _bsn_on() -> bool:
	return _wdef().basins and not _nature() and try_biome == null and MAP_W >= 192

# в маленьком мире всё ближе и ниже
func _bsn_k() -> float:
	return clampf(float(MAP_W) / 1024.0, 0.5, 1.0)

# где середины мест и какой там биом
func _bsn_prep() -> void:
	var wd := _wdef()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("basins") + int(surf_loc.get("seed", 1))
	var s := wd.basin_size * _bsn_k() / CELL
	# дом: деревня у края стартовой поляны, сама поляна — в середине места, со стороны, где до края мира дальше
	var vc := Vector2(village_cell)
	var home := vc
	var best := -INF
	for t in 12:
		var c := vc + Vector2.from_angle(TAU * (float(t) + rng.randf()) / 12.0) * (_bsn_field_r() * 0.8 + 10.0)
		var sc := minf(minf(c.x, c.y), minf(MAP_W - c.x, MAP_H - c.y)) / float(MAP_W) + rng.randf() * 0.1
		if sc > best:
			best = sc
			home = c.round()
	plat_b = PackedByteArray()
	bsn_sites = [[home, 0, 0.0]]
	var band := _coast_band() / CELL if _coast_on() else 0.0
	var far := int(ceil(float(MAP_W) / s)) + 1
	for gy in range(-far, far + 1):
		for gx in range(-far, far + 1):
			var j := Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))
			var up := rng.randf()
			if gx == 0 and gy == 0:
				continue
			var c := home + Vector2(float(gx) + (0.5 if gy & 1 else 0.0) + j.x, float(gy) * 0.87 + j.y) * s
			if minf(minf(c.x, c.y), minf(MAP_W - c.x, MAP_H - c.y)) > band * 0.6:
				bsn_sites.append([c.round(), 0, up * wd.basin_levels])
	bsn_sites.sort_custom(func(a: Array, b: Array) -> bool: return home.distance_squared_to(a[0]) < home.distance_squared_to(b[0]))
	if wd.big_lands:
		_land_split(rng)
		return
	# биомы: от дома наружу. Соседи разные, чаще — те, что ещё не встречались; жара и мороз рядом не лежат
	var bs := _surf_biomes()
	var kinds: Array = _sb_patch.duplicate()
	if kinds.is_empty():
		return
	var used := {}
	for i in range(1, bsn_sites.size()):
		var c: Vector2 = bsn_sites[i][0]
		var top: SurfaceBiomeDef = null
		var ts := -INF
		for b: SurfaceBiomeDef in kinds:
			var sc := rng.randf() * 0.8 - float(used.get(b, 0))
			var from := minf(float(wd.biome_start.get(b.id, 0.0)) / CELL, _land_radius() * 0.6)
			if c.distance_to(vc) - s * 0.35 < from:
				sc -= 100.0
			for q in i:
				if c.distance_to(bsn_sites[q][0]) < s * 1.45:
					var o: SurfaceBiomeDef = bs[bsn_sites[q][1]]
					if o == b:
						sc -= 20.0
					elif o.climate * b.climate < 0.0:
						sc -= 6.0
			if sc > ts:
				ts = sc
				top = b
		used[top] = int(used.get(top, 0)) + 1
		bsn_sites[i][1] = bs.find(top)

# БОЛЬШИЕ ЗЕМЛИ: соседние места складываются в столько земель, сколько биомов, примерно поровну. Четвёртым в bsn_sites — номер земли,
# пятым — 1, если она на плато. Земля старта — нулевая
func _land_split(rng: RandomNumberGenerator) -> void:
	var wd := _wdef()
	var bs := _surf_biomes()
	var s := wd.basin_size * _bsn_k() / CELL * 1.45
	var n := bsn_sites.size()
	var kinds: Array = _sb_patch.duplicate()
	kinds.sort_custom(func(a: SurfaceBiomeDef, b: SurfaceBiomeDef) -> bool: return posmod(LAND_ORDER.find(a.id), 99) < posmod(LAND_ORDER.find(b.id), 99))
	# биом деревни не отмечен — вокруг неё лежит первый спокойный из отмеченных, и это одна земля с деревней
	var base: SurfaceBiomeDef = bs[0]
	if not wd.biomes_on.has(base.id):
		for b: SurfaceBiomeDef in kinds:
			if absf(b.climate) < 0.3 and not _land_high(b):
				base = b
				break
	kinds.erase(base)
	# ближе к дому — земли внизу, плато — после них
	var low := kinds.filter(func(b: SurfaceBiomeDef) -> bool: return not _land_high(b))
	kinds = low + kinds.filter(func(b: SurfaceBiomeDef) -> bool: return _land_high(b))
	var m := mini(kinds.size() + 1, n)
	var by: Array = []       # место → его соседи
	for i in n:
		by.append(range(n).filter(func(j: int) -> bool: return j != i and (bsn_sites[i][0] as Vector2).distance_to(bsn_sites[j][0]) < s))
	# несколько раскладов, берётся тот, где земли круглее: у каждой должна быть глубина
	var best := PackedInt32Array()
	var bs_s := INF
	for t in 80:
		var own := PackedInt32Array()
		own.resize(n)
		own.fill(-1)
		var mid: Array[Vector2] = []
		var num := PackedInt32Array()
		for k in m:
			var i := 0
			if k > 0:
				var far := -1.0
				for q in 4:       # из нескольких случайных — самое далёкое от уже выбранных
					var j := rng.randi_range(1, n - 1)
					var d := INF
					for o in mid:
						d = minf(d, o.distance_to(bsn_sites[j][0]))
					if own[j] < 0 and d > far:
						far = d
						i = j
				if i == 0:
					i = range(1, n).filter(func(j: int) -> bool: return own[j] < 0)[0]
			own[i] = k
			mid.append(bsn_sites[i][0])
			num.append(1)
		var stuck := {}
		while stuck.size() < m:
			var k := -1
			for j in m:
				if not stuck.has(j) and (k < 0 or num[j] < num[k]):
					k = j
			var at := -1
			var ad := INF
			for i in n:
				if own[i] < 0 and by[i].any(func(j: int) -> bool: return own[j] == k):
					var d := mid[k].distance_to(bsn_sites[i][0])
					if d < ad:
						ad = d
						at = i
			if at < 0:
				stuck[k] = true
				continue
			own[at] = k
			mid[k] = (mid[k] * num[k] + (bsn_sites[at][0] as Vector2)) / float(num[k] + 1)
			num[k] += 1
		var sum := 0.0
		for i in n:
			sum += mid[maxi(own[i], 0)].distance_squared_to(bsn_sites[i][0])
		for k in m:
			sum += absf(float(num[k]) - float(n) / m) * s * s
		for j: int in by[0]:      # вокруг деревни — своя земля, до чужой не рукой подать
			if own[j] != 0:
				sum += s * s * 2.0
		if sum < bs_s:
			bs_s = sum
			best = own
	# чем длиннее граница с домом, тем раньше очередь: первая земля должна начинаться прямо за лугами
	var touch := PackedInt32Array()
	touch.resize(m)
	for i in n:
		best[i] = maxi(best[i], 0)
		if best[i] == 0:
			for j: int in by[i]:
				touch[maxi(best[j], 0)] += 1
	var order := range(1, m)
	order.sort_custom(func(a: int, b: int) -> bool: return touch[a] > touch[b] or touch[a] == touch[b] and a < b)
	for i in n:
		var b: SurfaceBiomeDef = base if best[i] == 0 else kinds[order.find(best[i])]
		bsn_sites[i][1] = 0 if i == 0 else bs.find(b)
		bsn_sites[i].append_array([best[i], 1 if best[i] > 0 and _land_high(b) else 0])

func _land_high(b: SurfaceBiomeDef) -> bool:
	return _wdef().plateaus and _wdef().plateau_biomes.has(b.id)

## стоит ли клетка на высоком плато или на его стене
func _on_plateau(c: Vector2i) -> bool:
	return plat_b.size() == MAP_W * MAP_H and _inb(c.x, c.y) and plat_b[_idx(c.x, c.y)] > 0

## в большом мире деревня не в самой середине: иначе остальные земли лежали бы узким кольцом вокруг неё
func _land_home() -> Vector2:
	var wd := _wdef()
	if not wd.big_lands or not _bsn_on():
		return wd.home_pos
	var a := float(absi(hash([int(surf_loc.get("seed", 1)), "big lands"])) % 1000) * 0.001 * TAU
	return wd.home_pos + Vector2.from_angle(a) * 0.17

func _bsn_field_r() -> float:
	var wd := _wdef()
	var r := wd.start_field_r if wd.start_field_r > 0.0 else wd.glade_size
	return minf(r / CELL, wd.basin_size * _bsn_k() / CELL * 0.3)

# границы не по линейке: точка чуть сдвигается шумом
func _bsn_warp() -> FastNoiseLite:
	var s := _wdef().basin_size * _bsn_k() / CELL
	return _fable_noise(hash("basin edge") + int(surf_loc.get("seed", 1)), 1.0 / (s * 0.7), 2)

func _bsn_paint() -> void:
	_bsn_prep()
	var wn := _bsn_warp()
	var amp := _wdef().basin_size * _bsn_k() / CELL * 0.22
	var px := PackedFloat32Array()
	var py := PackedFloat32Array()
	var bi := PackedByteArray()
	for s: Array in bsn_sites:
		px.append(s[0].x)
		py.append(s[0].y)
		bi.append(s[1])
	var near := _wdef().basin_size * _bsn_k() / CELL * 1.6
	surf_bmap = _join_b(_par(MAP_H, func(y0: int, y1: int) -> PackedByteArray:
		var o := PackedByteArray()
		o.resize((y1 - y0) * MAP_W)
		var i := 0
		var js := PackedInt32Array()
		for y in range(y0, y1):
			for x in MAP_W:
				if x & 31 == 0:   # только места, что рядом с этим отрезком
					js = PackedInt32Array()
					for j in px.size():
						if absf(px[j] - x) < near + 32.0 and absf(py[j] - y) < near:
							js.append(j)
				var wx := x + wn.get_noise_2d(x, y) * amp
				var wy := y + wn.get_noise_2d(x + 5000.0, y) * amp
				var b := INF
				for j in js:
					var dx := wx - px[j]
					var dy := wy - py[j]
					var d := dx * dx + dy * dy
					if d < b:
						b = d
						o[i] = bi[j]
				i += 1
		return o))

# стартовая поляна — всегда первая, дальше по поляне в середине каждого места, от дома наружу
func _bsn_glades(look: Callable) -> void:
	var wd := _wdef()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("basin glades") + int(surf_loc.get("seed", 1))
	var most := wd.basin_size * _bsn_k() / CELL * 0.32
	var n := _fable_n(wd.glades)
	var band := (_coast_band() / CELL if _coast_on() else 8.0) + 6.0
	for i in bsn_sites.size():
		var r := _bsn_field_r() if i == 0 else minf(wd.glade_size / CELL * rng.randf_range(0.7, 1.25), most)
		var c: Vector2 = bsn_sites[i][0]
		if i > n or c.x < band + r or c.y < band + r or c.x > MAP_W - band - r or c.y > MAP_H - band - r:
			continue
		glades.append(Vector3(c.x, c.y, r))
		_glade_y.append(maxf((look.call(c, r) as Vector3).z, wd.water_level + 2.4))

# гряды и разная высота мест — поверх всего, что уже есть
func _valley_shape(rock: PackedFloat32Array) -> PackedFloat32Array:
	rock = super(rock)
	if not _bsn_on():
		return rock
	var wd := _wdef()
	var kk := _bsn_k()
	var lands := wd.big_lands and bsn_sites.size() > 0 and (bsn_sites[0] as Array).size() > 4
	var s := wd.basin_size * kk / CELL
	var amp := s * 0.22
	var wide := minf(wd.basin_wide * kk / CELL, s * 0.42)
	var high := wd.basin_ridge * lerpf(kk, 1.0, 0.4)
	var vary := wd.basin_vary
	var sd := hash("basin hills") + int(surf_loc.get("seed", 1))
	var wn := _bsn_warp()
	var hn := _fable_noise(sd, 1.0 / (s * 0.38), 2)          # вершины и перевалы вдоль гребня
	var rib := _fable_noise(sd + 1, 1.0 / (s * 0.16), 3)     # рёбра и ложбины на склонах
	var stone := _fable_noise(sd + 2, 1.0 / (s * 0.22), 2)
	var px := PackedFloat32Array()
	var py := PackedFloat32Array()
	var lv := PackedFloat32Array()
	var la := PackedInt32Array()      # чья земля и на плато ли она
	var hi := PackedByteArray()
	for t: Array in bsn_sites:
		px.append(t[0].x)
		py.append(t[0].y)
		lv.append(t[2])
		la.append(t[3] if lands else px.size())
		hi.append(t[4] if lands else 0)
	var plat := lands and hi.has(1)
	var inner := wd.land_inner
	var soft := wide * 0.3
	var gw := MAP_W / BSN_STEP
	var gh := MAP_H / BSN_STEP
	# грубая карта: сколько прибавить, м, и насколько здесь гряда (0…1), отдельно — перевал ли (0…1)
	var parts := _par(gh, func(y0: int, y1: int) -> Array:
		var up := PackedFloat32Array()
		var ro := PackedFloat32Array()
		var pl := PackedFloat32Array()
		for gy in range(y0, y1):
			for gx in gw:
				var x := (float(gx) + 0.5) * BSN_STEP
				var y := (float(gy) + 0.5) * BSN_STEP
				var wx := x + wn.get_noise_2d(x, y) * amp
				var wy := y + wn.get_noise_2d(x + 5000.0, y) * amp
				var d1 := INF
				var d2 := INF
				var j1 := 0
				var ds := PackedFloat32Array()
				for j in px.size():
					var dx := wx - px[j]
					var dy := wy - py[j]
					var d := sqrt(dx * dx + dy * dy)
					ds.append(d)
					if d < d1:
						d2 = d1
						d1 = d
						j1 = j
					elif d < d2:
						d2 = d
				# высота места: рядом с границей — среднее между соседями
				var sum := 0.0
				var w := 0.0
				for j in ds.size():
					var e := (ds[j] - d1) / soft
					if e < 8.0:
						var q := exp(-e)
						sum += q * lv[j]
						w += q
				var k := clampf(1.0 - (d2 - d1) * 0.5 / wide, 0.0, 1.0) if d2 < INF else 0.0
				k = k * k * (3.0 - 2.0 * k)
				var wall := 1.0       # высокая гряда — только между разными землями; у подножия плато и на его краю её нет
				if lands:
					var df := INF     # до ближайшего места чужой земли, до ближайшего внизу и на плато
					var dl := INF
					var dh := INF
					for j in ds.size():
						if la[j] != la[j1]:
							df = minf(df, ds[j])
						if hi[j] == 1:
							dh = minf(dh, ds[j])
						else:
							dl = minf(dl, ds[j])
					var kf := smoothstep(0.0, 1.0, clampf(1.0 - (df - d1) * 0.5 / wide, 0.0, 1.0)) if df < INF else 0.0
					k = maxf(k * inner, kf)
					wall = clampf(kf * 1.6, 0.0, 1.0)
					if plat:
						var sd2 := clampf((dl - dh) * 0.5, -60.0, 60.0) + rib.get_noise_2d(x + 900.0, y) * 7.0   # мысы и заливы стены
						pl.append(sd2)
						k *= smoothstep(14.0, 40.0, absf(sd2))
						wall *= smoothstep(14.0, 40.0, absf(sd2))
				var f := clampf(0.5 + hn.get_noise_2d(x, y) * 1.3, 0.0, 1.0)
				var h := high * k * (1.0 + vary * (f * 1.15 - 0.75)) * (1.0 + 0.35 * rib.get_noise_2d(x, y) * (0.3 + 0.7 * f))
				up.append(sum / w + maxf(h, 0.0))
				ro.append(smoothstep(0.3, 0.55, k) * smoothstep(0.36, 0.5, f) * clampf(0.5 + stone.get_noise_2d(x, y) * 1.4, 0.0, 1.0) * wall - (2.0 if f < 0.34 and k > 0.05 else 0.0))
		return [up, ro, pl], 4)
	var g_up := PackedFloat32Array()
	var g_ro := PackedFloat32Array()
	var g_pl := PackedFloat32Array()
	for p: Array in parts:
		g_up.append_array(p[0])
		g_ro.append_array(p[1])
		g_pl.append_array(p[2])
	var ps := _bsn_big(g_pl, gw, gh) if plat else PackedFloat32Array()
	plat_b = PackedByteArray()
	_plat_e = PackedFloat32Array()
	_plat_prep()
	var up := _bsn_big(g_up, gw, gh)
	var ro := _bsn_big(g_ro, gw, gh)
	var fh := floor_h
	var vc := Vector2(village_cell)
	var calm := float(wd.village_radius) + 6.0
	var sea0 := wd.beach_width * _coast_k
	var sea1 := wd.beach_blend * _coast_k * (1.0 if lands else 2.0)   # дальше полосы берега расстояния до моря не знает никто: с 2 по этой черте шла ступенька
	var share := 1.0 - wd.basin_rocks
	var wl := wd.water_level
	var out := _par(MAP_H, func(y0: int, y1: int) -> Array:
		var h := fh.slice(y0 * MAP_W, y1 * MAP_W)
		var r := rock.slice(y0 * MAP_W, y1 * MAP_W)
		var pb := PackedByteArray()
		var pe := PackedFloat32Array()
		if plat:
			pb.resize(h.size())
			pe.resize(h.size())
			pe.fill(-99.0)
		var cx := -1
		var cy := y0
		for i in h.size():
			cx += 1
			if cx == MAP_W:
				cx = 0
				cy += 1
			var q := y0 * MAP_W + i
			var land := 1.0 if coast_s.is_empty() else smoothstep(0.0, 1.0, (coast_s[q] - sea0) / sea1)
			if land <= 0.0:
				continue
			var a := up[q] * land * smoothstep(calm, calm + 20.0, Vector2(cx, cy).distance_to(vc))
			if a > 6.0:   # под грядой озёр не бывает
				h[i] = lerpf(h[i], maxf(h[i], wl + 1.5), clampf((a - 6.0) / 8.0, 0.0, 1.0))
			h[i] += a
			if ro[q] < -0.5:
				r[i] = 0.0       # перевал: ни одной стены
			elif share < 1.0 and ro[q] > share and r[i] < 2.0:
				r[i] = 2.0
			if plat:
				# и к морю плато обрывается стеной, а не сходит в пляж
				var e := ps[q] if coast_s.is_empty() else minf(ps[q], (coast_s[q] - sea0 - sea1 + 2.0) / CELL + PLAT_EDGE)
				# само плато поднимает _plat_lift, когда карта высот уже подробная: стена выходит отвесной и с вырезами
				pe[i] = e
				if e > -PLAT_EDGE - 4.0:
					h[i] = lerpf(h[i], maxf(h[i], wl + 1.5), clampf((e + PLAT_EDGE + 4.0) * 0.25, 0.0, 1.0))
				if e >= PLAT_EDGE:
					pb[i] = 2
				elif e > -PLAT_EDGE:
					pb[i] = 1
					r[i] = PLAT_ROCK
		return [h, r, pb, pe])
	fh = PackedFloat32Array()
	rock = PackedFloat32Array()
	for p: Array in out:
		fh.append_array(p[0])
		rock.append_array(p[1])
		plat_b.append_array(p[2])
		_plat_e.append_array(p[3])
	floor_h = fh
	_bsn_round(wd.round_tops)
	return rock

# земля, сглаженная на r метров, по клеткам
func _bsn_low(src: PackedFloat32Array, r: float) -> PackedFloat32Array:
	var w := MAP_W / BSN_STEP
	var h := MAP_H / BSN_STEP
	var img := Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RF, src.to_byte_array())
	img.resize(MAP_W / 2, MAP_H / 2, Image.INTERPOLATE_BILINEAR)      # вдвое за раз — это среднее по четырём клеткам
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var a := img.get_data().to_float32_array()
	# каждый проход 1-2-1 добавляет полклетки грубой карты в квадрате
	var cell := BSN_STEP * CELL
	for t in maxi(1, int(round(r * r / (cell * cell) * 2.0))):
		var b := a.duplicate()
		for i in a.size():
			var x := i % w
			b[i] = (a[i - 1 if x > 0 else i] + a[i] * 2.0 + a[i + 1 if x < w - 1 else i]) * 0.25
		for i in a.size():
			a[i] = (b[i - w if i >= w else i] + b[i] * 2.0 + b[i + w if i < a.size() - w else i]) * 0.25
	return _bsn_big(a, w, h)

# Вершины и гребни — купола, а не острые конусы: выше сглаженной земли они торчать почти не могут. Склоны и низины прежние.
# r — насколько широко сглаживать, м
func _bsn_round(r: float) -> void:
	if r <= 0.0:
		return
	var low := _bsn_low(floor_h, r)
	var fh := floor_h
	floor_h = _join_f(_par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := fh.slice(y0 * MAP_W, y1 * MAP_W)
		for i in o.size():
			var top := low[y0 * MAP_W + i] + 1.0
			if o[i] > top:
				o[i] = top + 1.5 * (1.0 - exp((top - o[i]) / 1.5))
		return o))

# То же по подробной карте высот: гребень дюны или край уступа, вставший на самый верх холма, снова делает его острым.
# Дюны и уступы на ровном месте ниже порога и не меняются. Стены плато не трогаем
func _bsn_round_hm(k: int) -> void:
	if _wdef().round_tops > 0.0 and _bsn_on():
		_bsn_round_pass(k, _wdef().round_tops * 0.7, PackedFloat32Array())

# В мире, начатом до скругления, вершины скругляются уже после дорог и пещер: всё, что построила игра и сам игрок, стоит на прежней высоте
func _bsn_round_old() -> void:
	var r := _wdef().round_late
	if r <= 0.0 or not _bsn_on():
		return
	var t0 := Time.get_ticks_msec()
	var n := MAP_W * MAP_H
	var busy := PackedFloat32Array()
	busy.resize(n)
	for i in n:
		# дороги, стены плато и ровные площадки
		if not plat_b.is_empty() and plat_b[i] % 2 == 1 or surf_road.size() == n and surf_road[i] != 0 or i % MAP_W > 0 and i >= MAP_W and absf(floor_h[i] - floor_h[i - 1]) + absf(floor_h[i] - floor_h[i - MAP_W]) < 0.002:
			busy[i] = 1.0
	var spots: Array = []      # [клетка, сколько клеток вокруг]
	for c: Vector2i in surf_props:
		spots.append([c, 1])
	for c: Dictionary in surf_caves:
		spots.append_array([[c["cell"], 9], [c["front"], 5]])
	for c: Dictionary in surf_villages:
		spots.append([c["cell"], 14])
	spots.append([village_cell, int(_wdef().village_radius) + 6])
	for h: Dictionary in _bsn_list("homes"):
		spots.append([Vector2i(int(h["cell"][0]), int(h["cell"][1])), 9])
	for h: Dictionary in _bsn_list("yard") + _bsn_list("garden"):
		spots.append([_cell_of(Vector3(float(h["x"]), 0.0, float(h["z"]))), 4])
	for h: Dictionary in _bsn_list("dropped"):
		spots.append([_cell_of(Vector3(float(h["at"][0]), 0.0, float(h["at"][2]))), 3])
	for s: Array in spots:
		var c: Vector2i = s[0]
		var q: int = s[1]
		for y in range(maxi(c.y - q, 0), mini(c.y + q + 1, MAP_H)):
			for x in range(maxi(c.x - q, 0), mini(c.x + q + 1, MAP_W)):
				busy[y * MAP_W + x] = 1.0
	busy = _bsn_low(busy, 8.0)
	for i in n:
		busy[i] = 1.0 - smoothstep(0.03, 0.35, busy[i])
	var k := surf_hn / MAP_W
	_bsn_round_pass(k, r, busy)
	_bsn_round_pass(k, r * 0.7, busy)
	_bsn_late = true
	print("Вершины скруглены в начатом мире: %d мс" % (Time.get_ticks_msec() - t0))

# высоты клеток меняются в самом конце: по ним игра выбирает, где что поставить, и деревья, вышки и находки остаются на прежних местах
var _bsn_late := false
func _bsn_round_done() -> void:
	if not _bsn_late:
		return
	_bsn_late = false
	var k := surf_hn / MAP_W
	for y in MAP_H:
		for x in MAP_W:
			floor_h[y * MAP_W + x] = surf_hm[(y * k + k / 2) * surf_hn + x * k + k / 2]

func _bsn_list(key: String) -> Array:
	return sv.get(key, []) if sv.get(key) is Array else []

# free — насколько землю здесь можно менять, 0…1 по клеткам. Пусто — везде
func _bsn_round_pass(k: int, r: float, free: PackedFloat32Array) -> void:
	var hm := surf_hm
	var mid := PackedFloat32Array()
	mid.resize(MAP_W * MAP_H)
	for i in mid.size():
		mid[i] = hm[((i / MAP_W) * k + k / 2) * surf_hn + (i % MAP_W) * k + k / 2]
	var low := _bsn_low(mid, r)
	var e := _plat_e if free.is_empty() else PackedFloat32Array()     # в готовом мире стены плато уже отмечены занятыми
	surf_hm = _join_f(_par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
		var o0 := y0 * k * surf_hn
		var o := hm.slice(o0, y1 * k * surf_hn)
		for cy in range(y0, y1):
			for cx in MAP_W:
				var c := cy * MAP_W + cx
				var w := free[c] if not free.is_empty() else 1.0
				if w <= 0.0 or mid[c] < low[c] or not e.is_empty() and absf(e[c]) < PLAT_EDGE + 9.0:
					continue
				for jj in k:
					var row := (cy * k + jj) * surf_hn + cx * k - o0
					for ii in k:
						var fx := clampf(cx + (ii + 0.0) / k - 0.5, 0.0, MAP_W - 1.001)
						var fy := clampf(cy + (jj + 0.0) / k - 0.5, 0.0, MAP_H - 1.001)
						var q := int(fy) * MAP_W + int(fx)
						var tx := fx - int(fx)
						var top := lerpf(lerpf(low[q], low[q + 1], tx), lerpf(low[q + MAP_W], low[q + MAP_W + 1], tx), fy - int(fy)) + 1.2
						var h := o[row + ii]
						if h > top:
							o[row + ii] = lerpf(h, top + 1.0 - exp(top - h), w)
		return o))

func _bsn_big(a: PackedFloat32Array, w: int, h: int) -> PackedFloat32Array:
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RF, a.to_byte_array())
	img.resize(MAP_W, MAP_H, Image.INTERPOLATE_CUBIC)
	return img.get_data().to_float32_array()

# ───── СТЕНА ПЛАТО ─────
# Либо отвесная скала во всю высоту, либо две скалы и широкая площадка между ними (plateau_shelf): на ней растут деревья,
# лежит руда и стоят сундуки. Узких уступов нет. Край стены изрезан: мысы и щели.
const PLAT_CUT := 2.6       # на сколько клеток уходят вглубь щели
const SHELF_MIN := 9.0      # уже этого площадки не бывает, клеток

func _plat_prep() -> void:
	_plat_n.clear()
	for f: float in [1.0 / 240.0, 1.0 / 17.0, 1.0 / 23.0, 1.0 / 90.0]:     # площадки; мысы; щели; высота площадки
		var n := FastNoiseLite.new()
		n.seed = hash("plateau") + int(surf_loc.get("seed", 1)) + _plat_n.size() * 71
		n.frequency = f
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		_plat_n.append(n)

# стена у точки мира (м): x — ширина площадки в клетках (0 — её здесь нет), y и z — где стоят нижняя и верхняя скалы (в клетках _plat_e), w — доля высоты нижней
func _plat_at(x: float, z: float) -> Vector4:
	var s := _plat_n[0].get_noise_2d(x, z) * 0.5 + 0.5
	var share := _wdef().plateau_shelf
	var w := 0.0
	if s > 1.0 - lerpf(0.2, 0.8, share) and share > 0.0:
		w = lerpf(SHELF_MIN, 15.0, clampf((s - 1.0 + lerpf(0.2, 0.8, share)) / 0.22, 0.0, 1.0))
	var a := _plat_n[1].get_noise_2d(x, z) * 1.5 - PLAT_CUT * smoothstep(0.86, 0.97, 1.0 - absf(_plat_n[2].get_noise_2d(x, z)))
	var b := _plat_n[1].get_noise_2d(x + 700.0, z) * 1.3 - PLAT_CUT * smoothstep(0.86, 0.97, 1.0 - absf(_plat_n[2].get_noise_2d(x, z + 700.0)))
	a = a if w <= 0.0 else a * 0.6      # широкую площадку щели не рвут на куски
	if w <= 0.0:
		b = a      # одна скала — один край
	return Vector4(w, -w * 0.5 - a, w * 0.5 - b, 0.5 + _plat_n[3].get_noise_2d(x, z) * 0.06)

# Тонкие столбы и перья у стены (уже PLAT_THIN клеток) не поднимаются: снизу они смотрелись острыми пиками.
# По клеткам: выше какой доли высоты плато земля здесь не встаёт. Пусто — как есть
const PLAT_THIN := 5
var _plat_cap := PackedFloat32Array()

func _plat_trim() -> void:
	_plat_cap = PackedFloat32Array()
	if _plat_e.is_empty() or _wdef().round_tops <= 0.0:
		return
	var e := _plat_e
	var up := _join_f(_par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		o.resize((y1 - y0) * MAP_W)
		for i in o.size():
			var c := y0 * MAP_W + i
			if e[c] > PLAT_EDGE + 1.0:
				o[i] = 1.0
			elif e[c] >= -PLAT_EDGE - 1.0:
				var p := _plat_at((c % MAP_W + 0.5) * CELL, (c / MAP_W + 0.5) * CELL)
				o[i] = (p.w if e[c] > p.y else 0.0) + (1.0 - p.w if e[c] > p.z else 0.0)
		return o))
	var r := PLAT_THIN / 2
	# сузить и снова расширить: узкое пропадает, широкое остаётся. Расширение на клетку больше: края стены между серединами клеток целы
	_plat_cap = _plat_spread(_plat_spread(up, r, false), r + 1, true)

# наименьшее или наибольшее вокруг клетки, квадрат ±r. Считается только у стены
func _plat_spread(a: PackedFloat32Array, r: int, most: bool) -> PackedFloat32Array:
	var e := _plat_e
	for st: int in [1, MAP_W]:
		var src := a
		a = _join_f(_par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
			var o := src.slice(y0 * MAP_W, y1 * MAP_W)
			for i in o.size():
				var c := y0 * MAP_W + i
				if absf(e[c]) > PLAT_EDGE + 8.0:
					continue
				var v := o[i]
				for k in range(-r, r + 1):
					var q := clampi(c + k * st, 0, src.size() - 1)
					v = maxf(v, src[q]) if most else minf(v, src[q])
				o[i] = v
			return o))
	return a

func _plat_lift(o: PackedFloat32Array, y0: int, y1: int, k: int) -> void:
	if _plat_e.is_empty():
		return
	var ph := _wdef().plateau_height
	var o0 := y0 * k * surf_hn
	var e := _plat_e
	var cap := _plat_cap
	for cy in range(y0, y1):
		for cx in MAP_W:
			var c := cy * MAP_W + cx
			if e[c] < -PLAT_EDGE - 1.0:
				continue
			var top := e[c] > PLAT_EDGE + 1.0
			var most := cap[c] if not cap.is_empty() else 1.0
			for jj in k:
				var row := (cy * k + jj) * surf_hn + cx * k - o0
				for ii in k:
					if top:
						o[row + ii] += ph
						continue
					# _plat_e задана в серединах клеток
					var fx := clampf(cx + (ii + 0.0) / k - 0.5, 0.0, MAP_W - 1.001)
					var fy := clampf(cy + (jj + 0.0) / k - 0.5, 0.0, MAP_H - 1.001)
					var q := int(fy) * MAP_W + int(fx)
					var tx := fx - int(fx)
					var v := lerpf(lerpf(e[q], e[q + 1], tx), lerpf(e[q + MAP_W], e[q + MAP_W + 1], tx), fy - int(fy))
					var p := _plat_at(fx * CELL + CELL * 0.5, fy * CELL + CELL * 0.5)
					o[row + ii] += ph * minf(most, p.w * smoothstep(-0.2, 0.2, v - p.y) + (1.0 - p.w) * smoothstep(-0.2, 0.2, v - p.z))

# места на площадках — вперемешку с остальными, через одно: так на них достанется около трети
func _plat_first(spots: Array[Vector2i]) -> Array[Vector2i]:
	if plat_b.is_empty():
		return spots
	var up := spots.filter(func(c: Vector2i) -> bool: return plat_b[_idx(c.x, c.y)] == 3)
	if up.is_empty():
		return spots
	var rest := spots.filter(func(c: Vector2i) -> bool: return plat_b[_idx(c.x, c.y)] != 3)
	var out: Array[Vector2i] = []
	for i in rest.size():
		out.append(rest[i])
		if i % 2 == 1 and i / 2 < up.size():
			out.append(up[i / 2])
	return out

# отметить площадки и отпустить то, что нужно было только для стройки
func _plat_shelves() -> void:
	if _plat_e.is_empty():
		return
	for i in plat_b.size():
		if plat_b[i] != 1:
			continue
		var p := _plat_at((i % MAP_W + 0.5) * CELL, (i / MAP_W + 0.5) * CELL)
		if p.x > 0.0 and _plat_e[i] - p.y > 1.0 and p.z - _plat_e[i] > 1.0:
			plat_b[i] = 3

# до плато пешком не дойти, но жизнь там есть: места, мобы и находки ставятся и наверху
func _plat_reach() -> void:
	if plat_b.is_empty():
		return
	for i in plat_b.size():
		if plat_b[i] == 3 and pool_map[i] == 0:
			surf_reach[i] = 1
	var st := PackedInt32Array()
	for s: Array in bsn_sites:
		var i := _idx(int(s[0].x), int(s[0].y))
		if plat_b[i] == 2 and pool_map[i] == 0:
			surf_reach[i] = 1
			st.append(i)
	var at := 0
	while at < st.size():
		if at & 16383 == 0:
			Loading.tick()
		var i := st[at]
		at += 1
		for nb: int in [i - 1, i + 1, i - MAP_W, i + MAP_W]:
			if plat_b[nb] == 2 and surf_reach[nb] == 0 and pool_map[nb] == 0 and floor_h[nb] - floor_h[i] <= 1.3:
				surf_reach[nb] = 1
				st.append(nb)

# 1 — стена плато или ближе PLAT_GAP клеток к ней. Пусто — плато нет
const PLAT_GAP := 5
func _plat_walls() -> PackedByteArray:
	if plat_b.is_empty():
		return plat_b
	var o := PackedByteArray()
	o.resize(plat_b.size())
	for y in range(PLAT_GAP, MAP_H - PLAT_GAP):
		for x in range(PLAT_GAP, MAP_W - PLAT_GAP):
			var i := y * MAP_W + x
			if plat_b[i] == 1 and (plat_b[i - 1] != 1 or plat_b[i + 1] != 1 or plat_b[i - MAP_W] != 1 or plat_b[i + MAP_W] != 1):
				for dy in range(-PLAT_GAP, PLAT_GAP + 1):
					for dx in range(-PLAT_GAP, PLAT_GAP + 1):
						o[i + dy * MAP_W + dx] = 1
			elif plat_b[i] == 1 or plat_b[i] == 3:
				o[i] = 1
	return o
