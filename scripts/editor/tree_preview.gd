@tool
extends Node3D
## Превью большого дерева: перетащи в tree файл породы из res://config/trees и крути его поля в инспекторе —
## деревья здесь перестраиваются сразу (раз в ~0.3 с проверяется, поменялось ли что-то).
## Размер кубика — как в игре (game_config look_voxel × world prop_voxel). Цвета — из породы
## (или биома, если у породы стоит biome_colors / у биома tree_recolor).

@export var tree: TreeDef:
	set(v):
		tree = v
		_dirty = true
@export_range(1, 9) var count := 3:                ## сколько вариантов показать в ряд
	set(v):
		count = v
		_dirty = true
@export var seed := 1:                             ## другой сид — другие деревья той же породы
	set(v):
		seed = v
		_dirty = true
@export var biome: SurfaceBiomeDef:                ## биом для цветов (если у породы biome_colors или у биома tree_recolor; пусто — первый биом world.tres)
	set(v):
		biome = v
		_dirty = true
@export var real := false:                         ## показать реалистичный вид (config/real_look.tres) вместо кубиков
	set(v):
		real = v
		_dirty = true
@export var rebuild := false:                      ## нажми, чтобы собрать заново
	set(v):
		_dirty = true

var _dirty := true
var _sig := 0
var _t := 0.0

func _ready() -> void:
	_dirty = true

func _process(delta: float) -> void:
	_t += delta
	if _t < 0.3 and not _dirty:
		return
	_t = 0.0
	var sg := _signature()
	if sg != _sig or _dirty:
		_sig = sg
		_dirty = false
		_build()

func _signature() -> int:
	var arr := [count, seed, real]
	for r: Resource in [tree, biome, _look() if real else null]:
		if r == null:
			arr.append(0)
			continue
		for p in r.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE:
				arr.append(r.get(p.name))
	return hash(arr)

func _look() -> RealLookDef:
	return load("res://config/real_look.tres") as RealLookDef

func _voxel() -> float:
	var lv := 0.25
	var pv := 2
	var gc: Resource = load("res://config/game_config.tres") if ResourceLoader.exists("res://config/game_config.tres") else null
	if gc != null and gc.get("look_voxel") != null:
		lv = float(gc.get("look_voxel"))
	var wd: Resource = load("res://config/world.tres") if ResourceLoader.exists("res://config/world.tres") else null
	if wd != null and wd.get("prop_voxel") != null:
		pv = int(wd.get("prop_voxel"))
	return TreeGen.voxel_size(lv, pv)

func _biome() -> SurfaceBiomeDef:
	if biome != null:
		return biome
	var wd: Resource = load("res://config/world.tres") if ResourceLoader.exists("res://config/world.tres") else null
	if wd != null and wd.get("biomes") is Array and not (wd.get("biomes") as Array).is_empty():
		return wd.get("biomes")[0]
	return SurfaceBiomeDef.new()

func _build() -> void:
	var holder := get_node_or_null("Trees")
	if holder == null:
		holder = Node3D.new()
		holder.name = "Trees"
		add_child(holder)   # без owner: в сцену не сохраняется
	for ch in holder.get_children():
		ch.free()
	if tree == null:
		return
	var b := _biome()
	var bark := tree.bark
	var leaf := tree.leaf
	var leaf2 := tree.leaf2
	if biome != null and biome.get("tree_recolor") == true:
		bark = biome.tree_bark
		leaf = biome.tree_leaf
		leaf2 = biome.tree_leaf2
	elif tree.biome_colors:
		bark = b.trunk_color
		leaf = b.leaf_color
		leaf2 = leaf.lightened(0.18)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.vertex_color_is_srgb = true   # как в игре: цвета в файлах — sRGB
	var vs := _voxel()
	var kit := RealMesh.new(_look()) if real and _look() != null else null
	var t0 := Time.get_ticks_msec()
	var step := maxf(tree.height.y * 1.1, 14.0)
	for i in count:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("preview") + seed * 1000 + i
		var tg := TreeGen.new()
		tg.build(tree, rng, vs)
		var mi := MeshInstance3D.new()
		mi.mesh = kit.tree(tg, bark, leaf, leaf2, false)[0] if kit != null else tg.mesh(bark, leaf, leaf2, mat)
		mi.position = Vector3((float(i) - float(count - 1) * 0.5) * step, 0, 0)
		holder.add_child(mi)
		tg.free_grid()
	var lbl := get_node_or_null("Info") as Label3D
	if lbl != null:
		lbl.text = "%s — %d мс, кубик %.2f м" % [tree.title, Time.get_ticks_msec() - t0, vs]
