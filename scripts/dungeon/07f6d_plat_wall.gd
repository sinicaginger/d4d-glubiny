extends "res://scripts/dungeon/07f6c_basins.gd"
# ГЛУБИНЫ · НАДМИР · СТЕНА ПЛАТО: скала сложена из настоящих каменных глыб, а не нарисована на земле.
# Глыбы стоят стопками вдоль стены: одни выступают, другие утоплены, между ними щели. Герой и верёвка о них упираются.
# Сами стены поднимает 07f6c_basins.gd, вид камня — тот же, что у валунов (scripts/common/anime_rock.gd).

const PW_KINDS := 9         # разных глыб
const PW_GROUP := 48.0      # м: сколько стены в одной кучке копий
const PW_W := 4.6           # средняя глыба: ширина, высота, толщина
const PW_H := 10.0
const PW_D := 4.2

var _pw_near := {}          # клетки рядом с вещами и стаями: глыбы там почти не выступают
var _pw_made := {}          # глыба и цвет налёта → [сетка, точки для столкновений]

func _plat_blocks() -> void:
	_pw_made.clear()
	if plat_b.is_empty() or _plat_n.is_empty():
		return
	var t0 := Time.get_ticks_msec()
	_pw_things()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("plateau wall") + int(surf_loc.get("seed", 1))
	var body := StaticBody3D.new()
	body.name = "PlateauWall"
	body.collision_layer = 1 | ROCK_LAYER
	var groups := {}
	var taken := {}          # где столбы уже стоят: по квадратам в 3 м
	var n := 0
	var spots := PackedVector2Array()
	for i in plat_b.size():
		if i & 65535 == 0:
			Loading.tick()
		if plat_b[i] != 1:
			continue
		for a: Vector2 in [Vector2(0.5, 0.5), Vector2(1.5, 0.5), Vector2(0.5, 1.5), Vector2(1.5, 1.5)]:
			var p := Vector2(i % MAP_W, i / MAP_W) * CELL + a
			# стена там, где земля на полуметре взлетает
			if Vector2(_surf_raw(p.x + 0.5, p.y) - _surf_raw(p.x - 0.5, p.y), _surf_raw(p.x, p.y + 0.5) - _surf_raw(p.x, p.y - 0.5)).length() >= 3.2:
				spots.append(p)
	# сначала столбы: тонкие вперемешку с широкими. Потом утопленные глыбы между ними — дно вырезов
	for back: bool in [false, true]:
		for q in spots.size():
			if q & 8191 == 0:
				Loading.tick()
			var p := spots[q]
			var key := Vector2i((p / 3.0).floor())
			var near := false
			for y in range(-2, 3):
				for x in range(-2, 3):
					for t: Vector3 in taken.get(key + Vector2i(x, y), []):
						near = near or Vector2(t.x, t.y).distance_to(p) < (minf(t.z * 0.5, 1.9) if back else t.z)
			if near:
				continue
			var wide := rng.randf_range(0.7, 0.95) if back else rng.randf_range(0.75, 1.15) if rng.randf() < 0.6 else rng.randf_range(1.15, 1.75)
			if not taken.has(key):
				taken[key] = []
			(taken[key] as Array).append(Vector3(p.x, p.y, clampf(wide * PW_W * 0.78, 2.8, 5.4)))
			n += _pw_column(p, wide, back, rng, groups, body)
	for k: Array in groups:
		var xs: Array = groups[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _pw_block(k[1], k[2])[0]
		mm.instance_count = xs.size()
		for j in xs.size():
			mm.set_instance_transform(j, xs[j][0])
			mm.set_instance_color(j, xs[j][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		_far_mmi.append(mi)
		world_root.add_child(mi)
	world_root.add_child(body)
	print("Стена плато: столбов %d, глыб %d, %d мс" % [taken.size(), n, Time.get_ticks_msec() - t0])

# что уже стоит у стены: сундуки, травы, люди, стаи, входы в логова
func _pw_things() -> void:
	_pw_near.clear()
	var at: Array[Vector2i] = []
	for it: Dictionary in interacts:
		if it.has("pos"):
			at.append(_cell_of(it["pos"]))
	for v: Variant in _packs.values():
		for rec: Dictionary in (v as Array):
			if rec.has("cell"):
				at.append(rec["cell"])
			elif rec.get("at") is Vector3:
				at.append(_cell_of(rec["at"]))
	for cv: Dictionary in surf_caves:
		at.append(cv["cell"])
		if cv.has("front"):
			at.append(cv["front"])
	for c in at:
		for y in range(-2, 3):
			for x in range(-2, 3):
				_pw_near[c + Vector2i(x, y)] = true

# куда смотрит стена: от верха к низу, по земле в нескольких метрах вокруг
func _pw_out(p: Vector2) -> Vector2:
	var v := Vector2.ZERO
	for k in 16:
		var d := Vector2.from_angle(TAU * k / 16.0)
		v -= d * (_surf_raw(p.x + d.x * 1.6, p.y + d.y * 1.6) + _surf_raw(p.x + d.x * 3.0, p.y + d.y * 3.0))
	return v.normalized()

# стопка глыб от подножия до края. Чем выше, тем глубже утоплена: крюку сверху ничего не мешает, и встать на глыбу нельзя
func _pw_column(p: Vector2, wide: float, back: bool, rng: RandomNumberGenerator, groups: Dictionary, body: StaticBody3D) -> int:
	var out := _pw_out(p)
	if out == Vector2.ZERO:
		return 0
	var lo := p + out * 1.8
	var hi := p - out * 1.8
	var y0 := minf(_surf_raw(lo.x, lo.y), _surf_raw(p.x + out.x * 3.0, p.y + out.y * 3.0))
	var y1 := _surf_raw(hi.x, hi.y)
	if y1 - y0 < 5.0:
		return 0
	var c := Vector2i((hi / CELL).floor())
	var under := _surf_biome_at(Vector2i((lo / CELL).floor()))
	var over := _surf_biome_at(c)
	var stick := rng.randf_range(0.35, 0.8) if back else rng.randf_range(0.5, 2.4) + wide * 0.7      # насколько столб выходит из стены: отсюда выступы и вырезы
	if _pw_near.has(Vector2i(((p + out * 2.0) / CELL).floor())):
		stick = minf(stick, 0.45)
	var y := y0 - 1.6
	var made := 0
	var turn := atan2(out.x, out.y) + rng.randf_range(-0.3, 0.3)
	var tone := rng.randf_range(0.92, 1.08)
	while y < y1 - 1.0:
		var left := y1 - y
		var h := minf(PW_H * rng.randf_range(0.6, 1.5), left)
		if left - h < 4.0:
			h = left      # последняя достаёт до края
		var s := Vector3(wide * rng.randf_range(0.9, 1.1), h / PW_H, clampf(wide, 0.9, 1.4))
		var top := y + h >= y1 - 0.1
		var at := p + out * (stick - PW_D * s.z * 0.5) + out.orthogonal() * rng.randf_range(-0.5, 0.5)
		var b := Basis(Vector3.UP, turn + rng.randf_range(-0.12, 0.12)).scaled_local(s)
		var xf := Transform3D(b, Vector3(at.x, y - (0.25 if top else 0.0), at.y))
		var k := 0.5 + 0.5 * clampf((y + h - y0) / _wdef().plateau_height, 0.0, 1.0)
		var stone := _pw_stone(under).lerp(_pw_stone(over), k)
		var cap := over if top else under
		var gi: Array = [Vector2i((at / PW_GROUP).floor()), rng.randi() % PW_KINDS, _pw_cap(cap)]
		if not groups.has(gi):
			groups[gi] = []
		(groups[gi] as Array).append([xf, Color(stone.r * tone, stone.g * tone, stone.b * tone, 0.85 if top else 0.3)])
		var pts: PackedVector3Array = (_pw_block(gi[1], gi[2])[1] as PackedVector3Array).duplicate()
		for j in pts.size():
			pts[j] *= s
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		var cs := CollisionShape3D.new()
		cs.shape = sh
		cs.transform = Transform3D(b.orthonormalized(), xf.origin)
		body.add_child(cs)
		y += h - 0.35
		stick -= rng.randf_range(0.08, 0.3)
		made += 1
		if top:
			break
	return made

# цвет камня земли: из породы её скал, для глыб чуть светлее
func _pw_stone(b: SurfaceBiomeDef) -> Color:
	if b.climate < 0.0:
		return Color(0.60, 0.64, 0.72)
	if b.climate > 0.0:
		return Color(0.76, 0.60, 0.45)
	return Color(0.60, 0.59, 0.60)

func _pw_cap(b: SurfaceBiomeDef) -> Color:
	return b.grass_color.darkened(0.05)

static func _pw_mat() -> ShaderMaterial:
	if not AnimeRock._mats.has("wall"):
		var m := AnimeRock.mat().duplicate() as ShaderMaterial
		m.set_shader_parameter("pic", load("res://sprites/cliffs/paint_facets.png"))
		m.set_shader_parameter("pic_on", 0.5)
		m.set_shader_parameter("pic_m", 19.0)
		AnimeRock._mats["wall"] = m      # там же, где остальной камень: relight() меняет свет и ей
	return AnimeRock._mats["wall"]

func _pw_block(kind: int, cap: Color) -> Array:
	var key := [kind, cap]
	if not _pw_made.has(key):
		_pw_made[key] = pw_mesh(kind, cap)
	return _pw_made[key]

## одна глыба: x — вдоль стены, z — наружу, низ в нуле. Возвращает [сетка, углы]
static func pw_mesh(kind: int, cap: Color) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + kind * 17
	var pl: Array[Plane] = []
	var mid := Vector3(0, PW_H * 0.5, 0)
	var face := func(d: Vector3, dist: float) -> void:
		var q := d.normalized()
		pl.append(Plane(q, q.dot(mid) + dist))
	# лицо — две-три большие грани под углом друг к другу, бока и спина
	var bend := rng.randf_range(-0.35, 0.35)
	face.call(Vector3(-0.42 + bend, rng.randf_range(0.0, 0.10), 1.0), PW_D * 0.5)
	face.call(Vector3(0.42 + bend, rng.randf_range(0.0, 0.10), 1.0), PW_D * 0.5 * rng.randf_range(0.9, 1.0))
	face.call(Vector3(-1.0, rng.randf_range(-0.02, 0.10), rng.randf_range(0.05, 0.35)), PW_W * 0.5)
	face.call(Vector3(1.0, rng.randf_range(-0.02, 0.10), rng.randf_range(0.05, 0.35)), PW_W * 0.5)
	face.call(Vector3(0, 0, -1), PW_D * 0.5)
	# верх круто скошен наружу: стоять на нём нельзя
	face.call(Vector3(rng.randf_range(-0.25, 0.25), 1.0, 0.12), PW_H * 0.5)
	face.call(Vector3(rng.randf_range(-0.3, 0.3), 1.0, 1.5), PW_H * 0.5 * rng.randf_range(0.80, 0.90))
	for j in 7:      # сколы: косые грани по всему лицу, у каждой глыбы свои
		var side := -1.0 if j % 2 == 0 else 1.0
		var d := Vector3(side * rng.randf_range(0.15, 1.1), rng.randf_range(-0.55, 0.55), 1.0).normalized()
		var at := Vector3(side * PW_W * rng.randf_range(0.1, 0.42), PW_H * rng.randf_range(0.12, 0.88), PW_D * rng.randf_range(0.34, 0.50))
		var far := d.dot(at)
		for x: float in [-0.40, 0.40]:      # угол макушки скол не срезает: вышел бы острый пик
			far = maxf(far, d.dot(Vector3(x * PW_W, PW_H * 0.97, -PW_D * 0.15)) + 0.05 * float(j))
		pl.append(Plane(d, far))
	pl.append(Plane(Vector3.DOWN, 0.0))
	var faces := AnimeRock._faces(pl)
	var o := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "e": PackedVector2Array()}
	AnimeRock._bevel(o, pl, faces, 0.2, rng, Color(1, 1, 1), 1.0)
	# грани, повёрнутые в разные стороны, разного тона: и в тени видно, что скала объёмная
	var cs: PackedColorArray = o["c"]
	for i in cs.size():
		var nn: Vector3 = o["n"][i]
		var k := 1.0 + nn.x * 0.42 + nn.y * 0.25
		cs[i] = Color(cs[i].r * k, cs[i].g * k, cs[i].b * k, cs[i].a)
	o["c"] = cs
	var u1 := PackedVector2Array()
	u1.resize((o["v"] as PackedVector3Array).size())
	u1.fill(Vector2(cap.r, cap.g))
	var u2: PackedVector2Array = o["e"]
	for i in u2.size():
		u2[i] = Vector2(cap.b, u2[i].x)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = o["v"]
	arr[Mesh.ARRAY_NORMAL] = o["n"]
	arr[Mesh.ARRAY_COLOR] = o["c"]
	arr[Mesh.ARRAY_TEX_UV] = u1
	arr[Mesh.ARRAY_TEX_UV2] = u2
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.index()
	var m := st.commit()
	m.surface_set_material(0, _pw_mat())
	var pts := {}
	for i: int in faces:
		for e: Array in faces[i]:
			pts[(e[0] as Vector3).snapped(Vector3.ONE * 0.01)] = true
	return [m, PackedVector3Array(pts.keys())]
