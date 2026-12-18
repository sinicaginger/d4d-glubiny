@tool
extends Node2D
# ЛОКАЦИЯ НА КАРТЕ МИРА. Двигай узел в редакторе — точка на карте сдвинется (карта 1152×648).
#   loc_id    — уникальный id (по нему запоминается, что локация пройдена)
#   biome     — палитра и враги: crypt, forest, shroom, flooded, forge, abyss
#   floors    — сколько этажей (на последнем — босс), tier — сложность (0 — самая лёгкая)
#   requires  — id локаций; эта открывается, когда пройдена любая из них (пусто — открыта сразу)
#   icon      — значок: tavern, crypt, forest, cave, flooded, forge, abyss, tower
#   levels    — свои уровни из редактора (res://levels/....txt); если заданы, этажи берутся из них по порядку

@export var loc_id := "crypt":
	set(v):
		loc_id = v
		queue_redraw()
@export var title := "Забытая крипта":
	set(v):
		title = v
		queue_redraw()
@export var biome := "crypt"
@export var floors := 3
@export var tier := 0
@export var requires: PackedStringArray = []
@export var icon := "crypt"
@export var levels: PackedStringArray = []
@export_multiline var description := ""

func to_loc() -> Dictionary:
	return {"id": loc_id, "name": title, "biome": biome, "floors": floors, "tier": tier, "levels": Array(levels)}

func is_open() -> bool:
	if requires.is_empty():
		return true
	for r in requires:
		if Game.is_cleared(r):
			return true
	return false

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_circle(Vector2.ZERO, 14.0, Color(1, 0.8, 0.3, 0.6))
		draw_arc(Vector2.ZERO, 14.0, 0, TAU, 24, Color(0, 0, 0), 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(-60, 32), title, HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Color.WHITE)
