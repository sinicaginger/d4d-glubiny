extends "res://scripts/dungeon/12n4d_friend_paths.gd"
# МОЛНИЯ ПОДЖИГАЕТ ДЕРЕВЯННОЕ: пенька, в которого ударил друг с молнией, и дерево рядом с ним.
# Настройки — config/creatures.tres → «Молния поджигает» (spark_*), деревянный ли враг — поле made в config/enemies.
# Деревья берутся только из tree_at (растущие в мире), поэтому дома, палатка и мебель не загорятся. Дерево просто горит и гаснет.

const SPARK_FIRES := 8           # столько огней сразу, больше не надо
const SPARK_NEAR := 1.2          # дерево загорится, если разряд прошёл не дальше этого от ствола, м
var _sparks: Array = []          # {node, light, t, k, e | tree}

func _fr_shock(from: Vector3, e: Dictionary) -> void:
	super(from, e)
	var d := _crd()
	if not d.spark_fire or not is_instance_valid(e["node"]):
		return
	var en: Node3D = e["node"]
	var def: EnemyDef = Game.enemy_defs.get(String(e["kind"]))
	if def != null and def.made == MixDef.WOOD and not e.has("lab_dummy") and not _el_wet(e) and randf() < d.spark_chance:
		_spark_enemy(e)
	var c := _spark_tree(from, en.global_position)
	if c.x >= 0 and randf() < d.spark_chance:
		_spark_tree_on(c)

func _spark_enemy(e: Dictionary) -> void:
	var d := _crd()
	e["burn_t"] = maxf(float(e["burn_t"]), d.spark_time)
	for s: Dictionary in _sparks:
		if s.has("e") and is_same(s["e"], e):
			s["t"] = d.spark_time
			return
	var at := (e["node"] as Node3D).global_position
	_popup(at + Vector3(0, float(e["h"]) + 0.9, 0), "загорелся!", Color(1.0, 0.6, 0.2))
	_spark_fire(at, clampf(float(e["h"]) * 0.6, 0.45, 1.6), d.spark_time, {"e": e})

# дерево, мимо которого прошёл разряд. (-1, -1) — такого нет
func _spark_tree(a: Vector3, b: Vector3) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := SPARK_NEAR
	if not surface:
		return best
	var p := Vector2(a.x, a.z)
	var q := Vector2(b.x, b.z)
	var o := _cell_of((a + b) * 0.5)
	var n := ceili((p.distance_to(q) * 0.5 + 3.0) / CELL)
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var c := o + Vector2i(x, y)
			if not tree_at.has(c) or _spark_felled(c):
				continue
			var at := _spark_root(c)
			var t := Vector2(at.x, at.z)
			var far := t.distance_to(Geometry2D.get_closest_point_to_segment(t, p, q)) - float(tree_at[c][4])
			if far < bd and absf(at.y - b.y) < 4.0:
				bd = far
				best = c
	return best

func _spark_felled(c: Vector2i) -> bool:
	return (get("_axe_off") as Dictionary).has(c)       # срублено (12y_axe.gd)

func _spark_root(c: Vector2i) -> Vector3:
	var r: Array = tree_at[c]
	return (r[0]["xs"][int(r[1])] as Transform3D).origin

func _spark_tree_on(c: Vector2i) -> void:
	var d := _crd()
	for s: Dictionary in _sparks:
		if s.has("tree") and s["tree"] == c:
			s["t"] = d.spark_tree
			return
	var at := _spark_root(c)
	_spark_fire(at, 1.0, d.spark_tree, {"tree": c})
	_burst(at + Vector3(0, 1.0, 0), Color(1.0, 0.6, 0.2), 14, 3.0)

func _spark_fire(at: Vector3, size: float, time: float, who: Dictionary) -> void:
	if _sparks.size() >= SPARK_FIRES:
		_spark_out(0)
	var root := Node3D.new()
	_fr_root.add_child(root)
	root.global_position = at
	if who.has("e"):      # огонь на макушке и языки по бокам: внутри врага его не видно
		var e: Dictionary = who["e"]
		var h := float(e["h"])
		var w := maxf(0.3, float(e.get("rad", 0.4)))
		if _flame_alive():
			root.add_child(FlameBed.body(w, h, clampf(h * 0.55, 0.35, 1.1)))
		else:
			_spark_old(root, h, w, size)
	elif _flame_alive():
		root.add_child(FlameBed.body(float(tree_at[who["tree"]][4]) + 0.15, 2.6, 0.95))
	else:                 # дерево: языки вокруг ствола и выше по нему
		var r: float = tree_at[who["tree"]][4]
		for k in 5:
			_flame(root, Vector3(0, 0, r * 1.12 + 0.12).rotated(Vector3.UP, k * TAU / 5.0), size)
		for k in 3:
			_flame(root, Vector3(0, 1.3, r + 0.05).rotated(Vector3.UP, k * TAU / 3.0 + 0.6), size * 0.8)
	var l := _flame_light(root, 1.0)
	var s := {"node": root, "light": l, "t": time, "k": 0.05}
	s.merge(who)
	_flame_life(root, 0.05)
	_sparks.append(s)

func _spark_old(root: Node3D, h: float, w: float, size: float) -> void:
	_flame(root, Vector3(0, h * 0.55, 0), size)
	for k in 3:
		_flame(root, Vector3(0, h * 0.1, w * 1.25).rotated(Vector3.UP, k * TAU / 3.0 + 0.5), size * 0.6)

# огонь из множества разных языков (config/mix.tres → fire_alive)
func _flame_alive() -> bool:
	return false      # → 12z9n3_react.gd

# сколько в огне жизни, 0…1. Языки не сжимаются: оседают и рвутся, остаются редкие искры (shaders/campfire.gdshader → life)
const FIRE_DIE := 2.2            # угасает столько секунд
func _flame_life(root: Node3D, k: float) -> void:
	for n: Node in root.get_children():
		if n is FlameBed:
			(n as FlameBed).heat(k)
	if root.get_child_count() > 0 and root.get_child(0) is FlameBed:
		return
	if not Vanish.on():
		root.scale = Vector3.ONE * maxf(k, 0.05)
		return
	for n: Node in root.get_children():
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).material_override is ShaderMaterial and n.has_meta("flame"):
			((n as MultiMeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("life", k)
		elif n.has_meta("flame"):
			Vanish.dim(n, 1.0 - k)

# погасло: над местом ещё недолго тянется дымок
func _flame_smoke(at: Vector3) -> void:
	var d := _fire_def()
	if not Vanish.on() or not d.smoke:
		return
	var s := _smoke_node(_fr_root)
	s.global_position = at
	_smoke_shape(s, d, 3.2, 0.0, 60.0, false, d.smoke_color)
	var tw := s.create_tween()
	var show := func(x: float) -> void: s.set_instance_shader_parameter("shape", Vector4(3.2, 0.22 * x, 60.0, 0.0))
	tw.tween_method(show, 0.0, 1.0, 0.8)
	tw.tween_method(show, 1.0, 0.0, 3.0)
	tw.tween_callback(s.queue_free)

func _flame_light(root: Node3D, y: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.25)
	l.omni_range = 6.0
	l.position.y = y
	l.light_energy = 0.0
	root.add_child(l)
	return l

# язык пламени: тот же огонь, что у костра, но без углей и золы
func _flame(root: Node3D, at: Vector3, size: float) -> Node3D:
	var n: Node3D
	if _fire_def().fire:
		var mat: ShaderMaterial = _fire_material().duplicate()
		mat.set_shader_parameter("own_seed", randf())
		mat.set_shader_parameter("bare", 0.0)
		mat.set_shader_parameter("embers", 0.0)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = _fire_mesh()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))
		mi.visibility_range_end = 90.0
		n = mi
		n.set_meta("flame", true)
		root.add_child(n)
	else:
		n = Node3D.new()
		root.add_child(n)
		_vox_begin()
		_vox_box(Vector3(-0.25, 0.0, -0.25), Vector3(0.25, 0.6, 0.25), Color(1.0, 0.55, 0.15))
		_vox_box(Vector3(-0.12, 0.6, -0.12), Vector3(0.12, 0.95, 0.12), Color(1.0, 0.85, 0.3))
		_vox_flush(n)
		n.set_meta("flame", true)
	n.position = at
	n.scale = Vector3.ONE * size
	return n

func _spark_out(i: int) -> void:
	if is_instance_valid(_sparks[i]["node"]):
		_flame_smoke((_sparks[i]["node"] as Node3D).global_position + Vector3(0, 0.5, 0))
		(_sparks[i]["node"] as Node3D).queue_free()
	_sparks.remove_at(i)

func _fr_tick(delta: float) -> void:
	super(delta)
	var die := FIRE_DIE if Vanish.on() else 0.6
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		if not is_instance_valid(s["node"]):
			_sparks.remove_at(i)
			continue
		s["t"] = float(s["t"]) - delta
		var root: Node3D = s["node"]
		if s.has("e"):
			var e: Dictionary = s["e"]
			if not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0:
				s["t"] = minf(float(s["t"]), die * 0.7)      # догорает на месте
			else:
				if _el_wet(e):      # забежал в воду — потух
					e["burn_t"] = 0.0
					s["t"] = minf(float(s["t"]), 0.4)
				root.global_position = (e["node"] as Node3D).global_position
		elif _spark_felled(s["tree"]):
			s["t"] = minf(float(s["t"]), die * 0.7)
		if float(s["t"]) <= 0.0:
			_spark_out(i)
			continue
		s["k"] = move_toward(float(s["k"]), clampf(float(s["t"]) / (FIRE_DIE if Vanish.on() else 0.8), 0.0 if Vanish.on() else 0.05, 1.0), delta * 3.0)
		_flame_life(root, float(s["k"]))
		(s["light"] as OmniLight3D).light_energy = float(s["k"]) * (1.5 + 0.35 * sin(_t * 17.0 + float(i)) + 0.2 * sin(_t * 29.0))
