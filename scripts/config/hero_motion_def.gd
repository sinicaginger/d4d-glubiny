@tool
class_name HeroMotionDef
extends Resource
## ЗАПИСАННЫЕ ДВИЖЕНИЯ ГЕРОЯ. Файл — config/hero_motion.tres. Снята галочка on — процедурная анимация, как раньше.
## Работает у героя из файла (P → «Мир» → «Герой» → «Герой из файла VRoid»). Урон, темп и дальность ударов не меняет.
## Свои клипы из config/hero_anim.tres (my_walk, my_idle и другие) главнее: включены они — играют они.

const PATH := "res://config/hero_motion.tres"
const LIB := "res://animations/hero_motion.res"

@export var on := true                                      ## записанные движения вместо процедурных
@export var any_figure := false                             ## и у обычной фигуры героя, не только у героя из файла
@export_range(0.0, 2.0, 0.05) var lean := 1.0               ## наклон при разгоне, торможении и повороте
@export_range(0.0, 2.0, 0.05) var land := 1.0               ## насколько пружинит коленями, приземляясь
@export_range(0.0, 1.0, 0.05) var lock := 1.0               ## ступни стоят на месте, не скользят
@export_range(0.1, 0.5, 0.01) var step_time := 0.24         ## остановился — сколько длится шаг, которым подставляет ногу, с
@export_group("Стойка тёмных")
@export var dark_stance := true                             ## герой тёмной расы («Свой герой» → «Раса») стоит закрыто: голова опущена, руки у тела, вес на одной ноге. Руки заняты или бой — стоит как все
@export_range(0.0, 10.0, 0.1) var dark_wait := 1.2          ## сколько постоит, прежде чем встать в эту стойку, с
@export_enum("По очереди — скрещены и на поясе", "Руки скрещены", "Рука на поясе", "Держит себя за локоть", "Руки за спиной", "Рука у подбородка", "Руки опущены") var dark_pose := 0      ## стойка тёмных: первые две по очереди или всегда одна
@export_range(-0.5, 0.5, 0.02) var dark_elbow := 0.0        ## локти: в стороны (+) или к телу (−)
@export_range(-0.5, 0.5, 0.02) var dark_arm_y := 0.0        ## кисти: выше (+) или ниже (−)
@export_range(-0.5, 0.5, 0.02) var dark_arm_z := 0.0        ## руки: от тела вперёд (+) или назад (−)
@export_range(0.4, 2.0, 0.05) var dark_wide := 1.0          ## ноги: шире или уже
@export_range(0.0, 2.5, 0.05) var dark_step := 1.0          ## насколько одна нога впереди другой (0 — рядом)
@export_range(0.0, 2.5, 0.05) var dark_toes := 1.0          ## носки наружу (0 — прямо)
@export_range(0.0, 2.0, 0.05) var dark_lean := 1.0          ## вес на одной ноге, изгиб таза (0 — стоит ровно)
@export_range(-15.0, 15.0, 1.0) var dark_head := 0.0        ## голова: ниже (+) или выше (−), °
@export_range(-30.0, 30.0, 1.0) var dark_turn := 0.0        ## поворот плеч, °
@export_group("Стойка светлых")
@export_enum("Обычная", "По очереди — скрещены и на поясе", "Руки скрещены", "Рука на поясе", "Держит себя за локоть", "Руки за спиной", "Рука у подбородка", "Руки опущены") var light_pose := 0      ## поза, когда стоит без дела. У обычной ползунки ниже не действуют. Руки заняты или бой — стоит как обычно
@export_range(0.0, 10.0, 0.1) var light_wait := 1.2          ## сколько постоит, прежде чем встать в эту позу, с
@export_range(-0.5, 0.5, 0.02) var light_elbow := 0.0        ## локти: в стороны (+) или к телу (−)
@export_range(-0.5, 0.5, 0.02) var light_arm_y := 0.0        ## кисти: выше (+) или ниже (−)
@export_range(-0.5, 0.5, 0.02) var light_arm_z := 0.0        ## руки: от тела вперёд (+) или назад (−)
@export_range(0.4, 2.0, 0.05) var light_wide := 1.0          ## ноги: шире или уже
@export_range(0.0, 2.5, 0.05) var light_step := 1.0          ## насколько одна нога впереди другой (0 — рядом)
@export_range(0.0, 2.5, 0.05) var light_toes := 1.0          ## носки наружу (0 — прямо)
@export_range(0.0, 2.0, 0.05) var light_lean := 1.0          ## вес на одной ноге, изгиб таза (0 — стоит ровно)
@export_range(-15.0, 15.0, 1.0) var light_head := 0.0        ## голова: ниже (+) или выше (−), °
@export_range(-30.0, 30.0, 1.0) var light_turn := 0.0        ## поворот плеч, °
@export_group("Удары мечом")
## удар: клип, с какой секунды замах, когда попадает, где кончается, как быстро доигрывает после попадания, сторона (1 справа налево, −1 обратно)
@export var cuts := {
	"a": ["cut_a", 0.12, 0.235, 1.35, 1.0, 1.0],
	"b": ["cut_b", 0.14, 0.255, 1.4, 1.0, -1.0],
	"c": ["cut_c", 0.47, 0.64, 1.9, 1.0, 1.0],
	"down": ["cut_down", 0.24, 0.39, 1.4, 1.0, 1.0],
	"jab": ["cut_jab", 0.11, 0.2, 0.8, 1.0, 1.0],
	"cross": ["cut_cross", 0.12, 0.27, 0.95, 1.0, 1.0],
	"hook": ["cut_hook", 0.08, 0.26, 1.05, 1.0, 1.0],
	"throw": ["cut_throw", 0.18, 0.35, 1.3, 1.0, 1.0]}
@export_range(0.0, 1.0, 0.05) var look := 0.6                ## в ударе голова смотрит вперёд, на врага (0 — как в записи)
@export_range(0.0, 6.0, 0.1) var hold := 1.5                ## сколько держит оружие в руке после удара, прежде чем убрать за спину, с
@export_group("Прыжок")
@export var jump_from := 0.1       ## с какой секунды клипа толчок
@export var jump_top := 0.8        ## и где верх прыжка
@export var land_from := 0.03       ## с какой секунды приземление
@export_group("Кувырок")
@export var roll := true                                     ## уворот — кувырок в сторону рывка, а без направления — отскок назад (без галочки — быстрый бег, как раньше). Скорость и неуязвимость не меняются
@export var roll_from := 0.3       ## с какой секунды записи нырок
@export var roll_to := 0.8         ## докуда успевает за время рывка
@export var roll_up := 1.0         ## когда уже на ногах
@export_range(0.5, 4.0, 0.1) var roll_rate := 1.6             ## как быстро встаёт после рывка
@export_group("Ступни")
@export var contact := 0.6         ## ниже скольких высот щиколотки ступня считается стоящей

## какой удар играть: form — вид взмаха (hero_strike.gd: −1 обычный, 0 наискось, 1 укол, 2 сверху, 3 вбок, 4 с оборотом, 5–7 кулаки, 8 бросок), side — чья очередь
func cut(form: int, side: float) -> Dictionary:
	if form == 1:
		return {}
	var own: String = {HeroStrike.JAB: "jab", HeroStrike.CROSS: "cross", HeroStrike.HOOK: "hook", HeroStrike.THROW: "throw"}.get(form, "")
	var c: Array = cuts.get(own if own != "" else "down" if form == 2 else "c" if form in [3, 4] else ("a" if side > 0.0 else "b"), [])
	if c.size() < 6:
		return {}
	return {"clip": c[0], "from": c[1], "hit": c[2], "end": c[3], "rate": c[4], "side": c[5]}

static var _cur: HeroMotionDef = null
static var _lib: MotionLib = null

static func current() -> HeroMotionDef:
	if _cur == null:
		_cur = load(PATH) as HeroMotionDef if ResourceLoader.exists(PATH) else HeroMotionDef.new()
	return _cur

static func library() -> MotionLib:
	if _lib == null and ResourceLoader.exists(LIB):
		_lib = load(LIB) as MotionLib
	return _lib
