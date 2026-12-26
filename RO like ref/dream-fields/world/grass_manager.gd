extends Node3D
class_name GrassChunkManager

@export var grass_mesh: Mesh
@export var grass_material: ShaderMaterial
@export var chunk_size: float = 16.0
@export var view_radius_chunks: int = 3
@export var blades_per_chunk: int = 400

# Clumped Scatter (Плотность)
@export var density_noise: FastNoiseLite
@export_range(0.0, 1.0) var clump_threshold: float = 0.45
@export var scale_by_noise: bool = true

# Дальность видимости
@export var visibility_range_end: float = 50.0
@export var visibility_range_end_margin: float = 10.0

# Масштаб травинок
@export var grass_scale_min: float = 0.8
@export var grass_scale_max: float = 1.2

var _active: Dictionary = {}    # Vector2i -> MultiMeshInstance3D
var _free_pool: Array = []      # Переиспользуемые узлы
var _player: Node3D
var _last_center: Vector2i = Vector2i(999999, 999999)

func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")

func _process(_delta: float) -> void:
	if not _player:
		return
	var center := _world_to_chunk(_player.global_position)
	if center == _last_center:
		return
	_last_center = center
	_update_chunks(center)

func _world_to_chunk(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / chunk_size), floori(pos.z / chunk_size))

func _update_chunks(center: Vector2i) -> void:
	var needed: Dictionary = {}
	for x in range(-view_radius_chunks, view_radius_chunks + 1):
		for z in range(-view_radius_chunks, view_radius_chunks + 1):
			needed[Vector2i(center.x + x, center.y + z)] = true

	for coord in _active.keys():
		if not needed.has(coord):
			var mmi: MultiMeshInstance3D = _active[coord]
			mmi.visible = false
			_free_pool.append(mmi)
			_active.erase(coord)

	for coord in needed.keys():
		if not _active.has(coord):
			_spawn_chunk(coord)

func _get_or_create_mmi() -> MultiMeshInstance3D:
	if _free_pool.size() > 0:
		return _free_pool.pop_back()
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = grass_mesh
	mm.instance_count = blades_per_chunk
	mmi.multimesh = mm
	mmi.material_override = grass_material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	
	mmi.visibility_range_end = visibility_range_end
	mmi.visibility_range_end_margin = visibility_range_end_margin
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	
	add_child(mmi)
	return mmi

func _spawn_chunk(coord: Vector2i) -> void:
	var mmi := _get_or_create_mmi()
	var mm := mmi.multimesh
	
	# Позиция чанка строго в плоскости Y = 0
	var chunk_origin := Vector3(coord.x * chunk_size, 0.0, coord.y * chunk_size)
	mmi.global_position = chunk_origin

	var spawned_count := 0
	var max_attempts := blades_per_chunk * 4
	var attempts := 0

	while spawned_count < blades_per_chunk and attempts < max_attempts:
		attempts += 1
		
		var local_x := randf_range(0.0, chunk_size)
		var local_z := randf_range(0.0, chunk_size)

		# Маска плотности
		var noise_factor := 1.0
		if density_noise:
			var world_x := chunk_origin.x + local_x
			var world_z := chunk_origin.z + local_z
			var raw_noise := (density_noise.get_noise_2d(world_x, world_z) + 1.0) * 0.5
			if raw_noise < clump_threshold:
				continue
			noise_factor = remap(raw_noise, clump_threshold, 1.0, 0.3, 1.0)

		# Y жестко зафиксирован на 0.0
		var local_pos := Vector3(local_x, position.y, local_z)
		
		var base_scale := randf_range(grass_scale_min, grass_scale_max)
		if scale_by_noise:
			base_scale *= noise_factor
			
		var basis := Basis(Vector3.UP, randf_range(0.0, TAU)).scaled(Vector3.ONE * base_scale)
		
		mm.set_instance_transform(spawned_count, Transform3D(basis, local_pos))
		spawned_count += 1

	mm.visible_instance_count = spawned_count
	mmi.visible = true
	_active[coord] = mmi
