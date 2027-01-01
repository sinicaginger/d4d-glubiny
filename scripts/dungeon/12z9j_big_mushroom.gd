extends "res://scripts/dungeon/12z9i2_home_worth.gd"
# БОЛЬШИЕ ГРИБЫ (config/fairy_trees, plant = Гриб): у них своё здоровье (hp). Бьют чем угодно, гриб качается и рассыпается на обычные (gives).
# Прячет и возвращает их то же, что и деревья (12y_axe.gd). Сбитые помнит мир: sv["mushrooms"] = {"x,y" → рассветов прошло}.

const BM_REACH := 0.5        # на столько метров дальше обычного достаёт
const BM_TIRED := 0.4        # сколько сил уходит на удар: 1 — как в бою
const BM_AWAY := 30.0        # вырастает не на глазах, м

var _bgm_t := 0.0
var _bgm_night := false

func _bgm_sv() -> Dictionary:
	if not sv.get("mushrooms") is Dictionary:
		sv["mushrooms"] = {}
	return sv["mushrooms"]

func _bgm_cell(k: String) -> Vector2i:
	return Vector2i(int(k.get_slice(",", 0)), int(k.get_slice(",", 1)))

func _surf_stations_build() -> void:
	super()
	var out := _bgm_sv()
	for k: String in out.keys():
		var c := _bgm_cell(k)
		if not tree_at.has(c) or not _bgm_is(tree_at[c]):   # грибы пересадили: здесь уже не он
			out.erase(k)
		else:
			_axe_hide(c)
	_bgm_night = _is_night()

# ───── УДАР ─────

func _bgm_ok(w: Dictionary) -> bool:
	return surface and world_on and not Game.nature_only() and lock_e.is_empty() and w.has("reach") and String(w.get("type", "melee")) == "melee"

func _bgm_aim(w: Dictionary) -> Vector2i:
	return _axe_find(float(w["reach"]) * CFG.hero_reach + BM_REACH, true)

func _chg_work(w: Dictionary) -> bool:   # кнопку держат, чтобы бить подряд
	return super(w) or _bgm_ok(w) and not _foe_near(8.0) and _bgm_aim(w).x >= 0

func _do_melee_hit() -> void:
	super()
	var w := _weapon()
	if not _bgm_ok(w):
		return
	var c := _bgm_aim(w)
	if c.x >= 0:
		stamina = minf(MAX_STAMINA, stamina + float(w.get("stam", 0.0)) * CFG.hero_attack_stamina * _tire_k() * (1.0 - BM_TIRED))
		_bgm_hit(c, (float(w["dmg"]) + _dmg_up(w)) * CFG.hero_damage * (1.0 + float(S.get("melee", 0.0))))

func _kick() -> void:
	var was := kick_cd
	super()
	if kick_cd > was and surface and world_on and not Game.nature_only():
		var c := _axe_find(1.7, true)
		if c.x >= 0:
			_bgm_hit(c, 4.0)

func _explode(pos: Vector3, who := "взрыв") -> void:
	super(pos, who)
	if not surface or not world_on:
		return
	var o := _cell_of(pos)
	var n := ceili(4.0 / CELL)
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var c := o + Vector2i(x, y)
			if tree_at.has(c) and not _axe_off.has(c) and _bgm_is(tree_at[c]) and (tree_at[c][0]["xs"][int(tree_at[c][1])] as Transform3D).origin.distance_to(pos) < 4.0:
				_bgm_hit(c, 40.0)

func _bgm_hit(c: Vector2i, dmg: float) -> void:
	var r: Array = tree_at[c]
	var f := r[0]["td"] as FairyTreeDef
	if not _axe_live.has(c):   # бросят бить — через AXE_FORGET снова цел (12y_axe.gd)
		_axe_live[c] = {"node": _axe_node(r), "left": f.hp, "t": 0.0, "tw": null}
		_axe_draw(r, false)
	var l: Dictionary = _axe_live[c]
	l["left"] = float(l["left"]) - dmg
	l["t"] = AXE_FORGET
	var nd: Node3D = l["node"]
	var tall := float(r[6])
	var away := nd.position - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.2 else _look_flat()
	var part := clampf(1.0 - float(l["left"]) / f.hp, 0.0, 1.0)
	_burst(nd.position + Vector3(0, minf(1.1, tall * 0.5), 0) - away * float(r[4]), f.bark_a, 5, 2.4)
	_burst(nd.position + Vector3(0, tall * 0.85, 0), f.leaf_light, 6 + roundi(8.0 * part), 2.0)   # пыльца со шляпки
	Audio.play("land", nd.position, -3.0 + 3.0 * part, 1.5 - 0.3 * part)
	shake = maxf(shake, 0.06 + 0.06 * part)
	_hitstop(0.03)
	if l["tw"] is Tween:
		(l["tw"] as Tween).kill()
	if float(l["left"]) <= 0.01:
		_axe_live.erase(c)
		_bgm_fall(c, r, nd, away)
		return
	# мягкий: клонится от удара, пружинит и качается обратно
	var ax := Vector3.UP.cross(away).normalized()
	var deep := 0.14 + 0.12 * part
	var pose := func(a: float) -> void:
		var s := 1.0 - absf(a) * 0.45
		nd.basis = Basis(ax, a) * Basis.from_scale(Vector3(2.0 - s, s, 2.0 - s))
	var tw := nd.create_tween()
	tw.tween_method(pose, 0.0, deep, 0.07)
	tw.tween_method(pose, deep, -deep * 0.5, 0.15).set_trans(Tween.TRANS_SINE)
	tw.tween_method(pose, -deep * 0.5, deep * 0.2, 0.14).set_trans(Tween.TRANS_SINE)
	tw.tween_method(pose, deep * 0.2, 0.0, 0.12).set_trans(Tween.TRANS_SINE)
	l["tw"] = tw

func _bgm_fall(c: Vector2i, r: Array, nd: Node3D, away: Vector3) -> void:
	var f := r[0]["td"] as FairyTreeDef
	var tall := float(r[6])
	_axe_hide(c)
	_bgm_sv()["%d,%d" % [c.x, c.y]] = 0
	_near_n = -1
	_puff(nd.position + Vector3(0, tall * 0.5, 0), tall, f.leaf_light)
	_burst(nd.position + Vector3(0, tall * 0.7, 0), f.leaf_mid, 14, 3.4)
	Audio.play("land_hard", nd.position, -4.0, 1.35)
	_noise_at(nd.position, 6.0)
	shake = maxf(shake, 0.16)
	var tw := nd.create_tween()
	if Vanish.on():      # валится набок и тает
		var ax := Vector3.UP.cross(away).normalized()
		tw.tween_method(func(v: float) -> void: nd.basis = Basis(ax, v), 0.0, 1.35, 0.32 * sqrt(tall)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.8)
		tw.tween_callback(Vanish.melt.bind(nd, 1.6))
	else:
		_bgm_flat(tw, nd)
	if _materials().has(f.gives):
		var s := {"o": nd.position, "half": Vector3(0.3, tall * 0.35, 0.3)}
		for i in randi_range(mini(f.gives_count.x, f.gives_count.y), maxi(f.gives_count.x, f.gives_count.y)):
			_scr_throw(s, [f.gives, 1], away)
	_hero_save()

# прежний вид: сплющивается и сжимается
func _bgm_flat(tw: Tween, nd: Node3D) -> void:
	tw.tween_property(nd, "scale", Vector3(1.25, 0.06, 1.25), 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(nd, "scale", Vector3.ONE * 0.01, 0.12)
	tw.tween_callback(nd.queue_free)

# ───── ГДЕ ИСКАТЬ ─────

func _mat_where(md: MaterialDef) -> String:
	var s := super(md)
	if not surface or md.where_text != "" or fy_kit == null or not _fy_conf().mush_hit:
		return s
	for id: String in _fy_lands:
		for t: Array in _fy_lands[id]["trees"]:
			var f := t[0] as FairyTreeDef
			if f.plant == 2 and f.hp > 0.0 and f.gives == md.id and f.gives_count != Vector2i.ZERO:
				return s + ("; " if s != "" else "") + "внутри больших грибов"
	return s

# ───── ВЫРАСТАЮТ СНОВА ─────

func _car_frame(delta: float) -> void:
	super(delta)
	_bgm_t += delta
	if _bgm_t < 0.9 or not surface or not is_instance_valid(player):
		return
	_bgm_t = 0.0
	var night := _is_night()
	if _bgm_night and not night:
		_bgm_dawn()
	_bgm_night = night

func _bgm_dawn() -> void:
	var out := _bgm_sv()
	for k: String in out.keys():
		out[k] = int(out[k]) + 1
		var c := _bgm_cell(k)
		if not _axe_off.has(c):
			out.erase(k)
			continue
		var f := tree_at[c][0]["td"] as FairyTreeDef
		var busy := (_axe_off[c]["cells"] as Dictionary).keys().any(func(q: Vector2i) -> bool: return surf_props.has(q))   # там уже дом
		if f.regrow > 0 and int(out[k]) >= f.regrow and not busy and (_axe_off[c]["at"] as Vector3).distance_to(player.global_position) > BM_AWAY:
			_axe_show(c)
			out.erase(k)

func _axe_regrow() -> String:   # кнопка в P возвращает и грибы
	var s := super()
	for k: String in _bgm_sv().keys():
		if not _axe_off.has(_bgm_cell(k)):
			_bgm_sv().erase(k)
	return s
