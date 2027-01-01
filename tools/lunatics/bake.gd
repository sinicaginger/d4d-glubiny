extends SceneTree
## ЛУНАТИКИ: собирает models/anime/lunatics/<имя>.res (сетка и суставы), <имя>_c.png (краска) и <имя>_m.png (свечение, блеск, металл).
##   xvfb-run godot --script res://tools/lunatics/bake.gd -- [имя…] [out=папка]     (нужна видеокарта или lavapipe: картинки героев лежат на ней)
## Тело, лицо, волосы, уши и одежда — те же части, что у «Своего героя» (HeroMaker, CC0), оружие — AnimeGear. Здесь их складывают в одну сетку
## с одной картинкой: лунатик рисуется одним вызовом. Кто какой — WHO. Остальное — README.md рядом.

# sex 0 девушка, 1 парень; остальное — поля mk_* из HeroLookDef. empty — глаза открыты, но пустые (у других всегда закрыты)
const WHO := {
	"thief": {"sex": 0, "ears": 4, "front": 0, "back": 5, "hair": "e9d8c4", "shape": 1, "skin": "f3e2dc", "top": 3, "cloth": "c6cfe1", "cloth2": "9eaecc", "low": "bfc8da", "leather": "8a8790", "right": "kinzhal"},
	"thief_b": {"sex": 0, "ears": 5, "front": 4, "back": 5, "hair": "d8dcee", "shape": 7, "face": -0.5, "skin": "aaa9b9", "top": 3, "cloth": "5b5376", "cloth2": "887fa5", "low": "423c57", "leather": "5c5562", "right": "kinzhal", "left": "kinzhal", "empty": true},
	"archer": {"sex": 1, "ears": 4, "front": 0, "back": 1, "hair": "d8c49c", "shape": 1, "skin": "f0dcd2", "top": 1, "bottom": 1, "cloth": "8496af", "cloth2": "d8d9da", "low": "a1a4ac", "leather": "7d766f", "left": "korotkiy_luk"},
	"archer_b": {"sex": 1, "ears": 5, "front": 5, "back": 1, "hair": "cfd3e8", "shape": 6, "face": -0.5, "skin": "a5a4b5", "top": 2, "bottom": 1, "cloth": "4b4a6a", "cloth2": "726f92", "low": "3b384d", "leather": "5c5562", "left": "korotkiy_luk", "empty": true},
	"thief_big": {"sex": 1, "ears": 5, "front": 5, "back": 5, "hair": "dde0f1", "shape": 6, "face": -0.6, "skin": "a3a1b3", "top": 3, "bottom": 1, "cloth": "3c3559", "cloth2": "813747", "low": "2f2b3d", "leather": "4a4552", "right": "sablya", "belts": false, "tops": 640, "empty": true},
	"archer_big": {"sex": 1, "ears": 4, "front": 4, "back": 5, "hair": "eadfc8", "shape": 1, "skin": "f0e0da", "top": 3, "bottom": 1, "cloth": "9eb1d4", "cloth2": "e4e3e0", "low": "bfc3cf", "leather": "8a8790", "left": "dlinnyy_luk", "belts": false, "tops": 640},
}
const SIDE := 2048
const MORE := ["earL", "earR", "tail"]      # кости сверх человеческих: уши и хвост волос

var joint: Array[Vector3] = []       # суставы, м (рост героя)
var bag: Array = []                  # части: {v, n, uv, b, w, i, col, tg, mat}
var mats: Array = []                 # [{img, mask, size, skin…}]
var S: Dictionary
var eye := Vector3.ZERO
var out := "res://models/anime/lunatics/"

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
	for k: Array in [["sex", "mk_sex"], ["front", "mk_front"], ["back", "mk_back"], ["extra", "mk_extra"], ["shape", "mk_eye_shape"], ["brow", "mk_brow"], ["face", "mk_face"], ["build", "mk_build"], ["ears", "mk_ears"], ["belts", "mk_belts"],
			["top", "mk_top"], ["bottom", "mk_bottom"], ["shoes", "mk_shoes"], ["neck", "mk_neck"]]:
		if S.has(k[0]):
			d.set(k[1], S[k[0]])
	d.mk_shoes = 0
	d.mk_bracers = false
	d.mk_neck = 0
	d.mk_brow = 0
	d.mk_smile = 0.0
	d.mk_belts = S.get("belts", true)
	for k: Array in [["skin", "mk_skin"], ["hair", "mk_hair"], ["cloth", "mk_cloth"], ["cloth2", "mk_cloth2"], ["low", "mk_low"], ["leather", "mk_leather"]]:
		d.set(k[1], Color(String(S[k[0]])))
	var n: Node3D = (load("res://models/hero_rig.tscn") as PackedScene).instantiate()
	n.set_script(null)
	n.set_meta("hero_self", true)
	root.add_child(n)
	HeroVox.apply(n, d, StandardMaterial3D.new())
	var me: VrmHero = HeroVox._find_skel(n).get_node("VrmHero")
	_take(me)
	n.free()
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
			if mname == "Face":      # куда уходят точки, когда глаз закрыт
				p["sh"] = PackedVector3Array()
				var shut: PackedVector3Array = mi.mesh.surface_get_blend_shape_arrays(s)[0][Mesh.ARRAY_VERTEX]
				for i in V.size():
					p["sh"].append(to * shut[i] - to * V[i])
			if mname == "ElfEars":      # уши на своих костях: вздрагивают
				p["ear"] = true
				for i in V.size():
					var at := Vector3(signf(p["v"][i].x) * 0.082, 0, 0)
					var b := 22 if at.x > 0.0 else 23
					p["b"][i * 4] = b
					p["w"][i * 4] = 1.0
					for q in [1, 2, 3]:
						p["w"][i * 4 + q] = 0.0
				for b in [22, 23]:
					joint[b] = joint[5] + Vector3(0.082 if b == 22 else -0.082, 0.044, 0.0)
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
			if "Highlight" in nm:      # блика в пустом глазу нет
				continue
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
	if p.has("sh"):
		o["sh"] = PackedVector3Array()
	for i in ix:
		if not to.has(i):
			to[i] = to.size()
			o["v"].append(p["v"][i])
			o["n"].append(p["n"][i])
			o["uv"].append(p["uv"][i])
			if p.has("ao"):
				o["ao"].append(p["ao"][i])
			if p.has("sh"):
				o["sh"].append(p["sh"][i])
			for k in 4:
				o["b"].append(p["b"][i * 4 + k])
				o["w"].append(p["w"][i * 4 + k])
		o["i"].append(to[i])
	return o

# ───── краски ─────

const SIZE := {"Body": 1024, "Hair": 512, "Skin": 640, "Mouth": 128, "EyeIris": 384, "Highlight": 192, "EyeWhite": 128, "Brow": 256, "Eyelash": 320, "Eyeline": 320, "Tops": 820, "Bottoms": 512, "Shoes": 700, "Bracers": 560, "Scarf": 384, "Gear": 384, "ElfEar": 192}

func _mat(m: ShaderMaterial, mname: String, nm: String) -> int:
	for i in mats.size():
		if mats[i]["m"] == m or (mname == "Body" and mats[i]["nm"] == "Body"):
			return i
	var key := "Body" if mname == "Body" else ("Hair" if nm == "HAIR" else "")
	if key == "":
		for k: String in ["ElfEar", "Mouth", "EyeIris", "Highlight", "EyeWhite", "Brow", "Eyelash", "Eyeline", "Tops", "Bottoms", "Shoes", "Bracers", "Scarf", "Gear"]:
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
	var empty: bool = S.get("empty", false)
	if iris:      # радужка едва видна, зрачка нет
		A = Color("ffe2b8").srgb_to_linear()
		B = Color("ffb070").srgb_to_linear()
		C = Color("fff6e2").srgb_to_linear()
		D = C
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
				t = t * Color(1.0, 0.91, 0.80)
			t.a = al2
			var g := msk.get_pixel(px, py) if msk != null else Color.BLACK
			c.set_pixel(x, y, t.clamp().linear_to_srgb())
			k.set_pixel(x, y, Color((0.75 if iris else (0.5 if white else 0.0)) if empty else 0.0, g.g, g.b))
	return [c, k]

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
		k.append(Vector3.ONE)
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
			if p.has("sh"):
				p["sh"][i] /= crown
	joint = to

# ───── раскраска кожи ─────

func _skin(o: Color, p: Vector3, face: bool) -> Color:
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
					img.set_pixel(x, y, base[id] if p.has("ear") else _skin(base[id], a + (b - a) * w1 + (c - a) * w2, p["face"]))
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
	var H := PackedFloat32Array()      # веки: CUSTOM0
	for p: Dictionary in bag:
		var from := V.size()
		var pl: Array = place[p["mat"]]
		V.append_array(p["v"])
		N.append_array(p["n"])
		B.append_array(p["b"])
		W.append_array(p["w"])
		for i in p["v"].size():
			var h: Vector3 = p["sh"][i] if p.has("sh") else Vector3.ZERO
			H.append_array([h.x, h.y, h.z])
			U.append((p["uv"][i] * Vector2(pl[2]) - Vector2(pl[1]) + Vector2(pl[0])) / SIDE)
			T.append_array([0.0, 0.0, 1.0, 1.0])      # куда смотрит голова: поворачивается вместе с костью (lunatic.gdshader)
			C.append(Color(1.0 if p["skin"] else 0.0, 1.0 if p["face"] else 0.0, 1.0 if p["hair"] else 0.0, p["ao"][i].r if p.has("ao") else 1.0))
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
	a[Mesh.ARRAY_CUSTOM0] = H
	a[Mesh.ARRAY_INDEX] = I
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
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
