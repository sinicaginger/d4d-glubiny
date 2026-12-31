extends "res://scripts/dungeon/11_combat.gd"
# ГЛУБИНЫ · ПРИЦЕЛ И БРОСКИ (config/physical.tres, PhysicalDef): камера из-за плеча, натяжение лука, полёт стрелы по дуге,
# попадание в голову, метание оружия, дуга для бомб и палочек. С камерой как в Ragnarok не работает: там целятся курсором.
# Каждый кадр зовёт dungeon.gd: _aim_tick — ввод и физика, _aim_frame — вид.

const PHYS_FILE := "res://config/physical.tres"
const ARC_DOTS := 26

var aim_k := 0.0            # 0..1: насколько камера в прицеле
var aim_on := false         # целится прямо сейчас
var aim_kind := ""          # чем: bow, magic, bomb, glow, throw
var draw_k := 0.0           # натяжение тетивы 0..1
var _drawing := false
var _tap_l := false         # касание тачпада нажимает и отпускает кнопку за один кадр: опрос его не видит, поэтому помним
var _tap_r := false
var _tap_cue := false       # то же для объяснения в первом бою (11a2_parry_cue.gd)
var aim_keep := false       # прицел включён правой кнопкой и держится сам
var _rmb_was := false
var _rmb_shot := false      # пока держали правую кнопку, был выстрел
var _arming := false        # бомба или палочка в замахе: видно дугу, отпустишь — полетит
var _hold_told := {}        # чем уже подсказали пользоваться (до выхода из игры)
var _draw_stop := false     # передумал (F): пока левая кнопка не отпущена, заново не натягивать
var _shot_k := -1.0         # сила вылетающей стрелы; −1 — обычный выстрел
var _throw_t := -1.0        # сколько держит клавишу броска; −1 — не держит
var _aim_slot := -1
var _aim_hit := ""          # что под прицелом: "", "body", "head"
var _flying: Array[Dictionary] = []   # брошенное оружие: {node, mesh, vel, item, dmg, way, hit}
var _stuck: Array[Node3D] = []
var _phys_d: PhysicalDef
var _phys_md := ""
var _phys_t := 0.0
var _aim_cv: Control
var _arc: MultiMeshInstance3D
var _nock: MeshInstance3D

func _phys() -> PhysicalDef:
	if _phys_d == null:
		_phys_d = load(PHYS_FILE) as PhysicalDef if ResourceLoader.exists(PHYS_FILE) else PhysicalDef.new()
	return _phys_d

# physical.tres поменяли при запущенной игре
func _phys_hot(delta: float) -> void:
	_phys_t += delta
	if _phys_t < 1.0:
		return
	_phys_t = 0.0
	if not OS.has_feature("editor") or not FileAccess.file_exists(PHYS_FILE):
		return
	var md := FileWatch.md5(PHYS_FILE)
	if _phys_md != "" and md != _phys_md:
		var nd := Game.reread(PHYS_FILE) as PhysicalDef
		if nd != null:
			_phys_d = nd
	_phys_md = md

func _aim_free() -> bool:
	return _phys().enabled and scr == "play" and not big_map and not _ro_on() and not driving and not climbing and not wall_on \
			and not swimming and not sitting and get("rope_on") != true and guard_break <= 0.0 and player_hp > 0.0

# чем можно целиться из того, что в руке
func _aim_what() -> String:
	var it: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	if it.is_empty():
		return ""
	match String(it["slot"]):
		"weapon":
			var t := String(it.get("type", "melee"))
			return t if t == "bow" or t == "magic" else ""
		"bomb":
			return "bomb" if _phys().arc_on else ""
		"glow":
			return "glow" if _phys().arc_on else ""
	return ""

func _throw_key() -> bool:
	var k: int = call("_key_code", _phys().key_throw)
	if k == 0 or not Input.is_physical_key_pressed(k as Key):
		return false
	if not call("_skills_on"):
		return true
	var id: String = call("_skill_key", k)
	return id == "" or int(call("_sk", id)) <= 0

func _can_throw() -> bool:
	var it: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	return _phys().throw_on and not it.is_empty() and String(it["slot"]) == "weapon" and String(it.get("type", "melee")) == "melee" and not it.has("keep")

# ввод и полёт. lmb, rmb — кнопки мыши в игре, f — щит на клавише. true — правая кнопка занята прицелом (щит на ней не поднимать)
func _aim_tick(delta: float, lmb: bool, rmb: bool, f: bool) -> bool:
	_phys_hot(delta)
	_fly_tick(delta)
	var pd := _phys()
	var hk := _hero_k()
	var free := _aim_free()
	var what := _aim_what() if free else ""
	if not lmb:
		_draw_stop = false
	_hold_tell(what)
	# клавиша броска с луком, посохом, бомбой — вместо левой кнопки
	var shoot := what != "" and not f and pd.key_shoots and _throw_key()
	if shoot and what == "magic" and not lmb:
		super._attack()
	lmb = lmb or shoot
	# правая кнопка (два пальца на тачпаде) включает прицел и выключает: держать две кнопки сразу не надо.
	# Выстрелил, пока держал её, — значит, это мышь: отпустил — прицел убрался
	if rmb:
		if not _rmb_was:
			_rmb_shot = false
		_rmb_shot = _rmb_shot or lmb
	elif _rmb_was and pd.aim_toggle and what != "" and not _rmb_shot:
		aim_keep = not aim_keep
	_rmb_was = rmb
	if what == "" or f or hot_sel != _aim_slot or Input.is_physical_key_pressed(KEY_SHIFT):
		aim_keep = false
	if hot_sel != _aim_slot or f:
		# сменил вещь в руке или поднял щит — тетива отпущена без выстрела
		_draw_stop = _draw_stop or _drawing or _arming
		_arming = false
		_aim_slot = hot_sel
		_drawing = false
		_throw_t = -1.0
	# лук
	if what == "bow":
		if lmb and not _draw_stop and not _drawing and attack_cd <= 0.0:
			_drawing = _bow_ready()
			_draw_stop = not _drawing
			draw_k = 0.0
		if _drawing and lmb:
			var was := draw_k
			var rate := maxf(0.3, float(S.get("rate", 1.0))) * CFG.hero_attack_speed
			draw_k = minf(1.0, draw_k + delta * hk * rate / maxf(0.05, pd.draw_time))
			if was < 1.0 and draw_k >= 1.0:
				_full_draw()
		elif _drawing:
			_drawing = false
			_shot_k = lerpf(pd.draw_min, 1.0, draw_k)
			super._attack()
			_shot_k = -1.0
			draw_k = 0.0
	else:
		_drawing = false
	# бомба и палочка: зажал — видно, куда упадёт, отпустил — бросил
	if what == "bomb" or what == "glow":
		if lmb and not _draw_stop and not _arming and attack_cd <= 0.0:
			_arming = true
		elif _arming and not lmb:
			_arming = false
			if what == "bomb":
				super._attack()
			else:
				call("_glow_throw")
	else:
		_arming = false
	# бросок оружия
	if free and not f and _can_throw():
		if _throw_key():
			if _throw_t >= 0.0:
				_throw_t += delta * hk
			elif attack_cd <= 0.0 and swing_t <= 0.0:
				_throw_t = 0.0
		elif _throw_t >= 0.0:
			if _throw_t > 0.08:
				_throw_weapon()
			_throw_t = -1.0
	else:
		_throw_t = -1.0
	var kind := "throw" if _throw_t >= 0.0 else (what if rmb or _drawing or _arming or aim_keep else "")
	aim_on = kind != ""
	if aim_on:
		aim_kind = kind
		face_t = maxf(face_t, 0.12)   # герой смотрит туда же, куда камера
	if not _drawing:
		draw_k = 0.0
	aim_k = move_toward(aim_k, 1.0 if aim_on else 0.0, delta * hk / maxf(0.02, pd.aim_time))
	return what != "" and rmb

# нажатие мыши из _unhandled_input
func _tap_note(mb: InputEventMouseButton) -> void:
	if mb.button_index == MOUSE_BUTTON_LEFT:
		_tap_l = true
	elif mb.button_index == MOUSE_BUTTON_RIGHT and not bool(call("_mac_ctrl")):
		_tap_r = true
		_tap_cue = true

# взял лук, посох, бомбу или палочку — коротко, как этим пользоваться (по разу за игру)
func _hold_tell(what: String) -> void:
	if what == "" or not _phys().hints or _hold_told.has(what):
		return
	_hold_told[what] = true
	match what:
		"bow": _say("Лук: нажми и держи (или клавиша %s), веди пальцем или мышью, отпусти — выстрел. F — передумать" % _phys().key_throw + "", 5.0)
		"magic": _say("Посох: нажал — выстрел. Правая кнопка (два пальца на тачпаде) — включить и выключить прицел", 5.0)
		"bomb": _say("Бомба: нажми и держи — видно, куда упадёт. Отпусти — бросок. F — передумать", 5.0)
		"glow": _say("Палочка: нажми и держи — видно, куда упадёт. Отпусти — бросок. F — передумать", 5.0)

func _bow_ready() -> bool:
	var w := _weapon()
	if not w.has("noammo") and int(call("_arrow_count")) <= 0:
		_say("Нет стрел! Подбери выпущенные — они лежат там, куда попали.", 1.6)
		return false
	if stamina < float(w["stam"]) * CFG.hero_attack_stamina * _tire_k():
		_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет сил", Color(1.0, 0.9, 0.4))
		return false
	return true

# тетива натянута до конца: прицел вздрагивает (рисует _aim_draw)
var _full_t := 0.0
func _full_draw() -> void:
	_full_t = 1.0

# левая кнопка: у лука ею занимается _aim_tick, пока замахнулся для броска — не бьёт
func _attack() -> void:
	if _aim_free() and (_throw_t >= 0.0 or _aim_what() in ["bow", "bomb", "glow"]):
		return
	if blocking and enemies.any(func(e: Dictionary) -> bool: return float(e.get("open_t", 0.0)) > 0.0):
		blocking = false   # парировал — бить в ответ можно, не отпуская щит
	super()

func _fire(from: Vector3, dir: Vector3, spd: float, dmg: float, col: Color, size: float, elem: String, pierce: int, spread: float, n: int, extra: Dictionary = {}) -> void:
	if _shot_k > 0.0:
		var pd := _phys()
		spd *= lerpf(0.6, pd.arrow_speed, _shot_k)
		dmg *= pd.arrow_damage * _shot_k
		extra = extra.merged({"grav": pd.arrow_gravity, "straight": pd.arrow_straight * _shot_k, "aimed": true})
	super(from, dir, spd, dmg, col, size, elem, pierce, spread, n, extra)

# ───── КУДА СМОТРИТ ПРИЦЕЛ ─────

func _aim_dir(exact := false) -> Vector3:
	if exact or aim_k < 0.05 or _ro_on() or _lock_valid() or not _orbit_on():
		return super(exact)
	var a := _aim_point() - _eye()
	var d := -cam.global_transform.basis.z
	return a.normalized() if a.length() > 1.0 and a.normalized().dot(d) > 0.2 else d

# точка мира под прицелом: луч из камеры, начиная с линии героя — то, что между ним и камерой, не мешает
func _aim_point() -> Vector3:
	var d := -cam.global_transform.basis.z
	var from := cam.global_position + d * maxf(0.0, (_eye() - cam.global_position).dot(d))
	var q := PhysicsRayQueryParameters3D.create(from, from + d * 120.0)
	q.exclude = [player.get_rid()]
	q.collide_with_areas = false
	q.collision_mask = SEE_MASK
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	var to: Vector3 = hit["position"] if not hit.is_empty() else from + d * 120.0
	# у врагов нет физических тел: ищем того, кого луч задевает первым
	_aim_hit = ""
	var best := from.distance_to(to)
	for e: Dictionary in enemies:
		var en: Variant = e["node"]
		if not is_instance_valid(en) or not (en as Node3D).visible or float(e["hp"]) <= 0.0:
			continue
		var at := _touch(from, to, e, 0.0, 0.1)
		if at != Vector3.INF and from.distance_to(at) < best:
			best = from.distance_to(at)
			to = at
			_aim_hit = "head" if _is_head(e, at) else "body"
	return to

# где отрезок a–b проходит сквозь врага (ближе всего к его оси); INF — мимо
func _touch(a: Vector3, b: Vector3, e: Dictionary, grow: float, over: float) -> Vector3:
	var p := (e["node"] as Node3D).global_position
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	var at := a.lerp(b, t)
	if Vector2(at.x - p.x, at.z - p.z).length() < float(e["rad"]) + grow and at.y > p.y - over and at.y < p.y + float(e["h"]) + over:
		return at
	return Vector3.INF

func _is_head(e: Dictionary, at: Vector3) -> bool:
	return at.y - (e["node"] as Node3D).global_position.y > float(e["h"]) * (1.0 - _phys().head_share)

# прицельная стрела попала (зовёт _update_projectiles): в голову — больнее и оглушает
func _arrow_hit(p: Dictionary, e: Dictionary, at: Vector3, vel: Vector3) -> void:
	var pd := _phys()
	var head := _is_head(e, at)
	var dmg := float(p["dmg"])
	var stun := float(p.get("wstun", 0.0))
	if head:
		dmg *= pd.head_damage
		stun = maxf(stun, pd.head_stun)
		var en: Node3D = e["node"]
		_popup(en.global_position + Vector3(0, float(e["h"]) + 0.5, 0), "в голову!", Color(1.0, 0.85, 0.35))
		_burst(at, Color(1.0, 0.9, 0.5), 10, 4.0)
		Audio.play("crit", at)
		_hitstop(0.05)
	_hit_enemy(e, dmg, vel, 4.0, stun, "poison" if bool(p.get("wpoison", false)) else "arrow")
	_arrow_stay(at, vel, e["node"])

# стрела летит прямо, потом падает по дуге и клюёт носом
func _arrow_fall(p: Dictionary, vel: Vector3, delta: float) -> Vector3:
	p["way"] = float(p.get("way", 0.0)) + vel.length() * delta
	if float(p["way"]) > float(p["straight"]):
		vel.y -= float(p["grav"]) * delta
		p["vel"] = vel
		var n: Node3D = p["node"]
		n.look_at(n.global_position + vel, Vector3.UP if absf(vel.normalized().y) < 0.99 else Vector3.RIGHT)
	return vel

func _arrow_mesh() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 0.03, 0.7)
	m.mesh = bm
	m.material_override = _mat(Color(0.95, 0.9, 0.7), 0.25)
	return m

# стрела остаётся торчать: в земле, дереве или во враге
func _arrow_stay(at: Vector3, vel: Vector3, on: Node3D = null) -> void:
	_stuck.assign(_stuck.filter(func(x: Variant) -> bool: return is_instance_valid(x)))
	if _phys().arrows_stuck <= 0 or vel.length() < 0.1:
		return
	while _stuck.size() >= _phys().arrows_stuck:
		(_stuck.pop_front() as Node3D).queue_free()
	var m := _arrow_mesh()
	(on if on != null else world_root).add_child(m)
	var d := vel.normalized()
	m.look_at_from_position(at - d * 0.22, at + d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT)
	_stuck.append(m)

func _stick_arrow(p: Dictionary, pos: Vector3, vel: Vector3) -> void:
	if p.has("aimed") and not p.has("stuck"):
		_arrow_stay(pos, vel)
	super(p, pos, vel)

# ───── МЕТНУТЬ ОРУЖИЕ ─────

func _throw_weapon() -> void:
	var pd := _phys()
	if stamina < pd.throw_cost * 0.5:
		_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет сил", Color(1.0, 0.9, 0.4))
		return
	stamina = maxf(0.0, stamina - pd.throw_cost)
	var it: Dictionary = inv[hot_sel]
	var dir := _aim_dir()
	var dmg := (float(it["dmg"]) + _dmg_up(it)) * CFG.hero_damage * pd.throw_damage * (1.0 + float(S.get("melee", 0.0)))
	inv[hot_sel] = {}
	attack_cd = maxf(attack_cd, 0.4)
	swing_t = 0.6
	swing_pending = false
	var n := Node3D.new()
	world_root.add_child(n)
	n.global_position = _eye() + dir * 0.6
	n.look_at(n.global_position + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var spin := Node3D.new()
	n.add_child(spin)
	var body := IconVox.body(_item_icon(it))
	if body != null:
		var m := MeshInstance3D.new()
		m.mesh = body.mesh
		m.material_override = _vs_material(true)
		var s := CFG.weapon_back_size / maxf(0.01, maxf(body.size.x, maxf(body.size.y, body.size.z)))
		m.transform = Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * s), Vector3.ZERO)   # крутится плашмя к полёту, как топор
		m.position = -(m.transform.basis * m.mesh.get_aabb().get_center())
		if body.size != Vector3.ZERO and IconFine.on(body.path):      # в полёте та же модель, что в руке
			var f := AnimeGear.weapon(body.path, body.ov)
			m.mesh = f["mesh"]
			m.material_override = f["mat"]
			m.transform = Transform3D(m.transform.basis, Vector3.ZERO) * AnimeGear.fit(body.path, f["mesh"], body.size)
		spin.add_child(m)
	else:
		spin.add_child(_sprite3d(_item_tex(it), 0.03, 0.0))
	_flying.append({"node": n, "spin": spin, "vel": dir * pd.throw_speed, "item": it, "dmg": dmg, "way": 0.0, "hit": [], "safe": player.global_position, "slot": hot_sel})
	Audio.play("swing", player.global_position)
	Audio.voice("attack", player.global_position)
	_recalc()

func _fly_tick(delta: float) -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var f := _flying[i]
		if not is_instance_valid(f["node"]):   # сменилось место (пещера, смерть) — оружие возвращается в рюкзак
			_flying.remove_at(i)
			if not _add_to_inv(f["item"]):
				_drop_item(player.global_position, f["item"])
			_recalc()
			continue
		if f.has("back"):   # на красной нити летит обратно в руку (12s2_wonder_powers.gd)
			if _thread_back(f, delta):
				_flying.remove_at(i)
			continue
		var n: Node3D = f["node"]
		var vel: Vector3 = f["vel"]
		f["way"] = float(f["way"]) + vel.length() * delta
		if float(f["way"]) > _phys().throw_straight:
			vel.y -= 14.0 * delta
			f["vel"] = vel
		(f["spin"] as Node3D).rotate_x(-delta * 17.0)
		var a := n.global_position
		var b := a + vel * delta
		var end := b
		var stop := float(f["way"]) > _thread_far()
		var c := _cell_of(b)
		var q := PhysicsRayQueryParameters3D.create(a, b)
		q.exclude = [player.get_rid()]
		q.collide_with_areas = false
		q.collision_mask = SEE_MASK
		var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and not hit["collider"] is CharacterBody3D:
			end = hit["position"]
			stop = true
		elif _tile(c) != FLOOR and _tile(c) != CHASM or b.y < _bottom(c):
			end = a
			stop = true
			if _tile(c) == CRACK:
				_break_crack(c)
			elif _tile(c) == DOOR:
				_hit_door(c, 1)
		for e: Dictionary in enemies.duplicate():
			if not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0:
				continue
			var at := _touch(a, end, e, 0.3, 0.2)
			if at == Vector3.INF:
				continue
			var head := _is_head(e, at)
			_hit_enemy(e, float(f["dmg"]) * (1.3 if head else 1.0), vel, _phys().throw_push, _phys().throw_stun, String((f["item"] as Dictionary).get("ench", "")))
			_hitstop(0.08)
			shake = maxf(shake, 0.18)
			end = at
			stop = true
			break
		if not stop:
			for bi in range(barrels.size() - 1, -1, -1):
				if (barrels[bi]["pos"] as Vector3).distance_to(b) < 0.9:
					_break_barrel(bi)
					stop = true
					break
		if _walk(_cell_of(end)):
			f["safe"] = end
		n.global_position = end
		if stop and _thread_turn(f):
			Audio.play("block", end)
			continue
		if stop:
			_flying.remove_at(i)
			n.queue_free()
			_burst(end, Color(0.85, 0.85, 0.8), 6, 3.0)
			Audio.play("block", end)
			_drop_item(_ground(f["safe"]), f["item"])   # лежит там, где упало: подойди и подбери

# ───── ВИД: прицел, дуга, стрела на тетиве ─────

# прицел и поза, каждый кадр
func _aim_frame(delta: float) -> void:
	_full_t = maxf(0.0, _full_t - delta * 5.0)
	if hud_layer == null:
		return
	if _aim_cv == null:
		_aim_cv = Control.new()
		_aim_cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_aim_cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		_aim_cv.draw.connect(_aim_draw)
		hud_layer.add_child(_aim_cv)
	var show_it := aim_k > 0.0 and scr == "play" and not ui_hidden
	if show_it and _orbit_on() and not _lock_valid():
		_aim_point()
	else:
		_aim_hit = ""
	_aim_cv.visible = show_it
	if show_it:
		_aim_cv.queue_redraw()
	var usual := hud_ui.get_node_or_null("%Crosshair") as CanvasItem
	if usual != null:
		usual.modulate.a = 1.0 - aim_k if show_it else 1.0
	_arc_frame()
	_nock_frame()

func _aim_draw() -> void:
	if aim_kind == "bomb" or aim_kind == "glow":
		return   # у них дуга
	var c := _aim_cv.size * 0.5
	if _lock_valid():
		c = cam.unproject_position(_lock_point()) * _aim_cv.size / get_viewport().get_visible_rect().size
	var col := Color(1.0, 0.82, 0.25) if _aim_hit == "head" else (Color(1.0, 0.42, 0.35) if _aim_hit == "body" else Color.WHITE)
	col.a = 0.9 * aim_k
	var s := _phys().cross_size
	var r := s * (lerpf(2.1, 1.0, draw_k) if aim_kind == "bow" else 1.2) + _full_t * 4.0
	var dark := Color(0, 0, 0, 0.35 * aim_k)
	for k in 2:   # тёмная подкладка — видно и на снегу
		var cc := dark if k == 0 else col
		var w := 4.0 if k == 0 else 2.0
		for q in 4:
			var a := PI * 0.25 + PI * 0.5 * float(q)
			_aim_cv.draw_arc(c, r, a - 0.42, a + 0.42, 10, cc, w, true)
		_aim_cv.draw_circle(c, 3.0 if k == 0 else 1.8, cc)
	if aim_kind == "bow" and draw_k > 0.0:   # натяжение
		_aim_cv.draw_arc(c, r + 6.0, -PI * 0.5, -PI * 0.5 + TAU * draw_k, 40, Color(col, 0.75 * aim_k), 2.0, true)

func _arc_frame() -> void:
	var on := aim_on and (aim_kind == "bomb" or aim_kind == "glow") and scr == "play"
	if not is_instance_valid(_arc):
		if not on:
			return
		_arc = MultiMeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		sm.radial_segments = 8
		sm.rings = 4
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.disable_fog = true
		sm.material = m
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = sm
		mm.instance_count = ARC_DOTS
		_arc.multimesh = mm
		_arc.layers = LAYER_MARKS
		_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arc.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
		world_root.add_child(_arc)
	_arc.visible = on
	if not on:
		return
	((_arc.multimesh.mesh as SphereMesh).material as StandardMaterial3D).albedo_color = _phys().arc_color
	# те же числа, что у броска: _throw_bomb и _glow_throw
	var dir := _aim_dir()
	var v := dir * 11.0 + Vector3(0, 3.0, 0)
	if aim_kind == "glow":
		var gd: GlowDef = call("_glow_def")
		v = dir * gd.speed + Vector3(0, gd.up, 0)
	v += player.velocity * 0.5
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var damp := float(ProjectSettings.get_setting("physics/3d/default_linear_damp", 0.1))   # воздух чуть тормозит брошенное
	var p := _eye() + dir * 0.6
	var pts: Array[Vector3] = [p]
	var space := player.get_world_3d().direct_space_state
	var end := false
	while pts.size() < 400 and not end:
		v = (v - Vector3(0, g / 60.0, 0)) * (1.0 - damp / 60.0)
		var nx := p + v / 60.0
		var q := PhysicsRayQueryParameters3D.create(p, nx, 1, [player.get_rid()])
		var h := space.intersect_ray(q)
		if not h.is_empty():
			nx = h["position"]
			end = true
		pts.append(nx)
		p = nx
	var mm := _arc.multimesh
	for i in ARC_DOTS:
		var last := i == ARC_DOTS - 1
		var at := pts[int(float(i + 1) / float(ARC_DOTS) * float(pts.size() - 1))]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (3.2 if last else 1.0)), at))

func _hand_at(b: String) -> Vector3:
	var model := tp_root.get_node_or_null("Model") if is_instance_valid(tp_root) else null
	var sk: Skeleton3D = model.get("skel") if model != null else null
	var i := sk.find_bone(b) if sk != null else -1
	return sk.global_transform * sk.get_bone_global_pose(i).origin if i >= 0 else Vector3.INF

# стрела на тетиве, пока целишься из лука
func _nock_frame() -> void:
	var on := aim_on and aim_kind == "bow" and _drawing and tp_on and not _weapon().has("noammo")
	if not is_instance_valid(_nock):
		if not on:
			return
		_nock = _arrow_mesh()
		world_root.add_child(_nock)
	var r := _hand_at("hand.R") if on else Vector3.INF
	var l := _hand_at("hand.L") if on else Vector3.INF
	_nock.visible = r != Vector3.INF and l != Vector3.INF and r.distance_to(l) > 0.02
	if _nock.visible:
		var d := (r - l).normalized()
		_nock.look_at_from_position(l + d * 0.35, l + d * 2.0, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT)

# оружие в руке, пока целишься (зовёт _tp_weapon3d): лук стоит вертикально, дугой к цели
func _aim_grip(mi: MeshInstance3D, hand: Node3D, fit: Transform3D, size: float, mirror: bool, bow: bool) -> void:
	if aim_kind == "throw" or aim_k <= 0.0:
		return
	var f := _aim_dir()
	var side := f.cross(Vector3.UP).normalized() if absf(f.y) < 0.99 else player.global_basis.x
	var up := side.cross(f).normalized() if bow else side
	var m := -1.0 if mirror else 1.0
	var pic := Basis(Vector3(m, 1, 0).normalized(), Vector3(-1, m, 0).normalized(), Vector3.BACK)   # на картинке: вперёд, плечо лука
	var b := Basis(f, up, f.cross(up)) * pic.transposed()
	mi.global_transform = Transform3D(b.scaled(Vector3.ONE * size), hand.global_position) * fit

# поза для модели героя (proc_rig.gd)
func _aim_pose(model: Node) -> void:
	model.set("aim", aim_k)
	model.set("aim_draw", draw_k)
	model.set("aim_kind", {"bow": 1, "magic": 2, "throw": 3}.get(aim_kind, 0))
	model.set("aim_pitch", asin(clampf(_aim_dir().y, -1.0, 1.0)) if aim_k > 0.0 else 0.0)
