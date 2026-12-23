class_name PixelView
## «Всё в пикселях» (game_config pixel_view): любая модель из кубиков (мобы, оружие и щит героя, сундуки и вещи
## в воксельном виде) показывается как пиксельные картинки со всех сторон — как спрайтовый герой (PartSprite):
## с какой стороны смотришь, та сторона и нарисована. Картинки снимаются с самой модели (1 пиксель = pixel м),
## своя картинка — sprites/pixel_view/<имя>_<сторона>.png (front, front_left, left, back_left, back,
## back_right, right, front_right, top, bottom) — берётся вместо снимка.
## Сама модель остаётся невидимой, но отбрасывает тень (герой и мобы с тенью, как были).

const DIRS := {"front": 0.0, "front_left": 45.0, "left": 90.0, "back_left": 135.0, "back": 180.0,
	"back_right": -135.0, "right": -90.0, "front_right": -45.0}
const OWN := "res://sprites/pixel_view/"
static var _cache := {}

# снимок модели со всех сторон: {sides: {сторона: Texture2D}, center: Vector3 (в осях модели)};
# пока снимается (видеокартой, в фоне — PixelBaker) — {}; модель тем временем видна как есть
static func bake(mesh: Mesh, px: float) -> Dictionary:
	if mesh == null or px <= 0.0:
		return {}
	var key := "%d|%.4f" % [mesh.get_rid().get_id(), px]
	if _cache.has(key):
		return _cache[key]
	PixelBaker.request(mesh, px, key)
	return {}

static func store(key: String, out: Dictionary) -> void:
	_cache[key] = out

# включить: у каждой сетки внутри root — пиксельная картинка (дочерний PartSprite «PV»); name — для своих картинок
static func apply(root: Node, px: float, vertical: float, name := "") -> void:
	var i := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "PVSkip" or mi.has_meta("pv_skip"):
			continue
		i += 1
		var ps := mi.get_node_or_null("PV") as PartSprite
		var rid := mi.mesh.get_rid().get_id() if mi.mesh != null else 0
		if ps != null and int(mi.get_meta("pv_rid", -1)) == rid:
			continue
		if ps != null:
			ps.free()
		mi.set_meta("pv_rid", rid)
		if not mi.is_visible_in_tree():
			mi.remove_meta("pv_rid")
			continue   # спрятанные (дальний кусок моба) — когда покажутся
		var b := bake(mi.mesh, px)
		if b.is_empty() or (b["sides"] as Dictionary).is_empty():
			mi.remove_meta("pv_rid")   # ещё снимается — в следующий раз
			continue
		var sd: Dictionary = (b["sides"] as Dictionary).duplicate()
		if name != "":
			for k: String in sd.keys():
				var own := OWN + "%s_%s.png" % [name, k]
				if ResourceLoader.exists(own):
					sd[k] = load(own)
		ps = PartSprite.new()
		ps.name = "PV"
		ps.pixel_size = px
		ps.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		ps.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		ps.shaded = true
		ps.double_sided = true
		ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ps.position = b["center"]
		ps.vertical = vertical
		ps.by_body = false
		ps.order = i
		ps.order_mirror = i
		ps.sides = sd
		ps.texture = sd["front"]
		mi.add_child(ps)
		if not mi.has_meta("pv_shadow"):
			mi.set_meta("pv_shadow", mi.cast_shadow)
		# сама модель — только тень
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			mi.transparency = 1.0
			mi.set_meta("pv_transp", true)

# выключить: убрать картинки, вернуть модели
static func revert(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var ps := mi.get_node_or_null("PV")
		if ps != null:
			ps.free()
		if mi.has_meta("pv_shadow"):
			mi.cast_shadow = mi.get_meta("pv_shadow")
			mi.remove_meta("pv_shadow")
		if mi.has_meta("pv_transp"):
			mi.transparency = 0.0
			mi.remove_meta("pv_transp")
		mi.remove_meta("pv_rid")

# цвет (вспышка от удара, таяние) — всем картинкам внутри
static func tint(root: Node, c: Color) -> void:
	for ps in root.find_children("PV", "Sprite3D", true, false):
		(ps as Sprite3D).modulate = c
