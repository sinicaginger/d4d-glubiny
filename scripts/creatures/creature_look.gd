@tool
class_name CreatureLook
extends Node3D
## ВИД СУЩЕСТВА И ЕГО ДВИЖЕНИЯ. Куски из кубиков, как у ездовых птиц (scripts/birds/bird_look.gd): туловище, голова, лапы, крылья, хвост.
## Берутся из MagicaVoxel (CreatureDef.own_vox) или собираются здесь по form. (0,0,0) — земля под ним, смотрит по −Z.
## Ходит прыжками: приседает, вытягивается, приземляется. Парящие машут крыльями.

const VOXEL := 0.035
# краски-метки своей модели: первые шесть — те же, что у птицы, седьмая — то, что светится
const FIELDS := ["coat", "stripe", "belly", "accent", "nose", "paws"]
const GLOW_KEY := Color8(90, 230, 220)
const EYE := 7
const SHINE := 8
const GLOW := 9
const FLAME := 11            # облик «Огонёк»: горит (shaders/flame_friend.gdshader), языки пляшут
const BOLT := 12             # облик «Молния»: рожки и хвост светятся, вокруг трещат дуги
# облики подросших друзей (CreatureDef.grown_form)
const FLAME_BIG := 21        # костровик
const BOLT_BIG := 22         # грозорог
const TIDE := 23             # приливень: на широкой спине едут по воде
const CLOUD_BIG := 24        # облачень

static func is_flame(f: int) -> bool:
	return f == FLAME or f == FLAME_BIG

static func is_bolt(f: int) -> bool:
	return f == BOLT or f == BOLT_BIG

static var _kits := {}      # облик и цвета → {кусок: [сетка, сустав, светящаяся сетка]}

var def: CreatureDef
var rare := false
var own_kit := {}           # готовые куски вместо собранных по form: ночная версия (NightFriend)
var parts := {}
var look_yaw := 0.0         # куда повернуть голову, рад от туловища
var eat := 0.0              # 1 — ест
var cheer := 0.0            # сколько ещё радуется, с
var scared := 0.0           # 1 — насторожилось: вытянулось и замерло
var lunge := 0.0            # рывок вперёд, 1 → 0
static var big := 1.0        # общий множитель роста (creatures.tres → big)
var leap := 0.0             # прыжок над травой, 1 → 0
var leap_h := 1.2
# настроение: ставят привал (12n2c_friends_camp.gd) и дорога (12n2d_friends_alive.gd), действует и на ногах, и сидя
var doze := 0.0             # 0…1: спит — глаза закрыты, голова опущена, дышит медленно
var thrill := 0.0           # 0…1: восторг от скорости — вытянулось, голова выше, крылья и хвост по ветру
var chill := 0.0            # 0…1: мёрзнет — съёжилось и дрожит
var peek := Vector3.ZERO    # высунулось: сдвиг тела в своих осях, м
var gaze := INF             # засмотрелось: куда, рад от туловища (INF — смотрит как обычно). Главнее look_yaw
var top := 0.6              # высота, м
var fig: Node3D            # модель врага вместо существа (12n4_tame.gd), лицом к +Z. В meta: h — рост, m3d — что двигать
var lamp: OmniLight3D       # его собственный свет (CreatureDef.light)
var _post_l: OmniLight3D            # огонь в его голове
var post: LampLook           # фонарь на палке: его прыжок и качание (lamp_look.gd)
var lamp_k := 1.0           # насколько он сейчас нужен: ночью 1, днём меньше (12n_creatures.gd)
var _inner: Node3D
var _t := 0.0
var _ph := 0.0
var _head := 0.0
var _low := 0.0
var _glad := 0.0
var _wag := 0.0
var _go := 0.0
var _up := 0.0

static func forget() -> void:
	_kits.clear()
	_seated.clear()
	_half.clear()
	_shut.clear()

func build(d: CreatureDef, rare_one := false, phase := 0.0) -> void:
	if not is_flame(d.form) and not LampLook.has(d.form):      # у пламени и тонкой ковки чёрной обводки нет
		add_to_group(CharInk.BEASTS)
	def = d
	rare = rare_one
	_t = phase
	for c: Node in get_children():
		c.free()
	parts = {}
	_open = null
	_box = AABB()
	post = LampLook.new() if LampLook.has(d.form) and d.own_vox == "" and fig == null and own_kit.is_empty() else null
	_side = -1.0 if fmod(phase, 2.0) < 1.0 else 1.0
	_blink = 1.0 + fmod(phase, 4.0)
	_inner = Node3D.new()
	add_child(_inner)
	_inner.scale = Vector3.ONE * _size()
	if fig != null:
		fig.rotation.y = PI
		_inner.add_child(fig)
		top = float(fig.get_meta("h", 1.0)) * d.size + d.hover
		return
	var kit := own_kit if not own_kit.is_empty() else kit_of(d, rare_one)
	top = 0.0
	for p: String in kit:
		var mi := MeshInstance3D.new()
		mi.name = p
		mi.mesh = kit[p][0]
		mi.position = kit[p][1]
		mi.visibility_range_end = 120.0
		_inner.add_child(mi)
		parts[p] = mi
		if mi.mesh != null:
			top = maxf(top, (mi.position.y + mi.mesh.get_aabb().end.y) * _size())
		if kit[p][2] != null:
			var g := _glow_part(mi, kit[p][2])
			top = maxf(top, (mi.position.y + g.mesh.get_aabb().end.y) * _size())
	_arcs = []
	if post != null:
		post.fit(self)
	if is_flame(d.form):
		_flame_dress()
	if is_bolt(d.form):
		_arcs_make(d)
	if d.light > 0.0:
		lamp = OmniLight3D.new()
		lamp.light_color = d.glow.lerp(Color.WHITE, 0.25)
		lamp.position.y = top * 0.7
		lamp.omni_range = 5.0 + 6.0 * d.light
		lamp.light_energy = 0.0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 70.0
		lamp.distance_fade_length = 20.0
		hold_light(lamp)
	top += d.hover

## те же части с другими сетками: переключили гладкий вид (config/anime.tres → friends)
func remesh() -> void:
	if fig != null or not own_kit.is_empty() or def == null:
		return
	_open = null
	_box = AABB()
	if has_meta("post_y"):
		remove_meta("post_y")
	var kit := kit_of(def, rare)
	for p: String in kit:
		if not parts.has(p):
			continue
		var mi: MeshInstance3D = parts[p]
		mi.mesh = kit[p][0]
		mi.position = kit[p][1]       # у взрослых суставы свои
		if post != null:       # стекло и огонёк фонаря остаются как есть
			continue
		var g: MeshInstance3D = null
		for ch: Node in mi.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).material_override is StandardMaterial3D:
				g = ch
				break
		if g != null:
			g.mesh = kit[p][2]   # у расписанной фигуры отдельного свечения нет
		elif kit[p][2] != null:
			_glow_part(mi, kit[p][2])
	if is_flame(def.form):
		_flame_dress()

# у кубиков пламя рисует свой шейдер, у вылепленного огонь уже на картинке
func _flame_dress() -> void:
	var m: Material = _flame_mat(def) if not AnimeBeast.friend_on(def) else null
	for p: String in parts:
		(parts[p] as MeshInstance3D).material_override = m
		(parts[p] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _glow_part(mi: MeshInstance3D, mesh: Mesh) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	g.mesh = mesh
	g.material_override = _glow_mat(def)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_range_end = 160.0
	mi.add_child(g)
	return g

## повесить свет: у фонаря — внутрь стекла, чтобы качался вместе с ним, у остальных — на высоту y
func hold_light(l: OmniLight3D, y := -1.0) -> void:
	if post == null:
		if y >= 0.0:
			l.position.y = y
		add_child(l)
		return
	var h: MeshInstance3D = parts["head"]
	l.position = post.tongue.position + Vector3(0, 0.1, 0)
	h.add_child(l)
	_post_l = l

static func _flame_mat(d: CreatureDef) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/flame_friend.gdshader")
	m.set_shader_parameter("power", d.glow_power)
	return m

# пламя: языки тянутся вверх и клонятся, каждый в своём ритме; свет дрожит вместе с ними
func _flames() -> void:
	if lamp != null:
		lamp.light_energy = 3.2 * def.light * lamp_k * (0.9 + 0.07 * sin(_t * 9.0) * sin(_t * 5.3) + 0.03 * sin(_t * 23.0))
	if is_bolt(def.form) and fig == null:
		_sparks()
	if not is_flame(def.form) or fig != null:
		return
	var calm_k := 1.0 - 0.6 * doze
	for q: Array in [["tail", 6.1, 0.0], ["wing_l", 7.7, 2.1], ["wing_r", 7.1, 4.4]]:
		if not parts.has(q[0]):
			continue
		var n: Node3D = parts[q[0]]
		var w := sin(_t * float(q[1]) + float(q[2])) * 0.6 + sin(_t * float(q[1]) * 1.9 + float(q[2])) * 0.4
		n.rotation = Vector3(0.10 * sin(_t * 3.1 + float(q[2])) - 0.35 * thrill, 0.0, 0.16 * sin(_t * 2.6 + float(q[2]))) * calm_k
		n.scale = Vector3(1.0 - 0.06 * w, 1.0 + 0.2 * w + (0.3 if cheer > 0.0 else 0.0) - 0.35 * doze, 1.0 - 0.06 * w)

# ───── МОЛНИЯ ─────
# Вокруг тела то тут, то там на миг вспыхивает зубчатая дуга. Дуги собраны один раз на всех, показывается одна из них

const ARCS := 6
static var _arc_kit: Array = []
var _arcs: Array = []        # [узел, до какого времени горит, когда следующая]
var flash := 0.0             # только что ударило током: светится ярче, 1 → 0

func _arcs_make(d: CreatureDef) -> void:
	if _arc_kit.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 12
		for i in ARCS:
			var cells := {}
			var a := rng.randf() * TAU
			var y := rng.randf_range(2.0, 18.0)
			var pts: Array[Vector3] = []
			for n in 6:
				var r := 8.0 + 4.5 * sin(PI * float(n) / 5.0) + (1.6 if n % 2 == 0 else -1.2)
				pts.append(Vector3(cos(a) * r, y + (1.5 if n % 2 == 0 else -1.5), sin(a) * r))
				a += 0.27
				y += rng.randf_range(-0.6, 2.2)
			for n in 5:
				for q in 9:
					cells[Vector3i(pts[n].lerp(pts[n + 1], float(q) / 9.0).round())] = 1
			_arc_kit.append(BirdLook._mesh(cells, Vector3i.ZERO, [Color.BLACK, Color.WHITE], VOXEL))
	var m := _glow_mat(d)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = d.glow.lerp(Color.WHITE, 0.35) * 1.6
	for i in 2:
		var n := MeshInstance3D.new()
		n.name = "tail_arc%d" % i       # имя на tail: в размер сидящего не входит
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = 60.0
		n.visible = false
		_inner.add_child(n)
		_arcs.append([n, 0.0, _t + randf()])

func _sparks() -> void:
	if lamp != null:
		lamp.light_energy *= 1.0 + 0.8 * flash
	for q: Array in _arcs:
		var n: MeshInstance3D = q[0]
		if n.visible and _t > float(q[1]):
			n.visible = false
			q[2] = _t + randf_range(0.1, 0.7) * (0.4 if cheer > 0.0 or flash > 0.0 else 1.0) + 2.5 * doze
		elif not n.visible and _t > float(q[2]):
			n.visible = true
			n.mesh = _arc_kit[randi() % ARCS]
			n.rotation.y = randf() * TAU
			n.position.y = _body_box().position.y / _size()
			q[1] = _t + randf_range(0.06, 0.16)

static func _glow_mat(d: CreatureDef) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = d.glow
	m.emission_enabled = true
	m.emission = d.glow
	m.emission_energy_multiplier = d.glow_power
	return m

func _size() -> float:
	return def.size * (big if fig == null else 1.0)

## v — скорость, м/с
func step(delta: float, v: float) -> void:
	if _inner == null:
		return
	_t += delta
	cheer = maxf(0.0, cheer - delta)
	lunge = maxf(0.0, lunge - delta * 3.5)
	flash = maxf(0.0, flash - delta * 4.0)
	_go = lerpf(_go, minf(1.0, v), minf(1.0, delta * 9.0))
	_head = lerp_angle(_head, clampf(look_yaw if gaze == INF else gaze, -1.1, 1.1), minf(1.0, delta * 5.0))
	_eyes_tick(delta)
	_low = move_toward(_low, eat, delta * 2.5)
	_up = move_toward(_up, scared, delta * 6.0)
	if fig != null:
		_step_fig(delta, v)
		return
	if post != null:
		_step_post(delta, v)
		return
	var s := 1.0 + sin(_t * 2.6) * 0.018        # дышит
	var y := 0.0
	var pitch := 0.0
	if def.hover > 0.0:
		y = def.hover + sin(_t * 2.1) * 0.08
		var w := sin(_t * (13.0 + 9.0 * _go)) * 0.75
		_turn("wing_l", Vector3(0, 0, -0.25 - w))
		_turn("wing_r", Vector3(0, 0, 0.25 + w))
		pitch = -0.22 * _go
	else:
		# прыжок: быстрее идёт — длиннее и чаще
		_ph += delta * minf(4.5 + v * 1.1, 10.0) * maxf(_go, 1.0 if cheer > 0.0 else 0.0)
		var h := pow(absf(sin(_ph)), 1.5) * maxf(_go, 0.9 if cheer > 0.0 else 0.0)
		y = h * (0.11 + 0.035 * minf(v, 6.0)) / maxf(0.5, sqrt(_size()))
		s += (h - 0.45) * 0.24 * maxf(_go, 1.0 if cheer > 0.0 else 0.0)
		pitch = sin(_ph * 2.0) * 0.13 * _go      # вверх — нос выше, вниз — ниже; в миг приземления ровно, без скачка
		_turn("leg_l", Vector3(0.7 * h, 0, 0))
		_turn("leg_r", Vector3(0.7 * h, 0, 0))
		_turn("wing_l", Vector3(0, 0, -0.1 - 0.6 * h - 0.05 * sin(_t * 3.0)))
		_turn("wing_r", Vector3(0, 0, 0.1 + 0.6 * h + 0.05 * sin(_t * 3.0)))
	s *= 1.0 + 0.1 * _up - 0.07 * chill
	if leap > 0.0:
		leap = maxf(0.0, leap - delta / 0.75)
		y += sin(leap * PI) * leap_h
		s += 0.12 * sin(leap * PI)
	_inner.position = Vector3(_shiver(), y, -sin(lunge * PI) * 0.35)
	_inner.rotation = Vector3(pitch - sin(lunge * PI) * 0.35, sin(cheer * 9.0) * 0.35 if cheer > 0.0 else 0.0, 0)
	_inner.scale = Vector3(1.0 / sqrt(maxf(0.2, s)), s, 1.0 / sqrt(maxf(0.2, s))) * _size()
	_turn("head", Vector3(-_low * (0.5 + 0.13 * sin(_t * 11.0)) + 0.12 * _up + sin(_t * 1.4) * 0.03, _head * (1.0 - _low), sin(_t * 0.8) * 0.06 * (1.0 - _up)))
	_turn("tail", Vector3(sin(_t * 1.7) * 0.06 + 0.2 * _up, sin(_t * (2.0 + (9.0 if cheer > 0.0 else 0.0))) * (0.16 + (0.3 if cheer > 0.0 else 0.0)), 0))
	_flames()

# фонарь на палке: скачет на одной ноге, голова с огнём качается
func _step_post(delta: float, v: float) -> void:
	var q := post.step(self, delta, v)
	var y: float = q["y"]
	var s: float = q["s"] * (1.0 + 0.05 * _up - 0.05 * chill)
	if leap > 0.0:
		leap = maxf(0.0, leap - delta / 0.75)
		y += sin(leap * PI) * leap_h
	_inner.position = Vector3(_shiver(), y, -float(q["off"]))
	_inner.rotation = Vector3(float(q["tilt"]) - sin(lunge * PI) * 0.35, sin(cheer * 7.0) * 0.5 if cheer > 0.0 else 0.0, sin(_t * 0.8) * 0.02)
	_inner.scale = Vector3(1.0 / sqrt(s), s, 1.0 / sqrt(s)) * _size()
	_post_pose()
	_flames()
	post.burn(self, delta, _inner.rotation.x, clampf(_post_l.light_energy / 5.0, 0.0, 1.2) if _post_l != null else 0.0)

func _post_pose() -> void:
	var h: Node3D = parts["head"]
	var k := lerpf(1.0, LampLook.folded(def.form), post.fold)
	h.position.y = float(post_y()) * k
	(parts["body"] as Node3D).scale.y = k
	_turn("head", Vector3(post.sw.x - 0.35 * doze, _head * 0.5, post.sw.y))

func post_y() -> float:
	if not has_meta("post_y"):
		set_meta("post_y", (parts["head"] as Node3D).position.y)
	return get_meta("post_y")

## высота спины, м: на неё садятся в воде и на неё опирается герой, когда друг поднимает его на скалу
func back_y() -> float:
	if fig != null or not parts.has("body"):
		return _body_box().end.y * 0.85
	var b: MeshInstance3D = parts["body"]
	return (b.position.y + b.mesh.get_aabb().end.y) * _size()

## плывёт: ровно держится у воды, загребает ластами и хвостом
func swim(delta: float, v: float) -> void:
	if _inner == null:
		return
	var h := def.hover
	_t += delta
	cheer = maxf(0.0, cheer - delta)
	_go = lerpf(_go, minf(1.0, v), minf(1.0, delta * 4.0))
	_eyes_tick(delta)
	_ph += delta * (2.5 + 5.0 * _go)
	if fig != null:
		_inner.position = Vector3(0, h, 0)
		return
	if post != null:      # плывёт стоя, как поплавок
		_step_post(delta, 0.0)
		return
	_inner.position = Vector3.ZERO
	_inner.rotation = Vector3(0.05 * _go + sin(_t * 1.8) * 0.02, 0, sin(_t * 1.3) * 0.03)
	_inner.scale = Vector3.ONE * _size()
	var w := sin(_ph) * (0.15 + 0.3 * _go)
	_turn("wing_l", Vector3(0, 0.2 * w, w))
	_turn("wing_r", Vector3(0, -0.2 * w, -w))
	_turn("leg_l", Vector3(0.6, 0, 0))
	_turn("leg_r", Vector3(0.6, 0, 0))
	_turn("head", Vector3(0.12 + sin(_t * 1.4) * 0.03, 0, 0))
	_turn("tail", Vector3(sin(_ph * 0.8) * 0.2 * _go, sin(_ph * 0.5) * 0.25, 0))
	_flames()

# приручённый враг двигается, как двигался врагом; от радости подпрыгивает
func _step_fig(delta: float, v: float) -> void:
	_ph += delta * minf(3.0 + v * 2.6, 20.0)
	var m: Node3D = fig.get_meta("m3d") if fig.has_meta("m3d") else null
	if m != null:
		MobModel.animate(m, _ph, v, sin(lunge * PI), _t, def.hover > 0.0)
	var hop := absf(sin(_t * 9.0)) * 0.22 if cheer > 0.0 else (absf(sin(_ph)) * 0.08 * _go if m == null else 0.0)
	_inner.position = Vector3(0, def.hover + hop, -sin(lunge * PI) * 0.4)
	_inner.rotation = Vector3(-0.1 * _low - sin(lunge * PI) * 0.2, sin(cheer * 9.0) * 0.3 if cheer > 0.0 else _head * 0.4, 0)
	_inner.scale = Vector3.ONE * def.size

# ───── В ДОРОГЕ: сидит ─────

const REAR := 0.95
var _box := AABB()              # тело и голова без хвоста и крыльев, до масштаба узла

func _body_box() -> AABB:
	if _box.size != Vector3.ZERO:
		return _box
	if fig != null:
		var inv := fig.global_transform.affine_inverse()
		for m: MeshInstance3D in fig.find_children("*", "MeshInstance3D", true, false):
			if m.mesh != null and m.is_visible_in_tree():
				var q := (inv * m.global_transform) * m.mesh.get_aabb()
				_box = q if _box.size == Vector3.ZERO else _box.merge(q)
		if _box.size == Vector3.ZERO:   # картинка вместо модели
			var h := float(fig.get_meta("h", 1.0))
			_box = AABB(Vector3(-h * 0.3, 0, -h * 0.3), Vector3(h * 0.6, h, h * 0.6))
		_box = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * def.size), Vector3.ZERO) * _box
		return _box
	if post != null:      # места занимает столько, сколько со сложенной палкой
		var g := (parts["head"] as MeshInstance3D).mesh.get_aabb()
		g = g.merge(((parts["head"] as Node3D).get_child(0) as MeshInstance3D).mesh.get_aabb())
		var w := maxf(g.size.x, g.size.z) * 0.5
		_box = AABB(Vector3(-w, 0, -w) * _size(), Vector3(w * 2.0, maxf(post_y() + g.end.y / LampLook.folded(def.form), (parts["body"] as MeshInstance3D).mesh.get_aabb().end.y) * LampLook.folded(def.form), w * 2.0) * _size())
		return _box
	for p: String in parts:
		var mi: MeshInstance3D = parts[p]
		if mi.mesh == null or p == "tail" or p.begins_with("wing"):
			continue
		var b := mi.mesh.get_aabb()
		b.position = (b.position + mi.position) * _size()
		b.size *= _size()
		_box = b if _box.size == Vector3.ZERO else _box.merge(b)
	return _box

## какого размера он в дороге: size — доля своего роста, но не больше tall метров в длину и в высоту
func ride_scale(size: float, tall: float) -> float:
	var b := _body_box().size
	return minf(size, tall / maxf(0.01, maxf(b.x, maxf(b.y, b.z))))

## шар вместо тела: радиус, м. Ниже — где середина у сидящего
func ball() -> float:
	var b := _body_box().size
	return 0.48 * pow(maxf(0.001, b.x * b.y * b.z), 1.0 / 3.0)

## сколько места занимает на земле: полуширина без хвоста и крыльев, м
func ground_r() -> float:
	var b := _body_box().size
	return (b.x + b.z) * 0.25

static var _seated := {}
## сидящий, от середины шара, м: low — сколько до низа (без лап, они по бокам), front — до груди, back — до спины, wide — полуширина.
## Меряется по самим кубикам: длинные сидят столбиком, и по их размеру этого не угадать
func seated() -> Dictionary:
	var key := hash([def.id, def.form, def.own_vox, def.size, big, AnimeBeast.of(def) if AnimeBeast.friend_on(def) else ""])
	if _seated.has(key):
		return _seated[key]
	var mood := [doze, thrill, chill, peek]
	calm()
	sit(0.0, 1.0, true, Vector3.ZERO)
	doze = mood[0]
	thrill = mood[1]
	chill = mood[2]
	peek = mood[3]
	var out := {"low": 0.0, "front": 0.0, "back": 0.0, "wide": 0.0}
	var mid := ball_mid()
	var inv := global_transform.affine_inverse()
	var pts := PackedVector3Array()
	for m: MeshInstance3D in _inner.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null and m.is_visible_in_tree() and not (m.name.begins_with("leg") or m.name.begins_with("tail") or m.name.begins_with("wing")):
			pts.append_array((inv * m.global_transform) * m.mesh.get_faces())
	for p in pts:
		out["low"] = maxf(out["low"], mid.y - p.y)
	for p in pts:
		out["wide"] = maxf(out["wide"], absf(p.x))
		if p.y < mid.y - float(out["low"]) + 0.8:      # на высоте спины героя
			out["front"] = maxf(out["front"], -p.z)
			out["back"] = maxf(out["back"], p.z)
	if pts.is_empty():
		var b := _body_box().size
		out = {"low": b.y * 0.5, "front": b.z * 0.5, "back": b.z * 0.5, "wide": b.x * 0.5}
	_seated[key] = out
	return out

func ball_mid() -> Vector3:
	return Vector3(0, _body_box().get_center().y - _drop(), 0)

# длинные (на четырёх лапах) сидят столбиком: насколько задирают перед, рад
func _rear() -> float:
	var b := _body_box().size
	return clampf((b.z / maxf(0.01, b.y) - 0.8) * 1.6, 0.0, 1.0) * REAR

# сидя опускается: лапы больше не под ним
func _drop() -> float:
	if fig != null or not parts.has("leg_l"):
		return maxf(0.0, _body_box().position.y)
	return (parts["leg_l"] as Node3D).position.y * _size() * 0.7

## k — насколько уже сел (0…1), astride — верхом, push — куда толкает (ускорение в своих осях), flat — сплющило (меньше нуля) или вытянуло
func sit(delta: float, k: float, astride: bool, push: Vector3, flat := 0.0) -> void:
	if _inner == null:
		return
	_t += delta
	cheer = maxf(0.0, cheer - delta)
	lunge = 0.0
	flash = 0.0
	leap = 0.0
	_go = 0.0
	_head = lerp_angle(_head, clampf(look_yaw if gaze == INF else gaze, -1.1, 1.1) * (1.0 - doze), minf(1.0, delta * 4.0))
	_low = move_toward(_low, eat, delta * 2.5)
	eat = 0.0
	_eyes_tick(delta)
	_wag += delta * (2.0 + 9.0 * _glad + 12.0 * thrill)
	_glad = move_toward(_glad, 1.0 if cheer > 0.0 else 0.0, delta * 4.0)      # плавно: иначе в начале и в конце радости его дёргало бы
	var hop := pow(sin(_t * 6.0), 2.0) * 0.05 * _glad
	var s := 1.0 + lerpf(sin(_t * 2.6) * 0.018, sin(_t * 1.3) * 0.035 - 0.05, doze) - clampf(push.y, -12.0, 12.0) * 0.008 + hop + flat + 0.07 * thrill - 0.07 * chill
	var up := _rear() * k * (1.0 - 0.85 * doze * (0.0 if astride else 1.0))      # спит на земле — ложится, а в башенке остаётся столбиком
	_inner.position = Vector3(_shiver(), -_drop() * k + hop + _body_box().end.z * sin(up) * 0.75, -_body_box().get_center().z * k) + peek
	_inner.rotation = Vector3(up + clampf(-push.z, -8.0, 8.0) * 0.02 - (0.15 * doze + 0.12 * _low if fig != null else 0.0), _head * 0.25, clampf(push.x, -10.0, 10.0) * 0.022 + 0.1 * doze * _side)   # назад при разгоне, наружу в повороте
	if fig != null:
		var m: Node3D = fig.get_meta("m3d") if fig.has_meta("m3d") else null
		if m != null:
			MobModel.animate(m, 0.0, 0.0, 0.0, _t, false)
		_inner.scale = Vector3(1.0 / sqrt(s), s, 1.0 / sqrt(s)) * def.size
	else:
		_inner.scale = Vector3(1.0 / sqrt(s), s, 1.0 / sqrt(s)) * _size()
		var out := 0.75 if astride else 0.2
		_turn("leg_l", Vector3(1.1 * k, 0, -out * k))
		_turn("leg_r", Vector3(1.1 * k, 0, out * k))
		var w := 0.12 + 0.05 * sin(_t * 3.0) + 0.5 * pow(sin(_t * 6.0), 2.0) * _glad + thrill * (0.75 + 0.18 * sin(_t * 19.0))
		_turn("wing_l", Vector3(0, 0, -w))
		_turn("wing_r", Vector3(0, 0, w))
		_turn("head", Vector3(sin(_t * 1.4) * 0.03 - up * 0.9 - 0.32 * doze - _low * (0.4 + 0.12 * sin(_t * 11.0)) + thrill * (0.16 + 0.025 * sin(_t * 23.0)) - 0.15 * chill, _head, sin(_t * 0.8) * 0.06 + 0.16 * doze * _side))
		_turn("tail", Vector3(0.25 * k + 0.35 * thrill, sin(_wag) * 0.2 * (1.0 - doze), 0))
		if post != null:
			post.fold = k
			post.hop = false
			post.ran = 0.0
			post.swing(self, delta, _inner.rotation.x, 0.0)
			post.burn(self, delta, _inner.rotation.x, clampf(_post_l.light_energy / 5.0, 0.0, 1.2) if _post_l != null else 0.0)
			_post_pose()
	_flames()

## спокойно: снять всё настроение разом
func calm() -> void:
	doze = 0.0
	thrill = 0.0
	chill = 0.0
	peek = Vector3.ZERO
	gaze = INF

func _shiver() -> float:
	return sin(_t * 41.0) * 0.007 * chill

# ───── ГЛАЗА: закрываются во сне, моргают ─────
# Закрытые глаза — второй меш головы: белки и зрачки закрашены шерстью, снизу остаётся тёмная щёлка. Собирается в стороннем потоке,
# когда понадобился в первый раз. У приручённых врагов и у своей модели без красок глаз (EYE_COL) глаза не закрываются

const EYE_COL := Color8(26, 22, 34)
const SHINE_COL := Color8(250, 250, 246)
static var _shut := {}      # ключ облика → {task, mesh}

var blinks := false         # моргает: друзья рядом
var _blink := 2.0
var _open: Mesh             # голова с открытыми глазами
var _side := 1.0             # на какой бок клонится во сне

func _eyes_tick(delta: float) -> void:
	if fig != null or not blinks and doze <= 0.0 and _open == null or not parts.has("head"):
		return
	_blink -= delta
	if _blink < -0.12:
		_blink = randf_range(1.5, 6.0)
	var shut := doze > 0.45 or blinks and _blink < 0.0
	var h: MeshInstance3D = parts["head"]
	if shut == (_open != null):
		return
	if not shut:
		h.mesh = _open
		_open = null
		return
	var m := _shut_head(def, rare)
	if m != null:
		_open = h.mesh
		h.mesh = m

static func _shut_head(d: CreatureDef, rare_one: bool) -> Mesh:
	var k0 := _key(d, rare_one)
	var h: int = k0[0]
	if AnimeBeast.friend_on(d):
		return AnimeBeast.shut_head(d, k0[1])
	if not _shut.has(h):
		var w := {"mesh": null}
		w["task"] = WorkerThreadPool.add_task(func() -> void: w["mesh"] = _shut_make(d, k0))
		_shut[h] = w
	var q: Dictionary = _shut[h]
	if q.has("task"):
		if not WorkerThreadPool.is_task_completed(q["task"]):
			return null
		WorkerThreadPool.wait_for_task_completion(q["task"])
		q.erase("task")
	return q["mesh"]

static func _shut_make(d: CreatureDef, k0: Array) -> Mesh:
	var w := _begin(d, k0[1], k0[2])
	var cells: Dictionary = ((w["src"] as Dictionary)["pieces"] as Dictionary).get("head", {})
	var pal: Array = w["pal"]
	var eye := {}
	for i in pal.size():
		var c: int = (pal[i] as Color).to_rgba32()
		if c == EYE_COL.to_rgba32() or c == SHINE_COL.to_rgba32():
			eye[i] = true
	# столбик глаза: нижний кубик — щёлка, выше — веко цвета того, что над глазом
	var out := cells.duplicate()
	var some := false
	for c: Vector3i in cells:
		if not eye.has(int(cells[c])):
			continue
		some = true
		var above := false          # ниже есть ещё глаз: значит, это уже веко
		for z in range(-3, 4):
			above = above or eye.has(int(cells.get(c + Vector3i(0, -1, z), -1)))
		if not above:
			continue
		out[c] = _lid(cells, eye, c)
	if not some:
		return null
	return _piece({"joints": w["src"]["joints"], "pieces": {"head": out}, "s": w["src"]["s"]}, "head", pal, w["lit"])[0]

# краска кубика рядом с глазом: сбоку или сверху
static func _lid(cells: Dictionary, eye: Dictionary, c: Vector3i) -> int:
	for r in range(1, 8):
		for o: Vector3i in [Vector3i(0, r, 0), Vector3i(0, r, 1), Vector3i(r, 0, 0), Vector3i(-r, 0, 0), Vector3i(0, r, 2)]:
			if cells.has(c + o) and not eye.has(int(cells[c + o])):
				return cells[c + o]
	return 1

func rare_col(f: String) -> Color:
	return def.get("rare_" + f) if rare and ("rare_" + f) in def else def.get(f)

func _turn(p: String, r: Vector3) -> void:
	if parts.has(p):
		(parts[p] as Node3D).rotation = r

# ───── СБОРКА ─────

static func kit_of(d: CreatureDef, rare_one: bool) -> Dictionary:
	while not warm(d, rare_one):
		pass
	return _kits[_key(d, rare_one)[0]]

# облик → [ключ, свои цвета, есть ли своя модель]
static func _key(d: CreatureDef, rare_one: bool) -> Array:
	var own := d.own_vox != "" and FileAccess.file_exists(d.own_vox)
	var cols: Array = []
	for f: String in FIELDS:
		cols.append(d.get("rare_" + f) if rare_one and ("rare_" + f) in d else d.get(f))
	var key := [d.form, d.own_vox if own else "", FileAccess.get_modified_time(d.own_vox) if own else 0, d.own_voxel]
	for c: Color in cols:
		key.append(c.to_rgba32())
	if AnimeBeast.friend_on(d):
		key.append(AnimeBeast.of(d))       # расписанная фигура своя у каждого имени и возраста
	return [hash(key), cols, own]

static var _half := {}      # недособранные облики: ключ → {src, pal, lit, left: какие куски остались, kit}

## собрать облик заранее, по куску за вызов: целиком это 10–30 мс, рывок кадра. true — готов
static func warm(d: CreatureDef, rare_one: bool) -> bool:
	var k0 := _key(d, rare_one)
	var h: int = k0[0]
	if _kits.has(h):
		return true
	if AnimeBeast.friend_on(d):
		_kits[h] = AnimeBeast.friend(d, k0[1])       # расписанная фигура вместо кубиков
		return true
	if not _half.has(h):
		_half[h] = _begin(d, k0[1], k0[2])
		return false
	var w: Dictionary = _half[h]
	var left: Array = w["left"]
	if not left.is_empty():
		var p: String = left.pop_front()
		w["kit"][p] = _piece(w["src"], p, w["pal"], w["lit"])
	if left.is_empty():
		_kits[h] = w["kit"]
		_half.erase(h)
		return true
	return false

static func _begin(d: CreatureDef, cols: Array, own: bool) -> Dictionary:
	var src := {}
	if own:
		var nm := d.own_vox.get_file().get_basename()
		var mm := nm.get_slice("@", 1) if "@" in nm else ""
		src = BirdLook.from_vox(d.own_vox, clampf(float(mm) * 0.001, 0.01, 0.2) if mm.is_valid_float() and float(mm) > 0.0 else d.own_voxel)
	if src.is_empty():
		src = simple(d.form)
	var pal: Array = (src["palette"] as Array).duplicate()
	var lit := {}
	for i in pal.size():
		var c: int = (pal[i] as Color).to_rgba32()
		if c == GLOW_KEY.to_rgba32():
			lit[i] = true
		for k in FIELDS.size():
			if c == (BirdLook.KEYS[k] as Color).to_rgba32():
				pal[i] = cols[k]
	return {"src": src, "pal": pal, "lit": lit, "left": (src["pieces"] as Dictionary).keys(), "kit": {}}

static func _piece(src: Dictionary, p: String, pal: Array, lit: Dictionary) -> Array:
	var at: Vector3i = src["joints"][p]
	var dull := {}
	var bright := {}
	for c: Vector3i in src["pieces"][p]:
		(bright if lit.has(int(src["pieces"][p][c])) else dull)[c] = src["pieces"][p][c]
	var s := float(src["s"])
	return [BirdLook._mesh(dull, at, pal, s), Vector3(at) * s, BirdLook._mesh(bright, at, pal, s)]

# ───── ПРОСТЫЕ ФИГУРКИ ─────

static func _b(d: Dictionary, x: float, y: float, z: float, rx: float, ry: float, rz: float, v: int) -> void:
	BirdLook._ball(d, Vector3(x, y, z), Vector3(rx, ry, rz), v)

# глаз на поверхности: вертикальный, с бликом. z — где лицо, x — от середины
static func _eyes(d: Dictionary, x: int, y: int, w: int, h: int, zmin := -40) -> void:
	for sx: int in [-1, 1]:
		for i in w:
			for j in h:
				if (i == 0 or i == w - 1) and (j == 0 or j == h - 1) and w > 2:
					continue
				var c := Vector3i((x + i) if sx > 0 else (-x - i - 1), y + j, zmin)
				while c.z < 10 and not d.has(c):
					c.z += 1
				if c.z >= 10:
					continue
				var shine := i == w / 2 and j == h - 2 or h > 4 and j == h - 3 and i == (0 if sx > 0 else w - 1)
				d[c] = SHINE if shine else EYE

# пятно на поверхности спереди
static func _face(d: Dictionary, cx: float, cy: float, rx: float, ry: float, v: int, both := false) -> void:
	for sx: float in ([-1.0, 1.0] if both else [1.0]):
		for y in range(int(floor(cy - ry)), int(ceil(cy + ry)) + 1):
			for x in range(int(floor(sx * cx - rx)), int(ceil(sx * cx + rx)) + 1):
				if pow((float(x) + 0.5 - sx * cx) / rx, 2.0) + pow((float(y) + 0.5 - cy) / ry, 2.0) > 1.0:
					continue
				var c := Vector3i(x, y, -40)
				while c.z < 4 and not d.has(c):
					c.z += 1
				if c.z < 4:
					d[c] = v

# лохматость: часть кубиков на поверхности торчит наружу
static func _fluff(d: Dictionary, k: float, v: int, seed_: int) -> void:
	var out: Array[Vector3i] = []
	for c: Vector3i in d:
		for o: Vector3i in [Vector3i.UP, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.BACK]:
			if not d.has(c + o) and float(absi(hash([c, o, seed_])) % 1000) < k * 1000.0:
				out.append(c + o)
	for c in out:
		d[c] = v

# зигзаг: ломаная, которая к концу тоньше
static func _zig(d: Dictionary, pts: Array, r0: float, r1: float, v: int) -> void:
	var n := (pts.size() - 1) * 6
	for i in n + 1:
		var at := float(i) / 6.0
		var a := mini(int(at), pts.size() - 2)
		var p: Vector3 = (pts[a] as Vector3).lerp(pts[a + 1], at - float(a))
		var r := lerpf(r0, r1, float(i) / float(n))
		_b(d, p.x, p.y, p.z, r, maxf(0.9, r * 0.8), maxf(0.9, r * 0.8), v)

static func simple(form: int) -> Dictionary:
	var pal: Array = [Color.BLACK]
	pal.append_array(BirdLook.KEYS)
	pal.append_array([Color8(26, 22, 34), Color8(250, 250, 246), GLOW_KEY])
	var pc := {}
	var jt := {}
	var b := {}
	var h := {}
	var t := {}
	var w := {}
	var l := {}
	match form:
		0:   # пушистый шар: одна большая голова на лапках, хохолок и круглый хвост
			_b(h, 0, 11, 0, 9.5, 9, 9, 1)
			_fluff(h, 0.22, 1, 1)
			_b(h, 0, 7, -3.5, 6.5, 5, 6.5, 3)
			_face(h, 0, 8.5, 6.5, 5, 3)
			for sx: int in [-1, 1]:
				_b(h, sx * 6.5, 19, 1, 2.6, 3.4, 1.8, 1)
				_b(h, sx * 6.5, 19, -0.6, 1.5, 2.2, 0.9, 4)
			for i in 6:
				_b(h, sin(i * 1.3) * 0.8, 19.5 + i * 0.8, -1 + i * 0.55, 1.7 - i * 0.16, 1.2, 1.7 - i * 0.16, 2)
			_eyes(h, 3, 9, 3, 5)
			_face(h, 7.0, 8.5, 1.4, 1.0, 4, true)
			_face(h, 0, 8.6, 1.1, 0.7, 5)
			_b(t, 0, 9, 11, 3.2, 3.2, 3.2, 2)
			_fluff(t, 0.3, 3, 2)
			_b(l, -4, 1.4, -1, 2.4, 1.8, 3.2, 6)
			jt = {"head": Vector3i(0, 3, 0), "tail": Vector3i(0, 9, 8), "leg_l": Vector3i(-4, 2, 1)}
		1:   # листоухий: зверёк с длинными ушами-листьями и хвостом-веткой
			_b(b, 0, 8, 3, 4.8, 4.8, 7, 1)
			_b(b, 0, 6.5, -1, 3.8, 4, 4.5, 3)
			for c: Vector3i in b.keys():
				if c.y >= 10 and posmod(c.z, 4) < 2:
					b[c] = 2
			_b(h, 0, 16, -5, 6.6, 5.8, 5.8, 1)
			_b(h, 0, 13.8, -8.6, 3.4, 2.6, 3.2, 3)
			for sx: int in [-1, 1]:
				for i in 14:      # ухо-лист: широкий посередине, острый на конце, жилка светлее
					var a := float(i) / 13.0
					var q := Vector3(sx * (3.6 + a * 5.5), 20.0 + a * 10.0 - a * a * 2.5, -4.0 + a * 5.5)
					_b(h, q.x, q.y, q.z, 0.7 + sin(a * PI) * 2.9, 1.0, 0.9 + sin(a * PI) * 0.4, 4)
					h[Vector3i((q + Vector3(0, 0, -0.9 - sin(a * PI) * 0.4)).floor())] = 3
			_eyes(h, 3, 14, 3, 5)
			_face(h, 0, 14.6, 1.1, 0.8, 5)
			_face(h, 5.4, 13.4, 1.1, 0.9, 4, true)
			for i in 12:
				var a := float(i) / 11.0
				_b(t, 0, 9 + a * 11.0, 9 + sin(a * 2.4) * 5.0, 0.9 + sin(a * PI) * 2.7, 1.3, 1.1 + sin(a * PI) * 1.2, 1 if i < 5 else 4)
			for z: int in [-3, 6]:
				BirdLook._brick(l, Vector3i(-5, 0, z), Vector3i(-2, 6, z + 3), 1)
				BirdLook._brick(l, Vector3i(-5, 0, z - 1), Vector3i(-2, 2, z + 3), 6)
			jt = {"head": Vector3i(0, 12, -2), "tail": Vector3i(0, 9, 8), "leg_l": Vector3i(-3, 6, 3)}
		2:   # капля: гладкая, с хвостиком наверху, плавники и хвост-русалка
			_b(h, 0, 9, 0, 8.6, 8.2, 8.4, 1)
			for i in 12:
				var a := float(i) / 11.0
				_b(h, 0, 15 + a * 10.0, a * a * 7.0, 5.6 * pow(1.0 - a, 0.8) + 0.7, 1.6, 5.4 * pow(1.0 - a, 0.8) + 0.7, 1 if i < 9 else 4)
			_b(h, 0, 6, -3, 6.4, 5, 6.2, 3)
			_face(h, 0, 6.5, 6.2, 4.6, 3)
			for c: Vector3i in h.keys():
				if h[c] == 1 and c.z > 1 and (c.y / 3 + c.x) % 5 == 0:
					h[c] = 2
			_eyes(h, 4, 8, 3, 5)
			_face(h, 0, 7, 2.0, 0.6, 5)
			_face(h, 7.0, 6.6, 1.2, 1.0, 4, true)
			for i in 7:
				_b(w, -9 - i * 0.8, 8 - i * 0.5, 0.5 + i * 0.3, 1.2, 2.8 - i * 0.28, 1.0, 4 if i > 3 else 2)
			for sx: int in [-1, 1]:
				for i in 7:
					_b(t, sx * (0.6 + i * 0.75), 5 + i * 0.55, 8.5 + i * 0.9, 1.6, 0.9, 1.6, 4 if i > 3 else 2)
			_b(l, -4, 0.8, -3, 2.6, 1.3, 3, 6)
			jt = {"head": Vector3i(0, 2, 0), "tail": Vector3i(0, 5, 8), "wing_l": Vector3i(-8, 9, 0), "leg_l": Vector3i(-4, 1, 0)}
		3:   # рогатый: крепыш с каменными плитами на спине и широким лбом
			_b(b, 0, 10, 3, 8.2, 6.8, 9.5, 1)
			_b(b, 0, 6.8, 1, 6.6, 4.6, 8, 3)
			for q: Array in [[0, 16, -1, 4.2, 2.6, 3.2], [-4.5, 15, 4, 3, 2.6, 3], [4.5, 15, 3, 3, 2.6, 3], [0, 16, 6.5, 3.8, 3, 3.4], [0, 13.5, 11, 3, 2.6, 2.4]]:
				_b(b, q[0], q[1], q[2], q[3], q[4], q[5], 2)
			for c: Vector3i in b.keys():       # мох на плитах сверху
				if b[c] == 2 and not b.has(c + Vector3i.UP) and absi(hash(c)) % 5 < 2:
					b[c] = 4
			_b(h, 0, 13, -9, 7, 6, 5.6, 1)
			_b(h, 0, 16.6, -10.4, 6, 3.4, 4.4, 2)
			_b(h, 0, 10, -12.6, 4.6, 3, 3, 3)
			for sx: int in [-1, 1]:
				for i in 9:
					var a := float(i) / 8.0
					_b(h, sx * (5.5 + sin(a * 2.2) * 4.0), 17 + a * 5.0, -9.5 - a * a * 5.0, 1.9 - a * 1.1, 1.7 - a * 0.9, 1.9 - a * 1.1, 5)
			_eyes(h, 4, 11, 3, 3)
			_face(h, 1.6, 10.4, 0.7, 0.7, 5, true)
			_b(t, 0, 10, 13.5, 1.8, 1.8, 2.4, 2)
			for z: int in [-5, 6]:
				BirdLook._brick(l, Vector3i(-8, 0, z), Vector3i(-3, 7, z + 5), 1)
				BirdLook._brick(l, Vector3i(-8, 0, z - 1), Vector3i(-3, 2, z + 5), 6)
			jt = {"head": Vector3i(0, 11, -5), "tail": Vector3i(0, 10, 11), "leg_l": Vector3i(-5, 7, 3)}
		4:   # крылатый: ночной мотылёк-лисичка, усики и хвост светятся
			_b(b, 0, 7, 3, 3.8, 3.8, 5.5, 1)
			_b(b, 0, 9, -1.5, 4.8, 3, 3.2, 3)
			_fluff(b, 0.2, 3, 5)
			_b(h, 0, 13, -4, 5.6, 5, 5, 1)
			_b(h, 0, 11.4, -7.4, 2.8, 2.2, 2.4, 3)
			for sx: int in [-1, 1]:
				_b(h, sx * 4.2, 18, -3, 1.9, 3.2, 1.3, 1)
				_b(h, sx * 4.2, 18, -4.1, 1.0, 2.0, 0.7, 4)
				for i in 8:
					_b(h, sx * (1.6 + i * 0.45), 17.5 + i * 0.9, -6.5 - i * 0.55, 0.6, 0.7, 0.6, 5)
				_b(h, sx * 5.2, 25.2, -11, 1.6, 1.6, 1.6, GLOW)
			_eyes(h, 3, 11, 3, 5)
			_face(h, 0, 11.8, 0.9, 0.6, 5)
			for y in range(-4, 15):          # крылья: верхнее большое, нижнее поменьше
				for x in range(0, 15):
					var up := pow((x - 7.0) / 7.5, 2.0) + pow((y - 7.5 - x * 0.35) / 5.5, 2.0)
					var dn := pow((x - 4.5) / 5.0, 2.0) + pow((y + 0.2) / 4.2, 2.0)
					if minf(up, dn) <= 1.0:
						var e := minf(up, dn) > 0.62
						var spot := pow(x - 8.0, 2.0) + pow(y - 10.5, 2.0) < 5.0
						w[Vector3i(-4 - x, 8 + y - 2, 1 + x / 6)] = GLOW if spot else (4 if e else 2)
			for i in 7:
				_b(t, 0, 7 + i * 0.3, 8.5 + i * 1.1, 1.6 + sin(i * 0.5) * 1.2, 1.5 + sin(i * 0.5) * 1.2, 1.4, 1 if i < 5 else 3)
			_b(t, 0, 9.3, 17, 2, 2, 2, GLOW)
			jt = {"head": Vector3i(0, 9, -2), "tail": Vector3i(0, 7, 7), "wing_l": Vector3i(-3, 9, 1)}
		5:   # тучка: зверёк в облачной гриве, рожки-разряды светятся
			_b(b, 0, 8, 4, 4.8, 4.6, 6.4, 1)
			for q: Array in [[0, 12, -1, 7.5, 5, 4.5], [-5.5, 10, 0, 4.4, 4.2, 4.2], [5.5, 10, 0, 4.4, 4.2, 4.2], [-3, 15.5, 2, 4.2, 3.8, 3.8], [3.4, 16, 1.5, 4.4, 4, 4], [0, 7, -1, 5, 3.4, 3.6], [0, 12.5, 6, 4.6, 3.8, 4]]:
				_b(b, q[0], q[1], q[2], q[3], q[4], q[5], 3)
			for c: Vector3i in b.keys():
				if b[c] == 3 and c.y < 9:
					b[c] = 2
			_b(h, 0, 13, -6, 5.6, 5, 4.6, 1)
			_b(h, 0, 11.2, -9, 2.8, 2.2, 2.2, 4)
			_eyes(h, 3, 12, 3, 4)
			_face(h, 0, 11.8, 0.9, 0.6, 5)
			for sx: int in [-1, 1]:
				_b(h, sx * 6.0, 15.5, -5, 2.6, 1.7, 1.4, 1)
				var q := Vector3(sx * 2.8, 17.5, -7)
				for st: Vector2 in [Vector2(1.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 1.0), Vector2(-1.0, 0.7), Vector2(-1.0, 0.7), Vector2(1.0, 1.2), Vector2(1.0, 1.2), Vector2(0.8, 1.2)]:
					q += Vector3(sx * st.x, st.y, 0.15)
					_b(h, q.x, q.y, q.z, 0.95, 0.9, 0.8, GLOW)
			for q: Array in [[0, 9, 11.5, 3, 2.8, 3], [1.5, 11.5, 14, 3.2, 3, 3], [-1.5, 13, 15.5, 2.6, 2.4, 2.4]]:
				_b(t, q[0], q[1], q[2], q[3], q[4], q[5], 3)
			for z: int in [-2, 6]:
				BirdLook._brick(l, Vector3i(-5, 0, z), Vector3i(-2, 6, z + 3), 1)
				BirdLook._brick(l, Vector3i(-5, 0, z - 1), Vector3i(-2, 2, z + 3), 6)
			jt = {"head": Vector3i(0, 10, -3), "tail": Vector3i(0, 9, 9), "leg_l": Vector3i(-3, 6, 3)}
		6:   # плоский: песчаный ползун с ушами-парусами и гребнем
			_b(b, 0, 4.6, 2, 7.4, 4, 10, 1)
			_b(b, 0, 2.6, 1, 6, 2.6, 9, 3)
			for c: Vector3i in b.keys():
				if b[c] == 1 and posmod(c.z + absi(c.x) / 2, 4) == 0:
					b[c] = 2
			for i in 6:
				_b(b, 0, 9 + sin(i * 0.6) * 0.8, -4 + i * 2.6, 0.9, 2.2 - absf(i - 2.5) * 0.35, 1.5, 4)
			_b(h, 0, 7, -10, 6, 4.6, 5, 1)
			_b(h, 0, 5.2, -12.5, 4.6, 2.6, 3.6, 3)
			for sx: int in [-1, 1]:
				for y in 11:
					for x in 9:
						if pow((x - 3.5) / 4.8, 2.0) + pow((y - 4.8) / 5.6, 2.0) <= 1.0:
							h[Vector3i((5 + x) if sx > 0 else (-6 - x), 8 + y, -9 + x / 3)] = 4 if (x + y) % 4 != 0 else 2
			_eyes(h, 3, 7, 3, 4)
			_face(h, 1.2, 6, 0.6, 0.6, 5, true)
			for i in 11:
				_b(t, 0, 4.5 - i * 0.12, 11 + i * 1.1, 3.0 - i * 0.22, 2.2 - i * 0.14, 1.4, 1 if i % 3 != 0 else 2)
			for z: int in [-6, 5]:
				_b(l, -8, 1.6, z, 2.6, 1.8, 2.4, 6)
			jt = {"head": Vector3i(0, 6, -6), "tail": Vector3i(0, 4, 10), "leg_l": Vector3i(-6, 3, 0)}
		8:   # парусник: лёгкий длинноногий зверёк с парусом во всю спину и хвостом-рулём
			_b(b, 0, 10, 2, 4.2, 3.8, 8, 1)
			_b(b, 0, 8.4, 0, 3.2, 3, 6.6, 3)
			for z in range(-5, 13):          # парус: спицы и тонкая ткань между ними
				var a := (z + 5) / 17.0
				var top := 11.0 + 15.0 * sin(pow(a, 0.72) * PI)
				for y in range(12, int(top) + 1):
					var spoke := (z + 5) % 4 == 0
					b[Vector3i(0, y, z + (y - 12) / 5)] = 2 if spoke else (3 if y > int(top) - 2 else 4)
					if spoke and y < top - 3.0:
						b[Vector3i(-1, y, z + (y - 12) / 5)] = 2
			_b(b, 0, 13, -4.5, 3, 3.6, 3, 1)
			_b(h, 0, 18, -7, 5, 4.4, 4.8, 1)
			_b(h, 0, 16.4, -10.6, 2.8, 2.2, 3.2, 3)
			for sx: int in [-1, 1]:
				for i in 9:                  # уши назад, как вымпелы
					var a := float(i) / 8.0
					_b(h, sx * (3.4 + a * 4.2), 21 + a * 3.4, -5.5 + a * 7.5, 1.9 - a * 1.2, 1.3 - a * 0.6, 1.5, 1 if i < 6 else 4)
				_b(h, sx * 2.0, 22.4, -8.5, 0.8, 1.8, 0.8, 2)
			_eyes(h, 3, 17, 3, 4)
			_face(h, 0, 17.2, 0.9, 0.6, 5)
			_face(h, 4.2, 15.8, 1.0, 0.8, 4, true)
			for i in 9:
				_b(t, 0, 10.5 + i * 0.7, 10 + i * 1.0, 1.4, 1.4, 1.2, 1)
			for y in range(0, 9):
				for z in range(0, 7):
					if absi(y - 4) + absi(z - 3) < 6:
						t[Vector3i(0, 14 + y, 17 + z)] = 2 if absi(y - 4) + absi(z - 3) == 5 else 4
			for z: int in [-4, 7]:
				BirdLook._brick(l, Vector3i(-4, 0, z), Vector3i(-2, 9, z + 2), 1)
				BirdLook._brick(l, Vector3i(-5, 0, z - 1), Vector3i(-2, 2, z + 2), 6)
			jt = {"head": Vector3i(0, 14, -5), "tail": Vector3i(0, 10, 9), "leg_l": Vector3i(-3, 9, 2)}
		9:   # овечка: облако шерсти на коротких ножках, чёлка и мягкие ушки в стороны
			_b(b, 0, 10.5, 3, 7.4, 6.4, 8.6, 1)
			for q: Array in [[-5.5, 11, -1, 3.6], [5.5, 11, -1, 3.6], [-6, 11, 6, 3.8], [6, 11, 6, 3.8], [0, 15.6, -1, 3.8], [-3, 15.2, 6, 3.8], [3.4, 15.4, 3, 3.6], [0, 13, 10.5, 3.8], [-4, 7, 8, 3.2], [4, 7, 1, 3.2]]:
				_b(b, q[0], q[1], q[2], q[3], q[3], q[3], 1)
			for c: Vector3i in b.keys():   # завитки: в ложбинках шерсть темнее
				if (c.y < 7 or (posmod(c.x + c.y / 2, 5) == 0 and posmod(c.z + c.y, 4) == 0)):
					b[c] = 2
			_fluff(b, 0.025, 1, 21)
			_b(h, 0, 14, -8.4, 4.6, 5.2, 4.8, 3)
			_b(h, 0, 12.2, -11.6, 3.0, 2.8, 2.6, 3)
			for q: Array in [[0, 19, -7, 4.6, 2.8, 4.0], [-2.6, 18.8, -9.4, 2.4, 2.0, 2.2], [2.6, 18.8, -9.4, 2.4, 2.0, 2.2], [0, 20.4, -8.6, 2.8, 2.0, 2.6]]:
				_b(h, q[0], q[1], q[2], q[3], q[4], q[5], 1)
			for sx: int in [-1, 1]:
				for i in 6:
					_b(h, sx * (4.6 + i * 0.85), 16.2 - i * 0.42, -6.8, 1.5 - absf(i - 2.5) * 0.12, 1.5 - i * 0.1, 0.9, 3)
				_b(h, sx * 7.0, 15.0, -7.6, 1.7, 0.8, 0.6, 4)
			_eyes(h, 2, 13, 2, 3)
			_face(h, 3.6, 12.4, 1.0, 0.8, 4, true)
			_face(h, 0, 12.6, 1.2, 0.8, 5)
			_b(t, 0, 12, 13.8, 2.4, 2.2, 2.4, 1)
			for z: int in [-3, 7]:
				BirdLook._brick(l, Vector3i(-5, 0, z), Vector3i(-2, 6, z + 3), 6)
			jt = {"head": Vector3i(0, 12, -4), "tail": Vector3i(0, 12, 12), "leg_l": Vector3i(-3, 6, 3)}
		10:   # ластоног: круглый щенок на животе, на лбу хрусталик, хвост веером
			for i in 9:
				var a := float(i) / 8.0
				_b(b, 0, 6.6 - a * 2.6, -1 + a * 12.0, 7.0 - a * 4.2, 6.2 - a * 3.6, 4.2, 1)
			_b(b, 0, 4.6, -1.0, 5.8, 4.4, 5.6, 3)
			_fluff(b, 0.12, 1, 5)
			for q: Array in [[-3, 11, 4], [2, 11.6, 3], [0, 10, 8], [4, 9, 6]]:
				_b(b, q[0], q[1], q[2], 1.5, 1.2, 1.5, 2)
			_b(h, 0, 14, -4, 6.6, 6.0, 6.0, 1)
			_b(h, 0, 12, -8.2, 4.0, 3.0, 3.2, 3)
			_fluff(h, 0.08, 1, 11)
			for i in 7:                          # хрусталик
				var a := float(i) / 6.0
				_b(h, 0, 19 + i, -5.5 + a * 1.2, 1.2 * (1.0 - a) + 0.35, 0.7, 1.2 * (1.0 - a) + 0.35, GLOW)
			for sx: int in [-1, 1]:
				_b(h, sx * 6.2, 15.5, -2.5, 1.4, 1.2, 2.2, 2)
			_eyes(h, 3, 13, 2, 4)
			_face(h, 0, 13.4, 1.3, 0.8, 5)
			_face(h, 5.0, 11.4, 1.1, 0.8, 4, true)
			for i in 8:                          # передний ласт
				var a := float(i) / 7.0
				_b(w, -6.0 - a * 6.0, 4.6 - a * 3.4, -1.5 + a * 1.5, 1.8, 1.0, 2.6 - a * 0.9, 1 if i < 6 else 6)
			for sx: int in [-1, 1]:
				for i in 7:
					var a := float(i) / 6.0
					_b(t, sx * (0.8 + a * 4.8), 3.4 + a * 1.6, 11.5 + a * 5.0, 1.8, 0.8, 1.6, 1 if i < 5 else 4)
			jt = {"head": Vector3i(0, 9, -3), "tail": Vector3i(0, 4, 11), "wing_l": Vector3i(-5, 5, -1)}
		FLAME:   # огонёк: капля пламени на угольных башмачках, три языка сверху
			_b(h, 0, 9, 0, 8.2, 7.4, 7.6, 1)
			for i in 9:      # кверху сужается
				var a := float(i) / 8.0
				_b(h, 0, 13.0 + a * 6.0, a * 1.2, 6.6 - a * 3.6, 1.8, 6.2 - a * 3.4, 1 if i < 6 else 4)
			for c: Vector3i in h.keys():      # снизу жарче, к краям краснее
				if c.y < 5:
					h[c] = 2
			_face(h, 0, 9.0, 6.4, 5.6, 2)
			_face(h, 0, 8.4, 5.2, 4.6, 3)
			_eyes(h, 2, 8, 3, 5)
			_face(h, 0, 7.0, 1.3, 0.8, 5)
			_face(h, 5.0, 6.6, 1.1, 0.8, 4, true)
			for i in 12:     # средний язык: высокий, кончик загнут
				var a := float(i) / 11.0
				_b(t, sin(a * 2.6) * 1.6, 17.0 + a * 11.0, 1.0 + a * a * 2.0, 3.7 * pow(1.0 - a, 0.75) + 0.6, 1.3, 3.5 * pow(1.0 - a, 0.75) + 0.6, 2 if i < 3 else (1 if i < 7 else 4))
			for i in 9:      # боковой язычок
				var a := float(i) / 8.0
				_b(w, -5.6 - sin(a * 2.2) * 1.8, 12.0 + a * 7.6, 1.0 + a, 2.6 * pow(1.0 - a, 0.8) + 0.5, 1.2, 2.6 * pow(1.0 - a, 0.8) + 0.5, 1 if i < 5 else 4)
			_b(l, -3.6, 1.5, -1.2, 2.7, 1.9, 3.5, 6)
			for c: Vector3i in l.keys():      # тлеющие трещинки
				if absi(hash([c.x, c.z / 2, c.y])) % 9 == 0:
					l[c] = 4
			jt = {"head": Vector3i(0, 2, 0), "tail": Vector3i(0, 17, 1), "wing_l": Vector3i(-5, 12, 1), "leg_l": Vector3i(-4, 2, 1)}
		BOLT:   # молнёнок: зверёк с ветвистыми рожками-молниями, рожки и кончик хвоста светятся
			_b(b, 0, 7.5, 3.5, 5.0, 4.8, 6.6, 1)
			_b(b, 0, 8.4, -2.4, 4.4, 4.4, 3.2, 3)
			_fluff(b, 0.16, 1, 3)
			_b(h, 0, 15.5, -4, 6.4, 5.6, 5.6, 1)
			_b(h, 0, 13.4, -7.6, 3.6, 2.6, 2.8, 3)
			_eyes(h, 3, 14, 3, 5)
			_face(h, 0, 14.6, 1.0, 0.7, 5)
			_face(h, 5.0, 12.8, 1.1, 0.8, 4, true)
			for sx: int in [-1, 1]:
				_zig(h, [Vector3(sx * 5.0, 18, -2), Vector3(sx * 8.4, 19, -1.4), Vector3(sx * 11.6, 17.6, -0.6)], 2.0, 0.9, 1)      # ушки в стороны
				_zig(h, [Vector3(sx * 5.4, 18, -3.4), Vector3(sx * 8.4, 18.8, -2.8), Vector3(sx * 10.6, 17.8, -2)], 1.1, 0.6, 4)
				_zig(h, [Vector3(sx * 2.2, 20, -3), Vector3(sx * 3.4, 24, -2.6), Vector3(sx * 2.6, 26, -2.4), Vector3(sx * 5.8, 31, -1.6)], 1.2, 0.6, GLOW)
				_zig(h, [Vector3(sx * 3.2, 24, -2.6), Vector3(sx * 6.0, 25, -2.6), Vector3(sx * 7.6, 28, -2.6)], 0.9, 0.5, GLOW)
			_b(t, 0, 10.4, 11, 2.8, 3.4, 2.8, 3)
			_zig(t, [Vector3(0, 12, 11.5), Vector3(0, 14.5, 13.5), Vector3(0, 15, 11.8), Vector3(0, 19, 14)], 1.2, 0.5, GLOW)
			for q: Array in [[-2.8, -2.6], [-3.2, 7.0]]:
				_b(l, q[0], 2.6, q[1], 1.7, 3.0, 1.8, 1)
				_b(l, q[0], 0.8, float(q[1]) - 0.4, 1.8, 1.1, 2.1, 6)
			jt = {"head": Vector3i(0, 11, -2), "tail": Vector3i(0, 9, 9), "leg_l": Vector3i(-3, 4, 2)}
		FLAME_BIG:   # костровик: огненный зверь на угольных лапах, грива и хвост — пламя
			_b(b, 0, 11, 4, 6.0, 5.6, 9.0, 1)
			_b(b, 0, 9.4, -2, 5.0, 5.0, 5.0, 2)
			for i in 6:      # огненный хребет
				_b(b, 0, 16 + sin(i * 1.9) * 1.2, -1 + i * 2.4, 1.3, 2.6 - i * 0.2, 1.4, 4 if i % 2 == 0 else 1)
			_b(h, 0, 19, -8, 7.2, 6.4, 6.2, 1)
			_b(h, 0, 16.6, -12.4, 4.2, 3.2, 3.4, 3)
			_face(h, 0, 18.2, 6.0, 4.6, 2)
			_face(h, 0, 17.0, 4.6, 3.6, 3)
			_eyes(h, 3, 17, 3, 5)
			_face(h, 0, 17.6, 1.3, 0.8, 5)
			_face(h, 5.4, 15.8, 1.2, 0.9, 4, true)
			for sx: int in [-1, 1]:      # уши-язычки
				for i in 7:
					var a := i / 6.0
					_b(h, sx * (4.6 + a * 2.4), 23.5 + a * 6.0, -6.5 + a * 1.5, 2.4 * (1.0 - a) + 0.5, 1.2, 1.8 * (1.0 - a) + 0.5, 1 if i < 4 else 4)
			for i in 9:                  # чуб
				var a := i / 8.0
				_b(h, sin(a * 3.0) * 1.2, 24 + a * 7.0, -8.0 + a * 3.5, 2.8 * pow(1.0 - a, 0.8) + 0.5, 1.2, 2.6 * pow(1.0 - a, 0.8) + 0.5, 2 if i < 3 else (1 if i < 6 else 4))
			for q: Array in [[-6.4, 21, 0.9, 6.5], [-7.4, 16.5, 1.1, 7.0], [-5.8, 12, 1.0, 5.5]]:      # грива: три языка с каждой стороны
				for i in 8:
					var a := i / 7.0
					_b(w, float(q[0]) - a * float(q[3]) * 0.62, float(q[1]) + a * float(q[3]) * 0.5 * float(q[2]), -5.0 + a * 5.0, 2.7 * pow(1.0 - a, 0.8) + 0.5, 2.2 * pow(1.0 - a, 0.8) + 0.5, 2.6 * pow(1.0 - a, 0.8) + 0.5, 2 if i < 2 else (1 if i < 5 else 4))
			for i in 15:                 # хвост: большой язык пламени
				var a := i / 14.0
				_b(t, sin(a * 3.4) * 1.6, 12 + a * 16.0, 12.5 + sin(a * 2.6) * 5.0, 0.9 + sin(pow(a, 0.8) * PI) * 3.4, 1.5, 0.9 + sin(pow(a, 0.8) * PI) * 3.0, 3 if i < 3 else (2 if i < 6 else (1 if i < 11 else 4)))
			for z: float in [-2.6, 9.0]:
				_b(l, -3.8, 5.0, z, 2.2, 4.4, 2.3, 1)
				_b(l, -3.8, 1.7, z - 0.6, 2.7, 2.0, 3.2, 6)
			for c: Vector3i in l.keys():
				if l[c] == 6 and absi(hash([c.x, c.z / 2, c.y])) % 9 == 0:
					l[c] = 4
			jt = {"head": Vector3i(0, 14, -5), "tail": Vector3i(0, 12, 12), "wing_l": Vector3i(-5, 16, -5), "leg_l": Vector3i(-4, 8, 3)}
		BOLT_BIG:   # грозорог: стройный зверь на высоких ногах, над головой ветвится молния
			_b(b, 0, 16, 5, 5.0, 4.8, 8.4, 1)
			_b(b, 0, 13.6, 4, 3.8, 3.2, 7.0, 3)
			for i in 8:                  # шея
				var a := i / 7.0
				_b(b, 0, 17 + a * 8.0, -2.0 - a * 4.0, 3.6 - a * 0.6, 2.4, 3.4 - a * 0.6, 1)
			_b(b, 0, 18.5, -4.6, 4.2, 4.6, 3.4, 3)
			_b(b, 0, 14.6, -4.4, 2.6, 3.0, 2.4, 3)
			_fluff(b, 0.12, 1, 3)
			for q: Array in [[-3, 20, 3], [2.4, 20.2, 7], [-1.6, 19.8, 10], [3.4, 18.6, 1]]:      # крапинки на спине
				_b(b, q[0], q[1], q[2], 1.2, 1.0, 1.2, 4)
			_b(h, 0, 29.5, -8.4, 6.0, 5.2, 5.4, 1)
			_b(h, 0, 27.2, -12.4, 3.4, 2.6, 3.4, 3)
			_eyes(h, 3, 28, 3, 5)
			_face(h, 0, 28.4, 1.2, 0.8, 5)
			_face(h, 4.8, 26.6, 1.1, 0.8, 4, true)
			for sx: int in [-1, 1]:
				_zig(h, [Vector3(sx * 4.6, 31.5, -6), Vector3(sx * 8.6, 32.5, -5.4), Vector3(sx * 12.0, 30.8, -4.4)], 2.0, 0.8, 1)
				_zig(h, [Vector3(sx * 5.2, 31.5, -7.4), Vector3(sx * 8.6, 32.2, -6.8), Vector3(sx * 11.0, 31.0, -5.8)], 1.1, 0.6, 4)
				_zig(h, [Vector3(sx * 2.4, 34, -7.5), Vector3(sx * 5.0, 39, -6.5), Vector3(sx * 4.0, 42, -6), Vector3(sx * 9.0, 48, -4.6), Vector3(sx * 8.0, 51, -4.2), Vector3(sx * 10.5, 56, -3.4)], 1.5, 0.6, GLOW)
				_zig(h, [Vector3(sx * 5.0, 39, -6.5), Vector3(sx * 10.0, 40.5, -6.5), Vector3(sx * 13.5, 46, -6.2)], 1.1, 0.5, GLOW)
				_zig(h, [Vector3(sx * 4.4, 42, -6), Vector3(sx * 2.2, 46, -5.4), Vector3(sx * 3.4, 50, -5)], 0.9, 0.5, GLOW)
				_zig(h, [Vector3(sx * 9.0, 48, -4.6), Vector3(sx * 13.0, 50, -4.2), Vector3(sx * 15.0, 54, -3.8)], 0.9, 0.5, GLOW)
			_b(t, 0, 18.5, 13.6, 3.0, 3.4, 3.0, 3)
			_zig(t, [Vector3(0, 20, 14), Vector3(0, 23.5, 17), Vector3(0, 24, 14.8), Vector3(0, 30, 18.5)], 1.5, 0.5, GLOW)
			for z: float in [-1.6, 10.5]:
				_b(l, -3.2, 10.5, z, 2.0, 4.0, 2.4, 1)
				_b(l, -3.2, 5.0, z, 1.3, 5.0, 1.4, 1)
				_b(l, -3.2, 1.0, z - 0.4, 1.8, 1.4, 2.1, 6)
				for c: Vector3i in l.keys():
					if c.y in [4, 5]:
						l[c] = GLOW
			jt = {"head": Vector3i(0, 25, -6), "tail": Vector3i(0, 17, 12), "leg_l": Vector3i(-3, 13, 4)}
		TIDE:   # приливень: широкий мягкий зверь с плавниками-крыльями, на спине удобно сидеть
			_b(b, 0, 6.4, 5, 11.0, 5.8, 14.0, 1)
			_b(b, 0, 4.2, 3, 9.4, 4.4, 13.0, 3)
			for c: Vector3i in b.keys():
				if b[c] == 1 and c.y > 6 and (posmod(c.z, 6) < 2 and absi(c.x) > 4 and absi(c.x) < 9):
					b[c] = 2
			for sx: int in [-1, 1]:      # огоньки вдоль боков
				for i in 5:
					_b(b, sx * (9.8 - absf(i - 1.6) * 0.9), 7.6, -4 + i * 4.6, 1.2, 1.1, 1.2, GLOW)
			_b(h, 0, 12, -11, 9.4, 8.2, 8.2, 1)
			_b(h, 0, 9.0, -14.4, 6.8, 5.0, 5.8, 3)
			_face(h, 0, 9.6, 6.6, 4.6, 3)
			_eyes(h, 4, 11, 3, 5)
			_face(h, 0, 10.4, 2.2, 0.7, 5)
			_face(h, 7.4, 9.0, 1.4, 1.1, 4, true)
			for i in 15:                 # гребень-волна: капля на макушке закручена назад
				var a := i / 14.0
				_b(h, 0, 19 + sin(a * 2.3) * 7.5, -11.0 + a * a * 12.0, 4.6 * pow(1.0 - a, 0.8) + 0.8, 1.7, 4.2 * pow(1.0 - a, 0.8) + 0.8, 1 if i < 6 else (2 if i < 10 else 4))
			for sx: int in [-1, 1]:      # плавнички-ушки
				for i in 7:
					var a := i / 6.0
					_b(h, sx * (8.4 + a * 5.0), 14.5 + a * 3.0, -9.5 + a * 3.0, 1.2, 2.8 - a * 1.6, 1.6, 2 if i < 4 else 4)
			for i in 14:                 # широкий плавник
				var a := i / 13.0
				_b(w, -9.5 - a * 11.0, 5.4 - a * 1.8, -1.0 + a * 6.0, 1.6, 1.3 - a * 0.3, 5.4 - a * 3.6, 1 if i < 6 else (2 if i < 10 else 4))
			_b(t, 0, 5.0, 19, 4.4, 2.8, 4.0, 1)
			for sx: int in [-1, 1]:
				for i in 11:
					var a := i / 10.0
					_b(t, sx * (1.0 + a * 9.0), 5.0 + a * 3.4, 22.0 + a * 5.6, 2.2, 1.1, 2.6 - a * 1.2, 1 if i < 4 else (2 if i < 7 else 4))
			_b(l, -6, 0.9, -3, 3.4, 1.4, 3.6, 6)
			_b(l, -6, 0.9, 11, 3.0, 1.4, 3.2, 6)
			jt = {"head": Vector3i(0, 8, -6), "tail": Vector3i(0, 5, 17), "wing_l": Vector3i(-8, 6, 1), "leg_l": Vector3i(-6, 2, 3)}
		CLOUD_BIG:   # облачень: огромное облако на ногах, рога закручены разрядами
			for q: Array in [[0, 17, 4, 10, 7.5, 11], [-7, 16, -2, 5.6, 5.4, 5.6], [7, 16, -2, 5.6, 5.4, 5.6], [-7.6, 16.5, 8, 5.4, 5.2, 5.4], [7.6, 16.5, 8, 5.4, 5.2, 5.4], [-4, 22, -1, 5.6, 4.6, 5.4], [4.6, 21.6, 2, 5.4, 4.6, 5.4], [-3.4, 21.8, 8.6, 5.4, 4.4, 5.2], [3.4, 21, 12, 5, 4.4, 4.6], [0, 15, 14, 6, 5.4, 4.6], [0, 16, -5.4, 7.4, 6.2, 4.6]]:
				_b(b, q[0], q[1], q[2], q[3], q[4], q[5], 3)
			for c: Vector3i in b.keys():      # снизу облако темнее
				if c.y < 13 or c.y < 15 and absi(hash([c.x / 2, c.z / 2])) % 3 == 0:
					b[c] = 2
			_b(h, 0, 21, -12, 7.0, 6.2, 5.8, 1)
			_b(h, 0, 18.6, -15.8, 3.8, 2.9, 2.9, 4)
			for q: Array in [[0, 27, -10.5, 4.6, 3.0, 4.0], [-4, 25.8, -9.6, 3.4, 2.8, 3.4], [4, 25.8, -9.6, 3.4, 2.8, 3.4]]:      # облачный чуб
				_b(h, q[0], q[1], q[2], q[3], q[4], q[5], 3)
			_eyes(h, 3, 20, 3, 5)
			_face(h, 0, 19.4, 1.2, 0.8, 5)
			_face(h, 5.4, 18.6, 1.1, 0.8, 4, true)
			for sx: int in [-1, 1]:
				_b(h, sx * 7.6, 20.5, -9.5, 3.4, 1.9, 1.6, 1)
				_zig(h, [Vector3(sx * 5.4, 26, -11), Vector3(sx * 10.0, 28.5, -10), Vector3(sx * 13.0, 26, -9), Vector3(sx * 13.6, 21.5, -10.5), Vector3(sx * 11.0, 19.4, -13), Vector3(sx * 9.6, 22, -14.6)], 1.9, 0.7, GLOW)
			for q: Array in [[0, 17, 19, 4.4, 4.2, 4.2], [1.6, 20.5, 22.4, 4.2, 4.0, 4.0], [-1.4, 23, 24.6, 3.2, 3.0, 3.0]]:
				_b(t, q[0], q[1], q[2], q[3], q[4], q[5], 3)
			for z: float in [-3.4, 10.5]:
				_b(l, -5.4, 6.4, z, 2.4, 5.6, 2.6, 1)
				_b(l, -5.4, 4.2, z, 3.2, 1.8, 3.4, 3)      # облачко у щиколотки
				_b(l, -5.4, 1.2, z - 0.5, 2.6, 1.6, 3.0, 6)
			jt = {"head": Vector3i(0, 18, -7), "tail": Vector3i(0, 16, 16), "leg_l": Vector3i(-5, 11, 3)}
		LampLook.STREET, LampLook.HOOK:   # фонарь на палке
			jt = {"head": LampLook.shape(form, b, h)}
		_:   # снежный: увалень с шарфом-гривой и льдинками на спине
			_b(b, 0, 9, 2, 8, 8, 8, 1)
			_b(b, 0, 7.4, -1.6, 5.8, 6, 5.6, 3)
			_fluff(b, 0.2, 1, 7)
			for q: Array in [[0, 17, 5, 5.0], [-3.5, 15.5, 7, 3.6], [3.5, 15.5, 7, 3.6], [0, 13, 9.5, 3.4]]:
				for i in int(float(q[3]) * 1.4):
					var a := float(i) / (float(q[3]) * 1.4)
					_b(b, q[0], q[1] + i * 0.8, q[2] + i * 0.7, 1.7 * (1.0 - a) + 0.4, 0.8, 1.7 * (1.0 - a) + 0.4, GLOW)
			_b(h, 0, 19, -2, 6.8, 5.8, 6, 1)
			_b(h, 0, 17.4, -4.8, 4.6, 3.8, 4, 3)
			_b(h, 0, 13.6, -1.5, 6.6, 2.4, 6.2, 4)       # шарф-грива
			_fluff(h, 0.12, 1, 9)
			for sx: int in [-1, 1]:
				_b(h, sx * 5.4, 24, -1, 2.3, 2.3, 1.7, 1)
				_b(h, sx * 5.4, 24, -2.4, 1.2, 1.2, 0.8, 4)
			_eyes(h, 3, 17, 3, 5)
			_face(h, 0, 17.4, 1.4, 0.9, 5)
			_b(w, -9, 9.5, -1, 2.4, 4.4, 2.8, 1)
			_b(w, -9.6, 6, -2, 2, 1.8, 2.2, 6)
			_b(t, 0, 6, 11, 2.6, 2.6, 2.6, 3)
			_b(l, -4, 1.2, -1, 3, 1.8, 4, 6)
			jt = {"head": Vector3i(0, 13, 0), "tail": Vector3i(0, 6, 9), "wing_l": Vector3i(-7, 13, 0), "leg_l": Vector3i(-4, 2, 1)}
	pc = {"body": b, "head": h, "tail": t, "wing_l": w, "leg_l": l}
	if not w.is_empty():
		pc["wing_r"] = BirdLook._flip(w)
		var j: Vector3i = jt["wing_l"]
		jt["wing_r"] = Vector3i(-j.x, j.y, j.z)
	if not l.is_empty():
		pc["leg_r"] = BirdLook._flip(l)
		var j: Vector3i = jt["leg_l"]
		jt["leg_r"] = Vector3i(-j.x, j.y, j.z)
	for p: String in pc.keys():
		if (pc[p] as Dictionary).is_empty():
			pc.erase(p)
	jt["body"] = Vector3i.ZERO
	return {"pieces": pc, "joints": jt, "palette": pal, "s": LampLook.FINE if LampLook.has(form) else VOXEL}

## записать простую фигурку файлом MagicaVoxel: заготовка, поверх которой рисуется своя
static func template(path: String, form: int) -> int:
	var src := simple(form)
	var objs: Array = []
	for p: String in src["pieces"]:
		var cells := {}
		var lo := Vector3i.MAX
		var hi := Vector3i.MIN
		for c: Vector3i in src["pieces"][p]:
			var q := BirdLook.to_mv(c)
			cells[q] = src["pieces"][p][c]
			lo = lo.min(q)
			hi = hi.max(q)
		lo -= Vector3i.ONE * 4
		hi += Vector3i.ONE * 4
		objs.append({"name": p, "hidden": false, "lo": lo, "size": hi - lo + Vector3i.ONE, "cells": cells})
		if p != "body":
			var j := BirdLook.to_mv(src["joints"][p])
			objs.append({"name": "_joint_" + p, "hidden": true, "lo": j, "size": Vector3i.ONE, "cells": {j: 4}})
	return VoxFile.write(path, objs, src["palette"])
