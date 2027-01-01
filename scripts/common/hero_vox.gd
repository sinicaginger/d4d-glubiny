@tool
class_name HeroVox
extends RefCounted
## Собирает героя из кубиков по HeroLookDef прямо на костях модели со скелетом (hero_rig.tscn):
## Формы: прежние — здесь, аниме — hero_anime.gd (что строить, решает HeroLookDef.figure).
## на каждую кость (BoneAttachment3D) — своя сетка, старые ящики прячутся. Длины частей — по костям скелета.

enum { SKIN = 1, HAIR, EYES, SHIRT, TRIM, PANTS, BOOTS, GLOVE, BELT, WHITE, BLUSH, MOUTH, PACK, ROLL }

static func _cols(d: HeroLookDef) -> Array:
	return [Color.BLACK, d.skin, d.hair, d.eyes, d.shirt, d.trim, d.pants, d.boots, d.glove_color, d.belt_color,
		Color(0.97, 0.96, 0.94), d.skin.lerp(Color(1.0, 0.45, 0.5), 0.45), d.skin.darkened(0.45), d.backpack_color, d.bedroll_color] + HeroAnime.more_cols(d)

## тело из кубиков с центром c и размером sz (м), цвет v. В плане — многоугольник из sides сторон
## (4 — коробка, 6 — шестигранник, 8 — восьмигранник, 12+ — почти круг); bevel — пояса скосов сверху и снизу
## (0 — прямые стенки, 1 — фаска, 2–4 — всё круглее). keep(p) — дополнительный отбор кубиков (p от центра)
static func shape(g: VoxGrid, c: Vector3, sz: Vector3, v: int, sides := 4, bevel := 0, over := true, keep := Callable()) -> void:
	var hx := maxf(sz.x * 0.5, g.s * 0.5) + 0.001
	var hy := maxf(sz.y * 0.5, g.s * 0.5) + 0.001
	var hz := maxf(sz.z * 0.5, g.s * 0.5) + 0.001
	var S := maxi(3, sides)
	var ns: Array[Vector2] = []
	for k in S:
		var an := TAU * float(k) / float(S)
		ns.append(Vector2(cos(an), sin(an)))
	var lats: Array[Vector2] = []
	for i in bevel:
		var la := PI * 0.5 * float(i + 1) / float(bevel + 1)
		lats.append(Vector2(cos(la), sin(la)))
	var a := g.cell(c - Vector3(hx, hy, hz))
	var b := g.cell(c + Vector3(hx, hy, hz))
	for iy in range(a.y, b.y + 1):
		for iz in range(a.z, b.z + 1):
			for ix in range(a.x, b.x + 1):
				var p := g.pos(ix, iy, iz) - c
				var qy := absf(p.y / hy)
				if qy > 1.0:
					continue
				var qx := p.x / hx
				var qz := p.z / hz
				var r := -1e9
				for n in ns:
					r = maxf(r, qx * n.x + qz * n.y)
				if r > 1.0:
					continue
				var out := false
				for l in lats:
					if r * l.x + qy * l.y > 1.0:
						out = true
						break
				if out or (keep.is_valid() and not keep.call(p)):
					continue
				g.vset(ix, iy, iz, v, over)

## простая коробка из кубиков
static func box(g: VoxGrid, c: Vector3, sz: Vector3, v: int, over := true) -> void:
	shape(g, c, sz, v, 4, 0, over)

## поставить кубик цвета v на лицо: первый кубик кожи спереди (z+) в точке x, y — глаза ложатся на любую форму головы
static func face(g: VoxGrid, x: float, y: float, v: int) -> void:
	var cl := g.cell(Vector3(x, y, 0.0))
	for iz in range(g.w - 1, -1, -1):
		var o := g.vget(cl.x, cl.y, iz)
		if o != 0:
			if o == SKIN:
				g.vset(cl.x, cl.y, iz, v)
			return

static func _grid(d: HeroLookDef, half: float, up: float, down: float) -> VoxGrid:
	var g := VoxGrid.new()
	if _lattice:
		# рядом со своими частями кубики стоят в одной решётке с ними: чётная ширина, сустав — на углу кубика
		var s := maxf(d.voxel, 0.01)
		half = (ceilf(half / s) - 0.01) * s
		down = ceilf(down / s) * s
	g.setup(half, up, down, d.voxel, 0.01 if _lattice else 0.02)
	return g

static var _lattice := false

## встроенная часть отдельно (шаблоны HeroParts): имя кости (forearm_l), «hair» — волосы без головы, «pack» — рюкзак
static func piece_grid(sk: Skeleton3D, p: String, d: HeroLookDef) -> VoxGrid:
	var bn: String = {"hair": "head", "pack": "chest"}.get(p, p)
	if bn.ends_with("_l") or bn.ends_with("_r"):
		bn = bn.left(-2) + "." + bn.right(1).to_upper()
	_lattice = true
	var g := _part(sk, bn, d, 2 if p == "hair" or p == "pack" else 1)
	_lattice = false
	return g

static func _bone_y(sk: Skeleton3D, name: String) -> Vector3:
	var i := sk.find_bone(name)
	return sk.get_bone_global_rest(i).origin if i >= 0 else Vector3.ZERO

## применить к модели (корень hero_rig). Можно звать много раз — старые кубики заменяются
## sprites — вместо кубиков плоские картинки частей (PartSprite, game_config hero_sprites); folder — свои картинки
## pixel — размер пикселя своих картинок, м (0 — как кубик героя)
## ase — части из .aseprite (PartSprite.ase_parts): часть → действие → сторона → кадры
static func apply(model: Node, d: HeroLookDef, mat: Material, sprites := false, folder := "res://sprites/hero_parts/", vertical := 55.0, pixel := 0.0, ase := {}) -> void:
	var sk := _find_skel(model)
	if sk == null:
		return
	model.set_meta("look", d)
	d = HeroAnime.resolve(d)   # фигура (HeroLookDef.figure) приносит свои пропорции
	# надетые вещи (WornVox): что закрыто ими целиком, того у тела нет
	var worn: Array = model.get_meta("worn", []) if d != null and d.enabled and not sprites else []
	if not worn.is_empty():
		d = WornVox.under(d, worn) if d.figure < AnimeBody.FIGURE else AnimeBody.worn(d, worn)
	if d != null and d.enabled and not sprites and VrmHero.change(sk, VrmHero.want(model), worn, model.get_meta("look")):
		return
	skeleton(sk, d)
	model.add_to_group(CharInk.PEOPLE)
	for ch in sk.get_children():
		if ch is MeshInstance3D and ch.has_meta("hero_vox"):   # гладкое тело (AnimeBody)
			ch.free()
	for ba in sk.get_children():
		if not (ba is BoneAttachment3D):
			continue
		for ch in ba.get_children():
			if ch.name == "HeroVox" or ch.has_meta("hero_vox"):   # несколько на одной кости: имя у второго другое
				ch.free()
			elif ch is MeshInstance3D:
				(ch as MeshInstance3D).visible = d == null or not d.enabled
	if d == null or not d.enabled:
		return
	VrmHero.remove(sk)
	var doll := VrmHero.want(model)      # модель из файла .vrm
	if doll != "" and not sprites and VrmHero.dress(sk, doll, worn, model.get_meta("look")):
		return
	if d.figure >= AnimeBody.FIGURE and not sprites:
		AnimeBody.dress(sk, d)
		return
	var cols := _cols(d)
	var done := {}
	# свои части из MagicaVoxel (HeroParts, поля own_*): герой с ними всегда из кубиков, картинки их не покажут
	var mine := HeroParts.gather(sk, d)
	var gear := WornVox.build(sk, d, mat, worn, mine) if not worn.is_empty() else {}
	if not (mine["slots"] as Dictionary).is_empty():
		_apply_own(sk, d, mat, cols, mine, gear)
		return
	var ready := HeroAnime.meshes(sk, d, mat) if d.figure > 0 and not sprites else {}
	for ba in sk.get_children():
		if not (ba is BoneAttachment3D):
			continue
		var bn := String((ba as BoneAttachment3D).bone_name)
		if done.has(bn):
			continue
		done[bn] = true
		var worn_n := ba.get_child_count()
		if _wear(sk, ba, bn, gear):
			if d.figure > 0 and not sprites and HeroParts.norm(bn) == "head" and ba.get_child_count() > worn_n:
				for i in range(worn_n, ba.get_child_count()):   # примятые волосы и шапка — как голова: тень даёт только шар
					(ba.get_child(i) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_head_shadow(ba.get_child(worn_n), d)
			continue
		if d.figure > 0 and not sprites:
			if ready.get(bn) != null:
				var mi := MeshInstance3D.new()
				mi.name = "HeroVox"
				mi.set_meta("hero_vox", true)
				mi.mesh = ready[bn]
				ba.add_child(mi)
				if HeroParts.norm(bn) == "head":
					_head_shadow(mi, d)
			continue
		var g := _part(sk, bn, d)
		if sprites:
			if g == null:
				continue
			var sh := PartSprite.shoot(g, cols, 0.0 if d.minimal else d.shade)
			if sh.is_empty():
				continue
			var ps := PartSprite.new()
			ps.name = "HeroVox"
			ps.set_meta("hero_vox", true)
			ps.pixel_size = pixel if pixel > 0.0 else g.s
			ps.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			ps.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			ps.shaded = true
			ps.double_sided = true
			ps.position = sh["center"]
			ps.vertical = vertical
			ps.rig = model
			var gc: Resource = load("res://config/game_config.tres") if ResourceLoader.exists("res://config/game_config.tres") else null
			if gc != null:
				ps.depth_step = float(gc.get("hero_sprites_depth"))
				ps.side_hold = float(gc.get("hero_sprites_side_hold"))
				ps.by_body = bool(gc.get("hero_sprites_side_by_body"))
				ps.tilt = float(gc.get("hero_sprites_tilt"))
				ps.use_high = bool(gc.get("hero_sprites_high"))
				ps.use_low = bool(gc.get("hero_sprites_low"))
			var part := bn.to_lower().replace(".", "_")
			var sd: Dictionary = sh["sides"]
			for k: String in sd.keys():
				var own := folder.path_join("%s_%s.png" % [part, k])
				if ResourceLoader.exists(own):
					sd[k] = load(own)
				elif pixel > 0.0 and k != "front":
					sd.erase(k)   # пиксель-арт: снимок с кубиков другого размера не подмешиваем — возьмётся ближайшая своя сторона
			ps.sides = sd
			ps.texture = sd["front"]
			# кто ближе (на одной глубине): порядок слоёв hero.aseprite, без него — свой по умолчанию
			var twin := part
			if part.ends_with("_l"):
				twin = part.trim_suffix("_l") + "_r"
			elif part.ends_with("_r"):
				twin = part.trim_suffix("_r") + "_l"
			var ordd: Dictionary = ase.get("_order", {})
			if ordd.is_empty():
				ordd = DEPTH_ORDER
			ps.order = int(ordd.get(part, ordd.get(part.trim_suffix("_l").trim_suffix("_r"), 0)))
			ps.order_mirror = int(ordd.get(twin, ps.order))
			if ase.has(part):
				ps.anims = ase[part]
				ps.rig = model
				var idle: Dictionary = ps.anims.get("idle", {})
				for k: String in idle:
					if not (idle[k] as Array).is_empty():
						ps.sides[k] = idle[k][0][0]
			ba.add_child(ps)
			continue
		var mi := MeshInstance3D.new()
		mi.name = "HeroVox"
		mi.set_meta("hero_vox", true)
		if g != null:
			mi.mesh = g.mesh(cols, mat, 0.0 if d.minimal else d.shade, false, false, true)
		if mi.mesh == null:
			mi.free()
			continue
		ba.add_child(mi)
	_tuck(sk, d)

# крупный кубик: соседние части ложатся грань в грань и мерцают, поэтому внутренняя из пары на волос тоньше
const TUCK := {"spine": 0.98, "thigh": 0.97, "forearm": 0.98}
static func _tuck(sk: Skeleton3D, d: HeroLookDef) -> void:
	if d.figure <= 0 or d.voxel <= HeroAnime.BIG_CUBE:
		return
	for ba in sk.get_children():
		if ba is BoneAttachment3D:
			var k: float = TUCK.get(String((ba as BoneAttachment3D).bone_name).trim_suffix(".L").trim_suffix(".R"), 1.0)
			for ch in ba.get_children():
				if k != 1.0 and ch is MeshInstance3D and ch.has_meta("hero_vox"):
					(ch as MeshInstance3D).scale = Vector3(k, 1.0, k)

# чёлка не пачкает лицо тенью: сама голова тени не даёт, вместо неё на землю падает тень простого шара, спрятанного внутри
static func _head_shadow(mi: MeshInstance3D, d: HeroLookDef) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hs := d.head_size
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 12
	ball.rings = 6
	var sh := MeshInstance3D.new()
	sh.mesh = ball
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	sh.scale = Vector3(hs.x * 1.1, hs.y * 1.05, hs.z * 0.8)
	sh.position = Vector3(0, hs.y * 0.55, -hs.z * 0.12)
	mi.add_child(sh)

# герой, у которого есть свои части: на каждой кости — своя часть или встроенная, поверх — убор и вещи за спиной
static func _apply_own(sk: Skeleton3D, d: HeroLookDef, mat: Material, cols: Array, mine: Dictionary, gear := {}) -> void:
	var own: Dictionary = mine["own"]
	var over: Dictionary = mine["over"]
	var look := HeroParts.fitted(d)
	var shade := 0.0 if look.minimal else look.shade
	if (mine["slots"] as Dictionary).has("back"):   # своя вещь за спиной вместо встроенных
		look.backpack = false
		look.cape = false
	var done := {}
	for ba in sk.get_children():
		if not (ba is BoneAttachment3D):
			continue
		var bn := String((ba as BoneAttachment3D).bone_name)
		if done.has(bn):
			continue
		done[bn] = true
		var p := HeroParts.norm(bn)
		var ms: Array[ArrayMesh] = []
		var bare := _wear(sk, ba, bn, gear)   # часть тела уже поставлена (или спрятана) вместе с вещью
		var what := 3   # что рисовать встроенное: 1 — сама часть, 2 — волосы, рюкзак и плащ
		if bare:
			what = 0
		if own.has(p) and not bare:
			ms.append(HeroParts.mesh(own[p], cols, mat, d.own_shade))
			what &= ~1
		if p == "head" and own.has("hair") and not bare:
			ms.append(HeroParts.mesh(own["hair"], cols, mat, d.own_shade))
			what &= ~2
		for q: Array in over.get(p, []):
			ms.append(HeroParts.mesh(q, cols, mat, d.own_shade))
		if what != 0:
			_lattice = true
			var g := _part(sk, bn, look, what)
			_lattice = false
			if g != null and not g.fill.is_empty():
				ms.append(g.mesh(cols, mat, shade, false, false, true))
		for m in ms:
			if m == null:
				continue
			var mi := MeshInstance3D.new()
			mi.name = "HeroVox"
			mi.set_meta("hero_vox", true)
			mi.mesh = m
			ba.add_child(mi)

# надетое на этой кости (WornVox.build). true — и сама часть тела уже поставлена: примята шапкой или спрятана в обувь
static func _wear(sk: Skeleton3D, ba: Node, bn: String, gear: Dictionary) -> bool:
	if gear.is_empty():
		return false
	var ms: Array = gear["add"].get(bn, [])
	var swap: bool = gear["swap"].has(bn)
	if swap:
		ms = (gear["swap"][bn] as Array) + ms
	for m: ArrayMesh in ms:
		var mi := MeshInstance3D.new()
		mi.name = "HeroVox"
		mi.set_meta("hero_vox", true)
		mi.mesh = m
		ba.add_child(mi)
	if bn == "hips":
		for q: Array in gear["flaps"]:
			var f := WornFlap.new()
			f.name = "HeroVox"
			f.set_meta("hero_vox", true)
			f.setup(sk, q[0], q[1], q[3])
			f.position.y = q[2]
			ba.add_child(f)
	return swap

## пропорции скелета (HeroLookDef «Скелет»): длины костей от исходных (запоминаются в meta, чтобы не копилось)
## кто ближе по умолчанию (без hero.aseprite): живот → бёдра → грудь → голова → руки
const DEPTH_ORDER := {"hips": 0, "thigh": 1, "shin": 1, "foot": 2, "spine": 3, "chest": 4, "head": 6,
	"upper_arm": 5, "forearm": 6, "hand": 7}

static func skeleton(sk: Skeleton3D, d: HeroLookDef) -> void:
	if not sk.has_meta("rest0"):
		var r0 := {}
		for i in sk.get_bone_count():
			r0[sk.get_bone_name(i)] = sk.get_bone_rest(i)
		sk.set_meta("rest0", r0)
	var r: Dictionary = sk.get_meta("rest0")
	var leg := d.leg_length if d != null else 1.0
	var arm := d.arm_length if d != null else 1.0
	var tor := d.torso_length if d != null else 1.0
	var neck := d.neck_length if d != null else 1.0
	var sh := d.shoulder_width if d != null else 1.0
	var hip := d.hip_width if d != null else 1.0
	var grow := 0.0   # насколько ноги стали длиннее — на столько выше таз
	for i in sk.get_bone_count():
		var nm := sk.get_bone_name(i)
		if not r.has(nm):
			continue
		var t: Transform3D = r[nm]
		var o := t.origin
		var low := nm.to_lower()
		if low.begins_with("shin") or low.begins_with("foot"):
			grow += absf(o.y) * (leg - 1.0) * 0.5   # обе ноги посчитаются — пополам
			o.y *= leg
		elif low.begins_with("thigh"):
			o.x *= hip
		elif low.begins_with("forearm") or low.begins_with("hand"):
			o.y *= arm
		elif low.begins_with("upper_arm"):
			o.x *= sh
			o.y *= tor
		elif low == "spine" or low == "chest":
			o.y *= tor
		elif low == "head" or low == "neck":
			o.y *= neck
		sk.set_bone_rest(i, Transform3D(t.basis, o))
	var hi := sk.find_bone("hips")
	if hi >= 0 and r.has("hips"):
		var t0: Transform3D = r["hips"]
		sk.set_bone_rest(hi, Transform3D(t0.basis, t0.origin + Vector3(0, grow, 0)))
	sk.reset_bone_poses()

static func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for ch in n.get_children():
		var s := _find_skel(ch)
		if s != null:
			return s
	return null

# what: 1 — сама часть, 2 — то, что на ней (волосы, рюкзак, плащ), 3 — всё
static func _part(sk: Skeleton3D, bn: String, d: HeroLookDef, what := 3) -> VoxGrid:
	if d.figure > 0:
		return HeroAnime.part(sk, bn, d, what)
	var v := d.voxel
	var mn := d.minimal
	var bs := 4 if mn else d.body_sides
	var bb := 0 if mn else d.body_bevel
	var ls := 4 if mn else d.limb_sides
	var lb := 0 if mn else d.limb_bevel
	var spine := _bone_y(sk, "spine")
	var chest := _bone_y(sk, "chest")
	var head := _bone_y(sk, "head")
	if not what & 1 and not bn in ["hips", "chest", "head"]:
		return null
	match bn:
		"hips":
			var g := _grid(d, maxf(d.hips_width, 0.5), 0.3, 0.9)
			if what & 1:
				shape(g, Vector3(0, -0.02, 0), Vector3(d.hips_width, 0.18, d.torso_depth * 0.95), PANTS, bs, bb)
			if d.skirt and what & 1:
				var sl := d.skirt_length
				var n := maxi(1, int(sl / v))
				for i in n + 1:
					var t := float(i) / float(n)
					var w := d.hips_width + 0.04 + t * sl * 0.3
					shape(g, Vector3(0, 0.04 - t * sl, 0), Vector3(w, v, d.torso_depth + 0.04 + t * sl * 0.25), TRIM, bs, 0)
			if d.cape and what & 2:
				var cl := d.cape_length
				box(g, Vector3(0, -cl * 0.5 + 0.1, -d.torso_depth * 0.5 - v), Vector3(d.torso_width * 1.05, cl, v), TRIM)
			return g
		"spine":
			var h := chest.y - spine.y + 0.02
			var g := _grid(d, 0.4, h + 0.1, 0.1)
			shape(g, Vector3(0, h * 0.5, 0), Vector3(d.torso_width * 0.85, h, d.torso_depth * 0.95), SHIRT, bs, 0)
			if d.belt:
				shape(g, Vector3(0, 0.0, 0), Vector3(d.torso_width * 0.88 + v * 2.0, 0.06, d.torso_depth + v * 2.0), BELT, bs, 0)
			return g
		"chest":
			var h := head.y - chest.y
			var g := _grid(d, 0.45, h + (0.6 if d.backpack else 0.15), 0.05)
			if what & 1:
				shape(g, Vector3(0, h * 0.5, 0), Vector3(d.torso_width, h, d.torso_depth), SHIRT, bs, bb)
			if d.backpack and what & 2:
				# рюкзак на спине (спина — к -z), сверху скатка, если bedroll
				var ps := d.backpack_size
				var pc := Vector3(0, h * 0.5 + d.backpack_height, -d.torso_depth * 0.5 - ps.z * 0.5 + v)
				box(g, pc, ps, PACK)
				if not d.minimal:
					box(g, pc + Vector3(0, ps.y * 0.3, -ps.z * 0.5 - v * 0.5), Vector3(ps.x * 0.8, ps.y * 0.4, v), TRIM)   # клапан
				if d.bedroll:
					var rr := maxf(ps.z * 0.45, v)
					shape(g, pc + Vector3(0, ps.y * 0.5 + rr, 0), Vector3(ps.x * 1.25, rr * 2.0, rr * 2.0), ROLL, 4 if d.minimal else 8, 0)
			if d.collar and what & 1:
				shape(g, Vector3(0, h, 0), Vector3(d.head_size.x * 0.75, v * 2.0, d.torso_depth + v * 2.0), TRIM, bs, 0)
			return g
		"head":
			var hs := d.head_size
			var t := float(d.hair_thick) * v
			var g := _grid(d, maxf(hs.x, hs.z) * 0.5 + t + 0.25, hs.y + t + 0.3, maxf(d.hair_length, 0.0) + 0.2)
			if not what & 1:
				_hair(g, d, hs, t)
				return g
			shape(g, Vector3(0, hs.y * 0.5, 0), hs, SKIN, 4 if mn else d.head_sides, 0 if mn else d.head_bevel)
			if mn:
				if what & 2:
					_hair(g, d, hs, t)
				return g
			var ey := hs.y * (0.2 + 0.6 * d.eye_height)
			for sx in [-1.0, 1.0]:
				for i in d.eye_w:
					for j in d.eye_h:
						face(g, sx * (d.eye_gap + float(i) * v), ey + (float(j) - float(d.eye_h - 1) * 0.5) * v, EYES)
				if d.eye_white:
					for j in d.eye_h:
						face(g, sx * (d.eye_gap - v), ey + (float(j) - float(d.eye_h - 1) * 0.5) * v, WHITE)
				if d.blush:
					face(g, sx * (d.eye_gap + v * float(d.eye_w)), ey - v * (float(d.eye_h) * 0.5 + 1.0), BLUSH)
			if d.mouth:
				for i in d.mouth_w:
					face(g, (float(i) - float(d.mouth_w - 1) * 0.5) * v, hs.y * 0.18, MOUTH)
			if what & 2:
				_hair(g, d, hs, t)
			return g
		"upper_arm.L", "upper_arm.R":
			var l := absf(_bone_y(sk, "upper_arm" + bn.substr(9)).y - _bone_y(sk, "forearm" + bn.substr(9)).y)
			var g := _grid(d, 0.2, 0.1, l + 0.1)
			shape(g, Vector3(0, -l * 0.5 + 0.02, 0), Vector3(d.arm_thick, l + 0.04, d.arm_thick), SHIRT if d.sleeves != 2 else SKIN, ls, lb)
			return g
		"forearm.L", "forearm.R":
			var l := absf(_bone_y(sk, "forearm" + bn.substr(7)).y - _bone_y(sk, "hand" + bn.substr(7)).y)
			var g := _grid(d, 0.2, 0.1, l + 0.1)
			shape(g, Vector3(0, -l * 0.5, 0), Vector3(d.arm_thick * 0.92, l, d.arm_thick * 0.92), SHIRT if d.sleeves == 1 else SKIN, ls, lb)
			return g
		"hand.L", "hand.R":
			var g := _grid(d, 0.15, 0.05, d.hand_size + 0.1)
			shape(g, Vector3(0, -d.hand_size * 0.5, 0), Vector3.ONE * d.hand_size, GLOVE if d.gloves else SKIN, ls, 0 if mn else maxi(lb, 1))
			return g
		"thigh.L", "thigh.R":
			var l := absf(_bone_y(sk, "thigh" + bn.substr(5)).y - _bone_y(sk, "shin" + bn.substr(5)).y)
			var g := _grid(d, 0.2, 0.1, l + 0.1)
			shape(g, Vector3(0, -l * 0.5 + 0.03, 0), Vector3(d.leg_thick, l + 0.06, d.leg_thick * 1.05), PANTS, ls, lb)
			return g
		"shin.L", "shin.R":
			var l := absf(_bone_y(sk, "shin" + bn.substr(4)).y - _bone_y(sk, "foot" + bn.substr(4)).y)
			var g := _grid(d, 0.2, 0.1, l + 0.1)
			shape(g, Vector3(0, -l * 0.5, 0), Vector3(d.leg_thick * 0.93, l, d.leg_thick * 0.98), PANTS, ls, lb)
			if d.boot_height > 0.0:
				var bh := minf(d.boot_height, l)
				shape(g, Vector3(0, -l + bh * 0.5, 0), Vector3(d.leg_thick * 0.93 + v * 2.0, bh, d.leg_thick * 0.98 + v * 2.0), BOOTS, ls, 0)
			return g
		"foot.L", "foot.R":
			var fs := d.foot_size
			var g := _grid(d, 0.25, 0.1, 0.2)
			shape(g, Vector3(0, -0.08 + fs.y * 0.5, fs.z * 0.5 - 0.08), fs, BOOTS, 4, 0 if mn else d.foot_bevel)
			return g
	return null

## волосы — оболочка толщиной hair_thick кубиков вокруг головы той же формы: сверху вся, сзади до back_h,
## по бокам до side_h, спереди — чёлка. Потом добавки по причёске (хвост, пучок, косички…)
static func _hair(g: VoxGrid, d: HeroLookDef, hs: Vector3, t: float) -> void:
	if d.hair_style == 0:
		return
	var v := d.voxel
	var top := hs.y
	var back_h := hs.y * (0.55 if d.hair_style == 1 else 1.0)
	var side_h := hs.y * (0.35 if d.hair_style == 1 else 0.8)
	var front_h := v * 2.0 if d.bangs else 0.0
	var cy := hs.y * 0.5
	var zr := hs.z * 0.5 + t
	var keep := func(p: Vector3) -> bool:
		var zt := clampf(p.z / zr * 0.5 + 0.5, 0.0, 1.0)
		var lim := lerpf(back_h, side_h, zt * 2.0) if zt < 0.5 else lerpf(side_h, front_h, (zt - 0.5) * 2.0)
		return top - (p.y + cy) < lim
	var mn := d.minimal
	shape(g, Vector3(0, cy, 0), hs + Vector3.ONE * t * 2.0, HAIR, 4 if mn else d.head_sides, 0 if mn else d.head_bevel, false, keep)
	var hl := d.hair_length
	match d.hair_style:
		3:   # длинные: сзади ниже головы
			if hl > 0.0:
				shape(g, Vector3(0, -hl * 0.5, -hs.z * 0.5 - t * 0.5), Vector3(hs.x + t * 1.5, hl, t * 1.5), HAIR, d.head_sides, 0, false)
		4:   # хвост: от затылка вниз
			box(g, Vector3(0, top * 0.75, -hs.z * 0.5 - t - v), Vector3(v * 3.0, v * 3.0, v * 2.0), HAIR, false)
			if hl > 0.0:
				g.line(Vector3(0, top * 0.7, -hs.z * 0.5 - t - v * 1.5), Vector3(0, top * 0.7 - hl, -hs.z * 0.5 - t - v * 3.0), v * 1.4, v * 0.8, HAIR)
		5:   # пучок на макушке
			g.blob(Vector3(0, top + t + v * 2.0, -hs.z * 0.2), Vector3(v * 2.6, v * 2.2, v * 2.6), HAIR)
		6:   # две косички по бокам
			for sx in [-1.0, 1.0]:
				var p0 := Vector3(sx * (hs.x * 0.5 + t), hs.y * 0.3, -hs.z * 0.1)
				g.line(p0, p0 + Vector3(sx * v, -maxf(hl, 0.1), -v), v * 1.2, v * 0.8, HAIR)
