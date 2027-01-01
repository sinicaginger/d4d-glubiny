@tool
class_name MobModel
extends RefCounted
## 3D-модель врага из кубиков (EnemyDef → «3D-модель»). Собирается из частей (тело, голова, лапы, руки, хвост, крылья),
## у каждой части своя точка поворота — так лапы шагают, крылья машут, капля сплющивается.
## Модель смотрит вдоль +Z, ноги на y = 0. Цвета: 1 — тело, 2 — брюхо/светлое, 3 — акцент (рога, когти, одежда), 4 — глаза.

const SHAPES := ["", "", "blob", "beast", "biped", "bug", "flyer", "ghost", "shroom", "custom"]

## какая форма у врага по его id (для «Авто»)
static func auto_shape(id: String) -> String:
	match id:
		"slime", "bloater", "fire_el": return "blob"
		"rat", "hound": return "beast"
		"spider", "beetle": return "bug"
		"bat", "galewing": return "flyer"
		"ghost", "wraith": return "ghost"
		"shroom": return "shroom"
		"mimic": return ""
	return "biped"

## цвета с картинки: [тело, брюхо, акцент, глаза]
static func colors_from(tex: Texture2D) -> Array:
	var out := [Color(0.5, 0.5, 0.5), Color(0.7, 0.7, 0.7), Color(0.3, 0.3, 0.3), Color(1.0, 0.9, 0.3)]
	if tex == null:
		return out
	var img: Image = tex.get_meta("img") if tex.has_meta("img") else tex.get_image()
	if img == null:
		return out
	if img.is_compressed():
		img.decompress()
	var cnt := {}
	var best_eye := -1.0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var q := Color(snappedf(c.r, 0.1), snappedf(c.g, 0.1), snappedf(c.b, 0.1))
			cnt[q] = int(cnt.get(q, 0)) + 1
			var e := c.s * c.v + c.v * 0.3
			if c.v > 0.75 and c.s > 0.35 and e > best_eye:
				best_eye = e
				out[3] = c
	var keys := cnt.keys()
	keys.sort_custom(func(a: Color, b: Color) -> bool: return int(cnt[a]) > int(cnt[b]))
	var main_c: Color = out[0]
	for k: Color in keys:
		if k.get_luminance() > 0.12:
			main_c = k
			break
	out[0] = main_c
	out[1] = main_c.lightened(0.25)
	for k: Color in keys:
		var d := Vector3(k.r - main_c.r, k.g - main_c.g, k.b - main_c.b).length()
		if d > 0.25 and k.get_luminance() > 0.05:
			out[2] = k
			break
	return out

static func _part(vg: VoxGrid, cols: Array, mat: Material, name: String, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	if not minimal and (AnimeMob.record != null or AnimeBody.conf().mobs):
		var half := float(vg.w) * -0.5 * vg.s
		mi.mesh = AnimeMob.mesh(vg.g, vg.w, vg.h, vg.s, Vector3(half, -vg.below, half), cols, mat)
	if mi.mesh == null:
		mi.mesh = _jelly(vg, cols, mat, _paint, _paint_h) if smooth else vg.mesh(cols, mat, 0.0 if minimal else (0.03 if flat else 0.1), false, false, true)
	mi.position = at
	return mi

static func _grid(half: float, height: float, below: float, v: float) -> VoxGrid:
	var g := VoxGrid.new()
	g.setup(half, height, below, v)
	g.boxy = minimal
	return g

## собрать модель высотой H (м). d — EnemyDef (размеры, число лап, рога…), cols — [_, тело, брюхо, акцент, глаза]
## minimal — простой вид: части-коробки вместо шаров, без глаз, ровный цвет (game_config → mob_minimal)
static var minimal := false
static var flat := false        # EnemyDef.model_flat_face — на время сборки
static var _paint_h := 1.0      # рост модели, м
static var _paint: Array = []  # гладкому: [часть, зеркало?] — глаза, румянец и блики ложатся на готовую форму
static var smooth := false      # EnemyDef.model_smooth — на время сборки

static func build(shape: String, H: float, d: EnemyDef, cols: Array, mat: Material, simple := false) -> Node3D:
	if not simple and GoblinRig.has(d):
		return GoblinRig.make(d.id, d.model_height)       # аниме-гоблин на скелете
	if not simple and AnimeBeast.mob_on(d):
		return AnimeBeast.mob(d, H, cols)       # расписанная фигура вместо кубиков
	minimal = simple
	_paint_h = H
	flat = not simple and d != null and d.model_flat_face
	smooth = not simple and d != null and d.model_smooth
	if simple:
		cols = cols.duplicate()
		cols[4] = cols[1]   # глаза — цветом тела (их не видно)
	var root := Node3D.new()
	root.name = "Mob3D"
	var v := H / float(maxi(6, d.model_voxels if d != null else 14))
	var bulk := d.model_bulk if d != null else 1.0
	var head_k := d.model_head if d != null else 1.0
	var leg_k := d.model_legs_len if d != null else 1.0
	var horns := d.model_horns if d != null else 0
	var tail := d.model_tail if d != null else false
	var legs_n := d.model_legs if d != null else 0
	root.set_meta("shape", shape)
	if d != null and d.model_hop and shape == "custom":
		root.set_meta("hop", true)
	match shape:
		"custom":
			_custom(root, H, v, d, cols, mat)
		"blob":
			var g := _grid(H * 0.65 * bulk, H * 1.1, 0.0, v)
			g.blob(Vector3(0, H * 0.45, 0), Vector3(H * 0.55 * bulk, H * 0.45, H * 0.55 * bulk), 1)
			g.blob(Vector3(0, H * 0.25, H * 0.12), Vector3(H * 0.4 * bulk, H * 0.25, H * 0.42 * bulk), 2, true)
			for sx in [-1.0, 1.0]:
				g.put(Vector3(sx * H * 0.18, H * 0.55, H * 0.5 * bulk), 4)
				g.put(Vector3(sx * H * 0.18, H * 0.55 + v, H * 0.5 * bulk), 4)
			if horns > 0:
				for sx in [-1.0, 1.0]:
					g.line(Vector3(sx * H * 0.25, H * 0.8, 0), Vector3(sx * H * 0.35, H * 1.05, -H * 0.05), v * 0.6, v * 0.4, 3)
			root.add_child(_part(g, cols, mat, "Body", Vector3.ZERO))
		"shroom":
			var g := _grid(H * 0.6 * bulk, H * 1.1, 0.0, v)
			g.line(Vector3(0, 0, 0), Vector3(0, H * 0.55, 0), H * 0.2 * bulk, H * 0.17 * bulk, 2)
			var cap := Vector3(H * 0.55 * bulk, H * 0.35, H * 0.55 * bulk)
			var cc := Vector3(0, H * 0.6, 0)
			var lo := g.cell(cc - cap)
			var hi := g.cell(cc + cap)
			for iy in range(lo.y, hi.y + 1):
				for iz in range(lo.z, hi.z + 1):
					for ix in range(lo.x, hi.x + 1):
						var p := g.pos(ix, iy, iz) - cc
						if p.y >= 0.0 and (p / cap).length() <= 1.0:
							g.vset(ix, iy, iz, 3 if absi(hash(Vector3i(ix >> 1, iy, iz >> 1))) % 7 == 0 else 1)
			for sx in [-1.0, 1.0]:
				g.put(Vector3(sx * H * 0.08, H * 0.38, H * 0.2 * bulk), 4)
			root.add_child(_part(g, cols, mat, "Body", Vector3.ZERO))
		"ghost":
			var g := _grid(H * 0.5 * bulk, H * 1.1, 0.0, v)
			for i in 8:
				var t := float(i) / 7.0
				var r := lerpf(H * 0.32 * bulk, H * 0.12 * bulk, t)
				g.blob(Vector3(sin(t * 4.0) * H * 0.05, H * (0.75 - t * 0.6), -t * H * 0.25), Vector3(r, H * 0.12, r), 1)
			g.blob(Vector3(0, H * 0.78, 0), Vector3(H * 0.26 * head_k, H * 0.24 * head_k, H * 0.26 * head_k), 1)
			for sx in [-1.0, 1.0]:
				g.put(Vector3(sx * H * 0.09, H * 0.8, H * 0.24 * head_k), 4)
			var body := _part(g, cols, mat, "Body", Vector3.ZERO)
			root.add_child(body)
			for sx in [-1.0, 1.0]:
				var a := _grid(H * 0.3, H * 0.4, H * 0.4, v)
				a.line(Vector3.ZERO, Vector3(sx * H * 0.12, -H * 0.3, H * 0.15), v * 0.8, v * 0.6, 1)
				var am := _part(a, cols, mat, "ArmL" if sx < 0 else "ArmR", Vector3(sx * H * 0.25, H * 0.62, 0))
				root.add_child(am)
		"flyer":
			var g := _grid(H * 0.4, H * 0.8, H * 0.2, v)
			g.blob(Vector3(0, H * 0.35, 0), Vector3(H * 0.2 * bulk, H * 0.25, H * 0.22 * bulk), 1)
			g.blob(Vector3(0, H * 0.6, H * 0.05), Vector3(H * 0.17 * head_k, H * 0.15 * head_k, H * 0.17 * head_k), 1)
			for sx in [-1.0, 1.0]:
				g.line(Vector3(sx * H * 0.08, H * 0.7, 0), Vector3(sx * H * 0.15, H * 0.9, -H * 0.02), v * 0.6, v * 0.4, 1)
				g.put(Vector3(sx * H * 0.07, H * 0.62, H * 0.2 * head_k), 4)
			root.add_child(_part(g, cols, mat, "Body", Vector3.ZERO))
			for sx in [-1.0, 1.0]:
				var w := _grid(H * 0.8, H * 0.3, H * 0.3, v)
				for i in 5:
					var t := float(i) / 4.0
					w.line(Vector3(sx * t * H * 0.7, sin(t * PI) * H * 0.12, 0), Vector3(sx * t * H * 0.6, -H * 0.2 * (1.0 - t * 0.5), -H * 0.05), v * 0.5, v * 0.5, 3 if i % 2 == 0 else 1)
				root.add_child(_part(w, cols, mat, "WingL" if sx < 0 else "WingR", Vector3(sx * H * 0.12, H * 0.42, 0)))
		"bug":
			var g := _grid(H * 0.9 * bulk, H * 0.9, 0.0, v)
			var y := H * 0.4 * leg_k
			g.blob(Vector3(0, y + H * 0.1, -H * 0.35 * bulk), Vector3(H * 0.45 * bulk, H * 0.3, H * 0.5 * bulk), 1)
			g.blob(Vector3(0, y, H * 0.25), Vector3(H * 0.25 * head_k, H * 0.2 * head_k, H * 0.25 * head_k), 1)
			g.blob(Vector3(0, y - H * 0.05, -H * 0.3 * bulk), Vector3(H * 0.3 * bulk, H * 0.15, H * 0.35 * bulk), 2, true)
			for sx in [-1.0, 1.0]:
				g.put(Vector3(sx * H * 0.09, y + H * 0.07, H * 0.47), 4)
				g.put(Vector3(sx * H * 0.17, y + H * 0.1, H * 0.42), 4)
				g.line(Vector3(sx * H * 0.08, y - H * 0.1, H * 0.45), Vector3(sx * H * 0.05, y - H * 0.25, H * 0.6), v * 0.5, v * 0.4, 3)
			root.add_child(_part(g, cols, mat, "Body", Vector3.ZERO))
			var n := legs_n if legs_n > 0 else 8
			for i in n:
				var side := -1.0 if i % 2 == 0 else 1.0
				var k := float(i / 2) / maxf(1.0, float(n / 2 - 1))
				var z0 := lerpf(H * 0.2, -H * 0.3, k)
				var lg := _grid(H * 0.9, H * 0.6, y + v, v)
				var knee := Vector3(side * H * 0.45, H * 0.25, z0 * 0.3)
				lg.line(Vector3.ZERO, knee, v * 0.6, v * 0.5, 3)
				lg.line(knee, Vector3(side * H * 0.75, -y, z0 * 0.6), v * 0.5, v * 0.4, 3)
				root.add_child(_part(lg, cols, mat, "Leg%d" % i, Vector3(side * H * 0.2, y, z0)))
		"beast":
			var g := _grid(H * 0.9, H * 1.3, 0.0, v)
			var legh := H * 0.4 * leg_k
			var bz := H * 0.55 * bulk
			g.blob(Vector3(0, legh + H * 0.18, 0), Vector3(H * 0.28 * bulk, H * 0.25, bz), 1)
			g.blob(Vector3(0, legh + H * 0.08, 0), Vector3(H * 0.22 * bulk, H * 0.15, bz * 0.8), 2, true)
			var hc := Vector3(0, legh + H * 0.35, bz + H * 0.12)
			g.blob(hc, Vector3(H * 0.2, H * 0.19, H * 0.24) * head_k, 1)
			g.blob(hc + Vector3(0, -H * 0.06, H * 0.2 * head_k), Vector3(H * 0.11, H * 0.09, H * 0.12) * head_k, 2)
			for sx in [-1.0, 1.0]:
				g.put(hc + Vector3(sx * H * 0.1, H * 0.06, H * 0.2) * head_k, 4)
				if horns == 1:
					g.line(hc + Vector3(sx * H * 0.12, H * 0.12, -H * 0.05), hc + Vector3(sx * H * 0.18, H * 0.3, -H * 0.1), v * 0.7, v * 0.5, 1)
				elif horns == 2:
					g.line(hc + Vector3(sx * H * 0.12, H * 0.14, -H * 0.05), hc + Vector3(sx * H * 0.25, H * 0.3, -H * 0.2), v * 0.6, v * 0.4, 3)
			root.add_child(_part(g, cols, mat, "Body", Vector3.ZERO))
			var n := legs_n if legs_n > 0 else 4
			for i in n:
				var side := -1.0 if i % 2 == 0 else 1.0
				var front := i < 2
				var lg := _grid(H * 0.2, H * 0.2, legh + v, v)
				lg.line(Vector3.ZERO, Vector3(0, -legh, 0), H * 0.08 * bulk, H * 0.06 * bulk, 1)
				lg.put(Vector3(0, -legh + v * 0.5, H * 0.04), 3)
				root.add_child(_part(lg, cols, mat, "Leg%d" % i, Vector3(side * H * 0.16 * bulk, legh + v, (bz * 0.65) if front else (-bz * 0.65))))
			if tail:
				var tg := _grid(H * 0.6, H * 0.5, H * 0.5, v)
				tg.line(Vector3.ZERO, Vector3(0, H * 0.15, -H * 0.55), v * 0.7, v * 0.4, 1)
				root.add_child(_part(tg, cols, mat, "Tail", Vector3(0, legh + H * 0.22, -bz)))
		_:   # biped — человечек
			var legh := H * 0.4 * leg_k
			var tw := H * 0.15 * bulk
			var g := _grid(H * 0.6, H * 1.3, 0.0, v)
			var ty := legh
			# туловище и голова
			for iy in range(int(ty / v), int((ty + H * 0.33) / v) + 1):
				var y := float(iy) * v + v * 0.5
				g.blob(Vector3(0, y, 0), Vector3(tw, v * 0.6, tw * 0.7), 1)
			g.blob(Vector3(0, ty + H * 0.06, 0), Vector3(tw * 1.02, H * 0.06, tw * 0.62), 3, true)   # пояс
			var hs := H * 0.12 * head_k
			var hc := Vector3(0, ty + H * 0.36 + hs, 0)
			for iy in range(int((hc.y - hs) / v), int((hc.y + hs) / v) + 1):
				for iz in range(-int(hs / v), int(hs / v) + 1):
					for ix in range(-int(hs / v), int(hs / v) + 1):
						g.put(Vector3(float(ix) * v, float(iy) * v + v * 0.5, float(iz) * v), 1)
			for sx in [-1.0, 1.0]:
				g.put(hc + Vector3(sx * hs * 0.45, hs * 0.1, hs + v * 0.3), 4)
				if horns == 1:
					g.put(hc + Vector3(sx * hs * 1.1, hs * 0.9, 0), 1)
					g.put(hc + Vector3(sx * hs * 1.1, hs * 0.9 + v, 0), 1)
				elif horns == 2:
					g.line(hc + Vector3(sx * hs * 0.8, hs * 0.8, 0), hc + Vector3(sx * hs * 1.5, hs * 1.8, -hs * 0.4), v * 0.6, v * 0.4, 3)
			root.add_child(_part(g, cols, mat, "Body", Vector3.ZERO))
			for sx in [-1.0, 1.0]:
				var lg := _grid(H * 0.15, H * 0.1, legh + v, v)
				lg.line(Vector3(0, -v * 0.5, 0), Vector3(0, -legh + v * 0.5, 0), tw * 0.42, tw * 0.38, 2)
				lg.put(Vector3(0, -legh + v * 0.5, v), 3)
				root.add_child(_part(lg, cols, mat, "LegL" if sx < 0 else "LegR", Vector3(sx * tw * 0.5, legh, 0)))
				var ar := _grid(H * 0.15, H * 0.1, H * 0.35, v)
				ar.line(Vector3(0, -v * 0.5, 0), Vector3(0, -H * 0.28, 0), tw * 0.32, tw * 0.3, 1)
				ar.put(Vector3(0, -H * 0.28, 0), 2)
				root.add_child(_part(ar, cols, mat, "ArmL" if sx < 0 else "ArmR", Vector3(sx * (tw + v * 0.9), ty + H * 0.3, 0)))
			if tail:
				var tg := _grid(H * 0.6, H * 0.5, H * 0.5, v)
				tg.line(Vector3.ZERO, Vector3(0, -H * 0.1, -H * 0.45), v * 0.6, v * 0.4, 1)
				root.add_child(_part(tg, cols, mat, "Tail", Vector3(0, ty + H * 0.05, -tw * 0.6)))
	_add_whole(root, mat)
	return root

## все части одной сеткой (в покое) — для дальних врагов: один вызов отрисовки вместо 5–10 (см. game_config mob_lod)
static func _add_whole(root: Node3D, mat: Material) -> void:
	var mis: Array = []
	for ch in root.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
			mis.append(ch)
	if mis.size() < 2:
		return
	# из чего собраны части, помнят они сами (CharInk.keep): спрашивать сетку у видеокарты — рывок кадра
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for mi: MeshInstance3D in mis:
		var from: Array = mi.mesh.get_meta("ink_from")
		var at := v.size()
		v.append_array(mi.transform * (from[0] as PackedVector3Array))   # части не повёрнуты, только сдвинуты: направления те же
		n.append_array(from[1])
		c.append_array(from[3])
		for i: int in from[2]:
			ix.append(at + i)
	var w := MeshInstance3D.new()
	w.name = "Whole"
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = ix
	var one := ArrayMesh.new()
	one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	CharInk.keep(one, arr)
	w.mesh = one
	if w.mesh != null and w.mesh.get_surface_count() > 0:
		w.mesh.surface_set_material(0, mat)
	w.visible = false
	root.add_child(w)

## свой монстр из частей MobPartDef. Тело и неподвижные — одна сетка; остальные — свои узлы с точкой поворота
static func _custom(root: Node3D, H: float, v: float, d: EnemyDef, cols: Array, mat: Material) -> void:
	cols = cols.duplicate()   # сюда добавятся свои цвета частей (own_color)
	var list: Array = []   # [часть, зеркало?]
	if d != null:
		for p: MobPartDef in d.model_parts:
			if p == null:
				continue
			list.append([p, false])
			if p.mirror:
				list.append([p, true])
	var body: Array = []
	var parts: Array = []
	var nleg := 0
	for it: Array in list:
		var p: MobPartDef = it[0]
		var mx := -1.0 if bool(it[1]) else 1.0
		if p.role <= 1:
			body.append(it)
			continue
		var j := _joint(p) * Vector3(mx, 1, 1) * H
		var g := _part_grid(p, mx, H, v, j, cols)
		var nm := "%s%d" % [["", "", "Head", "Leg", "Arm", "Wing", "Tail"][p.role], parts.size()]
		var mi := _part(g, cols, mat, nm, j)
		root.add_child(mi)
		var side := -mx if p.pos.x == 0.0 else signf(p.pos.x * mx)
		var odd := (p.phase >= 0.5) != bool(it[1])
		if p.role == 3:
			nleg += 1
		mi.set_meta("prole", [[0, 0, 5, 1, 2, 4, 3][p.role], odd, side * p.swing])   # на узле: копии модели берут свои узлы
		parts.append(mi)
	if smooth or flat:
		_paint = body.filter(func(it: Array) -> bool: return _is_paint(it[0]))
		body = body.filter(func(it: Array) -> bool: return not _is_paint(it[0]))
	if not body.is_empty():
		var gb := _part_grid_many(body, H, v, cols)
		if flat and not smooth:
			_paint_cubes(gb, _paint, H, cols)
		root.add_child(_part(gb, cols, mat, "Body", Vector3.ZERO))
	_paint = []

# мордочка краской по кубикам: пятна ложатся на переднюю сторону, форма не меняется
static func _paint_cubes(g: VoxGrid, paint: Array, H: float, cols: Array) -> void:
	var skin: Array[Vector3i] = []         # кубики, которые видно
	for q in g.fill:
		var c := Vector3i(q % g.w, q / (g.w * g.w), (q / g.w) % g.w)
		for o: Vector3i in [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
			if g.vget(c.x + o.x, c.y + o.y, c.z + o.z) == 0:
				skin.append(c)
				break
	var mid := -1
	for it: Array in paint:
		var p: MobPartDef = it[0]
		var m := Vector3(-1.0 if it[1] else 1.0, 1, 1) * H
		var ci := p.color + 1
		if p.own_color.a > 0.0:
			ci = cols.find(p.own_color)
			if ci < 0:
				ci = cols.size()
				cols.append(p.own_color)
		elif p.color == 1 and p.kind != 2:      # светлый низ: между ним и телом — полоса среднего цвета
			if mid < 0:
				mid = cols.size()
				cols.append((cols[1] as Color).lerp(cols[2], 0.5))
			for c in skin:
				var r := ((g.pos(c.x, c.y, c.z) - p.pos * m) / (p.size * H * 0.5)).length()
				if r < 1.25:
					g.vset(c.x, c.y, c.z, 2 if r < 1.0 else mid)
			continue
		var dots: Array = [[p.pos * m, Vector2(p.size.x, p.size.y) * H * 0.5]]
		if p.kind == 2:
			dots.clear()
			for k in 7:
				dots.append([p.pos.lerp(p.to, float(k) / 6.0) * m, Vector2.ONE * lerpf(p.thick, p.thick_end, float(k) / 6.0) * H * 0.5])
		for dot: Array in dots:
			var at: Vector3 = dot[0]
			var r: Vector2 = dot[1]
			var one := Vector3i(-1, -1, -1)      # мельче кубика — красим один, ближайший
			var near := INF
			for c in skin:
				var q := g.pos(c.x, c.y, c.z)
				if q.z * at.z <= 0.0:
					continue
				var d := Vector2(q.x - at.x, q.y - at.y)
				if (d / r).length_squared() <= 1.0 and minf(r.x, r.y) > g.s * 0.75:
					g.vset(c.x, c.y, c.z, ci)
				var far := d.length() + absf(q.z - at.z) * 0.1
				if far < near:
					near = far
					one = c
			if one.x >= 0 and minf(r.x, r.y) <= g.s * 0.75:
				g.vset(one.x, one.y, one.z, ci)

static func _is_paint(p: MobPartDef) -> bool:
	return p.role == 1 and (p.color != 0 or p.own_color.a > 0.0)

## точка поворота части (в долях роста), как описано в MobPartDef.own_joint
static func _joint(p: MobPartDef) -> Vector3:
	if p.own_joint:
		return p.joint
	if p.kind == 2:
		return p.pos
	var h := p.size * 0.5
	match p.role:
		2: return p.pos - Vector3(0, h.y, 0)                                            # голова — низ
		5: return p.pos - Vector3(signf(p.pos.x) * h.x, 0, 0)                            # крыло — край к телу
		6: return p.pos - Vector3(0, 0, signf(p.pos.z) * h.z)                            # хвост — край к телу
	return p.pos + Vector3(0, h.y, 0)                                                   # нога, рука — верх

## границы части (м) относительно точки o
static func _ext(p: MobPartDef, mx: float, H: float, o: Vector3) -> AABB:
	var m := Vector3(mx, 1, 1)
	if p.kind == 2:
		var a := p.pos * m * H - o
		var b := p.to * m * H - o
		var r := maxf(p.thick, p.thick_end) * H
		return AABB(a.min(b) - Vector3.ONE * r, (a - b).abs() + Vector3.ONE * r * 2.0)
	var c := p.pos * m * H - o
	var s := p.size * H
	return AABB(c - s * 0.5, s)

static func _draw(g: VoxGrid, p: MobPartDef, mx: float, H: float, o: Vector3, cols: Array) -> void:
	var m := Vector3(mx, 1, 1)
	var ci := p.color + 1
	if p.own_color.a > 0.0:
		ci = cols.find(p.own_color)
		if ci < 0:
			ci = cols.size()
			cols.append(p.own_color)
	match p.kind:
		0:
			var c := p.pos * m * H - o
			var hs := p.size * H * 0.5
			var a := g.cell(c - hs + Vector3.ONE * g.s * 0.5)
			var b := g.cell(c + hs - Vector3.ONE * g.s * 0.5)
			for iy in range(a.y, b.y + 1):
				for iz in range(a.z, b.z + 1):
					for ix in range(a.x, b.x + 1):
						g.vset(ix, iy, iz, ci)
		1:
			g.blob(p.pos * m * H - o, p.size * H * 0.5, ci, true)
		2:
			g.line(p.pos * m * H - o, p.to * m * H - o, p.thick * H * 0.5, p.thick_end * H * 0.5, ci, true)

static func _grid_for(bb: AABB, v: float) -> VoxGrid:
	var half := maxf(maxf(absf(bb.position.x), absf(bb.end.x)), maxf(absf(bb.position.z), absf(bb.end.z))) + v * 2.0
	return _grid(half, maxf(bb.end.y, 0.0) + v * 2.0, maxf(-bb.position.y, 0.0) + v * 2.0, v)

static func _part_grid(p: MobPartDef, mx: float, H: float, v: float, o: Vector3, cols: Array) -> VoxGrid:
	var g := _grid_for(_ext(p, mx, H, o), v)
	_draw(g, p, mx, H, o, cols)
	return g

static func _part_grid_many(list: Array, H: float, v: float, cols: Array) -> VoxGrid:
	var bb := AABB()
	for it: Array in list:
		var e := _ext(it[0], -1.0 if bool(it[1]) else 1.0, H, Vector3.ZERO)
		bb = e if bb.size == Vector3.ZERO else bb.merge(e)
	var g := _grid_for(bb, v)
	for it: Array in list:   # по порядку списка: следующая часть закрашивает предыдущую
		_draw(g, it[0], -1.0 if bool(it[1]) else 1.0, H, Vector3.ZERO, cols)
	return g

## заготовки своего монстра — с них удобно начинать (mob_preview → template)
static func template(kind: String) -> Array[MobPartDef]:
	var out: Array[MobPartDef] = []
	var P := func(t: String, k: int, r: int, pos: Vector3, sz: Vector3, col := 0, mir := false) -> MobPartDef:
		var p := MobPartDef.new()
		p.title = t
		p.kind = k
		p.role = r
		p.pos = pos
		p.size = sz
		p.color = col
		p.mirror = mir
		out.append(p)
		return p
	match kind:
		"зверь":
			P.call("туловище", 0, 0, Vector3(0, 0.5, 0), Vector3(0.45, 0.35, 0.9))
			P.call("брюхо", 0, 0, Vector3(0, 0.36, 0), Vector3(0.36, 0.08, 0.7), 1)
			P.call("голова", 0, 2, Vector3(0, 0.72, 0.55), Vector3(0.36, 0.32, 0.36))
			P.call("ухо", 0, 1, Vector3(0.12, 0.92, 0.5), Vector3(0.08, 0.12, 0.06), 2, true)
			P.call("передняя нога", 0, 3, Vector3(0.15, 0.17, 0.3), Vector3(0.12, 0.34, 0.12), 0, true)
			var b: MobPartDef = P.call("задняя нога", 0, 3, Vector3(0.15, 0.17, -0.3), Vector3(0.12, 0.34, 0.12), 0, true)
			b.phase = 0.5
			var t: MobPartDef = P.call("хвост", 2, 6, Vector3(0, 0.6, -0.45), Vector3.ONE * 0.1, 2)
			t.to = Vector3(0, 0.75, -0.8)
		"паук":
			P.call("брюшко", 1, 0, Vector3(0, 0.45, -0.3), Vector3(0.7, 0.5, 0.8))
			P.call("голова", 0, 2, Vector3(0, 0.4, 0.2), Vector3(0.35, 0.25, 0.3))
			for i in 3:
				var l: MobPartDef = P.call("лапа %d" % (i + 1), 2, 3, Vector3(0.15, 0.4, 0.15 - 0.2 * float(i)), Vector3.ONE * 0.1, 2, true)
				l.to = Vector3(0.6, 0.0, 0.3 - 0.35 * float(i))
				l.thick = 0.06
				l.thick_end = 0.04
				l.phase = 0.5 * float(i % 2)
		"летун":
			P.call("тело", 1, 0, Vector3(0, 0.45, 0), Vector3(0.4, 0.45, 0.45))
			P.call("голова", 1, 2, Vector3(0, 0.78, 0.08), Vector3(0.32, 0.3, 0.32))
			P.call("крыло", 0, 5, Vector3(0.5, 0.55, 0), Vector3(0.6, 0.04, 0.35), 2, true)
		_:   # человечек
			P.call("туловище", 0, 0, Vector3(0, 0.6, 0), Vector3(0.36, 0.34, 0.22))
			P.call("пояс", 0, 0, Vector3(0, 0.45, 0), Vector3(0.38, 0.05, 0.24), 2)
			P.call("голова", 0, 2, Vector3(0, 0.88, 0), Vector3(0.24, 0.22, 0.22))
			P.call("рука", 0, 4, Vector3(0.24, 0.62, 0), Vector3(0.1, 0.32, 0.1), 0, true)
			P.call("нога", 0, 3, Vector3(0.09, 0.21, 0), Vector3(0.12, 0.42, 0.12), 1, true)
	return out

## шаг анимации: ph — фаза шагов (растёт со скоростью), spd — скорость, att — 0..1 замах/удар, t — время
static func animate(m: Node3D, ph: float, spd: float, att: float, t: float, flying: bool) -> void:
	if m is GoblinRig:
		(m as GoblinRig).step(spd, att, t)
		return
	var shape := String(m.get_meta("shape", ""))
	var mv := clampf(spd / 3.0, 0.0, 1.0)
	var sw := sin(ph) * 0.7 * mv
	if m.has_meta("hop"):
		_hop(m, ph, mv, att, t)
		return
	match shape:
		"raptor":
			_raptor(m, t)
		"blob", "shroom":
			var sq := absf(sin(ph)) * 0.25 * mv + sin(t * 2.0) * 0.03 + att * 0.15
			m.scale = Vector3(1.0 + sq * 0.6, 1.0 - sq, 1.0 + sq * 0.6)
			m.position.y = absf(sin(ph)) * 0.25 * mv
		"ghost":
			m.position.y = sin(t * 2.0) * 0.08
			m.rotation.x = 0.15 * mv - att * 0.3
			for nm in ["ArmL", "ArmR"]:
				var a := m.get_node_or_null(nm) as Node3D
				if a != null:
					a.rotation.x = -att * 1.6 + sin(t * 2.0 + (0.0 if nm == "ArmL" else 1.5)) * 0.2
		"flyer":
			var fl := sin(t * 14.0) * 0.9
			var wl := m.get_node_or_null("WingL") as Node3D
			var wr := m.get_node_or_null("WingR") as Node3D
			if wl != null:
				wl.rotation.z = fl
			if wr != null:
				wr.rotation.z = -fl
			m.position.y = sin(t * 7.0) * 0.06
			m.rotation.x = 0.3 * mv + att * 0.4
		_:
			# роли частей считаются один раз (раньше — разбор имён каждый кадр у каждого моба)
			var parts: Array = m.get_meta("parts", [])
			if parts.is_empty():
				for ch in m.get_children():
					var n := String(ch.name)
					if ch.has_meta("prole"):
						parts.append([ch] + Array(ch.get_meta("prole")))
					elif n.begins_with("Leg"):
						var k := n.trim_prefix("Leg")
						var i := int(k) if k.is_valid_int() else (0 if k == "L" else 1)
						var odd := (i % 2 == 0) != ((i / 2) % 2 == 0)
						parts.append([ch, 1, odd, 1.0 if i % 2 == 0 else -1.0])
					elif n == "ArmL":
						parts.append([ch, 2, false, -1.0])
					elif n == "ArmR":
						parts.append([ch, 2, false, 1.0])
					elif n == "Tail":
						parts.append([ch, 3, false, 0.0])
				m.set_meta("parts", parts)
			var bug := shape == "bug"
			for pr: Array in parts:
				var c: Node3D = pr[0]
				match int(pr[1]):
					1:
						var odd: bool = pr[2]
						if bug:
							c.rotation.y = (sw if odd else -sw) * 0.6
							c.rotation.z = absf(sin(ph + (0.0 if odd else PI))) * 0.2 * mv * float(pr[3])
						else:
							c.rotation.x = sw if odd else -sw
					2:
						c.rotation.x = float(pr[3]) * sw * 0.8 - att * 2.2
					3:
						c.rotation.y = sin(t * 3.0) * 0.4 * (float(pr[3]) if shape == "custom" else 1.0)
					4:   # крыло (свои монстры)
						c.rotation.z = sin(t * 12.0) * 0.8 * float(pr[3])
					5:   # голова
						c.rotation.y = sin(t * 0.9) * 0.2 * float(pr[3])
						c.rotation.x = att * 0.4
			m.position.y = absf(sin(ph)) * 0.05 * mv
			m.rotation.x = -att * 0.25

## хищная птица: крыло гнётся в плече и в кисти. Метка fly = [взмах 0…1, сложены 0…1, нос вниз, крен, когти вперёд 0…1, сидит 0…1]
## (в бою её ставит 12z9h_high_birds.gd), без метки — просто машет на месте
static func _raptor(m: Node3D, t: float) -> void:
	var f: Array = m.get_meta("fly", [0.8, 0.0, -0.25, 0.0, 0.5, 0.0])
	if not m.has_meta("rest"):
		var r := {}
		for ch: Node3D in m.get_children():
			r[String(ch.name)] = ch.position
		m.set_meta("rest", r)
	var rest: Dictionary = m.get_meta("rest")
	if not rest.has("WingL") or not rest.has("TipL"):
		return
	var flap := float(f[0])
	var fold := float(f[1])
	var sit := float(f[5])
	var up := sin(t * 9.0) * 0.8 * flap + (1.0 - flap) * (0.10 + sin(t * 1.3) * 0.04) - sit * 0.15
	var tip := sin(t * 9.0 - 1.0) * 0.6 * flap - (1.0 - flap) * 0.05 - sit * 0.25
	for s: float in [-1.0, 1.0]:
		var q := "R" if s > 0.0 else "L"
		var a := Quaternion(Vector3.UP, s * fold * 0.75) * Quaternion(Vector3.BACK, s * up)
		var w := m.get_node_or_null("Wing" + q) as Node3D
		var h := m.get_node_or_null("Tip" + q) as Node3D
		if w == null or h == null:
			continue
		w.quaternion = a
		h.position = (rest["Wing" + q] as Vector3) + a * ((rest["Tip" + q] as Vector3) - (rest["Wing" + q] as Vector3))
		h.quaternion = a * Quaternion(Vector3.UP, s * fold * 0.65) * Quaternion(Vector3.BACK, s * tip)
		var l := m.get_node_or_null("Leg" + q) as Node3D
		if l != null:
			l.rotation.x = -float(f[4]) * 1.75
	var tail := m.get_node_or_null("Tail") as Node3D
	if tail != null:
		tail.rotation.x = sin(t * 9.0 + 2.0) * 0.08 * flap + sin(t * 2.1) * 0.04
	# наклоняется вокруг середины туловища, а не вокруг лап
	var mid := Vector3(0, (rest["WingL"] as Vector3).y, 0)
	m.quaternion = Quaternion(Vector3.RIGHT, float(f[2])) * Quaternion(Vector3.BACK, float(f[3]))
	m.position = mid - m.quaternion * mid - Vector3(0, float(f[0]) * sin(t * 9.0 - 1.5) * 0.06, 0)

## прыжки капли: на земле расплющилась, в воздухе вытянулась. Объём тот же: ниже — значит шире.
## Стоит — дышит и чуть покачивается; замах — приседает
static func _hop(m: Node3D, ph: float, mv: float, att: float, t: float) -> void:
	var up := absf(sin(ph))
	var s := 1.0 + (up - 0.55) * 0.36 * mv + sin(t * 2.6) * 0.035 * (1.0 - mv) - att * 0.2
	m.scale = Vector3(1.0 / sqrt(s), s, 1.0 / sqrt(s))
	m.position.y = up * 0.32 * mv
	m.rotation.x = cos(ph) * signf(sin(ph)) * -0.12 * mv
	m.rotation.z = sin(t * 1.7) * 0.03 * (1.0 - mv)

## гладкая сетка из тех же кубиков: наружные грани с общими углами, углы несколько раз подтянуты к соседям
## (части других цветов — не кубики, а ровные пятнышки поверх, «Брюхо» — мягкий переход цвета)
static func _jelly(vg: VoxGrid, cols: Array, mat: Material, paint: Array, H: float) -> ArrayMesh:
	var w := vg.w
	var ids := {}                          # угол сетки → номер вершины
	var at := PackedVector3Array()
	var near: Array[PackedInt32Array] = []
	var quads: Array[PackedInt32Array] = []
	var tint := PackedColorArray()
	for q in vg.fill:
		var c := Vector3i(q % w, q / (w * w), (q / w) % w)
		for f: Array in FACES:
			var o: Vector3i = f[0]
			if vg.vget(c.x + o.x, c.y + o.y, c.z + o.z) != 0:
				continue
			var quad := PackedInt32Array()
			for k in 4:
				var p: Vector3i = c + f[k + 1]
				if not ids.has(p):
					ids[p] = at.size()
					at.append(vg.pos(p.x, p.y, p.z) - Vector3.ONE * vg.s * 0.5)
					near.append(PackedInt32Array())
				quad.append(ids[p])
			for k in 4:
				near[quad[k]].append(quad[(k + 1) % 4])
				near[quad[k]].append(quad[(k + 3) % 4])
			quads.append(quad)
			tint.append(cols[mini(vg.vget(c.x, c.y, c.z), cols.size() - 1)])
	var low := INF
	for p in at:
		low = minf(low, p.y)
	for step in 8:
		var was := at.duplicate()
		for i in at.size():
			var sum := Vector3.ZERO
			for j in near[i]:
				sum += was[j]
			at[i] = was[i].lerp(sum / float(near[i].size()), 0.6)
	var low2 := INF
	for p in at:
		low2 = minf(low2, p.y)
	for i in at.size():
		at[i].y += low - low2              # сглаживание чуть поджало низ — ставим обратно на землю
	var nrm := PackedVector3Array()
	nrm.resize(at.size())
	for quad in quads:
		var n := (at[quad[2]] - at[quad[0]]).cross(at[quad[1]] - at[quad[3]])
		for k in 4:
			nrm[quad[k]] += n
	for i in nrm.size():
		nrm[i] = nrm[i].normalized()
	var v := PackedVector3Array()
	var vn := PackedVector3Array()
	var vc := PackedColorArray()
	var idx := PackedInt32Array()
	var soft := paint.filter(func(it: Array) -> bool: return it[0].color == 1 and it[0].own_color.a == 0.0 and it[0].kind != 2)
	for i in quads.size():
		var b := v.size()
		for k in 4:
			v.append(at[quads[i][k]])
			vn.append(nrm[quads[i][k]])
			var col := tint[i]
			for it: Array in soft:
				var pd: MobPartDef = it[0]
				var r := (at[quads[i][k]] / H - pd.pos * Vector3(-1.0 if it[1] else 1.0, 1, 1)) / (pd.size * 0.5)
				col = col.lerp(cols[2], 1.0 - smoothstep(0.55, 1.45, r.length()))
			vc.append(col)
		idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = vn
	arr[Mesh.ARRAY_COLOR] = vc
	arr[Mesh.ARRAY_INDEX] = idx
	var all := [v.duplicate(), vn.duplicate(), vc.duplicate(), idx.duplicate()]
	var lift := 0.0
	for it: Array in paint:
		if it in soft:
			continue
		lift += 0.0015                  # следующее пятно поверх предыдущего (искорка на глазу)
		var p: MobPartDef = it[0]
		var mir := Vector3(-1.0 if it[1] else 1.0, 1, 1) * H
		var col: Color = p.own_color if p.own_color.a > 0.0 else cols[p.color + 1]
		if p.kind == 2:
			for k in 7:
				var r := lerpf(p.thick, p.thick_end, float(k) / 6.0) * H * 0.5
				_spot(p.pos.lerp(p.to, float(k) / 6.0) * mir, Vector2(r, r), col, lift, at, nrm, all)
		else:
			_spot(p.pos * mir, Vector2(p.size.x, p.size.y) * H * 0.5, col, lift, at, nrm, all)
	var full := arr.duplicate()
	full[Mesh.ARRAY_VERTEX] = all[0]
	full[Mesh.ARRAY_NORMAL] = all[1]
	full[Mesh.ARRAY_COLOR] = all[2]
	full[Mesh.ARRAY_INDEX] = all[3]
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, full)
	out.surface_set_material(0, mat)
	CharInk.keep(out, arr)                  # обводка — только по телу, без глаз и пятнышек
	return out

# пятнышко на гладком теле: сплющенный шарик в ближайшей точке, повёрнутый по поверхности
static func _spot(want: Vector3, r: Vector2, col: Color, lift: float, at: PackedVector3Array, nrm: PackedVector3Array, out: Array) -> void:
	var best := [INF, INF, INF]            # три ближайшие вершины: место между ними, иначе пятна прыгали бы по сетке
	var who := [0, 0, 0]
	for i in at.size():
		var d := at[i].distance_squared_to(want)
		for k in 3:
			if d < best[k]:
				best.insert(k, d)
				who.insert(k, i)
				best.pop_back()
				who.pop_back()
				break
	var n := Vector3.ZERO
	var c := Vector3.ZERO
	var sum := 0.0
	for k in 3:
		var f := 1.0 / (sqrt(best[k]) + 0.001)
		n += nrm[who[k]] * f
		c += at[who[k]] * f
		sum += f
	n = n.normalized()
	c /= sum
	c = want - n * (want - c).dot(n)       # сама точка, но на поверхности
	var x := Vector3.UP.cross(n).normalized() if absf(n.y) < 0.98 else Vector3.RIGHT
	var y := n.cross(x)
	var deep := 0.007
	var v: PackedVector3Array = out[0]
	var vn: PackedVector3Array = out[1]
	var vc: PackedColorArray = out[2]
	var idx: PackedInt32Array = out[3]
	const SIDES := 16
	var b0 := v.size()
	v.append(c + n * (deep + lift))
	vn.append(n)
	vc.append(col)
	for ring in 3:
		var a := float(ring + 1) / 3.0 * PI * 0.5
		for k in SIDES:
			var t := TAU * float(k) / float(SIDES)
			var dir := x * cos(t) * r.x + y * sin(t) * r.y
			v.append(c + dir * sin(a) + n * (deep * cos(a) + lift * (1.0 if ring < 2 else -1.0)))
			vn.append((n + dir.normalized() * sin(a) * 0.35).normalized())
			vc.append(col)
			var i0 := b0 + 1 + ring * SIDES + k
			var i1 := b0 + 1 + ring * SIDES + (k + 1) % SIDES
			if ring == 0:
				idx.append_array([b0, i1, i0])
			else:
				idx.append_array([i0 - SIDES, i1 - SIDES, i1, i0 - SIDES, i1, i0])

# грань кубика: куда смотрит и её углы по часовой стрелке, если смотреть снаружи
static var FACES: Array = _faces()
static func _faces() -> Array:
	var out: Array = []
	for o: Vector3i in [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
		var n := Vector3(o)
		var a := Vector3(absf(n.y), absf(n.z), absf(n.x))
		var b := n.cross(a)
		var row: Array = [o]
		for q: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
			row.append(Vector3i(((n + a * q.x + b * q.y + Vector3.ONE) * 0.5).round()))
		out.append(row)
	return out
