extends "res://scripts/dungeon/12n4e_friend_spark.gd"
# СВОЯ СПОСОБНОСТЬ У КАЖДОГО ДРУГА: делает сам, когда на героя напали, раз в gift_every секунд. Кнопок нет.
# Какая — поле gift у вида (config/creatures/*.tres), галочка — creatures.tres → gifts. У Молнёнка сверх цепного разряда (zap, chain) — грозовой шар, его галочка отдельная: storm_ball.
# Всё собрано из кубиков. Что идёт сейчас — в списке _gf, движение самого друга (мячик, прыжок, бег по кругу) — в f["gf"].

enum {GF_NO, GF_BALL, GF_ROOTS, GF_BUBBLE, GF_SLAM, GF_FLIES, GF_CLOUD, GF_WHIRL, GF_ICE, GF_GUST, GF_SNOW, GF_SLEEP, GF_RING, GF_STORM}
const GF_NAME := ["", "катится мячиком и сбивает врагов с ног", "растит корни, они держат врагов на месте", "надувает пузырь, он примет удар за тебя", "прыгает и бьёт оземь: все рядом оглушены", "выпускает светлячков, они летят во врагов", "зовёт тучу, из неё бьют молнии", "поднимает вихрь и стягивает врагов в кучу", "вмораживает врагов в лёд", "порывом ветра отбрасывает врагов и подгоняет тебя", "кидается снежками, от них враги медленнее", "усыпляет врагов, пока их не тронут", "рисует вокруг врагов огненное кольцо", "окружает тебя грозовым шаром: бьёт током тех, кто рядом, и притягивает вещи"]
const GF_CRY := ["", "мячик!", "корни!", "пузырь!", "бух!", "светлячки!", "туча!", "вихрь!", "замри!", "порыв!", "снежки!", "баю-бай…", "кольцо!", "гроза!"]
const GF_FAR := 9.0              # ближе этого враг должен быть к другу, м
const GF_CLOUD_UP := 3.3         # туча висит над врагом, м
const GF_MANY := 5               # больше стольких врагов сразу не держит

var _gf: Array = []              # {k, t, node, …}
var _gf_shots: Array = []        # {node, e, from, t, time, up, hit}
var _gf_shell := {}              # шар на герое, один за раз — пузырь или грозовой: {k, node, mat, drops, t — сколько ещё может держаться, calm — сколько уже спокойно, show}
var _gf_mats := {}
var _gf_box: Mesh

func _gf_text(k: CreatureDef) -> String:
	return "Умеет: " + GF_NAME[k.gift] if _crd().gifts and _gf_can(k) else ""

func _gf_can(k: CreatureDef) -> bool:
	return k.gift > 0 and (k.gift != GF_STORM or _crd().storm_ball)

# какой он на вид: x — половина ширины, y — рост. Поле h у врага бывает больше самой модели
func _gf_body(e: Dictionary) -> Vector2:
	if not e.has("gf_body"):
		var en: Node3D = e["node"]
		var w := 0.0
		var h := 0.0
		for m: MeshInstance3D in en.find_children("*", "MeshInstance3D", true, false):
			if m.mesh == null or not m.is_visible_in_tree():
				continue
			var b := (en.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
			h = maxf(h, b.end.y)
			w = maxf(w, maxf(b.size.x, b.size.z) * 0.5)
		var own := Vector2(maxf(0.35, float(e.get("rad", 0.4))), float(e["h"]))
		e["gf_body"] = Vector2(clampf(w, 0.3, own.x * 3.0), clampf(h, 0.4, own.y)) if h > 0.2 else own
	return e["gf_body"]

# ───── КУБИКИ ─────

func _gf_mat(col: Color, glow: bool) -> StandardMaterial3D:
	var key := [col, glow]
	if not _gf_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.9
		if col.a < 0.99:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow:
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = 1.6
		_gf_mats[key] = m
	return _gf_mats[key]

func _gf_cube(root: Node3D, at: Vector3, size: Vector3, col: Color, glow := false) -> MeshInstance3D:
	if _gf_box == null:
		_gf_box = AnimeBuild.small(Vector3.ONE, 0.22)
	var mi := MeshInstance3D.new()
	mi.mesh = _gf_box
	mi.material_override = _gf_mat(col, glow)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if col.a > 0.99 and not glow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.position = at
	mi.scale = size
	return mi

func _gf_node(at: Vector3) -> Node3D:
	var n := Node3D.new()
	_fr_root.add_child(n)
	n.global_position = at
	return n

# вырос, постоял и ушёл
func _gf_pop(n: Node3D, stay: float) -> void:
	var s := n.scale
	n.scale = s * 0.05
	var tw := n.create_tween()
	tw.tween_property(n, "scale", s, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(stay)
	if Vanish.on():
		tw.tween_callback(Vanish.melt.bind(n, 0.5))
		return
	tw.tween_property(n, "scale", s * 0.05, 0.25)
	tw.tween_callback(n.queue_free)

# ───── КОГО И КОГДА ─────

func _gf_foes(p: Vector3, r: float) -> Array:
	var out: Array = []
	for e: Dictionary in enemies:
		if bool(e["aggro"]) and not bool(e.get("under", false)) and not bool(e.get("dormant", false)) and float(e["hp"]) > 0.0 and is_instance_valid(e["node"]) \
				and float(e.get("weak_t", 0.0)) <= _t and (e["node"] as Node3D).global_position.distance_to(p) < r:
			out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["node"] as Node3D).global_position.distance_squared_to(p) < (b["node"] as Node3D).global_position.distance_squared_to(p))
	return out.slice(0, GF_MANY)

# больших и упрямых держит меньше
func _gf_hold(e: Dictionary, t: float) -> float:
	return t * (1.0 - clampf(float(e.get("poise", 0.0)), 0.0, 1.0) * 0.75)

func _fr_live(f: Dictionary, i: int, delta: float) -> void:
	if f.has("gf"):
		_fr_always(f, delta)
		_gf_move(f, delta)
		return
	super(f, i, delta)
	var d: CreatureDef = f["def"]
	if not _gf_can(d) or _fr_out(f) or not _crd().gifts or not _crd().fight or driving or riding or swimming or not _ferry.is_empty() or not _lift.is_empty():
		return
	var lk: CreatureLook = f["node"]
	var e := _fr_foe(lk.position)
	if e.is_empty():
		f["gcd"] = minf(float(f.get("gcd", 2.0)), d.gift_every)
		return
	f["gcd"] = float(f.get("gcd", randf_range(0.6, 2.5))) - delta
	if float(f["gcd"]) > 0.0 or (e["node"] as Node3D).global_position.distance_to(lk.position) > GF_FAR:
		return
	if d.gift == GF_BUBBLE and (not _gf_shell.is_empty() or not _gf_threat()):
		return
	if d.gift == GF_STORM and (not _gf_shell.is_empty() or _gf_foes(player.global_position, GF_STORM_NEAR).is_empty()):
		return
	f["gcd"] = d.gift_every * randf_range(0.9, 1.15)
	_gf_cast(f, e)

func _gf_cast(f: Dictionary, e: Dictionary) -> void:
	var lk: CreatureLook = f["node"]
	var d: CreatureDef = f["def"]
	var ep := (e["node"] as Node3D).global_position
	var pw := d.gift_power * _cr_k(f["id"])
	var dmg := _fr_power() * 0.5 * pw
	var v := Vector3(ep.x - lk.position.x, 0, ep.z - lk.position.z)
	var dir := v.normalized() if v.length() > 0.05 else _look_flat()
	lk.rotation.y = atan2(-dir.x, -dir.z)
	lk.cheer = 0.6
	_cr_cry(d, lk.position, -3.0, 1.2)
	_popup(lk.position + Vector3(0, lk.top + 0.35, 0), GF_CRY[d.gift], d.accent.lightened(0.35))
	match d.gift:
		GF_BALL:
			f["gf"] = {"k": GF_BALL, "t": 0.0, "time": clampf((v.length() + 3.5) / 9.0, 0.6, 1.3), "a": lk.position, "b": lk.position + dir * (v.length() + 3.5), "hit": [], "dmg": dmg}
		GF_SLAM:
			f["gf"] = {"k": GF_SLAM, "t": 0.0, "time": 0.65, "a": lk.position, "b": ep - dir * 0.8, "dmg": dmg, "pw": pw}
		GF_RING:
			f["gf"] = {"k": GF_RING, "t": 0.0, "time": 1.3, "c": ep, "n": 0, "a0": atan2(-dir.x, -dir.z), "pw": pw, "root": _gf_node(_fr_floor(ep))}
		GF_ROOTS:
			_gf_keep(GF_ROOTS, _gf_foes(ep, 4.5), 2.8 * pw, d)
			for o: Dictionary in _gf_foes(ep, 4.5):
				_hit_enemy(o, dmg * 0.4, dir, 0.0, 0.0, "")
		GF_ICE:
			for o: Dictionary in _gf_foes(ep, 4.5):
				_hit_enemy(o, dmg * 0.5 * _el_k(2, o), dir, 0.0, 0.0, "ice")
			_gf_keep(GF_ICE, _gf_foes(ep, 4.5), 2.4 * pw, d)
		GF_SLEEP:
			_gf_keep(GF_SLEEP, _gf_foes(ep, 6.0), 4.5 * pw, d)
		GF_BUBBLE:
			_gf_shell = _gf_bubble(d)
			_gf_shell["t"] = GF_SHELL_T * pw
		GF_STORM:
			_gf_shell = _gf_storm(d)
			_gf_shell.merge({"t": GF_STORM_T * pw, "f": f, "dmg": dmg * 0.6})
		GF_FLIES:
			for i in 6:
				_gf_shot(f, GF_FLIES, 0.12 * i, dmg * 0.45)
		GF_SNOW:
			for i in 5:
				_gf_shot(f, GF_SNOW, 0.16 * i, dmg * 0.5)
		GF_CLOUD:
			var n := _gf_node(ep + Vector3(0, GF_CLOUD_UP, 0))
			for q: Array in [[0, 0, 0, 1.5, 0.7, 1.2], [-0.8, -0.1, 0.1, 1.0, 0.55, 0.9], [0.85, -0.05, -0.1, 1.0, 0.6, 0.9], [0.2, 0.35, 0.1, 0.9, 0.5, 0.8], [-0.3, 0.25, -0.35, 0.8, 0.5, 0.7], [0.3, -0.05, 0.6, 0.8, 0.45, 0.6], [-0.4, -0.1, -0.65, 0.8, 0.4, 0.6]]:
				_gf_cube(n, Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), d.belly.darkened(0.12) if float(q[1]) >= 0.2 else d.stripe)
			_gf_pop(n, 2.6)
			_gf.append({"k": GF_CLOUD, "t": 2.7, "next": 0.45, "node": n, "e": e, "f": f, "dmg": dmg * 0.8})
		GF_WHIRL:
			var n := _gf_node(_fr_floor(ep))
			for i in 84:
				var h := float(i / 2) / 41.0
				var a := h * 17.0 + PI * float(i % 2)
				_gf_cube(n, Vector3(cos(a), 0, sin(a)) * (0.35 + h * 1.5) + Vector3(0, 0.15 + h * 3.0, 0), Vector3.ONE * randf_range(0.14, 0.3), [d.coat, d.stripe, d.belly][i % 3])
			_gf_pop(n, 2.1)
			_gf.append({"k": GF_WHIRL, "t": 2.3, "next": 0.3, "node": n, "dmg": dmg * 0.3, "r": 6.5})
		GF_GUST:
			_gf_gust(d, pw, dmg)

# ───── ДЕРЖАТ НА МЕСТЕ: корни, лёд, сон ─────

func _gf_keep(k: int, who: Array, time: float, d: CreatureDef) -> void:
	for e: Dictionary in who:
		if _gf.any(func(q: Dictionary) -> bool: return q.has("e") and int(q["k"]) == k and is_same(q["e"], e)):
			continue
		var t := _gf_hold(e, time)
		var p := (e["node"] as Node3D).global_position
		var n := _gf_node(p)
		var box := _gf_body(e)
		var h := box.y
		var w := box.x
		match k:
			GF_ROOTS:
				for i in 7:
					var a := i * TAU / 7.0 + randf() * 0.4
					var b := _gf_node(p)
					b.reparent(n)
					b.rotation = Vector3(0, a, 0)
					var up := h * randf_range(0.55, 0.95)
					for j in 5:       # стебель гнётся внутрь, наверху листок
						var y := float(j) / 4.0
						_gf_cube(b, Vector3(0, y * up, (w + 0.35) * (1.0 - 0.55 * y * y)), Vector3(0.17 - 0.06 * y, up / 4.0 + 0.04, 0.17 - 0.06 * y), Color(0.38, 0.27, 0.16).lerp(d.accent, y))
					_gf_cube(b, Vector3(0.12, up + 0.08, (w + 0.35) * 0.45), Vector3(0.36, 0.1, 0.24), d.accent.lightened(0.15))
			GF_ICE:
				_gf_cube(n, Vector3(0, h * 0.5, 0), Vector3(w * 1.85, h * 1.05, w * 1.85), Color(0.62, 0.88, 1.0, 0.42))
				for i in 7:
					var a := i * TAU / 7.0
					var s := _gf_cube(n, Vector3(cos(a), 0, sin(a)) * w * 1.15 + Vector3(0, h * 0.22, 0), Vector3(0.22, h * randf_range(0.5, 0.9), 0.22), Color(0.75, 0.94, 1.0, 0.8))
					s.rotation = Vector3(sin(a) * 0.3, a, -cos(a) * 0.3)
				_burst(p + Vector3(0, h * 0.5, 0), Color(0.8, 0.95, 1.0), 12, 3.0)
			GF_SLEEP:
				for i in 6:
					var a := i * TAU / 6.0
					_gf_cube(n, Vector3(cos(a), 0, sin(a)) * (w + 0.3) + Vector3(0, 0.12 + 0.1 * (i % 2), 0), Vector3(0.5, 0.32, 0.5), Color(0.97, 0.96, 1.0))
				_gf_cube(n, Vector3(0, h + 0.35, 0), Vector3(0.6, 0.3, 0.45), Color(0.97, 0.96, 1.0))
				_gf_cube(n, Vector3(0.28, h + 0.28, 0.05), Vector3(0.35, 0.24, 0.35), Color(0.9, 0.9, 1.0))
		_gf_pop(n, maxf(0.1, t - 0.4))
		_gf.append({"k": k, "t": t, "node": n, "e": e, "at": p, "hp": float(e["hp"]), "next": 0.2})

func _gf_tick(q: Dictionary, delta: float) -> bool:
	q["t"] = float(q["t"]) - delta
	var k := int(q["k"])
	var n: Variant = q.get("node")
	if float(q["t"]) <= 0.0:
		return false
	q["next"] = float(q.get("next", 9.0)) - delta
	var beat := float(q["next"]) <= 0.0
	match k:
		GF_ROOTS, GF_ICE, GF_SLEEP:
			var e: Dictionary = q["e"]
			if not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0:
				_gf_free(n)
				return false
			var en: Node3D = e["node"]
			e["vel"] = Vector3.ZERO
			if k == GF_ROOTS:      # стоит, но огрызается
				en.global_position = Vector3(q["at"].x, en.global_position.y, q["at"].z)
				return true
			e["stun"] = maxf(float(e["stun"]), 0.12)
			e["state"] = "chase"
			en.global_position = Vector3(q["at"].x, en.global_position.y, q["at"].z)
			if k == GF_SLEEP:
				if float(e["hp"]) < float(q["hp"]) - 0.01:      # тронули — проснулся
					e["stun"] = 0.0
					_popup(en.global_position + Vector3(0, float(e["h"]) + 0.3, 0), "проснулся", Color(0.8, 0.8, 0.95))
					_gf_free(n)
					return false
				if beat:
					q["next"] = 0.9
					_popup(en.global_position + Vector3(0.2, float(e["h"]) + 0.5, 0), "z z z", Color(0.86, 0.86, 1.0))
		GF_CLOUD:
			var e: Dictionary = q["e"]
			if not is_instance_valid(n) or not is_instance_valid(q["f"]["node"]):
				return false
			var cn: Node3D = n
			var near := _gf_foes(cn.global_position - Vector3(0, GF_CLOUD_UP, 0), 5.0)
			if (not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0) and not near.is_empty():
				q["e"] = near[0]
				e = near[0]
			if is_instance_valid(e["node"]):
				var to := (e["node"] as Node3D).global_position + Vector3(0, GF_CLOUD_UP, 0)
				cn.global_position = cn.global_position.move_toward(to, delta * 4.0)
			if beat and not near.is_empty():
				q["next"] = 0.5
				var o: Dictionary = near[randi() % near.size()]
				var at := (o["node"] as Node3D).global_position + Vector3(0, float(o["h"]) * 0.5, 0)
				var from := cn.global_position - Vector3(0, 0.3, 0)
				SPARK.shoot(_fr_root, from, at, (q["f"]["def"] as CreatureDef).glow)
				Audio.play("friend_zap", at)
				_burst(at, ELEM["bolt"], 8, 4.0)
				_hit_enemy(o, float(q["dmg"]) * _el_k(4, o), _look_flat(), 0.5, 0.4, "bolt")
				_fr_shock(from, o)
		GF_WHIRL:
			if not is_instance_valid(n):
				return false
			var wn: Node3D = n
			wn.rotation.y += delta * 9.0
			var who := _gf_foes(wn.global_position, q["r"])
			for e: Dictionary in who:
				var en: Node3D = e["node"]
				var v := Vector3(wn.global_position.x - en.global_position.x, 0, wn.global_position.z - en.global_position.z)
				var soft := _gf_hold(e, 1.0)
				# кружит вокруг середины, друг в друга не влезают: иначе физика расшвыряет их далеко
				var go := v.normalized() * clampf((v.length() - 1.2) * 2.5, -2.0, 5.5) + v.normalized().cross(Vector3.UP) * 3.0
				for o: Dictionary in who:
					var w := en.global_position - (o["node"] as Node3D).global_position
					w.y = 0.0
					if not is_same(o, e) and w.length() < 1.3:
						go += (w.normalized() if w.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, float(en.get_instance_id() % 6))) * 4.0
				e["vel"] = go * soft
				if soft > 0.5:
					e["stun"] = maxf(float(e["stun"]), 0.12)
				if beat:
					e["hp"] = float(e["hp"]) - float(q["dmg"])
					_flash_enemy(e)
			if beat:
				q["next"] = 0.5
		GF_RING:
			if not is_instance_valid(n):
				return false
			var rn: Node3D = n
			var rk := clampf(float(q["t"]) / (FIRE_DIE if Vanish.on() else 0.5), 0.0, 1.0)
			_flame_life(rn, rk)
			(q["light"] as OmniLight3D).light_energy = 1.8 * rk + 0.3 * rk * sin(_t * 19.0)
			for e: Dictionary in _gf_foes(rn.global_position, GF_RING_R + 0.7):
				if _el_foe(e) != 1 and not _el_wet(e):
					e["burn_t"] = maxf(float(e["burn_t"]), 1.2)
	return true

func _gf_free(n: Variant) -> void:
	if is_instance_valid(n):
		(n as Node).queue_free()

# ───── ДВИГАЕТСЯ САМ: мячик, прыжок, огненный круг ─────

const GF_RING_R := 2.4

func _gf_move(f: Dictionary, delta: float) -> void:
	var g: Dictionary = f["gf"]
	var lk: CreatureLook = f["node"]
	g["t"] = float(g["t"]) + delta
	var k := clampf(float(g["t"]) / float(g["time"]), 0.0, 1.0)
	f["vel"] = Vector3.ZERO
	f["stuck"] = 0.0
	var stop := k >= 1.0
	match int(g["k"]):
		GF_BALL:
			var v: Vector3 = g["b"] - g["a"]
			var p := _fr_floor((g["a"] as Vector3).lerp(g["b"], 1.0 - pow(1.0 - k, 1.6)))
			if not _fr_can(p):
				p = _fr_floor(lk.position)
				stop = true
			var r := maxf(0.3, lk.top * 0.45)
			var yaw := atan2(-v.x, -v.z)
			var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -k * v.length() / r)
			lk.step(delta, 0.0)
			lk.basis = bs
			lk.position = p + Vector3(0, r + absf(sin(k * PI * 3.0)) * 0.35 * (1.0 - k), 0) - bs * Vector3(0, r, 0)
			if randf() < delta * 25.0:
				_burst(p + Vector3(0, 0.15, 0), Color(0.75, 0.85, 0.5), 2, 1.6)
			for e: Dictionary in _gf_foes(p, 1.3 + _fr_wide(f)):
				if not (g["hit"] as Array).any(func(h: Dictionary) -> bool: return is_same(h, e)):
					(g["hit"] as Array).append(e)
					var side := ((e["node"] as Node3D).global_position - p) + v.normalized()
					side.y = 0.0
					_hit_enemy(e, float(g["dmg"]), side.normalized(), 9.0, 1.3, "")
					shake = maxf(shake, 0.08)
			if stop:
				lk.position = p
				lk.rotation = Vector3(0, yaw, 0)
		GF_SLAM:
			var p: Vector3 = (g["a"] as Vector3).lerp(g["b"], k)
			p = _fr_floor(p) if _fr_can(p) else lk.position
			lk.step(delta, 0.0)
			lk.position = Vector3(p.x, p.y + 11.0 * k * (1.0 - k), p.z)
			lk.rotation.x = -0.5 * sin(k * TAU)
			if stop:
				lk.position = p
				lk.rotation.x = 0.0
				_gf_slam(p, float(g["dmg"]), float(g["pw"]), f["def"])
		GF_RING:
			var c: Vector3 = g["c"]
			var a := float(g["a0"]) + k * TAU * 1.08
			var p := _fr_floor(c + Vector3(sin(a), 0, cos(a)) * GF_RING_R)
			lk.position = lk.position.lerp(p, 1.0 - exp(-18.0 * delta))
			lk.rotation.y = a + PI * 0.5 + PI
			lk.step(delta, 9.0)
			while int(g["n"]) < 11 and k * 11.0 >= float(g["n"]):
				var b := float(g["a0"]) + float(g["n"]) / 11.0 * TAU
				var root: Node3D = g["root"]
				_flame(root, _fr_floor(c + Vector3(sin(b), 0, cos(b)) * GF_RING_R) - root.global_position, 0.75)
				g["n"] = int(g["n"]) + 1
			if stop:
				var root: Node3D = g["root"]
				_gf.append({"k": GF_RING, "t": 4.5 * float(g["pw"]), "node": root, "light": _flame_light(root, 1.2)})
	if stop:
		f.erase("gf")

func _gf_slam(p: Vector3, dmg: float, pw: float, d: CreatureDef) -> void:
	shake = maxf(shake, 0.3)
	Audio.play("crate", p, 2.0, 0.55)
	_burst(p + Vector3(0, 0.3, 0), Color(0.55, 0.47, 0.38), 26, 5.0)
	for ring in 2:
		for i in 9 + ring * 6:       # каменные зубья выскакивают кругами
			var a := i * TAU / (9 + ring * 6) + ring * 0.2
			var at := _fr_floor(p + Vector3(cos(a), 0, sin(a)) * (1.5 + ring * 1.5))
			var n := _gf_node(at)
			n.rotation = Vector3(sin(a) * 0.45, a, -cos(a) * 0.45)
			var h := randf_range(0.6, 1.1) * (1.0 - ring * 0.3)
			_gf_cube(n, Vector3(0, h * 0.4, 0), Vector3(0.42, h, 0.42), d.coat.darkened(0.1 * (i % 3)))
			_gf_cube(n, Vector3(0.05, h * 0.95, 0), Vector3(0.24, h * 0.4, 0.24), d.stripe)
			_gf_pop(n, 0.7 + 0.1 * ring)
	for e: Dictionary in _gf_foes(p, 4.2):
		var v := (e["node"] as Node3D).global_position - p
		_hit_enemy(e, dmg * 1.2, Vector3(v.x, 0, v.z).normalized(), 7.0, _gf_hold(e, 1.6 * pw), "")

# ───── ПОРЫВ, СНЕЖКИ, СВЕТЛЯЧКИ ─────

func _gf_gust(d: CreatureDef, pw: float, dmg: float) -> void:
	var p := player.global_position
	Audio.play("jump", p, 0.0, 0.7)
	for i in 34:
		var a := i * TAU / 34.0 + randf() * 0.15
		var dir := Vector3(cos(a), 0, sin(a))
		var n := _gf_cube(_fr_root, p + dir * 0.8 + Vector3(0, randf_range(-0.6, 0.9), 0), Vector3(0.09, 0.09, randf_range(0.5, 1.3)), Color(0.93, 1.0, 1.0, 0.75) if i % 4 > 0 else Color(d.accent, 0.8))
		n.rotation.y = atan2(dir.x, dir.z) + 0.35
		var tw := n.create_tween()
		tw.tween_property(n, "position", n.position + dir.rotated(Vector3.UP, 0.35) * randf_range(4.5, 7.5), 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		if Vanish.on():
			tw.parallel().tween_property(n, "transparency", 1.0, 0.55).set_ease(Tween.EASE_IN)
		else:
			tw.parallel().tween_property(n, "scale", Vector3(0.02, 0.02, 0.3), 0.55).set_ease(Tween.EASE_IN)
		tw.tween_callback(n.queue_free)
	for e: Dictionary in _gf_foes(p, 7.0):
		var v := (e["node"] as Node3D).global_position - p
		_hit_enemy(e, dmg * 0.4, Vector3(v.x, 0, v.z).normalized(), 13.0, 0.7, "")
	timed["speed"] = maxf(float(timed.get("speed", 0.0)), 4.0 * pw)

func _gf_shot(f: Dictionary, k: int, wait: float, dmg: float) -> void:
	var d: CreatureDef = f["def"]
	var lk: CreatureLook = f["node"]
	var n := _gf_node(lk.position + Vector3(0, lk.top * 0.7, 0))
	if k == GF_SNOW:
		_gf_cube(n, Vector3.ZERO, Vector3(0.3, 0.22, 0.22), Color(0.95, 0.98, 1.0))
		_gf_cube(n, Vector3.ZERO, Vector3(0.22, 0.3, 0.3), Color(0.9, 0.96, 1.0))
	else:
		_gf_cube(n, Vector3.ZERO, Vector3(0.15, 0.13, 0.2), d.glow, true)
		_gf_cube(n, Vector3(0.13, 0.05, 0), Vector3(0.16, 0.03, 0.12), Color(d.accent, 0.8))
		_gf_cube(n, Vector3(-0.13, 0.05, 0), Vector3(0.16, 0.03, 0.12), Color(d.accent, 0.8))
	n.visible = false
	_gf_shots.append({"k": k, "node": n, "f": f, "e": {}, "wait": wait, "t": 0.0, "time": 0.5 if k == GF_SNOW else 1.0, "from": Vector3.ZERO, "side": randf_range(-2.4, 2.4), "dmg": dmg, "col": d.glow if k == GF_FLIES else Color(0.93, 0.97, 1.0)})

func _gf_fly(s: Dictionary, delta: float) -> bool:
	var n: Node3D = s["node"]
	if (s["e"] as Dictionary).is_empty():
		s["wait"] = float(s["wait"]) - delta
		if float(s["wait"]) > 0.0:
			return true
		var fn: Variant = s["f"]["node"]
		if not is_instance_valid(fn):
			return false
		var lk: CreatureLook = fn
		var near := _gf_foes(lk.position, GF_FAR + 3.0)
		if near.is_empty():
			return false
		s["e"] = near[randi() % near.size()]
		s["from"] = lk.global_position + Vector3(0, lk.top * 0.7, 0)
		lk.lunge = 0.7
		n.visible = true
	var e: Dictionary = s["e"]
	if not is_instance_valid(e["node"]):
		return false
	s["t"] = float(s["t"]) + delta
	var k := clampf(float(s["t"]) / float(s["time"]), 0.0, 1.0)
	var a: Vector3 = s["from"]
	var b := (e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) * 0.55, 0)
	var side := (b - a).cross(Vector3.UP).normalized() * float(s["side"])
	var up := 4.0 * k * (1.0 - k)
	var p := a.lerp(b, k)
	if int(s["k"]) == GF_SNOW:
		p.y += up * 0.9
		n.rotation += Vector3(9, 5, 0) * delta
	else:
		p += side * up * 0.5 + Vector3(0, up * 0.8 + sin(_t * 22.0) * 0.06, 0)
		n.rotation.y = atan2(a.x - b.x, a.z - b.z)
	n.global_position = p
	if k < 1.0:
		return true
	_burst(b, s["col"], 9, 2.8)
	if float(e["hp"]) > 0.0:
		var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var snow := int(s["k"]) == GF_SNOW
		_hit_enemy(e, float(s["dmg"]) * (_el_k(2, e) if snow else 1.0), dir, 1.5, 0.0, "ice" if snow else "")
		if snow:
			e["slow_t"] = 3.5
	return false

# ───── ПУЗЫРЬ ─────

const GF_SHELL_R := 1.25         # радиус плёнки, м
const GF_SHELL_T := 5.0          # дольше не держится, с
const GF_SHELL_CALM := 0.8       # столько никто не замахивается — гаснет, с

# на героя прямо сейчас замахнулись, летят или прыгают
func _gf_threat() -> bool:
	for e: Dictionary in _gf_foes(player.global_position, 10.0):
		if float(e["stun"]) <= 0.0 and String(e["state"]) in ["windup", "charge", "leap", "move"]:
			return true
	return false

# тонкая водяная плёнка и несколько капель, которые по ней стекают
func _gf_bubble(d: CreatureDef) -> Dictionary:
	var s := _gf_film(GF_BUBBLE, "water_shell", GF_SHELL_R)
	(s["mat"] as ShaderMaterial).set_shader_parameter("water", d.coat.lightened(0.25))
	for i in 7:
		var w := randf_range(0.05, 0.085)
		s["drops"].append({"node": _gf_cube(s["node"], Vector3.ZERO, Vector3(w, w * 1.5, w), Color(d.coat.lightened(0.45), 0.8)), "a": i * TAU / 7.0 + randf() * 0.5, "k": randf(), "v": randf_range(0.35, 0.6)})
	return s

# прозрачная сфера со своим шейдером
func _gf_film(k: int, look: String, r: float) -> Dictionary:
	var root := _gf_node(player.global_position)
	var ball := SphereMesh.new()
	ball.radius = r
	ball.height = r * 2.0
	ball.radial_segments = 40
	ball.rings = 20
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % look)
	m.set_shader_parameter("show", 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = ball
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return {"k": k, "node": root, "mat": m, "drops": [], "calm": 0.0, "show": 0.0}

func _gf_shell_tick(delta: float) -> void:
	var n: Variant = _gf_shell["node"]
	if not is_instance_valid(n):
		_gf_shell = {}
		return
	_gf_shell["t"] = float(_gf_shell["t"]) - delta
	var storm := int(_gf_shell["k"]) == GF_STORM
	var need := not _gf_foes(player.global_position, GF_STORM_NEAR + 1.0).is_empty() if storm else _gf_threat()
	_gf_shell["calm"] = 0.0 if need else float(_gf_shell["calm"]) + delta
	var stay := float(_gf_shell["t"]) > 0.0 and float(_gf_shell["calm"]) < (GF_STORM_CALM if storm else GF_SHELL_CALM)
	var show := move_toward(float(_gf_shell["show"]), 1.0 if stay else 0.0, delta * (7.0 if stay else 3.5))
	_gf_shell["show"] = show
	if not stay and show <= 0.0:
		_gf_free(n)
		_gf_shell = {}
		return
	var b: Node3D = n
	b.global_position = player.global_position + Vector3(0, 0.05, 0)
	b.scale = Vector3.ONE * (0.8 + 0.2 * show)
	(_gf_shell["mat"] as ShaderMaterial).set_shader_parameter("show", show)
	if storm and stay:
		_gf_storm_work(delta)
	for q: Dictionary in _gf_shell["drops"]:
		q["k"] = fposmod(float(q["k"]) + delta * float(q["v"]), 1.0)
		var k := float(q["k"])
		var up := lerpf(0.5, 2.3, k * k)      # угол от макушки: сперва ползёт, потом бежит
		var c: Node3D = q["node"]
		c.position = Vector3(cos(q["a"]) * sin(up), cos(up), sin(q["a"]) * sin(up)) * GF_SHELL_R * 1.01
		c.visible = show > 0.5 and k > 0.04

# ───── ГРОЗОВОЙ ШАР ─────

const GF_STORM_R := 1.4          # радиус шара, м
const GF_STORM_T := 6.0          # дольше не держится, с
const GF_STORM_NEAR := 4.0       # враг подошёл ближе — пора, м
const GF_STORM_CALM := 1.2       # врагов рядом нет столько секунд — гаснет (успевает подтянуть, что с них выпало)
const GF_STORM_HIT := 2.4        # бьёт током ближе этого, м
const GF_STORM_PULL := 6.0       # вещи летят отсюда, м

func _gf_storm(d: CreatureDef) -> Dictionary:
	var s := _gf_film(GF_STORM, "storm_shell", GF_STORM_R)
	(s["mat"] as ShaderMaterial).set_shader_parameter("air", d.coat)
	(s["mat"] as ShaderMaterial).set_shader_parameter("bolt", d.glow)
	s["next"] = 0.25
	Audio.play("friend_zap", player.global_position, -5.0, 0.7)
	return s

func _gf_storm_work(delta: float) -> void:
	var p := player.global_position
	_gf_shell["next"] = float(_gf_shell["next"]) - delta
	if float(_gf_shell["next"]) <= 0.0:
		_gf_shell["next"] = 0.15
		for e: Dictionary in _gf_foes(p, GF_STORM_HIT + 1.5):
			var en: Node3D = e["node"]
			var v := Vector3(en.global_position.x - p.x, 0, en.global_position.z - p.z)
			if v.length() - _gf_body(e).x * 0.5 > GF_STORM_HIT:
				continue
			_gf_shell["next"] = 0.8        # по одному, самому близкому
			var at := en.global_position + Vector3(0, _gf_body(e).y * 0.5, 0)
			var from := p + (at - p).normalized() * minf(GF_STORM_R, (at - p).length() * 0.6)
			var d: CreatureDef = _gf_shell["f"]["def"]
			SPARK.shoot(_fr_root, from, at, d.glow)
			Audio.play("friend_zap", at, -7.0, 1.25)
			_burst(at, d.glow, 5, 3.0)
			_hit_enemy(e, float(_gf_shell["dmg"]) * _el_k(4, e), v.normalized() if v.length() > 0.05 else _look_flat(), 3.0, 0.3, "bolt")
			_fr_shock(from, e)
			break
	for pk: Dictionary in pickups:         # выброшенное тобой не трогает, и вещи в полную сумку не тянет
		var n: Variant = pk["node"]
		if not is_instance_valid(n) or float(pk["t"]) > 0.0 or bool(pk.get("thrown", false)) or not String(pk["kind"]) in ["gold", "item", "ammo"]:
			continue
		var pn: Node3D = n
		var v := Vector3(p.x - pn.global_position.x, 0, p.z - pn.global_position.z)
		if v.length() > GF_STORM_PULL or v.length() < 0.6 or absf(p.y - pn.global_position.y) > 3.0 or String(pk["kind"]) == "item" and not _add_to_inv_check(pk["item"]):
			continue
		pn.global_position = _fr_floor(pn.global_position + v.normalized() * minf(v.length() - 0.5, 9.0 * delta))

func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	if _gf_shell.is_empty() or int(_gf_shell["k"]) != GF_BUBBLE or src.is_empty() or not _live() or dodge_t > 0.0 or iframes > 0.0 or blockable and parry_age < CFG.parry_window:
		super(amount, from_pos, src, blockable)
		return
	var p := player.global_position
	_burst(p, Color(0.65, 0.9, 1.0), 16, 4.0)
	_popup(p + Vector3(0, 1.1, 0), "пузырь лопнул", Color(0.7, 0.93, 1.0))
	Audio.play("friend_zap", p, -6.0, 1.6)
	_gf_free(_gf_shell["node"])
	_gf_shell = {}
	iframes = maxf(iframes, 0.5)
	for e: Dictionary in _gf_foes(p, 2.6):       # брызги отталкивают
		var v := (e["node"] as Node3D).global_position - p
		e["vel"] = Vector3(v.x, 0, v.z).normalized() * 7.0 * _gf_hold(e, 1.0)

# ───── КАЖДЫЙ КАДР ─────

func _fr_tick(delta: float) -> void:
	super(delta)
	if not _live():
		return
	for i in range(_gf.size() - 1, -1, -1):
		if not _gf_tick(_gf[i], delta):
			if int(_gf[i]["k"]) == GF_RING:
				_gf_free(_gf[i]["node"])
			_gf.remove_at(i)
	for i in range(_gf_shots.size() - 1, -1, -1):
		var s: Dictionary = _gf_shots[i]
		if not is_instance_valid(s["node"]) or not _gf_fly(s, delta):
			_gf_free(s["node"])
			_gf_shots.remove_at(i)
	if not _gf_shell.is_empty():
		_gf_shell_tick(delta)

func _fr_clear() -> void:
	super()
	for q: Dictionary in _gf + _gf_shots:
		_gf_free(q.get("node"))
	_gf.clear()
	_gf_shots.clear()
	if not _gf_shell.is_empty():
		_gf_free(_gf_shell["node"])
	_gf_shell = {}
