@tool
extends Node3D

const GrassChunk = preload("res://world/grass_gpt/grass_chunk_gpt.gd")

@export var terrain: Terrain3D:
	set(value):
		terrain = value
		_request_rebuild()

@export var player: Node3D

@export var grass_material: Material:
	set(value):
		grass_material = value
		_request_rebuild()

@export_flags_3d_render var visual_layers: int = 1:
	set(value):
		visual_layers = value
		_request_rebuild()

@export var chunk_size: float = 32.0:
	set(value):
		chunk_size = value
		_request_rebuild()

@export var view_distance: int = 3:
	set(value):
		view_distance = value
		_request_rebuild()

@export var unload_margin: int = 1

@export var density: float = 1.0:
	set(value):
		density = max(0.1, value)
		_request_rebuild()

@export var blade_width: Vector2 = Vector2(0.01, 0.02):
	set(value):
		blade_width = value
		_request_rebuild()

@export var blade_height: Vector2 = Vector2(0.04, 0.08):
	set(value):
		blade_height = value
		_request_rebuild()

@export var sway_yaw: Vector2 = Vector2(0.0, 10.0):
	set(value):
		sway_yaw = value
		_request_rebuild()

@export var sway_pitch: Vector2 = Vector2(0.04, 0.08):
	set(value):
		sway_pitch = value
		_request_rebuild()

@export_group("Density Noise")
@export var density_noise: FastNoiseLite:
	set(value):
		density_noise = value
		_request_rebuild()

@export var noise_threshold: float = 0.45:
	set(value):
		noise_threshold = value
		_request_rebuild()

@export var noise_edge_softness: float = 0.2:
	set(value):
		noise_edge_softness = value
		_request_rebuild()

var chunks: Dictionary = {}
var current_chunk := Vector2i(999999, 999999)
var creation_queue: Array[Vector2i] = []
var _rebuild_pending := false


func _ready():
	if Engine.is_editor_hint():
		update_chunks(true)
		return

	if terrain == null or player == null or grass_material == null:
		return

	update_chunks(true)


func _process(_delta):
	if not creation_queue.is_empty():
		var chunk_pos: Vector2i = creation_queue.pop_front()
		if is_chunk_in_view(chunk_pos) and not chunks.has(chunk_pos):
			build_single_chunk(chunk_pos)

	if Engine.is_editor_hint() and player == null:
		return

	var new_chunk: Vector2i = get_player_chunk()
	if new_chunk != current_chunk:
		update_chunks(false)


func get_player_chunk() -> Vector2i:
	var pos: Vector3 = global_position
	if player != null:
		pos = player.global_position

	return Vector2i(
		floori(pos.x / chunk_size),
		floori(pos.z / chunk_size)
	)


func is_chunk_in_view(chunk_pos: Vector2i) -> bool:
	var p_chunk := get_player_chunk()
	return (
		abs(chunk_pos.x - p_chunk.x) <= view_distance and
		abs(chunk_pos.y - p_chunk.y) <= view_distance
	)


func _request_rebuild() -> void:
	if _rebuild_pending:
		return
	_rebuild_pending = true
	call_deferred("rebuild_all_chunks")


func rebuild_all_chunks():
	_rebuild_pending = false

	if not is_inside_tree():
		return

	creation_queue.clear()
	for chunk_pos in chunks.keys():
		remove_chunk(chunk_pos)
	chunks.clear()
	current_chunk = Vector2i(999999, 999999)

	update_chunks(true)


func update_chunks(force: bool):
	if terrain == null or grass_material == null:
		return

	var new_chunk: Vector2i = get_player_chunk()

	if not force and new_chunk == current_chunk:
		return

	current_chunk = new_chunk

	var needed: Dictionary = {}
	var new_to_queue: Array[Vector2i] = []

	for x in range(
		current_chunk.x - view_distance,
		current_chunk.x + view_distance + 1
	):
		for z in range(
			current_chunk.y - view_distance,
			current_chunk.y + view_distance + 1
		):
			var chunk_pos := Vector2i(x, z)
			needed[chunk_pos] = true

			if not chunks.has(chunk_pos) and not creation_queue.has(chunk_pos):
				new_to_queue.append(chunk_pos)

	new_to_queue.sort_custom(func(a: Vector2i, b: Vector2i):
		var dist_a = a.distance_squared_to(current_chunk)
		var dist_b = b.distance_squared_to(current_chunk)
		return dist_a < dist_b
	)

	for pos in new_to_queue:
		creation_queue.append(pos)

	var unload_radius := view_distance + unload_margin
	for chunk_pos in chunks.keys():
		var dist := maxi(abs(chunk_pos.x - current_chunk.x), abs(chunk_pos.y - current_chunk.y))
		if dist > unload_radius:
			remove_chunk(chunk_pos)


func build_single_chunk(chunk_pos: Vector2i):
	var chunk = GrassChunk.new()
	chunk.name = "Grass_%d_%d" % [chunk_pos.x, chunk_pos.y]
	add_child(chunk)

	var source_mesh = PlaneMesh.new()
	source_mesh.size = Vector2(chunk_size, chunk_size)

	chunk.setup(
		terrain,
		chunk_pos,
		chunk_size,
		source_mesh,
		density,
		blade_width,
		blade_height,
		sway_yaw,
		sway_pitch,
		grass_material,
		density_noise,
		noise_threshold,
		noise_edge_softness,
		[1],          # target_layer_ids
		visual_layers # visual_layers
	)

	chunks[chunk_pos] = chunk
	chunk.build()


func remove_chunk(chunk_pos: Vector2i):
	if not chunks.has(chunk_pos):
		return

	var chunk: Node = chunks[chunk_pos]
	if is_instance_valid(chunk):
		chunk.queue_free()

	chunks.erase(chunk_pos)

#@tool
#extends Node3D
#
#const GrassChunk = preload("res://world/grass_gpt/grass_chunk_gpt.gd")
#
#@export var terrain: Terrain3D:
	#set(value):
		#terrain = value
		#_request_rebuild()
#
#@export var player: Node3D
#
#@export var grass_material: Material:
	#set(value):
		#grass_material = value
		#_request_rebuild()
#
#@export var chunk_size: float = 32.0:
	#set(value):
		#chunk_size = value
		#_request_rebuild()
#
#@export var view_distance: int = 3:
	#set(value):
		#view_distance = value
		#_request_rebuild()
#
#@export var unload_margin: int = 1
#
#@export var density: float = 1.0:
	#set(value):
		#density = max(0.1, value)
		#_request_rebuild()
#
#@export var blade_width: Vector2 = Vector2(0.01, 0.02):
	#set(value):
		#blade_width = value
		#_request_rebuild()
#
#@export var blade_height: Vector2 = Vector2(0.04, 0.08):
	#set(value):
		#blade_height = value
		#_request_rebuild()
#
#@export var sway_yaw: Vector2 = Vector2(0.0, 10.0):
	#set(value):
		#sway_yaw = value
		#_request_rebuild()
#
#@export var sway_pitch: Vector2 = Vector2(0.04, 0.08):
	#set(value):
		#sway_pitch = value
		#_request_rebuild()
#
#@export_group("Density Noise")
#@export var density_noise: FastNoiseLite:
	#set(value):
		#density_noise = value
		#_request_rebuild()
#
#@export var noise_threshold: float = 0.45:
	#set(value):
		#noise_threshold = value
		#_request_rebuild()
#
#@export var noise_edge_softness: float = 0.2: # <-- ДОБАВЛЕНО = 0.2
	#set(value):
		#noise_edge_softness = value
		#_request_rebuild()
#
#var chunks: Dictionary = {}
#var current_chunk := Vector2i(999999, 999999)
#var creation_queue: Array[Vector2i] = []
#var _rebuild_pending := false
#
#
#func _ready():
	#if Engine.is_editor_hint():
		#update_chunks(true)
		#return
#
	#if terrain == null or player == null or grass_material == null:
		#return
#
	#update_chunks(true)
#
#
#func _process(_delta):
	#if not creation_queue.is_empty():
		#var chunk_pos: Vector2i = creation_queue.pop_front()
		#if is_chunk_in_view(chunk_pos) and not chunks.has(chunk_pos):
			#build_single_chunk(chunk_pos)
#
	#if Engine.is_editor_hint() and player == null:
		#return
#
	#var new_chunk: Vector2i = get_player_chunk()
	#if new_chunk != current_chunk:
		#update_chunks(false)
#
#
#func get_player_chunk() -> Vector2i:
	#var pos: Vector3 = global_position
	#if player != null:
		#pos = player.global_position
#
	#return Vector2i(
		#floori(pos.x / chunk_size),
		#floori(pos.z / chunk_size)
	#)
#
#
#func is_chunk_in_view(chunk_pos: Vector2i) -> bool:
	#var p_chunk := get_player_chunk()
	#return (
		#abs(chunk_pos.x - p_chunk.x) <= view_distance and
		#abs(chunk_pos.y - p_chunk.y) <= view_distance
	#)
#
#
#func _request_rebuild() -> void:
	## Копится любое число раз за один кадр (например при загрузке сцены,
	## когда сразу несколько свойств проставляются одно за другим), но
	## реально пересоберёт только один раз, отложенно — уже после того,
	## как все свойства ноды точно проставлены.
	#if _rebuild_pending:
		#return
	#_rebuild_pending = true
	#call_deferred("rebuild_all_chunks")
#
#
#func rebuild_all_chunks():
	#_rebuild_pending = false
#
	#if not is_inside_tree():
		#return
#
	#creation_queue.clear()
	#for chunk_pos in chunks.keys():
		#remove_chunk(chunk_pos)
	#chunks.clear()
	#current_chunk = Vector2i(999999, 999999)
#
	#update_chunks(true)
#
#
#func update_chunks(force: bool):
	#if terrain == null or grass_material == null:
		#return
#
	#var new_chunk: Vector2i = get_player_chunk()
#
	#if not force and new_chunk == current_chunk:
		#return
#
	#current_chunk = new_chunk
#
	#var needed: Dictionary = {}
	#var new_to_queue: Array[Vector2i] = []
#
	#for x in range(
		#current_chunk.x - view_distance,
		#current_chunk.x + view_distance + 1
	#):
		#for z in range(
			#current_chunk.y - view_distance,
			#current_chunk.y + view_distance + 1
		#):
			#var chunk_pos := Vector2i(x, z)
			#needed[chunk_pos] = true
#
			#if not chunks.has(chunk_pos) and not creation_queue.has(chunk_pos):
				#new_to_queue.append(chunk_pos)
#
	#new_to_queue.sort_custom(func(a: Vector2i, b: Vector2i):
		#var dist_a = a.distance_squared_to(current_chunk)
		#var dist_b = b.distance_squared_to(current_chunk)
		#return dist_a < dist_b
	#)
#
	#for pos in new_to_queue:
		#creation_queue.append(pos)
#
	#var unload_radius := view_distance + unload_margin
	#for chunk_pos in chunks.keys():
		#var dist := maxi(abs(chunk_pos.x - current_chunk.x), abs(chunk_pos.y - current_chunk.y))
		#if dist > unload_radius:
			#remove_chunk(chunk_pos)
#
#
#func build_single_chunk(chunk_pos: Vector2i):
	#var chunk = GrassChunk.new()
	#chunk.name = "Grass_%d_%d" % [chunk_pos.x, chunk_pos.y]
	#add_child(chunk)
#
	#var source_mesh = PlaneMesh.new()
	#source_mesh.size = Vector2(chunk_size, chunk_size)
#
	#chunk.setup(
		#terrain,
		#chunk_pos,
		#chunk_size,
		#source_mesh,
		#density,
		#blade_width,
		#blade_height,
		#sway_yaw,
		#sway_pitch,
		#grass_material,
		#density_noise,
		#noise_threshold,
		#noise_edge_softness
	#)
#
	#chunks[chunk_pos] = chunk
	#chunk.build()
#
#
#func remove_chunk(chunk_pos: Vector2i):
	#if not chunks.has(chunk_pos):
		#return
#
	#var chunk: Node = chunks[chunk_pos]
	#if is_instance_valid(chunk):
		#chunk.queue_free()
#
	#chunks.erase(chunk_pos)
