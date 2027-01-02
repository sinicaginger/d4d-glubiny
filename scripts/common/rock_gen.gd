@tool
class_name RockGen
extends RefCounted
## Камень из кубиков по породе RockDef. Им пользуются игра (07f_surface.gd → _surf_rocks) и превью scenes/rock_preview.tscn.
## Цвета кубиков: 1 — камень, 2 — слои и пятна, 3 — мох.

const ROOT := Vector2(0.4, 1.5)   # корень не короче и не длиннее, м

## rooted — с корнем под землёй (RockDef.root): в игре камни стоят и на склонах
static func build(d: RockDef, rng: RandomNumberGenerator, voxel: float, rooted := false) -> VoxGrid:
	var s := voxel * d.voxel_mul
	var wdt := rng.randf_range(d.size.x, maxf(d.size.x, d.size.y))
	var hr := rng.randf_range(d.height_ratio.x, maxf(d.height_ratio.x, d.height_ratio.y))
	var R := wdt * 0.5
	var H := wdt * hr
	var np := rng.randi_range(maxi(1, d.pieces.x), maxi(1, maxi(d.pieces.x, d.pieces.y)))
	var spread := R * d.piece_spread * (1.0 if np > 1 else 0.0)
	var sh_max := H + (R * 2.0 * d.spike_height if d.spikes.y > 0 else 0.0)
	var lean_k := tan(deg_to_rad(d.lean))
	var rf := d.roughness if d.style == 0 else 0.6   # запас по краям: у гранёного вершины торчат дальше «радиуса»
	var vg := VoxGrid.new()
	var root := clampf(H * (1.0 - d.sink) * d.root, ROOT.x, ROOT.y) if rooted and d.root > 0.0 else 0.0
	# сетка глубже на целое число кубиков: сам камень от корня не меняется
	var below := H * d.sink + s * 2.0 + ceilf(maxf(0.0, root - H * d.sink) / s) * s
	vg.setup(R * (1.0 + rf) * (1.0 + d.stretch * 0.5) + spread + sh_max * lean_k + s * 2.0, sh_max + H * 0.3 + s * 2.0, below, s)
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = d.noise_scale * 0.6
	nz.fractal_octaves = 2
	var plan := {"bodies": [], "spikes": [], "root": root, "seed": nz.seed, "lean": lean_k, "from": H * d.sink}
	vg.plan = plan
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
		var ext := maxf(rx, rz) * (1.0 + rf) + ry * 2.0 * lean_k
		var lo := vg.cell(c - Vector3(ext, ry * (1.0 + rf), ext))
		var hi := vg.cell(c + Vector3(ext, ry * (1.0 + rf), ext))
		var planes := _facets(d, rng) if d.style == 1 else []
		plan["bodies"].append({"c": c, "r": Vector3(rx, ry, rz), "yaw": yaw, "top": top_cut, "faces": planes})
		for iy in range(lo.y, hi.y + 1):
			for iz in range(lo.z, hi.z + 1):
				for ix in range(lo.x, hi.x + 1):
					var p := vg.pos(ix, iy, iz)
					if p.y > top_cut or p.y < bot_cut:
						continue
					var q := p - c
					q.x -= (p.y + H * d.sink) * lean_k   # наклон: верх уходит вбок
					q = bs * q
					var qn := Vector3(q.x / rx, q.y / ry, q.z / rz)
					var dd := qn.length()
					if d.style == 1:
						# гранёный: кубик внутри, если он по внутреннюю сторону всех плоскостей-граней
						var out := false
						for pl: Array in planes:
							if qn.dot(pl[0]) > float(pl[1]):
								out = true
								break
						if out:
							continue
						dd = 0.0
					else:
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
		plan["spikes"].append([base - Vector3(0, r.y * 0.4, 0), tip, R * 2.0 * d.spike_width])
		vg.line(base - Vector3(0, r.y * 0.4, 0), tip, R * 2.0 * d.spike_width, s * 0.45, 1)
	if root > 0.0:
		vg.lip = clampf(H * (1.0 - d.sink) * 0.4, 0.2, 0.6)   # иначе корень тоньше камня, и на склоне тот стоит грибом
	vg.grow_root(root)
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


## плоскости граней одного камня (в «единичных» координатах камня): facet_sides по кругу × facet_rings поясов,
## каждая чуть сдвинута и повёрнута (facet_jitter), плюс cuts сколов глубиной cut_depth
static func _facets(d: RockDef, rng: RandomNumberGenerator) -> Array:
	var S := maxi(3, d.facet_sides)
	var R := maxi(2, d.facet_rings)
	var j := d.facet_jitter
	var ph := rng.randf() * TAU
	var planes: Array = []
	for k in R + 1:
		var la := lerpf(-PI * 0.5, PI * 0.5, float(k) / float(R))
		var cnt := 1 if (k == 0 or k == R) else S
		for i in cnt:
			var ta := ph + TAU * float(i) / float(S) + (PI / float(S) if k % 2 == 1 else 0.0)
			var nv := Vector3(cos(la) * cos(ta), sin(la), cos(la) * sin(ta))
			nv = (nv + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * j * 0.5).normalized()
			planes.append([nv, 1.0 + rng.randf_range(-1.0, 1.0) * j * 0.5])
	for i in d.cuts:
		var nv := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1.0), rng.randf_range(-1, 1)).normalized()
		planes.append([nv, 1.0 - d.cut_depth * rng.randf_range(0.4, 1.0)])
	return planes
