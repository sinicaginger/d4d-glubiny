@tool
class_name HeroParts
extends RefCounted
## СВОИ ЧАСТИ ГЕРОЯ ИЗ MAGICAVOXEL: файлы models/hero/<папка>/<имя>.vox (как рисовать — ЧАСТИ_ГЕРОЯ.md).
## Объекты в файле называются как кости (head, chest, forearm_L…) или hair — каждый вешается на свою кость и ходит с ней.
## Чего в файле нет, то остаётся встроенным. Выбор — поля own_* в HeroLookDef, рисует HeroVox.

const ROOT := "res://models/hero/"
const TEMPLATES := "res://models/hero/_templates/"
## папка → подпись. Файлы hat и back надеваются поверх, остальные заменяют встроенные части с тем же именем
const SLOTS := {"hair": "Причёска", "head": "Голова", "hat": "Головной убор", "body": "Тело", "arms": "Руки", "legs": "Ноги", "back": "За спиной"}
const OVER := ["hat", "back"]
const BONES := ["hips", "spine", "chest", "head", "upper_arm_l", "forearm_l", "hand_l", "thigh_l", "shin_l", "foot_l",
	"upper_arm_r", "forearm_r", "hand_r", "thigh_r", "shin_r", "foot_r"]
## Краски-метки: кубик такого цвета в игре красится в цвет из настроек героя. Порядок — как номера цветов в HeroVox
## (кожа, волосы, глаза, рубаха, отделка, штаны, сапоги, перчатки, пояс, белок, румянец, рот, рюкзак, скатка)
const KEYS := [Color8(242, 199, 159), Color8(154, 95, 61), Color8(67, 113, 181), Color8(179, 53, 66), Color8(219, 205, 151), Color8(83, 79, 107),
	Color8(97, 63, 41), Color8(137, 101, 49), Color8(111, 83, 71), Color8(238, 239, 233), Color8(241, 149, 151), Color8(151, 67, 71),
	Color8(121, 103, 59), Color8(71, 127, 113)]
const KEY_NAMES := ["кожа", "волосы", "глаза", "рубаха", "отделка", "штаны", "сапоги", "перчатки", "пояс", "белок глаза", "румянец", "рот", "рюкзак", "скатка"]
const TONES := 4   # светлее, ровно, темнее, ещё темнее

## пропорции, под которые рисуются части: из этого файла сделаны шаблоны и встроенные части рядом со своими
const FIT := "res://config/hero_template.tres"
const FIT_FIELDS := ["minimal", "shade", "head_sides", "head_bevel", "body_sides", "body_bevel", "limb_sides", "limb_bevel", "foot_bevel",
	"head_size", "torso_width", "torso_depth", "hips_width", "arm_thick", "leg_thick", "hand_size", "foot_size",
	"eye_gap", "eye_height", "eye_w", "eye_h", "eye_white", "mouth", "mouth_w", "blush", "hair_thick"]

static var _files := {}     # путь → [время файла, разобранный файл]
static var _meshes := {}    # отпечаток части и красок → ArrayMesh
static var _warned := {}

static func tone(c: Color, t: int) -> Color:
	return [c.lightened(0.22), c, c.darkened(0.2), c.darkened(0.4)][t]

static func key(kind: String) -> String:
	return "own_" + kind

# ───── файлы ─────

## имена своих частей в папке (без .vox). Файлы, что начинаются с «_», не показываются
static func list(slot: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(ROOT + slot)
	if d != null:
		for f in d.get_files():
			if f.to_lower().ends_with(".vox") and not f.begins_with("_"):
				out.append(f.get_basename())
	out.sort()
	return out

## подпись в игре: long_hair@25 → «Long hair»
static func title(nm: String) -> String:
	var s := nm.get_slice("@", 0).replace("_", " ").strip_edges()
	return s.left(1).to_upper() + s.substr(1)

static func path_of(slot: String, nm: String) -> String:
	return ROOT + slot + "/" + nm + ".vox"

static func used(d: HeroLookDef) -> Dictionary:
	var out := {}
	if d != null:
		for s: String in SLOTS:
			var nm := String(d.get(key(s)))
			if nm != "" and FileAccess.file_exists(path_of(s, nm)):
				out[s] = nm
			elif nm != "":
				_warn(path_of(s, nm), "нет такого файла, взята встроенная часть")
	return out

## отпечаток времени выбранных файлов: изменился — пора перестроить героя
static func stamp(d: HeroLookDef) -> int:
	var a := []
	if d != null:
		for s: String in SLOTS:
			var nm := String(d.get(key(s)))
			if nm != "":
				var p := path_of(s, nm)
				a.append([p, FileAccess.get_modified_time(p) if FileAccess.file_exists(p) else 0])
	return hash(a)

static func _warn(path: String, what: String) -> void:
	var k := path + what
	if not _warned.has(k):
		_warned[k] = true
		push_warning("Часть героя %s: %s" % [path, what])

# ───── разбор ─────

static func norm(s: String) -> String:
	return s.strip_edges().to_lower().replace(".", "_").replace(" ", "_").replace("-", "_")

# имя объекта → часть: hair, кость, или рука/нога без стороны (сторону решает место)
static func _piece(raw: String) -> String:
	var s := norm(raw)
	for b: String in BONES + ["hair", "upper_arm", "forearm", "hand", "thigh", "shin", "foot"]:
		if s == b or s.begins_with(b + "_"):
			return b
	return ""

# концы костей в кубиках: по ним ищется кость объекта без имени
static func _nearest(c: Vector3, piv: Dictionary, among: Array) -> String:
	var tip := {"hips": "", "spine": "chest", "chest": "head", "head": "", "upper_arm": "forearm", "forearm": "hand", "hand": "",
		"thigh": "shin", "shin": "foot", "foot": ""}
	var best := ""
	var bd := INF
	for b: String in among:
		var a := Vector3(piv[b])
		var side := b.right(2) if b.ends_with("_l") or b.ends_with("_r") else ""
		var t := String(tip[b.trim_suffix(side)])
		var e := a
		if t != "":
			e = Vector3(piv[t + side])
		elif b == "head":
			e = a + (a - Vector3(piv["chest"]))
		elif b.begins_with("hand"):   # кисть продолжает предплечье
			e = a + (a - Vector3(piv["forearm" + side])) * 0.5
		elif b.begins_with("foot"):   # ступня — вперёд и вниз от щиколотки
			e = a + Vector3(0, -0.2, 0.4) * a.distance_to(Vector3(piv["shin" + side]))
		var dd := c.distance_to(Geometry3D.get_closest_point_to_segment(c, a, e))
		if dd < bd:
			bd = dd
			best = b
	return best

## размер кубика файла, м: из имени (cat@25 — 25 мм) или общий own_voxel
static func voxel_of(nm: String, d: HeroLookDef) -> float:
	var mm := nm.get_slice("@", 1) if "@" in nm else ""
	return clampf(float(mm) * 0.001, 0.005, 0.2) if mm.is_valid_float() and float(mm) > 0.0 else d.own_voxel

# кости в покое, в кубиках: куда в сцене MagicaVoxel приходится сустав
static func pivots(sk: Skeleton3D, s: float) -> Dictionary:
	var out := {}
	for i in sk.get_bone_count():
		out[norm(sk.get_bone_name(i))] = Vector3i((sk.get_bone_global_rest(i).origin / s).round())
	return out

static func to_game(c: Vector3i) -> Vector3i:
	return Vector3i(c.x, c.z, -c.y - 1)

static func to_mv(c: Vector3i) -> Vector3i:
	return Vector3i(c.x, -c.z - 1, c.y)

## {"pieces": {часть: {Vector3i от сустава: номер цвета}}, "palette", "s", "id", "notes": [строки для проверки], "error"}
static func load_part(slot: String, nm: String, sk: Skeleton3D, d: HeroLookDef) -> Dictionary:
	var path := path_of(slot, nm)
	var s := voxel_of(nm, d)
	var piv := pivots(sk, s)
	var mt := FileAccess.get_modified_time(path)
	var id := hash([path, mt, s, piv])
	if _files.has(path) and int(_files[path][0]) == id:
		return _files[path][1]
	var out := {"pieces": {}, "palette": [], "s": s, "id": id, "notes": PackedStringArray(), "error": ""}
	_files[path] = [id, out]
	var v := VoxFile.read(path)
	if v.has("error"):
		out["error"] = v["error"]
		_warn(path, v["error"])
		return out
	out["palette"] = v["palette"]
	var notes: PackedStringArray = out["notes"]
	# суставы, с которыми рисовали (объекты _joint_<кость> из шаблона): часть не съедет, если потом поменять «Скелет»
	for o: Dictionary in v["objects"]:
		var on := norm(String(o["name"]))
		if on.begins_with("_joint_") and piv.has(on.trim_prefix("_joint_")) and not (o["cells"] as Dictionary).is_empty():
			piv[on.trim_prefix("_joint_")] = to_game((o["cells"] as Dictionary).keys()[0]) + Vector3i(0, 0, 1)
	var among: Array = {"arms": BONES.filter(func(b: String) -> bool: return "arm" in b or "hand" in b),
		"legs": BONES.filter(func(b: String) -> bool: return "thigh" in b or "shin" in b or "foot" in b),
		"body": BONES}.get(slot, ["head"] if slot != "back" else ["hips", "spine", "chest"])
	var pieces: Dictionary = out["pieces"]
	for o: Dictionary in v["objects"]:
		var on := String(o["name"]).strip_edges()
		if on.begins_with("_") or bool(o["hidden"]) or (o["cells"] as Dictionary).is_empty():
			continue
		var cells := {}
		var mid := Vector3.ZERO
		for c: Vector3i in o["cells"]:
			var g := to_game(c)
			cells[g] = int(o["cells"][c])
			mid += Vector3(g) + Vector3.ONE * 0.5
		mid /= float(cells.size())
		var p := _piece(on)
		if p == "" and String(o["group"]) != "" and not String(o["group"]).begins_with("_"):
			p = _piece(String(o["group"]))
		var how := "по имени"
		if p == "":
			how = "имени части нет, кость выбрана по месту"
			p = "hair" if slot == "hair" else _nearest(mid, piv, among)
		elif p in ["upper_arm", "forearm", "hand", "thigh", "shin", "foot"]:
			p += "_l" if mid.x >= 0.0 else "_r"
		if slot in OVER and p == "hair":
			p = "head"
		var at: Vector3i = piv["head" if p == "hair" else p]
		if not pieces.has(p):
			pieces[p] = {}
		for c: Vector3i in cells:
			pieces[p][c - at] = cells[c]
		notes.append("«%s» → %s, %d кубиков (%s)" % [on, p, cells.size(), how])
	# нарисована одна рука или нога — вторая зеркалом
	if not slot in OVER:
		for b: String in BONES:
			if not (b.ends_with("_l") or b.ends_with("_r")) or pieces.has(b):
				continue
			var twin := b.left(-1) + ("r" if b.ends_with("l") else "l")
			if pieces.has(twin):
				var m := {}
				for c: Vector3i in pieces[twin]:
					m[Vector3i(-c.x - 1, c.y, c.z)] = pieces[twin][c]
				out["mirror"] = (out.get("mirror", []) as Array) + [[b, m]]
		for q: Array in out.get("mirror", []):
			pieces[q[0]] = q[1]
			notes.append("%s — зеркало другой стороны" % q[0])
	if pieces.is_empty():
		out["error"] = "нет ни одной видимой части"
		_warn(path, out["error"])
	return out

## всё выбранное: {"own": {часть: [файл, имя части]}, "over": {кость: [[файл, имя части], …]}, "slots": {папка: имя}}
static func gather(sk: Skeleton3D, d: HeroLookDef) -> Dictionary:
	var u := used(d)
	var own := {}
	var over := {}
	for s: String in ["body", "head", "hair", "arms", "legs", "hat", "back"]:   # body может быть целым героем — папки после него важнее
		if not u.has(s):
			continue
		var part := load_part(s, u[s], sk, d)
		for p: String in part["pieces"]:
			if s in OVER:
				if not over.has(p):
					over[p] = []
				over[p].append([part, p])
			else:
				own[p] = [part, p]
	return {"own": own, "over": over, "slots": u}

## внешность для встроенных частей рядом со своими: цвета, одежда и «Скелет» — героя, пропорции — из FIT, кубик — как у файлов
static func fitted(d: HeroLookDef) -> HeroLookDef:
	var out := d.duplicate() as HeroLookDef
	var fit := load(FIT) as HeroLookDef if ResourceLoader.exists(FIT) else null
	if fit != null:
		for f: String in FIT_FIELDS:
			out.set(f, fit.get(f))
	var u := used(d)
	for s: String in ["body", "head", "hair", "arms", "legs", "hat", "back"]:
		if u.has(s):
			out.voxel = voxel_of(u[s], d)
			break
	if fit != null:
		_counts(out, fit.voxel / out.voxel)
	return out

# глаза, рот и толщина волос заданы в кубиках: кубик крупнее — кубиков меньше
static func _counts(d: HeroLookDef, k: float) -> void:
	for f: String in ["eye_w", "eye_h", "mouth_w", "hair_thick"]:
		d.set(f, maxi(1, roundi(float(d.get(f)) * k)))

# ───── сетка ─────

static func mesh(q: Array, cols: Array, mat: Material, shade: float) -> ArrayMesh:
	var part: Dictionary = q[0]
	var cells: Dictionary = part["pieces"][q[1]]
	if cells.is_empty():
		return null
	var pal := _paint(part["palette"], cols)
	var used_c := {}
	for c: Vector3i in cells:
		used_c[cells[c]] = true
	var sig := [part["id"], q[1], shade, mat.get_instance_id() if mat != null else 0]
	for i: int in used_c:
		sig.append((pal[i] as Color).to_rgba32())
	var h := hash(sig)
	if _meshes.has(h):
		return _meshes[h]
	if _meshes.size() > 200:
		_meshes.clear()
	var s: float = part["s"]
	var lo := Vector3i.MAX
	var hi := Vector3i.MIN
	for c: Vector3i in cells:
		lo = lo.min(c)
		hi = hi.max(c)
	var w := maxi(hi.x - lo.x, hi.z - lo.z) + 1
	var ht := hi.y - lo.y + 1
	var g := PackedByteArray()
	g.resize(w * w * ht)
	var fl := PackedInt32Array()
	var cc := {}
	for c: Vector3i in cells:
		var r := c - lo
		var i := (r.y * w + r.z) * w + r.x
		g[i] = 1
		fl.append(i)
		var col: Color = pal[cells[c]]
		cc[i] = VoxGrid._shade(col, r.x * 7 + r.y, r.z * 5 - r.y, cells[c], shade) if shade > 0.0 else col
	var m := VoxGrid.greedy(g, fl, w, ht, s, Vector3(lo) * s, cc, false, mat, 0.08, 0.05, 0.35, 0.0, true)
	_meshes[h] = m
	return m

# палитра файла, где краски-метки заменены цветами героя
static func _paint(pal: Array, cols: Array) -> Array:
	var keys := {}
	for k in KEYS.size():
		for t in TONES:
			keys[tone(KEYS[k], t).to_rgba32()] = tone(cols[k + 1], t)
	var out := []
	for c: Color in pal:
		out.append(keys.get(c.to_rgba32(), c))
	return out

# ───── шаблоны ─────

## палитра шаблонов: сначала краски-метки (по 4 оттенка), потом обычные цвета
static func palette() -> Array:
	var out: Array = [Color.BLACK]
	for k: Color in KEYS:
		for t in TONES:
			out.append(_c8(tone(k, t)))
	for i in 8:
		out.append(_c8(Color.from_hsv(0.0, 0.0, float(i) / 7.0)))
	for r in 23:
		var hue := float(r % 12) / 12.0
		for i in 8:
			var v := float(i) / 7.0
			out.append(_c8(Color.from_hsv(hue, lerpf(0.85, 0.25, v) if r < 12 else lerpf(0.45, 0.12, v), lerpf(0.25, 1.0, v))))
	while out.size() < 256:
		out.append(_c8(Color(0.5, 0.5, 0.5)))
	return out

static func _c8(c: Color) -> Color:
	return Color8(c.r8, c.g8, c.b8)

## шаблоны из внешности d (обычно FIT) с кубиком s (м) — в папку dir. Возвращает имена файлов
static func make_templates(sk: Skeleton3D, d: HeroLookDef, s: float, dir := TEMPLATES) -> PackedStringArray:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var look := d.duplicate() as HeroLookDef
	for k: String in SLOTS:
		look.set(key(k), "")
	_counts(look, look.voxel / s)
	look.voxel = s
	look.minimal = false
	look.backpack = false
	look.cape = false
	if look.hair_style == 0:
		look.hair_style = 1
	HeroVox.skeleton(sk, look)
	var piv := pivots(sk, s)
	var all := {}   # часть → кубики сцены
	for p: String in BONES + ["hair"]:
		var g := HeroVox.piece_grid(sk, p, look)
		all[p] = _scene_cells(g, piv["head" if p == "hair" else p])
	look.backpack = true
	look.bedroll = false
	var bag := _scene_cells(HeroVox.piece_grid(sk, "pack", look), piv["chest"])
	var hs := look.head_size / s
	var hat := {}
	var top := -1000
	for c: Vector3i in all["hair"]:
		top = maxi(top, c.z)
	var rx := int(ceil(hs.x * 0.5)) + 3
	var rz := int(ceil(hs.z * 0.5)) + 3
	for x in range(-rx, rx):
		for y in range(-rz, rz):
			hat[Vector3i(x, y, top + 1)] = 8 * TONES + 2   # плоская заготовка цвета пояса
	var pal := palette()
	var body := ["hips", "spine", "chest"]
	var left := func(a: Array) -> Array: return a.map(func(b: String) -> String: return b + "_l")
	var arms: Array = left.call(["upper_arm", "forearm", "hand"])
	var legs: Array = left.call(["thigh", "shin", "foot"])
	var done := PackedStringArray()
	var mm := "@%s" % String.num(s * 1000.0, 1).trim_suffix(".0")
	for q: Array in [["whole_hero", BONES + ["hair"], []], ["hair", ["hair"], ["head"]], ["head", ["head"], ["chest"]],
			["body", body, ["head"] + arms + legs], ["arms", arms, body], ["legs", legs, body],
			["hat", [], ["head", "hair"]], ["back", [], body + ["head"]]]:
		var objs: Array = []
		var file := String(q[0]) + mm
		for p: String in q[1]:
			objs.append(_obj(_nice(p), all[p], s, false))
		if q[0] == "hat":
			objs.append(_obj("head", hat, s, false))
		elif q[0] == "back":
			objs.append(_obj("chest", bag, s, false))
		for p: String in q[2]:
			objs.append(_obj("_guide_" + _nice(p), all[p], s, false))
		for b: String in BONES:   # сустав: кубик, у которого угол — точка вращения
			objs.append({"name": "_joint_" + _nice(b), "hidden": true, "lo": to_mv(piv[b] + Vector3i(0, 0, -1)), "size": Vector3i.ONE,
				"cells": {to_mv(piv[b] + Vector3i(0, 0, -1)): 3 * TONES + 2}})
		if VoxFile.write(dir.path_join(file + ".vox"), objs, pal) == OK:
			done.append(file + ".vox")
	return done

static func _nice(p: String) -> String:
	return p.left(-1) + p.right(1).to_upper() if p.ends_with("_l") or p.ends_with("_r") else p

static func _scene_cells(g: VoxGrid, at: Vector3i) -> Dictionary:
	var out := {}
	var y0 := -int(round(g.below / g.s))
	for i in g.fill:
		if g.g[i] == 0:
			continue
		var c := Vector3i(i % g.w - g.w / 2, i / (g.w * g.w) + y0, (i / g.w) % g.w - g.w / 2)
		out[to_mv(c + at)] = (int(g.g[i]) - 1) * TONES + 2
	return out

# объект с запасом пустого холста вокруг: есть куда дорисовывать
static func _obj(nm: String, cells: Dictionary, s: float, hidden: bool) -> Dictionary:
	var lo := Vector3i.MAX
	var hi := Vector3i.MIN
	for c: Vector3i in cells:
		lo = lo.min(c)
		hi = hi.max(c)
	var pad := 0 if nm.begins_with("_") else int(ceil((0.35 if nm == "hair" else 0.14) / s))
	lo -= Vector3i.ONE * pad
	hi += Vector3i.ONE * pad
	return {"name": nm, "hidden": hidden, "lo": lo, "size": (hi - lo + Vector3i.ONE).clamp(Vector3i.ONE, Vector3i.ONE * 256), "cells": cells}

## отчёт о выбранных частях — строки для окна Output
static func report(sk: Skeleton3D, d: HeroLookDef) -> PackedStringArray:
	_warned.clear()
	_files.clear()
	var out := PackedStringArray()
	for s: String in SLOTS:
		var nm := String(d.get(key(s)))
		if nm == "":
			out.append("%s: встроенное. Своих файлов в models/hero/%s: %d" % [SLOTS[s], s, list(s).size()])
			continue
		if not FileAccess.file_exists(path_of(s, nm)):
			out.append("%s: ОШИБКА — нет файла %s" % [SLOTS[s], path_of(s, nm)])
			continue
		var p := load_part(s, nm, sk, d)
		out.append("%s: %s, кубик %s мм" % [SLOTS[s], nm, String.num(float(p["s"]) * 1000.0, 1)])
		if String(p["error"]) != "":
			out.append("   ОШИБКА — " + String(p["error"]))
		for n: String in p["notes"]:
			out.append("   " + n)
	return out
