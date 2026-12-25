@tool
class_name PicTex
extends RefCounted
## Картинки для своих шейдеров (гладкая земля, реалистичные деревья и камни): RGBA с мипами.
## При запуске из редактора читается сам PNG: перерисовала и сохранила — painted() это заметит, игра обновится без перезапуска.

var _img := {}      # путь картинки → [время файла, Image]
var _tex := {}      # путь|время → готовая текстура с мипами

func image(t: Texture2D) -> Image:
	var path := t.resource_path
	var file := OS.has_feature("editor") and path.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"] and FileAccess.file_exists(path)
	var mt := int(FileAccess.get_modified_time(path)) if file else 0
	var key := path if path != "" else str(t.get_instance_id())
	if _img.has(key) and int(_img[key][0]) == mt:
		return _img[key][1]
	var im: Image = Image.load_from_file(ProjectSettings.globalize_path(path)) if file else null
	if im == null or im.is_empty():
		im = t.get_image()
	if im == null or im.is_empty():
		return _img[key][1] if _img.has(key) else null   # файл как раз пишется — пока прежняя
	im = im.duplicate() as Image
	if im.is_compressed():
		im.decompress()
	im.clear_mipmaps()
	im.convert(Image.FORMAT_RGBA8)
	_img[key] = [mt, im]
	return im

func stamp(t: Texture2D) -> String:
	if t == null:
		return "-"
	var key := t.resource_path if t.resource_path != "" else str(t.get_instance_id())
	return "%s@%d" % [key, int(_img[key][0]) if _img.has(key) else -1]

static func empty(col: Color, size: int) -> Image:
	var e := Image.create(size, size, false, Image.FORMAT_RGBA8)
	e.fill(col)
	return e

## картинка с уменьшенными копиями (мипами): без них вдали рябит. Нет картинки — ровный цвет
func mips(t: Texture2D, none: Color) -> Texture2D:
	var im := image(t) if t != null else null
	var key := stamp(t) if im != null else "-" + none.to_html()
	if not _tex.has(key):
		im = im.duplicate() as Image if im != null else empty(none, 4)
		if t != null and im.detect_alpha() != Image.ALPHA_NONE:
			im.fix_alpha_edges()   # без тёмной каймы вокруг листа и травинки
		im.generate_mipmaps()
		_tex[key] = ImageTexture.create_from_image(im)
	return _tex[key]

## перерисован ли какой-то из PNG, которые сейчас в деле
func painted() -> bool:
	for path: String in _img:
		if int(_img[path][0]) > 0 and FileAccess.file_exists(path) and int(FileAccess.get_modified_time(path)) != int(_img[path][0]):
			return true
	return false

## как лежит картинка — для шейдеров (shaders/texture_lay.gdshaderinc): косинус и синус поворота, сдвиг.
## unit — сколько метров занимает картинка, если шейдеру сдвиг нужен в метрах. down — вторая ось шейдера смотрит вниз (или на юг)
static func lay(turn: float, shift: Vector2, unit := 1.0, down := false) -> Vector4:
	var a := deg_to_rad(turn)
	return Vector4(cos(a), sin(a), shift.x * unit, shift.y * unit * (-1.0 if down else 1.0))
