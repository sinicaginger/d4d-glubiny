extends "res://scripts/dungeon/12z_coal_mine.gd"
# НОЧЬЮ МОБЫ И НЕ ПОЙМАННЫЕ ДРУЗЬЯ СТАНОВЯТСЯ СТРАШНЫМИ. За день нужно построить дом или сделать палатку.
# Настройки — config/night_turn.tres (NightTurnDef), вид — scripts/common/night_look.gd (NightLook), который час — _night_dread() (12b_world.gd).
# Враг остаётся собой: меняются числа (прежние лежат в e["nt"]) и вид. Дикое существо на ночь уходит из cr_wild и становится врагом
# (e["nt_c"] — его запись), на рассвете или побеждённое возвращается, каким было.
# В дом и в палатку не заходят: их клетки уже закрыты (nomob_cells), а героя под крышей не видят и бродят вокруг.

const NT_FILE := "res://config/night_turn.tres"
const NT_TENT := "tent"            # материал из config/materials: палатка в рюкзаке
const NT_KEEP := ["max_hp", "dmg", "speed", "sight", "xp", "gold", "name", "rad", "reach", "h", "base_mod", "leash", "calm", "pace"]
# кто не превращается: хозяева, ночные гости, дозорные, вызванные из пульта и те, у кого своя роль
const NT_NOT := ["fboss", "gboss", "lab", "lab_dummy", "beast", "night", "watch", "escort", "find", "key", "nt"]

var _nt_d: NightTurnDef = null
var _nt_hot_t := 0.0
var _nt_md := ""
var _nt_think := 0.0
var _nt_was := 0.0                 # который час был в прошлом кадре
var _nt_safe := false              # герой под крышей
var _nt_n := 0                     # сколько превращённых сейчас

func _ntd() -> NightTurnDef:
	if _nt_d == null:
		_nt_d = load(NT_FILE) as NightTurnDef if ResourceLoader.exists(NT_FILE) else NightTurnDef.new()
		NightLook.look(_nt_d)
	return _nt_d

func _nt_on() -> bool:
	return world_on and surface and _ntd().enabled and not Game.nature_only()

# насколько сейчас ночь для них: 0…1
func _nt_k() -> float:
	return _night_dread() if _nt_on() else 0.0

# ───── КАЖДЫЙ КАДР ─────

func _update_enemies(delta: float) -> void:
	_nt_tick(delta)
	super(delta)

func _nt_tick(delta: float) -> void:
	if player == null or not surface:
		return
	var d := _ntd()
	var k := _nt_k()
	_nt_words()
	if k <= 0.0 and _nt_n == 0:
		return
	var pp := player.global_position
	_nt_safe = _indoors(pp)
	_nt_n = 0
	var made := false
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var en: Variant = e["node"]
		if not is_instance_valid(en) or float(e["hp"]) <= 0.0:
			continue
		if not e.has("nt"):
			if k <= 0.0 or made or not d.mobs or (en as Node3D).global_position.distance_squared_to(pp) > 8100.0 or k < _nt_turn_at(e) or not _nt_can(e):
				continue
			made = _nt_turn(e, k)   # по одному за кадр
			_nt_n += int(made)
			continue
		var wild := e.has("nt_c")
		if wild and (en as Node3D).global_position.distance_to(pp) > CR_AWAKE + 60.0:
			(en as Node).queue_free()   # отстало далеко: вместе с ним и запись, участок заселится заново
			enemies.remove_at(i)
			continue
		if k < _nt_turn_at(e) or not (d.creatures if wild else d.mobs):
			_nt_back(i)
			continue
		_nt_n += 1
		if _nt_safe and bool(e["aggro"]):
			_nt_lose(e)
	if k > 0.0 and not made and d.creatures and _crd().enabled:
		for c: Dictionary in cr_wild:
			if is_instance_valid(c["node"]) and k >= _nt_turn_at(c) and not c.has("nt_free") and not is_same(cr_meet.get("c"), c) \
					and (c["node"] as Node3D).position.distance_squared_to(pp) < 6400.0:
				if _nt_take(c, k):
					_nt_n += 1
					break
	_nt_think -= delta
	if _nt_think <= 0.0:
		_nt_think = 0.3
		_nt_hunt(pp)

# у каждого свой миг: превращаются не разом
func _nt_turn_at(e: Dictionary) -> float:
	if not e.has("nt_at"):
		e["nt_at"] = randf_range(0.15, 0.85)
	return e["nt_at"]

func _nt_can(e: Dictionary) -> bool:
	for k: String in NT_NOT:
		if e.has(k) and (not e[k] is bool or e[k]):
			return false
	return not String(e["kind"]) in ["boss", "mimic"] and not bool(e.get("dormant", false)) and not bool(e.get("under", false)) and float(e.get("sunk", 0.0)) <= 0.0

# ───── ПРЕВРАЩЕНИЕ ─────

func _nt_turn(e: Dictionary, k: float) -> bool:
	if e.has("m3d"):
		var m: Node3D = e["m3d"]
		var ed: EnemyDef = Game.enemy_defs.get(String(e["kind"]))
		var key := "m|%s|%.2f" % [e["kind"], float(e["h"])]
		var kit := NightLook.kit_mob(key, m, ed, _ntd())
		if kit.is_empty():
			return false   # набор ещё собирается
		var bodies: Array[Node3D] = [m]
		var heads: Array[Node3D] = []
		for ch in m.get_children():
			if String(ch.name).begins_with("Head"):
				heads = [m, ch as Node3D]
				break
		_nt_strong(e)
		_nt_dress(e, e["m3d_h"], kit, bodies, heads)
	else:   # картинка вместо модели: темнеет и растёт
		_nt_strong(e)
		(e["node"] as Node3D).scale *= _ntd().size
		e["nt"]["scale"] = _ntd().size
	_nt_show(e, k)
	return true

# числа: прежние — в e["nt"]
func _nt_strong(e: Dictionary) -> void:
	var d := _ntd()
	var was := {}
	for k: String in NT_KEEP:
		if e.has(k):
			was[k] = e[k]
	e["nt"] = was
	e.erase("calm")
	e["max_hp"] = float(e["max_hp"]) * d.hp
	e["hp"] = float(e["hp"]) * d.hp
	e["dmg"] = float(e["dmg"]) * d.damage
	e["speed"] = float(e["speed"]) * d.speed
	e["sight"] = float(e["sight"]) * d.sight
	e["xp"] = roundi(float(e["xp"]) * d.reward)
	e["gold"] = roundi(float(e["gold"]) * d.reward)
	e["leash"] = maxf(float(e.get("leash", CFG.aggro_leash)), d.hunt * 1.2)
	e["pace"] = 0.55
	e["name"] = d.name_text % String(e["name"]).get_slice(": ", String(e["name"]).get_slice_count(": ") - 1)
	var spr: Sprite3D = e["spr"]
	var bm: Color = e["base_mod"]
	e["base_mod"] = Color(bm.r * d.tint.r, bm.g * d.tint.g, bm.b * d.tint.b, bm.a)
	spr.modulate = e["base_mod"]

# держатель модели — в коробку, которая его увеличивает и поднимает на лапы
func _nt_dress(e: Dictionary, hold: Node3D, kit: Dictionary, bodies: Array[Node3D], heads: Array[Node3D]) -> void:
	var d := _ntd()
	var root: Node3D = e["node"]
	var tall := float(kit["top"]) + float(kit["lift"])
	var s := clampf(maxf(d.size, d.min_height / maxf(0.05, tall)), 0.5, 4.5) / maxf(0.2, root.scale.x if e.has("small") else 1.0)
	var box := Node3D.new()
	box.name = "Night"
	root.add_child(box)
	hold.reparent(box, false)
	# держатель у парящих опущен на землю: растёт от земли, а не от середины
	var y := -hold.position.y * (s - 1.0) + float(kit["lift"]) * s
	var rig := NightLook.new()
	hold.add_child(rig)
	rig.wear(kit, bodies, heads)
	e["nt"]["box"] = box
	e["nt"]["rig"] = rig
	e["nt"]["hold"] = hold
	e["h"] = tall * s
	e["rad"] = clampf(float(e["rad"]) * sqrt(s), float(e["rad"]), 0.8)
	e["reach"] = float(e["reach"]) + (0.0 if String(e["ai"]) in ["ranged", "caster"] else 0.25 * (s - 1.0))
	if (root.global_position - player.global_position).length_squared() < 4900.0 and _nt_k() < 1.0:
		var tw := box.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(box, "scale", Vector3.ONE * s, 0.7).from(Vector3.ONE)
		tw.tween_property(box, "position:y", y, 0.7).from(0.0)
	else:
		box.scale = Vector3.ONE * s
		box.position.y = y

func _nt_show(e: Dictionary, k: float) -> void:
	var p := (e["node"] as Node3D).global_position
	if k >= 1.0 or p.distance_squared_to(player.global_position) > 3600.0:
		return
	_burst(p + Vector3(0, float(e["h"]) * 0.4, 0), _ntd().flesh, 16, 3.0)
	Audio.play_of("enemy_alert", String(e["kind"]), p, -3.0, 0.55)

# ── дикое существо ──

func _nt_take(c: Dictionary, k: float) -> bool:
	var d := _ntd()
	var cd: CreatureDef = c["def"]
	var lk: CreatureLook = c["node"]
	var kit := NightLook.kit_wild(cd, lk, _ntd())
	if kit.is_empty():
		return false   # набор ещё собирается
	var at := lk.position
	var yaw := lk.rotation.y
	# враг на одну ночь: в config/enemies его нет, чтобы не путался в списках
	var ed := EnemyDef.new()
	ed.id = "nightling"
	ed.title = cd.title
	ed.ai = ["swarm", "leaper", "charger"][clampi(cd.temper, 0, 2)]
	ed.hp = d.wild_hp * clampf(cd.size, 0.6, 2.0)
	ed.damage = d.wild_damage
	ed.xp = 6
	ed.gold = 0
	ed.reach = 1.7
	ed.windup = 0.55
	ed.speed = clampf(cd.run * 0.6, 3.0, 4.2)
	ed.sight = 14.0
	ed.climb = 1.6
	ed.model3d = 0
	Game.enemy_defs[ed.id] = ed
	var e := _spawn_enemy(at, ed.id)
	Game.enemy_defs.erase(ed.id)
	for i in range(cr_wild.size() - 1, -1, -1):
		if is_same(cr_wild[i], c):
			cr_wild.remove_at(i)
	if c["mark"] != null and is_instance_valid(c["mark"]):
		(c["mark"] as Node).queue_free()
	c["mark"] = null
	e["nt_c"] = c
	e["nt_at"] = _nt_turn_at(c)
	e["base_color"] = d.flesh
	var root: Node3D = e["node"]
	var spr: Sprite3D = e["spr"]
	spr.material_override = _mob3d_hide_mat()
	spr.layers = 0
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.set_meta("no_vs", true)
	var sh := root.get_node_or_null("Shadow") as Node3D
	if sh != null:
		sh.visible = false
		e["shadow"] = null
	var hold := Node3D.new()
	root.add_child(hold)
	hold.rotation.y = yaw + PI
	lk.calm()
	lk.scared = 0.0
	lk.eat = 0.0
	lk.look_yaw = 0.0
	lk.cheer = 0.0
	var inner := lk.get_child(0) as Node3D
	inner.position = Vector3.ZERO
	inner.rotation = Vector3.ZERO
	inner.scale = Vector3.ONE * lk._size()
	for p: String in lk.parts:
		(lk.parts[p] as Node3D).rotation = Vector3.ZERO
	lk.get_parent().remove_child(lk)
	lk.remove_from_group(CharInk.BEASTS)
	hold.add_child(lk)
	lk.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var bodies: Array[Node3D] = [lk, inner]
	var heads: Array[Node3D] = []
	if lk.parts.has("body"):
		bodies = [lk, inner, lk.parts["body"]]
	if lk.parts.has("head"):
		heads = [lk, inner, lk.parts["head"]]
	_nt_strong(e)
	e["nt"]["mats"] = _nt_paint(e, lk)
	_nt_dress(e, hold, kit, bodies, heads)
	_nt_show(e, k)
	return true

# тело существа — своим тёмным материалом, светящееся — цветом глаз. Возвращает, что вернуть на рассвете
func _nt_paint(e: Dictionary, lk: CreatureLook) -> Array:
	var was: Array = []
	var mat: ShaderMaterial = _mob_mat(true, false).duplicate()
	mat.set_shader_parameter("mod", e["base_mod"])
	e["nt"]["mat"] = mat
	for n: Node in lk.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.is_in_group(CharInk.ALL):
			continue
		was.append([mi, mi.material_override])
		mi.material_override = mat
	if lk.lamp != null:
		was.append([lk.lamp, lk.lamp.light_color])
		lk.lamp.light_color = _ntd().eyes
	return was

# ───── ОБРАТНО ─────

func _nt_back(i: int, beaten := false) -> void:
	var e: Dictionary = enemies[i]
	if e.has("nt_c"):
		_nt_awake(e, beaten)
		enemies.remove_at(i)
		return
	var was: Dictionary = e["nt"]
	var part := clampf(float(e["hp"]) / maxf(1.0, float(e["max_hp"])), 0.0, 1.0)
	for k: String in NT_KEEP:
		if was.has(k):
			e[k] = was[k]
		else:
			e.erase(k)
	e["hp"] = float(e["max_hp"]) * part
	e.erase("nt")
	e.erase("nt_go")
	var spr: Sprite3D = e["spr"]
	spr.modulate = e["base_mod"]
	spr.scale = Vector3.ONE
	if was.has("scale"):
		(e["node"] as Node3D).scale /= float(was["scale"])
	if is_instance_valid(was.get("box")):
		var hold: Node3D = was["hold"]
		(was["rig"] as Node).queue_free()
		hold.reparent(e["node"], false)
		(was["box"] as Node).queue_free()
	_nt_lose(e)
	_nt_puff(e["node"])

func _nt_puff(n: Node3D) -> void:
	if n.global_position.distance_squared_to(player.global_position) < 2500.0:
		_burst(n.global_position + Vector3(0, 0.5, 0), Color(0.75, 0.75, 0.7), 10, 1.6)

func _nt_awake(e: Dictionary, beaten: bool) -> void:
	var c: Dictionary = e["nt_c"]
	var lk: CreatureLook = c["node"]
	var root: Node3D = e["node"]
	if is_same(focus_enemy, e):
		focus_enemy = {}
	if _crd().enabled and is_instance_valid(lk):
		for q: Array in e["nt"]["mats"]:
			if not is_instance_valid(q[0]):
				continue
			if q[0] is MeshInstance3D:
				(q[0] as MeshInstance3D).material_override = q[1]
			else:
				(q[0] as OmniLight3D).light_color = q[1]
		var yaw := (e["nt"]["hold"] as Node3D).rotation.y - PI
		lk.get_parent().remove_child(lk)
		_cr_root_make()
		_cr_root.add_child(lk)
		lk.transform = Transform3D(Basis(Vector3.UP, yaw), _bird_ground(root.global_position))
		if lk.def.form != CreatureLook.FLAME:
			lk.add_to_group(CharInk.BEASTS)
		c["home"] = lk.position
		c["goal"] = lk.position
		c["do"] = 2
		c["t"] = 3.0
		c["alert"] = 0.0
		c["runs"] = 0
		cr_wild.append(c)
		if beaten:   # до утра больше не превратится и какое-то время не боится: самое время подружиться
			c["nt_free"] = true
			c["trust"] = 1
			c["fed"] = 25.0
			c["t"] = 8.0
			lk.cheer = 0.9
			_burst(lk.position + Vector3(0, lk.top, 0), Color(1.0, 0.9, 0.6), 14, 2.0)
			_cr_cry((c["def"] as CreatureDef), lk.position, -2.0, 1.1)
			_say(_ntd().awake_text % (c["def"] as CreatureDef).title, 3.0, Color(1.0, 0.92, 0.7))
		else:
			_nt_puff(lk)
	root.queue_free()

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	if e.has("nt_c"):
		kills += 1
		Audio.play("kill", (e["node"] as Node3D).global_position)
		_gain_xp(roundi(float(e["xp"]) * _xp_mul(int(e.get("lvl", level))) * _prog_xp_mul() * _xp_foe_k(e)), "foe", String(e["name"]), not CFG.log_kills)
		_nt_back(i, true)
		return
	if e.has("nt") and is_instance_valid(e["nt"].get("rig")):   # тело тает само, а куски — нет: сжимаются вместе с ним
		var box: Node3D = e["nt"]["box"]
		box.create_tween().tween_property(box, "scale", Vector3.ONE * 0.05, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	super(i)

# ───── ПОВЕДЕНИЕ ─────

# потерял героя: замах и погоня отменяются
func _nt_lose(e: Dictionary) -> void:
	e["aggro"] = false
	e["token"] = false
	if String(e["state"]) != "leap":
		e["state"] = "idle"
	(e["spr"] as Sprite3D).modulate = e["base_mod"]
	(e["spr"] as Sprite3D).scale = Vector3.ONE

# кто из спокойных идёт к герою; он под крышей — бродят вокруг неё
func _nt_hunt(pp: Vector3) -> void:
	var d := _ntd()
	var near: Array = []
	var blind := timed.has("invis") or (CFG.test_on and CFG.god_unseen)
	for e: Dictionary in enemies:
		if not e.has("nt") or not is_instance_valid(e["node"]):
			continue
		var far := (e["node"] as Node3D).global_position.distance_to(pp)
		if far < d.hunt and not blind:
			near.append([far - (6.0 if e.has("nt_go") else 0.0), e])
		else:
			e.erase("nt_go")
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in near.size():
		var e: Dictionary = near[i][1]
		if i >= d.hunters or sneaking and not _nt_safe:   # крадёшься — теряют след
			e.erase("nt_go")
			continue
		e["nt_go"] = true
		if bool(e["aggro"]):
			continue
		if _nt_safe:
			var a := float(e["slot"]) + _t * 0.12 * (1.0 if float(e["slot"]) > 0.0 else -1.0)
			e["wander"] = pp + Vector3(cos(a), 0, sin(a)) * (8.0 + 3.0 * sin(_t * 0.2 + float(e["ph"])))
		else:
			e["wander"] = pp
		e["wander_t"] = 1.0
		e["zz"] = 0

func _night_seen_k(e: Dictionary) -> float:
	if e.has("nt"):
		return 0.0 if _nt_safe else 1.0   # темнота им не мешает
	return super(e)

func _alert(e: Dictionary) -> void:
	if e.has("nt") and _nt_safe:
		return
	super(e)

func _emove(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	if e.has("nt") and not e.has("night"):
		mv = _nt_step(e, pos, mv)
	return super(e, pos, mv)

# в деревни и приюты не заходят
func _nt_step(e: Dictionary, pos: Vector3, mv: Vector3) -> Vector3:
	var len := Vector2(mv.x, mv.z).length()
	if len < 0.00001:
		return mv
	if _ntd().fire_holds:
		for f: Array in _fires:
			mv = _keep_out(e, pos, mv, len, f[0], float(f[1]))
	var vr := float(_wdef().village_radius) * 2.0 * CELL + 6.0
	mv = _keep_out(e, pos, mv, len, _cc(village_cell), vr)
	for vz: Dictionary in surf_villages:
		mv = _keep_out(e, pos, mv, len, _cc(vz["cell"]), vr)
	for s: Dictionary in shelters:
		mv = _keep_out(e, pos, mv, len, s["pos"], 11.0)
	return mv

func _tame_ok(e: Dictionary) -> bool:
	return not e.has("nt") and super(e)

# участок, чей житель сейчас бродит страшным, не пустует
func _cr_settle(land: Vector2i, w: String) -> void:
	if enemies.any(func(e: Dictionary) -> bool: return e.has("nt_c") and e["nt_c"]["land"] == land):
		return
	super(land, w)

func _herd_tick(delta: float) -> void:
	if not enemies.any(func(e: Dictionary) -> bool: return e.has("nt_c") and (e["nt_c"] as Dictionary).has("herd")):
		super(delta)

# в палатке спят и тогда, когда они бродят у самых стенок
func _tent_use() -> void:
	var cd := _camp()
	var was := cd.tent_enemy_dist
	if _nt_k() > 0.0 and _indoors(player.global_position):
		cd.tent_enemy_dist = 0.0
	super()
	cd.tent_enemy_dist = was

# ───── ДВИЖЕНИЕ КУСКОВ ─────

func _mob3d_update(delta: float) -> void:
	super(delta)
	if _nt_n == 0:
		return
	var pp := player.global_position
	for e: Dictionary in enemies:
		if not e.has("nt") or not e["nt"].has("rig") or not is_instance_valid(e["node"]) or not (e["node"] as Node3D).visible:
			continue
		var nt: Dictionary = e["nt"]
		var p := (e["node"] as Node3D).global_position
		var prev: Vector3 = nt.get("prev", p)
		nt["prev"] = p
		var v := Vector3(p.x - prev.x, 0, p.z - prev.z) / maxf(delta, 0.001)
		var spd := lerpf(float(nt.get("v", 0.0)), minf(v.length(), 12.0), minf(1.0, delta * 10.0))
		nt["v"] = spd
		var st := String(e["state"])
		if e.has("nt_c"):
			var lk: CreatureLook = e["nt_c"]["node"]
			var hold: Node3D = nt["hold"]
			var dir := pp - p if bool(e["aggro"]) and st != "charge" and st != "leap" or spd < 0.3 and not _nt_safe else v
			if Vector2(dir.x, dir.z).length() > 0.05:
				hold.rotation.y = lerp_angle(hold.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 9.0))
			hold.scale = (e["spr"] as Sprite3D).scale
			lk.step(delta, spd * 0.5)
			var md := (e["spr"] as Sprite3D).modulate
			if md != nt.get("mod"):
				nt["mod"] = md
				(nt["mat"] as ShaderMaterial).set_shader_parameter("mod", md)
		(nt["rig"] as NightLook).step(delta, spd, 1.0 if st == "windup" or st == "leap" or st == "charge" else (0.35 if bool(e["aggro"]) else 0.0))

# ───── СЛОВА ─────

func _nt_ready() -> bool:
	return not tent_at.is_empty() or not _dom_all.is_empty() or _camp().tent_on and (not _nt_tent_craft() or _mat_count(NT_TENT) > 0)

func _nt_words() -> void:
	var was := _nt_was
	_nt_was = day_time
	if not _nt_on() or not (_ntd().mobs or _ntd().creatures):
		return
	var dc := _cycle()
	if was < dc.dusk_start and day_time >= dc.dusk_start and day_time < dc.dusk and was > 0.0 and day_time - was < 0.1:
		_say(_ntd().soon_ready_text if _nt_ready() else _ntd().soon_text, 6.0, Color(1.0, 0.75, 0.55))
	for c: Dictionary in cr_wild:   # наступил день: этой ночью снова может превратиться
		if c.has("nt_free") and day_time > dc.dawn and day_time < dc.dusk:
			c.erase("nt_free")

func _dusk_text() -> String:
	return _ntd().dusk_text if _nt_on() and (_ntd().mobs or _ntd().creatures) else super()

# ───── ПАЛАТКУ СНАЧАЛА МАСТЕРЯТ ─────

func _nt_tent_craft() -> bool:
	return _ntd().enabled and _ntd().tent_craft and _camp().tent_on

func _recipe_on(r: RecipeDef) -> bool:
	return super(r) and (r.item != NT_TENT or r.gives != 10 or _nt_tent_craft())

func _tent_key() -> void:
	var had := not tent_at.is_empty()
	if not had and surface and _nt_tent_craft() and _mat_count(NT_TENT) <= 0:
		_say(_ntd().no_tent_text, 3.0)
		return
	super()
	var has := not tent_at.is_empty()
	if had == has:
		return
	if has:
		if _mat_count(NT_TENT) > 0:
			_mat_take(NT_TENT, 1)
			_recalc()
	elif _nt_tent_craft():
		var it := _mat_item(NT_TENT, 1)
		if not _add_to_inv(it):
			_drop_item(player.global_position, it)
		_recalc()
	_hero_save()

func _craft_row(r: RecipeDef) -> Dictionary:
	var row := super(r)
	if bool(row.get("closed", false)) or r.gives != 10:
		return row
	if r.item == NT_TENT:
		row["effect"] = "Стоит на карте: поставлена" if not tent_at.is_empty() else "Сейчас палаток: %d. Поставить перед собой — [%s]" % [_mat_count(NT_TENT), CFG.key_tent]
	elif r.item == FIRE_KIT and _nt_on() and not _ntd().fire_holds:
		row["effect"] = String(row["effect"]) + ". Кошмаров огонь не остановит"
	return row

# ───── ПРАВКА НА ХОДУ ─────

func _car_frame(delta: float) -> void:
	super(delta)
	if not OS.has_feature("editor"):
		return
	_nt_hot_t += delta
	if _nt_hot_t < 0.9:
		return
	_nt_hot_t = 0.0
	var md := FileAccess.get_md5(NT_FILE)
	if _nt_md != "" and md != _nt_md:
		Game.reread(NT_FILE)
		_nt_again()
	_nt_md = md

# вид или числа поменялись: все снова собой и превращаются заново
func _nt_again() -> void:
	_nt_d = null
	NightLook.forget()
	for i in range(enemies.size() - 1, -1, -1):
		if (enemies[i] as Dictionary).has("nt"):
			_nt_back(i)

# кнопка в пульте: показать ночь прямо сейчас
func _nt_try() -> String:
	if not _nt_on():
		return "Сейчас выключено, или герой под землёй"
	if _time_held():
		return "Время остановлено. Сними галочку в «Небо» → «Сутки и небо»"
	day_time = _cycle().dusk - 0.004
	return "Закат. Закрой пульт и смотри вокруг"
