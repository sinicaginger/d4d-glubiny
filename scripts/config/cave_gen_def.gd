@tool
class_name CaveGenDef
extends Resource
## ГЕНЕРАТОР ПЕЩЕР НА ШУМАХ. Открой res://config/cave_gen.tres.
## Каждый шум — FastNoiseLite: в инспекторе у него есть картинка-превью, тип (Perlin, Simplex, Cellular, Value),
## частота (frequency, в 1/метр: 0.05 — пятна около 20 м), октавы фрактала (fractal_octaves — сколько мелких
## деталей), seed. Seed этажа прибавляется к seed шума, так что каждый этаж разный.
##
## Две части:
## 1) «Карта пещер» — стиль этажа «Шумовые пещеры» (game_config → gen_style). Где проход, где камень,
##    какой высоты пол и потолок — всё из шумов ниже (клетка 2 м). Ходить можно ровно по этой карте.
## 2) «Кубики» — воксельный вид (game_config → «Воксельный вид»): неровность стен, слои породы, рельеф пола,
##    потолок и сосульки. Это только вид, на ходьбу не влияет (кроме больших перепадов из части 1).

@export_group("Карта пещер: проходы")
## Залы: клетка открыта, где шум выше chamber_threshold. Больше порог — меньше и реже залы.
@export var chamber_noise: FastNoiseLite
@export_range(-1.0, 1.0, 0.01) var chamber_threshold := 0.12
## Ходы-«спагетти», как в Minecraft: клетка открыта, где |шум| меньше tunnel_width (тонкая извилистая линия).
@export var tunnel_noise: FastNoiseLite
@export_range(0.0, 0.5, 0.005) var tunnel_width := 0.07
## Колонны: в залах, где шум выше порога, остаётся камень
@export var pillar_noise: FastNoiseLite
@export_range(0.0, 1.0, 0.01) var pillar_threshold := 0.62

@export_group("Карта пещер: высоты")
## Пол: шум (−1…1) × height_range метров вниз от старта. Ступени по 0.5 м; перепад больше метра — стремянка или лиана.
@export var height_noise: FastNoiseLite
@export_range(0.0, 30.0, 0.5) var height_range := 10.0
## самый крутой склон: метров перепада на клетку 2 м (0.5 — герой идёт пешком, круче — стремянки)
@export_range(0.25, 2.0, 0.25) var max_slope := 0.5
## Ущелья: где |шум| меньше ravine_width, пол проваливается на ravine_depth метров — длинные глубокие трещины внутри залов.
@export var ravine_noise: FastNoiseLite
@export_range(0.0, 0.3, 0.005) var ravine_width := 0.035
@export_range(0.0, 20.0, 0.5) var ravine_depth := 7.0
## ущелья только в залах, где chamber_noise выше порога ещё на столько: больше — ущелья короче и реже
@export_range(0.0, 0.5, 0.01) var ravine_inset := 0.08
## Высота потолка над полом: от ceiling_min до ceiling_max по шуму. Над ущельями и низинами потолок общий с краем.
@export var ceiling_noise: FastNoiseLite
@export_range(2.6, 20.0, 0.1) var ceiling_min := 3.4
@export_range(2.6, 30.0, 0.1) var ceiling_max := 9.0
## Озёра: доля самых низких клеток под жидкостью биома (0 — без озёр)
@export_range(0.0, 0.5, 0.01) var lake_share := 0.08
## Мелкие закутки (меньше стольких клеток) засыпаются, крупные соединяются ходами с основной пещерой
@export_range(4, 200) var min_pocket := 24

@export_group("Кубики: стены")
## Неровность края: где шум выше — стена отступает, ниже — выступает
@export var edge_noise: FastNoiseLite
@export_range(0.0, 0.34, 0.01) var wall_in := 0.3     ## на сколько метров стена может выступить в проход (меньше радиуса героя 0.36)
@export_range(0.0, 2.0, 0.05) var wall_out := 0.8     ## на сколько метров стена может уйти вглубь камня
## Слои породы: по высоте порог меняется полосами (1D-шум по высоте), slope_noise наклоняет слои
@export var strata_noise: FastNoiseLite
@export var strata_tilt_noise: FastNoiseLite
@export_range(0.0, 1.0, 0.05) var strata_weight := 0.45   ## доля слоёв в неровности стены
@export_range(0.0, 10.0, 0.5) var strata_tilt := 4.0      ## на сколько метров слои уходят вверх-вниз

@export_group("Кубики: пол и потолок")
## Рельеф пола: кочки и ямки по шуму, в кубиках (1 — ±1 кубик). Ходишь по ровному полу клетки, рельеф — вид.
@export var floor_noise: FastNoiseLite
@export_range(0, 3) var floor_relief := 1
## У стен пол поднимается осыпью на столько метров
@export_range(0.0, 1.5, 0.05) var floor_scree := 0.4
@export var ceiling_relief_noise: FastNoiseLite
@export_range(0.0, 3.0, 0.05) var ceiling_relief := 0.9    ## на сколько метров потолок опускается по шуму
## Сосульки: шум Cellular, сосулька там, где значение ниже порога (центры ячеек)
@export var stalactite_noise: FastNoiseLite
@export_range(0.0, 1.0, 0.01) var stalactite_threshold := 0.22
@export_range(0.0, 4.0, 0.05) var stalactite_length := 1.2   ## длина самой длинной сосульки, м

func _init() -> void:
	# значения по умолчанию, если поле пустое (в cave_gen.tres они уже лежат и правятся там)
	if chamber_noise == null:
		chamber_noise = _mk(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.045, 3)
	if tunnel_noise == null:
		tunnel_noise = _mk(FastNoiseLite.TYPE_PERLIN, 0.035, 2)
	if pillar_noise == null:
		pillar_noise = _mk(FastNoiseLite.TYPE_CELLULAR, 0.12, 1)
	if height_noise == null:
		height_noise = _mk(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.022, 2)
	if ravine_noise == null:
		ravine_noise = _mk(FastNoiseLite.TYPE_PERLIN, 0.018, 1)
	if ceiling_noise == null:
		ceiling_noise = _mk(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.06, 2)
	if edge_noise == null:
		edge_noise = _mk(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.65, 2)
	if strata_noise == null:
		strata_noise = _mk(FastNoiseLite.TYPE_PERLIN, 1.4, 2)
	if strata_tilt_noise == null:
		strata_tilt_noise = _mk(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.08, 1)
	if floor_noise == null:
		floor_noise = _mk(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.4, 2)
	if ceiling_relief_noise == null:
		ceiling_relief_noise = _mk(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.3, 2)
	if stalactite_noise == null:
		stalactite_noise = _mk(FastNoiseLite.TYPE_CELLULAR, 1.1, 1)

func _mk(t: int, f: float, oct: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = t
	n.frequency = f
	n.fractal_octaves = oct
	return n
