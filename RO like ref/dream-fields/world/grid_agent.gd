class_name GridAgent
extends Node

## Движение тела по клеточной сетке GridTerrain — как ходьба в Ragnarok Online.
##
## Что делает:
##  * держит тело внутри проходимых клеток (стены и обрывы не пускают);
##  * позволяет шагать на max_step_levels уровней вверх/вниз (ступеньки террас);
##  * скользит вдоль стены, если движение упирается в обрыв;
##  * «прилипает» к полу клетки (тело не проваливается, потому что по коллизии
##    ландшафта оно не ходит — ходит по правилам сетки);
##  * если у тела есть свойство go_to_pos (игрок), ведёт его по маршруту A*
##    из мира стен, а не напролом.
##
## Узел должен быть дочерним к телу и считаться ПОСЛЕ него, поэтому
## process_physics_priority выставляется здесь в 10.

@export var enabled := true
## Вести тело по маршруту A* (нужно телу со свойством go_to_pos).
@export var pathfind := true
## Смещение центра тела над полом клетки (половина высоты капсулы).
@export var y_offset := 1.0
@export var y_follow_speed := 14.0
## Телепортировать тело на сетку при первом кадре (нужно спавну).
@export var snap_on_first_frame := true
## Радиус, в котором точка маршрута считается достигнутой.
@export var arrive_radius := 0.3
## Насколько может сместиться цель, чтобы не пересчитывать маршрут.
@export var goal_tolerance := 1.0
@export var repath_cooldown := 0.25
## Сколько секунд упёршегося тела ждать, прежде чем пропустить точку маршрута.
@export var stuck_time := 0.7
@export var terrain_path: NodePath

var terrain: GridTerrain
var body: Node3D

var _last_ok := Vector2.INF
var _path: Array[Vector2i] = []
var _path_index := 0
var _path_active := false
var _goal := Vector3.ZERO
var _goal_valid := false
var _wrote_goal := false
var _last_written := Vector3.INF
var _repath_timer := 0.0
var _stuck_timer := 0.0
var _prev_pos := Vector3.ZERO
var _snapped := false
var _debug_timer := 0.0


func _ready() -> void:
	body = get_parent() as Node3D
	if body == null:
		push_warning("GridAgent: родитель должен быть Node3D (тело)")
		set_physics_process(false)
		return
	process_physics_priority = maxi(process_physics_priority, 10)
	_prev_pos = body.global_position


func _physics_process(delta: float) -> void:
	if not enabled or body == null or not is_instance_valid(body):
		return
	if terrain == null or not is_instance_valid(terrain) or not terrain.built:
		_find_terrain()
		if terrain == null or not terrain.built:
			return

	if not _snapped:
		_snapped = true
		if snap_on_first_frame:
			_snap_to_grid()
		else:
			_last_ok = Vector2(body.global_position.x, body.global_position.z)

	_repath_timer -= delta
	_update_goal()
	_constrain(delta)

	var here := body.global_position
	var moved := Vector2(here.x - _prev_pos.x, here.z - _prev_pos.z).length()
	if moved < 0.02:
		_stuck_timer += delta
	else:
		_stuck_timer = 0.0
	_prev_pos = here

	# ВРЕМЕННАЯ ОТЛАДКА
	_debug_timer -= delta
	if _debug_timer <= 0.0:
		_debug_timer = 0.5
		var dbg_cell := terrain.cell_from_world(here)
		print("[grid] pos=(%.1f, %.2f, %.1f) cell=%s level=%d path=%s wp=%d/%d goal_valid=%s" % [
			here.x, here.y, here.z, str(dbg_cell), terrain.level_of(dbg_cell),
			str(_path_active), _path_index, _path.size(), str(_goal_valid)])


func _find_terrain() -> void:
	if not is_inside_tree():
		return
	if not terrain_path.is_empty():
		var node := get_node_or_null(terrain_path)
		if node is GridTerrain:
			terrain = node
			return
	var found := get_tree().get_first_node_in_group(GridTerrain.GROUP)
	if found is GridTerrain:
		terrain = found


## Ставит тело на ближайшую проходимую клетку (спавн, телепорт, сбились).
func _snap_to_grid() -> void:
	var cell := terrain.cell_from_world(body.global_position)
	if not terrain.is_walkable(cell):
		cell = terrain.nearest_walkable_cell(cell, 16)
		var p := terrain.cell_center_world(cell)
		p.y = terrain.surface_height_at(p) + y_offset
		body.global_position = p
	else:
		body.global_position.y = terrain.surface_height_at(body.global_position) + y_offset
	_last_ok = Vector2(body.global_position.x, body.global_position.z)
	_prev_pos = body.global_position
	if body is CharacterBody3D:
		(body as CharacterBody3D).velocity = Vector3.ZERO


func _constrain(delta: float) -> void:
	var pos := body.global_position
	if _last_ok == Vector2.INF:
		_last_ok = Vector2(pos.x, pos.z)
	var from_cell := terrain.cell_from_world(Vector3(_last_ok.x, pos.y, _last_ok.y))
	if not terrain.is_walkable(from_cell):
		_snap_to_grid()
		return

	var got := _resolve_move(from_cell, Vector2(pos.x, pos.z))
	body.global_position.x = got.x
	body.global_position.z = got.y
	_last_ok = got

	var want_y := terrain.surface_height_at(Vector3(got.x, 0.0, got.y)) + y_offset
	var k := 1.0 - exp(-y_follow_speed * delta)
	body.global_position.y = lerpf(body.global_position.y, want_y, k)
	if body is CharacterBody3D:
		(body as CharacterBody3D).velocity.y = 0.0


## Движение с разделением по осям: во что можно — туда и сдвинулись,
## остальное даёт скольжение вдоль стены.
func _resolve_move(from_cell: Vector2i, want: Vector2) -> Vector2:
	if _cell_walkable(from_cell, want):
		return want
	var move_x := Vector2(want.x, _last_ok.y)
	if absf(want.x - _last_ok.x) > 0.0001 and _cell_walkable(from_cell, move_x):
		return move_x
	var move_z := Vector2(_last_ok.x, want.y)
	if absf(want.y - _last_ok.y) > 0.0001 and _cell_walkable(from_cell, move_z):
		return move_z
	return _last_ok


func _cell_walkable(from_cell: Vector2i, p: Vector2) -> bool:
	return terrain.step_ok(from_cell, terrain.cell_from_world(Vector3(p.x, 0.0, p.y)))


# --------------------------------------------------------------------------
# Маршрут по сетке (для тела со свойством go_to_pos)
# --------------------------------------------------------------------------

func _has_goal_property() -> bool:
	return "go_to_pos" in body


func _update_goal() -> void:
	if not pathfind or not _has_goal_property():
		return
	var raw: Variant = body.get("go_to_pos")

	if raw == null:
		_wrote_goal = false
		if _path_active:
			_advance_waypoint()
		else:
			_goal_valid = false
		return

	var goal: Vector3 = raw

	# Это наша же точка маршрута — просто идём по пути.
	if _wrote_goal and _last_written.is_finite() and goal.is_equal_approx(_last_written):
		if _path_active:
			if _at_waypoint():
				_advance_waypoint()
		elif _goal_valid and _at_goal_xz():
			body.set("go_to_pos", null)
			_goal_valid = false
		return

	# Цель поставил кто-то другой.
	if _goal_valid and goal.distance_to(_goal) <= goal_tolerance:
		# Цель ползёт (погоня за мобом) — не мешаем, идём напрямую.
		_goal = goal
		_path_active = false
		_wrote_goal = false
		return

	if _repath_timer > 0.0 and _path_active:
		_goal = goal
		return

	_start_path(goal)


func _start_path(goal: Vector3) -> void:
	_goal = goal
	_goal_valid = true
	_wrote_goal = false
	_repath_timer = repath_cooldown
	_path.clear()
	_path_index = 0
	_path_active = false
	if terrain == null:
		return

	var from_cell := terrain.cell_from_world(body.global_position)
	if not terrain.is_walkable(from_cell):
		from_cell = terrain.nearest_walkable_cell(from_cell, 16)
	var to_cell := terrain.cell_from_world(goal)
	if not terrain.is_walkable(to_cell):
		to_cell = terrain.nearest_walkable_cell(to_cell, 16)

	var path := terrain.find_path(from_cell, to_cell)
	if path.size() > 1:
		_path = path
		_path_index = 1
		_path_active = true
		_write_waypoint()
	else:
		# Пути нет — идём напрямую и упираемся в стену, как в RO без пути.
		_stuck_timer = 0.0


## Записывает игроку следующую точку маршрута. Когда клетки кончились —
## сама цель, и маршрут заканчивается.
func _write_waypoint() -> void:
	if not _path_active or _path_index >= _path.size():
		_path_active = false
		_last_written = Vector3(_goal.x, body.global_position.y, _goal.z)
		_wrote_goal = true
		body.set("go_to_pos", _last_written)
		return
	var c := _path[_path_index]
	var p := terrain.cell_center_world(c, false)
	_last_written = Vector3(p.x, body.global_position.y, p.z)
	_wrote_goal = true
	body.set("go_to_pos", _last_written)
	_stuck_timer = 0.0


func _advance_waypoint() -> void:
	if not _path_active:
		return
	_path_index += 1
	_write_waypoint()


func _at_waypoint() -> bool:
	if not _path_active or _path_index >= _path.size():
		return true
	var c := _path[_path_index]
	var p := terrain.cell_center_world(c, false)
	var d := Vector2(body.global_position.x - p.x, body.global_position.z - p.z).length()
	if d <= arrive_radius:
		return true
	# Упёрлись (моб, стена) — пропускаем точку, чтобы не буксовать.
	return _stuck_timer >= stuck_time


func _at_goal_xz() -> bool:
	var d := Vector2(body.global_position.x - _goal.x, body.global_position.z - _goal.z).length()
	return d <= arrive_radius
