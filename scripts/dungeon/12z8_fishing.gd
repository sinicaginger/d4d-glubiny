extends "res://scripts/dungeon/12z7_easy_start.gd"
# РЫБАЛКА НА ХЛАМ: удочка (оружие с галочкой fish) у воды. Левая кнопка — забросить; поплавок нырнул — ещё раз.
# Рыбы нет: ловится только то, у чего in_water больше нуля в config/litter. Настройки — config/fishing.tres (FishingDef).
# Улов ложится в мешок для мусора (lit_bag), сколько чего выловлено — у героя, "fished": {вид → штук}.
# Поделки из выловленного видны в «Крафте» и без junk_on: _fish_recipe.

const FISH_FILE := "res://config/fishing.tres"
const FISH_CAST := 1      # замах
const FISH_FLY := 2       # поплавок летит
const FISH_WAIT := 3      # ждёт
const FISH_BITE := 4      # клюёт
const FISH_PULL := 5      # улов летит из воды
const FISH_SHOW := 6      # висит на леске
const FISH_BAG := 7       # падает в мешок
const FISH_REEL := 8      # пустой поплавок возвращается

var fished := {}               # вид мусора → сколько выловлено за всё время
var fish_st := 0               # что сейчас, 0 — не рыбачит
var _fish_d: FishingDef
var _fish_t := 0.0             # сколько идёт нынешнее состояние
var _fish_left := 0.0          # сколько ещё ждать
var _fish_nib: Array = []      # когда поплавок дёрнется просто так
var _fish_dip := 0.0           # насколько поплавок утянут
var _fish_at := Vector3.ZERO   # где поплавок лежит на воде
var _fish_stand := Vector3.ZERO
var _fish_from := Vector3.ZERO
var _fish_el := 0.6            # наклон удочки, рад: 0 — вперёд, больше π/2 — за спину
var _fish_side := 0.0          # и в сторону
var _fish_swing := 0.0         # в какую сторону отвести улов, чтобы герой его не загораживал
var _fish_tall := 0.3          # от середины улова до его верха
var _fish_tip := Vector3.ZERO
var _fish_tip_f := -9
var _fish_press := -9.0        # когда нажали: держать кнопку — не нажимать много раз
var _fish_id := ""
var _fish_last := ""
var _fish_node: Node3D         # поплавок
var _fish_thing: Node3D        # улов
var _fish_line: MeshInstance3D
var _fish_ring: ArrayMesh
var _fish_md := ""
var _fish_hot := 0.0

func _fishd() -> FishingDef:
	if _fish_d == null:
		_fish_d = load(FISH_FILE) as FishingDef if ResourceLoader.exists(FISH_FILE) else FishingDef.new()
	return _fish_d

func _fish_rod(it: Dictionary) -> bool:
	if String(it.get("slot", "")) != "weapon" or String(it.get("icon", "")) != "rod":
		return false
	for d: WeaponDef in _weapon_defs():
		if d.title == String(it.get("n", "")):
			return d.fish
	return false

func _fish_held() -> bool:
	return inv.size() > hot_sel and _fish_rod(inv[hot_sel])

# ───── СОХРАНЕНИЕ ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["fished"] = fished.duplicate()

func _hero_load() -> void:
	super()
	fished = (Game.hero_get(_hero_id()).get("fished", {}) as Dictionary).duplicate()

# ───── ВЕЩЬ ─────

func _recipe_make(r: RecipeDef) -> Dictionary:
	var it := super(r)
	if r.gives == 7 and _fish_rod(it):
		it["name"] = r.title      # просто «Удочка», а не «Ржавая удочка»
		it["ov"] = {}
	return it

func _item_desc(it: Dictionary) -> String:
	var s := super(it)
	return s + "\nУ воды левая кнопка забрасывает поплавок. Нырнул — нажми ещё раз." if _fishd().enabled and _fish_rod(it) else s

func _gear_role(it: Dictionary) -> String:
	return "Ловит хлам" if _fish_rod(it) else super(it)

func _fish_trial() -> String:
	var it := _recipe_make(_recipe("28g_udochka"))
	return "Удочка у тебя" if not it.is_empty() and _add_to_inv(it) else "В рюкзаке нет места"

# ───── КРАФТ: что мастерят из выловленного ─────

# из одного улова (и того, что добывают рядом), и хоть что-то из нужного уже вылавливал
func _fish_recipe(r: RecipeDef) -> bool:
	if not _fishd().enabled or not _fishd().crafts or not r.junk or r.where != 1 or not r.enabled:
		return false
	var had := false
	for id: String in _recipe_needs(r):
		var k := _need_litter(id)
		if k != null:
			if not k.enabled or k.in_water <= 0.0:
				return false
			had = had or fished.has(id)
		elif not _materials().has(id) or _mat_where(_materials()[id]) == "":
			return false
	return had

func _recipes(where := -1) -> Array:
	var out := super(where)
	if not _craft().junk_on and (where < 0 or where == 1) and not fished.is_empty():
		for r: Resource in _dir_res(RECIPE_DIR):
			if r is RecipeDef and _fish_recipe(r) and not out.has(r):
				out.append(r)
	return out

func _recipe_on(r: RecipeDef) -> bool:
	if r.gives == 7 and r.item == "udochka" and not _fishd().enabled:
		return false
	return super(r) or _fish_recipe(r) and _craft_tab_on(1) and _craft().menu_on

func _need_where(id: String) -> String:
	var k := _need_litter(id)
	if k == null or k.in_water <= 0.0 or not _fishd().enabled:
		return super(id)
	return "ловится удочкой" + ("; " + super(id) if _lit_def().enabled and k.often > 0.0 else "")

# ───── ГДЕ ЗАБРОСИТЬ ─────

# высота воды в этой точке или NAN: суша, мелко, мазут
func _fish_water(x: float, z: float) -> float:
	var c := _cell_of(Vector3(x, 0, z))
	if not _in_water(c) or _liq(c) != "вода" or String(surf_props.get(c, "")) == "oil" or not liquid_lvl.has(c):
		return NAN
	var y := float(liquid_lvl[c])
	return y if y - _surf_raw(x, z) >= _fishd().deep else NAN

# куда ляжет поплавок: туда, куда смотришь, а нет там воды — чуть в стороне. INF — некуда
func _fish_spot() -> Vector3:
	var d := _fishd()
	var pp := player.global_position
	var yaw := _face_yaw() if _orbit_on() else player.rotation.y
	for off: float in [0.0, 0.25, -0.25, 0.5, -0.5]:
		var dir := Vector3(-sin(yaw + off), 0, -cos(yaw + off))
		var best := Vector3.INF
		var bd := INF
		var r := d.far.x
		while r <= d.far.y:
			var p := pp + dir * r
			var y := _fish_water(p.x, p.z)
			if not is_nan(y) and y < pp.y + 0.6 and y > pp.y - 9.0 and absf(r - d.best) < bd and _fish_clear(Vector3(p.x, y, p.z)):
				bd = absf(r - d.best)
				best = Vector3(p.x, y, p.z)
			r += 0.5
		if best != Vector3.INF:
			return best
	return Vector3.INF

# между героем и водой нет бугра или скалы
func _fish_clear(to: Vector3) -> bool:
	var from := player.global_position + Vector3(0, 0.8, 0)
	for i in range(1, 8):
		var p := from.lerp(to, float(i) / 8.0)
		if _surf_raw(p.x, p.z) > p.y + 0.15 + 0.6 * sin(PI * float(i) / 8.0):
			return false
	return true

func _fish_can() -> bool:
	return _fishd().enabled and surface and world_on and _live() and not Game.nature_only() and not driving and not riding and not climbing and not rope_on \
		and not bool(get("wall_on")) and not bool(get("swimming")) and not blocking and dodge_t <= 0.0 and guard_break <= 0.0 and _fish_held()

# ───── КНОПКА ─────

func _attack() -> void:
	if not _fish_held() or not _fishd().enabled:
		super()
		return
	var held := _t - _fish_press < 0.12     # ту же кнопку ещё не отпустили
	_fish_press = _t
	if held and (fish_st > 0 or attack_cd > 0.0):
		return
	match fish_st:
		0, FISH_BAG:
			if _fish_can() and lock_e.is_empty() and not _foe_near(5.0) and attack_cd <= 0.0:
				var at := _fish_spot()
				if at != Vector3.INF:
					_fish_cast(at)
					return
			if fish_st == 0:
				super()
		FISH_WAIT:
			_fish_go(FISH_REEL)
		FISH_BITE:
			_fish_hook()
		FISH_SHOW:
			_fish_go(FISH_BAG)

func _chg_what() -> String:
	return "" if _fish_held() and _fishd().enabled else super()      # удочкой не замахиваются с зарядом

func _can_throw() -> bool:
	return fish_st == 0 and super()

func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	super(amount, from_pos, src, blockable)
	if fish_st > 0 and not src.is_empty():
		_fish_stop()

func _fish_go(st: int) -> void:
	fish_st = st
	_fish_t = 0.0
	if st == FISH_REEL or st == FISH_BAG:
		_fish_from = (_fish_node if st == FISH_REEL else _fish_thing).global_position

func _fish_cast(at: Vector3) -> void:
	_fish_stop()
	sitting = false
	_fish_at = at
	_fish_stand = player.global_position
	_fish_el = 0.9
	_fish_side = 0.0
	_fish_dip = 0.0
	attack_cd = maxf(attack_cd, 0.3)
	_fish_node = Node3D.new()
	var body := IconVox.body(IconVox.icon(["poplavok"], {}, _tex("rod")))
	if body != null:
		var v := VoxThing.make(body, Vector3.ONE * _fishd().float_size, false, _vs_material(true))
		_fish_node.add_child(v)
	else:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = _fishd().float_size * 0.3
		s.height = _fishd().float_size * 0.6
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.88, 0.25, 0.18)
		s.material = mt
		m.mesh = s
		_fish_node.add_child(m)
	world_root.add_child(_fish_node)
	_fish_node.global_position = player.global_position
	_fish_line = MeshInstance3D.new()
	_fish_line.mesh = ImmediateMesh.new()
	_fish_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.albedo_color = _fishd().line_color
	lm.render_priority = 6      # поверх воды
	_fish_line.material_override = lm
	_fish_line.top_level = true
	world_root.add_child(_fish_line)
	_fish_go(FISH_CAST)

func _fish_stop() -> void:
	if fish_st == FISH_PULL or fish_st == FISH_SHOW or fish_st == FISH_BAG:
		_fish_keep()            # поймал — уже не потеряешь
	fish_st = 0
	for n: Node in [_fish_node, _fish_thing, _fish_line]:
		if is_instance_valid(n):
			n.queue_free()
	_fish_node = null
	_fish_thing = null
	_fish_line = null

# ───── УЛОВ ─────

func _fish_kinds() -> Array:
	return _dir_res(LIT_DIR).filter(func(r: Resource) -> bool: return r is LitterKindDef and (r as LitterKindDef).enabled and (r as LitterKindDef).in_water > 0.0)

func _fish_pick() -> LitterKindDef:
	var all := _fish_kinds()
	var sum := 0.0
	var w: Array[float] = []
	for k: LitterKindDef in all:
		w.append(k.in_water * (0.35 if _lit_id(k) == _fish_last else 1.0))    # дважды подряд одно и то же — редко
		sum += w[-1]
	var r := randf() * sum
	for i in all.size():
		r -= w[i]
		if r <= 0.0:
			return all[i]
	return all[-1] if not all.is_empty() else null

func _fish_hook() -> void:
	var kd := _fish_pick()
	if kd == null:
		_fish_go(FISH_REEL)
		return
	_fish_id = _lit_id(kd)
	_fish_last = _fish_id
	_fish_thing = Node3D.new()
	var p := _lit_piece(kd, randi() % maxi(LitterLook.VARIANTS, kd.colors.size()))
	p.scale = Vector3.ONE * _lit_def().size * kd.size * _fishd().show_size
	_fish_thing.add_child(p)
	_fish_tall = maxf(0.05, p.get_aabb().end.y * p.scale.y) if p is VisualInstance3D else 0.3
	world_root.add_child(_fish_thing)
	_fish_thing.global_position = _fish_at
	_fish_from = _fish_at
	var c := get_viewport().get_camera_3d()
	_fish_swing = 0.65 if c != null and (_fish_at - player.global_position).normalized().dot(c.global_basis.x) < -0.1 else -0.65
	Audio.play("splash", _fish_at, -2.0, 1.15)
	_burst(_fish_at + Vector3(0, 0.1, 0), Color(0.82, 0.93, 1.0), 12, 3.0)
	_fish_wave(1.6)
	_fish_go(FISH_PULL)

# в мешок: счёт, строка в логе, новые поделки
func _fish_keep() -> void:
	if _fish_id == "":
		return
	var id := _fish_id
	_fish_id = ""
	var kd := _lit_kind(id)
	var first := not fished.has(id)
	var was := _recipes(1).filter(_recipe_on) if first else []
	lit_bag[id] = int(lit_bag.get(id, 0)) + 1
	fished[id] = int(fished.get(id, 0)) + 1
	Audio.play("pickup", player.global_position)
	_log(kd.title + (" ×%d" % int(lit_bag[id]) if int(lit_bag[id]) > 1 else ""), Color(0.85, 0.9, 0.85))
	if first:
		for r: RecipeDef in _recipes(1).filter(_recipe_on):
			if not was.has(r) and _recipe_open(r):
				_news_recipe(r, _recipe_id(r))
	_hero_save()

# ───── КАЖДЫЙ КАДР ─────

func _car_frame(delta: float) -> void:
	super(delta)
	_fish_reread(delta)
	if fish_st > 0:
		_fish_tick(delta)

func _fish_tick(delta: float) -> void:
	if not is_instance_valid(_fish_node) or not is_instance_valid(_fish_line) or not _fish_can() or player.global_position.distance_to(_fish_stand) > 1.2 \
			or fish_st in [FISH_PULL, FISH_SHOW, FISH_BAG] and not is_instance_valid(_fish_thing):
		_fish_stop()
		return
	_fish_t += delta
	var d := _fishd()
	var to := _fish_at - player.global_position
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 12.0))
	var el := 0.5
	var side := 0.0
	var quick := 7.0
	var tip := _fish_top()
	var fl := _fish_node
	match fish_st:
		FISH_CAST:
			el = 2.0
			quick = 14.0
			fl.global_position = tip + Vector3(0, -0.35, 0)
			if _fish_t > 0.3:
				_fish_from = fl.global_position
				Audio.play("rope_throw", player.global_position, -4.0, 1.3)
				_fish_go(FISH_FLY)
		FISH_FLY:
			quick = 20.0
			var ln := _fish_from.distance_to(_fish_at)
			var k := minf(1.0, _fish_t / (0.35 + ln * 0.045))
			fl.global_position = _fish_from.lerp(_fish_at, k) + Vector3(0, sin(k * PI) * ln * 0.22, 0)
			if k >= 1.0:
				Audio.play("splash", _fish_at, -14.0, 1.7)
				_burst(_fish_at + Vector3(0, 0.05, 0), Color(0.82, 0.93, 1.0), 4, 1.4)
				_fish_wave(0.8)
				_fish_dip = 0.7
				_fish_plan()
				_fish_go(FISH_WAIT)
		FISH_WAIT:
			_fish_dip = lerpf(_fish_dip, 0.0, minf(1.0, delta * 5.0))
			if not _fish_nib.is_empty() and _fish_t >= float(_fish_nib[0]):
				_fish_nib.pop_front()
				_fish_dip = 0.35
				_fish_wave(0.5)
			if _fish_t >= _fish_left:
				Audio.play("splash", _fish_at, -7.0, 1.4)
				_burst(_fish_at + Vector3(0, 0.05, 0), Color(0.82, 0.93, 1.0), 6, 2.0)
				_fish_wave(1.2)
				_fish_go(FISH_BITE)
		FISH_BITE:
			_fish_dip = lerpf(_fish_dip, 1.15 + 0.25 * sin(_t * 23.0), minf(1.0, delta * 16.0))
			el = 0.32 + 0.04 * sin(_t * 31.0)      # тянет: кончик клюёт вниз
			if fmod(_fish_t, 0.4) < delta:
				_fish_wave(0.9)
			if _fish_t > d.bite:
				if d.forgive:
					_fish_plan()
					_fish_go(FISH_WAIT)
				else:
					_fish_go(FISH_REEL)
		FISH_PULL:
			el = 0.8
			side = _fish_swing
			quick = 9.0
			var k := minf(1.0, _fish_t / 0.75)
			_fish_thing.global_position = _fish_from.lerp(_fish_hang(tip), smoothstep(0.0, 1.0, k)) + Vector3(0, sin(k * PI) * 1.3, 0)
			_fish_thing.rotation = Vector3(0, _fish_t * 7.0, 0)
			if fmod(_fish_t, 0.09) < delta:
				_burst(_fish_thing.global_position, Color(0.8, 0.92, 1.0), 1, 0.7)
			if k >= 1.0:
				_fish_go(FISH_SHOW)
		FISH_SHOW:
			el = 0.8
			side = _fish_swing
			var sw := exp(-_fish_t * 1.6)
			_fish_thing.global_position = _fish_hang(tip) + Vector3(sin(_t * 6.0), 0, cos(_t * 5.0)) * 0.12 * sw
			_fish_thing.rotation.y += delta * 2.2
			if fmod(_fish_t, 0.3) < delta:
				_burst(_fish_thing.global_position, Color(0.8, 0.92, 1.0), 1, 0.4)
			if _fish_t > d.show_time:
				_fish_go(FISH_BAG)
		FISH_BAG:
			el = 0.8
			var k := minf(1.0, _fish_t / 0.28)
			_fish_thing.global_position = _fish_from.lerp(player.global_position + Vector3(0, 0.1, 0), k)
			if Vanish.on():
				Vanish.dim(_fish_thing, smoothstep(0.6, 1.0, k))
			else:
				_fish_thing.scale = Vector3.ONE * (1.0 - 0.75 * k)
			if k >= 1.0:
				_fish_stop()
				return
		FISH_REEL:
			el = 1.0
			var k := minf(1.0, _fish_t / 0.4)
			fl.global_position = _fish_from.lerp(tip + Vector3(0, -0.35, 0), k) + Vector3(0, sin(k * PI) * 0.6, 0)
			if k >= 1.0:
				_fish_stop()
				return
	if fish_st == FISH_WAIT or fish_st == FISH_BITE:
		fl.global_position = _fish_at + Vector3(0, d.float_size * (0.12 - 0.6 * _fish_dip) + 0.018 * sin(_t * 2.1), 0)
		fl.rotation = Vector3(0.1 * sin(_t * 1.7), 0, 0.1 * cos(_t * 1.3))
	elif fish_st in [FISH_PULL, FISH_SHOW, FISH_BAG]:
		fl.global_position = _fish_thing.global_position + Vector3(0, _fish_tall + 0.08, 0)
		fl.visible = fish_st != FISH_BAG
	_fish_el = lerpf(_fish_el, el, minf(1.0, delta * quick))
	_fish_side = lerpf(_fish_side, side, minf(1.0, delta * quick))
	_fish_draw(tip, fl.global_position + Vector3(0, d.float_size * 0.45, 0))

func _fish_plan() -> void:
	var d := _fishd()
	_fish_left = randf_range(minf(d.wait.x, d.wait.y), maxf(d.wait.x, d.wait.y))
	_fish_nib = []
	for i in randi_range(0, d.nibbles):
		_fish_nib.append(randf_range(0.8, maxf(0.9, _fish_left - 0.7)))
	_fish_nib.sort()

func _fish_hang(tip: Vector3) -> Vector3:
	return tip + Vector3(0, -0.6 - _fish_tall, 0)

# ───── ВИД ─────

# куда смотрит удочка
func _fish_dir() -> Vector3:
	var yaw := player.rotation.y + _fish_side
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	return (f * cos(_fish_el) + Vector3.UP * sin(_fish_el)).normalized()

# кончик удочки: где его нарисовали в прошлом кадре, а от первого лица — перед камерой
func _fish_top() -> Vector3:
	if Engine.get_process_frames() - _fish_tip_f <= 2:
		return _fish_tip
	if tp_on or cam == null:
		return player.global_position + Vector3(0, 0.15, 0) + _fish_dir() * _fishd().rod_length * 0.9
	return cam.global_position + cam.global_basis * Vector3(0.3, -0.1, -1.1)

func _weapon_out() -> bool:
	return fish_st > 0 or super()

var _rod_at := Vector3.ZERO  # где её держат, в мире
var _grip_own := false      # _aim_grip сам поставил вещь на место (удочка на рыбалке)
# удочка в руке, пока рыбачит: рука впереди, прут туда, куда надо, а не как у меча
func _aim_grip(mi: MeshInstance3D, hand: Node3D, fit: Transform3D, size: float, mirror: bool, bow: bool) -> void:
	if fish_st == 0:
		super(mi, hand, fit, size, mirror, bow)
		return
	var model := tp_root.get_node_or_null("Model")
	var f := _fish_dir()
	var flat := Vector3(-sin(player.rotation.y), 0, -cos(player.rotation.y))
	var right := flat.cross(Vector3.UP)
	var back := clampf((_fish_el - 0.6) / 1.4, 0.0, 1.0)
	var at := player.global_position + right * 0.24 + flat * lerpf(0.42, 0.12, back) + Vector3(0, lerpf(0.12, 0.62, back), 0)
	if model != null:
		model.set("hold_at", at)
		model.set("hold_k", 1.0)
	var ln := _fishd().rod_length
	var h := hand.global_position
	if h.distance_to(at) > 0.45:
		h = at          # рука ещё не дотянулась или модель без рук
	var body := IconVox.body(_item_icon(inv[hot_sel]))
	if body != null and body.size != Vector3.ZERO:
		var k := ln / body.size.y
		# середина сетки — в середине удочки; в кулаке — её низ
		var x := (right - f * right.dot(f)).normalized()
		mi.global_transform = Transform3D(Basis(x, f, x.cross(f)).scaled(Vector3.ONE * k), h + f * ln * 0.38)
		if mi.mesh != body.mesh:      # своя модель удочки у героя из файла: другой размер и середина
			var bx := mi.mesh.get_aabb()
			mi.global_transform *= Transform3D(Basis.from_scale(Vector3.ONE * body.size.y / bx.size.y), -bx.get_center() * body.size.y / bx.size.y)
		_grip_own = true
		_rod_at = h
	_fish_tip = h + f * ln * 0.88
	_fish_tip_f = Engine.get_process_frames()

# леска: провисает, когда поплавок лежит, натянута, когда тянут
func _fish_draw(a: Vector3, b: Vector3) -> void:
	var im := _fish_line.mesh as ImmediateMesh
	im.clear_surfaces()
	var c := get_viewport().get_camera_3d()
	if c == null or a.distance_to(b) < 0.05:
		return
	_fish_line.global_transform = Transform3D.IDENTITY
	var sag := a.distance_to(b) * (0.12 if fish_st == FISH_WAIT or fish_st == FISH_FLY else 0.01)
	var o := c.global_position
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := 14
	for i in n + 1:
		var k := float(i) / float(n)
		var p := a.lerp(b, k) - Vector3(0, sin(k * PI) * sag, 0)
		var wide := maxf(_fishd().line_width, p.distance_to(o) * 0.0011)      # издали не тоньше точки экрана
		var s := (b - a).cross(o - p).normalized() * wide * 0.5
		im.surface_add_vertex(p - s)
		im.surface_add_vertex(p + s)
	im.surface_end()

# круг по воде
func _fish_wave(size: float) -> void:
	if _fish_ring == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 32:
			var a := Vector3(cos(TAU * i / 32.0), 0, sin(TAU * i / 32.0))
			var b := Vector3(cos(TAU * (i + 1) / 32.0), 0, sin(TAU * (i + 1) / 32.0))
			for v: Vector3 in [a * 0.92, a, b, a * 0.92, b, b * 0.92]:
				st.add_vertex(v)
		_fish_ring = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 5
	m.albedo_color = Color(0.9, 0.97, 1.0, 0.45)
	var mi := MeshInstance3D.new()
	mi.mesh = _fish_ring
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(mi)
	mi.global_position = _fish_at + Vector3(0, 0.03, 0)
	mi.scale = Vector3.ONE * 0.12
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3(size, 1.0, size), 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(m, "albedo_color:a", 0.0, 1.1)
	tw.chain().tween_callback(mi.queue_free)

# fishing.tres поменяли в редакторе при запущенной игре (из P он меняется сразу)
func _fish_reread(delta: float) -> void:
	if not OS.has_feature("editor"):
		return
	_fish_hot += delta
	if _fish_hot < 1.0:
		return
	_fish_hot = 0.0
	var md := FileWatch.md5(FISH_FILE)
	if _fish_md != "" and md != _fish_md:
		Game.reread(FISH_FILE)
		_fish_d = null
	_fish_md = md
