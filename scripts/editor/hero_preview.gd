@tool
extends Node3D
## Превью ВНЕШНОСТИ ГЕРОЯ: перетащи в look файл config/hero_look.tres и крути поля —
## фигура перестраивается сразу (спереди, сбоку, сзади). Скелет — models/hero_rig.tscn.

@export var look: HeroLookDef:
	set(v):
		look = v
		_dirty = true
@export var rebuild := false:
	set(v):
		_dirty = true

var _dirty := true
var _sig := 0
var _t := 0.0

func _process(delta: float) -> void:
	_t += delta
	if _t < 0.3 and not _dirty:
		return
	_t = 0.0
	var arr := []
	if look != null:
		for p in look.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE:
				arr.append(look.get(p.name))
	var sg := hash(arr)
	if sg != _sig or _dirty:
		_sig = sg
		_dirty = false
		_build()

func _build() -> void:
	var holder := get_node_or_null("Heroes")
	if holder == null:
		holder = Node3D.new()
		holder.name = "Heroes"
		add_child(holder)   # без owner: в сцену не сохраняется
	for ch in holder.get_children():
		ch.free()
	if not ResourceLoader.exists("res://models/hero_rig.tscn"):
		return
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.9
	var ps := load("res://models/hero_rig.tscn") as PackedScene
	var yaws := [0.0, 90.0, 180.0]
	for i in 3:
		var m := ps.instantiate() as Node3D
		m.set_script(null)   # без походки: стоит как есть
		HeroVox.apply(m, look, mat)
		m.position = Vector3((float(i) - 1.0) * 1.2, 0, 0)
		m.rotation.y = deg_to_rad(yaws[i])
		holder.add_child(m)
