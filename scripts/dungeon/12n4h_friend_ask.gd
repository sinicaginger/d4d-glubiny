extends "res://scripts/dungeon/12n4g_friend_tree.gd"
# ПОПРОСИТЬ ДРУГА: у каждого одно большое умение. Просят колесом на C или коротким нажатием C (13d_wheel.gd).
# В колесе друга выбирают (creatures.tres, ask_pick), короткое C просит выбранного.
# Кто что умеет — config/friend_trees/*.tres (FriendTreeDef.ask), ветки — 12n4g_friend_tree.gd, вид — scripts/common/ask_fx.gd и StrikeFx.
# Урон считается от лучшего оружия героя и как его собственный: потолок помощи друзей (12z5_gear.gd) сюда не относится.
# Умения, которые везут героя (волна, санки, шар, полёт, прыжок), ведёт _fr_lift_move — тот же вход, что у подъёма на скалу.
# Как добавить умение: новый номер в FriendTreeDef.ask и строка в _ask_go.

enum {AK_NO, AK_COMET, AK_UP, AK_FLASH, AK_FLY, AK_WAVE, AK_ICE, AK_SLED, AK_SPROUT, AK_RAM, AK_CLOUD, AK_BALL, AK_STORM, AK_BLINK, AK_LEAP}
const AK_RIDES := [AK_FLY, AK_WAVE, AK_SLED, AK_BALL, AK_LEAP]
const AK_LAND := [AK_UP, AK_FLY, AK_WAVE, AK_SLED, AK_SPROUT, AK_CLOUD, AK_BALL, AK_BLINK, AK_LEAP]     # только под небом
const AK_MANY := 14              # больше стольких врагов сразу не трогает

var ask_last := ""               # выбранный друг: его зовёт короткое C
var _ask_cd := {}                # id → сколько ещё отдыхает
var _ask_wait := {}              # попросили, пока друг занят делом на секунду: {id, t} — сделает, как освободится
var _ask_deny := {}              # id → сколько раз отказал: портрет слева вздрагивает (hud.gd)
var _ask_n := {}                 # id → сколько раз ещё можно, пока не отдыхает
var _ask_ride := {}              # везёт героя: {k, f, t, time, dir, …}
var _ask_up := 0.0               # насколько герой поднят на спине, м
var _ask_things: Array = []      # стоит в мире: {k, node, t, …} — росток, облако, гроза, льдины
var _ask_nodes: Array = []
var _ask_soon: Array = []        # [через сколько, Callable]
var _ask_ice_t := 0.0            # вода замерзает под ногами ещё столько
var _ask_ice_at := Vector3.INF
var _ask_run_t := 0.0
var _ask_run_v := 0.0
var _ask_glide := 0.0            # плавно спускается ещё столько
var _ask_soft := 0.0             # упадёт мягко

# ───── КОГО МОЖНО ПОПРОСИТЬ ─────

func _ask_def(id: String) -> FriendTreeDef:
	var t := _ftree(id) if _crd().asks and _crd().enabled else null
	return t if t != null and t.ask > 0 else null

# друзья рядом, у которых есть большое умение, в том порядке, в каком их брали с собой
func _ask_list() -> Array:
	var out: Array = []
	if _crd().asks:
		for id: String in _fr_ids():
			for f: Dictionary in _fr:
				if f["id"] == id and _ask_def(id) != null and is_instance_valid(f["node"]):
					out.append(f)
	return out

func _ask_left(id: String) -> int:
	return int(_ask_n.get(id, 1 + int(_ftree_sum(id, "twice"))))

func _ask_every(id: String) -> float:
	return maxf(2.0, _ask_def(id).every * _crd().ask_rest * (1.0 - clampf(_ftree_sum(id, "quick"), 0.0, 0.8)))

# 1 — готов, меньше — ещё отдыхает
func _ask_ready(id: String) -> float:
	return 1.0 if _ask_left(id) > 0 else 1.0 - clampf(float(_ask_cd.get(id, 0.0)) / _ask_every(id), 0.0, 1.0)

func _ask_no(f: Dictionary) -> String:
	var id: String = f["id"]
	if _fr_out(f):
		return "устал, " + tr(_fh_rest_word())
	if _ask_left(id) <= 0:
		return "ещё %d с" % ceili(float(_ask_cd.get(id, 0.0)))
	if driving or riding:
		return "не на ходу"
	if f.has("sit"):
		return "присел отдохнуть"
	if not _lift.is_empty() or not _ask_ride.is_empty() or f.has("ask"):
		return "ещё не закончили"
	if (climbing or rope_on or bool(get("wall_on"))) and _ask_def(id).ask in AK_LAND:
		return "не на скале"
	if not surface and _ask_def(id).ask in AK_LAND:
		return "нужно небо"
	if swimming and _ask_def(id).ask in [AK_SPROUT, AK_SLED, AK_CLOUD]:
		return "нужна земля"
	return ""

# в колесе только выбирают, делает короткое C
func _ask_picks() -> bool:
	return _crd().ask_pick and bool(call("_wheel_taps"))

# выбранный друг: он отзовётся на короткое C. Никого не выбирали — первый в команде
func _ask_who(list: Array) -> String:
	for f: Dictionary in list:
		if f["id"] == ask_last:
			return ask_last
	return list[0]["id"] if not list.is_empty() else ""

func _ask_pick(id: String) -> void:
	ask_last = id
	for f: Dictionary in _ask_list():
		if f["id"] == id:
			(f["node"] as CreatureLook).cheer = 0.6      # обрадовался, что выбрали
	Audio.play("ui_click", null, -8.0, 1.2)

func _ask_again() -> void:
	var id := _ask_who(_ask_list())
	if id != "":
		_ask_do(id)

func _prog_save(h: Dictionary) -> void:
	super(h)
	(h["friends"] as Dictionary)["ask"] = ask_last

func _prog_load(h: Dictionary) -> void:
	super(h)
	ask_last = String((h["friends"] as Dictionary).get("ask", "")) if h.get("friends") is Dictionary else ""

func _ask_do(id: String) -> void:
	_ask_wait = {}
	for f: Dictionary in _ask_list():
		if f["id"] != id or not _live():
			continue
		ask_last = id
		var no := _ask_no(f)
		if no != "":
			_popup(player.global_position + Vector3(0, 1.3, 0), "%s: %s" % [_cr_name(id), no], Color(0.85, 0.88, 1.0))
			Audio.play("ui_click", null, -14.0)
			_ask_deny[id] = int(_ask_deny.get(id, 0)) + 1
			return
		if f.has("gf") or f.has("roll"):      # сам бьёт или катится: это на секунду, просьба не теряется
			_ask_wait = {"id": id, "t": 2.0}
			return
		if not _ask_go(f):
			_ask_deny[id] = int(_ask_deny.get(id, 0)) + 1
			return
		_ask_n[id] = _ask_left(id) - 1
		if float(_ask_cd.get(id, 0.0)) <= 0.0:
			_ask_cd[id] = _ask_every(id)
		_ask_gifts(f)
		return

# ───── СКОЛЬКО ─────

func _ask_wide(f: Dictionary) -> float:
	return _ask_def(f["id"]).wide * (1.0 + _ftree_sum(f["id"], "wide"))

func _ask_far(f: Dictionary, what := "far") -> float:
	return _ask_def(f["id"]).far * (1.0 + _ftree_sum(f["id"], what))

func _ask_time(f: Dictionary, what := "long") -> float:
	return _ask_def(f["id"]).time * (1.0 + _ftree_sum(f["id"], what))

func _ask_speed(f: Dictionary) -> float:
	return _ask_def(f["id"]).speed * (1.0 + _ftree_sum(f["id"], "fast"))

func _ask_dmg(f: Dictionary, k := 1.0) -> float:
	var id: String = f["id"]
	return _fr_power() * _ask_def(id).power * (1.0 + _ftree_sum(id, "power")) * _cr_k(id) * _crd().ask_power * k

func _ask_col(f: Dictionary) -> Color:
	var e := (f["def"] as CreatureDef).element
	return [Color(0.95, 0.96, 1.0), Color(1.0, 0.72, 0.42), Color(0.6, 0.86, 1.0), Color(0.72, 0.95, 0.55), Color(0.78, 0.8, 1.0)][clampi(e, 0, 4)]

# спящих и не заметивших тоже
func _ask_foes(p: Vector3, r: float) -> Array:
	var out: Array = []
	for e: Dictionary in enemies:
		if not bool(e.get("under", false)) and float(e["hp"]) > 0.0 and is_instance_valid(e["node"]) and float(e.get("weak_t", 0.0)) <= _t \
				and (e["node"] as Node3D).global_position.distance_to(p) < r + float(e.get("rad", 0.4)):
			out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["node"] as Node3D).global_position.distance_squared_to(p) < (b["node"] as Node3D).global_position.distance_squared_to(p))
	return out.slice(0, AK_MANY)

func _ask_hit(f: Dictionary, e: Dictionary, dmg: float, dir: Vector3, push := 6.0) -> void:
	var id: String = f["id"]
	var el := (f["def"] as CreatureDef).element
	var pal: Variant = get("_gear_pal")
	if pal != null:
		set("_gear_pal", false)
	var stun := _ask_def(id).stun + _ftree_sum(id, "stun")
	var flat := Vector3(dir.x, 0, dir.z).normalized() if Vector2(dir.x, dir.z).length() > 0.02 else _look_flat()
	_hit_enemy(e, dmg * _el_k(el, e), flat, push, _gf_hold(e, stun), "")
	if pal != null:
		set("_gear_pal", pal)
	if not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0:
		return
	if _ftree_sum(id, "burn") > 0.0 and not _el_wet(e):
		e["burn_t"] = maxf(float(e["burn_t"]), _ftree_sum(id, "burn"))
	if _ftree_sum(id, "slow") > 0.0:
		e["slow_t"] = maxf(float(e["slow_t"]), _ftree_sum(id, "slow"))

# удар по кругу: бьёт всех в радиусе r от точки p
func _ask_blast(f: Dictionary, p: Vector3, r: float, k := 1.0, push := 8.0) -> void:
	for e: Dictionary in _ask_foes(p, r):
		_ask_hit(f, e, _ask_dmg(f, k), (e["node"] as Node3D).global_position - p, push)

# куда бить: враг впереди, иначе ближайший, иначе просто вперёд
func _ask_aim(far: float, none: float) -> Vector3:
	var p := player.global_position
	var best := Vector3.INF
	var bv := -INF
	for e: Dictionary in _ask_foes(p, far):
		var q := (e["node"] as Node3D).global_position
		var v := Vector3(q.x - p.x, 0, q.z - p.z)
		var s := v.normalized().dot(_look_flat()) * 8.0 - v.length() + (4.0 if bool(e["aggro"]) else 0.0)
		if s > bv:
			bv = s
			best = q
	return best if best != Vector3.INF else _fr_floor(p + _look_flat() * none)

# то, что ветка даёт сразу: лечение, щит, бег
func _ask_gifts(f: Dictionary) -> void:
	var id: String = f["id"]
	var p := player.global_position
	if _ftree_sum(id, "heal") > 0.0 and player_hp > 0.0:
		var was := player_hp
		player_hp = minf(max_hp, player_hp + max_hp * _ftree_sum(id, "heal"))
		if player_hp > was + 0.5:
			_popup(p + Vector3(0, 1.2, 0), "+%d" % roundi(player_hp - was), Color(0.7, 1.0, 0.75))
			_ask_motes(p, 1.0, 1.2, Color(0.75, 1.0, 0.8), 2)
	if _ftree_sum(id, "mend") > 0.0:
		for q: Dictionary in _fr:
			if cr_hp.has(q["id"]):
				var r: Dictionary = cr_hp[q["id"]]
				r["k"] = minf(1.0, float(r["k"]) + _ftree_sum(id, "mend"))
				if float(r["k"]) >= _crd().hp_back:
					r["out"] = false
	if _ftree_sum(id, "stam") > 0.0:
		stamina = MAX_STAMINA
	if _ftree_sum(id, "speed") > 0.0 and _ask_def(id).ask != AK_ICE:
		_ask_run_t = maxf(_ask_run_t, _ftree_sum(id, "speed"))
		_ask_run_v = 0.4
	if _ftree_sum(id, "shell") > 0.0 and _gf_shell.is_empty():
		_gf_shell = _gf_bubble(f["def"])
		_gf_shell["t"] = 10.0
		_gf_shell["wait"] = true      # не гаснет, пока спокойно

func _ask_run() -> float:
	return 1.0 + (_ask_run_v if _ask_run_t > 0.0 else 0.0)

func _gf_shell_tick(delta: float) -> void:
	if bool(_gf_shell.get("wait", false)):
		_gf_shell["calm"] = -delta
	super(delta)

# ───── СВЕТ ─────

func _ask_flash(p: Vector3, size: float, life: float, col: Color, ring := 0.6, needle := 0.6, haze := 1.0) -> void:
	if call("_sfx_on"):
		get("_sfx").flash(p, size, life, col.lerp(Color.WHITE, 0.35), randf() * 0.6 - 0.3, ring, needle, haze)

func _ask_ring(p: Vector3, r: float, tall := 0.7, life := 0.6, col := Color.WHITE) -> void:
	if call("_sfx_on"):
		get("_sfx").wave(_fr_floor(p) if p.y - _fr_floor(p).y < 3.0 else p, r, tall, life, col.lerp(Color.WHITE, 0.35))

func _ask_motes(p: Vector3, r: float, life: float, col: Color, mode := 1, k := 0.8) -> void:
	if call("_sfx_on"):
		get("_sfx").motes(Transform3D(Basis.IDENTITY, p), mode, r, k, life, col.lerp(Color.WHITE, 0.35), 0.08)

func _ask_trail(n: Node3D, width: float, length: float, col: Color) -> void:
	if call("_sfx_on"):
		get("_sfx").trail(n, width, length, col.lerp(Color.WHITE, 0.4))

# узел умения: уйдёт вместе с друзьями, даже если умение не доиграло
func _ask_node(at: Vector3) -> Node3D:
	var n := _gf_node(at)
	_ask_nodes = _ask_nodes.filter(func(x: Variant) -> bool: return is_instance_valid(x))
	_ask_nodes.append(n)
	return n

func _ask_later(t: float, act: Callable) -> void:
	_ask_soon.append([t, act])

# ───── ЧТО ДЕЛАЕТ ─────

# false — не вышло, отдых не тратится
func _ask_go(f: Dictionary) -> bool:
	var t := _ask_def(f["id"])
	var lk: CreatureLook = f["node"]
	var p := player.global_position
	var dir := _look_flat()
	var col := _ask_col(f)
	var ok := true
	match t.ask:
		AK_COMET: _ask_comet(f, _ask_aim(_ask_far(f), 7.0), 1.0)
		AK_UP: _ask_whirl_up(f)
		AK_FLASH: _ask_light(f)
		AK_ICE: _ask_freeze(f)
		AK_SPROUT: ok = _ask_grow(f)
		AK_RAM: _ask_ram(f, dir, 1.0, _ftree_sum(f["id"], "echo"))
		AK_CLOUD: _ask_wool(f)
		AK_STORM: _ask_storm(f)
		AK_BLINK: ok = _ask_blink(f)
		_: _ask_mount(f, dir)
	if not ok:
		_popup(p + Vector3(0, 1.3, 0), "%s: здесь не выйдет" % _cr_name(f["id"]), Color(0.85, 0.88, 1.0))
		return false
	lk.cheer = 1.0
	_cr_cry(f["def"], lk.global_position, -2.0, 1.15)
	if t.cry != "":
		_popup(lk.global_position + Vector3(0, lk.top + 0.35, 0), t.cry, col.lerp(Color.WHITE, 0.4))
	return true

# КОМЕТА: взлетает и падает на врага
func _ask_comet(f: Dictionary, at: Vector3, k: float, up := 9.0) -> void:
	var lk: CreatureLook = f["node"]
	var from := lk.global_position
	var top := from.lerp(at, 0.45) + Vector3(0, up, 0)
	var root := _ask_node(from)
	var m := AskFx.mat("shell", {"tint": Color(1.0, 0.7, 0.35), "core": 0.1, "glow": 1.1, "soft": 1.0, "show": 0.0})
	AskFx.put(root, AskFx.ball(), m, Vector3.ZERO, Vector3.ONE * maxf(0.7, lk.top * 1.1))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.65, 0.3)
	l.omni_range = 9.0
	l.light_energy = 0.0
	root.add_child(l)
	_ask_trail(root, 0.5, 5.0, _ask_col(f))
	_ask_trail(root, 0.2, 8.0, Color.WHITE)
	Audio.play("jump", from, 0.0, 0.8)
	f["ask"] = {"t": 0.0, "fn": func(q: Dictionary, delta: float) -> bool:
		q["t"] = float(q["t"]) + delta
		var s := float(q["t"])
		var x := clampf(s / 0.5, 0.0, 1.0)
		var y := clampf((s - 0.62) / 0.24, 0.0, 1.0)
		var goal := _fr_floor(at)
		lk.global_position = from.lerp(top, 1.0 - pow(1.0 - x, 2.0)) if y <= 0.0 else top.lerp(goal, y * y)
		lk.rotation.x = lerpf(0.5, -1.2, y) if y > 0.0 else 0.5 * x
		lk.step(delta, 0.0)
		m.set_shader_parameter("show", x)
		l.light_energy = 3.0 * x
		root.global_position = lk.global_position + Vector3(0, lk.top * 0.5, 0)
		if y < 1.0:
			return true
		lk.rotation.x = 0.0
		AskFx.show(root, m, 0.0, 0.2, true)
		var r := _ask_wide(f)
		_ask_flash(goal + Vector3(0, 0.8, 0), r * 1.1, 0.5, Color(1.0, 0.75, 0.45), 1.0, 1.0, 1.6)
		_ask_flash(goal + Vector3(0, 0.8, 0), r * 0.5, 0.28, Color.WHITE, 0.0, 1.0)
		_ask_ring(goal, r, 1.0, 0.7, Color(1.0, 0.8, 0.5))
		_ask_motes(goal + Vector3(0, 0.4, 0), r * 0.9, 1.1, Color(1.0, 0.7, 0.35), 1, 1.0)
		Audio.play("crate", goal, 3.0, 0.5)
		shake = maxf(shake, 0.35)
		_ask_blast(f, goal, r, k, 9.0)
		var e := _ftree_sum(f["id"], "echo")
		if e > 0.0 and up > 6.0:
			_ask_comet.call_deferred(f, _ask_aim(_ask_far(f), 5.0), e, 5.0)
		return false}

# ВОСХОДЯЩИЙ ВИХРЬ: подкидывает героя
func _ask_whirl_up(f: Dictionary) -> void:
	var p := player.global_position
	var r := _ask_wide(f)
	var h := _ask_far(f, "high")
	var base := _fr_floor(p) if p.y - _fr_floor(p).y < 3.0 else p - Vector3(0, 1.0, 0)
	var root := _ask_node(base)
	var m := AskFx.swirl(root, minf(2.4, r * 0.5), h * 0.8, Color(1.0, 0.86, 0.62))
	AskFx.show(root, m, 1.0, 0.2)
	_ask_later(0.9, func() -> void:
		if is_instance_valid(root):
			AskFx.show(root, m, 0.0, 0.6, true))
	_ask_ring(base, r, 0.8, 0.7, Color(1.0, 0.86, 0.6))
	_ask_motes(base + Vector3(0, 0.3, 0), 1.6, 1.4, Color(1.0, 0.86, 0.6), 2, 1.0)
	_ask_launch(h)
	_ask_blast(f, base, r, 1.0, 10.0)
	_ask_glide = maxf(_ask_glide, _ftree_sum(f["id"], "glide"))
	Audio.play("flap", p, 2.0, 0.7)

func _ask_launch(h: float) -> void:
	swimming = false
	vel_y = sqrt(2.0 * CFG.gravity * h)
	jump_buf = 0.0
	coyote = 0.0
	fall_peak = player.global_position.y
	_ask_soft = 0.4

# ВСПЫШКА: все вокруг слепнут
func _ask_light(f: Dictionary) -> void:
	var lk: CreatureLook = f["node"]
	var p := lk.global_position + Vector3(0, lk.top * 0.8, 0)
	var r := _ask_wide(f)
	_ask_flash(p, r * 0.6, 0.9, Color(1.0, 0.93, 0.75), 0.7, 1.0, 1.0)
	_ask_flash(p, r * 0.35, 0.4, Color.WHITE, 0.0, 1.0)
	_ask_ring(p, r, 1.4, 0.9, Color(1.0, 0.95, 0.8))
	_ask_motes(p, r * 0.6, 1.6, Color(1.0, 0.92, 0.7), 1, 1.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.92, 0.75)
	l.omni_range = r * 1.8
	l.light_energy = 9.0
	_fr_root.add_child(l)
	l.global_position = p + Vector3(0, 1.0, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 1.4)
	tw.tween_callback(l.queue_free)
	Audio.play("friend_zap", p, 0.0, 0.5)
	for e: Dictionary in _ask_foes(p, r):
		var dark := _is_night() and surface or e.has("night") or bool(e.get("dread", false))
		_ask_hit(f, e, _ask_dmg(f, 2.0 if dark else 1.0), (e["node"] as Node3D).global_position - p, 2.0)
		if is_instance_valid(e["node"]) and float(e["hp"]) > 0.0:
			e["stun"] = maxf(float(e["stun"]), _gf_hold(e, _ask_time(f)))
			e["state"] = "chase"
			e["token"] = false
			_popup((e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) + 0.4, 0), "ослеп", Color(1.0, 0.95, 0.75))

# ЛЕДЯНАЯ ДОРОГА: всех вокруг во льды, вода держит
func _ask_freeze(f: Dictionary) -> void:
	var p := player.global_position
	var r := _ask_wide(f)
	var who := _ask_foes(p, r)
	_ask_ring(p, r, 1.0, 0.8, Color(0.75, 0.93, 1.0))
	_ask_flash(p + Vector3(0, 0.2, 0), r * 0.7, 0.6, Color(0.75, 0.93, 1.0), 0.8, 0.3)
	_ask_motes(p, r * 0.8, 1.6, Color(0.8, 0.95, 1.0), 2, 1.0)
	Audio.play("friend_zap", p, -2.0, 1.5)
	for e: Dictionary in who:
		_ask_hit(f, e, _ask_dmg(f, 0.5), (e["node"] as Node3D).global_position - p, 0.0)
	var time := 3.0 * (1.0 + _ftree_sum(f["id"], "freeze"))
	_ask_hold(0, who, time, Color.WHITE)
	var k := _ftree_sum(f["id"], "echo")
	if k > 0.0:
		_ask_later(time * 0.9, func() -> void:
			for e: Dictionary in who:
				if is_instance_valid(e["node"]) and float(e["hp"]) > 0.0:
					var at := (e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) * 0.5, 0)
					_ask_flash(at, 1.4, 0.35, Color(0.8, 0.95, 1.0))
					_ask_motes(at, 1.4, 0.8, Color(0.8, 0.95, 1.0))
					Audio.play("block", at, -4.0, 1.5)
					_ask_hit(f, e, _ask_dmg(f, k), at - player.global_position, 3.0))
	_ask_ice_t = _ask_time(f)
	_ask_ice_at = Vector3.INF
	if _ftree_sum(f["id"], "speed") > 0.0:
		_ask_run_t = _ask_ice_t
		_ask_run_v = 0.35

func _ask_ice_on() -> bool:
	return _ask_ice_t > 0.0

func _ask_hold(k: int, who: Array, time: float, col: Color) -> void:
	for e: Dictionary in who:
		if not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0:
			continue
		var kind: int = [GF_ICE, GF_ROOTS, GF_SLEEP][k]
		if _gf.any(func(q: Dictionary) -> bool: return q.has("e") and int(q["k"]) == kind and is_same(q["e"], e)):
			continue
		var t := _gf_hold(e, time)
		var p := (e["node"] as Node3D).global_position
		var box := _gf_body(e)
		var n := _ask_node(p)
		AskFx.hold(n, k, box.x, box.y, col)
		if k == 2:
			n.global_position = p + Vector3(0, 0.15, 0)
		_gf_pop(n, maxf(0.1, t - 0.4))
		_gf.append({"k": kind, "t": t, "node": n, "e": e, "at": p, "hp": float(e["hp"]), "next": 0.2})

# РОСТОК: поднимает на листе
func _ask_grow(f: Dictionary) -> bool:
	var p := player.global_position
	var base := _fr_floor(p)
	if p.y - base.y > 2.5:
		return false
	var h := _ask_far(f, "high")
	var up := _lift_ray(p, p + Vector3(0, h + 2.0, 0))
	if not up.is_empty():
		h = float(up["position"].y) - base.y - 2.2
	if h < 2.0:
		return false
	for q: Dictionary in _ask_things:
		if int(q["k"]) == AK_SPROUT:
			q["t"] = minf(float(q["t"]), 0.0)
	var d: CreatureDef = f["def"]
	var root := _ask_node(base)
	AskFx.sprout(root, h, 1.7, Color(0.5, 0.78, 0.36).lerp(d.accent, 0.25))
	root.scale = Vector3(0.5, 0.03, 0.5)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 1.6
	cy.height = 0.24
	cs.shape = cy
	body.add_child(cs)
	_fr_root.add_child(body)
	body.global_position = base + Vector3(0, h - 0.1, 0)
	body.process_mode = Node.PROCESS_MODE_INHERIT
	cs.disabled = true
	_ask_things.append({"k": AK_SPROUT, "node": root, "body": body, "t": _ask_time(f, "stay") + 1.0, "top": base.y + h, "base": base})
	_ask_ride = {"k": AK_SPROUT, "f": f, "t": 0.0, "time": 0.35 + h * 0.07, "root": root, "from": base.y, "h": h, "x": p.x, "z": p.z, "shape": cs}
	var r := _ask_wide(f)
	_ask_ring(base, r, 0.8, 0.8, Color(0.8, 1.0, 0.7))
	_ask_motes(base + Vector3(0, 0.3, 0), r * 0.5, 1.3, Color(0.8, 1.0, 0.65), 2, 1.0)
	Audio.play("rope_throw", base, 2.0, 0.6)
	_ask_blast(f, base, r, 1.0, 5.0)
	if _ftree_sum(f["id"], "root") > 0.0:
		_ask_hold(1, _ask_foes(base, r), _ftree_sum(f["id"], "root"), Color(0.5, 0.78, 0.36))
	return true

# ТАРАН: друг пробегает насквозь
func _ask_ram(f: Dictionary, dir: Vector3, k: float, echo: float) -> void:
	var lk: CreatureLook = f["node"]
	var a := _fr_floor(player.global_position + dir * 0.9)
	if not _fr_can(a):
		a = lk.global_position
	var far := _ask_far(f)
	var hit: Array = []
	lk.global_position = a
	_ask_trail(lk, 1.0, 5.0, _ask_col(f))
	Audio.play("crate", a, 0.0, 0.7)
	f["ask"] = {"t": 0.0, "go": 0.0, "fn": func(q: Dictionary, delta: float) -> bool:
		q["t"] = float(q["t"]) + delta
		var step := minf(24.0 * minf(1.0, float(q["t"]) * 6.0 + 0.3) * delta, far - float(q["go"]))
		var to := _fr_floor(lk.global_position + dir * step)
		var stop := not _fr_can(to) or to.y - lk.global_position.y > 1.2 or float(q["go"]) >= far - 0.05
		var wall := _lift_ray(lk.global_position + Vector3(0, 0.6, 0), lk.global_position + Vector3(0, 0.6, 0) + dir * 1.0)
		_ask_break(lk.global_position + dir * 0.8, 1.6)
		if not wall.is_empty() and absf((wall["normal"] as Vector3).y) < 0.6:
			stop = true
			_ask_flash(wall["position"], 1.4, 0.3, _ask_col(f))
			shake = maxf(shake, 0.25)
		if not stop:
			lk.global_position = to
			q["go"] = float(q["go"]) + step
		lk.rotation = Vector3(-0.28, atan2(-dir.x, -dir.z), 0)
		lk.step(delta, 14.0)
		if fmod(float(q["t"]), 0.09) < delta:
			_ask_motes(to + Vector3(0, 0.2, 0), 0.9, 0.6, Color(0.95, 0.9, 0.8), 1, 0.35)
		for e: Dictionary in _ask_foes(lk.global_position, _ask_wide(f)):
			if not hit.any(func(h: Dictionary) -> bool: return is_same(h, e)):
				hit.append(e)
				var side := (e["node"] as Node3D).global_position - lk.global_position
				_ask_hit(f, e, _ask_dmg(f, k), dir + side.normalized() * 0.8, 12.0)
				_ask_flash((e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) * 0.5, 0), 1.6, 0.3, _ask_col(f), 0.7, 1.0)
				shake = maxf(shake, 0.2)
				_hitstop(0.04)
		if not stop:
			return true
		lk.rotation.x = 0.0
		_ask_ring(lk.global_position, 2.2, 0.6, 0.5, _ask_col(f))
		if echo > 0.0:
			_ask_ram_back.call_deferred(f, -dir, echo)
		return false}

func _ask_ram_back(f: Dictionary, dir: Vector3, k: float) -> void:
	if not is_instance_valid(f["node"]) or f.has("ask"):
		return
	_ask_ram(f, dir, k, 0.0)

# хлам и брёвна вдребезги (12z9b_scrap.gd, 12z9b_logs.gd). Ворота и жилы не трогает: для них кирка
func _ask_break(p: Vector3, r: float) -> void:
	for kind: Array in [["scraps", "_scr_hit", "o"], ["logs", "_log_hit", ""]]:
		var list: Variant = get(kind[0])
		if not list is Array:
			continue
		for s: Dictionary in (list as Array).duplicate():
			var n: Variant = s.get("node")
			if not is_instance_valid(n) or float(s.get("left", 0.0)) <= 0.0:
				continue
			var at := (n as Node3D).global_position
			if Vector2(at.x - p.x, at.z - p.z).length() < r + (Vector2(s["half"].x, s["half"].z).length() * 0.7 if s.get("half") is Vector3 else 0.6) and absf(at.y - p.y) < 2.5:
				call(kind[1], s, at, 99.0)

# ОБЛАКО: подпрыгнуть на нём, а врагов усыпить
func _ask_wool(f: Dictionary) -> void:
	var p := player.global_position
	var at := _fr_floor(p + _look_flat() * 2.6)
	if not _fr_can(at) or absf(at.y - p.y + 0.9) > 2.5:
		at = _fr_floor(p)
	var root := _ask_node(at + Vector3(0, 0.55, 0))
	var d: CreatureDef = f["def"]
	var m := AskFx.cloud(root, 1.9, Color(1.0, 0.98, 0.96), Color(0.86, 0.84, 0.96).lerp(d.accent, 0.1))
	root.scale = Vector3.ONE * 0.1
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ask_things.append({"k": AK_CLOUD, "node": root, "mat": m, "t": _ask_time(f, "stay"), "h": _ask_far(f, "high"), "cd": 0.3, "at": at})
	var r := _ask_wide(f)
	_ask_ring(at, r, 0.7, 0.9, Color(1.0, 0.97, 1.0))
	_ask_motes(at + Vector3(0, 0.5, 0), r * 0.7, 1.6, Color(1.0, 0.97, 1.0), 2, 0.8)
	_ask_hold(2, _ask_foes(at, r), 6.0 * (1.0 + _ftree_sum(f["id"], "long")), Color.WHITE)
	Audio.play("flap", at, 0.0, 0.8)

# ГРОЗА: молнии по всем впереди
func _ask_storm(f: Dictionary) -> void:
	var at := _ask_aim(_ask_far(f), 6.0)
	var root := _ask_node(_fr_floor(at) + Vector3(0, 5.6, 0))
	var r := _ask_wide(f)
	var m := AskFx.cloud(root, r * 0.55, Color(0.72, 0.74, 0.86), Color(0.4, 0.42, 0.58), 0.8)
	m.set_shader_parameter("show", 0.0)
	AskFx.show(root, m, 0.95, 0.35)
	root.scale = Vector3(1.3, 0.8, 1.3)
	_ask_ring(at, r, 0.6, 0.9, Color(0.85, 0.87, 1.0))
	_ask_things.append({"k": AK_STORM, "node": root, "mat": m, "t": _ask_time(f) + 0.4, "next": 0.45, "f": f, "r": r, "at": _fr_floor(at)})

func _ask_bolt(f: Dictionary, from: Vector3, to: Vector3) -> void:
	for i in 2:
		SPARK.shoot(_fr_root, from + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), to, (f["def"] as CreatureDef).glow.lerp(Color.WHITE, 0.4))
	_ask_flash(to + Vector3(0, 0.3, 0), 2.0, 0.3, _ask_col(f), 0.7, 1.0)
	_ask_ring(to, 1.6, 0.5, 0.45, _ask_col(f))
	Audio.play("friend_zap", to, 0.0, randf_range(0.7, 0.95))
	shake = maxf(shake, 0.14)

# докуда можно перескочить по земле: мимо врагов, но не сквозь стены и не на скалу. INF — некуда
func _blink_to(a: Vector3, dir: Vector3, far: float) -> Vector3:
	var last := Vector3.INF
	var prev := a
	var r := 0.5
	while r <= far:
		var q := _fr_floor(Vector3(a.x, 0, a.z) + dir * r + Vector3(0, prev.y, 0)) + Vector3(0, 0.95, 0)
		var c := _cell_of(q)
		if not _inb(c.x, c.y):
			break
		var wet := pool_map.size() > 0 and pool_map[_idx(c.x, c.y)] == 1 and q.y - 0.95 < float(liquid_lvl.get(c, -99.0)) - 0.3
		if wet:
			q.y = float(liquid_lvl[c]) + 0.95
		if q.y - prev.y > 1.3 or not _lift_ray(prev + Vector3(0, 0.3, 0), q + Vector3(0, 0.3, 0)).is_empty():
			break
		prev = q
		if not wet and _walk(c):
			last = q
		r += 0.5
	return last

# ПРЫЖОК МОЛНИЕЙ: миг — и ты впереди
func _ask_blink(f: Dictionary) -> bool:
	var a := player.global_position
	var dir := _look_flat()
	var last := _blink_to(a, dir, _ask_far(f))
	if last == Vector3.INF or Vector2(last.x - a.x, last.z - a.z).length() < 2.0:
		return false
	var glow := (f["def"] as CreatureDef).glow.lerp(Color.WHITE, 0.4)
	for i in 3:
		SPARK.shoot(_fr_root, a + Vector3(0, -0.3 + 0.4 * i, 0), last + Vector3(0, -0.3 + 0.4 * i, 0), glow)
	_ask_flash(a, 1.8, 0.35, _ask_col(f), 0.8, 1.0)
	_ask_flash(last, 2.4, 0.45, _ask_col(f), 0.8, 1.0)
	_ask_ring(last, 2.6, 0.7, 0.6, _ask_col(f))
	_ask_motes(last, 1.6, 0.8, _ask_col(f))
	Audio.play("friend_zap", last, 2.0, 0.9)
	var hit: Array = []
	var w := _ask_wide(f)
	for e: Dictionary in enemies.duplicate():
		if float(e["hp"]) <= 0.0 or not is_instance_valid(e["node"]) or bool(e.get("under", false)):
			continue
		var ep := (e["node"] as Node3D).global_position
		if ep.distance_to(Geometry3D.get_closest_point_to_segment(ep, a - Vector3(0, 0.9, 0), last - Vector3(0, 0.9, 0))) < w + float(e.get("rad", 0.4)):
			hit.append(e)
	player.global_position = last
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = last.y
	iframes = maxf(iframes, 0.5)
	(f["node"] as CreatureLook).global_position = _fr_floor(last + _look_flat().cross(Vector3.UP) * 1.2)
	for e: Dictionary in hit.slice(0, AK_MANY):
		_ask_hit(f, e, _ask_dmg(f), dir, 4.0)
		_fr_shock(a, e)
	var k := _ftree_sum(f["id"], "echo")
	if k > 0.0:
		_ask_later(0.2, func() -> void:
			var c := player.global_position
			_ask_ring(c, 5.0, 1.0, 0.6, _ask_col(f))
			_ask_flash(c, 4.0, 0.4, _ask_col(f), 1.0, 0.6)
			Audio.play("friend_zap", c, 0.0, 0.6)
			_ask_blast(f, c, 4.5, k, 8.0))
	return true

# ───── ВЕЗЁТ ГЕРОЯ: полёт, волна, санки, шар, прыжок ─────

func _ask_mount(f: Dictionary, dir: Vector3) -> void:
	var t := _ask_def(f["id"])
	var lk: CreatureLook = f["node"]
	var p := player.global_position
	_ask_ride = {"k": t.ask, "f": f, "t": 0.0, "time": maxf(0.6, _ask_time(f)), "dir": dir, "vy": 0.0, "hit": {}, "slow": 0.0, "next": 0.2, "spd": _ask_speed(f), "at": p, "y0": p.y}
	sitting = false
	swimming = false
	match t.ask:
		AK_WAVE:
			var root := _ask_node(p)
			root.rotation.y = atan2(-dir.x, -dir.z)
			var m := AskFx.wave(root, _ask_wide(f), 1.55, (f["def"] as CreatureDef).coat.lerp(Color(0.5, 0.8, 0.97), 0.6))
			AskFx.show(root, m, 1.0, 0.25)
			_ask_ride.merge({"root": root, "mat": m})
			Audio.play("splash", p, 3.0, 0.8)
		AK_FLY:
			_ask_trail(lk, 0.7, 7.0, Color(0.85, 0.85, 1.0))
			_ask_motes(p, 1.6, 1.2, _ask_col(f))
			Audio.play("flap", p, 1.0, 0.8)
		AK_LEAP:
			var far := _ask_far(f)
			var vy := sqrt(2.0 * CFG.gravity * (2.0 + far * 0.09))      # дуга: выше деревца, чтобы пролететь над камнями
			_ask_ride["vy"] = vy
			_ask_ride["time"] = 2.0 * vy / CFG.gravity
			_ask_ride["spd"] = far * CFG.gravity / (2.0 * vy)
			_ask_ring(p, _ask_wide(f), 0.9, 0.6, Color.WHITE)
			_ask_motes(p, 1.5, 0.9, Color.WHITE, 1, 0.8)
			_ask_trail(lk, 0.9, 8.0, Color.WHITE)
			_ask_blast(f, p, _ask_wide(f), 1.0, 13.0)
			Audio.play("flap", p, 3.0, 0.6)
		AK_BALL:
			if AnimeBeast.friend_on(f["def"]) and AnimeBeast.is_grown(f["def"]):
				var root := _ask_node(p)
				var m := AskFx.mat("shell", {"tint": _ask_col(f).lerp(Color.WHITE, 0.5), "core": 0.16, "glow": 0.35, "show": 0.0})
				AskFx.put(root, AskFx.ball(), m)
				AskFx.show(root, m, 1.0, 0.3)
				_ask_ride["root"] = root
				_ask_ride["mat"] = m
			_ask_ring(p, 2.0, 0.5, 0.5, _ask_col(f))
			Audio.play("jump", p, 0.0, 0.7)
		AK_SLED:
			_ask_motes(p, 1.4, 0.8, Color.WHITE)
			Audio.play("jump", p)

func _ferry_up() -> float:
	return maxf(_ask_up, super())

func _ask_stand() -> bool:
	return _ask_up > 0.0 and int(_ask_ride.get("k", 0)) in [AK_WAVE, AK_BALL]

func _fr_lift_move(delta: float) -> bool:
	if not _ask_ride.is_empty():
		_ask_ride_tick(delta)
		return true
	if _ask_glide > 0.0:
		_ask_glide -= delta
		if player.is_on_floor() and vel_y <= 0.0 or swimming:
			_ask_glide = 0.0
		elif vel_y < -3.2:
			vel_y = move_toward(vel_y, -3.2, CFG.gravity * 3.0 * delta)
	if _ask_soft > 0.0:
		fall_peak = player.global_position.y
		if player.is_on_floor() or swimming:
			_ask_soft -= delta
	return super(delta)

# пол под точкой: земля, вода, то, что построено
func _ask_floor(p: Vector3) -> float:
	var y := _fr_floor(p).y
	var c := _cell_of(p)
	if _inb(c.x, c.y) and pool_map.size() > 0 and pool_map[_idx(c.x, c.y)] == 1:
		y = maxf(y, float(liquid_lvl.get(c, y)))
	var hit := _lift_ray(p + Vector3(0, 0.4, 0), p - Vector3(0, 4.0, 0))
	return maxf(y, float(hit["position"].y)) if not hit.is_empty() else y

func _ask_ride_end() -> void:
	var g := _ask_ride
	_ask_ride = {}
	_ask_up = 0.0
	_ask_soft = 0.4
	iframes = 0.5
	fall_peak = player.global_position.y
	vel_y = maxf(-1.0, float(g.get("vy", 0.0)))
	if g.has("shape"):
		return
	if g.has("root") and is_instance_valid(g["root"]):
		AskFx.show(g["root"], g["mat"], 0.0, 0.45, true)
	var f: Dictionary = g["f"]
	if is_instance_valid(f["node"]):
		var lk: CreatureLook = f["node"]
		var yaw := lk.rotation.y
		lk.scale = Vector3.ONE
		lk.rotation = Vector3(0, yaw, 0)
		lk.global_position = _fr_floor(player.global_position)
	var id: String = f["id"]
	if int(g["k"]) in [AK_FLY, AK_LEAP]:
		_ask_glide = maxf(_ask_glide, maxf(1.5 if int(g["k"]) == AK_FLY else 0.0, _ftree_sum(id, "glide")))
	if int(g["k"]) == AK_LEAP and _ftree_sum(id, "echo") > 0.0:
		_ask_ring(player.global_position, _ask_wide(f), 0.9, 0.6, Color.WHITE)
		_ask_blast(f, player.global_position, _ask_wide(f), _ftree_sum(id, "echo"), 12.0)
	if int(g["k"]) == AK_WAVE and _ftree_sum(id, "echo") > 0.0:
		_ask_wave_next(f, g["dir"], _ftree_sum(id, "echo"))

# вторая волна катится дальше сама
func _ask_wave_next(f: Dictionary, dir: Vector3, k: float) -> void:
	var root := _ask_node(player.global_position - dir * 1.5)
	root.rotation.y = atan2(-dir.x, -dir.z)
	var m := AskFx.wave(root, _ask_wide(f), 1.5, (f["def"] as CreatureDef).coat.lerp(Color(0.5, 0.8, 0.97), 0.6))
	AskFx.show(root, m, 1.0, 0.25)
	_ask_things.append({"k": AK_WAVE, "node": root, "mat": m, "t": 1.0, "f": f, "dir": dir, "mul": k, "hit": {}})
	Audio.play("splash", root.global_position, 2.0, 0.9)

func _ask_ride_tick(delta: float) -> void:
	var g := _ask_ride
	var f: Dictionary = g["f"]
	g["t"] = float(g["t"]) + delta
	fall_peak = player.global_position.y
	if not is_instance_valid(f["node"]) or not _live():
		_ask_ride_end()
		return
	iframes = 6.0            # меньше пяти герой мигает, как раненый
	if int(g["k"]) == AK_SPROUT:
		_ask_rise(g)
		return
	var k := int(g["k"])
	var lk: CreatureLook = f["node"]
	var p := player.global_position
	var t := float(g["t"])
	# куда смотришь — туда и едет; A и D подруливают, S — слезть
	var turn := (1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0)
	var want := _look_flat().rotated(Vector3.UP, -turn * 0.8)
	var dir: Vector3 = g["dir"]
	if k != AK_LEAP:
		var yaw := lerp_angle(atan2(-dir.x, -dir.z), atan2(-want.x, -want.z), 1.0 - exp(-(5.0 if k == AK_FLY else 3.6) * delta))
		dir = Vector3(-sin(yaw), 0, -cos(yaw))
		g["dir"] = dir
	var spd := float(g["spd"]) * smoothstep(0.0, 0.25, t + 0.08)
	var fl := _ask_floor(p - Vector3(0, 0.5, 0))
	var ahead := _ask_floor(p + dir * 1.1)
	var over := p.y - 0.95 - fl
	var vy := 0.0
	match k:
		AK_FLY:
			var see := maxf(ahead, _ask_floor(p + dir * 4.0 + Vector3(0, 3.0, 0)))
			var h := 4.2 * smoothstep(0.0, 0.7, t)
			vy = clampf((minf(maxf(fl, see), float(g["y0"]) + 14.0) + h - (p.y - 0.95)) * 3.2, -7.0, 8.5)
		AK_LEAP:
			g["vy"] = float(g["vy"]) - CFG.gravity * delta
			vy = float(g["vy"])
		_:
			var hop := 0.0 if ahead - fl > 1.5 else maxf(0.0, ahead - fl)
			if k == AK_BALL and jump_buf > 0.0 and over < 0.5:
				g["vy"] = sqrt(2.0 * CFG.gravity * 3.2)
				Audio.play("jump", p, 0.0, 0.8)
			if k == AK_SLED:      # с горки быстрее, в горку медленнее
				var slope := clampf((fl - ahead) / 1.1, -0.6, 0.8)
				g["spd"] = clampf(lerpf(float(g["spd"]), _ask_speed(f) * (1.0 + slope * 0.7), delta * 2.0), 4.0, 26.0)
			if float(g["vy"]) > 0.0 or over > 0.5:
				g["vy"] = float(g["vy"]) - CFG.gravity * delta
				vy = float(g["vy"])
			else:
				g["vy"] = 0.0
				vy = clampf((fl + hop - (p.y - 0.98)) * 12.0, -16.0, 14.0)
	jump_buf = 0.0
	player.velocity = dir * spd + Vector3(0, vy, 0)
	player.move_and_slide()
	var go := player.global_position - p
	var real := Vector2(go.x, go.z).length()
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-12.0 * delta))
	fall_peak = player.global_position.y
	# упёрся
	g["slow"] = float(g["slow"]) + delta if real < spd * delta * 0.3 and t > 0.3 else 0.0
	_ask_carry(g, lk, dir, real, delta)
	_ask_plough(g, f, dir, delta)
	var stop := t >= float(g["time"]) or float(g["slow"]) > 0.2 or t > 0.4 and Input.is_physical_key_pressed(KEY_S)
	if k == AK_FLY and t > 0.5 and Input.is_physical_key_pressed(KEY_SPACE):
		stop = true
	if k == AK_LEAP:
		stop = float(g["slow"]) > 0.1 or float(g["vy"]) < 0.0 and (over < 0.15 or player.is_on_floor()) or t > float(g["time"]) + 1.2 or t >= float(g["time"]) * 0.55 and _ftree_sum(f["id"], "glide") > 0.0
	if k == AK_BALL and stop and float(g["vy"]) != 0.0 and t < float(g["time"]) + 1.5 and float(g["slow"]) <= 0.2:
		stop = false
	if stop:
		_ask_ride_end()

# где друг и насколько поднят герой
func _ask_carry(g: Dictionary, lk: CreatureLook, dir: Vector3, real: float, delta: float) -> void:
	var p := player.global_position
	var feet := p - Vector3(0, 0.95, 0)
	var yaw := atan2(-dir.x, -dir.z)
	var up := 0.0
	var v := real / maxf(delta, 0.001)
	match int(g["k"]):
		AK_WAVE:
			up = 1.3
			var root: Node3D = g["root"]
			root.global_position = feet - dir * 0.35
			root.rotation.y = yaw
			lk.global_position = feet + dir.cross(Vector3.UP) * 1.25 + Vector3(0, 0.9 + 0.1 * sin(_t * 6.0), 0) + dir * 0.1
			lk.rotation = Vector3(0.12, yaw, 0.1 * sin(_t * 4.0))
			lk.swim(delta, 4.0)
			g["next"] = float(g["next"]) - delta
			if float(g["next"]) <= 0.0:
				g["next"] = 0.14
				_ask_motes(feet + dir * 1.2 + Vector3(0, 0.5, 0), 1.6, 0.7, Color(0.85, 0.96, 1.0), 1, 0.4)
		AK_SLED:
			up = lk.back_y() * 0.72
			lk.global_position = feet
			lk.rotation = Vector3(clampf(-player.velocity.y / maxf(4.0, v) * -0.5, -0.5, 0.5), yaw, 0)
			lk.thrill = 1.0
			lk.step(delta, 0.0)
			g["next"] = float(g["next"]) - delta
			if float(g["next"]) <= 0.0:
				g["next"] = 0.12
				_ask_motes(feet - dir * 0.6 + Vector3(0, 0.15, 0), 0.8, 0.7, Color.WHITE, 1, 0.35)
		AK_BALL:
			var big := maxf(1.2, _ask_wide(g["f"]) * 0.72) * smoothstep(0.0, 0.3, float(g["t"]))
			var r := maxf(0.2, lk.top * 0.5)
			var s := lerpf(1.0, big / r, smoothstep(0.0, 0.3, float(g["t"])))
			up = r * s * 1.72
			g["roll"] = float(g.get("roll", 0.0)) - real / (r * s)
			if g.has("root"):      # взрослый зверь не круглый: бежит внутри шара, а не кувыркается
				var hop := absf(sin(float(g["roll"]) * 0.8)) * 0.12 * big
				(g["root"] as Node3D).global_position = feet + Vector3(0, big * 0.94, 0)
				(g["root"] as Node3D).scale = Vector3.ONE * maxf(0.05, big)
				lk.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s * 0.66), feet + Vector3(0, big * 0.22 + hop, 0))
				up = big * 1.76
				lk.thrill = 1.0
				lk.step(delta, 6.0)
			else:
				var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, float(g["roll"]))
				lk.global_transform = Transform3D(bs.scaled(Vector3.ONE * s), feet + Vector3(0, r * s, 0) - bs * Vector3(0, r * s, 0))
			g["next"] = float(g["next"]) - delta
			if float(g["next"]) <= 0.0:
				g["next"] = 0.16
				_ask_motes(feet - dir * 0.4 + Vector3(0, 0.1, 0), 0.9, 0.6, Color(1.0, 0.98, 0.9), 1, 0.25)
		AK_LEAP when AnimeBeast.friend_on(g["f"]["def"]) and AnimeBeast.is_grown(g["f"]["def"]):      # взрослый зверь несёт на спине, а не над головой
			up = lk.back_y() * 0.56      # спина ниже головы и паруса, герой сидит позади паруса
			lk.global_position = feet + dir * 0.35
			lk.rotation = Vector3(clampf(player.velocity.y * 0.04, -0.4, 0.4), yaw, 0)
			lk.thrill = 1.0
			lk.step(delta, 6.0)
		AK_FLY, AK_LEAP:
			lk.global_position = feet + Vector3(0, 2.0, 0) - dir * 0.15
			lk.rotation = Vector3(0.1, yaw, 0)
			lk.thrill = 1.0
			lk.step(delta, 6.0)
			if int(g["k"]) == AK_FLY:
				g["next"] = float(g["next"]) - delta
				if float(g["next"]) <= 0.0:
					g["next"] = 0.4
					_ask_motes(feet + Vector3(0, 1.6, 0), 0.8, 1.2, _ask_col(g["f"]), 1, 0.3)
					if _ftree_sum(g["f"]["id"], "rain") > 0.0:
						_ask_star(g["f"])
	_ask_up = move_toward(_ask_up, up, delta * 9.0)

# сбивает всех на пути
func _ask_plough(g: Dictionary, f: Dictionary, dir: Vector3, _delta: float) -> void:
	if int(g["k"]) in [AK_FLY, AK_LEAP]:
		return
	var p := player.global_position - Vector3(0, 0.6, 0) + dir * 0.7
	for e: Dictionary in _ask_foes(p, _ask_wide(f)):
		var key := (e["node"] as Node).get_instance_id()
		if float((g["hit"] as Dictionary).get(key, -9.0)) > _t - 1.2:
			continue
		g["hit"][key] = _t
		var side := (e["node"] as Node3D).global_position - p
		side.y = 0.0
		_ask_hit(f, e, _ask_dmg(f), dir * 1.2 + side.normalized(), 13.0)
		_ask_flash((e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) * 0.5, 0), 1.5, 0.3, _ask_col(f), 0.7, 0.8)
		shake = maxf(shake, 0.15)

# звезда с полёта
func _ask_star(f: Dictionary) -> void:
	var p := player.global_position
	var near := _ask_foes(p - Vector3(0, 3.0, 0), 7.0 * (1.0 + _ftree_sum(f["id"], "wide")))
	if near.is_empty():
		return
	var e: Dictionary = near[randi() % near.size()]
	var n := _ask_node(p + Vector3(0, 1.4, 0))
	var m := AskFx.mat("shell", {"tint": Color(0.9, 0.88, 1.0), "core": 0.6, "glow": 1.6, "soft": 1.0})
	AskFx.put(n, AskFx.ball(), m, Vector3.ZERO, Vector3.ONE * 0.13)
	_ask_trail(n, 0.22, 3.5, Color(0.9, 0.9, 1.0))
	var to := (e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) * 0.5, 0)
	var tw := n.create_tween()
	tw.tween_property(n, "global_position", to, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		n.queue_free()
		_ask_flash(to, 1.5, 0.35, Color(0.9, 0.9, 1.0), 0.6, 1.0)
		_ask_motes(to, 1.0, 0.7, Color(0.9, 0.9, 1.0), 1, 0.4)
		if is_instance_valid(e["node"]) and float(e["hp"]) > 0.0:
			_ask_hit(f, e, _ask_dmg(f, 0.6 * _ftree_sum(f["id"], "rain")), to - p, 3.0))

# росток тянется вверх вместе с героем
func _ask_rise(g: Dictionary) -> void:
	var k := clampf(float(g["t"]) / float(g["time"]), 0.0, 1.0)
	var s := 1.0 - pow(1.0 - k, 3.0)
	if is_instance_valid(g["root"]):
		(g["root"] as Node3D).scale = Vector3(lerpf(0.5, 1.0, s), maxf(0.03, s), lerpf(0.5, 1.0, s))
	player.global_position = Vector3(g["x"], float(g["from"]) + float(g["h"]) * s + 0.97, g["z"])
	player.velocity = Vector3.ZERO
	vel_y = 0.0
	fall_peak = player.global_position.y
	if k >= 1.0:
		if is_instance_valid(g["shape"]):
			(g["shape"] as CollisionShape3D).disabled = false
		_ask_ride_end()

# ───── ДРУГ ЗАНЯТ ─────

func _fr_live(f: Dictionary, i: int, delta: float) -> void:
	if f.has("ask"):
		_fr_always(f, delta)
		f["vel"] = Vector3.ZERO
		f["stuck"] = 0.0
		var q: Dictionary = f["ask"]
		if not (q["fn"] as Callable).call(q, delta) and is_same(f.get("ask"), q):
			f.erase("ask")
		return
	if not _ask_ride.is_empty() and is_same(_ask_ride["f"], f) and int(_ask_ride["k"]) != AK_SPROUT:
		_fr_always(f, delta)
		f["vel"] = Vector3.ZERO
		f["stuck"] = 0.0
		return
	super(f, i, delta)

# ───── КАЖДЫЙ КАДР ─────

func _fr_tick(delta: float) -> void:
	super(delta)
	if not _live():
		if not _ask_ride.is_empty():
			_ask_ride_end()
		return
	for id: String in _ask_cd.keys():
		_ask_cd[id] = float(_ask_cd[id]) - delta
		if float(_ask_cd[id]) <= 0.0:
			_ask_cd.erase(id)
			_ask_n.erase(id)
	if not _ask_wait.is_empty():
		_ask_wait["t"] = float(_ask_wait["t"]) - delta
		var who := String(_ask_wait["id"])
		for f: Dictionary in _fr:
			if f["id"] == who and not f.has("gf") and not f.has("roll"):
				_ask_do(who)
				break
		if not _ask_wait.is_empty() and float(_ask_wait["t"]) <= 0.0:
			_ask_wait = {}
	_ask_run_t = maxf(0.0, _ask_run_t - delta)
	for i in range(_ask_soon.size() - 1, -1, -1):
		_ask_soon[i][0] = float(_ask_soon[i][0]) - delta
		if float(_ask_soon[i][0]) <= 0.0:
			var act: Callable = _ask_soon[i][1]
			_ask_soon.remove_at(i)
			act.call()
	for i in range(_ask_things.size() - 1, -1, -1):
		if not _ask_thing(_ask_things[i], delta):
			_ask_things.remove_at(i)
	if _ask_ice_t > 0.0:
		_ask_ice_t -= delta
		_ask_ice()

func _ask_thing(q: Dictionary, delta: float) -> bool:
	if not is_instance_valid(q["node"]):
		return false
	var n: Node3D = q["node"]
	q["t"] = float(q["t"]) - delta
	var p := player.global_position
	match int(q["k"]):
		AK_SPROUT:
			# с листа можно спрыгнуть куда угодно
			if p.y > float(q["top"]) + 0.5 and Vector2(p.x - n.global_position.x, p.z - n.global_position.z).length() < 3.0:
				_ask_soft = 0.4
			if float(q["t"]) <= 0.0:
				_gf_free(q["body"])
				if Vanish.on():
					Vanish.melt(n, 1.0)
				else:
					var tw := n.create_tween()
					tw.tween_property(n, "scale", Vector3(0.4, 0.02, 0.4), 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
					tw.tween_callback(n.queue_free)
				_ask_motes(Vector3(n.global_position.x, q["top"], n.global_position.z), 1.5, 1.2, Color(0.8, 1.0, 0.65))
				return false
		AK_CLOUD:
			q["cd"] = float(q["cd"]) - delta
			var c := n.global_position
			var feet := p.y - 0.95 - c.y
			if float(q["cd"]) <= 0.0 and _ask_ride.is_empty() and not riding and not driving and vel_y < 1.0 and Vector2(p.x - c.x, p.z - c.z).length() < 2.0 and feet > -0.9 and feet < 0.75 + maxf(0.0, -vel_y * delta * 1.5):
				q["cd"] = 0.4
				_ask_launch(float(q["h"]))
				n.scale = Vector3(1.2, 0.45, 1.2)
				n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
				_ask_ring(q["at"], 2.6, 0.6, 0.6, Color.WHITE)
				_ask_motes(c + Vector3(0, 0.4, 0), 1.5, 1.0, Color.WHITE)
				Audio.play("flap", c, 1.0, 1.1)
			if float(q["t"]) <= 0.0:
				AskFx.show(n, q["mat"], 0.0, 0.7, true)
				return false
		AK_STORM:
			q["next"] = float(q["next"]) - delta
			if float(q["next"]) <= 0.0 and float(q["t"]) > 0.3:
				q["next"] = 0.3
				var f: Dictionary = q["f"]
				var near := _ask_foes(q["at"], float(q["r"]))
				var from := n.global_position + Vector3(randf_range(-1.5, 1.5), -0.4, randf_range(-1.5, 1.5))
				if near.is_empty():
					var a := randf() * TAU
					_ask_bolt(f, from, _fr_floor((q["at"] as Vector3) + Vector3(cos(a), 0, sin(a)) * randf() * float(q["r"]) * 0.8))
				else:
					q["i"] = int(q.get("i", -1)) + 1
					var e: Dictionary = near[int(q["i"]) % near.size()]
					var to := (e["node"] as Node3D).global_position
					_ask_bolt(f, from, to)
					_ask_hit(f, e, _ask_dmg(f), to - p, 3.0)
					_fr_shock(from, e)
			if float(q["t"]) <= 0.0:
				AskFx.show(n, q["mat"], 0.0, 0.6, true)
				return false
		AK_WAVE:
			var f: Dictionary = q["f"]
			var dir: Vector3 = q["dir"]
			var to := n.global_position + dir * 15.0 * delta
			to.y = lerpf(n.global_position.y, _ask_floor(to), 1.0 - exp(-14.0 * delta))
			n.global_position = to
			for e: Dictionary in _ask_foes(to, _ask_wide(f)):
				var key := (e["node"] as Node).get_instance_id()
				if not (q["hit"] as Dictionary).has(key):
					q["hit"][key] = true
					_ask_hit(f, e, _ask_dmg(f, q["mul"]), dir, 12.0)
			if float(q["t"]) <= 0.0:
				AskFx.show(n, q["mat"], 0.0, 0.4, true)
				return false
	return true

# льдины ложатся под ноги, пока герой идёт по воде
func _ask_ice() -> void:
	var p := player.global_position
	var c := _cell_of(p)
	if not surface or driving or riding or not _inb(c.x, c.y) or pool_map.is_empty() or pool_map[_idx(c.x, c.y)] != 1:
		return
	var y := float(liquid_lvl.get(c, -99.0))
	if absf(p.y - 0.9 - y) > 1.2 or _fr_floor(p).y > y - 0.1:
		return
	var at := Vector3(p.x, y + 0.05, p.z)
	if _ask_ice_at != Vector3.INF and at.distance_to(_ask_ice_at) < 0.8:
		return
	_ask_ice_at = at
	var v := Vector3(player.velocity.x, 0, player.velocity.z)
	var n := _ask_node(at + v.normalized() * minf(0.9, v.length() * 0.15) + Vector3(0, randf() * 0.02, 0))
	n.rotation.y = randf() * TAU
	var m := AskFx.mat("ice", {"seed": randf() * 50.0, "show": 0.15})
	AskFx.put(n, AskFx.disc(), m, Vector3.ZERO, Vector3.ONE * randf_range(1.5, 1.9))
	AskFx.show(n, m, 1.0, 0.3)
	_ask_motes(n.global_position, 1.1, 0.7, Color(0.85, 0.96, 1.0), 2, 0.2)
	_ask_later(5.0, func() -> void:
		if is_instance_valid(n):
			AskFx.show(n, m, 0.0, 1.2, true))

func _fr_clear() -> void:
	super()
	if not _ask_ride.is_empty():
		_ask_ride = {}
		iframes = minf(iframes, 0.5)
	_ask_up = 0.0
	for q: Dictionary in _ask_things:
		_gf_free(q["node"])
		_gf_free(q.get("body"))
	for n: Variant in _ask_nodes:
		_gf_free(n)
	_ask_nodes.clear()
	_ask_things.clear()
	_ask_soon.clear()
	_ask_cd.clear()
	_ask_n.clear()
	_ask_wait = {}
	_ask_ice_t = 0.0
	_ask_run_t = 0.0
	_ask_glide = 0.0
	_ask_soft = 0.0

func _fr_bars() -> Array:
	var out := super()
	var list := _ask_list()
	var last := _ask_who(list)
	for f: Dictionary in out:
		for q: Dictionary in list:
			if q["id"] != f["id"]:
				continue
			f["ask"] = _ask_ready(f["id"])
			f["can"] = _ask_no(q) == ""
			f["deny"] = int(_ask_deny.get(f["id"], 0))
			f["tap"] = _crd().ask_tap and f["id"] == last
	return out
