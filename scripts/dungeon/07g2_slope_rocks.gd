extends "res://scripts/dungeon/07g_smooth_ground.gd"
# ГЛУБИНЫ · НАДМИР · КАМЕНЬ В СКЛОНАХ: крутые склоны сложены из настоящих глыб, вросших в землю. У камня есть форма: уступы, сколы, щели,
# а между глыбами растёт трава, поэтому среза между травой и камнем нет. Раньше камень был картинкой, натянутой на ровный холм.
# Галочка rock_blocks и настройки рядом — config/ground.tres → «Скалы». Стены плато складывает 07f6d_plat_wall.gd, вид камня общий — AnimeRock.
# Глыбы ставятся при входе в мир по карте высот, в сам мир не записываются: появляются и в старых мирах.

const SR_KINDS := 6
const SR_FLAT := 3          # ещё столько заготовок для пластов: ровное лицо во всю ширину
const SR_ALL := SR_KINDS + SR_FLAT
const SR_TALL := [0.45, 1.0, 1.9, 3.2]   # те же заготовки в разных пропорциях: во сколько раз высота больше ширины
const SR_LAYER := 5.5       # м: через столько по высоте выходит следующий пласт
const SR_GROUP := 64.0      # м: сколько склона в одной кучке копий
const SR_S := 4.0           # сторона глыбы-заготовки, м
const SR_TAN := 0.97        # наклон, с которого появляются первые камни (44°): дальше и ходить нельзя

const SR_NEAR := 75.0       # м: дальше глыбы проще и без тени

static var _sr_meshes: Array = []   # [сетка, углы, сетка для дали]

var _sr_root: Node3D
var _sr_cells := {}         # клетка SR_GROUP → узел со всеми её глыбами
var _sr_at := PackedVector4Array()   # крутые места мира: рельеф не меняется, считаем один раз
var _sr_big := PackedVector4Array()  # лица больших глыб: точка и куда смотрит
var _sr_sig := ""
var _sr_busy := {}          # клетки, где уже что-то стоит
var _sr_stale := false      # в пульте пересобрано только рядом с героем
var _sr_ask := 0
static var _sr_tones := {}  # картинка → её средний цвет

func _sr_on() -> bool:
	return sg_on and sg_def != null and sg_def.rock_blocks and not sg_def.rock_voxels

func _sr_now() -> String:
	if sg_def == null:
		return ""
	return str([_sr_on(), sg_def.rock_blocks_size, sg_def.rock_blocks_amount, sg_def.rock_blocks_out, sg_def.rock_blocks_grass, _sr_looks()])

# у каждого биома: цвет камня, цвет травы на нём, ширина и высота глыб
func _sr_looks() -> Array:
	return _surf_biomes().map(func(b: SurfaceBiomeDef) -> Array:
		var l := b.cliff_look if b.cliff_look != null else sg_def.rock_look
		var i := _surf_biomes().find(b)
		var cap := _sr_cap(b)
		cap.a = float((_sg_cl[i] >> 8) & 255) if i < _sg_cl.size() else 0.0      # слой картинки
		cap.a += 0.5 * maxf(_sg_sandy(b), _sg_snowy(b))      # и сыпучая ли земля вокруг
		return [_sr_stone(b), cap, l.block_wide if l != null else 1.0, l.block_tall if l != null else 1.0])

# настройки поменялись на ходу
func _sr_refresh() -> void:
	if not is_instance_valid(_sr_root) or scr == "lab" and _sr_ask > 0:
		return
	_sr_pic()
	if _sr_stale or _sr_now() != _sr_sig:
		_slope_rocks()

func _sr_pic() -> void:
	_sr_skin_now()
	_sg_both("rock_cos", _sr_cos())
	_sg_both("rock_cos_sand", cos(deg_to_rad(sg_def.rock_angle)))

# картинки пород — те же, что на земле: щели, сколы и светлые рёбра
func _sr_skin_now() -> void:
	var m := _sr_mat()
	m.set_shader_parameter("pic_on", sg_def.rock_blocks_pic)
	m.set_shader_parameter("deep", sg_def.rock_blocks_deep)
	m.set_shader_parameter("pic_k", sg_def.rock_blocks_pic_size)
	m.set_shader_parameter("drift", sg_def.rock_blocks_drift)
	m.set_shader_parameter("heights", _sg_blade_mat.get_shader_parameter("heights") if _sg_blade_mat != null else null)
	m.set_shader_parameter("kinds", sg_mat != null)
	if sg_mat != null:
		for key in ["rock_tex", "rock_nrm", "rock_hgt", "rock_par", "rock_lay"]:
			m.set_shader_parameter(key, sg_mat.get_shader_parameter(key))

# где из склона торчат глыбы, между ними растёт трава; голый камень — только на отвесном
func _sr_cos() -> float:
	return cos(deg_to_rad(maxf(sg_def.rock_angle, sg_def.rock_blocks_bare) if sg_def.rock_blocks and not sg_def.rock_voxels else sg_def.rock_angle))

# ползунок в пульте двигают: пересобрать рядом с героем, когда рука остановится. Остальной мир — когда пульт закроют
func _sr_lab() -> void:
	_sr_ask += 1
	var mine := _sr_ask
	await get_tree().create_timer(0.25, true, false, true).timeout
	if mine != _sr_ask:
		return
	if is_instance_valid(_sr_root) and surface:
		_sr_pic()
		if _sr_now() != _sr_sig:
			var c := Vector2i((Vector2(player.global_position.x, player.global_position.z) / SR_GROUP).floor())
			var near := {}
			for y in range(-1, 2):
				for x in range(-1, 2):
					near[c + Vector2i(x, y)] = true
			_slope_rocks(near)
	while scr == "lab" and mine == _sr_ask:
		await get_tree().create_timer(0.3, true, false, true).timeout
	if mine == _sr_ask:
		_sr_ask = 0
		_sr_refresh()

## only — какие клетки собрать заново; пусто — весь мир
func _slope_rocks(only := {}) -> void:
	var same := is_instance_valid(_sr_root) and _sr_root.get_parent() == world_root      # иначе мир уже другой
	if only.is_empty() or not same:
		if not same:
			_sr_at = PackedVector4Array()
		if is_instance_valid(_sr_root):
			_sr_drop(_sr_cells.keys())
			_sr_root.queue_free()
		only = {}
		_sr_cells = {}
		_sr_big = PackedVector4Array()
		_sr_root = Node3D.new()
		_sr_root.name = "SlopeRocks"
		world_root.add_child(_sr_root)
	else:
		_sr_drop(only.keys())
	_sr_stale = not only.is_empty()
	_rock_map.clear()      # враги ощупают глыбы заново
	_sr_sig = _sr_now()
	_far_now = -1.0e9      # новым кучкам тоже нужна дальность
	if not _sr_on() or surf_hm.is_empty():
		return
	var t0 := Time.get_ticks_msec()
	_sr_things()
	if _sr_at.is_empty():
		_sr_at = _sr_spots()
	var spots := _sr_at
	var d := sg_def
	var seed0 := hash("slope rocks") + int(surf_loc.get("seed", 1))
	var rng := RandomNumberGenerator.new()
	var patch := FastNoiseLite.new()
	patch.seed = seed0 & 0xffff
	patch.frequency = 0.035
	patch.fractal_octaves = 2
	var look := _sr_looks()
	var taken := {}      # квадрат 6 м → [середина, вдоль, ширина, глубина]
	var groups := {}
	var n := 0
	# сначала большие глыбы, потом средние и мелочь между ними и по краям
	for turn in 3:
		var w0: float = [3.8, 2.2, 0.9][turn] * d.rock_blocks_size
		var w1: float = [7.0, 4.0, 2.0][turn] * d.rock_blocks_size
		for q in spots.size():
			if q & 4095 == 0:
				Loading.tick()
			if turn == 0 and q % 3 != 0:
				continue
			var s := spots[q]
			var p := Vector2(s.x, s.y)
			if not only.is_empty() and not only.has(Vector2i((p / SR_GROUP).floor())):
				continue
			var g := Vector2(s.z, s.w)
			var tan := g.length()
			# камень лежит грядами, между ними трава. Чем круче, тем он плотнее, на пологом краю редеет и мельчает
			var thick := clampf((tan - SR_TAN) / 0.35, 0.0, 1.0)
			var sheer := clampf((tan - 1.5) / 0.8, 0.0, 1.0)
			var want := 0.14 + 0.36 * thick + 0.6 * sheer + patch.get_noise_2d(p.x, p.y) * 1.7 * (1.0 - sheer * 0.7) + (d.rock_blocks_amount - 1.0)
			var bi := surf_bmap[clampi(int(p.y / CELL), 0, MAP_H - 1) * MAP_W + clampi(int(p.x / CELL), 0, MAP_W - 1)]
			if float(look[mini(bi, look.size() - 1)][2]) > 1.2:      # пласты: камень выходит полосами на одной высоте
				var lay := fposmod(_surf_raw(p.x, p.y) / SR_LAYER + patch.get_noise_2d(p.y * 0.5, p.x * 0.5) * 1.2, 1.0)
				want = (1.0 if lay < 0.30 + 0.4 * sheer and patch.get_noise_2d(p.x * 0.6, p.y * 0.6) > -0.22 - sheer else 0.0) + (d.rock_blocks_amount - 1.0)
			if want < [0.36, 0.22, 0.14][turn] or d.rock_blocks_amount <= 0.0:
				continue
			rng.seed = seed0 + int(s.x) * 73856093 + int(s.y) * 19349663 + turn      # у каждого места свой случай: правка рядом не трогает соседей
			n += _sr_block(p, g, tan, rng.randf_range(w0, w1) * (0.75 + 0.25 * thick), turn, rng, look, taken, groups)
	for k: Array in groups:
		_sr_group(k, groups[k])
	for c: Vector2i in _sr_cells:
		var nd: Node3D = _sr_cells[c]
		if nd.get_parent() == null:
			_sr_root.add_child(nd)      # со всеми столкновениями сразу
	_sr_skin_now()
	_sr_busy = {}
	print("Камень в склонах: крутых мест %d, глыб %d, кучек %d, треугольников в глыбе %d и %d, %d мс" % [spots.size(), n, groups.size(), (_sr_mesh(0)[0] as ArrayMesh).surface_get_array_index_len(0) / 3, (_sr_mesh(0)[2] as ArrayMesh).surface_get_array_index_len(0) / 3, Time.get_ticks_msec() - t0])

func _sr_drop(cells: Array) -> void:
	for c: Vector2i in cells:
		if _sr_cells.has(c):
			for mi: Node in (_sr_cells[c] as Node3D).get_children():
				_far_mmi.erase(mi)
			(_sr_cells[c] as Node3D).queue_free()
			_sr_cells.erase(c)
	var left := PackedVector4Array()
	for b in _sr_big:
		if not cells.has(Vector2i((Vector2(b.x, b.y) / SR_GROUP).floor())):
			left.append(b)
	_sr_big = left

func _sr_cell(c: Vector2i) -> Node3D:
	if not _sr_cells.has(c):
		var nd := Node3D.new()
		var body := StaticBody3D.new()
		body.name = "Body"
		body.collision_layer = 1 | ROCK_LAYER
		body.set_meta("climb", true)
		nd.add_child(body)
		_sr_cells[c] = nd
	return _sr_cells[c]

# кучка одинаковых глыб: вблизи с фасками и тенью, дальше — попроще
func _sr_group(k: Array, xs: Array) -> void:
	var all := AABB(xs[0][0].origin, Vector3.ZERO)
	for x: Array in xs:
		all = all.expand((x[0] as Transform3D).origin)
	for far: bool in [false, true]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _sr_mesh(k[1])[2 if far else 0]
		mm.instance_count = xs.size()
		for j in xs.size():
			mm.set_instance_transform(j, xs[j][0])
			mm.set_instance_color(j, xs[j][1])
			mm.set_instance_custom_data(j, xs[j][2])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		# дальность считается до середины кучки
		var edge := SR_NEAR + all.size.length() * 0.5
		if far:
			mi.visibility_range_begin = edge
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_far_mmi.append(mi)
		else:
			mi.visibility_range_end = edge
		_sr_cell(k[0]).add_child(mi)

# из пульта: встать лицом к ближайшему обрыву. bios — номера биомов, пусто — любой
func _sr_trial(bios: Array = []) -> String:
	if not surface:
		return "Обрывы — снаружи, выйди из пещеры."
	if _sr_big.is_empty():
		return "В этом мире нет ни одного склона круче 44°, или глыбы выключены."
	var me := Vector2(player.global_position.x, player.global_position.z)
	var list := Array(_sr_big)
	if not bios.is_empty():
		list = list.filter(func(b: Vector4) -> bool: return bios.has(_stone_bio(Vector2(b.x, b.y))))
		if list.is_empty():
			return "В этом мире таких обрывов нет: посмотри «Погулять» или возьми породу биома, где стоишь."
	list.sort_custom(func(a: Vector4, b: Vector4) -> bool: return Vector2(a.x, a.y).distance_squared_to(me) < Vector2(b.x, b.y).distance_squared_to(me))
	for b: Vector4 in list.slice(0, 400):
		var o := Vector2(b.z, b.w)
		for far: float in [14.0, 11.0, 17.0]:
			var p := Vector2(b.x, b.y) + o * far
			if bool(call("_find_free", _cell_of(Vector3(p.x, 0.0, p.y)))) and absf(_surf_raw(p.x, p.y) - _surf_raw(b.x, b.y)) < 5.0 and _surf_raw(p.x, p.y) > _wdef().water_level:
				player.global_position = Vector3(p.x, _surf_raw(p.x, p.y) + 1.0, p.y)
				player.velocity = Vector3.ZERO
				player.rotation.y = atan2(o.x, o.y)
				orb_yaw = player.rotation.y
				_surf_near_now(_cell_of(player.global_position))
				return "Обрыв перед тобой. Крути и смотри."
	return "Перед ближайшими обрывами некуда встать."

# правка камня в пульте (lab_rocks.gd): видно сразу, файл пока прежний
func _lab_rock(path: String, nm: String, v: Variant) -> void:
	if path.begins_with("res://config/rocks/"):
		load(path).set(nm, v)
		_sr_stones[path] = true
		_stones_lay = _stones_lay or nm in STONE_LAY
		_boulders_lay = _boulders_lay or path == ROCK_PLAIN and nm in STONE_LAY
		_sr_redo()
	elif nm.get_file() in ["rocks", "rock_chance", "boulder_chance"]:
		var r: Resource = load(path)
		for part in nm.split("/").slice(0, -1):
			r = r.get(part) if r != null else null
		if r != null:
			r.set(nm.get_file(), v)
			_stones_lay = true
			_boulders_lay = _boulders_lay or nm.get_file() == "boulder_chance"
			_sr_redo()
	elif surface and sg_def != null:
		if path == SG_CONFIG:
			sg_def.set(nm, v)
		_sr_lab()

const STONE_LAY := ["space", "collision", "root", "sink", "size", "height_ratio", "stretch", "lean"]      # от них зависит, где и как глубоко камень лежит
var _sr_stones := {}        # какие камни на траве перелепить
var _stones_lay := false    # не только перелепить, но и разложить заново
var _boulders_lay := false
var _sr_stones_ask := 0

# ползунок отпустили: камни вокруг меняются сразу, пульт открыт
func _sr_redo() -> void:
	_sr_stones_ask += 1
	var mine := _sr_stones_ask
	await get_tree().create_timer(0.35, true, false, true).timeout
	if mine != _sr_stones_ask or not is_instance_valid(world_root):
		return
	if not surface or _stone_kids.is_empty() or not is_instance_valid(_stone_kids[0]):       # в пещере их нет, новые лягут при выходе
		_sr_stones = {}
		_stones_lay = false
		return
	while _stones_root != null:      # прошлая раскладка ещё идёт
		await get_tree().process_frame
		if mine != _sr_stones_ask:
			return
	if not is_instance_valid(_stone_kids[0]):
		return
	if not _sr_stones.is_empty():
		_rl_swap_rocks(_sr_stones.keys())
	var lay := _stones_lay
	var shaped := _sr_stones.keys()
	_sr_stones = {}
	_stones_lay = false
	_rock_map.clear()
	if lay:
		await _stones_again(shaped)

# камни на траве разложить заново по нынешним настройкам. Остальной мир на месте: камень ложится только на свободное.
# Считает понемногу, прежние камни лежат, пока не готовы новые. shaped — у каких пород другая форма
func _stones_again(shaped: Array = []) -> void:
	var root := world_root
	_stones_root = root
	_stones_us = Time.get_ticks_usec()
	var old := _stone_kids.duplicate()
	var big := _boulders_lay
	_boulders_lay = false
	if big:
		old.append_array(_boulder_kids)
	for k: String in _rl_items.keys():
		if k.begins_with("rock|") or big and k.begins_with("prop|"):
			_stone_keep[k] = _rl_items[k]["made"]
			_rl_items.erase(k)
	for k: String in _stone_feet.keys():
		if shaped.any(func(p: String) -> bool: return k.contains(p + "#")):
			_stone_feet.erase(k)
	for c in _stone_cells:
		if surf_props.has(c) and surf_props[c] is String and String(surf_props[c]) in ["rock", "near_rock"]:
			surf_props.erase(c)
	var lie := _stone_at.filter(func(s: Array) -> bool: return s[0] == "")
	if big:
		for s: Array in lie:
			if String(surf_props.get(_cell_of(s[2]), "")) == "rock":
				surf_props.erase(_cell_of(s[2]))
		lie = []
	var me := _cell_of(player.global_position)      # не на голову герою
	var held: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not surf_props.has(me + Vector2i(x, y)):
				held.append(me + Vector2i(x, y))
				surf_props[me + Vector2i(x, y)] = "path"
	_stone_at = lie
	var kids0 := root.get_child_count()
	await _surf_rocks()
	if world_root == root:
		_stones_note(kids0)
		if big:
			var kids1 := root.get_child_count()
			await _surf_props(true)
			if world_root == root:
				_boulder_kids.assign(root.get_children().slice(kids1))
	_stones_root = null
	_stone_keep = {}
	if world_root != root or not is_instance_valid(root):
		return
	for c in held:
		surf_props.erase(c)
	_edge_free()
	for n: Variant in old:
		if is_instance_valid(n):
			_far_mmi.erase(n)
			(n as Node).queue_free()
	_rock_map.clear()
	_far_now = -1.0e9

func _stone_bio(p: Vector2) -> int:
	return mini(surf_bmap[clampi(int(p.y / CELL), 0, MAP_H - 1) * MAP_W + clampi(int(p.x / CELL), 0, MAP_W - 1)], _surf_biomes().size() - 1)

# из пульта: встать перед ближайшим камнем. who — порода ("" — любой камень), bio — номер биома (-1 — любой)
func _stone_trial(who: String, bio := -1) -> String:
	if not surface:
		return "Камни снаружи, выйди из пещеры."
	var me := player.global_position
	var list := _stone_at.filter(func(s: Array) -> bool: return (who == "" or s[0] == who or who == ROCK_PLAIN and s[0] == "") and (bio < 0 or s[1] == bio))
	list.sort_custom(func(a: Array, b: Array) -> bool: return (a[2] as Vector3).distance_squared_to(me) < (b[2] as Vector3).distance_squared_to(me))
	for s: Array in list.slice(0, 60):
		var at: Vector3 = s[2]
		for far: float in [5.0, 7.0, 10.0]:
			for i in 8:
				var o := Vector3(0, 0, far).rotated(Vector3.UP, TAU * i / 8.0)
				var p := at + o
				if not bool(call("_find_free", _cell_of(p))) or _in_rock(Vector3(p.x, 0.0, p.z), 0.7) or _surf_raw(p.x, p.z) < _wdef().water_level or absf(_surf_raw(p.x, p.z) - at.y) > 2.5:
					continue
				player.global_position = Vector3(p.x, _surf_raw(p.x, p.z) + 1.0, p.z)
				player.velocity = Vector3.ZERO
				player.rotation.y = atan2(o.x, o.z)
				orb_yaw = player.rotation.y
				_surf_near_now(_cell_of(player.global_position))
				return "Камень перед тобой, %d м от прежнего места. Крути и смотри." % roundi(me.distance_to(p))
	return "В этом мире такого камня нет. Он появится, если добавить его биому, где ты стоишь." if list.is_empty() else "К таким камням здесь не подойти."

# крутые места: x, y — точка, z, w — куда и как сильно поднимается земля
func _sr_spots() -> PackedVector4Array:
	var hm := surf_hm
	var hn := surf_hn
	var plat := plat_b
	var mw := MAP_W
	var low := _wdef().water_level - 2.0
	var lim := SR_TAN * SR_TAN
	var per := int(CELL / HM_RES)      # отсчётов на клетку
	var out := PackedVector4Array()
	# сетка в метр, наклон — по двум метрам: мелкая рябь земли не в счёт
	for part: PackedVector4Array in _par(hn / 2 - 4, func(y0: int, y1: int) -> PackedVector4Array:
		var o := PackedVector4Array()
		var walls := not plat.is_empty()
		for y in range(y0 + 2, y1 + 2):
			var row := y * 2 * hn
			for x in range(2, hn / 2 - 2):
				var i := row + x * 2
				var gx := (hm[i + 2] - hm[i - 2]) * 0.5
				var gz := (hm[i + 2 * hn] - hm[i - 2 * hn]) * 0.5
				if gx * gx + gz * gz < lim or hm[i] < low:
					continue
				if walls and plat[mini(y * 2 / per, mw - 1) * mw + mini(x * 2 / per, mw - 1)] == 1:
					continue
				o.append(Vector4(float(x), float(y), gx, gz))
		return o):
		out.append_array(part)
	# вперемешку: иначе глыбы легли бы рядами
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t := out[i]
		out[i] = out[j]
		out[j] = t
	return out

# где глыбе не место: вещи, дороги, входы в пещеры и дома
func _sr_things() -> void:
	_sr_busy = {}
	var soft := ["near_rock", "under_tree", "mat"]
	for c: Vector2i in surf_props:
		if not soft.has(String(surf_props[c])):
			_sr_busy[c] = true
	var at: Array[Vector2i] = []
	for it: Dictionary in interacts:
		if it.has("pos"):
			at.append(_cell_of(it["pos"]))
	for cv: Dictionary in surf_caves:
		at.append(cv["cell"])
		if cv.has("front"):
			at.append(cv["front"])
	for c in at:
		for y in range(-1, 2):
			for x in range(-1, 2):
				_sr_busy[c + Vector2i(x, y)] = true

func _sr_free(p: Vector2) -> bool:
	return not _sr_busy.has(Vector2i((p / CELL).floor()))

# одна глыба: лицо выступает из склона, верх уходит в землю за ней — получается уступ
func _sr_block(p: Vector2, g: Vector2, tan: float, w: float, turn: int, rng: RandomNumberGenerator, look: Array, taken: Dictionary, groups: Dictionary) -> int:
	var out := -g / tan
	var side := out.orthogonal()
	var bi := mini(surf_bmap[clampi(int(p.y / CELL), 0, MAP_H - 1) * MAP_W + clampi(int(p.x / CELL), 0, MAP_W - 1)], look.size() - 1)
	w *= float(look[bi][2])
	var high := w / float(look[bi][2]) * float(look[bi][3]) * rng.randf_range(0.5, 1.15) * clampf(tan * 0.75, 0.8, 1.7)
	var stick := minf(w * rng.randf_range(0.14, 0.46) * sg_def.rock_blocks_out, (high - 0.25) / tan)
	var rise := high - stick * tan
	var back := rise / tan              # на столько метров вглубь уходит верх, пока не скроется в земле
	var run := stick + back
	var key := Vector2i((p / 6.0).floor())
	var kin := turn < 2      # мелочь лежит только рядом с большими глыбами, а не россыпью
	for y in range(-1, 2):
		for x in range(-1, 2):
			for t: Array in taken.get(key + Vector2i(x, y), []):
				var v: Vector2 = p - (t[0] as Vector2)
				if absf(v.dot(t[1])) < (w + float(t[2])) * 0.33 and absf(v.dot((t[1] as Vector2).orthogonal())) < (run + float(t[3])) * 0.34:
					return 0
				kin = kin or v.length() < (w + float(t[2])) * 0.75
	if not kin:
		return 0
	# под краями глыбы — тот же склон, и никто там не стоит
	var front := p + out * stick
	var y_low := INF
	for k: float in [-0.5, 0.0, 0.5]:
		var f := front + side * w * k
		if not _sr_free(f) or not _sr_free(f - out * run) or bool(call("_on_road", Vector3(f.x + out.x * 0.5, 0.0, f.y + out.y * 0.5), 0.6)):
			return 0
		if not plat_b.is_empty() and plat_b[clampi(int(f.y / CELL), 0, MAP_H - 1) * MAP_W + clampi(int(f.x / CELL), 0, MAP_W - 1)] == 1:
			return 0
		y_low = minf(y_low, _surf_raw(f.x, f.y))
	var top := _surf_raw(p.x, p.y) + rise
	# склон внизу уже кончился — глыба ниже; наверху тоже: выше кромки не торчит
	top = minf(top, _surf_raw(p.x - out.x * back, p.y - out.y * back) + 0.35 + w * 0.06)
	var root := 0.5 + w * 0.12
	if top - y_low < 0.3 or _sg_away(Vector3(p.x, 0.0, p.y)) < 1.0:
		return 0
	var tall := top - y_low + root
	var deep := run + w * 0.35
	if not taken.has(key):
		taken[key] = []
	(taken[key] as Array).append([p, side, w, run])
	var kind := rng.randi() % SR_KINDS
	if float(look[bi][2]) > 1.2 or turn == 2 or rng.randf() < 0.35:      # у мелочи угол вперёд торчал бы зубом
		kind = SR_KINDS + kind % SR_FLAT
	for i in range(1, SR_TALL.size()):      # заготовка тех же пропорций
		if tall / w > sqrt(float(SR_TALL[i - 1]) * float(SR_TALL[i])):
			kind = kind % SR_ALL + i * SR_ALL
	var s := Vector3(w, tall, deep) / SR_S
	var lean := rng.randf_range(-0.10, 0.10)
	var b := (Basis(Vector3.UP, atan2(out.x, out.y) + rng.randf_range(-0.28, 0.28) * (0.4 if kind % SR_ALL >= SR_KINDS else 1.0)) * Basis(Vector3.BACK, lean)).scaled_local(s)
	var mid := front - out * deep * 0.5
	var xf := Transform3D(b, Vector3(mid.x, top - tall, mid.y))
	var stone: Color = look[bi][0]
	var tone := rng.randf_range(0.90, 1.08)
	var moss := sg_def.rock_blocks_grass * rng.randf_range(0.75, 1.15)
	var cell := Vector2i((p / SR_GROUP).floor())
	var gi := [cell, kind]
	if not groups.has(gi):
		groups[gi] = []
	(groups[gi] as Array).append([xf, Color(stone.r * tone, stone.g * tone, stone.b * tone, clampf(moss, 0.0, 1.0)), look[bi][1]])
	if turn == 0:
		_sr_big.append(Vector4(front.x, front.y, out.x, out.y))
	if turn == 2 and w < 1.5:
		return 1      # мелочь под ногами не мешает
	var pts: PackedVector3Array = (_sr_mesh(kind)[1] as PackedVector3Array).duplicate()
	for j in pts.size():
		pts[j] *= s
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.transform = Transform3D(b.orthonormalized(), xf.origin)
	_sr_cell(cell).get_node("Body").add_child(cs)
	return 1

# цвет камня — средний цвет породы биома, чуть светлее: тени и грани у глыб свои
func _sr_stone(b: SurfaceBiomeDef) -> Color:
	var look := b.cliff_look if b.cliff_look != null else sg_def.rock_look
	var c := b.cliff_color
	if look != null and look.rock_tex != null:
		var key := look.rock_tex.resource_path
		if not _sr_tones.has(key):
			var im := _sg_pics.image(look.rock_tex)
			if im != null:
				im = im.duplicate() as Image
				im.convert(Image.FORMAT_RGB8)
				im.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
				_sr_tones[key] = im.get_pixel(0, 0)
		if _sr_tones.has(key):
			c = c.lerp(_sr_tones[key], look.rock_own_color) * look.rock_tint
	return c.lerp(b.grass_color, 0.3 * _sg_sandy(b)).lightened(0.10)      # в песках камень припорошен

func _sr_cap(b: SurfaceBiomeDef) -> Color:
	var c := b.grass_color
	if _sg_blades(b) > 0.05:      # цвет самих травинок, а не земли под ними
		c = c.lerp(_sg_over(_sg_over(c, sg_def.blade_color), b.blade_color), 0.6)
	return c

static func _sr_mat() -> ShaderMaterial:
	if not AnimeRock._mats.has("slope"):
		var m := AnimeRock.mat().duplicate() as ShaderMaterial
		m.set_shader_parameter("pic", load("res://sprites/cliffs/paint_facets.png"))
		m.set_shader_parameter("pic_m", 8.0)
		m.set_shader_parameter("cap_own", true)
		AnimeRock._mats["slope"] = m      # там же, где остальной камень: relight() меняет свет и ей
	return AnimeRock._mats["slope"]

static func _sr_mesh(kind: int) -> Array:
	while _sr_meshes.size() <= kind:
		_sr_meshes.append(sr_make(_sr_meshes.size()))
	return _sr_meshes[kind]

## заготовка глыбы: x — вдоль склона, z — наружу, низ в нуле. Возвращает [сетка, углы].
## Лепится сразу в тех пропорциях, в каких встанет (SR_TALL), и лишь потом сжимается до куба: если тянуть готовый куб вверх,
## скошенный верх вытягивался бы в острый пик
static func sr_make(kind: int) -> Array:
	var tall: float = SR_TALL[kind / SR_ALL]
	kind %= SR_ALL
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + kind * 31
	var h := SR_S * 0.5
	var up := h * tall
	var mid := Vector3(0, up, 0)
	var pl: Array[Plane] = []
	# что у глыбы всегда цело: широкая макушка и лицо под ней. Грань, которая их срезала бы, отступает наружу
	var keep: Array[Vector3] = []
	for x: float in [-0.52, 0.52]:
		keep.append(Vector3(x * h, up * 2.0 - h * 0.16, -h * 0.6))
		keep.append(Vector3(x * h, up * 2.0 - h * 0.16, h * 0.30))
		keep.append(Vector3(x * h * 1.1, up * 2.0 - h * 0.75, h * 0.62))
	var whole := func(q: Vector3, dist: float) -> Plane:
		var gap := rng.randf_range(0.02, 0.16)      # не точно по точке: иначе в ней сошлось бы много граней
		for p in keep:
			dist = maxf(dist, q.dot(p) + gap)
		return Plane(q, dist)
	var face := func(d: Vector3, dist: float, y := up) -> void:
		var q := d.normalized()
		pl.append(whole.call(q, q.dot(Vector3(0, y, 0)) + dist))
	# лицо — две большие грани углом, у каждой глыбы ребро на своём месте; кверху чуть завалено назад
	var flat := kind >= SR_KINDS
	var bend := rng.randf_range(-0.30, 0.30)
	var fold := 0.06 if flat else 0.5 if kind % 2 == 0 else 0.16      # у нечётных лицо почти ровное
	var back := 1.0 / maxf(tall, 1.0)      # высокая с тем же завалом сошлась бы кверху в клин
	face.call(Vector3(-fold + bend * fold * 2.0, rng.randf_range(0.02, 0.22) * back, 1.0), h * 0.93)
	face.call(Vector3(fold + bend * fold * 2.0, rng.randf_range(0.02, 0.22) * back, 1.0), h * rng.randf_range(0.82, 0.93))
	for sd: float in [-1.0, 1.0]:
		face.call(Vector3(sd, rng.randf_range(0.0, 0.25) * back, rng.randf_range(0.10, 0.45) * (0.3 if flat else 1.0)), h * 0.95)
	face.call(Vector3(0, 0, -1), h)
	# верх — почти ровный уступ, край сколот
	var low := minf(tall, 1.0)      # у пласта наклон верха меньше: иначе угол задирался бы зубом
	face.call(Vector3(rng.randf_range(-0.22, 0.22) * low, 1.0, rng.randf_range(0.05, 0.25) * low), h * 0.97, up * 2.0 - h)
	face.call(Vector3(rng.randf_range(-0.5, 0.5), 1.0, rng.randf_range(0.9, 1.5)), h * rng.randf_range(0.98, 1.12), up * 2.0 - h)
	for j in 3 if flat else 7:      # сколы
		var sd := -1.0 if j % 2 == 0 else 1.0
		var d := Vector3(sd * rng.randf_range(0.3, 1.2), rng.randf_range(-0.35, 0.75), 1.0).normalized()
		var at := Vector3(sd * h * rng.randf_range(0.35, 0.85), up + up * rng.randf_range(-0.55, 0.75), h * rng.randf_range(0.42, 0.80))
		if flat:
			at = Vector3(sd * h * 0.8, up * 1.5, h * rng.randf_range(0.75, 0.88))
		pl.append(whole.call(d, d.dot(at)))
	pl.append(Plane(Vector3.DOWN, 0.0))
	var faces := AnimeRock._faces(pl)
	var near := _sr_skin(pl, faces, rng, 0.13 * minf(tall * 1.4, 1.0), tall)
	# вдали — те же большие грани, без сколов и скошенных рёбер
	var plain: Array[Plane] = pl.slice(0, 7)
	plain.append(pl[-1])
	var far := _sr_skin(plain, AnimeRock._faces(plain), rng, 0.0, tall)
	var pts := {}
	for i: int in faces:
		for e: Array in faces[i]:
			var p: Vector3 = e[0]
			pts[Vector3(p.x, p.y / tall, p.z).snapped(Vector3.ONE * 0.01)] = true
	return [near, PackedVector3Array(pts.keys()), far]

static func _sr_skin(pl: Array[Plane], faces: Dictionary, rng: RandomNumberGenerator, bevel: float, tall := 1.0) -> ArrayMesh:
	var o := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "e": PackedVector2Array()}
	if bevel > 0.0:
		AnimeRock._bevel(o, pl, faces, bevel, rng, Color(1, 1, 1), 1.0)
	else:
		for i: int in faces:
			if pl[i].normal.y < -0.9:
				continue
			for a in range(1, (faces[i] as Array).size() - 1):
				AnimeRock._tri(o, faces[i][0][0], faces[i][a][0], faces[i][a + 1][0], pl[i].normal, pl[i].normal, pl[i].normal, Color.WHITE, Color.WHITE, Color.WHITE, 0, 0, 0)
	# грани в разные стороны — разного тона: и в тени видно, что камень объёмный
	var cs: PackedColorArray = o["c"]
	for i in cs.size():
		var nn: Vector3 = o["n"][i]
		var k := 1.0 + nn.x * 0.22 + nn.y * 0.14
		cs[i] = Color(cs[i].r * k, cs[i].g * k, cs[i].b * k, cs[i].a)
	var u2: PackedVector2Array = o["e"]
	for i in u2.size():
		u2[i] = Vector2(0.0, u2[i].x)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var vv: PackedVector3Array = o["v"]
	var nn2: PackedVector3Array = o["n"]
	for i in vv.size():
		vv[i].y /= tall
		nn2[i] = Vector3(nn2[i].x, nn2[i].y * tall, nn2[i].z).normalized()
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_NORMAL] = nn2
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_TEX_UV2] = u2
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.index()
	var m := st.commit()
	m.surface_set_material(0, _sr_mat())
	return m
