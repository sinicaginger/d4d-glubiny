@tool
class_name HeroAnimDef
extends Resource
## АНИМАЦИЯ ГЕРОЯ ГАЛОЧКАМИ. Файл — config/hero_anim.tres.
## Нынешняя процедурная походка (ProcRig) остаётся основой. Каждая галочка добавляет к ней что-то одно;
## сними все — всё как раньше. Смотреть и крутить удобнее в scenes/hero_anim_lab.tscn (запусти её F6).
## В запущенной игре правки подхватываются сами после сохранения файла.

const PATH := "res://config/hero_anim.tres"
const ACTIONS := ["idle", "walk", "run", "air", "sit", "climb", "attack"]   # удар — последним: он ложится поверх остальных

@export var enabled := true      ## общий выключатель: снята — анимация ровно такая, как была
@export var for_npcs := true     ## то же самое у жителей деревни

@export_tool_button("Всё выключить (как раньше)") var _b_off: Callable = preset.bind(0)
@export_tool_button("Живая процедурная") var _b_live: Callable = preset.bind(1)
@export_tool_button("Вместе: ноги процедурные, верх из клипов") var _b_mix: Callable = preset.bind(2)
@export_tool_button("Клипы целиком") var _b_clip: Callable = preset.bind(3)

@export_group("Живость (поверх любой анимации)")
@export var breathe := true                                    ## дыхание, когда стоит или сидит: грудь и плечи поднимаются
@export_range(0.0, 3.0, 0.05) var breathe_power := 1.0         ## насколько заметно
@export_range(4.0, 60.0, 1.0) var breathe_rate := 16.0         ## вдохов в минуту
@export var breathe_tired := true                              ## после бега дышит чаще и глубже, потом успокаивается
@export var sway := false                                      ## стоя переносит вес с ноги на ногу
@export_range(0.0, 3.0, 0.05) var sway_power := 1.0
@export var arms_loose := false                                ## руки расслаблены: чуть в стороны, локти согнуты
@export_range(0.0, 3.0, 0.05) var arms_loose_power := 1.0
@export var arms_follow := false                               ## инерция рук: отстают от корпуса и докачиваются
@export_range(0.0, 3.0, 0.05) var arms_follow_power := 1.0
@export var twist := false                                     ## плечи поворачиваются навстречу тазу на каждом шаге
@export_range(0.0, 3.0, 0.05) var twist_power := 1.0
@export var foot_roll := false                                 ## перекат стопы: ставит на пятку, отталкивается носком
@export_range(0.0, 3.0, 0.05) var foot_roll_power := 1.0
@export var lean_move := false                                 ## наклон при разгоне, торможении и в поворотах
@export_range(0.0, 3.0, 0.05) var lean_move_power := 1.0
@export var land := false                                      ## приземление: пружинит коленями, сильнее с большой высоты
@export_range(0.0, 3.0, 0.05) var land_power := 1.0
@export var head_steady := false                               ## голова держится ровно, хотя корпус наклоняется
@export_range(0.0, 1.0, 0.05) var head_steady_power := 0.7
@export var head_turn := false                                 ## голова первой поворачивается в сторону поворота
@export_range(0.0, 3.0, 0.05) var head_turn_power := 1.0
@export_subgroup("Наклон головы")
@export_range(-45.0, 45.0, 1.0) var head_pitch := 0.0          ## вниз (+) или вверх (−), градусы
@export_range(-45.0, 45.0, 1.0) var head_roll := 0.0           ## к левому плечу (+) или к правому (−), градусы
@export_range(-60.0, 60.0, 1.0) var head_yaw := 0.0            ## поворот влево (+) или вправо (−), градусы
@export_range(-45.0, 45.0, 1.0) var head_pitch_run := 0.0      ## добавка к наклону на бегу: вниз (+) или вверх (−), градусы
@export_subgroup("")
@export var attack_body := false                               ## удар всем телом: корпус закручивается и раскручивается
@export_range(0.0, 3.0, 0.05) var attack_body_power := 1.0
@export var smooth := false                                    ## плавные переходы между стойкой, бегом, прыжком, ударом
@export_range(0.02, 0.6, 0.01) var smooth_time := 0.16         ## длительность перехода, с

## движение по ключевым позам. Галочка — включить клип для этого действия, ниже — какой клип и сколько его в каждой части тела
@export_group("Клипы (готовые и свои)")
@export var idle_on := false      ## стоит
@export var idle: HeroClipDef
@export var walk_on := false      ## идёт
@export var walk: HeroClipDef
@export var run_on := false       ## бежит
@export var run: HeroClipDef
@export var air_on := false       ## в воздухе
@export var air: HeroClipDef
@export var attack_on := false    ## бьёт
@export var attack: HeroClipDef
@export var sit_on := false       ## сидит
@export var sit: HeroClipDef
@export var climb_on := false     ## лезет по стене
@export var climb: HeroClipDef
@export_subgroup("Ноги в клипах")
@export var clip_ground := true   ## ступни из клипа встают на землю: на склонах и ступенях не висят и не проваливаются
@export var clip_stretch := true  ## на большой скорости шаг длиннее, а не только чаще
@export var clip_strafe := true   ## боком и назад: таз разворачивается по ходу, а грудь смотрит вперёд

## вместо бега — тот же клип ходьбы, только чаще: клип бега не включается ни на какой скорости
@export var walk_always := false
## с какой скорости вместо клипа ходьбы берётся клип бега, м/с. 0 — как у походки (game_config gait_run_speed)
@export_range(0.0, 10.0, 0.1) var clip_run_speed := 0.0

func _init() -> void:
	if idle == null:
		idle = HeroClipDef.make("idle", 1, 1, 1, 1)
		walk = HeroClipDef.make("walk", 1, 1, 1, 1)
		run = HeroClipDef.make("run", 1, 1, 1, 1)
		air = HeroClipDef.make("jump", 1, 1, 1, 0.5)
		attack = HeroClipDef.make("attack", 0, 1, 0.5, 1)
		sit = HeroClipDef.make("", 1, 1, 1, 1)
		climb = HeroClipDef.make("", 1, 1, 1, 1)

const LIVE := ["breathe", "sway", "arms_loose", "arms_follow", "twist", "foot_roll", "lean_move", "land", "head_steady", "head_turn", "attack_body", "smooth"]

const HEAD := ["head_pitch", "head_roll", "head_yaw", "head_pitch_run"]

## готовые наборы галочек: 0 — как раньше, 1 — живая процедурная, 2 — вместе, 3 — клипы целиком
func preset(n: int) -> void:
	enabled = n > 0
	for f: String in LIVE:
		set(f, n > 0)
	for a: String in ACTIONS:
		var c: HeroClipDef = get(a)
		set(a + "_on", n >= 2 and c != null and c.clip != "")
		if c == null or n < 2:
			continue
		c.weight = 1.0
		c.mode = 0
		if n == 2:
			c.exact = false
		c.legs = 0.0 if n == 2 or a == "attack" else 1.0
		c.body = 0.7 if n == 2 else 1.0
		c.head = 0.7 if n == 2 else 1.0
		c.arms = 0.5 if a == "air" else 1.0
	notify_property_list_changed()
	emit_changed()

## включено ли хоть что-то (иначе позу никто не трогает)
func any() -> bool:
	if not enabled:
		return false
	for f: String in LIVE:
		if get(f):
			return true
	for f: String in HEAD:
		if get(f) != 0.0:
			return true
	for a: String in ACTIONS:
		if get(a + "_on"):
			return true
	return false

# общий для всех моделей экземпляр; при запуске из редактора перечитывается, когда файл сохранили
static var _cur: HeroAnimDef = null
static var _mt := 0
static var _next := 0
static func current() -> HeroAnimDef:
	var now := Time.get_ticks_msec()
	if now < _next:
		return _cur
	_next = now + 500
	if _cur == null:
		_cur = load(PATH) as HeroAnimDef if ResourceLoader.exists(PATH) else HeroAnimDef.new()
		_mt = FileAccess.get_modified_time(PATH) if FileAccess.file_exists(PATH) else 0
	elif OS.has_feature("editor") and FileAccess.file_exists(PATH):
		var m := FileAccess.get_modified_time(PATH)
		if m != _mt:
			_mt = m
			var n := ResourceLoader.load(PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as HeroAnimDef
			if n != null:
				_cur = n
	return _cur

## сохранить (сцена-мастерская)
func store() -> Error:
	var uid := ResourceLoader.get_resource_uid(PATH)
	var e := ResourceSaver.save(self, PATH)
	if e == OK and uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(PATH, uid)
	_mt = FileAccess.get_modified_time(PATH)
	return e
