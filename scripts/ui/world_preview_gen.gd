extends "res://scripts/dungeon/dungeon.gd"
# Превью мира: тот же генератор, что строит настоящий мир, но только первая половина (_gen_surface_cells) — биомы и высоты по клеткам,
# без дорог, деревьев и построек. В сцену не добавляется, считается в фоновом потоке. Рисует — scripts/ui/world_preview.gd.

var pv_wd: WorldDef

func _wdef() -> WorldDef:
	return pv_wd

func _nature() -> bool:
	return false

## w — настройки мира (Game.apply_world_opts или Game.land_apply). Возвращает картинки и числа для world_preview.gd
func make(w: WorldDef) -> Dictionary:
	pv_wd = w
	MAP_W = w.size_cells
	MAP_H = MAP_W
	surf_loc = {"seed": w.world_seed}
	gen_rng.seed = w.world_seed
	_sb_cache = []
	_zone_cache = []
	pool_map = PackedByteArray()
	pool_map.resize(MAP_W * MAP_H)
	var rock := _gen_surface_cells()
	var bs := _surf_biomes()
	# уступы — как во второй половине, но по клеткам
	var fh := floor_h
	var wl := w.water_level
	var led_p := w.peak_ledge
	var led_c := w.cliff_height
	var snow := w.peak_snow
	var led_m := w.mountain_ledge
	var plat := _plat_e
	var ph := w.plateau_height
	var col := PackedColorArray()
	var cliff := PackedColorArray()
	for b: SurfaceBiomeDef in bs:
		col.append(b.grass_color)
		cliff.append(b.cliff_color)
	var bm := surf_bmap
	var out := _par(MAP_H, func(y0: int, y1: int) -> Array:
		var h := fh.slice(y0 * MAP_W, y1 * MAP_W)
		var px := PackedByteArray()
		px.resize(h.size() * 4)
		var ht := PackedFloat32Array()
		ht.resize(h.size() * 2)
		var num := PackedInt32Array()
		num.resize(col.size())
		for i in h.size():
			var q := y0 * MAP_W + i
			var r := rock[q]
			var c := col[bm[q]]
			if not plat.is_empty() and plat[q] > -PLAT_EDGE:
				var p := _plat_at((i % MAP_W + 0.5) * CELL, (q / MAP_W + 0.5) * CELL)
				h[i] += ph * ((p.w if plat[q] > p.y else 0.0) + (1.0 - p.w if plat[q] > p.z else 0.0))
			if r > 0.0 and r < 7.0:
				var tier := led_p if r > 3.0 else led_c * (led_m if r > 1.0 else 1.0)
				if h[i] > wl + 0.5 + tier:
					h[i] = lerpf(h[i], floorf(h[i] / tier) * tier, minf(r, 1.0))
			if snow > 0.0 and r > 3.0 and r < 7.0 and h[i] > snow:
				c = Color(0.93, 0.95, 1.0)
			if h[i] < wl:
				px[i * 4 + 3] = 0
			else:
				num[bm[q]] += 1
				px[i * 4 + 3] = 255
			px[i * 4] = int(clampf(c.r, 0.0, 1.0) * 255.0)
			px[i * 4 + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
			px[i * 4 + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
			var m := roundf(h[i])     # высота в двух числах: метры и остаток — так она точна и в половинной точности
			ht[i * 2] = m
			ht[i * 2 + 1] = h[i] - m
		return [h, px, num, ht])
	var hh := PackedFloat32Array()
	var pp := PackedByteArray()
	var tt := PackedFloat32Array()
	var part := {}
	var all := 0
	for p: Array in out:
		hh.append_array(p[0])
		pp.append_array(p[1])
		tt.append_array(p[3])
		for i in bs.size():
			part[i] = int(part.get(i, 0)) + p[2][i]
			all += p[2][i]
	var bio: Array = []
	for i in bs.size():
		if part[i] == 0:
			continue
		var same := bio.filter(func(b: Dictionary) -> bool: return b["title"] == bs[i].title)   # дом может стоять двумя записями
		if same.is_empty():
			bio.append({"title": bs[i].title, "color": bs[i].grass_color, "part": float(part[i]) / float(maxi(all, 1))})
		else:
			same[0]["part"] += float(part[i]) / float(maxi(all, 1))
	bio.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["part"] > b["part"])
	var st := Vector2(village_cell)
	if not glades.is_empty() and (_bsn_on() or w.start_field_r > 0.0):
		st = Vector2(glades[0].x, glades[0].y)
	var top := -INF
	for v in hh:
		top = maxf(top, v)
	var places: Array = []       # [где, название] — подписи над большими местами
	for s: Array in bsn_sites if _bsn_on() else []:
		if s.size() < 5:
			places.append([s[0], bs[s[1]].title])
	if _bsn_on() and not bsn_sites.is_empty() and bsn_sites[0].size() > 4:   # большие земли: одна подпись на землю, ближе к её середине
		var mid := {}
		for s: Array in bsn_sites:
			var m: Array = mid.get_or_add(s[3], [Vector2.ZERO, 0, ""])
			m[0] += s[0] as Vector2
			m[1] += 1
			m[2] = tr(bs[s[1]].title) + (" " + tr("(плато)") if s[4] == 1 else "")
		for k: int in mid:
			places.append([mid[k][0] / float(mid[k][1]), mid[k][2]])
	var himg := Image.create_from_data(MAP_W, MAP_W, false, Image.FORMAT_RGF, tt.to_byte_array())
	himg.convert(Image.FORMAT_RGH)
	return {"w": MAP_W, "h": hh, "img_h": himg, "img_c": Image.create_from_data(MAP_W, MAP_W, false, Image.FORMAT_RGBA8, pp), "biomes": bio,
		"places": places, "village": village_cell, "start": st, "water": wl, "top": top, "ocean": w.ocean, "trees": _pv_trees(hh)}

# деревья конусами: столько, сколько биом просит, без рощ и просек. Числа для MultiMesh: поворот с местом (12) и цвет (4)
func _pv_trees(hh: PackedFloat32Array) -> PackedFloat32Array:
	var wd := pv_wd
	var rng := RandomNumberGenerator.new()
	rng.seed = wd.world_seed
	var ch := PackedFloat32Array()
	var lf := PackedColorArray()
	for b: SurfaceBiomeDef in _surf_biomes():
		ch.append(b.tree_chance if not b.trees.is_empty() else 0.0)
		lf.append(b.tree_leaf if b.tree_recolor or b.trees.is_empty() else (b.trees[0] as TreeDef).leaf)
	var out := PackedFloat32Array()
	for i in mini(int(MAP_W * MAP_H * 0.05), 60000):
		var x := rng.randi_range(2, MAP_W - 3)
		var y := rng.randi_range(2, MAP_H - 3)
		var q := y * MAP_W + x
		var b := surf_bmap[q]
		if rng.randf() * 0.05 > ch[b] or hh[q] < wd.water_level + 0.5 or absf(hh[q] - hh[q + 1]) + absf(hh[q] - hh[q + MAP_W]) > 2.5:
			continue
		var open := false
		for g: Vector3 in glades:
			open = open or Vector2(g.x - x, g.y - y).length_squared() < g.z * g.z
		if open and rng.randf() > wd.glade_trees:
			continue
		var s := rng.randf_range(0.7, 1.3)
		var c := lf[b].lightened(rng.randf() * 0.15)
		out.append_array([s, 0.0, 0.0, (x + 0.5 - MAP_W * 0.5) * CELL, 0.0, s, 0.0, hh[q], 0.0, 0.0, s, (y + 0.5 - MAP_H * 0.5) * CELL, c.r, c.g, c.b, 1.0])
	return out
