extends Node3D
## МАСТЕРСКАЯ АНИМАЦИИ. Запусти эту сцену клавишей F6: герой ходит, справа — галочки и ползунки из config/hero_anim.tres.
## «Сохранить» записывает их в файл, и они сразу действуют в игре. Мышь: левая кнопка — крутить камеру, колесо — ближе и дальше.
## «Править позы» у клипа — герой замирает в позе, руки и ноги тянутся мышкой (scripts/editor/hero_pose_edit.gd).

const ACTS := {"idle": "Стоит", "walk": "Идёт", "run": "Бежит", "air": "Прыгает", "attack": "Бьёт", "sit": "Сидит", "climb": "Лезет", "all": "Всё подряд"}
## поле галочки → подпись; рядом встаёт ползунок <поле>_power (или указанный)
const LIVE := [
	["breathe", "Дыхание, когда стоит", [["breathe_power", "сила"], ["breathe_rate", "вдохов в минуту"]]],
	["breathe_tired", "Чаще дышит после бега", []],
	["sway", "Переносит вес с ноги на ногу", [["sway_power", "сила"]]],
	["arms_loose", "Расслабленные руки", [["arms_loose_power", "сила"]]],
	["arms_follow", "Инерция рук", [["arms_follow_power", "сила"]]],
	["twist", "Плечи навстречу тазу", [["twist_power", "сила"]]],
	["foot_roll", "Перекат стопы: пятка, носок", [["foot_roll_power", "сила"]]],
	["lean_move", "Наклон при разгоне и в поворотах", [["lean_move_power", "сила"]]],
	["land", "Пружинит при приземлении", [["land_power", "сила"]]],
	["attack_body", "Удар всем телом", [["attack_body_power", "сила"]]],
	["smooth", "Плавные переходы", [["smooth_time", "секунд"]]],
	["head_steady", "Голова держится ровно", [["head_steady_power", "сила"]]],
	["head_turn", "Голова поворачивается первой", [["head_turn_power", "сила"]]]]
const HEAD := [["head_pitch", "вниз + / вверх −"], ["head_roll", "вбок: влево + / вправо −"], ["head_yaw", "поворот: влево + / вправо −"], ["head_pitch_run", "ещё на бегу: вниз +"]]
const FEET := [["clip_ground", "Ступни клипа — на землю"], ["clip_stretch", "Быстрее — шаг длиннее"], ["clip_strafe", "Боком и назад: таз по ходу"]]
const PARTS := [["weight", "сила клипа"], ["legs", "ноги"], ["body", "корпус"], ["head", "голова"], ["arms", "руки"], ["speed", "скорость"]]
const CIRCLE := 5.0

var def: HeroAnimDef
var hero: ProcRig
var old: ProcRig
var act := "walk"
var speed := 3.3
var _move := 3.3
var _spd: HSlider
var steps_on := false
var _t := 0.0
var _way := 0.0
var _vy := 0.0
var _h := 0.0
var _swing := 0.0
var _pause := 0.6
var _cam := Vector2(0.9, 0.18)
var _dist := 5.0
var _cen := Vector3(CIRCLE, 0.9, 0)
var _drag := false
var _box: VBoxContainer
var _msg: Label
var _ground: Node3D
var _dirty := false
var _sprites := false
var _rec := {}            # идёт запись движения в клип
var pose: HeroPoseEdit
var _low: PanelContainer
var _pose_bar: PanelContainer
var _old_on := false
var _top: HBoxContainer

func _ready() -> void:
	def = (load(HeroAnimDef.PATH) as HeroAnimDef).duplicate(true) if ResourceLoader.exists(HeroAnimDef.PATH) else HeroAnimDef.new()
	var cfg := load("res://config/game_config.tres") as GameConfig
	_sprites = cfg != null and cfg.hero_sprites
	if cfg != null:
		_move = cfg.move_speed
	_build_ground()
	hero = _hero(cfg)
	old = _hero(cfg)
	hero.layers.def_own = def
	old.layers.off = true
	old.visible = false
	_pick(act)
	_ui()
	pose = HeroPoseEdit.new()
	add_child(pose)
	pose.setup(self, hero.skel, $Camera3D)
	pose.closed.connect(func() -> void:
		_low.visible = true
		_top.visible = true
		hero.set_process(true)
		_pose_bar.visible = false
		old.visible = _old_on
		_panel())

# скорость по умолчанию: шаг — чуть медленнее порога бега, бег — как ходит герой в игре, но не медленнее порога
func _pick(a: String) -> void:
	act = a
	_t = 0.0
	if a == "walk":
		speed = minf(_move, hero.run_speed - 0.2)
	elif a == "run":
		speed = maxf(_move, hero.run_speed + 0.3)
	if _spd != null:
		_spd.set_value_no_signal(speed)

func _hero(cfg: GameConfig) -> ProcRig:
	var m := (load("res://models/hero_rig.tscn") as PackedScene).instantiate() as ProcRig
	add_child(m)
	if cfg != null:
		m.anim_fps = cfg.anim_fps
		m.swing_style = cfg.attack_swing
		if cfg.gait_from_config:
			for f: String in ["walk_hop", "step_height", "bob", "step_time", "run_speed", "run_flight", "run_hop", "run_bob", "run_lift", "step_time_run", "run_sway"]:
				m.set(f, cfg.get("gait_" + f))
	_dress(m)
	return m

func _dress(m: ProcRig) -> void:
	var cfg := load("res://config/game_config.tres") as GameConfig
	var look: HeroLookDef = cfg.hero_look if cfg != null and cfg.hero_look != null else load("res://config/hero_look.tres") as HeroLookDef
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.9
	if not _sprites or cfg == null:
		HeroVox.apply(m, look, mat)
		return
	var pix := cfg.hero_sprites_pixel_art
	var ase := {}
	if pix and cfg.hero_sprites_aseprite != "" and FileAccess.file_exists(cfg.hero_sprites_aseprite):
		ase = PartSprite.ase_parts(cfg.hero_sprites_aseprite)
	HeroVox.apply(m, look, mat, true, cfg.hero_sprites_pixel_folder if pix else cfg.hero_sprites_folder, cfg.hero_sprites_vertical, cfg.hero_sprites_pixel if pix else 0.0, ase)

func _build_ground() -> void:
	_solid(Vector3(80, 1, 80), Vector3(0, -0.5, 0), Color(0.36, 0.5, 0.28), self)
	# полоски под ногами: видно, скользят ли ступни
	for i in 48:
		var a := TAU * i / 48.0
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.6, 0.01, 0.05)
		mi.mesh = bm
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.3, 0.42, 0.24)
		mi.material_override = mt
		mi.position = Vector3(cos(a), 0, sin(a)) * CIRCLE
		mi.rotation.y = -a
		add_child(mi)
	_ground = Node3D.new()
	add_child(_ground)

func _solid(sz: Vector3, p: Vector3, col: Color, to: Node) -> Node3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = col
	mi.material_override = mt
	b.add_child(mi)
	b.position = p
	to.add_child(b)
	return b

func _steps(on: bool) -> void:
	steps_on = on
	for c in _ground.get_children():
		c.queue_free()
	if not on:
		return
	for i in 7:   # лесенка вверх и вниз
		var a := PI * 0.6 + i * 0.11
		var h := 0.15 * (4 - absi(i - 3))
		var b := _solid(Vector3(3.2, h, 0.56), Vector3(cos(a) * CIRCLE, h * 0.5, sin(a) * CIRCLE), Color(0.55, 0.52, 0.48), _ground)
		b.rotation.y = -a
	var s := _solid(Vector3(3.6, 0.5, 4.0), Vector3(cos(-1.2) * CIRCLE, 0.05, sin(-1.2) * CIRCLE), Color(0.5, 0.47, 0.4), _ground)   # склон
	s.rotation = Vector3(-0.22, 1.2, 0)

# ---------- движение ----------

func _physics_process(dt: float) -> void:
	if pose.active:
		pose.tick(dt)
		_camera(dt)
		return
	_t += dt
	var a := act
	if act == "all":
		a = ["idle", "walk", "run", "air", "attack", "idle", "sit"][int(_t / 2.6) % 7]
	_play(dt, a)
	_camera(dt)

func _play(dt: float, a: String) -> void:
	var mv := 0.0
	if a == "walk" or a == "run":
		mv = speed
		if act == "all":
			mv = minf(_move, hero.run_speed - 0.2) if a == "walk" else maxf(_move, hero.run_speed + 0.3)
	elif a == "air":
		mv = 2.5
	_way += mv * dt / CIRCLE
	var on := true
	if a == "air" or _h > 0.0:
		_pause -= dt
		if _h <= 0.0 and _pause <= 0.0 and a == "air":
			_vy = 6.0
			_h = 0.001
		if _h > 0.0:
			_vy -= 18.0 * dt
			_h += _vy * dt
			on = false
			if _h <= 0.0:
				_h = 0.0
				_pause = 0.8
				on = true
	var was := _swing
	if a == "attack":
		_swing -= dt * 2.2
		if _swing < -0.8:
			_swing = 1.0
	else:
		_swing = maxf(0.0, _swing - dt * 2.2) if _swing > 0.0 else 0.0
	var i := 0
	for m: ProcRig in [hero, old]:
		var r := CIRCLE + (0.8 if old.visible else 0.0) * (1.0 if i == 0 else -1.0)
		i += 1
		var p := Vector3(cos(_way), 0, sin(_way)) * r
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var gy: float = (hit["position"] as Vector3).y if not hit.is_empty() else 0.0
		p.y = lerpf(m.position.y - _h, gy, 1.0 - exp(-dt * 18.0)) + _h if on else gy + _h
		var fw := Vector3(-sin(_way), 0, cos(_way))
		m.position = p
		m.rotation.y = atan2(fw.x, fw.z)
		m.sitting = a == "sit"
		var v := fw * mv
		if not on:
			v.y = _vy
		if a == "climb":
			v = Vector3(0, 1.2, 0)
		m.drive(dt, v, on, maxf(0.0, _swing), a == "climb")
	_record(dt, a, on, was)

func _camera(dt: float) -> void:
	var p := hero.position
	if old.visible:
		p = (hero.position + old.position) * 0.5
	_cen = _cen.lerp(Vector3(p.x, p.y - _h * 0.6 + 0.9, p.z), 1.0 - exp(-dt * 10.0))
	var dir := Vector3(sin(_cam.x - _way) * cos(_cam.y), sin(_cam.y), cos(_cam.x - _way) * cos(_cam.y))
	var c := $Camera3D as Camera3D
	c.look_at_from_position(_cen + dir * _dist, _cen)
	c.h_offset = _dist * 0.17   # герой левее панели

func _unhandled_input(e: InputEvent) -> void:
	if pose.active and pose.input(e):
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(1.5, _dist * 0.92)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(12.0, _dist * 1.08)
	elif e is InputEventMouseMotion and _drag:
		_cam.x -= e.relative.x * 0.006
		_cam.y = clampf(_cam.y + e.relative.y * 0.006, -0.3, 1.4)

# ---------- запись движения в клип ----------

func _start_record() -> void:
	if act == "all":
		say("Сначала выбери одно действие внизу: стоит, идёт, бежит…")
		return
	if steps_on:
		say("Для записи нужна ровная земля: сними «Ступени и склон».")
		return
	_rec = {"act": act, "wait": 1.2, "keys": [], "t": 0.0, "on": false, "z": -INF, "up": false}
	say("Записываю…")

# начало и конец записи: у шага — левая ступня дальше всего впереди, у удара и прыжка — сам удар и прыжок
func _record(dt: float, a: String, on: bool, was: float) -> void:
	if _rec.is_empty():
		return
	if a != _rec["act"]:
		_rec.clear()
		say("Запись остановлена: действие сменилось.")
		return
	if float(_rec["wait"]) > 0.0:
		_rec["wait"] = float(_rec["wait"]) - dt
		return
	var sk := hero.skel
	var mark := false
	var stop := false
	match a:
		"walk", "run":
			var z := sk.get_bone_global_pose(sk.find_bone("foot.L")).origin.z
			mark = bool(_rec["up"]) and z < float(_rec["z"]) and z > 0.05
			if z != float(_rec["z"]):
				_rec["up"] = z > float(_rec["z"])
			_rec["z"] = z
			stop = mark and float(_rec["t"]) > 0.2
		"attack":
			mark = _swing > was
			stop = _swing <= 0.0
		"air":
			mark = not on and _vy > 5.0
			stop = on
		"climb":
			mark = true
			stop = float(_rec["t"]) >= TAU / (1.2 * hero.climb_cycle + 0.3)
		_:
			mark = true
			stop = float(_rec["t"]) >= 60.0 / def.breathe_rate
	if not bool(_rec["on"]):
		if not mark:
			return
		_rec["on"] = true
	elif stop:
		_finish_record()
		return
	var pose := {}
	for r: String in AnimClips.BONES:
		var i := sk.find_bone(AnimClips.BONES[r])
		if i >= 0:
			pose[r] = sk.get_bone_pose_rotation(i)
	# таз — от покоя: длина ног из hero_look в клип не попадает
	var hi := sk.find_bone("hips")
	pose["_p"] = sk.get_bone_pose_position(hi) - sk.get_bone_rest(hi).origin + (AnimClips.REST["hips"] as Vector3)
	(_rec["keys"] as Array).append([_rec["t"], pose])
	_rec["t"] = float(_rec["t"]) + dt

func _finish_record() -> void:
	var a: String = _rec["act"]
	var keys: Array = _rec["keys"]
	var ln := float(_rec["t"])
	_rec.clear()
	if keys.size() < 4:
		say("Не получилось записать, попробуй ещё раз.")
		return
	var loop := a != "attack" and a != "air"
	# сначала подробно, потом остаются несколько главных поз
	var poses: Array = []
	var n := clampi(int(round(ln * 24.0)), 8, 60)
	for i in (n if loop else n + 1):
		var k: Dictionary = keys[mini(keys.size() - 1, int(round(float(i) / n * keys.size())))][1]
		var q := {}
		for r: String in AnimClips.BONES:
			q[r] = k.get(r, Quaternion())
		poses.append({"t": ln * i / n, "q": q, "p": k["_p"]})
	_use_new(a, AnimClips.store("my_" + a, AnimClips.fewer(AnimClips.from_poses(poses, ln, loop))))
	edit_poses(a)

func _use_new(a: String, nm: String) -> void:
	if nm == "":
		say("Не удалось сохранить animations/hero_clips.tres")
		return
	(def.get(a) as HeroClipDef).clip = nm
	def.set(a + "_on", true)
	_changed()
	_panel()
	say("Готово: клип «%s». Нажми «Править позы» или «Сохранить»." % nm)

func edit_poses(a: String) -> void:
	var c: HeroClipDef = def.get(a)
	_rec.clear()
	_old_on = old.visible
	if not pose.open(a, c.clip, _box, _pose_bar):
		say("Сначала выбери клип.")
		return
	old.visible = false
	_low.visible = false
	_top.visible = false
	_pose_bar.visible = true
	hero.set_process(false)   # иначе ProcRig сам ставит героя в стойку
	_h = 0.0
	hero.position.y = 0.0
	_drag = false
	look_from(PI * 0.5)

func pose_saved(a: String, nm: String) -> void:
	(def.get(a) as HeroClipDef).clip = nm
	def.set(a + "_on", true)
	var e := def.store()
	_dirty = e != OK
	if e != OK:
		say("Клип сохранён, а настройки нет: ошибка %d" % e)
	elif def.enabled:
		say("Сохранено: клип «%s», в игре уже он" % nm)
	else:
		say("Сохранён клип «%s». В игре его пока не видно: снята галочка «Включено»" % nm)

## камера: 0 — спереди, PI — сзади
func look_from(a: float) -> void:
	_cam = Vector2(a, 0.12)
	_dist = 3.4

# ---------- панель ----------

func say(s: String) -> void:
	_msg.text = s

func _changed() -> void:
	_dirty = true
	say("Есть несохранённые изменения")

func btn(txt: String, f: Callable, to: Node) -> Button:
	var b := Button.new()
	b.text = txt
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if to == _box else TextServer.AUTOWRAP_OFF
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	to.add_child(b)
	return b

func _check(txt: String, v: bool, f: Callable, to: Node) -> CheckBox:
	var c := CheckBox.new()
	c.text = txt
	c.button_pressed = v
	c.focus_mode = Control.FOCUS_NONE
	c.clip_text = to == _box
	c.toggled.connect(f)
	to.add_child(c)
	return c

func title(txt: String) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.6))
	_box.add_child(l)

# ползунок поля o.f; пределы — из самого поля (@export_range)
func _slider(o: Resource, f: String, txt: String, to: Node) -> void:
	var lo := 0.0
	var hi := 1.0
	var st := 0.05
	for p in o.get_property_list():
		if p.name == f and p.hint == PROPERTY_HINT_RANGE:
			var h := String(p.hint_string).split(",")
			lo = float(h[0])
			hi = float(h[1])
			st = float(h[2])
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = "      " + txt
	l.custom_minimum_size.x = 225
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = st
	s.value = float(o.get(f))
	s.custom_minimum_size.x = 90
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	s.scrollable = false   # колесо листает панель, а не двигает ползунок
	var n := Label.new()
	n.custom_minimum_size.x = 48
	n.text = str(snappedf(s.value, 0.01))
	s.value_changed.connect(func(v: float) -> void:
		o.set(f, v)
		n.text = str(snappedf(v, 0.01))
		_changed())
	row.add_child(l)
	row.add_child(s)
	row.add_child(n)
	to.add_child(row)

func _ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var bg := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.11, 0.86)
	sb.set_content_margin_all(14)
	bg.add_theme_stylebox_override("panel", sb)
	bg.anchor_left = 1.0
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.offset_left = -470
	cl.add_child(bg)
	var v := VBoxContainer.new()
	bg.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_top = top
	btn("Сохранить", func() -> void:
		var e := def.store()
		_dirty = e != OK
		say("Сохранено в config/hero_anim.tres: в игре уже так" if e == OK else "Не сохранилось, ошибка %d" % e), top)
	btn("Вернуть как в файле", func() -> void:
		def = ResourceLoader.load(HeroAnimDef.PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as HeroAnimDef
		hero.layers.def_own = def
		_dirty = false
		_panel()
		say("Вернула то, что в файле"), top)
	_msg = Label.new()
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size = Vector2(420, 46)
	_msg.add_theme_color_override("font_color", Color(0.7, 0.95, 0.8))
	v.add_child(_msg)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_box)
	_panel()
	# внизу: что делает герой
	var low := PanelContainer.new()
	low.add_theme_stylebox_override("panel", sb)
	low.anchor_top = 1.0
	low.anchor_bottom = 1.0
	low.anchor_right = 1.0
	low.offset_right = -470
	low.offset_top = -112
	cl.add_child(low)
	_low = low
	_pose_bar = low.duplicate() as PanelContainer
	_pose_bar.visible = false
	cl.add_child(_pose_bar)
	var lv := VBoxContainer.new()
	low.add_child(lv)
	var row := HFlowContainer.new()
	lv.add_child(row)
	var grp := ButtonGroup.new()
	for a: String in ACTS:
		var b := btn(ACTS[a], func() -> void:
			_pick(a), row)
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = a == act
	var r2 := HBoxContainer.new()
	lv.add_child(r2)
	_check("Рядом — как раньше", false, func(on: bool) -> void: old.visible = on, r2)
	_check("Ступени и склон", false, _steps, r2)
	_check("Пиксельный герой", _sprites, func(on: bool) -> void:
		_sprites = on
		_dress(hero)
		_dress(old), r2)
	var l := Label.new()
	l.text = "   скорость"
	r2.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.6
	s.max_value = 8.0
	s.step = 0.1
	s.value = speed
	s.custom_minimum_size.x = 140
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(func(x: float) -> void: speed = x)
	_spd = s
	r2.add_child(s)

func _panel() -> void:
	for c in _box.get_children():
		c.queue_free()
	_check("Включено (снять — всё как раньше)", def.enabled, func(on: bool) -> void:
		def.enabled = on
		_changed(), _box)
	_check("И у жителей деревни", def.for_npcs, func(on: bool) -> void:
		def.for_npcs = on
		_changed(), _box)
	title("Готовые наборы")
	var pr := HFlowContainer.new()
	_box.add_child(pr)
	for q: Array in [["Как раньше", 0], ["Живая процедурная", 1], ["Вместе", 2], ["Клипы целиком", 3]]:
		btn(q[0], func() -> void:
			def.preset(q[1])
			_changed()
			_panel(), pr)
	title("Живость")
	for q: Array in LIVE:
		var f: String = q[0]
		_check(q[1], def.get(f), func(on: bool) -> void:
			def.set(f, on)
			_changed(), _box)
		for s: Array in q[2]:
			_slider(def, s[0], s[1], _box)
	title("Наклон головы, градусы")
	for q: Array in HEAD:
		_slider(def, q[0], q[1], _box)
	title("Клипы")
	for a: String in HeroAnimDef.ACTIONS:
		var c: HeroClipDef = def.get(a)
		_check("%s: клип" % ACTS[a], def.get(a + "_on"), func(on: bool) -> void:
			def.set(a + "_on", on)
			_changed()
			_panel.call_deferred(), _box)
		if not def.get(a + "_on") or c == null:
			continue
		var op := OptionButton.new()
		op.focus_mode = Control.FOCUS_NONE
		op.fit_to_longest_item = false
		op.clip_text = true
		op.add_item("— не выбран —")
		for nm in AnimClips.names():
			op.add_item(nm)
			if nm == c.clip:
				op.select(op.item_count - 1)
		op.item_selected.connect(func(i: int) -> void:
			c.clip = op.get_item_text(i) if i > 0 else ""
			_changed())
		_box.add_child(op)
		_check("прибавлять к процедурной", c.mode == 1, func(on: bool) -> void:
			c.mode = 1 if on else 0
			_changed(), _box)
		for p: Array in PARTS:
			_slider(c, p[0], p[1], _box)
		if a == "attack" or a == "air":
			_slider(c, "from", "начать с", _box)
			_slider(c, "to", "закончить на", _box)
		btn("Править позы этого клипа", edit_poses.bind(a), _box)
	for q: Array in FEET:
		var f: String = q[0]
		_check(q[1], def.get(f), func(on: bool) -> void:
			def.set(f, on)
			_changed(), _box)
	_slider(def, "clip_run_speed", "бег с, м/с (0 — как обычно)", _box)
	title("Свой клип")
	btn("Записать то, что герой делает сейчас, в клип", _start_record, _box)
