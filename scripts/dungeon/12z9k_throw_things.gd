extends "res://scripts/dungeon/12z9j_own_things.gd"
# КИНУТЬ ЧТО УГОДНО: сам бросок — 11a_aim.gd, здесь — что делает вещь, упав. Настройки — config/physical.tres → «Бросок любой вещи».
# Еда и угощение ложатся приманкой, камень шумит, уголь горит, слизь клеит, остальное просто падает. Что не съели и не сгорело — можно поднять.
# В надмире брошенное лежит в той же памяти мира, что и вещи с места гибели (12z9c_dropped.gd): куча {"thrown": true} без значка на карте.

var _th_food: Array[Dictionary] = []    # еда на земле: {bait, item, age}
var _th_fire: Array[Dictionary] = []    # {pos, node, light, t}
var _th_glue: Array[Dictionary] = []    # {pos, node, t}
var _th_mark: Control = null            # клавиша у вещи в руке
var _th_threw := 0                      # сколько раз герой бросал и сколько раз видел клавишу (хранится у героя)
var _th_seen := 0
var _th_took := ""                      # что в руке: взял другое — клавиша появится снова
var _th_show := false                   # эту вещь клавиша сопровождает
var _th_took_t := 0.0                   # сколько секунд это в руке
var _th_key := ""                       # что на ней нарисовано

# ───── УПАЛО ─────

# сюда герой потом дойдёт: не вода, не яма, не верх плоской горы (если он сам не там)
func _throw_safe(p: Vector3) -> bool:
	var c := _cell_of(p)
	if not _inb(c.x, c.y) or not _walk(c) or pool_map.size() > 0 and pool_map[_idx(c.x, c.y)] == 1:
		return false
	return not _on_plateau(c) or _on_plateau(_cell_of(player.global_position))

func _throw_land(f: Dictionary, at: Vector3) -> void:
	var it: Dictionary = f["item"]
	var p := _drop_floor(f["safe"])
	var c := _cell_of(at)
	var wet := _inb(c.x, c.y) and pool_map.size() > 0 and pool_map[_idx(c.x, c.y)] == 1
	if _is_weapon(it) or wet:
		if wet and not _is_weapon(it):
			_burst(at, Color(0.8, 0.93, 1.0, 0.8), 10, 3.0)
		_throw_lie(p, it, int(f["slot"]))
		return
	match _throw_does(it):
		"fire":
			_th_burn(p)
			return
		"glue":
			_th_stick(p)
			return
		"food":
			if _th_bait(p, it):
				return
		"noise":
			_th_noise(p, _phys().noise_far)
			Audio.play("drop", p, 3.0)
			_burst(p + Vector3(0, 0.15, 0), Color(0.95, 0.95, 0.92, 0.8), 8, 2.5)
		_:
			_th_noise(p, _phys().noise_soft)
			Audio.play("drop", p, -3.0)
	_throw_lie(p, it, -1)

# что делает вещь, упав: "noise", "fire", "glue", "food" или ""
func _throw_does(it: Dictionary) -> String:
	var id := String(it.get("id", ""))
	match String(it.get("slot", "")):
		"food": return "food"
		"mat":
			if _phys().does.has(id):
				return String(_phys().does[id])
			var md: MaterialDef = _materials().get(id)
			if id == _crd().treat or md != null and md.plant in BIRD_FOOD:
				return "food"
	return ""

# лежит на земле и ждёт
func _throw_lie(p: Vector3, it: Dictionary, slot: int) -> void:
	if not surface or not world_on or try_biome != null:
		_drop_item(p, it, true)
		return
	var pile := {}
	for d: Dictionary in _drops():
		if d.has("thrown") and String(d["hero"]) == _hero_id():
			pile = d
	if pile.is_empty():
		pile = {"hero": _hero_id(), "thrown": true, "at": [p.x, p.y, p.z], "things": []}
		_drops().append(pile)
	var t := {"w": "inv", "k": slot if slot >= 0 else 99999, "it": _plain(it), "at": [p.x, p.y, p.z]}
	(pile["things"] as Array).append(t)
	_drop_node(pile, t)
	_drop_put[-1]["full"] = true   # кинул под ноги — не поднимет, пока не отойдёт
	_drop_save_t = 1.5

# ───── ЕДА ─────

func _th_bait(p: Vector3, it: Dictionary) -> bool:
	if not surface or not _crd().enabled:
		return false
	_cr_root_make()
	var s := _sprite3d(_item_tex(it), 0.03, 0.25)
	_item_look(s, s.texture, _item_icon(it))
	_cr_root.add_child(s)
	s.position = p + Vector3(0, 0.25, 0)
	var b := {"pos": p, "mat": String(it["id"]), "node": s, "t": 45.0}
	_cr_baits.append(b)
	_th_food.append({"bait": b, "item": it, "age": 0.0})
	Audio.play("drop", p, -4.0)
	return true

func _th_food_tick(delta: float) -> void:
	for i in range(_th_food.size() - 1, -1, -1):
		var o := _th_food[i]
		var b: Dictionary = o["bait"]
		if not _cr_alive(b):   # съедено
			_th_food.remove_at(i)
			continue
		o["age"] = float(o["age"]) + delta
		if float(o.get("left", 45.0)) - float(b["t"]) > delta + 0.1:
			o["bit"] = true   # ест зверь
		o["left"] = b["t"]
		var p: Vector3 = b["pos"]
		if not o.has("bit"):
			for e: Dictionary in enemies:
				if e.has("lure_t") and is_instance_valid(e["node"]) and Vector2(p.x, p.z).distance_to(Vector2((e["node"] as Node3D).global_position.x, (e["node"] as Node3D).global_position.z)) < 1.7:
					o["bit"] = true   # надкусили: назад уже не взять
					break
		var d := player.global_position - p
		var near := Vector2(d.x, d.z).length() < DROP_STEP and absf(d.y - 0.9) < 1.7
		if o.has("bit") or float(b["t"]) > 0.5 and not (near and float(o["age"]) > 1.5 and CFG.auto_pickup):
			continue
		(b["node"] as Node3D).queue_free()   # никто не съел — снова просто вещь
		for j in range(_cr_baits.size() - 1, -1, -1):
			if is_same(_cr_baits[j], b):
				_cr_baits.remove_at(j)
		_th_food.remove_at(i)
		if near and _add_to_inv(o["item"]):
			_popup(player.global_position + Vector3(0, 0.9, 0), "+ " + _iname(o["item"]), RARITY_COLORS[0])
			Audio.play("pickup", p)
			_recalc()
		else:
			_throw_lie(p, o["item"], -1)

# ───── ШУМ: враги не злятся, а идут посмотреть, и героя в это время видят хуже ─────

func _th_noise(p: Vector3, far: float) -> void:
	for e: Dictionary in enemies:
		if bool(e["aggro"]) or bool(e.get("dormant", false)) or float(e["hp"]) <= 0.0 or not is_instance_valid(e["node"]) or ["gboss", "fboss", "watch", "escort", "lab", "calm"].any(func(k: String) -> bool: return e.has(k)):
			continue
		var ep := (e["node"] as Node3D).global_position
		if ep.distance_to(p) > far or absf(ep.y - p.y) > 6.0:
			continue
		var a := randf() * TAU
		e["hear_t"] = _t + _phys().noise_time
		e["wander"] = p + Vector3(cos(a), 0, sin(a)) * randf_range(0.6, 1.6)
		e["wander_t"] = _phys().noise_time
		e["pace"] = _purpose().lure_pace
		_popup(ep + Vector3(0, float(e["h"]) + 0.3, 0), "?", Color(0.95, 0.95, 1.0))

func _lure_k(e: Dictionary) -> float:
	return minf(super(e), _purpose().lure_blind if float(e.get("hear_t", -1.0)) > _t else 1.0)

# ───── ОГОНЬ ─────

func _th_burn(p: Vector3) -> void:
	var l := _light_at(p + Vector3(0, 0.8, 0), Color(1.0, 0.6, 0.25), 1.5, 7.0)
	_fire_add(p, l, false, false)
	_th_fire.append({"pos": p, "node": _fire_all[-1]["node"], "light": l, "t": _phys().fire_time, "tick": 0.0})
	_fires_t = 0.0
	Audio.play("fire", p, -6.0)

func _fires_tick(delta: float) -> void:
	var now := _fires_t - delta <= 0.0
	super(delta)
	if now:
		for o: Dictionary in _th_fire:
			_fires.append([o["pos"], _phys().fire_safe])

func _th_fire_tick(delta: float) -> void:
	for i in range(_th_fire.size() - 1, -1, -1):
		var o := _th_fire[i]
		o["t"] = float(o["t"]) - delta
		if float(o["t"]) <= 0.0 or not is_instance_valid(o["node"]):
			for k: String in ["node", "light"]:
				if is_instance_valid(o[k]):
					(o[k] as Node).queue_free()
			_fire_gone(o["pos"])
			_th_fire.remove_at(i)
			_fires_t = 0.0
			continue
		o["tick"] = float(o["tick"]) - delta
		if float(o["tick"]) > 0.0:
			continue
		o["tick"] = 0.25
		for e: Dictionary in _th_near(o["pos"], _phys().fire_burn):
			e["burn_t"] = 3.0
			_alert(e)

func _th_near(p: Vector3, r: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in enemies:
		if float(e["hp"]) <= 0.0 or bool(e.get("under", false)) or not is_instance_valid(e["node"]):
			continue
		var d := (e["node"] as Node3D).global_position - p
		if Vector2(d.x, d.z).length() < r + float(e["rad"]) and absf(d.y) < 2.5:
			out.append(e)
	return out

# ───── КЛЕЙ ─────

func _th_stick(p: Vector3) -> void:
	var root := Node3D.new()
	world_root.add_child(root)
	root.global_position = p
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72, 0.96, 0.7, 0.62)
	m.roughness = 0.08
	m.rim_enabled = true
	var w := _phys().glue_wide
	for i in 6:   # лужица из приплюснутых капель
		var s := MeshInstance3D.new()
		var sp := SphereMesh.new()
		var r := w * (0.62 if i == 0 else randf_range(0.22, 0.4))
		sp.radius = r
		sp.height = r * 2.0
		sp.radial_segments = 24
		sp.rings = 8
		s.mesh = sp
		s.material_override = m
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var q := Vector3.ZERO if i == 0 else Vector3(cos(i * 1.256), 0, sin(i * 1.256)) * w * randf_range(0.5, 0.68)
		s.position = Vector3(q.x, _ground(p + q).y - p.y if absf(_ground(p + q).y - p.y) < 0.6 else 0.0, q.z)
		s.scale = Vector3(1.0, 0.16, 1.0)
		root.add_child(s)
	root.scale = Vector3(0.2, 1.0, 0.2)
	create_tween().tween_property(root, "scale", Vector3.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_th_glue.append({"pos": p, "node": root, "mat": m, "t": _phys().glue_stay})
	_burst(p + Vector3(0, 0.2, 0), Color(0.8, 1.0, 0.78, 0.8), 10, 2.5)
	Audio.play("drop", p, -2.0)

func _th_glue_tick(delta: float) -> void:
	for i in range(_th_glue.size() - 1, -1, -1):
		var o := _th_glue[i]
		o["t"] = float(o["t"]) - delta
		if float(o["t"]) <= 0.0 or not is_instance_valid(o["node"]):
			if is_instance_valid(o["node"]):
				(o["node"] as Node).queue_free()
			_th_glue.remove_at(i)
			continue
		(o["mat"] as StandardMaterial3D).albedo_color.a = 0.62 * minf(1.0, float(o["t"]))
		for e: Dictionary in _th_near(o["pos"], _phys().glue_wide):
			if bool(e["flying"]) or float(e.get("glue_free", 0.0)) > _t:
				continue
			e["glue_t"] = _t + _phys().glue_time * (0.5 if bool(e.get("boss", false)) or e.has("gboss") or e.has("fboss") else 1.0)
			e["glue_free"] = float(e["glue_t"]) + 3.0   # отлип — успеет уйти

func _emove(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	return pos if float(e.get("glue_t", 0.0)) > _t else super(e, pos, mv)

# ───── КАЖДЫЙ КАДР ─────

func _fly_tick(delta: float) -> void:
	super(delta)
	_th_food_tick(delta)
	_th_fire_tick(delta)
	_th_glue_tick(delta)
	for e: Dictionary in enemies:
		if e.has("hear_t") and (float(e["hear_t"]) <= _t or bool(e["aggro"])):
			e.erase("hear_t")
			if not e.has("lure_t"):
				e.erase("pace")
				e["wander_t"] = 0.0

# ───── ВИДНО, ЧТО МОЖНО КИНУТЬ ─────
# У имени вещи над хотбаром — клавиша и летящая дуга. Держишь — светится. Зовёт _layout_hud (13_hud.gd).

func _cue_save(h: Dictionary) -> void:
	super(h)
	h["throws"] = _th_threw
	h["throw_seen"] = _th_seen

func _cue_load(h: Dictionary) -> void:
	super(h)
	_th_threw = int(h.get("throws", 0))
	_th_seen = int(h.get("throw_seen", 0))

# показать ли клавишу: первые несколько раз, когда вещь оказалась в руке, по несколько секунд. Привык бросать — больше не нужна, остаются «Заметки»
func _th_mark_new() -> bool:
	var d := _phys()
	if d.throw_mark_takes == 0:
		return true
	var it := String((inv[hot_sel] as Dictionary).get("name", ""))      # _can_throw уже проверил: вещь есть
	if it != _th_took:
		_th_took = it
		_th_took_t = 0.0
		_th_show = _th_seen < d.throw_mark_takes
	if not _th_show or _th_took_t >= d.throw_mark_time or maxi(_th_threw, int(sv.get("throws", 0))) >= d.throw_mark_throws:
		return false
	if scr != "play" or _throw_t >= 0.0:
		return true      # замахнулся — клавиша не гаснет под рукой
	var was := _th_took_t
	_th_took_t += get_process_delta_time()
	if was < 1.0 and _th_took_t >= 1.0:      # мелькнула, пока листал вещи, — не в счёт
		_th_seen += 1
		_throw_known()
	return true

# герой узнал про бросок → запись в «Заметках» (13e1_notes.gd)
func _throw_known() -> void:
	pass

func _th_mark_put() -> void:
	var on := _phys().throw_mark and hot_sel < hot_slots.size() and (hot_slots[hot_sel]["p"] as Control).visible and _can_throw() and not driving and not riding and not swimming and _th_mark_new()
	if not is_instance_valid(_th_mark):
		if not on:
			return
		_th_mark = Control.new()
		_th_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_th_mark.size = Vector2(50, 24)
		(hot_slots[0]["p"] as Control).get_parent().add_child(_th_mark)
		_th_mark.draw.connect(_th_mark_draw)
	_th_mark.visible = on
	if not on:
		return
	var nm := hud_ui.get_node("%Weapon") as Label   # рядом с именем вещи над хотбаром
	var wide := nm.get_theme_font("font").get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nm.get_theme_font_size("font_size")).x
	_th_mark.global_position = nm.get_global_rect().get_center() + Vector2(wide * 0.5 + 8.0, -12.0)
	var look := _phys().key_throw + ("1" if _throw_t >= 0.0 else "")
	if look != _th_key:
		_th_key = look
		_th_mark.queue_redraw()

func _th_mark_draw() -> void:
	var hold := _throw_t >= 0.0
	var ink := Color(1, 1, 1, 1.0 if hold else 0.85)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.9) if hold else Color(0.08, 0.1, 0.14, 0.55)
	box.border_color = ink
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	_th_mark.draw_style_box(box, Rect2(2, 2, 20, 20))
	var font := _th_mark.get_theme_default_font()
	_th_mark.draw_string(font, Vector2(2, 17), _phys().key_throw, HORIZONTAL_ALIGNMENT_CENTER, 20, 14, Color(0.1, 0.12, 0.16) if hold else ink)
	var pts := PackedVector2Array()   # дуга броска
	for i in 13:
		var k := i / 12.0
		pts.append(Vector2(26.0 + 20.0 * k, 18.0 - 44.0 * k * (1.0 - k) + 1.0 * k))
	_th_mark.draw_polyline(pts, ink, 1.6, true)
	var tip := pts[12]
	_th_mark.draw_polyline(PackedVector2Array([tip + Vector2(-6.0, -2.5), tip, tip + Vector2(0.5, -7.0)]), ink, 1.6, true)

# ───── ДЛЯ ПОДСКАЗОК (делает другой файл) ─────
# пора ли сказать про бросок: в руке то, что можно кинуть, враг рядом, но не вплотную, и герой ещё не бросал
func _throw_hint_now() -> bool:
	if int(sv.get("throws", 0)) > 0 or _throw_n > 0 or scr != "play" or not _can_throw() or _throw_t >= 0.0:
		return false
	for e: Dictionary in enemies:
		if is_instance_valid(e["node"]) and float(e["hp"]) > 0.0 and not bool(e.get("dormant", false)):
			var far := (e["node"] as Node3D).global_position.distance_to(player.global_position)
			if far > 5.0 and far < 14.0 and _los(player.global_position, (e["node"] as Node3D).global_position + Vector3(0, 0.6, 0)):
				return true
	return false

func _throw_weapon() -> void:
	super()
	sv["throws"] = int(sv.get("throws", 0)) + 1
	_th_threw += 1
	_throw_known()
