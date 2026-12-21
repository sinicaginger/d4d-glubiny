extends "res://scripts/dungeon/05_items.gd"
# ГЛУБИНЫ · подземелье · инвентарь как в Minecraft, торговец
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── ИНВЕНТАРЬ (как в Minecraft) ─────────────────────────

func _stackable(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	var sa: String = a["slot"]
	if sa != String(b["slot"]):
		return false
	if sa == "heal" or sa == "ammo" or sa == "bomb" or sa == "rope":
		return true
	if sa == "potion":
		return int(a["pc"]) == int(b["pc"])
	if sa == "mat":
		return String(a.get("id", "")) == String(b.get("id", ""))
	return false

func _stack_max(it: Dictionary) -> int:
	if String(it.get("slot", "")) == "mat":
		var md: Variant = (call("_materials") as Dictionary).get(String(it.get("id", ""))) if has_method("_materials") else null
		return int(md.stack) if md != null else 20
	return 99 if String(it.get("slot", "")) == "ammo" else 9

func _add_to_inv(it: Dictionary) -> bool:
	for i in INV_SIZE:
		if _stackable(inv[i], it) and int(inv[i]["count"]) + int(it["count"]) <= _stack_max(it):
			inv[i]["count"] = int(inv[i]["count"]) + int(it["count"])
			return true
	var slot: String = it["slot"]
	var order: Array[int] = []
	if slot == "weapon" or slot == "heal" or slot == "potion":
		for i in INV_SIZE:
			order.append(i)
	else:
		for i in range(HOTBAR, INV_SIZE):
			order.append(i)
		for i in HOTBAR:
			order.append(i)
	for i: int in order:
		if inv[i].is_empty():
			inv[i] = it
			return true
	return false

func _get_slot(kind: String, key: Variant) -> Dictionary:
	match kind:
		"inv": return inv[int(key)]
		"eq": return equip.get(String(key), {})
		"shop":
			var k := int(key)
			return shop_offers[k] if k < shop_offers.size() else {}
	return {}

func _set_slot(kind: String, key: Variant, it: Dictionary) -> void:
	if kind == "inv":
		inv[int(key)] = it
	elif kind == "eq":
		if it.is_empty():
			equip.erase(String(key))
		else:
			equip[String(key)] = it

func _accepts(kind: String, key: Variant, it: Dictionary) -> bool:
	if kind == "inv":
		return true
	if kind == "eq":
		return String(it["slot"]) == String(key)
	return false

func _open_inv(shop: bool) -> void:
	_set_scr("shop" if shop else "inv")
	blocking = false
	held = {}
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	detail_label.text = "Наведи на предмет, чтобы увидеть характеристики."
	_refresh_inv()

func _close_inv() -> void:
	if not held.is_empty():
		if not _add_to_inv(held) and not held.has("keep"):
			_drop_item(player.global_position + _look_flat(), held, true)
		held = {}
	_recalc()
	_set_scr("play")

func _fill_slot(w: Dictionary, it: Dictionary, sel := false) -> void:
	var ic: TextureRect = w["ic"]
	var lb: Label = w["lb"]
	ic.texture = _item_tex(it)
	lb.text = str(int(it["count"])) if (not it.is_empty() and it.has("count") and int(it["count"]) > 1) else ""
	var p: Panel = w["p"]
	var st := _slot_style(sel)
	if not it.is_empty() and int(it.get("rarity", 0)) >= 1 and not sel:
		st.border_color = (RARITY_COLORS[int(it["rarity"])] as Color).darkened(0.25)
	p.add_theme_stylebox_override("panel", st)

func _refresh_inv() -> void:
	var win: Panel = inv_root.get_node("win")
	var vp := get_viewport().get_visible_rect().size
	win.position = ((vp - win.size) * 0.5).floor()
	var shop := scr == "shop"
	inv_title.text = ("Торговец  ·  золото: %d" % int(sv["gold"])) if shop else "Персонаж и инвентарь  ·  золото: %d" % int(sv["gold"])
	for s: String in EQ_SLOTS:
		var w: Dictionary = slot_w["eq:" + s]
		var it: Dictionary = equip.get(s, {})
		_fill_slot(w, it)
		(w["hint"] as Label).text = "" if not it.is_empty() else SLOT_NAMES[s]
	for i in INV_SIZE:
		_fill_slot(slot_w["inv:%d" % i], inv[i], i == hot_sel)
	stats_label.visible = not shop
	shop_panel.visible = shop
	if shop:
		for i in shop_slots.size():
			var o: Dictionary = shop_offers[i] if i < shop_offers.size() else {}
			_fill_slot(shop_slots[i], o)
			(shop_slots[i]["price"] as Label).text = ("%d з." % int(o["value"])) if not o.is_empty() else ""
	var w := _weapon()
	stats_label.text = "%s\nУровень %d  (опыт %d/%d)\nЗдоровье %d/%d · Мана %d/%d\nБроня %.1f (−%d%% урона)\nОружие: %s\nУрон %.1f  (+%d%%)\nКрит %d%% · Скорость %+d%%\nВампиризм %d%%\nЭтаж %d/%d · Убито %d" % [
		biome["name"], level, xp, _xp_need(), int(player_hp), int(max_hp), int(mana), int(max_mana),
		armor, int(100.0 - 1000.0 / (10.0 + armor)), _iname(w), float(w["dmg"]), int(dmg_bonus * 100.0),
		int(round(crit * 100.0)), int(round(speed_bonus * 100.0)), int(round(lifesteal * 100.0)), run_floor, last_floor, kills]
	if surface:   # в открытом мире нет этажей и биома подземелья
		var sl := stats_label.text.split("\n")
		sl[0] = "Надмир"
		sl[sl.size() - 1] = "Убито %d" % kills
		stats_label.text = "\n".join(sl)
	for c in relic_box.get_children():
		c.queue_free()
	for id: String in relics:
		var tr := TextureRect.new()
		tr.texture = _relic_tex(id)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.custom_minimum_size = Vector2(30, 30)
		tr.tooltip_text = "%s — %s" % [RELICS[id][0], RELICS[id][1]]
		tr.mouse_entered.connect(func() -> void: detail_label.text = "Реликвия: %s — %s" % [RELICS[id][0], RELICS[id][1]])
		relic_box.add_child(tr)
	if shop:
		inv_hint.text = "Клик по товару — купить. ПКМ по своей вещи — продать за полцены. Tab/Esc — закрыть."
	else:
		inv_hint.text = "ЛКМ — взять/положить/поменять (как в Minecraft). Shift+ЛКМ — быстро переложить. ПКМ — надеть/снять или выпить. Вынести предмет за окно — выбросить. Tab/Esc — закрыть."
	held_icon.texture = _item_tex(held)
	held_icon.visible = not held.is_empty()

func _slot_hover(kind: String, key: Variant) -> void:
	var it := _get_slot(kind, key)
	if it.is_empty():
		detail_label.text = SLOT_NAMES.get(String(key), "Пустая ячейка") if kind == "eq" else "Пустая ячейка"
		return
	var t := _item_desc(it)
	if kind == "shop" and String(it.get("slot", "")) == "relic":
		t = "Реликвия: %s — %s\nЦена %d зол." % [RELICS[it["id"]][0], RELICS[it["id"]][1], int(it["value"])]
	if kind != "eq" and EQ_SLOTS.has(String(it.get("slot", ""))):
		var cur: Dictionary = equip.get(String(it["slot"]), {})
		if not cur.is_empty():
			t += "\nСейчас надето: " + _item_desc(cur).replace("\n", " · ")
	detail_label.text = t

func _slot_input(ev: InputEvent, kind: String, key: Variant) -> void:
	if not (ev is InputEventMouseButton) or not (ev as InputEventMouseButton).pressed:
		return
	var mb := ev as InputEventMouseButton
	if kind == "shop":
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_buy(int(key))
		_refresh_inv()
		return
	var cur := _get_slot(kind, key)
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if held.is_empty():
			if cur.is_empty():
				return
			if mb.shift_pressed:
				_quick_move(kind, key, cur)
			else:
				held = cur
				_set_slot(kind, key, {})
		else:
			if not _accepts(kind, key, held):
				detail_label.text = "Сюда это не надеть."
				return
			if cur.is_empty():
				_set_slot(kind, key, held)
				held = {}
			elif _stackable(cur, held) and int(cur["count"]) + int(held["count"]) <= _stack_max(cur):
				cur["count"] = int(cur["count"]) + int(held["count"])
				held = {}
			else:
				_set_slot(kind, key, held)
				held = cur
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		if cur.is_empty():
			return
		var slot: String = cur["slot"]
		if scr == "shop" and kind == "inv" and cur.has("keep"):
			detail_label.text = "Это не продаётся"
		elif scr == "shop" and kind == "inv":
			var price := int(cur["value"]) / 2
			sv["gold"] = int(sv["gold"]) + price
			if cur.has("count") and int(cur["count"]) > 1:
				cur["count"] = int(cur["count"]) - 1
			else:
				_set_slot(kind, key, {})
			detail_label.text = "Продано за %d зол." % price
		elif slot == "heal" or slot == "potion":
			_drink(cur)
		elif kind == "eq":
			if _add_to_inv(cur):
				equip.erase(String(key))
		else:
			_quick_move(kind, key, cur)
	_recalc()
	_refresh_inv()

func _quick_move(kind: String, key: Variant, cur: Dictionary) -> void:
	var slot: String = cur["slot"]
	if kind == "eq":
		if _add_to_inv(cur):
			equip.erase(String(key))
		return
	if EQ_SLOTS.has(slot):
		var old: Dictionary = equip.get(slot, {})
		equip[slot] = cur
		inv[int(key)] = old
		return
	var i := int(key)
	var rng: Array = range(HOTBAR, INV_SIZE) if i < HOTBAR else range(HOTBAR)
	for j: int in rng:
		if inv[j].is_empty():
			inv[j] = cur
			inv[i] = {}
			return

func _inv_bg_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		held_icon.position = (ev as InputEventMouseMotion).position - Vector2(22, 22)
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and not held.is_empty():
		var win: Panel = inv_root.get_node("win")
		if not Rect2(win.position, win.size).has_point((ev as InputEventMouseButton).position):
			if held.has("keep"):
				detail_label.text = "%s остаётся с тобой" % _iname(held)
				return
			_drop_item(player.global_position + _look_flat() * 1.2, held, true)
			detail_label.text = "Выброшено: %s" % _iname(held)
			held = {}
			_refresh_inv()

func _buy(i: int) -> void:
	if i >= shop_offers.size():
		return
	var o: Dictionary = shop_offers[i]
	var price: int = o["value"]
	if int(sv["gold"]) < price:
		detail_label.text = "Не хватает золота (нужно %d)." % price
		return
	if String(o["slot"]) == "relic":
		sv["gold"] = int(sv["gold"]) - price
		_apply_relic(String(o["id"]))
		shop_offers.remove_at(i)
		detail_label.text = "Куплено: %s — %s" % [RELICS[o["id"]][0], RELICS[o["id"]][1]]
		Audio.play("buy")
		return
	var it := o.duplicate(true)
	if it.has("count"):
		it["count"] = 1
	if not _add_to_inv(it):
		detail_label.text = "Инвентарь полон."
		return
	sv["gold"] = int(sv["gold"]) - price
	if not o.has("count"):
		shop_offers.remove_at(i)
	detail_label.text = "Куплено: %s" % _iname(it)
	Audio.play("buy")
