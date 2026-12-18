@tool
extends Node3D
# ПЕРСОНАЖ ИЛИ ТОЧКА ВЗАИМОДЕЙСТВИЯ В ТАВЕРНЕ. Ставь в сцене tavern.tscn куда угодно.
#   shop_id = "smith" / "alchemist" / "scout" / "trader" — торговец улучшениями (списки в scripts/data/game_data.gd → SHOPS)
#   shop_id = "bar"  — бармен с советами и слухами
#   shop_id = "exit" — дверь на карту мира
# sprite — имя картинки: res://sprites/<sprite>.png или встроенный спрайт (пусто — без картинки).

const PixelArt = preload("res://scripts/common/pixel_art.gd")
const GameData = preload("res://scripts/data/game_data.gd")

@export var shop_id := "smith":
	set(v):
		shop_id = v
		_rebuild()
@export var title := "":
	set(v):
		title = v
		_rebuild()
@export var sprite := "merchant":
	set(v):
		sprite = v
		_rebuild()
@export var tint := Color(1, 1, 1):
	set(v):
		tint = v
		_rebuild()
@export var sprite_height := 1.9:
	set(v):
		sprite_height = v
		_rebuild()

var _vis: Node3D

func _ready() -> void:
	_rebuild()

func is_station() -> bool:
	return true

func display_name() -> String:
	if title != "":
		return title
	if GameData.SHOPS.has(shop_id):
		return String(GameData.SHOPS[shop_id][0])
	match shop_id:
		"bar": return "Бармен Густав"
		"exit": return "Выход на карту мира"
	return shop_id

func _rebuild() -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_vis):
		_vis.queue_free()
	_vis = Node3D.new()
	add_child(_vis)
	if sprite != "":
		var tx := PixelArt.tex(sprite)
		if tx:
			var spr := Sprite3D.new()
			spr.texture = tx
			spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			spr.shaded = true
			spr.modulate = tint
			spr.pixel_size = sprite_height / float(tx.get_height())
			spr.position.y = sprite_height * 0.5
			_vis.add_child(spr)
	var lab := Label3D.new()
	lab.text = display_name()
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.font_size = 36
	lab.pixel_size = 0.006
	lab.outline_size = 8
	lab.modulate = Color(1.0, 0.85, 0.5) if shop_id != "exit" else Color(0.6, 1.0, 0.7)
	lab.position.y = (sprite_height if sprite != "" else 2.0) + 0.35
	_vis.add_child(lab)
