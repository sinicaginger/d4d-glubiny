extends "res://scripts/dungeon/05_items.gd"
# ГЛУБИНЫ · подземелье · ИКОНКИ ВЕЩЕЙ для окон и хотбара: какая модель у какой вещи
# Цепочка файлов: 01_data → … → 05_items → 05b_icons → 06_inventory → … → dungeon.gd (каждый расширяет предыдущий).
#
# Рисует scripts/common/icon_vox.gd, настройки — config/icons.tres. В мире и в руках по-прежнему _item_tex (плоская картинка).
# Новой вещи ничего писать не надо: есть models/icons/<имя>.vox — берётся модель, нет — объёмной становится её картинка PNG.
# Имя: материал, еда — id; оружие, одежда, рецепт — имя файла в config; посылка — cargo_<имя файла без номера>; реликвия — relic_<id>.

# доспехи и украшения из кода (05_items.gd → _make_item) узнаём по названию: у найденных раньше другого признака нет
const ICON_WORDS := [["капюшон", "hood"], ["шапель", "kettle_hat"], ["шлем", "helmet"], ["стёганка", "padded"], ["кольчуга", "mail"], ["латы", "armor"],
	["скороходы", "swift_boots"], ["поножи", "greaves"], ["сапоги", "boots"], ["баклер", "buckler"], ["деревянный щит", "wood_shield"], ["башенный щит", "tower_shield"],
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
	var k := [it.get("slot"), it.get("name"), it.get("id"), it.get("icon"), it.get("tex"), it.get("ov"), it.get("n")].hash()
	if not _icon_memo.has(k):
		if _icon_memo.size() > 500:
			_icon_memo.clear()
		if String(it.get("slot", "")) == "relic":
			_icon_memo[k] = _relic_icon(String(it["id"]))
		else:
			var pic := _item_tex(it)
			# sprites/chest.png — это сундук, а не нагрудник: у доспеха такая картинка модель не заменяет
			var own := String(it.get("icon", "")) != "chest" and IconVox.redrawn(pic)
			_icon_memo[k] = IconVox.icon(_icon_names(it), it.get("ov", {}), pic, own)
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

# правка config/icons.tres или моделей на ходу (зовёт _hot_live из 07f_surface.gd)
func _icons_hot(conf: bool) -> void:
	if conf:
		IconVox.redraw()
	elif not IconVox.watch():
		return
	_icons_reset()
	if inv_root.visible:
		call("_refresh_inv")
