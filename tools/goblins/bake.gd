extends SceneTree
## ГОБЛИНЫ В АНИМЕ-СТИЛЕ: собирает models/anime/goblins/<имя>.res (сетка и суставы), <имя>_c.png (краска) и <имя>_m.png (свечение, блеск, металл).
##   xvfb-run godot --script res://tools/goblins/bake.gd -- [имя…] [out=папка]     (нужна видеокарта или lavapipe: картинки героев лежат на ней)
## Тело, лицо, волосы и одежда — те же части, что у «Своего героя» (HeroMaker, CC0), вещи и оружие — AnimeGear. Здесь им меняют пропорции, лепят уши,
## рога и клыки, красят кожу и складывают всё в одну сетку с одной картинкой: гоблин рисуется одним вызовом.
## Кто какой — WHO. Остальное — README.md рядом.

const NAVY := Color("4757a0")
const WHO := {
	"thief": {"sex": 1, "front": 1, "back": 3, "hair": "b4b8d2", "eyes": "ffb01c", "shape": 2, "brow": 4, "face": -0.5, "top": 2, "bottom": 2, "shoes": 1, "neck": 1,
		"cloth": "4c3d63", "cloth2": "8a6a4c", "low": "3c394e", "leather": "6b4326", "scarf": "a5262f", "paint": "band", "ink": "e8404a", "hide": 0.9, "ear": [0.205, 0.34, -0.10], "right": "kinzhal", "fang": -1},
	"thief_b": {"sex": 0, "front": 1, "back": 0, "extra": 1, "hair": "c9364f", "eyes": "ffd23c", "shape": 2, "brow": 4, "face": -0.2, "top": 1, "bottom": 1, "shoes": 1, "neck": 2,
		"cloth": "4b3568", "cloth2": "a99cc0", "low": "3d384c", "leather": "5a3a2a", "scarf": "7a1f2c", "paint": "slash", "ink": "ffd9a0", "ear": [0.215, 0.16, -0.14], "right": "kinzhal", "fang": 1, "skin": "505ca2"},
	"archer": {"sex": 0, "front": 0, "back": 2, "extra": 2, "hair": "2f8f92", "eyes": "ffbe2e", "shape": 1, "brow": 4, "face": -0.2, "top": 1, "bottom": 2, "shoes": 1, "neck": 0,
		"cloth": "2f5a50", "cloth2": "b9ae90", "low": "564a34", "leather": "6e4a2a", "scarf": "2f5a50", "paint": "dots", "ink": "9ff0e0", "ear": [0.22, 0.24, -0.12], "left": "korotkiy_luk", "fang": 1, "skin": "435ba0"},
	"archer_b": {"sex": 1, "front": 5, "back": 1, "hair": "454866", "eyes": "ff8a1c", "shape": 4, "brow": 2, "face": -0.4, "top": 1, "bottom": 1, "shoes": 1, "neck": 1,
		"cloth": "4a5a34", "cloth2": "9a8c70", "low": "54463a", "leather": "5c3c22", "scarf": "6a5a2c", "paint": "slash", "ink": "dfe6ff", "hide": 0.75, "ear": [0.20, 0.10, -0.12], "left": "korotkiy_luk", "fang": -1, "skin": "3f5094"},
	"thief_big": {"sex": 1, "front": 5, "back": 5, "hair": "c4bfd2", "eyes": "ff4a2a", "shape": 4, "brow": 4, "face": -0.3, "build": 0.8, "top": 3, "bottom": 1, "shoes": 1, "neck": 0,
		"cloth": "453353", "cloth2": "7d2230", "low": "3c3448", "leather": "6a4630", "scarf": "7d2230", "paint": "war", "ink": "ff3b3b", "hide": 0.3, "ear": [0.235, 0.20, -0.14], "right": "sablya", "fang": -1, "horn": 0.165, "tops": 640, "skin": "414b8a"},
	"archer_big": {"sex": 0, "front": 4, "back": 5, "extra": 3, "hair": "b9a6ee", "eyes": "ffd84a", "shape": 2, "brow": 4, "face": -0.3, "top": 3, "bottom": 0, "shoes": 1, "neck": 2,
		"cloth": "2b5080", "cloth2": "c8b27a", "low": "262033", "leather": "4a3244", "scarf": "1f3a5a", "paint": "war", "ink": "8fe8ff", "hide": 0.75, "ear": [0.24, 0.26, -0.14], "left": "dlinnyy_luk", "fang": 1, "horn": 0.12, "skin": "47549a"},
}
# пропорции: во сколько раз кость длиннее и толще (по осям позы «руки в стороны»). Ниже и коренастее героя, кисти и предплечья крупнее
const SHAPE := {"hips": [1, 0.96, 1], "spine": [0.96, 0.94, 0.98], "chest": [1, 0.96, 1], "upperChest": [1.02, 0.97, 1.02], "neck": [0.95, 0.85, 1], "head": [1.13, 1.13, 1.13],
	"UpperArm": [0.98, 1, 1], "LowerArm": [1.08, 1.12, 1.12], "Hand": [1.24, 1.2, 1.24], "UpperLeg": [1.02, 0.86, 1.02], "LowerLeg": [1.08, 0.86, 1.08], "Foot": [1.12, 1.08, 1.14], "Toes": [1.12, 1.08, 1.14]}
const SIDE := 2048
const MORE := ["earL", "earR", "tail"]      # кости сверх человеческих: уши и хвост волос

var joint: Array[Vector3] = []       # суставы, м (рост героя)
var bag: Array = []                  # части: {v, n, uv, b, w, i, col, tg, mat}
var mats: Array = []                 # [{img, mask, size, skin…}]
var S: Dictionary
var eye := Vector3.ZERO
var out := "res://models/anime/goblins/"

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var ids: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
		else:
			ids.append(a)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out) if out.begins_with("res") else out)
	for id: String in (ids if not ids.is_empty() else WHO.keys()):
		var t := Time.get_ticks_msec()
		S = WHO[id]
		_make(id)
		print("%s: %d мс" % [id, Time.get_ticks_msec() - t])
	quit()

func _make(id: String) -> void:
	bag.clear()
	mats.clear()
	var d := HeroLookDef.new()
	d.doll = HeroMaker.NAME
	for k: Array in [["sex", "mk_sex"], ["front", "mk_front"], ["back", "mk_back"], ["extra", "mk_extra"], ["shape", "mk_eye_shape"], ["brow", "mk_brow"], ["face", "mk_face"], ["build", "mk_build"],
			["top", "mk_top"], ["bottom", "mk_bottom"], ["shoes", "mk_shoes"], ["neck", "mk_neck"]]:
		if S.has(k[0]):
			d.set(k[1], S[k[0]])
	d.mk_iris = 4
	d.mk_smile = 0.35
	d.mk_skin = Color(String(S.get("skin", NAVY.to_html(false))))
	for k: Array in [["hair", "mk_hair"], ["eyes", "mk_eyes"], ["cloth", "mk_cloth"], ["cloth2", "mk_cloth2"], ["low", "mk_low"], ["leather", "mk_leather"], ["scarf", "mk_scarf"]]:
		d.set(k[1], Color(String(S[k[0]])))
	var n: Node3D = (load("res://models/hero_rig.tscn") as PackedScene).instantiate()
	n.set_script(null)
	n.set_meta("hero_self", true)
	root.add_child(n)
	HeroVox.apply(n, d, StandardMaterial3D.new())
	var me: VrmHero = HeroVox._find_skel(n).get_node("VrmHero")
	_take(me)
	n.free()
	_nose()
	_ears()
	if S.has("horn"):
		_horns()
	_fangs()
	_weapons()
	_hide()
	_reshape()
	_save(id)

# ───── снять героя с куклы ─────

func _take(me: VrmHero) -> void:
	var sk: Skeleton3D = me._my
	var to := sk.transform
	var names := HeroMaker.bones_map()
	var mine := {}          # кость куклы → наша
	joint.clear()
	for r: String in MotionLib.ROLES:
		var i := sk.find_bone(names[r])
		mine[i] = joint.size()
		joint.append(to * sk.get_bone_global_rest(i).origin)
	for k in MORE.size():
		joint.append(joint[5])
	var near := {}
	for i in sk.get_bone_count():
		var j := i
		while j >= 0 and not mine.has(j):
			j = sk.get_bone_parent(j)
		near[i] = mine.get(j, 0)
	# кулаки: пальцы сгибаем прямо в сетке
	var curl := {}
	for s in ["left", "right"]:
		var z := 1.0 if s == "left" else -1.0
		for f in ["Index", "Middle", "Ring", "Little", "Thumb"]:
			var t := Transform3D.IDENTITY
			for q in 3:
				var i := sk.find_bone(names[s + f + ["Proximal", "Intermediate", "Distal"][q]])
				var at := to * sk.get_bone_global_rest(i).origin
				var turn := Basis(Vector3.BACK, -z * [1.10, 1.40, 0.9][q]) if f != "Thumb" else Basis(Vector3.BACK, -z * [0.35, 0.3, 0.3][q]) * Basis(Vector3.UP, z * [0.35, 0.55, 0.5][q])
				t = t * Transform3D(turn, at - turn * at)
				curl[i] = t
	var inv := to.basis.orthonormalized()
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", false, false):
		var mname := String(mi.name)
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var m: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(s)
			var nm := m.resource_name
			var p := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": a[Mesh.ARRAY_TEX_UV], "i": a[Mesh.ARRAY_INDEX], "b": PackedInt32Array(), "w": PackedFloat32Array(), "nm": mname + "/" + nm}
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var B: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := B.size() / V.size()
			for i in V.size():
				var v := to * V[i]
				var nn := inv * N[i]
				var ws := {}
				var v2 := Vector3.ZERO
				var n2 := Vector3.ZERO
				var sum := 0.0
				for k in per:
					var w := W[i * per + k]
					if w <= 0.0:
						continue
					var b := B[i * per + k]
					if curl.has(b):
						v2 += (curl[b] as Transform3D) * v * w
						n2 += (curl[b] as Transform3D).basis * nn * w
					else:
						v2 += v * w
						n2 += nn * w
					ws[near[b]] = float(ws.get(near[b], 0.0)) + w
					sum += w
				p["v"].append(v2 / sum if sum > 0.0 else v)
				p["n"].append(n2.normalized() if sum > 0.0 else nn)
				_weigh(p, ws)
			if a[Mesh.ARRAY_COLOR] != null and mname.begins_with("Gear_"):
				p["ao"] = a[Mesh.ARRAY_COLOR]
			if mname == "Hair_extra":      # хвост волос качается сам: кость — где он растёт
				_tail(p)
			p["face"] = mname == "Face"
			p["hair"] = nm == "HAIR"
			p["skin"] = "SKIN" in nm.to_upper()
			if mname == "Face" and "EyeWhite" in nm:
				var top := Vector3(0, -9, -9)
				var low := Vector3(0, 9, 9)
				for v: Vector3 in p["v"]:
					top = top.max(v)
					low = low.min(v)
				eye = Vector3(0, (top.y + low.y) * 0.5, top.z)
				for v: Vector3 in p["v"]:
					eye.x = maxf(eye.x, absf(v.x))
				eye.x *= 0.62
			p["mat"] = _mat(m, mname, nm)
			var keep := 1.0
			if p["face"] or mname == "Body" and "hand" in nm:
				keep = 1.0 if p["face"] else 0.35
			elif p["hair"]:
				keep = 0.5
			elif mname == "Body":
				keep = 0.6
			elif p["i"].size() > 4500:
				keep = 0.26 if "Shoes" in mname or "Bracers" in mname or "Scarf" in mname else 0.42
			bag.append(_thin(p, keep))

func _weigh(p: Dictionary, ws: Dictionary) -> void:
	var ks := ws.keys()
	ks.sort_custom(func(x: int, y: int) -> bool: return ws[x] > ws[y])
	var sum := 0.0
	for k in mini(4, ks.size()):
		sum += ws[ks[k]]
	for k in 4:
		p["b"].append(ks[k] if k < ks.size() else 0)
		p["w"].append(ws[ks[k]] / sum if k < ks.size() else (1.0 if sum <= 0.0 and k == 0 else 0.0))

func _tail(p: Dictionary) -> void:
	var top := Vector3(0, -9, 0)
	for v: Vector3 in p["v"]:
		if v.y > top.y:
			top = v
	joint[24] = top - Vector3(0, 0.03, 0)
	for i in p["v"].size():
		var k := smoothstep(0.02, 0.22, joint[24].y - p["v"][i].y)
		p["b"][i * 4] = 5
		p["w"][i * 4] = 1.0 - k
		p["b"][i * 4 + 1] = 24
		p["w"][i * 4 + 1] = k
		for q in [2, 3]:
			p["w"][i * 4 + q] = 0.0

# меньше треугольников: берём готовое упрощение Godot и выбрасываем лишние вершины
func _thin(p: Dictionary, keep: float) -> Dictionary:
	var ix: PackedInt32Array = p["i"]
	if keep < 1.0:
		var im := ImporterMesh.new()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p["v"]
		a[Mesh.ARRAY_NORMAL] = p["n"]
		a[Mesh.ARRAY_TEX_UV] = p["uv"]
		a[Mesh.ARRAY_INDEX] = ix
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		im.generate_lods(60.0, 25.0, [])
		var best := 9e9
		for l in im.get_surface_lod_count(0):
			var q := im.get_surface_lod_indices(0, l)
			var far := absf(log(float(q.size()) / (ix.size() * keep)))
			if far < best and q.size() > 0:
				best = far
				p["i2"] = q
		if best < absf(log(keep)):
			ix = p["i2"]
	var to := {}
	var o := p.duplicate()
	for k: String in ["v", "n"]:
		o[k] = PackedVector3Array()
	o["uv"] = PackedVector2Array()
	o["b"] = PackedInt32Array()
	o["w"] = PackedFloat32Array()
	o["i"] = PackedInt32Array()
	if p.has("ao"):
		o["ao"] = PackedColorArray()
	for i in ix:
		if not to.has(i):
			to[i] = to.size()
			o["v"].append(p["v"][i])
			o["n"].append(p["n"][i])
			o["uv"].append(p["uv"][i])
			if p.has("ao"):
				o["ao"].append(p["ao"][i])
			for k in 4:
				o["b"].append(p["b"][i * 4 + k])
				o["w"].append(p["w"][i * 4 + k])
		o["i"].append(to[i])
	return o

# ───── краски ─────

const SIZE := {"Body": 1024, "Hair": 512, "Skin": 640, "Mouth": 128, "EyeIris": 384, "Highlight": 192, "EyeWhite": 128, "Brow": 256, "Eyelash": 320, "Eyeline": 320, "Tops": 820, "Bottoms": 512, "Shoes": 700, "Bracers": 560, "Scarf": 384, "Gear": 384}

func _mat(m: ShaderMaterial, mname: String, nm: String) -> int:
	for i in mats.size():
		if mats[i]["m"] == m or (mname == "Body" and mats[i]["nm"] == "Body"):
			return i
	var key := "Body" if mname == "Body" else ("Hair" if nm == "HAIR" else "")
	if key == "":
		for k: String in ["Mouth", "EyeIris", "Highlight", "EyeWhite", "Brow", "Eyelash", "Eyeline", "Tops", "Bottoms", "Shoes", "Bracers", "Scarf", "Gear"]:
			if k in mname + nm:
				key = k
				break
	if key == "":
		key = "Skin"
	mats.append({"m": m, "nm": key, "size": S.get("tops", SIZE[key]) if key == "Tops" else SIZE[key], "lo": Vector2(9, 9), "hi": Vector2(-9, -9)})
	return mats.size() - 1

func _img(t: Texture2D, w: int, h: int) -> Image:
	if t == null:
		return null
	var i := t.get_image().duplicate() as Image
	if i.is_compressed():
		i.decompress()
	i.clear_mipmaps()
	i.convert(Image.FORMAT_RGBA8)
	i.resize(w, h, Image.INTERPOLATE_LANCZOS if w < i.get_width() else Image.INTERPOLATE_CUBIC)
	return i

func _lin(m: ShaderMaterial, k: String, no := Color.WHITE) -> Color:
	var c: Variant = m.get_shader_parameter(k)
	return (c as Color if c != null else no).srgb_to_linear()

# картинка материала его красками — то же, что paint() в vrm_toon.gdshaderinc. r — какая часть картинки нужна, в точках
func _paint(q: Dictionary, r: Rect2i, full: Vector2i) -> Array:
	var m: ShaderMaterial = q["m"]
	var tex := _img(m.get_shader_parameter("tex"), full.x, full.y)
	var zon := _img(m.get_shader_parameter("zones"), full.x, full.y)
	var msk := _img(m.get_shader_parameter("mask"), full.x, full.y)
	var dye: int = m.get_shader_parameter("dye") if m.get_shader_parameter("dye") != null else 0
	var tint := _lin(m, "color")
	var A := _lin(m, "dye_a")
	var B := _lin(m, "dye_b")
	var C := _lin(m, "dye_c")
	var D := _lin(m, "dye_d")
	var c := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	var k := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGB8)
	var iris: bool = q["nm"] == "EyeIris"
	var white: bool = q["nm"] == "EyeWhite"
	for y in r.size.y:
		for x in r.size.x:
			var px := r.position.x + x
			var py := r.position.y + y
			var t := Color.WHITE
			if dye == 1:
				var z := zon.get_pixel(px, py)
				var w := maxf(1.0 - z.r - z.g - z.b, 0.0)
				t = A * w + B * z.r + C * z.g + D * z.b
				t.a = z.a
			else:
				t = tex.get_pixel(px, py).srgb_to_linear() if tex != null else Color.WHITE
				if dye == 2:
					var z := zon.get_pixel(px, py)
					var a := Vector3(pow(z.r, 2.2), pow(z.g, 2.2), pow(z.b, 2.2)) * 3.1
					var al := t.a
					t = t + A * a.x + B * a.y + C * a.z
					t.a = al
				elif dye == 3:
					var al := t.a
					t = t * D
					t.a = al
			var al2 := t.a * tint.a
			t = t * tint
			if white:
				t = t * Color(1.0, 0.90, 0.62)
			t.a = al2
			var g := msk.get_pixel(px, py) if msk != null else Color.BLACK
			c.set_pixel(x, y, t.clamp().linear_to_srgb())
			k.set_pixel(x, y, Color((0.8 if iris else 0.0), g.g, g.b))
	return [c, k]

# ───── лепка ─────

func _nose() -> void:
	for p: Dictionary in bag:
		if p["face"] and p["skin"]:
			var tip := Vector3(0, 0, -9)
			for v: Vector3 in p["v"]:
				if absf(v.x) < 0.006 and v.y < eye.y - 0.012 and v.y > eye.y - 0.06 and v.z > tip.z:
					tip = v
			for i in p["v"].size():
				var v: Vector3 = p["v"][i]
				var k := exp(-pow(v.x / 0.012, 2.0) - pow((v.y - tip.y) / (0.020 if v.y > tip.y else 0.010), 2.0)) * smoothstep(tip.z - 0.05, tip.z - 0.01, v.z)
				p["v"][i] = v + Vector3(0, -0.006, 0.015) * k

# готовая сетка из точек p[i][j] (кольца), краска — место на картинке ушей
func _sheet(rows: Array, loop: bool, bone: int, nm: String, mat: int, u0 := 0.0, u1 := 1.0) -> Dictionary:
	var p := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "i": PackedInt32Array(), "b": PackedInt32Array(), "w": PackedFloat32Array(), "nm": nm, "face": false, "hair": false, "skin": false, "mat": mat}
	var w: int = (rows[0] as Array).size()
	for y in rows.size():
		for x in w:
			p["v"].append(rows[y][x])
			p["n"].append(Vector3.ZERO)
			p["uv"].append(Vector2(lerpf(u0, u1, float(x) / (w - 1)), float(y) / (rows.size() - 1)))
			_weigh(p, {bone: 1.0})
	for y in rows.size() - 1:
		for x in w - 1:
			var q := y * w + x
			p["i"].append_array([q, q + w, q + 1, q + 1, q + w, q + w + 1])
	for i in range(0, p["i"].size(), 3):
		var a: int = p["i"][i]
		var b: int = p["i"][i + 1]
		var c: int = p["i"][i + 2]
		var nn: Vector3 = (p["v"][c] - p["v"][a]).cross(p["v"][b] - p["v"][a])
		for q in [a, b, c]:
			p["n"][q] += nn
	for y in rows.size():      # шов кольца
		if loop:
			var s: Vector3 = p["n"][y * w] + p["n"][y * w + w - 1]
			p["n"][y * w] = s
			p["n"][y * w + w - 1] = s
	for i in p["n"].size():
		p["n"][i] = (p["n"][i] as Vector3).normalized()
	return p

func _plain(nm: String, size: Vector2i, f: Callable) -> int:
	var c := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var k := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	for y in size.y:
		for x in size.x:
			var r: Array = f.call((x + 0.5) / size.x, (y + 0.5) / size.y)
			c.set_pixel(x, y, r[0])
			k.set_pixel(x, y, r[1])
	mats.append({"nm": nm, "img": c, "mask": k, "lo": Vector2.ZERO, "hi": Vector2.ONE})
	return mats.size() - 1

# длинное заострённое ухо: лист, свёрнутый желобом вперёд. S.ear = [длина, вверх, назад]
func _ears() -> void:
	var skin := Color(String(S.get("skin", NAVY.to_html(false))))
	var deep := skin.darkened(0.45)
	var pink := skin.lerp(Color("c45a86"), 0.55).lightened(0.05)
	var mat := _plain("Ear", Vector2i(192, 192), func(u: float, v: float) -> Array:
		var back := u > 0.5                                    # u 0…0.5 — внутри, 0.5…1 — снаружи
		var x := absf((u * 2.0 if not back else u * 2.0 - 1.0) - 0.5) * 2.0
		var c := skin.lerp(deep, smoothstep(0.45, 1.0, v) * 0.75)
		if not back:
			var rib := 0.5 + 0.5 * sin((x * 5.0 + v * 2.0) * 3.0)
			c = c.lerp(pink.lerp(pink.darkened(0.35), rib * 0.35 + smoothstep(0.3, 0.0, x) * 0.5), smoothstep(0.86, 0.66, x) * smoothstep(0.96, 0.80, v))
		return [c, Color(0, 0.12, 0)])
	var e: Array = S["ear"]
	var gold := _plain("Gold", Vector2i(16, 16), func(_u: float, v: float) -> Array: return [Color("d9a441").lerp(Color("8a5a1c"), v * 0.6), Color(0, 0.8, 1)])
	for s: float in [1.0, -1.0]:
		var bone := 22 if s > 0.0 else 23
		var at := Vector3(s * 0.066, eye.y - 0.012, joint[5].z + 0.012)
		joint[bone] = at
		var go := Vector3(s, e[1], e[2] * 2.0).normalized()
		var wide := Vector3(0, 1, 0).slide(go).normalized()
		var front := go.cross(wide) * s
		if front.z < 0.0:
			front = -front
		var rows := []
		for y in 15:
			var t := y / 14.0
			var w := 0.036 * pow(1.0 - t, 0.62) * (0.62 + 1.35 * t * (1.0 - t) * 2.0) + 0.0006
			var mid: Vector3 = at + go * (e[0] * t) + Vector3(0, -0.028 * t * t, 0) + Vector3(0, 0, -0.03 * t * t)
			var row := []
			for x in 19:
				var u := x / 18.0
				var in_ := u <= 0.5
				var a := (u * 2.0 if in_ else 2.0 - u * 2.0) * 2.0 - 1.0          # −1 низ … 1 верх
				var cup := (1.0 - a * a) * w * 0.85
				row.append(mid + wide * a * w + front * (-cup if in_ else -cup - 0.007 * (1.0 - a * a) - 0.001))
			rows.append(row)
		var p := _sheet(rows, false, bone, "Ear", mat)
		_out(p, front)
		p["flesh"] = true
		bag.append(p)
		for g: float in ([0.34, 0.47] if s > 0.0 else [0.40]):      # кольца в ушах
			var c: Vector3 = at + go * (e[0] * g) + Vector3(0, -0.028 * g * g, -0.03 * g * g) - wide * 0.036 * pow(1.0 - g, 0.62) * (0.62 + 2.7 * g * (1.0 - g)) 
			bag.append(_ring(c - wide * 0.006, wide, front, 0.0125, 0.0024, bone, gold))

# у листа две стороны: лицевая смотрит вперёд
func _out(p: Dictionary, front: Vector3) -> void:
	for i in p["n"].size():
		var inner: bool = p["uv"][i].x < 0.49
		var n: Vector3 = p["n"][i]
		if (n.dot(front) < 0.0) == inner:
			p["n"][i] = -n

func _ring(c: Vector3, x: Vector3, y: Vector3, r: float, thick: float, bone: int, mat: int) -> Dictionary:
	var rows := []
	var z := x.cross(y)
	for i in 13:
		var a := TAU * i / 12.0
		var d := x * cos(a) + y * sin(a)
		var row := []
		for j in 6:
			var b := TAU * j / 5.0
			row.append(c + d * (r + thick * cos(b)) + z * thick * sin(b))
		rows.append(row)
	return _solid(_sheet(rows, true, bone, "Ring", mat), func(v: Vector3) -> Vector3: return c + (v - c).slide(z).normalized() * r)

# нормали от серёдки наружу
func _solid(p: Dictionary, core: Callable) -> Dictionary:
	for i in p["n"].size():
		var d: Vector3 = p["v"][i] - (core.call(p["v"][i]) as Vector3)
		if (p["n"][i] as Vector3).dot(d) < 0.0:
			p["n"][i] = -p["n"][i]
	return p

func _cone(a: Vector3, path: Callable, len_: float, r: float, bone: int, mat: int, n := 8) -> Dictionary:
	var rows := []
	for y in n + 1:
		var t := float(y) / n
		var c: Vector3 = a + path.call(t) * len_
		var d: Vector3 = ((path.call(t + 0.02) as Vector3) - (path.call(t - 0.02) as Vector3)).normalized()
		var x := d.cross(Vector3.BACK).normalized()
		var z := d.cross(x)
		var row := []
		for j in 9:
			var q := TAU * j / 8.0
			row.append(c + (x * cos(q) + z * sin(q)) * (r * pow(1.0 - t, 0.75) + 0.0003))
		rows.append(row)
	return _solid(_sheet(rows, true, bone, "Cone", mat), func(v: Vector3) -> Vector3: return a + path.call(clampf((v - a).length() / len_, 0.0, 1.0)) * len_)

func _horns() -> void:
	var mat := _plain("Horn", Vector2i(32, 128), func(_u: float, v: float) -> Array:
		var c := Color("2a2233").lerp(Color("d9cbb2"), smoothstep(0.15, 0.85, v))
		return [c.darkened(0.25 * smoothstep(0.6, 1.0, sin(v * 60.0))), Color(0, 0.45, 0)])
	for s: float in [1.0, -1.0]:
		var a := Vector3(s * 0.043, eye.y + 0.083, joint[5].z + 0.068)
		bag.append(_cone(a, func(t: float) -> Vector3: return Vector3(s * (0.55 * t - 0.25 * t * t), 0.95 * t, 0.55 * t - 1.0 * t * t), S["horn"], 0.0175, 5, mat, 10))

func _fangs() -> void:
	var mat := _plain("Fang", Vector2i(8, 8), func(_u: float, _v: float) -> Array: return [Color("fff6e0"), Color(0, 0.5, 0)])
	var y := eye.y - (0.0735 if int(S["fang"]) < 0 else 0.0665)
	for s: float in [1.0, -1.0]:
		var z := -9.0
		for p: Dictionary in bag:
			if p["face"] and p["skin"]:
				for v: Vector3 in p["v"]:
					if absf(v.x - s * 0.0165) < 0.007 and absf(v.y - y) < 0.007:
						z = maxf(z, v.z)
		var up: float = -float(S["fang"])       # −1 в списке — торчит снизу вверх, 1 — сверху вниз
		bag.append(_cone(Vector3(s * 0.0165, y - up * 0.002, z - 0.0015), func(t: float) -> Vector3: return Vector3(s * 0.12 * t, up * t, 0.12 * t), 0.0125, 0.0036, 5, mat, 4))

# ───── оружие в кулаке ─────

func _weapons() -> void:
	for h: Array in [["right", 13, -1.0], ["left", 9, 1.0]]:
		if not S.has(h[0]):
			continue
		var nm: String = S[h[0]]
		var f := AnimeGear._file(nm)
		var mesh: Mesh = f["nodes"].values()[0]
		var a := mesh.surface_get_arrays(0)
		var s: float = h[2]
		# ладонь: серёдка того, что весит на кисти и свёрнуто в кулак
		var c := joint[h[1]] + Vector3(s * 0.082, -0.034, 0.004)
		var b := Basis(Vector3(-s, 0, 0), Vector3(0, 0, 1), Vector3(-s, 0, 0).cross(Vector3(0, 0, 1))) if h[0] == "left" else Basis(Vector3(s, 0, 0), Vector3(0, 0, 1), Vector3(s, 0, 0).cross(Vector3(0, 0, 1)))
		var k: float = {"kinzhal": 0.86, "korotkiy_luk": 1.15, "dlinnyy_luk": 1.0, "sablya": 0.86}.get(nm, 1.0)
		var p := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": a[Mesh.ARRAY_TEX_UV], "i": a[Mesh.ARRAY_INDEX], "b": PackedInt32Array(), "w": PackedFloat32Array(), "nm": "Weapon", "face": false, "hair": false, "skin": false, "free": true}
		if a[Mesh.ARRAY_COLOR] != null:
			p["ao"] = a[Mesh.ARRAY_COLOR]
		for i in a[Mesh.ARRAY_VERTEX].size():
			p["v"].append(c + b * (a[Mesh.ARRAY_VERTEX][i] * k))
			p["n"].append(b * a[Mesh.ARRAY_NORMAL][i])
			_weigh(p, {h[1]: 1.0})
		var m := ShaderMaterial.new()
		m.set_shader_parameter("tex", f["tex"])
		m.set_shader_parameter("mask", f["mask"])
		mats.append({"m": m, "nm": "Gear", "size": 448, "lo": Vector2(9, 9), "hi": Vector2(-9, -9)})
		p["mat"] = mats.size() - 1
		bag.append(_thin(p, 0.45))

# ───── пропорции ─────

# рука под рукавом не нужна: на сгибе она вылезает сквозь ткань. hide — до какой доли предплечья рукав
func _hide() -> void:
	if not S.has("hide"):
		return
	var far: float = lerpf(absf(joint[8].x), absf(joint[9].x), S["hide"])
	for p: Dictionary in bag:
		if p["skin"] and not p["face"] and String(p["nm"]).begins_with("Body"):
			var keep := PackedInt32Array()
			for t in range(0, p["i"].size(), 3):
				var x := INF
				var hi := 0.0
				for k in 3:
					x = minf(x, absf(p["v"][p["i"][t + k]].x))
					hi = maxf(hi, absf(p["v"][p["i"][t + k]].x))
				if x < absf(joint[7].x) + 0.03 or hi > far:
					keep.append_array([p["i"][t], p["i"][t + 1], p["i"][t + 2]])
			p["i"] = keep
	bag = bag.filter(func(p: Dictionary) -> bool: return p["i"].size() > 0)

func _reshape() -> void:
	var k: Array[Vector3] = []
	for i in joint.size():
		var r: String = MotionLib.ROLES[i] if i < MotionLib.N else "head"
		r = r.trim_prefix("left").trim_prefix("right")
		var q: Array = SHAPE.get(r, [1, 1, 1])
		k.append(Vector3(q[0], q[1], q[2]))
	var to: Array[Vector3] = []
	for i in joint.size():
		var up: int = MotionLib.PARENT[i] if i < MotionLib.N else 5
		to.append(joint[0] if i == 0 else to[up] + k[up] * (joint[i] - joint[up]))
	for p: Dictionary in bag:
		if not p["skin"] or not p.has("at"):
			p["at"] = (p["v"] as PackedVector3Array).duplicate()      # место до правки: по нему кладут краску на кожу
		for i in p["v"].size():
			var v: Vector3 = p["v"][i]
			var o := Vector3.ZERO
			var n := Vector3.ZERO
			for q in 4:
				var w: float = p["w"][i * 4 + q]
				if w > 0.0:
					var b: int = p["b"][i * 4 + q]
					var s := k[b] if not p.has("free") else Vector3.ONE
					o += (to[b] + s * (v - joint[b]) if not p.has("free") else to[b] + k[b] * (Vector3(signf(joint[b].x) * 0.082, -0.034, 0.004)) + (v - joint[b] - Vector3(signf(joint[b].x) * 0.082, -0.034, 0.004))) * w
					n += (p["n"][i] as Vector3) / s * w
			p["v"][i] = o
			p["n"][i] = n.normalized()
	var low := 9.0
	for p: Dictionary in bag:
		if not p.has("free"):
			for v: Vector3 in p["v"]:
				low = minf(low, v.y)
	# рост до макушки = 1
	var crown := to[5].y + k[5].y * (joint[5].y * (VrmHero.CROWN - 1.0)) - low
	for i in to.size():
		to[i] = (to[i] - Vector3(0, low, 0)) / crown
	for p: Dictionary in bag:
		for i in p["v"].size():
			p["v"][i] = (p["v"][i] - Vector3(0, low, 0)) / crown
	joint = to

# ───── раскраска кожи ─────

func _line(p: Vector2, a: Vector2, b: Vector2) -> float:
	var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
	return p.distance_to(a.lerp(b, t))

func _skin(c: Color, p: Vector3, face: bool) -> Color:
	var ax := absf(p.x)
	var ink := Color(String(S["ink"]))
	var dim := 0.0
	var on := 0.0
	var rough := 0.5 + 0.5 * sin(p.x * 310.0 + sin(p.y * 190.0) * 2.0)      # край краски рваный
	if face:
		dim = smoothstep(0.02, 0.10, p.y - eye.y) * 0.25
		var q := Vector2(ax, p.y - eye.y)
		if p.z > eye.z - 0.05:
			match String(S["paint"]):
				"band": on = 1.0 - smoothstep(0.0055, 0.0075, absf(q.y + 0.026) + rough * 0.0018) if ax < 0.058 else 0.0
				"slash":
					for k in 2:
						on = maxf(on, 1.0 - smoothstep(0.0022, 0.0036, _line(q, Vector2(0.036 + k * 0.011, -0.022), Vector2(0.028 + k * 0.011, -0.048)) + rough * 0.0008))
				"dots":
					for k in 3:
						on = maxf(on, 1.0 - smoothstep(0.0024, 0.0034, q.distance_to(Vector2(0.024 + k * 0.0115, -0.026 + k * k * 0.0012))))
				"war":
					on = 1.0 - smoothstep(0.003, 0.0045, _line(q, Vector2(0.034, -0.02), Vector2(0.030, -0.062)) + rough * 0.001)
					on = maxf(on, 1.0 - smoothstep(0.0028, 0.0042, _line(q, Vector2(0.0, 0.03), Vector2(0.0, 0.085)) + rough * 0.001))
					on = maxf(on, 1.0 - smoothstep(0.0024, 0.0036, _line(q, Vector2(0.046, -0.022), Vector2(0.046, -0.042)) + rough * 0.001))
	else:
		dim = smoothstep(0.36, 0.66, ax) * 0.5 + smoothstep(0.62, 0.10, p.y) * 0.45
		dim -= 0.05 * (1.0 - smoothstep(0.03, 0.12, ax)) * smoothstep(0.0, 0.05, p.z) * smoothstep(0.75, 0.9, p.y)
		for a: float in [0.262, 0.290, 0.310]:      # полосы на плечах
			on = maxf(on, 1.0 - smoothstep(0.0045 if a < 0.3 else 0.0025, 0.007 if a < 0.3 else 0.0045, absf(ax - a + sin(p.y * 90.0 + p.z * 70.0) * 0.002) + rough * 0.0015))
		if p.y < 1.0:
			on = 0.0
			for y: float in [0.66, 0.64]:      # и на бёдрах
				on = maxf(on, 1.0 - smoothstep(0.004, 0.0065, absf(p.y - y + sin(p.x * 60.0) * 0.003) + rough * 0.0015))
	var deep := Color(c.r * 0.42, c.g * 0.40, c.b * 0.58)
	var o := c.lerp(deep, clampf(dim, 0.0, 0.75)) if dim > 0.0 else c.lightened(-dim)
	o = o.lerp(Color(ink.r, ink.g, ink.b) * lerpf(0.82, 1.0, rough), on * 0.88)
	# под волосами: в просвет между прядями видна тень волос, а не кожа
	var up := p.y - eye.y
	var bald := maxf(smoothstep(0.062, 0.080, up + (eye.z - p.z) * 0.9 - 0.02), smoothstep(0.040, 0.060, eye.z - p.z) * smoothstep(-0.012, 0.010, up))
	if not face:
		bald = smoothstep(-0.03, -0.015, up)
	return o.lerp(Color(String(S["hair"])).darkened(0.28), bald)

func _tattoo(q: Dictionary, r: Rect2i, full: Vector2i, n: int) -> void:
	var img: Image = q["img"]
	var done := {}
	for p: Dictionary in bag:
		if p["mat"] != n or not p["skin"]:
			continue
		for t in range(0, p["i"].size(), 3):
			var u: Array = []
			for k in 3:
				u.append(p["uv"][p["i"][t + k]] * Vector2(full) - Vector2(r.position))
			var area: float = (u[1] - u[0]).cross(u[2] - u[0])
			if absf(area) < 0.001:
				continue
			var a: Vector3 = p["at"][p["i"][t]]
			var b: Vector3 = p["at"][p["i"][t + 1]]
			var c: Vector3 = p["at"][p["i"][t + 2]]
			var lo := Vector2i((u[0].min(u[1]).min(u[2]) - Vector2.ONE * 2.0).floor()).clamp(Vector2i.ZERO, r.size - Vector2i.ONE)
			var hi := Vector2i((u[0].max(u[1]).max(u[2]) + Vector2.ONE * 2.0).ceil()).clamp(Vector2i.ZERO, r.size - Vector2i.ONE)
			var pad := 2.0 / sqrt(absf(area))
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					var s := Vector2(x + 0.5, y + 0.5)
					var w1: float = (s - u[0]).cross(u[2] - u[0]) / area
					var w2: float = (u[1] - u[0]).cross(s - u[0]) / area
					var out_ := maxf(maxf(-w1, -w2), w1 + w2 - 1.0)
					if out_ > pad:
						continue
					var id := y * r.size.x + x
					if out_ > 0.0 and done.has(id) or done.get(id, 1) == 0:
						continue
					if not done.has(id):
						q["was"] = img.get_pixel(x, y)
						done[id] = 1
						base[id] = q["was"]
					if out_ <= 0.0:
						done[id] = 0
					img.set_pixel(x, y, _skin(base[id], a + (b - a) * w1 + (c - a) * w2, p["face"]))
	# затылок на картинке героя сжат в самый край: там, куда краска не легла, — тень волос
	if bag.any(func(p: Dictionary) -> bool: return p["mat"] == n and p["skin"] and p["face"]):
		var h := Color(String(S["hair"])).darkened(0.28)
		for y in r.size.y:
			for x in r.size.x:
				if not done.has(y * r.size.x + x):
					img.set_pixel(x, y, Color(h.r, h.g, h.b, img.get_pixel(x, y).a))
	base.clear()
var base := {}

# ───── в файл ─────

func _save(id: String) -> void:
	for p: Dictionary in bag:
		var q: Dictionary = mats[p["mat"]]
		if q.has("m"):
			for u: Vector2 in p["uv"]:
				q["lo"] = q["lo"].min(u)
				q["hi"] = q["hi"].max(u)
	var list := []
	for i in mats.size():
		var q: Dictionary = mats[i]
		if q.has("img"):
			list.append([i, Vector2i(q["img"].get_size()), Rect2i(Vector2i.ZERO, q["img"].get_size()), Vector2i(q["img"].get_size())])
			continue
		if q["hi"].x < q["lo"].x:
			continue
		var t: Texture2D = q["m"].get_shader_parameter("tex")
		var ratio := 1.0 if t == null else float(t.get_height()) / t.get_width()
		var full := Vector2i(q["size"], int(q["size"] * ratio))
		var a := Vector2i((q["lo"] * Vector2(full)).floor()) - Vector2i.ONE * 3
		var b := Vector2i((q["hi"] * Vector2(full)).ceil()) + Vector2i.ONE * 3
		a = a.clamp(Vector2i.ZERO, full)
		b = b.clamp(Vector2i.ZERO, full)
		var got := _paint(q, Rect2i(a, b - a), full)
		q["img"] = got[0]
		q["mask"] = got[1]
		_tattoo(q, Rect2i(a, b - a), full, i)
		list.append([i, b - a, Rect2i(a, b - a), full])
	# укладка: от высоких к низким, каждая картинка — в самый верхний свободный угол
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[1].y > y[1].y)
	var atlas := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var mask := Image.create(SIDE, SIDE, false, Image.FORMAT_RGB8)
	var laid: Array[Rect2i] = []
	var y := 0
	var place := {}
	for e: Array in list:
		var at := Vector2i(0, SIDE)
		var corners: Array[Vector2i] = [Vector2i.ZERO]
		for r: Rect2i in laid:
			corners.append_array([Vector2i(r.end.x, r.position.y), Vector2i(r.position.x, r.end.y), Vector2i(0, r.end.y)])
		for c: Vector2i in corners:
			var me := Rect2i(c, e[1] + Vector2i(4, 4))
			if me.end.x <= SIDE + 4 and (c.y < at.y or c.y == at.y and c.x < at.x) and not laid.any(func(r: Rect2i) -> bool: return r.intersects(me)):
				at = c
		laid.append(Rect2i(at, e[1] + Vector2i(4, 4)))
		y = maxi(y, at.y + e[1].y)
		if y > SIDE:
			push_error("не влезло на картинку: " + id)
		atlas.blit_rect(mats[e[0]]["img"], Rect2i(Vector2i.ZERO, e[1]), at)
		mask.blit_rect(mats[e[0]]["mask"], Rect2i(Vector2i.ZERO, e[1]), at)
		place[e[0]] = [at, e[2].position, e[3]]
	print("  занято по высоте ", y, " из ", SIDE)
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var T := PackedFloat32Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	for p: Dictionary in bag:
		var from := V.size()
		var pl: Array = place[p["mat"]]
		V.append_array(p["v"])
		N.append_array(p["n"])
		B.append_array(p["b"])
		W.append_array(p["w"])
		for i in p["v"].size():
			U.append((p["uv"][i] * Vector2(pl[2]) - Vector2(pl[1]) + Vector2(pl[0])) / SIDE)
			T.append_array([0.0, 0.0, 1.0, 1.0])      # куда смотрит голова: поворачивается вместе с костью (goblin.gdshader)
			C.append(Color(1.0 if p["skin"] or p.has("flesh") else 0.0, 1.0 if p["face"] else 0.0, 1.0 if p["hair"] else 0.0, p["ao"][i].r if p.has("ao") else 1.0))
		for i: int in p["i"]:
			I.append(from + i)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V
	a[Mesh.ARRAY_NORMAL] = N
	a[Mesh.ARRAY_TANGENT] = T
	a[Mesh.ARRAY_COLOR] = C
	a[Mesh.ARRAY_TEX_UV] = U
	a[Mesh.ARRAY_BONES] = B
	a[Mesh.ARRAY_WEIGHTS] = W
	a[Mesh.ARRAY_INDEX] = I
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	var mesh := im.get_mesh()
	mesh.resource_name = id
	var j := PackedVector3Array(joint)
	mesh.set_meta("joints", j)
	print("  ", bag.map(func(p: Dictionary) -> String: return "%s %d" % [String(p["nm"]).left(24), p["i"].size() / 3]))
	print("  треугольников ", I.size() / 3, ", упрощений ", im.get_surface_lod_count(0), ", кости рук ", joint[13], " таз ", joint[0].y)
	print("  ", error_string(ResourceSaver.save(mesh, out + id + ".res", ResourceSaver.FLAG_COMPRESS)))
	atlas.save_png(out + id + "_c.png")
	mask.resize(1024, 1024, Image.INTERPOLATE_BILINEAR)
	mask.save_png(out + id + "_m.png")
