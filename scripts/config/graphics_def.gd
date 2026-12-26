@tool
class_name GraphicsDef
extends Resource
## Раздел «Графика» окна «Настройки» (config/graphics.tres): что именно делает каждая ступень и какие есть готовые наборы.
## «Полные» ступени сюда не входят: это всегда game_config.tres и world.tres как есть.

@export var presets: Array[GraphicsPresetDef] = []

@export_group("Тени: «Лёгкие»")
@export_range(10.0, 200.0, 5.0) var light_shadow_distance := 60.0   ## дальше этого теней от солнца нет, м
@export_enum("1024:1024", "2048:2048", "4096:4096") var light_shadow_size := 2048   ## размер карты теней (меньше — мягче и легче)

@export_group("Подробность вдали")
## Куски земли 16×16 м: x, y, z — то же, что lod_near, lod_mid, lod_far в world.tres (меньше — ближе начинаются крупные кубики)
@export var middle_ground := Vector3i(1, 2, 4)
@export_range(0, 40) var middle_far := 8   ## дальше стольких кусков кубики ещё вдвое крупнее, чем самые крупные обычно (там уже дымка); 0 — нет
@export_range(5.0, 400.0, 5.0) var middle_trees := 40.0   ## дальше этого деревья огрублены, м (как tree_lod_m)
@export var low_ground := Vector3i(0, 1, 3)
@export_range(0, 40) var low_far := 5
@export_range(5.0, 400.0, 5.0) var low_trees := 25.0

@export_group("Облака: «Меньше»")
@export_range(0.1, 0.9, 0.05) var clouds_less := 0.5      ## какая доля облаков остаётся

## Работает только с галочкой в «Настройках» и только когда не успевает видеокарта. Уступает по порядку, сверху вниз
@export_group("«Держать плавность»")
@export_range(1.0, 2.5, 0.05) var steady_grass := 1.5     ## 1) во сколько раз быстрее редеет трава вдали (оставшиеся травинки шире, рядом с героем всё как было). 1 — траву не трогать
@export_range(0.5, 1.0, 0.05) var steady_min := 0.75      ## 2) до какой доли чёткости можно опуститься. 1 — чёткость не трогать
@export var steady_smart := true                          ## пока чёткость снижена, увеличивать картинку умным фильтром (на Mac — MetalFX): она почти не мягче
@export_range(0.3, 1.0, 0.05) var steady_shadows := 0.6   ## 3) до какой доли обычного расстояния подтянуть тени от солнца. 1 — тени не трогать
