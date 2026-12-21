@tool
extends MultiMeshInstance3D

const MeshFactory = preload("res://lol/mesh_factory.gd")
const GrassFactory = preload("res://lol/grass_factory.gd")

const DEFAULT_TARGET_LAYER_IDS: Array[int] = [1]

@export var target_layer_ids: Array[int] = DEFAULT_TARGET_LAYER_IDS

var terrain: Terrain3D
var chunk_pos := Vector2i.ZERO
var chunk_size := 32.0

var density := 1.0
var blade_width := Vector2(0.01, 0.02)
var blade_height := Vector2(0.04, 0.08)
var sway_yaw := Vector2(0.0, 10.0)
var sway_pitch := Vector2(0.04, 0.08)

var source_mesh: Mesh
var grass_material: Material
var chunk_global_position := Vector3.ZERO

var density_noise: FastNoiseLite
var noise_threshold := 0.45
var noise_edge_softness := 0.2


func setup(
	new_terrain: Terrain3D,
	new_chunk_pos: Vector2i,
	new_chunk_size: float,
	new_source_mesh: Mesh,
	new_density: float,
	new_blade_width: Vector2,
	new_blade_height: Vector2,
	new_sway_yaw: Vector2,
	new_sway_pitch: Vector2,
	new_grass_material: Material,
	new_density_noise: FastNoiseLite = null,
	new_noise_threshold: float = 0.45,
	new_noise_edge_softness: float = 0.2,
	new_target_layer_ids: Array[int] = DEFAULT_TARGET_LAYER_IDS,
	new_visual_layers: int = 1
):
	terrain = new_terrain
	chunk_pos = new_chunk_pos
	chunk_size = new_chunk_size
	source_mesh = new_source_mesh
	density = new_density
	blade_width = new_blade_width
	blade_height = new_blade_height
	sway_yaw = new_sway_yaw
	sway_pitch = new_sway_pitch
	grass_material = new_grass_material
	density_noise = new_density_noise
	noise_threshold = new_noise_threshold
	noise_edge_softness = new_noise_edge_softness
	target_layer_ids = new_target_layer_ids
	
	# Применяем слой рендеринга для MultiMeshInstance3D
	layers = new_visual_layers

	chunk_global_position = Vector3(
		chunk_pos.x * chunk_size,
		0.0,
		chunk_pos.y * chunk_size
	)
	global_position = chunk_global_position
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func build():
	if terrain == null or source_mesh == null or grass_material == null:
		return

	var spawns: Array = GrassFactory.generate(
		source_mesh,
		density,
		blade_width,
		blade_height,
		sway_pitch,
		sway_yaw
	)
	if spawns.is_empty():
		return

	var cell_size := 2.0
	var cells_per_side := int(ceil(chunk_size / cell_size))
	var valid_mask := PackedByteArray()
	valid_mask.resize(cells_per_side * cells_per_side)
	for cz in cells_per_side:
		for cx in cells_per_side:
			var sample_pos := chunk_global_position + Vector3(
				(cx + 0.5) * cell_size - chunk_size * 0.5, 0.0,
				(cz + 0.5) * cell_size - chunk_size * 0.5
			)
			var tex_info: Vector3 = terrain.data.get_texture_id(sample_pos)
			var id_base := int(tex_info.x)
			var id_overlay := int(tex_info.y)
			var blend := tex_info.z
			var is_valid := id_base in target_layer_ids \
				or (id_overlay in target_layer_ids and blend > 0.1)
			valid_mask[cz * cells_per_side + cx] = 1 if is_valid else 0

	var valid_spawns: Array = []
	valid_spawns.resize(spawns.size())
	var write_index := 0

	for spawn in spawns:
		var transform: Transform3D = spawn[0]
		var local_pos: Vector3 = transform.origin
		var world_pos: Vector3 = chunk_global_position + local_pos

		if density_noise != null:
			var noise01: float = (density_noise.get_noise_2d(world_pos.x, world_pos.z) + 1.0) * 0.5
			var keep_chance: float = clamp((noise01 - noise_threshold) / max(noise_edge_softness, 0.0001), 0.0, 1.0)
			if randf() > keep_chance:
				continue

		var cx := clampi(int((local_pos.x + chunk_size * 0.5) / cell_size), 0, cells_per_side - 1)
		var cz := clampi(int((local_pos.z + chunk_size * 0.5) / cell_size), 0, cells_per_side - 1)
		if valid_mask[cz * cells_per_side + cx] == 0:
			continue

		var height: float = terrain.data.get_height(world_pos)
		if is_nan(height):
			continue

		transform.origin.y = height - chunk_global_position.y
		valid_spawns[write_index] = [transform, spawn[1]]
		write_index += 1

	valid_spawns.resize(write_index)
	if valid_spawns.is_empty():
		return

	multimesh = MultiMesh.new()
	multimesh.mesh = MeshFactory.simple_grass()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = false

	material_override = grass_material
	multimesh.instance_count = valid_spawns.size()

	for index in multimesh.instance_count:
		var s: Array = valid_spawns[index]
		multimesh.set_instance_transform(index, s[0])
		multimesh.set_instance_custom_data(index, s[1])
