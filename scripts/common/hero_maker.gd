@tool
class_name HeroMaker
extends RefCounted
## АНИМЕ-ГЕРОЙ ИЗ ЧАСТЕЙ: тело, лицо, чёлка, затылок, хвостики, ушки, одежда — отдельные файлы models/hero_maker/*.part, краски — *.tex.
## Что выбрано — поля mk_* во внешности героя (HeroLookDef), их показывает окно создания (scripts/ui/hero_maker_panel.gd).
## Собранное отдаётся VrmHero в том же виде, что и герой из файла: скелет, качание волос, моргание, надетые вещи работают одинаково.
## Все файлы сделаны из моделей VRoid Project, отданных авторами в CC0, и своих вещей: models/hero_maker/ПРОЧТИ.md, сборка — tools/vroid/maker.

const DIR := "res://models/hero_maker/"
const NAME := "Свой герой"          ## так он зовётся в списке героев (HeroLookDef.doll, config/anime.tres → hero)

## что меняет раса (поле mk_race): ушки, глаза, кожа и краски. Остальное — причёска, одежда, рост — остаётся своим
const RACES := [
	{"mk_race": 0, "mk_ears": 4},
	{"mk_race": 1, "mk_ears": 5, "mk_eye_shape": 6, "mk_brow": 5, "mk_iris": 4, "mk_smile": -0.35, "mk_face": -0.7, "mk_skin": Color("8d93bd"), "mk_eyes": Color("e0324a"), "mk_hair": Color("e6e8f4"),
		"mk_cloth": Color("33204a"), "mk_cloth2": Color("6d6f8c"), "mk_low": Color("1e1a28"), "mk_legs": Color("1d1826"), "mk_leather": Color("33293a"), "mk_scarf": Color("5a2140")}]

const FRONT := ["soft", "wild", "tails", "bob", "round", "long"]                 # чёлки: файл hair_<имя>, сетка front
const BACK := ["bob", "round", "soft", "wild", "tails", "long"]                  # затылок: сетка back
const EXTRA := ["", "tails", "long", "round"]                                    # добавка: сетка extra
const IRIS := ["clear", "deep", "star", "ring", "cat"]
# форма глаз: ширина, высота, наклон (внешний угол вверх), прищур сверху, опущенный внешний угол
const EYES := [[1.0, 1.0, 0.0, 0.0, 0.0], [1.04, 0.94, 0.10, 0.10, 0.0], [1.06, 0.88, 0.22, 0.16, 0.0], [1.02, 1.0, -0.10, 0.04, 0.12], [1.05, 0.80, 0.04, 0.34, 0.0], [0.96, 1.10, 0.0, 0.0, 0.0],
	[1.20, 0.62, 0.38, 0.50, 0.0, 0.76], [1.14, 0.78, 0.30, 0.44, 0.0, 0.82]]      # последние две — злодейские; шестое число — радужка мельче глаза
# одежда: файл <пол>_<имя>. Верх, низ, обувь
const TOPS := {"girl": ["", "corset", "vest", "dress"], "boy": ["", "shirt", "jacket", "robe"]}
const LOWS := {"girl": ["", "shorts", "skirt"], "boy": ["", "pants", "breeches"]}
const FEET := {"girl": ["", "boots", "loafers", "shoes"], "boy": ["", "boots", "loafers"]}
# что из тела закрыто вещью: там кожа чуть утоплена, чтобы не проступала
const UNDER := {"corset": ["torso"], "vest": ["torso", "uparm"], "dress": ["torso", "uparm", "loarm"], "shirt": ["torso", "uparm", "loarm"], "jacket": ["torso", "uparm", "loarm"], "robe": ["torso", "uparm", "loarm"],
	"shorts": ["torso"], "skirt": [], "pants": ["torso", "thigh", "shin"], "breeches": ["torso"], "boots": ["shin"], "loafers": [], "shoes": []}
# острые уши: длина, вверх, назад, ширина — светлые и тёмные
const ELF := {4: [0.150, 0.50, 0.42, 0.034], 5: [0.205, 0.36, 0.55, 0.034]}
const TUCK := 0.007
# до какой высоты вещь закрывает торс: от плечевого сустава (верх) или от поясницы (низ), м. Выше кожа голая — её не трогаем
const NECKLINE := {"corset": -0.105, "vest": -0.03}
# брови: толщина, наклон (внутренний край вниз), выше, длина
const BROWS := [[1.0, 0.0, 0.0, 1.0], [0.65, 0.0, 0.001, 1.0], [2.1, 0.04, 0.0, 0.94], [1.1, -0.22, 0.002, 0.92], [1.5, 0.20, -0.002, 1.0], [1.35, 0.36, -0.004, 1.06]]

static var _files := {}      # файл → разобранный
static var _tex := {}
static var _made := {}       # форма → собранная модель (держим несколько последних)
static var _order: Array[String] = []

static func ready() -> bool:
	return FileAccess.file_exists(DIR + "girl.part")

static func reset() -> void:
	_files.clear()
	_tex.clear()

# ───── файлы ─────

static func tex(nm: String) -> ImageTexture:
	if not _tex.has(nm):
		var im := Image.new()
		if im.load_webp_from_buffer(FileAccess.get_file_as_bytes(DIR + nm + ".tex")) != OK:
			push_warning("Нет краски героя: " + nm)
			return null
		im.generate_mipmaps()
		_tex[nm] = ImageTexture.create_from_image(im)
	return _tex[nm]

# {sk: скелет, mesh: {имя: [поверхность…]}, ext: своё из файла}; поверхность — {a: массивы, b: формы, m: материал, bones: имена костей}
static func file(nm: String) -> Dictionary:
	if _files.has(nm):
		return _files[nm]
	var o := {}
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	st.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_EMBED_AS_UNCOMPRESSED
	var path := DIR + nm + ".part"
	if FileAccess.file_exists(path) and doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", st) == OK:
		var root := doc.generate_scene(st)
		var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
		var rest := {}
		for i in sk.get_bone_count():
			var p := sk.get_bone_parent(i)
			rest[sk.get_bone_name(i)] = [sk.get_bone_name(p) if p >= 0 else "", sk.get_bone_rest(i), sk.get_bone_global_rest(i)]
		var meshes := {}
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var l := []
			var names := PackedStringArray()
			for i in mi.skin.get_bind_count():
				names.append(mi.skin.get_bind_name(i) if mi.skin.get_bind_name(i) != &"" else sk.get_bone_name(mi.skin.get_bind_bone(i)))
			for i in mi.mesh.get_surface_count():
				var j := st.materials.find(mi.mesh.surface_get_material(i))
				var jm: Dictionary = st.json["materials"][j] if j >= 0 else {}
				if String(jm.get("name", "")).begins_with("Null"):
					continue
				l.append({"a": mi.mesh.surface_get_arrays(i), "b": mi.mesh.surface_get_blend_shape_arrays(i), "bones": names, "n": String(jm.get("name", "")), "j": j, "st": st,
					"blend": String(jm.get("alphaMode", "OPAQUE")) == "BLEND"})
			if not l.is_empty():
				meshes[String(mi.name)] = l
		o = {"rest": rest, "mesh": meshes, "ext": st.json.get("extras", {}), "st": st}
		root.free()
	else:
		push_warning("Не читается часть героя: " + path)
	_files[nm] = o
	return o

# ───── сборка ─────

static func bones_map() -> Dictionary:
	var o := {"hips": "J_Bip_C_Hips", "spine": "J_Bip_C_Spine", "chest": "J_Bip_C_Chest", "upperChest": "J_Bip_C_UpperChest", "neck": "J_Bip_C_Neck", "head": "J_Bip_C_Head"}
	for s: Array in [["left", "L"], ["right", "R"]]:
		for b in ["Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot"]:
			o[s[0] + b] = "J_Bip_%s_%s" % [s[1], b]
		o[s[0] + "Toes"] = "J_Bip_%s_ToeBase" % s[1]
		for f in ["Thumb", "Index", "Middle", "Ring", "Little"]:
			for i in 3:
				o[s[0] + f + ["Proximal", "Intermediate", "Distal"][i]] = "J_Bip_%s_%s%d" % [s[1], f, i + 1]
	return o

static func _pick(l: Array, i: int) -> Variant:
	return l[clampi(i, 0, l.size() - 1)]

## собрать по внешности. Ответ — как у VrmHero._load
static func src(d: HeroLookDef) -> Dictionary:
	var sex := "girl" if d.mk_sex == 0 else "boy"
	var geo := [sex, d.mk_build, d.mk_head, d.mk_front, d.mk_back, d.mk_extra, d.mk_ears, d.mk_tail, d.mk_eye_shape, d.mk_eye_size, d.mk_brow, d.mk_face, d.mk_smile,
		d.mk_top, d.mk_bottom, d.mk_shoes, d.mk_neck, d.mk_belts, d.mk_bracers]
	var key := str(geo)
	if not _made.has(key):
		var o := _assemble(d, sex)
		if o.is_empty():
			return {}
		o["stamp"] = hash(key)
		_made[key] = o
		_order.append(key)
		if _order.size() > 6:
			var old: Dictionary = _made[_order[0]]
			_made.erase(_order[0])
			_order.remove_at(0)
			(old["sk"] as Node).free()
	var r: Dictionary = _made[key]
	r["tall"] = VrmHero.TALL * d.mk_height
	_paint(r["mats"], d)
	return r

static func _assemble(d: HeroLookDef, sex: String) -> Dictionary:
	var base := file(sex)
	if base.is_empty():
		return {}
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	var top: String = _pick(TOPS[sex], d.mk_top)
	var low: String = _pick(LOWS[sex], d.mk_bottom) if top != "dress" else ""
	var foot: String = _pick(FEET[sex], d.mk_shoes)
	var wear: Array = []      # [файл, место, какие сетки не брать]
	var no := PackedStringArray() if d.mk_belts else PackedStringArray(["Belts", "Sash"])
	no.append("Neck")
	if top != "":
		wear.append([sex + "_" + top, "Tops", no])
	if low != "":
		wear.append([sex + "_" + low + ("_tuck" if low == "pants" and foot == "boots" else ""), "Bottoms", no])
	if foot != "":
		wear.append([sex + "_" + foot, "Shoes", no])
	if d.mk_neck == 1:
		wear.append([sex + "_scarf", "Scarf", PackedStringArray()])
	elif d.mk_neck == 2:
		wear.append([sex + "_choker", "Scarf", PackedStringArray()])
	if d.mk_bracers and top != "robe":
		wear.append([sex + "_bracers", "Bracers", PackedStringArray()])
	if d.mk_tail > 0:
		wear.append([sex + "_tail" + str(d.mk_tail), "Tail", PackedStringArray()])
	if d.mk_ears in [1, 2, 3]:
		wear.append([sex + "_ears" + str(d.mk_ears), "Ears", PackedStringArray()])
	# подошва стоит на земле
	var y := 9.0
	var shod: Dictionary = file(sex + "_" + foot).get("mesh", {}) if foot != "" else {}
	for q: Array in (base["mesh"] if shod.is_empty() else shod).values():
		for s: Dictionary in q:
			for p: Vector3 in s["a"][Mesh.ARRAY_VERTEX]:
				y = minf(y, p.y)
	var fit := _body_fit(base["rest"], d, y)
	for b: String in base["rest"]:
		_bone(sk, b, base["rest"], fit)
	var o := {"sk": sk, "bones": bones_map(), "old": true, "blink": [], "springs": [], "mats": {}}
	var mats: Dictionary = o["mats"]
	var hid := {}
	var up_y: float = (base["rest"]["J_Bip_L_UpperArm"][2] as Transform3D).origin.y
	var low_y: float = (base["rest"]["J_Bip_C_Spine"][2] as Transform3D).origin.y + 0.03
	for q in [top, low, foot]:
		for r: String in UNDER.get(q, []):
			var lim: float = 9.0 if r != "torso" else (low_y if q == low else up_y + NECKLINE.get(q, 9.0))
			hid[r] = maxf(hid.get(r, 0.0), lim)
	var seam := {}      # края открытой кожи: там утопленная сходится с ней без щели
	for nm: String in base["mesh"]:
		for s: Dictionary in base["mesh"][nm]:
			if not hid.keys().any(func(r: String) -> bool: return "Body_%s_" % r in s["n"]):
				for p: Vector3 in s["a"][Mesh.ARRAY_VERTEX]:
					seam[p.snappedf(0.0005)] = true
	for nm: String in base["mesh"]:
		if nm.begins_with("Face"):
			_put(sk, "Face", _face(base["mesh"][nm], d), base["rest"], fit, mats, "", {})
			o["blink"].append(["Face", 0])
			if ELF.has(d.mk_ears):
				_elf(sk, base, fit, mats, ELF[d.mk_ears])
		else:
			var body: Array = (base["mesh"][nm] as Array).filter(func(s: Dictionary) -> bool: return foot != "boots" or not "foot" in s["n"])
			_put(sk, "Body", body, base["rest"], fit, mats, "", hid, seam)
	for q: Array in [["front", _pick(FRONT, d.mk_front)], ["back", _pick(BACK, d.mk_back)], ["extra", _pick(EXTRA, d.mk_extra)]]:
		if q[1] == "":
			continue
		var f := file("hair_" + String(q[1]))
		if f.is_empty() or not f["mesh"].has(q[0]):
			continue
		var h := _hair_fit(f, sex, fit)
		for b: String in f["rest"]:
			_bone(sk, b, f["rest"], h)
		_put(sk, "Hair_" + q[0], f["mesh"][q[0]], f["rest"], h, mats, "hair", {})
		_sway(o, f)
	for q: Array in wear:
		var f := file(q[0])
		if f.is_empty():
			continue
		for b: String in f["rest"]:
			_bone(sk, b, f["rest"], fit)
		for nm: String in f["mesh"]:
			var l: Array = (f["mesh"][nm] as Array).filter(func(s: Dictionary) -> bool: return not String(s["n"]).get_slice("_", 0) in q[2])
			if top == "corset" and low == "skirt" and q[1] == "Tops":
				l = _above(l, _top_y(file(sex + "_skirt")) + 0.006)
			if not l.is_empty():
				_put(sk, "%s_%s" % [q[1], nm.validate_node_name()], l, f["rest"], fit, mats, q[1], {})
				if q[1] == "Tops" or q[1] == "Bottoms" and low in ["pants", "breeches"]:
					sk.get_child(-1).set_meta("top", top if q[1] == "Tops" else low)      # как прятать под курткой и бронёй — AnimeGear
		_sway(o, f)
	sk.reset_bone_poses()
	return o

static func _top_y(f: Dictionary) -> float:
	var y := 0.0
	for l: Array in f["mesh"].values():
		for s: Dictionary in l:
			for p: Vector3 in s["a"][Mesh.ARRAY_VERTEX]:
				y = maxf(y, p.y)
	return y

# верх, заправленный в юбку: треугольники ниже её пояса не нужны
static func _above(l: Array, y: float) -> Array:
	var out := []
	for s: Dictionary in l:
		if not "_CLOTH" in String(s["n"]).to_upper():
			out.append(s)
			continue
		var v: PackedVector3Array = s["a"][Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = s["a"][Mesh.ARRAY_INDEX]
		var n := PackedInt32Array()
		for i in range(0, ix.size(), 3):
			if v[ix[i]].y > y or v[ix[i + 1]].y > y or v[ix[i + 2]].y > y:
				n.append_array(ix.slice(i, i + 3))
		if n.is_empty():
			continue
		var c := s.duplicate()
		c["a"] = (s["a"] as Array).duplicate()
		c["a"][Mesh.ARRAY_INDEX] = n
		out.append(c)
	return out

static func _sway(o: Dictionary, f: Dictionary) -> void:
	for s: Array in f["ext"].get("springs", []):
		if not o["springs"].any(func(x: Array) -> bool: return x[0] == s[0]):
			o["springs"].append(s)

# посадка: у каждой кости своё преобразование точек. Кость волос, шарфа или хвоста едет за той костью тела, на которой растёт
static func _of(fit: Dictionary, rest: Dictionary, b: String) -> Transform3D:
	while not fit.has(b):
		b = rest[b][0] if rest.has(b) else "J_Bip_C_Head"
		if b == "":
			return fit["J_Bip_C_Hips"]
	return fit[b]

# кость из файла части — на место, куда её сажает посадка
static func _bone(sk: Skeleton3D, b: String, rest: Dictionary, fit: Dictionary) -> void:
	if sk.find_bone(b) >= 0:
		return
	var up: String = rest[b][0]
	if up != "":
		_bone(sk, up, rest, fit)
	var i := sk.add_bone(b)
	var g: Transform3D = rest[b][2]
	g.origin = _of(fit, rest, b) * g.origin
	var p := sk.find_bone(up) if up != "" else -1
	sk.set_bone_parent(i, p)
	sk.set_bone_rest(i, sk.get_bone_global_rest(p).affine_inverse() * g if p >= 0 else g)

# посадка волос: череп своей модели → череп героя
static func _hair_fit(f: Dictionary, sex: String, body: Dictionary) -> Dictionary:
	var k: Array = f["ext"]["fit"][sex]
	return {"J_Bip_C_Head": (body["J_Bip_C_Head"] as Transform3D) * Transform3D(Basis.from_scale(Vector3(k[0], k[1], k[2])), Vector3(k[3], k[4], k[5]))}

# посадка тела: телосложение, голова, подошва на земле
static func _body_fit(rest: Dictionary, d: HeroLookDef, ground: float) -> Dictionary:
	var down := Transform3D(Basis.IDENTITY, Vector3(0, -ground, 0))
	var at := func(b: String) -> Vector3: return (rest[b][2] as Transform3D).origin
	var k := d.mk_build
	var o := {}
	for b: String in rest:
		if not b.begins_with("J_Bip"):
			continue
		var c: Vector3 = at.call(b)
		var t := Transform3D.IDENTITY
		var side := signf(c.x) if absf(c.x) > 0.01 else 0.0
		if "Shoulder" in b or "Arm" in b or "Hand" in b or "Thumb" in b or "Index" in b or "Middle" in b or "Ring" in b or "Little" in b:
			var g := 1.0 + k * (0.14 if "Arm" in b else (0.06 if "Shoulder" in b else 0.03))
			t = Transform3D(Basis.IDENTITY, Vector3(side * absf(at.call("J_Bip_L_UpperArm").x) * 0.08 * k, 0, 0)) * _about(c, Vector3(1, g, g))
		elif "Leg" in b or "Foot" in b or "Toe" in b:
			var g := 1.0 + k * (0.13 if "Leg" in b else 0.03)
			t = Transform3D(Basis.IDENTITY, Vector3(side * absf(at.call("J_Bip_L_UpperLeg").x) * 0.10 * k, 0, 0)) * _about(c, Vector3(g, 1, g))
		elif b == "J_Bip_C_Head":
			t = _about(c, Vector3.ONE * d.mk_head)
		elif b == "J_Bip_C_Neck":
			t = _about(c, Vector3(1.0 + 0.06 * k, 1, 1.0 + 0.06 * k))
		else:
			t = _about(Vector3(0, c.y, c.z), Vector3(1.0 + 0.10 * k, 1, 1.0 + 0.09 * k))
		o[b] = down * t
	return o

static func _about(c: Vector3, s: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(s), c - c * s)

# сетка части — на скелет героя
static func _put(sk: Skeleton3D, nm: String, list: Array, rest: Dictionary, fit: Dictionary, mats: Dictionary, kind: String, hid: Dictionary, seam := {}) -> void:
	var mesh := ArrayMesh.new()
	mesh.resource_name = nm
	var morph := not (list[0]["b"] as Array).is_empty()
	if morph:
		mesh.add_blend_shape("blink")
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for q: Dictionary in list:
		var a: Array = (q["a"] as Array).duplicate()
		var names: PackedStringArray = q["bones"]
		var to := PackedInt32Array()
		var how: Array[Transform3D] = []
		for n in names:
			to.append(maxi(sk.find_bone(n), 0))
			how.append(_of(fit, rest, n))
		var bi: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var nb := PackedInt32Array()
		nb.resize(bi.size())
		for i in bi.size():
			nb[i] = to[bi[i]]
		a[Mesh.ARRAY_BONES] = nb
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for r: String in hid:
			if "Body_%s_" % r in q["n"]:
				var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				v = v.duplicate()
				for i in v.size():
					if not seam.has(v[i].snappedf(0.0005)):
						v[i] -= nn[i] * TUCK * clampf((hid[r] - v[i].y) / 0.02, 0.0, 1.0)
		if how.all(func(t: Transform3D) -> bool: return t == how[0]) or morph or kind == "hair":
			var one := _of(fit, rest, "J_Bip_C_Head") if morph or kind == "hair" else how[0]
			v = one * v
		else:
			var per := bi.size() / maxi(v.size(), 1)
			var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var out := PackedVector3Array()
			out.resize(v.size())
			for i in v.size():
				var p := Vector3.ZERO
				var sum := 0.0
				for k in range(i * per, i * per + per):
					var x := w[k]
					if x > 0.0:
						p += how[bi[k]] * v[i] * x
						sum += x
				out[i] = p / sum if sum > 0.0 else v[i]
			v = out
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_TANGENT] = null
		var bl := []
		if morph:
			var b: Array = (q["b"] as Array)[0]
			var bb := []
			bb.resize(Mesh.ARRAY_MAX)
			bb[Mesh.ARRAY_VERTEX] = _of(fit, rest, "J_Bip_C_Head") * (b[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			bb[Mesh.ARRAY_NORMAL] = b[Mesh.ARRAY_NORMAL]
			bl = [bb]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, bl)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _material(q, mats, kind))
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	sk.add_child(mi)
	mi.skeleton = NodePath("..")

# ───── лицо ─────

static func _mid(list: Array, what: String) -> Vector3:     # середина правого (x > 0) элемента
	for q: Dictionary in list:
		if what in q["n"]:
			var a := Vector3(9, 9, 9)
			var b := -a
			for p: Vector3 in q["a"][Mesh.ARRAY_VERTEX]:
				if p.x > 0.0:
					a = a.min(p)
					b = b.max(p)
			return (a + b) * 0.5
	return Vector3.ZERO

static func _face(list: Array, d: HeroLookDef) -> Array:
	var eye := _mid(list, "EyeIris")
	var brow := _mid(list, "FaceBrow")
	var e: Array = _pick(EYES, d.mk_eye_shape)
	var br: Array = _pick(BROWS, d.mk_brow)
	var size := d.mk_eye_size
	var out := []
	for q: Dictionary in list:
		if "EyeExtra" in q["n"]:
			continue
		var iris: bool = "EyeIris" in q["n"] or "EyeHighlight" in q["n"]
		var isb: bool = "FaceBrow" in q["n"]
		var f := func(p: Vector3) -> Vector3:
			var s := 1.0 if p.x > 0.0 else -1.0
			var r := p
			if p.z < eye.z + 0.09:      # только лицо спереди
				var x := p.x * s - eye.x
				var y := p.y - eye.y
				if isb:
					var bx := p.x * s - brow.x
					var by := p.y - brow.y
					r.x = s * (brow.x + bx * br[3])
					r.y = brow.y + by * br[0] + bx * br[1] + br[2] + (size - 1.0) * 0.012
				else:
					var k := exp(-pow(pow(x / 0.034, 2.0) + pow(y / 0.029, 2.0), 1.6))
					if iris:
						var ir: float = size * (e[5] if e.size() > 5 else 1.0)
						r.x += s * x * (ir - 1.0) * 0.9
						r.y += y * (ir - 1.0) - (0.0022 if e.size() > 5 else 0.0)
					else:
						r.x += s * x * k * (e[0] * lerpf(1.0, size, 0.8) - 1.0)
						var up := maxf(y, 0.0)
						r.y += k * (y * (e[1] * size - 1.0) + x * e[2] * 0.55 - up * e[3] * 0.8 - maxf(x, 0.0) * e[4])
			if ELF.has(d.mk_ears) and absf(p.x) > 0.086 and p.z > eye.z + 0.055 and p.y < eye.y + 0.03:      # человеческое ухо прижато: на его месте острое
				r.x = s * (0.086 + (absf(p.x) - 0.086) * 0.10)
			# овал лица: ниже глаз уже или круглее
			var low := smoothstep(eye.y + 0.01, eye.y - 0.075, p.y)
			r.x *= 1.0 + d.mk_face * 0.10 * low * smoothstep(eye.z + 0.12, eye.z, p.z)
			if d.mk_smile != 0.0 and not isb:      # уголки губ
				var my := eye.y - 0.0735
				r.y += 0.006 * d.mk_smile * exp(-pow((absf(p.x) - 0.021) / 0.009, 2.0) - pow((p.y - my) / 0.011, 2.0)) * smoothstep(eye.z + 0.03, eye.z, p.z)
			return r
		var n := q.duplicate()
		n["a"] = (q["a"] as Array).duplicate()
		n["b"] = [(q["b"][0] as Array).duplicate()]
		for t: Array in [n["a"], n["b"][0]]:
			var v := (t[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()      # своя копия: иначе правка ложится в запомненный файл и копится с каждой сменой
			for i in v.size():
				v[i] = f.call(v[i])
			t[Mesh.ARRAY_VERTEX] = v
		out.append(n)
	return out

# острое ухо: лист, свёрнутый желобом вперёд, растёт на месте человеческого
static func _elf(sk: Skeleton3D, base: Dictionary, fit: Dictionary, mats: Dictionary, e: Array) -> void:
	var h: Vector3 = (base["rest"]["J_Bip_C_Head"][2] as Transform3D).origin
	var to := _of(fit, base["rest"], "J_Bip_C_Head")
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	const N := 18
	const W := 17
	for s: float in [1.0, -1.0]:
		var at := Vector3(s * 0.082, h.y + 0.044, h.z + 0.010)
		var go := Vector3(s, e[1], e[2]).normalized()
		var wide := Vector3(0, 1, 0.25 * e[2]).slide(go).normalized()
		var front := go.cross(wide) * s
		if front.z > 0.0:      # лицо модели смотрит в −Z
			front = -front
		var k0 := v.size()
		for y in N:
			var t := y / (N - 1.0)
			var w: float = e[3] * (pow(1.0 - t, 0.80) * (0.80 + 1.1 * t * (1.0 - t)) * smoothstep(-0.25, 0.18, t)) + 0.0004
			var mid: Vector3 = at + go * (e[0] * t) + Vector3(0, 0.020 * sin(t * PI) - 0.012 * t * t, 0.018 * t * t)
			for x in W * 2:
				var inn := x < W
				var a := (float(x % W) / (W - 1)) * 2.0 - 1.0
				if not inn:
					a = -a
				var cup := (1.0 - a * a) * w
				v.append(to * (mid + wide * a * w + front * (-cup * 0.75 if inn else -cup * 0.95 - 0.004 * (1.0 - a * a) * (1.0 - t))))
				uv.append(Vector2((a * 0.5 + 0.5) * 0.5 + (0.0 if inn else 0.5), t))
		for y in N - 1:
			for x in W * 2 - 1:
				if x == W - 1:
					continue
				var q := k0 + y * W * 2 + x
				var w2 := W * 2
				ix.append_array([q, q + w2, q + 1, q + 1, q + w2, q + w2 + 1] if s > 0.0 else [q, q + 1, q + w2, q + 1, q + w2 + 1, q + w2])
	# нормали; лицевая сторона смотрит вперёд
	var n := PackedVector3Array()
	n.resize(v.size())
	for i in range(0, ix.size(), 3):
		var nn := (v[ix[i + 2]] - v[ix[i]]).cross(v[ix[i + 1]] - v[ix[i]])
		for q in 3:
			n[ix[i + q]] += nn
	var bones := PackedInt32Array()
	var ws := PackedFloat32Array()
	var b := sk.find_bone("J_Bip_C_Head")
	for i in v.size():
		n[i] = n[i].normalized()
		bones.append_array([b, 0, 0, 0])
		ws.append_array([1.0, 0.0, 0.0, 0.0])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = ws
	var mesh := ArrayMesh.new()
	mesh.resource_name = "ElfEars"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var c := AnimeBody.conf()
	var m := ShaderMaterial.new()
	m.resource_name = "ElfEar_SKIN"
	m.shader = load("res://shaders/vrm_toon.gdshader")
	m.set_shader_parameter("tex", _ear_tex())
	m.set_shader_parameter("shade_tex", _ear_tex())
	for q: Array in [["cut", 0.0], ["skin", 1.0], ["is_face", 0.6], ["shade", Color(0.96, 0.74, 0.72)], ["rim", c.rim], ["look", c.look], ["soft", c.soft]]:
		m.set_shader_parameter(q[0], q[1])
	VrmHero._mats.append(m)
	mats["ElfEar_SKIN"] = m
	mesh.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.name = "ElfEars"
	mi.mesh = mesh
	sk.add_child(mi)
	mi.skeleton = NodePath("..")

static func _pale(t: Texture2D) -> Texture2D:
	if not t.has_meta("pale"):
		var im := t.get_image()
		im.clear_mipmaps()
		im.convert(Image.FORMAT_RGBA8)
		var b := im.get_data()
		for i in range(0, b.size(), 4):
			b[i + 1] = int(lerpf(b[i + 1], b[i], 0.72))
			b[i + 2] = int(lerpf(b[i + 2], b[i], 0.72))
		im = Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, b)
		im.generate_mipmaps()
		t.set_meta("pale", ImageTexture.create_from_image(im))
	return t.get_meta("pale")

static var _ear: ImageTexture
static func _ear_tex() -> ImageTexture:
	if _ear == null:
		var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var u := (x + 0.5) / 64.0
				var t := (y + 0.5) / 128.0
				var col := Color(1.0, 0.965, 0.95)
				if u < 1.0:
					var a := absf(u - 0.5) * 2.0
					var deep := smoothstep(0.80, 0.35, a) * smoothstep(0.95, 0.55, t)
					col = col.lerp(Color(0.90, 0.66, 0.64), deep * 0.75)
				col = col.lerp(Color(0.97, 0.80, 0.78), smoothstep(0.6, 1.0, t) * 0.5)
				im.set_pixel(x, y, col)
		im.generate_mipmaps()
		_ear = ImageTexture.create_from_image(im)
	return _ear

# ───── краска ─────

static func _material(q: Dictionary, mats: Dictionary, kind: String) -> ShaderMaterial:
	var nm := String(q["n"])
	if kind == "hair" or kind == "Ears" and "HAIR" in nm or kind == "Tail" and "HAIR" in nm:
		nm = "HAIR"
	elif kind != "":
		nm = kind + "_" + nm + "|" + str((q["st"] as Object).get_instance_id())      # у вещей из разных файлов имена совпадают
	if mats.has(nm):
		return mats[nm]
	var st: GLTFState = q["st"]
	var m := VrmHero._material(st, q["j"], {})
	m.resource_name = nm.get_slice("|", 0)
	var z := int(((st.json["materials"][q["j"]] as Dictionary).get("emissiveTexture", {}) as Dictionary).get("index", -1))
	if z >= 0:
		m.set_shader_parameter("dye", 2)
		m.set_shader_parameter("zones", VrmHero._pic(st, z))
	mats[nm] = m
	return m

# тень и светлое от одного цвета: тень темнее и холоднее, светлое теплее
static func _dark(c: Color, k := 0.55) -> Color:
	var h := c.h + (0.03 if c.h > 0.1 and c.h < 0.62 else -0.03) * (1.0 if c.s > 0.05 else 0.0)
	return Color.from_hsv(fposmod(h, 1.0), clampf(c.s * 1.15 + 0.10, 0.0, 1.0), c.v * k)
static func _light(c: Color, k := 0.45) -> Color:
	return Color.from_hsv(fposmod(c.h + (0.02 if c.h < 0.14 or c.h > 0.7 else -0.02), 1.0), c.s * 0.72, lerpf(c.v, 1.0, k))

static func _paint(mats: Dictionary, d: HeroLookDef) -> void:
	for nm: String in mats:
		var m: ShaderMaterial = mats[nm]
		var up := nm.to_upper()
		if nm == "HAIR":
			m.set_shader_parameter("dye", 1)
			m.set_shader_parameter("zones", tex("hair"))
			_trio(m, "dye_a", "dye_b", "dye_c", d.mk_hair)
			m.set_shader_parameter("dye_d", d.mk_hair.lerp(Color.WHITE, 0.72))
			var t := d.mk_tips
			t.a = 1.0
			_trio(m, "tip", "tip_b", "tip_c", t)
			t.a = 0.92 if d.mk_tips_on else 0.0
			m.set_shader_parameter("tip", t)
			m.set_shader_parameter("is_hair", 1.0)
			m.set_shader_parameter("cut", 0.0)
		elif "EYEIRIS" in up:
			m.set_shader_parameter("dye", 1)
			m.set_shader_parameter("zones", tex("iris_" + String(_pick(IRIS, d.mk_iris))))
			_eye(m, "dye_a", "dye_b", "dye_c", d.mk_eyes)
			m.set_shader_parameter("dye_d", Color.WHITE)
			_eye(m, "tip", "tip_b", "tip_c", d.mk_eye2 if d.mk_odd_eyes else d.mk_eyes)
			m.set_shader_parameter("cut", 0.5)
		elif "BODY_" in up and "SKIN" in up:
			m.set_shader_parameter("dye", 3)
			m.set_shader_parameter("zones", tex("body_" + ("girl" if d.mk_sex == 0 else "boy")))
			m.set_shader_parameter("dye_d", d.mk_skin)
			m.set_shader_parameter("dye_a", Color(d.mk_legs, 1.0 if d.mk_socks == 1 else 0.0))
			m.set_shader_parameter("dye_b", Color(d.mk_legs, 1.0 if d.mk_socks == 2 else 0.0))
		elif "SKIN" in up:
			m.set_shader_parameter("color", d.mk_skin)
			if "FACE" in up:      # холодная кожа — без румянца
				if not m.has_meta("blush"):
					m.set_meta("blush", m.get_shader_parameter("tex"))
				var t: Texture2D = m.get_meta("blush")
				if d.mk_race == 1 or d.mk_skin.b > d.mk_skin.r:
					t = _pale(t)
				m.set_shader_parameter("tex", t)
				m.set_shader_parameter("shade_tex", t)
		elif "FACEBROW" in up:
			m.set_shader_parameter("color", _dark(d.mk_hair, 0.62))
		elif "_CLOTH" in up:
			m.set_shader_parameter("dye_a", d.mk_low if up.begins_with("BOTTOMS") else (d.mk_scarf if up.begins_with("SCARF") else (d.mk_hair if up.begins_with("EARS") or up.begins_with("TAIL") else d.mk_cloth)))
			m.set_shader_parameter("dye_b", d.mk_cloth2)
			m.set_shader_parameter("dye_c", d.mk_leather)
		elif "EYELINE" in up or "EYELASH" in up:
			m.set_shader_parameter("color", Color(0.20, 0.12, 0.14).lerp(_dark(d.mk_hair, 0.4), 0.35))

static func _trio(m: ShaderMaterial, a: String, b: String, c: String, col: Color) -> void:
	m.set_shader_parameter(a, col)
	m.set_shader_parameter(b, _dark(col))
	m.set_shader_parameter(c, _light(col))

static func _eye(m: ShaderMaterial, a: String, b: String, c: String, col: Color) -> void:
	m.set_shader_parameter(a, col)
	m.set_shader_parameter(b, Color.from_hsv(fposmod(col.h + 0.03, 1.0), minf(col.s * 1.1 + 0.08, 1.0), col.v * 0.28))
	m.set_shader_parameter(c, Color.from_hsv(fposmod(col.h - 0.035, 1.0), col.s * 0.55, lerpf(col.v, 1.0, 0.8)))
