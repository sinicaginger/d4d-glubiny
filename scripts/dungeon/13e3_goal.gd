extends "res://scripts/dungeon/13e2_next_step.gd"
# ГЛУБИНЫ · подземелье · ЦЕЛЬ: одна, всегда на одном месте справа под картой
# Цепочка файлов: 01_data → … → 13e2_next_step → 13e3_goal → 13f_strike_fx → dungeon.gd (каждый расширяет предыдущий).
#
# Дело — то же, что у мысли героя (_gd_goal, config/guide_steps): набрать → сделать → поставить → следующее.
# Подобрал нужное — счётчик растёт. Всё есть — E делает сразу (если рядом нет ничего, что тоже ждёт E).
# Вид — scripts/ui/goal_card.gd. Галочки — config/guide.tres → «Что дальше»: next_goal, next_mark.
# Игрок выключил «Подсказки» в настройках — карточки, значков и «E делает» нет; нужное всё равно выпадает и тянется к герою.

const GOAL_CARD := preload("res://scripts/ui/goal_card.gd")

var _bgl_ui: Control = null
var _bgl := {}                  # что сейчас на карточке, см. _bgl_look
var _bgl_t := 0.0
var _bgl_put := {}              # что герой уже хоть раз ставил: "campfire", "tent"
var _bgl_house := false         # дом строят по цели: части меняются сами

func _bgl_on() -> bool:
	return _guided().enabled and _guided().next_goal

func _bgl_seen() -> bool:   # и видна игроку: в пещере карточки нет, и E там ничего не делает
	return _bgl_on() and _hints() and world_on and try_biome == null

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["goal_put"] = _bgl_put.keys()

func _prog_load(h: Dictionary) -> void:
	super(h)
	_bgl_put = {}
	for id: String in h.get("goal_put", []):
		_bgl_put[id] = true

func _death_loss() -> String:
	_bgl_put = {}
	return super()

# ───── ДОМ ПО ЧАСТЯМ: пол 2 на 2 плиты → стены → дверь → крыша ─────

# какой дом строят по цели: под крышей уже есть — он, иначе последний начатый
func _gl_house() -> Dictionary:
	var h := {}
	for x: Dictionary in _dom_saved():
		if x.has("tiles"):
			h = x
			if not (x["tiles"] as Array).is_empty() and (x["roof"] as Array).size() >= (x["tiles"] as Array).size():
				return x
	return h

# по цели части кладут в этот дом, а не в соседний
func _dom_near(r: float, kind := "") -> Dictionary:
	if not _bgl_house or kind != "part":
		return super(r, kind)
	var h := _gl_house()
	for b: Dictionary in _dom_all:
		if is_same(b["h"], h):
			var bx: Rect2 = b["box"]
			var p := _dom_here(b)
			return b if p.distance_to(p.clamp(bx.position, bx.end)) < r else {}
	return {}

# начатый дом рядом — следующая плита ложится к нему, куда бы герой ни смотрел: сначала квадратом, занятые места мимо
func _dom_plan_floor() -> Dictionary:
	var b := _dom_near(12.0, "part") if _bgl_house else {}
	if b.is_empty():
		return super()
	var tiles := _dom_rooms(b["h"])
	var at := _dom_here(b) + Vector2(_dom_look().x, _dom_look().z) * 2.4
	var c0 := Vector2i(int(b["h"]["cell"][0]), int(b["h"]["cell"][1]))
	var out := {}
	var bd := INF
	for r: Vector2i in tiles:
		for d: Vector2i in HM_SIDES:
			var t := r + d
			if tiles.has(t):
				continue
			var box := Rect2i(t, Vector2i.ONE)
			for q: Vector2i in tiles:
				box = box.merge(Rect2i(q, Vector2i.ONE))
			var far := ((Vector2(t) + Vector2.ONE * 0.5) * CELL).distance_to(at) + 20.0 * float(maxi(0, maxi(box.size.x, box.size.y) - 2))
			if far >= bd or _dom_land_bad(c0 + t, b, 1) != "":
				continue
			var g := _dom_ground(_dom_rect(_dom_o(b), t, CELL))
			var hi := maxf(g.y, float(b["hi"]))
			if hi - minf(g.x, float(b["lo"])) > _domd().slope + 1.2:
				continue
			bd = far
			var o := Vector3(_dom_o(b).x, hi + HM_UP, _dom_o(b).z)
			out = {"ok": true, "why": "", "b": b, "tile": t, "o": o, "y": o.y, "deep": o.y - g.x + 0.4}
	return super() if out.is_empty() else out

# какой части не хватает: [вид, сколько стоит, сколько надо]; пусто — дом готов
func _gl_house_need() -> Array:
	var h := _gl_house()
	var tiles := _dom_cells(h.get("tiles", []))
	if tiles.size() < 4 and (h.get("roof", []) as Array).is_empty() and (h.get("walls", []) as Array).is_empty():
		return [6, tiles.size(), 4]
	var on := _dom_edge_map(h)
	var rim := 0
	var open := 0
	for r: Vector2i in tiles:
		for s in 4:
			if not tiles.has(r + HM_SIDES[s]):
				rim += 1
				if not on.has(_dom_edges(r)[s]):
					open += 1
	if not on.values().has(9):
		if open > 1:
			return [7, rim - open, rim - 1]
		return [9, 0, 1]
	if open > 0:
		return [7, rim - 1 - open, rim - 1]
	var roof := (h.get("roof", []) as Array).size()
	return [10, roof, tiles.size()] if roof < tiles.size() else []

# по цели стена и дверь встают на ближайший свободный наружный край, куда бы герой ни смотрел,
# и уже поставленное не заменяют. Стен полно, а двери нет — дверь встаёт вместо ближайшей стены
func _dom_wall_edge(b: Dictionary, kind: int, pp: Vector2, fw: Vector2) -> Array[Vector3i]:
	if not _bgl_house:
		return super(b, kind, pp, fw)
	var on := _dom_edge_map(b["h"])
	var tiles := _dom_rooms(b["h"])
	var rim: Array[Vector3i] = []
	for r: Vector2i in tiles:
		for s in 4:
			if not tiles.has(r + HM_SIDES[s]):
				rim.append(_dom_edges(r)[s])
	var free := rim.filter(func(e: Vector3i) -> bool: return not on.has(e))
	if free.is_empty() and kind == 9 and not on.values().has(9):
		free = rim
	var out: Array[Vector3i] = []
	var bd := INF
	for e: Vector3i in free:
		var far := _dom_edge_mid(e).distance_to(pp + fw * 1.4)
		if far < bd:
			bd = far
			out = [e]
	return out

func _nx_part() -> HomePartDef:
	if not _bgl_on() or not _dom_parts().any(func(p: HomePartDef) -> bool: return p.kind == 6):
		return super()
	var n := _gl_house_need()
	for p: HomePartDef in _dom_parts():
		if not n.is_empty() and p.kind == int(n[0]):
			return p
	return _nx_bed() if n.is_empty() else null

# дом с одной плитой крыши уже дом, но начатую по цели крышу докладываем
func _gd_open(s: GuideStepDef) -> bool:
	return super(s) or _bgl_house and s.enabled and s.kind == 2 and _dom_on() and _nx_part() != null

func _bgl_build() -> void:
	if _bgl_house and _dom_mode == "" and _nx_part() == null:
		_bgl_house = false   # дом готов: дальше части ставят руками, как обычно
	if not _bgl_house or _dom_mode != "place" or _dom_part == null or not _dom_from.is_empty():
		return
	var p := _nx_part() if _gd_goal != null and _gd_goal.kind == 2 else null
	if p == null:
		_bgl_house = false
		_dom_stop()
	elif p.kind != _dom_part.kind:
		if _dom_can(p):
			_dom_begin("place", p)
		else:
			_dom_stop()

# ───── ЧТО НА КАРТОЧКЕ ─────

# сделано, но ещё ни разу не поставлено
func _bgl_kit() -> String:
	for id: String in [FIRE_KIT, "tent"]:
		var stands := not tent_at.is_empty() if id == "tent" else placed_lights.any(func(l: Array) -> bool: return String(l[0]) == "fire")
		if stands:
			_bgl_put[id] = true
		elif surface and not _bgl_put.has(id) and _mat_count(id) > 0:
			return id
	return ""

func _bgl_needs(needs: Dictionary) -> Array:
	var out: Array = []
	for id: String in needs:
		out.append({"id": id, "pic": _item_icon(_mat_item(id)), "have": _mat_count(id), "n": int(needs[id])})
	return out

func _bgl_look() -> Dictionary:
	var kit := _bgl_kit() if _gd_goal != null else ""
	if kit != "":
		return {"key": "put_" + kit, "title": _mat_title(kit), "pic": _item_icon(_mat_item(kit)), "needs": [], "act": "put", "id": kit, "word": "Поставить"}
	if _gd_goal == null:
		return {}
	var g := {"key": _gd_goal.resource_path, "needs": [], "act": "", "word": "", "title": "", "pic": null, "why": ""}
	match _gd_goal.kind:
		0:
			var r := _nx_recipe()
			g["title"] = r.title
			g["pic"] = _recipe_icon(r)
			g["needs"] = _bgl_needs(_recipe_needs(r))
			if _hw_forge(r):
				g["why"] = _domd().craft_text
			else:
				g["act"] = "make"
				g["word"] = "Сделать"
		1:
			g["title"] = "Подружиться"
			g["pic"] = _wheel_icon(_gd_goal.icon)
		2:
			var p := _nx_part()
			if p == null:
				return {}
			g["key"] += str(p.kind)
			g["title"] = _domd().goal_title
			g["pic"] = _wheel_icon("home_%d" % p.kind)
			g["why"] = p.title
			if p.kind > 5:
				var n := _gl_house_need()
				if int(n[2]) > 1:
					g["why"] = "%s  %d / %d" % [p.title, n[1], n[2]]
			if _dom_saved().is_empty() and _dom_mode == "":   # ещё не начат: зачем он
				g["why"] = _hw_why()
				g["pic"] = _wheel_icon("do_home")
			g["needs"] = [] if _dom_left(p) > 0 or _dom_mode != "" else _bgl_needs(_dom_needs(p))
			g["act"] = "" if _dom_mode != "" else "build"
			g["word"] = "" if _dom_mode != "" else "Построить"
		3:
			g["title"] = String(_gd_lair().get("name", ""))
			g["pic"] = _wheel_icon("heart" if _hrt_on() and _hrt().on_goal else _gd_goal.icon)
		6:
			g["title"] = "Ночь в палатке"
			g["pic"] = _wheel_icon(_gd_goal.icon)
			if tent_at.is_empty():
				g["act"] = "put"
				g["id"] = "tent"
				g["word"] = "Поставить"
			elif not _sleep_ok():
				g["why"] = "Скоро стемнеет"
			elif not _fire_by(_tent_pos(), _camp().ambush_fire):
				g["why"] = "У костра спокойнее"
		7:
			var w := _up_best(_gd_goal.tier)
			if w.is_empty():
				return {}
			g["key"] += str(_gear_tier(w))
			g["title"] = _iname(w)
			g["pic"] = _item_icon(w)
			g["needs"] = _bgl_needs(_up_needs(w))
			g["why"] = _up_place_word() if _up_has(w) else ""
			g["act"] = "up" if _up_place_ok() else ""
			g["word"] = _up().tab if _up_place_ok() else ""
		5:
			g["title"] = _surf_biome_at(_gd_land(_gd_goal.land)).title
			g["pic"] = _wheel_icon(_gd_goal.icon)
		4:
			g["title"] = _hrt().goal_title
			g["pic"] = _wheel_icon(_gd_goal.icon)
			g["act"] = "choose"
			g["word"] = _hrt().goal_word
	return g

func _bgl_can() -> bool:
	return not _bgl.is_empty() and String(_bgl["act"]) != "" and (_bgl["needs"] as Array).all(func(n: Dictionary) -> bool: return _mat_count(n["id"]) >= int(n["n"]))

func _bgl_free() -> bool:   # E ничем не занята
	return cur_interact.is_empty() and not driving and not riding and not swimming and not climbing and not sitting

# собрано всё — E сначала делает, а сорвать цветок можно и потом. Костёр перед героем цель не перебивает: E — присесть.
# Уступает только свой костёр за спиной ("back", 12m3_take_light.gd)
const BGL_LATER := ["campfire", "torch", "plant", "litter", "tent", "friend", "rope_plan", "ybench"]

func _find_interact() -> Dictionary:
	var it := super()
	if String(it.get("kind", "")) == "tent" and (_sleep_ok() or _tent_inside()):   # спать важнее цели
		return it
	if String(it.get("kind", "")) == "campfire" and not it.has("back"):
		return it
	return {} if BGL_LATER.has(String(it.get("kind", ""))) and scr == "play" and not sitting and _bgl_seen() and _bgl_can() else it

# у жителя или сундука E занята: тогда Tab откроет сразу «Крафт», цель в нём первая. Только с галочкой tab_opens (config/news.tres)
func _news_goto() -> String:
	return "craft" if _newsd().tab_opens and _bgl_seen() and _bgl_can() and String(_bgl["act"]) in ["make", "choose"] else super()

func _interact() -> void:
	if _bgl_seen() and _bgl_free() and scr == "play" and not big_map and _bgl_can():
		_bgl_do()
		return
	super()

func _bgl_do() -> void:
	match String(_bgl["act"]):
		"make":
			var r := _nx_recipe()
			var was := inv.duplicate()
			if r != null and r.gives == EL_GIVE:
				_el_to_plain()
			if r == null or not _recipe_do(r):
				_say(_craft().no_room, 1.6)
				return
			for i in inv.size():
				if not inv[i].is_empty() and not is_same(inv[i], was[i]) and String(inv[i].get("slot", "")) == ("weapon" if r.gives == 7 else String(inv[i].get("slot", ""))):
					if r.gives == 7 and i < HOTBAR:   # новое оружие и топор — сразу в руку
						hot_sel = i
						_recalc()
					var sl := String(inv[i].get("slot", ""))
					if r.gives in [6, 13] and (equip.get(sl, {}) as Dictionary).is_empty():   # одежда и очки — сразу на себя, если место свободно
						equip[sl] = inv[i]
						inv[i] = {}
						_recalc()
					break
		"put":
			if String(_bgl["id"]) == "tent":
				var seek := _camp().tent_seek
				_camp().tent_seek = maxf(seek, 6.0)   # первую палатку ставим хоть чуть в стороне, лишь бы встала
				_tent_key()
				_camp().tent_seek = seek
			else:
				_place_light("fire")
				_hero_save()
		"up":
			_up_do(_up_best(_gd_goal.tier))
		"choose":
			_menu_go("craft")
		"build":
			_bgl_house = true
			_dom_begin("place", _nx_part())
	_bgl_t = 0.0
	_gd_look(_guided())

# ───── ПОДОБРАЛ ─────

# нужное для цели выпадает всегда: иначе побил пенёк, а он просто исчез
func _mat_drop(kind: String, pos: Vector3) -> void:
	var was := pickups.size()
	super(kind, pos)
	if not _bgl_on() or _bgl.is_empty():
		return
	for n: Dictionary in _bgl["needs"]:
		var md: MaterialDef = _materials().get(n["id"])
		if md != null and md.drop_from.has(kind) and _mat_count(md.id) < int(n["n"]) and not pickups.slice(was).any(func(p: Dictionary) -> bool: return p["kind"] == "item" and String((p["item"] as Dictionary).get("id", "")) == md.id):
			_drop_item(pos, _mat_item(md.id, _mat_drop_n(md)))

# в высокой траве полено не видно: нужное для цели само тянется к герою
func _update_pickups(delta: float) -> void:
	if not _pulls_itself() and _bgl_on() and not _bgl.is_empty() and not driving and not riding:
		var feet := player.global_position - Vector3(0, 0.6, 0)
		for pk: Dictionary in pickups:
			if pk["kind"] != "item" or float(pk["t"]) > 0.0 or bool(pk.get("thrown", false)) or pk.has("full_warned") or not is_instance_valid(pk["node"]):
				continue
			var n: Node3D = pk["node"]
			if n.global_position.distance_squared_to(feet) < 36.0 and _bgl_wants(pk):
				n.global_position = n.global_position.move_toward(feet, 8.0 * delta)
	super(delta)

func _bgl_wants(pk: Dictionary) -> bool:
	return pk["kind"] == "item" and _bgl_on() and not _bgl.is_empty() and (_bgl["needs"] as Array).any(func(w: Dictionary) -> bool: return w["id"] == String((pk["item"] as Dictionary).get("id", "")))

func _bgl_screen(p: Vector3) -> Vector2:
	return cam.unproject_position(p) / get_viewport().get_visible_rect().size * _bgl_ui.size

func _bgl_count() -> void:
	for n: Dictionary in _bgl["needs"]:
		n["have"] = _mat_count(n["id"])

# ───── ГДЕ ВЗЯТЬ ─────

func _nx_find(d: GuideDef) -> void:
	super(d)
	if d.next_goal and (_bgl_can() or _dom_mode != ""):   # идти никуда не надо
		_nx_at = Vector3.INF
		_nx_for = ""

func _bgl_mark() -> void:
	var none := not _guided().next_mark or not _nx_at.is_finite() or _nx_pic == null or _bgl.is_empty()
	var far := 0.0 if none else Vector2(_nx_at.x - player.global_position.x, _nx_at.z - player.global_position.z).length()
	if none or far < 3.0:
		_bgl_ui.set_mark(Vector2.INF, Vector2.ZERO, null, "")
		return
	var p := Vector3(_nx_at.x, maxf(_nx_at.y, _surf_h(_nx_at)) + 1.9, _nx_at.z)
	var s: Vector2 = _bgl_ui.size
	var room := Rect2(70.0, 170.0, maxf(10.0, s.x - 140.0), maxf(10.0, s.y - 330.0))
	var at := _bgl_screen(p)
	var dir := Vector2.ZERO
	if cam.is_position_behind(p) or not room.has_point(at):
		var v := cam.global_transform.affine_inverse() * p
		dir = Vector2(v.x, -v.y if v.z < 0.0 else absf(v.z) * 0.3).normalized()
		var c := room.get_center()
		var k := minf(room.size.x * 0.5 / maxf(absf(dir.x), 0.001), room.size.y * 0.5 / maxf(absf(dir.y), 0.001))
		at = c + dir * k
	_bgl_ui.set_mark(at, dir, _nx_pic, "%d м" % roundi(far))

# ───── КАЖДЫЙ КАДР ─────

func _guide_tick(delta: float) -> void:
	super(delta)
	var on := _bgl_on() and world_on and scr == "play" and not big_map and player != null and not Game.menu_bg and try_biome == null
	if _bgl_ui == null:
		if not on:
			return
		_bgl_ui = GOAL_CARD.new()
		_bgl_ui.name = "Goal"
		hud_ui.add_child(_bgl_ui)
	_bgl_ui.visible = on and _hints()
	if not on:
		return
	_bgl_t -= delta
	if _bgl_t <= 0.0:
		_bgl_t = 0.15
		_bgl_build()
		_bgl = _bgl_look()
		_bgl["cap"] = "E" if _bgl_free() else "Tab" if _newsd().tab_opens and String(_bgl.get("act", "")) in ["make", "choose"] else ""
	if _bgl.has("key"):
		_bgl_count()
	else:
		_bgl = {}
	_bgl_ui.map_w = CFG.minimap_size
	_bgl_ui.top = super._gd_top()
	_bgl_ui.show_goal(_bgl)
	_bgl_mark()

# мысль героя встаёт под карточкой
func _gd_top() -> float:
	return super() + (_bgl_ui.height() if _bgl_ui != null and _bgl_ui.visible else 0.0)
