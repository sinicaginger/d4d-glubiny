# ПОРТРЕТЫ КЛАССОВ-ЗАГЛУШКИ: 24×24, как SPR_ROWS. Свою картинку ставь в config/classes/<класс>.tres → portrait.
class_name ClassPortraits

const ROWS := {
	"warrior": ["........................", ".........kkkkkk.........", ".......kkHHHHHHkk.......", "......kHHHHHHHHHHk......", ".....kHHHHHHHHHHHHk.....", ".....kHHHHHHHHHHHHk.....", ".....kHHHHHHHHHHHHk.....", ".....kHHHHHHHHHHHHk.....", ".....kLLLLLLLLLLLLk.....", ".....kHHSHHHHHHSHHk.....", ".....kHHSESHHSESHHk.....", ".....kHHSSSHHSSSHHk.....", ".....kHHSSSSSSSSHHk.....", ".....kHHSSSMMSSSHHk.....", "......kkSSSSSSSSkk......", ".......kSSSSSSSSk.......", "........kkSSSSkk........", ".........kSSSSk.........", "...kkkkkkkSSSSkkkkkkk...", "..kLLLLLLLLLLLLLLLLLLk..", "...kkAAAAAAAAAAAAAAkk...", "..kAAAAAAAAAAAAAAAAAAk..", ".kAAAAAAAAAAAAAAAAAAAAk.", "kAAAAAAAAAAAAAAAAAAAAAAk"],
	"mage": ["...........kHHk.........", "..........kHHHHk........", "........kkHHHHHk........", ".......kHHHHHHHHk.......", "......kHHHHHHHHHk.......", "....kkHHHHHHHHHHHk......", "...kHHHHHHHHHHHHHkkk....", "..kHHHHHHHHHHHHHHHHHk...", "...kLLLLLLLLLLLLLLLLk...", "....kkkSSSSSSSSSSkkk....", "......kSSESSSSESSk......", "......kSSSSSSSSSSk......", "......kSSSBBBBSSSk......", "......kSBBBMMBBBSk......", ".......kBBBBBBBBk.......", ".......kBBBBBBBBk.......", ".......kBBBBBBBBk.......", ".......kBBBBBBBBk.......", ".......kBBBBBBBBk.......", ".....kkkAABLLBAAkkk.....", "...kkAAAAAALLAAAAAAkk...", "..kAAAAAAAALLAAAAAAAAk..", ".kAAAAAAAAALLAAAAAAAAAk.", "kAAAAAAAAAALLAAAAAAAAAAk"],
	"ranger": [".........kkkkkk.........", "........kHHHHHHk........", ".......kHHHHHHHHk.......", "......kHHHHHHHHHHk......", ".....kHHHHHHHHHHHHk.....", ".....kHHHHHHHHHHHHk.....", "....kHHHHHHHHHHHHHHk....", "....kHHHSSSSSSSSHHHk....", "...kHHHSSSSSSSSSSHHHk...", "...kHHHSSSSSSSSSSHHHk...", "...kHHHSSESSSSESSHHHk...", "...kHHHSSSSSSSSSSHHHk...", "...kHHHSSSSSSSSSSHHHk...", "...kHHHSSSSMMSSSSHHHk...", "....kHHHSSSSSSSSHHHk....", "....kHHHSSSSSSSSHHHk....", ".....kHHHHSSSSHHHHk.....", ".....kHHHHSSSSHLLHk.....", "......kkHHSSSSHLLk......", ".....kkkAAAAAAALLkk.....", "...kkAAAAAAAAAALLAAkk...", "..kAAAAAAAAAAAALLAAAAk..", ".kAAAAAAAAAAAAALLAAAAAk.", "kAAAAAAAAAAAAAALLAAAAAAk"],
	"rogue": ["........................", "........kkkkkkkk........", ".......kHHHHHHHHk.......", "......kHHHHHHHHHHk......", "......kHHHHHHHHHHk......", ".....kHHHHHHHHHHHHk.....", ".....kHHHHHHHHHHHHk.....", "....kHHHHHHHHHHHHHHk....", "....kHHSSSSSSSSSSHHk....", "....kHHSSSSSSSSSSHHk....", "....kHHSSESSSSESSHHk....", "....kHHSSSSSSSSSSHHk....", "....kHHDDDDDDDDDDHHk....", "....kHHDDDDDDDDDDHHk....", "....kHHDDDDDDDDDDHHk....", ".....kHDDDDDDDDDDHk.....", ".....kHDDDDDDDDDDHk.....", "......kHHHSSSSHHHk......", ".......kHHSSSSHHk.......", "....kkkkAAAAAAAAkkkk....", "...kLLLLLLLLLLLLLLLLk...", "..kAAAAAAAAAAAAAAAAAAk..", ".kAAAAAAAAAAAAAAAAAAAAk.", "kAAAAAAAAAAAAAAAAAAAAAAk"],
}

const PAL := {
	"warrior": {"S": Color(0.93, 0.75, 0.6), "A": Color(0.45, 0.47, 0.52), "H": Color(0.62, 0.64, 0.68), "L": Color(0.85, 0.7, 0.3), "E": Color(0.15, 0.2, 0.35), "M": Color(0.6, 0.3, 0.3)},
	"mage": {"S": Color(0.93, 0.78, 0.65), "A": Color(0.35, 0.22, 0.55), "H": Color(0.42, 0.25, 0.65), "L": Color(0.95, 0.8, 0.35), "E": Color(0.2, 0.45, 0.9), "M": Color(0.55, 0.3, 0.3), "B": Color(0.9, 0.9, 0.92)},
	"ranger": {"S": Color(0.88, 0.7, 0.55), "A": Color(0.4, 0.3, 0.18), "H": Color(0.25, 0.45, 0.22), "L": Color(0.55, 0.36, 0.2), "E": Color(0.2, 0.35, 0.15), "M": Color(0.6, 0.3, 0.3)},
	"rogue": {"S": Color(0.85, 0.68, 0.55), "A": Color(0.2, 0.18, 0.22), "H": Color(0.16, 0.14, 0.18), "L": Color(0.6, 0.15, 0.18), "E": Color(0.85, 0.75, 0.3), "M": Color(0.6, 0.3, 0.3), "D": Color(0.1, 0.09, 0.12)},
}

static var _cache := {}

## портрет класса: своя картинка из HeroClassDef.portrait, иначе заглушка отсюда (по id класса, иначе воин)
static func texture(id: String, own: Texture2D = null) -> Texture2D:
	if own != null:
		return own
	var key := id if ROWS.has(id) else "warrior"
	if _cache.has(key):
		return _cache[key]
	var rows: Array = ROWS[key]
	var pal: Dictionary = PAL[key]
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 24:
		var r: String = rows[y]
		for x in 24:
			var ch := r[x]
			if ch == ".":
				continue
			img.set_pixel(x, y, Color(0.08, 0.05, 0.1) if ch == "k" else pal.get(ch, Color.MAGENTA))
	var tx := ImageTexture.create_from_image(img)
	_cache[key] = tx
	return tx
