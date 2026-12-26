@tool
class_name CastlesDef
extends Resource
## ЗАМКИ И БАШНИ: общие правила. Файл — res://config/castles.tres. Сами замки — res://config/castles/ (CastleDef).

@export var enabled := true                                 ## замки и башни есть в мире

@export_group("Где стоят")
@export_range(0.0, 3.0, 0.1) var many := 1.0                ## во сколько раз больше или меньше замков и башен
@export_range(0.0, 900.0, 10.0) var from_home := 160.0     ## не ближе к деревне и к месту старта, м
@export_range(40.0, 900.0, 10.0) var gap := 170.0           ## между двумя замками не меньше, м
@export var on_map := true                                  ## видны на карте

@export_group("Вид камня")
@export_range(0.0, 3.0, 0.05) var relief := 1.0             ## сила неровностей камня
@export_range(0.0, 0.12, 0.005) var depth := 0.05           ## глубина швов вблизи, м (0 — выключено, чуть легче для видеокарты)
@export_range(0.0, 1.0, 0.05) var moss := 0.45              ## мох на уступах и внизу стен
@export var moss_color := Color(0.22, 0.25, 0.14)           ## его цвет
@export_range(0.0, 1.0, 0.05) var damp := 0.5               ## тёмные потёки от дождей
@export_range(0.0, 1.0, 0.05) var spots := 0.45             ## светлые и тёмные места на больших стенах
@export_range(0.0, 2.0, 0.05) var bright := 1.25            ## светлее или темнее весь камень

@export_group("Издалека и ночью")
@export_range(0.0, 1.0, 0.05) var far_seen := 0.75          ## насколько башни проступают сквозь дальнюю дымку (0 — тонут, как всё остальное)
@export_range(30.0, 300.0, 5.0) var near_m := 80.0          ## ближе этого — подробные стены, дальше — простые, м
@export var window_color := Color(1.0, 0.62, 0.28)          ## свет в окнах
@export_range(0.0, 4.0, 0.1) var window_light := 1.6        ## его сила
