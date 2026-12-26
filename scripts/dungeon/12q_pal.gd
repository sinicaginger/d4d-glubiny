extends "res://scripts/dungeon/12p_angel.gd"
# ДРУГ ИЛИ ЖИТЕЛЬ — ЦЕЛЬЮ (Z или колёсико). Та же клавиша, что и захват врага, но обводка зелёная, а E идёт с выбранным.
# Враг важнее: если рядом есть тот, кто тебя заметил, Z берёт только врагов, а выбранный друг отпускается.
# lock_e — по-прежнему только враги: удары и выстрелы про pal ничего не знают. Настройки — game_config «Захват цели (Z)», lock_pal_…

const PAL_KINDS: Array[String] = ["npc", "merchant", "tavern", "elder", "post", "shelter", "cargo_in", "find", "transport"]
const PAL_BODY := 1.3      # человек и то, что нажимается у него на месте, стоят не дальше, м
const PAL_EDGE := 0.03     # спокойный враг уступает, только если на друга смотришь заметно точнее

var pal: Dictionary = {}   # {node, h (рост), top (где метка), f (друг из _fr) или it (что нажимается у человека)}
var _pal_t := 0.0

# ───── ВЫБРАТЬ И ОТПУСТИТЬ ─────

func _lock_key() -> void:
	if not lock_e.is_empty():
		_lock_toggle()
		return
	var had := not pal.is_empty()
	_lock_toggle()      # враги — как всегда
	if had:
		if lock_e.is_empty() or not bool(lock_e["aggro"]):
			_lock_clear()      # второе нажатие — отпустить
		else:
			pal = {}
		return
	if not CFG.lock_on or driving or riding or _pal_danger():
		return
	var best := _pal_best()
	if best.is_empty():
		return
	if not lock_e.is_empty():
		var c := (lock_e["node"] as Node3D).global_position + Vector3(0, float(lock_e["h"]) * 0.5, 0)
		if float(best["dot"]) < _pal_dot(c) + PAL_EDGE:
			return
		_lock_clear()
	pal = best
	_pal_t = 0.0
	_lock_mark_show(CFG.lock_pal_color)

func _lock_clear() -> void:
	super()
	pal = {}

# насколько точно камера смотрит на точку: 1 — в середине экрана
func _pal_dot(p: Vector3) -> float:
	return (-cam.global_transform.basis.z).dot((p - cam.global_position).normalized())

func _pal_danger() -> bool:
	for e: Dictionary in enemies:
		var en: Variant = e["node"]
		if bool(e["aggro"]) and float(e["hp"]) > 0.0 and is_instance_valid(en) and (en as Node3D).visible \
				and (en as Node3D).global_position.distance_to(player.global_position) < CFG.lock_range and _los(_eye(), (en as Node3D).global_position + Vector3(0, float(e["h"]) * 0.5, 0)):
			return true
	return false

# тот, кто на экране ближе к середине; никого в кадре — ближайший, до кого рукой подать
func _pal_best() -> Dictionary:
	var best := {}
	var bs := -INF
	for p: Dictionary in _pal_all():
		var c := (p["node"] as Node3D).global_position + Vector3(0, float(p["h"]) * 0.5, 0)
		var dist := c.distance_to(player.global_position)
		var seen := cam.is_position_in_frustum(c)
		if dist > CFG.lock_pal_range or not seen and dist > 4.0 or not _pal_clear(p):
			continue
		p["dot"] = _pal_dot(c) if seen else -1.0
		var sc := float(p["dot"]) - dist / CFG.lock_pal_range * 0.05 if seen else -2.0 - dist
		if sc > bs:
			bs = sc
			best = p
	return best

# у человека своё твёрдое тело: взгляд должен дойти до него, а не сквозь него; голова видна и из-за прилавка
func _pal_clear(p: Dictionary) -> bool:
	var a := _eye()
	var b := (p["node"] as Node3D).global_position + Vector3(0, float(p["h"]) * (0.85 if p.has("it") else 0.5), 0)
	if p.has("it"):
		b = b.move_toward(a, 0.7)
	return _los(a, b)

func _pal_all() -> Array:
	var out := []
	if CFG.lock_friends:
		for f: Dictionary in _fr:
			if is_instance_valid(f["node"]) and not f.has("sit"):
				var lk: CreatureLook = f["node"]
				out.append({"node": lk, "h": lk.top, "top": lk.top + 0.35, "f": f})
	if CFG.lock_people:
		var pp := player.global_position
		var its := []
		for it: Dictionary in interacts:
			if absf((it["pos"] as Vector3).x - pp.x) < CFG.lock_pal_range + 2.0 and absf((it["pos"] as Vector3).z - pp.z) < CFG.lock_pal_range + 2.0 \
					and not bool(it.get("used", false)):
				its.append(it)
		var seen := {}
		for it: Dictionary in its:
			var n := _pal_who(it)
			if n != null and not seen.has(n):
				seen[n] = true
				var h := 1.8 * CFG.hero_model_scale
				out.append({"node": n, "h": h, "top": h + 0.35 + (0.75 if n.find_children("*", "Label3D", false, false).size() > 0 else 0.0), "it": it})
	return out

# чьё это место: фигура человека или null, если нажимается не человек
func _pal_who(it: Dictionary) -> Node3D:
	var n: Variant = null
	var k := String(it["kind"])
	if it.has("npc"):
		n = _npc_by_id(String(it["npc"])).get("node")
	elif k == "captured" and String(it.get("part", "")) == "man" or k == "way" and not way_ev.is_empty() and (way_ev["def"] as WayEventDef).kind in [1, 5]:
		n = it.get("node")
	elif PAL_KINDS.has(k):
		var bd := PAL_BODY
		for h: Dictionary in people + village_npcs:
			var d := Vector2((h["pos"] as Vector3).x - (it["pos"] as Vector3).x, (h["pos"] as Vector3).z - (it["pos"] as Vector3).z).length()
			if d < bd and h["model"] != null and is_instance_valid(h["node"]):
				bd = d
				n = h["node"]
	return n as Node3D if is_instance_valid(n) and (n as Node3D).is_visible_in_tree() else null

func _pal_valid() -> bool:
	if pal.is_empty():
		return false
	var n: Variant = pal["node"]
	if is_instance_valid(n) and (n as Node3D).is_visible_in_tree() and not driving and not riding and not aim_on \
			and (CFG.lock_friends if pal.has("f") else CFG.lock_people) \
			and (n as Node3D).global_position.distance_to(player.global_position) < CFG.lock_pal_range * 1.4:
		return true
	_lock_clear()
	return false

# ───── КАМЕРА, МЕТКА, ОБВОДКА ─────

# сидя камера своя: облетает героя, а друг может лежать у него на коленях
func _cam_goal() -> Dictionary:
	return pal if lock_e.is_empty() and not pal.is_empty() and CFG.lock_pal_cam and not sitting else lock_e

func _lock_tick(delta: float) -> void:
	super(delta)
	if not _pal_valid():
		return
	_pal_t -= delta
	if _pal_t <= 0.0:
		_pal_t = 0.2
		if _pal_danger():
			_lock_clear()      # заметил враг: Z снова для него
			return
	var n: Node3D = pal["node"]
	if lock_mark != null and is_instance_valid(lock_mark):
		lock_mark.pixel_size = 0.004 * plate_k
		lock_mark.offset.y = 0.0
		lock_mark.global_position = n.global_position + Vector3(0, float(pal["top"]), 0)
	if not _cam_goal().is_empty():
		_lock_turn(n.global_position + Vector3(0, float(pal["h"]) * 0.55, 0), delta, 2.0)

func _lock_outline_tick() -> void:
	if pal.is_empty() or not lock_e.is_empty():
		super()
		return
	var n: Variant = pal["node"]
	_lock_line_put(n as Node3D if is_instance_valid(n) and CFG.lock_outline and not (ui_hidden and CFG.hide_ui_marks) else null, CFG.lock_pal_color)

# выбранный друг ждёт на месте и смотрит на тебя. На привале, в драке и в дороге живёт как обычно
func _fr_live(f: Dictionary, i: int, delta: float) -> void:
	if not CFG.lock_pal_wait or not pal.has("f") or not is_same(pal["f"], f) or f.has("fc") or _fc_on() or not (f["foe"] as Dictionary).is_empty():
		super(f, i, delta)
		return
	_fr_always(f, delta)
	var lk: CreatureLook = f["node"]
	var to := player.global_position - lk.position
	f["vel"] = Vector3.ZERO
	f["stuck"] = 0.0
	f["on"] = false
	f["find"] = {}
	lk.eat = 0.0
	lk.look_yaw = 0.0
	lk.rotation.y = lerp_angle(lk.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * delta))
	lk.step(delta, 0.0)

# ───── E — С ВЫБРАННЫМ ─────

func _find_interact() -> Dictionary:
	var best := super()
	if not _pal_valid() or not cr_meet.is_empty() or String(best.get("kind", "")) == "tame":
		return best
	var v := (pal["node"] as Node3D).global_position - player.global_position + Vector3(0, 0.9, 0)
	if pal.has("f"):
		var f: Dictionary = pal["f"]
		if v.length() < 2.7 and (f["foe"] as Dictionary).is_empty() and (pal["node"] as CreatureLook).cheer <= 0.0:
			return {"kind": "friend", "f": f, "pos": (pal["node"] as Node3D).global_position}
		return {} if String(best.get("kind", "")) == "friend" else best      # не гладить вместо него соседа
	var it: Dictionary = pal["it"]
	if absf(v.y) > 1.6 or Vector2(v.x, v.z).length() > 2.6:
		return best
	if not best.is_empty() and _pal_who(best) == pal["node"]:
		return best      # у одного человека бывает два дела (поговорить, сдать груз): выбор прежний
	return it if not bool(it.get("used", false)) and interacts.any(func(o: Dictionary) -> bool: return is_same(o, it)) else best

func _interact() -> void:
	var met: bool = pal.has("it") and not cur_interact.is_empty() and _pal_who(cur_interact) == pal["node"]
	super()
	if met:
		_lock_clear()      # разговор начался: цель своё дело сделала
