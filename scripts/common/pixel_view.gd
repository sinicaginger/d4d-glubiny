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

# свои рисунки: sprites/pixel_view/<имя>.aseprite — тег = сторона, видимые слои складываются в одну картинку,
# правые стороны — зеркало левых. Перечитывается после сохранения. {sides, w, h, ch (высота рисунка спереди)} или {}
static var _ase := {}
static func ase_sides(name: String) -> Dictionary:
	if name == "":
		return {}
	var path := OWN + name + ".aseprite"
	var now := Time.get_ticks_msec()
	var rec: Dictionary = _ase.get(name, {})
	if not rec.is_empty() and now - int(rec["t"]) < 1000:
		return rec["d"]
	if not FileAccess.file_exists(path):
		_ase[name] = {"t": now, "mt": 0, "d": {}}
		return {}
	var mt := FileAccess.get_modified_time(path)
	if not rec.is_empty() and int(rec["mt"]) == mt:
		rec["t"] = now
		return rec["d"]
	var a := AsepriteReader.read(path)
	var d := {}
	if not a.is_empty():
		var W: int = a["w"]
		var H: int = a["h"]
		var layers: Array = a["layers"]
		var sides := {}
		for tg: Dictionary in a["tags"]:
			var fi := int(tg["from"])
			if fi >= (a["frames"] as Array).size():
				continue
			var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
			var cels: Dictionary = a["frames"][fi]["cels"]
			var keys := cels.keys()
			keys.sort()
			for li: int in keys:
				if li >= layers.size():
					continue
				var L: Dictionary = layers[li]
				if not L["visible"] or L["group"] or String(L["name"]).begins_with("_"):
					continue
				var c: Dictionary = cels[li]
				var ci: Image = c["img"]
				img.blend_rect(ci, Rect2i(Vector2i.ZERO, ci.get_size()), Vector2i(int(c["x"]), int(c["y"])))
			sides[String(tg["name"])] = img
		for pr: Array in [["right", "left"], ["front_right", "front_left"], ["back_right", "back_left"]]:
			if not sides.has(pr[0]) and sides.has(pr[1]):
				var m: Image = (sides[pr[1]] as Image).duplicate()
				m.flip_x()
				sides[pr[0]] = m
		if sides.has("front"):
			var ch := (sides["front"] as Image).get_used_rect().size.y
			var tex := {}
			for k: String in sides:
				tex[k] = ImageTexture.create_from_image(sides[k])
			d = {"sides": tex, "w": W, "h": H, "ch": maxi(1, ch), "cw": maxi(1, (sides["front"] as Image).get_used_rect().size.x)}
	_ase[name] = {"t": now, "mt": mt, "d": d}
	return d

# свой рисунок на весь объект (моб, сундук, житель, птица): одна картинка на корне, по низу модели, ростом с модель
static func _apply_whole(root: Node3D, a: Dictionary, vertical: float) -> void:
	var ps := root.get_node_or_null("PVA") as PartSprite
	if ps != null and ps.get_meta("pv_src") == a:
		return
	var inv := root.global_transform.affine_inverse()
	var ab := AABB()
	var first := true
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var old := mi.get_node_or_null("PV")
		if old != null:
			old.free()
		if mi.mesh == null:
			continue
		if mi.is_visible_in_tree():
			var b := (inv * mi.global_transform) * mi.mesh.get_aabb()
			ab = b if first else ab.merge(b)
			first = false
		_hide(mi)
		mi.set_meta("pv_rid", -2)
	if first:
		return
	if ps == null:
		ps = _new_sprite("PVA", vertical)
		root.add_child(ps)
	ps.set_meta("pv_src", a)
	var px := ab.size.y / float(a["ch"])
	ps.pixel_size = px
	ps.sides = (a["sides"] as Dictionary).duplicate()
	ps.texture = ps.sides["front"]
	ps.position = Vector3(ab.get_center().x, ab.position.y + float(a["h"]) * px * 0.5, ab.get_center().z)
	ps.set("_p0_set", false)

static func _new_sprite(nm: String, vertical: float) -> PartSprite:
	var ps := PartSprite.new()
	ps.name = nm
	ps.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ps.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	ps.shaded = true
	ps.double_sided = true
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.vertical = vertical
	ps.by_body = false
	return ps

static func _hide(mi: MeshInstance3D) -> void:
	if not mi.has_meta("pv_shadow"):
		mi.set_meta("pv_shadow", mi.cast_shadow)
	if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	else:
		mi.transparency = 1.0
		mi.set_meta("pv_transp", true)

# включить: у каждой сетки внутри root — пиксельная картинка (дочерний PartSprite «PV»); name — для своих картинок
static func apply(root: Node, px: float, vertical: float, name := "") -> void:
	var wa := ase_sides(name)
	if not wa.is_empty() and root is Node3D:
		_apply_whole(root as Node3D, wa, vertical)
		return
	var pva := root.get_node_or_null("PVA")
	if pva != null:   # свой рисунок убрали — обратно к снимкам
		pva.free()
		for m2: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			m2.remove_meta("pv_rid")
	var i := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "PVSkip" or mi.has_meta("pv_skip"):
			continue
		i += 1
		var ps := mi.get_node_or_null("PV") as PartSprite
		var rid := mi.mesh.get_rid().get_id() if mi.mesh != null else 0
		var own := ase_sides(String(mi.get_meta("pv_name", "")))   # своя картинка у вещи (оружие по иконке)
		if not own.is_empty():
			if ps != null and ps.get_meta("pv_src", null) == own:
				continue
			if ps != null:
				ps.free()
			if mi.mesh == null:
				continue
			var mb := mi.mesh.get_aabb()
			ps = _new_sprite("PV", vertical)
			ps.set_meta("pv_src", own)
			ps.pixel_size = maxf(mb.size.x, mb.size.y) / float(maxi(int(own["ch"]), int(own["cw"])))
			ps.position = mb.get_center()
			ps.sides = (own["sides"] as Dictionary).duplicate()
			ps.texture = ps.sides["front"]
			ps.order = i
			mi.add_child(ps)
			_hide(mi)
			mi.set_meta("pv_rid", rid)
			continue
		if ps != null and ps.has_meta("pv_src"):
			ps.free()
			ps = null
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
				var ownp := OWN + "%s_%s.png" % [name, k]
				if ResourceLoader.exists(ownp):
					sd[k] = load(ownp)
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
	var pva := root.get_node_or_null("PVA")
	if pva != null:
		pva.free()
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
	for ps in root.find_children("PV*", "Sprite3D", true, false):
		(ps as Sprite3D).modulate = c
