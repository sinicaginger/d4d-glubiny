@tool
class_name HeroPoly
extends RefCounted
## Гранёный (low-poly) герой по HeroLookDef, режим «Грани»: голова, туловище, руки, ноги — многогранники
## с плоскими гранями. Сколько сторон — head_sides / head_rings / body_sides / limb_sides: 4 — коробка,
## 6–8 — гранёное, 12+ — почти круглое. Части садятся на те же кости, что и кубики (HeroVox).

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()

func tri(a: Vector3, b: Vector3, cc: Vector3, out: Vector3, col: Color) -> void:
	var nn := (b - a).cross(cc - a)
	if nn.length_squared() < 1e-12:
		return
	if nn.dot(out) > 0.0:   # в Godot лицевая сторона — по часовой: нормаль треугольника смотрит внутрь
		var t := b
		b = cc
		cc = t
		nn = -nn
	var fn := -nn.normalized()
	v.append_array([a, b, cc])
	n.append_array([fn, fn, fn])
	c.append_array([col, col, col])

func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, out: Vector3, col: Color) -> void:
	tri(a, b, cc, out, col)
	tri(a, cc, d, out, col)

## эллипсоид: sides — граней по кругу, rings — поясов сверху вниз. lat0..lat1 — часть (−1 низ … 1 верх)
func ell(ctr: Vector3, r: Vector3, sides: int, rings: int, col: Color, lat0 := -1.0, lat1 := 1.0) -> void:
	sides = maxi(3, sides)
	rings = maxi(2, rings)
	var a0 := asin(clampf(lat0, -1.0, 1.0))
	var a1 := asin(clampf(lat1, -1.0, 1.0))
	var off := PI / float(sides)   # 4 стороны — грани смотрят вперёд/вбок, как у коробки
	for j in rings:
		var la := lerpf(a0, a1, float(j) / float(rings))
		var lb := lerpf(a0, a1, float(j + 1) / float(rings))
		for i in sides:
			var ta := TAU * float(i) / float(sides) + off
			var tb := TAU * float(i + 1) / float(sides) + off
			var p1 := ctr + Vector3(cos(la) * sin(ta) * r.x, sin(la) * r.y, cos(la) * cos(ta) * r.z)
			var p2 := ctr + Vector3(cos(la) * sin(tb) * r.x, sin(la) * r.y, cos(la) * cos(tb) * r.z)
			var p3 := ctr + Vector3(cos(lb) * sin(tb) * r.x, sin(lb) * r.y, cos(lb) * cos(tb) * r.z)
			var p4 := ctr + Vector3(cos(lb) * sin(ta) * r.x, sin(lb) * r.y, cos(lb) * cos(ta) * r.z)
			var out := (p1 + p2 + p3 + p4) * 0.25 - ctr
			quad(p1, p2, p3, p4, out, col)
	# срезанная часть — закрыть крышкой
	if lat0 > -0.999:
		_cap(ctr, r, a0, sides, off, Vector3.DOWN, col)
	if lat1 < 0.999:
		_cap(ctr, r, a1, sides, off, Vector3.UP, col)

func _cap(ctr: Vector3, r: Vector3, la: float, sides: int, off: float, out: Vector3, col: Color) -> void:
	var m := ctr + Vector3(0, sin(la) * r.y, 0)
	for i in sides:
		var ta := TAU * float(i) / float(sides) + off
		var tb := TAU * float(i + 1) / float(sides) + off
		tri(m, ctr + Vector3(cos(la) * sin(ta) * r.x, sin(la) * r.y, cos(la) * cos(ta) * r.z),
			ctr + Vector3(cos(la) * sin(tb) * r.x, sin(la) * r.y, cos(la) * cos(tb) * r.z), out, col)

## призма от верха к низу по Y: ra/rb — полуоси (x, z) сверху и снизу. 4 стороны = коробка
func tube(top: Vector3, bot: Vector3, ra: Vector2, rb: Vector2, sides: int, col: Color, caps := true, col_bot: Variant = null) -> void:
	sides = maxi(3, sides)
	var off := PI / float(sides)
	var k := 1.0 / cos(off) if sides == 4 else 1.0   # 4 стороны: ширина ровно 2r, как у коробки
	var axis := (top - bot).normalized()
	for i in sides:
		var ta := TAU * float(i) / float(sides) + off
		var tb := TAU * float(i + 1) / float(sides) + off
		var p1 := top + Vector3(sin(ta) * ra.x, 0, cos(ta) * ra.y) * k
		var p2 := top + Vector3(sin(tb) * ra.x, 0, cos(tb) * ra.y) * k
		var p3 := bot + Vector3(sin(tb) * rb.x, 0, cos(tb) * rb.y) * k
		var p4 := bot + Vector3(sin(ta) * rb.x, 0, cos(ta) * rb.y) * k
		var mid := (p1 + p2 + p3 + p4) * 0.25
		var out := mid - (top + bot) * 0.5
		out -= axis * out.dot(axis)
		quad(p1, p2, p3, p4, out, col)
		if caps:
			tri(top, p1, p2, axis, col)
			tri(bot, p3, p4, -axis, col if col_bot == null else col_bot)

func box(ctr: Vector3, sz: Vector3, col: Color) -> void:
	tube(ctr + Vector3(0, sz.y * 0.5, 0), ctr - Vector3(0, sz.y * 0.5, 0), Vector2(sz.x, sz.z) * 0.5, Vector2(sz.x, sz.z) * 0.5, 4, col)

func mesh(mat: Material) -> ArrayMesh:
	if v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if mat != null:
		am.surface_set_material(0, mat)
	return am

## часть тела на кости bn (те же размеры, что у кубиков)
static func part(sk: Skeleton3D, bn: String, d: HeroLookDef, mat: Material) -> ArrayMesh:
	var p := HeroPoly.new()
	var hips := HeroVox._bone_y(sk, "hips")
	var spine := HeroVox._bone_y(sk, "spine")
	var chest := HeroVox._bone_y(sk, "chest")
	var head := HeroVox._bone_y(sk, "head")
	var bs := d.body_sides
	var ls := d.limb_sides
	var sfx := bn.substr(bn.length() - 2) if bn.ends_with(".L") or bn.ends_with(".R") else ""
	match bn:
		"hips":
			p.tube(Vector3(0, 0.07, 0), Vector3(0, -0.11, 0), Vector2(d.hips_width, d.torso_depth * 0.95) * 0.5, Vector2(d.hips_width * 0.9, d.torso_depth * 0.9) * 0.5, bs, d.pants)
			if d.skirt:
				var sl := d.skirt_length
				p.tube(Vector3(0, 0.06, 0), Vector3(0, 0.06 - sl, 0), Vector2(d.hips_width + 0.04, d.torso_depth + 0.04) * 0.5,
					Vector2(d.hips_width + 0.04 + sl * 0.6, d.torso_depth + 0.04 + sl * 0.5) * 0.5, maxi(bs, 6), d.trim)
			if d.cape:
				var cl := d.cape_length
				p.box(Vector3(0, -cl * 0.5 + 0.1, -d.torso_depth * 0.5 - 0.02), Vector3(d.torso_width * 1.05, cl, 0.025), d.trim)
		"spine":
			var h := chest.y - spine.y + 0.02
			p.tube(Vector3(0, h, 0), Vector3(0, 0, 0), Vector2(d.torso_width * 0.85, d.torso_depth * 0.95) * 0.5, Vector2(d.hips_width, d.torso_depth * 0.95) * 0.5, bs, d.shirt)
			if d.belt:
				p.tube(Vector3(0, 0.03, 0), Vector3(0, -0.03, 0), Vector2(d.torso_width * 0.88 + 0.03, d.torso_depth + 0.03) * 0.5, Vector2(d.torso_width * 0.88 + 0.03, d.torso_depth + 0.03) * 0.5, bs, d.belt_color)
		"chest":
			var h := head.y - chest.y
			p.tube(Vector3(0, h, 0), Vector3(0, 0, 0), Vector2(d.torso_width, d.torso_depth) * 0.5, Vector2(d.torso_width * 0.85, d.torso_depth * 0.95) * 0.5, bs, d.shirt)
			p.tube(Vector3(0, h + 0.05, 0), Vector3(0, h - 0.01, 0), Vector2.ONE * d.head_size.x * 0.18, Vector2.ONE * d.head_size.x * 0.2, ls, d.skin)   # шея
			if d.collar:
				p.tube(Vector3(0, h + 0.03, 0), Vector3(0, h - 0.03, 0), Vector2(d.head_size.x * 0.75, d.torso_depth + 0.03) * 0.5, Vector2(d.head_size.x * 0.8, d.torso_depth + 0.03) * 0.5, bs, d.trim)
		"head":
			p._head(d)
		"upper_arm.L", "upper_arm.R":
			var l := absf(HeroVox._bone_y(sk, "upper_arm" + sfx).y - HeroVox._bone_y(sk, "forearm" + sfx).y)
			var col := d.shirt if d.sleeves != 2 else d.skin
			p.tube(Vector3(0, 0.03, 0), Vector3(0, -l - 0.01, 0), Vector2.ONE * d.arm_thick * 0.5, Vector2.ONE * d.arm_thick * 0.46, ls, col)
			p.ell(Vector3(0, 0.0, 0), Vector3.ONE * d.arm_thick * 0.55, ls, maxi(2, ls / 2), col)   # плечо
		"forearm.L", "forearm.R":
			var l := absf(HeroVox._bone_y(sk, "forearm" + sfx).y - HeroVox._bone_y(sk, "hand" + sfx).y)
			p.tube(Vector3(0, 0.01, 0), Vector3(0, -l, 0), Vector2.ONE * d.arm_thick * 0.46, Vector2.ONE * d.arm_thick * 0.4, ls, d.shirt if d.sleeves == 1 else d.skin)
		"hand.L", "hand.R":
			var hsz := d.hand_size
			p.ell(Vector3(0, -hsz * 0.5, 0), Vector3(hsz * 0.5, hsz * 0.6, hsz * 0.45), ls, maxi(2, ls / 2), d.glove_color if d.gloves else d.skin)
		"thigh.L", "thigh.R":
			var l := absf(HeroVox._bone_y(sk, "thigh" + sfx).y - HeroVox._bone_y(sk, "shin" + sfx).y)
			p.tube(Vector3(0, 0.05, 0), Vector3(0, -l - 0.01, 0), Vector2(d.leg_thick, d.leg_thick * 1.05) * 0.5, Vector2(d.leg_thick, d.leg_thick) * 0.45, ls, d.pants)
		"shin.L", "shin.R":
			var l := absf(HeroVox._bone_y(sk, "shin" + sfx).y - HeroVox._bone_y(sk, "foot" + sfx).y)
			var bh := minf(d.boot_height, l)
			var r1 := Vector2(d.leg_thick, d.leg_thick) * 0.45
			var r2 := Vector2(d.leg_thick, d.leg_thick) * 0.4
			if bh > 0.0:
				var t := 1.0 - bh / l
				var rm := r1.lerp(r2, t)
				p.tube(Vector3(0, 0.01, 0), Vector3(0, -l * t, 0), r1, rm, ls, d.pants)
				p.tube(Vector3(0, -l * t + 0.01, 0), Vector3(0, -l, 0), rm + Vector2.ONE * 0.012, r2 + Vector2.ONE * 0.012, ls, d.boots)
			else:
				p.tube(Vector3(0, 0.01, 0), Vector3(0, -l, 0), r1, r2, ls, d.pants)
		"foot.L", "foot.R":
			var fs := d.foot_size
			p.tube(Vector3(0, -0.08 + fs.y, fs.z * 0.5 - 0.08), Vector3(0, -0.08, fs.z * 0.5 - 0.08), Vector2(fs.x * 0.9, fs.z) * 0.5, Vector2(fs.x, fs.z * 1.05) * 0.5, maxi(4, ls), d.boots)
		_:
			return null
	return p.mesh(mat)

func _head(d: HeroLookDef) -> void:
	var hs := d.head_size
	var hc := Vector3(0, hs.y * 0.5, 0)
	var r := hs * 0.5
	ell(hc, r, d.head_sides, d.head_rings, d.skin)
	# лицо: глаза — плоские плашки на передней стороне головы
	var vx := d.voxel
	var ey := hs.y * (0.2 + 0.6 * d.eye_height)
	var fy := (ey - hc.y) / r.y
	var fz := r.z * sqrt(maxf(0.0, 1.0 - fy * fy)) * cos(PI / float(maxi(3, d.head_sides))) + 0.004
	var ew := float(d.eye_w) * vx
	var eh := float(d.eye_h) * vx
	for sx: float in [-1.0, 1.0]:
		var ex := sx * (d.eye_gap + ew * 0.5 - vx * 0.5)
		box(Vector3(ex, ey, fz), Vector3(ew, eh, 0.012), d.eyes)
		if d.eye_white:
			box(Vector3(ex - sx * (ew * 0.5 + vx * 0.5), ey, fz - 0.002), Vector3(vx, eh, 0.012), Color(0.97, 0.96, 0.94))
		if d.blush:
			box(Vector3(sx * (d.eye_gap + vx), ey - eh * 0.5 - vx * 1.5, fz - 0.004), Vector3(vx * 1.6, vx * 0.8, 0.012), d.skin.lerp(Color(1.0, 0.45, 0.5), 0.45))
	if d.mouth:
		box(Vector3(0, hs.y * 0.2, fz - 0.006), Vector3(vx * 2.0, vx * 0.6, 0.012), d.skin.darkened(0.45))
	_hair(d, hc, r)

func _hair(d: HeroLookDef, hc: Vector3, r: Vector3) -> void:
	if d.hair_style == 0:
		return
	var t := float(d.hair_thick) * d.voxel * 0.8
	var hr := r + Vector3.ONE * t
	var col := d.hair
	var s := d.head_sides
	# шапка: верх головы; у коротких — до середины, у остальных сзади ниже
	ell(hc + Vector3(0, 0, -t * 0.3), hr, s, maxi(2, d.head_rings / 2), col, 0.05, 1.0)
	var back_h := r.y * (0.9 if d.hair_style == 1 else 1.9)
	tube(hc + Vector3(0, r.y * 0.2, -r.z * 0.35), hc + Vector3(0, r.y * 0.2 - back_h, -r.z * 0.45), Vector2(hr.x * 0.98, hr.z * 0.7), Vector2(hr.x * 0.95, hr.z * 0.6), s, col)
	if d.bangs:
		# чёлка: наклонная плашка по лбу, от шапки вниз до бровей
		var fy := 0.55
		var bz := r.z * sqrt(1.0 - fy * fy) * cos(PI / float(maxi(3, s)))
		tube(hc + Vector3(0, r.y * 0.85, bz * 0.75), hc + Vector3(0, r.y * (fy - 0.12), bz + t * 0.4),
			Vector2(r.x * 0.85, t * 0.7), Vector2(r.x * 0.8, t * 0.6), 4, col)
	var hl := d.hair_length
	match d.hair_style:
		3:   # длинные
			if hl > 0.0:
				tube(hc + Vector3(0, -r.y * 0.6, -r.z * 0.6), hc + Vector3(0, -r.y * 0.6 - hl, -r.z * 0.7), Vector2(hr.x * 0.95, t * 2.0), Vector2(hr.x * 0.8, t * 1.6), maxi(4, s / 2), col)
		4:   # хвост
			ell(hc + Vector3(0, r.y * 0.4, -r.z - t * 1.5), Vector3.ONE * t * 2.2, 6, 3, col)
			if hl > 0.0:
				tube(hc + Vector3(0, r.y * 0.35, -r.z - t * 2.0), hc + Vector3(0, r.y * 0.35 - hl, -r.z - t * 3.5), Vector2.ONE * t * 1.6, Vector2.ONE * t * 0.8, maxi(4, d.limb_sides), col)
		5:   # пучок
			ell(hc + Vector3(0, r.y + t * 2.5, -r.z * 0.3), Vector3(t * 3.0, t * 2.4, t * 3.0), s, maxi(2, d.head_rings / 2), col)
		6:   # косички
			for sx: float in [-1.0, 1.0]:
				var p0 := hc + Vector3(sx * (r.x + t), -r.y * 0.1, -r.z * 0.1)
				tube(p0, p0 + Vector3(0, -maxf(hl, 0.1), -t), Vector2.ONE * t * 1.3, Vector2.ONE * t * 0.8, maxi(4, d.limb_sides), col)
