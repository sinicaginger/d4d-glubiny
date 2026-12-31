@tool
class_name PlantGen
extends RefCounted
## Растение (или камешек с рудой) из кубиков по материалу MaterialDef → «Растение».
## Цвета кубиков: 1 — стебель/ножка/камень (plant_color2), 2 — цветок/ягода/шляпка (plant_color), 3 — светлее (середина, пятна),
## 4 — веточки куста, 5 и 6 — листва светлее и темнее.

static func build(m: MaterialDef, rng: RandomNumberGenerator, voxel: float) -> VoxGrid:
	var s := voxel * m.plant_voxel
	var S := m.plant_size * rng.randf_range(0.85, 1.15)
	var vg := VoxGrid.new()
	vg.setup(S * 0.9 + s * 2.0, S * 1.3 + s * 2.0, s * 2.0, s)
	match m.plant:
		1:   # цветы: несколько стеблей с венчиками
			var n := rng.randi_range(3, 6)
			for i in n:
				var a := rng.randf() * TAU
				var r := rng.randf_range(0.0, S * 0.45)
				var b := Vector3(cos(a) * r, -s, sin(a) * r)
				var t := b + Vector3(rng.randf_range(-0.1, 0.1) * S, S * rng.randf_range(0.55, 1.0), rng.randf_range(-0.1, 0.1) * S)
				vg.line(b, t, s * 0.4, s * 0.4, 1)
				vg.put(t + Vector3(0, s, 0), 3)
				for d: Vector3 in [Vector3(s, 0, 0), Vector3(-s, 0, 0), Vector3(0, 0, s), Vector3(0, 0, -s), Vector3(0, s * 2.0, 0)]:
					vg.put(t + Vector3(0, s, 0) + d, 2, false)
				# листик у земли
				vg.put(b + Vector3(s, s * 2.0, 0), 1, false)
		2:
			match m.bush_form:
				0: _bush(vg, m, S, rng)
				1: _cactus(vg, m, S, rng)
				_:   # шар листвы с ягодами
					var c := Vector3(0, S * 0.45, 0)
					vg.blob(c, Vector3(S * 0.55, S * 0.45, S * 0.55), 1)
					vg.blob(c + Vector3(S * 0.25, S * 0.1, 0), Vector3(S * 0.35, S * 0.35, S * 0.35), 1)
					_dots(vg, m.plant_dots, rng, 2)
		3:   # гриб: ножка и шляпка, пятна на шляпке
			var n := rng.randi_range(1, 3)
			for i in n:
				var k := 1.0 if i == 0 else rng.randf_range(0.45, 0.7)
				var a := rng.randf() * TAU
				var b := Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else S * 0.45)
				var hh := S * 0.6 * k
				vg.line(b + Vector3(0, -s, 0), b + Vector3(0, hh, 0), S * 0.1 * k, S * 0.08 * k, 3)
				var cap := Vector3(S * 0.4, S * 0.22, S * 0.4) * k
				var cc := b + Vector3(0, hh, 0)
				var lo := vg.cell(cc - cap)
				var hi := vg.cell(cc + cap)
				for iy in range(lo.y, hi.y + 1):
					for iz in range(lo.z, hi.z + 1):
						for ix in range(lo.x, hi.x + 1):
							var p := vg.pos(ix, iy, iz) - cc
							if p.y >= -s * 0.5 and (p / cap).length() <= 1.0:
								vg.vset(ix, iy, iz, 2)
			for q in vg.fill:
				if vg.g[q] == 2 and rng.randf() < m.plant_dots * 0.5:
					vg.g[q] = 3
		4:   # кристаллы: острые столбики из камня
			vg.blob(Vector3(0, 0, 0), Vector3(S * 0.4, S * 0.18, S * 0.4), 1)
			var n := rng.randi_range(3, 6)
			for i in n:
				var a := rng.randf() * TAU
				var b := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, S * 0.3)
				var dir := (Vector3(cos(a) * 0.4, 1.0, sin(a) * 0.4) if i > 0 else Vector3.UP).normalized()
				var hh := S * (1.0 if i == 0 else rng.randf_range(0.45, 0.8))
				vg.line(b, b + dir * hh, S * 0.13, s * 0.3, 2, true)
			for q in vg.fill:
				if vg.g[q] == 2 and rng.randf() < 0.25:
					vg.g[q] = 3
		5:   # пучок травы: тонкие стебли
			var n := rng.randi_range(6, 11)
			for i in n:
				var a := rng.randf() * TAU
				var r := rng.randf_range(0.0, S * 0.3)
				var b := Vector3(cos(a) * r, -s, sin(a) * r)
				var t := b + Vector3(cos(a) * S * 0.25, S * rng.randf_range(0.5, 1.0), sin(a) * S * 0.25)
				vg.line(b, t, s * 0.4, s * 0.4, 1)
				if rng.randf() < m.plant_dots:
					vg.put(t + Vector3(0, s, 0), 2)
		7:   # тыква: рёбристые плоды на земле, листья и усики
			for i in 2:
				var r := S * (0.34 if i == 0 else 0.22)
				var c := Vector3(-S * 0.18, r * 0.72, 0) if i == 0 else Vector3(S * 0.36, r * 0.72, S * 0.2)
				var lo := vg.cell(c - Vector3.ONE * r * 1.1)
				var hi := vg.cell(c + Vector3.ONE * r * 1.1)
				for iy in range(lo.y, hi.y + 1):
					for iz in range(lo.z, hi.z + 1):
						for ix in range(lo.x, hi.x + 1):
							var p := vg.pos(ix, iy, iz) - c
							var rib := absf(sin(atan2(p.z, p.x) * 4.0))      # восемь долек
							if Vector3(p.x, p.y / 0.74, p.z).length() <= r * (0.88 + 0.12 * rib):
								vg.vset(ix, iy, iz, 2 if rib > 0.35 else 3)
				vg.line(c + Vector3(0, r * 0.6, 0), c + Vector3(s, r * 1.05, s), s * 0.5, s * 0.4, 4)
			for i in 7:
				var a := TAU * float(i) / 7.0 + rng.randf_range(-0.3, 0.3)
				var d := Vector3(cos(a), 0, sin(a))
				var tip := d * S * rng.randf_range(0.5, 0.75) + Vector3(0, S * rng.randf_range(0.12, 0.34), 0)
				vg.line(d * S * 0.15, tip, s * 0.4, s * 0.4, 1, false)
				vg.blob(tip, Vector3(S * 0.16, s * 0.8, S * 0.16), 5 if i % 2 == 0 else 1)
		_:   # 6 — камень с вкраплениями руды
			vg.blob(Vector3(0, S * 0.25, 0), Vector3(S * 0.55, S * 0.4, S * 0.45), 1)
			vg.blob(Vector3(S * 0.3, S * 0.15, S * 0.2), Vector3(S * 0.3, S * 0.25, S * 0.3), 1)
			_dots(vg, m.plant_dots, rng, 2)
	return vg

# ───── КУСТ ─────

## Форма куста, общая для кубиков и реалистичного вида: веточки от корня в стороны и вверх, на них — пучки листвы.
## → [[точки веточки], [[середина пучка, полуоси]]]
static func bush_twigs(S: float, rng: RandomNumberGenerator) -> Array:
	var twigs: Array = []
	var tufts: Array = []
	var n := rng.randi_range(7, 10)
	var a0 := rng.randf() * TAU
	for i in n:
		var a := a0 + TAU * float(i) / float(n - 1) + rng.randf_range(-0.3, 0.3)
		var mid := i == n - 1   # одна — вверх из середины
		var out := S * (rng.randf_range(0.0, 0.1) if mid else rng.randf_range(0.3, 0.56))
		var top := S * (rng.randf_range(0.8, 0.98) if mid else rng.randf_range(0.32, 0.72))
		var d := Vector3(cos(a), 0, sin(a))
		var tip := d * out + Vector3(0, top, 0)
		var knee := d * out * 0.45 + Vector3(0, top * 0.6, 0)
		twigs.append([d * S * (0.02 if mid else 0.09) - Vector3(0, S * 0.05, 0), knee, tip])
		tufts.append([tip, Vector3(1.0, 0.7, 1.0) * S * rng.randf_range(0.13, 0.19)])
		# боковой побег: пучок пониже и в сторону
		var sd := d.rotated(Vector3.UP, rng.randf_range(0.7, 1.3) * (1.0 if rng.randf() < 0.5 else -1.0))
		var b := knee.lerp(tip, 0.25) + sd * S * rng.randf_range(0.12, 0.2) + Vector3(0, S * rng.randf_range(0.0, 0.1), 0)
		twigs.append([knee, knee.lerp(b, 0.5) + Vector3(0, S * 0.02, 0), b])
		tufts.append([b, Vector3(1.0, 0.65, 1.0) * S * rng.randf_range(0.1, 0.15)])
	return [twigs, tufts]

static func _bush(vg: VoxGrid, m: MaterialDef, S: float, rng: RandomNumberGenerator) -> void:
	var form := bush_twigs(S, rng)
	var s := vg.s
	for t: Array in form[0]:
		vg.line(t[0], t[1], s * 0.45, s * 0.45, 4)
		vg.line(t[1], t[2], s * 0.45, s * 0.45, 4)
	for t: Array in form[1]:
		var c: Vector3 = t[0]
		var r: Vector3 = (t[1] as Vector3).max(Vector3.ONE * s * 1.1)
		# листики: короткие пластинки наружу от веточки, вперемешку светлые и тёмные, между ними просвет
		var ll := maxf(S * 0.085, s * 1.8)
		for k in int(clampf(3.0 * (r.x * r.z) / (ll * ll), 9.0, 36.0)):
			var y := rng.randf_range(-0.8, 1.0)
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), 0, sin(a)) * sqrt(1.0 - y * y) + Vector3(0, y, 0)
			var at := c + d * r * rng.randf_range(0.35, 1.25)
			var fw := Vector3(d.x, rng.randf_range(-0.5, 0.4), d.z).normalized()
			var sd := fw.cross(Vector3.UP).normalized()
			var col := 5 if y + rng.randf_range(-0.5, 0.5) > 0.45 else (6 if y + rng.randf_range(-0.5, 0.5) < -0.2 else 1)
			if at.y < s:
				continue
			vg.line(at, at + fw * ll, s * 0.4, s * 0.4, col)
			vg.put(at + fw * ll * 0.5 + sd * s, col, false)
			vg.put(at + fw * ll * 0.5 - sd * s, col, false)
		# ягоды — по краю пучка, сбоку и снизу
		for k in 4:
			if rng.randf() < m.plant_dots * 1.4:
				var a := rng.randf() * TAU
				var y := rng.randf_range(-0.6, 0.5)
				var d := Vector3(cos(a), 0, sin(a)) * sqrt(1.0 - y * y) + Vector3(0, y, 0)
				var at := c + d * (r + Vector3.ONE * s * 0.5)
				vg.put(at, 2)
				if s < S * 0.07:   # мелкие кубики — ягоды кистью
					vg.put(at + Vector3(s, 0, 0), 3)
					vg.put(at - Vector3(0, s, 0), 2)

## лепёшки кактуса: [середина, вверх вдоль лепёшки, нормаль, полувысота]. Новые растут с верхнего края старых
static func cactus_pads(S: float, rng: RandomNumberGenerator) -> Array:
	var h := S * 0.24
	var a := rng.randf() * TAU
	var out: Array = [[Vector3(0, h * 0.85, 0), Vector3.UP, Vector3(cos(a), 0, sin(a)), h]]
	var row: Array = out.duplicate()
	for level in 2:
		var next: Array = []
		for p: Array in row:
			var up: Vector3 = p[1]
			var nn: Vector3 = p[2]
			var side := up.cross(nn).normalized()
			var kids := rng.randi_range(2, 3) if level == 0 else rng.randi_range(1, 2)
			for i in kids:
				var k := (float(i) - float(kids - 1) * 0.5) * 1.1 + rng.randf_range(-0.2, 0.2)
				var root := (p[0] as Vector3) + (up * cos(k) + side * sin(k) * 0.75) * float(p[3]) * 0.98
				var u2 := (up * cos(k) + side * sin(k) + nn * rng.randf_range(-0.35, 0.35) + Vector3.UP * 0.3).normalized()
				var n2 := nn.rotated(up, rng.randf_range(0.5, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0))
				n2 = (n2 - u2 * n2.dot(u2)).normalized()
				var h2 := float(p[3]) * rng.randf_range(0.7, 0.9)
				next.append([root + u2 * h2 * 0.85, u2, n2, h2])
		out.append_array(next)
		row = next
	return out

static func _cactus(vg: VoxGrid, m: MaterialDef, S: float, rng: RandomNumberGenerator) -> void:
	for p: Array in cactus_pads(S, rng):
		var c: Vector3 = p[0]
		var up: Vector3 = p[1]
		var nn: Vector3 = p[2]
		var h: float = p[3]
		var side := up.cross(nn)
		var thick := maxf(h * 0.24, vg.s * 1.05)
		var lo := vg.cell(c - Vector3.ONE * h)
		var hi := vg.cell(c + Vector3.ONE * h)
		for iy in range(lo.y, hi.y + 1):
			for iz in range(lo.z, hi.z + 1):
				for ix in range(lo.x, hi.x + 1):
					var o := vg.pos(ix, iy, iz) - c
					if Vector3(o.dot(side) / (h * (0.72 + 0.16 * o.dot(up) / h)), o.dot(up) / h, o.dot(nn) / thick).length() <= 1.0:
						vg.vset(ix, iy, iz, 5 if rng.randf() < 0.12 else 1, false)
		for k: float in [-0.6, 0.0, 0.6]:   # плоды по верхнему краю
			if rng.randf() < m.plant_dots:
				vg.put(c + (up * cos(k) + side * sin(k) * 0.75) * (h + vg.s * 0.5), 2)
				vg.put(c + (up * cos(k) + side * sin(k) * 0.75) * (h + vg.s * 1.5), 2)

# кубики на поверхности → цвет v (ягоды, цветы, руда)
static func _dots(vg: VoxGrid, amount: float, rng: RandomNumberGenerator, v: int) -> void:
	var sy := vg.w * vg.w
	for q in vg.fill:
		var ix := q % vg.w
		var iz := (q / vg.w) % vg.w
		var iy := q / sy
		var out := vg.vget(ix + 1, iy, iz) == 0 or vg.vget(ix - 1, iy, iz) == 0 or vg.vget(ix, iy + 1, iz) == 0 \
			or vg.vget(ix, iy, iz + 1) == 0 or vg.vget(ix, iy, iz - 1) == 0
		if out and rng.randf() < amount * 0.5:
			vg.g[q] = v

static func colors(m: MaterialDef) -> Array:
	return [Color.BLACK, m.plant_color2, m.plant_color, m.plant_color.lightened(0.35) if m.plant != 3 else Color(0.95, 0.92, 0.85),
		Color(0.36, 0.26, 0.17), m.plant_color2.lightened(0.2), m.plant_color2.darkened(0.12)]
