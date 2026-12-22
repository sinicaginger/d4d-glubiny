@tool
extends Node3D
## Превью ГЕРОЯ: крути поля config/hero_look.tres (внешность, «Скелет») и спрайтовые поля game_config —
## фигура перестраивается сразу. Со спрайтами (game_config hero_sprites) — ряд сторон: спереди, 3/4, сбоку, сзади…
## и обновляется, как только сохранишь hero.aseprite. Скелет — models/hero_rig.tscn.

@export var look: HeroLookDef:
	set(v):
		look = v
		_dirty = true
## что показывать: как в game_config (hero_sprites / hero_sprites_pixel_art), или принудительно
@export_enum("Как в game_config", "Кубики", "Снимки с кубиков", "Пиксель-арт") var mode := 0:
	set(v):
		mode = v
		_dirty = true
@export var rebuild := false:
	set(v):
		_dirty = true

const SIDES := ["front", "front_left", "left", "back_left", "back", "right"]
var _dirty := true
var _sig := 0
var _t := 0.0

func _cfg() -> GameConfig:
	return load("res://config/game_config.tres") as GameConfig if ResourceLoader.exists("res://config/game_config.tres") else null

func _process(delta: float) -> void:
	_t += delta
	if _t < 0.3 and not _dirty:
		return
	_t = 0.0
	var arr := [mode]
	if look != null:
		for p in look.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE:
				arr.append(look.get(p.name))
	var c := _cfg()
	if c != null:
		arr.append_array([c.hero_sprites, c.hero_sprites_pixel_art, c.hero_sprites_folder, c.hero_sprites_pixel_folder,
			c.hero_sprites_pixel, c.hero_sprites_aseprite, c.hero_sprites_vertical])
		for pth: String in [c.hero_sprites_aseprite, c.hero_sprites_aseprite.get_basename() + ".json"]:
			if pth != "" and FileAccess.file_exists(pth):
				arr.append(FileAccess.get_modified_time(pth))
	var sg := hash(arr)
	if sg != _sig or _dirty:
		_sig = sg
		_dirty = false
		_build()

func _build() -> void:
	var holder := get_node_or_null("Heroes")
	if holder == null:
		holder = Node3D.new()
		holder.name = "Heroes"
		add_child(holder)   # без owner: в сцену не сохраняется
	for ch in holder.get_children():
		ch.free()
	if not ResourceLoader.exists("res://models/hero_rig.tscn"):
		return
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.9
	var c := _cfg()
	var spr := (c != null and c.hero_sprites) if mode == 0 else mode >= 2
	var pix := (c != null and c.hero_sprites_pixel_art) if mode == 0 else mode == 3
	var folder := "res://sprites/hero_parts/"
	var px := 0.0
	var ase := {}
	if c != null:
		folder = c.hero_sprites_pixel_folder if pix else c.hero_sprites_folder
		px = c.hero_sprites_pixel if pix else 0.0
		if spr and pix and c.hero_sprites_aseprite != "" and FileAccess.file_exists(c.hero_sprites_aseprite):
			ase = PartSprite.ase_parts(c.hero_sprites_aseprite)
	var ps := load("res://models/hero_rig.tscn") as PackedScene
	if not spr:
		var yaws := [0.0, 90.0, 180.0]
		for i in 3:
			var m := ps.instantiate() as Node3D
			m.set_script(null)   # без походки: стоит как есть
			HeroVox.apply(m, look, mat)
			m.position = Vector3((float(i) - 1.0) * 1.2, 0, 0)
			m.rotation.y = deg_to_rad(yaws[i])
			holder.add_child(m)
		return
	# спрайты: ряд сторон, каждая фигура показывает свою сторону (картинки смотрят в камеру превью)
	for i in SIDES.size():
		var m := ps.instantiate() as Node3D
		m.set_script(null)
		holder.add_child(m)
		HeroVox.apply(m, look, mat, true, folder, 55.0 if c == null else c.hero_sprites_vertical, px, ase)
		m.position = Vector3((float(i) - float(SIDES.size() - 1) * 0.5) * 0.85, 0, 0)
		for s in m.find_children("HeroVox", "Sprite3D", true, false):
			s.set("fixed_side", SIDES[i])
