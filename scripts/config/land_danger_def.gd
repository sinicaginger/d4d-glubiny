@tool
class_name LandDangerDef
extends Resource
## ЧЕМ ОПАСЕН ВОЗДУХ ЗЕМЛИ (config/dangers, берутся все файлы). Всегда висит в глубине земли, у края слабее. Зайти можно всегда, но без нужной вещи или друга ненадолго.
## Новая опасность — продублируй файл. Насколько опаснее глубина — config/survive.tres. Код — scripts/dungeon/12z9i_dangers.gd.

@export var enabled := true
@export var title := ""                                      ## от чего погиб герой
@export var land := ""                                       ## в какой земле: имя файла из config/surface_biomes
@export_enum("Маска или друг", "Свет") var saves := 0        ## что спасает: маска с углём и друг, который чистит воздух (air) — или любой свет рядом и друг со светом (dark)
@export_range(0.0, 0.1, 0.005) var hurt := 0.02              ## доля здоровья в секунду в глубине
@export_range(0.0, 10.0, 0.1) var tire := 0.0                ## сколько бодрости уходит в секунду (всего её 100). Если больше нуля, больно станет, только когда бодрость кончится
@export_range(0.0, 1.0, 0.05) var edge := 0.3                ## сколько от этого у самого края
@export_group("Вид")
@export var color := Color(0.5, 0.6, 0.3)                    ## цвет воздуха
@export_range(4.0, 200.0, 1.0) var see := 24.0               ## сколько видно без защиты, м
@export_range(4.0, 300.0, 1.0) var see_on := 70.0            ## и с ней
@export_range(0.0, 1.0, 0.05) var wisps := 0.4               ## клочья, что плывут мимо
@export_range(0.0, 1.0, 0.05) var look := 1.0                ## насколько вид заметен
