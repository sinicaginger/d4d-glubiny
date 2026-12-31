@tool
class_name VrmHero
extends Node3D
## ГЕРОЙ ИЗ ФАЙЛА .vrm (программа VRoid Studio и другие): models/vroid/<имя>.vrm. Какой файл — config/anime.tres → hero («» — обычная фигура).
## Модель читается прямо из файла, без импорта: положили файл в папку — он появился в списке. Свой скелет модели повторяет движения
## скелета героя (hero_rig), волосы и ленты качаются сами. Предметы в руках висят на костях героя, как у всех фигур.

const DIR := "res://models/vroid/"
# кость модели (имя из стандарта VRM) ← кость героя
const MAP := {"hips": "hips", "spine": "spine", "chest": "chest", "head": "head",
	"leftUpperArm": "upper_arm.L", "leftLowerArm": "forearm.L", "leftHand": "hand.L",
	"rightUpperArm": "upper_arm.R", "rightLowerArm": "forearm.R", "rightHand": "hand.R",
	"leftUpperLeg": "thigh.L", "leftLowerLeg": "shin.L", "leftFoot": "foot.L",
	"rightUpperLeg": "thigh.R", "rightLowerLeg": "shin.R", "rightFoot": "foot.R"}
const TALL := 1.70          # рост до макушки, м (дальше — общий размер героя)
const LEG_OUT := 0.045      # ноги чуть шире: сапоги не задевают друг друга
const ARM_OUT := 0.13       # руки чуть в стороны, рад: одежда шире кубиков
const ARM_WIDE := 0.2      # и ещё, когда рука опущена: кисть не в сумке и не в юбке; широкие вещи добавляют своё (AnimeGear.WIDE)

static var _made := {}      # файл → {node, stamp, …}: разбирать модель каждый раз долго

static var _mats: Array[ShaderMaterial] = []

## свет и край поменяли в пульте: модель уже разобрана, меняем её материалы
static func relight() -> void:
	var c := AnimeBody.conf()
	for m in _mats:
		m.set_shader_parameter("rim", c.rim)
		m.set_shader_parameter("soft", c.soft)
		m.set_shader_parameter("look", c.look)
	AnimeGear.relight()

static func list() -> PackedStringArray:
	var o := PackedStringArray()
	for f in DirAccess.get_files_at(DIR):
		if f.get_extension().to_lower() == "vrm":
			o.append(f.get_basename())
	return o

## какая модель у этого человека («» — никакой). Пока — только у самого героя (мета hero_self, 05c_worn.gd)
static func want(model: Node) -> String:
	var nm := AnimeBody.conf().hero
	return nm if nm != "" and model.has_meta("hero_self") and FileAccess.file_exists(DIR + nm + ".vrm") else ""

## на этом скелете сейчас герой из файла?
static func on(sk: Skeleton3D) -> bool:
	return sk.has_node("VrmHero")

static func remove(sk: Skeleton3D) -> void:
	for ch in sk.get_children():
		if ch is VrmHero:
			sk.remove_child(ch)
			ch.queue_free()

## надеть модель на скелет героя. false — файл не читается
static func dress(sk: Skeleton3D, nm: String, worn := []) -> bool:
	var src := _load(DIR + nm + ".vrm")
	if src.is_empty():
		return false
	var me := VrmHero.new()
	me.name = "VrmHero"
	me.set_meta("hero_vox", true)
	me._build(sk, src, worn, nm)
	return true

# ───── чтение файла ─────

static func _load(path: String) -> Dictionary:
	var stamp := FileAccess.get_modified_time(path)
	var was: Dictionary = _made.get(path, {})
	if not was.is_empty() and was["stamp"] == stamp:
		return was
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	st.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_EMBED_AS_UNCOMPRESSED
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", st) != OK:
		push_warning("Не читается модель героя: " + path)
		return {}
	var root := doc.generate_scene(st)
	if root == null:
		return {}
	var ext: Dictionary = st.json.get("extensions", {})
	var o := {"stamp": stamp, "bones": {}, "old": ext.has("VRM"), "blink": [], "springs": []}
	var nodes: Array = st.json["nodes"]
	var v: Dictionary = ext.get("VRM", ext.get("VRMC_vrm", {}))
	var hb: Variant = (v.get("humanoid", {}) as Dictionary).get("humanBones", [])
	if hb is Array:
		for b: Dictionary in hb:
			o["bones"][b["bone"]] = _bone(st, int(b["node"]))
	else:
		for k: String in hb:
			o["bones"][k] = _bone(st, int(hb[k]["node"]))
	if not o["bones"].has("hips") or not o["bones"].has("head"):
		push_warning("В модели нет костей человека (это не VRM?): " + path)
		root.free()
		return {}
	var mats: Array = v.get("materialProperties", [])
	for i in (st.json.get("materials", []) as Array).size():
		o[i] = _material(st, i, mats[i] if i < mats.size() else {})
	_blink(st, v, o)
	_springs(st, ext, v, o)
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			mi.mesh.surface_set_material(i, o.get(st.materials.find(m), m))
		if mi.get_parent() != sk:
			mi.reparent(sk, false)
			mi.skeleton = NodePath("..")
	sk.get_parent().remove_child(sk)
	sk.owner = null
	root.free()
	o["sk"] = sk
	if was.has("sk"):
		(was["sk"] as Node).free()
	_made[path] = o
	return o

static func _bone(st: GLTFState, i: int) -> String:
	return st.get_nodes()[i].resource_name if i >= 0 else ""

static func _pic(st: GLTFState, i: int) -> Texture2D:
	var im: Texture2D = st.get_images()[st.get_textures()[i].src_image]
	if im is ImageTexture and not (im as ImageTexture).get_image().has_mipmaps():
		var p := (im as ImageTexture).get_image()
		p.generate_mipmaps()
		im = ImageTexture.create_from_image(p)
		st.get_images()[st.get_textures()[i].src_image] = im
	return im

static func _material(st: GLTFState, i: int, p: Dictionary) -> ShaderMaterial:
	var j: Dictionary = st.json["materials"][i]
	var nm := String(j.get("name", ""))
	var up := nm.to_upper()
	var pbr: Dictionary = j.get("pbrMetallicRoughness", {})
	var tone: Dictionary = (j.get("extensions", {}) as Dictionary).get("VRMC_materials_mtoon", {})
	var c := AnimeBody.conf()
	var m := ShaderMaterial.new()
	m.resource_name = nm
	var mode := String(j.get("alphaMode", "OPAQUE"))
	m.shader = load("res://shaders/vrm_toon_blend.gdshader" if mode == "BLEND" else "res://shaders/vrm_toon.gdshader")
	var tx: Dictionary = p.get("textureProperties", {})
	var main := int(tx.get("_MainTex", (pbr.get("baseColorTexture", {}) as Dictionary).get("index", -1)))
	if main >= 0:
		m.set_shader_parameter("tex", _pic(st, main))
		m.set_shader_parameter("shade_tex", _pic(st, main))
	var sh := int((tone.get("shadeMultiplyTexture", {}) as Dictionary).get("index", tx.get("_ShadeTexture", -1)))
	if sh >= 0:
		m.set_shader_parameter("shade_tex", _pic(st, sh))
	var nt := int((j.get("normalTexture", {}) as Dictionary).get("index", -1))
	if nt >= 0:
		m.set_shader_parameter("bump", _pic(st, nt))
	var mk := int((pbr.get("metallicRoughnessTexture", {}) as Dictionary).get("index", -1))
	if mk >= 0:
		m.set_shader_parameter("mask", _pic(st, mk))
	var cf: Array = pbr.get("baseColorFactor", [1, 1, 1, 1])
	m.set_shader_parameter("color", Color(cf[0], cf[1], cf[2], cf[3]).linear_to_srgb())
	m.set_shader_parameter("cut", float(j.get("alphaCutoff", 0.5)) if mode == "MASK" else 0.0)
	var flesh := "SKIN" in up
	var face := "FACE" in up or "EYE" in up
	m.set_shader_parameter("skin", 1.0 if flesh else 0.0)
	m.set_shader_parameter("is_face", 1.0 if face else 0.0)
	m.set_shader_parameter("shade", Color(0.96, 0.74, 0.72) if flesh else (Color(0.95, 0.9, 0.95) if "EYE" in up else Color(0.74, 0.64, 0.76)))
	m.set_shader_parameter("rim", c.rim)
	m.set_shader_parameter("look", c.look)
	_mats.append(m)
	m.set_shader_parameter("is_hair", 1.0 if "HAIR" in up else 0.0)
	m.set_shader_parameter("soft", c.soft)
	m.render_priority = i if mode == "BLEND" else 0      # лицо: рот, белки, ресницы, брови, радужка — слоями по порядку в файле
	return m

static func _blink(st: GLTFState, v: Dictionary, o: Dictionary) -> void:
	var binds: Array = []
	for g: Dictionary in (v.get("blendShapeMaster", {}) as Dictionary).get("blendShapeGroups", []):
		if g.get("presetName", "") == "blink":
			binds = g.get("binds", [])
	if binds.is_empty():
		binds = (((v.get("expressions", {}) as Dictionary).get("preset", {}) as Dictionary).get("blink", {}) as Dictionary).get("morphTargetBinds", [])
	for b: Dictionary in binds:
		o["blink"].append([st.get_meshes()[int(b["mesh"])].mesh.resource_name if b.has("mesh") else _bone(st, int(b["node"])), int(b["index"])])

# качающиеся цепочки: корень, конец, упругость, вес, сопротивление, толщина
static func _springs(st: GLTFState, ext: Dictionary, v: Dictionary, o: Dictionary) -> void:
	var nodes: Array = st.json["nodes"]
	for g: Dictionary in (v.get("secondaryAnimation", {}) as Dictionary).get("boneGroups", []):
		if String(g.get("comment", "")) == "Bust":
			continue
		for r in g.get("bones", []):
			var e := int(r)
			while not (nodes[e].get("children", []) as Array).is_empty():
				e = int(nodes[e]["children"][0])
			o["springs"].append([_bone(st, int(r)), _bone(st, e), float(g.get("stiffiness", 1.0)), float(g.get("gravityPower", 0.0)), float(g.get("dragForce", 0.4)), float(g.get("hitRadius", 0.01))])
	for g: Dictionary in (ext.get("VRMC_springBone", {}) as Dictionary).get("springs", []):
		var js: Array = g.get("joints", [])
		if js.size() < 2:
			continue
		var a: Dictionary = js[0]
		o["springs"].append([_bone(st, int(a["node"])), _bone(st, int(js[-1]["node"])), float(a.get("stiffness", 1.0)), float(a.get("gravityPower", 0.0)), float(a.get("dragForce", 0.5)), float(a.get("hitRadius", 0.01))])

# ───── сборка на герое ─────

var _sk: Skeleton3D                 # скелет героя
var _my: Skeleton3D                 # скелет модели
var _pairs: Array = []              # [кость модели, кость героя, поворот покоя, родитель]
var _help: Array = []               # кости вещей: [кость, за чьим поворотом, доля] — AnimeGear
var _fist := {}                     # кость пальца → поворот: кулак и свободная рука
var _open := {}
var _held := false
var _hold := {}                     # рука → [вещь, её место от ладони]
var _hands := {}                    # рука → кость кисти модели
var _wide := ARM_WIDE              # насколько отведены опущенные руки
var _head := -1
var _neck := -1
var _chest := -1
var _faces: Array[MeshInstance3D] = []
var _lids: Array = []               # [сетка, номер формы]
var _t := 0.0
var _spring: SpringBoneSimulator3D   # волосы, шарф, подол
var _locks: Array = []
var _hair := -1.0
var _woke := false
var _gust := 7.0
var _was := Vector3.INF
var _mid: Node3D
const RUN := 0.3                  # доля скорости бега, что достаётся волосам, при живости 1

func _build(sk: Skeleton3D, src: Dictionary, worn := [], file := "") -> void:
	_sk = sk
	_my = (src["sk"] as Skeleton3D).duplicate()
	var bones: Dictionary = src["bones"]
	var at := func(k: String) -> int: return _my.find_bone(bones.get(k, ""))
	# размер — по росту, лицом туда же, куда герой
	var top := 0.0
	for mi: MeshInstance3D in _my.find_children("*", "MeshInstance3D", false, false):
		top = maxf(top, mi.mesh.get_aabb().end.y)
	var k := TALL / maxf(top, 0.1)
	var turn := Basis(Vector3.UP, PI if src["old"] else 0.0)
	_my.transform = Transform3D(turn.scaled(Vector3.ONE * k), Vector3.ZERO)
	add_child(_my)
	var rest := func(i: int) -> Vector3: return turn * _my.get_bone_global_rest(i).origin * k
	# кости героя встают на места костей модели: руки держат предметы там, где видна ладонь
	var spot := {}
	for b: String in MAP:
		var i: int = at.call(b)
		if i >= 0:
			spot[MAP[b]] = rest.call(i)
	for s in [".L", ".R"]:
		if spot.has("upper_arm" + s):
			var a: Vector3 = spot["upper_arm" + s]
			var l1: float = a.distance_to(spot["forearm" + s])
			var l2: float = (spot["forearm" + s] as Vector3).distance_to(spot["hand" + s])
			spot["forearm" + s] = a - Vector3(0, l1, 0)
			spot["hand" + s] = a - Vector3(0, l1 + l2, 0)
	var h: Vector3 = spot["hips"]
	spot["hips"] = Vector3(0, h.y, h.z)
	for i in sk.get_bone_count():
		var nm := sk.get_bone_name(i)
		if not spot.has(nm):
			continue
		var p := sk.get_bone_parent(i)
		var up: Vector3 = spot.get(sk.get_bone_name(p), Vector3.ZERO) if p >= 0 else Vector3.ZERO
		sk.set_bone_rest(i, Transform3D(sk.get_bone_rest(i).basis, spot[nm] - up))
	sk.reset_bone_poses()
	for b: String in MAP:
		var i: int = at.call(b)
		var j := sk.find_bone(MAP[b])
		if i < 0 or j < 0:
			continue
		var d := Basis.IDENTITY
		if b.contains("Arm") or b.contains("Hand"):    # из позы «руки в стороны» — вниз
			var side := 1.0 if (spot[MAP[b]] as Vector3).x > 0.0 else -1.0
			d = Basis(Vector3.BACK, side * (-PI / 2.0 + ARM_OUT))
		elif b.contains("Leg"):
			d = Basis(Vector3.BACK, LEG_OUT if (spot[MAP[b]] as Vector3).x > 0.0 else -LEG_OUT)
		_pairs.append([i, j, d * turn * _my.get_bone_global_rest(i).basis.orthonormalized()])
	_pairs.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	_help = AnimeGear.dress(_my, bones, turn, worn, "%s|%d" % [file, src["stamp"]])     # броня и одежда поверх (05c_worn.gd)
	_wide = ARM_WIDE + AnimeGear.wide(worn)
	_head = at.call("head")
	_neck = at.call("neck")
	_chest = at.call("upperChest")
	for mi: MeshInstance3D in _my.find_children("*", "MeshInstance3D", false, false):
		if String(mi.name).begins_with("Gear_"):
			continue
		_faces.append(mi)
		mi.set_meta("hero_vox", true)
		var hair := false
		for i in mi.mesh.get_surface_count():
			hair = hair or "HAIR" in mi.mesh.surface_get_material(i).resource_name.to_upper()
		if hair or mi.mesh.get_blend_shape_count() > 0:   # волосы и лицо сами на себя тень не бросают
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 0.3
		for b: Array in src["blink"]:
			if (b[0] == mi.mesh.resource_name or b[0] == String(mi.name)) and int(b[1]) < mi.mesh.get_blend_shape_count():
				_lids.append([mi, int(b[1])])
	for q: String in ["left", "right"]:
		if at.call(q + "Hand") >= 0:
			_hands[q] = at.call(q + "Hand")
	_fingers(bones, turn)
	_shake(src["springs"])
	sk.add_child(self)
	if not sk.skeleton_updated.is_connected(_follow):
		sk.skeleton_updated.connect(_follow)
	_follow()

# пальцы чуть согнуты: прямые выглядят куклой
func _fingers(bones: Dictionary, turn: Basis) -> void:
	_fist = _bend(bones, turn, ["right"], true)
	_open = _bend(bones, turn, ["left", "right"], false)
	for i: int in _open:
		_my.set_bone_pose_rotation(i, _open[i])

## рукоять в правой руке: кулак сжат
func grip(on_: bool) -> void:
	if on_ == _held:
		return
	_held = on_
	for i: int in _fist:
		_my.set_bone_pose_rotation(i, _fist[i] if on_ else _open[i])

func _bend(bones: Dictionary, turn: Basis, sides: Array, fist: bool) -> Dictionary:
	var o := {}
	for s: String in sides:
		var z := 1.0 if s == "left" else -1.0
		for f in ["Index", "Middle", "Ring", "Little"]:
			var n := 0
			for q in ["Proximal", "Intermediate", "Distal"]:
				var i := _my.find_bone(bones.get(s + f + q, ""))
				if i >= 0:
					var g := _my.get_bone_global_rest(i).basis.orthonormalized()
					var ax := (turn * g).inverse() * Vector3.BACK
					var bend: float = [0.25, 0.45, 0.3][n] + {"Index": -0.08, "Middle": 0.0, "Ring": 0.06, "Little": 0.12}[f]
					if fist:
						bend = [1.15, 1.45, 0.9][n]
					o[i] = _my.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(ax.normalized(), -z * bend)
				n += 1
	return o

func _shake(list: Array) -> void:
	if list.is_empty():
		return
	var sp := SpringBoneSimulator3D.new()
	sp.name = "Spring"
	_my.add_child(sp)
	sp.setting_count = list.size()
	for i in list.size():
		var q: Array = list[i]
		sp.set_root_bone_name(i, q[0])
		sp.set_end_bone_name(i, q[1])
		sp.set_radius(i, q[5])
	for c: Array in [[_head, Vector3(0, 0.075, 0), 0.085], [_neck, Vector3(0, 0.02, 0), 0.045], [_chest, Vector3(0, 0.03, 0), 0.085]]:
		if c[0] < 0:
			continue
		var s := SpringBoneCollisionSphere3D.new()
		s.radius = c[2]
		sp.add_child(s)
		s.bone = c[0]
		s.position_offset = c[1]
	_mid = Node3D.new()
	_mid.name = "HairMid"
	_mid.top_level = true
	add_child(_mid)
	for i in list.size():
		sp.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		sp.set_center_node(i, sp.get_path_to(_mid))
	_spring = sp
	_locks = list
	_sway(0.0)

# живость волос и ветер (config/anime.tres → hair, wind): мягче пружина, меньше трение, чуть тяжелее пряди
func _sway(dt: float) -> void:
	if _spring == null:
		return
	var c := AnimeBody.conf()
	if _hair != c.hair:
		_hair = c.hair
		_spring.active = _hair > 0.0
		for i in _locks.size():
			var q: Array = _locks[i]
			_spring.set_stiffness(i, float(q[2]) * 1.6 / (1.0 + (0.6 if "SKIRT" in String(q[0]).to_upper() else 3.0) * _hair))       # подол держится крепче прядей
			_spring.set_gravity(i, float(q[3]) + 0.12 * _hair)
			_spring.set_drag(i, float(q[4]) * (1.0 - 0.3 * _hair))
		if dt > 0.0:
			_woke = false
	if not _woke and dt > 0.0:       # без этого движок держит пряди застывшими: он готовит их раньше, чем они получили настройки
		_woke = true
		_spring.reset()
	_gust += dt
	var g := 0.55 + 0.45 * sin(_gust * 0.7) * sin(_gust * 0.31 + 1.0)       # порывы: то сильнее, то стихает
	_spring.external_force = Vector3(0.8, 0.12 * sin(_gust * 2.3), 0.6 + 0.25 * sin(_gust * 1.7)) * c.wind * g * 0.4
	# бег сам по себе раздувает волосы слишком сильно: волосы живут вокруг точки, которая едет почти вместе с героем
	var at := _my.global_position if _my.is_inside_tree() else Vector3.INF
	if at.is_finite() and _was.is_finite():
		var go := at - _was
		if go.length() > 40.0 * maxf(dt, 0.016):       # перенесли на другое место: не мотать волосы через весь мир
			_mid.global_position += go
			_woke = false
		else:
			_mid.global_position += go * (1.0 - RUN * _hair)
	elif at.is_finite():
		_mid.global_position = at
	_was = at

# опущенная рука отводится от бока; поднятая (удар, бег, щит) остаётся где была. {кость героя: добавочный поворот}
func _arms() -> Dictionary:
	var o := {}
	var chest := _sk.get_bone_global_pose(_sk.find_bone("chest")).basis.orthonormalized()
	for s: String in [".L", ".R"]:
		var u := _sk.find_bone("upper_arm" + s)
		var f := _sk.find_bone("forearm" + s)
		if u < 0 or f < 0:
			continue
		var side := 1.0 if s == ".L" else -1.0
		var a := chest.inverse() * -_sk.get_bone_global_pose(u).basis.orthonormalized().y     # куда смотрит плечо и предплечье
		var b := chest.inverse() * -_sk.get_bone_global_pose(f).basis.orthonormalized().y
		var w := smoothstep(0.45, 0.9, -a.y) * lerpf(0.35, 1.0, smoothstep(0.2, 0.75, -b.y))
		var now := atan2(side * a.x, -a.y)      # уже отведена сама — не добавлять
		w *= _wide * (1.0 - smoothstep(0.1, 0.5, now))
		o[u] = Basis(chest.z.normalized(), side * w)
		o[f] = Basis(chest.z.normalized(), side * w * 0.65)
		o[_sk.find_bone("hand" + s)] = Basis(chest.z.normalized(), side * w * 0.5)
	return o

# после каждого шага скелета героя — та же поза у модели
func _follow() -> void:
	if not is_inside_tree() and get_parent() == null:
		return
	var inv := _my.transform.basis.orthonormalized().inverse()
	var hp := _sk.find_bone("hips")
	var out := _arms()
	for p: Array in _pairs:
		var i: int = p[0]
		var g := inv * (out.get(p[1], Basis.IDENTITY) as Basis) * _sk.get_bone_global_pose(p[1]).basis.orthonormalized() * (p[2] as Basis)
		var up := _my.get_bone_parent(i)
		if i == _head and _neck >= 0:      # шея — на полпути от груди к голове
			var nb := _my.get_bone_global_pose(_my.get_bone_parent(_neck)).basis.orthonormalized() * _my.get_bone_rest(_neck).basis.orthonormalized()
			var hb := g * _my.get_bone_rest(_head).basis.orthonormalized().inverse()
			var mid := nb.slerp(hb, 0.5)
			_my.set_bone_pose_rotation(_neck, (_my.get_bone_global_pose(_my.get_bone_parent(_neck)).basis.orthonormalized().inverse() * mid).get_rotation_quaternion())
		var ub := _my.get_bone_global_pose(up).basis.orthonormalized() if up >= 0 else Basis.IDENTITY
		_my.set_bone_pose_rotation(i, (ub.inverse() * g).get_rotation_quaternion())
		if p[1] == hp:
			var w := _my.transform.affine_inverse() * _sk.get_bone_global_pose(hp).origin
			_my.set_bone_pose_position(i, _my.get_bone_global_pose(up).affine_inverse() * w if up >= 0 else w)

	for h: Array in _help:
		_my.set_bone_pose_rotation(h[0], _my.get_bone_rest(h[1]).basis.get_rotation_quaternion().slerp(_my.get_bone_pose_rotation(h[1]), h[2]))

	for k: String in _hold:
		_put(k)

## вещь в руке (узел на кости героя): ладонь модели чуть в стороне от кости, вещь едет за ладонью. right — правая рука
func hold(n: Node3D, right := true) -> void:
	var k := "right" if right else "left"
	_hold[k] = [n, n.position]
	_put(k)

func _put(k: String) -> void:
	var n: Variant = _hold[k][0]
	if not is_instance_valid(n) or not (n as Node3D).get_parent() is BoneAttachment3D:
		return
	var b := _sk.find_bone("hand.R" if k == "right" else "hand.L")
	if ((n as Node3D).get_parent() as BoneAttachment3D).bone_name != _sk.get_bone_name(b) or not _hands.has(k):
		return
	(n as Node3D).position = _hold[k][1] + _sk.get_bone_global_pose(b).affine_inverse() * (_my.transform * _my.get_bone_global_pose(_hands[k]).origin)

func _process(dt: float) -> void:
	if _head < 0 or not is_visible_in_tree():
		return
	var h := _sk.find_bone("head")
	var f := (_sk.global_basis * _sk.get_bone_global_pose(h).basis).z.normalized()
	for m in _faces:
		m.set_instance_shader_parameter("ahead", f)
	_t += dt
	_sway(dt)
	var s := fposmod(_t, 4.3)
	var v := 1.0 - clampf(absf(s - 0.1) / 0.1, 0.0, 1.0)
	if fposmod(_t, 12.9) > 8.6:            # иногда моргает дважды
		v = maxf(v, 1.0 - clampf(absf(s - 0.42) / 0.1, 0.0, 1.0))
	for l: Array in _lids:
		(l[0] as MeshInstance3D).set_blend_shape_value(l[1], v)
