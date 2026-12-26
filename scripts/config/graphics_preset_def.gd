@tool
class_name GraphicsPresetDef
extends Resource
## Готовый набор для окна «Настройки» (config/graphics.tres → presets). Первым в списке игры всегда стоит
## «Как задумано» — картинка по game_config и world.tres без упрощений; здесь — те, что легче.

@export var title := "Полегче"
@export_range(0.5, 1.0, 0.05) var sharpness := 1.0   ## чёткость 3D: 1 — как обычно (render_scale_3d), меньше — мягче и легче
@export_enum("Как в игре:-1", "Без лимита:0", "30:30", "40:40", "60:60") var fps := -1   ## лимит кадров («Как в игре» — game_config fps_limit)
@export_enum("Выкл", "Лёгкие", "Полные") var shadows := 2
@export_enum("Как в игре:-1", "Выкл:0", "2×:1", "4×:2") var msaa := -1
@export_enum("Низкая", "Средняя", "Полная") var detail := 2   ## подробность земли и деревьев вдали
@export_range(0.0, 1.0, 0.05) var grass := 1.0       ## доля травы и цветов
@export_enum("Выкл", "Меньше", "Все") var clouds := 2
@export var glow := true                             ## свечение и размытие вдали (DoF)
@export var rays := true                             ## лучи солнца
@export var blur := true                             ## размытие под окнами и хотбаром
