extends "res://scripts/dungeon/12p_place.gd"
# СЦЕНЫ ПЕРЕД ИГРОЙ: когда герой впервые входит в мир, до поля и встречи по очереди идут завод (scripts/ui/prologue.gd,
# config/prologue.tres) и сон с ангелом (scripts/ui/angel_dream.gd, config/angel.tres); у каждой своя галочка.
# Пока они идут, scr = "prologue": мир под ними стоит, клавиши игры не действуют.
# В сохранение ничего не пишется: герой, который в этом мире уже был, их не увидит.

const PROLOGUE_FILE := "res://config/prologue.tres"

var _pro_list: Array[String] = []   # что ещё показать: "factory", "angel"
var _pro_want := false      # показать, как только мир готов
var _pro_wake := false      # после них герой просыпается в поле (12o_intro.gd)
var _pro: IntroScene = null

func _prologue_def() -> PrologueDef:
	return load(PROLOGUE_FILE) as PrologueDef if ResourceLoader.exists(PROLOGUE_FILE) else null

func _surf_car_spawn() -> void:   # решаем до super: внутри него 12o_intro.gd кладёт героя в поле и зовёт _intro_before
	_pro_wake = false
	_pro_list.clear()
	if wild_now and world_on and surface and not CFG.test_on and try_biome == null and not Game.nature_only() and not Game.trial():
		var d := _prologue_def()
		if d != null and d.enabled and _hero_look() != null and ResourceLoader.exists(Prologue.RIG):
			_pro_list.append("factory")
		var a := Angel.def()
		if a != null and a.dream and not a.lines.is_empty():
			_pro_list.append("angel")
	_pro_want = not _pro_list.is_empty()
	super()

# мир построен, герой лежит в поле, экран чёрный: сначала — сцены
func _intro_before() -> void:
	if _pro_want:
		_pro_wake = true
	else:
		super()

func _world_tick(delta: float) -> void:
	if _pro_want and scr == "play" and not _need_create:
		_pro_want = false
		_set_scr("prologue")
		_prologue_next()
	elif _pro != null and is_instance_valid(_pro) and scr == "prologue":
		# поле под сценой не рисуем: видеокарта занята только ею. Последние полсекунды — рисуем, чтобы первый кадр был готов
		get_viewport().disable_3d = not Loading.is_open() and not (_pro_list.is_empty() and _pro.almost())
	super(delta)

func _prologue_next() -> void:
	if _pro_list.is_empty():
		_prologue_end()
		return
	if _pro_list.pop_front() == "factory":
		var p := Prologue.new()
		p.setup(_prologue_def(), _hero_look(), call("_vs_material", true), CFG.hero_model_scale)
		_pro = p
	else:
		var a := AngelDream.new()
		a.setup(Angel.def())
		_pro = a
	add_child(_pro)
	_pro.ended.connect(_prologue_next)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _prologue_end() -> void:
	get_viewport().disable_3d = false
	_set_scr("play")
	if _pro_wake:
		_pro_wake = false
		_wake_scene()
