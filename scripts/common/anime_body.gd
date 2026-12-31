@tool
class_name AnimeBody
extends RefCounted
## ГЛАДКИЕ АНИМЕ-ЛЮДИ (HeroLookDef.figure = 5): вместо кубиков — слепленные части из models/anime/human.res, одна сетка на костях,
## мультяшный свет (shaders/anime_toon.gdshader), лицо нарисовано картинкой. Цвета, причёска и одежда — из той же внешности.
## Настройки — config/anime.tres (AnimeDef). Части лепит tools/anime/human.py.

const FIGURE := 5      # и дальше: 5 — Аниме как в Genshin, 6 — помилее, как в Ragnarok
const KIT := "res://models/anime/human.res"
const CONF := "res://config/anime.tres"
enum { SKIN, HAIR, EYES, SHIRT, TRIM, PANTS, BOOTS, GLOVE, BELT, UNDER, PACK, ROLL, SOLE, METAL, SOCK }

static var _kit: AnimeKit
static var _mesh := {}       # состав → сетка: одинаково одетые делят одну
static var _mats := {}       # краски и лицо → материал
static var _faces := {}      # лицо → [открытые глаза, закрытые]
static var _lock := Mutex.new()

static var _conf: AnimeDef      # держим: иначе настройку, поменянную в игре, выгрузило бы вместе с файлом

static func conf() -> AnimeDef:
	if _conf == null:
		_conf = (load(CONF) if ResourceLoader.exists(CONF) else AnimeDef.new()) as AnimeDef
	return _conf

static func kit() -> AnimeKit:
	if _kit == null:
		_kit = load(KIT)
	return _kit

## из каких частей одет человек
static func parts(d: HeroLookDef, wear := {}) -> PackedStringArray:
	var o := PackedStringArray(["head", "arm_c"])
	o.append("gloves" if d.gloves else "hand")
	if d.gloves:
		o.append("hand")
		if d.sleeves != 1:
			o.append("glove_cuff")
	var sl := d.sleeves
	o.append("top%d" % sl)
	if sl != 1:
		o.append("arm_b")
	if sl == 2:
		o.append("arm_a")
	elif sl == 1:
		o.remove_at(o.find("arm_c"))
	o.append("bust")
	if d.collar:
		o.append("collar")
	if d.skirt:
		o.append_array(["skirt", "shorts", "leg_a", "leg_b", "socks"])
	else:
		o.append_array(["tails", "pants"])
	o.append("boots_high" if d.boot_height > 0.1 else "boots_low")
	if d.belt:
		o.append("belt")
	if d.cape:
		o.append("cape")
	if d.backpack:
		o.append("pack")
		if d.bedroll:
			o.append("roll")
	if d.hair_style > 0:
		o.append("hair%d" % clampi(d.hair_style, 1, 9))
		o.append("fr_bangs" if d.bangs else "fr_part")
	return o

static func mesh(p: PackedStringArray, fit := []) -> ArrayMesh:
	var k := ",".join(p) + (str(hash(fit)) if not fit.is_empty() else "")
	_lock.lock()
	var m: ArrayMesh = _mesh.get(k)
	_lock.unlock()
	if m != null:
		return m
	m = join(kit(), p, 0.0, true, fit)
	_lock.lock()
	_mesh[k] = m
	_lock.unlock()
	return m

## части одной сеткой: один вызов отрисовки на человека. shrink — ужать внутрь, м (для тени)
static func join(from: AnimeKit, p: PackedStringArray, shrink := 0.0, bones := true, fit := []) -> ArrayMesh:
	var a := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array(), PackedFloat32Array(), PackedInt32Array()]
	for nm in p:
		if not from.pieces.has(nm):
			continue
		var q: Array = from.pieces[nm]
		var at := (a[0] as PackedVector3Array).size()
		for i in 6:
			a[i].append_array(q[i])
		var t: PackedInt32Array = q[6]
		if at > 0:
			t = t.duplicate()
			for i in t.size():
				t[i] += at
		a[6].append_array(t)
	if shrink != 0.0:
		for i in a[0].size():
			a[0][i] -= a[1][i] * shrink
	if not fit.is_empty():
		_fit(a, fit)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = a[0]
	arr[Mesh.ARRAY_NORMAL] = a[1]
	arr[Mesh.ARRAY_TEX_UV] = a[2]
	arr[Mesh.ARRAY_TEX_UV2] = a[3]
	if bones:
		arr[Mesh.ARRAY_BONES] = a[4]
		arr[Mesh.ARRAY_WEIGHTS] = a[5]
	arr[Mesh.ARRAY_INDEX] = a[6]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## краски: сама внешность и то, что из неё следует
static func palette(d: HeroLookDef) -> PackedColorArray:
	var cold := Color(0.13, 0.10, 0.2)
	var o := PackedColorArray()
	o.resize(16)
	o.fill(Color.WHITE)
	o[SKIN] = d.skin.lerp(Color(1.0, 0.93, 0.87), 0.18 * smoothstep(0.45, 0.8, d.skin.get_luminance()))
	o[HAIR] = d.hair
	o[EYES] = d.eyes
	o[SHIRT] = d.shirt
	o[TRIM] = d.trim
	o[PANTS] = d.pants
	o[BOOTS] = d.boots
	o[GLOVE] = d.glove_color
	o[BELT] = d.belt_color
	o[UNDER] = d.shirt.lerp(cold, 0.62)
	o[PACK] = d.backpack_color
	o[ROLL] = d.bedroll_color
	o[SOLE] = d.boots.lerp(cold, 0.65)
	o[METAL] = Color(0.93, 0.80, 0.50)
	o[SOCK] = d.pants.lerp(cold, 0.25)
	return o

static func material(d: HeroLookDef, pal: PackedColorArray) -> ShaderMaterial:
	var c := conf()
	var fk := [d.eyes, d.hair, d.face, c.mouth]
	var k := hash([pal, fk, c.line, c.rim, c.soft])
	_lock.lock()
	var m: ShaderMaterial = _mats.get(k)
	_lock.unlock()
	if m != null:
		return m
	m = toon(pal)
	var f := face(d, c)
	m.set_shader_parameter("face", f[0])
	m.set_shader_parameter("face_shut", f[1])
	m.set_shader_parameter("has_face", d.eyes != d.skin)
	m.set_shader_parameter("phase", fposmod(float(k % 977) / 977.0, 1.0))
	_lock.lock()
	_mats[k] = m
	_lock.unlock()
	return m

## материал без лица — им же рисуются мобы и друзья
static func toon(pal: PackedColorArray) -> ShaderMaterial:
	var c := conf()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/anime_toon.gdshader")
	m.set_shader_parameter("pal", pal)
	m.set_shader_parameter("rim", c.rim)
	m.set_shader_parameter("soft", c.soft)
	if c.line > 0.0:
		var l := ShaderMaterial.new()
		l.shader = load("res://shaders/anime_line.gdshader")
		l.set_shader_parameter("pal", pal)
		l.set_shader_parameter("width", c.line)
		m.next_pass = l
	return m

static func face(d: HeroLookDef, c: AnimeDef) -> Array:
	var k := hash([d.eyes, d.hair, d.face, c.mouth])
	_lock.lock()
	var f: Array = _faces.get(k, [])
	_lock.unlock()
	if not f.is_empty():
		return f
	f = [_pic(AnimeFace.svg(d, c.mouth, false)), _pic(AnimeFace.svg(d, c.mouth, true))]
	_lock.lock()
	_faces[k] = f
	_lock.unlock()
	return f

static func _pic(svg: String) -> ImageTexture:
	var im := Image.new()
	im.load_svg_from_string(svg, 1.0)
	im.fix_alpha_edges()
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

const NEAR := 16.0      # м: дальше — те же части, но вчетверо проще

# суставы, под которые слеплены части (human.py): кость → место
const AT := {"hips": Vector3(0, 0.952, 0), "spine": Vector3(0, 1.0432, 0), "chest": Vector3(0, 1.1952, 0), "head": Vector3(0, 1.4664, 0),
	"upper_arm.L": Vector3(0.1177, 1.3472, 0), "forearm.L": Vector3(0.1177, 1.0934, 0), "hand.L": Vector3(0.1177, 0.8584, 0),
	"thigh.L": Vector3(0.068, 0.912, 0), "shin.L": Vector3(0.068, 0.496, 0), "foot.L": Vector3(0.068, 0.08, 0)}
const NEXT := {"hips": "spine", "spine": "chest", "chest": "head", "upper_arm": "forearm", "forearm": "hand", "thigh": "shin", "shin": "foot"}
const BONES := ["hips", "spine", "chest", "head", "upper_arm.L", "forearm.L", "hand.L", "thigh.L", "shin.L", "foot.L",
	"upper_arm.R", "forearm.R", "hand.R", "thigh.R", "shin.R", "foot.R"]

## пропорции фигуры (config/hero_figures) по сравнению со слепленной: у каждой кости — где была, где стала и во сколько раз растянуть. Пусто — та же
static func fit(sk: Skeleton3D, d: HeroLookDef) -> Array:
	var o := []
	var same := true
	for bn: String in BONES:
		var r := bn.ends_with(".R")
		var was: Vector3 = AT[bn.left(-1) + "L" if r else bn]
		if r:
			was.x = -was.x
		var now := HeroVox._bone_y(sk, bn)
		var base := bn.left(-2) if "." in bn else bn
		var k := Vector3.ONE
		var wide := 1.0
		match base:
			"head": k = Vector3(d.head_size.x / 0.185, d.head_size.y / 0.235, d.head_size.z / 0.2)
			"upper_arm", "forearm": wide = d.arm_thick / 0.074
			"hand": k = Vector3.ONE * d.hand_size / 0.08
			"thigh", "shin": wide = d.leg_thick / 0.118
			"foot": k = Vector3(d.foot_size.x / 0.11, 1.0, d.foot_size.z / 0.24)
			"hips": wide = d.hips_width / 0.245
			_: wide = d.torso_width / 0.225
		if NEXT.has(base):
			var nx: String = NEXT[base] + (bn.right(2) if "." in bn else "")
			var wn: Vector3 = AT[nx.left(-1) + "L" if r else nx]
			k = Vector3(wide, absf(HeroVox._bone_y(sk, nx).y - now.y) / absf(wn.y - was.y), wide)
		o.append([was, now, k])
		same = same and was.distance_to(now) < 0.0015 and k.distance_to(Vector3.ONE) < 0.005
	return [] if same else o

static func _fit(a: Array, f: Array) -> void:
	var v: PackedVector3Array = a[0]
	var b: PackedInt32Array = a[4]
	var w: PackedFloat32Array = a[5]
	for i in v.size():
		var p := v[i]
		var s := Vector3.ZERO
		for j in range(i * 4, i * 4 + 4):
			if w[j] > 0.001:
				var q: Array = f[b[j]]
				s += (q[1] + (p - q[0]) * q[2]) * w[j]
		v[i] = s
	a[0] = v

## одеть скелет. Старые кубики уже сняты (HeroVox.apply)
static func dress(sk: Skeleton3D, d: HeroLookDef) -> void:
	var p := parts(d)
	var skin := sk.create_skin_from_rest_transforms()
	var mat := material(d, palette(d))
	var ft := fit(sk, d)
	for far in [false, true]:
		var mi := _put(sk, "AnimeFar" if far else "AnimeBody", mesh(_far(p) if far else p, ft), skin)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if far:
			mi.visibility_range_begin = NEAR
		else:
			mi.visibility_range_end = NEAR
	# тень даёт фигура чуть тоньше: сама себя пятнами не пачкает
	_put(sk, "AnimeShade", _shade(d.skirt, ft), skin).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

## надетое (мета "worn", 05c_worn.gd): куртка и обувь гладкой фигуры берут краски вещи. Форма остаётся своя, шапок пока нет
static func worn(d: HeroLookDef, list: Array) -> HeroLookDef:
	if list.is_empty():
		return d
	var o := d.duplicate() as HeroLookDef
	for w: Dictionary in list:
		var cnt := {}
		var cells: Dictionary = WornVox._model(w["model"], w.get("ov", {}), w["slot"])["cells"]
		for p: Vector3i in cells:
			var c: Color = cells[p]
			var q := Vector3i(c.r * 7.0, c.g * 7.0, c.b * 7.0)
			var h: Array = cnt.get(q, [0, c])
			h[0] += 1
			cnt[q] = h
		if cnt.is_empty():
			continue
		var top: Array = cnt.values()
		top.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var main: Color = top[0][1]
		match String(w["slot"]):
			"body":
				o.shirt = main
				for t: Array in top:          # отделка — самая частая краска, которая отличается
					var c: Color = t[1]
					if Vector3(c.r - main.r, c.g - main.g, c.b - main.b).length() > 0.3:
						o.trim = c
						break
			"feet":
				o.boots = main
	return o

## поменяли линию, край или рот: краски и лица собрать заново
static func forget() -> void:
	_lock.lock()
	_mats.clear()
	_faces.clear()
	_lock.unlock()

## собрать сетки и лицо заранее (зовёт HeroAnime.ahead в фоновом потоке)
static func warm(sk: Skeleton3D, d: HeroLookDef) -> void:
	var p := parts(d)
	var ft := fit(sk, d)
	mesh(p, ft)
	mesh(_far(p), ft)
	_shade(d.skirt, ft)
	material(d, palette(d))

static func _put(sk: Skeleton3D, nm: String, m: ArrayMesh, skin: Skin) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.set_meta("hero_vox", true)
	mi.mesh = m
	sk.add_child(mi)
	mi.skin = skin
	mi.skeleton = NodePath("..")
	return mi

static func _far(p: PackedStringArray) -> PackedStringArray:
	var o := PackedStringArray()
	for k in p:
		o.append(k + "~")
	return o

static func _shade(skirt: bool, ft := []) -> ArrayMesh:
	var k := "shade%d_%d" % [int(skirt), hash(ft)]
	_lock.lock()
	if not _mesh.has(k):
		var p := PackedStringArray(["head", "bust", "arm_a", "arm_b", "arm_c", "hand", "leg_a", "leg_b", "leg_c", "skirt" if skirt else "tails", "hair1"])
		_mesh[k] = join(kit(), _far(p), 0.009, true, ft)
	_lock.unlock()
	return _mesh[k]
