@tool
class_name HeroFigureDef
extends Resource
## ФИГУРА ГЕРОЯ И ЛЮДЕЙ для аниме-генератора (scripts/common/hero_anime.gd): только пропорции и лицо.
## Файлы — config/hero_figures. Какая фигура сейчас — config/hero_look.tres → figure (P → «Мир» → «Герой»).
## Цвета, причёска и одежда — не здесь, а у самого героя.

@export var title := ""                                   ## название
@export_range(0.012, 0.08, 0.001) var voxel := 0.024      ## размер кубика, м (у друзей около 0.05: крупнее — проще и ближе к ним)
@export_range(0.0, 0.3, 0.01) var shade := 0.0            ## разброс яркости кубиков (0 — ровный цвет, как в мультфильме)

@export_group("Голова и лицо")
@export var head_size := Vector3(0.34, 0.35, 0.33)        ## голова: ширина, высота, глубина, м
@export_range(1, 5) var hair_thick := 2                   ## пышность волос, кубиков
@export_range(0.0, 0.2, 0.002) var eye_gap := 0.048       ## от середины лица до глаза, м
@export_range(0.0, 1.0, 0.01) var eye_height := 0.43      ## высота глаз на лице (0 — низ, 1 — верх)
@export_range(1, 6) var eye_w := 3                        ## ширина глаза, кубиков
@export_range(2, 9) var eye_h := 5                        ## высота глаза, кубиков
@export var eye_white := false                            ## белок с внешней стороны глаза
@export var mouth := true                                 ## рот
@export_range(1, 6) var mouth_w := 2                      ## ширина рта, кубиков
@export var blush := true                                 ## румянец

@export_group("Тело")
@export_range(0.2, 0.6, 0.01) var torso_width := 0.32     ## плечи и грудь, м (талия уже сама)
@export_range(0.45, 1.0, 0.01) var waist := 0.68          ## талия: доля от ширины груди (1 — прямое тело)
@export_range(0.05, 0.2, 0.002) var neck_thick := 0.085   ## толщина шеи, м
@export_range(0.0, 1.2, 0.05) var shoulder_slope := 0.6   ## покатость плеч (0 — прямые, как вешалка)
@export_range(0.1, 0.4, 0.01) var torso_depth := 0.2      ## толщина туловища, м
@export_range(0.15, 0.5, 0.01) var hips_width := 0.29     ## таз, м
@export_range(0.05, 0.2, 0.005) var arm_thick := 0.105    ## толщина рук, м
@export_range(0.06, 0.25, 0.005) var leg_thick := 0.14    ## толщина ног, м
@export_range(0.05, 0.2, 0.005) var hand_size := 0.105    ## кисти, м
@export var foot_size := Vector3(0.17, 0.14, 0.29)        ## ступня: ширина, высота, длина, м

@export_group("Длины")
## 1 — как у прежней фигуры. Ступни остаются на земле
@export_range(0.3, 2.0, 0.01) var leg_length := 0.8       ## ноги
@export_range(0.3, 2.0, 0.01) var arm_length := 0.84      ## руки
@export_range(0.3, 2.0, 0.01) var torso_length := 0.86    ## туловище
@export_range(0.3, 2.5, 0.01) var neck_length := 0.86     ## шея
@export_range(0.5, 2.0, 0.01) var shoulder_width := 0.87  ## как широко стоят руки
@export_range(0.3, 2.5, 0.01) var hip_width := 0.85       ## как широко стоят ноги
