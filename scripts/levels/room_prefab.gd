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

func _ready() -> void:
	if Engine.is_editor_hint():
		return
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
