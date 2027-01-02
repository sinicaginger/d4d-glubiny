class_name DamageNumbers
extends Node3D
## ЦИФРЫ УРОНА: рисует (когда и какие — scripts/dungeon/13g_damage_numbers.gd, числа — config/damage_numbers.tres).
## Надписи созданы заранее и берутся по кругу: в бою ничего не создаётся.

const COUNT := 36
const PX := 96              # размер букв в шрифте; в мире их высоту задаёт DamageNumbersDef.size
const NEAR := 6.0           # на этом расстоянии от камеры размер ровно такой, как в настройках

var def: DamageNumbersDef
var _pool: Array[Label3D] = []
var _next := 0
var _live: Array[Dictionary] = []   # {l, t, at, side, size, big}
var _side := 1.0

func _init(d: DamageNumbersDef, layer: int) -> void:
	def = d
	var font := FontVariation.new()      # ровные цифры во весь рост, как на полосках героя
	font.base_font = load("res://scenes/ui/fonts/CormorantGaramond-Bold.ttf")
	font.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}
	for i in COUNT:
		var l := Label3D.new()
		l.font = font
		l.font_size = PX
		l.pixel_size = 1.0 / PX
		l.layers = layer
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.text = "0123456789!−" if i == 0 else ""      # буквы готовы до первого удара
		WorldText.on_top(l)
		l.visible = false
		add_child(l)
		_pool.append(l)

## at — откуда вылетает, size — во сколько раз крупнее обычного, big — критический: выскакивает резче
func add(at: Vector3, text: String, col: Color, size := 1.0, big := false) -> void:
	var l := _pool[_next]
	_next = (_next + 1) % COUNT
	for i in range(_live.size() - 1, -1, -1):
		if _live[i]["l"] == l:
			_live.remove_at(i)
	_side = -_side      # подряд — в разные стороны, чтобы не ложились друг на друга
	l.text = text
	l.modulate = col
	l.outline_size = roundi(def.line_width * 36.0)
	l.outline_modulate = def.line
	var f := {"l": l, "t": 0.0, "at": at, "side": _side * randf_range(0.65, 1.1), "up": randf_range(0.85, 1.15), "size": size, "big": big, "a": 1.0}
	_place(f, text.length())
	_live.append(f)
	_put(f)
	l.visible = true

# куда лететь, чтобы не лечь на другие цифры: в эту сторону, в другую, потом то же повыше
func _place(f: Dictionary, letters: int) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var side: float = f["side"]
	var up: float = f["up"]
	var best := INF
	for i in 6:
		f["side"] = side * (1.0 if i % 2 == 0 else -1.0)
		f["up"] = up + 0.55 * float(i / 2)
		var r := _rect(cam, f, letters)
		var over := 0.0
		for o in _live:
			over += r.intersection(o["rect"] as Rect2).get_area()
		if over < best:
			best = over
			f["rect"] = r
			f["go"] = Vector2(f["side"], f["up"])
			if over <= 0.0:
				break
	f["side"] = (f["go"] as Vector2).x
	f["up"] = (f["go"] as Vector2).y

# место на экране посередине пути
func _rect(cam: Camera3D, f: Dictionary, letters: int) -> Rect2:
	var k := _grow(cam, f["at"])
	var p := (f["at"] as Vector3) + _off(f, 0.5, k, cam)
	if cam.is_position_behind(p):
		return Rect2()
	var c := cam.unproject_position(p)
	var h := def.size * float(f["size"]) * k
	var px := c.distance_to(cam.unproject_position(p + cam.global_basis.y * h))
	var box := Vector2(px * 0.48 * float(letters), px * 0.75)
	return Rect2(c - box * 0.5, box)

func _grow(cam: Camera3D, at: Vector3) -> float:
	return pow(maxf(1.5, cam.global_position.distance_to(at)) / NEAR, 0.75)

func clear() -> void:
	for f in _live:
		(f["l"] as Label3D).visible = false
	_live.clear()

func tick(delta: float) -> void:
	for i in range(_live.size() - 1, -1, -1):
		var f := _live[i]
		f["t"] = float(f["t"]) + delta / maxf(0.05, def.time)
		if float(f["t"]) >= 1.0:
			(f["l"] as Label3D).visible = false
			_live.remove_at(i)
		else:
			_put(f)

func _put(f: Dictionary) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var l: Label3D = f["l"]
	var t: float = f["t"]
	var at: Vector3 = f["at"]
	var k := _grow(cam, at)
	l.global_position = at + _off(f, t, k, cam)
	# выскакивает чуть крупнее и сразу садится в свой размер; дальше не уменьшается, а тает
	var pop := 1.0 + (0.45 if bool(f["big"]) else 0.2) * (1.0 - smoothstep(0.0, 0.16, t))
	l.scale = Vector3.ONE * def.size * float(f["size"]) * k * pop
	var a := clampf((1.0 - t) / 0.4, 0.0, 1.0)
	if not is_equal_approx(a, float(f["a"])):
		f["a"] = a
		l.modulate.a = a
		l.outline_modulate.a = def.line.a * a * a      # обводка гаснет раньше букв, иначе остаётся тёмный след

# сдвиг от врага в момент t (0…1)
func _off(f: Dictionary, t: float, k: float, cam: Camera3D) -> Vector3:
	var side: float = f["side"]
	var up: float = f["up"]
	var off := Vector2.ZERO
	match def.motion:
		0:      # dream-fields/ui/damage_popup.gd: выскочила дугой, потом медленно всплывает
			var p := minf(1.0, t / 0.35)
			var e := 1.0 - pow(1.0 - p, 3.0)
			off = Vector2(side * 0.75 * e, (0.55 * e + sin(p * PI) * 0.3) * up)
			if t > 0.35:
				off.y += (t - 0.35) / 0.65 * 0.45
		1:      # прыжок и падение
			off = Vector2(side * 1.15 * t, (4.2 * t - 5.2 * t * t) * up)
		2:
			off = Vector2(side * 0.28, 1.3 * (1.0 - pow(1.0 - t, 2.2)) * up)
	off *= def.fly * k
	return cam.global_basis.x * off.x + Vector3.UP * off.y
