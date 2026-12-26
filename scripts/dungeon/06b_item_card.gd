extends "res://scripts/dungeon/06_inventory.gd"
# ГЛУБИНЫ · подземелье · ОКОШКО ВЕЩИ: навёл мышь на ячейку инвентаря или хотбара — рядом большая крутящаяся модель, название и описание
# Цепочка файлов: 01_data → … → 06_inventory → 06b_item_card → 07_map_gen → … → dungeon.gd (каждый расширяет предыдущий).
#
# Само окошко — scenes/ui/item_card.tscn (scripts/ui/item_card.gd), настройки — config/icons.tres, группа «Окошко при наведении».
# Ячейка сообщает о себе меткой "cell" = [вид, ключ] (04_init_art.gd), текст берётся из _item_desc: отдельно его писать не надо.

const CARD_UI := "res://scenes/ui/item_card.tscn"
const CARD_KINDS := {"mat": "Материал", "food": "Еда"}

var _card: PanelContainer
var _card_key := 0
var _card_re: RegEx

func _card_on() -> bool:
	return IconVox.def().card_on

# зовётся каждый кадр (dungeon.gd → _process)
func _card_tick() -> void:
	var c := _card_cell() if _card_on() and held.is_empty() and _win_drag_off.x < 0.0 else null
	var it := _card_item(c)
	if it.is_empty():
		if _card != null and _card.visible:
			_card.hide()
		return
	if _card == null:
		_card = (load(CARD_UI) as PackedScene).instantiate()
		held_icon.get_parent().add_child(_card)
	var worn: Dictionary = {}
	var cell: Array = c.get_meta("cell")
	if String(cell[0]) != "eq" and EQ_SLOTS.has(String(it.get("slot", ""))):
		worn = equip.get(String(it["slot"]), {})
	var tex := _item_icon(it)
	var key := [it, worn, tex.get_instance_id() if tex != null else 0, cell, identified.size(), _arrow_count() if String(it.get("type", "")) == "bow" else 0].hash()
	if key != _card_key or not _card.visible:
		_card_key = key
		var t := _card_text(it, String(cell[0]) == "shop")
		_card.call("show_item", tex, t[0], RARITY_COLORS[clampi(int(it.get("rarity", 0)), 0, RARITY_COLORS.size() - 1)], t[1], t[2],
			"Сейчас надето: " + _item_desc(worn).replace("\n", " · ") if not worn.is_empty() else "")
	var win := Rect2()
	for wn: String in ["eqwin", "win"]:
		var w := inv_root.get_node(wn) as Control
		if w.is_ancestor_of(c):
			win = w.get_global_rect()
	_card.call("place", c.get_global_rect(), win, inv_root.get_node("eqwin").is_ancestor_of(c), float(call("_menu_top")), get_viewport().get_visible_rect().size)

# ячейка под мышью
func _card_cell() -> Control:
	if inv_root.visible:
		var c := get_viewport().gui_get_hovered_control()
		return c if c != null and c.has_meta("cell") else null
	# в игре хотбар мышь не ловит: курсор на нём бывает только с камерой, где он виден (F4)
	if scr == "play" and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and hud_layer.visible:
		var at := overlay.get_global_mouse_position()
		for s: Dictionary in hot_slots:
			var p := s["p"] as Control
			if p.is_visible_in_tree() and p.get_global_rect().has_point(at):
				return p
	return null

func _card_item(c: Control) -> Dictionary:
	if c == null:
		return {}
	var cell: Array = c.get_meta("cell")
	return {"slot": "relic", "id": cell[1]} if String(cell[0]) == "relic" else _get_slot(String(cell[0]), cell[1])

## [название, вид, описание] из того же текста, что и везде
func _card_text(it: Dictionary, shop := false) -> Array[String]:
	var slot := String(it.get("slot", ""))
	if slot == "relic":
		var r: Array = RELICS[it["id"]]
		return [r[0], SLOT_NAMES["relic"], String(r[1]) + ("\nЦена %d зол." % int(it["value"]) if shop else "")]
	var kind := String(CARD_KINDS.get(slot, SLOT_NAMES.get(slot, "")))
	var d := _item_desc(it)
	var head := "%s  (" % it.get("name", "")
	if d.begins_with(head):   # оружие и одежда: первая строка — название, вид и редкость
		var rows: Array[String] = []   # в узком окошке каждое свойство — своей строкой
		for s: String in d.substr(d.find("\n") + 1).replace(" | ", "\n").split("\n"):
			rows.append(s.left(1).to_upper() + s.substr(1))
		return [_iname(it), "%s · %s" % [kind, RARITY_NAMES[int(it["rarity"])]], "\n".join(rows)]
	if _card_re == null:   # остальное: «Верёвка ×2 — подойди к краю…», «Каша ×1. Сытная…»
		_card_re = RegEx.create_from_string("^([^\\n]+?)( ×\\d+)?(?: — |\\. |\\.?\\n|$)")
	var m := _card_re.search(d)
	if m == null:
		return [_iname(it), kind, d]
	var text := d.substr(m.get_end()).strip_edges()
	return [m.get_string(1) + (m.get_string(2) if int(it.get("count", 1)) > 1 else ""), kind if kind != m.get_string(1) else "", text.left(1).to_upper() + text.substr(1)]
