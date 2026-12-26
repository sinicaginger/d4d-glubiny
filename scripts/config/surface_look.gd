class_name SurfaceLook
extends Node3D
## Вид надмира: окружение (небо, дымка, свечение), размытие, солнце и камера.
## Открой scenes/surface_look.tscn и меняй в инспекторе:
##  • WorldEnvironment → Environment — небо, туман, тональность, свечение, ambient;
##  • WorldEnvironment → Camera Attributes — размытие ближнее и дальнее (DoF), экспозиция;
##  • Sun — солнце (поворот узла = направление лучей, цвет, сила, тени);
##  • сам корень — угол обзора и дальность камеры наверху.
## Размытие (DoF) работает в Forward+ и Mobile, в Compatibility его нет.
## В пещерах всё это выключается и действует WorldEnvironment из dungeon.tscn.

@export_range(0.0, 140.0, 1.0) var fov := 0.0            ## угол обзора наверху, градусы (0 — как у камеры в player.tscn)
@export_range(0.0, 4000.0, 10.0) var view_distance := 0.0  ## дальность прорисовки наверху, м (0 — как у камеры в player.tscn)
