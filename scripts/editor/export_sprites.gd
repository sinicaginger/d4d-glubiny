extends SceneTree
# Выгружает все встроенные спрайты в PNG-шаблоны: res://sprites/templates/
# Запуск из терминала: godot --headless --path . --script res://scripts/editor/export_sprites.gd
# Дальше: перерисуй шаблон в любом редакторе (Aseprite, Piskel...) и положи в res://sprites/<имя>.png —
# игра возьмёт твою картинку вместо встроенной.

const PixelArt = preload("res://scripts/common/pixel_art.gd")
const SpriteData = preload("res://scripts/data/sprites_data.gd")

func _initialize() -> void:
	var dir := "res://sprites/templates/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var n := 0
	for sname: String in SpriteData.SPR_ROWS.keys():
		PixelArt.image(sname).save_png(dir + sname + ".png")
		n += 1
	print("Сохранено шаблонов: ", n, " в ", dir)
	quit()

