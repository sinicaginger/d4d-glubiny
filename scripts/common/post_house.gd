@tool
class_name PostHouse
extends RefCounted
## ПОЧТА: домик в старом пне под острой изогнутой крышей (config/delivery.tres → «Почта: вид»). Ставит 12g_delivery.gd.
## x — вправо, y — вверх от земли, z — к тому, кто подошёл. Одна модель на все деревни.

const BIG := 0.125        # кубик домика, м
const SMALL := 0.0625     # кубик мелочей: посылки, письма, сова
const FLOOR := 0.75       # прилавок и пол внутри, м
const EAVES := 2.25       # низ крыши
const TIP := 5.3          # верх крыши
const LAMP := Vector3(1.36, 4.52, -0.05)     # огонёк на загнутом кончике крыши
const INSIDE := Vector3(-0.25, 1.75, -0.1)   # свет внутри
const SIGN := Vector3(-1.78, 1.45, 0.78)       # вывеска с письмом

enum { NONE, BARK, BARK_DARK, INNER, SHELF, ROOF, ROOF_DARK, ROOF_LIGHT, MOSS, PLANK, FUNGI, IRON }

static func _bark(a: float, y: float) -> float:   # радиус пня: внизу корни, дальше почти ровно
	var root := maxf(0.0, 1.0 - y / 0.9)
	return 1.12 + 0.06 * sin(a * 9.0) + root * root * (0.34 + 0.24 * sin(a * 5.0 + 0.7)) + 0.04 * sin(y * 3.0 + a * 2.0)

static func _roof_mid(t: float) -> Vector2:   # ось крыши: к верху уходит вбок
	return Vector2(0.95 * t * t * t, -0.28 + 0.12 * t)

static func house(wood: Color, roof: Color, mat: Material) -> ArrayMesh:
	var g := VoxGrid.new()
	g.setup(2.3, TIP + 0.4, 0.8, BIG)
	var mid := Vector2(0, -0.3)
	for iy in g.h:
		for iz in g.w:
			for ix in g.w:
				var p := g.pos(ix, iy, iz)
				var v := NONE
				if p.y < EAVES + 0.3:
					var q := Vector2(p.x, p.z) - mid
					var a := q.angle()
					var r := q.length()
					var edge := _bark(a, p.y)
					if r < edge:
						v = BARK if sin(a * 23.0 + sin(p.y * 2.2) * 1.4) > -0.35 else BARK_DARK
						if p.y < 0.5 and r > edge - 0.2 and sin(a * 4.0 + p.y * 5.0) > 0.35:
							v = MOSS
						# полукруглый проём и пустота внутри
						var arch := absf(p.x + 0.25) < 0.7 and p.y > FLOOR and p.y < 1.55 + sqrt(maxf(0.0, 0.49 - (p.x + 0.25) * (p.x + 0.25))) * 0.8
						if p.y > FLOOR and r < 0.92:
							v = NONE
							if p.z < -0.8:   # полки с ячейками на задней стене
								v = SHELF if fposmod(p.y - FLOOR, 0.5) < BIG or fposmod(p.x + 0.0625, 0.5) < BIG else NONE
							if p.z < -0.98:
								v = INNER
						elif arch and p.z > 0.0:
							v = NONE
						elif p.z > 0.0 and p.y > FLOOR - 0.1 and absf(p.x + 0.25) < 0.86 and p.y < 1.72 + sqrt(maxf(0.0, 0.74 - (p.x + 0.25) * (p.x + 0.25))) * 0.72 and r > 0.98:
							v = PLANK   # обод вокруг проёма
						elif p.y > FLOOR and r < 1.02:
							v = INNER
				if v != NONE:
					g.vset(ix, iy, iz, v)
	# крыша: ряды чешуи, каждый чуть нависает над нижним
	for iy in g.h:
		var y := g.pos(0, iy, 0).y
		if y < EAVES or y > TIP:
			continue
		var t := (y - EAVES) / (TIP - EAVES)
		var m := _roof_mid(t)
		var row := (y - EAVES) / 0.375
		var lip := 0.13 * (1.0 - fposmod(row, 1.0)) * (1.0 - t * 0.7)
		var rad := 0.09 + 1.72 * pow(1.0 - t, 1.55) + lip
		for iz in g.w:
			for ix in g.w:
				var p := g.pos(ix, iy, iz)
				var q := Vector2(p.x, p.z) - m
				var r := q.length()
				var a := q.angle()
				var n := maxf(5.0, roundf(22.0 * (1.0 - t)))
				var tile := int(floor(a / TAU * n + 0.5 * float(int(row) % 2)))
				var sag := 0.07 * (1.0 - t) * cos((a / TAU * n + 0.5 * float(int(row) % 2)) * TAU)   # край чешуйки закруглён
				if r > rad - sag * float(fposmod(row, 1.0) < 0.4) or (y < EAVES + 0.25 and r < 0.8):
					continue
				var k := absi(hash(Vector2i(tile, int(row)))) % 10
				var v := ROOF if k < 5 else (ROOF_DARK if k < 8 else ROOF_LIGHT)
				if fposmod(row, 1.0) < 0.34:
					v = ROOF_DARK
				if row < 3.0 and sin(a * 3.0 + 1.0) + sin(a * 7.0 + row) * 0.6 > 1.05:
					v = MOSS
				g.vset(ix, iy, iz, v)
	# кончик загнут вниз, на нём висит огонёк
	g.line(Vector3(0.95, TIP - 0.1, -0.16), Vector3(1.28, TIP - 0.12, -0.08), 0.14, 0.12, ROOF, true)
	g.line(Vector3(1.28, TIP - 0.12, -0.08), Vector3(1.36, TIP - 0.55, -0.05), 0.11, 0.09, ROOF_DARK, true)
	# прилавок
	for x in range(-10, 5):
		for z in range(4, 10):
			if z == 9 and (x == -10 or x == 4):
				continue
			g.put(Vector3((float(x) + 0.5) * BIG, FLOOR + 0.02, (float(z) + 0.5) * BIG), PLANK)
	for sx: float in [-1.06, 0.44]:
		g.line(Vector3(sx, FLOOR - 0.1, 1.0), Vector3(sx, 0.3, 0.75), 0.06, 0.06, BARK_DARK)
	# ветка, на ней вывеска
	g.line(Vector3(-0.9, 2.0, 0.1), Vector3(-1.95, 2.12, 0.78), 0.13, 0.07, BARK)
	# грибы-трутовики на коре
	for f: Vector3 in [Vector3(1.12, 1.25, 0.12), Vector3(1.18, 1.62, -0.2), Vector3(-1.14, 0.95, -0.3), Vector3(0.75, -0.02 + 1.0, -1.18), Vector3(-0.6, 1.5, -1.3)]:
		g.blob(f, Vector3(0.24, 0.09, 0.24), FUNGI)
	var cols := {BARK: wood, BARK_DARK: wood.darkened(0.28), INNER: wood.darkened(0.45), SHELF: wood.lightened(0.12), ROOF: roof,
		ROOF_DARK: roof.darkened(0.22), ROOF_LIGHT: roof.lightened(0.14), MOSS: Color(0.36, 0.5, 0.2), PLANK: wood.lightened(0.22).lerp(Color(0.8, 0.6, 0.35), 0.3),
		FUNGI: Color(0.88, 0.66, 0.42), IRON: Color(0.25, 0.25, 0.3)}
	return _mesh(g, cols, mat, 0.12)

static func _mesh(g: VoxGrid, cols: Dictionary, mat: Material, shade: float) -> ArrayMesh:
	var list: Array = [Color.MAGENTA]
	for i in range(1, cols.size() + 1):
		list.append(cols[i])
	g.root = g.below   # ниже земли тоже рисуется: на склоне пень не висит
	return AnimeBuild.grid(g, list, mat, shade, true, false, false, [], 1 if g.s < 0.1 else 2)

# посылки на прилавке и полках, письма, вывеска, сова
static func things(wood: Color, owl: bool, mat: Material) -> ArrayMesh:
	var cols := {1: Color(0.72, 0.53, 0.32), 2: Color(0.93, 0.88, 0.74), 3: Color(0.75, 0.2, 0.18), 4: Color(0.35, 0.5, 0.42), 5: Color(0.85, 0.68, 0.32),
		6: wood.lightened(0.12), 7: Color(0.56, 0.44, 0.33), 8: Color(0.9, 0.84, 0.72), 9: Color(0.08, 0.07, 0.08), 10: Color(1.0, 0.75, 0.2), 11: Color(0.42, 0.32, 0.24),
		12: Color(0.4, 0.36, 0.6), 13: Color(0.3, 0.24, 0.18)}
	var g := VoxGrid.new()
	g.setup(2.1, 2.6, 0.0, SMALL)
	var top := FLOOR + BIG
	_parcel(g, Vector3(-0.3, top, 0.72), Vector3(0.5, 0.31, 0.38), 1, 3)
	_parcel(g, Vector3(-0.34, top + 0.31, 0.7), Vector3(0.31, 0.19, 0.25), 4, 5)
	_box(g, Vector3(0.2, top, 0.8), Vector3(0.31, 0.06, 0.19), 2)   # стопка писем
	_box(g, Vector3(0.22, top + 0.063, 0.8), Vector3(0.31, 0.06, 0.19), 8)
	_box(g, Vector3(0.2, top + 0.125, 0.8), Vector3(0.31, 0.06, 0.19), 2)
	_box(g, Vector3(0.2, top + 0.125, 0.8), Vector3(0.063, 0.063, 0.063), 3)
	var k := 0
	for y: float in [FLOOR + BIG, FLOOR + 0.5 + BIG, FLOOR + 1.0 + BIG]:   # ячейки
		for x: float in [-0.75, -0.25, 0.25]:
			k += 1
			if k % 4 == 0:
				_parcel(g, Vector3(x + 0.06, y, -0.78), Vector3(0.25, 0.22, 0.2), 1 if k == 4 else 12, 5)
			else:
				for j in 1 + k % 3:
					_box(g, Vector3(x + 0.02 + 0.12 * float(j), y, -0.78), Vector3(0.063, 0.25, 0.2), 2 if j % 2 == 0 else 8)
	# письма сохнут на верёвке под крышей
	g.line(Vector3(-1.3, 2.2, 0.72), Vector3(-0.2, 2.09, 1.05), 0.02, 0.02, 13)
	g.line(Vector3(-0.2, 2.09, 1.05), Vector3(0.95, 2.2, 0.75), 0.02, 0.02, 13)
	for e: Vector3 in [Vector3(-0.97, 1.94, 0.84), Vector3(-0.47, 1.88, 0.97), Vector3(0.34, 1.9, 0.93)]:
		_box(g, e, Vector3(0.31, 0.19, 0.063), 2)
		_box(g, e + Vector3(0, 0.063, 0.063), Vector3(0.063, 0.063, 0.02), 3)
	# вывеска: доска с письмом на двух верёвках
	for sx: float in [-0.22, 0.22]:
		g.line(SIGN + Vector3(sx, 0.45, 0), SIGN + Vector3(sx, 0.7, 0), 0.02, 0.02, 13)
	_box(g, SIGN, Vector3(0.69, 0.5, 0.063), 6)
	_box(g, SIGN + Vector3(0, 0.063, 0.063), Vector3(0.56, 0.38, 0.063), 2)
	for i in 5:   # клапан конверта
		for sx: float in [-1.0, 1.0]:
			g.put(SIGN + Vector3(sx * (0.25 - 0.0625 * float(i)), 0.41 - 0.05 * float(i), 0.063), 7)
	_box(g, SIGN + Vector3(0, 0.15, 0.063), Vector3(0.13, 0.13, 0.063), 3)
	if owl:
		var o := Vector3(-0.96875, top, 0.71875)   # середина кубика: сова ровная
		g.blob(o + Vector3(0, 0.24, 0), Vector3(0.2, 0.27, 0.18), 7)
		g.blob(o + Vector3(0, 0.22, 0.1), Vector3(0.14, 0.2, 0.1), 8, true)
		g.blob(o + Vector3(0, 0.56, 0), Vector3(0.25, 0.2, 0.2), 7)
		_box(g, o + Vector3(0, 0.36, 0.1875), Vector3(0.063, 0.13, 0.13), 10)   # клюв
		for sx: float in [-1.0, 1.0]:
			_box(g, o + Vector3(sx * 0.21875, 0.08, -0.03), Vector3(0.063, 0.32, 0.19), 11)
			_box(g, o + Vector3(sx * 0.1875, 0.7, 0.0), Vector3(0.063, 0.13, 0.063), 11)
			_box(g, o + Vector3(sx * 0.125, 0.47, 0.1875), Vector3(0.19, 0.19, 0.063), 8)
			_box(g, o + Vector3(sx * 0.125, 0.5625, 0.1875), Vector3(0.063, 0.063, 0.063), 9)
			_box(g, o + Vector3(sx * 0.09375, 0.0, 0.125), Vector3(0.13, 0.063, 0.13), 10)
		_box(g, o + Vector3(0, 0.25, 0.25), Vector3(0.31, 0.19, 0.063), 2)   # письмо в клюве
		_box(g, o + Vector3(0, 0.31, 0.3125), Vector3(0.063, 0.063, 0.063), 3)
	return _mesh(g, cols, mat, 0.08)

static func _box(g: VoxGrid, at: Vector3, size: Vector3, v: int) -> void:   # at — середина низа
	var n := Vector3i(maxi(1, roundi(size.x / g.s)), maxi(1, roundi(size.y / g.s)), maxi(1, roundi(size.z / g.s)))
	var o := g.cell(at + Vector3(0, g.s * 0.5, 0) - Vector3(float(n.x - 1), 0, float(n.z - 1)) * g.s * 0.5)
	for y in n.y:
		for z in n.z:
			for x in n.x:
				g.vset(o.x + x, o.y + y, o.z + z, v)

static func _parcel(g: VoxGrid, at: Vector3, size: Vector3, v: int, ribbon: int) -> void:
	_box(g, at, size, v)
	_box(g, at, Vector3(g.s, size.y, size.z), ribbon)
	_box(g, at, Vector3(size.x, size.y, g.s), ribbon)
