extends "res://scripts/dungeon/12p_place.gd"
# ТЁМНОЕ НАЧАЛО: когда герой впервые входит в мир, до поля и встречи идёт короткая сцена (scripts/ui/prologue.gd,
# настройки — config/prologue.tres). Пока она идёт, scr = "prologue": мир под ней стоит, клавиши игры не действуют.
# В сохранение ничего не пишется: герой, который в этом мире уже был, её не увидит.

const PROLOGUE_FILE := "res://config/prologue.tres"

var _pro_want := false      # показать, как только мир готов
var _pro_wake := false      # после неё герой просыпается в поле (12o_intro.gd)
var _pro: Prologue = null

func _prologue_def() -> PrologueDef:
	return load(PROLOGUE_FILE) as PrologueDef if ResourceLoader.exists(PROLOGUE_FILE) else null

func _surf_car_spawn() -> void:   # решаем до super: внутри него 12o_intro.gd кладёт героя в поле и зовёт _intro_before
	var d := _prologue_def()
	_pro_wake = false
	_pro_want = d != null and d.enabled and wild_now and world_on and surface and not CFG.test_on and try_biome == null \
		and not Game.nature_only() and _hero_look() != null and ResourceLoader.exists(Prologue.RIG)
	super()

# мир построен, герой лежит в поле, экран чёрный: сначала — тёмная сцена
func _intro_before() -> void:
	if _pro_want:
		_pro_wake = true
	else:
		super()

func _world_tick(delta: float) -> void:
	if _pro_want and scr == "play" and not _need_create:
		_pro_want = false
		_prologue_start()
	elif _pro != null and is_instance_valid(_pro) and scr == "prologue":
		# поле под сценой не рисуем: видеокарта занята только ею. Последние полсекунды — рисуем, чтобы первый кадр был готов
		get_viewport().disable_3d = not Loading.is_open() and not _pro.almost()
	super(delta)

func _prologue_start() -> void:
	_pro = Prologue.new()
	_pro.setup(_prologue_def(), _hero_look(), call("_vs_material", true), CFG.hero_model_scale)
	add_child(_pro)
	_pro.ended.connect(_prologue_end)
	_set_scr("prologue")
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _prologue_end() -> void:
	get_viewport().disable_3d = false
	_set_scr("play")
	if _pro_wake:
		_pro_wake = false
		_wake_scene()
