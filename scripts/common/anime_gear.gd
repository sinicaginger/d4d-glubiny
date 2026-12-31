@tool
class_name AnimeGear
extends RefCounted
## АНИМЕ-ВЕЩИ НА ГЕРОЕ ИЗ ФАЙЛА (VrmHero): models/anime_gear/<модель иконки>.glb — свои модели поверх героя, не части VRoid.
## Сшиты по одной мерке (REF), а на другого героя садятся по его телу: мерка снимается с кожи и костей.
## Что закрыто бронёй (COVER), того под ней нет: рубаха, пояса и волосы сквозь металл не лезут.
## Узлы в файле: chest, spine, hips, head, forearm_L, hand_L, shin_L, foot_L… и вспомогательные: pad — наплечник, elbow — локоть,
## knee — колено, tas — пластина на бедре, skirt — юбка. Собирает файлы tools/anime_gear/make.py; можно править в Blender.

const DIR := "res://models/anime_gear/"
# узел → кость человека
const BONE := {"chest": "upperChest", "spine": "spine", "hips": "hips", "head": "head", "forearm": "LowerArm", "hand": "Hand", "shin": "LowerLeg", "foot": "Foot"}
# вспомогательная кость: чей сустав и какая доля его поворота
const HELP := {"pad": ["UpperArm", 0.5], "elbow": ["LowerArm", 0.5], "knee": ["LowerLeg", 0.5], "tas": ["UpperLeg", 0.75]}
# что прячется: место тела, от, до (место по мерке: туловище, ноги, голова — высота; рука — 0…1 плечо, 1…2 предплечье), что: all — всё, body — всё, кроме ремней и шарфа, cloth — одежда и вещи, extra — рубаха и вещи. Нога и рука уходят ВНУТРЬ вещи: прятать их ниже её края
const COVER := {
	"armor": [["torso", 0.925, 1.215, "all"], ["torso", 1.2, 1.265, "body"], ["torso", 1.26, 1.5, "top"], ["torso", 0.6, 0.93, "cloth"], ["leg", 0.6, 0.95, "extra"], ["arm", -1.0, 0.42, "all"], ["arm", 1.38, 2.0, "all"], ["hand", 0.0, 1.0, "all"]],
	"greaves": [["leg", -1.0, 0.33, "all"], ["leg", 0.3, 0.47, "cloth"], ["foot", 0.0, 1.0, "all"]],
	"helmet": [["head", 1.44, 3.0, "extra"]]}
const HELM := {"helmet": true}     # волосы приминаются под купол
const GLOVE := {"armor": true}     # на кистях перчатки: своя сетка по руке героя
const WIDE := {"armor": 0.16}      # юбка и пластины широкие: опущенные руки дальше от бока, рад

const HOLD := 0.115                       # где на мече держат: доля длины от навершия
const PALM := Vector3(0.018, -0.075, 0.0)  # ладонь правой руки от запястья

static var _files := {}      # имя → {stamp, nodes, tex, mask}
static var _body := {}       # файл героя → мерка и разметка вершин
static var _cut := {}        # герой + надетое → сетки без закрытого
static var _mats := {}

static func has(nm: String) -> bool:
	return ResourceLoader.exists(DIR + nm + ".glb")

## насколько ещё отвести руки: по самой широкой вещи
static func wide(list: Array) -> float:
	var o := 0.0
	for w: Dictionary in list:
		o = maxf(o, WIDE.get(w["model"], 0.0) if has(w["model"]) else 0.0)
	return o

static func reset() -> void:
	_files.clear()
	_body.clear()
	_cut.clear()
	_mats.clear()

static func _file(nm: String) -> Dictionary:
	if _files.has(nm):
		return _files[nm]
	var root := (load(DIR + nm + ".glb") as PackedScene).instantiate()
	var o := {"nodes": {}}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		o["nodes"][String(mi.name)] = mi.mesh
		var m := mi.mesh.surface_get_material(0) as BaseMaterial3D
		if m != null:
			o["tex"] = m.albedo_texture
			o["mask"] = m.metallic_texture if m.metallic_texture != null else m.roughness_texture
	root.free()
	_files[nm] = o
	return o

static func material(nm: String, ov := {}) -> ShaderMaterial:
	var key := "%s|%s" % [nm, ov.get("W", "")]
	if not _mats.has(key):
		var f := _file(nm)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/gear_toon.gdshader")
		m.set_shader_parameter("tex", f["tex"])
		m.set_shader_parameter("mask", f["mask"])
		var c := AnimeBody.conf()
		m.set_shader_parameter("rim", c.rim)
		m.set_shader_parameter("soft", c.soft)
		if ov.has("W"):      # редкость: сталь чуть окрашена
			var w: Color = ov["W"]
			m.set_shader_parameter("steel", Color.WHITE.lerp(w / maxf(w.v, 0.01), 0.4))
		_mats[key] = m
	return _mats[key]

## оружие в руке: сетка и материал; пусто — такой аниме-модели нет
static func weapon(nm: String) -> Dictionary:
	if nm == "" or not has(nm):
		return {}
	var f := _file(nm)
	return {"mesh": f["nodes"].values()[0], "mat": material(nm)}

# ───── мерка ─────
# Всё ниже — в месте модели, лицом к +z, без общего размера.

const TY := [0.70, 0.76, 0.82, 0.88, 0.94, 1.0, 1.06, 1.12, 1.18, 1.24]
const TT := [0.15, 0.35, 0.55, 0.75, 0.92]
# мерка «Странницы»: по ней сшиты все вещи (снята этим же кодом: AnimeGear.measure)
static var REF: Dictionary = _ref()

static func _ref() -> Dictionary:
	var p := DIR + "mera.json"
	return (load(p) as JSON).data if ResourceLoader.exists(p) else {}

# кость → место тела
static func _places(bones: Dictionary) -> Dictionary:
	var o := {}
	for k: String in bones:
		var n: String = bones[k]
		if k in ["hips", "spine", "chest", "upperChest", "neck"]: o[n] = "torso"
		elif k in ["head", "leftEye", "rightEye", "jaw"]: o[n] = "head"
		elif k.ends_with("UpperArm") or k.ends_with("LowerArm"): o[n] = "arm"
		elif k.ends_with("UpperLeg") or k.ends_with("LowerLeg"): o[n] = "leg"
		elif k.ends_with("Foot") or k.ends_with("Toes"): o[n] = "foot"
		elif k.begins_with("left") and not k.ends_with("Shoulder") or k.begins_with("right") and not k.ends_with("Shoulder"): o[n] = "hand"
		elif k.ends_with("Shoulder"): o[n] = "torso"
	return o

static func _joints(sk: Skeleton3D, bones: Dictionary, turn: Basis) -> Dictionary:
	var j := {}
	for k: String in bones:
		var i := sk.find_bone(bones[k])
		if i >= 0:
			j[k] = turn * sk.get_bone_global_rest(i).origin
	if not j.has("spine"): j["spine"] = (j["hips"] as Vector3) + Vector3(0, 0.06, 0)
	if not j.has("neck"): j["neck"] = (j["head"] as Vector3) - Vector3(0, 0.07, 0)
	if not j.has("chest"): j["chest"] = (j["spine"] as Vector3).lerp(j["neck"], 0.35)
	if not j.has("upperChest"): j["upperChest"] = (j["chest"] as Vector3).lerp(j["neck"], 0.5)
	return j

## разметка модели героя: где какая вершина, мерка тела
static func measure(sk: Skeleton3D, bones: Dictionary, turn: Basis) -> Dictionary:
	var pl := _places(bones)
	var o := {"j": {}, "mesh": {}}
	var j := _joints(sk, bones, turn)
	for k: String in ["hips", "spine", "chest", "upperChest", "neck", "head", "leftUpperArm", "leftLowerArm", "leftHand", "leftMiddleProximal", "leftUpperLeg", "leftLowerLeg", "leftFoot"]:
		if j.has(k):
			var p: Vector3 = j[k]
			o["j"][k] = [p.x, p.y, p.z]
	var pts := {"torso": [], "arm": [], "leg": [], "foot": [], "head": []}      # точки кожи (нет кожи — одежды)
	var spare := {"torso": [], "arm": [], "leg": [], "foot": [], "head": []}
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", false, false):
		var rows := []
		for s in mi.mesh.get_surface_count():
			var nm := mi.mesh.surface_get_material(s).resource_name.to_upper()
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bi: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] != null else PackedInt32Array()
			var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
			var kind := "hair" if "HAIR" in nm else ("skin" if "SKIN" in nm else ("face" if "FACE" in nm or "EYE" in nm else ("top" if "TOPS" in nm or "ONEPIECE" in nm else "cloth" if "BOTTOMS" in nm or "SHOES" in nm else "extra")))
			var n := bi.size() / maxi(v.size(), 1)
			var names := {}
			var g := PackedVector3Array()
			g.resize(v.size())
			var w := PackedStringArray()
			w.resize(v.size())
			for i in v.size():
				var p := turn * v[i]
				g[i] = p
				var best := 0
				for q in range(1, n):
					if bw[i * n + q] > bw[i * n + best]:
						best = q
				var b := bi[i * n + best] if n > 0 else -1
				if not names.has(b):
					var bn := ""
					if b >= 0:
						bn = String(mi.skin.get_bind_name(b)) if mi.skin != null else sk.get_bone_name(b)
						if bn == "" and mi.skin != null:
							bn = sk.get_bone_name(mi.skin.get_bind_bone(b))
					var up := sk.find_bone(bn)      # складки и грудь на своих косточках — туда же, где их основа; вещицы (шарф) — сами по себе
					while not pl.has(bn) and up >= 0 and kind in ["skin", "top", "cloth"]:
						up = sk.get_bone_parent(up)
						bn = sk.get_bone_name(up) if up >= 0 else ""
					names[b] = pl.get(bn, "")
				w[i] = names[b]
				var at: String = w[i]
				if pts.has(at) and p.x > -0.001 and (kind in ["skin", "cloth", "top"]):
					(pts if kind == "skin" else spare)[at].append(p)
			rows.append({"kind": kind, "place": w, "g": g})
		o["mesh"][String(mi.name)] = rows
	for k: String in pts:
		if pts[k].size() < 60:
			pts[k] = spare[k]
	o["m"] = _size(o["j"], pts)
	return o

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

# высота по мерке → высота у героя, и обратно
const TJ := ["leftFoot", "leftLowerLeg", "leftUpperLeg", "hips", "spine", "chest", "upperChest", "neck", "head"]
static func _climb(y: float, a: Dictionary, b: Dictionary) -> float:
	var y0 := 0.0
	var z0 := 0.0
	for k: String in TJ:
		var y1: float = a[k][1]
		var z1: float = b[k][1]
		if y <= y1:
			return z0 + (y - y0) * (z1 - z0) / maxf(y1 - y0, 0.001)
		y0 = y1
		z0 = z1
	return z0 + (y - y0) * (z0 / maxf(y0, 0.01))

static func _size(j: Dictionary, pts: Dictionary) -> Dictionary:
	var m := {}
	var rj: Dictionary = REF.get("j", j)
	# туловище: полширины, перед, спина на каждой высоте
	var t := []
	for y: float in TY:
		var h := _climb(y, rj, j)
		var q := [0.0, -1.0, 1.0]
		for p: Vector3 in pts["torso"] + pts["leg"]:
			if absf(p.y - h) < 0.014:
				q = [maxf(q[0], p.x), maxf(q[1], p.z), minf(q[2], p.z)]
		t.append(q if q[0] > 0.0 else (t[-1] if not t.is_empty() else [0.1, 0.09, -0.05]))
	m["torso"] = t
	# рука и нога: средний радиус вдоль кости
	for c: Array in [["arm", "leftUpperArm", "leftLowerArm"], ["fore", "leftLowerArm", "leftHand"], ["thigh", "leftUpperLeg", "leftLowerLeg"], ["shin", "leftLowerLeg", "leftFoot"]]:
		var a := _v(j[c[1]])
		var ax := _v(j[c[2]]) - a
		var l2 := ax.length_squared()
		var r := []
		for k: float in TT:
			var s := 0.0
			var n := 0
			for p: Vector3 in pts["arm" if c[0] in ["arm", "fore"] else "leg"]:
				var u := (p - a).dot(ax) / l2
				if absf(u - k) < 0.07:
					s += (p - a - ax * u).length()
					n += 1
			r.append(s / n if n > 0 else (r[-1] if not r.is_empty() else 0.03))
		m[c[0]] = r
	for k: String in ["foot", "head"]:
		var lo := Vector3.ONE * 9.0
		var hi := -lo
		for p: Vector3 in pts[k]:
			if k == "foot" or p.y > j["head"][1] + 0.05:
				lo = lo.min(p)
				hi = hi.max(p)
		m[k] = [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z]
	return m

static func _pick(a: Array, xs: Array, x: float, c := -1) -> float:      # значение между замерами
	for i in range(1, xs.size()):
		if x <= xs[i] or i == xs.size() - 1:
			var k := clampf((x - xs[i - 1]) / (xs[i] - xs[i - 1]), 0.0, 1.0)
			return lerpf(a[i - 1], a[i], k) if c < 0 else lerpf(a[i - 1][c], a[i][c], k)
	return 1.0

static func _rate(a: float, b: float) -> float:
	return clampf(b / maxf(a, 0.001), 0.6, 1.8)

## точка вещи (по мерке) → точка на герое; b — его мерка
static func _fit(p: Vector3, zone: String, b: Dictionary) -> Vector3:
	var rj: Dictionary = REF["j"]
	var rm: Dictionary = REF["m"]
	var j: Dictionary = b["j"]
	var m: Dictionary = b["m"]
	var side := -1.0 if p.x < 0.0 else 1.0
	var q := Vector3(p.x * side, p.y, p.z)
	match zone:
		"chest", "spine", "hips", "tas", "skirt":
			var y := _climb(p.y, rj, j)
			var c0 := (_pick(rm["torso"], TY, p.y, 1) + _pick(rm["torso"], TY, p.y, 2)) * 0.5
			var c1 := (_pick(m["torso"], TY, p.y, 1) + _pick(m["torso"], TY, p.y, 2)) * 0.5
			var h0 := _pick(rm["torso"], TY, p.y, 1) - c0
			var h1 := _pick(m["torso"], TY, p.y, 1) - c1
			q = Vector3(q.x * _rate(_pick(rm["torso"], TY, p.y, 0), _pick(m["torso"], TY, p.y, 0)), y, c1 + (q.z - c0) * _rate(h0, h1))
		"pad":
			var r := (_rate(rj["leftUpperArm"][0], j["leftUpperArm"][0]) + _rate(rm["arm"][0], m["arm"][0])) * 0.5
			q = _v(j["leftUpperArm"]) + (q - _v(rj["leftUpperArm"])) * r
		"elbow", "forearm":
			q = _limb(q, "leftLowerArm", "leftHand", "fore", rj, rm, j, m)
		"knee", "shin":
			q = _limb(q, "leftLowerLeg", "leftFoot", "shin", rj, rm, j, m)
		"hand":
			var r := _rate((_v(rj["leftMiddleProximal"]) - _v(rj["leftHand"])).length(), (_v(j.get("leftMiddleProximal", rj["leftMiddleProximal"])) - _v(j["leftHand"])).length()) if j.has("leftMiddleProximal") else 1.0
			q = _v(j["leftHand"]) + (q - _v(rj["leftHand"])) * r
		"foot", "head":
			var a: Array = rm[zone]
			var c: Array = m[zone]
			for i in 3:
				var k := _rate(a[i + 3] - a[i], c[i + 3] - c[i])
				if zone == "foot" and i == 1:
					q.y = q.y * _rate(rj["leftFoot"][1], j["leftFoot"][1])      # от земли
				elif zone == "head" and i == 1:
					q.y = c[4] + (q.y - a[4]) * _rate(a[4] - rj["head"][1], c[4] - j["head"][1])
				else:
					q[i] = (c[i] + c[i + 3]) * 0.5 + (q[i] - (a[i] + a[i + 3]) * 0.5) * k
			if zone == "head":
				q.x = p.x * side * _rate(a[3], c[3])
	return Vector3(q.x * side, q.y, q.z)

static func _limb(p: Vector3, a: String, b: String, k: String, rj: Dictionary, rm: Dictionary, j: Dictionary, m: Dictionary) -> Vector3:
	var a0 := _v(rj[a])
	var x0 := _v(rj[b]) - a0
	var a1 := _v(j[a])
	var x1 := _v(j[b]) - a1
	var u := (p - a0).dot(x0) / x0.length_squared()
	var r := _rate(_pick(rm[k], TT, u), _pick(m[k], TT, u))
	return a1 + x1 * u + Quaternion(x0.normalized(), x1.normalized()) * (p - a0 - x0 * u) * r

# ───── надеть ─────

## me — собранный герой (VrmHero), list — надетое: [{slot, model, ov}]. Возвращает вспомогательные кости: [кость, за чьим поворотом, доля]
static func dress(sk: Skeleton3D, bones: Dictionary, turn: Basis, list: Array, file: String) -> Array:
	var on := []
	for w: Dictionary in list:
		if COVER.has(w["model"]) and has(w["model"]):
			on.append(w)
	if on.is_empty() or REF.is_empty():
		return []
	if not _body.has(file):
		_body[file] = measure(sk, bones, turn)
	var b: Dictionary = _body[file]
	var names := on.map(func(w: Dictionary) -> String: return w["model"])
	names.sort()
	var key := file + "|" + ",".join(names)
	if not _cut.has(key):
		_cut[key] = _cutting(sk, b, names, turn)
	var cut: Dictionary = _cut[key]
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", false, false):
		if cut.has(String(mi.name)):
			mi.mesh = cut[String(mi.name)]
	# вспомогательные кости
	var help := []
	for h: String in HELP:
		for s: String in ["left", "right"]:
			var i := sk.find_bone(bones.get(s + HELP[h][0], ""))
			if i < 0:
				continue
			var n := sk.add_bone("gear_%s_%s" % [h, "L" if s == "left" else "R"])
			sk.set_bone_parent(n, sk.get_bone_parent(i))
			sk.set_bone_rest(n, sk.get_bone_rest(i))
			sk.reset_bone_pose(n)
			help.append([n, i, HELP[h][1]])
	for w: Dictionary in on:
		var k2 := "%s|%s|gear" % [file, w["model"]]
		if not _cut.has(k2):
			_cut[k2] = _sew(sk, bones, turn, w["model"], b)
		var mi := MeshInstance3D.new()
		mi.name = "Gear_" + String(w["model"])
		mi.mesh = _cut[k2]
		mi.material_override = material(w["model"], w.get("ov", {}))
		mi.set_meta("hero_vox", true)
		mi.extra_cull_margin = 0.3
		sk.add_child(mi)
		mi.skeleton = NodePath("..")
		if GLOVE.has(w["model"]) and cut.has("glove"):
			var gl := MeshInstance3D.new()
			gl.name = "Gear_glove"
			gl.mesh = cut["glove"]
			gl.skin = cut["glove_skin"]
			gl.material_override = mi.material_override
			gl.set_meta("hero_vox", true)
			sk.add_child(gl)
			gl.skeleton = NodePath("..")
	return help

# сетка вещи по фигуре, с весами костей
static func _sew(sk: Skeleton3D, bones: Dictionary, turn: Basis, nm: String, b: Dictionary) -> ArrayMesh:
	var inv := turn.inverse()
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	var nodes: Dictionary = _file(nm)["nodes"]
	for node: String in nodes:
		var zone := node.get_slice("_", 0)
		if not (BONE.has(zone) or HELP.has(zone) or zone == "skirt"):
			continue
		var s := "left" if node.ends_with("_L") else "right"
		var bone := 0
		if BONE.has(zone):
			var h: String = BONE[zone]
			if h == "upperChest" and not bones.has(h):
				h = "chest" if bones.has("chest") else "spine"
			bone = sk.find_bone(bones.get(h if h == h.to_lower() or h == "upperChest" else s + h, ""))
		elif HELP.has(zone):
			bone = sk.find_bone("gear_%s_%s" % [zone, node.right(1)])
		var hips := sk.find_bone(bones["hips"])
		var tl := sk.find_bone("gear_tas_L")
		var tr := sk.find_bone("gear_tas_R")
		var a := (nodes[node] as Mesh).surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var base := V.size()
		for i in v.size():
			var p := v[i]
			V.append(inv * _fit(p, zone, b))
			N.append((inv * n[i]).normalized())
			if zone == "skirt":
				var k := smoothstep(0.93, 0.80, p.y)
				var l := smoothstep(-0.07, 0.07, p.x)
				B.append_array([hips, tl, tr, 0])
				W.append_array([1.0 - k, k * l, k * (1.0 - l), 0.0])
			else:
				B.append_array([maxi(bone, 0), 0, 0, 0])
				W.append_array([1.0, 0.0, 0.0, 0.0])
		U.append_array(a[Mesh.ARRAY_TEX_UV])
		C.append_array(a[Mesh.ARRAY_COLOR])
		for i: int in a[Mesh.ARRAY_INDEX]:
			I.append(base + i)
	o[Mesh.ARRAY_VERTEX] = V
	o[Mesh.ARRAY_NORMAL] = N
	o[Mesh.ARRAY_COLOR] = C
	o[Mesh.ARRAY_TEX_UV] = U
	o[Mesh.ARRAY_BONES] = B
	o[Mesh.ARRAY_WEIGHTS] = W
	o[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
	return m

# что закрыто: {имя сетки: сетка без закрытых граней}, перчатки
static func _cutting(sk: Skeleton3D, b: Dictionary, names: Array, turn: Basis) -> Dictionary:
	var out := {}
	var j: Dictionary = b["j"]
	var rj: Dictionary = REF["j"]
	var zones := {}
	for nm: String in names:
		for z: Array in COVER[nm]:
			zones.get_or_add(z[0], []).append([z[1], z[2], z[3]])
	var helm := names.any(func(n: String) -> bool: return HELM.has(n))
	var gloved := names.any(func(n: String) -> bool: return GLOVE.has(n))
	var ea := _v(j["leftUpperArm"])
	var eb := _v(j["leftLowerArm"])
	var ec := _v(j["leftHand"])
	var inv := turn.inverse()
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", false, false):
		var rows: Array = b["mesh"].get(String(mi.name), [])
		if rows.is_empty() or mi.mesh.get_blend_shape_count() > 0:
			continue
		var am := ArrayMesh.new()
		am.resource_name = mi.mesh.resource_name
		var changed := false
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var row: Dictionary = rows[s]
			var kind: String = row["kind"]
			var g: PackedVector3Array = row["g"]
			var place: PackedStringArray = row["place"]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if kind == "hair":
				if helm:
					a[Mesh.ARRAY_VERTEX] = _press(g, b, inv)
					changed = true
			elif kind != "face":
				var hid := PackedByteArray()
				hid.resize(g.size())
				for i in g.size():
					if not zones.has(place[i]):
						continue
					var x := 0.5
					var p := g[i]
					p.x = absf(p.x)
					match place[i]:
						"torso", "leg", "head":
							x = _climb(p.y, j, rj)
						"arm":
							var u := (p - ea).dot(eb - ea) / (eb - ea).length_squared()
							x = u if u < 1.0 else 1.0 + maxf(0.0, (p - eb).dot(ec - eb) / (ec - eb).length_squared())
					for z: Array in zones[place[i]]:
						if x >= z[0] and (x <= z[1] or z[1] == 2.0) and (z[2] == "all" or z[2] == "body" and kind != "extra" or z[2] == kind or z[2] == "cloth" and kind != "skin" or z[2] == "extra" and kind in ["extra", "top"]):
							hid[i] = 1
				if gloved and kind == "skin":
					_gloves(a, place, idx, mi, out)
				if kind == "extra":
					_whole(idx, g, hid)
				var keep := PackedInt32Array()
				for t in range(0, idx.size(), 3):
					if hid[idx[t]] + hid[idx[t + 1]] + hid[idx[t + 2]] < 3:
						keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
				changed = changed or keep.size() < idx.size()
				if keep.is_empty():
					continue
				a[Mesh.ARRAY_INDEX] = keep
			var fl := (mi.mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fl)
			am.surface_set_material(am.get_surface_count() - 1, mi.mesh.surface_get_material(s))
		if changed:
			out[String(mi.name)] = am
	return out

# вещица (ремень, сумка, пряжка) прячется целиком, если закрыта хотя бы на треть
static func _whole(idx: PackedInt32Array, g: PackedVector3Array, hid: PackedByteArray) -> void:
	var up := PackedInt32Array()
	up.resize(g.size())
	var at := {}
	for i in g.size():
		var k := Vector3i((g[i] * 20000.0).round())
		up[i] = at.get_or_add(k, i)
	var root := func(i: int) -> int:
		while up[i] != i:
			up[i] = up[up[i]]
			i = up[i]
		return i
	for t in range(0, idx.size(), 3):
		var r: int = root.call(idx[t])
		for q in [idx[t + 1], idx[t + 2]]:
			var e: int = root.call(q)
			if e != r:
				up[e] = r
	var n := {}
	for i in g.size():
		var r: int = root.call(i)
		var c: Vector2i = n.get(r, Vector2i.ZERO)
		n[r] = c + Vector2i(1, hid[i])
	for i in g.size():
		var c: Vector2i = n[root.call(i)]
		hid[i] = 1 if c.y * 3 >= c.x else 0

# перчатка: кисть героя, чуть толще, цветом кожи из картинки вещи
static func _gloves(a: Array, place: PackedStringArray, idx: PackedInt32Array, mi: MeshInstance3D, out: Dictionary) -> void:
	var at := {}
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bi: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var k := bi.size() / v.size()
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	var gu: PackedVector2Array = (_file("armor")["nodes"]["glove"] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var lo := gu[0]
	var hi := gu[0]
	for q in gu:
		lo = lo.min(q)
		hi = hi.max(q)
	for t in range(0, idx.size(), 3):
		if place[idx[t]] != "hand" or place[idx[t + 1]] != "hand" or place[idx[t + 2]] != "hand":
			continue
		for q in 3:
			var i := idx[t + q]
			if not at.has(i):
				at[i] = V.size()
				V.append(v[i] + n[i] * 0.0014)
				N.append(n[i])
				C.append(Color.WHITE)
				U.append(lo + (hi - lo) * Vector2(pingpong(v[i].x * 18.0, 1.0), pingpong(v[i].z * 18.0, 1.0)))
				B.append_array(bi.slice(i * k, i * k + k))
				W.append_array(bw.slice(i * k, i * k + k))
			I.append(at[i])
	if I.is_empty():
		return
	o[Mesh.ARRAY_VERTEX] = V
	o[Mesh.ARRAY_NORMAL] = N
	o[Mesh.ARRAY_COLOR] = C
	o[Mesh.ARRAY_TEX_UV] = U
	o[Mesh.ARRAY_BONES] = B
	o[Mesh.ARRAY_WEIGHTS] = W
	o[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if k == 8 else 0)
	out["glove"] = m
	out["glove_skin"] = mi.skin

# волосы под куполом шлема: что выше края и торчит — вжать (форма — как в make.py → helmet)
static func _press(g: PackedVector3Array, b: Dictionary, inv: Basis) -> PackedVector3Array:
	var o := PackedVector3Array()
	o.resize(g.size())
	var a: Array = REF["m"]["head"]
	var c: Array = b["m"]["head"]
	var kx := _rate(a[3], c[3])
	var kz := _rate(a[5] - a[2], c[5] - c[2])
	var ky := _rate(a[4] - REF["j"]["head"][1], c[4] - b["j"]["head"][1])
	for i in g.size():
		var p := g[i]
		var q := Vector3(p.x / kx, a[4] + (p.y - c[4]) / ky, (a[2] + a[5]) * 0.5 + (p.z - (c[2] + c[5]) * 0.5) / kz)
		var z := q.z + 0.006
		var an := absf(atan2(q.x, z))
		var rim := 1.508 - 0.026 * exp(-pow(an / 0.16, 2)) - 0.108 * smoothstep(0.95, 1.45, an) + 0.026 * smoothstep(1.9, 2.6, an)
		var w := smoothstep(rim - 0.035, rim + 0.004, q.y)
		if w > 0.0:
			q.y = minf(q.y, lerpf(q.y, 1.597, w))
			var e := clampf((q.y - 1.462) / 0.144, 0.0, 1.0)
			var r := sqrt(maxf(0.0, 1.0 - pow(e, 2.15)))
			var lim := Vector2(0.1235 * r - 0.007, (0.139 if z > 0.0 else 0.157) * r - 0.007).max(Vector2(0.002, 0.002))
			var d := Vector2(q.x / lim.x, z / lim.y).length()
			if d > 1.0:
				var f := lerpf(1.0, 1.0 / d, w)
				q.x *= f
				q.z = z * f - 0.006
			p = Vector3(q.x * kx, c[4] + (q.y - a[4]) * ky, (c[2] + c[5]) * 0.5 + (q.z - (a[2] + a[5]) * 0.5) * kz)
		o[i] = inv * p
	return o
