@tool
class_name RealLookDef
extends Resource
## РЕАЛИСТИЧНЫЙ ВИД надмира: деревья, камни, растения и постройки не из кубиков. Файл — config/real_look.tres. Сохранила при запущенной игре — обновится сама.
## Та же галочка — в окне «Настройки». Сняла — всё снова из кубиков, как было. Герой, мобы и предметы не меняются.
## Породы остаются твои (config/trees): высота, ствол, ветви, шапки, цвета берутся из них.

@export var real := true                                    ## главная галочка: реалистичный вид вместо кубиков

@export_group("Деревья")
@export var trees := true                                   ## деревья (галочка выше должна стоять)
@export_range(0.3, 3.0, 0.05) var leaf_amount := 1.0        ## густота листвы (больше — тяжелее видеокарте)
@export_range(0.3, 4.0, 0.05) var leaf_size := 1.2          ## размер веточки с листьями, м
@export_range(0.0, 1.0, 0.05) var leaf_size_random := 0.35  ## разброс размера
@export_range(0.0, 1.0, 0.05) var leaf_color_random := 0.2  ## разброс яркости веточек
@export_range(0.0, 1.0, 0.05) var leaf_inner_dark := 0.6   ## темнее в глубине кроны
@export_range(0.0, 1.0, 0.05) var leaf_soft := 0.7          ## мягкий свет: крона освещена как облако (0 — каждый лист сам по себе)
@export_range(0.0, 1.0, 0.05) var leaf_glow := 0.25         ## листья просвечивают на солнце
@export_range(0.05, 0.95, 0.05) var leaf_cut := 0.4         ## где обрезать край листа (больше — листья тоньше)
@export var leaf_tint := Color(0.86, 0.87, 0.82)                     ## общий оттенок листвы
@export var twigs := true                                   ## тонкие веточки внутри шапок
@export_range(0.2, 2.0, 0.05) var trunk_width := 0.8        ## толщина стволов и ветвей × породы
@export_range(0.0, 1.0, 0.05) var trunk_bumps := 0.35       ## неровность ствола
@export_range(4, 24) var trunk_sides := 12                  ## граней по кругу у ствола

@export_group("Деревья: ветер")
@export_range(0.0, 2.0, 0.05) var wind := 0.5               ## как сильно качаются кроны
@export_range(0.0, 2.0, 0.05) var flutter := 0.5            ## как сильно дрожат листья
@export_range(0.1, 4.0, 0.05) var wind_speed := 1.0         ## скорость

@export_group("Деревья: картинки")
@export var pixel_textures := false                         ## чёткие пиксели у картинок (для пиксель-арта)
## PNG с прозрачностью. Серые: цвет даёт порода (leaf, leaf2). Цветные — подними leaf_own_color
@export var leaves_tex: Texture2D                           ## веточка с листьями
@export var small_leaves_tex: Texture2D                     ## с мелкими листьями (берёза)
@export var needles_tex: Texture2D                          ## еловая лапа, основанием вниз
@export var blossom_tex: Texture2D                          ## цветы (сакура)
@export var strand_tex: Texture2D                           ## свисающая прядь ивы, верхом к ветке
@export_range(0.0, 1.0, 0.05) var leaf_own_color := 0.0     ## 0 — цвет породы, 1 — цвет самой картинки
@export var bark_tex: Texture2D                             ## кора, бесшовная
@export var bark_normal: Texture2D                          ## её рельеф
@export var birch_tex: Texture2D                            ## кора с метками (порода с bark_marks)
@export var birch_normal: Texture2D
@export_range(0.2, 8.0, 0.1) var bark_size := 1.6           ## метров на картинку
@export_range(0.1, 10.0, 0.05) var bark_stretch := 1.0      ## вытянуть картинку в высоту: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var bark_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов
@export var bark_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и вверх, в долях её размера: 0.5 — на половину
@export_range(0.0, 1.0, 0.05) var bark_own_color := 0.0     ## 0 — цвет породы (bark), 1 — цвет самой картинки
@export_range(0.0, 3.0, 0.05) var bark_relief := 1.0        ## сила рельефа

@export_group("Деревья: издалека")
## Дальше tree_lod_m (world.tres → «Вид и даль» → «Деревья») листвы меньше, но веточки крупнее
@export_range(0.05, 1.0, 0.05) var far_leaves := 0.22       ## доля веточек у дальних деревьев

@export_group("Растения")
@export var plants := true                                  ## цветы, кусты, грибы и руда, которые собирают на E (вид — в config/materials)
@export_range(0.0, 3.0, 0.05) var plant_over_grass := 1.25  ## цветы и грибы не ниже травы × это, чтобы не терялись (0 — ровно plant_size)

@export_group("Дома и постройки")
@export var buildings := true                               ## дома, мельница, башни, руины, лагеря, летающие острова (размеры и столкновения прежние)
@export var windows := true                                 ## окна со ставнями у домов и мельницы (у домов из кубиков окон нет)
@export_range(0.0, 0.1, 0.005) var build_bevel := 0.025     ## скос рёбер у балок и мебели, м
## Картинки бесшовные. Серые: цвет даёт сама постройка. Цветные — подними build_own_color
@export var planks_tex: Texture2D                           ## доски, волокна вдоль картинки
@export var planks_normal: Texture2D                        ## их рельеф
@export_range(0.2, 8.0, 0.1) var planks_size := 1.6         ## метров на картинку
@export_range(0.1, 10.0, 0.05) var planks_stretch := 1.0      ## вытянуть картинку в высоту: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var planks_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов
@export var planks_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и вверх, в долях её размера: 0.5 — на половину
@export var masonry_tex: Texture2D                          ## каменная кладка
@export var masonry_normal: Texture2D
@export_range(0.2, 8.0, 0.1) var masonry_size := 1.8
@export_range(0.1, 10.0, 0.05) var masonry_stretch := 1.0      ## вытянуть картинку в высоту: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var masonry_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов
@export var masonry_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и вверх, в долях её размера: 0.5 — на половину
@export var plaster_tex: Texture2D                          ## штукатурка стен
@export var plaster_normal: Texture2D
@export_range(0.2, 8.0, 0.1) var plaster_size := 2.5
@export_range(0.1, 10.0, 0.05) var plaster_stretch := 1.0      ## вытянуть картинку в высоту: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var plaster_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов
@export var plaster_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и вверх, в долях её размера: 0.5 — на половину
@export var tiles_tex: Texture2D                            ## черепица, верхом к коньку
@export var tiles_normal: Texture2D
@export_range(0.2, 8.0, 0.1) var tiles_size := 1.8
@export_range(0.1, 10.0, 0.05) var tiles_stretch := 1.0      ## вытянуть картинку в высоту: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var tiles_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов
@export var tiles_shift := Vector2.ZERO                  ## сдвинуть картинку вправо и вверх, в долях её размера: 0.5 — на половину
@export_range(0.0, 1.0, 0.05) var build_own_color := 0.0    ## 0 — цвет постройки, 1 — цвет самой картинки
@export_range(0.0, 3.0, 0.05) var build_relief := 1.0       ## сила рельефа

## метров на картинку у материала построек
func build_size(kind: String) -> float:
	return {"wood": planks_size, "stone": masonry_size, "plaster": plaster_size, "tiles": tiles_size, "rock": rock_size}.get(kind, 1.0)

@export_group("Камни")
@export var rocks := true                                   ## камни и валуны (породы — config/rocks)
@export_range(8, 48) var rock_detail := 18                  ## подробность формы: сколько точек на ширину камня (больше — дольше сборка мира)
@export_range(0.0, 1.0, 0.05) var rock_smooth := 0.5        ## сглаженность: 0 — острые сколы, 1 — окатанный валун
@export_range(0.0, 1.0, 0.05) var rock_rough := 0.4         ## неровности поверхности
@export var rock_tex: Texture2D                             ## камень, бесшовный
@export var rock_normal: Texture2D                          ## его рельеф
@export_range(0.2, 12.0, 0.1) var rock_size := 2.4          ## метров на картинку
@export_range(0.1, 10.0, 0.05) var rock_stretch := 1.0      ## вытянуть картинку в высоту: 2 — вдвое выше, 0.5 — вдвое ниже
@export_range(-180.0, 180.0, 1.0) var rock_turn := 0.0        ## повернуть картинку по часовой стрелке, градусов
@export_range(0.0, 1.0, 0.05) var rock_own_color := 0.0     ## 0 — цвет породы камня, 1 — цвет самой картинки
@export_range(0.0, 3.0, 0.05) var rock_relief := 1.0        ## сила рельефа
@export_range(0.0, 1.0, 0.05) var rock_dark := 0.45         ## темнее у земли
@export var moss_tex: Texture2D                             ## мох на верхних гранях (сколько его — moss в породе)
@export_range(0.1, 6.0, 0.1) var moss_size := 1.2           ## метров на картинку
