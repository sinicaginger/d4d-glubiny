@tool
class_name QuestDef
extends Resource
## СВОЁ ЗАДАНИЕ. Один файл — одно задание: res://config/quests/*.tres (берутся все по порядку имён).
## Новое: продублируй файл, поменяй название, слова, цель. Житель предложит его раньше случайных.
## Случайные задания — world.tres → «Задания». Главная цепочка — файл истории (world.tres → story).
## Имя файла — это и есть имя задания (для поля after). Правится при запущенной игре, мир не перестраивается.

@export var enabled := true
@export var title := "Новое задание"
@export var giver := "hunter"                              ## кто даёт: role жителя из config/villagers
@export_multiline var ask := ""                            ## просьба, её читают в карточке задания (пусто — обычные слова)
@export_multiline var thanks := ""                         ## что говорят, когда задание сдано (пусто — ничего)

@export_group("Что сделать")
## hunt — убить count врагов, gather — принести count материалов, clear — пройти пещеру до конца, delve — спуститься до этажа count
@export_enum("hunt", "gather", "clear", "delve") var kind := "hunt"
## кого или что: hunt — id врага (config/enemies), gather — id материала (config/materials), clear и delve — id пещеры (config/locations)
@export var target := "slime"
@export_range(1, 200) var count := 5

@export_group("Награда")
@export_range(0, 5000, 5) var gold := 40
@export_range(0, 5000, 5) var xp := 40

@export_group("Когда предлагают")
@export_range(0, 100) var level_from := 0                  ## с какого уровня героя
@export_range(0, 100) var level_to := 0                    ## и по какой (0 — без верхней границы)
@export var after := ""                                    ## только после этого задания: имя файла без .tres (пусто — сразу)
@export var repeat := false                                ## можно брать снова и снова (выкл — один раз на героя в этом мире)
