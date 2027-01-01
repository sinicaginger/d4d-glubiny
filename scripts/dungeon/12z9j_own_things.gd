extends "res://scripts/dungeon/12z9j_big_mushroom.gd"
# ВЕЩИ ОДНОЙ ЗЕМЛИ: что умеют вещи, которые есть только в топях, янтаре, лиловых полях и пустошах.
# Сами вещи — config/loot/*.tres с галочкой only_here. Особенности оружия (смола, сон, звезда) — WEAPON_MODS в 05_items.gd,
# свойства надетого (hide, blink, pal) — LootThingDef «Что даёт».

const OWN_STILL := 1.5           # сколько стоять, чтобы пропасть из виду, с
const OWN_REEDS := "tina_kochka" # во что превращается герой: models/anime_gear
const AMBER := Color(1.0, 0.66, 0.2)
const DREAM := Color(0.86, 0.72, 1.0)
const VOID := Color(0.62, 0.5, 1.0)

var _own_t := 0.0                # сколько уже стоит
var _own_bush: Node3D
var _own_soon: Array = []        # [через сколько, что]
var _own_star_n := -1            # за какой удар звезда уже упала

func _rope_tick(delta: float) -> void:
	super(delta)
	_own_hide(delta)
	for i in range(_own_soon.size() - 1, -1, -1):
		_own_soon[i][0] = float(_own_soon[i][0]) - delta
		if float(_own_soon[i][0]) <= 0.0:
			var act: Callable = _own_soon[i][1]
			_own_soon.remove_at(i)
			if _live():
				act.call()

# ───── ПЛАЩ ИЗ ТИНЫ: замер — и тебя нет ─────

func _own_hide(delta: float) -> void:
	var still := _lt_fx("hide") > 0.0 and _live() and player_hp > 0.0 and player.is_on_floor() and Vector2(player.velocity.x, player.velocity.z).length() < 0.25 \
			and swing_t <= 0.0 and dodge_t <= 0.0 and knock.length() < 0.5 and not (blocking or driving or riding or climbing or swimming or sitting or rope_on)
	_own_t = _own_t + delta if still else 0.0
	if _own_t >= OWN_STILL:
		timed["invis"] = maxf(float(timed.get("invis", 0.0)), 0.25)
		if not is_instance_valid(_own_bush):
			_own_bush = _own_grow(player.global_position - Vector3(0, 0.9, 0))
	elif is_instance_valid(_own_bush):
		var n := _own_bush
		_own_bush = null
		if Vanish.on():
			Vanish.melt(n, 0.3)
		else:
			var tw := n.create_tween()
			tw.tween_property(n, "scale", Vector3.ONE * 0.05, 0.16)
			tw.tween_callback(n.queue_free)
		_burst(n.global_position + Vector3(0, 0.6, 0), Color(0.42, 0.55, 0.25), 10, 2.5)

func _own_grow(at: Vector3) -> Node3D:
	var n := Node3D.new()
	world_root.add_child(n)
	n.global_position = at
	n.rotation.y = randf() * TAU
	var w := AnimeGear.weapon(OWN_REEDS)
	if not w.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = w["mesh"]
		mi.material_override = w["mat"]
		n.add_child(mi)
	n.scale = Vector3.ONE * 0.05
	n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_burst(at + Vector3(0, 0.4, 0), Color(0.42, 0.55, 0.25), 8, 2.0)
	Audio.play("dodge", at, -6.0, 0.7)
	return n

# ───── ПЛАЩ ПУСТОТЫ: вместо уворота шаг сквозь всё живое ─────

func _dodge(dir: Vector3) -> void:
	var was := dodge_t
	super(dir)
	var far := _lt_fx("blink")
	if far <= 0.0 or was > 0.0 or dodge_t <= 0.0 or swimming:
		return
	var a := player.global_position
	var to := _blink_to(a, dodge_dir, far)
	if to == Vector3.INF or Vector2(to.x - a.x, to.z - a.z).length() < 1.5:
		return   # некуда — обычный уворот
	_own_puff(a)
	player.global_position = to
	vel_y = 0.0
	fall_peak = to.y
	dodge_t = minf(dodge_t, 0.12)
	iframes = maxf(iframes, 0.25)
	_own_puff(to)

func _own_puff(p: Vector3) -> void:
	_ask_flash(p, 1.7, 0.35, VOID, 0.8, 0.9)
	_ask_motes(p, 1.2, 0.7, VOID)
	_burst(p, Color(0.16, 0.12, 0.28), 14, 3.0)

# ───── ЯНТАРЬ С ПУШИНКОЙ: выбранный друг ─────

func _own_pal(id: String) -> float:
	return _lt_fx("pal") if id == ask_last else 0.0

func _ask_every(id: String) -> float:
	return maxf(2.0, super(id) * (1.0 - minf(0.8, _own_pal(id))))

func _ask_dmg(f: Dictionary, k := 1.0) -> float:
	return super(f, k) * (1.0 + _own_pal(f["id"]))

# ───── ОРУЖИЕ ─────

func _own_foe(e: Dictionary) -> bool:
	return is_instance_valid(e.get("node")) and float(e["hp"]) > 0.0

func _own_strike(e: Dictionary, w: Dictionary, dmg: float) -> void:
	if not _own_foe(e):
		return
	if int(w.get("nap", 0)) > 0 and swing_count % int(w["nap"]) == 0 and is_instance_valid(_fr_root):
		_ask_hold(2, [e], 4.0, DREAM)
		e["nap"] = _t + _gf_hold(e, 4.0)
		_ask_motes((e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) * 0.6, 0), 1.2, 0.9, DREAM)
	if int(w.get("star", 0)) > 0 and swing_count % int(w["star"]) == 0 and _own_star_n != swing_count:
		_own_star_n = swing_count
		_own_star((e["node"] as Node3D).global_position, dmg)

# звезда падает туда, куда пришёлся удар
func _own_star(at: Vector3, dmg: float) -> void:
	var n := Node3D.new()
	world_root.add_child(n)
	n.global_position = at + Vector3(randf_range(-3.0, 3.0), 14.0, randf_range(-3.0, 3.0))
	AskFx.put(n, AskFx.ball(), AskFx.mat("shell", {"tint": Color(0.8, 0.75, 1.0), "core": 0.9, "glow": 2.0, "soft": 1.0, "show": 1.0}), Vector3.ZERO, Vector3.ONE * 0.4)
	_ask_trail(n, 0.45, 6.0, VOID)
	_ask_trail(n, 0.16, 9.0, Color.WHITE)
	var tw := n.create_tween()
	tw.tween_property(n, "global_position", at, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(n.queue_free)
	_own_soon.append([0.45, func() -> void:
		_ask_flash(at + Vector3(0, 0.7, 0), 3.4, 0.5, VOID, 1.0, 1.0, 1.4)
		_ask_ring(at, 3.4, 0.9, 0.6, VOID)
		Audio.play("boom", at, -3.0, 1.2)
		_blast(at + Vector3(0, 0.4, 0), dmg * 0.9, 3.4, Color(0.8, 0.75, 1.0))])

# удар по уснувшему от косы — как по спящему
func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0, elem := "") -> void:
	if float(e.get("nap", 0.0)) > _t:
		e.erase("nap")
		base *= CFG.hero_sleep_damage
	super(e, base, dir, push, stun, elem)

# стрела из смолы: враг прилип, но ещё огрызается
func _proj_effect(p: Dictionary, pos: Vector3, e: Dictionary) -> void:
	super(p, pos, e)
	if float(p.get("glue", 0.0)) > 0.0 and _own_foe(e) and is_instance_valid(_fr_root):
		_own_glue(e, float(p["glue"]))

func _own_glue(e: Dictionary, time: float) -> void:
	for q: Dictionary in _gf:
		if q.has("e") and int(q["k"]) == GF_ROOTS and is_same(q["e"], e):
			q["t"] = maxf(float(q["t"]), _gf_hold(e, time))   # ещё стрела — держит дольше
			return
	var t := _gf_hold(e, time)
	var p := (e["node"] as Node3D).global_position
	var box := _gf_body(e)
	var n := _ask_node(p)
	AskFx.resin(n, box.x, box.y)
	_gf_pop(n, maxf(0.1, t - 0.4))
	_gf.append({"k": GF_ROOTS, "t": t, "node": n, "e": e, "at": p, "hp": float(e["hp"]), "next": 0.2})
	_burst(p + Vector3(0, 0.5, 0), AMBER, 10, 2.5)
