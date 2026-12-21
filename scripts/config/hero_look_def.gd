@tool
class_name HeroLookDef
extends Resource
## ВНЕШНОСТЬ ГЕРОЯ ИЗ КУБИКОВ для модели со скелетом (models/hero_rig.tscn).
## Файл — config/hero_look.tres; он указан в game_config → «Камера» → hero_look. Смотреть — scenes/hero_preview.tscn.
## Части тела строятся кубиками на костях скелета, поэтому шагают и машут так же, как раньше.

@export var enabled := true                               ## выкл — фигура из ящиков, как нарисована в hero_rig.tscn
## «Кубики» — из вокселей (размер voxel); «Грани» — гранёная фигура (low-poly): у головы, рук и тела столько сторон,
## сколько задано в группе «Грани» (4 — коробка, 8 — гранёное, 12+ — почти круглое), плоские грани без скруглений
@export_enum("Кубики", "Грани") var style := 1
@export_range(0.02, 0.2, 0.005) var voxel := 0.05         ## размер кубика, м (меньше — подробнее)
@export_range(0.0, 1.0, 0.05) var round_corners := 0.5    ## скруглить углы частей (0 — ровные коробки)
@export_range(0.0, 0.3, 0.01) var shade := 0.08           ## разброс яркости кубиков

@export_group("Грани (стиль «Грани»)")
@export_range(3, 24) var head_sides := 8                   ## граней головы по кругу
@export_range(2, 16) var head_rings := 5                   ## поясов головы сверху вниз (2 — ромб, 4–6 — гранёный шар)
@export_range(3, 16) var body_sides := 6                   ## граней туловища и таза
@export_range(3, 16) var limb_sides := 6                   ## граней рук, ног, кистей

@export_group("Пропорции")
@export var head_size := Vector3(0.34, 0.34, 0.32)        ## голова: ширина, высота, глубина, м
@export_range(0.2, 0.6, 0.01) var torso_width := 0.4      ## плечи / грудь, м
@export_range(0.1, 0.4, 0.01) var torso_depth := 0.22     ## толщина туловища, м
@export_range(0.15, 0.5, 0.01) var hips_width := 0.33     ## таз, м
@export_range(0.05, 0.2, 0.005) var arm_thick := 0.11     ## толщина рук, м
@export_range(0.06, 0.25, 0.005) var leg_thick := 0.14    ## толщина ног, м
@export_range(0.05, 0.2, 0.005) var hand_size := 0.1
@export var foot_size := Vector3(0.15, 0.09, 0.26)        ## ступня: ширина, высота, длина

@export_group("Лицо")
@export_range(0.0, 0.2, 0.005) var eye_gap := 0.08        ## расстояние глаз от середины
@export_range(0.0, 1.0, 0.01) var eye_height := 0.5       ## высота глаз на лице (0 — низ, 1 — верх)
@export_range(1, 4) var eye_w := 1                        ## ширина глаза, кубиков
@export_range(1, 4) var eye_h := 2                        ## высота глаза, кубиков
@export var eye_white := false                            ## белок рядом со зрачком
@export var mouth := false                                ## рот (одна чёрточка)
@export var blush := false                                ## румянец на щеках

@export_group("Причёска")
@export_enum("Нет", "Короткие", "Каре", "Длинные", "Хвост", "Пучок", "Две косички") var hair_style := 1
@export var bangs := true                                 ## чёлка
@export_range(0.0, 0.8, 0.01) var hair_length := 0.3      ## длина волос ниже головы (длинные, хвост, косички), м
@export_range(1, 4) var hair_thick := 1                   ## толщина волос, кубиков

@export_group("Одежда")
@export_enum("Короткие", "Длинные", "Без рукавов") var sleeves := 1
@export var gloves := false
@export var belt := true
@export var skirt := false                                ## юбка поверх штанов
@export_range(0.05, 0.6, 0.01) var skirt_length := 0.3
@export_range(0.0, 0.5, 0.01) var boot_height := 0.18     ## высота сапог, м (0 — ботинки)
@export var collar := false                               ## воротник
@export var cape := false                                 ## плащ на спине
@export_range(0.2, 1.2, 0.01) var cape_length := 0.8

@export_group("Цвета")
@export var skin := Color(0.95, 0.78, 0.62)
@export var hair := Color(0.36, 0.22, 0.14)
@export var eyes := Color(0.08, 0.06, 0.08)
@export var shirt := Color(0.24, 0.36, 0.62)
@export var trim := Color(0.85, 0.8, 0.6)                 ## воротник, юбка, плащ
@export var pants := Color(0.3, 0.26, 0.22)
@export var boots := Color(0.2, 0.14, 0.1)
@export var glove_color := Color(0.45, 0.3, 0.16)
@export var belt_color := Color(0.45, 0.3, 0.16)
