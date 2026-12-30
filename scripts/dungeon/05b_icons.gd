extends "res://scripts/dungeon/05_items.gd"
# ГЛУБИНЫ · подземелье · ВЕЩИ ИЗ КУБИКОВ: какая модель у какой вещи — на иконке, в руках и на земле
# Цепочка файлов: 01_data → … → 05_items → 05b_icons → 05c_worn → 06_inventory → … → dungeon.gd (каждый расширяет предыдущий).
#
# Рисует scripts/common/icon_vox.gd, настройки — config/icons.tres. Фигуры для мира — scripts/common/icon_body.gd.
# Вещь в мире — та же, что на иконке: картинке Sprite3D её даёт _item_look, рукам — _hand_fit, готовая фигура — VoxThing.make.
# Новой вещи ничего писать не надо: есть models/icons/<имя>.vox — берётся модель, нет — объёмной становится её картинка PNG.
# Имя: материал, еда — id; оружие, одежда, рецепт — имя файла в config; посылка — cargo_<имя файла без номера>; реликвия — relic_<id>.

# доспехи и украшения из кода (05_items.gd → _make_item) узнаём по названию: у найденных раньше другого признака нет
const ICON_WORDS := [["капюшон", "hood"], ["шапель", "kettle_hat"], ["шлем", "helmet"], ["стёганка", "padded"], ["кольчуга", "mail"], ["латы", "armor"],
	["скороходы", "swift_boots"], ["поножи", "greaves"], ["сапоги", "boots"], ["знак", "sign_shield"], ["баклер", "buckler"], ["деревянный щит", "wood_shield"], ["башенный щит", "tower_shield"],
	["амулет мага", "amulet_mage"], ["амулет стойкости", "amulet_stamina"], ["клык вампира", "vampire_fang"]]
# что показать, если своей модели у вещи нет: по прежней картинке
const ICON_KINDS := {"sword": "mech", "dagger": "kinzhal", "axe": "topor", "mace": "bulava", "hammer": "molot", "spear": "kopyo", "bow": "korotkiy_luk",
	"crossbow": "arbalet", "staff": "posoh_buri", "wand": "zhezl_iskr", "chest": "armor"}

var _icon_memo := {}      # отпечаток вещи → картинка: хотбар спрашивает каждый кадр
var _icon_files := {}     # название из config → имя файла

func _icons_reset() -> void:
	_icon_memo.clear()
	_icon_files.clear()

func _item_icon(it: Dictionary) -> Texture2D:
	if it.is_empty():
		return null
	var k := [it.get("slot"), it.get("name"), it.get("id"), it.get("icon"), it.get("tex"), it.get("ov"), it.get("n"), it.get("look")].hash()
	if not _icon_memo.has(k):
		if _icon_memo.size() > 500:
			_icon_memo.clear()
		if String(it.get("slot", "")) == "relic":
			_icon_memo[k] = _relic_icon(String(it["id"]))
		else:
			var pic := _item_tex(it)
			# sprites/chest.png — это сундук, а не нагрудник: у доспеха такая картинка модель не заменяет
			var own := not it.has("look") and String(it.get("icon", "")) != "chest" and IconVox.redrawn(pic)
			_icon_memo[k] = IconVox.icon(_icon_names(it), {} if it.has("look") else it.get("ov", {}), pic, own)
	return _icon_memo[k]

func _relic_icon(id: String) -> Texture2D:
	var k := "relic_" + id
	if not _icon_memo.has(k):
		_icon_memo[k] = IconVox.icon([k], {}, _relic_tex(id))   # картинка у реликвий общая с оружием и зельями, модель у каждой своя
	return _icon_memo[k]

func _cargo_icon(cd: Resource) -> Texture2D:
	var f := cd.resource_path.get_file().get_basename()
	return IconVox.icon(["cargo_" + f.trim_prefix(f.get_slice("_", 0) + "_"), "cargo_" + f, "cargo"], {}, _tex("crate") if ResourceLoader.exists(SPR + "crate.png") else null)

func _icon_names(it: Dictionary) -> Array:
	var out: Array = []
	if it.has("look"):   # вещь из config/loot: у каждой своя модель
		out.append(String(it["look"]))
	match String(it.get("slot", "")):
		"weapon":
			if String(it.get("type", "")) == "builder":
				out.append("builder")
			elif it.has("n"):
				out.append(_icon_file("res://config/weapons", String(it["n"])))
		"mat", "food":
			out.append(String(it.get("id", "")))
			if it.has("tex"):
				return out   # есть своя картинка — общая модель вместо неё не нужна
		"potion": out.append("potion")
		"heal": out.append("heal")
		"pet": out.append("pet")
		"head", "body", "feet", "shield", "amulet":
			var nm := String(it.get("name", "")).to_lower()
			out.append(_icon_file("res://config/clothes", String(it.get("name", ""))))
			for w: Array in ICON_WORDS:
				if nm.contains(w[0]):
					out.append(w[1])
					break
	var ic := String(it.get("icon", ""))
	if ic != "" and not (String(it.get("slot", "")) in ["mat", "food"]):
		out.append(ICON_KINDS.get(ic, ic))
	return out

func _icon_file(dir: String, title: String) -> String:
	if not _icon_files.has(dir):
		var m := {}
		for p: String in Game._list_res(dir):
			var r := load(p)
			if r != null and r.get("title") != null:
				m[String(r.get("title"))] = p.get_file().get_basename()
		_icon_files[dir] = m
	return String((_icon_files[dir] as Dictionary).get(title, ""))

# ───── ВЕЩЬ В МИРЕ ─────

## вещь на земле, на алтаре, в полёте: спрайту — иконка, а фигуру из кубиков по ней поставит _vs_update (13b_voxel_sprites.gd).
## pic — прежняя пиксельная картинка: по ней размер, и она же видна, если иконки выключены
func _item_look(s: Sprite3D, pic: Texture2D, icon: Texture2D) -> void:
	if not s.has_meta("px"):
		s.set_meta("px", s.pixel_size)
	var px: float = s.get_meta("px")
	if icon == null or not icon.has_meta("body") or pic == null:
		s.texture = pic if pic != null else icon
		s.pixel_size = px
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		return
	if s.texture == icon:
		return
	s.texture = icon
	var m := px * float(maxi(pic.get_width(), pic.get_height()))
	s.set_meta("vox_m", m)
	s.pixel_size = m / float(icon.get_width())
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

# где на прежней картинке оружие: середина вдоль диагонали, длина по ней и поперёк неё, в точках картинки. По ней модель ложится в тот же хват
var _diag_memo := {}
func _pic_diag(tex: Texture2D) -> Vector3:
	var id := tex.get_rid().get_id()
	if not _diag_memo.has(id):
		var img := tex.get_image()
		if img.is_compressed():
			img = img.duplicate()
			img.decompress()
		var lo := INF
		var hi := -INF
		var lo2 := INF
		var hi2 := -INF
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					var t := (float(x) + 0.5 - img.get_width() * 0.5 + img.get_height() * 0.5 - float(y) - 0.5) * sqrt(0.5)
					lo = minf(lo, t - 0.5)
					hi = maxf(hi, t + 0.5)
					var t2 := (float(x) - img.get_width() * 0.5 - img.get_height() * 0.5 + float(y) + 1.0) * sqrt(0.5)
					lo2 = minf(lo2, t2 - 0.5)
					hi2 = maxf(hi2, t2 + 0.5)
		_diag_memo[id] = Vector3((lo + hi) * 0.5, hi - lo, hi2 - lo2) if hi > lo else Vector3(0, img.get_width(), img.get_width())
	return _diag_memo[id]

## как поставить фигуру на место прежней сетки из картинки (в её точках): оружие — по диагонали, остальное — прямо
func _hand_fit(body: IconBody, pic: Texture2D, weapon: bool, mirror := false, bow := false) -> Transform3D:
	var s := body.size
	if s == Vector3.ZERO:
		return Transform3D.IDENTITY
	if not weapon:
		return Transform3D(Basis.from_scale(Vector3.ONE * float(maxi(pic.get_width(), pic.get_height())) / maxf(s.x, maxf(s.y, s.z))), Vector3.ZERO)
	var d := _pic_diag(pic)
	var at := Vector3(-1.0 if mirror else 1.0, 1.0, 0.0) * sqrt(0.5) * d.x
	if bow:   # лук: дугой вперёд, плечи — поперёк
		return Transform3D(Basis(Vector3.BACK, PI * (-0.25 if mirror else -0.75)).scaled(Vector3.ONE * d.z / maxf(s.x, s.y)), at)
	var b := Basis(Vector3.BACK, PI * (0.25 if mirror else -0.25))
	if mirror:
		b = b * Basis(Vector3.UP, PI)
	b = b.scaled(Vector3.ONE * d.y / maxf(s.x, s.y))
	return Transform3D(b, at - (b * body.haft if body.lay else Vector3.ZERO))

# вещи на земле — под новые настройки (иконки выключили, появилась своя модель или картинка)
func _items_relook() -> void:
	for pk: Dictionary in pickups:
		if not is_instance_valid(pk["node"]) or not is_instance_valid(pk.get("spr")):
			continue
		match String(pk["kind"]):
			"item": _item_look(pk["spr"], _item_tex(pk["item"]), _item_icon(pk["item"]))
			"relic": _item_look(pk["spr"], _relic_tex(String(pk["id"])), _relic_icon(String(pk["id"])))
			"ammo": _item_look(pk["spr"], _tex("arrows"), _item_icon({"slot": "ammo", "icon": "arrows"}))
	for it: Dictionary in interacts:
		if it.has("relic") and is_instance_valid(it.get("spr")):
			_item_look(it["spr"], _relic_tex(String(it["relic"])), _relic_icon(String(it["relic"])))

# правка config/icons.tres или моделей на ходу (зовёт _hot_live из 07f_surface.gd)
func _icons_hot(conf: bool) -> void:
	if conf:
		IconVox.redraw()
	elif not IconVox.watch():
		return
	_icons_reset()
	_items_relook()
	call("_worn_hot")   # та же модель надета на героя
	if inv_root.visible:
		call("_refresh_inv")
