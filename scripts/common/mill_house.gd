class_name MillHouse
extends RefCounted
## МЕЛЬНИЦА из кубиков (config/mill.tres). Ставит 12u_mill.gd. x — вправо, y — вверх от земли, z — к тому, кто подошёл: там дверь и крылья.

const VOX := 0.2
const HIGH := 7.4                          # где кончаются стены, м
const TIP := 12.3                          # кончик крыши
const DEEP := 1.6                          # каменное основание под землёй
const HUB := Vector3(0.0, 7.7, 2.75)       # ось крыльев
const WING := 5.0                          # длина крыла
const WALL := 2.7                          # радиус внизу
const LAMP := Vector3(1.05, 3.0, 2.95)     # фонарь у двери
const STONE_AT := Vector3(-2.6, 0.0, 2.3)  # жёрнов: здесь мелют
const WINDOWS: Array[Vector3] = [Vector3(0.0, 5.2, 1.0), Vector3(1.0, 4.4, 0.1), Vector3(-1.0, 6.0, 0.2), Vector3(-0.5, 4.2, -0.9)]   # сторона x и z, высота y

enum { NONE, STONE, STONE_DARK, WALL_C, WALL_DARK, WOOD, WOOD_DARK, ROOF, ROOF_DARK, ROOF_LIGHT, MOSS, SACK, STRAW, GLASS }

static func _radius(y: float) -> float:   # стены чуть вогнуты, как у колокольчика
	var t := clampf(y / HIGH, 0.0, 1.0)
	return WALL - 0.95 * sin(t * PI * 0.5) + (0.18 if y < 1.9 else 0.0)

static func _lean(t: float) -> Vector2:   # крыша к верху загибается вбок
	return Vector2(1.25 * t * t * t, -0.15 * t)

static func house(d: MillDef, mat: Material) -> ArrayMesh:
	var g := VoxGrid.new()
	g.setup(3.7, TIP + 0.6, DEEP, VOX)
	for iy in g.h:
		var y := g.pos(0, iy, 0).y
		if y < HIGH + 0.2:
			_walls(g, iy, y)
		if y >= HIGH - 0.5 and y <= TIP:
			_roof(g, iy, y)
	# кончик крыши с шариком
	g.line(Vector3(1.2, TIP - 0.1, -0.15), Vector3(1.75, TIP - 0.35, -0.1), 0.17, 0.12, ROOF_DARK, true)
	g.blob(Vector3(1.85, TIP - 0.6, -0.1), Vector3(0.22, 0.22, 0.22), STRAW, true)
	# вал, на котором крылья
	g.line(Vector3(0, HUB.y, 0.8), HUB - Vector3(0, 0, 0.2), 0.32, 0.26, WOOD_DARK, true)
	_door(g)
	# мешки у двери, жёрнов с другой стороны, сноп
	for q: Array in [[Vector3(1.9, 0.35, 2.55), 0.46], [Vector3(2.55, 0.32, 2.05), 0.42], [Vector3(2.15, 0.95, 2.3), 0.38]]:
		g.blob(q[0], Vector3(q[1], float(q[1]) * 1.05, q[1]), SACK, true)
		g.put((q[0] as Vector3) + Vector3(0, float(q[1]) * 1.05 + 0.1, 0), WOOD, true)
	for iz in range(-4, 5):
		for ix in range(-4, 5):
			var r := Vector2(ix, iz).length()
			if r < 4.4:
				var p := STONE_AT + Vector3(ix, 0, iz) * VOX
				for k in 4:
					g.put(p + Vector3(0, 0.1 + float(k) * VOX, 0), STONE if k < 3 else (WOOD if r < 1.1 else STONE_DARK if r > 3.3 else STONE), true)
	g.line(STONE_AT + Vector3(0, 0.8, 0), STONE_AT + Vector3(0, 1.3, 0), 0.1, 0.1, WOOD, true)
	g.line(STONE_AT + Vector3(-0.5, 1.2, 0), STONE_AT + Vector3(0.5, 1.2, 0), 0.1, 0.1, WOOD_DARK, true)
	var cols: Array = [Color.MAGENTA, d.stone, d.stone.darkened(0.2), d.wall, d.wall.darkened(0.09), d.wood, d.wood.darkened(0.3), d.roof, d.roof.darkened(0.2), d.roof.lightened(0.13),
		Color(0.4, 0.54, 0.24), Color(0.85, 0.76, 0.58), Color(0.95, 0.78, 0.36), Color(1.0, 0.83, 0.5) if d.lights else Color(0.2, 0.24, 0.32)]
	g.root = g.below   # на склоне основание уходит в землю
	return AnimeBuild.grid(g, cols, mat, 0.1)

static func _walls(g: VoxGrid, iy: int, y: float) -> void:
	var rad := _radius(maxf(y, 0.0))
	for iz in g.w:
		for ix in g.w:
			var p := g.pos(ix, iy, iz)
			var r := Vector2(p.x, p.z).length()
			if r > rad or r < rad - 0.75:
				continue
			var a := atan2(p.x, p.z)
			var v := WALL_C
			if y < 1.9:      # валуны разной величины
				var row := floori(y / 0.6)
				var n := absi(hash(Vector2i(row, floori(a * 3.2 + float(row % 2) * 0.5)))) % 5
				v = STONE_DARK if n < 2 else STONE
				if y < 0.7 and sin(a * 4.0 + 1.0) + sin(a * 9.0) * 0.5 > 0.9:
					v = MOSS
			else:
				if sin(a * 5.0 + y * 1.7) + sin(a * 11.0 - y * 2.3) > 1.35:
					v = WALL_DARK
				# балки: стойки и два пояса, между ними косые
				var bay := fposmod(a + PI / 8.0, PI / 4.0) - PI / 8.0
				var up := absf(bay) * rad
				var slant := absf(bay * rad - lerpf(-0.8, 0.8, fposmod(y - 2.1, 2.7) / 2.7))
				if up < 0.14 or absf(y - 2.0) < 0.17 or absf(y - 4.7) < 0.12 or y > HIGH - 0.25:
					v = WOOD
				elif slant < 0.13 and y < 4.7 and posmod(roundi(a / (PI / 4.0)), 2) == 1:
					v = WOOD_DARK
				for w: Vector3 in WINDOWS:   # круглые окошки
					var side := absf(angle_difference(a, atan2(w.x, w.z))) * rad
					var k := Vector2(side, y - w.y).length()
					if k < 0.44:
						v = WOOD if side < 0.1 or absf(y - w.y) < 0.1 else GLASS
					elif k < 0.68:
						v = WOOD_DARK
			g.vset(ix, iy, iz, v)

static func _roof(g: VoxGrid, iy: int, y: float) -> void:
	var from := HIGH - 0.5
	var t := (y - from) / (TIP - from)
	var m := _lean(t)
	var row := (y - from) / 0.6
	var lip := 0.2 * (1.0 - fposmod(row, 1.0)) * (1.0 - t * 0.7)
	var rad := 0.12 + 2.75 * pow(1.0 - t, 1.35) + lip
	for iz in g.w:
		for ix in g.w:
			var p := g.pos(ix, iy, iz)
			var q := Vector2(p.x, p.z) - m
			var r := q.length()
			if r > rad or t < 0.12 and r < 1.5:
				continue
			var a := q.angle()
			var tile := floori(a / TAU * roundf(20.0 * (1.0 - t) + 5.0) + 0.5 * float(int(row) % 2))
			var k := absi(hash(Vector2i(tile, int(row)))) % 10
			var v := ROOF if k < 5 else (ROOF_DARK if k < 8 else ROOF_LIGHT)
			if fposmod(row, 1.0) < 0.34:
				v = ROOF_DARK
			if row < 2.0 and sin(a * 3.0 + 2.0) + sin(a * 7.0) * 0.6 > 1.15:
				v = MOSS
			g.vset(ix, iy, iz, v)

static func _door(g: VoxGrid) -> void:
	var z1 := _radius(0.5) + 0.2
	for iy in range(0, 16):
		for ix in range(-6, 7):
			var x := float(ix) * VOX
			var y := (float(iy) + 0.5) * VOX
			var arch := Vector2(x, maxf(0.0, y - 1.75)).length()
			if arch > 1.05 or y > 2.85:
				continue
			for k in 5:   # от порога внутрь
				var z := z1 - float(k) * VOX
				var frame := arch > 0.72
				if not frame and k < 1:
					continue
				var v := WOOD_DARK if frame else (WOOD if ix % 2 == 0 else WOOD_DARK)
				if not frame and k == 1 and ix == 2 and iy == 5:
					v = STRAW   # ручка
				g.put(Vector3(x, y, z), v, true)
	for x in range(-5, 6):   # порог и козырёк
		for z in 4:
			g.put(Vector3(float(x) * VOX, 0.05, z1 + float(z) * VOX), STONE, true)
	for x in range(-7, 8):
		for z in 5:
			g.put(Vector3(float(x) * VOX, 3.15 - 0.09 * float(z) - 0.02 * float(x * x) * 0.4, z1 - 0.1 + float(z) * VOX), ROOF_DARK if z == 4 or x % 3 == 0 else ROOF, true)

static func _blades_smooth(d: MillDef) -> ArrayMesh:
	var ps := []
	var bar := func(a: Vector3, b: Vector3, col: Color, sort: String) -> void:
		ps.append(["box", a.min(b), a.max(b), col, sort])
	var wood := d.wood.lightened(0.1)
	var dark := d.wood.darkened(0.15)
	for k in 4:
		var u := Vector3(cos(float(k) * PI * 0.5), sin(float(k) * PI * 0.5), 0.0).round()
		var s := Vector3(-u.y, u.x, 0.0)
		bar.call(u * 0.2 - s * 0.12 - Vector3(0, 0, 0.1), u * WING + s * 0.12 + Vector3(0, 0, 0.1), wood, "wood")
		var n := 6
		for i in n:   # полотнища разной длины: парус пузатый посередине
			var r0 := 1.1 + (WING - 1.3) * float(i) / n
			var r1 := 1.1 + (WING - 1.3) * float(i + 1) / n
			var wide := 1.25 + 0.35 * sin((float(i) + 0.5) / n * PI)
			bar.call(u * (r0 + 0.02) + s * 0.1 - Vector3(0, 0, 0.13), u * (r1 - 0.02) + s * (wide + 0.06) - Vector3(0, 0, 0.07), d.patch if i == 3 else (d.cloth if i % 2 == 0 else d.cloth.darkened(0.08)), "cloth")
			bar.call(u * (r0 - 0.045) + s * 0.05 - Vector3(0, 0, 0.06), u * (r0 + 0.045) + s * (wide + 0.14) + Vector3(0, 0, 0.03), dark, "wood")
			bar.call(u * (r0 - 0.03) + s * wide - Vector3(0, 0, 0.05), u * (r1 + 0.03) + s * (wide + 0.1) + Vector3(0, 0, 0.05), wood, "wood")
		bar.call(u * (WING - 0.245) + s * 0.05 - Vector3(0, 0, 0.06), u * (WING - 0.155) + s * 1.42 + Vector3(0, 0, 0.03), dark, "wood")
	ps.append(["box", Vector3(-0.34, -0.34, -0.3), Vector3(0.34, 0.34, 0.3), dark, "wood"])
	ps.append(["box", Vector3(-0.19, -0.19, 0.28), Vector3(0.19, 0.19, 0.5), d.patch, "wood"])
	return AnimeBuild.make(ps, null)

## четыре крыла: реечная рама и ткань, сдвинутая в одну сторону
static func blades(d: MillDef, mat: Material) -> ArrayMesh:
	if AnimeBuild.on():
		return _blades_smooth(d)
	var g := VoxGrid.new()
	g.setup(WING + 0.3, WING * 2.0 + 0.6, WING + 0.3, VOX)
	for k in 4:
		var u := Vector3(cos(float(k) * PI * 0.5), sin(float(k) * PI * 0.5), 0.0)
		var s := Vector3(-u.y, u.x, 0.0)
		for i in range(0, int(WING / VOX)):
			var r := (float(i) + 0.5) * VOX
			g.put(u * r + s * 0.1, 1, true)
			g.put(u * r - s * 0.1, 2, true)
			if r < 1.1 or r > WING - 0.15:
				continue
			var wide := 1.25 + 0.35 * sin((r - 1.1) / (WING - 1.1) * PI)   # парус пузатый посередине
			for j in range(1, int(wide / VOX) + 1):
				var q := u * r + s * (0.1 + float(j) * VOX)
				var edge := j == int(wide / VOX)
				var bar := i % 16 == 15
				g.put(q - Vector3(0, 0, VOX), 5 if absf(r / WING - 0.72) < 0.07 else (4 if i % 12 >= 10 else 3), true)
				if edge or bar:
					g.put(q, 1 if edge else 2, true)
	g.blob(Vector3.ZERO, Vector3(0.42, 0.42, 0.42), 2, true)
	g.blob(Vector3(0, 0, 0.35), Vector3(0.22, 0.22, 0.22), 5, true)
	return AnimeBuild.grid(g, [Color.MAGENTA, d.wood.lightened(0.1), d.wood.darkened(0.15), d.cloth, d.cloth.darkened(0.08), d.patch], mat, 0.07, false)
