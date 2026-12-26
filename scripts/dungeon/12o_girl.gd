extends "res://scripts/dungeon/12o_intro.gd"
# НАЧАЛО С ПАСТУШКОЙ: героя находит одна девушка, просит отнести ящик и по дороге понемногу рассказывает. В деревне больше никого:
# остальные приходят потом, а пока их нет, отдых, торговля и кузнечное дело — у неё. Слова и числа — config/story_girl.tres (StoryStartDef).
# История та же, что в world.tres: здесь её копия с другим началом, число шагов прежнее, поэтому место в истории у героя общее.
# В герое хранится «начинал с девушкой»: poi_done, ключ GIRL_KEY. Галочка снята или герой старый — ничего здесь не действует.

const GIRL_KEY := "girl"
const RIDGE_KEY := "ridge"   # начало с костром на высоте (StoryStartDef.journey, 12v_ridge.gd), а не с ящиком
const GIRL_FILE := "res://config/story_girl.tres"
const GIRL_MAN := "res://config/villagers/09_pastushka.tres"
const GIRL_MOVE := 30.0      # дальше этого от обоих мест герой не заметит, как она перешла, м

var _girl := false           # у этого героя начало с ней
var _ridge := false          # и первым делом идёт к костру на высоте
var _girl_story: StoryDef    # копия истории с её началом
var _girl_base: StoryDef     # с какой истории снята
var _girl_said := 0          # сколько реплик по дороге уже сказано
var _girl_bub: Label
var _girl_bub_t := 0.0
var _girl_acts: Array[Callable] = []   # что делают строки разговора
var _girl_inn := false       # отдыхают и выбирают дорогу у неё

func _girl_def() -> StoryStartDef:
	return load(GIRL_FILE) as StoryStartDef if ResourceLoader.exists(GIRL_FILE) else null

# такое начало подходит истории, которая сама начинается с ящика
func _girl_fits(b: StoryDef) -> bool:
	var d := _girl_def()
	return d != null and d.enabled and b != null and b.enabled and b.intro and b.steps.size() > d.steps.size() and b.steps[0].kind == STEP_BOX \
		and _wdef().village_npcs and _dlv().enabled and ResourceLoader.exists(GIRL_MAN) and (load(GIRL_MAN) as VillagerDef).enabled

func _hero_load() -> void:
	_girl = false
	_ridge = false
	_girl_story = null
	_girl_said = 0
	super()
	if not world_on or not _girl_fits(super._story()):
		return
	if story_i == 0 and dlv_n == 0 and not poi_done.has(INTRO_KEY) and not poi_done.has(BOX_KEY) and not poi_done.has(GIRL_KEY):
		poi_done.append(GIRL_KEY)
		if _girl_def().journey and _girl_def().top_steps.size() == _girl_def().steps.size():
			poi_done.append(RIDGE_KEY)
	_girl = poi_done.has(GIRL_KEY)
	_ridge = _girl and poi_done.has(RIDGE_KEY)

# ───── ИСТОРИЯ С ДРУГИМ НАЧАЛОМ ─────

func _story() -> StoryDef:
	var b := super()
	if not _girl or b == null:
		return b
	if _girl_story == null or _girl_base != b:
		_girl_base = b
		_girl_story = _girl_make(b, _girl_def())
	return _girl_story

func _story_id() -> String:
	var b := super._story()
	return b.resource_path.get_file().get_basename() if _girl and b != null else super()

func _girl_make(b: StoryDef, d: StoryStartDef) -> StoryDef:
	var s := b.duplicate() as StoryDef
	s.intro_who = GIRL_KEY
	s.intro_wake = d.wake
	s.intro_says = d.says
	s.intro_box = d.box
	s.intro_go = d.go
	s.box_hush = d.box_hush
	if d.rope_lost != "":
		s.rope_lost = d.rope_lost
	var own := d.steps
	if _ridge:
		s.intro_says = d.top_says
		s.intro_box = d.top_ask
		s.intro_go = d.top_go
		s.box_hush = ""     # костёр не горит — а отдохнуть и поторговать у неё всё равно можно
		s.box_to = d.top_to
		s.box_put = d.top_put
		s.guide = false     # никуда не ведёт: герой идёт сам
		own = d.top_steps
	var st: Array[StoryStepDef] = b.steps.duplicate()
	for i in own.size():
		st[i] = own[i]
	s.steps = st
	var ns: Array[StoryNpcDef] = b.npcs.duplicate()
	for o: StoryNpcDef in d.npcs:
		var n := o
		for k in ns.size():
			if ns[k].role == o.role:
				n = ns[k].duplicate() as StoryNpcDef
				n.comes_deliveries = o.comes_deliveries
				n.comes_towers = o.comes_towers
				n.comes_text = o.comes_text
				ns.remove_at(k)
				break
		ns.append(n)
	s.npcs = ns
	return s

# в мире без вышек остальные приходят после посылок
func _npc_here(n: Dictionary) -> bool:
	if _girl and captured_places.is_empty() and String(n["at"]) == "":
		var s := _story_npc(String(n["role"]))
		if s != null and _dlv_on() and dlv_n < s.comes_towers * _girl_def().no_tower_deliveries:
			return false
	return super(n)

# ───── ГДЕ ОНА ─────

func _surf_npcs(rng: RandomNumberGenerator, keeper: Vector3) -> void:
	super(rng, keeper)
	if not _girl:
		return
	var at := _girl_spot()
	var n := _npc_make(load(GIRL_MAN) as VillagerDef, at[0], at[1], _own_rng(village_cell, 93), true)
	n["title"] = ""
	interacts.append({"kind": "npc", "pos": (at[0] as Vector3) + Vector3(0, 1.0, 0), "node": n["node"], "npc": n["id"]})

# [место, куда смотрит]: до разговора у кристалла — рядом с ним, потом — у двери мельницы (12s_mill.gd), а без мельницы — там же
func _girl_spot() -> Array:
	var yard: Dictionary = call("_mill_yard") if has_method("_mill_yard") and (_ridge or story_i >= _girl_def().steps.size()) else {}
	if yard.has("door"):
		var door: Vector3 = yard["door"]
		door.y = _surf_h(door)
		return [door, ((yard.get("face", Vector3.BACK) as Vector3) * Vector3(1, 0, 1)).normalized()]
	var c := _cc(village_cell)
	var p := c + Vector3(0, 0, 3.0)
	for r: float in [3.0, 4.0, 5.0]:
		var found := false
		for a: float in [0.6, -0.6, 1.0, -1.0, 1.5, -1.5, 0.0, 2.2, -2.2, PI]:   # с южной стороны: оттуда приходят
			var q := c + Vector3(sin(a), 0, cos(a)) * r
			var cell := _cell_of(q)
			if _walk(cell) and pool_map[_idx(cell.x, cell.y)] == 0 and absf(_fh(cell) - _fh(village_cell)) < 1.0 and not String(surf_props.get(cell, "")) in ["npc", "well", "merchant", "post", "board", "house"]:
				p = q
				found = true
				break
		if found:
			break
	p.y = _surf_h(p)
	return [p, ((c - p) * Vector3(1, 0, 1)).normalized()]

func _girl_npc() -> Dictionary:
	return _npc_of_role(GIRL_KEY) if _girl else {}

func _people_sync(first := false) -> void:
	super(first)
	var n := _girl_npc()
	if n.is_empty() or not _guide.is_empty():
		return
	var at := _girl_spot()
	var to: Vector3 = at[0]
	var was: Vector3 = n["pos"]
	if was.distance_to(to) < 0.6:
		return
	if not first:
		var me := player.global_position
		if scr != "play" or _on_screen(was) or (_on_screen(to) and me.distance_to(to) < GIRL_MOVE) or me.distance_to(was) < 6.0:
			return
	(n["node"] as Node3D).position = to
	(n["body"] as Node3D).position = to + Vector3(0, 0.9, 0)
	n["pos"] = to
	n["face"] = at[1]
	for it: Dictionary in interacts:
		if String(it.get("npc", "")) == String(n["id"]):
			it["pos"] = to + Vector3(0, 1.0, 0)

# в юбке в кругу не сидят: она стоит рядом
func _npc_sit(n: Dictionary, on: bool) -> void:
	super(n, on and String(n["role"]) != GIRL_KEY)

# ───── ГОВОРИТ НА ХОДУ ─────

func _guide_tick(delta: float) -> void:
	super(delta)
	if not _girl or _guide.is_empty() or String(_guide["state"]) != "lead" or _girl_bub_t > 0.0:
		return
	var d := _girl_def()
	var path: PackedVector2Array = _guide["path"]
	var n: Dictionary = _guide["n"]
	if _girl_said >= d.way.size() or path.is_empty() or (n["pos"] as Vector3).distance_to(player.global_position) > 12.0:
		return
	var k := float(_girl_said) / maxf(1.0, float(d.way.size() - 1))
	if float(int(_guide["i"])) / float(path.size()) >= lerpf(d.way_from, d.way_to, k):
		_girl_say(n, _story_fmt(d.way[_girl_said]), d.way_time)
		_girl_said += 1

func _girl_say(n: Dictionary, t: String, sec: float) -> void:
	_girl_hush()
	_say("%s: %s" % [_npc_name(n), t], sec, Color(1.0, 0.9, 0.9))
	if talk_ui == null:
		return
	# внизу экрана, над ячейками: без окна, чтобы видно было дорогу
	var l := Label.new()
	l.text = "%s: %s" % [_npc_name(n), t]
	l.theme = talk_ui.theme
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.anchor_left = 0.28
	l.anchor_right = 0.72
	l.anchor_top = 0.6
	l.anchor_bottom = 0.79
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color(1.0, 0.97, 0.92))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 8)
	var on := talk_ui.get_parent()
	on.add_child(l)
	on.move_child(l, talk_ui.get_index())   # окна и разговоры — поверх
	_girl_bub = l
	_girl_bub_t = sec

func _girl_hush() -> void:
	if is_instance_valid(_girl_bub):
		_girl_bub.queue_free()
	_girl_bub = null
	_girl_bub_t = 0.0

func _npc_tick(delta: float) -> void:
	super(delta)
	if _girl_bub_t > 0.0:
		_girl_bub_t -= delta
		if is_instance_valid(_girl_bub):
			_girl_bub.visible = scr == "play" and not big_map
		if _girl_bub_t <= 0.0:
			_girl_hush()

# чего не успела сказать по дороге, говорит у кристалла
func _step_says(s: StoryStepDef) -> Array[String]:
	if not _girl or _ridge or s.target != GIRL_KEY or _girl_said >= _girl_def().way.size():
		return super(s)
	_girl_hush()
	return _girl_def().way.slice(_girl_said) + s.says

# ───── ПОКА ДРУГИХ НЕТ, ОТДЫХ, ТОРГОВЛЯ И КУЗНЕЦ — У НЕЁ ─────

func _girl_for(role: String) -> bool:
	var o := _npc_of_role(role)
	return not o.is_empty() and o.has("away")

func _talk_npc(it: Dictionary) -> void:
	var n := _npc_by_id(String(it.get("npc", "")))
	if n.is_empty() or String(n["role"]) != GIRL_KEY or talk_ui == null:
		super(it)
		return
	_story_event(0, GIRL_KEY)
	var d := _girl_def()
	var ch: Array = []
	_girl_acts.clear()
	var add := func(t: String, on: bool, act: Callable) -> void:
		if on and t != "":
			ch.append(t)
			_girl_acts.append(act)
	add.call(d.menu_rest, _girl_for("keeper"), _tavern_rest)
	add.call(d.menu_buy, _girl_for("merchant"), func() -> void: _open_inv(true))
	add.call(d.menu_smith, _girl_for("smith"), func() -> void: _open_smith(n))
	add.call(d.menu_travel, _girl_for("keeper") and _travel_spots().any(func(v: Dictionary) -> bool: return Vector2(_cell_of(player.global_position) - (v["cell"] as Vector2i)).length() > 20.0), func() -> void:
		_girl_inn = true
		_open_tavern())
	add.call(d.menu_ask, not _npc_early(n), func() -> void: _girl_ask(it))
	if ch.is_empty():
		super(it)
		return
	ch.append(d.menu_bye)
	_talk_npc_id = String(n["id"])
	_post_say(GIRL_KEY, _npc_name(n), _npc_hello(n), ch)
	_talk_face(n)

func _girl_ask(it: Dictionary) -> void:
	super._talk_npc(it)

func _talk_choice(i: int) -> void:
	if _post_mode != GIRL_KEY:
		super(i)
		return
	_talk_close()
	if i >= 0 and i < _girl_acts.size():
		_girl_acts[i].call()

func _inn_host() -> Dictionary:
	return _girl_npc() if _girl_inn else super()

func _set_scr(s: String) -> void:
	if s != "tavern":
		_girl_inn = false
	super(s)
