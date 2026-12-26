@tool
class_name PlantGen
extends RefCounted
## Растение (или камешек с рудой) из кубиков по материалу MaterialDef → «Растение».
## Цвета кубиков: 1 — стебель/ножка/камень (plant_color2), 2 — цветок/ягода/шляпка (plant_color), 3 — светлее (середина, пятна).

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
		2:   # куст: шар листвы с ягодами/цветами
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
		_:   # 6 — камень с вкраплениями руды
			vg.blob(Vector3(0, S * 0.25, 0), Vector3(S * 0.55, S * 0.4, S * 0.45), 1)
			vg.blob(Vector3(S * 0.3, S * 0.15, S * 0.2), Vector3(S * 0.3, S * 0.25, S * 0.3), 1)
			_dots(vg, m.plant_dots, rng, 2)
	return vg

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
	return [Color.BLACK, m.plant_color2, m.plant_color, m.plant_color.lightened(0.35) if m.plant != 3 else Color(0.95, 0.92, 0.85)]
