@tool
extends Node3D
## Превью КАМНЕЙ и РАСТЕНИЙ: перетащи в rock файл из res://config/rocks (или в plant материал из
## res://config/materials с «Растением») и крути поля в инспекторе — всё перестраивается сразу.
## Размер кубика — как в игре (game_config look_voxel × world prop_voxel; у растений — look_voxel).

@export var rock: RockDef:
	set(v):
		rock = v
		_dirty = true
@export var plant: MaterialDef:                    ## материал с «Растением» (цветы, куст, гриб…)
	set(v):
		plant = v
		_dirty = true
@export_range(1, 9) var count := 5:                ## сколько вариантов в ряд
	set(v):
		count = v
		_dirty = true
@export var seed := 1:
	set(v):
		seed = v
		_dirty = true
@export var biome: SurfaceBiomeDef:                ## биом для цветов (если у камня biome_colors; пусто — первый биом world.tres)
	set(v):
		biome = v
		_dirty = true
@export var real := false:                         ## показать реалистичный вид (config/real_look.tres) вместо кубиков
	set(v):
		real = v
		_dirty = true
@export var rebuild := false:
	set(v):
		_dirty = true

const REAL := "res://config/real_look.tres"
var _dirty := true
var _sig := 0
var _t := 0.0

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
	for r: Resource in [rock, plant, biome, load(REAL) if real else null]:
		if r == null:
			arr.append(0)
			continue
		for p in r.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE:
				arr.append(r.get(p.name))
	return hash(arr)

func _look() -> float:
	var lv := 0.25
	var gc: Resource = load("res://config/game_config.tres") if ResourceLoader.exists("res://config/game_config.tres") else null
	if gc != null and gc.get("look_voxel") != null:
		lv = float(gc.get("look_voxel"))
	var n := maxi(1, int(round(2.0 / maxf(lv, 0.01))))
	return 2.0 / float(n)

func _prop_voxel() -> int:
	var wd: Resource = load("res://config/world.tres") if ResourceLoader.exists("res://config/world.tres") else null
	return int(wd.get("prop_voxel")) if wd != null and wd.get("prop_voxel") != null else 2

func _biome() -> SurfaceBiomeDef:
	if biome != null:
		return biome
	var wd: Resource = load("res://config/world.tres") if ResourceLoader.exists("res://config/world.tres") else null
	if wd != null and wd.get("biomes") is Array and not (wd.get("biomes") as Array).is_empty():
		return wd.get("biomes")[0]
	return SurfaceBiomeDef.new()

func _build() -> void:
	var holder := get_node_or_null("Items")
	if holder == null:
		holder = Node3D.new()
		holder.name = "Items"
		add_child(holder)   # без owner: в сцену не сохраняется
	for ch in holder.get_children():
		ch.free()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.vertex_color_is_srgb = true
	var t0 := Time.get_ticks_msec()
	var info := ""
	var kit := RealMesh.new(load(REAL) as RealLookDef) if real else null
	if rock != null:
		var b := _biome()
		var step := maxf(rock.size.y * (1.0 + rock.piece_spread), 3.0) + 1.5
		for i in count:
			var make := func(vs: float) -> VoxGrid:
				var rng := RandomNumberGenerator.new()
				rng.seed = hash("rock-preview") + seed * 1000 + i
				return RockGen.build(rock, rng, vs)
			var cols := RockGen.colors(rock, b.cliff_color, b.grass_color)
			var mi := MeshInstance3D.new()
			mi.mesh = kit.rock(rock, make, cols) if kit != null else (make.call(_look() * float(_prop_voxel())) as VoxGrid).mesh(cols, mat, rock.shade)
			mi.position = Vector3((float(i) - float(count - 1) * 0.5) * step, 0, 0)
			holder.add_child(mi)
		info = rock.title
	if plant != null and plant.plant > 0:
		var step := maxf(plant.plant_size * 2.0, 1.2)
		for i in count:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("plant-preview") + seed * 1000 + i
			var mi := MeshInstance3D.new()
			mi.mesh = RealPlant.build(plant, rng, kit) if kit != null else PlantGen.build(plant, rng, _look()).mesh(PlantGen.colors(plant), mat, 0.1)
			mi.position = Vector3((float(i) - float(count - 1) * 0.5) * step, 0, 6.0 if rock != null else 0.0)
			holder.add_child(mi)
		info += ("  ·  " if info != "" else "") + plant.title
	var lbl := get_node_or_null("Info") as Label3D
	if lbl != null:
		lbl.text = "%s — %d мс" % [info if info != "" else "перетащи rock или plant", Time.get_ticks_msec() - t0]
