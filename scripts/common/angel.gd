class_name Angel
extends Node3D
# ФИГУРА АНГЕЛА: тело и два крыла, один материал на всех (shaders/angel.gdshader).
# Из кубиков — models/angel.vox (правится в MagicaVoxel: объекты body, wing_L, wing_R; цвета — какие в файле), гладкая — models/angel.glb.
# life: 0 — каменная статуя, 1 — живой из сна. Настройки — config/angel.tres. Лицом к +Z, начало координат — у подола.

const FILE := "res://config/angel.tres"
const MODEL := "res://models/angel.glb"
const DREAM := "res://models/angel_dream.glb"   # та же поза, но живое лицо: для сна
const VOX := "res://models/angel.vox"
const GRAVES := "res://models/graves.glb"
const GRAVES_VOX := "res://models/graves.vox"
const GRAVE_CUBE := 0.063   # сторона кубика у надгробий, м: как у статуи обычного роста
const TALL := 2.04          # рост модели вместе с крыльями, м

var mat: ShaderMaterial
var _wings: Array[Node3D] = []
var _rest: Array[Basis] = []
var cube := 0.0             # сторона кубика, м (0 — фигура гладкая)

static var _vox := {}       # разобранный models/angel.vox: "time", "cube", "parts"

static func def() -> AngelDef:
	return load(FILE) as AngelDef if ResourceLoader.exists(FILE) else null

static func make(d: AngelDef, life: float) -> Angel:
	var a := Angel.new()
	a.mat = ShaderMaterial.new()
	a.mat.shader = load("res://shaders/angel.gdshader")
	a.paint(d)
	a.live(life)
	if d.voxel and a._from_cubes():
		return a
	var soft := life > 0.0 and ResourceLoader.exists(DREAM)
	a.mat.set_shader_parameter("face", 1.0 if soft else 0.0)
	var m := (load(DREAM if soft else MODEL) as PackedScene).instantiate() as Node3D
	a.add_child(m)
	for g: Node in m.find_children("*", "MeshInstance3D", true, false):
		(g as MeshInstance3D).material_override = a.mat
		if String(g.name).begins_with("Wing"):
			a._wings.append(g)
			a._rest.append((g as Node3D).basis)
	return a

func paint(d: AngelDef) -> void:
	for k: String in ["robe", "skin", "hair", "lips", "feather", "aura", "glow", "stone", "moss"]:
		mat.set_shader_parameter(k, d.get(k))

func live(k: float) -> void:
	mat.set_shader_parameter("life", k)

func _from_cubes() -> bool:
	var v := _cubes()
	if v.is_empty():
		return false
	cube = v["cube"]
	mat.set_shader_parameter("cube", cube)
	for q: Dictionary in v["parts"]:
		var g := MeshInstance3D.new()
		g.mesh = q["mesh"]
		g.position = q["at"]
		g.material_override = mat
		g.set_instance_shader_parameter("shift", q["at"])
		add_child(g)
		if q["wing"]:
			_wings.append(g)
			_rest.append(g.basis)
	return true

static func _cubes() -> Dictionary:
	var time := FileAccess.get_modified_time(VOX)
	if _vox.get("time", -1) == time:
		return _vox
	if not FileAccess.file_exists(VOX):
		return {}
	var f := VoxFile.read(VOX)
	if f.has("error"):
		push_warning("%s: %s. Показываю гладкого ангела" % [VOX, f["error"]])
		return {}
	var pal: Array[Color] = f["palette"]
	var all := {}
	var parts: Array[Dictionary] = []   # {"wing", "cells"}
	var low := 1 << 20
	var high := -low
	for o: Dictionary in f["objects"]:
		var nm := String(o["name"]).to_lower()
		if o["hidden"] or nm.begins_with("_"):
			continue
		var cells := {}
		var src: Dictionary = o["cells"]
		for p: Vector3i in src:   # в MagicaVoxel вверх — z, лицом к −y
			var c := Vector3i(p.x, p.z, -1 - p.y)
			cells[c] = pal[int(src[p])]
			low = mini(low, c.y)
			high = maxi(high, c.y)
		all.merge(cells)
		parts.append({"wing": nm.begins_with("wing"), "cells": cells})
	if all.is_empty():
		return {}
	var s := TALL / float(high - low + 1)
	for q: Dictionary in parts:
		var at := Vector3(0, -low, 0)
		if q["wing"]:   # крыло поворачивается у спины
			var a := Vector3(INF, INF, INF)
			var b := -a
			for c: Vector3i in q["cells"]:
				a = a.min(Vector3(c))
				b = b.max(Vector3(c) + Vector3.ONE)
			at = Vector3(-(a.x if a.x + b.x > 0.0 else b.x), -lerpf(a.y, b.y, 0.6), -b.z)
			q["at"] = Vector3(-at.x, -at.y - low, -at.z) * s
		else:
			q["at"] = Vector3.ZERO
		q["mesh"] = cube_mesh(q["cells"], all, s, at)
		q.erase("cells")
	_vox = {"time": time, "cube": s, "parts": parts}
	return _vox

## кубики → сетка. cells: Vector3i → Color; all — всё, что бросает тень на щели; at — сдвиг в кубиках.
## Каждая грань одного цвета; в прозрачности цвета — тень (1 — открыто, 0 — глубоко в щели)
static func cube_mesh(cells: Dictionary, all: Dictionary, s: float, at := Vector3.ZERO) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for d: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]:
		var e := Vector3i(absi(d.y) + absi(d.z), absi(d.x), 0)
		var g := Vector3i(0, absi(d.z), absi(d.x) + absi(d.y))
		var around: Array[Vector3i] = [e, -e, g, -g, e + g, e - g, g - e, -e - g]
		var turn := Vector3(e).cross(Vector3(g)).dot(Vector3(d)) < 0.0
		for p: Vector3i in cells:
			var o := p + d
			if cells.has(o):
				continue
			var shut := 0.0
			for r in around:
				if all.has(o + r):
					shut += 0.075
			for k in 5:
				if all.has(o + d * k):
					shut += 0.45 - 0.08 * k
					break
			var col: Color = cells[p]
			col.a = 1.0 - minf(shut, 0.9)
			var q := (Vector3(p) + at + Vector3(maxi(d.x, 0), maxi(d.y, 0), maxi(d.z, 0))) * s
			var i := v.size()
			v.append_array([q, q + Vector3(e) * s, q + Vector3(e + g) * s, q + Vector3(g) * s])
			for k in 4:
				n.append(Vector3(d))
				c.append(col)
			ix.append_array([i, i + 1, i + 2, i, i + 2, i + 3] if turn else [i, i + 2, i + 1, i, i + 3, i + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## камень под ногами из таких же кубиков: size и deep в кубиках, верх на высоте 0; верхняя плита уже на один
func cube_block(size: int, lip: int, deep: int) -> MeshInstance3D:
	var cells := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for y in range(-deep, 0):
		var h := size / 2 - (2 if y >= -lip else 0)
		for x in range(-h, h):
			for z in range(-h, h):
				var ex := x == -h or x == h - 1
				var ez := z == -h or z == h - 1
				var top := y == -1 or y == -lip - 1
				if not (ex or ez or y == -1 or y == -lip - 1 and (absi(x * 2 + 1) > size - 6 or absi(z * 2 + 1) > size - 6)):
					continue   # середину никто не видит
				if ex and ez or (ex or ez) and top and rng.randf() < 0.12:
					continue   # углы и края сколоты
				cells[Vector3i(x, y, z)] = Color.WHITE
	var g := MeshInstance3D.new()
	g.mesh = cube_mesh(cells, cells, cube)
	g.material_override = mat
	return g

## надгробия и кресты вокруг статуи: гладкие из models/graves.glb или, если ангел из кубиков, из models/graves.vox. Начало координат — на земле
func graves() -> Array[Mesh]:
	var out: Array[Mesh] = []
	if cube > 0.0 and FileAccess.file_exists(GRAVES_VOX):
		var f := VoxFile.read(GRAVES_VOX)
		for o: Dictionary in f.get("objects", []):
			if o["hidden"] or String(o["name"]).begins_with("_"):
				continue
			var cells := {}
			var lo := INF
			var hi := -INF
			for p: Vector3i in o["cells"]:
				cells[Vector3i(p.x, p.z, -1 - p.y)] = f["palette"][int(o["cells"][p])]
				lo = minf(lo, p.x)
				hi = maxf(hi, p.x + 1)
			var m := cube_mesh(cells, cells, GRAVE_CUBE, Vector3(-(lo + hi) * 0.5, 0, 0))   # в файле они стоят в ряд
			out.append(m)
	elif ResourceLoader.exists(GRAVES):
		var s := (load(GRAVES) as PackedScene).instantiate()
		for g: Node in s.find_children("*", "MeshInstance3D", true, false):
			out.append((g as MeshInstance3D).mesh)
		s.free()
	return out

## крылья дышат: open — насколько раскрыты сверх обычного, рад
func wings(open: float, up := 0.0) -> void:
	for i in _wings.size():
		var s := 1.0 if _wings[i].position.x > 0.0 else -1.0
		_wings[i].basis = Basis.from_euler(Vector3(0.0, open * s, up * s)) * _rest[i]
