extends "res://scripts/dungeon/07f6b_valley.gd"
# ГЛУБИНЫ · НАДМИР · БОЛЬШИЕ МЕСТА ЗА ВОЗВЫШЕННОСТЯМИ: мир поделен на большие места, у каждого свой биом, между ними — гряды.
# С поляны видно только её саму и склоны вокруг; взобрался на гребень — открылось следующее место.
# Настройки — config/world.tres → «Большие места за возвышенностями» (basin…). Записываются в мир, когда он создаётся (Game.LAND),
# поэтому в старых мирах всё прежнее. Своё зерно, не gen_rng.

var bsn_sites: Array = []   # места: [середина (клетка, Vector2), номер биома в _surf_biomes(), насколько выше дома, м]. Нулевое — дом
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
	for t: Array in bsn_sites:
		px.append(t[0].x)
		py.append(t[0].y)
		lv.append(t[2])
	var soft := wide * 0.3
	var gw := MAP_W / BSN_STEP
	var gh := MAP_H / BSN_STEP
	# грубая карта: сколько прибавить, м, и насколько здесь гряда (0…1), отдельно — перевал ли (0…1)
	var parts := _par(gh, func(y0: int, y1: int) -> Array:
		var up := PackedFloat32Array()
		var ro := PackedFloat32Array()
		for gy in range(y0, y1):
			for gx in gw:
				var x := (float(gx) + 0.5) * BSN_STEP
				var y := (float(gy) + 0.5) * BSN_STEP
				var wx := x + wn.get_noise_2d(x, y) * amp
				var wy := y + wn.get_noise_2d(x + 5000.0, y) * amp
				var d1 := INF
				var d2 := INF
				var ds := PackedFloat32Array()
				for j in px.size():
					var dx := wx - px[j]
					var dy := wy - py[j]
					var d := sqrt(dx * dx + dy * dy)
					ds.append(d)
					if d < d1:
						d2 = d1
						d1 = d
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
				var f := clampf(0.5 + hn.get_noise_2d(x, y) * 1.3, 0.0, 1.0)
				var h := high * k * (1.0 + vary * (f * 1.15 - 0.75)) * (1.0 + 0.35 * rib.get_noise_2d(x, y) * (0.3 + 0.7 * f))
				up.append(sum / w + maxf(h, 0.0))
				ro.append(smoothstep(0.3, 0.55, k) * smoothstep(0.36, 0.5, f) * clampf(0.5 + stone.get_noise_2d(x, y) * 1.4, 0.0, 1.0) - (2.0 if f < 0.34 and k > 0.05 else 0.0))
		return [up, ro], 4)
	var g_up := PackedFloat32Array()
	var g_ro := PackedFloat32Array()
	for p: Array in parts:
		g_up.append_array(p[0])
		g_ro.append_array(p[1])
	var up := _bsn_big(g_up, gw, gh)
	var ro := _bsn_big(g_ro, gw, gh)
	var fh := floor_h
	var vc := Vector2(village_cell)
	var calm := float(wd.village_radius) + 6.0
	var sea0 := wd.beach_width * _coast_k
	var sea1 := wd.beach_blend * _coast_k * 2.0
	var share := 1.0 - wd.basin_rocks
	var wl := wd.water_level
	var out := _par(MAP_H, func(y0: int, y1: int) -> Array:
		var h := fh.slice(y0 * MAP_W, y1 * MAP_W)
		var r := rock.slice(y0 * MAP_W, y1 * MAP_W)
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
		return [h, r])
	fh = PackedFloat32Array()
	rock = PackedFloat32Array()
	for p: Array in out:
		fh.append_array(p[0])
		rock.append_array(p[1])
	floor_h = fh
	return rock

func _bsn_big(a: PackedFloat32Array, w: int, h: int) -> PackedFloat32Array:
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RF, a.to_byte_array())
	img.resize(MAP_W, MAP_H, Image.INTERPOLATE_CUBIC)
	return img.get_data().to_float32_array()
