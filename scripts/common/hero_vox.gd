@tool
class_name HeroVox
extends RefCounted
## Собирает героя из кубиков по HeroLookDef прямо на костях модели со скелетом (hero_rig.tscn):
## на каждую кость (BoneAttachment3D) — своя сетка, старые ящики прячутся. Длины частей — по костям скелета.

enum { SKIN = 1, HAIR, EYES, SHIRT, TRIM, PANTS, BOOTS, GLOVE, BELT, WHITE, BLUSH, MOUTH }

static func _cols(d: HeroLookDef) -> Array:
	return [Color.BLACK, d.skin, d.hair, d.eyes, d.shirt, d.trim, d.pants, d.boots, d.glove_color, d.belt_color,
		Color(0.97, 0.96, 0.94), d.skin.lerp(Color(1.0, 0.45, 0.5), 0.45), d.skin.darkened(0.45)]

## коробка с центром c и размером sz (м), цвет v. Углы скругляются на round
static func box(g: VoxGrid, c: Vector3, sz: Vector3, v: int, rnd: float, over := true) -> void:
	var a := g.cell(c - sz * 0.5 + Vector3.ONE * g.s * 0.5)
	var b := g.cell(c + sz * 0.5 - Vector3.ONE * g.s * 0.5)
	var n := Vector3i(b.x - a.x, b.y - a.y, b.z - a.z)
	for iy in range(a.y, b.y + 1):
		for iz in range(a.z, b.z + 1):
			for ix in range(a.x, b.x + 1):
				if rnd > 0.0 and n.x > 1 and n.z > 1:
					# скругление: кубики вне «суперэллипса» не ставятся. rnd 0 — коробка, 1 — почти шар
					var e := lerpf(16.0, 2.0, clampf(rnd, 0.0, 1.0))
					var px := absf((float(ix - a.x) + 0.5) / float(n.x + 1) * 2.0 - 1.0)
					var pz := absf((float(iz - a.z) + 0.5) / float(n.z + 1) * 2.0 - 1.0)
					var py := absf((float(iy - a.y) + 0.5) / float(n.y + 1) * 2.0 - 1.0) if n.y > 1 else 0.0
					if pow(px, e) + pow(pz, e) + (pow(py, e) if rnd > 0.3 else 0.0) > 1.0:
						continue
				g.vset(ix, iy, iz, v, over)

static func _grid(d: HeroLookDef, half: float, up: float, down: float) -> VoxGrid:
	var g := VoxGrid.new()
	g.setup(half, up, down, d.voxel)
	return g

static func _bone_y(sk: Skeleton3D, name: String) -> Vector3:
	var i := sk.find_bone(name)
	return sk.get_bone_global_rest(i).origin if i >= 0 else Vector3.ZERO

## применить к модели (корень hero_rig). Можно звать много раз — старые кубики заменяются
static func apply(model: Node, d: HeroLookDef, mat: Material) -> void:
	var sk := _find_skel(model)
	if sk == null:
		return
	for ba in sk.get_children():
		if not (ba is BoneAttachment3D):
			continue
		for ch in ba.get_children():
			if ch.name == "HeroVox":
				ch.free()
			elif ch is MeshInstance3D:
				(ch as MeshInstance3D).visible = d == null or not d.enabled
	if d == null or not d.enabled:
		return
	var cols := _cols(d)
	var done := {}
	for ba in sk.get_children():
		if not (ba is BoneAttachment3D):
			continue
		var bn := String((ba as BoneAttachment3D).bone_name)
		if done.has(bn):
			continue
		done[bn] = true
		var mi := MeshInstance3D.new()
		mi.name = "HeroVox"
		if d.style == 1:
			mi.mesh = HeroPoly.part(sk, bn, d, mat)   # гранёный (low-poly)
		else:
			var g := _part(sk, bn, d)
			if g != null:
				mi.mesh = g.mesh(cols, mat, d.shade, false)
		if mi.mesh == null:
			mi.free()
			continue
		ba.add_child(mi)

static func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for ch in n.get_children():
		var s := _find_skel(ch)
		if s != null:
			return s
	return null

static func _part(sk: Skeleton3D, bn: String, d: HeroLookDef) -> VoxGrid:
	var r := d.round_corners
	var v := d.voxel
	var hips := _bone_y(sk, "hips")
	var spine := _bone_y(sk, "spine")
	var chest := _bone_y(sk, "chest")
	var head := _bone_y(sk, "head")
	var side := 1.0 if bn.ends_with(".L") else -1.0
	match bn:
		"hips":
			var g := _grid(d, maxf(d.hips_width, 0.5), 0.3, 0.9)
			box(g, Vector3(0, -0.02, 0), Vector3(d.hips_width, 0.18, d.torso_depth * 0.95), PANTS, r)
			if d.skirt:
				var sl := d.skirt_length
				var n := maxi(1, int(sl / v))
				for i in n + 1:
					var t := float(i) / float(n)
					var w := d.hips_width + 0.04 + t * sl * 0.3
					box(g, Vector3(0, 0.04 - t * sl, 0), Vector3(w, v, d.torso_depth + 0.04 + t * sl * 0.25), TRIM, 0.6)
			if d.cape:
				var cl := d.cape_length
				box(g, Vector3(0, -cl * 0.5 + 0.1, -d.torso_depth * 0.5 - v), Vector3(d.torso_width * 1.05, cl, v), TRIM, 0.0)
			return g
		"spine":
			var h := chest.y - spine.y + 0.02
			var g := _grid(d, 0.4, h + 0.1, 0.1)
			box(g, Vector3(0, h * 0.5, 0), Vector3(d.torso_width * 0.85, h, d.torso_depth * 0.95), SHIRT, r)
			if d.belt:
				box(g, Vector3(0, 0.0, 0), Vector3(d.torso_width * 0.88 + v, 0.06, d.torso_depth + v), BELT, r)
			return g
		"chest":
			var h := head.y - chest.y
			var g := _grid(d, 0.45, h + 0.15, 0.05)
			box(g, Vector3(0, h * 0.5, 0), Vector3(d.torso_width, h, d.torso_depth), SHIRT, r)
			if d.collar:
				box(g, Vector3(0, h, 0), Vector3(d.head_size.x * 0.75, v * 1.5, d.torso_depth + v), TRIM, 0.6)
			return g
		"head":
			var hs := d.head_size
			var t := float(d.hair_thick) * v
			var g := _grid(d, maxf(hs.x, hs.z) * 0.5 + t + 0.25, hs.y + t + 0.3, maxf(d.hair_length, 0.0) + 0.2)
			box(g, Vector3(0, hs.y * 0.5, 0), hs, SKIN, r * 0.6)
			var fz := hs.z * 0.5 + v * 0.3
			var ey := hs.y * (0.2 + 0.6 * d.eye_height)
			for sx in [-1.0, 1.0]:
				for i in d.eye_w:
					for j in d.eye_h:
						g.put(Vector3(sx * d.eye_gap + float(i) * v * sx, ey + float(j) * v - float(d.eye_h - 1) * v * 0.5, fz - v * 0.5), EYES)
				if d.eye_white:
					for j in d.eye_h:
						g.put(Vector3(sx * d.eye_gap - v * sx, ey + float(j) * v - float(d.eye_h - 1) * v * 0.5, fz - v * 0.5), WHITE)
				if d.blush:
					g.put(Vector3(sx * (d.eye_gap + v), ey - v * 2.0, fz - v * 0.5), BLUSH)
			if d.mouth:
				g.put(Vector3(-v * 0.5, hs.y * 0.18, fz - v * 0.5), MOUTH)
				g.put(Vector3(v * 0.5, hs.y * 0.18, fz - v * 0.5), MOUTH)
			_hair(g, d, hs, t)
			return g
		"upper_arm.L", "upper_arm.R":
			var l := absf(_bone_y(sk, "upper_arm" + bn.substr(9)).y - _bone_y(sk, "forearm" + bn.substr(9)).y)
			var g := _grid(d, 0.2, 0.1, l + 0.1)
			box(g, Vector3(0, -l * 0.5 + 0.02, 0), Vector3(d.arm_thick, l + 0.04, d.arm_thick), SHIRT if d.sleeves != 2 else SKIN, r)
			return g
		"forearm.L", "forearm.R":
			var l := absf(_bone_y(sk, "forearm" + bn.substr(7)).y - _bone_y(sk, "hand" + bn.substr(7)).y)
			var g := _grid(d, 0.2, 0.1, l + 0.1)
			box(g, Vector3(0, -l * 0.5, 0), Vector3(d.arm_thick * 0.92, l, d.arm_thick * 0.92), SHIRT if d.sleeves == 1 else SKIN, r)
			return g
		"hand.L", "hand.R":
			var g := _grid(d, 0.15, 0.05, d.hand_size + 0.1)
			box(g, Vector3(0, -d.hand_size * 0.5, 0), Vector3.ONE * d.hand_size, GLOVE if d.gloves else SKIN, r)
			return g
		"thigh.L", "thigh.R":
			var l := absf(_bone_y(sk, "thigh" + bn.substr(5)).y - _bone_y(sk, "shin" + bn.substr(5)).y)
			var g := _grid(d, 0.2, 0.1, l + 0.1)
			box(g, Vector3(0, -l * 0.5 + 0.03, 0), Vector3(d.leg_thick, l + 0.06, d.leg_thick * 1.05), PANTS, r)
			return g
		"shin.L", "shin.R":
			var l := absf(_bone_y(sk, "shin" + bn.substr(4)).y - _bone_y(sk, "foot" + bn.substr(4)).y)
			var g := _grid(d, 0.2, 0.1, l + 0.1)
			box(g, Vector3(0, -l * 0.5, 0), Vector3(d.leg_thick * 0.93, l, d.leg_thick * 0.98), PANTS, r)
			if d.boot_height > 0.0:
				var bh := minf(d.boot_height, l)
				box(g, Vector3(0, -l + bh * 0.5, 0), Vector3(d.leg_thick * 0.93 + v, bh, d.leg_thick * 0.98 + v), BOOTS, r)
			return g
		"foot.L", "foot.R":
			var fs := d.foot_size
			var g := _grid(d, 0.25, 0.1, 0.2)
			box(g, Vector3(0, -0.08 + fs.y * 0.5, fs.z * 0.5 - 0.08), fs, BOOTS, r * 0.6)
			return g
	return null

static func _hair(g: VoxGrid, d: HeroLookDef, hs: Vector3, t: float) -> void:
	if d.hair_style == 0:
		return
	var v := d.voxel
	var top := hs.y
	# шапка волос сверху и сзади
	box(g, Vector3(0, top + t * 0.5, -v * 0.5), Vector3(hs.x + t * 2.0, t, hs.z + t), HAIR, 0.5)
	var back_h := hs.y * (0.55 if d.hair_style == 1 else 1.0)
	box(g, Vector3(0, top - back_h * 0.5, -hs.z * 0.5 - t * 0.5), Vector3(hs.x + t * 2.0, back_h, t), HAIR, 0.3)
	var side_h := hs.y * (0.35 if d.hair_style == 1 else 0.8)
	for sx in [-1.0, 1.0]:
		box(g, Vector3(sx * (hs.x * 0.5 + t * 0.5), top - side_h * 0.5, -hs.z * 0.15), Vector3(t, side_h, hs.z * 0.7), HAIR, 0.3)
	if d.bangs:
		box(g, Vector3(0, top - v * 1.0, hs.z * 0.5 + t * 0.5 - v * 0.2), Vector3(hs.x + t, v * 2.0, t), HAIR, 0.3)
	var hl := d.hair_length
	match d.hair_style:
		3:   # длинные: сзади ниже головы
			if hl > 0.0:
				box(g, Vector3(0, -hl * 0.5, -hs.z * 0.5 - t * 0.5), Vector3(hs.x + t * 1.5, hl, t * 1.5), HAIR, 0.4)
		4:   # хвост: от затылка вниз
			box(g, Vector3(0, top * 0.75, -hs.z * 0.5 - t - v), Vector3(v * 3.0, v * 3.0, v * 2.0), HAIR, 0.5)
			if hl > 0.0:
				g.line(Vector3(0, top * 0.7, -hs.z * 0.5 - t - v * 1.5), Vector3(0, top * 0.7 - hl, -hs.z * 0.5 - t - v * 3.0), v * 1.4, v * 0.8, HAIR)
		5:   # пучок на макушке
			g.blob(Vector3(0, top + t + v * 2.0, -hs.z * 0.2), Vector3(v * 2.6, v * 2.2, v * 2.6), HAIR)
		6:   # две косички по бокам
			for sx in [-1.0, 1.0]:
				var p0 := Vector3(sx * (hs.x * 0.5 + t), hs.y * 0.3, -hs.z * 0.1)
				g.line(p0, p0 + Vector3(sx * v, -maxf(hl, 0.1), -v), v * 1.2, v * 0.8, HAIR)
