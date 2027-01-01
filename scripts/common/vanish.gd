class_name Vanish
extends RefCounted
## КАК ВЕЩИ ПРОПАДАЮТ. Ничего не сжимается в точку: обломки лежат, пока на них не перестали смотреть, остальное плавно тает.
## Галочка — config/game_config.tres → «Пропадает по-настоящему» (vanish_real). Без неё всё сжимается, как раньше.
## Новой вещи, которая должна исчезнуть: Vanish.melt(узел) — растаять сейчас, Vanish.lie(узел) — полежать и уйти незаметно.

const MANY := 60          # обломков на земле сразу; лишние тают с самых старых
const AWAY := 45.0        # дальше этого пропажу не заметить, м
const LOOK := 0.5         # как часто проверяем, видно ли, с

static var _lying: Array = []

static func on() -> bool:
	return Game.cfg.vanish_real

## тает за time секунд на месте, не меняя размера, и убирается
static func melt(n: Node3D, time := 1.2) -> void:
	if not is_instance_valid(n) or n.has_meta("melts"):
		return
	n.set_meta("melts", true)
	var parts: Array = []
	_collect(n, parts)
	var lamps: Array = []
	for l: Node in n.find_children("*", "Light3D", true, false):
		lamps.append([l, (l as Light3D).light_energy])
	var tw := n.create_tween()
	tw.tween_method(_fade.bind(parts, lamps), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(n.queue_free)

## прозрачность узла от 0 до 1 (для того, что угасает само, по своему счёту)
static func dim(n: Node3D, k: float) -> void:
	var parts: Array = []
	_collect(n, parts)
	_fade(k, parts, [])

static func _collect(n: Node, out: Array) -> void:
	if n is GeometryInstance3D:
		out.append([n, 0.0 if n.has_meta("dimmed") else (n as GeometryInstance3D).transparency])
		n.set_meta("dimmed", true)
	for c: Node in n.get_children():
		_collect(c, out)

static func _fade(k: float, parts: Array, lamps: Array) -> void:
	for p: Array in parts:
		if is_instance_valid(p[0]):
			var g: GeometryInstance3D = p[0]
			if g.has_meta("dots"):      # свой шейдер пропадает точками (лунатик)
				g.set_instance_shader_parameter("gone", k)
			else:
				g.transparency = lerpf(p[1], 1.0, k)
			if k > 0.35:      # тень уходит раньше вещи: у почти невидимой её быть не должно
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for l: Array in lamps:
		if is_instance_valid(l[0]):
			(l[0] as Light3D).light_energy = float(l[1]) * (1.0 - k)

## лежит не меньше least секунд, потом пропадает, как только на неё не смотрят; если смотрят долго (vanish_lie) — тихо тает
static func lie(n: Node3D, least := 4.0) -> void:
	if not is_instance_valid(n):
		return
	_lying = _lying.filter(func(x: Variant) -> bool: return is_instance_valid(x) and not (x as Node).has_meta("melts"))
	while _lying.size() >= MANY:
		melt(_lying.pop_front(), 2.0)
	_lying.append(n)
	var most := maxf(Game.cfg.vanish_lie, least)
	var was := [0.0]
	var tw := n.create_tween().set_loops()
	tw.tween_interval(LOOK)
	tw.tween_callback(func() -> void:
		was[0] = float(was[0]) + LOOK
		if float(was[0]) < least:
			return
		if not seen(n):
			tw.kill()
			n.queue_free()
		elif float(was[0]) >= most:
			tw.kill()
			melt(n, 2.5))

static func seen(n: Node3D) -> bool:
	var cam := n.get_viewport().get_camera_3d()
	if cam == null:
		return false
	var box := AABB(n.global_position, Vector3.ZERO)
	for p: Node in [n] + n.find_children("*", "VisualInstance3D", true, false):
		if p is VisualInstance3D:
			box = box.merge((p as VisualInstance3D).global_transform * (p as VisualInstance3D).get_aabb())
	if box.get_center().distance_to(cam.global_position) > AWAY + box.size.length():
		return false
	for pl: Plane in cam.get_frustum():      # целиком снаружи хотя бы одной грани — не видно
		if pl.distance_to(box.get_support(-pl.normal)) > 0.0:
			return false
	return true
