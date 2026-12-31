@tool
class_name AnimeBeast
extends RefCounted
## РАСПИСАННЫЕ МОБЫ И ДРУЗЬЯ (config/anime.tres: mobs, friends). Фигура вылеплена и раскрашена заранее: tools/beasts, готовое —
## models/anime/beasts/<имя>.glb (части) и картинки <имя>_c (краска), _n (рельеф), _m (маска), _shut (закрытые глаза).
## Имя — id врага или существа. Нет такого файла — фигура остаётся прежней. Цвет тела меняется настройкой, как и у кубиков.

const DIR := "res://models/anime/beasts/"
# цвет тела, каким он нарисован: выбранный другой — краска сдвигается во столько же раз
const DRAWN := {
	"slime": Color(1, 0.6, 0.66), "stump": Color(0.7, 0.48, 0.31), "ember": Color(0.17, 0.14, 0.17),
	"shroom": Color("b56bea"), "beetle": Color("43a985"), "spider": Color("5a4a96"), "hound": Color("8d7483"), "rat": Color("9a937f"), "bat": Color("5f5fa8"),
	"ghost": Color("dfeefc"), "bloater": Color("8f9a6e"), "fire_el": Color("ff9632"), "wraith": Color("6062b4"), "golem": Color("9a98ac"), "skeleton": Color("f4ead6"),
	"puhl": Color("f6e2b8"), "listouh": Color("d8b98c"), "kaplyush": Color("6fc3ea"), "kamnelob": Color("b9aa96"), "mertsun": Color("6b62a8"), "gromushek": Color("56627e"),
	"peschen": Color("e8c27a"), "snezhen": Color("f3f7fc"), "parusenok": Color("f6e0bd"), "ovechka": Color("faf4e6"), "tyulyunya": Color("e6edfa"), "molnenok": Color("8f86dc"),
	"ogonyok": Color(1, 0.42, 0.07), "ogonyok_big": Color(1, 0.42, 0.07), "fonarych": Color(0.36, 0.25, 0.17), "fonarych_big": Color(0.36, 0.25, 0.17),
	"galewing": Color("f4e6cc"), "galewing_big": Color("f6ecd8"),
	"archer": Color("7cb84e"), "archer_big": Color("7cb84e"), "thief": Color("7cb84e"), "thief_big": Color("7cb84e"), "guard": Color("f4ead6"), "guard_big": Color("f4ead6"),
	"listouh_big": Color("d8b98c"), "molnenok_big": Color("8f86dc"), "stump_big": Color(0.7, 0.48, 0.31), "kamnelob_big": Color("b9aa96"), "hound_big": Color("8d7483"),
	"puhl_big": Color("f6e2b8"), "kaplyush_big": Color("6fc3ea"), "mertsun_big": Color("6b62a8"), "gromushek_big": Color("56627e"), "peschen_big": Color("e8c27a"),
	"snezhen_big": Color("f3f7fc"), "parusenok_big": Color("f6e0bd"), "ovechka_big": Color("faf4e6"), "tyulyunya_big": Color("e6edfa"),
	"shroom_big": Color("b56bea"), "beetle_big": Color("43a985"), "spider_big": Color("5a4a96"), "rat_big": Color("9a937f"), "bat_big": Color("5f5fa8"), "ghost_big": Color("dfeefc"), "bloater_big": Color("8f9a6e"), "fire_el_big": Color("ff9632"), "wraith_big": Color("6062b4"), "golem_big": Color("9a98ac"), "skeleton_big": Color("f4ead6"), "slime_big": Color(1, 0.6, 0.66), "ember_big": Color(0.17, 0.14, 0.17)}       # взрослые
# у кого движение своё (MobModel.animate): лапки жука, крылья, парение, сплющивание. Остальные шагают
const MOVES := {"beetle": "bug", "spider": "bug", "bat": "flyer", "ghost": "ghost", "wraith": "ghost", "shroom": "blob", "bloater": "blob", "fire_el": "blob", "galewing": "raptor"}
static var _kits := {}        # имя → {часть: [сетка, где стоит]}
static var _whole := {}       # имя → одна сетка на всё, для дальних
static var _lock := Mutex.new()

static func forget() -> void:
	_lock.lock()
	_kits.clear()
	_whole.clear()
	_lock.unlock()

static func has(id: String) -> bool:
	return DRAWN.has(id) and ResourceLoader.exists(DIR + id + ".glb")

static func mob_on(d: EnemyDef) -> bool:
	return d != null and AnimeBody.conf().mobs and AnimeMob.record == null and has(d.id)

## есть ли у врага взрослая фигура
static func mob_grows(d: EnemyDef) -> bool:
	return mob_on(d) and has(d.id + "_big")

static func friend_on(d: CreatureDef) -> bool:
	return AnimeBody.conf().friends and AnimeMob.record == null and d.own_vox == "" and d.form != LampLook.STREET and (d.form < CreatureLook.FLAME_BIG or is_grown(d)) and has(of(d))

## вырос ли друг и вылеплен ли он взрослым: метку grown ставит 12n4c_friend_grow
static func is_grown(d: CreatureDef) -> bool:
	return d.has_meta("grown") and has(d.id + "_big")

static func of(d: CreatureDef) -> String:
	return d.id + "_big" if is_grown(d) else d.id

# Замок — только на словарь. Грузить и строить под ним нельзя: фону для этого нужен главный поток, а тот может ждать этот же замок
static func _kept(box: Dictionary, id: String, made: Variant = null) -> Variant:
	_lock.lock()
	if made != null and not box.has(id):
		box[id] = made
	var out: Variant = box.get(id)
	_lock.unlock()
	return out

static func _kit(id: String) -> Dictionary:
	var had: Variant = _kept(_kits, id)
	if had != null:
		return had
	var k := {}
	var n := (load(DIR + id + ".glb") as PackedScene).instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		k[String(mi.name)] = [mi.mesh, mi.position]
	n.free()
	return _kept(_kits, id, k)

static func material(id: String, body: Color, fade := false, tex := "_c") -> ShaderMaterial:
	var c := AnimeBody.conf()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/beast_fade.gdshader" if fade else "res://shaders/beast.gdshader")
	m.set_shader_parameter("tex", load(DIR + id + tex + ".png"))
	if ResourceLoader.exists(DIR + id + "_n.png"):       # гладкой игрушке рельеф не нужен
		m.set_shader_parameter("bump", load(DIR + id + "_n.png"))
	m.set_shader_parameter("mask", load(DIR + id + "_m.png"))
	var was: Color = DRAWN[id]
	if id.begins_with("ogonyok") and body.b > body.r:       # редкий Огонёк горит синим: из рыжего умножением синего не сделать
		was = Color(was.b, was.g, was.r)
		m.set_shader_parameter("swap", 1.0)
	var a := was.srgb_to_linear()
	var b := body.srgb_to_linear()
	m.set_shader_parameter("dye", Vector3(b.r / a.r, b.g / a.g, b.b / a.b).clamp(Vector3.ZERO, Vector3.ONE * 6.0))
	m.set_shader_parameter("toy", 1.0)
	m.set_shader_parameter("look", c.look)
	m.set_shader_parameter("rim", c.rim)
	m.set_shader_parameter("soft", c.soft)
	return m

# ───── ВРАГ ─────

## те же имена частей и роли, что у MobModel: шагает и машет прежним кодом. H — рост, м
static func mob(d: EnemyDef, H: float, cols: Array) -> Node3D:
	var root := Node3D.new()
	root.name = "Mob3D"
	root.set_meta("shape", MOVES.get(d.id.trim_suffix("_big"), "custom"))
	var body: Color = DRAWN[d.id] if d.model_auto_colors else cols[1]       # цвета «с картинки» — значит, как нарисован
	root.set_meta("beast", [d.id, body])
	if d.model_hop:
		root.set_meta("hop", true)
	var mat := material(d.id, body)
	var kit := _kit(d.id)
	for p: String in kit:
		var mi := MeshInstance3D.new()
		mi.name = p
		mi.mesh = kit[p][0]
		mi.set_surface_override_material(0, mat)
		mi.position = (kit[p][1] as Vector3) * H
		mi.scale = Vector3.ONE * H
		var side := signf(mi.position.x)
		if p.begins_with("Leg"):
			mi.set_meta("prole", [1, (side < 0.0) != (mi.position.z < 0.0), side])
		elif p.begins_with("Arm"):
			mi.set_meta("prole", [2, false, side])
		elif p.begins_with("Tail"):
			mi.set_meta("prole", [3, false, 1.0])
		root.add_child(mi)
	if kit.size() > 1:
		var w := MeshInstance3D.new()
		w.name = "Whole"
		w.mesh = _one(d.id, kit)
		w.set_surface_override_material(0, mat)
		w.scale = Vector3.ONE * H
		w.visible = false
		root.add_child(w)
	return root

# все части одной сеткой, со своими упрощениями вдали
static func _one(id: String, kit: Dictionary) -> Mesh:
	var had: Variant = _kept(_whole, id)
	if had != null:
		return had
	var st := SurfaceTool.new()
	for p: String in kit:
		st.append_from(kit[p][0], 0, Transform3D(Basis.IDENTITY, kit[p][1]))
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	im.generate_lods(25.0, 60.0, [])
	return _kept(_whole, id, im.get_mesh())

## свой материал одному врагу: вспышка от удара, таяние
static func tinted(m: Node3D, fade: bool) -> ShaderMaterial:
	var q: Array = m.get_meta("beast")
	return material(q[0], q[1], fade)

# ───── СУЩЕСТВО ─────

## {кусок: [сетка, сустав, светящаяся сетка]} — как у CreatureLook.kit_of. cols — шкурка, полосы, живот…
static func friend(d: CreatureDef, cols: Array) -> Dictionary:
	var mat := material(of(d), cols[0])
	mat.set_shader_parameter("glow", d.glow)
	mat.set_shader_parameter("glow_power", d.glow_power * 0.65)
	var kit := _kit(of(d))
	var out := {}
	for p: String in kit:
		out[p] = [_painted(kit[p][0], mat), kit[p][1], null]
	return out

static func _painted(mesh: Mesh, mat: Material) -> Mesh:
	var m := mesh.duplicate() as Mesh
	m.surface_set_material(0, mat)
	return m

static var _shut := {}
static func shut_head(d: CreatureDef, cols: Array) -> Mesh:
	var id := of(d)
	var k := "%s%d" % [id, (cols[0] as Color).to_rgba32()]
	if not _shut.has(k):
		if not ResourceLoader.exists(DIR + id + "_shut.png"):
			return null
		_shut[k] = _painted(_kit(id)["head"][0], material(id, cols[0], false, "_shut"))
	return _shut[k]
