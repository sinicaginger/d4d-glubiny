@tool
class_name RockDef
extends Resource
## ПОРОДА КАМНЯ (как TreeDef у деревьев). Файлы — в res://config/rocks/. Чтобы камни появились в мире,
## перетащи файл в биом → «Камни» → rocks и поставь rock_chance. Смотреть и крутить — scenes/rock_preview.tscn.

@export var title := "Валун"
## оба вида — из кубиков. «Бугристый» — круглый с шумом (группа «Форма»); «Гранёный» — кубики сложены в многогранник
## со скосами-сколами (группа «Гранёный»). Чем мельче кубик (voxel_mul), тем чётче видны грани
@export_enum("Бугристый", "Гранёный") var style := 0
@export var size := Vector2(1.6, 2.6)                 ## ширина камня, м (от–до, каждый камень случайно)
@export var height_ratio := Vector2(0.5, 0.8)         ## высота к ширине (0.3 — плита, 1.5 — столб)
@export_range(0.0, 1.0, 0.01) var stretch := 0.25     ## вытянутость в одну сторону
@export_range(0.0, 0.5, 0.01) var sink := 0.15        ## насколько врыт в землю (доля высоты)
## корень: на сколько камень продолжается под землёй (× высоты над землёй), чтобы на склоне нижний край не висел.
## Где склон круче, камень ещё и садится глубже. 0 — корня нет, камень только садится
@export_range(0.0, 2.0, 0.05) var root := 0.7
@export_range(0.0, 45.0, 1.0) var lean := 0.0         ## наклон, градусы
@export_range(0, 12) var space := 1                   ## сколько клеток вокруг держать свободными
@export var collision := true                         ## об камень можно стукнуться и залезть на него

@export_group("Форма")
@export_range(0.0, 1.0, 0.01) var roughness := 0.35   ## бугристость (шум по поверхности; только «Бугристый»)
@export_range(0.1, 3.0, 0.05) var noise_scale := 0.8  ## мелкие (больше) или крупные (меньше) бугры
@export_range(0.0, 0.9, 0.01) var flat_top := 0.2     ## срезать верх (0 — круглый, 0.6 — столовая гора)
@export_range(0.0, 1.0, 0.01) var flat_bottom := 0.0  ## плоское дно над землёй (для плит и обломков)
@export var pieces := Vector2i(1, 1)                  ## сколько камней в груде
@export_range(0.0, 2.0, 0.05) var piece_spread := 0.7 ## как далеко разбросаны камни груды (× ширины)
@export_range(0.2, 1.0, 0.05) var piece_shrink := 0.6 ## остальные камни груды меньше главного во столько раз

@export_group("Гранёный (стиль «Гранёный»)")
@export_range(3, 16) var facet_sides := 7               ## граней по кругу (меньше — угловатее)
@export_range(2, 10) var facet_rings := 4               ## поясов сверху вниз
@export_range(0.0, 0.5, 0.01) var facet_jitter := 0.16 ## неровность: вершины сдвигаются случайно
@export_range(0, 12) var cuts := 4                      ## скосы: камень срезан плоскостями под разными углами (сколы)
@export_range(0.0, 0.8, 0.01) var cut_depth := 0.3      ## насколько глубоко срезают скосы

@export_group("Шпили и слои")
@export var spikes := Vector2i(0, 0)                  ## острые шпили сверху (скалы, кристаллы)
@export_range(0.2, 4.0, 0.05) var spike_height := 1.0 ## высота шпиля (× ширины камня)
@export_range(0.05, 0.6, 0.01) var spike_width := 0.2 ## толщина шпиля у основания (× ширины)
@export_range(0.0, 2.0, 0.05) var layers := 0.0       ## слои породы: высота слоя, м (0 — без слоёв)
@export_range(0.0, 1.0, 0.01) var layer_wobble := 0.3 ## слои волнистые
@export_range(0.0, 1.0, 0.01) var layer_step := 0.0   ## слои ступеньками: каждый слой чуть сдвинут внутрь

@export_group("Мох и пятна")
@export_range(0.0, 1.0, 0.01) var moss := 0.4         ## мох на верхних гранях (доля)
@export_range(1, 4) var moss_depth := 1               ## толщина мха, кубиков
@export_range(0.0, 1.0, 0.01) var spots := 0.12       ## пятна второго цвета
@export_range(0.0, 1.0, 0.01) var shade := 0.15       ## разброс яркости кубиков

@export_group("Цвета")
## цвета из биома (камень — cliff_color, мох — grass_color) вместо цветов ниже
@export var biome_colors := false
@export var stone := Color(0.52, 0.5, 0.47)
@export var stone2 := Color(0.42, 0.4, 0.38)          ## слои и пятна
@export var moss_color := Color(0.33, 0.5, 0.2)
## размер кубика: × размера кубика деревьев (1 — как деревья, 0.5 — мельче)
@export_range(0.25, 2.0, 0.25) var voxel_mul := 1.0

@export_group("Реалистичный вид")
## Как камень выглядит при галочке real в config/real_look.tres. Форма и цвета — те же, что заданы выше
@export var real_tex: Texture2D                       ## своя картинка камня; пусто — из real_look.tres
## своя готовая модель (.glb или сцена) вместо собранного камня: низ — в нуле, шириной станет как камень
@export var real_model: PackedScene
