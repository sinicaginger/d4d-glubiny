extends "res://scripts/dungeon/12t_climb.gd"
# МЕЛЬНИЦА, РОЖЬ И ОВЕЧКИ рядом с местом, где просыпается герой. Настройки — config/mill.tres (MillDef), вид мельницы — scripts/common/mill_house.gd,
# рожь — shaders/rye.gdshader, овечка — config/creatures/10_ovechka.tres. Только в мирах, созданных с мельницей (Game.new_world → opts.mill).
# Место выбирается сразу после места героя (_surf_wild_cell): деревья, камни и находки ставятся позже и его обходят.

const MILL_FILE := "res://config/mill.tres"
const MILL_ID := "ovechka"
const RYE_TILE := 8.0       # сторона плитки ржи, м
const RYE_PARTS: Array[float] = [1.0, 0.5, 0.25, 0.12]   # сколько стеблей в плитке: вблизи все, вдали первые
const RYE_FULL := 14.0      # до сих пор стоят все стебли, м (full_distance в шейдере)

var _mill := {}             # {cell, at, face, sheep, rye, rye_x}; пусто — мельницы в этом мире нет
var _mill_d: MillDef
var _mill_md := ""
var _mill_wings: MeshInstance3D
var _rye_root: Node3D
var _rye_mat: ShaderMaterial
var _rye_img: Image         # r — высота земли, g — сколько ржи
var _rye_tex: ImageTexture
var _rye_o := Vector2.ZERO  # угол карты поля в мире, м
var _rye_cuts: Array = []   # [где, сколько ещё расти, с]
var _rye_t := 0.0
var _mill_t := 0.0
var _herd: Array = []       # овечки у мельницы: те же записи, что в cr_wild, и имя

func _mill_def() -> MillDef:
	if _mill_d == null:
		_mill_d = load(MILL_FILE) as MillDef if ResourceLoader.exists(MILL_FILE) else MillDef.new()
	return _mill_d

# ───── МЕСТО ─────

func _surf_wild_cell() -> Vector2i:
	var c := super()
	_mill = {}
	_herd = []
	_rye_cuts = []
	if c.x >= 0 and _wdef().mill_now and not Game.nature_only() and try_biome == null:
		_mill_pick(c)
	return c

## что где стоит у мельницы, точки на земле: mill, door (перед дверью), sheep (середина луга), rye (середина поля), face (куда смотрит дверь).
## Пусто — мельницы в этом мире нет. Известно сразу после _surf_wild_cell
func _mill_yard() -> Dictionary:
	if _mill.is_empty() or not _mill_def().enabled:
		return {}
	var out := {"face": _mill["face"]}
	for k: Array in [["mill", _mill["at"]], ["door", (_mill["at"] as Vector3) + (_mill["face"] as Vector3) * (MillHouse.WALL + 1.5) * _mill_def().size], ["sheep", _mill["sheep"]], ["rye", _mill["rye"]]]:
		var p: Vector3 = k[1]
		out[k[0]] = Vector3(p.x, _surf_raw(p.x, p.z), p.z)
	return out

func _mill_pick(c: Vector2i) -> void:
	var a := _cc(c)
	var look := Vector2(wild_dir)
	var home := Vector2(_cc(village_cell).x, _cc(village_cell).z)
	var hero := Vector2(a.x, a.z)
	var best := {}
	var bs := -INF
	for tier: Vector2 in [Vector2(1.0, 1.6), Vector2(0.85, 1.6), Vector2(1.18, 1.6), Vector2(0.75, 2.6), Vector2(1.0, 3.6)]:   # во сколько раз дальше и какой уклон терпим: в тесном мире склон начинается раньше
		var far := tier.x
		for k in 24:
			var ang := (float(k / 2) * 0.12 + 0.3) * (1.0 if k % 2 == 0 else -1.0)
			var v := look.rotated(ang)
			var m := hero + v * _mill_def().away * far
			if m.distance_to(Geometry2D.get_closest_point_to_segment(m, hero, home)) < 11.0 or not _mill_fits(m, 5.0, tier.y):
				continue
			var out := v.rotated(0.2 * signf(ang))                # поле — за мельницей, чуть дальше от взгляда: его видно через её плечо
			var rye := hero + out * (_mill_def().away * far + 21.0)
			var sheep := hero + v.rotated(0.16 * signf(ang)) * _mill_def().away * far * 0.58
			var free := 0
			for j in 5:
				for i in 7:
					var q := rye + out.orthogonal() * (float(i) - 3.0) * 6.0 + out * (float(j) - 2.0) * 5.0
					free += int(_rye_fits(_cell_of(Vector3(q.x, 0, q.y)))) - 2 * int(q.distance_to(Geometry2D.get_closest_point_to_segment(q, hero, home)) < 7.0)
			var s := float(free) / 35.0 * 3.0 - absf(absf(ang) - 0.62) * 1.6 + float(_mill_fits(sheep, 6.0, 2.0)) - absf(far - 1.0) - (0.8 if valley.z > 0.0 and signf(ang) == _valley_side() else 0.0)
			if s > bs:
				bs = s
				var face := (hero - m).normalized()
				best = {"cell": _cell_of(Vector3(m.x, 0, m.y)), "at": Vector3(m.x, 0, m.y), "face": Vector3(face.x, 0, face.y), "sheep": Vector3(sheep.x, 0, sheep.y),
					"rye": Vector3(rye.x, 0, rye.y), "rye_x": out.orthogonal()}
		if bs > 1.5:
			break
	if best.is_empty():
		return
	_mill = best
	_mill_marks()

# ровно и свободно в круге r метров; rise — какой перепад ещё терпим
func _mill_fits(m: Vector2, r: float, rise: float) -> bool:
	var lo := INF
	var hi := -INF
	for y in range(-3, 4):
		for x in range(-3, 4):
			var o := Vector2(x, y) / 3.0
			if o.length() > 1.05:
				continue
			var q := _cell_of(Vector3(m.x + o.x * r, 0, m.y + o.y * r))
			if not _rye_fits(q) or not _reach(q):
				return false
			lo = minf(lo, _fh(q))
			hi = maxf(hi, _fh(q))
	return hi - lo < rise

func _rye_fits(q: Vector2i) -> bool:
	return _inb(q.x, q.y) and _walk(q) and pool_map[_idx(q.x, q.y)] == 0 and surf_road[_idx(q.x, q.y)] == 0 and String(surf_props.get(q, "start")) in ["start", "rye"]

# занять клетки: стены — «mill», двор — пусто, поле — «rye» (там не растут деревья)
func _mill_marks() -> void:
	var at: Vector3 = _mill["at"]
	var n := ceili(MillHouse.WALL * _mill_def().size / CELL) + 2
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var q := (_mill["cell"] as Vector2i) + Vector2i(x, y)
			var far := Vector2(_cc(q).x - at.x, _cc(q).z - at.z).length()
			if far < MillHouse.WALL * _mill_def().size + 0.2:
				surf_props[q] = "mill"
			elif not surf_props.has(q):
				surf_props[q] = "start"
	if not _mill_def().rye:
		return
	for q: Vector2i in _rye_cells():
		if _rye_fits(q):
			surf_props[q] = "rye"

func _rye_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var o := _cell_of(_mill["rye"])
	var r := ceili(_mill_def().rye_size.length() * 0.5 / CELL) + 1
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var q := o + Vector2i(x, y)
			if _inb(q.x, q.y) and _rye_in(Vector2(_cc(q).x, _cc(q).z)) > 0.3:
				out.append(q)
	return out

# 1 — в глубине поля, 0 — снаружи; края неровные, углы круглые
func _rye_in(p: Vector2) -> float:
	var v := p - Vector2(_mill["rye"].x, _mill["rye"].z)
	var ax: Vector2 = _mill["rye_x"]
	var h := _mill_def().rye_size * 0.5
	var q := Vector2(absf(v.dot(ax)), absf(v.dot(ax.orthogonal()))) - h + Vector2.ONE * 5.0
	var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - 5.0
	return clampf(0.5 - (d + 0.9 * sin(p.x * 0.55) + 0.8 * sin(p.y * 0.63 + 1.0)) / 1.6, 0.0, 1.0)

# у этой мельницы есть замена прежней, деревенской: двух рядом не нужно
func _surf_windmill(rng: RandomNumberGenerator) -> void:
	if not (_wdef().mill_now and _mill_def().enabled):
		super(rng)

# ───── ПОСТРОЙКА ─────

func _surf_car_spawn() -> void:
	_mill_wings = null
	_rye_root = null
	if not _mill_yard().is_empty():
		_mill_build()
	super()

func _mill_build() -> void:
	var d := _mill_def()
	var at: Vector3 = _mill["at"]
	var face: Vector3 = _mill["face"]
	at.y = _mill_floor()
	var root := Node3D.new()
	root.name = "Mill"
	root.position = at
	root.rotation.y = atan2(face.x, face.z)
	root.scale = Vector3.ONE * d.size
	world_root.add_child(root)
	if _lk_mat == null:
		_lk_prepare()
	var h := MeshInstance3D.new()
	h.mesh = MillHouse.house(d, _lk_mat)
	root.add_child(h)
	_mill_wings = MeshInstance3D.new()
	_mill_wings.mesh = MillHouse.blades(d, _lk_mat)
	_mill_wings.position = MillHouse.HUB
	_mill_wings.rotation.z = 0.5
	root.add_child(_mill_wings)
	if d.lights:
		var warm := Color(1.0, 0.76, 0.46)
		_mesh_box(root, MillHouse.LAMP, Vector3(0.24, 0.34, 0.24), warm, 3.0)
		_find_lamp(root, 0.0, warm, 1.4, 8.0).position = MillHouse.LAMP + Vector3(0, -0.2, 0.5)
		for w: Vector3 in MillHouse.WINDOWS:   # сами окна светятся: видно ночью издалека
			var n := Vector3(w.x, 0, w.z).normalized()
			var b := _mesh_box(root, n * (MillHouse._radius(w.y) - 0.06) + Vector3(0, w.y, 0), Vector3(0.5, 0.5, 0.1), warm, 0.9)
			b.rotation.y = atan2(n.x, n.z)
	var body := StaticBody3D.new()
	for q: Array in [[MillHouse.WALL + 0.1, 8.0, Vector3(0, 3.5, 0)], [0.85, 1.0, MillHouse.STONE_AT + Vector3(0, 0.3, 0)], [0.75, 1.4, Vector3(2.2, 0.5, 2.3)]]:
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = float(q[0]) * d.size
		cy.height = float(q[1]) * d.size
		cs.shape = cy
		cs.position = (q[2] as Vector3) * d.size
		body.add_child(cs)
	body.name = "MillBody"
	body.position = at
	body.rotation.y = root.rotation.y
	world_root.add_child(body)
	if d.on_map:
		surf_marks.append({"cell": _mill["cell"], "kind": "mill", "always": true})
	if d.rye:
		_rye_build()

# пол — по самому высокому месту у двери: порог не тонет в земле, а основание уходит вниз
func _mill_floor() -> float:
	var at: Vector3 = _mill["at"]
	var y := _surf_raw(at.x, at.z)
	var p := at + (_mill["face"] as Vector3) * MillHouse.WALL
	return maxf(y, _surf_raw(p.x, p.z)) - 0.05

# во дворе и в поле трава не растёт
func _circle_bare(no_grass: Image) -> void:
	super(no_grass)
	if _mill_yard().is_empty():
		return
	var d := _mill_def()
	var at: Vector3 = _mill["at"]
	var stone := at + Basis(Vector3.UP, atan2((_mill["face"] as Vector3).x, (_mill["face"] as Vector3).z)) * MillHouse.STONE_AT * d.size
	_mill_bare(no_grass, Vector2(at.x, at.z), (MillHouse.WALL + 0.5) * d.size, Callable())
	_mill_bare(no_grass, Vector2(stone.x, stone.z), 1.0 * d.size, Callable())
	var door: Vector3 = at + (_mill["face"] as Vector3) * (MillHouse.WALL + 0.8) * d.size
	_mill_bare(no_grass, Vector2(door.x, door.z), 1.1, Callable())
	if d.rye:
		_mill_bare(no_grass, Vector2(_mill["rye"].x, _mill["rye"].z), d.rye_size.length() * 0.5 + 2.0, func(p: Vector2) -> bool: return _rye_at(p) > 0.45)

func _mill_bare(no_grass: Image, m: Vector2, r: float, ok: Callable) -> void:
	var a := Vector2i(((m - Vector2.ONE * r) / HM_RES).floor())
	var n := int(ceilf(r * 2.0 / HM_RES))
	for y in range(maxi(0, a.y), mini(no_grass.get_height(), a.y + n + 1)):
		for x in range(maxi(0, a.x), mini(no_grass.get_width(), a.x + n + 1)):
			var p := Vector2(x, y) * HM_RES
			if p.distance_to(m) < r and (not ok.is_valid() or ok.call(p)):
				no_grass.set_pixel(x, y, Color.WHITE)

# растёт ли рожь здесь на самом деле: дорога, вода и чужие постройки её обходят
func _rye_at(p: Vector2) -> float:
	return _rye_in(p) if String(surf_props.get(_cell_of(Vector3(p.x, 0, p.y)), "")) == "rye" else 0.0

# ───── РОЖЬ ─────

func _rye_build() -> void:
	var d := _mill_def()
	var r := d.rye_size.length() * 0.5 + 2.0
	_rye_o = ((Vector2(_mill["rye"].x, _mill["rye"].z) - Vector2.ONE * r) / RYE_TILE).floor() * RYE_TILE
	var tiles := int(ceilf(r * 2.0 / RYE_TILE)) + 1
	var n := int(float(tiles) * RYE_TILE / HM_RES)
	_rye_img = Image.create(n, n, false, Image.FORMAT_RGF)
	var busy := {}      # плитки, где что-то растёт
	for y in n:
		for x in n:
			var p := _rye_o + (Vector2(x, y) + Vector2.ONE * 0.5) * HM_RES
			var k := _rye_at(p)
			_rye_img.set_pixel(x, y, Color(_surf_raw(p.x, p.y), k, 0.0))
			if k > 0.0:
				busy[Vector2i(int(float(x) * HM_RES / RYE_TILE), int(float(y) * HM_RES / RYE_TILE))] = true
	for c: Array in _rye_cuts:
		_rye_paint(c[0], 0.0)
	_rye_tex = ImageTexture.create_from_image(_rye_img)
	_rye_mat = ShaderMaterial.new()
	_rye_mat.shader = load("res://shaders/rye.gdshader")
	_rye_mat.set_shader_parameter("field", _rye_tex)
	_rye_mat.set_shader_parameter("field_at", _rye_o)
	_rye_mat.set_shader_parameter("field_m", Vector2.ONE * float(n) * HM_RES)
	_rye_mat.set_shader_parameter("full_distance", RYE_FULL)
	_rye_look()
	_rye_root = Node3D.new()
	_rye_root.name = "Rye"
	world_root.add_child(_rye_root)
	var meshes := _rye_meshes(d.rye_thick)
	for t: Vector2i in busy:
		var o := _rye_o + Vector2(t) * RYE_TILE
		var y := _surf_raw(o.x + RYE_TILE * 0.5, o.y + RYE_TILE * 0.5)
		for k in meshes.size():   # дальняя плитка — с меньшим числом стеблей: движок сам берёт нужную по расстоянию
			var mi := MeshInstance3D.new()
			mi.mesh = meshes[k]
			mi.material_override = _rye_mat
			mi.position = Vector3(o.x, 0, o.y)
			mi.custom_aabb = AABB(Vector3(-1, y - 7.0, -1), Vector3(RYE_TILE + 2.0, 16.0, RYE_TILE + 2.0))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_meta("k", k)
			mi.visible = false
			_rye_root.add_child(mi)
	_rye_t = 0.0

# цвет и ветер: зовётся и при правке в пульте
func _rye_look() -> void:
	if _rye_mat == null:
		return
	var d := _mill_def()
	for q: Array in [["height", d.rye_height], ["wind", d.rye_wind], ["far_m", d.rye_far], ["low_color", d.rye_low], ["top_color", d.rye_top], ["ear_color", d.rye_ear]]:
		_rye_mat.set_shader_parameter(q[0], q[1])
	if sg_def != null:
		_rye_mat.set_shader_parameter("wind_dir", Vector2.from_angle(deg_to_rad(sg_def.wind_turn)))
		for k: String in ["wind_speed", "wind_wave", "wind_shiver"]:
			_rye_mat.set_shader_parameter(k, sg_def.get(k))
	if _sg_noise == null:      # гладкая земля выключена — шум свой, такой же
		var fn := FastNoiseLite.new()
		fn.seed = 5
		fn.frequency = 0.02
		_rye_mat.set_shader_parameter("noise_t", ImageTexture.create_from_image(fn.get_seamless_image(256, 256)))
	else:
		_rye_mat.set_shader_parameter("noise_t", _sg_noise)

# плитка поля: стебель — узкая полоска, колос — две плоскости крест-накрест
func _rye_meshes(thick: float) -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	var all := int(thick * RYE_TILE * RYE_TILE)
	for part in RYE_PARTS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var u2 := PackedVector2Array()
		var ix := PackedInt32Array()
		for i in int(float(all) * part):
			var p := Vector3(rng.randf() * RYE_TILE, 0, rng.randf() * RYE_TILE)
			var rank := float(i) / float(all)
			var b := v.size()
			for q: Array in [[-1.0, 0.0], [1.0, 0.0], [-0.8, 0.45], [0.8, 0.45], [0.0, 0.88]]:
				v.append(p + Vector3(0, q[1], 0))
				uv.append(Vector2(q[0], 0))
				u2.append(Vector2(rank, 0))
			ix.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2, b + 2, b + 3, b + 4])
			for turn: float in ([0.0, 1.57] if part > 0.3 else [0.0]):   # вдали хватит одной плоскости
				b = v.size()
				for q: Array in [[0.0, 0.78], [-0.75, 0.86], [0.75, 0.86], [0.0, 1.06]]:
					v.append(p + Vector3(0, q[1], 0))
					uv.append(Vector2(q[0], 1))
					u2.append(Vector2(rank, turn))
				ix.append_array([b, b + 2, b + 1, b + 1, b + 2, b + 3])
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = u2
		arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.append(m)
	return out

func _rye_paint(at: Vector2, k: float) -> void:
	var r := _mill_def().rye_cut
	var a := Vector2i(((at - Vector2.ONE * (r + 0.6) - _rye_o) / HM_RES).floor())
	var n := int(ceilf((r + 0.6) * 2.0 / HM_RES))
	for y in range(maxi(0, a.y), mini(_rye_img.get_height(), a.y + n + 1)):
		for x in range(maxi(0, a.x), mini(_rye_img.get_width(), a.x + n + 1)):
			var p := _rye_o + (Vector2(x, y) + Vector2.ONE * 0.5) * HM_RES
			var c := _rye_img.get_pixel(x, y)
			var edge := smoothstep(r - 0.4, r + 0.5, p.distance_to(at))
			c.g = minf(c.g, edge) if k <= 0.0 else maxf(c.g, minf(_rye_at(p), k))
			_rye_img.set_pixel(x, y, c)

func _rye_here(p: Vector3) -> float:
	if _rye_img == null or not is_instance_valid(_rye_root):
		return 0.0
	var q := Vector2i(((Vector2(p.x, p.z) - _rye_o) / HM_RES).floor())
	if q.x < 0 or q.y < 0 or q.x >= _rye_img.get_width() or q.y >= _rye_img.get_height():
		return 0.0
	return _rye_img.get_pixelv(q).g

func _rye_tick(delta: float) -> void:
	if not is_instance_valid(_rye_root) or cam == null:
		return
	var eye := cam.global_position
	_rye_mat.set_shader_parameter("hero", player.global_position - Vector3(0, 0.9, 0))
	_rye_mat.set_shader_parameter("eye", eye)
	_rye_t -= delta
	if _rye_t > 0.0:
		return
	_rye_t = 0.15
	var far := _mill_def().rye_far
	for mi: MeshInstance3D in _rye_root.get_children():
		var o := Vector2(mi.position.x, mi.position.z)
		var e := Vector2(eye.x, eye.z)
		var d := maxf(0.0, (e.clamp(o, o + Vector2.ONE * RYE_TILE) - e).length() - 2.0)   # запас: камера успеет подойти до следующей проверки
		var need := RYE_FULL / maxf(d, RYE_FULL)
		var k := 0
		while k + 1 < RYE_PARTS.size() and RYE_PARTS[k + 1] >= need:
			k += 1
		mi.visible = int(mi.get_meta("k")) == k and d < far
	# сжатое снова растёт
	var grown := false
	for i in range(_rye_cuts.size() - 1, -1, -1):
		var c: Array = _rye_cuts[i]
		c[1] = float(c[1]) - 0.15
		if float(c[1]) <= 0.0:
			_rye_paint(c[0], 1.0 if float(c[1]) <= -4.0 else -float(c[1]) / 4.0)   # поднимается четыре секунды
			grown = true
			if float(c[1]) <= -4.0:
				_rye_cuts.remove_at(i)
	if grown:
		_rye_tex.update(_rye_img)

func _rye_take() -> void:
	var d := _mill_def()
	if not _add_to_inv(_mat_item("rye", d.rye_take)):
		_say("Рюкзак полон", 1.8)
		return
	var p: Vector3 = cur_interact["pos"]
	var at := Vector2(p.x, p.z)
	_rye_paint(at, 0.0)
	_rye_tex.update(_rye_img)
	_rye_cuts.append([at, d.rye_grow * 60.0])
	Audio.play("gather", p, -4.0)
	_burst(p + Vector3(0, 0.6, 0), d.rye_ear, 14, 2.2)
	_popup(p + Vector3(0, 0.6, 0), "+ %s ×%d" % [_mat_title("rye"), d.rye_take], Color(1.0, 0.88, 0.55))
	_recalc()
	cur_interact = {}

# ───── МУКА ─────

func _mill_stone() -> Vector3:
	var face: Vector3 = _mill["face"]
	var p := (_mill["at"] as Vector3) + Basis(Vector3.UP, atan2(face.x, face.z)) * MillHouse.STONE_AT * _mill_def().size
	return Vector3(p.x, _surf_raw(p.x, p.z), p.z)

func _mill_grind() -> void:
	var d := _mill_def()
	var n := _mat_count("rye") / d.grind_rye
	if n <= 0:
		_say("Мельнице нужна рожь, %d за раз. Она растёт рядом" % d.grind_rye, 2.2)
		return
	_mat_take("rye", n * d.grind_rye)
	if not _add_to_inv(_mat_item("flour", n * d.grind_flour)):
		_add_to_inv(_mat_item("rye", n * d.grind_rye))
		_say("Рюкзак полон", 1.8)
		return
	_recalc()
	var p := _mill_stone()
	Audio.play("gather", p)
	_burst(p + Vector3(0, 1.0, 0), Color(1.0, 0.98, 0.92), 18, 1.6)
	_popup(p + Vector3(0, 1.2, 0), "+ %s ×%d" % [_mat_title("flour"), n * d.grind_flour], Color(1.0, 0.97, 0.88))
	_hero_save()

# ───── ОВЕЧКИ ─────
# Те же существа, что и остальные: угостить, подружиться, взять с собой. Но эти ручные: не пугаются, не уходят со своего луга, и гладить их можно сразу.

func _herd_tick(delta: float) -> void:
	_mill_t -= delta
	if _mill_t > 0.0:
		return
	_mill_t = 0.4
	for i in range(_herd.size() - 1, -1, -1):
		if not _cr_alive(_herd[i]) or not cr_wild.any(func(c: Dictionary) -> bool: return is_same(c, _herd[i])):
			_herd.remove_at(i)
	var d := _mill_def()
	var k := _cr_def(MILL_ID)
	var mid: Vector3 = _mill["sheep"]
	var far := Vector2(mid.x - player.global_position.x, mid.z - player.global_position.z).length()
	var want := (d.sheep_count - int(_cr_friend(MILL_ID))) if d.sheep and k != null else 0
	while _herd.size() > maxi(0, want):
		_cr_gone(_herd.pop_back(), false)
	if _herd.size() >= want or far > CR_AWAKE + 20.0 or not is_instance_valid(_cr_root) or not CreatureLook.warm(k, false):
		return
	# по одной: собрать всех сразу — рывок кадра
	var used := _herd.map(func(c: Dictionary) -> int: return c["herd"])
	var no := int(_cr_friend(MILL_ID))   # первая по списку — та, что ушла с героем
	while used.has(no):
		no += 1
	var a := float(no) * 2.4 + 0.5
	var p := mid + Vector3(cos(a), 0, sin(a)) * d.sheep_field * sqrt((float(no) + 0.4) / float(maxi(1, d.sheep_count)))
	if not _find_free(_cell_of(p)):
		p = mid
	var c := _cr_add(k, p, false, Vector2i(-998, -998))
	c["herd"] = no
	c["name"] = d.sheep_names[no] if no < d.sheep_names.size() else ""
	_herd.append(c)

func _cr_live(c: Dictionary, pp: Vector3, speed: float, delta: float) -> void:
	if not c.has("herd"):
		super(c, pp, speed, delta)
		return
	c["alert"] = 0.0
	c["runs"] = 0
	c["leap_t"] = 99.0
	c["pet_t"] = maxf(0.0, float(c.get("pet_t", 0.0)) - delta)
	super(c, pp, 0.0, delta)   # не замечает, как быстро бежит герой

# овечка, до которой можно дотянуться, а угощать её нечем или уже незачем: её гладят
func _sheep_pet(it: Dictionary) -> bool:
	return String(it.get("kind", "")) == "creature" and (it["c"] as Dictionary).has("herd") and cr_meet.is_empty() and (_cr_friend(MILL_ID) or _cr_food((it["c"] as Dictionary)["def"]) == "")

func _sheep_name(c: Dictionary) -> String:
	return String(c["name"]) if String(c.get("name", "")) != "" else (c["def"] as CreatureDef).title

# ───── E ─────

func _find_interact() -> Dictionary:
	var best := super()
	if driving or riding or not surface or _mill.is_empty() or not _mill_def().enabled or not String(best.get("kind", "")) in ["", "rope_plan"]:
		return best
	var pp := player.global_position - Vector3(0, 0.9, 0)
	if _mill_def().grind and pp.distance_to(_mill_stone()) < 1.9 * maxf(1.0, _mill_def().size):
		return {"kind": "mill", "pos": _mill_stone() + Vector3(0, 0.9, 0)}
	var p := pp + _look_flat() * 0.9
	if _rye_here(p) > 0.6:
		return {"kind": "rye", "pos": Vector3(p.x, _surf_raw(p.x, p.z), p.z)}
	return best

func _interact_text(it: Dictionary) -> String:
	match String(it["kind"]):
		"rye":
			return "[E] Сжать рожь"
		"mill":
			var d := _mill_def()
			var n := _mat_count("rye") / d.grind_rye
			return "[E] Смолоть рожь: %d в %d муки" % [n * d.grind_rye, n * d.grind_flour] if n > 0 else "Здесь мелют рожь в муку. Рожь растёт рядом"
	if _sheep_pet(it):
		return "[E] Погладить: %s" % _sheep_name(it["c"])
	if String(it["kind"]) == "creature" and (it["c"] as Dictionary).has("herd") and cr_meet.is_empty():
		var c: Dictionary = it["c"]
		return "[E] Угостить и позвать с собой: %s (%s)" % [_sheep_name(c), _mat_title(_cr_food(c["def"])).to_lower()]
	return super(it)

func _interact() -> void:
	match String(cur_interact.get("kind", "")):
		"rye":
			_rye_take()
			return
		"mill":
			_mill_grind()
			return
	if not _sheep_pet(cur_interact):
		super()
		return
	var c: Dictionary = cur_interact["c"]
	cur_interact = {}
	if not _cr_alive(c):
		return
	var lk: CreatureLook = c["node"]
	var to := player.global_position - lk.position
	lk.rotation.y = atan2(-to.x, -to.z)
	lk.cheer = 1.6
	c["do"] = 2
	c["t"] = 3.0
	_burst(lk.position + Vector3(0, lk.top + 0.1, 0), Color(1.0, 0.55, 0.65), 9, 1.6)
	_cr_cry(c["def"], lk.position, -3.0, randf_range(0.92, 1.15))
	_popup(lk.position + Vector3(0, lk.top + 0.3, 0), "♥", Color(1.0, 0.6, 0.7))

# ───── КАЖДЫЙ КАДР ─────

func _world_tick(delta: float) -> void:
	super(delta)
	if _mill.is_empty() or not surface or not is_instance_valid(world_root):
		return
	if is_instance_valid(_mill_wings):
		_mill_wings.rotation.z -= delta * _mill_def().turn
	_rye_tick(delta)
	if _live() and _crd().enabled and _mill_def().enabled:
		_herd_tick(delta)

# правка config/mill.tres на ходу. Записали в пульте — зовёт 12d_lab.gd
func _mill_hot() -> void:
	if not OS.has_feature("editor") or not FileAccess.file_exists(MILL_FILE):
		return
	var md := FileWatch.md5(MILL_FILE)
	if _mill_md != "" and md != _mill_md:
		_mill_d = Game.reread(MILL_FILE) as MillDef
		_mill_again()
	_mill_md = md

func _mill_again() -> void:
	if not surface or _mill.is_empty() or not is_instance_valid(world_root):
		return
	for nm: String in ["Mill", "MillBody", "Rye"]:
		var old := world_root.get_node_or_null(nm)
		if old != null:
			world_root.remove_child(old)
			old.queue_free()
	surf_marks = surf_marks.filter(func(m: Dictionary) -> bool: return String(m["kind"]) != "mill")
	_mill_wings = null
	_rye_root = null
	for c: Dictionary in _herd:
		_cr_gone(c, false)
	_herd = []
	if not _mill_yard().is_empty():
		_mill_build()
