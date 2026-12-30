class_name NightFriend
extends RefCounted
## НОЧНАЯ ВЕРСИЯ ДРУГА: те же кубики, что днём (CreatureLook), но злые. Краски темнее, а у каждого облика свои глаза, своя пасть и своя примета.
## Своя модель автора (own_vox) получает общее лицо. Лицо рисуется строчками: половина справа от середины, вторая — зеркало.

const TOOTH := 10
const MAW := 11
const LIT := 12          # светится: глаза и всё, что светилось днём
const PUPIL := 13
const TONGUE := 14
const BONE := 15
const INK := {"#": 7, "o": LIT, "p": PUPIL, "T": TOOTH, "F": TOOTH, "m": MAW, "t": TONGUE, "B": BONE}

# облик → {eye: краска глаз, y: верхняя строка, rows}. F — зуб торчит наружу, m — провал, точка — не трогать
const FACES := {
	0: {"eye": Color(1.0, 0.86, 0.2), "y": 17, "rows": [   # Пухль: весь — круглая зубастая пасть
		"......##", "...##oo#", "..#oppo#", "..#oppo#", "...####.",
		"TTmTTm..", "mTmmTmT.", "mmmmmmTT", "mmmmmmmm", "mmmmmmTT", "ttmmmmT.", "tttmTmT.", "TmTTm..."]},
	1: {"eye": Color(0.62, 1.0, 0.25), "y": 19, "rows": [   # Листоух: щёлки, рот-шов и два резца
		".....##", "..##oo#", ".#oop#.", "..###..", "m.....m", "Tmm.mmT", "mTmTmT.", "FFmmm..", "FF.....", "FF....."]},
	2: {"eye": Color(0.75, 1.0, 0.95), "y": 14, "rows": [   # Каплюш: глубоководный удильщик, зубы-иглы
		"...###..", "..#ooo#.", "..#opo#.", "..#ooo#.", "...###..",
		"mmTmmTmm", "mTTmTTmT", "FmFmmFmF", "FmFmFFmF", "FmmmFmmm", "mmTmmm.."]},
	3: {"eye": Color(1.0, 0.42, 0.08), "y": 15, "rows": [   # Камнелоб: угольки в щелях, бивни вверх
		"..###..", "...#oo#", "....##.", "....F..", "mmm.F..", "TmTmF..", "mTmTB.."]},
	4: {"eye": Color(1.0, 0.35, 0.85), "y": 17, "rows": [   # Мерцун: шесть глаз и жвалы
		"o....", "...oo", ".#ooo", "..#oo", "o....", ".....", "FF...", "mmF..", "m.F..", "..F.."]},
	5: {"eye": Color(0.45, 0.85, 1.0), "y": 18, "rows": [   # Громушек: один глаз и рот-молния
		"##...", "oo#..", "poo#.", "poo#.", "oo#..", "##...", ".....", "o##o#", "#oo#o"]},
	6: {"eye": Color(1.0, 0.75, 0.15), "y": 11, "rows": [   # Песчень: акулья пасть во всю плоскую голову
		"...##..", "..#oo#.", "...##..", "mmmmmmm", "TmTmTmT", "TTTTTTm", "mmmmmm.", "TmTmTm.", "TTTTT.."]},
	7: {"eye": Color(0.42, 0.85, 1.0), "y": 22, "rows": [   # Снежень: пустые глаза и сосульки вместо зубов
		"...###.", "..#ooo#", "..#ooo#", "...###.", "mmmmmm.", "TmTTmT.", "TmFmmF.", "FmFmmF.", "FmmmmF.", "mmmmm.."]},
	8: {"eye": Color(0.35, 1.0, 0.8), "y": 21, "rows": [   # Парусёнок: череп, в глазницах по искре
		"..###.", ".####.", ".##o#.", "..###.", "#.....", "TmTm..", "mmmm..", "TmTm.."]},
	9: {"eye": Color(1.0, 0.16, 0.14), "y": 17, "rows": [   # Овечка: зрачки полоской и волчья пасть
		"..###", ".#ooo", ".#ppp", "..###", ".....", "mmmm.", "FmTF.", "Fmm F", "ttmF.", "TmT.."]},
	10: {"eye": Color(0.55, 0.75, 1.0), "y": 17, "rows": [   # Тюлюня: полумесяцы и моржовые бивни
		"..#...#", "..#o#o#", "...#o#.", "....#..", "mmmmm..", "mFFmm..", ".FF....", ".FF....", ".FF....", ".F.....", ".F....."]},
	11: {"eye": Color(0.35, 1.0, 0.95), "y": 15, "rows": [   # Огонёк: прорези фонаря
		"......oo", "....ooo.", "..oooo..", "..ooo...", "........", "o.....oo", "oo.oooo.", ".ooooo..", "oo.oo...", "o......."]},
	12: {"eye": Color(1.0, 0.95, 0.35), "y": 19, "rows": [   # Молнёнок: зрачки-молнии и пила
		"..####.", ".#oopo#", ".#opoo#", ".#ooop#", "..#oo#.", "...##..", "TmTmT..", "mTmTmT.", "TmTmT.."]},
	-1: {"eye": Color(1.0, 0.8, 0.2), "y": 0, "rows": [
		"...###", ".##oo#", ".#opo#", "..###.", "......", "TmTmT.", "mTmTmT", "TmTmT."]},
}

## набор для NightLook (в стороннем потоке): {def, pieces}. pieces — как у CreatureLook.kit_of
static func kit(d: CreatureDef, cols: Array) -> Dictionary:
	var src := source(d, cols)
	var out := {}
	for p: String in src["pieces"]:
		out[p] = CreatureLook._piece(src, p, src["palette"], src["lit"])
	var nd := d.duplicate() as CreatureDef
	nd.glow = src["palette"][LIT]
	nd.glow_power = 1.6
	nd.light = 0.0
	if nd.form == CreatureLook.FLAME:
		nd.form = 0          # пламя ночью холодное: свои краски вместо горящего шейдера
	return {"def": nd, "pieces": out}

## куски, как CreatureLook.simple: {pieces, joints, palette, s} + lit — какие краски светятся
static func source(d: CreatureDef, cols: Array) -> Dictionary:
	var src := {}
	if d.own_vox != "" and FileAccess.file_exists(d.own_vox):
		src = BirdLook.from_vox(d.own_vox, d.own_voxel)
	var form := -1 if not src.is_empty() else (d.form if FACES.has(d.form) else -1)
	if src.is_empty():
		src = CreatureLook.simple(d.form)
	var face: Dictionary = FACES[form]
	var pal: Array = (src["palette"] as Array).duplicate()
	var glow := {}
	for i in pal.size():
		var c: int = (pal[i] as Color).to_rgba32()
		if c == CreatureLook.GLOW_KEY.to_rgba32():
			glow[i] = true
		for k in cols.size():
			if c == (BirdLook.KEYS[k] as Color).to_rgba32():
				pal[i] = cols[k]
		pal[i] = _dusk(pal[i])
	while pal.size() < 16:
		pal.append(Color.BLACK)
	pal[7] = Color(0.03, 0.02, 0.05)
	pal[TOOTH] = Color(0.95, 0.93, 0.84)
	pal[MAW] = Color(0.13, 0.02, 0.07)
	pal[LIT] = face["eye"]
	pal[PUPIL] = Color(0.03, 0.02, 0.05)
	pal[TONGUE] = Color(0.62, 0.16, 0.3)
	pal[BONE] = Color(0.68, 0.64, 0.58)
	var pc: Dictionary = src["pieces"]
	for p: String in pc:
		for c: Vector3i in pc[p]:
			if glow.has(int(pc[p][c])):
				pc[p][c] = LIT
	var h: Dictionary = pc.get("head", pc.get("body", {}))
	_wipe(h)
	_mark(form, pc, pal)
	var y := int(face["y"])
	if form == -1:
		var lo := 999
		var hi := -999
		for c: Vector3i in h:
			lo = mini(lo, c.y)
			hi = maxi(hi, c.y)
		y = lo + int(float(hi - lo) * 0.7)
	_draw(h, face["rows"], y)
	for p: String in ["leg_l", "leg_r"]:
		if pc.has(p):
			_claws(pc[p])
	src["palette"] = pal
	src["lit"] = {LIT: true}
	return src

# дневная краска ночью: темнее, гуще и чуть в синеву
static func _dusk(c: Color) -> Color:
	var n := Color.from_hsv(c.h, minf(1.0, c.s * 1.8 + 0.05), c.v * 0.5)
	return n.lerp(Color(0.13, 0.07, 0.3), 0.24)

# дневное лицо закрашивается соседней шерстью
static func _wipe(h: Dictionary) -> void:
	var eye := {7: true, 8: true, 5: true}
	for c: Vector3i in h.keys():
		if (int(h[c]) == 7 or int(h[c]) == 8 or int(h[c]) == 5 and absi(c.x) < 3):
			h[c] = CreatureLook._lid(h, eye, c)

static func _z(h: Dictionary, x: int, y: int) -> int:
	for z in range(-40, 12):
		if h.has(Vector3i(x, y, z)):
			return z
	return 99

static func _draw(h: Dictionary, rows: Array, top: int) -> void:
	var put := {}
	for j in rows.size():
		var row: String = rows[j]
		for i in row.length():
			var ch := row[i]
			if not INK.has(ch):
				continue
			for x: int in [i, -i - 1]:
				var c := Vector3i(x, top - j, _z(h, x, top - j))
				if c.z == 99:
					if ch != "F":
						continue
					c.z = _z(h, x, top - j + 1)      # клык свисает ниже подбородка
					for up in range(2, 7):
						if c.z == 99:
							c.z = _z(h, x, top - j + up)
				put[c] = ch
	for c: Vector3i in put:
		match put[c]:
			"m", "t":
				h.erase(c)
				h[c + Vector3i(0, 0, 1)] = INK[put[c]]
			"F":
				h[c] = TOOTH
				h[c + Vector3i(0, 0, -1)] = TOOTH
			_:
				h[c] = INK[put[c]]

static func _claws(l: Dictionary) -> void:
	var front := {}
	for c: Vector3i in l:
		if c.y <= 0:
			var seg := Vector2i(c.x, 0 if c.z < 1 else 1)
			front[seg] = mini(front.get(seg, 99), c.z)
	for k: Vector2i in front:
		if posmod(k.x, 2) == 0:
			for i in 2:
				l[Vector3i(k.x, 0, int(front[k]) - 1 - i)] = TOOTH

# шип: от a к b, к концу тоньше
static func spike(d: Dictionary, a: Vector3, b: Vector3, r: float, v: int, tip := -1) -> void:
	var n := maxi(2, ceili(a.distance_to(b) * 3.0))
	var was := Vector3i(a.floor())
	for i in n + 1:
		var t := float(i) / n
		var c := a.lerp(b, t)
		var q := r * (1.0 - t)
		var col := tip if tip > 0 and t > 0.65 else v
		if q > 0.8:
			CreatureLook._b(d, c.x, c.y, c.z, q, q, q, col)
		var to := Vector3i(c.floor())      # кончик в один кубик, без разрывов по диагонали
		for ax in 3:
			if was[ax] != to[ax]:
				was[ax] = to[ax]
				d[was] = col
		d[to] = col

# шерсть дыбом: шипы из поверхности наружу от середины mid
static func bristle(d: Dictionary, mid: Vector3, n: int, long: float, v: int, seed_: int, up := -0.1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var base := d.duplicate()
	for i in n:
		var y := lerpf(up, 1.0, (float(i) + 0.5) / n)
		var a := float(i) * 2.399
		var dir := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		if dir.z < -0.45:
			continue
		var r := 0.0
		for q in 40:
			if base.has(Vector3i((mid + dir * float(q) * 0.7).floor())):
				r = float(q) * 0.7
		if r > 0.0:
			spike(d, mid + dir * (r - 1.0), mid + (dir + Vector3(0, 0.15, 0.3)) * (r + long * rng.randf_range(0.7, 1.2)), 1.5, v)

# дырки в тонком: крылья, паруса, уши
static func _tear(d: Dictionary, k: float, colors: Array, seed_: int) -> void:
	for c: Vector3i in d.keys():
		if int(d[c]) in colors and float(absi(hash([c.y / 3, (c.z + c.x) / 2, seed_])) % 1000) < k * 1000.0:
			d.erase(c)

# трещины светятся
static func _crack(d: Dictionary, seed_: int, over: Array) -> void:
	for c: Vector3i in d.keys():
		if not int(d[c]) in over:
			continue
		var a := sin(c.y * 0.55 + seed_) * 2.2 + sin(c.z * 0.4) * 2.0
		if posmod(floori(float(c.x) + a), 9) == 0 and absi(hash([c.y / 2, c.z / 2])) % 4 > 0:
			d[c] = LIT

# ───── ПРИМЕТЫ ─────

static func _mark(form: int, pc: Dictionary, pal: Array) -> void:
	var h: Dictionary = pc.get("head", {})
	var b: Dictionary = pc.get("body", {})
	var t: Dictionary = pc.get("tail", {})
	match form:
		0:   # шерсть дыбом, уши — острые
			bristle(h, Vector3(0, 11, 0), 46, 4.0, 1, 3)
			for sx: int in [-1, 1]:
				spike(h, Vector3(sx * 6.5, 19, 1), Vector3(sx * 9.5, 28, 2), 2.8, 1, 2)
			bristle(t, Vector3(0, 9, 11), 14, 3.0, 2, 4)
		1:   # листья изъедены, сквозь них ветки-рога
			_tear(h, 0.14, [4], 5)
			_tear(t, 0.3, [4], 6)
			for sx: int in [-1, 1]:
				var q := [Vector3(sx * 2.5, 20, -4), Vector3(sx * 3.5, 26, -3), Vector3(sx * 6.5, 31, -1), Vector3(sx * 6, 36, 0)]
				CreatureLook._zig(h, q, 1.1, 0.6, 6)
				CreatureLook._zig(h, [q[1], Vector3(sx * 1.6, 29, -5)], 0.8, 0.5, 6)
				CreatureLook._zig(h, [q[2], Vector3(sx * 10, 33, -1)], 0.8, 0.5, 6)
			for i in 5:
				spike(b, Vector3(0, 11, -2 + i * 3), Vector3(0, 16, i * 3), 1.2, 6)
		2:   # удочка с огоньком и рваные плавники
			for c: Vector3i in h.keys():
				if c.y > 23:
					h.erase(c)
			CreatureLook._zig(h, [Vector3(0, 21, 3), Vector3(0, 27, 2), Vector3(0, 30, -4), Vector3(0, 27, -11)], 1.4, 0.7, 2)
			CreatureLook._b(h, 0, 25, -12, 2.1, 2.1, 2.1, LIT)
			for p: String in ["wing_l", "wing_r"]:
				var sx := -1.0 if p == "wing_l" else 1.0
				for i in 4:
					spike(pc[p], Vector3(sx * 9, 9 - i, 0.5), Vector3(sx * (17 - i), 14 - i * 4.5, 3), 1.2, 4)
			for i in 5:
				spike(h, Vector3(0, 19 - i * 3.4, 5.5 + i * 0.8), Vector3(0, 21 - i * 3.6, 10.5 + i * 0.4), 1.4, 4)
		3:   # трещины с жаром, рога длиннее, плиты острые
			_crack(b, 1, [1, 2, 4])
			_crack(h, 2, [2])
			for sx: int in [-1, 1]:
				CreatureLook._zig(h, [Vector3(sx * 6, 17, -9.5), Vector3(sx * 11.5, 19, -10), Vector3(sx * 13, 25, -13), Vector3(sx * 11, 30, -17)], 2.4, 0.7, 5)
			for q: Array in [[0, 17, -1], [-5, 16, 4], [5, 16, 3], [0, 18, 6.5], [0, 15, 11]]:
				spike(b, Vector3(q[0], q[1], q[2]), Vector3(q[0] * 1.5, q[1] + 7, q[2] + 4), 2.6, 2, 5)
		4:   # крылья в дырах, на них глаза
			for p: String in ["wing_l", "wing_r"]:
				var w: Dictionary = pc[p]
				for c: Vector3i in w.keys():
					if int(w[c]) == LIT:
						w[c] = 2
				_tear(w, 0.16, [2, 4], 8)
				var sx := -1 if p == "wing_l" else 1
				for y in range(-4, 5):
					for x in range(-4, 5):
						var r := Vector2(x, y * 1.25).length()
						if r < 4.3:
							var c := Vector3i(sx * (12 + x) - int(sx < 0), 16 + y, 1 + (8 + x) / 6)
							w[c] = 7 if r > 3.2 else (LIT if absi(x) > 0 else PUPIL)
				for i in 4:
					spike(w, Vector3(sx * (5.0 + i * 3), 6 + i * 3.5, 2), Vector3(sx * (8.0 + i * 4), -1 + i * 5, 3), 1.0, 4)
		5:   # туча почернела, гроза внутри
			for c: Vector3i in b.keys():
				if int(b[c]) == 3 and absi(hash([c.x / 2, c.y / 3, c.z / 2])) % 13 == 0:
					b[c] = LIT
			pal[3] = Color(0.16, 0.15, 0.24)
			pal[2] = Color(0.1, 0.09, 0.17)
			for sx: int in [-1, 1]:
				CreatureLook._zig(h, [Vector3(sx * 5.5, 22, -6), Vector3(sx * 8, 26, -6), Vector3(sx * 6, 28, -6), Vector3(sx * 10, 34, -6)], 1.2, 0.6, LIT)
				for i in 3:
					spike(b, Vector3(sx * 7.5, 12 - i * 2, i * 2 - 1), Vector3(sx * (14 - i), 13 - i * 4, i * 3), 2.0, 2)
		6:   # паруса в клочьях, гребень — плавник
			_tear(h, 0.28, [4, 2], 9)
			for sx: int in [-1, 1]:
				for i in 4:
					spike(h, Vector3(sx * 6, 9 + i * 2, -9), Vector3(sx * (17 - i * 1.6), 6 + i * 5.2, -5), 1.0, 2)
			for i in 6:
				spike(b, Vector3(0, 8, -4 + i * 2.8), Vector3(0, 17 - absf(i - 2) * 1.8, 0 + i * 3.0), 1.6, 4)
			CreatureLook._zig(t, [Vector3(0, 4, 22), Vector3(0, 9, 26), Vector3(0, 15, 24)], 1.6, 0.7, 2)
			spike(t, Vector3(0, 14, 24), Vector3(0, 18, 19), 2.0, BONE)
		7:   # лёд разросся, когти до земли
			for q: Array in [[0, 17, 6, 0, 32, 14], [-5, 16, 6, -11, 28, 12], [5, 16, 6, 11, 28, 12], [-3, 12, 9, -7, 20, 18], [3, 12, 9, 7, 20, 18]]:
				spike(b, Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), 2.8, LIT)
			for p: String in ["wing_l", "wing_r"]:
				var sx := -1.0 if p == "wing_l" else 1.0
				CreatureLook._zig(pc[p], [Vector3(sx * 9, 8, -1), Vector3(sx * 11, 4, -4)], 2.8, 2.2, 1)
				for i in 3:
					spike(pc[p], Vector3(sx * (9.6 + i * 1.6), 4, -5), Vector3(sx * (9.2 + i * 2.2), -1, -10), 1.0, TOOTH)
			bristle(h, Vector3(0, 19, -2), 26, 3.0, 1, 12, 0.05)
		8:   # парус — рёбра и лохмотья
			for c: Vector3i in b.keys():
				if c.x == 0 and c.y > 13 and int(b[c]) in [3, 4] and (absi(hash([c.y / 3, c.z / 2])) % 10 < 4 or c.y > 21):
					b.erase(c)
			for i in 5:
				var a := (float(i) * 4.0) / 17.0
				spike(b, Vector3(0, 13, -5 + i * 4), Vector3(0, 16.0 + 17.0 * sin(pow(maxf(a, 0.08), 0.72) * PI), -2 + i * 5), 1.2, BONE)
			for c: Vector3i in h.keys():
				if int(h[c]) in [1, 3] and c.z < -5:
					h[c] = BONE
			pal[BONE] = Color(0.74, 0.7, 0.62)
			_tear(t, 0.3, [4], 3)
			for i in 3:
				for sx: int in [-1, 1]:
					CreatureLook._zig(b, [Vector3(0, 13.5, -1 + i * 3), Vector3(sx * 5, 11, -1.5 + i * 3), Vector3(sx * 3, 7, -2 + i * 3)], 0.7, 0.6, BONE)
		9:   # чёрное руно, крутые рога
			pal[1] = Color(0.12, 0.1, 0.17)
			pal[2] = Color(0.07, 0.05, 0.11)
			pal[3] = Color(0.42, 0.36, 0.44)
			bristle(b, Vector3(0, 10, 3), 40, 3.4, 1, 6, -0.3)
			for sx: int in [-1, 1]:
				var pts: Array = []
				for i in 9:
					var a := float(i) * 0.72
					var r := 5.6 - i * 0.36
					pts.append(Vector3(sx * (5.5 + i * 0.55), 17.5 + sin(a) * r, -5.5 + (1.0 - cos(a)) * r - r * 0.4))
				CreatureLook._zig(h, pts, 2.4, 0.8, BONE)
		10:   # льдины на спине, ласты с когтями
			for q: Array in [[0, 11, 1, 0, 20, 5], [-3, 10, 4, -7, 17, 9], [3, 10, 4, 7, 17, 9], [0, 9, 8, 0, 15, 13]]:
				spike(b, Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), 2.3, LIT)
			spike(h, Vector3(0, 19, -5), Vector3(0, 30, -9), 2.2, LIT)
			for p: String in ["wing_l", "wing_r"]:
				var sx := -1.0 if p == "wing_l" else 1.0
				for i in 3:
					spike(pc[p], Vector3(sx * 11, 1.5, -1.5 + i * 1.6), Vector3(sx * 16, 0.5, -4 + i * 2.6), 1.0, TOOTH)
		11:   # холодное пламя
			for q: Array in [[1, Color(0.09, 0.2, 0.5)], [2, Color(0.05, 0.08, 0.24)], [3, Color(0.03, 0.04, 0.13)], [4, Color(0.22, 0.62, 0.85)], [6, Color(0.08, 0.07, 0.12)]]:
				pal[q[0]] = q[1]
			for sx: int in [-1, 1]:
				CreatureLook._zig(h, [Vector3(sx * 7, 10, 0), Vector3(sx * 11, 14, 1), Vector3(sx * 10, 19, 1), Vector3(sx * 13, 25, 2)], 2.6, 0.6, 1)
				spike(h, Vector3(sx * 10, 18, 1), Vector3(sx * 13, 26, 2), 1.6, 4)
			CreatureLook._zig(t, [Vector3(0, 24, 2), Vector3(-3, 30, 3), Vector3(2, 35, 4), Vector3(-1, 41, 5)], 3.0, 0.6, 1)
			spike(t, Vector3(2, 34, 4), Vector3(-2, 43, 5), 1.8, 4)
		12:   # рога разрослись, шерсть наэлектризована
			for sx: int in [-1, 1]:
				CreatureLook._zig(h, [Vector3(sx * 5.8, 30, -1.6), Vector3(sx * 4, 33, -1.4), Vector3(sx * 9, 40, -1)], 1.0, 0.6, LIT)
				CreatureLook._zig(h, [Vector3(sx * 7, 27, -2.6), Vector3(sx * 11, 28, -2.6), Vector3(sx * 10, 30, -2.6), Vector3(sx * 15, 35, -2.6)], 1.0, 0.6, LIT)
				CreatureLook._zig(h, [Vector3(sx * 3, 23, -2.6), Vector3(sx * 0.6, 27, -2.6)], 0.8, 0.5, LIT)
				spike(h, Vector3(sx * 10, 18, -1), Vector3(sx * 17, 21, 1), 1.6, 1)
			bristle(b, Vector3(0, 8, 3.5), 30, 4.0, 1, 7, 0.0)
