extends "res://scripts/dungeon/07f4_fire.gd"
# ГЛУБИНЫ · НАДМИР · ДЮНЫ: песчаные гряды поверх обычного рельефа, как в пустыне Journey.
# Настройки — у биома (config/surface_biomes/*.tres → «Песок и дюны»), рябь и блеск песка — config/ground.tres (07g_smooth_ground.gd).
# Дюны добавляются прямо в карту высот, поэтому по ним ходят, ездят и кладут дороги, как по любой земле.
# Форма: с ветреной стороны долгий пологий подъём, за гребнем — короткий крутой спуск. Гребни изгибает и рвёт шум.
# Своё зерно (не gen_rng): где дюн нет, мир ровно прежний.

const DUNE_LEE := 0.34        # какую долю ширины дюны занимает крутой склон
const DUNE_STEEP := 0.62      # самый крутой склон, м на метр (32°): круче на гладкой земле проступит камень, и пешком не взойти
const DUNE_DRY := 3.0         # на столько выше воды дюны набирают полную высоту, м

# сколько дюн в клетке (0..1), сглажено: у края биома, у воды и у скал они сходят на нет. Пусто — дюн нигде нет
func _dunes_prep(rock: PackedFloat32Array) -> Dictionary:
	var bs := _surf_biomes()
	if Game.nature_only() or not bs.any(func(b: SurfaceBiomeDef) -> bool: return b.dune_height > 0.0):
		return {}
	var wl := _wdef().water_level
	var fh := floor_h
	var bm := surf_bmap
	var coast := coast_s
	# для потоков — всё заранее (см. _par)
	var b_high := _of(bs, "dune_height")
	var b_turn := _of(bs, "dune_turn")
	var b_wide := _of(bs, "dune_width")
	var b_curve := _of(bs, "dune_curve")
	var b_mix := _of(bs, "dune_mix")
	var a := _join_f(_par(MAP_H, func(y0: int, y1: int) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		o.resize((y1 - y0) * MAP_W)
		for i in range(y0 * MAP_W, y1 * MAP_W):
			if b_high[bm[i]] > 0.0 and rock[i] < 1.0:
				o[i - y0 * MAP_W] = (1.0 - rock[i]) * smoothstep(0.2, DUNE_DRY, fh[i] - wl)
		return o))
	var img := Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RF, a.to_byte_array())
	img.resize(maxi(2, MAP_W / 5), maxi(2, MAP_H / 5), Image.INTERPOLATE_BILINEAR)
	img.resize(MAP_W, MAP_H, Image.INTERPOLATE_CUBIC)
	a = img.get_data().to_float32_array()
	# за краем биома дюны чужие: чей там гребень — решает ближайший биом с дюнами
	var own := PackedByteArray()
	own.resize(a.size())
	own.fill(255)
	var edge := PackedInt32Array()
	for i in a.size():
		if bs[bm[i]].dune_height > 0.0:
			own[i] = bm[i]
			edge.append(i)
	for step in 7:
		var next := PackedInt32Array()
		for i in edge:
			var x := i % MAP_W
			for nb: int in [i - 1 if x > 0 else -1, i + 1 if x < MAP_W - 1 else -1, i - MAP_W, i + MAP_W]:
				if nb >= 0 and nb < own.size() and own[nb] == 255:
					own[nb] = own[i]
					next.append(nb)
		edge = next
	for i in a.size():
		a[i] = 0.0 if own[i] == 255 or (not coast.is_empty() and coast[i] < 0.0) else clampf(a[i], 0.0, 1.0)
	var bend := FastNoiseLite.new()   # изгиб гребней
	bend.seed = hash("dunes") + int(surf_loc.get("seed", 1))
	bend.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	bend.frequency = 1.0
	bend.fractal_octaves = 2
	bend.fractal_gain = 0.3
	var size := bend.duplicate() as FastNoiseLite   # высота от дюны к дюне
	size.seed += 1
	size.fractal_octaves = 1
	# фаза, наибольшая высота и фаза маленьких дюн — по клеткам, между ними плавно: шум гораздо крупнее клетки
	var n := a.size()
	var u := PackedFloat32Array()
	var m := PackedFloat32Array()
	var v := PackedFloat32Array()
	for p: Array in _par(MAP_H, func(y0: int, y1: int) -> Array:
			var ou := PackedFloat32Array()
			ou.resize((y1 - y0) * MAP_W)
			var om := ou.duplicate()
			var ov := ou.duplicate()
			var x := -1
			var cy := y0
			for i in range(y0 * MAP_W, y1 * MAP_W):
				x += 1
				if x == MAP_W:
					x = 0
					cy += 1
				if own[i] == 255:
					continue
				var b := own[i]
				var dir := Vector2.from_angle(deg_to_rad(b_turn[b]))
				var c := Vector2(x, cy)
				var at := c * CELL
				var w := maxf(b_wide[b], 5.0)
				var q := at / (w * 2.6)
				var turn := b_curve[b] * 1.3
				var here := at.dot(dir) / w + bend.get_noise_2d(q.x, q.y) * turn
				# где изгиб сжал дюну или земля и так крутая, она ниже: иначе склон станет обрывом
				var e := CELL / (w * 2.6)
				var tight := Vector2(dir.x * CELL / w + (bend.get_noise_2d(q.x + e, q.y) - bend.get_noise_2d(q.x, q.y)) * turn,
					dir.y * CELL / w + (bend.get_noise_2d(q.x, q.y + e) - bend.get_noise_2d(q.x, q.y)) * turn).length() / CELL
				var tilt := Vector2(fh[i + (1 if x < MAP_W - 1 else 0)] - fh[i - (1 if x > 0 else 0)],
					fh[i + MAP_W if i + MAP_W < n else i] - fh[i - MAP_W if i >= MAP_W else i]).length() / (2.0 * CELL)
				var h := b_high[b] * (1.0 - b_mix[b] * smoothstep(-0.45, 0.45, size.get_noise_2d(at.x / (w * 1.4), at.y / (w * 1.4))))
				var o := i - y0 * MAP_W
				ou[o] = here
				om[o] = minf(h, maxf(DUNE_STEEP - tilt, 0.0) * DUNE_LEE / (1.5 * maxf(tight, 0.0001)))
				# маленькие дюны: чуть наискосок к большим
				ov[o] = at.dot(dir.rotated(0.45)) / (w * 0.3) + bend.get_noise_2d(q.y * 2.0 + 9.0, q.x * 2.0) * b_curve[b] * 1.6
			return [ou, om, ov]):
		u.append_array(p[0])
		m.append_array(p[1])
		v.append_array(p[2])
	return {"k": a, "own": own, "u": u, "m": m, "v": v, "bs": bs}

# высота волны (0..1) в доле t её ширины: 0 — подошва с ветреной стороны
static func _dune_wave(t: float, sharp: float) -> float:
	var top := 1.0 - DUNE_LEE
	var s := t / top if t < top else (1.0 - t) / DUNE_LEE
	return lerpf(s * s * (3.0 - 2.0 * s), pow(s, 1.5), sharp)

# o — полоса карты высот, src — вся карта без ряби (мелкие бугорки world.tres под песком убираются)
func _dunes_add(du: Dictionary, o: PackedFloat32Array, src: PackedFloat32Array, y0: int, y1: int, k: int) -> void:
	var a: PackedFloat32Array = du["k"]
	var own: PackedByteArray = du["own"]
	var u: PackedFloat32Array = du["u"]
	var m: PackedFloat32Array = du["m"]
	var v: PackedFloat32Array = du["v"]
	var bs: Array = du["bs"]
	var o0 := y0 * k * surf_hn
	var fk := 1.0 / float(k)
	var top := 1.0 - DUNE_LEE
	var b_sharp := _of(bs, "dune_sharp")
	var b_small := _of(bs, "dune_small")
	var cx := -1
	var cy := y0
	for i0 in range(y0 * MAP_W, y1 * MAP_W):   # зовут из потоков: см. _par
		cx += 1
		if cx == MAP_W:
			cx = 0
			cy += 1
		var i1 := i0 + (1 if cx < MAP_W - 1 else 0)
		var down := MAP_W if cy < MAP_H - 1 else 0
		var i2 := i0 + down
		var i3 := i1 + down
		if own[i0] == 255 or a[i0] + a[i1] + a[i2] + a[i3] <= 0.0:
			continue
		var sharp := b_sharp[own[i0]]
		var small := b_small[own[i0]] * 0.64
		for jj in k:
			var fy := float(jj) * fk
			var row := (cy * k + jj) * surf_hn + cx * k
			for ii in k:
				var fx := float(ii) * fk
				var w := lerpf(lerpf(a[i0], a[i1], fx), lerpf(a[i2], a[i3], fx), fy)
				if w <= 0.0:
					continue
				var h := lerpf(lerpf(m[i0], m[i1], fx), lerpf(m[i2], m[i3], fx), fy)
				var t := fposmod(lerpf(lerpf(u[i0], u[i1], fx), lerpf(u[i2], u[i3], fx), fy), 1.0)
				var y := _dune_wave(t, sharp) * h
				if small > 0.0 and t < top:
					var s := t / top
					y += _dune_wave(fposmod(lerpf(lerpf(v[i0], v[i1], fx), lerpf(v[i2], v[i3], fx), fy), 1.0), sharp) * h * small * s * (1.0 - s)
				var i := row + ii
				o[i - o0] = lerpf(o[i - o0], src[i], w) + y * w
