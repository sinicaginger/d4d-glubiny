extends "res://scripts/dungeon/13e1_notes.gd"
# ГЛУБИНЫ · подземелье · ЧТО ДАЛЬШЕ: следующий шаг подсказывают сами вещи, а не слова
# Цепочка файлов: 01_data → … → 13e_guide → 13e2_next_step → 13e3_goal → 13f_strike_fx → dungeon.gd (каждый расширяет предыдущий).
#
# Дело всегда одно — то же, о котором думает герой (_gd_goal, config/guide_steps). Отсюда:
#   поднял вещь впервые — плашка картинками: вот что из неё выходит;  хватает на дело — плашка с ним, по Tab сразу он, если включено tab_opens (config/news.tres);
#   в «Крафте» сверху то, что нужно сейчас, а рецептов из незнакомых вещей ещё нет;  на краю мини-карты — картинка того, чего не хватает.
# Галочки — config/guide.tres → «Что дальше».

var nx_held: Variant = {}      # материалы, которые герой уже держал в руках: id → true. null — старый герой, ему знакомо всё
var _nx_told := {}             # о каких рецептах плашка «можно сделать» уже была (пока на них хватает)
var _nx_t := 0.0
var _nx_at := Vector3.INF      # куда идти за тем, чего не хватает; INF — некуда или незачем
var _nx_pic: Texture2D = null
var _nx_for := ""              # чего не хватает: материал или имя файла дела
var _nx_junk := Vector3.INF    # ближайший старый хлам, пока вышке не хватает деталей
var _nx_home := false          # плашка позвала на вкладку «Дом»

# ───── ЧТО ГЕРОЙ УЖЕ ДЕРЖАЛ ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	if nx_held is Dictionary:
		h["held"] = (nx_held as Dictionary).keys()

func _prog_load(h: Dictionary) -> void:
	super(h)
	nx_held = null if h.has("inv") and not h.has("held") else {}
	for id: String in h.get("held", []):
		nx_held[id] = true

func _nx_knows(r: RecipeDef) -> bool:
	return not nx_held is Dictionary or r.need_1 == "" or (nx_held as Dictionary).has(r.need_1)

func _nx_list(where := 1) -> Array:
	return _recipes(where).filter(func(r: RecipeDef) -> bool: return _recipe_on(r) and _recipe_open(r))

# новое в сумке: что из этого выходит
func _nx_look_bag(d: GuideDef) -> void:
	if not nx_held is Dictionary:
		return
	for it: Dictionary in inv:
		var id := String(it.get("id", ""))
		if String(it.get("slot", "")) != "mat" or (nx_held as Dictionary).has(id):
			continue
		var made: Array = _nx_list().filter(func(r: RecipeDef) -> bool: return r.need_1 == id)
		nx_held[id] = true
		if made.is_empty() or not _hints() or not d.next_cards or d.next_goal:
			continue
		var way: Array = _gd_steps.filter(func(s: GuideStepDef) -> bool: return s.enabled and s.kind == 0).map(func(s: GuideStepDef) -> String: return s.recipe)
		var k := func(r: RecipeDef) -> float:   # сперва то, что пригодится по дороге, и чего ещё нет
			var at := way.find(_recipe_id(r))
			return (float(at) if at >= 0 else 50.0) + _nx_rank(r) + (100.0 if _gd_made(_recipe_id(r)) or r.gives == 7 and at == 0 and _gd_weapon() else 0.0)
		made.sort_custom(func(a: RecipeDef, b: RecipeDef) -> bool: return k.call(a) < k.call(b))
		_news_pics("craft", [_item_icon(it)] + made.slice(0, 4).map(_recipe_icon), "", "", 1)

# ───── ОДНО ДЕЛО ─────

func _nx_recipe() -> RecipeDef:
	return _recipe(_gd_goal.recipe) if _gd_goal != null and _gd_goal.kind == 0 else null

func _nx_bed() -> HomePartDef:   # дом стоит, а спать в нём не на чем
	if _gd_home() and not _hw_bed():
		for p: HomePartDef in _dom_parts():
			if p.kind == 2:
				return p
	return null

func _nx_part() -> HomePartDef:   # сначала пол, потом крыша
	if _nx_bed() != null:
		return _nx_bed()
	var floored := _dom_saved().any(func(h: Dictionary) -> bool: return not (h.get("tiles", []) as Array).is_empty())
	var ps := _dom_parts()
	for k: int in ([10] if floored else [6, 0]):
		for p: HomePartDef in ps:
			if p.kind == k:
				return p
	return null

func _nx_lacks(needs: Dictionary) -> String:
	for id: String in needs:
		if _mat_count(id) < int(needs[id]):
			return id
	return ""

func _nx_ready(d: GuideDef) -> void:
	if not _hints() or not d.next_cards or d.next_goal or _gd_goal == null:
		return
	var key := _gd_goal.resource_path
	var r := _nx_recipe()
	if _nx_told.has(key):
		if r != null and not _recipe_can(r):   # потерял собранное: соберёт снова — скажем снова
			_nx_told.erase(key)
		return
	if r != null and _recipe_can(r):
		_nx_told[key] = true
		_news_pics("craft", [_recipe_icon(r)], r.title, _recipe_id(r), 1)
	elif _gd_goal.kind == 2:
		var p := _nx_part()
		if p != null and _dom_can(p):
			_nx_told[key] = true
			_nx_home = true
			_news_pics("craft", [_wheel_icon("home_%d" % p.kind)], p.title)

# ───── ГДЕ ЭТО ВЗЯТЬ ─────

func _nx_find(d: GuideDef) -> void:
	var was := _nx_for
	var old := _nx_at
	_nx_for = ""
	_nx_at = Vector3.INF
	if not d.next_map or _gd_goal == null or not surface or _dread_tonight() and _night_dread() > 0.2:
		return
	var r := _nx_recipe()
	var lack := _nx_lacks(_recipe_needs(r)) if r != null else ""
	var up := _up_best(_gd_goal.tier) if _gd_goal.kind == 7 else {}
	if not up.is_empty():
		lack = _nx_lacks(_up_needs(up))
	if _gd_goal.kind == 2 and _nx_part() != null:
		lack = _nx_lacks(_dom_needs(_nx_part()))
	var spots: Array[Vector3] = []
	if lack != "":
		_nx_for = lack
		spots = _nx_spots(lack)
		if spots.is_empty() and _gd_goal.land != "" and _surf_biome_at(_cell_of(player.global_position)).id != _gd_goal.land:   # ничего такого поблизости: оно в той земле
			spots.append(_cc(_gd_land(_gd_goal.land)))
	elif r != null and _hw_forge(r):   # всё собрано, осталось дойти до дома
		_nx_for = "do_home"
		for b: Dictionary in _dom_all:
			var c: Vector2 = (b["box"] as Rect2).get_center()
			spots.append(_dom_o(b) + Vector3(c.x, 0.0, c.y))
	elif not up.is_empty():
		if not _up_place_ok():   # руда есть, осталось дойти до огня
			_nx_for = "campfire"
			for it: Dictionary in interacts:
				if String(it["kind"]) == "campfire":
					spots.append(it["pos"])
	elif _gd_goal.kind == 6 and not tent_at.is_empty():
		_nx_for = _gd_goal.icon
		spots.append(_tent_pos())
	elif _gd_goal.kind == 1:
		_nx_for = _gd_goal.icon
		for c: Dictionary in cr_wild:
			if _cr_alive(c) and not _cr_friend((c["def"] as CreatureDef).id):
				spots.append((c["node"] as Node3D).global_position)
	elif _gd_goal.kind == 3 and not _gd_lair().is_empty():
		_nx_for = _gd_goal.icon
		spots.append(_cc(_gd_lair()["lair"]["cell"]))
	elif _gd_goal.kind == 5:
		_nx_for = _gd_goal.icon
		spots.append(_cc(_gd_land(_gd_goal.land)))
	var pp := player.global_position
	var bd := INF
	for p: Vector3 in spots:
		var far := Vector2(p.x - pp.x, p.z - pp.z).length()
		if was == _nx_for and old.is_finite() and Vector2(p.x - old.x, p.z - old.z).length() < 8.0:
			far *= 0.6    # уже идём туда: не дёргаться к другому, что чуть ближе
		if far < bd:
			bd = far
			_nx_at = p
	if was != _nx_for or _nx_pic == null:
		_nx_pic = _item_icon(_mat_item(lack)) if lack != "" else _wheel_icon(_nx_for)

# все места, где есть такой материал и его уже можно взять
func _nx_spots(id: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var md: MaterialDef = _materials().get(id)
	if md == null:
		return out
	for pk: Dictionary in pickups:   # лежит на земле
		if String(pk["kind"]) == "item" and String((pk["item"] as Dictionary).get("id", "")) == id and is_instance_valid(pk["node"]):
			out.append((pk["node"] as Node3D).global_position)
	for it: Dictionary in interacts:
		if String(it["kind"]) == "plant" and String(it.get("mat", "")) == id and not bool(it.get("used", false)):
			out.append(it["pos"])
	if id == "wood" and inv.any(func(it: Dictionary) -> bool: return _axe_power(it) > 0.0):
		for l: Dictionary in get("logs"):
			if int(l["left"]) > 0:
				out.append(l["o"])
	for v: Dictionary in get("veins"):
		var k: VeinDef = v["def"]
		if k.material == id and int(v["left"]) > 0 and inv.any(func(it: Dictionary) -> bool: return _mng_power(it) >= _mng_need(k.need)):
			out.append(v["o"])
	if id == "copper" and _el_wire():
		for s: Dictionary in scraps:
			if not (_scr_sv()["out"] as Dictionary).has(s["key"]):   # ещё не разбит
				out.append(s["o"])
	if not md.drop_from.is_empty() and (out.is_empty() or md.drop_chance >= 0.3):   # редко падает, а жила есть — зовём к жиле
		for e: Dictionary in enemies:
			if md.drop_from.has(String(e.get("kind", ""))) and float(e["hp"]) > 0.0 and is_instance_valid(e["node"]) and not e.has("hid"):
				out.append((e["node"] as Node3D).global_position)
		for q: Vector2i in _packs:
			for rec: Dictionary in _packs[q]:
				if not rec.has("on") and not rec.has("quiet") and (rec["m"] as Array).any(func(m: Array) -> bool: return md.drop_from.has(String(m[1]))):
					out.append(rec["at"])
	return out

# ближайший целый хлам, в котором бывают детали
func _nx_junk_find(d: GuideDef) -> void:
	var old := _nx_junk
	_nx_junk = Vector3.INF
	if not d.next_parts or not surface or not night_roots.any(_dt_short):
		return
	var pp := player.global_position
	var bd := INF
	for s: Dictionary in scraps:
		if (s["kind"] as ScrapKindDef).part <= 0.0 or float(s["left"]) <= 0.01:
			continue
		var o: Vector3 = s["o"]
		var far := Vector2(o.x - pp.x, o.z - pp.z).length() * (0.6 if o.is_equal_approx(old) else 1.0)   # уже идём туда: не дёргаться к другому
		if far < bd:
			bd = far
			_nx_junk = o

# ───── КАЖДЫЙ КАДР ─────

func _guide_tick(delta: float) -> void:
	super(delta)
	var d := _guided()
	if not d.enabled or not world_on or player == null or Game.menu_bg or try_biome != null:
		_nx_at = Vector3.INF
		_nx_junk = Vector3.INF
		return
	if scr != "play":
		return
	_nx_t -= delta
	if _nx_t > 0.0:
		return
	_nx_t = 0.7
	_nx_look_bag(d)
	_nx_ready(d)
	_nx_find(d)
	_nx_junk_find(d)

# картинка на мини-карте: далеко — у самого края, в ту сторону и идти
func _delivery_map(origin: Vector2, px: float, clip: Rect2) -> void:
	super(origin, px, clip)
	if not surface or not _hints():
		return
	if _nx_junk.is_finite():
		var at := _nx_badge(_nx_junk, _item_icon(_mat_item(DT_PART)), origin, px, clip)
		if big_map and at.is_finite():
			_map_spot_goal(at, "Старый хлам, в нём бывают детали")
	if _nx_at.is_finite() and _nx_pic != null and _guided().next_map:
		_nx_badge(_nx_at, _nx_pic, origin, px, clip)

# где нарисован; INF — за краем большой карты
func _nx_badge(to: Vector3, pic: Texture2D, origin: Vector2, px: float, clip: Rect2) -> Vector2:
	var p := origin + Vector2(to.x, to.z) / CELL * px
	var s := _guided().next_size
	if not big_map:
		var c := clip.get_center()
		p = c + (p - c).limit_length(clip.size.x * 0.5 - s * 0.35)
	elif not clip.has_point(p):
		return Vector2.INF
	overlay.draw_circle(p, s * 0.62, Color(0.99, 0.95, 0.84, 0.95))
	overlay.draw_arc(p, s * 0.62, 0.0, TAU, 40, Color(0.36, 0.25, 0.12, 0.9), 1.8, true)
	overlay.draw_texture_rect(pic, Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false)
	return p

# ───── ОКНО «КРАФТ» ─────

# меньше — выше: сначала само дело, потом то, на что уже хватает, потом то, чего не хватает чуть-чуть; уже сделанное ниже нового
func _nx_rank(r: RecipeDef) -> float:
	var goal := _nx_recipe()
	if goal != null and is_same(goal, r):
		return -1.0
	if r.gives == HRT_GIVES and _mat_count(HRT_MAT) > 0:   # есть сердце — чудеса сверху, рядом, чтобы выбирать
		return -0.5 if _recipe_can(r) else -0.4
	var needs := _recipe_needs(r)
	var all := 0
	var have := 0
	for id: String in needs:
		all += int(needs[id])
		have += mini(_mat_count(id), int(needs[id]))
	var lack := 1.0 - float(have) / maxf(1.0, float(all))
	return lack + (0.4 if _gd_made(_recipe_id(r)) else 0.0)

func _craft_order(list: Array, was: Array) -> Array:
	list = super(list, was)
	if not _guided().enabled or not _guided().next_list or _craft_tab != 1:
		return list
	var out := list.filter(func(r: RecipeDef) -> bool: return _nx_knows(r) or is_same(r, _nx_recipe()) or _recipe_can(r))
	if out.is_empty():
		out = list
	var k := {}
	for i in out.size():
		var at := was.find(_recipe_id(out[i]))   # окно открыто: строки не прыгают под рукой
		k[out[i]] = (float(at) if at >= 0 else 1000.0 if not was.is_empty() else _nx_rank(out[i])) + float(i) * 0.0001
	out.sort_custom(func(a: RecipeDef, b: RecipeDef) -> bool: return float(k[a]) < float(k[b]))
	return out

func _craft_open(forge: bool, view := false) -> void:
	super(forge, view)
	if view and not forge:
		_gd_hearts = _mat_count(HRT_MAT)
	if _nx_home and view and not forge:
		if _news_at_home():
			_craft_tab = HM_TAB
			_craft_show(false)
	_nx_home = false

func _news_at_home() -> bool:
	return _craft_tabs().has(HM_TAB) and _gd_goal != null and _gd_goal.kind == 2
