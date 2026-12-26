extends "res://scripts/dungeon/13b2_news.gd"
# ГЛУБИНЫ · подземелье · ЧЁРНАЯ ОБВОДКА ПЕРСОНАЖЕЙ: кого обводить (как — scripts/common/char_ink.gd)
# Цепочка файлов: 01_data → … → 13_hud → 13b_voxel_sprites → 13b2_news → 13b3_ink → 13c_menu → dungeon.gd (каждый расширяет предыдущий).
#
# Настройки — config/ink.tres (InkDef). Новые люди, существа и птицы попадают сюда сами: HeroVox, CreatureLook и BirdLook
# записывают себя в группы. Врагов берём из enemies. Обходим только тех, кто рядом, по нескольку за кадр.

const INK_FILE := "res://config/ink.tres"
const INK_EVERY := 0.25      # за сколько секунд обойти всех, кто рядом

var _ink := CharInk.new()
var _ink_d: InkDef = null
var _ink_sig: Array = []     # с какими галочками обведено сейчас
var _ink_who: Array = []     # [фигура, показывать ли]
var _ink_i := 0
var _ink_t := 0.0

func _inkd() -> InkDef:
	if _ink_d == null:
		_ink_d = load(INK_FILE) as InkDef if ResourceLoader.exists(INK_FILE) else null
		if _ink_d == null:
			_ink_d = InkDef.new()
	return _ink_d

func _ink_tick(delta: float) -> void:
	var d := _inkd()
	var on := d.enabled and d.width > 0.0
	var sig := [on, d.far, d.hero, d.people, d.mobs, d.creatures, d.birds] if on else [false]
	if sig != _ink_sig:
		if not _ink_sig.is_empty():
			_ink.clear(get_tree())
		_ink_sig = sig
		_ink_who.clear()
		_ink_t = 0.0
	if not on or cam == null or world_root == null:
		return
	_ink.look(d.width, d.color)
	_ink_t -= delta
	if _ink_t <= 0.0:
		_ink_t = INK_EVERY
		_ink.far = d.far
		_ink.skip_layers = LAYER_MARKS | LAYER_BEAMS
		_ink_who = _ink_near(d)
		_ink_i = 0
	var to := mini(_ink_who.size(), _ink_i + maxi(1, ceili(float(_ink_who.size()) / 10.0)))
	while _ink_i < to:
		var w: Array = _ink_who[_ink_i]
		_ink_i += 1
		if is_instance_valid(w[0]):
			_ink.dress(w[0], w[1])
	_ink.follow()

func _ink_near(d: InkDef) -> Array:
	var out: Array = []
	var at := cam.global_position
	var r := (d.far + 5.0) * (d.far + 5.0)
	var near := func(n: Variant) -> bool:
		return is_instance_valid(n) and n is Node3D and (n as Node3D).is_visible_in_tree() and at.distance_squared_to((n as Node3D).global_position) < r
	if d.hero and near.call(tp_root):
		out.append([tp_root, true])
	if d.mobs:
		for e: Dictionary in enemies:
			if near.call(e["node"]):
				out.append([e["node"], (e["spr"] as Sprite3D).modulate.a > 0.5])   # тает — без обводки (призраки прозрачны на четверть, они с ней)
	for g: Array in [[d.people, CharInk.PEOPLE], [d.creatures, CharInk.BEASTS], [d.birds, CharInk.BIRDS]]:
		if not g[0]:
			continue
		for n in get_tree().get_nodes_in_group(g[1]):
			if near.call(n) and world_root.is_ancestor_of(n) and not (is_instance_valid(tp_root) and tp_root.is_ancestor_of(n)):
				out.append([n, true])
	if d.birds and near.call(mount_node) and not mount_node.is_in_group(CharInk.BIRDS):
		out.append([mount_node, true])   # своя модель птицы
	return out
