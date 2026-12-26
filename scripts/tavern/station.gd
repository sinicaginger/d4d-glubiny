@tool
extends Node3D
## ПЕРСОНАЖ ИЛИ ТОЧКА ВЗАИМОДЕЙСТВИЯ В ТАВЕРНЕ. Ставь в сцене tavern.tscn куда угодно, всё настраивается в инспекторе.
##   kind = shop — торговец: продаёт улучшения из списка perks (ресурсы PerkDef из res://config/perks)
##   kind = talk — болтает: случайная реплика из lines
##   kind = exit — дверь: открывает окно «В путь» (выбор героя и места)

@export_enum("shop", "talk", "exit") var kind := "shop":
	set(v):
		kind = v
		_rebuild()
@export var title := "Торговец":
	set(v):
		title = v
		_rebuild()
@export_multiline var greeting := ""             ## фраза в окне торговца
@export var perks: Array[PerkDef] = []           ## что продаёт (для kind = shop)
@export_multiline var lines: Array[String] = []  ## реплики (для kind = talk)
@export var portrait: Texture2D                  ## портрет в окне (необязательно)

@export_group("Внешний вид")
## Своя картинка персонажа (билборд). Пусто — встроенный спрайт с именем sprite.
@export var texture: Texture2D:
	set(v):
		texture = v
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
@export var show_name := true:
	set(v):
		show_name = v
		_rebuild()

const PixelArt = preload("res://scripts/common/pixel_art.gd")
var _vis: Node3D

func _ready() -> void:
	_rebuild()

func is_station() -> bool:
	return true

func display_name() -> String:
	return title

func prompt() -> String:
	match kind:
		"exit": return "[E] " + title
		"talk": return "[E] Поговорить: " + title
	return "[E] Торговать: " + title

func _rebuild() -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_vis):
		_vis.queue_free()
	_vis = Node3D.new()
	_vis.name = "_Visual"
	add_child(_vis)
	var tx: Texture2D = texture
	if tx == null and sprite != "":
		tx = PixelArt.tex(sprite)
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
	if show_name:
		var lab := Label3D.new()
		lab.text = title
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.font_size = 36
		lab.pixel_size = 0.006
		lab.outline_size = 8
		lab.modulate = Color(1.0, 0.85, 0.5) if kind != "exit" else Color(0.6, 1.0, 0.7)
		lab.position.y = (sprite_height if tx != null else 2.0) + 0.35
		_vis.add_child(lab)
