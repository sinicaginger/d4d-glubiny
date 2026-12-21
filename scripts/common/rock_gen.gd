@tool
class_name RockGen
extends RefCounted
## Камень из кубиков по породе RockDef. Им пользуются игра (07f_surface.gd → _surf_rocks) и превью scenes/rock_preview.tscn.
## Цвета кубиков: 1 — камень, 2 — слои и пятна, 3 — мох.

static func build(d: RockDef, rng: RandomNumberGenerator, voxel: float) -> VoxGrid:
	var s := voxel * d.voxel_mul
	var wdt := rng.randf_range(d.size.x, maxf(d.size.x, d.size.y))
	var hr := rng.randf_range(d.height_ratio.x, maxf(d.height_ratio.x, d.height_ratio.y))
	var R := wdt * 0.5
	var H := wdt * hr
	var np := rng.randi_range(maxi(1, d.pieces.x), maxi(1, maxi(d.pieces.x, d.pieces.y)))
	var spread := R * d.piece_spread * (1.0 if np > 1 else 0.0)
	var sh_max := H + (R * 2.0 * d.spike_height if d.spikes.y > 0 else 0.0)
	var lean_k := tan(deg_to_rad(d.lean))
	var vg := VoxGrid.new()
	vg.setup(R * (1.0 + d.roughness) * (1.0 + d.stretch * 0.5) + spread + sh_max * lean_k + s * 2.0, sh_max + H * 0.3 + s * 2.0, H * d.sink + s * 2.0, s)
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = d.noise_scale * 0.6
	nz.fractal_octaves = 2
	var tops: Array = []   # [центр, полуоси] — для шпилей
	for k in np:
		var main := k == 0
		var sc := 1.0 if main else rng.randf_range(d.piece_shrink * 0.7, d.piece_shrink)
		var a := rng.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * spread * (0.0 if main else rng.randf_range(0.6, 1.0))
		var rx := R * sc * (1.0 + d.stretch * 0.5)
		var rz := R * sc * (1.0 - d.stretch * 0.4)
		var ry := H * sc * 0.5
		var c := off + Vector3(0, ry - H * sc * d.sink, 0)
		var yaw := rng.randf() * TAU
		var bs := Basis(Vector3.UP, yaw)
		var top_cut := c.y + ry * (1.0 - d.flat_top)
		var bot_cut := c.y - ry * (1.0 - d.flat_bottom) if d.flat_bottom > 0.0 else -1e9
		var ext := maxf(rx, rz) * (1.0 + d.roughness) + ry * 2.0 * lean_k
		var lo := vg.cell(c - Vector3(ext, ry * (1.0 + d.roughness), ext))
		var hi := vg.cell(c + Vector3(ext, ry * (1.0 + d.roughness), ext))
		for iy in range(lo.y, hi.y + 1):
			for iz in range(lo.z, hi.z + 1):
				for ix in range(lo.x, hi.x + 1):
					var p := vg.pos(ix, iy, iz)
					if p.y > top_cut or p.y < bot_cut:
						continue
					var q := p - c
					q.x -= (p.y + H * d.sink) * lean_k   # наклон: верх уходит вбок
					q = bs * q
					var dd := Vector3(q.x / rx, q.y / ry, q.z / rz).length()
					var n := nz.get_noise_3d(p.x * 3.0, p.y * 3.0, p.z * 3.0)
					if dd > 1.0 + d.roughness * n:
						continue
					if d.layer_step > 0.0 and d.layers > 0.0:
						# ступени: чем выше слой, тем уже
						var li := floorf((p.y + 10.0) / d.layers)
						if dd > 1.0 - d.layer_step * 0.15 * fmod(li, 3.0):
							continue
					vg.vset(ix, iy, iz, 1, false)
		tops.append([c, Vector3(rx, ry, rz), top_cut])
	# шпили
	var nsp := rng.randi_range(d.spikes.x, maxi(d.spikes.x, d.spikes.y))
	for i in nsp:
		var t: Array = tops[rng.randi() % tops.size()]
		var c: Vector3 = t[0]
		var r: Vector3 = t[1]
		var a := rng.randf() * TAU
		var base := c + Vector3(cos(a) * r.x * rng.randf_range(0.0, 0.5), 0, sin(a) * r.z * rng.randf_range(0.0, 0.5))
		base.y = minf(float(t[2]), c.y + r.y * 0.5)
		var hgt := R * 2.0 * d.spike_height * rng.randf_range(0.6, 1.0)
		var tip := base + Vector3(rng.randf_range(-0.2, 0.2) * hgt + hgt * lean_k, hgt, rng.randf_range(-0.2, 0.2) * hgt)
		vg.line(base - Vector3(0, r.y * 0.4, 0), tip, R * 2.0 * d.spike_width, s * 0.45, 1)
	# слои и пятна
	var sy := vg.w * vg.w
	for q in vg.fill:
		var ix := q % vg.w
		var iz := (q / vg.w) % vg.w
		var iy := q / sy
		var p := vg.pos(ix, iy, iz)
		if d.layers > 0.0:
			var wob := nz.get_noise_2d(p.x * 2.0, p.z * 2.0) * d.layer_wobble * d.layers
			if fmod(p.y + wob + 10.0, d.layers) < s * 0.99:
				vg.g[q] = 2
				continue
		if d.spots > 0.0 and absi(hash(Vector3i(ix >> 1, iy >> 1, iz >> 1) + Vector3i(nz.seed, 0, 0))) % 1000 < int(d.spots * 1000.0):
			vg.g[q] = 2
	# мох сверху
	if d.moss > 0.0:
		var thr := int(d.moss * 1000.0)
		for iz in vg.w:
			for ix in vg.w:
				var ty := vg.top(ix, iz)
				if ty < 0 or vg.pos(ix, ty, iz).y < 0.05:
					continue
				var hv := absi(hash(Vector3i(ix >> 1, nz.seed, iz >> 1))) % 1000
				if hv >= thr:
					continue
				for k in d.moss_depth:
					if vg.vget(ix, ty - k, iz) != 0:
						vg.vset(ix, ty - k, iz, 3)
	return vg

static func colors(d: RockDef, cliff: Color, grass: Color) -> Array:
	if d.biome_colors:
		return [Color.BLACK, cliff, cliff.darkened(0.18), grass]
	return [Color.BLACK, d.stone, d.stone2, d.moss_color]


## Гранёный камень (RockDef.style = «Грани»): многогранник по сетке широта×долгота, вершины чуть сдвинуты,
## скосы — плоскости, по которым камень «сколот». cols — как из colors(): [_, камень, камень2, мох]
static func poly(d: RockDef, seed_v: int, cols: Array, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var p := HeroPoly.new()
	var W := rng.randf_range(d.size.x, maxf(d.size.x, d.size.y))
	var H := W * rng.randf_range(d.height_ratio.x, maxf(d.height_ratio.x, d.height_ratio.y))
	var np := rng.randi_range(d.pieces.x, maxi(d.pieces.x, d.pieces.y))
	for k in maxi(1, np):
		var sc := 1.0 if k == 0 else d.piece_shrink * rng.randf_range(0.7, 1.1)
		var off := Vector3.ZERO
		if k > 0:
			var a := rng.randf() * TAU
			off = Vector3(cos(a), 0, sin(a)) * W * d.piece_spread * rng.randf_range(0.5, 1.0)
		_poly_piece(p, d, rng, W * sc, H * sc, off, cols)
	for i in rng.randi_range(d.spikes.x, maxi(d.spikes.x, d.spikes.y)):
		var a := rng.randf() * TAU
		var at := Vector3(cos(a), 0, sin(a)) * W * rng.randf_range(0.0, 0.3)
		var sh := W * d.spike_height * rng.randf_range(0.7, 1.2)
		var sw := W * d.spike_width * 0.5
		p.tube(at + Vector3(rng.randf_range(-0.1, 0.1) * sh, H * 0.5 + sh, rng.randf_range(-0.1, 0.1) * sh), at + Vector3(0, -0.1, 0),
			Vector2.ONE * sw * 0.08, Vector2.ONE * sw, maxi(3, d.facet_sides / 2), cols[2])
	return p.mesh(mat)

static func _poly_piece(p: HeroPoly, d: RockDef, rng: RandomNumberGenerator, W: float, H: float, off: Vector3, cols: Array) -> void:
	var S := maxi(3, d.facet_sides)
	var R := maxi(2, d.facet_rings)
	var st := rng.randf() * d.stretch
	var rad := Vector3(W * 0.5 * (1.0 + st), H * 0.5, W * 0.5 * (1.0 - st * 0.5))
	var ctr := off + Vector3(0, H * 0.5 - d.sink * H, 0)
	var rot := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-d.lean, d.lean)))
	# плоскости среза (в единичной сфере): верх, дно, сколы
	var planes: Array = []
	if d.flat_top > 0.0:
		planes.append([Vector3.UP, 1.0 - d.flat_top])
	if d.flat_bottom > 0.0:
		planes.append([Vector3.DOWN, 1.0 - d.flat_bottom])
	for i in d.cuts:
		var nv := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1.0), rng.randf_range(-1, 1)).normalized()
		planes.append([nv, 1.0 - d.cut_depth * rng.randf_range(0.4, 1.0)])
	# вершины: полюса + кольца; у соседних граней общие (камень без дыр)
	var ring: Array = []
	for j in R + 1:
		var la := lerpf(-PI * 0.5, PI * 0.5, float(j) / float(R))
		var row: Array = []
		for i in S:
			var ta := TAU * float(i) / float(S) + (PI / float(S) if j % 2 == 1 else 0.0)
			var u := Vector3(cos(la) * sin(ta), sin(la), cos(la) * cos(ta))
			if j == 0 or j == R:
				u = Vector3(0, signf(la), 0)
			u *= 1.0 + rng.randf_range(-1.0, 1.0) * d.facet_jitter
			for pl: Array in planes:
				var nn: Vector3 = pl[0]
				var dd := u.dot(nn) - float(pl[1])
				if dd > 0.0:
					u -= nn * dd
			row.append(ctr + rot * (u * rad))
		ring.append(row)
	for j in R:
		for i in S:
			var a: Vector3 = ring[j][i]
			var b: Vector3 = ring[j][(i + 1) % S]
			var c: Vector3 = ring[j + 1][(i + 1) % S]
			var e: Vector3 = ring[j + 1][i]
			for t: Array in [[a, b, c], [a, c, e]]:
				var t0: Vector3 = t[0]
				var t1: Vector3 = t[1]
				var t2: Vector3 = t[2]
				var mid := (t0 + t1 + t2) / 3.0
				var nn := (t1 - t0).cross(t2 - t0)
				if nn.length_squared() < 1e-10:
					continue
				var out := mid - ctr
				var fn := nn.normalized() * (1.0 if nn.dot(out) > 0.0 else -1.0)
				var col: Color = cols[1]
				if d.layers > 0.0 and posmod(int(floor(mid.y / d.layers)), 2) == 1:
					col = cols[2]
				elif rng.randf() < d.spots:
					col = cols[2]
				if d.moss > 0.0 and fn.y > 1.0 - d.moss * 0.8:
					col = cols[3]
				var v := 1.0 + rng.randf_range(-0.5, 0.5) * d.shade
				p.tri(t0, t1, t2, out, Color(col.r * v, col.g * v, col.b * v))
