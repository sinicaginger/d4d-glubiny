extends "res://scripts/dungeon/12i2_growth.gd"
# МАЗУТНЫЕ ОЗЁРА И ОЧИСТИТЕЛЬ. Озёра — config/oil_lakes/*.tres (OilLakeDef), очиститель и его галочка — config/cleaner.tres
# (CleanerDef), всё разом выключить — world.tres → «Места на карте» → «Мазутные озёра».
# Порядок: найти насос по трубе → закрыть вентиль (E) → отмыть озеро струёй → вода живая. Без очистителя озеро после вентиля светлеет само.
# Где лежит мазут, помнит картинка mask (клетка OIL_PX м, 255 — мазут): по ней рисуются вода, земля и трава, по ней же герой вязнет.
# Сделанное хранится в герое (poi_done): "ov:x,y" — вентиль закрыт, "oil:x,y" — озеро чистое; отмытое наполовину — sv героя, "oil".

const OIL_PX := 0.5
const OIL_FIRE := 1.5            # клетка огня, м
const OIL_FLAMES := 160
const CLEANER_FILE := "res://config/cleaner.tres"

var oil_lakes: Array = []        # {key, vkey, def, cell, o (середина, y — уровень воды), n, half, base, mask, img, tex, sum0, sum, closed, done, pump, pipe, …}
var cleaner_have := false        # очиститель у героя
var cleaner_out := false         # и сейчас в руках
var _oil_saved := {}             # ключ озера → сжатая картинка недомытого
var _oil_gpu := ""               # какое озеро сейчас у видеокарты
var _oil_t := 0.0
var _oil_slow_t := 0.0
var _oil_hit_t := 0.0
var _oil_burn_t := 0.0
var _oil_heal_said := false
var _oil_spraying := false
var _oil_last := Vector3.INF     # куда струя попала в прошлый раз
var _oil_sel := -1               # что было в руке, когда достали очиститель
var _oil_jet: CPUParticles3D
var _oil_mist: CPUParticles3D
var _oil_gun: Node3D
var _oil_tank: Node3D
var _oil_lbl: Label
var _cleaner_d: CleanerDef
var _cleaner_md := ""

func _cleaner() -> CleanerDef:
	if _cleaner_d == null:
		_cleaner_d = load(CLEANER_FILE) as CleanerDef if ResourceLoader.exists(CLEANER_FILE) else CleanerDef.new()
	return _cleaner_d

func _oil_defs() -> Array:
	return _dir_res("res://config/oil_lakes/").filter(func(r: Resource) -> bool: return r is OilLakeDef and (r as OilLakeDef).enabled and (r as OilLakeDef).count > 0)

# ───── СОХРАНЕНИЕ ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	for p: Dictionary in oil_lakes:
		_oil_saved.erase(p["key"])
		if not bool(p["done"]) and float(p["sum"]) < float(p["sum0"]) * 0.995:
			_oil_saved[p["key"]] = Marshalls.raw_to_base64((p["mask"] as PackedByteArray).compress(FileAccess.COMPRESSION_ZSTD))
	h["oil"] = {"gun": cleaner_have, "m": _oil_saved.duplicate()}

func _hero_load() -> void:
	super()
	oil_lakes = []
	cleaner_out = false
	var hs: Variant = sv.get("heroes")
	var w: Variant = (hs as Dictionary).get(_hero_id(), {}) if hs is Dictionary else {}
	var s: Dictionary = (w as Dictionary).get("oil", {}) if w is Dictionary else {}
	cleaner_have = bool(s.get("gun", false))
	_oil_saved = (s.get("m", {}) as Dictionary).duplicate()

# ───── РАССТАНОВКА (после дорог, заправок и захваченных мест, до деревьев) ─────

func _surf_captured() -> void:
	super()
	oil_lakes = []
	_oil_gpu = "-"
	_oil_to_gpu({})
	if not _wdef().on_oil_lakes:
		return
	var rng := RandomNumberGenerator.new()   # свой: остальной мир от озёр не сдвигается
	rng.seed = hash("oil") + int(surf_loc.get("seed", 1))
	for d: OilLakeDef in _oil_defs():
		for k in d.count:
			var sp := _oil_spot(d, rng)
			if sp.is_empty():
				sp = _oil_spot(d, rng, true)
			if sp.is_empty():
				push_warning("Озеро «%s»: в этом мире для него нет подходящего места (home_from–home_to)" % d.title)
				break
			_oil_make(d, sp, rng)
	print("Мазутные озёра: ", oil_lakes.size(), oil_lakes.map(func(p: Dictionary) -> String: return " %s, до дороги %d м" % [p["cell"], int(p["road_d"])]))

# середины дорог, с которых озеро должно быть видно: шоссе, а нет его — любые дороги
func _oil_roads() -> PackedVector2Array:
	var out := PackedVector2Array()
	var hw: Variant = get("surf_highway")
	var lines: Array = [hw] if hw is PackedVector2Array and not (hw as PackedVector2Array).is_empty() else surf_road_pts
	for l: PackedVector2Array in lines:
		for i in range(0, l.size(), 8):
			out.append(l[i])
	return out

# easy — вторая попытка в тесном мире: можно дальше от дома, ближе к другим местам и на склоне покруче
func _oil_spot(d: OilLakeDef, rng: RandomNumberGenerator, easy := false) -> Dictionary:
	var roads := _oil_roads() if d.by_road else PackedVector2Array()
	var busy: Array = _busy_cells()
	for m: Dictionary in captured_places + oil_lakes:
		busy.append(m["cell"])
	for cv: Dictionary in surf_caves:
		busy.append(cv["cell"])
	var home := _cc(village_cell)
	var push := maxf(0.0, _home_far(maxf(_wdef().places_home, _tale_far())) - d.home_from)   # world.tres → «Как далеко от деревни»
	var from := d.home_from + push
	var far := maxf(d.home_from, d.home_to) * (1.5 if easy else 1.0) + push
	var clear := int(ceil((d.radius + (7.0 if easy else 11.0)) / CELL))
	var lim := clear + 4
	var best := {}
	var bs := INF
	for t in 900:
		Loading.tick()
		var q := Vector2.ZERO
		if not roads.is_empty() and t < 700:
			q = roads[rng.randi() % roads.size()] + Vector2.from_angle(rng.randf() * TAU) * (d.radius + rng.randf_range(14.0, 34.0))
		else:
			q = Vector2(home.x, home.z) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(from, far)
		var hd := q.distance_to(Vector2(home.x, home.z))
		var c := _cell_of(Vector3(q.x, 0, q.y))
		if hd < from or hd > far or c.x < lim or c.y < lim or c.x >= MAP_W - lim or c.y >= MAP_H - lim or not _reach(c) or not _surf_far(c, busy, (d.radius + (16.0 if easy else 30.0)) / CELL):
			continue
		if wild_cell.x >= 0 and Vector2(c - wild_cell).length() * CELL < d.radius + 18.0:
			continue
		var lo := INF
		var hi := -INF
		var ok := true
		for y in range(-clear, clear + 1, 2):
			for x in range(-clear, clear + 1, 2):
				if not ok or Vector2(x, y).length() > float(clear):
					continue
				var n := c + Vector2i(x, y)
				if not _oil_free(n):
					ok = false
				lo = minf(lo, _fh(n))
				hi = maxf(hi, _fh(n))
		if not ok or lo < _wdef().water_level + 0.8:
			continue
		var h := (lo + hi) * 0.5
		var rd := 999.0
		var near := Vector2.ZERO
		for r: Vector2 in roads:
			var dd := r.distance_squared_to(q)
			if dd < rd * rd:
				rd = sqrt(dd)
				near = r
		var sc := (hi - lo) + (hd - from) * 0.015 + (maxf(0.0, rd - d.radius - 30.0) * 0.1 if not roads.is_empty() else 0.0)
		if not roads.is_empty() and rd < 200.0:   # с дороги видна вода до середины: ни бугор, ни берег её не закрывают
			var eye := _surf_raw(near.x, near.y) + 2.4
			var shore := 1.0 - (d.radius + 1.0) / rd
			for k in range(1, 6):
				var f := shore * float(k) / 6.0
				var m := near.lerp(q, f)
				if _surf_raw(m.x, m.y) > lerpf(eye, h - 0.45, f):
					sc += 2.0
			sc += clampf((h + 0.1 - lerpf(eye, h - 0.45, shore)) * 3.0, 0.0, 6.0)
		if sc >= bs or hi - lo > (13.0 if easy else 9.0):
			continue
		var pump := _oil_pump_spot(d, q, h, near if rd < 200.0 else Vector2.INF)
		if pump == Vector2.INF:
			continue
		bs = sc
		best = {"at": q, "cell": c, "h": h, "pump": pump, "road_d": rd}
		if bs < 1.2:
			break
	return best

func _oil_free(n: Vector2i) -> bool:
	return _inb(n.x, n.y) and _walk(n) and pool_map[_idx(n.x, n.y)] == 0 and surf_road[_idx(n.x, n.y)] == 0 and not surf_props.has(n) and not sw_cells.has(n)

# насос — подальше от дороги: его не видно, пока не пойдёшь вдоль трубы
func _oil_pump_spot(d: OilLakeDef, q: Vector2, h: float, road: Vector2) -> Vector2:
	var best := Vector2.INF
	var bs := INF
	var ln := maxf(d.pipe_length, d.radius + 12.0)
	var clear := _home_far(maxf(_wdef().places_home, _tale_far()))
	for k in 24:
		var dir := Vector2.from_angle(TAU * float(k) / 24.0)
		var at := q + dir * ln
		var ok := _home_ok(_cell_of(Vector3(at.x, 0, at.y)), clear)
		for y in range(-2, 3):
			for x in range(-2, 3):
				var n := _cell_of(Vector3(at.x, 0, at.y)) + Vector2i(x, y)
				ok = ok and _oil_free(n) and _reach(n) and n.x > 6 and n.y > 6 and n.x < MAP_W - 7 and n.y < MAP_H - 7
		var bend := 0.0
		var i := d.radius + 2.0
		while ok and i < ln:
			var m := q + dir * i
			ok = _oil_free(_cell_of(Vector3(m.x, 0, m.y)))
			bend = maxf(bend, absf(_surf_raw(m.x, m.y) - h))
			i += 2.0
		if not ok:
			continue
		var sc := bend + absf(_surf_raw(at.x, at.y) - h) * 0.5
		if road != Vector2.INF:
			sc += dir.dot((road - q).normalized()) * 4.0
		if sc < bs:
			bs = sc
			best = at
	return best if bs < 11.0 else Vector2.INF

# берег не круглый: радиус в эту сторону
func _oil_r(p: Dictionary, a: float) -> float:
	return (p["def"] as OilLakeDef).radius * (1.0 + 0.13 * sin(a * 2.0 + float(p["ph"])) + 0.07 * sin(a * 3.0 + float(p["ph"]) * 2.3))

func _oil_make(d: OilLakeDef, sp: Dictionary, rng: RandomNumberGenerator) -> void:
	var c: Vector2i = sp["cell"]
	var q: Vector2 = sp["at"]
	var o := Vector3(q.x, float(sp["h"]) - 0.45, q.y)
	var id := "%s:%d" % [_poi_key(c), 0]
	var key := "oil:" + _poi_key(c)
	var vkey := "ov:" + _poi_key(c)
	var p := {"key": key, "vkey": vkey, "id": id, "def": d, "cell": c, "o": o, "ph": rng.randf() * TAU, "road_d": sp["road_d"],
		"done": poi_done.has(key), "closed": poi_done.has(vkey) or poi_done.has(key), "wave": 0.0, "wave_at": q, "wave_v": 14.0, "near": false,
		"lvl": _land_level(c), "fire": {}, "ash": {}, "mob_t": 4.0, "woke": poi_done.has(vkey), "row": 0, "dirty": true}
	_oil_dig(p)
	_oil_mask(p, rng)
	oil_lakes.append(p)
	surf_marks.append({"cell": c, "kind": "oil", "poi": key, "oil": p, "always": d.on_map, "radius": int(d.radius / CELL) + 2})
	_oil_water(p)
	_oil_pump(p, sp["pump"])
	_oil_stones(p)
	_oil_life(p)
	_oil_flames(p)

# чаша, берег и камни посередине
func _oil_dig(p: Dictionary) -> void:
	var d: OilLakeDef = p["def"]
	var o: Vector3 = p["o"]
	var ext := d.radius * 1.2 + 12.0
	var i0 := maxi(0, int((o.x - ext) / HM_RES))
	var i1 := mini(surf_hn - 1, int((o.x + ext) / HM_RES) + 1)
	var j0 := maxi(0, int((o.z - ext) / HM_RES))
	var j1 := mini(surf_hn - 1, int((o.z + ext) / HM_RES) + 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var v := Vector2(float(i) * HM_RES - o.x, float(j) * HM_RES - o.z)
			var r := _oil_r(p, v.angle())
			var ds := v.length()
			var was := surf_hm[j * surf_hn + i]
			var h := 0.0
			if ds < r:
				h = o.y - d.depth * smoothstep(0.0, 1.0, (r - ds) / (d.radius * 0.6)) - 0.03
				h = maxf(h, lerpf(o.y - 0.55, h, smoothstep(2.6, 5.2, ds)))   # старые камни: стоишь по колено
			else:
				h = lerpf(o.y + 0.5 * smoothstep(0.0, 1.0, (ds - r) / 3.0), was, smoothstep(3.0, 13.0, ds - r))
			surf_hm[j * surf_hn + i] = h
	var ce := int(ext / CELL) + 1
	for y in range(-ce, ce + 1):
		for x in range(-ce, ce + 1):
			var n: Vector2i = (p["cell"] as Vector2i) + Vector2i(x, y)
			if not _inb(n.x, n.y):
				continue
			var fc := _cc(n)
			var idx := _idx(n.x, n.y)
			var h2 := _surf_raw(fc.x, fc.z)
			floor_h[idx] = h2
			var v2 := Vector2(fc.x - o.x, fc.z - o.z)
			var r2 := _oil_r(p, v2.angle())
			if v2.length() < r2 + 3.0:
				surf_props[n] = "oil"
				if h2 < o.y - 0.1 and v2.length() < r2:
					pool_map[idx] = 1
					liquid_lvl[n] = o.y

func _oil_mask(p: Dictionary, rng: RandomNumberGenerator) -> void:
	var d: OilLakeDef = p["def"]
	var o: Vector3 = p["o"]
	var half := ceilf(d.radius * 1.2 * maxf(d.stain, 1.0)) + 2.0
	var n := int(half * 2.0 / OIL_PX)
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.13
	var base := PackedByteArray()
	base.resize(n * n)
	var sum := 0.0
	for y in n:
		for x in n:
			var v := Vector2((float(x) + 0.5) * OIL_PX - half, (float(y) + 0.5) * OIL_PX - half)
			var r := _oil_r(p, v.angle())
			var ds := v.length()
			var k := 1.0
			if ds > r:
				var f := (ds - r) / maxf(0.01, r * (d.stain - 1.0))   # по берегу мазут расползся языками
				k = clampf(1.25 - f * 1.35 + nz.get_noise_2d(v.x, v.y) * 1.1 * minf(1.0, f * 3.0), 0.0, 1.0) if f < 1.0 else 0.0
				k = smoothstep(0.25, 0.75, k)
			base[y * n + x] = int(k * 255.0)
			sum += float(base[y * n + x])
	var mask := base.duplicate()
	if bool(p["done"]):
		mask.fill(0)
	elif _oil_saved.has(p["key"]):
		var raw := Marshalls.base64_to_raw(String(_oil_saved[p["key"]])).decompress(n * n, FileAccess.COMPRESSION_ZSTD)
		if raw.size() == n * n:
			mask = raw
	p["n"] = n
	p["half"] = half
	p["base"] = base
	p["mask"] = mask
	p["sum0"] = maxf(1.0, sum)
	p["o2"] = Vector2(o.x, o.z)
	_oil_recount(p)
	p["img"] = Image.create_from_data(n, n, false, Image.FORMAT_L8, mask)
	p["tex"] = ImageTexture.create_from_image(p["img"])

func _oil_recount(p: Dictionary) -> void:
	var s := 0.0
	for v: int in p["mask"] as PackedByteArray:
		s += float(v)
	p["sum"] = s

# сколько отмыто, 0..1
func _oil_share(p: Dictionary) -> float:
	return clampf(1.0 - float(p["sum"]) / float(p["sum0"]), 0.0, 1.0)

func _oil_water(p: Dictionary) -> void:
	var d: OilLakeDef = p["def"]
	var o: Vector3 = p["o"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var na := 64
	var rings := [0.0, 0.2, 0.4, 0.55, 0.7, 0.82, 0.92, 1.0]
	for ri: float in rings:
		for a in na:
			var ang := TAU * float(a) / float(na)
			var v := Vector2.from_angle(ang) * (_oil_r(p, ang) + 0.35) * ri
			st.set_normal(Vector3.UP)
			st.set_color(Color(clampf((o.y - _surf_raw(o.x + v.x, o.z + v.y)) / d.depth, 0.0, 1.0), 0, 0))
			st.add_vertex(Vector3(v.x, 0, v.y))
	for r in rings.size() - 1:
		for a in na:
			var a2 := (a + 1) % na
			for i: int in [r * na + a, r * na + a2, (r + 1) * na + a, r * na + a2, (r + 1) * na + a2, (r + 1) * na + a]:
				st.add_index(i)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = o
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/oil_lake.gdshader")
	m.set_shader_parameter("mask", p["tex"])
	m.set_shader_parameter("box", Vector4(o.x, o.z, p["half"], 0))
	m.set_shader_parameter("water", d.water)
	m.set_shader_parameter("shore", d.water_shore)
	m.set_shader_parameter("oil", d.oil)
	m.set_shader_parameter("rainbow", d.rainbow)
	m.set_shader_parameter("depth_m", d.depth)
	_water_add(m)   # отмытая вода — как во всех озёрах (config/water.tres)
	mi.material_override = m
	world_root.add_child(mi)

# ── насос, труба, вентиль ──
func _oil_pump(p: Dictionary, q: Vector2) -> void:
	var d: OilLakeDef = p["def"]
	var o: Vector3 = p["o"]
	var h := _surf_raw(q.x, q.y)
	_surf_flatten(Rect2(q - Vector2(3.4, 3.4), Vector2(6.8, 6.8)), h, 4.0)
	var pc := _cell_of(Vector3(q.x, 0, q.y))
	for y in range(-4, 5):
		for x in range(-4, 5):
			var n := pc + Vector2i(x, y)
			if _inb(n.x, n.y):
				var fc := _cc(n)
				floor_h[_idx(n.x, n.y)] = _surf_raw(fc.x, fc.z)
				if maxi(absi(x), absi(y)) <= 2:
					surf_props[n] = "oil"
	var m := Vector3(q.x, h, q.y)
	var to := Vector2(o.x - q.x, o.z - q.y)
	var fw := Vector3(signf(to.x), 0, 0) if absf(to.x) > absf(to.y) else Vector3(0, 0, signf(to.y))   # лицом к озеру
	var sd := Vector3(fw.z, 0, -fw.x)
	p["pump"] = m
	_vox_begin()
	_rl_as("stone")
	_tbox(m, fw, sd, Vector3(-3.0, -0.5, -2.8), Vector3(3.0, 0.14, 2.8), Color(0.42, 0.42, 0.43))
	_rl_as("metal")
	# бак
	_tbox(m, fw, sd, Vector3(-2.6, 0.1, -2.4), Vector3(-0.6, 2.7, -0.4), d.paint.darkened(0.25), true)
	for y: float in [0.5, 1.4, 2.3]:
		_tbox(m, fw, sd, Vector3(-2.68, y, -2.48), Vector3(-0.52, y + 0.14, -0.32), d.metal.darkened(0.2))
	_tbox(m, fw, sd, Vector3(-1.9, 2.7, -1.7), Vector3(-1.5, 4.6, -1.3), d.metal.darkened(0.3))
	# стойка качалки
	for s: float in [-0.35, 0.35]:
		_tbox(m, fw, sd, Vector3(1.4 + s - 0.1, 0.1, -0.5), Vector3(1.4 + s + 0.1, 2.75, -0.2), d.metal)
		_tbox(m, fw, sd, Vector3(1.4 + s - 0.1, 0.1, 0.2), Vector3(1.4 + s + 0.1, 2.75, 0.5), d.metal)
	_tbox(m, fw, sd, Vector3(0.95, 0.1, -2.3), Vector3(1.85, 1.1, -1.2), d.metal.darkened(0.15), true)
	_tbox(m, fw, sd, Vector3(1.2, 0.1, 1.5), Vector3(1.6, 0.9, 1.9), d.metal.darkened(0.3))
	# труба по земле на опорах, конец висит над водой
	var dir := to.normalized()
	var a0 := m + Vector3(dir.x, 0, dir.y) * 2.2
	a0.y = h + 0.85
	var pts: Array[Vector3] = [a0]
	var ln := to.length()
	var r := _oil_r(p, (-dir).angle())
	var x2 := 4.5
	while x2 < ln - r + 1.0:
		var g := m + Vector3(dir.x, 0, dir.y) * x2
		var gy := _surf_raw(g.x, g.z)
		pts.append(Vector3(g.x, maxf(gy + 0.75, o.y + 1.15), g.z))
		_vox_box(Vector3(g.x - 0.12, gy - 0.4, g.z - 0.12), Vector3(g.x + 0.12, pts[-1].y, g.z + 0.12), d.metal.darkened(0.25))
		x2 += 3.6
	var end := Vector3(o.x, 0, o.z) - Vector3(dir.x, 0, dir.y) * (r - 2.0)
	end.y = o.y + 1.15
	pts.append(end)
	for i in pts.size() - 1:
		_cap_strut(pts[i], pts[i + 1], 0.46, d.paint.darkened(0.35) if i % 2 == 0 else d.metal)
	_rl_as()
	_vox_flush()
	var body := StaticBody3D.new()
	world_root.add_child(body)
	for i in pts.size() - 1:
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.5, 0.5, pts[i].distance_to(pts[i + 1]))
		var cs := CollisionShape3D.new()
		cs.shape = bx
		cs.transform = Transform3D(Basis(), (pts[i] + pts[i + 1]) * 0.5).looking_at(pts[i + 1], Vector3.UP)
		body.add_child(cs)
	_static_box(m, Vector3(6.0 if absf(sd.x) > 0.5 else 5.6, 0.28, 5.6 if absf(sd.x) > 0.5 else 6.0))
	p["pipe"] = pts
	p["mouth"] = end
	# качалка: коромысло кивает, пока вентиль открыт
	var beam := Node3D.new()
	beam.position = m + sd * 1.4 + Vector3(0, 2.95, 0)
	beam.rotation.y = atan2(fw.x, fw.z)
	world_root.add_child(beam)
	_mesh_box(beam, Vector3(0, 0, 0), Vector3(0.34, 0.4, 4.4), d.paint)
	_mesh_box(beam, Vector3(0, -0.35, 2.15), Vector3(0.5, 1.2, 0.5), d.metal.darkened(0.2))
	_mesh_box(beam, Vector3(0, -0.2, -1.95), Vector3(0.8, 0.9, 0.7), d.metal.darkened(0.35))
	p["beam"] = beam
	p["lamp"] = _mesh_box(world_root, m - sd * 1.7 - fw * 1.5 + Vector3(0, 4.75, 0), Vector3.ONE * 0.36, d.glow, 3.0)
	var l := OmniLight3D.new()
	l.light_color = d.glow
	l.omni_range = 11.0
	l.light_energy = 1.6
	l.position = m + fw * 1.2 + Vector3(0, 3.2, 0)
	world_root.add_child(l)
	p["light"] = l
	# вентиль: красное колесо на трубе
	var vm := a0 + Vector3(dir.x, 0, dir.y) * 0.5
	var wheel := Node3D.new()
	wheel.position = vm + Vector3(0, 0.75, 0)
	world_root.add_child(wheel)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.3
	tm.outer_radius = 0.42
	var ti := MeshInstance3D.new()
	ti.mesh = tm
	ti.material_override = _mat(Color(0.85, 0.12, 0.08))
	wheel.add_child(ti)
	_mesh_box(wheel, Vector3.ZERO, Vector3(0.72, 0.06, 0.08), Color(0.85, 0.12, 0.08))
	_mesh_box(wheel, Vector3.ZERO, Vector3(0.08, 0.06, 0.72), Color(0.85, 0.12, 0.08))
	_mesh_box(world_root, vm + Vector3(0, 0.4, 0), Vector3(0.14, 0.75, 0.14), d.metal.lightened(0.1))
	p["wheel"] = wheel
	# струя мазута из трубы
	var cy := CylinderMesh.new()
	cy.top_radius = 0.2
	cy.bottom_radius = 0.34
	cy.height = 1.3
	var ji := MeshInstance3D.new()
	ji.mesh = cy
	var jm := _mat(d.oil)
	jm.roughness = 0.12
	ji.material_override = jm
	ji.position = end + Vector3(dir.x, 0, dir.y) * 0.1 + Vector3(0, -0.6, 0)
	world_root.add_child(ji)
	p["flow"] = ji
	var sm := CPUParticles3D.new()
	sm.amount = 46
	sm.lifetime = 9.0
	sm.position = m - sd * 1.7 - fw * 1.5 + Vector3(0, 4.7, 0)
	sm.direction = Vector3(0.25, 1, 0)
	sm.spread = 9.0
	sm.gravity = Vector3(0.12, 0.1, 0)
	sm.initial_velocity_min = 1.8
	sm.initial_velocity_max = 2.5
	sm.scale_amount_min = 1.2
	sm.scale_amount_max = 3.2
	var grow := Curve.new()   # столб чёрного дыма виден с дороги
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(0.6, 1.0))
	grow.add_point(Vector2(1, 0.0))
	sm.scale_amount_curve = grow
	sm.preprocess = 9.0
	var sp := SphereMesh.new()
	sp.radius = 0.28
	sp.height = 0.56
	sp.radial_segments = 8
	sp.rings = 4
	sm.mesh = sp
	var smm := _mat(Color(0.06, 0.055, 0.06, 0.45))
	smm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material_override = smm
	world_root.add_child(sm)
	p["smoke"] = sm
	if not bool(p["closed"]):
		var it := {"kind": "oil", "part": "valve", "lake": p, "pos": wheel.position, "node": wheel}
		interacts.append(it)
		p["it"] = it
	p["rack"] = Transform3D(Basis(), Vector3(m.x, h + 0.14, m.z) + sd * 1.0 + fw * 2.1)
	_oil_rack(p)
	_oil_pump_show(p)

# ящик с очистителем у насоса
func _oil_rack(p: Dictionary) -> void:
	if not _cleaner().enabled or _cleaner_has():
		return
	var rack := Node3D.new()
	rack.transform = p["rack"]
	world_root.add_child(rack)
	_mesh_box(rack, Vector3(0, 0.25, 0), Vector3(1.1, 0.5, 0.7), Color(0.45, 0.33, 0.2))
	var g := _cleaner_model(true)
	g.position = Vector3(0, 0.72, 0)
	g.rotation = Vector3(0, 0.6, 0)
	rack.add_child(g)
	interacts.append({"kind": "oil", "part": "cleaner", "lake": p, "pos": rack.position + Vector3(0, 0.8, 0), "node": g})

func _oil_racks_off() -> void:
	for i in range(interacts.size() - 1, -1, -1):
		if String(interacts[i]["kind"]) == "oil" and String(interacts[i]["part"]) == "cleaner":
			(interacts[i]["node"] as Node3D).queue_free()
			interacts.remove_at(i)
	if String(cur_interact.get("kind", "")) == "oil":
		cur_interact = {}

func _oil_pump_show(p: Dictionary) -> void:
	var on := not bool(p["closed"])
	(p["flow"] as Node3D).visible = on
	(p["smoke"] as CPUParticles3D).emitting = on
	(p["light"] as Node3D).visible = on
	(p["lamp"] as MeshInstance3D).material_override = _mat((p["def"] as OilLakeDef).glow, 3.0) if on else _mat(Color(0.1, 0.1, 0.11))

# старые камни посреди озера: под мазутом видны только верхушки
func _oil_stones(p: Dictionary) -> void:
	var o: Vector3 = p["o"]
	_vox_begin()
	_rl_as("stone")
	var st := Color(0.62, 0.62, 0.56)
	_vox_box(o + Vector3(-1.9, -1.4, -1.9), o + Vector3(1.9, -0.5, 1.9), st.darkened(0.12))
	var i := 0
	for s: Vector2 in [Vector2(-2.6, -2.6), Vector2(2.6, -2.6), Vector2(2.6, 2.6), Vector2(-2.6, 2.6)]:
		var top: float = [2.3, 1.1, 1.9, 0.35][i]
		var m := o + Vector3(s.x, 0, s.y)
		_vox_box(m + Vector3(-0.5, -1.6, -0.5), m + Vector3(0.5, -0.35, 0.5), st.darkened(0.2))
		_vox_box(m + Vector3(-0.34, -0.4, -0.34), m + Vector3(0.34, top, 0.34), st)
		if top > 1.5:
			_vox_box(m + Vector3(-0.48, top, -0.48), m + Vector3(0.48, top + 0.24, 0.48), st.lightened(0.08))
		_static_box(m + Vector3(0, (top - 1.6) * 0.5, 0), Vector3(0.75, top + 1.6, 0.75))
		i += 1
	_rl_as()
	_vox_flush()
	_static_box(o + Vector3(0, -0.95, 0), Vector3(3.8, 0.9, 3.8))

# рыбки, кувшинки, светлячки: видны, когда озеро чистое
func _oil_life(p: Dictionary) -> void:
	var d: OilLakeDef = p["def"]
	var o: Vector3 = p["o"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p["key"])
	var root := Node3D.new()
	root.position = o
	world_root.add_child(root)
	p["life"] = root
	var fm := PrismMesh.new()
	fm.size = Vector3(0.1, 0.55, 0.2)
	var fish := _oil_swarm(root, d.fish, fm, 0, Color(1.0, 0.55, 0.25), 0.15)
	for i in d.fish:
		fish.multimesh.set_instance_transform(i, Transform3D())
		fish.multimesh.set_instance_custom_data(i, Color(rng.randf_range(0.42, 0.78) * d.radius, rng.randf(), rng.randf_range(0.1, 0.22) * (1.0 if rng.randf() < 0.6 else -1.0), rng.randf_range(-0.55, -0.22)))
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.09
	sm.radial_segments = 6
	sm.rings = 3
	var ff := _oil_swarm(root, d.fireflies, sm, 1, Color(0.85, 1.0, 0.45), 6.0)
	for i in d.fireflies:
		ff.multimesh.set_instance_transform(i, Transform3D())
		ff.multimesh.set_instance_custom_data(i, Color(rng.randf_range(0.2, 1.35) * d.radius, rng.randf(), rng.randf_range(-0.08, 0.08), rng.randf_range(0.6, 2.6)))
	p["flies"] = ff
	var pads := Node3D.new()
	root.add_child(pads)
	for i in d.lilies:
		var a := rng.randf() * TAU
		var at := Vector2.from_angle(a) * _oil_r(p, a) * rng.randf_range(0.66, 0.93)
		var pad := Node3D.new()
		pad.position = Vector3(at.x, 0.03, at.y)
		pad.rotation.y = rng.randf() * TAU
		pad.scale = Vector3.ONE * rng.randf_range(0.7, 1.3)
		pads.add_child(pad)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.42
		cm.bottom_radius = 0.38
		cm.height = 0.04
		cm.radial_segments = 14
		cm.rings = 1
		var pi := MeshInstance3D.new()
		pi.mesh = cm
		pi.material_override = _mat(Color(0.2, 0.5, 0.22))
		pad.add_child(pi)
		if rng.randf() < 0.6:
			for k in 6:
				var pt := _mesh_box(pad, Vector3.ZERO, Vector3(0.1, 0.05, 0.24), Color(1.0, 0.72, 0.86), 0.1)
				pt.transform = Transform3D(Basis(Vector3.UP, TAU * float(k) / 6.0) * Basis(Vector3.RIGHT, -0.7), Vector3(0, 0.1, 0) + Basis(Vector3.UP, TAU * float(k) / 6.0) * Vector3(0, 0, 0.11))
			_mesh_box(pad, Vector3(0, 0.12, 0), Vector3(0.09, 0.09, 0.09), Color(1.0, 0.85, 0.3), 0.3)
	p["pads"] = pads
	root.visible = bool(p["done"])

func _oil_swarm(root: Node3D, n: int, mesh: PrimitiveMesh, kind: int, col: Color, glow: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.custom_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 10, 80))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/oil_life.gdshader")
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("glow", glow)
	mi.material_override = m
	root.add_child(mi)
	return mi

func _oil_flames(p: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var s := Vector3.RIGHT.rotated(Vector3.UP, PI * float(k) / 3.0) * 0.95
		var q := [[-s, Vector2(0, 1)], [s, Vector2(1, 1)], [s + Vector3(0, 2.1, 0), Vector2(1, 0)], [-s + Vector3(0, 2.1, 0), Vector2(0, 0)]]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[i][1])
			st.add_vertex(q[i][0])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = OIL_FLAMES
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-60, -6, -60), Vector3(120, 14, 120))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = p["o"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/oil_fire.gdshader")
	mi.material_override = m
	world_root.add_child(mi)
	p["flames"] = mm
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.2)
	l.omni_range = 22.0
	l.visible = false
	world_root.add_child(l)
	p["fire_l"] = l

# другие места (приюты, посылки, находки у дороги) стоят в стороне от озера
func _way_clear(c: Vector2i, wide: bool) -> bool:
	for p: Dictionary in oil_lakes:
		var r := ((p["def"] as OilLakeDef).radius * 1.45 + (16.0 if wide else 6.0)) / CELL
		if Vector2(c - (p["cell"] as Vector2i)).length() < r or Vector2(c - _cell_of(p["pump"])).length() < 5.0:
			return false
	return super(c, wide)

func _surf_finds() -> void:
	super()
	for p: Dictionary in oil_lakes:
		if bool(p["done"]):
			_oil_chest(p)

func _oil_chest(p: Dictionary) -> void:
	var d: OilLakeDef = p["def"]
	var key := "oc:" + _poi_key(p["cell"])
	if not d.chest or poi_done.has(key):
		return
	var n := interacts.size()
	_spawn_chest(p["cell"], d.chest_quality)
	if interacts.size() > n:
		var it: Dictionary = interacts[-1]
		var at := (p["o"] as Vector3) + Vector3(0, -0.5, 0)
		(it["node"] as Node3D).position = at
		it["pos"] = at + Vector3(0, 0.5, 0)
		it["poi"] = key

# ───── МАЗУТ ПОД НОГАМИ ─────

# сколько мазута в точке, 0..1
func _oil_in(p: Dictionary, x: float, z: float) -> float:
	var half := float(p["half"])
	var c: Vector2 = p["o2"]
	var i := int(floorf((x - c.x + half) / OIL_PX))
	var j := int(floorf((z - c.y + half) / OIL_PX))
	var n := int(p["n"])
	return float((p["mask"] as PackedByteArray)[j * n + i]) / 255.0 if i >= 0 and j >= 0 and i < n and j < n else 0.0

func _oil_lake_at(x: float, z: float) -> Dictionary:
	for p: Dictionary in oil_lakes:
		var c: Vector2 = p["o2"]
		if maxf(absf(x - c.x), absf(z - c.y)) < float(p["half"]):
			return p
	return {}

func _oil_at(q: Vector3) -> float:
	var p := _oil_lake_at(q.x, q.z)
	return _oil_in(p, q.x, q.z) if not p.is_empty() else 0.0

# герой вязнет
func _cargo_pre(hv: Vector3, run: bool, delta: float) -> Vector3:
	hv = super(hv, run, delta)
	if not surface or riding or driving or climbing or oil_lakes.is_empty():
		return hv
	var pp := player.global_position
	var p := _oil_lake_at(pp.x, pp.z)
	if p.is_empty() or pp.y - 0.9 > maxf((p["o"] as Vector3).y, _surf_raw(pp.x, pp.z)) + 0.35:
		return hv
	var k := _oil_in(p, pp.x, pp.z)
	if k < 0.3:
		return hv
	var s := (p["def"] as OilLakeDef).slow
	return hv * lerpf(1.0, s if _in_water(_cell_of(pp)) else lerpf(1.0, s, 0.5), k)

func _car_surface(p: Vector3, n: Vector3) -> Array:
	var r := super(p, n)
	if oil_lakes.is_empty() or String(r[2]) == "rock":
		return r
	var l := _oil_lake_at(p.x, p.z)
	if l.is_empty():
		return r
	var k := smoothstep(0.2, 0.7, _oil_in(l, p.x, p.z))
	if k <= 0.0:
		return r
	var d: OilLakeDef = l["def"]
	return [lerpf(float(r[0]), d.car_grip, k), lerpf(float(r[1]), d.car_drag, k), "oil" if k > 0.5 else r[2]]

# тусклое небо рядом с грязным озером
func _cap_gloom(out: Dictionary) -> void:
	super(out)
	var pp := player.global_position
	for p: Dictionary in oil_lakes:
		var d: OilLakeDef = p["def"]
		if bool(p["done"]) or d.gloom <= 0.0:
			continue
		var g := (1.0 - smoothstep(d.radius, d.radius * 3.0, Vector2(pp.x, pp.z).distance_to(p["o2"]))) * d.gloom * (1.0 - _oil_share(p) * 0.7)
		if g <= 0.0:
			continue
		var t := Color.WHITE.lerp(Color(0.6, 0.57, 0.52), g)
		out["fog"] = (out["fog"] as Color) * t
		out["sky"] = (out["sky"] as Color) * t
		out["light"] = (out["light"] as Color) * t
		out["fogd"] = float(out["fogd"]) * (1.0 + g)
		out["grey"] = maxf(float(out.get("grey", 0.0)), 0.5 * g)
		return

# видеокарте — ближнее озеро
func _oil_to_gpu(p: Dictionary) -> void:
	var key := String(p.get("id", ""))
	if key == _oil_gpu:
		return
	_oil_gpu = key
	if p.is_empty():
		RenderingServer.global_shader_parameter_set("oil_box", Vector4.ZERO)
		return
	var o: Vector3 = p["o"]
	var c := (p["def"] as OilLakeDef).oil
	RenderingServer.global_shader_parameter_set("oil_mask", p["tex"])
	RenderingServer.global_shader_parameter_set("oil_tint", Vector4(c.r, c.g, c.b, 0) * 0.6)
	RenderingServer.global_shader_parameter_set("oil_box", Vector4(o.x, o.z, p["half"], o.y))

# ───── ДЕЙСТВИЯ (E) ─────

func _interact_text(it: Dictionary) -> String:
	if String(it["kind"]) != "oil":
		return super(it)
	return "[E] " + ((it["lake"] as Dictionary)["def"] as OilLakeDef).use_valve if String(it["part"]) == "valve" else "[E] Взять: %s" % _cleaner().title

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "oil":
		super()
		return
	var it := cur_interact
	it["used"] = true
	interacts.erase(it)
	cur_interact = {}
	if String(it["part"]) == "valve":
		_oil_close(it["lake"])
		return
	(it["node"] as Node3D).queue_free()
	cleaner_have = true
	_oil_racks_off()   # у других насосов он больше не нужен
	Audio.play("pickup", player.global_position)
	_say("%s · [%s] достать и убрать, левая кнопка — струя" % [_cleaner().text_take, _cleaner().key], 5.0, _cleaner().color)
	_hero_save()
	_cleaner_toggle()

func _oil_close(p: Dictionary) -> void:
	if bool(p["closed"]):
		return
	var d: OilLakeDef = p["def"]
	p["closed"] = true
	_poi_opened(String(p["vkey"]))
	var tw := create_tween()
	tw.tween_property(p["wheel"], "rotation:y", TAU * 2.0, 1.4).set_trans(Tween.TRANS_CUBIC)
	var fl: Node3D = p["flow"]
	var t2 := create_tween()
	t2.tween_interval(0.9)
	t2.tween_property(fl, "scale", Vector3(0.1, 1.0, 0.1), 0.8)
	t2.tween_callback(_oil_pump_show.bind(p))
	Audio.play("tower_off", p["pump"])
	shake = maxf(shake, 0.25)
	_say(d.text_valve if _cleaner().enabled else d.text_valve_self, 4.0, d.water_shore)
	_oil_crawl(p, d.wake_valve, true)
	if not _cleaner().enabled:
		_oil_finish(p)
	elif _oil_share(p) >= _cleaner().enough:
		_oil_finish(p)
	_hero_save()

# остальное озеро доделывает само: чистая вода расходится от этого места
func _oil_finish(p: Dictionary, from := Vector2.INF) -> void:
	if bool(p["done"]) or float(p["wave"]) > 0.0:
		return
	var m: Vector3 = p["mouth"]
	var d: OilLakeDef = p["def"]
	p["wave_at"] = from if from != Vector2.INF else Vector2(m.x, m.z)
	p["wave_v"] = 9.0 if from != Vector2.INF or _cleaner().enabled else (float(p["half"]) + d.radius) / maxf(1.0, d.self_time)
	p["wave"] = 0.5

func _oil_clean(p: Dictionary) -> void:
	if bool(p["done"]):
		return
	var d: OilLakeDef = p["def"]
	p["done"] = true
	p["wave"] = 0.0
	var mask: PackedByteArray = p["mask"]
	mask.fill(0)
	p["mask"] = mask
	p["sum"] = 0.0
	p["dirty"] = true
	(p["fire"] as Dictionary).clear()
	_poi_opened(String(p["key"]))
	for i in range(enemies.size() - 1, -1, -1):   # мазута нет — и держаться им не на чем
		var e: Dictionary = enemies[i]
		if e.has("oil") and is_same(e["oil"], p) and is_instance_valid(e["node"]):
			_burst((e["node"] as Node3D).global_position + Vector3(0, 0.8, 0), Color(0.05, 0.04, 0.05), 30, 5.0)
			(e["node"] as Node).queue_free()
			if is_same(focus_enemy, e):
				focus_enemy = {}
			if is_same(lock_e, e):
				lock_e = {}
			enemies.remove_at(i)
	var root: Node3D = p["life"]
	root.visible = true
	var pads: Node3D = p["pads"]
	for pad: Node3D in pads.get_children():
		var s := pad.scale
		pad.scale = Vector3.ONE * 0.01
		var tw := pad.create_tween()
		tw.tween_interval(randf_range(0.2, 2.2))
		tw.tween_property(pad, "scale", s, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_burst((p["o"] as Vector3) + Vector3(0, 1.0, 0), Color(0.6, 0.95, 1.0), 40, 7.0)
	Audio.play("quest_done")
	_title(d.text_clean, 4.0)
	_say(d.text_clean_log, 6.0, d.water_shore)
	_oil_chest(p)
	if d.reward_xp > 0:
		_gain_xp(d.reward_xp * maxi(1, int(p["lvl"])), "oil", d.title)
	_quest_hud()
	_hero_save()

func _goal_note(m: Dictionary) -> String:
	if String(m["kind"]) != "oil":
		return super(m)
	var p: Dictionary = m["oil"]
	var pool := (p["def"] as OilLakeDef).notes
	if bool(p["done"]) or pool.is_empty():
		return ""
	var v := (m["cell"] as Vector2i) - _cell_of(player.global_position)
	var dist := Vector2(v).length() * CELL
	var side: String = GOAL_SIDES[posmod(int(round(Vector2(v).angle() / (PI * 0.25))), 8)]
	var t := pool[absi(hash(m["cell"])) % pool.size()].replace("{side}", side).replace("{far}", "совсем рядом" if dist < 50.0 else ("неподалёку" if dist < 150.0 else "вдалеке"))
	return t.substr(0, 1).to_upper() + t.substr(1)

# ───── ОЧИСТИТЕЛЬ ─────

func _cleaner_has() -> bool:
	return _cleaner().enabled and (cleaner_have or _cleaner().from_start)

func _cleaner_toggle() -> void:
	if cleaner_out:
		cleaner_out = false
		return
	if not _cleaner_has():
		if not oil_lakes.is_empty():
			_say("Очистителя пока нет: он лежит у насоса мазутного озера", 2.5)
		return
	if driving or riding or climbing or wall_on or rope_on or not surface:
		return
	cleaner_out = true
	sitting = false
	_oil_sel = hot_sel
	Audio.play("pickup", player.global_position, -6.0)

# пока очиститель в руках, левая кнопка — струя, а не удар
func _attack() -> void:
	if not cleaner_out:
		super()

func _ro_mouse(mb: InputEventMouseButton) -> bool:
	return true if cleaner_out and mb.button_index == MOUSE_BUTTON_LEFT else super(mb)

func _ro_hold(delta: float) -> void:
	if not cleaner_out:
		super(delta)

func _cleaner_model(with_tank: bool) -> Node3D:
	var n := Node3D.new()
	var c := _cleaner().color
	var st := Color(0.8, 0.82, 0.85)
	_mesh_box(n, Vector3(0, 0, 0.12), Vector3(0.09, 0.09, 0.62), st)
	_mesh_box(n, Vector3(0, 0, 0.5), Vector3(0.17, 0.17, 0.16), c, 0.5)
	_mesh_box(n, Vector3(0, -0.12, -0.08), Vector3(0.07, 0.2, 0.09), Color(0.2, 0.2, 0.22))
	_mesh_box(n, Vector3(0, 0.08, 0.05), Vector3(0.05, 0.08, 0.2), Color(0.95, 0.6, 0.2))
	if with_tank:
		var t := _tank_model()
		t.position = Vector3(-0.42, 0.05, 0)
		n.add_child(t)
	return n

func _tank_model() -> Node3D:
	var n := Node3D.new()
	_mesh_box(n, Vector3.ZERO, Vector3(0.34, 0.46, 0.2), Color(0.8, 0.82, 0.85))
	_mesh_box(n, Vector3(0, 0.02, -0.11), Vector3(0.2, 0.28, 0.04), _cleaner().color, 0.9)
	_mesh_box(n, Vector3(0, 0.27, 0), Vector3(0.14, 0.1, 0.12), Color(0.95, 0.6, 0.2))
	return n

# очиститель на герое: бак за спиной, ствол у правого бока. Модель героя смотрит по +Z
func _cleaner_show() -> void:
	var on := cleaner_out and tp_on and tp_root != null and is_instance_valid(tp_root)
	if on and (not is_instance_valid(_oil_gun) or _oil_gun.get_parent() != tp_root):
		_oil_gun = _cleaner_model(false)
		_oil_gun.position = Vector3(-0.3, 1.0, 0.16)
		tp_root.add_child(_oil_gun)
		_oil_tank = _tank_model()
		_oil_tank.position = Vector3(0, 1.2, -0.24)
		tp_root.add_child(_oil_tank)
	if is_instance_valid(_oil_gun):
		_oil_gun.visible = on
		_oil_tank.visible = on

# пока очиститель в руках, оружие и щит убраны
func _car_gear(model: Node) -> void:
	super(model)
	var sk: Skeleton3D = model.get("skel") if model != null and cleaner_out else null
	if sk == null:
		return
	for n: String in ["WeaponBack", "WeaponHand", "ShieldBack", "ShieldHand"]:
		var b := sk.get_node_or_null(n) as Node3D
		if b != null:
			b.visible = false

func _nozzle() -> Vector3:
	if is_instance_valid(_oil_gun) and _oil_gun.visible:
		return _oil_gun.global_transform * Vector3(0, 0, 0.6)
	var b := cam.global_transform.basis
	return cam.global_position + b.x * 0.28 - b.y * 0.25 - b.z * 0.5

# куда ляжет струя: взгляд до воды или земли, но не дальше reach
func _oil_target() -> Vector3:
	var pp := player.global_position
	var from := _eye()
	var dir := _aim_dir(true)
	var at := from + dir * 40.0
	var s := 0.0
	while s < 40.0:
		var q := from + dir * s
		if q.y < _oil_top(q):
			at = q
			break
		s += 0.25
	var flat := Vector3(at.x - pp.x, 0, at.z - pp.z)
	var reach := _cleaner().reach
	if flat.length() < 1.2:
		flat = _look_flat() * 1.2
	if flat.length() > reach:
		flat = flat.normalized() * reach
	at = Vector3(pp.x + flat.x, 0, pp.z + flat.z)
	at.y = _oil_top(at)
	return at

# верх воды или земли
func _oil_top(q: Vector3) -> float:
	return maxf(_surf_raw(q.x, q.z), _car_water(q))

func _cleaner_tick(delta: float) -> void:
	if cleaner_out and (not _cleaner().enabled or driving or riding or rope_on or wall_on or not surface or hot_sel != _oil_sel):
		cleaner_out = false   # взяла другое в руку или села за руль — убран
	var go: bool = cleaner_out and scr == "play" and not big_map and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and call("_mouse_game")
	_oil_spraying = go
	if _oil_jet == null or not is_instance_valid(_oil_jet):
		if not go:
			return
		_oil_jet = _oil_spray_node(220, 0.09, 0.1)
		_oil_mist = _oil_spray_node(60, 0.12, 0.3)
	_oil_jet.emitting = go
	_oil_mist.emitting = go
	if not go:
		_oil_last = Vector3.INF
		return
	_cleaner_spray(delta)

func _cleaner_spray(delta: float) -> void:
	var cd := _cleaner()
	if _orbit_on():
		player.rotation.y = lerp_angle(player.rotation.y, _face_yaw(), 1.0 - exp(-delta * 16.0))
		face_t = 0.3
	var at := _oil_target()
	var a := _nozzle()
	# дуга от сопла до точки
	var to := at - a
	var fl := Vector2(to.x, to.z).length()
	var t := maxf(0.12, fl / 15.0)
	var v := Vector3(to.x / t, to.y / t + 0.5 * 9.8 * t, to.z / t)
	_oil_jet.global_position = a
	_oil_jet.direction = v.normalized()
	_oil_jet.initial_velocity_min = v.length() * 0.96
	_oil_jet.initial_velocity_max = v.length() * 1.03
	_oil_jet.lifetime = t
	_oil_mist.global_position = at + Vector3(0, 0.1, 0)
	if is_instance_valid(_oil_gun) and _oil_gun.visible:
		_oil_gun.look_at(_oil_gun.global_position - v, Vector3.UP)
	# чистит: от прошлой точки до новой, чтобы быстрый взмах не оставлял дыр
	var b := _oil_last if _oil_last != Vector3.INF and _oil_last.distance_to(at) < 6.0 else at
	var n := maxi(1, int(ceil(b.distance_to(at) / (cd.width * 0.6))))
	for i in n:
		_oil_brush(b.lerp(at, float(i + 1) / float(n)), cd.width, cd.power * delta)
	_oil_last = at
	# враги под струёй
	_oil_hit_t -= delta
	var hurt := _oil_hit_t <= 0.0
	if hurt:
		_oil_hit_t = 0.25
	var sf := Vector2(a.x, a.z)
	var sg := Vector2(at.x, at.z)
	for e: Dictionary in enemies.duplicate():
		if not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0:
			continue
		var ep := (e["node"] as Node3D).global_position
		var e2 := Vector2(ep.x, ep.z)
		if absf(ep.y - a.y) > 4.0 or Geometry2D.get_closest_point_to_segment(e2, sf, sg).distance_to(e2) > float(e["rad"]) + 0.7:
			continue
		var dir := Vector3(ep.x - a.x, 0, ep.z - a.z).normalized()
		if e.has("oil") and hurt and cd.damage > 0.0:
			_hit_enemy(e, cd.damage, dir, cd.push)
		elif not e.has("oil") and float(e.get("poise", 0.0)) < 1.0:
			e["vel"] = dir * cd.push * (1.0 - float(e.get("poise", 0.0)) * 0.8)
			if not bool(e["aggro"]):
				_alert(e)

func _oil_spray_node(n: int, r: float, spread: float) -> CPUParticles3D:
	var s := CPUParticles3D.new()
	s.amount = n
	s.lifetime = 0.6
	s.local_coords = false
	s.spread = 2.0 if spread < 0.2 else 70.0
	s.direction = Vector3.UP
	s.initial_velocity_min = 1.0
	s.initial_velocity_max = 2.4
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	s.mesh = sm
	var c := _cleaner().color
	var m := _mat(Color(c.r, c.g, c.b, 0.7), 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.material_override = m
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.emitting = false
	world_root.add_child(s)
	return s

# смыть мазут кругом r м; k — какая доля уходит
func _oil_brush(at: Vector3, r: float, k: float, wet := true) -> void:
	for p: Dictionary in oil_lakes:
		var c: Vector2 = p["o2"]
		var half := float(p["half"])
		if bool(p["done"]) or maxf(absf(at.x - c.x), absf(at.z - c.y)) > half + r:
			continue
		var n := int(p["n"])
		var x := (at.x - c.x + half) / OIL_PX
		var y := (at.z - c.y + half) / OIL_PX
		var rp := r / OIL_PX
		var mask: PackedByteArray = p["mask"]
		var gone := 0
		for j in range(maxi(0, int(y - rp)), mini(n - 1, int(y + rp) + 1) + 1):
			for i in range(maxi(0, int(x - rp)), mini(n - 1, int(x + rp) + 1) + 1):
				var was := mask[j * n + i]
				if was == 0:
					continue
				var f := 1.0 - Vector2(float(i) + 0.5 - x, float(j) + 0.5 - y).length() / rp
				if f <= 0.0:
					continue
				var now := maxi(0, was - int(ceil(k * 255.0 * minf(1.0, f * 1.8))))
				mask[j * n + i] = now
				gone += was - now
		if gone > 0:
			p["mask"] = mask
			p["sum"] = float(p["sum"]) - float(gone)
			p["dirty"] = true
		var fire: Dictionary = p["fire"]   # вода гасит огонь
		if wet and not fire.is_empty():
			for fc: Vector2i in fire.keys():
				if ((Vector2(fc) + Vector2(0.5, 0.5)) * OIL_FIRE + c - Vector2(half, half)).distance_to(Vector2(at.x, at.z)) < r + 0.6:
					fire.erase(fc)

# ───── ОГОНЬ ─────

func _blast(pos: Vector3, dmg: float, rad: float, col: Color) -> void:
	super(pos, dmg, rad, col)
	_oil_ignite(pos, rad * 0.7)

func _oil_ignite(at: Vector3, r: float) -> void:
	if not surface:
		return
	var p := _oil_lake_at(at.x, at.z)
	if p.is_empty() or bool(p["done"]) or not (p["def"] as OilLakeDef).burns or at.y > maxf((p["o"] as Vector3).y, _surf_raw(at.x, at.z)) + 2.0:
		return
	var o := (p["o2"] as Vector2) - Vector2.ONE * float(p["half"])
	var lit := false
	for k in 9:
		var q := Vector2(at.x, at.z) + (Vector2.from_angle(TAU * float(k) / 8.0) * r if k < 8 else Vector2.ZERO)
		var fc := Vector2i(((q - o) / OIL_FIRE).floor())
		lit = _oil_light(p, fc) or lit
	if lit and not p.has("fire_said"):
		p["fire_said"] = true
		_say((p["def"] as OilLakeDef).text_fire, 2.0, Color(1.0, 0.6, 0.25))

func _oil_light(p: Dictionary, fc: Vector2i) -> bool:
	var fire: Dictionary = p["fire"]
	if fire.has(fc) or fire.size() >= OIL_FLAMES or float((p["ash"] as Dictionary).get(fc, 0.0)) > _t:
		return false
	var q := (Vector2(fc) + Vector2(0.5, 0.5)) * OIL_FIRE + (p["o2"] as Vector2) - Vector2.ONE * float(p["half"])
	if _oil_in(p, q.x, q.y) < 0.55:
		return false
	fire[fc] = (p["def"] as OilLakeDef).burn_time * randf_range(0.75, 1.2)
	return true

func _oil_fire_tick(p: Dictionary, delta: float) -> void:
	var fire: Dictionary = p["fire"]
	var mm: MultiMesh = p["flames"]
	var l: OmniLight3D = p["fire_l"]
	if fire.is_empty():
		if mm.visible_instance_count > 0:
			mm.visible_instance_count = 0
			l.visible = false
		return
	var d: OilLakeDef = p["def"]
	var o: Vector3 = p["o"]
	var corner := (p["o2"] as Vector2) - Vector2.ONE * float(p["half"])
	_oil_burn_t -= delta
	var bite := _oil_burn_t <= 0.0
	if bite:
		_oil_burn_t = 0.5
	var i := 0
	var mid := Vector3.ZERO
	for fc: Vector2i in fire.keys():
		var left := float(fire[fc]) - delta
		var q := (Vector2(fc) + Vector2(0.5, 0.5)) * OIL_FIRE + corner
		if left <= 0.0:
			fire.erase(fc)
			(p["ash"] as Dictionary)[fc] = _t + 14.0   # выгорело: сразу снова не вспыхнет
			if d.burn_cleans > 0.0:
				_oil_brush(Vector3(q.x, o.y, q.y), OIL_FIRE, d.burn_cleans, false)
			continue
		fire[fc] = left
		if randf() < delta * 2.2:   # огонь бежит по мазуту
			_oil_light(p, fc + (N4[randi() % 4] as Vector2i))
		if i < OIL_FLAMES:
			var y := maxf(o.y, _surf_raw(q.x, q.y))
			var k := minf(1.0, left * 1.6) * minf(1.0, (d.burn_time * 1.2 - left) * 2.0 + 0.4)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(fc.x * 7 + fc.y * 3)).scaled(Vector3(1.0, 0.7 + 0.5 * absf(sin(float(fc.x * 5 + fc.y * 11))), 1.0) * k), Vector3(q.x - o.x, y - o.y - 0.05, q.y - o.z)))
			mid += Vector3(q.x, y + 1.6, q.y)
			i += 1
	mm.visible_instance_count = i
	l.visible = i > 0
	if i > 0:
		l.global_position = mid / float(i)
		l.light_energy = (1.0 + minf(4.0, float(i) * 0.08)) * (0.85 + 0.15 * sin(_t * 17.0))
	if not bite:
		return
	var pp := player.global_position
	if _oil_burning(p, pp) and pp.y - 0.9 < maxf(o.y, _surf_raw(pp.x, pp.z)) + 1.2 and not driving:
		last_hit_by = "горящий мазут"
		timed["burn"] = 1.0
		_hurt_player(d.burn_damage * 0.5, pp - _look_flat(), {}, false)
	for e: Dictionary in enemies.duplicate():
		if is_instance_valid(e["node"]) and float(e["hp"]) > 0.0 and d.burn_mobs > 0.0:
			var ep := (e["node"] as Node3D).global_position
			if _oil_burning(p, ep):
				_hit_enemy(e, d.burn_mobs * 0.5, Vector3.ZERO, 0.0, 0.0, "fire")

func _oil_burning(p: Dictionary, q: Vector3) -> bool:
	return (p["fire"] as Dictionary).has(Vector2i(((Vector2(q.x, q.z) - (p["o2"] as Vector2) + Vector2.ONE * float(p["half"])) / OIL_FIRE).floor()))

# ───── КТО ВЫЛЕЗАЕТ ─────

func _oil_mobs(p: Dictionary) -> int:
	return enemies.filter(func(e: Dictionary) -> bool: return e.has("oil") and is_same(e["oil"], p) and is_instance_valid(e["node"])).size()

func _oil_crawl(p: Dictionary, n: int, say := false) -> void:
	var d: OilLakeDef = p["def"]
	if n <= 0 or not Game.enemy_defs.has(d.enemy) or (CFG.test_on and CFG.god_unseen):
		return
	var pp := player.global_position
	var c: Vector2 = p["o2"]
	var came := false
	for k in n:
		# из мазута поближе к герою, но не под ногами
		var best := Vector2.INF
		var bd := INF
		for t in 60:
			var a := randf() * TAU
			var q := c + Vector2.from_angle(a) * _oil_r(p, a) * sqrt(randf()) * 0.95
			var dd := absf(q.distance_to(Vector2(pp.x, pp.z)) - 7.0)
			if _oil_in(p, q.x, q.y) > 0.7 and dd < bd and q.distance_to(c) > 4.5:
				bd = dd
				best = q
		if best == Vector2.INF:
			break
		var at := Vector3(best.x, 0, best.y)
		at.y = _surf_h(at)
		var e := _spawn_enemy(at, d.enemy, int(p["lvl"]))
		if e.is_empty():
			break
		(e["node"] as Node3D).global_position = at
		e["gy"] = at.y
		e["home"] = at
		e["wander"] = at
		e["oil"] = p
		e["leash"] = d.radius * 2.0 + 14.0
		e["aggro"] = true
		var top := Vector3(at.x, (p["o"] as Vector3).y + 0.2, at.z)
		_burst(top, Color(0.04, 0.035, 0.04), 34, 5.0)
		Audio.play("splash", top)
		came = true
	if came and say:
		_say(d.text_wake, 2.5, Color(1.0, 0.75, 0.5))

# ───── КАЖДЫЙ КАДР ─────

func _goals_tick(delta: float) -> void:
	super(delta)
	if surface and _surf_on:
		_cleaner_tick(delta)
		_oil_tick(delta)

func _oil_tick(delta: float) -> void:
	_oil_hot(delta)
	if oil_lakes.is_empty():
		return
	var pp := player.global_position
	_oil_t -= delta
	_oil_slow_t -= delta
	var draw := _oil_t <= 0.0
	var slow := _oil_slow_t <= 0.0
	if draw:
		_oil_t = 0.05
	if slow:
		_oil_slow_t = 0.25
		var near := {}
		var nd := 320.0
		for p: Dictionary in oil_lakes:
			var dd := Vector2(pp.x, pp.z).distance_to(p["o2"])
			if dd < nd:
				nd = dd
				near = p
		_oil_to_gpu(near)
	for p: Dictionary in oil_lakes:
		var d: OilLakeDef = p["def"]
		var dist := Vector2(pp.x, pp.z).distance_to(p["o2"])
		if dist > 260.0:
			if float(p["wave"]) > 0.0:   # ушла, а озеро всё равно светлеет
				_oil_live(p, d, dist, delta, slow)
			continue
		if not bool(p["closed"]):
			(p["beam"] as Node3D).rotation.x = sin(_t * 1.7) * 0.28
			(p["lamp"] as Node3D).visible = fmod(_t, 1.4) < 0.9
			(p["flow"] as Node3D).scale = Vector3(1.0 + 0.08 * sin(_t * 11.0), 1.0, 1.0 + 0.08 * cos(_t * 9.0))
		if slow:
			(p["flies"] as Node3D).visible = _is_night()
		if bool(p["done"]):
			if _in_water(_cell_of(pp)) and dist < d.radius * 1.25 and pp.y - 0.9 < (p["o"] as Vector3).y and player_hp < max_hp and not riding and d.heal > 0.0:
				player_hp = minf(max_hp, player_hp + max_hp * d.heal * delta)
				if not _oil_heal_said:
					_oil_heal_said = true
					_say(d.text_heal, 3.0, d.water_shore)
		else:
			_oil_live(p, d, dist, delta, slow)
		_oil_fire_tick(p, delta)
		if draw and bool(p["dirty"]):
			p["dirty"] = false
			var n := int(p["n"])
			(p["img"] as Image).set_data(n, n, false, Image.FORMAT_L8, p["mask"])
			(p["tex"] as ImageTexture).update(p["img"])

# грязное озеро: натекает, очищается само, пугает, горит
func _oil_live(p: Dictionary, d: OilLakeDef, dist: float, delta: float, slow: bool) -> void:
	if float(p["wave"]) > 0.0:
		p["wave"] = float(p["wave"]) + float(p["wave_v"]) * delta
		if slow:
			_oil_wave(p)
		if float(p["sum"]) <= 0.0 or float(p["wave"]) > float(p["half"]) * 3.0:
			_oil_clean(p)
		return
	var share := _oil_share(p)
	if bool(p["closed"]):
		if not _cleaner().enabled:
			_oil_finish(p)   # галочку сняли посреди дела
		elif share >= _cleaner().enough:
			_oil_finish(p, Vector2(_oil_last.x, _oil_last.z) if _oil_last != Vector3.INF else Vector2.INF)
	elif slow and share > 0.0:
		_oil_refill(p, 0.25 * 4.0)
		if share > 0.06 and not p.has("flow_said"):
			p["flow_said"] = true
			_say(d.text_flows, 5.0, Color(1.0, 0.85, 0.6))
	if not slow or dist > d.radius * 2.0 + 20.0:
		return
	if not bool(p["near"]):
		p["near"] = true
		if d.text_near != "":
			_say(d.text_near, 5.0, Color(0.78, 0.76, 0.74))
	if share > 0.33 and not p.has("woke_c"):
		p["woke_c"] = true
		if _oil_spraying:
			_oil_crawl(p, d.wake_clean, true)
	if _is_night() and dist < d.radius + 18.0 and scr == "play":
		p["mob_t"] = float(p["mob_t"]) - 0.25
		if float(p["mob_t"]) <= 0.0:
			p["mob_t"] = d.night_every
			if _oil_mobs(p) < d.night_max:
				_oil_crawl(p, 1)
	if d.burns:
		for f: Array in _fires:   # костёр или факел у самого мазута
			var at: Vector3 = f[0]
			if not (p["fire"] as Dictionary).is_empty():
				break
			if _oil_lake_at(at.x, at.z).get("id", "") == p["id"]:
				_oil_ignite(at, 1.2)

# чистая вода расходится кругом
func _oil_wave(p: Dictionary) -> void:
	var n := int(p["n"])
	var mask: PackedByteArray = p["mask"]
	var c := ((p["wave_at"] as Vector2) - (p["o2"] as Vector2) + Vector2.ONE * float(p["half"])) / OIL_PX
	var r := float(p["wave"]) / OIL_PX
	var soft := 5.0
	var s := 0
	for y in n:
		var dy := float(y) + 0.5 - c.y
		for x in n:
			var i := y * n + x
			var was := mask[i]
			if was == 0:
				continue
			var dx := float(x) + 0.5 - c.x
			var k := clampf((sqrt(dx * dx + dy * dy) - r + soft) / soft, 0.0, 1.0)
			var now := mini(was, int(k * 255.0))
			mask[i] = now
			s += now
	p["mask"] = mask
	p["sum"] = float(s)
	p["dirty"] = true

# вентиль открыт: грязь натекает обратно. За вызов — четверть строк
func _oil_refill(p: Dictionary, dt: float) -> void:
	var n := int(p["n"])
	var mask: PackedByteArray = p["mask"]
	var base: PackedByteArray = p["base"]
	var row := int(p["row"])
	var add := maxi(1, int(round(255.0 * dt / (p["def"] as OilLakeDef).refill_time)))
	var got := 0
	for y in range(row, n, 4):
		for x in n:
			var i := y * n + x
			var was := mask[i]
			if was < base[i]:
				var now := mini(base[i], was + add)
				mask[i] = now
				got += now - was
	p["row"] = (row + 1) % 4
	if got > 0:
		p["mask"] = mask
		p["sum"] = float(p["sum"]) + float(got)
		p["dirty"] = true

# ───── ЭКРАН И НАСТРОЙКИ НА ХОДУ ─────

func _car_frame(delta: float) -> void:
	super(delta)
	_cleaner_show()
	if _oil_lbl == null:
		if not cleaner_out:
			return
		_oil_lbl = Label.new()
		_oil_lbl.add_theme_font_size_override("font_size", 17)
		_oil_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		_oil_lbl.add_theme_constant_override("outline_size", 5)
		_oil_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_oil_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_layer.add_child(_oil_lbl)
	_oil_lbl.visible = cleaner_out and scr == "play" and not big_map
	if not _oil_lbl.visible:
		return
	var t := "ЛКМ — струя  ·  [%s] убрать" % _cleaner().key
	var pp := player.global_position
	for p: Dictionary in oil_lakes:
		if not bool(p["done"]) and Vector2(pp.x, pp.z).distance_to(p["o2"]) < float(p["half"]) + 12.0:
			t = "Отмыто %d %%" % mini(100, int(_oil_share(p) / maxf(0.01, _cleaner().enough) * 100.0)) + ("" if bool(p["closed"]) else "  ·  из трубы натекает") + "\n" + t
	_oil_lbl.text = t
	var s := _oil_lbl.get_viewport_rect().size
	_oil_lbl.size = Vector2(600, 50)
	_oil_lbl.position = Vector2(s.x * 0.5 - 300.0, s.y - 190.0)

func _oil_hot(delta: float) -> void:
	if not OS.has_feature("editor"):
		return
	_cleaner_hot_t += delta
	if _cleaner_hot_t < 1.0 or not FileAccess.file_exists(CLEANER_FILE):
		return
	_cleaner_hot_t = 0.0
	var md := FileAccess.get_md5(CLEANER_FILE)
	if _cleaner_md != "" and md != _cleaner_md:
		var nd := Game.reread(CLEANER_FILE) as CleanerDef
		if nd != null:
			_cleaner_d = nd
			_oil_racks_off()   # галочку могли переключить: ящик у насоса появляется и пропадает сразу
			for p: Dictionary in oil_lakes:
				_oil_rack(p)
			_log("Очиститель: новые настройки", Color(0.7, 0.9, 1.0))
	_cleaner_md = md

var _cleaner_hot_t := 0.0
