class_name HeroPoseEdit
extends CanvasLayer
## ПРАВКА ПОЗ в мастерской (scenes/hero_anim_lab.tscn). Клип — это несколько поз; герой стоит в выбранной позе,
## кружки на нём можно тянуть мышкой: кисть и щиколотка ведут за собой всю руку или ногу, таз — весь корпус.

## кружок: роль → [подпись, какая кость, точка в осях кости, что делает]
const DOTS := {
	"head": ["Голова", "head", Vector3(0, 0.26, 0), "aim"],
	"chest": ["Грудь", "head", Vector3.ZERO, "aim"],
	"spine": ["Живот", "chest", Vector3.ZERO, "aim"],
	"hips": ["Таз", "hips", Vector3.ZERO, "move"],
	"arm_l": ["Левый локоть", "forearm_l", Vector3.ZERO, "aim"], "arm_r": ["Правый локоть", "forearm_r", Vector3.ZERO, "aim"],
	"forearm_l": ["Левая рука", "hand_l", Vector3.ZERO, "limb"], "forearm_r": ["Правая рука", "hand_r", Vector3.ZERO, "limb"],
	"hand_l": ["Левая кисть", "hand_l", Vector3(0, -0.13, 0), "aim"], "hand_r": ["Правая кисть", "hand_r", Vector3(0, -0.13, 0), "aim"],
	"thigh_l": ["Левое колено", "shin_l", Vector3.ZERO, "aim"], "thigh_r": ["Правое колено", "shin_r", Vector3.ZERO, "aim"],
	"shin_l": ["Левая нога", "foot_l", Vector3.ZERO, "limb"], "shin_r": ["Правая нога", "foot_r", Vector3.ZERO, "limb"],
	"foot_l": ["Левый носок", "foot_l", Vector3(0, -0.05, 0.17), "aim"], "foot_r": ["Правый носок", "foot_r", Vector3(0, -0.05, 0.17), "aim"]}
const MAX_POSES := 8

signal closed

var active := false
var action := ""
var clip := ""
var len := 1.0
var loop := true
var cur := 0
var playing := false
var dirty := false

var _lab: Node3D
var _sk: Skeleton3D
var _cam: Camera3D
var _poses: Array = []
var _many := false          # клип был с кучей кадров: сохраняется отдельно, исходный остаётся
var _src := {}              # разобранный клип, с которого начали: из него берутся позы, когда меняешь их число
var _view := {}             # клип из нынешних поз (для показа)
var _t := 0.0
var _sel := "forearm_r"
var _hot := ""
var _drag := false
var _depth := Vector3.ZERO
var _undo: Array = []
var _buf := {}
var _over: Control
var _bar: PanelContainer
var _row: HFlowContainer
var _box: VBoxContainer
var _part: VBoxContainer

func setup(lab: Node3D, sk: Skeleton3D, cam: Camera3D) -> void:
	_lab = lab
	_sk = sk
	_cam = cam
	layer = 0
	_over = Control.new()
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_dots)
	add_child(_over)
	visible = false

# ---------- открыть, закрыть, сохранить ----------

func open(act: String, nm: String, box: VBoxContainer, bar: PanelContainer) -> bool:
	var a := AnimClips.animation(nm)
	if a == null:
		return false
	action = act
	clip = nm
	_box = box
	_bar = bar
	_src = AnimClips.parse(a)
	len = _src["len"]
	loop = _src["loop"]
	_many = AnimClips.key_times(a).size() > MAX_POSES
	_read(AnimClips.parse(AnimClips.fewer(a)) if _many else _src)
	_undo.clear()
	dirty = _many
	cur = 0
	playing = false
	active = true
	visible = true
	_refresh()
	_ui()
	if _many:
		_lab.say("В клипе было много кадров, осталось %d главных поз. Сохранится отдельным клипом." % _poses.size())
	else:
		_lab.say("Тяни за кружки на герое")
	return true

func close() -> void:
	active = false
	visible = false
	closed.emit()

func save() -> void:
	# готовые клипы остаются как были: правка ложится в свой my_…
	var mine := clip.begins_with("my_") and not _many
	var nm := AnimClips.store(clip if mine else "my_" + action, AnimClips.from_poses(_poses, len, loop), mine)
	if nm == "":
		_lab.say("Не удалось сохранить animations/hero_clips.tres")
		return
	clip = nm
	_many = false
	dirty = false
	_lab.pose_saved(action, nm)
	_ui()

func _read(c: Dictionary) -> void:
	_poses.clear()
	for t in AnimClips.key_times(c["anim"]):
		if not (loop and t > len - 0.004):   # последний ключ цикла повторяет первый
			_poses.append(AnimClips.pose_at(c, t))
	if _poses.is_empty():
		_poses.append(AnimClips.pose_at(c, 0.0))

func _refresh() -> void:
	_view = AnimClips.parse(AnimClips.from_poses(_poses, len, loop), false)

func _changed() -> void:
	dirty = true
	_refresh()

func _remember() -> void:
	_undo.append([_poses.duplicate(true), cur, len])
	if _undo.size() > 60:
		_undo.pop_front()

func undo() -> void:
	if _undo.is_empty():
		_lab.say("Больше нечего отменять")
		return
	var u: Array = _undo.pop_back()
	_poses = u[0]
	cur = u[1]
	len = u[2]
	_changed()
	_ui()

# ---------- показ ----------

func tick(dt: float) -> void:
	if playing:
		_t += dt
		if loop:
			_t = fposmod(_t, len)
		elif _t > len + 0.4:
			_t = 0.0
		_show(AnimClips.pose_at(_view, minf(_t, len)))
	else:
		_show(_poses[cur])
	_over.queue_redraw()

func _bone(role: String) -> int:
	return _sk.find_bone(AnimClips.BONES[role])

func _show(p: Dictionary) -> void:
	for r: String in AnimClips.BONES:
		var i := _bone(r)
		if i >= 0:
			_sk.set_bone_pose_rotation(i, (p["q"][r] as Quaternion).normalized())
			_sk.set_bone_pose_position(i, _sk.get_bone_rest(i).origin)   # дыхание и пружины сдвигают кости — вернуть
	var h := _bone("hips")
	var rest := _sk.get_bone_rest(h).origin
	_sk.set_bone_pose_position(h, rest + ((p["p"] as Vector3) - (AnimClips.REST["hips"] as Vector3)) * _tall())

# ноги из hero_look длиннее или короче — таз ходит настолько же больше или меньше
func _tall() -> float:
	return _sk.get_bone_rest(_bone("hips")).origin.y / (AnimClips.REST["hips"] as Vector3).y

func _dot(role: String) -> Vector3:   # место кружка в мире
	var d: Array = DOTS[role]
	return _sk.global_transform * (_sk.get_bone_global_pose(_bone(d[1])) * (d[2] as Vector3))

func _draw_dots() -> void:
	if playing:
		return
	var font := ThemeDB.fallback_font
	for r: String in DOTS:
		var w := _dot(r)
		if _cam.is_position_behind(w):
			continue
		var p := _cam.unproject_position(w)
		var limb: bool = DOTS[r][3] != "aim"
		var on := r == _sel or r == _hot
		var col := Color(1.0, 0.8, 0.3) if r == _sel else (Color(0.5, 0.85, 1.0) if limb else Color(1, 1, 1, 0.8))
		var rad := (9.0 if limb else 6.0) + (2.0 if on else 0.0)
		_over.draw_circle(p, rad + 1.5, Color(0, 0, 0, 0.6))
		_over.draw_circle(p, rad, col)
		if on:
			_over.draw_string_outline(font, p + Vector2(16, 6), DOTS[r][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, 0.8))
			_over.draw_string(font, p + Vector2(16, 6), DOTS[r][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

# ---------- мышь ----------

func _near(m: Vector2) -> String:
	var best := ""
	var bd := INF
	for r: String in DOTS:
		var w := _dot(r)
		if _cam.is_position_behind(w):
			continue
		var d := _cam.unproject_position(w).distance_to(m)
		if d > 18.0:
			continue
		d += w.distance_to(_cam.global_position) * 40.0   # рядом два кружка — берётся тот, что ближе к камере
		if d < bd:
			bd = d
			best = r
	return best

## true — событие ушло на правку, камеру не крутить
func input(e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and e.keycode == KEY_Z and (e.ctrl_pressed or e.meta_pressed):
		undo()
		return true
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_SPACE:
		_play(not playing)
		return true
	if playing:
		return false
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var r := _near(e.position)
			if r == "":
				return false
			_sel = r
			_drag = true
			_depth = _dot(r)
			_remember()
			_part_ui()
			return true
		if _drag:
			_drag = false
			_part_ui()
			return true
	elif e is InputEventMouseMotion:
		if _drag:
			var n := _cam.global_transform.basis.z
			var hit: Variant = Plane(n, _depth).intersects_ray(_cam.project_ray_origin(e.position), _cam.project_ray_normal(e.position))
			if hit != null:
				pull(_sel, hit)
			return true
		_hot = _near(e.position)
	return false

## потянуть кружок в точку мира
func pull(role: String, world: Vector3) -> void:
	_show(_poses[cur])
	var to := _sk.global_transform.affine_inverse() * world
	var d: Array = DOTS[role]
	match d[3]:
		"aim":
			var now := _sk.get_bone_global_pose(_bone(d[1])) * (d[2] as Vector3)
			var o := _sk.get_bone_global_pose(_bone(role)).origin
			_turn(role, _arc(now - o, to - o))
		"limb":
			var sd := role.right(2)
			if role.begins_with("shin"):
				_limb("thigh" + sd, "shin" + sd, "foot" + sd, to, true)
			else:
				_limb("arm" + sd, "forearm" + sd, "hand" + sd, to, false)
		"move":
			# ступни остаются на месте, колени гнутся сами
			var feet := {}
			for sd: String in ["_l", "_r"]:
				feet[sd] = _sk.get_bone_global_pose(_bone("foot" + sd))
			var h := _bone("hips")
			_sk.set_bone_pose_position(h, to)
			_poses[cur]["p"] = (AnimClips.REST["hips"] as Vector3) + (to - _sk.get_bone_rest(h).origin) / _tall()
			for sd: String in feet:
				_limb("thigh" + sd, "shin" + sd, "foot" + sd, (feet[sd] as Transform3D).origin, true)
	_changed()

# повернуть кость (оси модели) и записать в позу
func _turn(role: String, b: Basis) -> void:
	var i := _bone(role)
	var g := _sk.get_bone_global_pose(i).basis.orthonormalized()
	var par := _sk.get_bone_parent(i)
	var pb := _sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis()
	var q := (pb.inverse() * b * g).get_rotation_quaternion().normalized()
	_sk.set_bone_pose_rotation(i, q)
	_poses[cur]["q"][role] = q

func _arc(a: Vector3, b: Vector3) -> Basis:
	if a.length() < 0.001 or b.length() < 0.001:
		return Basis()
	a = a.normalized()
	b = b.normalized()
	var ax := a.cross(b)
	return Basis(ax.normalized(), a.angle_to(b)) if ax.length() > 0.00001 else Basis()

# две кости к точке; сгиб остаётся в ту сторону, куда был
func _limb(up: String, low: String, end: String, to: Vector3, keep: bool) -> void:
	var ends := _sk.get_bone_global_pose(_bone(end)).basis.orthonormalized()
	var a := _sk.get_bone_global_pose(_bone(up)).origin
	var k := _sk.get_bone_global_pose(_bone(low)).origin
	var e := _sk.get_bone_global_pose(_bone(end)).origin
	var l1 := a.distance_to(k)
	var l2 := k.distance_to(e)
	var dv := to - a
	if dv.length() < 0.01:
		return
	var dist := clampf(dv.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.998)
	var dir := dv.normalized()
	# куда смотрит локоть или колено: как сейчас; рука и нога прямые — назад и вперёд
	var was := (e - a).normalized()
	var side := (k - a) - was * (k - a).dot(was)
	var pole := _arc(was, dir) * side if side.length() > 0.02 else Vector3(0, 0, 1.0 if keep else -1.0)
	pole = (pole - dir * pole.dot(dir)).normalized()
	var ca := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var kn := a + dir * l1 * ca + pole * l1 * sqrt(1.0 - ca * ca)
	_turn(up, _arc(k - a, kn - a))
	k = _sk.get_bone_global_pose(_bone(low)).origin
	e = _sk.get_bone_global_pose(_bone(end)).origin
	_turn(low, _arc(e - k, a + dir * dist - k))
	if keep:   # ступня не наклоняется вместе с голенью
		_turn(end, ends * _sk.get_bone_global_pose(_bone(end)).basis.orthonormalized().inverse())

# ---------- действия с позами ----------

func _play(on: bool) -> void:
	playing = on
	_t = float(_poses[cur]["t"])
	_ui()

func _go(i: int) -> void:
	playing = false
	cur = clampi(i, 0, _poses.size() - 1)
	_ui()

# новая поза посередине до следующей
func _add() -> void:
	if _poses.size() >= MAX_POSES:
		_lab.say("Восьми поз хватит: больше править неудобно")
		return
	var t0 := float(_poses[cur]["t"])
	var t1 := _end(cur)
	if t1 - t0 < 0.08:
		_lab.say("Между этими позами слишком мало времени" if cur < _poses.size() - 1 or loop else "Это последняя поза, выбери другую")
		return
	_remember()
	_poses.insert(cur + 1, AnimClips.pose_at(_view, (t0 + t1) * 0.5))
	cur += 1
	_changed()
	_ui()

func _remove() -> void:
	if _poses.size() <= 2:
		_lab.say("Меньше двух поз нельзя")
		return
	_remember()
	_poses.remove_at(cur)
	cur = mini(cur, _poses.size() - 1)
	_changed()
	_ui()

func _count(n: int) -> void:
	_remember()
	# из исходного клипа, если его ещё не правили, иначе из нынешних поз
	var from: Dictionary = _src if not dirty else AnimClips.parse(_view["anim"])
	var was := dirty
	_read(AnimClips.parse(AnimClips.fewer(from["anim"], n)))
	len = from["len"]
	cur = 0
	_changed()
	dirty = was
	_ui()
	dirty = true

func _end(i: int) -> float:
	return float(_poses[i + 1]["t"]) if i + 1 < _poses.size() else len

static func mirrored(p: Dictionary) -> Dictionary:
	var q := {}
	for r: String in p["q"]:
		var o := r
		if r.ends_with("_l"):
			o = r.trim_suffix("_l") + "_r"
		elif r.ends_with("_r"):
			o = r.trim_suffix("_r") + "_l"
		var s: Quaternion = p["q"][o]
		q[r] = Quaternion(s.x, -s.y, -s.z, s.w)
	var v: Vector3 = p["p"]
	return {"t": p["t"], "q": q, "p": Vector3(-v.x, v.y, v.z)}

func _paste(p: Dictionary, i: int) -> void:
	_remember()
	var t: float = _poses[i]["t"]
	_poses[i] = p.duplicate(true)
	_poses[i]["t"] = t
	_changed()

# у шага вторая половина — те же позы, левая и правая стороны наоборот
func _other_step() -> void:
	var n := _poses.size()
	if n % 2 == 1:
		_lab.say("Для этого нужно чётное число поз")
		return
	var i := (cur + n / 2) % n
	_paste(mirrored(_poses[cur]), i)
	_lab.say("Поза %d теперь — отражение позы %d" % [i + 1, cur + 1])

# ---------- панели ----------

func _ui() -> void:
	for c in _bar.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	_bar.add_child(v)
	_row = HFlowContainer.new()
	v.add_child(_row)
	_lab.btn("Стоп" if playing else "Играть", _play.bind(not playing), _row)
	for i in _poses.size():
		var b: Button = _lab.btn("Поза %d" % (i + 1), _go.bind(i), _row)
		b.toggle_mode = true
		b.button_pressed = i == cur and not playing
	_lab.btn("+ поза", _add, _row)
	_lab.btn("− поза", _remove, _row)
	var r2 := HFlowContainer.new()
	v.add_child(r2)
	for q: Array in [["Сбоку", PI * 0.5], ["Спереди", 0.0], ["Сзади", PI], ["Другой бок", -PI * 0.5]]:
		_lab.btn(q[0], _lab.look_from.bind(q[1]), r2)
	_lab.btn("Отменить (Ctrl+Z)", undo, r2)
	for c in _box.get_children():
		c.queue_free()
	_lab.title("Правка: " + clip)
	_lab.btn("Сохранить клип", save, _box)
	_lab.btn("Закончить правку" if not dirty else "Закончить без сохранения", close, _box)
	_lab.title("Эта поза")
	_lab.btn("Копировать", func() -> void:
		_buf = (_poses[cur] as Dictionary).duplicate(true)
		_lab.say("Поза скопирована: выбери другую и нажми «Вставить»"), _box)
	_lab.btn("Вставить", func() -> void:
		if not _buf.is_empty():
			_paste(_buf, cur)
			_part_ui(), _box)
	_lab.btn("Отразить: левое ↔ правое", func() -> void:
		_paste(mirrored(_poses[cur]), cur)
		_part_ui(), _box)
	if loop:
		_lab.btn("Отразить в другой шаг", _other_step, _box)
	# когда наступает поза
	var last := cur == _poses.size() - 1
	if cur > 0 and (loop or not last):
		var lo := float(_poses[cur - 1]["t"]) + 0.04
		var hi := _end(cur) - 0.04
		if hi > lo:
			_num("когда, секунда", lo, hi, 0.01, _poses[cur]["t"], func(x: float) -> void:
				_poses[cur]["t"] = x
				_changed())
	_part = VBoxContainer.new()
	_box.add_child(_part)
	_part_ui()
	_lab.title("Весь клип")
	_num("длина, секунд", 0.2, 6.0, 0.05, len, func(x: float) -> void:
		var k := x / len
		for p: Dictionary in _poses:
			p["t"] = float(p["t"]) * k
		len = x
		_changed())
	var row := HFlowContainer.new()
	_box.add_child(row)
	var l := Label.new()
	l.text = "Сколько поз:"
	row.add_child(l)
	for n: int in ([2, 4, 6, 8] if loop else [3, 4, 5, 6]):
		_lab.btn(str(n), _count.bind(n), row)

# ползунки выбранной части: точные повороты
func _part_ui() -> void:
	if not is_instance_valid(_part):
		return
	for c in _part.get_children():
		c.queue_free()
	var l := Label.new()
	l.text = str(DOTS[_sel][0]) + ": точнее"
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.6))
	_part.add_child(l)
	var role := _sel
	if role == "hips":
		for q: Array in [["вбок", 0], ["вверх", 1], ["вперёд", 2]]:
			var ax: int = q[1]
			var base: float = (AnimClips.REST["hips"] as Vector3)[ax]
			_num(q[0] + ", см", -60, 40, 1, ((_poses[cur]["p"] as Vector3)[ax] - base) * 100.0, func(x: float) -> void:
				var p: Vector3 = _poses[cur]["p"]
				p[ax] = base + x * 0.01
				_poses[cur]["p"] = p
				_changed(), _part)
	var e := Basis((_poses[cur]["q"][role] as Quaternion).normalized()).get_euler()
	var ang := [e.x, e.y, e.z]
	for q: Array in [["вперёд и назад", 0], ["вокруг себя", 1], ["вбок", 2]]:
		var ax: int = q[1]
		_num(q[0] + ", °", -180, 180, 1, rad_to_deg(ang[ax]), func(x: float) -> void:
			ang[ax] = deg_to_rad(x)
			_poses[cur]["q"][role] = Basis.from_euler(Vector3(ang[0], ang[1], ang[2])).get_rotation_quaternion()
			_changed(), _part)

func _num(txt: String, lo: float, hi: float, st: float, v: float, f: Callable, to: Node = null) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = txt
	l.custom_minimum_size.x = 190
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = st
	s.value = v
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	s.scrollable = false
	var n := Label.new()
	n.custom_minimum_size.x = 56
	n.text = str(snappedf(s.value, 0.01))
	s.drag_started.connect(_remember)
	s.value_changed.connect(func(x: float) -> void:
		n.text = str(snappedf(x, 0.01))
		f.call(x))
	row.add_child(l)
	row.add_child(s)
	row.add_child(n)
	(to if to != null else _box).add_child(row)
