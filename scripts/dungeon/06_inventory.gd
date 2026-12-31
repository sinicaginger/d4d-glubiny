extends "res://scripts/dungeon/05c_worn.gd"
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
	if sa == "mat" or sa == "food":
		return String(a.get("id", "")) == String(b.get("id", ""))
	return false

func _stack_max(it: Dictionary) -> int:
	if String(it.get("slot", "")) == "mat":
		var md: Variant = (call("_materials") as Dictionary).get(String(it.get("id", ""))) if has_method("_materials") else null
		return int(md.stack) if md != null else 20
	return 99 if String(it.get("slot", "")) == "ammo" else 9

# как подписать героя в окнах: класс, а без классов — имя
func _hero_title() -> String:
	if Game.classes_on():
		return String(CLASSES[cls]["name"])
	var nm := String(get("hero_name"))   # 12b_world.gd
	return nm if nm != "" else Game.hero_def(cls).title

func _add_to_inv(it: Dictionary) -> bool:
	for i in INV_SIZE:
		if _stackable(inv[i], it) and int(inv[i]["count"]) + int(it["count"]) <= _stack_max(it):
			inv[i]["count"] = int(inv[i]["count"]) + int(it["count"])
			return true
	var slot: String = it["slot"]
	var order: Array[int] = []
	if CFG.hotbar_first and slot != "weapon":
		# пустую руку вещь занимает последней в хотбаре: выбранная ячейка не меняется без спроса
		for i in HOTBAR:
			if i != hot_sel:
				order.append(i)
		# оружие брошено и ещё летит — его место не занимаем
		var thrown: Array = get("_flying") if get("_flying") is Array else []
		if not thrown.any(func(f: Dictionary) -> bool: return int(f.get("slot", -1)) == hot_sel):
			order.append(hot_sel)
		for i in INV_SIZE:
			if not order.has(i) and i >= HOTBAR:
				order.append(i)
		if not order.has(hot_sel):
			order.append(hot_sel)   # больше некуда
	elif slot == "weapon" or slot == "heal" or slot == "potion" or slot == "food":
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
	detail_label.text = "Наведи на вещь, чтобы рассмотреть её."
	_refresh_inv()

func _close_inv() -> void:
	_held_back()
	_set_scr("play")

# вещь «в руке» — обратно в рюкзак (нет места — на землю)
func _held_back() -> void:
	if not held.is_empty():
		if not _add_to_inv(held) and not held.has("keep"):
			_drop_item(player.global_position + _look_flat(), held, true)
		held = {}
	_recalc()

func _fill_slot(w: Dictionary, it: Dictionary, sel := false) -> void:
	var ic: TextureRect = w["ic"]
	var lb: Label = w["lb"]
	var tex := _item_icon(it)
	var cnt := str(int(it["count"])) if (not it.is_empty() and it.has("count") and int(it["count"]) > 1) else ""
	# хотбар зовёт это каждый кадр: та же вещь в той же ячейке — рамку заново не делаем
	var now := [tex, cnt, sel, int(it.get("rarity", 0))]
	if w.get("was") == now:
		return
	w["was"] = now
	IconVox.put(ic, tex)
	var pad := 2.0 if tex != null and tex.has_meta("vox_icon") else 5.0   # у иконки из кубиков поля уже внутри картинки
	ic.position = Vector2(pad, pad)
	ic.size = (w["p"] as Control).size - Vector2(pad, pad) * 2.0
	lb.text = cnt
	var p: Panel = w["p"]
	var st := _slot_style(sel)
	if not it.is_empty() and int(it.get("rarity", 0)) >= 1 and not sel:
		st.border_color = (RARITY_COLORS[int(it["rarity"])] as Color).darkened(0.25)
	p.add_theme_stylebox_override("panel", st)

# таблица в окне героя: [название, значение]
func _inv_rows() -> Array:
	var w := _weapon()
	var rows: Array = [
		["HP", "%d / %d" % [int(player_hp), int(max_hp)]],
		["MP", "%d / %d" % [int(mana), int(max_mana)]],
		["Оружие", _iname(w)],
		["Урон", "%.1f  (+%d%%)" % [float(w["dmg"]), int(dmg_bonus * 100.0)]],
		["Броня", "%.1f  (−%d%% урона от врагов %s)" % [armor, int(100.0 * armor / (_armor_k_at(_near_lvl()) + armor)), "твоего уровня" if _lv_on() else "здесь"]],
		["Крит", "%d%%" % int(round(crit * 100.0))],
		["Скорость", "%+d%%" % int(round(speed_bonus * 100.0))],
		["Вампиризм", "%d%%" % int(round(lifesteal * 100.0))]]
	if world_on and bool(call("_wdef").needs_enabled):
		# число вместо строки — полоска (сколько осталось, 0..1): _need_bar
		rows.append(["Бодрость", need_rest / 100.0])
		rows.append(["Тепло", need_warm / 100.0])
		rows.append(["Прохлада", need_cool / 100.0])
	if not surface:
		rows.append(["Место", "%s · этаж %d/%d" % [String(biome["name"]), run_floor, last_floor]])
	rows.append(["Убито", str(kills)])
	return rows

# бодрость, тепло и прохлада в окне героя — полосками; цвета те же, что у строк слева внизу (_needs_tick)
const NEED_COL := {"Бодрость": Color(1.0, 0.85, 0.55), "Тепло": Color(1.0, 0.6, 0.35), "Прохлада": Color(0.55, 0.85, 0.95)}
const NEED_LOW := Color(1.0, 0.35, 0.28)   # меньше четверти

func _need_bar(what: String, frac: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	b.custom_minimum_size = Vector2(240, 9)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.14)
	back.set_corner_radius_all(4)
	b.add_theme_stylebox_override("background", back)
	var fill := StyleBoxFlat.new()
	fill.set_corner_radius_all(4)
	b.add_theme_stylebox_override("fill", fill)
	stats_grid.add_child(b)
	_need_bar_set(b, what, frac)
	return b

func _need_bar_set(b: ProgressBar, what: String, frac: float) -> void:
	b.value = frac
	(b.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = NEED_LOW if frac < 0.25 else NEED_COL[what]

var _inv_live_t := 0.0
# игра под инвентарём идёт: здоровье, мана, тепло и бодрость в окне героя меняются на глазах
func _inv_live_tick(delta: float) -> void:
	_inv_live_t -= delta
	if _inv_live_t > 0.0:
		return
	_inv_live_t = 0.2
	var rows := _inv_rows()
	var ls := stats_grid.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
	if ls.size() != rows.size() * 2 or range(rows.size()).any(func(i: int) -> bool: return (ls[i * 2] as Label).text != String(rows[i][0])):
		if held.is_empty() and _win_drag_off.x < 0.0:
			_refresh_inv()   # появилась или ушла строка
		return
	for i in rows.size():
		if rows[i][1] is float:
			_need_bar_set(ls[i * 2 + 1] as ProgressBar, String(rows[i][0]), float(rows[i][1]))
			continue
		var v := ls[i * 2 + 1] as Label
		var low := String(rows[i][0]) == "HP" and player_hp < max_hp * 0.3
		v.text = String(rows[i][1])
		v.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45) if low else Color(0.95, 0.95, 0.95))

# полоски здоровья остаются на виду: окно, что на них заходит, встаёт правее или ниже
func _win_off_bars(pos: Vector2, sz: Vector2, vp: Vector2) -> Vector2:
	var bars := hud_ui.get_node_or_null("%Bars") as Control if hud_ui != null else null
	if bars == null or not CFG.inv_live or scr != "inv":
		return pos
	var r := Rect2(bars.position + Vector2(0, maxf(0.0, float(call("_menu_top")) - 10.0)), bars.size)
	if not r.intersects(Rect2(pos, sz)):
		return pos
	if r.end.x + 8.0 - pos.x <= r.end.y + 8.0 - pos.y or r.end.y + 8.0 + sz.y > vp.y:
		return Vector2(minf(r.end.x + 8.0, vp.x - sz.x), pos.y)
	return Vector2(pos.x, r.end.y + 8.0)

func _refresh_inv() -> void:
	var shop := scr == "shop"
	(inv_root.get_node("eqwin") as Control).size.y = (500.0 if shop else 480.0) if surface else 570.0   # на поверхности нет реликвий забега
	# под ячейками рюкзака: описание вещи, а если оно в своём окошке (06b_item_card.gd) — только короткие сообщения
	var bag := inv_root.get_node("win") as Control
	bag.size.y = detail_label.position.y + (116.0 if bool(call("_card_on")) else 190.0)
	detail_label.size = Vector2(336, bag.size.y - detail_label.position.y - 64.0)
	inv_hint.position.y = bag.size.y - 60.0
	_place_windows()
	var hn := String(get("hero_name")) if get("hero_name") != null else ""
	eq_title.text = "Торговец" if shop else (hn if hn != "" else "Персонаж")
	eq_gold.text = "золото: %d" % int(sv["gold"])
	var qb := inv_root.get_node_or_null("eqwin/QuestsBtn") as Button
	if qb != null:
		qb.visible = world_on and surface and not shop and bool(call("_quests_on")) and not bool(call("_menu_has", "quests"))   # есть вкладка — кнопка не нужна
		var ready := quests.filter(func(q: Dictionary) -> bool: return bool(q.get("done", false))).size()
		qb.text = "Задания  (J)" + ("  · %d" % quests.size() if quests.size() > 0 else "") + ("  ✔%d" % ready if ready > 0 else "")
	for s: String in EQ_SLOTS:
		var w: Dictionary = slot_w["eq:" + s]
		var it: Dictionary = equip.get(s, {})
		_fill_slot(w, it)
		(w["hint"] as Label).text = ""
	for i in INV_SIZE:
		_fill_slot(slot_w["inv:%d" % i], inv[i], i == hot_sel)
	stats_grid.visible = not shop
	shop_panel.visible = shop
	if shop:
		for i in shop_slots.size():
			var o: Dictionary = shop_offers[i] if i < shop_offers.size() else {}
			_fill_slot(shop_slots[i], o)
			(shop_slots[i]["price"] as Label).text = ("%d з." % int(o["value"])) if not o.is_empty() else ""
	var w := _weapon()
	lvl_label.text = "%s\nУровень %d\nОпыт %d / %d" % [_hero_title(), level, xp, _xp_need()] if _lv_on() else _hero_title()
	var rows := _inv_rows()
	for c in stats_grid.get_children():
		c.queue_free()
	for r: Array in rows:
		var k := _mk_label(Vector2.ZERO, 14, stats_grid, Color(1, 1, 1, 0.6), false)
		k.text = String(r[0])
		if r[1] is float:
			_need_bar(String(r[0]), float(r[1]))
			continue
		var v := _mk_label(Vector2.ZERO, 14, stats_grid, Color(0.95, 0.95, 0.95), false)
		v.text = String(r[1])
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.custom_minimum_size = Vector2(240, 0)
	if surface and not shop:   # окно не короче таблицы
		var line := _mk_label(Vector2.ZERO, 14, stats_grid, Color.WHITE, false)
		(inv_root.get_node("eqwin") as Control).size.y = maxf(480.0, stats_grid.position.y + (line.get_combined_minimum_size().y + 2.0) * float(rows.size()) + 14.0)
		line.free()
		_place_windows()
	# реликвии забега — только в пещерах (в открытом мире их нет)
	relic_lbl.visible = not surface and not shop
	relic_box.visible = not surface and not shop
	stats_label.text = ""
	for c in relic_box.get_children():
		c.queue_free()
	for id: String in relics:
		var tr := TextureRect.new()
		IconVox.put(tr, _relic_icon(id))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.custom_minimum_size = Vector2(30, 30)
		tr.set_meta("cell", ["relic", id])
		if not bool(call("_card_on")):
			tr.tooltip_text = "%s — %s" % [RELICS[id][0], RELICS[id][1]]
		tr.mouse_entered.connect(func() -> void: detail_label.text = "" if bool(call("_card_on")) else "Реликвия: %s — %s" % [RELICS[id][0], RELICS[id][1]])
		relic_box.add_child(tr)
	if shop:
		inv_hint.text = "Клик по товару — купить. ПКМ по своей вещи — продать за полцены. Tab/Esc — закрыть."
	else:
		inv_hint.text = "ЛКМ — взять/положить · Shift+ЛКМ — переложить · ПКМ — надеть/выпить · за окно — выбросить · окна тянутся за заголовок · Tab — закрыть"
	IconVox.put(held_icon, _item_icon(held))
	held_icon.visible = not held.is_empty()

func _slot_hover(kind: String, key: Variant) -> void:
	if bool(call("_card_on")):   # название и описание — в окошке вещи (06b_item_card.gd), здесь только «Продано», «Выброшено»…
		detail_label.text = ""
		return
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
		elif slot == "heal" or slot == "potion" or slot == "food":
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
		var mm := ev as InputEventMouseMotion
		held_icon.position = mm.position - Vector2(22, 22)
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and not held.is_empty():
		var mp := (ev as InputEventMouseButton).position
		var on_win := false
		for wn: String in ["win", "eqwin", "hotbar"]:
			var wp := inv_root.get_node(wn) as Control
			if Rect2(wp.position, wp.size).has_point(mp):
				on_win = true
		if not on_win:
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


# окна по местам: сохранённые (сдвинула мышью) или рядом по центру экрана
func _place_windows() -> void:
	var vp := get_viewport().get_visible_rect().size
	var eqw := inv_root.get_node("eqwin") as Control
	var win := inv_root.get_node("win") as Control
	var gap := 16.0
	var total := eqw.size.x + gap + win.size.x
	var x0 := floorf((vp.x - total) * 0.5)
	var y0 := floorf((vp.y - maxf(eqw.size.y, win.size.y)) * 0.5)
	var saved: Dictionary = sv.get("ui_win", {}) if sv.get("ui_win") is Dictionary else {}
	var hb := inv_root.get_node("hotbar") as Control
	hb.size = Vector2(54.0 * HOTBAR - 4.0, 50.0)
	hb.position = Vector2(floorf(vp.x * 0.5 - 54.0 * HOTBAR * 0.5), vp.y - 50.0 - 18.0)   # как хотбар в игре (_layout_hud)
	y0 = minf(y0, hb.position.y - 12.0 - maxf(eqw.size.y, win.size.y))
	var top := float(call("_menu_top"))   # сверху — вкладки меню
	y0 = maxf(y0, maxf(8.0, top))
	x0 = maxf(x0, minf(_win_off_bars(Vector2(x0, y0), eqw.size, vp).x, vp.x - total))
	for p: Array in [[eqw, Vector2(x0, y0)], [win, Vector2(x0 + eqw.size.x + gap, y0)]]:
		var c: Control = p[0]
		var pos: Vector2 = saved.get(String(c.name), p[1])
		c.position = _win_off_bars(pos.clamp(Vector2(0, top), (vp - c.size).max(Vector2(0, top))), c.size, vp)

# окно тянется за заголовок (верхние 40 px)
func _win_drag(ev: InputEvent, w: Control) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed and mb.position.y < 40.0 and held.is_empty():
			_win_drag_off = mb.position
			w.move_to_front()
		elif not mb.pressed and _win_drag_off.x >= 0.0:
			_win_drag_off = Vector2(-1, -1)
			w.position = _win_off_bars(w.position, w.size, get_viewport().get_visible_rect().size)
			if not (sv.get("ui_win") is Dictionary):
				sv["ui_win"] = {}
			(sv["ui_win"] as Dictionary)[String(w.name)] = w.position
	elif ev is InputEventMouseMotion and _win_drag_off.x >= 0.0:
		var vp := get_viewport().get_visible_rect().size
		var top := float(call("_menu_top"))
		w.position = (w.position + (ev as InputEventMouseMotion).position - _win_drag_off).clamp(Vector2(0, top), (vp - w.size).max(Vector2(0, top)))

# k брони против врага уровня lv (как в 10_enemies: урон × k / (k + броня))
func _armor_k_at(lv: int) -> float:
	return CFG.armor_k * (1.0 + CFG.armor_k_per_level * float(maxi(0, lv - 1)))
