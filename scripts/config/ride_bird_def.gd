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
@export var feather := Color(0.992, 0.929, 0.796)           ## перья: шея, грудь, спина, бёдра
@export var wing := Color(0.184, 0.471, 0.863)              ## крылья, хохол и хвост

@export_group("Цвета птицы из кубиков")
## Видны, когда гладкие друзья выключены (config/anime.tres → friends). accent — ещё и искры, когда птица рада
@export var stripe := Color(0.184, 0.471, 0.863)               ## полосы на спине
@export var belly := Color(1.0, 0.98, 0.93)                ## живот и щёки
@export var accent := Color(0.66, 0.88, 1.0)                ## уши-перья и концы хвоста
@export var beak := Color(0.97, 0.7, 0.24)                   ## клюв
@export var legs := Color(0.94, 0.63, 0.24)                 ## лапы

@export_group("Своя модель")
@export_file("*.vox") var own_vox := ""                     ## файл из models/birds. Пусто — моя простая птица
@export_range(0.01, 0.2, 0.005) var own_voxel := 0.05       ## размер кубика, м. В имени файла важнее: ptica@25.vox — кубик 25 мм
