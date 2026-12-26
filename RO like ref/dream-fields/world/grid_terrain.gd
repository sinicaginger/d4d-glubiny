@tool
class_name GridTerrain
extends Node3D

## Клеточный (сеточный) ландшафт в духе Ragnarok Online.
##
## Карта разбита на квадратные клетки cell_size x cell_size. У каждой клетки
## целочисленная высота (level * level_height), поэтому рельеф получается
## ступенчатым, как террасы на RO-картах: перепад в max_step_levels уровней
## проходим (ступенька), больший перепад или клетка blocked - стена.
##
## Скрипт сам создаёт дочерние узлы (топовый меш с текстурами клеток, меш
## обрывов, статичную коллизию, отладочную сетку и декор), поэтому в сцене
## достаточно одного узла GridTerrain.
##
## Движением персонажа по этой сетке занимается GridAgent.

signal rebuilt

const GROUP := "grid_terrain"

# Типы плиток верхней поверхности (порядок = порядок поверхностей меша).
const TILE_GRASS := 0
const TILE_GRASS_DARK := 1
const TILE_DIRT := 2
const TILE_STONE := 3
const TILE_COUNT := 4

const DEFAULT_TILE_PATHS := [
	"res://assets/generated/grid_tile_grass.png",
	"res://assets/generated/grid_tile_grass_dark.png",
	"res://assets/generated/grid_tile_dirt.png",
	"res://assets/generated/grid_tile_stone.png",
]
const DEFAULT_CLIFF_PATH := "res://assets/generated/grid_tile_cliff.png"
const DEFAULT_PROP_PATH := "res://world/palm_sprite.tscn"
const CARDINALS := [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]

@export_group("Сетка")
@export var grid_size := Vector2i(64, 64): set = _set_grid_size
@export var cell_size := 2.0: set = _set_cell_size
@export var level_height := 0.8: set = _set_level_height
## Максимальный перепад высот между соседними клетками, который ещё проходим.
@export var max_step_levels := 1: set = _set_max_step_levels
@export var max_levels := 5: set = _set_max_levels
@export var border_cells := 2: set = _set_border_cells
@export var border_levels := 4: set = _set_border_levels

@export_group("Генерация")
@export var level_seed := 1337: set = _set_level_seed
@export_range(0.005, 0.2, 0.005) var noise_frequency := 0.045: set = _set_noise_frequency
## Радиус ровной площади в центре карты (в клетках), на ней стоит спавн.
@export var plaza_radius := 5: set = _set_plaza_radius
@export var road_width := 1: set = _set_road_width
@export var obstacle_clusters := 12: set = _set_obstacle_clusters
@export var obstacle_max_size := 3: set = _set_obstacle_max_size
@export var prop_scene: PackedScene
@export_range(0.0, 1.0, 0.05) var prop_chance := 0.8: set = _set_prop_chance
@export var prop_scale := Vector2(2.5, 3.5)

@export_group("Материалы")
@export var tile_textures: Array[Texture2D] = []
@export var cliff_texture: Texture2D
## Сколько юнитов мира приходится на одну плитку текстуры обрыва по вертикали
## (0.8 = одна плитка на одну ступеньку).
@export var cliff_world_height := 0.8

@export_group("Отладка")
## Показывать линии сетки (в игре переключается клавишей G).
@export var show_grid := false: set = _set_show_grid
@export var grid_line_color := Color(1.0, 1.0, 1.0, 0.35): set = _set_grid_line_color
## Физический слой коллизии ландшафта (по умолчанию 2, чтобы игрок по нему
## не спотыкался: игрок ходит по правилам сетки, а мобы стоят на коллизии).
@export var collision_layer_bit := 2: set = _set_collision_layer_bit

@export_group("Плавный рельеф")
## Строить меш по сглаженному полю высот: террасы соединяются склонами,
## как в Ragnarok Online. Выключишь — вернётся ступенчатый вариант.
@export var smooth_surface := true: set = _set_smooth_surface
@export var smooth_iterations := 20: set = _set_smooth_iterations
## Сколько юнитов мира занимает один повтор текстуры земли.
@export var texture_world_size := 3.1: set = _set_texture_world_size
@export var road_enabled := true: set = _set_road_enabled
## Полуширина дороги в клетках (у неё мягкие края).
@export var road_half_width := 1.4: set = _set_road_half_width

@export_group("Растительность")
@export var vegetation_amount := 1900: set = _set_vegetation_amount
@export var vegetation_scale := Vector2(0.55, 1.05): set = _set_vegetation_scale
@export_range(0.0, 1.0, 0.05) var vegetation_density := 0.6: set = _set_vegetation_density
## На склонах круче этого значения трава не растёт.
@export var vegetation_max_slope := 0.45: set = _set_vegetation_slope
@export var tree_texture_path := "res://assets/generated/prop_tree.png": set = _set_tree_texture
@export var tree_scale := Vector2(4.5, 7.0): set = _set_tree_scale

@export_group("Редактирование уровня")
## PNG-карта высот (ширина x высота = размер сетки): яркость пикселя = уровень,
## альфа 0 = клетка непроходима. Если файл задан и существует — рельеф берётся
## из него, а не из шума. Пусто = процедурная генерация.
@export var heightmap_path := "": set = _set_heightmap_path
## Шаг кисти лепки в игре (клавиша E включает режим).
@export var sculpt_step := 1
@export var sculpt_radius := 3.0: set = _set_sculpt_radius
## Максимальный уровень, до которого можно поднимать кистью.
@export var sculpt_max_level := 16

# --- плавный рельеф: поля высот и веса текстур ---
var _cell_h := PackedFloat32Array()
var _corner_h := PackedFloat32Array()
var _corner_w := PackedColorArray()
var _veg: MultiMeshInstance3D
var _detail_noise: FastNoiseLite
var _min_h := 0.0
var _max_h := 0.0

# --- данные карты ---
var levels := PackedByteArray()
var tiles := PackedByteArray()
var blocked := PackedByteArray()
var built := false

var _rebuild_queued := false
var _walkable_indices := PackedInt32Array()
var _astar := AStar2D.new()

var _top_mi: MeshInstance3D
var _side_mi: MeshInstance3D
var _grid_mi: MeshInstance3D
var _body: StaticBody3D
var _collision: CollisionShape3D
var _props: Node3D
var _grid_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group(GROUP)
	_build()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_G:
				show_grid = not show_grid
				print("GridTerrain: отладочная сетка — ", "вкл" if show_grid else "выкл")
			KEY_E:
				_set_sculpt_mode(not sculpt_enabled)
			KEY_B:
				if sculpt_enabled:
					_build()  # полная пересборка вместе с травой и деревьями
					print("GridTerrain: карта пересобрана целиком")
			KEY_F5:
				if sculpt_enabled:
					export_heightmap()

	if not sculpt_enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				sculpt_radius = minf(sculpt_radius + 0.5, 30.0)
				print("GridTerrain: радиус кисти ", sculpt_radius)
			MOUSE_BUTTON_WHEEL_DOWN:
				sculpt_radius = maxf(sculpt_radius - 0.5, 0.5)
				print("GridTerrain: радиус кисти ", sculpt_radius)
			MOUSE_BUTTON_LEFT:
				_sculpt_at_mouse(event.position, sculpt_step)
			MOUSE_BUTTON_RIGHT:
				_sculpt_at_mouse(event.position, -sculpt_step)


## Включение/выключение режима лепки. Пока он включён, клики не двигают игрока.
func _set_sculpt_mode(on: bool) -> void:
	sculpt_enabled = on
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.set_process_input(not on)
	print("GridTerrain: режим лепки рельефа ", "ВКЛ" if on else "ВЫКЛ")
	if on:
		print("  ЛКМ — поднять, ПКМ — опустить, колесо — радиус (", sculpt_radius,
			"), B — пересобрать целиком, F5 — сохранить карту высот в ", _heightmap_target())


## Поднимает/опускает клетки вокруг точки (по клику мышью).
func _sculpt_at_mouse(screen_pos: Vector2, delta_level: int) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var from := cam.project_ray_origin(screen_pos)
	var to := from + cam.project_ray_normal(screen_pos) * 500.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1 << maxi(collision_layer_bit - 1, 0)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	return sculpt_at(hit.position, delta_level)


## Лепка рельефа в мировых координатах (используется и из кода).
func sculpt_at(world_pos: Vector3, delta_level: int, radius := -1.0) -> bool:
	var r := radius if radius > 0.0 else sculpt_radius
	var center := cell_from_world(world_pos)
	var ri := int(ceil(r))
	var touched := false
	for dz in range(-ri, ri + 1):
		for dx in range(-ri, ri + 1):
			var c := Vector2i(center.x + dx, center.y + dz)
			if not is_inside(c):
				continue
			var d := Vector2(float(dx), float(dz)).length()
			if d > r:
				continue
			# у края кисти сила падает, поэтому получается купол, а не цилиндр
			if r > 2.0 and d > r * 0.55:
				continue
			var i := _idx(c.x, c.y)
			levels[i] = clampi(levels[i] + delta_level, 0, mini(sculpt_max_level, 254))
			blocked[i] = 0
			touched = true
	if touched:
		_cell_h.clear()
		_refresh_after_edit()
	return touched


func _heightmap_target() -> String:
	if not heightmap_path.is_empty():
		return heightmap_path
	return "res://world/level_heightmap.png"


## Сохраняет текущий рельеф в PNG: R — уровень клетки, альфа — проходимость.
func export_heightmap(path := "") -> Error:
	var target := path if not path.is_empty() else _heightmap_target()
	var img := Image.create_empty(grid_size.x, grid_size.y, false, Image.FORMAT_RGBA8)
	for z in grid_size.y:
		for x in grid_size.x:
			var i := _idx(x, z)
			var alpha := 0.0 if blocked[i] == 1 else 1.0
			img.set_pixel(x, z, Color8(levels[i], 0, 0, int(alpha * 255.0)))
	var err := img.save_png(target)
	if err == OK:
		print("GridTerrain: карта высот сохранена: ", target,
			" (чтобы грузить её на старте, впиши путь в heightmap_path)")
	else:
		print("GridTerrain: не удалось сохранить карту высот в ", target, ", ошибка ", err)
	return err


## Грузит уровни и проходимость из PNG, если он задан и подходит по размеру.
func _load_heightmap() -> bool:
	if heightmap_path.is_empty() or not FileAccess.file_exists(heightmap_path):
		return false
	var img := Image.load_from_file(heightmap_path)
	if img == null:
		push_warning("GridTerrain: не читается карта высот " + heightmap_path)
		return false
	if img.get_width() != grid_size.x or img.get_height() != grid_size.y:
		push_warning("GridTerrain: размер карты высот %dx%d не совпадает с сеткой %dx%d" % [
			img.get_width(), img.get_height(), grid_size.x, grid_size.y])
		return false
	for z in grid_size.y:
		for x in grid_size.x:
			var i := _idx(x, z)
			var px := img.get_pixel(x, z)
			levels[i] = clampi(int(round(px.r * 255.0)), 0, 254)
			blocked[i] = 0 if px.a > 0.5 else 1
	return true


# --------------------------------------------------------------------------
# Публичный API для агентов движения
# --------------------------------------------------------------------------

func is_inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < grid_size.x and c.y < grid_size.y


## Позиция узла (работает и до добавления в дерево).
func _origin() -> Vector3:
	return global_position if is_inside_tree() else position


func cell_from_world(pos: Vector3) -> Vector2i:
	var local := _origin()
	return Vector2i(
		floori((pos.x - local.x) / cell_size),
		floori((pos.z - local.z) / cell_size)
	)


func level_of(c: Vector2i) -> int:
	if not is_inside(c):
		return 0
	return levels[_idx(c.x, c.y)]


## Мировая высота пола клетки (по плавному рельефу).
func surface_y(c: Vector2i) -> float:
	if _cell_h.is_empty() or not is_inside(c):
		return _origin().y + float(level_of(c)) * level_height
	return _origin().y + _cell_h[_idx(c.x, c.y)]


## Мировая высота рельефа в произвольной точке (билинейно по полю высот) —
## по ней GridAgent ведёт тело по склонам.
func surface_height_at(pos: Vector3) -> float:
	var o := _origin()
	return o.y + surface_height_local(pos.x - o.x, pos.z - o.z)


func cell_center_world(c: Vector2i, floor_y := true) -> Vector3:
	var o := _origin()
	var cy := surface_y(c) if floor_y else o.y
	return Vector3(
		o.x + (float(c.x) + 0.5) * cell_size,
		cy,
		o.z + (float(c.y) + 0.5) * cell_size
	)


func cell_center(c: Vector2i) -> Vector3:
	return cell_center_world(c)


func is_walkable(c: Vector2i) -> bool:
	if not is_inside(c):
		return false
	return blocked[_idx(c.x, c.y)] == 0


## Можно ли перейти из клетки from в клетку to (шаг не выше max_step_levels).
func step_ok(from: Vector2i, to: Vector2i) -> bool:
	if not is_walkable(to):
		return false
	return absi(level_of(from) - level_of(to)) <= max_step_levels


## Ближайшая проходимая клетка (поиск по расширяющимся кольцам).
func nearest_walkable_cell(from: Vector2i, radius := 8) -> Vector2i:
	if is_walkable(from):
		return from
	for r in range(1, radius + 1):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var c := Vector2i(from.x + dx, from.y + dz)
				if is_walkable(c):
					return c
	return from


## Путь по клеткам (без стартовой клетки). Пусто, если пути нет.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not built:
		return result
	if not is_walkable(from) or not is_walkable(to):
		return result
	var points: PackedInt64Array = _astar.get_id_path(_idx(from.x, from.y), _idx(to.x, to.y))
	for id: int in points:
		result.append(Vector2i(_cell_x(id), _cell_z(id)))
	return result


func random_walkable_cell(rng: RandomNumberGenerator, max_radius := -1.0) -> Vector2i:
	if _walkable_indices.is_empty():
		return _half_grid()
	var center := cell_center_world(_half_grid(), false)
	for _try in 64:
		var i := _walkable_indices[rng.randi_range(0, _walkable_indices.size() - 1)]
		var c := Vector2i(_cell_x(i), _cell_z(i))
		if max_radius < 0.0:
			return c
		var p := cell_center_world(c, false)
		if Vector2(p.x - center.x, p.z - center.z).length() <= max_radius:
			return c
	return _half_grid()


func random_world_position(max_radius := -1.0) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return cell_center_world(random_walkable_cell(rng, max_radius))


# --------------------------------------------------------------------------
# Генерация
# --------------------------------------------------------------------------

func _build() -> void:
	_rebuild_queued = false
	if grid_size.x < 8 or grid_size.y < 8:
		return
	_generate()
	_ensure_nodes()
	if smooth_surface:
		_build_surface()
	else:
		_build_mesh()
	_build_graph()
	if smooth_surface:
		_build_trees()
		_build_vegetation()
	else:
		_build_props()
	_build_grid_overlay()
	built = true
	rebuilt.emit()


func _request_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_build.call_deferred()


func _idx(x: int, z: int) -> int:
	return z * grid_size.x + x


@warning_ignore("integer_division")
func _cell_x(i: int) -> int:
	return i % grid_size.x


func _cell_z(i: int) -> int:
	@warning_ignore("integer_division")
	var z := i / grid_size.x
	return z


func _half_grid() -> Vector2i:
	@warning_ignore("integer_division")
	var c := Vector2i(grid_size.x / 2, grid_size.y / 2)
	return c


func _is_border(x: int, z: int) -> bool:
	var b := maxi(border_cells, 0)
	return x < b or z < b or x >= grid_size.x - b or z >= grid_size.y - b


func _generate() -> void:
	var w := grid_size.x
	var h := grid_size.y
	var total := w * h
	levels.resize(total)
	tiles.resize(total)
	blocked.resize(total)
	_walkable_indices.clear()

	var shape := FastNoiseLite.new()
	shape.seed = level_seed
	shape.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	shape.frequency = noise_frequency
	shape.fractal_octaves = 3
	shape.fractal_gain = 0.45
	shape.fractal_lacunarity = 2.0

	var detail := FastNoiseLite.new()
	detail.seed = level_seed + 991
	detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detail.frequency = 0.17
	_detail_noise = detail

	# Рельеф можно задать картой высот (PNG) — тогда процедурная генерация
	# не нужна, уровни и проходимость берутся из картинки.
	if _load_heightmap():
		_finish_generate()
		return

	# 1. Базовые высоты: шум, разложенный по целым уровням (террасы).
	for z in h:
		for x in w:
			var n := (shape.get_noise_2d(float(x), float(z)) + 1.0) * 0.5
			n = pow(n, 1.2)
			levels[_idx(x, z)] = clampi(int(round(n * float(max_levels))), 0, max_levels)
			tiles[_idx(x, z)] = TILE_GRASS
			blocked[_idx(x, z)] = 0

	# 2. Первое выравнивание: нигде нет перепада больше max_step_levels.
	#    Оно превращает границы плато в террасы-ступеньки и гарантирует,
	#    что вся карта связна пешком.
	_smooth_steps()

	# 3. Ровная площадь в центре (там спавн игрока) + кольцо-подъём.
	var center := _half_grid()
	var plaza_level := max_levels
	var outer := plaza_radius + 2
	for z in h:
		for x in w:
			var d := Vector2(float(x - center.x), float(z - center.y)).length()
			if d <= float(outer):
				plaza_level = mini(plaza_level, levels[_idx(x, z)])
	var pinned := PackedByteArray()
	pinned.resize(total)
	for z in h:
		for x in w:
			var d := Vector2(float(x - center.x), float(z - center.y)).length()
			if d <= float(plaza_radius):
				levels[_idx(x, z)] = plaza_level
				pinned[_idx(x, z)] = 1
			elif d <= float(outer):
				levels[_idx(x, z)] = plaza_level + int(ceil(d - float(plaza_radius)))
				pinned[_idx(x, z)] = 1

	# 4. Второе выравнивание, но площадь и её кольцо больше не трогаем.
	_smooth_steps(pinned)

	# 5. Бордюр-стена по краю карты.
	var rim_level := mini(max_levels + border_levels, 254)
	for z in h:
		for x in w:
			if _is_border(x, z):
				levels[_idx(x, z)] = rim_level
				blocked[_idx(x, z)] = 1

	# 6. Плитки: трава/тёмная трава/камень по высоте и шуму, площадь — камень.
	for z in h:
		for x in w:
			var i := _idx(x, z)
			if blocked[i] == 1:
				continue
			var d := Vector2(float(x - center.x), float(z - center.y)).length()
			if d <= float(plaza_radius):
				tiles[i] = TILE_STONE
			elif d <= float(plaza_radius) + 2.0:
				tiles[i] = TILE_DIRT
			elif levels[i] >= max_levels:
				tiles[i] = TILE_STONE
			elif detail.get_noise_2d(float(x), float(z)) > 0.12:
				tiles[i] = TILE_GRASS_DARK

	# 7. Дорога: тропа через всю карту, проходящая через площадь.
	_carve_road(center, detail)

	# 8. Препятствия (камни/деревья) — непроходимые клетки с декором.
	_place_obstacles(center)

	_finish_generate()


## Общая часть генерации: список проходимых клеток и поле высот.
func _finish_generate() -> void:
	var total := grid_size.x * grid_size.y
	# 9. Список проходимых клеток (для случайного спавна и т.п.).
	_walkable_indices.clear()
	for i in total:
		if blocked[i] == 0:
			_walkable_indices.append(i)

	# 10. Поле высот (float) — основа плавного рельефа. Сами клетки остаются
	# целочисленными (по ним ходит GridAgent и строится граф), а меш считается
	# по сглаженному полю, поэтому ступени превращаются в склоны.
	_cell_h.resize(total)
	for i in total:
		_cell_h[i] = float(levels[i]) * level_height
	_corner_h.clear()
	_corner_w.clear()


## Выравнивание перепадов: клетка не может быть выше соседа больше чем на
## max_step_levels. Работает только «вниз», поэтому повторяет рельеф, а не
## сглаживает его. Сходится за число шагов ~ размер карты.
func _smooth_steps(pinned := PackedByteArray()) -> void:
	var w := grid_size.x
	var h := grid_size.y
	var max_iter := w + h
	var step := max_step_levels
	for _iter in max_iter:
		var changed := false
		for z in h:
			for x in w:
				var i := _idx(x, z)
				if not pinned.is_empty() and pinned[i] == 1:
					continue
				var lowest := 255
				if x > 0:
					lowest = mini(lowest, levels[i - 1])
				if x < w - 1:
					lowest = mini(lowest, levels[i + 1])
				if z > 0:
					lowest = mini(lowest, levels[i - w])
				if z < h - 1:
					lowest = mini(lowest, levels[i + w])
				if lowest == 255:
					continue
				var limit := lowest + step
				if levels[i] > limit:
					levels[i] = limit
					changed = true
		if not changed:
			break


func _carve_road(center: Vector2i, noise: FastNoiseLite) -> void:
	var w := grid_size.x
	var h := grid_size.y
	var road_center := float(h) * 0.5
	for x in range(border_cells, w - border_cells):
		var t := float(x) / float(w)
		var wave := sin(t * TAU * 2.0) * float(h) * 0.13
		var wobble := noise.get_noise_2d(float(x), 0.0) * 3.0
		var z := int(round(road_center + wave + wobble))
		for dz in range(-road_width, road_width + 1):
			var zz := z + dz
			if zz < 0 or zz >= h:
				continue
			var i := _idx(x, zz)
			if blocked[i] == 1:
				continue
			var d := Vector2(float(x - center.x), float(zz - center.y)).length()
			if d <= float(plaza_radius) + 2.0:
				continue
			tiles[i] = TILE_DIRT


func _place_obstacles(center: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = level_seed * 7 + 13
	var w := grid_size.x
	var h := grid_size.y
	var placed := 0
	var attempts := 0
	while placed < obstacle_clusters and attempts < obstacle_clusters * 40:
		attempts += 1
		var x := rng.randi_range(0, w - 1)
		var z := rng.randi_range(0, h - 1)
		if _is_border(x, z):
			continue
		var d := Vector2(float(x - center.x), float(z - center.y)).length()
		if d <= float(plaza_radius) + 4.0:
			continue
		var i := _idx(x, z)
		if blocked[i] == 1 or tiles[i] != TILE_GRASS:
			continue
		var size := rng.randi_range(1, maxi(obstacle_max_size, 1))
		var cells: Array[Vector2i] = [Vector2i(x, z)]
		while cells.size() < size:
			var base: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
			var dir: Vector2i = CARDINALS[rng.randi_range(0, 3)]
			var next: Vector2i = base + dir
			if not is_inside(next) or _is_border(next.x, next.y):
				break
			var ni := _idx(next.x, next.y)
			if blocked[ni] == 1 or tiles[ni] != TILE_GRASS or cells.has(next):
				break
			cells.append(next)
		for c in cells:
			blocked[_idx(c.x, c.y)] = 1
		placed += 1


# --------------------------------------------------------------------------
# Меш и коллизия
# --------------------------------------------------------------------------

func _ensure_nodes() -> void:
	if _top_mi != null:
		return
	_top_mi = MeshInstance3D.new()
	_top_mi.name = "TopMesh"
	add_child(_top_mi)
	_side_mi = MeshInstance3D.new()
	_side_mi.name = "CliffMesh"
	add_child(_side_mi)
	_body = StaticBody3D.new()
	_body.name = "TerrainBody"
	add_child(_body)
	_collision = CollisionShape3D.new()
	_collision.name = "CollisionShape3D"
	_body.add_child(_collision)
	_grid_mi = MeshInstance3D.new()
	_grid_mi.name = "GridOverlay"
	_grid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_grid_mi)
	_props = Node3D.new()
	_props.name = "Props"
	add_child(_props)
	_veg = MultiMeshInstance3D.new()
	_veg.name = "Vegetation"
	_veg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_veg)


## Квад P0->P1->P2->P3 (по кругу). Нормаль = (P1-P0)x(P2-P0).
## Godot считает лицевыми треугольники, обход которых по часовой стрелке
## (если смотреть на лицевую сторону), поэтому порядок именно такой.
func _add_quad(
	pos: Array, nrm: Array, uv: Array,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2,
	normal: Vector3, faces: Array
) -> void:
	pos.push_back(p0); pos.push_back(p1); pos.push_back(p2)
	pos.push_back(p0); pos.push_back(p2); pos.push_back(p3)
	for i in 6:
		nrm.push_back(normal)
	uv.push_back(u0); uv.push_back(u1); uv.push_back(u2)
	uv.push_back(u0); uv.push_back(u2); uv.push_back(u3)
	faces.push_back(p0); faces.push_back(p1); faces.push_back(p2)
	faces.push_back(p0); faces.push_back(p2); faces.push_back(p3)


func _build_mesh() -> void:
	var w := grid_size.x
	var h := grid_size.y
	var s := cell_size
	var lh := level_height

	var top_pos: Array = []
	var top_nrm: Array = []
	var top_uv: Array = []
	for t in TILE_COUNT:
		top_pos.append([])
		top_nrm.append([])
		top_uv.append([])
	var side_pos: Array = []
	var side_nrm: Array = []
	var side_uv: Array = []
	var faces: Array = []

	var v_scale := level_height / maxf(cliff_world_height, 0.01)

	for z in h:
		for x in w:
			var i := _idx(x, z)
			var lv := levels[i]
			var tile := clampi(tiles[i], 0, TILE_COUNT - 1)
			var x0 := float(x) * s
			var x1 := x0 + s
			var z0 := float(z) * s
			var z1 := z0 + s
			var y := float(lv) * lh

			# --- верхняя грань ---
			var flips := hash(Vector3i(x, z, level_seed))
			var fu := (flips & 1) == 1
			var fv := (flips & 2) == 2
			var uv_a := Vector2(1.0 if fu else 0.0, 1.0 if fv else 0.0)
			var uv_b := Vector2(0.0 if fu else 1.0, 1.0 if fv else 0.0)
			var uv_c := Vector2(0.0 if fu else 1.0, 0.0 if fv else 1.0)
			var uv_d := Vector2(1.0 if fu else 0.0, 0.0 if fv else 1.0)
			_add_quad(
				top_pos[tile], top_nrm[tile], top_uv[tile],
				Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1),
				uv_a, uv_b, uv_c, uv_d,
				Vector3.UP, faces
			)

			# --- стенки обрыва к более низким соседям ---
			# +X
			var nb := level_of(Vector2i(x + 1, z))
			if nb < lv:
				_side_quad(side_pos, side_nrm, side_uv, faces,
					Vector3(x1, float(nb) * lh, z0), Vector3(x1, float(nb) * lh, z1),
					Vector3(x1, y, z1), Vector3(x1, y, z0),
					Vector3.RIGHT, float(lv - nb) * v_scale)
			# -X
			nb = level_of(Vector2i(x - 1, z))
			if nb < lv:
				_side_quad(side_pos, side_nrm, side_uv, faces,
					Vector3(x0, float(nb) * lh, z1), Vector3(x0, float(nb) * lh, z0),
					Vector3(x0, y, z0), Vector3(x0, y, z1),
					Vector3.LEFT, float(lv - nb) * v_scale)
			# +Z
			nb = level_of(Vector2i(x, z + 1))
			if nb < lv:
				_side_quad(side_pos, side_nrm, side_uv, faces,
					Vector3(x1, float(nb) * lh, z1), Vector3(x0, float(nb) * lh, z1),
					Vector3(x0, y, z1), Vector3(x1, y, z1),
					Vector3.BACK, float(lv - nb) * v_scale)
			# -Z
			nb = level_of(Vector2i(x, z - 1))
			if nb < lv:
				_side_quad(side_pos, side_nrm, side_uv, faces,
					Vector3(x0, float(nb) * lh, z0), Vector3(x1, float(nb) * lh, z0),
					Vector3(x1, y, z0), Vector3(x0, y, z0),
					Vector3.FORWARD, float(lv - nb) * v_scale)

	var mesh := ArrayMesh.new()
	for t in TILE_COUNT:
		if top_pos[t].is_empty():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(
				PackedVector3Array(), PackedVector3Array(), PackedVector2Array()))
		else:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(
				PackedVector3Array(top_pos[t]), PackedVector3Array(top_nrm[t]), PackedVector2Array(top_uv[t])))
		mesh.surface_set_material(t, _tile_material(t))
	_top_mi.mesh = mesh

	var side_mesh := ArrayMesh.new()
	side_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(
		PackedVector3Array(side_pos), PackedVector3Array(side_nrm), PackedVector2Array(side_uv)))
	side_mesh.surface_set_material(0, _cliff_material())
	_side_mi.mesh = side_mesh

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(PackedVector3Array(faces))
	_collision.shape = shape
	_body.collision_layer = 1 << maxi(collision_layer_bit - 1, 0)
	_body.collision_mask = 0


## Вертикальная грань обрыва: низ (b_start -> b_end), верх (t_end -> t_start).
func _side_quad(
	pos: Array, nrm: Array, uv: Array, faces: Array,
	b_start: Vector3, b_end: Vector3, t_end: Vector3, t_start: Vector3,
	normal: Vector3, v_span: float
) -> void:
	_add_quad(
		pos, nrm, uv,
		b_start, b_end, t_end, t_start,
		Vector2(0.0, v_span), Vector2(1.0, v_span), Vector2(1.0, 0.0), Vector2(0.0, 0.0),
		normal, faces
	)


func _arrays(pos: PackedVector3Array, nrm: PackedVector3Array, uv: PackedVector2Array) -> Array:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_TEX_UV] = uv
	return arrays


func _load_tile_texture(index: int) -> Texture2D:
	if index < tile_textures.size() and tile_textures[index] != null:
		return tile_textures[index]
	if index < DEFAULT_TILE_PATHS.size():
		return _load_texture(DEFAULT_TILE_PATHS[index])
	return null


## Загружает текстуру как импортированный ресурс, а если импорта ещё нет —
## прямо из png-файла (удобно для свежесгенерированных тайлов).
func _load_texture(path: String) -> Texture2D:
	var res := ResourceLoader.load(path)
	if res is Texture2D:
		return res
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null:
			if not img.has_mipmaps():
				img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	push_warning("GridTerrain: не найдена текстура " + path)
	return null


func _base_material(tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.texture_repeat = true
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.metallic_specular = 0.05
	mat.uv1_scale = Vector3.ONE
	return mat


func _tile_material(tile: int) -> StandardMaterial3D:
	return _base_material(_load_tile_texture(tile))


func _cliff_material() -> StandardMaterial3D:
	var tex := cliff_texture
	if tex == null:
		tex = _load_texture(DEFAULT_CLIFF_PATH)
	return _base_material(tex)


# --------------------------------------------------------------------------
# Граф проходимости (AStar2D по клеткам)
# --------------------------------------------------------------------------

func _build_graph() -> void:
	_astar.clear()
	for z in grid_size.y:
		for x in grid_size.x:
			var i := _idx(x, z)
			_astar.add_point(i, Vector2(float(x), float(z)))
			if blocked[i] == 1:
				_astar.set_point_disabled(i, true)
	var dirs := [
		Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN,
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
	]
	for z in grid_size.y:
		for x in grid_size.x:
			var from := Vector2i(x, z)
			if not is_walkable(from):
				continue
			for d in dirs:
				var to: Vector2i = from + d
				if not step_ok(from, to):
					continue
				if d.x != 0 and d.y != 0:
					# диагональ только через свободные ортогональные клетки
					if not step_ok(from, Vector2i(from.x + d.x, from.y)):
						continue
					if not step_ok(from, Vector2i(from.x, from.y + d.y)):
						continue
				_astar.connect_points(_idx(from.x, from.y), _idx(to.x, to.y), false)


# --------------------------------------------------------------------------
# Декор и отладочная сетка
# --------------------------------------------------------------------------

func _build_props() -> void:
	if _props == null:
		return
	for child in _props.get_children():
		child.queue_free()
	var scene := prop_scene
	if scene == null:
		scene = load(DEFAULT_PROP_PATH) as PackedScene
	if scene == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = level_seed * 31 + 7
	for i in blocked.size():
		if blocked[i] == 0:
			continue
		var x := _cell_x(i)
		var z := _cell_z(i)
		if _is_border(x, z) or rng.randf() > prop_chance:
			continue
		var node := scene.instantiate()
		if node is Sprite3D:
			(node as Sprite3D).pixel_size = 0.01
		_props.add_child(node)
		node.owner = null
		var sc := rng.randf_range(prop_scale.x, prop_scale.y)
		node.scale = Vector3.ONE * sc
		node.rotation.y = rng.randf() * TAU
		var pos := cell_center_world(Vector2i(x, z))
		node.position = pos - _origin()


func _build_grid_overlay() -> void:
	if _grid_mi == null:
		return
	if not show_grid:
		_grid_mi.visible = false
		return
	var s := cell_size
	var pos := PackedVector3Array()
	for z in grid_size.y:
		for x in grid_size.x:
			var y := _cell_y(x, z) + 0.05
			var x0 := float(x) * s
			var z0 := float(z) * s
			pos.push_back(Vector3(x0, y, z0))
			pos.push_back(Vector3(x0 + s, y, z0))
			pos.push_back(Vector3(x0, y, z0))
			pos.push_back(Vector3(x0, y, z0 + s))
	var mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	mesh.surface_set_material(0, _grid_material())
	_grid_mi.mesh = mesh
	_grid_mi.visible = true


func _grid_material() -> StandardMaterial3D:
	if _grid_mat == null:
		_grid_mat = StandardMaterial3D.new()
		_grid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_grid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_grid_mat.disable_receive_shadows = true
	_grid_mat.albedo_color = grid_line_color
	return _grid_mat


# --------------------------------------------------------------------------
# Сеттеры (пересобирают карту в редакторе на лету)
# --------------------------------------------------------------------------

func _set_grid_size(v: Vector2i) -> void: grid_size = v; _request_rebuild()
func _set_cell_size(v: float) -> void: cell_size = v; _request_rebuild()
func _set_level_height(v: float) -> void: level_height = v; _request_rebuild()
func _set_max_step_levels(v: int) -> void: max_step_levels = maxi(v, 1); _request_rebuild()
func _set_max_levels(v: int) -> void: max_levels = clampi(v, 1, 32); _request_rebuild()
func _set_border_cells(v: int) -> void: border_cells = maxi(v, 0); _request_rebuild()
func _set_border_levels(v: int) -> void: border_levels = maxi(v, 1); _request_rebuild()
func _set_level_seed(v: int) -> void: level_seed = v; _request_rebuild()
func _set_noise_frequency(v: float) -> void: noise_frequency = v; _request_rebuild()
func _set_plaza_radius(v: int) -> void: plaza_radius = maxi(v, 1); _request_rebuild()
func _set_road_width(v: int) -> void: road_width = maxi(v, 0); _request_rebuild()
func _set_obstacle_clusters(v: int) -> void: obstacle_clusters = maxi(v, 0); _request_rebuild()
func _set_obstacle_max_size(v: int) -> void: obstacle_max_size = maxi(v, 1); _request_rebuild()
func _set_prop_chance(v: float) -> void: prop_chance = v; _request_rebuild()
func _set_collision_layer_bit(v: int) -> void: collision_layer_bit = clampi(v, 1, 32); _request_rebuild()

func _set_show_grid(v: bool) -> void:
	show_grid = v
	if built and is_inside_tree():
		_build_grid_overlay()

func _set_grid_line_color(v: Color) -> void:
	grid_line_color = v
	_grid_mat = null
	if built and is_inside_tree():
		_build_grid_overlay()


# --------------------------------------------------------------------------
# Плавный рельеф: сглаженное поле высот, склоны вместо ступеней
# --------------------------------------------------------------------------

## Высота клетки по полю высот (плавная), а не по уровню сетки.
func _cell_y(x: int, z: int) -> float:
	if _cell_h.is_empty() or x < 0 or z < 0 or x >= grid_size.x or z >= grid_size.y:
		return float(level_of(Vector2i(x, z))) * level_height
	return _cell_h[_idx(x, z)]


## Высота рельефа в локальных координатах (билинейно по углам клеток).
func surface_height_local(lx: float, lz: float) -> float:
	var cx := clampi(int(floor(lx / cell_size)), 0, grid_size.x - 1)
	var cz := clampi(int(floor(lz / cell_size)), 0, grid_size.y - 1)
	if _corner_h.is_empty():
		return _cell_y(cx, cz)
	var fx := clampf(lx / cell_size, 0.0, float(grid_size.x))
	var fz := clampf(lz / cell_size, 0.0, float(grid_size.y))
	var x0 := clampi(int(floor(fx)), 0, grid_size.x - 1)
	var z0 := clampi(int(floor(fz)), 0, grid_size.y - 1)
	var tx := fx - float(x0)
	var tz := fz - float(z0)
	var h00 := _corner_h[_corner_index(x0, z0)]
	var h10 := _corner_h[_corner_index(x0 + 1, z0)]
	var h01 := _corner_h[_corner_index(x0, z0 + 1)]
	var h11 := _corner_h[_corner_index(x0 + 1, z0 + 1)]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func _corner_index(cx: int, cz: int) -> int:
	var stride := grid_size.x + 1
	return clampi(cz, 0, grid_size.y) * stride + clampi(cx, 0, grid_size.x)


## Нормаль угла по градиенту поля высот (для гладкого освещения склонов).
func _corner_normal(cx: int, cz: int) -> Vector3:
	var xm := _corner_h[_corner_index(cx - 1, cz)]
	var xp := _corner_h[_corner_index(cx + 1, cz)]
	var zm := _corner_h[_corner_index(cx, cz - 1)]
	var zp := _corner_h[_corner_index(cx, cz + 1)]
	return Vector3(xm - xp, 2.0 * cell_size, zm - zp).normalized()


## Крутизна склона в угле (0 — ровно, 1 — почти стена).
func _corner_slope(cx: int, cz: int) -> float:
	var xm := _corner_h[_corner_index(cx - 1, cz)]
	var xp := _corner_h[_corner_index(cx + 1, cz)]
	var zm := _corner_h[_corner_index(cx, cz - 1)]
	var zp := _corner_h[_corner_index(cx, cz + 1)]
	var dx := (xp - xm) / (2.0 * cell_size)
	var dz := (zp - zm) / (2.0 * cell_size)
	return sqrt(dx * dx + dz * dz)


## Центр дороги (в клетках) для координаты x — та же кривая, что в _carve_road.
func _road_center(x_cells: float) -> float:
	var h := float(grid_size.y)
	var t := x_cells / float(maxi(grid_size.x, 1))
	var wave := sin(t * TAU * 2.0) * h * 0.13
	var wobble := 0.0
	if _detail_noise != null:
		wobble = _detail_noise.get_noise_2d(x_cells, 0.0) * 3.0
	return h * 0.5 + wave + wobble


## Веса четырёх текстур в углу сетки: r — тёмная трава, g — земля,
## b — камень, a — трава. Считаются из непрерывных функций, поэтому пятна
## получаются органичными и не совпадают с клетками.
func _corner_weights(cx: int, cz: int) -> Color:
	var fx := float(cx)
	var fz := float(cz)

	var slope := _corner_slope(cx, cz)
	var height := _corner_h[_corner_index(cx, cz)]

	# камень: крутые склоны и верхние плато
	var stone := smoothstep(0.26, 0.62, slope)
	var top := inverse_lerp(_min_h, _max_h, height)
	stone = maxf(stone, smoothstep(0.70, 0.97, top) * 0.85)

	# земля: мягкая лента дороги
	var dirt := 0.0
	if road_enabled:
		var dd := absf(fz - _road_center(fx))
		dirt = 1.0 - smoothstep(road_half_width, road_half_width + 1.7, dd)

	# площадь в центре карты — каменная
	var center := _half_grid()
	var pd := Vector2(fx - float(center.x), fz - float(center.y)).length()
	stone = maxf(stone, (1.0 - smoothstep(float(plaza_radius) - 0.5, float(plaza_radius) + 1.2, pd)) * 0.95)

	# пятна тёмной травы
	var dark := 0.0
	if _detail_noise != null:
		dark = smoothstep(-0.1, 0.45, _detail_noise.get_noise_2d(fx * 0.9, fz * 0.9)) * 0.9

	var grass := maxf(0.0, 1.0 - stone - dirt - dark)
	return Color(dark, dirt, stone, grass)


## Сглаживает целочисленный рельеф так, чтобы ступени стали склонами.
## Бордюр карты не трогаем — он остаётся каменной стеной.
func _build_height_field() -> void:
	var w := grid_size.x
	var h := grid_size.y
	var total := w * h
	if _cell_h.size() != total:
		_cell_h.resize(total)
		for i in total:
			_cell_h[i] = float(levels[i]) * level_height

	var fixed := PackedByteArray()
	fixed.resize(total)
	for z in h:
		for x in w:
			if _is_border(x, z):
				fixed[_idx(x, z)] = 1

	# Пределы берём из исходного поля: ровные площадки остаются ровными,
	# размазываются только ступени.
	var lo := PackedFloat32Array()
	var hi := PackedFloat32Array()
	lo.resize(total)
	hi.resize(total)
	for z in h:
		for x in w:
			var i := _idx(x, z)
			var mn := _cell_h[i]
			var mx := _cell_h[i]
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var nx := x + dx
					var nz := z + dz
					if nx < 0 or nz < 0 or nx >= w or nz >= h:
						continue
					var ni := _idx(nx, nz)
					if fixed[ni] == 1:
						continue
					mn = minf(mn, _cell_h[ni])
					mx = maxf(mx, _cell_h[ni])
			lo[i] = mn
			hi[i] = mx

	for _it in maxi(smooth_iterations, 1):
		var changed := false
		for z in h:
			for x in w:
				var i := _idx(x, z)
				if fixed[i] == 1:
					continue
				var sum := _cell_h[i] * 4.0
				var cnt := 4.0
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dz == 0:
							continue
						var nx := x + dx
						var nz := z + dz
						if nx < 0 or nz < 0 or nx >= w or nz >= h:
							continue
						var ni := _idx(nx, nz)
						if fixed[ni] == 1:
							continue
						var wgt := 1.0 if (dx == 0 or dz == 0) else 0.7
						sum += _cell_h[ni] * wgt
						cnt += wgt
				var v := clampf(sum / cnt, lo[i], hi[i])
				if absf(v - _cell_h[i]) > 0.0005:
					_cell_h[i] = v
					changed = true
		if not changed:
			break

	_min_h = INF
	_max_h = -INF
	for z in h:
		for x in w:
			if fixed[_idx(x, z)] == 1:
				continue
			_min_h = minf(_min_h, _cell_h[_idx(x, z)])
			_max_h = maxf(_max_h, _cell_h[_idx(x, z)])
	if _min_h > _max_h:
		_min_h = 0.0
		_max_h = level_height


## Высоты и веса текстур по углам клеток.
func _build_corner_field() -> void:
	var w := grid_size.x
	var h := grid_size.y
	var count := (w + 1) * (h + 1)
	_corner_h.resize(count)
	_corner_w.resize(count)

	for cz in h + 1:
		for cx in w + 1:
			var sum := 0.0
			var cnt := 0
			for dz in range(-1, 0):
				for dx in range(-1, 0):
					var nx := cx + dx
					var nz := cz + dz
					if nx < 0 or nz < 0 or nx >= w or nz >= h:
						continue
					sum += _cell_h[_idx(nx, nz)]
					cnt += 1
			_corner_h[cz * (w + 1) + cx] = sum / float(cnt) if cnt > 0 else 0.0

	# веса считаем вторым проходом: им нужны уже готовые высоты соседей
	for cz in h + 1:
		for cx in w + 1:
			_corner_w[cz * (w + 1) + cx] = _corner_weights(cx, cz)


## Меш плавного рельефа: одна поверхность со смешиванием текстур по
## вершинным весам + вертикальная стенка по краю карты.
func _build_surface() -> void:
	_build_height_field()
	_build_corner_field()

	var w := grid_size.x
	var h := grid_size.y
	var s := cell_size
	var uv_scale := 1.0 / maxf(texture_world_size, 0.01)

	var pos: Array = []
	var nrm: Array = []
	var uv: Array = []
	var col: Array = []
	var faces: Array = []

	for z in h:
		for x in w:
			var c00 := _corner_index(x, z)
			var c10 := _corner_index(x + 1, z)
			var c11 := _corner_index(x + 1, z + 1)
			var c01 := _corner_index(x, z + 1)

			var p00 := Vector3(float(x) * s, _corner_h[c00], float(z) * s)
			var p10 := Vector3(float(x + 1) * s, _corner_h[c10], float(z) * s)
			var p11 := Vector3(float(x + 1) * s, _corner_h[c11], float(z + 1) * s)
			var p01 := Vector3(float(x) * s, _corner_h[c01], float(z + 1) * s)

			var n00 := _corner_normal(x, z)
			var n10 := _corner_normal(x + 1, z)
			var n11 := _corner_normal(x + 1, z + 1)
			var n01 := _corner_normal(x, z + 1)

			var k00 := _corner_w[c00]
			var k10 := _corner_w[c10]
			var k11 := _corner_w[c11]
			var k01 := _corner_w[c01]

			var u00 := Vector2(p00.x * uv_scale, p00.z * uv_scale)
			var u10 := Vector2(p10.x * uv_scale, p10.z * uv_scale)
			var u11 := Vector2(p11.x * uv_scale, p11.z * uv_scale)
			var u01 := Vector2(p01.x * uv_scale, p01.z * uv_scale)

			pos.push_back(p00); pos.push_back(p10); pos.push_back(p11)
			pos.push_back(p00); pos.push_back(p11); pos.push_back(p01)
			nrm.push_back(n00); nrm.push_back(n10); nrm.push_back(n11)
			nrm.push_back(n00); nrm.push_back(n11); nrm.push_back(n01)
			uv.push_back(u00); uv.push_back(u10); uv.push_back(u11)
			uv.push_back(u00); uv.push_back(u11); uv.push_back(u01)
			col.push_back(k00); col.push_back(k10); col.push_back(k11)
			col.push_back(k00); col.push_back(k11); col.push_back(k01)
			faces.push_back(p00); faces.push_back(p10); faces.push_back(p11)
			faces.push_back(p00); faces.push_back(p11); faces.push_back(p01)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(pos)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(nrm)
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(uv)
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(col)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _terrain_material())
	_top_mi.mesh = mesh

	_build_skirt()

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(PackedVector3Array(faces))
	_collision.shape = shape
	_body.collision_layer = 1 << maxi(collision_layer_bit - 1, 0)
	_body.collision_mask = 0


## Вертикальная стенка по внешнему краю карты, чтобы плато читалось снаружи.
func _build_skirt() -> void:
	var w := grid_size.x
	var h := grid_size.y
	var s := cell_size
	var base := _min_h - level_height * 2.0 - 1.0
	var v_scale := 1.0 / maxf(cliff_world_height, 0.01)
	var pos: Array = []
	var nrm: Array = []
	var uv: Array = []
	var faces: Array = []
	for x in w:
		_skirt_quad(pos, nrm, uv, faces,
			Vector2(float(x), 0.0), Vector2(float(x + 1), 0.0), Vector3.FORWARD, base, v_scale, s)
		_skirt_quad(pos, nrm, uv, faces,
			Vector2(float(x + 1), float(h)), Vector2(float(x), float(h)), Vector3.BACK, base, v_scale, s)
	for z in h:
		_skirt_quad(pos, nrm, uv, faces,
			Vector2(0.0, float(z + 1)), Vector2(0.0, float(z)), Vector3.LEFT, base, v_scale, s)
		_skirt_quad(pos, nrm, uv, faces,
			Vector2(float(w), float(z)), Vector2(float(w), float(z + 1)), Vector3.RIGHT, base, v_scale, s)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(
		PackedVector3Array(pos), PackedVector3Array(nrm), PackedVector2Array(uv)))
	mesh.surface_set_material(0, _cliff_material())
	_side_mi.mesh = mesh


func _skirt_quad(
	pos: Array, nrm: Array, uv: Array, faces: Array,
	start: Vector2, end: Vector2, normal: Vector3, base: float, v_scale: float, s: float
) -> void:
	var hs := _corner_h[_corner_index(int(start.x), int(start.y))]
	var he := _corner_h[_corner_index(int(end.x), int(end.y))]
	_add_quad(
		pos, nrm, uv,
		Vector3(start.x * s, base, start.y * s),
		Vector3(end.x * s, base, end.y * s),
		Vector3(end.x * s, maxf(he, base), end.y * s),
		Vector3(start.x * s, maxf(hs, base), start.y * s),
		Vector2(0.0, (hs - base) * v_scale), Vector2(1.0, (he - base) * v_scale),
		Vector2(1.0, 0.0), Vector2(0.0, 0.0),
		normal, faces
	)


func _terrain_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var shader := load("res://world/grid_terrain.gdshader") as Shader
	if shader == null:
		return mat
	mat.shader = shader
	var grass := _load_tile_texture(TILE_GRASS)
	if grass != null:
		mat.set_shader_parameter("tex_grass", grass)
		mat.set_shader_parameter("tex_macro", grass)
	var dark := _load_tile_texture(TILE_GRASS_DARK)
	if dark != null:
		mat.set_shader_parameter("tex_grass_dark", dark)
	var dirt := _load_tile_texture(TILE_DIRT)
	if dirt != null:
		mat.set_shader_parameter("tex_dirt", dirt)
	var stone := _load_tile_texture(TILE_STONE)
	if stone != null:
		mat.set_shader_parameter("tex_stone", stone)
	return mat


# --------------------------------------------------------------------------
# Декор: деревья на закрытых клетках и живая трава вокруг
# --------------------------------------------------------------------------

## Деревья стоят на непроходимых клетках — сразу видно, куда не пройти.
func _build_trees() -> void:
	if _props == null:
		return
	for child in _props.get_children():
		child.queue_free()
	var tex := _load_texture(tree_texture_path)
	if tex == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = level_seed * 31 + 7
	for i in blocked.size():
		if blocked[i] == 0:
			continue
		var x := _cell_x(i)
		var z := _cell_z(i)
		if _is_border(x, z) or rng.randf() > prop_chance:
			continue
		var sprite := Sprite3D.new()
		sprite.texture = tex
		sprite.pixel_size = 0.01
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.shaded = true
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sprite.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
		sprite.scale = Vector3.ONE * rng.randf_range(tree_scale.x, tree_scale.y)
		_props.add_child(sprite)
		sprite.owner = null
		sprite.position = cell_center_world(Vector2i(x, z)) - _origin() + Vector3(
			rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.35, 0.35))


## Трава, цветы, кусты и камни — один MultiMesh с билбордами на ветру.
func _build_vegetation() -> void:
	if _veg == null:
		return
	_veg.multimesh = null
	var atlas := _load_texture("res://assets/generated/plant_atlas.png")
	if atlas == null or _walkable_indices.is_empty() or vegetation_amount <= 0:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	var shader := load("res://world/grid_props.gdshader") as Shader
	if shader == null:
		return
	mat.shader = shader
	mat.set_shader_parameter("tex", atlas)
	mat.set_shader_parameter("sprite_size", Vector2.ONE)
	mat.set_shader_parameter("atlas_tiles", 2.0)
	mat.set_shader_parameter("wind_strength", 0.10)
	mat.set_shader_parameter("wind_speed", 1.25)
	mat.set_shader_parameter("tint_variation", 0.2)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = vegetation_amount
	mm.custom_aabb = AABB(
		Vector3(-cell_size, _min_h - 4.0, -cell_size),
		Vector3(
			float(grid_size.x) * cell_size + cell_size * 2.0,
			(_max_h - _min_h) + 16.0,
			float(grid_size.y) * cell_size + cell_size * 2.0
		)
	)

	var rng := RandomNumberGenerator.new()
	rng.seed = level_seed * 17 + 3
	var placed := 0
	var attempts := 0
	var max_attempts := vegetation_amount * 8
	while placed < vegetation_amount and attempts < max_attempts:
		attempts += 1
		var ci := _walkable_indices[rng.randi_range(0, _walkable_indices.size() - 1)]
		var cx := _cell_x(ci)
		var cz := _cell_z(ci)
		if _corner_slope(cx, cz) > vegetation_max_slope:
			continue
		var density := 0.5
		if _detail_noise != null:
			density = clampf((_detail_noise.get_noise_2d(float(cx) * 0.55, float(cz) * 0.55) + 1.0) * 0.5, 0.0, 1.0)
		if rng.randf() > density * vegetation_density + 0.12:
			continue

		var lx := (float(cx) + 0.5 + rng.randf_range(-0.45, 0.45)) * cell_size
		var lz := (float(cz) + 0.5 + rng.randf_range(-0.45, 0.45)) * cell_size
		var ly := surface_height_local(lx, lz)

		var r := rng.randf()
		var frame := 0.0
		if r > 0.5 and r <= 0.72:
			frame = 1.0
		elif r > 0.72 and r <= 0.9:
			frame = 2.0
		elif r > 0.9:
			frame = 3.0

		var sc := rng.randf_range(vegetation_scale.x, vegetation_scale.y)
		if frame == 3.0:
			sc *= 0.7  # камни поменьше
		mm.set_instance_transform(placed, Transform3D(
			Basis().scaled(Vector3.ONE * sc), Vector3(lx, ly, lz)))
		mm.set_instance_custom_data(placed, Color(rng.randf(), frame, rng.randf(), 0.0))
		placed += 1

	mm.visible_instance_count = placed
	_veg.multimesh = mm
	_veg.material_override = mat


# --------------------------------------------------------------------------
# Сеттеры плавного рельефа и растительности
# --------------------------------------------------------------------------

func _set_smooth_surface(v: bool) -> void: smooth_surface = v; _request_rebuild()
func _set_smooth_iterations(v: int) -> void: smooth_iterations = maxi(v, 0); _request_rebuild()
func _set_texture_world_size(v: float) -> void: texture_world_size = maxf(v, 0.1); _request_rebuild()
func _set_road_enabled(v: bool) -> void: road_enabled = v; _request_rebuild()
func _set_road_half_width(v: float) -> void: road_half_width = maxf(v, 0.1); _request_rebuild()
func _set_vegetation_amount(v: int) -> void: vegetation_amount = maxi(v, 0); _request_rebuild()
func _set_vegetation_scale(v: Vector2) -> void: vegetation_scale = v; _request_rebuild()
func _set_vegetation_density(v: float) -> void: vegetation_density = v; _request_rebuild()
func _set_vegetation_slope(v: float) -> void: vegetation_max_slope = v; _request_rebuild()
func _set_tree_texture(v: String) -> void: tree_texture_path = v; _request_rebuild()
func _set_tree_scale(v: Vector2) -> void: tree_scale = v; _request_rebuild()


# --------------------------------------------------------------------------
# Редактирование рельефа
# --------------------------------------------------------------------------

## Режим лепки рельефа мышью (включается клавишей E).
var sculpt_enabled := false


## Быстрая пересборка после правки: рельеф, коллизия и граф путей.
## Декор (трава, деревья) пересобирается отдельно по клавише B.
func _refresh_after_edit() -> void:
	if not is_inside_tree():
		return
	_build_surface()
	_build_graph()
	rebuilt.emit()


func _set_heightmap_path(v: String) -> void:
	heightmap_path = v
	_request_rebuild()


func _set_sculpt_radius(v: float) -> void:
	sculpt_radius = clampf(v, 0.5, 30.0)
