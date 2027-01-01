@tool
class_name VrmHero
extends Node3D
## ГЕРОЙ ИЗ ФАЙЛА .vrm (программа VRoid Studio и другие): models/vroid/<имя>.vrm. Какой файл — config/anime.tres → hero («» — обычная фигура).
## Модель читается прямо из файла, без импорта: положили файл в папку — он появился в списке. Свой скелет модели повторяет движения
## скелета героя (hero_rig), волосы и ленты качает HairSwing. Предметы в руках висят на костях героя, как у всех фигур.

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
const CROWN := 1.175           # макушка не выше стольких высот основания головы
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
	HairSwing.retune(Engine.get_main_loop() as SceneTree)

static func list() -> PackedStringArray:
	var o := PackedStringArray()
	for f in DirAccess.get_files_at(DIR):
		if f.get_extension().to_lower() == "vrm":
			o.append(f.get_basename())
	return o

## какая модель у этого человека («» — никакой). Пока — только у самого героя (мета hero_self, 05c_worn.gd)
static func want(model: Node) -> String:
	if not model.has_meta("hero_self"):
		return ""
	var look: Variant = model.get_meta("look") if model.has_meta("look") else null
	var nm := pick(look as HeroLookDef)
	if nm == HeroMaker.NAME:
		return nm if HeroMaker.ready() else ""
	return nm if nm != "" and FileAccess.file_exists(DIR + nm + ".vrm") else ""

## имя модели по внешности: своё у героя (doll) важнее общего из config/anime.tres
static func pick(look: HeroLookDef) -> String:
	if look != null and look.doll != "":
		return "" if look.doll == "Кубики" else look.doll
	return AnimeBody.conf().hero

## на этом скелете сейчас герой из файла?
static func on(sk: Skeleton3D) -> bool:
	return sk.has_node("VrmHero")

static func remove(sk: Skeleton3D) -> void:
	for ch in sk.get_children():
		if ch is VrmHero:
			sk.remove_child(ch)
			ch.queue_free()

## надеть модель на скелет героя. false — файл не читается
static func dress(sk: Skeleton3D, nm: String, worn := [], look: HeroLookDef = null) -> bool:
	var src := HeroMaker.src(look) if nm == HeroMaker.NAME else _load(DIR + nm + ".vrm")
	if src.is_empty():
		return false
	var me := VrmHero.new()
	me.name = "VrmHero"
	me.set_meta("hero_vox", true)
	me._build(sk, src, worn, nm)
	return true

## герой уже собран из частей, поменяли одну из них: остальное живёт дальше, волосы, поза и моргание не начинаются заново.
## Кости те же — меняются только сетки и размеры; кости другие (новая причёска, хвост) — новая модель подхватывает движение прежней.
## false — переодеть обычным путём
static func change(sk: Skeleton3D, nm: String, worn := [], look: HeroLookDef = null) -> bool:
	var was := sk.get_node_or_null("VrmHero") as VrmHero
	if nm != HeroMaker.NAME or was == null or was._file != nm or not was.is_inside_tree():
		return false
	var src := HeroMaker.src(look)
	if src.is_empty():
		return false
	if is_same(src["mats"], was._src.get("mats")) and src["tall"] == was._tall and worn.is_empty() and was._worn.is_empty():
		return true      # сменили краску: материалы общие, уже перекрашены
	var pose := []      # поза героя не сбивается
	for i in sk.get_bone_count():
		pose.append([sk.get_bone_pose_position(i) - sk.get_bone_rest(i).origin, sk.get_bone_pose_rotation(i), sk.get_bone_pose_scale(i)])
	var me := was
	if was._same(src):
		was._swap(src)
	else:
		me = VrmHero.new()
		me.set_meta("hero_vox", true)
		me._t = was._t
	me._pose = pose
	me._build(sk, src, worn, nm)
	if me != was:
		var h := was._my.get_node_or_null("Hair") as HairSwing
		var h2 := me._my.get_node_or_null("Hair") as HairSwing
		if h != null and h2 != null:
			h2.take(h)
		sk.skeleton_updated.disconnect(was._follow)
		sk.remove_child(was)
		was.queue_free()
		me.name = "VrmHero"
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
	if im.has_meta("mips"):     # get_image() читает картинку с видеокарты — это долго, спрашиваем один раз
		return im
	if im is ImageTexture and not (im as ImageTexture).get_image().has_mipmaps():
		var p := (im as ImageTexture).get_image()
		p.generate_mipmaps()
		im = ImageTexture.create_from_image(p)
		var l := st.get_images()
		l[st.get_textures()[i].src_image] = im
		st.set_images(l)
	im.set_meta("mips", true)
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

# качающиеся цепочки: корень и конец. Упругость у всех своя, по длине пряди (HairSwing): в файлах она под другую программу
static func _springs(st: GLTFState, ext: Dictionary, v: Dictionary, o: Dictionary) -> void:
	var nodes: Array = st.json["nodes"]
	for g: Dictionary in (v.get("secondaryAnimation", {}) as Dictionary).get("boneGroups", []):
		if String(g.get("comment", "")) == "Bust":
			continue
		for r in g.get("bones", []):
			var e := int(r)
			while not (nodes[e].get("children", []) as Array).is_empty():
				e = int(nodes[e]["children"][0])
			o["springs"].append([_bone(st, int(r)), _bone(st, e)])
	for g: Dictionary in (ext.get("VRMC_springBone", {}) as Dictionary).get("springs", []):
		var js: Array = g.get("joints", [])
		if js.size() < 2:
			continue
		o["springs"].append([_bone(st, int(js[0]["node"])), _bone(st, int(js[-1]["node"]))])

# ───── сборка на герое ─────

const LAY_OUT := 0.45               # куда от руки ложится крупная вещь: в сторону ладони и вдоль пальцев
const LAY_DOWN := 0.9
const LAY_SOFT := 12.0              # как быстро вещь ложится заново, когда кисть повернулась
var _lay_id := 0
var _lay_at := Vector3.ZERO
static var _lays := {}              # [сетка, направление] → точка вещи у ладони
const UMB := 0.05                   # полутолщина ручки зонта, м
const REACH := 0.06                 # дальше этого от ладони ручка не отходит, м: толстая вещь пальцами не обхватится

var _src := {}                      # из чего собран
var _file := ""
var _tall := 0.0
var _worn := []
var _pose: Array = []               # поза скелета героя, которую сборка должна вернуть
var _sk: Skeleton3D                 # скелет героя
var _my: Skeleton3D                 # скелет модели
var _pairs: Array = []              # [кость модели, кость героя, поворот покоя, родитель]
var _help: Array = []               # кости вещей: [кость, за чьим поворотом, доля] — AnimeGear
var _fist := {}                     # кость пальца → поворот: кулак и свободная рука
var _open := {}
var _box := {}                      # обе руки сжаты: бьёт кулаками
var _box_k := 0.0
var _held := false
var _more := {}                     # кости, которых у героя нет или они грубее: кость модели → [номер в HeroMotion, поворот покоя]
var _hold := {}                     # рука → [вещь, её место от ладони, полутолщина ручки (−1 — место задано само), за что держит]
var _tube := {}                     # рука → где в кулаке ручка: [между пальцами, от ладони], в осях кисти модели
var _palm := Vector3.ZERO
var _curl := 0.0                    # насколько кулак раскрыт под толщину ручки
var _hands := {}                    # рука → кость кисти модели
var _wide := ARM_WIDE              # насколько отведены опущенные руки
var _head := -1
var _neck := -1
var _chains: Array = []             # пряди: [корень, конец]
var _body := {}                     # кости, сквозь которые волосы не проходят
var _faces: Array[MeshInstance3D] = []
var _lids: Array = []               # [сетка, номер формы]
var _t := 0.0

func _build(sk: Skeleton3D, src: Dictionary, worn := [], file := "") -> void:
	_sk = sk
	_src = src
	_file = file
	_tall = src.get("tall", TALL)
	_worn = worn
	var fresh := _my == null
	if fresh:
		_my = (src["sk"] as Skeleton3D).duplicate()
	var bones: Dictionary = src["bones"]
	var at := func(k: String) -> int: return _my.find_bone(bones.get(k, ""))
	# размер — по росту, лицом туда же, куда герой
	var top := 0.0
	for mi: MeshInstance3D in _my.find_children("*", "MeshInstance3D", false, false):
		top = maxf(top, mi.mesh.get_aabb().end.y)
	var hb: int = at.call("head")      # рост — по макушке: уши и высокая причёска торчат сверх него и тело не ужимают
	if hb >= 0:
		top = minf(top, _my.get_bone_global_rest(hb).origin.y * CROWN)
	var k: float = src.get("tall", TALL) / maxf(top, 0.1)
	var turn := Basis(Vector3.UP, PI if src["old"] else 0.0)
	_my.transform = Transform3D(turn.scaled(Vector3.ONE * k), Vector3.ZERO)
	if fresh:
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
	for i in _pose.size():
		sk.set_bone_pose_position(i, sk.get_bone_rest(i).origin + _pose[i][0])
		sk.set_bone_pose_rotation(i, _pose[i][1])
		sk.set_bone_pose_scale(i, _pose[i][2])
	_pose = []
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
	for b: String in HeroMotion.EXTRA:
		var i: int = at.call(b)
		if i >= 0:
			_more[i] = [HeroMotion.EXTRA[b], turn * _my.get_bone_global_rest(i).basis.orthonormalized()]
			if b != "chest":
				_pairs.append([i, -1, Basis.IDENTITY])
	_pairs.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	_help = AnimeGear.dress(_my, bones, turn, worn, "%s|%d" % [file, src["stamp"]])     # броня и одежда поверх (05c_worn.gd)
	_wide = ARM_WIDE + AnimeGear.wide(worn)
	_head = at.call("head")
	_neck = at.call("neck")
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
	_tubes(bones)
	for q: Array in src["springs"]:
		if not String(q[0]).contains("Skirt"):      # полы одежды держатся ног, им качаться нельзя
			_chains.append(q)
	_body = {"head": _head, "neck": _neck, "chest": at.call("chest"), "hips": at.call("hips"), "arm_l": at.call("leftUpperArm"), "arm_r": at.call("rightUpperArm")}
	if not fresh:
		var hs := _my.get_node_or_null("Hair") as HairSwing
		if hs != null:
			hs.refit(_body)
		_follow()
		return
	sk.add_child(self)
	if not sk.skeleton_updated.is_connected(_follow):
		sk.skeleton_updated.connect(_follow)
	_follow()

# те же кости и те же пряди?
func _same(src: Dictionary) -> bool:
	var s: Skeleton3D = src["sk"]
	if src["springs"] != _src["springs"] or s.get_bone_count() > _my.get_bone_count():
		return false
	for i in s.get_bone_count():
		if s.get_bone_name(i) != _my.get_bone_name(i) or s.get_bone_parent(i) != _my.get_bone_parent(i):
			return false
	return s.get_bone_count() == _my.get_bone_count() or _my.get_bone_name(s.get_bone_count()).begins_with("gear_")

# размеры костей и сетки — новые, всё остальное на месте. Дальше _build заново считает посадку
func _swap(src: Dictionary) -> void:
	var s: Skeleton3D = src["sk"]
	for i in s.get_bone_count():
		var a := _my.get_bone_rest(i)
		var b := s.get_bone_rest(i)
		if a == b:
			continue
		var turned := a.basis.get_rotation_quaternion().inverse() * _my.get_bone_pose_rotation(i)
		_my.set_bone_rest(i, b)
		_my.set_bone_pose_position(i, b.origin)
		_my.set_bone_pose_rotation(i, b.basis.get_rotation_quaternion() * turned)
	var old := {}
	for mi: MeshInstance3D in _my.find_children("*", "MeshInstance3D", false, false):
		if String(mi.name).begins_with("Gear_"):
			_my.remove_child(mi)
			mi.free()
		else:
			old[String(mi.name)] = mi
	for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", false, false):
		var nm := String(mi.name)
		if old.has(nm):
			var to: MeshInstance3D = old[nm]
			to.mesh = mi.mesh
			to.cast_shadow = mi.cast_shadow
			if mi.has_meta("top"):
				to.set_meta("top", mi.get_meta("top"))
			elif to.has_meta("top"):
				to.remove_meta("top")
			old.erase(nm)
		else:
			_my.add_child(mi.duplicate())
	for mi: MeshInstance3D in old.values():
		_my.remove_child(mi)
		mi.free()
	for q: Array in [_pairs, _faces, _lids, _chains]:
		q.clear()
	for q: Dictionary in [_more, _hands, _tube]:
		q.clear()
	_held = false
	_curl = 0.0
	_soft = 0.0

# пальцы чуть согнуты: прямые выглядят куклой
func _fingers(bones: Dictionary, turn: Basis) -> void:
	_fist = _bend(bones, turn, ["right"], true)
	_open = _bend(bones, turn, ["left", "right"], false)
	_box = _bend(bones, turn, ["left", "right"], true)
	for i: int in _open:
		_my.set_bone_pose_rotation(i, _open[i])

## рукоять в правой руке: кулак сжат. r — полутолщина ручки, м: под толстую пальцы раскрыты
func grip(on_: bool, r := 0.0) -> void:
	var c := snappedf(clampf(inverse_lerp(0.016, 0.075, r), 0.0, 1.0) * 0.62, 0.02) if on_ else 0.0
	if on_ == _held and c == _curl:
		return
	_held = on_
	_curl = c
	for i: int in _fist:
		_my.set_bone_pose_rotation(i, (_fist[i] as Quaternion).slerp(_open[i], c) if on_ else _open[i])

## свободные пальцы согнуты сильнее: 0 — как обычно, 1 — почти обхватили (руки скрещены)
var _soft := 0.0
func relax(k: float) -> void:
	k = snappedf(k, 0.02)
	if k == _soft:
		return
	_soft = k
	for i: int in _open:
		if not (_held and _fist.has(i)):
			_my.set_bone_pose_rotation(i, (_open[i] as Quaternion).slerp(_box[i], k))

## бьёт кулаками: обе руки плавно сжимаются и раскрываются. Зовётся каждый кадр после grip(false)
func fists(on_: bool, delta: float) -> void:
	var k := move_toward(_box_k, 1.0 if on_ else 0.0, delta * (20.0 if on_ else 4.0))
	if k <= 0.0 and _box_k <= 0.0:
		return
	_box_k = k
	_curl = -1.0   # пальцы стоят не так, как их оставил grip
	for i: int in _box:
		_my.set_bone_pose_rotation(i, (_open[i] as Quaternion).slerp(_box[i], k))

# где в сжатом кулаке ручка: посередине между косточками и кончиками среднего и безымянного пальцев
func _tubes(bones: Dictionary) -> void:
	for s: String in _hands:
		var h: int = _hands[s]
		var k := Vector3.ZERO
		var tip := Vector3.ZERO
		var n := 0
		var fist := _bend(bones, _my.transform.basis.orthonormalized(), [s], true)
		for f in ["Middle", "Ring"]:
			var ids := []
			for q in ["Proximal", "Intermediate", "Distal"]:
				ids.append(_my.find_bone(bones.get(s + f + q, "")))
			if ids.has(-1) or _my.get_bone_parent(ids[0]) != h:
				continue
			var at := _my.get_bone_rest(ids[0])
			k += at.origin
			at.basis = Basis(fist[ids[0]])
			for i in [1, 2]:
				at = at * Transform3D(Basis(fist[ids[i]]), _my.get_bone_rest(ids[i]).origin)
			tip += at.origin
			n += 1
		if n > 0:
			k /= n
			tip /= n
			var out := tip - k
			out = (out - k.normalized() * out.dot(k.normalized())).normalized()      # из ладони наружу
			_tube[s] = [k.lerp(tip, 0.5), out, k]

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

# волосы, шарф, косы, хвост (HairSwing). Только когда модель уже в дереве
func _ready() -> void:
	if _chains.is_empty() or _my.has_node("Hair"):
		return
	HairSwing.hang(_my, _chains, _body)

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
	var rec: HeroMotion = _sk.get_meta("motion") if _sk.has_meta("motion") else null
	if rec != null and not rec.on:
		rec = null
	for p: Array in _pairs:
		var i: int = p[0]
		var up := _my.get_bone_parent(i)
		if p[1] < 0 and rec == null:      # плечи, шею и носки ведёт только запись
			if i != _neck:
				_my.set_bone_pose_rotation(i, _my.get_bone_rest(i).basis.get_rotation_quaternion())
			continue
		var g := Basis.IDENTITY
		if p[1] >= 0:
			g = inv * (out.get(p[1], Basis.IDENTITY) as Basis) * _sk.get_bone_global_pose(p[1]).basis.orthonormalized() * (p[2] as Basis)
		if rec != null and _more.has(i):
			var m: Array = _more[i]
			var q := inv * rec.glob[m[0]] * (m[1] as Basis)
			g = (_my.get_bone_global_pose(up).basis.orthonormalized() * _my.get_bone_rest(i).basis.orthonormalized() if p[1] < 0 else g).slerp(q, rec.k)
		if i == _head and _neck >= 0 and rec == null:      # шея — на полпути от груди к голове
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

	if _tube.has("right"):
		var b := _sk.global_transform * _my.transform * (_my.get_bone_global_pose(_hands["right"]) * _seat("right", UMB))
		_palm = b - _sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone("hand.R")).origin
	for k: String in _hold:
		_put(k)

## вещь в руке (узел на кости героя): ладонь модели чуть в стороне от кости, вещь едет за ладонью. right — правая рука.
## r ≥ 0 — вещь лежит в самом кулаке точкой at (в её осях), r — полутолщина ручки, м (в мире)
func hold(n: Node3D, right := true, r := -1.0, at := Vector3.ZERO) -> void:
	var k := "right" if right else "left"
	_hold[k] = [n, n.position, r, at]
	_put(k)

## крупная вещь, которую кулаком не обхватить: лежит боком в правой ладони, пальцы поверх. Касается ладони та точка вещи, что к ней ближе
func lay(n: MeshInstance3D) -> void:
	var t: Array = _tube.get("right", [])
	var bone := _sk.find_bone("hand.R")
	if t.is_empty() or n.mesh == null or bone < 0:
		return
	var fingers := ((t[0] as Vector3) - (t[1] as Vector3) * ((t[0] as Vector3) - (t[2] as Vector3)).dot(t[1])).normalized()      # вдоль кисти
	var to := _sk.get_bone_global_pose(bone).affine_inverse() * _my.transform * _my.get_bone_global_pose(_hands["right"])
	var dir := (n.basis.inverse() * (to.basis * ((t[1] as Vector3) * LAY_OUT + fingers * LAY_DOWN))).normalized()
	var id := [n.mesh.get_rid().get_id(), dir.snappedf(0.1)]
	if not _lays.has(id):
		var b := n.mesh.get_aabb()
		var hit := n.mesh.generate_triangle_mesh().intersect_ray(b.get_center() - dir * b.size.length(), dir)
		_lays[id] = hit["position"] if not hit.is_empty() else b.get_center()
	if _lay_id != id[0]:
		_lay_id = id[0]
		_lay_at = _lays[id]
	_lay_at = _lay_at.lerp(_lays[id], minf(1.0, get_process_delta_time() * LAY_SOFT))      # кисть гнётся — вещь перекатывается плавно, без рывка
	hold(n, true, 0.0, _lay_at)

## от запястья героя до середины правого кулака, в мире: чтобы ручка зонта шла через кулак, а не через запястье. Снято, когда обе позы были одного кадра
func palm() -> Vector3:
	return _palm

# где в кулаке середина ручки полутолщиной r, в осях кисти модели: толстая ложится на ладонь боком, а не внутрь неё
func _seat(k: String, r: float) -> Vector3:
	var t: Array = _tube[k]
	var m := maxf(_sk.global_transform.basis.get_scale().y * _my.transform.basis.get_scale().y, 0.001)      # метров мира в одном метре модели
	var at: Vector3 = t[0]
	return at + (t[1] as Vector3) * maxf(0.0, minf(r, REACH) / m - (at - (t[2] as Vector3)).dot(t[1]))

func _put(k: String) -> void:
	var n: Variant = _hold[k][0]
	if not is_instance_valid(n) or not (n as Node3D).get_parent() is BoneAttachment3D:
		return
	var b := _sk.find_bone("hand.R" if k == "right" else "hand.L")
	if ((n as Node3D).get_parent() as BoneAttachment3D).bone_name != _sk.get_bone_name(b) or not _hands.has(k):
		return
	var to := _sk.get_bone_global_pose(b).affine_inverse() * _my.transform
	var hand := _my.get_bone_global_pose(_hands[k])
	var r: float = _hold[k][2]
	if r >= 0.0 and _tube.has(k):
		(n as Node3D).position = to * (hand * _seat(k, r)) - (n as Node3D).basis * (_hold[k][3] as Vector3)
		return
	(n as Node3D).position = _hold[k][1] + to * hand.origin

func _process(dt: float) -> void:
	if _head < 0 or not is_visible_in_tree():
		return
	var h := _sk.find_bone("head")
	var f := (_sk.global_basis * _sk.get_bone_global_pose(h).basis).z.normalized()
	for m in _faces:
		m.set_instance_shader_parameter("ahead", f)
	_t += dt
	var s := fposmod(_t, 4.3)
	var v := 1.0 - clampf(absf(s - 0.1) / 0.1, 0.0, 1.0)
	if fposmod(_t, 12.9) > 8.6:            # иногда моргает дважды
		v = maxf(v, 1.0 - clampf(absf(s - 0.42) / 0.1, 0.0, 1.0))
	for l: Array in _lids:
		(l[0] as MeshInstance3D).set_blend_shape_value(l[1], v)
