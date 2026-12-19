# Общие пиксельные спрайты для меню, таверны и карты мира.
# PixelArt.tex("skeleton") — берёт res://sprites/skeleton.png, если он есть, иначе рисует из scripts/data/sprites_data.gd.
# over — замена цветов палитры, например {"W": Color.RED}.

const SpriteData = preload("res://scripts/data/sprites_data.gd")
const SPR := "res://sprites/"

static var _cache: Dictionary = {}

static func has(sname: String) -> bool:
	return SpriteData.SPR_ROWS.has(sname) or ResourceLoader.exists(SPR + sname + ".png")

static func tex(sname: String, over: Dictionary = {}, fallback := "merchant") -> Texture2D:
	var key := sname
	for k in over.keys():
		key += "|" + str(k) + (over[k] as Color).to_html()
	if _cache.has(key):
		return _cache[key]
	var path := SPR + sname + ".png"
	if over.is_empty() and ResourceLoader.exists(path):
		_cache[key] = load(path)
		return _cache[key]
	if not SpriteData.SPR_ROWS.has(sname):
		if sname == fallback:
			return null
		return tex(fallback, over, fallback)
	var img := image(sname, over)
	var tx := ImageTexture.create_from_image(img)
	_cache[key] = tx
	return tx

static func image(sname: String, over: Dictionary = {}) -> Image:
	var rows: Array = SpriteData.SPR_ROWS[sname]
	var pal: Dictionary = SpriteData.SPR_PAL[sname]
	var w := String(rows[0]).length()
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		var r: String = rows[y]
		for x in mini(w, r.length()):
			var ch := r[x]
			if ch == ".":
				continue
			var c := Color(0.1, 0.047, 0.118)
			if ch != "k":
				c = over.get(ch, pal.get(ch, Color.MAGENTA))
			img.set_pixel(x, y, c)
	return img
