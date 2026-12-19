@tool
class_name RoomPrefab
extends Node3D
## КОМНАТА-ЗАГОТОВКА для генератора (game_config → «Генератор подземелья» → стиль «Готовые комнаты»).
## Генератор берёт все сцены из папки res://rooms (кроме тех, чьё имя начинается с «_»), случайно
## расставляет их по этажу, поворачивает и соединяет коридорами. Коридор подходит к клетке «+ Проход».
##
## Как сделать свою: скопируй res://rooms/_template_room.tscn (правый клик → Duplicate), убери «_» из имени.
## В сцене два GridMap с палитрой res://levels/tiles/level_tiles.tres:
##   Tiles   — пол, пещерный пол, вода, пропасть, мост, хрупкая стена, «+ Проход». Пустая клетка = стена.
##             ВЫСОТА ПОЛА — этаж GridMap (поле Floor в верхней панели GridMap): каждый этаж = 0.5 м.
##             Перепад до 0.5 м герой проходит шагом, выше — генератор сам поставит стремянку или лиану.
##   Objects — сундуки, бочки, факелы, ловушки, враги, старт (P) и люк (X). Высота объекта не важна.
## F6 — сыграть этаж, который начинается с этой комнаты.

## тип из каталога комнат: добавляет обстановку и правила этого типа (засада, волны, награда).
## plain — только то, что нарисовано; auto — генератор выберет сам подходящий тип
@export_enum("plain", "auto", "hall", "nest", "gauntlet", "vault", "arena", "barracks", "library", "shrine", "collapsed", "grove") var room_type := "auto"
## start — с неё начинается этаж (нужен P), exit — последняя комната с люком (X или центр), boss — комната босса
@export_enum("any", "start", "exit", "boss") var role := "any"
@export_range(0.0, 10.0, 0.1) var weight := 1.0          ## как часто встречается (0 — никогда)
@export var min_floor := 1                                ## с какого этажа
@export_range(1, 10) var max_per_floor := 2               ## не больше стольких на этаже
@export var biomes: Array[String] = []                    ## в каких биомах (пусто — во всех)
@export var can_rotate := true                            ## генератор может поворачивать и отражать комнату
@export_range(2.4, 14.0, 0.2) var ceiling := 4.0          ## высота потолка над самым высоким полом комнаты, м
@export var auto_enemies := true                          ## кроме нарисованных врагов, генератор добавит свою встречу
@export var auto_decor := true                            ## генератор добавит факелы, бочки и кости

## в редакторе: тёмные стены вокруг пола и тумбы под приподнятым полом, чтобы комнату было видно объёмно
@export var show_walls_in_editor := true:
	set(v):
		show_walls_in_editor = v
		_sig = -1

var _sig := -1
var _t := 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(true)
		return
	set_process(false)
	if get_tree().current_scene == self:
		var g := get_node("/root/Game")
		var locs: Array = g.locations()
		g.start_run.call_deferred((locs[0] as LocationDef).to_dict(), g.run_cls, scene_file_path)

## разбор сцены: клетки пола с высотами, объекты, проходы. Координаты от (0, 0).
func to_prefab() -> Dictionary:
	var tiles: GridMap = get_node_or_null("Tiles")
	var objs: GridMap = get_node_or_null("Objects")
	var cells := {}    # Vector2i -> [символ, высота]
	var marks := {}    # Vector2i -> символ объекта
	if tiles != null:
		for v: Vector3i in tiles.get_used_cells():
			var ch := DungeonLevel.item_char(tiles.mesh_library, tiles.get_cell_item(v))
			if ch == "" or ch == "#":
				continue
			var k := Vector2i(v.x, v.z)
			var h := float(v.y) * tiles.cell_size.y
			if not cells.has(k) or float(cells[k][1]) < h:
				cells[k] = [ch, h]
	if objs != null:
		for v: Vector3i in objs.get_used_cells():
			var ch2 := DungeonLevel.item_char(objs.mesh_library, objs.get_cell_item(v))
			if ch2 == "" or ch2 == "#":
				continue
			var k2 := Vector2i(v.x, v.z)
			marks[k2] = ch2
			if not cells.has(k2):
				cells[k2] = [".", 0.0]
	if cells.is_empty():
		return {}
	var mn := Vector2i(1 << 20, 1 << 20)
	var mx := -mn
	for k3: Vector2i in cells:
		mn = Vector2i(mini(mn.x, k3.x), mini(mn.y, k3.y))
		mx = Vector2i(maxi(mx.x, k3.x), maxi(mx.y, k3.y))
	var c2 := {}
	var m2 := {}
	var doors: Array[Vector2i] = []
	for k4: Vector2i in cells:
		c2[k4 - mn] = cells[k4]
		if String(cells[k4][0]) == "+":
			doors.append(k4 - mn)
	for k5: Vector2i in marks:
		m2[k5 - mn] = marks[k5]
	return {"name": name, "path": scene_file_path, "cells": c2, "marks": m2, "doors": doors, "size": mx - mn + Vector2i.ONE,
		"room_type": room_type, "role": role, "weight": weight, "min_floor": min_floor, "max": max_per_floor,
		"biomes": biomes.duplicate(), "rotate": can_rotate, "ceiling": ceiling, "auto_enemies": auto_enemies,
		"auto_decor": auto_decor}

# ───── превью в редакторе (не сохраняется в сцену, в игре не создаётся) ─────

func _process(delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	_t += delta
	if _t < 0.3:
		return
	_t = 0.0
	var tiles: GridMap = get_node_or_null("Tiles")
	var sig := 0
	if tiles != null and show_walls_in_editor:
		sig = hash([tiles.get_used_cells(), tiles.cell_size, ceiling])
	if sig != _sig:
		_sig = sig
		_build_preview(tiles)

func _build_preview(tiles: GridMap) -> void:
	var old := get_node_or_null("_EditorPreview")
	if old != null:
		old.free()
	if tiles == null or not show_walls_in_editor:
		return
	var floor_h := {}
	var lo := INF
	for v: Vector3i in tiles.get_used_cells():
		var ch := DungeonLevel.item_char(tiles.mesh_library, tiles.get_cell_item(v))
		if ch == "" or ch == "#":
			continue
		var k := Vector2i(v.x, v.z)
		var h := float(v.y) * tiles.cell_size.y
		floor_h[k] = maxf(float(floor_h.get(k, -INF)), h)
		lo = minf(lo, h)
	if floor_h.is_empty():
		return
	var cs := Vector2(tiles.cell_size.x, tiles.cell_size.z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall_c := Color(0.32, 0.27, 0.22)
	var base_c := Color(0.45, 0.4, 0.34)
	for k: Vector2i in floor_h:
		var h: float = floor_h[k]
		# тумба под приподнятым полом
		if h - lo > 0.01:
			_box(st, Vector3(k.x * cs.x, lo, k.y * cs.y), Vector3(cs.x, h - lo, cs.y), base_c)
	# стены там, где рядом нет пола
	var walls := {}
	for k2: Vector2i in floor_h:
		for dy2 in range(-1, 2):
			for dx2 in range(-1, 2):
				var n2 := k2 + Vector2i(dx2, dy2)
				if floor_h.has(n2):
					continue
				walls[n2] = maxf(float(walls.get(n2, -INF)), float(floor_h[k2]))
	for w: Vector2i in walls:
		var top: float = walls[w] + minf(ceiling, 2.5)
		_box(st, Vector3(w.x * cs.x, lo - 0.5, w.y * cs.y), Vector3(cs.x, top - lo + 0.5, cs.y), wall_c)
	var mi := MeshInstance3D.new()
	mi.name = "_EditorPreview"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi, false, Node.INTERNAL_MODE_BACK)   # без owner: в сцену не сохраняется

func _box(st: SurfaceTool, p: Vector3, sz: Vector3, c: Color) -> void:
	var v := [p, p + Vector3(sz.x, 0, 0), p + Vector3(sz.x, 0, sz.z), p + Vector3(0, 0, sz.z)]
	var t := [p + Vector3(0, sz.y, 0), p + Vector3(sz.x, sz.y, 0), p + Vector3(sz.x, sz.y, sz.z), p + Vector3(0, sz.y, sz.z)]
	var quads := [[t[0], t[1], t[2], t[3]], [v[0], v[3], v[2], v[1]], [v[0], v[1], t[1], t[0]],
		[v[1], v[2], t[2], t[1]], [v[2], v[3], t[3], t[2]], [v[3], v[0], t[0], t[3]]]
	for i in quads.size():
		var q: Array = quads[i]
		st.set_color(c.lightened(0.15) if i == 0 else c)
		st.set_normal(((q[1] - q[0]) as Vector3).cross(q[3] - q[0]).normalized() * -1.0)
		for idx in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(q[idx])
