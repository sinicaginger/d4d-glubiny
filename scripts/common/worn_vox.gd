@tool
class_name WornVox
extends RefCounted
## НАДЕТОЕ НА ГЕРОЕ. Вещь на герое — та же модель, что на иконке (models/icons/<имя>.vox), севшая по фигуре. Своих размеров здесь нет: всё меряется
## по кубикам, из которых фигура собрана прямо сейчас, поэтому годится любая: прежняя, аниме, свои части из MagicaVoxel и те, что появятся потом.
##   голова  — модель надевается целиком: ширина по голове, причёска под ней приминается;
##   тело    — ткань нарастает поверх туловища и рук, рисунок берётся с модели спереди и сзади; ниже пояса — полы (WornFlap), они отходят от ног;
##   ноги    — пара из модели делится на две, низ едет на ступне, голенище — на голени;
##   шея     — цепочка ложится по груди.
## Зовёт HeroVox.apply; что надето — в meta "worn" модели: [{"slot", "model", "ov"}] (кладёт 05c_worn.gd). Поправить посадку одной вещи — config/worn/<имя>.tres.

const DIR := "res://config/worn/"
const HOLLOW := [0x1b1520ff, 0x17141cff]   # два цвета «внутри пусто»: на иконке — темнота в вороте и под шапкой, на герое их нет
const PLAIN := {"head": "helmet", "body": "padded", "feet": "boots", "amulet": "amulet"}   # у вещи нет своей модели
const TORSO := 9.0        # сколько рядов модели одежды от пояса до плеч

static var _made := {}
static var _models := {}

static func def_of(nm: String) -> WornDef:
	var p := DIR + nm + ".tres"
	return load(p) as WornDef if ResourceLoader.exists(p) else WornDef.new()

## забыть готовое: поправили модель или посадку
static func reset() -> void:
	_made.clear()
	_models.clear()

# ───── МОДЕЛЬ ВЕЩИ ─────

# кубики модели: Vector3i(вправо, вверх, вперёд) → цвет, начало — середина ворота (одежда), круга (шапка) или всей вещи; высота — от низа
static func _model(nm: String, ov: Dictionary, slot: String) -> Dictionary:
	var k := hash([nm, ov, slot])
	if _models.has(k):
		return _models[k]
	var raw := IconVox._model(IconVox.DIR + nm + ".vox", ov)
	var c := {}
	var dark: Array[Vector3i] = []
	var lo := Vector3i.MAX
	var hi := Vector3i.MIN
	for p: Vector3i in raw:
		var q := Vector3i(p.x, p.z, -p.y)
		if (raw[p] as Color).to_rgba32() in HOLLOW:
			dark.append(q)
		else:
			c[q] = raw[p]
			lo = lo.min(q)
			hi = hi.max(q)
	var out := {"cells": {}, "size": Vector3i.ZERO, "mid": Vector2.ZERO, "neck": 0}
	_models[k] = out
	if c.is_empty():
		return out
	var mid := Vector2(lo.x + hi.x, lo.z + hi.z) * 0.5
	if slot == "body" and not dark.is_empty():
		mid = Vector2.ZERO
		for q in dark:
			mid += Vector2(q.x, q.z) / float(dark.size())
	elif slot == "head":   # спереди может торчать фонарь: середину даёт самое широкое место
		var z0 := 9999
		var z1 := -9999
		for q: Vector3i in c:
			if absf(float(q.x) - mid.x) > float(hi.x - lo.x) * 0.5 - 1.6 and q.y < lo.y + (hi.y - lo.y) * 2 / 3:
				z0 = mini(z0, q.z)
				z1 = maxi(z1, q.z)
		if z1 >= z0:
			mid.y = float(z0 + z1) * 0.5
	out["mid"] = mid
	for q: Vector3i in c:
		out["cells"][Vector3i(q.x, q.y - lo.y, q.z)] = c[q]
	out["lo"] = Vector3i(lo.x, 0, lo.z)
	out["hi"] = Vector3i(hi.x, hi.y - lo.y, hi.z)
	out["size"] = hi - lo + Vector3i.ONE
	# ворот: где в модели темнота, там плечи кончаются
	out["neck"] = hi.y - lo.y - 1
	if slot == "body" and not dark.is_empty():
		var low := 9999
		for q in dark:
			low = mini(low, q.y - lo.y)
		out["neck"] = low
	return out

# ───── ТЕЛО ─────

# кусок фигуры на кости: сетки и краски. hair — это волосы
static func _body(sk: Skeleton3D, d: HeroLookDef, mine: Dictionary, bn: String, extra := false) -> Array:
	var out := []
	var cols := HeroVox._cols(d)
	if (mine["slots"] as Dictionary).is_empty():
		var g := HeroVox._part(sk, bn, d, 3 if extra else 1)
		if g != null:
			out.append({"g": g, "cols": cols, "shade": 0.0 if d.minimal else d.shade})
		return out
	var look := HeroParts.fitted(d)
	var p := HeroParts.norm(bn)
	var own: Dictionary = mine["own"]
	var what := 3 if extra else 1
	if (mine["slots"] as Dictionary).has("back"):
		look.backpack = false
		look.cape = false
	if own.has(p):
		out.append(_own_grid(own[p], cols, d.own_shade))
		what &= ~1
	if p == "head" and own.has("hair") and extra:
		var h := _own_grid(own["hair"], cols, d.own_shade)
		h["hair"] = true
		out.append(h)
		what &= ~2
	if what != 0:
		HeroVox._lattice = true
		var g := HeroVox._part(sk, bn, look, what)
		HeroVox._lattice = false
		if g != null and not g.fill.is_empty():
			out.append({"g": g, "cols": cols, "shade": look.shade})
	return out

static func _own_grid(q: Array, cols: Array, shade: float) -> Dictionary:
	var part: Dictionary = q[0]
	var cells: Dictionary = part["pieces"][q[1]]
	var lo := Vector3i.MAX
	var hi := Vector3i.MIN
	for c: Vector3i in cells:
		lo = lo.min(c)
		hi = hi.max(c)
	var g := VoxGrid.new()
	g.s = part["s"]
	var half := maxi(maxi(-lo.x, hi.x + 1), maxi(-lo.z, hi.z + 1))
	g.w = half * 2
	g.h = hi.y - mini(lo.y, 0) + 1
	g.below = -float(mini(lo.y, 0)) * g.s
	g.g.resize(g.w * g.w * g.h)
	for c: Vector3i in cells:
		g.vset(c.x + half, c.y - mini(lo.y, 0), c.z + half, cells[c])
	return {"g": g, "cols": HeroParts._paint(part["palette"], cols), "shade": shade}

# мерка куска: по рядам снизу вверх — [полуширина, перёд, зад], м
class Slim:
	var s := 0.02
	var y0 := 0.0
	var rows: Array[Vector3] = []
	func at(y: float) -> Vector3:
		if rows.is_empty():
			return Vector3.ZERO
		return rows[clampi(int(floor((y - y0) / s)), 0, rows.size() - 1)]
	func top() -> float:
		return y0 + float(rows.size()) * s
	func most(a: float, b: float) -> Vector3:
		var o := Vector3.ZERO
		var y := a
		while y <= b:
			var r := at(y)
			o = Vector3(maxf(o.x, r.x), maxf(o.y, r.y), minf(o.z, r.z))
			y += s
		return o

static func _is_hair(v: int) -> bool:
	return v == HeroVox.HAIR or v == HeroAnime.HAIR_L or v == HeroAnime.HAIR_D

static func _slim(parts: Array, skip_hair := false) -> Slim:
	var m := Slim.new()
	if parts.is_empty():
		return m
	var g0: VoxGrid = parts[0]["g"]
	m.s = g0.s
	var lo := 1e9
	var hi := -1e9
	var rows := {}
	for q: Dictionary in parts:
		if skip_hair and q.has("hair"):
			continue
		var g: VoxGrid = q["g"]
		for f in g.fill:
			if g.g[f] == 0 or (skip_hair and _is_hair(g.g[f])):
				continue
			var p := g.pos(f % g.w, f / (g.w * g.w), (f / g.w) % g.w)
			lo = minf(lo, p.y - g.s * 0.5)
			hi = maxf(hi, p.y + g.s * 0.5)
			var k := int(floor(p.y / m.s))
			var r: Vector3 = rows.get(k, Vector3(0, -9, 9))
			rows[k] = Vector3(maxf(r.x, absf(p.x) + g.s * 0.5), maxf(r.y, p.z + g.s * 0.5), minf(r.z, p.z - g.s * 0.5))
	if rows.is_empty():
		return m
	var a := int(floor(lo / m.s + 0.01))
	var b := int(ceil(hi / m.s - 0.01))
	m.y0 = float(a) * m.s
	var last := Vector3.ZERO
	for k in range(a, b):
		last = rows.get(k, last)
		m.rows.append(last)
	return m

# ───── СБОРКА ─────

## внешность под одеждой: что вещь закрывает целиком, того под ней нет
static func under(d: HeroLookDef, worn: Array) -> HeroLookDef:
	var o := d.duplicate() as HeroLookDef
	for w: Dictionary in worn:
		var wd := def_of(w["model"])
		match String(w["slot"]):
			"body":
				o.belt = false
				o.collar = false
				if o.skirt and o.figure > 0:
					o.skirt_length = 0.0   # юбки под пальто не видно, а ноги те же: голые и в гольфах (HeroAnime)
				else:
					o.skirt = false
				if _arms(w, wd) == 3:   # под длинным рукавом рубахи не видно, а в щёлочке на сгибе — тот же цвет
					o.sleeves = 2
				if o.sleeves != 1:
					o.shirt = _main(w).darkened(0.12)
			"feet":
				o.boot_height = 0.0
				o.boots = o.pants
			"head":
				if wd.hide_hair:
					o.hair_style = 0
					o.own_hair = ""
				elif _covers_crown(w):
					# высокий хвост и пучок под шапку не лезут: волосы распущены или собраны низко
					o.hair_style = {4: 3, 5: 1, 8: 6}.get(o.hair_style, o.hair_style)
	return o

static func _covers_crown(w: Dictionary) -> bool:
	var m := _model(w["model"], w["ov"], "head")
	var mid: Vector2 = m["mid"]
	for x in range(-1, 2):
		for z in range(-1, 2):
			for y in range(int((m["size"] as Vector3i).y) / 2, (m["size"] as Vector3i).y):
				if (m["cells"] as Dictionary).has(Vector3i(roundi(mid.x) + x, y, roundi(mid.y) + z)):
					return true
	return false

# самый частый цвет вещи
static func _main(w: Dictionary) -> Color:
	var n := {}
	var best := Color.GRAY
	for c: Color in (_model(w["model"], w["ov"], w["slot"])["cells"] as Dictionary).values():
		n[c] = int(n.get(c, 0)) + 1
		if int(n[c]) > int(n.get(best, 0)):
			best = c
	return best

static func _arms(w: Dictionary, wd: WornDef) -> int:
	if wd.sleeves > 0:
		return wd.sleeves
	return 3

static func key(d: HeroLookDef, mat: Material, worn: Array) -> int:
	var a := [HeroAnime.key(d, mat), HeroParts.stamp(d)]
	for w: Dictionary in worn:
		var wd := def_of(w["model"])
		a.append([w["slot"], w["model"], w["ov"], wd.size, wd.up, wd.forward, wd.sit, wd.inside, wd.hide_hair, wd.sleeves, wd.thick, wd.flare, wd.hood])
	var c := all()
	a.append([c.hair_under, c.hat_size])
	return hash(a)

static func all() -> WornAllDef:
	return load("res://config/worn.tres") as WornAllDef if ResourceLoader.exists("res://config/worn.tres") else WornAllDef.new()

## всё надетое на этой фигуре: {"add": {кость: [сетки]}, "swap": {кость: сетка вместо части тела или null}, "flaps": [[сетка, спереди ли]]}
## d — внешность после resolve и under, кости уже по ней расставлены
static func build(sk: Skeleton3D, d: HeroLookDef, mat: Material, worn: Array, mine: Dictionary) -> Dictionary:
	var k := key(d, mat, worn)
	if _made.has(k):
		return _made[k]
	var out := {"add": {}, "swap": {}, "flaps": []}
	var by := {}
	for w: Dictionary in worn:
		by[w["slot"]] = w
	var chest: Slim = null
	if by.has("body"):
		chest = _dress_body(out, sk, d, mat, by["body"], mine, not by.has("head"))
	if by.has("feet"):
		_dress_feet(out, sk, d, mat, by["feet"], mine)
	if by.has("head"):
		_dress_head(out, sk, d, mat, _model(by["head"]["model"], by["head"]["ov"], "head"), def_of(by["head"]["model"]), mine)
	if by.has("amulet"):
		_dress_neck(out, sk, d, mat, by["amulet"], mine, chest)
	if _made.size() > 40:
		_made.erase(_made.keys()[0])
	_made[k] = out
	return out

static func _put(out: Dictionary, bone: String, m: ArrayMesh) -> void:
	if m == null:
		return
	if not out["add"].has(bone):
		out["add"][bone] = []
	out["add"][bone].append(m)

# кубики {Vector3i: Color} → сетка: угол кубика p — в точке org + p * k
static func mesh_of(cells: Dictionary, org: Vector3, k: Vector3, mat: Material) -> ArrayMesh:
	if cells.is_empty():
		return null
	var lo := Vector3i.MAX
	var hi := Vector3i.MIN
	for c: Vector3i in cells:
		lo = lo.min(c)
		hi = hi.max(c)
	var w := maxi(hi.x - lo.x, hi.z - lo.z) + 1
	var h := hi.y - lo.y + 1
	var g := PackedByteArray()
	g.resize(w * w * h)
	var fl := PackedInt32Array()
	var cc := {}
	for c: Vector3i in cells:
		var r := c - lo
		var i := (r.y * w + r.z) * w + r.x
		g[i] = 1
		fl.append(i)
		cc[i] = cells[c]
	var m := VoxGrid.greedy(g, fl, w, h, 1.0, Vector3.ZERO, cc)
	var arr: Array = m.get_meta("arr") if m.has_meta("arr") else m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var o := org + Vector3(lo) * k
	for i in v.size():
		v[i] = o + v[i] * k
	arr[Mesh.ARRAY_VERTEX] = v
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	CharInk.keep(am, arr)
	if mat != null:
		am.surface_set_material(0, mat)
	return am

# ───── ГОЛОВА ─────

static func _dress_head(out: Dictionary, sk: Skeleton3D, d: HeroLookDef, mat: Material, m: Dictionary, wd: WornDef, mine: Dictionary) -> void:
	var cells: Dictionary = m["cells"]
	if cells.is_empty():
		return
	var parts := _body(sk, d, mine, "head", true)
	var skull := _slim(parts, true)
	var H := skull.top()
	if H <= 0.01:
		return
	var face := skull.most(H * 0.25, H * 0.95)
	var W := face.x * 2.0
	var D := face.y - face.z
	var cz := (face.y + face.z) * 0.5
	var sz: Vector3i = m["size"]
	var lo: Vector3i = m["lo"]
	var hi: Vector3i = m["hi"]
	var mid: Vector2 = m["mid"]
	var sit := wd.sit
	if sit == 0:
		sit = 3 if sz.z * 2 < sz.x else 1 if sz.y * 4 < sz.x * 3 else 2
	# волосы между головой и шапкой
	var vox: float = (parts[0]["g"] as VoxGrid).s
	var puff := 0.0 if d.hair_style == 0 and d.own_hair == "" else minf(float(d.hair_thick) * vox, W * 0.16)
	var wide := wd.inside if wd.inside > 0 else _inner(cells, mid, sz, sit)
	var kx := (W + puff * (1.0 if sit != 3 else 0.4)) / float(wide) * wd.size * all().hat_size
	var kz := clampf((D + puff) / (W + puff), 0.9, 1.12) * kx if sit != 3 else kx
	# угловатая голова: круглая шапка должна накрыть и углы
	var corner := 1.0
	for q: Dictionary in parts:
		var g: VoxGrid = q["g"]
		if q.has("hair"):
			continue
		for f in g.fill:
			if not _is_hair(g.g[f]):
				var p := g.pos(f % g.w, f / (g.w * g.w), (f / g.w) % g.w)
				if p.y > H * 0.55:
					corner = maxf(corner, Vector2(p.x / (W * 0.5), (p.z - cz) / (D * 0.5)).length())
	if sit != 3:
		kx *= maxf(1.0, corner * 0.9)
		kz *= maxf(1.0, corner * 0.9)
	var ky := (kx + kz) * 0.5
	var roof := _inner_top(cells)
	var open := not cells.keys().any(func(c: Vector3i) -> bool: return absf(float(c.x) - mid.x) < 1.6 and absf(float(c.z) - mid.y) < 1.6)
	var y := 0.0
	match sit:
		1:   # шапка: низ — над бровями, но макушка не проваливается
			y = H * 0.62
			if not open:
				y = maxf(y, H + puff * 0.6 - roof * ky)
		2:   # шлем и капюшон: от подбородка, если хватает высоты
			y = H * (wd.up - 0.03)
			ky = clampf((H + puff * 0.8 - y) / (roof + 0.01), kx * 0.8, kx * 1.5)
			y = maxf(y, H + puff * 0.8 - roof * ky)
		3:
			ky = kx
			y = H * 0.5 - float(sz.y) * ky * 0.5
	if sit != 2:
		y += wd.up * H
	var zoff := cz - (mid.y + 0.5) * kz + wd.forward * D
	if sit == 3:   # маска — прямо перед лицом
		zoff = face.y + vox * 0.5 - float(lo.z) * kz - float(sz.z) * kz * 0.45 + wd.forward * D
	var org := Vector3(-(mid.x + 0.5) * kx, y, zoff)
	_put(out, "head", mesh_of(cells, org, Vector3(kx, ky, kz), mat))
	if not all().hair_under:
		return
	# причёска: что снаружи шапки — убрать, что осталось висеть без головы — тоже
	var hat := {}
	var s := vox
	for c: Vector3i in cells:
		var a := org + Vector3(c) * Vector3(kx, ky, kz)
		var b := a + Vector3(kx, ky, kz)
		var o := (a + b) * 0.5
		if Vector3(o.x / (W * 0.5), pow(maxf(0.0, o.y / (H * 0.5) - 1.0), 1.4), (o.z - cz) / (D * 0.5)).length() < 0.93:
			continue   # это внутри головы
		for ix in range(int(floor(a.x / s)), int(ceil(b.x / s))):
			for iy in range(int(floor(a.y / s)), int(ceil(b.y / s))):
				for iz in range(int(floor(a.z / s)), int(ceil(b.z / s))):
					hat[Vector3i(ix, iy, iz)] = true
	var eye := Vector3(0, H * 0.5, cz)
	var changed := false
	for q: Dictionary in parts:
		var g: VoxGrid = q["g"]
		var alone := q.has("hair")
		var keep := {}
		var cut := 0
		for f in g.fill:
			if not (alone or _is_hair(g.g[f])):
				continue
			var p := g.pos(f % g.w, f / (g.w * g.w), (f / g.w) % g.w)
			var c := Vector3i((p / s).floor())
			var gone := hat.has(c)
			if not gone and p.y > y - H * 0.1:
				var dir := (eye - p) * Vector3(1, 0.6, 1)
				var ln := dir.length()
				var n := mini(int(ln / s), 14)
				dir = dir / maxf(ln, 0.001) * s
				for i in range(1, n):
					if hat.has(Vector3i(((p + dir * float(i)) / s).floor())):
						gone = true
						break
			if gone:
				g.g[f] = 0
				cut += 1
			else:
				keep[f] = true
		if cut == 0:
			continue
		changed = true
		# заливка от головы: держится то, что её касается
		var wave: Array[int] = []
		var rim := skull
		for f: int in keep:
			var p := g.pos(f % g.w, f / (g.w * g.w), (f / g.w) % g.w)
			var r := rim.at(p.y)
			if p.y < H + s * 1.5 and p.y > -s and absf(p.x) < r.x + s * 1.5 and p.z < r.y + s * 1.5 and p.z > r.z - s * 1.5:
				wave.append(f)
		var ok := {}
		for f in wave:
			ok[f] = true
		var i := 0
		while i < wave.size():
			var f := wave[i]
			i += 1
			for st: int in [1, -1, g.w, -g.w, g.w * g.w, -g.w * g.w, g.w * g.w + g.w, -g.w * g.w - g.w, -g.w * g.w + g.w, g.w * g.w - g.w]:
				if keep.has(f + st) and not ok.has(f + st):
					ok[f + st] = true
					wave.append(f + st)
		for f: int in keep:
			if not ok.has(f):
				g.g[f] = 0
		var fl := PackedInt32Array()
		for f in g.fill:
			if g.g[f] != 0:
				fl.append(f)
		g.fill = fl
	if changed:
		var ms := []
		for q: Dictionary in parts:
			if not (q["g"] as VoxGrid).fill.is_empty():
				var hm := (q["g"] as VoxGrid).mesh(q["cols"], mat, q["shade"], false, false, true)
				if d.figure > 0 and (mine["slots"] as Dictionary).is_empty():   # лицо нарисовано отдельной картинкой
					HeroAnime._face(hm, q["g"], d, q["cols"], mat)
				ms.append(hm)
		out["swap"]["head"] = ms

# сколько кубиков модели занимает голова внутри: поля и рога не в счёт — берётся самый частый размах по рядам
static func _inner(cells: Dictionary, mid: Vector2, sz: Vector3i, sit: int) -> int:
	if sit == 3:
		return maxi(1, int(float(sz.x) * 0.8))
	var ws: Array[float] = []
	for y in range(0, maxi(1, sz.y * 2 / 3)):
		var z := roundi(mid.y)
		var r := 0
		# от середины наружу до первой дырки: рога и ручки, что висят отдельно, не считаются
		for x in range(0, sz.x):
			if cells.has(Vector3i(roundi(mid.x) + x, y, z)) or cells.has(Vector3i(roundi(mid.x) + x, y, z + 1)):
				r = x
			elif r > 0:
				break
		if r > 0:
			ws.append(float(r) * 2.0 + 1.0)
	if ws.is_empty():
		return maxi(1, sz.x - 2)
	ws.sort()
	return maxi(4, int(ws[ws.size() / 2]) - 1)

# потолок шапки: верхний ряд, где ещё есть чем накрыть (перо и пупырышка — выше)
static func _inner_top(cells: Dictionary) -> float:
	var n := {}
	var top := 0
	for c: Vector3i in cells:
		n[c.y] = int(n.get(c.y, 0)) + 1
	for y: int in n:
		if int(n[y]) >= 12:
			top = maxi(top, y)
	return float(top)

# ───── ТЕЛО ─────

class Cloth:
	var cells: Dictionary
	var mid: Vector2
	var neck := 13
	var belt := 4.0
	var low := 0
	var half := 5.5      # полуширина туловища в модели, рукава — дальше
	var front := {}      # Vector2i(x, y) → [цвет, на сколько выступает]
	var back := {}
	var sf := {}         # рукав: y → [цвет спереди, сбоку, сзади, лишняя толщина]
	func pick(x: float, y: float, behind: bool) -> Array:
		var m := back if behind else front
		var iy := clampi(roundi(y), low, neck)
		var ix := roundi(x)
		for dy in 4:
			for i in 7:
				var q := Vector2i(ix - signi(ix) * i, maxi(low, iy - dy))
				if m.has(q):
					return m[q]
		return [Color.MAGENTA, 0]
	func sleeve(y: float) -> Array:
		var iy := roundi(y)
		for i in 16:
			for q: int in [iy - i, iy + i]:
				if sf.has(q):
					return sf[q]
		return []

static func _cloth(m: Dictionary) -> Cloth:
	var c := Cloth.new()
	c.cells = m["cells"]
	c.mid = m["mid"]
	c.neck = int(m["neck"])
	c.belt = float(c.neck) - TORSO
	var mx := roundi(c.mid.x)
	var mz := roundi(c.mid.y)
	# низ: первый ряд, где ткань, а не сумка на боку
	for y in 40:
		var n := 0
		for x in range(-4, 5):
			if c.cells.has(Vector3i(mx + x, y, mz)):
				n += 1
		if n >= 7:
			c.low = y
			break
	for q: Vector3i in c.cells:
		var p := Vector2i(q.x - mx, q.y)
		var z := q.z - mz
		if absi(p.x) <= 6 and p.y >= c.low:
			var w := 6.2 if absi(p.x) >= 6 else 5.8
			var base := 3.7 * sqrt(maxf(0.15, 1.0 - pow(float(p.x) / w, 2.0)))
			if not c.front.has(p) or z > int(c.front[p][2]):
				c.front[p] = [c.cells[q], clampi(roundi(float(z) - base), 0, 3), z]
			if not c.back.has(p) or z < int(c.back[p][2]):
				c.back[p] = [c.cells[q], clampi(roundi(float(-z) - base), 0, 3), z]
	# рукава: столбик за краем туловища
	for y in range(c.low, c.neck + 3):
		var row := []
		var far := 0
		for x in range(7, 14):
			if c.cells.has(Vector3i(mx - x, y, mz)):   # на правой руке модели нет нашивок и сумок
				far = x
		if far == 0:
			continue
		var f := Color.BLACK
		var b := Color.BLACK
		var fz := -99
		var bz := 99
		for z in range(-7, 8):
			var q := Vector3i(mx - 7, y, mz + z)
			if c.cells.has(q):
				if z > fz:
					fz = z
					f = c.cells[q]
				if z < bz:
					bz = z
					b = c.cells[q]
		row = [f, c.cells[Vector3i(mx - far, y, mz)], b, clampi(far - 8, 0, 2)]
		if fz > -99:
			c.sf[y] = row
	return c

static func _dress_body(out: Dictionary, sk: Skeleton3D, d: HeroLookDef, mat: Material, w: Dictionary, mine: Dictionary, bare_head: bool) -> Slim:
	var m := _model(w["model"], w["ov"], "body")
	if (m["cells"] as Dictionary).is_empty():
		return null
	var wd := def_of(w["model"])
	var c := _cloth(m)
	var yc := HeroVox._bone_y(sk, "chest").y
	var ys := HeroVox._bone_y(sk, "spine").y
	var yh := HeroVox._bone_y(sk, "hips").y
	var chest := _body(sk, d, mine, "chest")
	var spine := _body(sk, d, mine, "spine")
	var hips := _body(sk, d, mine, "hips")
	var sc := _slim(chest)
	var top := _shoulder(sc)
	var unit := (yc + top - ys) / TORSO   # один ряд модели на герое, м
	var row := func(world_y: float) -> float: return c.belt + (world_y - ys) / unit
	var t := wd.thick
	var skin := _slim(chest)
	var cloth := func(bone_y: float) -> Callable:
		return func(p: Vector3, half: float, zf: float, zb: float) -> Array:
			var u := clampf(p.x / maxf(half, 0.01), -1.0, 1.0)
			var behind := p.z < (zf + zb) * 0.5
			return c.pick(u * 5.4, row.call(p.y + bone_y), behind)
	var front: Callable = cloth.call(yc)
	if d.backpack and not (mine["slots"] as Dictionary).has("back"):   # лямки рюкзака — поверх одежды
		var strap := d.backpack_color.lerp(Color(0.16, 0.1, 0.24), 0.32)
		var plain := front
		front = func(p: Vector3, half: float, zf: float, zb: float) -> Array:
			return [strap, 0] if p.z > zf * 0.3 and absf(absf(p.x) - half * 0.55) < 0.024 else plain.call(p, half, zf, zb)
	_put(out, "chest", _shell(chest, 0.0, top, t, front, mat))
	_put(out, "spine", _shell(spine, 0.0, yc - ys, t, cloth.call(ys), mat))
	# рукава
	var arms := _arms(w, wd)
	if arms > 1 and not c.sf.is_empty():
		for sd: String in [".L", ".R"]:
			var y0 := HeroVox._bone_y(sk, "upper_arm" + sd).y
			var y1 := HeroVox._bone_y(sk, "forearm" + sd).y
			var y2 := HeroVox._bone_y(sk, "hand" + sd).y
			var end := y1 if arms == 2 else y2
			var rows: Array = c.sf.keys()
			var a: float = rows.min()
			var b: float = rows.max()
			var out_x := 1.0 if sd == ".L" else -1.0
			for q: Array in [["upper_arm" + sd, y0, y1], ["forearm" + sd, y1, y2]]:
				if arms == 2 and String(q[0]).begins_with("forearm"):
					continue
				var by: float = q[1]
				var paint := func(p: Vector3, half: float, zf: float, zb: float) -> Array:
					var r := lerpf(a, b, clampf((p.y + by - end) / maxf(y0 + half - end, 0.01), 0.0, 1.0))
					var s := c.sleeve(r)
					if s.is_empty():
						return [Color.MAGENTA, 0]
					var side := p.x * out_x > half * 0.45
					return [s[1] if side else (s[0] if p.z > (zf + zb) * 0.5 else s[2]), int(s[3])]
				var arm := _body(sk, d, mine, q[0])
				var up := _slim(arm).top() if String(q[0]).begins_with("upper") else 0.0
				_put(out, q[0], _shell(arm, float(q[2]) - by + 0.002, up, t, paint, mat, true))
	# полы: от пояса вниз
	var bottom := ys - (c.belt - float(c.low) + 0.5) * unit
	_flaps(out, hips, spine, c, wd, mat, ys - yh, minf(bottom - yh, -0.1), row, yh, t, d.cape)
	# ниже пояса к бёдрам сквозь тело ничего не торчит: таз закрыт полами
	if wd.hood and bare_head:
		var col := _main(w)
		_dress_head(out, sk, d, mat, _model("hood", {"B": col, "W": col.lightened(0.15), "G": col.darkened(0.3)}, "head"), def_of("hood"), mine)
	return skin

# верх плеч: самый высокий ряд, где тело ещё шире шеи
static func _shoulder(s: Slim) -> float:
	var wide := s.most(s.y0, s.top()).x
	for i in range(s.rows.size() - 1, -1, -1):
		if s.rows[i].x > wide * 0.5:
			return s.y0 + float(i + 1) * s.s
	return s.top()

# ткань поверх куска тела между высотами y0 и y1 (от кости), толщиной t кубиков. paint(точка, полуширина, перёд, зад) → [цвет, лишняя толщина]
static func _shell(parts: Array, y0: float, y1: float, t: int, paint: Callable, mat: Material, aside := false) -> ArrayMesh:
	if parts.is_empty():
		return null
	var sl := _slim(parts)
	var s := sl.s
	var full := {}
	for q: Dictionary in parts:
		var g: VoxGrid = q["g"]
		var half := g.w / 2 if g.w % 2 == 0 else 0
		for f in g.fill:
			if g.g[f] != 0:
				var p := g.pos(f % g.w, f / (g.w * g.w), (f / g.w) % g.w)
				full[Vector3i(roundi(p.x / s - 0.5), floori(p.y / s + 0.01), roundi(p.z / s - 0.5))] = true
	# у нечётной сетки середина кубика — в нуле, у чётной между кубиками
	var g0: VoxGrid = parts[0]["g"]
	var odd := g0.w % 2 == 1
	var yoff := fposmod(-g0.below, s)
	if odd:
		var f2 := {}
		for q: Dictionary in parts:
			var g: VoxGrid = q["g"]
			for f in g.fill:
				if g.g[f] != 0:
					var p := g.pos(f % g.w, f / (g.w * g.w), (f / g.w) % g.w)
					f2[Vector3i(roundi(p.x / s), floori(p.y / s + 0.01), roundi(p.z / s))] = true
		full = f2
	var off := Vector3(0.0 if odd else 0.5, 0.5, 0.0 if odd else 0.5)
	var a := floori(y0 / s + 0.3)
	var b := floori(y1 / s - 0.3)
	var out := {}
	for c: Vector3i in full:
		if c.y < a or c.y > b:
			continue
		var side := false
		for st: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if not full.has(c + st):
				side = true
				break
		var up := not full.has(c + Vector3i.UP)
		if not side and not up:
			continue
		var p := (Vector3(c) + off) * s
		var r := sl.at(p.y)
		var q: Array = paint.call(p, r.x, r.y, r.z)
		var n := t + int(q[1])
		if side:
			for dx in range(-n, n + 1):
				for dz in range(-n, n + 1):
					var e := c + Vector3i(dx, 0, dz)
					if dx * dx + dz * dz <= n * n + (1 if n > 1 else 0) and not full.has(e):
						# выступ (нашивка, пряжка) — только вперёд от своего места, соседей не закрывает
						if maxi(absi(dx), absi(dz)) > t and dx != 0 and dz != 0:
							continue
						if absi(dx) > t and not aside:   # вбок торчит только рукав
							continue
						if not out.has(e) or maxi(absi(dx), absi(dz)) < int(out[e][1]):
							out[e] = [q[0], maxi(absi(dx), absi(dz))]
		if up and c.y <= b:
			for i in range(1, t + 1):
				var e := c + Vector3i(0, i, 0)
				if not full.has(e) and not out.has(e):
					out[e] = [q[0], 9]
	var cells := {}
	for c: Vector3i in out:
		cells[c] = out[c][0]
	return mesh_of(cells, Vector3(-0.5 if odd else 0.0, 0.0, -0.5 if odd else 0.0) * s, Vector3.ONE * s, mat)

# полы одежды: кольцо от пояса вниз, поделённое на перёд и зад
static func _flaps(out: Dictionary, hips: Array, spine: Array, c: Cloth, wd: WornDef, mat: Material, y1: float, y0: float, row: Callable, yh: float, t: int, cape: bool) -> void:
	if y0 > y1 - 0.01:
		return
	var hs := _slim(hips)
	var sp := _slim(spine)
	var s := hs.s
	var top := floori(y1 / s + 0.5)
	var low := mini(floori(y0 / s), top - 1)
	var most := sp.at(0.0)
	var fr := {}
	var bk := {}
	var len := float(top - low)
	for iy in range(top - 1, low - 1, -1):
		var y := (float(iy) + 0.5) * s
		var r := hs.at(y)
		most = Vector3(maxf(most.x, r.x), maxf(most.y, r.y), minf(most.z, r.z))   # книзу не уже
		var k := float(top - iy) / maxf(len, 8.0)
		var grow := s * (float(t) + 0.2) + wd.flare * k * most.x * minf(1.0, len * s / 0.3)
		var hx := most.x + grow
		var zf := most.y + grow
		var zb := -most.z + grow
		var nx := ceili(hx / s)
		var nz := ceili(maxf(zf, zb) / s)
		for ix in range(-nx, nx):
			for iz in range(-nz, nz):
				var x := (float(ix) + 0.5) * s
				var z := (float(iz) + 0.5) * s
				var hz := zf if z > 0.0 else zb
				var q := pow(absf(x) / hx, 2.6) + pow(absf(z) / hz, 2.6)
				if q > 1.0:
					continue
				var inx := hx - s * (float(t) + 0.35)
				var inz := hz - s * (float(t) + 0.35)
				if pow(absf(x) / inx, 2.6) + pow(absf(z) / inz, 2.6) <= 1.0:
					continue
				var pk := c.pick(x / hx * 5.4, minf(row.call(y + yh), c.belt), z < 0.0)
				(fr if z > 0.0 else bk)[Vector3i(ix, iy, iz)] = pk[0]
				if int(pk[1]) > 0 and q > pow(1.0 - s * 1.2 / hz, 2.6) and absf(z) > hz * 0.5:
					(fr if z > 0.0 else bk)[Vector3i(ix, iy, iz + (1 if z > 0.0 else -1))] = pk[0]
	for q: Array in [[fr, true], [bk, false]]:
		if cape and not q[1]:
			continue   # сзади плащ
		var m := mesh_of(q[0], Vector3(0, -y1, 0), Vector3.ONE * s, mat)
		if m != null:
			out["flaps"].append([m, q[1], y1, clampf((y1 - y0 - 0.14) / 0.14, 0.12, 0.92)])   # короткий подол почти не отходит

# ───── ОБУВЬ ─────

static func _dress_feet(out: Dictionary, sk: Skeleton3D, d: HeroLookDef, mat: Material, w: Dictionary, mine: Dictionary) -> void:
	var m := _model(w["model"], w["ov"], "feet")
	var cells: Dictionary = m["cells"]
	if cells.is_empty():
		return
	var wd := def_of(w["model"])
	var pair := _pair(cells, m["lo"], m["hi"])
	for sd: String in [".L", ".R"]:
		var shoe: Dictionary = pair[1] if sd == ".L" else pair[0]
		var bare := _body(sk, d, mine, "foot" + sd)
		var foot := _slim(bare)
		var shin := _slim(_body(sk, d, mine, "shin" + sd))
		if foot.rows.is_empty() or shoe.is_empty():
			continue
		var lo := Vector3i.MAX
		var hi := Vector3i.MIN
		for c: Vector3i in shoe:
			lo = lo.min(c)
			hi = hi.max(c)
		# голенище: ряды выше ступни; его середина — над щиколоткой
		var leg_lo := Vector2(99, 99)
		var leg_hi := Vector2(-99, -99)
		var core_lo := 99
		var core_hi := -99
		for c: Vector3i in shoe:
			if c.y == lo.y + 1:      # ступня без крыльев и ласт
				core_lo = mini(core_lo, c.x)
				core_hi = maxi(core_hi, c.x)
		# по рядам от пятки вперёд, пока нет дырки: лягушка на носке и крылья сбоку — не голенище
		var cm := (core_lo + core_hi) / 2
		var backs: Array[int] = []
		var fronts: Array[int] = []
		for y in range(mini(lo.y + 5, hi.y - 1), hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				if shoe.has(Vector3i(cm - 1, y, z)) or shoe.has(Vector3i(cm + 1, y, z)):
					var e := z
					while shoe.has(Vector3i(cm - 1, y, e + 1)) or shoe.has(Vector3i(cm + 1, y, e + 1)):
						e += 1
					backs.append(z)
					fronts.append(e)
					break
		backs.sort()
		fronts.sort()
		if not backs.is_empty():
			leg_lo.y = backs[backs.size() / 2]
			leg_hi.y = fronts[fronts.size() / 2]
		var f := foot.most(foot.y0, foot.top())
		var wide := float(core_hi - core_lo + 1)
		var long := f.y - f.z
		var ank := sk.find_bone("foot" + sd)
		var gap := HeroVox._bone_y(sk, "shin" + sd) - HeroVox._bone_y(sk, "foot" + sd)   # от щиколотки до колена
		var ky := long * 1.05 / 12.0 * wd.size
		var tall := float(hi.y - lo.y + 1) * ky + foot.y0
		var calf := shin.most(-gap.y, minf(-gap.y + maxf(tall, 0.03), -gap.y * 0.15))
		var toe := _toes(bare)   # носок смотрит наружу: ширина — поперёк самой ступни, обувь поворачивается так же
		var kx := maxf(minf(f.x * 2.0, toe.y) * 1.06, calf.x * 2.0 + shin.s * 1.4) / wide * wd.size
		var leg_d := maxf(1.0, leg_hi.y - leg_lo.y + 1.0)
		var kz := clampf((calf.y - calf.z + shin.s * 1.4) / leg_d, long * 1.05 / 12.0, long * 1.4 / 12.0) * wd.size
		var cx := float(core_lo + core_hi + 1) * 0.5
		var cz := (leg_lo.y + leg_hi.y + 1.0) * 0.5
		var org := Vector3(-cx * kx, foot.y0 - float(lo.y) * ky + wd.up * long, (calf.y + calf.z) * 0.5 - cz * kz)
		var low := {}
		var high := {}
		for c: Vector3i in shoe:
			if org.y + (float(c.y) + 0.5) * ky > 0.03 and float(c.z) > leg_lo.y - 2.5:
				high[c] = shoe[c]
			else:
				var turn := roundi((org.z + (float(c.z) + 0.5) * kz) * toe.x / kx)
				low[Vector3i(c.x + turn, c.y, c.z)] = shoe[c]
		var k := Vector3(kx, ky, kz)
		_put(out, "foot" + sd, mesh_of(low, org, k, mat))
		_put(out, "shin" + sd, mesh_of(high, org - Vector3(0, gap.y, 0), k, mat))
		if ank >= 0:
			out["swap"]["foot" + sd] = []

# куда смотрит носок: [сдвиг вбок на метр вперёд, ширина ступни поперёк, м]
static func _toes(parts: Array) -> Vector2:
	var row := {}   # ряд вперёд → [левый край, правый край], м
	var s := 0.02
	for q: Dictionary in parts:
		var g: VoxGrid = q["g"]
		s = g.s
		for i: int in g.fill:
			if g.g[i] == 0:
				continue
			var p := g.pos(i % g.w, i / (g.w * g.w), (i / g.w) % g.w)
			var z := roundi(p.z / g.s * 2.0)
			var e: Vector2 = row.get(z, Vector2(9, -9))
			row[z] = Vector2(minf(e.x, p.x), maxf(e.y, p.x))
	if row.size() < 4:
		return Vector2(0, 9)
	var wide := 0.0
	var mz := 0.0
	var mx := 0.0
	for z: int in row:
		var e: Vector2 = row[z]
		wide = maxf(wide, e.y - e.x + s)
		mz += float(z) * s * 0.5 / row.size()
		mx += (e.x + e.y) * 0.5 / row.size()
	var a := 0.0
	var b := 0.0
	for z: int in row:
		var dz := float(z) * s * 0.5 - mz
		a += dz * ((row[z].x + row[z].y) * 0.5 - mx)
		b += dz * dz
	var k := a / maxf(b, 0.0001)
	return Vector2(k if absf(k) > 0.06 else 0.0, wide)

# пара из модели: [слева на картинке, справа]. Граница — пустой столбец, нет его — посередине. Одна обувка — вторая зеркалом
static func _pair(cells: Dictionary, lo: Vector3i, hi: Vector3i) -> Array:
	var n := {}
	for c: Vector3i in cells:
		n[c.x] = int(n.get(c.x, 0)) + 1
	var cut := (lo.x + hi.x) / 2
	var best := 1 << 30
	for x in range(lo.x + (hi.x - lo.x) / 4, hi.x - (hi.x - lo.x) / 4 + 1):
		var v := int(n.get(x, 0)) * 100 + absi(x * 2 - lo.x - hi.x)
		if v < best:
			best = v
			cut = x
	var a := {}
	var b := {}
	for c: Vector3i in cells:
		if c.x < cut:
			a[c] = cells[c]
		elif c.x > cut or int(n[c.x]) > 0:
			b[c] = cells[c]
	if hi.x - lo.x < 9:   # нарисована одна
		b = cells
		a = {}
		for c: Vector3i in cells:
			a[Vector3i(-c.x, c.y, c.z)] = cells[c]
	return [a, b]

# ───── ШЕЯ ─────

static func _dress_neck(out: Dictionary, sk: Skeleton3D, d: HeroLookDef, mat: Material, w: Dictionary, mine: Dictionary, over: Slim) -> void:
	var m := _model(w["model"], w["ov"], "amulet")
	var cells: Dictionary = m["cells"]
	if cells.is_empty():
		return
	var wd := def_of(w["model"])
	var parts := _body(sk, d, mine, "chest")
	var sl := _slim(parts)
	if sl.rows.is_empty():
		return
	var top := _shoulder(sl)
	var wide := sl.most(0.0, top)
	var sz: Vector3i = m["size"]
	var mid: Vector2 = m["mid"]
	var k := minf(wide.x * 1.05 / 13.0, top * 0.95 / float(sz.y)) * wd.size
	# поверхность груди: самый передний кубик в столбце
	var skin := {}
	for q: Dictionary in parts:
		var g: VoxGrid = q["g"]
		for f in g.fill:
			var p := g.pos(f % g.w, f / (g.w * g.w), (f / g.w) % g.w)
			var c := Vector2i(floori(p.x / sl.s), floori(p.y / sl.s))
			skin[c] = maxf(float(skin.get(c, -9.0)), p.z + g.s * 0.5)
	var lift := sl.s * float(def_of("").thick) + 0.001 if over != null else 0.001
	var y0 := top - float(sz.y) * k + wd.up * top
	var zmin := 99
	for c: Vector3i in cells:
		if c.y > sz.y / 2:
			zmin = mini(zmin, c.z)
	var fixed := {}
	var ref := -9.0
	for x in [-1, 0]:
		for y in range(0, int(top / sl.s)):
			ref = maxf(ref, float(skin.get(Vector2i(x, y), -9.0)))
	for c: Vector3i in cells:
		if c.y >= sz.y - 3 and absf(float(c.x) - mid.x) < 4.5:
			continue   # это цепочка сзади за шеей
		var x := (float(c.x) - mid.x) * k
		var y := y0 + (float(c.y) + 0.5) * k
		var z := float(skin.get(Vector2i(floori(x / sl.s), floori(y / sl.s)), -9.0))
		if z < -1.0:
			continue
		if float(c.y) < float(sz.y) * 0.45:   # подвеска не гнётся
			z = maxf(z, ref - sl.s * 0.5)
		fixed[Vector3i(c.x, c.y, roundi((z + lift) / k) + c.z - zmin)] = cells[c]
	_put(out, "chest", mesh_of(fixed, Vector3(-(mid.x + 0.5) * k, y0, 0.0), Vector3.ONE * k, mat))
