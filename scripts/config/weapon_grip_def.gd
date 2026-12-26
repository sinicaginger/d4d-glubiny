@tool
extends Resource
class_name WeaponGripDef
## Как оружие лежит в руке и на спине (вид от третьего лица, герой со скелетом).
## Файл config/weapon_grips/default.tres — ОДНА общая настройка для всего оружия. Если когда-нибудь понадобится особый хват
## для отдельных картинок — ещё один файл рядом со списком icons (он важнее общего).
## Картинки оружия: sword, dagger, axe, mace, hammer, spear, bow, crossbow, staff, wand, orb.
## Править удобно прямо в игре: запусти из редактора, F10 — замереть в замахе (ещё раз — середина удара, конец, выкл),
## меняй поля и сохраняй (Ctrl+S) — через секунду оружие в руке встанет по-новому.

@export var icons := PackedStringArray()                    ## для каких картинок оружия; пусто — для всех
@export_group("В руке")
@export var hand_rot := Vector3(0.0, 90.0, -135.0)            ## поворот в кисти, градусы (x, y, z)
@export_range(-180.0, 180.0, 5.0) var hand_roll := 0.0       ## доворот вокруг клинка: 90 — плашмя, 180 — другой стороной
@export var hand_offset := Vector3(0.0, -0.08, 0.0)           ## сдвиг от кисти, м
@export var auto_roll := true                                ## удар поперёк (game_config attack_swing) сам доворачивает клинок на 90°, чтобы шёл ребром
@export var mirror := false                                  ## отразить картинку (если рукоять нарисована справа)
@export_range(0.2, 3.0, 0.05) var size := 1.0                 ## длина: множитель к game_config weapon_back_size
@export_group("На спине")
@export var back_rot := Vector3(0.0, 0.0, -90.0)              ## поворот на спине, градусы (z — наклон через плечо)
@export var back_offset := Vector3(0.0, 0.12, -0.2)           ## от груди: x вбок, y вверх, z назад (−)
