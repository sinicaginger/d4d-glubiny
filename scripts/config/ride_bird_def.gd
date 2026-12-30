@tool
class_name RideBirdDef
extends Resource
## ВИД ЕЗДОВОЙ ПТИЦЫ. Файлы — в res://config/birds/ (берутся все). Нужен ещё один — продублируй файл и поменяй цвета.
## Своя модель из MagicaVoxel: поле own_vox. Как рисовать — ВОКСЕЛИ.md, «Ездовая птица».

@export var enabled := true                                 ## такие птицы встречаются
@export var title := "Топотун"                              ## имя вида
@export_range(0.0, 10.0, 0.5) var often := 3.0              ## как часто встречается рядом с другими
@export_range(0.5, 2.0, 0.05) var size := 1.0               ## рост: 1 — спина на высоте 1.8 м, макушка — 3 м
@export_range(0.5, 2.0, 0.05) var speed := 1.0              ## скорость под седлом × mount_speed из world.tres
@export_range(0.5, 2.0, 0.05) var jump := 1.0               ## прыжок × mount_jump из world.tres

@export_group("Цвета")
@export var feather := Color(0.36, 0.5, 0.33)               ## перья
@export var stripe := Color(0.2, 0.3, 0.22)                 ## полосы на спине
@export var belly := Color(0.88, 0.84, 0.72)                ## живот и щёки
@export var accent := Color(0.8, 0.38, 0.2)                 ## уши-перья и концы хвоста
@export var beak := Color(0.3, 0.27, 0.3)                   ## клюв
@export var legs := Color(0.45, 0.36, 0.32)                 ## лапы

@export_group("Своя модель")
@export_file("*.vox") var own_vox := ""                     ## файл из models/birds. Пусто — моя простая птица
@export_range(0.01, 0.2, 0.005) var own_voxel := 0.05       ## размер кубика, м. В имени файла важнее: ptica@25.vox — кубик 25 мм
