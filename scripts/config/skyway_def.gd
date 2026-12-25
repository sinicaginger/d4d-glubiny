@tool
class_name SkywayDef
extends Resource
## ХАЙВЕЙ НА СТОЛБАХ. Файл — res://config/skyway.tres. Широкая эстакада захватчиков над миром: прямой путь к финалу. Старое шоссе местных внизу
## (world.tres → «Дороги» → «Шоссе») живёт своей жизнью. Любая правка перестраивает мир.
## Скорость и расход бензина на нём — как на шоссе: on_highway в car.tres, moto.tres и fuel.tres.

@export var enabled := true                                 ## есть ли хайвей (выкл — мир как без него)

@export_group("Размер")
@export_range(10.0, 80.0, 1.0) var width := 48.0            ## ширина полотна, м (старое шоссе — 7)
@export_range(8.0, 60.0, 1.0) var height := 20.0            ## высота над землёй, м
@export_range(40.0, 300.0, 5.0) var turn_radius := 110.0    ## поворачивает не круче этого радиуса, м
@export_range(2.0, 15.0, 0.5) var slope := 5.0              ## уклон полотна, не больше, градусов

@export_group("Обрушенные пролёты")
@export_range(0.0, 6.0, 0.1) var breaks := 2.0              ## сколько раз на километр полотно обрывается: съезжаешь по упавшей плите и заезжаешь обратно
@export_range(20.0, 150.0, 5.0) var break_len := 50.0       ## сколько метров между упавшими плитами
@export_range(5.0, 20.0, 0.5) var slab_slope := 11.0        ## наклон плиты, градусов: меньше — длиннее и положе
@export_range(6.0, 80.0, 1.0) var slab_width := 24.0        ## ширина плиты внизу, м

@export_group("Съезды")
@export_range(0.0, 6.0, 0.1) var ramps := 2.0               ## сколько боковых съездов на километр
@export_range(5.0, 20.0, 0.5) var ramp_width := 10.0        ## ширина, м
@export_range(4.0, 18.0, 0.5) var ramp_slope := 9.0         ## наклон, градусов

@export_group("Опоры, ограждение, фонари")
@export_range(16.0, 100.0, 2.0) var pillar_every := 36.0    ## через сколько метров опоры
@export_range(0.8, 8.0, 0.1) var pillar_size := 2.8         ## толщина столба, м
@export_range(0.0, 3.0, 0.1) var rail_height := 1.1         ## бортик по краям, м (0 — без него)
@export_range(0.0, 200.0, 4.0) var lamp_every := 48.0       ## фонари посередине, через сколько метров (0 — нет)
@export var lamp_color := Color(1.0, 0.78, 0.45)
@export_range(0.0, 6.0, 0.1) var lamp_glow := 2.0           ## как ярко светятся

@export_group("Надписи")
@export var signs := true                                   ## зелёные щиты над дорогой
@export var exit_text := "СЪЕЗД\nВниз, к людям"            ## перед съездом
@export var break_text := "ДОРОГИ НЕТ\nСъезд вниз"          ## перед обрывом
@export var edge_text := "КОНЕЦ ДОРОГИ"                     ## у завала на краю мира
@export var title := "Хайвей"                               ## надпись, когда выходишь на него впервые
@export_multiline var text := "Дорога захватчиков. Прямая, как приказ, и ведёт туда, откуда питаются все вышки."

@export_group("Вид")
@export var road_tex: Texture2D                             ## своя текстура полотна: любая бесшовная картинка
@export_range(0.2, 50.0, 0.1) var road_size := 5.0          ## сколько метров занимает одна картинка
@export_range(0.1, 10.0, 0.05) var road_stretch := 1.0      ## вытянуть картинку в высоту: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var road_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов
@export var road_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и на север, в долях её размера: 0.5 — на половину
@export var road_color := Color(0.4, 0.4, 0.42)
@export_range(0.0, 1.0, 0.05) var road_own_color := 0.4     ## 0 — красить в road_color, 1 — цвет самой картинки
@export var concrete_color := Color(0.58, 0.56, 0.53)       ## опоры, бортики, низ
@export_range(2.5, 8.0, 0.1) var lane_width := 3.7          ## ширина полосы, м
@export_range(0.0, 1.0, 0.05) var lines := 0.8              ## разметка: 0 — нет, 1 — свежая
@export var line_color := Color(0.85, 0.83, 0.76)
@export var middle_color := Color(0.88, 0.66, 0.2)          ## двойная линия посередине
@export_range(0.0, 1.0, 0.05) var cracks := 0.45            ## трещины

@export_group("Захватчики на хайвее")
## Хайвей вражеский. Он поделён между захваченными местами: отключила вышку — её кусок свободен (фонари теплеют, заслон раздвинут,
## роботы гаснут). Последний кусок, перед финалом, свободен, когда отключены все. Замков нет: пройти или прорваться можно всегда.
## Нет захваченных мест (world.tres → on_captured) — нет и охраны.
@export var guarded := true                                 ## выкл — пустой хайвей
@export_range(0.0, 1000.0, 10.0) var guard_home := 120.0    ## ближе этого к родной деревне никого нет, м
@export_range(0.0, 6.0, 0.1) var posts := 2.0               ## заслонов на километр (на чужом куске хотя бы один, если есть место)
@export_range(0, 4) var post_watchers := 2                  ## наблюдателей у заслона
@export_range(0, 6) var post_dogs := 2                      ## псов: спят, пока нет тревоги
@export_range(5.0, 14.0, 0.5) var post_gap := 7.0           ## проём между блоками, м
@export_range(0.0, 6.0, 0.1) var patrols := 2.0             ## дозоров на километр
@export_range(1, 4) var patrol_size := 2                    ## роботов в дозоре
@export_range(20.0, 200.0, 5.0) var patrol_walk := 90.0     ## сколько метров дозор проходит туда и обратно
@export_range(0.0, 2.0, 0.1) var anger := 0.5               ## мир отвечает: за каждую отключённую вышку роботов в дозоре больше на столько
@export_range(1.0, 4.0, 0.1) var final_more := 2.0          ## на последнем куске заслонов и дозоров больше во столько раз
@export_range(-10, 30) var guard_level := 3                 ## уровень охраны: на столько выше земли под хайвеем
@export var watcher_enemy := "watcher"                      ## кто ходит дозором (id из config/enemies)
@export var dog_enemy := "iron_dog"                         ## кого спускают по тревоге
@export_range(3.0, 40.0, 0.5) var see_far := 16.0           ## как далеко видит луч, м
@export_range(10.0, 160.0, 1.0) var see_angle := 60.0       ## ширина луча, градусы
@export_range(0.1, 6.0, 0.1) var see_time := 0.9            ## сколько секунд в луче до тревоги
@export_range(3.0, 120.0, 1.0) var alarm_time := 12.0       ## тревога стихает, если тебя не видят столько секунд
@export var enemy_light := Color(1.0, 0.2, 0.13)            ## фонари и огни на чужом куске (на свободном — lamp_color)
@export var post_text := "СТОЙ\nДосмотр"                    ## щит над заслоном
@export var post_free_text := "ПУТЬ СВОБОДЕН"               ## он же, когда вышка отключена
@export_multiline var text_enemy := "Красные фонари. Этот кусок дороги держит вышка: {place}."
@export_multiline var text_final := "Последний кусок дороги. Его питают все вышки сразу."
@export_multiline var text_free := "Фонари на хайвее потеплели. Ещё один кусок дороги свободен."
@export_multiline var text_anger := "На остальных кусках дозоров прибавилось."
