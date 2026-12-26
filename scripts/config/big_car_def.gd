@tool
class_name BigCarDef
extends CarDef
## МАШИНА С БОЛЬШИМИ КОЛЁСАМИ. Файл — res://config/car_big.tres, правится и при запущенной игре: видно через секунду.
## Какая машина ездит, эта или прежний внедорожник, решает галочка в config/transport.tres → «Какая машина».
## Едет по той же физике, что внедорожник, но держится склона и сама не опрокидывается.
## Стрелка ↺ возвращает то, что стояло в самом начале.

@export_group("Надписи")
@export var door_text := "7½"                               ## НАЗВАНИЕ НА ДВЕРЯХ: любое слово или номер (пусто — без надписи)
@export var tail_text := "SOMEWHERE"                        ## НАДПИСЬ СЗАДИ: любое слово (пусто — без надписи)

@export_group("Размер")
## Сами колёса — в группе «Колёса и сцепление» (радиус и ширина): кузов поднимется вслед за ними
@export_range(0.0, 0.8, 0.02) var lift := 0.12              ## на сколько рама выше середины колеса, м: больше — выше сидишь и свободнее днище
@export_range(1.5, 2.6, 0.05) var track_width := 1.8        ## между серединами левого и правого колеса, м: шире — устойчивее
@export_range(2.2, 3.4, 0.05) var wheel_base := 2.5         ## между передними и задними колёсами, м: длиннее — спокойнее, короче — вёртче

@export_group("Горы")
@export_range(0.0, 1.0, 0.05) var hug := 0.7                ## НЕ ОПРОКИДЫВАЕТСЯ: 0 — как получится, 1 — всегда ложится вдоль склона, и в прыжке тоже
@export_range(0.0, 2.0, 0.05) var stick := 0.5              ## ПРИЖИМ к земле: 0 — подлетает на каждом бугре, 2 — будто приклеена
@export var self_lift := true                               ## если всё же легла, газ ставит её обратно на колёса (иначе — только клавиша F)

@export_group("Характер")
@export var patch_color := Color(0.80, 0.36, 0.13)          ## чужая дверь и заплатки
@export var accent_color := Color(0.93, 0.30, 0.50)         ## диски, флаг, полосы
@export var bone_color := Color(0.90, 0.85, 0.70)           ## зубы, череп на капоте, надписи
@export_range(0.0, 1.0, 0.05) var wear := 0.5               ## ОБЛЕЗЛОСТЬ краски: 0 — новая, 1 — почти вся в ржавчине
@export_range(0.0, 0.04, 0.001) var ink := 0.012            ## ЧЁРНАЯ ОБВОДКА, как в комиксе, толщина в м (0 — без неё)
@export var teeth := true                                   ## зубастый бампер
@export var eyelids := true                                 ## сонные веки на фарах
@export var horns := true                                   ## рупоры на дуге
@export var flag := true                                    ## антенна с флажком

const FIRST_GROUP := "Надписи"   # в пульте эти поля стоят первыми

# чем она отличается от внедорожника: сюда возвращает стрелка ↺
const STOCK := {
	"power": 2.4,
	"engine_brake": 0.7,
	"climb": 1.5,
	"speed_max": 90.0,
	"stable": 0.9,
	"obey": 0.9,
	"tank_range": 800.0,
	"torque": 260.0,
	"rpm_max": 5200.0,
	"rpm_idle": 700.0,
	"gear_final": 6.2,
	"shift_time": 0.12,
	"speed_back": 30.0,
	"diff_lock": 1.0,
	"wheel_radius": 0.68,
	"wheel_width": 0.46,
	"tire_soft": 0.3,
	"on_rock": 1.15,
	"on_sand": 0.95,
	"on_snow": 0.75,
	"in_rain": 0.9,
	"mass": 1300.0,
	"mass_height": 0.6,
	"spring": 1.35,
	"damper": 0.5,
	"travel": 0.3,
	"anti_roll": 0.3,
	"steer_angle": 32.0,
	"steer_fast": 8.0,
	"steer_speed": 4.5,
	"brake": 7000.0,
	"hand_brake": 6000.0,
	"ram_damage": 2.0,
	"ford": 1.2,
	"paint": Color(0.36, 0.62, 0.55, 1),
	"cube": 0.05,
	"trim_color": Color(0.07, 0.07, 0.075, 1),
	"rim_color": Color(0.6, 0.58, 0.54, 1),
	"seat_color": Color(0.36, 0.2, 0.16, 1),
	"roof": false,
	"hero_scale": 1.0,
	"hero_down": 0.0,
	"cam_back": 3.0,
	"cam_up": 1.2,
	"cam_follow": 4.0,
	"volume": -8.0,
	"wear": 0.35,
}

func _property_can_revert(p: StringName) -> bool:
	return STOCK.has(String(p))

func _property_get_revert(p: StringName) -> Variant:
	return STOCK.get(String(p))

# чего у этой машины нет — в инспекторе не показываем
func _validate_property(p: Dictionary) -> void:
	if String(p["name"]) in ["enabled", "roof", "roof_color"]:
		p["usage"] = PROPERTY_USAGE_STORAGE
