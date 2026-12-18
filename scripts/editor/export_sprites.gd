extends SceneTree
# Выгружает все встроенные спрайты в PNG-шаблоны: res://sprites/templates/
# Запуск из терминала: godot --headless --path . --script res://scripts/editor/export_sprites.gd
# Дальше: перерисуй шаблон в любом редакторе (Aseprite, Piskel...) и положи в res://sprites/<имя>.png —
# игра возьмёт твою картинку вместо встроенной.

const PixelArt = preload("res://scripts/common/pixel_art.gd")
const SpriteData = preload("res://scripts/data/sprites_data.gd")
const MapScript = preload("res://scripts/data/map_icons.gd")

func _initialize() -> void:
	var dir := "res://sprites/templates/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var n := 0
	for sname: String in SpriteData.SPR_ROWS.keys():
		PixelArt.image(sname).save_png(dir + sname + ".png")
		n += 1
	for k: String in MapScript.ICONS.keys():
		_ascii(MapScript.ICONS[k], MapScript.ICON_PAL).save_png(dir + "map_" + k + ".png")
		n += 1
	_ascii(MapScript.HERO, MapScript.HERO_PAL).save_png(dir + "map_hero.png")
	print("Сохранено шаблонов: ", n + 1, " в ", dir)
	quit()

func _ascii(rows: Array, pal: Dictionary) -> Image:
	var w := String(rows[0]).length()
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		var r: String = rows[y]
		for x in mini(w, r.length()):
			var ch := r[x]
			if ch != ".":
				img.set_pixel(x, y, Color(0.08, 0.05, 0.06) if ch == "k" else pal.get(ch, Color.MAGENTA))
	return img
