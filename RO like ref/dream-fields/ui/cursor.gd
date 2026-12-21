extends Node

var cursor_default: ImageTexture
var cursor_talk: ImageTexture
var cursor_loot: ImageTexture
var cursor_attack: ImageTexture
var current_cursor_state: String = "default"

var _game_viewport: SubViewport
var _game_container: SubViewportContainer
var _hovered_target: Node = null


func _ready():
	_setup_cursors()


func _setup_cursors():
	var default_image = load("res://entities/mobs/test_sprites/cursor.png").get_image()
	default_image.resize(default_image.get_width() * 2, default_image.get_height() * 2, Image.INTERPOLATE_NEAREST)
	cursor_default = ImageTexture.create_from_image(default_image)

	var talk_image = load("res://ui/cursor_talk.png").get_image()
	talk_image.resize(talk_image.get_width() * 2, talk_image.get_height() * 2, Image.INTERPOLATE_NEAREST)
	cursor_talk = ImageTexture.create_from_image(talk_image)

	var loot_image = load("res://ui/cursor_hand.png").get_image()
	loot_image.resize(loot_image.get_width() * 2, loot_image.get_height() * 2, Image.INTERPOLATE_NEAREST)
	cursor_loot = ImageTexture.create_from_image(loot_image)

	var attack_image = load("res://ui/cursor_attack.png").get_image()
	attack_image.resize(attack_image.get_width() * 2, attack_image.get_height() * 2, Image.INTERPOLATE_NEAREST)
	cursor_attack = ImageTexture.create_from_image(attack_image)

	Input.set_custom_mouse_cursor(cursor_default, Input.CURSOR_ARROW, Vector2(0, 0))


#func _input(event):
	#if not (event is InputEventMouseMotion):
		#return
#
	#if not _resolve_game_viewport():
		#_set_state("default")
		#_set_hovered_target(null)
		#return
#
	#var hovered := get_viewport().gui_get_hovered_control()
	#if hovered != null and hovered != _game_container:
		#_set_state("default")
		#_set_hovered_target(null)
		#return
#
	#_update_hover_cursor(event.position)
#
#
#func _resolve_game_viewport() -> bool:
	#if _game_viewport and is_instance_valid(_game_viewport):
		#return true
#
	#_game_viewport = get_tree().get_first_node_in_group("game_viewport")
	#if _game_viewport == null:
		#push_warning("CursorManager: нет ноды в группе 'game_viewport'.")
		#return false
#
	#_game_container = _game_viewport.get_parent() as SubViewportContainer
	#if _game_container == null:
		#push_warning("CursorManager: родитель SubViewport — не SubViewportContainer.")
		#return false
#
	#return true

var _ui_viewport: SubViewport


func _input(event):
	if not (event is InputEventMouseMotion):
		return

	if not _resolve_game_viewport():
		_set_state("default")
		_set_hovered_target(null)
		return

	if _ui_viewport != null and _ui_viewport.gui_get_hovered_control() != null:
		_set_state("default")
		_set_hovered_target(null)
		return

	_update_hover_cursor(event.position)


func _resolve_game_viewport() -> bool:
	if _ui_viewport == null or not is_instance_valid(_ui_viewport):
		_ui_viewport = get_tree().get_first_node_in_group("ui_viewport") as SubViewport

	if _game_viewport and is_instance_valid(_game_viewport) and _game_container:
		return true

	_game_viewport = get_tree().get_first_node_in_group("game_viewport") as SubViewport
	if _game_viewport == null:
		push_warning("CursorManager: нет ноды в группе 'game_viewport'.")
		return false

	_game_container = _game_viewport.get_parent() as SubViewportContainer
	if _game_container == null:
		push_warning("CursorManager: родитель SubViewport — не SubViewportContainer.")
		return false

	return true

func _update_hover_cursor(screen_pos: Vector2):
	var cam := get_tree().get_first_node_in_group("player_cam")#_game_viewport.get_camera_3d()
	if cam == null:
		_set_state("default")
		_set_hovered_target(null)
		return

	var local_pos: Vector2 = (screen_pos - _game_container.global_position) * (Vector2(_game_viewport.size) / _game_container.size)

	var from = cam.project_ray_origin(local_pos)
	var to = from + cam.project_ray_normal(local_pos) * 1000.0

	var query = PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true

	var owner_body = _find_owner_body(cam)
	if owner_body:
		query.exclude = [owner_body.get_rid()]

	var result = cam.get_world_3d().direct_space_state.intersect_ray(query)

	var new_state = "default"
	var new_target: Node = null

	if result:
		var mob_hit = _find_ancestor_with_method(result.collider, "take_damage")
		var npc_hit = _find_ancestor_with_method(result.collider, "talk")
		var loot_hit = _find_ancestor_with_method(result.collider, "take")

		if mob_hit:
			new_state = "mob"
			new_target = mob_hit
		elif npc_hit:
			new_state = "npc"
			new_target = npc_hit
		elif loot_hit:
			new_state = "loot"

	_set_state(new_state)
	_set_hovered_target(new_target)


func _set_hovered_target(target: Node) -> void:
	if target == _hovered_target:
		return

	if is_instance_valid(_hovered_target) and _hovered_target.has_method("set_hovered"):
		_hovered_target.set_hovered(false)

	_hovered_target = target

	if is_instance_valid(_hovered_target) and _hovered_target.has_method("set_hovered"):
		_hovered_target.set_hovered(true)


func _set_state(new_state: String):
	if new_state == current_cursor_state:
		return

	current_cursor_state = new_state

	match current_cursor_state:
		"mob":
			Input.set_custom_mouse_cursor(cursor_attack, Input.CURSOR_ARROW, Vector2(0, 0))
		"npc":
			Input.set_custom_mouse_cursor(cursor_talk, Input.CURSOR_ARROW, Vector2(0, 0))
		"loot":
			Input.set_custom_mouse_cursor(cursor_loot, Input.CURSOR_ARROW, Vector2(0, 0))
		"default":
			Input.set_custom_mouse_cursor(cursor_default, Input.CURSOR_ARROW, Vector2(0, 0))


func _find_owner_body(node: Node) -> Node:
	var n = node
	while n:
		if n is PhysicsBody3D:
			return n
		n = n.get_parent()
	return null


func _find_ancestor_with_method(node: Node, method_name: String) -> Node:
	var n = node
	while n:
		if n.has_method(method_name):
			return n
		n = n.get_parent()
	return null
