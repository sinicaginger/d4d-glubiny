# mob_spawner.gd
extends Node3D

@export var mob_scene = preload("res://entities/mobs/slime_mob.tscn")
var spawn_timer : float = 0.0
var spawn_time : float = 2.0
@export var mob_amount = 10
var rad = 60
## Радиус спавна вокруг центра клеточной карты (если в сцене есть GridTerrain).
@export var grid_spawn_radius := 50.0
func _ready():
	for i in mob_amount:
		spawn_mob()
	
func _physics_process(delta):
	spawn_timer -= delta
	if spawn_timer <= 0:
		if get_tree().get_nodes_in_group("mob").size() < mob_amount:
			spawn_mob()
	
func spawn_mob():
	#print("spawned")
	var mob = mob_scene.instantiate()
	# На клеточной карте спавним только на проходимых клетках, иначе мобы
	# появляются в обрывах и падают в пустоту.
	var grid = get_tree().get_first_node_in_group("grid_terrain")
	if grid and grid.has_method("random_world_position"):
		mob.position = grid.random_world_position(grid_spawn_radius)
	else:
		mob.position = position + Vector3(randi_range(-rad,rad),0,randi_range(-rad,rad))
	get_parent().call_deferred("add_child", mob)
	mob.add_to_group("mob")
	spawn_timer = spawn_time
